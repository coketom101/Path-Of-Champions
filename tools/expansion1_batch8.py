"""Expansion 1, batch 8 (content pack "expansion1"): two champions that play to a clock
(design doc: Claude Doc "New champions and keywords", pipeline 3):
  Kesh Thrumhollow (Crimson Reach): Cadence. Each card you play is compared with the card in the same place last
    round; the same card type is On the Beat, and Beat: clauses fire. Three in a round make a Drumroll.
  Almer Turnwheel (Thornwild): Seasons. Once the Wheel starts it turns Spring, Summer, Autumn, Winter, one step each
    Round Start, for both players; season clauses work in their season.
Engine: Combat._cadence/would_be_on_beat, season/start_season/turn_season; op season; conditions on_beat and season_is;
triggers on_beat, drumroll, season_turns. Writes expansion1_batch8.json fragments."""
import json
import os
import re
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from roster_batch5 import unit, spell, ab, power, counter, perm, temp, art  # noqa: E402
from roster_batch7 import landmark, grant, heal, draw, dmg  # noqa: E402

PACK = "expansion1"
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "content", "packs", PACK)
FRAGMENT = "expansion1_batch8.json"
CARDS, POWERS, RELICS, DECKS, CHAMPS, CONSTS, ITEMS = [], [], [], [], [], [], []
EXTRA_ITEMS = {
    "kesh": [("base:warband_drummer", "base:item_padded_vest", "Your Warband Drummers start with Padded Vest (+0|+3)"),
             ("base:bolt", "base:item_thrift_rune", "Your Cinder Bolts start with Thrift Rune (cost 1 less)"),
             ("base:duelist", "base:item_ward_charm", "Your Thorn Duelists start with Ward Charm (Barrier)"),
             ("base:pit_brawler", "base:item_giants_pulse", "Your Pit Brawlers start with Giant's Pulse (+3|+3 and Regeneration)")],
    "almer": [("base:spring_sower", "base:item_padded_vest", "Your Spring Sowers start with Padded Vest (+0|+3)"),
              ("base:bolt", "base:item_thrift_rune", "Your Cinder Bolts start with Thrift Rune (cost 1 less)"),
              ("base:duelist", "base:item_ward_charm", "Your Thorn Duelists start with Ward Charm (Barrier)"),
              ("base:midsummer_reveller", "base:item_giants_pulse", "Your Midsummer Revellers start with Giant's Pulse (+3|+3 and Regeneration)")],
}
PROFILE = {"kesh": ("aggro", ["engine", "growth"], "expert"), "almer": ("midrange", ["swarm", "engine"], "intermediate")}

BEAT = {"type": "on_beat"}
NOT_BEAT = {"type": "not", "condition": BEAT}
BEATS = lambda n: {"counter": "beats", "at_least": n}
TURNS = lambda n: {"counter": "seasons_turned", "at_least": n}
SEASON = lambda name: {"type": "season_is", "season": name}
SPROUT = "base:wheel_sprout"


def when(effect, *conds):
    e = dict(effect)
    e["conditions"] = list(conds)
    return e


def sprouts(n=1):
    return {"op": "summon", "card": SPROUT, "count": n}


TURN = {"op": "season", "amount": 1}
START = {"op": "season"}
FROST = lambda t: {"op": "frostbite", "target": t}
ROUND_BUFF = lambda p, h: {"op": "buff", "target": "all_allies", "power": p, "health": h, "duration": "round"}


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



# ---------- Kesh Thrumhollow (Crimson Reach, the Thrum Pits): Cadence ----------
CARDS.extend([
    art(unit("warband_drummer", "Warband Drummer", 2, 2, 2, "When summoned: Beat: grant your other allies +1|+1 this round.",
             abilities=[ab("on_summon", [{"op": "buff", "target": "other_allies", "power": 1, "health": 1, "duration": "round"}],
                           conditions=[BEAT])]), "horns", 5),
    art(spell("hammer_the_skins", "Hammer the Skins", 1, "burst", "Deal 1 to an enemy. Beat: deal 3 instead.",
              [when(dmg("chosen", 1), NOT_BEAT), when(dmg("chosen", 3), BEAT)], "enemy_unit"), "horns", 10),
    art(spell("change_of_tempo", "Change of Tempo", 1, "burst", "Your next card is On the Beat. Draw 1.",
              [{"op": "add_counter", "counter": "beat_wild", "amount": 1}, draw(1)]), "spiral", 0),
    art(unit("pit_brawler", "Pit Brawler", 3, 3, 3, "When summoned: Beat: grant me +2|+2.",
             abilities=[ab("on_summon", [perm("self", 2, 2)], conditions=[BEAT])]), "claw", 8),
    art(spell("crowds_roar", "Crowd's Roar", 3, "fast", "Grant your allies +1|+1 this round. Beat: +2|+2 instead.",
              [when(ROUND_BUFF(1, 1), NOT_BEAT), when(ROUND_BUFF(2, 2), BEAT)]), "horns", 15),
])
champion("kesh", "Kesh Thrumhollow", "Pit Drummer", "Crimson Reach", "the Thrum Pits",
         "Kesh beats the war drum in the fighting pits, and the crowd fights to the rhythm. Miss the beat and the whole pit "
         "stumbles; hit it three times running and nothing can stop them.",
         art(unit("kesh", "Kesh Thrumhollow", 3, 3, 3, "When you play a card On the Beat (the same type as the card you played in "
                  "that place last round), grant me +1|+1. Drumroll (3 On the Beat in a round): Rally. Level up: 5 Beats.",
                  abilities=[ab("on_beat", [perm("self", 1, 1)]), ab("drumroll", [{"op": "rally"}])],
                  champion=True, level_up=dict(BEATS(5), into="base:kesh_2")), "horns", 5),
         art(unit("kesh_2", "Kesh, Heart of the Pit", 3, 4, 4, "When you play a card On the Beat, grant your allies +1|+0 this round. "
                  "Drumroll: Rally and draw 1. Level up: 14 Beats.",
                  abilities=[ab("on_beat", [ROUND_BUFF(1, 0)]), ab("drumroll", [{"op": "rally"}, draw(1)])],
                  champion=True, token=True, level_up=dict(BEATS(14), into="base:kesh_3")), "horns", 5),
         {"base:kesh": 2, "base:warband_drummer": 3, "base:hammer_the_skins": 3, "base:change_of_tempo": 2, "base:pit_brawler": 3,
          "base:crowds_roar": 2, "base:recruit": 3, "base:shieldbearer": 3, "base:duelist": 3, "base:troll": 3, "base:bolt": 3},
         power("relic_pit_drum", "Pit Drum", "Kesh only. Drumroll: deal 2 to the enemy Nexus.",
               [ab("drumroll", [dmg("enemy_nexus", 2)])], rarity="epic"),
         [power("star_kesh_1", "Opening Beat I", "Game Start: Create a Change of Tempo in hand.",
                [ab("game_start", [{"op": "create", "card": "base:change_of_tempo"}])]),
          power("star_kesh_2", "Steady Rhythm", "When you play a card On the Beat, heal your Nexus 1.", [ab("on_beat", [heal("own_nexus", 1)])]),
          power("star_kesh_3", "Opening Beat III", "Game Start: Create a Change of Tempo and a Warband Drummer in hand.",
                [ab("game_start", [{"op": "create", "card": "base:change_of_tempo"}, {"op": "create", "card": "base:warband_drummer"}])]),
          power("star_kesh_4", "Encore", "Drumroll: Draw 2.", [ab("drumroll", [draw(2)])]),
          power("star_kesh_5", "Pounding Hearts", "When you play a card On the Beat, grant your weakest ally +1|+1.",
                [ab("on_beat", [perm("weakest_ally", 1, 1)])]),
          power("star_kesh_6", "Endless Song", "Drumroll: Your next 3 cards are On the Beat.",
                [ab("drumroll", [{"op": "add_counter", "counter": "beat_wild", "amount": 3}])])],
         "base:pit_brawler", ("base:item_padded_vest", "Padded Vest (+0|+3) on Kesh"), "base:crowds_roar",
         ["base:warband_drummer", "base:change_of_tempo"],
         ("base:hammer_the_skins", "base:item_thrift_rune", "Your Hammer the Skins start with Thrift Rune (cost 1 less)"))

# ---------- Almer Turnwheel (Thornwild, Turnwheel Hollow): Seasons ----------
SEASONS_1 = [ab("round_start", [sprouts(2)], conditions=[SEASON("spring")]),
             ab("round_start", [ROUND_BUFF(1, 1)], conditions=[SEASON("summer")]),
             ab("round_start", [draw(1)], conditions=[SEASON("autumn")]),
             ab("round_start", [FROST("strongest_enemy")], conditions=[SEASON("winter")])]
CARDS.extend([
    art(unit("wheel_sprout", "Wheel Sprout", 1, 1, 1, "", token=True), "spiral", 110),
    art(unit("midsummer_reveller", "Midsummer Reveller", 3, 3, 3, "Round Start and when summoned: Summer: grant me +2|+0 and "
             "Overwhelm this round.",
             abilities=[ab(t, [temp("self", 2, 0), grant("self", "overwhelm", "round")], conditions=[SEASON("summer")])
                        for t in ["round_start", "on_summon"]]), "sun", 45),
    art(unit("hoarfrost_shepherd", "Hoarfrost Shepherd", 2, 2, 3, "When summoned: Frostbite the weakest enemy. Winter: the strongest "
             "enemy instead.",
             abilities=[ab("on_summon", [FROST("weakest_enemy")], conditions=[{"type": "not", "condition": SEASON("winter")}]),
                        ab("on_summon", [FROST("strongest_enemy")], conditions=[SEASON("winter")])]), "snowflake", 200),
    art(spell("turn_of_the_year", "Turn of the Year", 1, "burst", "Start the Wheel, or turn it one season on. Draw 1.", [TURN, draw(1)]),
        "spiral", 90),
    art(unit("spring_sower", "Spring Sower", 2, 1, 3, "When summoned: summon a Wheel Sprout. Spring: summon three instead.",
             abilities=[ab("on_summon", [sprouts(1)], conditions=[{"type": "not", "condition": SEASON("spring")}]),
                        ab("on_summon", [sprouts(3)], conditions=[SEASON("spring")])]), "sun", 100),
    art(spell("harvest_feast", "Harvest Feast", 2, "slow", "Draw 1. Autumn: draw 3 instead.",
              [when(draw(1), {"type": "not", "condition": SEASON("autumn")}), when(draw(3), SEASON("autumn"))]), "sun", 30),
])
champion("almer", "Almer Turnwheel", "Keeper of the Almanac", "Thornwild", "Turnwheel Hollow",
         "Almer's almanac doesn't predict the seasons. It sets them. Farmers plant by his page-turns, and armies that cross "
         "him find winter arriving a little early.",
         art(unit("almer", "Almer Turnwheel", 3, 3, 4, "When summoned: Start the Wheel (Spring; it turns one season each Round Start) and summon a Wheel Sprout. When the Wheel turns, grant me +1|+1. "
                  "Round Start: Spring: summon two Wheel Sprouts. Summer: grant your allies +1|+1 this round. Autumn: draw 1. Winter: "
                  "Frostbite the strongest enemy. Level up: the Wheel turns 3 times.",
                  abilities=[ab("on_summon", [START, sprouts(1)]), ab("season_turns", [perm("self", 1, 1)])] + SEASONS_1,
                  champion=True, level_up=dict(TURNS(3), into="base:almer_2")), "spiral", 100),
         art(unit("almer_2", "Almer, Turner of Years", 3, 4, 5, "When the Wheel turns, grant me +1|+1. Round Start: Spring: summon two Wheel Sprouts. Summer: grant your "
                  "allies +2|+1 this round. Autumn: draw 2. Winter: Frostbite the two strongest enemies. Level up: the Wheel turns 7 times.",
                  abilities=[ab("season_turns", [perm("self", 1, 1)]), ab("round_start", [sprouts(2)], conditions=[SEASON("spring")]),
                             ab("round_start", [ROUND_BUFF(2, 1)], conditions=[SEASON("summer")]),
                             ab("round_start", [draw(2)], conditions=[SEASON("autumn")]),
                             ab("round_start", [FROST("strongest_enemy"), FROST("weakest_enemy")], conditions=[SEASON("winter")])],
                  champion=True, token=True, level_up=dict(TURNS(7), into="base:almer_3")), "spiral", 100),
         {"base:almer": 2, "base:midsummer_reveller": 3, "base:hoarfrost_shepherd": 3, "base:turn_of_the_year": 3, "base:spring_sower": 3,
          "base:harvest_feast": 2, "base:recruit": 3, "base:shieldbearer": 3, "base:duelist": 3, "base:troll": 2, "base:bolt": 3},
         power("relic_pressed_leaf", "Pressed Leaf", "Almer only. Game Start: Start the Wheel.", [ab("game_start", [START])], rarity="epic"),
         [power("star_almer_1", "Almanac I", "Game Start: Create a Turn of the Year in hand.",
                [ab("game_start", [{"op": "create", "card": "base:turn_of_the_year"}])]),
          power("star_almer_2", "Mild Weather", "When the Wheel turns, heal your Nexus 1.", [ab("season_turns", [heal("own_nexus", 1)])]),
          power("star_almer_3", "Almanac III", "Game Start: Start the Wheel and create a Turn of the Year in hand.",
                [ab("game_start", [START, {"op": "create", "card": "base:turn_of_the_year"}])]),
          power("star_almer_4", "Bountiful", "Round Start: Autumn: draw 1.", [ab("round_start", [draw(1)], conditions=[SEASON("autumn")])]),
          power("star_almer_5", "Deep Winter", "Round Start: Winter: Frostbite every enemy.",
                [ab("round_start", [FROST("all_enemies")], conditions=[SEASON("winter")])]),
          power("star_almer_6", "Year-Keeper", "When the Wheel turns to Spring, grant your allies +1|+1.",
                [ab("season_turns", [perm("all_allies", 1, 1)], conditions=[SEASON("spring")])])],
         "base:spring_sower", ("base:item_padded_vest", "Padded Vest (+0|+3) on Almer"), "base:harvest_feast",
         ["base:turn_of_the_year", "base:midsummer_reveller"],
         ("base:turn_of_the_year", "base:item_thrift_rune", "Your Turns of the Year start with Thrift Rune (cost 1 less)"))

# Final forms (second level-ups).
CARDS.extend([
    art(unit("kesh_3", "Kesh, the Unbroken Rhythm", 3, 6, 6, "When you play a card On the Beat, grant your allies +1|+1 this round. "
             "Drumroll: Rally and draw 1.",
             abilities=[ab("on_beat", [ROUND_BUFF(1, 1)]), ab("drumroll", [{"op": "rally"}, draw(1)])],
             champion=True, token=True), "horns", 5),
    art(unit("almer_3", "Almer, Master of the Wheel", 3, 6, 7, "When the Wheel turns, grant me +1|+1. Round Start: Spring: summon two Wheel Sprouts and grant your allies "
             "+1|+0 this round. Summer: grant your allies +1|+1 this round and draw 1. Autumn: draw 2 and Frostbite the strongest "
             "enemy. Winter: Frostbite the two strongest enemies and summon two Wheel Sprouts.",
             abilities=[ab("season_turns", [perm("self", 1, 1)]), ab("round_start", [sprouts(2), ROUND_BUFF(1, 0)], conditions=[SEASON("spring")]),
                        ab("round_start", [ROUND_BUFF(1, 1), draw(1)], conditions=[SEASON("summer")]),
                        ab("round_start", [draw(2), FROST("strongest_enemy")], conditions=[SEASON("autumn")]),
                        ab("round_start", [FROST("strongest_enemy"), FROST("weakest_enemy"), sprouts(2)], conditions=[SEASON("winter")])],
             champion=True, token=True), "spiral", 100),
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
