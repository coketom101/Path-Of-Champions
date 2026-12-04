extends "res://tests/suite.gd"
# Extra game modes: rule twists, the Monthly Trial, the Nightmare of the week, constellation trials
# (fixed level and stars), Wild Draft champion offers, fairer draft offers with rerolls and the Modes screen.
const Modes = preload("res://src/adventure/modes.gd")
const AdventureRun = preload("res://src/adventure/adventure_run.gd")
const SaveSystem = preload("res://src/save/save_system.gd")
const Validator = preload("res://src/content/validator.gd")
const Progression = preload("res://src/progression/progression.gd")
const Goals = preload("res://src/progression/goals.gd")
const DAY = 86400
const T0 = 1796342400   # 2026-12-04 00:00 UTC

func _modes(name):
	return Modes.new(db, SaveSystem.new().new_profile(name))

func test_apply_rules_merges_mutators_and_start():
	var adv = {"start": {"nexus": 20, "gold": 10, "powers": ["base:power_ember"]}, "mutators": {"enemy_powers": ["base:power_thick_hide"], "enemy_nexus": 1}}
	Modes._apply_rules(adv, {"mutators": {"enemy_powers": ["base:power_thick_hide", "base:boss_gatekeeper"], "enemy_nexus": 2, "ai_level": "hard"},
		"start": {"gold": 30, "rerolls": 1, "powers": ["base:power_ember", "base:power_hearthfire"]}})
	check(adv["mutators"]["enemy_powers"] == ["base:power_thick_hide", "base:boss_gatekeeper"], "enemy powers added once: " + str(adv["mutators"]))
	check(adv["mutators"]["enemy_nexus"] == 3 and adv["mutators"]["ai_level"] == "hard", "numbers add up, AI level replaced")
	check(adv["start"]["gold"] == 40 and adv["start"]["rerolls"] == 1, "start numbers add up")
	check(adv["start"]["powers"] == ["base:power_ember", "base:power_hearthfire"], "start powers added once")
	Modes._apply_rules(adv, {"start": {"nexus": -50}})
	check(adv["start"]["nexus"] == 1, "starting Nexus never below 1")
	# Negative gold or rerolls from a twist never leave a run below zero.
	var run = AdventureRun.new(db)
	var m = _modes("trules")
	var built = m.build("base:mode_random", T0, 3)
	built["adventure"]["start"]["gold"] = -60
	built["adventure"]["start"]["rerolls"] = -1
	run.start(built["adventure"], "base:champ_veyra", built["seed"], {"start_gold": 20}, [], "random", built["opts"])
	check(run.state["gold"] == 0 and run.state["rerolls"] == 0, "gold and rerolls clamp at 0")
	completed = true

func test_daily_twist_and_monthly_trial():
	var m = _modes("tmonthly")
	var v = Validator.new(db)
	var d1 = m.build("base:mode_daily", T0 + 60, 1)
	var d2 = m.build("base:mode_daily", T0 + 7000, 2)
	check(d1["twists"].size() == 1 and d1["twists"][0]["name"] == d2["twists"][0]["name"], "one daily twist, the same all day")
	check(m.twist_text(d1["twists"][0]) != "", "twist has words: " + m.twist_text(d1["twists"][0]))
	check(d1["adventure"]["twists"] == [d1["twists"][0]["name"]], "the twist is named in the map")
	var names = {}
	for i in range(20):
		names[m.build("base:mode_daily", T0 + i * DAY, 1)["twists"][0]["name"]] = true
	check(names.size() >= 4, "twists change from day to day: %d" % names.size())
	var mon = m.build("base:mode_monthly", T0, 1)
	var adv = mon["adventure"]
	check(mon["twists"].size() == 2 and mon["twists"][0]["name"] != mon["twists"][1]["name"], "two different monthly twists")
	check(adv["mutators"].get("ai_level", "") == "hard" and int(adv["mutators"].get("enemy_nexus", 0)) >= 2, "monthly enemies on Hard with more Nexus")
	check(adv["start"].get("powers", []).size() >= 1, "a legendary blessing")
	check(v.validate("adventures", adv).is_empty(), "monthly map validates: " + str(v.validate("adventures", adv)))
	check(JSON.stringify(adv) == JSON.stringify(m.build("base:mode_monthly", T0 + 20 * DAY, 9)["adventure"]), "same month, same map")
	check(JSON.stringify(adv) != JSON.stringify(m.build("base:mode_monthly", T0 + 40 * DAY, 9)["adventure"]), "next month, new map")
	check(m.seconds_left("base:mode_monthly", T0) == 28 * DAY, "new trial on the 1st")
	# Three attempts a month (the profile needs 3 wins to open it).
	m.profile["adventures"] = {"won": 3}
	check(m.why_locked("base:mode_monthly", T0) == "", "open after 3 wins")
	for i in range(3):
		m.start_attempt("base:mode_monthly", T0 + i)
	check(m.why_locked("base:mode_monthly", T0 + DAY).contains("this month"), "three attempts used")
	check(m.why_locked("base:mode_monthly", T0 + 30 * DAY) == "", "new attempts next month")
	# A monthly battle carries the twists into the enemy setup.
	var run = AdventureRun.new(db)
	run.start(adv, "base:champ_orla", mon["seed"], {}, [], "monthly", mon["opts"])
	while run.state["status"] != "combat":   # the opening power stop comes first
		run.enter(run.available_nodes()[0])
		if run.state["status"] == "reward":
			run.choose_reward(-1)
	var cfg = run.encounter_config()
	check(cfg["enemy"].get("ai_level", "") == "hard", "monthly enemy plays on Hard")
	check(run.state["powers"].size() >= 1, "the blessing is a run power")
	completed = true

func test_nightmare_of_the_week():
	var m = _modes("tnightmare")
	var v = Validator.new(db)
	var built = m.build("base:mode_nightmare_week", T0, 1)
	var adv = built["adventure"]
	check(db.adventures.has(adv.get("source", "")) and db.adventures[adv["source"]].get("nightmare", false), "a Nightmare adventure: " + str(adv.get("source", "")))
	check(adv["id"] == "mode:mode_nightmare_week" and adv.get("nightmare", false), "a copy under the mode's id, still a Nightmare")
	check(adv["nodes"].size() == db.adventures[adv["source"]]["nodes"].size(), "its map is kept")
	check(adv["champions"].size() == db.champions.size() and not adv.has("unlock"), "open to every champion")
	check(v.validate("adventures", adv).is_empty(), "copy validates: " + str(v.validate("adventures", adv)))
	check(JSON.stringify(adv) == JSON.stringify(m.build("base:mode_nightmare_week", T0 + 2 * DAY, 5)["adventure"]), "same week, same Nightmare")
	var sources = {}
	for w in range(8):
		sources[m.build("base:mode_nightmare_week", T0 + w * 7 * DAY, 1)["adventure"]["source"]] = true
	check(sources.size() >= 2, "the Nightmare rotates")
	var run = AdventureRun.new(db)
	run.start(adv, "base:champ_kael", built["seed"], {}, [], "nightmare_week", built["opts"])
	check(run.state["status"] == "map" and not run.available_nodes().is_empty(), "the run starts on the Nightmare map")
	var resumed = AdventureRun.new(db, JSON.parse_string(JSON.stringify(run.state)))
	check(resumed.adventure()["source"] == adv["source"], "saved inside the run")
	var gp = SaveSystem.new().new_profile("tnw")
	var stats = Goals.new(db, gp, Progression.new(db, gp)).run_stats({"generated": adv, "status": "won", "stats": {"wins": 5}}, 0)
	check(stats.get("nightmares_won", 0) == 1, "a won weekly Nightmare counts as a Nightmare win")
	completed = true

func test_constellation_trials_fix_level_and_stars():
	var profile = SaveSystem.new().new_profile("ttrial")
	var prog = Progression.new(db, profile)
	var champ = "base:champ_veyra"
	var own = prog.start_bonuses(champ)
	check(not own["powers"].has("base:star_veyra_6"), "a new profile has no stars")
	var full = prog.start_bonuses(champ, {"level": 30, "stars": 6, "bonus_nodes": true})
	check(full["powers"].has("base:star_veyra_6") and full["powers"].has("base:star_veyra_3"), "all six stars: " + str(full["powers"]))
	check(not full["powers"].has("base:star_veyra_1"), "the 3-star power replaces the 1-star one")
	check(full["max_nexus"] > own["max_nexus"], "level and bonus stars add Nexus: %d vs %d" % [full["max_nexus"], own["max_nexus"]])
	var no_bonus = prog.start_bonuses(champ, {"level": 30, "stars": 6, "bonus_nodes": false})
	check(no_bonus["max_nexus"] < full["max_nexus"], "bonus stars only when asked")
	var two = prog.start_bonuses(champ, {"stars": 2})
	check(two["powers"].has("base:star_veyra_1") and not two["powers"].has("base:star_veyra_3"), "two stars: the 1-star power only")
	check(prog.level(champ) == 1 and profile["constellations"].is_empty(), "the profile is not changed")
	var m = Modes.new(db, profile)
	check(m.fixed_progress("base:mode_starfall") == {"level": 30, "stars": 6, "bonus_nodes": true}, "Starfall settings")
	check(m.fixed_progress("base:mode_starless")["stars"] == 0 and m.fixed_progress("base:mode_random").is_empty(), "Starless settings")
	# Starless: no relics even when some are equipped; Starfall uses the stars.
	var ui = runner.make_studio_ui("ttrialui")
	if ui.saves.load_run(ui.PROFILE) != null:
		ui.saves.delete_run(ui.PROFILE)
	ui.clock_override = T0
	ui.profile["adventures"]["won"] = 3
	ui.profile["modes"] = {}
	var relic = ""
	var ids = db.relics.keys()
	ids.sort()
	for id in ids:
		ui.progression.grant_relic(id)
		if ui.progression.equip_relic(champ, 0, id):
			relic = id
			break
	check(relic != "", "a relic is equipped")
	ui.start_mode("base:mode_starless", champ, 4)
	check(ui.run != null and ui.run.state["relics"].is_empty(), "Starless Road: no relics (equipped: %s)" % relic)
	ui.abandon_run()
	ui.start_mode("base:mode_starfall", champ, 4)
	check(ui.run != null and ui.run.state["powers"].has("base:star_veyra_6"), "Starfall Trial: six-star power in the run")
	check(ui.run.state["relics"].has(relic), "Starfall keeps relics")
	ui.abandon_run()
	ui.clock_override = -1
	completed = true

func test_draft_offers_follow_the_champion():
	var m = _modes("tdraft2")
	var built = m.build("base:mode_draft", T0, 6)
	check(built["adventure"]["start"].get("rerolls", 0) == 2, "Draft Road gives 2 rerolls")
	var run = AdventureRun.new(db)
	var champ = "base:champ_orla"
	run.start(built["adventure"], champ, built["seed"], {}, [], "draft", built["opts"])
	var own = {}
	for id in db.deck_list(db.champions[champ]["starter_deck"]) + db.champions[champ].get("support_cards", []):
		own[id] = true
	var region = run.run_regions()
	var with_own = 0
	var with_region = 0
	var picks = 0
	while run.state["status"] == "draft" and picks < 40:
		var opts = run.state["draft"]["options"]
		check(opts.size() == 3 or opts.size() == run._draft_pool().size(), "offer size")
		var ids = {}
		for id in opts:
			ids[id] = true
		check(ids.size() == opts.size(), "no card twice in an offer")
		if opts.any(func(id): return own.has(id)):
			with_own += 1
		if opts.any(func(id): return region.has(run.region_of(id))):
			with_region += 1
		var hint = run.draft_suggest()
		check(hint >= 0 and hint < opts.size(), "a suggestion")
		run.draft_pick(hint)
		picks += 1
	check(with_own >= 18, "most offers hold one of the champion's own cards: %d of %d" % [with_own, picks])
	check(with_region >= 18, "most offers hold a regional card: %d of %d" % [with_region, picks])
	# Rerolls.
	var r2 = AdventureRun.new(db)
	r2.start(built["adventure"], champ, built["seed"], {}, [], "draft", built["opts"])
	var first = r2.state["draft"]["options"].duplicate()
	check(r2.draft_reroll() and r2.state["rerolls"] == 1, "a reroll is spent")
	check(r2.state["draft"]["options"] != first or r2._draft_pool().size() <= 3, "new offer after a reroll")
	check(r2.draft_reroll() and not r2.draft_reroll(), "no rerolls left")
	check(r2.state["draft"]["left"] == 22, "rerolls are not picks")
	# The suggestion prefers the champion's own cards.
	var own_id = ""
	for id in r2._draft_pool():
		if db.champions[champ].get("support_cards", []).has(id):
			own_id = id
			break
	if own_id != "":
		var others = r2._draft_pool().filter(func(id): return not own.has(id) and r2.region_of(id) not in region)
		r2.state["draft"]["options"] = [others[0], own_id, others[1]]
		check(r2.draft_suggest() == 1, "the suggestion takes the champion's own card")
	completed = true

func test_wild_draft_offers_three_champions():
	var ui = runner.make_studio_ui("twild")
	if ui.saves.load_run(ui.PROFILE) != null:
		ui.saves.delete_run(ui.PROFILE)
	ui.clock_override = T0
	ui.profile["adventures"]["won"] = 3
	ui.profile["modes"] = {}
	var offered = ui.mode_champions("base:mode_wild_draft")
	check(offered.size() == 3, "three champions offered: " + str(offered))
	for id in offered:
		check(ui.progression.is_unlocked(id), "only unlocked champions: " + id)
	check(ui.mode_champions("base:mode_wild_draft") == offered, "the offer stays until a run starts")
	check(ui.mode_champions("base:mode_draft").size() > 3, "the normal draft offers every champion")
	var not_offered = ""
	for id in db.champions:
		if not offered.has(id) and ui.progression.is_unlocked(id):
			not_offered = id
			break
	ui.start_mode("base:mode_wild_draft", not_offered, 4)
	check(ui.run == null and ui.message.contains("not offered"), "a champion outside the offer is refused")
	ui.menus.show_adventure_champions("", "base:mode_wild_draft")
	check(ui.screen == "adventure_champions", "the picker shows the offer")
	ui.start_mode("base:mode_wild_draft", offered[1], 4)
	check(ui.run != null and ui.run.state["status"] == "draft" and ui.run.state["rerolls"] >= 3, "wild draft starts in the draft with rerolls")
	var before = ui.render_count
	ui.show_run()
	check(ui.render_count == before + 1, "draft screen with reroll button draws")
	var rr = ui.run.state["rerolls"]
	ui.adventure_ui._on_draft_reroll()
	check(ui.run.state["rerolls"] == rr - 1, "reroll from the screen")
	ui.abandon_run()
	ui.clock_override = -1
	completed = true

func test_modes_screen_shows_every_mode():
	var ui = runner.make_studio_ui("tmodescreen")
	ui.clock_override = T0
	ui.profile["adventures"]["won"] = 5
	ui.profile["modes"] = {}
	var before = ui.render_count
	ui.menus.show_modes()
	check(ui.screen == "modes" and ui.render_count == before + 1, "modes screen draws")
	for id in ui.modes.order():
		check(ui.modes.why_locked(id, T0) == "", "open with 5 wins: " + id)
		check(Modes.KINDS.has(db.modes[id].get("kind", "")), "known kind: " + id)
		var built = ui.modes.build(id, T0, 7)
		var errs = Validator.new(ui.db).validate("adventures", built["adventure"])
		check(errs.is_empty(), "map validates: %s %s" % [id, str(errs)])
	check(ui.modes.order().size() >= 12, "twelve modes")
	ui.clock_override = -1
	completed = true
