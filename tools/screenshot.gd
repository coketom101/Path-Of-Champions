extends SceneTree
# Dev tool: godot --path . -s tools/screenshot.gd -- <scenario> <out.png>
# Needs a display (use xvfb-run on Linux). Scenarios: menu, combat, map, reward, shop.
# A third argument WxH lays the game out at that size (1733x800 is a 19.5:9 phone, as the game stretches to 800 high).
var ui
var frames = 0
var scenario_name = ""
var out = "user://shot.png"

func _initialize():
	var args = OS.get_cmdline_user_args()
	var scenario = args[0] if args.size() > 0 else "menu"
	if args.size() > 1:
		out = args[1]
	var view = Vector2i(1280, 800)
	if args.size() > 2 and "x" in args[2]:
		view = Vector2i(int(args[2].get_slice("x", 0)), int(args[2].get_slice("x", 1)))
		DisplayServer.window_set_size(view)
		root.content_scale_size = view
	load("res://src/ui/card_widget.gd").art_budget_usec = 0   # every picture on the first frame
	ui = load("res://src/ui/main.gd").new()
	ui.save_root = "user://shot_profiles"
	ui.size = Vector2(view)
	root.add_child(ui)
	scenario_name = scenario

func _process(_delta):
	frames += 1
	if frames == 2:
		ui.screenshot_setup(scenario_name)
	if frames == 10:
		root.get_texture().get_image().save_png(out)
		quit()
	return false
