"""Resize and compress painted backgrounds for the game.

    python tools/art/shrink_backgrounds.py <folder of downloaded pictures>

For each entry in assets/backgrounds/backgrounds.json, the picture <id>.jpg (or .png, or the entry's "source_file"
for found art) in the folder is scaled to at most 1920 wide, cropped to no taller
than 16:9 allows plus a little room (the game covers the window and crops anyway), and saved as
art/backgrounds/<id>.jpg (JPEG quality 82, progressive). Needs Pillow.
"""
import json
import pathlib
import sys

ROOT = pathlib.Path(__file__).resolve().parents[2]
MANIFEST = ROOT / "assets/backgrounds/backgrounds.json"
OUT = ROOT / "art/backgrounds"
MAX_W = 1920
MAX_RATIO = 0.75   # height / width kept at most (4:3); taller paintings are cropped around their "focus_y"


def shrink(src, dest, focus_y=0.5):
    from PIL import Image
    img = Image.open(src).convert("RGB")
    w, h = img.size
    if w > MAX_W:
        img = img.resize((MAX_W, round(h * MAX_W / w)), Image.LANCZOS)
        w, h = img.size
    max_h = int(w * MAX_RATIO)
    if h > max_h:
        top = int((h - max_h) * min(max(focus_y, 0.0), 1.0))
        img = img.crop((0, top, w, top + max_h))
    dest.parent.mkdir(parents=True, exist_ok=True)
    img.save(dest, "JPEG", quality=82, optimize=True, progressive=True)
    return img.size


def main(folder):
    folder = pathlib.Path(folder)
    entries = json.loads(MANIFEST.read_text(encoding="utf-8"))["backgrounds"]
    for e in entries:
        names = [e.get("source_file", ""), e["id"] + ".jpg", e["id"] + ".png"]
        src = next((folder / n for n in names if n and (folder / n).exists()), None)
        if src is None:
            print("missing", e["id"])
            continue
        size = shrink(src, OUT / (e["id"] + ".jpg"), float(e.get("focus_y", 0.5)))
        print("%-28s %dx%d" % (e["id"], size[0], size[1]))


if __name__ == "__main__":
    main(sys.argv[1] if len(sys.argv) > 1 else ".")
