extends SceneTree
# Dev tool: godot --path . -s tools/screenshot.gd -- <scenario> <out.png>
# Needs a display (use xvfb-run on Linux). Scenarios: menu, combat, map, reward, shop.
var ui
var frames = 0
var scenario_name = ""
var out = "user://shot.png"

func _initialize():
	var args = OS.get_cmdline_user_args()
	var scenario = args[0] if args.size() > 0 else "menu"
	if args.size() > 1:
		out = args[1]
	load("res://src/ui/card_widget.gd").art_budget_usec = 0   # every picture on the first frame
	ui = load("res://src/ui/main.gd").new()
	ui.save_root = "user://shot_profiles"
	ui.size = Vector2(1280, 800)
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
