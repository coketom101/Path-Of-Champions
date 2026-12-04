extends SceneTree
# Dev tool: renders the studio champion editor on one tab.
#   xvfb-run -a godot --path . -s tools/champion_editor_shot.gd -- <tab> <out.png> [scroll]
# Tabs: overview, cards, deck, levels, stars, relic, test, gallery, card_editor (the champion card in the Cards tab). Uses its own pack folder (user://shot_champion_pack).
var ui
var frames = 0
var tab = "overview"
var out = "user://champion_editor.png"
var scroll = 0

func _initialize():
	var args = OS.get_cmdline_user_args()
	if args.size() > 0:
		tab = args[0]
	if args.size() > 1:
		out = args[1]
	if args.size() > 2:
		scroll = int(args[2])
	var root_dir = "user://shot_champion_pack"
	for sub in ["/custom/images", "/custom"]:
		if DirAccess.dir_exists_absolute(root_dir + sub):
			for f in DirAccess.get_files_at(root_dir + sub):
				DirAccess.remove_absolute(root_dir + sub + "/" + f)
	ui = load("res://src/ui/main.gd").new()
	ui.save_root = "user://shot_profiles"
	ui.packs_root = root_dir
	ui.size = Vector2(1280, 800)
	root.add_child(ui)

func _process(_delta):
	frames += 1
	if frames == 2:
		ui.show_studio()
		var s = ui.studio
		s.select_kind("champions")
		s.on_new()
		var page = s.champ
		if tab == "card_editor":
			var card = s.working["card"]
			s.select_kind("cards")
			s.select_entry(card)
		elif tab == "gallery":
			page.gallery_open = true
			page.select_tab("overview")
		else:
			page.select_tab(tab)
	if frames == 4 and scroll > 0:
		for node in ui.find_children("*", "ScrollContainer", true, false):
			if node.size.x > 500:
				node.scroll_vertical = scroll
	if frames == 10:
		root.get_texture().get_image().save_png(out)
		quit()
	return false
