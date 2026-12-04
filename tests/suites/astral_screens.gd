extends "res://tests/suite.gd"
# Screens in the astralab.win look: title bars, adventure picture tiles, the run panel's deck rows and the shop counter.
const SaveSystem = preload("res://src/save/save_system.gd")

func test_adventure_tiles():
	var ui = runner.make_adventure_ui()
	ui.menus.show_adventures()
	check(ui.screen_root.find_child("TitleBar", true, false) != null, "the screen has a title bar")
	var first = ui.screen_root.find_child("Adventure_base_adv_ashen_road", true, false)
	check(first != null and not first.disabled and first.locked_reason == "", "the first adventure is an open tile")
	check(first != null and first.title == "THE ASHEN ROAD" and first.stars >= 1, "it shows its name and difficulty")
	var locked = []
	for id in ui.db.adventures:
		var t = ui.screen_root.find_child("Adventure_" + id.replace(":", "_"), true, false)
		if t != null and t.locked_reason != "":
			locked.append(t)
	check(not locked.is_empty() and locked.all(func(t): return t.disabled), "locked adventures are dimmed tiles that cannot be pressed")
	if first != null:
		first.pressed.emit()
	check(ui.screen == "adventure_champions", "pressing a tile goes on to the champions")
	completed = true

func test_run_panel_and_shop_counter():
	SaveSystem.new("user://test_adv_profiles").delete_run("default")
	var ui = runner.make_adventure_ui()
	ui.start_adventure("base:adv_ashen_road", "base:starter_orla", 314)
	ui.show_run()
	var rows = ui.screen_root.find_child("DeckRows", true, false)
	var lines = ui.adventure_ui.deck_rows()
	check(rows != null and rows.get_child_count() == lines.size(), "one deck row per different card: %d" % lines.size())
	var total = 0
	for l in lines:
		total += l["copies"]
	check(total == ui.run.state["deck"].size(), "the rows count every card in the deck")
	var sorted_ok = true
	for i in range(1, lines.size()):
		sorted_ok = sorted_ok and lines[i - 1]["cost"] <= lines[i]["cost"]
	check(sorted_ok, "rows run from cheap to dear")
	check(ui.screen_root.find_child("RunPanel", true, false) != null and ui.screen_root.find_child("TitleBar", true, false) != null, "the run panel and title bar are there")
	# a shop: wares on the counter, each with a price chip
	var adv = ui.db.adventures["base:adv_ashen_road"].duplicate(true)
	var shop = adv["nodes"].filter(func(n): return n["type"] == "shop")[0].duplicate(true)
	shop["x"] = 0
	shop["y"] = 0
	shop["next"] = []
	adv["nodes"] = [shop]
	adv["start"] = {"nodes": [shop["id"]]}
	ui.run.state["generated"] = adv
	ui.run.state["gold"] = 200
	ui.show_run()
	ui.adventure_ui._on_node(shop["id"])
	check(ui.run.state["status"] == "shop", "the shop opens")
	var counter = ui.screen_root.find_child("ShopCounter", true, false)
	check(counter != null, "the wares sit on the counter")
	var prices = counter.find_children("Price", "", true, false) if counter != null else []
	check(prices.size() == ui.run.state["offer"]["items"].size(), "every ware has a price chip")
	completed = true

func test_map_reward_and_scene_panels():
	SaveSystem.new("user://test_adv_profiles").delete_run("default")
	var ui = runner.make_adventure_ui()
	ui.start_adventure("base:adv_ashen_road", "base:starter_orla", 315)
	ui.show_run()
	var map_panel = ui.screen_root.find_child("MapPanel", true, false)
	check(map_panel != null, "the map sits on its glass panel")
	check(map_panel != null and map_panel.find_children("*", "ScrollContainer", true, false).size() == 1, "the map still scrolls inside it")
	# the opening power reward: choices on the reward panel, Skip stays a plain Skip button
	ui.run.enter(ui.run.available_nodes()[0])
	ui.show_run()
	if ui.run.state["status"] == "reward":
		var panel = ui.screen_root.find_child("RewardPanel", true, false)
		check(panel != null, "rewards sit on a glass panel")
		var skip = ui.screen_root.find_children("*", "Button", true, false).filter(func(b): return b.text == "Skip")
		check(skip.size() == 1 and not skip[0].has_meta("back"), "Skip is its own button, not the back gesture")
	else:
		check(false, "the first stop should be the opening power reward, got %s" % ui.run.state["status"])
	completed = true

func test_event_healer_and_defeat_scene_art():
	const AdventureScreens = preload("res://src/ui/adventure_screens.gd")
	const ArtFolder = preload("res://src/content/art_folder.gd")
	ArtFolder.reset()
	# every base event names a scene picture that ships, and the fallbacks ship too
	var named = {}
	for id in db.adventures:
		for n in db.adventures[id]["nodes"]:
			if n["type"] == "event":
				var sid = AdventureScreens.scene_id(n)
				named[sid] = true
				check(ArtFolder.find("scenes", sid) != "", "%s %s has its picture %s" % [id, n["id"], sid])
	check(named.size() >= 5, "the base events have their own pictures: %d" % named.size())
	for sid in ["event", "healer", "defeat"]:
		check(ArtFolder.find("scenes", sid) != "", "the %s picture ships" % sid)
	check(AdventureScreens.scene_id({"type": "healer"}) == "healer", "a healer uses the healer picture")
	check(AdventureScreens.scene_file("no_such_scene", "event") == ArtFolder.find("scenes", "event"), "an unknown event falls back to the event picture")
	# the event screen draws its picture
	SaveSystem.new("user://test_adv_profiles").delete_run("default")
	var ui = runner.make_adventure_ui()
	ui.start_adventure("base:adv_ashen_road", "base:starter_orla", 316)
	var adv = ui.db.adventures["base:adv_ashen_road"].duplicate(true)
	var ev = adv["nodes"].filter(func(n): return n["type"] == "event")[0].duplicate(true)
	ev["x"] = 0
	ev["y"] = 0
	ev["next"] = []
	adv["nodes"] = [ev]
	adv["start"] = {"nodes": [ev["id"]]}
	ui.run.state["generated"] = adv
	ui.show_run()
	ui.adventure_ui._on_node(ev["id"])
	check(ui.run.state["status"] == "event", "the event opens")
	var art = ui.screen_root.find_child("SceneArt", true, false)
	check(art != null and str(art.info.get("art_file", "")).ends_with("scenes/wayside_shrine.jpg"), "the event shows its painted scene")
	completed = true

func test_champion_page_hero_banner():
	var ui = runner.make_adventure_ui()
	ui.menus.show_champions("base:champ_veyra")
	var hero = ui.screen_root.find_child("ChampionHero", true, false)
	check(hero != null, "the champion's hero area sits on a glass panel")
	var banner = ui.screen_root.find_child("HeroBanner", true, false)
	check(banner != null and banner.art_file == ui.db.art_file(ui.db.champions["base:champ_veyra"]["card"]) and banner.art_file != "",
		"the banner shows the champion's painting")
	check(ui.screen_root.find_child("RosterPanel", true, false) != null and ui.screen_root.find_child("ChampionTabBody", true, false) != null,
		"the roster and the tab body sit on glass panels")
	check(ui.menus.roster_grid != null and ui.menus.roster_grid.get_child_count() > 0, "the roster still lists champions")
	completed = true

func test_modes_show_painted_pictures():
	const MenuScreens = preload("res://src/ui/menu_screens.gd")
	var ui = runner.make_adventure_ui()
	ui.menus.show_modes()
	var shown = 0
	for id in ui.modes.order():
		var m = ui.db.modes[id]
		check(MenuScreens.mode_picture(m) != "", "%s has a painted picture" % id)
		var panel = ui.screen_root.find_child("Mode_" + id.replace(":", "_"), true, false)
		if panel != null:
			var art = panel.find_child("ModeArt", true, false)
			if art != null and str(art.info.get("art_file", "")) == MenuScreens.mode_picture(m):
				shown += 1
	check(shown == ui.modes.order().size(), "every mode row shows its picture: %d" % shown)
	check(MenuScreens.mode_picture({"kind": "random", "art": "frostmere"}).ends_with("backgrounds/frostmere.jpg"), "a mode can name its own picture")
	completed = true
