#!/usr/bin/env python3
"""Makes every picture in the art list with ComfyUI running on this computer, and saves each one where the game
looks for it (the art folder). Uses only the Python standard library.

    python tools/art/generate_art.py                      FLUX.1 schnell, every missing picture
    python tools/art/generate_art.py --model sdxl         SDXL base 1.0 instead (smaller graphics cards)
    python tools/art/generate_art.py --only cards --limit 5   just try five cards first
    python tools/art/generate_art.py --redo base:veyra    make one picture again (new seed with --seed)

ComfyUI must be open. The Desktop app usually listens on port 8000 and the portable one on 8188; both are
tried unless --url is given. Pictures that already exist are skipped, so the script can be stopped and run again.
"""
import argparse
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

MODELS = {
    # FLUX.1 schnell (Apache 2.0): file flux1-schnell-fp8.safetensors in ComfyUI/models/checkpoints.
    "flux-schnell": {"ckpt": "flux1-schnell-fp8.safetensors", "steps": 4, "cfg": 1.0, "sampler": "euler",
                     "scheduler": "simple", "latent": "EmptySD3LatentImage"},
    # SDXL base 1.0 (CreativeML Open RAIL++-M): file sd_xl_base_1.0.safetensors in ComfyUI/models/checkpoints.
    "sdxl": {"ckpt": "sd_xl_base_1.0.safetensors", "steps": 30, "cfg": 6.5, "sampler": "dpmpp_2m",
             "scheduler": "karras", "latent": "EmptyLatentImage"},
}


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


def call(url, path, body=None, timeout=30):
    data = json.dumps(body).encode("utf-8") if body is not None else None
    req = urllib.request.Request(url + path, data=data, headers={"Content-Type": "application/json"} if data else {})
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


def make_one(url, row, preset, seed, ckpt, wait_s):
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


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--csv", default=os.path.join(HERE, "art_list", "art_list.csv"), help="the art list (make_art_list.py writes it)")
    ap.add_argument("--out", default=os.path.join(ROOT, "art"), help="the art folder the game reads")
    ap.add_argument("--model", choices=sorted(MODELS), default="flux-schnell")
    ap.add_argument("--checkpoint", default="", help="a different checkpoint file name in ComfyUI/models/checkpoints")
    ap.add_argument("--url", default="", help="ComfyUI address, e.g. http://127.0.0.1:8188")
    ap.add_argument("--only", default="", help="cards, relics, powers or adventures (comma separated)")
    ap.add_argument("--limit", type=int, default=0, help="stop after this many new pictures")
    ap.add_argument("--redo", default="", help="ids to make again even if they exist (comma separated)")
    ap.add_argument("--seed", type=int, default=0, help="added to every picture's seed, for a different take")
    ap.add_argument("--wait", type=int, default=600, help="seconds to wait for one picture")
    args = ap.parse_args()

    if not os.path.exists(args.csv):
        print("No art list at %s. Run: python tools/art/make_art_list.py" % args.csv)
        return 1
    rows = list(csv.DictReader(open(args.csv, encoding="utf-8")))
    only = [x.strip() for x in args.only.split(",") if x.strip()]
    redo = [x.strip() for x in args.redo.split(",") if x.strip()]
    if only:
        rows = [r for r in rows if r["category"] in only]
    if redo:
        rows = [r for r in rows if r["id"] in redo]
    url = args.url.rstrip("/") if args.url else find_server(["http://127.0.0.1:8000", "http://127.0.0.1:8188"])
    if not url or (args.url and not find_server([url])):
        print("Can't reach ComfyUI. Open it first (Desktop app: port 8000, portable: 8188), or pass --url.")
        return 1
    preset = MODELS[args.model]
    ckpt = args.checkpoint or preset["ckpt"]
    print("ComfyUI at %s, model %s (%s), %d pictures in the list" % (url, args.model, ckpt, len(rows)))
    made = failed = skipped = 0
    for row in rows:
        target = os.path.join(args.out, row["file"])
        if os.path.exists(target) and row["id"] not in redo:
            skipped += 1
            continue
        if args.limit and made >= args.limit:
            break
        seed = (zlib.crc32(row["id"].encode("utf-8")) + args.seed) % (2 ** 32)
        t0 = time.time()
        try:
            data = make_one(url, row, preset, seed, ckpt, args.wait)
        except (urllib.error.URLError, RuntimeError, OSError, ValueError) as e:
            failed += 1
            print("  failed %s: %s" % (row["id"], e))
            if "ckpt_name" in str(e) or "not in" in str(e):
                print("  Is %s in ComfyUI/models/checkpoints? (--checkpoint sets another name)" % ckpt)
                return 1
            continue
        os.makedirs(os.path.dirname(target), exist_ok=True)
        with open(target, "wb") as f:
            f.write(data)
        made += 1
        print("  %d. %s -> %s (%.0f s)" % (made, row["name"], row["file"], time.time() - t0))
    print("Done: %d made, %d already there, %d failed. In the game: Settings > Art > Reload art." % (made, skipped, failed))
    return 0 if failed == 0 else 2


if __name__ == "__main__":
    sys.exit(main())
