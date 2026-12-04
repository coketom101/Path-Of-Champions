extends "res://tests/suite.gd"
# Expansion 1 batch 6 (tools/expansion1_batch6.py): Wenna Hushfoot (the Din: a shared meter, the Wyrm wakes at 20 on the
# player whose card tipped it) and Corisande Pike (Gambit: a secret call of the enemy's move, paid at Round End).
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

func play(gm, p, id, target = -1):
	gm.players[p]["hand"] = [id]
	gm.priority = p
	return gm.apply({"type": "play", "player": p, "index": 0, "target": target})

func test_batch6_roster():
	var d = runner.bundled_db()
	for key in ["wenna", "corisande"]:
		var cid = "expansion1:champ_" + key
		check(d.champions.has(cid), "champion " + cid)
		check(d.adventure_champions(d.adventures[ADV]).has(cid), key + " can take base adventures")
		var deck = d.deck_list(d.champions[cid]["starter_deck"])
		check(deck.size() >= 28 and deck.all(func(id): return d.cards.has(id)), key + " starter deck: " + str(deck.size()))
		var nodes = d.constellations["expansion1:const_" + key]["nodes"]
		check(nodes.filter(func(n): return n.get("kind") == "star" and not n["effect"].get("powers", []).is_empty()).size() == 6,
			key + " has six star powers")
	for kw in ["hushed", "clamour"]:
		check(d.keywords.has(kw), "keyword " + kw)
	completed = true

func test_din_sleeps_until_stirred():
	var d = runner.bundled_db()
	var gm = game(d)
	check(play(gm, 0, "base:troll"), "a card played")
	check(gm.din == -1, "no Din in battles without the Wyrm")
	completed = true

func test_din_counts_and_wakes_on_the_player_who_tipped_it():
	var d = runner.bundled_db()
	var gm = game(d)
	check(play(gm, 0, "expansion1:wenna"), "Wenna played")
	check(gm.din == 8, "Wenna stirs the Wyrm: Din 8 (%d)" % gm.din)
	gm.priority = 0
	check(play(gm, 0, "expansion1:tiptoe_courier"), "a Hushed card")
	check(gm.din == 8, "Hushed cards add no Din")
	gm.din = 16
	var a = runner.put(gm, 1, "base:troll")
	var b = runner.put(gm, 1, "base:recruit")
	var c3 = runner.put(gm, 1, "base:recruit")
	var nexus = gm.players[1]["nexus"]
	check(gm.din_wakes("base:troll") and not gm.din_wakes("expansion1:tiptoe_courier"), "din_wakes tells the AI which cards tip it")
	check(play(gm, 1, "base:troll"), "the enemy plays a 4-cost card")
	check(gm.players[1]["nexus"] == nexus - gm.WYRM_BITE, "the Wyrm bites the enemy Nexus for 6")
	check(a["stunned"] and gm.players[1]["board"].filter(func(x): return x["stunned"]).size() == 2 and not b["stunned"] and not c3["stunned"],
		"their two strongest units (the Trolls) are Stunned")
	check(gm.din == 0, "the Din starts again at 0")
	check(int(gm.players[0]["counters"].get("wyrm_feasts", 0)) == 1, "a feast for the other side")
	completed = true

func test_clamour_and_effects_cap():
	var d = runner.bundled_db()
	var gm = game(d)
	check(gm.din_of("expansion1:avalanche_horn") == 7, "Clamour 5 on a 2-cost card adds 7")
	Effects.run(gm, {"op": "din", "amount": 30}, {"player": 0})
	check(gm.din == gm.DIN_WAKE - 1, "effects push the Din to 19 at most, never waking the Wyrm")
	Effects.run(gm, {"op": "din", "amount": -4}, {"player": 0})
	check(gm.din == 15, "and can lower it")
	var foe = runner.put(gm, 1, "base:recruit")
	var nexus = gm.players[0]["nexus"]
	check(play(gm, 0, "expansion1:avalanche_horn", foe["uid"]), "Avalanche Horn cast")
	check(gm.players[0]["nexus"] < nexus, "your own Clamour can wake it on you")
	completed = true

func test_wenna_levels_and_restart():
	var d = runner.bundled_db()
	var gm = game(d)
	check(play(gm, 0, "expansion1:wenna"), "Wenna played")
	var wenna = on_side(gm, 0, "expansion1:wenna")[0]
	gm.din = 19
	check(play(gm, 1, "base:recruit"), "the enemy tips the Din")
	runner.end_round(gm)
	check(d.base_of(wenna["card"]) == "expansion1:wenna_2", "the Wyrm waking on the enemy levels Wenna: " + wenna["card"])
	check(int(gm.players[0]["counters"].get("din_restart", 0)) == 10, "level 2: the Din restarts at 10")
	gm.din = 19
	var hand = gm.players[0]["hand"].size()
	check(play(gm, 1, "base:recruit"), "the enemy tips it again")
	check(gm.din == 10, "the Din starts again at 10")
	check(gm.players[0]["hand"].size() >= hand + 2, "Wenna draws 2 when the Wyrm wakes on the enemy")
	completed = true

func test_ai_avoids_tipping_the_din():
	var d = runner.bundled_db()
	var gm = game(d)
	gm.din = 18
	var ai = AIPlayer.new("midrange", "normal")
	gm.players[1]["hand"] = ["base:recruit", "expansion1:tiptoe_courier"]
	gm.priority = 1
	var choice = ai.choose(gm, 1)
	check(not (choice.get("type", "") == "play" and gm.players[1]["hand"][choice["index"]] == "base:recruit"), "the AI does not play a card that wakes the Wyrm on itself: " + str(choice))
	completed = true

func test_gambit_calls_and_pays():
	var d = runner.bundled_db()
	var gm = game(d)
	check(play(gm, 0, "expansion1:read_the_field"), "Read the Field cast")
	check(not gm.choices.is_empty() and gm.choices[0]["kind"] == "gambit" and gm.choices[0]["options"].size() == 4, "a Gambit asks for a call")
	var call_unit = gm.choices[0]["options"].find("base:call_unit")
	check(gm.apply({"type": "choose", "player": 0, "index": call_unit}), "called: the enemy plays a unit")
	check(gm.players[0]["gambits"].size() == 1, "the call is kept for Round End")
	var hand = gm.players[0]["hand"].size()
	check(play(gm, 1, "base:recruit"), "the enemy plays a unit")
	runner.end_round(gm)
	check(int(gm.players[0]["counters"].get("insight", 0)) == 1, "the Gambit came true: 1 Insight")
	check(gm.players[0]["hand"].size() >= hand + 2, "and paid: draw 2 (plus the Round Start draw)")
	check(gm.players[0]["gambits"].is_empty(), "Gambits are settled at Round End")
	# a wrong call pays nothing
	var gm2 = game(d)
	play(gm2, 0, "expansion1:read_the_field")
	gm2.apply({"type": "choose", "player": 0, "index": gm2.choices[0]["options"].find("base:call_attack")})
	runner.end_round(gm2)
	check(int(gm2.players[0]["counters"].get("insight", 0)) == 0, "a call that did not come true pays nothing")
	# "quiet" pays when the enemy does nothing
	var gm3 = game(d)
	play(gm3, 0, "expansion1:read_the_field")
	gm3.apply({"type": "choose", "player": 0, "index": gm3.choices[0]["options"].find("base:call_quiet")})
	runner.end_round(gm3)
	check(int(gm3.players[0]["counters"].get("insight", 0)) == 1, "Quiet comes true when the enemy plays nothing")
	completed = true

func test_gambit_pays_its_source():
	var d = runner.bundled_db()
	var gm = game(d)
	check(play(gm, 0, "expansion1:feint_captain"), "Feint Captain played")
	gm.apply({"type": "choose", "player": 0, "index": gm.choices[0]["options"].find("base:call_quiet")})
	var cap = on_side(gm, 0, "expansion1:feint_captain")[0]
	runner.end_round(gm)
	check(gm.power_of(cap) == 4 and gm.health_of(cap) == 4, "the Captain's Gambit grants it +1|+1 (%d|%d)" % [gm.power_of(cap), gm.health_of(cap)])
	completed = true

func test_ai_reads_the_enemy():
	var d = runner.bundled_db()
	var gm = game(d)
	runner.put(gm, 1, "base:recruit")
	gm.players[1]["attack_token"] = true
	check(AIPlayer.gambit_call(gm, 0) == "base:call_attack", "an enemy with the attack token and units: Attack")
	gm.players[1]["attack_token"] = false
	gm.players[1]["hand"] = []
	check(AIPlayer.gambit_call(gm, 0) == "base:call_quiet", "an enemy with no cards: Quiet")
	completed = true

func test_corisande_levels():
	var d = runner.bundled_db()
	var gm = game(d)
	check(play(gm, 0, "expansion1:corisande"), "Corisande played")
	var cor = on_side(gm, 0, "expansion1:corisande")[0]
	for i in range(6):
		while not gm.choices.is_empty() and gm.phase != "over":
			gm.apply({"type": "choose", "player": gm.choices[0]["player"], "index": gm.choices[0]["options"].find("base:call_quiet") if gm.choices[0]["kind"] == "gambit" else 0})
		if d.base_of(cor["card"]) != "expansion1:corisande":
			break
		runner.end_round(gm)
	check(d.base_of(cor["card"]) == "expansion1:corisande_2", "4 Insight level Corisande: " + cor["card"])
	completed = true

func test_ai_plays_both_starters():
	var d = runner.bundled_db()
	var sim = BatchSim.new(d)
	for key in ["wenna", "corisande"]:
		sim.add_matchup({"deck": "expansion1:starter_" + key, "level": "normal"}, {"deck": "base:starter_veyra", "level": "normal"}, 2, 1)
	sim.run_all()
	var s = sim.stats()
	check(s["games"] == 4 and s["stalls"] == 0, "starter games finish: " + str(s))
	check(s["avg_rounds"] >= 4.0, "games last a few rounds: %.1f" % s["avg_rounds"])
	completed = true
