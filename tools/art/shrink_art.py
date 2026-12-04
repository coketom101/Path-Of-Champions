"""Copies full-size generated pictures into the game's art folder at display size (the size the game shows):
cards 704 wide, relics, powers and items 512, adventures 1152; JPEG quality 85. Skips pictures the art folder has.

  python tools/art/shrink_art.py /mnt/project-files/art/generated [--only cards] [--ids a,b] [--redo]
"""
import argparse
import os

from PIL import Image

WIDTH = {"cards": 704, "relics": 512, "powers": 512, "items": 512, "adventures": 1152, "keywords": 128}
ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))


def shrink(src_root, only=None, ids=None, redo=False, out_root=os.path.join(ROOT, "art")):
    done = []
    for kind, width in WIDTH.items():
        if only and kind != only:
            continue
        src_dir = os.path.join(src_root, kind)
        if not os.path.isdir(src_dir):
            continue
        os.makedirs(os.path.join(out_root, kind), exist_ok=True)
        for name in sorted(os.listdir(src_dir)):
            stem, ext = os.path.splitext(name)
            if ext.lower() not in (".jpg", ".jpeg", ".png", ".webp"):
                continue
            if ids and stem.replace("--", ":") not in ids:
                continue
            out = os.path.join(out_root, kind, stem + (".png" if kind == "keywords" else ".jpg"))
            if os.path.exists(out) and not redo:
                continue
            im = Image.open(os.path.join(src_dir, name))
            h = round(im.height * width / im.width)
            im = im.resize((width, h), Image.LANCZOS)
            if kind == "keywords":
                im.save(out, optimize=True)
            else:
                im.convert("RGB").save(out, quality=85, optimize=True)
            done.append(out)
    return done


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("src")
    ap.add_argument("--only")
    ap.add_argument("--ids", default="")
    ap.add_argument("--redo", action="store_true")
    a = ap.parse_args()
    made = shrink(a.src, a.only, {x for x in a.ids.split(",") if x}, a.redo)
    print("%d pictures written" % len(made))
