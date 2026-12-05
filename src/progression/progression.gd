extends RefCounted
# Champion levels, XP, unlocks, level rewards and relic loadouts. Works on the profile Dictionary;
# all numbers come from content (progression.json, champions.json), never from code.
const RelicRanks = preload("res://src/progression/relic_ranks.gd")
const World = preload("res://src/adventure/world.gd")
const Journeys = preload("res://src/progression/journeys.gd")
const Marks = preload("res://src/progression/marks.gd")
const RunExtras = preload("res://src/adventure/run_extras.gd")
var db
var profile

func _init(card_db, profile_data):
	db = card_db
	profile = profile_data
	sync_relic_rules()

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
	var top = max_level(champ_id)
	var level = 1
	var need = 0
	while level < top and level - 1 < steps.size():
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
	_overflow_xp(champ_id, max(0, int(amount)))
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
	# A bound Champion Mark (src/progression/marks.gd) adds its power; trials with fixed stars leave marks out.
	var mark = Marks.new(db, self).power_for(champ_id) if not fixed.has("stars") else ""
	if mark != "":
		sources.append({"powers": [mark]})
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
	# an index by champion, rebuilt when the content (or its number of constellations) changes: walking every
	# constellation for each champion made screens and quest checks that visit all champions slow
	if not is_same(_by_champ_db, db) or _by_champ_n != db.constellations.size():
		_by_champ_db = db
		_by_champ_n = db.constellations.size()
		_by_champ = {}
		for id in db.constellations:
			var c = db.constellations[id]["champion"]
			if not _by_champ.has(c):
				_by_champ[c] = []
			_by_champ[c].append(id)
		for c in _by_champ:
			_by_champ[c].sort()
	return _by_champ.get(champ_id, []).duplicate()

var _by_champ = {}
var _by_champ_db = null
var _by_champ_n = -1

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
# A relic you already own is not kept twice: the copy turns into currencies (economy "duplicates").
# Returns what the copy turned into ({} for a new relic).
func grant_relic(relic_id):
	var inv = profile["relics"]
	if int(inv.get(relic_id, 0)) >= 1 and db.relics.has(relic_id):
		return _convert_duplicate(relic_id)
	inv[relic_id] = int(inv.get(relic_id, 0)) + 1
	return {}

func owned(relic_id):
	return int(profile["relics"].get(RelicRanks.base_of(relic_id), 0))

# ---------- duplicates and overflow (economy "duplicates") ----------
# {"relic": {rarity: {currency: amount}}, "fragment_overflow": "wild_fragments" (or "" to keep fragments),
#  "max_level_xp": {"per": xp, "wild_fragments": n}}: every `per` XP a max-level champion earns pays n.
const DEFAULT_DUPLICATES = {
	"relic": {"common": {"wild_fragments": 3, "gemstones": 10}, "rare": {"wild_fragments": 6, "gemstones": 20},
		"epic": {"wild_fragments": 10, "gemstones": 35}, "legendary": {"wild_fragments": 20, "gemstones": 60}},
	"fragment_overflow": "wild_fragments",
	"max_level_xp": {"per": 200, "wild_fragments": 1},
}

func duplicate_rules():
	var out = DEFAULT_DUPLICATES.duplicate(true)
	var own = economy().get("duplicates", {})
	if typeof(own) == TYPE_DICTIONARY:
		for k in own:
			out[k] = own[k]
	return out

# What a duplicate of this relic turns into.
func duplicate_value(relic_id):
	var rarity = db.relics.get(relic_id, {}).get("rarity", "common")
	var table = duplicate_rules().get("relic", {})
	return table.get(rarity, table.get("common", {})).duplicate()

func _convert_duplicate(relic_id):
	var gains = duplicate_value(relic_id)
	for name in gains:
		add_currency(name, int(gains[name]))
	var log = profile.get("duplicates", {})
	log[relic_id] = int(log.get(relic_id, 0)) + 1
	profile["duplicates"] = log
	return gains

# Old saves kept extra copies of relics; each extra copy is converted once. Returns the total gained.
func convert_old_duplicates():
	var total = {}
	for id in profile.get("relics", {}).keys():
		var extra = int(profile["relics"][id]) - 1
		if extra <= 0 or not db.relics.has(id):
			continue
		profile["relics"][id] = 1
		for i in range(extra):
			var g = _convert_duplicate(id)
			for name in g:
				total[name] = int(total.get(name, 0)) + int(g[name])
	return total

# True while some star of the champion's constellations that costs champion fragments is still locked.
func needs_fragments(champ_id):
	for const_id in constellations_for(champ_id):
		for n in db.constellations[const_id]["nodes"]:
			if n.get("cost", {}).has("fragments") and not profile["constellations"].get(const_id, []).has(n["id"]):
				return true
	return false

# Adds a reward currency for a champion: "fragments" go to that champion, or to wild fragments once every
# fragment star is bought (economy "fragment_overflow"). Returns {"key", "amount"} as paid.
func gain(champ_id, name, amount):
	var key = currency_key(champ_id, name) if champ_id != "" else ("wild_fragments" if name == "fragments" else name)
	var to = str(duplicate_rules().get("fragment_overflow", "wild_fragments"))
	if name == "fragments" and champ_id != "" and to != "" and db.champions.has(champ_id) and not needs_fragments(champ_id):
		key = to
	add_currency(key, amount)
	return {"key": key, "amount": int(amount)}

# XP past the last level pays wild fragments (economy "max_level_xp"); the remainder is kept for next time.
func _overflow_xp(champ_id, amount):
	if amount <= 0 or not db.champions.has(champ_id):
		return 0
	var r = record(champ_id)
	var cap = total_xp_for_level(champ_id, max_level(champ_id))
	var over = max(0, int(r["xp"]) + amount - max(cap, int(r["xp"])))
	var rule = duplicate_rules().get("max_level_xp", {})
	var per = int(rule.get("per", 0))
	if over <= 0 or per <= 0:
		return 0
	var pool = int(r.get("overflow_xp", 0)) + over
	var paid = pool / per
	r["overflow_xp"] = pool % per
	var each = int(rule.get("wild_fragments", 1))
	if paid > 0 and each > 0:
		add_currency("wild_fragments", paid * each)
	return paid * each

# ---------- relic ranks (relic upgrades, economy "relic_upgrades") ----------
func relic_rules():
	return RelicRanks.rules_from(economy())

# Puts the active economy's rank rules on the content db; upgraded relics built with other rules are rebuilt.
func sync_relic_rules():
	var rules = relic_rules()
	if JSON.stringify(rules) == JSON.stringify(db.relic_rank_rules):
		return
	db.relic_rank_rules = rules
	for id in db.relics.keys():
		if str(id).contains(RelicRanks.SEP):
			db.relics.erase(id)

func relic_rank(relic_id):
	var ranks = profile.get("relic_ranks", {})
	return clamp(int(ranks.get(RelicRanks.base_of(relic_id), 1)), 1, max_relic_rank())

func max_relic_rank():
	return max(1, int(relic_rules().get("max_rank", 3)))

# The cost of raising the relic one rank ({} at max rank).
func relic_upgrade_cost(relic_id):
	var rank = relic_rank(relic_id)
	if rank >= max_relic_rank():
		return {}
	var rarity = db.relics.get(relic_id, {}).get("rarity", "common")
	var costs = relic_rules().get("costs", {})
	var list = costs.get(rarity, costs.get("common", []))
	if list.is_empty():
		return {}
	return list[clamp(rank - 1, 0, list.size() - 1)].duplicate()

func why_cannot_upgrade_relic(relic_id):
	if not db.relics.has(relic_id) or str(relic_id).contains(RelicRanks.SEP):
		return "Unknown relic."
	if owned(relic_id) <= 0 and not profile.get("sandbox", false):
		return "You don't own that relic."
	if relic_rank(relic_id) >= max_relic_rank():
		return "Already at the highest rank."
	var cost = relic_upgrade_cost(relic_id)
	for name in cost:
		if currency(name) < int(cost[name]):
			return "Not enough %s (%d / %d)." % [str(name).replace("_", " "), currency(name), int(cost[name])]
	return ""

func upgrade_relic(relic_id):
	if why_cannot_upgrade_relic(relic_id) != "":
		return false
	var cost = relic_upgrade_cost(relic_id)
	for name in cost:
		add_currency(name, -int(cost[name]))
	var ranks = profile.get("relic_ranks", {})
	ranks[relic_id] = relic_rank(relic_id) + 1
	profile["relic_ranks"] = ranks
	return true

# The relic as it plays at your rank (the ranked id, built on demand).
func ranked_relic(relic_id):
	var id = RelicRanks.ranked_id(relic_id, relic_rank(relic_id))
	return id if db.ability_source(id) != null else relic_id

func loadout(champ_id):
	var slots = start_bonuses(champ_id)["relic_slots"]
	var saved = profile["loadouts"].get(champ_id, [])
	var sig = signature_relic(champ_id)
	var out = []
	for i in range(slots):
		var id = saved[i] if i < saved.size() else ""
		# A relic from a disabled pack shows as an empty slot; the save keeps it for when the pack returns.
		# The signature relic has its own slot now: an old save that put it in a free slot shows that slot empty.
		out.append(id if id == "" or (db.relics.has(id) and id != sig) else "")
	return out

# ---------- the Treasury (boss loot) ----------
# Legendary boss loot you have claimed (AdventureRun "boss loot"). Treasury cards can turn up in later runs' card
# offers. profile["treasury"] = [card ids], in the order claimed.
func treasury() -> Array:
	var t = profile.get("treasury", [])
	return t.filter(func(id): return db.cards.has(id)) if typeof(t) == TYPE_ARRAY else []

func add_to_treasury(card_id) -> bool:
	if typeof(profile.get("treasury")) != TYPE_ARRAY:
		profile["treasury"] = []
	if profile["treasury"].has(card_id) or not db.cards.get(card_id, {}).get("loot", false):
		return false
	profile["treasury"].append(card_id)
	return true

# ---------- the signature slot ----------
# Every champion has a fourth relic slot that holds only its own signature relic (champions.json
# "signature_relic"). It fills itself once the relic is owned (champion levels give it) and the player may switch it
# off; profile["signature_off"][champion] = true remembers that. The three free slots never take the signature relic.
func signature_relic(champ_id) -> String:
	var id = str(db.champions.get(champ_id, {}).get("signature_relic", ""))
	return id if db.relics.has(id) else ""

func signature_owned(champ_id) -> bool:
	var id = signature_relic(champ_id)
	return id != "" and (owned(id) > 0 or profile.get("sandbox", false))

func signature_on(champ_id) -> bool:
	var off = profile.get("signature_off", {})
	return signature_owned(champ_id) and not (typeof(off) == TYPE_DICTIONARY and off.get(champ_id, false))

func set_signature_on(champ_id, on) -> bool:
	if not signature_owned(champ_id):
		return false
	if typeof(profile.get("signature_off")) != TYPE_DICTIONARY:
		profile["signature_off"] = {}
	if on:
		profile["signature_off"].erase(champ_id)
	else:
		profile["signature_off"][champ_id] = true
	return true

# Old saves (before the signature slot) may hold a signature relic in a free slot or a saved build: it moves to its
# own slot, which frees the old one. Runs once per load (main.gd, beside convert_old_duplicates). Returns how many
# slots it freed.
func move_signatures_to_slot() -> int:
	var freed = 0
	for champ_id in profile.get("loadouts", {}).keys():
		var sig = signature_relic(champ_id)
		var saved = profile["loadouts"][champ_id]
		if sig == "" or typeof(saved) != TYPE_ARRAY:
			continue
		for i in range(saved.size()):
			if str(saved[i]) == sig:
				saved[i] = ""
				freed += 1
	var builds = profile.get("relic_builds", {})
	if typeof(builds) == TYPE_DICTIONARY:
		for champ_id in builds:
			var sig = signature_relic(champ_id)
			for b in builds[champ_id]:
				if sig != "" and typeof(b) == TYPE_DICTIONARY and typeof(b.get("relics")) == TYPE_ARRAY:
					b["relics"] = b["relics"].map(func(r): return "" if str(r) == sig else r)
	return freed

# A level reward's line for the champion page; the reward that gives the signature relic says it opens its slot.
func reward_text(champ_id, entry) -> String:
	var sig = signature_relic(champ_id)
	if sig != "" and entry.get("reward", {}).get("relics", []).has(sig):
		return "Signature slot: %s (your fourth relic slot)" % db.relics[sig]["name"]
	return str(entry.get("text", str(entry.get("reward", {}))))

# Why the signature slot is empty ("" when it holds the relic).
func why_no_signature(champ_id) -> String:
	if signature_relic(champ_id) == "":
		return "This champion has no signature relic."
	if not signature_owned(champ_id):
		return "Unlocks with the signature relic (a champion level reward)."
	if not signature_on(champ_id):
		return "Switched off."
	return ""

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
	if relic_id == signature_relic(champ_id):
		return "It sits in its own signature slot."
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

# The equipped relics at their ranks (upgraded relics are "<id>+<rank>").
func equipped_relics(champ_id):
	var out = []
	for id in loadout(champ_id):
		if id != "" and why_cannot_equip(champ_id, 0, "") == "" and db.relics.has(id):
			out.append(ranked_relic(id))
	# The signature slot comes on top of the free slots (4 relics at most).
	if signature_on(champ_id):
		out.append(ranked_relic(signature_relic(champ_id)))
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
	var eco = economy()
	# Curses: the run's heat adds a percentage to the XP and currencies it pays (economy "curses").
	var bonus = RunExtras.reward_percent(int(run_state.get("heat", 0)), eco.get("curses", {}))
	var result = {"xp": int(run_state.get("xp", 0)) * (100 + bonus) / 100, "levels": [], "currencies": {}, "converted": {}}
	if bonus > 0:
		result["curse_bonus"] = bonus
	for relic_id in run_state.get("relics_found", []):
		_note_conversion(result, grant_relic(relic_id))
	# Boss loot claimed in the run (won or stolen) joins the Treasury for good, win or lose.
	for card_id in run_state.get("loot_claimed", []):
		if add_to_treasury(card_id):
			result["treasury"] = result.get("treasury", []) + [card_id]
	if not eco.is_empty():
		var table = eco.get("adventure_rewards", {}).get(run_state["adventure"], eco.get("default_rewards", {}))
		var gains = table.get("win" if won else "loss", {}).duplicate()
		# World adventures pay their chapter bank, plus the world's own win reward (src/adventure/world.gd).
		if typeof(run_state.get("world")) == TYPE_DICTIONARY:
			gains = World.payout(run_state["world"], won)
		var wins = int(run_state.get("stats", {}).get("wins", 0))
		for name in eco.get("per_battle_win", {}):
			gains[name] = int(gains.get(name, 0)) + wins * int(eco["per_battle_win"][name])
		for relic_id in gains.get("relics", []):
			if db.relics.has(relic_id):
				_note_conversion(result, grant_relic(relic_id))
				result["relics"] = result.get("relics", []) + [relic_id]
		gains.erase("relics")
		for name in gains:
			var amount = int(gains[name]) * int(eco.get("multiplier", 1)) * (100 + bonus) / 100
			if amount <= 0:
				continue
			var paid = gain(champ, name, amount)
			var shown = "wild_fragments" if name == "fragments" and paid["key"] == "wild_fragments" else name
			result["currencies"][shown] = int(result["currencies"].get(shown, 0)) + amount
	if champ != "" and db.champions.has(champ):
		var wild_before = currency("wild_fragments")
		result["levels"] = add_xp(champ, result["xp"])
		if currency("wild_fragments") > wild_before:
			result["converted"]["wild_fragments"] = int(result["converted"].get("wild_fragments", 0)) + currency("wild_fragments") - wild_before
		var hist = record(champ)["adventures"]
		var h = hist.get(run_state["adventure"], {"won": 0, "lost": 0})
		# First victory with this champion in this adventure (economy "first_win"; not for modes or random maps).
		if won and int(h.get("won", 0)) == 0 and not run_state.has("generated") and not eco.get("first_win", {}).is_empty():
			result["first_win"] = _first_win(champ, run_state, eco)
		# Comeback boon: a run lost before winning more than max_wins battles gives the next run a free power choice.
		var cb = eco.get("comeback", {})
		if not won and not cb.is_empty() and int(run_state.get("stats", {}).get("wins", 0)) <= int(cb.get("max_wins", 0)):
			record(champ)["comeback"] = true
		var paid = Journeys.new(db, self).complete(run_state)
		if not paid.is_empty():
			result["journey"] = paid
		h["won" if won else "lost"] = int(h.get("won" if won else "lost", 0)) + 1
		hist[run_state["adventure"]] = h
		# Duo: the partner champion earns a share of the XP (economy "curses" partner_xp_percent, default 50).
		var partner = str(run_state.get("second_champion", ""))
		var share = int(eco.get("curses", {}).get("partner_xp_percent", 50))
		if partner != "" and partner != champ and db.champions.has(partner) and share > 0 and result["xp"] > 0:
			result["partner"] = {"champion": partner, "xp": result["xp"] * share / 100}
			result["partner"]["levels"] = add_xp(partner, result["partner"]["xp"])
	_record_extras(run_state, won)
	return result

# Records secret bosses beaten (profile "secrets") and the highest curse heat won per adventure or mode (profile "heat").
func _record_extras(run_state, won):
	var key = str(run_state.get("mode_id", run_state.get("adventure", "")))
	if not run_state.get("secret_bosses", []).is_empty():
		if typeof(profile.get("secrets")) != TYPE_DICTIONARY:
			profile["secrets"] = {}
		var list = profile["secrets"].get(key, [])
		for id in run_state["secret_bosses"]:
			if not list.has(id):
				list.append(id)
		profile["secrets"][key] = list
	if won and int(run_state.get("heat", 0)) > 0:
		if typeof(profile.get("heat")) != TYPE_DICTIONARY:
			profile["heat"] = {}
		profile["heat"][key] = max(int(profile["heat"].get(key, 0)), int(run_state["heat"]))

func best_heat(key):
	return int(profile.get("heat", {}).get(key, 0)) if typeof(profile.get("heat")) == TYPE_DICTIONARY else 0

func secrets_beaten(key):
	return profile.get("secrets", {}).get(key, []) if typeof(profile.get("secrets")) == TYPE_DICTIONARY else []

func _first_win(champ, run_state, eco) -> Dictionary:
	var fw = eco["first_win"]
	var diff = int(db.adventures.get(run_state["adventure"], {}).get("difficulty", 1))
	var gains = {}
	for name in fw.get("rewards", {}):
		gains[name] = int(gains.get(name, 0)) + int(fw["rewards"][name])
	for name in fw.get("per_difficulty", {}):
		gains[name] = int(gains.get(name, 0)) + int(fw["per_difficulty"][name]) * diff
	var out = {}
	for name in gains:
		var amount = int(gains[name]) * int(eco.get("multiplier", 1))
		if amount > 0:
			gain(champ, name, amount)
			out[name] = amount
	return out

# Takes the champion's comeback boon if it has one (main.start_adventure offers it once): the economy's
# "comeback" block, or {} when there is none.
func take_comeback(champ) -> Dictionary:
	if not profile["champions"].get(champ, {}).get("comeback", false):
		return {}
	profile["champions"][champ].erase("comeback")
	return economy().get("comeback", {})

func _note_conversion(result, gains):
	for name in gains:
		result["converted"][name] = int(result["converted"].get(name, 0)) + int(gains[name])
