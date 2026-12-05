"""Every champion has a Champion Mark of its own and no two marks are the same (tools/champion_marks.py)."""
import os
import subprocess
import sys

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
sys.path.insert(0, os.path.join(ROOT, "tools"))
import champion_marks  # noqa: E402


def test_champion_marks_check_passes():
    r = subprocess.run([sys.executable, "tools/champion_marks.py", "--check"], cwd=ROOT, capture_output=True, text=True)
    assert r.returncode == 0, r.stdout + r.stderr


def test_every_champion_has_exactly_one_mark():
    champs = champion_marks.all_champions()
    owners = {}
    for m in champion_marks.all_mark_entries():
        if m.get("champion"):
            owners.setdefault(m["champion"], []).append(m["id"])
    assert set(owners) == set(champs)
    assert all(len(v) == 1 for v in owners.values())


def test_duplicate_marks_are_caught(monkeypatch):
    twin = dict(champion_marks.MARKS[1], abilities=champion_marks.MARKS[0]["abilities"])
    monkeypatch.setattr(champion_marks, "MARKS", [champion_marks.MARKS[0], twin] + champion_marks.MARKS[2:])
    assert any("same abilities" in e for e in champion_marks.audit())
    monkeypatch.setattr(champion_marks, "MARKS", champion_marks.MARKS[1:])
    assert any("needs exactly one mark" in e for e in champion_marks.audit())


def test_mark_powers_never_join_adventure_pools():
    for d in champion_marks.pack_dirs():
        f = d / "powers" / "champion_marks.json"
        if f.exists():
            import json
            for p in json.loads(f.read_text(encoding="utf-8"))["powers"]:
                assert not p.get("universal") and "champion" not in p and p["archetype"] == "mark", p["id"]
