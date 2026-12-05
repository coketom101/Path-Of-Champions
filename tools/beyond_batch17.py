"""Worlds Beyond, batch 17: the last three champions for The Gilded Necropolis (ten in all, Thomas 2026-12-05).
All original characters (invented names, no real gods or pharaohs); public-domain museum art only
(tools/art/beyond_art.py). Builds on tools/beyond_batch1.py and writes content/packs/beyond/<kind>/beyond_batch17.json.
No engine changes.

  Hekau, the Riddling Sphinx (Riddle: when summoned, Foresee 2).
  Ourin, Keeper of the Hours (Sandglass: stacking; one more each Round Start, spent on attack to strike the strongest enemy).
  Abaket, the Cat-Priestess (Pounce: when I attack, deal 1 to the weakest enemy and get +1|+0 this round)."""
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
FRAGMENT = "beyond_batch17.json"
temp, summon, create, keyword, champion, deck = b1.temp, b1.summon, b1.create, b1.keyword, b1.champion, b1.deck
has_kw, game_start_create, extra_items = b1.has_kw, b1.game_start_create, b1.extra_items
NECRO = "The Gilded Necropolis"

b1.PROFILE.update({
    "hekau": ("control", ["engine", "defence"], "expert"),
    "ourin": ("midrange", ["growth", "removal"], "intermediate"),
    "abaket": ("aggro", ["removal", "swarm"], "beginner"),
})
SUMMONED = lambda effects, **kw: ab("ally_summoned", effects, **kw)
foresee = lambda n: {"op": "foresee", "amount": n}

# =====================================================================================================================
# Hekau, the Riddling Sphinx (Riddle)
# =====================================================================================================================
RIDDLE = keyword("riddle", "Riddle", "When summoned: Foresee 2.", [ab("on_summon", [foresee(2)])])
CARDS.extend([
    art(unit("riddle_novice", "Novice of Riddles", 1, 1, 3, "", kw=[RIDDLE]), "eye", 45),
    art(unit("stone_sphinx", "Stone Sphinx", 2, 2, 4, "", kw=[RIDDLE]), "eye", 40),
    art(spell("answer_wrongly", "Answer Wrongly", 2, "fast", "Stun an enemy. Foresee 2.",
              [{"op": "stun", "target": "chosen"}, foresee(2)], "enemy_unit"), "eye", 45),
    art(unit("temple_oracle", "Temple Oracle", 3, 3, 4, "When summoned: Draw 1.", kw=[RIDDLE],
             abilities=[ab("on_summon", [draw(1)])]), "eye", 40),
    art(unit("great_sphinx", "Great Sphinx", 5, 5, 7, "", kw=[RIDDLE, "tough"]), "eye", 45),
    art(landmark("hall_of_riddles", "Hall of Riddles", 2, "Round Start: Foresee 1 and grant your strongest ally +0|+2.",
                 [ab("round_start", [foresee(1), perm("strongest_ally", 0, 2)])]), "eye", 40),
    art(spell("the_last_riddle", "The Last Riddle", 4, "slow", "Foresee 3. Stun the strongest enemy. Draw 2.",
              [foresee(3), {"op": "stun", "target": "strongest_enemy"}, draw(2)], champion_spell_of="base:hekau"), "eye", 45),
])
b1.EXTRA_ITEMS["hekau"] = extra_items(("base:riddle_novice", "Novices of Riddles"), ("base:answer_wrongly", "Answer Wronglys"),
                                      ("base:stone_sphinx", "Stone Sphinxes"), ("base:temple_oracle", "Temple Oracles"))
champion("hekau", "Hekau", "the Riddling Sphinx", NECRO, "The Gate of Questions",
         "Hekau has guarded the gate of the necropolis since before the first king was buried. She asks every traveller "
         "one riddle. Those who answer may pass, and those who don't are still standing there, very still, in stone.",
         art(unit("hekau", "Hekau", 3, 2, 5, "Level up: you've Foreseen 4 times.", kw=[RIDDLE],
                  champion=True, level_up={"counter": "foresees", "at_least": 4, "into": "base:hekau_2"}), "eye", 45),
         art(unit("hekau_2", "Hekau, Keeper of the Gate", 3, 4, 6, "Round Start: Foresee 1. When I attack, Stun the strongest "
                  "enemy. Level up: you've Foreseen 10 times.", kw=[RIDDLE],
                  abilities=[ab("round_start", [foresee(1)]), ab("on_attack", [{"op": "stun", "target": "strongest_enemy"}])],
                  champion=True, token=True, level_up={"counter": "foresees", "at_least": 10, "into": "base:hekau_3"}), "eye", 45),
         art(unit("hekau_3", "Hekau, the Unanswerable", 3, 6, 8, "Round Start: Foresee 1 and Stun the strongest enemy.",
                  kw=[RIDDLE, "tough"], abilities=[ab("round_start", [foresee(1), {"op": "stun", "target": "strongest_enemy"}])],
                  champion=True, token=True), "eye", 45),
         deck({"base:hekau": 2, "base:riddle_novice": 3, "base:stone_sphinx": 3, "base:answer_wrongly": 3,
               "base:temple_oracle": 3, "base:great_sphinx": 2, "base:hall_of_riddles": 1, "base:the_last_riddle": 1}),
         power("relic_riddle_tablet", "Riddle Tablet", "Hekau only. Game Start: Foresee 3 and draw 1.",
               [ab("game_start", [foresee(3), draw(1)])], rarity="epic"),
         [power("star_hekau_1", "First Question I", "Game Start: Create a Novice of Riddles in hand.", game_start_create("base:riddle_novice")),
          power("star_hekau_2", "Patient Stone", "When you summon an ally, grant it +0|+1.", [SUMMONED([perm("event_unit", 0, 1)])]),
          power("star_hekau_3", "First Question III", "Game Start: Create a Novice of Riddles and an Answer Wrongly in hand.",
                game_start_create("base:riddle_novice", "base:answer_wrongly")),
          power("star_hekau_4", "Old Answers", "Game Start: You've already Foreseen 1 time.", [ab("game_start", [counter("foresees", 1)])]),
          power("star_hekau_5", "Knowing Gaze", "Round Start: Foresee 1.", [ab("round_start", [foresee(1)])]),
          power("star_hekau_6", "Turned to Stone", "Round Start: The strongest enemy gets -1|-0 this round.",
                [ab("round_start", [temp("strongest_enemy", -1, 0)])])],
         "base:great_sphinx", ("base:item_padded_vest", "Padded Vest (+0|+3) on Hekau"), "base:the_last_riddle",
         ["base:riddle_novice", "base:answer_wrongly"],
         ("base:answer_wrongly", "base:item_thrift_rune", "Your Answer Wronglys start with Thrift Rune (cost 1 less)"))

# =====================================================================================================================
# Ourin, Keeper of the Hours (Sandglass)
# =====================================================================================================================
SAND_OUT = [{"op": "spend_stacks", "target": "self", "keyword": "base:sandglass", "effects": [
    {"op": "repeat", "times": {"spent": True}, "effects": [dmg("strongest_enemy", 1), counter("hours", 1)]}]}]
SANDGLASS = keyword("sandglass", "Sandglass", "Stacking. Round Start: I gain 1 Sandglass. When I attack, I spend every Sandglass: "
                    "deal 1 to the strongest enemy for each.",
                    [ab("round_start", [{"op": "add_stacks", "target": "self", "keyword": "base:sandglass", "amount": 1}]),
                     ab("on_attack", SAND_OUT)], stacking=True)
sand = lambda target, n: {"op": "add_stacks", "target": target, "keyword": SANDGLASS, "amount": n}
CARDS.extend([
    art(unit("hour_watcher", "Watcher of the Hours", 1, 1, 3, "", kw=[SANDGLASS]), "moon", 35),
    art(unit("water_clock_keeper", "Water-Clock Keeper", 2, 2, 3, "When summoned: Gain 1 more Sandglass.", kw=[SANDGLASS],
             abilities=[ab("on_summon", [sand("self", 1)])]), "moon", 30),
    art(spell("turn_the_glass", "Turn the Glass", 1, "burst", "Give an ally 2 Sandglass. Draw 1.", [sand("chosen", 2), draw(1)],
              "ally_unit"), "moon", 35),
    art(unit("night_priest", "Priest of the Night Hours", 3, 3, 4, "", kw=[SANDGLASS, "challenger"]), "moon", 30),
    art(unit("star_barge_rower", "Rower of the Star Barge", 4, 4, 5, "When summoned: Gain 2 more Sandglass.", kw=[SANDGLASS],
             abilities=[ab("on_summon", [sand("self", 2)])]), "moon", 35),
    art(landmark("hall_of_hours", "Hall of Hours", 2, "Round Start: Give your strongest ally 1 Sandglass and +1|+0.",
                 [ab("round_start", [sand("strongest_ally", 1), perm("strongest_ally", 1, 0)])]), "moon", 30),
    art(spell("the_twelfth_hour", "The Twelfth Hour", 4, "slow", "Give your allies 2 Sandglass. Grant them +1|+0. Draw 1.",
              [sand("all_allies", 2), perm("all_allies", 1, 0), draw(1)], champion_spell_of="base:ourin"), "moon", 35),
])
b1.EXTRA_ITEMS["ourin"] = extra_items(("base:hour_watcher", "Watchers of the Hours"), ("base:turn_the_glass", "Turn the Glasses"),
                                      ("base:water_clock_keeper", "Water-Clock Keepers"), ("base:night_priest", "Priests of the Night Hours"))
champion("ourin", "Ourin", "Keeper of the Hours", NECRO, "The Temple of the Water Clock",
         "Ourin counts the hours of the night so the dead know when to wake. Every grain of sand that falls through his "
         "glass is saved for something, and when he finally lets them go, they fall all at once.",
         art(unit("ourin", "Ourin", 3, 4, 4, "Level up: your Sandglass has struck 3 times.", kw=[SANDGLASS],
                  champion=True, level_up={"counter": "hours", "at_least": 3, "into": "base:ourin_2"}), "moon", 35),
         art(unit("ourin_2", "Ourin, Counter of Nights", 3, 4, 5, "Round Start: Gain 1 more Sandglass. Level up: your Sandglass "
                  "has struck 12 times.", kw=[SANDGLASS], abilities=[ab("round_start", [sand("self", 1)])],
                  champion=True, token=True, level_up={"counter": "hours", "at_least": 12, "into": "base:ourin_3"}), "moon", 35),
         art(unit("ourin_3", "Ourin, Lord of the Last Hour", 3, 6, 6, "Round Start: Gain 1 more Sandglass and give your other allies "
                  "1 Sandglass.", kw=[SANDGLASS, "overwhelm"],
                  abilities=[ab("round_start", [sand("self", 1), sand("other_allies", 1)])], champion=True, token=True), "moon", 35),
         deck({"base:ourin": 2, "base:hour_watcher": 3, "base:water_clock_keeper": 3, "base:turn_the_glass": 3,
               "base:night_priest": 3, "base:star_barge_rower": 2, "base:hall_of_hours": 1, "base:the_twelfth_hour": 1}),
         power("relic_water_clock", "Little Water Clock", "Ourin only. Game Start: Your Sandglass has already struck 2 times.",
               [ab("game_start", [counter("hours", 2)])], rarity="epic"),
         [power("star_ourin_1", "First Hour I", "Game Start: Create a Watcher of the Hours in hand.", game_start_create("base:hour_watcher")),
          power("star_ourin_2", "Patient Watch", "When you summon an ally, grant it +0|+1.", [SUMMONED([perm("event_unit", 0, 1)])]),
          power("star_ourin_3", "First Hour III", "Game Start: Create a Watcher of the Hours and a Turn the Glass in hand.",
                game_start_create("base:hour_watcher", "base:turn_the_glass")),
          power("star_ourin_4", "Old Nights", "Game Start: Your Sandglass has already struck 1 time.", [ab("game_start", [counter("hours", 1)])]),
          power("star_ourin_5", "Falling Sand", "Round Start: Give your strongest ally 1 Sandglass.",
                [ab("round_start", [sand("strongest_ally", 1)])]),
          power("star_ourin_6", "Midnight", "Round Start: Deal 1 to the strongest enemy.", [ab("round_start", [dmg("strongest_enemy", 1)])])],
         "base:star_barge_rower", ("base:item_padded_vest", "Padded Vest (+0|+3) on Ourin"), "base:the_twelfth_hour",
         ["base:hour_watcher", "base:turn_the_glass"],
         ("base:turn_the_glass", "base:item_thrift_rune", "Your Turn the Glasses start with Thrift Rune (cost 1 less)"))

# =====================================================================================================================
# Abaket, the Cat-Priestess (Pounce)
# =====================================================================================================================
POUNCE = keyword("pounce", "Pounce", "When I attack, deal 1 to the weakest enemy and grant me +1|+0 this round.",
                 [ab("on_attack", [dmg("weakest_enemy", 1), temp("self", 1, 0), counter("pounces", 1)])])
CARDS.extend([
    art(unit("temple_kitten", "Temple Kitten", 1, 2, 2, "", kw=[POUNCE]), "claw", 40),
    art(unit("sand_cat", "Sand Cat", 2, 3, 3, "", kw=[POUNCE, "quick_attack"]), "claw", 45),
    art(spell("nine_lives", "Nine Lives", 1, "burst", "Grant an ally +1|+2 this round and Pounce.",
              [temp("chosen", 1, 2), {"op": "grant_keyword", "target": "chosen", "keyword": POUNCE}], "ally_unit"), "claw", 40),
    art(unit("bronze_cat", "Bronze Temple Cat", 3, 3, 4, "", kw=[POUNCE, "challenger"]), "claw", 45),
    art(unit("great_lioness", "Great Lioness", 4, 5, 4, "", kw=[POUNCE, "overwhelm"]), "claw", 40),
    art(landmark("cat_shrine", "Shrine of the Cats", 2, "Round Start: Grant your allies +1|+0 this round.",
                 [ab("round_start", [temp("all_allies", 1, 0)])]), "claw", 45),
    art(spell("the_night_hunt", "The Night Hunt", 4, "slow", "Summon two Temple Kittens. Rally (you can attack again this round). "
              "Draw 1.", [summon("base:temple_kitten", 2), {"op": "rally"}, draw(1)], champion_spell_of="base:abaket"), "claw", 40),
])
b1.EXTRA_ITEMS["abaket"] = extra_items(("base:temple_kitten", "Temple Kittens"), ("base:nine_lives", "Nine Lives"),
                                       ("base:sand_cat", "Sand Cats"), ("base:bronze_cat", "Bronze Temple Cats"))
champion("abaket", "Abaket", "the Cat-Priestess", NECRO, "The Temple of a Hundred Cats",
         "Abaket feeds a hundred temple cats every morning, and every night they go hunting for her. Rats, thieves and "
         "tomb robbers learn quickly that the necropolis has more eyes in the dark than it seems.",
         art(unit("abaket", "Abaket", 3, 3, 4, "Level up: your allies have Pounced 3 times.", kw=[POUNCE],
                  champion=True, level_up={"counter": "pounces", "at_least": 3, "into": "base:abaket_2"}), "claw", 40),
         art(unit("abaket_2", "Abaket, Mother of Cats", 3, 4, 4, "Round Start: Summon a Temple Kitten. Level up: your allies have Pounced 10 times.", kw=[POUNCE, "quick_attack"],
                  abilities=[ab("round_start", [summon("base:temple_kitten")])],
                  champion=True, token=True, level_up={"counter": "pounces", "at_least": 10, "into": "base:abaket_3"}), "claw", 40),
         art(unit("abaket_3", "Abaket, the Lioness Unbound", 3, 6, 5, "Round Start: Summon a Temple Kitten. Your other allies get "
                  "+1|+0 this round.", kw=[POUNCE, "quick_attack", "overwhelm"],
                  abilities=[ab("round_start", [summon("base:temple_kitten"), temp("other_allies", 1, 0)])],
                  champion=True, token=True), "claw", 40),
         deck({"base:abaket": 2, "base:temple_kitten": 3, "base:sand_cat": 3, "base:nine_lives": 3,
               "base:bronze_cat": 3, "base:great_lioness": 2, "base:cat_shrine": 1, "base:the_night_hunt": 1}),
         power("relic_cat_collar", "Jewelled Cat Collar", "Abaket only. When an ally Pounces, heal your Nexus 1 (once a round).",
               [ab("ally_attacks", [heal("own_nexus", 1)], conditions=[has_kw(POUNCE)], restriction={"per_round": 1})], rarity="epic"),
         [power("star_abaket_1", "First Hunt I", "Game Start: Create a Temple Kitten in hand.", game_start_create("base:temple_kitten")),
          power("star_abaket_2", "Soft Paws", "When you summon an ally, grant it +0|+1.", [SUMMONED([perm("event_unit", 0, 1)])]),
          power("star_abaket_3", "First Hunt III", "Game Start: Create a Temple Kitten and a Nine Lives in hand.",
                game_start_create("base:temple_kitten", "base:nine_lives")),
          power("star_abaket_4", "Old Hunts", "Game Start: Your allies have already Pounced 1 time.", [ab("game_start", [counter("pounces", 1)])]),
          power("star_abaket_5", "Sharp Claws", "When an ally attacks, grant it +1|+0 this round.",
                [ab("ally_attacks", [temp("event_unit", 1, 0)])]),
          power("star_abaket_6", "A Hundred Cats", "Round Start: Summon a Temple Kitten.", [ab("round_start", [summon("base:temple_kitten")])])],
         "base:great_lioness", ("base:item_padded_vest", "Padded Vest (+0|+3) on Abaket"), "base:the_night_hunt",
         ["base:temple_kitten", "base:nine_lives"],
         ("base:nine_lives", "base:item_thrift_rune", "Your Nine Lives start with Thrift Rune (cost 1 less)"))

NEW_IDS = BATCH1_IDS | {x["id"] for x in CARDS + POWERS + RELICS + DECKS + CHAMPS + CONSTS + KEYWORDS}
b1.NEW_IDS = NEW_IDS
b1.FRAGMENT = FRAGMENT

if __name__ == "__main__":
    for kind, entries in [("cards", CARDS), ("powers", POWERS), ("relics", RELICS), ("decks", DECKS),
                          ("champions", CHAMPS), ("constellations", CONSTS), ("keywords", KEYWORDS)]:
        b1.write_fragment(kind, entries)
