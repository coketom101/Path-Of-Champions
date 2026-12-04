extends "res://tests/suite.gd"
# Multi-target spells (card "targets", effect targets chosen2/chosen3/all_chosen), Capture (op capture) and
# champion spells (card field champion_spell_of).
const Validator = preload("res://src/content/validator.gd")

func _hand(game, p, id):
	game.players[p]["hand"].append(id)
	return game.players[p]["hand"].size() - 1

func _settle(game):
	# let a slow or fast spell on the stack resolve
	var guard = 0
	while not game.stack.is_empty() and guard < 6:
		game.apply({"type": "pass", "player": game.priority})
		guard += 1

func test_multi_target_spell_hits_each_pick():
	var game = make_game()
	var a = runner.put(game, 1, "base:recruit")
	var b = runner.put(game, 1, "base:recruit")
	var mine = runner.put(game, 0, "base:recruit")
	var i = _hand(game, 0, "base:forked_ember")
	var c = game.card("base:forked_ember")
	check(game.needs_target(c) and game.target_specs(c).size() == 2, "Forked Ember picks two targets")
	var plays = game.legal_actions(0).filter(func(x): return x["type"] == "play" and x["index"] == i)
	check(not plays.is_empty() and plays.all(func(x): return x["targets"].size() == 2 and x["targets"][0] != x["targets"][1]), "legal plays list pairs of different targets")
	check(not game.apply({"type": "play", "player": 0, "index": i, "targets": [a["uid"], a["uid"]]}), "the same unit twice is refused")
	check(not game.apply({"type": "play", "player": 0, "index": i, "targets": [a["uid"]]}), "too few targets are refused")
	check(game.apply({"type": "play", "player": 0, "index": i, "target": a["uid"], "targets": [a["uid"], b["uid"]]}), "two different units are accepted")
	_settle(game)
	check(game.find_unit(a["uid"]) == null and game.find_unit(b["uid"]) == null, "both picks took 2 damage and died")
	check(game.find_unit(mine["uid"]) != null, "the unit nobody picked is untouched")
	completed = true

func test_multi_target_needs_enough_targets():
	var game = make_game()
	runner.put(game, 1, "base:recruit")
	runner.put(game, 1, "base:recruit")
	var i = _hand(game, 0, "base:threefold_chill")
	check(game.why_not_playable(0, i).contains("no valid target"), "three picks need three different enemies")
	var third = runner.put(game, 1, "base:recruit")
	check(game.why_not_playable(0, i) == "", "with three enemies it can be played")
	var ids = game.board_ids(1)
	check(game.apply({"type": "play", "player": 0, "index": i, "target": ids[0], "targets": ids}), "Threefold Chill played on all three")
	_settle(game)
	check(game.players[1]["board"].all(func(u): return u["frozen"]), "all three are frostbitten")
	check(third["frozen"], "including the third pick")
	completed = true

func test_mixed_picks_and_spellshield():
	var game = make_game()
	var ally = runner.put(game, 0, "base:recruit")
	ally["health"] = 5
	var foe = runner.put(game, 1, "base:recruit")
	foe["health"] = 6
	foe["keywords"].append("spellshield")
	var i = _hand(game, 0, "base:rite_of_the_red_vow")
	check(game.target_options(0, game.card("base:rite_of_the_red_vow"), 0) == [ally["uid"]], "the first pick is an ally")
	check(game.target_options(0, game.card("base:rite_of_the_red_vow"), 1) == [foe["uid"]], "the second pick is an enemy")
	check(game.apply({"type": "play", "player": 0, "index": i, "target": ally["uid"], "targets": [ally["uid"], foe["uid"]]}), "Rite played")
	_settle(game)
	check(ally["damage"] == 1, "the ally took 1")
	check(foe["damage"] == 0 and not game.has_kw(foe, "spellshield"), "SpellShield stopped the enemy part only")
	completed = true

func test_capture_and_release():
	var game = make_game()
	var holder = runner.put(game, 0, "base:recruit")
	holder["health"] = 3
	var foe = runner.put(game, 1, "base:recruit")
	foe["power"] = 4
	var i = _hand(game, 0, "base:lantern_binding")
	check(game.apply({"type": "play", "player": 0, "index": i, "target": holder["uid"], "targets": [holder["uid"], foe["uid"]]}), "Lantern Binding played")
	_settle(game)
	check(game.find_unit(foe["uid"]) == null and holder["captured"].size() == 1, "the enemy is held inside the ally")
	check(game.players[0]["counters"].get("units_captured", 0) == 1, "captures are counted")
	var copy = game.clone()
	check(copy.players[0]["board"][0]["captured"].size() == 1, "a clone keeps what is captured")
	holder["doomed"] = true
	game._check_deaths()
	var back = game.find_unit(foe["uid"])
	check(back != null and back["owner"] == 1 and back["power"] == 4, "when the holder dies the enemy comes back as it was")
	# recall and obliterate release too; a full board loses it
	for how in ["recall", "obliterate"]:
		var g2 = make_game()
		var h = runner.put(g2, 0, "base:recruit")
		var f = runner.put(g2, 1, "base:recruit")
		g2.capture(h, f)
		g2.call(how, h)
		check(g2.find_unit(f["uid"]) != null, how + " frees the captured unit")
	var g3 = make_game()
	var h3 = runner.put(g3, 0, "base:recruit")
	var f3 = runner.put(g3, 1, "base:recruit")
	g3.capture(h3, f3)
	for n in range(Combat.MAX_BOARD):
		runner.put(g3, 1, "base:recruit")
	g3.obliterate(h3)
	check(g3.find_unit(f3["uid"]) == null, "with no room it is lost")
	completed = true

func test_capture_on_summon_unit():
	var game = make_game()
	var weak = runner.put(game, 1, "base:recruit")
	weak["power"] = 0
	var strong = runner.put(game, 1, "base:recruit")
	strong["power"] = 5
	var i = _hand(game, 0, "base:mire_gaoler")
	check(game.apply({"type": "play", "player": 0, "index": i}), "Mire Gaoler played")
	game._resolve_events()
	check(game.find_unit(weak["uid"]) == null and game.find_unit(strong["uid"]) != null, "it captures the weakest enemy")
	completed = true

func test_champion_spell_calls_its_champion():
	var game = make_game()
	var deck = game.players[0]["deck"]
	deck.insert(5, "base:veyra")
	var i = _hand(game, 0, "base:tempering_call")
	var ally = runner.put(game, 0, "base:recruit")
	# Tempering Call belongs to Orla: no Orla anywhere, so one is shuffled in
	var before = deck.size()
	check(game.apply({"type": "play", "player": 0, "index": i, "target": ally["uid"]}), "champion spell played")
	check(deck.size() == before + 1 and deck.has("base:orla"), "with no Orla anywhere, one is shuffled into the deck")
	check(game.fx.any(func(f): return f["t"] == "champion_call" and f["how"] == "shuffle"), "the UI hears about it")
	# Rite of the Red Vow: Veyra is in the deck, so she moves to the top
	runner.put(game, 1, "base:recruit")
	var j = _hand(game, 0, "base:rite_of_the_red_vow")
	game.priority = 0
	var foe = game.board_ids(1)[0]
	check(game.apply({"type": "play", "player": 0, "index": j, "target": ally["uid"], "targets": [ally["uid"], foe]}), "Rite played")
	check(deck[0] == "base:veyra" and deck.count("base:veyra") == 1, "Veyra moves to the top, no extra copy")
	# a champion already on the board is not copied again
	var g2 = make_game()
	runner.put(g2, 0, "base:orla")
	var k = _hand(g2, 0, "base:tempering_call")
	var size = g2.players[0]["deck"].size()
	g2.apply({"type": "play", "player": 0, "index": k, "target": g2.board_ids(0)[0]})
	check(g2.players[0]["deck"].size() == size, "Orla on the board: nothing is added")
	completed = true

func test_ai_plays_multi_target_spells():
	var game = make_game()
	var a = runner.put(game, 1, "base:recruit")
	var b = runner.put(game, 1, "base:recruit")
	runner.put(game, 0, "base:recruit")
	_hand(game, 0, "base:forked_ember")
	var ai = AIPlayer.new("control")
	var move = ai.choose(game, 0)
	check(move["type"] == "play" and move.get("targets", []).size() == 2, "the AI plays Forked Ember with two targets: " + str(move))
	check(move.get("targets", []).has(a["uid"]) and move.get("targets", []).has(b["uid"]), "and aims both at enemies")
	completed = true

func test_validation_of_new_fields():
	var v = Validator.new(db)
	var good = db.cards["base:lantern_binding"].duplicate(true)
	good["id"] = "x:bind"
	check(v.validate("cards", good).is_empty(), "Lantern Binding validates: " + str(v.validate("cards", good)))
	var bad = good.duplicate(true)
	bad["targets"] = ["ally_unit"]
	bad["effects"] = [{"op": "capture", "target": "chosen3", "holder": "chosen"}]
	bad["champion_spell_of"] = "base:recruit"
	var errs = v.validate("cards", bad)
	check(errs.any(func(e): return e.contains("2 or 3")), "one pick is not a multi-target list: " + str(errs))
	check(errs.any(func(e): return e.contains("chosen3")), "chosen3 needs three picks")
	check(errs.any(func(e): return e.contains("champion_spell_of")), "champion_spell_of must be a champion")
	var unit = db.cards["base:mire_gaoler"].duplicate(true)
	unit["id"] = "x:gaoler"
	unit["targets"] = ["enemy_unit", "enemy_unit"]
	check(v.validate("cards", unit).any(func(e): return e.contains("only spells")), "only spells pick targets")
	completed = true

func test_studio_edits_picks_and_champion_spells():
	var ui = runner.make_studio_ui("cs")
	ui.show_studio()
	var s = ui.studio
	s.on_new()
	s.working["type"] = "spell"
	s.commit()
	s.working["targets"] = ["ally_unit", "enemy_unit"]
	s.working["target"] = "ally_unit"
	s.working["effects"] = [{"op": "capture", "target": "chosen2", "holder": "chosen"}]
	s.working["champion_spell_of"] = "base:veyra"
	var drawn = ui.render_count
	s.commit()
	check(ui.render_count == drawn + 1, "the form draws the extra target pickers and the champion pick")
	check(s.model.validate_entry("cards", s.model.get_entry("cards", s.selected)).is_empty(), "a two-pick champion spell saves clean: " + str(s.model.validate_entry("cards", s.model.get_entry("cards", s.selected))))
	var d = {"target": "ally_unit"}
	s._set_spell_targets(d, ["ally_unit", "enemy_unit", "any_unit"])
	check(d["targets"].size() == 3 and d["target"] == "ally_unit", "three picks are stored in order")
	s._set_spell_targets(d, ["enemy_unit"])
	check(not d.has("targets") and d["target"] == "enemy_unit", "back to one pick drops the list")
	s.working["type"] = "unit"
	s.commit()
	check(not s.working.has("targets") and not s.working.has("champion_spell_of"), "a unit drops spell-only fields")
	completed = true

func test_battle_screen_picks_targets_in_turn():
	var ui = runner.make_studio_ui("picks")
	ui.start_game("base:enc_hours", 7)
	ui._on_confirm_mulligan()
	var gm = ui.game
	for p in range(2):
		gm.players[p]["board"].clear()
		gm.players[p]["landmarks"].clear()
	var ally = runner.put(gm, 0, "base:recruit")
	ally["health"] = 4
	var foe = runner.put(gm, 1, "base:recruit")
	gm.phase = "main"
	gm.stack.clear()
	gm.priority = 0
	gm.players[0]["mana"] = 10
	gm.players[0]["hand"] = ["base:lantern_binding"]
	ui._refresh()
	ui._on_hand(0)
	check(ui.selected_hand == 0 and ui._prompt().contains("target 1 of 2"), "the prompt asks for the first of two targets")
	check(ui._is_target(ally["uid"]) and not ui._is_target(foe["uid"]), "first pick: allies only")
	check(ui.play_preview(0, ally["uid"]).is_empty(), "no outcome preview until the last pick")
	ui._on_unit(ally["uid"], 0)
	check(ui.picked_targets == [ally["uid"]] and ui._prompt().contains("target 2 of 2"), "first target kept, asking for the second")
	check(ui._unit_mark(ally, 0) == "selected" and ui._is_target(foe["uid"]) and not ui._is_target(ally["uid"]), "second pick: the enemy")
	var preview = ui.play_preview(0, foe["uid"])
	var mark = preview.get("units", {}).get(foe["uid"], {})
	check(mark.get("gone", false) and mark.get("captured", false), "aiming the last pick previews the outcome (the enemy is captured): " + str(preview))
	check(ui.aim.marks_for(mark)[0][1] == "Captured", "and the icon says Captured")
	ui._on_unit(foe["uid"], 1)
	check(ui.picked_targets.is_empty() and ui.selected_hand == -1, "the spell is played once both are chosen")
	gm.apply({"type": "pass", "player": 1})
	check(gm.find_unit(foe["uid"]) == null and ally.get("captured", []).size() == 1, "and the ally captured the enemy")
	completed = true
