extends RefCounted
# World adventures: long runs that chain several adventures as chapters (modes.json kind "world").
# One deck, Nexus, gold, powers and support champions carry from chapter to chapter. Finishing a chapter pays its
# chapter reward into the run's "earned" bank (kept even if a later chapter is lost), heals the Nexus and opens the
# next chapter's map. The start of every chapter is a checkpoint: a fallen run with checkpoint retries left can go
# back to the start of the chapter it fell in instead of ending. Finishing the last chapter pays the world's "win"
# reward on top of the bank. All numbers come from the mode entry, so worlds are content, not code:
#   "chapters": [adventure ids], "checkpoints": retries for the whole world, "chapter_heal": Nexus healed between
#   chapters, "chapter_rewards": {currency: n} per chapter finished (or a list, one per chapter),
#   "rewards": {"win": {currency: n, "relics": [ids]}}.
# A run's state["world"] holds {mode, name, chapters, chapter (0-based), checkpoints, heal, chapter_rewards, win,
# earned, checkpoint (the state at the chapter's start)}. Pure data and rules; no UI.

const DEFAULT_HEAL = 10
const DEFAULT_CHECKPOINTS = 1

# The chapter's adventure, copied so it can be saved inside the run like a generated map.
static func chapter_adventure(db, world, index) -> Variant:
	var ids = world.get("chapters", [])
	if index < 0 or index >= ids.size() or not db.adventures.has(ids[index]):
		return null
	var src = db.adventures[ids[index]]
	var adv = src.duplicate(true)
	adv["id"] = "world:" + str(world.get("mode", "world")).get_slice(":", 1)
	adv["source"] = ids[index]
	adv["name"] = "%s - Chapter %d: %s" % [world.get("name", "World"), index + 1, src["name"]]
	adv["chapter"] = index + 1
	adv["chapters"] = ids.size()
	adv["champions"] = db.champions.keys()
	adv["any_champion"] = true
	adv.erase("unlock")
	return adv

# The world block a run starts with, from a modes.json entry.
static func make(mode_id, mode) -> Dictionary:
	return {"mode": mode_id, "name": mode.get("name", "World"), "chapters": mode.get("chapters", []).duplicate(),
		"chapter": 0, "checkpoints": int(mode.get("checkpoints", DEFAULT_CHECKPOINTS)),
		"heal": int(mode.get("chapter_heal", DEFAULT_HEAL)),
		"chapter_rewards": mode.get("chapter_rewards", {}).duplicate(true),
		"win": mode.get("rewards", {}).get("win", {}).duplicate(true), "earned": {}}

# The reward for finishing chapter `index` (0-based).
static func chapter_reward(world, index) -> Dictionary:
	var r = world.get("chapter_rewards", {})
	if typeof(r) == TYPE_ARRAY:
		return r[min(index, r.size() - 1)].duplicate() if not r.is_empty() else {}
	return r.duplicate() if typeof(r) == TYPE_DICTIONARY else {}

static func is_last_chapter(world) -> bool:
	return int(world.get("chapter", 0)) >= world.get("chapters", []).size() - 1

# A copy of the run state to come back to (without the world block itself and the log).
static func snapshot(state) -> Dictionary:
	var s = {}
	for k in state:
		if k not in ["world", "log"]:
			s[k] = state[k].duplicate(true) if typeof(state[k]) in [TYPE_DICTIONARY, TYPE_ARRAY] else state[k]
	return s

# Adds a currency bundle to the bank.
static func bank(world, reward):
	var earned = world.get("earned", {})
	for k in reward:
		if k == "relics":
			continue
		earned[k] = int(earned.get(k, 0)) + int(reward[k])
	world["earned"] = earned

# What the profile gets when the run ends: the bank, plus the win reward for a finished world.
static func payout(world, won) -> Dictionary:
	var out = world.get("earned", {}).duplicate()
	if won:
		for k in world.get("win", {}):
			if k == "relics":
				out["relics"] = world["win"]["relics"].duplicate()
			else:
				out[k] = int(out.get(k, 0)) + int(world["win"][k])
	return out
