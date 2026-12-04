"""Roster batch 4 source (0.23): two original champions in playstyles Thomas asked for: Oren Ashmask, a shapeshifter who wears a
different beast mask each round, and Brisa Hollowell, a protector who grows stronger by casting spells on her allies.
Original names, text and art. Kept as a reference; the JSON wins after tuning."""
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


def mask(level):
    """Oren's mask ability: a random beast form until Round End, counted for his level-up."""
    sfx = "" if level == 1 else "_2"
    opts = [[{"op": "transform", "target": "self", "card": "base:oren%s_%s" % (sfx, f)}] for f in ("stag", "serpent", "bear")]
    out = [{"op": "choose_random", "options": opts}, counter("masks_worn")]
    if level == 2:
        out.append(temp("other_allies", 1, 0))
    return out

def form(id, name, p, h, kw, text, abilities, back):
    c = unit(id, name, 3, p, h, text + " Round End: I take off the mask.", kw=kw,
             abilities=abilities + [ab("round_end", [{"op": "transform", "target": "self", "card": back}])], champion=True, token=True)
    if back == "base:oren":
        # Level-ups are checked after each action, when Oren is already masked, so the masks carry the level-up too.
        c["level_up"] = {"counter": "masks_worn", "at_least": 4, "into": "base:oren_2"}
    return art(c, "horns", 35)

# ---------- Oren Ashmask (Thornwild): shapeshifting ----------
CARDS.extend([
    form("oren_stag", "Oren, Stag Mask", 4, 3, ["overwhelm"], "When I attack, deal 1 to all enemies.",
         [ab("on_attack", [dmg("all_enemies", 1)])], "base:oren"),
    form("oren_serpent", "Oren, Serpent Mask", 3, 3, ["elusive"], "When I strike the enemy Nexus, draw 1 and heal your Nexus 2.",
         [ab("on_nexus_strike", [{"op": "draw", "amount": 1}, {"op": "heal", "target": "own_nexus", "amount": 2}])], "base:oren"),
    form("oren_bear", "Oren, Bear Mask", 3, 6, ["tough", "challenger"], "When I block, grant me +2|+0 this round.",
         [ab("on_block", [temp("self", 2, 0)])], "base:oren"),
    form("oren_2_stag", "Oren, Great Stag", 6, 5, ["overwhelm", "quick_attack"], "When I attack, deal 2 to all enemies.",
         [ab("on_attack", [dmg("all_enemies", 2)])], "base:oren_2"),
    form("oren_2_serpent", "Oren, Great Serpent", 5, 5, ["elusive", "lifesteal"], "When I strike the enemy Nexus, draw 1 and heal your Nexus 3.",
         [ab("on_nexus_strike", [{"op": "draw", "amount": 1}, {"op": "heal", "target": "own_nexus", "amount": 3}])], "base:oren_2"),
    form("oren_2_bear", "Oren, Great Bear", 5, 9, ["tough", "challenger", "regeneration"], "When I block, grant me +3|+0 this round.",
         [ab("on_block", [temp("self", 3, 0)])], "base:oren_2"),
    art(unit("mask_carver", "Mask Carver", 2, 2, 3, "When summoned: add 1 mask worn (counts for Oren's level-up).",
             abilities=[ab("on_summon", [counter("masks_worn")])]), "horns", 60),
    art(spell("spirit_call", "Spirit Call", 1, "burst", "Grant an ally +1|+1 this round. Add 1 mask worn.",
              [temp("chosen", 1, 1), counter("masks_worn")], "ally_unit"), "horns", 60),
    art(unit("thornwild_elk", "Thornwild Elk", 3, 3, 4, "", kw=["overwhelm"]), "horns", 80),
    art(spell("wild_stampede", "Wild Stampede", 4, "slow", "Deal 1 to all enemies, then grant your allies +1|+0 this round.",
              [dmg("all_enemies", 1), temp("all_allies", 1, 0)]), "horns", 80),
])
champion("oren", "Oren Ashmask", "Ashmask", "Thornwild",
         "A wanderer who carves beast masks from storm-felled trees. Each round he wears a different one, and becomes it.", {},
         art(unit("oren", "Oren Ashmask", 3, 3, 3,
                  "When summoned and at Round Start: I put on a random mask until Round End (Stag, Serpent or Bear). Level up: 4 masks worn.",
                  abilities=[ab("on_summon", mask(1)), ab("round_start", mask(1))],
                  champion=True, level_up={"counter": "masks_worn", "at_least": 4, "into": "base:oren_2"}), "horns", 35),
         art(unit("oren_2", "Oren, Mask-Sworn", 3, 5, 5,
                  "When summoned and at Round Start: I put on a random great mask until Round End and grant my other allies +1|+0 this round.",
                  abilities=[ab("on_summon", mask(2)), ab("round_start", mask(2))],
                  champion=True, token=True), "horns", 35),
         {"base:oren": 2, "base:mask_carver": 3, "base:spirit_call": 3, "base:thornwild_elk": 3, "base:wild_stampede": 2,
          "base:steppe_hound": 3, "base:ranger": 3, "base:troll": 2, "base:brute": 2, "base:ward": 2},
         power("relic_carved_antler", "Carved Antler", "Oren only. Game Start: Create a Spirit Call in hand.",
               [ab("game_start", [{"op": "create", "card": "base:spirit_call"}])], rarity="epic"),
         [power("star_oren_1", "Wild Heart I", "Game Start: Add 1 mask worn.",
                [ab("game_start", [counter("masks_worn")])]),
          power("star_oren_3", "Wild Heart III", "Game Start: Add 2 masks worn and create a Spirit Call in hand.",
                [ab("game_start", [counter("masks_worn", 2), {"op": "create", "card": "base:spirit_call"}])]),
          power("star_oren_6", "Pack Leader", "Round Start: Grant your champions +1|+1.",
                [ab("round_start", [perm("ally_champions", 1, 1)])])],
         "base:thornwild_elk", "base:wild_stampede", "base:power_war_banner")

# ---------- Brisa Hollowell (Hollowmere): protecting allies ----------
ON_ALLY = [{"type": "event_unit_is_ally"}]
CARDS.extend([
    art(unit("hearth_guard", "Hearth Guard", 2, 2, 3, "When you cast a spell on me, heal your Nexus 2.",
             abilities=[ab("spell_cast", [{"op": "heal", "target": "own_nexus", "amount": 2}], conditions=[{"type": "not", "condition": {"type": "event_is_other"}}])]), "sun", 45),
    art(spell("warm_meal", "Warm Meal", 1, "burst", "Heal an ally 3 and grant it +0|+2 this round.",
              [{"op": "heal", "target": "chosen", "amount": 3}, temp("chosen", 0, 2)], "ally_unit"), "sun", 45),
    art(spell("stand_together", "Stand Together", 2, "burst", "Grant an ally Barrier this round and heal your Nexus 2.",
              [{"op": "grant_keyword", "target": "chosen", "keyword": "barrier", "duration": "round"}, {"op": "heal", "target": "own_nexus", "amount": 2}], "ally_unit"), "sun", 30),
    art(unit("village_lookout", "Village Lookout", 1, 1, 3, "Round Start: Heal your Nexus 1.",
             abilities=[ab("round_start", [{"op": "heal", "target": "own_nexus", "amount": 1}])]), "sun", 30),
    art(spell("unbroken_promise", "Unbroken Promise", 3, "fast", "Grant an ally +2|+2 and Tough this round.",
              [temp("chosen", 2, 2), {"op": "grant_keyword", "target": "chosen", "keyword": "tough", "duration": "round"}], "ally_unit"), "sun", 30),
])
champion("brisa", "Brisa Hollowell", "Hearthwarden", "Hollowmere",
         "The village's quiet guardian. Every time she steps in for someone, she gets a little harder to knock down.", {},
         art(unit("brisa", "Brisa Hollowell", 3, 2, 4,
                  "When you cast a spell on an ally, grant it +0|+1, heal your Nexus 1 and add 1 Bond. Level up: 4 Bond.",
                  abilities=[ab("spell_cast", [perm("event_unit", 0, 1), {"op": "heal", "target": "own_nexus", "amount": 1}, counter("bond")], conditions=ON_ALLY)],
                  champion=True, level_up={"counter": "bond", "at_least": 4, "into": "base:brisa_2"}), "sun", 15),
         art(unit("brisa_2", "Brisa, Hearthwarden", 3, 4, 6,
                  "When you cast a spell on an ally, grant it +1|+1 and Barrier this round. Round Start: Heal all allies 2 and your Nexus 2.",
                  kw=["tough", "challenger"],
                  abilities=[ab("spell_cast", [temp("event_unit", 1, 1), {"op": "grant_keyword", "target": "event_unit", "keyword": "barrier", "duration": "round"}], conditions=ON_ALLY),
                             ab("round_start", [{"op": "heal", "target": "all_allies", "amount": 2}, {"op": "heal", "target": "own_nexus", "amount": 2}])],
                  champion=True, token=True), "sun", 15),
         {"base:brisa": 2, "base:hearth_guard": 3, "base:warm_meal": 3, "base:stand_together": 3, "base:village_lookout": 3,
          "base:unbroken_promise": 2, "base:shieldbearer": 3, "base:ward": 2, "base:troll": 2, "base:scarred_veteran": 2},
         power("relic_hearthstone_charm", "Hearthstone Charm", "Brisa only. Game Start: Create a Warm Meal in hand.",
               [ab("game_start", [{"op": "create", "card": "base:warm_meal"}])], rarity="epic"),
         [power("star_brisa_1", "Shelter I", "When you cast a spell on an ally, heal your Nexus 1. Once per round.",
                [ab("spell_cast", [{"op": "heal", "target": "own_nexus", "amount": 1}], conditions=ON_ALLY, restriction={"per_round": 1})]),
          power("star_brisa_3", "Shelter III", "When you cast a spell on an ally, heal your Nexus 1 and grant it +0|+1. Twice per round.",
                [ab("spell_cast", [{"op": "heal", "target": "own_nexus", "amount": 1}, perm("event_unit", 0, 1)], conditions=ON_ALLY, restriction={"per_round": 2})]),
          power("star_brisa_6", "Everyone Comes Home", "Round Start: Heal all allies 2.",
                [ab("round_start", [{"op": "heal", "target": "all_allies", "amount": 2}])])],
         "base:hearth_guard", "base:unbroken_promise", "base:power_thick_hide")

NEW_POOL_CARDS = ["base:mask_carver", "base:spirit_call", "base:thornwild_elk", "base:wild_stampede",
                  "base:hearth_guard", "base:warm_meal", "base:stand_together", "base:village_lookout", "base:unbroken_promise"]

CHAMPS[0]["support_cards"] = ["base:mask_carver", "base:thornwild_elk"]
CHAMPS[1]["support_cards"] = ["base:hearth_guard", "base:warm_meal"]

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
