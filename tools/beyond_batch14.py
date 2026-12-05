"""Worlds Beyond, batch 14: three more champions for The Gaslit Veil (toward ten, Thomas 2026-12-05).
All original characters; public-domain museum art only (tools/art/beyond_art.py). Builds on tools/beyond_batch1.py and
writes content/packs/beyond/<kind>/beyond_batch14.json. No engine changes.

  Linnet Hargreave, the Dollmaker (Cursed Dolls: she gives the enemy dolls that can't block, are Vulnerable and carry
    Cursed, a harmful keyword that hurts their own Nexus every Round Start; Thomas asked for this playstyle).
  Ambrose Thale, the Inspector (Clue: when I strike a unit, you gain a Clue).
  Edmund Gray, the Wolf of Ashmoor (Feral: when I survive damage, I get +1|+1)."""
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
FRAGMENT = "beyond_batch14.json"
temp, summon, create, keyword, champion, deck = b1.temp, b1.summon, b1.create, b1.keyword, b1.champion, b1.deck
has_kw, game_start_create, extra_items = b1.has_kw, b1.game_start_create, b1.extra_items
VEIL = "The Gaslit Veil"

b1.PROFILE.update({
    "linnet": ("control", ["swarm"], "expert"),
    "thale": ("midrange", ["removal"], "intermediate"),
    "edmund": ("midrange", ["growth", "sacrifice"], "intermediate"),
})

# =====================================================================================================================
# Linnet Hargreave, the Dollmaker (Cursed Dolls given to the enemy)
# =====================================================================================================================
CURSED = keyword("cursed", "Cursed", "Round Start: I deal 1 to my own Nexus.",
                 [ab("round_start", [dmg("own_nexus", 1), {"op": "add_counter", "counter": "curses", "amount": 1, "side": "enemy"}])],
                 harmful=True)
DOLL = "base:cursed_doll"
CARDS.append(art(unit("cursed_doll", "Cursed Doll", 1, 0, 2, "A gift from the Dollmaker. It can't block.",
                      kw=["cant_block", "vulnerable", CURSED], token=True), "mirror", 300))


def gift(n=1):
    return [{"op": "summon", "card": DOLL, "count": n, "side": "enemy"}, counter("dolls_gifted", n)]


GIFT = keyword("gift", "Gift", "When summoned: Give the enemy a Cursed Doll.", [ab("on_summon", gift())])
DOLL_DIES = lambda effects, **kw: ab("enemy_dies", effects, conditions=[{"type": "event_card_is", "card": DOLL}], **kw)
CARDS.extend([
    art(spell("gift_box", "Gift Box", 1, "burst", "Give the enemy a Cursed Doll. Draw 1.", gift() + [draw(1)]), "mirror", 305),
    art(unit("doll_collector", "Doll Collector", 2, 2, 3, "", kw=[GIFT]), "mirror", 300),
    art(unit("marionette", "Marionette", 3, 3, 4, "When an enemy Cursed Doll dies, I get +1|+1.",
             abilities=[DOLL_DIES([perm("self", 1, 1)])]), "mirror", 305),
    art(unit("porcelain_guard", "Porcelain Guard", 4, 3, 5, "", kw=[GIFT, "tough"]), "mirror", 300),
    art(landmark("music_box", "Haunted Music Box", 3, "Round Start: Give the enemy a Cursed Doll.",
                 [ab("round_start", gift())]), "mirror", 305),
    art(spell("dolls_tea_party", "The Dolls' Tea Party", 4, "slow", "Give the enemy two Cursed Dolls. Deal 2 to the enemy "
              "Nexus. Draw 1.", gift(2) + [dmg("enemy_nexus", 2), draw(1)], champion_spell_of="base:linnet"), "mirror", 300),
    art(unit("seamstress", "Midnight Seamstress", 1, 1, 2, "", kw=[GIFT]), "mirror", 305),
])
b1.EXTRA_ITEMS["linnet"] = extra_items(("base:seamstress", "Midnight Seamstresses"), ("base:gift_box", "Gift Boxes"),
                                       ("base:doll_collector", "Doll Collectors"), ("base:marionette", "Marionettes"))
champion("linnet", "Linnet Hargreave", "the Dollmaker", VEIL, "Hargreave's Toy Shop",
         "Linnet's toy shop has the loveliest dolls in the city, and she gives them away for free. Families who take one "
         "home find it at the foot of the bed each morning, a little closer than the night before.",
         art(unit("linnet", "Linnet Hargreave", 3, 2, 4, "Level up: Cursed has struck 4 times.", kw=[GIFT],
                  champion=True, level_up={"counter": "curses", "at_least": 4, "into": "base:linnet_2"}), "mirror", 300),
         art(unit("linnet_2", "Linnet, Mistress of Dolls", 3, 4, 5, "Round Start: Give the enemy a Cursed Doll. Level up: Cursed "
                  "has struck 10 times.", abilities=[ab("round_start", gift())],
                  champion=True, token=True, level_up={"counter": "curses", "at_least": 10, "into": "base:linnet_3"}), "mirror", 300),
         art(unit("linnet_3", "Linnet, Queen of the Toy Box", 3, 6, 6, "Round Start: Give the enemy a Cursed Doll. When an enemy "
                  "Cursed Doll dies, deal 1 to the enemy Nexus.", abilities=[ab("round_start", gift()),
                                                                           DOLL_DIES([dmg("enemy_nexus", 1)])],
                  champion=True, token=True), "mirror", 300),
         deck({"base:linnet": 2, "base:seamstress": 3, "base:gift_box": 3, "base:doll_collector": 3, "base:marionette": 3,
               "base:porcelain_guard": 2, "base:music_box": 1, "base:dolls_tea_party": 1}),
         power("relic_glass_eye", "Doll's Glass Eye", "Linnet only. When an enemy Cursed Doll dies, heal your Nexus 1.",
               [DOLL_DIES([heal("own_nexus", 1)])], rarity="epic"),
         [power("star_linnet_1", "Wrapped with Care I", "Game Start: Create a Gift Box in hand.", game_start_create("base:gift_box")),
          power("star_linnet_2", "Stitched Together", "When you summon an ally, grant it +0|+1.", [ab("ally_summoned", [perm("event_unit", 0, 1)])]),
          power("star_linnet_3", "Wrapped with Care III", "Game Start: Create a Gift Box and a Midnight Seamstress in hand.",
                game_start_create("base:gift_box", "base:seamstress")),
          power("star_linnet_4", "Old Grudges", "Game Start: Cursed has already struck 1 time.", [ab("game_start", [counter("curses", 1)])]),
          power("star_linnet_5", "Pins and Needles", "When an enemy Cursed Doll dies, deal 1 to the weakest enemy.",
                [DOLL_DIES([dmg("weakest_enemy", 1)])]),
          power("star_linnet_6", "A Doll for Every Bed", "Game Start: Give the enemy a Cursed Doll.", [ab("game_start", gift())])],
         "base:porcelain_guard", ("base:item_padded_vest", "Padded Vest (+0|+3) on Linnet"), "base:dolls_tea_party",
         ["base:seamstress", "base:gift_box"],
         ("base:gift_box", "base:item_thrift_rune", "Your Gift Boxes start with Thrift Rune (cost 1 less)"))

# =====================================================================================================================
# Ambrose Thale, the Inspector (Clue)
# =====================================================================================================================
CLUE = keyword("clue", "Clue", "When I strike a unit or the enemy Nexus, you gain a Clue.",
               [ab("on_strike", [counter("clues", 1)]), ab("on_nexus_strike", [counter("clues", 1)])])
CARDS.extend([
    art(unit("constable", "Night Constable", 1, 1, 2, "", kw=[CLUE, "challenger"]), "eye", 210),
    art(spell("magnifying_glass", "Magnifying Glass", 1, "burst", "Grant an ally +1|+1 and Clue. Draw 1.",
              [perm("chosen", 1, 1), {"op": "grant_keyword", "target": "chosen", "keyword": CLUE}, draw(1)], "ally_unit"), "eye", 215),
    art(unit("bloodhound", "Bloodhound", 2, 2, 3, "", kw=[CLUE, "quick_attack"]), "eye", 210),
    art(unit("night_watchman", "Night Watchman", 3, 3, 4, "", kw=[CLUE, "challenger"]), "eye", 215),
    art(unit("consulting_detective", "Consulting Detective", 4, 4, 4, "When summoned: Draw 1.", kw=[CLUE, "challenger"],
             abilities=[ab("on_summon", [draw(1)])]), "eye", 210),
    art(landmark("case_room", "Case Room", 1, "Round Start: Grant your strongest ally Clue and +1|+0.",
                 [ab("round_start", [{"op": "grant_keyword", "target": "strongest_ally", "keyword": CLUE},
                                     perm("strongest_ally", 1, 0)])]), "eye", 215),
    art(spell("the_reveal", "The Reveal", 4, "slow", "Deal 3 to the strongest enemy. Draw 2.",
              [dmg("strongest_enemy", 3), draw(2)], champion_spell_of="base:thale"), "eye", 210),
])
b1.EXTRA_ITEMS["thale"] = extra_items(("base:constable", "Night Constables"), ("base:magnifying_glass", "Magnifying Glasses"),
                                      ("base:bloodhound", "Bloodhounds"), ("base:night_watchman", "Night Watchmen"))
CLUES = {"counter": "clues"}
champion("thale", "Ambrose Thale", "the Inspector", VEIL, "Gaslight Lane Constabulary",
         "Inspector Thale has never failed to close a case. He follows every scratch, every footprint and every lie, "
         "and when the fog lifts he is always standing exactly where the culprit hoped nobody would be.",
         art(unit("thale", "Ambrose Thale", 3, 3, 4, "Level up: you've gathered 3 Clues.", kw=[CLUE, "challenger"],
                  champion=True, level_up={"counter": "clues", "at_least": 3, "into": "base:thale_2"}), "eye", 210),
         art(unit("thale_2", "Thale, on the Trail", 3, 4, 5, "When I attack, deal 1 to the strongest enemy for every 2 Clues "
                  "you've gathered. Level up: you've gathered 8 Clues.", kw=[CLUE, "challenger"],
                  abilities=[ab("on_attack", [dmg("strongest_enemy", {"div": [CLUES, 2]})])],
                  champion=True, token=True, level_up={"counter": "clues", "at_least": 8, "into": "base:thale_3"}), "eye", 210),
         art(unit("thale_3", "Thale, Case Closed", 3, 6, 6, "When I attack, deal 1 to the strongest enemy and the enemy Nexus "
                  "for every 2 Clues you've gathered.", kw=[CLUE, "challenger"],
                  abilities=[ab("on_attack", [dmg("strongest_enemy", {"div": [CLUES, 2]}),
                                              dmg("enemy_nexus", {"div": [CLUES, 2]})])],
                  champion=True, token=True), "eye", 210),
         deck({"base:thale": 2, "base:constable": 3, "base:magnifying_glass": 3, "base:bloodhound": 3, "base:night_watchman": 3,
               "base:consulting_detective": 2, "base:case_room": 1, "base:the_reveal": 1}),
         power("relic_deerstalker", "Inspector's Pocket Watch", "Thale only. Game Start: You've gathered 2 Clues.",
               [ab("game_start", [counter("clues", 2)])], rarity="epic"),
         [power("star_thale_1", "First Lead I", "Game Start: Create a Night Constable in hand.", game_start_create("base:constable")),
          power("star_thale_2", "Keen Eye", "When you summon an ally, grant it +0|+1.", [ab("ally_summoned", [perm("event_unit", 0, 1)])]),
          power("star_thale_3", "First Lead III", "Game Start: Create a Night Constable and a Magnifying Glass in hand.",
                game_start_create("base:constable", "base:magnifying_glass")),
          power("star_thale_4", "Cold Case", "Game Start: You've already gathered 1 Clue.", [ab("game_start", [counter("clues", 1)])]),
          power("star_thale_5", "Elementary", "Round Start: Grant your strongest ally Clue.",
                [ab("round_start", [{"op": "grant_keyword", "target": "strongest_ally", "keyword": CLUE}])]),
          power("star_thale_6", "The Usual Suspects", "Round Start: Deal 1 to the strongest enemy.",
                [ab("round_start", [dmg("strongest_enemy", 1)])])],
         "base:consulting_detective", ("base:item_padded_vest", "Padded Vest (+0|+3) on Thale"), "base:the_reveal",
         ["base:constable", "base:magnifying_glass"],
         ("base:magnifying_glass", "base:item_thrift_rune", "Your Magnifying Glasses start with Thrift Rune (cost 1 less)"))

# =====================================================================================================================
# Edmund Gray, the Wolf of Ashmoor (Feral)
# =====================================================================================================================
FERAL = keyword("feral", "Feral", "When I survive damage, I get +1|+1.",
                [ab("on_survive_damage", [perm("self", 1, 1), counter("frenzy", 1)])])
CARDS.extend([
    art(unit("moonstruck_villager", "Moonstruck Villager", 1, 1, 3, "", kw=[FERAL]), "claw", 25),
    art(unit("moor_hound", "Hound of the Moor", 2, 2, 3, "", kw=[FERAL]), "claw", 30),
    art(spell("silver_scratch", "Silver Scratch", 1, "burst", "Deal 1 to an ally, then grant it +2|+1.",
              [dmg("chosen", 1), perm("chosen", 2, 1)], "ally_unit"), "claw", 25),
    art(unit("pack_alpha", "Pack Alpha", 4, 4, 5, "", kw=[FERAL, "overwhelm"]), "claw", 30),
    art(unit("gnarled_stalker", "Gnarled Stalker", 3, 3, 4, "", kw=[FERAL, "challenger"]), "claw", 25),
    art(landmark("full_moon", "Full Moon", 1, "Round Start: Deal 1 to your strongest ally, then grant it +1|+1.",
                 [ab("round_start", [dmg("strongest_ally", 1), perm("strongest_ally", 1, 1)])]), "moon", 30),
    art(spell("howl_at_the_moon", "Howl at the Moon", 4, "slow", "Deal 1 to all your allies, then grant them +1|+1. Draw 1.",
              [dmg("all_allies", 1), perm("all_allies", 1, 1), draw(1)], champion_spell_of="base:edmund"), "moon", 25),
])
b1.EXTRA_ITEMS["edmund"] = extra_items(("base:moonstruck_villager", "Moonstruck Villagers"), ("base:silver_scratch", "Silver Scratches"),
                                       ("base:moor_hound", "Hounds of the Moor"), ("base:gnarled_stalker", "Gnarled Stalkers"))
champion("edmund", "Edmund Gray", "the Wolf of Ashmoor", VEIL, "Ashmoor Hall",
         "Lord Edmund Gray is the politest man in the county, and he never dines out when the moon is full. On those "
         "nights the hounds of Ashmoor howl, and something far larger than a hound answers them.",
         art(unit("edmund", "Edmund Gray", 3, 3, 4, "Level up: Feral allies have grown 4 times.", kw=[FERAL],
                  champion=True, level_up={"counter": "frenzy", "at_least": 4, "into": "base:edmund_2"}), "claw", 25),
         art(unit("edmund_2", "Edmund, Half-Turned", 3, 5, 5, "Round Start: Deal 1 to me. Level up: Feral allies have grown 9 times.",
                  kw=[FERAL, "regeneration"], abilities=[ab("round_start", [dmg("self", 1)])],
                  champion=True, token=True, level_up={"counter": "frenzy", "at_least": 9, "into": "base:edmund_3"}), "claw", 25),
         art(unit("edmund_3", "The Wolf of Ashmoor", 3, 7, 7, "When I survive damage, grant your other allies +1|+0 too.",
                  kw=[FERAL, "regeneration", "overwhelm"], abilities=[ab("on_survive_damage", [perm("other_allies", 1, 0)])],
                  champion=True, token=True), "claw", 25),
         deck({"base:edmund": 2, "base:moonstruck_villager": 3, "base:moor_hound": 3, "base:silver_scratch": 3,
               "base:gnarled_stalker": 3, "base:pack_alpha": 2, "base:full_moon": 1, "base:howl_at_the_moon": 1}),
         power("relic_silver_locket", "Silver Locket", "Edmund only. When an ally survives damage, heal your Nexus 1.",
               [ab("ally_survives_damage", [heal("own_nexus", 1)], restriction={"per_round": 2})], rarity="epic"),
         [power("star_edmund_1", "Moonrise I", "Game Start: Create a Moonstruck Villager in hand.", game_start_create("base:moonstruck_villager")),
          power("star_edmund_2", "Thick Hide", "When you summon an ally, grant it +0|+1.", [ab("ally_summoned", [perm("event_unit", 0, 1)])]),
          power("star_edmund_3", "Moonrise III", "Game Start: Create a Moonstruck Villager and a Silver Scratch in hand.",
                game_start_create("base:moonstruck_villager", "base:silver_scratch")),
          power("star_edmund_4", "Old Scars", "Game Start: Feral allies have already grown 1 time.", [ab("game_start", [counter("frenzy", 1)])]),
          power("star_edmund_5", "Blood on the Moon", "When an ally survives damage, grant it +1|+0.",
                [ab("ally_survives_damage", [perm("event_unit", 1, 0)])]),
          power("star_edmund_6", "The Hunt Begins", "Round Start: Grant your allies +1|+0 this round.",
                [ab("round_start", [temp("all_allies", 1, 0)])])],
         "base:pack_alpha", ("base:item_padded_vest", "Padded Vest (+0|+3) on Edmund"), "base:howl_at_the_moon",
         ["base:moonstruck_villager", "base:silver_scratch"],
         ("base:silver_scratch", "base:item_thrift_rune", "Your Silver Scratches start with Thrift Rune (cost 1 less)"))

NEW_IDS = BATCH1_IDS | {x["id"] for x in CARDS + POWERS + RELICS + DECKS + CHAMPS + CONSTS + KEYWORDS}
b1.NEW_IDS = NEW_IDS
b1.FRAGMENT = FRAGMENT

if __name__ == "__main__":
    for kind, entries in [("cards", CARDS), ("powers", POWERS), ("relics", RELICS), ("decks", DECKS),
                          ("champions", CHAMPS), ("constellations", CONSTS), ("keywords", KEYWORDS)]:
        b1.write_fragment(kind, entries)
