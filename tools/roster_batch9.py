"""Roster batch 9 source: the last three champions of docs/designs/champion_designs_pipeline1.md, designed fresh
(original names, numbers, text and looks; no card is a port of any existing game's card):
  Maren Quillwater (Wellmoor): every heal adds Mended; levelled, heals also hit the enemy Nexus.
  Anselm Rook (Ebbmarch): recall your own allies to replay their When summoned effects; each recall adds a Return.
  Oswin Drownbell (Brinechapel): Toss your own deck (never below 8 cards) to turn on Deep.
Writes its own fragment files (content/base/<kind>/roster_batch9.json) and adds the champions and cards to every
adventure. Kept as a reference; the JSON wins after tuning (delete the fragment files and re-run to rebuild)."""
import json
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from roster_batch5 import unit, spell, ab, power, counter, perm, temp, art  # noqa: E402
import roster_batch7 as b7  # noqa: E402
from roster_batch7 import cmp, grant, dmg, heal, draw, when  # noqa: E402

FRAGMENT = "roster_batch9.json"
CARDS, POWERS, RELICS, DECKS, CHAMPS, CONSTS = [], [], [], [], [], []
b7.CARDS, b7.POWERS, b7.RELICS, b7.DECKS, b7.CHAMPS, b7.CONSTS = CARDS, POWERS, RELICS, DECKS, CHAMPS, CONSTS
champion = b7.champion

# ---------- Maren Quillwater (Wellmoor): heal, and the water answers ----------
MENDED = "mended"
CARDS.extend([
    art(spell("poultice", "Poultice", 1, "burst", "Heal an ally 3 and grant it +0|+1.", [heal("chosen", 3), perm("chosen", 0, 1)], "ally_unit"),
        "lantern", 170),
    art(unit("spring_warden", "Spring Warden", 2, 1, 4, "When I survive damage, heal your Nexus 1.", kw=["tough"],
             abilities=[ab("on_survive_damage", [heal("own_nexus", 1)])]), "wave", 175),
    art(unit("bathhouse_orderly", "Bathhouse Orderly", 3, 2, 4, "When you heal, grant me +1|+0. Once each round.",
             abilities=[ab("you_heal", [perm("self", 1, 0)], restriction={"per_round": 1})]), "lantern", 160),
    art(spell("scalding_draught", "Scalding Draught", 3, "fast", "Deal 3 to a unit, then heal your Nexus 2.",
              [dmg("chosen", 3), heal("own_nexus", 2)], "any_unit"), "wave", 15),
    art(spell("tidewell_rite", "Tidewell Rite", 5, "slow", "Heal all allies 3 and your Nexus 3, then grant all allies +0|+2.",
              [heal("all_allies", 3), heal("own_nexus", 3), perm("all_allies", 0, 2)]), "wave", 180),
])
champion("maren", "Maren Quillwater", "Tidewell Physician", "Wellmoor",
         "Maren runs the bathhouse infirmary where Wellmoor's springs come up scalding. She keeps a ledger of every wound she has closed "
         "and says the world owes her for each one. When she calls the debt in, the water answers.", {},
         art(unit("maren", "Maren Quillwater", 3, 2, 3,
                  "When you heal an ally or your Nexus, add 1 Mended. Round End: Heal all allies 1. Level up: 6 Mended.",
                  abilities=[ab("you_heal", [counter(MENDED)]), ab("round_end", [heal("all_allies", 1)])],
                  champion=True, level_up={"counter": MENDED, "at_least": 6, "into": "base:maren_2"}), "wave", 175),
         art(unit("maren_2", "Maren, the Water Answers", 3, 4, 6,
                  "When you heal, deal 1 to the enemy Nexus (twice each round). Round End: Heal all allies 2.",
                  abilities=[ab("you_heal", [dmg("enemy_nexus", 1)], restriction={"per_round": 2}),
                             ab("round_end", [heal("all_allies", 2)])],
                  champion=True, token=True), "wave", 175),
         {"base:maren": 2, "base:poultice": 3, "base:spring_warden": 3, "base:bathhouse_orderly": 3, "base:scalding_draught": 2,
          "base:tidewell_rite": 2, "base:leech": 3, "base:troll": 2, "base:warm_meal": 2, "base:hearth_guard": 2,
          "base:village_lookout": 2, "base:shieldbearer": 2},
         power("relic_copper_lancet", "Copper Lancet", "Maren only. Game Start: Add 2 Mended. Round Start: Heal your Nexus 1.",
               [ab("game_start", [counter(MENDED, 2)]), ab("round_start", [heal("own_nexus", 1)])], rarity="epic"),
         [power("star_maren_1", "Mended I", "Game Start: Create a Poultice in hand.",
                [ab("game_start", [{"op": "create", "card": "base:poultice"}])]),
          power("star_maren_3", "Mended III", "Game Start: Create a Poultice in hand. The first time you heal each round, draw 1.",
                [ab("game_start", [{"op": "create", "card": "base:poultice"}]), ab("you_heal", [draw(1)], restriction={"per_round": 1})]),
          power("star_maren_6", "Spring Eternal", "When you heal an ally, grant it +1|+0. Twice each round.",
                [ab("you_heal", [perm("event_unit", 1, 0)], conditions=[{"type": "event_unit_is_ally"}], restriction={"per_round": 2})])],
         "base:spring_warden", ("base:item_blood_thorn", "Blood Thorn"), "base:tidewell_rite", "base:power_deep_roots",
         ["base:spring_warden", "base:poultice"],
         ("base:poultice", "base:item_insight_rune", "Your Poultices start with Insight Rune (also draw 1)"))

# ---------- Anselm Rook (Ebbmarch): send them out, bring them home stronger ----------
RETURNS = "returns"
OTHER = [{"type": "event_is_other"}]
CARDS.extend([
    art(spell("turning_tide", "Turning Tide", 1, "burst", "Recall an ally. It costs 1 less. Add 1 Return.",
              [{"op": "recall", "target": "chosen"}, {"op": "reduce_cost", "cards": "newest_hand_card", "amount": 1}, counter(RETURNS)],
              "ally_unit"), "wave", 200),
    art(unit("dockside_recruiter", "Dockside Recruiter", 2, 2, 2, "When summoned: Grant your weakest ally +1|+1.",
             abilities=[ab("on_summon", [perm("weakest_ally", 1, 1)])]), "banner", 205),
    art(unit("tide_pilot", "Tide-Pilot", 3, 2, 3, "When summoned: Deal 2 to the strongest enemy.",
             abilities=[ab("on_summon", [dmg("strongest_enemy", 2)])]), "wave", 190),
    art(unit("salt_cache", "Salt Cache", 1, 1, 2, "When summoned: Gain 1 spell mana.",
             abilities=[ab("on_summon", [{"op": "gain_spell_mana", "amount": 1}])]), "anvil", 210),
    art(spell("homecoming_feast", "Homecoming Feast", 5, "slow",
              "Recall all your other allies and add 1 Return for each. Units in your hand cost 1 less.",
              [counter(RETURNS, {"max": [0, {"sub": [{"count": "allies"}, 1]}]}), {"op": "recall", "target": "other_allies"},
               {"op": "reduce_cost", "cards": "hand_units", "amount": 1}]), "sun", 35),
])
champion("anselm", "Anselm Rook", "Harbourmaster", "Ebbmarch",
         "Ebbmarch's harbourmaster signs every ship out and insists on signing it back in. His crews leave on the long ebb and come home "
         "on the flood, every time with more to show for it. Nobody has ever seen Anselm leave the harbour.", {},
         art(unit("anselm", "Anselm Rook", 3, 3, 3,
                  "When summoned: Create a Turning Tide in hand. When you summon another ally, grant me +1|+0 this round. Level up: 3 Returns.",
                  abilities=[ab("on_summon", [{"op": "create", "card": "base:turning_tide"}]),
                             ab("ally_summoned", [temp("self", 1, 0)], conditions=OTHER)],
                  champion=True, level_up={"counter": RETURNS, "at_least": 3, "into": "base:anselm_2"}), "wave", 200),
         art(unit("anselm_2", "Anselm, High Tide", 3, 4, 5,
                  "When you summon another ally, grant it +1|+1. Round End: Create a Turning Tide in hand.",
                  abilities=[ab("ally_summoned", [perm("event_unit", 1, 1)], conditions=OTHER),
                             ab("round_end", [{"op": "create", "card": "base:turning_tide"}])],
                  champion=True, token=True), "wave", 200),
         {"base:anselm": 2, "base:turning_tide": 3, "base:dockside_recruiter": 3, "base:tide_pilot": 3, "base:salt_cache": 3,
          "base:homecoming_feast": 1, "base:homeward": 2, "base:scribe": 3, "base:lantern_ghost": 2, "base:echo_novice": 2},
         power("relic_harbour_logbook", "Harbour Logbook", "Anselm only. Round Start: Gain 1 spell mana.",
               [ab("round_start", [{"op": "gain_spell_mana", "amount": 1}])], rarity="epic"),
         [power("star_anselm_1", "Ebb and Flow I", "Game Start: Create a Turning Tide in hand.",
                [ab("game_start", [{"op": "create", "card": "base:turning_tide"}])]),
          power("star_anselm_3", "Ebb and Flow III",
                "Game Start: Create a Turning Tide in hand. When you summon an ally, grant it +0|+1. Once each round.",
                [ab("game_start", [{"op": "create", "card": "base:turning_tide"}]),
                 ab("ally_summoned", [perm("event_unit", 0, 1)], restriction={"per_round": 1})]),
          power("star_anselm_6", "High Water", "Round End: Create a Turning Tide in hand. It costs 0.",
                [ab("round_end", [{"op": "create", "card": "base:turning_tide"},
                                  {"op": "reduce_cost", "cards": "newest_hand_card", "amount": 1}])])],
         "base:tide_pilot", ("base:item_heros_mantle", "Hero's Mantle"), "base:homecoming_feast", "base:power_quick_study",
         ["base:tide_pilot", "base:salt_cache"],
         ("base:dockside_recruiter", "base:item_ember_heart", "Your Dockside Recruiters start with Ember Heart (When summoned: deal 1 to a random enemy)"))

# ---------- Oswin Drownbell (Brinechapel): toss your own deck, wake the Deep ----------
SAFE = [cmp({"count": "deck"}, ">", 8)]
DEEP_ON = [cmp({"count": "deck"}, "<=", 15)]
DEEP_OFF = [cmp({"count": "deck"}, ">", 15)]


def toss(n):
    """Toss n from the bottom of your own deck, only while it has more than 8 cards."""
    return when({"op": "toss", "amount": n}, SAFE)


CARDS.extend([
    art(unit("tidecell_novice", "Tide-Cell Novice", 1, 1, 2, "When summoned: Toss 2 (not below 8 cards in your deck).",
             abilities=[ab("on_summon", [toss(2)])]), "wave", 205),
    art(unit("drowned_choir", "Drowned Choir", 4, 3, 3, "Deep. When summoned: Toss 3 (not below 8 cards in your deck).", kw=["deep"],
             abilities=[ab("on_summon", [toss(3)])]), "lantern", 195),
    art(spell("sunken_toll", "Sunken Toll", 2, "fast", "Deal 2 to an enemy. If your deck has 15 or fewer cards, deal 4 instead.",
              [when(dmg("chosen", 2), DEEP_OFF), when(dmg("chosen", 4), DEEP_ON)], "enemy_unit"), "wave", 215),
    art(unit("barnacled_abbot", "Barnacled Abbot", 6, 5, 5, "Deep. When summoned: Toss 4 (not below 8 cards in your deck).", kw=["deep"],
             abilities=[ab("on_summon", [toss(4)])]), "maw", 190),
    art(spell("low_tide_prayer", "Low Tide Prayer", 3, "slow",
              "Grant all allies +1|+1. If your deck has 15 or fewer cards, +2|+2 instead.",
              [when(perm("all_allies", 1, 1), DEEP_OFF), when(perm("all_allies", 2, 2), DEEP_ON)]), "wave", 200),
])
champion("oswin", "Oswin Drownbell", "Bell-Warden", "Brinechapel",
         "When the sea rose over Brinechapel abbey, Oswin stayed in the tower and kept ringing the bell. He is still ringing it. Ships in "
         "fog hear it from somewhere under the water, and they turn for home.", {"adventures_won": 3},
         art(unit("oswin", "Oswin Drownbell", 3, 2, 4,
                  "When summoned and Round Start: Toss 2 (not below 8 cards in your deck). Level up: you have Tossed 12 cards.",
                  abilities=[ab("on_summon", [toss(2)]), ab("round_start", [toss(2)])],
                  champion=True, level_up={"counter": "cards_tossed", "at_least": 12, "into": "base:oswin_2"}), "lantern", 190),
         art(unit("oswin_2", "Oswin, the Bell Below", 3, 4, 5,
                  "Deep. Round Start: Toss 2 (not below 8 cards in your deck). When I attack: Grant your other allies +2|+0 this round.",
                  kw=["deep"],
                  abilities=[ab("round_start", [toss(2)]), ab("on_attack", [temp("other_allies", 2, 0)])],
                  champion=True, token=True), "lantern", 190),
         {"base:oswin": 2, "base:tidecell_novice": 3, "base:drowned_choir": 3, "base:sunken_toll": 3, "base:barnacled_abbot": 2,
          "base:low_tide_prayer": 2, "base:abyss_lurker": 3, "base:clear_the_clutter": 3, "base:shieldbearer": 2, "base:troll": 2,
          "base:scribe": 2},
         power("relic_cracked_abbey_bell", "Cracked Abbey Bell", "Oswin only. Game Start: Toss 4 and draw 1.",
               [ab("game_start", [toss(4), draw(1)])], rarity="epic"),
         [power("star_oswin_1", "Bell Below I", "Game Start: Toss 3.", [ab("game_start", [toss(3)])]),
          power("star_oswin_3", "Bell Below III",
                "Game Start: Toss 4. Round Start: If your deck has 15 or fewer cards, grant your strongest ally +1|+1.",
                [ab("game_start", [toss(4)]), ab("round_start", [perm("strongest_ally", 1, 1)], conditions=DEEP_ON)]),
          power("star_oswin_6", "The Tide Keeps Time",
                "Round End: If your deck has 5 or fewer cards, shuffle 3 Tide-Cell Novices into it.",
                [ab("round_end", [{"op": "shuffle_into_deck", "card": "base:tidecell_novice", "count": 3}],
                    conditions=[cmp({"count": "deck"}, "<=", 5)])])],
         "base:drowned_choir", ("base:item_ram_plating", "Ram Plating"), "base:barnacled_abbot", "base:power_thick_hide",
         ["base:tidecell_novice", "base:drowned_choir"],
         ("base:abyss_lurker", "base:item_padded_vest", "Your Abyss Lurkers start with Padded Vest (+0|+2)"))

NEW_POOL_CARDS = [c["id"] for c in CARDS if not c.get("token") and not c.get("champion")]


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
        for c in CHAMPS:
            if c["id"] not in a["champions"]:
                a["champions"].append(c["id"])
        pool = a["pools"]["cards"]
        for cid in NEW_POOL_CARDS:
            if cid not in pool:
                pool.append(cid)
    json.dump(adv, open(B + "adventures.json", "w"), indent=2, ensure_ascii=False)
    open(B + "adventures.json", "a").write("\n")
