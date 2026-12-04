extends "res://tests/suite.gd"
# Expansion 1 batch 5 (tools/expansion1_batch5.py): Agathe Gloamwick (Fickle: units cross to the side with fewer units at
# Round Start) and Dorrit Glasswright (Reflect: a Vulnerable copy on the enemy's board that pays out its stats when it dies).
const BatchSim = preload("res://src/sim/batch_sim.gd")
const Effects = preload("res://src/engine/effects.gd")
const ADV = "base:adv_ashen_road"

func game(d, seed_value = 7):
	var gm = Combat.new(d, seed_value)
	var filler = []
	for i in range(30):
		filler.append("base:recruit")
	gm.setup({"player": {"cards": filler}, "enemy": {"cards": filler}})
	gm.apply({"type": "mulligan", "player": 0, "indices": []})
	gm.apply({"type": "mulligan", "player": 1, "indices": []})
	for pl in gm.players:
		pl["hand"] = []
		pl["gems"] = 10
		pl["mana"] = 10
	return gm

func on_side(gm, p, base_id):
	return gm.players[p]["board"].filter(func(x): return gm.db.base_of(x["card"]) == base_id)

func test_batch5_roster():
	var d = runner.bundled_db()
	for key in ["agathe", "dorrit"]:
		var cid = "expansion1:champ_" + key
		check(d.champions.has(cid), "champion " + cid)
		check(d.adventure_champions(d.adventures[ADV]).has(cid), key + " can take base adventures")
		var deck = d.deck_list(d.champions[cid]["starter_deck"])
		check(deck.size() >= 28 and deck.all(func(id): return d.cards.has(id)), key + " starter deck: " + str(deck.size()))
		check(d.relics.has(d.champions[cid]["signature_relic"]), key + " signature relic")
		var nodes = d.constellations["expansion1:const_" + key]["nodes"]
		check(nodes.filter(func(n): return n.get("kind") == "star" and not n["effect"].get("powers", []).is_empty()).size() == 6,
			key + " has six star powers")
	check(d.keywords.has("fickle") and d.keywords.has("reflect"), "new keywords")
	completed = true

func test_fickle_crosses_to_the_smaller_side():
	var d = runner.bundled_db()
	var gm = game(d)
	var wisp = runner.put(gm, 0, "expansion1:fen_wisp")
	runner.put(gm, 1, "base:recruit")
	runner.end_round(gm)
	check(wisp["owner"] == 0, "equal sides: the Fickle unit stays")
	runner.put(gm, 0, "base:recruit")
	runner.end_round(gm)
	check(wisp["owner"] == 1 and gm.players[1]["board"].has(wisp), "2 against 1: the Fickle unit crosses over")
	check(not gm.has_kw(wisp, "fickle"), "and stops being Fickle")
	check(int(gm.players[1]["counters"].get("units_joined", 0)) == 1, "units_joined counts for the new side")
	runner.put(gm, 1, "base:recruit")
	runner.end_round(gm)
	check(wisp["owner"] == 1, "it defects only once")
	completed = true

func test_fickle_anchor_and_welcome():
	var d = runner.bundled_db()
	var gm = game(d)
	# Agathe welcomes units that cross over
	runner.put(gm, 0, "expansion1:agathe")
	var mite = runner.put(gm, 1, "expansion1:bog_mite")
	runner.put(gm, 1, "base:recruit")
	runner.end_round(gm)
	check(mite["owner"] == 0, "the Bog Mite wanders over to Agathe")
	check(gm.power_of(mite) == 3 and gm.health_of(mite) == 3, "Agathe's welcome: +2|+2 (%d|%d)" % [gm.power_of(mite), gm.health_of(mite)])
	# the anchor: with Agathe on board, her own Fickle units stay even when she is ahead
	var gm2 = game(d)
	runner.put(gm2, 0, "expansion1:agathe_2")
	var wisp = runner.put(gm2, 0, "expansion1:fen_wisp")
	runner.end_round(gm2)
	check(wisp["owner"] == 0 and gm2.has_kw(wisp, "fickle"), "fickle_anchor keeps Fickle units home")
	check(on_side(gm2, 1, "expansion1:bog_mite").size() >= 1, "levelled Agathe sends a Bog Mite to the enemy at Round Start")
	completed = true

func test_marsh_lantern_lures():
	var d = runner.bundled_db()
	var gm = game(d)
	var weak = runner.put(gm, 1, "base:recruit")
	runner.put(gm, 1, "base:troll")
	gm.players[0]["hand"] = ["expansion1:marsh_lantern"]
	gm.priority = 0
	check(runner.play_on(gm), "Marsh Lantern played")
	check(gm.has_kw(weak, "fickle"), "the enemy's weakest unit is Fickle")
	completed = true

func test_side_summons():
	var d = runner.bundled_db()
	var gm = game(d)
	gm.players[0]["hand"] = ["expansion1:bog_gift"]
	gm.priority = 0
	check(runner.play_on(gm), "Bog Gift cast")
	check(on_side(gm, 1, "expansion1:bog_mite").size() == 2 and on_side(gm, 0, "expansion1:bog_mite").is_empty(), "two mites on the enemy side")
	# "fewer": the side with fewer units gets the wisps (ties: your own)
	var gm2 = game(d)
	runner.put(gm2, 0, "base:recruit")
	Effects.run(gm2, {"op": "summon", "card": "expansion1:fen_wisp", "count": 3, "side": "fewer"}, {"player": 0})
	check(on_side(gm2, 1, "expansion1:fen_wisp").size() == 3, "enemy had fewer units: the wisps go there")
	Effects.run(gm2, {"op": "summon", "card": "expansion1:fen_wisp", "count": 1, "side": "fewer"}, {"player": 0})
	check(on_side(gm2, 0, "expansion1:fen_wisp").size() == 1, "now you have fewer: the wisp is yours")
	completed = true

func test_whispered_promise_turns_an_enemy():
	var d = runner.bundled_db()
	var gm = game(d)
	var foe = runner.put(gm, 1, "base:troll")
	runner.put(gm, 1, "base:recruit")
	runner.put(gm, 1, "base:recruit")
	gm.players[0]["hand"] = ["expansion1:whispered_promise"]
	gm.priority = 0
	check(runner.play_on(gm, foe["uid"]), "Whispered Promise cast on an enemy")
	gm.apply({"type": "pass", "player": 1})
	check(gm.has_kw(foe, "fickle"), "the enemy is Fickle")
	runner.end_round(gm)
	check(foe["owner"] == 0, "it crosses over to you at Round Start")
	completed = true

func test_reflect_and_shatter():
	var d = runner.bundled_db()
	var gm = game(d)
	gm.players[0]["hand"] = ["expansion1:silvered_footman"]
	gm.priority = 0
	var hand_before = gm.players[0]["hand"].size()
	check(runner.play_on(gm), "Silvered Footman played")
	var foot = on_side(gm, 0, "expansion1:silvered_footman")[0]
	var refl = on_side(gm, 1, "base:reflection")
	check(refl.size() == 1, "a Reflection on the enemy's board")
	var r = refl[0]
	check(gm.power_of(r) == 3 and gm.health_of(r) == 1 and gm.has_kw(r, "vulnerable"), "glass copy: the Footman's Power, 1 Health, Vulnerable")
	check(Effects.targets(gm, "enemy_reflections", {"player": 0}) == [r["uid"]], "enemy_reflections finds it")
	check(Effects.targets(gm, "enemy_reflections", {"player": 1}).is_empty(), "only for the side that cast it")
	var hand = gm.players[0]["hand"].size()
	Effects.run(gm, {"op": "damage", "target": "enemy_reflections", "amount": 1}, {"player": 0})
	gm._check_deaths()
	check(not gm.players[1]["board"].has(r), "the Reflection shatters")
	check(gm.power_of(foot) == 6 and gm.health_of(foot) == 4, "the Footman gains its own stats again (%d|%d)" % [gm.power_of(foot), gm.health_of(foot)])
	check(gm.players[0]["hand"].size() == hand + 1, "and you draw 1")
	check(int(gm.players[0]["counters"].get("reflections_shattered", 0)) == 1, "reflections_shattered counts")
	completed = true

func test_reflections_do_not_reflect():
	var d = runner.bundled_db()
	var gm = game(d)
	var u = runner.put(gm, 0, "base:recruit")
	var r = gm.reflect(u)
	check(r != null and r["owner"] == 1, "reflect puts a copy on the enemy's side")
	check(gm.reflect(r) == null, "a Reflection never casts its own")
	# a full enemy board: no Reflection
	var gm2 = game(d)
	for i in range(gm2.MAX_BOARD):
		runner.put(gm2, 1, "base:recruit")
	check(gm2.reflect(runner.put(gm2, 0, "base:recruit")) == null, "no room, no Reflection")
	completed = true

func test_dorrit_levels():
	var d = runner.bundled_db()
	var gm = game(d)
	gm.players[0]["hand"] = ["expansion1:dorrit"]
	gm.priority = 0
	check(runner.play_on(gm), "Dorrit played")
	var dorrit = on_side(gm, 0, "expansion1:dorrit")[0]
	for i in range(3):
		if i > 0:
			gm.reflect(runner.put(gm, 0, "base:recruit"))
		Effects.run(gm, {"op": "damage", "target": "enemy_reflections", "amount": 9}, {"player": 0})
		gm._check_deaths()
	check(int(gm.players[0]["counters"].get("reflections_shattered", 0)) == 3, "three shattered")
	runner.end_round(gm)
	check(d.base_of(dorrit["card"]) == "expansion1:dorrit_2", "Dorrit levels after 3 Reflections shatter: " + dorrit["card"])
	check(on_side(gm, 1, "base:reflection").size() >= 1, "levelled Dorrit: the weakest ally casts a Reflection at Round Start")
	completed = true

func test_dorrit_final_form_small_reflections():
	var d = runner.bundled_db()
	var gm = game(d)
	var dorrit = runner.put(gm, 0, "expansion1:dorrit_2")
	gm._level_up(dorrit, "expansion1:dorrit_3")
	gm._resolve_events()
	var big = runner.put(gm, 0, "base:troll")
	if d.base_of(dorrit["card"]) == "expansion1:dorrit_3":
		var r = gm.reflect(big)
		check(gm.power_of(r) == 1 and gm.health_of(r) == 1, "final form: Reflections are 1|1")
		check(r["pays"] == [gm.power_of(big), gm.health_of(big)], "but still pay out full stats")
	else:
		check(false, "Dorrit reached her final form: " + dorrit["card"])
	completed = true

func test_ai_plays_both_starters():
	var d = runner.bundled_db()
	var sim = BatchSim.new(d)
	for key in ["agathe", "dorrit"]:
		sim.add_matchup({"deck": "expansion1:starter_" + key, "level": "normal"}, {"deck": "base:starter_veyra", "level": "normal"}, 2, 1)
	sim.run_all()
	var s = sim.stats()
	check(s["games"] == 4 and s["stalls"] == 0, "starter games finish: " + str(s))
	check(s["avg_rounds"] >= 4.0, "games last a few rounds: %.1f" % s["avg_rounds"])
	completed = true
