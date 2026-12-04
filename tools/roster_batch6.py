"""Roster batch 6 source: archetype expansion, batch 2. Four new champions in archetypes the roster did not have
in this shape, designed fresh (original names, numbers, text and looks; no card is a port of any existing game's card):
  Hollis Cairnwright (Cairnmoor): landmark builder. Every landmark played makes the board stronger.
  Vesna Charwick (Smoulderdeep): discard for power. Each discarded card burns the weakest enemy.
  Caius Prismhand (Prismhold): spell copying. Cast spells come back to hand as copies (copy_to_hand).
  Tibbet Moorwhistle (Burrowmere): swarm tokens. Calls Thistlings and makes the whole crowd hit harder.
Writes its own fragment files (content/base/<kind>/expansion_batch2.json) and adds the champions and cards to every
adventure. Kept as a reference; the JSON wins after tuning (delete the fragment files and re-run to rebuild)."""
import json
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from roster_batch5 import unit, spell, ab, power, counter, perm, temp, art  # noqa: E402

B = "content/base/"
FRAGMENT = "expansion_batch2.json"

CARDS, POWERS, RELICS, DECKS, CHAMPS, CONSTS = [], [], [], [], [], []


def landmark(id, name, cost, text, abilities, countdown=None, **extra):
    c = {"id": "base:" + id, "name": name, "type": "landmark", "cost": cost, "text": text, "abilities": abilities}
    if countdown:
        c["countdown"] = countdown
    c.update(extra)
    return c


def champion(key, name, title2, region, desc, card1, card2, starter, relic, stars, level5_card, star5_card, bonus, support):
    cid = "base:champ_" + key
    CARDS.extend([card1, card2])
    assert sum(starter.values()) == 25, (key, sum(starter.values()))
    DECKS.append({"id": "base:starter_" + key, "name": "%s (starter)" % title2, "champion": card1["id"], "format": "starter", "cards": starter})
    relic["champion"] = cid
    RELICS.append(relic)
    for s in stars:
        s["kind"] = "star_power"
        s["champion"] = cid
        POWERS.append(s)
    name_of = lambda cid_: next(c["name"] for c in CARDS if c["id"] == cid_)
    CHAMPS.append({"id": cid, "name": name, "card": card1["id"], "region": region, "description": desc,
                   "starter_deck": "base:starter_" + key, "progression": "base:default_levels",
                   "signature_relic": relic["id"], "unlock": {}, "support_cards": support,
                   "level_rewards": [
                       {"level": 5, "reward": {"cards": [level5_card]}, "text": "Add a %s to the starting deck" % name_of(level5_card)},
                       {"level": 9, "reward": {"relics": [relic["id"]]}, "text": "Unlock the %s relic" % relic["name"]},
                       {"level": 13, "reward": {"items": [{"card": card1["id"], "item": "base:item_champions_crest"}]},
                        "text": "Your champion cards start with Champion's Crest (+1|+1 and Tough)"}]})
    s1, s3, s6 = stars
    nodes = [
        {"id": "s1", "name": "1 Star: " + s1["name"], "kind": "star", "star": 1, "x": 0, "y": 1, "requires": [], "cost": {"fragments": 10}, "effect": {"powers": [s1["id"]]}},
        {"id": "s2", "name": "2 Stars", "kind": "star", "star": 2, "x": 1, "y": 1, "requires": ["s1"], "cost": {"fragments": 25}, "effect": {"max_nexus": 2}},
        {"id": "s3", "name": "3 Stars: " + s3["name"], "kind": "star", "star": 3, "x": 2, "y": 1, "requires": ["s2"], "cost": {"fragments": 50, "star_crystals": 1}, "effect": {"powers": [s3["id"]]}, "replaces": "s1"},
        {"id": "s4", "name": "4 Stars", "kind": "star", "star": 4, "x": 3, "y": 1, "requires": ["s3"], "cost": {"fragments": 80, "star_crystals": 2}, "effect": {"start_gold": 10}},
        {"id": "s5", "name": "5 Stars", "kind": "star", "star": 5, "x": 4, "y": 1, "requires": ["s4"], "cost": {"fragments": 120, "star_crystals": 3}, "effect": {"cards": [star5_card]}},
        {"id": "s6", "name": "6 Stars: " + s6["name"], "kind": "star", "star": 6, "x": 5, "y": 1, "requires": ["s5"], "cost": {"fragments": 200, "nova_crystals": 1}, "effect": {"powers": [s6["id"]]}},
        {"id": "b_blessing", "name": "Blessing Star", "kind": "bonus", "x": 1, "y": 0, "requires": ["s2"], "cost": {"gemstones": 40}, "effect": {"max_nexus": 2}},
        {"id": "b_bounty", "name": "Bounty Star", "kind": "bonus", "x": 2, "y": 2, "requires": ["s3"], "cost": {"gemstones": 60}, "effect": {"start_gold": 15}},
        {"id": "b_discovery", "name": "Discovery Star", "kind": "bonus", "x": 3, "y": 0, "requires": ["s4"], "cost": {"gemstones": 80}, "effect": {"heal_bonus": 2}},
        {"id": "b_wonder", "name": "Wonder Star", "kind": "bonus", "x": 4, "y": 2, "requires": ["s5"], "cost": {"gemstones": 100}, "effect": {"powers": [bonus]}},
        {"id": "b_legends", "name": "Legend Star", "kind": "bonus", "x": 5, "y": 0, "requires": ["s6"], "cost": {"gemstones": 150}, "effect": {"max_nexus": 3}},
    ]
    CONSTS.append({"id": "base:const_" + key, "name": title2 + " Path", "champion": cid, "default": True, "nodes": nodes})


def at_least(count, n):
    return [{"type": "compare", "left": {"count": count}, "op": ">=", "right": n}]


IS_LANDMARK = [{"type": "event_card_type", "card_type": "landmark"}]

# ---------- Hollis Cairnwright (Cairnmoor): landmarks that make the board stronger ----------
CORNER = "cornerstones"
CARDS.extend([
    art(landmark("waymarker_stone", "Waymarker Stone", 1, "Countdown 1: Draw 1.",
                 [ab("on_countdown", [{"op": "draw", "amount": 1}])], countdown=1), "sun", 95),
    art(unit("masons_apprentice", "Mason's Apprentice", 1, 1, 2, "When summoned: If you have a landmark, grant me +2|+1.",
             abilities=[ab("on_summon", [perm("self", 2, 1)], conditions=at_least("landmarks", 1))]), "anvil", 90),
    art(unit("scaffold_crew", "Scaffold Crew", 3, 3, 3, "When summoned: Create a Waymarker Stone in hand.",
             abilities=[ab("on_summon", [{"op": "create", "card": "base:waymarker_stone"}])]), "anvil", 100),
    art(spell("foundation_rite", "Foundation Rite", 2, "burst", "Grant an ally +1|+1 for each landmark you have.",
              [{"op": "buff", "target": "chosen", "power": {"count": "landmarks"}, "health": {"count": "landmarks"}, "duration": "permanent"}],
              "ally_unit"), "sun", 85),
    art(landmark("beacon_spire", "Beacon Spire", 2, "Round End: Deal 1 to the enemy Nexus.",
                 [ab("round_end", [{"op": "damage", "target": "enemy_nexus", "amount": 1}])]), "sun", 70),
])
champion("hollis", "Hollis Cairnwright", "Cairnwright", "Cairnmoor",
         "A mason who never finished an apprenticeship and never stopped building. Wherever Hollis sets a stone, the moor remembers the road.",
         art(unit("hollis", "Hollis Cairnwright", 3, 3, 4,
                  "When summoned: Create a Waymarker Stone in hand. When you play a landmark, grant me +1|+1 and add 1 Cornerstone. Level up: 3 Cornerstones.",
                  abilities=[ab("on_summon", [{"op": "create", "card": "base:waymarker_stone"}]),
                             ab("card_played", [perm("self", 1, 1), counter(CORNER)], conditions=IS_LANDMARK)],
                  champion=True, level_up={"counter": CORNER, "at_least": 3, "into": "base:hollis_2"}), "anvil", 95),
         art(unit("hollis_2", "Hollis, Keeper of Cairns", 3, 4, 5,
                  "When you play a landmark, grant all allies +1|+1. Round End: Deal 1 to the enemy Nexus for each landmark you have.",
                  kw=["tough"],
                  abilities=[ab("card_played", [perm("all_allies", 1, 1)], conditions=IS_LANDMARK),
                             ab("round_end", [{"op": "damage", "target": "enemy_nexus", "amount": {"count": "landmarks"}}], conditions=at_least("landmarks", 1))],
                  champion=True, token=True), "anvil", 95),
         {"base:hollis": 2, "base:waymarker_stone": 3, "base:masons_apprentice": 3, "base:scaffold_crew": 3, "base:foundation_rite": 2,
          "base:beacon_spire": 2, "base:archive": 2, "base:acolyte": 2, "base:war_drum": 2, "base:brute": 2, "base:ash_guard": 2},
         power("relic_cornerstone_chisel", "Cornerstone Chisel", "Hollis only. Game Start: Add 1 Cornerstone and create a Waymarker Stone in hand.",
               [ab("game_start", [counter(CORNER), {"op": "create", "card": "base:waymarker_stone"}])], rarity="epic"),
         [power("star_hollis_1", "Laid Foundations I", "Game Start: Create a Waymarker Stone in hand.",
                [ab("game_start", [{"op": "create", "card": "base:waymarker_stone"}])]),
          power("star_hollis_3", "Laid Foundations III", "Game Start: Create a Waymarker Stone in hand. When you play a landmark, heal your Nexus 1.",
                [ab("game_start", [{"op": "create", "card": "base:waymarker_stone"}]),
                 ab("card_played", [{"op": "heal", "target": "own_nexus", "amount": 1}], conditions=IS_LANDMARK)]),
          power("star_hollis_6", "City of Stone", "Round End: If you have 3 or more landmarks, grant all allies +1|+1.",
                [ab("round_end", [perm("all_allies", 1, 1)], conditions=at_least("landmarks", 3))])],
         "base:beacon_spire", "base:foundation_rite", "base:power_deep_roots", ["base:masons_apprentice", "base:scaffold_crew"])

# ---------- Vesna Charwick (Smoulderdeep): every discarded card feeds the fire ----------
DISCARDED = "cards_discarded"  # built-in counter
CARDS.extend([
    art(spell("burn_the_notes", "Burn the Notes", 1, "fast", "Discard your cheapest card to deal 3 to a unit.",
              [{"op": "sequence", "conditions": at_least("hand", 1),
                "effects": [{"op": "discard", "amount": 1, "pick": "cheapest"}, {"op": "damage", "target": "chosen", "amount": 3}]}],
              "any_unit"), "flame", 15),
    art(unit("ashreader", "Ashreader", 2, 2, 2, "When summoned: Discard your cheapest card to grant me +2|+1.",
             abilities=[ab("on_summon", [{"op": "discard", "amount": 1, "pick": "cheapest"}, perm("self", 2, 1)], conditions=at_least("hand", 1))]), "flame", 20),
    art(spell("kindled_script", "Kindled Script", 3, "slow",
              "Deal 1 to all enemies, plus 1 for every 3 cards you have discarded this battle (at most 3).",
              [{"op": "damage", "target": "all_enemies", "amount": {"min": [3, {"add": [1, {"div": [{"counter": DISCARDED}, 3]}]}]}}]), "spiral", 10),
    art(unit("cinder_hound", "Cinder Hound", 3, 2, 3, "When summoned: Grant me +1|+0 for each card you have discarded this battle (at most +4).",
             abilities=[ab("on_summon", [perm("self", {"min": [4, {"counter": DISCARDED}]}, 0)])]), "claw", 25),
    art(spell("feed_the_flame", "Feed the Flame", 0, "burst", "Discard your cheapest other card to refill 2 mana.",
              [{"op": "sequence", "conditions": at_least("hand", 1),
                "effects": [{"op": "discard", "amount": 1, "pick": "cheapest"}, {"op": "refill_mana", "amount": 2}]}]), "flame", 30),
])
champion("vesna", "Vesna Charwick", "Charwick", "Smoulderdeep",
         "A scholar of the deep kilns who learned more from what burned than from what survived. Every page Vesna lets go becomes a spark.",
         art(unit("vesna", "Vesna Charwick", 2, 3, 3,
                  "When you discard a card, deal 1 to the weakest enemy. Level up: you have discarded 5 cards.",
                  abilities=[ab("card_discarded", [{"op": "damage", "target": "weakest_enemy", "amount": 1}])],
                  champion=True, level_up={"counter": DISCARDED, "at_least": 5, "into": "base:vesna_2"}), "flame", 18),
         art(unit("vesna_2", "Vesna, Kindled Voice", 2, 5, 4,
                  "When you discard a card, deal 2 to the weakest enemy. Round Start: Discard your cheapest card, then draw 1.",
                  abilities=[ab("card_discarded", [{"op": "damage", "target": "weakest_enemy", "amount": 2}]),
                             ab("round_start", [{"op": "discard", "amount": 1, "pick": "cheapest"}, {"op": "draw", "amount": 1}], conditions=at_least("hand", 1))],
                  champion=True, token=True), "flame", 18),
         {"base:vesna": 2, "base:burn_the_notes": 3, "base:ashreader": 3, "base:kindled_script": 2, "base:cinder_hound": 3,
          "base:feed_the_flame": 2, "base:rummage": 3, "base:ash_scrounger": 3, "base:rubble_golem": 2, "base:bolt": 2},
         power("relic_smouldering_quill", "Smouldering Quill", "Vesna only. The first time each round you discard a card, draw 1.",
               [ab("card_discarded", [{"op": "draw", "amount": 1}], restriction={"per_round": 1})], rarity="epic"),
         [power("star_vesna_1", "Ashen Margins I", "Game Start: Create a Burn the Notes in hand.",
                [ab("game_start", [{"op": "create", "card": "base:burn_the_notes"}])]),
          power("star_vesna_3", "Ashen Margins III", "Game Start: Create a Burn the Notes in hand. When you discard a card, deal 1 to the enemy Nexus. Once per round.",
                [ab("game_start", [{"op": "create", "card": "base:burn_the_notes"}]),
                 ab("card_discarded", [{"op": "damage", "target": "enemy_nexus", "amount": 1}], restriction={"per_round": 1})]),
          power("star_vesna_6", "Nothing Wasted", "Round Start: Discard your cheapest card, then draw 2.",
                [ab("round_start", [{"op": "discard", "amount": 1, "pick": "cheapest"}, {"op": "draw", "amount": 2}], conditions=at_least("hand", 1))])],
         "base:kindled_script", "base:cinder_hound", "base:power_kindling", ["base:ashreader", "base:cinder_hound"])

# ---------- Caius Prismhand (Prismhold): spells that come back as copies ----------
REFRACT = "refractions"
IS_SPELL = [{"type": "event_card_type", "card_type": "spell"}]
CARDS.extend([
    art(spell("glint_dart", "Glint Dart", 1, "burst", "Deal 1 to a unit and 1 to the enemy Nexus.",
              [{"op": "damage", "target": "chosen", "amount": 1}, {"op": "damage", "target": "enemy_nexus", "amount": 1}], "any_unit"), "mirror", 190),
    art(unit("lens_adept", "Lens Adept", 2, 2, 3, "When summoned: Create a Glint Dart in hand.",
             abilities=[ab("on_summon", [{"op": "create", "card": "base:glint_dart"}])]), "mirror", 200),
    art(unit("glassblower", "Glassblower", 4, 3, 4, "When you cast a spell, create a copy of it in hand. Once per battle.",
             abilities=[ab("spell_cast", [{"op": "copy_to_hand"}], restriction={"per_game": 1})]), "mirror", 180),
    art(spell("shatterlight", "Shatterlight", 4, "slow", "Deal 1 to all enemies and 2 to the enemy Nexus.",
              [{"op": "damage", "target": "all_enemies", "amount": 1}, {"op": "damage", "target": "enemy_nexus", "amount": 2}]), "mirror", 210),
    art(spell("facet_ward", "Facet Ward", 2, "burst", "Grant an ally Barrier and +1|+0 this round.",
              [{"op": "grant_keyword", "target": "chosen", "keyword": "barrier", "duration": "round"}, temp("chosen", 1, 0)], "ally_unit"), "mirror", 170),
])
champion("caius", "Caius Prismhand", "Prismhand", "Prismhold",
         "A glass-cutter from a city of mirrored towers, who found that a spell spoken through a perfect lens never quite ends.",
         art(unit("caius", "Caius Prismhand", 3, 3, 3,
                  "When you cast a spell, create a copy of it in hand and add 1 Refraction. Once per round. Level up: 3 Refractions.",
                  abilities=[ab("spell_cast", [{"op": "copy_to_hand"}, counter(REFRACT)], restriction={"per_round": 1})],
                  champion=True, level_up={"counter": REFRACT, "at_least": 3, "into": "base:caius_2"}), "mirror", 195),
         art(unit("caius_2", "Caius, the Thousand Panes", 3, 3, 4,
                  "When you cast a spell, create a copy of it in hand that costs 1 less. Twice per round.",
                  abilities=[ab("spell_cast", [{"op": "copy_to_hand", "amount": 1}, counter(REFRACT)], restriction={"per_round": 2})],
                  champion=True, token=True), "mirror", 195),
         {"base:caius": 2, "base:glint_dart": 3, "base:lens_adept": 3, "base:glassblower": 2, "base:shatterlight": 2,
          "base:facet_ward": 2, "base:chant_of_echoes": 2, "base:gear_sprite": 3, "base:bolt": 2, "base:study": 2, "base:spark": 2},
         power("relic_faceted_lens", "Faceted Lens", "Caius only. Game Start: Add 1 Refraction and create a Glint Dart in hand.",
               [ab("game_start", [counter(REFRACT), {"op": "create", "card": "base:glint_dart"}])], rarity="epic"),
         [power("star_caius_1", "Clear Facets I", "Game Start: Create a Glint Dart in hand.",
                [ab("game_start", [{"op": "create", "card": "base:glint_dart"}])]),
          power("star_caius_3", "Clear Facets III", "Game Start: Create 2 Glint Darts in hand.",
                [ab("game_start", [{"op": "create", "card": "base:glint_dart", "count": 2}])]),
          power("star_caius_6", "Endless Reflection", "The first spell you cast each round: create a copy of it in hand that costs 1 less.",
                [ab("spell_cast", [{"op": "copy_to_hand", "amount": 1}], restriction={"per_round": 1})])],
         "base:shatterlight", "base:glassblower", "base:power_quick_study", ["base:lens_adept", "base:glassblower"])

# ---------- Tibbet Moorwhistle (Burrowmere): a crowd of Thistlings ----------
CALLED = "thistlings_called"


def call(n=1):
    return [{"op": "summon", "card": "base:thistling", "count": n}, counter(CALLED, n)]


CARDS.extend([
    art(unit("thistling", "Thistling", 1, 1, 1, subtypes=["thistling"], token=True), "moon", 110),
    art(unit("burrow_scout", "Burrow Scout", 1, 1, 1, "When summoned: Summon a Thistling.",
             abilities=[ab("on_summon", call(1))]), "moon", 105),
    art(spell("whistle_up", "Whistle Up", 2, "slow", "Summon 2 Thistlings.", call(2)), "spiral", 115),
    art(landmark("burrow_warren", "Burrow Warren", 3, "Round Start: Summon a Thistling.", [ab("round_start", call(1))]), "sun", 100),
    art(unit("thicket_elder", "Thicket Elder", 4, 3, 4, "When summoned: Grant other allies +1|+1.",
             abilities=[ab("on_summon", [perm("other_allies", 1, 1)])]), "moon", 120),
    art(spell("swarming_bite", "Swarming Bite", 3, "fast", "Deal damage to an enemy equal to the number of allies you have.",
              [{"op": "damage", "target": "chosen", "amount": {"count": "allies"}}], "enemy_unit"), "moon", 112),
])
champion("tibbet", "Tibbet Moorwhistle", "Moorwhistle", "Burrowmere",
         "A reed-piper from the hedge-burrows of the moor. When Tibbet whistles, the Thistlings come out of every hole at once.",
         art(unit("tibbet", "Tibbet Moorwhistle", 2, 2, 3,
                  "When summoned and at Round Start: Summon a Thistling. Level up: 6 Thistlings called.",
                  abilities=[ab("on_summon", call(1)), ab("round_start", call(1))],
                  champion=True, level_up={"counter": CALLED, "at_least": 6, "into": "base:tibbet_2"}), "moon", 108),
         art(unit("tibbet_2", "Tibbet of the Thousand Burrows", 2, 3, 4,
                  "Round Start: Summon 2 Thistlings. When I attack, grant all other allies +1|+1 this round.",
                  abilities=[ab("round_start", call(2)), ab("on_attack", [temp("other_allies", 1, 1)])],
                  champion=True, token=True), "moon", 108),
         {"base:tibbet": 2, "base:burrow_scout": 3, "base:whistle_up": 3, "base:burrow_warren": 2, "base:thicket_elder": 2,
          "base:swarming_bite": 2, "base:dominion_recruiter": 3, "base:forward_march": 2, "base:bone_wisp": 3, "base:recruit": 3},
         power("relic_reed_whistle", "Reed Whistle", "Tibbet only. Game Start: Summon a Thistling.",
               [ab("game_start", call(1))], rarity="epic"),
         [power("star_tibbet_1", "Hedge Kin I", "Game Start: Summon a Thistling.", [ab("game_start", call(1))]),
          power("star_tibbet_3", "Hedge Kin III", "Game Start: Summon 2 Thistlings.", [ab("game_start", call(2))]),
          power("star_tibbet_6", "The Whole Warren", "Round End: If you have 5 or more allies, grant all allies +1|+0.",
                [ab("round_end", [perm("all_allies", 1, 0)], conditions=at_least("allies", 5))])],
         "base:thicket_elder", "base:swarming_bite", "base:power_war_banner", ["base:burrow_scout", "base:thicket_elder"])

NEW_POOL_CARDS = [c["id"] for c in CARDS if not c.get("token") and not c.get("champion")]


# ---------- write ----------
def write_fragment(kind, entries):
    os.makedirs(B + kind, exist_ok=True)
    path = B + kind + "/" + FRAGMENT
    json.dump({"schema_version": 1, kind: entries}, open(path, "w"), indent=2, ensure_ascii=False)
    open(path, "a").write("\n")
    print(path, len(entries))


if __name__ == "__main__":
    write_fragment("cards", CARDS)
    write_fragment("powers", POWERS)
    write_fragment("relics", RELICS)
    write_fragment("decks", DECKS)
    write_fragment("champions", CHAMPS)
    write_fragment("constellations", CONSTS)
    adv = json.load(open(B + "adventures.json"))
    for a in adv["adventures"]:
        for c in CHAMPS:
            if c["id"] not in a["champions"]:
                a["champions"].append(c["id"])
        pool = a["pools"]["cards"]
        for cid in NEW_POOL_CARDS:
            if cid not in pool:
                pool.append(cid)
    json.dump(adv, open(B + "adventures.json", "w"), indent=2, ensure_ascii=False)
    open(B + "adventures.json", "a").write("\n")
