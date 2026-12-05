extends SceneTree
# Dev tool: checks the PC window fit and the adventure map's drag and zoom with real input events in a running game.
#   xvfb-run -a -s "-screen 0 2560x1440x24" godot --path . --audio-driver Dummy -s tools/window_check.gd -- [mouse|touch] [out dir]
# The game is made the tree's current scene, so it behaves as the real game does (main.owns_window): it lays itself
# out for each window shape tried (16:9, 21:9, 16:10, 4:3) and screenshots the menu, a battle and the map.
# Then the map: a short press taps a stop, a drag moves the map without tapping, the wheel zooms.
# Prints one "ok"/"FAIL" line per check and "window check: N failures".
const TouchInput = preload("res://src/ui/touch_input.gd")
const SettingsModel = preload("res://src/ui/settings_model.gd")
const NodeButton = preload("res://src/ui/node_button.gd")
const SHAPES = [Vector2i(1920, 1080), Vector2i(2560, 1080), Vector2i(1280, 800), Vector2i(1024, 768)]

var ui
var mode = "mouse"
var out = ""
var failures = 0
var frame = 0
var steps = []
var at = 0
var wait = 0

func _initialize():
	var args = OS.get_cmdline_user_args()
	if args.size() > 0:
		mode = args[0]
	if args.size() > 1:
		out = args[1]
		DirAccess.make_dir_recursive_absolute(out)
	TouchInput.force = mode == "touch"
	load("res://src/ui/card_widget.gd").art_budget_usec = 0
	ui = load("res://src/ui/main.tscn").instantiate()
	ui.save_root = "user://window_check_profiles"
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://window_check_profiles/default.json"))
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://window_check_profiles/default_run.json"))
	root.add_child(ui)
	current_scene = ui
	for shape in SHAPES:
		for scenario in ["menu", "combat", "map"]:
			steps.append(_shape.bind(shape, scenario))
			steps.append(_shot.bind(shape, scenario))
	steps.append(_keys)
	steps.append(_map_start)
	steps.append(_map_drag)
	steps.append(_map_drag_done)
	steps.append(_map_wheel)
	steps.append(_map_tap)
	steps.append(_map_tap_done)

func check(ok, label):
	print(("ok   " if ok else "FAIL ") + label)
	if not ok:
		failures += 1

func _process(_delta):
	frame += 1
	if frame < 5 or frame < wait:
		return false
	if at >= steps.size():
		print("window check: %d failures" % failures)
		quit(1 if failures > 0 else 0)
		return true
	steps[at].call()
	at += 1
	wait = frame + 12
	return false

func _shape(shape, scenario):
	if scenario == "menu":
		root.size = shape   # (under a bare Xvfb a DisplayServer resize never reports back, so set the Window's size)
	ui.screenshot_setup(scenario)

func _shot(shape, scenario):
	var want = SettingsModel.desktop_layout(shape)
	var got = Vector2i(root.get_visible_rect().size)
	if scenario == "menu":
		check(root.size == shape, "window is %s" % shape)
		check(abs(got.x - want.x) <= 1 and got.y == want.y, "%s lays out as %s (got %s)" % [shape, want, got])
		check(Vector2i(ui.size) == got, "the game fills the layout (%s)" % ui.size)
	if scenario == "combat":
		var right = 0.0
		for c in ui.screen_root.find_children("*", "Button", true, false):
			if c.is_visible_in_tree():
				right = max(right, c.get_global_rect().end.x)
		check(right <= got.x + 0.5 and right > got.x - 320, "%s battle: buttons end inside the layout, near its right edge (%d of %d)" % [shape, right, got.x])
	if out != "":
		root.get_texture().get_image().save_png("%s/%s_%dx%d.png" % [out, scenario, shape.x, shape.y])

func _keys():
	root.size = Vector2i(1920, 1080)
	ui.profile["settings"].erase("window_mode")   # as a new save
	ui.show_menu()
	var e = InputEventKey.new()
	e.keycode = KEY_F11
	e.pressed = true
	var before = ui.window_mode(ui.profile.get("settings", {}))
	Input.parse_input_event(e)
	await process_frame
	await process_frame
	var after = ui.window_mode(ui.profile.get("settings", {}))
	check(before == "borderless" and after == "windowed", "a new save is full screen and F11 goes to a window (%s -> %s)" % [before, after])

# ---------- the map ----------
var pan
var stop
var offset_before
var tapped = false

func press(pos, pressed, index = MOUSE_BUTTON_LEFT):
	if mode == "touch":
		var e = InputEventScreenTouch.new()
		e.index = 0
		e.position = pos
		e.pressed = pressed
		Input.parse_input_event(e)
	else:
		var m = InputEventMouseButton.new()
		m.button_index = index
		m.position = pos
		m.global_position = pos
		m.pressed = pressed
		m.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed and index == MOUSE_BUTTON_LEFT else 0
		Input.parse_input_event(m)

func move(pos, rel):
	if mode == "touch":
		var e = InputEventScreenDrag.new()
		e.index = 0
		e.position = pos
		e.relative = rel
		Input.parse_input_event(e)
	else:
		var m = InputEventMouseMotion.new()
		m.position = pos
		m.global_position = pos
		m.relative = rel
		m.button_mask = MOUSE_BUTTON_MASK_LEFT
		Input.parse_input_event(m)

func _find_map():
	pan = ui.screen_root.find_child("MapPan", true, false)
	stop = null
	if pan != null:
		for c in pan.content.get_children():
			if c is NodeButton and c.state == "open":
				stop = c

func _map_start():
	root.size = Vector2i(1280, 800)   # layout pixels = window pixels, so the input positions below need no scaling
	ui.screenshot_setup("map")
	ui.map_zoom = 1.0
	ui.show_run()

func _map_drag():
	_find_map()
	check(pan != null and stop != null, "the map shows an open stop")
	if stop == null:
		return
	check(pan.can_pan(), "the map is bigger than its panel (room %s)" % pan.room())
	check(pan.get_global_rect().has_point(stop.get_global_rect().get_center()), "it opens with the next stop in view")
	pan.pan_by(Vector2(9000, 9000))
	offset_before = pan.offset
	var from = stop.get_global_rect().get_center()
	press(from, true)
	for i in range(1, 9):
		await process_frame
		move(from + Vector2(-25 * i, -10 * i), Vector2(-25, -10))
	await process_frame
	press(from + Vector2(-200, -80), false)

func _map_drag_done():
	if stop == null:
		return
	check(ui.run.state["status"] == "map" and ui.run.state["completed"].is_empty(), "a drag that starts on a stop does not enter it")
	_find_map()
	check(pan.offset.x <= offset_before.x - 150, "the drag moved the map (%s -> %s)" % [offset_before, pan.offset])
	if out != "":
		root.get_texture().get_image().save_png("%s/map_dragged_%s.png" % [out, mode])

func _map_wheel():
	if pan == null or mode == "touch":
		return
	var at_point = pan.get_global_rect().get_center()
	press(at_point, true, MOUSE_BUTTON_WHEEL_DOWN)
	await process_frame
	press(at_point, true, MOUSE_BUTTON_WHEEL_DOWN)
	await process_frame
	await process_frame
	check(pan.zoom < 0.9 and is_equal_approx(ui.map_zoom, pan.zoom), "the wheel zooms out (zoom %.2f)" % pan.zoom)
	if out != "":
		root.get_texture().get_image().save_png("%s/map_zoomed_out.png" % out)

func _map_tap():
	_find_map()
	if stop == null:
		return
	pan.focus_on((stop.position + stop.size / 2))
	await process_frame
	var p = stop.get_global_rect().position + stop.center() * pan.zoom
	if mode != "touch":
		move(p, Vector2.ZERO)
		await process_frame
	tapped = true
	press(p, true)
	await process_frame
	await process_frame
	press(p, false)

func _map_tap_done():
	if not tapped:
		return
	check(ui.run.state["status"] != "map" or not ui.run.state["completed"].is_empty(), "a short press still enters the stop (status %s)" % ui.run.state["status"])
