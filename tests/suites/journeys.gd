extends "res://tests/suite.gd"
# First-win rewards, comeback boons and Champion Journeys (progression.gd, journeys.gd, adventure_run.offer_comeback).
const AdventureRun = preload("res://src/adventure/adventure_run.gd")
const Progression = preload("res://src/progression/progression.gd")
const Journeys = preload("res://src/progression/journeys.gd")
const SaveSystem = preload("res://src/save/save_system.gd")

const CHAMP = "base:champ_veyra"

func _profile():
	return SaveSystem.new().new_profile("t")

func _prog():
	return Progression.new(db, _profile())

func _finished(adv_id, won, wins = 3, journey = null):
	var s = {"adventure": adv_id, "champion_id": CHAMP, "status": "won" if won else "lost", "xp": 0, "relics_found": [],
		"stats": {"wins": wins}}
	if journey != null:
		s["journey"] = journey
	return s

func test_first_win_pays_once_per_champion_and_adventure():
	var prog = _prog()
	var eco = prog.economy()
	check(eco.has("first_win"), "the reward profile has a first_win block")
	var r = prog.apply_run(_finished("base:adv_frostmere", true))
	var diff = int(db.adventures["base:adv_frostmere"]["difficulty"])
	var want = int(eco["first_win"]["rewards"].get("gemstones", 0)) + diff * int(eco["first_win"]["per_difficulty"].get("gemstones", 0))
	check(r.has("first_win") and int(r["first_win"].get("gemstones", 0)) == want, "the first win pays its bonus: %s" % r.get("first_win"))
	var again = prog.apply_run(_finished("base:adv_frostmere", true))
	check(not again.has("first_win"), "only the first time")
	var lost = _prog().apply_run(_finished("base:adv_frostmere", false))
	check(not lost.has("first_win"), "a loss pays no first-win bonus")
	var gen = _finished("base:adv_frostmere", true)
	gen["generated"] = {"id": "gen:x"}
	check(not _prog().apply_run(gen).has("first_win"), "random maps and modes pay none")
	completed = true

func test_comeback_boon_after_an_early_loss():
	var prog = _prog()
	prog.apply_run(_finished("base:adv_frostmere", false, 0))
	check(prog.profile["champions"][CHAMP].get("comeback", false), "losing before any win earns a comeback boon")
	var cfg = prog.take_comeback(CHAMP)
	check(int(cfg.get("count", 0)) == 3 and not prog.profile["champions"][CHAMP].has("comeback"), "taken once")
	check(prog.take_comeback(CHAMP).is_empty(), "and then gone")
	var late = _prog()
	late.apply_run(_finished("base:adv_frostmere", false, 4))
	check(not late.profile["champions"].get(CHAMP, {}).get("comeback", false), "a loss after several wins gives none")
	# the boon is a choice of common powers before the first stop, with a reroll that keeps the rarity
	var run = AdventureRun.new(db)
	run.start("base:adv_frostmere", CHAMP, 11)
	var rerolls = int(run.state.get("rerolls", 0))
	check(run.offer_comeback(cfg) and run.state["status"] == "map" and run.can_claim_comeback(), "a run starts with the boon waiting on the map")
	check(run.claim_comeback() and run.state["status"] == "reward" and run.state["offer"]["kind"] == "power", "claiming it opens the power choice")
	check(not run.can_claim_comeback(), "once")
	check(run.state["offer"]["options"].size() == 3 and run.state["offer"]["options"].all(func(id): return db.powers[id].get("rarity", "") == "common"), "three common powers")
	check(int(run.state["rerolls"]) == rerolls + 1, "plus a reroll")
	run.reroll()
	check(run.state["offer"]["options"].all(func(id): return db.powers[id].get("rarity", "") == "common"), "a reroll keeps them common")
	var powers = run.state["powers"].size()
	check(run.choose_reward(0) and run.state["powers"].size() == powers + 1 and run.state["status"] == "map", "the power is taken and the map opens")
	check(run.state["completed"].is_empty() and run.state["position"] == "", "no stop was used up")
	check(not run.state.has("comeback_rarity"), "later power offers are not limited")
	completed = true

func test_journey_legs_and_rewards():
	var prog = _prog()
	var j = Journeys.new(db, prog)
	var legs = j.legs(CHAMP)
	check(legs.size() == 4, "the default journey has four legs")
	check(legs.all(func(l): return db.adventures.has(l["adventure"])), "every leg has an adventure")
	var advs = legs.map(func(l): return l["adventure"])
	check(advs.all(func(a): return advs.count(a) == 1), "each adventure is used once")
	check(int(db.adventures[advs[0]]["difficulty"]) <= 2, "the first leg is an easy adventure")
	check(legs[0]["why"] == "" and legs[1]["why"] != "", "the first leg is open, the second waits")
	check(not legs[0]["intro"].contains("{") and legs[0]["intro"].contains(db.champions[CHAMP]["name"].get_slice(",", 0)), "story lines name the champion")
	# a win elsewhere does not count; a journey win does, once
	check(prog.apply_run(_finished(advs[1], true, 3, {"champion": CHAMP, "leg": 0})).get("journey", {}).is_empty(), "a different adventure does not finish the leg")
	var before = prog.currency(prog.currency_key(CHAMP, "gemstones"))
	var r = prog.apply_run(_finished(advs[0], true, 3, {"champion": CHAMP, "leg": 0}))
	check(r.get("journey", {}).get("leg", "") == legs[0]["name"], "winning the leg completes it")
	check(prog.currency(prog.currency_key(CHAMP, "gemstones")) >= before + int(legs[0]["reward"]["gemstones"]), "and pays its reward")
	check(j.legs(CHAMP)[0]["done"], "the leg is marked done")
	check(prog.apply_run(_finished(advs[0], true, 3, {"champion": CHAMP, "leg": 0})).get("journey", {}).is_empty(), "a leg pays once")
	# the second leg needs a star; it pays a relic
	var leg2 = j.legs(CHAMP)[1]
	check(leg2["why"].begins_with("Needs"), "the second leg needs stars: " + leg2["why"])
	var r2 = prog.apply_run(_finished(advs[1], true, 3, {"champion": CHAMP, "leg": 1}))
	check(r2.get("journey", {}).has("relic") and prog.owned(r2["journey"]["relic"]), "the second leg gives a relic you did not own")
	completed = true

func test_journey_screen_and_start():
	var ui = make_ui(4)
	ui.saves.delete_run(ui.PROFILE)
	ui.run = null
	ui.menus.champion_tab = "journey"
	ui.menus.show_champions(CHAMP)
	check(_named(ui, "JourneyLeg0") != null and _named(ui, "JourneyLeg3") != null, "the Journey tab lists the legs")
	var leg = Journeys.new(db, ui.progression).leg(CHAMP, 0)
	ui.start_journey(CHAMP, 0, 21)
	check(ui.run != null and ui.run.state["adventure"] == leg["adventure"] and ui.run.state["journey"] == {"champion": CHAMP, "leg": 0}, "Set out starts the leg's adventure")
	check(str(ui.run.state.get("notice", "")).begins_with(leg["name"]), "and shows the leg's story")
	ui.saves.delete_run(ui.PROFILE)
	ui.run = null
	ui.menus.champion_tab = "relics"
	completed = true

func _named(node, wanted) -> Variant:
	if node.name == wanted:
		return node
	for c in node.get_children():
		var hit = _named(c, wanted)
		if hit != null:
			return hit
	return null
