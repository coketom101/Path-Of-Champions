"""Expansion 1, batch 5 (content pack "expansion1"): two champions with new keywords that put units on the enemy's side
(design doc: Claude Doc "New champions and keywords", pipeline 3):
  Agathe Gloamwick (Hollowfen): Fickle units cross to whichever side has fewer units at Round Start. She gifts the enemy
    Fickle units, inflates their board, and welcomes everything that wanders back over.
  Dorrit Glasswright (Saltspire): Reflect casts a Vulnerable copy of a unit onto the enemy's board. When that Reflection
    dies, the original takes its stats and Dorrit draws. Every Reflection is a gift the enemy can use until you break it.
Engine: Combat.switch_side/_fickle_drift/reflect/_shatter; summon "side"; op reflect; target enemy_reflections; triggers
ally_joins and reflection_shatters. Writes its own fragment files content/packs/expansion1/<kind>/expansion1_batch5.json.
The JSON is the source of truth after tuning."""
import json
import os
import re
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from roster_batch5 import unit, spell, ab, power, counter, perm, art  # noqa: E402
from roster_batch7 import landmark, grant, heal, draw, dmg  # noqa: E402

PACK = "expansion1"
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "content", "packs", PACK)
FRAGMENT = "expansion1_batch5.json"
CARDS, POWERS, RELICS, DECKS, CHAMPS, CONSTS, ITEMS = [], [], [], [], [], [], []
# Starting-deck items from champion levels 3, 7, 11 and 24 (the power pass's pattern).
EXTRA_ITEMS = {
    "agathe": [("base:marsh_lantern", "base:item_padded_vest", "Your Marsh Lanterns start with Padded Vest (+0|+3)"),
               ("base:bolt", "base:item_thrift_rune", "Your Cinder Bolts start with Thrift Rune (cost 1 less)"),
               ("base:duelist", "base:item_ward_charm", "Your Thorn Duelists start with Ward Charm (Barrier)"),
               ("base:wisp_herder", "base:item_giants_pulse", "Your Wisp Herders start with Giant's Pulse (+3|+3 and Regeneration)")],
    "dorrit": [("base:silvered_footman", "base:item_padded_vest", "Your Silvered Footmen start with Padded Vest (+0|+3)"),
               ("base:bolt", "base:item_thrift_rune", "Your Cinder Bolts start with Thrift Rune (cost 1 less)"),
               ("base:duelist", "base:item_ward_charm", "Your Thorn Duelists start with Ward Charm (Barrier)"),
               ("base:looking_glass_lancer", "base:item_giants_pulse", "Your Looking-Glass Lancers start with Giant's Pulse (+3|+3 and Regeneration)")],
}
# Champion search profile (playstyle, themes, difficulty).
PROFILE = {"agathe": ("tempo", ["swarm", "engine"], "expert"), "dorrit": ("midrange", ["growth", "removal"], "intermediate")}

JOINED = lambda n: {"counter": "units_joined", "at_least": n}
SHATTERED = lambda n: {"counter": "reflections_shattered", "at_least": n}
SELF_EVENT = {"type": "not", "condition": {"type": "event_is_other"}}
ENEMY_MORE = lambda n: {"type": "compare", "left": {"count": "enemies"}, "op": ">=", "right": {"add": [{"count": "allies"}, n]}}


def summon(card, n=1, side="own"):
    e = {"op": "summon", "card": card, "count": n}
    if side != "own":
        e["side"] = side
    return e


def reflect(target="self"):
    return {"op": "reflect", "target": target}


def champion(key, name, title2, region, homeland, desc, card1, card2, starter, relic, stars, level5_card, star4_item, star5_card,
             support, level20):
    """The usual champion package (batches 5-7) with all six star powers (one-star replaced by three-star)."""
    cid = "base:champ_" + key
    CARDS.extend([card1, card2])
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
    CHAMPS.append({"id": cid, "name": name, "card": card1["id"], "region": region, "homeland": homeland, "description": desc,
                   "playstyle": PROFILE[key][0], "themes": PROFILE[key][1], "difficulty": PROFILE[key][2],
                   "starter_deck": "base:starter_" + key, "progression": "base:default_levels",
                   "signature_relic": relic["id"], "unlock": {"adventures_won": 2}, "support_cards": support,
                   "level_rewards": [
                       {"level": 3, "reward": {"items": [{"card": EXTRA_ITEMS[key][0][0], "item": EXTRA_ITEMS[key][0][1]}]}, "text": EXTRA_ITEMS[key][0][2]},
                       {"level": 5, "reward": {"cards": [level5_card]}, "text": "Add a %s to the starting deck" % name_of(level5_card)},
                       {"level": 9, "reward": {"relics": [relic["id"]]}, "text": "Unlock the %s relic" % relic["name"]},
                       {"level": 13, "reward": {"items": [{"card": card1["id"], "item": "base:item_champions_crest"}]},
                        "text": "Your champion cards start with Champion's Crest (+1|+1 and Tough)"},
                       {"level": 7, "reward": {"items": [{"card": EXTRA_ITEMS[key][1][0], "item": EXTRA_ITEMS[key][1][1]}]}, "text": EXTRA_ITEMS[key][1][2]},
                       {"level": 11, "reward": {"items": [{"card": EXTRA_ITEMS[key][2][0], "item": EXTRA_ITEMS[key][2][1]}]}, "text": EXTRA_ITEMS[key][2][2]},
                       {"level": 20, "reward": {"items": [{"card": l20_card, "item": l20_item}]}, "text": l20_text},
                       {"level": 24, "reward": {"items": [{"card": EXTRA_ITEMS[key][3][0], "item": EXTRA_ITEMS[key][3][1]}]}, "text": EXTRA_ITEMS[key][3][2]}]})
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



# ---------- Agathe Gloamwick (Hollowfen, Wickmere): Fickle ----------
LANTERN, MITE, WISP = "base:marsh_lantern", "base:bog_mite", "base:fen_wisp"
WELCOME = lambda p, h: ab("ally_joins", [perm("event_unit", p, h)])
CARDS.extend([
    art(unit("marsh_lantern", "Marsh Lantern", 2, 2, 3, "When summoned: Grant the enemy's weakest unit Fickle.",
             abilities=[ab("on_summon", [grant("weakest_enemy", "fickle")])]), "lantern", 95),
    art(unit("bog_mite", "Bog Mite", 1, 1, 1, "", kw=["fickle", "vulnerable"], token=True), "claw", 100),
    art(unit("fen_wisp", "Fen Wisp", 2, 2, 2, "", kw=["fickle"], token=True), "lantern", 170),
    art(spell("bog_gift", "Bog Gift", 1, "burst", "Summon two Bog Mites on the enemy's side (1|1 Fickle Vulnerable).",
              [summon(MITE, 2, "enemy")]), "claw", 100),
    art(spell("wisp_procession", "Wisp Procession", 4, "slow", "Summon three Fen Wisps (2|2 Fickle) on the side with fewer units.",
              [summon(WISP, 3, "fewer")]), "lantern", 170),
    art(unit("wisp_herder", "Wisp Herder", 3, 2, 3, "When a unit crosses over to your side, draw 1 (once a round).",
             abilities=[ab("ally_joins", [draw(1)], restriction={"per_round": 1})]), "lantern", 120),
    art(spell("whispered_promise", "Whispered Promise", 2, "burst", "Grant an enemy unit Fickle. Draw 1.",
              [grant("chosen", "fickle"), draw(1)], "enemy_unit"), "eye", 270),
])
champion("agathe", "Agathe Gloamwick", "Lantern-Keeper", "Hollowfen", "Wickmere",
         "Agathe hangs lanterns over the marsh paths, and whatever follows the light ends up at her door. Soldiers, wisps, "
         "the odd lost goat: she has never asked anyone to change sides. They just do.",
         art(unit("agathe", "Agathe Gloamwick", 3, 3, 4, "Your Fickle units never leave you. When summoned: Summon two Bog Mites on "
                  "the enemy's side. When a unit crosses over to your side, grant it +2|+2. Level up: 3 units crossed over to you.",
                  abilities=[ab("on_summon", [summon(MITE, 2, "enemy")]), WELCOME(2, 2)],
                  champion=True, fickle_anchor=True, level_up=dict(JOINED(3), into="base:agathe_2")), "lantern", 95),
         art(unit("agathe_2", "Agathe, Light Across the Fen", 3, 5, 5, "Your Fickle units never leave you. Round Start: Grant the "
                  "enemy's weakest unit Fickle and summon a Bog Mite on their side. When a unit crosses over to your side, grant it "
                  "+3|+3. Level up: 8 units crossed over to you.",
                  abilities=[ab("round_start", [grant("weakest_enemy", "fickle"), summon(MITE, 1, "enemy")]), WELCOME(3, 3)],
                  champion=True, token=True, fickle_anchor=True, level_up=dict(JOINED(8), into="base:agathe_3")), "lantern", 95),
         {"base:agathe": 2, "base:marsh_lantern": 3, "base:bog_gift": 3, "base:wisp_procession": 2, "base:wisp_herder": 2,
          "base:whispered_promise": 3, "base:recruit": 3, "base:shieldbearer": 3, "base:duelist": 3, "base:troll": 2, "base:bolt": 3},
         power("relic_wickmere_lamp", "Wickmere Lamp", "Agathe only. Round Start: If the enemy has more units than you, draw 1 and "
               "grant their weakest unit Fickle.",
               [ab("round_start", [draw(1), grant("weakest_enemy", "fickle")], conditions=[ENEMY_MORE(1)])], rarity="epic"),
         [power("star_agathe_1", "Open Door I", "Game Start: Create a Marsh Lantern in hand.",
                [ab("game_start", [{"op": "create", "card": LANTERN}])]),
          power("star_agathe_2", "Hearth Light", "When a unit crosses over to your side, heal your Nexus 1.",
                [ab("ally_joins", [heal("own_nexus", 1)])]),
          power("star_agathe_3", "Open Door III", "Game Start: Create a Marsh Lantern and a Bog Gift in hand.",
                [ab("game_start", [{"op": "create", "card": LANTERN}, {"op": "create", "card": "base:bog_gift"}])]),
          power("star_agathe_4", "Warm Welcome", "The first time a unit crosses over to your side each round, draw 1.",
                [ab("ally_joins", [draw(1)], restriction={"per_round": 1})]),
          power("star_agathe_5", "Wandering Eye", "Round Start: Grant the enemy's strongest unit Fickle.",
                [ab("round_start", [grant("strongest_enemy", "fickle")])]),
          power("star_agathe_6", "The Long Procession", "Round Start: If the enemy has 3 or more units more than you, take their weakest unit.",
                [ab("round_start", [{"op": "steal_unit", "target": "weakest_enemy"}], conditions=[ENEMY_MORE(3)])])],
         "base:wisp_herder", ("base:item_padded_vest", "Padded Vest (+0|+3) on Agathe"), "base:wisp_procession",
         ["base:marsh_lantern", "base:bog_gift"],
         ("base:whispered_promise", "base:item_thrift_rune", "Your Whispered Promises start with Thrift Rune (cost 1 less)"))

# ---------- Dorrit Glasswright (Saltspire, Glassmouth): Reflect ----------
GROW_ON_SHATTER = ab("reflection_shatters", [perm("self", 1, 1)])
CARDS.extend([
    art(unit("silvered_footman", "Silvered Footman", 2, 3, 2, "", kw=["reflect"]), "mirror", 200),
    art(unit("mirror_polisher", "Mirror Polisher", 1, 1, 2, "When one of your Reflections shatters, grant me +1|+1.",
             abilities=[GROW_ON_SHATTER]), "mirror", 210),
    art(spell("glass_gaze", "Glass Gaze", 1, "burst", "An ally casts its Reflection onto the enemy's board.",
              [reflect("chosen")], "ally_unit"), "eye", 200),
    art(spell("shatterpoint", "Shatterpoint", 3, "fast", "Deal 3 to each of your Reflections.",
              [dmg("enemy_reflections", 3)]), "mirror", 190),
    art(unit("looking_glass_lancer", "Looking-Glass Lancer", 5, 4, 4, "", kw=["reflect", "challenger"]), "blade", 200),
    art(landmark("hall_of_mirrors", "Hall of Mirrors", 2, "Round End: Deal 1 to each of your Reflections.",
                 [ab("round_end", [dmg("enemy_reflections", 1)])]), "mirror", 220),
])
champion("dorrit", "Dorrit Glasswright", "Mirror-Maker", "Saltspire", "Glassmouth",
         "Dorrit blows glass from the white sand of Glassmouth, and every pane she sells shows a little more than it should. "
         "Her enemies find their own ranks full of strangers wearing her friends' faces. Breaking them is the whole point.",
         art(unit("dorrit", "Dorrit Glasswright", 3, 2, 3, "When one of your Reflections shatters, grant me +1|+1. "
                  "Level up: 3 of your Reflections shattered.",
                  kw=["reflect"], abilities=[GROW_ON_SHATTER],
                  champion=True, level_up=dict(SHATTERED(3), into="base:dorrit_2")), "mirror", 200),
         art(unit("dorrit_2", "Dorrit, Hall of Glass", 3, 4, 5, "Round Start: Your weakest ally casts its Reflection. "
                  "When one of your Reflections shatters, deal 1 to the enemy Nexus. Level up: 8 of your Reflections shattered.",
                  abilities=[ab("round_start", [reflect("weakest_ally")]), ab("reflection_shatters", [dmg("enemy_nexus", 1)])],
                  champion=True, token=True, level_up=dict(SHATTERED(8), into="base:dorrit_3")), "mirror", 200),
         {"base:dorrit": 2, "base:silvered_footman": 3, "base:mirror_polisher": 3, "base:glass_gaze": 2, "base:shatterpoint": 2,
          "base:looking_glass_lancer": 2, "base:hall_of_mirrors": 1, "base:recruit": 3, "base:shieldbearer": 2, "base:duelist": 3,
          "base:troll": 2, "base:bolt": 3},
         power("relic_cracked_hand_mirror", "Cracked Hand Mirror", "Dorrit only. When one of your Reflections shatters, deal 1 to the enemy Nexus.",
               [ab("reflection_shatters", [dmg("enemy_nexus", 1)])], rarity="epic"),
         [power("star_dorrit_1", "First Glint I", "Game Start: Create a Silvered Footman in hand.",
                [ab("game_start", [{"op": "create", "card": "base:silvered_footman"}])]),
          power("star_dorrit_2", "Cold Glass", "When one of your Reflections shatters, heal your Nexus 2.",
                [ab("reflection_shatters", [heal("own_nexus", 2)])]),
          power("star_dorrit_3", "First Glint III", "Game Start: Create a Silvered Footman and a Glass Gaze in hand.",
                [ab("game_start", [{"op": "create", "card": "base:silvered_footman"}, {"op": "create", "card": "base:glass_gaze"}])]),
          power("star_dorrit_4", "Splinters", "When one of your Reflections shatters, deal 1 to a random enemy.",
                [ab("reflection_shatters", [dmg("random_enemy", 1)])]),
          power("star_dorrit_5", "Hairline Cracks", "Round Start: Deal 1 to each of your Reflections.",
                [ab("round_start", [dmg("enemy_reflections", 1)])]),
          power("star_dorrit_6", "Endless Hall", "When one of your Reflections shatters, the ally it showed casts a new one (once a round).",
                [ab("reflection_shatters", [reflect("event_unit")], restriction={"per_round": 1})])],
         "base:looking_glass_lancer", ("base:item_padded_vest", "Padded Vest (+0|+3) on Dorrit"), "base:shatterpoint",
         ["base:silvered_footman", "base:glass_gaze"],
         ("base:glass_gaze", "base:item_thrift_rune", "Your Glass Gazes start with Thrift Rune (cost 1 less)"))

# Final forms (second level-ups).
CARDS.extend([
    art(unit("agathe_3", "Agathe, Beacon of the Lost", 3, 6, 7, "Your Fickle units never leave you. Round Start: Grant the enemy's weakest and "
             "strongest units Fickle and summon a Bog Mite on their side. When a unit crosses over to your side, grant it +3|+3 and draw 1 (once a round).",
             abilities=[ab("round_start", [grant("weakest_enemy", "fickle"), grant("strongest_enemy", "fickle"),
                                           summon(MITE, 1, "enemy")]), WELCOME(3, 3),
                        ab("ally_joins", [draw(1)], restriction={"per_round": 1})],
             champion=True, token=True, fickle_anchor=True), "lantern", 95),
    art(unit("dorrit_3", "Dorrit, the Unbroken Pane", 3, 6, 7, "Your Reflections are cast as 1|1 but still pay out full stats. "
             "Round Start: Your weakest ally casts its Reflection. When one of your Reflections shatters, deal 1 to the enemy Nexus.",
             abilities=[ab("champion_levels_up", [{"op": "add_counter", "counter": "small_reflections", "amount": 1}],
                           conditions=[SELF_EVENT], restriction={"per_game": 1}),
                        ab("round_start", [reflect("weakest_ally")]), ab("reflection_shatters", [dmg("enemy_nexus", 1)])],
             champion=True, token=True), "mirror", 200),
])

NEW_IDS = {x["id"] for x in CARDS + POWERS + RELICS + DECKS + CHAMPS + CONSTS + ITEMS}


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


if __name__ == "__main__":
    for kind, entries in [("cards", CARDS), ("powers", POWERS), ("relics", RELICS), ("decks", DECKS),
                          ("champions", CHAMPS), ("constellations", CONSTS)]:
        write_fragment(kind, entries)
