"""Themed AI art (2026-12-05): every Worlds Beyond card, relic and star power and every boss loot picture has a
hand-written themed look (tools/art/themed_looks/*.json, tools/art/themed_star_motifs.json), the looks name only
real content, and the shipped pictures exist. The art list test in test_content.py checks banned words and sizes."""
import csv
import glob
import json
import os
import subprocess
import sys
import tempfile

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ART_TOOLS = os.path.join(ROOT, "tools", "art")


def _entries(pattern, kind):
    out = []
    for path in sorted(glob.glob(os.path.join(ROOT, pattern))):
        out += json.load(open(path, encoding="utf-8")).get(kind, [])
    return out


def _real(cid):
    return "@" not in cid and "~" not in cid


def _art_list():
    out = tempfile.mkdtemp()
    subprocess.run([sys.executable, os.path.join(ART_TOOLS, "make_art_list.py"), out], check=True, capture_output=True)
    return {r["id"]: r for r in csv.DictReader(open(os.path.join(out, "art_list.csv"), encoding="utf-8"))}


def _themed():
    sys.path.insert(0, ART_TOOLS)
    try:
        import make_art_list
    finally:
        sys.path.pop(0)
    return make_art_list


def test_every_beyond_and_loot_picture_has_a_themed_look():
    m = _themed()
    cards = [c["id"] for c in _entries("content/packs/beyond/cards/*.json", "cards") if _real(c["id"])]
    relics = [r["id"] for r in _entries("content/packs/beyond/relics/*.json", "relics")]
    loot = [c["id"] for c in _entries("content/base/cards/*.json", "cards") if c.get("loot")]
    assert len(cards) >= 600 and len(relics) >= 60 and len(loot) >= 18
    missing = [i for i in cards + relics + loot + ["base:relic_pit_hunters_fang", "base:power_treasure_hunters_hook"]
               if i not in m.THEMED]
    assert not missing, missing[:20]


def test_themed_looks_name_only_real_content():
    ids = {c["id"] for c in _entries("content/*/cards/*.json", "cards") + _entries("content/packs/*/cards/*.json", "cards")}
    ids |= {r["id"] for r in _entries("content/*/relics/*.json", "relics") + _entries("content/packs/*/relics/*.json", "relics")}
    ids |= {p["id"] for p in _entries("content/*/powers/*.json", "powers") + _entries("content/packs/*/powers/*.json", "powers")}
    for path in ["content/base/cards.json", "content/base/relics.json"]:
        d = json.load(open(os.path.join(ROOT, path), encoding="utf-8"))
        ids |= {e["id"] for e in d.get("cards", []) + d.get("relics", [])}
    for path in sorted(glob.glob(os.path.join(ART_TOOLS, "themed_looks", "*.json"))):
        d = json.load(open(path, encoding="utf-8"))
        prefix = d.get("prefix", "beyond:")
        named = [cid for ch in d.get("champions", {}).values() for cid in ch["forms"]]
        named += list(d.get("cards", {})) + list(d.get("relics", {})) + list(d.get("powers", {}))
        unknown = [prefix + n for n in named if prefix + n not in ids]
        assert not unknown, (os.path.basename(path), unknown)


def test_every_beyond_star_power_has_an_emblem_prompt_and_icon():
    rows = _art_list()
    stars = [p for p in _entries("content/packs/beyond/powers/*.json", "powers") if p.get("kind") == "star_power"]
    assert len(stars) >= 360
    for p in stars:
        row = rows[p["id"]]
        assert "emblem of a mystical power" in row["prompt"], p["id"]
        assert os.path.exists(os.path.join(ROOT, "art", "powers", p["id"].replace(":", "--") + ".jpg")), p["id"]


def test_no_museum_credits_or_tools_left():
    assert not glob.glob(os.path.join(ROOT, "assets", "credits", "art_*.json"))
    for gone in ["tools/art/beyond_art.py", "tools/art/boss_loot_art.py", "art/LICENSES_BEYOND.md", "art/LICENSES_BOSS_LOOT.md"]:
        assert not os.path.exists(os.path.join(ROOT, gone)), gone


def test_openai_batch_dry_run_skips_pictures_already_in_the_ledger(tmp_path):
    rows = _art_list()
    sheet = tmp_path / "list.csv"
    picked = [rows["beyond:ixa"], rows["beyond:ixa_2"]]
    with open(sheet, "w", newline="", encoding="utf-8") as f:
        w = csv.DictWriter(f, fieldnames=list(picked[0]))
        w.writeheader()
        w.writerows(picked)
    ledger = tmp_path / "ledger.jsonl"
    ledger.write_text(json.dumps({"id": "beyond:ixa", "category": picked[0]["category"], "ok": True, "cost": 0.04}) + "\n")
    out = subprocess.run([sys.executable, os.path.join(ART_TOOLS, "openai_batch.py"), "--csv", str(sheet), "--out",
                          str(tmp_path / "out"), "--ledger", str(ledger), "--cap", "1", "--dry-run"],
                         capture_output=True, text=True, check=True).stdout
    assert "1 to make (1 already in the ledger)" in out and "beyond:ixa_2" in out and "$0.04" in out
