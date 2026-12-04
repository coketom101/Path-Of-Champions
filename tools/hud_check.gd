extends SceneTree
# Dev tool: plays every boss fight of the loaded adventures with a bot on your side and checks after each move
# that the battle HUD (both Nexus orbs, both mana rows, both deck and hand counts) is inside the window.
#   xvfb-run -a godot --path . --audio-driver Dummy -s tools/hud_check.gd -- <width> <height> [touch [ui_text_size]]
# "touch" fits the layout like a phone (TouchInput.layout_size). Prints "BAD ..." lines (and saves the first
# frames to /tmp/shots/) and ends with "hud check done, bad=N".
const TouchInput = preload("res://src/ui/touch_input.gd")
const AIPlayer = preload("res://src/ai/ai_player.gd")
var ui
var frames = 0
var view = Vector2i(1280, 800)
var bosses = []
var bi = 0
var steps = 0
var bot
var out = "/tmp/shots/"   # where frames with a problem are saved
var bad = 0

func _initialize():
	var args = OS.get_cmdline_user_args()
	view = Vector2i(int(args[0]), int(args[1]))
	var touch = args.size() > 2 and args[2] == "touch"
	TouchInput.force = touch
	DisplayServer.window_set_size(view)
	if touch:
		root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
		root.content_scale_size = TouchInput.layout_size(view)
	ui = load("res://src/ui/main.tscn").instantiate()
	ui.save_root = "user://probe_profiles"
	root.add_child(ui)
	bot = AIPlayer.new("aggressive")

func _start():
	if bi >= bosses.size():
		print("hud check done, bad=", bad)
		quit()
		return
	var b = bosses[bi]
	ui.saves.delete_run(ui.PROFILE)
	ui.profile["sandbox"] = true
	ui.profile["settings"]["enemy_pace"] = "instant"
	ui.profile["settings"]["effects"] = "off"
	if OS.get_cmdline_user_args().size() > 3:
		ui.profile["settings"]["ui_text_size"] = OS.get_cmdline_user_args()[3]
		ui.profile["settings"]["text_size"] = "larger"
		ui.apply_settings()
	ui.start_adventure(b[0], "base:starter_veyra", 42 + bi)
	var adv = ui.db.adventures[b[0]]
	for n in adv["nodes"]:
		if n.get("next", []).has(b[1]):
			ui.run.state["position"] = n["id"]
	ui.run.state["completed"] = adv["nodes"].map(func(n): return n["id"]).filter(func(x): return x != b[1])
	ui.run.enter(b[1])
	ui.show_run()
	steps = 0

func _check(tag):
	var vr = root.get_visible_rect()
	var items = {"my nexus": ui.nexus_widgets[ui.ME], "foe nexus": ui.nexus_widgets[ui.FOE], "my mana": ui.mana_widgets[ui.ME], "foe mana": ui.mana_widgets[ui.FOE], "my deck": ui.deck_piles[ui.ME], "foe deck": ui.deck_piles[ui.FOE]}
	var missing = []
	for k in items:
		var w = items[k]
		if w == null or not is_instance_valid(w) or not w.is_inside_tree():
			continue
		var r = w.get_global_rect()
		if not vr.encloses(r.grow(-2)):
			missing.append("%s %s" % [k, r])
	var sr = ui.screen_root.get_global_rect()
	if not missing.is_empty():
		bad += 1
		print("BAD ", tag, " ", missing, " screen_root ", sr, " vr ", vr)
		if bad < 4 or bad % 50 == 0:
			root.get_texture().get_image().save_png(out + "bad_%d.png" % bad)

func _process(_d):
	frames += 1
	if frames == 2:
		for a in ui.db.adventures.values():
			for n in a["nodes"]:
				if n.get("type", "") == "boss":
					bosses.append([a["id"], n["id"]])
		print(bosses.size(), " bosses")
		_start()
		return false
	if frames % 3 != 0:
		return false
	var g = ui.game
	if ui.screen != "combat" or g == null:
		bi += 1
		_start()
		return false
	_check("%s %s step %d round %d" % [bosses[bi][0], bosses[bi][1], steps, g.round_num])
	if g.phase == "over" or steps > 300:
		print(bosses[bi], " finished: winner ", g.winner, " round ", g.round_num)
		bi += 1
		_start()
		return false
	var who = 0 if g.phase == "mulligan" and not g.players[0]["mulligan_done"] else ui.ME
	if g.phase == "mulligan" and g.players[0]["mulligan_done"]:
		who = 1
	ui._do(bot.choose(g, who))
	steps += 1
	return false
