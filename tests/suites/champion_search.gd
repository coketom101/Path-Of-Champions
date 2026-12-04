extends "res://tests/suite.gd"
# Champion search and filters (Champions roster and the adventure champion choice): src/content/champion_filters.gd.
const ChampionFilters = preload("res://src/content/champion_filters.gd")

func test_every_champion_has_a_known_playstyle():
	var known = ChampionFilters.PLAYSTYLES.map(func(p): return p[0])
	for id in db.champions:
		var styles = ChampionFilters.playstyles(db, id)
		check(not styles.is_empty(), id + " has a playstyle")
		for s in styles:
			check(known.has(s), "%s: %s is a known playstyle" % [id, s])
	for id in ChampionFilters.PLAYSTYLE_OF:
		for s in ChampionFilters.PLAYSTYLE_OF[id]:
			check(known.has(s), "%s lists %s" % [id, s])
	completed = true

func test_search_region_and_playstyle_filters():
	var ids = db.champions.keys()
	check(ChampionFilters.filter(db, ids).size() == ids.size(), "no filter shows everyone")
	check(ChampionFilters.filter(db, ids, "VEYRA") == ["base:champ_veyra"], "search ignores case")
	check(ChampionFilters.filter(db, ids, "red vow").has("base:champ_veyra"), "every word must match")
	check(ChampionFilters.filter(db, ids, "veyra frost").is_empty(), "a word that matches nothing hides her")
	var frost = ChampionFilters.filter(db, ids, "", "Frostmere")
	check(frost.size() >= 3 and frost.all(func(i): return db.champions[i]["region"] == "Frostmere"), "region filter: %d" % frost.size())
	var gear = ChampionFilters.filter(db, ids, "", "", "equipment")
	check(gear.has("base:champ_orla") and gear.has("base:champ_hessa"), "playstyle filter")
	check(ChampionFilters.filter(db, ids, "", "Frostmere", "equipment").is_empty(), "filters combine")
	check(ChampionFilters.filter(db, ids, "control").has("base:champ_ysolde"), "search finds playstyle names too")
	check(ChampionFilters.regions(db, ids).has("Saltspire"), "region list")
	check(ChampionFilters.styles_in(db, ids)[0] == "aggro", "playstyles listed in a fixed order")
	completed = true

func test_custom_champions_get_a_guess_or_their_own_playstyle():
	var fake = {"champions": {"custom:x": {"name": "X", "region": "Hollowfen", "card": "base:orla", "description": ""},
		"custom:y": {"name": "Y", "card": "base:orla", "playstyle": "ramp"}}, "cards": db.cards}
	var guessed = ChampionFilters.playstyles(fake, "custom:x")
	check(guessed.has("equipment"), "guessed from the champion card's text: %s" % [guessed])
	check(ChampionFilters.playstyles(fake, "custom:y") == ["ramp"], "a champion's own playstyle field wins")
	completed = true

func test_roster_and_adventure_pick_filter_on_screen():
	var ui = make_ui(21)
	ui.menus.set_champion_filters("", "", "")
	ui.menus.show_champions()
	var all = ui.menus.roster_grid.get_child_count()
	check(all == ui.db.champions.size(), "roster shows every champion: %d" % all)
	ui.menus.set_champion_filters("tidecaller")
	ui.menus._fill_roster(ui.menus.roster_grid)
	var shown = ui.menus.roster_grid.get_children().filter(func(n): return not n.is_queued_for_deletion())
	check(shown.size() == 1, "search narrows the roster: %d" % shown.size())
	check(ui.menus.roster_count.text == "1 of %d champions" % ui.db.champions.size(), "count line: " + ui.menus.roster_count.text)
	ui.menus.set_champion_filters("", "", "")
	ui.menus.show_adventure_champions("base:adv_ashen_road")
	check(ui.menus.pick_count != null, "the adventure choice has the filters")
	var before = ui.menus.pick_flow.get_child_count()
	ui.menus.set_champion_filters(null, "Saltspire")
	ui.menus.show_adventure_champions("base:adv_ashen_road")
	var after = ui.menus.pick_flow.get_child_count()
	check(after > 0 and after < before, "region filter narrows the choice: %d of %d" % [after, before])
	ui.menus.set_champion_filters("", "", "")
	completed = true
