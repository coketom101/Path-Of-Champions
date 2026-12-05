"""Worlds Beyond, batch 12: three more champions for The Ashfall Frontier (toward ten, Thomas 2026-12-05).
All original characters; public-domain museum art only (tools/art/beyond_art.py). Builds on tools/beyond_batch1.py and
writes content/packs/beyond/<kind>/beyond_batch12.json. No engine changes.

  Ezra Thorne, the Frontier Sheriff (Lockup: when summoned, capture the weakest enemy until I leave play).
  Grady Burke, the Blaster (Fuse: a stacking keyword; it burns down each Round Start and the unit explodes at the last).
  Jed Cole, the Prospector (Prospect: Round Start, dig up a Gold Nugget, a 0-cost spell)."""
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
FRAGMENT = "beyond_batch12.json"
temp, summon, create, keyword, champion, deck = b1.temp, b1.summon, b1.create, b1.keyword, b1.champion, b1.deck
has_kw, game_start_create, extra_items = b1.has_kw, b1.game_start_create, b1.extra_items
FRONTIER = "The Ashfall Frontier"

b1.PROFILE.update({
    "ezra": ("control", ["removal"], "intermediate"),
    "grady": ("aggro", ["sacrifice", "removal"], "expert"),
    "jed": ("ramp", ["spells", "growth"], "beginner"),
})

# =====================================================================================================================
# Ezra Thorne, the Frontier Sheriff (Lockup)
# =====================================================================================================================
LOCKUP = keyword("lockup", "Lockup", "When summoned: Capture the weakest enemy until I leave play.",
                 [ab("on_summon", [{"op": "capture", "target": "weakest_enemy"}])])
CAPTURES = "units_captured"
CARDS.extend([
    art(unit("town_deputy", "Town Deputy", 1, 2, 2, "", kw=["challenger"]), "banner", 30),
    art(unit("jail_deputy", "Jail Deputy", 3, 2, 4, "", kw=[LOCKUP]), "banner", 35),
    art(spell("iron_bars", "Iron Bars", 2, "burst", "Grant an ally +0|+3 this round. Draw 1.", [temp("chosen", 0, 3), draw(1)],
              "ally_unit"), "banner", 30),
    art(unit("posse_rider", "Posse Rider", 2, 3, 2, "", kw=["quick_attack"]), "banner", 35),
    art(unit("prison_wagon", "Prison Wagon", 5, 3, 6, "", kw=[LOCKUP, "tough"]), "banner", 30),
    art(landmark("frontier_jailhouse", "Frontier Jailhouse", 3, "Round Start: Create an Iron Bars in hand. When you capture "
                 "an enemy, draw 1 (once a round).", [ab("round_start", [create("base:iron_bars")]),
                                                     ab("you_capture", [draw(1)], restriction={"per_round": 1})]), "banner", 35),
    art(spell("long_arm_of_the_law", "Long Arm of the Law", 4, "slow", "Your strongest ally captures the strongest enemy. "
              "Grant your allies +1|+0.", [{"op": "capture", "target": "strongest_enemy", "holder": "strongest_ally"},
                                            perm("all_allies", 1, 0)], champion_spell_of="base:ezra"), "banner", 30),
])
b1.EXTRA_ITEMS["ezra"] = extra_items(("base:town_deputy", "Town Deputies"), ("base:iron_bars", "Iron Bars"),
                                     ("base:posse_rider", "Posse Riders"), ("base:jail_deputy", "Jail Deputies"))
ON_CAPTURE = lambda effects, **kw: ab("you_capture", effects, **kw)
champion("ezra", "Ezra Thorne", "Frontier Sheriff", FRONTIER, "Cinder Gulch Jailhouse",
         "Ezra has kept the peace in Cinder Gulch for twenty years with one cell, one key and no patience at all. Outlaws "
         "who ride into town usually leave again, eventually, after a long talk through the bars.",
         art(unit("ezra", "Ezra Thorne", 3, 3, 4, "Level up: you've captured 3 enemies.", kw=[LOCKUP],
                  champion=True, level_up={"counter": CAPTURES, "at_least": 3, "into": "base:ezra_2"}), "banner", 30),
         art(unit("ezra_2", "Ezra, Keeper of the Keys", 3, 4, 5, "When I attack, capture the weakest enemy. Level up: you've "
                  "captured 6 enemies.", kw=[LOCKUP], abilities=[ab("on_attack", [{"op": "capture", "target": "weakest_enemy"}])],
                  champion=True, token=True, level_up={"counter": CAPTURES, "at_least": 6, "into": "base:ezra_3"}), "banner", 30),
         art(unit("ezra_3", "Ezra, the Law of the Ashfall", 3, 6, 6, "When I attack, capture the weakest enemy. When you capture "
                  "an enemy, grant your allies +1|+0 this round.", kw=[LOCKUP, "tough"],
                  abilities=[ab("on_attack", [{"op": "capture", "target": "weakest_enemy"}]),
                             ON_CAPTURE([temp("all_allies", 1, 0)])],
                  champion=True, token=True), "banner", 30),
         deck({"base:ezra": 2, "base:town_deputy": 3, "base:jail_deputy": 3, "base:iron_bars": 3, "base:posse_rider": 3,
               "base:prison_wagon": 2, "base:frontier_jailhouse": 1, "base:long_arm_of_the_law": 1}),
         power("relic_sheriffs_star", "Sheriff's Star", "Ezra only. When you capture an enemy, heal your Nexus 2.",
               [ON_CAPTURE([heal("own_nexus", 2)])], rarity="epic"),
         [power("star_ezra_1", "Swearing In I", "Game Start: Create a Jail Deputy in hand.", game_start_create("base:jail_deputy")),
          power("star_ezra_2", "Iron Cuffs", "When you capture an enemy, grant the captor +0|+2.", [ON_CAPTURE([perm("event_unit", 0, 2)])]),
          power("star_ezra_3", "Swearing In III", "Game Start: Create a Jail Deputy and an Iron Bars in hand.",
                game_start_create("base:jail_deputy", "base:iron_bars")),
          power("star_ezra_4", "Known to the Law", "Game Start: You've already captured 1 enemy.", [ab("game_start", [counter(CAPTURES, 1)])]),
          power("star_ezra_5", "Long Ride", "When you capture an enemy, draw 1 (once a round).",
                [ON_CAPTURE([draw(1)], restriction={"per_round": 1})]),
          power("star_ezra_6", "Law of the Land", "Round Start: Grant your strongest ally +1|+1.", [ab("round_start", [perm("strongest_ally", 1, 1)])])],
         "base:prison_wagon", ("base:item_padded_vest", "Padded Vest (+0|+3) on Ezra"), "base:long_arm_of_the_law",
         ["base:town_deputy", "base:iron_bars"],
         ("base:iron_bars", "base:item_thrift_rune", "Your Iron Bars start with Thrift Rune (cost 1 less)"))

# =====================================================================================================================
# Grady Burke, the Blaster (Fuse)
# =====================================================================================================================
FUSE_ID = "base:fuse"
BURNT = [{"type": "compare", "left": {"stacks": FUSE_ID}, "op": "<=", "right": 0}]
MY_POWER = {"stat": "power", "of": "self"}
FUSE = keyword("fuse", "Fuse", "Round Start: I lose 1 Fuse. When the last one burns out, I explode: I deal my Power to the "
               "strongest enemy and the enemy Nexus, then I'm gone.",
               [ab("round_start", [{"op": "add_stacks", "target": "self", "keyword": FUSE_ID, "amount": -1},
                                   {"op": "damage", "target": "strongest_enemy", "amount": MY_POWER, "conditions": BURNT},
                                   {"op": "damage", "target": "enemy_nexus", "amount": MY_POWER, "conditions": BURNT},
                                   dict(counter("blasts", 1), conditions=BURNT),
                                   {"op": "kill", "target": "self", "conditions": BURNT}])],
               stacking=True)
light = lambda target, n: {"op": "add_stacks", "target": target, "keyword": FUSE, "amount": n}


def bomb(id_, name, cost, p, h, fuse, kw=(), hue=15):
    # a printed stacking keyword already brings one stack
    extra = [ab("on_summon", [light("self", fuse - 1)])] if fuse > 1 else []
    return art(unit(id_, name, cost, p, h, "I start with Fuse %d." % fuse, kw=[FUSE] + list(kw), abilities=extra), "flame", hue)


CARDS.extend([
    bomb("powder_monkey", "Powder Monkey", 1, 1, 2, 1),
    bomb("tnt_crate", "Crate of Blasting Powder", 2, 3, 3, 2),
    art(spell("light_the_fuse", "Light the Fuse", 0, "burst", "Grant an ally +1|+0 and Fuse 1.",
              [perm("chosen", 1, 0), light("chosen", 1)], "ally_unit"), "flame", 20),
    bomb("runaway_mine_cart", "Runaway Mine Cart", 3, 3, 3, 1, ["overwhelm"]),
    art(unit("demolition_foreman", "Demolition Foreman", 4, 4, 5, "When summoned: Grant your other allies Fuse 1 and +1|+0.",
             abilities=[ab("on_summon", [light("other_allies", 1), perm("other_allies", 1, 0)])]), "flame", 15),
    art(landmark("blasting_shed", "Blasting Shed", 2, "Round Start: Create a Light the Fuse in hand.",
                 [ab("round_start", [create("base:light_the_fuse")])]), "flame", 20),
    art(spell("big_bang", "Big Bang", 5, "slow", "Deal 2 to all enemies and the enemy Nexus. Draw 1.",
              [dmg("all_enemies", 2), dmg("enemy_nexus", 2), draw(1)], champion_spell_of="base:grady"), "flame", 15),
])
b1.EXTRA_ITEMS["grady"] = extra_items(("base:powder_monkey", "Powder Monkeys"), ("base:big_bang", "Big Bangs"),
                                      ("base:tnt_crate", "Crates of Blasting Powder"), ("base:runaway_mine_cart", "Runaway Mine Carts"))
champion("grady", "Grady Burke", "the Blaster", FRONTIER, "Hollow Tooth Mine",
         "Grady opened the Hollow Tooth mine with one stick of powder and closed three rival claims the same way. His "
         "eyebrows have never grown back, and he says he doesn't miss them.",
         art(unit("grady", "Grady Burke", 3, 3, 3, "When summoned: Grant your weakest other ally Fuse 1 and create a Light the "
                  "Fuse in hand. Level up: 2 allies have exploded.",
                  abilities=[ab("on_summon", [light("weakest_other_ally", 1), create("base:light_the_fuse")])],
                  champion=True, level_up={"counter": "blasts", "at_least": 2, "into": "base:grady_2"}), "flame", 15),
         art(unit("grady_2", "Grady, Master Blaster", 3, 4, 5, "Round Start: Create a Light the Fuse in hand. Level up: 5 allies "
                  "have exploded.", abilities=[ab("round_start", [create("base:light_the_fuse")])],
                  champion=True, token=True, level_up={"counter": "blasts", "at_least": 5, "into": "base:grady_3"}), "flame", 15),
         art(unit("grady_3", "Grady, the Mountain Breaker", 3, 6, 6, "Round Start: Create a Light the Fuse in hand and grant "
                  "your strongest ally +1|+1.", kw=["overwhelm"],
                  abilities=[ab("round_start", [create("base:light_the_fuse"), perm("strongest_ally", 1, 1)])],
                  champion=True, token=True), "flame", 15),
         deck({"base:grady": 2, "base:powder_monkey": 3, "base:tnt_crate": 3, "base:light_the_fuse": 3, "base:runaway_mine_cart": 3,
               "base:demolition_foreman": 2, "base:blasting_shed": 1, "base:big_bang": 1}),
         power("relic_lucky_detonator", "Lucky Detonator", "Grady only. Round Start: Deal 1 to the enemy Nexus.",
               [ab("round_start", [dmg("enemy_nexus", 1)])], rarity="epic"),
         [power("star_grady_1", "Short Fuse I", "Game Start: Create a Powder Monkey in hand.", game_start_create("base:powder_monkey")),
          power("star_grady_2", "Blast Shield", "When you summon an ally, grant it +0|+1.", [ab("ally_summoned", [perm("event_unit", 0, 1)])]),
          power("star_grady_3", "Short Fuse III", "Game Start: Create a Powder Monkey and a Light the Fuse in hand.",
                game_start_create("base:powder_monkey", "base:light_the_fuse")),
          power("star_grady_4", "Old Scars", "Game Start: 1 ally has already exploded.", [ab("game_start", [counter("blasts", 1)])]),
          power("star_grady_5", "Shrapnel", "Round Start: Deal 1 to the weakest enemy.", [ab("round_start", [dmg("weakest_enemy", 1)])]),
          power("star_grady_6", "Chain Reaction", "Round Start: Deal 1 to all enemies.", [ab("round_start", [dmg("all_enemies", 1)])])],
         "base:demolition_foreman", ("base:item_padded_vest", "Padded Vest (+0|+3) on Grady"), "base:big_bang",
         ["base:powder_monkey", "base:light_the_fuse"],
         ("base:big_bang", "base:item_thrift_rune", "Your Big Bangs start with Thrift Rune (cost 1 less)"))

# =====================================================================================================================
# Jed Cole, the Prospector (Prospect, Gold Nuggets)
# =====================================================================================================================
NUGGET = "base:gold_nugget"
CARDS.append(art(spell("gold_nugget", "Gold Nugget", 0, "burst", "Refill 1 mana. Grant an ally +1|+0 this round.",
                       [{"op": "refill_mana", "amount": 1}, temp("chosen", 1, 0)], "ally_unit", token=True), "sun", 45))
PROSPECT = keyword("prospect", "Prospect", "Round Start: I dig up a Gold Nugget (0 mana: Refill 1 mana. Grant an ally +1|+0 this round).",
                   [ab("round_start", [create(NUGGET), counter("nuggets", 1)])])
NUGGET_PLAYED = [{"type": "event_card_is", "card": NUGGET}]
ON_NUGGET = lambda effects, **kw: ab("card_played", effects, conditions=NUGGET_PLAYED, **kw)
CARDS.extend([
    art(unit("claim_staker", "Claim Staker", 1, 1, 2, "", kw=[PROSPECT]), "sun", 40),
    art(spell("pan_for_gold", "Pan for Gold", 1, "burst", "Create a Gold Nugget in hand. Draw 1.", [create(NUGGET), draw(1)]),
        "sun", 45),
    art(unit("pack_mule", "Pack Mule", 2, 2, 3, "", kw=[PROSPECT]), "sun", 40),
    art(unit("sluice_digger", "Sluice Digger", 3, 3, 4, "", kw=[PROSPECT, "tough"]), "sun", 45),
    art(unit("boomtown_brawler", "Boomtown Brawler", 4, 4, 4, "When you play a Gold Nugget, I get +1|+0.",
             abilities=[ON_NUGGET([perm("self", 1, 0)])]), "sun", 40),
    art(landmark("assay_office", "Assay Office", 2, "Round Start: Create a Gold Nugget in hand. When you play a Gold Nugget, "
                 "heal your Nexus 1.", [ab("round_start", [create(NUGGET)]), ON_NUGGET([heal("own_nexus", 1)])]), "sun", 45),
    art(spell("mother_lode", "Mother Lode", 4, "slow", "Create 3 Gold Nuggets in hand. Draw 1.",
              [create(NUGGET), create(NUGGET), create(NUGGET), draw(1)], champion_spell_of="base:jed"), "sun", 40),
])
b1.EXTRA_ITEMS["jed"] = extra_items(("base:claim_staker", "Claim Stakers"), ("base:pan_for_gold", "Pans for Gold"),
                                    ("base:pack_mule", "Pack Mules"), ("base:sluice_digger", "Sluice Diggers"))
champion("jed", "Jed Cole", "the Prospector", FRONTIER, "Lucky Strike Claim",
         "Jed has been digging in the ash hills for forty years and has struck gold eleven times. He spent it all ten "
         "times. He's still deciding about the eleventh, and he keeps digging while he thinks.",
         art(unit("jed", "Jed Cole", 3, 2, 4, "Level up: you've dug up 4 Gold Nuggets.", kw=[PROSPECT],
                  champion=True, level_up={"counter": "nuggets", "at_least": 4, "into": "base:jed_2"}), "sun", 45),
         art(unit("jed_2", "Jed, Struck It Rich", 3, 4, 5, "When you play a Gold Nugget, I get +1|+0. Level up: you've dug up 9 "
                  "Gold Nuggets.", kw=[PROSPECT], abilities=[ON_NUGGET([perm("self", 1, 0)])],
                  champion=True, token=True, level_up={"counter": "nuggets", "at_least": 9, "into": "base:jed_3"}), "sun", 45),
         art(unit("jed_3", "Jed, King of the Ash Hills", 3, 6, 6, "When you play a Gold Nugget, grant your allies +1|+0. Round "
                  "Start: dig up an extra Gold Nugget.", kw=[PROSPECT],
                  abilities=[ON_NUGGET([perm("all_allies", 1, 0)]), ab("round_start", [create(NUGGET)])],
                  champion=True, token=True), "sun", 45),
         deck({"base:jed": 2, "base:claim_staker": 3, "base:pan_for_gold": 3, "base:pack_mule": 3, "base:sluice_digger": 3,
               "base:boomtown_brawler": 2, "base:assay_office": 1, "base:mother_lode": 1}),
         power("relic_gold_pan", "Battered Gold Pan", "Jed only. Game Start: Create 2 Gold Nuggets in hand.",
               [ab("game_start", [create(NUGGET), create(NUGGET)])], rarity="epic"),
         [power("star_jed_1", "Grubstake I", "Game Start: Create a Claim Staker in hand.", game_start_create("base:claim_staker")),
          power("star_jed_2", "Fool's Gold", "When you play a Gold Nugget, heal your Nexus 1.", [ON_NUGGET([heal("own_nexus", 1)])]),
          power("star_jed_3", "Grubstake III", "Game Start: Create a Claim Staker and a Gold Nugget in hand.",
                game_start_create("base:claim_staker", NUGGET)),
          power("star_jed_4", "Old Claim", "Game Start: You've already dug up 1 Gold Nugget.", [ab("game_start", [counter("nuggets", 1)])]),
          power("star_jed_5", "Rich Seam", "When you play a Gold Nugget, grant your strongest ally +0|+1.", [ON_NUGGET([perm("strongest_ally", 0, 1)])]),
          power("star_jed_6", "Gold Fever", "Round Start: Create a Gold Nugget in hand.", [ab("round_start", [create(NUGGET)])])],
         "base:boomtown_brawler", ("base:item_padded_vest", "Padded Vest (+0|+3) on Jed"), "base:mother_lode",
         ["base:claim_staker", "base:pan_for_gold"],
         ("base:pan_for_gold", "base:item_thrift_rune", "Your Pans for Gold start with Thrift Rune (cost 1 less)"))

NEW_IDS = BATCH1_IDS | {x["id"] for x in CARDS + POWERS + RELICS + DECKS + CHAMPS + CONSTS + KEYWORDS}
b1.NEW_IDS = NEW_IDS
b1.FRAGMENT = FRAGMENT

if __name__ == "__main__":
    for kind, entries in [("cards", CARDS), ("powers", POWERS), ("relics", RELICS), ("decks", DECKS),
                          ("champions", CHAMPS), ("constellations", CONSTS), ("keywords", KEYWORDS)]:
        b1.write_fragment(kind, entries)
