#!/usr/bin/env python3
"""Makes a batch of pictures with the OpenAI image API, several at a time, and keeps a ledger of what each one cost.

    python tools/art/openai_batch.py --csv tools/art/art_list/art_list.csv --ids-file ids.txt \
        --out /mnt/project-files/art/generated --quality medium --cap 20.00

Differences from generate_art.py --backend openai (which stays the simple one-at-a-time tool):
  * --jobs pictures are requested side by side;
  * every answer's token count is written to a ledger (JSON lines) with its price, and the run stops before the
    ledger's total would pass --cap dollars, so a budget can never be overspent by a long run;
  * a picture is only skipped when the ledger says THIS run series made it (or --skip-existing is given), so
    pictures that already exist can be replaced on purpose (museum art -> generated art).

The key comes from OPENAI_API_KEY. Prices: PRICE_OUT dollars per million image output tokens, PRICE_IN per million
text input tokens (gpt-image-2.6-flare, December 2026); the token counts come from each answer's "usage".
"""
import argparse
import base64
import concurrent.futures
import csv
import json
import os
import sys
import threading
import time
import urllib.error

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import generate_art as G  # noqa: E402

PRICE_OUT = 30.0
PRICE_IN = 5.0
LOCK = threading.Lock()


def cost_of(usage):
    return (usage.get("output_tokens", 0) * PRICE_OUT + usage.get("input_tokens", 0) * PRICE_IN) / 1e6


def read_ledger(path):
    rows = []
    if os.path.exists(path):
        with open(path, encoding="utf-8") as f:
            rows = [json.loads(line) for line in f if line.strip()]
    return rows


def one(base, key, row, model, quality, wait_s):
    """(jpeg bytes, usage dict) for one row; raises G.Stop for problems every later picture would hit too."""
    body = G.openai_body(row, model, quality)
    delay = 8.0
    for attempt in range(6):
        try:
            raw = G.call(base, "/images/generations", body, timeout=wait_s, headers={"Authorization": "Bearer " + key})
            ans = json.loads(raw)
            data = ans.get("data") or []
            if not data or not data[0].get("b64_json"):
                raise RuntimeError("the API answered without a picture")
            return base64.b64decode(data[0]["b64_json"]), ans.get("usage", {})
        except urllib.error.HTTPError as e:
            code, msg = G._error_text(e)
            if e.code == 401:
                raise G.Stop("the API key was refused (401)")
            if e.code == 429 and code in ("insufficient_quota", "billing_hard_limit_reached", "credit_balance_exhausted"):
                raise G.Stop("the account has no API credit left (%s)" % code)
            if e.code in (402, 403) or "credit" in msg.lower() or "billing" in msg.lower():
                raise G.Stop("HTTP %d: %s" % (e.code, msg))
            if e.code in (429, 500, 502, 503, 504) and attempt < 5:
                time.sleep(delay)
                delay *= 1.8
                continue
            raise RuntimeError("HTTP %d %s: %s" % (e.code, code, msg))
        except (urllib.error.URLError, TimeoutError, ConnectionError) as e:
            if attempt < 5:
                time.sleep(delay)
                delay *= 1.8
                continue
            raise RuntimeError(str(e))
    raise RuntimeError("gave up")


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--csv", required=True)
    ap.add_argument("--out", required=True, help="folder for the full-size pictures (<out>/<kind>/<id>.jpg)")
    ap.add_argument("--ledger", default="", help="ledger file (default <out>/../openai_run/ledger.jsonl)")
    ap.add_argument("--ids-file", default="", help="only these ids (one per line)")
    ap.add_argument("--ids", default="", help="only these ids (comma separated)")
    ap.add_argument("--only", default="", help="only these categories (comma separated)")
    ap.add_argument("--quality", choices=["low", "medium", "high"], default="medium")
    ap.add_argument("--model", default=G.OPENAI_MODEL)
    ap.add_argument("--jobs", type=int, default=6)
    ap.add_argument("--cap", type=float, required=True, help="stop before the ledger total passes this many dollars")
    ap.add_argument("--tag", default="", help="a note stored with each ledger line (e.g. the batch name)")
    ap.add_argument("--redo", action="store_true", help="make pictures again even if the ledger already has them")
    ap.add_argument("--suffix", default="", help="added to the file name (alternates, e.g. _b)")
    ap.add_argument("--dry-run", action="store_true")
    args = ap.parse_args(argv)

    with open(args.csv, encoding="utf-8") as f:
        rows = list(csv.DictReader(f))
    ids = [x.strip() for x in args.ids.split(",") if x.strip()]
    if args.ids_file:
        ids += [x.strip() for x in open(args.ids_file, encoding="utf-8") if x.strip()]
    only = [x.strip() for x in args.only.split(",") if x.strip()]
    if ids:
        missing = set(ids) - {r["id"] for r in rows}
        if missing:
            print("Not in the list: %s" % sorted(missing))
            return 1
        rows = [r for r in rows if r["id"] in set(ids)]
    if only:
        rows = [r for r in rows if r["category"] in only]
    ledger_path = args.ledger or os.path.join(os.path.dirname(os.path.abspath(args.out)), "openai_run", "ledger.jsonl")
    os.makedirs(os.path.dirname(ledger_path), exist_ok=True)
    ledger = read_ledger(ledger_path)
    spent = sum(r["cost"] for r in ledger)
    done = {(r["category"], r["id"], r.get("suffix", "")) for r in ledger if r.get("ok")}
    todo = [r for r in rows if args.redo or (r["category"], r["id"], args.suffix) not in done]
    print("%d to make (%d already in the ledger), quality %s, ledger total so far $%.2f, cap $%.2f"
          % (len(todo), len(rows) - len(todo), args.quality, spent, args.cap))
    if args.dry_run:
        for r in todo:
            print("  %s %s" % (r["category"], r["id"]))
        return 0
    key = os.environ.get("OPENAI_API_KEY", "").strip()
    if not key:
        print("No OPENAI_API_KEY.")
        return 1
    state = {"spent": spent, "stop": "", "made": 0, "failed": []}
    # A picture in flight is counted at a safe upper price so side-by-side jobs can't slip past the cap together.
    worst = {"low": 0.03, "medium": 0.05, "high": 0.08}[args.quality]
    pending = {"n": 0}

    def work(row):
        with LOCK:
            if state["stop"]:
                return
            if state["spent"] + (pending["n"] + 1) * worst > args.cap:
                state["stop"] = "cap"
                return
            pending["n"] += 1
        t0 = time.time()
        entry = {"t": time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime()), "category": row["category"], "id": row["id"],
                 "quality": args.quality, "size": row["size"], "model": args.model, "tag": args.tag, "suffix": args.suffix}
        try:
            data, usage = one(G.OPENAI_BASE, key, row, args.model, args.quality, 600)
            target = os.path.join(args.out, os.path.splitext(row["file"])[0] + args.suffix + ".jpg")
            os.makedirs(os.path.dirname(target), exist_ok=True)
            with open(target, "wb") as f:
                f.write(data)
            entry.update(ok=True, usage=usage, cost=cost_of(usage), file=target)
        except G.Stop as e:
            entry.update(ok=False, cost=0.0, error=str(e))
            with LOCK:
                state["stop"] = str(e)
        except Exception as e:  # noqa: BLE001 - one bad picture must not end the batch
            entry.update(ok=False, cost=0.0, error=str(e)[:400])
        with LOCK:
            pending["n"] -= 1
            state["spent"] += entry["cost"]
            with open(ledger_path, "a", encoding="utf-8") as f:
                f.write(json.dumps(entry) + "\n")
            if entry["ok"]:
                state["made"] += 1
                print("  %d. %s (%.0f s, $%.4f, total $%.2f)" % (state["made"], row["id"], time.time() - t0, entry["cost"], state["spent"]), flush=True)
            else:
                state["failed"].append(row["id"])
                print("  FAILED %s: %s" % (row["id"], entry["error"]), flush=True)

    with concurrent.futures.ThreadPoolExecutor(max_workers=args.jobs) as pool:
        list(pool.map(work, todo))
    print("Done: %d made, %d failed, ledger total $%.2f%s" % (state["made"], len(state["failed"]), state["spent"],
                                                          (" (stopped: %s)" % state["stop"]) if state["stop"] else ""))
    if state["failed"]:
        print("Failed ids: %s" % ",".join(state["failed"]))
    return 0 if not state["failed"] and not state["stop"] else 2


if __name__ == "__main__":
    sys.exit(main())
