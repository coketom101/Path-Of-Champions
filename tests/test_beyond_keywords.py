"""Every Worlds Beyond champion has its own pack keyword (Thomas, 2026-12-05): the champion card prints one,
or its abilities grant or load one (Bounty, Infest, Rounds, Bonded, Ascended are planted on other units)."""
import glob
import json
import os

PACK = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "content", "packs", "beyond")


def _entries(kind):
    out = []
    for path in sorted(glob.glob(os.path.join(PACK, kind, "*.json"))):
        with open(path) as f:
            out += json.load(f).get(kind, [])
    return out


def test_every_beyond_champion_has_a_pack_keyword():
    keywords = {k["id"] for k in _entries("keywords")}
    cards = {c["id"]: c for c in _entries("cards")}
    missing = []
    for champ in _entries("champions"):
        card = cards[champ["card"]]
        text = json.dumps(card)
        if not any(k in card.get("keywords", []) or '"%s"' % k in text for k in keywords):
            missing.append(champ["id"])
    assert not missing, "champions without a pack keyword: %s" % missing


def test_retrofit_keywords_have_tooltips():
    for k in _entries("keywords"):
        assert k.get("name") and len(k.get("text", "")) > 20, k["id"]
