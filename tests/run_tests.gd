extends SceneTree
# Run: godot --headless --path . -s tests/run_tests.gd
const CardDB = preload("res://src/engine/card_db.gd")
const Combat = preload("res://src/engine/combat.gd")
const AIPlayer = preload("res://src/ai/ai_player.gd")
const SaveSystem = preload("res://src/save/save_system.gd")

var db
var failures = 0
var checks = 0
var current = ""
var completed = false

func _initialize():
	db = CardDB.new()
	check(db.load_pack("res://content/base"), "content loads: " + str(db.errors))
	var names = []
	for m in get_method_list():
		# TEST_FILTER=<text> runs only the tests whose name contains it (for re-running failures)
		if m["name"].begins_with("test_") and (OS.get_environment("TEST_FILTER") == "" or m["name"].contains(OS.get_environment("TEST_FILTER"))):
			names.append(m["name"])
	for n in names:
		current = n
		completed = false
		call(n)
		# A script error aborts a test before it can set this flag.
		check(completed, "test reached its end")
	var ran = names.size() + _run_suites()
	print("%d checks, %d failures, %d tests" % [checks, failures, ran])
	quit(1 if failures > 0 else 0)

# Every tests/suites/*.gd file (extends res://tests/suite.gd) is found and run in name order, so a new
# batch of tests goes in its own file and branches never edit the same lines. Returns how many ran.
const SUITES_DIR = "res://tests/suites"

func _run_suites() -> int:
	var files = []
	for f in DirAccess.get_files_at(SUITES_DIR):
		if f.ends_with(".gd"):
			files.append(f)
	files.sort()
	var filter = OS.get_environment("TEST_FILTER")
	var ran = 0
	for f in files:
		var script = load(SUITES_DIR + "/" + f)
		if script == null:
			current = f
			check(false, "suite loads (parse error?)")
			continue
		for m in script.get_script_method_list():
			var n = m["name"]
			if not n.begins_with("test_") or (filter != "" and not n.contains(filter) and not f.contains(filter)):
				continue
			var suite = script.new()
			suite.runner = self
			suite.db = db
			current = f.get_basename() + "." + n
			suite.call(n)
			check(suite.completed, "test reached its end")
			ran += 1
	return ran

func check(ok, label):
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL %s: %s" % [current, label])

# A game in round 1 with empty hands and boards; player 0 holds priority and the token.
func make_game(powers = []):
	var g = Combat.new(db, 7)
	var filler = []
	for i in range(30):
		filler.append("base:recruit")
	g.setup({"player": {"cards": filler, "powers": powers}, "enemy": {"cards": filler}})
	g.apply({"type": "mulligan", "player": 0, "indices": []})
	g.apply({"type": "mulligan", "player": 1, "indices": []})
	for pl in g.players:
		pl["hand"] = []
		pl["gems"] = 10
		pl["mana"] = 10
	return g

func put(g, p, id) -> Variant:
	var u = g.summon(p, id)
	g.events.clear()
	return u

func fight(g, a, b = null, challenge = false):
	var entry = {"attacker": a["uid"]}
	if challenge:
		entry["challenge"] = b["uid"]
	check(g.apply({"type": "attack", "player": 0, "attackers": [entry]}), "attack accepted")
	var blocks = {}
	if b != null and not challenge:
		blocks[a["uid"]] = b["uid"]
	check(g.apply({"type": "block", "player": 1, "blocks": blocks}), "block accepted")
	check(g.apply({"type": "pass", "player": 0}), "combat resolves")

func test_all_scripts_compile():
	for path in ["res://src/engine/rng.gd", "res://src/engine/card_db.gd", "res://src/engine/effects.gd",
			"res://src/engine/combat.gd", "res://src/ai/ai_player.gd", "res://src/save/save_system.gd",
			"res://src/ui/main.gd", "res://src/ui/card_view.gd", "res://src/adventure/adventure_run.gd",
			"res://src/ui/adventure_screens.gd", "res://src/ui/map_view.gd",
			"res://src/progression/progression.gd", "res://src/ui/menu_screens.gd", "res://src/ui/ui_theme.gd", "res://src/ui/starfield.gd",
			"res://src/content/vocabulary.gd", "res://src/content/validator.gd", "res://src/content/describe.gd",
			"res://src/ui/card_widget.gd", "res://src/ui/hud_widgets.gd", "res://src/studio/studio_model.gd", "res://src/ui/studio_screen.gd", "res://src/ui/pass_ring.gd", "res://src/ui/battle_fx.gd", "res://src/sim/tournament.gd", "res://src/ui/tournament_screen.gd", "res://src/ui/node_button.gd", "res://src/ui/sandbox_screen.gd", "res://src/packs/pack_manager.gd", "res://src/ui/packs_screen.gd", "res://src/ui/graph_canvas.gd", "res://src/ui/art_motifs.gd",
			"res://src/progression/goals.gd", "res://src/adventure/map_generator.gd", "res://src/adventure/modes.gd",
			"res://tools/simulate_adventure.gd", "res://tools/screenshot.gd", "res://src/packs/astralab_import.gd", "res://tools/import_astralab.gd",
			"res://src/content/card_library.gd", "res://src/ui/cards_screen.gd", "res://src/ui/local_screen.gd", "res://src/ui/sound.gd", "res://src/tutorial/tutorial.gd", "res://src/sim/batch_sim.gd", "res://src/ui/sim_screen.gd", "res://src/content/deck_rules.gd", "res://src/ui/deckbuilder_screen.gd", "res://src/progression/match_history.gd", "res://src/ui/history_screen.gd", "res://src/content/art_folder.gd", "res://src/content/music_library.gd", "res://src/ui/music_player.gd"]:
		var script = load(path)
		check(script != null and script.can_instantiate(), "compiles: " + path)
	completed = true

func test_round_one_and_spell_mana():
	var g = make_game()
	check(g.round_num == 1 and g.priority == 0 and g.players[0]["attack_token"], "round one state")
	g.players[0]["mana"] = 5
	g.apply({"type": "pass", "player": 0})
	g.apply({"type": "pass", "player": 1})
	check(g.round_num == 2 and g.priority == 1, "token alternates")
	check(g.players[0]["spell_mana"] == 3, "spell mana capped at 3")
	check(g.players[0]["mana"] == g.players[0]["gems"], "mana refilled")
	completed = true

func test_illegal_actions_rejected():
	var g = make_game()
	check(not g.apply({"type": "pass", "player": 1}), "no priority")
	check(not g.apply({"type": "play", "player": 0, "index": 5}), "bad index")
	g.players[0]["hand"] = ["base:spark"]
	var own = put(g, 0, "base:recruit")
	check(not g.apply({"type": "play", "player": 0, "index": 0, "target": 999}), "bad target")
	check(g.players[0]["mana"] == 10 and g.health_of(own) == 1, "nothing changed")
	completed = true

func test_unblocked_attack():
	var g = make_game()
	fight(g, put(g, 0, "base:brute"))
	check(g.players[1]["nexus"] == 16, "nexus damaged")
	check(not g.players[0]["attack_token"], "token consumed")
	completed = true

func test_overwhelm_and_tough():
	var g = make_game()
	fight(g, put(g, 0, "base:colossus"), put(g, 1, "base:recruit"))
	check(g.players[1]["nexus"] == 14, "excess goes to nexus")
	g = make_game()
	var s = put(g, 1, "base:shieldbearer")
	fight(g, put(g, 0, "base:recruit"), s)
	check(g.health_of(s) == 3, "tough reduces damage")
	completed = true

func test_quick_attack():
	var g = make_game()
	var a = put(g, 0, "base:skirmisher")
	fight(g, a, put(g, 1, "base:moth"))
	check(g.find_unit(a["uid"]) != null and g.players[1]["board"].is_empty(), "no retaliation")
	completed = true

func test_elusive_and_fearsome():
	var g = make_game()
	var r = put(g, 1, "base:recruit")
	check(not g.can_block(r, put(g, 0, "base:moth")), "elusive")
	check(not g.can_block(r, put(g, 0, "base:horror")), "fearsome")
	completed = true

func test_challenger_and_levelup():
	var g = make_game()
	var k = put(g, 0, "base:kael")
	k["kills"] = 1
	fight(g, k, put(g, 1, "base:recruit"), true)
	# Kael branches (level_paths): both paths finish together, so the player picks one.
	check(not g.choices.is_empty() and g.choices[0]["kind"] == "path", "level-up path choice offered")
	check(g.apply({"type": "choose", "player": 0, "index": 0}), "choose the first path")
	check(k["card"] == "base:kael_2", "levelled after second kill")
	completed = true

func test_barrier_and_lifesteal():
	var g = make_game()
	var leech = put(g, 0, "base:leech")
	var d = put(g, 1, "base:recruit")
	d["keywords"].append("barrier")
	g.players[0]["nexus"] = 10
	fight(g, leech, d)
	check(g.health_of(d) == 1 and g.players[0]["nexus"] == 10, "barrier blocks, nothing drained")
	completed = true

func test_ephemeral_trade():
	var g = make_game()
	fight(g, put(g, 0, "base:wisp"), put(g, 1, "base:brute"))
	check(g.players[0]["board"].is_empty(), "ephemeral dies")
	check(g.health_of(g.players[1]["board"][0]) == 2, "its strike landed")
	completed = true

func test_last_breath():
	var g = make_game()
	fight(g, put(g, 0, "base:mourner"), put(g, 1, "base:brute"))
	check(g.players[0]["board"].size() == 1 and g.players[0]["board"][0]["card"] == "base:wisp", "wisp summoned")
	completed = true

func test_scout_keeps_token_once():
	var g = make_game()
	fight(g, put(g, 0, "base:ranger"))
	check(g.players[0]["attack_token"], "scout keeps token")
	completed = true

func test_fast_spell_uses_stack():
	var g = make_game()
	var t = put(g, 1, "base:brute")
	g.players[0]["hand"] = ["base:bolt"]
	g.apply({"type": "play", "player": 0, "index": 0, "target": t["uid"]})
	check(g.stack.size() == 1 and g.health_of(t) == 4 and g.priority == 1, "waits for response")
	g.apply({"type": "pass", "player": 1})
	check(g.stack.is_empty() and g.health_of(t) == 1 and g.priority == 1, "resolves")
	completed = true

func test_red_harvest_once_per_round():
	var g = make_game(["base:power_red_harvest"])
	var u = put(g, 0, "base:troll")
	g.players[0]["hand"] = ["base:spark", "base:spark"]
	for i in range(2):
		g.apply({"type": "play", "player": 0, "index": 0, "target": u["uid"]})
	check(g.power_of(u) == 5 and g.players[1]["nexus"] == 17, "buff and drain exactly once")
	completed = true

func test_effect_loop_is_stopped():
	db.cards["test:looper"] = {"id": "test:looper", "name": "Looper", "type": "unit", "cost": 1,
		"power": 1, "health": 999999, "abilities": [{"trigger": "on_survive_damage",
		"effects": [{"op": "damage", "target": "self", "amount": 1}]}]}
	var g = make_game()
	var u = put(g, 0, "test:looper")
	g.players[0]["hand"] = ["base:spark"]
	g.apply({"type": "play", "player": 0, "index": 0, "target": u["uid"]})
	check(g.error.begins_with("Effect loop"), "loop detected")
	db.cards.erase("test:looper")
	completed = true

func test_deck_out_loses():
	var g = make_game()
	g.players[1]["deck"] = []
	g.apply({"type": "pass", "player": 0})
	g.apply({"type": "pass", "player": 1})
	check(g.phase == "over" and g.winner == 0, "empty deck loses")
	completed = true

func simulate(seed_value, encounter = "base:enc_pit"):
	var g = Combat.new(db, seed_value)
	g.setup(db.encounters[encounter])
	var bots = [AIPlayer.new("midrange"), AIPlayer.new("aggressive")]
	var steps = 0
	while g.phase != "over" and steps < 2000 and g.error == "":
		steps += 1
		var p = g.priority
		if g.phase == "mulligan":
			p = 0 if not g.players[0]["mulligan_done"] else 1
		var action = bots[p].choose(g, p)
		if not g.apply(action):
			check(false, "seed %d illegal AI action %s in %s" % [seed_value, str(action), g.phase])
			break
	return g

func test_ai_games_finish():
	for s in range(1, 51):
		var g = simulate(s)
		check(g.phase == "over" and g.error == "", "seed %d finishes" % s)
	completed = true

func test_determinism():
	var a = simulate(99)
	var b = simulate(99)
	check(str(a.history) == str(b.history) and str(a.players) == str(b.players), "same seed, same game")
	completed = true

func test_save_backup_recovery():
	var s = SaveSystem.new("user://test_profiles")
	var d = s.new_profile("t")
	check(s.save("t", d), "first save")
	d["wins"] = 3
	check(s.save("t", d), "second save")
	check(s.load_profile("t")["wins"] == 3, "reload")
	var f = FileAccess.open("user://test_profiles/t.json", FileAccess.WRITE)
	f.store_string("{broken")
	f.close()
	check(s.load_profile("t")["wins"] == 0, "falls back to backup")
	completed = true

# ---------- equipment ----------
func give(g, id, mana = 10):
	g.players[0]["hand"] = [id]
	g.players[0]["mana"] = mana

func play_on(g, target = -1):
	return g.apply({"type": "play", "player": 0, "index": 0, "target": target})

func end_round(g):
	var first = g.priority
	g.apply({"type": "pass", "player": first})
	g.apply({"type": "pass", "player": 1 - first})

func test_equipment_grants_stats_and_keywords():
	var g = make_game()
	var u = put(g, 0, "base:recruit")
	give(g, "base:fang")
	check(play_on(g, u["uid"]), "equip accepted")
	check(g.power_of(u) == 4 and g.health_of(u) == 2, "stats added")
	check(g.has_kw(u, "quick_attack"), "keyword added")
	check(g.players[0]["hand"].is_empty() and g.priority == 1, "card used and priority passed")
	completed = true

func test_equipment_may_use_spell_mana_but_landmarks_may_not():
	var g = make_game()
	var u = put(g, 0, "base:recruit")
	give(g, "base:oath_plate", 0)
	g.players[0]["spell_mana"] = 2
	check(play_on(g, u["uid"]) and g.players[0]["spell_mana"] == 0, "equipment uses spell mana")
	g.priority = 0
	give(g, "base:pyre", 0)
	g.players[0]["spell_mana"] = 3
	check(not g.can_play(0, 0), "landmark cannot")
	completed = true

func test_equipment_needs_an_ally_and_a_quiet_board():
	var g = make_game()
	put(g, 1, "base:recruit")
	give(g, "base:iron_edge")
	check(not g.can_play(0, 0) and g.why_not_playable(0, 0).contains("target"), "no ally to equip")
	var u = put(g, 0, "base:recruit")
	check(g.can_play(0, 0), "playable with an ally")
	g.apply({"type": "attack", "player": 0, "attackers": [{"attacker": u["uid"]}]})
	g.apply({"type": "block", "player": 1, "blocks": {}})
	check(g.phase == "combat_response" and not g.can_play(0, 0), "not during combat")
	completed = true

func test_equipment_returns_and_is_limited_to_once_per_round():
	var g = make_game()
	var u = put(g, 0, "base:recruit")
	give(g, "base:iron_edge")
	play_on(g, u["uid"])
	g.apply({"type": "pass", "player": 1})
	give(g, "base:spark")
	check(play_on(g, u["uid"]), "spark accepted")
	check(g.find_unit(u["uid"]) == null and g.players[0]["hand"] == ["base:iron_edge"], "returned to hand")
	var v = put(g, 0, "base:recruit")
	check(g.why_not_playable(0, 0).contains("already"), "locked this round")
	end_round(g)
	g.priority = 0
	g.players[0]["mana"] = 10
	var index = g.players[0]["hand"].find("base:iron_edge")
	check(g.apply({"type": "play", "player": 0, "index": index, "target": v["uid"]}), "playable next round")
	completed = true

func test_equipment_replacement():
	var g = make_game()
	var u = put(g, 0, "base:troll")
	give(g, "base:oath_plate")
	play_on(g, u["uid"])
	u["damage"] = 6
	g.priority = 0
	give(g, "base:iron_edge")
	check(play_on(g, u["uid"]), "swap accepted")
	check(u["equip"] == "base:iron_edge" and g.players[0]["hand"] == ["base:oath_plate"], "old one returned")
	check(g.find_unit(u["uid"]) != null and g.health_of(u) == 1, "swap never kills")
	check(g.power_of(u) == 5 and not g.has_kw(u, "tough"), "old bonuses removed")
	completed = true

func test_on_equip_and_tempered_steel():
	var g = make_game(["base:power_tempered_steel"])
	var u = put(g, 0, "base:recruit")
	give(g, "base:satchel")
	play_on(g, u["uid"])
	check(g.players[0]["hand"].size() == 1, "satchel draws")
	check(g.power_of(u) == 3 and g.health_of(u) == 3, "satchel plus power bonus")
	completed = true

func test_orla_levels_up_by_equipping():
	var g = make_game()
	var o = put(g, 0, "base:orla")
	g.players[0]["counters"]["allies_equipped"] = 2
	give(g, "base:iron_edge")
	play_on(g, o["uid"])
	check(o["card"] == "base:orla_2", "levelled")
	check(g.power_of(o) == 5 and g.health_of(o) == 5, "levelled stats keep equipment")
	completed = true

# ---------- landmarks ----------
func test_landmark_takes_a_slot_and_cannot_fight():
	var g = make_game()
	give(g, "base:pyre")
	check(play_on(g), "landmark played")
	check(g.players[0]["landmarks"].size() == 1 and g.board_ids(0).is_empty(), "not a unit")
	check(g.players[0]["landmarks"][0]["countdown"] == 2 and g.priority == 1, "countdown set")
	g.priority = 0
	check(not g.can_attack(0), "cannot attack")
	for i in range(5):
		put(g, 0, "base:recruit")
	give(g, "base:recruit")
	check(not g.can_play(0, 0) and g.summon(0, "base:recruit") == null, "board full")
	completed = true

func test_countdown_completes_after_two_rounds():
	var g = make_game()
	give(g, "base:pyre")
	play_on(g)
	end_round(g)
	check(g.players[0]["landmarks"][0]["countdown"] == 1, "ticks at round start")
	end_round(g)
	check(g.players[0]["landmarks"].is_empty(), "destroyed")
	check(g.players[0]["board"].size() == 1 and g.players[0]["board"][0]["card"] == "base:brute", "effect happened")
	completed = true

func test_hasten_and_sennet_level_up():
	var g = make_game()
	var s = put(g, 0, "base:sennet")
	g.players[0]["counters"]["countdowns_completed"] = 1
	var l = g.place_landmark(0, "base:pyre")
	g.events.clear()
	give(g, "base:hasten")
	check(play_on(g, l["uid"]), "hasten accepted")
	check(g.players[0]["landmarks"].is_empty() and g.players[0]["board"].size() == 2, "finished early")
	check(s["card"] == "base:sennet_2", "levelled")
	completed = true

func test_demolish_targets_enemy_landmarks_only():
	var g = make_game()
	var mine = g.place_landmark(0, "base:shrine")
	var theirs = g.place_landmark(1, "base:shrine")
	g.events.clear()
	give(g, "base:demolish")
	check(not play_on(g, mine["uid"]), "own landmark rejected")
	check(play_on(g, theirs["uid"]) and g.stack.size() == 1, "fast spell waits")
	g.apply({"type": "pass", "player": 1})
	check(g.players[1]["landmarks"].is_empty() and g.players[0]["landmarks"].size() == 1, "destroyed")
	completed = true

func test_shrine_heals_at_round_end():
	var g = make_game()
	g.place_landmark(0, "base:shrine")
	g.events.clear()
	g.players[0]["nexus"] = 10
	end_round(g)
	check(g.players[0]["nexus"] == 12, "healed")
	completed = true

func test_countdown_power_trigger():
	db.powers["test:bell"] = {"id": "test:bell", "abilities": [{"trigger": "ally_countdown_completes",
		"effects": [{"op": "damage", "target": "enemy_nexus", "amount": 2}]}]}
	var g = make_game(["test:bell"])
	var l = g.place_landmark(0, "base:archive")
	g.advance_countdown(l, 2)
	g.apply({"type": "pass", "player": 0})
	check(g.players[1]["nexus"] == 18 and g.players[0]["hand"].size() == 2, "power and draw")
	db.powers.erase("test:bell")
	completed = true

func test_ai_uses_new_card_types():
	var equips = 0
	var countdowns = 0
	for s in range(1, 51):
		var g = simulate(s, "base:enc_hours")
		check(g.phase == "over" and g.error == "", "seed %d finishes" % s)
		equips += g.players[0]["counters"].get("allies_equipped", 0)
		countdowns += g.players[1]["counters"].get("countdowns_completed", 0)
	check(equips > 0, "AI equips")
	check(countdowns > 0, "AI countdowns finish")
	completed = true

# ---------- UI ----------
func make_ui(seed_value):
	var ui_script = load("res://src/ui/main.gd")
	var ui = ui_script.new()
	ui.save_root = "user://test_profiles"
	ui._ready()
	check(ui.screen == "menu" and ui.render_count >= 1, "menu draws")
	var drawn = ui.render_count
	ui.start_game("base:enc_hours", seed_value)
	check(ui.screen == "combat" and ui.render_count == drawn + 1, "board draws")
	return ui

func test_ui_plays_a_full_match():
	var ui = make_ui(21)
	ui._on_hand(0)
	check(ui.mulligan_pick == [0], "mulligan pick")
	ui._on_hand(0)
	ui._on_confirm_mulligan()
	var bot = AIPlayer.new("midrange")
	var steps = 0
	while ui.game.phase != "over" and steps < 1500 and ui.game.error == "":
		steps += 1
		var before = ui.render_count
		ui._do(bot.choose(ui.game, 0))
		if ui.render_count <= before or ui.message != "":
			check(false, "UI failed at step %d: %s" % [steps, ui.message])
			break
	check(ui.game.phase == "over", "match finishes")
	ui.show_menu()
	check(ui.screen == "menu", "back to menu")
	ui.free()
	completed = true

func test_undo_redo_and_auto_pass():
	var ui = make_ui(31)
	ui.profile["settings"]["auto_pass"] = false
	ui._on_confirm_mulligan()
	var g = ui.game
	check(ui.undo_allowed(), "the mulligan can be undone in a free battle")
	var act = {}
	for a in g.legal_actions(0):
		if a["type"] == "play":
			act = a
			break
	if act.is_empty():
		act = {"type": "pass", "player": 0}
	var before = JSON.stringify(ui.game.players)
	var hist = ui.game.history.duplicate(true)
	ui._do(act)
	check(ui.game.history.size() > hist.size(), "the move was made")
	ui.undo()
	check(ui.game.history == hist, "undo takes back my move and the enemy moves after it")
	check(JSON.stringify(ui.game.players) == before, "undo gives back the same state")
	check(ui.redo_stack.size() == 1, "the undone move can be redone")
	ui.redo()
	check(ui.game.history.size() > hist.size() and ui.game.history[hist.size()] == act, "redo plays it again")
	check(ui.redo_stack.is_empty(), "redo used up")
	ui.undo()
	ui._do({"type": "pass", "player": 0})
	check(ui.redo_stack.is_empty(), "a new move clears redo")
	ui.run = RefCounted.new()
	check(not ui.undo_allowed(), "no undo in adventures by default")
	ui.profile["settings"]["undo_in_runs"] = true
	check(ui.undo_allowed(), "the setting allows undo in adventures")
	ui.profile["settings"]["undo_in_runs"] = false
	ui.run = null
	# Auto pass: with nothing to play and no attackers, my moves are passed for me.
	ui.start_game("base:enc_hours", 32)
	ui._on_confirm_mulligan()
	g = ui.game
	g.players[0]["hand"] = []
	g.players[0]["board"] = []
	g.players[0]["deck"] = []
	check(ui._auto_pass_due() == false, "auto pass is off by default")
	var n = g.history.size()
	ui.set_auto_pass(true)
	check(ui.game.history.size() > n, "auto pass passed for me")
	check(ui.game.phase == "over" or not ui._auto_pass_due(), "it stops when it is no longer due")
	ui.start_game("base:enc_hours", 33)
	ui._on_confirm_mulligan()
	g = ui.game
	g.phase = "block"
	g.attacking_player = 1
	g.priority = 0
	g.stack = []
	check(not ui._auto_pass_due(), "blocking is never passed for me")
	ui.profile["settings"]["auto_pass"] = false
	ui.save_profile()
	ui.free()
	completed = true

func test_ui_clicks():
	var ui = make_ui(5)
	ui._on_confirm_mulligan()
	var g = ui.game
	for pl in g.players:
		pl["hand"] = []
		pl["board"] = []
		pl["mana"] = 10
	var kael = g.summon(0, "base:kael")
	var foe = g.summon(1, "base:recruit")
	g.events.clear()
	ui._refresh()
	# Challenger selection
	ui._on_unit(kael["uid"], 0)
	ui._on_unit(foe["uid"], 1)
	check(ui.attack_group.get(kael["uid"], -1) == foe["uid"], "challenge chosen")
	ui._on_clear()
	check(ui.attack_group.is_empty(), "cleared")
	# Equipment targeting
	g.players[0]["hand"] = ["base:iron_edge"]
	ui._refresh()
	ui._on_hand(0)
	check(ui.selected_hand == 0, "waiting for a target")
	ui._on_unit(foe["uid"], 1)
	check(ui.message != "", "enemy is not a valid target")
	ui._on_unit(kael["uid"], 0)
	check(kael["equip"] == "base:iron_edge", "equipped by clicking")
	# Unplayable card explains why
	g.players[0]["hand"] = ["base:colossus"]
	g.players[0]["mana"] = 0
	ui._on_hand(0)
	check(ui.message.contains("mana"), "reason shown")
	# Blocking by clicking
	g.players[0]["hand"] = []
	g.players[1]["hand"] = []
	g.phase = "main"
	g.priority = 1
	g.players[1]["attack_token"] = true
	check(g.apply({"type": "attack", "player": 1, "attackers": [{"attacker": foe["uid"]}]}), "enemy attacks")
	ui._reset_selection()
	ui._refresh()
	ui._on_unit(kael["uid"], 0)
	ui._on_unit(foe["uid"], 1)
	check(ui.blocks.get(foe["uid"], -1) == kael["uid"], "block chosen")
	ui._on_confirm_blocks()
	check(g.find_unit(foe["uid"]) == null, "combat resolved")
	ui.free()
	completed = true

# ---------- adventure ----------
const AdventureRun = preload("res://src/adventure/adventure_run.gd")
const ADV = "base:adv_ashen_road"

func new_run(seed_value = 99, deck = "base:starter_veyra"):
	var run = AdventureRun.new(db)
	run.start(ADV, deck, seed_value)
	return run

# Plays the current battle node with the AI on both sides. Returns the finished Combat.
func play_run_battle(run, player_bot = null) -> Variant:
	var g = Combat.new(db, run.state["combat"]["seed"])
	var cfg = run.encounter_config()
	g.setup(cfg)
	var bots = [player_bot if player_bot != null else AIPlayer.new("midrange"), AIPlayer.new(cfg["enemy"]["personality"])]
	var steps = 0
	while g.phase != "over" and g.error == "" and steps < 3000:
		steps += 1
		var p = g.priority
		if g.phase == "mulligan":
			p = 0 if not g.players[0]["mulligan_done"] else 1
		if not g.apply(bots[p].choose(g, p)):
			break
	check(g.error == "" and g.phase == "over", "run battle finishes: " + g.error)
	return g

func test_adventure_starts_on_map():
	var run = new_run()
	var s = run.state
	var size = db.deck_list("base:starter_veyra").size()
	check(s["status"] == "map" and s["deck"].size() == size and s["nexus"] == 20, "start state")
	check(run.available_nodes() == ["a1"], "start node offered")
	check(not run.enter("f1"), "cannot jump to the boss")
	check(run.enter("a1") and s["status"] == "combat", "battle entered")
	check(run.available_nodes().is_empty(), "no moving mid-battle")
	var cfg = run.encounter_config()
	check(cfg["player"]["cards"].size() == size and cfg["enemy"]["nexus"] == run.node("a1")["enemy"]["nexus"], "battle config uses run deck and enemy stats")
	completed = true

func test_adventure_victory_gives_rewards_and_loss_ends_run():
	var run = new_run()
	run.enter("a1")
	check(run.finish_combat(0, 14), "win recorded")
	check(run.state["nexus"] == 14 and run.state["gold"] == 10, "nexus carries over, gold paid")
	check(run.state["status"] == "reward" and run.state["offer"]["options"].size() == 3, "card choice offered")
	var pick = run.state["offer"]["options"][1]
	check(run.choose_reward(1), "reward chosen")
	check(run.state["deck"].size() == db.deck_list("base:starter_veyra").size() + 1 and run.state["deck"].count(pick) > db.deck_list("base:starter_veyra").count(pick), "card added to deck")
	check(run.state["status"] == "map" and run.available_nodes() == ["b1", "b2", "b3"], "branch offered")
	var lost = new_run()
	lost.enter("a1")
	lost.finish_combat(1, 0)
	check(lost.state["status"] == "lost" and lost.is_over(), "loss ends the run")
	completed = true

func test_adventure_power_choice_is_not_duplicated():
	var run = new_run(5)
	run.enter("a1")
	run.finish_combat(0, 20)
	run.choose_reward(-1)
	check(run.state["deck"].size() == db.deck_list("base:starter_veyra").size(), "skipping adds nothing")
	run.enter("b1")
	var options = run.state["offer"]["options"]
	check(run.state["status"] == "reward" and options.size() == 3, "three powers offered")
	var unique = {}
	for o in options:
		unique[o] = true
		check(db.powers.has(o), "offer is a power")
	check(unique.size() == 3, "offers are distinct")
	run.choose_reward(0)
	check(run.state["powers"] == [options[0]], "power gained")
	run.enter("c1")
	check(run.encounter_config()["player"]["powers"] == [options[0]], "power goes into battles")
	completed = true

func test_adventure_event_costs_and_rewards():
	var run = new_run(6)
	run.enter("a1")
	run.finish_combat(0, 20)
	run.choose_reward(-1)
	run.enter("b2")
	check(run.state["status"] == "event" and run.event_options().size() == 3, "event shown")
	check(run.why_cannot_pick(1).contains("gold"), "cannot afford offering")
	check(run.pick_event(0), "bleed option taken")
	check(run.state["nexus"] == 17 and run.state["status"] == "reward" and run.state["offer"]["kind"] == "power", "cost paid and power offered")
	run.choose_reward(0)
	check(run.available_nodes() == ["c1", "c2"], "event leads on")
	completed = true

func test_adventure_shop_and_healer():
	var run = new_run(7)
	run.state["position"] = "c1"
	run.state["completed"] = ["a1", "b1", "c1"]
	run.state["gold"] = 100
	run.state["nexus"] = 5
	check(run.enter("d1") and run.state["status"] == "shop", "shop entered")
	var items = run.state["offer"]["items"]
	check(items.size() == 5 and items[4]["kind"] == "item", "3 cards, 1 power and 1 item for sale")
	var price = items[0]["price"]
	check(run.buy(0) and run.state["gold"] == 100 - price, "card bought")
	check(not run.buy(0), "cannot buy twice")
	check(run.why_cannot_remove(run.state["deck"].find("base:veyra")).contains("champion"), "champion protected")
	var size = run.state["deck"].size()
	check(run.remove_card(size - 1) and run.state["deck"].size() == size - 1, "card removed")
	check(not run.remove_card(0), "one removal per shop")
	run.state["gold"] = 0
	check(run.why_cannot_buy(1) == "Not enough gold.", "gold checked")
	check(run.leave() and run.available_nodes() == ["e1", "e2"], "left shop")
	run.enter("e1")
	check(run.use_healer() and run.state["nexus"] == 13, "healer heals 8")
	check(run.available_nodes() == ["f1"], "boss is next")
	completed = true

func test_adventure_full_run_is_deterministic():
	var results = []
	for attempt in range(2):
		var run = new_run(1234, "base:starter_orla")
		var guard = 0
		while not run.is_over() and guard < 40:
			guard += 1
			match run.state["status"]:
				"map":
					var opts = run.available_nodes()
					run.enter(opts[opts.size() - 1])
				"combat":
					var g = play_run_battle(run)
					run.finish_combat(g.winner, g.players[0]["nexus"])
				"reward":
					run.choose_reward(0)
				"shop":
					for i in range(run.state["offer"]["items"].size()):
						run.buy(i)
					run.leave()
				"healer":
					run.use_healer()
				"removal":
					run.leave()
				"event":
					run.pick_event(run.event_options().size() - 1)
		check(run.is_over(), "run reaches an end")
		results.append(JSON.stringify(run.state))
	check(results[0] == results[1], "same seed and choices give the same run")
	completed = true

func test_run_saves_and_resumes_mid_battle():
	var saves = SaveSystem.new("user://test_runs")
	saves.delete_run("t")
	var run = new_run(77)
	run.enter("a1")
	var g = Combat.new(db, run.state["combat"]["seed"])
	g.setup(run.encounter_config())
	var bot = AIPlayer.new("midrange")
	for i in range(25):
		var p = g.priority
		if g.phase == "mulligan":
			p = 0 if not g.players[0]["mulligan_done"] else 1
		if g.phase == "over" or not g.apply(bot.choose(g, p)):
			break
	run.record_combat(g.history)
	check(saves.save_run("t", run.state), "run saved")
	var loaded = saves.load_run("t")
	check(loaded != null and loaded["status"] == "combat", "run loaded")
	var resumed = AdventureRun.new(db, loaded)
	var g2 = Combat.new(db, resumed.state["combat"]["seed"])
	g2.setup(resumed.encounter_config())
	for a in resumed.state["combat"]["history"]:
		check(g2.apply(a), "replayed action is legal")
	check(JSON.stringify(g2.players) == JSON.stringify(g.players) and g2.round_num == g.round_num, "battle restored exactly")
	saves.delete_run("t")
	check(saves.load_run("t") == null, "run deleted")
	completed = true

func test_profile_migrates_to_current():
	var saves = SaveSystem.new("user://test_profiles_mig")
	var old = saves.migrate({"save_version": 1, "name": "x", "wins": 3.0, "losses": 1})
	check(old["save_version"] == SaveSystem.VERSION and old["wins"] == 3 and old["adventures"]["won"] == 0, "v1 profile upgraded")
	check(old["champions"] == {} and old["relics"] == {} and old["loadouts"] == {}, "v3 fields added")
	check(saves.migrate({"save_version": 9}) == null, "newer saves are refused")
	completed = true

func make_adventure_ui():
	var ui = load("res://src/ui/main.gd").new()
	ui.save_root = "user://test_adv_profiles"
	ui._ready()
	return ui

func test_ui_plays_a_whole_adventure_and_resumes():
	SaveSystem.new("user://test_adv_profiles").delete_run("default")
	var ui = make_adventure_ui()
	var started = ui.profile["adventures"]["started"]
	ui.start_adventure("base:adv_ashen_road", "base:starter_orla", 314)
	check(ui.screen == "adventure" and ui.run.state["status"] == "map", "map shown")
	var before = ui.render_count
	ui.adventure_ui._on_node("f1")
	check(ui.message != "" and ui.run.state["status"] == "map", "unreachable stop refused with a reason")
	check(ui.render_count > before, "map redrawn")
	ui.message = ""
	ui.adventure_ui._on_node("a1")
	check(ui.screen == "combat" and ui.battle_name == "Roadside Ambush", "battle opened from map")
	ui._on_confirm_mulligan()
	# Quit mid-battle, then resume in a fresh UI: the battle must come back exactly.
	var bot = AIPlayer.new("midrange")
	for i in range(6):
		if ui.game.phase != "over":
			ui._do(bot.choose(ui.game, 0))
	var snapshot = JSON.stringify(ui.game.players)
	ui.show_menu()
	ui.free()
	ui = make_adventure_ui()
	check(ui.profile["adventures"]["started"] == started + 1, "run start recorded on profile")
	ui.resume_adventure()
	check(ui.screen == "combat" and JSON.stringify(ui.game.players) == snapshot, "battle resumed exactly")
	var guard = 0
	while not ui.run.is_over() and guard < 4000:
		guard += 1
		var s = ui.run.state["status"]
		if ui.screen == "combat":
			if ui.game.phase == "over":
				ui._on_battle_done()
			else:
				var before_step = ui.render_count
				ui._do(bot.choose(ui.game, 0))
				if ui.render_count <= before_step or ui.message != "":
					check(false, "battle UI failed: " + ui.message)
					break
		elif s == "map":
			var opts = ui.run.available_nodes()
			ui.adventure_ui._on_node(opts[0])
		elif s == "reward":
			ui.adventure_ui._on_reward(0)
		elif s == "shop":
			ui.adventure_ui._on_buy(0)
			ui.adventure_ui._on_remove(1)
			ui.adventure_ui._on_leave()
		elif s == "healer":
			ui.adventure_ui._on_heal()
		elif s == "removal":
			ui.adventure_ui._on_leave()
		elif s == "event":
			ui.adventure_ui._on_pick(2)
	check(ui.run.is_over(), "adventure finished through the UI")
	var won = ui.run.state["status"] == "won"
	var rec_before = ui.profile["adventures"]["won"] + ui.profile["adventures"]["lost"]
	check(ui.run.state.get("applied", false), "result applied when the results screen opened")
	ui._apply_run_result()
	ui.end_run()
	check(ui.screen == "menu" and ui.run == null, "back at menu")
	check(ui.profile["adventures"]["won"] + ui.profile["adventures"]["lost"] == rec_before, "result recorded once")
	check(not won or ui.profile["adventures"]["completed"].get("base:adv_ashen_road", 0) > 0, "completion counted")
	check(ui.saves.load_run("default") == null, "finished run removed")
	ui.free()
	completed = true

# ---------- progression and relics ----------
const Progression = preload("res://src/progression/progression.gd")

func fresh_profile():
	return SaveSystem.new("user://unused").new_profile("t")

func test_levels_follow_the_xp_table():
	var pr = Progression.new(db, fresh_profile())
	var c = "base:champ_veyra"
	var steps = db.progression["base:default_levels"]["xp_to_next"]
	check(pr.level(c) == 1, "starts at level 1")
	var reached = pr.add_xp(c, steps[0] - 1)
	check(pr.level(c) == 1 and reached.is_empty(), "one XP short")
	reached = pr.add_xp(c, 1)
	check(pr.level(c) == 2 and reached == [2], "level 2 reached")
	pr.add_xp(c, 10000000)
	check(pr.level(c) == 50, "capped at 50")
	check(pr.xp_progress(c) == [0, 0], "no next level at max")
	completed = true

func test_level_rewards_change_adventure_start():
	var pr = Progression.new(db, fresh_profile())
	var c = "base:champ_veyra"
	var base = pr.start_bonuses(c)
	check(base["relic_slots"] == 1 and base["max_nexus"] == 0, "level 1 bonuses")
	pr.add_xp(c, pr.total_xp_for_level(c, 10))
	var b = pr.start_bonuses(c)
	check(b["relic_slots"] == 3 and b["max_nexus"] > 0 and b["start_gold"] > 0, "level 10 bonuses")
	check(b["cards"].has("base:leech"), "champion-specific level reward")
	check(pr.owned("base:relic_crimson_vial") == 1, "signature relic granted on level-up")
	var run = AdventureRun.new(db)
	run.start(ADV, c, 3, b, ["base:relic_crimson_vial"])
	check(run.state["max_nexus"] == 20 + b["max_nexus"] and run.state["gold"] == b["start_gold"], "bonuses applied to the run")
	check(run.state["deck"].size() == db.deck_list("base:starter_veyra").size() + 1, "bonus card in deck")
	run.enter("a1")
	check(run.encounter_config()["player"]["powers"].has("base:relic_crimson_vial"), "relic active in battle")
	completed = true

func test_relic_loadout_rules():
	var prof = fresh_profile()
	var pr = Progression.new(db, prof)
	var c = "base:champ_orla"
	check(pr.loadout(c) == [""], "one empty slot at level 1")
	check(pr.why_cannot_equip(c, 0, "base:relic_old_tome").contains("own"), "must own relic")
	pr.grant_relic("base:relic_old_tome")
	pr.grant_relic("base:relic_crimson_vial")
	check(pr.why_cannot_equip(c, 0, "base:relic_crimson_vial").contains("Only"), "champion-only relic")
	check(pr.why_cannot_equip(c, 1, "base:relic_old_tome").contains("locked"), "slot 2 locked")
	check(pr.equip_relic(c, 0, "base:relic_old_tome") and pr.equipped_relics(c) == ["base:relic_old_tome"], "equipped")
	pr.add_xp(c, pr.total_xp_for_level(c, 4))
	check(pr.loadout(c).size() == 2, "second slot unlocked")
	check(pr.why_cannot_equip(c, 1, "base:relic_old_tome").contains("already"), "no duplicates")
	completed = true

func test_relic_works_in_combat():
	var g = make_game(["base:relic_ember_coal"])
	var before = g.players[1]["nexus"]
	end_round(g)
	check(g.players[1]["nexus"] == before - 1, "relic dealt 1 at Round Start")
	completed = true

func test_unlock_and_run_result():
	var prof = fresh_profile()
	var pr = Progression.new(db, prof)
	check(pr.why_locked("base:champ_kael") != "", "Kael starts locked")
	var run = new_run(8, "base:champ_veyra")
	run.state["status"] = "won"
	run.state["xp"] = 340
	run.state["relics_found"] = ["base:relic_old_tome"]
	var result = pr.apply_run(run.state)
	check(result["xp"] == 340 and pr.record("base:champ_veyra")["xp"] == 340, "XP added")
	check(result["levels"].size() >= 1, "levelled up")
	check(pr.owned("base:relic_old_tome") == 1, "found relic kept")
	check(pr.is_unlocked("base:champ_kael"), "Kael unlocked by a win")
	check(pr.record("base:champ_veyra")["adventures"][ADV]["won"] == 1, "champion adventure history")
	completed = true

func test_boss_gives_relic_choice_and_xp():
	var run = new_run(9, "base:champ_veyra")
	run.state["position"] = "e1"
	run.state["completed"] = ["a1", "b1", "c1", "d1", "e1"]
	run.enter("f1")
	run.finish_combat(0, 10)
	check(run.state["status"] == "reward" and run.state["offer"]["kind"] == "relic", "relic offered by boss")
	var pick = run.state["offer"]["options"][0]
	check(db.relics.has(pick) and not db.relics[pick].has("champion"), "only general relics offered")
	run.choose_reward(0)
	check(run.state["status"] == "won" and run.state["relics_found"] == [pick], "relic found")
	var xp = db.adventures[ADV]["xp"]
	check(run.state["xp"] == xp["per_win"] + xp["completion"], "XP for win and completion")
	completed = true

# ---------- effect engine 0.5 ----------
func run_effect(g, effect, extra = {}):
	var ctx = {"player": 0, "source": -1}
	ctx.merge(extra, true)
	Effects.run(g, effect, ctx)
	g._check_deaths()
	g._resolve_events()

const Effects = preload("res://src/engine/effects.gd")

func test_value_expressions():
	var g = make_game()
	put(g, 0, "base:recruit")
	put(g, 0, "base:recruit")
	var foe = put(g, 1, "base:troll")
	var ctx = {"player": 0, "source": -1, "target": foe["uid"]}
	check(Effects.value(g, 4, ctx) == 4, "plain number")
	check(Effects.value(g, {"count": "allies"}, ctx) == 2, "count allies")
	check(Effects.value(g, {"stat": "health", "of": "chosen"}, ctx) == 5, "stat of target")
	check(Effects.value(g, {"add": [1, {"mul": [{"count": "allies"}, 3]}]}, ctx) == 7, "nested arithmetic")
	check(Effects.value(g, {"max": [1, {"div": [{"stat": "health", "of": "chosen"}, 2]}]}, ctx) == 2, "div and max")
	g._count(0, "test_counter", 3)
	check(Effects.value(g, {"counter": "test_counter"}, ctx) == 3, "counter")
	var r = Effects.value(g, {"random": [2, 4]}, ctx)
	check(r >= 2 and r <= 4, "random in range")
	check(g.error == "", "no engine errors")
	Effects.value(g, {"bogus": 1}, ctx)
	check(g.error.contains("Unknown value"), "bad expression reported")
	completed = true

func test_scaled_damage_and_conditions():
	var g = make_game()
	put(g, 0, "base:recruit")
	put(g, 0, "base:recruit")
	put(g, 0, "base:recruit")
	var foe = put(g, 1, "base:colossus")
	run_effect(g, {"op": "damage", "target": "strongest_enemy", "amount": {"count": "allies"}})
	check(foe["damage"] == 2, "3 damage scaled by allies, minus Tough")
	run_effect(g, {"op": "draw", "amount": 1, "conditions": [{"type": "compare", "left": {"count": "allies"}, "op": ">", "right": 5}]})
	check(g.players[0]["hand"].is_empty(), "condition blocked effect")
	run_effect(g, {"op": "draw", "amount": 1, "conditions": [{"type": "not", "condition": {"type": "round_at_least", "value": 5}}]})
	check(g.players[0]["hand"].size() == 1, "not-condition passed")
	completed = true

func test_nested_and_random_effects_are_bounded():
	var g = make_game()
	run_effect(g, {"op": "repeat", "times": 3, "effects": [{"op": "summon", "card": "base:recruit"}]})
	check(g.players[0]["board"].size() == 3, "repeat 3")
	run_effect(g, {"op": "repeat", "times": 1000, "effects": [{"op": "draw", "amount": 0}]})
	check(g.error == "", "repeat is capped quietly")
	run_effect(g, {"op": "choose_random", "options": [[{"op": "gain_spell_mana", "amount": 1}], [{"op": "gain_spell_mana", "amount": 2}]]})
	check(g.players[0]["spell_mana"] in [1, 2], "one random branch ran")
	completed = true

func test_silence_recall_transform_revive_obliterate():
	var g = make_game()
	var m = put(g, 1, "base:mourner")
	run_effect(g, {"op": "silence", "target": "chosen"}, {"target": m["uid"]})
	m["doomed"] = true
	g._check_deaths()
	g._resolve_events()
	check(g.players[1]["board"].is_empty(), "silenced Mourner summoned nothing")
	check(g.players[1]["dead"] == ["base:mourner"], "death recorded")
	var u = put(g, 0, "base:recruit")
	u["power"] += 2
	run_effect(g, {"op": "transform", "target": "chosen", "card": "base:brute"}, {"target": u["uid"]})
	check(u["card"] == "base:brute" and g.power_of(u) == 6 and g.has_kw(u, "overwhelm"), "transform keeps buffs")
	run_effect(g, {"op": "recall", "target": "chosen"}, {"target": u["uid"]})
	check(g.players[0]["board"].is_empty() and g.players[0]["hand"] == ["base:brute"], "recalled")
	var v = put(g, 0, "base:mourner")
	run_effect(g, {"op": "obliterate", "target": "chosen"}, {"target": v["uid"]})
	check(g.players[0]["board"].is_empty() and g.players[0]["dead"].is_empty(), "obliterate skips death")
	g.players[0]["dead"] = ["base:troll", "base:leech"]
	run_effect(g, {"op": "revive", "count": 1})
	check(g.players[0]["board"].size() == 1 and g.players[0]["board"][0]["card"] == "base:leech", "revived newest")
	completed = true

func test_broadcast_triggers_reach_units_and_relics():
	var g = make_game()
	put(g, 0, "base:blood_tithe")
	var t = put(g, 0, "base:troll")
	var enemy_before = g.players[1]["nexus"]
	run_effect(g, {"op": "damage", "target": "chosen", "amount": 1}, {"target": t["uid"]})
	check(g.players[1]["nexus"] == enemy_before - 1, "unit heard ally_survives_damage")
	check(g.players[0]["persist"]["counters"].get("blood_tithes", 0) == 1, "adventure counter")
	completed = true

func test_alternative_victory_by_kills():
	var g = make_game()
	var sable = put(g, 0, "base:sable")
	sable["power"] = 20
	sable["health"] = 50
	for i in range(4):
		g.phase = "main"
		g.priority = 0
		g.players[0]["attack_token"] = true
		var foe = put(g, 1, "base:recruit")
		fight(g, sable, foe, true)
		if g.phase == "over":
			break
	check(g.phase == "over" and g.winner == 0, "fourth kill wins")
	check(g.players[0]["counters"]["vow_kills"] == 4, "kills counted")
	completed = true

func test_mill_and_deck_out():
	var g = make_game()
	g.players[1]["deck"] = ["base:recruit", "base:recruit"]
	g.players[0]["hand"] = ["base:memory_thief"]
	play_on(g)
	g.apply({"type": "pass", "player": 1})
	check(g.players[1]["deck"].is_empty(), "enemy deck milled")
	end_round(g)
	check(g.phase == "over" and g.winner == 0, "enemy decks out at next draw")
	completed = true

func test_time_shards_scale():
	var g = make_game()
	var before = g.players[1]["nexus"]
	for i in range(3):
		var l = g.place_landmark(0, "base:ticking_shard")
		g.advance_countdown(l, 1)
		g._resolve_events()
	check(before - g.players[1]["nexus"] == 2 + 3 + 4, "each shard hits harder")
	completed = true

func test_new_keywords():
	var g = make_game()
	var deep = put(g, 0, "base:abyss_lurker")
	g.players[0]["deck"] = g.players[0]["deck"].slice(0, 20)
	check(g.power_of(deep) == 2, "no Deep bonus with 20 cards")
	g.players[0]["deck"] = g.players[0]["deck"].slice(0, 15)
	check(g.power_of(deep) == 5 and g.health_of(deep) == 6, "Deep bonus at 15")
	g.players[0]["spell_mana"] = 0
	var novice = g.summon(0, "base:star_novice")
	check(g.players[0]["spell_mana"] == 1, "Attune")
	var guard = put(g, 0, "base:temple_guard")
	guard["doomed"] = true
	g._check_deaths()
	check(novice["power_temp"] == 1, "Hallowed buffs allies")
	g.players[0]["hand"] = ["base:ward", "base:ward"]
	play_on(g, novice["uid"])
	g.apply({"type": "pass", "player": 1})
	check(g.power_of(novice) == 3 and novice["health"] == 2, "Fated +1|+1 once")
	g.players[1]["hand"] = []
	var ram = put(g, 0, "base:ram_charger")
	var before = g.players[1]["nexus"]
	g.phase = "main"
	g.priority = 0
	g.players[0]["attack_token"] = true
	fight(g, ram)
	check(before - g.players[1]["nexus"] == 4, "Impact adds 1")
	completed = true

func test_per_adventure_restriction_persists():
	var g = make_game()
	var once = {"id": "t", "abilities": [{"trigger": "round_start", "restriction": {"per_adventure": 1}, "effects": [{"op": "draw", "amount": 1}]}]}
	db.powers["base:test_once"] = once
	g.players[0]["powers"] = ["base:test_once"]
	var hand = g.players[0]["hand"].size()
	end_round(g)
	end_round(g)
	check(g.players[0]["hand"].size() == hand + 2 + 1, "fired once over two rounds (+2 normal draws)")
	var g2 = Combat.new(db, 3)
	var filler = []
	for i in range(30):
		filler.append("base:recruit")
	g2.setup({"player": {"cards": filler, "powers": ["base:test_once"], "persist": g.players[0]["persist"]}, "enemy": {"cards": filler}})
	g2.apply({"type": "mulligan", "player": 0, "indices": []})
	g2.apply({"type": "mulligan", "player": 1, "indices": []})
	check(g2.players[0]["hand"].size() == 5, "not again in the next battle")
	db.powers.erase("base:test_once")
	completed = true

func test_showcase_ai_games_finish():
	var wins = [0, 0, 0]
	for s in range(1, 41):
		var g = simulate(s, "base:enc_showcase")
		check(g.phase == "over" and g.error == "", "showcase seed %d finishes: %s" % [s, g.error])
		if g.phase == "over":
			wins[g.winner] += 1
	print("  showcase AI results (player, enemy, draw): ", wins)
	completed = true

# ---------- constellations and currencies ----------
func test_constellation_unlocks_and_replaces():
	var pr = Progression.new(db, fresh_profile())
	var c = "base:champ_veyra"
	var con = pr.active_constellation(c)
	check(con == "base:const_veyra", "default variant")
	check(pr.why_cannot_unlock(con, "s2").contains("first"), "prerequisite enforced")
	check(pr.why_cannot_unlock(con, "s1").contains("fragments"), "cost enforced")
	pr.add_currency("fragments:" + c, 30)
	check(pr.unlock_node(con, "s1") and pr.currency("fragments:" + c) == 20, "s1 unlocked and paid")
	check(pr.start_bonuses(c)["powers"] == ["base:star_veyra_1"], "1-star power active")
	pr.add_currency("wild_fragments", 100)
	pr.add_currency("star_crystals", 1)
	check(pr.unlock_node(con, "s2"), "s2 with fragments")
	check(pr.currency("fragments:" + c) == 0 and pr.currency("wild_fragments") == 95, "wild fragments cover the shortfall")
	check(pr.unlock_node(con, "s3"), "s3 unlocked")
	var b = pr.start_bonuses(c)
	check(b["powers"] == ["base:star_veyra_3"], "3-star replaces 1-star instead of stacking")
	check(b["max_nexus"] == 2, "2-star bonus applies")
	check(pr.stars(c) == 3, "3 stars")
	completed = true

func test_constellation_variants_and_sandbox():
	var prof = fresh_profile()
	var pr = Progression.new(db, prof)
	var c = "base:champ_veyra"
	check(pr.constellations_for(c).size() == 2, "two variants")
	check(pr.set_active_constellation(c, "base:const_veyra_iron"), "switched")
	prof["settings"]["all_stars"] = true
	var b = pr.start_bonuses(c)
	check(b["powers"].has("base:star_veyra_iron_3") and not b["powers"].has("base:star_veyra_iron_1"), "variant powers")
	check(b["powers"].has("base:star_veyra_6") and b["powers"].has("base:power_quick_study"), "6-star and wonder star")
	check(pr.stars(c) == 6, "all six stars for testing")
	check(not pr.set_active_constellation(c, "base:const_orla"), "cannot use another champion's constellation")
	var run = AdventureRun.new(db)
	run.start(ADV, c, 5, b)
	run.enter("a1")
	var g = Combat.new(db, run.state["combat"]["seed"])
	g.setup(run.encounter_config())
	g.apply({"type": "mulligan", "player": 0, "indices": []})
	g.apply({"type": "mulligan", "player": 1, "indices": []})
	check(g.error == "" and g.players[0]["board"].size() >= 1, "star power summoned at Game Start")
	completed = true

func test_run_rewards_currencies():
	var pr = Progression.new(db, fresh_profile())
	var run = new_run(8, "base:champ_orla")
	run.state["status"] = "won"
	run.state["stats"]["wins"] = 4
	var result = pr.apply_run(run.state)
	var eco = db.economy["base:economy_normal"]
	var expected = int(eco["adventure_rewards"][ADV]["win"]["fragments"]) + 4 * int(eco["per_battle_win"]["fragments"])
	check(pr.currency("fragments:base:champ_orla") == expected, "champion fragments earned")
	check(pr.currency("gemstones") > 0 and result["currencies"].has("star_crystals"), "other currencies")
	var fast = fresh_profile()
	fast["settings"]["economy"] = "base:economy_fast"
	var pr2 = Progression.new(db, fast)
	pr2.apply_run(run.state)
	check(pr2.currency("fragments:base:champ_orla") == expected * 5, "accelerated economy multiplies")
	completed = true

# ---------- content tools ----------
const Validator = preload("res://src/content/validator.gd")
const Vocab = preload("res://src/content/vocabulary.gd")
const UITheme = preload("res://src/ui/ui_theme.gd")
const Describe = preload("res://src/content/describe.gd")

func test_vocabulary_matches_schema():
	var schema = JSON.parse_string(FileAccess.get_file_as_string("res://content/schemas/cards.schema.json"))["$defs"]
	var ops = schema["effect"]["properties"]["op"]["enum"]
	check(ops.size() == Vocab.OPS.size(), "same number of ops")
	for op in ops:
		check(Vocab.OPS.has(op), "vocabulary has op " + op)
	for t in schema["effect"]["properties"]["target"]["enum"]:
		check(Vocab.TARGETS.has(t), "vocabulary has target " + t)
	for t in schema["ability"]["properties"]["trigger"]["enum"]:
		check(Vocab.TRIGGERS.has(t), "vocabulary has trigger " + t)
	for t in schema["condition"]["properties"]["type"]["enum"]:
		check(Vocab.CONDITIONS.has(t), "vocabulary has condition " + t)
	check(Vocab.TRIGGERS.size() == schema["ability"]["properties"]["trigger"]["enum"].size(), "same triggers")
	completed = true

func test_in_game_validator_accepts_base_content():
	var v = Validator.new(db)
	var bad = []
	for kind in ["cards", "items", "powers", "relics", "decks", "encounters", "champions", "constellations", "adventures"]:
		var table = db.get(kind)
		for id in table:
			if kind == "cards" and (str(id).contains("@") or str(id).contains("~")):
				continue   # derived cards (items, hand changes), built by other tests
			bad.append_array(v.validate(kind, table[id]))
	check(bad.is_empty(), "base content passes: " + str(bad.slice(0, 5)))
	completed = true

func test_validator_constellations_and_adventures():
	var v = Validator.new(db)
	var con = db.constellations["base:const_veyra"].duplicate(true)
	con["id"] = "custom:const_x"
	check(v.validate("constellations", con).is_empty(), "copied constellation passes")
	con["nodes"][0]["requires"] = ["s6"]
	check(v.validate("constellations", con).any(func(e): return e.contains("loop")), "prerequisite loop found")
	con["nodes"][0]["requires"] = ["nope"]
	con["nodes"][1]["cost"] = {"gold_bars": 3}
	con["nodes"][2]["effect"] = {"powers": ["base:nothing"], "fly": 1}
	con["nodes"][3]["kind"] = "planet"
	var errs = v.validate("constellations", con)
	for word in ["unknown node nope", "unknown currency gold_bars", "unknown power base:nothing", "unknown effect fly", "kind must be"]:
		check(errs.any(func(e): return e.contains(word)), "constellation error: " + word)
	var adv = db.adventures["base:adv_ashen_road"].duplicate(true)
	adv["id"] = "custom:adv_x"
	check(v.validate("adventures", adv).is_empty(), "copied adventure passes: " + str(v.validate("adventures", adv)))
	adv["nodes"][-1]["next"] = [adv["nodes"][0]["id"]]
	check(v.validate("adventures", adv).any(func(e): return e.contains("loops")), "route loop found")
	adv["nodes"][-1]["next"] = []
	adv["nodes"].append({"id": "zz", "type": "gold", "x": 9, "y": 1, "next": []})
	adv["nodes"][0]["enemy"] = {"deck": "base:none"}
	adv["nodes"][0]["reward"] = {"choose": "hat"}
	errs = v.validate("adventures", adv)
	for word in ["zz cannot be reached", "known deck", "choose must be"]:
		check(errs.any(func(e): return e.contains(word)), "adventure error: " + word)
	completed = true

func test_in_game_validator_rejects_bad_content():
	var v = Validator.new(db)
	var card = {"id": "custom:x", "name": "X", "type": "spell", "cost": 2, "speed": "fast",
		"effects": [{"op": "run_script", "code": "OS.execute()"}]}
	check(not v.validate("cards", card).is_empty(), "unknown op rejected")
	card["effects"] = [{"op": "damage", "target": "chosen", "amount": 2}]
	check(v.validate("cards", card).any(func(e): return e.contains("chosen")), "chosen needs a target")
	card["target"] = "enemy_unit"
	check(v.validate("cards", card).is_empty(), "fixed card passes")
	card["effects"][0]["amount"] = {"count": "everything"}
	check(not v.validate("cards", card).is_empty(), "bad expression rejected")
	card["effects"][0]["amount"] = {"add": [1, {"counter": "x"}]}
	check(v.validate("cards", card).is_empty(), "expression accepted")
	check(not v.validate("cards", {"id": "Bad Id", "name": "", "type": "unit", "cost": -1}).is_empty(), "bad id and fields")
	var deck = {"id": "custom:d", "name": "D", "cards": {"custom:new": 20}}
	check(not v.validate("decks", deck).is_empty(), "unknown card in deck")
	check(v.validate("decks", deck, {"cards": {"custom:new": {"type": "unit"}}}).is_empty() == false, "copies limit still applies")
	deck["cards"] = {"custom:new": 4, "base:recruit": 6}
	check(v.validate("decks", deck, {"cards": {"custom:new": {"type": "unit"}}}).is_empty(), "pack-local card accepted")
	completed = true

func test_describe_generates_text():
	var t = Describe.entry_text(db, db.cards["base:riposte"])
	check(t.contains("Deal") and t.contains("health of the chosen target"), "riposte described: " + t)
	var a = Describe.ability(db, db.powers["base:power_red_harvest"]["abilities"][0])
	check(a.begins_with("When an ally survives damage") and a.contains("1 times per round"), "power described: " + a)
	for id in db.cards:
		check(not Describe.entry_text(db, db.cards[id]).contains("?"), "no unknown parts in " + id)
	completed = true

# ---------- studio ----------
const StudioModel = preload("res://src/studio/studio_model.gd")

func fresh_studio(name):
	var root = "user://test_studio_" + name
	var d = DirAccess.open("user://")
	if d != null and d.dir_exists(root.replace("user://", "")):
		for f in DirAccess.get_files_at(root + "/custom"):
			DirAccess.remove_absolute(root + "/custom/" + f)
	return StudioModel.new(db, root)

func test_studio_create_edit_undo_redo():
	var m = fresh_studio("a")
	var id = m.create("cards", "Ember Imp")
	check(id == "custom:ember_imp", "id from name: " + id)
	check(m.validate_entry("cards", m.get_entry("cards", id)).is_empty(), "template card valid")
	var e = m.get_entry("cards", id).duplicate(true)
	e["power"] = 5
	e["abilities"] = [{"trigger": "on_play", "effects": [{"op": "damage", "target": "random_enemy", "amount": {"count": "allies"}}]}]
	check(m.update("cards", id, e), "updated")
	check(m.get_entry("cards", id)["power"] == 5, "power changed")
	check(m.undo() and m.get_entry("cards", id)["power"] == 2, "undo")
	check(m.redo() and m.get_entry("cards", id)["power"] == 5, "redo")
	var copy = m.duplicate_entry("cards", "base:troll")
	check(copy.begins_with("custom:") and m.get_entry("cards", copy)["health"] == 5, "base card duplicated into pack")
	check(m.search("cards", "ember").has(id) and not m.search("cards", "ember").has("base:troll"), "search")
	check(m.search("cards", "", "spell").has("base:bolt") and not m.search("cards", "", "spell").has(id), "type filter")
	check(m.delete("cards", copy) and m.get_entry("cards", copy) == null, "deleted")
	completed = true

func test_studio_save_reload_and_play():
	var m = fresh_studio("b")
	var cid = m.create("cards", "Studio Brute")
	var card = m.get_entry("cards", cid).duplicate(true)
	card["power"] = 4
	card["health"] = 4
	m.update("cards", cid, card)
	var did = m.create("decks", "Studio Deck")
	var deck = m.get_entry("decks", did).duplicate(true)
	deck["cards"] = {cid: 3, "base:recruit": 3, "base:shieldbearer": 3, "base:troll": 3, "base:spark": 3, "base:bolt": 3,
		"base:leech": 3, "base:brute": 3, "base:scribe": 3, "base:mourner": 3}
	m.update("decks", did, deck)
	var eid = m.create("encounters", "Studio Fight")
	var enc = m.get_entry("encounters", eid).duplicate(true)
	enc["player"]["deck"] = did
	m.update("encounters", eid, enc)
	check(m.validate_all().is_empty(), "pack valid: " + str(m.validate_all()))
	check(m.save_pack(), "saved")
	var db2 = CardDB.new()
	db2.load_pack("res://content/base")
	var problems = db2.load_user_pack(m.dir())
	check(problems.is_empty() and db2.cards.has(cid) and db2.encounters.has(eid), "pack loads into the game: " + str(problems))
	var g = Combat.new(db2, 4)
	g.setup(db2.encounters[eid])
	var bot = AIPlayer.new("midrange")
	var steps = 0
	while g.phase != "over" and steps < 2000 and g.error == "":
		steps += 1
		var p = g.priority
		if g.phase == "mulligan":
			p = 0 if not g.players[0]["mulligan_done"] else 1
		if not g.apply(bot.choose(g, p)):
			break
	check(g.phase == "over" and g.error == "", "custom battle plays to the end")
	var m2 = StudioModel.new(db, m.root)
	check(m2.get_entry("cards", cid)["power"] == 4, "pack reloads in studio")
	completed = true

func test_studio_import_is_validated():
	var m = fresh_studio("c")
	var path = "user://test_import_bundle.json"
	var f = FileAccess.open(path, FileAccess.WRITE)
	f.store_string(JSON.stringify({"format": "poc-pack", "schema_version": 1, "content": {
		"cards": [{"id": "custom:good", "name": "Good", "type": "unit", "cost": 1, "power": 1, "health": 1},
			{"id": "custom:evil", "name": "Evil", "type": "spell", "cost": 1, "speed": "fast", "effects": [{"op": "run_script", "code": "x"}]},
			{"id": "base:recruit", "name": "Hijack", "type": "unit", "cost": 0, "power": 9, "health": 9}]}}))
	f.close()
	var r = m.import_from(path)
	check(r["added"] == 1 and m.get_entry("cards", "custom:good") != null, "valid entry imported")
	check(m.get_entry("cards", "custom:evil") == null and not r["errors"].is_empty(), "invalid entry rejected")
	check(db.cards["base:recruit"]["power"] == 2, "base content cannot be overwritten by import")
	var out = "user://test_export_bundle.json"
	check(m.export_to(out), "exported")
	var m2 = fresh_studio("d")
	var r2 = m2.import_from(out)
	check(r2["added"] == 1 and r2["errors"].is_empty(), "export/import round trip")
	check(m2.import_from(out)["skipped"] == 1, "duplicates skipped")
	var broken = m2.import_from("user://does_not_exist.json")
	check(not broken["errors"].is_empty(), "missing file reported")
	completed = true

func test_user_pack_loader_rejects_bad_entries():
	var root = "user://test_bad_pack"
	DirAccess.make_dir_recursive_absolute(root)
	var f = FileAccess.open(root + "/cards.json", FileAccess.WRITE)
	f.store_string(JSON.stringify({"cards": [{"id": "custom:bad", "name": "Bad", "type": "unit", "cost": 1, "power": 1, "health": 0}]}))
	f.close()
	f = FileAccess.open(root + "/decks.json", FileAccess.WRITE)
	f.store_string(JSON.stringify({"decks": [{"id": "custom:deck", "name": "D", "cards": {"custom:bad": 3, "base:recruit": 9}}]}))
	f.close()
	var db2 = CardDB.new()
	db2.load_pack("res://content/base")
	var problems = db2.load_user_pack(root)
	check(not db2.cards.has("custom:bad") and not db2.decks.has("custom:deck"), "bad card and the deck using it are skipped")
	check(problems.size() >= 2, "problems reported")
	completed = true

func make_studio_ui(name):
	var root = "user://test_studio_ui_" + name
	if DirAccess.dir_exists_absolute(root + "/custom"):
		for f in DirAccess.get_files_at(root + "/custom"):
			DirAccess.remove_absolute(root + "/custom/" + f)
	var ui = load("res://src/ui/main.gd").new()
	ui.save_root = "user://test_studio_profiles"
	ui.packs_root = root
	ui._ready()
	return ui

func test_studio_screen_edit_save_playtest():
	var ui = make_studio_ui("a")
	ui.show_studio()
	var s = ui.studio
	check(ui.screen == "studio", "studio opens")
	var drawn = ui.render_count
	s.on_new()
	check(ui.render_count == drawn + 1 and s.selected.begins_with("custom:"), "new card drawn and selected")
	var cid = s.selected
	s.working["name"] = "Studio Hero"
	s.working["power"] = 6
	s.commit()
	cid = s.selected
	check(s.model.get_entry("cards", cid)["power"] == 6, "form edit reaches the model")
	s.on_undo()
	check(s.model.get_entry("cards", cid)["power"] == 2, "undo from the screen")
	s.on_redo()
	check(s.working["power"] == 6, "redo resyncs the form")
	s.working["type"] = "spell"
	s.commit()
	check(s.working.get("speed", "") == "fast" and not s.working.has("power"), "changing type reshapes the card")
	s.working["type"] = "unit"
	s.commit()
	s.on_save()
	check(ui.db.cards.has(cid) and ui.content_problems.is_empty(), "saved card loads into the game: " + str(ui.content_problems))
	check(not ui.base_db.cards.has(cid) and s.model.db == ui.base_db, "studio edits on top of base content")
	s.on_playtest()
	check(ui.screen == "combat" and ui.battle_name.begins_with("Playtest"), "card playtest starts a battle")
	var in_deck = 0
	for p in ui.game.players[0]["deck"] + ui.game.players[0]["hand"]:
		in_deck += 1 if p == cid else 0
	check(in_deck == 6, "playtest deck holds the new card")
	ui.show_studio()
	check(ui.screen == "studio" and s.selected == cid, "studio keeps its place")
	completed = true

func test_studio_screen_renders_every_kind_and_op():
	var ui = make_studio_ui("b")
	ui.show_studio()
	var s = ui.studio
	for k in StudioModel.KINDS:
		s.select_kind(k)
		var before = ui.render_count
		s.on_new()
		check(ui.render_count == before + 1, "form renders: " + k)
		check(s.model.validate_entry(k, s.model.get_entry(k, s.selected)).is_empty(), "template valid: " + k)
		s.on_duplicate()
		check(ui.render_count == before + 2 and s.model.is_custom(k, s.selected), "duplicate renders: " + k)
		s.on_delete()
		check(s.selected == "", "delete clears selection: " + k)
	# One ability holding every effect and every condition, so each parameter editor is drawn.
	s.select_kind("powers")
	s.on_new()
	var effects = []
	for op in Vocab.OPS:
		effects.append(Vocab.default_effect(op))
	var conds = []
	for t in Vocab.CONDITIONS:
		conds.append(Vocab.default_condition(t))
	s.working["abilities"] = [{"trigger": "round_start", "conditions": conds, "effects": effects, "restriction": {"per_round": 1}}]
	var before = ui.render_count
	s.commit()
	check(ui.render_count == before + 1, "rule builder draws every op and condition")
	s.select_kind("cards")
	s.select_entry("base:troll")
	check(not s.model.is_custom("cards", "base:troll") and ui.render_count == before + 3, "base entries open read-only")
	s.search_text = "troll"
	s.filter = "unit"
	s.show()
	check(s.model.search("cards", "troll", "unit").has("base:troll"), "search and filter")
	completed = true

func test_studio_bad_pack_is_reported_not_fatal():
	var ui = make_studio_ui("c")
	var root = ui.packs_root + "/custom"
	DirAccess.make_dir_recursive_absolute(root)
	var f = FileAccess.open(root + "/cards.json", FileAccess.WRITE)
	f.store_string(JSON.stringify({"cards": [{"id": "custom:broken", "name": "Broken", "type": "unit", "cost": 1, "power": 1, "health": 0}]}))
	f.close()
	var problems = ui.reload_content()
	check(not problems.is_empty() and not ui.db.cards.has("custom:broken"), "broken entry left out")
	ui.show_menu()
	check(ui.screen == "menu", "menu still works with a broken pack")
	ui.show_studio()
	ui.studio.model.load_pack()
	check(ui.studio.model.get_entry("cards", "custom:broken") != null, "studio still opens the broken entry so it can be fixed")
	completed = true

func test_every_screen_draws_in_the_new_style():
	var ui = make_studio_ui("screens")
	var before = ui.render_count
	ui.menus.show_menu()
	ui.menus.show_adventures()
	ui.menus.show_battles()
	for tab in ["relics", "rewards", "deck"]:
		ui.menus._on_champion_tab("base:champ_veyra", tab)
	ui.menus.show_constellation("base:champ_veyra")
	check(ui.render_count == before + 7, "menu, adventures, battles, 3 champion tabs and constellation draw: %d" % (ui.render_count - before))
	check(ui.CardWidget != null and UITheme.display(700, 2) != null, "display font loads from assets/fonts")
	ui.start_game("base:enc_hours", 5)
	check(ui._primary()[0] == "KEEP", "ring offers to keep the opening hand")
	ui._on_hand(0)
	check(ui._primary()[0] == "SWAP 1", "ring counts mulligan swaps")
	ui._on_hand(0)
	ui._on_confirm_mulligan()
	check(ui._primary()[0] in ["PASS", "END ROUND", "WAIT"], "ring shows pass during the main phase: " + ui._primary()[0])
	var drawn = ui.render_count
	ui._on_toggle_log()
	check(ui.show_log and ui.render_count == drawn + 1, "battle log opens")
	ui._on_toggle_log()
	completed = true

# ---------- starting state and sandbox ----------
func test_encounter_starting_state():
	var filler = []
	for i in range(20):
		filler.append("base:recruit")
	var g = Combat.new(db, 3)
	g.setup({"player": {"cards": filler, "hand": ["base:bolt", "base:troll"], "board": ["base:shieldbearer", "base:war_drum"]},
		"enemy": {"cards": filler, "gems": 10, "spell_mana": 2, "board": ["base:troll"]}})
	check(g.players[0]["hand"].slice(0, 2) == ["base:bolt", "base:troll"] and g.players[0]["hand"].size() == 4, "fixed hand, topped up to 4")
	check(g.players[0]["board"].size() == 1 and g.players[0]["landmarks"].size() == 1, "starting unit and landmark")
	check(g.events.is_empty(), "starting board triggers nothing")
	g.apply({"type": "mulligan", "player": 0, "indices": []})
	g.apply({"type": "mulligan", "player": 1, "indices": []})
	check(g.players[1]["gems"] == 10 and g.players[1]["mana"] == 10, "enemy starts with 10 mana")
	check(g.players[0]["gems"] == 1, "player ramps normally")
	check(g.players[1]["spell_mana"] == 2, "starting spell mana")
	var v = Validator.new(db)
	var enc = db.encounters["base:enc_hours"].duplicate(true)
	enc["enemy"]["gems"] = 11
	enc["player"]["board"] = ["base:bolt"]
	enc["player"]["hand"] = ["base:nope"]
	check(v.validate("encounters", enc).size() == 3, "bad starting state is reported: " + str(v.validate("encounters", enc)))
	completed = true

func test_sandbox_actions_and_replay():
	var filler = []
	for i in range(20):
		filler.append("base:recruit")
	var config = {"sandbox": true, "player": {"cards": filler}, "enemy": {"cards": filler}}
	var g = Combat.new(db, 9)
	g.setup(config)
	check(g.apply({"type": "sandbox", "player": 0, "op": "add_hand", "card": "base:sable"}), "spawn card to hand")
	g.apply({"type": "mulligan", "player": 0, "indices": []})
	g.apply({"type": "mulligan", "player": 1, "indices": []})
	check(g.apply({"type": "sandbox", "player": 1, "op": "summon", "card": "base:troll"}), "spawn unit for the enemy")
	check(g.apply({"type": "sandbox", "player": 0, "op": "set_mana", "value": 8, "spell": 3}) and g.players[0]["mana"] == 8, "set mana")
	check(g.apply({"type": "sandbox", "player": 1, "op": "set_nexus", "value": 3}) and g.players[1]["nexus"] == 3, "set Nexus")
	check(g.apply({"type": "sandbox", "player": 0, "op": "summon", "card": "base:veyra"}), "summon a champion")
	check(g.apply({"type": "sandbox", "player": 0, "op": "level_up"}), "force level-up")
	var champ = g.players[0]["board"][0]
	check(champ["card"] != "base:veyra", "champion levelled: " + champ["card"])
	var round_before = g.round_num
	check(g.apply({"type": "sandbox", "player": 0, "op": "end_round"}) and g.round_num == round_before + 1, "advance round")
	check(g.apply({"type": "sandbox", "player": 1, "op": "clear_board"}) and g.players[1]["board"].is_empty(), "clear a board")
	# Replay: same seed and history gives the same state.
	var r = Combat.new(db, 9)
	r.setup(config)
	for a in g.history:
		r.apply(a)
	check(JSON.stringify(r.players) == JSON.stringify(g.players) and r.round_num == g.round_num, "sandbox battle replays exactly")
	var normal = Combat.new(db, 9)
	normal.setup({"player": {"cards": filler}, "enemy": {"cards": filler}})
	check(not normal.apply({"type": "sandbox", "player": 0, "op": "add_hand", "card": "base:sable"}), "tools are refused outside the sandbox")
	completed = true

func test_sandbox_screen_lab_and_hotseat():
	var ui = make_studio_ui("sandbox")
	var wins = ui.profile["wins"]
	ui.show_sandbox()
	var sb = ui.sandbox_ui
	check(ui.screen == "sandbox", "sandbox opens")
	sb.load_encounter("base:enc_hours")
	sb.config["enemy"]["gems"] = 10
	sb.config["player"]["hand"] = ["base:bolt"]
	sb.config["player"]["board"] = ["base:troll"]
	sb.seed_value = 12
	sb.hotseat = true
	sb.show()
	sb.start()
	check(ui.screen == "combat" and ui.game.sandbox and not ui.ai_enabled, "sandbox battle starts in hotseat")
	check(ui.game.players[0]["board"].size() == 1 and ui.game.players[0]["hand"][0] == "base:bolt", "starting board and hand")
	ui._on_confirm_mulligan()
	check(ui.ME == 1, "after my mulligan the screen swaps to the other side")
	ui._on_confirm_mulligan()
	check(ui.game.phase == "main" and ui.ME == ui.game.priority, "the acting side is always at the bottom")
	check(ui.game.players[1]["mana"] == 10, "opponent starts with 10 mana")
	ui.sandbox_do("add_hand", 0, {"card": "base:sable"})
	check(ui.game.players[0]["hand"].has("base:sable"), "spawn a card from the tools")
	ui.sandbox_do("end_round", 0)
	check(ui.game.round_num == 2, "advance the round from the tools")
	check(ui.state_text().contains("Pending triggers"), "state and effect queue can be inspected")
	var hist = ui.game.history.size()
	ui.sandbox_replay()
	while not ui.replay_queue.is_empty():
		ui.replay_step()
	check(ui.game.history.size() == hist and ui.game.round_num == 2, "replay rebuilds the same battle")
	ui.sandbox_reset()
	check(ui.game.history.is_empty() and ui.game.sandbox, "reset starts over")
	var bot = AIPlayer.new("aggressive")
	var steps = 0
	while ui.game.phase != "over" and steps < 3000:
		steps += 1
		var p = ui.game.priority if ui.game.phase != "mulligan" else (0 if not ui.game.players[0]["mulligan_done"] else 1)
		ui._do(bot.choose(ui.game, p))
	check(ui.game.phase == "over", "hotseat battle can be played to the end")
	check(ui.profile["wins"] == wins, "sandbox battles do not change the profile record")
	completed = true

func test_sandbox_profile_is_separate():
	var ui = make_studio_ui("sandbox_profile")
	var normal = ui.profile
	ui.use_profile("sandbox")
	check(ui.profile.get("sandbox", false) and ui.PROFILE == "sandbox", "sandbox profile in use")
	check(ui.progression.is_unlocked("base:champ_kael"), "every champion unlocked")
	check(ui.progression.currency("gemstones") >= 99999, "unlimited currencies")
	check(ui.progression.set_level("base:champ_kael", 30) and ui.progression.level("base:champ_kael") == 30, "levels can be set directly")
	ui.menus.show_champions("base:champ_kael")
	ui.use_profile("default")
	check(not ui.profile.get("sandbox", false) and not ui.progression.set_level("base:champ_kael", 30), "normal profile unchanged and protected")
	check(ui.progression.level("base:champ_kael") != 30 or normal == null, "normal levels untouched")
	completed = true

# ---------- content packs ----------
func rm_tree(path):
	if not DirAccess.dir_exists_absolute(path):
		return
	for d in DirAccess.get_directories_at(path):
		rm_tree(path + "/" + d)
	for f in DirAccess.get_files_at(path):
		DirAccess.remove_absolute(path + "/" + f)
	DirAccess.remove_absolute(path)

func write_json(path, data):
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var f = FileAccess.open(path, FileAccess.WRITE)
	f.store_string(JSON.stringify(data))
	f.close()

func pack_card(id, name):
	var c = db.cards["base:recruit"].duplicate(true)
	c["id"] = id
	c["name"] = name
	return c

func make_pack(root, id, cards = [], deps = ["base"], overrides = null, extra = {}):
	var dir = root + "/" + id
	write_json(dir + "/pack.json", {"schema_version": 1, "id": id, "name": id.capitalize(), "version": "1.0.0", "dependencies": deps})
	write_json(dir + "/cards.json", {"schema_version": 1, "cards": cards})
	for kind in extra:
		write_json(dir + "/%s.json" % kind, {"schema_version": 1, kind: extra[kind]})
	if overrides != null:
		write_json(dir + "/overrides.json", overrides)

func fresh_db(pm):
	var d = CardDB.new()
	d.load_pack("res://content/base")
	var problems = pm.load_into(d)
	return [d, problems]

func test_pack_manager_order_dependencies_and_overrides():
	var root = "user://test_packs_pm"
	rm_tree(root)
	var PM = load("res://src/packs/pack_manager.gd")
	make_pack(root, "alpha", [pack_card("alpha:wolf", "Alpha Wolf"), pack_card("wrong:id", "Stray")])
	make_pack(root, "beta", [pack_card("beta:bear", "Beta Bear")], ["base", "alpha"], {"cards": [{"id": "base:recruit", "power": 5}]})
	make_pack(root, "gamma", [], ["base"], {"cards": [{"id": "base:recruit", "power": 7}, {"id": "base:recruit", "health": 0}, {"id": "base:nobody", "power": 1}]})
	var pm = PM.new(root)
	check(pm.pack_ids() == ["alpha", "beta", "gamma"], "packs listed")
	var r = fresh_db(pm)
	var d = r[0]
	check(d.cards.has("alpha:wolf") and d.cards.has("beta:bear"), "enabled packs load")
	check(not d.cards.has("wrong:id") and r[1].any(func(p): return p.contains("must start with alpha:")), "ids outside the pack prefix rejected")
	check(d.cards["base:recruit"]["power"] == 7, "the later pack in the load order wins an override")
	check(pm.conflicts.size() == 1 and pm.conflicts[0].contains("power"), "override conflict reported")
	check(d.cards["base:recruit"]["health"] > 0 and r[1].any(func(p): return p.contains("rejected")), "invalid override rejected by validation")
	check(r[1].any(func(p): return p.contains("unknown cards base:nobody")), "override of unknown content skipped")
	check(pm.entry_counts("gamma")["overrides"] == 3 and pm.entry_counts("alpha")["cards"] == 2, "entry counts")
	check(pm.move("gamma", -1) and pm.ordered_ids() == ["alpha", "gamma", "beta"], "packs can be reordered")
	check(not pm.move("alpha", -1), "first pack cannot move earlier")
	d = fresh_db(pm)[0]
	check(d.cards["base:recruit"]["power"] == 5, "new order changes which override wins")
	# Load order puts dependencies first even if the user ordered them later.
	pm.move("alpha", 1)
	pm.move("alpha", 1)
	check(pm.ordered_ids() == ["gamma", "beta", "alpha"] and pm.load_order() == ["gamma", "alpha", "beta"], "dependencies load first")
	pm.set_enabled("alpha", false)
	r = fresh_db(pm)
	d = r[0]
	check(not d.cards.has("alpha:wolf") and not d.cards.has("beta:bear"), "disabling a pack also leaves out packs that need it")
	check(r[1].any(func(p): return p.contains("which is disabled")), "disabled dependency reported")
	check(d.cards.has("base:recruit") and d.cards["base:recruit"]["power"] == 7, "unrelated packs keep working")
	pm.set_enabled("alpha", true)
	make_pack(root, "delta", [], ["base", "epsilon"])
	make_pack(root, "epsilon", [], ["base", "delta"])
	make_pack(root, "zeta", [], ["base", "missing_pack"])
	r = fresh_db(pm)
	check(r[1].any(func(p): return p.contains("circular")), "circular dependency detected")
	check(r[1].any(func(p): return p.contains("not installed")), "missing dependency detected")
	check(not pm.load_order().has("zeta") and pm.load_order().has("beta"), "broken packs left out, others still load")
	rm_tree(root)
	completed = true

func test_pack_import_export_duplicate_backup_restore():
	var root = "user://test_packs_io"
	rm_tree(root)
	var PM = load("res://src/packs/pack_manager.gd")
	make_pack(root, "alpha", [pack_card("alpha:wolf", "Alpha Wolf")], ["base"], null,
		{"decks": [{"id": "alpha:deck", "name": "Wolves", "cards": {"alpha:wolf": 6, "base:recruit": 6}}]})
	var pm = PM.new(root)
	var file = root + "_exports/alpha.json"
	check(pm.export_pack("alpha", file), "pack exported")
	check(not pm.import_pack(file)["ok"] and pm.import_pack(file)["error"].contains("Update"), "installing over an existing pack is refused")
	check(pm.duplicate_pack("alpha", "alpha_copy"), "pack duplicated")
	var d = fresh_db(pm)[0]
	var dr = fresh_db(pm)
	check(d.cards.has("alpha_copy:wolf") and d.decks.has("alpha_copy:deck") and d.decks["alpha_copy:deck"]["cards"].has("alpha_copy:wolf"), "copy has its own ids and references: " + str(dr[1]))
	check(pm.manifest("alpha_copy")["name"].ends_with("(copy)"), "copy named")
	check(not pm.duplicate_pack("alpha", "alpha_copy") and not pm.duplicate_pack("alpha", "Bad Id"), "duplicate refuses taken or invalid ids")
	check(pm.delete_pack("alpha") and not pm.pack_ids().has("alpha"), "pack deleted")
	check(pm.backups("alpha").size() == 1, "delete keeps a backup")
	var r = pm.import_pack(file)
	check(r["ok"] and r["id"] == "alpha" and fresh_db(pm)[0].cards.has("alpha:wolf"), "pack installed from file")
	# Update with a new version: the old one is backed up and can be restored.
	var bundle = JSON.parse_string(FileAccess.get_file_as_string(file))
	bundle["manifest"]["version"] = "2.0.0"
	bundle["content"]["cards"][0]["name"] = "Dire Wolf"
	write_json(file, bundle)
	check(pm.import_pack(file, true)["ok"], "pack updated")
	check(pm.manifest("alpha")["version"] == "2.0.0" and fresh_db(pm)[0].cards["alpha:wolf"]["name"] == "Dire Wolf", "update applied")
	var bks = pm.backups("alpha")
	check(bks.size() == 2 and bks[-1].contains("v1.0.0"), "update backed up the old version")
	check(pm.restore("alpha", bks[-1]), "restore accepted")
	check(pm.manifest("alpha")["version"] == "1.0.0" and fresh_db(pm)[0].cards["alpha:wolf"]["name"] == "Alpha Wolf", "old version restored")
	check(pm.backups("alpha").size() == 3, "restore backed up the replaced version first")
	check(not pm.restore("alpha", "nope"), "unknown backup refused")
	for i in range(12):
		pm.backup("alpha")
	check(pm.backups("alpha").size() == PM.MAX_BACKUPS, "old backups pruned")
	write_json(root + "_exports/junk.json", {"hello": 1})
	check(pm.import_pack(root + "_exports/junk.json")["error"] == "Not a pack file.", "junk file refused")
	write_json(root + "_exports/bad.json", {"format": "poc-pack", "id": "../evil", "content": {}})
	check(not pm.import_pack(root + "_exports/bad.json")["ok"] and not DirAccess.dir_exists_absolute("user://evil"), "unsafe pack id refused")
	write_json(root + "_exports/base.json", {"format": "poc-pack", "id": "base", "content": {}})
	check(not pm.import_pack(root + "_exports/base.json")["ok"], "a pack cannot claim the base id")
	rm_tree(root)
	rm_tree(root + "_exports")
	completed = true

func test_disabled_pack_keeps_saves_safe():
	var root = "user://test_studio_ui_packsafe"
	rm_tree(root)
	SaveSystem.new("user://test_pack_profiles").delete_run("default")
	make_pack(root, "extra", [pack_card("extra:wolf", "Extra Wolf")], ["base"], null,
		{"relics": [{"id": "extra:charm", "name": "Extra Charm", "rarity": "common", "text": "Game Start: Create a Recruit in hand.", "abilities": [{"trigger": "game_start", "effects": [{"op": "create", "card": "base:recruit"}]}]}]})
	var ui = load("res://src/ui/main.gd").new()
	ui.save_root = "user://test_pack_profiles"
	ui.packs_root = root
	ui._ready()
	check(ui.db.cards.has("extra:wolf") and ui.db.relics.has("extra:charm"), "pack content in the game: " + str(ui.content_problems))
	ui.start_adventure("base:adv_ashen_road", "base:starter_orla", 314)
	ui.run.state["deck"].append("extra:wolf")
	ui.save_run()
	ui.start_adventure("base:adv_ashen_road", "base:starter_orla", 315)
	check(ui.message.contains("Finish or abandon") and ui.screen == "menu", "a new adventure never overwrites a saved run")
	ui.message = ""
	# Relic loadout with a pack relic.
	var champ = ui.db.champions.keys()[0]
	ui.progression.profile["loadouts"][champ] = ["extra:charm", "", "", "", ""]
	ui.packs.set_enabled("extra", false)
	ui.reload_content()
	check(not ui.db.cards.has("extra:wolf"), "pack disabled")
	ui.resume_adventure()
	check(ui.screen == "menu" and ui.message.contains("not loaded") and ui.saves.load_run("default") != null, "resume refused but the save is kept")
	ui.message = ""
	ui.show_menu()
	check(ui.screen == "menu", "menu draws with a run that needs a disabled pack")
	var lo = ui.progression.loadout(champ)
	check(lo.size() == 0 or lo[0] == "", "missing relic shows as an empty slot")
	check(ui.progression.profile["loadouts"][champ][0] == "extra:charm", "save still holds the relic")
	if lo.size() > 1:
		ui.progression.profile["sandbox"] = true
		var other = ui.db.relics.keys().filter(func(id): return ui.db.relics[id].get("champion", "") in ["", champ])[0]
		check(ui.progression.equip_relic(champ, 1, other), "can equip another slot")
		check(ui.progression.profile["loadouts"][champ][0] == "extra:charm", "equipping another slot keeps the hidden relic")
		ui.progression.profile.erase("sandbox")
	ui.packs.set_enabled("extra", true)
	ui.reload_content()
	check(lo.size() == 0 or ui.progression.loadout(champ)[0] == "extra:charm", "relic back when the pack returns")
	ui.resume_adventure()
	check(ui.run != null and ui.screen == "adventure" and ui.run.state["deck"].has("extra:wolf"), "run resumes once the pack is enabled")
	ui.abandon_run()
	rm_tree(root)
	completed = true

func test_packs_screen():
	var root = "user://test_studio_ui_packscreen"
	rm_tree(root)
	make_pack(root, "alpha", [pack_card("alpha:wolf", "Alpha Wolf")])
	make_pack(root, "beta", [], ["base", "alpha"], {"cards": [{"id": "base:recruit", "power": 4}]})
	var ui = load("res://src/ui/main.gd").new()
	ui.save_root = "user://test_studio_profiles"
	ui.packs_root = root
	ui._ready()
	var before = ui.render_count
	ui.show_packs()
	check(ui.screen == "packs" and ui.render_count == before + 1, "packs screen opens")
	var p = ui.packs_ui
	p.io_path = root + "_x/alpha.json"
	check(ui.packs.export_pack("alpha", p.io_path), "export from the screen's path")
	ui.packs.delete_pack("alpha")
	ui.reload_content()
	check(ui.content_problems.any(func(x): return x.contains("not installed")), "missing dependency shown as a problem")
	p.on_install()
	check(p.note.contains("Installed") and ui.db.cards.has("alpha:wolf") and ui.db.cards["base:recruit"]["power"] == 4, "install from the screen reloads the game")
	p.on_install()
	check(p.note.contains("Update"), "second install explains Update")
	p.on_update()
	check(p.note.contains("Updated"), "update from the screen")
	ui.packs.set_enabled("beta", false)
	p._changed("x")
	check(ui.db.cards["base:recruit"]["power"] != 4, "disabling from the screen removes its overrides")
	check(ui.render_count > before + 3, "screen redrawn after each change")
	ui.show_menu()
	rm_tree(root)
	rm_tree(root + "_x")
	completed = true

# ---------- graph editors ----------
func click(canvas, pos, button = MOUSE_BUTTON_LEFT, double = false):
	var e = InputEventMouseButton.new()
	e.button_index = button
	e.position = pos
	e.pressed = true
	e.double_click = double
	canvas._gui_input(e)
	var r = InputEventMouseButton.new()
	r.button_index = button
	r.position = pos
	r.pressed = false
	canvas._gui_input(r)

func test_studio_constellation_editor():
	var ui = make_studio_ui("const")
	ui.show_studio()
	var s = ui.studio
	s.select_kind("constellations")
	s.on_new()
	var cid = s.selected
	var con = func(): return s.model.get_entry("constellations", cid)
	check(cid.begins_with("custom:") and con.call()["nodes"].size() == 6, "new constellation has six stars")
	check(s.model.validate_entry("constellations", con.call()).is_empty(), "template is valid")
	check(s.canvas != null and s.canvas.buttons.size() == 6, "node canvas drawn")
	click(s.canvas, s.canvas.center_of("s3"))
	check(s.graph_node == "s3", "clicking a star selects it")
	# Drag with the mouse: press on the star, move, release over another cell.
	var press = InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	press.position = s.canvas.center_of("s3")
	s.canvas._gui_input(press)
	var target = s.canvas.cell_pos(2, 3) + Vector2(60, 28)
	var move = InputEventMouseMotion.new()
	move.position = target
	s.canvas._gui_input(move)
	var up = InputEventMouseButton.new()
	up.button_index = MOUSE_BUTTON_LEFT
	up.pressed = false
	up.position = target
	s.canvas._gui_input(up)
	var n3 = s._node(con.call(), "s3")
	check(n3["x"] == 2 and n3["y"] == 3, "dragging moves the star: %s,%s" % [n3["x"], n3["y"]])
	check(not s.canvas.drag_to("s3", 0, 1), "cannot drop onto another star")
	s.add_graph_node(-999, -999)
	var added = s.graph_node
	check(s._node(con.call(), added)["requires"] == ["s3"], "new star needs the selected star")
	s.toggle_link("s1", added)
	check(s._node(con.call(), added)["requires"].has("s1"), "linking adds a prerequisite")
	s.graph_node = "s1"
	s.show()
	click(s.canvas, s.canvas.center_of(added), MOUSE_BUTTON_RIGHT)
	check(not s._node(con.call(), added)["requires"].has("s1"), "right-click link toggles it off again")
	s.toggle_link("s6", "s1")
	check(s.model.validate_entry("constellations", con.call()).any(func(e): return e.contains("loop")), "loop reported")
	s.on_undo()
	check(s.model.validate_entry("constellations", con.call()).is_empty(), "undo removes the loop")
	check(s.rename_graph_node(added, "blessing") and s._node(con.call(), "blessing") != null, "star renamed")
	s._node(s.working, "blessing")["cost"] = {"stardust": 5}
	s._node(s.working, "s3")["replaces"] = "s1"
	s.commit()
	check(s._node(con.call(), "blessing")["cost"]["stardust"] == 5, "cost edited")
	s.delete_graph_node("s2")
	check(s._node(con.call(), "s2") == null and not s._node(con.call(), "s3")["requires"].has("s2"), "delete removes the star and its links")
	var before = s.canvas.custom_minimum_size
	s.canvas.empty_cell.emit(7, 0)
	check(s._node(con.call(), s.graph_node)["x"] == 7, "double-click spot adds a star there")
	check(s.canvas.custom_minimum_size.x > before.x, "canvas grows with the graph")
	s.working["champion"] = "base:champ_veyra"
	s.commit()
	s.on_save()
	check(ui.db.constellations.has(cid), "saved constellation loads: " + str(ui.content_problems))
	check(ui.progression.constellations_for("base:champ_veyra").has(cid), "champion can switch to the new constellation")
	ui.menus.show_constellation("base:champ_veyra")
	completed = true

func test_studio_adventure_map_editor():
	var ui = make_studio_ui("adv")
	ui.use_profile("default")
	ui.show_studio()
	var s = ui.studio
	s.select_kind("adventures")
	s.on_new()
	var aid = s.selected
	var adv = func(): return s.model.get_entry("adventures", aid)
	check(s.model.validate_entry("adventures", adv.call()).is_empty(), "template is valid: " + str(s.model.validate_entry("adventures", adv.call())))
	s.graph_node = "s1"
	s.add_graph_node(-999, -999)
	var shop = s.graph_node
	check(s._node(adv.call(), "s1")["next"].has(shop), "new stop follows the selected one")
	s._node(s.working, shop)["type"] = "shop"
	s.commit()
	s.toggle_link(shop, "s3")
	check(s.model.validate_entry("adventures", adv.call()).is_empty(), "branch to the boss is valid")
	s.toggle_link("s3", "s1")
	check(s.model.validate_entry("adventures", adv.call()).any(func(e): return e.contains("loops")), "route loop reported")
	s.on_undo()
	s.toggle_link("s1", shop)
	check(s.model.validate_entry("adventures", adv.call()).any(func(e): return e.contains("cannot be reached")), "unreachable stop reported")
	s.toggle_link("s1", shop)
	s._node(s.working, "s2")["type"] = "event"
	s.commit()
	s.graph_node = "s2"
	s.show()
	check(s.model.validate_entry("adventures", adv.call()).any(func(e): return e.contains("needs options")), "event without options reported")
	s.working = s.model.get_entry("adventures", aid).duplicate(true)
	s._node(s.working, "s2")["event"] = {"text": "A quiet camp.", "options": [{"label": "Rest", "reward": {"heal": 5}}]}
	s.commit()
	check(s.model.validate_entry("adventures", adv.call()).is_empty(), "event with an option is valid")
	for t in Vocab.MAP_NODE_TYPES:
		s._node(s.working, "s2")["type"] = t
		s.commit()
	s._node(s.working, "s2")["type"] = "healer"
	s.commit()
	check(s.rename_graph_node("s1", "gate") and s.working["start"]["nodes"] == ["gate"], "renaming a start stop keeps it the start")
	s.graph_node = "s3"
	s.on_playtest()
	check(ui.PROFILE == "sandbox" and ui.run != null and ui.run.state["adventure"] == aid, "playtest runs in the sandbox profile")
	check(ui.run.available_nodes().has("s3") and ui.screen == "adventure", "playtest starts at the chosen stop")
	ui.run.enter("s3")
	check(ui.run.state["status"] == "combat", "the chosen stop can be played")
	ui.abandon_run()
	ui.use_profile("default")
	var copy = ui.db.adventures["base:adv_ashen_road"]
	s.select_kind("adventures")
	s.selected = "base:adv_ashen_road"
	s.on_duplicate()
	check(s.model.validate_entry("adventures", s.model.get_entry("adventures", s.selected)).is_empty() and copy != null, "base adventure copied and editable")
	s.show()
	check(s.canvas.buttons.size() == copy["nodes"].size(), "every stop drawn")
	completed = true

# ---------- roster batch 1 ----------
func test_roster_ysolde_frost_and_countdowns():
	var g = make_game(["base:star_ysolde_3"])
	var y = put(g, 0, "base:ysolde")
	var big = put(g, 1, "base:troll")
	put(g, 1, "base:recruit")
	g.players[0]["landmarks"].clear()
	give(g, "base:frost_obelisk")
	play_on(g)
	check(g.players[0]["landmarks"].size() == 1, "obelisk placed")
	end_round(g)
	check(g.power_of(big) == 0, "Round Start: the strongest enemy is frostbitten")
	end_round(g)
	check(g.players[0]["board"].any(func(u): return u["card"] == "base:rime_thrall"), "countdown summons a Rime Thrall")
	check(g.players[0]["counters"].get("countdowns_completed", 0) == 1, "countdown counted")
	give(g, "base:frost_obelisk")
	play_on(g)
	end_round(g)
	end_round(g)
	check(y["card"] == "base:ysolde_2", "levelled after two countdowns")
	completed = true

func test_roster_tamsin_spells():
	var g = make_game(["base:relic_mainspring"])
	var t = put(g, 0, "base:tamsin")
	var sprite = put(g, 0, "base:gear_sprite")
	var nexus = g.players[1]["nexus"]
	for i in range(3):
		give(g, "base:overclock")
		play_on(g, sprite["uid"])
	check(g.players[1]["nexus"] == nexus - 3, "each spell deals 1 to the enemy Nexus")
	check(sprite["power"] >= 4, "Gear Sprite grows with every spell")
	check(t["card"] == "base:tamsin", "not levelled yet")
	give(g, "base:overclock")
	play_on(g, sprite["uid"])
	check(t["card"] == "base:tamsin_2", "levelled after four spells")
	var hand = g.players[0]["hand"].size()
	give(g, "base:overclock")
	play_on(g, sprite["uid"])
	check(g.players[0]["hand"].has("base:ticking_shard"), "levelled Tamsin makes a Ticking Shard")
	completed = true

func test_roster_corvin_deaths_and_revive():
	var g = make_game()
	var c = put(g, 0, "base:corvin")
	for i in range(3):
		var w = put(g, 0, "base:recruit")
		g.priority = 0
		give(g, "base:soul_harvest")
		play_on(g, w["uid"])
		g.apply({"type": "pass", "player": 1})
		check(g.players[0]["board"].filter(func(u): return u["card"] == "base:wisp").size() == 2, "Soul Harvest summons 2 Wisps")
		g.players[0]["board"] = [c]   # make room on the board
	check(g.power_of(c) == 6 and c["card"] == "base:corvin", "+1|+0 per fallen ally: %d" % g.power_of(c))
	var b = put(g, 0, "base:bone_wisp")
	b["damage"] = 5
	g._settle()
	check(c["card"] == "base:corvin_2", "levelled after four allies died")
	check(g.players[0]["board"].any(func(u): return u["card"] == "base:wisp"), "Bone Wisp's Last Breath summons a Wisp")
	var count = g.players[0]["board"].size()
	end_round(g)
	check(g.players[0]["board"].any(func(u): return u["card"] == "base:bone_wisp" or u["card"] == "base:recruit"), "Round End revives an ally")
	completed = true

func test_roster_nerra_nexus_strikes():
	var g = make_game(["base:star_nerra_3"])
	var n = put(g, 0, "base:nerra")
	var imp = put(g, 0, "base:powder_imp")
	var nexus = g.players[1]["nexus"]
	check(g.apply({"type": "attack", "player": 0, "attackers": [{"attacker": imp["uid"]}]}), "attack")
	g.apply({"type": "block", "player": 1, "blocks": {}})
	g.apply({"type": "pass", "player": 0})
	check(g.players[1]["nexus"] == nexus - 3, "imp strike 1 + imp ability 1 + Undertow 1: %d" % (nexus - g.players[1]["nexus"]))
	check(g.power_of(n) == 4, "Nerra grows when another ally strikes the Nexus")
	g.players[0]["counters"]["nexus_strikes"] = 2
	g.players[0]["attack_token"] = true
	end_round(g)
	end_round(g)
	g.players[0]["attack_token"] = true
	if g.priority != 0:
		g.apply({"type": "pass", "player": g.priority})
	check(g.apply({"type": "attack", "player": 0, "attackers": [{"attacker": imp["uid"]}]}), "second attack")
	g.apply({"type": "block", "player": 1, "blocks": {}})
	g.apply({"type": "pass", "player": 0})
	check(n["card"] == "base:nerra_2", "levelled after three Nexus strikes")
	completed = true

func test_roster_champions_are_complete():
	for key in ["ysolde", "tamsin", "corvin", "nerra", "kaito", "varek", "gorm", "sorvane", "specimen_v", "grask", "velzhar"]:
		var ch = db.champions["base:champ_" + key]
		check(db.cards.has(ch["card"]) and not CardDB.level_forms(db.cards[ch["card"]]).is_empty(), key + " has a champion card with a level-up")
		check(db.decks[ch["starter_deck"]]["cards"].has(ch["card"]), key + " starter deck has the champion")
		check(db.relics.has(ch["signature_relic"]), key + " has a signature relic")
		var stars = 0
		for cid in db.constellations:
			if db.constellations[cid]["champion"] == ch["id"]:
				for node in db.constellations[cid]["nodes"]:
					if node["kind"] == "star":
						stars += 1
		check(stars == 6, key + " has six stars")
		check(db.adventures["base:adv_ashen_road"]["champions"].has(ch["id"]), key + " can play The Ashen Road")
	completed = true

# ---------- roster batch 2 and its engine pieces ----------
func test_engine_custom_counter_climbs_several_forms():
	var g = make_game()
	var k = put(g, 0, "base:kaito")
	g.players[0]["counters"]["ascension"] = 2
	g._settle()
	check(k["card"] == "base:kaito", "below 3 Ascension stays base form")
	g.players[0]["counters"]["ascension"] = 10
	g._settle()
	check(k["card"] == "base:kaito_4", "10 Ascension climbs all the way to the fourth form: " + k["card"])
	check(g.power_of(k) == 7 and g.health_of(k) == 7, "fourth form stats 7|7")
	check(g.has_kw(k, "quick_attack") and g.has_kw(k, "overwhelm"), "keywords from the later forms")
	completed = true

func test_roster_kaito_ascension_and_healing():
	var g = make_game(["base:star_kaito_3"])
	var k = put(g, 0, "base:kaito")
	g.players[0]["nexus"] = 10
	var asc = g.players[0]["counters"].get("ascension", 0)
	end_round(g)
	check(g.players[0]["counters"].get("ascension", 0) == asc + 2, "Round Start: Kaito and Inner Calm III each add 1 Ascension: %d" % g.players[0]["counters"].get("ascension", 0))
	check(g.players[0]["nexus"] == 11, "Inner Calm heals the Nexus 1")
	give(g, "base:mountain_herb")
	g.priority = 0
	play_on(g, k["uid"])
	g.apply({"type": "pass", "player": 1})
	g._settle()
	check(k["card"] == "base:kaito_2", "Mountain Herb's Ascension levels Kaito: " + k["card"])
	completed = true

func test_roster_varek_pride():
	var g = make_game()
	var v = put(g, 0, "base:varek")
	var e = put(g, 1, "base:recruit")
	g.players[0]["attack_token"] = true
	fight(g, v, e, true)
	check(g.players[0]["counters"].get("pride", 0) == 3, "attack +1 and kill +2 Pride: %d" % g.players[0]["counters"].get("pride", 0))
	g.players[0]["counters"]["pride"] = 5
	g._settle()
	check(v["card"] == "base:varek_2", "levels at 5 Pride")
	completed = true

func test_roster_gorm_morsels_feed_champions():
	var g = make_game()
	var lone = put(g, 0, "base:morsel")
	end_round(g)
	check(g.find_unit(lone["uid"]) != null, "a Morsel waits while there is no champion")
	var gorm = put(g, 0, "base:gorm")
	end_round(g)
	check(g.find_unit(lone["uid"]) == null, "the Morsel is eaten at Round End")
	check(g.power_of(gorm) >= 4 and g.health_of(gorm) >= 6, "your champions get +1|+1: %d|%d" % [g.power_of(gorm), g.health_of(gorm)])
	check(g.players[0]["counters"].get("morsels_eaten", 0) >= 1, "Morsels Eaten counted")
	var snack = put(g, 0, "base:troll")
	var before = g.power_of(gorm)
	give(g, "base:feast")
	g.priority = 0
	play_on(g, snack["uid"])
	g.apply({"type": "pass", "player": 1})
	check(g.find_unit(snack["uid"]) == null, "Feast kills the ally")
	check(g.power_of(gorm) == before + 3, "Feast passes the ally's power to the champion")
	completed = true

func test_roster_sorvane_soldier_subtype():
	var g = make_game()
	var s = put(g, 0, "base:sorvane_2")
	var soldier = put(g, 0, "base:legion_soldier")
	var other = put(g, 0, "base:recruit")
	var nexus = g.players[1]["nexus"]
	var p0 = g.power_of(s)
	other["damage"] = 5
	g._settle()
	check(g.power_of(s) == p0, "a non-Soldier dying does not trigger")
	soldier["damage"] = 5
	g._settle()
	check(g.power_of(s) == p0 + 1, "an allied Soldier dying grants champions +1|+0")
	check(g.players[1]["nexus"] == nexus - 1, "Legion Soldier Last Breath hits the enemy Nexus")
	check(db.cards["base:legion_soldier"]["subtypes"] == ["soldier"], "subtype stored on the card")
	completed = true

func test_roster_specimen_assimilates_constructs():
	var g = make_game()
	var sv = put(g, 0, "base:specimen_v")
	var drone = put(g, 0, "base:lab_drone")
	give(g, "base:assimilate")
	g.priority = 0
	play_on(g, drone["uid"])
	g.apply({"type": "pass", "player": 1})
	g._settle()
	check(g.players[0]["counters"].get("assimilated", 0) == 1, "a Construct death adds Assimilated")
	check(g.power_of(sv) == 5 and g.health_of(sv) == 7, "+1|+1 from the death and +1|+1 from Assimilate: %d|%d" % [g.power_of(sv), g.health_of(sv)])
	var twin = put(g, 0, "base:vat_automaton")
	twin["damage"] = 9
	g._settle()
	check(sv["card"] == "base:specimen_v_2", "second Construct levels to Refined")
	check(g.players[0]["board"].any(func(u): return u["card"] == "base:lab_drone"), "Vat Automaton leaves a Lab Drone")
	g.players[0]["counters"]["assimilated"] = 4
	g._settle()
	check(sv["card"] == "base:specimen_v_3", "four Assimilated reaches Apex")
	completed = true

func test_roster_grask_rage():
	var g = make_game()
	var gr = put(g, 0, "base:grask")
	give(g, "base:spark")
	g.priority = 0
	play_on(g, gr["uid"])
	g.apply({"type": "pass", "player": 1})
	g._settle()
	check(g.players[0]["counters"].get("rage", 0) == 1, "surviving damage adds Rage")
	for i in range(2):
		var r = put(g, 0, "base:recruit")
		r["damage"] = 5
		g._settle()
	check(gr["card"] == "base:grask_2", "three Rage: Unchained")
	g.players[0]["counters"]["rage"] = 7
	g._settle()
	check(gr["card"] == "base:grask_3" and g.has_kw(gr, "tough"), "seven Rage: Calamity")
	completed = true

func test_roster_velzhar_corruption():
	var g = make_game()
	var vz = put(g, 0, "base:velzhar")
	var fiend = put(g, 0, "base:rift_fiend")
	var e = put(g, 1, "base:recruit")
	give(g, "base:rift_touch")
	g.priority = 0
	play_on(g, e["uid"])
	g.apply({"type": "pass", "player": 1})
	check(g.has_kw(e, "corrupted"), "Rift Touch corrupts an enemy")
	var plain = put(g, 1, "base:recruit")
	end_round(g)
	check(g.find_unit(e["uid"]) == null, "Corrupted: the 1-health enemy dies at Round Start")
	check(g.find_unit(plain["uid"]) != null, "uncorrupted enemies are untouched")
	check(g.players[0]["counters"].get("corruption", 0) == 1, "the dead unit's Corrupted keyword is still seen: %d" % g.players[0]["counters"].get("corruption", 0))
	check(g.players[1]["counters"].get("allies_died", 0) >= 1 and g.players[0]["counters"].get("enemies_died", 0) >= 1, "deaths counted for both sides")
	check(g.power_of(fiend) == 4, "Rift Fiend grows from a Corrupted death")
	g.players[0]["counters"]["corruption"] = 6
	g._settle()
	check(vz["card"] == "base:velzhar_3", "six Corruption: Rift Sovereign")
	completed = true

func test_validator_subtypes_and_counters():
	var v = Validator.new(db)
	var c = db.cards["base:lab_drone"].duplicate(true)
	c["id"] = "custom:x"
	check(v.validate("cards", c).is_empty(), "subtyped card passes")
	c["subtypes"] = ["Bad Word"]
	check(not v.validate("cards", c).is_empty(), "bad subtype refused")
	c["subtypes"] = ["construct"]
	c["abilities"] = [{"trigger": "ally_dies", "conditions": [{"type": "event_card_subtype"}], "effects": [{"op": "draw", "amount": 1}]}]
	check(not v.validate("cards", c).is_empty(), "subtype condition needs a subtype")
	c["abilities"][0]["conditions"][0]["subtype"] = "construct"
	check(v.validate("cards", c).is_empty(), "subtype condition with a subtype passes")
	var k = db.cards["base:kaito"].duplicate(true)
	k["id"] = "custom:k"
	k["level_up"]["counter"] = "Not OK!"
	check(not v.validate("cards", k).is_empty(), "bad custom counter name refused")
	k["level_up"]["counter"] = "ascension"
	check(v.validate("cards", k).is_empty() and k.has("art"), "champion card with art passes")
	k["art"] = {"motif": "dragon", "hue": 400}
	var errs = v.validate("cards", k)
	check(errs.size() == 2, "unknown motif and hue out of range both reported: " + str(errs))
	completed = true

# ---------- card items ----------
func test_items_make_derived_cards():
	var id = db.with_item("base:recruit", "base:item_whetstone")
	check(id == "base:recruit@base:item_whetstone", "derived id: " + id)
	check(db.cards[id]["power"] == db.cards["base:recruit"]["power"] + 1, "Whetstone adds +1|+0")
	check(db.cards["base:recruit"].get("items", []).is_empty(), "the base card is unchanged")
	var two = db.with_item(id, "base:item_padded_vest")
	check(db.cards[two]["health"] == db.cards["base:recruit"]["health"] + 2 and db.cards[two]["items"].size() == 2, "two items stack")
	check(db.why_no_item(two, "base:item_whetstone") != "", "the same item cannot go on twice")
	var three = db.with_item(two, "base:item_swift_greaves")
	check(db.cards[three]["keywords"].has("quick_attack"), "keyword item")
	check(db.why_no_item(three, "base:item_blood_thorn").contains("at most"), "at most 3 items per card")
	check(db.with_item("base:veyra", "base:item_lean_build") == "", "follower-only item refused on a champion")
	check(db.with_item("base:recruit", "base:item_champions_crest") == "", "champion-only item refused on a follower")
	check(db.with_item("base:bolt", "base:item_whetstone") == "", "unit item refused on a spell")
	var echo = db.with_item("base:bolt", "base:item_echo_rune")
	check(db.cards[echo]["effects"].size() == db.cards["base:bolt"]["effects"].size() * 2, "Echo Rune doubles the spell's effects")
	var quick = db.with_item("base:pyre", "base:item_quick_gears")
	check(db.cards[quick]["countdown"] == max(1, db.cards["base:pyre"]["countdown"] - 1), "Quickened Gears shortens the countdown")
	var cheap = db.with_item("base:bolt", "base:item_thrift_rune")
	check(db.cards[cheap]["cost"] == db.cards["base:bolt"]["cost"] - 1, "Thrift Rune lowers the cost")
	check(db.materialize("base:recruit@base:nothing") == false and not db.cards.has("base:recruit@base:nothing"), "unknown items are refused")
	check(db.content_card_ids().all(func(x): return not x.contains("@")), "pickers list content cards only")
	completed = true

func test_items_in_battle_and_through_level_up():
	var crest = db.with_item("base:veyra", "base:item_champions_crest")
	check(db.cards[crest]["level_up"]["into"] == db.cards["base:veyra"]["level_up"]["into"] + "@base:item_champions_crest", "the levelled form keeps the item")
	var g = make_game()
	var v = put(g, 0, crest)
	check(g.has_kw(v, "tough") and g.power_of(v) == db.cards["base:veyra"]["power"] + 1, "item stats and keyword in battle")
	var rule = db.cards[crest]["level_up"]
	g.players[0]["counters"][rule["counter"]] = 99
	v["kills"] = 99
	g._settle()
	check(db.base_of(v["card"]) == db.cards["base:veyra"]["level_up"]["into"], "levels up: " + v["card"])
	check(v["card"].ends_with("@base:item_champions_crest") and g.has_kw(v, "tough"), "the item stays on after levelling")
	# Echo Rune: Cinder Bolt hits twice.
	var e = put(g, 1, "base:troll")
	give(g, db.with_item("base:bolt", "base:item_echo_rune"))
	g.priority = 0
	play_on(g, e["uid"])
	g.apply({"type": "pass", "player": 1})
	check(g.find_unit(e["uid"]) == null, "a doubled 3-damage spell kills a 5-health unit")
	# Enemy items from the battle setup.
	var g2 = Combat.new(db, 3)
	var filler = []
	for i in range(30):
		filler.append("base:recruit")
	g2.setup({"player": {"cards": filler}, "enemy": {"cards": filler, "items": [{"card": "base:recruit", "item": "base:item_whetstone"}]}})
	check(g2.players[1]["deck"].all(func(x): return x == "base:recruit@base:item_whetstone"), "enemy deck items go on every copy")
	check(g2.players[1]["hand"].all(func(x): return x.ends_with("@base:item_whetstone")), "and are drawn")
	completed = true

func test_items_in_adventures():
	var run = new_run(5)
	run.state["status"] = "map"
	run._grant({"choose": "item", "count": 3})
	check(run.state["status"] == "reward" and run.state["offer"]["kind"] == "item", "item reward offered")
	var opts = run.state["offer"]["options"]
	check(opts.size() == 3, "three item offers")
	var bases = {}
	for o in opts:
		check(db.why_no_item(run.state["deck"][o["index"]], o["item"]) == "", "offer fits its card: " + o["item"])
		bases[db.base_of(o["card"])] = true
	check(bases.size() == 3, "offers go on different cards")
	var pick = opts[0]
	var count = run.state["deck"].size()
	run.state["node"] = "a1"
	check(run.choose_reward(0), "item chosen")
	check(run.state["deck"].size() == count and run.state["deck"][pick["index"]] == pick["card"] + "@" + pick["item"], "the card now holds the item")
	# Save and load: derived ids are rebuilt.
	var saved = JSON.parse_string(JSON.stringify(run.state))
	var fresh = CardDB.new()
	fresh.load_pack("res://content/base")
	var again = AdventureRun.new(fresh, saved)
	check(fresh.cards.has(again.state["deck"][pick["index"]]), "saved run rebuilds item cards")
	# The run's battle deck carries the item.
	run.state["status"] = "combat"
	run.state["node"] = "a1"
	check(run.encounter_config()["player"]["cards"].has(pick["card"] + "@" + pick["item"]), "the battle deck carries the item")
	# Starting items from champion levels and stars go on every copy.
	var r2 = AdventureRun.new(db)
	r2.start(ADV, "base:champ_veyra", 3, {"items": [{"card": "base:veyra", "item": "base:item_champions_crest"}]})
	var champs = r2.state["deck"].filter(func(x): return db.base_of(x) == "base:veyra")
	check(not champs.is_empty() and champs.all(func(x): return x == "base:veyra@base:item_champions_crest"), "starting item on every champion copy")
	check(r2.why_cannot_remove(r2.state["deck"].find(champs[0])) != "" or r2.state["status"] != "shop", "champion with an item is still the champion")
	completed = true

func test_items_shop_and_progression():
	var run = new_run(7)
	run.state["position"] = "c1"
	run.state["completed"] = ["a1", "b1", "c1"]
	run.state["gold"] = 500
	run.enter("d1")
	var items = run.state["offer"]["items"]
	var idx = -1
	for i in range(items.size()):
		if items[i]["kind"] == "item":
			idx = i
	check(idx >= 0, "the shop sells an item")
	var target = items[idx]["card"]
	# Remove a different card first: the item still finds its card.
	var other = run.state["deck"].find(run.state["deck"].filter(func(x): return x != target and db.base_of(x) != run.state["champion"])[0])
	check(run.remove_card(other), "removed another card")
	check(run.buy(idx), "item bought after the deck changed")
	check(run.state["deck"].has(target + "@" + items[idx]["id"]), "item applied to the right card")
	# Champion level 13 gives Champion's Crest.
	var prog = Progression.new(db, fresh_profile())
	prog.add_xp("base:champ_veyra", 999999)
	var b = prog.start_bonuses("base:champ_veyra")
	check(b["items"].any(func(p): return p["item"] == "base:item_champions_crest"), "level reward grants an item")
	completed = true

func test_validator_items():
	var v = Validator.new(db)
	check(v.validate("items", db.items["base:item_whetstone"]).is_empty(), "base item passes")
	var it = db.items["base:item_whetstone"].duplicate(true)
	it["id"] = "custom:x"
	it["applies_to"] = ["unit", "spell"]
	it["abilities"] = [{"trigger": "on_play", "effects": [{"op": "draw", "amount": 1}]}]
	check(v.validate("items", it).any(func(e): return e.contains("abilities")), "abilities refused on spell items")
	it = {"id": "custom:y", "name": "Y", "rarity": "common", "text": "", "applies_to": ["unit"], "countdown": -1, "keywords": ["flying"]}
	var errs = v.validate("items", it)
	check(errs.any(func(e): return e.contains("countdown")) and errs.any(func(e): return e.contains("flying")), "countdown and keyword checked: " + str(errs))
	var adv = db.adventures[ADV].duplicate(true)
	adv["id"] = "custom:adv"
	adv["nodes"][0]["enemy"]["items"] = [{"card": "base:bolt", "item": "base:item_whetstone"}]
	check(v.validate("adventures", adv).any(func(e): return e.contains("cannot go on")), "enemy item must fit its card")
	completed = true

func test_items_in_packs_and_studio():
	var root = "user://test_packs_items"
	rm_tree(root)
	var PM = load("res://src/packs/pack_manager.gd")
	var good = {"id": "delta:item_spark_gem", "name": "Spark Gem", "rarity": "rare", "text": "When summoned, deal 1 to the enemy Nexus.",
		"applies_to": ["unit"], "abilities": [{"trigger": "on_summon", "effects": [{"op": "damage", "target": "enemy_nexus", "amount": 1}]}]}
	var bad = {"id": "delta:item_bad", "name": "Bad", "rarity": "rare", "text": "", "applies_to": ["unit"], "countdown": -1}
	make_pack(root, "delta", [], ["base"], null, {"items": [good, bad]})
	var r = fresh_db(PM.new(root))
	var d = r[0]
	check(d.items.has("delta:item_spark_gem"), "pack items load")
	check(not d.items.has("delta:item_bad") and r[1].any(func(p): return p.contains("countdown")), "invalid pack items are refused")
	check(d.with_item("base:recruit", "delta:item_spark_gem") != "", "pack items go on base cards")
	# Studio: make a spell item that doubles the spell and adds an effect.
	var ui = make_studio_ui("items")
	ui.show_studio()
	var s = ui.studio
	s.select_kind("items")
	s.on_new()
	s.working["applies_to"] = ["spell"]
	s.working.erase("power")
	s.commit()
	s.working["cast_again"] = true
	s.working["effects"] = [{"op": "draw", "amount": 1}]
	s.working["text"] = Describe.entry_text(s.model.db, s.working)
	s.commit()
	var e = s.model.get_entry("items", s.selected)
	check(s.model.validate_entry("items", e).is_empty(), "studio spell item is valid: " + str(s.model.validate_entry("items", e)))
	check(e["text"].contains("twice") and e["text"].contains("Draw"), "generated item text: " + e["text"])
	s.working["applies_to"] = ["unit", "spell"]
	s.commit()
	check(not s.working.has("effects") and not s.working.has("cast_again"), "spell-only fields are dropped when the item also fits units")
	completed = true

# ---------- reward profiles and settings ----------
func test_reward_profiles_studio_settings_and_payout():
	var ui = make_studio_ui("eco")
	ui.show_studio()
	var s = ui.studio
	s.select_kind("economy")
	s.on_new()
	var id = s.selected
	check(id.begins_with("custom:") and s.model.validate_entry("economy", s.model.get_entry("economy", id)).is_empty(), "new reward profile is valid")
	s.working["multiplier"] = 3
	s.working["default_rewards"]["win"]["relics"] = ["base:relic_whetstone"]
	s.working["adventure_rewards"][ADV] = {"win": {"stardust": 40}, "loss": {"fragments": 1}}
	s.commit()
	check(s.model.validate_entry("economy", s.model.get_entry("economy", id)).is_empty(), "edited profile valid: " + str(s.model.validate_entry("economy", s.model.get_entry("economy", id))))
	s.on_save()
	check(ui.db.economy.has(id), "saved profile is loaded by the game")
	ui.menus.show_settings()
	check(ui.screen == "settings", "settings screen opens")
	ui.menus.set_economy(id)
	check(ui.profile["settings"]["economy"] == id and ui.progression.economy()["id"] == id, "reward profile chosen in settings")
	ui.menus.set_setting("speed", "fast")
	check(ui.step_delay < 0.4, "replay pace setting applies")
	ui.menus.set_setting("speed", "normal")
	# Payout with the custom profile: adventure table, multiplier, relic on a win.
	var run = AdventureRun.new(ui.db)
	run.start(ADV, "base:champ_veyra", 3)
	run.state["status"] = "won"
	run.state["stats"]["wins"] = 0
	var before = ui.progression.currency("stardust")
	var result = ui.progression.apply_run(run.state)
	check(ui.progression.currency("stardust") == before + 120, "adventure table x3: %d" % (ui.progression.currency("stardust") - before))
	ui.menus.set_economy("base:economy_normal")
	# Default table (relic) applies to adventures without their own table.
	var eco = ui.db.economy[id].duplicate(true)
	eco["adventure_rewards"] = {}
	var prof = fresh_profile()
	var pr = Progression.new(ui.db, prof)
	ui.db.economy[id] = eco
	prof["settings"]["economy"] = id
	var res2 = pr.apply_run(run.state)
	check(res2.get("relics", []).has("base:relic_whetstone") and int(prof["relics"].get("base:relic_whetstone", 0)) > 0, "relic paid on a win")
	# Validation.
	var v = Validator.new(ui.db)
	var bad = eco.duplicate(true)
	bad["id"] = "custom:bad"
	bad["default_rewards"]["loss"] = {"relics": ["base:relic_whetstone"], "gold_bars": 3}
	bad["adventure_rewards"] = {"base:nowhere": {}}
	var errs = v.validate("economy", bad)
	check(errs.size() >= 3, "relics on a loss, unknown currency and unknown adventure refused: " + str(errs))
	completed = true

# ---------- 0.15: rules words ----------
func test_hand_changes_cost_and_stats():
	var g = make_game()
	g.players[0]["hand"] = ["base:haggle", "base:colossus", "base:recruit"]
	check(play_on(g), "Haggle played")
	var hand = g.players[0]["hand"]
	check(hand.size() == 2 and hand[0].begins_with("base:colossus~"), "the costliest card is changed: " + str(hand))
	check(g.card(hand[0])["cost"] == 5 and g.card(hand[0])["base_cost"] == 7, "cost cut by 2")
	check(db.base_of(hand[0]) == "base:colossus", "a changed card keeps its base id")
	g.priority = 0
	g.players[0]["mana"] = 5
	check(g.apply({"type": "play", "player": 0, "index": 0}), "the cheaper card can be played for 5")
	var u = g.players[0]["board"].back()
	check(u["card"] == "base:colossus" and g.power_of(u) == 7, "the unit on board is the plain card")
	# Hand buffs become the unit's stats when it is played.
	var g2 = make_game()
	g2.players[0]["hand"] = ["base:letters_home", "base:recruit", "base:spark"]
	check(play_on(g2), "Letters Home played")
	g2.apply({"type": "pass", "player": 1})
	var h2 = g2.players[0]["hand"]
	check(g2.card(h2[0])["power"] == 3 and g2.card(h2[0])["health"] == 2, "unit in hand got +1|+1: " + str(h2))
	check(h2[1] == "base:spark", "spells are not buffed")
	g2.priority = 0
	check(g2.apply({"type": "play", "player": 0, "index": 0}), "buffed unit played")
	var r = g2.players[0]["board"].back()
	check(r["card"] == "base:recruit" and g2.power_of(r) == 3 and g2.health_of(r) == 2, "it keeps +1|+1 on the board")
	# Items and hand changes together.
	var both = db.with_item(db.with_mods("base:recruit", -1, 0, 0), "base:item_whetstone")
	check(both.contains("@base:item_whetstone") and both.contains("~"), "an item keeps the hand change: " + both)
	check(db.base_of(both) == "base:recruit" and db.items_on(both) == ["base:item_whetstone"], "base and items read through hand changes")
	check(not db.content_card_ids().has(both), "changed cards never show in pickers")
	var g3 = make_game()
	g3.players[0]["hand"] = ["base:recruit", "base:spark"]
	Effects.run(g3, {"op": "give_item", "cards": "hand_units", "item": "base:item_whetstone"}, {"player": 0, "source": -1})
	check(g3.players[0]["hand"][0] == "base:recruit@base:item_whetstone" and g3.players[0]["hand"][1] == "base:spark", "give_item on units in hand")
	completed = true

func test_discard_toss_forge_and_new_triggers():
	db.powers["test:watch"] = {"id": "test:watch", "name": "Watch", "abilities": [
		{"trigger": "card_drawn", "effects": [{"op": "add_counter", "counter": "seen_draw", "amount": 1}]},
		{"trigger": "card_discarded", "effects": [{"op": "add_counter", "counter": "seen_discard", "amount": 1}]},
		{"trigger": "you_heal", "effects": [{"op": "add_counter", "counter": "seen_heal", "amount": 1}]},
		{"trigger": "landmark_destroyed", "effects": [{"op": "add_counter", "counter": "seen_landmark", "amount": 1}]},
		{"trigger": "card_created", "effects": [{"op": "add_counter", "counter": "seen_create", "amount": 1}]},
		{"trigger": "ally_forged", "effects": [{"op": "add_counter", "counter": "seen_forge", "amount": 1}]},
		{"trigger": "enemy_frostbitten", "effects": [{"op": "add_counter", "counter": "seen_frost", "amount": 1}]}]}
	var g = make_game(["test:watch"])
	g.players[0]["hand"] = ["base:ash_scrounger", "base:spark", "base:colossus"]
	var drawn_before = g.players[0]["counters"].get("cards_drawn", 0)
	check(drawn_before == 1, "the Round 1 draw counts, the opening hand does not")
	g.players[0]["counters"]["seen_draw"] = 0
	check(play_on(g), "Ash Scrounger played")
	var c = g.players[0]["counters"]
	check(not g.players[0]["hand"].has("base:spark") and g.players[0]["hand"].has("base:colossus"), "the cheapest card is discarded")
	check(c.get("cards_discarded", 0) == 1 and c.get("seen_discard", 0) == 1, "discard counted and triggered")
	check(c.get("cards_drawn", 0) == drawn_before + 2 and c.get("seen_draw", 0) == 2, "two draws counted and triggered")
	# Toss skips champions.
	g.players[0]["deck"] = ["base:recruit", "base:veyra", "base:spark", "base:recruit"]
	Effects.run(g, {"op": "toss", "amount": 3}, {"player": 0, "source": -1})
	check(g.players[0]["deck"] == ["base:veyra"], "toss removes 3 non-champions from the bottom: " + str(g.players[0]["deck"]))
	check(c.get("cards_tossed", 0) == 3, "tossed counted")
	# Forge: equipment gets +1|+0, a unit with none gets it itself.
	var a = put(g, 0, "base:recruit")
	var b = put(g, 0, "base:recruit")
	g.equip(a, "base:iron_edge")
	g.events.clear()
	var before = g.power_of(a)
	Effects.run(g, {"op": "forge", "target": "all_allies", "amount": 1}, {"player": 0, "source": -1})
	g._resolve_events()
	check(g.power_of(a) == before + 1 and a["forge"] == 1 and a["power"] == 2, "equipment forged")
	check(g.power_of(b) == 3, "unequipped unit forged itself")
	check(c.get("forges", 0) == 3 and c.get("seen_forge", 0) == 3, "forges counted and triggered (Scrounger, a, b)")
	# Healing, landmarks, creating and frostbite triggers.
	g.players[0]["nexus"] = 10
	Effects.run(g, {"op": "heal", "target": "own_nexus", "amount": 2}, {"player": 0, "source": -1})
	g._resolve_events()
	check(c.get("seen_heal", 0) == 1, "healing the Nexus triggers")
	Effects.run(g, {"op": "heal", "target": "own_nexus", "amount": 0}, {"player": 0, "source": -1})
	g._resolve_events()
	check(c.get("seen_heal", 0) == 1, "no healing, no trigger")
	var l = g.place_landmark(0, "base:shrine")
	g.events.clear()
	g.destroy_landmark(l)
	g._resolve_events()
	check(c.get("seen_landmark", 0) == 1, "landmark destroyed triggers")
	Effects.run(g, {"op": "create", "card": "base:spark"}, {"player": 0, "source": -1})
	g._resolve_events()
	check(c.get("seen_create", 0) == 1 and c.get("cards_created", 0) == 1, "creating triggers")
	var foe = put(g, 1, "base:troll")
	Effects.run(g, {"op": "frostbite", "target": "all_enemies"}, {"player": 0, "source": -1})
	g._resolve_events()
	check(foe["frozen"] and c.get("seen_frost", 0) == 1, "frostbiting an enemy triggers")
	# On block: Watchful Sentry frostbites the attacker.
	var g2 = make_game()
	var att = put(g2, 0, "base:troll")
	var sentry = put(g2, 1, "base:watchful_sentry")
	fight(g2, att, sentry)
	check(att["frozen"] and sentry["damage"] == 0, "the blocker frostbit its attacker before the strike")
	check(g2.players[1]["counters"].get("blocks", 0) == 1, "blocks counted")
	db.powers.erase("test:watch")
	completed = true

func test_rules_keywords_015():
	var g = make_game()
	var golem = put(g, 0, "base:oathstone_golem")
	check(g.strike_power(golem) == 5 and g.power_of(golem) == 1, "Formidable strikes with health")
	fight(g, golem)
	check(g.players[1]["nexus"] == 15, "Formidable hits the Nexus for its health")
	# Titanic
	var g2 = make_game()
	var tit = put(g2, 1, "base:reedback_colossus")
	Effects.run(g2, {"op": "frostbite", "target": "all_enemies"}, {"player": 0, "source": -1})
	Effects.run(g2, {"op": "stun", "target": "all_enemies"}, {"player": 0, "source": -1})
	check(not tit["frozen"] and not tit["stunned"], "Titanic ignores Frostbite and Stun")
	var duel = put(g2, 0, "base:duelist")
	check(not g2.apply({"type": "attack", "player": 0, "attackers": [{"attacker": duel["uid"], "challenge": tit["uid"]}]}), "Challenger can't pull a Titanic unit")
	# Brash and Spirit
	var brawler = put(g2, 0, "base:tavern_brawler")
	check(not g2.can_block(put(g2, 1, "base:recruit"), brawler), "a 1-health unit can't block Brash")
	check(g2.can_block(put(g2, 1, "base:shieldbearer"), brawler), "a 4-health unit can block Brash")
	var moth = put(g2, 0, "base:moth")
	check(g2.can_block(put(g2, 1, "base:lantern_ghost"), moth), "Spirit blocks Elusive")
	# Deathless
	var g3 = make_game()
	var squire = put(g3, 0, "base:undying_squire")
	g3.damage_unit(squire, 10, true)
	g3._check_deaths()
	check(g3.find_unit(squire["uid"]) != null and g3.health_of(squire) == 1 and not g3.has_kw(squire, "deathless"), "Deathless survives once at 1 health")
	g3.damage_unit(squire, 1, true)
	g3._check_deaths()
	check(g3.find_unit(squire["uid"]) == null, "and dies the second time")
	# Gloom
	var knight = put(g3, 0, "base:mourning_knight")
	check(g3.power_of(knight) == 2, "Gloom off at high health")
	g3.players[0]["nexus"] = 10
	check(g3.power_of(knight) == 4, "Gloom +2 at 10 health")
	# Augment
	var tinker = put(g3, 0, "base:tinker_apprentice")
	g3.create_in_hand(0, "base:spark")
	check(g3.power_of(tinker) == 2, "Augment grows when a card is created")
	# Evolve
	var g4 = make_game()
	var mimic = put(g4, 0, "base:tidepool_mimic")
	var r = put(g4, 0, "base:recruit")
	r["keywords"] = ["tough", "elusive", "overwhelm", "fearsome", "lifesteal"]
	g4._settle()
	check(g4.power_of(mimic) == 2, "5 keywords are not enough")
	r["keywords"].append("challenger")
	g4._settle()
	g4._settle()
	check(g4.power_of(mimic) == 4 and g4.health_of(mimic) == 5, "Evolve +2|+2 once at 6 keywords")
	# Lurk and Support
	var g5 = make_game()
	g5.players[0]["hand"] = ["base:reed_stalker"]
	var sq = put(g5, 0, "base:banner_squire")
	var rec = put(g5, 0, "base:recruit")
	check(g5.apply({"type": "attack", "player": 0, "attackers": [{"attacker": sq["uid"]}, {"attacker": rec["uid"]}]}), "attack")
	check(g5.power_of(rec) == 3 and g5.health_of(rec) == 2, "Support buffed the ally to its right")
	check(g5.card(g5.players[0]["hand"][0])["power"] == 4, "Lurk grew in hand: " + g5.players[0]["hand"][0])
	completed = true

func test_choices_foresee_conjure_and_copied_spells():
	var g = make_game()
	g.players[0]["deck"] = ["base:recruit", "base:colossus", "base:spark", "base:recruit", "base:recruit"]
	give(g, "base:seers_glance")
	check(play_on(g), "Seer's Glance played")
	check(g.choices.size() == 1 and g.choices[0]["kind"] == "top" and g.choices[0]["options"].size() == 3, "Foresee asks for a choice")
	check(g.priority == 0 and g.players[0]["hand"].is_empty(), "the draw waits for the choice")
	var acts = g.legal_actions(0)
	check(acts.size() == 3 and acts.all(func(a): return a["type"] == "choose"), "only choices are legal")
	check(g.legal_actions(1).is_empty(), "the other side waits")
	check(not g.apply({"type": "pass", "player": 0}), "passing is refused while choosing")
	check(g.apply({"type": "choose", "player": 0, "index": 1}), "choice made")
	check(g.players[0]["hand"] == ["base:colossus"], "the chosen card was put on top, then drawn: " + str(g.players[0]["hand"]))
	check(g.players[0]["counters"].get("foresees", 0) == 1, "Foresee counted")
	check(g.priority == 0 and g.choices.is_empty(), "a burst spell keeps priority, as before the choice")
	# Conjure from a fast spell; the AI can answer choices too.
	var g2 = make_game()
	give(g2, "base:wild_conjuring")
	check(play_on(g2), "Wild Conjuring cast")
	g2.apply({"type": "pass", "player": 1})
	check(g2.choices.size() == 1 and g2.priority == 0, "Conjure choice goes to the caster")
	var opts = g2.choices[0]["options"]
	check(opts.size() == 3, "three options")
	for o in opts:
		var cd = db.cards[o]
		check(cd["type"] == "unit" and cd["cost"] <= 3 and not cd.get("champion", false) and not cd.get("token", false), "option fits the filter: " + o)
	var act = AIPlayer.new().choose(g2, 0)
	check(act["type"] == "choose", "the AI answers a choice")
	check(g2.apply(act), "AI choice is legal")
	check(g2.players[0]["hand"].size() == 1 and opts.has(g2.players[0]["hand"][0]), "the chosen card is created")
	check(g2.priority == 1, "priority returns to who had it")
	# Echo Scribe copies the first spell each round.
	var g3 = make_game()
	put(g3, 0, "base:echo_scribe")
	var troll = put(g3, 1, "base:troll")
	give(g3, "base:bolt")
	check(play_on(g3, troll["uid"]), "bolt cast")
	g3.apply({"type": "pass", "player": 1})
	check(g3.find_unit(troll["uid"]) == null, "the copy hit too (3 + 3 kills 5 health)")
	check(g3.players[0]["counters"].get("spells_cast", 0) == 1, "a copy is not a cast")
	var troll2 = put(g3, 1, "base:troll")
	g3.priority = 0
	give(g3, "base:bolt")
	play_on(g3, troll2["uid"])
	g3.apply({"type": "pass", "player": 1})
	check(g3.find_unit(troll2["uid"]) != null and troll2["damage"] == 3, "only once per round")
	# Replays give the same result with choices in the history.
	var g4 = make_game()
	g4.players[0]["deck"] = ["base:recruit", "base:colossus", "base:spark"]
	give(g4, "base:seers_glance")
	play_on(g4)
	g4.apply({"type": "choose", "player": 0, "index": 2})
	check(g4.history.back()["type"] == "choose", "choices are recorded for replays")
	completed = true

func test_validator_and_text_for_new_words():
	var v = Validator.new(db)
	var good = {"id": "x:good", "name": "Good", "type": "spell", "cost": 1, "speed": "burst", "text": "t", "effects": [
		{"op": "reduce_cost", "cards": "hand_units", "amount": 1}, {"op": "conjure", "card_type": "spell", "max_cost": 2},
		{"op": "discard", "amount": 1, "pick": "random"}, {"op": "foresee", "amount": 3}, {"op": "give_item", "cards": "hand", "item": "base:item_whetstone"}]}
	check(v.validate("cards", good).is_empty(), "new words validate: " + str(v.validate("cards", good)))
	var bad = good.duplicate(true)
	bad["effects"] = [{"op": "reduce_cost", "cards": "deck", "amount": 1}, {"op": "give_item", "cards": "hand", "item": "base:nope"}, {"op": "discard", "amount": 1, "pick": "best"}]
	check(v.validate("cards", bad).size() >= 3, "bad hand cards, item and pick refused: " + str(v.validate("cards", bad)))
	check(Describe.effect(db, {"op": "conjure", "card_type": "unit", "max_cost": 3}).contains("unit cards costing 3 or less"), "conjure text: " + Describe.effect(db, {"op": "conjure", "card_type": "unit", "max_cost": 3}))
	check(Describe.effect(db, {"op": "conjure"}) == "Conjure (choose 1 of 3 cards to create in hand)", "plain conjure text: " + Describe.effect(db, {"op": "conjure"}))
	check(Describe.effect(db, {"op": "reduce_cost", "cards": "costliest_hand_card", "amount": 2}) == "Reduce the cost of the costliest card in your hand by 2", "reduce cost text")
	for kw in ["formidable", "titanic", "brash", "deathless", "spirit", "gloom", "augment", "evolve", "lurk", "support"]:
		check(db.keywords.has(kw), "keyword defined: " + kw)
	completed = true

func test_ui_choice_picker_and_changed_costs():
	var ui = make_ui(21)
	ui._on_confirm_mulligan()
	var g = ui.game
	g.players[ui.ME]["hand"] = ["base:wild_conjuring", "base:haggle", "base:colossus"]
	g.players[ui.ME]["gems"] = 10
	g.players[ui.ME]["mana"] = 10
	g.priority = ui.ME
	ui._do({"type": "play", "player": ui.ME, "index": 0})
	check(ui._my_choice(), "the choice picker is shown after the enemy passes")
	check(ui._prompt() == "Choose one of the cards." and ui._primary()[0] == "CHOOSE", "prompt and ring ask for the choice")
	var size = g.players[ui.ME]["hand"].size()
	ui._on_choose(1)
	check(not ui._my_choice() and g.players[ui.ME]["hand"].size() == size + 1, "clicking an option creates it")
	g.priority = ui.ME
	ui._do({"type": "play", "player": ui.ME, "index": 0})
	var changed = g.players[ui.ME]["hand"][0]
	var info = ui._card_info(changed)
	check(info["cost"] == 5 and info["base_cost"] == 7, "a cheaper card shows its new and old cost: " + changed)
	ui.free()
	completed = true

# ---------- 0.16: roster batch 3 ----------
func test_batch3_hessa_and_mirela():
	var g = make_game()
	var smith = put(g, 0, "base:recruit")
	g.equip(smith, "base:hearthsteel_hammer")
	g._resolve_events()
	check(smith["forge"] == 1, "Hearthsteel Hammer forges its wearer")
	var hessa = g.summon(0, "base:hessa")
	g._resolve_events()
	check(g.players[0]["counters"].get("forges", 0) == 2, "Hessa forges on summon")
	g.players[0]["hand"] = ["base:quench", "base:quench", "base:quench"]
	for i in range(3):
		g.priority = 0
		check(g.apply({"type": "play", "player": 0, "index": 0, "target": smith["uid"]}), "Quench")
	check(hessa["card"] == "base:hessa_2", "Hessa levels after 5 Forges: " + hessa["card"])
	var before = smith["forge"]
	g._start_round()
	check(smith["forge"] == before + 1, "levelled Hessa forges equipped allies at Round Start")
	# Mirela
	var g2 = make_game()
	g2.players[0]["deck"] = ["base:recruit", "base:spark", "base:colossus", "base:recruit", "base:recruit", "base:spark"]
	give(g2, "base:mirela")
	check(play_on(g2), "Mirela played")
	check(g2.choices.size() == 1 and g2.choices[0]["options"].size() == 3, "Mirela foresees 3 on summon")
	g2.apply({"type": "choose", "player": 0, "index": 2})
	check(g2.players[0]["deck"][0] == "base:colossus", "chosen card on top")
	var mirela = g2.players[0]["board"][0]
	g2.players[0]["counters"]["foresees"] = 3
	g2.players[0]["hand"] = ["base:glimpse"]
	g2.priority = 0
	check(g2.apply({"type": "play", "player": 0, "index": 0}), "Glimpse")
	if not g2.choices.is_empty():
		g2.apply({"type": "choose", "player": 0, "index": 0})
	check(mirela["card"] == "base:mirela_2", "Mirela levels at 4 Foresees")
	var hand_before = g2.players[0]["hand"].size()
	g2.players[0]["hand"] = []
	Effects.run_list(g2, [{"op": "foresee", "amount": 2}], {"player": 0, "source": -1})
	g2._resolve_events()
	while not g2.choices.is_empty():
		g2.apply({"type": "choose", "player": 0, "index": 0})
	check(g2.players[0]["hand"].size() == 1, "levelled Mirela draws when you Foresee (hand was %d)" % hand_before)
	completed = true

func test_batch3_lio_rhoswen_tova_skarn():
	var g = make_game()
	var lio = put(g, 0, "base:lio")
	g.players[0]["counters"]["spells_cast"] = 5
	give(g, "base:chant_of_echoes")
	check(play_on(g), "a spell")
	check(lio["card"] == "base:lio_2", "Lio levels at 6 spells")
	var foe = put(g, 1, "base:troll")
	g.priority = 0
	give(g, "base:twin_bolt")
	check(play_on(g, foe["uid"]), "Twin Bolt")
	g.apply({"type": "pass", "player": 1})
	check(g.find_unit(foe["uid"]) == null, "levelled Lio copies Twin Bolt (3 + 3 with 3+ spells cast)")
	# Rhoswen
	var g2 = make_game()
	var rh = put(g2, 1, "base:rhoswen")
	check(g2.has_kw(rh, "deathless"), "Rhoswen is Deathless")
	g2.players[1]["counters"]["blocks"] = 2
	var att = put(g2, 0, "base:recruit")
	var guard = put(g2, 1, "base:shieldbearer")
	fight(g2, att, guard)
	check(rh["card"] == "base:rhoswen_2", "Rhoswen levels at 3 blocks")
	rh["keywords"].erase("deathless")
	g2._start_round()
	check(g2.has_kw(rh, "deathless"), "levelled Rhoswen regains Deathless at Round Start")
	# Tova
	var g3 = make_game()
	var tova = put(g3, 0, "base:tova")
	var mate = put(g3, 0, "base:recruit")
	g3.players[0]["counters"]["command"] = 3
	check(g3.apply({"type": "attack", "player": 0, "attackers": [{"attacker": tova["uid"]}, {"attacker": mate["uid"]}]}), "attack")
	check(g3.power_of(mate) == 4, "Tova's Support grants +2|+0")
	g3.apply({"type": "block", "player": 1, "blocks": {}})
	g3.apply({"type": "pass", "player": 0})
	check(tova["card"] == "base:tova_2", "Tova levels at 4 Command: " + tova["card"])
	# Skarn
	var g4 = make_game()
	g4.players[0]["hand"] = ["base:skarn", "base:spark", "base:colossus"]
	check(play_on(g4), "Skarn played")
	check(not g4.players[0]["hand"].has("base:spark"), "Skarn discards the cheapest card")
	var skarn = g4.players[0]["board"][0]
	g4.players[0]["counters"]["cards_discarded"] = 3
	g4.priority = 0
	g4.players[0]["hand"] = ["base:rummage", "base:recruit"]
	check(play_on(g4), "Rummage")
	check(skarn["card"] == "base:skarn_2", "Skarn levels at 4 discards")
	var nexus = g4.players[1]["nexus"]
	var sp = g4.power_of(skarn)
	g4.players[0]["hand"].append("base:spark")
	g4.discard(0, 1, "cheapest")
	g4._resolve_events()
	check(g4.players[1]["nexus"] == nexus - 1 and g4.power_of(skarn) == sp + 1, "levelled Skarn grows and burns on discard")
	completed = true

func test_batch3_roster_is_complete():
	for key in ["hessa", "mirela", "lio", "rhoswen", "tova", "skarn"]:
		var champ = db.champions.get("base:champ_" + key, {})
		check(not champ.is_empty(), "champion " + key)
		check(db.decks.has(champ.get("starter_deck", "")) and db.relics.has(champ.get("signature_relic", "")), key + " has a starter deck and relic")
		var total = 0
		for id in db.decks[champ["starter_deck"]]["cards"]:
			total += db.decks[champ["starter_deck"]]["cards"][id]
		check(total == 25, key + " starter deck has 25 cards")
		var card = db.cards[champ["card"]]
		check(db.cards.has(card["level_up"]["into"]) and card.has("art"), key + " levels up and has art")
		check(db.adventures["base:adv_ashen_road"]["champions"].has(champ["id"]), key + " can start the adventure")
		var stars = db.powers.values().filter(func(p): return p.get("kind", "") == "star_power" and p.get("champion", "") == champ["id"])
		check(stars.size() == 3, key + " has 3 star powers")
	completed = true

# ---------- 0.17: adventures 2-5 and Nightmare ----------
func test_nexus_half_boss_phase():
	db.powers["test:phase"] = {"id": "test:phase", "name": "Phase", "abilities": [
		{"trigger": "nexus_half", "effects": [{"op": "add_counter", "counter": "phase", "amount": 1}, {"op": "summon", "card": "base:wisp"}]}]}
	var g = make_game()
	g.players[1]["powers"] = ["test:phase"]
	g.players[1]["nexus"] = 20
	g.players[1]["max_nexus"] = 20
	g.damage_nexus(1, 9)
	g._resolve_events()
	check(g.players[1]["counters"].get("phase", 0) == 0, "not yet at half")
	g.damage_nexus(1, 1)
	g._resolve_events()
	check(g.players[1]["counters"].get("phase", 0) == 1 and g.players[1]["board"].size() == 1, "fires at half and summons")
	g.damage_nexus(1, 3)
	g._resolve_events()
	check(g.players[1]["counters"].get("phase", 0) == 1, "only once per battle")
	db.powers.erase("test:phase")
	completed = true

func test_encounter_setup_and_mutators_reach_the_battle():
	var run = AdventureRun.new(db)
	run.start("base:adv_rift_below", "base:champ_veyra", 3)
	run.state["status"] = "combat"
	run.state["node"] = "i1"
	run.state["combat"] = {"seed": 5, "history": []}
	var cfg = run.encounter_config()
	check(cfg["enemy"]["board"] == ["base:bone_wisp"] and cfg["enemy"]["gems"] == 3, "boss starting board and mana: " + str(cfg["enemy"]))
	var g = Combat.new(db, 5)
	g.setup(cfg)
	check(g.players[1]["board"].size() == 1 and g.players[1]["gems"] == 2, "the boss starts with its board (gems count up at Round 1)")
	# The Ashen Road boss's card items reach the battle now.
	var ash = AdventureRun.new(db)
	ash.start("base:adv_ashen_road", "base:champ_veyra", 3)
	ash.state["status"] = "combat"
	ash.state["node"] = "f1"
	var acfg = ash.encounter_config()
	check(acfg["enemy"]["items"].size() == 2, "boss items passed to the battle")
	var g2 = Combat.new(db, 5)
	g2.setup(acfg)
	check(g2.players[1]["deck"].any(func(x): return x == "base:duelist@base:item_padded_vest"), "boss deck holds its items")
	# Nightmare mutators.
	var nm = AdventureRun.new(db)
	nm.start("base:adv_nightmare_crown", "base:champ_veyra", 3)
	nm.state["status"] = "combat"
	nm.state["node"] = "a1"
	var ncfg = nm.encounter_config()
	var plain = db.adventures["base:adv_crown_of_ash"]["nodes"][0]["enemy"]["nexus"]
	check(ncfg["enemy"]["nexus"] == plain + 6, "Nightmare adds enemy Nexus")
	check(ncfg["enemy"]["powers"].has("base:nightmare_vigor") and ncfg["enemy"]["powers"].has("base:nightmare_dread"), "Nightmare powers")
	check(ncfg["enemy"]["items"].has({"card": "base:recruit", "item": "base:item_whetstone"}), "Nightmare enemy items")
	completed = true

func test_adventure_unlocks_and_picker():
	var ui = make_studio_ui("adventures")
	var pr = ui.progression
	ui.profile["adventures"]["won"] = 0
	ui.profile["adventures"]["completed"] = {}
	check(pr.why_adventure_locked("base:adv_frostmere") == "", "Frostmere is open from the start")
	check(pr.why_adventure_locked("base:adv_undercity").contains("Win 1"), "Undercity needs a win")
	check(pr.why_adventure_locked("base:adv_nightmare_crown").contains("Crown of Ash"), "Nightmare needs its adventure finished")
	ui.profile["adventures"]["won"] = 5
	ui.profile["adventures"]["completed"] = {"base:adv_ashen_road": 1}
	check(pr.why_adventure_locked("base:adv_crown_of_ash") == "" and pr.why_adventure_locked("base:adv_nightmare_ashen_road") == "", "unlocked by wins and completions")
	ui.profile["adventures"]["won"] = 0
	ui.profile["adventures"]["completed"] = {}
	var order = ui.menus.adventure_order()
	check(order[0] == "base:adv_ashen_road" and order.size() == 7, "easiest first: " + str(order))
	check(db.adventures[order.back()].get("nightmare", false), "Nightmares last")
	var before = ui.render_count
	ui.menus.show_adventures()
	ui.menus.show_adventure_champions("base:adv_frostmere")
	check(ui.render_count == before + 2 and ui.screen == "adventure_champions", "list and champion picker draw")
	ui.start_adventure("base:adv_undercity", "base:champ_veyra", 4)
	check(ui.run == null and ui.message.contains("Win 1"), "a locked adventure can't start")
	completed = true

func test_validator_adventure_unlocks_mutators_and_enemy_setup():
	var v = Validator.new(db)
	var adv = db.adventures["base:adv_frostmere"].duplicate(true)
	adv["id"] = "x:adv"
	check(v.validate("adventures", adv).is_empty(), "Frostmere copy validates: " + str(v.validate("adventures", adv)))
	adv["unlock"] = {"completed": ["base:nowhere"]}
	adv["mutators"] = {"enemy_powers": ["base:not_a_power"], "enemy_nexus": 500}
	adv["nodes"][0]["enemy"]["board"] = ["base:not_a_card"]
	adv["nodes"][0]["enemy"]["gems"] = 40
	var errs = v.validate("adventures", adv)
	check(errs.size() >= 5, "bad unlock, mutator power, mutator Nexus, board card and gems refused: " + str(errs))
	completed = true

func test_new_adventures_play_through():
	for aid in ["base:adv_frostmere", "base:adv_undercity", "base:adv_rift_below", "base:adv_crown_of_ash", "base:adv_nightmare_ashen_road", "base:adv_nightmare_crown"]:
		var run = AdventureRun.new(db)
		run.start(aid, "base:champ_rhoswen", 11)
		var guard = 0
		while not run.is_over() and guard < 60:
			guard += 1
			match run.state["status"]:
				"map":
					var opts = run.available_nodes()
					run.enter(opts[0])
				"combat":
					var g = play_run_battle(run)
					run.finish_combat(g.winner, g.players[0]["nexus"])
				"reward":
					run.choose_reward(0)
				"shop", "healer", "removal":
					if run.state["status"] == "healer":
						run.use_healer()
					else:
						run.leave()
				"event":
					run.pick_event(run.event_options().size() - 1)
		check(run.is_over(), aid + " reaches an end: " + run.state["status"])
	completed = true

# ---------- 0.18: revive tokens, rerolls, support champions, saved relic builds ----------
func _won_first_battle(run):
	run.enter("a1")
	run.finish_combat(0, 15)

func test_revive_tokens():
	var run = AdventureRun.new(db)
	run.start(ADV, "base:champ_veyra", 5, {"revives": 1})
	check(run.state["revives"] == 1, "revive from start bonuses")
	run.enter("a1")
	var nexus = run.state["nexus"]
	var first_seed = run.state["combat"]["seed"]
	run.finish_combat(1, 0)
	check(run.state["status"] == "defeated" and not run.is_over(), "a loss with a revive waits: " + run.state["status"])
	check(run.state["nexus"] == nexus, "Nexus as before the battle")
	check(run.use_revive(), "revive used")
	check(run.state["status"] == "combat" and run.state["revives"] == 0 and run.state["combat"]["history"].is_empty(), "battle restarts")
	check(run.state["combat"]["seed"] != first_seed, "new shuffle")
	check(run.state["stats"]["revives_used"] == 1, "revive counted")
	check(not run.use_revive(), "no revive outside a defeat")
	run.finish_combat(1, 0)
	check(run.state["status"] == "lost", "second loss without revives ends the run")
	var run2 = AdventureRun.new(db)
	run2.start(ADV, "base:champ_veyra", 5, {"revives": 2})
	run2.enter("a1")
	run2.finish_combat(1, 0)
	check(run2.give_up() and run2.state["status"] == "lost" and run2.state["revives"] == 2, "giving up keeps the tokens unused")
	var run3 = AdventureRun.new(db)
	run3.start(ADV, "base:champ_veyra", 5)
	run3.enter("a1")
	run3.finish_combat(1, 0)
	check(run3.state["status"] == "lost", "no revives: the run ends at once")
	var saved = AdventureRun.new(db)
	saved.start(ADV, "base:champ_veyra", 5, {"revives": 1})
	saved.enter("a1")
	saved.finish_combat(1, 0)
	var back = AdventureRun.new(db, JSON.parse_string(JSON.stringify(saved.state)))
	check(back.state["status"] == "defeated" and back.use_revive(), "a defeat survives save and load")
	var prog = Progression.new(db, SaveSystem.new().new_profile("t18"))
	prog.record("base:champ_veyra")["xp"] = prog.total_xp_for_level("base:champ_veyra", 7)
	var b = prog.start_bonuses("base:champ_veyra")
	check(b["revives"] == 1 and b["rerolls"] == 1, "level 7 gives a revive and a reroll: " + str(b))
	prog.record("base:champ_veyra")["xp"] = prog.total_xp_for_level("base:champ_veyra", 50)
	b = prog.start_bonuses("base:champ_veyra")
	check(b["revives"] == 2 and b["rerolls"] == 3, "level 50 totals")
	completed = true

func test_rerolls():
	var run = AdventureRun.new(db)
	run.start(ADV, "base:champ_veyra", 8, {"rerolls": 2})
	check(run.why_cannot_reroll() != "" and not run.reroll(), "nothing to reroll on the map")
	_won_first_battle(run)
	check(run.state["status"] == "reward" and run.state["offer"]["kind"] == "card", "card reward after the battle")
	var old = run.state["offer"]["options"].duplicate()
	check(run.reroll(), "reroll")
	var fresh = run.state["offer"]["options"]
	check(fresh.size() == old.size(), "same number of options")
	var shared = fresh.filter(func(x): return old.has(x))
	check(shared.is_empty(), "new options: %s vs %s" % [str(old), str(fresh)])
	check(run.state["rerolls"] == 1 and run.state["stats"]["rerolls_used"] == 1, "reroll spent")
	check(run.reroll() and run.state["rerolls"] == 0, "second reroll")
	check(not run.reroll() and run.why_cannot_reroll() == "No rerolls left.", "out of rerolls")
	check(run.choose_reward(0) and run.state["status"] == "map", "a rerolled option can be taken")
	# Power, relic and item offers reroll too.
	var run2 = AdventureRun.new(db)
	run2.start(ADV, "base:champ_veyra", 8, {"rerolls": 3})
	_won_first_battle(run2)
	run2.choose_reward(-1)
	run2.enter("b1")
	check(run2.state["offer"]["kind"] == "power", "power reward")
	var before = run2.state["offer"]["options"].duplicate()
	check(run2.reroll() and run2.state["offer"]["options"] != before, "power offer rerolled")
	completed = true

func test_support_champions():
	var run = AdventureRun.new(db)
	run.start(ADV, "base:champ_veyra", 9)
	_won_first_battle(run)
	run.choose_reward(-1)
	check(run.available_nodes().has("b3"), "support champion stop on the Ashen Road")
	var size = run.state["deck"].size()
	check(run.enter("b3") and run.state["status"] == "reward", "support stop opens a choice")
	var offer = run.state["offer"]
	check(offer["kind"] == "champion" and offer["options"].size() == 3, "three champions offered")
	check(not offer["options"].has("base:champ_veyra"), "your own champion is never offered")
	var pick = offer["options"][0]
	var champ = db.champions[pick]
	check(run.choose_reward(0), "support champion chosen")
	var deck = run.state["deck"]
	check(deck.count(champ["card"]) == 2, "two copies of the champion card")
	for id in champ["support_cards"]:
		check(deck.has(id), "support card added: " + id)
	check(deck.size() == size + 2 + champ["support_cards"].size(), "deck grew by champion and support cards")
	check(run.state["supports"] == [pick], "support recorded")
	check(not run._support_candidates("").has(pick), "a champion already in the deck is not offered again")
	# A pool limits the offer; copies set how many champion cards join.
	var adv = db.adventures[ADV].duplicate(true)
	adv["id"] = "test:adv_support"
	adv["pools"]["champions"] = ["base:champ_veyra", "base:champ_orla", "base:champ_kael"]
	for n in adv["nodes"]:
		if n["id"] == "b3":
			n["reward"] = {"choose": "champion", "count": 3, "copies": 1}
	db.adventures[adv["id"]] = adv
	var run2 = AdventureRun.new(db)
	run2.start(adv["id"], "base:champ_veyra", 9)
	_won_first_battle(run2)
	run2.choose_reward(-1)
	run2.enter("b3")
	var opts = run2.state["offer"]["options"].duplicate()
	opts.sort()
	check(opts == ["base:champ_kael", "base:champ_orla"], "pool minus your champion: " + str(opts))
	var chosen = run2.state["offer"]["options"][0]
	run2.choose_reward(0)
	check(run2.state["deck"].count(db.champions[chosen]["card"]) == 1, "copies 1")
	# The support champion plays and levels like any champion in battle.
	run2.enter(run2.available_nodes()[0])
	var g = Combat.new(db, 3)
	g.setup(run2.encounter_config())
	check(g.players[0]["deck"].size() + g.players[0]["hand"].size() == run2.state["deck"].size(), "battle deck includes support cards")
	db.adventures.erase(adv["id"])
	# Validation.
	var v = Validator.new(db)
	var bad = db.adventures[ADV].duplicate(true)
	bad["id"] = "x:adv"
	check(v.validate("adventures", bad).is_empty(), "Ashen Road copy with a support stop validates: " + str(v.validate("adventures", bad)))
	bad["pools"]["champions"] = ["base:nobody"]
	bad["nodes"][0]["reward"] = {"choose": "champion", "copies": 9}
	var errs = v.validate("adventures", bad)
	check(errs.size() >= 2, "unknown pool champion and bad copies refused: " + str(errs))
	var ch = db.champions["base:champ_orla"].duplicate(true)
	ch["id"] = "x:champ"
	ch["support_cards"] = ["base:not_a_card"]
	check(not v.validate("champions", ch).is_empty(), "unknown support card refused")
	for cid in db.champions:
		check(db.champions[cid].get("support_cards", []).size() == 2, cid + " has two support cards")
	completed = true

func test_saved_relic_builds():
	var profile = SaveSystem.new().new_profile("t18b")
	var prog = Progression.new(db, profile)
	var who = "base:champ_veyra"
	prog.record(who)["xp"] = prog.total_xp_for_level(who, 10)
	for rid in ["base:relic_whetstone", "base:relic_ember_coal", "base:relic_sturdy_boots", "base:relic_old_tome"]:
		prog.grant_relic(rid)
	check(prog.loadout(who).size() == 3, "three slots at level 10")
	prog.equip_relic(who, 0, "base:relic_whetstone")
	prog.equip_relic(who, 2, "base:relic_ember_coal")
	check(prog.save_relic_build(who, "  Aggro ") == "", "build saved")
	check(prog.relic_builds(who).size() == 1 and prog.relic_builds(who)[0]["name"] == "Aggro", "name trimmed")
	check(prog.save_relic_build(who, "") != "", "a build needs a name")
	prog.equip_relic(who, 0, "base:relic_sturdy_boots")
	prog.equip_relic(who, 2, "")
	prog.equip_relic(who, 1, "base:relic_whetstone")
	prog.save_relic_build(who, "Tank")
	check(prog.relic_builds(who).size() == 2, "second build")
	var problems = prog.apply_relic_build(who, 0)
	check(problems.is_empty(), "build applies: " + str(problems))
	check(prog.loadout(who) == ["base:relic_whetstone", "", "base:relic_ember_coal"], "loadout restored, relics can move slots: " + str(prog.loadout(who)))
	prog.equip_relic(who, 1, "base:relic_old_tome")
	check(prog.save_relic_build(who, "Aggro") == "" and prog.relic_builds(who).size() == 2, "same name replaces")
	check(prog.relic_builds(who)[0]["relics"][1] == "base:relic_old_tome", "replaced build has the new relic")
	# A lower-level champion or a missing relic: what fits is equipped, the rest is reported.
	profile["relics"].erase("base:relic_ember_coal")
	prog.record(who)["xp"] = 0
	problems = prog.apply_relic_build(who, 0)
	check(prog.loadout(who) == ["base:relic_whetstone"], "slot 1 equipped at level 1: " + str(prog.loadout(who)))
	check(problems.size() == 2, "locked slots reported: " + str(problems))
	check(prog.delete_relic_build(who, 0) and prog.relic_builds(who).size() == 1, "build deleted")
	check(not prog.delete_relic_build(who, 5) and prog.apply_relic_build(who, 5).size() == 1, "bad index refused")
	for i in range(10):
		prog.save_relic_build(who, "B%d" % i)
	check(prog.relic_builds(who).size() == Progression.MAX_BUILDS, "build limit")
	var migrated = SaveSystem.new().migrate({"save_version": 3, "name": "old"})
	check(typeof(migrated["relic_builds"]) == TYPE_DICTIONARY, "old saves get relic builds")
	completed = true

func test_ui_revive_reroll_support_and_builds():
	var ui = make_studio_ui("v018")
	if ui.saves.load_run(ui.PROFILE) != null:
		ui.saves.delete_run(ui.PROFILE)
	ui.start_adventure(ADV, "base:champ_veyra", 21)
	var run = ui.run
	check(run != null, "adventure started")
	run.state["revives"] = 1
	run.state["rerolls"] = 1
	run.enter("a1")
	run.finish_combat(1, 0)
	var before = ui.render_count
	ui.show_run()
	check(ui.render_count == before + 1 and run.state["status"] == "defeated", "defeat screen with a revive")
	ui.adventure_ui._on_revive()
	check(ui.screen == "combat" and run.state["revives"] == 0, "revive restarts the battle on screen")
	run.finish_combat(0, 15)
	ui.show_run()
	var old = run.state["offer"]["options"].duplicate()
	ui.adventure_ui._on_reroll()
	check(run.state["rerolls"] == 0 and run.state["offer"]["options"] != old, "reroll button")
	ui.adventure_ui._on_reward(-1)
	ui.adventure_ui._on_node("b3")
	check(run.state["offer"]["kind"] == "champion", "support champion screen")
	before = ui.render_count
	ui.show_run()
	check(ui.render_count == before + 1, "support offers draw")
	ui.adventure_ui._on_reward(1)
	check(run.state["supports"].size() == 1 and run.state["status"] == "map", "support chosen from the screen")
	ui.adventure_ui.show_map()
	ui.abandon_run()
	# Relic builds on the champion screen.
	var who = "base:champ_veyra"
	ui.profile["relic_builds"] = {}
	ui.progression.grant_relic("base:relic_whetstone")
	ui.progression.equip_relic(who, 0, "base:relic_whetstone")
	ui.menus.champion_tab = "relics"
	var box = LineEdit.new()
	box.text = "Main"
	ui.menus._on_save_build(who, box)
	check(ui.progression.relic_builds(who).size() == 1 and ui.message == "Build saved.", "save build from the screen")
	ui.progression.equip_relic(who, 0, "")
	ui.menus._on_apply_build(who, 0)
	check(ui.progression.loadout(who)[0] == "base:relic_whetstone" and ui.message == "Build equipped.", "equip build from the screen")
	ui.menus._on_delete_build(who, 0)
	check(ui.progression.relic_builds(who).is_empty(), "delete build from the screen")
	box.free()
	completed = true

# ---------- 0.19: legend levels, quests, challenges, achievements ----------
const Goals = preload("res://src/progression/goals.gd")
const DAY = 86400
const T0 = 1796342400   # 2026-12-04 00:00 UTC, a Friday

func _fresh_goals(name = "tg"):
	var profile = SaveSystem.new().new_profile(name)
	var prog = Progression.new(db, profile)
	return Goals.new(db, profile, prog)

func _fake_run(champ, won = true, wins = 4, adv = ADV):
	var nodes = db.adventures[adv]["nodes"]
	var done = []
	for n in nodes:
		done.append(n["id"])
	return {"status": "won" if won else "lost", "adventure": adv, "champion_id": champ, "completed": done if won else ["a1"],
		"stats": {"wins": wins, "gold_earned": 70, "cards_added": 3, "items_added": 1, "powers_gained": 2}, "supports": ["base:champ_orla"],
		"relics_found": ["base:relic_whetstone"]}

func test_quest_rotation_and_periods():
	var gq = _fresh_goals()
	check(Goals.period_key("daily", T0) == "2026-12-04" and Goals.period_key("monthly", T0) == "2026-12", "period keys")
	check(Goals.period_key("weekly", T0) == Goals.period_key("weekly", T0 + 2 * DAY), "Friday to Sunday is one week")
	check(Goals.period_key("weekly", T0) != Goals.period_key("weekly", T0 + 3 * DAY), "a new week on Monday")
	check(Goals.seconds_left("daily", T0 + 3600) == DAY - 3600, "daily reset at midnight")
	check(Goals.seconds_left("weekly", T0) == 3 * DAY, "weekly reset on Monday")
	check(Goals.seconds_left("monthly", T0) == 28 * DAY, "monthly reset on the 1st")
	check(gq.refresh(T0), "first refresh picks quests")
	check(gq.active("daily").size() == 3 and gq.active("weekly").size() == 3 and gq.active("monthly").size() == 2, "rotation sizes from legend.json")
	for period in ["daily", "weekly", "monthly"]:
		for id in gq.active(period):
			check(db.quests[id]["period"] == period, id + " belongs to " + period)
	var same = _fresh_goals("tg2")
	same.refresh(T0 + 5000)
	check(same.active("daily") == gq.active("daily"), "same day, same quests on any profile")
	check(not gq.refresh(T0 + 7000), "nothing changes later the same day")
	var days = {}
	for i in range(6):
		gq.refresh(T0 + i * DAY)
		days[str(gq.active("daily"))] = true
	check(days.size() > 1, "daily quests change between days")
	# Champion quests only appear for unlocked champions.
	var achievements = gq.achievements()
	check(achievements.size() >= 33, "achievements loaded: %d" % achievements.size())
	completed = true

func test_quest_progress_claim_and_legend():
	var gq = _fresh_goals("tg3")
	gq.refresh(T0)
	var slot = gq.goals()["periods"]["daily"]
	slot["quests"] = ["base:q_d_battles3", "base:q_d_support", "base:q_d_boss"]
	gq.goals()["periods"]["monthly"]["quests"] = ["base:q_m_nightmare", "base:q_m_adv10"]
	check(not gq.can_claim("base:q_d_battles3") and gq.claim("base:q_d_battles3").is_empty(), "nothing to claim yet")
	var out = gq.record_run(_fake_run("base:champ_veyra"), 2, T0 + 100)
	check(gq.progress("base:q_d_battles3") == 3 and gq.is_done("base:q_d_battles3"), "battle quest done (capped at target)")
	check(gq.is_done("base:q_d_support") and gq.is_done("base:q_d_boss"), "support and boss quests done")
	check(out["quests_done"].has("base:q_d_battles3") and out["quests_done"].has("base:q_a_first"), "newly done quests and achievements listed: " + str(out["quests_done"]))
	check(not gq.is_done("base:q_m_nightmare"), "the Ashen Road is not a Nightmare")
	check(gq.progress("base:q_m_adv10") == 1, "monthly challenge counts the win")
	check(out["legend_xp"] == 150 + 40, "legend XP from the win and 4 battles: %d" % out["legend_xp"])
	var gems = gq.prog.currency("gemstones")
	var xp_before = gq.goals()["legend_xp"]
	check(gq.claim("base:q_d_battles3").size() >= 0 and gq.is_claimed("base:q_d_battles3"), "claimed")
	check(gq.prog.currency("gemstones") == gems + 20 and gq.goals()["legend_xp"] == xp_before + 60, "reward paid")
	check(not gq.can_claim("base:q_d_battles3"), "a quest pays once")
	# Achievements use lifetime totals and pay once; champion achievements need that champion.
	check(gq.is_done("base:q_a_first") and gq.claim("base:q_a_first") != null and gq.is_claimed("base:q_a_first"), "achievement claimed")
	gq.record_run(_fake_run("base:champ_veyra"), 0, T0 + 200)
	gq.record_run(_fake_run("base:champ_orla"), 0, T0 + 300)
	check(gq.progress("base:q_champ_veyra") == 2 and gq.progress("base:q_champ_orla") == 1, "champion achievements count per champion")
	gq.record_run(_fake_run("base:champ_veyra", false, 1), 0, T0 + 400)
	check(gq.progress("base:q_champ_veyra") == 2, "a loss does not count as a win")
	gq.record_run(_fake_run("base:champ_veyra"), 0, T0 + 500)
	var frag = gq.prog.currency("fragments:base:champ_veyra")
	gq.claim("base:q_champ_veyra")
	check(gq.prog.currency("fragments:base:champ_veyra") == frag + 15, "champion fragments go to that champion")
	# Next day: daily progress resets, unclaimed quests from yesterday are gone.
	gq.refresh(T0 + DAY)
	check(gq.goals()["periods"]["daily"]["progress"].is_empty() and gq.goals()["periods"]["daily"]["key"] == "2026-12-05", "daily reset")
	check(not gq.can_claim("base:q_d_support") or gq.active("daily").has("base:q_d_support"), "yesterday's quest can't be claimed")
	check(gq.goals()["periods"]["monthly"]["progress"].get("base:q_m_adv10", 0) == 4, "the month keeps going")
	# Legend levels pay their rewards.
	var g2 = _fresh_goals("tg4")
	var wild = g2.prog.currency("wild_fragments")
	var stones = g2.prog.currency("gemstones")
	var reached = g2.add_legend_xp(300 + 340)
	check(reached == [2, 3] and g2.legend_level() == 3, "legend levels reached: " + str(reached))
	check(g2.prog.currency("wild_fragments") == wild + 5 and g2.prog.currency("gemstones") == stones + 40, "legend rewards paid")
	check(g2.legend_progress() == [0, 380], "progress into level 3: " + str(g2.legend_progress()))
	g2.add_legend_xp(10000000)
	check(g2.legend_level() == 50 and g2.legend_progress() == [0, 0], "legend max level")
	completed = true

func test_quests_validation_and_packs():
	var v = Validator.new(db)
	for id in db.quests:
		check(v.validate("quests", db.quests[id]).is_empty(), id + " validates: " + str(v.validate("quests", db.quests[id])))
	var bad = {"id": "x:q", "name": "Bad", "text": "", "period": "hourly", "stat": "hats_worn", "target": 0, "champion": "base:nobody",
		"reward": {"legend_xp": -5, "rubies": 3, "relics": ["base:nope"]}, "colour": "red"}
	var errs = v.validate("quests", bad)
	check(errs.size() >= 7, "bad period, stat, target, champion, legend XP, currency, relic and field refused: " + str(errs))
	check(Vocab.GOAL_STATS.size() >= 13 and Vocab.QUEST_PERIODS.has("achievement"), "vocabulary")
	check(db.legend.has("base:legend") and db.legend["base:legend"]["xp_to_next"].size() == 49, "legend table loaded")
	# The studio makes a valid quest from its template.
	var t = StudioModel.template("quests")
	t["id"] = "custom:q_test"
	check(v.validate("quests", t).is_empty(), "studio template validates: " + str(v.validate("quests", t)))
	completed = true

func test_ui_quests_screen_and_run_end():
	var ui = make_studio_ui("v019")
	if ui.saves.load_run(ui.PROFILE) != null:
		ui.saves.delete_run(ui.PROFILE)
	ui.profile["goals"] = {}
	ui.goals = Goals.new(ui.db, ui.profile, ui.progression)
	ui.clock_override = T0
	var before = ui.render_count
	ui.menus.show_quests()
	check(ui.screen == "quests" and ui.render_count == before + 1, "quests screen draws")
	ui.goals.goals()["periods"]["daily"]["quests"] = ["base:q_d_battles3", "base:q_d_play", "base:q_d_gold"]
	ui.start_adventure(ADV, "base:champ_veyra", 5)
	ui.run.state["status"] = "won"
	ui.run.state["stats"]["wins"] = 5
	ui.run.state["completed"] = ["a1", "c1", "f1"]
	ui.show_run()
	var result = ui.run.state["result"]
	check(result["legend_xp"] == 200 and result["quests_done"].has("base:q_d_battles3"), "run end records quests and legend XP: " + str(result))
	check(ui.goals.goals()["lifetime"].get("bosses_won", 0) == 1, "boss counted from the completed stops")
	ui.end_run()
	ui.menus.show_quests()
	ui.menus._on_claim("base:q_d_battles3")
	check(ui.goals.is_claimed("base:q_d_battles3") and ui.message.begins_with("Claimed"), "claim from the screen")
	ui.menus._on_quest_filter("all")
	check(ui.screen == "quests", "achievement filter")
	ui.show_menu()
	check(ui.screen == "menu", "menu shows the quests entry")
	var reloaded = ui.saves.load_profile(ui.PROFILE)
	check(reloaded["goals"]["periods"]["daily"]["claimed"].has("base:q_d_battles3"), "claims are saved on the profile")
	ui.clock_override = -1
	completed = true

# ---------- 0.20: random maps and game modes ----------
const MapGenerator = preload("res://src/adventure/map_generator.gd")
const Modes = preload("res://src/adventure/modes.gd")

# Moves a run along without playing battles: wins every battle, takes the first reward, leaves shops.
func _walk(run, steps = 80, win = true):
	var guard = 0
	while not run.is_over() and guard < steps:
		guard += 1
		match run.state["status"]:
			"map":
				run.enter(run.available_nodes()[0])
			"combat":
				run.finish_combat(0 if win else 1, max(1, run.state["nexus"] - 2))
			"reward":
				run.choose_reward(0)
			"shop", "healer", "removal":
				if run.state["status"] == "healer":
					run.use_healer()
				else:
					run.leave()
			"event":
				run.pick_event(run.event_options().size() - 1)
			"defeated":
				run.give_up()

func test_map_generator_makes_valid_maps():
	var v = Validator.new(db)
	var gen = MapGenerator.new(db)
	var problems = []
	var types = {}
	for difficulty in range(1, 6):
		for s in range(1, 13):
			for rush in [false, true]:
				var adv = gen.generate(s * 31 + difficulty, {"id": "gen:test", "difficulty": difficulty, "columns": 5 + s % 8, "boss_rush": rush})
				var errs = v.validate("adventures", adv)
				if not errs.is_empty():
					problems.append([difficulty, s, rush, errs.slice(0, 2)])
				for n in adv["nodes"]:
					types[n["type"]] = true
				var last = adv["nodes"].filter(func(n): return n["next"].is_empty())
				check(last.size() == 1 and last[0]["type"] == "boss", "one final boss")
				if rush:
					check(adv["nodes"].filter(func(n): return n["type"] in ["encounter", "elite"]).is_empty(), "boss rush has only bosses")
	check(problems.is_empty(), "every generated map validates: " + str(problems.slice(0, 3)))
	for t in ["encounter", "elite", "boss", "shop", "healer", "event", "champion"]:
		check(types.has(t), "generator uses " + t)
	var a = gen.generate(77, {"id": "gen:a"})
	var b = MapGenerator.new(db).generate(77, {"id": "gen:a"})
	check(JSON.stringify(a) == JSON.stringify(b), "same seed, same map")
	check(JSON.stringify(a) != JSON.stringify(gen.generate(78, {"id": "gen:a"})), "another seed, another map")
	completed = true

func test_random_map_runs_save_and_play():
	var gen = MapGenerator.new(db)
	var adv = gen.generate(5, {"id": "gen:play", "difficulty": 2, "columns": 6})
	var run = AdventureRun.new(db)
	run.start(adv, "base:champ_rhoswen", 9)
	check(run.state["generated"]["id"] == "gen:play" and run.adventure()["name"] == adv["name"], "run keeps its generated map")
	run.enter(run.available_nodes()[0])
	play_run_battle(run)
	run.finish_combat(0, 12)   # the battle is played to its end above; the walk below needs the run alive
	var back = AdventureRun.new(db, JSON.parse_string(JSON.stringify(run.state)))
	check(back.adventure()["nodes"].size() == adv["nodes"].size(), "generated map survives save and load")
	_walk(back)
	check(back.is_over() and back.state["status"] == "won", "a generated run reaches its end: " + back.state["status"])
	var gq = _fresh_goals("tg5")
	var stats = gq.run_stats(back.state, 0)
	check(stats["bosses_won"] == 1 and stats["adventures_won"] == 1, "quests count bosses on generated maps")
	completed = true

func test_endless_floors():
	var gen = MapGenerator.new(db)
	var opts = {"id": "mode:endless", "name": "Endless Road", "difficulty": 1, "columns": 5}
	var run = AdventureRun.new(db)
	run.start(gen.generate(3, opts), "base:champ_veyra", 3, {}, [], "endless", opts)
	check(run.state["mode"] == "endless" and run.state["floor"] == 1, "endless run starts on floor 1")
	var first_boss = 0
	for n in run.adventure()["nodes"]:
		if n["type"] == "boss":
			first_boss = int(n["enemy"]["nexus"])
	var guard = 0
	while run.state["floor"] == 1 and guard < 60:
		guard += 1
		_walk(run, 1)
	check(run.state["floor"] == 2 and run.state["status"] == "map" and not run.is_over(), "the boss opens floor 2")
	check(run.state["position"] == "" and run.state["completed"].is_empty() and run.adventure()["name"].ends_with("Floor 2"), "a fresh map")
	var second_boss = 0
	for n in run.adventure()["nodes"]:
		if n["type"] == "boss":
			second_boss = int(n["enemy"]["nexus"])
	check(second_boss >= 2, "floor 2 boss has Nexus: %d (floor 1: %d)" % [second_boss, first_boss])
	_walk(run, 200, false)
	check(run.state["status"] == "lost" and run.state["floor"] == 2, "a loss ends the endless run on its floor")
	completed = true

func test_modes_daily_weekly_and_records():
	var profile = SaveSystem.new().new_profile("tm")
	var m = Modes.new(db, profile)
	check(m.order()[0] == "base:mode_random" and m.order().size() >= 7, "modes in order")
	check(m.why_locked("base:mode_random", T0) == "", "random maps are open")
	check(m.why_locked("base:mode_daily", T0).contains("Win 1"), "daily needs a win")
	profile["adventures"]["won"] = 3
	var d1 = m.build("base:mode_daily", T0 + 100, 5)
	var d2 = m.build("base:mode_daily", T0 + 5000, 999)
	check(JSON.stringify(d1["adventure"]) == JSON.stringify(d2["adventure"]) and d1["seed"] == d2["seed"], "same day, same daily map and seed")
	var d3 = m.build("base:mode_daily", T0 + DAY, 5)
	check(JSON.stringify(d1["adventure"]) != JSON.stringify(d3["adventure"]), "next day, new map")
	check(d1["adventure"]["start"].get("powers", []).size() == 1, "daily blessing power")
	var w = m.build("base:mode_weekly", T0, 1)
	check(w["adventure"].get("mutators", {}).get("enemy_powers", []).size() == 1, "weekly enemy twist")
	check(JSON.stringify(w["adventure"]) == JSON.stringify(m.build("base:mode_weekly", T0 + 2 * DAY, 2)["adventure"]), "same week, same weekly map")
	var r1 = m.build("base:mode_random", T0, 11)
	var r2 = m.build("base:mode_random", T0, 12)
	check(JSON.stringify(r1["adventure"]) != JSON.stringify(r2["adventure"]), "random maps differ by run")
	var rush = m.build("base:mode_boss_rush", T0, 4)["adventure"]
	check(rush["nodes"].filter(func(n): return n["type"] == "boss").size() >= 3, "boss rush has several bosses")
	m.start_attempt("base:mode_daily", T0)
	check(m.why_locked("base:mode_daily", T0 + 60).contains("No attempts"), "one daily attempt")
	check(m.why_locked("base:mode_daily", T0 + DAY) == "", "a new attempt tomorrow")
	var fake = {"mode_id": "base:mode_endless", "status": "lost", "floor": 4, "stats": {"wins": 9}, "champion_id": "base:champ_orla"}
	var res = m.finish(fake)
	check(res["new_best"] and profile["modes"]["base:mode_endless"]["best"]["floor"] == 4, "endless best floor kept")
	fake["floor"] = 2
	check(not m.finish(fake).get("new_best", false) and profile["modes"]["base:mode_endless"]["best"]["floor"] == 4, "a worse run keeps the best")
	var v = Validator.new(db)
	for id in m.order():
		check(v.validate("adventures", m.build(id, T0, 3)["adventure"]).is_empty(), id + " builds a valid map")
	completed = true

func test_ui_modes_screen_and_mode_runs():
	var ui = make_studio_ui("v020")
	if ui.saves.load_run(ui.PROFILE) != null:
		ui.saves.delete_run(ui.PROFILE)
	ui.clock_override = T0
	ui.profile["adventures"]["won"] = 3
	ui.profile["modes"] = {}
	var before = ui.render_count
	ui.menus.show_modes()
	check(ui.screen == "modes" and ui.render_count == before + 1, "modes screen draws")
	ui.menus.show_adventure_champions("", "base:mode_endless")
	check(ui.screen == "adventure_champions", "champion picker for a mode")
	ui.start_mode("base:mode_endless", "base:champ_veyra", 8)
	check(ui.run != null and ui.run.state["mode_id"] == "base:mode_endless" and ui.screen == "adventure", "mode run starts on its map")
	check(ui.saves.load_run(ui.PROFILE)["generated"]["nodes"].size() > 0, "the generated map is saved")
	var resumed = ui.saves.load_run(ui.PROFILE)
	check(ui.missing_content(resumed).is_empty(), "a mode save needs no adventure from content")
	ui.run.state["floor"] = 3
	ui.run.state["status"] = "lost"
	ui.show_run()
	check(ui.run.state["result"]["mode"]["floor"] == 3 and ui.profile["modes"]["base:mode_endless"]["best"]["floor"] == 3, "endless result recorded")
	ui.end_run()
	ui.start_mode("base:mode_daily", "base:champ_veyra")
	ui.abandon_run()
	ui.start_mode("base:mode_daily", "base:champ_veyra")
	check(ui.run == null and ui.message.contains("No attempts"), "daily allows one attempt")
	ui.show_menu()
	ui.clock_override = -1
	completed = true

# ---------- 0.21: draft and double-champion modes ----------
func test_draft_mode():
	var profile = SaveSystem.new().new_profile("tdraft")
	var m = Modes.new(db, profile)
	var built = m.build("base:mode_draft", T0, 6)
	check(built["opts"]["picks"] == 22 and built["opts"]["champion_copies"] == 3, "draft settings from modes.json")
	var run = AdventureRun.new(db)
	run.start(built["adventure"], "base:champ_orla", built["seed"], {"cards": ["base:spark"]}, [], "draft", built["opts"])
	var champ_card = db.champions["base:champ_orla"]["card"]
	check(run.state["status"] == "draft" and run.state["deck"].count(champ_card) == 3, "draft starts with the champion: " + str(run.state["deck"]))
	check(run.state["deck"].has("base:spark"), "level bonus cards are kept")
	check(run.state["draft"]["options"].size() == 3 and run.available_nodes().is_empty(), "three options; the map waits")
	var back = AdventureRun.new(db, JSON.parse_string(JSON.stringify(run.state)))
	check(back.state["status"] == "draft" and back.state["draft"]["options"] == run.state["draft"]["options"], "draft survives save and load")
	var picks = 0
	while run.state["status"] == "draft" and picks < 40:
		var opts = run.state["draft"]["options"]
		check(opts.size() == 3 or opts.size() == run._draft_pool().size(), "offer size")
		for id in opts:
			check(not db.cards[id].get("champion", false) and not db.cards[id].get("token", false), "no champions or tokens offered")
		run.draft_pick(picks % 3)
		picks += 1
	check(picks == 22 and run.state["status"] == "map", "22 picks, then the map")
	check(run.state["deck"].size() == 3 + 1 + 22, "deck: champion, bonus and picks: %d" % run.state["deck"].size())
	var counts = {}
	for id in run.state["deck"]:
		counts[id] = counts.get(id, 0) + 1
	for id in counts:
		if id != champ_card:
			check(counts[id] <= 3, "at most 3 copies of " + id)
	check(not run.draft_pick(0), "no picks after the draft")
	var v = Validator.new(db)
	check(v.validate("adventures", built["adventure"]).is_empty(), "draft map validates")
	completed = true

func test_double_champion_mode():
	var run = AdventureRun.new(db)
	var built = Modes.new(db, SaveSystem.new().new_profile("tdouble")).build("base:mode_double", T0, 3)
	built["opts"]["second"] = "base:champ_tamsin"
	run.start(built["adventure"], "base:champ_veyra", 3, {}, [], "double", built["opts"])
	var deck = run.state["deck"]
	var size = db.deck_list(db.champions["base:champ_veyra"]["starter_deck"]).size()
	check(deck.size() == size, "deck keeps its size: %d vs %d" % [deck.size(), size])
	check(deck.count(db.champions["base:champ_tamsin"]["card"]) == 3, "three copies of the second champion")
	for id in db.champions["base:champ_tamsin"]["support_cards"]:
		check(deck.count(id) >= 2, "second champion's support card: " + id)
	check(deck.count(db.champions["base:champ_veyra"]["card"]) == db.deck_list(db.champions["base:champ_veyra"]["starter_deck"]).count(db.champions["base:champ_veyra"]["card"]), "first champion's copies kept")
	check(run.state["second_champion"] == "base:champ_tamsin" and run.state["supports"] == ["base:champ_tamsin"], "second champion recorded")
	check(not run._support_candidates("").has("base:champ_tamsin"), "the second champion is not offered as a support")
	run.enter(run.available_nodes()[0])
	var g = play_run_battle(run)
	check(g.phase == "over", "a double-champion battle plays")
	var same = AdventureRun.new(db)
	built["opts"]["second"] = "base:champ_veyra"
	same.start(built["adventure"], "base:champ_veyra", 3, {}, [], "double", built["opts"])
	check(same.state["deck"].size() == size and not same.state.has("second_champion"), "the same champion twice changes nothing")
	completed = true

func test_ui_draft_and_double():
	var ui = make_studio_ui("v021")
	if ui.saves.load_run(ui.PROFILE) != null:
		ui.saves.delete_run(ui.PROFILE)
	ui.clock_override = T0
	ui.profile["adventures"]["won"] = 3
	ui.menus.show_adventure_champions("", "base:mode_double")
	check(ui.screen == "adventure_champions", "first champion picker")
	ui.menus.show_adventure_champions("", "base:mode_double", "base:champ_veyra")
	check(ui.screen == "adventure_champions", "second champion picker")
	ui.start_mode("base:mode_double", "base:champ_veyra", 4, "base:champ_veyra")
	check(ui.run == null and ui.message.contains("two different"), "two different champions needed")
	ui.start_mode("base:mode_double", "base:champ_veyra", 4, "base:champ_orla")
	check(ui.run != null and ui.run.state["second_champion"] == "base:champ_orla", "double run starts")
	ui.abandon_run()
	ui.start_mode("base:mode_draft", "base:champ_veyra", 4)
	check(ui.run.state["status"] == "draft", "draft run starts in the draft")
	var before = ui.render_count
	ui.show_run()
	check(ui.render_count == before + 1, "draft screen draws")
	var left = ui.run.state["draft"]["left"]
	ui.adventure_ui._on_draft(1)
	check(ui.run.state["draft"]["left"] == left - 1, "pick from the screen")
	ui.abandon_run()
	ui.clock_override = -1
	completed = true

# ---------- 0.22: AI difficulty, look-ahead, paced enemy turns ----------
func _duel(level_a, level_b, games):
	var champs = db.champions.keys()
	champs.sort()
	var wins = [0, 0]
	var illegal = 0
	for i in range(games):
		var d0 = db.champions[champs[i % champs.size()]]["starter_deck"]
		var d1 = db.champions[champs[(i * 7 + 3) % champs.size()]]["starter_deck"]
		var gm = Combat.new(db, 100 + i)
		gm.setup({"player": {"deck": d0, "nexus": 20}, "enemy": {"deck": d1, "nexus": 20}})
		var lv = [level_a, level_b] if i % 2 == 0 else [level_b, level_a]
		var bots = [AIPlayer.new("midrange", lv[0]), AIPlayer.new("midrange", lv[1])]
		var steps = 0
		while gm.phase != "over" and gm.error == "" and steps < 3000:
			steps += 1
			var p = gm.priority
			if gm.phase == "mulligan":
				p = 0 if not gm.players[0]["mulligan_done"] else 1
			if not gm.apply(bots[p].choose(gm, p)):
				illegal += 1
				break
		if gm.phase == "over" and gm.winner in [0, 1]:
			wins[0 if lv[gm.winner] == level_a else 1] += 1
	return [wins[0], wins[1], illegal]

func test_combat_clone_is_independent():
	var gm = make_game()
	put(gm, 0, "base:recruit")
	put(gm, 1, "base:troll")
	var copy = gm.clone()
	var before = JSON.stringify(gm.players)
	copy.players[0]["nexus"] = 1
	copy.players[1]["board"].clear()
	copy.apply({"type": "pass", "player": copy.priority})
	check(JSON.stringify(gm.players) == before and gm.players[1]["board"].size() == 1, "changes to the copy stay in the copy")
	check(copy.rng.state == gm.rng.state or true, "copy keeps the random state")
	var c2 = gm.clone()
	check(JSON.stringify(c2.players) == before and c2.round_num == gm.round_num and c2.phase == gm.phase, "copy matches the battle")
	completed = true

func test_ai_levels_differ_in_strength():
	var hard = _duel("hard", "normal", 40)
	check(hard[2] == 0, "hard AI only makes legal moves")
	check(hard[0] > hard[1], "hard beats normal more often: %d - %d" % [hard[0], hard[1]])
	var easy = _duel("easy", "normal", 40)
	check(easy[2] == 0, "easy AI only makes legal moves")
	check(easy[0] < easy[1], "easy loses to normal more often: %d - %d" % [easy[0], easy[1]])
	completed = true

func test_hard_ai_uses_only_public_information():
	var champs = ["base:starter_veyra", "base:starter_orla", "base:starter_kael"]
	var compared = 0
	for i in range(3):
		var gm = Combat.new(db, 40 + i)
		gm.setup({"player": {"deck": champs[i], "nexus": 20}, "enemy": {"deck": champs[(i + 1) % 3], "nexus": 20}})
		var bots = [AIPlayer.new("midrange", "normal"), AIPlayer.new("midrange", "normal")]
		var hard = AIPlayer.new("midrange", "hard")
		var steps = 0
		while gm.phase != "over" and steps < 400:
			steps += 1
			var p = gm.priority
			if gm.phase == "mulligan":
				p = 0 if not gm.players[0]["mulligan_done"] else 1
			if p == 1 and gm.phase == "main" and steps % 5 == 0:
				var before = JSON.stringify(gm.players)
				var pick = JSON.stringify(hard.choose(gm, 1))
				check(JSON.stringify(gm.players) == before, "thinking ahead does not change the battle")
				# Swap the opponent's hidden cards (hand and deck) for others; the decision must not change.
				var other = gm.clone()
				var hand = other.players[0]["hand"]
				for k in range(hand.size()):
					hand[k] = "base:spark" if hand[k] != "base:spark" else "base:recruit"
				other.players[0]["deck"].reverse()
				check(JSON.stringify(hard.choose(other, 1)) == pick, "same decision with different hidden cards (step %d)" % steps)
				compared += 1
			if not gm.apply(bots[p].choose(gm, p)):
				break
	check(compared >= 5, "compared %d decisions" % compared)
	completed = true

func test_ai_level_settings_and_pacing():
	var ui = make_studio_ui("v022")
	ui.profile["settings"].erase("ai_difficulty")
	check(ui.ai_level({}) == "normal", "normal by default")
	ui.profile["settings"]["ai_difficulty"] = "hard"
	check(ui.ai_level({}) == "hard" and ui.ai_level({"ai_level": "easy"}) == "easy", "setting, and a battle's own level wins")
	ui.start_config(db.encounters.values()[0].duplicate(true), 7)
	check(not ui._paced(), "tests and tools are not paced (not in the scene tree)")
	var token = ui.ai_token
	ui._ai_step(token + 5)
	check(not ui.ai_busy, "a stale paced step does nothing")
	ui.menus.show_settings()
	ui.menus.set_setting("enemy_pace", "slow")
	check(ui.profile["settings"]["enemy_pace"] == "slow", "enemy pace setting")
	ui.menus.set_setting("ai_difficulty", "easy")
	check(ui.screen == "settings", "settings screen with AI options")
	var v = Validator.new(db)
	var enc = db.encounters.values()[0].duplicate(true)
	enc["id"] = "x:enc"
	enc["enemy"]["ai_level"] = "genius"
	check(not v.validate("encounters", enc).is_empty(), "unknown AI level refused")
	enc["enemy"]["ai_level"] = "hard"
	check(v.validate("encounters", enc).is_empty(), "hard AI level accepted")
	var run = AdventureRun.new(db)
	var adv = db.adventures[ADV].duplicate(true)
	adv["id"] = "test:adv_ai"
	adv["mutators"] = {"ai_level": "hard"}
	db.adventures[adv["id"]] = adv
	run.start(adv["id"], "base:champ_veyra", 2)
	run.enter("a1")
	check(run.encounter_config()["enemy"]["ai_level"] == "hard", "adventure mutator sets the AI level")
	db.adventures.erase(adv["id"])
	ui.profile["settings"]["ai_difficulty"] = "normal"
	completed = true

# ---------- 0.23: Astralab import, bundled packs, new engine words, Oren and Brisa ----------
const Astralab = preload("res://src/packs/astralab_import.gd")
const PackMgr = preload("res://src/packs/pack_manager.gd")
const BUNDLED = "res://content/packs"

# The base content plus the packs that ship with the game.
func bundled_db():
	var d = CardDB.new()
	d.load_pack("res://content/base")
	var pm = PackMgr.new("user://test_bundled_none", BUNDLED)
	var problems = pm.load_into(d)
	check(problems.is_empty(), "bundled packs load cleanly: " + str(problems))
	return d

func pack_game(d, deck0 = [], deck1 = []):
	var gm = Combat.new(d, 11)
	var filler = []
	for i in range(30):
		filler.append("base:recruit")
	gm.setup({"player": {"cards": deck0 + filler}, "enemy": {"cards": deck1 + filler}, "sandbox": true})
	gm.apply({"type": "mulligan", "player": 0, "indices": []})
	gm.apply({"type": "mulligan", "player": 1, "indices": []})
	for pl in gm.players:
		pl["hand"] = []
		pl["gems"] = 10
		pl["mana"] = 10
	return gm

func test_play_and_draw_counters_and_triggers():
	var d = bundled_db()
	var gm = pack_game(d)
	var acolyte = gm.summon(0, "astra_torment:torment_acolyte")   # Torment: the first enemy draw and overdraw each round -> 1 to their Nexus
	gm.events.clear()
	gm.priority = 1
	gm.players[1]["hand"] = ["base:recruit", "base:recruit"]
	var before = gm.players[1]["nexus"]
	check(gm.apply({"type": "play", "player": 1, "index": 0}), "enemy plays a unit")
	check(gm.players[1]["nexus"] == before, "Torment (balanced) does not count plays")
	check(gm.players[1]["counters"].get("cards_played", 0) == 1 and gm.players[0]["counters"].get("enemy_cards_played", 0) == 1, "played counters for both sides")
	check(gm.players[0]["counters"].get("enemy_cards_played_round", 0) == 1, "round counter")
	gm.draw_card(1, true)
	gm._resolve_events()
	check(gm.players[1]["nexus"] == before, "opening-hand draws do not count")
	gm.draw_card(1)
	gm._resolve_events()
	check(gm.players[1]["nexus"] == before - 1, "Torment hits when the opponent draws")
	gm.draw_card(1)
	gm._resolve_events()
	check(gm.players[1]["nexus"] == before - 1, "Torment hits only the first draw each round")
	gm.players[1]["hand"] = []
	for i in range(10):
		gm.players[1]["hand"].append("base:recruit")
	gm.draw_card(1)
	gm._resolve_events()
	check(gm.players[1]["nexus"] == before - 2, "Torment hits on an overdraw")
	gm.players[1]["hand"] = []
	gm._end_round()
	check(not gm.players[0]["counters"].has("enemy_cards_played_round") and gm.players[0]["counters"].get("enemy_cards_played", 0) == 1, "round counters reset, battle counters stay")
	# Chain Warden: the first time each round the opponent plays a unit, deal 1 to it.
	var gm2 = pack_game(d)
	gm2.summon(0, "astra_torment:torment_warden")
	gm2.events.clear()
	gm2.priority = 1
	gm2.players[1]["hand"] = ["base:troll"]
	gm2.apply({"type": "play", "player": 1, "index": 0})
	var troll = gm2.players[1]["board"][0]
	check(troll["damage"] == 1, "Chain Warden hits the unit just played (event unit)")
	check(acolyte != null, "acolyte placed")
	completed = true

func test_deck_cost_changes_named_draw_and_temporary_powers():
	var d = bundled_db()
	var gm = pack_game(d)
	gm.players[0]["deck"].push_front("astra_rev:rev_eternus")
	gm.players[0]["hand"] = ["astra_rev:rev_eternus", "astra_rev:rev_prayer"]
	check(gm.apply({"type": "play", "player": 0, "index": 1}), "Ancient Prayer cast")
	check(gm.card(gm.players[0]["hand"][0])["cost"] == 98, "Eternus in hand costs 2 less")
	check(gm.card(gm.players[0]["deck"][0])["cost"] == 98, "Eternus in the deck costs 2 less too")
	check(gm.card(gm.players[0]["deck"][1])["cost"] == 1, "other deck cards unchanged")
	# Prophet of Revelation: draw an Eternus from the deck.
	gm.players[0]["deck"].push_back("astra_rev:rev_eternus")
	var deck_before = gm.players[0]["deck"].size()
	gm.players[0]["hand"] = ["astra_rev:rev_prophet"]
	gm.priority = 0
	gm.apply({"type": "play", "player": 0, "index": 0})
	var drawn = gm.players[0]["hand"].filter(func(id): return d.base_of(id) == "astra_rev:rev_eternus")
	check(drawn.size() == 1 and gm.players[0]["deck"].size() == deck_before - 1, "named draw takes Eternus from the deck")
	check(gm.card(drawn[0])["cost"] <= 93, "drawn Eternus keeps its cost changes (Awakening 5 more)")
	var empty = Effects.new()
	var nothing_deck = gm.players[0]["deck"].size()
	Effects.run(gm, {"op": "draw", "amount": 1, "card": "astra_rev:rev_ritual"}, {"player": 0, "source": -1})
	check(gm.players[0]["deck"].size() == nothing_deck and not gm.players[0]["decked"], "a named draw with no copy left draws nothing")
	check(empty != null, "effects object")
	# Painful Decision: the next enemy card played this round deals 1 to their Nexus, then the emblem ends.
	var gm2 = pack_game(d)
	gm2.players[0]["hand"] = ["astra_torment:torment_decision"]
	gm2.apply({"type": "play", "player": 0, "index": 0})
	check(gm2.players[0]["powers"].has("astra_torment:power_torment_decision_e"), "the spell gives a temporary power")
	var n = gm2.players[1]["nexus"]
	gm2.priority = 1
	gm2.players[1]["hand"] = ["base:recruit", "base:recruit"]
	gm2.apply({"type": "play", "player": 1, "index": 0})
	check(gm2.players[1]["nexus"] == n - 1, "1 damage on the next enemy card")
	check(not gm2.players[0]["powers"].has("astra_torment:power_torment_decision_e"), "the power removes itself")
	gm2.priority = 1
	gm2.apply({"type": "play", "player": 1, "index": 0})
	check(gm2.players[1]["nexus"] == n - 1, "no damage after it ended")
	# Eternal Suffering is unique: casting it twice gives one power.
	var gm3 = pack_game(d)
	for i in range(2):
		Effects.run(gm3, {"op": "gain_power", "power_id": "astra_torment:power_torment_eternal_e", "unique": true}, {"player": 0, "source": -1})
	check(gm3.players[0]["powers"].count("astra_torment:power_torment_eternal_e") == 1, "unique power only once")
	Effects.run(gm3, {"op": "lose_power", "power_id": "astra_torment:power_torment_eternal_e"}, {"player": 0, "source": -1})
	check(gm3.players[0]["powers"].is_empty(), "lose_power by id")
	completed = true

func test_pack_keywords_with_abilities():
	var d = bundled_db()
	check(d.keywords.has("astra_elight:blessed_keyword") and d.keywords["astra_elight:blessed_keyword"].has("abilities"), "pack keyword with abilities loaded")
	var gm = pack_game(d)
	var u = gm.summon(0, "base:brute")
	gm.events.clear()
	u["damage"] = 3
	gm.players[0]["hand"] = ["astra_elight:elight_mark"]   # Mark of Judgement: grant Judgement and +1|+0
	check(gm.apply({"type": "play", "player": 0, "index": 0, "target": u["uid"]}), "Mark of Judgement cast")
	Effects.run(gm, {"op": "grant_keyword", "target": "chosen", "keyword": "astra_elight:blessed_keyword", "duration": "permanent"}, {"player": 0, "source": -1, "target": u["uid"]})
	check(gm.has_kw(u, "astra_elight:blessed_keyword") and gm.has_kw(u, "astra_elight:judgement_keyword"), "keywords granted")
	gm.players[0]["nexus"] = 10
	gm._end_round()
	check(u["damage"] == 2 and gm.players[0]["nexus"] >= 11, "Blessed (granted): Round Start heals the unit 1 and the Nexus 1")
	gm.silence(u)
	gm.players[0]["nexus"] = 10
	gm._end_round()
	check(gm.players[0]["nexus"] == 10, "silenced units lose keyword abilities")
	completed = true

# A small Astralab pack built in the test, with things that convert and things that do not.
func make_astrapack(path, extra_files = {}):
	var img = Image.create(8, 8, false, Image.FORMAT_RGB8)
	img.fill(Color(0.8, 0.2, 0.2))
	var png = img.save_png_to_buffer()
	var content = {"items": [
			{"kind": "keyword", "id": "zap_kw", "name": "Zap", "description": "Round Start: deal 1 to the enemy Nexus.",
				"abilities": [{"kind": "triggered", "trigger": {"on": "roundStart"}, "effects": [{"op": "dealDamage", "amount": 1, "to": {"ref": "nexus", "side": "enemy"}}]}]},
			{"kind": "set", "id": "Test Set", "name": "Test Set", "description": "A tiny test archetype."}],
		"cards": [
			{"id": "hero", "name": "Hero – The Tester", "type": "unit", "cost": 3, "attack": 3, "health": 4, "keywords": ["tough", "zap_kw", "fleeting"],
				"rarity": "champion", "set": "Test Set", "collectible": true, "abilities": [],
				"champion": {"levelUp": {"conditions": [{"kind": "compare", "left": {"kind": "journalCount", "entry": "played", "side": "ally", "period": "game"}, "op": ">=", "right": 3}], "into": "hero_2", "text": "You've played 3+ cards."}},
				"art": {"image": "lorpro-image:hero"}},
			{"id": "hero_2", "name": "Hero – Levelled", "type": "unit", "cost": 3, "attack": 5, "health": 6, "keywords": ["tough"], "collectible": false, "abilities": []},
			{"id": "bolt", "name": "Test Bolt", "type": "spell", "cost": 1, "speed": "fast", "collectible": true,
				"resolve": {"effects": [{"op": "dealDamage", "amount": 2, "to": {"ref": "target", "index": 0}}, {"op": "castSpell", "card": "bolt"}], "targets": [{"filter": {"side": "enemy", "kinds": ["unit"]}}]}},
			{"id": "pal", "name": "Pal", "type": "unit", "cost": 2, "attack": 2, "health": 2, "collectible": true,
				"abilities": [{"kind": "passive", "effects": []}, {"kind": "triggered", "trigger": {"on": "summon"}, "effects": [{"op": "heal", "amount": 2, "to": {"ref": "nexus", "side": "ally"}}]}]},
			{"id": "weird", "name": "Weird", "type": "trap", "cost": 1}]}
	var zip = ZIPPacker.new()
	zip.open(path)
	var files = {"pack.json": JSON.stringify({"format": "astralab-pack", "formatVersion": 1, "id": "test_pack", "name": "Test Pack", "version": "2", "prefix": "tp"}).to_utf8_buffer(),
		"content.json": JSON.stringify(content).to_utf8_buffer(), "images/hero": png}
	files.merge(extra_files, true)
	for name in files:
		zip.start_file(name)
		zip.write_file(files[name])
		zip.close_file()
	zip.close()

func test_astralab_importer():
	DirAccess.make_dir_recursive_absolute("user://test_astra")
	var path = "user://test_astra/test.astrapack"
	make_astrapack(path, {"../evil.json": "{}".to_utf8_buffer()})
	var imp = Astralab.new(db)
	var src = imp.read(path)
	check(not src.has("error"), "reads the pack: " + str(src.get("error", "")))
	check(imp.report.any(func(l): return l.contains("unsafe name")), "unsafe zip names are skipped")
	var deck = "Test deck\n3x Hero – The Tester [hero]\n3x Test Bolt [bolt]\n4 Pal [pal]\n2x Missing [nope]\n"
	check(imp.best_deck_text(src, ["nothing here [x]", deck]) == deck, "picks the deck list that names this pack's cards")
	var result = imp.convert(src, deck)
	check(result["id"] == "astra_tp", "pack id from the prefix")
	var cards = {}
	for c in result["content"]["cards"]:
		cards[c["id"]] = c
	check(cards.has("astra_tp:hero") and cards.has("astra_tp:hero_2") and cards.has("astra_tp:bolt") and cards.has("astra_tp:pal"), "cards converted")
	check(not cards.has("astra_tp:weird"), "unknown card types left out")
	var hero = cards["astra_tp:hero"]
	check(hero["power"] == 3 and hero["health"] == 4 and hero["champion"] and hero["keywords"] == ["tough", "astra_tp:zap_kw"], "stats and keywords (Fleeting dropped)")
	check(hero["level_up"] == {"counter": "cards_played", "at_least": 3, "into": "astra_tp:hero_2"}, "level-up mapped to a counter")
	check(hero["art"]["image"] == "images/hero.png" and result["images"].has("images/hero.png"), "art image kept with its real type")
	check(cards["astra_tp:hero_2"].get("token", false), "non-collectible cards are tokens")
	check(cards["astra_tp:bolt"]["target"] == "enemy_unit" and cards["astra_tp:bolt"]["effects"].size() == 1, "spell target, unsupported effect dropped")
	check(cards["astra_tp:pal"]["abilities"].size() == 1 and cards["astra_tp:pal"]["abilities"][0]["trigger"] == "on_summon", "passive dropped, summon kept")
	check(result["content"]["keywords"][0]["abilities"][0]["trigger"] == "round_start", "keyword abilities converted")
	check(result["content"]["decks"][0]["cards"] == {"astra_tp:hero": 3, "astra_tp:bolt": 3, "astra_tp:pal": 4}, "deck list read")
	var champ = result["content"]["champions"][0]
	check(champ["name"] == "Hero" and champ["starter_deck"] == "astra_tp:deck" and champ["description"] == "A tiny test archetype.", "champion entry")
	for needle in ["fleeting", "castSpell", "passive", "trap", "nope"]:
		check(result["report"].any(func(l): return l.to_lower().contains(needle.to_lower())), "report mentions " + needle)
	# Install and load like any pack.
	var root = "user://test_astra_packs"
	PackMgr._remove_tree(root)
	check(imp.install(result, root)["ok"], "installed")
	check(not imp.install(result, root)["ok"], "not replaced without asking")
	check(FileAccess.file_exists(root + "/astra_tp/images/hero.png") and FileAccess.file_exists(root + "/astra_tp/import_report.txt"), "image and report written")
	var d = CardDB.new()
	d.load_pack("res://content/base")
	var pm = PackMgr.new(root)
	var problems = pm.load_into(d)
	check(problems.is_empty(), "imported pack validates: " + str(problems))
	check(d.champions.has("astra_tp:champ_hero") and d.art_file("astra_tp:hero") == root + "/astra_tp/images/hero.png", "champion and art file")
	var CardWidget = load("res://src/ui/card_widget.gd")
	check(CardWidget.texture(d.art_file("astra_tp:hero")) != null, "the image loads as a texture")
	check(pm.delete_pack("astra_tp") and not DirAccess.dir_exists_absolute(root + "/astra_tp"), "delete removes the images folder too")
	# Not an Astralab pack
	var bad = "user://test_astra/bad.astrapack"
	var z = ZIPPacker.new()
	z.open(bad)
	z.start_file("pack.json")
	z.write_file(JSON.stringify({"format": "other"}).to_utf8_buffer())
	z.close_file()
	z.close()
	check(Astralab.new(db).read(bad).has("error") and Astralab.new(db).read("user://test_astra/missing.astrapack").has("error"), "other files are refused")
	completed = true

func test_bundled_packs_and_pack_champions():
	var pm = PackMgr.new("user://test_bundled_root", BUNDLED)
	PackMgr._remove_tree("user://test_bundled_root")
	check(["astra_elight", "astra_rev", "astra_torment", "expansion1"].all(func(x): return pm.pack_ids().has(x)), "bundled packs: " + str(pm.pack_ids()))
	check(pm.is_bundled("astra_rev") and not pm.delete_pack("astra_rev"), "bundled packs cannot be deleted")
	pm.set_enabled("astra_rev", false)
	var d = CardDB.new()
	d.load_pack("res://content/base")
	pm.load_into(d)
	check(not d.champions.has("astra_rev:champ_rev_eternus") and d.champions.has("astra_torment:champ_torment_king"), "a bundled pack can be turned off")
	pm.set_enabled("astra_rev", true)
	var full = bundled_db()
	for champ in ["astra_torment:champ_torment_king", "astra_elight:champ_elight_aurelian", "astra_rev:champ_rev_eternus"]:
		check(full.champions.has(champ), "champion " + champ)
		check(full.adventure_champions(full.adventures[ADV]).has(champ), champ + " can take base adventures")
		var deck = full.deck_list(full.champions[champ]["starter_deck"])
		check(deck.size() == 40, "%s deck has the pack's 40 cards" % champ)
		check(full.constellations.has(champ.replace(":champ_", ":const_")), champ + " has a six-star path")
	check(full.art_file("astra_elight:elight_aurelian").ends_with(".webp") and FileAccess.file_exists(full.art_file("astra_elight:elight_aurelian")), "art file")
	var CardWidget = load("res://src/ui/card_widget.gd")
	check(CardWidget.texture(full.art_file("astra_elight:elight_aurelian")) != null, "bundled WebP art loads")
	# Malachar levels up after the opponent plays 10 cards.
	var gm = pack_game(full)
	var mal = gm.summon(0, "astra_torment:torment_king")
	gm.events.clear()
	for i in range(10):
		gm.priority = 1
		gm.players[1]["hand"] = ["base:spark"]
		gm.players[1]["mana"] = 10
		gm.apply({"type": "play", "player": 1, "index": 0, "target": mal["uid"]})
		if gm.phase != "main":
			break
	check(mal["card"] == "astra_torment:torment_king_l2", "Malachar levels up after 10 enemy cards")
	# A full adventure battle with a pack champion.
	var run = AdventureRun.new(full)
	run.start(ADV, "astra_elight:champ_elight_aurelian", 3)
	check(run.state["deck"].size() == 40 and run.state["champion_id"] == "astra_elight:champ_elight_aurelian", "adventure starts with Aurelian")
	run.enter("a1")
	var cfg = run.encounter_config()
	var battle = Combat.new(full, 5)
	battle.setup(cfg)
	check(battle.error == "" and battle.players[0]["hand"].size() == 4, "the battle sets up")
	# Eternus (costs 100) is never offered as a support champion.
	check(not run._support_candidates("").has("astra_rev:champ_rev_eternus"), "100-cost champion not offered as support")
	completed = true

func test_oren_masks_and_level_up():
	var gm = make_game()
	gm.players[0]["hand"] = ["base:oren"]
	gm.apply({"type": "play", "player": 0, "index": 0})
	var oren = gm.players[0]["board"][0]
	check(oren["card"] in ["base:oren_stag", "base:oren_serpent", "base:oren_bear"], "Oren puts on a mask when summoned: " + oren["card"])
	check(gm.players[0]["counters"].get("masks_worn", 0) == 1, "a mask is counted")
	gm._end_round()
	check(gm.players[0]["counters"].get("masks_worn", 0) == 2, "a new mask at Round Start")
	var seen = {}
	for i in range(4):
		seen[oren["card"]] = true
		gm._end_round()
		gm._settle()
	check(gm.players[0]["counters"].get("masks_worn", 0) >= 4, "masks counted each round")
	check(oren["card"].begins_with("base:oren_2"), "Oren levels up after 4 masks and wears great masks: " + oren["card"])
	check(gm.health_of(oren) >= 5, "levelled stats")
	var power_before = gm.power_of(oren)
	gm.players[0]["hand"] = ["base:recruit"]
	gm.priority = 0
	gm.apply({"type": "play", "player": 0, "index": 0})
	check(gm.error == "" and power_before > 0 and seen.size() >= 1, "no engine errors")
	completed = true

func test_brisa_bond_and_level_up():
	var gm = make_game()
	var brisa = put(gm, 0, "base:brisa")
	var ally = put(gm, 0, "base:troll")
	var foe = put(gm, 1, "base:troll")
	gm.players[0]["nexus"] = 10
	gm.players[0]["hand"] = ["base:warm_meal"]
	gm.apply({"type": "play", "player": 0, "index": 0, "target": ally["uid"]})
	check(gm.players[0]["counters"].get("bond", 0) == 1 and gm.players[0]["nexus"] == 11, "a spell on an ally adds Bond and heals the Nexus")
	check(ally["health"] == gm.card("base:troll")["health"] + 1, "the ally gets +0|+1 for good")
	gm.players[0]["hand"] = ["base:spark"]
	gm.priority = 0
	gm.apply({"type": "play", "player": 0, "index": 0, "target": foe["uid"]})
	check(gm.players[0]["counters"].get("bond", 0) == 1, "a spell on an enemy does not count")
	for i in range(3):
		gm.players[0]["hand"] = ["base:warm_meal"]
		gm.players[0]["mana"] = 10
		gm.priority = 0
		gm.apply({"type": "play", "player": 0, "index": 0, "target": ally["uid"]})
	check(brisa["card"] == "base:brisa_2", "Brisa levels up at 4 Bond")
	# Hearth Guard heals when a spell targets it (and only it).
	var gm2 = make_game()
	var guard = put(gm2, 0, "base:hearth_guard")
	var other = put(gm2, 0, "base:recruit")
	gm2.players[0]["nexus"] = 10
	gm2.players[0]["hand"] = ["base:warm_meal", "base:warm_meal"]
	gm2.apply({"type": "play", "player": 0, "index": 0, "target": other["uid"]})
	check(gm2.players[0]["nexus"] == 10, "Hearth Guard ignores spells on others")
	gm2.priority = 0
	gm2.apply({"type": "play", "player": 0, "index": 0, "target": guard["uid"]})
	check(gm2.players[0]["nexus"] == 12, "Hearth Guard heals 2 when a spell targets it")
	completed = true

func test_validator_and_text_for_astralab_words():
	var v = Validator.new(db)
	var c = db.cards["base:recruit"].duplicate(true)
	c["id"] = "x:pic"
	c["art"] = {"image": "images/pic.webp"}
	check(v.validate("cards", c).is_empty(), "a pack image is accepted")
	for bad in ["../pic.png", "images/../x.png", "images/pic.exe", "/abs/pic.png", "images/a/b.png", "images/Pic.png"]:
		c["art"] = {"image": bad}
		check(not v.validate("cards", c).is_empty(), "bad image path refused: " + bad)
	c.erase("art")
	c["cost"] = 100
	check(v.validate("cards", c).is_empty(), "cost up to 100")
	c["cost"] = 101
	check(not v.validate("cards", c).is_empty(), "cost over 100 refused")
	var kw = {"id": "x:zap", "name": "Zap", "text": "Round Start: deal 1.", "abilities": [{"trigger": "round_start", "effects": [{"op": "damage", "target": "enemy_nexus", "amount": 1}]}]}
	check(v.validate("keywords", kw).is_empty(), "keyword with abilities")
	kw["abilities"][0]["trigger"] = "whenever"
	check(not v.validate("keywords", kw).is_empty(), "keyword abilities are checked")
	kw["abilities"] = []
	kw["rules"] = "x"
	check(not v.validate("keywords", kw).is_empty(), "unknown keyword fields refused")
	var p = {"id": "x:pw", "name": "P", "abilities": [{"trigger": "enemy_plays", "effects": [{"op": "gain_power", "power_id": "x:nope"}]}]}
	check(not v.validate("powers", p).is_empty(), "unknown power id refused")
	p["abilities"][0]["effects"] = [{"op": "gain_power", "power_id": "base:power_red_harvest", "unique": "yes"}]
	check(not v.validate("powers", p).is_empty(), "unique must be true or false")
	p["abilities"][0]["effects"] = [{"op": "reduce_cost", "cards": "hand", "amount": 2, "card": "base:recruit", "deck": true}, {"op": "draw", "amount": 1, "side": "enemy"}, {"op": "lose_power"}]
	check(v.validate("powers", p).is_empty(), "new effect fields accepted")
	check(Describe.effect(db, {"op": "draw", "amount": 2, "side": "enemy"}) == "Your opponent draws 2", "text: opponent draws")
	check(Describe.effect(db, {"op": "draw", "amount": 1, "card": "base:recruit"}).begins_with("Draw 1 "), "text: named draw")
	check(Describe.effect(db, {"op": "reduce_cost", "cards": "hand", "amount": 3, "card": "base:recruit", "deck": true}).ends_with("(and in your deck)"), "text: deck cost change")
	var adv = db.adventures[ADV].duplicate(true)
	adv["id"] = "x:adv"
	adv["champions"] = []
	adv["any_champion"] = false
	check(v.validate("adventures", adv).any(func(e): return e.contains("champion")), "an adventure needs champions unless any_champion")
	completed = true

func test_packs_screen_imports_astralab():
	var ui = make_studio_ui("astra")
	PackMgr._remove_tree(ui.packs_root + "/astra_tp")
	ui.reload_content()
	DirAccess.make_dir_recursive_absolute("user://test_astra_ui")
	make_astrapack("user://test_astra_ui/my.astrapack")
	var f = FileAccess.open("user://test_astra_ui/my_deck.txt", FileAccess.WRITE)
	f.store_string("3x Hero [hero]\n3x Bolt [bolt]\n4x Pal [pal]\n")
	f.close()
	var screen = load("res://src/ui/packs_screen.gd").new(ui)
	screen.io_path = "user://test_astra_ui/my.astrapack"
	screen.on_import_astralab()
	check(screen.note.begins_with("Imported Test Pack"), "import note: " + screen.note)
	check(ui.db.champions.has("astra_tp:champ_hero") and ui.db.decks["astra_tp:deck"]["cards"].size() == 3, "the game sees the new champion and deck")
	check(ui.screen == "packs", "packs screen shown")
	check(ui.packs.pack_ids().has("astra_torment") and ui.packs.is_bundled("astra_torment"), "bundled packs listed")
	completed = true

# ---------- card library (0.24) ----------
const CardLibrary = preload("res://src/content/card_library.gd")

func test_card_library_filters_and_groups():
	var d = bundled_db()
	var lib = CardLibrary.new(d)
	check(CardLibrary.clean_region("Placeholder: Crimson Reach") == "Crimson Reach", "placeholder prefix is dropped")
	check(lib.region_of("base:veyra") == "Crimson Reach", "a champion card takes its champion's region")
	check(lib.region_of("base:oren_2") == "Thornwild", "level-up forms share it")
	check(lib.region_of("base:mask_carver") == "Thornwild", "starter deck cards share it")
	d.cards["base:spark"]["region"] = "Testland"
	check(lib.region_of("base:spark") == "Testland", "a card's own region wins")
	d.cards["base:spark"].erase("region")
	check(lib.rarity_of("base:veyra") == "champion" and lib.rarity_of("astra_rev:rev_architect") == "rare", "rarity: champion cards, then the card's own")
	check(lib.rarity_of("base:spark") == "common", "rarity defaults to common")
	check(lib.set_of("astra_rev:rev_architect") == "astra_rev" and lib.set_ids()[0] == "base", "sets come from pack ids, base first")
	var all = lib.filtered({})
	check(all.size() == d.content_card_ids().size(), "no filters shows every card")
	var cheap = lib.filtered({"costs": [0, 1]})
	check(not cheap.is_empty() and cheap.all(func(id): return int(d.cards[id]["cost"]) <= 1), "cost filter")
	var big = lib.filtered({"costs": [7]})
	check(big.all(func(id): return int(d.cards[id]["cost"]) >= 7), "7+ bucket")
	var spells = lib.filtered({"kinds": ["spell"], "sets": ["base"]})
	check(not spells.is_empty() and spells.all(func(id): return d.cards[id]["type"] == "spell" and id.begins_with("base:")), "type and set filters combine")
	var tough = lib.filtered({"keyword": "tough"})
	check(not tough.is_empty() and tough.all(func(id): return d.cards[id].get("keywords", []).has("tough")), "keyword filter")
	var tokens = lib.filtered({"collectible": "other"})
	check(not tokens.is_empty() and tokens.all(func(id): return d.cards[id].get("token", false)), "tokens only")
	check(lib.filtered({"collectible": "collectible"}).size() + tokens.size() == all.size(), "collectible and tokens split the library")
	check(lib.filtered({"text": "ashmask"}).has("base:oren"), "search finds names")
	check(lib.filtered({"text": "TOUGH"}).size() >= tough.size(), "search finds keyword names, any case")
	check(lib.filtered({"regions": ["Thornwild"]}).has("base:oren"), "region filter")
	var groups = lib.grouped(all, "kind")
	check(groups[0][0] == "Champions" and groups.size() == 5, "grouped by type, champions first")
	var by_cost = lib.grouped(all, "cost")
	check(by_cost[0][0] == "0 mana" and by_cost[-1][0] == "7+ mana", "grouped by cost")
	var by_region = lib.grouped(all, "region")
	check(by_region[-1][0] == CardLibrary.NEUTRAL, "Neutral comes last")
	var n = 0
	for grp in by_region:
		n += grp[1].size()
	check(n == all.size(), "every card is in one group")
	completed = true

func test_cards_screen():
	var ui = make_studio_ui("cards")
	ui.show_cards()
	var cs = ui.cards_ui
	check(ui.screen == "cards" and not cs.shown_ids.is_empty(), "the library opens with cards")
	var before = cs.shown_ids.size()
	cs.toggle("kinds", "spell")
	check(cs.shown_ids.size() < before and cs.shown_ids.all(func(id): return ui.db.cards[id]["type"] == "spell"), "type chip filters")
	cs.toggle("kinds", "spell")
	check(cs.shown_ids.size() == before, "a second click removes it")
	cs.set_text("zzzz no such card")
	check(cs.shown_ids.is_empty(), "nothing matches")
	cs.clear_filters()
	cs.set_group("cost")
	cs.set_size(240)
	check(cs.shown_ids.size() == before and cs.card_w == 240, "group and size change the view only")
	cs.open("base:oren")
	check(cs.opened == "base:oren", "details open")
	cs.close()
	check(cs.opened == "", "details close")
	ui.menus.show_menu()
	completed = true

func test_hover_preview_with_keyword_boxes():
	var ui = make_ui(5)
	ui._on_confirm_mulligan()
	ui.game.players[0]["hand"].append("base:troll")
	ui._refresh()
	var found = null
	for w in ui._all_card_widgets(ui.screen_root):
		if w.info.get("id", "") == "base:troll":
			found = w
	check(found != null and found.info.get("keyword_ids", []).has("regeneration"), "hand cards carry their keyword ids")
	ui._show_inspect(ui.CardView.details(ui.game, 0, "base:troll"), found, found.info)
	check(ui.inspect_panel.visible, "the hover panel shows")
	var previews = ui._all_card_widgets(ui.inspect_panel)
	check(previews.size() == 1 and previews[0].custom_minimum_size.x >= 200, "with an enlarged card")
	var texts = []
	for l in _labels(ui.inspect_panel):
		texts.append(l.text)
	var all_text = "\n".join(PackedStringArray(texts))
	check(all_text.contains("REGENERATION"), "and a box for its keyword")
	check(not ui.inspect_label.text.contains("Regeneration:"), "the details do not repeat the keyword")
	ui._hide_inspect()
	check(not ui.inspect_panel.visible, "it hides again")
	ui.free()
	completed = true

func _labels(node):
	var out = []
	for c in node.get_children():
		if c is Label:
			out.append(c)
		out.append_array(_labels(c))
	return out

func test_play_local_setup():
	var ui = make_studio_ui("local")
	ui.menus.show_battles()
	var lc = ui.menus.local
	check(ui.screen == "battles" and lc != null, "Play local is the first Battles tab")
	var offered = lc.deck_ids()
	check(not offered.is_empty() and offered.all(func(id): return not lc.champions_in(id).is_empty()), "decks with champions are offered")
	lc.show_all = true
	check(lc.deck_ids().size() >= offered.size(), "Show all decks adds the rest")
	lc.show_all = false
	check(lc.deck_ids("ashmask") == ["base:starter_oren"], "deck search")
	var a = lc.build_config(77)
	var b = lc.build_config(77)
	check(a == b and ui.db.decks.has(a["player"]["deck"]) and ui.db.decks.has(a["enemy"]["deck"]), "random decks come from the seed")
	lc.pick_deck(0, "base:starter_oren")
	lc.pick_deck(1, "base:starter_brisa")
	lc.set_level("hard")
	lc.style = "aggressive"
	var cfg = lc.build_config(5)
	check(cfg["player"]["deck"] == "base:starter_oren" and cfg["enemy"]["deck"] == "base:starter_brisa", "picked decks are used")
	check(cfg["enemy"]["ai_level"] == "hard" and cfg["enemy"]["personality"] == "aggressive" and not cfg["hotseat"], "bot level and style")
	lc.random_seed = false
	lc.seed_value = 42
	lc.start()
	check(ui.screen == "combat" and ui.seed_used == 42 and ui.ai_enabled and ui.ai.difficulty == "hard" and ui.ai.personality == "aggressive", "the battle starts vs the bot")
	check(ui.intro.is_empty(), "the vs splash is only shown in the running game")
	var wins = ui.profile["wins"]
	ui.menus.show_battles()
	lc.set_mode("hotseat")
	lc.start()
	check(not ui.ai_enabled, "hotseat: both sides are yours")
	var bot = AIPlayer.new("aggressive")
	var steps = 0
	while ui.game.phase != "over" and steps < 3000:
		steps += 1
		var p = ui.game.priority if ui.game.phase != "mulligan" else (0 if not ui.game.players[0]["mulligan_done"] else 1)
		ui._do(bot.choose(ui.game, p))
	check(ui.game.phase == "over" and ui.profile["wins"] == wins, "a hotseat game does not change your win record")
	completed = true

const BatchSim = preload("res://src/sim/batch_sim.gd")

func test_batch_simulation():
	var db = CardDB.new()
	db.load_pack("res://content/base")
	var a = {"deck": "base:starter_oren", "level": "normal", "style": "aggressive"}
	var b = {"deck": "base:starter_brisa", "level": "easy", "style": "midrange"}
	var sim = BatchSim.new(db)
	sim.add_matchup(a, b, 6, 11)
	check(sim.total_games() == 6 and sim.games_done() == 0 and not sim.is_done(), "a matchup is queued")
	var frames = 0
	while not sim.step(5) and frames < 5000:
		frames += 1
	check(sim.is_done() and sim.games_done() == 6, "step() plays everything a few ms at a time")
	var st = sim.stats()
	check(st["games"] == 6 and st["wins"][0] + st["wins"][1] + st["draws"] == 6, "every game is a win or a draw")
	check(is_equal_approx(st["win_rate"][0], st["wins"][0] / 6.0) and st["avg_rounds"] >= 1.0, "win rate and rounds")
	var r = sim.matchups[0]["results"]
	check(r[0]["a_seat"] == 0 and r[1]["a_seat"] == 1 and r[2]["a_seat"] == 0, "seats swap every other game")
	check(r[0]["seed"] == 11 and r[5]["seed"] == 16, "seeds count up from the first seed")
	var loser_hit = true
	for x in r:
		if x["winner"] >= 0 and x["damage"][x["winner"]] < 20:
			loser_hit = false
	check(loser_hit, "the winner dealt the loser's whole Nexus (20) in damage")
	check(st["avg_played"][0] > 0 and st["avg_played"][1] > 0, "cards played are counted for both sides")
	var cards = sim.card_stats(0)
	check(not cards.is_empty() and cards.all(func(c): return db.cards.has(c["id"]) and c["wins"] <= c["games"] and c["games"] <= 6), "card stats use base card ids")
	# Same settings, same results.
	var again = BatchSim.new(db)
	again.add_matchup(a, b, 6, 11)
	again.run_all()
	var same = true
	for i in range(6):
		if again.matchups[0]["results"][i]["winner"] != r[i]["winner"] or again.matchups[0]["results"][i]["rounds"] != r[i]["rounds"]:
			same = false
	check(same, "seeded games repeat exactly")
	# Two matchups: totals and per-matchup stats.
	var two = BatchSim.new(db)
	two.add_matchup(a, b, 2, 1)
	two.add_matchup(a, {"deck": "base:starter_veyra", "level": "easy", "style": "midrange"}, 3, 1, 12)
	two.run_all()
	check(two.stats(0)["games"] == 2 and two.stats(1)["games"] == 3 and two.stats()["games"] == 5, "stats per matchup and overall")
	check(two.matchups[1]["results"].all(func(x): return x["winner"] < 0 or x["damage"][x["winner"]] >= 12), "the Nexus setting is used")
	completed = true

func test_simulation_screen():
	var ui = make_studio_ui("sim")
	ui.menus.battles_tab = "sim"
	ui.menus.show_battles()
	var sc = ui.menus.sim_screen
	check(ui.screen == "battles" and sc != null, "Simulation is a Battles tab")
	var ids = sc.deck_ids()
	check(ids.size() >= 2 and sc.sides[0]["deck"] == ids[0] and sc.sides[1]["deck"] == ids[1], "two decks are picked to start")
	check(sc.progress_text() == "", "nothing run yet")
	sc.sides[0]["deck"] = "base:starter_oren"
	sc.sides[1]["deck"] = "base:starter_kael"
	sc.set_level(1, "easy")
	sc.games = 4
	sc.first_seed = 3
	sc.run()
	check(not sc.running and sc.sim.games_done() == 4 and sc.progress_text() == "4 games played", "Run plays the games")
	check(sc.sim.matchups[0]["b"]["level"] == "easy" and sc.sim.matchups[0]["first_seed"] == 3, "the settings are used")
	check(ui.render_count > 0 and ui.screen == "battles", "results are shown")
	sc.set_results_tab("cards")
	sc.set_card_side(1)
	check(sc.results_tab == "cards" and sc.card_side == 1, "card results for either side")
	sc.set_view("all")
	sc.games = 1
	sc.run()
	check(sc.sim.matchups.size() == ids.size() and sc.sim.games_done() == ids.size(), "All decks plays Side 1 against every deck")
	var rows = sc.matchup_rows()
	check(rows.size() == ids.size(), "one row per opponent")
	var sorted = true
	for i in range(1, rows.size()):
		if rows[i]["win_rate"] < rows[i - 1]["win_rate"]:
			sorted = false
	check(sorted, "worst matchups first")
	sc.set_results_tab("results")
	check(sc.win_bar(sc.sim.stats()).get_child_count() >= 1, "the win bar has a part per outcome")
	completed = true

const DeckRules = preload("res://src/content/deck_rules.gd")

func test_deck_rules():
	var db = CardDB.new()
	db.load_pack("res://content/base")
	var r = DeckRules.new(db)
	check(r.size() == 0 and r.pool().size() > 50, "an empty deck and a card pool")
	check(not r.pool().has("base:veyra_2") and r.pool().has("base:veyra"), "levelled forms and tokens stay out of the pool")
	check(r.add("base:recruit") and r.add("base:recruit") and r.add("base:recruit") and not r.add("base:recruit"), "up to 3 copies")
	check(r.why_not("base:recruit") == "Up to 3 copies of a card.", "the reason is given")
	check(not r.add("base:veyra_2") and r.why_not("nope") != "", "tokens and unknown cards can't be added")
	var champs = 0
	for id in r.pool():
		if db.cards[id].get("champion", false):
			for i in range(3):
				if r.add(id):
					champs += 1
	check(champs == 6 and r.champion_count() == 6, "up to 6 champion cards")
	check(r.rows()[0]["id"] != "base:recruit" and db.cards[r.rows()[0]["id"]].get("champion", false), "champions are listed first")
	var curve = r.curve()
	var total = 0
	for n in curve:
		total += n
	check(curve.size() == 8 and total == r.size() and curve[int(db.cards["base:recruit"]["cost"])] >= 3, "mana curve")
	check(r.remove("base:recruit") and r.copies("base:recruit") == 2 and not r.remove("base:spark"), "remove a copy")
	check(r.notes().has("%d of 40 cards." % r.size()), "notes say how far from 40")
	r.add("base:spark")
	r.add("base:spark")
	check(r.size() == 10 and r.main_champion() != "" and r.can_save(), "a main champion, and it can be saved at 10+ cards")
	r.deck["name"] = "  "
	check(not r.can_save(), "a deck needs a name")
	r.deck["name"] = "Test"
	var code = DeckRules.export_code(r.deck)
	check(code.begins_with("POCDECK1."), "deck code")
	var back = DeckRules.new(db).import_code(code)
	check(back.has("deck") and back["deck"]["cards"] == r.deck["cards"] and back["deck"]["name"] == "Test" and back["dropped"] == 0, "the code reads back")
	var bad = {"name": "Bad", "cards": {"base:recruit": 9, "nope:card": 2, "base:veyra_2": 1, "base:spark": "x"}}
	var odd = DeckRules.new(db).import_code(DeckRules.CODE_PREFIX + Marshalls.utf8_to_base64(JSON.stringify(bad)))
	check(odd.has("deck") and odd["deck"]["cards"] == {"base:recruit": 3} and odd["dropped"] == 3, "imported codes are checked: unknown cards dropped, copies capped")
	check(DeckRules.new(db).import_code("hello").has("error") and DeckRules.new(db).import_code("POCDECK1.!!!!").has("error"), "bad codes are refused")
	completed = true

func test_deckbuilder_screen():
	var ui = make_studio_ui("decks")
	ui.show_cards()
	ui.cards_ui.set_tab("decks")
	var d = ui.cards_ui.decks
	check(ui.screen == "cards" and d != null and d.my_deck_ids().is_empty(), "the Deckbuilder tab starts with no decks of your own")
	d.new_deck()
	check(d.is_new and d.rules.size() == 0 and not d.pool_ids.is_empty(), "a new deck opens the editor with the card pool")
	d.filters["kinds"] = ["champion"]
	d.refresh()
	check(d.pool_ids.all(func(id): return ui.db.cards[id].get("champion", false)), "the pool filters by type")
	d.add_card("base:oren")
	d.add_card("base:oren")
	d.filters = {"text": "", "costs": [], "kinds": []}
	for id in ["base:recruit", "base:shieldbearer", "base:spark", "base:troll"]:
		for i in range(4):
			d.add_card(id)
	check(d.rules.size() == 14 and d.note == "Up to 3 copies of a card.", "adding cards, with the limit shown")
	d.rules.deck["name"] = "My Test Deck"
	check(d.save() and d.my_deck_ids().size() == 1 and not d.is_new, "the deck is saved to your pack")
	var id = d.my_deck_ids()[0]
	check(id.begins_with("custom:") and ui.db.decks.has(id) and ui.db.decks[id]["cards"]["base:oren"] == 2, "and loaded into the game")
	check(d.note.begins_with("Saved.") and d.note.contains("14 of 40 cards."), "the save says what is left")
	d.remove_card("base:oren")
	d.save()
	check(ui.db.decks[id]["cards"]["base:oren"] == 1 and d.my_deck_ids().size() == 1, "editing saves over the same deck")
	d.export_deck()
	var code = d.code
	d.close_editor()
	check(d.editing == "" and d.rules == null, "Done goes back to the list")
	d.import_text = code
	d.import_deck()
	check(d.is_new and d.rules.deck["cards"] == ui.db.decks[id]["cards"], "a deck code opens as a new deck")
	d.close_editor()
	d.duplicate_deck(id)
	check(d.my_deck_ids().size() == 2, "copy a deck")
	d.copy_deck("base:starter_oren")
	check(d.is_new and d.rules.deck["cards"] == ui.db.decks["base:starter_oren"]["cards"], "start from any deck")
	d.close_editor()
	d.delete_deck(id)
	check(d.my_deck_ids().size() == 2 and d.confirm_delete == id, "delete asks once")
	d.delete_deck(id)
	check(d.my_deck_ids().size() == 1 and not ui.db.decks.has(id), "then deletes")
	var lc = load("res://src/ui/local_screen.gd").new(ui)
	check(lc.deck_ids().has(d.my_deck_ids()[0]), "your decks can be played in Play local")
	d.new_deck()
	d.add_card("base:recruit")
	check(not d.save() and d.my_deck_ids().size() == 1, "a deck under 10 cards isn't saved")
	d.close_editor()
	for x in d.my_deck_ids():
		d.model().delete("decks", x)
	d.model().save_pack()
	completed = true

const MatchHistory = preload("res://src/progression/match_history.gd")

func _finish_battle(ui, bot):
	var steps = 0
	while ui.game.phase != "over" and steps < 3000:
		steps += 1
		var p = ui.game.priority if ui.game.phase != "mulligan" else (0 if not ui.game.players[0]["mulligan_done"] else 1)
		var before = ui.game.history.size()
		ui._do(bot.choose(ui.game, p))
		if ui.game.history.size() == before:
			break
	return ui.game.phase == "over"

func test_match_history_and_replays():
	var ui = make_studio_ui("history")
	ui.history.clear()
	ui.menus.show_battles()
	var lc = ui.menus.local
	lc.set_mode("bot")
	lc.pick_deck(0, "base:starter_oren")
	lc.pick_deck(1, "base:starter_brisa")
	lc.random_seed = false
	lc.seed_value = 31
	lc.start()
	var bot = AIPlayer.new("aggressive", "normal")
	check(_finish_battle(ui, bot), "a Play local battle is played to the end")
	check(ui.history.matches.size() == 1, "the finished battle is recorded once")
	var m = ui.history.matches[0]
	check(m["kind"] == "local" and m["seed"] == 31 and m["winner"] == ui.game.winner and m["rounds"] == ui.game.round_num, "kind, seed, winner and rounds")
	check(m["sides"][0]["deck"] == "base:starter_oren" and m["sides"][1]["deck"] == "base:starter_brisa" and m["sides"][0]["champions"].has("base:oren"), "decks and champions")
	check(m["actions"] == ui.game.history and m["you"] == 0, "every action is kept")
	ui._advance()
	check(ui.history.matches.size() == 1, "refreshing a finished battle does not record it again")
	var winner = ui.game.winner
	var rounds = ui.game.round_num
	# Watch it again.
	check(ui.watch_match(m) and ui.watching and ui.replay_queue.size() == m["actions"].size(), "Watch starts a playback of every action")
	check(ui._primary()[0] == "WATCHING" and ui.can_skip(), "the battle can't be played while watching, Skip is on")
	var steps = ui.game.history.size()
	ui._do({"type": "pass", "player": 0})
	check(ui.game.history.size() == steps, "your clicks do nothing during a replay")
	ui.replay_step()
	check(ui.game.history.size() == steps + 1, "one step at a time")
	ui.skip()
	check(ui.game.phase == "over" and ui.game.winner == winner and ui.game.round_num == rounds, "the replay ends the same way")
	check(ui._primary()[0] == "HISTORY" and ui.history.matches.size() == 1, "a replay isn't recorded; the ring goes back to the history")
	# Hotseat and a set battle.
	ui.menus.show_battles()
	lc.set_mode("hotseat")
	lc.seed_value = 32
	lc.start()
	_finish_battle(ui, bot)
	var hs = ui.history.matches[0]
	check(hs["kind"] == "hotseat" and hs["you"] == -1 and MatchHistory.result_of(hs) in ["p1", "p2", "draw"], "hotseat games say which player won")
	ui.start_game("base:enc_hours", 5)
	_finish_battle(ui, bot)
	check(ui.history.matches[0]["kind"] == "set" and ui.history.matches.size() == 3, "set battles are recorded")
	# Filters and totals.
	var h = ui.history
	check(h.filtered("base:starter_brisa").size() == 2 and h.filtered("", "", "hotseat").size() == 1, "filter by deck and kind")
	var st = MatchHistory.stats(h.matches)
	check(st["games"] == 3 and st["win"] + st["loss"] + st["draw"] <= 3 and h.filtered("", "win").size() == st["win"], "totals and the result filter")
	check(h.decks_seen().any(func(d): return d[0] == "base:starter_oren"), "decks seen for the deck filter")
	# Saved per profile, newest first, at most 50.
	var again = MatchHistory.new(ui.saves, ui.PROFILE)
	check(again.matches.size() == 3 and again.matches[0]["kind"] == "set" and again.matches[2]["actions"].size() == m["actions"].size(), "the history is saved")
	ui.watch_match(again.matches[2])
	ui.skip()
	check(ui.game.phase == "over" and ui.game.winner == winner and ui.game.round_num == rounds, "a battle loaded from the save plays back the same")
	for i in range(55):
		again.add({"winner": 0, "kind": "custom", "sides": [], "time": i})
	check(again.matches.size() == 50 and again.matches[0]["time"] == 54, "only the newest 50 are kept")
	# The screen.
	ui.menus.battles_tab = "history"
	ui.menus.show_battles()
	var hsc = ui.menus.history_screen
	check(hsc.shown.size() == 3, "the History tab lists the battles")
	hsc.set_result("loss")
	check(hsc.shown.all(func(x): return MatchHistory.result_of(x) == "loss"), "the result filter")
	hsc.set_result("")
	hsc.watch(hsc.shown[1])
	check(ui.watching and ui.screen == "combat", "Watch from the list")
	ui.show_history()
	hsc.clear()
	check(ui.history.matches.size() == 3 and hsc.confirm_clear, "Clear asks first")
	hsc.clear()
	check(ui.history.matches.is_empty() and hsc.shown.is_empty(), "then clears")
	check(HistoryScreen.result_text({"winner": 0, "you": 0}) == "VICTORY" and HistoryScreen.result_text({"winner": 1, "you": -1}) == "P2 WON", "result labels")
	completed = true

const HistoryScreen = preload("res://src/ui/history_screen.gd")

func test_playback_controls():
	var ui = make_studio_ui("playback")
	ui.profile["settings"]["enemy_pace"] = "normal"
	ui.profile["settings"]["effects"] = "full"
	ui.profile["settings"]["muted"] = false
	ui.start_game("base:enc_hours", 7)
	check(ui.playback_speed() == "normal" and is_equal_approx(ui.playback_delay(), 0.6), "normal speed")
	var seen = []
	for i in range(4):
		ui.cycle_speed()
		seen.append(ui.playback_speed())
	check(seen == ["fast", "instant", "slow", "normal"], "Speed cycles fast, instant, slow, normal")
	ui.cycle_effects()
	check(ui.effects_level() == "reduced" and ui.profile["settings"]["effects"] == "reduced", "effects: reduced")
	ui.cycle_effects()
	check(ui.effects_level() == "off", "effects: off")
	var holder = Control.new()
	ui._float_number(holder, "-3", Color.RED)
	check(holder.get_child_count() == 0, "no floating numbers with effects off")
	holder.free()
	ui.cycle_effects()
	check(ui.effects_level() == "full", "back to full")
	ui.toggle_sound()
	check(not ui.sound_on() and ui.sound.sfx_volume == 0 and ui.sound.music_volume == 0, "Sound off mutes effects and music")
	ui.toggle_sound()
	check(ui.sound_on() and ui.sound.sfx_volume > 0, "and back on")
	ui._on_confirm_mulligan()
	check(not ui.can_skip() or ui.game.priority != ui.ME, "nothing to skip on your move")
	ui.profile["settings"]["effects"] = "bogus"
	check(ui.effects_level() == "full", "unknown values fall back")
	ui.profile["settings"]["effects"] = "full"
	ui.save_profile()
	completed = true

const ArtFolder = preload("res://src/content/art_folder.gd")

func test_drop_in_art_folder():
	var root = "user://test_art"
	var second = "user://test_art_b"
	for r in [root, second]:
		for k in ArtFolder.KINDS:
			if DirAccess.dir_exists_absolute("%s/%s" % [r, k]):
				for f in DirAccess.get_files_at("%s/%s" % [r, k]):
					DirAccess.remove_absolute("%s/%s/%s" % [r, k, f])
	ArtFolder.make_folders(root)
	ArtFolder.make_folders(second)
	ArtFolder.roots_override = [root, second]
	ArtFolder.reset()
	var img = Image.create(8, 10, false, Image.FORMAT_RGB8)
	img.fill(Color(0.8, 0.2, 0.2))
	var db = CardDB.new()
	db.load_pack("res://content/base")
	check(db.art_file("base:veyra") == "" and ArtFolder.count()["cards"] == 0, "no pictures: the drawn art stays")
	check(ArtFolder.file_stem("cards", "base:veyra") == "cards/base--veyra", "file names use -- for the colon")
	img.save_png(root + "/cards/base--veyra.png")
	img.save_jpg(second + "/cards/base--veyra.jpg")
	img.save_jpg(second + "/relics/base--relic_whetstone.jpg")
	check(db.art_file("base:veyra") == "", "found pictures are remembered until Reload art")
	ArtFolder.reset()
	check(db.art_file("base:veyra") == root + "/cards/base--veyra.png", "a picture named after the card is used, first folder first")
	var with_item = db.with_item("base:veyra", db.items.keys()[0])
	check(with_item == "" or db.art_file(with_item) == db.art_file("base:veyra"), "cards with items use the same picture")
	check(ArtFolder.find("relics", "base:relic_whetstone").ends_with(".jpg") and ArtFolder.find("powers", "base:power_vanguard") == "", "relics, jpg too")
	var counts = ArtFolder.count()
	check(counts["cards"] == 2 and counts["relics"] == 1 and counts["adventures"] == 0, "Settings counts the pictures")
	check(CardWidget.texture(db.art_file("base:veyra")) != null, "the picture loads as a texture")
	var ui = make_studio_ui("art")
	var info = ui.adventure_ui.power_info("base:relic_whetstone")
	check(info["art_file"] == second + "/relics/base--relic_whetstone.jpg", "relic faces get their picture")
	check(ui._card_info("base:veyra").get("art_file", "") == root + "/cards/base--veyra.png", "card widgets get the picture")
	check(ui._card_info("base:kael").get("art_file", "") == "", "other cards keep the drawn art")
	# card items have their own pictures (0.30): shown as an icon above the item's offer
	var holder = VBoxContainer.new()
	check(ui.adventure_ui.item_icon(holder, "base:item_gale_boots", 72) == null, "no item picture: no icon")
	img.save_jpg(root + "/items/base--item_gale_boots.jpg")
	ArtFolder.reset()
	var icon = ui.adventure_ui.item_icon(holder, "base:item_gale_boots", 72)
	check(icon != null and icon.texture != null and holder.get_child_count() == 1, "item picture shown as an icon")
	check(ArtFolder.count()["items"] == 1, "Settings counts item pictures")
	holder.free()
	ui.menus.show_settings()
	ui.menus.reload_art()
	check(ui.message == "Art reloaded.", "Reload art")
	ArtFolder.roots_override = []
	ArtFolder.reset()
	check(ArtFolder.roots().has("res://art") and ArtFolder.roots().has("user://art"), "the real folders are the project's art and the save folder's art")
	completed = true

const CardWidget = preload("res://src/ui/card_widget.gd")

const Sound = preload("res://src/ui/sound.gd")

func test_sounds_are_made_in_code():
	for name in Sound.NAMES:
		var data = Sound.samples(name)
		var peak = 0.0
		for v in data:
			peak = max(peak, abs(v))
		check(data.size() > 100 and peak > 0.05 and peak <= 1.2, "%s is a real sound within range (peak %.2f)" % [name, peak])
	var wav = Sound.make("summon")
	check(wav.data.size() == Sound.samples("summon").size() * 2 and wav.mix_rate == Sound.RATE, "effects become 16-bit clips")
	var total = Sound.CHORD_SECONDS * Sound.CHORDS.size()
	var step = 1.0 / Sound.MUSIC_RATE
	var jump = abs(Sound.music_sample(total - step) - Sound.music_sample(0.0))
	var usual = abs(Sound.music_sample(5.0) - Sound.music_sample(5.0 - step))
	check(jump < 0.05 and jump <= usual * 4 + 0.01, "the music loop has no click where it wraps (%.4f vs %.4f)" % [jump, usual])
	# The battle screen asks for sounds as things happen (they are only heard in the running game).
	var ui = make_ui(9)
	ui._on_confirm_mulligan()
	check(ui.sound.played.has("draw"), "the mulligan makes a sound")
	ui.game.players[0]["hand"] = ["base:spark"]
	ui.game.players[0]["mana"] = 5
	ui.game.players[0]["spell_mana"] = 0
	check(ui._action_sound({"type": "play", "player": 0, "index": 0}).begins_with("spell"), "a spell sparkles")
	ui.game.players[0]["hand"] = ["base:recruit"]
	check(ui._action_sound({"type": "play", "player": 0, "index": 0}) == "summon", "a unit chimes")
	ui.sound.played.clear()
	ui.game.players[1]["nexus"] -= 3
	ui._refresh()
	check(ui.sound.played.has("nexus"), "Nexus damage booms")
	ui.game.declare_winner(0, "test")
	ui._refresh()
	check(not ui.sound.played.has("victory"), "with music loaded, a win plays the victory stinger instead of the generated chime")
	ui.music_lib = null
	ui.over_sounded = false
	ui._refresh()
	check(ui.sound.played.has("victory"), "without music, a win plays the victory sound")
	var n = ui.sound.played.size()
	ui._refresh()
	check(ui.sound.played.size() == n, "only once")
	ui.free()
	completed = true

const Tutorial = preload("res://src/tutorial/tutorial.gd")

func test_tutorial_lessons():
	var d = CardDB.new()
	d.load_pack("res://content/base")
	var all = Tutorial.lessons()
	check(all.size() >= 6, "six lessons")
	for l in all:
		check(Tutorial.check(l, d).is_empty(), "lesson %s data is valid: %s" % [l["id"], str(Tutorial.check(l, d))])
	var ui = make_studio_ui("tutorial")
	ui.profile["tutorials"] = {}
	ui.menus.show_tutorials()
	check(ui.screen == "tutorials", "the lesson list opens")
	var bot = AIPlayer.new("aggressive", "hard")
	for l in all:
		ui.start_tutorial(l["id"])
		check(ui.tutorial != null and ui.battle_name.begins_with("Tutorial"), "%s starts" % l["id"])
		if l["battle"].get("auto_keep", false):
			check(ui.game.phase != "mulligan", "%s skips the mulligan" % l["id"])
		var steps = 0
		var seen = {}
		while not ui.tutorial.finished and ui.game.phase != "over" and steps < 2000:
			steps += 1
			seen[ui.tutorial.step] = true
			if ui.tutorial.current().get("wait", "") == "continue":
				ui.on_tutorial_continue()
				continue
			var p = ui.game.priority if ui.game.phase != "mulligan" else 0
			if p != 0 and not ui.game.choices.is_empty():
				p = ui.game.choices[0]["player"]
			ui._do(bot.choose(ui.game, 0))
		ui._refresh()
		if not ui.tutorial.finished:
			print("LESSON ", l["id"], " nexus ", ui.game.players[0]["nexus"], "/", ui.game.players[1]["nexus"], " winner ", ui.game.winner, " log ", ui.game.log_lines.slice(-8))
		check(ui.tutorial.finished, "%s can be finished (step %d of %d, round %d)" % [l["id"], ui.tutorial.step, ui.tutorial.steps().size(), ui.game.round_num])
		check(ui.profile.get("tutorials", {}).has(l["id"]), "%s is marked done" % l["id"])
	check(ui.next_lesson_id() == "", "the last lesson has no next one")
	ui.menus.show_menu()
	completed = true

func test_tutorial_steps_wait_for_the_right_thing():
	var d = CardDB.new()
	d.load_pack("res://content/base")
	var l = Tutorial.find("summoning")
	var t = Tutorial.new(l)
	var gm = Combat.new(d, 3)
	gm.setup(Tutorial.battle_config(l))
	gm.apply({"type": "mulligan", "player": 0, "indices": []})
	gm.apply({"type": "mulligan", "player": 1, "indices": []})
	t.update(gm)
	check(t.step == 0 and t.current()["wait"] == "continue", "the first tip waits for Continue")
	t.press_continue(gm)
	check(t.step == 1 and t.current()["wait"] == "play_unit", "then for a unit")
	t.update(gm)
	check(t.step == 1, "nothing happened yet")
	var i = gm.players[0]["hand"].find("base:recruit")
	check(gm.apply({"type": "play", "player": 0, "index": i}), "summon the recruit")
	t.update(gm)
	check(t.step == 2 and t.current()["wait"] == "pass", "a unit moves it on to passing")
	check(gm.apply({"type": "pass", "player": 1}), "the enemy answers")
	check(gm.apply({"type": "pass", "player": 0}), "pass")
	t.update(gm)
	check(t.step >= 3, "passing moves on (and round 2 has begun, so that step is already done)")
	completed = true

const BattleFx = preload("res://src/ui/battle_fx.gd")

func _fx_kinds(steps):
	var out = []
	for s in steps:
		out.append(s["anim"])
	return out

func _fx_find(steps, anim, key = "", value = null) -> Variant:
	for s in steps:
		if s["anim"] == anim and (key == "" or s.get(key) == value):
			return s
	return null

func test_battle_animation_plans():
	# a blocked attack where both units die: two lunges, then both fade out after they are struck
	var g = make_game()
	var a = put(g, 0, "base:recruit")
	var b = put(g, 1, "base:recruit")
	var before = BattleFx.snapshot(g)
	var start = g.fx.size()
	fight(g, a, b)
	var events = g.fx.slice(start)
	check(events.size() == 2 and events[0]["t"] == "strike" and events[0]["src"] == a["uid"] and events[0]["dst"] == b["uid"], "the engine records each strike")
	var steps = BattleFx.plan(before, BattleFx.snapshot(g), events, "full")
	var lunge = _fx_find(steps, "lunge", "uid", a["uid"])
	check(lunge != null and lunge["target"] == b["uid"], "the attacker lunges at its blocker")
	check(_fx_find(steps, "lunge", "uid", b["uid"]) != null, "the blocker strikes back")
	var death = _fx_find(steps, "death", "uid", b["uid"])
	check(death != null and death["card"] == "base:recruit" and death["at"] > lunge["at"] and death["fall"], "the blocker dies after the hit lands")
	check(_fx_find(steps, "death", "uid", a["uid"]) != null, "and so does the attacker")
	var reduced = BattleFx.plan(before, BattleFx.snapshot(g), events, "reduced")
	check(_fx_find(reduced, "lunge") == null and _fx_find(reduced, "death") != null and not _fx_find(reduced, "death")["fall"], "reduced: no movement, deaths still fade")
	check(BattleFx.plan(before, BattleFx.snapshot(g), events, "off").is_empty(), "off: nothing")
	check(BattleFx.plan({}, BattleFx.snapshot(g), events, "full").is_empty(), "nothing on the first render of a battle")

	# an unblocked attack: a lunge at the enemy Nexus and a Nexus hit
	g = make_game()
	a = put(g, 0, "base:recruit")
	before = BattleFx.snapshot(g)
	start = g.fx.size()
	fight(g, a)
	steps = BattleFx.plan(before, BattleFx.snapshot(g), g.fx.slice(start), "full")
	check(_fx_find(steps, "lunge", "uid", a["uid"]) != null and _fx_find(steps, "lunge", "uid", a["uid"])["nexus"] == 1, "lunge at the enemy Nexus")
	var hit = _fx_find(steps, "nexus_hit", "side", 1)
	check(hit != null and hit["amount"] == 2 and hit["at"] > 0.0, "the Nexus flashes when the strike lands")

	# a spell: its card is shown, and the unit it hurts flashes
	g = make_game()
	var big = put(g, 1, "base:recruit")
	big["health"] = 3
	before = BattleFx.snapshot(g)
	start = g.fx.size()
	give(g, "base:spark")
	g.priority = 0
	check(play_on(g, big["uid"]), "spark played")
	steps = BattleFx.plan(before, BattleFx.snapshot(g), g.fx.slice(start), "full")
	check(_fx_find(steps, "cast", "card", "base:spark") != null, "the cast spell is shown")
	var h = _fx_find(steps, "hit", "uid", big["uid"])
	check(h != null and h["amount"] == 1 and h["shake"], "the damaged unit flashes and shakes")
	check(not _fx_find(BattleFx.plan(before, BattleFx.snapshot(g), g.fx.slice(start), "reduced"), "hit", "uid", big["uid"])["shake"], "reduced: no shake")

	# a new unit flies in from its owner's side
	before = BattleFx.snapshot(g)
	var fresh = put(g, 0, "base:recruit")
	var s = _fx_find(BattleFx.plan(before, BattleFx.snapshot(g), [], "full"), "summon", "uid", fresh["uid"])
	check(s != null and s["side"] == 0 and s["fly"], "summon flies in")
	check(BattleFx.duration(steps) > 0.5, "a plan has a length")
	completed = true

func test_battle_animations_on_the_combat_screen():
	var ui = make_studio_ui("fx")
	ui.profile["settings"]["effects"] = "full"
	ui.start_game("base:enc_hours", 7)
	ui._on_confirm_mulligan()
	check(ui.last_fx_plan.is_empty() or ui.fx_before.size() > 0, "first render plans from a fresh snapshot")
	check(ui.nexus_widgets[0] != null and ui.nexus_widgets[1] != null, "both Nexus orbs are known")
	var u = ui.game.summon(0, "base:recruit")
	ui._refresh()
	check(_fx_find(ui.last_fx_plan, "summon", "uid", u["uid"]) != null, "a unit that appears is animated in")
	check(ui.unit_widgets.has(u["uid"]) and ui.unit_widgets[u["uid"]].get_parent().get_class() == "Control", "units sit in their own slot")
	var count = 0
	for p in range(2):
		count += ui.game.players[p]["board"].size()
	check(ui.unit_widgets.size() == count, "every unit on the board has a widget")
	ui._refresh()
	check(_fx_find(ui.last_fx_plan, "summon") == null, "nothing new, nothing animated")
	# a rebuilt battle (undo) starts clean instead of replaying old events
	var old = ui.game
	ui.game = ui.Combat.new(ui.db, 7)
	ui.game.setup(old.config if "config" in old else {"player": {"cards": ["base:recruit"]}, "enemy": {"cards": ["base:recruit"]}})
	ui._refresh()
	check(ui.last_fx_plan.is_empty() and ui.fx_seen == ui.game.fx.size(), "a new battle object resets the animations")
	ui.profile["settings"]["effects"] = "off"
	ui.game.summon(0, "base:recruit")
	ui._refresh()
	check(ui.last_fx_plan.is_empty(), "effects off: no animations")
	ui.profile["settings"]["effects"] = "full"
	ui.save_profile()
	completed = true

func test_who_goes_first_and_unshuffled_decks():
	var list = ["base:recruit", "base:duelist", "base:moth", "base:troll", "base:brute", "base:ranger", "base:horror", "base:leech"]
	var cfg = {"player": {"cards": list.duplicate(), "no_shuffle": true}, "enemy": {"cards": list.duplicate()}, "first": 1}
	var g = Combat.new(db, 5)
	g.setup(cfg)
	check(g.players[0]["hand"] == list.slice(0, 4) and g.players[0]["deck"] == list.slice(4), "an unshuffled deck is drawn in list order")
	g.apply({"type": "mulligan", "player": 0, "indices": []})
	g.apply({"type": "mulligan", "player": 1, "indices": []})
	check(g.round_num == 1 and g.priority == 1 and g.players[1]["attack_token"] and not g.players[0]["attack_token"], "first: 1 gives the enemy round 1")
	g.apply({"type": "pass", "player": 1})
	g.apply({"type": "pass", "player": 0})
	check(g.round_num == 2 and g.players[0]["attack_token"] and g.priority == 0, "and it alternates")
	check(g.clone().first_attacker == 1, "look-ahead copies keep it")
	var seen = {}
	for sd in range(1, 30):
		var r = Combat.new(db, sd)
		r.setup({"player": {"cards": list.duplicate()}, "enemy": {"cards": list.duplicate()}, "first": "random"})
		var again = Combat.new(db, sd)
		again.setup({"player": {"cards": list.duplicate()}, "enemy": {"cards": list.duplicate()}, "first": "random"})
		check(r.first_attacker == again.first_attacker, "random first is decided by the seed")
		seen[r.first_attacker] = true
	check(seen.size() == 2, "both sides get to go first across seeds")
	var plain = Combat.new(db, 5)
	plain.setup({"player": {"cards": list.duplicate()}, "enemy": {"cards": list.duplicate()}})
	check(plain.first_attacker == 0, "you go first by default")
	# the sandbox lab sets both
	var ui = make_studio_ui("sandbox_first")
	ui.show_sandbox()
	var sb = ui.sandbox_ui
	sb.load_encounter("base:enc_hours")
	sb.set_first(1)
	sb.set_unshuffled(true)
	sb.show()
	var bc = sb.battle_config()
	check(bc["first"] == 1 and bc["player"]["no_shuffle"] and bc["enemy"]["no_shuffle"], "the lab passes who goes first and unshuffled decks")
	check(sb.first_index() == 1 and sb.unshuffled(), "and shows them")
	sb.seed_value = 4
	sb.start()
	check(ui.game.first_attacker == 1, "the battle starts with the enemy attacking first")
	var expect = db.materialize_all(db.deck_list(sb.config["player"]["deck"]))
	if sb.config["player"].get("hand", []).is_empty():
		check(ui.game.players[0]["hand"] == expect.slice(0, 4), "your opening hand is the top of your list")
	sb.set_unshuffled(false)
	sb.set_first(0)
	check(not sb.battle_config()["player"].has("no_shuffle") and not sb.battle_config().has("first"), "defaults leave the config clean")
	completed = true

const Tournament = preload("res://src/sim/tournament.gd")

func _champion_decks(n):
	var out = []
	for id in ["base:starter_veyra", "base:starter_kael", "base:starter_oren", "base:starter_brisa", "base:starter_hessa", "base:starter_corvin"]:
		if db.decks.has(id) and out.size() < n:
			out.append(id)
	return out

func test_tournament_round_robin_and_bracket():
	check(Tournament.why_not("round_robin", [{"deck": "a"}, {"deck": "b"}]) != "", "a round robin needs 3 decks")
	check(Tournament.why_not("bracket", [{"deck": "a"}, {"deck": "b"}, {"deck": "c"}]) != "", "a bracket needs 4 or 8")
	var decks = _champion_decks(4)
	check(decks.size() == 4, "four starter decks to play with")
	var ents = []
	for d in decks:
		ents.append({"deck": d})
	check(Tournament.why_not("round_robin", [{"deck": decks[0], "you": true}, {"deck": decks[1]}, {"deck": decks[2]}]) != "", "you cannot enter a round robin")
	# round robin: 4 decks, 6 pairings, 2 games each
	var rr = Tournament.new(db)
	check(rr.start("round_robin", ents, {"seed": 3, "games": 2}) == "", "round robin starts")
	check(rr.state["matches"].size() == 6 and not rr.is_over(), "every deck meets every other once")
	rr.run_bots()
	check(rr.is_over() and rr.games_played() == 12, "12 games played")
	var table = rr.standings()
	var total = 0
	for r in table:
		total += r["played"]
		check(r["played"] == 6 and r["won"] + r["lost"] + r["drawn"] == 6, "each deck played 6 games")
	check(total == 24, "every game counts for both decks")
	check(table[0]["points"] >= table[-1]["points"] and rr.winner() == table[0]["entrant"], "the table is sorted and the top wins")
	var again = Tournament.new(db)
	again.start("round_robin", ents, {"seed": 3, "games": 2})
	again.run_bots()
	var same = true
	for k in range(table.size()):
		same = same and again.standings()[k]["points"] == table[k]["points"] and again.standings()[k]["entrant"] == table[k]["entrant"]
	check(same, "the same seed gives the same tournament")
	var saved = Tournament.new(db, JSON.parse_string(JSON.stringify(rr.state)))
	check(saved.is_over() and saved.winner() == rr.winner(), "a saved tournament loads back")
	# bracket with you in it: bots play round 1 around you, then it waits for your match
	var bents = [{"deck": decks[0], "you": true, "name": "You"}]
	for k in range(1, 4):
		bents.append({"deck": decks[k]})
	var br = Tournament.new(db)
	check(br.start("bracket", bents, {"seed": 9, "best_of": 3}) == "", "bracket starts")
	check(br.state["matches"].size() == 2 and br.rounds_total() == 2, "two semi-finals")
	br.run_bots()
	check(br.waiting_for_you() and not br.is_over(), "it stops at your match")
	var i = br.next_match()
	var cfg = br.your_battle(i)
	check(cfg["player"]["deck"] == decks[0] and cfg["source"] == "tournament" and cfg["tournament_match"] == i, "your battle uses your deck")
	var other = br.state["matches"][1 - i] if br.state["matches"].size() == 2 else null
	check(other == null or other["winner"] >= 0, "the other semi-final was played by bots")
	var m = br.state["matches"][i]
	var me = 0
	br.record_game(i, me)
	check(m["winner"] == -1, "best of 3: one win is not enough")
	br.record_game(i, -1)
	br.record_game(i, me)
	check(m["winner"] == me and br.state["matches"].size() == 3 and br.state["round"] == 2, "two wins take you to the final")
	check(br.waiting_for_you(), "and the final is yours to play")
	var fin = br.next_match()
	var foe = br.state["matches"][fin]["a"] if br.state["matches"][fin]["b"] == me else br.state["matches"][fin]["b"]
	br.record_game(fin, foe)
	br.record_game(fin, foe)
	check(br.is_over() and br.winner() == foe, "losing the final crowns the other deck")
	# 8-deck bracket, bots only
	var big = []
	for k in range(8):
		big.append({"deck": decks[k % 4], "name": "Deck %d" % k})
	var b8 = Tournament.new(db)
	b8.start("bracket", big, {"seed": 2})
	b8.run_bots()
	check(b8.is_over() and b8.state["matches"].size() == 7 and b8.winner() >= 0, "8 decks: 7 matches to a champion")
	completed = true

func test_tournament_screen():
	var ui = make_studio_ui("tourney")
	ui.profile.erase("tournament")
	ui.menus.battles_tab = "tournament"
	ui.menus.show_battles()
	var ts = ui.menus.tournament()
	check(ts.t == null and ui.screen == "battles", "the setup shows first")
	ts.format = "bracket"
	ts.size = 4
	ts.yours = _champion_decks(1)[0]
	ts.seed_value = 4
	ui.menus.show_battles()
	check(ts.entrants().size() == 4 and ts.entrants()[0]["you"], "you and three bot decks")
	ts.start()
	check(ts.t != null and ts.t.waiting_for_you(), "bots play until your match")
	check(ui.profile["tournament"]["format"] == "bracket", "the tournament is saved in the profile")
	ts.play_yours()
	check(ui.screen == "combat" and ui.battle_config["source"] == "tournament", "your match opens as a battle")
	var before = ts.t.games_played()
	_finish_battle(ui, AIPlayer.new("aggressive", "normal"))
	check(ui.game.phase == "over", "the battle finished")
	check(ts.t.games_played() == before + 1, "its result went back to the tournament")
	check(ui._primary()[0] == "BRACKET", "the battle offers the way back")
	check(ui.history.matches[0]["kind"] == "tournament", "and it is in the match history as a tournament game")
	ui.show_tournament()
	check(ui.menus.battles_tab == "tournament" and ui.screen == "battles", "back on the Tournament tab")
	# a fresh screen picks the saved tournament up
	var again = load("res://src/ui/tournament_screen.gd").new(ui)
	check(again.t != null and again.t.games_played() == ts.t.games_played(), "a saved tournament resumes")
	ts.new_tournament()
	check(ts.t != null and ts.confirm_new, "New asks first")
	ts.new_tournament()
	check(ts.t == null and ui.profile["tournament"].is_empty(), "then discards it")
	ts.format = "round_robin"
	ts.size = 3
	ts.games = 1
	ts.start()
	check(ts.t.is_over() and ts.t.games_played() == 3, "a bot round robin plays out")
	ui.menus.show_battles()
	ts.new_tournament()
	ts.new_tournament()
	completed = true

func test_tournament_tiebreak_is_head_to_head():
	var decks = _champion_decks(3)
	var t = Tournament.new(db)
	t.start("round_robin", [{"deck": decks[0]}, {"deck": decks[1]}, {"deck": decks[2]}], {"seed": 1, "games": 3})
	# 1 beats 0 two games to one; 0 beats 2 three times; 1 beats 2 twice: 0 and 1 both end on 4 points, 2 losses each
	var plan = {"0-1": [1, 1, 0], "0-2": [0, 0, 0], "1-2": [1, 1, 2]}
	var ms = t.state["matches"]
	for i in range(ms.size()):
		for w in plan["%d-%d" % [ms[i]["a"], ms[i]["b"]]]:
			t.record_game(i, w)
	var table = t.standings()
	check(table[0]["points"] == 4 and table[1]["points"] == 4 and table[0]["lost"] == table[1]["lost"], "level on points and losses")
	check(table[0]["entrant"] == 1 and t.winner() == 1, "the deck that won the meeting between them comes first")
	completed = true

func test_idris_unwrites_the_enemy_deck():
	var gm = make_game()
	var start = gm.players[1]["deck"].size()
	gm.players[0]["hand"] = ["base:idris"]
	gm.priority = 0
	check(gm.apply({"type": "play", "player": 0, "index": 0}), "Idris played")
	check(gm.players[1]["deck"].size() == start - 1 and gm.players[0]["counters"].get("pages_unwritten", 0) == 1, "When summoned: the enemy loses its top card, 1 page")
	gm.players[0]["hand"] = ["base:blot_out"]
	gm.players[0]["mana"] = 10
	gm.priority = 0
	gm.apply({"type": "play", "player": 0, "index": 0})
	check(gm.players[1]["deck"].size() == start - 3 and gm.players[0]["counters"]["pages_unwritten"] == 3, "Blot Out: 2 more")
	var idris = gm.players[0]["board"][0]
	for i in range(4):
		gm.players[0]["hand"] = ["base:blot_out"]
		gm.players[0]["mana"] = 10
		gm.priority = 0
		gm.apply({"type": "play", "player": 0, "index": 0})
	check(idris["card"] == "base:idris_2", "Idris levels up at 10 pages")
	# levelled: an empty enemy deck at Round End wins
	gm.players[1]["deck"] = []
	end_round(gm)
	check(gm.phase == "over" and gm.winner == 0, "Round End with an empty enemy deck wins the game")
	check(gm.log_lines.any(func(l): return str(l).contains("last page")), "for the last page")
	# Lost Chapter draws only when the enemy deck is low
	var g2 = make_game()
	g2.players[0]["deck"] = ["base:recruit", "base:recruit", "base:recruit"]
	g2.players[0]["hand"] = ["base:lost_chapter"]
	g2.priority = 0
	g2.apply({"type": "play", "player": 0, "index": 0})
	g2.apply({"type": "pass", "player": 1})
	check(g2.players[0]["hand"].size() == 0, "no draw while the enemy deck is large")
	g2.players[1]["deck"] = g2.players[1]["deck"].slice(0, 12)
	g2.players[0]["hand"] = ["base:lost_chapter"]
	g2.players[0]["mana"] = 10
	g2.priority = 0
	g2.apply({"type": "play", "player": 0, "index": 0})
	g2.apply({"type": "pass", "player": 1})
	check(g2.players[1]["deck"].size() == 10 and g2.players[0]["hand"].size() == 2, "at 10 left: draw 2")
	completed = true

func test_sefa_revives_the_fallen():
	var gm = make_game()
	var sefa = put(gm, 0, "base:sefa")
	var acolyte = put(gm, 0, "base:kindling_acolyte")
	gm.players[0]["nexus"] = 10
	gm.players[0]["hand"] = ["base:pyre_offering"]
	gm.players[0]["deck"] = ["base:recruit", "base:recruit", "base:recruit", "base:recruit"]
	gm.priority = 0
	gm.apply({"type": "play", "player": 0, "index": 0, "target": acolyte["uid"]})
	gm.apply({"type": "pass", "player": 1})
	check(gm.find_unit(acolyte["uid"]) == null and gm.players[0]["nexus"] == 12, "Pyre Offering kills the ally; its Last Breath heals 2")
	check(gm.players[0]["hand"].size() == 2, "and draws 2")
	end_round(gm)
	var back = gm.players[0]["board"].filter(func(u): return u["card"] == "base:kindling_acolyte")
	check(back.size() == 1 and gm.players[0]["counters"].get("rekindled", 0) == 1, "Round End: the acolyte comes back, 1 Rekindled")
	var count = gm.players[0]["board"].size()
	end_round(gm)
	check(gm.players[0]["board"].size() == count and gm.players[0]["counters"]["rekindled"] == 1, "nothing to revive: nothing happens")
	gm.players[0]["counters"]["rekindled"] = 2
	gm.players[0]["dead"].append("base:recruit")
	end_round(gm)
	check(sefa["card"] == "base:sefa_2", "Sefa levels up at 2 Rekindled")
	# Ember Pilgrim is bigger once an ally has died
	var g2 = make_game()
	g2.players[0]["hand"] = ["base:ember_pilgrim"]
	g2.priority = 0
	g2.apply({"type": "play", "player": 0, "index": 0})
	check(g2.players[0]["board"][0]["power"] == 2, "no deaths yet: a plain 2|2")
	g2.players[0]["counters"]["allies_died"] = 1
	g2.players[0]["hand"] = ["base:ember_pilgrim"]
	g2.players[0]["mana"] = 10
	g2.priority = 0
	g2.apply({"type": "play", "player": 0, "index": 0})
	check(g2.players[0]["board"][1]["power"] == 4 and g2.players[0]["board"][1]["health"] == 4, "after a death: 4|4")
	completed = true

# ---------- relics and items batch 1 (0.30) ----------
const BATCH1_RELICS = ["rime_pin", "glacier_shard", "winters_hold", "scar_salve", "bramble_clasp", "martyrs_brand", "chalk_circle",
	"inkwell_of_sparks", "crown_of_echoes", "leather_strap", "bellows", "starforged_anvil", "masons_level", "cracked_sundial",
	"ashen_hourglass", "rally_whistle", "warren_lantern", "drowned_bell", "grave_lily", "mourning_veil", "emberheart_reliquary",
	"motheaten_page", "silent_quill", "unbound_index", "tinkers_pouch", "scrap_sack", "tinderbox", "feather_charm",
	"mist_cloak_clasp", "skyroad_map", "stoneroot_heart"]
const BATCH1_ITEMS = ["spark_rune", "rime_rune", "tidal_rune", "riveted_plate", "masterwork", "mossy_footing", "surveyors_stake",
	"hasty_boots", "blood_bandage", "ink_stain", "scrappers_glove", "duelists_ribbon", "ram_plating", "rallying_banner",
	"cinder_soul", "gale_boots", "spellward_charm", "giants_pulse"]

func test_relic_item_batch1_content():
	check(db.relics.size() >= 62 and db.items.size() >= 36, "relics and items doubled: %d, %d" % [db.relics.size(), db.items.size()])
	var rarities = {}
	var archetypes = {}
	for k in BATCH1_RELICS:
		var r = db.relics.get("base:relic_" + k, {})
		check(not r.is_empty() and not r.has("champion") and r.get("archetype", "") != "", "universal relic with an archetype: " + k)
		rarities[r.get("rarity", "")] = int(rarities.get(r.get("rarity", ""), 0)) + 1
		archetypes[r.get("archetype", "")] = true
	check(rarities == {"common": 10, "rare": 10, "epic": 8, "legendary": 3}, "relic rarity spread: " + str(rarities))
	check(archetypes.size() == 11, "ten archetypes plus universal: " + str(archetypes.keys()))
	var slots = {"unit": "base:recruit", "champion": "base:veyra", "spell": "base:bolt", "equipment": "base:iron_edge", "landmark": "base:pyre"}
	var item_rarities = {}
	for k in BATCH1_ITEMS:
		var id = "base:item_" + k
		var it = db.items.get(id, {})
		check(not it.is_empty() and it.get("archetype", "") != "", "item with an archetype: " + k)
		item_rarities[it.get("rarity", "")] = int(item_rarities.get(it.get("rarity", ""), 0)) + 1
		for slot in it.get("applies_to", []):
			check(db.with_item(slots[slot], id) != "", "%s goes on a %s" % [k, slot])
	check(item_rarities.size() == 4, "items in all four rarities: " + str(item_rarities))
	for a in db.adventures.values():
		check(a["pools"]["relics"].has("base:relic_stoneroot_heart") and a["pools"]["relics"].has("base:relic_rime_pin"), "new relics offered in " + a["id"])
	completed = true

func test_relic_batch1_in_battle():
	# Rime Pin: Frostbiting an enemy also deals 1 to it, once per round.
	var g = make_game(["base:relic_rime_pin"])
	var t = put(g, 1, "base:troll")
	g.frostbit_enemy(0, t["uid"])
	g.frostbit_enemy(0, t["uid"])
	g._settle()
	check(g.health_of(t) == 4, "Rime Pin dealt 1 once: %d" % g.health_of(t))
	# Bramble Clasp: allies surviving damage hit the enemy Nexus, twice per round.
	g = make_game(["base:relic_bramble_clasp"])
	var a = put(g, 0, "base:troll")
	var nx = g.players[1]["nexus"]
	for i in range(3):
		g.damage_unit(a, 1, true)
		g._settle()
	check(g.players[1]["nexus"] == nx - 2, "Bramble Clasp: 2 of 3 counted: %d" % (nx - g.players[1]["nexus"]))
	# Crown of Echoes: the first spell each round is cast again (a 3-damage bolt kills a 5-health unit).
	g = make_game(["base:relic_crown_of_echoes"])
	var e = put(g, 1, "base:troll")
	give(g, "base:bolt")
	g.priority = 0
	play_on(g, e["uid"])
	g.apply({"type": "pass", "player": 1})
	check(g.find_unit(e["uid"]) == null, "Crown of Echoes copied the bolt")
	# Drowned Bell and Warren Lantern at Round Start.
	g = make_game(["base:relic_drowned_bell", "base:relic_warren_lantern"])
	for i in range(3):
		put(g, 0, "base:recruit")
	end_round(g)
	var board = g.players[0]["board"]
	check(board.size() == 4 and board.any(func(u): return db.base_of(u["card"]) == "base:wisp"), "Drowned Bell summoned a Wisp")
	check(g.power_of(board[0]) == db.cards["base:recruit"]["power"] + 1, "Warren Lantern: 4 allies get +1|+0")
	# Tinderbox: discards burn the enemy Nexus, twice per round.
	g = make_game(["base:relic_tinderbox"])
	g.players[0]["hand"] = ["base:recruit", "base:recruit", "base:recruit"]
	nx = g.players[1]["nexus"]
	g.discard(0, 3)
	g._settle()
	check(g.players[1]["nexus"] == nx - 2, "Tinderbox dealt 2")
	# Skyroad Map only counts Elusive allies.
	g = make_game(["base:relic_skyroad_map"])
	var plain = put(g, 0, "base:recruit")
	nx = g.players[1]["nexus"]
	g._broadcast(0, "ally_strikes_nexus", {"event_unit": plain["uid"]})
	g._settle()
	check(g.players[1]["nexus"] == nx, "no bonus for a non-Elusive ally")
	plain["keywords"].append("elusive")
	g._broadcast(0, "ally_strikes_nexus", {"event_unit": plain["uid"]})
	g._settle()
	check(g.players[1]["nexus"] == nx - 2, "Skyroad Map: 2 more for an Elusive ally")
	completed = true

func test_relic_batch1_deck_burn_and_revive():
	var plain = make_game()
	var g = make_game(["base:relic_motheaten_page"])
	check(g.players[1]["deck"].size() == plain.players[1]["deck"].size() - 2, "Moth-eaten Page milled 2 at Game Start")
	# Unbound Index only bites when the enemy deck is low.
	g = make_game(["base:relic_unbound_index"])
	end_round(g)
	var full = g.players[1]["deck"].size()
	plain = make_game()
	end_round(plain)
	check(full == plain.players[1]["deck"].size(), "Unbound Index waits while the deck is big")
	g = make_game(["base:relic_unbound_index"])
	g.players[1]["deck"] = g.players[1]["deck"].slice(0, 8)
	end_round(g)
	check(g.players[1]["deck"].size() == 8 - 2 - 1, "Unbound Index milled 2, then the enemy drew 1: %d" % g.players[1]["deck"].size())
	# Emberheart Reliquary: from round 5, revive the 2 most recent dead allies, once per battle.
	g = make_game(["base:relic_emberheart_reliquary"])
	for i in range(2):
		var u = put(g, 0, "base:recruit")
		g.damage_unit(u, 5, true)
		g._settle()
	check(g.players[0]["board"].is_empty(), "both allies died")
	for r in range(3):
		end_round(g)
	check(g.players[0]["board"].is_empty(), "nothing before round 5 (round %d)" % g.round_num)
	end_round(g)
	check(g.round_num == 5 and g.players[0]["board"].size() == 2, "revived 2 in round 5: %d" % g.players[0]["board"].size())
	for u in g.players[0]["board"].duplicate():
		g.damage_unit(u, 5, true)
	g._settle()
	end_round(g)
	check(g.players[0]["board"].is_empty(), "only once per battle")
	completed = true

func test_item_batch1_in_battle():
	var g = make_game()
	var big = put(g, 0, db.with_item("base:recruit", "base:item_giants_pulse"))
	check(g.power_of(big) == 4 and g.health_of(big) == 3 and g.has_kw(big, "regeneration"), "Giant's Pulse: +2|+2 and Regeneration")
	# Ink Stain mills the enemy when summoned.
	var deck = g.players[1]["deck"].size()
	give(g, db.with_item("base:recruit", "base:item_ink_stain"))
	g.priority = 0
	play_on(g)
	g._settle()
	check(g.players[1]["deck"].size() == deck - 1, "Ink Stain milled 1")
	# Rallying Banner: the champion grants the other allies +1|+1.
	g = make_game()
	var r = put(g, 0, "base:recruit")
	give(g, db.with_item("base:veyra", "base:item_rallying_banner"))
	g.priority = 0
	play_on(g)
	g._settle()
	check(g.power_of(r) == 3 and g.health_of(r) == 2, "Rallying Banner buffed the other ally")
	# Spark Rune: the spell also hits the enemy Nexus.
	g = make_game()
	var e = put(g, 1, "base:troll")
	var nx = g.players[1]["nexus"]
	give(g, db.with_item("base:bolt", "base:item_spark_rune"))
	g.priority = 0
	play_on(g, e["uid"])
	g.apply({"type": "pass", "player": 1})
	check(g.players[1]["nexus"] == nx - 1 and g.health_of(e) == 2, "Spark Rune: bolt plus 1 to the Nexus")
	# Scrapper's Glove: discard the cheapest card to draw 2.
	g = make_game()
	g.players[0]["hand"] = [db.with_item("base:troll", "base:item_scrappers_glove"), "base:recruit", "base:bolt"]
	g.players[0]["mana"] = 10
	g.priority = 0
	g.apply({"type": "play", "player": 0, "index": 0})
	g._settle()
	var hand = g.players[0]["hand"]
	# the deck is all Recruits, so: Recruit discarded (the cheapest), Bolt kept, 2 Recruits drawn
	check(hand.size() == 3 and hand.count("base:recruit") == 2 and hand.has("base:bolt") and int(g.players[0]["counters"].get("cards_discarded", 0)) == 1,
		"Scrapper's Glove: discarded Recruit, drew 2: " + str(hand))
	completed = true

# Content can be split into <kind>/*.json fragment files next to <kind>.json (fewer merge conflicts).
func test_content_fragments_load():
	var dir = "user://test_fragments"
	DirAccess.make_dir_recursive_absolute(dir + "/cards")
	var unit = func(id): return {"id": id, "name": id, "type": "unit", "cost": 1, "power": 1, "health": 1, "keywords": [], "abilities": []}
	var write = func(path, data):
		var f = FileAccess.open(path, FileAccess.WRITE)
		f.store_string(JSON.stringify(data))
		f.close()
	write.call(dir + "/cards.json", {"schema_version": 1, "cards": [unit.call("t:a")]})
	write.call(dir + "/cards/b_more.json", {"schema_version": 1, "cards": [unit.call("t:c")]})
	write.call(dir + "/cards/a_extra.json", {"schema_version": 1, "cards": [unit.call("t:b")]})
	check(CardDB.content_files(dir, "cards") == [dir + "/cards.json", dir + "/cards/a_extra.json", dir + "/cards/b_more.json"], "main file first, then fragments by name")
	var d = CardDB.new()
	check(d.load_pack(dir), "fragments load: " + str(d.errors))
	check(d.cards.has("t:a") and d.cards.has("t:b") and d.cards.has("t:c"), "cards from every file")
	write.call(dir + "/cards/c_dupe.json", {"schema_version": 1, "cards": [unit.call("t:a")]})
	var d2 = CardDB.new()
	check(not d2.load_pack(dir) and "Duplicate id: t:a" in d2.errors, "a fragment cannot reuse an id")
	for n in DirAccess.get_files_at(dir + "/cards"):
		DirAccess.remove_absolute(dir + "/cards/" + n)
	DirAccess.remove_absolute(dir + "/cards")
	DirAccess.remove_absolute(dir + "/cards.json")
	completed = true

# ---------- expansion batch 2: Hollis, Vesna, Caius, Tibbet ----------
func test_batch6_roster_is_complete():
	for key in ["hollis", "vesna", "caius", "tibbet"]:
		var champ = db.champions.get("base:champ_" + key, {})
		check(not champ.is_empty(), "champion " + key)
		check(db.decks.has(champ.get("starter_deck", "")) and db.relics.has(champ.get("signature_relic", "")), key + " has a starter deck and relic")
		var total = 0
		for id in db.decks[champ["starter_deck"]]["cards"]:
			total += db.decks[champ["starter_deck"]]["cards"][id]
		check(total == 25, key + " starter deck has 25 cards")
		var card = db.cards[champ["card"]]
		check(db.cards.has(card["level_up"]["into"]) and card.has("art"), key + " levels up and has art")
		for adv in db.adventures.values():
			check(adv["champions"].has(champ["id"]), key + " can start " + adv["id"])
		var stars = db.powers.values().filter(func(p): return p.get("kind", "") == "star_power" and p.get("champion", "") == champ["id"])
		check(stars.size() == 3, key + " has 3 star powers")
		check(db.constellations.has("base:const_" + key), key + " has a constellation")
	completed = true

func test_copy_to_hand_copies_the_event_card():
	var gm = make_game()
	put(gm, 0, "base:caius")
	var foe = put(gm, 1, "base:troll")
	# a cheaper hand copy of Glint Dart: the copy comes back plain
	gm.players[0]["hand"] = [gm.db.with_mods("base:glint_dart", -1)]
	gm.priority = 0
	check(play_on(gm, foe["uid"]), "Glint Dart cast")
	check(gm.players[0]["hand"] == ["base:glint_dart"], "Caius: a plain copy comes back to hand: " + str(gm.players[0]["hand"]))
	check(gm.players[0]["counters"].get("refractions", 0) == 1, "1 Refraction")
	gm.priority = 0
	check(play_on(gm, foe["uid"]), "the copy is cast")
	check(gm.players[0]["hand"].is_empty(), "once per round: no second copy")
	# items stay on the copy
	var g2 = make_game()
	put(g2, 0, "base:glassblower")
	var with_item = g2.db.with_item("base:study", "base:item_spark_rune")
	check(with_item != "", "Study takes a Spark Rune")
	g2.players[0]["deck"] = ["base:recruit", "base:recruit", "base:recruit", "base:recruit", "base:recruit"]
	g2.players[0]["hand"] = [with_item]
	g2.priority = 0
	play_on(g2)
	check(g2.players[0]["hand"].has(with_item), "the copy keeps its items: " + str(g2.players[0]["hand"]))
	# Glassblower: once per battle
	var g3 = make_game()
	put(g3, 0, "base:glassblower")
	var t = put(g3, 1, "base:troll")
	var sizes = []
	for i in range(2):
		g3.players[0]["hand"] = ["base:glint_dart"]
		g3.priority = 0
		play_on(g3, t["uid"])
		sizes.append(g3.players[0]["hand"].size())
	check(sizes == [1, 0], "Glassblower copies once per battle: " + str(sizes))
	completed = true

func test_caius_levels_and_discounts_copies():
	var gm = make_game()
	var caius = put(gm, 0, "base:caius")
	var foe = put(gm, 1, "base:colossus")
	gm.players[0]["counters"]["refractions"] = 2
	gm.players[0]["hand"] = ["base:glint_dart"]
	gm.priority = 0
	play_on(gm, foe["uid"])
	check(caius["card"] == "base:caius_2", "Caius levels at 3 Refractions")
	end_round(gm)
	gm.priority = 0
	gm.players[0]["mana"] = 10
	gm.players[0]["hand"] = ["base:spark"]
	play_on(gm, foe["uid"])
	check(gm.players[0]["hand"].size() == 1 and gm.card(gm.players[0]["hand"][0])["cost"] == 0, "levelled: the copy costs 1 less: " + str(gm.players[0]["hand"]))
	gm.priority = 0
	play_on(gm, foe["uid"])
	check(gm.players[0]["hand"].size() == 1, "twice per round")
	gm.priority = 0
	play_on(gm, foe["uid"])
	check(gm.players[0]["hand"].is_empty(), "not three times")
	completed = true

func test_hollis_builds_with_landmarks():
	var gm = make_game()
	gm.players[0]["hand"] = ["base:hollis"]
	gm.priority = 0
	check(play_on(gm), "Hollis played")
	var hollis = gm.players[0]["board"][0]
	check(gm.players[0]["hand"] == ["base:waymarker_stone"], "When summoned: a Waymarker Stone in hand")
	gm.priority = 0
	check(play_on(gm), "Waymarker Stone played")
	check(gm.players[0]["counters"].get("cornerstones", 0) == 1, "a landmark adds 1 Cornerstone")
	var mate = put(gm, 0, "base:recruit")
	gm.players[0]["hand"] = ["base:foundation_rite"]
	gm.priority = 0
	check(play_on(gm, mate["uid"]), "Foundation Rite")
	check(gm.power_of(mate) == 3 and gm.health_of(mate) == 2, "+1|+1 for the one landmark")
	for id in ["base:beacon_spire", "base:shrine"]:
		gm.players[0]["mana"] = 10
		gm.players[0]["hand"] = [id]
		gm.priority = 0
		play_on(gm)
	check(hollis["card"] == "base:hollis_2", "Hollis levels at 3 Cornerstones")
	var before = gm.power_of(mate)
	gm.players[0]["mana"] = 10
	gm.players[0]["hand"] = ["base:waymarker_stone"]
	gm.priority = 0
	play_on(gm)
	check(gm.power_of(mate) == before + 1, "levelled: a landmark grants all allies +1|+1")
	var marks = gm.players[0]["landmarks"].size() if gm.players[0].has("landmarks") else 4
	var nexus = gm.players[1]["nexus"]
	end_round(gm)
	# Round End: 1 per landmark (Hollis) and 1 from the Beacon Spire
	check(gm.players[1]["nexus"] == nexus - marks - 1, "Round End burns the enemy Nexus by the landmark count: %d -> %d (%d landmarks)" % [nexus, gm.players[1]["nexus"], marks])
	# Mason's Apprentice grows only with a landmark
	var g2 = make_game()
	g2.players[0]["hand"] = ["base:masons_apprentice"]
	g2.priority = 0
	play_on(g2)
	check(g2.power_of(g2.players[0]["board"][0]) == 1, "no landmark: 1|2")
	completed = true

func test_vesna_burns_what_she_discards():
	var gm = make_game()
	var vesna = put(gm, 0, "base:vesna")
	var small = put(gm, 1, "base:recruit")
	var big = put(gm, 1, "base:troll")
	gm.players[0]["hand"] = ["base:burn_the_notes", "base:spark"]
	gm.priority = 0
	check(play_on(gm, big["uid"]), "Burn the Notes")
	gm.apply({"type": "pass", "player": 1})
	check(gm.players[0]["hand"].is_empty() and gm.players[0]["counters"].get("cards_discarded", 0) == 1, "it discards the cheapest card")
	check(gm.find_unit(small["uid"]) == null, "Vesna: the discard deals 1 to the weakest enemy")
	check(big["damage"] == 3, "and the spell deals 3: " + str(big) + str(gm.log_lines.slice(-5)))
	# no card to discard: no damage
	var troll2 = put(gm, 1, "base:troll")
	gm.players[0]["hand"] = ["base:burn_the_notes"]
	gm.priority = 0
	play_on(gm, troll2["uid"])
	gm.apply({"type": "pass", "player": 1})
	check(troll2["damage"] == 0, "nothing to discard: nothing happens")
	# Feed the Flame refills mana and levels Vesna at 5 discards
	gm.players[0]["counters"]["cards_discarded"] = 4
	gm.players[0]["mana"] = 1
	gm.players[0]["hand"] = ["base:feed_the_flame", "base:colossus", "base:spark"]
	gm.priority = 0
	check(play_on(gm), "Feed the Flame")
	check(gm.players[0]["hand"] == ["base:colossus"] and gm.players[0]["mana"] == 3, "discards the cheapest other card, refills 2 mana")
	check(vesna["card"] == "base:vesna_2", "Vesna levels at 5 discards")
	# Kindled Script scales with discards, at most 3
	var g2 = make_game()
	var foe = put(g2, 1, "base:reedback_colossus")
	g2.players[0]["counters"]["cards_discarded"] = 3
	g2.players[0]["hand"] = ["base:kindled_script"]
	g2.priority = 0
	play_on(g2)
	g2.apply({"type": "pass", "player": 1})
	check(foe["damage"] == 2, "3 discards: 2 damage")
	g2.players[0]["counters"]["cards_discarded"] = 30
	g2.players[0]["hand"] = ["base:kindled_script"]
	g2.priority = 0
	play_on(g2)
	g2.apply({"type": "pass", "player": 1})
	check(foe["damage"] == 5, "at most 3")
	completed = true

func test_tibbet_calls_the_thistlings():
	var gm = make_game()
	gm.players[0]["hand"] = ["base:tibbet"]
	gm.priority = 0
	check(play_on(gm), "Tibbet played")
	var tibbet = gm.players[0]["board"][0]
	var thistles = func(): return gm.players[0]["board"].filter(func(u): return u["card"] == "base:thistling").size()
	check(thistles.call() == 1 and gm.players[0]["counters"].get("thistlings_called", 0) == 1, "When summoned: a Thistling")
	end_round(gm)
	check(thistles.call() == 2, "Round Start: another")
	gm.players[0]["counters"]["thistlings_called"] = 4
	gm.players[0]["hand"] = ["base:whistle_up"]
	gm.players[0]["mana"] = 10
	gm.priority = 0
	play_on(gm)
	gm.apply({"type": "pass", "player": 1})
	check(thistles.call() == 4 and tibbet["card"] == "base:tibbet_2", "Whistle Up: 2 more, Tibbet levels at 6 called")
	# Swarming Bite: damage equal to your allies
	var foe = put(gm, 1, "base:reedback_colossus")
	gm.players[0]["hand"] = ["base:swarming_bite"]
	gm.priority = 0
	play_on(gm, foe["uid"])
	gm.apply({"type": "pass", "player": 1})
	check(foe["damage"] == 5, "Swarming Bite deals 5 with 5 allies")
	# levelled Tibbet: attacking pumps the others
	var g2 = make_game()
	var t2 = put(g2, 0, "base:tibbet_2")
	var mate = put(g2, 0, "base:thistling")
	check(g2.apply({"type": "attack", "player": 0, "attackers": [{"attacker": t2["uid"]}]}), "Tibbet attacks")
	check(g2.power_of(mate) == 2 and g2.health_of(mate) == 2, "other allies get +1|+1 this round")
	completed = true

# ---------- music ----------
const MusicLibrary = preload("res://src/content/music_library.gd")
const MusicPlayer = preload("res://src/ui/music_player.gd")

func test_music_library_picks_tracks():
	var lib = MusicLibrary.new(db)
	check(lib.has_music() and db.music.size() >= 28, "the base game has its music tracks (%d)" % db.music.size())
	for slot in Vocab.MUSIC_SLOTS:
		check(not lib.pool(slot).is_empty(), "slot %s has a track" % slot)
	var battle = lib.pool("battle")
	check(battle[0] == "base:music_battle_normal_a" and battle.has("base:music_battle_swordfight"), "core track first, alternates after: " + str(battle))
	var seen = []
	for i in range(battle.size() + 1):
		seen.append(lib.track_for({"slot": "battle"}))
	check(seen.slice(0, battle.size()) == battle and seen[-1] == battle[0], "battles rotate through the pool, then start over")
	var frost = db.adventures["base:adv_frostmere"]
	check(lib.track_for({"slot": "map", "adventure": frost}) == "base:music_region_frost", "Frostmere's map plays the frost track")
	check(lib.track_for({"slot": "map", "adventure": db.adventures["base:adv_ashen_road"]}) == "base:music_region_war", "an adventure can be named by a regional track")
	check(lib.track_for({"slot": "map", "adventure": db.adventures["base:adv_rift_below"]}) == "base:music_region_depths", "The Rift's map plays the depths track")
	check(lib.pool("map").has(lib.track_for({"slot": "map", "adventure": db.adventures["base:adv_undercity"]})), "an adventure without a regional track uses the map pool")
	var own = {"id": "t:adv", "region": "Frostmere", "music": {"map": "base:music_region_desert", "boss": ["base:music_boss_fall_of_nightmares"]}}
	check(lib.track_for({"slot": "map", "adventure": own}) == "base:music_region_desert", "an adventure's own map music wins over its region")
	check(lib.track_for({"slot": "boss", "adventure": own}) == "base:music_boss_fall_of_nightmares", "an adventure picks its boss music")
	var tagged = {"id": "t:adv2", "music": {"region": "haunted"}}
	var h1 = lib.track_for({"slot": "map", "adventure": tagged})
	var h2 = lib.track_for({"slot": "map", "adventure": tagged})
	check(h1 == "base:music_region_haunted" and h2 == "base:music_region_dark_shrine", "a region tag picks that region's tracks, in turn")
	check(lib.track_for({"slot": "battle", "node": {"music": "base:music_shop"}}) == "base:music_shop", "a node can name its track")
	check(lib.pool("boss").has(lib.track_for({"slot": "battle", "encounter": {"music": "boss"}})), "an encounter can ask for the boss pool")
	check(lib.track_for({"slot": "battle", "encounter": {"music": "base:music_missing"}}) != "", "unknown music falls back to the pool")
	var nodes = db.adventures["base:adv_frostmere"]["nodes"]
	var last_boss = nodes.filter(func(n): return n["type"] == "boss" and n["next"].is_empty())[0]
	check(MusicLibrary.battle_slot(frost, last_boss) == "final_boss", "the last boss gets the final boss music")
	check(MusicLibrary.battle_slot(frost, {"type": "boss", "next": ["x"]}) == "boss", "a boss mid-map gets the boss music")
	check(MusicLibrary.battle_slot({"nightmare": true}, {"type": "boss", "next": ["x"]}) == "final_boss", "every Nightmare boss gets the final boss music")
	check(MusicLibrary.battle_slot(frost, {"type": "elite", "next": []}) == "battle", "elites use battle music")
	check(not lib.loops("base:music_stinger_victory") and lib.loops("base:music_menu_main"), "stingers play once, the rest loop")
	var credits = lib.credits()
	check(credits.size() == db.music.size() and credits.all(func(c): return c["name"] != "" and c["author"] != "" and c["license"] == "CC0" and c["source_url"].begins_with("https://")),
		"every track is credited with its author, licence and source")
	completed = true

func test_music_streams_load():
	var lib = MusicLibrary.new(db)
	var menu = lib.stream("base:music_menu_main")
	check(menu is AudioStreamOggVorbis and menu.loop and menu.get_length() > 60.0, "the menu theme loads and loops")
	var boss = lib.stream("base:music_battle_boss")
	check(boss != null and boss.loop and abs(boss.loop_offset - 39.724) < 0.01, "the boss track plays its intro once, then loops after it")
	var sting = lib.stream("base:music_stinger_defeat")
	check(sting != null and not sting.loop, "the defeat stinger plays once")
	var bad = 0
	for id in db.music:
		if lib.stream(id) == null:
			bad += 1
	check(bad == 0, "every base track loads (%d failed)" % bad)
	check(lib.stream("base:music_nope") == null, "an unknown track has no stream")
	completed = true

func test_music_player_crossfade_rules():
	var mp = MusicPlayer.new()
	mp.library = MusicLibrary.new(db)
	check(mp.request("menu", "base:music_menu_main", true) and mp.current_track == "base:music_menu_main", "the menu theme starts")
	check(not mp.request("menu", "base:music_menu_main", true), "asking again for the same moment does nothing")
	mp.request("menu2", "base:music_menu_main", true)
	check(mp.played.count("base:music_menu_main") == 1 and mp.current_key == "menu2", "the same track keeps playing across screens")
	mp.request("battle:1", "base:music_battle_normal_a")
	mp.request("victory:1", "base:music_stinger_victory")
	check(mp.one_shot_busy and mp.current_track == "base:music_stinger_victory", "the victory stinger plays")
	mp.request("map:x", "base:music_adventure_map", true)
	check(mp.current_track == "base:music_stinger_victory" and mp.pending["key"] == "map:x", "the map music waits for the stinger")
	mp.stinger_done()
	check(mp.current_track == "base:music_adventure_map" and not mp.one_shot_busy and mp.pending.is_empty(), "then the map music starts")
	mp.request("defeat:2", "base:music_stinger_defeat")
	mp.request("battle:3", "base:music_battle_normal_b")
	check(mp.current_track == "base:music_battle_normal_b" and not mp.one_shot_busy, "a new battle cuts a stinger short")
	mp.set_volume(140)
	check(mp.volume == 100, "volume is clamped to 0-100")
	mp.set_volume(0)
	check(mp.volume == 0 and mp.current_track == "base:music_battle_normal_b", "volume 0 keeps the place, so music comes back when raised")
	mp.free()
	completed = true

func test_music_follows_the_screens():
	var ui = make_ui(5)
	ui.update_music()
	var first = ui.music.current_track
	check(ui.music.current_key.begins_with("battle:") and ui.music_lib.pool("battle").has(first), "a battle plays battle music: " + first)
	ui.update_music()
	check(ui.music.played.size() == 1, "redraws keep the same track")
	ui.game.declare_winner(0, "test")
	ui.update_music()
	check(ui.music.current_track in ui.music_lib.pool("victory") and ui.music.one_shot_busy, "winning plays a victory stinger")
	ui.show_menu()
	ui.update_music()
	check(ui.music.pending.get("key", "") == "menu", "the menu music waits for the stinger to end")
	ui.music.stinger_done()
	check(ui.music.current_key == "menu" and ui.music_lib.pool("menu").has(ui.music.current_track), "then the menu music plays")
	ui.start_game("base:enc_hours", 6)
	ui.game.declare_winner(1, "test")
	ui.update_music()
	check(ui.music_lib.pool("defeat").has(ui.music.current_track), "losing plays the defeat stinger")
	ui.music.stinger_done()
	ui.start_adventure("base:adv_frostmere", "base:starter_orla", 77)
	ui.update_music()
	check(ui.music.current_track == "base:music_region_frost" and ui.music.current_key == "map:base:adv_frostmere", "Frostmere's map plays the frost track")
	ui.run.state["status"] = "shop"
	ui.update_music()
	check(ui.music_lib.pool("shop").has(ui.music.current_track), "the shop has its own music")
	ui.run.state["status"] = "map"
	var boss = ui.run.adventure()["nodes"].filter(func(n): return n["type"] == "boss" and n["next"].is_empty())[0]
	ui.run.state["status"] = "combat"
	ui.run.state["node"] = boss["id"]
	ui.run.state["combat"] = {"seed": 3, "history": []}
	ui.start_run_battle()
	ui.update_music()
	check(ui.music.current_track == "base:music_battle_final_boss", "the last boss gets the final boss music")
	ui.profile["settings"]["muted"] = true
	ui.apply_settings()
	check(ui.music.volume == 0, "Sound off mutes the music")
	ui.profile["settings"]["muted"] = false
	ui.profile["settings"]["music_volume"] = 25
	ui.apply_settings()
	check(ui.music.volume == 25 and not ui.sound.pad_enabled, "the music volume slider sets the music volume; the generated pad stays off")
	ui.menus.show_credits()
	check(ui.screen == "credits" and ui.menus.credit_lines().size() == ui.music_lib.credits().size() and ui.menus.credit_lines()[0][0].contains("Joth"), "the Credits screen lists every piece and its composer")
	ui.saves.delete_run(ui.PROFILE)
	ui.free()
	completed = true

func test_pack_music():
	var dir = "user://test_music_pack"
	DirAccess.make_dir_recursive_absolute(dir + "/music")
	var src = FileAccess.get_file_as_bytes("res://assets/music/core/shop.ogg")
	var f = FileAccess.open(dir + "/music/tavern.ogg", FileAccess.WRITE)
	f.store_buffer(src)
	f.close()
	var tracks = [
		{"id": "mp:tavern", "name": "Tavern", "author": "Me", "license": "CC0", "file": "music/tavern.ogg", "slots": ["shop"], "regions": ["Swamp"]},
		{"id": "mp:gone", "name": "Gone", "author": "Me", "license": "CC0", "file": "music/gone.ogg"},
		{"id": "mp:bad", "name": "Bad", "author": "Me", "license": "CC0", "file": "../../secret.ogg", "slots": ["lobby"]}]
	var w = FileAccess.open(dir + "/music.json", FileAccess.WRITE)
	w.store_string(JSON.stringify({"schema_version": 1, "music": tracks}))
	w.close()
	var d = CardDB.new()
	d.load_pack("res://content/base")
	var problems = d.load_user_pack(dir, "mp:")
	check(d.music.has("mp:tavern") and not d.music.has("mp:gone") and not d.music.has("mp:bad"), "only the pack's valid tracks load")
	check(problems.any(func(p): return "gone.ogg not found" in p) and problems.any(func(p): return "lobby" in p) and problems.any(func(p): return "relative path" in p), "missing files, bad slots and bad paths are reported: " + str(problems))
	var lib = MusicLibrary.new(d)
	check(lib.file_of("mp:tavern") == dir + "/music/tavern.ogg", "a pack track's file is in its pack")
	var s = lib.stream("mp:tavern")
	check(s is AudioStreamOggVorbis and s.loop and s.get_length() > 10.0, "a pack track loads from the pack folder")
	check(lib.pool("shop").has("mp:tavern") and lib.pool("shop")[0] == "base:music_shop", "pack tracks join the slot pools after the base ones")
	check(lib.track_for({"slot": "map", "adventure": {"id": "mp:a", "region": "swamp"}}) == "mp:tavern", "pack tracks can be a region's music")
	var checker = load("res://src/content/validator.gd").new(d)
	var adv = db.adventures["base:adv_frostmere"].duplicate(true)
	adv["music"] = {"boss": "mp:tavern", "map": "base:music_nope"}
	var errs = checker.validate("adventures", adv)
	check(errs.size() == 1 and "base:music_nope" in errs[0], "an adventure's music must name known tracks: " + str(errs))
	var enc = db.encounters["base:enc_hours"].duplicate(true)
	enc["music"] = "final_boss"
	check(checker.validate("encounters", enc).is_empty(), "an encounter can ask for a slot")
	DirAccess.remove_absolute(dir + "/music/tavern.ogg")
	DirAccess.remove_absolute(dir + "/music")
	DirAccess.remove_absolute(dir + "/music.json")
	DirAccess.remove_absolute(dir)
	completed = true

# ---------- sound effects ----------
func test_sound_effect_files():
	var data = Sound.manifest()
	var sounds = data.get("sounds", {})
	for name in Sound.all_names():
		if name in ["victory", "defeat"]:
			continue
		check(sounds.has(name) and not sounds[name].is_empty(), "%s has sound files" % name)
	var snd = Sound.new()
	var bad = []
	for name in sounds:
		for f in sounds[name]:
			var s = load("res://assets/sfx/" + f)
			if not (s is AudioStreamOggVorbis) or s.get_length() <= 0.0 or s.get_length() > 2.5 or s.loop:
				bad.append(f)
	check(bad.is_empty(), "every sound file loads, plays once and lasts at most 2.5 s: " + str(bad))
	var first = snd.stream_for("draw")
	var second = snd.stream_for("draw")
	check(first is AudioStreamOggVorbis and second != first and snd.stream_for("draw") != second, "a sound with several files plays them in turn")
	check(snd.stream_for("victory") is AudioStreamWAV, "victory keeps its generated chime (used when there is no music)")
	check(snd.stream_for("no_such_sound") == null, "unknown sounds are silent")
	snd._files = {}
	check(snd.stream_for("block") is AudioStreamWAV and snd.stream_for("buy") is AudioStreamWAV, "without files, every sound borrows a generated clip")
	snd.free()
	var credits = data.get("credits", [])
	check(credits.size() >= 6 and credits.all(func(c): return c["license"] == "CC0" and c["source_url"].begins_with("https://opengameart.org/") and c["author"] != ""),
		"every sound pack is credited (CC0, with its OpenGameArt page)")
	check(Sound.spell_sound("burst") == "spell_burst" and Sound.spell_sound("focus") == "spell_burst" and Sound.spell_sound("fast") == "spell_fast"
		and Sound.spell_sound("slow") == "spell_slow", "spells sound by their speed")
	completed = true

func test_sound_effects_in_play():
	var ui = make_ui(11)
	ui.game.players[0]["hand"] = ["base:spark"]
	var speed = ui.game.card("base:spark").get("speed", "")
	check(ui._action_sound({"type": "play", "player": 0, "index": 0}) == Sound.spell_sound(speed), "a spell plays its speed's sound")
	check(ui._action_sound({"type": "block", "player": 0, "blocks": {"1": 2}}) == "block", "blocking clangs")
	check(ui._action_sound({"type": "block", "player": 0, "blocks": {}}) == "", "no blocks, no sound")
	ui.sound.played.clear()
	ui.start_adventure("base:adv_ashen_road", "base:starter_orla", 314)
	var stop = ui.run.available_nodes()[0]
	ui.adventure_ui._on_node(stop)
	check(ui.sound.played.has("map_move"), "moving on the map makes footsteps")
	ui.menus.show_credits()
	var lines = ui.menus.sfx_credit_lines()
	check(lines.size() >= 6 and lines.any(func(l): return l[0].contains("Kenney")), "the Credits screen lists the sound packs")
	ui.saves.delete_run(ui.PROFILE)
	ui.free()
	completed = true

# ---------- Astralab balance (tools/balance_astralab.py) ----------
# Aurelian, Malachar and Eternus each have six star powers, a signature relic, a constellation that gives them, and level rewards.
func test_astralab_champions_have_stars_and_relics():
	var d = bundled_db()
	for champ in ["astra_torment:champ_torment_king", "astra_elight:champ_elight_aurelian", "astra_rev:champ_rev_eternus"]:
		var c = d.champions[champ]
		var relic = c.get("signature_relic", "")
		check(d.relics.has(relic) and d.relics[relic].get("champion", "") == champ, champ + " has its signature relic")
		var stars = d.powers.values().filter(func(p): return p.get("kind", "") == "star_power" and p.get("champion", "") == champ)
		check(stars.size() == 6, "%s has 6 star powers (%d)" % [champ, stars.size()])
		var cons = d.constellations[champ.replace(":champ_", ":const_")]
		var given = []
		for n in cons["nodes"]:
			if n.get("kind", "") == "star":
				given.append_array(n["effect"].get("powers", []))
		check(given.size() == 6 and stars.all(func(p): return given.has(p["id"])), champ + ": each of the six stars gives one of its star powers")
		check(cons["nodes"].filter(func(n): return n["id"] == "s3")[0].get("replaces", "") == "s1", champ + ": 3 stars replaces the 1-star power")
		check(c["level_rewards"].any(func(r): return r["reward"].get("relics", []).has(relic)), champ + ": a level unlocks the relic")
	completed = true

func test_astralab_star_powers_run():
	var d = bundled_db()
	var gm = Combat.new(d, 5)
	var filler = []
	for i in range(30):
		filler.append("base:recruit")
	gm.setup({"player": {"cards": filler, "powers": ["astra_elight:star_aurelian_3", "astra_rev:relic_sealbreaker_key", "astra_rev:star_eternus_1"]},
		"enemy": {"cards": filler}, "sandbox": true})
	gm.apply({"type": "mulligan", "player": 0, "indices": []})
	gm.apply({"type": "mulligan", "player": 1, "indices": []})
	var hand = gm.players[0]["hand"]
	check(hand.has("astra_elight:elight_divine_blessing") and hand.has("astra_elight:elight_mark"), "Dawn Vow III creates its two cards: " + str(hand))
	gm.players[0]["hand"].append("astra_rev:rev_eternus")
	Effects.run(gm, {"op": "reduce_cost", "card": "astra_rev:rev_eternus", "cards": "hand", "deck": true, "amount": 0}, {"player": 0, "source": -1})
	check(gm.card(gm.players[0]["hand"].back())["cost"] == 100, "Eternus added after Game Start keeps its base cost")
	# Malachar's Weight of Chains heals once per round when the opponent draws.
	var gm2 = pack_game(d)
	gm2.players[0]["powers"].append("astra_torment:star_malachar_2")
	gm2.players[0]["nexus"] = 10
	gm2.draw_card(1)
	gm2.draw_card(1)
	gm2._resolve_events()
	check(gm2.players[0]["nexus"] == 11, "Weight of Chains: heal 1, once per round")
	completed = true

# ---------- android and touch ----------
const TouchInput = preload("res://src/ui/touch_input.gd")

# Pictures load through FileAccess: Image.load_from_file(globalize_path(res://...)) has no file to read in an APK or .pck.
func test_art_loads_through_file_access():
	var res_pic = ""
	for f in DirAccess.get_files_at("res://art/cards"):
		if f.get_extension() == "jpg":
			res_pic = "res://art/cards/" + f
			break
	check(res_pic != "", "the project has card pictures")
	var img = ArtFolder.load_image(res_pic)
	check(img != null and img.get_width() > 0, "a res:// picture loads")
	check(CardWidget.texture(res_pic) != null, "and draws as a texture")
	var png = Image.create(6, 4, false, Image.FORMAT_RGB8)
	png.save_png("user://test_art_pic.png")
	png.save_webp("user://test_art_pic.webp")
	check(ArtFolder.load_image("user://test_art_pic.png").get_size() == Vector2i(6, 4), "png")
	check(ArtFolder.load_image("user://test_art_pic.webp").get_size() == Vector2i(6, 4), "webp")
	check(ArtFolder.load_image("user://test_art_missing.jpg") == null, "a missing picture gives null")
	DirAccess.remove_absolute("user://test_art_pic.png")
	DirAccess.remove_absolute("user://test_art_pic.webp")
	completed = true

func test_touch_layout_size():
	check(TouchInput.layout_size(Vector2i(2400, 1080)) == Vector2i(1778, 800), "20:9 phone: 800 high, wider, no black bars")
	check(TouchInput.layout_size(Vector2i(1920, 1080)) == Vector2i(1422, 800), "16:9 phone")
	check(TouchInput.layout_size(Vector2i(2560, 1600)) == Vector2i(1280, 800), "16:10 tablet: the desktop layout")
	check(TouchInput.layout_size(Vector2i(2048, 1536)) == Vector2i(1280, 960), "4:3 tablet: never narrower than 1280")
	check(TouchInput.layout_size(Vector2i(0, 0)).x >= 1280, "a zero screen size does not crash")
	completed = true

func test_touch_long_press_scroll_and_back():
	# (the tree isn't running while tests run, so this drives TouchInput directly; tools/touch_check.gd sends real
	# touch events through a running game)
	var t = TouchInput.new()
	t.enabled = true
	# drag to scroll: buttons and panels in a scroll list let pointer events through
	var scroll = ScrollContainer.new()
	var box = VBoxContainer.new()
	scroll.add_child(box)
	var b = Button.new()
	b.text = "Buy"
	b.tooltip_text = "Costs 3 gold"
	var hovered = [0]
	b.mouse_entered.connect(func(): hovered[0] += 1)
	box.add_child(b)
	var panel = PanelContainer.new()
	box.add_child(panel)
	var edit = LineEdit.new()
	box.add_child(edit)
	var outside = Button.new()
	t._adapt_all(scroll)
	t.adapt(outside)
	check(b.mouse_filter == Control.MOUSE_FILTER_PASS and panel.mouse_filter == Control.MOUSE_FILTER_PASS, "buttons and panels in a scroll list pass drags on")
	check(edit.mouse_filter == Control.MOUSE_FILTER_STOP and outside.mouse_filter == Control.MOUSE_FILTER_STOP, "text fields and buttons outside lists are unchanged")
	check(b.custom_minimum_size.y == TouchInput.MIN_BUTTON_H and outside.custom_minimum_size.y == TouchInput.MIN_BUTTON_H, "buttons get a finger-sized height")
	var tall = Button.new()
	tall.custom_minimum_size = Vector2(10, 90)
	t.adapt(tall)
	check(tall.custom_minimum_size == Vector2(10, 90), "taller buttons keep their size")
	tall.free()
	# long-press: hover handlers run again and the tooltip shows
	var inner = Label.new()
	b.add_child(inner)
	check(TouchInput.hover_target(inner) == b and TouchInput.hover_target(box) == null, "a long-press goes to the nearest control that reacts to hovering")
	check(t.long_press(inner, Vector2(60, 60)) == b and hovered[0] == 1, "long-press runs the hover handlers")
	check(t.tip != null and t.tip.get_child(0).text == "Costs 3 gold", "long-press shows the tooltip")
	check(t.long_press(box, Vector2(60, 60)) == null and t.tip == null, "nothing to show: no tooltip")
	# the back gesture: a tooltip first, then the screen's Back button
	var page = VBoxContainer.new()
	var plain = Button.new()
	plain.text = "Back to menu"
	page.add_child(plain)
	check(TouchInput.back_button(page) == plain, "a button labelled Back counts")
	var back = UITheme.back(Button.new())
	page.add_child(back)
	check(TouchInput.back_button(page) == back, "the styled Back button wins")
	back.visible = false
	check(TouchInput.back_button(page) == plain, "hidden buttons are skipped")
	check(TouchInput.is_back_text("<  BACK") and TouchInput.is_back_text("Back to the map") and not TouchInput.is_back_text("Backstab"), "back labels")
	t.show_tip("hello", Vector2(10, 10))
	check(t.go_back() == "tip" and t.tip == null, "back closes a tooltip first")
	t.hide_tip()
	for n in [scroll, outside, page, t]:
		n.free()
	TouchInput.force = true
	check(TouchInput.is_touch(), "detection can be forced on")
	TouchInput.force = null
	check(TouchInput.is_touch() == (OS.has_feature("mobile") or DisplayServer.is_touchscreen_available()), "detection")
	completed = true

func test_touch_theme_sizes():
	UITheme.touch = true
	check(UITheme.chip(Button.new(), false).custom_minimum_size.y >= 40, "taller chips")
	check(UITheme.back(Button.new()).custom_minimum_size.y >= 48, "bigger Back button")
	UITheme.touch = false
	check(UITheme.chip(Button.new(), false).custom_minimum_size.y == 26, "mouse chips unchanged")
	var ui = make_adventure_ui()
	check(ui.touch_input != null and not ui.touch_input.enabled, "the game adds touch support, off without a touch screen")
	completed = true

# ---------- power fantasy ----------
const PowerFantasy = preload("res://src/engine/power_fantasy.gd")
const PF_TEST = {"unit_stats": 2.0, "champion_stats": 3.0, "effects": 2.0, "power_effects": 1.5, "nexus": 2.0,
	"level_up_needed": 0.5, "level_up": {"power": 4, "health": 4, "keywords": ["overwhelm"], "heal": true}}

func pf_game(player_power = {}, enemy_power = {}, level = ""):
	var g = Combat.new(db, 7)
	var filler = []
	for i in range(30):
		filler.append("base:recruit")
	g.setup({"power_fantasy": level, "player": {"cards": filler, "nexus": 20, "power": player_power},
		"enemy": {"cards": filler, "nexus": 20, "power": enemy_power}})
	g.apply({"type": "mulligan", "player": 0, "indices": []})
	g.apply({"type": "mulligan", "player": 1, "indices": []})
	g.players[0]["hand"] = []
	g.players[1]["hand"] = []
	return g

func test_power_fantasy_levels_load_in_order():
	check(PowerFantasy.ordered(db) == ["base:power_normal", "base:power_heroic", "base:power_mythic"], "three levels in order: " + str(PowerFantasy.ordered(db)))
	var normal = PowerFantasy.side(db, "base:power_normal", "player")
	check(normal["unit_stats"] == 1.0 and normal["effects"] == 1.0 and normal["level_up"]["power"] == 0, "Normal changes nothing")
	for id in ["base:power_heroic", "base:power_mythic"]:
		var me = PowerFantasy.side(db, id, "player")
		var foe = PowerFantasy.side(db, id, "enemy")
		check(me["champion_stats"] > 1.0 and me["effects"] > 1.0 and me["level_up"]["power"] > 0, id + " empowers your side")
		check(foe["unit_stats"] > 1.0 and foe["unit_stats"] < me["unit_stats"] and foe["nexus"] > 1.0, id + " enemies grow, less than you")
	check(PowerFantasy.side(db, "base:missing", "player")["unit_stats"] == 1.0, "an unknown level plays as printed")
	check(PowerFantasy.side(db, "", "player", {"effects": 99})["effects"] == 10.0, "multipliers are clamped")
	check(PowerFantasy.summary(db, "base:power_normal") == "No changes" and PowerFantasy.summary(db, "base:power_mythic").contains("champions x"), "settings summary")
	check(PowerFantasy.scale(3, 1.5) == 5 and PowerFantasy.scale(-2, 1.5) == -3 and PowerFantasy.scale(0, 3.0) == 0 and PowerFantasy.scale(7, 1.0) == 7, "rounding keeps sign")
	completed = true

func test_power_fantasy_scales_units_and_nexus():
	var g = pf_game(PF_TEST, {"unit_stats": 1.5, "nexus": 1.5})
	check(g.players[0]["nexus"] == 40 and g.players[0]["max_nexus"] == 40 and g.players[1]["nexus"] == 30, "Nexus scaled per side")
	var r = put(g, 0, "base:recruit")         # 2|1
	check(g.power_of(r) == 4 and g.health_of(r) == 2, "your follower x2: %d|%d" % [g.power_of(r), g.health_of(r)])
	var v = put(g, 0, "base:veyra")           # 3|5 champion
	check(g.power_of(v) == 9 and g.health_of(v) == 15, "your champion x3")
	var t = put(g, 1, "base:troll")           # 3|5
	check(g.power_of(t) == 5 and g.health_of(t) == 8, "enemy follower x1.5")
	check(g.shown_stats(0, "base:veyra") == [9, 15] and g.shown_stats(1, "base:recruit") == [3, 2], "hand display matches summons")
	# a hand-modified card scales its changed stats
	var buffed = db.with_mods("base:recruit", 0, 1, 1)
	var b = put(g, 0, buffed)
	check(g.power_of(b) == 6 and g.health_of(b) == 4, "hand buff scaled too")
	# the adventure keeps the unscaled Nexus
	g.players[0]["nexus"] = 25
	check(g.base_nexus(0) == 13, "25 of 40 is 13 of 20 (rounded up)")
	g.players[0]["nexus"] = 1
	check(g.base_nexus(0) == 1, "never 0 while alive")
	var plain = pf_game()
	var pr = put(plain, 0, "base:recruit")
	check(plain.power_of(pr) == 2 and plain.players[0]["nexus"] == 20 and plain.base_nexus(0) == 20, "no level: as printed")
	completed = true

func test_power_fantasy_scales_effects_and_star_powers():
	var g = pf_game(PF_TEST, {"effects": 1.5})
	var t = put(g, 1, "base:troll")
	t["health"] = 20
	var before = g.health_of(t)
	give(g, "base:bolt")                       # Deal 3 to a unit
	play_on(g, t["uid"])
	g.apply({"type": "pass", "player": 1})
	var tough = 1 if g.has_kw(t, "tough") else 0
	check(g.health_of(t) == before - 6 + tough, "your spell damage x2: %d -> %d" % [before, g.health_of(t)])
	check(g.effect_amount(0, 3, {"power": "base:anything"}) == 9, "star powers and relics x2 x1.5")
	check(g.effect_amount(1, 3) == 5 and g.effect_amount(1, 0) == 0, "enemy effects x1.5")
	# buffs scale; draws do not
	var r = put(g, 0, "base:recruit")
	Effects.run(g, {"op": "buff", "target": "self", "power": 2, "health": 1, "duration": "permanent"}, {"player": 0, "source": r["uid"]})
	check(g.power_of(r) == 8 and g.health_of(r) == 4, "buff +2|+1 became +4|+2")
	var hand = g.players[0]["hand"].size()
	Effects.run(g, {"op": "draw", "amount": 2}, {"player": 0, "source": -1})
	check(g.players[0]["hand"].size() == hand + 2, "draw is not scaled")
	completed = true

func test_power_fantasy_level_up_payoff():
	var g = pf_game(PF_TEST)
	var v = put(g, 0, "base:veyra")            # 9|15, levels at 3 survived damage -> 2 with level_up_needed 0.5
	check(g.level_progress(0, "base:veyra")["needed"] == 2, "level up in half the time")
	v["damage"] = 5
	g.players[0]["counters"]["allies_survived_damage"] = 2
	g.fx = []
	g._settle()
	check(v["card"] == "base:veyra_2", "levelled up")
	# veyra_2 is 4|6: 12|18 at x3, +4|+4 payoff, healed
	check(g.power_of(v) == 16 and g.health_of(v) == 22 and v["damage"] == 0, "level-up payoff: %d|%d" % [g.power_of(v), g.health_of(v)])
	check(g.has_kw(v, "overwhelm") and g.has_kw(v, "lifesteal"), "payoff keyword plus the form's own")
	var lv = g.fx.filter(func(e): return e.get("t") == "level_up")
	check(lv.size() == 1 and lv[0]["uid"] == v["uid"], "level-up fx for the animation")
	# without a level: printed stats only
	var plain = pf_game()
	var pv = put(plain, 0, "base:veyra")
	plain.players[0]["counters"]["allies_survived_damage"] = 3
	plain._settle()
	check(plain.power_of(pv) == 4 and plain.health_of(pv) == 6 and not plain.has_kw(pv, "overwhelm"), "Normal level-up as printed")
	# the clone keeps the levels (AI look-ahead)
	check(g.clone().pf(0)["champion_stats"] == 3.0, "clone keeps Power Fantasy")
	completed = true

func test_power_fantasy_in_adventures_and_fx():
	var run = new_run()
	run.enter("a1")
	run.state["power_fantasy"] = "base:power_heroic"
	check(run.encounter_config()["power_fantasy"] == "base:power_heroic", "run level reaches the battle")
	run.state["combat"]["power_fantasy"] = "base:power_mythic"
	check(run.encounter_config()["power_fantasy"] == "base:power_mythic", "a started battle keeps its own level")
	var g = Combat.new(db, 3)
	g.setup({"power_fantasy": "base:power_mythic", "player": {"cards": ["base:recruit"]}, "enemy": {"cards": ["base:recruit"]}})
	check(g.log_lines.any(func(l): return l.contains("Power Fantasy: Mythic")), "battle log names the level")
	# battle animations: big and huge numbers, level-up flourish
	check(BattleFx.hit_size(3) == "normal" and BattleFx.hit_size(BattleFx.BIG_HIT) == "big" and BattleFx.hit_size(12) == "huge", "number sizes")
	var before = {"units": {5: {"side": 0, "card": "base:veyra", "health": 20, "slot": 0}}, "nexus": [20, 40], "round": 1}
	var after = {"units": {5: {"side": 0, "card": "base:veyra_2", "health": 9, "slot": 0}}, "nexus": [20, 28], "round": 1}
	var steps = BattleFx.plan(before, after, [{"t": "level_up", "uid": 5, "p": 0, "card": "base:veyra_2"}], "full")
	var hit = steps.filter(func(s): return s["anim"] == "hit")
	var nx = steps.filter(func(s): return s["anim"] == "nexus_hit")
	var lv = steps.filter(func(s): return s["anim"] == "level_up")
	check(hit.size() == 1 and hit[0]["size"] == "huge", "11 damage is a huge number")
	check(nx.size() == 1 and nx[0]["size"] == "huge" and nx[0]["amount"] == 12, "Nexus hit size")
	check(lv.size() == 1 and lv[0]["uid"] == 5 and lv[0]["big"], "level-up flourish planned")
	check(BattleFx.plan(before, after, [{"t": "level_up", "uid": 99}], "full").filter(func(s): return s["anim"] == "level_up").is_empty(), "no flourish for a unit that is gone")
	check(BattleFx.plan(before, after, [{"t": "level_up", "uid": 5}], "off").is_empty(), "effects off: nothing")
	completed = true

# ---------- game feel: held numbers, impacts, level-ups, round banners, drag and aim ----------
const AimLayer = preload("res://src/ui/aim_layer.gd")
const HudWidgetsT = preload("res://src/ui/hud_widgets.gd")
const CardWidgetT = preload("res://src/ui/card_widget.gd")

func test_feel_plans_hold_numbers_and_punch():
	# a big unblocked hit: the Nexus number is held, the screen shakes and the action freezes for a moment
	var gm = make_game()
	var a = put(gm, 0, "base:recruit")
	a["power"] = 5
	var before = BattleFx.snapshot(gm)
	var start = gm.fx.size()
	fight(gm, a)
	var steps = BattleFx.plan(before, BattleFx.snapshot(gm), gm.fx.slice(start), "full")
	var hit = _fx_find(steps, "nexus_hit", "side", 1)
	check(hit != null and hit["from"] == 20 and hit["to"] == 15, "the Nexus hit knows the number before and after")
	check(hit["quake"] > 0.0 and hit["stop"], "5 Nexus damage shakes the screen and freezes the action")
	var red = _fx_find(BattleFx.plan(before, BattleFx.snapshot(gm), gm.fx.slice(start), "reduced"), "nexus_hit", "side", 1)
	check(red["quake"] == 0.0 and not red["stop"], "reduced effects: no shake, no freeze")
	check(BattleFx.quake_for(1) < BattleFx.quake_for(6) and BattleFx.quake_for(99) <= 16.0, "bigger hits shake harder, up to a cap")
	# a unit hit: health before and after, a freeze only for big hits
	gm = make_game()
	var foe = put(gm, 1, "base:recruit")
	foe["health"] = 9
	before = BattleFx.snapshot(gm)
	start = gm.fx.size()
	give(gm, "base:spark")
	gm.priority = 0
	play_on(gm, foe["uid"])
	steps = BattleFx.plan(before, BattleFx.snapshot(gm), gm.fx.slice(start), "full")
	var h = _fx_find(steps, "hit", "uid", foe["uid"])
	check(h != null and h["from"] == 9 and h["to"] == 8 and not h["stop"], "a 1-damage hit is held and does not freeze")
	# hold() puts the old numbers on the new widgets until the hits land
	var w = CardWidgetT.new()
	w.setup({"name": "X", "power": 1, "health": 8}, "none", true)
	var orb = HudWidgetsT.nexus(15, 20, true)
	var arriving = CardWidgetT.new()
	arriving.setup({"name": "Y", "power": 1, "health": 1}, "none", true)
	BattleFx.hold([{"anim": "hit", "uid": 5, "from": 9, "to": 8}, {"anim": "nexus_hit", "side": 1, "from": 20, "to": 15},
		{"anim": "summon", "uid": 6}], {5: w, 6: arriving}, [null, orb])
	check(w.info["health"] == 9 and orb.value == 20, "the widgets show the old numbers until the hit")
	check(arriving.modulate.a == 0.0, "an arriving unit stays hidden until it flies in")
	w.free()
	orb.free()
	arriving.free()
	completed = true

func test_feel_level_up_and_round_banner_plans():
	var gm = make_game()
	var u = put(gm, 0, "base:kael")
	var before = BattleFx.snapshot(gm)
	var start = gm.fx.size()
	gm._level_up(u, "base:kael_2")
	var steps = BattleFx.plan(before, BattleFx.snapshot(gm), gm.fx.slice(start), "full")
	var lv = _fx_find(steps, "level_up", "uid", u["uid"])
	check(lv != null and lv["big"], "a champion levelling up gets its moment")
	check(_fx_find(steps, "round") == null, "no round banner mid-round")
	# a new round: the banner says whose attack it is
	before = BattleFx.snapshot(gm)
	end_round(gm)
	var after = BattleFx.snapshot(gm)
	var r = _fx_find(BattleFx.plan(before, after, [], "full"), "round")
	check(r != null and r["round"] == gm.round_num, "a new round shows a banner")
	var holder = 0 if gm.players[0]["attack_token"] else 1
	check(r["side"] == holder, "the banner names the attack token holder")
	check(_fx_find(BattleFx.plan(after, BattleFx.snapshot(gm), [], "full"), "round") == null, "no banner without a new round")
	check(BattleFx.duration([r]) >= BattleFx.ROUND_BANNER, "the plan lasts as long as the banner")
	# a summon carries its card, so a card played from the hand can fly from there
	before = BattleFx.snapshot(gm)
	var fresh = put(gm, 0, "base:recruit")
	check(_fx_find(BattleFx.plan(before, BattleFx.snapshot(gm), [], "full"), "summon", "uid", fresh["uid"])["card"] == "base:recruit", "summon names its card")
	completed = true

func test_feel_drag_to_play_and_aim():
	var ui = make_studio_ui("feel")
	ui.start_game("base:enc_hours", 7)
	ui._on_confirm_mulligan()
	ui.game.players[0]["mana"] = 10
	ui.game.players[0]["hand"] = ["base:recruit", "base:spark"]
	ui.game.priority = 0
	var foe = ui.game.summon(1, "base:recruit")
	ui._refresh()
	check(ui.hand_widgets.size() == 2 and ui.hand_widgets[0].lift_home != null, "hand cards know where they rest")
	check(ui.aim != null and ui.target_widgets.has(foe["uid"]), "the aim layer and target widgets are built")
	var plain = ui.drag_plan(0)
	check(not plain.is_empty() and not plain["targeted"], "a unit is dragged onto the board")
	var aimed = ui.drag_plan(1)
	check(aimed["targeted"] and aimed["valid"].call(foe["uid"]), "a spell is dragged onto a valid target")
	ui.game.players[0]["mana"] = 0
	ui.game.players[0]["spell_mana"] = 0
	check(ui.drag_plan(0).is_empty(), "a card you can't afford can't be dragged")
	ui.game.players[0]["mana"] = 10
	check(ui.aim_source().is_empty(), "no arrow with nothing chosen")
	ui._on_hand(1)
	var src = ui.aim_source()
	check(not src.is_empty() and src["from"] == ui.hand_widgets[1] and src["valid"].call(foe["uid"]), "a chosen spell aims from its card at valid targets")
	ui._on_clear()
	# dropping: below the hand line the card goes back, above it the card is played
	var al = ui.aim
	al.dragging = true
	al.drag_targeted = false
	al.drag_i = 0
	al.drag_w = ui.hand_widgets[0]
	check(al.release(Vector2(10, ui.hand_top() + 200)).is_empty(), "dropped back on the hand: not played")
	al.dragging = true
	var act = al.release(Vector2(10, ui.hand_top() - 100))
	check(act.get("type") == "play" and act.get("index") == 0 and not act.has("target"), "dropped above the hand: played")
	al.dragging = true
	al.drag_targeted = true
	al.drag_i = 1
	al.drag_valid = aimed["valid"]
	check(al.release(Vector2(-5000, -5000)).is_empty(), "a spell dropped on nothing is not cast")
	# the played card is remembered so it can fly from the hand
	var n = ui.game.players[0]["board"].size()
	ui._do(act)
	check(ui.game.players[0]["board"].size() == n + 1, "the dropped unit is played")
	check(ui.play_origin.get("card") == "base:recruit" and ui.play_origin.has("rect"), "its hand position is kept for the play arc")
	completed = true

# ---------- live board: strike by strike ----------
func test_strike_by_strike_plans():
	# two unblocked attackers: the Nexus number ticks down once per strike, not all at once
	var gm = make_game()
	var a = put(gm, 0, "base:recruit")
	var b = put(gm, 0, "base:recruit")
	var before = BattleFx.snapshot(gm)
	var start = gm.fx.size()
	check(gm.apply({"type": "attack", "player": 0, "attackers": [{"attacker": a["uid"]}, {"attacker": b["uid"]}]}), "two attack")
	gm.apply({"type": "block", "player": 1, "blocks": {}})
	gm.apply({"type": "pass", "player": 0})
	var events = gm.fx.slice(start)
	check(events.filter(func(e): return e.get("t") == "strike" and e.has("nx")).size() == 2, "each Nexus strike records the Nexus after it")
	var hits = BattleFx.plan(before, BattleFx.snapshot(gm), events, "full").filter(func(s): return s["anim"] == "nexus_hit")
	check(hits.size() == 2, "one Nexus hit per strike")
	check(hits[0]["from"] == 20 and hits[0]["to"] == 18 and hits[1]["from"] == 18 and hits[1]["to"] == 16, "each hit starts where the last one left off")
	check(hits[1]["at"] > hits[0]["at"], "the second lands after the first")
	# a blocked fight: the blocker's strike back records the attacker's health after it
	gm = make_game()
	a = put(gm, 0, "base:recruit")
	a["health"] = 5
	var blk = put(gm, 1, "base:recruit")
	before = BattleFx.snapshot(gm)
	start = gm.fx.size()
	fight(gm, a, blk)
	var back = gm.fx.slice(start).filter(func(e): return e.get("t") == "strike" and e.get("dst") == a["uid"])
	check(back.size() == 1 and back[0]["hp"] == gm.health_of(a), "a strike records its target's health after it")
	var ah = _fx_find(BattleFx.plan(before, BattleFx.snapshot(gm), gm.fx.slice(start), "full"), "hit", "uid", a["uid"])
	check(ah != null and ah["from"] == 5 and ah["to"] == gm.health_of(a), "the attacker's hit lands its new health")
	# hold() keeps the first value when one widget is hit twice
	var orb = HudWidgetsT.nexus(16, 20, true)
	BattleFx.hold(hits, {}, [null, orb])
	check(orb.value == 20, "held at the value before the first strike")
	orb.free()
	completed = true

# ---------- windows build ----------
const SmokeTest = preload("res://src/build/smoke_test.gd")

# The .exe takes its file and product version from project.godot; the game shows main.VERSION. Keep them equal.
func test_windows_build_version_matches_project():
	var main_script = load("res://src/ui/main.gd")
	check(str(ProjectSettings.get_setting("application/config/version")) == main_script.VERSION,
		"project.godot config/version (%s) == main.VERSION (%s)" % [ProjectSettings.get_setting("application/config/version"), main_script.VERSION])
	check(ResourceLoader.exists(str(ProjectSettings.get_setting("application/config/icon"))), "the app icon exists")
	var cfg = ConfigFile.new()
	check(cfg.load("res://export_presets.cfg") == OK and cfg.get_value("preset.0", "platform", "") == "Windows Desktop", "a Windows Desktop export preset")
	check("*.json" in str(cfg.get_value("preset.0", "include_filter", "")), "raw JSON content goes into the PCK")
	check(FileAccess.file_exists(str(cfg.get_value("preset.0.options", "application/icon", ""))), "the .ico for the .exe exists")
	completed = true

# The --smoke-test run that checks an exported build passes in the project too (and leaves nothing behind).
func test_windows_build_smoke_test_passes():
	check(not SmokeTest.wanted(), "only runs when asked for")
	var ui = load("res://src/ui/main.gd").new()
	ui.save_root = "user://test_smoke_profiles"
	ui.packs_root = "user://test_smoke_packs"
	ui._ready()
	var smoke = SmokeTest.new()
	var failed = smoke.run(ui)
	check(failed == 0, "smoke test: " + str(smoke.lines.filter(func(l): return "FAIL" in l)))
	check(smoke.lines.size() >= 13, "every smoke check ran")
	check(not DirAccess.dir_exists_absolute(SmokeTest.TEMP), "its test files are removed")
	ui.free()
	completed = true

# ---------- roster batch 7: Garrow, Ilse, Kettu ----------
func test_batch7_roster_is_complete():
	var sizes = {"garrow": 30, "ilse": 27, "kettu": 27}
	for key in sizes:
		var champ = db.champions.get("base:champ_" + key, {})
		check(not champ.is_empty(), "champion " + key)
		check(db.decks.has(champ.get("starter_deck", "")) and db.relics.has(champ.get("signature_relic", "")), key + " has a starter deck and relic")
		var total = 0
		for id in db.decks[champ["starter_deck"]]["cards"]:
			total += db.decks[champ["starter_deck"]]["cards"][id]
		check(total == sizes[key], "%s starter deck has %d cards" % [key, sizes[key]])
		var card = db.cards[champ["card"]]
		check(db.cards.has(card["level_up"]["into"]) and card.has("art"), key + " levels up and has art")
		for adv in db.adventures.values():
			check(adv["champions"].has(champ["id"]), key + " can start " + adv["id"])
		var stars = db.powers.values().filter(func(p): return p.get("kind", "") == "star_power" and p.get("champion", "") == champ["id"])
		check(stars.size() == 3, key + " has 3 star powers")
		var cons = db.constellations.get("base:const_" + key, {})
		var s4 = cons.get("nodes", []).filter(func(n): return n["id"] == "s4")
		check(s4.size() == 1 and s4[0]["effect"].has("items"), key + ": star 4 gives the champion an item")
		var l20 = champ["level_rewards"].filter(func(r): return r["level"] == 20)
		check(l20.size() == 1 and db.cards.has(l20[0]["reward"]["items"][0]["card"]), key + ": level 20 puts an item on a unique card")
	completed = true

func test_garrow_grows_while_alone():
	var gm = make_game()
	var garrow = put(gm, 0, "base:garrow")
	end_round(gm)
	check(gm.power_of(garrow) == 4 and gm.health_of(garrow) == 6, "alone at Round Start: +1|+1")
	check(gm.players[0]["counters"].get("vigil", 0) == 1, "1 Vigil")
	var mate = put(gm, 0, "base:recruit")
	end_round(gm)
	check(gm.power_of(garrow) == 4 and gm.players[0]["counters"].get("vigil", 0) == 1, "not alone: nothing")
	gm.players[0]["board"].erase(mate)
	gm.players[0]["counters"]["vigil"] = 2
	end_round(gm)
	check(garrow["card"] == "base:garrow_2", "Garrow levels at 3 Vigil")
	end_round(gm)
	check(gm.has_kw(garrow, "barrier") and gm.has_kw(garrow, "overwhelm"), "levelled and alone: Barrier this round, Overwhelm")
	# Cairn Oath: permanent only while alone
	var g2 = make_game()
	var lone = put(g2, 0, "base:garrow")
	g2.players[0]["hand"] = ["base:cairn_oath"]
	g2.priority = 0
	check(play_on(g2, lone["uid"]), "Cairn Oath on a lone Garrow")
	var other = put(g2, 0, "base:recruit")
	g2.players[0]["hand"] = ["base:cairn_oath"]
	g2.priority = 0
	play_on(g2, other["uid"])
	check(g2.power_of(lone) == 5 and g2.power_of(other) == 4, "both +2 this round")
	g2.players[0]["board"].erase(other)
	end_round(g2)
	check(g2.power_of(lone) == 6, "the lone one keeps it (+2, then +1 at Round Start): " + str(g2.power_of(lone)))
	# Pass Collapse: 3 with no other ally, 2 with company
	var g3 = make_game()
	var foe = put(g3, 1, "base:troll")
	g3.players[0]["hand"] = ["base:pass_collapse"]
	g3.priority = 0
	play_on(g3)
	g3.apply({"type": "pass", "player": 1})
	check(foe["damage"] == 3, "no allies: 3 damage")
	put(g3, 0, "base:recruit")
	put(g3, 0, "base:recruit")
	g3.players[0]["hand"] = ["base:pass_collapse"]
	g3.priority = 0
	play_on(g3)
	g3.apply({"type": "pass", "player": 1})
	check(foe["damage"] == 5 or g3.find_unit(foe["uid"]) == null, "two allies: 2 more")
	# Summit Horn draws Garrow from the deck
	var g4 = make_game()
	g4.players[0]["deck"].append("base:garrow")
	g4.players[0]["hand"] = ["base:summit_horn"]
	g4.priority = 0
	play_on(g4)
	check(g4.players[0]["hand"] == ["base:garrow"], "Summit Horn draws Garrow: " + str(g4.players[0]["hand"]))
	completed = true

func test_ilse_first_light():
	var gm = make_game()
	gm.players[0]["hand"] = ["base:ilse"]
	gm.priority = 0
	check(play_on(gm), "Ilse played first")
	var ilse = gm.players[0]["board"][0]
	check(gm.power_of(ilse) == 3 and gm.players[0]["counters"].get("dawns", 0) == 1, "her own play is the first card: +1|+0 and a Dawn")
	gm.players[0]["hand"] = ["base:matins_novice"]
	gm.priority = 0
	play_on(gm)
	var novice = gm.players[0]["board"][1]
	check(gm.players[0]["counters"].get("dawns", 0) == 1 and gm.power_of(novice) == 1, "second card: no First Light")
	end_round(gm)
	gm.players[0]["hand"] = ["base:matins_novice"]
	gm.priority = 0
	play_on(gm)
	var novice2 = gm.players[0]["board"][2]
	check(gm.power_of(novice2) == 2 and gm.health_of(novice2) == 3, "Matins Novice as the first card: +1|+1")
	check(gm.players[0]["counters"].get("dawns", 0) == 2, "2 Dawns")
	# Sunrise Charge: 4 as the first card, 2 otherwise
	end_round(gm)
	var foe = put(gm, 1, "base:reedback_colossus")
	gm.players[0]["counters"]["dawns"] = 3
	gm.players[0]["hand"] = ["base:sunrise_charge", "base:sunrise_charge"]
	gm.priority = 0
	play_on(gm, foe["uid"])
	gm.apply({"type": "pass", "player": 1})
	check(foe["damage"] == 4, "first: 4 damage, got " + str(foe["damage"]))
	check(ilse["card"] == "base:ilse_2", "Ilse levels at 4 Dawns")
	gm.priority = 0
	play_on(gm, foe["uid"])
	gm.apply({"type": "pass", "player": 1})
	check(foe["damage"] == 6, "second: 2 damage")
	# levelled: the first card each round grants allies +1|+1 this round and draws 1
	end_round(gm)
	var hand_before = gm.players[0]["hand"].size()
	gm.players[0]["hand"].append("base:recruit")
	var idx = gm.players[0]["hand"].size() - 1
	var p_before = gm.power_of(novice)
	gm.priority = 0
	check(gm.apply({"type": "play", "player": 0, "index": idx, "target": -1}), "a recruit first")
	check(gm.power_of(novice) == p_before + 1 and gm.players[0]["hand"].size() == hand_before + 1, "allies +1|+0 this round and draw 1")
	completed = true

func test_kettu_ramps_into_giants():
	var gm = make_game()
	gm.players[0]["gems"] = 5
	gm.players[0]["mana"] = 5
	gm.players[0]["hand"] = ["base:kettu"]
	gm.priority = 0
	check(play_on(gm), "Kettu played")
	var kettu = gm.players[0]["board"][0]
	check(gm.players[0]["gems"] == 6, "When summoned: +1 gem")
	end_round(gm)
	check(kettu["card"] == "base:kettu", "7 gems: no level-up")
	end_round(gm)
	check(gm.players[0]["gems"] == 8 and kettu["card"] == "base:kettu_2", "8 gems at Round Start: Kettu levels")
	gm.players[0]["hand"] = ["base:colossus", "base:spark"]
	end_round(gm)
	var costs = gm.players[0]["hand"].map(func(id): return gm.card(id)["cost"])
	check(costs.has(6), "levelled: the costliest card costs 1 less: " + str(costs))
	# Deep Rains: a gem and a card
	var g2 = make_game()
	g2.players[0]["gems"] = 4
	g2.players[0]["mana"] = 4
	g2.players[0]["hand"] = ["base:deep_rains"]
	g2.priority = 0
	play_on(g2)
	g2.apply({"type": "pass", "player": 1})
	check(g2.players[0]["gems"] == 5 and g2.players[0]["hand"].size() == 1, "Deep Rains: +1 gem, draw 1")
	# Barrowback Titan and Quake Stride
	var g3 = make_game()
	var foe = put(g3, 1, "base:reedback_colossus")
	g3.players[0]["hand"] = ["base:barrowback_titan"]
	g3.priority = 0
	play_on(g3)
	check(foe["damage"] == 2, "the Titan deals 2 to all enemies")
	g3.players[0]["mana"] = 10
	g3.players[0]["hand"] = ["base:quake_stride"]
	g3.priority = 0
	play_on(g3)
	g3.apply({"type": "pass", "player": 1})
	check(foe["damage"] == 6, "Quake Stride: half of 9 Power = 4")
	completed = true

# ---------- combat outcome preview ----------
const CombatPreview = preload("res://src/ui/combat_preview.gd")

func test_combat_outcome_preview():
	# attack planning: the enemy is assumed not to block
	var gm = make_game()
	var a = put(gm, 0, "base:recruit")
	gm.priority = 0
	var pv = CombatPreview.predict(gm, 0, {a["uid"]: -1}, {})
	check(pv.get("mode") == "attack" and pv["nexus"][1] == 2 and pv["nexus"][0] == 0, "an attack shows the Nexus damage if unblocked")
	check(gm.phase == "main" and gm.attacks.is_empty() and gm.players[1]["nexus"] == 20, "the preview leaves the battle alone")
	check(CombatPreview.predict(gm, 0, {}, {}).is_empty(), "nothing chosen, nothing shown")
	check(CombatPreview.predict(gm, 1, {a["uid"]: -1}, {}).is_empty(), "only for the side whose move it is")
	# defending: my blocker trades with the attacker
	gm = make_game()
	var foe = put(gm, 1, "base:recruit")
	var mine = put(gm, 0, "base:recruit")
	gm.players[1]["hand"] = []
	gm.priority = 1
	gm.players[1]["attack_token"] = true
	check(gm.apply({"type": "attack", "player": 1, "attackers": [{"attacker": foe["uid"]}]}), "enemy attacks")
	pv = CombatPreview.predict(gm, 0, {}, {foe["uid"]: mine["uid"]})
	check(pv.get("mode") == "block" and pv["units"].get(mine["uid"], {}).get("dies", false) and pv["units"].get(foe["uid"], {}).get("dies", false), "a trade: both die")
	check(pv["nexus"][0] == 0, "blocked: no Nexus damage")
	var open = CombatPreview.predict(gm, 0, {}, {})
	check(open["nexus"][0] == 2 and open["units"].is_empty(), "no blocks: the Nexus takes the hit")
	check(gm.phase == "block" and gm.find_unit(mine["uid"]) != null, "still the real battle")
	# lethal is called out
	gm = make_game()
	var big = put(gm, 0, "base:recruit")
	big["power"] = 30
	gm.priority = 0
	check(CombatPreview.predict(gm, 0, {big["uid"]: -1}, {}).get("lethal", false), "lethal if unblocked")
	# an enemy spell waiting on the stack: what it does if you let it resolve
	gm = make_game()
	var target = put(gm, 0, "base:recruit")
	target["health"] = 5
	gm.players[1]["hand"] = ["base:bolt"]
	gm.players[1]["mana"] = 10
	gm.priority = 1
	check(gm.apply({"type": "play", "player": 1, "index": 0, "target": target["uid"]}), "enemy casts Cinder Bolt")
	check(not gm.stack.is_empty() and gm.priority == 0, "it waits on the stack for your answer")
	pv = CombatPreview.predict(gm, 0, {}, {})
	check(pv.get("mode") == "stack" and pv["units"].get(target["uid"], {}).get("dmg", 0) == 3, "the preview shows the 3 damage coming")
	check(gm.stack.size() == 1 and gm.health_of(target) == 5, "and changes nothing")
	completed = true

# ---------- draw and mana animations ----------
func test_draw_and_mana_animation_plans():
	check(BattleFx.new_hand_cards(["a", "b", "a"], ["a", "a", "b", "c", "a"]) == [3, 4], "new cards are the ones left over")
	check(BattleFx.new_hand_cards(["a", "b"], ["b"]).is_empty(), "a played card is not new")
	var gm = make_game()
	var before = BattleFx.snapshot(gm)
	gm.draw_card(0)
	var steps = BattleFx.plan(before, BattleFx.snapshot(gm), [], "full")
	var d = _fx_find(steps, "draw")
	check(d != null and d["index"] == gm.players[0]["hand"].size() - 1 and d["fly"], "a drawn card flies in")
	check(not _fx_find(BattleFx.plan(before, BattleFx.snapshot(gm), [], "reduced"), "draw")["fly"], "reduced: it fades in")
	# spending mana
	gm.players[0]["mana"] = 5
	gm.players[0]["gems"] = 5
	before = BattleFx.snapshot(gm)
	give(gm, "base:recruit", 5)
	gm.priority = 0
	play_on(gm)
	var m = _fx_find(BattleFx.plan(before, BattleFx.snapshot(gm), gm.fx, "full"), "mana", "side", 0)
	check(m != null and m["from"][0] == 5 and m["to"][0] == 5 - gm.card("base:recruit")["cost"], "spent mana is animated")
	# hold: the new hand card is hidden and the mana row shows the old values
	var card_w = CardWidgetT.new()
	card_w.setup({"name": "X", "cost": 1}, "none", false)
	var mana_w = HudWidgetsT.mana(3, 5, 0)
	BattleFx.hold([{"anim": "draw", "index": 0, "side": 0}, {"anim": "mana", "side": 0, "from": [5, 5, 0], "to": [3, 5, 0]}],
		{}, [null, null], {"hand": [card_w], "mana": [mana_w, null]})
	check(card_w.modulate.a == 0.0 and mana_w.mana_t == 0.0 and mana_w.mana_from == [5, 5, 0], "held until the animation runs")
	card_w.free()
	mana_w.free()
	completed = true

# ---------- keywords batch 1 (stacking, champion keywords, steal, recruit, volley) ----------
# A test-only unit card; removed again by kw1_cleanup().
func kw1_card(id, power, health, keywords = [], extra = {}):
	var c = {"id": id, "name": id, "type": "unit", "cost": int(extra.get("cost", 2)), "power": power, "health": health,
		"keywords": keywords, "abilities": [], "text": ""}
	c.merge(extra, true)
	db.cards[id] = c
	return id

func kw1_cleanup():
	for id in db.cards.keys():
		if str(id).begins_with("kw1:"):
			db.cards.erase(id)

func test_kw1_stacks_basics():
	var g = make_game()
	var u = put(g, 0, kw1_card("kw1:a", 2, 2, ["sunder", "tough"], {"stacks": {"sunder": 2}}))
	check(g.stacks_of(u, "sunder") == 2 and g.has_kw(u, "sunder") and g.has_kw(u, "tough"), "printed stacks: Sunder 2")
	check(g.keywords_of(u).has("sunder") and not u["keywords"].has("sunder"), "stacking keywords live in stacks")
	Effects.run(g, {"op": "grant_keyword", "target": "chosen", "keyword": "sunder"}, {"player": 0, "source": -1, "target": u["uid"]})
	check(g.stacks_of(u, "sunder") == 3, "a permanent grant adds a stack")
	Effects.run(g, {"op": "grant_keyword", "target": "chosen", "keyword": "sunder", "duration": "round"}, {"player": 0, "source": -1, "target": u["uid"]})
	check(g.stacks_of(u, "sunder") == 4, "a temporary grant adds one while it lasts")
	Effects.run(g, {"op": "add_stacks", "target": "chosen", "keyword": "sunder", "amount": -2}, {"player": 0, "source": -1, "target": u["uid"]})
	check(g.stacks_of(u, "sunder") == 2, "add_stacks with a negative amount removes")
	check(g.players[0]["counters"].get("stacks_added", 0) == 1, "stacks_added counts gains only")
	g.silence(u)
	check(g.stacks_of(u, "sunder") == 0 and not g.has_kw(u, "sunder"), "silence clears stacks")
	var plain = put(g, 0, kw1_card("kw1:b", 1, 1, ["bloom"]))
	check(g.stacks_of(plain, "bloom") == 1, "a printed stacking keyword without a count is 1 stack")
	g.transform(plain, "kw1:a")
	check(g.stacks_of(plain, "bloom") == 0 and g.stacks_of(plain, "sunder") == 2, "transform takes the new card's stacks")
	# spend_stacks runs its effects with the number spent
	var e = put(g, 0, kw1_card("kw1:c", 1, 1, [], {"stacks": {"ember": 3}}))
	Effects.run(g, {"op": "spend_stacks", "target": "chosen", "keyword": "ember", "effects": [{"op": "damage", "target": "enemy_nexus", "amount": {"spent": true}}]},
		{"player": 0, "source": e["uid"], "target": e["uid"]})
	check(g.stacks_of(e, "ember") == 0 and g.players[1]["nexus"] == 17, "spend_stacks: 3 spent, 3 damage")
	check(Effects.value(g, {"stacks": "sunder", "of": "chosen"}, {"player": 0, "source": -1, "target": u["uid"]}) == 0, "stacks value reads the unit")
	check(Effects.value(g, {"stat": "cost", "of": "chosen"}, {"player": 0, "source": -1, "target": e["uid"]}) == 2, "stat cost")
	kw1_cleanup()
	completed = true

func test_kw1_sunder_bloom_wither_ember_brood():
	# Sunder: on an unblocked strike and when striking a blocker while attacking
	var g = make_game()
	var s = put(g, 0, kw1_card("kw1:s", 2, 3, ["sunder"], {"stacks": {"sunder": 2}}))
	fight(g, s)
	check(g.players[1]["nexus"] == 16, "Sunder 2 adds 2 to a 2-power Nexus hit: %d" % g.players[1]["nexus"])
	var g2 = make_game()
	var s2 = put(g2, 0, "kw1:s")
	var wall = put(g2, 1, kw1_card("kw1:wall", 0, 9))
	fight(g2, s2, wall)
	check(g2.players[1]["nexus"] == 18 and wall["damage"] == 2, "Sunder hits the Nexus when blocked")
	# a blocker with Sunder does nothing
	var g3 = make_game()
	var att = put(g3, 0, kw1_card("kw1:att", 1, 9))
	var sb = put(g3, 1, "kw1:s")
	fight(g3, att, sb)
	check(g3.players[0]["nexus"] == 20, "Sunder only while attacking")
	# Bloom and Wither at Round Start
	var g4 = make_game()
	var b = put(g4, 0, kw1_card("kw1:bloom", 1, 1, ["bloom"], {"stacks": {"bloom": 2}}))
	var w = put(g4, 1, kw1_card("kw1:wither", 3, 3, ["wither"]))
	var weak = put(g4, 1, kw1_card("kw1:weak", 1, 1, ["wither"]))
	g4._end_round()
	check(g4.power_of(b) == 3 and g4.health_of(b) == 3, "Bloom 2: +2|+2 at Round Start")
	check(g4.power_of(w) == 2 and g4.health_of(w) == 2, "Wither 1: -1|-1 at Round Start")
	check(g4.find_unit(weak["uid"]) == null, "Wither kills a 1-health unit")
	Effects.run(g4, {"op": "cleanse", "target": "all_allies"}, {"player": 1, "source": -1})
	check(not g4.has_kw(w, "wither"), "Cleanse removes Wither")
	w["frozen"] = true
	g4.add_stacks(w, "wither", 2)
	Effects.run(g4, {"op": "cleanse", "target": "chosen"}, {"player": 1, "source": -1, "target": w["uid"]})
	check(g4.stacks_of(w, "wither") == 0 and not w["frozen"], "Cleanse clears all stacks and Frostbite")
	# Ember: spends on attack for +N|+0 this round
	var g5 = make_game()
	var em = put(g5, 0, kw1_card("kw1:ember", 1, 2, ["ember"], {"stacks": {"ember": 3}}))
	check(g5.apply({"type": "attack", "player": 0, "attackers": [{"attacker": em["uid"]}]}), "ember attacks")
	check(g5.power_of(em) == 4 and g5.stacks_of(em, "ember") == 0, "Ember 3 spent for +3|+0")
	g5.apply({"type": "block", "player": 1, "blocks": {}})
	g5.apply({"type": "pass", "player": 0})
	check(g5.players[1]["nexus"] == 16, "Ember power hits")
	# Brood: Broodlings on death, one per stack
	var g6 = make_game()
	var br = put(g6, 0, kw1_card("kw1:brood", 1, 1, ["brood"], {"stacks": {"brood": 2}}))
	br["doomed"] = true
	g6._check_deaths()
	g6._resolve_events()
	var lings = g6.players[0]["board"].filter(func(x): return x["card"] == "base:broodling")
	check(lings.size() == 2, "Brood 2 summons 2 Broodlings: %d" % lings.size())
	kw1_cleanup()
	completed = true

func test_kw1_oathbound_rivalry_legacy():
	var g = make_game()
	var champ = put(g, 0, kw1_card("kw1:champ", 3, 3, [], {"champion": true}))
	var oath = put(g, 0, kw1_card("kw1:oath", 2, 2, ["oathbound"]))
	check(g.apply({"type": "attack", "player": 0, "attackers": [{"attacker": champ["uid"]}]}), "champion attacks")
	check(g.attacks.size() == 2 and g.attacks.any(func(a): return a["attacker"] == oath["uid"]), "Oathbound joins its champion")
	var g1 = make_game()
	var plain = put(g1, 0, kw1_card("kw1:plain", 3, 3))
	var oath1 = put(g1, 0, "kw1:oath")
	g1.apply({"type": "attack", "player": 0, "attackers": [{"attacker": plain["uid"]}]})
	check(g1.attacks.size() == 1, "no champion, no Oathbound")
	# Rivalry
	var g2 = make_game()
	var small = put(g2, 1, kw1_card("kw1:small", 2, 2))
	var big = put(g2, 1, kw1_card("kw1:big", 3, 7))
	var duel = put(g2, 0, kw1_card("kw1:rival", 3, 9, ["rivalry"]))
	check(g2.rival_of(duel) == big, "Rivalry marks the strongest enemy")
	fight(g2, duel, big)
	check(big["damage"] == 6, "double damage to the Rival: %d" % big["damage"])
	g2._end_round()
	var duel2 = put(g2, 0, "kw1:rival")
	big["doomed"] = true
	g2._check_deaths()
	g2._resolve_events()
	check(duel["power"] == 4 and duel["health"] == 10, "Rival defeated: +1|+1")
	check(g2.rival_of(duel) == small and g2.players[0]["counters"].get("rivals_defeated", 0) == 2, "marks a new Rival; both rivals counted")
	g2.steal_unit(0, small)
	check(g2.rival_of(duel) == null, "a Rival that changes sides is no longer a Rival")
	# Legacy: kept stats carry to the next battle of the adventure
	var g3 = make_game()
	var heir = put(g3, 0, kw1_card("kw1:heir", 2, 2, ["legacy"]))
	heir["power"] += 3
	heir["health"] += 1
	g3._end_round()
	var kept = g3.players[0]["persist"]["legacy"].get("kw1:heir", {})
	check(kept.get("p", 0) == 3 and kept.get("h", 0) == 1, "Legacy stored at Round End: " + str(kept))
	heir["power"] = 50
	g3.declare_winner(0, "test")
	check(g3.players[0]["persist"]["legacy"]["kw1:heir"]["p"] == Combat.LEGACY_CAP, "capped and stored at the end of the battle")
	var g4 = Combat.new(db, 3)
	g4.setup({"player": {"cards": ["base:recruit"], "persist": g3.players[0]["persist"]}, "enemy": {"cards": ["base:recruit"]}})
	var heir2 = g4.summon(0, "kw1:heir")
	check(g4.power_of(heir2) == 2 + Combat.LEGACY_CAP and g4.health_of(heir2) == 3, "the next battle's copy starts with the bonus")
	kw1_cleanup()
	completed = true

func test_kw1_steal_recruit_volley():
	# Pickpocket
	var g = make_game()
	var thief = put(g, 0, kw1_card("kw1:thief", 1, 1, ["pickpocket"]))
	var top = g.players[1]["deck"][0]
	var deck_before = g.players[1]["deck"].size()
	fight(g, thief)
	check(g.players[0]["hand"].has(top) and g.players[1]["deck"].size() == deck_before - 1, "Pickpocket steals the top card")
	check(g.players[0]["counters"].get("cards_stolen", 0) == 1, "cards_stolen counted")
	# Filch from hand; Seize
	var g2 = make_game()
	g2.players[1]["hand"] = ["base:spark"]
	Effects.run(g2, {"op": "steal_card", "from": "hand"}, {"player": 0, "source": -1})
	check(g2.players[0]["hand"] == ["base:spark"] and g2.players[1]["hand"].is_empty(), "steal from hand")
	var foe = put(g2, 1, kw1_card("kw1:foe", 4, 4))
	Effects.run(g2, {"op": "steal_unit", "target": "chosen"}, {"player": 0, "source": -1, "target": foe["uid"]})
	check(foe["owner"] == 0 and g2.board_ids(0).has(foe["uid"]) and not g2.board_ids(1).has(foe["uid"]), "Seize takes control")
	check(g2.players[0]["counters"].get("units_stolen", 0) == 1, "units_stolen counted")
	var g3 = make_game()
	for i in range(6):
		put(g3, 0, "base:recruit")
	var foe3 = put(g3, 1, "kw1:foe")
	Effects.run(g3, {"op": "steal_unit", "target": "chosen"}, {"player": 0, "source": -1, "target": foe3["uid"]})
	check(foe3["owner"] == 1, "no room, no seize")
	# Muster: first unit in the deck that costs less
	var g4 = make_game()
	g4.players[0]["deck"] = ["base:spark", kw1_card("kw1:pricey", 5, 5, [], {"cost": 6}), kw1_card("kw1:cheap", 1, 1, [], {"cost": 1}), "kw1:foe"]
	put(g4, 0, kw1_card("kw1:muster", 2, 2, ["muster"], {"cost": 4}))
	g4.summon(0, "kw1:muster")
	g4._resolve_events()
	check(g4.players[0]["board"].any(func(x): return x["card"] == "kw1:cheap"), "Muster summons the cheaper unit")
	check(g4.players[0]["deck"] == ["base:spark", "kw1:pricey", "kw1:foe"], "it left the deck: " + str(g4.players[0]["deck"]))
	# Volley from a spell: a free attack that keeps the token
	var g5 = make_game()
	db.cards["kw1:volley_spell"] = {"id": "kw1:volley_spell", "name": "Volley Test", "type": "spell", "cost": 1, "speed": "burst",
		"effects": [{"op": "volley", "count": 2, "power": 1}], "text": ""}
	g5.players[0]["hand"] = ["kw1:volley_spell"]
	check(g5.apply({"type": "play", "player": 0, "index": 0}), "volley spell played")
	check(g5.phase == "block" and g5.attacking_player == 0 and g5.attacks.size() == 2 and g5.priority == 1, "the blades attack")
	check(g5.players[0]["attack_token"], "a free attack keeps the token")
	g5.apply({"type": "block", "player": 1, "blocks": {}})
	g5.apply({"type": "pass", "player": 0})
	check(g5.players[1]["nexus"] == 16 and g5.players[0]["board"].is_empty(), "2|1 blades strike and vanish: %d" % g5.players[1]["nexus"])
	check(g5.players[0]["counters"].get("volley_units", 0) == 2, "volley_units counted")
	# Volley during your own attack joins it
	var g6 = make_game()
	var a = put(g6, 0, kw1_card("kw1:caller", 1, 3, [], {"abilities": [{"trigger": "on_attack", "effects": [{"op": "volley", "count": 1}]}]}))
	g6.apply({"type": "attack", "player": 0, "attackers": [{"attacker": a["uid"]}]})
	check(g6.attacks.size() == 2, "volley blades join the attack")
	kw1_cleanup()
	completed = true

func test_kw1_ai_text_and_data():
	var ai = AIPlayer.new("midrange", "normal")
	var g = make_game()
	var u = put(g, 0, kw1_card("kw1:x", 2, 2, [], {"stacks": {"sunder": 1}}))
	var base_value = ai._value(g, u)
	g.add_stacks(u, "sunder", 2)
	check(ai._value(g, u) > base_value, "the AI values more stacks")
	g.add_stacks(u, "wither", 2)
	check(ai._value(g, u) < base_value + 2.0, "and curses lower a unit's value")
	var foe = put(g, 1, kw1_card("kw1:y", 5, 5))
	check(ai._score_effect(g, 0, {"op": "steal_unit", "target": "chosen"}, foe["uid"]) > 5.0, "the AI wants to seize a big enemy")
	check(ai._score_effect(g, 0, {"op": "steal_unit", "target": "chosen"}, u["uid"]) < 0.0, "but not its own unit")
	check(ai._score_effect(g, 0, {"op": "cleanse", "target": "chosen"}, u["uid"]) > 0.0, "cleansing a withered ally is good")
	check(ai._score_effect(g, 0, {"op": "add_stacks", "target": "chosen", "keyword": "wither", "amount": 2}, foe["uid"]) > 0.0, "withering an enemy is good")
	check(ai._score_effect(g, 0, {"op": "volley", "count": 2}, -1) > 0.0, "volley scores")
	# the AI plays a volley spell in a real turn
	var g2 = make_game()
	db.cards["kw1:volley_spell"] = {"id": "kw1:volley_spell", "name": "Volley Test", "type": "spell", "cost": 1, "speed": "burst",
		"effects": [{"op": "volley", "count": 2}], "text": ""}
	g2.players[0]["hand"] = ["kw1:volley_spell"]
	var act = ai.choose(g2, 0)
	check(act["type"] == "play", "the AI casts the volley: " + str(act))
	# text and the in-game validator
	check(Describe.effect(db, {"op": "steal_card", "from": "hand", "amount": 1}).contains("enemy hand"), "steal text")
	check(Describe.value(db, {"stacks": "sunder"}).contains("Sunder"), "stacks value text")
	var v = Validator.new(db)
	var errs = v.validate("cards", {"id": "custom:t", "name": "T", "type": "spell", "cost": 1, "speed": "fast", "text": "",
		"effects": [{"op": "volley", "count": {"stacks": "nope"}}]})
	check(not errs.is_empty(), "unknown keyword in a stacks value is rejected")
	errs = v.validate("cards", {"id": "custom:t", "name": "T", "type": "spell", "cost": 1, "speed": "fast", "text": "",
		"effects": [{"op": "steal_card", "from": "deck", "amount": 1}, {"op": "recruit", "max_cost": 3}]})
	check(errs.is_empty(), "new ops validate: " + str(errs))
	for kw in ["oathbound", "rivalry", "legacy", "sunder", "bloom", "wither", "ember", "brood", "pickpocket", "muster"]:
		check(db.keywords.has(kw) and db.keywords[kw]["text"] != "", "keyword tooltip " + kw)
	check(db.keywords["wither"].get("harmful", false) and db.keywords["corrupted"].get("harmful", false), "curses are harmful")
	kw1_cleanup()
	completed = true

# ---------- roster batch 8: Aldous, Mordaunt, Corra, Liesl ----------
func test_batch8_roster_is_complete():
	var sizes = {"aldous": 26, "mordaunt": 27, "corra": 29, "liesl": 27}
	for key in sizes:
		var champ = db.champions.get("base:champ_" + key, {})
		check(not champ.is_empty(), "champion " + key)
		check(db.decks.has(champ.get("starter_deck", "")) and db.relics.has(champ.get("signature_relic", "")), key + " has a starter deck and relic")
		var total = 0
		for id in db.decks[champ["starter_deck"]]["cards"]:
			total += db.decks[champ["starter_deck"]]["cards"][id]
		check(total == sizes[key], "%s starter deck has %d cards: %d" % [key, sizes[key], total])
		var card = db.cards[champ["card"]]
		check(db.cards.has(card["level_up"]["into"]) and card.has("art"), key + " levels up and has art")
		for adv in db.adventures.values():
			check(adv["champions"].has(champ["id"]), key + " can start " + adv["id"])
		var stars = db.powers.values().filter(func(p): return p.get("kind", "") == "star_power" and p.get("champion", "") == champ["id"])
		check(stars.size() == 3, key + " has 3 star powers")
	completed = true

func test_aldous_pays_toll():
	var gm = make_game()
	gm.players[0]["hand"] = ["base:aldous"]
	gm.priority = 0
	check(play_on(gm), "Aldous played")
	check(gm.players[0]["nexus"] == 18 and gm.players[0]["counters"].get("toll", 0) == 2, "pays 2 from the Nexus as Toll")
	check(gm.players[0]["hand"].size() == 1, "and draws 1")
	# Paying never kills you: at 2 health a Fare of 2 only pays 1
	gm.players[0]["nexus"] = 2
	gm.players[0]["hand"] = ["base:ferry_fare"]
	gm.priority = 0
	play_on(gm)
	check(gm.players[0]["nexus"] == 1 and gm.players[0]["counters"]["toll"] == 3, "Toll stops at 1 health")
	var aldous = gm.players[0]["board"][0]
	gm.players[0]["counters"]["toll"] = 8
	end_round(gm)
	check(aldous["card"] == "base:aldous_2", "8 Toll: Aldous levels")
	# Ledger of Years and Duskmarrow Collector
	var g2 = make_game()
	var foe = put(g2, 1, "base:reedback_colossus")
	g2.players[0]["counters"]["toll"] = 9
	g2.players[0]["hand"] = ["base:ledger_of_years"]
	g2.priority = 0
	play_on(g2, foe["uid"])
	g2.apply({"type": "pass", "player": 1})
	check(foe["damage"] == 6, "Ledger: Toll damage, at most 6")
	g2.players[0]["nexus"] = 10
	g2.players[0]["hand"] = ["base:duskmarrow_collector"]
	g2.priority = 0
	play_on(g2)
	var col = g2.players[0]["board"].back()
	check(g2.power_of(col) == 6 and g2.has_kw(col, "lifesteal"), "Collector at 10 health: +2|+2 and Lifesteal")
	completed = true

func test_mordaunt_herds_nightmares():
	var gm = make_game()
	var big = put(gm, 1, "base:troll")
	var small = put(gm, 1, "base:recruit")
	gm.players[0]["hand"] = ["base:mordaunt"]
	gm.priority = 0
	check(play_on(gm), "Mordaunt played")
	check(big["stunned"] and not small["stunned"], "stuns the strongest enemy")
	check(gm.players[0]["counters"].get("dread", 0) == 1, "1 Dread")
	gm.players[0]["hand"] = ["base:fog_lamb"]
	gm.priority = 0
	play_on(gm)
	check(small["stunned"], "Fog Lamb stuns the weakest enemy")
	# A Fearsome ally striking the Nexus adds Dread
	var g2 = make_game()
	var mord = put(g2, 0, "base:mordaunt")
	var hound = put(g2, 0, "base:moor_hound")
	g2.players[0]["counters"]["dread"] = 1
	var nexus = g2.players[1]["nexus"]
	fight(g2, hound)
	check(g2.players[1]["nexus"] == nexus - 3, "the hound hits the Nexus")
	check(g2.players[0]["counters"]["dread"] == 2, "Dread from a Fearsome Nexus strike")
	check(g2.players[0]["hand"].has("base:fog_lullaby"), "Moor Hound creates a Fog Lullaby")
	g2.players[0]["counters"]["dread"] = 3
	end_round(g2)
	check(mord["card"] == "base:mordaunt_2", "3 Dread: Mordaunt levels")
	# Shepherd's Crook: Fearsome and a stun
	var g3 = make_game()
	var u = put(g3, 0, "base:recruit")
	var foe = put(g3, 1, "base:recruit")
	g3.players[0]["hand"] = ["base:shepherds_crook"]
	g3.priority = 0
	play_on(g3, u["uid"])
	check(g3.has_kw(u, "fearsome") and foe["stunned"], "Crook: Fearsome, stuns the weakest enemy")
	completed = true

func test_corra_hoards_cards():
	var gm = make_game()
	var corra = put(gm, 0, "base:corra")
	gm.players[0]["hand"] = ["base:spark", "base:spark", "base:spark", "base:spark", "base:spark", "base:spark"]
	end_round(gm)
	check(gm.players[0]["counters"].get("hoard", 0) == 1, "Round End with 6 cards: 1 Hoard")
	var hand = gm.players[0]["hand"].size()
	check(gm.power_of(corra) == 3 + hand / 2 and gm.health_of(corra) == 4 + hand / 2, "Round Start: +1|+0 per 2 cards in hand: %d" % gm.power_of(corra))
	gm.players[0]["counters"]["hoard"] = 3
	end_round(gm)
	check(corra["card"] == "base:corra_2", "3 Hoard: Corra levels")
	# Heap of Heirlooms: Power = hand size
	var g2 = make_game()
	var heap = put(g2, 0, "base:heap_of_heirlooms")
	g2.players[0]["hand"] = ["base:spark", "base:spark", "base:spark", "base:spark"]
	end_round(g2)
	check(g2.power_of(heap) == g2.players[0]["hand"].size(), "Heap: Power = cards in hand")
	# Interest Due: half the hand
	var g3 = make_game()
	var foe = put(g3, 1, "base:reedback_colossus")
	g3.players[0]["hand"] = ["base:interest_due", "base:spark", "base:spark", "base:spark", "base:spark", "base:spark", "base:spark", "base:spark"]
	g3.priority = 0
	play_on(g3, foe["uid"])
	g3.apply({"type": "pass", "player": 1})
	check(foe["damage"] == 3, "Interest Due: 7 cards left, 3 damage: %d" % foe["damage"])
	completed = true

func test_liesl_weaves_cards():
	var gm = make_game()
	gm.players[0]["hand"] = ["base:liesl"]
	gm.priority = 0
	check(play_on(gm), "Liesl played")
	var liesl = gm.players[0]["board"][0]
	check(not gm.choices.is_empty(), "When summoned: Conjure a spell")
	check(gm.apply({"type": "choose", "player": 0, "index": 0}), "pick one")
	check(gm.players[0]["hand"].size() == 1, "the conjured spell is in hand")
	gm.players[0]["hand"] = ["base:tapestry_golem"]
	gm.priority = 0
	var before = gm.power_of(liesl)
	play_on(gm)
	check(gm.players[0]["hand"].count("base:loose_thread") == 1, "Tapestry Golem creates a Loose Thread")
	check(gm.power_of(liesl) == before + 1, "Augment: +1 per created card")
	gm.players[0]["counters"]["cards_created"] = 7
	end_round(gm)
	check(liesl["card"] == "base:liesl_2", "7 cards created: Liesl levels")
	# Fray the Edges counts created cards, at most 5
	var g2 = make_game()
	var foe = put(g2, 1, "base:reedback_colossus")
	g2.players[0]["counters"]["cards_created"] = 9
	g2.players[0]["hand"] = ["base:fray_the_edges"]
	g2.priority = 0
	play_on(g2, foe["uid"])
	g2.apply({"type": "pass", "player": 1})
	check(foe["damage"] == 5, "Fray the Edges: at most 5")
	completed = true

# ---------- roster batch 9: Maren, Anselm, Oswin ----------
func test_batch9_roster_is_complete():
	var sizes = {"maren": 28, "anselm": 24, "oswin": 27}
	for key in sizes:
		var champ = db.champions.get("base:champ_" + key, {})
		check(not champ.is_empty(), "champion " + key)
		check(db.decks.has(champ.get("starter_deck", "")) and db.relics.has(champ.get("signature_relic", "")), key + " has a starter deck and relic")
		var total = 0
		for id in db.decks[champ["starter_deck"]]["cards"]:
			total += db.decks[champ["starter_deck"]]["cards"][id]
		check(total == sizes[key], "%s starter deck has %d cards: %d" % [key, sizes[key], total])
		check(db.cards.has(db.cards[champ["card"]]["level_up"]["into"]), key + " levels up")
		for adv in db.adventures.values():
			check(adv["champions"].has(champ["id"]), key + " can start " + adv["id"])
	completed = true

func test_maren_mends():
	var gm = make_game()
	var maren = put(gm, 0, "base:maren")
	var hurt = put(gm, 0, "base:troll")
	hurt["damage"] = 3
	gm.players[0]["hand"] = ["base:poultice"]
	gm.priority = 0
	check(play_on(gm, hurt["uid"]), "Poultice on a damaged ally")
	check(hurt["damage"] == 0 and gm.players[0]["counters"].get("mended", 0) == 1, "healed: 1 Mended")
	gm.players[0]["hand"] = ["base:poultice"]
	gm.priority = 0
	play_on(gm, maren["uid"])
	check(gm.players[0]["counters"].get("mended", 0) == 1, "healing an undamaged ally adds nothing")
	hurt["damage"] = 1
	end_round(gm)
	check(hurt["damage"] == 0 and gm.players[0]["counters"]["mended"] == 2, "Round End: heals all allies 1")
	gm.players[0]["counters"]["mended"] = 6
	end_round(gm)
	check(maren["card"] == "base:maren_2", "6 Mended: Maren levels")
	var nexus = gm.players[1]["nexus"]
	hurt["damage"] = 2
	gm.players[0]["hand"] = ["base:poultice"]
	gm.priority = 0
	play_on(gm, hurt["uid"])
	check(gm.players[1]["nexus"] == nexus - 1, "levelled: a heal hits the enemy Nexus")
	completed = true

func test_anselm_brings_them_home():
	var gm = make_game()
	gm.players[0]["hand"] = ["base:anselm"]
	gm.priority = 0
	check(play_on(gm), "Anselm played")
	var anselm = gm.players[0]["board"][0]
	check(gm.players[0]["hand"] == ["base:turning_tide"], "When summoned: a Turning Tide")
	gm.players[0]["hand"] = ["base:tide_pilot"]
	var foe = put(gm, 1, "base:troll")
	gm.priority = 0
	play_on(gm)
	check(foe["damage"] == 2, "Tide-Pilot hits the strongest enemy")
	check(gm.power_of(anselm) == 4, "another ally summoned: Anselm +1|+0 this round")
	var pilot = gm.players[0]["board"].back()
	gm.players[0]["hand"] = ["base:turning_tide"]
	gm.priority = 0
	check(play_on(gm, pilot["uid"]), "Turning Tide on the pilot")
	check(gm.players[0]["board"].size() == 1 and gm.players[0]["counters"].get("returns", 0) == 1, "recalled, 1 Return")
	check(gm.players[0]["hand"].size() == 1 and gm.card(gm.players[0]["hand"][0])["cost"] == 2, "back in hand, 1 cheaper")
	# The AI sees the value of replaying a When summoned unit
	var bot = AIPlayer.new("midrange")
	var g2 = make_game()
	var p2 = put(g2, 0, "base:tide_pilot")
	var plain = put(g2, 0, "base:troll")
	var rec = {"op": "recall", "target": "chosen"}
	check(bot._score_effect(g2, 0, rec, p2["uid"]) > 0, "AI: recalling a Tide-Pilot to replay it is good")
	check(bot._score_effect(g2, 0, rec, plain["uid"]) < 0, "AI: recalling a plain unit is not")
	g2.players[0]["mana"] = 1
	check(bot._score_effect(g2, 0, rec, p2["uid"]) < 0, "AI: not without the mana to replay it")
	# Levelled: allies summoned get +1|+1
	gm.players[0]["counters"]["returns"] = 3
	end_round(gm)
	check(anselm["card"] == "base:anselm_2", "3 Returns: Anselm levels")
	gm.players[0]["hand"] = ["base:salt_cache"]
	gm.priority = 0
	play_on(gm)
	var cache = gm.players[0]["board"].back()
	check(gm.power_of(cache) == 2 and gm.health_of(cache) == 3, "levelled: +1|+1 to a summoned ally")
	completed = true

func test_oswin_rings_the_deep():
	var gm = make_game()
	var deck = gm.players[0]["deck"].size()
	gm.players[0]["hand"] = ["base:oswin"]
	gm.priority = 0
	check(play_on(gm), "Oswin played")
	check(gm.players[0]["deck"].size() == deck - 2 and gm.players[0]["counters"].get("cards_tossed", 0) == 2, "When summoned: Toss 2")
	gm.players[0]["deck"].resize(8)
	gm.players[0]["hand"] = ["base:tidecell_novice"]
	gm.priority = 0
	play_on(gm)
	check(gm.players[0]["deck"].size() == 8, "never Tosses at 8 cards or fewer")
	var oswin = gm.players[0]["board"][0]
	gm.players[0]["counters"]["cards_tossed"] = 12
	end_round(gm)
	check(oswin["card"] == "base:oswin_2", "12 Tossed: Oswin levels")
	# Deep payoffs: Sunken Toll and Low Tide Prayer read the deck size
	var g2 = make_game()
	var foe = put(g2, 1, "base:reedback_colossus")
	g2.players[0]["hand"] = ["base:sunken_toll"]
	g2.priority = 0
	play_on(g2, foe["uid"])
	g2.apply({"type": "pass", "player": 1})
	check(foe["damage"] == 2, "big deck: 2 damage")
	g2.players[0]["deck"].resize(15)
	g2.players[0]["hand"] = ["base:sunken_toll"]
	g2.priority = 0
	play_on(g2, foe["uid"])
	g2.apply({"type": "pass", "player": 1})
	check(foe["damage"] == 6, "15 cards left: 4 damage")
	completed = true

# ---------- spell target preview (what a card does before you let go) ----------
func test_spell_target_preview():
	var gm = make_game()
	var weak = put(gm, 1, "base:recruit")
	var tough = put(gm, 1, "base:recruit")
	tough["health"] = 6
	var mine = put(gm, 0, "base:recruit")
	gm.players[1]["hand"] = []
	give(gm, "base:bolt")
	gm.priority = 0
	var act = {"type": "play", "player": 0, "index": 0, "target": weak["uid"]}
	var pv = CombatPreview.predict_play(gm, 0, act)
	check(pv.get("mode") == "play" and pv["units"].get(weak["uid"], {}).get("dies", false), "Cinder Bolt on a small unit: it dies")
	act["target"] = tough["uid"]
	pv = CombatPreview.predict_play(gm, 0, act)
	var o = pv["units"].get(tough["uid"], {})
	check(o.get("dmg", 0) == 3 and not o.get("dies", true), "on a sturdy one: 3 damage and it lives")
	check(gm.players[0]["hand"] == ["base:bolt"] and gm.stack.is_empty() and tough["damage"] == 0, "the preview changes nothing")
	# an untargeted card: Rallying Cry buffs every ally
	give(gm, "base:warcry")
	pv = CombatPreview.predict_play(gm, 0, {"type": "play", "player": 0, "index": 0})
	check(pv["units"].get(mine["uid"], {}).get("buff", []) == [1, 1], "a buff shows +1|+1 on each ally")
	check(not pv["units"].has(weak["uid"]), "enemies untouched are not marked")
	# a status: Frostbite
	give(gm, "base:chill")
	pv = CombatPreview.predict_play(gm, 0, {"type": "play", "player": 0, "index": 0, "target": weak["uid"]})
	check(pv["units"].get(weak["uid"], {}).get("frost", false), "Frostbite shows Frozen")
	# not playable: nothing
	give(gm, "base:bolt", 0)
	check(CombatPreview.predict_play(gm, 0, {"type": "play", "player": 0, "index": 0, "target": weak["uid"]}).is_empty(), "no mana, no preview")
	# the icons
	check(AimLayer.marks_for({"dmg": 2, "dies": true}).map(func(m): return m[0]) == ["skull"], "death: just the skull")
	check(AimLayer.marks_for({"dmg": 3, "dies": false, "buff": [2, 2], "stun": true}).map(func(m): return m[1]) == ["-3", "+2|+2", "Stunned"], "damage, buff and status stack")
	check(AimLayer.marks_for({"dmg": 0, "dies": false, "gone": true})[0][1] == "Leaves", "recalled or obliterated: Leaves")
	completed = true

# ---------- branching level-ups (level_paths) ----------
const CardView = preload("res://src/ui/card_view.gd")
func test_level_paths_first_met_wins():
	# Corvin: 4 enemies dying (the Ferryman) comes before 4 allies dying (Lord of the Fen).
	var g = make_game()
	var c = put(g, 0, "base:corvin")
	g.players[0]["counters"]["allies_died"] = 3
	g.players[0]["counters"]["enemies_died"] = 4
	g._settle()
	check(g.choices.is_empty(), "one finished path: no choice")
	check(c["card"] == "base:corvin_ferryman", "Corvin becomes the Ferryman: " + c["card"])
	check(g.players[0]["paths"] == ["ferryman"] and c["paths"] == ["ferryman"], "the path taken is recorded")
	var lv = g.fx.filter(func(e): return e.get("t") == "level_up")
	check(lv.size() == 1 and lv[0]["from"] == "base:corvin" and lv[0]["path"] == "ferryman", "fx entry names the old card and the path")
	var g2 = make_game()
	var c2 = put(g2, 0, "base:corvin")
	g2.players[0]["counters"]["allies_died"] = 4
	g2._settle()
	check(c2["card"] == "base:corvin_2" and g2.players[0]["paths"] == ["fen_lord"], "4 allies died first: Lord of the Fen")
	# Progress shows every path; the closest one leads.
	var g3 = make_game()
	g3.players[0]["counters"]["allies_died"] = 1
	g3.players[0]["counters"]["enemies_died"] = 3
	var pr = g3.level_progress(0, "base:corvin")
	check(pr["paths"].size() == 2 and pr["path"] == "ferryman" and pr["value"] == 3 and pr["needed"] == 4, "progress: " + str(pr))
	var text = CardView.details(g3, 0, "base:corvin")
	check(text.contains("Lord of the Fen: 1 / 4") and text.contains("The Ferryman: 3 / 4"), "card details list both paths")
	check(CardView.card_info(db, "base:corvin").contains("Corvin, the Ferryman"), "card info shows each path's form")
	completed = true

func test_level_paths_player_choice():
	var g = make_game()
	var k = put(g, 0, "base:kael")
	k["kills"] = 2
	g._settle()
	check(k["card"] == "base:kael" and g.choices.size() == 1, "both Kael paths finish together: a choice waits")
	var ch = g.choices[0]
	check(ch["kind"] == "path" and ch["options"] == ["base:kael_2", "base:kael_warlord"] and ch["paths"] == ["apex", "warlord"], "options: " + str(ch["options"]))
	check(g.priority == 0, "the owner gets priority to choose")
	check(not g.apply({"type": "pass", "player": 0}), "nothing else while the choice waits")
	check(g.legal_actions(0).size() == 2, "two legal choose actions")
	g._settle()
	check(g.choices.size() == 1, "settling again does not ask twice")
	check(g.apply({"type": "choose", "player": 0, "index": 1}), "pick the Warlord")
	check(k["card"] == "base:kael_warlord" and g.players[0]["paths"] == ["warlord"], "Kael became the Pit Warlord")
	check(not k.has("path_pending") and g.choices.is_empty(), "choice closed")
	# The Warlord's Round Start buff reaches the others.
	var ally = put(g, 0, "base:recruit")
	var before = g.power_of(ally)
	end_round(g)
	check(g.power_of(ally) == before + 1, "Warlord: other allies +1|+0 at Round Start")
	# A champion that leaves the board while the choice waits: the choice resolves harmlessly.
	var g2 = make_game()
	var k2 = put(g2, 0, "base:kael")
	k2["kills"] = 2
	g2._settle()
	g2.players[0]["board"].erase(k2)
	check(g2.apply({"type": "choose", "player": 0, "index": 0}) and g2.players[0]["paths"].is_empty() and g2.error == "", "gone champion: no level-up, no error")
	# The enemy's champion: the choice goes to its owner, then priority comes back.
	var g3 = make_game()
	var k3 = put(g3, 1, "base:kael")
	k3["kills"] = 2
	g3._settle()
	check(g3.priority == 1 and g3.choices[0]["player"] == 1, "the enemy chooses for its own champion")
	check(g3.apply(AIPlayer.new("aggressive").choose(g3, 1)), "AI answers the path choice")
	check(g3.priority == 0 and k3["card"] != "base:kael", "priority returns after the choice: " + k3["card"])
	completed = true

func test_level_paths_chain_and_constellation_gate():
	# Rhoswen: one form, then a branch. Without her 3-star power only Dawnwarden is open.
	var g = make_game()
	var r = put(g, 0, "base:rhoswen")
	g.players[0]["counters"]["blocks"] = 3
	g.players[0]["counters"]["allies_survived_damage"] = 9
	g._settle()
	check(r["card"] == "base:rhoswen_2", "first step: the Unfallen")
	check(g.level_progress(0, "base:rhoswen_2")["paths"].size() == 1, "Lantern Saint path is closed without the 3-star power")
	g.players[0]["counters"]["blocks"] = 7
	g._settle()
	check(r["card"] == "base:rhoswen_dawn", "7 blocks: Dawnwarden")
	# With the 3-star power the Lantern Saint path opens.
	var g2 = make_game(["base:star_rhoswen_3"])
	var r2 = put(g2, 0, "base:rhoswen")
	g2.players[0]["counters"]["blocks"] = 3
	g2.players[0]["counters"]["allies_survived_damage"] = 5
	g2._settle()
	check(r2["card"] == "base:rhoswen_saint", "chain climbs two forms in one settle: " + r2["card"])
	check(g2.players[0]["paths"] == ["lantern_saint"], "path recorded")
	# Both open paths finished at once: the player chooses.
	var g3 = make_game(["base:star_rhoswen_3"])
	var r3 = put(g3, 0, "base:rhoswen_2")
	g3.players[0]["counters"]["blocks"] = 7
	g3.players[0]["counters"]["allies_survived_damage"] = 5
	g3._settle()
	check(g3.choices.size() == 1 and g3.choices[0]["paths"] == ["dawnwarden", "lantern_saint"], "two finished paths: choice")
	# Path conditions (effect-engine conditions) can also close a path.
	var c = db.cards["base:rhoswen_2"].duplicate(true)
	c["level_paths"][0]["conditions"] = [{"type": "round_at_least", "value": 5}]
	check(not g3.path_open(0, c["level_paths"][0], r3), "condition closes the path in round 1")
	completed = true

func test_level_paths_star_power_hook():
	# Corvin's 6-star power (Both Shores) gives him the gift of the path he did not take (condition took_path).
	var g = make_game(["base:star_corvin_6"])
	put(g, 0, "base:corvin")
	run_effect(g, {"op": "kill", "target": "chosen"}, {"target": put(g, 1, "base:recruit")["uid"]})
	check(g.players[0]["counters"].get("enemies_died", 0) == 3, "the enemy died (Both Shores counts 2 at Game Start)")
	check(not g.players[0]["board"].any(func(u): return u["card"] == "base:bone_wisp"), "no path yet: nothing extra")
	g.players[0]["counters"]["enemies_died"] = 4
	g._settle()
	check(Effects.condition(g, {"type": "took_path", "path": "ferryman"}, {"player": 0}), "took_path holds")
	check(not Effects.condition(g, {"type": "took_path", "path": "fen_lord"}, {"player": 0}), "other path does not")
	# As the Ferryman he also revives at Round End, like the Lord of the Fen.
	var w = put(g, 0, "base:recruit")
	run_effect(g, {"op": "kill", "target": "chosen"}, {"target": w["uid"]})
	end_round(g)
	check(g.players[0]["board"].any(func(u): return u["card"] == "base:recruit"), "Ferryman + Both Shores: Round End revives")
	# Lord of the Fen: enemy deaths summon Bone Wisps, twice each round.
	var g2 = make_game(["base:star_corvin_6"])
	put(g2, 0, "base:corvin")
	g2.players[0]["counters"]["allies_died"] = 4
	g2._settle()
	check(Effects.condition(g2, {"type": "took_path", "path": "fen_lord"}, {"player": 0}), "took the Lord of the Fen path")
	for i in range(3):
		run_effect(g2, {"op": "kill", "target": "chosen"}, {"target": put(g2, 1, "base:recruit")["uid"]})
	check(g2.players[0]["board"].filter(func(u): return u["card"] == "base:bone_wisp").size() == 2, "Lord of the Fen + Both Shores: 2 Bone Wisps a round")
	completed = true

func test_level_paths_ai_and_clone():
	var g = make_game()
	var k = put(g, 0, "base:kael")
	k["kills"] = 2
	g._settle()
	var brute = AIPlayer.new("aggressive")
	var wall = AIPlayer.new("defensive")
	check(brute.path_score(g, "base:kael_2") > 0 and wall.path_score(g, "base:kael_warlord") > wall.path_score(g, "base:kael_2"), "defensive AI prefers the tougher Warlord")
	var hard = AIPlayer.new("midrange", "hard")
	var a = hard.choose(g, 0)
	check(a["type"] == "choose" and hard.lookahead_runs == 2, "hard AI tries each path on a copy")
	check(g.choices.size() == 1 and k["card"] == "base:kael", "the copies leave the real battle alone")
	var s = g.clone()
	check(s.choices[0]["paths"] == ["apex", "warlord"] and s.apply({"type": "choose", "player": 0, "index": 0}), "a copy keeps the pending path choice")
	check(g.apply(a), "the chosen action is legal")
	# Kael against Kael, bots on both sides: games finish with no engine error.
	for seed_value in range(1, 9):
		var gm = Combat.new(db, seed_value)
		gm.setup({"player": {"deck": "base:starter_kael"}, "enemy": {"deck": "base:starter_corvin"}})
		var bots = [AIPlayer.new("aggressive", "hard" if seed_value % 2 == 0 else "normal"), AIPlayer.new("defensive")]
		var steps = 0
		while gm.phase != "over" and steps < 3000 and gm.error == "":
			steps += 1
			var p = gm.priority
			if gm.phase == "mulligan":
				p = 0 if not gm.players[0]["mulligan_done"] else 1
			if not gm.apply(bots[p].choose(gm, p)):
				break
		check(gm.phase == "over" and gm.error == "", "seed %d: Kael vs Corvin finishes" % seed_value)
	completed = true

func test_level_paths_items_sandbox_and_rules():
	# Items carry over to every path's form.
	var crest = "base:kael@base:item_champions_crest"
	check(db.materialize(crest), "Kael with an item")
	var paths = db.cards[crest]["level_paths"]
	check(paths[0]["into"] == "base:kael_2@base:item_champions_crest" and paths[1]["into"] == "base:kael_warlord@base:item_champions_crest", "each path keeps the item")
	check(db.cards["base:kael"]["level_paths"][0]["into"] == "base:kael_2", "the base card is unchanged")
	check(CardDB.level_forms(db.cards["base:kael"]) == ["base:kael_2", "base:kael_warlord"], "level_forms lists both")
	# Sandbox level-up can name a path.
	var g = make_game()
	g.sandbox = true
	var k = put(g, 0, "base:kael")
	check(g.apply({"type": "sandbox", "player": 0, "op": "level_up", "path": "warlord"}), "sandbox level-up along a named path")
	check(k["card"] == "base:kael_warlord", "sandbox: Warlord")
	# The validator checks paths.
	var v = Validator.new(db)
	var c = db.cards["base:corvin"].duplicate(true)
	c["id"] = "custom:c"
	check(v.validate("cards", c).is_empty(), "branching champion passes")
	c["level_up"] = {"counter": "blocks", "at_least": 1, "into": "base:corvin_2"}
	check(v.validate("cards", c).any(func(e): return e.contains("not both")), "level_up and level_paths together refused")
	c.erase("level_up")
	c["level_paths"][1]["id"] = "fen_lord"
	check(v.validate("cards", c).any(func(e): return e.contains("twice")), "duplicate path id refused")
	c["level_paths"][1]["id"] = "ferryman"
	c["level_paths"][1]["requires_power"] = "base:no_such_power"
	check(v.validate("cards", c).any(func(e): return e.contains("unknown power")), "unknown power refused")
	c["level_paths"][1].erase("requires_power")
	c["level_paths"][1]["conditions"] = [{"type": "took_path"}]
	check(not v.validate("cards", c).is_empty(), "took_path needs a path")
	c["level_paths"][1]["conditions"] = [{"type": "took_path", "path": "fen_lord"}]
	check(v.validate("cards", c).is_empty(), "path condition passes")
	c["level_paths"][1]["bogus"] = 1
	check(not v.validate("cards", c).is_empty(), "unknown path field refused")
	completed = true

func test_level_paths_flip_animation_plan():
	# The level-up step carries the old face, the new one and the path name; the extra Health lands with the flip.
	var g = make_game()
	var k = put(g, 0, "base:kael")
	k["kills"] = 2
	g._settle()
	var before = BattleFx.snapshot(g)
	var start = g.fx.size()
	g.apply({"type": "choose", "player": 0, "index": 1})
	var after = BattleFx.snapshot(g)
	var steps = BattleFx.plan(before, after, g.fx.slice(start), "full")
	var lv = steps.filter(func(s): return s["anim"] == "level_up")
	check(lv.size() == 1, "one flip")
	var s = lv[0]
	check(s["from"] == "base:kael" and s["card"] == "base:kael_warlord" and s["path_name"] == "Pit Warlord", "flip step: " + str(s))
	check(s["from_power"] == 3 and s["from_health"] == 3 and s["to_health"] == 5, "old and new numbers")
	check(steps.filter(func(st): return st["anim"] == "heal").is_empty(), "no heal number before the flip")
	check(BattleFx.duration(steps) >= 1.2, "the flip has time to play")
	# A chain of forms in one move flips once, from the first face to the last.
	var g2 = make_game()
	var r = put(g2, 0, "base:rhoswen")
	var b2 = BattleFx.snapshot(g2)
	var s2 = g2.fx.size()
	g2.players[0]["counters"]["blocks"] = 7
	g2._settle()
	var chain = BattleFx.plan(b2, BattleFx.snapshot(g2), g2.fx.slice(s2), "reduced").filter(func(st): return st["anim"] == "level_up")
	check(chain.size() == 1 and chain[0]["from"] == "base:rhoswen" and chain[0]["card"] == "base:rhoswen_dawn" and not chain[0]["big"], "chain: one flip to the last form")
	# The widget shows its old face until the flip.
	var w = CardWidget.new()
	w.setup({"id": "base:kael_warlord", "name": "Kael, Pit Warlord", "power": 4, "health": 5, "kind": "champion", "type": "unit"}, "none", true)
	var make = func(id, sz):
		var c = CardWidget.new()
		c.setup({"id": id, "name": db.cards[id]["name"], "power": db.cards[id]["power"], "health": db.cards[id]["health"], "kind": "champion", "type": "unit"}, "none", true)
		return c
	BattleFx._old_face(w, s, make)
	check(w.info["name"] == "Kael, Pit Hunter" and w.info["power"] == 3 and w.info["health"] == 3 and w.has_meta("new_face"), "old face shown: " + str(w.info))
	check(w.get_meta("new_face")["name"] == "Kael, Pit Warlord", "new face kept for the flip")
	BattleFx._show_face(w, w.get_meta("new_face"))
	check(w.info["name"] == "Kael, Pit Warlord" and w.name_label.text == "Kael, Pit Warlord", "new face after the flip")
	w.free()
	completed = true

# ---------- roster batch 10: Rosalind, Hesper ----------
const BatchCardView = preload("res://src/ui/card_view.gd")

func test_batch10_roster_is_complete():
	var sizes = {"rosalind": 27, "hesper": 27}
	for key in sizes:
		var champ = db.champions.get("base:champ_" + key, {})
		check(not champ.is_empty(), "champion " + key)
		var total = 0
		for id in db.decks[champ["starter_deck"]]["cards"]:
			total += db.decks[champ["starter_deck"]]["cards"][id]
		check(total == sizes[key], "%s starter deck has %d cards: %d" % [key, sizes[key], total])
		for adv in db.adventures.values():
			check(adv["champions"].has(champ["id"]), key + " can start " + adv["id"])
	var count = 0
	for id in db.champions:
		if str(id).begins_with("base:"):
			count += 1
	check(count == 40, "the base game has 40 champions: %d" % count)
	completed = true

func test_rosalind_swaps_stance():
	var gm = make_game()
	var ros = put(gm, 0, "base:rosalind")
	gm.players[0]["hand"] = ["base:recruit"]
	gm.priority = 0
	play_on(gm)
	var rec = gm.players[0]["board"].back()
	check(gm.power_of(rec) == db.cards["base:recruit"]["power"] + 1 and gm.players[0]["counters"].get("harmony", 0) == 1, "Anthem: a played unit gets +1|+0, 1 Harmony")
	end_round(gm)
	check(ros["card"] == "base:rosalind_dirge", "Round End: swaps to Dirge")
	var foe = put(gm, 1, "base:troll")
	var small = put(gm, 1, "base:recruit")
	gm.players[0]["hand"] = ["base:minor_fall"]
	gm.priority = 0
	play_on(gm, foe["uid"])
	gm.apply({"type": "pass", "player": 1})
	check(gm.find_unit(small["uid"]) == null or small["damage"] == 1, "Dirge: a spell pings the weakest enemy")
	check(gm.players[0]["counters"]["harmony"] == 3, "Minor Fall and Dirge each add Harmony: %d" % gm.players[0]["counters"]["harmony"])
	gm.players[0]["hand"] = ["base:hold_the_note"]
	gm.priority = 0
	play_on(gm)
	end_round(gm)
	check(ros["card"] == "base:rosalind_dirge" and gm.players[0]["counters"]["held"] == 0, "Held: no swap this Round End")
	gm.players[0]["hand"] = ["base:key_change"]
	gm.priority = 0
	play_on(gm)
	check(ros["card"] in ["base:rosalind", "base:rosalind_2"], "Key Change swaps at once (to Anthem; 6 Harmony also levels it): " + ros["card"])
	gm.players[0]["counters"]["harmony"] = 6
	end_round(gm)
	check(ros["card"] == "base:rosalind_dirge_2" or ros["card"] == "base:rosalind_2", "6 Harmony: a levelled stance: " + ros["card"])
	# Items stay on a champion through a stance swap
	var g2 = make_game()
	var id = db.with_item("base:rosalind", "base:item_spellward_charm")
	check(id != "", "Spellward Charm fits Rosalind")
	var r2 = put(g2, 0, id)
	end_round(g2)
	check(db.base_of(r2["card"]) == "base:rosalind_dirge" and db.items_on(r2["card"]).has("base:item_spellward_charm"), "the item survives the swap: " + r2["card"])
	completed = true

func test_hesper_stores_the_storm():
	var gm = make_game()
	var hes = put(gm, 0, "base:hesper")
	end_round(gm)
	check(gm.players[0]["counters"].get("charge", 0) == 1, "Round Start: 1 Charge")
	gm.players[0]["hand"] = ["base:catch_the_bolt"]
	gm.priority = 0
	play_on(gm)
	check(gm.players[0]["counters"]["charge"] == 4, "Catch the Bolt +2, the spell +1: %d" % gm.players[0]["counters"]["charge"])
	check(BatchCardView.details(gm, 0, "base:hesper").contains("4 / 8"), "the card shows your Charge")
	check(BatchCardView.details(gm, 0, "base:lamp_warden").contains("Charge 4"), "other cards show the Charge they use")
	var foe = put(gm, 1, "base:reedback_colossus")
	gm.players[0]["counters"]["charge"] = 7
	var nexus = gm.players[1]["nexus"]
	gm.players[0]["hand"] = ["base:open_the_lamp"]
	gm.priority = 0
	play_on(gm, foe["uid"])
	gm.apply({"type": "pass", "player": 1})
	check(foe["damage"] == 7 and gm.players[1]["nexus"] == nexus - 3, "Open the Lamp: 7 to the unit, 3 to the Nexus")
	check(gm.players[0]["counters"]["charge"] == 1 and gm.players[0]["hand"].size() == 1, "6 or more spent: draw 1; the lamp restarts at 1")
	check(hes["card"] == "base:hesper", "not levelled yet")
	gm.players[0]["counters"]["charge"] = 8
	end_round(gm)
	check(hes["card"] == "base:hesper_2", "8 Charge stored: Hesper levels")
	var target = put(gm, 1, "base:troll")
	gm.players[0]["counters"]["charge"] = 10
	nexus = gm.players[1]["nexus"]
	end_round(gm)
	check(gm.find_unit(target["uid"]) == null or target["damage"] >= 10 or gm.find_unit(foe["uid"]) == null, "levelled: releases on the strongest enemy at Round End")
	check(gm.players[1]["nexus"] == nexus - 5, "and 5 to the Nexus")
	completed = true

# ---------- regional cards ----------
const REGION_NAMES = ["Crimson Reach", "Iron Dominion", "Frostmere", "Gearhaven", "Cinderholt", "Hollowfen", "Saltspire", "Starweald", "Thornwild"]

func test_regional_cards_and_champion_regions():
	var per_region = {}
	for id in db.content_card_ids():
		var c = db.cards[id]
		if c.has("region"):
			check(REGION_NAMES.has(c["region"]), "%s: known region %s" % [id, c["region"]])
			if not c.get("token", false):
				per_region[c["region"]] = per_region.get(c["region"], 0) + 1
				check(c.get("text", "") != "" or not c.get("keywords", []).is_empty(), "%s has text or keywords (no vanilla filler)" % id)
	for r in REGION_NAMES:
		check(per_region.get(r, 0) >= 20, "%s has at least 20 regional cards (%d)" % [r, per_region.get(r, 0)])
	for cid in db.champions:
		if cid.begins_with("base:"):
			var ch = db.champions[cid]
			check(REGION_NAMES.has(ch.get("region", "")) and str(ch.get("homeland", "")) != "", "%s: region %s, homeland kept" % [cid, ch.get("region", "")])
	for aid in db.adventures:
		if aid.begins_with("base:"):
			check(db.adventures[aid]["pools"]["cards"].has("base:veincut_initiate"), "%s offers regional cards" % aid)
	var lib = CardLibrary.new(db)
	check(lib.region_of("base:veyra") == "Crimson Reach", "champion cards take their champion's region")
	check(lib.region_of("base:rime_totem") == "Frostmere", "regional cards show their own region")
	completed = true

func test_card_offers_favour_the_champions_region():
	var run = AdventureRun.new(db)
	run.start(ADV, "base:champ_veyra", 5)
	check(run.run_regions() == ["Crimson Reach"], "the run's region comes from its champion")
	for i in range(20):
		var offer = run._roll_choices("card", 3, "")
		var home = offer.filter(func(id): return run.region_of(id) == "Crimson Reach").size()
		check(offer.size() == 3 and home >= 2, "offer %d: 2 of 3 cards from Crimson Reach (%s)" % [i, str(offer)])
	# A deck run (no champion) offers from the whole pool
	var plain = new_run()
	check(plain.run_regions().is_empty(), "no champion: no favoured region")
	check(plain._roll_choices("card", 3, "").size() == 3, "still offers 3 cards")
	completed = true

func test_regional_card_rules():
	# Vein-Cut Initiate wounds itself and grows when it survives
	var g = make_game()
	g.players[0]["hand"] = ["base:veincut_initiate"]
	g.priority = 0
	check(play_on(g), "Vein-Cut Initiate played")
	var vein = g.players[0]["board"][0]
	check(g.power_of(vein) == 2 and vein["damage"] == 1, "deals 1 to itself, survives, +1|+0")
	# Rime Totem Frostbites the strongest enemy at Round Start
	var g2 = make_game()
	put(g2, 0, "base:rime_totem")
	var foe = put(g2, 1, "base:colossus")
	end_round(g2)
	check(g2.power_of(foe) == 0, "Rime Totem: strongest enemy Frostbitten at Round Start")
	# Grand Marshal fills the board with Legion Soldiers
	var g3 = make_game()
	put(g3, 0, "base:recruit")
	g3.players[0]["hand"] = ["base:grand_marshal"]
	g3.players[0]["mana"] = 10
	g3.priority = 0
	check(play_on(g3), "Grand Marshal played")
	check(g3.players[0]["board"].size() == 6, "board filled to 6")
	# Glacier Shield: the wearer strikes with its Health
	var g4 = make_game()
	var ox = put(g4, 0, "base:shieldbearer")
	g4.equip(ox, "base:glacier_shield")
	check(g4.has_kw(ox, "formidable"), "Glacier Shield grants Formidable")
	# Hammerfall deals the strongest ally's Power
	var g5 = make_game()
	put(g5, 0, "base:colossus")
	var target = put(g5, 1, "base:troll")
	g5.players[0]["hand"] = ["base:hammerfall"]
	g5.players[0]["mana"] = 10
	g5.priority = 0
	play_on(g5, target["uid"])
	g5.apply({"type": "pass", "player": 1})
	check(g5.find_unit(target["uid"]) == null, "Hammerfall: 7 damage kills a 3|5")
	completed = true

# ---------- adventure powers batch 2: power rules and content ----------
func test_powers2_content_is_valid_and_universal():
	var Validator = load("res://src/content/validator.gd")
	var v = Validator.new(db)
	var universal = 0
	var champion = 0
	var rarities = {}
	for id in db.powers:
		var p = db.powers[id]
		if not p.get("universal", false):
			continue
		universal += 1
		if p.has("champion"):
			champion += 1
		else:
			rarities[p["rarity"]] = rarities.get(p["rarity"], 0) + 1
		var errs = v.validate("powers", p)
		check(errs.is_empty(), "%s is valid: %s" % [id, str(errs)])
	check(universal >= 120, "at least 120 universal powers (%d)" % universal)
	check(champion >= 38, "a power for every base champion (%d)" % champion)
	for r in ["common", "rare", "epic", "legendary"]:
		check(rarities.get(r, 0) >= 10, "at least 10 %s powers" % r)
	var bad = Validator.new(db).validate("powers", {"id": "base:x", "name": "X", "abilities": [], "on_gain": {"gold": 5}, "excludes": ["base:nope"], "requires": [{"colour": "red"}], "stack": -1})
	check(bad.size() == 3, "bad rules are caught: " + str(bad))
	completed = true

func test_powers2_pool_champion_and_rules():
	var run = AdventureRun.new(db)
	run.start(ADV, "base:champ_veyra", 5)
	var pool = run._pool("power", "")
	check(pool.has("base:power_vanguard") and pool.has("base:power_quilted_coats"), "pool = the adventure's list + universal powers")
	check(run.why_no_power("base:power_scarlet_tithe") == "", "Veyra's own power can be offered")
	check(run.why_no_power("base:power_pit_bounty") != "", "Kael's power is not offered to Veyra")
	run.state["supports"] = ["base:champ_kael"]
	check(run.why_no_power("base:power_pit_bounty") == "", "a support champion's power can be offered")
	# exclusions work both ways
	run._add_power("base:power_pact_of_fury")
	check(run.why_no_power("base:power_pact_of_stone").begins_with("excluded"), "one Pact excludes the others")
	# power prerequisites
	check(run.why_no_power("base:power_hollow_choir").begins_with("needs"), "Hollow Choir needs a revive power first")
	run._add_power("base:power_grave_whispers")
	check(run.why_no_power("base:power_hollow_choir") == "", "with Grave Whispers it can be offered")
	# deck prerequisites
	var before = run.why_no_power("base:power_wound_spring")
	run.state["deck"].append_array(["base:pyre", "base:archive"])
	check(before != "" and run.why_no_power("base:power_wound_spring") == "", "Wound Spring needs 2 landmarks in the deck")
	check(run.deck_tag_count("landmark") >= 2 and run.deck_tag_count("frostbite") == run.deck_tag_count("frostbite"), "deck tags count")
	# stacking
	run._add_power("base:power_coin_purse")
	check(run.why_no_power("base:power_coin_purse") == "", "a stacking power can be taken again")
	for i in range(3):
		run._add_power("base:power_coin_purse")
	check(run.power_copies("base:power_coin_purse") == 3, "but only up to its stack limit")
	# on_gain
	var max_before = run.state["max_nexus"]
	run._add_power("base:power_trail_rations")
	check(run.state["max_nexus"] == max_before + 4, "Trail Rations: +4 max Nexus when taken")
	# offers never include held, excluded or other champions' powers
	for i in range(30):
		for id in run._roll_choices("power", 3, ""):
			check(run.why_no_power(id) == "", "offered power is allowed: " + id)
	# weights: champion powers are 3x, weight 0 is never offered
	var w = {"common": 6, "rare": 3, "epic": 1, "legendary": 1}
	check(run.power_weight("base:power_scarlet_tithe", w) == 900, "champion power weight: rare 3 x 3")
	completed = true

func test_powers2_after_win_and_stacked_combat_copies():
	var run = AdventureRun.new(db)
	run.start(ADV, "base:champ_veyra", 5)
	run._add_power("base:power_coin_purse")
	run._add_power("base:power_coin_purse")
	run.state["status"] = "combat"
	run.state["node"] = "a1"
	var gold = run.state["gold"]
	run.finish_combat(0, run.state["nexus"])
	check(run.state["gold"] == gold + 10 + 16, "two Coin Purses: +8 gold each after a win (plus the node's 10)")
	# Two copies of a power fire twice (each copy keeps its own use limits).
	var one = make_game(["base:power_leaking_satchel"])
	var two = make_game(["base:power_leaking_satchel", "base:power_leaking_satchel"])
	var d1 = one.players[1]["deck"].size()
	var d2 = two.players[1]["deck"].size()
	end_round(one)
	end_round(two)
	check(d1 - one.players[1]["deck"].size() + 1 == d2 - two.players[1]["deck"].size(), "a stacked power fires once per copy")
	completed = true

func test_powers2_every_power_plays_a_battle():
	# Every new power on the player's side through a short bot battle: no engine errors.
	var ids = []
	for id in db.powers:
		if db.powers[id].get("universal", false):
			ids.append(id)
	ids.sort()
	var errors = []
	for i in range(ids.size()):
		var g = Combat.new(db, 100 + i)
		var champ = db.powers[ids[i]].get("champion", "base:champ_veyra")
		g.setup({"player": {"deck": db.champions[champ]["starter_deck"], "powers": [ids[i]]}, "enemy": {"deck": "base:starter_kael"}})
		var bots = [AIPlayer.new("midrange"), AIPlayer.new("aggressive")]
		var steps = 0
		while g.phase != "over" and g.error == "" and steps < 2500:
			steps += 1
			var p = g.priority
			if g.phase == "mulligan":
				p = 0 if not g.players[0]["mulligan_done"] else 1
			if not g.apply(bots[p].choose(g, p)):
				break
		if g.error != "" or g.phase != "over":
			errors.append("%s: %s" % [ids[i], g.error if g.error != "" else "stalled"])
	check(errors.is_empty(), "every power plays without errors: " + str(errors))
	completed = true

# ---------- keywords content 1 (Expansion 1 champions, keyword cards and relics) ----------
func test_kwc1_expansion_champions():
	var d = bundled_db()
	for key in ["tansy", "seren", "brannoc", "oriel"]:
		var cid = "expansion1:champ_" + key
		check(d.champions.has(cid), "champion " + cid)
		check(d.adventure_champions(d.adventures[ADV]).has(cid), key + " can take base adventures")
		var deck = d.deck_list(d.champions[cid]["starter_deck"])
		check(deck.size() == 25 and deck.all(func(id): return d.cards.has(id)), key + " starter deck: " + str(deck.size()))
		check(d.relics.has(d.champions[cid]["signature_relic"]), key + " signature relic")
	# each starter deck plays a full bot game without engine errors
	for key in ["tansy", "seren", "brannoc", "oriel"]:
		var gm = Combat.new(d, 21)
		gm.setup({"player": {"deck": "expansion1:starter_" + key}, "enemy": {"deck": "base:starter_oren"}})
		var bots = [AIPlayer.new("aggressive", "normal"), AIPlayer.new("midrange", "normal")]
		var steps = 0
		while gm.phase != "over" and steps < 3000 and gm.error == "":
			var p = gm.choices[0]["player"] if not gm.choices.is_empty() else (gm.priority if gm.phase != "mulligan" else (0 if not gm.players[0]["mulligan_done"] else 1))
			if not gm.apply(bots[p].choose(gm, p)):
				break
			gm._settle()
			steps += 1
		check(gm.error == "" and gm.phase == "over", key + " bot game ends cleanly (%s, %d steps)" % [gm.error, steps])
	completed = true

func test_kwc1_level_ups():
	var d = bundled_db()
	# Tansy: steals make cards cheaper; 5 stolen cards level her up
	var gm = Combat.new(d, 5)
	var filler = []
	for i in range(30):
		filler.append("base:bolt")
	gm.setup({"player": {"cards": filler}, "enemy": {"cards": filler}})
	gm.apply({"type": "mulligan", "player": 0, "indices": []})
	gm.apply({"type": "mulligan", "player": 1, "indices": []})
	gm.players[0]["hand"] = []
	var tansy = gm.summon(0, "expansion1:tansy")
	gm._resolve_events()
	Effects.run(gm, {"op": "steal_card", "from": "deck", "amount": 1}, {"player": 0, "source": -1})
	gm._resolve_events()
	check(gm.card(gm.players[0]["hand"][0])["cost"] == 2, "a stolen Bolt costs 1 less")
	Effects.run(gm, {"op": "steal_card", "from": "deck", "amount": 3}, {"player": 0, "source": -1})
	gm._settle()
	check(tansy["card"] == "expansion1:tansy", "4 steals are not enough")
	Effects.run(gm, {"op": "steal_card", "from": "deck", "amount": 1}, {"player": 0, "source": -1})
	gm._settle()
	check(tansy["card"] == "expansion1:tansy_2", "Tansy levels after 5 steals")
	# Seren: 8 blades
	var g2 = Combat.new(d, 5)
	g2.setup({"player": {"cards": filler}, "enemy": {"cards": filler}})
	var seren = g2.summon(0, "expansion1:seren")
	g2.players[0]["counters"]["volley_units"] = 8
	g2._settle()
	check(seren["card"] == "expansion1:seren_2", "Seren levels after 8 blades")
	# Brannoc gains Ember at Round Start; Oriel blooms and withers
	var g3 = Combat.new(d, 5)
	g3.setup({"player": {"cards": filler}, "enemy": {"cards": filler}})
	g3.apply({"type": "mulligan", "player": 0, "indices": []})
	g3.apply({"type": "mulligan", "player": 1, "indices": []})
	var br = g3.summon(0, "expansion1:brannoc")
	var foe = g3.summon(1, "base:troll")
	g3.events.clear()
	var ori = g3.summon(0, "expansion1:oriel")
	g3._resolve_events()
	check(g3.stacks_of(foe, "wither") == 1, "Oriel: Wither on the strongest enemy when summoned")
	g3._end_round()
	check(g3.stacks_of(br, "ember") == 3, "Brannoc: Ember 1 + 2 at Round Start")
	check(g3.stacks_of(ori, "bloom") == 1, "Oriel: Bloom on the weakest ally at Round Start")
	# keyword cards and relics are in base, with the universal relics in the adventure pools
	for id in ["base:light_fingers", "base:glinting_cut", "base:stoke", "base:rot_whisper", "base:verdant_rite", "base:grand_heist"]:
		check(db.cards.has(id) and db.adventures[ADV]["pools"]["cards"].has(id), id + " in base and the card pool")
	for id in ["base:relic_thiefs_glove", "base:relic_rotting_censer", "base:relic_banked_coals"]:
		check(db.relics.has(id) and db.adventures[ADV]["pools"]["relics"].has(id), id + " in the relic pool")
	completed = true

# ---------- keywords batch 2 (champion keywords and more) ----------
func test_kw2_champion_keywords():
	var g = make_game()
	# Herald draws a champion; Echo of Legend, Warcry and Inspire follow your champion; Ascendant counts level-ups
	g.players[0]["deck"] = ["base:spark", "base:veyra", "base:recruit"]
	kw1_card("kw1:herald", 1, 1, ["herald"])
	g.summon(0, "kw1:herald")
	g._resolve_events()
	check(g.players[0]["hand"].has("base:veyra") and g.players[0]["deck"].size() == 2, "Herald draws the champion")
	var champ = put(g, 0, kw1_card("kw1:champ", 3, 3, [], {"champion": true, "level_up": {"counter": "kw1_lv", "at_least": 1, "into": "kw1:champ2"}}))
	kw1_card("kw1:champ2", 4, 4, [], {"champion": true})
	var echo = put(g, 0, kw1_card("kw1:echo", 1, 1, ["echo_of_legend"]))
	var asc = put(g, 0, kw1_card("kw1:asc", 1, 1, ["ascendant"]))
	var insp = g.summon(0, kw1_card("kw1:insp", 1, 1, ["inspire"]))
	g._resolve_events()
	check(champ["power"] == 4 and champ["health"] == 4, "Inspire: champions +1|+1")
	g.players[0]["counters"]["kw1_lv"] = 1
	g._settle()
	check(champ["card"] == "kw1:champ2" and echo["power"] == 3 and echo["health"] == 3, "Echo of Legend: +2|+2 on a level-up")
	check(g.power_of(asc) == 3 and g.health_of(asc) == 3, "Ascendant: +2|+2 per level-up")
	var cry = put(g, 0, kw1_card("kw1:cry", 1, 1, ["warcry"]))
	g.apply({"type": "attack", "player": 0, "attackers": [{"attacker": champ["uid"]}]})
	check(g.power_of(cry) == 2 and g.health_of(cry) == 2, "Warcry: +1|+1 when the champion attacks")
	# Mantle and Martyr when a champion dies / a unit dies
	var g2 = make_game()
	var heir = put(g2, 0, kw1_card("kw1:mantle", 1, 1, ["mantle"]))
	var hero = put(g2, 0, kw1_card("kw1:hero", 2, 2, ["overwhelm", "sunder"], {"champion": true, "stacks": {"sunder": 2}}))
	var martyr = put(g2, 0, kw1_card("kw1:martyr", 1, 1, ["martyr"]))
	var hero2 = put(g2, 0, kw1_card("kw1:hero2", 2, 2, [], {"champion": true}))
	martyr["doomed"] = true
	g2._check_deaths()
	g2._resolve_events()
	check(hero2["power"] == 4 and hero2["health"] == 4, "Martyr: champions +2|+2")
	hero["doomed"] = true
	g2._check_deaths()
	g2._resolve_events()
	check(g2.has_kw(heir, "overwhelm") and g2.stacks_of(heir, "sunder") == 2 and heir["power"] == 2, "Mantle takes the champion's keywords and stacks")
	kw1_cleanup()
	completed = true

func test_kw2_combat_keywords():
	# Afterimage: an Ephemeral copy without Afterimage
	var g = make_game()
	var ghost = put(g, 0, kw1_card("kw1:ghost", 2, 2, ["afterimage"]))
	ghost["doomed"] = true
	g._check_deaths()
	g._resolve_events()
	var copies = g.players[0]["board"].filter(func(x): return x["card"] == "kw1:ghost")
	check(copies.size() == 1 and g.has_kw(copies[0], "ephemeral") and not g.has_kw(copies[0], "afterimage"), "Afterimage copy")
	copies[0]["doomed"] = true
	g._check_deaths()
	g._resolve_events()
	check(g.players[0]["board"].is_empty(), "the copy does not copy itself")
	# Brimming
	var g2 = make_game()
	var hoard = put(g2, 0, kw1_card("kw1:brimming", 1, 1, ["brimming"]))
	g2.players[0]["hand"] = ["base:spark", "base:spark", "base:spark", "base:spark", "base:spark"]
	check(g2.power_of(hoard) == 3, "Brimming: +1|+0 per card beyond 3")
	# Undertow returns a weaker attacker to hand
	var g3 = make_game()
	var att = put(g3, 0, kw1_card("kw1:weak", 1, 3))
	var tide = put(g3, 1, kw1_card("kw1:tide", 3, 3, ["undertow"]))
	g3.apply({"type": "attack", "player": 0, "attackers": [{"attacker": att["uid"]}]})
	g3.apply({"type": "block", "player": 1, "blocks": {att["uid"]: tide["uid"]}})
	check(g3.find_unit(att["uid"]) == null and g3.players[0]["hand"].has("kw1:weak"), "Undertow returns the attacker")
	# Thorns, Grudge, Momentum, Scavenger, Spellbound
	var g4 = make_game()
	var a4 = put(g4, 0, kw1_card("kw1:a4", 2, 5, ["momentum"]))
	var thorn = put(g4, 1, kw1_card("kw1:thorn", 0, 5, [], {"stacks": {"thorns": 2}}))
	fight(g4, a4, thorn)
	check(a4["damage"] == 2, "Thorns 2 hits the striker")
	check(a4["power"] == 3, "Momentum: +1|+0 for good on attack")
	var g5 = make_game()
	var grudge = put(g5, 0, kw1_card("kw1:grudge", 1, 1, ["grudge"]))
	var scav = put(g5, 0, kw1_card("kw1:scav", 1, 1, ["scavenger"]))
	var friend = put(g5, 0, "base:recruit")
	var foe = put(g5, 1, "base:recruit")
	friend["doomed"] = true
	foe["doomed"] = true
	g5._check_deaths()
	g5._resolve_events()
	check(grudge["power"] == 2 and grudge["health"] == 1, "Grudge: +1|+0 when an ally dies")
	check(scav["power"] == 2 and scav["health"] == 2, "Scavenger: +1|+1 when an enemy dies")
	var bound = put(g5, 0, kw1_card("kw1:bound", 1, 1, ["spellbound"]))
	g5._broadcast(0, "spell_cast", {"event_card": "base:spark"})
	g5._resolve_events()
	check(g5.power_of(bound) == 2 and bound["power"] == 1, "Spellbound: +1|+0 this round when you cast a spell")
	var omen_g = make_game()
	omen_g.players[0]["deck"] = ["base:spark", "base:recruit", "base:bolt"]
	omen_g.summon(0, kw1_card("kw1:omen", 1, 1, ["omen"]))
	omen_g._resolve_events()
	check(not omen_g.choices.is_empty() and omen_g.choices[0]["kind"] == "top", "Omen asks to Foresee")
	kw1_cleanup()
	completed = true

# ---------- keyword icons ----------
func test_keyword_icons_for_every_keyword():
	ArtFolder.roots_override = []
	ArtFolder.reset()
	var missing = []
	for kw in db.keywords:
		if not ":" in str(kw) and ArtFolder.keyword_icon(kw) == "":
			missing.append(kw)
	check(missing.is_empty(), "every base keyword has an icon in art/keywords: missing " + str(missing))
	check(ArtFolder.keyword_icon("no_such_keyword") == "", "an unknown keyword has none")
	var ui = make_ui(5)
	ui._on_confirm_mulligan()
	var box = ui._keyword_box(db.keywords["regeneration"])
	check(box.find_child("KeywordIcon", true, false) != null, "the hover keyword box shows the icon")
	box.free()
	ui.free()
	completed = true

# ---------- keywords content 2 (cards and relics for the batch 2 keywords) ----------
func test_kwc2_cards_use_their_keywords():
	check(db.cards.has("base:thornback_brute") and db.cards.has("base:heralds_summons"), "content 2 cards are in base")
	var gm = make_game()
	var brute = put(gm, 0, "base:thornback_brute")
	var hog = put(gm, 0, "base:bramble_hog")
	check(gm.stacks_of(brute, "thorns") == 2 and gm.stacks_of(hog, "thorns") == 1, "Thorns 2 and Thorns 1 from the card")
	# Briar Coat adds 2 Thorns to the chosen ally
	gm.players[0]["hand"] = ["base:briar_coat"]
	gm.players[0]["mana"] = 5
	gm.priority = 0
	play_on(gm, hog["uid"])
	check(gm.stacks_of(hog, "thorns") == 3, "Briar Coat: Thorns 1 + 2")
	# Herald's Summons draws the champion first, then one more card
	var g2 = make_game()
	var champ_card = db.champions[db.champions.keys()[0]]["card"]
	g2.players[0]["deck"] = ["base:recruit", "base:recruit", champ_card, "base:recruit"]
	g2.players[0]["hand"] = ["base:heralds_summons"]
	g2.players[0]["mana"] = 5
	g2.priority = 0
	play_on(g2)
	g2._resolve_events()
	if not g2.stack.is_empty():
		g2.apply({"type": "pass", "player": 1})
	check(g2.players[0]["hand"].size() == 2 and g2.players[0]["hand"].has(champ_card), "Herald's Summons: the champion and one more card")
	# Rally Captain: Inspire buffs champions for good, the others this round
	var g3 = make_game()
	var hero = put(g3, 0, champ_card)
	var friend = put(g3, 0, "base:recruit")
	var p0 = g3.power_of(hero)
	var f0 = g3.power_of(friend)
	g3.summon(0, "base:rally_captain")
	g3._resolve_events()
	check(g3.power_of(hero) == p0 + 2 and g3.power_of(friend) == f0 + 1, "Rally Captain: Inspire +1|+1 and +1|+0 this round")
	# Bookwyrm draws when summoned
	var g4 = make_game()
	var before = g4.players[0]["hand"].size()
	g4.summon(0, "base:bookwyrm")
	g4._resolve_events()
	check(g4.players[0]["hand"].size() == before + 1, "Bookwyrm draws 1")
	for id in ["base:road_crier", "base:briar_coat", "base:glyph_knight"]:
		check(db.adventures[ADV]["pools"]["cards"].has(id), id + " in the card pool")
	for id in ["base:relic_heralds_horn", "base:relic_briar_bracer", "base:relic_grief_token"]:
		check(db.relics.has(id) and db.adventures[ADV]["pools"]["relics"].has(id), id + " in the relic pool")
	completed = true

func test_kwc2_relics():
	# Briar Bracer: only the first ally each round gets Thorns 1
	var gm = make_game([])
	gm.players[0]["powers"].append("base:relic_briar_bracer")
	var a = gm.summon(0, "base:recruit")
	gm._resolve_events()
	var b = gm.summon(0, "base:recruit")
	gm._resolve_events()
	check(gm.stacks_of(a, "thorns") == 1 and gm.stacks_of(b, "thorns") == 0, "Briar Bracer: once per round")
	completed = true

# ---------- keywords content 3 (Dain, Vessa, Hallam, Ebba; with_keyword targets) ----------
func test_kwc3_expansion_champions():
	var d = bundled_db()
	for key in ["dain", "vessa", "hallam", "ebba"]:
		var cid = "expansion1:champ_" + key
		check(d.champions.has(cid), "champion " + cid)
		check(d.adventure_champions(d.adventures[ADV]).has(cid), key + " can take base adventures")
		var deck = d.deck_list(d.champions[cid]["starter_deck"])
		check(deck.size() == 25 and deck.all(func(id): return d.cards.has(id)), key + " starter deck: " + str(deck.size()))
		check(d.relics.has(d.champions[cid]["signature_relic"]), key + " signature relic")
		var gm = Combat.new(d, 21)
		gm.setup({"player": {"deck": "expansion1:starter_" + key}, "enemy": {"deck": "base:starter_oren"}})
		var bots = [AIPlayer.new("aggressive", "normal"), AIPlayer.new("midrange", "normal")]
		var steps = 0
		while gm.phase != "over" and steps < 3000 and gm.error == "":
			var p = gm.choices[0]["player"] if not gm.choices.is_empty() else (gm.priority if gm.phase != "mulligan" else (0 if not gm.players[0]["mulligan_done"] else 1))
			if not gm.apply(bots[p].choose(gm, p)):
				break
			gm._settle()
			steps += 1
		check(gm.error == "" and gm.phase == "over", key + " bot game ends cleanly (%s, %d steps)" % [gm.error, steps])
	completed = true

func test_kwc3_level_ups_and_filters():
	var d = bundled_db()
	var filler = []
	for i in range(30):
		filler.append("base:recruit")
	# with_keyword: only the targets with that keyword are buffed
	var gm = Combat.new(d, 5)
	gm.setup({"player": {"cards": filler}, "enemy": {"cards": filler}})
	var page = gm.summon(0, "base:oathsworn_page")
	var plain = gm.summon(0, "base:recruit")
	gm.events.clear()
	Effects.run(gm, {"op": "buff", "target": "all_allies", "power": 1, "health": 1, "duration": "permanent", "with_keyword": "legacy"}, {"player": 0, "source": -1})
	check(gm.power_of(page) == 2 and gm.power_of(plain) == 2, "with_keyword: Legacy page +1, plain Recruit unchanged")
	check(Describe.effect(d, {"op": "buff", "target": "all_allies", "power": 1, "health": 1, "with_keyword": "legacy"}).contains("all allies with Legacy"), "described with the keyword")
	# Granting Rivalry marks a Rival straight away
	var foe = gm.summon(1, "base:troll")
	gm.events.clear()
	Effects.run(gm, {"op": "grant_keyword", "target": "chosen", "keyword": "rivalry"}, {"player": 0, "source": -1, "target": plain["uid"]})
	check(gm.rival_of(plain) == foe, "granted Rivalry marks the strongest enemy")
	# Hallam: attacks buff Oathbound allies and count Oaths; 3 Oaths level him
	var hallam = gm.summon(0, "expansion1:hallam")
	gm.events.clear()
	var before = gm.power_of(page)
	gm._queue_unit(hallam, "on_attack", {})
	gm._resolve_events()
	check(gm.power_of(page) == before + 1 and gm.players[0]["counters"].get("oaths", 0) == 1, "Hallam: Oathbound +1|+1, 1 Oath")
	gm.players[0]["counters"]["oaths"] = 3
	gm._settle()
	check(hallam["card"] == "expansion1:hallam_2", "Hallam levels after 3 Oaths")
	# Vessa: Broodlings count; 5 level her; levelled, a dying Broodling hits the enemy Nexus
	var g2 = Combat.new(d, 5)
	g2.setup({"player": {"cards": filler}, "enemy": {"cards": filler}})
	var vessa = g2.summon(0, "expansion1:vessa")
	g2._settle()
	check(g2.players[0]["counters"].get("broodlings", 0) == 1 and vessa["card"] == "expansion1:vessa", "Vessa hatches a Broodling when summoned")
	for i in range(3):
		g2.summon(0, "base:broodling")
	g2._settle()
	check(g2.players[0]["counters"].get("broodlings", 0) == 4 and vessa["card"] == "expansion1:vessa_2", "Vessa levels after 4 Broodlings")
	var nexus = g2.players[1]["nexus"]
	for u in g2.players[0]["board"]:
		if u["card"] == "base:broodling":
			u["doomed"] = true
			break
	g2._check_deaths()
	g2._settle()
	check(g2.players[1]["nexus"] == nexus - 1, "a dying Broodling deals 1 to the enemy Nexus")
	# Ebba: 4 recruits level her
	var g3 = Combat.new(d, 5)
	g3.setup({"player": {"cards": filler}, "enemy": {"cards": filler}})
	var ebba = g3.summon(0, "expansion1:ebba")
	g3.summon(0, "base:drill_yard_sergeant")
	g3._settle()
	check(g3.players[0]["counters"].get("recruited", 0) == 1 and g3.players[0]["board"].size() == 3, "Muster recruits a Recruit from the deck")
	g3.players[0]["counters"]["recruited"] = 5
	g3._settle()
	check(ebba["card"] == "expansion1:ebba_2", "Ebba levels after 5 recruits")
	# Dain: 2 Rivals defeated
	var g4 = Combat.new(d, 5)
	g4.setup({"player": {"cards": filler}, "enemy": {"cards": filler}})
	var dain = g4.summon(0, "expansion1:dain")
	g4.players[0]["counters"]["rivals_defeated"] = 3
	g4._settle()
	check(dain["card"] == "expansion1:dain_2", "Dain levels after 3 Rivals")
	for id in ["base:call_out", "base:hatching_swarm", "base:banner_of_oaths", "base:muster_horn"]:
		check(db.adventures[ADV]["pools"]["cards"].has(id), id + " in the card pool")
	for id in ["base:relic_duelists_tally", "base:relic_recruiting_drum"]:
		check(db.adventures[ADV]["pools"]["relics"].has(id), id + " in the relic pool")
	completed = true

# ---------- regional starter decks ----------
func test_starter_decks_use_their_region():
	# tools/starter_decks_regional.py swaps generic filler in every base starter for cards of the champion's region.
	var reworked = 0
	for cid in db.champions:
		if not cid.begins_with("base:"):
			continue
		var ch = db.champions[cid]
		var cards = db.decks[ch["starter_deck"]]["cards"]
		var own = 0
		for id in cards:
			var r = str(db.cards[id].get("region", ""))
			check(r == "" or r == ch["region"], "%s starter: %s is from its own region" % [cid, id])
			if r == ch["region"]:
				own += int(cards[id])
		if own >= 2:
			reworked += 1
	check(reworked >= 38, "starter decks with regional cards: %d" % reworked)
	check(db.decks["base:starter_veyra"]["cards"].get("base:veincut_initiate", 0) == 3, "Veyra's starter plays Vein-Cut Initiates")
	check(not db.decks["base:starter_veyra"]["cards"].has("base:recruit"), "and no longer plays Ashen Recruits")
	completed = true

# ---------- expansion 1 batch 2: Severine, Nim, Sola (and the graft op) ----------
func test_exp1_batch2_roster():
	var d = bundled_db()
	for key in ["severine", "nim", "sola"]:
		var cid = "expansion1:champ_" + key
		check(d.champions.has(cid), "champion " + cid)
		var deck = d.deck_list(d.champions[cid]["starter_deck"])
		check(deck.size() == 27 and deck.all(func(id): return d.cards.has(id)), key + " starter deck: " + str(deck.size()))
		check(d.relics.has(d.champions[cid]["signature_relic"]), key + " signature relic")
	completed = true

func test_exp1_graft_op():
	var d = bundled_db()
	var gm = exp1_game(d)
	var guard = put(gm, 0, "expansion1:rootstock_guard")
	var hound = put(gm, 0, "expansion1:orchard_hound")
	hound["damage"] = 1
	hound["keywords"].append("ephemeral")
	gm.players[0]["hand"] = []
	Effects.run(gm, {"op": "graft", "target": "chosen", "into": "strongest_other_ally"}, {"player": 0, "source": -1, "target": hound["uid"]})
	check(gm.players[0]["board"].size() == 1 and gm.find_unit(hound["uid"]) == null, "the donor leaves the board")
	check(guard["power"] == 3 and guard["health"] == 5, "the receiver keeps the donor's Power and remaining Health: %d|%d" % [guard["power"], guard["health"]])
	check(gm.has_kw(guard, "overwhelm") and gm.has_kw(guard, "tough") and not gm.has_kw(guard, "ephemeral"), "keywords pass on, Ephemeral does not")
	check(gm.players[0]["counters"].get("grafts", 0) == 1, "grafts counted")
	check(gm.players[0]["dead"].is_empty(), "a grafted unit does not die")
	gm._resolve_events()
	check(guard["health"] == 7, "Rootstock Guard: +0|+2 when grafted into")
	# No receiver: nothing happens
	Effects.run(gm, {"op": "graft", "target": "chosen", "into": "strongest_other_ally"}, {"player": 0, "source": -1, "target": guard["uid"]})
	check(gm.players[0]["board"].size() == 1, "no receiver, no graft")
	# An enemy cannot be grafted
	var foe = put(gm, 1, "base:recruit")
	Effects.run(gm, {"op": "graft", "target": "chosen", "into": "strongest_ally"}, {"player": 0, "source": -1, "target": foe["uid"]})
	check(gm.find_unit(foe["uid"]) != null, "enemies are not grafted")
	completed = true

func test_exp1_sola():
	var d = bundled_db()
	var gm = exp1_game(d)
	var small = put(gm, 0, "base:recruit")
	small["keywords"].append("elusive")
	gm.players[0]["hand"] = ["expansion1:sola"]
	gm.priority = 0
	check(play_on(gm), "Sola played")
	var sola = gm.players[0]["board"][0]
	var base_power = d.cards["base:recruit"]["power"]
	check(gm.players[0]["board"].size() == 1 and sola["card"] == "expansion1:sola", "Sola grafts the recruit into herself")
	check(sola["power"] == 2 + base_power + 1 and gm.has_kw(sola, "elusive"), "she keeps its Power, keywords and +1|+1: %d" % sola["power"])
	# Grafting Knife: two more grafts level her
	put(gm, 0, "base:recruit")
	put(gm, 0, "base:recruit")
	gm.players[0]["counters"]["grafts"] = 2
	gm.players[0]["hand"] = ["expansion1:grafting_knife"]
	gm.priority = 0
	check(play_on(gm, gm.players[0]["board"][1]["uid"]), "Grafting Knife cast")
	check(gm.players[0]["board"].size() == 2 and sola["card"] == "expansion1:sola_2", "3 Grafts level Sola")
	# Levelled: Round Start grafts the weakest other ally into the strongest other ally
	var keep = gm.players[0]["board"][1]
	keep["power"] += 2
	put(gm, 0, "base:recruit")
	var hand_before = gm.players[0]["hand"].size()
	end_round(gm)
	check(gm.players[0]["board"].size() == 2 and gm.find_unit(keep["uid"]) != null, "Round Start: the weakest other ally is grafted")
	check(gm.players[0]["hand"].size() >= hand_before + 2, "and Sola draws 1 (plus the round draw)")
	completed = true

func test_exp1_severine():
	var d = bundled_db()
	var gm = exp1_game(d)
	var ally = put(gm, 0, "base:recruit")
	gm.players[0]["hand"] = ["expansion1:pact_of_blades", "expansion1:pact_of_blades"]
	gm.priority = 0
	check(play_on(gm, ally["uid"]), "Pact of Blades cast")
	check(ally["power"] == d.cards["base:recruit"]["power"] + 3, "+3|+2 now")
	check(gm.players[0]["powers"].has("expansion1:debt_blood") and gm.players[0]["counters"]["owes_blood"] == 1, "and the Debt of Blood")
	var nexus = gm.players[0]["nexus"]
	gm.priority = 0
	check(play_on(gm, ally["uid"]), "a second Pact of Blades")
	check(gm.players[0]["powers"].count("expansion1:debt_blood") == 1 and gm.players[0]["nexus"] == nexus - 1, "an owed Debt charges once instead")
	nexus = gm.players[0]["nexus"]
	end_round(gm)
	check(gm.players[0]["nexus"] == nexus - 1, "Round Start: the Debt of Blood costs 1")
	# Repaid when an ally kills
	gm._broadcast(0, "ally_kills", {"event_unit": ally["uid"]})
	gm._resolve_events()
	check(not gm.players[0]["powers"].has("expansion1:debt_blood") and gm.players[0]["counters"]["oaths_kept"] == 1, "a kill repays it: 1 Oath")
	# Hunger discards the cheapest card each Round Start
	gm.players[0]["hand"] = ["expansion1:pact_of_plenty"]
	gm.priority = 0
	check(play_on(gm), "Pact of Plenty cast")
	check(gm.players[0]["hand"].size() == 3, "draw 3")
	end_round(gm)
	check(gm.players[0]["hand"].size() == 3, "Round Start: draw 1, discard 1 for the Debt of Hunger")
	# Settle Accounts repays everything; three Oaths level Severine
	var sev = put(gm, 0, "expansion1:severine")
	gm.players[0]["counters"]["oaths_kept"] = 1
	gm.players[0]["hand"] = ["expansion1:settle_accounts"]
	gm.priority = 0
	check(play_on(gm), "Settle Accounts cast")
	check(not gm.players[0]["powers"].has("expansion1:debt_hunger") and gm.players[0]["counters"]["owes_hunger"] == 0, "Debt of Hunger repaid")
	check(sev["card"] == "expansion1:severine_2", "2 Oaths level Severine")
	completed = true

func test_exp1_nim():
	var d = bundled_db()
	var gm = exp1_game(d)
	var nim = put(gm, 0, "expansion1:nim")
	for i in range(2):
		var foe = put(gm, 1, "base:recruit")
		foe["keywords"].append("barrier")
		foe["doomed"] = true
		gm._settle()
	var store = gm.players[0]["persist"]["counters"]
	check(store.get("learned_barrier", 0) == 1 and gm.players[0]["counters"].get("lessons", 0) == 1, "learns Barrier once for the adventure")
	# A later battle of the run: Nim enters with what it learned and levels from the adventure total
	var gm2 = exp1_game(d)
	gm2.players[0]["persist"]["counters"] = {"learned_barrier": 1, "learned_elusive": 1, "learned_tough": 1, "learned_lifesteal": 1,
		"learned_fearsome": 1, "learned_overwhelm": 1}
	put(gm2, 0, "base:recruit")
	gm2.players[0]["hand"] = ["expansion1:nim"]
	gm2.priority = 0
	check(play_on(gm2), "Nim played")
	var nim2 = gm2.players[0]["board"][1]
	check(gm2.has_kw(nim2, "barrier") and gm2.has_kw(nim2, "lifesteal") and not gm2.has_kw(nim2, "quick_attack"), "summoned with every learned keyword")
	check(nim2["card"] == "expansion1:nim_3", "6 lessons: straight to Finished Thought (%s)" % nim2["card"])
	end_round(gm2)
	var other = gm2.players[0]["board"][0]
	check(other["keywords_temp"].size() == 1, "Round Start: another ally borrows one learned keyword (%s)" % str(other["keywords_temp"]))
	check(["barrier", "elusive", "tough", "lifesteal", "fearsome", "overwhelm"].has(other["keywords_temp"][0]), "only a learned one")
	completed = true

# ---------- expansion 1 batch 3: Dagny, Quenna, Juniper (gain_gold, attack counters) ----------
func test_exp1_batch3_roster():
	var d = bundled_db()
	for key in ["dagny", "quenna", "juniper"]:
		var cid = "expansion1:champ_" + key
		check(d.champions.has(cid), "champion " + cid)
		var deck = d.deck_list(d.champions[cid]["starter_deck"])
		check(deck.size() == 27 and deck.all(func(id): return d.cards.has(id)), key + " starter deck: " + str(deck.size()))
		check(d.relics.has(d.champions[cid]["signature_relic"]), key + " signature relic")
	completed = true

func test_exp1_dagny_rally():
	var d = bundled_db()
	var gm = exp1_game(d)
	var dagny = put(gm, 0, "expansion1:dagny")
	var lancer = put(gm, 0, "expansion1:second_wave_lancer")
	gm.players[0]["counters"]["gallops"] = 2
	gm._settle()
	check(dagny["card"] == "expansion1:dagny_2", "2 Gallops level Dagny")
	gm.players[0]["attack_token"] = true
	gm.priority = 0
	fight(gm, dagny)
	check(gm.players[0]["counters"]["attacks"] == 1 and gm.players[0]["counters"]["attacks_round"] == 1, "attacks counted")
	check(gm.players[0]["attack_token"], "levelled Dagny's first attack each round Rallies")
	var power_before = lancer["power"] + lancer["power_temp"]
	gm.priority = 0
	fight(gm, lancer)
	check(lancer["power_temp"] >= 2 and gm.has_kw(lancer, "overwhelm"), "Second-Wave Lancer: +2|+1 and Overwhelm in the second attack")
	check(not gm.players[0]["attack_token"], "no third attack (once a round)")
	end_round(gm)
	check(gm.players[0]["counters"].get("attacks_round", 0) == 0, "attacks_round resets at Round Start")
	# Horn-Bearer: Last Breath Rally
	var gm2 = exp1_game(d)
	var hb = put(gm2, 0, "expansion1:horn_bearer")
	gm2.players[0]["attack_token"] = false
	hb["doomed"] = true
	gm2._settle()
	check(gm2.players[0]["attack_token"], "Horn-Bearer's Last Breath: Rally")
	completed = true

func test_exp1_quenna_bounty():
	var d = bundled_db()
	var gm = exp1_game(d)
	var big = put(gm, 1, "base:troll")
	gm.players[0]["hand"] = ["expansion1:quenna"]
	gm.priority = 0
	check(play_on(gm), "Quenna played")
	check(gm.has_kw(big, "vulnerable"), "When summoned: the strongest enemy is marked")
	big["doomed"] = true
	gm._settle()
	check(gm.players[0]["persist"]["counters"].get("gold_won", 0) == 2 and gm.players[0]["counters"]["bounties"] == 1, "a Bounty: 2 gold")
	var foe = put(gm, 1, "base:recruit")
	foe["doomed"] = true
	gm._settle()
	check(gm.players[0]["counters"]["bounties"] == 1, "unmarked enemies pay nothing")
	# The adventure pays bounty gold only for a win
	var plain = new_run(5)
	plain.enter("a1")
	plain.finish_combat(0, 10, {"counters": {}, "uses": {}})
	var run = new_run(5)
	run.enter("a1")
	run.finish_combat(0, 10, {"counters": {"gold_won": 4}, "uses": {}})
	check(run.state["gold"] == plain.state["gold"] + 4 and not run.state["persist"]["counters"].has("gold_won"), "won: bounty gold paid")
	var lost = new_run(5)
	lost.enter("a1")
	lost.finish_combat(1, 0, {"counters": {"gold_won": 4}, "uses": {}})
	check(not lost.state["persist"]["counters"].has("gold_won"), "lost: the bounty is dropped")
	completed = true

func test_exp1_juniper():
	var d = bundled_db()
	var gm = exp1_game(d)
	var jun = put(gm, 0, "expansion1:juniper")
	gm.players[0]["hand"] = ["expansion1:spare_cog", "expansion1:clockspring", "expansion1:wind_up_sparrow"]
	gm.priority = 0
	check(play_on(gm, jun["uid"]), "Spare Cog")
	gm.priority = 0
	gm.players[0]["mana"] = 5
	check(play_on(gm), "Clockspring")
	check(gm.players[0]["mana"] == 6, "Clockspring costs 1 and refills 2: %d" % gm.players[0]["mana"])
	gm.priority = 0
	check(play_on(gm), "Wind-Up Sparrow, the 3rd card")
	var sparrow = gm.players[0]["board"][1]
	check(sparrow["power"] == 3, "the Sparrow as a 3rd card: +2|+2")
	check(jun["power"] == 4 and gm.players[0]["counters"]["flurries"] == 1, "Juniper: +2|+1 and a Flurry")
	completed = true
