extends "res://tests/suite.gd"
# Adventure flow (Thomas, 2026-12-04): every run opens with a power pick, one battle and a support champion whose
# support cards carry items; a mid-boss rewards a champion item and a power; champion item stops; every battle stop
# gives its enemy one mild effect; enemy Nexus grows with the strength the player gathers.
const AdventureRun = preload("res://src/adventure/adventure_run.gd")
const AdventureStructure = preload("res://src/adventure/adventure_structure.gd")
const MapGenerator = preload("res://src/adventure/map_generator.gd")
const Validator = preload("res://src/content/validator.gd")
const NodeButton = preload("res://src/ui/node_button.gd")
const CardWidget = preload("res://src/ui/card_widget.gd")
const ADV = "base:adv_ashen_road"

func _run(seed_value = 11, adv = ADV, champ = "base:champ_veyra"):
	var run = AdventureRun.new(db)
	run.start(adv, champ, seed_value)
	return run

func _effects():
	var out = []
	for id in db.powers:
		if db.powers[id].has("node_effect"):
			out.append(id)
	out.sort()
	return out

func _skip(run, id):
	run.enter(id)
	if run.state["status"] == "reward":
		run.choose_reward(-1)

# Puts the run on the map with `id` completed, so the stops after it are open.
func _stand_at(run, id):
	run.state["status"] = "map"
	run.state["position"] = id
	if not run.state["completed"].has(id):
		run.state["completed"].append(id)

func test_every_base_adventure_has_the_standard_structure():
	var ids = db.adventures.keys()
	ids.sort()
	for id in ids:
		var adv = db.adventures[id]
		check(AdventureStructure.check(adv).is_empty(), "%s: %s" % [id, str(AdventureStructure.check(adv))])
		var op = AdventureStructure.opening(adv)
		check(op.get("power", "") == "boon0" and op.get("champion", "") == "ally0", id + " opens with boon0 and ally0")
		check(AdventureStructure.champion_item_stops(adv).size() >= 1 and AdventureStructure.midbosses(adv).size() >= 1, id + " has champion items and a mid-boss")
	completed = true

func test_opening_power_battle_then_armed_support():
	var run = _run(21)
	check(run.available_nodes() == ["boon0"], "only the starting power is open")
	check(not run.enter("a1") and not run.enter("ally0"), "no skipping the opening")
	check(run.enter("boon0") and run.state["offer"]["kind"] == "power" and run.state["offer"]["options"].size() == 3, "three powers to start")
	var pw = run.state["offer"]["options"][0]
	run.choose_reward(0)
	check(run.state["powers"] == [pw], "starting power taken")
	check(run.available_nodes() == ["a1"], "then the one battle")
	run.enter("a1")
	check(not run.enter("ally0"), "the support waits for the battle")
	run.finish_combat(0, 18)
	run.choose_reward(-1)
	check(run.available_nodes() == ["ally0"], "then the support champion")
	run.enter("ally0")
	var offer = run.state["offer"]
	check(offer["kind"] == "champion" and offer["options"].size() == 3, "three support champions offered")
	for cid in offer["options"]:
		var pairs = offer["support_items"].get(cid, [])
		var supports = db.champions[cid]["support_cards"].filter(func(x): return db.cards.has(x))
		check(pairs.size() == supports.size(), "one item per support card for " + cid + ": " + str(pairs))
		for p in pairs:
			check(supports.has(p[0]) and db.why_no_item(p[0], p[1]) == "", "the item fits its card: " + str(p))
	# A reroll brings new champions with their own items.
	run.state["rerolls"] = 1
	check(run.reroll(), "support offer rerolled")
	offer = run.state["offer"]
	for cid in offer["options"]:
		check(offer["support_items"].has(cid), "rerolled champion comes with items: " + cid)
	var pick = offer["options"][0]
	var pairs = offer["support_items"][pick]
	var size = run.state["deck"].size()
	run.choose_reward(0)
	var deck = run.state["deck"]
	check(deck.size() == size + 2 + db.champions[pick]["support_cards"].size(), "champion and support cards joined")
	for p in pairs:
		check(deck.has(p[0] + "@" + p[1]), "support card arrived with its item: " + str(p))
	check(int(run.state["stats"]["items_added"]) == pairs.size(), "the items count as items added")
	check(run.state["status"] == "map" and run.available_nodes() == ["b1", "b2", "b3"], "then the map opens up")
	# The deck with items survives save and load.
	var back = AdventureRun.new(db, JSON.parse_string(JSON.stringify(run.state)))
	check(back.state["deck"] == deck, "armed support cards survive a save")
	completed = true

func test_midboss_gives_a_champion_item_then_a_power():
	var run = _run(31)
	_skip(run, "boon0")
	run.enter("a1")
	run.finish_combat(0, 18)
	run.choose_reward(-1)
	run.enter("ally0")
	run.choose_reward(0)   # a support champion: its card is a champion card too
	_stand_at(run, "d1")
	check(run.available_nodes() == ["mid1"] and run.is_midboss(run.node("mid1")), "the mid-boss bars the road")
	check(not run.is_midboss(run.node("f1")), "the last boss is not a mid-boss")
	run.enter("mid1")
	var gold = run.state["gold"]
	run.finish_combat(0, 15)
	check(run.state["gold"] == gold + 25, "mid-boss gold")
	var offer = run.state["offer"]
	check(offer["kind"] == "item" and offer.get("target", "") == "champion" and not offer["options"].is_empty(), "a champion item first")
	for o in offer["options"]:
		check(db.cards[db.base_of(o["card"])].get("champion", false), "item offer goes on a champion card: " + o["card"])
	var o0 = offer["options"][0]
	run.choose_reward(0)
	check(run.state["deck"].has(o0["card"] + "@" + o0["item"]), "the champion holds the item")
	check(run.state["status"] == "reward" and run.state["offer"]["kind"] == "power", "then a power at the same stop")
	check(run.state["position"] != "mid1" or not run.state["completed"].has("mid1"), "the stop is not done yet")
	var powers = run.state["powers"].size()
	run.choose_reward(0)
	check(run.state["status"] == "reward" and run.state["offer"]["kind"] == "loot", "then the boss loot")
	run.choose_reward(0)
	check(run.state["powers"].size() == powers + 1 and run.state["status"] == "map", "power taken, back on the map")
	check(run.available_nodes() == ["e1", "e2"], "the road goes on past the mid-boss")
	# Skipping the first choice still offers the second.
	var r2 = _run(32)
	r2.state["node"] = "mid1"
	r2.state["status"] = "map"
	r2._grant(AdventureStructure.midboss_reward(0))
	r2.choose_reward(-1)
	check(r2.state["status"] == "reward" and r2.state["offer"]["kind"] == "power", "skipping the item still offers the power")
	completed = true

func test_champion_item_stop():
	var run = _run(41)
	_stand_at(run, "ally0")
	var b1 = run.node("b1")
	check(b1["type"] == "item" and b1["reward"].get("target", "") == "champion", "Armsmith's Camp gives champion items")
	run.enter("b1")
	var offer = run.state["offer"]
	check(offer["kind"] == "item" and offer["options"].size() >= 1, "item offer: " + str(offer["options"].size()))
	for o in offer["options"]:
		check(db.cards[db.base_of(o["card"])].get("champion", false), "only champion cards: " + o["card"])
	# Rerolls keep the target.
	run.state["rerolls"] = 1
	if run.reroll():
		for o in run.state["offer"]["options"]:
			check(db.cards[db.base_of(o["card"])].get("champion", false), "rerolled offer keeps champion cards")
	completed = true

func test_node_effects_rolled_stable_and_mild():
	var fx = _effects()
	check(fx.size() >= 15, "a pool of enemy effects: %d" % fx.size())
	for id in fx:
		check(int(db.powers[id].get("weight", 1)) == 0 and not db.powers[id].get("universal", false), id + " is never a player reward")
	var run = _run(51)
	var seen = {}
	for n in run.adventure()["nodes"]:
		if not n["type"] in AdventureRun.COMBAT_TYPES:
			check(run.node_effect(n) == "", "no effect on " + n["type"])
			continue
		var e = run.node_effect(n)
		check(e != "" and fx.has(e), "%s has an effect: %s" % [n["id"], e])
		check(db.powers[e]["node_effect"].get("nodes", AdventureRun.COMBAT_TYPES).has(n["type"]), "%s effect fits a %s stop" % [e, n["type"]])
		seen[e] = true
		check(run.node_effect(n) == e, "the roll does not change")
	check(seen.size() >= 3, "stops get different effects: " + str(seen.keys()))
	var same = _run(51)
	var other = _run(52)
	var differs = false
	for n in run.adventure()["nodes"]:
		if n["type"] in AdventureRun.COMBAT_TYPES:
			check(same.node_effect(n) == run.node_effect(n), "same seed, same effect on " + n["id"])
			differs = differs or other.node_effect(n) != run.node_effect(n)
	check(differs, "another seed rolls other effects")
	var back = AdventureRun.new(db, JSON.parse_string(JSON.stringify(run.state)))
	check(back.node_effect(back.node("c1")) == run.node_effect(run.node("c1")), "effects survive save and load")
	# The effect reaches the battle.
	_skip(run, "boon0")
	run.enter("a1")
	var cfg = run.encounter_config()
	check(cfg["node_effect"] == run.node_effect(run.node("a1")) and cfg["enemy"]["powers"].has(cfg["node_effect"]), "the enemy gets the effect in battle")
	var g = Combat.new(db, 3)
	g.setup(cfg)
	check(g.error == "" and g.players[1]["powers"].has(cfg["node_effect"]), "the battle holds the effect")
	completed = true

func test_named_none_and_switched_off_effects():
	var adv = db.adventures[ADV].duplicate(true)
	adv["id"] = "test:adv_fx"
	for n in adv["nodes"]:
		if n["id"] == "a1":
			n["enemy"]["effect"] = "base:fx_war_drums"
		if n["id"] == "c1":
			n["enemy"]["effect"] = "none"
	db.adventures[adv["id"]] = adv
	var run = _run(61, adv["id"])
	check(run.node_effect(run.node("a1")) == "base:fx_war_drums", "a named effect is used")
	check(run.node_effect(run.node("c1")) == "", "\"none\" means no effect")
	check(run.node_effect(run.node("e2")) != "", "other stops still roll")
	adv["node_effects"] = false
	check(run.node_effect(run.node("e2")) == "" and run.node_effect(run.node("a1")) == "base:fx_war_drums", "switched off: only named effects")
	adv.erase("node_effects")
	adv["node_effect_pool"] = ["base:fx_stone_skin"]
	check(run.node_effect(run.node("e2")) == "base:fx_stone_skin", "an adventure's own effect pool")
	var v = Validator.new(db)
	check(v.validate("adventures", adv).is_empty(), "valid: " + str(v.validate("adventures", adv)))
	adv["node_effect_pool"] = ["base:nothing"]
	adv["nodes"][1]["enemy"]["effect"] = "base:nope"
	adv["node_effects"] = "yes"
	adv["enemy_scaling"] = {"per_power": 500, "speed": 2}
	var errs = v.validate("adventures", adv)
	for word in ["node_effect_pool", "enemy effect", "node_effects", "enemy_scaling"]:
		check(errs.any(func(e): return e.contains(word)), "refused: " + word + " " + str(errs))
	db.adventures.erase(adv["id"])
	var bad = db.powers["base:fx_stone_skin"].duplicate(true)
	bad["id"] = "test:fx"
	bad["node_effect"] = {"nodes": ["shop"], "weight": 500}
	errs = v.validate("powers", bad)
	check(errs.any(func(e): return e.contains("node_effect nodes")) and errs.any(func(e): return e.contains("node_effect weight")), "bad node_effect refused: " + str(errs))
	completed = true

func test_elite_effects_stay_off_normal_battles():
	for seed_value in range(1, 40):
		var run = _run(seed_value, "base:adv_crown_of_ash")
		for n in run.adventure()["nodes"]:
			if n["type"] == "encounter":
				var e = run.node_effect(n)
				check(db.powers[e]["node_effect"]["nodes"].has("encounter"), "normal battle effect: " + e)
	completed = true

func test_every_effect_plays_a_battle():
	var v = Validator.new(db)
	for id in _effects():
		check(v.validate("powers", db.powers[id]).is_empty(), id + " validates: " + str(v.validate("powers", db.powers[id])))
		var g = Combat.new(db, 7)
		g.setup({"player": {"deck": "base:starter_veyra", "nexus": 20}, "enemy": {"deck": "base:starter_kael", "nexus": 20, "powers": [id]}})
		var bots = [AIPlayer.new("midrange"), AIPlayer.new("aggressive")]
		var steps = 0
		while g.phase != "over" and g.error == "" and steps < 2500:
			steps += 1
			var p = g.priority
			if g.phase == "mulligan":
				p = 0 if not g.players[0]["mulligan_done"] else 1
			if not g.apply(bots[p].choose(g, p)):
				break
		check(g.error == "" and g.phase == "over", id + " battle finishes: " + g.error)
	completed = true

func test_enemy_nexus_grows_with_your_strength():
	var run = _run(71)
	check(run.enemy_scaling_percent() == 0.0 and run.enemy_nexus_bonus(10) == 0, "a fresh run: no growth")
	run.state["powers"] = ["base:power_red_harvest", "base:power_thick_hide"]
	check(is_equal_approx(run.enemy_scaling_percent(), 8.0), "4% per power")
	run.state["supports"] = ["base:champ_orla"]
	run.state["deck"].append("base:siphon@base:item_whetstone")
	check(is_equal_approx(run.enemy_scaling_percent(), 16.0), "+6% per support, +2% per item")
	check(run.enemy_nexus_bonus(10) == 2 and run.enemy_nexus_bonus(25) == 4, "rounded share of the Nexus")
	for i in range(30):
		run.state["powers"].append("base:x%d" % i)
	check(run.enemy_scaling_percent() == 60.0, "capped at 60%")
	_stand_at(run, "boon0")
	run.enter("a1")
	var base_nexus = int(run.node("a1")["enemy"]["nexus"])
	var cfg = run.encounter_config()
	check(cfg["enemy"]["nexus"] == base_nexus + int(round(base_nexus * 0.6)) and cfg["enemy_nexus_bonus"] == int(round(base_nexus * 0.6)), "the battle uses the grown Nexus")
	# An adventure can change or switch off the growth.
	var adv = db.adventures[ADV].duplicate(true)
	adv["id"] = "test:adv_scaling"
	adv["enemy_scaling"] = {"max": 0}
	db.adventures[adv["id"]] = adv
	var r2 = _run(72, adv["id"])
	r2.state["powers"] = ["base:power_red_harvest"]
	check(r2.enemy_scaling_percent() == 0.0, "max 0 switches it off")
	adv["enemy_scaling"] = {"per_power": 10}
	check(is_equal_approx(r2.enemy_scaling_percent(), 10.0), "own per-power percent")
	check(Validator.new(db).validate("adventures", adv).is_empty(), "enemy_scaling validates")
	db.adventures.erase(adv["id"])
	completed = true

func test_generated_maps_follow_the_structure():
	var v = Validator.new(db)
	for seed_value in [1, 2, 3, 17, 99, 1234]:
		for columns in [5, 7, 10]:
			var adv = MapGenerator.new(db).generate(seed_value, {"id": "gen:s%d" % seed_value, "columns": columns, "difficulty": 1 + seed_value % 5})
			check(AdventureStructure.check(adv).is_empty(), "generated map %d/%d: %s" % [seed_value, columns, str(AdventureStructure.check(adv))])
			check(v.validate("adventures", adv).is_empty(), "generated map validates: " + str(v.validate("adventures", adv)))
			for n in AdventureStructure.midbosses(adv):
				check(AdventureStructure.reward_offers(n["reward"], "item", "champion") and AdventureStructure.reward_offers(n["reward"], "power"), "generated mid-boss rewards")
	# Later endless floors have no opening but keep a mid-boss and a champion item stop.
	var floor2 = MapGenerator.new(db).generate(5, {"id": "gen:f2", "opening": false})
	var missing = AdventureStructure.check(floor2)
	check(missing.size() == 1 and missing[0].contains("power stop"), "a later floor skips only the opening: " + str(missing))
	check(v.validate("adventures", floor2).is_empty(), "later floor validates")
	var rush = MapGenerator.new(db).generate(5, {"id": "gen:rush", "boss_rush": true, "columns": 8})
	check(v.validate("adventures", rush).is_empty() and rush["nodes"][0]["type"] == "power", "boss rush starts with a power: " + str(v.validate("adventures", rush)))
	check(not AdventureStructure.midbosses(rush).is_empty() and not AdventureStructure.champion_item_stops(rush).is_empty(), "boss rush has mid-bosses and champion items")
	completed = true

func test_structure_apply_adds_the_opening():
	var old = {"id": "custom:old", "name": "Old Road", "champions": ["base:champ_veyra"], "pools": {},
		"start": {"nexus": 20, "nodes": ["a"]},
		"nodes": [
			{"id": "a", "type": "encounter", "x": 0, "y": 1, "next": ["b"], "enemy": {"deck": "base:deck_kael", "nexus": 8}},
			{"id": "b", "type": "boss", "x": 1, "y": 1, "next": ["c"], "enemy": {"deck": "base:deck_kael", "nexus": 10}, "reward": {"gold": 30, "choose": "relic"}},
			{"id": "c", "type": "item", "x": 2, "y": 1, "next": ["d"], "reward": {"choose": "item", "target": "champion"}},
			{"id": "d", "type": "boss", "x": 3, "y": 1, "next": [], "enemy": {"deck": "base:deck_kael", "nexus": 12}}]}
	check(AdventureStructure.check(old).size() == 2, "an old map misses the opening and mid-boss rewards: " + str(AdventureStructure.check(old)))
	var fixed = AdventureStructure.apply(old)
	check(AdventureStructure.check(fixed).is_empty(), "fixed: " + str(AdventureStructure.check(fixed)))
	check(old["start"]["nodes"] == ["a"], "the original is unchanged")
	check(fixed["start"]["nodes"] == ["boon0"] and AdventureStructure.opening(fixed)["battles"] == ["a"], "power, then the old first battle")
	check(fixed["nodes"].filter(func(n): return n["id"] == "b")[0]["reward"]["gold"] == 30, "mid-boss keeps its gold")
	check(Validator.new(db).validate("adventures", fixed).is_empty(), "fixed map validates: " + str(Validator.new(db).validate("adventures", fixed)))
	check(JSON.stringify(AdventureStructure.apply(fixed)) == JSON.stringify(fixed), "applying twice changes nothing")
	completed = true

func test_ui_shows_effects_midbosses_and_armed_supports():
	var ui = runner.make_adventure_ui()
	if ui.saves.load_run(ui.PROFILE) != null:
		ui.saves.delete_run(ui.PROFILE)
	ui.start_adventure(ADV, "base:champ_veyra", 81)
	var run = ui.run
	var a = ui.adventure_ui
	var fx = run.node_effect(run.node("a1"))
	check(a.node_details(run.node("a1")).contains("Enemy effect: " + db.powers[fx]["name"]), "map details name the effect")
	check(a.node_label(run.node("mid1")) == "Mid-boss" and a.node_label(run.node("b1")) == "Champion item", "map captions")
	check(a.node_details(run.node("mid1")).contains("choose an item for a champion, choose a power"), "mid-boss reward listed: " + a.node_details(run.node("mid1")))
	run.state["powers"] = ["base:power_red_harvest", "base:power_thick_hide", "base:power_ember"]
	check(a.node_details(run.node("a1")).contains("for your strength"), "grown Nexus shown: " + a.node_details(run.node("a1")))
	run.state["powers"] = []
	a.show_map()
	var marks = []
	for b in _all(ui):
		if b is NodeButton and b.mark != "":
			marks.append(b.mark)
	check(marks.has(db.powers[fx]["name"]), "battle stops show their effect on the map: " + str(marks))
	a._on_node("boon0")
	a._on_reward(-1)
	a._on_node("a1")
	check(ui.screen == "combat" and ui.battle_effect == fx, "the battle knows its effect")
	var chip = _find(ui, "EffectChip")
	check(chip != null and chip.text.contains(db.powers[fx]["name"].to_upper()), "effect chip in the battle bar")
	run.finish_combat(0, 18)
	run.choose_reward(-1)
	a._on_node("ally0")
	var before = ui.render_count
	ui.show_run()
	check(ui.render_count == before + 1 and run.state["offer"]["kind"] == "champion", "armed support offer draws")
	ui.abandon_run()
	ui.free()
	completed = true

func test_studio_map_editor_structure_fields():
	var ui = runner.make_studio_ui("flow")
	ui.use_profile("default")
	ui.show_studio()
	var s = ui.studio
	s.select_kind("adventures")
	s.on_new()
	var aid = s.selected
	s.show()
	check(not AdventureStructure.check(s.model.get_entry("adventures", aid)).is_empty(), "a new map is missing the standard structure")
	s.working = AdventureStructure.apply(s.working)
	s.commit()
	var adv = s.model.get_entry("adventures", aid)
	check(AdventureStructure.opening(adv).get("power", "") == "boon0", "the studio applies the opening")
	check(s.model.validate_entry("adventures", adv).is_empty(), "still valid: " + str(s.model.validate_entry("adventures", adv)))
	s.graph_node = adv["start"]["nodes"][0]
	s.show()
	check(s.node_effect_ids().has("base:fx_stone_skin"), "the effect picker lists enemy effects")
	completed = true

func _all(node):
	var out = []
	for c in node.get_children():
		out.append(c)
		out.append_array(_all(c))
	return out

func _find(node, name) -> Variant:
	for c in _all(node):
		if c.name == name:
			return c
	return null

func test_support_offer_panel_shows_armed_cards_and_hover():
	var ui = runner.make_adventure_ui()
	if ui.saves.load_run(ui.PROFILE) != null:
		ui.saves.delete_run(ui.PROFILE)
	ui.start_adventure(ADV, "base:champ_veyra", 91)
	var run = ui.run
	var a = ui.adventure_ui
	_skip(run, "boon0")
	run.enter("a1")
	run.finish_combat(0, 18)
	run.choose_reward(-1)
	a._on_node("ally0")
	var offer = run.state["offer"]
	check(a.last_support_panels.size() == offer["options"].size(), "one panel per offered champion")
	for i in range(offer["options"].size()):
		var cid = offer["options"][i]
		var panel = a.last_support_panels[i]
		check(panel["champion"] == cid, "panel for " + cid)
		var supports = run.db.champions[cid]["support_cards"].filter(func(x): return run.db.cards.has(x))
		check(panel["cards"].size() == supports.size(), "every support card shown for " + cid)
		for pair in offer["support_items"].get(cid, []):
			check(panel["cards"].any(func(x): return run.db.base_of(x) == pair[0] and x.contains(pair[1])), "support card shown with its item: " + str(pair))
	var panels = _all(ui).filter(func(n): return n.has_meta("support_champion") and not n.is_queued_for_deletion())
	check(panels.size() == offer["options"].size(), "framed panels drawn: %d" % panels.size())
	# Hovering a support card shows it large, with its item named in the details.
	var pair = offer["support_items"][offer["options"][0]][0]
	var widget = null
	for n in _all(panels[0]):
		if n is CardWidget and str(n.info.get("id", "")).contains(pair[1]):
			widget = n
	check(widget != null, "the armed card is a card widget in the panel")
	if widget != null:
		widget.mouse_entered.emit()
		check(ui.inspect_text.contains(run.db.items[pair[1]]["name"]), "hover names the item: " + ui.inspect_text)
		check(is_instance_valid(ui.inspect_panel) and ui.inspect_panel.visible, "hover shows the big preview")
		# Clicking a support card picks that champion.
		widget.pressed.emit()
		check(run.state["supports"] == [offer["options"][0]] and run.state["deck"].has(pair[0] + "@" + pair[1]), "clicking a card in the panel picks its champion")
	ui.abandon_run()
	ui.free()
	completed = true


func test_nightmare_enemy_stats_grow_with_powers():
	# The star powers thread's Nightmare tuning: enemy stats, effects and starting gems grow with powers held.
	var plain = _run(81)
	plain.state["powers"] = []
	for i in range(10):
		plain.state["powers"].append("base:x%d" % i)
	check(plain.enemy_power_growth() == 0.0, "off on a normal adventure")
	var NM = "base:adv_nightmare_ashen_road"
	check(db.adventures[NM].get("enemy_scaling", {}).has("stats_from_powers") and db.adventures["base:adv_nightmare_crown"].get("enemy_scaling", {}).has("stats_from_powers"), "on for both Nightmares")
	var run = _run(82, NM)
	run.state["powers"] = ["base:x0", "base:x1", "base:x2"]
	check(run.enemy_power_growth() == 0.0, "3 powers: below the 3.5 start")
	run.state["powers"].append_array(["base:x3", "base:x4", "base:x5", "base:x6"])   # 7 powers
	var x = run.enemy_power_growth()
	check(is_equal_approx(x, (7.0 - 3.5) / 4.0), "x = (powers - 3.5) / 4")
	var mult = run.enemy_power_mult(x)
	check(is_equal_approx(mult["unit_stats"], 1.0 + 0.9 * x) and is_equal_approx(mult["champion_stats"], 1.0 + 0.9 * x) and is_equal_approx(mult["effects"], 1.0 + 0.45 * x), "stats and effects multipliers")
	check(run.enemy_extra_gems(x) == 2, "two extra gems near full growth")
	for i in range(20):
		run.state["powers"].append("base:y%d" % i)
	check(is_equal_approx(run.enemy_power_growth(), 1.1), "capped at 1.1")
	run.state["powers"] = ["base:x0", "base:x1", "base:x2", "base:x3", "base:x4", "base:x5"]   # x = 0.625
	_stand_at(run, "boon0")
	run.enter("a1")
	var cfg = run.encounter_config()
	var gr = run.enemy_power_growth()
	check(cfg["enemy_power_growth"] == gr and is_equal_approx(cfg["enemy"]["power_mult"]["unit_stats"], 1.0 + 0.9 * gr), "battle config carries the multipliers")
	check(cfg["enemy"]["gems"] == 1 + int(round(2 * gr)), "extra starting gems")
	# It multiplies the Power Fantasy enemy numbers: Story keeps its 0.85.
	cfg["power_fantasy"] = "base:power_story"
	var game = Combat.new(db, 5)
	game.setup(cfg)
	check(is_equal_approx(game.players[1]["pf"]["unit_stats"], 0.85 * (1.0 + 0.9 * gr)), "Story enemy stats are multiplied, not replaced")
	check(is_equal_approx(game.players[0]["pf"]["unit_stats"], 1.0) or game.players[0]["pf"]["unit_stats"] > 1.0, "the player side is untouched by the enemy growth")
	check(game.players[1]["gems"] == int(cfg["enemy"]["gems"]) - 1, "the enemy starts with the extra gems")
	var ui = runner.make_adventure_ui()
	if ui.saves.load_run(ui.PROFILE) != null:
		ui.saves.delete_run(ui.PROFILE)
	ui.start_adventure(ADV, "base:champ_veyra", 83)   # a fresh profile has the Nightmare locked
	ui.run.state["adventure"] = NM
	ui.run.state["powers"] = run.state["powers"].duplicate()
	var text = ui.adventure_ui.node_details(ui.run.node("a1"))
	check(text.contains("Enemy grows with your powers: stats +56%, effects +28%, +1 starting mana"), "map details show the growth: " + text)
	check(Validator.new(db).validate("adventures", db.adventures[NM]).is_empty(), "Nightmare validates")
	completed = true
