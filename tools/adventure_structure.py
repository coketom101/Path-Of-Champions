"""Gives every base adventure the standard structure (Thomas, 2026-12-04).

1. Opening: a power pick at the very start ("Starting Boon"), then one battle you cannot skip (the adventure's old
   first battle, or a choice of two battles), then a support champion ("Sworn Ally") whose support cards arrive
   with an item each (reward "support_items").
2. A mid-boss (a boss stop with more stops after it) whose reward is gold, a champion item and then a power.
   Adventures without one get a new mid-boss after their first shop.
3. At least one stop that puts items on your champions (an "item" stop with reward target "champion").

The check lives in src/adventure/adventure_structure.gd (AdventureStructure.check), which the tests run on every
base adventure; the studio's map editor has a button that applies the opening and mid-boss rewards to a custom map.
This script was run once on content/base/adventures.json; it skips adventures that already have the opening.
The JSON stays the source of truth: tune it by hand afterwards.
Run: python tools/adventure_structure.py
"""
import json
import os

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PATH = os.path.join(ROOT, "content", "base", "adventures.json")

BOON = "boon0"
ALLY = "ally0"
MIDBOSS_REWARD_THEN = {"choose": "power"}

# Adventures with no mid-boss get one after this stop (a single stop every route passes through).
NEW_MIDBOSSES = {
    "base:adv_ashen_road": ("d1", {"id": "mid1", "type": "boss", "name": "The Ember Sentinel",
                                    "description": "Mid-boss: a burning guard bars the road. Beat it for a champion item and a power.",
                                    "enemy": {"deck": "base:starter_skarn", "nexus": 8,
                                              "personality": "aggressive"}, "reward": {"gold": 25}}),
    "base:adv_nightmare_ashen_road": ("d1", {"id": "mid1", "type": "boss", "name": "The Ember Sentinel",
                                             "description": "Mid-boss: a burning guard bars the road. Beat it for a champion item and a power.",
                                             "enemy": {"deck": "base:starter_skarn", "nexus": 10,
                                                       "personality": "aggressive"}, "reward": {"gold": 25}}),
    "base:adv_frostmere": ("d1", {"id": "mid1", "type": "boss", "name": "The Frost Herald",
                                  "description": "Mid-boss: the Matron's herald tests every traveller. Beat it for a champion item and a power.",
                                  "enemy": {"deck": "base:starter_tova", "nexus": 8,
                                            "personality": "control"}, "reward": {"gold": 25}}),
}

# Stops that become champion item stops (an existing item stop, or a stop the new opening makes redundant).
CHAMPION_ITEM_STOPS = {
    "base:adv_ashen_road": "b1",            # was a power altar: the opening now gives a power
    "base:adv_nightmare_ashen_road": "b1",
    "base:adv_frostmere": "b1",             # was a second support champion right after the opening one
    "base:adv_undercity": "b1",             # Tinker's Bench
    "base:adv_rift_below": "b1",            # was a second support champion
    "base:adv_crown_of_ash": "d2",          # Smithy
    "base:adv_nightmare_crown": "d2",
}
ITEM_NAMES = {"b1": "Armsmith's Camp"}


def by_id(adv):
    return {n["id"]: n for n in adv["nodes"]}


def has_opening(adv):
    return adv["start"]["nodes"] == [BOON]


def add_opening(adv):
    starts = list(adv["start"]["nodes"])
    nodes = by_id(adv)
    for n in adv["nodes"]:
        n["x"] = n["x"] + (1 if n["id"] in starts else 2)
    after = []
    for s in starts:
        for nxt in nodes[s]["next"]:
            if nxt not in after:
                after.append(nxt)
        nodes[s]["next"] = [ALLY]
    boon = {"id": BOON, "type": "power", "name": "Starting Boon", "x": 0, "y": 1, "next": starts,
            "description": "Every journey starts with a gift: choose one of three powers.", "reward": {"choose": "power"}}
    ally = {"id": ALLY, "type": "champion", "name": "Sworn Ally", "x": 2, "y": 1, "next": after,
            "description": "A champion joins you after your first battle. Their two support cards arrive with an item each.",
            "reward": {"choose": "champion", "support_items": 1}}
    adv["nodes"] = [boon] + adv["nodes"][:len(starts)] + [ally] + adv["nodes"][len(starts):]
    adv["start"]["nodes"] = [BOON]


def add_midboss(adv, after_id, node):
    nodes = by_id(adv)
    if node["id"] in nodes:
        return
    gate = nodes[after_id]
    node = json.loads(json.dumps(node))
    node["x"] = gate["x"] + 1
    node["y"] = gate["y"]
    node["next"] = gate["next"]
    for n in adv["nodes"]:
        if n["x"] > gate["x"]:
            n["x"] += 1
    gate["next"] = [node["id"]]
    i = adv["nodes"].index(gate)
    adv["nodes"].insert(i + 1, node)


def midboss_rewards(adv):
    for n in adv["nodes"]:
        if n["type"] == "boss" and n["next"]:
            gold = n.get("reward", {}).get("gold", 25)
            n["reward"] = {"gold": gold, "choose": "item", "target": "champion", "then": dict(MIDBOSS_REWARD_THEN)}


def champion_items(adv, stop_id):
    n = by_id(adv)[stop_id]
    n["type"] = "item"
    n["name"] = ITEM_NAMES.get(stop_id, n["name"]) if n["name"] in ("Ember Altar", "Wandering Ally") else n["name"]
    n["description"] = "A smith who only works on champions: choose an item for one of your champion cards."
    n["reward"] = {"choose": "item", "target": "champion"}


def main():
    with open(PATH, encoding="utf-8") as f:
        doc = json.load(f)
    for adv in doc["adventures"]:
        if has_opening(adv):
            print("already done:", adv["id"])
            continue
        add_opening(adv)
        if adv["id"] in NEW_MIDBOSSES:
            add_midboss(adv, *NEW_MIDBOSSES[adv["id"]])
        midboss_rewards(adv)
        if adv["id"] in CHAMPION_ITEM_STOPS:
            champion_items(adv, CHAMPION_ITEM_STOPS[adv["id"]])
        print("structured:", adv["id"])
    with open(PATH, "w", encoding="utf-8") as f:
        json.dump(doc, f, indent=2, ensure_ascii=False)
        f.write("\n")


if __name__ == "__main__":
    main()
