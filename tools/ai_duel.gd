extends SceneTree
const CardDB = preload("res://src/engine/card_db.gd")
const Combat = preload("res://src/engine/combat.gd")
const AIPlayer = preload("res://src/ai/ai_player.gd")
func _initialize():
	var db = CardDB.new()
	db.load_pack("res://content/base")
	var args = OS.get_cmdline_user_args()
	var a_level = args[0]
	var b_level = args[1]
	var games = int(args[2])
	var champs = db.champions.keys()
	champs.sort()
	var wins = [0, 0, 0]
	var t0 = Time.get_ticks_msec()
	var decisions = 0
	for i in range(games):
		var d0 = db.champions[champs[i % champs.size()]]["starter_deck"]
		var d1 = db.champions[champs[(i * 7 + 3) % champs.size()]]["starter_deck"]
		var g = Combat.new(db, 100 + i)
		g.setup({"player": {"deck": d0, "nexus": 20}, "enemy": {"deck": d1, "nexus": 20}})
		# swap sides every other game
		var lv = [a_level, b_level] if i % 2 == 0 else [b_level, a_level]
		var bots = [AIPlayer.new("midrange", lv[0]), AIPlayer.new("midrange", lv[1])]
		var steps = 0
		while g.phase != "over" and g.error == "" and steps < 3000:
			steps += 1
			var p = g.priority
			if g.phase == "mulligan":
				p = 0 if not g.players[0]["mulligan_done"] else 1
			decisions += 1
			if not g.apply(bots[p].choose(g, p)):
				print("illegal ", lv[p])
				break
		if g.phase != "over":
			wins[2] += 1
			continue
		if g.winner == 2:
			wins[2] += 1
		else:
			var winner_level = lv[g.winner]
			if winner_level == a_level and a_level != b_level:
				wins[0] += 1
			elif a_level != b_level:
				wins[1] += 1
			else:
				wins[g.winner] += 1
	print("%s vs %s: %d - %d (draws/stalls %d) in %d ms, %d decisions" % [a_level, b_level, wins[0], wins[1], wins[2], Time.get_ticks_msec() - t0, decisions])
	quit()
