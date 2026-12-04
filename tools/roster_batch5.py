"""Roster batch 5 source (0.29): the first batch of the original archetype expansion. Two new champions in
archetypes the roster did not have yet, designed fresh (original names, numbers, text and art; no card is a port of
any existing game's card):
  Idris Vellum (the Hushed Stacks): deck-burn. Unwrites the enemy's deck and wins outright when it runs dry.
  Sefa Lanternwake (Embervault): revive. Brings fallen allies back at Round End.
Kept as a reference; the JSON wins after tuning."""
import json

B = "content/base/"

def unit(id, name, cost, p, h, text="", kw=(), abilities=(), **extra):
    c = {"id": "base:" + id, "name": name, "type": "unit", "cost": cost, "power": p, "health": h,
         "keywords": list(kw), "abilities": list(abilities)}
    if text:
        c["text"] = text
    c.update(extra)
    return c

def spell(id, name, cost, speed, text, effects, target=None, **extra):
    c = {"id": "base:" + id, "name": name, "type": "spell", "cost": cost, "speed": speed, "text": text, "effects": effects}
    if target:
        c["target"] = target
    c.update(extra)
    return c

def ab(trigger, effects, conditions=None, restriction=None):
    a = {"trigger": trigger, "effects": effects}
    if conditions:
        a["conditions"] = conditions
    if restriction:
        a["restriction"] = restriction
    return a

def power(id, name, text, abilities, rarity="legendary", **extra):
    p = {"id": "base:" + id, "name": name, "rarity": rarity, "text": text, "abilities": abilities}
    p.update(extra)
    return p

CARDS, POWERS, RELICS, DECKS, CHAMPS, CONSTS = [], [], [], [], [], []

def champion(key, name, title2, region, desc, unlock, card1, card2, starter, relic, stars, level5_card, star5_card, bonus):
    cid = "base:champ_" + key
    CARDS.extend([card1, card2])
    DECKS.append({"id": "base:starter_" + key, "name": "%s (starter)" % title2, "champion": card1["id"], "format": "starter", "cards": starter})
    relic["champion"] = cid
    RELICS.append(relic)
    for s in stars:
        s["kind"] = "star_power"
        s["champion"] = cid
        POWERS.append(s)
    CHAMPS.append({"id": cid, "name": name, "card": card1["id"], "region": region, "description": desc,
                   "starter_deck": "base:starter_" + key, "progression": "base:default_levels",
                   "signature_relic": relic["id"], "unlock": unlock,
                   "level_rewards": [
                       {"level": 5, "reward": {"cards": [level5_card]}, "text": "Add a %s to the starting deck" % next(c["name"] for c in CARDS if c["id"] == level5_card)},
                       {"level": 9, "reward": {"relics": [relic["id"]]}, "text": "Unlock the %s relic" % relic["name"]}]})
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

def counter(name, amount=1):
    return {"op": "add_counter", "counter": name, "amount": amount}

def perm(target, p, h):
    return {"op": "buff", "target": target, "power": p, "health": h, "duration": "permanent"}

def art(card, motif, hue):
    card["art"] = {"motif": motif, "hue": hue}
    return card

def dmg(target, n):
    return {"op": "damage", "target": target, "amount": n}

def temp(target, p, h):
    return {"op": "buff", "target": target, "power": p, "health": h, "duration": "round"}

def forge(target, n=1):
    return {"op": "forge", "target": target, "amount": n}



PAGES = "pages_unwritten"
REKINDLED = "rekindled"

def mill(n):
    return [{"op": "mill", "side": "enemy", "amount": n}, counter(PAGES, n)]

DECK_EMPTY = [{"type": "compare", "left": {"count": "enemy_deck"}, "op": "<=", "right": 0}]
HAS_DEAD = [{"type": "compare", "left": {"count": "dead_allies"}, "op": ">=", "right": 1}]

# ---------- Idris Vellum (the Hushed Stacks): deck-burn and an outright win ----------
CARDS.extend([
    art(unit("margin_scribbler", "Margin Scribbler", 1, 1, 2, "When summoned: The enemy discards the top card of their deck.",
             abilities=[ab("on_summon", mill(1))]), "eye", 260),
    art(spell("blot_out", "Blot Out", 3, "burst", "The enemy discards the top 2 cards of their deck.", mill(2)), "spiral", 260),
    art(unit("ink_wraith", "Ink Wraith", 3, 2, 3, "When I strike the enemy Nexus, the enemy discards the top card of their deck.",
             kw=["elusive"], abilities=[ab("on_nexus_strike", mill(1))]), "eye", 275),
    art(spell("lost_chapter", "Lost Chapter", 4, "slow",
              "The enemy discards the top 2 cards of their deck. If 10 or fewer are left, draw 2.",
              mill(2) + [{"op": "sequence", "effects": [{"op": "draw", "amount": 2}],
                          "conditions": [{"type": "compare", "left": {"count": "enemy_deck"}, "op": "<=", "right": 10}]}]), "spiral", 250),
    art(unit("hush_warden", "Hush Warden", 2, 1, 4,
             "Round Start: If the enemy has 15 or fewer cards in their deck, grant me +1|+0.", kw=["tough"],
             abilities=[ab("round_start", [perm("self", 1, 0)],
                           conditions=[{"type": "compare", "left": {"count": "enemy_deck"}, "op": "<=", "right": 15}])]), "eye", 240),
])
champion("idris", "Idris Vellum", "Unwriter", "The Hushed Stacks",
         "The last archivist of a library that writes itself. She reads a story to its end by tearing out the pages between.", {},
         art(unit("idris", "Idris Vellum", 3, 2, 4,
                  "When summoned: The enemy discards the top card of their deck. Level up: 10 of their cards discarded by your cards.",
                  abilities=[ab("on_summon", mill(1))],
                  champion=True, level_up={"counter": PAGES, "at_least": 10, "into": "base:idris_2"}), "eye", 255),
         art(unit("idris_2", "Idris, Last Reader", 3, 4, 6,
                  "Round Start: The enemy discards the top card of their deck. Round End: If their deck is empty, you win.",
                  kw=["tough"],
                  abilities=[ab("round_start", mill(1)),
                             ab("round_end", [{"op": "win_game", "reason": "the last page"}], conditions=DECK_EMPTY)],
                  champion=True, token=True), "eye", 255),
         {"base:idris": 2, "base:margin_scribbler": 3, "base:blot_out": 2, "base:ink_wraith": 3, "base:hush_warden": 3,
          "base:lost_chapter": 2, "base:shieldbearer": 3, "base:scribe": 2, "base:moth": 3, "base:ward": 2},
         power("relic_torn_folio", "Torn Folio", "Idris only. Game Start: The enemy discards the top 2 cards of their deck.",
               [ab("game_start", mill(2))], rarity="epic"),
         [power("star_idris_1", "Unwritten I", "Game Start: The enemy discards the top card of their deck.",
                [ab("game_start", mill(1))]),
          power("star_idris_3", "Unwritten III", "Game Start: The enemy discards the top 2 cards of their deck. Create a Blot Out in hand.",
                [ab("game_start", mill(2) + [{"op": "create", "card": "base:blot_out"}])]),
          power("star_idris_6", "The Final Page", "Round End: If the enemy has 5 or fewer cards in their deck, they discard 1 more.",
                [ab("round_end", mill(1), conditions=[{"type": "compare", "left": {"count": "enemy_deck"}, "op": "<=", "right": 5}])])],
         "base:hush_warden", "base:lost_chapter", "base:power_quick_study")

# ---------- Sefa Lanternwake (Embervault): bringing the fallen back ----------
CARDS.extend([
    art(unit("kindling_acolyte", "Kindling Acolyte", 1, 1, 2, "Last Breath: Heal your Nexus 2.", kw=["last_breath"],
             abilities=[ab("on_death", [{"op": "heal", "target": "own_nexus", "amount": 2}])]), "lantern", 30),
    art(spell("second_dawn", "Second Dawn", 2, "slow", "Revive your most recently dead ally. Add 1 Rekindled.",
              [{"op": "revive", "count": 1}, counter(REKINDLED)]), "flame", 35),
    art(spell("pyre_offering", "Pyre Offering", 2, "fast", "Kill an ally, then draw 2.",
              [{"op": "kill", "target": "chosen"}, {"op": "draw", "amount": 2}], "ally_unit"), "flame", 20),
    art(unit("ember_pilgrim", "Ember Pilgrim", 2, 2, 2,
             "When summoned: If an ally has died this battle, grant me +2|+2.",
             abilities=[ab("on_summon", [perm("self", 2, 2)], conditions=[{"type": "counter_at_least", "counter": "allies_died", "value": 1}])]), "lantern", 40),
    art(unit("flicker_moth", "Flicker Moth", 2, 2, 1, "Last Breath: Shuffle a Flicker Moth into your deck.", kw=["elusive", "last_breath"],
             abilities=[ab("on_death", [{"op": "shuffle_into_deck", "card": "base:flicker_moth"}])]), "lantern", 45),
])
champion("sefa", "Sefa Lanternwake", "Lanternwake", "Embervault",
         "Keeper of the vault where no flame is allowed to go out. She carries one more lantern than she has company, just in case.", {},
         art(unit("sefa", "Sefa Lanternwake", 3, 3, 4,
                  "Round End: If an ally has died, revive the most recent one and add 1 Rekindled. Level up: 2 Rekindled.",
                  abilities=[ab("round_end", [{"op": "revive", "count": 1}, counter(REKINDLED)], conditions=HAS_DEAD)],
                  champion=True, level_up={"counter": REKINDLED, "at_least": 2, "into": "base:sefa_2"}), "lantern", 25),
         art(unit("sefa_2", "Sefa, Undimmed", 3, 5, 6,
                  "Round End: Revive the 2 most recent dead allies. When an ally is summoned, grant it +1|+0.",
                  abilities=[ab("round_end", [{"op": "revive", "count": 2}, counter(REKINDLED, 2)], conditions=HAS_DEAD),
                             ab("ally_summoned", [perm("event_unit", 1, 0)])],
                  champion=True, token=True), "lantern", 25),
         {"base:sefa": 2, "base:kindling_acolyte": 3, "base:second_dawn": 2, "base:pyre_offering": 3, "base:ember_pilgrim": 3,
          "base:flicker_moth": 3, "base:bone_wisp": 3, "base:steppe_hound": 2, "base:scarred_veteran": 2, "base:fen_revenant": 2},
         power("relic_ever_lit_wick", "Ever-lit Wick", "Sefa only. Game Start: Create a Second Dawn in hand.",
               [ab("game_start", [{"op": "create", "card": "base:second_dawn"}])], rarity="epic"),
         [power("star_sefa_1", "Kept Flame I", "Game Start: Add 1 Rekindled.",
                [ab("game_start", [counter(REKINDLED)])]),
          power("star_sefa_3", "Kept Flame III", "Game Start: Add 2 Rekindled. When an ally dies, heal your Nexus 1. Once per round.",
                [ab("game_start", [counter(REKINDLED, 2)]),
                 ab("ally_dies", [{"op": "heal", "target": "own_nexus", "amount": 1}], restriction={"per_round": 1})]),
          power("star_sefa_6", "No One Left Behind", "Round Start: If an ally has died, revive the most recent one.",
                [ab("round_start", [{"op": "revive", "count": 1}], conditions=HAS_DEAD)])],
         "base:ember_pilgrim", "base:second_dawn", "base:power_thick_hide")

NEW_POOL_CARDS = ["base:margin_scribbler", "base:blot_out", "base:ink_wraith", "base:lost_chapter", "base:hush_warden",
                  "base:kindling_acolyte", "base:second_dawn", "base:pyre_offering", "base:ember_pilgrim", "base:flicker_moth"]

CHAMPS[0]["support_cards"] = ["base:margin_scribbler", "base:hush_warden"]
CHAMPS[1]["support_cards"] = ["base:kindling_acolyte", "base:ember_pilgrim"]

# Every champion gets the level 13 Champion's Crest like the earlier batches.
for c in CHAMPS:
    c["level_rewards"].append({"level": 13, "reward": {"items": [{"card": c["card"], "item": "base:item_champions_crest"}]},
                               "text": "Your champion cards start with Champion's Crest (+1|+1 and Tough)"})

# ---------- write ----------
def add(kind, entries):
    path = B + kind + ".json"
    doc = json.load(open(path))
    have = {e["id"] for e in doc[kind]}
    new = [e for e in entries if e["id"] not in have]
    doc[kind].extend(new)
    json.dump(doc, open(path, "w"), indent=2, ensure_ascii=False)
    open(path, "a").write("\n")
    print(kind, "+", len(new))

if __name__ == "__main__":
    add("cards", CARDS)
    add("powers", POWERS)
    add("relics", RELICS)
    add("decks", DECKS)
    add("champions", CHAMPS)
    add("constellations", CONSTS)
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
