extends SceneTree
# Dev tool: renders a screenshot scenario at a given window size, the way a phone or a full-screen monitor shows it.
#   xvfb-run -a godot --path . --audio-driver Dummy -s tools/size_shot.gd -- <scenario> <out.png> <width> <height> [touch]
# "touch" turns touch support on and fits the layout like a phone (TouchInput.layout_size); otherwise the window
# keeps the 1280x800 layout and letterboxes (project stretch settings), like full screen on a PC.
const TouchInput = preload("res://src/ui/touch_input.gd")
var ui
var frames = 0
var scenario_name = ""
var out = "user://shot.png"
var view = Vector2i(1280, 800)

func _initialize():
	var args = OS.get_cmdline_user_args()
	scenario_name = args[0] if args.size() > 0 else "menu"
	if args.size() > 1:
		out = args[1]
	if args.size() > 3:
		view = Vector2i(int(args[2]), int(args[3]))
	var touch = args.size() > 4 and args[4] == "touch"
	TouchInput.force = touch
	load("res://src/ui/card_widget.gd").art_budget_usec = 0
	DisplayServer.window_set_size(view)
	if touch:
		root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
		root.content_scale_size = TouchInput.layout_size(view)
	ui = load("res://src/ui/main.tscn").instantiate()   # anchored to the full window, like the real game
	ui.save_root = "user://shot_profiles"
	root.add_child(ui)

func _process(_delta):
	frames += 1
	if frames == 2:
		ui.screenshot_setup(scenario_name)
	if frames == 6 and ui.screen == "combat" and ui.game != null and ui.game.phase == "mulligan":
		ui._on_confirm_mulligan()
	if frames == 16:
		root.get_texture().get_image().save_png(out)
		quit()
	return false
