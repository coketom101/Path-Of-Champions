extends "res://tests/suite.gd"
# Map stops: upgrade, card removal, treasure and secret stops (adventure_run.gd), their validation and screens.
const AdventureRun = preload("res://src/adventure/adventure_run.gd")
const Validator = preload("res://src/content/validator.gd")
const MapGenerator = preload("res://src/adventure/map_generator.gd")
const SaveSystem = preload("res://src/save/save_system.gd")

# A run on a small custom map: start -> each stop in `types` in a row -> a final battle.
func _run_on(nodes, seed_value = 5):
	var run = AdventureRun.new(db)
	run.start("base:adv_ashen_road", "base:starter_veyra", seed_value)
	var adv = db.adventures["base:adv_ashen_road"].duplicate(true)
	var boss = adv["nodes"].filter(func(n): return n["type"] == "boss")[0].duplicate(true)
	boss["id"] = "end"
	boss["next"] = []
	adv["nodes"] = nodes + [boss]
	adv["start"] = {"nodes": [nodes[0]["id"]]}
	run.state["generated"] = adv
	return run

func _not_champion(run):
	for i in range(run.state["deck"].size()):
		if db.base_of(run.state["deck"][i]) != run.state["champion"]:
			return i
	return -1

func test_upgrade_stop_offers_cards_with_upgrades():
	var run = _run_on([{"id": "u", "type": "upgrade", "x": 0, "y": 0, "next": ["end"]}])
	check(run.enter("u") and run.state["status"] == "reward" and run.state["offer"]["kind"] == "upgrade", "an upgrade stop offers a choice")
	var opts = run.state["offer"]["options"]
	check(opts.size() == 3, "three cards to choose from")
	var bases = opts.map(func(o): return db.base_of(o["card"]))
	check(bases[0] != bases[1] and bases[1] != bases[2] and bases[0] != bases[2], "three different cards")
	check(opts.all(func(o): return db.items[o["item"]].get("archetype", "") == "upgrade" and db.why_no_item(o["card"], o["item"]) == ""), "each with an upgrade that fits it")
	var pick = opts[0]
	var size = run.state["deck"].size()
	check(run.choose_reward(0), "upgrade chosen")
	check(run.state["deck"].size() == size and run.state["deck"][int(pick["index"])].contains(pick["item"]), "the card in the deck now carries the upgrade")
	check(run.state["status"] == "map" and run.available_nodes() == ["end"], "and the road goes on")
	# upgrades never turn up as ordinary item rewards, and ordinary items never at an upgrade stop
	var plain = _run_on([{"id": "i", "type": "item", "x": 0, "y": 0, "next": ["end"]}])
	plain.enter("i")
	check(plain.state["offer"]["options"].all(func(o): return db.items[o["item"]].get("archetype", "") != "upgrade"), "item rewards leave upgrades out")
	completed = true

func test_upgrade_reroll_keeps_upgrades():
	var run = _run_on([{"id": "u", "type": "upgrade", "x": 0, "y": 0, "next": ["end"]}])
	run.state["rerolls"] = 1
	run.enter("u")
	var before = run.state["offer"]["options"].map(func(o): return o["card"])
	check(run.reroll(), "reroll works at an upgrade stop")
	var after = run.state["offer"]["options"]
	check(after.all(func(o): return db.items[o["item"]].get("archetype", "") == "upgrade"), "rerolled offers are still upgrades")
	check(after.any(func(o): return not before.has(o["card"])), "and offer other cards where it can")
	completed = true

func test_removal_stop_removes_for_free_with_limits():
	var run = _run_on([{"id": "r", "type": "removal", "x": 0, "y": 0, "next": ["end"], "removals": 2}])
	check(run.enter("r") and run.state["status"] == "removal" and run.state["offer"]["left"] == 2, "a removal stop opens with two removals")
	var gold = run.state["gold"]
	var champ_at = -1
	var other = -1
	for i in range(run.state["deck"].size()):
		if db.base_of(run.state["deck"][i]) == run.state["champion"]:
			champ_at = i
		elif other == -1:
			other = i
	check(champ_at != -1 and run.why_cannot_purge(champ_at) != "", "the champion cannot be removed")
	var size = run.state["deck"].size()
	check(run.purge_card(other) and run.state["deck"].size() == size - 1 and run.state["gold"] == gold, "a card goes, for free")
	check(run.state["status"] == "removal" and run.state["offer"]["left"] == 1, "one removal left, still here")
	check(run.purge_card(_not_champion(run)), "the second removal")
	check(run.state["status"] == "map", "all removals used: the stop is done")
	# leaving early and the deck floor
	var keep = _run_on([{"id": "r", "type": "removal", "x": 0, "y": 0, "next": ["end"]}])
	keep.enter("r")
	keep.state["deck"] = keep.state["deck"].slice(0, AdventureRun.MIN_DECK)
	keep.state["deck"].append(db.cards.keys().filter(func(id): return db.cards[id].get("collectible", true) and not db.cards[id].get("champion", false))[0])
	keep.state["deck"] = keep.state["deck"].slice(keep.state["deck"].size() - AdventureRun.MIN_DECK)
	var any = _not_champion(keep)
	check(keep.why_cannot_purge(any).contains("at least"), "the deck at least %d cards" % AdventureRun.MIN_DECK)
	check(keep.leave() and keep.state["status"] == "map", "you may leave without removing anything")
	completed = true

func test_treasure_stop_gives_gold_and_a_rare_choice():
	var run = _run_on([{"id": "t", "type": "treasure", "x": 0, "y": 0, "next": ["end"]}])
	var gold = run.state["gold"]
	check(run.enter("t") and run.state["gold"] == gold + AdventureRun.TREASURE["gold"], "treasure pays gold")
	check(run.state["status"] == "reward" and run.state["offer"]["kind"] == "power", "and offers powers")
	check(run.state["offer"]["options"].all(func(id): return db.powers[id].get("rarity", "common") != "common"), "rare or better only")
	var own = _run_on([{"id": "t", "type": "treasure", "x": 0, "y": 0, "next": ["end"], "reward": {"gold": 5}}])
	own.enter("t")
	check(own.state["status"] == "map" and own.state["gold"] == gold + 5, "a treasure's own reward replaces the default")
	completed = true

func test_secret_stops_appear_when_earned():
	var nodes = [{"id": "a", "type": "gold", "x": 0, "y": 0, "next": ["end", "s"], "reward": {"gold": 10}},
		{"id": "s", "type": "gold", "x": 1, "y": 1, "next": [], "secret": {"gold": 500}, "reward": {"gold": 1}}]
	var run = _run_on(nodes)
	run.enter("a")
	check(run.state["status"] == "map" and run.available_nodes() == ["end"], "a secret stop is hidden until earned")
	check(run.is_hidden(run.node("s")) and run.secret_hint(run.node("s")).contains("500 gold"), "the hint says what to do")
	check(not run.enter("s"), "and cannot be entered")
	run.state["gold"] = 600
	check(run.available_nodes() == ["end", "s"] and run.secret_hint(run.node("s")) == "", "with the gold in hand it appears")
	check(run.enter("s") and run.state["status"] == "won", "and leads on (here: it ends the adventure)")
	# elites and visited stops
	var probe = _run_on(nodes)
	probe.state["completed"] = []
	check(not probe.secret_open({"secret": {"elites": 1}}), "no elites won yet")
	var with_elite = db.adventures["base:adv_frostmere"]
	check(with_elite["nodes"].any(func(n): return n.has("secret")), "Frostmere has a secret boss")
	var fr = AdventureRun.new(db)
	fr.start("base:adv_frostmere", "base:starter_veyra", 3)
	var secret = fr.node("s1")
	check(fr.is_hidden(secret), "Frostmere's secret boss starts hidden")
	fr.state["completed"] = ["c2", "f1"]
	check(not fr.is_hidden(secret), "after both elite battles it is found")
	check(fr.secret_open({"secret": {"visited": ["c2"]}}) and not fr.secret_open({"secret": {"visited": ["e3"]}}), "visited stops count")
	completed = true

func test_map_stops_validate_and_generate():
	var v = Validator.new(db)
	var adv = db.adventures["base:adv_frostmere"].duplicate(true)
	adv["id"] = "x:adv"
	check(v.validate("adventures", adv).is_empty(), "Frostmere with its secret boss validates: " + str(v.validate("adventures", adv)))
	adv["nodes"].filter(func(n): return n["id"] == "g1")[0]["next"].append_array(["u1", "r1", "t1"])
	adv["nodes"].append({"id": "u1", "type": "upgrade", "x": 8, "y": 0, "next": []})
	adv["nodes"].append({"id": "r1", "type": "removal", "x": 8, "y": 1, "next": [], "removals": 2})
	adv["nodes"].append({"id": "t1", "type": "treasure", "x": 8, "y": 2, "next": [], "reward": {"gold": 10, "choose": "relic", "min_rarity": "epic"}})
	check(v.validate("adventures", adv).is_empty(), "the new stop types validate: " + str(v.validate("adventures", adv)))
	adv["nodes"][-2]["removals"] = 9
	adv["nodes"][-1]["reward"]["min_rarity"] = "shiny"
	adv["nodes"][-3]["secret"] = {"luck": 3}
	var errs = v.validate("adventures", adv)
	check(errs.any(func(e): return e.contains("removals")) and errs.any(func(e): return e.contains("min_rarity")) and errs.any(func(e): return e.contains("secret")), "bad removals, rarity and secret refused: " + str(errs))
	# generated maps use the new stops
	var seen = {}
	for s in range(12):
		var gen = MapGenerator.new(db).generate(1000 + s, {"id": "base:adv_ashen_road", "columns": 9})
		for n in gen["nodes"]:
			seen[n["type"]] = true
		check(v.validate("adventures", gen).is_empty(), "generated map %d validates" % s)
	check(seen.has("upgrade") and seen.has("removal") and seen.has("treasure"), "generated maps include upgrade, removal and treasure stops: " + str(seen.keys()))
	completed = true

func test_map_stop_screens():
	SaveSystem.new("user://test_adv_profiles").delete_run("default")
	var ui = runner.make_adventure_ui()
	ui.start_adventure("base:adv_ashen_road", "base:starter_orla", 314)
	var run = ui.run
	var adv = db.adventures["base:adv_ashen_road"].duplicate(true)
	var boss = adv["nodes"].filter(func(n): return n["type"] == "boss")[0].duplicate(true)
	boss["id"] = "end"
	adv["nodes"] = [{"id": "r", "type": "removal", "x": 0, "y": 0, "next": ["s", "end"]},
		{"id": "s", "type": "boss", "x": 1, "y": 1, "next": [], "secret": {"gold": 999}, "enemy": boss["enemy"]}, boss]
	adv["start"] = {"nodes": ["r"]}
	run.state["generated"] = adv
	ui.show_run()
	check(ui.adventure_ui.node_details(adv["nodes"][0]).contains("Remove up to 1 card"), "the map explains a removal stop")
	ui.adventure_ui._on_node("r")
	check(run.state["status"] == "removal" and ui.screen == "adventure", "the removal screen opens")
	var size = run.state["deck"].size()
	ui.adventure_ui._on_purge(_not_champion(run))
	check(run.state["deck"].size() == size - 1 and run.state["status"] == "map", "clicking a card removes it and the stop ends")
	ui.show_run()
	check(run.available_nodes() == ["end"], "the hidden secret boss is not on offer")
	completed = true
