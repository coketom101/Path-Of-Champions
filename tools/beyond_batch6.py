"""Worlds Beyond, batch 6: three more champions for The Starfall (set 1 grows toward ten champions, Thomas 2026-12-05).
All original characters; public-domain museum art only (tools/art/beyond_art.py). Builds on tools/beyond_batch1.py and
writes content/packs/beyond/<kind>/beyond_batch6.json. No engine changes.

  Vel-Orrun, the Gravity Well (Crush: enemies lose Power for good; at 0 Power they collapse and die).
  Oxx, the Star-Eater (Hunger: unspent mana at Round End feeds him; holding mana is the plan).
  Kessa-9, Clonemother (Clone: the first unit you play each round is copied as an Ephemeral clone)."""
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
FRAGMENT = "beyond_batch6.json"
temp, summon, create, keyword, champion, deck = b1.temp, b1.summon, b1.create, b1.keyword, b1.champion, b1.deck
has_kw, game_start_create, extra_items, at_least = b1.has_kw, b1.game_start_create, b1.extra_items, b1.at_least
STARFALL = b1.STARFALL

b1.PROFILE.update({
    "velorrun": ("control", ["removal"], "intermediate"),
    "oxx": ("ramp", ["growth"], "expert"),
    "kessa": ("midrange", ["swarm", "growth"], "beginner"),
})

# =====================================================================================================================
# Vel-Orrun, the Gravity Well (Crush, Collapse)
# =====================================================================================================================


def zero_power(target):
    return {"type": "compare", "left": {"stat": "power", "of": target}, "op": "<=", "right": 0}


def crush(target, n=1):
    """Crush: the target loses Power for good (counter crushed); if that leaves it at 0 Power it collapses (dies)."""
    return [perm(target, -n, 0), counter("crushed", 1),
            {"op": "sequence", "conditions": [zero_power(target)],
             "effects": [{"op": "kill", "target": target}, counter("collapsed", 1)]}]


COLLAPSE_WEAKEST = {"op": "sequence", "conditions": [zero_power("weakest_enemy")],
                    "effects": [{"op": "kill", "target": "weakest_enemy"}, counter("collapsed", 1)]}
CRUSH_TEXT = "Crush the strongest enemy (it loses 1 Power for good; at 0 Power it collapses and dies)"
CARDS.extend([
    art(unit("graviton_sentry", "Graviton Sentry", 2, 2, 3, "When summoned: Crush the strongest enemy.",
             abilities=[ab("on_summon", crush("strongest_enemy"))]), "spiral", 260),
    art(unit("orbiting_debris", "Orbiting Debris", 1, 1, 3, "", kw=["tough"]), "moon", 255),
    art(spell("event_horizon", "Event Horizon", 2, "fast", "Crush an enemy twice (it loses 2 Power for good).",
              crush("chosen", 2), "enemy_unit"), "spiral", 265),
    art(unit("tidal_lurker", "Tidal Lurker", 4, 4, 5, "When I block, Crush the unit I block.", kw=["challenger"],
             abilities=[ab("on_block", crush("event_unit"))]), "moon", 250),
    art(landmark("accretion_ring", "Accretion Ring", 3, "Round Start: If the weakest enemy has 0 Power, it collapses and dies.",
                 [ab("round_start", [COLLAPSE_WEAKEST])]), "spiral", 260),
    art(spell("singularity", "Singularity", 6, "slow", "Every enemy loses 1 Power for good. Then up to three enemies with 0 Power "
              "collapse and die.", [perm("all_enemies", -1, 0), counter("crushed", 1),
                                     {"op": "repeat", "times": 3, "effects": [COLLAPSE_WEAKEST]}],
              champion_spell_of="base:velorrun"), "spiral", 265),
])
b1.EXTRA_ITEMS["velorrun"] = extra_items(("base:graviton_sentry", "Graviton Sentries"), ("base:event_horizon", "Event Horizons"),
                                         ("base:tidal_lurker", "Tidal Lurkers"), ("base:orbiting_debris", "Orbiting Debris"))
champion("velorrun", "Vel-Orrun", "The Gravity Well", STARFALL, "The Dark Between the Moons",
         "Vel-Orrun is not exactly a creature. It is a place where space has been folded too many times, and it has learned to "
         "walk. Anything that stands near it for long grows heavy, then weak, then very, very small.",
         art(unit("velorrun", "Vel-Orrun", 4, 4, 5, "Round Start: " + CRUSH_TEXT + ". Level up: you've Crushed 5 times.",
                  abilities=[ab("round_start", crush("strongest_enemy"))],
                  champion=True, level_up={"counter": "crushed", "at_least": 5, "into": "base:velorrun_2"}), "spiral", 260),
         art(unit("velorrun_2", "Vel-Orrun, Hungry Horizon", 4, 5, 6, "Round Start: Crush the strongest and the weakest enemy. "
                  "Level up: 3 enemies have collapsed.",
                  abilities=[ab("round_start", crush("strongest_enemy") + crush("weakest_enemy"))],
                  champion=True, token=True, level_up={"counter": "collapsed", "at_least": 3, "into": "base:velorrun_3"}), "spiral", 260),
         art(unit("velorrun_3", "Vel-Orrun, the Folded Sky", 4, 7, 7, "Round Start: Every enemy loses 1 Power for good, then the "
                  "weakest enemy collapses if it has 0 Power. When an enemy collapses, draw 1 (once a round).",
                  abilities=[ab("round_start", [perm("all_enemies", -1, 0), counter("crushed", 1), COLLAPSE_WEAKEST]),
                             ab("enemy_dies", [draw(1)], conditions=[at_least("collapsed", 1)], restriction={"per_round": 1})],
                  champion=True, token=True), "spiral", 260),
         deck({"base:velorrun": 2, "base:graviton_sentry": 3, "base:orbiting_debris": 3, "base:event_horizon": 3,
               "base:tidal_lurker": 2, "base:accretion_ring": 1, "base:singularity": 1}),
         power("relic_lodestone_heart", "Lodestone Heart", "Vel-Orrun only. Round Start: Crush the weakest enemy.",
               [ab("round_start", crush("weakest_enemy"))],
               rarity="epic"),
         [power("star_velorrun_1", "Heavy Orbit I", "Game Start: Create a Graviton Sentry in hand.", game_start_create("base:graviton_sentry")),
          power("star_velorrun_2", "Tidal Pull", "When an enemy collapses, heal your Nexus 2.",
                [ab("enemy_dies", [heal("own_nexus", 2)], conditions=[zero_power("event_unit")])]),
          power("star_velorrun_3", "Heavy Orbit III", "Game Start: Create a Graviton Sentry and an Event Horizon in hand.",
                game_start_create("base:graviton_sentry", "base:event_horizon")),
          power("star_velorrun_4", "Dense Core", "When you summon Vel-Orrun, Crush the strongest enemy.",
                [ab("ally_summoned", crush("strongest_enemy"), conditions=[{"type": "event_card_is_champion"}])]),
          power("star_velorrun_5", "Crushing Weight", "When you summon an ally, Crush the strongest enemy (once a round).",
                [ab("ally_summoned", crush("strongest_enemy"), restriction={"per_round": 1})]),
          power("star_velorrun_6", "Nothing Escapes", "Round Start: The weakest enemy collapses if it has 0 Power.",
                [ab("round_start", [COLLAPSE_WEAKEST])])],
         "base:tidal_lurker", ("base:item_padded_vest", "Padded Vest (+0|+3) on Vel-Orrun"), "base:singularity",
         ["base:graviton_sentry", "base:event_horizon"],
         ("base:event_horizon", "base:item_thrift_rune", "Your Event Horizons start with Thrift Rune (cost 1 less)"))

# =====================================================================================================================
# Oxx, the Star-Eater (Hunger: unspent mana)
# =====================================================================================================================
HAS_MANA = {"type": "compare", "left": {"count": "mana"}, "op": ">=", "right": 1}
HUNGER = {"min": [{"count": "mana"}, 3]}
CARDS.extend([
    art(unit("void_larva", "Void Larva", 1, 1, 2, "Round End: If you have unspent mana, grant me +1|+1.",
             abilities=[ab("round_end", [perm("self", 1, 1)], conditions=[HAS_MANA])]), "maw", 285),
    art(unit("cosmic_grazer", "Cosmic Grazer", 3, 3, 4, "Round End: Grant me +1|+0 for each unspent mana (up to 2).",
             abilities=[ab("round_end", [perm("self", {"min": [{"count": "mana"}, 2]}, 0)], conditions=[HAS_MANA])]), "maw", 280),
    art(spell("hold_the_feast", "Hold the Feast", 1, "burst", "Draw 1. Refill 1 mana.",
              [draw(1), {"op": "refill_mana", "amount": 1}]), "moon", 285),
    art(unit("starving_maw", "Starving Maw", 5, 5, 5, "When summoned: Grant me +1|+1 for each unspent mana you have (up to 3).",
             abilities=[ab("on_summon", [perm("self", HUNGER, HUNGER)])]), "maw", 275),
    art(landmark("dying_star", "Dying Star", 1, "Round End: If you have unspent mana, heal your Nexus 1 for each (up to 3) and "
                 "grant your weakest ally +1|+1.",
                 [ab("round_end", [heal("own_nexus", HUNGER), perm("weakest_ally", 1, 1)], conditions=[HAS_MANA])]), "spiral", 280),
    art(spell("devour_a_star", "Devour a Star", 4, "slow", "Gain a mana gem. Grant every ally +1|+1.",
              [{"op": "gain_gem", "amount": 1}, perm("all_allies", 1, 1)], champion_spell_of="base:oxx"), "maw", 280),
])
b1.EXTRA_ITEMS["oxx"] = extra_items(("base:void_larva", "Void Larvae"), ("base:hold_the_feast", "Hold the Feasts"),
                                    ("base:cosmic_grazer", "Cosmic Grazers"), ("base:void_larva", "Void Larvae"))
champion("oxx", "Oxx", "The Star-Eater", STARFALL, "The Last Light of Ennu",
         "Oxx ate a sun when it was young and has been hungry ever since. It drifts behind armies like a patient shadow, "
         "and whatever strength they do not use, it swallows.",
         art(unit("oxx", "Oxx", 3, 2, 4, "Round End: I feed on unspent mana: +1|+1 for each (up to 3). Level up: I've eaten 6 mana.",
                  abilities=[ab("round_end", [perm("self", HUNGER, HUNGER), counter("hunger", HUNGER)], conditions=[HAS_MANA])],
                  champion=True, level_up={"counter": "hunger", "at_least": 6, "into": "base:oxx_2"}), "maw", 280),
         art(unit("oxx_2", "Oxx, Swallower of Suns", 3, 4, 6, "Round End: I feed on unspent mana: +1|+1 for each (up to 3) and gain "
                  "a mana gem if I ate 2 or more. Level up: I've eaten 15 mana.",
                  abilities=[ab("round_end", [perm("self", HUNGER, HUNGER), counter("hunger", HUNGER)], conditions=[HAS_MANA]),
                             ab("round_end", [{"op": "gain_gem", "amount": 1}],
                                conditions=[{"type": "compare", "left": {"count": "mana"}, "op": ">=", "right": 2}])],
                  champion=True, token=True, level_up={"counter": "hunger", "at_least": 15, "into": "base:oxx_3"}), "maw", 280),
         art(unit("oxx_3", "Oxx, the Endless Appetite", 3, 7, 8, "Round End: I feed on unspent mana: +1|+1 for each (up to 3), and "
                  "every ally gets +1|+0 if I ate anything.",
                  abilities=[ab("round_end", [perm("self", HUNGER, HUNGER), counter("hunger", HUNGER), perm("all_allies", 1, 0)],
                                conditions=[HAS_MANA])],
                  champion=True, token=True), "maw", 280),
         deck({"base:oxx": 2, "base:void_larva": 3, "base:cosmic_grazer": 3, "base:hold_the_feast": 3, "base:starving_maw": 2,
               "base:dying_star": 1, "base:devour_a_star": 1}),
         power("relic_ember_of_ennu", "Ember of Ennu", "Oxx only. Round End: If you have unspent mana, grant your strongest ally +1|+0.",
               [ab("round_end", [perm("strongest_ally", 1, 0)], conditions=[HAS_MANA])], rarity="epic"),
         [power("star_oxx_1", "Appetite I", "Game Start: Create a Void Larva in hand.", game_start_create("base:void_larva")),
          power("star_oxx_2", "Slow Digestion", "Round End: If you have unspent mana, heal your Nexus 1.",
                [ab("round_end", [heal("own_nexus", 1)], conditions=[HAS_MANA])]),
          power("star_oxx_3", "Appetite III", "Game Start: Create a Void Larva and a Hold the Feast in hand.",
                game_start_create("base:void_larva", "base:hold_the_feast")),
          power("star_oxx_4", "Gravid Hunger", "Game Start: Oxx has already eaten 3 mana.", [ab("game_start", [counter("hunger", 3)])]),
          power("star_oxx_5", "Feeding Ground", "Round End: If you have unspent mana, grant your weakest ally +1|+1.",
                [ab("round_end", [perm("weakest_ally", 1, 1)], conditions=[HAS_MANA])]),
          power("star_oxx_6", "Born of a Sun", "Round 3 Start: Gain a mana gem.",
                [ab("round_start", [{"op": "gain_gem", "amount": 1}],
                    conditions=[{"type": "round_at_least", "value": 3}], restriction={"per_game": 1})])],
         "base:starving_maw", ("base:item_padded_vest", "Padded Vest (+0|+3) on Oxx"), "base:devour_a_star",
         ["base:void_larva", "base:hold_the_feast"],
         ("base:hold_the_feast", "base:item_thrift_rune", "Your Hold the Feasts start with Thrift Rune (cost 1 less)"))

# =====================================================================================================================
# Kessa-9, Clonemother (Clone)
# =====================================================================================================================
UNIT_PLAYED = {"type": "event_card_type", "card_type": "unit"}
CLONE = [{"op": "summon_copy", "ephemeral": True}, counter("clones", 1)]
CARDS.extend([
    art(unit("vat_tender", "Vat Tender", 2, 2, 2, "When summoned: Summon an Ephemeral copy of me.",
             abilities=[ab("on_summon", [{"op": "summon", "card": "base:vat_tender_clone"}, counter("clones", 1)])]), "gear", 190),
    art(unit("vat_tender_clone", "Vat Tender Clone", 2, 2, 2, "", kw=["ephemeral"], token=True), "gear", 190),
    art(unit("gene_sculptor", "Gene Sculptor", 3, 3, 4, "When you summon an Ephemeral ally, grant it +1|+0.",
             abilities=[ab("ally_summoned", [perm("event_unit", 1, 0)], conditions=[has_kw("ephemeral")])]), "gear", 195),
    art(spell("growth_serum", "Growth Serum", 2, "burst", "Grant an ally +2|+2. If it's Ephemeral, it loses Ephemeral.",
              [perm("chosen", 2, 2), {"op": "remove_keyword", "target": "chosen", "keyword": "ephemeral"}], "ally_unit"), "spiral", 190),
    art(unit("prime_specimen", "Prime Specimen", 5, 5, 5, "When I die, summon an Ephemeral copy of me (it doesn't come back again).",
             abilities=[ab("on_death", [{"op": "summon", "card": "base:prime_specimen_clone"}])]), "gear", 185),
    art(unit("prime_specimen_clone", "Prime Specimen Clone", 5, 5, 5, "", kw=["ephemeral"], token=True), "gear", 185),
    art(landmark("cloning_vats", "Cloning Vats", 3, "Round Start: Create a copy of your strongest ally in hand.",
                 [ab("round_start", [{"op": "create_copy", "target": "strongest_ally"}])]), "gear", 190),
    art(spell("the_hundredfold", "The Hundredfold", 5, "slow", "Summon two Vat Tender Clones and a Prime Specimen Clone. "
              "Grant your allies +1|+1.", [summon("base:vat_tender_clone", 2), summon("base:prime_specimen_clone"),
                                                       perm("all_allies", 1, 1)], champion_spell_of="base:kessa"), "gear", 190),
])
NOT_CHAMP = {"type": "not", "condition": {"type": "event_card_is_champion"}}
FIRST_UNIT = [UNIT_PLAYED, NOT_CHAMP]
b1.EXTRA_ITEMS["kessa"] = extra_items(("base:vat_tender", "Vat Tenders"), ("base:growth_serum", "Growth Serums"),
                                      ("base:gene_sculptor", "Gene Sculptors"), ("base:prime_specimen", "Prime Specimens"))
champion("kessa", "Kessa-9", "Clonemother", STARFALL, "Vat Ring Nine",
         "Kessa-9 was grown in a vat to tend the other vats. Somewhere around her ninth hundred years she decided the work "
         "would go faster with more of her, and then with more of everyone. The vats have not been empty since.",
         art(unit("kessa", "Kessa-9", 3, 3, 4, "When you play your first follower each round, summon an Ephemeral clone of it. "
                  "Level up: you've made 4 clones.",
                  abilities=[ab("card_played", CLONE, conditions=FIRST_UNIT, restriction={"per_round": 1})],
                  champion=True, level_up={"counter": "clones", "at_least": 4, "into": "base:kessa_2"}), "gear", 190),
         art(unit("kessa_2", "Kessa-9, Mother of Multitudes", 3, 5, 5, "When you play a follower, summon an Ephemeral clone of it "
                  "(twice a round). Level up: you've made 12 clones.",
                  abilities=[ab("card_played", CLONE, conditions=FIRST_UNIT, restriction={"per_round": 2})],
                  champion=True, token=True, level_up={"counter": "clones", "at_least": 12, "into": "base:kessa_3"}), "gear", 190),
         art(unit("kessa_3", "Kessa-9, the Thousandth", 3, 6, 6, "When you play a follower, summon an Ephemeral clone of it (twice "
                  "a round). Round End: your strongest ally loses Ephemeral.",
                  abilities=[ab("card_played", CLONE, conditions=FIRST_UNIT, restriction={"per_round": 2}),
                             ab("round_end", [{"op": "remove_keyword", "target": "strongest_ally", "keyword": "ephemeral"}])],
                  champion=True, token=True), "gear", 190),
         deck({"base:kessa": 2, "base:vat_tender": 3, "base:gene_sculptor": 3, "base:growth_serum": 3, "base:prime_specimen": 2,
               "base:cloning_vats": 1, "base:the_hundredfold": 1}),
         power("relic_ninth_vial", "The Ninth Vial", "Kessa-9 only. When you summon an Ephemeral ally, grant it +0|+2.",
               [ab("ally_summoned", [perm("event_unit", 0, 2)], conditions=[has_kw("ephemeral")])], rarity="epic"),
         [power("star_kessa_1", "Fresh Batch I", "Game Start: Create a Vat Tender in hand.", game_start_create("base:vat_tender")),
          power("star_kessa_2", "Recycled Matter", "When an Ephemeral ally dies, heal your Nexus 1.",
                [ab("ally_dies", [heal("own_nexus", 1)], conditions=[{"type": "event_unit_has_keyword", "keyword": "ephemeral"}])]),
          power("star_kessa_3", "Fresh Batch III", "Game Start: Create a Vat Tender and a Growth Serum in hand.",
                game_start_create("base:vat_tender", "base:growth_serum")),
          power("star_kessa_4", "Overgrown", "When you summon an Ephemeral ally, grant it +1|+0.",
                [ab("ally_summoned", [perm("event_unit", 1, 0)], conditions=[has_kw("ephemeral")])]),
          power("star_kessa_5", "Spare Kessa", "Game Start: You've already made 2 clones.", [ab("game_start", [counter("clones", 2)])]),
          power("star_kessa_6", "Perfect Copy", "Round End: Your strongest ally loses Ephemeral.",
                [ab("round_end", [{"op": "remove_keyword", "target": "strongest_ally", "keyword": "ephemeral"}])])],
         "base:prime_specimen", ("base:item_padded_vest", "Padded Vest (+0|+3) on Kessa-9"), "base:the_hundredfold",
         ["base:vat_tender", "base:growth_serum"],
         ("base:growth_serum", "base:item_thrift_rune", "Your Growth Serums start with Thrift Rune (cost 1 less)"))

NEW_IDS = BATCH1_IDS | {x["id"] for x in CARDS + POWERS + RELICS + DECKS + CHAMPS + CONSTS + KEYWORDS}
b1.NEW_IDS = NEW_IDS
b1.FRAGMENT = FRAGMENT

if __name__ == "__main__":
    for kind, entries in [("cards", CARDS), ("powers", POWERS), ("relics", RELICS), ("decks", DECKS),
                          ("champions", CHAMPS), ("constellations", CONSTS), ("keywords", KEYWORDS)]:
        b1.write_fragment(kind, entries)
