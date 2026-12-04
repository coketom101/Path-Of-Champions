extends RefCounted
# Champion Marks, with no UI (docs/designs/poc_gap_list.md row 9): perks you buy once for the whole account
# (content/base/marks.json: cost in currencies) and bind to a champion's mark slot. A champion's slot opens at the
# mark's "stars" (3 for most, 6 for great marks); one mark per champion, changed freely outside an adventure.
# A bound mark adds its "power" to the champion's adventure start bonuses (Progression.start_bonuses).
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

func owned(id) -> bool:
	return prog.profile.get("sandbox", false) or data()["owned"].has(id)

func bound(champ_id) -> String:
	var id = str(data()["bound"].get(champ_id, ""))
	return id if db.marks.has(id) else ""

# The lowest star count any mark needs: below it the champion has no mark slot yet.
func slot_stars() -> int:
	var lo = 99
	for id in ids():
		lo = min(lo, int(db.marks[id].get("stars", 3)))
	return lo

func why_cannot_buy(id) -> String:
	if not db.marks.has(id):
		return "No such mark."
	if owned(id):
		return "Already yours."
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
	var need = int(db.marks[id].get("stars", 3))
	if prog.stars(champ_id) < need:
		return "Needs %d stars." % need
	return ""

func bind(champ_id, id) -> bool:
	if why_cannot_bind(champ_id, id) != "":
		return false
	data()["bound"][champ_id] = id
	return true

func unbind(champ_id):
	data()["bound"].erase(champ_id)

# The power a champion's mark adds to its adventures ("" when none, or the champion lost the stars for it).
func power_for(champ_id) -> String:
	var id = bound(champ_id)
	if id == "" or prog.stars(champ_id) < int(db.marks[id].get("stars", 3)):
		return ""
	return str(db.marks[id]["power"])
