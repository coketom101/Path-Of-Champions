extends "res://tests/suite.gd"
# Full screen by default on PC, the screen-shape fit, F11 / Alt+Enter, and the adventure map's drag and zoom
# (Thomas, 2026-12-05).
const SettingsModel = preload("res://src/ui/settings_model.gd")
const MapPan = preload("res://src/ui/map_pan.gd")
const NodeButton = preload("res://src/ui/node_button.gd")
const SaveSystem = preload("res://src/save/save_system.gd")

func test_full_screen_is_the_default_and_old_saves_follow():
	check(SettingsModel.value({}, "window_mode") == "borderless", "a new save starts full screen")
	# never touched the window: the old default (window, no size picked) moves to full screen once
	var s = SettingsModel.migrate({"window_mode": "windowed", "fullscreen": false})
	check(SettingsModel.value(s, "window_mode") == "borderless" and s.get("fullscreen_default_on") == true, "an untouched window becomes full screen")
	check(not s.has("fullscreen"), "and the old switch no longer says window")
	# picked a window size: a deliberate window stays a window
	s = SettingsModel.migrate({"window_mode": "windowed", "window_size": "1600x900"})
	check(SettingsModel.value(s, "window_mode") == "windowed", "a chosen window size keeps the window")
	# full screen choices are kept as they are
	s = SettingsModel.migrate({"window_mode": "fullscreen"})
	check(s["window_mode"] == "fullscreen", "exclusive full screen stays")
	# after the one-time change, choosing a window sticks
	s = SettingsModel.migrate({"window_mode": "windowed", "fullscreen_default_on": true})
	check(s["window_mode"] == "windowed" and s["fullscreen"] == false, "a window chosen afterwards sticks")
	completed = true

func test_layout_fills_common_screen_shapes():
	var cases = [[Vector2i(1920, 1080), Vector2i(1422, 800), true], [Vector2i(1366, 768), Vector2i(1423, 800), true],
		[Vector2i(2560, 1440), Vector2i(1422, 800), true], [Vector2i(3840, 2160), Vector2i(1422, 800), true],
		[Vector2i(1920, 1200), Vector2i(1280, 800), false], [Vector2i(1280, 800), Vector2i(1280, 800), false],
		[Vector2i(2560, 1080), Vector2i(1896, 800), true], [Vector2i(3440, 1440), Vector2i(1911, 800), true],
		[Vector2i(5120, 1440), Vector2i(1920, 800), false], [Vector2i(1024, 768), Vector2i(1280, 800), false],
		[Vector2i(1280, 1024), Vector2i(1280, 800), false]]
	for c in cases:
		var fit = SettingsModel.desktop_fit(c[0])
		check(fit[0] == c[1] and fit[1] == c[2], "%s lays out as %s (got %s)" % [c[0], c[1], fit])
	completed = true

func test_tools_keep_their_window_and_keys_toggle():
	var ui = make_ui(71)
	check(not ui.owns_window(), "a test or tool hosts the game: not the game's own window")
	check(ui.window_mode({}) == "windowed", "so the full screen default leaves its window alone")
	check(ui.window_mode({"window_mode": "borderless"}) == "borderless", "a saved choice is still used")
	var f11 = InputEventKey.new()
	f11.keycode = KEY_F11
	f11.pressed = true
	check(ui.is_fullscreen_key(f11), "F11 switches")
	var enter = InputEventKey.new()
	enter.keycode = KEY_ENTER
	enter.pressed = true
	check(not ui.is_fullscreen_key(enter), "plain Enter does not")
	enter.alt_pressed = true
	check(ui.is_fullscreen_key(enter), "Alt+Enter does")
	ui.profile["settings"] = {"window_mode": "borderless"}
	ui._input(f11)
	check(ui.profile["settings"]["window_mode"] == "windowed" and ui.profile["settings"]["fullscreen"] == false, "F11 leaves full screen and saves it")
	ui._input(enter)
	check(ui.profile["settings"]["window_mode"] == "borderless", "Alt+Enter goes back")
	ui.key_capture = "confirm"
	ui._input(f11)
	check(ui.profile["settings"]["window_mode"] == "borderless", "not while Settings waits for a new key")
	ui.key_capture = ""
	# a wider screen lays a battle out again at the new width
	ui.fit_window_shape(Vector2i(1920, 1080))
	check(ui.layout_size == Vector2i(1422, 800), "16:9 gives a 1422 wide layout")
	ui.fit_window_shape(Vector2i(1024, 768))
	check(ui.layout_size == Vector2i(1280, 800), "4:3 keeps 1280x800")
	completed = true

func _pan(view, extent):
	var pan = MapPan.new()
	pan.view_override = view
	var c = Control.new()
	pan.set_content(c, extent)
	return pan

func _button(index, pressed, at):
	var e = InputEventMouseButton.new()
	e.button_index = index
	e.pressed = pressed
	e.position = at
	return e

func _move(at):
	var e = InputEventMouseMotion.new()
	e.position = at
	return e

func test_map_pan_rules():
	var pan = _pan(Vector2(1000, 500), Vector2(1800, 760))
	check(pan.room() == Vector2(800, 260) and pan.can_pan(), "a map bigger than its panel can move")
	check(pan.pan_by(Vector2(-300, -100)) == Vector2(-300, -100) and pan.offset == Vector2(-300, -100), "dragging left shows what is further right")
	pan.pan_by(Vector2(-5000, -5000))
	check(pan.offset == Vector2(-800, -260), "it stops at the far corner")
	pan.pan_by(Vector2(9000, 9000))
	check(pan.offset == Vector2.ZERO, "and at the near one")
	pan.focus_on(Vector2(900, 380))
	check(pan.offset == Vector2(-400, -130), "focus puts a stop in the middle")
	pan.focus_on(Vector2(1790, 750))
	check(pan.offset == Vector2(-800, -260), "as far as the edges allow")
	# zoom keeps the point under the pointer still
	pan.offset = Vector2(-400, -130)
	var seen = [0.0]
	pan.zoom_changed = func(z): seen[0] = z
	var at = Vector2(500, 250)
	var before = (at - pan.offset) / pan.zoom
	pan.zoom_at(at, 1.25)
	check(is_equal_approx(pan.zoom, 1.25) and ((at - pan.offset) / pan.zoom).distance_to(before) < 0.01, "zooming in keeps the point under the pointer")
	check(is_equal_approx(seen[0], 1.25), "the screen hears the new zoom")
	pan.zoom_at(at, 100.0)
	check(is_equal_approx(pan.zoom, MapPan.ZOOM_MAX), "zoom stops at its largest")
	pan.zoom_at(at, 0.001)
	check(is_equal_approx(pan.zoom, MapPan.ZOOM_MIN) and pan.offset == Vector2.ZERO, "and smallest; a map that fits sits at the corner")
	check(is_equal_approx(pan.fit_zoom(), 1000.0 / 1800.0), "the zoom that shows the whole map")
	check(not _pan(Vector2(1000, 500), Vector2(600, 300)).can_pan(), "a small map does not move")
	pan.free()
	completed = true

func test_map_follows_you_and_back_to_me():
	var pan = _pan(Vector2(1000, 500), Vector2(1800, 760))
	var back = Button.new()
	back.size = Vector2(120, 34)
	pan.set_home_button(back)
	var seen = [Vector2.ZERO]
	pan.moved = func(o): seen[0] = o
	pan.open_on(Vector2(900, 380))
	check(pan.offset == Vector2(-400, -130) and not pan.is_away() and not back.visible, "the map opens centred on where you are")
	pan.pan_by(Vector2(-200, 0))
	check(pan.is_away() and back.visible, "after looking around, Back to me shows")
	check(seen[0] == Vector2(-600, -130), "the screen hears where the map is")
	check(back.position == Vector2(1000, 500) - back.size - Vector2(12, 12), "in the corner of the map")
	back.pressed.emit()
	check(pan.offset == Vector2(-400, -130) and not back.visible, "it brings the map back and hides again")
	pan.pan_by(Vector2(-20, 0))
	check(not pan.is_away(), "a small nudge is not away")
	# the next map starts where the last one was and goes to the new place (at once outside the scene tree)
	var next = _pan(Vector2(1000, 500), Vector2(1800, 760))
	next.open_on(Vector2(1300, 380), Vector2(-400, -130))
	check(next.offset == Vector2(-800, -130), "the next map ends on the new stop")
	next.free()
	pan.free()
	completed = true

func test_map_drag_and_tap():
	var pan = _pan(Vector2(1000, 500), Vector2(1800, 760))
	# a short press that hardly moves is a tap: the map leaves every event alone
	check(not pan.handle(_button(MOUSE_BUTTON_LEFT, true, Vector2(400, 300))), "the press goes on to the stop")
	check(not pan.handle(_move(Vector2(404, 302))), "a tiny move is still a tap")
	check(not pan.handle(_button(MOUSE_BUTTON_LEFT, false, Vector2(404, 302))) and pan.offset == Vector2.ZERO, "so the stop is tapped and the map stays")
	# a real drag moves the map and takes the moves away from the stops
	pan.handle(_button(MOUSE_BUTTON_LEFT, true, Vector2(400, 300)))
	check(pan.handle(_move(Vector2(340, 280))) and pan.is_dragging(), "past the slop it is a drag")
	check(pan.offset == Vector2(-60, -20), "the map follows the pointer from where it went down")
	pan.handle(_move(Vector2(200, 250)))
	check(pan.offset == Vector2(-200, -50), "and keeps following")
	pan.handle(_button(MOUSE_BUTTON_LEFT, false, Vector2(200, 250)))
	check(not pan.is_dragging() and not pan.handle(_move(Vector2(100, 100))) and pan.offset == Vector2(-200, -50), "lifting ends the drag")
	# the wheel zooms, the right button drags too
	check(pan.handle(_button(MOUSE_BUTTON_WHEEL_UP, true, Vector2(500, 250))) and pan.zoom > 1.0, "wheel up zooms in")
	check(pan.handle(_button(MOUSE_BUTTON_WHEEL_DOWN, true, Vector2(500, 250))) and is_equal_approx(pan.zoom, 1.0), "wheel down zooms back")
	pan.handle(_button(MOUSE_BUTTON_RIGHT, true, Vector2(500, 250)))
	pan.handle(_move(Vector2(450, 250)))
	check(pan.offset == Vector2(-250, -50), "the right button drags as well")
	check(pan.handle(_button(MOUSE_BUTTON_RIGHT, false, Vector2(450, 250))), "and its release is the map's")
	# two fingers pinch
	var t0 = InputEventScreenTouch.new()
	t0.index = 0
	t0.pressed = true
	t0.position = Vector2(400, 250)
	var t1 = InputEventScreenTouch.new()
	t1.index = 1
	t1.pressed = true
	t1.position = Vector2(600, 250)
	pan.handle(t0)
	pan.handle(t1)
	var d = InputEventScreenDrag.new()
	d.index = 1
	d.position = Vector2(700, 250)
	check(pan.handle(d) and is_equal_approx(pan.zoom, 1.5), "spreading two fingers zooms in")
	pan.free()
	completed = true

func test_adventure_map_opens_on_the_next_stops():
	SaveSystem.new("user://test_adv_profiles").delete_run("default")
	var ui = runner.make_adventure_ui()
	ui.start_adventure("base:adv_ashen_road", "base:starter_orla", 316)
	ui.map_zoom = 1.3
	ui.show_run()
	# outside the scene tree the map drawn by start_adventure is still there (queued for deletion): take the newest
	var pans = ui.screen_root.find_children("MapPan", "", true, false)
	var pan = pans[-1] if not pans.is_empty() else null
	check(pan != null and pan.content != null, "the map sits in its pan control")
	if pan != null:
		check(is_equal_approx(pan.zoom, 1.3), "it opens at the zoom last used")
		var stops = pan.content.get_children().filter(func(c): return c is NodeButton)
		check(stops.size() >= 10, "with every stop on it")
		pan.view_override = Vector2(900, 400)
		pan.zoom_at(Vector2(450, 200), 1.0 / 1.3)
		check(is_equal_approx(ui.map_zoom, 1.0), "and the game remembers a new zoom")
		check(pan.home != null and pan.home_button != null and pan.home_button.name == "BackToMe", "it knows where you are and has a Back to me button")
		check(not pan.is_away(), "and opens there")
		check(ui.map_last.get("key", "") == "base:adv_ashen_road|316" and ui.map_last.has("offset"), "the game remembers where the map was for the next stop")
	completed = true

func test_shop_leave_button_is_pinned():
	# 0.35: the removal list grew with every card bought and pushed Leave shop off the bottom of the screen.
	# Now the wares and the list share one scroll list and Leave sits under it (tools/shop_check.gd checks the
	# real layout at PC and phone sizes).
	SaveSystem.new("user://test_adv_profiles").delete_run("default")
	var ui = runner.make_adventure_ui()
	ui.start_adventure("base:adv_ashen_road", "base:starter_orla", 317)
	ui.screenshot_setup("shop")
	check(ui.run.state["status"] == "shop", "a shop is open")
	for id in ui.db.content_card_ids().slice(0, 60):
		ui.run.state["deck"].append(id)   # a deck with dozens of different cards
	ui.show_run()
	var leaves = ui.screen_root.find_children("LeaveShop", "", true, false)
	var leave = leaves[-1] if not leaves.is_empty() else null
	check(leave != null, "the shop has its Leave button")
	if leave != null:
		var p = leave.get_parent()
		var in_scroll = false
		while p != null and p != ui.screen_root:
			if p is ScrollContainer:
				in_scroll = true
			p = p.get_parent()
		check(not in_scroll, "Leave shop is outside every scroll list")
		var scroll = ui.screen_root.find_children("ShopScroll", "", true, false)[-1]
		check(scroll.find_child("ShopCounter", true, false) != null and scroll.find_child("RemovalList", true, false) != null, "the wares and the removal list scroll together")
		var footer = leave.get_parent().get_parent()
		var page = ui.screen_root.find_children("PageScroll", "", true, false)[-1]
		check(footer.name == "PageFooter" and footer.visible and footer.get_parent() == page.get_parent() and footer.get_index() > page.get_index() and page.is_ancestor_of(scroll), "and Leave sits in the page's footer, right under them")
		check(scroll.find_child("RemovalList", true, false).get_child_count() >= 50, "however long the list is")
		var shelf = scroll.find_child("Wares", true, false)
		check(shelf != null and shelf.get_child_count() == ui.run.state["offer"]["items"].size(), "every ware is on the shelf")
		leave.pressed.emit()
		check(ui.run.state["status"] != "shop", "Leave shop leaves")
	completed = true

func _shop(ui, cards, powers, items, upgrades):
	ui.run.state["offer"] = ui.run._make_shop({"cards": cards, "powers": powers, "items": items, "upgrades": upgrades})
	ui.show_run()
	return ui.screen_root.find_children("Wares", "", true, false)[-1]

func test_shop_wares_fit_one_page():
	# Thomas (0.35, phone): eight wares ran off the right edge of the screen and took Leave shop with them. The
	# wares are sized so one row fits the shelf (tools/shop_check.gd checks the real layout at phone and PC sizes).
	SaveSystem.new("user://test_adv_profiles").delete_run("default")
	var ui = runner.make_adventure_ui()
	ui.start_adventure("base:adv_ashen_road", "base:starter_orla", 317)
	ui.screenshot_setup("shop")
	var screens = ui.adventure_ui
	var with_panel = screens.ware_room(true)
	var without = screens.ware_room(false)
	check(without.x == with_panel.x + 284 and with_panel.x < ui._content_w() and with_panel.y > 300 and with_panel.y < 600,
		"the shelf's room: %s beside the run panel, %s without it" % [with_panel, without])
	# a small shop: full size, the run panel stays
	var row = _shop(ui, 2, 1, 0, 0)
	var panel = ui.screen_root.find_children("RunPanel", "", true, false)[-1]
	check(row.get_child_count() == 3 and screens.ware_scale == 1.0 and panel.visible, "three wares are full size beside the run panel")
	check(row.get_combined_minimum_size().x <= with_panel.x, "and fit the shelf")
	# a big shop: one row that fits, smaller wares, the run panel makes room
	row = _shop(ui, 5, 2, 1, 1)
	panel = ui.screen_root.find_children("RunPanel", "", true, false)[-1]
	var n = ui.run.state["offer"]["items"].size()
	check(n >= 8 and row.get_child_count() == n, "a big shop shows all %d wares" % n)
	check(not panel.visible, "the run panel makes room for them")
	check(screens.ware_scale < 1.0 and screens.ware_scale >= screens.WARE_SCALE_MIN, "they are drawn smaller (%.2f)" % screens.ware_scale)
	var need = row.get_combined_minimum_size()
	check(row is HFlowContainer or (need.x <= without.x and need.y <= without.y + 1), "and the row fits the page (%s in %s)" % [need, without])
	check(row.find_children("Price", "", true, false).size() == n, "each with its price")
	var short = row.find_children("Price", "", true, false)[0].find_children("*", "Label", true, false)[0].text
	check(not short.contains("GOLD"), "a small ware's price is the coin and the number (%s)" % short)
	# far too many wares for one row: they wrap, nothing is pushed off the page
	row = _shop(ui, 14, 2, 1, 1)
	check(row is HFlowContainer and screens.ware_scale == screens.WARE_SCALE_MIN, "a shelf too full for one row wraps at the smallest size")
	# the guided adventure keeps its coach panel
	ui.run.state["guided"] = {}
	row = _shop(ui, 5, 2, 1, 1)
	panel = ui.screen_root.find_children("RunPanel", "", true, false)[-1]
	check(panel.visible and row.get_child_count() == ui.run.state["offer"]["items"].size(), "a guided run keeps the run panel and still shows every ware")
	ui.run.state.erase("guided")
	# buying still works on the fitted shelf
	row = _shop(ui, 5, 2, 1, 1)
	ui.run.state["gold"] = 500
	var deck = ui.run.state["deck"].size()
	screens._on_buy(0)
	check(ui.run.state["deck"].size() == deck + 1 and ui.run.state["offer"]["items"][0]["sold"], "a ware can be bought")
	var leave = ui.screen_root.find_children("LeaveShop", "", true, false)[-1]
	leave.pressed.emit()
	check(ui.run.state["status"] != "shop", "and Leave shop leaves")
	completed = true
