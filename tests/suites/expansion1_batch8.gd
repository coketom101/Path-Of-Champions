extends "res://tests/suite.gd"
# Expansion 1 batch 8 (tools/expansion1_batch8.py): Kesh Thrumhollow (Cadence: a card is On the Beat when it has the
# same type as the card played in that place last round; 3 in a round is a Drumroll) and Almer Turnwheel (the Wheel
# of seasons turns each Round Start; cards check the season).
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

func play(gm, id, target = -1):
	gm.players[0]["hand"].append(id)
	gm.priority = 0
	gm.players[0]["mana"] = 10
	var ok = gm.apply({"type": "play", "player": 0, "index": gm.players[0]["hand"].size() - 1, "target": target})
	if gm.stack.size() > 0:
		gm.apply({"type": "pass", "player": gm.priority})
	return ok

func test_batch8_roster():
	var d = runner.bundled_db()
	for key in ["kesh", "almer"]:
		var cid = "expansion1:champ_" + key
		check(d.champions.has(cid), "champion " + cid)
		check(d.adventure_champions(d.adventures[ADV]).has(cid), key + " can take base adventures")
		var deck = d.deck_list(d.champions[cid]["starter_deck"])
		check(deck.size() >= 28 and deck.all(func(id): return d.cards.has(id)), key + " starter deck: " + str(deck.size()))
		var nodes = d.constellations["expansion1:const_" + key]["nodes"]
		check(nodes.filter(func(n): return n.get("kind") == "star" and not n["effect"].get("powers", []).is_empty()).size() == 6,
			key + " has six star powers")
		check(d.cards.has("expansion1:" + key + "_3"), key + " has a final form")
	completed = true

func test_cadence_beats():
	var d = runner.bundled_db()
	var gm = game(d)
	gm.players[0]["song_last"] = ["unit", "spell"]
	gm.players[0]["song"] = []
	check(gm.would_be_on_beat(0, d.cards["base:recruit"]), "a unit first matches last round's first card")
	check(not gm.would_be_on_beat(0, d.cards["base:bolt"]), "a spell first does not")
	play(gm, "base:recruit")
	check(gm.players[0]["on_beat"] and int(gm.players[0]["counters"].get("beats", 0)) == 1, "first card On the Beat")
	play(gm, "base:recruit")
	check(not gm.players[0]["on_beat"], "a unit where a spell was is off the beat")
	check(int(gm.players[0]["counters"].get("beats", 0)) == 1, "no Beat counted")
	play(gm, "base:recruit")
	check(not gm.players[0]["on_beat"], "past the end of last round's song nothing is On the Beat")
	# the song carries over at Round Start
	gm._start_round()
	check(gm.players[0]["song_last"] == ["unit", "unit", "unit"] and gm.players[0]["song"].is_empty(), "the song rolls over: " + str(gm.players[0]["song_last"]))
	completed = true

func test_drumroll_and_wild():
	var d = runner.bundled_db()
	var gm = game(d)
	var kesh = runner.put(gm, 0, "expansion1:kesh")
	var p0 = kesh["power"]
	gm.players[0]["song_last"] = ["spell"]
	gm.players[0]["counters"]["beat_wild"] = 1
	var foe = runner.put(gm, 1, "base:troll")
	play(gm, "expansion1:hammer_the_skins", foe["uid"])
	check(int(gm.players[0]["counters"].get("beat_wild", 0)) == 0, "Change of Tempo's wild beat is used up")
	check(foe["damage"] == 3, "Hammer the Skins On the Beat deals 3: " + str(foe["damage"]))
	check(kesh["power"] == p0 + 1, "Kesh grows +1|+0 on each Beat")
	gm.players[0]["counters"]["beat_wild"] = 2
	gm.players[0]["attack_token"] = false
	play(gm, "base:recruit")
	play(gm, "base:recruit")
	check(int(gm.players[0]["counters"].get("drumrolls", 0)) == 1, "three Beats in a round make a Drumroll")
	check(gm.players[0]["attack_token"], "Kesh's Drumroll Rallies")
	check(kesh["power"] == p0 + 3, "Kesh grew on all three")
	# off the beat: Hammer deals 1
	var gm2 = game(d)
	var foe2 = runner.put(gm2, 1, "base:troll")
	gm2.players[0]["song_last"] = ["unit"]
	play(gm2, "expansion1:hammer_the_skins", foe2["uid"])
	check(foe2["damage"] == 1, "off the beat Hammer deals 1")
	completed = true

func test_kesh_levels():
	var d = runner.bundled_db()
	var gm = game(d)
	var kesh = runner.put(gm, 0, "expansion1:kesh")
	gm.players[0]["counters"]["beats"] = 4
	gm.players[0]["song_last"] = ["unit"]
	play(gm, "base:recruit")
	check(d.base_of(kesh["card"]) == "expansion1:kesh_2", "5 Beats level Kesh: " + kesh["card"])
	gm.players[0]["counters"]["beats"] = 13
	gm.players[0]["song"] = []
	gm.players[0]["song_last"] = ["unit"]
	play(gm, "base:recruit")
	check(d.base_of(kesh["card"]) == "expansion1:kesh_3", "14 Beats: final form")
	completed = true

func test_seasons_wheel():
	var d = runner.bundled_db()
	var gm = game(d)
	check(gm.season == -1, "the Wheel starts unturned")
	gm._start_round()
	check(gm.season == -1 and int(gm.players[0]["counters"].get("seasons_turned", 0)) == 0, "it does not turn before it starts")
	Effects.run(gm, {"op": "season"}, {"player": 0})
	check(gm.season == 0, "started in Spring")
	check(Effects.condition(gm, {"type": "season_is", "season": "spring"}, {"player": 0}), "season_is spring")
	Effects.run(gm, {"op": "season", "amount": 1}, {"player": 0})
	check(gm.season == 1, "Turn of the Year turns it to Summer")
	gm._start_round()
	check(gm.season == 2 and int(gm.players[0]["counters"].get("seasons_turned", 0)) == 2, "Round Start turns it to Autumn")
	gm.season = 3
	gm._start_round()
	check(gm.season == 0, "Winter wraps to Spring")
	var copy = gm.clone()
	check(copy.season == gm.season, "clones keep the season")
	completed = true

func test_almer_seasons_in_play():
	var d = runner.bundled_db()
	var gm = game(d)
	play(gm, "expansion1:almer")
	check(gm.season == 0, "Almer starts the Wheel when summoned")
	check(on_side(gm, 0, "expansion1:wheel_sprout").size() == 1, "and summons a Wheel Sprout")
	var foe = runner.put(gm, 1, "base:troll")
	# Spring -> Summer at Round Start: Almer grows +1|+1 for the turn, and Summer gives allies +1|+1 this round
	var almer = on_side(gm, 0, "expansion1:almer")[0]
	var pw = almer["power"]
	gm._start_round()
	check(gm.season == 1 and almer["power"] == pw + 1, "Almer grows when the Wheel turns")
	check(gm.power_of(almer) == pw + 2, "Summer buffs allies: %d -> %d" % [pw, gm.power_of(almer)])
	# Autumn -> Winter: Frostbite the strongest enemy
	gm.season = 2
	gm._start_round()
	gm._settle()
	check(gm.season == 3, "Winter")
	check(gm.power_of(foe) == 0, "Winter Frostbites the strongest enemy")
	check(d.base_of(almer["card"]) == "expansion1:almer", "2 turns: not levelled yet")
	# Spring: two Wheel Sprouts, and the third turn levels Almer
	gm._start_round()
	gm._settle()
	check(on_side(gm, 0, "expansion1:wheel_sprout").size() == 3, "Spring summons two Wheel Sprouts")
	check(d.base_of(almer["card"]) == "expansion1:almer_2", "3 turns level Almer: " + almer["card"])
	completed = true

func test_season_cards():
	var d = runner.bundled_db()
	var gm = game(d)
	gm.season = 0
	play(gm, "expansion1:spring_sower")
	check(on_side(gm, 0, "expansion1:wheel_sprout").size() == 3, "Spring Sower in Spring: three Sprouts")
	gm.season = 1
	play(gm, "expansion1:spring_sower")
	check(on_side(gm, 0, "expansion1:wheel_sprout").size() == 4, "out of Spring: one Sprout")
	gm.season = 2
	var hand = gm.players[0]["hand"].size()
	play(gm, "expansion1:harvest_feast")
	check(gm.players[0]["hand"].size() == hand + 3, "Harvest Feast in Autumn draws 3")
	gm.season = 1
	hand = gm.players[0]["hand"].size()
	play(gm, "expansion1:harvest_feast")
	check(gm.players[0]["hand"].size() == hand + 1, "out of Autumn it draws 1")
	completed = true

func test_batch8_ai_games():
	var d = runner.bundled_db()
	var sim = BatchSim.new(d)
	for key in ["kesh", "almer"]:
		sim.add_matchup({"deck": "expansion1:starter_" + key, "level": "normal"}, {"deck": "base:starter_veyra", "level": "normal"}, 2, 1)
	sim.run_all()
	var s = sim.stats()
	check(s["games"] == 4 and s["stalls"] == 0, "starter games finish: " + str(s))
	completed = true
