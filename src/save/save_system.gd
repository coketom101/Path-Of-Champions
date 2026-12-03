extends RefCounted
# Versioned JSON profiles with a one-step backup.
const VERSION = 1
var root = "user://profiles"

func _init(root_dir = "user://profiles"):
	root = root_dir

func new_profile(profile_name):
	return {"save_version": VERSION, "name": profile_name, "wins": 0, "losses": 0}

func _path(id):
	return "%s/%s.json" % [root, id.validate_filename()]

func save(id, data):
	DirAccess.make_dir_recursive_absolute(root)
	var path = _path(id)
	var tmp = path + ".tmp"
	var f = FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(data, "  "))
	f.close()
	if FileAccess.file_exists(path):
		if _read(path) != null:
			DirAccess.copy_absolute(path, path + ".bak")
		DirAccess.remove_absolute(path)
	return DirAccess.rename_absolute(tmp, path) == OK

# Falls back to the backup if the main file is missing or corrupt.
func load_profile(id) -> Variant:
	for path in [_path(id), _path(id) + ".bak"]:
		var data = _read(path)
		if data != null:
			return migrate(data)
	return null

func _read(path) -> Variant:
	if not FileAccess.file_exists(path):
		return null
	var json = JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK:
		return null
	if typeof(json.data) != TYPE_DICTIONARY or not json.data.has("save_version"):
		return null
	return json.data

func migrate(data) -> Variant:
	var v = int(data["save_version"])
	if v > VERSION:
		return null  # written by a newer game version; never overwrite blindly
	if v < 1:
		data["losses"] = data.get("losses", 0)
	data["save_version"] = VERSION
	for key in ["wins", "losses"]:
		data[key] = int(data.get(key, 0))
	return data
