"""Worlds Beyond, batch 15: the last four champions for The Gaslit Veil (ten in all, Thomas 2026-12-05).
All original characters; public-domain museum art only (tools/art/beyond_art.py). Builds on tools/beyond_batch1.py and
writes content/packs/beyond/<kind>/beyond_batch15.json. No engine changes.

  Aisling, the Keening Banshee (Wail: when I die, deal 1 to all enemies).
  Father Lucan Ashby, the Exorcist (Sanctify: when summoned, Silence the weakest enemy).
  Nell Blackwing, the Crow Keeper (Carrion: when an enemy dies, I get +1|+0).
  Grimwald, the Cathedral Gargoyle (Vigil: when I block, I get +1|+1)."""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import beyond_batch1 as b1  # noqa: E402
from roster_batch5 import unit, spell, ab, power, counter, perm, art  # noqa: E402
from roster_batch7 import landmark, heal, draw, dmg  # noqa: E402

BATCH1_IDS = set(b1.NEW_IDS)
for lst in (b1.CARDS, b1.POWERS, b1.RELICS, b1.DECKS, b1.CHAMPS, b1.CONSTS, b1.KEYWORDS):
    del lst[:]
b1.EXTRA_ITEMS.clear()
CARDS, POWERS, RELICS, DECKS, CHAMPS, CONSTS, KEYWORDS = b1.CARDS, b1.POWERS, b1.RELICS, b1.DECKS, b1.CHAMPS, b1.CONSTS, b1.KEYWORDS
FRAGMENT = "beyond_batch15.json"
temp, summon, create, keyword, champion, deck = b1.temp, b1.summon, b1.create, b1.keyword, b1.champion, b1.deck
has_kw, game_start_create, extra_items = b1.has_kw, b1.game_start_create, b1.extra_items
VEIL = "The Gaslit Veil"

b1.PROFILE.update({
    "aisling": ("aggro", ["death", "sacrifice"], "intermediate"),
    "lucan": ("control", ["removal", "defence"], "beginner"),
    "nell": ("tempo", ["growth", "removal"], "intermediate"),
    "grimwald": ("control", ["defence", "growth"], "beginner"),
})

# =====================================================================================================================
# Aisling, the Keening Banshee (Wail)
# =====================================================================================================================
WAIL = keyword("wail", "Wail", "When I die, deal 1 to all enemies.", [ab("on_death", [dmg("all_enemies", 1), counter("wails", 1)])])
WAIL_DIES = lambda effects, **kw: ab("ally_dies", effects, conditions=[has_kw(WAIL)], **kw)
CARDS.extend([
    art(unit("keening_spirit", "Keening Spirit", 1, 2, 1, "", kw=[WAIL]), "skull", 200),
    art(unit("graveyard_mourner", "Graveyard Mourner", 2, 2, 3, "", kw=[WAIL]), "skull", 205),
    art(spell("final_lament", "Final Lament", 1, "burst", "Kill an ally. Draw 2.", [{"op": "kill", "target": "chosen"}, draw(2)],
              "ally_unit"), "skull", 200),
    art(unit("grieving_widow", "Grieving Widow", 3, 3, 4, "", kw=[WAIL, "tough"]), "skull", 205),
    art(unit("wailing_wraith", "Wailing Wraith", 4, 4, 3, "", kw=[WAIL, "elusive"]), "skull", 200),
    art(landmark("lonely_moor", "Lonely Moor", 1, "When an ally dies, deal 1 to the enemy Nexus (twice a round). Round Start: "
                 "Summon a Keening Spirit.", [ab("ally_dies", [dmg("enemy_nexus", 1)], restriction={"per_round": 2}),
                                              ab("round_start", [summon("base:keening_spirit")])]), "moon", 205),
    art(spell("keening_night", "The Keening Night", 4, "slow", "Deal 2 to all enemies. Draw 1.", [dmg("all_enemies", 2), draw(1)],
              champion_spell_of="base:aisling"), "moon", 200),
])
b1.EXTRA_ITEMS["aisling"] = extra_items(("base:keening_spirit", "Keening Spirits"), ("base:final_lament", "Final Laments"),
                                        ("base:graveyard_mourner", "Graveyard Mourners"), ("base:grieving_widow", "Grieving Widows"))
champion("aisling", "Aisling", "the Keening Banshee", VEIL, "Blackwater Bog",
         "Aisling sings for the dying, as she has for three hundred years. When her voice rises over the bog, the living "
         "lock their doors, and anything that meant them harm is found in the morning with its ears ringing.",
         art(unit("aisling", "Aisling", 3, 3, 3, "Level up: your allies have Wailed 3 times.", kw=[WAIL],
                  champion=True, level_up={"counter": "wails", "at_least": 3, "into": "base:aisling_2"}), "skull", 200),
         art(unit("aisling_2", "Aisling, Voice of the Bog", 3, 4, 4, "When a Wail ally dies, deal 1 to the enemy Nexus. Level "
                  "up: your allies have Wailed 7 times.", kw=[WAIL], abilities=[WAIL_DIES([dmg("enemy_nexus", 1)])],
                  champion=True, token=True, level_up={"counter": "wails", "at_least": 7, "into": "base:aisling_3"}), "skull", 200),
         art(unit("aisling_3", "Aisling, the Last Song", 3, 5, 5, "When a Wail ally dies, deal 1 to the enemy Nexus and 1 more to "
                  "all enemies.", kw=[WAIL, "elusive"],
                  abilities=[WAIL_DIES([dmg("enemy_nexus", 1), dmg("all_enemies", 1)])], champion=True, token=True), "skull", 200),
         deck({"base:aisling": 2, "base:keening_spirit": 3, "base:graveyard_mourner": 3, "base:final_lament": 3,
               "base:grieving_widow": 3, "base:wailing_wraith": 2, "base:lonely_moor": 1, "base:keening_night": 1}),
         power("relic_tear_bottle", "Mourner's Tear Bottle", "Aisling only. When a Wail ally dies, heal your Nexus 1.",
               [WAIL_DIES([heal("own_nexus", 1)])], rarity="epic"),
         [power("star_aisling_1", "First Keen I", "Game Start: Create a Keening Spirit in hand.", game_start_create("base:keening_spirit")),
          power("star_aisling_2", "Echoes", "When you summon an ally, grant it +0|+1.", [ab("ally_summoned", [perm("event_unit", 0, 1)])]),
          power("star_aisling_3", "First Keen III", "Game Start: Create a Keening Spirit and a Final Lament in hand.",
                game_start_create("base:keening_spirit", "base:final_lament")),
          power("star_aisling_4", "Old Sorrow", "Game Start: Your allies have already Wailed 1 time.", [ab("game_start", [counter("wails", 1)])]),
          power("star_aisling_5", "Shrill Note", "When a Wail ally dies, deal 1 to the weakest enemy.", [WAIL_DIES([dmg("weakest_enemy", 1)])]),
          power("star_aisling_6", "Chorus of the Lost", "Round Start: Deal 1 to all enemies.", [ab("round_start", [dmg("all_enemies", 1)])])],
         "base:wailing_wraith", ("base:item_padded_vest", "Padded Vest (+0|+3) on Aisling"), "base:keening_night",
         ["base:keening_spirit", "base:final_lament"],
         ("base:keening_night", "base:item_thrift_rune", "Your Keening Nights start with Thrift Rune (cost 1 less)"))

# =====================================================================================================================
# Father Lucan Ashby, the Exorcist (Sanctify)
# =====================================================================================================================
SANCTIFY_FX = [{"op": "silence", "target": "weakest_enemy"}, counter("sanctified", 1)]
SANCTIFY = keyword("sanctify", "Sanctify", "When summoned: Silence the weakest enemy.", [ab("on_summon", SANCTIFY_FX)])
CARDS.extend([
    art(unit("candle_bearer", "Candle Bearer", 1, 1, 2, "", kw=[SANCTIFY]), "lantern", 45),
    art(spell("holy_water", "Holy Water", 1, "burst", "Silence an enemy. Heal your Nexus 2.",
              [{"op": "silence", "target": "chosen"}, counter("sanctified", 1), heal("own_nexus", 2)], "enemy_unit"), "lantern", 50),
    art(unit("novice_exorcist", "Novice Exorcist", 2, 2, 3, "", kw=[SANCTIFY]), "lantern", 45),
    art(unit("bell_ringer", "Bell Ringer", 3, 3, 4, "", kw=[SANCTIFY, "tough"]), "lantern", 50),
    art(unit("witch_finder", "Witch-Finder", 4, 4, 5, "", kw=[SANCTIFY, "challenger"]), "lantern", 45),
    art(landmark("moorside_chapel", "Moorside Chapel", 2, "Round Start: Heal your Nexus 1 and grant your allies +0|+1.",
                 [ab("round_start", [heal("own_nexus", 1), perm("all_allies", 0, 1)])]), "lantern", 50),
    art(spell("rite_of_exorcism", "Rite of Exorcism", 4, "slow", "Silence the strongest enemy and deal 3 to it. Draw 1.",
              [{"op": "silence", "target": "strongest_enemy"}, counter("sanctified", 1), dmg("strongest_enemy", 3), draw(1)],
              champion_spell_of="base:lucan"), "lantern", 45),
])
b1.EXTRA_ITEMS["lucan"] = extra_items(("base:candle_bearer", "Candle Bearers"), ("base:holy_water", "Holy Waters"),
                                      ("base:novice_exorcist", "Novice Exorcists"), ("base:bell_ringer", "Bell Ringers"))
champion("lucan", "Lucan Ashby", "the Exorcist", VEIL, "Moorside Chapel",
         "Father Lucan has driven spirits out of manors, mills and one very stubborn piano. He carries a candle, a bell "
         "and a book, and he has only needed the book twice.",
         art(unit("lucan", "Lucan Ashby", 3, 2, 4, "Level up: you've Silenced 3 enemies.", kw=[SANCTIFY],
                  champion=True, level_up={"counter": "sanctified", "at_least": 3, "into": "base:lucan_2"}), "lantern", 45),
         art(unit("lucan_2", "Lucan, Bell and Book", 3, 4, 5, "When I attack, Silence the strongest enemy. Level up: you've "
                  "Silenced 7 enemies.", kw=[SANCTIFY],
                  abilities=[ab("on_attack", [{"op": "silence", "target": "strongest_enemy"}, counter("sanctified", 1)])],
                  champion=True, token=True, level_up={"counter": "sanctified", "at_least": 7, "into": "base:lucan_3"}), "lantern", 45),
         art(unit("lucan_3", "Lucan, Light in the Fog", 3, 5, 6, "When I attack, Silence the strongest enemy. Round Start: Grant "
                  "your allies +1|+1.", kw=[SANCTIFY],
                  abilities=[ab("on_attack", [{"op": "silence", "target": "strongest_enemy"}, counter("sanctified", 1)]),
                             ab("round_start", [perm("all_allies", 1, 1)])], champion=True, token=True), "lantern", 45),
         deck({"base:lucan": 2, "base:candle_bearer": 3, "base:holy_water": 3, "base:novice_exorcist": 3, "base:bell_ringer": 3,
               "base:witch_finder": 2, "base:moorside_chapel": 1, "base:rite_of_exorcism": 1}),
         power("relic_chapel_bell", "Little Chapel Bell", "Lucan only. Round Start: Heal your Nexus 1.",
               [ab("round_start", [heal("own_nexus", 1)])], rarity="epic"),
         [power("star_lucan_1", "Vespers I", "Game Start: Create a Candle Bearer in hand.", game_start_create("base:candle_bearer")),
          power("star_lucan_2", "Blessed Bread", "When you summon an ally, grant it +0|+1.", [ab("ally_summoned", [perm("event_unit", 0, 1)])]),
          power("star_lucan_3", "Vespers III", "Game Start: Create a Candle Bearer and a Holy Water in hand.",
                game_start_create("base:candle_bearer", "base:holy_water")),
          power("star_lucan_4", "Old Rites", "Game Start: You've already Silenced 1 enemy.", [ab("game_start", [counter("sanctified", 1)])]),
          power("star_lucan_5", "Consecrated Ground", "Round Start: Heal your Nexus 1.", [ab("round_start", [heal("own_nexus", 1)])]),
          power("star_lucan_6", "Banishing Light", "Round Start: Deal 1 to the strongest enemy and grant your allies +0|+1.",
                [ab("round_start", [dmg("strongest_enemy", 1), perm("all_allies", 0, 1)])])],
         "base:witch_finder", ("base:item_padded_vest", "Padded Vest (+0|+3) on Lucan"), "base:rite_of_exorcism",
         ["base:candle_bearer", "base:holy_water"],
         ("base:holy_water", "base:item_thrift_rune", "Your Holy Waters start with Thrift Rune (cost 1 less)"))

# =====================================================================================================================
# Nell Blackwing, the Crow Keeper (Carrion)
# =====================================================================================================================
CARRION = keyword("carrion", "Carrion", "When an enemy dies, I get +1|+0.", [ab("enemy_dies", [perm("self", 1, 0), counter("feasts", 1)])])
CARDS.extend([
    art(unit("carrion_crow", "Carrion Crow", 1, 1, 1, "", kw=[CARRION, "elusive"]), "claw", 270),
    art(spell("peck_the_eyes", "Peck", 1, "burst", "Deal 1 to an enemy. Draw 1.", [dmg("chosen", 1), draw(1)], "enemy_unit"), "claw", 275),
    art(unit("raven_familiar", "Raven Familiar", 2, 2, 3, "", kw=[CARRION]), "claw", 270),
    art(unit("churchyard_raven", "Churchyard Raven", 3, 3, 3, "When summoned: Deal 1 to the weakest enemy.", kw=[CARRION],
             abilities=[ab("on_summon", [dmg("weakest_enemy", 1)])]), "claw", 275),
    art(unit("crow_swarm", "Crow Swarm", 4, 3, 5, "", kw=[CARRION, "overwhelm"]), "claw", 270),
    art(landmark("rookery", "The Old Rookery", 2, "Round Start: Create a Peck in hand.", [ab("round_start", [create("base:peck_the_eyes")])]),
        "claw", 275),
    art(spell("unkindness_of_ravens", "An Unkindness of Ravens", 4, "slow", "Summon two Carrion Crows. Deal 1 to all enemies.",
              [summon("base:carrion_crow", 2), dmg("all_enemies", 1)], champion_spell_of="base:nell"), "claw", 270),
])
b1.EXTRA_ITEMS["nell"] = extra_items(("base:carrion_crow", "Carrion Crows"), ("base:peck_the_eyes", "Pecks"),
                                     ("base:raven_familiar", "Raven Familiars"), ("base:churchyard_raven", "Churchyard Ravens"))
champion("nell", "Nell Blackwing", "the Crow Keeper", VEIL, "The Old Rookery",
         "Nell lives in the bell tower with four hundred crows, and every one of them knows her name. They bring her "
         "buttons, keys and secrets, and they always know, a little before anyone else, where something is about to die.",
         art(unit("nell", "Nell Blackwing", 3, 2, 3, "Level up: Carrion allies have feasted 6 times.", kw=[CARRION, "elusive"],
                  champion=True, level_up={"counter": "feasts", "at_least": 6, "into": "base:nell_2"}), "claw", 270),
         art(unit("nell_2", "Nell, Mother of Crows", 3, 4, 4, "When an enemy dies, deal 1 to the enemy Nexus (once a round). "
                  "Level up: Carrion allies have feasted 14 times.", kw=[CARRION, "elusive"],
                  abilities=[ab("enemy_dies", [dmg("enemy_nexus", 1)], restriction={"per_round": 1})],
                  champion=True, token=True, level_up={"counter": "feasts", "at_least": 14, "into": "base:nell_3"}), "claw", 270),
         art(unit("nell_3", "Nell, Queen of the Rookery", 3, 5, 5, "Round Start: Summon a Carrion Crow. When an enemy dies, deal 1 "
                  "to the enemy Nexus (twice a round).", kw=[CARRION, "elusive"],
                  abilities=[ab("round_start", [summon("base:carrion_crow")]),
                             ab("enemy_dies", [dmg("enemy_nexus", 1)], restriction={"per_round": 2})],
                  champion=True, token=True), "claw", 270),
         deck({"base:nell": 2, "base:carrion_crow": 3, "base:peck_the_eyes": 3, "base:raven_familiar": 3, "base:churchyard_raven": 3,
               "base:crow_swarm": 2, "base:rookery": 1, "base:unkindness_of_ravens": 1}),
         power("relic_shiny_button", "Shiny Brass Button", "Nell only. When an enemy dies, heal your Nexus 1 (twice a round).",
               [ab("enemy_dies", [heal("own_nexus", 1)], restriction={"per_round": 2})], rarity="epic"),
         [power("star_nell_1", "First Feather I", "Game Start: Create a Carrion Crow in hand.", game_start_create("base:carrion_crow")),
          power("star_nell_2", "Nest Lining", "When you summon an ally, grant it +0|+1.", [ab("ally_summoned", [perm("event_unit", 0, 1)])]),
          power("star_nell_3", "First Feather III", "Game Start: Create a Carrion Crow and a Peck in hand.",
                game_start_create("base:carrion_crow", "base:peck_the_eyes")),
          power("star_nell_4", "Old Feasts", "Game Start: Carrion allies have already feasted 1 time.", [ab("game_start", [counter("feasts", 1)])]),
          power("star_nell_5", "Sharp Beaks", "Round Start: Deal 1 to the weakest enemy.", [ab("round_start", [dmg("weakest_enemy", 1)])]),
          power("star_nell_6", "Black Wings", "Round Start: Summon a Carrion Crow.", [ab("round_start", [summon("base:carrion_crow")])])],
         "base:crow_swarm", ("base:item_padded_vest", "Padded Vest (+0|+3) on Nell"), "base:unkindness_of_ravens",
         ["base:carrion_crow", "base:peck_the_eyes"],
         ("base:unkindness_of_ravens", "base:item_thrift_rune", "Your Unkindnesses of Ravens start with Thrift Rune (cost 1 less)"))

# =====================================================================================================================
# Grimwald, the Cathedral Gargoyle (Vigil)
# =====================================================================================================================
VIGIL = keyword("vigil", "Vigil", "When I block, I get +1|+1.", [ab("on_block", [perm("self", 1, 1), counter("vigils", 1)])])
CARDS.extend([
    art(unit("stone_imp", "Stone Imp", 1, 1, 3, "", kw=[VIGIL]), "horns", 30),
    art(unit("grotesque", "Waterspout Grotesque", 2, 1, 5, "", kw=[VIGIL, "tough"]), "horns", 35),
    art(spell("turn_to_stone", "Turn to Stone", 3, "slow", "Stun an enemy. Grant your weakest ally +0|+2. Draw 1.",
              [{"op": "stun", "target": "chosen"}, perm("weakest_ally", 0, 2), draw(1)], "enemy_unit"), "horns", 30),
    art(unit("bell_tower_guardian", "Bell-Tower Guardian", 4, 3, 7, "", kw=[VIGIL, "regeneration"]), "horns", 35),
    art(unit("cathedral_sentinel", "Cathedral Sentinel", 3, 2, 5, "When summoned: Grant your other allies +0|+1.", kw=[VIGIL],
             abilities=[ab("on_summon", [perm("other_allies", 0, 1)])]), "horns", 30),
    art(landmark("cathedral_roof", "The Cathedral Roof", 2, "Round Start: Grant your allies +0|+1.",
                 [ab("round_start", [perm("all_allies", 0, 1)])]), "horns", 35),
    art(spell("dawn_of_stone", "Dawn of Stone", 4, "slow", "Grant your allies +1|+2. Draw 1.", [perm("all_allies", 1, 2), draw(1)],
              champion_spell_of="base:grimwald"), "horns", 30),
])
b1.EXTRA_ITEMS["grimwald"] = extra_items(("base:stone_imp", "Stone Imps"), ("base:turn_to_stone", "Turns to Stone"),
                                         ("base:grotesque", "Waterspout Grotesques"), ("base:cathedral_sentinel", "Cathedral Sentinels"))
ALLY_BLOCKS = lambda effects, **kw: ab("ally_blocks", effects, **kw)
champion("grimwald", "Grimwald", "the Cathedral Gargoyle", VEIL, "St. Ives-under-Fog",
         "Grimwald has crouched on the cathedral roof for six hundred years, watching the city sleep. He has never once "
         "left his post, and nothing that crawls out of the fog has ever got past him.",
         art(unit("grimwald", "Grimwald", 3, 3, 5, "Level up: Vigil allies have blocked 3 times.", kw=[VIGIL],
                  champion=True, level_up={"counter": "vigils", "at_least": 3, "into": "base:grimwald_2"}), "horns", 30),
         art(unit("grimwald_2", "Grimwald, Waking Stone", 3, 4, 6, "When an ally blocks, grant it +0|+1. Level up: Vigil allies "
                  "have blocked 7 times.", kw=[VIGIL], abilities=[ALLY_BLOCKS([perm("event_unit", 0, 1)])],
                  champion=True, token=True, level_up={"counter": "vigils", "at_least": 7, "into": "base:grimwald_3"}), "horns", 30),
         art(unit("grimwald_3", "Grimwald, Guardian of the Spire", 3, 6, 8, "When an ally blocks, grant it +1|+1. Round End: "
                  "Deal 1 to all enemies.", kw=[VIGIL, "regeneration"],
                  abilities=[ALLY_BLOCKS([perm("event_unit", 1, 1)]), ab("round_end", [dmg("all_enemies", 1)])],
                  champion=True, token=True), "horns", 30),
         deck({"base:grimwald": 2, "base:stone_imp": 3, "base:grotesque": 3, "base:turn_to_stone": 3, "base:cathedral_sentinel": 3,
               "base:bell_tower_guardian": 2, "base:cathedral_roof": 1, "base:dawn_of_stone": 1}),
         power("relic_moss_covered_wing", "Moss-Covered Wing", "Grimwald only. When an ally blocks, heal your Nexus 1.",
               [ALLY_BLOCKS([heal("own_nexus", 1)])], rarity="epic"),
         [power("star_grimwald_1", "Sentry I", "Game Start: Create a Stone Imp in hand.", game_start_create("base:stone_imp")),
          power("star_grimwald_2", "Weathered", "When you summon an ally, grant it +0|+1.", [ab("ally_summoned", [perm("event_unit", 0, 1)])]),
          power("star_grimwald_3", "Sentry III", "Game Start: Create a Stone Imp and a Turn to Stone in hand.",
                game_start_create("base:stone_imp", "base:turn_to_stone")),
          power("star_grimwald_4", "Long Watch", "Game Start: Vigil allies have already blocked 1 time.", [ab("game_start", [counter("vigils", 1)])]),
          power("star_grimwald_5", "Stone Teeth", "When an ally blocks, deal 1 to the strongest enemy.",
                [ALLY_BLOCKS([dmg("strongest_enemy", 1)], restriction={"per_round": 2})]),
          power("star_grimwald_6", "Six Hundred Years", "Round Start: Grant your allies +1|+1.", [ab("round_start", [perm("all_allies", 1, 1)])])],
         "base:bell_tower_guardian", ("base:item_padded_vest", "Padded Vest (+0|+3) on Grimwald"), "base:dawn_of_stone",
         ["base:stone_imp", "base:turn_to_stone"],
         ("base:turn_to_stone", "base:item_thrift_rune", "Your Turns to Stone start with Thrift Rune (cost 1 less)"))

NEW_IDS = BATCH1_IDS | {x["id"] for x in CARDS + POWERS + RELICS + DECKS + CHAMPS + CONSTS + KEYWORDS}
b1.NEW_IDS = NEW_IDS
b1.FRAGMENT = FRAGMENT

if __name__ == "__main__":
    for kind, entries in [("cards", CARDS), ("powers", POWERS), ("relics", RELICS), ("decks", DECKS),
                          ("champions", CHAMPS), ("constellations", CONSTS), ("keywords", KEYWORDS)]:
        b1.write_fragment(kind, entries)
