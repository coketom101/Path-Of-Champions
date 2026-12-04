extends SceneTree
# Measures the enemy AI: new AI (src/ai) against the frozen pre-upgrade AI (tools/ai/legacy_ai_player.gd), or
# two levels of the new AI, over the base starter decks with seats swapped every other game.
# godot --headless --path . -s tools/ai/ai_versus.gd -- <new_level> <old_level> [games=60] [style=midrange] [old|new]
#   last argument "new": the second side is the new AI too (compare levels or personalities: style2=<style>).
const CardDB = preload("res://src/engine/card_db.gd")
const Combat = preload("res://src/engine/combat.gd")
const AIPlayer = preload("res://src/ai/ai_player.gd")
const LegacyAI = preload("res://tools/ai/legacy_ai_player.gd")

# Plays `games` games; side A uses make_a(level), side B make_b. Returns {a, b, draws, illegal, ms, decisions}.
static func duel(db, make_a, make_b, games, first_seed = 100):
	var champs = db.champions.keys()
	champs.sort()
	var out = {"a": 0, "b": 0, "draws": 0, "illegal": 0, "ms": 0, "decisions": 0, "rounds": 0}
	var t0 = Time.get_ticks_msec()
	for i in range(games):
		var d0 = db.champions[champs[i % champs.size()]]["starter_deck"]
		var d1 = db.champions[champs[(i * 7 + 3) % champs.size()]]["starter_deck"]
		var g = Combat.new(db, first_seed + i)
		g.setup({"player": {"deck": d0, "nexus": 20}, "enemy": {"deck": d1, "nexus": 20}})
		var a_seat = i % 2
		var bots = [null, null]
		bots[a_seat] = make_a.call()
		bots[1 - a_seat] = make_b.call()
		var steps = 0
		while g.phase != "over" and g.error == "" and steps < 3000:
			steps += 1
			var p = g.priority
			if g.phase == "mulligan":
				p = 0 if not g.players[0]["mulligan_done"] else 1
			out["decisions"] += 1
			if not g.apply(bots[p].choose(g, p)):
				out["illegal"] += 1
				break
		out["rounds"] += g.round_num
		if g.phase != "over" or g.winner == 2:
			out["draws"] += 1
		elif g.winner == a_seat:
			out["a"] += 1
		else:
			out["b"] += 1
	out["ms"] = Time.get_ticks_msec() - t0
	return out

func _initialize():
	var args = OS.get_cmdline_user_args()
	var db = CardDB.new()
	db.load_pack("res://content/base")
	var a_level = args[0] if args.size() > 0 else "normal"
	var b_level = args[1] if args.size() > 1 else "normal"
	var games = int(args[2]) if args.size() > 2 else 60
	var style = args[3] if args.size() > 3 else "midrange"
	var b_new = args.has("new")
	var style2 = style
	for a in args:
		if a.begins_with("style2="):
			style2 = a.substr(7)
	var r = duel(db, func(): return AIPlayer.new(style, a_level), func(): return AIPlayer.new(style2, b_level) if b_new else LegacyAI.new(style2, b_level), games)
	print("new %s (%s) vs %s %s (%s): %d - %d, draws %d, illegal %d, avg rounds %.1f, %d ms, %.2f ms/decision" % [a_level, style,
		"new" if b_new else "old", b_level, style2, r["a"], r["b"], r["draws"], r["illegal"], float(r["rounds"]) / games, r["ms"], float(r["ms"]) / max(1, r["decisions"])])
	quit()
