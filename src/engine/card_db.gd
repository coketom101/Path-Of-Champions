extends RefCounted
const ArtFolder = preload("res://src/content/art_folder.gd")
const RelicRanks = preload("res://src/progression/relic_ranks.gd")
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
var items = {}
var quests = {}
var legend = {}
var modes = {}
var music = {}         # music tracks (src/content/music_library.gd plays them)
var power_levels = {}   # Power Fantasy levels (src/engine/power_fantasy.gd)
var stops = {}   # stop tiers, traders and library events (src/adventure/wayfarers.gd)
var journeys = {}   # champion journey templates (src/progression/journeys.gd)
var marks = {}   # Champion Marks (src/progression/marks.gd)
var relic_sets = {}   # relic sets and their bonus powers (src/content/relic_sets.gd)
var curses = {}   # optional run curses (src/adventure/run_extras.gd)
var duos = {}   # champion duo bonuses (src/adventure/run_extras.gd)
var relic_rank_rules = {}   # relic upgrade rules of the active economy ({} = RelicRanks.DEFAULT_RULES); main sets it
var errors = []
var art_files = {}   # card id -> image file of a pack card (art.image resolved against its pack folder)
var music_files = {} # music id -> .ogg file of a pack track (file resolved against its pack folder)

# Each kind loads from <kind>.json, then from every <kind>/*.json fragment in name order
# (same file format). Fragments let parallel branches add content without editing the same file.
static func content_files(dir_path, kind) -> Array:
	var out = []
	var main_file = "%s/%s.json" % [dir_path, kind]
	if FileAccess.file_exists(main_file):
		out.append(main_file)
	var sub = "%s/%s" % [dir_path, kind]
	if DirAccess.dir_exists_absolute(sub):
		var names = Array(DirAccess.get_files_at(sub))
		names.sort()
		for n in names:
			if n.ends_with(".json"):
				out.append("%s/%s" % [sub, n])
	return out

func load_pack(dir_path):
	for kind in ["cards", "decks", "powers", "encounters", "keywords", "adventures", "relics", "champions", "progression", "constellations", "economy", "items", "quests", "legend", "modes", "music", "power_levels", "stops", "journeys", "marks", "relic_sets", "curses", "duos"]:
		for path in content_files(dir_path, kind):
			_load_file(path, kind)
	return errors.is_empty()

func _load_file(path, kind):
	var data = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(data) != TYPE_DICTIONARY or not data.has(kind):
		errors.append("Invalid content file: " + path)
		return
	var table = get(kind)
	for entry in data[kind]:
		var e = _ints(entry)
		if table.has(e["id"]):
			errors.append("Duplicate id: " + e["id"])
			continue
		table[e["id"]] = e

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
	# Upgraded relics ("<relic id>+<rank>", src/progression/relic_ranks.gd) are built on first use.
	if str(id).contains(RelicRanks.SEP) and RelicRanks.materialize(self, id):
		return relics[id]
	return null

# Loads a player-made or imported pack. Its content is untrusted: each entry is validated against
# the already-loaded content plus the pack itself, and only valid entries are added. Returns errors.
# Order matters: an entry is checked only after the kinds it can refer to.
const USER_KINDS = ["music", "keywords", "cards", "items", "powers", "relics", "decks", "encounters", "champions", "constellations", "adventures", "economy", "quests", "stops", "relic_sets", "journeys", "curses", "duos", "marks"]

# `prefix`: when set, every id in the pack must start with it (a pack only adds content in its own namespace).
func load_user_pack(dir_path, prefix = "") -> Array:
	var problems = []
	var incoming = {}
	for kind in USER_KINDS:
		incoming[kind] = {}
		# <kind>.json, then fragment files <kind>/*.json in name order (as for the base game)
		for path in content_files(dir_path, kind):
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
				if get(kind).has(e["id"]) or incoming[kind].has(e["id"]):
					problems.append("%s: id already used by loaded content" % e["id"])
					continue
				incoming[kind][e["id"]] = _ints(e)
	var checker = load("res://src/content/validator.gd").new(self)
	for kind in USER_KINDS:
		for id in incoming[kind].keys():
			var errs = checker.validate(kind, incoming[kind][id], incoming)
			if errs.is_empty() and kind == "music" and not FileAccess.file_exists("%s/%s" % [dir_path, incoming[kind][id]["file"]]):
				errs = ["music %s: file %s not found in the pack" % [id, incoming[kind][id]["file"]]]
			if errs.is_empty():
				get(kind)[id] = incoming[kind][id]
				var look = incoming[kind][id].get("art", {})
				if kind == "cards" and typeof(look) == TYPE_DICTIONARY and look.has("image"):
					art_files[id] = "%s/%s" % [dir_path, look["image"]]
				if kind in ArtFolder.PACK_PICTURE_KINDS and typeof(incoming[kind][id].get("image")) == TYPE_STRING:
					ArtFolder.add_pack_picture(kind, id, "%s/%s" % [dir_path, incoming[kind][id]["image"]])
				elif kind in ArtFolder.PACK_PICTURE_KINDS:
					ArtFolder.remove_pack_picture(kind, id)
				if kind == "music":
					music_files[id] = "%s/%s" % [dir_path, incoming[kind][id]["file"]]
			else:
				problems.append_array(errs)
				incoming[kind].erase(id)
	return problems

# ---------- card items ----------
# A card with items is a derived card whose id is the base id plus each item id, joined by "@"
# ("base:recruit@base:item_whetstone"). Content ids cannot contain "@", so derived ids never clash.
# Derived cards are built on demand (materialize) and never saved as content; a run's deck stores the ids.
const ITEM_SEP = "@"
const MAX_ITEMS = 3

# Content card ids only (no derived cards with items), for pickers and lists.
func content_card_ids():
	return cards.keys().filter(func(id): return not str(id).contains(ITEM_SEP) and not str(id).contains(MOD_SEP) and not str(id).begins_with(KNOT_PREFIX))

# Champions that can take an adventure: its list, or every loaded champion when "any_champion" is true
# (so champions from packs can play the base adventures).
func adventure_champions(adv):
	if adv.get("any_champion", false):
		var all = champions.keys()
		all.sort()
		return all
	return adv.get("champions", [])

# The image file for a card's art ("" when it has none), for derived cards too.
# A picture in the drop-in art folder (src/content/art_folder.gd) wins over a pack image.
func art_file(id):
	var base = base_of(id)
	if str(id).begins_with(KNOT_PREFIX):
		base = knot_parts(id)[0]
	var own = ArtFolder.find("cards", base)
	if own != "":
		return own
	return art_files.get(base, "")

static func base_of(id):
	return strip_mods(id).get_slice(ITEM_SEP, 0)

static func items_on(id):
	var parts = strip_mods(id).split(ITEM_SEP)
	parts.remove_at(0)
	return Array(parts)

# ---------- Knots (Tessaly) ----------
# A Knot is a derived spell made from 2-3 plain hand cards: "knot:<id>+<id>". It costs their total minus 2, plays its
# parts in order (units are summoned, spells' effects run; a part's "knotted" effects replace its own inside a Knot)
# and takes the slowest speed. At most one part may need a target; the Knot uses that part's target.
const KNOT_PREFIX = "knot:"
const KNOT_SEP = "+"
const SPEED_ORDER = ["burst", "focus", "fast", "slow"]
const KNOT_DISCOUNT = 2

static func knot_parts(id):
	var s = str(id)
	if not s.begins_with(KNOT_PREFIX):
		return []
	return Array(s.substr(KNOT_PREFIX.length()).split(KNOT_SEP))

# Can this hand card go into a Knot? Plain unit or spell content cards only (no items, hand changes, Knots, champions).
func knot_part_ok(id):
	var s = str(id)
	if s.contains(ITEM_SEP) or s.contains(MOD_SEP) or s.begins_with(KNOT_PREFIX) or not cards.has(s):
		return false
	var c = cards[s]
	return c["type"] in ["unit", "spell"] and not c.get("champion", false) and not c.get("talisman", false)

func with_knot(parts):
	if parts.size() < 2 or parts.size() > 3 or not parts.all(func(x): return knot_part_ok(x)):
		return ""
	var id = KNOT_PREFIX + KNOT_SEP.join(PackedStringArray(parts))
	return id if materialize(id) else ""

func _build_knot(id):
	var parts = knot_parts(id)
	if parts.size() < 2 or parts.size() > 3 or not parts.all(func(x): return knot_part_ok(x)):
		return false
	var cost = -KNOT_DISCOUNT
	var speed = 0
	var effects = []
	var names = []
	var texts = []
	var target = null
	var hushed = true
	for part in parts:
		var c = cards[part]
		cost += int(c["cost"])
		names.append(c["name"])
		hushed = hushed and c.get("keywords", []).has("hushed")
		if c["type"] == "unit":
			speed = max(speed, SPEED_ORDER.find("slow"))
			effects.append({"op": "summon", "card": part})
			texts.append("Summon " + c["name"])
			for e in c.get("knotted", []):
				effects.append(e)
		else:
			speed = max(speed, max(0, SPEED_ORDER.find(c.get("speed", "slow"))))
			effects.append_array(c.get("knotted", c["effects"]))
			texts.append(c["name"])
			if c.has("target") and target == null:
				target = c["target"]
			elif c.has("target"):
				return false
	var k = {"id": id, "name": "Knot: " + " + ".join(PackedStringArray(names)), "type": "spell", "cost": max(0, cost),
		"speed": SPEED_ORDER[speed], "effects": effects, "token": true, "knot_parts": parts,
		"text": "A Knot. Plays in order: " + ", then ".join(PackedStringArray(texts)) + ".",
		"art": cards[parts[0]].get("art", {}), "keywords": ["hushed"] if hushed else []}
	if target != null:
		k["target"] = target
	cards[id] = k
	return true

# ---------- hand changes ----------
# A card in hand whose cost or stats were changed during a battle is a derived card too:
# "<card id>~c-2,p1,h0" (cost, power, health changes). It exists only in hand; playing it
# turns the changes into the unit's stats and the card id goes back to plain (see Combat.summon).
const MOD_SEP = "~"

static func strip_mods(id):
	return str(id).get_slice(MOD_SEP, 0)

static func mods_of(id):
	var out = {"c": 0, "p": 0, "h": 0}
	var s = str(id)
	if not s.contains(MOD_SEP):
		return out
	for part in s.get_slice(MOD_SEP, 1).split(","):
		if part.length() >= 2 and out.has(part[0]) and part.substr(1).is_valid_int():
			out[part[0]] = int(part.substr(1))
	return out

# The id of `id` with extra hand changes added to the ones it already has ("" if it cannot be built).
func with_mods(id, cost = 0, power = 0, health = 0):
	var m = mods_of(id)
	m["c"] += cost
	m["p"] += power
	m["h"] += health
	var clean = strip_mods(id)
	var out = clean if m["c"] == 0 and m["p"] == 0 and m["h"] == 0 else "%s%sc%d,p%d,h%d" % [clean, MOD_SEP, m["c"], m["p"], m["h"]]
	return out if materialize(out) else ""

# What an item can go on: "unit" (followers), "champion", "spell", "equipment", "landmark".
func item_slot(card_id):
	var c = cards.get(base_of(card_id), {})
	if c.get("type", "") == "unit" and c.get("champion", false):
		return "champion"
	return c.get("type", "")

# Why `item_id` cannot be added to `card_id`, or "" if it can.
func why_no_item(card_id, item_id):
	if not items.has(item_id):
		return "unknown item"
	if not cards.has(base_of(card_id)):
		return "unknown card"
	var item = items[item_id]
	if not item.get("applies_to", []).has(item_slot(card_id)):
		return "%s cannot go on a %s" % [item["name"], item_slot(card_id)]
	var only = item.get("champion", "")
	if only != "" and champions.get(only, {}).get("card", "") != base_of(card_id):
		return "%s only goes on %s" % [item["name"], champions.get(only, {}).get("name", only)]
	var have = items_on(card_id)
	if have.has(item_id):
		return "already has " + item["name"]
	if have.size() >= MAX_ITEMS:
		return "a card holds at most %d items" % MAX_ITEMS
	return ""

# The derived card id for card_id with one more item ("" if not allowed). Builds the card.
func with_item(card_id, item_id):
	if why_no_item(card_id, item_id) != "":
		return ""
	var id = strip_mods(card_id) + ITEM_SEP + item_id
	if not materialize(id):
		return ""
	# Hand changes (cost, stats) stay on the card when it gets an item.
	var m = mods_of(card_id)
	return with_mods(id, m["c"], m["p"], m["h"]) if str(card_id).contains(MOD_SEP) else id

# Makes sure a (possibly derived) card id exists in `cards`. Returns false if it cannot be built.
func materialize(id):
	if cards.has(id):
		return true
	if str(id).begins_with(KNOT_PREFIX):
		return _build_knot(id)
	if str(id).contains(MOD_SEP):
		var clean = strip_mods(id)
		if not materialize(clean):
			return false
		var m = mods_of(id)
		var mc = cards[clean].duplicate(true)
		mc["id"] = id
		mc["cost"] = max(0, int(mc["cost"]) + m["c"])
		if mc["type"] == "unit":
			mc["power"] = max(0, int(mc.get("power", 0)) + m["p"])
			mc["health"] = max(1, int(mc.get("health", 1)) + m["h"])
		mc["hand_mods"] = m
		mc["base_cost"] = int(cards[clean]["cost"])
		cards[id] = mc
		return true
	var base_id = base_of(id)
	if not cards.has(base_id):
		return false
	var list = items_on(id)
	if list.is_empty() or list.size() > MAX_ITEMS:
		return false
	var c = cards[base_id].duplicate(true)
	var slot = item_slot(base_id)
	for item_id in list:
		var item = items.get(item_id)
		if item == null or not item.get("applies_to", []).has(slot):
			return false
		_apply_item(c, item)
	c["id"] = id
	c["items"] = list.duplicate()
	c.erase("token")
	# Items stay on a champion when it levels up: the levelled form gets the same items.
	if c.has("level_paths"):
		var suffix = ITEM_SEP + ITEM_SEP.join(PackedStringArray(list))
		var paths = c["level_paths"].duplicate(true)
		c["level_paths"] = paths
		cards[id] = c   # registered first, so a chain that loops back cannot recurse forever
		for i in range(paths.size()):
			var into = str(paths[i]["into"]) + suffix
			paths[i]["into"] = into if materialize(into) else cards[base_id]["level_paths"][i]["into"]
		return true
	if c.has("level_up"):
		var into = str(c["level_up"]["into"]) + ITEM_SEP + ITEM_SEP.join(PackedStringArray(list))
		var rule = c["level_up"].duplicate()
		rule["into"] = into
		c["level_up"] = rule
		cards[id] = c   # registered first, so a chain that loops back cannot recurse forever
		if not materialize(into):
			c["level_up"]["into"] = cards[base_id]["level_up"]["into"]
		return true
	cards[id] = c
	return true

# Every card a card can level up into (its level_up form and each level path's form).
static func level_forms(c) -> Array:
	var out = []
	if c.has("level_up"):
		out.append(str(c["level_up"].get("into", "")))
	for path in c.get("level_paths", []):
		out.append(str(path.get("into", "")))
	return out

func _apply_item(c, item):
	if c.has("power"):
		c["power"] = max(0, int(c["power"]) + int(item.get("power", 0)))
	if c.has("health"):
		var lo = 1 if c["type"] == "unit" else 0
		c["health"] = max(lo, int(c["health"]) + int(item.get("health", 0)))
	c["cost"] = max(0, int(c["cost"]) + int(item.get("cost", 0)))
	if c.has("countdown"):
		var before = int(c["countdown"])
		c["countdown"] = max(1, before + int(item.get("countdown", 0)))
		if c.has("text") and before != c["countdown"]:
			c["text"] = str(c["text"]).replace("Countdown %d" % before, "Countdown %d" % c["countdown"])
	if c["type"] in ["unit", "equipment"]:
		var kws = c.get("keywords", []).duplicate()
		for kw in item.get("keywords", []):
			if not kws.has(kw):
				kws.append(kw)
		c["keywords"] = kws
	if c["type"] == "spell":
		var extra = []
		if item.get("cast_again", false):
			extra.append_array(c["effects"].duplicate(true))
		extra.append_array(item.get("effects", []).duplicate(true))
		c["effects"] = c["effects"] + extra
	else:
		c["abilities"] = c.get("abilities", []) + item.get("abilities", []).duplicate(true)

# Builds every derived id in a list (used when a saved run or battle loads). Unknown ids are dropped.
func materialize_all(ids):
	var out = []
	for id in ids:
		if materialize(id):
			out.append(id)
	return out
