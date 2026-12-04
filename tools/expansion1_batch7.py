"""Expansion 1, batch 7 (content pack "expansion1"): two champions that bend what a card is
(design doc: Claude Doc "New champions and keywords", pipeline 3):
  Tessaly Hitch (Saltspire): Knot. Ties hand cards into one Knot that costs their total minus 2 and plays them in
    order; "Knotted" cards do more inside a Knot.
  Sabine Underveil (Starweald): Masquerade. Her units arrive with two Masks the enemy can't tell apart; a Mask deals no
    damage and shatters when it strikes, is dealt damage or is targeted by an enemy effect (a Ruse).
Engine: CardDB knots (knot:<id>+<id>), Combat.knot_hand, Combat.masquerade/shatter_mask; ops knot and masquerade;
targets summoned and all_ally_masks; triggers knot_played and mask_shatters. Writes expansion1_batch7.json fragments."""
import json
import os
import re
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from roster_batch5 import unit, spell, ab, power, counter, perm, temp, art  # noqa: E402
from roster_batch7 import landmark, grant, heal, draw, dmg  # noqa: E402

PACK = "expansion1"
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "content", "packs", PACK)
FRAGMENT = "expansion1_batch7.json"
CARDS, POWERS, RELICS, DECKS, CHAMPS, CONSTS, ITEMS = [], [], [], [], [], [], []
EXTRA_ITEMS = {
    "tessaly": [("base:netmender", "base:item_padded_vest", "Your Netmenders start with Padded Vest (+0|+3)"),
                ("base:bolt", "base:item_thrift_rune", "Your Cinder Bolts start with Thrift Rune (cost 1 less)"),
                ("base:duelist", "base:item_ward_charm", "Your Thorn Duelists start with Ward Charm (Barrier)"),
                ("base:anchor_line", "base:item_giants_pulse", "Your Anchor Lines start with Giant's Pulse (+3|+3 and Regeneration)")],
    "sabine": [("base:courtier_of_smoke", "base:item_padded_vest", "Your Courtiers of Smoke start with Padded Vest (+0|+3)"),
               ("base:bolt", "base:item_thrift_rune", "Your Cinder Bolts start with Thrift Rune (cost 1 less)"),
               ("base:duelist", "base:item_ward_charm", "Your Thorn Duelists start with Ward Charm (Barrier)"),
               ("base:veiled_duelist", "base:item_giants_pulse", "Your Veiled Duelists start with Giant's Pulse (+3|+3 and Regeneration)")],
}
PROFILE = {"tessaly": ("combo", ["spells", "engine"], "expert"), "sabine": ("tempo", ["evasion", "defence"], "intermediate")}

SELF_EVENT = {"type": "not", "condition": {"type": "event_is_other"}}
KNOTS = lambda n: {"counter": "knots_played", "at_least": n}
RUSES = lambda n: {"counter": "ruses", "at_least": n}


def knot(pick="cheapest"):
    return {"op": "knot", "pick": pick}


def masq(target="self", n=2):
    return {"op": "masquerade", "target": target, "count": n}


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



# ---------- Tessaly Hitch (Saltspire, Hitchwater): Knot ----------
CARDS.extend([
    art(unit("netmender", "Netmender", 2, 2, 3, "When summoned: Knot your two cheapest cards in hand.",
             abilities=[ab("on_summon", [knot()])]), "wave", 185),
    art(spell("sheepshank_snare", "Sheepshank Snare", 2, "fast", "Stun an enemy. Knotted: also Frostbite it.",
              [{"op": "stun", "target": "chosen"}], "enemy_unit",
              knotted=[{"op": "stun", "target": "chosen"}, {"op": "frostbite", "target": "chosen"}]), "spiral", 180),
    art(unit("anchor_line", "Anchor Line", 5, 4, 5, "Knotted: I arrive with Tough and Barrier.",
             knotted=[grant("summoned", "tough"), grant("summoned", "barrier", "round")]), "anvil", 175),
    art(spell("bowline_drill", "Bowline Drill", 1, "burst", "Grant an ally +1|+1 this round. Knotted: +2|+2 for good instead.",
              [{"op": "buff", "target": "chosen", "power": 1, "health": 1, "duration": "round"}], "ally_unit",
              knotted=[perm("chosen", 2, 2)]), "wave", 190),
    art(spell("fishers_gamble", "Fisher's Gamble", 2, "slow", "Draw 2. Knotted: draw 3.", [draw(2)], knotted=[draw(3)]), "wave", 200),
    art(unit("deckhand_twins", "Deckhand Pair", 2, 2, 2, "Knotted: summon another Deckhand Pair.",
             knotted=[{"op": "summon", "card": "base:deckhand_twins"}]), "wave", 170),
])
champion("tessaly", "Tessaly Hitch", "Knot-Witch", "Saltspire", "Hitchwater",
         "Tessaly ties sailors' luck into rope. A good knot holds two things together that should never have met, and hers "
         "never come undone until she says so.",
         art(unit("tessaly", "Tessaly Hitch", 4, 4, 5, "When summoned: Knot your cheapest unit and cheapest spell in hand (a Knot costs "
                  "their total minus 2 and plays both). When you play a Knot, grant me +1|+1. Level up: play 2 Knots.",
                  abilities=[ab("on_summon", [knot("unit_and_spell")]), ab("knot_played", [perm("self", 1, 1)])],
                  champion=True, level_up=dict(KNOTS(2), into="base:tessaly_2")), "spiral", 185),
         art(unit("tessaly_2", "Tessaly, Weaver of the Tide", 4, 5, 5, "Round Start: Knot your two cheapest cards in hand. When you play "
                  "a Knot, grant me +1|+1 and draw 1. Level up: play 5 Knots.",
                  abilities=[ab("round_start", [knot()]), ab("knot_played", [perm("self", 1, 1), draw(1)])],
                  champion=True, token=True, level_up=dict(KNOTS(5), into="base:tessaly_3")), "spiral", 185),
         {"base:tessaly": 2, "base:netmender": 3, "base:sheepshank_snare": 3, "base:anchor_line": 2, "base:bowline_drill": 3,
          "base:fishers_gamble": 2, "base:deckhand_twins": 3, "base:recruit": 3, "base:shieldbearer": 3, "base:duelist": 3, "base:bolt": 3},
         power("relic_tide_knot", "Tide Knot", "Tessaly only. Game Start: Knot your two cheapest cards in hand.",
               [ab("game_start", [knot()])], rarity="epic"),
         [power("star_tessaly_1", "Spare Rope I", "Game Start: Create a Netmender in hand.",
                [ab("game_start", [{"op": "create", "card": "base:netmender"}])]),
          power("star_tessaly_2", "Fair Wind", "When you play a Knot, heal your Nexus 2.", [ab("knot_played", [heal("own_nexus", 2)])]),
          power("star_tessaly_3", "Spare Rope III", "Game Start: Create a Netmender and a Bowline Drill in hand.",
                [ab("game_start", [{"op": "create", "card": "base:netmender"}, {"op": "create", "card": "base:bowline_drill"}])]),
          power("star_tessaly_4", "Sailor's Luck", "The first time you play a Knot each round, draw 1.",
                [ab("knot_played", [draw(1)], restriction={"per_round": 1})]),
          power("star_tessaly_5", "Taut Line", "When you play a Knot, grant your allies +1|+0 this round.",
                [ab("knot_played", [{"op": "buff", "target": "all_allies", "power": 1, "health": 0, "duration": "round"}])]),
          power("star_tessaly_6", "Never Undone", "Round Start: Knot your two cheapest cards in hand.", [ab("round_start", [knot()])])],
         "base:anchor_line", ("base:item_padded_vest", "Padded Vest (+0|+3) on Tessaly"), "base:fishers_gamble",
         ["base:netmender", "base:bowline_drill"],
         ("base:bowline_drill", "base:item_thrift_rune", "Your Bowline Drills start with Thrift Rune (cost 1 less)"))

# ---------- Sabine Underveil (Starweald, the Star-Court): Masquerade ----------
CARDS.extend([
    art(unit("courtier_of_smoke", "Courtier of Smoke", 3, 2, 3, "", kw=["masquerade"]), "eye", 260),
    art(unit("veiled_duelist", "Veiled Duelist", 4, 4, 3, "", kw=["masquerade", "challenger"]), "blade", 265),
    art(spell("gilded_mask", "Gilded Mask", 2, "burst", "An ally summons two Masks of itself.", [masq("chosen")], "ally_unit"), "crown", 50),
    art(unit("mask_maker", "Mask-Maker", 1, 1, 2, "When one of your Masks shatters, grant me +1|+1.",
             abilities=[ab("mask_shatters", [perm("self", 1, 1)])]), "eye", 270),
    art(spell("curtain_call", "Curtain Call", 2, "fast", "Your Masks shatter. Grant your allies +1|+1 for each.",
              [{"op": "repeat", "times": {"count": "masks"}, "effects": [perm("all_allies", 1, 1)]}, {"op": "kill", "target": "all_ally_masks"}]),
        "crown", 280),
])
champion("sabine", "Sabine Underveil", "Mistress of Masks", "Starweald", "the Star-Court",
         "At the star-court every guest wears a mask, and the one who ordered the masks wears three. Nobody has ever been "
         "sure which Sabine they were talking to.",
         art(unit("sabine", "Sabine Underveil", 4, 4, 3, "When one of your Masks shatters, add 1 Ruse. Level up: 4 Ruses.",
                  kw=["masquerade"], champion=True, level_up=dict(RUSES(4), into="base:sabine_2")), "eye", 265),
         art(unit("sabine_2", "Sabine, the Many-Faced", 4, 5, 4, "Round Start: Summon two Masks of me. When one of your Masks "
                  "shatters, add 1 Ruse. Level up: 10 Ruses.",
                  kw=["masquerade"], abilities=[ab("round_start", [masq("self")])],
                  champion=True, token=True, level_up=dict(RUSES(10), into="base:sabine_3")), "eye", 265),
         {"base:sabine": 2, "base:courtier_of_smoke": 3, "base:veiled_duelist": 2, "base:gilded_mask": 3, "base:mask_maker": 3,
          "base:curtain_call": 2, "base:recruit": 3, "base:shieldbearer": 3, "base:duelist": 3, "base:troll": 3, "base:bolt": 3},
         power("relic_star_court_fan", "Star-Court Fan", "Sabine only. When one of your Masks shatters, deal 1 to the enemy Nexus.",
               [ab("mask_shatters", [dmg("enemy_nexus", 1)])], rarity="epic"),
         [power("star_sabine_1", "Guest List I", "Game Start: Create a Courtier of Smoke in hand.",
                [ab("game_start", [{"op": "create", "card": "base:courtier_of_smoke"}])]),
          power("star_sabine_2", "Powdered Glass", "When one of your Masks shatters, heal your Nexus 1.",
                [ab("mask_shatters", [heal("own_nexus", 1)])]),
          power("star_sabine_3", "Guest List III", "Game Start: Create a Courtier of Smoke and a Gilded Mask in hand.",
                [ab("game_start", [{"op": "create", "card": "base:courtier_of_smoke"}, {"op": "create", "card": "base:gilded_mask"}])]),
          power("star_sabine_4", "Whispers", "The first time a Mask of yours shatters each round, draw 1.",
                [ab("mask_shatters", [draw(1)], restriction={"per_round": 1})]),
          power("star_sabine_5", "Unmasked", "When one of your Masks shatters, grant the real unit +1|+1.",
                [ab("mask_shatters", [perm("event_unit", 1, 1)])]),
          power("star_sabine_6", "The Dance Goes On", "Round Start: Your strongest ally summons a Mask of itself.",
                [ab("round_start", [masq("strongest_ally", 1)])])],
         "base:veiled_duelist", ("base:item_padded_vest", "Padded Vest (+0|+3) on Sabine"), "base:curtain_call",
         ["base:courtier_of_smoke", "base:gilded_mask"],
         ("base:gilded_mask", "base:item_thrift_rune", "Your Gilded Masks start with Thrift Rune (cost 1 less)"))

# Final forms (second level-ups).
CARDS.extend([
    art(unit("tessaly_3", "Tessaly, Who Binds the Sea", 4, 7, 7, "Round Start: Knot your two cheapest cards in hand. When you play a "
             "Knot, grant your allies +1|+1 and draw 1.",
             abilities=[ab("round_start", [knot()]), ab("knot_played", [perm("all_allies", 1, 1), draw(1)])],
             champion=True, token=True), "spiral", 185),
    art(unit("sabine_3", "Sabine, Queen of the Masque", 4, 7, 6, "Round Start: Summon two Masks of me. When one of your Masks shatters, "
             "deal 1 to the enemy Nexus and grant the real unit +1|+1.",
             kw=["masquerade"], abilities=[ab("round_start", [masq("self")]),
                                           ab("mask_shatters", [dmg("enemy_nexus", 1), perm("event_unit", 1, 1)])],
             champion=True, token=True), "eye", 265),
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
