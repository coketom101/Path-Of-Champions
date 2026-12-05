"""Worlds Beyond, batch 3: a fourth themed set, The Ashfall Frontier (gunslingers, marshals and travelling peddlers of the
ash plains beyond the mountains). All original characters; public-domain museum art only (tools/art/beyond_art.py).
Builds on tools/beyond_batch1.py (helpers and champion package) and writes content/packs/beyond/<kind>/beyond_batch3.json.
No engine changes: Rounds is a stacking pack keyword (spend_stacks), Bounty a harmful one, Tonics are created spell tokens.

  Silas Crowe (Rounds: units load bullets and fire them all at random enemies when they attack).
  Ada Vance (Bounty: post a price on an enemy's head; whoever posted it collects a card when it dies).
  Hettie Brine (Tonics: brew random 1-cost tonic spells; tonic drinkers grow)."""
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
FRAGMENT = "beyond_batch3.json"
temp, summon, create, keyword, champion, deck = b1.temp, b1.summon, b1.create, b1.keyword, b1.champion, b1.deck
has_kw, game_start_create, extra_items = b1.has_kw, b1.game_start_create, b1.extra_items
FRONTIER = "The Ashfall Frontier"

b1.PROFILE.update({
    "silas": ("aggro", ["removal", "engine"], "intermediate"),
    "ada": ("midrange", ["removal", "growth"], "beginner"),
    "hettie": ("combo", ["spells", "growth"], "expert"),
})

# =====================================================================================================================
# Silas Crowe, the Last Shot (Rounds)
# =====================================================================================================================
FIRE = [{"op": "spend_stacks", "target": "self", "keyword": "base:rounds", "effects": [
    {"op": "repeat", "times": {"spent": True}, "effects": [dmg("random_enemy", 1), counter("shots_fired", 1)]}]}]
ROUNDS = keyword("rounds", "Rounds", "Stacking. When I attack or block, I fire every Round I hold: each deals 1 to a random enemy.",
                 [ab("on_attack", FIRE), ab("on_block", FIRE)],
                 stacking=True)
load = lambda target, n: {"op": "add_stacks", "target": target, "keyword": ROUNDS, "amount": n}
CARDS.extend([
    art(unit("deputy_gunhand", "Deputy Gunhand", 2, 2, 2, "When summoned: Load 2 (gain 2 Rounds).",
             abilities=[ab("on_summon", [load("self", 2)])]), "blade", 30),
    art(spell("reload", "Reload", 1, "burst", "Load 3 on an ally. Draw 1.", [load("chosen", 3), draw(1)], "ally_unit"), "gear", 30),
    art(unit("ash_plains_sharpshooter", "Ash-Plains Sharpshooter", 4, 3, 4, "When summoned: Load 3.", kw=["quick_attack"],
             abilities=[ab("on_summon", [load("self", 3)])]), "blade", 25),
    art(landmark("ammunition_wagon", "Ammunition Wagon", 2, "Round Start: Load 1 on your strongest ally.",
                 [ab("round_start", [load("strongest_ally", 1)])]), "gear", 30),
    art(spell("fan_the_hammer", "Fan the Hammer", 3, "fast", "Your allies fire every Round they hold.",
              [{"op": "spend_stacks", "target": "all_allies", "keyword": ROUNDS, "effects": [
                  {"op": "repeat", "times": {"spent": True}, "effects": [dmg("random_enemy", 1), counter("shots_fired", 1)]}]}]),
        "blade", 25),
    art(spell("dead_mans_volley", "Dead Man's Volley", 4, "burst", "Load 2 on every ally. Draw 1.",
              [load("all_allies", 2), draw(1)], champion_spell_of="base:silas"), "blade", 30),
])
b1.EXTRA_ITEMS["silas"] = extra_items(("base:deputy_gunhand", "Deputy Gunhands"), ("base:reload", "Reloads"),
                                      ("base:ash_plains_sharpshooter", "Ash-Plains Sharpshooters"), ("base:deputy_gunhand", "Deputy Gunhands"))
champion("silas", "Silas Crowe", "Last Shot", FRONTIER, "Cinderwell Crossing",
         "Silas has been the fastest gun on the ash plains for thirty years, mostly because everyone faster is buried under "
         "them. He counts his bullets out loud before every fight. It is not a threat. It is a promise he keeps.",
         art(unit("silas", "Silas Crowe", 3, 3, 4, "When summoned: Load 3 on me. Round Start: Load 2 on me. Level up: your units "
                  "have fired 6 Rounds. (Rounds: when I attack or block, each one deals 1 to a random enemy.)",
                  abilities=[ab("on_summon", [load("self", 3)]), ab("round_start", [load("self", 2)])],
                  champion=True, level_up={"counter": "shots_fired", "at_least": 6, "into": "base:silas_2"}), "blade", 30),
         art(unit("silas_2", "Silas, Six Chambers", 3, 5, 5, "Round Start: Load 1 on every ally and 1 more on me. Level up: your units have fired 16 Rounds.",
                  abilities=[ab("round_start", [load("all_allies", 1), load("self", 1)])],
                  champion=True, token=True, level_up={"counter": "shots_fired", "at_least": 16, "into": "base:silas_3"}), "blade", 30),
         art(unit("silas_3", "Silas, the Last Shot", 3, 6, 7, "Round Start: Load 2 on every ally.", kw=["quick_attack"],
                  abilities=[ab("round_start", [load("all_allies", 2)])], champion=True, token=True), "blade", 30),
         deck({"base:silas": 2, "base:deputy_gunhand": 3, "base:reload": 3, "base:ash_plains_sharpshooter": 2, "base:ammunition_wagon": 1,
               "base:fan_the_hammer": 2, "base:dead_mans_volley": 1}),
         power("relic_lucky_cartridge", "Lucky Cartridge", "Silas only. Round Start: Load 1 on your weakest ally.",
               [ab("round_start", [load("weakest_ally", 1)])], rarity="epic"),
         [power("star_silas_1", "Quick Hands I", "Game Start: Create a Deputy Gunhand in hand.", game_start_create("base:deputy_gunhand")),
          power("star_silas_2", "Steady Aim", "Round Start: Load 1 on your strongest ally.", [ab("round_start", [load("strongest_ally", 1)])]),
          power("star_silas_3", "Quick Hands III", "Game Start: Create a Deputy Gunhand and a Reload in hand.",
                game_start_create("base:deputy_gunhand", "base:reload")),
          power("star_silas_4", "Bandolier", "When you summon an ally, Load 1 on it.", [ab("ally_summoned", [load("event_unit", 1)])]),
          power("star_silas_5", "Ricochet", "When an enemy dies, Load 1 on your strongest ally (once a round).",
                [ab("enemy_dies", [load("strongest_ally", 1)], restriction={"per_round": 1})]),
          power("star_silas_6", "High Noon", "Round Start: Load 2 on your champions.", [ab("round_start", [load("ally_champions", 2)])])],
         "base:ash_plains_sharpshooter", ("base:item_padded_vest", "Padded Vest (+0|+3) on Silas"), "base:dead_mans_volley",
         ["base:deputy_gunhand", "base:reload"],
         ("base:reload", "base:item_thrift_rune", "Your Reloads start with Thrift Rune (cost 1 less)"))

# =====================================================================================================================
# Ada Vance, the Ashfall Marshal (Bounty)
# =====================================================================================================================
BOUNTY = keyword("bounty", "Bounty", "Wanted, dead or alive. When I die, the player who posted me collects: they draw 1.",
                 [ab("on_death", [{"op": "draw", "amount": 1, "side": "enemy"},
                                  {"op": "add_counter", "counter": "bounties", "amount": 1, "side": "enemy"}])],
                 harmful=True)
post = lambda target: [grant(target, BOUNTY), grant(target, "vulnerable")]
ON_COLLECT = lambda effects, **kw: ab("enemy_dies", effects, conditions=[has_kw(BOUNTY)], **kw)
CARDS.extend([
    art(spell("wanted_poster", "Wanted Poster", 1, "burst", "Post a Bounty on an enemy (it gains Bounty and Vulnerable).",
              post("chosen"), "enemy_unit"), "eye", 35),
    art(unit("tin_star_deputy", "Tin-Star Deputy", 2, 2, 3, "When summoned: Post a Bounty on the strongest enemy.",
             abilities=[ab("on_summon", post("strongest_enemy"))]), "moon", 35),
    art(unit("bounty_hunter", "Bounty Hunter", 3, 3, 3, "When a Bounty enemy dies, grant me +1|+1.", kw=["challenger"],
             abilities=[ON_COLLECT([perm("self", 1, 1)])]), "blade", 35),
    art(spell("dead_or_alive", "Dead or Alive", 3, "fast", "Post a Bounty on an enemy and deal 2 to it.",
              post("chosen") + [dmg("chosen", 2)], "enemy_unit"), "blade", 40),
    art(landmark("marshals_office", "Marshal's Office", 3, "When a Bounty enemy dies, grant your allies +1|+0.",
                 [ON_COLLECT([perm("all_allies", 1, 0)])]), "moon", 40),
    art(spell("posse_ride", "Posse Ride", 4, "slow", "Rally. Post a Bounty on the strongest enemy.",
              [{"op": "rally"}] + post("strongest_enemy"), champion_spell_of="base:ada"), "blade", 35),
])
b1.EXTRA_ITEMS["ada"] = extra_items(("base:tin_star_deputy", "Tin-Star Deputies"), ("base:wanted_poster", "Wanted Posters"),
                                    ("base:bounty_hunter", "Bounty Hunters"), ("base:bounty_hunter", "Bounty Hunters"))
champion("ada", "Ada Vance", "Ashfall Marshal", FRONTIER, "Cinderwell Crossing",
         "The ash towns had no law until Ada rode in with a satchel of blank posters and a very good memory for faces. "
         "She writes the price, nails it to the board, and then goes to collect. She has never had to write a name twice.",
         art(unit("ada", "Ada Vance", 4, 4, 4, "Round Start: Post a Bounty on the strongest enemy. When a Bounty enemy dies, grant me "
                  "+1|+1 and gain 1 gold. Level up: you've collected 3 Bounties.",
                  kw=["challenger"], abilities=[ab("round_start", post("strongest_enemy")),
                                                ON_COLLECT([perm("self", 1, 1), {"op": "gain_gold", "amount": 1}])],
                  champion=True, level_up={"counter": "bounties", "at_least": 3, "into": "base:ada_2"}), "moon", 35),
         art(unit("ada_2", "Ada, Law of the Plains", 4, 5, 6, "Round Start: Post a Bounty on the strongest enemy. When a Bounty enemy "
                  "dies, grant your allies +1|+1 and gain 1 gold. Level up: you've collected 7 Bounties.",
                  kw=["challenger"], abilities=[ab("round_start", post("strongest_enemy")),
                                                ON_COLLECT([perm("all_allies", 1, 1), {"op": "gain_gold", "amount": 1}])],
                  champion=True, token=True, level_up={"counter": "bounties", "at_least": 7, "into": "base:ada_3"}), "moon", 35),
         art(unit("ada_3", "Ada, the Last Marshal", 4, 7, 8, "Round Start: Post a Bounty on the strongest and the weakest enemy. When a "
                  "Bounty enemy dies, grant your allies +1|+1, deal 1 to the enemy Nexus and gain 1 gold.",
                  kw=["challenger", "tough"], abilities=[ab("round_start", post("strongest_enemy") + post("weakest_enemy")),
                                                         ON_COLLECT([perm("all_allies", 1, 1), dmg("enemy_nexus", 1),
                                                                     {"op": "gain_gold", "amount": 1}])],
                  champion=True, token=True), "moon", 35),
         deck({"base:ada": 2, "base:wanted_poster": 3, "base:tin_star_deputy": 3, "base:bounty_hunter": 3, "base:dead_or_alive": 2,
               "base:marshals_office": 1, "base:posse_ride": 1}),
         power("relic_tarnished_tin_star", "Tarnished Tin Star", "Ada only. When a Bounty enemy dies, heal your Nexus 2.",
               [ON_COLLECT([heal("own_nexus", 2)])], rarity="epic"),
         [power("star_ada_1", "Fresh Posters I", "Game Start: Create a Wanted Poster in hand.", game_start_create("base:wanted_poster")),
          power("star_ada_2", "Reward Money", "When a Bounty enemy dies, gain 1 gold.", [ON_COLLECT([{"op": "gain_gold", "amount": 1}])]),
          power("star_ada_3", "Fresh Posters III", "Game Start: Create a Wanted Poster and a Tin-Star Deputy in hand.",
                game_start_create("base:wanted_poster", "base:tin_star_deputy")),
          power("star_ada_4", "Deputised", "When a Bounty enemy dies, grant your strongest ally +1|+1.",
                [ON_COLLECT([perm("strongest_ally", 1, 1)])]),
          power("star_ada_5", "Most Wanted", "Round Start: Post a Bounty on the weakest enemy.", [ab("round_start", post("weakest_enemy"))]),
          power("star_ada_6", "Justice Rides", "When a Bounty enemy dies, deal 2 to the enemy Nexus.",
                [ON_COLLECT([dmg("enemy_nexus", 2)])])],
         "base:bounty_hunter", ("base:item_padded_vest", "Padded Vest (+0|+3) on Ada"), "base:posse_ride",
         ["base:wanted_poster", "base:tin_star_deputy"],
         ("base:wanted_poster", "base:item_thrift_rune", "Your Wanted Posters start with Thrift Rune (cost 1 less)"))

# =====================================================================================================================
# Hettie Brine, the Tonic Peddler (Tonics)
# =====================================================================================================================
TONIC_IDS = ["base:bitter_tonic", "base:sweet_tonic", "base:fizzy_tonic", "base:smoky_tonic"]
BREW = {"op": "choose_random", "options": [[create(t)] for t in TONIC_IDS]}
DRINK = counter("tonics", 1)
tonic = lambda id, name, text, effects, target=None, motif="spiral": art(
    spell(id, name, 1, "burst", text, effects + [DRINK], target, token=True, subtypes=["tonic"]), motif, 140)
ON_TONIC = lambda effects, **kw: ab("spell_cast", effects, conditions=[{"type": "event_card_subtype", "subtype": "tonic"}], **kw)
CARDS.extend([
    tonic("bitter_tonic", "Bitter Tonic", "Grant an ally +1|+1.", [perm("chosen", 1, 1)], "ally_unit"),
    tonic("sweet_tonic", "Sweet Tonic", "Heal your Nexus 2 and an ally 2.", [heal("own_nexus", 2), heal("chosen", 2)], "ally_unit"),
    tonic("fizzy_tonic", "Fizzy Tonic", "Draw 1.", [draw(1)]),
    tonic("smoky_tonic", "Smoky Tonic", "Grant an ally Elusive and +1|+0 this round.",
          [grant("chosen", "elusive", "round"), temp("chosen", 1, 0)], "ally_unit"),
    art(unit("travelling_barker", "Travelling Barker", 2, 2, 2, "When summoned: Brew (create a random Tonic in hand).",
             abilities=[ab("on_summon", [BREW])]), "spiral", 135),
    art(unit("tonic_tester", "Tonic Tester", 1, 1, 2, "When you drink a Tonic, grant me +1|+1.",
             abilities=[ON_TONIC([perm("self", 1, 1)])]), "helix", 140),
    art(unit("rattlesnake_wrangler", "Rattlesnake Wrangler", 3, 3, 3, "When you drink a Tonic, deal 1 to a random enemy.",
             abilities=[ON_TONIC([dmg("random_enemy", 1)])]), "maw", 135),
    art(spell("patent_remedy", "Patent Remedy", 2, "burst", "Brew twice.", [BREW, BREW]), "spiral", 140),
    art(landmark("medicine_wagon", "Medicine Wagon", 2, "Round Start: Brew.", [ab("round_start", [BREW])]), "gear", 140),
    art(spell("miracle_cure", "Miracle Cure", 3, "burst", "Brew three times.", [BREW, BREW, BREW],
              champion_spell_of="base:hettie"), "spiral", 140),
])
b1.EXTRA_ITEMS["hettie"] = extra_items(("base:travelling_barker", "Travelling Barkers"), ("base:patent_remedy", "Patent Remedies"),
                                       ("base:tonic_tester", "Tonic Testers"), ("base:rattlesnake_wrangler", "Rattlesnake Wranglers"))
champion("hettie", "Hettie Brine", "Tonic Peddler", FRONTIER, "The Medicine Road",
         "Hettie's wagon rattles into town with forty bottles and forty promises. Some of the bottles cure what ails you. "
         "Some just taste of smoke and liquorice. She has never once told anybody which is which, and the town never asks twice.",
         art(unit("hettie", "Hettie Brine", 2, 2, 3, "When summoned and Round Start: Brew (create a random Tonic in hand). Level up: "
                  "you've drunk 6 Tonics.",
                  abilities=[ab("on_summon", [BREW]), ab("round_start", [BREW])],
                  champion=True, level_up={"counter": "tonics", "at_least": 6, "into": "base:hettie_2"}), "spiral", 140),
         art(unit("hettie_2", "Hettie, Cure-All", 2, 3, 5, "Round Start: Brew. When you drink a Tonic, grant your weakest ally "
                  "+1|+1. Level up: you've drunk 14 Tonics.",
                  abilities=[ab("round_start", [BREW]), ON_TONIC([perm("weakest_ally", 1, 1)])],
                  champion=True, token=True, level_up={"counter": "tonics", "at_least": 14, "into": "base:hettie_3"}), "spiral", 140),
         art(unit("hettie_3", "Hettie, the Elixir of Ash", 2, 5, 7, "Round Start: Brew twice. When you drink a Tonic, grant your allies "
                  "+1|+0 and heal your Nexus 1.",
                  abilities=[ab("round_start", [BREW, BREW]), ON_TONIC([perm("all_allies", 1, 0), heal("own_nexus", 1)])],
                  champion=True, token=True), "spiral", 140),
         deck({"base:hettie": 2, "base:travelling_barker": 3, "base:tonic_tester": 3, "base:rattlesnake_wrangler": 3,
               "base:patent_remedy": 2, "base:medicine_wagon": 1, "base:miracle_cure": 1}),
         power("relic_cracked_dosing_spoon", "Cracked Tonic Bottle", "Hettie only. When you drink a Tonic, heal your Nexus 1.",
               [ON_TONIC([heal("own_nexus", 1)])], rarity="epic"),
         [power("star_hettie_1", "Free Sample I", "Game Start: Brew.", [ab("game_start", [BREW])]),
          power("star_hettie_2", "Repeat Customer", "When you drink a Tonic, grant your strongest ally +1|+0.",
                [ON_TONIC([perm("strongest_ally", 1, 0)])]),
          power("star_hettie_3", "Free Sample III", "Game Start: Brew twice and create a Travelling Barker in hand.",
                [ab("game_start", [BREW, BREW, create("base:travelling_barker")])]),
          power("star_hettie_4", "Secret Recipe", "Round Start: Brew.", [ab("round_start", [BREW])]),
          power("star_hettie_5", "Strong Stuff", "When you drink a Tonic, grant your weakest ally +1|+1.",
                [ON_TONIC([perm("weakest_ally", 1, 1)])]),
          power("star_hettie_6", "Elixir of Ash", "When you drink a Tonic, deal 1 to the enemy Nexus.",
                [ON_TONIC([dmg("enemy_nexus", 1)])])],
         "base:rattlesnake_wrangler", ("base:item_padded_vest", "Padded Vest (+0|+3) on Hettie"), "base:miracle_cure",
         ["base:travelling_barker", "base:patent_remedy"],
         ("base:patent_remedy", "base:item_thrift_rune", "Your Patent Remedies start with Thrift Rune (cost 1 less)"))

NEW_IDS = BATCH1_IDS | {x["id"] for x in CARDS + POWERS + RELICS + DECKS + CHAMPS + CONSTS + KEYWORDS}
b1.NEW_IDS = NEW_IDS
b1.FRAGMENT = FRAGMENT

if __name__ == "__main__":
    for kind, entries in [("cards", CARDS), ("powers", POWERS), ("relics", RELICS), ("decks", DECKS),
                          ("champions", CHAMPS), ("constellations", CONSTS), ("keywords", KEYWORDS)]:
        b1.write_fragment(kind, entries)
