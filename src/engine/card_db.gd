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
