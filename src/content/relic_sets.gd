extends RefCounted
# Relic sets (content kind "relic_sets", tools/relic_sets_batch1.py): relics that belong together give a bonus when
# enough of them are equipped at once. A set: {id, name, text, relics: [relic ids], bonuses: [{count, power}]}.
# Each bonus is a power (powers with "set_bonus": true, weight 0, so never offered as a reward); every bonus whose
# count is met is on, so a full three-relic set has both its 2- and its 3-piece bonus. Ranked relics
# ("<id>+<rank>") count as their base relic. No state: everything is worked out from the relic list.
const RelicRanks = preload("res://src/progression/relic_ranks.gd")

static func _base_ids(relic_ids) -> Array:
	var out = []
	for id in relic_ids:
		var b = RelicRanks.base_of(str(id))
		if not out.has(b):
			out.append(b)
	return out

static func _sorted_ids(db) -> Array:
	var ids = db.relic_sets.keys()
	ids.sort()
	return ids

# The sets a relic belongs to (ids).
static func sets_of(db, relic_id) -> Array:
	var base = RelicRanks.base_of(str(relic_id))
	return _sorted_ids(db).filter(func(id): return db.relic_sets[id].get("relics", []).has(base))

# Power ids of every bonus the relics turn on.
static func bonus_powers(db, relic_ids) -> Array:
	var out = []
	for st in progress(db, relic_ids):
		for b in st["bonuses"]:
			if b["active"] and not out.has(b["power"]):
				out.append(b["power"])
	return out

# Every set that at least one of the relics belongs to: {id, name, text, size, have, active,
# bonuses: [{count, power, text, active}]}. "active" on the set means at least one bonus is on.
static func progress(db, relic_ids) -> Array:
	var have = _base_ids(relic_ids)
	var out = []
	for id in _sorted_ids(db):
		var st = db.relic_sets[id]
		var members = st.get("relics", [])
		var n = members.filter(func(r): return have.has(r)).size()
		if n <= 0:
			continue
		var bonuses = []
		for b in st.get("bonuses", []):
			var p = db.powers.get(str(b.get("power", "")), {})
			bonuses.append({"count": int(b.get("count", 2)), "power": str(b.get("power", "")), "text": str(p.get("text", "")),
				"active": n >= int(b.get("count", 2)) and not p.is_empty()})
		out.append({"id": id, "name": str(st.get("name", id)), "text": str(st.get("text", "")), "size": members.size(), "have": n,
			"active": bonuses.any(func(b): return b["active"]), "bonuses": bonuses})
	return out

# One line for a relic's description: "Set: Deep Winter (3 relics). 2: ... 3: ..." ("" when it is in no set).
static func describe(db, relic_id) -> String:
	var lines = []
	for id in sets_of(db, relic_id):
		var st = db.relic_sets[id]
		var bits = []
		for b in st.get("bonuses", []):
			bits.append("%d: %s" % [int(b.get("count", 2)), db.powers.get(str(b.get("power", "")), {}).get("text", "")])
		lines.append("Set: %s (%d relics). %s" % [st.get("name", id), st.get("relics", []).size(), " ".join(PackedStringArray(bits))])
	return "\n".join(PackedStringArray(lines))
