extends RefCounted
# Legend levels, quests (daily, weekly, monthly) and achievements. Works on the profile Dictionary
# ("goals"); every number comes from content (quests.json, legend.json), never from code.
# Progress comes from finished adventures (record_run). Rotating quests are picked from their pool with a
# seed made from the period (the same day gives the same daily quests), so no server or clock sync is needed.
const Rng = preload("res://src/engine/rng.gd")
const PERIODS = ["daily", "weekly", "monthly"]

var db
var profile
var prog   # Progression, for currencies and relics

func _init(card_db, profile_data, progression):
	db = card_db
	profile = profile_data
	prog = progression
	if typeof(profile.get("goals")) != TYPE_DICTIONARY:
		profile["goals"] = {}
	var g = profile["goals"]
	for key in ["lifetime", "periods"]:
		if typeof(g.get(key)) != TYPE_DICTIONARY:
			g[key] = {}
	if typeof(g.get("achievements")) != TYPE_ARRAY:
		g["achievements"] = []
	g["legend_xp"] = int(g.get("legend_xp", 0))

func goals():
	return profile["goals"]

func legend():
	return db.legend.get("base:legend", {}) if not db.legend.is_empty() else {}

# ---------- legend level ----------
func legend_max():
	return int(legend().get("max_level", 50))

func legend_level_for(xp):
	var steps = legend().get("xp_to_next", [])
	var level = 1
	var need = 0
	while level < legend_max() and level - 1 < steps.size():
		need += int(steps[level - 1])
		if xp < need:
			break
		level += 1
	return level

func legend_level():
	return legend_level_for(goals()["legend_xp"])

# [xp into this level, xp for the next level]; [0, 0] at the top.
func legend_progress():
	var lvl = legend_level()
	if lvl >= legend_max():
		return [0, 0]
	var steps = legend().get("xp_to_next", [])
	var start = 0
	for i in range(lvl - 1):
		start += int(steps[i])
	return [goals()["legend_xp"] - start, int(steps[lvl - 1])]

func legend_rewards_at(lvl):
	return legend().get("rewards", []).filter(func(e): return int(e["level"]) == lvl)

# Adds legend XP, pays the rewards of every level reached and returns those levels.
func add_legend_xp(amount):
	var before = legend_level()
	goals()["legend_xp"] += max(0, int(amount))
	var reached = []
	for lvl in range(before + 1, legend_level() + 1):
		reached.append(lvl)
		for e in legend_rewards_at(lvl):
			_pay(e.get("reward", {}), "")
	return reached

# ---------- rotation ----------
# Period keys: the day, the week (weeks start on Monday) and the month of `now` (Unix seconds, local clock).
static func period_key(period, now):
	var d = Time.get_date_dict_from_unix_time(int(now))
	match period:
		"daily":
			return "%04d-%02d-%02d" % [d["year"], d["month"], d["day"]]
		"weekly":
			var days = int(now) / 86400
			# 1970-01-01 was a Thursday; +3 makes weeks start on Monday.
			return "w%d" % ((days + 3) / 7)
		_:
			return "%04d-%02d" % [d["year"], d["month"]]

# Seconds until the period after `now` begins.
static func seconds_left(period, now):
	var t = int(now)
	match period:
		"daily":
			return 86400 - t % 86400
		"weekly":
			var days = t / 86400
			return (7 - (days + 3) % 7) * 86400 - t % 86400
		_:
			var d = Time.get_date_dict_from_unix_time(t)
			var y = d["year"] + (1 if d["month"] == 12 else 0)
			var m = 1 if d["month"] == 12 else d["month"] + 1
			return Time.get_unix_time_from_datetime_dict({"year": y, "month": m, "day": 1, "hour": 0, "minute": 0, "second": 0}) - t

func pool(period):
	var out = []
	for id in db.quests:
		var q = db.quests[id]
		if q.get("period", "") == period and _quest_usable(q):
			out.append(id)
	out.sort()
	return out

# A champion quest needs that champion unlocked; an adventure quest needs that adventure open.
func _quest_usable(q):
	var champ = q.get("champion", "")
	if champ != "" and (not db.champions.has(champ) or not prog.is_unlocked(champ)):
		return false
	var adv = q.get("adventure", "")
	if adv != "" and (not db.adventures.has(adv) or prog.why_adventure_locked(adv) != ""):
		return false
	return true

# Makes sure each period holds the quests of the current day, week and month. Returns true if any changed.
func refresh(now):
	var changed = false
	for period in PERIODS:
		var key = period_key(period, now)
		var slot = goals()["periods"].get(period, {})
		if slot.get("key", "") == key:
			continue
		var ids = pool(period)
		var rng = Rng.new(abs(hash(period + ":" + key)) % 0x7fffffff + 1)
		rng.shuffle(ids)
		var count = int(legend().get("rotation", {}).get(period, 3))
		goals()["periods"][period] = {"key": key, "quests": ids.slice(0, count), "progress": {}, "claimed": []}
		changed = true
	return changed

func active(period):
	return goals()["periods"].get(period, {}).get("quests", [])

# ---------- progress ----------
func progress(quest_id):
	var q = db.quests.get(quest_id, {})
	var period = q.get("period", "")
	var target = int(q.get("target", 1))
	var n = 0
	if period == "achievement":
		n = int(goals()["lifetime"].get(_counter_key(q), 0))
	else:
		n = int(goals()["periods"].get(period, {}).get("progress", {}).get(quest_id, 0))
	return min(n, target)

func is_done(quest_id):
	return progress(quest_id) >= int(db.quests[quest_id].get("target", 1))

func is_claimed(quest_id):
	var q = db.quests.get(quest_id, {})
	if q.get("period", "") == "achievement":
		return goals()["achievements"].has(quest_id)
	return goals()["periods"].get(q.get("period", ""), {}).get("claimed", []).has(quest_id)

func can_claim(quest_id):
	if not db.quests.has(quest_id) or is_claimed(quest_id) or not is_done(quest_id):
		return false
	var q = db.quests[quest_id]
	return q["period"] == "achievement" or active(q["period"]).has(quest_id)

func claimable_count():
	var n = 0
	for period in PERIODS:
		for id in active(period):
			if can_claim(id):
				n += 1
	for id in achievements():
		if can_claim(id):
			n += 1
	return n

func achievements():
	var out = []
	for id in db.quests:
		if db.quests[id].get("period", "") == "achievement":
			out.append(id)
	out.sort_custom(func(a, b): return [db.quests[a].get("order", 0), a] < [db.quests[b].get("order", 0), b])
	return out

# Pays a quest's reward. Returns the legend levels it reached (empty when nothing was claimed).
func claim(quest_id):
	if not can_claim(quest_id):
		return []
	var q = db.quests[quest_id]
	if q["period"] == "achievement":
		goals()["achievements"].append(quest_id)
	else:
		goals()["periods"][q["period"]]["claimed"].append(quest_id)
	var r = q.get("reward", {})
	_pay(r, q.get("champion", ""))
	return add_legend_xp(int(r.get("legend_xp", 0)))

func _pay(r, champ):
	for name in r:
		if name in ["legend_xp", "relics"]:
			continue
		var key = prog.currency_key(champ, name) if champ != "" else ("wild_fragments" if name == "fragments" else name)
		prog.add_currency(key, int(r[name]))
	for rid in r.get("relics", []):
		if db.relics.has(rid):
			prog.grant_relic(rid)

# ---------- recording ----------
static func _counter_key(q):
	var key = q.get("stat", "")
	if q.get("champion", "") != "":
		key += "@" + q["champion"]
	if q.get("adventure", "") != "":
		key += "@" + q["adventure"]
	return key

# What one finished run adds to each stat.
func run_stats(run_state, levels_gained):
	var won = run_state.get("status", "") == "won"
	var st = run_state.get("stats", {})
	var adv = run_state.get("generated", db.adventures.get(run_state.get("adventure", ""), {}))
	var kinds = {}
	for n in adv.get("nodes", []):
		kinds[n["id"]] = n["type"]
	var elites = 0
	var bosses = 0
	for id in run_state.get("completed", []):
		if kinds.get(id, "") == "elite":
			elites += 1
		elif kinds.get(id, "") == "boss":
			bosses += 1
	# The boss that ends a won run finishes the run in finish_combat, so it is in `completed` too.
	return {"adventures_played": 1, "adventures_won": 1 if won else 0, "nightmares_won": 1 if won and adv.get("nightmare", false) else 0,
		"battles_won": int(st.get("wins", 0)), "elites_won": elites, "bosses_won": bosses, "gold_earned": int(st.get("gold_earned", 0)),
		"cards_added": int(st.get("cards_added", 0)), "items_added": int(st.get("items_added", 0)), "powers_gained": int(st.get("powers_gained", 0)),
		"supports_recruited": run_state.get("supports", []).size(), "relics_found": run_state.get("relics_found", []).size(),
		"champion_levels": levels_gained}

# Counts a finished run towards lifetime totals (achievements) and the active quests. Also pays legend XP.
# Returns {"quests_done": [ids just completed], "legend_levels": [levels reached]}.
func record_run(run_state, levels_gained, now):
	refresh(now)
	var stats = run_stats(run_state, levels_gained)
	var champ = run_state.get("champion_id", "")
	var adv_id = run_state.get("adventure", "")
	var before = {}
	for period in PERIODS:
		for id in active(period):
			before[id] = is_done(id)
	for id in achievements():
		before[id] = is_done(id)
	var life = goals()["lifetime"]
	for stat in stats:
		var n = int(stats[stat])
		if n <= 0:
			continue
		for key in [stat, stat + "@" + champ, stat + "@" + adv_id, stat + "@" + champ + "@" + adv_id]:
			life[key] = int(life.get(key, 0)) + n
		for period in PERIODS:
			var slot = goals()["periods"][period]
			for id in slot["quests"]:
				var q = db.quests.get(id, {})
				if q.get("stat", "") != stat:
					continue
				if q.get("champion", "") != "" and q["champion"] != champ:
					continue
				if q.get("adventure", "") != "" and q["adventure"] != adv_id:
					continue
				slot["progress"][id] = int(slot["progress"].get(id, 0)) + n
	var done = []
	for id in before:
		if not before[id] and is_done(id):
			done.append(id)
	var xp_table = legend().get("xp", {})
	var xp = int(xp_table.get("adventure_won" if run_state.get("status", "") == "won" else "adventure_lost", 0))
	xp += int(xp_table.get("per_battle_win", 0)) * int(stats["battles_won"])
	return {"quests_done": done, "legend_levels": add_legend_xp(xp), "legend_xp": xp}
