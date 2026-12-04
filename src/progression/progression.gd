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

# Sandbox only: jump straight to a level.
func set_level(champ_id, lvl):
	if not profile.get("sandbox", false):
		return false
	record(champ_id)["xp"] = total_xp_for_level(champ_id, clamp(int(lvl), 1, max_level(champ_id)))
	return true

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
# `fixed` (constellation trials, modes.json "level"/"stars"/"bonus_nodes") plays the champion at a set level and
# star count instead of what the profile has unlocked: {"level": 1-50, "stars": 0-6, "bonus_nodes": bool}.
func start_bonuses(champ_id, fixed = {}):
	var lvl = int(fixed["level"]) if fixed.has("level") else level(champ_id)
	var sources = []
	for e in all_rewards(champ_id):
		if int(e["level"]) <= lvl:
			sources.append(e["reward"])
	sources.append_array(constellation_effects(champ_id) if not fixed.has("stars") else fixed_constellation_effects(champ_id, int(fixed["stars"]), fixed.get("bonus_nodes", false)))
	return combine_bonuses(sources, int(template(champ_id).get("base_relic_slots", 1)))

# Adds up level rewards and star effects (the studio's champion playtest uses this too).
static func combine_bonuses(sources, base_relic_slots = 1):
	var b = {"max_nexus": 0, "start_gold": 0, "heal_bonus": 0, "revives": 0, "rerolls": 0, "relic_slots": base_relic_slots,
		"powers": [], "cards": [], "items": []}
	for r in sources:
		for key in ["max_nexus", "start_gold", "heal_bonus", "relic_slots", "revives", "rerolls"]:
			b[key] += int(r.get(key, 0))
		for key in ["powers", "cards"]:
			for id in r.get(key, []):
				if key == "cards" or not b[key].has(id):
					b[key].append(id)
		for pair in r.get("items", []):
			if typeof(pair) == TYPE_DICTIONARY:
				b["items"].append(pair)
	b["relic_slots"] = min(b["relic_slots"], 3)
	return b

# ---------- currencies ----------
# Champion fragments are stored as "fragments:<champion id>"; other currencies by name.
func currency_key(champ_id, name):
	return "fragments:" + champ_id if name == "fragments" else name

func currency(key):
	if profile.get("sandbox", false):
		return 99999
	return int(profile["currencies"].get(key, 0))

func add_currency(key, amount):
	profile["currencies"][key] = max(0, currency(key) + int(amount))

func economy():
	var id = profile.get("settings", {}).get("economy", "base:economy_normal")
	if db.economy.has(id):
		return db.economy[id]
	return db.economy.values()[0] if not db.economy.is_empty() else {}

# ---------- constellations ----------
func constellations_for(champ_id):
	var out = []
	for id in db.constellations:
		if db.constellations[id]["champion"] == champ_id:
			out.append(id)
	out.sort()
	return out

func active_constellation(champ_id):
	var chosen = profile["active_constellation"].get(champ_id, "")
	if db.constellations.has(chosen) and db.constellations[chosen]["champion"] == champ_id:
		return chosen
	var options = constellations_for(champ_id)
	for id in options:
		if db.constellations[id].get("default", false):
			return id
	return options[0] if not options.is_empty() else ""

func set_active_constellation(champ_id, const_id):
	if not constellations_for(champ_id).has(const_id):
		return false
	profile["active_constellation"][champ_id] = const_id
	return true

func const_node(const_id, node_id) -> Variant:
	for n in db.constellations[const_id]["nodes"]:
		if n["id"] == node_id:
			return n
	return null

func all_stars_free():
	return profile.get("sandbox", false) or profile.get("settings", {}).get("all_stars", false)

func node_unlocked(const_id, node_id):
	return all_stars_free() or profile["constellations"].get(const_id, []).has(node_id)

func why_cannot_unlock(const_id, node_id):
	var n = const_node(const_id, node_id)
	if n == null:
		return "No such star."
	if node_unlocked(const_id, node_id):
		return "Already unlocked."
	for req in n.get("requires", []):
		if not node_unlocked(const_id, req):
			return "Unlock %s first." % const_node(const_id, req)["name"]
	var champ = db.constellations[const_id]["champion"]
	var cost = n.get("cost", {})
	for name in cost:
		var need = int(cost[name])
		var have = currency(currency_key(champ, name))
		if name == "fragments" and economy().get("wild_fragment_substitute", true):
			have += currency("wild_fragments")
		if have < need:
			return "Not enough %s (%d / %d)." % [name.replace("_", " "), have, need]
	return ""

func unlock_node(const_id, node_id):
	if why_cannot_unlock(const_id, node_id) != "":
		return false
	var champ = db.constellations[const_id]["champion"]
	var cost = const_node(const_id, node_id).get("cost", {})
	for name in cost:
		var need = int(cost[name])
		var key = currency_key(champ, name)
		var own = min(need, currency(key))
		add_currency(key, -own)
		if need > own:
			add_currency("wild_fragments", -(need - own))
	var list = profile["constellations"].get(const_id, [])
	list.append(node_id)
	profile["constellations"][const_id] = list
	return true

# Effects of the unlocked stars in the champion's active constellation.
# A star that `replaces` another (e.g. 3-star power replacing the 1-star) hides the replaced star's effect.
func constellation_effects(champ_id):
	var const_id = active_constellation(champ_id)
	if const_id == "":
		return []
	var replaced = {}
	for n in db.constellations[const_id]["nodes"]:
		if n.has("replaces") and node_unlocked(const_id, n["id"]):
			replaced[n["replaces"]] = true
	var out = []
	for n in db.constellations[const_id]["nodes"]:
		if node_unlocked(const_id, n["id"]) and not replaced.has(n["id"]):
			out.append(n.get("effect", {}))
	return out

# The effects of the active constellation with every star up to `star_count` (and, if asked, every bonus node),
# whatever the profile has unlocked. Higher stars that replace lower ones still replace them.
func fixed_constellation_effects(champ_id, star_count, bonus_nodes = false):
	var const_id = active_constellation(champ_id)
	if const_id == "":
		return []
	var on = {}
	for n in db.constellations[const_id]["nodes"]:
		if n["kind"] == "star":
			if int(n.get("star", 0)) <= star_count:
				on[n["id"]] = true
		elif bonus_nodes:
			on[n["id"]] = true
	var replaced = {}
	for n in db.constellations[const_id]["nodes"]:
		if n.has("replaces") and on.has(n["id"]):
			replaced[n["replaces"]] = true
	var out = []
	for n in db.constellations[const_id]["nodes"]:
		if on.has(n["id"]) and not replaced.has(n["id"]):
			out.append(n.get("effect", {}))
	return out

func stars(champ_id):
	var const_id = active_constellation(champ_id)
	var count = 0
	if const_id == "":
		return 0
	for n in db.constellations[const_id]["nodes"]:
		if n["kind"] == "star" and node_unlocked(const_id, n["id"]):
			count = max(count, int(n.get("star", 0)))
	return count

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

# Adventures can need wins or finished adventures: "unlock": {"adventures_won": n, "completed": [adventure ids]}.
func why_adventure_locked(adv_id):
	var adv = db.adventures.get(adv_id, {})
	var req = adv.get("unlock", {})
	if req.is_empty() or profile.get("sandbox", false):
		return ""
	if profile["adventures"]["won"] < int(req.get("adventures_won", 0)):
		return "Win %d adventure(s) to unlock." % int(req["adventures_won"])
	for other in req.get("completed", []):
		if int(profile["adventures"]["completed"].get(other, 0)) <= 0:
			return "Finish %s to unlock." % db.adventures.get(other, {}).get("name", other)
	return ""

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
		var id = saved[i] if i < saved.size() else ""
		# A relic from a disabled pack shows as an empty slot; the save keeps it for when the pack returns.
		out.append(id if id == "" or db.relics.has(id) else "")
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
	# Slots holding a relic from a disabled pack keep it in the save.
	var saved = profile["loadouts"].get(champ_id, [])
	for i in range(current.size()):
		if i != slot and current[i] == "" and i < saved.size() and str(saved[i]) != "" and not db.relics.has(saved[i]):
			current[i] = saved[i]
	current[slot] = relic_id
	profile["loadouts"][champ_id] = current
	return true

# ---------- saved relic builds ----------
# Named sets of relics per champion, kept on the profile ("relic_builds"). A build only stores ids;
# applying it equips what is allowed now and reports what could not be equipped.
const MAX_BUILDS = 8

func relic_builds(champ_id):
	if typeof(profile.get("relic_builds")) != TYPE_DICTIONARY:
		profile["relic_builds"] = {}
	return profile["relic_builds"].get(champ_id, [])

func save_relic_build(champ_id, build_name):
	var name = str(build_name).strip_edges()
	if name == "":
		return "Give the build a name."
	var builds = relic_builds(champ_id).duplicate(true)
	var entry = {"name": name.substr(0, 30), "relics": loadout(champ_id)}
	for i in range(builds.size()):
		if builds[i]["name"] == entry["name"]:
			builds[i] = entry
			profile["relic_builds"][champ_id] = builds
			return ""
	if builds.size() >= MAX_BUILDS:
		return "At most %d builds per champion." % MAX_BUILDS
	builds.append(entry)
	profile["relic_builds"][champ_id] = builds
	return ""

# Returns the problems (relics that could not be equipped); an empty list means the build applied fully.
func apply_relic_build(champ_id, index):
	var builds = relic_builds(champ_id)
	if index < 0 or index >= builds.size():
		return ["No such build."]
	var problems = []
	var want = builds[index]["relics"]
	var slots = loadout(champ_id).size()
	# Empty every slot first, so a relic can move to another slot.
	profile["loadouts"][champ_id] = []
	for i in range(slots):
		var rid = str(want[i]) if i < want.size() else ""
		if rid == "":
			continue
		var why = why_cannot_equip(champ_id, i, rid)
		if why == "":
			equip_relic(champ_id, i, rid)
		else:
			problems.append("%s: %s" % [db.relics.get(rid, {}).get("name", rid), why])
	for i in range(slots, want.size()):
		if str(want[i]) != "":
			problems.append("%s: that relic slot is locked." % db.relics.get(want[i], {}).get("name", want[i]))
	return problems

func delete_relic_build(champ_id, index):
	var builds = relic_builds(champ_id).duplicate(true)
	if index < 0 or index >= builds.size():
		return false
	builds.remove_at(index)
	profile["relic_builds"][champ_id] = builds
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
	var result = {"xp": int(run_state.get("xp", 0)), "levels": [], "currencies": {}}
	var eco = economy()
	if not eco.is_empty():
		var table = eco.get("adventure_rewards", {}).get(run_state["adventure"], eco.get("default_rewards", {}))
		var gains = table.get("win" if won else "loss", {}).duplicate()
		var wins = int(run_state.get("stats", {}).get("wins", 0))
		for name in eco.get("per_battle_win", {}):
			gains[name] = int(gains.get(name, 0)) + wins * int(eco["per_battle_win"][name])
		for relic_id in gains.get("relics", []):
			if db.relics.has(relic_id):
				grant_relic(relic_id)
				result["relics"] = result.get("relics", []) + [relic_id]
		gains.erase("relics")
		for name in gains:
			var amount = int(gains[name]) * int(eco.get("multiplier", 1))
			if amount <= 0:
				continue
			var key = currency_key(champ, name) if champ != "" else ("wild_fragments" if name == "fragments" else name)
			add_currency(key, amount)
			result["currencies"][name] = amount
	if champ != "" and db.champions.has(champ):
		result["levels"] = add_xp(champ, result["xp"])
		var hist = record(champ)["adventures"]
		var h = hist.get(run_state["adventure"], {"won": 0, "lost": 0})
		h["won" if won else "lost"] = int(h.get("won" if won else "lost", 0)) + 1
		hist[run_state["adventure"]] = h
	return result
