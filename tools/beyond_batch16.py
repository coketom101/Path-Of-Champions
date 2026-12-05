"""Worlds Beyond, batch 16: four more champions for The Gilded Necropolis (toward ten, Thomas 2026-12-05).
All original characters (invented names, no real gods or pharaohs); public-domain museum art only
(tools/art/beyond_art.py). Builds on tools/beyond_batch1.py and writes content/packs/beyond/<kind>/beyond_batch16.json.
No engine changes.

  Mereku, the Jar-Keeper (Canopic: when I die, create a Canopic Jar in hand, a 0-cost spell that grants +2|+1).
  Ashenti, the Sand Witch (Shroud: when summoned, the strongest enemy gets -2|-0 for good).
  Nebkhet, the Architect (Monument: Round Start, grant your strongest other ally +1|+1; statues with big health).
  Saphiri, the Sun-Priestess (Solar: Round Start, gain 1 spell mana; she rewards every spell)."""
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
FRAGMENT = "beyond_batch16.json"
temp, summon, create, keyword, champion, deck = b1.temp, b1.summon, b1.create, b1.keyword, b1.champion, b1.deck
has_kw, game_start_create, extra_items = b1.has_kw, b1.game_start_create, b1.extra_items
NECRO = "The Gilded Necropolis"

b1.PROFILE.update({
    "mereku": ("midrange", ["death", "growth"], "intermediate"),
    "ashenti": ("control", ["removal"], "intermediate"),
    "nebkhet": ("midrange", ["defence", "growth"], "beginner"),
    "saphiri": ("combo", ["spells"], "expert"),
})
SUMMONED = lambda effects, **kw: ab("ally_summoned", effects, **kw)

# =====================================================================================================================
# Mereku, the Jar-Keeper (Canopic)
# =====================================================================================================================
JAR = "base:canopic_jar"
CARDS.append(art(spell("canopic_jar", "Canopic Jar", 0, "burst", "Grant an ally +2|+1.",
                       [perm("chosen", 2, 1), counter("jars", 1)], "ally_unit", token=True), "sun", 40))
CANOPIC = keyword("canopic", "Canopic", "When I die, create a Canopic Jar in hand.", [ab("on_death", [create(JAR)])])
JAR_OPENED = lambda effects, **kw: ab("card_played", effects, conditions=[{"type": "event_card_is", "card": JAR}], **kw)
CARDS.extend([
    art(unit("embalmer_apprentice", "Embalmer's Apprentice", 1, 2, 2, "", kw=[CANOPIC]), "sun", 40),
    art(unit("jackal_priest", "Jackal-Masked Priest", 2, 3, 3, "", kw=[CANOPIC]), "sun", 45),
    art(spell("natron_salts", "Natron Salts", 1, "burst", "Grant an ally +1|+1 and Canopic.",
              [perm("chosen", 1, 1), {"op": "grant_keyword", "target": "chosen", "keyword": CANOPIC}], "ally_unit"), "sun", 40),
    art(unit("tomb_guard", "Tomb Guard", 3, 3, 4, "", kw=[CANOPIC, "tough"]), "sun", 45),
    art(unit("mummified_bull", "Mummified Bull", 4, 5, 4, "", kw=[CANOPIC, "overwhelm"]), "horns", 40),
    art(landmark("embalming_house", "House of Embalming", 2, "Round Start: Create a Canopic Jar in hand.",
                 [ab("round_start", [create(JAR)])]), "sun", 45),
    art(spell("the_long_preparation", "The Long Preparation", 4, "slow", "Create two Canopic Jars in hand. Grant your allies "
              "+1|+1. Draw 1.", [create(JAR), create(JAR), perm("all_allies", 1, 1), draw(1)],
              champion_spell_of="base:mereku"), "sun", 40),
])
b1.EXTRA_ITEMS["mereku"] = extra_items(("base:embalmer_apprentice", "Embalmer's Apprentices"), ("base:natron_salts", "Natron Salts"),
                                       ("base:jackal_priest", "Jackal-Masked Priests"), ("base:tomb_guard", "Tomb Guards"))
champion("mereku", "Mereku", "the Jar-Keeper", NECRO, "The House of Natron",
         "Mereku has prepared ten thousand kings for the long sleep, and she keeps a jar for each of them. When the tomb "
         "is threatened she opens them one by one, and what the old kings left behind still has strength to give.",
         art(unit("mereku", "Mereku", 3, 2, 4, "Level up: you've opened 3 Canopic Jars.", kw=[CANOPIC],
                  champion=True, level_up={"counter": "jars", "at_least": 3, "into": "base:mereku_2"}), "sun", 40),
         art(unit("mereku_2", "Mereku, Keeper of Ten Thousand", 3, 4, 5, "Round Start: Create a Canopic Jar in hand. Level up: "
                  "you've opened 8 Canopic Jars.", kw=[CANOPIC], abilities=[ab("round_start", [create(JAR)])],
                  champion=True, token=True, level_up={"counter": "jars", "at_least": 8, "into": "base:mereku_3"}), "sun", 40),
         art(unit("mereku_3", "Mereku, the Long Sleep", 3, 6, 6, "Round Start: Create a Canopic Jar in hand. When you open a "
                  "Canopic Jar, grant me +1|+1.", kw=[CANOPIC, "regeneration"],
                  abilities=[ab("round_start", [create(JAR)]), JAR_OPENED([perm("self", 1, 1)])],
                  champion=True, token=True), "sun", 40),
         deck({"base:mereku": 2, "base:embalmer_apprentice": 3, "base:jackal_priest": 3, "base:natron_salts": 3,
               "base:tomb_guard": 3, "base:mummified_bull": 2, "base:embalming_house": 1, "base:the_long_preparation": 1}),
         power("relic_jar_lid", "Gilded Jar Lid", "Mereku only. When you open a Canopic Jar, heal your Nexus 1.",
               [JAR_OPENED([heal("own_nexus", 1)])], rarity="epic"),
         [power("star_mereku_1", "Sealed Away I", "Game Start: Create a Canopic Jar in hand.", game_start_create(JAR)),
          power("star_mereku_2", "Linen Wraps", "When you summon an ally, grant it +0|+1.", [SUMMONED([perm("event_unit", 0, 1)])]),
          power("star_mereku_3", "Sealed Away III", "Game Start: Create a Canopic Jar and an Embalmer's Apprentice in hand.",
                game_start_create(JAR, "base:embalmer_apprentice")),
          power("star_mereku_4", "Old Kings", "Game Start: You've already opened 1 Canopic Jar.", [ab("game_start", [counter("jars", 1)])]),
          power("star_mereku_5", "Heart Scarab", "When you open a Canopic Jar, draw 1 (once a round).",
                [JAR_OPENED([draw(1)], restriction={"per_round": 1})]),
          power("star_mereku_6", "The Weighing", "Round Start: Create a Canopic Jar in hand.", [ab("round_start", [create(JAR)])])],
         "base:mummified_bull", ("base:item_padded_vest", "Padded Vest (+0|+3) on Mereku"), "base:the_long_preparation",
         ["base:embalmer_apprentice", "base:natron_salts"],
         ("base:natron_salts", "base:item_thrift_rune", "Your Natron Salts start with Thrift Rune (cost 1 less)"))

# =====================================================================================================================
# Ashenti, the Sand Witch (Shroud)
# =====================================================================================================================
SHROUD = keyword("shroud", "Shroud", "When summoned: The strongest enemy gets -2|-0.",
                 [ab("on_summon", [perm("strongest_enemy", -2, 0), counter("shrouded", 1)])])
CARDS.extend([
    art(unit("sand_wraith", "Sand Wraith", 1, 1, 2, "", kw=[SHROUD]), "spiral", 35),
    art(unit("dune_stalker", "Dune Stalker", 2, 2, 3, "", kw=[SHROUD]), "spiral", 30),
    art(spell("linen_wrap", "Linen Wrap", 1, "burst", "An enemy gets -3|-0 this round. Draw 1.",
              [temp("chosen", -3, 0), draw(1)], "enemy_unit"), "spiral", 35),
    art(unit("sandstorm_sorceress", "Sandstorm Sorceress", 3, 3, 4, "", kw=[SHROUD]), "spiral", 30),
    art(unit("desert_colossus", "Desert Colossus", 4, 4, 5, "", kw=[SHROUD]), "spiral", 35),
    art(landmark("whispering_dunes", "Whispering Dunes", 1, "Round Start: The strongest enemy gets -1|-0.",
                 [ab("round_start", [perm("strongest_enemy", -1, 0)])]), "spiral", 30),
    art(spell("the_great_sandstorm", "The Great Sandstorm", 4, "slow", "All enemies get -1|-0. Deal 1 to all enemies. Draw 1.",
              [perm("all_enemies", -1, 0), dmg("all_enemies", 1), draw(1)], champion_spell_of="base:ashenti"), "spiral", 35),
])
b1.EXTRA_ITEMS["ashenti"] = extra_items(("base:sand_wraith", "Sand Wraiths"), ("base:linen_wrap", "Linen Wraps"),
                                        ("base:dune_stalker", "Dune Stalkers"), ("base:sandstorm_sorceress", "Sandstorm Sorceresses"))
champion("ashenti", "Ashenti", "the Sand Witch", NECRO, "The Singing Dunes",
         "Ashenti was buried in the desert a thousand years ago and simply refused to stay there. She walks the dunes "
         "wrapped in her own storm, and whatever she breathes on grows weak and old before it can raise a hand.",
         art(unit("ashenti", "Ashenti", 3, 3, 3, "Level up: you've Shrouded 4 enemies.", kw=[SHROUD],
                  champion=True, level_up={"counter": "shrouded", "at_least": 4, "into": "base:ashenti_2"}), "spiral", 35),
         art(unit("ashenti_2", "Ashenti, Storm-Wrapped", 3, 4, 5, "When I attack, the strongest enemy gets -1|-0. Level up: "
                  "you've Shrouded 9 enemies.", kw=[SHROUD],
                  abilities=[ab("on_attack", [perm("strongest_enemy", -1, 0), counter("shrouded", 1)])],
                  champion=True, token=True, level_up={"counter": "shrouded", "at_least": 9, "into": "base:ashenti_3"}), "spiral", 35),
         art(unit("ashenti_3", "Ashenti, the Endless Storm", 3, 6, 6, "Round Start: All enemies get -1|-0.", kw=[SHROUD, "elusive"],
                  abilities=[ab("round_start", [perm("all_enemies", -1, 0)])], champion=True, token=True), "spiral", 35),
         deck({"base:ashenti": 2, "base:sand_wraith": 3, "base:dune_stalker": 3, "base:linen_wrap": 3,
               "base:sandstorm_sorceress": 3, "base:desert_colossus": 2, "base:whispering_dunes": 1, "base:the_great_sandstorm": 1}),
         power("relic_sand_amulet", "Sand-Filled Amulet", "Ashenti only. Round Start: Deal 1 to the weakest enemy.",
               [ab("round_start", [dmg("weakest_enemy", 1)])], rarity="epic"),
         [power("star_ashenti_1", "Drifting Sand I", "Game Start: Create a Sand Wraith in hand.", game_start_create("base:sand_wraith")),
          power("star_ashenti_2", "Hardened Skin", "When you summon an ally, grant it +0|+1.", [SUMMONED([perm("event_unit", 0, 1)])]),
          power("star_ashenti_3", "Drifting Sand III", "Game Start: Create a Sand Wraith and a Linen Wrap in hand.",
                game_start_create("base:sand_wraith", "base:linen_wrap")),
          power("star_ashenti_4", "Old Storms", "Game Start: You've already Shrouded 1 enemy.", [ab("game_start", [counter("shrouded", 1)])]),
          power("star_ashenti_5", "Grit in the Eyes", "Round Start: The strongest enemy gets -1|-0 this round.",
                [ab("round_start", [temp("strongest_enemy", -1, 0)])]),
          power("star_ashenti_6", "Buried Alive", "Round Start: Deal 1 to the weakest enemy.",
                [ab("round_start", [dmg("weakest_enemy", 1)])])],
         "base:desert_colossus", ("base:item_padded_vest", "Padded Vest (+0|+3) on Ashenti"), "base:the_great_sandstorm",
         ["base:sand_wraith", "base:linen_wrap"],
         ("base:linen_wrap", "base:item_thrift_rune", "Your Linen Wraps start with Thrift Rune (cost 1 less)"))

# =====================================================================================================================
# Nebkhet, the Architect (Monument)
# =====================================================================================================================
MONUMENT = keyword("monument", "Monument", "Round Start: Grant your strongest other ally +1|+1.",
                   [ab("round_start", [perm("strongest_other_ally", 1, 1), counter("monuments", 1)])])
CARDS.extend([
    art(unit("little_obelisk", "Little Obelisk", 1, 0, 3, "", kw=[MONUMENT]), "crown", 45),
    art(unit("quarry_worker", "Quarry Worker", 2, 3, 3, "", kw=["tough"]), "crown", 40),
    art(spell("chisel_and_mallet", "Chisel and Mallet", 1, "burst", "Grant an ally +1|+1 and Monument.",
              [perm("chosen", 1, 1), {"op": "grant_keyword", "target": "chosen", "keyword": MONUMENT}], "ally_unit"), "crown", 45),
    art(unit("guardian_statue", "Guardian Statue", 3, 1, 7, "", kw=[MONUMENT]), "crown", 40),
    art(unit("great_colossus", "Great Colossus", 5, 3, 9, "", kw=[MONUMENT, "tough"]), "crown", 45),
    art(landmark("avenue_of_sphinxes", "Avenue of Sphinxes", 2, "Round Start: Grant your strongest ally +1|+1.",
                 [ab("round_start", [perm("strongest_ally", 1, 1)])]), "crown", 40),
    art(spell("raise_the_obelisk", "Raise the Obelisk", 4, "slow", "Summon a Little Obelisk and a Guardian Statue. Draw 1.",
              [summon("base:little_obelisk"), summon("base:guardian_statue"), draw(1)], champion_spell_of="base:nebkhet"), "crown", 45),
])
b1.EXTRA_ITEMS["nebkhet"] = extra_items(("base:little_obelisk", "Little Obelisks"), ("base:chisel_and_mallet", "Chisels and Mallets"),
                                        ("base:quarry_worker", "Quarry Workers"), ("base:guardian_statue", "Guardian Statues"))
champion("nebkhet", "Nebkhet", "the Architect", NECRO, "The Quarries of Ashet",
         "Nebkhet built the necropolis stone by stone, and she has never stopped building. Her statues stand guard over "
         "every tomb, and each one she raises makes the next soldier who stands beside it a little harder to break.",
         art(unit("nebkhet", "Nebkhet", 3, 2, 5, "Level up: your Monuments have worked 4 times.", kw=[MONUMENT],
                  champion=True, level_up={"counter": "monuments", "at_least": 4, "into": "base:nebkhet_2"}), "crown", 40),
         art(unit("nebkhet_2", "Nebkhet, Builder of Wonders", 3, 3, 6, "Round Start: Grant your other allies +0|+1. Level up: "
                  "your Monuments have worked 12 times.", kw=[MONUMENT], abilities=[ab("round_start", [perm("other_allies", 0, 1)])],
                  champion=True, token=True, level_up={"counter": "monuments", "at_least": 12, "into": "base:nebkhet_3"}), "crown", 40),
         art(unit("nebkhet_3", "Nebkhet, the Eternal City", 3, 5, 8, "Round Start: Grant your other allies +1|+1.",
                  kw=[MONUMENT, "tough"], abilities=[ab("round_start", [perm("other_allies", 1, 1)])],
                  champion=True, token=True), "crown", 40),
         deck({"base:nebkhet": 2, "base:little_obelisk": 3, "base:quarry_worker": 3, "base:chisel_and_mallet": 3,
               "base:guardian_statue": 3, "base:great_colossus": 2, "base:avenue_of_sphinxes": 1, "base:raise_the_obelisk": 1}),
         power("relic_plumb_line", "Architect's Plumb Line", "Nebkhet only. Game Start: Summon a Little Obelisk.",
               [ab("game_start", [summon("base:little_obelisk")])], rarity="epic"),
         [power("star_nebkhet_1", "Foundations I", "Game Start: Create a Little Obelisk in hand.", game_start_create("base:little_obelisk")),
          power("star_nebkhet_2", "Mortar and Stone", "When you summon an ally, grant it +0|+1.", [SUMMONED([perm("event_unit", 0, 1)])]),
          power("star_nebkhet_3", "Foundations III", "Game Start: Create a Little Obelisk and a Chisel and Mallet in hand.",
                game_start_create("base:little_obelisk", "base:chisel_and_mallet")),
          power("star_nebkhet_4", "Old Plans", "Game Start: Your Monuments have already worked 1 time.",
                [ab("game_start", [counter("monuments", 1)])]),
          power("star_nebkhet_5", "Gilded Capstones", "Round Start: Grant your strongest ally +1|+0.",
                [ab("round_start", [perm("strongest_ally", 1, 0)])]),
          power("star_nebkhet_6", "A City of Stone", "Round Start: Grant your allies +0|+1.", [ab("round_start", [perm("all_allies", 0, 1)])])],
         "base:great_colossus", ("base:item_padded_vest", "Padded Vest (+0|+3) on Nebkhet"), "base:raise_the_obelisk",
         ["base:little_obelisk", "base:chisel_and_mallet"],
         ("base:chisel_and_mallet", "base:item_thrift_rune", "Your Chisels and Mallets start with Thrift Rune (cost 1 less)"))

# =====================================================================================================================
# Saphiri, the Sun-Priestess (Solar)
# =====================================================================================================================
SOLAR = keyword("solar", "Solar", "Round Start: Gain 1 spell mana.", [ab("round_start", [{"op": "gain_spell_mana", "amount": 1}])])
SPELL_CAST = lambda effects, **kw: ab("card_played", effects, conditions=[{"type": "event_card_type", "card_type": "spell"}], **kw)
CARDS.extend([
    art(unit("sun_acolyte", "Sun Acolyte", 1, 1, 3, "", kw=[SOLAR]), "sun", 50),
    art(spell("sunbeam", "Sunbeam", 1, "fast", "Deal 2 to an enemy. Heal your Nexus 1.", [dmg("chosen", 2), heal("own_nexus", 1)], "enemy_unit"), "sun", 55),
    art(spell("dawn_hymn", "Dawn Hymn", 2, "burst", "Grant an ally +1|+1. Draw 1.", [perm("chosen", 1, 1), draw(1)], "ally_unit"), "sun", 50),
    art(unit("disc_bearer", "Bearer of the Golden Disc", 3, 3, 4, "When you cast a spell, grant me +1|+0.", kw=[SOLAR],
             abilities=[SPELL_CAST([perm("self", 1, 0)])]), "sun", 55),
    art(spell("noon_blaze", "Noon Blaze", 3, "slow", "Deal 3 to an enemy and 1 to the enemy Nexus.",
              [dmg("chosen", 3), dmg("enemy_nexus", 1)], "enemy_unit"), "sun", 50),
    art(landmark("sun_temple", "Temple of the Morning", 2, "Round Start: Gain 1 spell mana and heal your Nexus 1.",
                 [ab("round_start", [{"op": "gain_spell_mana", "amount": 1}, heal("own_nexus", 1)])]), "sun", 55),
    art(spell("blazing_zenith", "Blazing Zenith", 4, "slow", "Deal 3 to the strongest enemy and 2 to the enemy Nexus. Draw 1.",
              [dmg("strongest_enemy", 3), dmg("enemy_nexus", 2), draw(1)], champion_spell_of="base:saphiri"), "sun", 50),
])
b1.EXTRA_ITEMS["saphiri"] = extra_items(("base:sun_acolyte", "Sun Acolytes"), ("base:sunbeam", "Sunbeams"),
                                        ("base:disc_bearer", "Bearers of the Golden Disc"), ("base:sun_acolyte", "Sun Acolytes"))
champion("saphiri", "Saphiri", "the Sun-Priestess", NECRO, "The Temple of the Morning",
         "Every dawn for forty years Saphiri has climbed the temple steps to greet the sun, and every dawn it has answered "
         "her. She keeps a little of its fire in her hands, and she is not shy about where she throws it.",
         art(unit("saphiri", "Saphiri", 3, 3, 4, "Level up: you've cast 3 spells.", kw=[SOLAR],
                  champion=True, level_up={"counter": "spells_cast", "at_least": 3, "into": "base:saphiri_2"}), "sun", 50),
         art(unit("saphiri_2", "Saphiri, Voice of the Dawn", 3, 4, 4, "When you cast a spell, deal 1 to the enemy Nexus. Level up: "
                  "you've cast 10 spells.", kw=[SOLAR], abilities=[SPELL_CAST([dmg("enemy_nexus", 1)])],
                  champion=True, token=True, level_up={"counter": "spells_cast", "at_least": 10, "into": "base:saphiri_3"}), "sun", 50),
         art(unit("saphiri_3", "Saphiri, Crowned by the Sun", 3, 6, 6, "When you cast a spell, deal 1 to the strongest enemy and "
                  "the enemy Nexus.", kw=[SOLAR, "barrier"],
                  abilities=[SPELL_CAST([dmg("strongest_enemy", 1), dmg("enemy_nexus", 1)])], champion=True, token=True), "sun", 50),
         deck({"base:saphiri": 2, "base:sun_acolyte": 3, "base:sunbeam": 3, "base:dawn_hymn": 3, "base:disc_bearer": 3,
               "base:noon_blaze": 2, "base:sun_temple": 1, "base:blazing_zenith": 1}),
         power("relic_sun_disc", "Little Sun Disc", "Saphiri only. Game Start: Gain 2 spell mana.",
               [ab("game_start", [{"op": "gain_spell_mana", "amount": 2}])], rarity="epic"),
         [power("star_saphiri_1", "First Light I", "Game Start: Create a Sunbeam in hand.", game_start_create("base:sunbeam")),
          power("star_saphiri_2", "Warm Robes", "When you summon an ally, grant it +0|+1.", [SUMMONED([perm("event_unit", 0, 1)])]),
          power("star_saphiri_3", "First Light III", "Game Start: Create a Sunbeam and a Sun Acolyte in hand.",
                game_start_create("base:sunbeam", "base:sun_acolyte")),
          power("star_saphiri_4", "Old Prayers", "Game Start: You've already cast 1 spell.", [ab("game_start", [counter("spells_cast", 1)])]),
          power("star_saphiri_5", "Sunlit Path", "When you cast a spell, heal your Nexus 1 (once a round).",
                [SPELL_CAST([heal("own_nexus", 1)], restriction={"per_round": 1})]),
          power("star_saphiri_6", "Eye of the Sun", "Round Start: Create a Sunbeam in hand.", [ab("round_start", [create("base:sunbeam")])])],
         "base:disc_bearer", ("base:item_padded_vest", "Padded Vest (+0|+3) on Saphiri"), "base:blazing_zenith",
         ["base:sun_acolyte", "base:sunbeam"],
         ("base:dawn_hymn", "base:item_thrift_rune", "Your Dawn Hymns start with Thrift Rune (cost 1 less)"))

NEW_IDS = BATCH1_IDS | {x["id"] for x in CARDS + POWERS + RELICS + DECKS + CHAMPS + CONSTS + KEYWORDS}
b1.NEW_IDS = NEW_IDS
b1.FRAGMENT = FRAGMENT

if __name__ == "__main__":
    for kind, entries in [("cards", CARDS), ("powers", POWERS), ("relics", RELICS), ("decks", DECKS),
                          ("champions", CHAMPS), ("constellations", CONSTS), ("keywords", KEYWORDS)]:
        b1.write_fragment(kind, entries)
