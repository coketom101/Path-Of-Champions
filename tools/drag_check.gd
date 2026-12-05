extends SceneTree
# Dev tool: drags board units into the attack lane with real input events, by mouse and by finger, in a running game.
#   xvfb-run -a godot --path . --audio-driver Dummy -s tools/drag_check.gd -- [mouse|touch] [WxH] [out.png]
# Prints one "ok"/"FAIL" line per check and "drag check: N failures". The headless suite covers drop_unit_on's rules;
# this covers what only a running scene tree does: the press, the motion events reaching the unit, the drop.
const TouchInput = preload("res://src/ui/touch_input.gd")

var ui
var frame = 0
var step = 0
var wait_until = 0
var failures = 0
var mode = "mouse"
var out = ""
var units = []
var foe = null
var foe2 = null
var duel = null
var view = Vector2i(1280, 800)
var hold = 0   # frames the finger rests before it moves ("hold" as a fourth argument: past the long-press time)

func _initialize():
	var args = OS.get_cmdline_user_args()
	if args.size() > 0:
		mode = args[0]
	if args.size() > 1 and "x" in args[1]:
		view = Vector2i(int(args[1].get_slice("x", 0)), int(args[1].get_slice("x", 1)))
	if args.size() > 2:
		out = args[2]
	if args.size() > 3 and args[3] == "hold":
		hold = 50
	TouchInput.force = mode == "touch"
	DisplayServer.window_set_size(view)
	root.content_scale_size = view
	ui = load("res://src/ui/main.gd").new()
	ui.save_root = "user://drag_check_profiles"
	ui.size = Vector2(view)
	root.add_child(ui)

func check(ok, label):
	print(("ok   " if ok else "FAIL ") + label)
	if not ok:
		failures += 1

func press(pos, pressed):
	if mode == "touch":
		var e = InputEventScreenTouch.new()
		e.index = 0
		e.position = pos
		e.pressed = pressed
		Input.parse_input_event(e)
	else:
		var m = InputEventMouseButton.new()
		m.button_index = MOUSE_BUTTON_LEFT
		m.position = pos
		m.global_position = pos
		m.pressed = pressed
		m.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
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

# Drags from a to b in a few steps over several frames (returns the frames it needs).
var path = []
func drag(a, b, steps = 8):
	path = [["press", a]]
	for i in range(hold):
		path.append(["wait", a])
	for i in range(1, steps + 1):
		path.append(["move", a.lerp(b, i / float(steps))])
	path.append(["release", b])

func tap(at):
	path = [["press", at], ["release", at]]

func _run_path():
	if path.is_empty():
		return false
	var p = path.pop_front()
	if path.size() == 1 and out != "" and step == 2:   # mid-drag of the first unit: the lit lane
		root.get_texture().get_image().save_png(out.get_basename() + "_mid.png")
	if path.size() == 1 and out != "" and step == 5:   # mid-drag of the Challenger: the enemies it can challenge glow
		root.get_texture().get_image().save_png(out.get_basename() + "_glow.png")
	match p[0]:
		"press":
			press(p[1], true)
		"move":
			move(p[1], Vector2(0, -10))
		"release":
			press(p[1], false)
		"wait":
			pass
	return true

func _lane_point():
	var lane = ui.lane_rows[ui.ME]
	var r = lane.get_parent().get_global_rect() if is_instance_valid(lane.get_parent()) else lane.get_global_rect()
	return Vector2(r.get_center().x, r.position.y + r.size.y * 0.5)

func _process(_delta):
	frame += 1
	if frame < wait_until:
		return false
	if _run_path():
		return false
	match step:
		0:
			ui.profile["settings"]["enemy_pace"] = "instant"
			ui.start_game("base:enc_hours", 7)
			ui._on_confirm_mulligan()
			var gm = ui.game
			for p in range(2):
				gm.players[p]["board"].clear()
				gm.players[p]["landmarks"].clear()
			for i in range(3):
				units.append(gm.summon(0, "base:recruit"))
			foe = gm.summon(1, "base:recruit")
			gm.events.clear()
			gm.phase = "main"
			gm.stack.clear()
			gm.priority = 0
			gm.players[0]["attack_token"] = true
			ui._refresh()
			wait_until = frame + 5
		1:
			var w = ui.unit_widgets[units[0]["uid"]]
			drag(w.get_global_rect().get_center(), _lane_point())
		2:
			check(ui.attack_group.has(units[0]["uid"]), "%s %s: the first unit dragged into the lane attacks" % [mode, view])
			var w = ui.unit_widgets[units[1]["uid"]]
			drag(w.get_global_rect().get_center(), _lane_point() + Vector2(160, 0))
		3:
			check(ui.attack_group.has(units[1]["uid"]), "%s: a second unit joins the attack" % mode)
			check(not ui.attack_group.has(units[2]["uid"]), "%s: the unit left behind does not attack" % mode)
			if out != "":
				root.get_texture().get_image().save_png(out)
			# drag the first one back down to its row
			var w = ui.unit_widgets[units[0]["uid"]]
			var back = ui.board_rows[ui.ME].get_parent().get_global_rect()
			drag(w.get_global_rect().get_center(), Vector2(back.get_center().x, back.get_center().y + 10))
		4:
			check(not ui.attack_group.has(units[0]["uid"]), "%s: dragged back down, it stays home" % mode)
			check(ui.attack_group.has(units[1]["uid"]), "%s: the other attacker stays" % mode)
			# Challenger: drag it into the lane, then tap the enemy it challenges
			ui.attack_group = {}
			duel = ui.game.summon(0, "base:duelist")
			ui.game.events.clear()
			ui._refresh()
		5:
			var w = ui.unit_widgets[duel["uid"]]
			drag(w.get_global_rect().get_center(), _lane_point())
		6:
			check(ui.attack_group.get(duel["uid"], -2) == -1 and ui.selected_unit == duel["uid"], "%s: a Challenger dropped in the lane attacks and stays picked" % mode)
			var w = ui.unit_widgets[foe["uid"]]
			tap(w.get_global_rect().get_center())
		7:
			check(ui.attack_group.get(duel["uid"], -2) == foe["uid"], "%s: tapping the enemy challenges it" % mode)
			check(ui.lane_rows[ui.FOE].is_ancestor_of(ui.unit_widgets[foe["uid"]]), "%s: the challenged enemy stands in its lane" % mode)
			# a second enemy, then drag the Challenger straight onto it
			foe2 = ui.game.summon(1, "base:recruit")
			ui.game.events.clear()
			ui.attack_group = {}
			ui._refresh()
		8:
			var w = ui.unit_widgets[duel["uid"]]
			drag(w.get_global_rect().get_center(), ui.unit_widgets[foe2["uid"]].get_global_rect().get_center())
		9:
			check(ui.attack_group.get(duel["uid"], -2) == foe2["uid"], "%s: a Challenger dragged onto an enemy challenges it" % mode)
			if out != "":
				root.get_texture().get_image().save_png(out.get_basename() + "_challenge.png")
			return _finish()
	step += 1
	wait_until = frame + 4
	return false

func _finish():
	print("drag check: %d failures" % failures)
	quit(1 if failures > 0 else 0)
	return true
