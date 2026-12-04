"""Roster batch 10 source: the last two base-game champions, from docs/designs/champion_designs_pipeline2.md, designed fresh
(original names, numbers, text and looks; no card is a port of any existing game's card):
  Rosalind Vey (Chorale Hollow): swaps between two stances every Round End (Anthem rewards units, Dirge rewards spells).
  Hesper Vane (Gale Point): builds Charge every round and with every spell, then releases it all at once.
With these the base roster is 40; later champions go into content packs (Expansion 1).
Writes its own fragment files (content/base/<kind>/roster_batch10.json) and adds the champions and cards to every
adventure. Kept as a reference; the JSON wins after tuning (delete the fragment files and re-run to rebuild)."""
import json
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from roster_batch5 import unit, spell, ab, power, counter, perm, temp, art  # noqa: E402
import roster_batch7 as b7  # noqa: E402
from roster_batch7 import cmp, grant, dmg, heal, draw, when  # noqa: E402

FRAGMENT = "roster_batch10.json"
CARDS, POWERS, RELICS, DECKS, CHAMPS, CONSTS = [], [], [], [], [], []
b7.CARDS, b7.POWERS, b7.RELICS, b7.DECKS, b7.CHAMPS, b7.CONSTS = CARDS, POWERS, RELICS, DECKS, CHAMPS, CONSTS
champion = b7.champion


def c(name):
    return {"counter": name}


def reset(name):
    """Sets a custom counter back to 0."""
    return counter(name, {"sub": [0, c(name)]})


# ---------- Rosalind Vey (Chorale Hollow): two stances, one song ----------
HARMONY, HELD, KEY = "harmony", "held", "key_change"
IS_UNIT = {"type": "event_card_type", "card_type": "unit"}
IS_SPELL = {"type": "event_card_type", "card_type": "spell"}
ANTHEM_ON = {"type": "any", "conditions": [{"type": "champion_on_board", "card": "base:rosalind"},
                                           {"type": "champion_on_board", "card": "base:rosalind_2"}]}
DIRGE_ON = {"type": "any", "conditions": [{"type": "champion_on_board", "card": "base:rosalind_dirge"},
                                          {"type": "champion_on_board", "card": "base:rosalind_dirge_2"}]}


def swap(into):
    """Round End: switch stance unless Held (Held then drops by 1). Key Change switches at once."""
    return [ab("round_end", [{"op": "transform", "target": "self", "card": into}], conditions=[cmp(c(HELD), "<=", 0)]),
            ab("round_end", [counter(HELD, -1)], conditions=[cmp(c(HELD), ">=", 1)]),
            ab("spell_cast", [reset(KEY), {"op": "transform", "target": "self", "card": into}], conditions=[cmp(c(KEY), ">=", 1)])]


def chord(effects):
    """Chord: the first time each round you have played both a unit and a spell."""
    return [ab("round_start", [reset("chord_u"), reset("chord_s"), reset("chord_done")]),
            ab("card_played", [counter("chord_u")], conditions=[IS_UNIT]),
            ab("card_played", [counter("chord_s")], conditions=[IS_SPELL]),
            ab("card_played", [counter("chord_done")] + effects,
               conditions=[cmp(c("chord_u"), ">=", 1), cmp(c("chord_s"), ">=", 1), cmp(c("chord_done"), "<=", 0)])]


ANTHEM_TEXT = "When you play a unit, grant it +1|+0 this round and add 1 Harmony."
DIRGE_TEXT = "When you cast a spell, deal 1 to the weakest enemy and add 1 Harmony."
SWAP_TEXT = "Round End: switch to %s unless Held."
LEVEL_TEXT = " Level up: 5 Harmony."
anthem_play = ab("card_played", [temp("event_unit", 1, 0), counter(HARMONY)], conditions=[IS_UNIT])
dirge_cast = ab("spell_cast", [dmg("weakest_enemy", 1), counter(HARMONY)])

rosalind_dirge = art(unit("rosalind_dirge", "Rosalind, in Dirge", 3, 2, 5, DIRGE_TEXT + " " + (SWAP_TEXT % "Anthem") + LEVEL_TEXT,
                          abilities=[dirge_cast] + swap("base:rosalind"),
                          champion=True, token=True,
                          level_up={"counter": HARMONY, "at_least": 5, "into": "base:rosalind_dirge_2"}), "moon", 270)
rosalind_dirge_2 = art(unit("rosalind_dirge_2", "Rosalind, Requiem", 3, 4, 7,
                            "When you cast a spell, deal 1 to all enemies (twice each round). Chord (a unit and a spell in one round): "
                            "draw 1. " + (SWAP_TEXT % "Crescendo"),
                            abilities=[ab("spell_cast", [dmg("all_enemies", 1)], restriction={"per_round": 2})] + chord([draw(1)])
                            + swap("base:rosalind_2"),
                            champion=True, token=True), "moon", 270)
CARDS.extend([rosalind_dirge, rosalind_dirge_2])
CARDS.extend([
    art(spell("hold_the_note", "Hold the Note", 1, "burst", "Rosalind keeps her stance at the next Round End. Draw 1.",
              [counter(HELD), draw(1)]), "mirror", 290),
    art(unit("duet_busker", "Duet Busker", 2, 2, 2,
             "When summoned: If Rosalind is in Anthem or Crescendo, grant me +1|+1. Otherwise create a Spark in hand.",
             abilities=[ab("on_summon", [perm("self", 1, 1)], conditions=[ANTHEM_ON]),
                        ab("on_summon", [{"op": "create", "card": "base:spark"}], conditions=[{"type": "not", "condition": ANTHEM_ON}])]),
        "banner", 300),
    art(spell("minor_fall", "Minor Fall", 2, "fast", "Deal 2 to an enemy. Add 1 Harmony.", [dmg("chosen", 2), counter(HARMONY)], "enemy_unit"),
        "moon", 240),
    art(spell("major_lift", "Major Lift", 2, "burst", "Grant an ally +2|+2 this round. Add 1 Harmony.", [temp("chosen", 2, 2), counter(HARMONY)],
              "ally_unit"), "sun", 50),
    art(spell("key_change", "Key Change", 0, "burst", "Rosalind switches stance now. Add 1 Harmony.", [counter(KEY), counter(HARMONY)]),
        "spiral", 280),
])
champion("rosalind", "Rosalind Vey", "Two-Key Bard", "Chorale Hollow",
         "Rosalind plays one song: in a major key for the living and in a minor key for the dead. She has played it at a thousand weddings "
         "and a thousand wakes, and she still has not decided which is the real version.", {"adventures_won": 2},
         art(unit("rosalind", "Rosalind Vey", 3, 3, 4, ANTHEM_TEXT + " " + (SWAP_TEXT % "Dirge") + LEVEL_TEXT,
                  abilities=[anthem_play] + swap("base:rosalind_dirge"),
                  champion=True, level_up={"counter": HARMONY, "at_least": 5, "into": "base:rosalind_2"}), "sun", 45),
         art(unit("rosalind_2", "Rosalind, Crescendo", 3, 5, 6,
                  "When you play a unit, grant it +1|+1. Chord (a unit and a spell in one round): Rally. " + (SWAP_TEXT % "Requiem"),
                  abilities=[ab("card_played", [perm("event_unit", 1, 1)], conditions=[IS_UNIT])] + chord([{"op": "rally"}])
                  + swap("base:rosalind_dirge_2"),
                  champion=True, token=True), "sun", 45),
         {"base:rosalind": 2, "base:hold_the_note": 3, "base:duet_busker": 3, "base:minor_fall": 3, "base:major_lift": 3, "base:key_change": 2,
          "base:banner_squire": 2, "base:scribe": 3, "base:troll": 2, "base:shieldbearer": 2, "base:duelist": 2},
         power("relic_tuning_fork", "Tuning Fork", "Rosalind only. Game Start: Create a Hold the Note in hand. Round Start: Add 1 Harmony.",
               [ab("game_start", [{"op": "create", "card": "base:hold_the_note"}]), ab("round_start", [counter(HARMONY)])], rarity="epic"),
         [power("star_rosalind_1", "Overture I", "Game Start: Add 1 Harmony.", [ab("game_start", [counter(HARMONY)])]),
          power("star_rosalind_3", "Overture III",
                "Game Start: Add 2 Harmony. Round Start: If Rosalind is in Dirge or Requiem, gain 1 spell mana; in Anthem or Crescendo, "
                "grant your weakest ally +1|+0.",
                [ab("game_start", [counter(HARMONY, 2)]),
                 ab("round_start", [{"op": "gain_spell_mana", "amount": 1}], conditions=[DIRGE_ON]),
                 ab("round_start", [perm("weakest_ally", 1, 0)], conditions=[ANTHEM_ON])]),
          power("star_rosalind_6", "Grand Finale", "Round End: If you played both a unit and a spell this round, grant all allies +1|+1.",
                [ab("round_start", [reset("gf_u"), reset("gf_s")]),
                 ab("card_played", [counter("gf_u")], conditions=[IS_UNIT]),
                 ab("card_played", [counter("gf_s")], conditions=[IS_SPELL]),
                 ab("round_end", [perm("all_allies", 1, 1)], conditions=[cmp(c("gf_u"), ">=", 1), cmp(c("gf_s"), ">=", 1)])])],
         "base:duet_busker", ("base:item_spellward_charm", "Spellward Charm"), "base:hold_the_note", "base:power_war_banner",
         ["base:duet_busker", "base:major_lift"],
         ("base:major_lift", "base:item_insight_rune", "Your Major Lifts start with Insight Rune (also draw 1)"))

# ---------- Hesper Vane (Gale Point): store the storm, release it at once ----------
CHARGE = "charge"
HALF = {"min": [5, {"div": [c(CHARGE), 2]}]}
RELEASE_TO = lambda target: [dmg(target, c(CHARGE)), dmg("enemy_nexus", HALF), reset(CHARGE)]
CARDS.extend([
    art(spell("open_the_lamp", "Open the Lamp", 2, "slow",
              "Spend all your Charge: deal that much to an enemy and half (up to 5) to the enemy Nexus. If you spent 6 or more, draw 1.",
              [when(draw(1), [cmp(c(CHARGE), ">=", 6)])] + RELEASE_TO("chosen"),
              "enemy_unit"), "sun", 55),
    art(spell("catch_the_bolt", "Catch the Bolt", 1, "burst", "Add 2 Charge.", [counter(CHARGE, 2)]), "sun", 60),
    art(unit("storm_kite", "Storm Kite", 2, 2, 3, "Round Start: Add 1 Charge.", abilities=[ab("round_start", [counter(CHARGE)])]), "wave", 205),
    art({"id": "base:copper_rod", "name": "Copper Rod", "type": "equipment", "cost": 1, "power": 1, "health": 0, "keywords": [],
         "text": "When equipped: Add 2 Charge.", "abilities": [ab("on_equip", [counter(CHARGE, 2)])]}, "anvil", 30),
    art(unit("lamp_warden", "Lamp Warden", 4, 4, 5, "When summoned: If you have 5 or more Charge, grant me +2|+0 and Barrier.",
             abilities=[ab("on_summon", [perm("self", 2, 0), grant("self", "barrier")], conditions=[cmp(c(CHARGE), ">=", 5)])]), "lantern", 50),
])
champion("hesper", "Hesper Vane", "Lamplighter", "Gale Point",
         "The lighthouse at Gale Point burns on caught lightning, not oil. In every storm Hesper climbs the tower with a copper rod and fills "
         "the great lamp, bolt by bolt. Ships see the light from a hundred miles away. Only Hesper knows how much is still stored up there.",
         {"adventures_won": 2},
         art(unit("hesper", "Hesper Vane", 3, 3, 5,
                  "Round Start: Add 1 Charge. When you cast a spell, add 1 Charge. Level up: you have 8 Charge stored.",
                  abilities=[ab("round_start", [counter(CHARGE)]), ab("spell_cast", [counter(CHARGE)])],
                  champion=True, level_up={"counter": CHARGE, "at_least": 8, "into": "base:hesper_2"}), "sun", 55),
         art(unit("hesper_2", "Hesper, the Lamp Unbound", 3, 5, 7,
                  "Round Start: Add 2 Charge. When you cast a spell, add 1 Charge. Round End: With 10 or more Charge, spend it all: deal that "
                  "much to the strongest enemy and half (up to 5) to the enemy Nexus. With 15 or more, hit all enemies instead.",
                  abilities=[ab("round_start", [counter(CHARGE, 2)]), ab("spell_cast", [counter(CHARGE)]),
                             ab("round_end", RELEASE_TO("all_enemies"), conditions=[cmp(c(CHARGE), ">=", 15)]),
                             ab("round_end", RELEASE_TO("strongest_enemy"), conditions=[cmp(c(CHARGE), ">=", 10)])],
                  champion=True, token=True), "sun", 55),
         {"base:hesper": 2, "base:open_the_lamp": 3, "base:catch_the_bolt": 3, "base:storm_kite": 3, "base:copper_rod": 2, "base:lamp_warden": 2,
          "base:shieldbearer": 3, "base:troll": 3, "base:oathstone_golem": 2, "base:chill": 2, "base:ward": 2},
         power("relic_glass_lamp_heart", "Glass Lamp-Heart",
               "Hesper only. Game Start: Add 3 Charge. Round Start: If you have 6 or more Charge, grant your strongest ally +0|+2 this round.",
               [ab("game_start", [counter(CHARGE, 3)]), ab("round_start", [temp("strongest_ally", 0, 2)], conditions=[cmp(c(CHARGE), ">=", 6)])],
               rarity="epic"),
         [power("star_hesper_1", "Stored Storm I", "Game Start: Add 2 Charge.", [ab("game_start", [counter(CHARGE, 2)])]),
          power("star_hesper_3", "Stored Storm III", "Game Start: Add 3 Charge and create an Open the Lamp in hand.",
                [ab("game_start", [counter(CHARGE, 3), {"op": "create", "card": "base:open_the_lamp"}])]),
          power("star_hesper_6", "Crackling Air", "Round Start: If you have 8 or more Charge, deal 1 to all enemies.",
                [ab("round_start", [dmg("all_enemies", 1)], conditions=[cmp(c(CHARGE), ">=", 8)])])],
         "base:storm_kite", ("base:item_padded_vest", "Padded Vest"), "base:catch_the_bolt", "base:power_mana_well",
         ["base:storm_kite", "base:catch_the_bolt"],
         ("base:open_the_lamp", "base:item_thrift_rune", "Your Open the Lamp cards start with Thrift Rune (cost 1 less)"))

NEW_POOL_CARDS = [x["id"] for x in CARDS if not x.get("token") and not x.get("champion")]


def write_fragment(kind, entries):
    os.makedirs(b7.B + kind, exist_ok=True)
    path = b7.B + kind + "/" + FRAGMENT
    json.dump({"schema_version": 1, kind: entries}, open(path, "w"), indent=2, ensure_ascii=False)
    open(path, "a").write("\n")
    print(path, len(entries))


if __name__ == "__main__":
    for kind, entries in [("cards", CARDS), ("powers", POWERS), ("relics", RELICS), ("decks", DECKS), ("champions", CHAMPS),
                          ("constellations", CONSTS)]:
        write_fragment(kind, entries)
    B = b7.B
    adv = json.load(open(B + "adventures.json"))
    for a in adv["adventures"]:
        for ch in CHAMPS:
            if ch["id"] not in a["champions"]:
                a["champions"].append(ch["id"])
        pool = a["pools"]["cards"]
        for cid in NEW_POOL_CARDS:
            if cid not in pool:
                pool.append(cid)
    json.dump(adv, open(B + "adventures.json", "w"), indent=2, ensure_ascii=False)
    open(B + "adventures.json", "a").write("\n")
