"""Wayfarer stops batch 1 (docs/designs/poc_gap_list.md rows 1-4): stop tiers, ten traders, ten library events,
four burden items, and one trader plus one library event added to every fixed base adventure.

Our own designs and names. Rewrites content/base/stops.json and content/base/items/burden.json; adds the stops
to the base adventures once (skips an adventure that already has them). Re-run after editing the tables below.
"""
import copy
import json
import pathlib

ROOT = pathlib.Path(__file__).resolve().parent.parent
BASE = ROOT / "content" / "base"

TIERS = {
    "id": "base:stop_tiers", "kind": "tiers", "name": "Stop tiers",
    "description": "Non-battle stops roll common, rare or epic. Rarer stops offer more, pay gold and discount prices.",
    "types": ["card", "power", "relic", "item", "champion", "gold", "treasure", "upgrade", "shop", "healer", "trader"],
    "tiers": {
        "common": {"weight": 66},
        "rare": {"weight": 25, "extra_options": 1, "bonus_gold": 10, "heal_bonus": 3, "price_mult": 0.9},
        "epic": {"weight": 9, "extra_options": 1, "bonus_gold": 25, "min_rarity": "rare", "heal_bonus": 6, "price_mult": 0.75},
    },
}

def trader(key, name, region, text, services, art="event", weight=10):
    return {"id": "base:trader_" + key, "kind": "trader", "name": name, "region": region, "description": text,
            "art": art, "weight": weight, "services": services}

TRADERS = [
    trader("turning_wheel", "The Turning Wheel", "Gearhaven",
           "A brass wheel of fortune clicks in a cart. Each spin sells you another chance, and each costs more.",
           [{"service": "reroll", "label": "Buy a reroll", "price": {"gold": 25}, "growth": 2.0},
            {"service": "item", "label": "Tinker a part (choose an item)", "price": {"gold": 45}, "growth": 1.5, "limit": 2, "count": 3}],
           art="steam_vent"),
    trader("ember_keeper", "The Ember Keeper", "Cinderholt",
           "She keeps a coal that never dies. For a price she will set one aside for you.",
           [{"service": "revive", "label": "Bank an ember (a revive)", "price": {"gold": 90}, "limit": 1},
            {"service": "heal", "label": "Warm yourself (heal a quarter)", "price": {"gold": 15}, "percent": 25, "growth": 1.5, "limit": 3}],
           art="healer"),
    trader("reach_pawnbroker", "Pawnbroker of the Reach", "Crimson Reach",
           "Everything has a price here, including the cards in your pack.",
           [{"service": "sell_card", "label": "Pawn a card", "price": {}, "pays": 20, "pays_per_cost": 6, "limit": 2},
            {"service": "sell_card", "label": "Sell every copy of a card", "price": {}, "pays": 10, "pays_per_cost": 3,
             "all_copies": True, "limit": 1}]),
    trader("weeding_woman", "The Weeding Woman", "Hollowfen",
           "She pulls what does not belong, roots and all. It stings a little more every time.",
           [{"service": "cut_card", "label": "Cut every copy of a card", "price": {"nexus": 1}, "growth": 2.0}],
           art="whispering_pit"),
    trader("mirror_smith", "The Mirror-Smith", "Starweald",
           "A smith of glass and starlight hammers out a copy of anything you lay on her anvil.",
           [{"service": "copy_card", "label": "Copy a card (items too)", "price": {"gold": 55}, "growth": 1.5, "limit": 2}],
           art="frozen_shrine"),
    trader("tide_broker", "The Tide Broker", "Saltspire",
           "Trade one gift of the road for something rarer. The tide decides which.",
           [{"service": "trade_power", "label": "Trade a power for a rarer one", "price": {"gold": 30}, "growth": 2.0, "limit": 2}]),
    trader("blood_scrivener", "The Blood Scrivener", "Iron Dominion",
           "He writes in red and asks for ink from your own veins.",
           [{"service": "item", "label": "Pay in blood for an item", "price": {"nexus": 3}, "growth": 2.0, "count": 3},
            {"service": "item", "label": "A champion's seal (champion item)", "price": {"nexus": 5}, "target": "champion", "limit": 1, "count": 3}],
           art="throne_room_door"),
    trader("frost_oracle", "The Frost Oracle", "Frostmere",
           "She reads the ice for you. Every vision costs a little warmth.",
           [{"service": "power", "label": "Pay in warmth for a power", "price": {"nexus": 5}, "growth": 2.0, "count": 3},
            {"service": "max_nexus", "label": "Harden your heart (+3 max Nexus)", "price": {"gold": 40}, "amount": 3, "limit": 1}],
           art="frozen_shrine"),
    trader("rag_and_bone", "Rag-and-Bone Cart", "Thornwild",
           "Cheap cards, every one of them a little broken. Who are you to judge?",
           [{"service": "burden_ware", "label": "Buy a damaged card", "price": {"gold": 8}, "count": 3},
            {"service": "sell_card", "label": "Sell a card", "price": {}, "pays": 15, "pays_per_cost": 4, "limit": 1}]),
    trader("quartermaster", "Wandering Quartermaster", "",
           "An old soldier with a mule full of supplies, and no questions.",
           [{"service": "heal", "label": "Field dressing (heal half)", "price": {"gold": 30}, "percent": 50, "limit": 1},
            {"service": "max_nexus", "label": "Spare plate (+2 max Nexus)", "price": {"gold": 35}, "amount": 2, "growth": 2.0, "limit": 2},
            {"service": "reroll", "label": "Supply chit (a reroll)", "price": {"gold": 35}, "growth": 2.0, "limit": 2}],
           art="wayside_shrine", weight=14),
]

BURDENS = [
    {"id": "base:item_burden_rust", "name": "Rust", "rarity": "common", "archetype": "burden", "applies_to": ["unit"],
     "text": "-1|+0. A damaged card from a cheap trader.", "power": -1},
    {"id": "base:item_burden_lead_boots", "name": "Lead Boots", "rarity": "common", "archetype": "burden", "applies_to": ["unit"],
     "text": "Costs 1 more. A damaged card from a cheap trader.", "cost": 1},
    {"id": "base:item_burden_cracked_vial", "name": "Cracked Vial", "rarity": "common", "archetype": "burden", "applies_to": ["spell"],
     "text": "Costs 1 more. A damaged card from a cheap trader.", "cost": 1},
    {"id": "base:item_burden_bent_nail", "name": "Bent Nail", "rarity": "common", "archetype": "burden", "applies_to": ["equipment", "landmark"],
     "text": "Costs 1 more. A damaged card from a cheap trader.", "cost": 1},
]

def _enemy(adv_id, node_id):
    for f in [BASE / "adventures.json", *sorted((BASE / "adventures").glob("*.json"))]:
        for a in json.load(open(f, encoding="utf-8"))["adventures"]:
            if a["id"] == adv_id:
                for n in a["nodes"]:
                    if n["id"] == node_id:
                        foe = copy.deepcopy(n["enemy"])
                        foe.pop("effect", None)
                        return foe
    raise KeyError((adv_id, node_id))

def event(key, name, region, text, options, art="event"):
    return {"id": "base:event_" + key, "kind": "event", "name": name, "region": region, "description": text,
            "event": {"text": text, "art": art, "options": options}}

LEAVE = {"label": "Walk on", "reward": {}}

def events():
    duel = _enemy("base:adv_ashen_road", "c2")
    duel["nexus"] = 10
    ruins = _enemy("base:adv_frostmere", "c2")
    return [
        event("duelists_circle", "Duelist's Circle", "Crimson Reach",
              "A ring of torches and a fighter who has never lost. Beat them and their patron pays well.",
              [{"label": "Step into the ring (a battle for a rare power)",
                "fight": {"name": "The Undefeated", "enemy": duel, "reward": {"gold": 20, "choose": "power", "min_rarity": "rare"}}},
               LEAVE]),
        event("gamblers_cup", "The Gambler's Cup", "Saltspire",
              "Three cups, one coin, and a grin that has cheated better travellers than you.",
              [{"label": "Bet 30 gold", "cost": {"gold": 30},
                "outcomes": [{"weight": 45, "label": "win 80 gold", "text": "The coin was under your cup!", "reward": {"gold": 80}},
                             {"weight": 40, "label": "get 10 back", "text": "Close. He tosses you a few coins for your trouble.", "reward": {"gold": 10}},
                             {"weight": 15, "label": "a relic instead", "text": "He pays in trinkets instead of coin.", "reward": {"choose": "relic", "count": 2}}]},
               LEAVE]),
        event("brass_key", "The Hanged Key", "Gearhaven",
              "A brass key hangs from a dead lantern. Somewhere on this road there is a lock it fits.",
              [{"label": "Take the key (a locked vault may open later)", "flags": ["brass_key"],
                "text": "The key is warm in your hand.", "reward": {"gold": 5}},
               {"label": "Melt it down (15 gold)", "reward": {"gold": 15}}]),
        event("locked_vault", "The Locked Vault", "Gearhaven",
              "A vault door with a brass lock, sealed for a hundred years.",
              [{"label": "Open it with the brass key (a relic)", "requires": {"flag": "brass_key", "hint": "You need the key from the hanged lantern."},
                "flags": ["vault_opened"], "reward": {"choose": "relic", "count": 3}},
               {"label": "Pry at the hinges (lose 4 Nexus health)", "cost": {"nexus": 4},
                "outcomes": [{"weight": 50, "label": "it gives", "text": "The hinges give way.", "reward": {"choose": "item", "count": 3}},
                             {"weight": 50, "label": "nothing", "text": "The door does not move.", "reward": {}}]},
               LEAVE]),
        event("rime_hermit", "The Rime Hermit", "Frostmere",
              "An old hermit recognises the cold in your champion's eyes and offers a gift.",
              [{"label": "Accept the gift (champion item)", "requires": {"region": "Frostmere"},
                "reward": {"choose": "item", "target": "champion", "count": 3}},
               {"label": "Share a meal (heal 6)", "reward": {"heal": 6}}]),
        event("blood_altar", "The Blood Altar", "Crimson Reach",
              "The altar drinks. What it gives back depends on its mood.",
              [{"label": "Bleed on it (lose 4 Nexus health)", "cost": {"nexus": 4},
                "outcomes": [{"weight": 70, "label": "a power", "text": "The altar is pleased.", "reward": {"choose": "power"}},
                             {"weight": 30, "label": "an epic power", "text": "The altar is delighted.", "reward": {"choose": "power", "min_rarity": "epic"}}]},
               LEAVE]),
        event("stargazer", "The Stargazer", "Starweald",
              "She only speaks to travellers already marked by the road's gifts.",
              [{"label": "Show her your gifts (needs 3 powers: an epic power)", "requires": {"powers": 3},
                "reward": {"choose": "power", "min_rarity": "epic"}},
               {"label": "Ask for directions (a card)", "reward": {"choose": "card"}}]),
        event("smuggler", "The Smuggler's Hold", "Saltspire",
              "Crates of contraband. The smuggler wants coin up front.",
              [{"label": "Pay 50 gold (choose from 4 items)", "cost": {"gold": 50}, "requires": {"gold": 50},
                "reward": {"choose": "item", "count": 4}},
               {"label": "Report him (20 gold reward)", "reward": {"gold": 20}}]),
        event("old_battlefield", "The Old Battlefield", "Thornwild",
              "The dead here still stand guard over a fallen captain's treasure.",
              [{"label": "Fight the guard (a battle for a relic)",
                "fight": {"name": "Barrow Guard", "enemy": ruins, "reward": {"choose": "relic", "count": 2}}},
               {"label": "Pick over the edges (a card)", "reward": {"choose": "card"}}]),
        event("crossroads_reader", "The Crossroads Reader", "Hollowfen",
              "A fortune teller lays out two cards: the Bold Road and the Careful Road.",
              [{"label": "The Bold Road (+1 max Nexus later pays off)", "flags": ["fate_bold"], "no_flags_note": "",
                "text": "She nods. 'Fortune favours you, for now.'", "reward": {"max_nexus": 1}},
               {"label": "The Careful Road (heal 5)", "flags": ["fate_careful"], "text": "She smiles. 'Wise.'", "reward": {"heal": 5}},
               {"label": "A second reading (needs a road chosen before: a rare power)",
                "requires": {"flag": "fate_bold", "hint": "Choose the Bold Road at a reader first."},
                "reward": {"choose": "power", "min_rarity": "rare"}}]),
    ]

def _clean(evts):
    for e in evts:
        for o in e["event"]["options"]:
            o.pop("no_flags_note", None)
    return evts

# One trader and one library event join every fixed base adventure, next to an existing middle stop: the new stop
# copies that stop's column (x), takes a free row, leads where it leads, and every stop leading to it also leads to
# the new one. Routes stay loop-free and every stop stays reachable.
ADVENTURE_PICKS = {}   # adventure id -> (trader key, event key); filled in order below
ORDER_T = [t["id"] for t in TRADERS]

def _free_row(nodes, x):
    taken = {n["y"] for n in nodes if n["x"] == x}
    for y in [4, 0, 3, 1, 2] + list(range(5, 21)):
        if y not in taken:
            return y
    return None

def _add_sibling(adv, new, avoid=()):
    nodes = adv["nodes"]
    by_id = {n["id"]: n for n in nodes}
    parents = {}
    for n in nodes:
        for x in n["next"]:
            parents.setdefault(x, []).append(n["id"])
    xs = sorted({n["x"] for n in nodes})
    mid = xs[len(xs) // 2]
    # never right after the opening's support stop, so the first branch of the road stays as authored,
    # nor right after a mid-boss, whose next stops are authored as the road's second half
    opening = {n["id"] for n in nodes if n["type"] in ("champion", "boss")}
    candidates = [n for n in nodes if n["type"] in ("event", "shop", "healer", "card", "gold", "item", "power", "relic")
                  and n["id"] in parents and n["next"] and n["id"] not in avoid
                  and not any(p in opening for p in parents[n["id"]])]
    candidates.sort(key=lambda n: (abs(n["x"] - mid), n["id"]))
    for c in candidates:
        y = _free_row(nodes, c["x"])
        if y is None:
            continue
        new.update({"x": c["x"], "y": y, "next": list(c["next"])})
        nodes.append(new)
        for p in parents[c["id"]]:
            by_id[p]["next"].append(new["id"])
        return c["id"]
    return None

def add_to_adventures(evts):
    files = [BASE / "adventures.json", *sorted((BASE / "adventures").glob("*.json"))]
    i = 0
    for f in files:
        doc = json.load(open(f, encoding="utf-8"))
        changed = False
        for adv in doc["adventures"]:
            ids = {n["id"] for n in adv["nodes"]}
            if "wf_trader" in ids:
                i += 1
                continue
            t = TRADERS[i % len(TRADERS)]
            e = evts[(i * 3) % len(evts)]
            i += 1
            used = _add_sibling(adv, {"id": "wf_trader", "type": "trader", "name": t["name"], "trader": t["id"],
                                       "description": t["description"]})
            ev = {"id": "wf_event", "type": "event", "name": e["name"], "description": e["description"],
                  "event": copy.deepcopy(e["event"])}
            _add_sibling(adv, ev, avoid=(used, "wf_trader"))
            changed = True
        if changed:
            f.write_text(json.dumps(doc, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")

def keep_first_adventure_plain():
    """The first adventure rolls no stop tiers (stop_tiers false), so a new player meets plain stops."""
    p = BASE / "adventures.json"
    doc = json.load(open(p, encoding="utf-8"))
    for a in doc["adventures"]:
        if a["id"] == "base:adv_ashen_road" and "stop_tiers" not in a:
            items = list(a.items())
            i = [k for k, _ in items].index("difficulty")
            items.insert(i + 1, ("stop_tiers", False))
            a.clear()
            a.update(items)
    p.write_text(json.dumps(doc, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")

def main():
    evts = _clean(events())
    doc = {"schema_version": 1, "stops": [TIERS] + TRADERS + evts}
    (BASE / "stops.json").write_text(json.dumps(doc, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    (BASE / "items").mkdir(exist_ok=True)
    (BASE / "items" / "burden.json").write_text(json.dumps({"schema_version": 1, "items": BURDENS}, indent=2) + "\n", encoding="utf-8")
    add_to_adventures(evts)
    keep_first_adventure_plain()
    print("stops:", len(doc["stops"]), "burden items:", len(BURDENS))

if __name__ == "__main__":
    main()
