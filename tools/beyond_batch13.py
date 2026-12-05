"""Worlds Beyond, batch 13: the last four champions for The Ashfall Frontier (ten in all, Thomas 2026-12-05).
All original characters; public-domain museum art only (tools/art/beyond_art.py). Builds on tools/beyond_batch1.py and
writes content/packs/beyond/<kind>/beyond_batch13.json. No engine changes.

  Mae Holloway, the Quickdraw (Quickdraw: when summoned, deal 1 to the weakest enemy).
  Wren Calloway, the Horse Breaker (Stampede: when I attack, attacking allies get +1|+0 this round).
  Odessa Wick, the Snake Charmer (Venom: harmful and stacking; the unit takes 1 per Venom whenever it attacks or blocks).
  Hosea Grant, the Railroad Baron (Rails: Round Start, the costliest card in your hand costs 1 less)."""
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
FRAGMENT = "beyond_batch13.json"
temp, summon, create, keyword, champion, deck = b1.temp, b1.summon, b1.create, b1.keyword, b1.champion, b1.deck
has_kw, game_start_create, extra_items = b1.has_kw, b1.game_start_create, b1.extra_items
FRONTIER = "The Ashfall Frontier"

b1.PROFILE.update({
    "mae": ("aggro", ["removal"], "beginner"),
    "wren": ("aggro", ["swarm"], "beginner"),
    "odessa": ("control", ["removal"], "intermediate"),
    "hosea": ("ramp", ["growth"], "intermediate"),
})

# =====================================================================================================================
# Mae Holloway, the Quickdraw
# =====================================================================================================================
SHOT = [dmg("weakest_enemy", 1), counter("shots", 1)]
QUICKDRAW = keyword("quickdraw", "Quickdraw", "When summoned: Deal 1 to the weakest enemy.", [ab("on_summon", SHOT)])
QD_ALLY = lambda effects, **kw: ab("ally_summoned", effects, conditions=[has_kw(QUICKDRAW), {"type": "event_is_other"}], **kw)
CARDS.extend([
    art(unit("greenhorn_gunslinger", "Greenhorn Gunslinger", 1, 2, 2, "", kw=[QUICKDRAW]), "blade", 25),
    art(unit("trick_shooter", "Trick Shooter", 2, 2, 3, "", kw=[QUICKDRAW]), "blade", 30),
    art(spell("rapid_fire", "Rapid Fire", 2, "fast", "Deal 1 to three random enemies. Draw 1.",
              [dmg("random_enemy", 1), dmg("random_enemy", 1), dmg("random_enemy", 1), draw(1)]), "blade", 25),
    art(unit("dead_eye_duelist", "Dead-Eye Duelist", 4, 4, 4, "", kw=[QUICKDRAW, "quick_attack"]), "blade", 30),
    art(unit("stagecoach_guard", "Stagecoach Guard", 3, 3, 5, "", kw=[QUICKDRAW, "tough"]), "blade", 25),
    art(landmark("shooting_gallery", "Shooting Gallery", 1, "Round Start: Deal 1 to the weakest enemy.",
                 [ab("round_start", [dmg("weakest_enemy", 1)])]), "blade", 30),
    art(spell("high_noon", "High Noon", 4, "slow", "Deal 2 to the strongest enemy, then 1 to all enemies. Draw 1.",
              [dmg("strongest_enemy", 2), dmg("all_enemies", 1), draw(1)], champion_spell_of="base:mae"), "blade", 25),
])
b1.EXTRA_ITEMS["mae"] = extra_items(("base:greenhorn_gunslinger", "Greenhorn Gunslingers"), ("base:rapid_fire", "Rapid Fires"),
                                    ("base:trick_shooter", "Trick Shooters"), ("base:stagecoach_guard", "Stagecoach Guards"))
champion("mae", "Mae Holloway", "the Quickdraw", FRONTIER, "Dry Creek Saloon",
         "Nobody has ever seen Mae draw. They hear the shot, they see the smoke, and her pistol is already back in its "
         "holster. She charges a dollar a lesson and has never had a student come back for a second.",
         art(unit("mae", "Mae Holloway", 3, 3, 4, "Level up: Quickdraw has fired 4 times.", kw=[QUICKDRAW],
                  champion=True, level_up={"counter": "shots", "at_least": 4, "into": "base:mae_2"}), "blade", 25),
         art(unit("mae_2", "Mae, Fastest in the Ashfall", 3, 4, 4, "When you summon another Quickdraw ally, it fires twice. "
                  "Level up: Quickdraw has fired 10 times.", kw=[QUICKDRAW], abilities=[QD_ALLY(SHOT)],
                  champion=True, token=True, level_up={"counter": "shots", "at_least": 10, "into": "base:mae_3"}), "blade", 25),
         art(unit("mae_3", "Mae, the Legend of High Noon", 3, 6, 5, "When you summon another Quickdraw ally, it fires twice and "
                  "I deal 1 to the enemy Nexus.", kw=[QUICKDRAW, "quick_attack"],
                  abilities=[QD_ALLY(SHOT + [dmg("enemy_nexus", 1)])], champion=True, token=True), "blade", 25),
         deck({"base:mae": 2, "base:greenhorn_gunslinger": 3, "base:trick_shooter": 3, "base:rapid_fire": 3,
               "base:stagecoach_guard": 3, "base:dead_eye_duelist": 2, "base:shooting_gallery": 1, "base:high_noon": 1}),
         power("relic_silver_spurs", "Silver Spurs", "Mae only. When you summon a Quickdraw ally, grant it +1|+0.",
               [ab("ally_summoned", [perm("event_unit", 1, 0)], conditions=[has_kw(QUICKDRAW)])], rarity="epic"),
         [power("star_mae_1", "First Lesson I", "Game Start: Create a Greenhorn Gunslinger in hand.",
                game_start_create("base:greenhorn_gunslinger")),
          power("star_mae_2", "Steady Hand", "When you summon a Quickdraw ally, grant it +0|+1.",
                [ab("ally_summoned", [perm("event_unit", 0, 1)], conditions=[has_kw(QUICKDRAW)])]),
          power("star_mae_3", "First Lesson III", "Game Start: Create a Greenhorn Gunslinger and a Rapid Fire in hand.",
                game_start_create("base:greenhorn_gunslinger", "base:rapid_fire")),
          power("star_mae_4", "Notched Grip", "Game Start: Quickdraw has already fired 2 times.", [ab("game_start", [counter("shots", 2)])]),
          power("star_mae_5", "Warning Shot", "Round Start: Deal 1 to the enemy Nexus.", [ab("round_start", [dmg("enemy_nexus", 1)])]),
          power("star_mae_6", "Six Chambers", "Round Start: Deal 1 to the weakest enemy twice.",
                [ab("round_start", [dmg("weakest_enemy", 1), dmg("weakest_enemy", 1)])])],
         "base:dead_eye_duelist", ("base:item_padded_vest", "Padded Vest (+0|+3) on Mae"), "base:high_noon",
         ["base:greenhorn_gunslinger", "base:rapid_fire"],
         ("base:rapid_fire", "base:item_thrift_rune", "Your Rapid Fires start with Thrift Rune (cost 1 less)"))

# =====================================================================================================================
# Wren Calloway, the Horse Breaker (Stampede)
# =====================================================================================================================
STAMPEDE = keyword("stampede", "Stampede", "When I attack, attacking allies get +1|+0 this round.",
                   [ab("on_attack", [temp("attacking_allies", 1, 0), counter("stampedes", 1)])])
CARDS.extend([
    art(unit("unbroken_colt", "Unbroken Colt", 1, 2, 1, "", kw=[STAMPEDE]), "horns", 30),
    art(unit("wild_mustang", "Wild Mustang", 2, 3, 3, "", kw=[STAMPEDE]), "horns", 35),
    art(spell("spur_on", "Spur On", 1, "burst", "Grant an ally +2|+1 this round. Draw 1.", [temp("chosen", 2, 1), draw(1)],
              "ally_unit"), "horns", 30),
    art(unit("longhorn_bull", "Longhorn Bull", 3, 3, 4, "", kw=[STAMPEDE, "overwhelm"]), "horns", 35),
    art(unit("trail_boss", "Trail Boss", 4, 4, 5, "When summoned: Grant your other allies +1|+0.", kw=[STAMPEDE],
             abilities=[ab("on_summon", [perm("other_allies", 1, 0)])]), "horns", 30),
    art(landmark("horse_corral", "Horse Corral", 2, "Round Start: Grant your weakest ally +1|+1.",
                 [ab("round_start", [perm("weakest_ally", 1, 1)])]), "horns", 35),
    art(spell("thundering_herd", "Thundering Herd", 5, "slow", "Summon two Wild Mustangs. Grant your allies +1|+0. Rally.",
              [summon("base:wild_mustang", 2), perm("all_allies", 1, 0), {"op": "rally"}], champion_spell_of="base:wren"),
        "horns", 30),
])
b1.EXTRA_ITEMS["wren"] = extra_items(("base:unbroken_colt", "Unbroken Colts"), ("base:spur_on", "Spur Ons"),
                                     ("base:wild_mustang", "Wild Mustangs"), ("base:longhorn_bull", "Longhorn Bulls"))
champion("wren", "Wren Calloway", "the Horse Breaker", FRONTIER, "Calloway Ranch",
         "Wren can break any horse on the plains in an afternoon, and she has never once used a whip. The herd follows "
         "her because she runs out in front, and nothing on four legs wants to be left behind.",
         art(unit("wren", "Wren Calloway", 3, 3, 4, "Level up: Stampede has charged 3 times.", kw=[STAMPEDE],
                  champion=True, level_up={"counter": "stampedes", "at_least": 3, "into": "base:wren_2"}), "horns", 30),
         art(unit("wren_2", "Wren, Leader of the Herd", 3, 4, 5, "When I attack, attacking allies also get +0|+1 this round. "
                  "Level up: Stampede has charged 8 times.", kw=[STAMPEDE],
                  abilities=[ab("on_attack", [temp("attacking_allies", 0, 1)])],
                  champion=True, token=True, level_up={"counter": "stampedes", "at_least": 8, "into": "base:wren_3"}), "horns", 30),
         art(unit("wren_3", "Wren, Thunder of the Plains", 3, 6, 6, "When I attack, attacking allies also get +1|+1 and "
                  "Overwhelm this round.", kw=[STAMPEDE, "overwhelm"],
                  abilities=[ab("on_attack", [temp("attacking_allies", 1, 1),
                                              {"op": "grant_keyword", "target": "attacking_allies", "keyword": "overwhelm",
                                               "duration": "round"}])],
                  champion=True, token=True), "horns", 30),
         deck({"base:wren": 2, "base:unbroken_colt": 3, "base:wild_mustang": 3, "base:spur_on": 3, "base:longhorn_bull": 3,
               "base:trail_boss": 2, "base:horse_corral": 1, "base:thundering_herd": 1}),
         power("relic_braided_lasso", "Braided Lasso", "Wren only. When you attack, grant your weakest attacker +1|+1.",
               [ab("ally_attacks", [perm("event_unit", 1, 1)], restriction={"per_round": 1})], rarity="epic"),
         [power("star_wren_1", "Saddle Up I", "Game Start: Create an Unbroken Colt in hand.", game_start_create("base:unbroken_colt")),
          power("star_wren_2", "Good Feed", "When you summon an ally, grant it +0|+1.", [ab("ally_summoned", [perm("event_unit", 0, 1)])]),
          power("star_wren_3", "Saddle Up III", "Game Start: Create an Unbroken Colt and a Spur On in hand.",
                game_start_create("base:unbroken_colt", "base:spur_on")),
          power("star_wren_4", "Broken In", "Game Start: Stampede has already charged 1 time.", [ab("game_start", [counter("stampedes", 1)])]),
          power("star_wren_5", "Open Range", "Round Start: Grant your weakest ally +1|+0.", [ab("round_start", [perm("weakest_ally", 1, 0)])]),
          power("star_wren_6", "Dust Cloud", "When you attack, grant your attackers +1|+0 this round.",
                [ab("ally_attacks", [temp("attacking_allies", 1, 0)], restriction={"per_round": 1})])],
         "base:trail_boss", ("base:item_padded_vest", "Padded Vest (+0|+3) on Wren"), "base:thundering_herd",
         ["base:unbroken_colt", "base:spur_on"],
         ("base:spur_on", "base:item_thrift_rune", "Your Spur Ons start with Thrift Rune (cost 1 less)"))

# =====================================================================================================================
# Odessa Wick, the Snake Charmer (Venom)
# =====================================================================================================================
VENOM_ID = "base:venom"
BITE = [{"op": "damage", "target": "self", "amount": {"stacks": VENOM_ID}}]
VENOM = keyword("venom", "Venom", "When I attack or block, I take 1 damage for each Venom.",
                [ab("on_attack", BITE), ab("on_block", BITE)], stacking=True, harmful=True)


def poison(target, n):
    return [{"op": "add_stacks", "target": target, "keyword": VENOM, "amount": n}, counter("envenomed", n)]


CARDS.extend([
    art(unit("rattler", "Rattler", 1, 1, 2, "When summoned: Give the strongest enemy 1 Venom.",
             abilities=[ab("on_summon", poison("strongest_enemy", 1))]), "claw", 95),
    art(spell("snakebite", "Snakebite", 1, "burst", "Give an enemy 2 Venom. Draw 1.", poison("chosen", 2) + [draw(1)], "enemy_unit"),
        "claw", 100),
    art(unit("sidewinder", "Sidewinder", 2, 2, 3, "When summoned: Give the weakest enemy 2 Venom.",
             abilities=[ab("on_summon", poison("weakest_enemy", 2))]), "claw", 95),
    art(unit("charmed_cobra", "Charmed Cobra", 3, 3, 4, "", kw=["challenger"]), "claw", 100),
    art(unit("diamondback", "Diamondback", 4, 4, 4, "When summoned: Give all enemies 1 Venom.",
             abilities=[ab("on_summon", poison("all_enemies", 1))]), "claw", 95),
    art(landmark("snake_pit", "Snake Pit", 2, "Round Start: Give the strongest enemy 1 Venom.",
                 [ab("round_start", poison("strongest_enemy", 1))]), "claw", 100),
    art(spell("den_of_vipers", "Den of Vipers", 4, "slow", "Give all enemies 2 Venom. Draw 1.", poison("all_enemies", 2) + [draw(1)],
              champion_spell_of="base:odessa"), "claw", 95),
])
b1.EXTRA_ITEMS["odessa"] = extra_items(("base:rattler", "Rattlers"), ("base:snakebite", "Snakebites"),
                                       ("base:sidewinder", "Sidewinders"), ("base:charmed_cobra", "Charmed Cobras"))
champion("odessa", "Odessa Wick", "the Snake Charmer", FRONTIER, "Wick's Travelling Menagerie",
         "Odessa's wagon carries forty snakes, one flute and no antidote. Outlaws who try to rob the menagerie find out "
         "very quickly that the snakes like her a great deal more than they like strangers.",
         art(unit("odessa", "Odessa Wick", 3, 2, 4, "When summoned: Give the strongest enemy 2 Venom. Level up: you've given 6 "
                  "Venom.", abilities=[ab("on_summon", poison("strongest_enemy", 2))],
                  champion=True, level_up={"counter": "envenomed", "at_least": 6, "into": "base:odessa_2"}), "claw", 95),
         art(unit("odessa_2", "Odessa, Mistress of Serpents", 3, 4, 5, "Round Start: Give the strongest enemy 1 Venom. Level "
                  "up: you've given 14 Venom.", abilities=[ab("round_start", poison("strongest_enemy", 1))],
                  champion=True, token=True, level_up={"counter": "envenomed", "at_least": 14, "into": "base:odessa_3"}), "claw", 95),
         art(unit("odessa_3", "Odessa, Queen of the Den", 3, 5, 6, "Round Start: Give all enemies 1 Venom.",
                  kw=["challenger"], abilities=[ab("round_start", poison("all_enemies", 1))],
                  champion=True, token=True), "claw", 95),
         deck({"base:odessa": 2, "base:rattler": 3, "base:snakebite": 3, "base:sidewinder": 3, "base:charmed_cobra": 3,
               "base:diamondback": 2, "base:snake_pit": 1, "base:den_of_vipers": 1}),
         power("relic_charmers_flute", "Charmer's Flute", "Odessa only. Round Start: Give the weakest enemy 1 Venom.", [ab("round_start", poison("weakest_enemy", 1))], rarity="epic"),
         [power("star_odessa_1", "Hatchling I", "Game Start: Create a Rattler in hand.", game_start_create("base:rattler")),
          power("star_odessa_2", "Antivenom", "Round Start: Heal your Nexus 1.", [ab("round_start", [heal("own_nexus", 1)])]),
          power("star_odessa_3", "Hatchling III", "Game Start: Create a Rattler and a Snakebite in hand.",
                game_start_create("base:rattler", "base:snakebite")),
          power("star_odessa_4", "Old Bites", "Game Start: You've already given 2 Venom.", [ab("game_start", [counter("envenomed", 2)])]),
          power("star_odessa_5", "Fangs Bared", "When you summon an ally, give the strongest enemy 1 Venom.",
                [ab("ally_summoned", poison("strongest_enemy", 1), restriction={"per_round": 2})]),
          power("star_odessa_6", "Nest", "Round Start: Give all enemies 1 Venom.", [ab("round_start", poison("all_enemies", 1))])],
         "base:diamondback", ("base:item_padded_vest", "Padded Vest (+0|+3) on Odessa"), "base:den_of_vipers",
         ["base:rattler", "base:snakebite"],
         ("base:snakebite", "base:item_thrift_rune", "Your Snakebites start with Thrift Rune (cost 1 less)"))

# =====================================================================================================================
# Hosea Grant, the Railroad Baron (Rails)
# =====================================================================================================================
LAY = [{"op": "reduce_cost", "cards": "costliest_hand_card", "amount": 1}, counter("track", 1)]
RAILS = keyword("rails", "Rails", "Round Start: The costliest card in your hand costs 1 less.", [ab("round_start", LAY)])
CARDS.extend([
    art(unit("rail_worker", "Rail Worker", 1, 1, 2, "", kw=[RAILS]), "gear", 30),
    art(unit("survey_crew", "Survey Crew", 2, 2, 3, "", kw=[RAILS]), "gear", 35),
    art(spell("golden_spike", "Golden Spike", 2, "burst", "The costliest card in your hand costs 2 less. Draw 1.",
              [{"op": "reduce_cost", "cards": "costliest_hand_card", "amount": 2}, draw(1)]), "gear", 30),
    art(unit("express_car", "Express Car", 4, 4, 5, "", kw=[RAILS, "tough"]), "gear", 35),
    art(unit("iron_horse", "Iron Horse", 7, 8, 8, "", kw=["overwhelm"]), "gear", 30),
    art(landmark("railway_depot", "Railway Depot", 2, "Round Start: The costliest card in your hand costs 1 less.",
                 [ab("round_start", LAY)]), "gear", 35),
    art(spell("transcontinental", "Transcontinental", 5, "slow", "Create an Iron Horse in hand. It costs 3 less. Draw 1.",
              [create("base:iron_horse"), {"op": "reduce_cost", "cards": "newest_hand_card", "amount": 3}, draw(1)],
              champion_spell_of="base:hosea"), "gear", 30),
])
b1.EXTRA_ITEMS["hosea"] = extra_items(("base:rail_worker", "Rail Workers"), ("base:golden_spike", "Golden Spikes"),
                                      ("base:survey_crew", "Survey Crews"), ("base:express_car", "Express Cars"))
champion("hosea", "Hosea Grant", "the Railroad Baron", FRONTIER, "Ashfall & Western Railroad",
         "Hosea is laying a railroad across the Ashfall, one mile a day, and he means to reach the far coast before he "
         "dies. Everything gets cheaper where the rails go, and the rails go wherever Hosea points.",
         art(unit("hosea", "Hosea Grant", 3, 2, 4, "Level up: you've laid 4 track.", kw=[RAILS],
                  champion=True, level_up={"counter": "track", "at_least": 4, "into": "base:hosea_2"}), "gear", 30),
         art(unit("hosea_2", "Hosea, Master of the Line", 3, 4, 5, "Round Start: Draw 1 if your hand has 3 or fewer cards. Level "
                  "up: you've laid 10 track.", kw=[RAILS],
                  abilities=[ab("round_start", [draw(1)], conditions=[{"type": "compare", "left": {"count": "hand"}, "op": "<=",
                                                                       "right": 3}])],
                  champion=True, token=True, level_up={"counter": "track", "at_least": 10, "into": "base:hosea_3"}), "gear", 30),
         art(unit("hosea_3", "Hosea, Baron of the Ashfall", 3, 6, 6, "Round Start: Create an Iron Horse in hand and the costliest "
                  "card in your hand costs 2 less.", kw=[RAILS],
                  abilities=[ab("round_start", [create("base:iron_horse"),
                                                {"op": "reduce_cost", "cards": "costliest_hand_card", "amount": 2}])],
                  champion=True, token=True), "gear", 30),
         deck({"base:hosea": 2, "base:rail_worker": 3, "base:survey_crew": 3, "base:golden_spike": 3, "base:express_car": 3,
               "base:iron_horse": 2, "base:railway_depot": 1, "base:transcontinental": 1}),
         power("relic_pocket_timetable", "Pocket Timetable", "Hosea only. Game Start: Create an Iron Horse in hand.",
               game_start_create("base:iron_horse"), rarity="epic"),
         [power("star_hosea_1", "Groundbreaking I", "Game Start: Create a Rail Worker in hand.", game_start_create("base:rail_worker")),
          power("star_hosea_2", "Company Town", "Round Start: Heal your Nexus 1.", [ab("round_start", [heal("own_nexus", 1)])]),
          power("star_hosea_3", "Groundbreaking III", "Game Start: Create a Rail Worker and a Golden Spike in hand.",
                game_start_create("base:rail_worker", "base:golden_spike")),
          power("star_hosea_4", "Surveyed Route", "Game Start: You've already laid 1 track.", [ab("game_start", [counter("track", 1)])]),
          power("star_hosea_5", "Freight Line", "Round Start: The costliest card in your hand costs 1 less.", [ab("round_start", LAY)]),
          power("star_hosea_6", "Full Steam", "When you summon a unit that costs 5 or more, grant it +2|+2.",
                [ab("ally_summoned", [perm("event_unit", 2, 2)],
                    conditions=[{"type": "compare", "left": {"stat": "cost", "of": "event_unit"}, "op": ">=", "right": 5}])])],
         "base:iron_horse", ("base:item_padded_vest", "Padded Vest (+0|+3) on Hosea"), "base:transcontinental",
         ["base:rail_worker", "base:golden_spike"],
         ("base:golden_spike", "base:item_thrift_rune", "Your Golden Spikes start with Thrift Rune (cost 1 less)"))

NEW_IDS = BATCH1_IDS | {x["id"] for x in CARDS + POWERS + RELICS + DECKS + CHAMPS + CONSTS + KEYWORDS}
b1.NEW_IDS = NEW_IDS
b1.FRAGMENT = FRAGMENT

if __name__ == "__main__":
    for kind, entries in [("cards", CARDS), ("powers", POWERS), ("relics", RELICS), ("decks", DECKS),
                          ("champions", CHAMPS), ("constellations", CONSTS), ("keywords", KEYWORDS)]:
        b1.write_fragment(kind, entries)
