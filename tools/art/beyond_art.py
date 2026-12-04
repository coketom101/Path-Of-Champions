"""Card and relic pictures for the Worlds Beyond pack (content/packs/beyond) from public-domain museum artworks.

Every picture comes from an open-access collection that marks it CC0 / public domain (Art Institute of Chicago,
Cleveland Museum of Art, The Metropolitan Museum of Art). tools/art/beyond_art.json lists, per card or relic id, the
artwork, its source page and licence, and optional crop hints ("focus": [x, y] as fractions of the picture, "zoom").
No AI generation and no paid service is involved.

    python tools/art/beyond_art.py            # download (cached), crop, tone and write art/ + art/LICENSES_BEYOND.md
    python tools/art/beyond_art.py --credits  # only rewrite the licence list

Originals are cached in /mnt/project-files/art/free_sources/beyond/ (or --cache DIR). Display sizes follow CLAUDE.md:
cards 704x905, relics 512x512."""
import argparse
import json
import os
import sys
import time
import urllib.request

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
MANIFEST = os.path.join(os.path.dirname(os.path.abspath(__file__)), "beyond_art.json")
UA = {"User-Agent": "PathOfChampionsOfflineGame/1.0 (public-domain art fetcher)"}
SIZES = {"cards": (704, 905), "relics": (512, 512)}


def fetch(url, path):
    if os.path.exists(path) and os.path.getsize(path) > 1000:
        return path
    # The Art Institute serves some public-domain works only up to 843 pixels wide.
    urls = [url, url.replace("/full/1686,/", "/full/843,/")] if "/full/1686,/" in url else [url]
    for url in urls:
        got = _download(url, path)
        if got:
            return got
    print("FAILED", urls[0], file=sys.stderr)
    return None


def _download(url, path):
    for i in range(3):
        try:
            data = urllib.request.urlopen(urllib.request.Request(url, headers=UA), timeout=120).read()
            with open(path, "wb") as f:
                f.write(data)
            return path
        except Exception as e:  # noqa: BLE001 - retry any network error
            print("retry", url, e, file=sys.stderr)
            if "403" in str(e):
                return None
            time.sleep(5 * (i + 1))
    return None


def trim(img):
    """Cuts away the plain paper or mount around a print (the corners' colour), so the crop starts at the picture."""
    from PIL import ImageChops, ImageFilter
    small = img.copy()
    small.thumbnail((400, 400))
    w, h = small.size
    corners = [small.getpixel(p) for p in [(2, 2), (w - 3, 2), (2, h - 3), (w - 3, h - 3)]]
    bg = tuple(sorted(c[i] for c in corners)[1] for i in range(3))
    diff = ImageChops.difference(small, __import__("PIL.Image", fromlist=["Image"]).new("RGB", small.size, bg)).convert("L")
    diff = diff.filter(ImageFilter.GaussianBlur(2)).point(lambda v: 255 if v > 38 else 0)
    box = diff.getbbox()
    if not box:
        return img
    if (box[2] - box[0]) * (box[3] - box[1]) > 0.92 * w * h:
        return img
    sx, sy = img.size[0] / w, img.size[1] / h
    pad = 4
    return img.crop((int(max(0, box[0] - pad) * sx), int(max(0, box[1] - pad) * sy),
                     int(min(w, box[2] + pad) * sx), int(min(h, box[3] + pad) * sy)))


def crop(img, size, focus=(0.5, 0.4), zoom=1.0):
    """The largest box with the target shape (shrunk by zoom), centred on focus as far as the picture allows."""
    tw, th = size
    w, h = img.size
    ratio = tw / th
    cw, ch = (w, w / ratio) if w / h < ratio else (h * ratio, h)
    cw, ch = cw / zoom, ch / zoom
    cx = min(max(focus[0] * w, cw / 2), w - cw / 2)
    cy = min(max(focus[1] * h, ch / 2), h - ch / 2)
    box = (int(cx - cw / 2), int(cy - ch / 2), int(cx + cw / 2), int(cy + ch / 2))
    return img.crop(box).resize(size, 1)  # 1 = LANCZOS


def tone(img):
    """A light, even treatment so old prints sit on the game's dark frames: a little contrast and a soft vignette."""
    from PIL import Image, ImageChops, ImageDraw, ImageEnhance, ImageFilter
    img = ImageEnhance.Contrast(img).enhance(1.08)
    img = ImageEnhance.Color(img).enhance(1.06)
    w, h = img.size
    mask = Image.new("L", (w, h), 0)
    ImageDraw.Draw(mask).ellipse((-w * 0.25, -h * 0.2, w * 1.25, h * 1.2), fill=255)
    mask = mask.filter(ImageFilter.GaussianBlur(min(w, h) * 0.12))
    dark = ImageEnhance.Brightness(img).enhance(0.55)
    return Image.composite(img, dark, mask)


def credits(entries):
    lines = ["# Worlds Beyond pack: picture credits", "",
             "Every card and relic picture of the Worlds Beyond pack (content/packs/beyond) is a public-domain artwork",
             "released as CC0 by the museum that holds it. No licence fee, no attribution required; we credit them anyway.",
             "Pictures are cropped, resized and lightly toned by tools/art/beyond_art.py.", "",
             "| Game picture | Artwork | Artist | Date | Collection | Licence |", "|---|---|---|---|---|---|"]
    for e in entries:
        artist = " ".join(str(e["artist"]).split()).replace("|", "/")
        title = " ".join(str(e["title"]).split()).replace("|", "/")
        lines.append("| %s/%s | [%s](%s) | %s | %s | %s | %s |" % (e["kind"], e["id"].replace(":", "--"), title, e["page"], artist,
                                                                  e["date"], e["source"], e["license"]))
    with open(os.path.join(ROOT, "art", "LICENSES_BEYOND.md"), "w", encoding="utf-8") as f:
        f.write("\n".join(lines) + "\n")
    # The in-game Credits screen reads this (JSON ships in every build; art/ text files don't).
    out = {"title": "Worlds Beyond pictures", "note": "Public-domain artworks released as CC0 by the museums that hold them.",
           "credits": [{"picture": e["kind"] + "/" + e["id"], "id": e["id"], "title": " ".join(str(e["title"]).split()),
                        "artist": " ".join(str(e["artist"]).split()), "date": e["date"], "source": e["source"],
                        "license": e["license"], "page": e["page"]} for e in entries]}
    os.makedirs(os.path.join(ROOT, "assets", "credits"), exist_ok=True)
    with open(os.path.join(ROOT, "assets", "credits", "art_beyond.json"), "w", encoding="utf-8") as f:
        json.dump(out, f, indent=1, ensure_ascii=False)
        f.write("\n")


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--cache", default="/mnt/project-files/art/free_sources/beyond")
    ap.add_argument("--credits", action="store_true")
    ap.add_argument("--only", nargs="*", default=[])
    args = ap.parse_args()
    entries = json.load(open(MANIFEST, encoding="utf-8"))
    credits(entries)
    if args.credits:
        return
    from PIL import Image
    Image.MAX_IMAGE_PIXELS = None
    os.makedirs(args.cache, exist_ok=True)
    for e in entries:
        if args.only and e["id"].split(":")[1] not in args.only:
            continue
        src = fetch(e["url"], os.path.join(args.cache, e["key"] + ".jpg"))
        if src is None:
            continue
        img = Image.open(src).convert("RGB")
        if e.get("trim", not e["key"].startswith("met_")):
            img = trim(img)
        out = crop(img, SIZES[e["kind"]], tuple(e.get("focus", (0.5, 0.4))), e.get("zoom", 1.0))
        out = tone(out)
        path = os.path.join(ROOT, "art", e["kind"], e["id"].replace(":", "--") + ".jpg")
        out.save(path, quality=86, optimize=True)
        print(path)


if __name__ == "__main__":
    main()
