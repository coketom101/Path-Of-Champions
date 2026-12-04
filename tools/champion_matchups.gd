extends SceneTree
# Balance tool: plays each champion's starter deck against every base champion's starter deck (Play local rules:
# 20 Nexus, both sides Normal midrange bots, seats swap every other game) and prints the win rate against that field.
# godot --headless --path . -s tools/champion_matchups.gd -- [games=N] [only=a,b] [vs=a,b] [level=easy|normal|hard] [-v]
# only= picks the champions to test (ids or the part after the colon); default: every champion, packs included.
# vs= picks the opponents; default: every base champion. -v prints each matchup.
const CardDB = preload("res://src/engine/card_db.gd")
const BatchSim = preload("res://src/sim/batch_sim.gd")

func _pick(ids, wanted):
	return ids.filter(func(id): return wanted.has(id) or wanted.has(id.get_slice(":", 1)))

func _initialize():
	var args = OS.get_cmdline_user_args()
	var games = 10
	var level = "normal"
	var db = CardDB.new()
	db.load_pack("res://content/base")
	for p in load("res://src/packs/pack_manager.gd").new("user://sim_no_user_packs", "res://content/packs").load_into(db):
		print("pack problem: ", p)
	var all = db.champions.keys()
	all.sort()
	var tested = all.duplicate()
	var field = all.filter(func(id): return id.begins_with("base:"))
	for a in args:
		if a.begins_with("games="):
			games = int(a.substr(6))
		elif a.begins_with("level="):
			level = a.substr(6)
		elif a.begins_with("only="):
			tested = _pick(all, a.substr(5).split(","))
		elif a.begins_with("vs="):
			field = _pick(all, a.substr(3).split(","))
	for champ in tested:
		var sim = BatchSim.new(db)
		var opponents = field.filter(func(id): return id != champ)
		for other in opponents:
			sim.add_matchup({"deck": db.champions[champ]["starter_deck"], "level": level},
				{"deck": db.champions[other]["starter_deck"], "level": level}, games, 1)
		sim.run_all()
		var s = sim.stats()
		var swept = 0
		for i in range(opponents.size()):
			var m = sim.stats(i)
			if m["wins"][0] == m["games"]:
				swept += 1
			if args.has("-v"):
				print("    vs %s: %d/%d" % [opponents[i], m["wins"][0], m["games"]])
		print("%s: won %.0f%% of %d games vs %d champions (swept %d), avg rounds %.1f, Nexus damage dealt %.1f / taken %.1f, stalls %d" % [
			champ, 100.0 * s["win_rate"][0], s["games"], opponents.size(), swept, s["avg_rounds"], s["avg_damage"][0], s["avg_damage"][1], s["stalls"]])
	quit()
