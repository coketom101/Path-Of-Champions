extends "res://tests/suite.gd"
# The end-of-adventure results screen and the in-battle champion tracker beside your deck.
const ChampionTracker = preload("res://src/ui/champion_tracker.gd")
const AdventureScreens = preload("res://src/ui/adventure_screens.gd")
const SaveSystem = preload("res://src/save/save_system.gd")

func test_champion_tracker_entries():
	var g = make_game()
	g.players[0]["deck"] = ["base:recruit", "base:veyra", "base:veyra", "base:recruit"]
	g.players[0]["hand"] = ["base:recruit"]
	var list = ChampionTracker.entries(g, 0)
	check(list.size() == 1 and list[0]["card"] == "base:veyra" and list[0]["where"] == "deck", "a champion in the deck shows once: %s" % [list])
	check(list.size() == 1 and list[0]["value"] == 0 and list[0]["needed"] >= 1 and not list[0]["ready"], "with its level-up progress")
	# progress counts up, and a champion in hand is listed before the deck
	g.players[0]["hand"].append("base:veyra")
	g.players[0]["counters"]["allies_survived_damage"] = 99
	list = ChampionTracker.entries(g, 0)
	check(list.size() == 1 and list[0]["where"] == "hand" and list[0]["ready"] and list[0]["value"] == list[0]["needed"], "hand first, full when ready")
	# the enemy's side is never read for you, and non-champions never show
	g.players[1]["deck"] = ["base:veyra"]
	check(ChampionTracker.entries(g, 0).size() == 1, "only your own champions")
	g.players[0]["deck"] = []
	g.players[0]["hand"] = []
	check(ChampionTracker.entries(g, 0).is_empty(), "no champions, no badges")
	var w = ChampionTracker.new().setup(g, 0)
	check(w.get_child_count() == 0, "the widget is empty without champions")
	w.free()
	completed = true

func test_tracker_sits_beside_your_deck_in_battle():
	var ui = make_ui(11)
	var tracker = ui.screen_root.find_child("ChampionTracker", true, false)
	check(tracker != null, "the battle shows the champion tracker")
	check(tracker != null and tracker.get_child_count() == ChampionTracker.entries(ui.game, 0).size(), "one badge per tracked champion")
	completed = true

func test_xp_bar_plan_and_stats():
	var p = AdventureScreens.xp_bar_plan(50, [], 3, [150, 200])
	check(is_equal_approx(p["from"], 0.5) and is_equal_approx(p["to"], 0.75) and p["level"] == 3, "no level-up: the bar grows by the run's XP")
	p = AdventureScreens.xp_bar_plan(900, [4, 5], 5, [20, 300])
	check(p["from"] == 0.0 and p["caption"].begins_with("Reached level 5"), "level-ups: the bar fills from empty and says so")
	p = AdventureScreens.xp_bar_plan(10, [], 50, [0, 0])
	check(p["caption"] == "Max level" and p["to"] == 1.0, "max level shows a full bar")
	var stats = AdventureScreens.result_stats({"wins": 4, "gold_earned": 70, "damage_taken": 9})
	check(stats.size() == 6 and stats[0] == ["4", "Battles won"] and stats[5][0] == "9", "six stat tiles with their numbers")
	completed = true

func test_results_screen_panels():
	SaveSystem.new("user://test_adv_profiles").delete_run("default")
	var ui = runner.make_adventure_ui()
	ui.start_adventure("base:adv_ashen_road", "base:champ_veyra", 317)
	ui.run.state["status"] = "won"
	ui.run.state["xp"] = 600
	ui.show_run()
	check(ui.run.state.get("applied", false), "the run's rewards are applied once")
	for n in ["ResultsHero", "HeroBanner", "XpBar", "ResultsStats"]:
		check(ui.screen_root.find_child(n, true, false) != null, "the results screen has %s" % n)
	var bar = ui.screen_root.find_child("XpBar", true, false)
	var plan = AdventureScreens.xp_bar_plan(600, ui.run.state["result"].get("levels", []), ui.progression.level("base:champ_veyra"),
		ui.progression.xp_progress("base:champ_veyra"))
	check(bar != null and absf(bar.value - plan["to"] * 1000) <= 0.5, "outside the scene tree the bar shows its end at once")
	check(ui.screen_root.find_children("StatTile_*", "", true, false).size() == 6, "six stat tiles")
	if not ui.run.state["result"].get("levels", []).is_empty():
		var chips = ui.screen_root.find_child("LevelRewards", true, false)
		check(chips != null and chips.get_child_count() == ui.run.state["result"]["levels"].size(), "one chip per level gained")
	var btn = ui.screen_root.find_children("*", "Button", true, false).filter(func(b): return b.text == "Back to main menu")
	check(btn.size() == 1, "the way back to the menu")
	completed = true
