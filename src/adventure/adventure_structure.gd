extends RefCounted
# The standard adventure structure (Thomas, 2026-12-04), with no UI:
#   opening   - the run starts at one power stop ("Starting Boon"), whose routes all lead to battles (one battle you
#               cannot skip), and every one of those battles leads only to one support champion stop.
#   mid-boss  - a boss stop with more stops after it, whose reward gives a champion item and a power.
#   champion item stop - an "item" stop whose reward has target "champion" (items for your champion cards).
# check() lists what an adventure is missing; apply() adds the opening and mid-boss rewards to a copy (the studio's
# map editor button). Base adventures were converted by tools/adventure_structure.py; the tests run check() on all.
# Generated maps (MapGenerator) are built this way from the start.

const BOON = "boon0"
const ALLY = "ally0"
const COMBAT = ["encounter", "elite", "boss"]

static func _nodes(adv):
	var out = {}
	for n in adv.get("nodes", []):
		out[n["id"]] = n
	return out

# The ids of the opening's three steps, or {} when the adventure does not open the standard way.
static func opening(adv):
	var nodes = _nodes(adv)
	var starts = adv.get("start", {}).get("nodes", [])
	if starts.size() != 1 or not nodes.has(starts[0]) or nodes[starts[0]]["type"] != "power":
		return {}
	var boon = nodes[starts[0]]
	var battles = boon.get("next", [])
	if battles.is_empty():
		return {}
	var ally = ""
	for b in battles:
		if not nodes.has(b) or not COMBAT.has(nodes[b]["type"]):
			return {}
		var after = nodes[b].get("next", [])
		if after.size() != 1 or not nodes.has(after[0]) or nodes[after[0]]["type"] != "champion":
			return {}
		if ally != "" and after[0] != ally:
			return {}
		ally = after[0]
	return {"power": boon["id"], "battles": battles.duplicate(), "champion": ally}

static func is_midboss(n):
	return n.get("type", "") == "boss" and not n.get("next", []).is_empty()

# True when the reward (or a reward it chains to with "then") offers this choice; target "" matches any target.
static func reward_offers(r, choose, target = ""):
	while typeof(r) == TYPE_DICTIONARY:
		if r.get("choose", "") == choose and (target == "" or r.get("target", "") == target):
			return true
		r = r.get("then")
	return false

static func midbosses(adv):
	return adv.get("nodes", []).filter(func(n): return is_midboss(n))

static func champion_item_stops(adv):
	return adv.get("nodes", []).filter(func(n): return n["type"] == "item" and reward_offers(n.get("reward", {}), "item", "champion"))

# What the adventure is missing, as short sentences ([] = it has the standard structure).
static func check(adv):
	var out = []
	if opening(adv).is_empty():
		out.append("The run should start with a power stop, then one battle, then a support champion stop.")
	var bosses = midbosses(adv)
	if bosses.is_empty():
		out.append("Add a mid-boss: a boss stop with more stops after it.")
	elif not bosses.any(func(n): return reward_offers(n.get("reward", {}), "item", "champion") and reward_offers(n.get("reward", {}), "power")):
		out.append("A mid-boss should reward a champion item and a power.")
	if champion_item_stops(adv).is_empty():
		out.append("Add a champion item stop: an item stop whose reward targets champions.")
	return out

static func midboss_reward(gold = 25):
	return {"gold": gold, "choose": "item", "target": "champion", "then": {"choose": "power"}}

# A copy of the adventure with the standard opening in front of its old start (old stops move two columns right,
# the old start stops one) and the mid-boss reward on every boss that has stops after it. Mid-bosses and champion
# item stops are not invented: check() still names them when they are missing.
static func apply(adv):
	var a = adv.duplicate(true)
	var nodes = _nodes(a)
	if opening(a).is_empty() and not nodes.has(BOON) and not nodes.has(ALLY):
		var starts = a.get("start", {}).get("nodes", []).duplicate()
		var after = []
		for n in a["nodes"]:
			n["x"] = int(n.get("x", 0)) + (1 if starts.has(n["id"]) else 2)
		for s in starts:
			if not nodes.has(s):
				continue
			for nxt in nodes[s].get("next", []):
				if not after.has(nxt):
					after.append(nxt)
			nodes[s]["next"] = [ALLY]
		var y = 1
		if not starts.is_empty() and nodes.has(starts[0]):
			y = int(nodes[starts[0]].get("y", 1))
		a["nodes"].push_front({"id": ALLY, "type": "champion", "name": "Sworn Ally", "x": 2, "y": y, "next": after,
			"description": "A champion joins you after your first battle. Their two support cards arrive with an item each.",
			"reward": {"choose": "champion", "support_items": 1}})
		a["nodes"].push_front({"id": BOON, "type": "power", "name": "Starting Boon", "x": 0, "y": y, "next": starts,
			"description": "Every journey starts with a gift: choose one of three powers.", "reward": {"choose": "power"}})
		if not a.has("start"):
			a["start"] = {}
		a["start"]["nodes"] = [BOON]
	for n in a["nodes"]:
		if is_midboss(n) and not (reward_offers(n.get("reward", {}), "item", "champion") and reward_offers(n.get("reward", {}), "power")):
			n["reward"] = midboss_reward(int(n.get("reward", {}).get("gold", 25)))
	return a
