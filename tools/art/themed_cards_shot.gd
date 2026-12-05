extends SceneTree
# Dev tool: screenshots of the real Cards library, one per Worlds Beyond set (and the boss loot), to check by eye that
# every themed picture lands on its own card in game.
#   xvfb-run -a godot --path . --audio-driver Dummy -s tools/art/themed_cards_shot.gd -- <out dir> [card width]
const SETS = ["The Starfall", "The Moonward Isles", "Hikari Academy", "The Ashfall Frontier", "The Gaslit Veil",
	"The Gilded Necropolis", "loot"]

var ui
var out_dir = "user://themed_shots"
var card_w = 150
var step = -1
var frames = 0

func _initialize():
	var args = OS.get_cmdline_user_args()
	if args.size() > 0:
		out_dir = args[0]
	if args.size() > 1:
		card_w = int(args[1])
	DirAccess.make_dir_recursive_absolute(out_dir)
	load("res://src/ui/card_widget.gd").art_budget_usec = 0
	DisplayServer.window_set_size(Vector2i(1600, 1000))
	root.content_scale_size = Vector2i(1600, 1000)
	ui = load("res://src/ui/main.gd").new()
	ui.save_root = "user://shot_profiles"
	ui.size = Vector2(1600, 1000)
	root.add_child(ui)

func _process(_delta):
	frames += 1
	if frames < 3 or frames % 8 != 0:
		return false
	if step >= 0:
		root.get_texture().get_image().save_png(out_dir.path_join("%d_%s.png" % [step, SETS[step].to_lower().replace(" ", "_")]))
	step += 1
	if step >= SETS.size():
		quit()
		return false
	ui.show_cards()
	var cs = ui.cards_ui
	cs.filters = {"text": "", "costs": [], "regions": [], "kinds": [], "rarities": [], "sets": [], "keyword": "",
		"collectible": "all"}
	cs.card_w = card_w
	if SETS[step] == "loot":
		cs.filters["rarities"] = ["legendary"]
		cs.filters["sets"] = ["base"]
	else:
		cs.filters["regions"] = [SETS[step]]
	cs.group_by = "none"
	cs.show()
	return false
