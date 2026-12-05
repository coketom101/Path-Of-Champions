extends "res://tests/suite.gd"
# Worlds Beyond batch 16 (tools/beyond_batch16.py): four more Gilded Necropolis champions. Mereku (Canopic),
# Ashenti (Shroud), Nebkhet (Monument) and Saphiri (Solar). Art is checked by worlds_beyond.gd.
const ADV = "base:adv_ashen_road"
const KEYS = ["mereku", "ashenti", "nebkhet", "saphiri"]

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

func test_beyond16_roster():
	var d = runner.bundled_db()
	for key in KEYS:
		var cid = "beyond:champ_" + key
		check(d.champions.has(cid), "champion " + cid)
		var ch = d.champions.get(cid, {})
		check(ch.get("region", "") == "The Gilded Necropolis", key + " is from The Gilded Necropolis")
		check(d.adventure_champions(d.adventures[ADV]).has(cid), key + " can take base adventures")
		var deck = d.deck_list(ch["starter_deck"])
		check(deck.size() >= 24 and deck.all(func(id): return d.cards.has(id)), key + " starter deck: " + str(deck.size()))
		check(d.relics.has(ch["signature_relic"]), key + " signature relic")
		var stars = d.powers.values().filter(func(pw): return pw.get("champion", "") == cid and pw.get("kind", "") == "star_power")
		check(stars.size() == 6, key + " has six star powers")
		check(d.cards.values().filter(func(c): return c.get("champion_spell_of", "") == ch["card"]).size() == 1, key + " champion spell")
	completed = true

func test_beyond16_canopic_jar_on_death():
	var d = runner.bundled_db()
	var gm = game(d)
	var u = put(gm, 0, "beyond:embalmer_apprentice")
	u["doomed"] = true
	gm._settle()
	check(gm.players[0]["hand"].has("beyond:canopic_jar"), "a Canopic Jar in hand: " + str(gm.players[0]["hand"]))
	var ally = put(gm, 0, "base:recruit")
	var p0 = ally["power"]
	gm.players[0]["hand"] = ["beyond:canopic_jar"]
	gm.priority = 0
	check(gm.apply({"type": "play", "player": 0, "index": 0, "target": ally["uid"]}), "jar opened")
	gm._settle()
	check(ally["power"] == p0 + 2, "+2|+1 from the jar")
	check(gm.players[0]["counters"].get("jars", 0) == 1, "1 jar counted")
	completed = true

func test_beyond16_shroud_weakens_the_strongest_enemy():
	var d = runner.bundled_db()
	var gm = game(d)
	var big = put(gm, 1, "beyond:desert_colossus")
	put(gm, 1, "base:recruit")
	var p0 = big["power"]
	check(play(gm, "beyond:sand_wraith"), "Sand Wraith played")
	gm._settle()
	check(big["power"] == p0 - 2, "the strongest enemy gets -2|-0: " + str(big["power"]))
	check(gm.players[0]["counters"].get("shrouded", 0) == 1, "1 shroud counted")
	completed = true

func test_beyond16_monument_and_solar_at_round_start():
	var d = runner.bundled_db()
	var gm = game(d)
	put(gm, 0, "beyond:little_obelisk")
	var friend = put(gm, 0, "beyond:quarry_worker")
	put(gm, 0, "beyond:sun_acolyte")
	var p0 = friend["power"]
	runner.end_round(gm)
	gm._settle()
	check(friend["power"] >= p0 + 1, "Monument grows the strongest other ally: " + str(friend["power"]))
	check(gm.players[0]["counters"].get("monuments", 0) == 1, "1 monument counted")
	check(gm.players[0]["spell_mana"] >= 1, "Solar gives spell mana: " + str(gm.players[0]["spell_mana"]))
	completed = true
