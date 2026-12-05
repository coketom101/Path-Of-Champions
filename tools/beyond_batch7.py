"""Worlds Beyond, batch 7: three more champions for The Starfall (it reaches ten, Thomas 2026-12-05).
All original characters; public-domain museum art only (tools/art/beyond_art.py). Builds on tools/beyond_batch1.py and
writes content/packs/beyond/<kind>/beyond_batch7.json. No engine changes.

  Ul-Shen, the Grey Envoy (Study: copies of enemy units come to your hand).
  Vrell, the Hive Overmind (Hive drones: when one dies, every ally inherits its keywords).
  Aunee, the Ascendant (Ascend: allies with 6+ Power become Elusive starlight at Round End)."""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import beyond_batch1 as b1  # noqa: E402
from roster_batch5 import unit, spell, ab, power, counter, perm, art  # noqa: E402
from roster_batch7 import landmark, grant, heal, draw, dmg  # noqa: E402

BATCH1_IDS = set(b1.NEW_IDS)
for lst in (b1.CARDS, b1.POWERS, b1.RELICS, b1.DECKS, b1.CHAMPS, b1.CONSTS, b1.KEYWORDS):
    del lst[:]
b1.EXTRA_ITEMS.clear()
CARDS, POWERS, RELICS, DECKS, CHAMPS, CONSTS, KEYWORDS = b1.CARDS, b1.POWERS, b1.RELICS, b1.DECKS, b1.CHAMPS, b1.CONSTS, b1.KEYWORDS
FRAGMENT = "beyond_batch7.json"
temp, summon, create, keyword, champion, deck = b1.temp, b1.summon, b1.create, b1.keyword, b1.champion, b1.deck
has_kw, game_start_create, extra_items, at_least = b1.has_kw, b1.game_start_create, b1.extra_items, b1.at_least
STARFALL = b1.STARFALL

b1.PROFILE.update({
    "ulshen": ("control", ["engine"], "intermediate"),
    "vrell": ("midrange", ["swarm", "death"], "intermediate"),
    "aunee": ("tempo", ["growth", "evasion"], "beginner"),
})
HAS_ENEMY = {"type": "compare", "left": {"count": "enemies"}, "op": ">=", "right": 1}


# =====================================================================================================================
# Ul-Shen, the Grey Envoy (Study)
# =====================================================================================================================
def study(target="strongest_enemy"):
    """Study: create a copy of an enemy unit in your hand (counter studied)."""
    return [{"op": "create_copy", "target": target}, counter("studied", 1)]


CHEAPEN_NEWEST = {"op": "reduce_cost", "cards": "newest_hand_card", "amount": 1}
STUDY = keyword("study", "Study", "When summoned: create a copy of the strongest enemy in your hand.",
                [ab("on_summon", study(), conditions=[HAS_ENEMY])])
CARDS.extend([
    art(unit("probe_drone", "Probe Drone", 1, 1, 2, "", kw=[STUDY]), "gear", 210),
    art(spell("sample_capsule", "Sample Capsule", 2, "burst", "Study an enemy: create a copy of it in hand. It costs 1 less.",
              study("chosen") + [CHEAPEN_NEWEST], "enemy_unit"), "spiral", 210),
    art(unit("xenologist", "Xenologist", 2, 2, 3, "When summoned: If you've Studied 3 or more enemies, draw 1.", abilities=[ab("on_summon", [draw(1)], conditions=[at_least("studied", 3)])]),
        "spiral", 205),
    art(unit("grey_attendant", "Grey Attendant", 4, 4, 5, "", kw=[STUDY]), "spiral", 210),
    art(landmark("archive_of_worlds", "Archive of Worlds", 2, "Round Start: The newest card in your hand costs 1 less. "
                 "If you've Studied 3 or more enemies, draw 1 too.",
                 [ab("round_start", [CHEAPEN_NEWEST]), ab("round_start", [draw(1)], conditions=[at_least("studied", 3)])]), "gear", 215),
    art(spell("total_comprehension", "Total Comprehension", 5, "slow", "Study the strongest and the weakest enemy. Both copies cost "
              "1 less. Draw 1.", study() + [CHEAPEN_NEWEST] + study("weakest_enemy") + [CHEAPEN_NEWEST, draw(1)],
              champion_spell_of="base:ulshen"), "spiral", 210),
])
b1.EXTRA_ITEMS["ulshen"] = extra_items(("base:probe_drone", "Probe Drones"), ("base:sample_capsule", "Sample Capsules"),
                                       ("base:grey_attendant", "Grey Attendants"), ("base:xenologist", "Xenologists"))
champion("ulshen", "Ul-Shen", "The Grey Envoy", STARFALL, "The Quiet Ship",
         "Ul-Shen came to learn. It learns by looking at a thing until it understands it completely, and then by making "
         "another one. Its hosts find the visits polite, thorough and deeply unsettling.",
         art(unit("ulshen", "Ul-Shen", 3, 2, 4, "Round Start: Study again. Level up: you've Studied 4 enemies.", kw=[STUDY],
                  abilities=[ab("round_start", study(), conditions=[HAS_ENEMY])],
                  champion=True, level_up={"counter": "studied", "at_least": 4, "into": "base:ulshen_2"}), "spiral", 210),
         art(unit("ulshen_2", "Ul-Shen, Keeper of Specimens", 3, 4, 5, "Round Start: Study the strongest enemy; the copy costs 1 "
                  "less. Level up: you've Studied 9 enemies.",
                  abilities=[ab("round_start", study() + [CHEAPEN_NEWEST], conditions=[HAS_ENEMY])],
                  champion=True, token=True, level_up={"counter": "studied", "at_least": 9, "into": "base:ulshen_3"}), "spiral", 210),
         art(unit("ulshen_3", "Ul-Shen, Who Knows All Things", 3, 6, 6, "Round Start: Study the strongest and the weakest enemy; "
                  "both copies cost 1 less.",
                  abilities=[ab("round_start", study() + [CHEAPEN_NEWEST] + study("weakest_enemy") + [CHEAPEN_NEWEST],
                                conditions=[HAS_ENEMY])],
                  champion=True, token=True), "spiral", 210),
         deck({"base:ulshen": 2, "base:probe_drone": 3, "base:sample_capsule": 3, "base:xenologist": 3, "base:grey_attendant": 2,
               "base:archive_of_worlds": 1, "base:total_comprehension": 1}),
         power("relic_listening_shell", "Listening Shell", "Ul-Shen only. When you summon an ally, Study the weakest enemy "
               "(once a round).", [ab("ally_summoned", study("weakest_enemy"), conditions=[HAS_ENEMY],
                                      restriction={"per_round": 1})], rarity="epic"),
         [power("star_ulshen_1", "First Contact I", "Game Start: Create a Probe Drone in hand.", game_start_create("base:probe_drone")),
          power("star_ulshen_2", "Careful Notes", "Round End: If you've Studied 3 or more enemies, heal your Nexus 1.",
                [ab("round_end", [heal("own_nexus", 1)], conditions=[at_least("studied", 3)])]),
          power("star_ulshen_3", "First Contact III", "Game Start: Create a Probe Drone and a Sample Capsule in hand.",
                game_start_create("base:probe_drone", "base:sample_capsule")),
          power("star_ulshen_4", "Prior Visits", "Game Start: You've already Studied 2 enemies.", [ab("game_start", [counter("studied", 2)])]),
          power("star_ulshen_5", "Improved Copies", "When you summon an ally, grant it +1|+0 if you've Studied 5 or more enemies.",
                [ab("ally_summoned", [perm("event_unit", 1, 0)], conditions=[at_least("studied", 5)])]),
          power("star_ulshen_6", "Perfect Recall", "Round Start: The newest card in your hand costs 1 less.",
                [ab("round_start", [CHEAPEN_NEWEST])])],
         "base:grey_attendant", ("base:item_padded_vest", "Padded Vest (+0|+3) on Ul-Shen"), "base:total_comprehension",
         ["base:probe_drone", "base:sample_capsule"],
         ("base:sample_capsule", "base:item_thrift_rune", "Your Sample Capsules start with Thrift Rune (cost 1 less)"))

# =====================================================================================================================
# Vrell, the Hive Overmind (Hive drones pass on their keywords)
# =====================================================================================================================
HIVE = keyword("hive", "Hive", "When a Hive ally dies and Vrell is on your side, every ally inherits its keywords.", [])
IS_HIVE = has_kw(HIVE)
PASS_ON = [{"op": "inherit", "target": "all_allies"}, counter("inherited", 1)]
HIVE_TEXT = "When a Hive ally dies, every ally inherits its keywords"


def drone(id_, name, cost, p, h, kw, hue):
    return art(unit(id_, name, cost, p, h, "", kw=kw + [HIVE]), "maw", hue)


CARDS.extend([
    drone("spine_drone", "Spine Drone", 1, 2, 1, ["quick_attack"], 95),
    drone("carapace_drone", "Carapace Drone", 2, 2, 3, ["tough"], 100),
    drone("leech_drone", "Leech Drone", 2, 2, 2, ["lifesteal"], 90),
    drone("brute_drone", "Brute Drone", 4, 4, 3, ["overwhelm"], 95),
    art(spell("pheromone_call", "Pheromone Call", 2, "burst", "Summon a Spine Drone. Grant your allies +0|+1.",
              [summon("base:spine_drone"), perm("all_allies", 0, 1)]), "maw", 100),
    art(landmark("brood_spire", "Brood Spire", 3, "Round Start: Summon a Spine Drone.",
                 [ab("round_start", [summon("base:spine_drone")])]), "maw", 95),
    art(spell("swarm_mind", "Swarm Mind", 5, "slow", "Summon a Spine Drone, a Carapace Drone and a Leech Drone. Grant your allies "
              "+1|+0.", [summon("base:spine_drone"), summon("base:carapace_drone"), summon("base:leech_drone"),
                         perm("all_allies", 1, 0)], champion_spell_of="base:vrell"), "maw", 95),
])
b1.EXTRA_ITEMS["vrell"] = extra_items(("base:spine_drone", "Spine Drones"), ("base:pheromone_call", "Pheromone Calls"),
                                      ("base:brute_drone", "Brute Drones"), ("base:leech_drone", "Leech Drones"))
champion("vrell", "Vrell", "The Hive Overmind", STARFALL, "The Singing Comb",
         "Vrell is ten thousand drones thinking one thought. When a drone dies, nothing it learned is lost: its sharpness, its "
         "armour and its hunger flow back into the swarm, and the swarm remembers.",
         art(unit("vrell", "Vrell", 3, 3, 4, HIVE_TEXT + " (twice a round). Level up: allies have inherited 3 times.", kw=[HIVE],
                  abilities=[ab("ally_dies", PASS_ON, conditions=[IS_HIVE], restriction={"per_round": 2})],
                  champion=True, level_up={"counter": "inherited", "at_least": 3, "into": "base:vrell_2"}), "maw", 95),
         art(unit("vrell_2", "Vrell, the Thousand-Eyed", 3, 4, 5, HIVE_TEXT + " and gets +1|+0 (three times a round). Level up: allies "
                  "have inherited 8 times.",
                  abilities=[ab("ally_dies", PASS_ON + [perm("all_allies", 1, 0)], conditions=[IS_HIVE], restriction={"per_round": 3})], kw=[HIVE],
                  champion=True, token=True, level_up={"counter": "inherited", "at_least": 8, "into": "base:vrell_3"}), "maw", 95),
         art(unit("vrell_3", "Vrell, the Endless Comb", 3, 6, 6, HIVE_TEXT + " and gets +1|+1. Round Start: Summon a Spine Drone.",
                  kw=[HIVE], abilities=[ab("ally_dies", PASS_ON + [perm("all_allies", 1, 1)], conditions=[IS_HIVE]),
                             ab("round_start", [summon("base:spine_drone")])],
                  champion=True, token=True), "maw", 95),
         deck({"base:vrell": 2, "base:spine_drone": 3, "base:carapace_drone": 3, "base:leech_drone": 3, "base:brute_drone": 2,
               "base:pheromone_call": 2, "base:brood_spire": 1, "base:swarm_mind": 1}, recruit=1),
         power("relic_queens_comb", "Queen's Comb", "Vrell only. When a Hive ally dies, heal your Nexus 1.",
               [ab("ally_dies", [heal("own_nexus", 1)], conditions=[IS_HIVE])], rarity="epic"),
         [power("star_vrell_1", "First Brood I", "Game Start: Create a Spine Drone in hand.", game_start_create("base:spine_drone")),
          power("star_vrell_2", "Royal Jelly", "When you summon a Hive ally, grant it +0|+1.",
                [ab("ally_summoned", [perm("event_unit", 0, 1)], conditions=[IS_HIVE])]),
          power("star_vrell_3", "First Brood III", "Game Start: Create a Spine Drone and a Carapace Drone in hand.",
                game_start_create("base:spine_drone", "base:carapace_drone")),
          power("star_vrell_4", "Hive Memory", "Game Start: Allies have already inherited 1 time.",
                [ab("game_start", [counter("inherited", 1)])]),
          power("star_vrell_5", "Sting", "When a Hive ally dies, deal 1 to the weakest enemy.",
                [ab("ally_dies", [dmg("weakest_enemy", 1)], conditions=[IS_HIVE])]),
          power("star_vrell_6", "Endless Swarm", "Round Start: Summon a Spine Drone.", [ab("round_start", [summon("base:spine_drone")])])],
         "base:brute_drone", ("base:item_padded_vest", "Padded Vest (+0|+3) on Vrell"), "base:swarm_mind",
         ["base:spine_drone", "base:carapace_drone"],
         ("base:pheromone_call", "base:item_thrift_rune", "Your Pheromone Calls start with Thrift Rune (cost 1 less)"))

# =====================================================================================================================
# Aunee, the Ascendant (Ascend at 6+ Power)
# =====================================================================================================================
ASCENDED = keyword("ascended", "Ascended", "Risen into starlight: this unit has Elusive and got +0|+2 when it Ascended.", [])
SIX_POWER = {"type": "compare", "left": {"stat": "power", "of": "strongest_ally"}, "op": ">=", "right": 6}
ASCEND = {"op": "sequence", "conditions": [SIX_POWER],
          "effects": [grant("strongest_ally", "elusive"), grant("strongest_ally", ASCENDED), perm("strongest_ally", 0, 2),
                      counter("ascended", 1)]}
ASCEND_TEXT = "Round End: if your strongest ally has 6+ Power, it Ascends (Elusive and +0|+2)"
CARDS.extend([
    art(unit("star_acolyte", "Star Acolyte", 1, 1, 2, "When summoned: Grant your strongest ally +1|+0.",
             abilities=[ab("on_summon", [perm("strongest_ally", 1, 0)])]), "spiral", 50),
    art(spell("lift_up", "Lift Up", 1, "burst", "Grant an ally +3|+0 this round and +1|+0 for good.",
              [temp("chosen", 3, 0), perm("chosen", 1, 0)], "ally_unit"), "spiral", 55),
    art(unit("radiant_pilgrim", "Radiant Pilgrim", 3, 3, 3, "Round Start: Grant me +1|+0.",
             abilities=[ab("round_start", [perm("self", 1, 0)])]), "spiral", 50),
    art(unit("choir_of_light", "Choir of Light", 5, 4, 6, "When summoned: Grant your allies +1|+0.",
             abilities=[ab("on_summon", [perm("all_allies", 1, 0)])]), "spiral", 45),
    art(landmark("pillar_of_dawn", "Pillar of Dawn", 2, "Round Start: Grant your strongest ally +1|+1.",
                 [ab("round_start", [perm("strongest_ally", 1, 1)])]), "spiral", 50),
    art(spell("apotheosis", "Apotheosis", 5, "slow", "Grant an ally +4|+0. It Ascends now (Elusive and +0|+2).",
              [perm("chosen", 4, 0), grant("chosen", "elusive"), grant("chosen", ASCENDED), perm("chosen", 0, 2), counter("ascended", 1)], "ally_unit",
              champion_spell_of="base:aunee"), "spiral", 50),
])
b1.EXTRA_ITEMS["aunee"] = extra_items(("base:star_acolyte", "Star Acolytes"), ("base:lift_up", "Lift Ups"),
                                      ("base:radiant_pilgrim", "Radiant Pilgrims"), ("base:choir_of_light", "Choirs of Light"))
champion("aunee", "Aunee", "The Ascendant", STARFALL, "The Bright Shoal",
         "Aunee's people do not die. When they have grown as great as a body can hold, they simply let go of it and rise "
         "into the light between the stars. Aunee walks among other peoples teaching them how, one step at a time.",
         art(unit("aunee", "Aunee", 3, 2, 4, "Round Start: Grant your strongest ally +1|+0. " + ASCEND_TEXT + ". Level up: 2 "
                  "Ascensions.", abilities=[ab("round_start", [perm("strongest_ally", 1, 0)]), ab("round_end", [ASCEND])],
                  champion=True, level_up={"counter": "ascended", "at_least": 2, "into": "base:aunee_2"}), "spiral", 50),
         art(unit("aunee_2", "Aunee, Lantern of the Shoal", 3, 4, 5, "Round Start: Grant your allies +1|+0. " + ASCEND_TEXT +
                  ". Level up: 5 Ascensions.",
                  abilities=[ab("round_start", [perm("all_allies", 1, 0)]), ab("round_end", [ASCEND])],
                  champion=True, token=True, level_up={"counter": "ascended", "at_least": 5, "into": "base:aunee_3"}), "spiral", 50),
         art(unit("aunee_3", "Aunee, Light Between Stars", 3, 6, 7, "Round Start: Grant your allies +1|+0. " + ASCEND_TEXT +
                  ". When an ally Ascends, draw 1.",
                  abilities=[ab("round_start", [perm("all_allies", 1, 0)]), ab("round_end", [ASCEND]),
                             ab("round_end", [draw(1)], conditions=[SIX_POWER])],
                  champion=True, token=True), "spiral", 50),
         deck({"base:aunee": 2, "base:star_acolyte": 3, "base:lift_up": 3, "base:radiant_pilgrim": 3, "base:choir_of_light": 2,
               "base:pillar_of_dawn": 1, "base:apotheosis": 1}),
         power("relic_halo_shard", "Halo Shard", "Aunee only. Round Start: Grant your weakest ally +1|+0.",
               [ab("round_start", [perm("weakest_ally", 1, 0)])], rarity="epic"),
         [power("star_aunee_1", "First Step I", "Game Start: Create a Star Acolyte in hand.", game_start_create("base:star_acolyte")),
          power("star_aunee_2", "Gentle Light", "When an ally Ascends, heal your Nexus 2.",
                [ab("round_end", [heal("own_nexus", 2)], conditions=[SIX_POWER])]),
          power("star_aunee_3", "First Step III", "Game Start: Create a Star Acolyte and a Lift Up in hand.",
                game_start_create("base:star_acolyte", "base:lift_up")),
          power("star_aunee_4", "Born Bright", "When you summon an ally, grant it +1|+0.",
                [ab("ally_summoned", [perm("event_unit", 1, 0)])]),
          power("star_aunee_5", "Rising", "Round End: Your strongest ally Ascends if it has 6+ Power.", [ab("round_end", [ASCEND])]),
          power("star_aunee_6", "Starlit Host", "Round Start: Grant your allies +1|+0.", [ab("round_start", [perm("all_allies", 1, 0)])])],
         "base:choir_of_light", ("base:item_padded_vest", "Padded Vest (+0|+3) on Aunee"), "base:apotheosis",
         ["base:star_acolyte", "base:lift_up"],
         ("base:lift_up", "base:item_thrift_rune", "Your Lift Ups start with Thrift Rune (cost 1 less)"))

NEW_IDS = BATCH1_IDS | {x["id"] for x in CARDS + POWERS + RELICS + DECKS + CHAMPS + CONSTS + KEYWORDS}
b1.NEW_IDS = NEW_IDS
b1.FRAGMENT = FRAGMENT

if __name__ == "__main__":
    for kind, entries in [("cards", CARDS), ("powers", POWERS), ("relics", RELICS), ("decks", DECKS),
                          ("champions", CHAMPS), ("constellations", CONSTS), ("keywords", KEYWORDS)]:
        b1.write_fragment(kind, entries)
