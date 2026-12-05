extends RefCounted
# Cosmetics (no UI, tested): card backs, board themes and Nexus styles that achievements unlock.
# The list is assets/cosmetics/cosmetics.json ({"cosmetics": [...]}); every look is drawn in code (CardWidget
# back_style, main._board_zone, HudWidgets nexus shape), so no picture files are needed.
# An entry: id, slot (card_back, board, nexus), name, text, unlock and look. unlock is one of
#   {"default": true}                    always owned
#   {"achievement": "<quest id>"}         owned once that achievement is done (claimed or not)
#   {"legend_level": n}                  owned from that Legend level
# What you wear lives in profile["cosmetics"] = {"equipped": {slot: id}, "seen": [ids shown as owned]}.
const FILE = "res://assets/cosmetics/cosmetics.json"
const SLOTS = ["card_back", "board", "nexus"]
const SLOT_NAMES = {"card_back": "Card backs", "board": "Board themes", "nexus": "Nexus styles"}

var items = {}       # id -> entry
var order = []       # ids in file order
var profile
var goals            # Goals (achievements and Legend level); null means only defaults are owned

static func load_list(path = FILE) -> Array:
	if not FileAccess.file_exists(path):
		return []
	var f = FileAccess.open(path, FileAccess.READ)
	if f == null:
		return []
	var data = JSON.parse_string(f.get_as_text())
	if typeof(data) != TYPE_DICTIONARY or typeof(data.get("cosmetics")) != TYPE_ARRAY:
		return []
	return data["cosmetics"]

func _init(profile_data, goal_book = null, list = null):
	profile = profile_data
	goals = goal_book
	for e in (list if list != null else load_list()):
		if typeof(e) != TYPE_DICTIONARY or not SLOTS.has(str(e.get("slot", ""))) or str(e.get("id", "")) == "" or items.has(e["id"]):
			continue
		items[e["id"]] = e
		order.append(e["id"])
	if typeof(profile.get("cosmetics")) != TYPE_DICTIONARY:
		profile["cosmetics"] = {}
	var c = profile["cosmetics"]
	if typeof(c.get("equipped")) != TYPE_DICTIONARY:
		c["equipped"] = {}
	if typeof(c.get("seen")) != TYPE_ARRAY:
		c["seen"] = []

# Problems in a cosmetics list (the validator and a test use it): unknown slots, missing looks, bad unlocks,
# achievements that do not exist (all_quests: the quest ids known, or null to skip that check).
static func check(list, all_quests = null) -> Array:
	var out = []
	var ids = {}
	var defaults = {}
	for e in list:
		var id = str(e.get("id", ""))
		if id == "" or ids.has(id):
			out.append("cosmetic id missing or repeated: '%s'" % id)
		ids[id] = true
		if not SLOTS.has(str(e.get("slot", ""))):
			out.append("%s: unknown slot '%s'" % [id, e.get("slot", "")])
		if typeof(e.get("look")) != TYPE_DICTIONARY or e["look"].is_empty():
			out.append("%s: no look" % id)
		var u = e.get("unlock", {})
		if typeof(u) != TYPE_DICTIONARY or not (u.has("default") or u.has("achievement") or u.has("legend_level")):
			out.append("%s: unlock must be default, achievement or legend_level" % id)
		elif u.get("default", false):
			defaults[str(e.get("slot", ""))] = true
		elif u.has("achievement") and all_quests != null and not all_quests.has(u["achievement"]):
			out.append("%s: unknown achievement %s" % [id, u["achievement"]])
	for slot in SLOTS:
		if not defaults.has(slot):
			out.append("no default %s" % slot)
	return out

func in_slot(slot) -> Array:
	return order.filter(func(id): return items[id]["slot"] == slot)

func default_of(slot) -> String:
	for id in in_slot(slot):
		if items[id].get("unlock", {}).get("default", false):
			return id
	var all = in_slot(slot)
	return all[0] if not all.is_empty() else ""

func is_owned(id) -> bool:
	if not items.has(id):
		return false
	var u = items[id].get("unlock", {})
	if u.get("default", false):
		return true
	if goals == null:
		return false
	if u.has("achievement"):
		var q = str(u["achievement"])
		return goals.has_quest(q) and (goals.is_claimed(q) or goals.is_done(q))
	if u.has("legend_level"):
		return goals.legend_level() >= int(u["legend_level"])
	return false

# How to unlock it, for the screen ("Unlocked" when owned).
func unlock_text(id) -> String:
	if is_owned(id):
		return "Unlocked"
	var u = items.get(id, {}).get("unlock", {})
	if u.has("achievement"):
		var q = goals.quest(u["achievement"]) if goals != null and goals.has_quest(u["achievement"]) else {}
		var qname = str(q.get("name", u["achievement"]))
		if goals != null and goals.has_quest(u["achievement"]):
			return "Achievement: %s (%d/%d)" % [qname, min(goals.progress(u["achievement"]), int(q.get("target", 1))), int(q.get("target", 1))]
		return "Achievement: " + qname
	if u.has("legend_level"):
		return "Reach Legend %d" % int(u["legend_level"])
	return ""

func equipped(slot) -> String:
	var id = str(profile["cosmetics"]["equipped"].get(slot, ""))
	if items.has(id) and items[id]["slot"] == slot and is_owned(id):
		return id
	return default_of(slot)

# Wears an owned cosmetic. Returns false (and changes nothing) for a locked or unknown one.
func equip(id) -> bool:
	if not is_owned(id):
		return false
	profile["cosmetics"]["equipped"][items[id]["slot"]] = id
	return true

# The look of what a slot wears (an empty Dictionary when the list has nothing for it).
func look(slot) -> Dictionary:
	var id = equipped(slot)
	return items[id].get("look", {}) if items.has(id) else {}

# Owned cosmetics not yet seen on the Cosmetics screen ("NEW").
func unseen() -> Array:
	var seen = profile["cosmetics"]["seen"]
	return order.filter(func(id): return is_owned(id) and not items[id].get("unlock", {}).get("default", false) and not seen.has(id))

func mark_seen() -> void:
	for id in unseen():
		profile["cosmetics"]["seen"].append(id)

func owned_count() -> Array:
	return [order.filter(func(id): return is_owned(id)).size(), order.size()]
