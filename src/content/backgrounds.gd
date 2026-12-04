extends RefCounted
# Painted backgrounds behind the menus, adventure maps and battles (no UI; src/ui/backdrop.gd shows them).
# The list lives in assets/backgrounds/backgrounds.json; the pictures are drop-in art in art/backgrounds/<id>.jpg
# (ArtFolder kind "backgrounds", so a picture in the art folder beside the .exe or in user://art wins).
# Each entry names the adventures, regions and screens it suits. For a screen the game tries, in order:
#   1. a picture named after the adventure id (art/backgrounds/base--adv_frostmere.jpg: drop-in override)
#   2. the adventure's own "background" field (an entry id)
#   3. entries that list the adventure id
#   4. entries for the adventure's region (homelands such as "The Rift" map to a region through "aliases")
#   5. entries for the region of the battle (the enemy champion's region outside adventures)
#   6. entries for the screen ("menu", "map", "battle")
# and the first that has a picture wins. With none, the animated starfield shows on its own.
const ArtFolder = preload("res://src/content/art_folder.gd")
const MANIFEST = "res://assets/backgrounds/backgrounds.json"

var entries = []        # manifest entries, in file order
var by_id = {}
var aliases = {}        # lower-case homeland -> region name
var finder = Callable() # (kind, id) -> path or ""; ArtFolder.find unless a test sets it

func _init(manifest = null):
	var data = manifest if manifest is Dictionary else load_manifest()
	for e in data.get("backgrounds", []):
		if e is Dictionary and str(e.get("id", "")) != "":
			entries.append(e)
			by_id[str(e["id"])] = e
	for k in data.get("aliases", {}):
		aliases[_norm(k)] = str(data["aliases"][k])

static func load_manifest(path = MANIFEST) -> Dictionary:
	var text = FileAccess.get_file_as_string(path)
	if text == "":
		return {}
	var parsed = JSON.parse_string(text)
	return parsed if parsed is Dictionary else {}

static func _norm(s):
	var t = str(s).strip_edges()
	if t.to_lower().begins_with("placeholder:"):
		t = t.substr(12).strip_edges()
	return t.to_lower()

# The base region for a region or homeland name ("The Rift" -> "hollowfen"), lower case.
func region_key(name) -> String:
	var n = _norm(name)
	return _norm(aliases[n]) if aliases.has(n) else n

func _matching(field, value) -> Array:
	var out = []
	var want = region_key(value) if field == "regions" else str(value).to_lower()
	if want == "":
		return out
	for e in entries:
		for v in e.get(field, []):
			var have = region_key(v) if field == "regions" else str(v).to_lower()
			if have == want:
				out.append(e)
				break
	return out

# Every source to try, in order: [{"kind": "adventure"|"entry", "id": ...}].
# ctx: {"screen": "menu"|"map"|"battle", "adventure": adventure dict or {}, "region": region name, "seed": int}.
# Several entries at one step are rotated by ctx.seed so different adventures and battles vary.
func candidates(ctx) -> Array:
	var out = []
	var adv = ctx.get("adventure", {})
	adv = adv if adv is Dictionary else {}
	var aid = str(adv.get("id", ""))
	var spin = int(ctx.get("seed", 0))
	if aid != "":
		out.append({"kind": "adventure", "id": aid})
		if str(adv.get("background", "")) != "":
			out.append({"kind": "entry", "id": str(adv["background"])})
		_add(out, _matching("adventures", aid), spin)
		_add(out, _matching("regions", adv.get("region", "")), spin)
	_add(out, _matching("regions", ctx.get("region", "")), spin)
	_add(out, _matching("screens", ctx.get("screen", "")), spin)
	return out

func _add(out, found, spin):
	var n = found.size()
	for i in n:
		var e = found[(i + absi(spin)) % n]
		var c = {"kind": "entry", "id": str(e["id"])}
		if not out.has(c):
			out.append(c)

func _find(id) -> String:
	return str(finder.call("backgrounds", id)) if finder.is_valid() else ArtFolder.find("backgrounds", id)

# {"id": entry id or adventure id, "path": picture path} for the first candidate with a picture; {} when none has one.
func pick(ctx) -> Dictionary:
	for c in candidates(ctx):
		var path = _find(c["id"])
		if path != "":
			return {"id": c["id"], "path": path}
	return {}

# [title line, detail line] for each picture, for the Credits screen.
func credit_lines() -> Array:
	var out = []
	for e in entries:
		var uses = []
		for f in ["regions", "screens", "adventures"]:
			for v in e.get(f, []):
				uses.append(str(v))
		var bits = [str(e.get("license", ""))]
		if not uses.is_empty():
			bits.append(", ".join(PackedStringArray(uses)))
		if str(e.get("source_url", "")) != "":
			bits.append(str(e["source_url"]))
		var who = str(e.get("artist", ""))
		if str(e.get("year", "")) != "":
			who += " (%s)" % e["year"]
		out.append(["%s  -  %s" % [e.get("title", e["id"]), who], "   -   ".join(PackedStringArray(bits))])
	return out
