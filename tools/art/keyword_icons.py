"""Keyword icon list: one original emblem per keyword, in one shared style that reads at 20-32 px.
Writes rows in the art list format (category "keywords", file keywords/<pack>--<id>.png) for generate_art.py:

  python tools/art/keyword_icons.py /tmp/icons.csv
  python tools/art/generate_art.py --backend openai --csv /tmp/icons.csv --out <full-size folder> --quality low
  python tools/art/shrink_art.py <full-size folder> --only keywords      (128 px PNGs in art/keywords)

Every keyword in content/base/keywords.json needs a GLYPHS entry (a test checks)."""
import csv
import json
import os
import sys

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
STYLE = ("game interface keyword icon, one single bold simple symbol, flat engraved gold and ivory emblem on a plain dark round badge, "
         "thick clean silhouette, strong contrast, centered with generous margin, minimal detail, readable at very small size, "
         "consistent icon set style")
NEGATIVE = "text, letters, words, numbers, watermark, signature, logo, frame, multiple symbols, busy background, photo, scene"

# keyword id -> the symbol (our own designs; no game's icons copied)
GLYPHS = {
    "challenger": "a gauntlet pointing forward with a small target ring",
    "vulnerable": "a cracked round shield with a red crosshair",
    "overwhelm": "a heavy hammer smashing through a thin wall",
    "quick_attack": "a sword with three speed lines behind it",
    "double_attack": "two crossed swords striking at once",
    "tough": "a thick riveted iron plate",
    "barrier": "a glowing dome bubble",
    "spellshield": "a small shield with a star rune deflecting a spark",
    "regeneration": "a green leaf curling in a circle with an arrow",
    "lifesteal": "a red droplet flowing into a heart",
    "elusive": "a faint cloaked silhouette fading into mist",
    "fearsome": "a snarling skull with glowing eyes",
    "ephemeral": "an hourglass made of blue smoke",
    "last_breath": "a candle flame being blown out with a wisp of smoke",
    "fury": "a clenched fist wreathed in red flame",
    "scout": "a spyglass",
    "immobile": "a heavy chain and padlock",
    "cant_block": "a broken shield split in two",
    "deep": "an anchor sinking with bubbles",
    "attune": "a small crystal with three orbiting sparks",
    "hallowed": "a winged halo",
    "impact": "a starburst crack on stone",
    "fated": "a single thread tied in a knot with a glint",
    "corrupted": "a dripping purple ooze drop",
    "formidable": "a tower shield used as a weapon with a spike",
    "titanic": "a giant footprint pressing into the ground",
    "brash": "a ram's head charging",
    "deathless": "a skull with a laurel wreath",
    "spirit": "a ghostly flame with eyes",
    "gloom": "a dark storm cloud over a small flame",
    "augment": "a gear with a plus sign",
    "evolve": "a seed splitting into a spiral sprout",
    "lurk": "two eyes peering from dark water",
    "support": "two hands lifting a sword upward",
    "oathbound": "a sword held upright by two clasped hands",
    "rivalry": "two clashing helmets facing each other",
    "legacy": "a crown resting on an open book",
    "sunder": "an axe splitting a stone block",
    "bloom": "an opening flower bud with three petals",
    "wither": "a drooping dead leaf with grey spots",
    "ember": "a glowing coal with rising sparks",
    "brood": "a cluster of three small eggs",
    "pickpocket": "a hand slipping a coin out of a pouch",
    "fickle": "a will-o-wisp flame drifting between two arrows pointing opposite ways",
    "reflect": "a hand mirror showing a second faint figure",
    "hushed": "a finger raised to closed lips above a small snowflake",
    "clamour": "a horn blasting three curved sound waves",
    "masquerade": "three identical masquerade masks fanned out",
    "mask": "a single cracked porcelain mask",
    "muster": "a war horn with sound rings",
    "herald": "a long trumpet with a hanging banner",
    "echo_of_legend": "a star with three fading echo rings",
    "mantle": "a cloak draped over shoulders with a clasp",
    "warcry": "an open shouting mouth with sound waves",
    "afterimage": "a running figure with two fading copies behind it",
    "brimming": "an overflowing goblet spilling over its rim",
    "undertow": "a curling wave pulling backward",
    "grudge": "a dagger stuck in a heart-shaped stone",
    "momentum": "a boulder rolling down a slope with motion lines",
    "thorns": "a thorny vine coiled in a ring",
    "martyr": "a broken sword laid on a pillow with a glow",
    "scavenger": "a vulture's head",
    "omen": "an all-seeing eye inside a crescent moon",
    "spellbound": "an open spellbook with a swirl rising",
    "ascendant": "an arrow rising through three steps",
    "inspire": "a raised torch with a bright flame",
}


def rows(pack="base"):
    kws = json.load(open(os.path.join(ROOT, "content", pack, "keywords.json"), encoding="utf-8"))["keywords"]
    out = []
    for k in kws:
        glyph = GLYPHS.get(k["id"])
        if not glyph:
            continue
        out.append({"category": "keywords", "what": "keyword icon", "id": "%s:%s" % (pack, k["id"]), "name": k["name"],
                    "file": "keywords/%s--%s.png" % (pack, k["id"]), "size": "1024x1024", "shown_as": "keyword icon (20-32 px)",
                    "prompt": "%s: %s" % (STYLE, glyph), "negative": NEGATIVE, "pack": pack})
    return out


if __name__ == "__main__":
    path = sys.argv[1] if len(sys.argv) > 1 else "keyword_icons.csv"
    r = rows()
    with open(path, "w", newline="", encoding="utf-8") as f:
        w = csv.DictWriter(f, fieldnames=list(r[0].keys()))
        w.writeheader()
        w.writerows(r)
    print("%d icons -> %s" % (len(r), path))
