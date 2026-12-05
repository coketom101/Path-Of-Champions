extends "res://tests/suite.gd"
# Run recaps and run history, cosmetics (card backs, board themes, Nexus styles), Take back and battle speed.
const SaveSystem = preload("res://src/save/save_system.gd")
const RunRecap = preload("res://src/progression/run_recap.gd")
const RunHistory = preload("res://src/progression/run_history.gd")
const Cosmetics = preload("res://src/progression/cosmetics.gd")
const Goals = preload("res://src/progression/goals.gd")
const Progression = preload("res://src/progression/progression.gd")
const UndoGuard = preload("res://src/ui/undo_guard.gd")
const SettingsModel = preload("res://src/ui/settings_model.gd")
const BattleFx = preload("res://src/ui/battle_fx.gd")
const CardWidget = preload("res://src/ui/card_widget.gd")

# Plays a free battle to its end with bots on both sides.
func _finished_ui(seed_value):
	var ui = make_ui(seed_value)
	ui._on_confirm_mulligan()
	var bot = AIPlayer.new("midrange")
	var steps = 0
	while ui.game.phase != "over" and steps < 1500:
		steps += 1
		ui._do(bot.choose(ui.game, 0))
	return ui

# Drives an adventure to its end through the UI (bot moves, first choices), like the whole-adventure test.
func _play_run(ui, max_steps = 4000):
	var bot = AIPlayer.new("midrange")
	var guard = 0
	while not ui.run.is_over() and guard < max_steps:
		guard += 1
		var s = ui.run.state["status"]
		if ui.screen == "combat":
			if ui.game.phase == "over":
				ui._on_battle_done()
			else:
				ui._do(bot.choose(ui.game, 0))
		elif s == "map":
			ui.adventure_ui._on_node(ui.run.available_nodes()[0])
		elif s == "reward":
			ui.adventure_ui._on_reward(0)
		elif s in ["shop", "removal", "trader"]:
			ui.adventure_ui._on_leave()
		elif s == "healer":
			ui.adventure_ui._on_heal()
		elif s == "event":
			ui.adventure_ui._on_pick(0)
		elif s == "defeated":
			ui.adventure_ui._on_revive()
		else:
			break

# ---------- run recaps ----------
func test_battle_summary_reads_the_finished_battle():
	var ui = _finished_ui(41)
	check(ui.game.phase == "over", "the battle finished")
	var b = RunRecap.battle_summary(ui.game, 0, "Test Fight", "boss")
	check(b["name"] == "Test Fight" and b["type"] == "boss" and b["won"] == (ui.game.winner == 0), "name, type and result")
	check(b["dealt"] == int(ui.game.players[1].get("nexus_lost", 0)) and b["taken"] == int(ui.game.players[0].get("nexus_lost", 0)), "damage both ways")
	check(b["rounds"] == ui.game.round_num and b["cards"] == int(ui.game.players[0]["counters"].get("cards_played", 0)), "rounds and cards")
	var sum = 0
	for id in b["plays"]:
		sum += int(b["plays"][id])
		check(not str(id).contains("@") and not str(id).contains("~"), "plays are counted by base id: " + str(id))
	check(sum == b["cards"], "every card play is counted by card (%d of %d)" % [sum, b["cards"]])
	check(b["best_hit"] <= b["dealt"] and (b["dealt"] == 0 or b["best_hit"] > 0), "the biggest hit is one of the hits")
	check(JSON.parse_string(JSON.stringify(b)) != null, "the summary is JSON-safe")
	ui.free()
	completed = true

func test_totals_and_highlights():
	var state = {"powers": [], "stats": {"flawless": 2}}
	RunRecap.add_battle(state, {"name": "Ambush", "type": "normal", "won": true, "rounds": 5, "dealt": 20, "taken": 4, "best_hit": 7,
		"cards": 9, "spells": 2, "levelups": 1, "kills": 6, "strikes": 3, "plays": {"base:spark": 3, "base:recruit": 2}})
	RunRecap.add_battle(state, {"name": "Warlord", "type": "boss", "won": true, "rounds": 8, "dealt": 30, "taken": 9, "best_hit": 12,
		"cards": 14, "spells": 5, "levelups": 1, "kills": 7, "strikes": 4, "plays": {"base:spark": 1, "base:recruit": 4}})
	RunRecap.add_battle(state, {"name": "Rival", "type": "elite", "won": false, "rounds": 3, "dealt": 2, "taken": 20, "best_hit": 2,
		"cards": 4, "spells": 0, "levelups": 0, "kills": 1, "strikes": 1, "plays": {}})
	var t = RunRecap.totals(state)
	check(t["battles"] == 3 and t["won"] == 2 and t["dealt"] == 52 and t["taken"] == 33, "battles and damage add up")
	check(t["best_hit"] == 12 and t["top_card"] == "base:recruit" and t["top_count"] == 6, "best hit and the most-played card")
	var h = RunRecap.highlights(state, db)
	var titles = h.map(func(x): return x["title"])
	check(titles.size() <= RunRecap.MAX_HIGHLIGHTS and titles[0] == "BIGGEST HIT", "the biggest hit leads: %s" % str(titles))
	check(h[0]["text"].contains("12") and h[0]["text"].contains("Warlord"), "it names the hit and the battle")
	check(titles.has("BOSS DOWN") and titles.has("FASTEST WIN") and titles.has("STAR CARD"), "boss, fastest win and star card")
	var star = h.filter(func(x): return x["title"] == "STAR CARD")[0]
	check(star["text"].contains(str(db.cards["base:recruit"]["name"])), "the star card is shown by name")
	check(RunRecap.highlights({"powers": []}, db).is_empty(), "no battles, no highlights")
	# very long runs keep the newest battles only
	var long = {}
	for i in range(RunRecap.MAX_BATTLES + 5):
		RunRecap.add_battle(long, {"name": "B%d" % i, "won": true, "rounds": 1})
	check(RunRecap.battles(long).size() == RunRecap.MAX_BATTLES and RunRecap.battles(long)[-1]["name"] == "B%d" % (RunRecap.MAX_BATTLES + 4), "capped, newest kept")
	completed = true

func test_powers_picked_and_history_entry():
	var pids = db.powers.keys().filter(func(id): return db.powers[id].get("rarity", "") != "").slice(0, 3)
	var state = {"status": "won", "adventure": "base:adv_ashen_road", "champion_id": "base:champ_veyra", "champion": "base:veyra",
		"powers": pids, "relics": ["base:relic_whetstone"], "relics_found": ["base:relic_whetstone"], "stats": {"wins": 4}, "heat": 2}
	RunRecap.add_battle(state, {"name": "Ambush", "type": "normal", "won": true, "rounds": 5, "dealt": 20, "taken": 0, "best_hit": 6, "plays": {}})
	var picked = RunRecap.powers_picked(state, db)
	check(picked.size() == 3 and picked[0]["name"] == db.powers[pids[0]]["name"] and picked[0]["rarity"] != "", "powers by name and rarity")
	var e = RunRecap.history_entry(state, db, 1000)
	check(e["status"] == "won" and e["adventure_name"] == db.adventures["base:adv_ashen_road"]["name"], "status and adventure name")
	check(e["champion_name"] == db.champions["base:champ_veyra"]["name"] and db.cards.has(e["champion_card"]), "champion name and card")
	check(e["relics"] == ["base:relic_whetstone"], "relics listed once")
	check(e["battles"].size() == 1 and not e["battles"][0].has("plays"), "battles kept compact")
	check(e["heat"] == 2 and e["totals"]["dealt"] == 20 and not e["highlights"].is_empty(), "heat, totals and highlights")
	check(RunRecap.history_entry(state, db, 1000, "abandoned")["status"] == "abandoned", "status can be given")
	completed = true

func test_run_history_store():
	var saves = SaveSystem.new("user://test_run_history")
	var h = RunHistory.new(saves, "t")
	h.clear()
	for i in range(RunHistory.MAX_RUNS + 4):
		h.add({"time": i, "status": ["won", "lost", "abandoned"][i % 3], "champion": "base:champ_veyra" if i % 2 == 0 else "base:champ_orla",
			"champion_name": "Veyra" if i % 2 == 0 else "Orla", "stats": {"wins": 2}, "totals": {"dealt": 10, "best_hit": i}})
	check(h.runs.size() == RunHistory.MAX_RUNS and int(h.runs[0]["time"]) == RunHistory.MAX_RUNS + 3, "newest first, capped")
	var again = RunHistory.new(saves, "t")
	check(again.runs.size() == RunHistory.MAX_RUNS and int(again.runs[0]["time"]) == RunHistory.MAX_RUNS + 3, "saved and loaded")
	check(again.filtered("base:champ_orla").all(func(r): return r["champion"] == "base:champ_orla"), "filter by champion")
	check(again.filtered("", "won").all(func(r): return r["status"] == "won"), "filter by result")
	var st = RunHistory.stats(again.runs)
	check(st["runs"] == RunHistory.MAX_RUNS and st["won"] + st["lost"] + st["abandoned"] == st["runs"], "totals by result")
	check(st["best_hit"] == RunHistory.MAX_RUNS + 3 and st["battles_won"] == 2 * RunHistory.MAX_RUNS, "best hit and battles")
	check(again.champions_seen().size() == 2 and again.champions_seen()[0][1] == "Orla", "champions seen, by name")
	again.clear()
	check(RunHistory.new(saves, "t").runs.is_empty(), "cleared")
	completed = true

func test_a_finished_run_is_recapped_and_listed():
	SaveSystem.new("user://test_adv_profiles").delete_run("default")
	var ui = runner.make_adventure_ui()
	ui.run_history.clear()
	ui.start_adventure("base:adv_ashen_road", "base:champ_veyra", 517)
	_play_run(ui)
	check(ui.run.is_over(), "the run finished")
	var battles = RunRecap.battles(ui.run.state)
	check(battles.size() >= 1, "every battle was summed up (%d)" % battles.size())
	check(battles.filter(func(b): return b["won"]).size() == int(ui.run.state["stats"]["wins"]), "won battles match the run's wins")
	check(ui.run.state.get("applied", false), "the results screen applied the run")
	check(ui.run_history.runs.size() == 1 and ui.run_history.runs[0]["status"] == ui.run.state["status"], "the run is in the history once")
	ui._apply_run_result()
	check(ui.run_history.runs.size() == 1, "applying again does not add it twice")
	# results screen: recap tiles, best plays and powers
	ui.show_run()
	check(ui.screen_root.find_child("StatTile_Nexus_damage_dealt", true, false) != null, "damage dealt tile")
	if not RunRecap.highlights(ui.run.state, ui.db).is_empty():
		check(ui.screen_root.find_child("ResultsHighlights", true, false) != null, "best plays panel")
	if not ui.run.state["powers"].is_empty():
		check(ui.screen_root.find_child("ResultsPowers", true, false) != null, "powers picked panel")
	ui.end_run()
	# Battles > Runs lists it and opens its recap
	ui.menus.battles_tab = "runs"
	ui.menus.show_battles()
	var rs = ui.menus.run_history_screen
	check(rs != null and rs.shown.size() == 1, "Battles > Runs lists the run")
	rs.toggle(int(rs.shown[0]["time"]))
	var labels = ui.screen_root.find_children("*", "Label", true, false).map(func(l): return l.text)
	check(labels.has("BATTLES"), "the open recap lists the battles")
	ui.free()
	completed = true

func test_abandoned_run_goes_in_the_history():
	SaveSystem.new("user://test_adv_profiles").delete_run("default")
	var ui = runner.make_adventure_ui()
	ui.run_history.clear()
	ui.start_adventure("base:adv_ashen_road", "base:champ_veyra", 518)
	ui.abandon_run()
	check(ui.run_history.runs.is_empty(), "a run with no battle is not listed")
	ui.start_adventure("base:adv_ashen_road", "base:champ_veyra", 519)
	RunRecap.add_battle(ui.run.state, {"name": "Ambush", "type": "normal", "won": true, "rounds": 4, "dealt": 12, "taken": 3, "best_hit": 5, "plays": {}})
	ui.save_run()
	ui.abandon_run()
	check(ui.run_history.runs.size() == 1 and ui.run_history.runs[0]["status"] == "abandoned", "an abandoned run is listed as abandoned")
	ui.free()
	completed = true

# ---------- cosmetics ----------
func _goals_for(profile):
	return Goals.new(db, profile, Progression.new(db, profile))

func test_cosmetics_list_is_valid():
	var list = Cosmetics.load_list()
	check(list.size() >= 18, "the cosmetics list loads (%d)" % list.size())
	var profile = SaveSystem.new("user://unused").new_profile("t")
	var book = _goals_for(profile)
	var problems = Cosmetics.check(list, book.all_quests())
	check(problems.is_empty(), "no problems: %s" % str(problems))
	for slot in Cosmetics.SLOTS:
		check(list.filter(func(e): return e["slot"] == slot).size() >= 6, "at least six %s" % slot)
	check(not Cosmetics.check([{"id": "x", "slot": "hat", "look": {}, "unlock": {}}]).is_empty(), "bad entries are reported")
	completed = true

func test_cosmetics_unlock_equip_and_look():
	var profile = SaveSystem.new("user://unused").new_profile("t")
	var book = _goals_for(profile)
	var cos = Cosmetics.new(profile, book)
	check(cos.equipped("card_back") == "back_starlit" and cos.equipped("board") == "board_night" and cos.equipped("nexus") == "nexus_gold", "defaults worn")
	check(not cos.is_owned("back_ember") and not cos.equip("back_ember"), "a locked back can't be worn")
	check(cos.unlock_text("back_ember").begins_with("Achievement:"), "the unlock is explained")
	check(cos.unseen().is_empty(), "nothing new yet")
	# win an adventure: First Steps is done (claimed or not), so Ember Crest is yours
	var fake = {"status": "won", "adventure": "base:adv_ashen_road", "champion_id": "base:champ_veyra", "completed": [],
		"stats": {"wins": 3, "gold_earned": 10}, "supports": [], "relics_found": []}
	book.record_run(fake, 0, 1796342400)
	check(book.is_done("base:q_a_first"), "First Steps is done")
	check(cos.is_owned("back_ember") and cos.unseen() == ["back_ember"], "Ember Crest unlocked and new")
	check(cos.equip("back_ember") and cos.equipped("card_back") == "back_ember", "and worn")
	check(cos.look("card_back")["sigil"] == "sun", "its look")
	cos.mark_seen()
	check(cos.unseen().is_empty(), "seen once the screen opened")
	# a hand-edited save that wears a locked cosmetic falls back to the default
	profile["cosmetics"]["equipped"]["nexus"] = "nexus_void"
	check(cos.equipped("nexus") == "nexus_gold", "locked or unknown worn items fall back")
	profile["cosmetics"]["equipped"]["board"] = "nope"
	check(cos.equipped("board") == "board_night", "unknown ids fall back")
	# legend level unlocks
	var c2 = Cosmetics.new(profile, book, [{"id": "a", "slot": "nexus", "unlock": {"legend_level": 2}, "look": {"tint": "#fff"}},
		{"id": "b", "slot": "nexus", "unlock": {"default": true}, "look": {"tint": "#000"}}])
	check(c2.is_owned("a") == (book.legend_level() >= 2), "legend level unlocks")
	completed = true

func test_cosmetics_show_in_battle_and_on_their_screen():
	var ui = make_ui(77)
	ui.profile["goals"]["achievements"] = ["base:q_a_first", "base:q_a_ten", "base:q_a_strikes250"]
	ui.goals = Goals.new(ui.db, ui.profile, ui.progression)
	check(ui.equip_cosmetic("back_ember") and ui.equip_cosmetic("board_ember") and ui.equip_cosmetic("nexus_ember"), "three cosmetics worn")
	check(not ui.equip_cosmetic("back_eye"), "a locked one is refused")
	check(CardWidget.back_style.get("sigil", "") == "sun", "card backs use the worn back")
	ui.start_game("base:enc_hours", 77)
	ui._refresh()
	check(ui.nexus_widgets[ui.ME] != null and ui.nexus_widgets[ui.ME].shape == "sun", "your Nexus uses the worn style")
	check(ui.nexus_widgets[ui.FOE].shape == "planet", "the enemy Nexus keeps its own look")
	check(ui.board_look().get("line", "") == "#ffc890", "the board theme is worn")
	# the Cosmetics screen: every cosmetic with Wear, worn ones marked
	ui.menus.show_cosmetics()
	var cs = ui.menus.cosmetics_screen
	check(ui.screen == "cosmetics" and cs.tiles.size() == ui.cosmetics().order.size(), "a tile per cosmetic")
	check(cs.tiles["back_ember"].disabled and cs.tiles["back_ember"].text == "Wearing", "the worn back is marked")
	check(cs.tiles["back_eye"].text == "Locked" and cs.tiles["back_eye"].disabled, "locked ones can't be worn")
	cs.wear("back_starlit")
	check(ui.cosmetics().equipped("card_back") == "back_starlit" and CardWidget.back_style.get("sigil", "") == "star", "Wear switches the back")
	ui.menus.show_quests()
	check(ui.screen_root.find_child("CosmeticsButton", true, false) != null, "Quests links to Cosmetics")
	# hotseat battles keep the classic table
	ui.equip_cosmetic("back_starlit")
	ui.free()
	completed = true

# ---------- take back ----------
func test_take_back_rules():
	var g = make_game()
	for side in range(2):
		g.apply({"type": "mulligan", "player": side, "indices": []})
	check(UndoGuard.safe_index(g, {}, 0) == -1, "nothing marked, nothing to take back")
	# (the history is edited by hand below to stand for moves; only the guard's reading of it is tested here)
	# a move that consumed the random stream can't be taken back
	var m2 = UndoGuard.mark(g, 0)
	g.history.append({"type": "play", "player": 0, "index": 0})
	check(UndoGuard.safe_index(g, m2, 0) == m2["size"], "a quiet own move")
	g.rng.next_int(10)
	check(UndoGuard.safe_index(g, m2, 0) == -1, "a random result came out: no take back")
	# a draw changes the deck
	var m3 = UndoGuard.mark(g, 0)
	g.history.append({"type": "play", "player": 0, "index": 0})
	g.players[0]["hand"].append(g.players[0]["deck"].pop_back())
	check(UndoGuard.safe_index(g, m3, 0) == -1, "a draw: no take back")
	# an enemy answer ends it, passes don't
	var m4 = UndoGuard.mark(g, 0)
	g.history.append({"type": "play", "player": 0, "index": 0})
	g.history.append({"type": "pass", "player": 1})
	check(UndoGuard.safe_index(g, m4, 0) == m4["size"], "an enemy pass keeps it")
	g.history.append({"type": "play", "player": 1, "index": 0})
	check(UndoGuard.safe_index(g, m4, 0) == -1, "an enemy play ends it")
	var m5 = UndoGuard.mark(g, 0)
	g.history.append({"type": "mulligan", "player": 0, "indices": []})
	check(UndoGuard.safe_index(g, m5, 0) == -1, "a mulligan can't be taken back")
	var m6 = UndoGuard.mark(g, 0)
	g.history.append({"type": "play", "player": 1, "index": 0})
	check(UndoGuard.safe_index(g, m6, 0) == -1, "an enemy move is not yours")
	completed = true

func test_take_back_in_an_adventure_battle():
	SaveSystem.new("user://test_adv_profiles").delete_run("default")
	var ui = runner.make_adventure_ui()
	ui.profile["settings"].erase("undo_in_runs")
	ui.profile["settings"].erase("take_back")
	ui.start_adventure("base:adv_ashen_road", "base:champ_veyra", 521)
	ui.adventure_ui._on_node("boon0")
	ui.adventure_ui._on_reward(0)
	ui.adventure_ui._on_node("a1")
	check(ui.screen == "combat" and ui.take_back_mode() and ui.take_back_on(), "adventure battles use Take back by default")
	ui._on_confirm_mulligan()
	check(not ui.undo_allowed(), "the mulligan can't be taken back")
	var bot = AIPlayer.new("midrange")
	var allowed = 0
	var refused = 0
	var steps = 0
	while ui.game.phase != "over" and steps < 400:
		steps += 1
		ui._do(bot.choose(ui.game, 0))
		var i = UndoGuard.safe_index(ui.game, ui.undo_mark, 0)
		check(ui.undo_allowed() == (i >= 0), "the button follows the guard")
		if i < 0:
			refused += 1
			continue
		allowed += 1
		var before = ui.game.history.slice(0, i)
		var redo_action = ui.game.history[i]
		var state_before = JSON.stringify(ui.game.players[1]["hand"])
		ui.undo()
		check(JSON.stringify(ui.game.history) == JSON.stringify(before), "the move and the passes after it are gone")
		check(JSON.stringify(ui.game.players[1]["hand"]) == state_before, "the enemy hand is as it was")
		check(not ui.undo_allowed(), "only one step")
		check(ui.redo_stack.size() == 1 and JSON.stringify(ui.redo_stack[0]) == JSON.stringify(redo_action), "Redo holds the move")
		ui.redo()
		check(ui.game.history.size() > i, "Redo plays it again")
		if allowed >= 5:
			break
	check(allowed >= 1 and refused >= 1, "some moves could be taken back, some not (%d / %d)" % [allowed, refused])
	# turning it off hides it; full undo still works when chosen
	ui.profile["settings"]["take_back"] = false
	check(not ui.undo_allowed(), "Take back off")
	ui.profile["settings"]["undo_in_runs"] = true
	check(not ui.take_back_mode(), "full undo replaces Take back")
	ui.profile["settings"].erase("undo_in_runs")
	ui.profile["settings"].erase("take_back")
	ui.show_menu()
	ui.free()
	completed = true

# ---------- battle speed ----------
func test_battle_speed():
	var ui = make_ui(88)
	var st = ui.profile["settings"]
	st.erase("battle_speed")
	ui.apply_settings()
	var base_fx = BattleFx.speed
	var base_delay = ui.playback_delay()
	check(SettingsModel.value(st, "battle_speed") == "1x" and is_equal_approx(ui.battle_speed(), 1.0), "1x by default")
	ui.cycle_battle_speed()
	check(SettingsModel.value(st, "battle_speed") == "2x", "the button goes to 2x")
	check(is_equal_approx(BattleFx.speed, base_fx * 2.0) and is_equal_approx(ui.playback_delay(), base_delay / 2.0), "animations twice as fast, enemy pauses halved")
	ui.cycle_battle_speed()
	check(is_equal_approx(BattleFx.speed, base_fx * 3.0), "3x")
	ui.cycle_battle_speed()
	check(SettingsModel.value(st, "battle_speed") == "1x" and is_equal_approx(BattleFx.speed, base_fx), "and back to 1x")
	check(ui.screen_root.find_child("BattleSpeed", true, false) != null, "the speed button is on the battle bar")
	# reduced motion still decides what plays: speed changes only how fast
	st["reduced_motion"] = true
	st["battle_speed"] = "3x"
	ui.apply_settings()
	check(ui.effects_level() == "reduced", "Reduce motion still applies at 3x")
	st.erase("reduced_motion")
	st.erase("battle_speed")
	ui.apply_settings()
	ui.free()
	completed = true
