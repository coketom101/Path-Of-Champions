extends RefCounted
# What the AI is working toward beyond Nexus damage: champion level-ups and alternative victory conditions.
# Everything is read from effect data (win_game effects and their conditions, level_up counters), so custom
# champions, relics and powers are understood without scripts. Only public state and the AI's own cards are read.
const Effects = preload("res://src/engine/effects.gd")

# Conditions that can be read without side effects (no random rolls, no engine errors).
const READABLE = ["compare", "counter_at_least", "round_at_least", "champion_on_board", "took_path", "not", "any"]

# Card, power and relic ids known to hold a win_game effect somewhere (true) or not (false).
static var _has_win = {}

static func _wins(c, id, data):
	var key = "%d|%s" % [c.db.get_instance_id(), id]
	if not _has_win.has(key):
		if _has_win.size() > 20000:
			_has_win.clear()
		_has_win[key] = JSON.stringify(data).contains("\"win_game\"")
	return _has_win[key]

# 0..1: how close side p is to winning by its own win_game effects (on its board, landmarks, powers and hand).
static func win_progress(c, p):
	var best = 0.0
	var me = c.players[p]
	for u in me["board"]:
		if not u.get("silenced", false) and _wins(c, u["card"], c.card(u["card"])):
			best = max(best, _source_progress(c, p, c.card(u["card"]).get("abilities", []), u["uid"]))
		if u["equip"] != "" and c.db.cards.has(u["equip"]) and _wins(c, u["equip"], c.card(u["equip"])):
			best = max(best, _source_progress(c, p, c.card(u["equip"]).get("abilities", []), u["uid"]))
	for l in me["landmarks"]:
		if _wins(c, l["card"], c.card(l["card"])):
			best = max(best, _source_progress(c, p, c.card(l["card"]).get("abilities", []), -1))
	for power_id in me["powers"]:
		var src = c.db.ability_source(power_id)
		if src != null and _wins(c, power_id, src):
			best = max(best, _source_progress(c, p, src.get("abilities", []), -1))
	# A win condition still in hand counts for less: it must be played first.
	for id in me["hand"]:
		if c.db.cards.has(id) and _wins(c, id, c.card(id)):
			var info = c.card(id)
			best = max(best, 0.4 * _source_progress(c, p, info.get("abilities", []), -1))
			best = max(best, 0.4 * _list_progress(c, p, info.get("effects", []), [], -1, 0))
	return best

static func _source_progress(c, p, abilities, source):
	var best = 0.0
	for ab in abilities:
		best = max(best, _list_progress(c, p, ab.get("effects", []), ab.get("conditions", []), source, 0))
	return best

static func _list_progress(c, p, effects, outer_conditions, source, depth):
	var best = 0.0
	if depth > 3:
		return best
	for e in effects:
		if typeof(e) != TYPE_DICTIONARY:
			continue
		var conds = outer_conditions + e.get("conditions", [])
		if e.get("op", "") == "win_game":
			best = max(best, conditions_progress(c, p, conds, source))
		for key in ["effects"]:
			if e.has(key) and typeof(e[key]) == TYPE_ARRAY:
				best = max(best, _list_progress(c, p, e[key], conds, source, depth + 1))
		if e.has("options") and typeof(e["options"]) == TYPE_ARRAY:
			for option in e["options"]:
				if typeof(option) == TYPE_ARRAY:
					best = max(best, _list_progress(c, p, option, conds, source, depth + 1))
	return best

# 0..1 for a list of conditions: the least-progressed condition decides.
static func conditions_progress(c, p, conds, source = -1):
	var worst = 1.0
	for cond in conds:
		worst = min(worst, condition_progress(c, p, cond, source))
	return worst

static func condition_progress(c, p, cond, source = -1):
	if typeof(cond) != TYPE_DICTIONARY:
		return 0.5
	var t = cond.get("type", "")
	var text = JSON.stringify(cond)
	if not READABLE.has(t) or text.contains("random") or text.contains("\"chance\""):
		# Event conditions (what just happened) and chances: assume they can be met some of the time.
		return 0.6
	var ctx = {"player": p, "source": source}
	match t:
		"counter_at_least":
			var need = float(max(1, Effects.value(c, cond["value"], ctx)))
			var have = float(Effects.value(c, {"counter": cond["counter"], "scope": cond.get("scope", "game")}, ctx))
			return clamp(have / need, 0.0, 1.0)
		"round_at_least":
			return clamp(float(c.round_num) / max(1.0, float(cond["value"])), 0.0, 1.0)
		"compare":
			var a = float(Effects.value(c, cond["left"], ctx))
			var b = float(Effects.value(c, cond["right"], ctx))
			match cond.get("op", ">="):
				">=", ">":
					var need2 = b + (1.0 if cond.get("op") == ">" else 0.0)
					return 1.0 if a >= need2 else clamp(a / max(1.0, need2), 0.0, 1.0)
				"<=", "<":
					var need3 = b - (1.0 if cond.get("op") == "<" else 0.0)
					# A count must come down (an enemy deck to 0, say): progress falls off with the distance.
					return 1.0 if a <= need3 else clamp(1.0 - (a - need3) / 20.0, 0.0, 1.0)
				"==":
					return 1.0 if a == b else clamp(1.0 - abs(a - b) / 20.0, 0.0, 1.0)
			return 0.5
		"not", "any":
			return 0.5 if not Effects.condition(c, cond, ctx) else 1.0
	return 1.0 if Effects.condition(c, cond, ctx) else 0.3

# 0..1 progress of a champion unit toward its next level (0 when it never levels again).
static func level_fraction(c, u):
	if not c.is_champion(u):
		return 0.0
	var pr = c.level_progress(u["owner"], u["card"], u["kills"])
	if pr == null:
		return 0.0
	return clamp(float(pr["value"]) / max(1.0, float(pr["needed"])), 0.0, 1.0)
