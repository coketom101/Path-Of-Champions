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
