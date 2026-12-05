extends "res://tests/suite.gd"
# Worlds Beyond batch 13 (tools/beyond_batch13.py): the Ashfall Frontier's last four champions. Mae (Quickdraw),
# Wren (Stampede), Odessa (Venom) and Hosea (Rails). Art is checked by worlds_beyond.gd.
const ADV = "base:adv_ashen_road"
const KEYS = ["mae", "wren", "odessa", "hosea"]

func put(gm, p, id):
	return runner.put(gm, p, id)

func game(d):
	var gm = Combat.new(d, 7)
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

func play(gm, id, target = -1):
	gm.players[0]["hand"] = [id]
	gm.priority = 0
	return gm.apply({"type": "play", "player": 0, "index": 0, "target": target})

func test_beyond13_roster():
	var d = runner.bundled_db()
	for key in KEYS:
		var cid = "beyond:champ_" + key
		check(d.champions.has(cid), "champion " + cid)
		var ch = d.champions.get(cid, {})
		check(ch.get("region", "") == "The Ashfall Frontier", key + " is from The Ashfall Frontier")
		check(d.adventure_champions(d.adventures[ADV]).has(cid), key + " can take base adventures")
		var deck = d.deck_list(ch["starter_deck"])
		check(deck.size() >= 24 and deck.all(func(id): return d.cards.has(id)), key + " starter deck: " + str(deck.size()))
		check(d.relics.has(ch["signature_relic"]), key + " signature relic")
		var stars = d.powers.values().filter(func(pw): return pw.get("champion", "") == cid and pw.get("kind", "") == "star_power")
		check(stars.size() == 6, key + " has six star powers")
		check(d.cards.values().filter(func(c): return c.get("champion_spell_of", "") == ch["card"]).size() == 1, key + " champion spell")
	var frontier = d.champions.values().filter(func(ch): return ch.get("region", "") == "The Ashfall Frontier")
	check(frontier.size() == 10, "The Ashfall Frontier has ten champions: " + str(frontier.size()))
	completed = true

func test_beyond13_quickdraw_shoots_on_arrival():
	var d = runner.bundled_db()
	var gm = game(d)
	var small = put(gm, 1, "base:recruit")
	put(gm, 1, "base:duelist")
	check(play(gm, "beyond:trick_shooter"), "Trick Shooter played")
	gm._settle()
	check(small["damage"] == 1 or not gm.players[1]["board"].has(small), "the weakest enemy is shot")
	check(gm.players[0]["counters"].get("shots", 0) == 1, "1 shot counted")
	completed = true

func test_beyond13_stampede_pumps_attackers():
	var d = runner.bundled_db()
	var gm = game(d)
	var horse = put(gm, 0, "beyond:wild_mustang")
	var other = put(gm, 0, "base:recruit")
	var p0 = gm.power_of(other)
	gm.players[0]["attack_token"] = true
	gm.attacking_player = 0
	gm.priority = 0
	check(gm.apply({"type": "attack", "player": 0, "attackers": [{"attacker": horse["uid"]}, {"attacker": other["uid"]}]}), "attack declared")
	gm._settle()
	check(gm.power_of(other) == p0 + 1, "the other attacker gets +1|+0: " + str(gm.power_of(other)))
	check(gm.players[0]["counters"].get("stampedes", 0) == 1, "1 stampede counted")
	completed = true

func test_beyond13_venom_bites_when_attacking():
	var d = runner.bundled_db()
	var gm = game(d)
	var foe = put(gm, 1, "base:duelist")
	check(play(gm, "beyond:snakebite", foe["uid"]), "Snakebite cast")
	gm._settle()
	check(gm.stacks_of(foe, "beyond:venom") == 2, "2 Venom")
	check(gm.players[0]["counters"].get("envenomed", 0) == 2, "2 Venom counted")
	var before = foe["damage"]
	gm.players[1]["attack_token"] = true
	gm.attacking_player = 1
	gm.priority = 1
	check(gm.apply({"type": "attack", "player": 1, "attackers": [{"attacker": foe["uid"]}]}), "the poisoned enemy attacks")
	gm._settle()
	check(foe["damage"] >= before + 2 or not gm.players[1]["board"].has(foe), "and takes 2 from its Venom")
	completed = true

func test_beyond13_rails_cut_costs():
	var d = runner.bundled_db()
	var gm = game(d)
	put(gm, 0, "beyond:survey_crew")
	runner.end_round(gm)
	gm._settle()
	gm.players[0]["hand"] = ["beyond:iron_horse", "base:recruit"]
	runner.end_round(gm)
	gm._settle()
	var horse = gm.players[0]["hand"].filter(func(id): return d.base_of(id) == "beyond:iron_horse")
	check(horse.size() == 1 and gm.card(horse[0])["cost"] == 6, "the Iron Horse costs 1 less: " + str(horse))
	check(gm.players[0]["counters"].get("track", 0) >= 2, "track counted")
	completed = true
