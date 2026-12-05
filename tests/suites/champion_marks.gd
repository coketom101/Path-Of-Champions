extends "res://tests/suite.gd"
# Every champion has a Champion Mark of its own (tools/champion_marks.py, 2026-12-05): it loads, only its champion can
# carry it, it plays a whole bot battle without engine errors, and a few marks do exactly what they say.
const Marks = preload("res://src/progression/marks.gd")
const Progression = preload("res://src/progression/progression.gd")
const SaveSystem = preload("res://src/save/save_system.gd")
const Effects = preload("res://src/engine/effects.gd")

var _bundled = null

func bdb():
	if _bundled == null:
		_bundled = runner.bundled_db()
	return _bundled

func game(d, powers = []):
	var gm = Combat.new(d, 7)
	var filler = []
	for i in range(30):
		filler.append("base:recruit")
	gm.setup({"player": {"cards": filler, "powers": powers}, "enemy": {"cards": filler}})
	gm.apply({"type": "mulligan", "player": 0, "indices": []})
	gm.apply({"type": "mulligan", "player": 1, "indices": []})
	for pl in gm.players:
		pl["hand"] = []
		pl["gems"] = 10
		pl["mana"] = 10
	return gm

func play(gm, id, target = -1):
	gm.players[0]["hand"] = [id]
	gm.priority = 0
	return gm.apply({"type": "play", "player": 0, "index": 0, "target": target})

func mark_power(d, champ):
	var m = Marks.new(d, Progression.new(d, SaveSystem.new().new_profile("t")))
	var mid = m.own_mark(champ)
	return d.marks[mid]["power"] if mid != "" else ""

func test_every_champion_has_its_own_mark():
	var d = bdb()
	var m = Marks.new(d, Progression.new(d, SaveSystem.new().new_profile("t")))
	var powers = {}
	for cid in d.champions:
		var mid = m.own_mark(cid)
		check(mid != "", cid + " has a mark of its own")
		if mid == "":
			continue
		check(d.powers.has(d.marks[mid]["power"]), mid + ": its power loads")
		check(not powers.has(d.marks[mid]["power"]), mid + ": its power is its own")
		powers[d.marks[mid]["power"]] = cid
		check(m.ids_for(cid)[0] == mid, cid + ": its own mark comes first")
	check(powers.size() == d.champions.size(), "one mark per champion: %d of %d" % [powers.size(), d.champions.size()])
	completed = true

func test_every_mark_plays_a_bot_battle():
	var d = bdb()
	var fired = 0
	var played = 0
	var ids = d.champions.keys()
	ids.sort()
	for cid in ids:
		var pw = mark_power(d, cid)
		var deck = d.champions[cid].get("starter_deck", "")
		if pw == "" or not d.decks.has(deck):
			continue
		var g = Combat.new(d, 17)
		g.setup({"player": {"deck": deck, "powers": [pw]}, "enemy": {"deck": "base:starter_veyra"}})
		var bots = [AIPlayer.new("midrange"), AIPlayer.new("aggressive")]
		var steps = 0
		while g.phase != "over" and g.error == "" and steps < 2500:
			steps += 1
			var p = g.priority
			if g.phase == "mulligan":
				p = 0 if not g.players[0]["mulligan_done"] else 1
			if not g.choices.is_empty():
				p = int(g.choices[0].get("player", p))
			if not g.apply(bots[p].choose(g, p)):
				check(false, "%s: illegal AI action in %s" % [cid, g.phase])
				break
		check(g.error == "", "%s: no engine error with its mark (%s)" % [cid, g.error])
		played += 1
		for key in g.players[0]["uses"]:
			if str(key).begins_with(pw + ":"):
				fired += 1
				break
	check(played == d.champions.size(), "every champion played: %d" % played)
	# Some marks wait for a rare moment (round 7, half Nexus, a Gambit), so not every one fires in one battle.
	check(fired >= played * 3 / 4, "most marks fired in their battle: %d of %d" % [fired, played])
	completed = true

func test_mark_veyra_rewards_surviving_damage():
	var d = bdb()
	var gm = game(d, [mark_power(d, "base:champ_veyra")])
	var u = runner.put(gm, 0, "base:duelist")
	var nexus = gm.players[0]["nexus"]
	gm.players[0]["nexus"] = nexus - 3
	var pw = gm.power_of(u)
	Effects.run_list(gm, [{"op": "damage", "target": "chosen", "amount": 1}], {"player": 1, "source": -1, "target": u["uid"]})
	gm._settle()
	check(gm.power_of(u) == pw + 1, "Veyra's mark: the ally that survived got +1|+0")
	check(gm.players[0]["nexus"] == nexus - 2, "and the Nexus healed 1")
	completed = true

func test_mark_kessa_keeps_the_first_ephemeral():
	var d = bdb()
	var gm = game(d, [mark_power(d, "beyond:champ_kessa")])
	var eph = d.cards.keys().filter(func(id): return d.cards[id].get("type", "") == "unit" and d.cards[id].get("keywords", []).has("ephemeral") and not d.cards[id].get("champion", false) and int(d.cards[id].get("cost", 9)) <= 3)
	check(not eph.is_empty(), "an Ephemeral unit to play")
	check(play(gm, eph[0]), "played " + eph[0])
	gm._settle()
	var u = gm.players[0]["board"][-1]
	check(not gm.has_kw(u, "ephemeral"), "Kessa's mark: the first Ephemeral ally each round loses Ephemeral")
	check(play(gm, eph[0]), "a second one")
	gm._settle()
	check(gm.has_kw(gm.players[0]["board"][-1], "ephemeral"), "only the first one each round")
	completed = true

func test_mark_teremun_and_linnet_hit_the_enemy_side():
	var d = bdb()
	var gm = Combat.new(d, 7)
	var filler = []
	for i in range(30):
		filler.append("base:recruit")
	gm.setup({"player": {"cards": filler, "powers": [mark_power(d, "beyond:champ_teremun"), mark_power(d, "beyond:champ_linnet")]}, "enemy": {"cards": filler}})
	gm.apply({"type": "mulligan", "player": 0, "indices": []})
	gm.apply({"type": "mulligan", "player": 1, "indices": []})
	var dolls = gm.players[1]["board"].filter(func(u): return d.base_of(u["card"]) == "beyond:cursed_doll")
	check(dolls.size() == 1, "Linnet's mark: a Cursed Doll on the enemy side at Round Start")
	var taxed = 0
	for i in range(gm.players[1]["hand"].size()):
		var cid = gm.players[1]["hand"][i]
		d.materialize(cid)
		if int(d.cards[cid]["cost"]) > int(d.cards[d.base_of(cid)]["cost"]):
			taxed += 1
	check(taxed >= 1, "Teremun's mark: the enemy hand costs more: %d" % taxed)
	completed = true

func test_mark_lio_echoes_from_round_three():
	var d = bdb()
	var gm = game(d, [mark_power(d, "base:champ_lio")])
	var foe = runner.put(gm, 1, "base:duelist")
	var hp = gm.health_of(foe)
	gm.round_num = 2
	check(play(gm, "base:spark", foe["uid"]), "Spark in round 2")
	gm._settle()
	check(gm.health_of(foe) == hp - 1, "no echo before round 3")
	gm.round_num = 3
	check(play(gm, "base:spark", foe["uid"]), "Spark in round 3")
	gm._settle()
	check(gm.health_of(foe) <= hp - 3 or gm.find_unit(foe["uid"]) == null, "round 3: cast again")
	completed = true
