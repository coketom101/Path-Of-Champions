extends RefCounted
# Champion levels, XP, unlocks, level rewards and relic loadouts. Works on the profile Dictionary;
# all numbers come from content (progression.json, champions.json), never from code.
var db
var profile

func _init(card_db, profile_data):
	db = card_db
	profile = profile_data

# ---------- champion records ----------
func record(champ_id):
	var all = profile["champions"]
	if not all.has(champ_id):
		all[champ_id] = {"xp": 0, "adventures": {}}
	var r = all[champ_id]
	r["xp"] = int(r.get("xp", 0))
	if not r.has("adventures"):
		r["adventures"] = {}
	return r

func template(champ_id):
	return db.progression[db.champions[champ_id].get("progression", "base:default_levels")]

func max_level(champ_id):
	return int(template(champ_id).get("max_level", 50))

# Level reached with the given total XP. Level 1 needs 0 XP.
func level_for_xp(champ_id, xp):
	var steps = template(champ_id)["xp_to_next"]
	var level = 1
	var need = 0
	while level < max_level(champ_id) and level - 1 < steps.size():
		need += int(steps[level - 1])
		if xp < need:
			break
		level += 1
	return level

func level(champ_id):
	return level_for_xp(champ_id, record(champ_id)["xp"])

func total_xp_for_level(champ_id, lvl):
	var steps = template(champ_id)["xp_to_next"]
	var total = 0
	for i in range(min(lvl - 1, steps.size())):
		total += int(steps[i])
	return total

# Returns [xp into this level, xp needed for the next level]; needed is 0 at max level.
func xp_progress(champ_id):
	var lvl = level(champ_id)
	var xp = record(champ_id)["xp"]
	if lvl >= max_level(champ_id):
		return [0, 0]
	var start = total_xp_for_level(champ_id, lvl)
	return [xp - start, total_xp_for_level(champ_id, lvl + 1) - start]

# Adds XP, applies any one-time rewards for new levels, and returns the levels reached.
func add_xp(champ_id, amount):
	var before = level(champ_id)
	record(champ_id)["xp"] += max(0, int(amount))
	var after = level(champ_id)
	var reached = []
	for lvl in range(before + 1, after + 1):
		reached.append(lvl)
		for entry in rewards_at(champ_id, lvl):
			for relic_id in entry["reward"].get("relics", []):
				grant_relic(relic_id)
	return reached

# Template rewards plus the champion's own; both are content data.
func all_rewards(champ_id):
	var out = []
	for e in template(champ_id).get("rewards", []):
		out.append(e)
	for e in db.champions[champ_id].get("level_rewards", []):
		out.append(e)
	out.sort_custom(func(a, b): return int(a["level"]) < int(b["level"]))
	return out

func rewards_at(champ_id, lvl):
	var out = []
	for e in all_rewards(champ_id):
		if int(e["level"]) == lvl:
			out.append(e)
	return out

# Everything a champion's level gives at the start of an adventure.
func start_bonuses(champ_id):
	var lvl = level(champ_id)
	var b = {"max_nexus": 0, "start_gold": 0, "heal_bonus": 0, "relic_slots": int(template(champ_id).get("base_relic_slots", 1)),
		"powers": [], "cards": []}
	for e in all_rewards(champ_id):
		if int(e["level"]) > lvl:
			continue
		var r = e["reward"]
		for key in ["max_nexus", "start_gold", "heal_bonus", "relic_slots"]:
			b[key] += int(r.get(key, 0))
		for key in ["powers", "cards"]:
			for id in r.get(key, []):
				b[key].append(id)
	b["relic_slots"] = min(b["relic_slots"], 3)
	return b

# ---------- unlocks ----------
func why_locked(champ_id):
	var req = db.champions[champ_id].get("unlock", {})
	if req.is_empty() or profile.get("sandbox", false):
		return ""
	var adv = profile["adventures"]
	if adv["won"] < int(req.get("adventures_won", 0)):
		return "Win %d adventure(s) to unlock." % int(req["adventures_won"])
	for champ in req.get("champion_level", {}):
		if level(champ) < int(req["champion_level"][champ]):
			return "Reach level %d with %s to unlock." % [int(req["champion_level"][champ]), db.champions[champ]["name"]]
	return ""

func is_unlocked(champ_id):
	return why_locked(champ_id) == ""

# ---------- relics ----------
func grant_relic(relic_id):
	var inv = profile["relics"]
	inv[relic_id] = int(inv.get(relic_id, 0)) + 1

func owned(relic_id):
	return int(profile["relics"].get(relic_id, 0))

func loadout(champ_id):
	var slots = start_bonuses(champ_id)["relic_slots"]
	var saved = profile["loadouts"].get(champ_id, [])
	var out = []
	for i in range(slots):
		out.append(saved[i] if i < saved.size() else "")
	return out

func why_cannot_equip(champ_id, slot, relic_id):
	var current = loadout(champ_id)
	if slot < 0 or slot >= current.size():
		return "That relic slot is locked."
	if relic_id == "":
		return ""
	if not db.relics.has(relic_id):
		return "Unknown relic."
	if owned(relic_id) <= 0 and not profile.get("sandbox", false):
		return "You don't own that relic."
	var only = db.relics[relic_id].get("champion", "")
	if only != "" and only != champ_id:
		return "Only %s can use that relic." % db.champions[only]["name"]
	for i in range(current.size()):
		if i != slot and current[i] == relic_id and not db.relics[relic_id].get("stackable", false):
			return "That relic is already equipped."
	return ""

func equip_relic(champ_id, slot, relic_id):
	if why_cannot_equip(champ_id, slot, relic_id) != "":
		return false
	var current = loadout(champ_id)
	current[slot] = relic_id
	profile["loadouts"][champ_id] = current
	return true

func equipped_relics(champ_id):
	var out = []
	for id in loadout(champ_id):
		if id != "" and why_cannot_equip(champ_id, 0, "") == "" and db.relics.has(id):
			out.append(id)
	return out

# ---------- adventure results ----------
# Applies a finished run to the profile: XP, relics found, records. Returns {xp, levels}.
func apply_run(run_state):
	var champ = run_state.get("champion_id", "")
	var won = run_state["status"] == "won"
	var adv = profile["adventures"]
	if won:
		adv["won"] += 1
		adv["completed"][run_state["adventure"]] = int(adv["completed"].get(run_state["adventure"], 0)) + 1
	else:
		adv["lost"] += 1
	for relic_id in run_state.get("relics_found", []):
		grant_relic(relic_id)
	var result = {"xp": int(run_state.get("xp", 0)), "levels": []}
	if champ != "" and db.champions.has(champ):
		result["levels"] = add_xp(champ, result["xp"])
		var hist = record(champ)["adventures"]
		var h = hist.get(run_state["adventure"], {"won": 0, "lost": 0})
		h["won" if won else "lost"] = int(h.get("won" if won else "lost", 0)) + 1
		hist[run_state["adventure"]] = h
	return result
