extends RefCounted
# Search and filters for the champion roster (Champions screen, adventure champion choice): free-text search,
# region, playstyle (a category or one of its themes) and skill level.
# No UI here (tested in tests/suites/champion_search.gd); menu_screens draws the controls.
#
# Champion data fields (CONTENT_SCHEMA.md; set for bundled champions by tools/champion_profiles.py, editable in
# the studio's champion editor):
#   "playstyle":  one CATEGORIES id - how the deck wins
#   "themes":     THEMES ids - what the deck does along the way
#   "difficulty": one DIFFICULTIES id - how much there is to learn
# A champion without them (an older custom one) gets a guess from its champion card, so filters never hide it.

const CATEGORIES = [
	["aggro", "Aggro", "Attacks early and often to race the enemy Nexus"],
	["midrange", "Midrange", "Strong units and steady trades that win the long fight"],
	["control", "Control", "Stops the enemy with removal, freezes and defence, then wins late"],
	["combo", "Combo", "Builds up a counter, an engine or a combination that pays off big"],
	["tempo", "Tempo", "Cheap, efficient plays that keep one step ahead every round"],
	["ramp", "Ramp", "Gains mana fast and plays the biggest cards"],
]

const THEMES = [
	["swarm", "Swarm", "Fills the board with many allies"],
	["growth", "Growth", "One champion or unit grows huge"],
	["spells", "Spells", "Casts and copies spells"],
	["equipment", "Equipment", "Forges and equips gear"],
	["defence", "Defence", "Blocks, protects and heals"],
	["removal", "Removal", "Freezes, stuns and kills enemies"],
	["death", "Death and revival", "Gains from allies dying and brings them back"],
	["sacrifice", "Sacrifice", "Pays with your own allies or Nexus for power"],
	["evasion", "Evasion", "Slips past blockers"],
	["engine", "Card engine", "Draws, creates, discards and builds landmarks"],
	["alt_win", "Other ways to win", "Can win without bringing the Nexus to 0"],
]

const DIFFICULTIES = [
	["beginner", "Beginner", "A simple plan: easy to pick up"],
	["intermediate", "Intermediate", "A few moving parts to learn"],
	["expert", "Expert", "Rewards careful planning and knowing the deck"],
]

# Words in a champion card's keywords or text that suggest a theme (champions without "themes").
const GUESS_WORDS = {
	"removal": ["frostbite", "stun", "freeze", "vulnerable", "silence", "kill"],
	"spells": ["spell"],
	"swarm": ["summon a", "allies", "rally"],
	"growth": ["grant me", "grows"],
	"defence": ["heal", "tough", "barrier", "block"],
	"equipment": ["forge", "equip"],
	"death": ["dies", "revive", "last breath"],
	"evasion": ["elusive", "fearsome"],
	"engine": ["draw", "create", "discard", "landmark"],
}

static func ids_of(table) -> Array:
	return table.map(func(p): return p[0])

static func _label(table, id) -> String:
	for p in table:
		if p[0] == id:
			return p[1]
	return str(id)

static func _hint(table, id) -> String:
	for p in table:
		if p[0] == id:
			return p[2]
	return ""

# Label of a category, theme or skill level id.
static func label_of(id) -> String:
	for table in [CATEGORIES, THEMES, DIFFICULTIES]:
		if ids_of(table).has(id):
			return _label(table, id)
	return str(id)

static func hint_of(id) -> String:
	for table in [CATEGORIES, THEMES, DIFFICULTIES]:
		if ids_of(table).has(id):
			return _hint(table, id)
	return ""

static func is_category(id) -> bool:
	return ids_of(CATEGORIES).has(id)

# The champion's playstyle category.
static func playstyle(db, id) -> String:
	var own = str(db.champions.get(id, {}).get("playstyle", ""))
	if is_category(own):
		return own
	var t = themes(db, id)
	if t.has("removal") or t.has("defence"):
		return "control"
	if t.has("engine") or t.has("spells") or t.has("alt_win"):
		return "combo"
	if t.has("evasion"):
		return "aggro"
	return "midrange"

# The champion's themes (ids from THEMES).
static func themes(db, id) -> Array:
	var own = db.champions.get(id, {}).get("themes", null)
	if typeof(own) == TYPE_ARRAY:
		var known = ids_of(THEMES)
		var out = own.filter(func(x): return known.has(x))
		if not out.is_empty():
			return out
	return guess(db, id)

static func difficulty(db, id) -> String:
	var own = str(db.champions.get(id, {}).get("difficulty", ""))
	return own if ids_of(DIFFICULTIES).has(own) else "intermediate"

# Category and themes together (what the playstyle filter matches).
static func playstyles(db, id) -> Array:
	return [playstyle(db, id)] + themes(db, id)

static func guess(db, id) -> Array:
	var c = db.champions.get(id, {})
	var card = db.cards.get(c.get("card", ""), {})
	var text = (" ".join(PackedStringArray(card.get("keywords", []).map(func(k): return str(k).replace("_", " ")))) + " " +
		str(card.get("text", "")) + " " + str(c.get("description", ""))).to_lower()
	var out = []
	for theme in GUESS_WORDS:
		for w in GUESS_WORDS[theme]:
			if text.contains(w):
				out.append(theme)
				break
	return out.slice(0, 2) if not out.is_empty() else ["growth"]

# Regions that champions in `ids` come from, sorted, each once.
static func regions(db, ids) -> Array:
	var out = []
	for id in ids:
		var r = str(db.champions.get(id, {}).get("region", ""))
		if r != "" and not out.has(r):
			out.append(r)
	out.sort()
	return out

# The playstyle filter's choices for champions in `ids`: each used category followed by the themes its
# champions use, [[id, label, indent]] (indent 0 = category, 1 = theme under it).
static func style_choices(db, ids) -> Array:
	var out = []
	for cat in CATEGORIES:
		var members = ids.filter(func(i): return playstyle(db, i) == cat[0])
		if members.is_empty():
			continue
		out.append([cat[0], cat[1], 0])
		var used = {}
		for i in members:
			for t in themes(db, i):
				used[t] = true
		for t in THEMES:
			if used.has(t[0]):
				out.append([cat[0] + "/" + t[0], t[1], 1])
	return out

# Playstyle categories used by champions in `ids`, in CATEGORIES order.
static func styles_in(db, ids) -> Array:
	var used = {}
	for id in ids:
		used[playstyle(db, id)] = true
	return ids_of(CATEGORIES).filter(func(c): return used.has(c))

# Does a champion fit a playstyle filter value? "aggro" = the category, "aggro/swarm" = that category with
# that theme, "swarm" = the theme in any category.
static func fits_style(db, id, style) -> bool:
	if style == "":
		return true
	var parts = str(style).split("/")
	if parts.size() == 2:
		return playstyle(db, id) == parts[0] and themes(db, id).has(parts[1])
	if is_category(style):
		return playstyle(db, id) == style
	return themes(db, id).has(style)

# Does a champion match a search? Matches its name, region, homeland, description, playstyle, themes, skill
# level and its champion card's name and text, case-insensitively; every word of the search must match.
static func matches_search(db, id, query) -> bool:
	var q = str(query).strip_edges().to_lower()
	if q == "":
		return true
	var c = db.champions.get(id, {})
	var card = db.cards.get(c.get("card", ""), {})
	var hay = [c.get("name", ""), c.get("region", ""), c.get("homeland", ""), c.get("description", ""),
		card.get("name", ""), card.get("text", ""), label_of(difficulty(db, id))]
	for s in playstyles(db, id):
		hay.append(label_of(s))
	var text = " ".join(PackedStringArray(hay.map(func(x): return str(x)))).to_lower()
	for word in q.split(" ", false):
		if not text.contains(word):
			return false
	return true

# The champions in `ids` (order kept) that match the search text, the region, the playstyle filter value and
# the skill level ("" = any for each).
static func filter(db, ids, query = "", region = "", style = "", level = "") -> Array:
	var out = []
	for id in ids:
		if not db.champions.has(id):
			continue
		if region != "" and str(db.champions[id].get("region", "")) != region:
			continue
		if not fits_style(db, id, style):
			continue
		if level != "" and difficulty(db, id) != level:
			continue
		if not matches_search(db, id, query):
			continue
		out.append(id)
	return out
