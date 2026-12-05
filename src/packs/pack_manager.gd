extends RefCounted
# Content packs on disk: user://packs/<pack id>/ with pack.json (manifest) and one JSON file per kind, plus an
# optional overrides.json of balance patches to content from other packs. Handles enable/disable, load order,
# dependencies, conflicts, import/export, duplication and version backups. No UI here.
#
# Rules: entries in pack X must have ids starting with "X:" (so packs never clash by accident). A pack changes
# content it does not own only through overrides.json; when two packs patch the same field, the later pack in
# the load order wins and the conflict is reported. Everything is validated; nothing is executed.
const KINDS = ["music", "keywords", "cards", "items", "powers", "relics", "decks", "encounters", "champions", "constellations", "adventures", "economy", "quests"]
const CONFIG = "packs.json"
const BACKUPS = "_backups"
const MAX_BACKUPS = 10
const Validator = preload("res://src/content/validator.gd")

var root = "user://packs"
var bundled_root = ""   # read-only packs that ship with the game (res://content/packs); "" for none
var problems = []
var conflicts = []

func _init(packs_root = "user://packs", bundled = ""):
	root = packs_root
	bundled_root = bundled

# A pack installed by the player lives under `root`. A bundled pack is read from the game folder unless the
# player has installed one with the same id (that copy wins).
func pack_dir(id):
	if is_bundled(id):
		return "%s/%s" % [bundled_root, id]
	return own_dir(id)

# Where the player's own copy of a pack lives (imports and restores always write here).
func own_dir(id):
	return "%s/%s" % [root, id]

func bundled_ids():
	var out = []
	if bundled_root == "" or not DirAccess.dir_exists_absolute(bundled_root):
		return out
	for d in DirAccess.get_directories_at(bundled_root):
		if not d.begins_with("_") and not d.begins_with(".") and FileAccess.file_exists("%s/%s/pack.json" % [bundled_root, d]):
			out.append(d)
	out.sort()
	return out

# Shipped with the game and not replaced by a player copy: it can be disabled but not deleted or changed.
func is_bundled(id):
	return bundled_ids().has(id) and not DirAccess.dir_exists_absolute("%s/%s" % [root, id])

# ---------- listing and settings ----------
func pack_ids():
	var out = bundled_ids()
	if DirAccess.dir_exists_absolute(root):
		for d in DirAccess.get_directories_at(root):
			if d.begins_with("_") or d.begins_with(".") or out.has(d):
				continue
			out.append(d)
	out.sort()
	return out

func manifest(id):
	var m = _read("%s/pack.json" % pack_dir(id))
	if typeof(m) != TYPE_DICTIONARY:
		m = {}
	m["id"] = id
	if not m.has("name"):
		m["name"] = id
	if not m.has("version"):
		m["version"] = "0.0.0"
	if typeof(m.get("dependencies")) != TYPE_ARRAY:
		m["dependencies"] = ["base"]
	return m

func entry_counts(id):
	var out = {}
	for kind in KINDS:
		var data = _read("%s/%s.json" % [pack_dir(id), kind])
		if typeof(data) == TYPE_DICTIONARY and typeof(data.get(kind)) == TYPE_ARRAY and not data[kind].is_empty():
			out[kind] = data[kind].size()
	var ov = _read("%s/overrides.json" % pack_dir(id))
	if typeof(ov) == TYPE_DICTIONARY:
		var n = 0
		for kind in KINDS:
			if typeof(ov.get(kind)) == TYPE_ARRAY:
				n += ov[kind].size()
		if n > 0:
			out["overrides"] = n
	return out

func settings():
	var s = _read("%s/%s" % [root, CONFIG])
	if typeof(s) != TYPE_DICTIONARY:
		s = {}
	if typeof(s.get("disabled")) != TYPE_ARRAY:
		s["disabled"] = []
	if typeof(s.get("order")) != TYPE_ARRAY:
		s["order"] = []
	return s

func _save_settings(s):
	DirAccess.make_dir_recursive_absolute(root)
	return _write("%s/%s" % [root, CONFIG], s)

func is_enabled(id):
	return not settings()["disabled"].has(id)

func set_enabled(id, on):
	var s = settings()
	s["disabled"].erase(id)
	if not on:
		s["disabled"].append(id)
	return _save_settings(s)

# Moves a pack earlier (-1) or later (+1) in the load order. Later packs win override conflicts.
func move(id, step):
	var order = ordered_ids()
	var i = order.find(id)
	var j = i + step
	if i < 0 or j < 0 or j >= order.size():
		return false
	order[i] = order[j]
	order[j] = id
	var s = settings()
	s["order"] = order
	return _save_settings(s)

# All packs in the user's order (packs not yet ordered go last, alphabetically).
func ordered_ids():
	var ids = pack_ids()
	var out = []
	for id in settings()["order"]:
		if ids.has(id) and not out.has(id):
			out.append(id)
	for id in ids:
		if not out.has(id):
			out.append(id)
	return out

# Enabled packs in load order with dependencies first. Packs with a missing, disabled or circular
# dependency are left out and reported in `problems`.
func load_order():
	var wanted = []
	for id in ordered_ids():
		if is_enabled(id):
			wanted.append(id)
	var out = []
	var visiting = {}
	for id in wanted:
		_visit(id, wanted, out, visiting, [])
	return out

func _visit(id, wanted, out, visiting, chain):
	if out.has(id):
		return true
	if visiting.get(id, false):
		problems.append("Pack %s: circular dependency (%s)" % [id, " -> ".join(PackedStringArray(chain + [id]))])
		return false
	visiting[id] = true
	for dep in manifest(id)["dependencies"]:
		if dep == "base":
			continue
		if not pack_ids().has(dep):
			problems.append("Pack %s needs pack %s, which is not installed." % [id, dep])
			visiting[id] = false
			return false
		if not wanted.has(dep):
			problems.append("Pack %s needs pack %s, which is disabled." % [id, dep])
			visiting[id] = false
			return false
		if not _visit(dep, wanted, out, visiting, chain + [id]):
			visiting[id] = false
			return false
	visiting[id] = false
	if not out.has(id):
		out.append(id)
	return true

# ---------- loading ----------
# Loads every enabled pack into the card database, then applies overrides. Returns all problems.
func load_into(db):
	problems = []
	conflicts = []
	var order = load_order()
	for id in order:
		for p in db.load_user_pack(pack_dir(id), id + ":"):
			problems.append("[%s] %s" % [manifest(id)["name"], p])
	_apply_overrides(db, order)
	return problems

func _apply_overrides(db, order):
	var touched = {}   # "kind/id/field" -> pack id
	var checker = Validator.new(db)
	for pid in order:
		var ov = _read("%s/overrides.json" % pack_dir(pid))
		if typeof(ov) != TYPE_DICTIONARY:
			continue
		for kind in KINDS:
			if typeof(ov.get(kind)) != TYPE_ARRAY:
				continue
			for patch in ov[kind]:
				if typeof(patch) != TYPE_DICTIONARY or typeof(patch.get("id")) != TYPE_STRING:
					problems.append("[%s] override without an id skipped" % pid)
					continue
				var id = patch["id"]
				var table = db.get(kind)
				if not table.has(id):
					problems.append("[%s] override for unknown %s %s skipped" % [pid, kind, id])
					continue
				var patched = table[id].duplicate(true)
				for field in patch:
					if field == "id":
						continue
					var key = "%s/%s/%s" % [kind, id, field]
					if touched.has(key) and touched[key] != pid:
						conflicts.append("%s %s: %s set by %s and %s; %s wins (later in the load order)." % [kind, id, field,
							touched[key], pid, pid])
					touched[key] = pid
					patched[field] = db._ints(patch[field])
				var errs = checker.validate(kind, patched)
				if errs.is_empty():
					table[id] = patched
				else:
					problems.append("[%s] override for %s rejected: %s" % [pid, id, errs[0]])

# ---------- import / export / duplicate / delete ----------
# The pack picture an entry names: a card's art.image, or "image" on relics, powers, items and keywords.
static func image_of(e) -> String:
	if typeof(e.get("image")) == TYPE_STRING:
		return e["image"]
	var look = e.get("art", {})
	return str(look.get("image", "")) if typeof(look) == TYPE_DICTIONARY else ""

func export_pack(id, path):
	var bundle = {"format": "poc-pack", "schema_version": 1, "id": id, "manifest": manifest(id), "content": {}}
	for kind in KINDS:
		var data = _read("%s/%s.json" % [pack_dir(id), kind])
		bundle["content"][kind] = data[kind] if typeof(data) == TYPE_DICTIONARY and typeof(data.get(kind)) == TYPE_ARRAY else []
	var ov = _read("%s/overrides.json" % pack_dir(id))
	if typeof(ov) == TYPE_DICTIONARY:
		bundle["overrides"] = ov
	var images = {}
	for kind in bundle["content"]:
		for e in bundle["content"][kind]:
			var img = image_of(e) if typeof(e) == TYPE_DICTIONARY else ""
			if img != "" and Validator.valid_image_path(img) and FileAccess.file_exists("%s/%s" % [pack_dir(id), img]):
				images[img] = Marshalls.raw_to_base64(FileAccess.get_file_as_bytes("%s/%s" % [pack_dir(id), img]))
	if not images.is_empty():
		bundle["images"] = images
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	return _write(path, bundle)

# Installs a bundle as its own pack. An existing pack with the same id is only replaced when `replace` is
# true (it is backed up first). Returns {ok, id, error}.
func import_pack(path, replace = false):
	var data = _read(path)
	if typeof(data) != TYPE_DICTIONARY or data.get("format", "") != "poc-pack" or typeof(data.get("content")) != TYPE_DICTIONARY:
		return {"ok": false, "id": "", "error": "Not a pack file."}
	var id = str(data.get("id", ""))
	if not _valid_id(id) or id == "base":
		return {"ok": false, "id": id, "error": "The pack id must be lowercase letters, digits or _ (and not base)."}
	if pack_ids().has(id):
		if not replace:
			return {"ok": false, "id": id, "error": "A pack called %s is installed already. Use Update to replace it." % id}
		backup(id)
	DirAccess.make_dir_recursive_absolute(own_dir(id))
	var m = data.get("manifest", {})
	if typeof(m) != TYPE_DICTIONARY:
		m = {}
	m["id"] = id
	m["schema_version"] = 1
	m["name"] = str(m.get("name", id))
	m["version"] = str(m.get("version", "1.0.0"))
	if typeof(m.get("dependencies")) != TYPE_ARRAY:
		m["dependencies"] = ["base"]
	_write("%s/pack.json" % own_dir(id), m)
	for kind in KINDS:
		var list = data["content"].get(kind, [])
		_write("%s/%s.json" % [own_dir(id), kind], {"schema_version": 1, kind: list if typeof(list) == TYPE_ARRAY else []})
	if typeof(data.get("overrides")) == TYPE_DICTIONARY:
		_write("%s/overrides.json" % own_dir(id), data["overrides"])
	_write_images(id, data.get("images", {}))
	return {"ok": true, "id": id, "error": ""}

# Pictures carried in a pack file (base64, see StudioModel.export_as_pack): only images/<name>.png|jpg|jpeg|webp
# paths, at most 8 MB, and only bytes that really decode as a picture are written.
func _write_images(id, images):
	if typeof(images) != TYPE_DICTIONARY:
		return
	var StudioModel = load("res://src/studio/studio_model.gd")
	for path in images:
		if not Validator.valid_image_path(path) or typeof(images[path]) != TYPE_STRING:
			continue
		var bytes = Marshalls.base64_to_raw(images[path])
		if bytes.is_empty() or bytes.size() > StudioModel.MAX_IMAGE_BYTES or not StudioModel._is_picture(bytes, str(path).get_extension()):
			continue
		DirAccess.make_dir_recursive_absolute("%s/images" % own_dir(id))
		var f = FileAccess.open("%s/%s" % [own_dir(id), path], FileAccess.WRITE)
		if f != null:
			f.store_buffer(bytes)
			f.close()

# Copies a pack under a new id, renaming its own ids ("old:x" -> "new:x").
func duplicate_pack(id, new_id):
	if not pack_ids().has(id) or not _valid_id(new_id) or new_id == "base" or pack_ids().has(new_id):
		return false
	DirAccess.make_dir_recursive_absolute(pack_dir(new_id))
	for f in DirAccess.get_files_at(pack_dir(id)):
		if not f.ends_with(".json"):
			continue
		var text = FileAccess.get_file_as_string("%s/%s" % [pack_dir(id), f])
		text = text.replace("\"%s:" % id, "\"%s:" % new_id)
		var out = FileAccess.open("%s/%s" % [pack_dir(new_id), f], FileAccess.WRITE)
		out.store_string(text)
		out.close()
	var m = manifest(new_id)
	m["id"] = new_id
	m["name"] = manifest(id)["name"] + " (copy)"
	return _write("%s/pack.json" % pack_dir(new_id), m)

# Deletes a pack after backing it up (it can be restored from the backup folder).
func delete_pack(id):
	if not pack_ids().has(id) or is_bundled(id):
		return false
	backup(id)
	_remove_tree(pack_dir(id))
	var s = settings()
	s["order"].erase(id)
	s["disabled"].erase(id)
	_save_settings(s)
	return true

# ---------- versions ----------
func backup_dir(id):
	return "%s/%s/%s" % [root, BACKUPS, id]

# Copies the pack's files to a timestamped backup and keeps the newest MAX_BACKUPS.
func backup(id) -> String:
	if not DirAccess.dir_exists_absolute(pack_dir(id)):
		return ""
	var stamp = Time.get_datetime_string_from_system(false, false).replace(":", "-").replace("T", "_")
	var name = "%s_v%s" % [stamp, manifest(id)["version"]]
	var n = 2
	while DirAccess.dir_exists_absolute("%s/%s" % [backup_dir(id), name]):
		name = "%s_v%s_%d" % [stamp, manifest(id)["version"], n]
		n += 1
	var dest = "%s/%s" % [backup_dir(id), name]
	_copy_tree(pack_dir(id), dest)
	var all = backups(id)
	while all.size() > MAX_BACKUPS:
		_remove_tree("%s/%s" % [backup_dir(id), all.pop_front()])
	return name

func backups(id):
	if not DirAccess.dir_exists_absolute(backup_dir(id)):
		return []
	var out = Array(DirAccess.get_directories_at(backup_dir(id)))
	out.sort()
	return out

# Restores a backup (the current files are backed up first, so a restore can be undone).
func restore(id, name):
	var src = "%s/%s" % [backup_dir(id), name]
	if not DirAccess.dir_exists_absolute(src):
		return false
	if DirAccess.dir_exists_absolute(own_dir(id)):
		backup(id)
		_remove_tree(own_dir(id))
	_copy_tree(src, own_dir(id))
	return true

# ---------- helpers ----------
# Copies a pack folder with its subfolders (images). Never follows names that climb out of it.
static func _copy_tree(src, dest):
	DirAccess.make_dir_recursive_absolute(dest)
	for f in DirAccess.get_files_at(src):
		DirAccess.copy_absolute("%s/%s" % [src, f], "%s/%s" % [dest, f])
	for d in DirAccess.get_directories_at(src):
		if d != "." and d != "..":
			_copy_tree("%s/%s" % [src, d], "%s/%s" % [dest, d])

static func _remove_tree(dir):
	if not DirAccess.dir_exists_absolute(dir):
		return
	for d in DirAccess.get_directories_at(dir):
		if d != "." and d != "..":
			_remove_tree("%s/%s" % [dir, d])
	for f in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute("%s/%s" % [dir, f])
	DirAccess.remove_absolute(dir)
static func _valid_id(id):
	if id == "" or id.length() > 40:
		return false
	for ch in id:
		if not ((ch >= "a" and ch <= "z") or (ch >= "0" and ch <= "9") or ch == "_"):
			return false
	return true

func _read(path) -> Variant:
	if not FileAccess.file_exists(path):
		return null
	return JSON.parse_string(FileAccess.get_file_as_string(path))

func _write(path, data):
	var f = FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(data, "  "))
	f.close()
	return true
