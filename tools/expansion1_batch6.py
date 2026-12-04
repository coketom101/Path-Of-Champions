"""Expansion 1, batch 6 (content pack "expansion1"): two champions who play the opponent rather than the board
(design doc: Claude Doc "New champions and keywords", pipeline 3):
  Wenna Hushfoot (Frostmere): the Din. Every card played adds its cost to a shared meter; at 20 the Wyrm wakes on the
    player whose card tipped it (6 to their Nexus, their two strongest units Stunned). Hushed cards add nothing, Clamour
    adds more. Wenna pushes the Din to the edge and lets the enemy choose between playing and getting eaten.
  Corisande Pike (Iron Dominion): Gambit. She secretly calls what the enemy will do before Round End (attack, spell,
    unit or nothing); a call that comes true pays at Round End and adds Insight.
Engine: Combat din/_add_din/stir_din/_wyrm_wakes, ask_gambit/_settle_gambits; ops din and gambit; triggers
wyrm_wakes_on_enemy and gambit_pays. Writes content/packs/expansion1/<kind>/expansion1_batch6.json."""
import json
import os
import re
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from roster_batch5 import unit, spell, ab, power, counter, perm, art  # noqa: E402
from roster_batch7 import landmark, grant, heal, draw, dmg  # noqa: E402

PACK = "expansion1"
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "content", "packs", PACK)
FRAGMENT = "expansion1_batch6.json"
CARDS, POWERS, RELICS, DECKS, CHAMPS, CONSTS, ITEMS = [], [], [], [], [], [], []
EXTRA_ITEMS = {
    "wenna": [("base:tiptoe_courier", "base:item_padded_vest", "Your Tiptoe Couriers start with Padded Vest (+0|+3)"),
              ("base:bolt", "base:item_thrift_rune", "Your Cinder Bolts start with Thrift Rune (cost 1 less)"),
              ("base:duelist", "base:item_ward_charm", "Your Thorn Duelists start with Ward Charm (Barrier)"),
              ("base:hoard_sentinel", "base:item_giants_pulse", "Your Hoard Sentinels start with Giant's Pulse (+3|+3 and Regeneration)")],
    "corisande": [("base:pike_sergeant", "base:item_padded_vest", "Your Pike Sergeants start with Padded Vest (+0|+3)"),
                  ("base:bolt", "base:item_thrift_rune", "Your Cinder Bolts start with Thrift Rune (cost 1 less)"),
                  ("base:duelist", "base:item_ward_charm", "Your Thorn Duelists start with Ward Charm (Barrier)"),
                  ("base:feint_captain", "base:item_giants_pulse", "Your Feint Captains start with Giant's Pulse (+3|+3 and Regeneration)")],
}
PROFILE = {"wenna": ("control", ["defence", "engine"], "expert"), "corisande": ("midrange", ["removal", "engine"], "intermediate")}

SELF_EVENT = {"type": "not", "condition": {"type": "event_is_other"}}
FEASTS = lambda n: {"counter": "wyrm_feasts", "at_least": n}
INSIGHT = lambda n: {"counter": "insight", "at_least": n}
DIN_AT = lambda n: {"type": "compare", "left": {"count": "din"}, "op": ">=", "right": n}


def din(amount=0, at_least=0):
    e = {"op": "din"}
    if amount:
        e["amount"] = amount
    if at_least:
        e["at_least"] = at_least
    return e


def gambit(*pay):
    return {"op": "gambit", "pay": list(pay)}


def add(name, n):
    return {"op": "add_counter", "counter": name, "amount": n}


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



# ---------- Wenna Hushfoot (Frostmere, Rimecairn): the Din ----------
HUSHED_BUFF = {"op": "buff", "target": "all_allies", "with_keyword": "hushed", "power": 2, "health": 0, "duration": "round"}
CARDS.extend([
    art(unit("tiptoe_courier", "Tiptoe Courier", 1, 1, 2, "When summoned: If the Din is 12 or more, draw 1.", kw=["hushed"],
             abilities=[ab("on_summon", [draw(1)], conditions=[DIN_AT(12)])]), "snowflake", 200),
    art(unit("snowfield_decoy", "Snowfield Decoy", 3, 3, 3, "Last Breath: The Din falls by 4.", kw=["hushed"],
             abilities=[ab("on_death", [din(-4)])]), "snowflake", 190),
    art(spell("avalanche_horn", "Avalanche Horn", 2, "burst", "Clamour 5 (adds 7 Din). Frostbite an enemy.",
              [{"op": "frostbite", "target": "chosen"}], "enemy_unit", keywords=["clamour"], clamour=5), "horns", 210),
    art(spell("quiet_theft", "Quiet Theft", 2, "burst", "Draw 1. If the Din is 12 or more, draw 1 more.",
              [draw(1), dict(draw(1), conditions=[DIN_AT(12)])], keywords=["hushed"]), "eye", 220),
    art(unit("rime_prowler", "Rime Prowler", 4, 4, 3, "", kw=["hushed", "elusive"]), "claw", 205),
    art(landmark("wyrm_bell", "Wyrm Bell", 2, "Round Start: The Wyrm stirs: the Din rises by 3 (never past 19).",
                 [ab("round_start", [din(3)])], keywords=["hushed"]), "wave", 200),
    art(unit("hoard_sentinel", "Hoard Sentinel", 5, 5, 5, "Round Start: If the Din is 12 or more, grant me Barrier this round.",
             kw=["hushed"], abilities=[ab("round_start", [grant("self", "barrier", "round")], conditions=[DIN_AT(12)])]), "crown", 195),
])
champion("wenna", "Wenna Hushfoot", "Wyrm-Thief", "Frostmere", "Rimecairn",
         "Wenna robs the hoard of an ice wyrm that sleeps under the battlefield. Every sound might wake it, and she has "
         "learned to make sure the loudest sound is always someone else's.",
         art(unit("wenna", "Wenna Hushfoot", 2, 2, 2, "When summoned: The Wyrm stirs (the Din is at least 8). Round Start: If the Din is "
                  "12 or more, grant your Hushed allies +2|+0 this round. Level up: the Wyrm wakes on the enemy.",
                  kw=["hushed", "elusive"], abilities=[ab("on_summon", [din(0, 8)]), ab("round_start", [HUSHED_BUFF], conditions=[DIN_AT(12)])],
                  champion=True, level_up=dict(FEASTS(1), into="base:wenna_2")), "snowflake", 200),
         art(unit("wenna_2", "Wenna, Thief of the Hoard", 2, 3, 3, "When I level up: after the Wyrm wakes, the Din starts again at 10. "
                  "Round Start: If the Din is 12 or more, grant your Hushed allies +2|+0 this round. When the Wyrm wakes on the "
                  "enemy, draw 2. Level up: the Wyrm wakes on the enemy 3 times.",
                  kw=["hushed", "elusive"],
                  abilities=[ab("champion_levels_up", [add("din_restart", 10)], conditions=[SELF_EVENT], restriction={"per_game": 1}),
                             ab("round_start", [HUSHED_BUFF], conditions=[DIN_AT(12)]), ab("wyrm_wakes_on_enemy", [draw(2)])],
                  champion=True, token=True, level_up=dict(FEASTS(3), into="base:wenna_3")), "snowflake", 200),
         {"base:wenna": 2, "base:tiptoe_courier": 3, "base:snowfield_decoy": 3, "base:avalanche_horn": 2, "base:quiet_theft": 3,
          "base:rime_prowler": 2, "base:wyrm_bell": 2, "base:hoard_sentinel": 2, "base:recruit": 3, "base:shieldbearer": 3,
          "base:duelist": 3, "base:bolt": 2},
         power("relic_wyrmscale_charm", "Wyrmscale Charm", "Wenna only. Game Start: The Wyrm stirs (the Din is at least 4) and bites 2 harder.",
               [ab("game_start", [din(0, 4), add("wyrm_bite", 2)])], rarity="epic"),
         [power("star_wenna_1", "Light Feet I", "Game Start: Create a Tiptoe Courier in hand.",
                [ab("game_start", [{"op": "create", "card": "base:tiptoe_courier"}])]),
          power("star_wenna_2", "Thin Ice", "When the Wyrm wakes on the enemy, heal your Nexus 3.",
                [ab("wyrm_wakes_on_enemy", [heal("own_nexus", 3)])]),
          power("star_wenna_3", "Light Feet III", "Game Start: Create a Tiptoe Courier and a Quiet Theft in hand.",
                [ab("game_start", [{"op": "create", "card": "base:tiptoe_courier"}, {"op": "create", "card": "base:quiet_theft"}])]),
          power("star_wenna_4", "Rumble", "Round Start: If the Wyrm has stirred, the Din rises by 2 (never past 19).",
                [ab("round_start", [din(2)], conditions=[DIN_AT(1)])]),
          power("star_wenna_5", "Cold Breath", "When the Wyrm wakes on the enemy, Frostbite every enemy.",
                [ab("wyrm_wakes_on_enemy", [{"op": "frostbite", "target": "all_enemies"}])]),
          power("star_wenna_6", "Glutton", "When the Wyrm wakes on the enemy, it also eats their strongest unit.",
                [ab("wyrm_wakes_on_enemy", [{"op": "kill", "target": "strongest_enemy"}])])],
         "base:rime_prowler", ("base:item_padded_vest", "Padded Vest (+0|+3) on Wenna"), "base:hoard_sentinel",
         ["base:tiptoe_courier", "base:quiet_theft"],
         ("base:quiet_theft", "base:item_thrift_rune", "Your Quiet Thefts start with Thrift Rune (cost 1 less)"))

# ---------- Corisande Pike (Iron Dominion, Pikehold): Gambit ----------
CHECKMATE = ab("round_start", [{"op": "stun", "target": "strongest_enemy"}, add("checkmate", {"mul": [{"counter": "checkmate"}, -1]})],
               conditions=[{"type": "counter_at_least", "counter": "checkmate", "value": 1}])
CARDS.extend([
    art(unit("feint_captain", "Feint Captain", 3, 3, 3, "When summoned: Make a Gambit. If it comes true, grant me +1|+1.",
             abilities=[ab("on_summon", [gambit(perm("self", 1, 1))])]), "banner", 15),
    art(spell("read_the_field", "Read the Field", 2, "burst", "Make a Gambit. If it comes true, draw 2.", [gambit(draw(2))]), "eye", 30),
    art(landmark("bait_banner", "Bait Banner", 3, "Round Start: Make a Gambit. If it comes true, deal 2 to the enemy's strongest unit.",
                 [ab("round_start", [gambit(dmg("strongest_enemy", 2))])]), "banner", 0),
    art(spell("called_shot", "Called Shot", 2, "fast", "Deal 2 to an enemy. Make a Gambit: if it comes true, deal 2 to the enemy Nexus.",
              [dmg("chosen", 2), gambit(dmg("enemy_nexus", 2))], "enemy_unit"), "blade", 20),
    art(unit("pike_sergeant", "Pike Sergeant", 2, 2, 3, "When one of your Gambits comes true, grant me +1|+1.",
             abilities=[ab("gambit_pays", [perm("self", 1, 1)])]), "blade", 25),
])
champion("corisande", "Corisande Pike", "Marshal", "Iron Dominion", "Pikehold",
         "Corisande has never won a battle by being stronger. She wins by being right about what the other side does next, "
         "and she is right far more often than is comfortable.",
         art(unit("corisande", "Corisande Pike", 4, 3, 5, "Round Start: Make a Gambit (secretly call the enemy's move "
                  "before Round End). If it comes true, draw 1. Level up: 4 Insight (Gambits that came true).",
                  abilities=[ab("round_start", [gambit(draw(1))])],
                  champion=True, level_up=dict(INSIGHT(4), into="base:corisande_2")), "eye", 25),
         art(unit("corisande_2", "Corisande, the Reader", 4, 5, 6, "Round Start: Make two Gambits. Each that comes true: draw 1. "
                  "Level up: 9 Insight.",
                  abilities=[ab("round_start", [gambit(draw(1)), gambit(draw(1))])],
                  champion=True, token=True, level_up=dict(INSIGHT(9), into="base:corisande_3")), "eye", 25),
         {"base:corisande": 2, "base:feint_captain": 3, "base:read_the_field": 3, "base:bait_banner": 2, "base:called_shot": 3,
          "base:pike_sergeant": 3, "base:recruit": 3, "base:shieldbearer": 3, "base:duelist": 3, "base:troll": 3, "base:bolt": 2},
         power("relic_readers_baton", "Reader's Baton", "Corisande only. When one of your Gambits comes true, deal 1 to the enemy Nexus.",
               [ab("gambit_pays", [dmg("enemy_nexus", 1)])], rarity="epic"),
         [power("star_corisande_1", "Sharp Eyes I", "Game Start: Create a Read the Field in hand.",
                [ab("game_start", [{"op": "create", "card": "base:read_the_field"}])]),
          power("star_corisande_2", "Steady Nerve", "When one of your Gambits comes true, heal your Nexus 2.",
                [ab("gambit_pays", [heal("own_nexus", 2)])]),
          power("star_corisande_3", "Sharp Eyes III", "Game Start: Create a Read the Field and a Feint Captain in hand.",
                [ab("game_start", [{"op": "create", "card": "base:read_the_field"}, {"op": "create", "card": "base:feint_captain"}])]),
          power("star_corisande_4", "Second Guess", "The first time a Gambit of yours comes true each round, draw 1.",
                [ab("gambit_pays", [draw(1)], restriction={"per_round": 1})]),
          power("star_corisande_5", "Pressed Advantage", "When one of your Gambits comes true, grant your weakest ally +2|+2.",
                [ab("gambit_pays", [perm("weakest_ally", 2, 2)])]),
          power("star_corisande_6", "Checkmate", "When one of your Gambits comes true, the enemy's strongest unit is Stunned at the next Round Start.",
                [ab("gambit_pays", [add("checkmate", 1)]), CHECKMATE])],
         "base:pike_sergeant", ("base:item_padded_vest", "Padded Vest (+0|+3) on Corisande"), "base:bait_banner",
         ["base:read_the_field", "base:feint_captain"],
         ("base:read_the_field", "base:item_thrift_rune", "Your Read the Fields start with Thrift Rune (cost 1 less)"))

# Final forms (second level-ups).
CARDS.extend([
    art(unit("wenna_3", "Wenna, Wyrm-Rider", 2, 5, 5, "When I level up: the Wyrm bites 4 harder, and after it wakes the Din starts "
             "again at 12. Round Start: If the Din is 12 or more, grant your Hushed allies +2|+0 this round. When the Wyrm wakes on "
             "the enemy, draw 2.",
             kw=["hushed", "elusive"],
             abilities=[ab("champion_levels_up", [add("wyrm_bite", 4), add("din_restart", 2)], conditions=[SELF_EVENT], restriction={"per_game": 1}),
                        ab("round_start", [HUSHED_BUFF], conditions=[DIN_AT(12)]), ab("wyrm_wakes_on_enemy", [draw(2)])],
             champion=True, token=True), "snowflake", 200),
    art(unit("corisande_3", "Corisande, Who Saw It Coming", 4, 7, 7, "Round Start: Make two Gambits. Each that comes true: draw 1, "
             "deal 2 to the enemy Nexus and grant your allies +1|+1.",
             abilities=[ab("round_start", [gambit(draw(1), dmg("enemy_nexus", 2), perm("all_allies", 1, 1)),
                                           gambit(draw(1), dmg("enemy_nexus", 2), perm("all_allies", 1, 1))])],
             champion=True, token=True), "eye", 25),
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
