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
    suites = [str(f.relative_to(ROOT)) for f in sorted((ROOT / "tests" / "suites").glob("*.gd"))]
    checks[0][2].extend(suites)
    checks[3][2].extend(suites)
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


def _mock_openai(responses):
    """A local stand-in for the image API: answers each POST with the next (status, body) and records requests."""
    import http.server, threading, base64 as b64
    seen = []
    class H(http.server.BaseHTTPRequestHandler):
        def log_message(self, *a):
            pass
        def do_POST(self):
            n = int(self.headers.get("Content-Length", 0))
            seen.append({"path": self.path, "auth": self.headers.get("Authorization"),
                         "body": json.loads(self.rfile.read(n))})
            status, body = responses.pop(0) if responses else (200, None)
            if body is None:
                body = {"data": [{"b64_json": b64.b64encode(b"\xff\xd8\xff fake jpeg").decode()}]}
            raw = json.dumps(body).encode()
            self.send_response(status)
            self.send_header("Content-Type", "application/json")
            self.send_header("Content-Length", str(len(raw)))
            self.end_headers()
            self.wfile.write(raw)
    srv = http.server.HTTPServer(("127.0.0.1", 0), H)
    threading.Thread(target=srv.serve_forever, daemon=True).start()
    return srv, seen


def test_art_generator_openai_backend(tmp_path, monkeypatch):
    sys.path.insert(0, str(ROOT / "tools" / "art"))
    import generate_art as ga
    rows = [
        {"category": "cards", "what": "champion", "id": "t:a", "name": "A", "file": "cards/t--a.png", "size": "896x1152", "prompt": "a lantern keeper", "negative": "text, watermark"},
        {"category": "cards", "what": "follower", "id": "t:b", "name": "B", "file": "cards/t--b.png", "size": "896x1152", "prompt": "a moth", "negative": ""},
        {"category": "relics", "what": "relic", "id": "t:c", "name": "C", "file": "relics/t--c.png", "size": "1024x1024", "prompt": "a ring", "negative": ""},
        {"category": "powers", "what": "power", "id": "t:d", "name": "D", "file": "powers/t--d.png", "size": "1024x1024", "prompt": "a flame", "negative": ""},
    ]
    csv_path = tmp_path / "list.csv"
    import csv as _csv
    with open(csv_path, "w", newline="", encoding="utf-8") as f:
        w = _csv.DictWriter(f, fieldnames=list(rows[0]))
        w.writeheader()
        w.writerows(rows)
    out = tmp_path / "art"
    (out / "cards").mkdir(parents=True)
    (out / "cards" / "t--b.webp").write_bytes(b"old")  # any extension counts as already made

    # the prompt carries the negative words; the body asks for a JPEG at the row's size
    body = ga.openai_body(rows[0], "m", "medium")
    assert body["prompt"] == "a lantern keeper Avoid: text, watermark." and body["size"] == "896x1152"
    assert body["output_format"] == "jpeg" and body["quality"] == "medium"
    # a test batch spreads over categories
    assert {r["category"] for r in ga.sample(rows, 3)} == {"cards", "relics", "powers"}

    monkeypatch.delenv("OPENAI_API_KEY", raising=False)
    args = ["--backend", "openai", "--csv", str(csv_path), "--out", str(out)]
    assert ga.main(args) == 1  # no key: stops before calling anything

    srv, seen = _mock_openai([(503, {"error": {"message": "busy"}})])
    monkeypatch.setenv("OPENAI_API_KEY", "sk-test")
    monkeypatch.setattr(ga.time, "sleep", lambda s: None)
    try:
        assert ga.main(args + ["--api-base", "http://127.0.0.1:%d/v1" % srv.server_port]) == 0
    finally:
        srv.shutdown()
    assert (out / "cards" / "t--a.jpg").read_bytes().startswith(b"\xff\xd8")
    assert (out / "relics" / "t--c.jpg").exists() and (out / "powers" / "t--d.jpg").exists()
    assert not (out / "cards" / "t--b.jpg").exists()  # skipped
    assert len(seen) == 4 and seen[0]["path"] == "/v1/images/generations"  # one retry after the 503
    assert seen[0]["auth"] == "Bearer sk-test"

    # a refused key or an empty account stops the whole run after one request
    for status, err in [(401, {"error": {"message": "bad key"}}), (429, {"error": {"code": "insufficient_quota", "message": "no"}})]:
        srv, seen = _mock_openai([(status, err)])
        try:
            rc = ga.main(args + ["--api-base", "http://127.0.0.1:%d/v1" % srv.server_port, "--redo", "t:a,t:c"])
        finally:
            srv.shutdown()
        assert rc == 2 and len(seen) == 1


def test_encounter_first_attacker_is_checked():
    d = docs()
    d[3][0]["first"] = "enemy"
    assert any("first must be" in e for e in validate(*d))
    for ok in (0, 1, "random"):
        d[3][0]["first"] = ok
        assert not any("first must be" in e for e in validate(*d))

def test_fragments_merge(tmp_path):
    from validate_content import load, content_files
    (tmp_path / "cards").mkdir()
    (tmp_path / "cards.json").write_text(json.dumps({"schema_version": 1, "cards": [{"id": "t:a"}]}))
    (tmp_path / "cards" / "b.json").write_text(json.dumps({"schema_version": 1, "cards": [{"id": "t:c"}]}))
    (tmp_path / "cards" / "a.json").write_text(json.dumps({"schema_version": 1, "cards": [{"id": "t:b"}]}))
    assert [f.name for f in content_files(tmp_path, "cards")] == ["cards.json", "a.json", "b.json"]
    assert [c["id"] for c in load(tmp_path, "cards")["cards"]] == ["t:a", "t:b", "t:c"]

# ---------- music ----------
from validate_content import validate_music, MUSIC_SLOTS

def music_doc():
    return load(PACK, "music")["music"]

def test_music_files_are_listed_imported_and_small():
    music = music_doc()
    listed = {m["file"] for m in music}
    folder = ROOT / "assets/music"
    on_disk = {p.relative_to(folder).as_posix() for p in folder.rglob("*.ogg")}
    assert listed == on_disk, "every .ogg in assets/music is a track in music.json and the other way round"
    for f in on_disk:
        assert (folder / (f + ".import")).is_file(), f"{f} needs its .import file so it is exported with the game"
    total = sum(p.stat().st_size for p in folder.rglob("*.ogg"))
    # 45 MB since the region music batch (2026-12-05); phones get mono 32 kbps copies (tools/android/stage_project.py).
    assert total < 45 * 1024 * 1024, f"music is {total / 1e6:.1f} MB; keep the repo small (re-encode at a lower quality)"
    assert len(music) >= 28 and all(m["license"] == "CC0" for m in music)
    for slot in MUSIC_SLOTS:
        assert any(slot in m.get("slots", []) for m in music), f"slot {slot} has a track"
    stingers = [m for m in music if set(m.get("slots", [])) & {"victory", "defeat"}]
    assert stingers and all(m.get("loop") is False for m in stingers), "stingers play once"
    assert any(m.get("loop_offset", 0) > 0 for m in music if "boss" in m.get("slots", [])), "the boss track has an intro before its loop"

def test_region_music_covers_every_region():
    music = music_doc()
    lore = json.loads((PACK / "codex" / "lore.json").read_text(encoding="utf-8"))["regions"]
    regions = ["Crimson Reach", "Iron Dominion", "Frostmere", "Gearhaven", "Cinderholt", "Hollowfen", "Saltspire",
               "Starweald", "Thornwild", "The Starfall", "The Moonward Isles", "Hikari Academy", "The Ashfall Frontier",
               "The Gaslit Veil", "The Gilded Necropolis"]
    for r in regions:
        assert r in lore, f"{r} is a region"
        assert any(r in m.get("regions", []) and "map" in m.get("region_slots", ["map"]) for m in music), f"{r} has map music"
    battle = [m for m in music if "battle" in m.get("region_slots", [])]
    assert len(battle) >= 12 and all(m["regions"] for m in battle), "most regions have battle music"
    sys.path.insert(0, str(ROOT / "tools" / "music"))
    import region_music
    listed = {m["id"] for m in music}
    assert all(region_music.entry(t)["id"] in listed for t in region_music.TRACKS), "regions.json matches the batch script"

def test_music_checks():
    music = music_doc()
    folder = ROOT / "assets/music"
    bad = copy.deepcopy(music)
    bad[0]["slots"] = ["lobby"]
    bad[1]["file"] = "../secret.ogg"
    bad[2]["license"] = "All rights reserved"
    bad[3]["extra"] = 1
    errs = validate_music(bad, folder)
    assert any("unknown slot lobby" in e for e in errs)
    assert any("../secret.ogg" in e for e in errs)
    assert any("All rights reserved" in e for e in errs)
    assert any("unknown field extra" in e for e in errs)
    adv = {"id": "x:adv", "music": {"boss": "base:music_nope", "map": music[0]["id"], "region": "Frost"},
           "nodes": [{"id": "a", "music": "final_boss"}, {"id": "b", "music": "base:music_gone"}]}
    errs = validate_music(music, folder, [adv], [{"id": "x:enc", "music": "boss"}, {"id": "x:enc2", "music": 3}])
    assert any("base:music_nope" in e for e in errs) and any("base:music_gone" in e for e in errs) and any("x:enc2" in e for e in errs)
    assert not any("x:enc:" in e or "node a" in e for e in errs)
    assert validate_music(music, folder) == []

# ---------- sound effects ----------
def test_sound_effect_files_are_listed_imported_and_credited():
    folder = ROOT / "assets/sfx"
    doc = json.loads((folder / "sfx.json").read_text(encoding="utf-8"))
    listed = {f for files in doc["sounds"].values() for f in files}
    on_disk = {p.name for p in folder.glob("*.ogg")}
    assert listed == on_disk, "every sound file is used and every used file exists"
    assert all((folder / (f + ".import")).is_file() for f in on_disk), "sound files are imported so they export"
    assert sum((folder / f).stat().st_size for f in on_disk) < 2 * 1024 * 1024, "sound effects stay small"
    for name in ("click", "draw", "play", "summon", "spell_burst", "spell_fast", "spell_slow", "attack", "block", "hit",
                 "nexus", "death", "level_up", "reward", "buy", "map_move"):
        assert doc["sounds"].get(name), f"{name} has files"
    assert doc["credits"] and all(c["license"] == "CC0" and c["source_url"].startswith("https://opengameart.org/content/") for c in doc["credits"])
    assert (folder / "CREDITS.md").is_file()


def test_keyword_audit_runs():
    sys.path.insert(0, str(ROOT / "tools"))
    from keyword_audit import audit
    report = audit(str(ROOT / "content/base"))
    assert report.startswith("Keywords:") and "Collectible units with a keyword" in report
    # Thomas's target: 60-70% of collectible units carry a keyword (keyword spread 1 reached it).
    pct = int(re.search(r"Collectible units with a keyword: \d+ of \d+ \((\d+)%", report).group(1))
    assert pct >= 60, report.splitlines()[2]


def test_keyword_icon_list_covers_every_keyword():
    import importlib.util
    spec = importlib.util.spec_from_file_location("keyword_icons", ROOT / "tools/art/keyword_icons.py")
    keyword_icons = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(keyword_icons)
    kws = [k["id"] for k in json.loads((ROOT / "content/base/keywords.json").read_text())["keywords"]]
    assert sorted(keyword_icons.GLYPHS) == sorted(kws)
    for k in kws:
        assert (ROOT / "art/keywords" / ("base--%s.png" % k)).exists(), k


def test_windows_build_ships_every_art_kind():
    # The Windows zip carries art/ beside the .exe; a hard-coded folder list once left out the keyword icons.
    script = (ROOT / "tools/windows/build_windows.sh").read_text()
    assert 'for src in art/*/' in script, "build_windows.sh must copy every art/<kind> folder"
    kinds = re.search(r'const KINDS = \[(.*?)\]', (ROOT / "src/content/art_folder.gd").read_text()).group(1)
    for kind in re.findall(r'"(\w+)"', kinds):
        assert (ROOT / "art" / kind).is_dir() or kind not in ("cards", "keywords"), kind
