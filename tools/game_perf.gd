extends SceneTree
# Dev tool: times start-up, a battle played by bots through the real UI, and the adventure map (headless = CPU only).
#   godot --headless --path . --audio-driver Dummy -s tools/game_perf.gd -- [WxH]
var ui
var frame_times = []
var last = 0
var AIPlayer = preload("res://src/ai/ai_player.gd")

func _initialize():
	var view = Vector2i(1778, 800)
	for a in OS.get_cmdline_user_args():
		if "x" in a and a.get_slice("x", 0).is_valid_int():
			view = Vector2i(int(a.get_slice("x", 0)), int(a.get_slice("x", 1)))
	DisplayServer.window_set_size(view)
	root.content_scale_size = view
	var t = Time.get_ticks_usec()
	ui = load("res://src/ui/main.gd").new()
	ui.save_root = "user://perf_profiles"
	ui.size = Vector2(view)
	root.add_child(ui)
	print("%-44s %8.1f ms" % ["start-up (main._ready)", (Time.get_ticks_usec() - t) / 1000.0])
	process_frame.connect(_tick)
	_run.call_deferred()

func _tick():
	var now = Time.get_ticks_usec()
	if last != 0:
		frame_times.append((now - last) / 1000.0)
	last = now

func timed(label, f):
	var s = Time.get_ticks_usec()
	f.call()
	print("%-44s %8.1f ms   nodes %d" % [label, (Time.get_ticks_usec() - s) / 1000.0, get_node_count()])

func report(label):
	var mx = 0.0
	var sum = 0.0
	var slow = 0
	for f in frame_times:
		mx = max(mx, f)
		sum += f
		if f > 33.0:
			slow += 1
	print("%-44s avg %6.1f ms  max %6.1f ms  over 33 ms: %d of %d frames" % [label, sum / max(1, frame_times.size()), mx, slow, frame_times.size()])
	frame_times.clear()

func frames(n):
	for i in range(n):
		await process_frame

func _run():
	await frames(5)
	report("main menu frames")
	timed("reload_content", func(): ui.reload_content())
	timed("show_menu", func(): ui.show_menu())
	await frames(30)
	report("main menu frames")
	# A battle: the player side is a bot too; every move goes through the UI with animations on.
	timed("start battle", func(): ui.start_game("base:enc_hours", 7))
	await frames(30)
	report("battle: first frames")
	var bot = AIPlayer.new("midrange")
	var moves = 0
	var move_ms = []
	var t0 = Time.get_ticks_msec()
	while ui.game != null and ui.game.phase != "over" and moves < 400 and Time.get_ticks_msec() - t0 < 120000:
		if ui.game.phase == "mulligan" or ui.game.priority == 0:
			var s = Time.get_ticks_usec()
			ui._do(bot.choose(ui.game, 0))
			move_ms.append((Time.get_ticks_usec() - s) / 1000.0)
			moves += 1
		await process_frame
	report("battle: frames while playing (%d moves)" % moves)
	move_ms.sort()
	if not move_ms.is_empty():
		print("%-44s median %6.1f ms  90th %6.1f ms  max %6.1f ms" % ["battle: one move (redraw included)", move_ms[move_ms.size() / 2], move_ms[int(move_ms.size() * 0.9)], move_ms[-1]])
	# Adventure map.
	var adv = ui.db.adventures.keys()[0]
	var champ = ui.db.champions.keys().filter(func(c): return ui.progression.why_locked(c) == "")[0]
	timed("start adventure (map)", func(): ui.start_adventure(adv, champ, 5))
	await frames(60)
	report("adventure map frames")
	if ui.run == null:
		print("no adventure started")
		quit()
		return
	timed("show_map again", func(): ui.adventure_ui.show_map())
	await frames(30)
	report("adventure map frames")
	quit()
