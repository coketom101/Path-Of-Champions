extends "res://tests/suite.gd"
# Five systems added together (2026-12-04): relic upgrades (ranks), duplicate and overflow conversion, card upgrade
# choices (two versions at upgrade stops and shops), the Weekly Cache and world adventures with checkpoints.
const AdventureRun = preload("res://src/adventure/adventure_run.gd")
const Progression = preload("res://src/progression/progression.gd")
const Goals = preload("res://src/progression/goals.gd")
const Vault = preload("res://src/progression/vault.gd")
const Modes = preload("res://src/adventure/modes.gd")
const World = preload("res://src/adventure/world.gd")
const RelicRanks = preload("res://src/progression/relic_ranks.gd")
const SaveSystem = preload("res://src/save/save_system.gd")

const NOW = 1796342400   # a fixed clock (tests never read the real one)

func _fresh_db():
	var d = CardDB.new()
	d.load_pack("res://content/base")
	return d

func _profile():
	return SaveSystem.new("user://test_profiles_pocs").new_profile("pocs")

# ---------- relic ranks ----------
func test_relic_ranks_scale_numbers_and_rewrite_text():
	var d = _fresh_db()
	var base = d.relics["base:relic_ember_coal"]   # Round Start: Deal 2 to the enemy Nexus.
	var r2 = d.ability_source("base:relic_ember_coal+2")
	check(r2 != null and d.relics.has("base:relic_ember_coal+2"), "a ranked relic is built on first use")
	check(r2["abilities"][0]["effects"][0]["amount"] == 3 and base["abilities"][0]["effects"][0]["amount"] == 2, "rank II deals 3 (x1.5), rank I is unchanged")
	check(r2["text"].contains("Deal 3") and r2["name"].ends_with(" II"), "text and name follow the rank: " + r2["text"])
	var r3 = d.ability_source("base:relic_ember_coal+3")
	check(r3["abilities"][0]["effects"][0]["amount"] == 4, "rank III doubles")
	check(d.ability_source("base:relic_ember_coal+4") == null and d.ability_source("base:relic_ember_coal+1") == null, "ranks outside 2..max are refused")
	check(RelicRanks.scaled_number(1, 1.5) == 2 and RelicRanks.scaled_number(0, 2.0) == 0, "always at least +1, zero stays zero")
	# a relic with no numbers to grow gets the fallback start bonus instead
	var w2 = d.ability_source("base:relic_whetstone+2")
	check(int(w2.get("start_bonus", {}).get("max_nexus", 0)) == 3 and w2["text"].contains("max Nexus"), "fallback bonus for number-less relics")
	completed = true

func test_relic_upgrades_cost_currencies_and_reach_runs():
	var d = _fresh_db()
	var p = _profile()
	var prog = Progression.new(d, p)
	var rid = "base:relic_ember_coal"
	check(prog.why_cannot_upgrade_relic(rid) != "", "cannot upgrade a relic you don't own")
	prog.grant_relic(rid)
	check(prog.relic_rank(rid) == 1 and prog.relic_upgrade_cost(rid) == {"gemstones": 40, "stardust": 60}, "rank I with its cost from economy.json")
	check(not prog.upgrade_relic(rid), "not enough currency")
	prog.add_currency("gemstones", 500)
	prog.add_currency("stardust", 500)
	check(prog.upgrade_relic(rid) and prog.relic_rank(rid) == 2, "upgraded to II")
	check(prog.currency("gemstones") == 460 and prog.currency("stardust") == 440, "cost paid")
	check(prog.upgrade_relic(rid) and prog.relic_rank(rid) == 3, "upgraded to III")
	check(not prog.upgrade_relic(rid) and prog.why_cannot_upgrade_relic(rid).contains("highest"), "III is the top rank")
	var champ = "base:champ_veyra"
	prog.equip_relic(champ, 0, rid)
	check(prog.equipped_relics(champ) == [rid + "+3"], "loadouts hand runs the ranked relic")
	var run = AdventureRun.new(d)
	run.start("base:adv_ashen_road", champ, 5, prog.start_bonuses(champ), prog.equipped_relics(champ))
	check(run.state["relics"] == [rid + "+3"], "the run keeps the ranked id")
	# number-less relics give their fallback bonus at the start of a run
	var whet = "base:relic_whetstone"
	prog.grant_relic(whet)
	prog.upgrade_relic(whet)
	var plain = AdventureRun.new(d)
	plain.start("base:adv_ashen_road", champ, 5, {}, [])
	var boosted = AdventureRun.new(d)
	boosted.start("base:adv_ashen_road", champ, 5, {}, [prog.ranked_relic(whet)])
	check(boosted.state["max_nexus"] == plain.state["max_nexus"] + 3, "Whetstone II adds 3 max Nexus")
	# a saved run builds its ranked relics again on load
	var d2 = _fresh_db()
	var again = AdventureRun.new(d2, JSON.parse_string(JSON.stringify(boosted.state)))
	check(d2.relics.has(whet + "+2") and again.state["relics"] == [whet + "+2"], "resumed run rebuilds ranked relics")
	completed = true

func test_ranked_relic_fires_in_combat():
	db.ability_source("base:relic_ember_coal+3")
	for pair in [["base:relic_ember_coal", 2], ["base:relic_ember_coal+3", 4]]:
		var g = make_game([pair[0]])
		var before = g.players[1]["nexus"]
		var start_round = g.round_num
		var steps = 0
		while g.round_num == start_round and g.phase != "over" and steps < 20:
			steps += 1
			g.apply({"type": "pass", "player": g.priority})
		check(before - g.players[1]["nexus"] == pair[1], "%s deals %d at Round Start (got %d)" % [pair[0], pair[1], before - g.players[1]["nexus"]])
	completed = true

# ---------- duplicates and overflow ----------
func test_duplicate_relics_turn_into_currencies():
	var d = _fresh_db()
	var p = _profile()
	var prog = Progression.new(d, p)
	var rid = "base:relic_war_horn"   # rare
	check(prog.grant_relic(rid).is_empty() and prog.owned(rid) == 1, "first copy is kept")
	var got = prog.grant_relic(rid)
	check(got == {"wild_fragments": 6, "gemstones": 20} and prog.owned(rid) == 1, "second copy converts: " + str(got))
	check(prog.currency("wild_fragments") == 6 and prog.currency("gemstones") == 20, "paid")
	# old saves with extra copies convert once
	p["relics"]["base:relic_ember_coal"] = 3
	var total = prog.convert_old_duplicates()
	check(p["relics"]["base:relic_ember_coal"] == 1 and total == {"wild_fragments": 6, "gemstones": 20}, "two old common copies converted: " + str(total))
	check(prog.convert_old_duplicates().is_empty(), "only once")
	completed = true

func test_fragments_overflow_once_every_star_is_bought():
	var d = _fresh_db()
	var p = _profile()
	var prog = Progression.new(d, p)
	var champ = "base:champ_veyra"
	check(prog.needs_fragments(champ), "a new champion still needs fragments")
	check(prog.gain(champ, "fragments", 10)["key"] == "fragments:" + champ, "fragments go to the champion")
	for cid in prog.constellations_for(champ):
		p["constellations"][cid] = d.constellations[cid]["nodes"].map(func(n): return n["id"])
	check(not prog.needs_fragments(champ), "every star bought")
	var paid = prog.gain(champ, "fragments", 10)
	check(paid["key"] == "wild_fragments" and prog.currency("wild_fragments") == 10, "spare fragments become wild fragments")
	# a finished run reports the switch
	var run = AdventureRun.new(d)
	run.start("base:adv_ashen_road", champ, 3)
	run.state["status"] = "won"
	var result = prog.apply_run(run.state)
	check(result["currencies"].has("wild_fragments") and not result["currencies"].has("fragments"), "run result shows wild fragments: " + str(result["currencies"]))
	completed = true

func test_max_level_xp_pays_wild_fragments():
	var d = _fresh_db()
	var p = _profile()
	var prog = Progression.new(d, p)
	var champ = "base:champ_veyra"
	prog.record(champ)["xp"] = prog.total_xp_for_level(champ, prog.max_level(champ))
	var wild = prog.currency("wild_fragments")
	prog.add_xp(champ, 450)
	check(prog.currency("wild_fragments") == wild + 2 and prog.record(champ)["overflow_xp"] == 50, "450 XP past the cap pays 2, keeps 50")
	prog.add_xp(champ, 150)
	check(prog.currency("wild_fragments") == wild + 3 and prog.record(champ)["overflow_xp"] == 0, "the remainder carries over")
	completed = true

# ---------- card upgrade choices ----------
func _upgrade_run(seed_value):
	var run = AdventureRun.new(db)
	run.start("base:adv_ashen_road", "base:champ_veyra", seed_value)
	run.state["status"] = "map"
	run.state["node"] = run.adventure()["start"]["nodes"][0]
	return run

func test_upgrade_stops_offer_two_versions():
	var run = _upgrade_run(9)
	run._grant({"choose": "upgrade", "count": 3})
	var offer = run.state["offer"]
	check(offer["kind"] == "upgrade" and offer["options"].size() == 3 and offer["versions"] == 2, "three cards, two versions each")
	for o in offer["options"]:
		check(o["items"].size() == 2 and o["items"][0] != o["items"][1] and o["item"] == o["items"][0], "two different versions for " + o["card"])
		for it in o["items"]:
			check(db.why_no_item(o["card"], it) == "", "%s fits %s" % [it, o["card"]])
	var pick = offer["options"][1]
	var want = db.with_item(pick["card"], pick["items"][1])
	check(run.choose_upgrade(1, 1), "second version taken")
	check(run.state["deck"][int(pick["index"])] == want, "the deck has the chosen version")
	check(run.state["status"] == "map" or run.state["status"] == "won", "the stop is done")
	# versions: 1 keeps the old one-upgrade offers
	var one = _upgrade_run(10)
	one._grant({"choose": "upgrade", "count": 2, "versions": 1})
	check(one.state["offer"]["options"].all(func(o): return o["items"].size() == 1), "versions 1 offers one upgrade per card")
	check(not one.choose_upgrade(0, 1), "no second version to take")
	# rerolls keep the version count
	var rr = _upgrade_run(12)
	rr.state["rerolls"] = 1
	rr._grant({"choose": "upgrade", "count": 2})
	check(rr.reroll() and rr.state["offer"]["options"].all(func(o): return o["items"].size() == 2), "rerolled offers have two versions")
	completed = true

func test_shops_sell_an_upgrade_with_two_versions():
	var run = _upgrade_run(14)
	run.state["status"] = "shop"
	run.state["offer"] = run._make_shop({})
	var items = run.state["offer"]["items"]
	var at = -1
	for i in range(items.size()):
		if items[i]["kind"] == "upgrade":
			at = i
	check(at >= 0 and items[at]["items"].size() == 2, "one upgrade ware with two versions")
	run.state["gold"] = 999
	var ware = items[at]
	check(not run.buy(at, 5), "no such version")
	check(run.buy(at, 1) and ware["sold"] and ware["id"] == ware["items"][1], "bought the second version")
	check(run.state["deck"][int(ware["index"])] == db.with_item(ware["card"], ware["items"][1]), "deck card upgraded")
	var none = _upgrade_run(14)
	none.state["status"] = "shop"
	none.state["offer"] = none._make_shop({"upgrades": 0})
	check(not none.state["offer"]["items"].any(func(x): return x["kind"] == "upgrade"), "shops can turn it off")
	completed = true

# ---------- weekly cache ----------
func test_weekly_cache_fills_seals_and_opens():
	var d = _fresh_db()
	var p = _profile()
	var prog = Progression.new(d, p)
	var goals = Goals.new(d, p, prog)
	var v = Vault.new(d, p, prog, goals)
	var got = v.record({"battles_won": 6, "bosses_won": 2, "adventures_won": 1}, NOW)
	check(got["points"] == 18 + 16 + 15 and v.points() == 49 and got["tiers"] == [1], "49 embers, tier 1 reached")
	got = v.record({"battles_won": 10}, NOW + 3600)
	check(v.points() == 79 and v.tier() == 2 and got["tiers"] == [2] and v.to_next() == 41, "79 embers, tier 2, 41 to go: %d" % v.points())
	check(v.sealed().is_empty(), "nothing sealed during the week")
	v.add_points(45)
	check(v.tier() == 3, "tier 3 holds a relic choice")
	# the week turns over
	var next_week = NOW + v.seconds_left(NOW) + 60
	v.refresh(next_week)
	check(v.points() == 0 and v.sealed().size() == 1 and v.sealed()[0]["tier"] == 3, "last week's cache sealed at tier 3")
	var label = v.week_label(v.sealed()[0]["week"])
	var start = Time.get_unix_time_from_datetime_string(label.trim_prefix("week of ") + "T00:00:00")
	check(Goals.period_key("weekly", start, goals.schedule()) == v.sealed()[0]["week"] and Goals.weekday(start, goals.schedule()) == str(goals.schedule().get("week_start", "mon")), "week label is the first day of that week: " + label)
	var gems = prog.currency("gemstones")
	var opened = v.open_sealed(0)
	check(prog.currency("gemstones") == gems + 40 + 60 + 90 and opened["relic_choices"].size() == 1, "currencies of tiers 1-3 paid, one relic pick")
	check(v.pending().size() == 1 and v.pending()[0].size() == 3, "three relics to choose from")
	var pick = v.pending()[0][2]
	check(d.relics[pick].get("champion", "") == "" and Vault.RARITY_RANK[d.relics[pick]["rarity"]] >= 1, "universal relic, rare or better")
	check(v.choose_relic(2).is_empty() and prog.owned(pick) == 1 and v.pending().is_empty(), "relic taken")
	# an empty week seals nothing
	v.refresh(next_week + 8 * 86400)
	check(v.sealed().is_empty(), "no embers, no cache")
	completed = true

func test_weekly_cache_rules_come_from_the_economy():
	var d = _fresh_db()
	var p = _profile()
	var prog = Progression.new(d, p)
	var v = Vault.new(d, p, prog, null)
	check(v.rules()["tiers"].size() == 5 and int(v.rules()["points"]["battles_won"]) == 3, "economy.json vault block")
	d.economy["base:economy_normal"]["vault"]["points"]["battles_won"] = 10
	check(v.points_for({"battles_won": 2}) == 20, "editing the economy changes the embers")
	completed = true

# ---------- world adventures ----------
func _world_run(d, mode_id = "base:world_long_ember", seed_value = 4):
	var p = _profile()
	var modes = Modes.new(d, p)
	var built = modes.build(mode_id, NOW, seed_value)
	var run = AdventureRun.new(d)
	run.start(built["adventure"], "base:champ_veyra", built["seed"], {}, [], "world", built["opts"])
	run.state["mode_id"] = mode_id
	return run

func _final_boss(run):
	for n in run.adventure()["nodes"]:
		if n["next"].is_empty():
			return n["id"]
	return ""

# Wins the chapter's last battle as if the map had been walked to it.
func _win_chapter(run):
	run.state["status"] = "combat"
	run.state["node"] = _final_boss(run)
	run.state["combat"] = {"seed": 1, "history": []}
	run.finish_combat(0, 15)
	var guard = 0
	while run.state["status"] == "reward" and guard < 5:
		guard += 1
		run.choose_reward(-1)

func test_world_chapters_carry_the_run_and_bank_rewards():
	var d = _fresh_db()
	var run = _world_run(d)
	var w = run.state["world"]
	check(w["chapters"].size() == 3 and w["chapter"] == 0 and run.adventure()["source"] == "base:adv_ashen_road", "chapter 1 is the Ashen Road")
	check(run.adventure()["name"].contains("Chapter 1") and typeof(w.get("checkpoint")) == TYPE_DICTIONARY, "named chapter with a checkpoint")
	run.state["deck"].append("base:recruit")
	run.state["gold"] = 77
	_win_chapter(run)
	check(run.state["status"] == "chapter" and not run.is_over(), "chapter done, run goes on")
	check(w["earned"] == {"fragments": 10, "gemstones": 30, "stardust": 40}, "chapter 1 reward banked: " + str(w["earned"]))
	run.state["nexus"] = 5
	check(run.next_chapter(), "next chapter")
	check(run.adventure()["source"] == "base:adv_frostmere" and run.state["position"] == "" and run.state["completed"].is_empty(), "Frostmere map from the start")
	check(run.state["deck"].has("base:recruit") and run.state["gold"] >= 77 and run.state["nexus"] == min(15, run.state["max_nexus"]), "deck and gold carry, Nexus heals 10")
	check(run.available_nodes() == run.adventure()["start"]["nodes"], "the new map's first stops are open")
	_win_chapter(run)
	run.next_chapter()
	_win_chapter(run)
	check(run.state["status"] == "won", "the last chapter ends the world")
	var p = _profile()
	var prog = Progression.new(d, p)
	var result = prog.apply_run(run.state)
	check(int(result["currencies"].get("star_crystals", 0)) == 2 and int(result["currencies"].get("gemstones", 0)) == 30 + 45 + 120, "bank plus the win reward: " + str(result["currencies"]))
	completed = true

func test_world_checkpoint_returns_to_the_chapter_start():
	var d = _fresh_db()
	var run = _world_run(d)
	_win_chapter(run)
	run.next_chapter()
	var start_deck = run.state["deck"].duplicate()
	var start_gold = run.state["gold"]
	run.state["deck"].append("base:recruit")
	run.state["gold"] += 50
	run.state["revives"] = 0
	run.state["status"] = "combat"
	run.state["node"] = run.adventure()["start"]["nodes"][0]
	run.state["combat"] = {"seed": 1, "history": []}
	run.finish_combat(1, 0)
	check(run.state["status"] == "defeated" and run.can_restore_checkpoint() and run.checkpoints_left() == 2, "a fallen world run can go back")
	check(run.restore_checkpoint(), "back to the checkpoint")
	check(run.state["status"] == "map" and run.state["deck"] == start_deck and run.state["gold"] == start_gold, "deck and gold as at the chapter start")
	check(run.state["world"]["chapter"] == 1 and run.state["world"]["earned"].has("fragments") and run.checkpoints_left() == 1, "still chapter 2, bank kept, one checkpoint left")
	# out of checkpoints and revives: the run ends and keeps its bank
	run.state["world"]["checkpoints"] = 0
	run.state["status"] = "combat"
	run.state["node"] = run.adventure()["start"]["nodes"][0]
	run.state["combat"] = {"seed": 2, "history": []}
	run.finish_combat(1, 0)
	check(run.state["status"] == "lost", "no checkpoints left: lost")
	var prog = Progression.new(d, _profile())
	var result = prog.apply_run(run.state)
	check(int(result["currencies"].get("gemstones", 0)) == 30, "a lost world still pays its bank: " + str(result["currencies"]))
	completed = true

func test_longer_world_reaches_its_fourth_chapter():
	var d = _fresh_db()
	var run = _world_run(d, "base:world_iron_descent")
	for i in range(3):
		_win_chapter(run)
		check(run.state["status"] == "chapter", "chapter %d done" % (i + 1))
		run.next_chapter()
	check(run.adventure()["source"] == "base:adv_blood_pits" and run.adventure()["chapter"] == 4, "fourth chapter is the Blood Pits")
	check(int(run.state["world"]["earned"]["star_crystals"]) == 2, "three chapter rewards banked")
	_win_chapter(run)
	check(run.state["status"] == "won", "the world is done")
	completed = true

func test_world_modes_are_valid_content():
	var d = _fresh_db()
	var p = _profile()
	var modes = Modes.new(d, p)
	var worlds = d.modes.keys().filter(func(id): return d.modes[id].get("kind", "") == "world")
	check(worlds.size() >= 4, "four worlds: %s" % [worlds])
	for id in worlds:
		check(World.chapter_adventure(d, World.make(id, d.modes[id]), 0) != null, id + " builds its first chapter")
		for a in d.modes[id]["chapters"]:
			check(d.adventures.has(a), "%s chapter %s exists" % [id, a])
	p["adventures"]["won"] = 5
	check(modes.why_locked("base:world_long_ember", NOW) == "", "unlocked after a win")
	var saved = _world_run(d)
	var copy = AdventureRun.new(d, JSON.parse_string(JSON.stringify(saved.state)))
	check(copy.state["world"]["chapter"] == 0 and copy.adventure()["source"] == "base:adv_ashen_road", "a world run saves and loads")
	var r = modes.finish({"mode_id": "base:world_long_ember", "status": "lost", "floor": 2, "stats": {"wins": 9}, "champion_id": "base:champ_veyra"})
	check(r["floor"] == 2, "the best result records the chapter reached")
	completed = true

# ---------- screens ----------
func test_screens_for_the_new_systems():
	var dir = "user://test_profiles_pocs_ui"
	if DirAccess.dir_exists_absolute(dir):
		for f in DirAccess.get_files_at(dir):
			DirAccess.remove_absolute(dir + "/" + f)
	var ui = load("res://src/ui/main.gd").new()
	ui.save_root = "user://test_profiles_pocs_ui"
	ui._ready()
	ui.clock_override = NOW
	check(ui.screen == "menu", "menu")
	# cache
	ui.vault().record({"battles_won": 40, "bosses_won": 5}, NOW)
	ui.vault().refresh(NOW + 8 * 86400)
	ui.menus.show_cache()
	check(ui.screen == "cache" and _find(ui, "Open0") != null, "a sealed cache to open")
	_find(ui, "Open0").pressed.emit()
	check(ui.vault().sealed().is_empty() and _find(ui, "RelicPick0") != null, "opened, relic pick shown")
	# relic tab upgrade button
	ui.progression.grant_relic("base:relic_ember_coal")
	ui.progression.add_currency("gemstones", 999)
	ui.progression.add_currency("stardust", 999)
	ui.menus.champion_tab = "relics"
	ui.menus.show_champions("base:champ_veyra")
	var b = _find(ui, "Upgrade_base_relic_ember_coal")
	check(b != null and not b.disabled, "upgrade button on the relic tab")
	b.pressed.emit()
	check(ui.progression.relic_rank("base:relic_ember_coal") == 2, "upgraded from the screen")
	# world: chapter screen and the checkpoint button
	ui.saves.delete_run(ui.PROFILE)
	ui.profile["adventures"]["won"] = 5
	ui.start_mode("base:world_long_ember", "base:champ_veyra", 3)
	check(ui.run != null and ui.run.state.has("world"), "world run started from the mode")
	_win_chapter(ui.run)
	ui.show_run()
	check(_find(ui, "NextChapter") != null, "chapter screen")
	_find(ui, "NextChapter").pressed.emit()
	check(ui.run.state["world"]["chapter"] == 1 and ui.run.state["status"] == "map", "next chapter from the screen")
	ui.run.state["revives"] = 0
	ui.run.state["status"] = "defeated"
	ui.run.state["node"] = ui.run.adventure()["start"]["nodes"][0]
	ui.show_run()
	var cp = _find(ui, "CheckpointButton")
	check(cp != null and not cp.disabled, "checkpoint button")
	cp.pressed.emit()
	check(ui.run.state["status"] == "map", "back on the map")
	# upgrade choice screen
	ui.run._grant({"choose": "upgrade", "count": 2})
	ui.show_run()
	var v1 = _find(ui, "Version1")
	check(v1 != null, "two versions on the upgrade screen")
	ui.saves.delete_run(ui.PROFILE)
	ui.free()
	completed = true

func test_studio_reward_form_edits_the_new_blocks():
	var ui = runner.make_studio_ui("pocs_eco")
	ui.show_studio()
	var s = ui.studio
	s.select_kind("economy")
	s.on_new()
	var id = s.selected
	check(s.working.has("relic_upgrades") and s.working.has("duplicates") and s.working.has("vault"), "the form shows relic upgrades, duplicates and the cache")
	check(_label_with(ui, "WEEKLY CACHE") and _label_with(ui, "RELIC UPGRADES"), "section titles drawn")
	s.working["vault"]["tiers"][0]["points"] = 5
	s.working["relic_upgrades"]["costs"]["common"][0] = {"gemstones": 7}
	s.commit()
	check(s.model.validate_entry("economy", s.model.get_entry("economy", id)).is_empty(), "edited profile valid: " + str(s.model.validate_entry("economy", s.model.get_entry("economy", id))))
	s.on_save()
	ui.menus.set_economy(id)
	check(ui.progression.relic_rules()["costs"]["common"][0] == {"gemstones": 7}, "the game uses the edited costs")
	check(int(ui.vault().rules()["tiers"][0]["points"]) == 5, "and the edited cache tiers")
	ui.menus.set_economy("base:economy_normal")
	ui.free()
	completed = true

func _label_with(root, text):
	for l in root.find_children("*", "Label", true, false):
		if l.text.contains(text):
			return true
	return false

func _find(root, node_name) -> Variant:
	return root.find_child(node_name, true, false)
