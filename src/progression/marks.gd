extends RefCounted
# Champion Marks, with no UI (docs/designs/poc_gap_list.md row 9): perks you buy once for the whole account
# (content/base/marks.json: cost in currencies) and bind to a champion's mark slot. A champion's slot opens at the
# mark's "stars" (3 for most, 6 for great marks); one mark per champion, changed freely outside an adventure.
# A bound mark adds its "power" to the champion's adventure start bonuses (Progression.start_bonuses).
# Since 2026-12-05 every champion has a mark of its own (a mark with "champion": id, tools/champion_marks.py), which
# only that champion can carry. The twelve old shared marks (no "champion") are no longer sold; a profile that
# bought one keeps it and can still bind it to any champion.
# Profile: profile["marks"] = {"owned": [ids], "bound": {champion: id}} (JSON-safe).

var db
var prog   # Progression

func _init(card_db, progression):
	db = card_db
	prog = progression

func data() -> Dictionary:
	if typeof(prog.profile.get("marks")) != TYPE_DICTIONARY:
		prog.profile["marks"] = {"owned": [], "bound": {}}
	var m = prog.profile["marks"]
	if typeof(m.get("owned")) != TYPE_ARRAY:
		m["owned"] = []
	if typeof(m.get("bound")) != TYPE_DICTIONARY:
		m["bound"] = {}
	return m

func ids() -> Array:
	var out = db.marks.keys().filter(func(id): return db.powers.has(db.marks[id].get("power", "")))
	out.sort_custom(func(a, b): return [int(db.marks[a].get("stars", 3)), db.marks[a]["name"]] < [int(db.marks[b].get("stars", 3)), db.marks[b]["name"]])
	return out

# The champion's own mark ("" when it has none).
func own_mark(champ_id) -> String:
	for id in ids():
		if str(db.marks[id].get("champion", "")) == champ_id:
			return id
	return ""

# Shared marks are sold no more: only the ones this profile already owns are listed.
func is_shared(id) -> bool:
	return db.marks.has(id) and str(db.marks[id].get("champion", "")) == ""

# The marks a champion can choose from: its own first, then shared marks the profile bought before.
func ids_for(champ_id) -> Array:
	var out = []
	var own = own_mark(champ_id)
	if own != "":
		out.append(own)
	for id in ids():
		if is_shared(id) and data()["owned"].has(id):
			out.append(id)
	return out

func owned(id) -> bool:
	return prog.profile.get("sandbox", false) or data()["owned"].has(id)

func bound(champ_id) -> String:
	var id = str(data()["bound"].get(champ_id, ""))
	return id if db.marks.has(id) else ""

# The lowest star count any of the champion's marks needs (any mark when no champion is named): below it the
# champion has no mark slot yet.
func slot_stars(champ_id = "") -> int:
	var lo = 99
	for id in (ids_for(champ_id) if champ_id != "" else ids()):
		lo = min(lo, int(db.marks[id].get("stars", 3)))
	return lo if lo < 99 else 3

func why_cannot_buy(id) -> String:
	if not db.marks.has(id):
		return "No such mark."
	if owned(id):
		return "Already yours."
	if is_shared(id):
		return "Shared marks are no longer sold."
	var cost = db.marks[id].get("cost", {})
	for k in cost:
		if prog.currency(k) < int(cost[k]):
			return "Not enough %s." % k.replace("_", " ")
	return ""

func buy(id) -> bool:
	if why_cannot_buy(id) != "":
		return false
	var cost = db.marks[id].get("cost", {})
	for k in cost:
		prog.add_currency(k, -int(cost[k]))
	data()["owned"].append(id)
	return true

func why_cannot_bind(champ_id, id) -> String:
	if not db.marks.has(id):
		return "No such mark."
	if not owned(id):
		return "Buy this mark first."
	var only = str(db.marks[id].get("champion", ""))
	if only != "" and only != champ_id:
		return "Only %s can carry this mark." % db.champions.get(only, {}).get("name", "its champion")
	var need = int(db.marks[id].get("stars", 3))
	if prog.stars(champ_id) < need:
		return "Needs %d stars." % need
	return ""

func bind(champ_id, id) -> bool:
	if why_cannot_bind(champ_id, id) != "":
		return false
	data()["bound"][champ_id] = id
	return true

# Like why_cannot_bind, for a mark already bound (stars dropped, or a champion mark on someone else's slot).
func why_cannot_bind_owned(champ_id, id) -> String:
	var only = str(db.marks[id].get("champion", ""))
	if only != "" and only != champ_id:
		return "not this champion's mark"
	if prog.stars(champ_id) < int(db.marks[id].get("stars", 3)):
		return "needs stars"
	return ""

func unbind(champ_id):
	data()["bound"].erase(champ_id)

# The power a champion's mark adds to its adventures ("" when none, or the champion lost the stars for it).
func power_for(champ_id) -> String:
	var id = bound(champ_id)
	if id == "" or why_cannot_bind_owned(champ_id, id) != "":
		return ""
	return str(db.marks[id]["power"])
