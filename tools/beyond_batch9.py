"""Worlds Beyond, batch 9: the last three champions for The Moonward Isles (it reaches ten, Thomas 2026-12-05).
All original characters; public-domain museum art only (tools/art/beyond_art.py). Builds on tools/beyond_batch1.py and
writes content/packs/beyond/<kind>/beyond_batch9.json. No engine changes.

  Tsubaki, the Fox Bride (Foxfire: a harmful stacking keyword; at Round End the unit burns for each Foxfire).
  Hanae, the Tea Master (Serenity: at Round End, if you didn't attack this round, I get +0|+1).
  Kenzo, the Bonsai Keeper (Prune: deal 1 to an ally, then grant it +1|+2; pruned allies that survive grow strong)."""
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
FRAGMENT = "beyond_batch9.json"
temp, summon, create, keyword, champion, deck = b1.temp, b1.summon, b1.create, b1.keyword, b1.champion, b1.deck
has_kw, game_start_create, extra_items, at_least = b1.has_kw, b1.game_start_create, b1.extra_items, b1.at_least
ISLES = b1.ISLES

b1.PROFILE.update({
    "tsubaki": ("control", ["removal"], "intermediate"),
    "hanae": ("control", ["defence", "growth"], "beginner"),
    "kenzo": ("midrange", ["growth"], "expert"),
})
HAS_ENEMY = {"type": "compare", "left": {"count": "enemies"}, "op": ">=", "right": 1}


# =====================================================================================================================
# Tsubaki, the Fox Bride (Foxfire)
# =====================================================================================================================
FOXFIRE = keyword("foxfire", "Foxfire", "Stacking, harmful. Round End: I take 1 damage for each Foxfire, then one Foxfire goes out.",
                  [ab("round_end", [{"op": "damage", "target": "self", "amount": {"stacks": "base:foxfire"}},
                                    {"op": "add_stacks", "target": "self", "keyword": "base:foxfire", "amount": -1}])],
                  stacking=True, harmful=True)


def kindle(target, n):
    """Light Foxfire on enemies (counter foxfire_lit)."""
    return [{"op": "add_stacks", "target": target, "keyword": FOXFIRE, "amount": n}, counter("foxfire_lit", n)]


CARDS.extend([
    art(unit("fox_kit", "Fox Kit", 1, 1, 2, "When summoned: Light 1 Foxfire on the strongest enemy.",
             abilities=[ab("on_summon", kindle("strongest_enemy", 1), conditions=[HAS_ENEMY])]), "spiral", 25),
    art(spell("will_o_wisp", "Will-o'-Wisp", 1, "burst", "Light 2 Foxfire on an enemy.", kindle("chosen", 2), "enemy_unit"),
        "spiral", 25),
    art(unit("lantern_procession", "Lantern Procession", 3, 3, 3, "When summoned: Light 1 Foxfire on every enemy.",
             abilities=[ab("on_summon", kindle("all_enemies", 1), conditions=[HAS_ENEMY])]), "spiral", 30),
    art(unit("nine_tailed_matron", "Nine-Tailed Matron", 5, 5, 5, "Round Start: Light 1 Foxfire on the strongest enemy.",
             kw=["elusive"], abilities=[ab("round_start", kindle("strongest_enemy", 1), conditions=[HAS_ENEMY])]), "maw", 25),
    art(spell("fox_wedding_rain", "Fox Wedding Rain", 3, "fast", "Light 1 Foxfire on every enemy. Draw 1.",
              kindle("all_enemies", 1) + [draw(1)]), "spiral", 30),
    art(landmark("shrine_of_lanterns", "Shrine of Lanterns", 1, "Round Start: Light 1 Foxfire on a random enemy.",
                 [ab("round_start", kindle("random_enemy", 1), conditions=[HAS_ENEMY])]), "spiral", 30),
    art(spell("foxfire_bloom", "Foxfire Bloom", 5, "slow", "Light 2 Foxfire on every enemy, then deal 1 to every enemy.",
              kindle("all_enemies", 2) + [dmg("all_enemies", 1)], champion_spell_of="base:tsubaki"), "spiral", 25),
])
b1.EXTRA_ITEMS["tsubaki"] = extra_items(("base:fox_kit", "Fox Kits"), ("base:will_o_wisp", "Will-o'-Wisps"),
                                        ("base:lantern_procession", "Lantern Processions"), ("base:nine_tailed_matron", "Nine-Tailed Matrons"))
champion("tsubaki", "Tsubaki", "The Fox Bride", ISLES, "Kitsunebi Woods",
         "On rainy evenings when the sun still shines, a wedding procession of lanterns winds through the cedar woods. "
         "Tsubaki leads it in white. Those who follow the lights home find their sleeves smouldering by morning.",
         art(unit("tsubaki", "Tsubaki", 3, 2, 4, "Round Start: Light 1 Foxfire on the strongest enemy. Level up: you've lit 8 "
                  "Foxfire.", kw=["elusive"], abilities=[ab("round_start", kindle("strongest_enemy", 1), conditions=[HAS_ENEMY])],
                  champion=True, level_up={"counter": "foxfire_lit", "at_least": 8, "into": "base:tsubaki_2"}), "spiral", 25),
         art(unit("tsubaki_2", "Tsubaki, Lantern of the Woods", 3, 4, 5, "Round Start: Light 1 Foxfire on every enemy. Level up: "
                  "you've lit 20 Foxfire.", kw=["elusive"],
                  abilities=[ab("round_start", kindle("all_enemies", 1), conditions=[HAS_ENEMY])],
                  champion=True, token=True, level_up={"counter": "foxfire_lit", "at_least": 20, "into": "base:tsubaki_3"}), "spiral", 25),
         art(unit("tsubaki_3", "Tsubaki, Nine Tails Burning", 3, 6, 6, "Round Start: Light 1 Foxfire on every enemy and 1 more on "
                  "the strongest. When an enemy dies, heal your Nexus 1.", kw=["elusive"],
                  abilities=[ab("round_start", kindle("all_enemies", 1) + kindle("strongest_enemy", 1), conditions=[HAS_ENEMY]),
                             ab("enemy_dies", [heal("own_nexus", 1)])],
                  champion=True, token=True), "spiral", 25),
         deck({"base:tsubaki": 2, "base:fox_kit": 3, "base:will_o_wisp": 3, "base:lantern_procession": 3,
               "base:fox_wedding_rain": 2, "base:nine_tailed_matron": 2, "base:shrine_of_lanterns": 1, "base:foxfire_bloom": 1}),
         power("relic_fox_mask", "White Fox Mask", "Tsubaki only. When you summon an ally, Light 1 Foxfire on the weakest enemy "
               "(once a round).", [ab("ally_summoned", kindle("weakest_enemy", 1), conditions=[HAS_ENEMY],
                                      restriction={"per_round": 1})], rarity="epic"),
         [power("star_tsubaki_1", "First Lantern I", "Game Start: Create a Fox Kit in hand.", game_start_create("base:fox_kit")),
          power("star_tsubaki_2", "Warm Lanterns", "Round End: Heal your Nexus 1.", [ab("round_end", [heal("own_nexus", 1)])]),
          power("star_tsubaki_3", "First Lantern III", "Game Start: Create a Fox Kit and a Will-o'-Wisp in hand.",
                game_start_create("base:fox_kit", "base:will_o_wisp")),
          power("star_tsubaki_4", "Old Rumours", "Game Start: You've already lit 3 Foxfire.", [ab("game_start", [counter("foxfire_lit", 3)])]),
          power("star_tsubaki_5", "Spreading Flame", "When an enemy dies, Light 1 Foxfire on the strongest enemy.",
                [ab("enemy_dies", kindle("strongest_enemy", 1), conditions=[HAS_ENEMY])]),
          power("star_tsubaki_6", "Wedding Night", "Round Start: Light 1 Foxfire on every enemy.",
                [ab("round_start", kindle("all_enemies", 1), conditions=[HAS_ENEMY])])],
         "base:nine_tailed_matron", ("base:item_padded_vest", "Padded Vest (+0|+3) on Tsubaki"), "base:foxfire_bloom",
         ["base:fox_kit", "base:will_o_wisp"],
         ("base:will_o_wisp", "base:item_thrift_rune", "Your Will-o'-Wisps start with Thrift Rune (cost 1 less)"))

# =====================================================================================================================
# Hanae, the Tea Master (Serenity)
# =====================================================================================================================
CALM = {"type": "not", "condition": at_least("attacks_round", 1)}
SERENITY = keyword("serenity", "Serenity", "Round End: If you didn't attack this round, I get +0|+1.",
                   [ab("round_end", [perm("self", 0, 1), counter("serene", 1)], conditions=[CALM])])
CARDS.extend([
    art(unit("tea_server", "Tea Server", 1, 1, 3, "", kw=[SERENITY]), "spiral", 120),
    art(unit("garden_sweeper", "Garden Sweeper", 2, 2, 3, "When summoned: Heal your Nexus 2.", kw=[SERENITY],
             abilities=[ab("on_summon", [heal("own_nexus", 2)])]), "spiral", 115),
    art(spell("whisked_matcha", "Whisked Matcha", 1, "burst", "Grant an ally +1|+2 and Serenity.",
              [perm("chosen", 1, 2), {"op": "grant_keyword", "target": "chosen", "keyword": SERENITY}], "ally_unit"), "spiral", 120),
    art(unit("stone_lantern_guard", "Stone-Lantern Guard", 4, 3, 6, "", kw=[SERENITY, "tough"]), "spiral", 110),
    art(landmark("tea_house", "Tea House", 2, "Round End: If you didn't attack this round, grant your allies +0|+1.",
                 [ab("round_end", [perm("all_allies", 0, 1)], conditions=[CALM])]), "spiral", 120),
    art(spell("still_water", "Still Water", 3, "fast", "Grant your allies +0|+2 this round. Draw 1.",
              [temp("all_allies", 0, 2), draw(1)]), "spiral", 115),
    art(spell("the_long_ceremony", "The Long Ceremony", 5, "slow", "Grant your allies Serenity and +1|+1. Heal your Nexus 3.",
              [{"op": "grant_keyword", "target": "all_allies", "keyword": SERENITY}, perm("all_allies", 1, 1), heal("own_nexus", 3)],
              champion_spell_of="base:hanae"), "spiral", 115),
])
b1.EXTRA_ITEMS["hanae"] = extra_items(("base:tea_server", "Tea Servers"), ("base:whisked_matcha", "Whisked Matchas"),
                                      ("base:garden_sweeper", "Garden Sweepers"), ("base:stone_lantern_guard", "Stone-Lantern Guards"))
HANAE_TEXT = "Serenity gives your allies its growth too"
champion("hanae", "Hanae Shizuka", "The Tea Master", ISLES, "Kōyō Tea House",
         "War has come to the island four times in Hanae's long life, and four times she has kept the tea house open. "
         "Soldiers who sit with her leave calmer, steadier and very much harder to kill.",
         art(unit("hanae", "Hanae Shizuka", 3, 2, 5, "Round End: If you didn't attack this round, grant your weakest ally +1|+1. "
                  "Level up: your allies have been Serene 8 times.", kw=[SERENITY],
                  abilities=[ab("round_end", [perm("weakest_ally", 1, 1)], conditions=[CALM])],
                  champion=True, level_up={"counter": "serene", "at_least": 8, "into": "base:hanae_2"}), "spiral", 115),
         art(unit("hanae_2", "Hanae, Keeper of the Kettle", 3, 4, 6, "Round End: If you didn't attack this round, grant your "
                  "allies +1|+1. Level up: your allies have been Serene 20 times.", kw=[SERENITY],
                  abilities=[ab("round_end", [perm("all_allies", 1, 1)], conditions=[CALM])],
                  champion=True, token=True, level_up={"counter": "serene", "at_least": 20, "into": "base:hanae_3"}), "spiral", 115),
         art(unit("hanae_3", "Hanae, the Unhurried", 3, 6, 8, "Round End: If you didn't attack this round, grant your allies "
                  "+1|+1 and Serenity. When you attack, your allies get +1|+0 this round.", kw=[SERENITY],
                  abilities=[ab("round_end", [perm("all_allies", 1, 1), {"op": "grant_keyword", "target": "all_allies",
                                                                         "keyword": SERENITY}], conditions=[CALM]),
                             ab("ally_attacks", [temp("all_allies", 1, 0)], restriction={"per_round": 1})],
                  champion=True, token=True), "spiral", 115),
         deck({"base:hanae": 2, "base:tea_server": 3, "base:garden_sweeper": 3, "base:whisked_matcha": 3,
               "base:stone_lantern_guard": 2, "base:still_water": 2, "base:tea_house": 1, "base:the_long_ceremony": 1}),
         power("relic_tea_bowl", "Cracked Tea Bowl", "Hanae only. Round End: If you didn't attack this round, draw 1.",
               [ab("round_end", [draw(1)], conditions=[CALM])], rarity="epic"),
         [power("star_hanae_1", "First Cup I", "Game Start: Create a Tea Server in hand.", game_start_create("base:tea_server")),
          power("star_hanae_2", "Warm Welcome", "When you summon an ally with Serenity, grant it +0|+1.",
                [ab("ally_summoned", [perm("event_unit", 0, 1)], conditions=[has_kw(SERENITY)])]),
          power("star_hanae_3", "First Cup III", "Game Start: Create a Tea Server and a Whisked Matcha in hand.",
                game_start_create("base:tea_server", "base:whisked_matcha")),
          power("star_hanae_4", "Long Patience", "Game Start: Your allies have already been Serene 2 times.",
                [ab("game_start", [counter("serene", 2)])]),
          power("star_hanae_5", "Quiet Strength", "Round End: If you didn't attack this round, heal your Nexus 2.",
                [ab("round_end", [heal("own_nexus", 2)], conditions=[CALM])]),
          power("star_hanae_6", "Tea for Everyone", "Round End: If you didn't attack this round, grant your allies +1|+0.",
                [ab("round_end", [perm("all_allies", 1, 0)], conditions=[CALM])])],
         "base:stone_lantern_guard", ("base:item_padded_vest", "Padded Vest (+0|+3) on Hanae"), "base:the_long_ceremony",
         ["base:tea_server", "base:whisked_matcha"],
         ("base:whisked_matcha", "base:item_thrift_rune", "Your Whisked Matchas start with Thrift Rune (cost 1 less)"))

# =====================================================================================================================
# Kenzo, the Bonsai Keeper (Prune)
# =====================================================================================================================
def prune(target):
    """Prune: deal 1 to an ally, then grant it +1|+2 (a 1-Health ally does not survive the cut)."""
    return [dmg(target, 1), perm(target, 1, 2), counter("pruned", 1)]


PRUNE = keyword("prune", "Prune", "When summoned: Prune your weakest other ally (deal 1 to it, then grant it +1|+2).",
                [ab("on_summon", prune("weakest_other_ally"), conditions=[{"type": "compare", "left": {"count": "allies"},
                                                                          "op": ">=", "right": 2}])])
CARDS.extend([
    art(unit("seedling", "Seedling", 1, 1, 3, "When I survive damage, grant me +1|+0.",
             abilities=[ab("on_survive_damage", [perm("self", 1, 0)])]), "spiral", 95),
    art(unit("garden_apprentice", "Garden Apprentice", 2, 2, 3, "", kw=[PRUNE]), "spiral", 90),
    art(spell("careful_cut", "Careful Cut", 1, "burst", "Prune an ally (deal 1 to it, then grant it +1|+2).", prune("chosen"),
              "ally_unit"), "blade", 95),
    art(unit("old_pine", "Old Pine", 4, 3, 7, "When I survive damage, grant your allies +0|+1 (once a round).", kw=["tough"],
             abilities=[ab("on_survive_damage", [perm("all_allies", 0, 1)], restriction={"per_round": 1})]), "spiral", 90),
    art(unit("master_gardener", "Master Gardener", 4, 4, 4, "", kw=[PRUNE, "regeneration"]), "spiral", 95),
    art(landmark("moss_garden", "Moss Garden", 2, "Round Start: Prune your strongest ally.",
                 [ab("round_start", prune("strongest_ally"))]), "spiral", 95),
    art(spell("thousand_year_tree", "Thousand-Year Tree", 5, "slow", "Prune every ally. Draw 1.",
              prune("all_allies") + [draw(1)], champion_spell_of="base:kenzo"), "spiral", 90),
])
b1.EXTRA_ITEMS["kenzo"] = extra_items(("base:seedling", "Seedlings"), ("base:careful_cut", "Careful Cuts"),
                                      ("base:garden_apprentice", "Garden Apprentices"), ("base:old_pine", "Old Pines"))
champion("kenzo", "Kenzo Matsuda", "The Bonsai Keeper", ISLES, "Matsuda Garden",
         "Kenzo has tended the same pine for sixty years. A snip here, a wire there: every cut hurts the tree a little, and "
         "every cut makes it stronger. He tends his students exactly the same way.",
         art(unit("kenzo", "Kenzo Matsuda", 3, 3, 4, "Round Start: Prune your weakest other ally. Level up: you've Pruned 5 times.",
                  abilities=[ab("round_start", prune("weakest_other_ally"),
                                conditions=[{"type": "compare", "left": {"count": "allies"}, "op": ">=", "right": 2}])],
                  kw=[PRUNE], champion=True, level_up={"counter": "pruned", "at_least": 5, "into": "base:kenzo_2"}), "spiral", 90),
         art(unit("kenzo_2", "Kenzo, the Patient Blade", 3, 5, 5, "Round Start: Prune your weakest and strongest other allies. "
                  "Level up: you've Pruned 14 times.", kw=[PRUNE],
                  abilities=[ab("round_start", prune("weakest_other_ally") + prune("strongest_other_ally"),
                                conditions=[{"type": "compare", "left": {"count": "allies"}, "op": ">=", "right": 2}])],
                  champion=True, token=True, level_up={"counter": "pruned", "at_least": 14, "into": "base:kenzo_3"}), "spiral", 90),
         art(unit("kenzo_3", "Kenzo, Who Shapes the Forest", 3, 7, 7, "Round Start: Prune every other ally.", kw=[PRUNE, "regeneration"],
                  abilities=[ab("round_start", prune("other_allies"))],
                  champion=True, token=True), "spiral", 90),
         deck({"base:kenzo": 2, "base:seedling": 3, "base:garden_apprentice": 3, "base:careful_cut": 3, "base:old_pine": 2,
               "base:master_gardener": 2, "base:moss_garden": 1, "base:thousand_year_tree": 1}),
         power("relic_bonsai_shears", "Bonsai Shears", "Kenzo only. When an ally survives damage, grant it +1|+0 (once a round).",
               [ab("ally_survives_damage", [perm("event_unit", 1, 0)], restriction={"per_round": 1})], rarity="epic"),
         [power("star_kenzo_1", "First Cut I", "Game Start: Create a Seedling in hand.", game_start_create("base:seedling")),
          power("star_kenzo_2", "Strong Roots", "When you summon an ally, grant it +0|+1.", [ab("ally_summoned", [perm("event_unit", 0, 1)])]),
          power("star_kenzo_3", "First Cut III", "Game Start: Create a Seedling and a Careful Cut in hand.",
                game_start_create("base:seedling", "base:careful_cut")),
          power("star_kenzo_4", "Sixty Years", "Game Start: You've already Pruned 2 times.", [ab("game_start", [counter("pruned", 2)])]),
          power("star_kenzo_5", "Healing Sap", "When an ally survives damage, heal your Nexus 1 (once a round).",
                [ab("ally_survives_damage", [heal("own_nexus", 1)], restriction={"per_round": 1})]),
          power("star_kenzo_6", "The Garden Grows", "Round Start: Prune your weakest ally.", [ab("round_start", prune("weakest_ally"))])],
         "base:master_gardener", ("base:item_padded_vest", "Padded Vest (+0|+3) on Kenzo"), "base:thousand_year_tree",
         ["base:seedling", "base:careful_cut"],
         ("base:careful_cut", "base:item_thrift_rune", "Your Careful Cuts start with Thrift Rune (cost 1 less)"))

NEW_IDS = BATCH1_IDS | {x["id"] for x in CARDS + POWERS + RELICS + DECKS + CHAMPS + CONSTS + KEYWORDS}
b1.NEW_IDS = NEW_IDS
b1.FRAGMENT = FRAGMENT

if __name__ == "__main__":
    for kind, entries in [("cards", CARDS), ("powers", POWERS), ("relics", RELICS), ("decks", DECKS),
                          ("champions", CHAMPS), ("constellations", CONSTS), ("keywords", KEYWORDS)]:
        b1.write_fragment(kind, entries)
