extends RefCounted
# Legend levels, quests (daily, weekly, monthly) and achievements. Works on the profile Dictionary
# ("goals"); every number comes from content (quests.json, legend.json), never from code.
# Progress comes from finished adventures (record_run), from every battle against the AI (record_battle) and from
# other events (record_event, such as a tournament win). Rotating quests are picked from their pool with a seed made
# from the period (the same day gives the same daily quests), so no server or clock sync is needed.
# The schedule (reset hour, first day of the week, quests per period, rerolls) is legend.json "schedule".
# Achievements with "each_champion" are templates: one achievement per champion ("<template id>@<champion id>"),
# so new and pack champions get them too. Rotating quests with "pick" choose a champion, region or adventure
# from the seed when the period starts ("Featured champion: win 2 battles with Kaito").
const Rng = preload("res://src/engine/rng.gd")
const PERIODS = ["daily", "weekly", "monthly"]
const DAY_NAMES = ["mon", "tue", "wed", "thu", "fri", "sat", "sun"]
# Stats read from the profile whenever they are shown (levels, stars, unlocks), not counted from play.
const STATE_STATS = ["champion_level", "stars_unlocked", "champions_unlocked", "legend_level", "endless_floor", "regions_won"]
# Stats counted from each battle against the AI: quest stat -> Combat.players[p]["counters"] key.
const BATTLE_STATS = {"cards_played": "cards_played", "spells_cast": "spells_cast", "champion_levelups": "champion_levelups",
	"nexus_strikes": "nexus_strikes", "units_destroyed": "enemies_died", "blocks": "blocks"}

var db
var profile
var prog   # Progression, for currencies, levels, stars and relics
var _all = {}
var _built_for = null
var _ach_lists = {}       # achievements(group) results, kept until the quest list is rebuilt
var _state_cache = null   # state_value results during one claimable() pass (the profile does not change meanwhile)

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

# ---------- quest list (with generated champion achievements) ----------
# Call after the content changes (main.reload_content does it by setting db).
func invalidate():
	_built_for = null

# Every quest by id: the content entries plus one achievement per champion for each "each_champion" template.
# An explicit achievement with the same stat, target and champion takes the place of the generated one.
func all_quests():
	if _built_for == db:
		return _all
	_built_for = db
	_all = {}
	_ach_lists = {}
	var explicit = {}
	var templates = []
	for id in db.quests:
		var q = db.quests[id]
		if q.get("each_champion", false):
			templates.append(id)
			continue
		_all[id] = q
		if q.get("champion", "") != "":
			explicit["%s|%d|%s" % [q.get("stat", ""), int(q.get("target", 1)), q["champion"]]] = true
	templates.sort()
	var champs = db.champions.keys()
	champs.sort()
	for tid in templates:
		var t = db.quests[tid]
		for champ in champs:
			if explicit.has("%s|%d|%s" % [t.get("stat", ""), int(t.get("target", 1)), champ]):
				continue
			var e = t.duplicate(true)
			e.erase("each_champion")
			e["id"] = tid + "@" + champ
			e["template"] = tid
			e["champion"] = champ
			e["name"] = fill_text(str(e.get("name", "")), e)
			e["text"] = fill_text(str(e.get("text", "")), e)
			_all[e["id"]] = e
	return _all

# One quest by id, with this period's pick filled in (champion, region or adventure). Empty when unknown.
func quest(id):
	var q = all_quests().get(id, {})
	var period = q.get("period", "")
	if q.has("pick") and PERIODS.has(period):
		var v = goals()["periods"].get(period, {}).get("picks", {}).get(id, "")
		q = with_pick(q, v)
		q["name"] = fill_text(str(q.get("name", "")), q)
		q["text"] = fill_text(str(q.get("text", "")), q)
	return q

func has_quest(id):
	return all_quests().has(id)

static func with_pick(q, value):
	var e = q.duplicate(true)
	if value != "":
		e[q["pick"]] = value
	e.erase("pick")
	return e

# "Kaito" from "Kaito, Wandering Fist", "Mirela" from "Mirela of the Ninth Star", "Grask" from "Grask the Berserker".
static func short_name(full):
	var s = str(full).split(",")[0]
	for sep in [" of the ", " the "]:
		if s.find(sep) > 0:
			s = s.split(sep)[0]
	return s

func fill_text(s, q):
	var champ = q.get("champion", "")
	if champ != "":
		s = s.replace("{champion}", short_name(db.champions.get(champ, {}).get("name", champ)))
	if q.get("region", "") != "":
		s = s.replace("{region}", q["region"])
	var adv = q.get("adventure", "")
	if adv != "":
		s = s.replace("{adventure}", str(db.adventures.get(adv, {}).get("name", adv)))
	var mode = q.get("mode", "")
	if mode != "":
		s = s.replace("{mode}", str(db.modes.get(mode, {}).get("name", mode)))
	return s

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

# ---------- schedule ----------
# legend.json "schedule": {"reset_hour": 0-23, "week_start": "mon".."sun", "daily": 3, "weekly": 3, "monthly": 2,
# "rerolls": {"daily": 1}}. Missing values fall back to midnight, Monday, the older "rotation" counts and no rerolls.
func schedule():
	var s = legend().get("schedule", {}).duplicate(true)
	var rot = legend().get("rotation", {})
	for period in PERIODS:
		if not s.has(period):
			s[period] = int(rot.get(period, 3 if period != "monthly" else 2))
	return s

func count_for(period):
	return int(schedule().get(period, 3))

func rerolls_for(period):
	return int(schedule().get("rerolls", {}).get(period, 0))

static func _shift(now, sched):
	return int(now) - int(sched.get("reset_hour", 0)) * 3600

static func _week_start(sched):
	return max(0, DAY_NAMES.find(str(sched.get("week_start", "mon"))))

# Period keys: the day, the week and the month of `now` (Unix seconds, local clock), after the schedule's reset hour.
static func period_key(period, now, sched = {}):
	var t = _shift(now, sched)
	var d = Time.get_date_dict_from_unix_time(t)
	match period:
		"daily":
			return "%04d-%02d-%02d" % [d["year"], d["month"], d["day"]]
		"weekly":
			var days = t / 86400
			# 1970-01-01 was a Thursday (day 3 counting from Monday).
			return "w%d" % ((days + 3 - _week_start(sched)) / 7)
		_:
			return "%04d-%02d" % [d["year"], d["month"]]

# Seconds until the period after `now` begins.
static func seconds_left(period, now, sched = {}):
	var t = _shift(now, sched)
	match period:
		"daily":
			return 86400 - t % 86400
		"weekly":
			var days = t / 86400
			return (7 - (days + 3 - _week_start(sched)) % 7) * 86400 - t % 86400
		_:
			var d = Time.get_date_dict_from_unix_time(t)
			var y = d["year"] + (1 if d["month"] == 12 else 0)
			var m = 1 if d["month"] == 12 else d["month"] + 1
			return Time.get_unix_time_from_datetime_dict({"year": y, "month": m, "day": 1, "hour": 0, "minute": 0, "second": 0}) - t

# Day of the week of `now` after the reset hour: "mon" .. "sun".
static func weekday(now, sched = {}):
	return DAY_NAMES[(_shift(now, sched) / 86400 + 3) % 7]

func key_for(period, now):
	return period_key(period, now, schedule())

func time_left(period, now):
	return seconds_left(period, now, schedule())

# ---------- rotation ----------
func pool(period, now = -1):
	var out = []
	for id in all_quests():
		var q = _all[id]
		if q.get("period", "") == period and _quest_usable(q) and _on_day(q, now) and (not q.has("pick") or not pick_choices(q).is_empty()):
			out.append(id)
	out.sort()
	return out

# A quest with "weekdays" (daily quests only) is offered on those days only.
func _on_day(q, now):
	var days = q.get("weekdays", [])
	if days.is_empty() or now < 0:
		return true
	return days.has(weekday(now, schedule()))

# A champion quest needs that champion unlocked; an adventure quest needs that adventure open.
func _quest_usable(q):
	var champ = q.get("champion", "")
	if champ != "" and (not db.champions.has(champ) or not prog.is_unlocked(champ)):
		return false
	var adv = q.get("adventure", "")
	if adv != "" and (not db.adventures.has(adv) or prog.why_adventure_locked(adv) != ""):
		return false
	var mode = q.get("mode", "")
	if mode != "":
		if not db.modes.has(mode):
			return false
		# the same unlock rule as Modes.why_locked
		var need = int(db.modes[mode].get("unlock", {}).get("adventures_won", 0))
		if not profile.get("sandbox", false) and int(profile.get("adventures", {}).get("won", 0)) < need:
			return false
	return true

# What a "pick" quest can choose from: unlocked champions, their regions, or open adventures.
func pick_choices(q):
	var out = []
	match q.get("pick", ""):
		"champion":
			for c in db.champions:
				if prog.is_unlocked(c):
					out.append(c)
		"region":
			for c in db.champions:
				var r = str(db.champions[c].get("region", ""))
				if r != "" and prog.is_unlocked(c) and not out.has(r):
					out.append(r)
		"adventure":
			for a in db.adventures:
				if prog.why_adventure_locked(a) == "" and not db.adventures[a].get("nightmare", false):
					out.append(a)
	out.sort()
	return out

# Draws up to `count` ids without repeats; a quest's "weight" (default 1) makes it more or less likely.
static func weighted_draw(ids, count, rng, all):
	var left = ids.duplicate()
	var out = []
	while out.size() < count and not left.is_empty():
		var total = 0
		for id in left:
			total += max(1, int(all[id].get("weight", 1)))
		var r = rng.next_int(total)
		for id in left:
			r -= max(1, int(all[id].get("weight", 1)))
			if r < 0:
				out.append(id)
				left.erase(id)
				break
	return out

func _seed(text):
	return abs(hash(text)) % 0x7fffffff + 1

# Makes sure each period holds the quests of the current day, week and month. Returns true if any changed.
func refresh(now):
	var changed = false
	for period in PERIODS:
		var key = key_for(period, now)
		var slot = goals()["periods"].get(period, {})
		if slot.get("key", "") == key:
			continue
		var rng = Rng.new(_seed(period + ":" + key))
		var chosen = weighted_draw(pool(period, now), count_for(period), rng, all_quests())
		var picks = {}
		for id in chosen:
			_pick_for(id, picks, rng)
		goals()["periods"][period] = {"key": key, "quests": chosen, "progress": {}, "claimed": [], "picks": picks, "rerolls": 0}
		changed = true
	return changed

func _pick_for(id, picks, rng):
	var q = all_quests()[id]
	if q.has("pick"):
		var choices = pick_choices(q)
		if not choices.is_empty():
			picks[id] = choices[rng.next_int(choices.size())]

func active(period):
	return goals()["periods"].get(period, {}).get("quests", [])

func rerolls_left(period):
	return max(0, rerolls_for(period) - int(goals()["periods"].get(period, {}).get("rerolls", 0)))

# A rotating quest can be swapped while it is unclaimed, not finished, and the period has rerolls left.
func can_reroll(id, now):
	var q = all_quests().get(id, {})
	var period = q.get("period", "")
	if not PERIODS.has(period) or not active(period).has(id) or is_claimed(id) or is_done(id) or rerolls_left(period) <= 0:
		return false
	return not _reroll_options(period, now).is_empty()

func _reroll_options(period, now):
	return pool(period, now).filter(func(x): return not active(period).has(x))

# Swaps one rotating quest for another from its pool (seeded, so it is the same on every machine). Returns the new id.
func reroll(id, now):
	if not can_reroll(id, now):
		return ""
	var period = all_quests()[id]["period"]
	var slot = goals()["periods"][period]
	slot["rerolls"] = int(slot.get("rerolls", 0)) + 1
	var rng = Rng.new(_seed("%s:%s:reroll%d" % [period, slot["key"], slot["rerolls"]]))
	var new_id = weighted_draw(_reroll_options(period, now), 1, rng, all_quests())[0]
	var i = slot["quests"].find(id)
	slot["quests"][i] = new_id
	slot["progress"].erase(id)
	if typeof(slot.get("picks")) != TYPE_DICTIONARY:
		slot["picks"] = {}
	slot["picks"].erase(id)
	_pick_for(new_id, slot["picks"], rng)
	return new_id

# ---------- progress ----------
func progress(quest_id):
	var q = quest(quest_id)
	var period = q.get("period", "")
	var target = int(q.get("target", 1))
	var n = 0
	if STATE_STATS.has(q.get("stat", "")):
		n = state_value(q)
	elif period == "achievement":
		n = int(goals()["lifetime"].get(_counter_key(q), 0))
	else:
		n = int(goals()["periods"].get(period, {}).get("progress", {}).get(quest_id, 0))
	return min(n, target)

# The current value of a profile stat (STATE_STATS); "champion" narrows it to one champion.
func state_value(q):
	var champ = q.get("champion", "")
	match q.get("stat", ""):
		"champion_level":
			if champ != "":
				return prog.level(champ)
			if _state_cache != null and _state_cache.has("champion_level"):
				return _state_cache["champion_level"]
			var best = 0
			for c in db.champions:
				best = max(best, prog.level(c))
			if _state_cache != null:
				_state_cache["champion_level"] = best
			return best
		"stars_unlocked":
			if champ == "" and _state_cache != null:
				# every champion's stars, asked by many achievements in one pass: count once
				if not _state_cache.has("stars_unlocked"):
					var sum = 0
					for c in db.champions:
						sum += bought_stars(c)
					_state_cache["stars_unlocked"] = sum
				return _state_cache["stars_unlocked"]
			if champ != "":
				return bought_stars(champ)
			var total = 0
			for c in db.champions:
				total += bought_stars(c)
			return total
		"champions_unlocked":
			var n = 0
			for c in db.champions:
				if prog.is_unlocked(c):
					n += 1
			return n
		"legend_level":
			return legend_level()
		"endless_floor":
			var best = 0
			var recs = profile.get("modes", {})
			for m in recs:
				if db.modes.get(m, {}).get("kind", "") == "endless" and (q.get("mode", "") == "" or q["mode"] == m):
					best = max(best, int(recs[m].get("best", {}).get("floor", 0)))
			return best
		"regions_won":
			var n = 0
			var life = goals()["lifetime"]
			for key in life:
				if str(key).begins_with("adventures_won@region:") and int(life[key]) > 0:
					n += 1
			return n
	return 0

# The highest main star bought for a champion's active constellation. Unlike Progression.stars, the
# "all stars" test setting does not count, so star achievements can't be claimed for free.
func bought_stars(champ):
	var const_id = prog.active_constellation(champ)
	if const_id == "" or not db.constellations.has(const_id):
		return 0
	var owned = profile.get("constellations", {}).get(const_id, [])
	var best = 0
	for n in db.constellations[const_id].get("nodes", []):
		if n.get("kind", "") == "star" and owned.has(n["id"]):
			best = max(best, int(n.get("star", 0)))
	return best

func is_done(quest_id):
	return progress(quest_id) >= int(quest(quest_id).get("target", 1))

func is_claimed(quest_id):
	var q = all_quests().get(quest_id, {})
	if q.get("period", "") == "achievement":
		return goals()["achievements"].has(quest_id)
	return goals()["periods"].get(q.get("period", ""), {}).get("claimed", []).has(quest_id)

# A champion achievement is shown once that champion is unlocked.
func is_visible(quest_id):
	var q = all_quests().get(quest_id, {})
	var champ = q.get("champion", "")
	return champ == "" or (db.champions.has(champ) and prog.is_unlocked(champ))

func can_claim(quest_id):
	if not has_quest(quest_id) or is_claimed(quest_id):
		return false
	var q = all_quests()[quest_id]
	if q["period"] == "achievement":
		return is_visible(quest_id) and is_done(quest_id)
	return is_done(quest_id) and active(q["period"]).has(quest_id)

func claimable():
	return batch(func():
		var out = []
		for period in PERIODS:
			for id in active(period):
				if can_claim(id):
					out.append(id)
		for id in achievements():
			if can_claim(id):
				out.append(id)
		return out)

# Runs f while stats shared by many quests (every champion's stars, the best level) are counted once: for
# screens and checks that ask about hundreds of quests while the profile does not change.
func batch(f: Callable):
	var outer = _state_cache == null
	if outer:
		_state_cache = {}
	var result = f.call()
	if outer:
		_state_cache = null
	return result

func claimable_count():
	return claimable().size()

# Achievements in display order. group: "" (all), "account" (no champion) or a champion id.
func achievements(group = ""):
	var all = all_quests()
	if _ach_lists.has(group):
		return _ach_lists[group].duplicate()
	var out = []
	for id in all:
		var q = all[id]
		if q.get("period", "") != "achievement":
			continue
		var champ = q.get("champion", "")
		if group == "account" and champ != "" or group != "" and group != "account" and champ != group:
			continue
		out.append(id)
	out.sort_custom(func(a, b): return [int(all[a].get("order", 0)), a] < [int(all[b].get("order", 0)), b])
	_ach_lists[group] = out.duplicate()
	return out

# [claimed, total] for an achievement group.
func achievement_count(group = ""):
	var list = achievements(group)
	return [list.filter(func(id): return is_claimed(id)).size(), list.size()]

# Pays a quest's reward. Returns the legend levels it reached (empty when nothing was claimed).
func claim(quest_id):
	if not can_claim(quest_id):
		return []
	var q = quest(quest_id)
	if q["period"] == "achievement":
		goals()["achievements"].append(quest_id)
	else:
		goals()["periods"][q["period"]]["claimed"].append(quest_id)
	var r = q.get("reward", {})
	_pay(r, q.get("champion", ""))
	return add_legend_xp(int(r.get("legend_xp", 0)))

# Claims everything ready. Returns {"claimed": [ids], "legend_levels": [levels]}.
func claim_all():
	var ids = claimable()
	var levels = []
	for id in ids:
		levels += claim(id)
	return {"claimed": ids, "legend_levels": levels}

func _pay(r, champ):
	for name in r:
		if name in ["legend_xp", "relics"]:
			continue
		prog.gain(champ, name, int(r[name]))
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
	if q.get("region", "") != "":
		key += "@region:" + q["region"]
	if q.get("mode", "") != "":
		key += "@mode:" + q["mode"]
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
		"champion_levels": levels_gained, "modes_won": 1 if won and run_state.get("mode_id", "") != "" else 0}

func _ids_to_watch():
	var out = []
	for period in PERIODS:
		out += active(period)
	return out + achievements()

func _snapshot():
	var before = {}
	for id in _ids_to_watch():
		before[id] = is_done(id)
	return before

func _newly_done(before):
	var done = []
	for id in before:
		if not before[id] and is_done(id):
			done.append(id)
	return done

func _region_of(champ):
	return str(db.champions.get(champ, {}).get("region", "")) if champ != "" else ""

# Adds stats to the lifetime totals and the matching active quests. Context: the champion, adventure and mode played.
func _add(stats, champ, adv_id, mode_id):
	var region = _region_of(champ)
	var life = goals()["lifetime"]
	var keys = [""]
	if champ != "":
		keys.append("@" + champ)
	if adv_id != "":
		keys.append("@" + adv_id)
	if champ != "" and adv_id != "":
		keys.append("@" + champ + "@" + adv_id)
	if region != "":
		keys.append("@region:" + region)
	if mode_id != "":
		keys.append("@mode:" + mode_id)
	for stat in stats:
		var n = int(stats[stat])
		if n <= 0:
			continue
		for suffix in keys:
			life[stat + suffix] = int(life.get(stat + suffix, 0)) + n
		for period in PERIODS:
			var slot = goals()["periods"].get(period, {})
			for id in slot.get("quests", []):
				var q = quest(id)
				if q.get("stat", "") != stat or not _matches(q, champ, adv_id, region, mode_id):
					continue
				slot["progress"][id] = int(slot["progress"].get(id, 0)) + n

static func _matches(q, champ, adv_id, region, mode_id):
	for pair in [["champion", champ], ["adventure", adv_id], ["region", region], ["mode", mode_id]]:
		if q.get(pair[0], "") != "" and q[pair[0]] != pair[1]:
			return false
	return true

# Counts a finished run towards lifetime totals (achievements) and the active quests. Also pays legend XP.
# Returns {"quests_done": [ids just completed], "legend_levels": [levels reached]}.
func record_run(run_state, levels_gained, now):
	refresh(now)
	var stats = run_stats(run_state, levels_gained)
	var before = _snapshot()
	_add(stats, run_state.get("champion_id", ""), run_state.get("adventure", ""), run_state.get("mode_id", ""))
	var done = _newly_done(before)
	var xp_table = legend().get("xp", {})
	var xp = int(xp_table.get("adventure_won" if run_state.get("status", "") == "won" else "adventure_lost", 0))
	xp += int(xp_table.get("per_battle_win", 0)) * int(stats["battles_won"])
	return {"quests_done": done, "legend_levels": add_legend_xp(xp), "legend_xp": xp}

# Counts one finished battle against the AI: the player's battle counters (cards played, spells cast...), and
# single_battles_won for a won battle outside an adventure. Returns the ids of quests it just completed.
func record_battle(counters, won, champ, adv_id, mode_id, now):
	refresh(now)
	var stats = {}
	for stat in BATTLE_STATS:
		stats[stat] = int(counters.get(BATTLE_STATS[stat], 0))
	if won and adv_id == "":
		stats["single_battles_won"] = 1
	var before = _snapshot()
	_add(stats, champ, adv_id, mode_id)
	return _newly_done(before)

# Counts any other stat (for example {"tournaments_won": 1}). Returns the ids of quests it just completed.
func record_event(stats, now, champ = "", adv_id = "", mode_id = ""):
	refresh(now)
	var before = _snapshot()
	_add(stats, champ, adv_id, mode_id)
	return _newly_done(before)
