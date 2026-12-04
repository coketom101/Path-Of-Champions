extends RefCounted
# Tournaments (no UI, tested). Two formats:
#   round_robin: every deck plays every other deck `games` times (seats swap); a won game is 1 point.
#   bracket: single elimination for 4 or 8 decks, each match best of 1 or 3. One entrant may be you: your
#            matches wait for you to play them; every other match is played by bots.
# The whole tournament is one JSON-safe dict (state), so it can be saved in the profile and resumed.
# Bot games run a little at a time with step(ms), like the Simulation screen.
const BatchSim = preload("res://src/sim/batch_sim.gd")
const Rng = preload("res://src/engine/rng.gd")

const MAX_REPLAYS = 4       # extra games after drawn (stalled) games in a bracket match before the higher seed advances

var db
var state = {}
var _sim = null             # the BatchSim playing the current bot game
var _sim_match = -1

func _init(card_db, saved = {}):
	db = card_db
	state = saved.duplicate(true) if typeof(saved) == TYPE_DICTIONARY else {}

# entrants: [{deck, name?, level?, style?, you?}]. Returns "" or why it cannot start.
static func why_not(format, entrants):
	if not format in ["round_robin", "bracket"]:
		return "Unknown format"
	if format == "round_robin" and (entrants.size() < 3 or entrants.size() > 10):
		return "A round robin needs 3 to 10 decks"
	if format == "bracket" and not entrants.size() in [4, 8]:
		return "A bracket needs 4 or 8 decks"
	var yours = 0
	for e in entrants:
		if e.get("you", false):
			yours += 1
	if yours > 1 or (yours == 1 and format != "bracket"):
		return "Only a bracket can have your own deck in it, once"
	return ""

func start(format, entrants, options = {}):
	var why = why_not(format, entrants)
	if why != "":
		return why
	var list = []
	for e in entrants:
		var d = {"deck": str(e["deck"]), "name": str(e.get("name", db.decks.get(e["deck"], {}).get("name", e["deck"]))),
			"level": str(e.get("level", options.get("level", "normal"))), "style": str(e.get("style", "midrange")),
			"you": bool(e.get("you", false))}
		list.append(d)
	var first_seed = int(options.get("seed", 1))
	state = {"format": format, "entrants": list, "first_seed": first_seed, "next_seed": first_seed,
		"games": clamp(int(options.get("games", 2)), 1, 20), "best_of": 3 if int(options.get("best_of", 1)) >= 3 else 1,
		"nexus": int(options.get("nexus", 20)), "matches": [], "round": 1, "champion": -1}
	if format == "round_robin":
		for i in range(list.size()):
			for j in range(i + 1, list.size()):
				_add_match(i, j, 1)
	else:
		# seeding: shuffled by the seed, then 1 v 8, 4 v 5, 2 v 7, 3 v 6 (or 1 v 4, 2 v 3)
		var order = range(list.size())
		Rng.new(first_seed).shuffle(order)
		state["seeds"] = order
		var pairs = [[0, 3], [1, 2]] if list.size() == 4 else [[0, 7], [3, 4], [1, 6], [2, 5]]
		for p in pairs:
			_add_match(order[p[0]], order[p[1]], 1)
	return ""

func _add_match(a, b, rnd):
	var es = state["entrants"]
	state["matches"].append({"a": a, "b": b, "round": rnd, "wins": [0, 0], "games": [], "winner": -1,
		"you": es[a]["you"] or es[b]["you"]})

func active():
	return not state.is_empty()

func is_over():
	if state.is_empty():
		return false
	for m in state["matches"]:
		if m["winner"] == -1 and not _match_finished(m):
			return false
	return true

# How many games a match plays: round robin a fixed number; bracket until someone has the majority.
func _match_finished(m):
	if state["format"] == "round_robin":
		return m["games"].size() >= state["games"]
	return m["winner"] != -1

func _need(m):
	return (state["best_of"] + 1) / 2

# The next match to play: your own first if one is waiting, else the next bot match; -1 when none.
func next_match():
	for i in range(state.get("matches", []).size()):
		var m = state["matches"][i]
		if not _match_finished(m):
			return i
	return -1

func waiting_for_you():
	var i = next_match()
	return i >= 0 and state["matches"][i]["you"]

# The battle config for your match (you sit at the bottom).
func your_battle(i):
	var m = state["matches"][i]
	var es = state["entrants"]
	var mine = m["a"] if es[m["a"]]["you"] else m["b"]
	var foe = m["b"] if mine == m["a"] else m["a"]
	return {"name": "Tournament: %s vs %s" % [es[mine]["name"], es[foe]["name"]],
		"player": {"deck": es[mine]["deck"], "nexus": state["nexus"]},
		"enemy": {"deck": es[foe]["deck"], "nexus": state["nexus"], "personality": es[foe]["style"], "ai_level": es[foe]["level"]},
		"source": "tournament", "tournament_match": i}

func seed_for_next_game():
	var s = int(state["next_seed"])
	state["next_seed"] = s + 1
	return s

# Records one game of match i; winner_entrant is an entrant index, or -1 for a draw.
func record_game(i, winner_entrant, info = {}):
	var m = state["matches"][i]
	if _match_finished(m):
		return
	var g = info.duplicate()
	g["winner"] = winner_entrant
	m["games"].append(g)
	if winner_entrant == m["a"]:
		m["wins"][0] += 1
	elif winner_entrant == m["b"]:
		m["wins"][1] += 1
	if state["format"] == "round_robin":
		if m["games"].size() >= state["games"]:
			m["winner"] = m["a"] if m["wins"][0] > m["wins"][1] else (m["b"] if m["wins"][1] > m["wins"][0] else -2)
	else:
		if m["wins"][0] >= _need(m):
			m["winner"] = m["a"]
		elif m["wins"][1] >= _need(m):
			m["winner"] = m["b"]
		elif m["games"].size() >= state["best_of"] + MAX_REPLAYS:
			m["winner"] = m["a"] if _seed_rank(m["a"]) < _seed_rank(m["b"]) else m["b"]   # too many draws
		if m["winner"] >= 0:
			_advance_bracket()

func _seed_rank(e):
	return state.get("seeds", []).find(e)

# When every match of the round is decided, pairs the winners (in bracket order) for the next round.
func _advance_bracket():
	var rnd = int(state["round"])
	var winners = []
	for m in state["matches"]:
		if m["round"] == rnd:
			if m["winner"] < 0:
				return
			winners.append(m["winner"])
	if winners.size() == 1:
		state["champion"] = winners[0]
		return
	state["round"] = rnd + 1
	for k in range(0, winners.size(), 2):
		_add_match(winners[k], winners[k + 1], rnd + 1)

# Plays bot games for about `ms` milliseconds. Stops (returns true) when your match is next or all is done.
func step(ms = 10):
	var until = Time.get_ticks_msec() + ms
	while true:
		var i = next_match()
		if i < 0 or state["matches"][i]["you"]:
			return true
		if _sim == null or _sim_match != i:
			var m = state["matches"][i]
			var es = state["entrants"]
			# seats swap from game to game: in even games a sits first
			var first = m["a"] if m["games"].size() % 2 == 0 else m["b"]
			var second = m["b"] if first == m["a"] else m["a"]
			_sim = BatchSim.new(db)
			_sim.add_matchup(_side(es[first]), _side(es[second]), 1, seed_for_next_game(), state["nexus"])
			_sim_match = i
			_sim.set_meta("order", [first, second])
		if _sim.step(max(1, until - Time.get_ticks_msec())):
			var r = _sim.matchups[0]["results"][0]
			var order = _sim.get_meta("order")
			var w = -1 if r["winner"] < 0 else order[r["winner"]]
			record_game(i, w, {"seed": r["seed"], "rounds": r["rounds"]})
			_sim = null
			_sim_match = -1
		if Time.get_ticks_msec() >= until:
			return false
	return true

func run_bots():
	while not step(50):
		pass

func _side(e):
	return {"deck": e["deck"], "level": e["level"], "style": e["style"]}

# Round robin table (and bracket totals): [{entrant, name, played, won, lost, drawn, points}], best first.
func standings():
	var rows = []
	for k in range(state.get("entrants", []).size()):
		rows.append({"entrant": k, "name": state["entrants"][k]["name"], "you": state["entrants"][k]["you"],
			"played": 0, "won": 0, "lost": 0, "drawn": 0, "points": 0, "matches_won": 0})
	for m in state.get("matches", []):
		for g in m["games"]:
			for e in [m["a"], m["b"]]:
				rows[e]["played"] += 1
				if g["winner"] == e:
					rows[e]["won"] += 1
					rows[e]["points"] += 1
				elif g["winner"] < 0:
					rows[e]["drawn"] += 1
				else:
					rows[e]["lost"] += 1
		if m["winner"] >= 0 and _match_finished(m):
			rows[m["winner"]]["matches_won"] += 1
	rows.sort_custom(func(x, y):
		if x["points"] != y["points"]:
			return x["points"] > y["points"]
		# level on points: the games the two won against each other decide
		var hx = head_to_head(x["entrant"], y["entrant"])
		var hy = head_to_head(y["entrant"], x["entrant"])
		if hx != hy:
			return hx > hy
		if x["lost"] != y["lost"]:
			return x["lost"] < y["lost"]
		return x["entrant"] < y["entrant"])
	return rows

# Games entrant a won against entrant b.
func head_to_head(a, b):
	var n = 0
	for m in state.get("matches", []):
		if (m["a"] == a and m["b"] == b) or (m["a"] == b and m["b"] == a):
			for g in m["games"]:
				if g["winner"] == a:
					n += 1
	return n

# Who won: the bracket champion, or the top of the round robin table (-1 while it runs).
func winner():
	if not is_over():
		return -1
	if state["format"] == "bracket":
		return int(state["champion"])
	return standings()[0]["entrant"]

func games_played():
	var n = 0
	for m in state.get("matches", []):
		n += m["games"].size()
	return n

# Matches of one bracket round, in bracket order.
func round_matches(rnd):
	var out = []
	for i in range(state.get("matches", []).size()):
		if state["matches"][i]["round"] == rnd:
			out.append(i)
	return out

func rounds_total():
	if state.get("format", "") != "bracket":
		return 1
	return 2 if state["entrants"].size() == 4 else 3
