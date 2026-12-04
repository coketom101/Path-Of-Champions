extends "res://tests/suite.gd"
# Phone fixes (2026-12-04): finger-drag scrolling that works wherever a drag starts (TouchInput.touch_scroll),
# screen edge margins that keep the battle HUD clear of camera holes and rounded corners
# (SettingsModel.edge_margins, main.apply_edges), and the Quests page scrolling as one list.
# Real input events on every screen: tools/scroll_check.gd (xvfb).
const TouchInput = preload("res://src/ui/touch_input.gd")
const SettingsModel = preload("res://src/ui/settings_model.gd")
const GraphCanvas = preload("res://src/ui/graph_canvas.gd")
const UITheme = preload("res://src/ui/ui_theme.gd")

# A scroll list (100x100 box, 100x500 content) holding a row with a button, a text box and a slider.
func _list():
	var sc = ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.size = Vector2(100, 100)
	var content = VBoxContainer.new()
	sc.add_child(content)
	content.size = Vector2(100, 500)
	var row = HBoxContainer.new()
	content.add_child(row)
	var b = Button.new()
	row.add_child(b)
	var card = Control.new()   # a control that takes the mouse (MOUSE_FILTER_STOP), like a card or a map picture
	row.add_child(card)
	var line = LineEdit.new()
	row.add_child(line)
	var slider = HSlider.new()
	row.add_child(slider)
	var text = TextEdit.new()
	row.add_child(text)
	return {"sc": sc, "button": b, "card": card, "line": line, "slider": slider, "text": text}

func test_touch_scroll_finds_the_list_under_any_control():
	var l = _list()
	check(TouchInput.scroll_room(l["sc"]) == Vector2(0, 400), "room to scroll: %s" % TouchInput.scroll_room(l["sc"]))
	check(TouchInput.scroll_candidates(l["button"]) == [l["sc"]], "a drag starting on a button scrolls the list")
	check(TouchInput.scroll_candidates(l["card"]) == [l["sc"]], "and one starting on a control that stops the mouse")
	check(TouchInput.scroll_candidates(l["text"]).is_empty(), "a text area keeps its own drags")
	check(TouchInput.blocked_axis(l["line"]) == "h" and TouchInput.blocked_axis(l["slider"]) == "h", "text boxes and sliders keep sideways drags")
	check(TouchInput.pick_scroll([l["sc"]], Vector2(0, -60), "h") == l["sc"], "an up-down drag over a slider still scrolls")
	check(TouchInput.pick_scroll([l["sc"]], Vector2(-60, 0), "h") == null, "a sideways drag over a slider moves the slider")
	# nested lists: an up-down drag goes to the list that can move up and down
	var outer = ScrollContainer.new()
	outer.size = Vector2(300, 300)
	var col = VBoxContainer.new()
	outer.add_child(col)
	col.size = Vector2(300, 900)
	var inner = ScrollContainer.new()
	inner.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	inner.size = Vector2(300, 100)
	col.add_child(inner)
	var strip = HBoxContainer.new()
	inner.add_child(strip)
	strip.size = Vector2(900, 100)
	var b = Button.new()
	strip.add_child(b)
	var cands = TouchInput.scroll_candidates(b)
	check(cands == [inner, outer], "both lists are candidates, innermost first")
	check(TouchInput.pick_scroll(cands, Vector2(0, -50)) == outer, "up-down drag scrolls the outer list")
	check(TouchInput.pick_scroll(cands, Vector2(-50, 5)) == inner, "a sideways drag scrolls the inner strip")
	for n in [l["sc"], outer]:
		n.free()
	completed = true

func test_touch_scroll_events_take_over_the_drag():
	var l = _list()
	var ti = TouchInput.new()
	ti.enabled = true
	ti.test_under = l["card"]
	var press = InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	press.position = Vector2(50, 50)
	check(not ti.touch_scroll(press), "the press itself goes on to the control (taps still work)")
	var jitter = InputEventMouseMotion.new()
	jitter.position = Vector2(53, 47)
	check(ti.touch_scroll(jitter), "a tiny jitter is held back, so it can't cancel a tap")
	check(ti.scroll_list == null, "no scroll yet")
	var drag = InputEventMouseMotion.new()
	drag.position = Vector2(50, -10)
	check(ti.touch_scroll(drag), "a real drag is used for scrolling")
	check(ti.scroll_list == l["sc"], "the list under the finger scrolls")
	var release = press.duplicate()
	release.pressed = false
	check(not ti.touch_scroll(release), "the release goes on (the press was cancelled when the scroll began)")
	# a sideways drag that starts on a slider leaves it to the slider
	ti.test_under = l["slider"]
	ti.touch_scroll(press)
	var side = InputEventMouseMotion.new()
	side.position = Vector2(110, 52)
	check(not ti.touch_scroll(side) and ti.scroll_list == null, "sideways over a slider: not a scroll")
	ti.touch_scroll(release)
	ti.free()
	l["sc"].free()
	completed = true

func test_graph_nodes_keep_their_drags():
	var canvas = GraphCanvas.new()
	canvas.setup([{"id": "a", "x": 0, "y": 0}], [], "a")
	check(canvas.owns_drag(canvas.center_of("a")), "a finger on a node drags the node")
	check(not canvas.owns_drag(canvas.center_of("a") + Vector2(0, 300)), "empty canvas does not")
	canvas.free()
	completed = true

func test_option_buttons_open_on_lift_in_lists():
	var ti = TouchInput.new()
	ti.enabled = true
	var sc = ScrollContainer.new()
	var ob = OptionButton.new()
	sc.add_child(ob)
	ti.adapt(ob)
	check(ob.action_mode == BaseButton.ACTION_MODE_BUTTON_RELEASE, "a drop-down in a list opens when the finger lifts, so a drag over it scrolls")
	ti.free()
	sc.free()
	completed = true

func test_edge_margins():
	check(SettingsModel.DEFAULTS["edge_margin"] == "auto", "edge space is automatic by default")
	check(SettingsModel.TAB_KEYS["display"].has("edge_margin"), "Display tab resets it")
	check(SettingsModel.edge_margins({}) == [14, 14, 14, 14], "a PC keeps the old 14 px margin")
	check(SettingsModel.edge_margins({}, Rect2i(), Vector2i.ZERO, 1.0, true) == [24, 19, 24, 19], "touch screens get a little more for rounded corners")
	check(SettingsModel.edge_margins({"edge_margin": "off"}, Rect2i(), Vector2i.ZERO, 1.0, true) == [14, 14, 14, 14], "None turns that off")
	check(SettingsModel.edge_margins({"edge_margin": "large"}) == [54, 34, 54, 34], "Large adds 40 at the sides and 20 top and bottom")
	# a 2400x1080 phone with a camera hole on the left (90 px) and a 1778x800 layout (0.74 layout px per pixel)
	var m = SettingsModel.edge_margins({"edge_margin": "off"}, Rect2i(90, 0, 2310, 1080), Vector2i(2400, 1080), 1778.0 / 2400.0)
	check(m == [14 + 67, 14, 14, 14], "the camera hole is kept clear: %s" % [m])
	m = SettingsModel.edge_margins({"edge_margin": "off"}, Rect2i(0, 0, 1400, 1080), Vector2i(2400, 1080), 1.0)
	check(m[2] == 14 + 480, "a bogus safe area never takes more than a fifth of the screen: %s" % [m])
	completed = true

func test_main_applies_edge_margins():
	var ui = make_ui(21)
	check(ui.edge_margins == [14, 14, 14, 14] and ui.screen_root.get_theme_constant("margin_left") == 14, "default margins")
	check(ui._content_w() == 1252, "the battle lays out in 1252 px as before")
	ui.profile["settings"]["edge_margin"] = "large"
	ui.apply_settings()
	check(ui.screen_root.get_theme_constant("margin_left") == 54 and ui.screen_root.get_theme_constant("margin_top") == 34, "Large margins applied")
	check(ui._content_w() == 1280 - 108, "the battle table shrinks to fit: %d" % ui._content_w())
	ui._refresh()
	check(ui.screen == "combat", "battle still draws")
	ui.profile["settings"].erase("edge_margin")
	ui.apply_settings()
	check(ui.edge_margins == [14, 14, 14, 14], "back to normal")
	completed = true

func test_quests_page_scrolls_as_one_list():
	var ui = make_ui(21)
	ui.menus.show_quests()
	var sc = ui.menus.quests_scroll
	check(sc != null and sc is ScrollContainer, "the page has one scroll list")
	var inner = 0
	var stack = [sc.get_child(0)]
	while not stack.is_empty():
		var n = stack.pop_back()
		if n is ScrollContainer:
			inner += 1
		stack.append_array(n.get_children())
	check(inner == 0, "achievements are part of the page, not a small list of their own")
	completed = true
