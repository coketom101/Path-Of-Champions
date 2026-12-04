extends "res://tests/suite.gd"
# Battle lane: attackers and blockers face off as big cards (main.combat_pairs, _fill_battle_lane).

func test_battle_lane_layout():
	var ui = runner.make_studio_ui("lane")
	ui.start_game("base:enc_hours", 7)
	ui._on_confirm_mulligan()
	var gm = ui.game
	for p in range(2):
		gm.players[p]["board"].clear()
		gm.players[p]["landmarks"].clear()
	var a = runner.put(gm, 0, "base:recruit")
	var stay = runner.put(gm, 0, "base:recruit")
	var foe = runner.put(gm, 1, "base:recruit")
	gm.phase = "main"
	gm.stack.clear()
	gm.priority = 0
	gm.players[0]["attack_token"] = true
	ui._refresh()
	check(ui.combat_pairs().is_empty(), "no fight: no lane")
	check(ui.unit_widgets[a["uid"]].size == Vector2(112, 152), "units on the board at normal size")
	# lining up an attack
	ui.attack_group = {a["uid"]: -1}
	ui._refresh()
	var pairs = ui.combat_pairs()
	check(pairs.size() == 1 and pairs[0]["a"] == a["uid"] and pairs[0]["b"] == -1 and pairs[0]["side"] == 0, "the planned attacker is in the lane")
	check(ui.unit_widgets[a["uid"]].size == ui.lane_card_size(1) and ui.lane_card_size(1) == ui.LANE_CARD, "it is a big lane card")
	check(ui.unit_widgets[stay["uid"]].size == ui.BENCH_CARD and ui.unit_widgets[foe["uid"]].size == ui.BENCH_CARD, "the rest wait on the bench")
	check(not ui.unit_widgets[a["uid"]].compact, "lane cards show their full face")
	# a challenge pulls the enemy into the lane opposite
	ui.attack_group = {a["uid"]: foe["uid"]}
	ui._refresh()
	check(ui.combat_pairs()[0]["b"] == foe["uid"] and ui.unit_widgets[foe["uid"]].size == ui.LANE_CARD, "a challenged enemy faces its attacker")
	# a declared attack and my planned block
	ui.attack_group = {}
	gm.players[0]["attack_token"] = false
	gm.players[1]["attack_token"] = true
	gm.players[1]["hand"] = []
	gm.priority = 1
	check(gm.apply({"type": "attack", "player": 1, "attackers": [{"attacker": foe["uid"]}]}), "enemy attacks")
	ui.blocks = {foe["uid"]: stay["uid"]}
	ui._refresh()
	pairs = ui.combat_pairs()
	check(pairs.size() == 1 and pairs[0]["a"] == foe["uid"] and pairs[0]["b"] == stay["uid"] and pairs[0]["side"] == 1, "my blocker faces the attacker")
	check(ui.unit_widgets[stay["uid"]].size == ui.LANE_CARD and ui.unit_widgets[a["uid"]].size == ui.BENCH_CARD, "the blocker is in the lane, the other on the bench")
	# many pairs still fit beside the bench
	var n = 6
	var w = ui.lane_card_size(n).x
	check(w * n + ui.LANE_GAP * (n - 1) <= ui._table_w() - ui.bench_width(ui.combat_pairs()), "six pairs fit")
	check(ui.bench_width([]) >= 110 and ui.bench_width([]) <= ui.BENCH_W, "the bench has a sensible width")
	# outside the scene tree a finished fight is not held in the lane
	ui.blocks = {}
	ui._refresh()
	check(gm.apply({"type": "block", "player": 0, "blocks": {}}), "no blocks")
	while gm.phase != "main" and gm.phase != "over":
		if not gm.apply({"type": "pass", "player": gm.priority}):
			break
	ui._refresh()
	check(ui.combat_pairs().is_empty() and ui.unit_widgets[a["uid"]].size == Vector2(112, 152), "after the fight everyone is back on the board")
	completed = true
