extends "res://tests/suite.gd"
# Champion search and filters (Champions roster and the adventure champion choice): src/content/champion_filters.gd.
# Every champion has a playstyle category, themes and a skill level in its data (tools/champion_profiles.py).
const ChampionFilters = preload("res://src/content/champion_filters.gd")
const Validator = preload("res://src/content/validator.gd")

func test_every_bundled_champion_has_a_profile_in_its_data():
	var ui = make_ui(21)
	var cats = ChampionFilters.ids_of(ChampionFilters.CATEGORIES)
	var themes = ChampionFilters.ids_of(ChampionFilters.THEMES)
	var levels = ChampionFilters.ids_of(ChampionFilters.DIFFICULTIES)
	var counts = {}
	for id in ui.db.champions:
		var c = ui.db.champions[id]
		check(cats.has(c.get("playstyle", "")), id + " stores a playstyle category: " + str(c.get("playstyle", "")))
		check(levels.has(c.get("difficulty", "")), id + " stores a skill level: " + str(c.get("difficulty", "")))
		check(typeof(c.get("themes")) == TYPE_ARRAY and not c["themes"].is_empty() and c["themes"].all(func(t): return themes.has(t)), id + " stores known themes")
		counts[c.get("difficulty", "")] = counts.get(c.get("difficulty", ""), 0) + 1
	check(counts.get("beginner", 0) >= 10 and counts.get("expert", 0) >= 10, "a spread of skill levels: %s" % [counts])
	completed = true

func test_search_region_playstyle_and_level_filters():
	var ids = db.champions.keys()
	check(ChampionFilters.filter(db, ids).size() == ids.size(), "no filter shows everyone")
	check(ChampionFilters.filter(db, ids, "VEYRA") == ["base:champ_veyra"], "search ignores case")
	check(ChampionFilters.filter(db, ids, "veyra frost").is_empty(), "every word must match")
	var frost = ChampionFilters.filter(db, ids, "", "Frostmere")
	check(frost.size() >= 3 and frost.all(func(i): return db.champions[i]["region"] == "Frostmere"), "region filter: %d" % frost.size())
	var aggro = ChampionFilters.filter(db, ids, "", "", "aggro")
	check(aggro.has("base:champ_kael") and aggro.all(func(i): return ChampionFilters.playstyle(db, i) == "aggro"), "category filter")
	var aggro_growth = ChampionFilters.filter(db, ids, "", "", "aggro/growth")
	check(not aggro_growth.is_empty() and aggro_growth.size() < aggro.size(), "a theme under a category narrows it")
	var gear = ChampionFilters.filter(db, ids, "", "", "equipment")
	check(gear.has("base:champ_orla") and gear.has("base:champ_hessa"), "a theme on its own")
	var easy = ChampionFilters.filter(db, ids, "", "", "", "beginner")
	check(easy.has("base:champ_veyra") and not easy.has("base:champ_idris"), "skill level filter")
	check(ChampionFilters.filter(db, ids, "expert").has("base:champ_idris"), "search finds skill levels too")
	check(ChampionFilters.filter(db, ids, "", "Frostmere", "equipment").is_empty(), "filters combine")
	var choices = ChampionFilters.style_choices(db, ids)
	check(choices[0][0] == "aggro" and choices[0][2] == 0 and choices[1][2] == 1 and choices[1][0].begins_with("aggro/"), "playstyle picker: category, then its themes")
	completed = true

func test_custom_champions_get_a_guess_or_their_own_profile():
	var fake = {"champions": {"custom:x": {"name": "X", "region": "Hollowfen", "card": "base:orla", "description": ""},
		"custom:y": {"name": "Y", "card": "base:orla", "playstyle": "ramp", "themes": ["swarm"], "difficulty": "expert"}}, "cards": db.cards}
	var guessed = ChampionFilters.themes(fake, "custom:x")
	check(guessed.has("equipment"), "themes guessed from the champion card's text: %s" % [guessed])
	check(ChampionFilters.is_category(ChampionFilters.playstyle(fake, "custom:x")), "a category is guessed too")
	check(ChampionFilters.difficulty(fake, "custom:x") == "intermediate", "skill level defaults to Intermediate")
	check(ChampionFilters.playstyle(fake, "custom:y") == "ramp" and ChampionFilters.themes(fake, "custom:y") == ["swarm"] and ChampionFilters.difficulty(fake, "custom:y") == "expert", "a champion's own fields win")
	completed = true

func test_validator_checks_the_profile_fields():
	var v = Validator.new(db)
	var c = db.champions["base:champ_veyra"].duplicate(true)
	check(v.validate("champions", c).is_empty(), "Veyra validates: " + str(v.validate("champions", c)))
	for bad in [{"playstyle": "rush"}, {"difficulty": "hard"}, {"themes": ["chaos"]}, {"themes": "swarm"}]:
		var e = c.duplicate(true)
		e.merge(bad, true)
		check(not v.validate("champions", e).is_empty(), "refused: %s" % [bad])
	completed = true

func test_roster_and_adventure_pick_filter_on_screen():
	var ui = make_ui(21)
	ui.menus.set_champion_filters("", "", "", "")
	ui.menus.show_champions()
	var all = ui.menus.roster_grid.get_child_count()
	check(all == ui.db.champions.size(), "roster shows every champion: %d" % all)
	ui.menus.set_champion_filters("tidecaller")
	ui.menus._fill_roster(ui.menus.roster_grid)
	var shown = ui.menus.roster_grid.get_children().filter(func(n): return not n.is_queued_for_deletion())
	check(shown.size() == 1, "search narrows the roster: %d" % shown.size())
	check(ui.menus.roster_count.text == "1 of %d champions" % ui.db.champions.size(), "count line: " + ui.menus.roster_count.text)
	ui.menus.set_champion_filters("", "", "", "expert")
	ui.menus._fill_roster(ui.menus.roster_grid)
	shown = ui.menus.roster_grid.get_children().filter(func(n): return not n.is_queued_for_deletion())
	check(shown.size() > 0 and shown.size() < all, "skill level filter on the roster: %d" % shown.size())
	ui.menus.set_champion_filters("", "", "", "")
	ui.menus.show_champions("base:champ_veyra")
	var root: Node = ui
	var tags = root.find_child("ProfileTags", true, false)
	check(tags != null and tags.get_child_count() >= 3, "the champion page shows playstyle, themes and skill level")
	ui.menus.show_adventure_champions("base:adv_ashen_road")
	check(ui.menus.pick_count != null, "the adventure choice has the filters")
	var before = ui.menus.pick_flow.get_child_count()
	ui.menus.set_champion_filters(null, "Saltspire")
	ui.menus.show_adventure_champions("base:adv_ashen_road")
	var after = ui.menus.pick_flow.get_child_count()
	check(after > 0 and after < before, "region filter narrows the choice: %d of %d" % [after, before])
	ui.menus.set_champion_filters("", "", "", "")
	completed = true
