"""The card power curve (tools/card_curve.py): every player card at or above the floor, enemy-only cards under the
ceiling, and the scorer itself behaves (2026-12-05 card power audit)."""
import copy
import pathlib
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "tools"))
import card_curve as cc          # noqa: E402
import card_power_pass as cpp    # noqa: E402


def test_every_card_inside_its_band():
    assert cc.check() == []


def test_allow_list_names_real_cards_with_reasons():
    db = cc.Db()
    for cid, why in cc.ALLOW.items():
        assert cid in db.cards, cid
        assert len(why) > 10, cid


def test_scores_grow_with_stats_and_keywords():
    db = cc.Db()
    sc = cc.Scorer(db)
    base = {"id": "t:a", "name": "A", "type": "unit", "cost": 2, "power": 2, "health": 2, "keywords": [], "abilities": []}
    bigger = dict(base, id="t:b", power=3, health=3)
    keyword = dict(base, id="t:c", keywords=["elusive"])
    s = lambda c: sc.score(c)[0]
    assert s(bigger) > s(base)
    assert s(keyword) > s(base)
    spell = {"id": "t:s", "name": "S", "type": "spell", "cost": 1, "speed": "fast",
             "effects": [{"op": "damage", "amount": 2, "target": "chosen"}], "text": "Deal 2 to a unit."}
    more = copy.deepcopy(spell)
    more["id"] = "t:s2"
    more["effects"][0]["amount"] = 3
    assert s(more) > s(spell)


def test_sides_find_player_and_enemy_cards():
    db = cc.Db()
    assert "base:recruit" in db.player          # in starter decks
    assert "base:pyre" in db.enemy and "base:pyre" not in db.player   # only in an enemy deck


def test_pass_rewrites_text_with_numbers():
    card = {"id": "t:x", "type": "spell", "cost": 2, "text": "Deal 2 to a unit. Grant an ally +1|+1.",
            "effects": [{"op": "damage", "amount": 2, "target": "chosen"},
                        {"op": "buff", "power": 1, "health": 1, "target": "chosen"}]}
    assert cpp.bump_once(card, +1)
    assert card["text"] == "Deal 3 to a unit. Grant an ally +2|+2."
    assert card["effects"][0]["amount"] == 3
    bad = {"id": "t:y", "type": "spell", "cost": 2, "text": "Hurt something.",
           "effects": [{"op": "damage", "amount": 2, "target": "chosen"}]}
    assert not cpp.bump_once(bad, +1)
    assert bad["effects"][0]["amount"] == 2     # unchanged when the text can't follow
