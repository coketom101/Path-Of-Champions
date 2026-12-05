extends RefCounted
# Game modes (modes.json): random maps, the daily, weekly and monthly seeded maps, boss rush, endless, draft,
# double champion, the Nightmare of the week and constellation trials.
# A mode builds an adventure (a generated map, or a copy of a Nightmare adventure) and keeps its records on the
# profile ("modes"). Seeded modes take their seed from the date, so the same day gives the same map, battles and twists.
# Twists (modes.json "twists", "twist_count") are rule changes picked by the seed: adventure mutators and start bonuses.
const MapGenerator = preload("res://src/adventure/map_generator.gd")
const Goals = preload("res://src/progression/goals.gd")
const Rng = preload("res://src/engine/rng.gd")
const World = preload("res://src/adventure/world.gd")
const RunExtras = preload("res://src/adventure/run_extras.gd")
const KINDS = ["random", "daily", "weekly", "monthly", "boss_rush", "endless", "draft", "double", "nightmare_week", "trial", "world"]

var db
var profile

func _init(card_db, profile_data):
	db = card_db
	profile = profile_data
	if typeof(profile.get("modes")) != TYPE_DICTIONARY:
		profile["modes"] = {}

func order():
	var ids = db.modes.keys()
	ids.sort_custom(func(a, b): return [int(db.modes[a].get("order", 99)), a] < [int(db.modes[b].get("order", 99)), b])
	return ids

func record(mode_id):
	if not profile["modes"].has(mode_id):
		profile["modes"][mode_id] = {}
	return profile["modes"][mode_id]

# The date key that seeds a mode ("" for modes with a fresh seed every run).
func period_key(mode_id, now):
	match db.modes[mode_id].get("seed", ""):
		"day":
			return Goals.period_key("daily", now)
		"week":
			return Goals.period_key("weekly", now)
		"month":
			return Goals.period_key("monthly", now)
	return ""

# Seconds until a seeded mode changes (0 for modes with a fresh seed every run).
func seconds_left(mode_id, now):
	match db.modes[mode_id].get("seed", ""):
		"day":
			return Goals.seconds_left("daily", now)
		"week":
			return Goals.seconds_left("weekly", now)
		"month":
			return Goals.seconds_left("monthly", now)
	return 0

func why_locked(mode_id, now):
	var m = db.modes.get(mode_id)
	if m == null:
		return "Unknown mode."
	if profile.get("sandbox", false):
		return ""
	var need = int(m.get("unlock", {}).get("adventures_won", 0))
	var won = int(profile.get("adventures", {}).get("won", 0))
	if won < need:
		return "Win %d adventure%s to unlock (%d so far)." % [need, "" if need == 1 else "s", won]
	if m.get("kind", "") == "world" and World.chapter_adventure(db, World.make(mode_id, m), 0) == null:
		return "Its chapters are not loaded."
	var limit = int(m.get("attempts", 0))
	if limit > 0:
		var r = record(mode_id)
		if r.get("key", "") == period_key(mode_id, now) and int(r.get("attempts", 0)) >= limit:
			match m.get("seed", ""):
				"day":
					return "No attempts left today. A new map comes at midnight."
				"month":
					return "No attempts left this month."
			return "No attempts left this week."
	return ""

# Returns {"adventure": the adventure to play, "seed": run seed, "opts": generator options, "twists": twists picked}.
func build(mode_id, now, random_seed):
	var m = db.modes[mode_id]
	var kind = m.get("kind", "")
	var key = period_key(mode_id, now)
	var seed_value = (abs(hash(mode_id + ":" + key)) % 0x7fffffff + 1) if key != "" else max(1, int(random_seed))
	var rng = Rng.new(seed_value)
	var opts = {"id": "mode:" + mode_id.get_slice(":", 1), "name": m["name"] + ("  " + key if m.get("seed", "") == "day" else ""),
		"description": m.get("description", ""), "difficulty": int(m.get("difficulty", 2)), "columns": int(m.get("columns", 7)),
		"boss_rush": kind == "boss_rush", "region": "Uncharted", "enemy_nexus": int(m.get("enemy_nexus", 0))}
	if kind == "endless":
		opts["name"] = m["name"]
	if kind == "draft":
		opts["picks"] = int(m.get("picks", 20))
		opts["champion_copies"] = int(m.get("champion_copies", 3))
	var enemy = _pick(rng, m.get("enemy_power_pool", []), int(m.get("enemy_powers", 0)))
	if not enemy.is_empty():
		opts["enemy_powers"] = enemy
	var adv = null
	if kind == "nightmare_week":
		adv = _nightmare_copy(rng, opts)
	# World adventures: the first chapter's adventure; the run carries the world block (src/adventure/world.gd).
	if kind == "world":
		opts["world"] = World.make(mode_id, m)
		adv = World.chapter_adventure(db, opts["world"], 0)
	if adv == null:
		adv = MapGenerator.new(db).generate(seed_value, opts)
	var player = _pick(rng, m.get("player_power_pool", []), int(m.get("player_powers", 0)))
	if not player.is_empty():
		adv["start"]["powers"] = adv["start"].get("powers", []) + player
	# Rules that every run of this mode has, then the twists the seed picked.
	_apply_rules(adv, m)
	var twists = []
	var pool = range(m.get("twists", []).size())
	rng.shuffle(pool)
	for i in pool.slice(0, int(m.get("twist_count", 0))):
		var t = m["twists"][i]
		if _twist_ok(t):
			twists.append(t)
			_apply_rules(adv, t)
	if not twists.is_empty():
		adv["twists"] = twists.map(func(t): return t["name"])
	return {"adventure": adv, "seed": seed_value, "opts": opts, "twists": twists}

# Merges a rule set ({"mutators": {...}, "start": {...}}) into an adventure: powers are added, numbers add up,
# an AI level replaces the one before.
static func _apply_rules(adv, rules):
	var mut = rules.get("mutators", {})
	if not mut.is_empty():
		var have = adv.get("mutators", {}).duplicate(true)
		for k in mut:
			match k:
				"enemy_powers", "player_powers", "enemy_items":
					var list = have.get(k, []).duplicate()
					for x in mut[k]:
						if k == "enemy_items" or not list.has(x):
							list.append(x)
					have[k] = list
				"enemy_nexus":
					have[k] = int(have.get(k, 0)) + int(mut[k])
				_:
					have[k] = mut[k]
		adv["mutators"] = have
	var start = rules.get("start", {})
	for k in start:
		if k == "powers":
			var list = adv["start"].get("powers", []).duplicate()
			for x in start[k]:
				if not list.has(x):
					list.append(x)
			adv["start"]["powers"] = list
		else:
			adv["start"][k] = int(adv["start"].get(k, 0)) + int(start[k])
	if adv["start"].has("nexus"):
		adv["start"]["nexus"] = max(1, int(adv["start"]["nexus"]))

# A twist whose powers are all loaded (a pack that is turned off can take a power away).
func _twist_ok(t):
	var mut = t.get("mutators", {})
	for k in ["enemy_powers", "player_powers"]:
		for id in mut.get(k, []):
			if db.ability_source(id) == null:
				return false
	for id in t.get("start", {}).get("powers", []):
		if db.ability_source(id) == null:
			return false
	return true

# The words a twist shows: its own text, else the text of its powers.
func twist_text(t):
	if t.get("text", "") != "":
		return t["text"]
	var parts = []
	for id in t.get("mutators", {}).get("enemy_powers", []):
		parts.append("Enemies: " + str(db.ability_source(id).get("text", "")))
	for id in t.get("mutators", {}).get("player_powers", []) + t.get("start", {}).get("powers", []):
		parts.append("You: " + str(db.ability_source(id).get("text", "")))
	return " ".join(PackedStringArray(parts))

# Nightmare of the week: a copy of one of the loaded Nightmare adventures, picked by the week's seed. Its map,
# enemies and mutators stay as they are; it is saved inside the run like a generated map. null when there is none.
func _nightmare_copy(rng, opts) -> Variant:
	var ids = []
	for id in db.adventures:
		if db.adventures[id].get("nightmare", false) and not db.adventures[id].get("generated", false):
			ids.append(id)
	if ids.is_empty():
		return null
	ids.sort()
	var src = ids[rng.next_int(ids.size())]
	var adv = db.adventures[src].duplicate(true)
	adv["id"] = opts["id"]
	adv["source"] = src
	adv["champions"] = db.champions.keys()
	adv.erase("unlock")
	if opts.has("enemy_powers"):
		_apply_rules(adv, {"mutators": {"enemy_powers": opts["enemy_powers"]}})
	return adv

# Champion draft: modes with "champion_offers" let the player choose from a few champions picked at random
# from `candidates` (the unlocked ones). The offer stays the same until a run of this mode starts.
func champion_offers(mode_id, now, candidates):
	var count = int(db.modes[mode_id].get("champion_offers", 0))
	var list = candidates.duplicate()
	list.sort()
	if count <= 0 or list.size() <= count:
		return list
	var r = record(mode_id)
	var rng = Rng.new(abs(hash("%s:%s:%d" % [mode_id, period_key(mode_id, now), int(r.get("played", 0))])) % 0x7fffffff + 1)
	rng.shuffle(list)
	return list.slice(0, count)

# Fixed level and stars for constellation trials ({} for modes that use the champion's own progress).
func fixed_progress(mode_id):
	var m = db.modes[mode_id]
	var out = {}
	for k in ["level", "stars"]:
		if m.has(k):
			out[k] = int(m[k])
	if not out.is_empty():
		out["bonus_nodes"] = m.get("bonus_nodes", false)
	return out

func _pick(rng, pool, count):
	var list = pool.filter(func(id): return db.ability_source(id) != null)
	rng.shuffle(list)
	return list.slice(0, count)

# Counts an attempt when a mode run starts (daily limits).
func start_attempt(mode_id, now):
	var r = record(mode_id)
	var key = period_key(mode_id, now)
	if r.get("key", "") != key:
		r["key"] = key
		r["attempts"] = 0
		r["period_best"] = {}
	r["attempts"] = int(r.get("attempts", 0)) + 1
	r["played"] = int(r.get("played", 0)) + 1

# Keeps the best result of a finished mode run: floors for endless, battles and wins for the rest.
func finish(run_state):
	var mode_id = run_state.get("mode_id", "")
	if mode_id == "" or not db.modes.has(mode_id):
		return {}
	var r = record(mode_id)
	var won = run_state.get("status", "") == "won"
	# World runs count chapters reached as floors.
	var result = {"won": won, "battles": int(run_state.get("stats", {}).get("wins", 0)), "floor": int(run_state.get("floor", 1)),
		"champion": run_state.get("champion_id", ""), "second": run_state.get("second_champion", "")}
	if won:
		r["wins"] = int(r.get("wins", 0)) + 1
	var best = r.get("best", {})
	if best.is_empty() or _score(result) > _score(best):
		r["best"] = result
		result["new_best"] = true
	var pbest = r.get("period_best", {})
	if pbest.is_empty() or _score(result) > _score(pbest):
		r["period_best"] = result
	_add_score(mode_id, run_state, result)
	return result

# ---------- high scores ----------
# Every finished mode run scores points (RunExtras.score); each mode keeps its best TABLE_SIZE on the profile
# ("scores": newest first among equals), with the date key of seeded modes so the table can show today's runs.
const TABLE_SIZE = 10

func _add_score(mode_id, run_state, result):
	var r = record(mode_id)
	var entry = {"score": RunExtras.score(db, run_state), "key": str(r.get("key", "")), "won": result["won"],
		"battles": result["battles"], "floor": result["floor"], "champion": result["champion"], "second": result["second"],
		"heat": int(run_state.get("heat", 0)), "curses": run_state.get("curses", []).duplicate(),
		"secrets": run_state.get("secret_bosses", []).size(), "played": int(r.get("played", 0))}
	var table = r.get("scores", []).duplicate()
	var at = table.size()
	for i in range(table.size()):
		if entry["score"] > int(table[i].get("score", 0)):
			at = i
			break
	table.insert(at, entry)
	r["scores"] = table.slice(0, TABLE_SIZE)
	result["score"] = entry["score"]
	result["rank"] = at + 1 if at < TABLE_SIZE else 0

# The table, best first: all of it, or only the runs of one period (a date key) when `key` is set.
func high_scores(mode_id, key = ""):
	var table = record(mode_id).get("scores", [])
	if key == "":
		return table
	return table.filter(func(e): return str(e.get("key", "")) == key)

static func _score(r):
	return int(r.get("floor", 1)) * 1000 + (500 if r.get("won", false) else 0) + int(r.get("battles", 0))
