extends RefCounted
# Game modes (modes.json): random maps, the daily and weekly seeded maps, boss rush and endless.
# A mode builds a generated adventure (MapGenerator) and keeps its records on the profile ("modes").
# Daily and weekly maps take their seed from the date, so the same day gives the same map and battles.
const MapGenerator = preload("res://src/adventure/map_generator.gd")
const Goals = preload("res://src/progression/goals.gd")
const Rng = preload("res://src/engine/rng.gd")
const KINDS = ["random", "daily", "weekly", "boss_rush", "endless", "draft", "double"]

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
	return ""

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
	var limit = int(m.get("attempts", 0))
	if limit > 0:
		var r = record(mode_id)
		if r.get("key", "") == period_key(mode_id, now) and int(r.get("attempts", 0)) >= limit:
			return "No attempts left today. A new map comes at midnight." if m.get("seed", "") == "day" else "No attempts left this week."
	return ""

# Returns {"adventure": generated adventure, "seed": run seed, "opts": generator options}.
func build(mode_id, now, random_seed):
	var m = db.modes[mode_id]
	var key = period_key(mode_id, now)
	var seed_value = (abs(hash(mode_id + ":" + key)) % 0x7fffffff + 1) if key != "" else max(1, int(random_seed))
	var rng = Rng.new(seed_value)
	var opts = {"id": "mode:" + mode_id.get_slice(":", 1), "name": m["name"] + ("  " + key if m.get("seed", "") == "day" else ""),
		"description": m.get("description", ""), "difficulty": int(m.get("difficulty", 2)), "columns": int(m.get("columns", 7)),
		"boss_rush": m.get("kind", "") == "boss_rush", "region": "Uncharted", "enemy_nexus": int(m.get("enemy_nexus", 0))}
	if m.get("kind", "") == "endless":
		opts["name"] = m["name"]
	if m.get("kind", "") == "draft":
		opts["picks"] = int(m.get("picks", 20))
		opts["champion_copies"] = int(m.get("champion_copies", 3))
	var enemy = _pick(rng, m.get("enemy_power_pool", []), int(m.get("enemy_powers", 0)))
	if not enemy.is_empty():
		opts["enemy_powers"] = enemy
	var adv = MapGenerator.new(db).generate(seed_value, opts)
	var player = _pick(rng, m.get("player_power_pool", []), int(m.get("player_powers", 0)))
	if not player.is_empty():
		adv["start"]["powers"] = player
	return {"adventure": adv, "seed": seed_value, "opts": opts}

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
	return result

static func _score(r):
	return int(r.get("floor", 1)) * 1000 + (500 if r.get("won", false) else 0) + int(r.get("battles", 0))
