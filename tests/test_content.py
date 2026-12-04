import copy, json, pathlib, re, sys
ROOT = pathlib.Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "tools"))
from validate_content import SCHEMA, load, validate, validate_pack

PACK = ROOT / "content/base"
def docs():
    return [load(PACK, "cards")] + [load(PACK, k)[k] for k in ("decks", "powers", "encounters")]

def test_base_pack_valid():
    assert validate_pack(PACK) == []

def test_rejects_unknown_operation():
    d = docs(); next(c for c in d[0]["cards"] if c["type"] == "spell")["effects"][0]["op"] = "run_script"
    assert validate(*d)

def test_rejects_missing_reference():
    d = docs(); d[1][0]["cards"]["base:nope"] = d[1][0]["cards"].pop("base:spark")
    assert any("base:nope" in e for e in validate(*d))

def test_rejects_wrong_deck_size():
    d = docs(); d[1][0]["cards"]["base:spark"] = 1
    assert any("30" in e for e in validate(*d))

def test_rejects_bad_power():
    d = docs(); d[2][0]["abilities"][0]["trigger"] = "whenever"
    assert validate(*d)

def test_schema_vocabulary_matches_engine():
    src = (ROOT / "src/engine/effects.gd").read_text()
    for op in SCHEMA["$defs"]["effect"]["properties"]["op"]["enum"]:
        assert f'"{op}"' in src, op
    for t in SCHEMA["$defs"]["effect"]["properties"]["target"]["enum"]:
        assert f'"{t}"' in src, t
    engine = (ROOT / "src/engine/combat.gd").read_text()
    for spec in SCHEMA["$defs"]["card"]["properties"]["target"]["enum"]:
        assert f'"{spec}"' in engine, spec
    for t in SCHEMA["$defs"]["ability"]["properties"]["trigger"]["enum"]:
        assert f'"{t}"' in engine, t

def card(d, card_id):
    return next(c for c in d[0]["cards"] if c["id"] == card_id)

def test_rejects_equipment_without_stats():
    d = docs(); del card(d, "base:iron_edge")["health"]
    assert validate(*d)

def test_rejects_landmark_with_power():
    d = docs(); card(d, "base:pyre")["power"] = 3
    assert validate(*d)

def test_rejects_unit_effect_on_landmark_target():
    d = docs(); card(d, "base:hasten")["effects"] = [{"op": "damage", "target": "chosen", "amount": 1}]
    assert any("cannot use" in e for e in validate(*d))

def test_rejects_countdown_trigger_without_countdown():
    d = docs(); del card(d, "base:pyre")["countdown"]
    assert any("needs a countdown" in e for e in validate(*d))

def test_every_keyword_has_a_description():
    described = {k["id"] for k in load(PACK, "keywords")["keywords"]}
    assert described == set(SCHEMA["$defs"]["keyword"]["enum"])

def defined(path):
    src = (ROOT / path).read_text()
    return set(re.findall(r"(?m)^(?:static )?func (\w+)", src)) | set(re.findall(r"(?m)^(?:var|const) (\w+)", src))

def test_cross_script_references_exist():
    # Catches misspelt method or member names without needing Godot.
    checks = [("src/engine/combat.gd", r"\b(?:game|g)\.(\w+)", ["src/ui/main.gd", "src/ui/card_view.gd", "tests/run_tests.gd"]),
              ("src/engine/combat.gd", r"\bc\.(\w+)", ["src/ai/ai_player.gd", "src/engine/effects.gd"]),
              ("src/ui/card_view.gd", r"\bCardView\.(\w+)", ["src/ui/main.gd"]),
              ("src/ui/main.gd", r"\bui\.(\w+)", ["tests/run_tests.gd"])]
    builtin = {"new", "free"}
    for owner, pattern, users in checks:
        for user in users:
            missing = set(re.findall(pattern, (ROOT / user).read_text())) - defined(owner) - builtin
            assert not missing, f"{user} uses names missing from {owner}: {missing}"

def test_nullable_functions_declare_variant():
    # Godot 4.7 can infer "null" as the return type of an untyped function and then refuse to compile callers.
    for f in ROOT.rglob("*.gd"):
        for block in re.split(r"(?m)^(?=(?:static )?func )", f.read_text()):
            if re.search(r"\breturn null\b", block):
                assert "-> Variant:" in block.splitlines()[0], f"{f.name}: {block.splitlines()[0]}"

def test_script_resource_paths_exist():
    for f in list(ROOT.rglob("*.gd")) + list(ROOT.rglob("*.tscn")) + [ROOT / "project.godot"]:
        for path in re.findall(r'"res://([^"]+\.(?:gd|tscn))"', f.read_text()):
            assert (ROOT / path).is_file(), path

def adv_docs():
    return docs() + [load(PACK, k)[k] for k in ("adventures", "relics", "champions", "progression", "constellations", "economy")]

def test_adventure_rejects_broken_route():
    d = adv_docs(); d[4][0]["nodes"][0]["next"] = ["nowhere"]
    assert any("nowhere" in e for e in validate(*d))

def test_adventure_rejects_unreachable_and_loops():
    d = adv_docs(); nodes = d[4][0]["nodes"]
    nodes.append({"id": "lost", "type": "gold", "x": 0, "y": 5, "next": []})
    nodes[-2]["next"] = ["a1"]  # boss leads back to the start
    errs = validate(*d)
    assert any("cannot be reached" in e for e in errs) and any("loops" in e for e in errs)

def test_adventure_rejects_bad_enemy_and_reward():
    d = adv_docs(); n = next(x for x in d[4][0]["nodes"] if x["type"] == "boss")
    n["enemy"]["deck"] = "base:missing"; n["reward"]["choose"] = "trinket"
    errs = validate(*d)
    assert any("enemy" in e for e in errs) and any("choose" in e for e in errs)

def test_starter_deck_size_rule():
    d = docs(); deck = next(x for x in d[1] if x.get("format") == "starter")
    deck["cards"] = {deck["champion"]: 3}
    assert any("starter" in e for e in validate(*d))

def test_rejects_bad_relic_and_champion():
    d = adv_docs()
    d[5][0]["rarity"] = "mythic"
    d[6][0]["starter_deck"] = "base:nope"
    d[6][0]["level_rewards"].append({"level": 60, "reward": {"teleport": 1}})
    errs = validate(*d)
    assert any("rarity" in e for e in errs) and any("starter deck" in e for e in errs)
    assert any("level from 2" in e for e in errs) and any("teleport" in e for e in errs)

def test_progression_needs_every_level():
    d = adv_docs(); d[7][0]["xp_to_next"] = d[7][0]["xp_to_next"][:10]
    assert any("xp_to_next" in e for e in validate(*d))

def test_constellation_checks():
    d = adv_docs(); nodes = d[8][0]["nodes"]
    nodes[0]["requires"] = ["s6"]  # loop: s1 needs s6, which needs s1 through the chain
    nodes[1]["cost"] = {"diamonds": 5}
    errs = validate(*d)
    assert any("loop" in e for e in errs) and any("diamonds" in e for e in errs)


def test_art_list_covers_content_and_names_no_one():
    import csv, subprocess, tempfile, json, os
    root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    out = tempfile.mkdtemp()
    subprocess.run(["python3", os.path.join(root, "tools", "art", "make_art_list.py"), out], check=True, capture_output=True)
    rows = list(csv.DictReader(open(os.path.join(out, "art_list.csv"), encoding="utf-8")))
    ids = {r["id"] for r in rows}
    cards = json.load(open(os.path.join(root, "content", "base", "cards.json")))["cards"]
    relics = json.load(open(os.path.join(root, "content", "base", "relics.json")))["relics"]
    assert all(c["id"] in ids for c in cards) and all(r["id"] in ids for r in relics)
    for r in rows:
        assert r["file"] == "%s/%s.png" % (r["category"], r["id"].replace(":", "--"))
        text = (r["prompt"] + " " + r["negative"]).lower()
        for banned in ["runeterra", "riot", "legends of", "astralab", "dragon ball", "ben 10", "clannad", "artstation", "greg rutkowski"]:
            assert banned not in text, (r["id"], banned)
        assert r["size"] in ("896x1152", "1024x1024", "1152x896")
