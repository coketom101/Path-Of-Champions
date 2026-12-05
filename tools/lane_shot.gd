extends SceneTree
# Dev tool: the battle table with small cards in the back rows and wide full-art cards in the lanes, for checking
# the lane card (CardWidget.wide) with champions, levelled forms, many keywords, statuses, items and buffs.
#   xvfb-run -a godot --path . --audio-driver Dummy -s tools/lane_shot.gd -- <out.png> [width height] [touch] [scene] [text]
# "text" turns the rules text on the lane cards on (settings "lane_text").
# scene: "mix" (default: three pairs, a full back row), "six" (six pairs, the narrowest lane cards), "block" (you block).
const TouchInput = preload("res://src/ui/touch_input.gd")
var ui
var frames = 0
var out = "user://lane.png"
var view = Vector2i(1280, 800)
var scene = "mix"
var text = false

func _initialize():
	var args = OS.get_cmdline_user_args()
	if args.size() > 0:
		out = args[0]
	if args.size() > 2 and args[1].is_valid_int():
		view = Vector2i(int(args[1]), int(args[2]))
	var touch = "touch" in args
	for a in ["mix", "six", "block"]:
		if a in args:
			scene = a
	text = "text" in args
	TouchInput.force = touch
	load("res://src/ui/card_widget.gd").art_budget_usec = 0
	DisplayServer.window_set_size(view)
	if touch:
		root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
		root.content_scale_size = TouchInput.layout_size(view)
	ui = load("res://src/ui/main.tscn").instantiate()
	ui.save_root = "user://shot_profiles"
	root.add_child(ui)

func _setup():
	ui.profile["settings"]["auto_pass"] = false
	ui.profile["settings"]["lane_text"] = text
	ui.apply_settings()
	ui.profile["settings"]["enemy_pace"] = "instant"
	ui.start_game("base:enc_hours", 21)
	ui._on_confirm_mulligan()
	var gm = ui.game
	for p in range(2):
		gm.players[p]["board"] = []
		gm.players[p]["hand"] = gm.players[p]["hand"].slice(0, 4)
	var mine = []
	var theirs = []
	var my_ids = ["base:rhoswen_2", "base:knight_errant", "base:veyra_3", "base:kael", "base:clockwork_colossus", "base:recruit"]
	var foe_ids = ["base:varek_3", "base:troll", "base:prototype_seven", "base:hessa_3", "base:last_stand_berserker", "base:brute"]
	for id in my_ids:
		if ui.db.cards.has(id):
			mine.append(gm.summon(0, id))
	for id in foe_ids:
		if ui.db.cards.has(id):
			theirs.append(gm.summon(1, id))
	# a spread of states: stacks, statuses, a buff, damage
	for kw in ["overwhelm", "lifesteal", "scout", "barrier", "spellshield", "quick_attack", "regeneration"]:
		if not mine[0]["keywords"].has(kw):
			mine[0]["keywords"].append(kw)
	mine[1]["power_bonus"] = mine[1].get("power_bonus", 0) + 2
	mine[1]["damage"] = 1
	theirs[1]["frozen"] = true
	theirs[4]["stunned"] = true
	theirs[0]["silenced"] = true
	gm.events.clear()
	gm.phase = "main"
	gm.stack.clear()
	gm.priority = 0
	gm.attacking_player = -1
	var n = 6 if scene == "six" else 3
	if scene == "block":
		gm.players[0]["attack_token"] = false
		gm.players[1]["attack_token"] = true
		gm.players[1]["hand"] = []
		gm.priority = 1
		var foes = []
		for i in range(3):
			foes.append({"attacker": theirs[i]["uid"]})
		gm.apply({"type": "attack", "player": 1, "attackers": foes})
		ui.blocks = {theirs[0]["uid"]: mine[0]["uid"], theirs[2]["uid"]: mine[2]["uid"]}
	else:
		gm.players[0]["attack_token"] = true
		var att = []
		for i in range(min(n, mine.size())):
			if not gm.can_be_attacker(mine[i]):
				print("cannot attack: ", mine[i]["card"])
			att.append({"attacker": mine[i]["uid"]})
		if not gm.apply({"type": "attack", "player": 0, "attackers": att}):
			print("attack refused")
		var blocks = {}
		for i in range(min(n, mine.size(), theirs.size())):
			if i != 1 or scene == "six":
				blocks[mine[i]["uid"]] = theirs[i]["uid"]
		if not gm.apply({"type": "block", "player": 1, "blocks": blocks}):
			print("block refused")
	ui._refresh()

func _process(_delta):
	frames += 1
	if frames == 2:
		_setup()
	if frames == 16:
		root.get_texture().get_image().save_png(out)
		quit()
	return false
