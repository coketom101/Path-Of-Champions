extends "res://tests/suite.gd"
# Painted backgrounds: choosing a picture per adventure, region and screen (src/content/backgrounds.gd), the
# shipped list and its pictures, the backdrop layer on main, the setting and the credits.
const Backgrounds = preload("res://src/content/backgrounds.gd")
const ArtFolder = preload("res://src/content/art_folder.gd")

const FAKE = {
	"aliases": {"The Rift": "Hollowfen", "Ashfall Keep": "Iron Dominion"},
	"backgrounds": [
		{"id": "menu_a", "screens": ["menu"]},
		{"id": "fen", "regions": ["Hollowfen"]},
		{"id": "iron", "regions": ["Iron Dominion"], "screens": ["battle"]},
		{"id": "iron_b", "regions": ["Iron Dominion"]},
		{"id": "frost_adv", "adventures": ["base:adv_frostmere"], "regions": ["Frostmere"]},
		{"id": "nopic", "regions": ["Saltspire"]},
	]}

func _with_pictures(bg, have):
	bg.finder = func(_kind, id): return ("pic/" + id) if have.has(id) else ""
	return bg

func test_background_choice_order_and_fallbacks():
	var bg = _with_pictures(Backgrounds.new(FAKE), ["menu_a", "fen", "iron", "iron_b", "frost_adv", "base:adv_custom"])
	check(bg.pick({"screen": "menu"}).get("id", "") == "menu_a", "menu picture")
	check(bg.pick({"screen": "map", "adventure": {"id": "base:adv_frostmere", "region": "Frostmere"}}).get("id", "") == "frost_adv", "adventure entry")
	check(bg.pick({"screen": "map", "adventure": {"id": "base:adv_rift", "region": "The Rift"}}).get("id", "") == "fen", "homeland maps to its region")
	check(bg.pick({"screen": "map", "adventure": {"id": "x", "region": "Placeholder: Hollowfen"}}).get("id", "") == "fen", "placeholder prefix ignored")
	check(bg.pick({"screen": "map", "adventure": {"id": "x", "region": "hollowfen"}}).get("id", "") == "fen", "case ignored")
	check(bg.pick({"screen": "map", "adventure": {"id": "base:adv_custom", "region": "Frostmere"}}).get("id", "") == "base:adv_custom", "picture named after the adventure wins")
	check(bg.pick({"screen": "map", "adventure": {"id": "y", "background": "iron_b", "region": "Hollowfen"}}).get("id", "") == "iron_b", "adventure's own background field")
	check(bg.pick({"screen": "battle", "region": "Saltspire"}).get("id", "") == "iron", "region without a picture falls back to the screen")
	check(bg.pick({"screen": "battle", "region": "Crimson Reach"}).get("id", "") == "iron", "unknown region falls back to the screen")
	check(bg.pick({"screen": "studio"}).is_empty(), "nothing fits: no picture (starfield only)")
	var a = bg.pick({"screen": "battle", "region": "Iron Dominion", "seed": 0}).get("id", "")
	var b = bg.pick({"screen": "battle", "region": "Iron Dominion", "seed": 1}).get("id", "")
	check(a != b and [a, b].has("iron") and [a, b].has("iron_b"), "several region pictures rotate by seed: %s %s" % [a, b])
	check(bg.region_key("Ashfall Keep") == "iron dominion", "alias lookup")
	var empty = Backgrounds.new({})
	check(empty.pick({"screen": "menu"}).is_empty() and empty.credit_lines().is_empty(), "no list: nothing")
	completed = true

func test_shipped_background_list():
	var data = Backgrounds.load_manifest()
	var bg = Backgrounds.new(data)
	check(bg.entries.size() >= 10, "background list loads: %d" % bg.entries.size())
	var ids = {}
	for e in bg.entries:
		var id = str(e["id"])
		check(not ids.has(id), "unique id " + id)
		ids[id] = true
		var lic = str(e.get("license", ""))
		check(["Original", "Public domain", "CC0"].has(lic), "licence needs no credit: %s %s" % [id, lic])
		check(lic == "Original" or str(e.get("source_url", "")).begins_with("https://"), "found art has a source link " + id)
		check(str(e.get("artist", "")) != "" and str(e.get("title", "")) != "", "artist and title " + id)
		var path = "res://art/backgrounds/%s.jpg" % id
		check(FileAccess.file_exists(path), "picture shipped: " + path)
		var img = ArtFolder.load_image(path)
		check(img != null and img.get_width() <= 1920 and img.get_width() >= 1280, "picture loads at display size: " + id)
	# Every base region and every base adventure gets a picture of its own, and there is a menu picture.
	for region in ["Crimson Reach", "Iron Dominion", "Frostmere", "Gearhaven", "Cinderholt", "Hollowfen", "Saltspire", "Starweald", "Thornwild"]:
		check(not bg._matching("regions", region).is_empty(), "region has a background: " + region)
	for aid in db.adventures:
		if str(aid).begins_with("base:"):
			var cands = bg.candidates({"screen": "map", "adventure": db.adventures[aid]})
			check(cands.size() > 1, "adventure has a background: " + str(aid))
	check(not bg._matching("screens", "menu").is_empty() and not bg._matching("screens", "battle").is_empty(), "menu and battle pictures")
	check(bg.credit_lines().size() == bg.entries.size(), "a credit line each")
	completed = true

func test_backdrop_follows_screens_and_setting():
	var ui = make_ui(77)
	check(ui.backdrop != null and ui.backgrounds != null, "main has a backdrop")
	ui.update_backdrop()
	check(ui.backdrop.current_path != "", "battle shows a painted background: " + ui.backdrop.current_path)
	var ctx = ui.backdrop_context()
	check(ctx.get("screen", "") == "battle", "battle context")
	ui.show_menu()
	ui.update_backdrop()
	check(ui.backdrop_context().get("screen", "") == "menu", "menu context")
	var menu_path = ui.backdrop.current_path
	check(menu_path.get_file().get_basename() in ui.backgrounds._matching("screens", "menu").map(func(e): return e["id"]), "menu picture: " + menu_path)
	ui.profile["settings"]["backgrounds"] = false
	ui.update_backdrop()
	check(ui.backdrop.current_path == "", "setting off: starfield only")
	ui.profile["settings"]["backgrounds"] = true
	ui.update_backdrop()
	check(ui.backdrop.current_path == menu_path, "setting back on")
	ui.set_mood("battle")
	check(is_equal_approx(float(ui.backdrop.layers[0].material.get_shader_parameter("dim")), ui.backdrop.DIM["battle"]), "mood darkens the picture")
	ui.menus.show_credits()
	check(ui.menus.background_credit_lines().size() == ui.backgrounds.entries.size(), "credits list the backgrounds")
	ui.free()
	completed = true

func test_backdrop_on_adventure_map():
	var ui = make_ui(78)
	ui.saves.delete_run(ui.PROFILE)
	ui.start_adventure("base:adv_frostmere", "base:starter_orla", 5)
	check(ui.run != null, "adventure started")
	ui.update_backdrop()
	var ctx = ui.backdrop_context()
	check(ctx.get("screen", "") in ["map", "battle"], "adventure context: " + str(ctx.get("screen", "")))
	var want = ui.backgrounds.pick({"screen": "map", "adventure": ui.run.adventure()}).get("path", "")
	if ctx.get("screen", "") == "map":
		check(ui.backdrop.current_path == want and want != "", "Frostmere map shows its picture: " + want)
	ui.saves.delete_run(ui.PROFILE)
	ui.free()
	completed = true
