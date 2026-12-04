extends RefCounted
# Relic ranks (relic upgrades). A relic you own can be raised from rank 1 to the economy's "max_rank" by spending
# currencies (economy.json "relic_upgrades"). An upgraded relic is a derived relic whose id is the relic id plus
# "+<rank>" ("base:relic_whetstone+2"). Content ids cannot contain "+", so derived ids never clash. Derived relics are
# built on demand (CardDB.ability_source -> materialize) from the base relic and the rank rules; they are never saved
# as content. A run stores the ranked ids it started with, so a run keeps its numbers even if the rules change.
#
# What a rank does (rules "scale", one multiplier per rank, rank 1 = 1.0): the numbers of the relic's effects that
# SCALED_FIELDS lists grow by the rank's multiplier (rounded, and always by at least 1). A relic with no such numbers
# gets the rank's "fallback" start bonus instead ({"max_nexus", "gold"}, added when the run starts).
const SEP = "+"

const DEFAULT_RULES = {
	"max_rank": 3,
	"scale": [1.0, 1.5, 2.0],
	"fallback": [{}, {"max_nexus": 3}, {"max_nexus": 5, "gold": 15}],
	"costs": {
		"common": [{"gemstones": 40, "stardust": 60}, {"gemstones": 80, "stardust": 120}],
		"rare": [{"gemstones": 60, "stardust": 90}, {"gemstones": 120, "stardust": 180}],
		"epic": [{"gemstones": 90, "stardust": 130, "star_crystals": 1}, {"gemstones": 180, "stardust": 260, "star_crystals": 2}],
		"legendary": [{"gemstones": 120, "stardust": 180, "star_crystals": 2}, {"gemstones": 240, "stardust": 360, "nova_crystals": 1}],
	},
}

# Effect fields a rank scales, by op. Card draw, mana gems, summon counts and cost changes stay as they are:
# they change the shape of a game more than its size.
const SCALED_FIELDS = {
	"buff": ["power", "health"],
	"damage": ["amount"],
	"heal": ["amount"],
	"drain": ["amount"],
	"add_stacks": ["amount"],
	"forge": ["amount"],
	"advance_countdown": ["amount"],
	"foresee": ["amount"],
	"gain_spell_mana": ["amount"],
}

const NUMERALS = ["", "I", "II", "III", "IV", "V"]

static func base_of(id) -> String:
	return str(id).get_slice(SEP, 0)

static func rank_of(id) -> int:
	var s = str(id)
	if not s.contains(SEP):
		return 1
	return max(1, int(s.get_slice(SEP, 1)))

static func ranked_id(id, rank) -> String:
	var base = base_of(id)
	return base if int(rank) <= 1 else "%s%s%d" % [base, SEP, int(rank)]

static func numeral(rank) -> String:
	return NUMERALS[int(rank)] if int(rank) >= 0 and int(rank) < NUMERALS.size() else str(rank)

# The rules with any of the economy's "relic_upgrades" fields on top of the defaults.
static func rules_from(economy) -> Dictionary:
	var out = DEFAULT_RULES.duplicate(true)
	var own = economy.get("relic_upgrades", {}) if typeof(economy) == TYPE_DICTIONARY else {}
	if typeof(own) == TYPE_DICTIONARY:
		for k in own:
			if k == "costs" and typeof(own[k]) == TYPE_DICTIONARY:
				for r in own[k]:
					out["costs"][r] = own[k][r]
			else:
				out[k] = own[k]
	return out

static func scale_for(rules, rank) -> float:
	var list = rules.get("scale", [1.0])
	if list.is_empty():
		return 1.0
	return float(list[clamp(int(rank) - 1, 0, list.size() - 1)])

# Builds the derived relic for a ranked id into db.relics. Returns false when the base relic is missing or the
# rank is out of range.
static func materialize(db, id) -> bool:
	if db.relics.has(id):
		return true
	var base = base_of(id)
	var rank = rank_of(id)
	if not db.relics.has(base) or rank < 2:
		return false
	var rules = db.relic_rank_rules if not db.relic_rank_rules.is_empty() else DEFAULT_RULES
	if rank > int(rules.get("max_rank", 3)):
		return false
	db.relics[id] = build(db.relics[base], rank, rules)
	db.relics[id]["id"] = id
	return true

# The relic at `rank` (pure data; `relic` is the rank 1 relic).
static func build(relic, rank, rules) -> Dictionary:
	var r = relic.duplicate(true)
	r["rank"] = int(rank)
	r["base_relic"] = relic["id"]
	r["name"] = "%s %s" % [relic["name"], numeral(rank)]
	var mult = scale_for(rules, rank)
	var changes = []
	r["abilities"] = _scale(r.get("abilities", []), mult, changes)
	if changes.is_empty():
		var fb = rules.get("fallback", [])
		var bonus = fb[clamp(int(rank) - 1, 0, fb.size() - 1)] if not fb.is_empty() else {}
		r["start_bonus"] = bonus.duplicate(true)
		r["text"] = relic.get("text", "") + _bonus_text(bonus)
	else:
		r["text"] = _rewrite_text(relic.get("text", ""), changes)
	return r

static func _bonus_text(bonus) -> String:
	var parts = []
	if int(bonus.get("max_nexus", 0)) > 0:
		parts.append("+%d max Nexus health" % int(bonus["max_nexus"]))
	if int(bonus.get("gold", 0)) > 0:
		parts.append("+%d gold" % int(bonus["gold"]))
	return "" if parts.is_empty() else "\nAdventure start: " + ", ".join(PackedStringArray(parts)) + "."

static func scaled_number(v, mult) -> int:
	var n = int(v)
	if n <= 0 or mult <= 1.0:
		return n
	return max(n + 1, int(round(n * mult)))

# Walks abilities/effects and scales the listed fields; records [old, new] pairs in `changes`.
static func _scale(x, mult, changes):
	if typeof(x) == TYPE_ARRAY:
		var out = []
		for v in x:
			out.append(_scale(v, mult, changes))
		return out
	if typeof(x) != TYPE_DICTIONARY:
		return x
	var d = {}
	var fields = SCALED_FIELDS.get(x.get("op", ""), []) if x.has("op") else []
	for k in x:
		if fields.has(k) and typeof(x[k]) in [TYPE_INT, TYPE_FLOAT]:
			var n = scaled_number(x[k], mult)
			if n != int(x[k]):
				changes.append([int(x[k]), n])
			d[k] = n
		else:
			d[k] = _scale(x[k], mult, changes)
	return d

# Puts the new numbers into the rules text where each old number maps to one new number; otherwise lists them.
static func _rewrite_text(text, changes) -> String:
	var map = {}
	var clash = false
	for pair in changes:
		if map.has(pair[0]) and map[pair[0]] != pair[1]:
			clash = true
		map[pair[0]] = pair[1]
	var re = RegEx.new()
	re.compile("(?<![\\d])(\\d+)(?![\\d])")
	var found = {}
	for m in re.search_all(text):
		found[int(m.get_string(1))] = true
	var all_found = true
	for old in map:
		if not found.has(old):
			all_found = false
	if clash or not all_found:
		var bits = []
		for old in map:
			bits.append("%d -> %d" % [old, map[old]])
		return text + "\nUpgraded: " + ", ".join(PackedStringArray(bits)) + "."
	var out = ""
	var last = 0
	for m in re.search_all(text):
		var n = int(m.get_string(1))
		out += text.substr(last, m.get_start(1) - last)
		out += str(map.get(n, n))
		last = m.get_end(1)
	return out + text.substr(last)
