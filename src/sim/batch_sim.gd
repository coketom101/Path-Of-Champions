extends RefCounted
# Bot vs bot simulation (no UI, tested). Plays seeded games between two sides, each a {deck, level, style},
# and gathers win rates, game length, Nexus damage and per-card results. Seats swap every other game; each side
# keeps its bot and deck. Several matchups can be queued (the "All decks" view plays one deck against many).
# Work is done a little at a time with step(ms), so a screen can run it without stalling.
const CardDB = preload("res://src/engine/card_db.gd")
const Combat = preload("res://src/engine/combat.gd")
const AIPlayer = preload("res://src/ai/ai_player.gd")

const MAX_STEPS = 3000      # decisions in one game before it is called a draw (a stall)

var db
var matchups = []           # [{a: side, b: side, games, first_seed, nexus, results: []}]
var current = 0             # index of the matchup being played
var _game = null
var _bots = []
var _seat_side = [0, 1]     # which side (0 = a, 1 = b) sits in each seat of the current game
var _steps = 0
var _played = [{}, {}]      # cards each side played in the current game (base ids)
var _start_nexus = [20, 20]

func _init(card_db):
	db = card_db

# side: {"deck": id, "level": "easy"|"normal"|"hard", "style": personality}
func add_matchup(a, b, games = 20, first_seed = 1, nexus = 20):
	matchups.append({"a": a.duplicate(), "b": b.duplicate(), "games": max(1, int(games)), "first_seed": int(first_seed),
		"nexus": max(1, int(nexus)), "results": []})

func total_games():
	var n = 0
	for m in matchups:
		n += m["games"]
	return n

func games_done():
	var n = 0
	for m in matchups:
		n += m["results"].size()
	return n

func is_done():
	return current >= matchups.size()

# Plays for about `ms` milliseconds (or one decision at least). Returns true when everything is finished.
func step(ms = 8):
	var until = Time.get_ticks_msec() + ms
	while not is_done():
		_tick()
		if Time.get_ticks_msec() >= until:
			break
	return is_done()

func run_all():
	while not is_done():
		_tick()

func _tick():
	var m = matchups[current]
	if _game == null:
		_begin(m)
		return
	var g = _game
	if g.phase != "over" and g.error == "" and _steps < MAX_STEPS:
		_steps += 1
		var p = g.priority
		if g.phase == "mulligan":
			p = 0 if not g.players[0]["mulligan_done"] else 1
		var action = _bots[p].choose(g, p)
		if action.get("type", "") == "play" and int(action.get("index", -1)) >= 0 and int(action["index"]) < g.players[p]["hand"].size():
			_played[_seat_side[p]][CardDB.base_of(g.players[p]["hand"][int(action["index"])])] = true
		if g.apply(action):
			return
	_finish(m)

func _begin(m):
	var i = m["results"].size()
	var seed_value = m["first_seed"] + i
	_seat_side = [0, 1] if i % 2 == 0 else [1, 0]
	var sides = [m["a"], m["b"]]
	var seats = [sides[_seat_side[0]], sides[_seat_side[1]]]
	_game = Combat.new(db, seed_value)
	_game.setup({"player": {"deck": seats[0]["deck"], "nexus": m["nexus"]}, "enemy": {"deck": seats[1]["deck"], "nexus": m["nexus"]}})
	_bots = [AIPlayer.new(seats[0].get("style", "midrange"), seats[0].get("level", "normal")),
		AIPlayer.new(seats[1].get("style", "midrange"), seats[1].get("level", "normal"))]
	_steps = 0
	_played = [{}, {}]
	_start_nexus = [m["nexus"], m["nexus"]]

func _finish(m):
	var g = _game
	var winner_side = -1
	if g.phase == "over" and g.winner in [0, 1]:
		winner_side = _seat_side[g.winner]
	var damage = [0, 0]    # Nexus damage each side dealt
	var played = [0, 0]
	for seat in range(2):
		var side = _seat_side[seat]
		damage[side] = max(0, _start_nexus[1 - seat] - int(g.players[1 - seat]["nexus"]))
		played[side] = int(g.players[seat]["counters"].get("cards_played", 0))
	m["results"].append({"seed": m["first_seed"] + m["results"].size(), "a_seat": _seat_side.find(0), "winner": winner_side,
		"rounds": g.round_num, "damage": damage, "played": played, "stalled": g.phase != "over",
		"cards": [_played[0].keys(), _played[1].keys()]})
	_game = null
	if m["results"].size() >= m["games"]:
		current += 1

# Totals for one matchup (index) or, with -1, for every finished game together.
func stats(index = -1):
	var results = []
	if index >= 0:
		results = matchups[index]["results"]
	else:
		for m in matchups:
			results.append_array(m["results"])
	var out = {"games": results.size(), "wins": [0, 0], "draws": 0, "win_rate": [0.0, 0.0], "avg_rounds": 0.0,
		"avg_damage": [0.0, 0.0], "avg_played": [0.0, 0.0], "first_seat_wins": 0, "stalls": 0}
	if results.is_empty():
		return out
	var rounds = 0
	for r in results:
		rounds += int(r["rounds"])
		if r["winner"] < 0:
			out["draws"] += 1
		else:
			out["wins"][r["winner"]] += 1
			# Seat 0 is the side that acts first in mulligan and attacks in odd rounds.
			var winner_seat = r["a_seat"] if r["winner"] == 0 else 1 - r["a_seat"]
			if winner_seat == 0:
				out["first_seat_wins"] += 1
		if r["stalled"]:
			out["stalls"] += 1
		for s in range(2):
			out["avg_damage"][s] += float(r["damage"][s])
			out["avg_played"][s] += float(r["played"][s])
	var n = float(results.size())
	out["avg_rounds"] = rounds / n
	for s in range(2):
		out["win_rate"][s] = out["wins"][s] / n
		out["avg_damage"][s] /= n
		out["avg_played"][s] /= n
	return out

# Per-card results for one side over every finished game: [{id, games, wins, win_rate}], most played first.
# "games" counts games where that side played the card at least once; "wins" those of them the side won.
func card_stats(side = 0, index = -1):
	var counts = {}
	var list = matchups if index < 0 else [matchups[index]]
	for m in list:
		for r in m["results"]:
			for id in r["cards"][side]:
				if not counts.has(id):
					counts[id] = {"id": id, "games": 0, "wins": 0}
				counts[id]["games"] += 1
				if r["winner"] == side:
					counts[id]["wins"] += 1
	var out = counts.values()
	for c in out:
		c["win_rate"] = float(c["wins"]) / c["games"]
	out.sort_custom(func(x, y): return x["games"] > y["games"] if x["games"] != y["games"] else str(x["id"]) < str(y["id"]))
	return out
