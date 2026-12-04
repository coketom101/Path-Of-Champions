extends RefCounted
var cards = {}
var decks = {}
var powers = {}
var encounters = {}
var keywords = {}
var adventures = {}
var relics = {}
var champions = {}
var progression = {}
var constellations = {}
var economy = {}
var errors = []

func load_pack(dir_path):
	for kind in ["cards", "decks", "powers", "encounters", "keywords", "adventures", "relics", "champions", "progression", "constellations", "economy"]:
		var path = "%s/%s.json" % [dir_path, kind]
		if not FileAccess.file_exists(path):
			continue
		var data = JSON.parse_string(FileAccess.get_file_as_string(path))
		if typeof(data) != TYPE_DICTIONARY or not data.has(kind):
			errors.append("Invalid content file: " + path)
			continue
		var table = get(kind)
		for entry in data[kind]:
			var e = _ints(entry)
			if table.has(e["id"]):
				errors.append("Duplicate id: " + e["id"])
				continue
			table[e["id"]] = e
	return errors.is_empty()

# Godot parses every JSON number as float.
func _ints(v) -> Variant:
	if typeof(v) == TYPE_FLOAT and v == floor(v):
		return int(v)
	if typeof(v) == TYPE_DICTIONARY:
		var d = {}
		for k in v:
			d[k] = _ints(v[k])
		return d
	if typeof(v) == TYPE_ARRAY:
		var a = []
		for x in v:
			a.append(_ints(x))
		return a
	return v

func deck_list(deck_id):
	var out = []
	var counts = decks[deck_id]["cards"]
	for card_id in counts:
		for i in range(counts[card_id]):
			out.append(card_id)
	return out

# Powers and relics share one ability format; combat looks both up through here.
func ability_source(id) -> Variant:
	if powers.has(id):
		return powers[id]
	if relics.has(id):
		return relics[id]
	return null

# Loads a player-made or imported pack. Its content is untrusted: each entry is validated against
# the already-loaded content plus the pack itself, and only valid entries are added. Returns errors.
# Order matters: an entry is checked only after the kinds it can refer to.
const USER_KINDS = ["cards", "powers", "relics", "decks", "encounters", "champions", "constellations", "adventures"]

# `prefix`: when set, every id in the pack must start with it (a pack only adds content in its own namespace).
func load_user_pack(dir_path, prefix = "") -> Array:
	var problems = []
	var incoming = {}
	for kind in USER_KINDS:
		incoming[kind] = {}
		var path = "%s/%s.json" % [dir_path, kind]
		if not FileAccess.file_exists(path):
			continue
		var data = JSON.parse_string(FileAccess.get_file_as_string(path))
		if typeof(data) != TYPE_DICTIONARY or typeof(data.get(kind)) != TYPE_ARRAY:
			problems.append("Invalid file: " + path)
			continue
		for e in data[kind]:
			if typeof(e) != TYPE_DICTIONARY or typeof(e.get("id")) != TYPE_STRING:
				continue
			if prefix != "" and not e["id"].begins_with(prefix):
				problems.append("%s: ids in this pack must start with %s" % [e["id"], prefix])
				continue
			if get(kind).has(e["id"]):
				problems.append("%s: id already used by loaded content" % e["id"])
				continue
			incoming[kind][e["id"]] = _ints(e)
	var checker = load("res://src/content/validator.gd").new(self)
	for kind in USER_KINDS:
		for id in incoming[kind].keys():
			var errs = checker.validate(kind, incoming[kind][id], incoming)
			if errs.is_empty():
				get(kind)[id] = incoming[kind][id]
			else:
				problems.append_array(errs)
				incoming[kind].erase(id)
	return problems
