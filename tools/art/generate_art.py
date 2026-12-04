#!/usr/bin/env python3
"""Makes every picture in the art list and saves each one where the game looks for it (the art folder).
Two ways to make them, both with only the Python standard library:

  ComfyUI (free, runs on this computer):
    python tools/art/generate_art.py                      FLUX.1 schnell, every missing picture
    python tools/art/generate_art.py --model sdxl         SDXL base 1.0 instead (smaller graphics cards)
    python tools/art/generate_art.py --only cards --limit 5   just try five cards first
    python tools/art/generate_art.py --redo base:veyra    make one picture again (new seed with --seed)

  OpenAI image API (paid per picture, needs an API key; a ChatGPT subscription does not include API use):
    set OPENAI_API_KEY first (Windows: setx OPENAI_API_KEY "sk-...", then open a new terminal)
    python tools/art/generate_art.py --backend openai --sample 10     ten varied pictures to judge the look
    python tools/art/generate_art.py --backend openai --quality high  everything still missing

ComfyUI must be open. The Desktop app usually listens on port 8000 and the portable one on 8188; both are
tried unless --url is given. Pictures that already exist (any of .png, .jpg, .jpeg, .webp) are skipped, so the
script can be stopped and run again.
"""
import argparse
import base64
import csv
import json
import os
import sys
import time
import urllib.error
import urllib.parse
import urllib.request
import uuid
import zlib

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, "..", ".."))
EXTS = [".png", ".jpg", ".jpeg", ".webp"]  # the same list the game reads (src/content/art_folder.gd)

MODELS = {
    # FLUX.1 schnell (Apache 2.0): file flux1-schnell-fp8.safetensors in ComfyUI/models/checkpoints.
    "flux-schnell": {"ckpt": "flux1-schnell-fp8.safetensors", "steps": 4, "cfg": 1.0, "sampler": "euler",
                     "scheduler": "simple", "latent": "EmptySD3LatentImage"},
    # SDXL base 1.0 (CreativeML Open RAIL++-M): file sd_xl_base_1.0.safetensors in ComfyUI/models/checkpoints.
    "sdxl": {"ckpt": "sd_xl_base_1.0.safetensors", "steps": 30, "cfg": 6.5, "sampler": "dpmpp_2m",
             "scheduler": "karras", "latent": "EmptyLatentImage"},
}

OPENAI_BASE = "https://api.openai.com/v1"
OPENAI_MODEL = "gpt-image-2.6-flare"


class Stop(Exception):
    """A problem that every later picture would hit too (bad key, no credit, unknown model)."""


# ---------------------------------------------------------------- ComfyUI

def graph(row, preset, seed, ckpt):
    w, h = [int(x) for x in row["size"].lower().split("x")]
    return {
        "4": {"class_type": "CheckpointLoaderSimple", "inputs": {"ckpt_name": ckpt}},
        "6": {"class_type": "CLIPTextEncode", "inputs": {"text": row["prompt"], "clip": ["4", 1]}},
        "7": {"class_type": "CLIPTextEncode", "inputs": {"text": row.get("negative", ""), "clip": ["4", 1]}},
        "5": {"class_type": preset["latent"], "inputs": {"width": w, "height": h, "batch_size": 1}},
        "3": {"class_type": "KSampler", "inputs": {"seed": seed, "steps": preset["steps"], "cfg": preset["cfg"],
              "sampler_name": preset["sampler"], "scheduler": preset["scheduler"], "denoise": 1.0,
              "model": ["4", 0], "positive": ["6", 0], "negative": ["7", 0], "latent_image": ["5", 0]}},
        "8": {"class_type": "VAEDecode", "inputs": {"samples": ["3", 0], "vae": ["4", 2]}},
        "9": {"class_type": "SaveImage", "inputs": {"filename_prefix": "poc_art", "images": ["8", 0]}},
    }


def call(url, path, body=None, timeout=30, headers=None):
    data = json.dumps(body).encode("utf-8") if body is not None else None
    h = {"Content-Type": "application/json"} if data else {}
    h.update(headers or {})
    req = urllib.request.Request(url + path, data=data, headers=h)
    with urllib.request.urlopen(req, timeout=timeout) as r:
        raw = r.read()
    return raw


def find_server(urls):
    for u in urls:
        try:
            call(u, "/system_stats", timeout=3)
            return u
        except Exception:
            continue
    return None


def make_comfy(url, row, preset, seed, ckpt, wait_s):
    client = str(uuid.uuid4())
    res = json.loads(call(url, "/prompt", {"prompt": graph(row, preset, seed, ckpt), "client_id": client}))
    if "prompt_id" not in res:
        raise RuntimeError("ComfyUI refused the job: %s" % res)
    pid = res["prompt_id"]
    deadline = time.time() + wait_s
    while time.time() < deadline:
        hist = json.loads(call(url, "/history/" + pid))
        if pid in hist:
            entry = hist[pid]
            status = entry.get("status", {})
            if status.get("status_str") == "error":
                raise RuntimeError("ComfyUI error: %s" % json.dumps(status.get("messages", []))[:400])
            for out in entry.get("outputs", {}).values():
                for img in out.get("images", []):
                    q = urllib.parse.urlencode({"filename": img["filename"], "subfolder": img.get("subfolder", ""),
                                                "type": img.get("type", "output")})
                    return call(url, "/view?" + q, timeout=60)
        time.sleep(1.0)
    raise RuntimeError("timed out after %d s" % wait_s)


# ---------------------------------------------------------------- OpenAI

def openai_prompt(row):
    """The list's prompt plus its "negative" words, since the image API has no separate negative prompt."""
    p = row["prompt"].strip()
    neg = row.get("negative", "").strip()
    if neg:
        p += " Avoid: " + neg + "."
    return p


def openai_body(row, model, quality):
    return {"model": model, "prompt": openai_prompt(row), "size": row["size"].lower(), "quality": quality,
            "n": 1, "output_format": "jpeg", "output_compression": 92}


def _error_text(e):
    try:
        body = json.loads(e.read().decode("utf-8", "replace"))
        err = body.get("error", body)
        if isinstance(err, dict):
            return err.get("code") or "", err.get("message") or json.dumps(err)[:300]
        return "", str(err)[:300]
    except Exception:
        return "", str(e)


def make_openai(base, key, row, model, quality, wait_s, tries=5, pause=None):
    """One picture from the image API, as JPEG bytes. Retries busy/rate-limit answers with growing waits."""
    pause = pause or time.sleep
    body = openai_body(row, model, quality)
    delay = 5.0
    for attempt in range(tries):
        try:
            auth = {"Authorization": "Bearer " + key} if key else {}  # no key: the network adds it (a proxy secret)
            raw = call(base, "/images/generations", body, timeout=wait_s, headers=auth)
            data = json.loads(raw).get("data") or []
            if not data or not data[0].get("b64_json"):
                raise RuntimeError("the API answered without a picture")
            return base64.b64decode(data[0]["b64_json"])
        except urllib.error.HTTPError as e:
            code, msg = _error_text(e)
            if e.code == 401:
                raise Stop("the API key was refused (401). Check OPENAI_API_KEY.")
            if e.code == 429 and code in ("insufficient_quota", "billing_hard_limit_reached"):
                raise Stop("the account has no API credit left (%s). Add credit at platform.openai.com > Billing." % code)
            if e.code == 403 or (e.code == 404 and "model" in msg.lower()):
                raise Stop("HTTP %d: %s" % (e.code, msg))
            if e.code == 400 and "model" in msg.lower() and "prompt" not in msg.lower():
                raise Stop("HTTP 400: %s (try another --openai-model)" % msg)
            if e.code in (429, 500, 502, 503, 504) and attempt < tries - 1:
                print("    busy (HTTP %d), waiting %.0f s" % (e.code, delay))
                pause(delay)
                delay *= 2
                continue
            raise RuntimeError("HTTP %d: %s" % (e.code, msg))
        except urllib.error.URLError as e:
            if attempt < tries - 1 and "timed out" in str(e.reason):
                pause(delay)
                delay *= 2
                continue
            raise
    raise RuntimeError("gave up after %d tries" % tries)


# ---------------------------------------------------------------- shared

def existing(out_dir, rel_file):
    """The picture already saved for this row under any extension the game reads, or ""."""
    stem = os.path.splitext(os.path.join(out_dir, rel_file))[0]
    for e in EXTS:
        if os.path.exists(stem + e):
            return stem + e
    return ""


def sample(rows, n):
    """n rows spread over the categories and over each category's list (champions first among cards),
    so a small test batch shows the range of the look."""
    by_cat = {}
    for r in rows:
        by_cat.setdefault(r["category"], []).append(r)
    cats = sorted(by_cat, key=lambda c: -len(by_cat[c]))
    share = {c: 0 for c in cats}
    for i in range(n):
        share[cats[i % len(cats)]] += 1
    out = []
    for c in cats:
        lst = by_cat[c]
        champs = [r for r in lst if "champion" in r.get("what", "").lower()]
        others = [r for r in lst if r not in champs]
        k = min(share[c], len(lst))
        want_champs = min(len(champs), (k + 1) // 2) if champs else 0
        pick = _spread(champs, want_champs) + _spread(others, k - want_champs)
        out += pick
    return out[:n]


def _spread(lst, k):
    if k <= 0 or not lst:
        return []
    if k >= len(lst):
        return list(lst)
    step = len(lst) / float(k)
    return [lst[int(i * step + step / 2)] for i in range(k)]


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--csv", default=os.path.join(HERE, "art_list", "art_list.csv"), help="the art list (make_art_list.py writes it)")
    ap.add_argument("--out", default=os.path.join(ROOT, "art"), help="the art folder the game reads")
    ap.add_argument("--backend", choices=["comfyui", "openai"], default="comfyui")
    ap.add_argument("--model", choices=sorted(MODELS), default="flux-schnell", help="ComfyUI model preset")
    ap.add_argument("--checkpoint", default="", help="a different checkpoint file name in ComfyUI/models/checkpoints")
    ap.add_argument("--url", default="", help="ComfyUI address, e.g. http://127.0.0.1:8188")
    ap.add_argument("--openai-model", default=OPENAI_MODEL, help="OpenAI image model (default %s)" % OPENAI_MODEL)
    ap.add_argument("--quality", choices=["low", "medium", "high"], default="medium", help="OpenAI picture quality (higher costs more)")
    ap.add_argument("--api-base", default="", help="OpenAI API address (default %s)" % OPENAI_BASE)
    ap.add_argument("--only", default="", help="cards, relics, powers or adventures (comma separated)")
    ap.add_argument("--limit", type=int, default=0, help="stop after this many new pictures")
    ap.add_argument("--sample", type=int, default=0, help="make only this many pictures, spread over the list (a test batch)")
    ap.add_argument("--redo", default="", help="ids to make again even if they exist (comma separated)")
    ap.add_argument("--seed", type=int, default=0, help="added to every picture's seed, for a different take (ComfyUI)")
    ap.add_argument("--wait", type=int, default=600, help="seconds to wait for one picture")
    ap.add_argument("--key-from-network", action="store_true", help="send no key: a proxy on this network adds it")
    ap.add_argument("--dry-run", action="store_true", help="list what would be made, make nothing")
    ap.add_argument("--include-game-art", action="store_true",
                    help="with --out somewhere else, also make pictures the game's art folder already has (normally skipped)")
    args = ap.parse_args(argv)

    if not os.path.exists(args.csv):
        print("No art list at %s. Run: python tools/art/make_art_list.py" % args.csv)
        return 1
    with open(args.csv, encoding="utf-8") as f:
        rows = list(csv.DictReader(f))
    only = [x.strip() for x in args.only.split(",") if x.strip()]
    redo = [x.strip() for x in args.redo.split(",") if x.strip()]
    if only:
        rows = [r for r in rows if r["category"] in only]
    if redo:
        rows = [r for r in rows if r["id"] in redo]
    game_art = os.path.join(ROOT, "art")
    # A different --out starts empty, so also skip what the game already has (paying twice for a picture is easy to miss).
    skip_dirs = [args.out] if args.include_game_art or os.path.abspath(args.out) == os.path.abspath(game_art) else [args.out, game_art]
    todo = [r for r in rows if r["id"] in redo or not any(existing(d, r["file"]) for d in skip_dirs)]
    skipped = len(rows) - len(todo)
    if args.sample:
        todo = sample(todo, args.sample)
    if args.limit:
        todo = todo[:args.limit]

    ext = ".png"
    if args.backend == "openai":
        ext = ".jpg"
        key = os.environ.get("OPENAI_API_KEY", "").strip()
        base = (args.api_base or os.environ.get("OPENAI_BASE_URL", "") or OPENAI_BASE).rstrip("/")
        print("OpenAI at %s, model %s, quality %s, %d to make (%d already there)"
              % (base, args.openai_model, args.quality, len(todo), skipped))
        if not key and not args.dry_run and not args.key_from_network:
            print("No API key. Set OPENAI_API_KEY (from platform.openai.com > API keys) and run again.")
            return 1
        make = lambda row, seed: make_openai(base, key, row, args.openai_model, args.quality, args.wait)
    else:
        url = args.url.rstrip("/") if args.url else ""
        if not args.dry_run:
            url = url if url and find_server([url]) else (None if url else find_server(["http://127.0.0.1:8000", "http://127.0.0.1:8188"]))
            if not url:
                print("Can't reach ComfyUI. Open it first (Desktop app: port 8000, portable: 8188), or pass --url.")
                return 1
        preset = MODELS[args.model]
        ckpt = args.checkpoint or preset["ckpt"]
        print("ComfyUI at %s, model %s (%s), %d to make (%d already there)" % (url, args.model, ckpt, len(todo), skipped))
        make = lambda row, seed: make_comfy(url, row, preset, seed, ckpt, args.wait)

    if args.dry_run:
        for r in todo:
            print("  %s  %s  %s" % (r["category"], r["id"], r["name"]))
        return 0

    made = failed = 0
    for row in todo:
        seed = (zlib.crc32(row["id"].encode("utf-8")) + args.seed) % (2 ** 32)
        t0 = time.time()
        try:
            data = make(row, seed)
        except Stop as e:
            print("  stopped at %s: %s" % (row["id"], e))
            failed += 1
            break
        except (urllib.error.URLError, RuntimeError, OSError, ValueError) as e:
            failed += 1
            print("  failed %s: %s" % (row["id"], e))
            if args.backend == "comfyui" and ("ckpt_name" in str(e) or "not in" in str(e)):
                print("  Is %s in ComfyUI/models/checkpoints? (--checkpoint sets another name)" % ckpt)
                return 1
            continue
        target = os.path.splitext(os.path.join(args.out, row["file"]))[0] + ext
        old = existing(args.out, row["file"])
        if old and old != target:
            os.remove(old)  # a redo in another format replaces the old picture
        os.makedirs(os.path.dirname(target), exist_ok=True)
        with open(target, "wb") as f:
            f.write(data)
        made += 1
        print("  %d. %s -> %s (%.0f s)" % (made, row["name"], os.path.relpath(target, args.out), time.time() - t0))
    print("Done: %d made, %d already there, %d failed. In the game: Settings > Art > Reload art." % (made, skipped, failed))
    return 0 if failed == 0 else 2


if __name__ == "__main__":
    sys.exit(main())
