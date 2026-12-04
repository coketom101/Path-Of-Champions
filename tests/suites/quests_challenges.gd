extends "res://tests/suite.gd"
# Quests, challenges and achievements (batch 2): the schedule in legend.json, champion achievement templates,
# seeded picks (featured champion, region, adventure), weekday quests, weights, swaps, battle and mode stats,
# profile stats (levels, stars, unlocks, regions, endless floors), claim all, the screens and the battle hook.
const Goals = preload("res://src/progression/goals.gd")
const Progression = preload("res://src/progression/progression.gd")
const SaveSystem = preload("res://src/save/save_system.gd")
const Validator = preload("res://src/content/validator.gd")
const Vocab = preload("res://src/content/vocabulary.gd")
const Rng = preload("res://src/engine/rng.gd")
const DAY = 86400
const T0 = 1796342400   # 2026-12-04 00:00 UTC, a Friday
const ADV = "base:adv_ashen_road"

func _goals(name, wins = 0):
	var profile = SaveSystem.new().new_profile(name)
	profile["adventures"]["won"] = wins
	var prog = Progression.new(db, profile)
	return Goals.new(db, profile, prog)

func _run(champ, won = true, extra = {}):
	var done = []
	for n in db.adventures[ADV]["nodes"]:
		done.append(n["id"])
	var r = {"status": "won" if won else "lost", "adventure": ADV, "champion_id": champ, "completed": done if won else ["a1"],
		"stats": {"wins": 4, "gold_earned": 70}, "supports": [], "relics_found": []}
	r.merge(extra, true)
	return r

func test_schedule_from_legend_json():
	var gq = _goals("qc_sched")
	var sched = gq.schedule()
	check(gq.count_for("daily") == 3 and gq.count_for("weekly") == 3 and gq.count_for("monthly") == 2, "counts from legend.json")
	check(gq.rerolls_for("daily") == 1 and gq.rerolls_for("monthly") == 0, "rerolls from legend.json")
	check(gq.key_for("daily", T0) == Goals.period_key("daily", T0), "midnight reset by default")
	# A 6 AM reset: 05:00 on Friday still belongs to Thursday.
	var six = {"reset_hour": 6}
	check(Goals.period_key("daily", T0 + 5 * 3600, six) == "2026-12-03", "before the reset hour is the day before")
	check(Goals.period_key("daily", T0 + 7 * 3600, six) == "2026-12-04", "after the reset hour is the new day")
	check(Goals.seconds_left("daily", T0 + 5 * 3600, six) == 3600, "one hour to the 6 AM reset")
	# Weeks starting on Sunday: Saturday and Sunday are in different weeks.
	var sun = {"week_start": "sun"}
	check(Goals.period_key("weekly", T0 + DAY, sun) != Goals.period_key("weekly", T0 + 2 * DAY, sun), "Sunday starts a week")
	check(Goals.period_key("weekly", T0 + 2 * DAY, sun) == Goals.period_key("weekly", T0 + 8 * DAY, sun), "through Saturday")
	check(Goals.seconds_left("weekly", T0, sun) == 2 * DAY, "two days from Friday to Sunday")
	check(Goals.period_key("weekly", T0) == Goals.period_key("weekly", T0, {"week_start": "mon"}), "Monday keys unchanged")
	check(Goals.weekday(T0) == "fri" and Goals.weekday(T0 + DAY) == "sat" and Goals.weekday(T0 + 3 * DAY) == "mon", "weekdays")
	check(sched.get("reset_hour", 0) == 0 and sched.get("week_start", "mon") == "mon", "base schedule is midnight, Monday")
	completed = true

func test_champion_achievement_templates():
	var gq = _goals("qc_tpl")
	var all = gq.all_quests()
	var templates = []
	for id in db.quests:
		if db.quests[id].get("each_champion", false):
			templates.append(id)
	check(templates.size() >= 8, "champion templates: %d" % templates.size())
	for id in templates:
		check(not all.has(id), id + " is a template, not an achievement")
	for champ in db.champions:
		var mine = gq.achievements(champ)
		check(mine.size() >= templates.size(), "%s has %d achievements" % [champ, mine.size()])
	# An explicit achievement (same stat, target and champion) replaces the generated one.
	check(all.has("base:q_champ_veyra") and not all.has("base:q_champ_path@base:champ_veyra"), "Veyra keeps her own Path")
	check(all.has("base:q_champ_path@base:champ_tibbet"), "Tibbet gets a generated Path")
	check(all["base:q_champ_path@base:champ_tibbet"]["name"] == "Tibbet Moorwhistle's Path", "name filled: " + all["base:q_champ_path@base:champ_tibbet"]["name"])
	check(all["base:q_champ_lvl10@base:champ_mirela"]["text"] == "Reach level 10 with Mirela.", "short champion names")
	for id in all:
		if all[id].has("pick"):
			continue
		check(not str(all[id].get("name", "")).contains("{") and not str(all[id].get("text", "")).contains("{champion}"), id + " has no leftover placeholders")
	check(Goals.short_name("Grask the Berserker") == "Grask" and Goals.short_name("Veyra, the Red Vow") == "Veyra", "short_name")
	# Counting: a win with Tibbet counts toward Tibbet's achievements only.
	gq.prog.profile["settings"] = {}
	gq.record_run(_run("base:champ_tibbet"), 0, T0)
	check(gq.progress("base:q_champ_win1@base:champ_tibbet") == 1 and gq.progress("base:q_champ_win1@base:champ_veyra") == 0, "per champion")
	check(gq.is_done("base:q_champ_win1@base:champ_tibbet"), "first victory done")
	var account = gq.achievements("account")
	check(account.all(func(id): return all[id].get("champion", "") == ""), "account group has no champion achievements")
	check(gq.achievement_count("") [1] == gq.achievements().size(), "achievement count")
	# The list follows the content: invalidate after a reload.
	gq.invalidate()
	check(gq.all_quests().size() == all.size(), "rebuilds the same list")
	completed = true

func test_state_stat_achievements():
	var gq = _goals("qc_state")
	var champ = "base:champ_veyra"
	check(gq.progress("base:q_champ_lvl10@" + champ) == 1, "level 1 to start")
	gq.prog.record(champ)["xp"] = gq.prog.total_xp_for_level(champ, 12)
	check(gq.is_done("base:q_champ_lvl10@" + champ) and not gq.is_done("base:q_champ_lvl30@" + champ), "level 10 reached, not 30")
	check(gq.progress("base:q_a_level30") == 12, "any champion's best level counts for the account")
	var frag = gq.prog.currency("fragments:" + champ)
	gq.claim("base:q_champ_lvl10@" + champ)
	check(gq.is_claimed("base:q_champ_lvl10@" + champ) and gq.prog.currency("fragments:" + champ) == frag + 10, "champion achievement pays fragments")
	# Stars count only when bought, not from the "all stars" test setting.
	gq.prog.profile["settings"]["all_stars"] = true
	check(gq.progress("base:q_champ_stars3@" + champ) == 0, "free stars don't count")
	var const_id = gq.prog.active_constellation(champ)
	var owned = []
	for n in db.constellations[const_id]["nodes"]:
		if n["kind"] == "star" and int(n.get("star", 0)) <= 3:
			owned.append(n["id"])
	gq.prog.profile["constellations"][const_id] = owned
	check(gq.progress("base:q_champ_stars3@" + champ) == 3 and not gq.is_done("base:q_champ_stars6@" + champ), "three stars bought")
	check(gq.progress("base:q_a_stars12") == 3, "stars add up across champions")
	# Legend level, unlocked champions, regions and endless floors.
	check(gq.progress("base:q_a_legend10") == 1, "legend level 1")
	gq.add_legend_xp(10000)
	check(gq.legend_level() >= 10 and gq.is_done("base:q_a_legend10"), "legend 10 reached")
	var unlocked = gq.state_value({"stat": "champions_unlocked"})
	check(gq.progress("base:q_a_unlock10") == min(10, unlocked) and unlocked >= 1, "unlocked champions: %d" % unlocked)
	for c in ["base:champ_veyra", "base:champ_orla", "base:champ_ysolde"]:
		gq.record_run(_run(c), 0, T0)
	gq.record_run(_run("base:champ_kael"), 0, T0)   # Crimson Reach again
	check(gq.progress("base:q_a_regions5") == 3, "three different regions won: %d" % gq.progress("base:q_a_regions5"))
	gq.profile["modes"] = {"base:mode_endless": {"best": {"floor": 4}}, "base:mode_random": {"best": {"floor": 9}}}
	check(gq.progress("base:q_a_endless3") == 3 and gq.progress("base:q_a_endless10") == 4, "endless floor from the mode record only")
	completed = true

func test_picks_weekdays_weights_and_swaps():
	var gq = _goals("qc_pick", 5)
	gq.refresh(T0)
	var slot = gq.goals()["periods"]["daily"]
	# A featured champion quest picks an unlocked champion from the day's seed.
	slot["quests"] = ["base:q_d_featured", "base:q_d_region", "base:q_d_cards20"]
	slot["picks"] = {}
	var rng = Rng.new(5)
	gq._pick_for("base:q_d_featured", slot["picks"], rng)
	gq._pick_for("base:q_d_region", slot["picks"], rng)
	var champ = slot["picks"]["base:q_d_featured"]
	var region = slot["picks"]["base:q_d_region"]
	check(db.champions.has(champ) and gq.prog.is_unlocked(champ), "picked an unlocked champion: " + champ)
	var q = gq.quest("base:q_d_featured")
	check(q["champion"] == champ and q["name"].contains(Goals.short_name(db.champions[champ]["name"])) and not q.has("pick"), "quest filled: " + q["name"])
	check(gq.quest("base:q_d_region")["text"].contains(region), "region filled")
	var other = ""
	for c in db.champions:
		if c != champ and db.champions[c].get("region", "") != region and gq.prog.is_unlocked(c):
			other = c
			break
	gq.record_run(_run(other), 0, T0 + 100)
	check(gq.progress("base:q_d_featured") == 0 and gq.progress("base:q_d_region") == 0, "another champion doesn't count")
	gq.record_run(_run(champ), 0, T0 + 200)
	check(gq.is_done("base:q_d_featured"), "the featured champion counts")
	check(gq.progress("base:q_d_region") == (3 if db.champions[champ]["region"] == region else 0), "region counts by the champion's region")
	var frag = gq.prog.currency("fragments:" + champ)
	gq.claim("base:q_d_featured")
	check(gq.prog.currency("fragments:" + champ) == frag + 5, "picked champion gets the fragments")
	# The picks are the same on another profile with the same champions.
	var a = _goals("qc_same_a", 5)
	var b = _goals("qc_same_b", 5)
	a.refresh(T0 + 3 * DAY)
	b.refresh(T0 + 3 * DAY)
	check(a.goals()["periods"] == b.goals()["periods"], "same day, same quests and picks")
	# Weekend quests only come up on Saturday and Sunday.
	check(not gq.pool("daily", T0).has("base:q_d_weekend") and gq.pool("daily", T0 + DAY).has("base:q_d_weekend"), "weekend quest on Saturday")
	check(gq.pool("daily").has("base:q_d_weekend"), "pool without a date lists every quest")
	# Mode quests need the mode unlocked.
	check(not _goals("qc_new").pool("daily", T0).has("base:q_d_daily_road") and gq.pool("daily", T0).has("base:q_d_daily_road"), "mode quest after the unlock")
	# Weights: a quest of weight 5 comes up far more often than one of weight 1.
	var all = {"x": {"weight": 5}, "y": {}}
	var xs = 0
	for i in range(200):
		if Goals.weighted_draw(["x", "y"], 1, Rng.new(i + 1), all)[0] == "x":
			xs += 1
	check(xs > 130 and xs < 195, "weighted draws: %d of 200" % xs)
	check(Goals.weighted_draw(["x", "y"], 5, Rng.new(1), all).size() == 2, "no repeats")
	# Swaps: one per day, only for unfinished quests, the same swap on every machine.
	var s = _goals("qc_swap", 5)
	s.refresh(T0)
	var first = s.active("daily")[0]
	check(s.rerolls_left("daily") == 1 and s.can_reroll(first, T0), "one swap a day")
	var t = _goals("qc_swap2", 5)
	t.refresh(T0)
	var new_id = s.reroll(first, T0)
	check(new_id != "" and new_id != first and s.active("daily")[0] == new_id and not s.active("daily").has(first), "swapped: " + new_id)
	check(t.reroll(first, T0) == new_id, "the same swap on another profile")
	check(s.rerolls_left("daily") == 0 and not s.can_reroll(new_id, T0) and s.reroll(new_id, T0) == "", "no swaps left")
	s.refresh(T0 + DAY)
	check(s.rerolls_left("daily") == 1, "swaps come back the next day")
	var done_id = s.active("daily")[0]
	s.goals()["periods"]["daily"]["progress"][done_id] = 1000000
	check(s.is_done(done_id) and not s.can_reroll(done_id, T0 + DAY), "a finished quest can't be swapped")
	completed = true

func test_battle_mode_and_event_stats():
	var gq = _goals("qc_battle", 5)
	gq.refresh(T0)
	gq.goals()["periods"]["daily"]["quests"] = ["base:q_d_cards20", "base:q_d_single", "base:q_d_daily_road"]
	var counters = {"cards_played": 12, "spells_cast": 4, "champion_levelups": 1, "nexus_strikes": 3, "enemies_died": 5, "blocks": 2, "cards_played_round": 2}
	var done = gq.record_battle(counters, true, "", "", "", T0 + 10)
	var life = gq.goals()["lifetime"]
	check(life["cards_played"] == 12 and life["units_destroyed"] == 5 and life["blocks"] == 2 and life["single_battles_won"] == 1, "battle counters: " + str(life))
	check(done.has("base:q_d_single") and gq.progress("base:q_d_cards20") == 12, "single battle quest done, cards counted")
	gq.record_battle(counters, true, "base:champ_veyra", ADV, "", T0 + 20)
	check(life["single_battles_won"] == 1 and life["cards_played@base:champ_veyra"] == 12, "adventure battles aren't single battles")
	check(gq.is_done("base:q_d_cards20"), "cards add up over battles")
	gq.record_battle(counters, false, "", "", "", T0 + 30)
	check(life["single_battles_won"] == 1 and life["cards_played"] == 36, "a loss still counts the cards")
	# Mode runs.
	var out = gq.record_run(_run("base:champ_veyra", true, {"mode_id": "base:mode_daily"}), 0, T0 + 40)
	check(life.get("modes_won@mode:base:mode_daily", 0) == 1 and life.get("modes_won", 0) == 1, "mode win counted")
	check(out["quests_done"].has("base:q_d_daily_road") and out["quests_done"].has("base:q_a_modes1"), "mode quest and achievement: " + str(out["quests_done"]))
	check(gq.progress("base:q_a_daily7") == 1 and gq.progress("base:q_a_bossrush1") == 0, "mode achievements by mode")
	# Tournaments and other events.
	var ev = gq.record_event({"tournaments_won": 1}, T0 + 50)
	check(ev.has("base:q_a_tourney1") and gq.progress("base:q_a_tourney5") == 1, "tournament win")
	# Claim all pays everything ready at once.
	var ready = gq.claimable()
	var xp = gq.goals()["legend_xp"]
	var res = gq.claim_all()
	check(res["claimed"] == ready and ready.size() >= 4 and gq.claimable_count() == 0, "claim all: %d" % ready.size())
	check(gq.goals()["legend_xp"] > xp, "legend XP from claims")
	completed = true

func test_validation_of_new_fields():
	var v = Validator.new(db)
	for id in db.quests:
		check(v.validate("quests", db.quests[id]).is_empty(), id + " validates: " + str(v.validate("quests", db.quests[id])))
	var bad = [
		{"id": "x:a", "name": "A", "text": "t", "period": "daily", "stat": "champion_level", "target": 5, "reward": {}},
		{"id": "x:b", "name": "B", "text": "t", "period": "daily", "stat": "battles_won", "target": 5, "reward": {}, "each_champion": true},
		{"id": "x:c", "name": "C", "text": "t", "period": "achievement", "stat": "battles_won", "target": 5, "reward": {}, "pick": "champion"},
		{"id": "x:d", "name": "D", "text": "t", "period": "daily", "stat": "battles_won", "target": 5, "reward": {}, "pick": "colour"},
		{"id": "x:e", "name": "E", "text": "t", "period": "weekly", "stat": "battles_won", "target": 5, "reward": {}, "weekdays": ["sat"]},
		{"id": "x:f", "name": "F", "text": "t", "period": "daily", "stat": "battles_won", "target": 5, "reward": {}, "weekdays": ["someday"]},
		{"id": "x:g", "name": "G", "text": "t", "period": "daily", "stat": "battles_won", "target": 5, "reward": {}, "weight": 0},
		{"id": "x:h", "name": "H", "text": "t", "period": "daily", "stat": "modes_won", "target": 5, "reward": {}, "mode": "base:mode_nope"},
		{"id": "x:i", "name": "I", "text": "t", "period": "daily", "stat": "battles_won", "target": 5, "reward": {}, "region": "Frostmere", "champion": "base:champ_veyra"},
		{"id": "x:j", "name": "J", "text": "t", "period": "daily", "stat": "battles_won", "target": 5, "reward": {}, "pick": "champion", "champion": "base:champ_veyra"},
	]
	for q in bad:
		check(not v.validate("quests", q).is_empty(), q["id"] + " refused")
	var good = {"id": "x:k", "name": "{region} Day", "text": "Win 2 battles with a {region} champion.", "period": "daily", "stat": "battles_won",
		"target": 2, "reward": {"gemstones": 5}, "pick": "region", "weight": 3, "weekdays": ["sat", "sun"]}
	check(v.validate("quests", good).is_empty(), "a full daily quest validates: " + str(v.validate("quests", good)))
	check(Vocab.STATE_GOAL_STATS == Goals.STATE_STATS, "vocabulary matches Goals")
	for stat in Goals.BATTLE_STATS:
		check(Vocab.GOAL_STATS.has(stat), stat + " in the vocabulary")
	completed = true

# Every currency can be earned offline from some reward table (adventures, legend levels, quests or achievements).
func test_every_currency_is_earnable():
	var sources = {}
	for eid in db.economy:
		var e = db.economy[eid]
		var tables = [e.get("per_battle_win", {})]
		for t in [e.get("default_rewards", {})] + e.get("adventure_rewards", {}).values():
			tables += t.values()
		for t in tables:
			for k in t:
				sources[k] = true
	for lv in db.legend.values():
		for r in lv.get("rewards", []):
			for k in r.get("reward", {}):
				sources[k] = true
	for id in db.quests:
		for k in db.quests[id].get("reward", {}):
			sources[k] = true
	for c in Vocab.CURRENCIES:
		check(sources.has(c), c + " can be earned")
	completed = true

func test_quests_screen_tabs_swaps_and_battle_hook():
	var ui = load("res://src/ui/main.gd").new()
	ui.save_root = "user://test_quests_ui"
	ui._ready()
	ui.profile["goals"] = {}
	ui.profile["adventures"]["won"] = 3
	ui.goals = Goals.new(ui.db, ui.profile, ui.progression)
	ui.clock_override = T0
	ui.menus.show_quests()
	check(ui.screen == "quests", "quests screen draws")
	ui.menus._on_achievement_group("champions")
	check(ui.screen == "quests" and ui.menus.achievement_champion != "", "champion tab picks a champion: " + ui.menus.achievement_champion)
	ui.menus._on_achievement_champion("base:champ_orla")
	check(ui.menus.achievement_champion == "base:champ_orla", "champion picked")
	var first = ui.goals.active("daily")[0]
	ui.menus._on_reroll(first)
	check(not ui.goals.active("daily").has(first) and ui.message.begins_with("Swapped"), "swap from the screen")
	ui.goals.record_event({"tournaments_won": 1}, T0)
	ui.menus._on_claim_all()
	check(ui.goals.is_claimed("base:q_a_tourney1") and ui.message.begins_with("Claimed"), "claim all from the screen: " + ui.message)
	ui.menus.show_champions("base:champ_veyra")
	ui.menus._show_champion_achievements("base:champ_veyra")
	check(ui.screen == "quests" and ui.menus.achievement_group == "champions" and ui.menus.achievement_champion == "base:champ_veyra", "champion page opens their achievements")
	ui.menus._on_achievement_group("account")
	ui.menus._on_quest_filter("all")
	check(ui.screen == "quests", "account tab")
	# A finished battle against the AI counts its cards and the single-battle win.
	ui.start_game("base:enc_hours", 7)
	ui.game.players[0]["counters"]["cards_played"] = 6
	ui.game.phase = "over"
	ui.game.winner = 0
	ui._advance()
	var life = ui.goals.goals()["lifetime"]
	check(life.get("cards_played", 0) == 6 and life.get("single_battles_won", 0) == 1, "battle hook: " + str(life))
	var reloaded = ui.saves.load_profile(ui.PROFILE)
	check(reloaded["goals"]["lifetime"].get("cards_played", 0) == 6, "saved on the profile")
	ui.clock_override = -1
	ui.free()
	completed = true
