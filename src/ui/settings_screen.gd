extends RefCounted
# The Settings screen, in five tabs: Gameplay, Display, Sound, Accessibility and Controls (keys and touch).
# Values, defaults and checks live in settings_model.gd; main.apply_settings() applies them. Every change is
# saved in the profile straight away. menus.show_settings() opens this; menus.set_setting() changes one value.
const UITheme = preload("res://src/ui/ui_theme.gd")
const KeyBindings = preload("res://src/ui/key_bindings.gd")
const SettingsModel = preload("res://src/ui/settings_model.gd")
const ArtFolder = preload("res://src/content/art_folder.gd")
const PowerFantasy = preload("res://src/engine/power_fantasy.gd")

const TABS = [["gameplay", "Gameplay"], ["display", "Display"], ["sound", "Sound"], ["accessibility", "Accessibility"], ["controls", "Controls"]]
const SPEEDS = {"slow": "Slow", "normal": "Normal", "fast": "Fast"}
const AI_LEVELS = {"easy": "Easy", "normal": "Normal", "hard": "Hard"}
const PACES = {"instant": "Instant", "fast": "Fast", "normal": "Normal", "slow": "Slow"}
const COLOUR_HINTS = {
	"standard": "Green for gains and playable cards, red for losses.",
	"red_green": "For red-green colour blindness (deuteranopia, protanopia): blue for gains, orange for losses.",
	"blue_yellow": "For blue-yellow colour blindness (tritanopia): cyan for gains, pink-red for losses.",
	"high_contrast": "The brightest colours for keywords, gains, losses and highlights.",
}

var ui
var menus
var tab = "gameplay"
var scroll_y = {}   # tab -> scroll position, kept while the screen is rebuilt after each change
var scroll = null   # the open tab's ScrollContainer (tests read it)

func _init(menu_screens):
	menus = menu_screens
	ui = menu_screens.ui

func settings() -> Dictionary:
	if typeof(ui.profile.get("settings")) != TYPE_DICTIONARY:
		ui.profile["settings"] = {}
	return ui.profile["settings"]

func val(key) -> Variant:
	return SettingsModel.value(settings(), key)

func show():
	ui.screen = "settings"
	var page = menus._header("Settings")
	var tabs = HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 4)
	page.add_child(tabs)
	for t in TABS:
		UITheme.tab(ui._add_button(tabs, t[1], set_tab.bind(t[0])), tab == t[0]).custom_minimum_size = Vector2(0, 36)
	var spacer = Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tabs.add_child(spacer)
	var reset = ui._add_button(tabs, "Restore defaults", reset_tab)
	reset.tooltip_text = "Put this tab's settings back to how the game starts"
	scroll = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	page.add_child(scroll)
	var keep = scroll_y.get(tab, 0.0)
	var which = tab
	scroll.get_v_scroll_bar().value_changed.connect(func(y): scroll_y[which] = y)
	_restore_scroll.call_deferred(weakref(scroll), keep)
	var v = VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 10)
	scroll.add_child(v)
	match tab:
		"display":
			_display(v)
		"sound":
			_sound(v)
		"accessibility":
			_accessibility(v)
		"controls":
			_controls(v)
		_:
			_gameplay(v)
	ui.render_count += 1

static func _restore_scroll(ref, y):
	var s = ref.get_ref()
	if s != null:
		s.scroll_vertical = int(y)

func set_tab(id):
	tab = id
	ui.key_capture = ""
	show()

func reset_tab():
	var n = SettingsModel.reset_tab(settings(), tab)
	ui.key_capture = ""
	ui.message = "Defaults restored." if n > 0 else "Already at the defaults."
	ui.save_profile()
	ui.apply_settings()
	show()
	ui.message = ""

# ---------- building blocks ----------
func _row(v, label):
	var row = HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	v.add_child(row)
	ui._add_label(row, label, 14).custom_minimum_size.x = 240
	return row

func _hint(parent, text):
	var l = ui._add_label(parent, text, 12, UITheme.DIM)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l

# A row of chips, one per choice; `choices` is [[value, label], ...] or {value: label}.
func _choices(v, label, key, choices, current = null):
	var row = _row(v, label)
	var flow = HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 6)
	flow.add_theme_constant_override("v_separation", 6)
	flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(flow)
	var now = val(key) if current == null else current
	var list = choices if typeof(choices) == TYPE_ARRAY else choices.keys().map(func(k): return [k, choices[k]])
	for c in list:
		UITheme.chip(ui._add_button(flow, c[1], menus.set_setting.bind(key, c[0])), str(now) == str(c[0]))
	return row

func _toggle(v, key, label, hint, inverted = false):
	var row = _row(v, label)
	var cb = CheckBox.new()
	cb.button_pressed = bool(val(key)) != inverted
	cb.toggled.connect(func(on): menus.set_setting(key, on != inverted))
	row.add_child(cb)
	if hint != "":
		_hint(row, hint)
	return cb

func _slider(v, key, label, test_sound = ""):
	var row = _row(v, label)
	row.add_theme_constant_override("separation", 10)
	var slider = HSlider.new()
	slider.min_value = 0
	slider.max_value = 100
	slider.step = 5
	slider.value = int(val(key))
	slider.custom_minimum_size = Vector2(280, 36 if UITheme.touch else 24)
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(slider)
	var shown = ui._add_label(row, "%d" % int(slider.value) if slider.value > 0 else "Off", 13, UITheme.DIM)
	slider.value_changed.connect(func(x):
		settings()[key] = int(x)
		shown.text = "%d" % int(x) if x > 0 else "Off"
		ui.save_profile()
		ui.apply_settings())
	if test_sound != "":
		slider.drag_ended.connect(func(_c): ui.sound.play(test_sound))
	return slider

# ---------- tabs ----------
func _gameplay(v):
	var st = settings()
	UITheme.caption(ui._add_label(v, "POWER FANTASY", 13))
	_hint(v, "How mighty your champions and their cards are in adventures and encounters. Enemies grow too, so fights stay a challenge. A battle in progress keeps its level.")
	var pf_grid = GridContainer.new()
	pf_grid.columns = 2
	pf_grid.add_theme_constant_override("h_separation", 12)
	pf_grid.add_theme_constant_override("v_separation", 12)
	v.add_child(pf_grid)
	var pf_now = ui.power_fantasy()
	for id in PowerFantasy.ordered(ui.db):
		var lvl = ui.db.power_levels[id]
		var pb = Button.new()
		pb.toggle_mode = true
		pb.button_pressed = id == pf_now
		pb.alignment = HORIZONTAL_ALIGNMENT_LEFT
		pb.text = "%s\n%s" % [lvl.get("name", id), PowerFantasy.summary(ui.db, id)]
		pb.tooltip_text = lvl.get("description", "")
		pb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		UITheme.chip(pb, id == pf_now)
		pb.custom_minimum_size = Vector2(360, 96)
		pb.pressed.connect(menus.set_setting.bind("power_fantasy", id))
		pf_grid.add_child(pb)
	UITheme.caption(ui._add_label(v, "ENEMY STRENGTH", 13))
	_hint(v, "A power modifier on every enemy card: their units' Power and Health and their damage, healing and buffs. On top of the Power Fantasy level. A battle in progress keeps its strength.")
	_choices(v, "Enemy cards", "enemy_strength", SettingsModel.CHOICES["enemy_strength"])
	UITheme.caption(ui._add_label(v, "REWARD PROFILE", 13))
	_hint(v, "How much adventures pay out in fragments, crystals, gemstones and stardust. Make your own in the studio's Rewards tab.")
	var grid = GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	v.add_child(grid)
	var current = ui.progression.economy().get("id", "")
	var ids = ui.db.economy.keys()
	ids.sort()
	for id in ids:
		var eco = ui.db.economy[id]
		var b = Button.new()
		b.toggle_mode = true
		b.button_pressed = id == current
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.text = "%s\n%s" % [eco.get("name", id), menus.economy_summary(eco)]
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		UITheme.chip(b, id == current)
		b.custom_minimum_size = Vector2(360, 84)
		b.pressed.connect(menus.set_economy.bind(id))
		grid.add_child(b)
	UITheme.caption(ui._add_label(v, "BATTLES", 13))
	_choices(v, "Enemy AI", "ai_difficulty", AI_LEVELS, st.get("ai_difficulty", PowerFantasy.DEFAULT_AI))
	_hint(v, "Easy sometimes misses plays and blocks. Hard tries its best moves ahead before it acts. Some battles set their own level.")
	_choices(v, "Enemy turns", "enemy_pace", PACES, st.get("enemy_pace", "normal"))
	_choices(v, "Battle speed", "battle_speed", SettingsModel.CHOICES["battle_speed"], SettingsModel.value(st, "battle_speed"))
	_hint(v, "Speeds up every battle animation and the pause between enemy moves (also on the 1x button in battle). Reduce motion and Battle effects still decide what plays.")
	_choices(v, "Battle effects", "effects", [["full", "Full"], ["reduced", "Reduced"], ["off", "Off"]], st.get("effects", "full"))
	_choices(v, "Sandbox replay pace", "speed", SPEEDS, st.get("speed", "normal"))
	for opt in [["auto_pass", "Auto pass", "Pass for me when I can't play a card or attack (blocking is always mine to choose)."],
			["auto_continue", "Go on after a win", "After you win an adventure battle, carry on to the rewards and the map by itself once the victory has shown."],
			["lane_text", "Rules text on fighting units", "Attacking and blocking units show their full art; with this on, a short rules text is laid over the picture too. Hovering (or a long press) always shows the whole card."],
			["take_back", "Take back in adventures", "One-step Take back of your last move in adventure battles, before the enemy answers it and only if it revealed nothing (no draws or random results)."],
			["undo_in_runs", "Full undo in adventures", "Allow unlimited Undo and Redo in adventure battles too, like free battles. Replaces Take back."]]:
		var row = _row(v, opt[1])
		var cb = CheckBox.new()
		cb.button_pressed = bool(SettingsModel.value(st, opt[0])) if SettingsModel.DEFAULTS.has(opt[0]) else st.get(opt[0], false)
		cb.toggled.connect(func(on): menus.set_setting(opt[0], on))
		row.add_child(cb)
		_hint(row, opt[2])

func _display(v):
	UITheme.caption(ui._add_label(v, "WINDOW", 13))
	if OS.has_feature("mobile"):
		_hint(v, "On phones and tablets the game always fills the screen. Text sizes are under Accessibility and touch options under Controls.")
	else:
		_choices(v, "Window mode", "window_mode", SettingsModel.CHOICES["window_mode"])
		_hint(v, "F11 or Alt+Enter switches between full screen and a window. Borderless full screen switches quickly between apps; exclusive full screen can run smoother on some PCs.")
		var screen = null
		if DisplayServer.get_name() != "headless":
			screen = DisplayServer.screen_get_size(DisplayServer.window_get_current_screen())
		var sizes = SettingsModel.sizes_for(screen).map(func(s): return [s, s.replace("x", " x ")])
		var size_row = _choices(v, "Window size", "window_size", sizes)
		if ui.window_mode(ui.profile.get("settings", {})) != "windowed":
			_hint(size_row, "(used in Window mode)")
		_hint(v, "Everything scales with the window, so a bigger window shows the same table, larger. Drag the window's edge for any other size.")
	_choices(v, "Screen edge space", "edge_margin", SettingsModel.CHOICES["edge_margin"])
	_hint(v, "Keeps health, mana and card counts clear of camera holes and rounded screen corners. Automatic avoids the camera hole and adds a little space on touch screens; pick a larger size if anything at the edge is still hidden.")
	UITheme.caption(ui._add_label(v, "PERFORMANCE", 13))
	_toggle(v, "vsync", "Vertical sync", "Matches frames to the screen, so moving cards do not tear.")
	_choices(v, "Frame rate limit", "max_fps", SettingsModel.CHOICES["max_fps"])
	_hint(v, "A lower limit saves battery and keeps laptops and phones cooler.")
	UITheme.caption(ui._add_label(v, "ART", 13))
	var counts = ArtFolder.count()
	var total = 0
	for k in counts:
		total += counts[k]
	_hint(v, ("%d pictures found (%d cards, %d relics, %d powers, %d items, %d adventures, %d keyword icons, %d backgrounds). " % [total, counts["cards"], counts["relics"], counts["powers"], counts["items"], counts["adventures"], counts["keywords"], counts.get("backgrounds", 0)] if total > 0 else "No pictures yet. ")
		+ "Pictures named after a card, relic, power or adventure in the art folder replace the drawn art. The art kit lists every name and a prompt for each.")
	var art_row = HBoxContainer.new()
	art_row.add_theme_constant_override("separation", 8)
	v.add_child(art_row)
	ui._add_button(art_row, "Open art folder", menus.open_art_folder).tooltip_text = ProjectSettings.globalize_path(ArtFolder.main_folder())
	ui._add_button(art_row, "Reload art", menus.reload_art).tooltip_text = "Look for new pictures without restarting"
	var bg = _toggle(v, "backgrounds", "Painted backgrounds", "Painted scenes behind menus, maps and battles, chosen by adventure and region. Off shows the starfield only.")
	bg.toggled.connect(func(_on): ui.update_backdrop())

func _sound(v):
	UITheme.caption(ui._add_label(v, "VOLUME", 13))
	_toggle(v, "muted", "Sound on", "", true)
	_slider(v, "master_volume", "Master volume", "summon")
	_slider(v, "sfx_volume", "Effects volume", "summon")
	_slider(v, "music_volume", "Music volume")
	_hint(v, "The master volume turns everything up or down together. You can also mute from the battle screen's sound button.")
	UITheme.caption(ui._add_label(v, "CREDITS", 13))
	var music_row = HBoxContainer.new()
	music_row.add_theme_constant_override("separation", 8)
	v.add_child(music_row)
	var tracks = ui.music_lib.credits().size() if ui.music_lib != null else 0
	ui._add_label(music_row, ("%d music tracks and the sound effects are all free to use (see Credits)." % tracks) if tracks > 0
		else "No music files found, so the game plays its own generated music.", 12, UITheme.DIM)
	ui._add_button(music_row, "Credits", menus.show_credits)

func _accessibility(v):
	UITheme.caption(ui._add_label(v, "TEXT", 13))
	_choices(v, "Card text size", "text_size", SettingsModel.CHOICES["text_size"])
	_choices(v, "Menu text size", "ui_text_size", SettingsModel.CHOICES["ui_text_size"])
	_hint(v, "Card text size changes the rules text on cards. Menu text size changes labels, buttons and panels everywhere else.")
	UITheme.caption(ui._add_label(v, "COLOURS", 13))
	_choices(v, "Colour palette", "colour_mode", SettingsModel.CHOICES["colour_mode"])
	var mode = val("colour_mode")
	var row = _row(v, "Preview")
	for sample in [["+2|+1", UITheme.good()], ["-2|-0", UITheme.bad()], ["Playable", UITheme.mark_color("playable")],
			["Target", UITheme.mark_color("target")], ["Attacking", UITheme.mark_color("committed")]]:
		var chip = PanelContainer.new()
		chip.add_theme_stylebox_override("panel", UITheme.box(Color(0, 0, 0, 0.35), sample[1], 2, 10))
		row.add_child(chip)
		var l = ui._add_label(chip, "  %s  " % sample[0], 14, sample[1])
		l.autowrap_mode = TextServer.AUTOWRAP_OFF
	_hint(v, COLOUR_HINTS.get(mode, "") + " Spell speeds also have their own symbols in every palette.")
	UITheme.caption(ui._add_label(v, "MOTION", 13))
	_toggle(v, "reduced_motion", "Reduce motion", "No card lunges, fly-ins, shakes, hover zooms or screen fades. Flashes and fades in battle stay so you can follow it.")
	_toggle(v, "screen_shake", "Screen shake", "The table and cards shake on big hits.")
	_toggle(v, "flashes", "Bright flashes", "Units flash white-hot and burst with light when hit or levelled up. Turn off if flashing light bothers you.")
	_choices(v, "Animation speed", "anim_speed", SettingsModel.CHOICES["anim_speed"])
	_hint(v, "How fast battle animations play. Enemy turns (Gameplay tab) sets the pause between enemy moves.")

func _controls(v):
	UITheme.caption(ui._add_label(v, "KEYBOARD", 13))
	_hint(v, "Keyboard shortcuts in battle. Click a key to change it, then press the new key (Escape keeps the old one). A key already in use swaps with this one.")
	var grid = GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 6)
	v.add_child(grid)
	var all = KeyBindings.bindings(settings())
	for a in KeyBindings.ACTIONS:
		var name = ui._add_label(grid, a[1], 13)
		name.custom_minimum_size.x = 300
		name.autowrap_mode = TextServer.AUTOWRAP_OFF
		var b = Button.new()
		b.text = "Press a key..." if ui.key_capture == a[0] else KeyBindings.label(all[a[0]])
		b.custom_minimum_size = Vector2(140, 30)
		b.pressed.connect(menus.capture_key.bind(a[0]))
		UITheme.chip(b, ui.key_capture == a[0])
		grid.add_child(b)
	var reset = ui._add_button(v, "Reset keys", menus.reset_keys)
	reset.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	UITheme.caption(ui._add_label(v, "TOUCH", 13))
	var device = ui.TouchInput.is_touch()
	_choices(v, "Touch layout", "touch_layout", SettingsModel.CHOICES["touch_layout"])
	_hint(v, "Bigger buttons, tabs and chips, drag-to-scroll lists and long-press for card details. Automatic turns it on for touch screens (%s)." %
		("this device has one" if device else "none found on this device"))
	_choices(v, "Long-press time", "long_press", SettingsModel.CHOICES["long_press"])
	_hint(v, "How long to hold a finger on a card or button to see its details instead of playing it.")
	_toggle(v, "vibrate", "Vibrate", "A short buzz when a long-press opens card details (phones only).")
