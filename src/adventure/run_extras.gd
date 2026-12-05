extends RefCounted
# Run extras: curses, champion duos and run scores. No UI, no state of its own.
#
# Curses (content kind "curses"): optional run mutators the player picks before a run. Each has "heat"; the run's
# total heat raises its rewards (economy "curses" block, else DEFAULT_PAY). A curse can change:
#   "mutators": {"enemy_powers": [...], "player_powers": [...], "enemy_nexus": n, "ai_level": "hard"} (every battle)
#   "start":    {"nexus": n, "gold": n, "rerolls": n, "revives": n} (added to the run's start, never below 0; Nexus at least 1)
#   "run":      {"price_percent": n, "heal_percent": n, "reward_options": n} (shops/traders, healers, reward choices)
# Curses in the same "group" can't be taken together; "unlock": {"adventures_won": n} hides a curse until then.
#
# Duos (content kind "duos"): the bonus a run with a partner champion gets. A duo names a pair ("champions": [a, b])
# or a rule ("match": {"same": "region"|"playstyle"} | {"styles": [x, y]} | {"any": true}); the matching duo with the
# highest "priority" gives its "powers" and "start" changes.
#
# Score: one number for a finished run (seeded modes keep a high-score table, src/adventure/modes.gd).

const DEFAULT_PAY = {"reward_percent_per_heat": 15, "max_reward_percent": 200, "gold_per_win_per_heat": 3}
const START_KEYS = ["nexus", "gold", "rerolls", "revives"]
const RUN_KEYS = ["price_percent", "heal_percent", "reward_options"]
const MUTATOR_KEYS = ["enemy_powers", "player_powers", "enemy_nexus", "ai_level"]

# ---------- curses ----------
static func curse_ids(db):
	var ids = db.curses.keys()
	ids.sort_custom(func(a, b): return [int(db.curses[a].get("heat", 1)), str(db.curses[a].get("name", a))] < [int(db.curses[b].get("heat", 1)), str(db.curses[b].get("name", b))])
	return ids

static func heat(db, ids):
	var total = 0
	for id in ids:
		if db.curses.has(id):
			total += max(0, int(db.curses[id].get("heat", 1)))
	return total

# Why the curse can't be added to `chosen` ("" = it can). `won` is the profile's adventures won.
static func why_not_curse(db, id, chosen, won = 999):
	var c = db.curses.get(id)
	if c == null:
		return "Unknown curse."
	var need = int(c.get("unlock", {}).get("adventures_won", 0))
	if won < need:
		return "Win %d adventure%s to unlock." % [need, "" if need == 1 else "s"]
	var group = str(c.get("group", ""))
	if group != "":
		for other in chosen:
			if other != id and db.curses.has(other) and str(db.curses[other].get("group", "")) == group:
				return "Can't be taken with %s." % db.curses[other]["name"]
	for p in c.get("mutators", {}).get("enemy_powers", []) + c.get("mutators", {}).get("player_powers", []):
		if db.ability_source(p) == null:
			return "Its power is not loaded."
	return ""

# The curses of `ids` that can be taken together, in order (unknown, locked or clashing ones are dropped).
static func valid_curses(db, ids, won = 999):
	var out = []
	for id in ids:
		if not out.has(id) and why_not_curse(db, id, out, won) == "":
			out.append(id)
	return out

# Reward bonus in percent for a run's heat.
static func reward_percent(heat_value, pay = {}):
	var p = DEFAULT_PAY.duplicate()
	for k in pay:
		p[k] = pay[k]
	return clamp(int(heat_value) * int(p["reward_percent_per_heat"]), 0, max(0, int(p["max_reward_percent"])))

static func gold_per_win(heat_value, pay = {}):
	return max(0, int(heat_value) * int(pay.get("gold_per_win_per_heat", DEFAULT_PAY["gold_per_win_per_heat"])))

# Merges mutators the way modes do: power lists join, Nexus adds up, an AI level replaces the one before.
static func merge_mutators(into, mut):
	var have = into.duplicate(true)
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
	return have

# Every curse's changes added together: {"mutators", "start", "run"}.
static func curse_rules(db, ids):
	var out = {"mutators": {}, "start": {}, "run": {}}
	for id in ids:
		var c = db.curses.get(id)
		if c == null:
			continue
		out["mutators"] = merge_mutators(out["mutators"], c.get("mutators", {}))
		for part in ["start", "run"]:
			for k in c.get(part, {}):
				out[part][k] = int(out[part].get(k, 0)) + int(c[part][k])
	return out

# ---------- duos ----------
# The best duo bonus for two champions (null when there is none or the second is missing).
static func duo_for(db, a, b) -> Variant:
	if not db.champions.has(a) or not db.champions.has(b) or a == b:
		return null
	var best = null
	for id in db.duos:
		var d = db.duos[id]
		if not duo_matches(db, d, a, b):
			continue
		if best == null or [int(d.get("priority", 0)), id] > [int(best.get("priority", 0)), best["id"]]:
			best = d
	return best

static func duo_matches(db, d, a, b):
	var pair = d.get("champions", [])
	if typeof(pair) == TYPE_ARRAY and pair.size() == 2:
		return (pair[0] == a and pair[1] == b) or (pair[0] == b and pair[1] == a)
	var m = d.get("match", {})
	if typeof(m) != TYPE_DICTIONARY or m.is_empty():
		return false
	var ca = db.champions[a]
	var cb = db.champions[b]
	if m.get("any", false):
		return true
	if m.has("same"):
		var key = str(m["same"])
		return str(ca.get(key, "")) != "" and str(ca.get(key, "")) == str(cb.get(key, ""))
	if m.has("styles"):
		var s = m["styles"]
		var x = str(ca.get("playstyle", ""))
		var y = str(cb.get("playstyle", ""))
		return typeof(s) == TYPE_ARRAY and s.size() == 2 and ((x == s[0] and y == s[1]) or (x == s[1] and y == s[0]))
	return false

# Partners that have a named pair bonus with `champ` (for the partner picker).
static func named_partners(db, champ):
	var out = {}
	for id in db.duos:
		var pair = db.duos[id].get("champions", [])
		if typeof(pair) == TYPE_ARRAY and pair.size() == 2 and pair.has(champ):
			out[pair[1] if pair[0] == champ else pair[0]] = id
	return out

# ---------- scores ----------
# Battles won x100, elites x150 and bosses x300 more, secret bosses x500 more, flawless wins x50, Nexus left x10,
# a win +1000, floors past the first +800 each; then +heat x10 percent.
static func score(db, run_state, adv = {}):
	var st = run_state.get("stats", {})
	var pts = 100 * int(st.get("wins", 0)) + 150 * int(st.get("elites_won", 0)) + 300 * int(st.get("bosses_won", 0)) \
		+ 500 * run_state.get("secret_bosses", []).size() + 50 * int(st.get("flawless", 0)) + 800 * max(0, int(run_state.get("floor", 1)) - 1)
	if run_state.get("status", "") == "won":
		pts += 1000 + 10 * int(run_state.get("nexus", 0))
	return int(round(pts * (1.0 + 0.1 * int(run_state.get("heat", 0)))))
