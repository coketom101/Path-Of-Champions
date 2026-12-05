extends RefCounted
# A tutorial lesson in progress: a fixed battle (content/base/tutorials.json) and a list of steps.
# Each step shows a tip and waits for something to happen in the battle; it is checked after every move.
# Wait kinds: continue (a button), play_unit, play_spell, attack, block, pass, round (value), nexus_damage,
# kill, level_up, win. "skip_at_round" moves on anyway once that round is reached (the bot may not cooperate).

const PATH = "res://content/base/tutorials.json"
const WAITS = ["continue", "play_unit", "play_spell", "attack", "block", "pass", "round", "nexus_damage", "kill", "level_up", "win"]

var lesson = {}
var step = 0
var finished = false
var _mark = {}     # the battle as it was when the current step began

static func _data() -> Dictionary:
	var f = FileAccess.open(PATH, FileAccess.READ)
	if f == null:
		return {}
	var data = JSON.parse_string(f.get_as_text())
	return data if typeof(data) == TYPE_DICTIONARY else {}

static func lessons():
	return _data().get("lessons", [])

# ---------- the guided adventure ----------
# tutorials.json "guided": a short adventure (its map inline, played as a generated run) with a coach.
# "tips" are keyed "<run status>:<last stop finished>" (":start" before the first stop), falling back to the
# status alone; "battles" holds lesson steps for a battle stop, by stop id. The run is marked state["guided"].
static func guided() -> Dictionary:
	var g = _data().get("guided", {})
	return g if typeof(g) == TYPE_DICTIONARY else {}

static func guided_tip(g, status, position) -> String:
	var tips = g.get("tips", {})
	var key = "%s:%s" % [status, position if str(position) != "" else "start"]
	return str(tips.get(key, tips.get(status, "")))

# The lesson for a battle stop of the guided adventure, or null when the stop has no steps.
static func guided_lesson(g, node_id) -> Variant:
	var steps = g.get("battles", {}).get(node_id, [])
	if steps.is_empty():
		return null
	var name = node_id
	for n in g.get("adventure", {}).get("nodes", []):
		if n.get("id", "") == node_id:
			name = n.get("name", node_id)
	return {"id": "%s:%s" % [g.get("id", "guided"), node_id], "name": name, "guided": true, "steps": steps}

# Problems in the guided adventure data (tests run this).
static func check_guided(g, db):
	var out = []
	if not db.champions.has(g.get("champion", "")):
		out.append("unknown champion " + str(g.get("champion", "")))
	var adv = g.get("adventure", {})
	var ids = {}
	for n in adv.get("nodes", []):
		ids[n.get("id", "")] = n
	for n in adv.get("nodes", []):
		for nxt in n.get("next", []):
			if not ids.has(nxt):
				out.append("%s leads to unknown stop %s" % [n["id"], nxt])
		var foe = n.get("enemy", {})
		for id in foe.get("cards", []):
			if not db.cards.has(id):
				out.append("%s: unknown card %s" % [n["id"], id])
		if str(foe.get("effect", "none")) != "none" and db.ability_source(foe["effect"]) == null:
			out.append("%s: unknown effect %s" % [n["id"], foe["effect"]])
	for kind in ["cards", "powers"]:
		for id in adv.get("pools", {}).get(kind, []):
			if (kind == "cards" and not db.cards.has(id)) or (kind == "powers" and not db.powers.has(id)):
				out.append("pool %s: unknown %s" % [kind, id])
	for id in g.get("battles", {}):
		if not ids.has(id):
			out.append("steps for unknown stop " + id)
		out.append_array(check({"battle": {}, "steps": g["battles"][id]}, db))
	return out

static func find(id) -> Variant:
	for l in lessons():
		if l.get("id", "") == id:
			return l
	return null

# The lesson's battle as an encounter config for main.start_config.
static func battle_config(l):
	var cfg = l["battle"].duplicate(true)
	cfg["name"] = "Tutorial: " + str(l.get("name", ""))
	cfg["tutorial"] = l["id"]
	return cfg

# Problems in the lesson data (tests run this over every lesson).
static func check(l, db):
	var out = []
	for side in ["player", "enemy"]:
		var s = l.get("battle", {}).get(side, {})
		if s.has("deck") and not db.decks.has(s["deck"]):
			out.append("%s: unknown deck %s" % [side, s["deck"]])
		for key in ["cards", "hand", "board"]:
			for id in s.get(key, []):
				if not db.cards.has(id):
					out.append("%s %s: unknown card %s" % [side, key, id])
	if l.get("steps", []).is_empty():
		out.append("no steps")
	for s in l.get("steps", []):
		if not WAITS.has(s.get("wait", "")):
			out.append("unknown wait " + str(s.get("wait", "")))
		if str(s.get("text", "")) == "":
			out.append("a step has no text")
	return out

func _init(l):
	lesson = l

func steps():
	return lesson.get("steps", [])

func current():
	return steps()[step] if step < steps().size() else {}

# Remembers where the battle was when a step starts, so the step only counts what happens after.
func begin_step(game):
	var c = game.players[0]["counters"]
	_mark = {"history": game.history.size(), "log": game.log_lines.size(), "played": int(c.get("cards_played", 0)),
		"spells": int(c.get("spells_cast", 0)), "kills": int(c.get("enemies_died", 0)), "nexus": game.players[1]["nexus"]}

# Moves through every step whose condition is already met. Returns true if the step changed.
func update(game):
	if _mark.is_empty() or game.history.size() < int(_mark["history"]):
		begin_step(game)
	var moved = false
	while not finished and _met(game, current()):
		advance(game)
		moved = true
	return moved

func press_continue(game):
	if not finished and current().get("wait", "") == "continue":
		advance(game)
		update(game)

func advance(game):
	step += 1
	if step >= steps().size():
		finished = true
	else:
		begin_step(game)

func _met(game, s):
	if s.is_empty():
		return false
	# The guided adventure's battles end with the battle: a win completes whatever steps were left.
	if lesson.get("guided", false) and game.phase == "over" and game.winner == 0:
		return true
	if s.has("skip_at_round") and game.round_num >= int(s["skip_at_round"]):
		return true
	var c = game.players[0]["counters"]
	match s.get("wait", ""):
		"continue":
			return false
		"play_unit":
			var played = int(c.get("cards_played", 0)) - int(_mark["played"])
			var spells = int(c.get("spells_cast", 0)) - int(_mark["spells"])
			return played > spells
		"play_spell":
			return int(c.get("spells_cast", 0)) > int(_mark["spells"])
		"attack", "pass":
			return _did(game, s["wait"])
		"block":
			return _did(game, "block", true)
		"round":
			return game.round_num >= int(s.get("value", 1)) and game.phase != "mulligan"
		"nexus_damage":
			return game.players[1]["nexus"] < int(_mark["nexus"])
		"kill":
			return int(c.get("enemies_died", 0)) > int(_mark["kills"])
		"level_up":
			for i in range(int(_mark["log"]), game.log_lines.size()):
				if str(game.log_lines[i]).begins_with("Level up"):
					return true
			return false
		"win":
			return game.phase == "over" and game.winner == 0
	return false

func _did(game, kind, needs_blocks = false):
	for i in range(int(_mark["history"]), game.history.size()):
		var a = game.history[i]
		if a.get("type", "") == kind and int(a.get("player", -1)) == 0:
			if not needs_blocks or not a.get("blocks", {}).is_empty():
				return true
	return false

func lost(game):
	return game.phase == "over" and game.winner != 0
