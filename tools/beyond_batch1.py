"""Worlds Beyond, batch 1 (bundled content pack "beyond"): three themed sets that sit at the edges of our world, three
champions each, all original characters. Every picture is a public-domain artwork from a museum open-access collection
(CC0), listed with its source in art/LICENSES_BEYOND.md (tools/art/beyond_art.py fetches and crops them).

The Starfall (star-born visitors from a broken sky-ship):
  Ixa Thrumm (countdown beacons that call down the Ark), Quorra-Vel (Abduct: units that capture enemies),
  Nnel the Many (Mutagen: random keyword growth).
The Moonward Isles (samurai, ronin and shadow clans):
  Hayato Kirisame (Iai: cut the attacker when blocking), Chiyo Hanabira (Blossom: Ephemeral petals that hit the Nexus
  as they fall), Kuroha (Lurk + Ambush: grow in hand, strike on arrival).
Hikari Academy (anime-style heroes of a floating school):
  Hoshi Amane (Seal: units that kill a unit put a copy of it in your hand), Haru Kazemiya (Bonded: friendship buffs
  your champion), Kaiden Hoshiro (Light gauge: grows into a giant for a round).

Engine: one small addition (on_kill carries the killed unit's card as event_card, so copy_to_hand can seal it).
Writes its own fragment files content/packs/beyond/<kind>/beyond_batch1.json. The JSON is the source of truth after tuning."""
import json
import os
import re
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from roster_batch5 import unit, spell, ab, power, counter, perm, art  # noqa: E402
from roster_batch7 import landmark, grant, heal, draw, dmg  # noqa: E402

PACK = "beyond"
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "content", "packs", PACK)
FRAGMENT = "beyond_batch1.json"
CARDS, POWERS, RELICS, DECKS, CHAMPS, CONSTS, KEYWORDS = [], [], [], [], [], [], []

STARFALL, ISLES, ACADEMY = "The Starfall", "The Moonward Isles", "Hikari Academy"
PROFILE = {
    "ixa": ("combo", ["engine"], "intermediate"), "quorra": ("control", ["removal"], "intermediate"),
    "nnel": ("midrange", ["growth"], "beginner"),
    "hayato": ("control", ["defence"], "intermediate"), "chiyo": ("aggro", ["death", "swarm"], "beginner"),
    "kuroha": ("tempo", ["evasion", "removal"], "expert"),
    "hoshi": ("midrange", ["removal", "engine"], "intermediate"), "haru": ("midrange", ["swarm", "growth"], "beginner"),
    "kaiden": ("midrange", ["growth", "spells"], "expert"),
}


def temp(target, p, h):
    return {"op": "buff", "target": target, "power": p, "health": h, "duration": "round"}


def summon(card, n=1):
    return {"op": "summon", "card": card, "count": n}


def create(card):
    return {"op": "create", "card": card}


def advance(target, n=1):
    return {"op": "advance_countdown", "target": target, "amount": n}


def capture(target, holder=None):
    e = {"op": "capture", "target": target}
    if holder:
        e["holder"] = holder
    return e


def at_least(name, n):
    return {"type": "counter_at_least", "counter": name, "value": n}


def has_kw(kw):
    return {"type": "event_unit_has_keyword", "keyword": kw}


def allies_at_least(n):
    return {"type": "compare", "left": {"count": "allies"}, "op": ">=", "right": n}


def keyword(key, name, text, abilities, **extra):
    k = {"id": "base:" + key, "name": name, "text": text, "abilities": abilities}
    k.update(extra)
    KEYWORDS.append(k)
    return "base:" + key


# Starting-deck items from champion levels 3, 7, 11 and 24 (the power pass's pattern).
def extra_items(a, b, c, d):
    return [(a[0], "base:item_padded_vest", "Your %s start with Padded Vest (+0|+3)" % a[1]),
            (b[0], "base:item_thrift_rune", "Your %s start with Thrift Rune (cost 1 less)" % b[1]),
            (c[0], "base:item_ward_charm", "Your %s start with Ward Charm (Barrier)" % c[1]),
            (d[0], "base:item_giants_pulse", "Your %s start with Giant's Pulse (+3|+3 and Regeneration)" % d[1])]


EXTRA_ITEMS = {}


def champion(key, name, title2, region, homeland, desc, card1, card2, card3, starter, relic, stars, level5_card, star4_item,
             star5_card, support, level20):
    """The usual champion package (Expansion 1 batches 4-5) with all six star powers (one-star replaced by three-star)."""
    cid = "base:champ_" + key
    CARDS.extend([card1, card2, card3])
    assert 24 <= sum(starter.values()) <= 40, (key, sum(starter.values()))
    DECKS.append({"id": "base:starter_" + key, "name": "%s (starter)" % title2, "champion": card1["id"], "format": "starter", "cards": starter})
    relic["champion"] = cid
    RELICS.append(relic)
    for s in stars:
        s["kind"] = "star_power"
        s["champion"] = cid
        POWERS.append(s)
    name_of = lambda cid_: next(c["name"] for c in CARDS if c["id"] == cid_)
    l20_card, l20_item, l20_text = level20
    ex = EXTRA_ITEMS[key]
    CHAMPS.append({"id": cid, "name": name, "card": card1["id"], "region": region, "homeland": homeland, "description": desc,
                   "playstyle": PROFILE[key][0], "themes": PROFILE[key][1], "difficulty": PROFILE[key][2],
                   "starter_deck": "base:starter_" + key, "progression": "base:default_levels",
                   "signature_relic": relic["id"], "unlock": {"adventures_won": 2}, "support_cards": support,
                   "level_rewards": [
                       {"level": 3, "reward": {"items": [{"card": ex[0][0], "item": ex[0][1]}]}, "text": ex[0][2]},
                       {"level": 5, "reward": {"cards": [level5_card]}, "text": "Add a %s to the starting deck" % name_of(level5_card)},
                       {"level": 7, "reward": {"items": [{"card": ex[1][0], "item": ex[1][1]}]}, "text": ex[1][2]},
                       {"level": 9, "reward": {"relics": [relic["id"]]}, "text": "Unlock the %s relic" % relic["name"]},
                       {"level": 11, "reward": {"items": [{"card": ex[2][0], "item": ex[2][1]}]}, "text": ex[2][2]},
                       {"level": 13, "reward": {"items": [{"card": card1["id"], "item": "base:item_champions_crest"}]},
                        "text": "Your champion cards start with Champion's Crest (+1|+1 and Tough)"},
                       {"level": 20, "reward": {"items": [{"card": l20_card, "item": l20_item}]}, "text": l20_text},
                       {"level": 24, "reward": {"items": [{"card": ex[3][0], "item": ex[3][1]}]}, "text": ex[3][2]}]})
    s1, s2, s3, s4, s5, s6 = stars
    item_id, item_text = star4_item
    nodes = [
        {"id": "s1", "name": "1 Star: " + s1["name"], "kind": "star", "star": 1, "x": 0, "y": 1, "requires": [], "cost": {"fragments": 10},
         "effect": {"powers": [s1["id"]]}},
        {"id": "s2", "name": "2 Stars: " + s2["name"], "kind": "star", "star": 2, "x": 1, "y": 1, "requires": ["s1"], "cost": {"fragments": 25},
         "effect": {"max_nexus": 2, "powers": [s2["id"]]}},
        {"id": "s3", "name": "3 Stars: " + s3["name"], "kind": "star", "star": 3, "x": 2, "y": 1, "requires": ["s2"],
         "cost": {"fragments": 50, "star_crystals": 1}, "effect": {"powers": [s3["id"]]}, "replaces": "s1"},
        {"id": "s4", "name": "4 Stars: " + s4["name"], "kind": "star", "star": 4, "x": 3, "y": 1, "requires": ["s3"],
         "cost": {"fragments": 80, "star_crystals": 2}, "effect": {"items": [{"card": card1["id"], "item": item_id}], "powers": [s4["id"]]}},
        {"id": "s5", "name": "5 Stars: " + s5["name"], "kind": "star", "star": 5, "x": 4, "y": 1, "requires": ["s4"],
         "cost": {"fragments": 120, "star_crystals": 3}, "effect": {"cards": [star5_card], "powers": [s5["id"]]}},
        {"id": "s6", "name": "6 Stars: " + s6["name"], "kind": "star", "star": 6, "x": 5, "y": 1, "requires": ["s5"],
         "cost": {"fragments": 200, "nova_crystals": 1}, "effect": {"powers": [s6["id"]]}},
        {"id": "b_blessing", "name": "Blessing Star", "kind": "bonus", "x": 1, "y": 0, "requires": ["s2"], "cost": {"gemstones": 40}, "effect": {"max_nexus": 2}},
        {"id": "b_bounty", "name": "Bounty Star", "kind": "bonus", "x": 2, "y": 2, "requires": ["s3"], "cost": {"gemstones": 60}, "effect": {"start_gold": 15}},
        {"id": "b_discovery", "name": "Discovery Star", "kind": "bonus", "x": 3, "y": 0, "requires": ["s4"], "cost": {"gemstones": 80}, "effect": {"heal_bonus": 2}},
        {"id": "b_wonder", "name": "Wonder Star", "kind": "bonus", "x": 4, "y": 2, "requires": ["s5"], "cost": {"gemstones": 100},
         "effect": {"powers": ["base:power_war_banner"]}},
        {"id": "b_legends", "name": "Legend Star", "kind": "bonus", "x": 5, "y": 0, "requires": ["s6"], "cost": {"gemstones": 150}, "effect": {"max_nexus": 3}},
    ]
    CONSTS.append({"id": "base:const_" + key, "name": title2 + " Path", "champion": cid, "default": True, "nodes": nodes})


def game_start_create(*cards):
    return [ab("game_start", [create(c) for c in cards])]


FILLER = {"base:recruit": 3, "base:shieldbearer": 3, "base:duelist": 3, "base:troll": 2, "base:bolt": 3}


def deck(cards, **changes):
    d = dict(cards)
    for k, v in FILLER.items():
        d[k] = changes.get(k.split(":")[1], v)
    return {k: v for k, v in d.items() if v > 0}


# =====================================================================================================================
# THE STARFALL
# =====================================================================================================================

# ---------- Ixa Thrumm, the Listening Star: countdown beacons ----------
SPIRE, SENTINEL, BEACON, HERALD = "base:signal_spire", "base:ark_sentinel", "base:descent_beacon", "base:ark_herald"
ADVANCE_ALL = lambda n=1: advance("all_ally_landmarks", n)
CARDS.extend([
    art(unit("ark_sentinel", "Ark Sentinel", 5, 5, 5, "", kw=["tough"], token=True), "eye", 210),
    art(unit("ark_herald", "Ark Herald", 9, 9, 9, "", kw=["overwhelm", "titanic"], token=True), "sun", 200),
    art(landmark("signal_spire", "Signal Spire", 2, "Countdown 2: Summon an Ark Sentinel (5|5 Tough).",
                 [ab("on_countdown", [summon(SENTINEL)])], countdown=2), "eye", 210),
    art(landmark("descent_beacon", "Descent Beacon", 5, "Countdown 3: Summon the Ark Herald (9|9 Overwhelm, Titanic).",
                 [ab("on_countdown", [summon(HERALD)])], countdown=3), "sun", 200),
    art(unit("listening_drone", "Listening Drone", 2, 2, 3, "When summoned: Advance your landmarks 1.",
             abilities=[ab("on_summon", [ADVANCE_ALL()])]), "eye", 230),
    art(spell("tuning_shard", "Tuning Shard", 1, "burst", "Advance an allied countdown 1. Draw 1.",
              [advance("chosen"), draw(1)], "ally_countdown"), "spiral", 220),
    art(unit("starwake_choir", "Starwake Choir", 3, 3, 4, "When an allied countdown ends, grant me +2|+2 and heal your Nexus 2.",
             abilities=[ab("ally_countdown_completes", [perm("self", 2, 2), heal("own_nexus", 2)])]), "spiral", 240),
    art(spell("starlight_relay", "Starlight Relay", 4, "slow", "Advance your landmarks 2. Draw 1.", [ADVANCE_ALL(2), draw(1)]), "sun", 220),
    art(spell("call_from_above", "Call From Above", 3, "burst", "Create a Signal Spire in hand. Advance your landmarks 1.",
              [create(SPIRE), ADVANCE_ALL()], champion_spell_of="base:ixa"), "eye", 210),
])
EXTRA_ITEMS["ixa"] = extra_items(("base:listening_drone", "Listening Drones"), ("base:starlight_relay", "Starlight Relays"),
                                 ("base:starwake_choir", "Starwake Choirs"), ("base:duelist", "Thorn Duelists"))
champion("ixa", "Ixa Thrumm", "Listening Star", STARFALL, "The Glass Crater",
         "Ixa crawled out of the burning sky-ship with one ear still tuned to the stars. She builds spires out of crater glass "
         "and waits for the hum to turn into an answer. Sometimes the answer is very, very large.",
         art(unit("ixa", "Ixa Thrumm", 3, 3, 4, "When summoned: Create a Signal Spire in hand and advance your landmarks 1. Round Start: "
                  "Advance your landmarks 1. When an allied countdown ends, grant me +2|+2. Level up: 2 allied countdowns end.",
                  abilities=[ab("on_summon", [create(SPIRE), ADVANCE_ALL()]), ab("round_start", [ADVANCE_ALL()]),
                             ab("ally_countdown_completes", [perm("self", 2, 2)])],
                  champion=True, level_up={"counter": "countdowns_completed", "at_least": 2, "into": "base:ixa_2"}), "eye", 210),
         art(unit("ixa_2", "Ixa, Voice of the Ark", 3, 4, 6, "Round Start: Advance your landmarks 1. When an allied countdown ends, "
                  "grant your allies +1|+1. Level up: 5 allied countdowns end.",
                  abilities=[ab("round_start", [ADVANCE_ALL()]), ab("ally_countdown_completes", [perm("all_allies", 1, 1)])],
                  champion=True, token=True, level_up={"counter": "countdowns_completed", "at_least": 5, "into": "base:ixa_3"}), "eye", 210),
         art(unit("ixa_3", "Ixa, the Ark Made Flesh", 3, 6, 8, "Round Start: Advance your landmarks 2. When an allied countdown ends, "
                  "grant your allies +1|+1 and deal 2 to the enemy Nexus.",
                  abilities=[ab("round_start", [ADVANCE_ALL(2)]),
                             ab("ally_countdown_completes", [perm("all_allies", 1, 1), dmg("enemy_nexus", 2)])],
                  champion=True, token=True), "sun", 200),
         deck({"base:ixa": 2, SPIRE: 3, "base:listening_drone": 3, "base:tuning_shard": 2, "base:starwake_choir": 2, BEACON: 1,
               "base:call_from_above": 1}),
         power("relic_crater_glass", "Crater Glass", "Ixa only. When an allied countdown ends, create a Tuning Shard in hand (once a round).",
               [ab("ally_countdown_completes", [create("base:tuning_shard")], restriction={"per_round": 1})], rarity="epic"),
         [power("star_ixa_1", "Faint Signal I", "Game Start: Create a Signal Spire in hand.", game_start_create(SPIRE)),
          power("star_ixa_2", "Carrier Wave", "When an allied countdown ends, draw 1.", [ab("ally_countdown_completes", [draw(1)])]),
          power("star_ixa_3", "Faint Signal III", "Game Start: Create a Signal Spire and a Tuning Shard in hand.",
                game_start_create(SPIRE, "base:tuning_shard")),
          power("star_ixa_4", "Clear Channel", "Round Start: Advance your landmarks 1.", [ab("round_start", [ADVANCE_ALL()])]),
          power("star_ixa_5", "Landing Lights", "When an allied countdown ends, heal your Nexus 2 and grant your allies +1|+0.",
                [ab("ally_countdown_completes", [heal("own_nexus", 2), perm("all_allies", 1, 0)])]),
          power("star_ixa_6", "The Ark Answers", "When an allied countdown ends, summon an Ark Sentinel (once a round).",
                [ab("ally_countdown_completes", [summon(SENTINEL)], restriction={"per_round": 1})])],
         "base:starlight_relay", ("base:item_padded_vest", "Padded Vest (+0|+3) on Ixa"), BEACON,
         [SPIRE, "base:listening_drone"],
         ("base:tuning_shard", "base:item_thrift_rune", "Your Tuning Shards start with Thrift Rune (cost 1 less)"))

# ---------- Quorra-Vel, the Collector: Abduct ----------
ABDUCT = keyword("abduct", "Abduct", "When summoned, I capture the weakest enemy. It comes back when I leave play.",
                 [ab("on_summon", [capture("weakest_enemy")])])
GROW_ON_CAPTURE = ab("you_capture", [perm("self", 1, 1)])
CARDS.extend([
    art(unit("hull_drone", "Hull Drone", 2, 1, 2, "", kw=[ABDUCT]), "eye", 160),
    art(unit("tractor_saucer", "Tractor Saucer", 4, 2, 5, "", kw=[ABDUCT, "tough"]), "eye", 150),
    art(spell("specimen_jar", "Specimen Jar", 3, "fast", "Your strongest ally captures an enemy.",
              [capture("chosen", "strongest_ally")], "enemy_unit"), "eye", 170),
    art(unit("probe_technician", "Probe Technician", 3, 2, 3, "When you capture a unit, draw 1 (once a round).",
             abilities=[ab("you_capture", [draw(1)], restriction={"per_round": 1})]), "gear", 160),
    art(landmark("study_chamber", "Study Chamber", 3, "When you capture a unit, grant the captor +2|+2.",
                 [ab("you_capture", [perm("event_unit", 2, 2)])]), "eye", 180),
    art(spell("collectors_beam", "The Collector's Beam", 5, "slow", "Your champion captures the two weakest enemies.",
              [capture("weakest_enemy", "ally_champions"), capture("weakest_enemy", "ally_champions")],
              champion_spell_of="base:quorra"), "eye", 160),
])
EXTRA_ITEMS["quorra"] = extra_items(("base:hull_drone", "Hull Drones"), ("base:specimen_jar", "Specimen Jars"),
                                    ("base:probe_technician", "Probe Technicians"), ("base:tractor_saucer", "Tractor Saucers"))
champion("quorra", "Quorra-Vel", "Collector", STARFALL, "The Silent Hull",
         "Quorra-Vel catalogues worlds. She does not conquer them or hate them; she lifts their most interesting residents "
         "into the quiet of her hull, labels them neatly, and lets them go when she is done. Usually.",
         art(unit("quorra", "Quorra-Vel", 4, 3, 5, "When you capture a unit, grant me +1|+1. Level up: you've captured 3 units.",
                  kw=[ABDUCT], abilities=[GROW_ON_CAPTURE],
                  champion=True, level_up={"counter": "units_captured", "at_least": 3, "into": "base:quorra_2"}), "eye", 160),
         art(unit("quorra_2", "Quorra-Vel, Curator of Worlds", 4, 5, 7, "Round Start: I capture the weakest enemy. When you capture a "
                  "unit, grant me +1|+1 and draw 1 (once a round). Level up: you've captured 7 units.",
                  kw=[ABDUCT], abilities=[ab("round_start", [capture("weakest_enemy")]), GROW_ON_CAPTURE,
                                         ab("you_capture", [draw(1)], restriction={"per_round": 1})],
                  champion=True, token=True, level_up={"counter": "units_captured", "at_least": 7, "into": "base:quorra_3"}), "eye", 160),
         art(unit("quorra_3", "Quorra-Vel, the Grand Collection", 4, 7, 9, "Round Start: I capture the weakest enemy. When you capture "
                  "a unit, grant your allies +1|+1 and draw 1 (once a round).",
                  kw=[ABDUCT], abilities=[ab("round_start", [capture("weakest_enemy")]), ab("you_capture", [perm("all_allies", 1, 1)]),
                                         ab("you_capture", [draw(1)], restriction={"per_round": 1})],
                  champion=True, token=True), "eye", 160),
         deck({"base:quorra": 2, "base:hull_drone": 3, "base:tractor_saucer": 2, "base:specimen_jar": 2, "base:probe_technician": 3,
               "base:study_chamber": 1, "base:collectors_beam": 1}),
         power("relic_silent_hull_key", "Silent Hull Key", "Quorra-Vel only. When you capture a unit, deal 1 to the enemy Nexus.",
               [ab("you_capture", [dmg("enemy_nexus", 1)])], rarity="epic"),
         [power("star_quorra_1", "First Specimen I", "Game Start: Create a Hull Drone in hand.", game_start_create("base:hull_drone")),
          power("star_quorra_2", "Field Notes", "When you capture a unit, heal your Nexus 2.", [ab("you_capture", [heal("own_nexus", 2)])]),
          power("star_quorra_3", "First Specimen III", "Game Start: Create a Hull Drone and a Specimen Jar in hand.",
                game_start_create("base:hull_drone", "base:specimen_jar")),
          power("star_quorra_4", "Catalogue", "When you capture a unit, draw 1 (once a round).",
                [ab("you_capture", [draw(1)], restriction={"per_round": 1})]),
          power("star_quorra_5", "Containment Field", "When you capture a unit, grant the captor +1|+2.",
                [ab("you_capture", [perm("event_unit", 1, 2)])]),
          power("star_quorra_6", "The Grand Collection", "Round Start: If you have captured 4 or more units, your strongest ally "
                "captures the weakest enemy.", [ab("round_start", [capture("weakest_enemy", "strongest_ally")],
                                                   conditions=[at_least("units_captured", 4)])])],
         "base:study_chamber", ("base:item_padded_vest", "Padded Vest (+0|+3) on Quorra-Vel"), "base:collectors_beam",
         ["base:hull_drone", "base:specimen_jar"],
         ("base:specimen_jar", "base:item_thrift_rune", "Your Specimen Jars start with Thrift Rune (cost 1 less)"))

# ---------- Nnel the Many: Mutagen ----------
# Elusive and Fearsome were left out: a random evasive keyword on every unit made Nnel win 53-59 of 60 sims.
MUTATIONS = ["tough", "quick_attack", "overwhelm", "lifesteal", "regeneration", "spellshield", "challenger"]


def mutate(target, times=1):
    once = [{"op": "choose_random", "options": [[grant(target, k)] for k in MUTATIONS]}, counter("mutations", 1)]
    return once if times == 1 else [{"op": "repeat", "times": times, "effects": once}]


MUTAGEN = keyword("mutagen", "Mutagen", "When summoned, I mutate (gain a random keyword: Tough, Quick Attack, Overwhelm, "
                  "Lifesteal, Regeneration, SpellShield or Challenger).", [ab("on_summon", mutate("self"))])
CARDS.extend([
    art(unit("spore_larva", "Spore Larva", 1, 1, 1, "", kw=[MUTAGEN]), "helix", 110),
    art(unit("gene_weaver", "Gene Weaver", 3, 2, 3, "When summoned: Mutate your weakest other ally twice.",
             abilities=[ab("on_summon", mutate("weakest_other_ally", 2))]), "helix", 120),
    art(spell("rapid_evolution", "Rapid Evolution", 2, "burst", "Mutate an ally twice.", mutate("chosen", 2), "ally_unit"), "helix", 100),
    art(unit("hive_sire", "Hive Sire", 5, 4, 4, "When summoned: Mutate your other allies.", kw=[MUTAGEN],
             abilities=[ab("on_summon", mutate("other_allies"))]), "maw", 110),
    art(spell("adaptive_carapace", "Adaptive Carapace", 3, "fast", "Grant an ally +2|+2 and mutate it.",
              [perm("chosen", 2, 2)] + mutate("chosen"), "ally_unit"), "helix", 130),
    art(landmark("brood_pool", "Brood Pool", 2, "Round Start: Mutate a random ally.", [ab("round_start", mutate("random_ally"))]), "maw", 100),
    art(spell("final_form_serum", "Final Form Serum", 4, "burst", "Mutate your champions three times.", mutate("ally_champions", 3),
              champion_spell_of="base:nnel"), "helix", 110),
])
EXTRA_ITEMS["nnel"] = extra_items(("base:spore_larva", "Spore Larvae"), ("base:rapid_evolution", "Rapid Evolutions"),
                                  ("base:gene_weaver", "Gene Weavers"), ("base:hive_sire", "Hive Sires"))
MUT_TEXT = "Mutate: gain a random keyword."
champion("nnel", "Nnel the Many", "Many", STARFALL, "The Brood-Seed",
         "The sky-ship carried one passenger in a sealed jar, and the jar broke. Nnel is a colony that never stops changing: "
         "every morning a new shell, a new claw, a new hunger. It is very proud of its children.",
         art(unit("nnel", "Nnel the Many", 3, 3, 4, "Round Start: Mutate your weakest other ally. Level up: your units have mutated "
                  "5 times. (" + MUT_TEXT + ")",
                  kw=[MUTAGEN], abilities=[ab("round_start", mutate("weakest_other_ally"))],
                  champion=True, level_up={"counter": "mutations", "at_least": 5, "into": "base:nnel_2"}), "helix", 110),
         art(unit("nnel_2", "Nnel, Ten Thousand Mouths", 3, 4, 5, "Round Start: Mutate your other allies. Level up: your units have "
                  "mutated 14 times.",
                  kw=[MUTAGEN], abilities=[ab("round_start", mutate("other_allies"))],
                  champion=True, token=True, level_up={"counter": "mutations", "at_least": 16, "into": "base:nnel_3"}), "maw", 110),
         art(unit("nnel_3", "Nnel, the Endless Form", 3, 6, 7, "Round Start: Mutate your other allies twice.",
                  kw=[MUTAGEN], abilities=[ab("round_start", mutate("other_allies", 2))],
                  champion=True, token=True), "maw", 110),
         deck({"base:nnel": 2, "base:spore_larva": 3, "base:gene_weaver": 3, "base:rapid_evolution": 2, "base:hive_sire": 2,
               "base:brood_pool": 1, "base:final_form_serum": 1}),
         power("relic_brood_seed_vial", "Brood-Seed Vial", "Nnel only. Round End: Mutate your weakest ally.",
               [ab("round_end", mutate("weakest_ally"))], rarity="epic"),
         [power("star_nnel_1", "First Hatch I", "Game Start: Create a Spore Larva in hand.", game_start_create("base:spore_larva")),
          power("star_nnel_2", "Hardy Strain", "Round Start: Mutate your weakest ally.", [ab("round_start", mutate("weakest_ally"))]),
          power("star_nnel_3", "First Hatch III", "Game Start: Create a Spore Larva and a Rapid Evolution in hand.",
                game_start_create("base:spore_larva", "base:rapid_evolution")),
          power("star_nnel_4", "Apex Strain", "Round Start: Grant your strongest ally +1|+1.", [ab("round_start", [perm("strongest_ally", 1, 1)])]),
          power("star_nnel_5", "Spore Cloud", "When an ally dies, mutate a random ally (once a round).",
                [ab("ally_dies", mutate("random_ally"), restriction={"per_round": 1})]),
          power("star_nnel_6", "Perfect Organism", "Round Start: Mutate your champions.", [ab("round_start", mutate("ally_champions"))])],
         "base:adaptive_carapace", ("base:item_padded_vest", "Padded Vest (+0|+3) on Nnel"), "base:hive_sire",
         ["base:spore_larva", "base:gene_weaver"],
         ("base:rapid_evolution", "base:item_thrift_rune", "Your Rapid Evolutions start with Thrift Rune (cost 1 less)"))

# =====================================================================================================================
# THE MOONWARD ISLES
# =====================================================================================================================

# ---------- Hayato Kirisame, the Rain-Blade: Iai ----------
IAI = keyword("iai", "Iai", "When I block, I draw and cut first: deal 2 to the attacker.", [ab("on_block", [dmg("event_unit", 2)])])
CARDS.extend([
    art(unit("rain_ronin", "Rain Ronin", 2, 2, 3, "", kw=[IAI]), "blade", 210),
    art(unit("still_water_sentinel", "Still-Water Sentinel", 3, 2, 5, "", kw=[IAI]), "wave", 200),
    art(spell("sheathed_blade", "Sheathed Blade", 1, "burst", "Grant an ally Iai and +0|+2 this round.",
              [grant("chosen", IAI, "round"), temp("chosen", 0, 2)], "ally_unit"), "blade", 215),
    art(spell("parry_and_riposte", "Parry and Riposte", 3, "fast", "Grant an ally +3|+0 and Iai this round.",
              [temp("chosen", 3, 0), grant("chosen", IAI, "round")], "ally_unit"), "blade", 220),
    art(unit("dojo_master", "Dojo Master", 4, 3, 5, "When an ally blocks, grant it +2|+2.",
             abilities=[ab("ally_blocks", [perm("event_unit", 2, 2)])]), "moon", 210),
    art(landmark("dojo_of_still_rain", "Dojo of Still Rain", 3, "When an ally blocks, deal 1 to the enemy Nexus and draw 1 (once a round).",
                 [ab("ally_blocks", [dmg("enemy_nexus", 1)]), ab("ally_blocks", [draw(1)], restriction={"per_round": 1})]), "moon", 205),
    art(spell("rainfall_stance", "Rainfall Stance", 3, "burst", "Grant your allies Iai this round. Draw 1.",
              [grant("all_allies", IAI, "round"), draw(1)], champion_spell_of="base:hayato"), "wave", 210),
])
EXTRA_ITEMS["hayato"] = extra_items(("base:rain_ronin", "Rain Ronin"), ("base:sheathed_blade", "Sheathed Blades"),
                                    ("base:still_water_sentinel", "Still-Water Sentinels"), ("base:dojo_master", "Dojo Masters"))
GROW_ON_BLOCK = lambda n: ab("on_block", [perm("self", n, n)])
champion("hayato", "Hayato Kirisame", "Rain-Blade", ISLES, "Kirisame Pass",
         "Hayato never draws first. He stands in the rain at the top of the pass and lets the challengers come, and the "
         "rain hides the moment his blade leaves the scabbard. Nobody has ever seen it. Nobody who was close enough.",
         art(unit("hayato", "Hayato Kirisame", 3, 4, 5, "When I block or attack, grant me +1|+1. Round Start: Grant your weakest other ally Iai this round. "
                  "Level up: your allies have blocked 3 times.",
                  kw=[IAI], abilities=[GROW_ON_BLOCK(1), ab("on_attack", [perm("self", 1, 1)]),
                                       ab("round_start", [grant("weakest_other_ally", IAI, "round")])],
                  champion=True, level_up={"counter": "blocks", "at_least": 3, "into": "base:hayato_2"}), "blade", 210),
         art(unit("hayato_2", "Hayato, Rain Falls Upward", 3, 5, 5, "When I block or attack, grant me +1|+1. Round Start: Grant your "
                  "allies Iai this round. Level up: your allies have blocked 8 times.",
                  kw=[IAI, "challenger"], abilities=[GROW_ON_BLOCK(1), ab("on_attack", [perm("self", 1, 1)]),
                                                     ab("round_start", [grant("all_allies", IAI, "round")])],
                  champion=True, token=True, level_up={"counter": "blocks", "at_least": 8, "into": "base:hayato_3"}), "blade", 210),
         art(unit("hayato_3", "Hayato, the Last Downpour", 3, 7, 7, "When I block or attack, grant me +2|+2. Round Start: Grant your "
                  "allies Iai this round. When an ally blocks, deal 1 to the enemy Nexus.",
                  kw=[IAI, "challenger", "quick_attack"], abilities=[GROW_ON_BLOCK(2), ab("on_attack", [perm("self", 2, 2)]),
                                                                   ab("round_start", [grant("all_allies", IAI, "round")]),
                                                                   ab("ally_blocks", [dmg("enemy_nexus", 1)])],
                  champion=True, token=True), "blade", 210),
         deck({"base:hayato": 2, "base:rain_ronin": 3, "base:still_water_sentinel": 3, "base:sheathed_blade": 2, "base:dojo_master": 2,
               "base:dojo_of_still_rain": 1, "base:rainfall_stance": 1}),
         power("relic_rain_worn_tsuba", "Rain-Worn Tsuba", "Hayato only. When an ally blocks, grant it +1|+1 (once a round).",
               [ab("ally_blocks", [perm("event_unit", 1, 1)], restriction={"per_round": 1})], rarity="epic"),
         [power("star_hayato_1", "Wet Stone I", "Game Start: Create a Rain Ronin in hand.", game_start_create("base:rain_ronin")),
          power("star_hayato_2", "Patient Guard", "When an ally blocks, heal your Nexus 1.", [ab("ally_blocks", [heal("own_nexus", 1)])]),
          power("star_hayato_3", "Wet Stone III", "Game Start: Create a Rain Ronin and a Sheathed Blade in hand.",
                game_start_create("base:rain_ronin", "base:sheathed_blade")),
          power("star_hayato_4", "Second Cut", "When an ally blocks, deal 1 to a random enemy.", [ab("ally_blocks", [dmg("random_enemy", 1)])]),
          power("star_hayato_5", "Mirror Stance", "Round Start: Grant your strongest ally Iai.", [ab("round_start", [grant("strongest_ally", IAI)])]),
          power("star_hayato_6", "The Last Downpour", "When an ally blocks, grant it +2|+2.", [ab("ally_blocks", [perm("event_unit", 2, 2)])])],
         "base:parry_and_riposte", ("base:item_padded_vest", "Padded Vest (+0|+3) on Hayato"), "base:dojo_of_still_rain",
         ["base:rain_ronin", "base:sheathed_blade"],
         ("base:parry_and_riposte", "base:item_thrift_rune", "Your Parry and Ripostes start with Thrift Rune (cost 1 less)"))

# ---------- Chiyo Hanabira, the Last Blossom: Blossom ----------
BLOSSOM = keyword("blossom", "Blossom", "When I die, a petal falls: deal 1 to the enemy Nexus.",
                  [ab("on_death", [dmg("enemy_nexus", 1), counter("petals", 1)])])
PETAL = "base:petal_spirit"
ON_BLOSSOM_DIES = lambda effects, **kw: ab("ally_dies", effects, conditions=[has_kw(BLOSSOM)], **kw)
CARDS.extend([
    art(unit("petal_spirit", "Petal Spirit", 1, 2, 1, "", kw=["ephemeral", BLOSSOM], token=True), "spiral", 330),
    art(unit("blossom_dancer", "Blossom Dancer", 1, 2, 1, "", kw=[BLOSSOM]), "spiral", 335),
    art(spell("wind_through_the_garden", "Wind Through the Garden", 2, "fast", "Summon two Petal Spirits (2|1 Ephemeral, Blossom).",
              [summon(PETAL, 2)]), "spiral", 330),
    art(spell("scatter_the_petals", "Scatter the Petals", 1, "burst", "Grant an ally Blossom. Draw 1.",
              [grant("chosen", BLOSSOM), draw(1)], "ally_unit"), "spiral", 340),
    art(unit("garden_keeper", "Garden Keeper", 3, 2, 3, "When an ally with Blossom dies, grant me +1|+1.",
             abilities=[ON_BLOSSOM_DIES([perm("self", 1, 1)])]), "moon", 320),
    art(landmark("moon_viewing_pavilion", "Moon-Viewing Pavilion", 3, "Round Start: Summon a Petal Spirit.",
                 [ab("round_start", [summon(PETAL)])]), "moon", 325),
    art(unit("hanami_ronin", "Hanami Ronin", 4, 4, 3, "When summoned: Summon a Petal Spirit.", kw=[BLOSSOM, "quick_attack"],
             abilities=[ab("on_summon", [summon(PETAL)])]), "blade", 330),
    art(spell("thousand_petal_storm", "Thousand-Petal Storm", 5, "slow", "Summon three Petal Spirits.", [summon(PETAL, 3)],
              champion_spell_of="base:chiyo"), "spiral", 330),
])
EXTRA_ITEMS["chiyo"] = extra_items(("base:blossom_dancer", "Blossom Dancers"), ("base:wind_through_the_garden", "Winds Through the Garden"),
                                   ("base:garden_keeper", "Garden Keepers"), ("base:hanami_ronin", "Hanami Ronin"))
champion("chiyo", "Chiyo Hanabira", "Last Blossom", ISLES, "Shirozakura Garden",
         "Chiyo tends the oldest cherry tree in the Isles, and the tree fights beside her. Every petal it drops is a spirit "
         "that lives for one breath and dies laughing. The tree has a great many petals.",
         art(unit("chiyo", "Chiyo Hanabira", 2, 2, 2, "When summoned: Summon a Petal Spirit. Level up: 6 petals have fallen.",
                  kw=[BLOSSOM], abilities=[ab("on_summon", [summon(PETAL)])],
                  champion=True, level_up={"counter": "petals", "at_least": 6, "into": "base:chiyo_2"}), "spiral", 330),
         art(unit("chiyo_2", "Chiyo, Spring Unending", 2, 4, 4, "Round Start: Summon a Petal Spirit. When an ally with Blossom dies, "
                  "grant me +1|+0. Level up: 15 petals have fallen.",
                  kw=[BLOSSOM], abilities=[ab("round_start", [summon(PETAL)]), ON_BLOSSOM_DIES([perm("self", 1, 0)])],
                  champion=True, token=True, level_up={"counter": "petals", "at_least": 15, "into": "base:chiyo_3"}), "spiral", 330),
         art(unit("chiyo_3", "Chiyo, the Last Blossom", 2, 6, 6, "Round Start: Summon two Petal Spirits. When an ally with Blossom dies, "
                  "grant me +1|+1.",
                  kw=[BLOSSOM, "elusive"], abilities=[ab("round_start", [summon(PETAL, 2)]), ON_BLOSSOM_DIES([perm("self", 1, 1)])],
                  champion=True, token=True), "spiral", 330),
         deck({"base:chiyo": 2, "base:blossom_dancer": 3, "base:wind_through_the_garden": 3, "base:scatter_the_petals": 2,
               "base:garden_keeper": 3, "base:moon_viewing_pavilion": 1, "base:thousand_petal_storm": 1}, shieldbearer=2),
         power("relic_pressed_blossom_fan", "Pressed-Blossom Fan", "Chiyo only. Round Start: Summon a Petal Spirit.",
               [ab("round_start", [summon(PETAL)])], rarity="epic"),
         [power("star_chiyo_1", "First Bloom I", "Game Start: Create a Blossom Dancer in hand.", game_start_create("base:blossom_dancer")),
          power("star_chiyo_2", "Petal Rain", "When an ally with Blossom dies, heal your Nexus 1.", [ON_BLOSSOM_DIES([heal("own_nexus", 1)])]),
          power("star_chiyo_3", "First Bloom III", "Game Start: Create a Blossom Dancer and a Wind Through the Garden in hand.",
                game_start_create("base:blossom_dancer", "base:wind_through_the_garden")),
          power("star_chiyo_4", "Spring Wind", "Round Start: Summon a Petal Spirit.", [ab("round_start", [summon(PETAL)])]),
          power("star_chiyo_5", "Sakura Storm", "When an ally with Blossom dies, deal 1 to a random enemy.",
                [ON_BLOSSOM_DIES([dmg("random_enemy", 1)])]),
          power("star_chiyo_6", "Hanami", "Round Start: Grant your allies Blossom.", [ab("round_start", [grant("all_allies", BLOSSOM)])])],
         "base:hanami_ronin", ("base:item_padded_vest", "Padded Vest (+0|+3) on Chiyo"), "base:moon_viewing_pavilion",
         ["base:blossom_dancer", "base:wind_through_the_garden"],
         ("base:scatter_the_petals", "base:item_thrift_rune", "Your Scatter the Petals start with Thrift Rune (cost 1 less)"))

# ---------- Kuroha, the Moonless Blade: Lurk + Ambush ----------
AMBUSH = keyword("ambush", "Ambush", "When summoned, deal 1 to the weakest enemy for every 2 Power I have.",
                 [ab("on_summon", [dmg("weakest_enemy", {"div": [{"stat": "power", "of": "self"}, 2]}), counter("ambushes", 1)],
                     conditions=[{"type": "compare", "left": {"stat": "power", "of": "self"}, "op": ">=", "right": 2}])])
HAND_UP = lambda n: {"op": "buff_hand", "cards": "hand_units", "power": n, "health": 0}
CARDS.extend([
    art(unit("shadow_genin", "Shadow Genin", 1, 1, 1, "", kw=["lurk", AMBUSH]), "moon", 260),
    art(unit("smoke_runner", "Smoke Runner", 2, 2, 2, "", kw=["lurk", "elusive"]), "moon", 270),
    art(unit("night_watch_ambusher", "Night-Watch Ambusher", 3, 3, 2, "", kw=["lurk", AMBUSH]), "blade", 265),
    art(spell("shuriken_flurry", "Shuriken Flurry", 2, "burst", "Deal 1 to two random enemies.",
              [dmg("random_enemy", 1), dmg("random_enemy", 1)]), "blade", 260),
    art(spell("vanishing_smoke", "Vanishing Smoke", 2, "burst", "Recall an ally. Grant the newest unit in your hand +2|+0.",
              [{"op": "recall", "target": "chosen"}, {"op": "buff_hand", "cards": "newest_hand_card", "power": 2, "health": 0}],
              "ally_unit"), "moon", 270),
    art(landmark("moonless_hideout", "Moonless Hideout", 2, "When an ally attacks, grant the units in your hand +1|+0 (once a round).",
                 [ab("ally_attacks", [HAND_UP(1)], restriction={"per_round": 1})]), "moon", 255),
    art(spell("death_from_the_dark", "Death From the Dark", 3, "burst", "Grant the units in your hand +2|+0. Draw 1.",
              [HAND_UP(2), draw(1)], champion_spell_of="base:kuroha"), "moon", 260),
])
EXTRA_ITEMS["kuroha"] = extra_items(("base:shadow_genin", "Shadow Genin"), ("base:shuriken_flurry", "Shuriken Flurries"),
                                    ("base:smoke_runner", "Smoke Runners"), ("base:night_watch_ambusher", "Night-Watch Ambushers"))
champion("kuroha", "Kuroha", "Moonless Blade", ISLES, "Hollow Bamboo Village",
         "On moonless nights the village of Hollow Bamboo goes quiet, and its children practise being nothing at all. Kuroha "
         "was the best of them. You will not see her coming; you will only see who is suddenly missing.",
         art(unit("kuroha", "Kuroha", 3, 4, 3, "Level up: you've Ambushed 4 times.", kw=["lurk", "elusive", AMBUSH],
                  champion=True, level_up={"counter": "ambushes", "at_least": 4, "into": "base:kuroha_2"}), "moon", 260),
         art(unit("kuroha_2", "Kuroha, Shadow of the Moon", 3, 5, 4, "When I strike the enemy Nexus, grant the units in your hand +1|+0. "
                  "Level up: you've Ambushed 9 times.",
                  kw=["lurk", "elusive", AMBUSH], abilities=[ab("on_nexus_strike", [HAND_UP(1)])],
                  champion=True, token=True, level_up={"counter": "ambushes", "at_least": 9, "into": "base:kuroha_3"}), "moon", 260),
         art(unit("kuroha_3", "Kuroha, the Moonless Night", 3, 7, 6, "When I strike the enemy Nexus, grant the units in your hand +2|+0. "
                  "Round Start: Deal 1 to the weakest enemy.",
                  kw=["lurk", "elusive", AMBUSH, "quick_attack"],
                  abilities=[ab("on_nexus_strike", [HAND_UP(2)]), ab("round_start", [dmg("weakest_enemy", 1)])],
                  champion=True, token=True), "moon", 260),
         deck({"base:kuroha": 2, "base:shadow_genin": 3, "base:smoke_runner": 3, "base:night_watch_ambusher": 3, "base:shuriken_flurry": 2,
               "base:vanishing_smoke": 2, "base:death_from_the_dark": 1}, shieldbearer=1),
         power("relic_moonless_kunai", "Moonless Kunai", "Kuroha only. Round Start: Grant the units in your hand +1|+0.",
               [ab("round_start", [HAND_UP(1)])], rarity="epic"),
         [power("star_kuroha_1", "Silent Steps I", "Game Start: Create a Shadow Genin in hand.", game_start_create("base:shadow_genin")),
          power("star_kuroha_2", "Patient Shadows", "Round Start: Grant the units in your hand +1|+0.", [ab("round_start", [HAND_UP(1)])]),
          power("star_kuroha_3", "Silent Steps III", "Game Start: Create a Shadow Genin and a Vanishing Smoke in hand.",
                game_start_create("base:shadow_genin", "base:vanishing_smoke")),
          power("star_kuroha_4", "Taste of Blood", "When an enemy dies, grant the units in your hand +1|+0 (once a round).",
                [ab("enemy_dies", [HAND_UP(1)], restriction={"per_round": 1})]),
          power("star_kuroha_5", "Cloak of Night", "When you summon an ally with Ambush, grant it +1|+0.",
                [ab("ally_summoned", [perm("event_unit", 1, 0)], conditions=[has_kw(AMBUSH)])]),
          power("star_kuroha_6", "Killing Moon", "When you summon an ally with Ambush, deal 1 to the weakest enemy.",
                [ab("ally_summoned", [dmg("weakest_enemy", 1)], conditions=[has_kw(AMBUSH)])])],
         "base:moonless_hideout", ("base:item_padded_vest", "Padded Vest (+0|+3) on Kuroha"), "base:night_watch_ambusher",
         ["base:shadow_genin", "base:smoke_runner"],
         ("base:vanishing_smoke", "base:item_thrift_rune", "Your Vanishing Smokes start with Thrift Rune (cost 1 less)"))

# =====================================================================================================================
# HIKARI ACADEMY
# =====================================================================================================================

# ---------- Hoshi Amane, the Card Warden: Seal ----------
SEAL = keyword("seal", "Seal", "When I kill a unit, I seal it: create a copy of it in your hand.",
               [ab("on_kill", [{"op": "copy_to_hand", "count": 1}, counter("seals", 1)])])
REDUCE_NEWEST = lambda n: {"op": "reduce_cost", "cards": "newest_hand_card", "amount": n}
CARDS.extend([
    art(unit("sealing_apprentice", "Sealing Apprentice", 2, 2, 3, "", kw=[SEAL]), "spiral", 45),
    art(spell("binding_circle", "Binding Circle", 1, "burst", "Grant an ally Seal and +2|+0 this round.",
              [grant("chosen", SEAL, "round"), temp("chosen", 2, 0)], "ally_unit"), "spiral", 50),
    art(unit("card_wardens_owl", "Card Warden's Owl", 3, 2, 3, "", kw=[SEAL, "augment"]), "eye", 40),
    art(unit("library_golem", "Library Golem", 5, 4, 6, "", kw=[SEAL, "challenger"]), "crown", 45),
    art(spell("release_the_seal", "Release the Seal", 1, "burst", "Reduce the cost of the newest card in your hand by 2.",
              [REDUCE_NEWEST(2)]), "spiral", 55),
    art(landmark("hall_of_sealed_cards", "Hall of Sealed Cards", 3, "When you create a card, grant your weakest ally +1|+1.",
                 [ab("card_created", [perm("weakest_ally", 1, 1)])]), "crown", 45),
    art(spell("wardens_decree", "Warden's Decree", 3, "fast", "Grant your champions Seal and +2|+2 this round. Draw 1.",
              [grant("ally_champions", SEAL, "round"), temp("ally_champions", 2, 2), draw(1)], champion_spell_of="base:hoshi"), "crown", 50),
])
EXTRA_ITEMS["hoshi"] = extra_items(("base:sealing_apprentice", "Sealing Apprentices"), ("base:binding_circle", "Binding Circles"),
                                   ("base:card_wardens_owl", "Card Warden's Owls"), ("base:library_golem", "Library Golems"))
champion("hoshi", "Hoshi Amane", "Card Warden", ACADEMY, "The Sealed Library",
         "Hoshi was the only first-year who could read the old seal-cards in the Academy library, so of course she was the "
         "one who opened the box. Now she has to catch every runaway spirit and bind it back into paper. She is starting "
         "to enjoy it.",
         art(unit("hoshi", "Hoshi Amane", 3, 3, 4, "Level up: you've sealed 3 units.", kw=[SEAL, "challenger"],
                  champion=True, level_up={"counter": "seals", "at_least": 3, "into": "base:hoshi_2"}), "spiral", 45),
         art(unit("hoshi_2", "Hoshi, Keeper of a Hundred Cards", 3, 4, 5, "Round Start: Reduce the cost of the newest card in your hand by 1. "
                  "Level up: you've sealed 7 units.",
                  kw=[SEAL, "challenger"], abilities=[ab("round_start", [REDUCE_NEWEST(1)])],
                  champion=True, token=True, level_up={"counter": "seals", "at_least": 7, "into": "base:hoshi_3"}), "spiral", 45),
         art(unit("hoshi_3", "Hoshi, Warden of All Stars", 3, 6, 7, "Round Start: Reduce the cost of the newest card in your hand by 2. "
                  "When I kill a unit, grant your allies +1|+1.",
                  kw=[SEAL, "challenger"], abilities=[ab("round_start", [REDUCE_NEWEST(2)]), ab("on_kill", [perm("all_allies", 1, 1)])],
                  champion=True, token=True), "crown", 45),
         deck({"base:hoshi": 2, "base:sealing_apprentice": 3, "base:binding_circle": 3, "base:card_wardens_owl": 2, "base:library_golem": 2,
               "base:release_the_seal": 2, "base:wardens_decree": 1}),
         power("relic_wardens_bookmark", "Warden's Bookmark", "Hoshi only. Round Start: Grant your strongest ally Seal this round.",
               [ab("round_start", [grant("strongest_ally", SEAL, "round")])], rarity="epic"),
         [power("star_hoshi_1", "First Page I", "Game Start: Create a Sealing Apprentice in hand.", game_start_create("base:sealing_apprentice")),
          power("star_hoshi_2", "Bookmark", "When you create a card, heal your Nexus 1 (once a round).",
                [ab("card_created", [heal("own_nexus", 1)], restriction={"per_round": 1})]),
          power("star_hoshi_3", "First Page III", "Game Start: Create a Sealing Apprentice and a Binding Circle in hand.",
                game_start_create("base:sealing_apprentice", "base:binding_circle")),
          power("star_hoshi_4", "Index Card", "Round Start: Grant your strongest ally Seal this round.",
                [ab("round_start", [grant("strongest_ally", SEAL, "round")])]),
          power("star_hoshi_5", "Open the Book", "When an ally kills a unit, draw 1 (once a round).",
                [ab("ally_kills", [draw(1)], restriction={"per_round": 1})]),
          power("star_hoshi_6", "A Hundred Seals", "Round Start: Grant your allies Seal this round.",
                [ab("round_start", [grant("all_allies", SEAL, "round")])])],
         "base:hall_of_sealed_cards", ("base:item_padded_vest", "Padded Vest (+0|+3) on Hoshi"), "base:library_golem",
         ["base:sealing_apprentice", "base:binding_circle"],
         ("base:release_the_seal", "base:item_thrift_rune", "Your Release the Seals start with Thrift Rune (cost 1 less)"))

# ---------- Haru Kazemiya, Captain of the Class: Bonded ----------
BONDED = keyword("bonded", "Bonded", "When summoned, if you have a champion on board, it and I get +1|+1 (a Bond forms).",
                 [ab("on_summon", [perm("self", 1, 1), perm("ally_champions", 1, 1), counter("bonds", 1)],
                     conditions=[{"type": "champion_on_board"}])])
CARDS.extend([
    art(unit("transfer_student", "Transfer Student", 1, 1, 2, "", kw=[BONDED]), "sun", 30),
    art(unit("club_president", "Club President", 3, 2, 4, "When summoned: Grant your other allies +0|+1.", kw=[BONDED],
             abilities=[ab("on_summon", [perm("other_allies", 0, 1)])]), "banner", 30),
    art(spell("rooftop_promise", "Rooftop Promise", 2, "burst", "Grant an ally and your champions +1|+1.",
              [perm("chosen", 1, 1), perm("ally_champions", 1, 1)], "ally_unit"), "sun", 35),
    art(unit("rival_turned_friend", "Rival Turned Friend", 4, 4, 4, "", kw=[BONDED, "challenger"]), "blade", 25),
    art(spell("power_of_friendship", "Power of Friendship", 5, "slow", "Grant your allies +1|+1, and your champions another +1|+1.",
              [perm("all_allies", 1, 1), perm("ally_champions", 1, 1)]), "sun", 30),
    art(landmark("class_3b_homeroom", "Class 3-B Homeroom", 2, "Round Start: If you have 3 or more allies, grant your champions +1|+1.",
                 [ab("round_start", [perm("ally_champions", 1, 1)], conditions=[allies_at_least(3)])]), "banner", 35),
    art(spell("all_together_now", "All Together Now!", 4, "fast", "Grant your allies +1|+0 this round. Rally.",
              [temp("all_allies", 1, 0), {"op": "rally"}], champion_spell_of="base:haru"), "banner", 30),
])
EXTRA_ITEMS["haru"] = extra_items(("base:transfer_student", "Transfer Students"), ("base:rooftop_promise", "Rooftop Promises"),
                                  ("base:club_president", "Club Presidents"), ("base:rival_turned_friend", "Rivals Turned Friends"))
champion("haru", "Haru Kazemiya", "Captain of the Class", ACADEMY, "Class 3-B Rooftop",
         "Haru is not the strongest student at Hikari Academy, and he will tell you so before you ask. But when he shouts "
         "for his friends, every one of them comes running, and somehow that is always enough.",
         art(unit("haru", "Haru Kazemiya", 3, 3, 4, "When you summon an ally with Bonded, grant me +1|+1. Level up: 4 Bonds have formed.",
                  abilities=[ab("ally_summoned", [perm("self", 1, 1)], conditions=[has_kw(BONDED)])],
                  champion=True, level_up={"counter": "bonds", "at_least": 4, "into": "base:haru_2"}), "sun", 30),
         art(unit("haru_2", "Haru, Heart of the Class", 3, 4, 5, "When you summon an ally, grant it +1|+1 and a Bond forms. "
                  "Level up: 12 Bonds have formed.",
                  abilities=[ab("ally_summoned", [perm("event_unit", 1, 1), counter("bonds", 1)])],
                  champion=True, token=True, level_up={"counter": "bonds", "at_least": 12, "into": "base:haru_3"}), "sun", 30),
         art(unit("haru_3", "Haru, We Fight Together", 3, 6, 7, "When you summon an ally, grant it +1|+1 and me +1|+0. Round Start: "
                  "If you have 4 or more allies, grant your allies +1|+0 this round.",
                  abilities=[ab("ally_summoned", [perm("event_unit", 1, 1), perm("self", 1, 0)]),
                             ab("round_start", [temp("all_allies", 1, 0)], conditions=[allies_at_least(4)])],
                  champion=True, token=True), "sun", 30),
         deck({"base:haru": 2, "base:transfer_student": 3, "base:club_president": 3, "base:rooftop_promise": 3, "base:rival_turned_friend": 2,
               "base:class_3b_homeroom": 1, "base:all_together_now": 1}),
         power("relic_class_ribbon", "Class Ribbon", "Haru only. When you summon an ally with Bonded, grant it +0|+2.",
               [ab("ally_summoned", [perm("event_unit", 0, 2)], conditions=[has_kw(BONDED)])], rarity="epic"),
         [power("star_haru_1", "New Friend I", "Game Start: Create a Transfer Student in hand.", game_start_create("base:transfer_student")),
          power("star_haru_2", "Lunch Together", "When you summon an ally with Bonded, heal your Nexus 1.",
                [ab("ally_summoned", [heal("own_nexus", 1)], conditions=[has_kw(BONDED)])]),
          power("star_haru_3", "New Friend III", "Game Start: Create a Transfer Student and a Rooftop Promise in hand.",
                game_start_create("base:transfer_student", "base:rooftop_promise")),
          power("star_haru_4", "Class Photo", "Round Start: If you have 3 or more allies, grant your champions +1|+1.",
                [ab("round_start", [perm("ally_champions", 1, 1)], conditions=[allies_at_least(3)])]),
          power("star_haru_5", "Study Group", "When you summon an ally with Bonded, draw 1 (once a round).",
                [ab("ally_summoned", [draw(1)], conditions=[has_kw(BONDED)], restriction={"per_round": 1})]),
          power("star_haru_6", "Graduation Day", "Round Start: If you have 5 or more allies, grant your allies +1|+1.",
                [ab("round_start", [perm("all_allies", 1, 1)], conditions=[allies_at_least(5)])])],
         "base:power_of_friendship", ("base:item_padded_vest", "Padded Vest (+0|+3) on Haru"), "base:rival_turned_friend",
         ["base:transfer_student", "base:club_president"],
         ("base:rooftop_promise", "base:item_thrift_rune", "Your Rooftop Promises start with Thrift Rune (cost 1 less)"))

# ---------- Kaiden Hoshiro, Giant of Dawn: Light gauge ----------
LIGHT = lambda n=1: counter("light", n)
LIGHT_GAIN = [ab("spell_cast", [LIGHT()]), ab("ally_dies", [LIGHT()]), ab("ally_summoned", [LIGHT()], restriction={"per_round": 1})]


def grow(need, giant, extra=()):
    return ab("round_start", [LIGHT(-need), counter("giant_forms", 1), {"op": "transform", "target": "self", "card": giant}] + list(extra),
              conditions=[at_least("light", need)])


def shrink(back):
    return ab("round_end", [{"op": "transform", "target": "self", "card": back}])


CARDS.extend([
    art(unit("defence_force_cadet", "Defence Force Cadet", 1, 1, 2, "When I die, gain 1 Light.",
             abilities=[ab("on_death", [LIGHT()])]), "sun", 40),
    art(spell("light_signal", "Light Signal", 1, "burst", "Gain 1 Light. Draw 1.", [LIGHT(), draw(1)]), "sun", 45),
    art(spell("beam_of_dawn", "Beam of Dawn", 3, "fast", "Deal 3 to an enemy. Gain 1 Light.", [dmg("chosen", 3), LIGHT()], "enemy_unit"), "sun", 40),
    art(unit("patrol_mech", "Patrol Mech", 3, 3, 3, "When summoned: Gain 1 Light.", kw=["tough"],
             abilities=[ab("on_summon", [LIGHT()])]), "gear", 40),
    art(unit("dawn_vanguard", "Dawn Vanguard", 4, 4, 4, "When summoned: Gain 1 Light.", kw=["grudge"],
             abilities=[ab("on_summon", [LIGHT()])]), "banner", 40),
    art(landmark("dawn_observatory", "Dawn Observatory", 2, "Round End: Gain 1 Light.", [ab("round_end", [LIGHT()])]), "sun", 45),
    art(spell("transformation_device", "Transformation Device", 2, "burst", "Gain 2 Light. Grant your champions Barrier this round.",
              [LIGHT(2), grant("ally_champions", "barrier", "round")], champion_spell_of="base:kaiden"), "sun", 40),
    # the giant forms: Kaiden grows into one at Round Start and shrinks back at Round End
    art(unit("kaiden_giant", "Kaiden, Giant of Dawn", 4, 8, 8, "Round End: Shrink back into Kaiden. When you cast a spell, summon or an ally dies, "
             "gain 1 Light.", kw=["overwhelm"], abilities=LIGHT_GAIN + [shrink("base:kaiden")], champion=True, token=True), "sun", 40),
    art(unit("kaiden_2_giant", "Kaiden, Ascendant Giant", 4, 10, 10, "Round End: Shrink back into Kaiden. When you cast a spell, summon or "
             "an ally dies, gain 1 Light.", kw=["overwhelm", "lifesteal"], abilities=LIGHT_GAIN + [shrink("base:kaiden_2")],
             champion=True, token=True), "sun", 40),
    art(unit("kaiden_3_giant", "Kaiden, Everlasting Giant", 4, 12, 12, "Round End: Shrink back into Kaiden. When you cast a spell, summon or "
             "an ally dies, gain 1 Light.", kw=["overwhelm", "lifesteal", "titanic"], abilities=LIGHT_GAIN + [shrink("base:kaiden_3")],
             champion=True, token=True), "sun", 40),
])
EXTRA_ITEMS["kaiden"] = extra_items(("base:defence_force_cadet", "Defence Force Cadets"), ("base:beam_of_dawn", "Beams of Dawn"),
                                    ("base:patrol_mech", "Patrol Mechs"), ("base:dawn_vanguard", "Dawn Vanguards"))
GROW_TEXT = "When you cast a spell or an ally dies, gain 1 Light (and for your first summon each round). Round Start: If you have %d Light, spend it and grow into a %d|%d giant until Round End."
champion("kaiden", "Kaiden Hoshiro", "Giant of Dawn", ACADEMY, "The Dawn Gate",
         "Kaiden is a perfectly ordinary second-year who is late to class a lot. Nobody at Hikari Academy has worked out "
         "why he always vanishes just before the dawn-coloured giant appears over the city wall. Nobody except everybody.",
         art(unit("kaiden", "Kaiden Hoshiro", 4, 3, 5, "When summoned: Gain 1 Light. " + (GROW_TEXT % (2, 8, 8)) + " Level up: grow twice.",
                  abilities=LIGHT_GAIN + [ab("on_summon", [LIGHT()]), grow(2, "base:kaiden_giant")],
                  champion=True, level_up={"counter": "giant_forms", "at_least": 2, "into": "base:kaiden_2"}), "sun", 40),
         art(unit("kaiden_2", "Kaiden, Light Ascendant", 4, 5, 6, (GROW_TEXT % (2, 10, 10)) + " Level up: grow 4 times.",
                  abilities=LIGHT_GAIN + [grow(2, "base:kaiden_2_giant")],
                  champion=True, token=True, level_up={"counter": "giant_forms", "at_least": 4, "into": "base:kaiden_3"}), "sun", 40),
         art(unit("kaiden_3", "Kaiden, Dawn Everlasting", 4, 7, 8, (GROW_TEXT % (2, 12, 12)) + " When I grow, deal 2 to all enemies.",
                  abilities=LIGHT_GAIN + [grow(2, "base:kaiden_3_giant", [dmg("all_enemies", 2)])],
                  champion=True, token=True), "sun", 40),
         deck({"base:kaiden": 2, "base:defence_force_cadet": 3, "base:light_signal": 3, "base:beam_of_dawn": 2, "base:patrol_mech": 3,
               "base:dawn_observatory": 1, "base:transformation_device": 1}, duelist=2),
         power("relic_dawn_gate_crystal", "Dawn Gate Crystal", "Kaiden only. Game Start: Gain 2 Light.", [ab("game_start", [LIGHT(2)])],
               rarity="epic"),
         [power("star_kaiden_1", "Morning Bell I", "Game Start: Create a Defence Force Cadet in hand.",
                game_start_create("base:defence_force_cadet")),
          power("star_kaiden_2", "Inner Light", "Game Start: Gain 1 Light.", [ab("game_start", [LIGHT()])]),
          power("star_kaiden_3", "Morning Bell III", "Game Start: Create a Defence Force Cadet and a Light Signal in hand.",
                game_start_create("base:defence_force_cadet", "base:light_signal")),
          power("star_kaiden_4", "Sunrise Patrol", "Round Start: Gain 1 Light.", [ab("round_start", [LIGHT()])]),
          power("star_kaiden_5", "Burning Heart", "When you cast a spell, grant your champions +1|+0 this round.",
                [ab("spell_cast", [temp("ally_champions", 1, 0)])]),
          power("star_kaiden_6", "Eternal Dawn", "Round Start: Gain 1 Light and heal your Nexus 1.",
                [ab("round_start", [LIGHT(), heal("own_nexus", 1)])])],
         "base:dawn_vanguard", ("base:item_padded_vest", "Padded Vest (+0|+3) on Kaiden"), "base:dawn_observatory",
         ["base:defence_force_cadet", "base:light_signal"],
         ("base:beam_of_dawn", "base:item_thrift_rune", "Your Beams of Dawn start with Thrift Rune (cost 1 less)"))

NEW_IDS = {x["id"] for x in CARDS + POWERS + RELICS + DECKS + CHAMPS + CONSTS + KEYWORDS}


def to_pack(entries):
    text = json.dumps(entries)
    text = re.sub(r'"base:([a-z0-9_]+)"', lambda m: '"%s:%s"' % (PACK, m.group(1)) if "base:" + m.group(1) in NEW_IDS else m.group(0), text)
    return json.loads(text)


def write_fragment(kind, entries):
    os.makedirs(os.path.join(OUT, kind), exist_ok=True)
    path = os.path.join(OUT, kind, FRAGMENT)
    json.dump({"schema_version": 1, kind: to_pack(entries)}, open(path, "w"), indent=2, ensure_ascii=False)
    open(path, "a").write("\n")
    print(path, len(entries))


PACK_JSON = {"id": PACK, "name": "Worlds Beyond", "version": "1", "author": "Path of Champions",
             "description": "Champions from the edges of the world: star-born visitors of the Starfall, the samurai and shadow clans "
                            "of the Moonward Isles, and the young heroes of Hikari Academy. Original characters; card art from "
                            "public-domain museum collections.",
             "dependencies": ["base"]}

if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    with open(os.path.join(OUT, "pack.json"), "w") as f:
        json.dump(PACK_JSON, f, indent=2)
        f.write("\n")
    for kind, entries in [("cards", CARDS), ("powers", POWERS), ("relics", RELICS), ("decks", DECKS),
                          ("champions", CHAMPS), ("constellations", CONSTS), ("keywords", KEYWORDS)]:
        write_fragment(kind, entries)
