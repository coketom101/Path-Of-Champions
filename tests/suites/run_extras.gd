extends "res://tests/suite.gd"
# Curses, champion duos, secret bosses and hidden paths, and mode high scores
# (src/adventure/run_extras.gd, adventure_run.gd, map_generator.gd, modes.gd, progression.gd).
const AdventureRun = preload("res://src/adventure/adventure_run.gd")
const RunExtras = preload("res://src/adventure/run_extras.gd")
const Progression = preload("res://src/progression/progression.gd")
const SaveSystem = preload("res://src/save/save_system.gd")
const MapGenerator = preload("res://src/adventure/map_generator.gd")
const Modes = preload("res://src/adventure/modes.gd")
const Validator = preload("res://src/content/validator.gd")

const CHAMP = "base:champ_veyra"
const ADV = "base:adv_frostmere"

# The newest node with that name (old screens may still be waiting to be freed).
func _named(node, wanted) -> Variant:
	var hit = null
	for c in node.get_children():
		if c.is_queued_for_deletion():
			continue
		var h = _named(c, wanted)
		if h != null:
			hit = h
	if hit == null and node.name == wanted:
		return node
	return hit

func _run(curses = [], second = "", adv = ADV, champ = CHAMP, seed_value = 5):
	var run = AdventureRun.new(db)
	var opts = {}
	if not curses.is_empty():
		opts["curses"] = curses
	if second != "":
		opts["second"] = second
	run.start(adv, champ, seed_value, {}, [], "", opts)
	return run

func _to_battle(run):
	var guard = 0
	while run.state["status"] != "combat" and guard < 20:
		guard += 1
		match run.state["status"]:
			"map":
				run.enter(run.available_nodes()[0])
			"reward":
				run.choose_reward(0)
			_:
				run.leave()

func test_content_loads_and_validates():
	check(db.curses.size() >= 16, "sixteen curses load: %d" % db.curses.size())
	check(db.duos.size() >= 21, "duo bonuses load: %d" % db.duos.size())
	var v = Validator.new(db)
	var bad = []
	for id in db.curses:
		bad.append_array(v.validate("curses", db.curses[id]))
	for id in db.duos:
		bad.append_array(v.validate("duos", db.duos[id]))
	check(bad.is_empty(), "every curse and duo passes the in-game validator: %s" % [bad.slice(0, 3)])
	var wrong = v.validate("curses", {"id": "custom:x", "name": "X", "text": "t", "heat": 9, "mutators": {"enemy_powers": ["base:nope"]}, "colour": 1})
	check(wrong.size() >= 3, "a broken curse is refused: %s" % [wrong])
	var wrong_duo = v.validate("duos", {"id": "custom:d", "name": "D", "champions": [CHAMP, CHAMP], "match": {"same": "region"}})
	check(wrong_duo.size() >= 2, "a broken duo is refused: %s" % [wrong_duo])
	completed = true

func test_curses_change_the_run_and_battles():
	var plain = _run()
	var ids = ["base:curse_early_embers", "base:curse_stubborn_foes", "base:curse_cunning_foes", "base:curse_frail",
		"base:curse_price_gouging", "base:curse_cold_hearths", "base:curse_narrow_roads", "base:curse_no_second_chances"]
	var run = _run(ids)
	check(run.state["curses"] == ids, "the curses are kept on the run")
	check(run.heat() == RunExtras.heat(db, ids) and run.heat() == 13, "heat adds up: %d" % run.heat())
	check(run.state["max_nexus"] == plain.state["max_nexus"] - 5 and run.state["nexus"] == run.state["max_nexus"], "Frail Nexus takes 5 max Nexus")
	check(int(run.state["revives"]) == 0 and int(run.state["rerolls"]) == 0, "No Second Chances: no revives, no rerolls")
	check(is_equal_approx(run.curse_price_factor(), 1.5), "Price Gouging: prices x1.5")
	_to_battle(run)
	_to_battle(plain)
	var cfg = run.encounter_config()
	var cfg0 = plain.encounter_config()
	check(cfg["enemy"]["powers"].has("base:curse_early_embers"), "Early Embers is an enemy power")
	check(cfg["enemy"]["nexus"] == cfg0["enemy"]["nexus"] + 5, "Stubborn Foes: +5 enemy Nexus (%d vs %d)" % [cfg["enemy"]["nexus"], cfg0["enemy"]["nexus"]])
	check(cfg["enemy"].get("ai_level", "") == "hard", "Cunning Foes: Hard AI")
	# Early Embers in a real battle: the enemy has two more gems in round 1.
	var g = Combat.new(db, 3)
	g.setup(cfg)
	var bots = [AIPlayer.new("midrange"), AIPlayer.new("midrange")]
	var steps = 0
	while g.phase == "mulligan" and steps < 4:
		steps += 1
		var p = 0 if not g.players[0]["mulligan_done"] else 1
		g.apply(bots[p].choose(g, p))
	check(g.players[1]["gems"] >= g.players[0]["gems"] + 1, "enemies start with extra mana gems: %d" % g.players[1]["gems"])
	# heal and reward options
	run.state["status"] = "healer"
	run.state["node"] = "e1"
	plain.state["status"] = "healer"
	plain.state["node"] = "e1"
	check(run.heal_amount() == int(round(plain.heal_amount() * 0.5)), "Cold Hearths halves healing: %d vs %d" % [run.heal_amount(), plain.heal_amount()])
	run.state["status"] = "map"
	run.state["node"] = "a1"
	run._grant({"choose": "card", "count": 3})
	check(run.state["offer"]["options"].size() == 2, "Narrow Roads: one option fewer")
	run.state["status"] = "map"
	run._grant({"choose": "card", "count": 2})
	check(run.state["offer"]["options"].size() == 2, "never below two")
	completed = true

func test_curse_groups_unlocks_and_pay():
	var both = RunExtras.valid_curses(db, ["base:curse_stubborn_foes", "base:curse_iron_walls"])
	check(both == ["base:curse_stubborn_foes"], "curses of one group don't stack")
	check(RunExtras.why_not_curse(db, "base:curse_iron_walls", [], 0) != "", "locked curses wait for adventure wins")
	check(RunExtras.valid_curses(db, ["base:curse_iron_walls"], 0).is_empty(), "and are dropped when locked")
	check(RunExtras.reward_percent(4) == 60 and RunExtras.reward_percent(99) == 200, "15%% per heat, capped at 200%%")
	var run = _run(["base:curse_war_paint"])
	_to_battle(run)
	var gold = int(run.state["gold"])
	run.finish_combat(0, run.state["nexus"])
	check(int(run.state["gold"]) >= gold + 6, "a cursed run pays extra gold per win")
	# rewards: XP and currencies grow with heat
	var prog = Progression.new(db, SaveSystem.new().new_profile("t"))
	var base_state = {"adventure": ADV, "champion_id": CHAMP, "status": "won", "xp": 100, "relics_found": [], "stats": {"wins": 4}}
	var r0 = prog.apply_run(base_state.duplicate(true))
	var hot = base_state.duplicate(true)
	hot["heat"] = 5
	hot["curses"] = ["base:curse_war_paint"]
	var prog2 = Progression.new(db, SaveSystem.new().new_profile("t2"))
	var r1 = prog2.apply_run(hot)
	check(r1["xp"] == 175 and r0["xp"] == 100, "heat 5 pays +75%% XP: %d" % r1["xp"])
	check(int(r1.get("curse_bonus", 0)) == 75, "the bonus is reported")
	var k = r0["currencies"].keys()[0] if not r0["currencies"].is_empty() else ""
	check(k != "" and int(r1["currencies"][k]) == int(r0["currencies"][k]) * 175 / 100, "and +75%% currencies: %s vs %s" % [r1["currencies"], r0["currencies"]])
	check(prog2.best_heat(ADV) == 5, "the best heat won is recorded")
	completed = true

func test_duos():
	var named = RunExtras.duo_for(db, "base:champ_ysolde", "base:champ_rhoswen")
	check(named != null and named["id"] == "base:duo_winters_wall", "a named pair gets its own bonus")
	check(RunExtras.duo_for(db, "base:champ_rhoswen", "base:champ_ysolde")["id"] == "base:duo_winters_wall", "in either order")
	var region = RunExtras.duo_for(db, "base:champ_veyra", "base:champ_aldous")
	check(region != null and region["id"] == "base:duo_kindred_banners", "same region: Kindred Banners")
	check(RunExtras.duo_for(db, "base:champ_veyra", "base:champ_veyra") == null, "a champion can't pair with itself")
	for a in db.champions:
		for b in ["base:champ_veyra", "base:champ_mirela"]:
			if a != b:
				check(RunExtras.duo_for(db, a, b) != null, "every pair gets some bonus")
				break
	check(RunExtras.named_partners(db, "base:champ_orla").has("base:champ_hessa"), "the partner picker knows named pairs")
	# a normal adventure with a partner
	var run = _run([], "base:champ_rhoswen", ADV, "base:champ_ysolde")
	check(run.state.get("second_champion", "") == "base:champ_rhoswen", "the partner travels along")
	check(run.state["powers"].has("base:duo_winters_wall"), "the duo power is held from the start")
	check(run.state.get("duo", "") == "base:duo_winters_wall", "the duo is recorded")
	var partner_card = db.champions["base:champ_rhoswen"]["card"]
	check(run.state["deck"].has(partner_card), "the partner's champion card joins the deck")
	check(run.run_champions().has("base:champ_rhoswen"), "the partner's powers can be offered")
	var kin = _run([], "base:champ_aldous")
	check(int(kin.state["max_nexus"]) == int(_run().state["max_nexus"]) + 3, "Kindred Banners adds 3 max Nexus")
	# the partner earns half the XP
	var prog = Progression.new(db, SaveSystem.new().new_profile("t"))
	var st = {"adventure": ADV, "champion_id": "base:champ_ysolde", "second_champion": "base:champ_rhoswen", "status": "won", "xp": 200, "relics_found": [], "stats": {"wins": 4}}
	var r = prog.apply_run(st)
	check(r.get("partner", {}).get("xp", 0) == 100, "the partner earns half the XP: %s" % r.get("partner"))
	completed = true

func test_secret_paths_in_every_adventure():
	for id in db.adventures:
		var a = db.adventures[id]
		if a.get("generated", false) or not id.begins_with("base:"):
			continue
		var secret_bosses = a["nodes"].filter(func(n): return n["type"] == "boss" and n.has("secret"))
		check(not secret_bosses.is_empty(), "%s has a secret boss" % id)
	var run = _run()
	var trail = run.node("hidden_trail")
	check(trail == null, "Frostmere keeps its own secret boss and no extra trail")
	var ash = _run([], "", "base:adv_ashen_road")
	var t = ash.node("hidden_trail")
	var sb = ash.node("hidden_boss")
	check(t != null and sb != null and sb.get("secret_boss", false), "the Ashen Road has a hidden trail and a secret boss")
	check(ash.is_hidden(t) and ash.is_hidden(sb), "both start hidden")
	check(ash.secret_hint(t).contains("win 3 battles"), "the hint names the condition: " + ash.secret_hint(t))
	ash.state["stats"]["wins"] = 3
	check(not ash.is_hidden(t) and ash.is_hidden(sb), "three wins reveal the trail, not yet the boss")
	ash.state["completed"].append("hidden_trail")
	check(not ash.is_hidden(sb), "walking the trail reveals the secret boss")
	completed = true

func test_new_secret_conditions_and_records():
	var run = _run()
	var n = {"id": "x", "type": "treasure", "next": [], "secret": {"flawless": 1, "heat": 2, "duo": 1}}
	check(not run.secret_open(n), "closed at first")
	run.state["stats"]["flawless"] = 1
	run.state["heat"] = 2
	check(not run.secret_open(n), "still needs a partner")
	run.state["second_champion"] = "base:champ_kael"
	check(run.secret_open(n), "flawless wins, heat and a partner open it")
	var h = _run().secret_hint(n)
	check(h.contains("without losing Nexus") and h.contains("heat 2") and h.contains("partner"), "hints for the new conditions: " + h)
	# flawless wins and a secret boss win are counted
	var r = _run()
	_to_battle(r)
	r.finish_combat(0, r.state["nexus"])
	check(int(r.state["stats"].get("flawless", 0)) == 1, "a win without Nexus loss is flawless")
	var r2 = _run()
	_to_battle(r2)
	r2.finish_combat(0, r2.state["nexus"] - 3)
	check(int(r2.state["stats"].get("flawless", 0)) == 0, "a win with Nexus loss is not")
	var sr = _run()
	sr.state["status"] = "combat"
	sr.state["node"] = "s1"
	sr.state["combat"] = {"seed": 1, "history": []}
	sr.finish_combat(0, 10)
	check(sr.state.get("secret_bosses", []) == ["s1"], "beating a secret boss is recorded on the run")
	sr.state["status"] = "won"
	var prog = Progression.new(db, SaveSystem.new().new_profile("t"))
	prog.apply_run(sr.state)
	check(prog.secrets_beaten(ADV) == ["s1"], "and on the profile")
	completed = true

func test_generated_maps_get_a_hidden_path():
	var found = 0
	for s in range(1, 6):
		var adv = MapGenerator.new(db).generate(s, {"id": "gen:t%d" % s, "difficulty": 2, "columns": 7})
		var ids = adv["nodes"].map(func(n): return n["id"])
		if ids.has("hidden_trail") and ids.has("hidden_boss"):
			found += 1
			var errs = Validator.new(db).validate("adventures", adv)
			check(errs.is_empty(), "a generated map with a hidden path validates: %s" % [errs.slice(0, 3)])
	check(found == 5, "random maps get a hidden trail and secret boss: %d of 5" % found)
	var rush = MapGenerator.new(db).generate(3, {"id": "gen:r", "boss_rush": true, "columns": 6})
	check(not rush["nodes"].any(func(n): return n["id"] == "hidden_trail"), "but not boss rush")
	var off = MapGenerator.new(db).generate(3, {"id": "gen:o", "secret_path": false})
	check(not off["nodes"].any(func(n): return n["id"] == "hidden_trail"), "and not when turned off")
	completed = true

func test_mode_high_scores():
	var profile = SaveSystem.new().new_profile("t")
	var modes = Modes.new(db, profile)
	var mid = "base:mode_daily"
	var now = 1796342400
	for i in range(12):
		modes.start_attempt(mid, now)
		var st = {"mode_id": mid, "status": "won" if i % 3 == 0 else "lost", "stats": {"wins": i, "flawless": 1}, "floor": 1, "nexus": 10,
			"champion_id": CHAMP, "heat": i % 2}
		var res = modes.finish(st)
		check(res.has("score") and int(res["score"]) == RunExtras.score(db, st), "a finished run scores points")
	var table = modes.high_scores(mid)
	check(table.size() == Modes.TABLE_SIZE, "the table keeps the best ten")
	var sorted = true
	for i in range(table.size() - 1):
		sorted = sorted and int(table[i]["score"]) >= int(table[i + 1]["score"])
	check(sorted, "best first")
	check(modes.high_scores(mid, modes.period_key(mid, now)).size() == table.size(), "today's runs carry today's key")
	var won = {"status": "won", "stats": {"wins": 5}, "nexus": 12, "heat": 0, "floor": 1}
	var hot = won.duplicate(true)
	hot["heat"] = 3
	check(RunExtras.score(db, hot) == int(round(RunExtras.score(db, won) * 1.3)), "heat raises the score")
	completed = true

func test_ui_run_options_and_scores():
	var ui = make_ui(4)
	ui.profile["adventures"]["won"] = 3
	ui.menus.chosen_curses = []
	ui.menus.duo_on = false
	ui.menus.curses_open = true
	ui.menus.show_adventure_champions(ADV)
	check(_named(ui.screen_root, "RunOptions") != null and _named(ui.screen_root, "CurseList") != null, "the champion choice shows the curse list")
	check(_named(ui.screen_root, "DuoToggle") != null, "and the duo switch")
	ui.menus.toggle_curse("base:curse_stubborn_foes", ADV)
	ui.menus.toggle_curse("base:curse_iron_walls", ADV)
	check(ui.menus.chosen_curses == ["base:curse_stubborn_foes"], "clashing curses can't both be picked")
	ui.menus.toggle_curse("base:curse_war_paint", ADV)
	var tog = _named(ui.screen_root, "CursesToggle")
	check(tog != null and tog.text.contains("heat 3"), "the button shows the heat: " + (tog.text if tog != null else ""))
	# duo: pick Ysolde, then Rhoswen
	ui.menus.duo_on = true
	ui.menus.show_adventure_champions(ADV, "", "base:champ_ysolde")
	check(_named(ui.screen_root, "DuoBonus") != null, "partners show their duo bonus")
	ui.saves.delete_run(ui.PROFILE)
	ui.start_adventure(ADV, "base:champ_ysolde", 9, "base:champ_rhoswen", ui.menus.chosen_curses)
	check(ui.run != null and ui.run.state.get("second_champion", "") == "base:champ_rhoswen", "the run starts with the partner")
	check(ui.run.heat() == 3 and int(ui.run.state.get("curse_gold", 0)) == 9, "and the curses, paid from the reward profile")
	check(ui.screen == "adventure" and _named(ui.screen_root, "RunCurses") != null and _named(ui.screen_root, "RunDuo") != null, "the map shows the duo and the curses")
	ui.abandon_run()
	ui.menus.duo_on = false
	ui.menus.chosen_curses = []
	# high scores screen
	ui.modes.start_attempt("base:mode_random", ui.local_now())
	ui.modes.finish({"mode_id": "base:mode_random", "status": "won", "stats": {"wins": 4}, "floor": 1, "nexus": 9, "champion_id": CHAMP})
	ui.menus.show_modes()
	check(_named(ui.screen_root, "HighScores") != null, "a mode with scores offers its table")
	ui.menus.show_high_scores("base:mode_random")
	check(ui.screen == "high_scores" and _named(ui.screen_root, "ScoreTable") != null, "the high-score table draws")
	completed = true

func test_studio_edits_curses_and_duos():
	var ui = runner.make_studio_ui("extras")
	ui.use_profile("default")
	ui.show_studio()
	var s = ui.studio
	for k in ["curses", "duos"]:
		s.select_kind(k)
		s.on_new()
		var id = s.selected
		s.show()
		check(s.model.is_custom(k, id), "a new %s entry is made" % k)
		check(s.model.validate_entry(k, s.model.get_entry(k, id)).is_empty(), "the %s template is valid: %s" % [k, s.model.validate_entry(k, s.model.get_entry(k, id))])
		var before = s.model.get_entry(k, id).duplicate(true)
		s.working["name"] = "Edited " + k
		s.commit()
		# a new entry's automatic id follows its name, so read it back from the selection
		check(s.model.get_entry(k, s.selected)["name"] == "Edited " + k, "the %s form edits and commits" % k)
		s.on_undo()
		check(s.model.get_entry(k, s.selected)["name"] == before["name"], "undo works for %s" % k)
	s.select_kind("curses")
	s.select_entry("base:curse_early_embers")
	s.on_duplicate()
	check(s.model.is_custom("curses", s.selected), "a base curse can be duplicated into the pack")
	ui.free()
	completed = true
