extends "res://tests/suite.gd"
# Battle lanes: units wait in the back rows; attackers and blockers step into the two lanes and face each other
# across the centre line (main.combat_pairs, _fill_board, _fill_lane).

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
	check(ui.unit_widgets[a["uid"]].size == ui.BOARD_CARD, "units on the board at normal size")
	check(ui.board_rows[0].is_ancestor_of(ui.unit_widgets[a["uid"]]) and ui.board_rows[1].is_ancestor_of(ui.unit_widgets[foe["uid"]]), "everyone waits in the back rows")
	# lining up an attack
	ui.attack_group = {a["uid"]: -1}
	ui._refresh()
	var pairs = ui.combat_pairs()
	check(pairs.size() == 1 and pairs[0]["a"] == a["uid"] and pairs[0]["b"] == -1 and pairs[0]["side"] == 0, "the planned attacker is in the lane")
	check(ui.lane_rows[0].is_ancestor_of(ui.unit_widgets[a["uid"]]) and ui.lane_card_size(1) == ui.LANE_CARD, "it stands in my lane")
	check(ui.board_rows[0].is_ancestor_of(ui.unit_widgets[stay["uid"]]) and ui.board_rows[1].is_ancestor_of(ui.unit_widgets[foe["uid"]]), "the rest wait in the back rows")
	check(ui.unit_widgets[a["uid"]].compact, "lane cards use the full-art face")
	# a challenge pulls the enemy into the lane opposite
	ui.attack_group = {a["uid"]: foe["uid"]}
	ui._refresh()
	check(ui.combat_pairs()[0]["b"] == foe["uid"] and ui.lane_rows[1].is_ancestor_of(ui.unit_widgets[foe["uid"]]), "a challenged enemy faces its attacker")
	var ra = ui.unit_widgets[a["uid"]].get_global_rect()
	var rf = ui.unit_widgets[foe["uid"]].get_global_rect()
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
	check(ui.lane_rows[0].is_ancestor_of(ui.unit_widgets[stay["uid"]]) and ui.board_rows[0].is_ancestor_of(ui.unit_widgets[a["uid"]]), "the blocker is in my lane, the other in the back row")
	# many pairs still fit beside the bench
	var n = 6
	var w = ui.lane_card_size(n).x
	check(w * n + ui.LANE_GAP * (n - 1) <= ui._table_w(), "six pairs fit across the table")
	check(ui.board_card_size(4) == ui.BOARD_CARD and ui.board_card_size(9).x * 9 + 4 * 8 <= ui._table_w(), "a full back row shrinks to fit")
	# outside the scene tree a finished fight is not held in the lane
	ui.blocks = {}
	ui._refresh()
	check(gm.apply({"type": "block", "player": 0, "blocks": {}}), "no blocks")
	while gm.phase != "main" and gm.phase != "over":
		if not gm.apply({"type": "pass", "player": gm.priority}):
			break
	ui._refresh()
	check(ui.combat_pairs().is_empty() and ui.unit_widgets[a["uid"]].size == ui.BOARD_CARD and ui.board_rows[0].is_ancestor_of(ui.unit_widgets[a["uid"]]), "after the fight everyone is back in the back rows")
	completed = true

# The table's bands line up with the side columns: the round dial and both Nexus orbs sit on the centre line.
func test_table_bands():
	var ui = runner.make_studio_ui("bands")
	ui.start_game("base:enc_hours", 7)
	ui._on_confirm_mulligan()
	check(ui.CENTRE_Y == ui.ENEMY_HAND_H + ui.BACK_H + ui.BAND_GAP + ui.LANE_H + 1, "the centre line sits between the lanes")
	check(ui.TABLE_H + 34 + 4 + 90 <= 800, "the four bands leave room for the hand at the bottom")
	check(ui.token_widgets[0] != null and ui.token_widgets[1] != null, "each side shows its attack-token moon")
	check(ui.token_widgets[0].value == (1 if ui.game.players[0]["attack_token"] else 0), "the moon shows who holds the token")
	check(ui.mana_widgets[0] != null and ui.mana_widgets[1] != null, "each side shows its mana beside the dial")
	check(ui.prompt_label != null and ui.prompt_label.text == ui._prompt(), "the prompt sits under the dial")
	completed = true

# Dragging your units into the lanes: attack, challenge, take back, block and unblock.
func test_drag_units_into_lane():
	var ui = runner.make_studio_ui("drag")
	ui.start_game("base:enc_hours", 7)
	ui._on_confirm_mulligan()
	var gm = ui.game
	for p in range(2):
		gm.players[p]["board"].clear()
		gm.players[p]["landmarks"].clear()
	var a = runner.put(gm, 0, "base:recruit")
	var b = runner.put(gm, 0, "base:recruit")
	var foe = runner.put(gm, 1, "base:recruit")
	gm.phase = "main"
	gm.stack.clear()
	gm.priority = 0
	gm.players[0]["attack_token"] = true
	ui._refresh()
	check(ui._unit_draggable(a["uid"]), "with the attack token my units can be dragged")
	ui.drop_unit_on(a["uid"], true, -1, -1)
	check(ui.attack_group.has(a["uid"]) and ui.attack_group[a["uid"]] == -1, "dropped in the lane: it attacks")
	check(ui.lane_rows[0].is_ancestor_of(ui.unit_widgets[a["uid"]]), "and it stands in my lane")
	check(ui._primary()[0] == "ATTACK 1", "the dial offers the attack")
	ui.drop_unit_on(a["uid"], false, -1, -1)
	check(not ui.attack_group.has(a["uid"]), "dragged back down: it stays home")
	# a plain unit dropped on an enemy attacks but cannot challenge it
	ui.drop_unit_on(b["uid"], true, foe["uid"], -1)
	check(ui.attack_group.get(b["uid"], -2) == -1 and ui.message.contains("Challenger"), "no Challenger: attacks, no challenge")
	ui.attack_group = {}
	ui.message = ""
	# a Challenger dropped on an enemy challenges it
	var duel = runner.put(gm, 0, "base:duelist")
	ui._refresh()
	ui.drop_unit_on(duel["uid"], true, foe["uid"], -1)
	check(ui.attack_group.get(duel["uid"], -2) == foe["uid"], "a Challenger dropped on an enemy challenges it")
	ui.attack_group = {}
	ui.message = ""
	gm.players[0]["board"].erase(duel)
	# blocking: the enemy attacks, I drag a unit into the attacker's column
	gm.players[0]["attack_token"] = false
	gm.players[1]["attack_token"] = true
	gm.players[1]["hand"] = []
	gm.priority = 1
	check(gm.apply({"type": "attack", "player": 1, "attackers": [{"attacker": foe["uid"]}]}), "enemy attacks")
	ui._refresh()
	check(ui._defending() and ui._unit_draggable(b["uid"]), "while blocking my units can be dragged")
	ui.drop_unit_on(b["uid"], true, -1, foe["uid"])
	check(ui.blocks.get(foe["uid"], -1) == b["uid"], "dropped across from the attacker: it blocks")
	check(ui.lane_rows[0].is_ancestor_of(ui.unit_widgets[b["uid"]]), "the blocker stands in my lane")
	ui.drop_unit_on(a["uid"], true, -1, foe["uid"])
	check(ui.blocks.get(foe["uid"], -1) == a["uid"], "another unit dropped there takes over the block")
	ui.drop_unit_on(a["uid"], false, -1, -1)
	check(ui.blocks.is_empty(), "dragged back down: no block")
	check(ui._attacker_at(Vector2(-5000, -5000)) == -1 and ui._unit_at(Vector2(-5000, -5000), 1) == -1, "nothing is under a point off the table")
	completed = true
