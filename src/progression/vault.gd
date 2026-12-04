extends RefCounted
# The Weekly Cache: a chest that fills with embers as you play during the week. Each finished adventure or mode run
# adds embers for what it did (battles, elites, bosses, wins). The tiers reached set what the cache holds. When the
# week turns over (the quest schedule's weekly reset), the filled cache is sealed and waits on the Cache screen
# until you open it; a new, empty cache starts filling. Opening pays the tier's currencies, and tiers with a
# "relic_choice" let you pick one of a few relics. All numbers come from the economy profile ("vault"); the
# defaults below apply where it says nothing. Works on the profile Dictionary only (no UI), like Progression.
const Goals = preload("res://src/progression/goals.gd")
const Rng = preload("res://src/engine/rng.gd")

const RARITY_RANK = {"common": 0, "rare": 1, "epic": 2, "legendary": 3}
const KEEP_SEALED = 4   # sealed caches kept waiting at most (older ones are opened for you)

const DEFAULTS = {
	"name": "Weekly Cache",
	# embers per run stat (Goals.run_stats names)
	"points": {"battles_won": 3, "elites_won": 5, "bosses_won": 8, "adventures_won": 15, "nightmares_won": 25, "modes_won": 10},
	"tiers": [
		{"points": 20, "rewards": {"gemstones": 40, "stardust": 40}},
		{"points": 60, "rewards": {"gemstones": 60, "wild_fragments": 8, "stardust": 60}},
		{"points": 120, "rewards": {"gemstones": 90, "wild_fragments": 12, "star_crystals": 1}, "relic_choice": {"count": 3, "min_rarity": "rare"}},
		{"points": 200, "rewards": {"gemstones": 120, "wild_fragments": 20, "stardust": 120, "star_crystals": 1}},
		{"points": 320, "rewards": {"gemstones": 160, "wild_fragments": 30, "nova_crystals": 1}, "relic_choice": {"count": 3, "min_rarity": "epic"}},
	],
}

var db
var profile
var prog   # Progression (pays currencies and relics)
var goals  # Goals (the weekly schedule); may be null in tests

func _init(card_db, profile_data, progression, goal_book = null):
	db = card_db
	profile = profile_data
	prog = progression
	goals = goal_book
	if typeof(profile.get("vault")) != TYPE_DICTIONARY:
		profile["vault"] = {"week": "", "points": 0, "sealed": []}
	var v = profile["vault"]
	v["points"] = int(v.get("points", 0))
	if typeof(v.get("sealed")) != TYPE_ARRAY:
		v["sealed"] = []

func rules():
	var out = DEFAULTS.duplicate(true)
	var own = prog.economy().get("vault", {}) if prog != null else {}
	if typeof(own) == TYPE_DICTIONARY:
		for k in own:
			out[k] = own[k]
	return out

func state():
	return profile["vault"]

func week_key(now):
	return goals.key_for("weekly", now) if goals != null else Goals.period_key("weekly", now)

# "week of 2026-11-30" for a weekly key ("w2969"): the first day of that week.
func week_label(key):
	var n = int(str(key).trim_prefix("w"))
	var ws = Goals._week_start(goals.schedule()) if goals != null else 0
	return "week of " + Time.get_date_string_from_unix_time((n * 7 - 3 + ws) * 86400)

func seconds_left(now):
	return goals.time_left("weekly", now) if goals != null else Goals.seconds_left("weekly", now)

# Seals last week's cache when the week has turned over. Call before reading or adding.
func refresh(now):
	var v = state()
	var key = week_key(now)
	if v.get("week", "") == key:
		return
	if v.get("week", "") != "" and tier_for(int(v["points"])) > 0:
		v["sealed"].append({"week": v["week"], "points": int(v["points"]), "tier": tier_for(int(v["points"]))})
		while v["sealed"].size() > KEEP_SEALED:
			open_sealed(0, true)
	v["week"] = key
	v["points"] = 0

# Tiers reached with `points` (0 = none).
func tier_for(points):
	var n = 0
	for t in rules()["tiers"]:
		if points >= int(t.get("points", 0)):
			n += 1
	return n

func points():
	return int(state()["points"])

func tier():
	return tier_for(points())

# Embers to the next tier (0 when the last tier is reached).
func to_next():
	var tiers = rules()["tiers"]
	var t = tier()
	return 0 if t >= tiers.size() else int(tiers[t]["points"]) - points()

# Embers a finished run earns, from Goals.run_stats.
func points_for(stats):
	var total = 0
	var table = rules()["points"]
	for k in table:
		total += int(stats.get(k, 0)) * int(table[k])
	return total

# Adds a finished run (its Goals.run_stats). Returns {"points": gained, "tiers": [tiers newly reached]}.
func record(stats, now):
	refresh(now)
	return add_points(points_for(stats))

func add_points(n):
	var before = tier()
	state()["points"] = points() + max(0, int(n))
	var reached = []
	for t in range(before + 1, tier() + 1):
		reached.append(t)
	return {"points": max(0, int(n)), "tiers": reached}

# Everything the tiers up to `t` hold: summed currencies and the relic choices.
func contents(t):
	var total = {}
	var choices = []
	var tiers = rules()["tiers"]
	for i in range(min(t, tiers.size())):
		var r = tiers[i].get("rewards", {})
		for k in r:
			total[k] = int(total.get(k, 0)) + int(r[k])
		if typeof(tiers[i].get("relic_choice")) == TYPE_DICTIONARY:
			choices.append(tiers[i]["relic_choice"])
	return {"currencies": total, "relic_choices": choices}

func sealed():
	return state()["sealed"]

# Opens a sealed cache: pays its currencies and rolls its relic choices (one pending pick per relic_choice).
# `auto` picks the first offered relic for each choice (used when too many caches pile up).
func open_sealed(index, auto = false):
	var list = sealed()
	if index < 0 or index >= list.size():
		return {}
	var entry = list[index]
	list.remove_at(index)
	var c = contents(int(entry["tier"]))
	for k in c["currencies"]:
		prog.add_currency(k, int(c["currencies"][k]))
	var rng = Rng.new(abs(hash("vault:" + str(entry["week"]))) % 0x7fffffff + 1)
	var picks = []
	for ch in c["relic_choices"]:
		var opts = relic_options(rng, int(ch.get("count", 3)), str(ch.get("min_rarity", "common")))
		if opts.is_empty():
			continue
		if auto:
			prog.grant_relic(opts[0])
		else:
			picks.append(opts)
	var v = state()
	var pending = v.get("pending", [])
	pending.append_array(picks)
	v["pending"] = pending
	v["opened"] = int(v.get("opened", 0)) + 1
	return {"week": entry["week"], "tier": int(entry["tier"]), "currencies": c["currencies"], "relic_choices": picks}

# Relics for a choice: universal relics of at least `min_rarity`, ones you don't own first.
func relic_options(rng, count, min_rarity):
	var fresh = []
	var owned = []
	var ids = db.relics.keys().filter(func(id): return not str(id).contains("+"))
	ids.sort()
	for id in ids:
		var r = db.relics[id]
		if r.get("champion", "") != "" or RARITY_RANK.get(r.get("rarity", "common"), 0) < RARITY_RANK.get(min_rarity, 0):
			continue
		if prog.owned(id) > 0:
			owned.append(id)
		else:
			fresh.append(id)
	rng.shuffle(fresh)
	rng.shuffle(owned)
	return (fresh + owned).slice(0, count)

# Relic picks waiting from opened caches: [[relic ids], ...].
func pending():
	return state().get("pending", [])

# Takes relic `pick` of the first waiting choice. Returns what a duplicate turned into ({} for a new relic).
func choose_relic(pick) -> Variant:
	var list = pending()
	if list.is_empty() or pick < 0 or pick >= list[0].size():
		return null
	var id = list[0][pick]
	list.remove_at(0)
	return prog.grant_relic(id)
