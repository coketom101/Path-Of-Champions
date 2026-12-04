extends SceneTree
# Dev tool: a sheet of board tiles, one per keyword look (src/ui/keyword_fx.gd), to check them by eye.
#   xvfb-run -a godot --path . --audio-driver Dummy -s tools/keyword_fx_sheet.gd -- out.png [time in seconds] [full|reduced|off] [icons]
# With "icons" it shows icon strips instead (keywords, items and buffs with their counts) on a tile and full cards.
const CardWidget = preload("res://src/ui/card_widget.gd")
const KeywordFx = preload("res://src/ui/keyword_fx.gd")
const UITheme = preload("res://src/ui/ui_theme.gd")

const ART = ["brute", "ash_guard", "barrow_wight", "bone_wisp", "cinder_hound", "bramble_hog", "brass_turret",
	"carrion_crow", "charging_boar", "cloudstep_monk", "colossus", "blight_leech"]

var out = "user://keyword_fx.png"
var frames = 0
var widgets = []

func _initialize():
	var args = OS.get_cmdline_user_args()
	if args.size() > 0:
		out = args[0]
	var at_time = float(args[1]) if args.size() > 1 else 1.0
	KeywordFx.level = args[2] if args.size() > 2 else "full"
	CardWidget.art_budget_usec = 0
	var bg = ColorRect.new()
	bg.color = Color("#080b1c")
	bg.size = Vector2(1280, 800)
	root.add_child(bg)
	if args.size() > 3 and args[3] == "icons":
		_icon_demo()
		return
	var grid = GridContainer.new()
	grid.columns = 7
	grid.position = Vector2(14, 10)
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 2)
	root.add_child(grid)
	var looks = []
	var by_look = {}
	for kw in KeywordFx.STYLES:
		var look = KeywordFx.STYLES[kw]
		if not by_look.has(look):
			by_look[look] = kw
			looks.append([look, [kw], []])
	for st in KeywordFx.STATUS_STYLES:
		looks.append([KeywordFx.STATUS_STYLES[st], [], [st]])
	for i in range(looks.size()):
		var entry = looks[i]
		var cell = VBoxContainer.new()
		cell.add_theme_constant_override("separation", 0)
		grid.add_child(cell)
		var w = CardWidget.new()
		w.custom_minimum_size = Vector2(148, 126)
		var champ = i % 9 == 4
		var info = {"id": "sheet:%d" % i, "name": entry[0], "kind": "champion" if champ else "unit", "type": "unit",
			"power": 3, "health": 4, "base_power": 3, "base_health": 4, "keywords": entry[1], "keyword_ids": entry[1],
			"fx_status": entry[2], "tile": true, "stats_edge": "top" if i % 2 == 0 else "bottom",
			"art_file": "res://art/cards/base--%s.jpg" % ART[i % ART.size()]}
		w.setup(info, "none", true)
		w.fx_time = at_time
		cell.add_child(w)
		widgets.append(w)
		var label = Label.new()
		label.text = "%s  (%s)" % [entry[0], ", ".join(PackedStringArray(entry[1] + entry[2]))]
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.add_theme_font_size_override("font_size", 10)
		label.add_theme_color_override("font_color", Color(0.85, 0.85, 0.95))
		label.custom_minimum_size = Vector2(148, 14)
		label.clip_text = true
		cell.add_child(label)

# Icon strips with counts: a tile and two full cards with a stacking keyword, a doubled item and a buff.
func _icon_demo():
	var row = HBoxContainer.new()
	row.position = Vector2(40, 40)
	row.scale = Vector2(2, 2)
	row.add_theme_constant_override("separation", 14)
	root.add_child(row)
	var item_ids = []
	for f in DirAccess.get_files_at("res://art/items"):
		if f.ends_with(".jpg") or f.ends_with(".png"):
			item_ids.append(f.get_basename().replace("--", ":"))
	var items = []
	if item_ids.size() >= 2:
		items = [{"id": item_ids[0], "name": "a", "rarity": "rare"}, {"id": item_ids[0], "name": "a", "rarity": "rare"},
			{"id": item_ids[1], "name": "b", "rarity": "epic"}]
	var demo = {"id": "sheet:demo", "name": "Strip Demo", "kind": "unit", "type": "unit", "power": 5, "health": 4,
		"base_power": 3, "base_health": 3, "keywords": ["Sunder 3", "Tough"], "keyword_ids": ["sunder", "tough"], "items": items,
		"text": "When I attack, give my allies +1|+0 this round.", "art_file": "res://art/cards/base--brute.jpg", "cost": 4}
	for big in [false, true, true]:
		var w = CardWidget.new()
		var info = demo.duplicate(true)
		if big:
			w.custom_minimum_size = Vector2(134, 188)
		else:
			w.custom_minimum_size = Vector2(148, 126)
			info["tile"] = true
			info["stats_edge"] = "top"
		if widgets.size() % 2 == 0 and big:
			info["power"] = 2
		w.setup(info, "none", not big)
		row.add_child(w)
		widgets.append(w)

func _process(_delta):
	frames += 1
	for w in widgets:
		w.set_process(false)
		w.queue_redraw()
	if frames == 8:
		root.get_texture().get_image().save_png(out)
		quit()
	return false
