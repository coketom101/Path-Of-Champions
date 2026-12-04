"""Expansion 1, batch 4 (content pack "expansion1"): two champions from Thomas's own ideas (2026-12-04), designed fresh
with original names, text and looks:
  Gilda Rivetbright (Gearhaven): Outfit units on the board with card items, then Hone them up the rarities
    (common -> rare -> epic -> legendary) every round; the best item stays on its card for the adventure.
  Peregrine Thimble (Hollowfen): shuffles Talismans into the deck. A Talisman drawn with an ally on board is used at
    once: it rolls a rarity and gives an ally that rarity's stats and random keywords. Luck bends the odds; her star
    powers chase epic and legendary rolls.
Engine: src/engine/item_rarity.gd (ops outfit, hone, talisman; triggers ally_honed, talisman_rolled).
Writes its own fragment files content/packs/expansion1/<kind>/expansion1_batch4.json. The JSON is the source of truth
after tuning."""
import json
import os
import re
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from roster_batch5 import unit, spell, ab, power, counter, perm, temp, art  # noqa: E402
from roster_batch7 import landmark, grant, heal, draw  # noqa: E402

PACK = "expansion1"
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "content", "packs", PACK)
FRAGMENT = "expansion1_batch4.json"
CARDS, POWERS, RELICS, DECKS, CHAMPS, CONSTS, ITEMS = [], [], [], [], [], [], []
RANKS = ["common", "rare", "epic", "legendary"]
# Starting-deck items from champion levels 3, 7, 11 and 24 (the power pass's pattern).
EXTRA_ITEMS = {
    "gilda": [("base:apprentice_fitter", "base:item_whetstone", "Your Apprentice Fitters start with Whetstone (+2|+0)"),
              ("base:bolt", "base:item_thrift_rune", "Your Cinder Bolts start with Thrift Rune (cost 1 less)"),
              ("base:duelist", "base:item_ward_charm", "Your Thorn Duelists start with Ward Charm (Barrier)"),
              ("base:kitted_veteran", "base:item_giants_pulse", "Your Kitted Veterans start with Giant's Pulse (+3|+3 and Regeneration)")],
    "peregrine": [("base:bead_stringer", "base:item_padded_vest", "Your Bead-Stringers start with Padded Vest (+0|+3)"),
                  ("base:bolt", "base:item_thrift_rune", "Your Cinder Bolts start with Thrift Rune (cost 1 less)"),
                  ("base:duelist", "base:item_ward_charm", "Your Thorn Duelists start with Ward Charm (Barrier)"),
                  ("base:hedge_charmwife", "base:item_giants_pulse", "Your Hedge Charmwives start with Giant's Pulse (+3|+3 and Regeneration)")],
}
# Champion search profile (playstyle, themes, difficulty), the champion-search thread's fields.
PROFILE = {"gilda": ("midrange", ["equipment", "growth"], "intermediate"), "peregrine": ("midrange", ["growth", "engine"], "beginner")}


def item(id, name, rarity, text, **extra):
    it = {"id": "base:" + id, "name": name, "rarity": rarity, "applies_to": ["unit", "champion"], "text": text, "archetype": "outfit"}
    it.update(extra)
    return it


def ladder(key, names, stats, keywords):
    """Four versions of one item, common to legendary; each upgrades_to the next."""
    ids = ["item_%s_%d" % (key, i + 1) for i in range(4)]
    for i in range(4):
        p, h = stats[i]
        kws = keywords[i]
        bits = []
        if p or h:
            bits.append("+%d|+%d" % (p, h))
        bits += [k.replace("_", " ").title() for k in kws]
        extra = {"ladder": key}
        if p:
            extra["power"] = p
        if h:
            extra["health"] = h
        if kws:
            extra["keywords"] = kws
        if i < 3:
            extra["upgrades_to"] = "base:" + ids[i + 1]
        text = ", ".join(bits) + "." + (" Hones into %s." % names[i + 1] if i < 3 else "")
        ITEMS.append(item(ids[i], names[i], RANKS[i], text, **extra))


# Four ladders. Outfit picks a random one of the right rarity; Hone climbs it.
ladder("whetstone", ["Field Whetstone", "Honed Whetstone", "Master's Whetstone", "Heartforged Whetstone"],
       [(1, 0), (2, 0), (3, 0), (4, 1)], [[], [], ["quick_attack"], ["quick_attack", "overwhelm"]])
ladder("gambeson", ["Padded Gambeson", "Riveted Gambeson", "Warden's Gambeson", "Bastion Gambeson"],
       [(0, 2), (0, 3), (1, 4), (2, 5)], [[], [], ["tough"], ["tough", "regeneration"]])
ladder("spurs", ["Tin Spurs", "Brass Spurs", "Silver Spurs", "Starsteel Spurs"],
       [(1, 1), (1, 1), (2, 2), (3, 3)], [[], ["scout"], ["scout", "challenger"], ["scout", "challenger", "lifesteal"]])
ladder("lantern", ["Shuttered Lantern", "Signal Lantern", "Watch Lantern", "Lighthouse Lantern"],
       [(0, 1), (1, 1), (1, 2), (2, 3)], [["spirit"], ["spirit", "impact"], ["spirit", "impact", "fearsome"],
                                          ["spirit", "impact", "fearsome", "spellshield"]])


def outfit(target, rarity="common"):
    return {"op": "outfit", "target": target, "rarity": rarity}


def hone(target="all_allies", n=1, **extra):
    e = {"op": "hone", "target": target, "amount": n}
    e.update(extra)
    return e


def rolled(rarity):
    return {"type": "event_rarity_at_least", "rarity": rarity}


SELF_EVENT = {"type": "not", "condition": {"type": "event_is_other"}}
FINE_BUFF = {"op": "buff", "target": "all_allies", "power": {"count": "fine_items"}, "health": 0, "duration": "round"}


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


# ---------- Gilda Rivetbright (Gearhaven, Rivet Row): Outfit and Hone ----------
CARDS.extend([
    art(unit("apprentice_fitter", "Apprentice Fitter", 2, 2, 2, "When summoned: Outfit me with a common item.",
             abilities=[ab("on_summon", [outfit("self")])]), "anvil", 30),
    art(unit("kitted_veteran", "Kitted Veteran", 4, 3, 4, "When summoned: Outfit me with a common item. When an item on me is Honed, "
             "grant me +1|+1.", abilities=[ab("on_summon", [outfit("self")]), ab("ally_honed", [perm("self", 1, 1)], conditions=[SELF_EVENT])]),
        "banner", 30),
    art(landmark("grindstone_cart", "Grindstone Cart", 3, "Round Start: Hone 1 (the lowest-rarity item on your allies).",
                 [ab("round_start", [hone()])]), "anvil", 25),
    art(spell("masters_seal", "Master's Seal", 2, "burst", "Outfit an ally with a common item, then Hone every item on it.",
              [outfit("chosen"), hone("chosen", 1, all_items=True)], "ally_unit"), "crown", 35),
    art(spell("quartermasters_crate", "Quartermaster's Crate", 5, "slow", "Outfit each of your allies with a common item. Draw 1.",
              [outfit("all_allies"), draw(1)]), "anvil", 40),
])
champion("gilda", "Gilda Rivetbright", "Quartermaster", "Gearhaven", "Rivet Row",
         "Gilda kits out every soldier who walks past her stall, and she never stops improving what she handed out. Half the "
         "army is wearing her work; the other half is waiting for it to come back from sharpening.",
         art(unit("gilda", "Gilda Rivetbright", 3, 2, 4, "When summoned: Outfit a random ally with a common item. Round Start: Hone 1, "
                  "then grant your allies +1|+0 this round for each epic or legendary item on your board. Level up: 4 Hones.",
                  abilities=[ab("on_summon", [outfit("random_ally")]), ab("round_start", [hone(), FINE_BUFF])],
                  champion=True, level_up={"counter": "hones", "at_least": 4, "into": "base:gilda_2"}), "anvil", 35),
         art(unit("gilda_2", "Gilda, Master Quartermaster", 3, 4, 5, "Round Start: Hone 2, then grant your allies +1|+0 this round for "
                  "each epic or legendary item on your board. When an item on an ally becomes legendary, grant your allies +1|+1. "
                  "Level up: 10 Hones.",
                  abilities=[ab("round_start", [hone("all_allies", 2), FINE_BUFF]),
                             ab("ally_honed", [perm("all_allies", 1, 1)], conditions=[rolled("legendary")])],
                  champion=True, token=True, level_up={"counter": "hones", "at_least": 10, "into": "base:gilda_3"}), "anvil", 35),
         {"base:gilda": 2, "base:apprentice_fitter": 3, "base:kitted_veteran": 2, "base:grindstone_cart": 2, "base:masters_seal": 3,
          "base:quartermasters_crate": 2, "base:recruit": 3, "base:shieldbearer": 3, "base:duelist": 3, "base:troll": 2, "base:bolt": 3},
         power("relic_quartermasters_ledger", "Quartermaster's Ledger", "Gilda only. Round Start: Outfit your weakest ally with a common item.",
               [ab("round_start", [outfit("weakest_ally")])], rarity="epic"),
         [power("star_gilda_1", "Fresh Stock I", "The first time you summon an ally each round, Outfit it with a common item.",
                [ab("ally_summoned", [outfit("event_unit")], restriction={"per_round": 1})]),
          power("star_gilda_2", "Oiled Edges", "When an item on an ally is Honed, heal that ally 2.",
                [ab("ally_honed", [heal("event_unit", 2)])]),
          power("star_gilda_3", "Fresh Stock III", "The first time you summon an ally each round, Outfit it with a rare item.",
                [ab("ally_summoned", [outfit("event_unit", "rare")], restriction={"per_round": 1})]),
          power("star_gilda_4", "Proven Gear", "When an item on an ally becomes epic or better, draw 1 (once a round).",
                [ab("ally_honed", [draw(1)], conditions=[rolled("epic")], restriction={"per_round": 1})]),
          power("star_gilda_5", "Full Kit", "Game Start: Create a Quartermaster's Crate in hand.",
                [ab("game_start", [{"op": "create", "card": "base:quartermasters_crate"}])]),
          power("star_gilda_6", "Masterwork", "Round Start: Hone 1.", [ab("round_start", [hone()])])],
         "base:kitted_veteran", ("base:item_whetstone", "Whetstone (+2|+0) on Gilda"), "base:quartermasters_crate",
         ["base:apprentice_fitter", "base:masters_seal"],
         ("base:masters_seal", "base:item_thrift_rune", "Your Master's Seals start with Thrift Rune (cost 1 less)"))

# ---------- Peregrine Thimble (Hollowfen, Thimblewick): Talismans and Luck ----------
TALISMAN = "base:talisman"
SHUFFLE = lambda n: {"op": "shuffle_into_deck", "card": TALISMAN, "count": n}
CARDS.extend([
    art(spell("talisman", "Talisman", 0, "burst", "Used the moment you draw it while you have an ally (free; draw a replacement). "
              "Roll a rarity and grant an ally its blessing: common +1|+1 and a keyword, rare +2|+2 and a stronger keyword, epic +3|+3 "
              "and two keywords, legendary +4|+4, three keywords and Barrier.", [{"op": "talisman"}], talisman=True, token=True), "moon", 280),
    art(unit("bead_stringer", "Bead-Stringer", 2, 2, 2, "When summoned: Shuffle 2 Talismans into your deck.",
             abilities=[ab("on_summon", [SHUFFLE(2)])]), "moon", 290),
    art(spell("four_leaf_pouch", "Four-Leaf Pouch", 1, "burst", "Use a Talisman with +2 Luck.", [{"op": "talisman", "luck": 2}]), "moon", 110),
    art(unit("lucky_hound", "Lucky Hound", 3, 3, 3, "Talismans pick me first and roll one rarity higher on me.",
             talisman_magnet=True, talisman_bonus=1), "claw", 45),
    art(unit("hedge_charmwife", "Hedge Charmwife", 4, 3, 5, "When summoned: Shuffle 2 Talismans into your deck.",
             abilities=[ab("on_summon", [SHUFFLE(2)])]), "eye", 300),
    art(spell("lucky_streak", "Lucky Streak", 3, "slow", "Gain 1 Luck for this battle. Use a Talisman on each of up to 2 allies.",
              [{"op": "add_counter", "counter": "luck", "amount": 1}, {"op": "talisman", "count": 2}]), "moon", 50),
])
champion("peregrine", "Peregrine Thimble", "Charm-Weaver", "Hollowfen", "Thimblewick",
         "Peregrine sews charms into hems and pockets. Nobody knows what a charm will do until it is found, and that includes "
         "Peregrine, who considers this the best part.",
         art(unit("peregrine", "Peregrine Thimble", 3, 3, 3, "When summoned: Shuffle 2 Talismans into your deck. "
                  "Talismans pick me first. When a Talisman rolls rare or better, add 1 Fortune Thread. Level up: 3 Fortune Threads.",
                  abilities=[ab("on_summon", [SHUFFLE(2)]),
                             ab("talisman_rolled", [counter("fortune_threads")], conditions=[rolled("rare")])],
                  champion=True, talisman_magnet=True, level_up={"counter": "fortune_threads", "at_least": 3, "into": "base:peregrine_2"}),
             "moon", 290),
         art(unit("peregrine_2", "Peregrine, Weaver of Fortunes", 3, 5, 5, "When I level up: gain 1 Luck, and your Talismans bless one more "
                  "ally. Round Start: Shuffle a Talisman into your deck. Talismans pick me first. When a Talisman rolls rare or better, "
                  "add 1 Fortune Thread. Level up: 6 Fortune Threads.",
                  abilities=[ab("champion_levels_up", [{"op": "add_counter", "counter": "luck", "amount": 1},
                                                       {"op": "add_counter", "counter": "talisman_targets", "amount": 1}],
                                conditions=[SELF_EVENT], restriction={"per_game": 1}),
                             ab("round_start", [SHUFFLE(1)]),
                             ab("talisman_rolled", [counter("fortune_threads")], conditions=[rolled("rare")])],
                  champion=True, token=True, talisman_magnet=True,
                  level_up={"counter": "fortune_threads", "at_least": 6, "into": "base:peregrine_3"}), "moon", 290),
         {"base:peregrine": 2, "base:bead_stringer": 3, "base:four_leaf_pouch": 3, "base:lucky_hound": 2, "base:hedge_charmwife": 2,
          "base:lucky_streak": 2, "base:recruit": 3, "base:shieldbearer": 2, "base:duelist": 3, "base:troll": 3, "base:bolt": 3},
         power("relic_lucky_thimble", "Lucky Thimble", "Peregrine only. Game Start: Gain 1 Luck and shuffle 2 Talismans into your deck.",
               [ab("game_start", [{"op": "add_counter", "counter": "luck", "amount": 1}, SHUFFLE(2)])], rarity="epic"),
         [power("star_peregrine_1", "Lucky Stitch I", "Game Start: Gain 1 Luck.", [ab("game_start", [{"op": "add_counter", "counter": "luck", "amount": 1}])]),
          power("star_peregrine_2", "Safety Net", "Every fourth Talisman rolls at least epic.",
                [ab("game_start", [{"op": "add_counter", "counter": "talisman_pity", "amount": 4}])]),
          power("star_peregrine_3", "Lucky Stitch III", "Game Start: Gain 3 Luck.", [ab("game_start", [{"op": "add_counter", "counter": "luck", "amount": 3}])]),
          power("star_peregrine_4", "Jackpot", "When a Talisman rolls legendary, every other ally gets the same blessing.",
                [ab("game_start", [{"op": "add_counter", "counter": "talisman_legend_all", "amount": 1}])]),
          power("star_peregrine_5", "Silver Lining", "When a Talisman rolls epic or better, draw 1 and heal your Nexus 2.",
                [ab("talisman_rolled", [draw(1), heal("own_nexus", 2)], conditions=[rolled("epic")])]),
          power("star_peregrine_6", "Twice Blessed", "Every Talisman rolls twice and keeps the better result.",
                [ab("game_start", [{"op": "add_counter", "counter": "talisman_rolls", "amount": 1}])])],
         "base:hedge_charmwife", ("base:item_padded_vest", "Padded Vest (+0|+3) on Peregrine"), "base:lucky_streak",
         ["base:bead_stringer", "base:four_leaf_pouch"],
         ("base:four_leaf_pouch", "base:item_thrift_rune", "Your Four-Leaf Pouches start with Thrift Rune (cost 1 less)"))

# Final forms (second level-ups, like tools/level3_forms.py gives every champion).
CARDS.extend([
    art(unit("gilda_3", "Gilda, Arsenal of the Realm", 3, 6, 7, "Round Start: Hone 2 and Outfit your weakest ally with a rare item, then "
             "grant your allies +1|+1 this round for each epic or legendary item on your board. When an item on an ally becomes "
             "legendary, grant your allies +1|+1.",
             abilities=[ab("round_start", [hone("all_allies", 2), outfit("weakest_ally", "rare"),
                                           {"op": "buff", "target": "all_allies", "power": {"count": "fine_items"},
                                            "health": {"count": "fine_items"}, "duration": "round"}]),
                        ab("ally_honed", [perm("all_allies", 1, 1)], conditions=[rolled("legendary")])],
             champion=True, token=True), "anvil", 35),
    art(unit("peregrine_3", "Peregrine, Thread of Fate", 3, 7, 7, "Talismans pick me first. Round Start: Use a Talisman with +2 Luck. "
             "When a Talisman rolls epic or better, draw 1.",
             abilities=[ab("round_start", [{"op": "talisman", "luck": 2}]),
                        ab("talisman_rolled", [draw(1)], conditions=[rolled("epic")])],
             champion=True, token=True, talisman_magnet=True), "moon", 290),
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
    for kind, entries in [("items", ITEMS), ("cards", CARDS), ("powers", POWERS), ("relics", RELICS), ("decks", DECKS),
                          ("champions", CHAMPS), ("constellations", CONSTS)]:
        write_fragment(kind, entries)
