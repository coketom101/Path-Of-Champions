extends RefCounted
# Content studio data model: the player's own pack ("custom"), with undo/redo, duplication, search,
# validation, saving, and import/export. No UI here, so everything is testable headlessly.
const Validator = preload("res://src/content/validator.gd")
const KINDS = ["cards", "items", "powers", "relics", "decks", "encounters", "champions", "constellations", "adventures", "economy", "quests", "curses", "duos", "keywords"]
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
	var slug = slug_of(base_name)
	var id = "%s:%s" % [PACK_ID, slug]
	var n = 2
	while _id_taken(id):
		id = "%s:%s_%d" % [PACK_ID, slug, n]
		n += 1
	return id

# True when `id` is the one free_id made from `name` (custom:<slug> or custom:<slug>_<n>), so renaming may move it.
func is_auto_id(id, name):
	var base = "%s:%s" % [PACK_ID, slug_of(name)]
	if id == base:
		return true
	if not id.begins_with(base + "_"):
		return false
	return id.substr(base.length() + 1).is_valid_int()

static func slug_of(base_name):
	var slug = ""
	for ch in str(base_name).to_lower():
		slug += ch if (ch >= "a" and ch <= "z") or (ch >= "0" and ch <= "9") else "_"
	slug = slug.strip_edges()
	return slug if slug != "" else "entry"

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
		"curses":
			return {"name": "New Curse", "text": "Enemies have 3 more Nexus health.", "heat": 1, "mutators": {"enemy_nexus": 3}}
		"duos":
			return {"name": "New Duo", "text": "Two champions travel together.", "champions": ["base:champ_veyra", "base:champ_kael"],
				"start": {"nexus": 2}, "priority": 100}
		"quests":
			return {"name": "New Quest", "text": "Win 3 battles in adventures.", "period": "daily", "stat": "battles_won", "target": 3,
				"reward": {"legend_xp": 50, "gemstones": 20}}
		"keywords":
			return {"name": "New Keyword", "text": "When I attack: Grant me +1|+0 this round.",
				"abilities": [{"trigger": "on_attack", "effects": [{"op": "buff", "target": "self", "power": 1, "health": 0, "duration": "round"}]}]}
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

# Replaces a custom entry with an edited version. Changing the id renames it, and every reference to the
# old id in the pack follows (a champion's constellation, relic and star powers keep pointing at it).
func update(kind, old_id, entry):
	return batch([[kind, old_id, entry]])

# Several changes as one undo step. Each change is [kind, old_id, entry]: old_id "" adds the entry,
# entry null deletes old_id. Fails (and changes nothing) if an edited or deleted entry is not in the pack.
func batch(changes):
	for ch in changes:
		if ch[1] != "" and not pack[ch[0]].has(ch[1]):
			return false
	if changes.is_empty():
		return false
	_snapshot()
	var renames = {}
	for ch in changes:
		var k = ch[0]
		if ch[1] != "":
			pack[k].erase(ch[1])
		if ch[2] != null:
			var e = ch[2].duplicate(true)
			pack[k][e["id"]] = e
			if ch[1] != "" and ch[1] != e["id"]:
				renames[ch[1]] = e["id"]
	if not renames.is_empty():
		for k in KINDS:
			for id in pack[k].keys():
				pack[k][id] = remap_ids(pack[k][id], renames)
	return true

# A deep copy of `v` with every string (and dictionary key) found in `ids` replaced by its new id.
static func remap_ids(v, ids):
	match typeof(v):
		TYPE_STRING:
			return ids.get(v, v)
		TYPE_ARRAY:
			var out = []
			for x in v:
				out.append(remap_ids(x, ids))
			return out
		TYPE_DICTIONARY:
			var out = {}
			for key in v:
				out[ids.get(key, key) if typeof(key) == TYPE_STRING else key] = remap_ids(v[key], ids)
			return out
	return v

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
func export_to(path, only = {}):
	var bundle = {"format": "poc-pack", "schema_version": 1, "id": PACK_ID, "content": {}}
	for kind in KINDS:
		var list = []
		for id in pack[kind]:
			if only.is_empty() or only.get(kind, []).has(id):
				list.append(pack[kind][id])
		bundle["content"][kind] = list
	# Pictures the cards use travel inside the file (base64), so a shared pack keeps its art.
	var images = {}
	for e in bundle["content"]["cards"]:
		var img = image_of(e)
		if img != "" and FileAccess.file_exists("%s/%s" % [dir(), img]):
			images[img] = Marshalls.raw_to_base64(FileAccess.get_file_as_bytes("%s/%s" % [dir(), img]))
	if not images.is_empty():
		bundle["images"] = images
	return _write(path, bundle)

# Writes everything in the studio pack as a content pack of its own that the Packs screen installs: a pack id made
# from `name`, every "custom:" id renamed to "<pack id>:", a manifest, and the pictures the cards use.
# Returns {ok, id, error}.
func export_as_pack(path, name, version = "1.0.0", description = ""):
	var id = pack_id_for(name)
	if id == "":
		return {"ok": false, "id": "", "error": "Give the pack a name with letters or digits."}
	var bundle = {"format": "poc-pack", "schema_version": 1, "id": id,
		"manifest": {"id": id, "name": str(name).strip_edges(), "version": str(version), "description": str(description), "dependencies": ["base"]},
		"content": {}}
	var images = {}
	for kind in KINDS:
		var ids = pack[kind].keys()
		ids.sort()
		var list = []
		for eid in ids:
			list.append(pack[kind][eid])
			var img = image_of(pack[kind][eid])
			if img != "" and FileAccess.file_exists("%s/%s" % [dir(), img]):
				images[img] = Marshalls.raw_to_base64(FileAccess.get_file_as_bytes("%s/%s" % [dir(), img]))
		bundle["content"][kind] = list
	var text = JSON.stringify(bundle["content"]).replace("\"%s:" % PACK_ID, "\"%s:" % id)
	bundle["content"] = db._ints(JSON.parse_string(text))
	if not images.is_empty():
		bundle["images"] = images
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	if not _write(path, bundle):
		return {"ok": false, "id": id, "error": "Could not write " + path}
	return {"ok": true, "id": id, "error": ""}

# A pack id from a pack name: lowercase letters, digits and _, never base or custom.
static func pack_id_for(name):
	var out = ""
	for ch in str(name).to_lower():
		out += ch if (ch >= "a" and ch <= "z") or (ch >= "0" and ch <= "9") else "_"
	while out.contains("__"):
		out = out.replace("__", "_")
	out = out.trim_prefix("_").trim_suffix("_").left(40)
	if out == "" or out == "base" or out == PACK_ID:
		return "" if out == "" else out + "_pack"
	return out

# The pack picture an entry names: a card's art.image, or "image" on relics, powers, items and keywords.
static func image_of(card):
	if typeof(card.get("image")) == TYPE_STRING:
		return card["image"]
	var look = card.get("art", {})
	return str(look.get("image", "")) if typeof(look) == TYPE_DICTIONARY else ""

# Pictures from an imported file: only pack image paths (images/<name>.png|jpg|jpeg|webp), at most 8 MB each,
# and only files that really decode as a picture are written.
const MAX_IMAGE_BYTES = 8 * 1024 * 1024
func _import_images(images, errors):
	if typeof(images) != TYPE_DICTIONARY:
		return
	for path in images:
		if not Validator.valid_image_path(path) or typeof(images[path]) != TYPE_STRING:
			errors.append("Picture skipped: " + str(path))
			continue
		var bytes = Marshalls.base64_to_raw(images[path])
		if bytes.is_empty() or bytes.size() > MAX_IMAGE_BYTES or not _is_picture(bytes, path.get_extension()):
			errors.append("Picture skipped: " + str(path))
			continue
		DirAccess.make_dir_recursive_absolute("%s/images" % dir())
		var f = FileAccess.open("%s/%s" % [dir(), path], FileAccess.WRITE)
		if f != null:
			f.store_buffer(bytes)
			f.close()

static func _is_picture(bytes, ext):
	var img = Image.new()
	var err = ERR_FILE_UNRECOGNIZED
	match ext.to_lower():
		"png": err = img.load_png_from_buffer(bytes)
		"jpg", "jpeg": err = img.load_jpg_from_buffer(bytes)
		"webp": err = img.load_webp_from_buffer(bytes)
	return err == OK and not img.is_empty()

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
	_import_images(data.get("images", {}), result["errors"])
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
