"""Pictures for the boss loot cards, Kael's signature relic and the Treasure Hunter's Hook power, from public-domain
museum artworks (Art Institute of Chicago, CC0). Same pipeline as tools/art/beyond_art.py (download, trim, crop, tone);
tools/art/boss_loot_art.json lists each picture with its source page and licence. No AI generation, no paid service.

    python tools/art/boss_loot_art.py            # download (cached), crop, tone, write art/ and the credits
    python tools/art/boss_loot_art.py --credits  # only rewrite the credits

Originals are cached in /mnt/project-files/art/free_sources/boss_loot/ (or --cache DIR)."""
import argparse
import json
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import beyond_art as B  # noqa: E402

MANIFEST = os.path.join(os.path.dirname(os.path.abspath(__file__)), "boss_loot_art.json")
SIZES = {"cards": (704, 905), "relics": (512, 512), "powers": (512, 512)}


def credits(entries):
    lines = ["# Boss loot, signature relic and power pictures: credits", "",
             "Public-domain artworks released as CC0 by the Art Institute of Chicago. No licence fee, no attribution",
             "required; we credit them anyway. Cropped, resized and lightly toned by tools/art/boss_loot_art.py.", "",
             "| Game picture | Artwork | Artist | Date | Collection | Licence |", "|---|---|---|---|---|---|"]
    for e in entries:
        artist = " ".join(str(e["artist"]).split()).replace("|", "/")
        title = " ".join(str(e["title"]).split()).replace("|", "/")
        lines.append("| %s/%s | [%s](%s) | %s | %s | %s | %s |" % (e["kind"], e["id"].replace(":", "--"), title, e["page"], artist,
                                                                  e["date"], e["source"], e["license"]))
    with open(os.path.join(B.ROOT, "art", "LICENSES_BOSS_LOOT.md"), "w", encoding="utf-8") as f:
        f.write("\n".join(lines) + "\n")
    out = {"title": "Boss loot pictures", "note": "Public-domain artworks released as CC0 by the museums that hold them.",
           "credits": [{"picture": e["kind"] + "/" + e["id"], "id": e["id"], "title": " ".join(str(e["title"]).split()),
                        "artist": " ".join(str(e["artist"]).split()), "date": e["date"], "source": e["source"],
                        "license": e["license"], "page": e["page"]} for e in entries]}
    with open(os.path.join(B.ROOT, "assets", "credits", "art_boss_loot.json"), "w", encoding="utf-8") as f:
        json.dump(out, f, indent=1, ensure_ascii=False)
        f.write("\n")


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--cache", default="/mnt/project-files/art/free_sources/boss_loot")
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
        src = B.fetch(e["url"], os.path.join(args.cache, e["key"] + ".jpg"))
        if src is None:
            continue
        img = Image.open(src).convert("RGB")
        if e.get("trim", True):
            img = B.trim(img)
        out = B.tone(B.crop(img, SIZES[e["kind"]], tuple(e.get("focus", (0.5, 0.4))), e.get("zoom", 1.0)))
        path = os.path.join(B.ROOT, "art", e["kind"], e["id"].replace(":", "--") + ".jpg")
        out.save(path, quality=86, optimize=True)
        print(path)


if __name__ == "__main__":
    main()
