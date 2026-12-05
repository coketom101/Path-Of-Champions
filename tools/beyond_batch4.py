"""Worlds Beyond, batch 4: a fifth themed set, The Gaslit Veil (gothic horror in a fog-bound city of lamplight).
All original characters; public-domain museum art only (tools/art/beyond_art.py). Builds on tools/beyond_batch1.py and
writes content/packs/beyond/<kind>/beyond_batch4.json. Engine: revive takes ephemeral/keep (ghosts).

  Morwen Ashgrave (Embrace: fallen enemy followers rise on your side as Ephemeral thralls).
  Madame Ottilie Grisewood (Seance: the last ally that died comes back each round as an Ephemeral ghost).
  Dr. Ignatius Pike (Spare Parts from dying allies are stitched into Patchwork Horrors that grow with the graveyard)."""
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
FRAGMENT = "beyond_batch4.json"
temp, summon, create, keyword, champion, deck = b1.temp, b1.summon, b1.create, b1.keyword, b1.champion, b1.deck
has_kw, game_start_create, extra_items, at_least = b1.has_kw, b1.game_start_create, b1.extra_items, b1.at_least
VEIL = "The Gaslit Veil"

b1.PROFILE.update({
    "morwen": ("midrange", ["removal", "swarm"], "intermediate"),
    "ottilie": ("control", ["death", "swarm"], "intermediate"),
    "pike": ("combo", ["death", "growth"], "expert"),
})

# =====================================================================================================================
# Morwen Ashgrave, the Velvet Countess (Embrace)
# =====================================================================================================================
NOT_CHAMP = {"type": "not", "condition": {"type": "event_card_is_champion"}}
EMBRACE = keyword("embrace", "Embrace", "When an enemy follower dies, raise it on your side as an Ephemeral thrall "
                  "(once a round for each unit with Embrace).",
                  [ab("enemy_dies", [{"op": "summon_copy", "ephemeral": True}, counter("thralls", 1)],
                      conditions=[NOT_CHAMP], restriction={"per_round": 1})])
IS_THRALL = has_kw("ephemeral")
CARDS.extend([
    art(unit("bat_swarm", "Bat Swarm", 1, 1, 1, "", kw=["elusive", "lifesteal"]), "moon", 350),
    art(unit("nightborn_courtier", "Nightborn Courtier", 2, 2, 2, "When summoned: Deal 1 to the weakest enemy.", kw=["lifesteal"],
             abilities=[ab("on_summon", [dmg("weakest_enemy", 1)])]), "moon", 345),
    art(spell("velvet_kiss", "Velvet Kiss", 2, "fast", "Drain 2 from a unit.", [{"op": "drain", "target": "chosen", "amount": 2}],
              "any_unit"), "spiral", 350),
    art(unit("crimson_seneschal", "Crimson Seneschal", 4, 3, 3, "", kw=[EMBRACE, "lifesteal"]), "moon", 340),
    art(landmark("crimson_chalice", "Crimson Chalice", 2, "When you summon an Ephemeral ally, heal your Nexus 1 and grant it +1|+0.",
                 [ab("ally_summoned", [heal("own_nexus", 1), perm("event_unit", 1, 0)], conditions=[IS_THRALL])]), "spiral", 355),
    art(spell("the_long_night", "The Long Night", 5, "slow", "Deal 1 to every enemy. Grant your allies Embrace this round.",
              [dmg("all_enemies", 1), grant("all_allies", EMBRACE, "round")], champion_spell_of="base:morwen"), "moon", 345),
])
b1.EXTRA_ITEMS["morwen"] = extra_items(("base:nightborn_courtier", "Nightborn Courtiers"), ("base:velvet_kiss", "Velvet Kisses"),
                                       ("base:bat_swarm", "Bat Swarms"), ("base:crimson_seneschal", "Crimson Seneschals"))
champion("morwen", "Morwen Ashgrave", "Velvet Countess", VEIL, "Ashgrave Manor",
         "The Countess hosts a ball every night of the year, and the guest list never gets shorter. Those who fall in her "
         "ballroom simply change sides of the dance floor. She considers this good manners.",
         art(unit("morwen", "Morwen Ashgrave", 4, 3, 4, "Level up: you've raised 4 thralls.", kw=[EMBRACE],
                  champion=True, level_up={"counter": "thralls", "at_least": 4, "into": "base:morwen_2"}), "moon", 350),
         art(unit("morwen_2", "Morwen, Hostess of the Endless Ball", 4, 4, 5, "When you summon an Ephemeral ally, grant it +1|+1. "
                  "Level up: you've raised 7 thralls.", kw=[EMBRACE, "lifesteal"],
                  abilities=[ab("ally_summoned", [perm("event_unit", 1, 1)], conditions=[IS_THRALL])],
                  champion=True, token=True, level_up={"counter": "thralls", "at_least": 7, "into": "base:morwen_3"}), "moon", 350),
         art(unit("morwen_3", "Morwen, the Eternal Countess", 4, 7, 8, "When you summon an Ephemeral ally, it loses Ephemeral and "
                  "gets +1|+1: thralls stay forever.", kw=[EMBRACE, "lifesteal"],
                  abilities=[ab("ally_summoned", [perm("event_unit", 1, 1),
                                                  {"op": "remove_keyword", "target": "event_unit", "keyword": "ephemeral"}],
                                conditions=[IS_THRALL])],
                  champion=True, token=True), "moon", 350),
         deck({"base:morwen": 2, "base:bat_swarm": 3, "base:nightborn_courtier": 3, "base:velvet_kiss": 3, "base:crimson_seneschal": 2,
               "base:crimson_chalice": 1, "base:the_long_night": 1}),
         power("relic_garnet_cameo", "Garnet Cameo", "Morwen only. When you summon an Ephemeral ally, grant it Lifesteal.",
               [ab("ally_summoned", [grant("event_unit", "lifesteal")], conditions=[IS_THRALL])], rarity="epic"),
         [power("star_morwen_1", "First Invitation I", "Game Start: Create a Nightborn Courtier in hand.",
                game_start_create("base:nightborn_courtier")),
          power("star_morwen_2", "Sanguine Toast", "When you summon an Ephemeral ally, heal your Nexus 1.",
                [ab("ally_summoned", [heal("own_nexus", 1)], conditions=[IS_THRALL])]),
          power("star_morwen_3", "First Invitation III", "Game Start: Create a Nightborn Courtier and a Velvet Kiss in hand.",
                game_start_create("base:nightborn_courtier", "base:velvet_kiss")),
          power("star_morwen_4", "Midnight Feast", "Round Start: Deal 1 to the weakest enemy.", [ab("round_start", [dmg("weakest_enemy", 1)])]),
          power("star_morwen_5", "Blood Oath", "When you summon an Ephemeral ally, grant it +1|+0.",
                [ab("ally_summoned", [perm("event_unit", 1, 0)], conditions=[IS_THRALL])]),
          power("star_morwen_6", "The Ball Never Ends", "When an enemy follower dies, raise it as an Ephemeral thrall (once a round).",
                [ab("enemy_dies", [{"op": "summon_copy", "ephemeral": True}, counter("thralls", 1)], conditions=[NOT_CHAMP],
                    restriction={"per_round": 1})])],
         "base:crimson_seneschal", ("base:item_padded_vest", "Padded Vest (+0|+3) on Morwen"), "base:the_long_night",
         ["base:nightborn_courtier", "base:velvet_kiss"],
         ("base:velvet_kiss", "base:item_thrift_rune", "Your Velvet Kisses start with Thrift Rune (cost 1 less)"))

# =====================================================================================================================
# Madame Ottilie Grisewood, the Medium (Seance: ghosts of the dead)
# =====================================================================================================================
HAS_DEAD = {"type": "compare", "left": {"count": "dead_allies"}, "op": ">=", "right": 1}


def seance(n=1):
    return [{"op": "revive", "count": n, "ephemeral": True, "keep": True}, counter("ghosts", n)]


SEANCE_TEXT = "hold a Seance: the last ally that died returns as an Ephemeral ghost (it stays dead, so it can come back again)"
CARDS.extend([
    art(unit("veiled_mourner", "Veiled Mourner", 1, 1, 2, "When I die, draw 1.", abilities=[ab("on_death", [draw(1)])]), "moon", 220),
    art(unit("candle_widow", "Candle Widow", 3, 3, 2, "When I die, deal 1 to the enemy Nexus and to the weakest enemy.", kw=["fearsome"],
             abilities=[ab("on_death", [dmg("enemy_nexus", 1), dmg("weakest_enemy", 1)])]), "moon", 215),
    art(spell("planchette", "Planchette", 1, "burst", "Draw 1. If an ally has died this game, hold a Seance.",
              [draw(1), {"op": "sequence", "effects": seance(), "conditions": [HAS_DEAD]}]), "spiral", 225),
    art(spell("ectoplasm", "Ectoplasm", 3, "fast", "Hold two Seances.", seance(2)), "spiral", 220),
    art(landmark("spirit_cabinet", "Spirit Cabinet", 3, "Round Start: Hold a Seance.",
                 [ab("round_start", seance(), conditions=[HAS_DEAD])]), "gear", 220),
    art(spell("grand_seance", "The Grand Seance", 4, "slow", "Hold three Seances. Draw 1.", seance(3) + [draw(1)],
              champion_spell_of="base:ottilie"), "spiral", 215),
])
b1.EXTRA_ITEMS["ottilie"] = extra_items(("base:veiled_mourner", "Veiled Mourners"), ("base:planchette", "Planchettes"),
                                        ("base:candle_widow", "Candle Widows"), ("base:candle_widow", "Candle Widows"))
champion("ottilie", "Madame Ottilie Grisewood", "Medium", VEIL, "Number Nine, Lantern Row",
         "Madame Grisewood charges a shilling to speak with the departed and gives refunds to nobody, because nobody has ever "
         "asked. The dead are always happy to come back for a little while. It is staying away that they find difficult.",
         art(unit("ottilie", "Madame Ottilie Grisewood", 3, 2, 4, "Round Start: " + SEANCE_TEXT + ". Level up: 4 ghosts have come back.",
                  abilities=[ab("round_start", seance(), conditions=[HAS_DEAD])],
                  champion=True, level_up={"counter": "ghosts", "at_least": 4, "into": "base:ottilie_2"}), "spiral", 220),
         art(unit("ottilie_2", "Ottilie, Voice of the Departed", 3, 3, 6, "Round Start: Hold two Seances. Level up: 10 ghosts have "
                  "come back.",
                  abilities=[ab("round_start", seance(2), conditions=[HAS_DEAD])],
                  champion=True, token=True, level_up={"counter": "ghosts", "at_least": 10, "into": "base:ottilie_3"}), "spiral", 220),
         art(unit("ottilie_3", "Ottilie, the Open Door", 3, 5, 7, "Round Start: Hold three Seances. When an ally dies, draw 1 (once a "
                  "round).",
                  abilities=[ab("round_start", seance(3), conditions=[HAS_DEAD]),
                             ab("ally_dies", [draw(1)], restriction={"per_round": 1})],
                  champion=True, token=True), "spiral", 220),
         deck({"base:ottilie": 2, "base:veiled_mourner": 3, "base:candle_widow": 3, "base:planchette": 3, "base:ectoplasm": 2,
               "base:spirit_cabinet": 1, "base:grand_seance": 1}),
         power("relic_mourning_locket", "Mourning Locket", "Ottilie only. When an ally dies, grant your weakest ally +1|+0 (once a round).",
               [ab("ally_dies", [perm("weakest_ally", 1, 0)], restriction={"per_round": 1})], rarity="epic"),
         [power("star_ottilie_1", "First Sitting I", "Game Start: Create a Veiled Mourner in hand.", game_start_create("base:veiled_mourner")),
          power("star_ottilie_2", "Kind Spirits", "When an ally dies, heal your Nexus 1.", [ab("ally_dies", [heal("own_nexus", 1)])]),
          power("star_ottilie_3", "First Sitting III", "Game Start: Create a Veiled Mourner and a Planchette in hand.",
                game_start_create("base:veiled_mourner", "base:planchette")),
          power("star_ottilie_4", "Thin Veil", "Round Start: Hold a Seance.", [ab("round_start", seance(), conditions=[HAS_DEAD])]),
          power("star_ottilie_5", "Restless Dead", "When an ally dies, deal 1 to the weakest enemy.",
                [ab("ally_dies", [dmg("weakest_enemy", 1)])]),
          power("star_ottilie_6", "The Open Door", "When you summon an Ephemeral ally, grant it +1|+1.",
                [ab("ally_summoned", [perm("event_unit", 1, 1)], conditions=[has_kw("ephemeral")])])],
         "base:candle_widow", ("base:item_padded_vest", "Padded Vest (+0|+3) on Ottilie"), "base:grand_seance",
         ["base:veiled_mourner", "base:planchette"],
         ("base:planchette", "base:item_thrift_rune", "Your Planchettes start with Thrift Rune (cost 1 less)"))

# =====================================================================================================================
# Dr. Ignatius Pike, the Galvanist (Spare Parts, Patchwork Horrors)
# =====================================================================================================================
HORROR = "base:patchwork_horror"
PART = counter("spare_parts", 1)


def stitch(need, then):
    """When any unit dies: +1 Spare Part; at `need` parts, spend them and do `then` (counts horrors)."""
    out = []
    for trigger in ("ally_dies", "enemy_dies"):
        out += [ab(trigger, [PART]),
                ab(trigger, [counter("spare_parts", -need), counter("horrors", 1)] + then, conditions=[at_least("spare_parts", need)])]
    return out


CARDS.extend([
    art(unit("patchwork_horror", "Patchwork Horror", 3, 3, 3, "When summoned: I get +1|+1 for each ally that has died this game "
             "(up to +6|+6).", kw=["tough"],
             abilities=[ab("on_summon", [perm("self", {"min": [{"count": "dead_allies"}, 6]}, {"min": [{"count": "dead_allies"}, 6]})])],
             token=True), "maw", 120),
    art(unit("lab_assistant", "Lab Assistant", 1, 1, 1, "When I die, add 2 Spare Parts.", abilities=[ab("on_death", [counter("spare_parts", 2)])]),
        "gear", 120),
    art(unit("grave_robber", "Grave Robber", 2, 2, 3, "When an ally dies, grant me +1|+0 (once a round).",
             abilities=[ab("ally_dies", [perm("self", 1, 0)], restriction={"per_round": 1})]), "moon", 115),
    art(spell("lightning_rod", "Lightning Rod", 2, "burst", "Grant an ally +1|+1, and +1|+1 more for every 2 allies that have died this game.",
              [perm("chosen", {"add": [1, {"div": [{"count": "dead_allies"}, 2]}]}, {"add": [1, {"div": [{"count": "dead_allies"}, 2]}]})],
              "ally_unit"), "gear", 125),
    art(landmark("galvanic_battery", "Galvanic Battery", 2, "When an ally dies, add 1 more Spare Part.",
                 [ab("ally_dies", [PART])]), "gear", 125),
    art(spell("it_lives", "It Lives!", 3, "slow", "Summon a Patchwork Horror.", [summon(HORROR)], champion_spell_of="base:pike"), "maw", 120),
])
b1.EXTRA_ITEMS["pike"] = extra_items(("base:lab_assistant", "Lab Assistants"), ("base:lightning_rod", "Lightning Rods"),
                                     ("base:grave_robber", "Grave Robbers"), ("base:grave_robber", "Grave Robbers"))
champion("pike", "Dr. Ignatius Pike", "Galvanist", VEIL, "The Pike Institute",
         "The Institute's board of governors asked Dr. Pike to stop requisitioning cadavers. He stopped. He now grows his own "
         "supply, very efficiently, on the battlefield, and every one of his creations is a little bigger than the last.",
         art(unit("pike", "Dr. Ignatius Pike", 2, 3, 3, "When a unit dies, add a Spare Part. At 2 Spare Parts, spend them to create a "
                  "Patchwork Horror in hand. Level up: you've stitched 2 Horrors.",
                  abilities=stitch(2, [create(HORROR)]),
                  champion=True, level_up={"counter": "horrors", "at_least": 2, "into": "base:pike_2"}), "gear", 120),
         art(unit("pike_2", "Pike, Master of the Slab", 2, 4, 5, "When a unit dies, add a Spare Part. At 3 Spare Parts, spend them "
                  "to summon a Patchwork Horror. Level up: you've stitched 5 Horrors.",
                  abilities=stitch(3, [summon(HORROR)]),
                  champion=True, token=True, level_up={"counter": "horrors", "at_least": 5, "into": "base:pike_3"}), "gear", 120),
         art(unit("pike_3", "Pike, Who Defied the Grave", 2, 6, 7, "When a unit dies, add a Spare Part. At 3 Spare Parts, spend them "
                  "to summon a Patchwork Horror and grant your allies +1|+0.",
                  abilities=stitch(3, [summon(HORROR), perm("all_allies", 1, 0)]),
                  champion=True, token=True), "maw", 120),
         deck({"base:pike": 2, "base:lab_assistant": 3, "base:grave_robber": 3, "base:lightning_rod": 3, "base:galvanic_battery": 1,
               "base:it_lives": 2, "base:veiled_mourner": 2}, recruit=3),
         power("relic_cracked_galvanometer", "Cracked Galvanometer", "Pike only. Game Start: Add 2 Spare Parts.",
               [ab("game_start", [counter("spare_parts", 2)])], rarity="epic"),
         [power("star_pike_1", "Fresh Supplies I", "Game Start: Create a Lab Assistant in hand.", game_start_create("base:lab_assistant")),
          power("star_pike_2", "Bedside Manner", "When an ally dies, heal your Nexus 1.", [ab("ally_dies", [heal("own_nexus", 1)])]),
          power("star_pike_3", "Fresh Supplies III", "Game Start: Create a Lab Assistant and a Lightning Rod in hand.",
                game_start_create("base:lab_assistant", "base:lightning_rod")),
          power("star_pike_4", "Spare Organs", "Game Start: Add 2 Spare Parts.", [ab("game_start", [counter("spare_parts", 2)])]),
          power("star_pike_5", "Overcharge", "When you summon a Patchwork Horror, grant it Overwhelm.",
                [ab("ally_summoned", [grant("event_unit", "overwhelm")], conditions=[{"type": "event_card_is", "card": HORROR}])]),
          power("star_pike_6", "It Walks Among Us", "Round Start: If 4 or more allies have died this game, summon a Patchwork Horror "
                "(once a game).", [ab("round_start", [summon(HORROR)],
                                      conditions=[{"type": "compare", "left": {"count": "dead_allies"}, "op": ">=", "right": 4}],
                                      restriction={"per_game": 1})])],
         "base:it_lives", ("base:item_padded_vest", "Padded Vest (+0|+3) on Pike"), "base:galvanic_battery",
         ["base:lab_assistant", "base:lightning_rod"],
         ("base:lightning_rod", "base:item_thrift_rune", "Your Lightning Rods start with Thrift Rune (cost 1 less)"))

NEW_IDS = BATCH1_IDS | {x["id"] for x in CARDS + POWERS + RELICS + DECKS + CHAMPS + CONSTS + KEYWORDS}
b1.NEW_IDS = NEW_IDS
b1.FRAGMENT = FRAGMENT

if __name__ == "__main__":
    for kind, entries in [("cards", CARDS), ("powers", POWERS), ("relics", RELICS), ("decks", DECKS),
                          ("champions", CHAMPS), ("constellations", CONSTS), ("keywords", KEYWORDS)]:
        b1.write_fragment(kind, entries)
