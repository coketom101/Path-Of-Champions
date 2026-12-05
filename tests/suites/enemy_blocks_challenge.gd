extends "res://tests/suite.gd"
# Thomas's 0.35 playtest: "the enemy does not block" and "no way to pick who my Challenger challenges".
# - Easy AI: a slip on defence is a sloppy block (only blocks its blocker survives), never a free hit.
# - With Auto pass on, an enemy block holds the fight in the lanes for a beat before it resolves (main.block_pause_due).
# - Challenger: dropping or tapping a Challenger into the attack keeps it picked so the next tap on an enemy
#   challenges it; enemies glow while you drag it; the open place across from it picks it again.

func _attack_setup(seed_value):
	var gm = Combat.new(db, seed_value)
	gm.setup({"player": {"deck": "base:starter_kael", "nexus": 20}, "enemy": {"deck": "base:starter_kael", "nexus": 20}})
	for p in range(2):
		gm.players[p]["mulligan_done"] = true
		gm.players[p]["board"].clear()
		gm.players[p]["landmarks"].clear()
		gm.players[p]["hand"] = []
		gm.players[p]["mana"] = 0
		gm.players[p]["spell_mana"] = 0
	gm.phase = "main"
	gm.stack.clear()
	gm.priority = 0
	gm.players[0]["attack_token"] = true
	gm.players[1]["attack_token"] = false
	return gm

# Easy AI blocks with a blocker that survives, also on the decisions where it slips.
func test_easy_ai_blocks_even_when_it_slips():
	var ai = AIPlayer.new("midrange", "easy")
	var slipped = 0
	var kept = 0
	for pad in range(6):
		var gm = _attack_setup(40 + pad)
		var att = runner.put(gm, 0, "base:recruit")      # 2|1
		var wall = runner.put(gm, 1, "base:colossus")    # 7|8: blocks and survives
		for i in range(pad):
			gm.history.append({"type": "pad"})            # moves the deterministic slip around
		check(gm.apply({"type": "attack", "player": 0, "attackers": [{"attacker": att["uid"]}]}), "attack declared")
		var act = ai.choose(gm, 1)
		if ai._slip(gm, 3):
			slipped += 1
		check(act["type"] == "block" and act["blocks"].get(att["uid"], -1) == wall["uid"],
			"Easy AI blocks a small attacker with a big unit (pad %d): %s" % [pad, str(act)])
		if act["type"] == "block" and not act["blocks"].is_empty():
			kept += 1
	check(slipped > 0, "some of these decisions were slips")
	check(kept == 6, "and it still blocked every time")
	completed = true

# A slip is still sloppier than a normal decision: it does not trade its blocker away.
func test_easy_slip_blocks_only_safely():
	var ai = AIPlayer.new("midrange", "easy")
	var tested = false
	for pad in range(6):
		var gm = _attack_setup(70 + pad)
		var att = runner.put(gm, 0, "base:duelist")      # 3|2
		var trade = runner.put(gm, 1, "base:duelist")    # trades with it
		for i in range(pad):
			gm.history.append({"type": "pad"})
		check(gm.apply({"type": "attack", "player": 0, "attackers": [{"attacker": att["uid"]}]}), "attack declared")
		if not ai._slip(gm, 3):
			continue
		tested = true
		var act = ai.choose(gm, 1)
		check(act["type"] == "block" and act["blocks"].is_empty(), "a slip does not trade its unit away: " + str(act))
		check(ai._block_plan(gm, 1, "safe").is_empty() and not ai._block_plan(gm, 1, "trade").is_empty(), "only a trade was on offer")
	check(tested, "a slip decision was found")
	completed = true

# Across many adventure-like fights the Easy and Normal AI block most attacks they can block safely.
func test_ai_blocks_safe_blocks_in_real_fights():
	for level in ["easy", "normal"]:
		var chances = 0
		var blocked = 0
		for i in range(8):
			var gm = Combat.new(db, 500 + i)
			gm.setup({"player": {"deck": "base:starter_kael"}, "enemy": {"deck": "base:starter_veyra"}})
			var bots = [AIPlayer.new("midrange", "normal"), AIPlayer.new("midrange", level)]
			var steps = 0
			while gm.phase != "over" and gm.error == "" and steps < 2000:
				steps += 1
				var p = gm.priority
				if gm.phase == "mulligan":
					p = 0 if not gm.players[0]["mulligan_done"] else 1
				var act = bots[p].choose(gm, p)
				if p == 1 and gm.phase == "block" and gm.stack.is_empty() and gm.attacking_player == 0 and not bots[1]._block_plan(gm, 1, "safe").is_empty():
					chances += 1
					if act["type"] != "block" or not act["blocks"].is_empty():
						blocked += 1
				if not gm.apply(act):
					break
		check(chances >= 5, "%s: enough safe-block chances (%d)" % [level, chances])
		check(blocked * 10 >= chances * 8, "%s AI takes at least 80%% of its safe blocks: %d of %d" % [level, blocked, chances])
	completed = true

func _ui_fight(name):
	var ui = runner.make_studio_ui(name)
	ui.start_game("base:enc_hours", 7)
	ui._on_confirm_mulligan()
	var gm = ui.game
	for p in range(2):
		gm.players[p]["board"].clear()
		gm.players[p]["landmarks"].clear()
		gm.players[p]["hand"] = []
	gm.phase = "main"
	gm.stack.clear()
	gm.priority = 0
	gm.players[0]["attack_token"] = true
	gm.players[1]["attack_token"] = false
	return ui

# With Auto pass on, a block by the enemy is shown before the fight resolves.
func test_enemy_block_is_shown_before_the_fight():
	var ui = _ui_fight("blockpause")
	var gm = ui.game
	var att = runner.put(gm, 0, "base:recruit")
	var wall = runner.put(gm, 1, "base:colossus")
	ui._refresh()
	check(gm.apply({"type": "attack", "player": 0, "attackers": [{"attacker": att["uid"]}]}), "I attack")
	check(not ui.block_pause_due(), "no pause before the enemy has blocked")
	check(gm.apply({"type": "block", "player": 1, "blocks": {att["uid"]: wall["uid"]}}), "the enemy blocks")
	check(gm.phase == "combat_response" and gm.priority == 0, "the fight waits on me")
	check(ui.block_pause_due(), "an enemy block is held on screen first")
	ui._refresh()
	var pairs = ui.combat_pairs()
	check(pairs.size() == 1 and pairs[0]["b"] == wall["uid"] and ui.lane_rows[1].is_ancestor_of(ui.unit_widgets[wall["uid"]]),
		"the blocker stands in the enemy lane across from my attacker")
	ui.block_pause_step = gm.history.size()
	check(not ui.block_pause_due(), "only once per block")
	ui.block_pause_step = -1
	ui.profile["settings"]["effects"] = "off"
	check(not ui.block_pause_due(), "no pause with effects off")
	ui.profile["settings"]["effects"] = "full"
	# outside the scene tree (tests, tools) nothing waits: Auto pass resolves the fight at once
	ui._advance()
	check(gm.phase == "main" and gm.find_unit(att["uid"]) == null, "the fight resolved: the blocker killed my attacker")
	# no block, no pause
	gm.players[0]["attack_token"] = true
	gm.priority = 0
	var att2 = runner.put(gm, 0, "base:recruit")
	check(gm.apply({"type": "attack", "player": 0, "attackers": [{"attacker": att2["uid"]}]}), "I attack again")
	check(gm.apply({"type": "block", "player": 1, "blocks": {}}), "the enemy lets it through")
	check(not ui.block_pause_due(), "nothing to show without a block")
	completed = true

# Drag a Challenger into the lane, then tap the enemy it challenges.
func test_drag_then_tap_to_challenge():
	var ui = _ui_fight("challenge_drag")
	var gm = ui.game
	var duel = runner.put(gm, 0, "base:duelist")
	var plain = runner.put(gm, 0, "base:recruit")
	var foe = runner.put(gm, 1, "base:recruit")
	var foe2 = runner.put(gm, 1, "base:recruit")
	var giant = runner.put(gm, 1, "base:colossus")
	giant["keywords"].append("titanic")
	ui._refresh()
	check(ui.challenge_targets(duel["uid"]) == [foe["uid"], foe2["uid"]], "a Challenger can pull every enemy but a Titanic one")
	check(ui.challenge_targets(plain["uid"]).is_empty(), "a plain unit can pull nobody")
	check(ui.drop_zone_text(duel["uid"]).contains("CHALLENGE"), "dragging a Challenger says it can be dropped on an enemy")
	check(not ui.drop_zone_text(plain["uid"]).contains("CHALLENGE"), "a plain unit's drop zone does not")
	# the enemies it can challenge glow while it is dragged
	ui._show_drop_zone(duel["uid"])
	check(ui.unit_widgets[foe["uid"]].has_node("ChallengeGlow") and not ui.unit_widgets[giant["uid"]].has_node("ChallengeGlow"),
		"the enemies it can challenge glow, the Titanic one does not")
	# dropped in the lane (not on an enemy): it attacks and stays picked
	ui.drop_unit_on(duel["uid"], true, -1, -1)
	check(ui.attack_group.get(duel["uid"], -2) == -1 and ui.selected_unit == duel["uid"], "dropped in the lane: it attacks and stays picked")
	check(ui.message.contains("challenge"), "the prompt asks who it challenges: " + ui.message)
	check(ui._unit_mark(foe, ui.FOE) == "target" and ui._unit_mark(giant, ui.FOE) != "target", "the enemies it can challenge are marked")
	check(not ui.aim_source().is_empty(), "the targeting arrow starts from it")
	ui._on_unit(foe["uid"], ui.FOE)
	check(ui.attack_group[duel["uid"]] == foe["uid"] and ui.selected_unit == -1, "a tap on an enemy challenges it")
	check(ui.combat_pairs()[0]["b"] == foe["uid"] and ui.lane_rows[1].is_ancestor_of(ui.unit_widgets[foe["uid"]]), "the challenged enemy faces it in the lane")
	# change the pick: tap the attacker (picks it again), then the other enemy
	ui._on_unit(duel["uid"], ui.ME)
	check(ui.attack_group.has(duel["uid"]) and ui.selected_unit == duel["uid"], "tapping the attacker picks it again (it stays in the attack)")
	ui._on_unit(foe2["uid"], ui.FOE)
	check(ui.attack_group[duel["uid"]] == foe2["uid"], "and the next tap moves the challenge")
	# tapping the challenged enemy again lets it go
	ui._on_unit(duel["uid"], ui.ME)
	ui._on_unit(foe2["uid"], ui.FOE)
	check(ui.attack_group[duel["uid"]] == -1, "tapping the challenged enemy again lets it go")
	# tapping the picked attacker takes it out of the attack
	check(ui.selected_unit == duel["uid"], "the attacker is still picked")
	ui._on_unit(duel["uid"], ui.ME)
	check(not ui.attack_group.has(duel["uid"]), "tapping the picked attacker takes it out")
	# a plain unit is not kept picked: a second tap takes it out as before
	ui.drop_unit_on(plain["uid"], true, -1, -1)
	check(ui.attack_group.get(plain["uid"], -2) == -1 and ui.selected_unit == -1, "a plain unit dropped in the lane is not picked")
	ui._on_unit(plain["uid"], ui.ME)
	check(not ui.attack_group.has(plain["uid"]), "a tap takes it out")
	completed = true

# Tap-only: tap the Challenger, tap the enemy, then ATTACK sends the challenge to the engine.
func test_tap_to_challenge_and_attack():
	var ui = _ui_fight("challenge_tap")
	var gm = ui.game
	var duel = runner.put(gm, 0, "base:duelist")
	var foe = runner.put(gm, 1, "base:recruit")
	ui._refresh()
	ui._on_unit(duel["uid"], ui.ME)
	check(ui.attack_group.get(duel["uid"], -2) == -1 and ui.selected_unit == duel["uid"] and ui.message.contains("challenge"), "first tap: it attacks and asks who it challenges")
	# the open place across from it says so and picks it
	ui.selected_unit = -1
	ui._refresh()
	var slot = ui.lane_rows[1].get_node_or_null("ChallengeSlot")
	check(slot != null, "the open place across from a Challenger offers a challenge")
	check(ui.pick_challenger(duel["uid"]) and ui.selected_unit == duel["uid"], "it picks the Challenger")
	ui._on_unit(foe["uid"], ui.FOE)
	check(ui.attack_group[duel["uid"]] == foe["uid"], "challenge chosen")
	ui._on_attack()
	var sent = gm.history.filter(func(a): return a.get("type", "") == "attack" and a.get("player", -1) == 0)
	check(sent.size() == 1 and sent[0]["attackers"][0].get("challenge", -1) == foe["uid"], "ATTACK sends the challenge: " + str(sent))
	check(gm.log_lines.any(func(l): return str(l).contains("Recruit")), "and the fight is logged")
	check(gm.find_unit(foe["uid"]) == null, "the challenged enemy was pulled in and died")
	completed = true

# Vulnerable enemies can be pulled by any attacker.
func test_vulnerable_enemy_can_be_picked_by_any_attacker():
	var ui = _ui_fight("challenge_vuln")
	var gm = ui.game
	var plain = runner.put(gm, 0, "base:recruit")
	var weak = runner.put(gm, 1, "base:recruit")
	weak["keywords"].append("vulnerable")
	runner.put(gm, 1, "base:recruit")
	ui._refresh()
	check(ui.challenge_targets(plain["uid"]) == [weak["uid"]], "only the Vulnerable enemy can be pulled")
	ui.drop_unit_on(plain["uid"], true, -1, -1)
	check(ui.selected_unit == plain["uid"], "so the unit stays picked to choose it")
	ui._on_unit(weak["uid"], ui.FOE)
	check(ui.attack_group[plain["uid"]] == weak["uid"], "the Vulnerable enemy is pulled in")
	completed = true
