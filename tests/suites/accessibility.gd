extends "res://tests/suite.gd"
# Accessibility: rebindable keys (KeyBindings), keyboard play in battle, text size, colour-safe palette
# and reduced motion settings.
const KeyBindings = preload("res://src/ui/key_bindings.gd")
const UITheme = preload("res://src/ui/ui_theme.gd")

func _key(code, ctrl = false):
	var e = InputEventKey.new()
	e.keycode = code
	e.pressed = true
	e.ctrl_pressed = ctrl
	return e

func test_key_bindings_defaults_rebind_and_reset():
	var settings = {}
	check(KeyBindings.action_for(_key(KEY_SPACE), settings) == "confirm", "Space confirms")
	check(KeyBindings.action_for(_key(KEY_Z, true), settings) == "undo", "Ctrl+Z undoes")
	check(KeyBindings.action_for(_key(KEY_Z), settings) == "", "plain Z does nothing")
	check(KeyBindings.action_for(_key(KEY_3), settings) == "hand_3", "number keys pick hand cards")
	var up = _key(KEY_SPACE)
	up.pressed = false
	check(KeyBindings.action_for(up, settings) == "", "releases are ignored")
	# Rebinding to a free key.
	check(KeyBindings.rebind(settings, "confirm", {"key": KEY_ENTER}) == "", "no clash")
	check(KeyBindings.action_for(_key(KEY_ENTER), settings) == "confirm" and KeyBindings.action_for(_key(KEY_SPACE), settings) == "", "moved to Enter")
	# Rebinding to a key in use swaps the two.
	check(KeyBindings.rebind(settings, "log", {"key": KEY_A}) == "select_all", "clash reported")
	check(KeyBindings.action_for(_key(KEY_A), settings) == "log" and KeyBindings.action_for(_key(KEY_L), settings) == "select_all", "keys swapped")
	check(KeyBindings.label({"key": KEY_Z, "ctrl": true}) == "Ctrl+Z", "label: " + KeyBindings.label({"key": KEY_Z, "ctrl": true}))
	# Settings survive a JSON save (numbers come back as floats).
	var restored = JSON.parse_string(JSON.stringify(settings))
	check(KeyBindings.action_for(_key(KEY_ENTER), restored) == "confirm", "bindings survive saving")
	KeyBindings.reset(settings)
	check(KeyBindings.action_for(_key(KEY_SPACE), settings) == "confirm", "reset restores defaults")
	var seen = {}
	for id in KeyBindings.ids():
		var lbl = KeyBindings.label(KeyBindings.default_for(id))
		check(not seen.has(lbl), "default keys are unique: " + lbl)
		seen[lbl] = true
	completed = true

func test_keyboard_plays_a_battle():
	var ui = make_ui(21)
	ui.profile["settings"] = {}
	check(ui.game.phase == "mulligan", "starts at the mulligan")
	check(ui.handle_key(_key(KEY_SPACE)) == "confirm", "Space keeps the hand")
	check(ui.game.phase != "mulligan" or ui.game.players[0]["mulligan_done"], "mulligan confirmed")
	# Let the enemy finish its mulligan and moves until it is our turn.
	var bot = AIPlayer.new("midrange")
	var guard = 0
	while ui.game.phase != "over" and ui.game.priority != ui.ME and guard < 50:
		ui._do(bot.choose(ui.game, ui.game.priority))
		guard += 1
	var hand = ui.game.players[ui.ME]["hand"].size()
	check(ui.handle_key(_key(KEY_9)) == "" or hand >= 9, "a key past the hand does nothing")
	var cheap = -1
	for i in range(hand):
		if ui.game.can_play(ui.ME, i) if ui.game.has_method("can_play") else false:
			cheap = i
			break
	check(ui.handle_key(_key(KEY_L)) == "log" and ui.show_log, "L opens the log")
	ui.handle_key(_key(KEY_L))
	check(not ui.show_log, "and closes it")
	check(ui.handle_key(_key(KEY_ESCAPE)) == "", "Escape with nothing selected does nothing in battle")
	if hand > 0:
		ui.handle_key(_key(KEY_1))
		check(ui.selected_hand == 0 or ui.game.players[ui.ME]["hand"].size() < hand or ui.message != "", "1 picks the first hand card")
		if ui.selected_hand == 0:
			check(ui.handle_key(_key(KEY_ESCAPE)) == "cancel" and ui.selected_hand == -1, "Escape cancels it")
	ui.free()
	completed = true

func test_rebinding_from_the_settings_screen():
	var ui = make_ui(21)
	ui.profile["settings"] = {}
	ui.menus.show_settings()
	check(ui.screen == "settings", "settings open")
	ui.menus.capture_key("skip")
	check(ui.key_capture == "skip", "waiting for a key")
	check(ui.handle_key(_key(KEY_K)) == "rebind" and ui.key_capture == "", "the next key is taken")
	check(KeyBindings.action_for(_key(KEY_K), ui.profile["settings"]) == "skip", "skip is on K now")
	ui.menus.capture_key("skip")
	ui.handle_key(_key(KEY_ESCAPE))
	check(KeyBindings.action_for(_key(KEY_K), ui.profile["settings"]) == "skip", "Escape keeps the old key")
	ui.menus.reset_keys()
	check(KeyBindings.action_for(_key(KEY_S), ui.profile["settings"]) == "skip", "reset")
	ui.free()
	completed = true

func test_accessibility_settings_apply():
	var ui = make_ui(21)
	ui.profile["settings"] = {"text_size": "larger", "colour_safe": true, "reduced_motion": true, "effects": "full"}
	ui.apply_settings()
	check(is_equal_approx(UITheme.text_scale, 1.3) and UITheme.colour_safe and UITheme.reduced_motion, "theme picks them up")
	check(ui.effects_level() == "reduced", "reduce motion caps battle effects")
	ui.profile["settings"]["effects"] = "off"
	check(ui.effects_level() == "off", "off stays off")
	ui.profile["settings"] = {}
	ui.apply_settings()
	check(is_equal_approx(UITheme.text_scale, 1.0) and not UITheme.colour_safe and not UITheme.reduced_motion, "defaults back")
	check(ui.effects_level() == "full", "full by default")
	ui.free()
	completed = true

func test_larger_text_makes_card_text_bigger():
	var CardWidget = load("res://src/ui/card_widget.gd")
	var sizes = []
	for scale in [1.0, 1.3]:
		UITheme.text_scale = scale
		var cw = CardWidget.new()
		cw.size = Vector2(220, 308)
		runner.root.add_child(cw)
		cw.setup({"name": "Test", "cost": 1, "type": "spell", "kind": "spell", "keywords": [], "text": "Draw 1."}, "none", false)
		cw._layout()
		sizes.append(cw.text_label.get_theme_font_size("normal_font_size"))
		cw.queue_free()
	UITheme.text_scale = 1.0
	check(sizes[1] > sizes[0], "larger text: %s" % str(sizes))
	completed = true
