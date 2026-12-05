extends SceneTree
# Dev tool: times big list screens (building them, and the frames after). CPU only when run headless:
#   godot --headless --path . --audio-driver Dummy -s tools/list_perf.gd -- [WxH] [screen...]
# Screens: champions, adventure, codex, cards, studio, decks (default: all).
var ui
var CW = preload("res://src/ui/card_widget.gd")
var frame_times = []
var last = 0

func _initialize():
	var args = OS.get_cmdline_user_args()
	var view = Vector2i(1778, 800)
	var only = []
	for a in args:
		if "x" in a and a.get_slice("x", 0).is_valid_int():
			view = Vector2i(int(a.get_slice("x", 0)), int(a.get_slice("x", 1)))
		else:
			only.append(a)
	DisplayServer.window_set_size(view)
	root.content_scale_size = view
	ui = load("res://src/ui/main.gd").new()
	ui.save_root = "user://perf_profiles"
	ui.size = Vector2(view)
	root.add_child(ui)
	process_frame.connect(_tick)
	_run.call_deferred(only)

func _tick():
	var now = Time.get_ticks_usec()
	if last != 0:
		frame_times.append((now - last) / 1000.0)
	last = now

func timed(label, f):
	var s = Time.get_ticks_usec()
	f.call()
	print("%-44s %8.1f ms   nodes %d" % [label, (Time.get_ticks_usec() - s) / 1000.0, get_node_count()])

func frames(n, label, each = null):
	frame_times.clear()
	for i in range(n):
		await process_frame
		if each != null:
			each.call()
	var mx = 0.0
	var sum = 0.0
	for f in frame_times:
		mx = max(mx, f)
		sum += f
	print("%-44s avg %6.1f ms  max %6.1f ms  (%d frames, %d pictures decoded)" % [label, sum / max(1, frame_times.size()), mx, frame_times.size(), CW.art_loads])

func _scroller(node):
	while node != null and not (node is ScrollContainer):
		node = node.get_parent()
	return node

func _run(only):
	await frames(5, "main menu")
	print("champions %d, cards %d" % [ui.db.champions.size(), ui.db.cards.size()])
	var want = func(n): return only.is_empty() or only.has(n)
	if want.call("champions"):
		timed("champions: open", func(): ui.menus.show_champions())
		await frames(60, "champions: frames after opening")
		var ids = ui.db.champions.keys()
		timed("champions: pick one", func(): ui.menus.show_champions(ids[50]))
		await frames(20, "champions: frames after pick")
		timed("champions: search keystroke", func():
			ui.menus.set_champion_filters("a")
			ui.menus._fill_roster(ui.menus.roster_grid))
		await frames(20, "champions: frames after search")
		ui.menus.set_champion_filters("")
		ui.menus._fill_roster(ui.menus.roster_grid)
		await frames(200, "champions: settle")
		var sc = _scroller(ui.menus.roster_grid)
		await frames(60, "champions: scrolling", func(): sc.scroll_vertical += 30)
	if want.call("adventure"):
		var ids = ui.db.adventures.keys()
		timed("adventure champions: open", func(): ui.menus.show_adventure_champions(ids[0]))
		await frames(60, "adventure champions: frames after")
		var sc = _scroller(ui.menus.pick_flow)
		await frames(60, "adventure champions: scrolling", func(): sc.scroll_vertical += 30)
	if want.call("screens"):
		var shots = [["menu", func(): ui.menus.show_menu()],
			["adventures", func(): ui.menus.show_adventures()],
			["modes", func(): ui.menus.show_modes()],
			["quests", func(): ui.menus.show_quests()],
			["battles", func(): ui.menus.show_battles()],
			["cosmetics", func(): ui.menus.show_cosmetics()],
			["constellation", func(): ui.menus.show_constellation(ui.db.champions.keys()[0])],
			["cards library", func(): ui.show_cards()],
			["deckbuilder", func(): ui.cards_ui.set_tab("decks")],
			["sandbox", func(): ui.show_sandbox()],
			["settings", func(): ui.menus.show_settings()]]
		for k in ["cards", "champions", "keywords", "relics", "powers", "bosses", "regions"]:
			shots.append(["codex " + k, func():
				ui.menus.show_codex()
				ui.menus.codex_screen.set_kind(k)])
		for k in ["cards", "items", "powers", "relics", "decks", "encounters", "champions", "constellations", "adventures", "keywords"]:
			shots.append(["studio " + k, func():
				ui.show_studio()
				ui.studio.select_kind(k)])
		for sh in shots:
			timed(sh[0] + ": open", sh[1])
			await frames(30, sh[0] + ": 30 frames after")
	quit()
