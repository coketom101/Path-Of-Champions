"""Worlds Beyond, batch 2: one more champion for each set, all original characters, public-domain museum art only
(tools/art/beyond_art.py). Builds on tools/beyond_batch1.py (its helpers and champion package) and writes its own fragment
files content/packs/beyond/<kind>/beyond_batch2.json. The JSON is the source of truth after tuning.

The Starfall:        Seskra the Seeder (Infest: a parasite planted on enemy units; it eats them each round and hatches
                     Skitterlings on your side when they die).
The Moonward Isles:  Tomoe Shirasagi (Duel: when the unit attacks it first strikes the weakest enemy one on one; new op
                     duel and trigger ally_wins_duel).
Hikari Academy:      Rin Kagehara (Promote: shogi pieces that grow when they reach the enemy Nexus, and can be promoted
                     again)."""
import json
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
FRAGMENT = "beyond_batch2.json"
temp, summon, create, keyword, champion, deck = b1.temp, b1.summon, b1.create, b1.keyword, b1.champion, b1.deck
has_kw, game_start_create, extra_items = b1.has_kw, b1.game_start_create, b1.extra_items

b1.PROFILE.update({
    "seskra": ("control", ["removal", "swarm"], "intermediate"),
    "tomoe": ("aggro", ["removal", "growth"], "intermediate"),
    "rin": ("tempo", ["evasion", "growth"], "expert"),
})


def duel(target, fighter=None, on_win=None):
    d = {"op": "duel", "target": target}
    if fighter:
        d["fighter"] = fighter
    if on_win:
        d["on_win"] = on_win
    return d


# =====================================================================================================================
# THE STARFALL: Seskra the Seeder (Infest)
# =====================================================================================================================
SKITTER = "base:skitterling"
INFEST = keyword("infest", "Infest", "Round Start: I take 1 damage. When I die, the player who infested me summons a "
                 "Skitterling (2|1).",
                 [ab("round_start", [dmg("self", 1)]),
                  ab("on_death", [{"op": "summon", "card": SKITTER, "side": "enemy"},
                                  {"op": "add_counter", "counter": "hatchings", "amount": 1, "side": "enemy"}])],
                 harmful=True)
infest = lambda target: grant(target, INFEST)
ON_HATCH = lambda effects, **kw: ab("enemy_dies", effects, conditions=[has_kw(INFEST)], **kw)
CARDS.extend([
    art(unit("skitterling", "Skitterling", 1, 2, 1, "", token=True), "maw", 95),
    art(unit("seed_spitter", "Seed Spitter", 2, 2, 2, "When summoned: Infest the strongest enemy.",
             abilities=[ab("on_summon", [infest("strongest_enemy")])]), "helix", 90),
    art(spell("spore_lance", "Spore Lance", 1, "burst", "Infest an enemy and deal 1 to it.",
              [infest("chosen"), dmg("chosen", 1)], "enemy_unit"), "helix", 85),
    art(unit("brood_gardener", "Brood Gardener", 3, 3, 3, "When an infested enemy dies, grant me +1|+1.",
             abilities=[ON_HATCH([perm("self", 1, 1)])]), "maw", 90),
    art(unit("host_carrier", "Host Carrier", 4, 3, 4, "When I die, infest every enemy.",
             abilities=[ab("on_death", [infest("all_enemies")])]), "maw", 80),
    art(landmark("hatching_ground", "Hatching Ground", 3, "Round Start: Infest a random enemy.",
                 [ab("round_start", [infest("random_enemy")])]), "helix", 95),
    art(spell("spore_tide", "Spore Tide", 4, "slow", "Infest every enemy.", [infest("all_enemies")],
              champion_spell_of="base:seskra"), "helix", 90),
])
b1.EXTRA_ITEMS["seskra"] = extra_items(("base:seed_spitter", "Seed Spitters"), ("base:spore_lance", "Spore Lances"),
                                       ("base:brood_gardener", "Brood Gardeners"), ("base:host_carrier", "Host Carriers"))
champion("seskra", "Seskra the Seeder", "Seeder", b1.STARFALL, "The Seed Vaults",
         "Seskra was the sky-ship's gardener. The garden is gone, but the seeds came down with her, and seeds need soil. "
         "Warm soil, preferably. Soil that walks around and argues is fine too; it stops arguing after a while.",
         art(unit("seskra", "Seskra the Seeder", 3, 3, 4, "When summoned: Infest the strongest enemy. When an infested enemy dies, "
                  "grant me +1|+1. Level up: 4 infested enemies have hatched.",
                  abilities=[ab("on_summon", [infest("strongest_enemy")]), ON_HATCH([perm("self", 1, 1)])],
                  champion=True, level_up={"counter": "hatchings", "at_least": 4, "into": "base:seskra_2"}), "helix", 90),
         art(unit("seskra_2", "Seskra, Mother of the Swarm", 3, 4, 6, "Round Start: Infest a random enemy. When an infested enemy "
                  "dies, grant me +1|+1 and draw 1 (once a round). Level up: 10 infested enemies have hatched.",
                  abilities=[ab("round_start", [infest("random_enemy")]), ON_HATCH([perm("self", 1, 1)]),
                             ON_HATCH([draw(1)], restriction={"per_round": 1})],
                  champion=True, token=True, level_up={"counter": "hatchings", "at_least": 10, "into": "base:seskra_3"}), "maw", 90),
         art(unit("seskra_3", "Seskra, the Garden Ascendant", 3, 6, 8, "Round Start: Infest every enemy. When an infested enemy dies, "
                  "grant your allies +1|+0.",
                  abilities=[ab("round_start", [infest("all_enemies")]), ON_HATCH([perm("all_allies", 1, 0)])],
                  champion=True, token=True), "maw", 90),
         deck({"base:seskra": 2, "base:seed_spitter": 3, "base:spore_lance": 3, "base:brood_gardener": 3, "base:host_carrier": 2,
               "base:hatching_ground": 1, "base:spore_tide": 1}),
         power("relic_seed_vault_key", "Seed-Vault Key", "Seskra only. Skitterlings you summon get +1|+1.",
               [ab("ally_summoned", [perm("event_unit", 1, 1)], conditions=[{"type": "event_card_is", "card": SKITTER}])],
               rarity="epic"),
         [power("star_seskra_1", "First Seed I", "Game Start: Create a Seed Spitter in hand.", game_start_create("base:seed_spitter")),
          power("star_seskra_2", "Compost", "When an infested enemy dies, heal your Nexus 1.", [ON_HATCH([heal("own_nexus", 1)])]),
          power("star_seskra_3", "First Seed III", "Game Start: Create a Seed Spitter and a Spore Lance in hand.",
                game_start_create("base:seed_spitter", "base:spore_lance")),
          power("star_seskra_4", "Root Rot", "Round Start: Infest the strongest enemy.", [ab("round_start", [infest("strongest_enemy")])]),
          power("star_seskra_5", "Burrowing Young", "When an infested enemy dies, deal 1 to the enemy Nexus.",
                [ON_HATCH([dmg("enemy_nexus", 1)])]),
          power("star_seskra_6", "The Garden Blooms", "When an infested enemy dies, summon another Skitterling (once a round).",
                [ON_HATCH([summon(SKITTER)], restriction={"per_round": 1})])],
         "base:host_carrier", ("base:item_padded_vest", "Padded Vest (+0|+3) on Seskra"), "base:spore_tide",
         ["base:seed_spitter", "base:spore_lance"],
         ("base:spore_lance", "base:item_thrift_rune", "Your Spore Lances start with Thrift Rune (cost 1 less)"))

# =====================================================================================================================
# THE MOONWARD ISLES: Tomoe Shirasagi (Duel)
# =====================================================================================================================
DUEL = keyword("duel", "Duel", "When I attack, I first duel the weakest enemy: I strike it, and if it lives it strikes back.",
               [ab("on_attack", [duel("weakest_enemy")])])
ON_DUEL_WON = lambda effects, **kw: ab("ally_wins_duel", effects, **kw)
CARDS.extend([
    art(unit("crane_disciple", "Crane Disciple", 2, 2, 2, "", kw=[DUEL]), "blade", 190),
    art(unit("wandering_kensei", "Wandering Kensei", 4, 4, 4, "When I win a duel, grant me +1|+1.", kw=[DUEL],
             abilities=[ON_DUEL_WON([perm("self", 1, 1)], conditions=[{"type": "not", "condition": {"type": "event_is_other"}}])]),
        "blade", 195),
    art(spell("thrown_gauntlet", "Thrown Gauntlet", 2, "fast", "Your strongest ally duels an enemy.",
              [duel("chosen", "strongest_ally")], "enemy_unit"), "blade", 185),
    art(spell("whetstone_ritual", "Whetstone Ritual", 1, "burst", "Grant an ally +2|+0 and Duel this round.",
              [temp("chosen", 2, 0), grant("chosen", DUEL, "round")], "ally_unit"), "wave", 190),
    art(landmark("shirasagi_dojo", "Shirasagi Dojo", 3, "When an ally wins a duel, grant it +1|+1.",
                 [ON_DUEL_WON([perm("event_unit", 1, 1)])]), "moon", 195),
    art(spell("crane_wing_strike", "Crane-Wing Strike", 3, "fast", "Grant an ally +2|+2, then it duels the strongest enemy.",
              [perm("chosen", 2, 2), duel("strongest_enemy", "chosen")], "ally_unit", champion_spell_of="base:tomoe"), "blade", 190),
])
b1.EXTRA_ITEMS["tomoe"] = extra_items(("base:crane_disciple", "Crane Disciples"), ("base:thrown_gauntlet", "Thrown Gauntlets"),
                                      ("base:wandering_kensei", "Wandering Kensei"), ("base:crane_disciple", "Crane Disciples"))
champion("tomoe", "Tomoe Shirasagi", "Crane Duelist", b1.ISLES, "Shirasagi Dojo",
         "The white-crane school teaches one lesson: before the armies meet, two people meet. Tomoe walks ahead of every charge "
         "with her sword still sheathed and asks, very politely, which of them would like to go first.",
         art(unit("tomoe", "Tomoe Shirasagi", 4, 4, 5, "Round Start: Grant your weakest other ally Duel. When an ally wins a duel, grant "
                  "it +1|+1. Level up: your allies have won 3 duels.",
                  kw=[DUEL], abilities=[ab("round_start", [grant("weakest_other_ally", DUEL)]), ON_DUEL_WON([perm("event_unit", 1, 1)])],
                  champion=True, level_up={"counter": "duels_won", "at_least": 3, "into": "base:tomoe_2"}), "blade", 190),
         art(unit("tomoe_2", "Tomoe, White Crane Ascending", 4, 6, 6, "Round Start: Grant your weakest other ally Duel. When an ally "
                  "wins a duel, grant it +1|+1 and deal 1 to the enemy Nexus. Level up: your allies have won 8 duels.",
                  kw=[DUEL, "challenger"], abilities=[ab("round_start", [grant("weakest_other_ally", DUEL)]),
                                                      ON_DUEL_WON([perm("event_unit", 1, 1), dmg("enemy_nexus", 1)])],
                  champion=True, token=True, level_up={"counter": "duels_won", "at_least": 8, "into": "base:tomoe_3"}), "blade", 190),
         art(unit("tomoe_3", "Tomoe, the Thousand Duels", 4, 8, 9, "When I attack, I also duel the strongest enemy. When an ally "
                  "wins a duel, grant it +2|+2 and deal 1 to the enemy Nexus.",
                  kw=[DUEL, "challenger"], abilities=[ab("on_attack", [duel("strongest_enemy")]),
                                                      ON_DUEL_WON([perm("event_unit", 2, 2), dmg("enemy_nexus", 1)])],
                  champion=True, token=True), "blade", 190),
         deck({"base:tomoe": 2, "base:crane_disciple": 3, "base:wandering_kensei": 2, "base:thrown_gauntlet": 3,
               "base:whetstone_ritual": 2, "base:shirasagi_dojo": 1, "base:crane_wing_strike": 1}),
         power("relic_crane_feather_cord", "Crane-Feather Cord", "Tomoe only. When an ally wins a duel, draw 1 (once a round).",
               [ON_DUEL_WON([draw(1)], restriction={"per_round": 1})], rarity="epic"),
         [power("star_tomoe_1", "First Bow I", "Game Start: Create a Crane Disciple in hand.", game_start_create("base:crane_disciple")),
          power("star_tomoe_2", "Honoured Victor", "When an ally wins a duel, heal your Nexus 1.", [ON_DUEL_WON([heal("own_nexus", 1)])]),
          power("star_tomoe_3", "First Bow III", "Game Start: Create a Crane Disciple and a Thrown Gauntlet in hand.",
                game_start_create("base:crane_disciple", "base:thrown_gauntlet")),
          power("star_tomoe_4", "Open Challenge", "Round Start: Grant your strongest ally Duel.",
                [ab("round_start", [grant("strongest_ally", DUEL)])]),
          power("star_tomoe_5", "Unbroken Guard", "When an ally wins a duel, grant it Barrier this round.",
                [ON_DUEL_WON([grant("event_unit", "barrier", "round")])]),
          power("star_tomoe_6", "The Crane's Lesson", "When an ally wins a duel, grant your other allies +1|+0.",
                [ON_DUEL_WON([perm("all_allies", 1, 0)])])],
         "base:wandering_kensei", ("base:item_padded_vest", "Padded Vest (+0|+3) on Tomoe"), "base:crane_wing_strike",
         ["base:crane_disciple", "base:thrown_gauntlet"],
         ("base:thrown_gauntlet", "base:item_thrift_rune", "Your Thrown Gauntlets start with Thrift Rune (cost 1 less)"))

# =====================================================================================================================
# HIKARI ACADEMY: Rin Kagehara (Promote)
# =====================================================================================================================
PROMOTE = keyword("promote", "Promote", "When I strike the enemy Nexus, I promote: I get +2|+2 and lose Promote (it can be "
                  "granted again).",
                  [ab("on_nexus_strike", [perm("self", 2, 2), {"op": "remove_keyword", "target": "self", "keyword": "base:promote"},
                                          counter("promotions", 1)])])
CARDS.extend([
    art(unit("first_year_pawn", "First-Year Pawn", 1, 1, 2, "", kw=[PROMOTE]), "spiral", 50),
    art(unit("lance_runner", "Lance Runner", 2, 2, 2, "", kw=[PROMOTE, "quick_attack"]), "blade", 45),
    art(spell("knights_leap", "Knight's Leap", 1, "burst", "Grant an ally Elusive and +1|+0 this round.",
              [grant("chosen", "elusive", "round"), temp("chosen", 1, 0)], "ally_unit"), "spiral", 55),
    art(unit("silver_general", "Silver General", 3, 3, 3, "", kw=[PROMOTE, "tough"]), "gear", 50),
    art(landmark("shogi_club_room", "Shogi Club Room", 2, "Round Start: Grant your weakest ally Promote.",
                 [ab("round_start", [grant("weakest_ally", PROMOTE)])]), "gear", 45),
    art(spell("endgame_study", "Endgame Study", 2, "burst", "Grant your allies with Promote +1|+1. Draw 1.",
              [{"op": "buff", "target": "all_allies", "power": 1, "health": 1, "duration": "permanent", "with_keyword": PROMOTE},
               draw(1)]), "spiral", 50),
    art(spell("opening_move", "Opening Move", 3, "burst", "Grant your allies Promote and Elusive this round.",
              [grant("all_allies", PROMOTE), grant("all_allies", "elusive", "round")], champion_spell_of="base:rin"), "spiral", 45),
])
b1.EXTRA_ITEMS["rin"] = extra_items(("base:first_year_pawn", "First-Year Pawns"), ("base:knights_leap", "Knight's Leaps"),
                                    ("base:lance_runner", "Lance Runners"), ("base:silver_general", "Silver Generals"))
champion("rin", "Rin Kagehara", "Shogi Prodigy", b1.ACADEMY, "The Shogi Club",
         "Rin has never lost a game of shogi, which is why the Academy made her captain of its tournament team rather than "
         "its debate club. She plays the real battles the same way: quiet, three moves ahead, and very fond of her pawns.",
         art(unit("rin", "Rin Kagehara", 3, 3, 3, "Round Start: Grant your weakest other ally Promote. Level up: your units have "
                  "promoted 3 times.",
                  kw=[PROMOTE, "elusive"], abilities=[ab("round_start", [grant("weakest_other_ally", PROMOTE)])],
                  champion=True, level_up={"counter": "promotions", "at_least": 3, "into": "base:rin_2"}), "spiral", 50),
         art(unit("rin_2", "Rin, Three Moves Ahead", 3, 3, 5, "Round Start: Grant your other allies Promote. Level up: your units "
                  "have promoted 8 times.",
                  kw=[PROMOTE, "elusive"], abilities=[ab("round_start", [grant("other_allies", PROMOTE)])],
                  champion=True, token=True, level_up={"counter": "promotions", "at_least": 8, "into": "base:rin_3"}), "spiral", 50),
         art(unit("rin_3", "Rin, Queen of the Board", 3, 5, 7, "Round Start: Grant your allies Promote. When I strike the enemy "
                  "Nexus, grant your allies +1|+1.",
                  kw=[PROMOTE, "elusive"], abilities=[ab("round_start", [grant("all_allies", PROMOTE)]),
                                                      ab("on_nexus_strike", [perm("all_allies", 1, 1)])],
                  champion=True, token=True), "spiral", 50),
         deck({"base:rin": 2, "base:first_year_pawn": 3, "base:lance_runner": 3, "base:knights_leap": 3, "base:silver_general": 2,
               "base:shogi_club_room": 1, "base:endgame_study": 2, "base:opening_move": 1}, troll=1),
         power("relic_folding_shogi_board", "Folding Shogi Board", "Rin only. When an ally strikes the enemy Nexus, draw 1 (once a round).",
               [ab("ally_strikes_nexus", [draw(1)], restriction={"per_round": 1})], rarity="epic"),
         [power("star_rin_1", "First Move I", "Game Start: Create a First-Year Pawn in hand.", game_start_create("base:first_year_pawn")),
          power("star_rin_2", "Tempo", "When an ally strikes the enemy Nexus, heal your Nexus 1.",
                [ab("ally_strikes_nexus", [heal("own_nexus", 1)])]),
          power("star_rin_3", "First Move III", "Game Start: Create a First-Year Pawn and a Knight's Leap in hand.",
                game_start_create("base:first_year_pawn", "base:knights_leap")),
          power("star_rin_4", "Pawn Storm", "Round Start: Grant your weakest ally Promote.", [ab("round_start", [grant("weakest_ally", PROMOTE)])]),
          power("star_rin_5", "Open Files", "Round Start: Grant your allies with Promote Elusive this round.",
                [ab("round_start", [{"op": "grant_keyword", "target": "all_allies", "keyword": "elusive", "duration": "round",
                                     "with_keyword": PROMOTE}])]),
          power("star_rin_6", "Promotion Square", "When an ally strikes the enemy Nexus, grant it +1|+1.",
                [ab("ally_strikes_nexus", [perm("event_unit", 1, 1)])])],
         "base:silver_general", ("base:item_padded_vest", "Padded Vest (+0|+3) on Rin"), "base:opening_move",
         ["base:first_year_pawn", "base:knights_leap"],
         ("base:knights_leap", "base:item_thrift_rune", "Your Knight's Leaps start with Thrift Rune (cost 1 less)"))

NEW_IDS = BATCH1_IDS | {x["id"] for x in CARDS + POWERS + RELICS + DECKS + CHAMPS + CONSTS + KEYWORDS}
b1.NEW_IDS = NEW_IDS
b1.FRAGMENT = FRAGMENT

if __name__ == "__main__":
    for kind, entries in [("cards", CARDS), ("powers", POWERS), ("relics", RELICS), ("decks", DECKS),
                          ("champions", CHAMPS), ("constellations", CONSTS), ("keywords", KEYWORDS)]:
        b1.write_fragment(kind, entries)
