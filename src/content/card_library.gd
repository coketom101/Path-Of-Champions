extends RefCounted
# The card library's rules (no UI): what region, rarity, set and kind each card shows as, filtering and grouping.
# Used by the Cards screen (src/ui/cards_screen.gd) and tested on its own.

const CardDB = preload("res://src/engine/card_db.gd")
const KINDS = ["champion", "unit", "spell", "landmark", "equipment"]
const KIND_NAMES = {"champion": "Champions", "unit": "Units", "spell": "Spells", "landmark": "Landmarks", "equipment": "Equipment"}
const RARITY_ORDER = ["common", "rare", "epic", "legendary", "champion"]
const NEUTRAL = "Neutral"

var db
var _regions = {}    # card id -> region name, built once per database
var _sorted = []     # all_ids(), made once (a library is made for one database)

func _init(card_db):
	db = card_db
	_build_regions()

# A champion's region is given as "Placeholder: Crimson Reach" in the base game; the library shows "Crimson Reach".
static func clean_region(r):
	var s = str(r).strip_edges()
	if s.begins_with("Placeholder:"):
		s = s.substr(12).strip_edges()
	return s

# Cards take the region of the champion that owns them: its champion card, every form it levels into,
# its starter deck and its level reward cards. A card that several regions share is Neutral.
func _build_regions():
	var seen = {}
	var ids = db.champions.keys()
	ids.sort()
	for cid in ids:
		var ch = db.champions[cid]
		var region = clean_region(ch.get("region", ""))
		if region == "":
			continue
		var owned = []
		var todo = [str(ch.get("card", ""))]
		for form in ch.get("forms", []):
			todo.append(str(form))
		var guard = 0
		# Every form, including each branch of a level_paths champion.
		while not todo.is_empty() and guard < 20:
			var card = str(todo.pop_front())
			guard += 1
			if card == "" or not db.cards.has(card) or owned.has(card):
				continue
			owned.append(card)
			todo.append_array(CardDB.level_forms(db.cards[card]))
		if str(ch.get("champion_spell", "")) != "":
			owned.append(str(ch["champion_spell"]))
		var deck = db.decks.get(ch.get("starter_deck", ""), {})
		for entry in deck.get("cards", {}):
			owned.append(str(entry))
		for r in ch.get("level_rewards", []):
			for c in r.get("reward", {}).get("cards", []):
				owned.append(str(c))
		for id in owned:
			if not seen.has(id):
				seen[id] = {}
			seen[id][region] = true
	for id in seen:
		_regions[id] = seen[id].keys()[0] if seen[id].size() == 1 else NEUTRAL

func region_of(id):
	var c = db.cards.get(id, {})
	if str(c.get("region", "")).strip_edges() != "":
		return str(c["region"]).strip_edges()
	return _regions.get(id, NEUTRAL)

func kind_of(id):
	var c = db.cards.get(id, {})
	return "champion" if c.get("champion", false) else str(c.get("type", "unit"))

func rarity_of(id):
	var c = db.cards.get(id, {})
	if c.get("champion", false):
		return "champion"
	return str(c.get("rarity", "common"))

# The set is the pack a card comes from: the part of its id before ":".
func set_of(id):
	return str(id).get_slice(":", 0)

func cost_bucket(id):
	return min(int(db.cards.get(id, {}).get("cost", 0)), 7)

func all_ids():
	if _sorted.is_empty():
		# each card's sort key made once (building it inside the comparison made opening the library slow)
		var keys = {}
		for id in db.content_card_ids():
			keys[id] = _sort_key(id)
		_sorted = keys.keys()
		_sorted.sort_custom(func(a, b): return keys[a] < keys[b])
	return _sorted.duplicate()

func _sort_key(id):
	var c = db.cards[id]
	return "%03d %s" % [int(c.get("cost", 0)), str(c.get("name", "")).to_lower()]

# filters: {text, costs: [0..7], regions: [], kinds: [], rarities: [], sets: [], keyword, collectible: "all"|"collectible"|"other"}
# Within one filter any picked value matches; different filters must all match. Empty means "any".
func matches(id, f):
	var c = db.cards.get(id, {})
	var text = str(f.get("text", "")).strip_edges().to_lower()
	if text != "":
		var hay = (str(c.get("name", "")) + " " + str(c.get("text", "")) + " " + " ".join(PackedStringArray(c.get("subtypes", [])))).to_lower()
		for kw in c.get("keywords", []):
			hay += " " + str(db.keywords.get(kw, {}).get("name", kw)).to_lower()
		if not hay.contains(text):
			return false
	if not f.get("costs", []).is_empty() and not f["costs"].has(cost_bucket(id)):
		return false
	if not f.get("regions", []).is_empty() and not f["regions"].has(region_of(id)):
		return false
	if not f.get("kinds", []).is_empty() and not f["kinds"].has(kind_of(id)):
		return false
	if not f.get("rarities", []).is_empty() and not f["rarities"].has(rarity_of(id)):
		return false
	if not f.get("sets", []).is_empty() and not f["sets"].has(set_of(id)):
		return false
	var kw_pick = str(f.get("keyword", ""))
	if kw_pick != "" and not c.get("keywords", []).has(kw_pick):
		return false
	match str(f.get("collectible", "all")):
		"collectible":
			if c.get("token", false):
				return false
		"other":
			if not c.get("token", false):
				return false
	return true

func filtered(f):
	return all_ids().filter(func(id): return matches(id, f))

# Groups a list into [[heading, [ids]], ...] by "kind", "region", "cost" or "none".
func grouped(ids, by):
	if by == "none":
		return [["All cards", ids]]
	var groups = {}
	for id in ids:
		var key = ""
		match by:
			"kind":
				key = kind_of(id)
			"region":
				key = region_of(id)
			"cost":
				key = cost_bucket(id)
		if not groups.has(key):
			groups[key] = []
		groups[key].append(id)
	var keys = groups.keys()
	if by == "kind":
		keys.sort_custom(func(a, b): return KINDS.find(a) < KINDS.find(b))
	else:
		keys.sort()
		if by == "region" and keys.has(NEUTRAL):
			keys.erase(NEUTRAL)
			keys.append(NEUTRAL)
	var out = []
	for k in keys:
		var heading = str(k)
		if by == "kind":
			heading = KIND_NAMES.get(k, str(k).capitalize())
		elif by == "cost":
			heading = "%s mana" % ("7+" if int(k) >= 7 else str(k))
		out.append([heading, groups[k]])
	return out

# The choices each filter offers, from the loaded content.
func region_names():
	var out = {}
	for id in db.content_card_ids():
		out[region_of(id)] = true
	var list = out.keys()
	list.sort()
	if list.has(NEUTRAL):
		list.erase(NEUTRAL)
		list.append(NEUTRAL)
	return list

func set_ids():
	var out = {}
	for id in db.content_card_ids():
		out[set_of(id)] = true
	var list = out.keys()
	list.sort()
	if list.has("base"):
		list.erase("base")
		list.insert(0, "base")
	return list

func keyword_ids():
	var out = {}
	for id in db.content_card_ids():
		for kw in db.cards[id].get("keywords", []):
			out[kw] = true
	var list = out.keys()
	list.sort_custom(func(a, b): return str(db.keywords.get(a, {}).get("name", a)) < str(db.keywords.get(b, {}).get("name", b)))
	return list
