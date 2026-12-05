extends "res://tests/suite.gd"
# Adventure screens fit the page whatever the run holds (Thomas, 0.37 on his phone: "still have the error with shops
# getting rid of the Leave button"; a run with many powers and relics made the run panel taller than the screen and
# pushed the bottom of every adventure screen, Leave shop, Reroll and Skip included, off it).
# The real layout is checked by tools/shop_check.gd (real taps and drags) and tools/scroll_check.gd heavy.
const SaveSystem = preload("res://src/save/save_system.gd")
const TouchInput = preload("res://src/ui/touch_input.gd")

func _heavy_run() -> Variant:
	SaveSystem.new("user://test_adv_profiles").delete_run("default")
	var ui = runner.make_adventure_ui()
	ui.start_adventure("base:adv_ashen_road", "base:starter_orla", 317)
	ui.screenshot_setup("shop")
	var s = ui.run.state
	var n = 0
	for id in ui.db.powers.keys():
		var p = ui.db.powers[id]
		if n < 30 and str(id).begins_with("base:") and str(p.get("text", "")).length() > 70 and not s["powers"].has(id):
			s["powers"].append(id)
			n += 1
	s["gold"] = 999
	ui.show_run()
	return ui

func _last(ui, name) -> Variant:
	var found = ui.screen_root.find_children(name, "", true, false)
	return found[-1] if not found.is_empty() else null

func _inside(node, ancestor) -> bool:
	var p = node.get_parent()
	while p != null:
		if p == ancestor:
			return true
		p = p.get_parent()
	return false

func test_run_panel_never_outgrows_the_page():
	var ui = _heavy_run()
	check(ui.run.state["powers"].size() >= 30, "the run owns %d powers" % ui.run.state["powers"].size())
	var panel = _last(ui, "RunPanel")
	var screens = ui.adventure_ui
	# a scroll list asks for no height: the panel's height no longer follows what the run owns
	var need = panel.get_combined_minimum_size().y
	check(need < 260, "the run panel asks for %d px of height with thirty powers (the Details box and its titles only)" % need)
	var run_scroll = _last(ui, "RunScroll")
	var details = _last(ui, "DetailScroll")
	check(run_scroll != null and run_scroll is ScrollContainer and _inside(run_scroll, panel), "powers, relics and the deck share one scroll list in the panel")
	check(_inside(_last(ui, "DeckRows"), run_scroll), "the deck is in it")
	var labels = run_scroll.find_children("*", "Label", true, false).filter(func(l): return l.text.contains("  -  "))
	check(labels.size() >= 30, "and so is every power (%d lines)" % labels.size())
	check(details != null and details is ScrollContainer and _inside(screens.detail_label, details), "the Details text has a box of its own")
	check(details.custom_minimum_size.y == screens.DETAIL_MIN_H, "which starts %d px tall" % screens.DETAIL_MIN_H)
	# the Details box grows with its text, up to a limit, and never shrinks back while the screen is up
	screens._detail("A short line.")
	check(details.custom_minimum_size.y == screens.DETAIL_MIN_H, "a short text leaves it as it is")
	var long_text = ""
	for i in range(60):
		long_text += "When an ally survives damage, grant it +1|+1 and drain 1 from the enemy Nexus. "
	screens._detail(long_text)
	check(details.custom_minimum_size.y == screens.DETAIL_MAX_H, "a very long text grows it to %d px and no further" % screens.DETAIL_MAX_H)
	check(panel.get_combined_minimum_size().y < 260 + screens.DETAIL_MAX_H, "the panel stays far smaller than the page")
	screens._detail("A short line.")
	check(details.custom_minimum_size.y == screens.DETAIL_MAX_H, "and it does not shrink back (the lists under it would jump)")
	check(screens.detail_label.text == "A short line.", "the text itself follows")
	completed = true

func test_every_adventure_page_can_scroll_as_a_whole():
	var ui = _heavy_run()
	var s = ui.run.state
	var seen = []
	for status in ["shop", "map", "healer", "removal", "event", "reward"]:
		var node_type = {"healer": "healer", "event": "event"}.get(status, "")
		if node_type != "":
			var nodes = ui.run.adventure()["nodes"].filter(func(x): return x.get("type", "") == node_type)
			if nodes.is_empty():
				continue
			s["node"] = nodes[0]["id"]
		if status == "removal":
			s["offer"] = {"left": 1, "removed": 0}
		if status == "reward":
			ui.run._grant({"choose": "power", "count": 3})
		else:
			s["status"] = status
		ui.show_run()
		var page = _last(ui, "PageScroll")
		var column = _last(ui, "PageColumn")
		check(page != null and page is ScrollContainer and column != null and column.get_parent() == page, "%s: the page's column sits in the page's scroll list" % status)
		check(page.size_flags_vertical & Control.SIZE_EXPAND and column.size_flags_vertical & Control.SIZE_EXPAND, "%s: which fills the page" % status)
		check(not _inside(_last(ui, "RunPanel"), page) and not _inside(_last(ui, "TitleBar"), page), "%s: the title bar and the run panel stay outside it" % status)
		var footer = _last(ui, "PageFooter")
		check(footer != null and not _inside(footer, page) and footer.get_parent() == page.get_parent(), "%s: and so does the footer for the screen's way out" % status)
		check(footer.visible == (status == "shop"), "%s: the footer shows only when a screen uses it" % status)
		seen.append(status)
	check(seen.size() >= 5, "checked %s" % [seen])
	completed = true

func _reward(ui, kind, count) -> Variant:
	ui.run.state["status"] = "map"
	ui.run._grant({"choose": kind, "count": count})
	ui.show_run()
	return _last(ui, "RewardRow")

func test_reward_choices_fit_the_page():
	# Three support champions were 34 px taller than a phone's page, and three two-version upgrades a few pixels
	# wider: the page grew past the screen and Reroll and Skip went with it. The choices are sized to the room.
	var ui = _heavy_run()
	var screens = ui.adventure_ui
	var room = screens.reward_room()
	check(room.x > 600 and room.x < ui._content_w() and room.y > 350 and room.y < 600, "the choices' room beside the run panel is %s" % room)
	for pair in [["card", 4], ["power", 4], ["relic", 3], ["item", 3], ["upgrade", 3], ["champion", 3]]:
		var row = _reward(ui, pair[0], pair[1])
		if ui.run.state["status"] != "reward":
			continue
		var need = row.get_combined_minimum_size()
		check(row.get_child_count() == ui.run.state["offer"]["options"].size(), "%s: every choice is shown (%d)" % [pair[0], row.get_child_count()])
		check(row is HFlowContainer or (need.x <= room.x and need.y <= room.y + 1), "%s: the choices fit the page at size %.2f (%s in %s)" % [pair[0], screens.reward_scale, need, room])
		check(screens.reward_scale >= screens.REWARD_SCALE_MIN and screens.reward_scale <= 1.0, "%s: the size is within its limits" % pair[0])
		check(screens._reward_faces.size() == row.get_child_count(), "%s: each choice has a card for the reveal" % pair[0])
	# cards and powers keep their full size on the standard page
	_reward(ui, "power", 3)
	check(screens.reward_scale == 1.0, "three powers are full size")
	# a short page: the same choices are drawn smaller
	var old = ui.edge_margins
	ui.edge_margins = [14, 120, 14, 120]
	var small_room = screens.reward_room()
	var row = _reward(ui, "champion", 3)
	if ui.run.state["status"] == "reward":
		var need = row.get_combined_minimum_size()
		check(screens.reward_scale < 1.0, "on a short page support champions are drawn smaller (%.2f)" % screens.reward_scale)
		check(need.y <= small_room.y + 1 or screens.reward_scale == screens.REWARD_SCALE_MIN, "and fit it (%s in %s)" % [need, small_room])
		var panels = row.find_children("SupportPanel_*", "", true, false)
		check(panels.size() == 3 and screens.last_support_panels.size() == 3, "all three champions are still offered")
	ui.edge_margins = old
	# choosing still works on fitted choices
	row = _reward(ui, "power", 3)
	var before = ui.run.state["powers"].size()
	screens._reward_faces[0].pressed.emit()
	check(ui.run.state["powers"].size() == before + 1, "a fitted choice can be taken")
	completed = true

func test_shop_room_allows_for_its_scroll_bar():
	var ui = _heavy_run()
	var screens = ui.adventure_ui
	var plain = screens.ware_room(false)
	check(screens.ware_room(false, 24.0).x == plain.x - 24, "the shelf's room leaves out the scroll bar's width")
	check(screens.ware_room(true).x == plain.x - screens.run_panel_room(), "and the run panel's real width (%d)" % screens.run_panel_room())
	check(screens.run_panel_room() >= screens.RUN_PANEL_W + 14, "which is at least %d" % (screens.RUN_PANEL_W + 14))
	var leave = _last(ui, "LeaveShop")
	var shelf = _last(ui, "ShopScroll")
	check(leave != null and not _inside(leave, shelf), "Leave shop stays outside the shelf's scroll list")
	leave.pressed.emit()
	check(ui.run.state["status"] != "shop", "and leaves, with thirty powers in the run")
	completed = true

func test_number_and_text_boxes_let_a_form_scroll():
	# The studio's reward tables and the sandbox are lists made mostly of number boxes: a finger drag starting on
	# one did nothing (0.37 sweep). The typing part of a number box and a text box whose text fits have nothing
	# of their own to drag up and down, so the list scrolls; the stepping arrows and a long text keep their drags.
	var sc = ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.size = Vector2(300, 100)
	var content = VBoxContainer.new()
	sc.add_child(content)
	content.size = Vector2(300, 500)
	var spin = SpinBox.new()
	content.add_child(spin)
	spin.size = Vector2(120, 32)
	spin.get_line_edit().set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	spin.get_line_edit().size = Vector2(96, 32)
	var typing = spin.get_line_edit().get_global_rect().get_center()
	var arrows = spin.get_global_rect().position + Vector2(112, 16)
	check(TouchInput.scroll_candidates(spin, typing) == [sc], "a drag starting on a number box's typing part scrolls the list")
	check(TouchInput.scroll_candidates(spin, arrows).is_empty(), "one starting on its arrows does not (they step while held)")
	check(TouchInput.blocked_axis(spin) == "h", "sideways drags stay with the number box (selecting its text)")
	var short = TextEdit.new()
	content.add_child(short)
	short.size = Vector2(200, 120)
	short.text = "One line."
	check(not TouchInput.text_scrolls(short) and TouchInput.scroll_candidates(short, Vector2.ZERO) == [sc], "a text box whose text fits lets the list scroll")
	var long = TextEdit.new()
	content.add_child(long)
	long.size = Vector2(200, 60)
	var lines = []
	for i in range(30):
		lines.append("Line %d" % i)
	long.text = "\n".join(PackedStringArray(lines))
	check(TouchInput.text_scrolls(long) and TouchInput.scroll_candidates(long, Vector2.ZERO).is_empty(), "a text box with more lines than it shows scrolls itself")
	sc.free()
	completed = true

func test_the_end_of_a_run_keeps_its_buttons_and_shows_rewards_first():
	var ui = _heavy_run()
	ui.screenshot_setup("adventure_end")
	var page = _last(ui, "PageScroll")
	var footer = _last(ui, "PageFooter")
	var back = _last(ui, "EndRunAdventures")
	check(back != null and footer.visible and _inside(back, footer) and not _inside(back, page), "the buttons that end the run sit in the footer, outside every scroll list")
	var rewards = _last(ui, "ResultsRewards")
	var powers = _last(ui, "ResultsPowers")
	var stats = _last(ui, "ResultsStats")
	check(rewards != null and stats != null, "the end screen lists the run's numbers and its rewards")
	if rewards != null and stats != null:
		check(rewards.get_parent() == stats.get_parent() and rewards.get_index() > stats.get_index(), "the rewards come right after the run's numbers")
		if powers != null:
			check(rewards.get_index() < powers.get_index(), "and before the list of powers picked, however long that is")
	completed = true
