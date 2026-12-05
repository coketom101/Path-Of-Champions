extends SceneTree
# Balance tool for Champion Marks (tools/champion_marks.py): every champion plays bot battles (AI on both sides) with
# its starting deck against the foes of five base adventures, once without and once with its own mark, on the same
# seeds. Reports the win-rate change, how often each of the mark's abilities fired, and marks that never fired or
# broke the engine.
# godot --headless --path . -s tools/mark_sim.gd -- [battles=N] [only=part,part] [out=path]
const CardDB = preload("res://src/engine/card_db.gd")
const Combat = preload("res://src/engine/combat.gd")
const AIPlayer = preload("res://src/ai/ai_player.gd")
const AdventureRun = preload("res://src/adventure/adventure_run.gd")

var db
var foes = []

func _initialize():
	var battles = 8
	var only = []
	var out_path = ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("battles="):
			battles = int(a.substr(8))
		elif a.begins_with("only="):
			only = Array(a.substr(5).split(","))
		elif a.begins_with("out="):
			out_path = a.substr(4)
	db = CardDB.new()
	db.load_pack("res://content/base")
	for p in load("res://src/packs/pack_manager.gd").new("user://sim_no_user_packs", "res://content/packs").load_into(db):
		print("pack problem: ", p)
	_collect_foes(["base:adv_ashen_road", "base:adv_frostmere", "base:adv_undercity", "base:adv_rift_below", "base:adv_crown_of_ash"])
	var marks = db.marks.keys().filter(func(m): return db.marks[m].get("champion", "") != "")
	marks.sort()
	var lines = ["# Champion Mark sim", "", "Each champion's starting deck against %d adventure battles, %d battles each, with and without its own mark (same seeds)." % [foes.size(), battles], "",
		"| Champion | Mark | Win % without | Win % with | Change | Fired per battle | Flag |", "|---|---|---|---|---|---|---|"]
	var total_without = 0
	var total_with = 0
	var total_games = 0
	var rows = []
	for mid in marks:
		var mk = db.marks[mid]
		var champ = mk["champion"]
		if not only.is_empty() and not only.any(func(o): return champ.contains(o) or mid.contains(o)):
			continue
		if not db.champions.has(champ) or not db.decks.has(db.champions[champ].get("starter_deck", "")):
			continue
		var without = _play(champ, [], battles, "")
		var with_mark = _play(champ, [mk["power"]], battles, mk["power"])
		total_without += without["wins"]
		total_with += with_mark["wins"]
		total_games += battles
		var delta = 100.0 * (with_mark["wins"] - without["wins"]) / battles
		var n_abilities = db.powers[mk["power"]].get("abilities", []).size()
		var fired = []
		for i in range(n_abilities):
			fired.append("%.1f" % (float(with_mark["fired"].get(i, 0)) / battles))
		var flag = ""
		if not with_mark["errors"].is_empty():
			flag = "ERRORS " + str(with_mark["errors"].slice(0, 2))
		elif with_mark["fired"].is_empty():
			flag = "never fired"
		elif delta > 30.0:
			flag = "strong"
		elif delta < -10.0:
			flag = "hurts?"
		rows.append({"delta": delta, "line": "| %s | %s | %.0f | %.0f | %+.0f | %s | %s |" % [db.champions[champ]["name"], mk["name"],
			100.0 * without["wins"] / battles, 100.0 * with_mark["wins"] / battles, delta, " / ".join(PackedStringArray(fired)), flag]})
		print("%-34s %-30s %3.0f -> %3.0f  %+5.0f  fired %s rounds %.1f %s %s" % [db.champions[champ]["name"].left(34), mk["name"].left(30),
			100.0 * without["wins"] / battles, 100.0 * with_mark["wins"] / battles, delta, fired, float(with_mark["rounds"]) / battles, flag, without["errors"].slice(0, 1)])
	rows.sort_custom(func(a, b): return a["delta"] > b["delta"])
	for r in rows:
		lines.append(r["line"])
	var summary = "All marks: %.1f%% -> %.1f%% wins (%+.1f points) over %d battles each way." % [100.0 * total_without / max(1, total_games),
		100.0 * total_with / max(1, total_games), 100.0 * (total_with - total_without) / max(1, total_games), total_games]
	lines.insert(3, summary)
	lines.insert(4, "")
	print(summary)
	if out_path != "":
		var f = FileAccess.open(out_path, FileAccess.WRITE)
		f.store_string("\n".join(PackedStringArray(lines)) + "\n")
		f.close()
	quit()

func _collect_foes(adventures):
	for adv_id in adventures:
		var run = AdventureRun.new(db)
		run.start(adv_id, "base:champ_veyra", 1)
		for n in run.adventure()["nodes"]:
			if n["type"] in ["encounter", "elite", "boss"] and n.has("enemy"):
				run.state["node"] = n["id"]
				foes.append(run.encounter_config()["enemy"])

func _play(champ, powers, battles, mark_power):
	var res = {"wins": 0, "games": 0, "fired": {}, "errors": [], "rounds": 0}
	var deck = db.champions[champ]["starter_deck"]
	for i in range(battles):
		var foe = foes[(i * 7 + champ.length()) % foes.size()].duplicate(true)
		var g = Combat.new(db, 1000 + i * 31)
		g.setup({"player": {"deck": deck, "nexus": 20, "powers": powers.duplicate()}, "enemy": foe, "enemy_strength": 0.85})
		var bots = [AIPlayer.new("midrange"), AIPlayer.new(foe.get("personality", "midrange"), foe.get("ai_level", "normal"))]
		var steps = 0
		while g.phase != "over" and g.error == "" and steps < 3000:
			steps += 1
			var p = g.priority
			if g.phase == "mulligan":
				p = 0 if not g.players[0]["mulligan_done"] else 1
			if not g.choices.is_empty():
				p = int(g.choices[0].get("player", p))
			if not g.apply(bots[p].choose(g, p)):
				break
		res["games"] += 1
		res["rounds"] += g.round_num
		if g.phase != "over" and g.error == "":
			res["errors"].append("stalled in " + g.phase)
		if g.error != "":
			res["errors"].append(g.error)
		if g.phase == "over" and g.winner == 0:
			res["wins"] += 1
		if mark_power != "":
			for key in g.players[0]["uses"]:
				if str(key).begins_with(mark_power + ":"):
					var idx = int(str(key).substr(mark_power.length() + 1))
					res["fired"][idx] = int(res["fired"].get(idx, 0)) + int(g.players[0]["uses"][key]["game"])
	return res
