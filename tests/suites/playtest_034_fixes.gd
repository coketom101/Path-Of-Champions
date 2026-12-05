extends "res://tests/suite.gd"
# Thomas's 0.34 playtest: the run goes on by itself after a won battle, Auto pass is on by default, dragging units
# into the lane says what a drop does, and a finished run's results have a Back button and a way to the adventures.
# (The live drags with mouse and finger are checked by tools/drag_check.gd under xvfb.)
const SettingsModel = preload("res://src/ui/settings_model.gd")

# A main.gd UI in an adventure battle at the first battle stop.
func _run_ui(seed_value):
	var ui = make_ui(seed_value)
	ui.saves.delete_run(ui.PROFILE)
	ui.start_adventure("base:adv_ashen_road", "base:starter_veyra", seed_value)
	ui.run.enter("boon0")
	ui.run.choose_reward(0)
	ui.run.enter("a1")
	ui.show_run()
	ui._on_confirm_mulligan()
	return ui

func _win(ui):
	var gm = ui.game
	gm.players[1]["nexus"] = 1
	gm.winner = 0
	gm.phase = "over"

# ---------- auto pass ----------
func test_auto_pass_on_by_default_and_old_saves_get_it_once():
	check(SettingsModel.value({}, "auto_pass") == true, "a new profile has Auto pass on")
	var old = {"auto_pass": false, "muted": true}
	SettingsModel.migrate(old)
	check(SettingsModel.value(old, "auto_pass") == true, "an older save's off is turned on once")
	check(old.get("muted") == true, "other settings are kept")
	old["auto_pass"] = false   # the player switches it off again
	SettingsModel.migrate(old)
	check(SettingsModel.value(old, "auto_pass") == false, "switching it off afterwards sticks")
	var ui = make_ui(5)
	ui.profile["settings"].erase("auto_pass")
	check(ui.auto_pass_on(), "the battle reads the default as on")
	ui.set_auto_pass(false)
	ui.apply_settings()
	check(not ui.auto_pass_on(), "the battle's toggle still switches it off")
	ui.set_auto_pass(true)
	completed = true

# ---------- going on after a win ----------
func test_won_run_battle_goes_on_by_itself():
	var ui = _run_ui(611)
	check(ui.screen == "combat" and ui.run.state["status"] == "combat", "an adventure battle is on")
	check(ui.auto_continue_on(), "Go on after a win is on by default")
	_win(ui)
	ui._advance()
	check(ui._primary()[0] == "CONTINUE", "the ring still offers CONTINUE meanwhile")
	check(ui.auto_continue_delay() >= ui.WIN_PAUSE / 3.0, "the victory shows for a moment first")
	ui._auto_continue(ui.battle_serial)
	check(ui.run.state["status"] != "combat", "the run went on to the rewards or the map (%s)" % ui.run.state["status"])
	check(ui.screen == "adventure", "the adventure screen is up")
	var wins = int(ui.run.state["stats"]["wins"])
	var recap = ui.run.state.get("recap", {}).duplicate(true)
	ui._on_battle_done()   # CONTINUE pressed as the timer fires: nothing happens twice
	check(int(ui.run.state["stats"]["wins"]) == wins and ui.run.state.get("recap", {}) == recap, "the win is counted once")
	ui.saves.delete_run(ui.PROFILE)
	completed = true

func test_auto_continue_waits_for_the_right_battle():
	var ui = _run_ui(612)
	_win(ui)
	ui._advance()
	var old_serial = ui.battle_serial
	ui.battle_serial += 1   # a newer battle started (for example a revive restarted it)
	ui._auto_continue(old_serial)
	check(ui.run.state["status"] == "combat", "a timer from an older battle does nothing")
	ui.battle_serial = old_serial
	ui.game.winner = 1
	ui._auto_continue(old_serial)
	check(ui.run.state["status"] == "combat", "a lost battle waits for the player")
	ui.saves.delete_run(ui.PROFILE)
	completed = true

func test_auto_continue_setting():
	check(SettingsModel.DEFAULTS.get("auto_continue") == true, "Go on after a win defaults to on")
	check(SettingsModel.TAB_KEYS["gameplay"].has("auto_continue"), "Restore defaults on Gameplay resets it")
	check(SettingsModel.value({"auto_continue": false}, "auto_continue") == false, "it can be switched off")
	completed = true

# ---------- dragging units ----------
func test_drop_zone_says_what_a_drop_does():
	var ui = runner.make_studio_ui("drag_zone")
	ui.start_game("base:enc_hours", 7)
	ui._on_confirm_mulligan()
	var gm = ui.game
	for p in range(2):
		gm.players[p]["board"].clear()
	var a = runner.put(gm, 0, "base:recruit")
	gm.phase = "main"
	gm.stack.clear()
	gm.priority = 0
	gm.players[0]["attack_token"] = true
	ui._refresh()
	check(ui.drop_zone_text(a["uid"]) == "DROP HERE TO ATTACK", "a unit at home: drop to attack")
	ui.drop_unit_on(a["uid"], true, -1, -1)
	check(ui.drop_zone_text(a["uid"]).begins_with("DRAG DOWN"), "an attacker: drag down to keep it home")
	check(ui._prompt().contains("drag units up to attack"), "the prompt tells you to drag units up")
	check(ui.DROP_SLACK > 0.0 and ui.DROP_SLACK < 0.5, "a drop counts once the unit is mostly out of its row")
	completed = true

# ---------- the end of a run ----------
func _find(n, name) -> Variant:
	if n.name == name:
		return n
	for c in n.get_children():
		var f = _find(c, name)
		if f != null:
			return f
	return null

func test_finished_run_has_back_and_adventures_buttons():
	var ui = _run_ui(613)
	ui.run.state["status"] = "won"
	ui.run.state["combat"] = {}
	ui.show_run()
	var back = _find(ui.screen_root, "EndRunBack")
	check(back != null and back.visible, "the results screen has a Back button in its title bar")
	check(back != null and back.has_meta("back"), "the phone's back gesture finds it")
	var again = _find(ui.screen_root, "EndRunAdventures")
	check(again != null, "and a button to the adventure list")
	again.pressed.emit()
	check(ui.run == null and ui.screen == "adventures", "it ends the run and opens the adventures (%s)" % ui.screen)
	check(ui.saves.load_run(ui.PROFILE) == null, "the finished run is cleared")
	completed = true
