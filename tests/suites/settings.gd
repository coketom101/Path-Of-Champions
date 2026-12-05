extends "res://tests/suite.gd"
# Settings: the settings model (defaults, checks, migration, restore defaults), applying every setting
# (sound, text sizes, colour palettes, motion, animation speed, touch) and the tabbed Settings screen.
const SettingsModel = preload("res://src/ui/settings_model.gd")
const UITheme = preload("res://src/ui/ui_theme.gd")
const BattleFx = preload("res://src/ui/battle_fx.gd")
const CardWidget = preload("res://src/ui/card_widget.gd")
const CardText = preload("res://src/ui/card_text.gd")
const SaveSystem = preload("res://src/save/save_system.gd")

# Static UI state is shared by every test: put it back after each one.
func _reset_statics():
	UITheme.text_scale = 1.0
	UITheme.ui_scale = 1.0
	UITheme.set_colour_mode("standard")
	UITheme.reduced_motion = false
	UITheme.touch = false
	BattleFx.speed = 1.0
	BattleFx.shake = true
	BattleFx.flashes = true

func test_settings_model_values_and_checks():
	var s = {}
	for key in SettingsModel.DEFAULTS:
		check(SettingsModel.value(s, key) == SettingsModel.DEFAULTS[key], "default for " + key)
	for key in SettingsModel.CHOICES:
		var allowed = SettingsModel.CHOICES[key].map(func(c): return c[0])
		check(allowed.has(SettingsModel.DEFAULTS[key]), "the default is one of the choices: " + key)
	s = {"anim_speed": "warp", "ui_text_size": 3, "master_volume": 250, "vsync": "yes", "window_size": "12x9", "colour_mode": "purple"}
	check(SettingsModel.value(s, "anim_speed") == "normal", "unknown choice falls back")
	check(SettingsModel.value(s, "ui_text_size") == "normal", "wrong type falls back")
	check(SettingsModel.value(s, "master_volume") == 100, "volumes are clamped to 0-100")
	check(SettingsModel.value(s, "vsync") == true, "a bool setting ignores text")
	check(SettingsModel.value(s, "window_size") == "1280x800", "a bad window size falls back")
	check(SettingsModel.value(s, "colour_mode") == "standard", "unknown palette falls back")
	# JSON saves bring numbers back as floats.
	var restored = JSON.parse_string(JSON.stringify({"max_fps": 60, "master_volume": 55}))
	check(SettingsModel.value(restored, "max_fps") == 60 and typeof(SettingsModel.value(restored, "max_fps")) == TYPE_INT, "frame cap survives saving")
	check(SettingsModel.value(restored, "master_volume") == 55, "volume survives saving")
	check(SettingsModel.parse_size("1920x1080") == Vector2i(1920, 1080) and SettingsModel.parse_size("big") == Vector2i.ZERO, "window sizes parse")
	var small = SettingsModel.sizes_for(Vector2i(1600, 900))
	check(small.has("1600x900") and not small.has("1920x1080") and small[0] == "1280x800", "only sizes that fit the screen: %s" % str(small))
	check(SettingsModel.sizes_for(Vector2i(800, 600)) == ["1280x800"], "always at least one size")
	check(SettingsModel.anim_speed({"anim_speed": "fastest"}) > SettingsModel.anim_speed({}) and SettingsModel.anim_speed({"anim_speed": "slow"}) < 1.0, "animation speeds")
	check(SettingsModel.ui_text_scale({"ui_text_size": "larger"}) > 1.0 and SettingsModel.ui_text_scale({"ui_text_size": "small"}) < 1.0, "menu text sizes")
	check(SettingsModel.long_press_seconds({"long_press": "long"}) > SettingsModel.long_press_seconds({}), "long-press times")
	check(SettingsModel.touch_on({}, true) and not SettingsModel.touch_on({}, false), "touch layout follows the device by default")
	check(SettingsModel.touch_on({"touch_layout": "on"}, false) and not SettingsModel.touch_on({"touch_layout": "off"}, true), "or is forced")
	check(SettingsModel.label_of("colour_mode", "blue_yellow") == "Blue-yellow safe", "labels")
	completed = true

func test_volumes_master_and_mute():
	check(SettingsModel.volumes({}) == [70, 40], "default volumes")
	check(SettingsModel.volumes({"master_volume": 50}) == [35, 20], "master halves both")
	check(SettingsModel.volumes({"master_volume": 0}) == [0, 0], "master at 0 silences all")
	check(SettingsModel.volumes({"muted": true, "sfx_volume": 90}) == [0, 0], "mute wins")
	check(SettingsModel.volumes({"sfx_volume": 100, "music_volume": 0}) == [100, 0], "separate sliders")
	completed = true

func test_old_saves_migrate():
	var s = SettingsModel.migrate({"fullscreen": true, "colour_safe": true})
	check(s["window_mode"] == "borderless" and s["colour_mode"] == "red_green", "old switches become the new choices")
	s = SettingsModel.migrate({"fullscreen": false, "colour_safe": false})
	check(s["colour_mode"] == "standard", "and off stays off")
	check(not s.has("window_mode") and SettingsModel.value(s, "window_mode") == "borderless", "an old default window gets the new full screen default")
	s = {"window_mode": "fullscreen", "colour_mode": "blue_yellow", "fullscreen": false, "colour_safe": false}
	SettingsModel.migrate(s)
	check(s["fullscreen"] == true and s["colour_safe"] == true, "old keys follow the new ones for older builds")
	check(SettingsModel.migrate(null) == {}, "a broken settings value is replaced")
	completed = true

func test_restore_defaults_per_tab():
	var s = {"master_volume": 10, "muted": true, "anim_speed": "fast", "colour_mode": "high_contrast", "colour_safe": true,
		"window_mode": "fullscreen", "keys": {"confirm": {"key": KEY_ENTER}}, "touch_layout": "on", "power_fantasy": "x", "economy": "y"}
	check(SettingsModel.reset_tab(s, "sound") == 2 and not s.has("master_volume") and not s.has("muted"), "sound tab")
	check(s.has("anim_speed") and s.has("window_mode"), "other tabs untouched")
	SettingsModel.reset_tab(s, "accessibility")
	check(not s.has("anim_speed") and not s.has("colour_mode") and not s.has("colour_safe"), "accessibility tab")
	SettingsModel.reset_tab(s, "controls")
	check(not s.has("keys") and not s.has("touch_layout"), "controls tab resets keys and touch")
	SettingsModel.reset_tab(s, "gameplay")
	check(s.has("power_fantasy") and s.has("economy"), "power fantasy and reward profile are choices, not reset")
	check(SettingsModel.reset_tab(s, "nope") == 0, "unknown tab does nothing")
	completed = true

func test_settings_apply_to_the_game():
	var ui = make_ui(21)
	ui.profile["settings"] = {"master_volume": 50, "sfx_volume": 80, "music_volume": 40, "ui_text_size": "larger",
		"colour_mode": "blue_yellow", "anim_speed": "fastest", "screen_shake": false, "flashes": false,
		"touch_layout": "on", "long_press": "long", "vibrate": false}
	ui.apply_settings()
	check(ui.sound.sfx_volume == 40 and ui.sound.music_volume == 20, "master volume scales sound: %d %d" % [ui.sound.sfx_volume, ui.sound.music_volume])
	check(is_equal_approx(UITheme.ui_scale, 1.25), "menu text size")
	var l = ui._add_label(Control.new(), "x", 20)
	check(l.get_theme_font_size("font_size") == 25, "labels grow with it: %d" % l.get_theme_font_size("font_size"))
	l.get_parent().free()
	var main_control: Control = ui
	check(main_control.theme.default_font_size == 20, "and the theme's default size")
	check(UITheme.colour_mode == "blue_yellow" and UITheme.colour_safe, "palette chosen")
	check(CardWidget.palette() == "blue_yellow" and CardText.PALETTES.has("blue_yellow"), "card text uses it")
	check(UITheme.good() != Color(0.55, 1.0, 0.62) and UITheme.bad() != Color(1.0, 0.42, 0.42), "no standard green/red")
	check(ui.profile["settings"]["colour_safe"] == true, "old colour switch kept in step")
	check(BattleFx.speed > 1.5 and not BattleFx.shake and not BattleFx.flashes, "animation speed, shake and flashes")
	check(UITheme.touch and ui.touch_input.enabled, "touch layout forced on")
	check(ui.touch_input.long_press_time > 0.6 and not ui.touch_input.vibrate, "long-press time and vibrate")
	ui.profile["settings"] = {"reduced_motion": true}
	ui.apply_settings()
	check(not BattleFx.shake, "reduce motion also stops shakes")
	ui.profile["settings"] = {"touch_layout": "off"}
	ui.apply_settings()
	check(not UITheme.touch and not ui.touch_input.enabled, "touch layout off")
	ui.profile["settings"] = {}
	ui.apply_settings()
	check(is_equal_approx(UITheme.ui_scale, 1.0) and UITheme.colour_mode == "standard" and not UITheme.colour_safe, "defaults back")
	check(BattleFx.speed == 1.0 and BattleFx.shake and BattleFx.flashes, "fx defaults back")
	check(ui.sound.sfx_volume == 70 and ui.sound.music_volume == 40, "default volumes")
	ui.free()
	_reset_statics()
	completed = true

func test_each_palette_keeps_gains_and_losses_apart():
	for mode in ["standard", "red_green", "blue_yellow", "high_contrast"]:
		UITheme.set_colour_mode(mode)
		var gain = UITheme.good()
		var loss = UITheme.bad()
		check(absf(gain.h - loss.h) > 0.15 or absf(gain.v - loss.v) > 0.3, mode + ": gain and loss colours differ")
		var marks = {}
		for name in ["playable", "selected", "target", "committed"]:
			marks[UITheme.mark_color(name).to_html()] = true
		check(marks.size() == 4, mode + ": four distinct highlight colours")
		var pal = CardText.PALETTES[CardWidget.palette()]
		check(pal["gain"] != pal["loss"], mode + ": card text gain and loss differ")
	UITheme.set_colour_mode("red_green")
	check(CardWidget.palette() == "colour_safe", "red-green uses the colour-safe card palette")
	_reset_statics()
	completed = true

func test_flashes_off_skips_bursts_and_speed_scales_tweens():
	var layer = Control.new()
	runner.root.add_child(layer)
	BattleFx.flashes = false
	BattleFx._burst(layer, Vector2(50, 50), Color.WHITE, 0.0)
	check(layer.get_child_count() == 0, "no burst with flashes off")
	BattleFx.flashes = true
	BattleFx._burst(layer, Vector2(50, 50), Color.WHITE, 0.0)
	check(layer.get_child_count() == 1, "a burst with flashes on")
	BattleFx.speed = 2.0
	var t = BattleFx._tween(layer)
	check(t != null and t.is_valid(), "tweens come from the speed-scaled helper")
	t.kill()
	layer.queue_free()
	_reset_statics()
	completed = true

func test_settings_screen_tabs_and_saving():
	var ui = make_ui(21)
	ui.profile["settings"] = {}
	ui.menus.show_settings()
	check(ui.screen == "settings", "settings open")
	for tab in ["gameplay", "display", "sound", "accessibility", "controls"]:
		var before = ui.render_count
		ui.menus.settings_screen.set_tab(tab)
		check(ui.screen == "settings" and ui.render_count == before + 1 and ui.menus.settings_screen.tab == tab, "tab draws: " + tab)
	ui.menus.settings_screen.set_tab("accessibility")
	ui.menus.set_setting("anim_speed", "fast")
	ui.menus.set_setting("colour_mode", "high_contrast")
	check(ui.menus.settings_screen.tab == "accessibility", "a change keeps the tab")
	check(UITheme.colour_mode == "high_contrast" and BattleFx.speed == 1.5, "changes apply at once")
	ui.menus.set_setting("max_fps", 60)
	ui.menus.set_setting("master_volume", 30)
	# Saved with the profile and read back on the next start.
	var again = ui.saves.load_profile(ui.PROFILE)
	check(again["settings"].get("anim_speed") == "fast" and again["settings"].get("colour_mode") == "high_contrast", "saved in the profile")
	check(SettingsModel.value(again["settings"], "max_fps") == 60 and SettingsModel.value(again["settings"], "master_volume") == 30, "numbers saved too")
	ui.menus.settings_screen.reset_tab()
	check(not ui.profile["settings"].has("anim_speed") and UITheme.colour_mode == "standard", "restore defaults on the tab")
	check(ui.profile["settings"].has("max_fps"), "other tabs keep theirs")
	ui.menus.settings_screen.set_tab("gameplay")
	ui.menus.capture_key("skip")
	check(ui.menus.settings_screen.tab == "controls" and ui.key_capture == "skip", "changing a key opens the controls tab")
	ui.key_capture = ""
	ui.profile["settings"] = {}
	ui.apply_settings()
	ui.save_profile()
	ui.free()
	_reset_statics()
	completed = true
