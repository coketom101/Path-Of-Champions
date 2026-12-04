extends "res://tests/suite.gd"
# Power pass (2026-12-04, tools/power_level_pass.py): stronger powers, relics, items, champion and support cards,
# and level rewards that put card items on starting-deck cards.
const SaveSystem = preload("res://src/save/save_system.gd")
const Progression = preload("res://src/progression/progression.gd")

func test_level_rewards_item_the_starting_deck():
	var d = runner.bundled_db()
	var prog = Progression.new(d, SaveSystem.new("user://unused").new_profile("pp"))
	var champs = 0
	for champ in d.champions.values():
		if not d.decks.has(champ.get("starter_deck", "")):
			continue
		champs += 1
		var deck = d.deck_list(champ["starter_deck"])
		var bases = deck.map(func(c): return d.base_of(c))
		var b = prog.start_bonuses(champ["id"], {"level": 30, "stars": 0})
		var on_deck = 0
		for pair in b["items"]:
			if bases.has(pair.get("card", "")):
				on_deck += 1
				check(d.items.has(pair["item"]) and d.with_item(pair["card"], pair["item"]) != "", "%s: %s fits %s" % [champ["id"], pair["item"], pair["card"]])
		check(on_deck >= 4, "%s: level 30 puts at least 4 items on starting-deck cards (%d)" % [champ["id"], on_deck])
	check(champs >= 60, "every champion checked (%d)" % champs)
	completed = true

func test_items_are_stronger():
	var d = runner.bundled_db()
	var w = d.items["base:item_whetstone"]
	check(int(w.get("power", 0)) == 2 and w.get("text", "").contains("+2"), "Whetstone gives +2|+0: " + str(w.get("text", "")))
	var t = d.items["base:item_giants_pulse"]
	check(int(t.get("power", 0)) == 3 and int(t.get("health", 0)) == 3, "Giant's Pulse gives +3|+3")
	completed = true

func test_pass_left_enemy_powers_alone():
	# The pass never marks star powers or enemy-only powers (tools/power_level_pass_done.json).
	var done = JSON.parse_string(FileAccess.get_file_as_string("res://tools/power_level_pass_done.json"))
	check(done != null, "done list exists")
	if done != null:
		var list = done if typeof(done) == TYPE_ARRAY else done.get("done", [])
		for key in list:
			if not str(key).begins_with("powers|"):
				continue
			var id = str(key).split("|")[1]
			check(not id.contains(":boss_") and not id.contains(":fx_") and not id.contains(":star_"), "not an enemy or star power: " + id)
	completed = true
