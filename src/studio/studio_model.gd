extends RefCounted
# Content studio data model: the player's own pack ("custom"), with undo/redo, duplication, search,
# validation, saving, and import/export. No UI here, so everything is testable headlessly.
const Validator = preload("res://src/content/validator.gd")
const KINDS = ["cards", "items", "powers", "relics", "decks", "encounters", "champions", "constellations", "adventures", "economy", "quests"]
const PACK_ID = "custom"
const MAX_UNDO = 100

var db
var root = "user://packs"
var pack = {}            # kind -> {id: entry}
var undo_stack = []
var redo_stack = []
var dirty = false

func _init(card_db, packs_root = "user://packs"):
	db = card_db
	root = packs_root
	for kind in KINDS:
		pack[kind] = {}
	load_pack()

func dir():
	return "%s/%s" % [root, PACK_ID]

# ---------- persistence ----------
func load_pack():
	for kind in KINDS:
		pack[kind] = {}
		var path = "%s/%s.json" % [dir(), kind]
		if not FileAccess.file_exists(path):
			continue
		var data = JSON.parse_string(FileAccess.get_file_as_string(path))
		if typeof(data) == TYPE_DICTIONARY and typeof(data.get(kind)) == TYPE_ARRAY:
			for e in data[kind]:
				if typeof(e) == TYPE_DICTIONARY and e.has("id"):
					pack[kind][e["id"]] = db._ints(e)
	undo_stack = []
	redo_stack = []
	dirty = false

func save_pack():
	if DirAccess.dir_exists_absolute(dir()) and FileAccess.file_exists("%s/pack.json" % dir()):
		load("res://src/packs/pack_manager.gd").new(root).backup(PACK_ID)
	DirAccess.make_dir_recursive_absolute(dir())
	var manifest = {"schema_version": 1, "id": PACK_ID, "name": "My Content", "version": "1.0.0", "dependencies": ["base"]}
	_write("%s/pack.json" % dir(), manifest)
	for kind in KINDS:
		var list = []
		var ids = pack[kind].keys()
		ids.sort()
		for id in ids:
			list.append(pack[kind][id])
		_write("%s/%s.json" % [dir(), kind], {"schema_version": 1, kind: list})
	dirty = false
	return true

func _write(path, data):
	var f = FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(data, "  "))
	f.close()
	return true

# ---------- undo / redo ----------
func _snapshot():
	undo_stack.append(JSON.stringify(pack))
	if undo_stack.size() > MAX_UNDO:
		undo_stack.pop_front()
	redo_stack = []
	dirty = true

func undo():
	if undo_stack.is_empty():
		return false
	redo_stack.append(JSON.stringify(pack))
	pack = db._ints(JSON.parse_string(undo_stack.pop_back()))
	dirty = true
	return true

func redo():
	if redo_stack.is_empty():
		return false
	undo_stack.append(JSON.stringify(pack))
	pack = db._ints(JSON.parse_string(redo_stack.pop_back()))
	dirty = true
	return true

# ---------- entries ----------
func is_custom(kind, id):
	return pack[kind].has(id)

func get_entry(kind, id) -> Variant:
	if pack[kind].has(id):
		return pack[kind][id]
	var table = db.get(kind)
	return table[id] if table.has(id) else null

func free_id(base_name):
	var slug = ""
	for ch in base_name.to_lower():
		slug += ch if (ch >= "a" and ch <= "z") or (ch >= "0" and ch <= "9") else "_"
	slug = slug.strip_edges()
	if slug == "":
		slug = "entry"
	var id = "%s:%s" % [PACK_ID, slug]
	var n = 2
	while _id_taken(id):
		id = "%s:%s_%d" % [PACK_ID, slug, n]
		n += 1
	return id

func _id_taken(id):
	for kind in KINDS:
		if pack[kind].has(id) or db.get(kind).has(id):
			return true
	return false

static func template(kind):
	match kind:
		"cards":
			return {"name": "New Unit", "type": "unit", "cost": 2, "power": 2, "health": 2, "keywords": [], "abilities": []}
		"economy":
			return {"name": "New Reward Profile", "multiplier": 1, "wild_fragment_substitute": true, "per_battle_win": {"fragments": 2},
				"default_rewards": {"win": {"fragments": 10, "gemstones": 15}, "loss": {"fragments": 2}}, "adventure_rewards": {}}
		"quests":
			return {"name": "New Quest", "text": "Win 3 battles in adventures.", "period": "daily", "stat": "battles_won", "target": 3,
				"reward": {"legend_xp": 50, "gemstones": 20}}
		"items":
			return {"name": "New Item", "rarity": "common", "text": "+1|+0.", "applies_to": ["unit", "champion"], "power": 1}
		"powers":
			return {"name": "New Power", "rarity": "common", "text": "", "abilities": [{"trigger": "round_start", "effects": [{"op": "draw", "amount": 1}]}]}
		"relics":
			return {"name": "New Relic", "rarity": "common", "text": "", "abilities": [{"trigger": "game_start", "effects": [{"op": "gain_spell_mana", "amount": 1}]}]}
		"decks":
			return {"name": "New Deck", "cards": {"base:recruit": 3, "base:shieldbearer": 3, "base:spark": 3, "base:troll": 3}}
		"encounters":
			return {"name": "New Battle", "description": "", "player": {"deck": "base:deck_veyra", "nexus": 20, "powers": []},
				"enemy": {"deck": "base:deck_kael", "nexus": 20, "powers": [], "personality": "midrange"}}
		"champions":
			return {"name": "New Champion", "card": "base:veyra", "region": "Custom", "description": "", "starter_deck": "base:starter_veyra",
				"progression": "base:default_levels", "unlock": {}, "level_rewards": []}
		"constellations":
			var nodes = []
			var costs = [{"fragments": 10}, {"fragments": 25}, {"fragments": 50, "star_crystals": 1}, {"fragments": 80, "star_crystals": 2},
				{"fragments": 120, "star_crystals": 3}, {"fragments": 200, "nova_crystals": 1}]
			for i in range(6):
				nodes.append({"id": "s%d" % (i + 1), "name": "%d Star%s" % [i + 1, "" if i == 0 else "s"], "kind": "star", "star": i + 1,
					"x": i, "y": 1, "requires": [] if i == 0 else ["s%d" % i], "cost": costs[i], "effect": {"max_nexus": 1}})
			return {"name": "New Constellation", "champion": "base:champ_veyra", "default": false, "nodes": nodes}
		"adventures":
			return {"name": "New Adventure", "description": "", "difficulty": 1, "champions": ["base:champ_veyra", "base:champ_orla", "base:champ_kael"],
				"start": {"nexus": 20, "gold": 0, "nodes": ["s1"]}, "healer_amount": 8, "xp": {"per_win": 40, "completion": 300},
				"pools": {"cards": ["base:shieldbearer", "base:brute", "base:troll", "base:spark", "base:bolt", "base:ward"],
					"powers": ["base:power_vanguard", "base:power_ember", "base:power_quick_study"],
					"relics": ["base:relic_whetstone", "base:relic_sturdy_boots"]},
				"nodes": [
					{"id": "s1", "type": "encounter", "name": "First Battle", "x": 0, "y": 1, "next": ["s2"],
						"enemy": {"deck": "base:deck_kael", "nexus": 8, "personality": "aggressive"}, "reward": {"gold": 10, "choose": "card"}},
					{"id": "s2", "type": "healer", "name": "Spring", "x": 1, "y": 1, "next": ["s3"], "heal": 8},
					{"id": "s3", "type": "boss", "name": "The Boss", "x": 2, "y": 1, "next": [],
						"enemy": {"deck": "base:deck_warden", "nexus": 16, "personality": "midrange"}, "reward": {"gold": 50, "choose": "relic"}}]}
	return {"name": "New"}

func create(kind, name = ""):
	var e = template(kind)
	if name != "":
		e["name"] = name
	e["id"] = free_id(e["name"])
	_snapshot()
	pack[kind][e["id"]] = e
	return e["id"]

# Copies any entry (base or custom) into the custom pack under a new id.
func duplicate_entry(kind, id):
	var src = get_entry(kind, id)
	if src == null:
		return ""
	var e = src.duplicate(true)
	e["name"] = src.get("name", "Copy") + " (copy)"
	e["id"] = free_id(src.get("name", "copy") + "_copy")
	_snapshot()
	pack[kind][e["id"]] = e
	return e["id"]

# Replaces a custom entry with an edited version. Changing the id renames it.
func update(kind, old_id, entry):
	if not pack[kind].has(old_id):
		return false
	_snapshot()
	pack[kind].erase(old_id)
	pack[kind][entry["id"]] = entry.duplicate(true)
	return true

func delete(kind, id):
	if not pack[kind].has(id):
		return false
	_snapshot()
	pack[kind].erase(id)
	return true

# ---------- search ----------
# Lists ids of one kind, custom first, matching text in id/name/text and an optional card-type filter.
func search(kind, text = "", filter = "", include_base = true):
	var out = []
	var needle = text.to_lower()
	var sources = [pack[kind]]
	if include_base:
		sources.append(db.get(kind))
	var seen = {}
	for table in sources:
		var ids = table.keys()
		ids.sort()
		for id in ids:
			if seen.has(id):
				continue
			var e = table[id]
			if filter != "" and e.get("type", e.get("rarity", "")) != filter:
				continue
			var hay = (id + " " + str(e.get("name", "")) + " " + str(e.get("text", ""))).to_lower()
			if needle == "" or hay.contains(needle):
				out.append(id)
				seen[id] = true
	return out

# ---------- validation ----------
func extra_tables():
	return pack

func validate_entry(kind, entry):
	return Validator.new(db).validate(kind, entry, extra_tables())

func validate_all():
	var errors = []
	var v = Validator.new(db)
	for kind in KINDS:
		for id in pack[kind]:
			errors.append_array(v.validate(kind, pack[kind][id], extra_tables()))
	return errors

# ---------- import / export ----------
func export_to(path):
	var bundle = {"format": "poc-pack", "schema_version": 1, "id": PACK_ID, "content": {}}
	for kind in KINDS:
		bundle["content"][kind] = pack[kind].values()
	return _write(path, bundle)

# Imports a bundle as untrusted content: every entry is validated; nothing is executed.
# Entries whose id exists already are skipped unless `replace` is true. Returns {added, skipped, errors}.
func import_from(path, replace = false):
	var result = {"added": 0, "skipped": 0, "errors": []}
	if not FileAccess.file_exists(path):
		result["errors"].append("File not found: " + path)
		return result
	var data = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(data) != TYPE_DICTIONARY or data.get("format", "") != "poc-pack" or typeof(data.get("content")) != TYPE_DICTIONARY:
		result["errors"].append("Not a pack file.")
		return result
	var incoming = {}
	for kind in KINDS:
		incoming[kind] = {}
		var list = data["content"].get(kind, [])
		if typeof(list) != TYPE_ARRAY:
			continue
		for e in list:
			if typeof(e) == TYPE_DICTIONARY and typeof(e.get("id")) == TYPE_STRING and e["id"].begins_with(PACK_ID + ":"):
				incoming[kind][e["id"]] = db._ints(e)
			else:
				result["errors"].append("%s entry skipped: ids must start with %s:" % [kind, PACK_ID])
	var merged = {}
	for kind in KINDS:
		merged[kind] = pack[kind].duplicate(true)
		merged[kind].merge(incoming[kind], replace)
	var v = Validator.new(db)
	_snapshot()
	for kind in KINDS:
		for id in incoming[kind]:
			if pack[kind].has(id) and not replace:
				result["skipped"] += 1
				continue
			var errs = v.validate(kind, incoming[kind][id], merged)
			if errs.is_empty():
				pack[kind][id] = incoming[kind][id]
				result["added"] += 1
			else:
				result["errors"].append_array(errs)
	return result
