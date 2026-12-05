extends "res://tests/suite.gd"
# Worlds Beyond batch 3 (tools/beyond_batch3.py): The Ashfall Frontier. Silas (Rounds, a stacking keyword fired on attack),
# Ada (Bounty, a harmful keyword whose poster collects) and Hettie (random Tonic spells). Art is checked by worlds_beyond.gd.
const ADV = "base:adv_ashen_road"
const KEYS = ["silas", "ada", "hettie"]

func put(gm, p, id):
	return runner.put(gm, p, id)

func end_round(gm):
	runner.end_round(gm)

func fight(gm, a, b = null):
	runner.fight(gm, a, b)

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

func test_beyond3_roster():
	var d = runner.bundled_db()
	for key in KEYS:
		var cid = "beyond:champ_" + key
		check(d.champions.has(cid), "champion " + cid)
		var ch = d.champions.get(cid, {})
		check(ch.get("region", "") == "The Ashfall Frontier", key + " is from the Ashfall Frontier")
		check(d.adventure_champions(d.adventures[ADV]).has(cid), key + " can take base adventures")
		var deck = d.deck_list(ch["starter_deck"])
		check(deck.size() >= 24 and deck.all(func(id): return d.cards.has(id)), key + " starter deck: " + str(deck.size()))
		check(d.relics.has(ch["signature_relic"]), key + " signature relic")
		var stars = d.powers.values().filter(func(pw): return pw.get("champion", "") == cid and pw.get("kind", "") == "star_power")
		check(stars.size() == 6, key + " has six star powers")
		check(d.cards.values().filter(func(c): return c.get("champion_spell_of", "") == ch["card"]).size() == 1, key + " champion spell")
	check(d.keywords.get("beyond:rounds", {}).get("stacking", false), "Rounds stack")
	check(d.keywords.get("beyond:bounty", {}).get("harmful", false), "Bounty is harmful")
	completed = true

func test_beyond3_rounds_fire_on_attack():
	var d = runner.bundled_db()
	var gm = game(d)
	check(play(gm, "beyond:silas"), "Silas played")
	var silas = gm.players[0]["board"][0]
	check(gm.stacks_of(silas, "beyond:rounds") == 3, "he loads 3 Rounds: " + str(gm.stacks_of(silas, "beyond:rounds")))
	var foe = put(gm, 1, "base:troll")
	gm.priority = 0
	fight(gm, silas, null)
	check(gm.stacks_of(silas, "beyond:rounds") == 0, "attacking fires every Round")
	check(gm.players[0]["counters"].get("shots_fired", 0) == 3, "3 shots counted")
	check(gm.find_unit(foe["uid"]) == null or foe["damage"] >= 3, "the only enemy took the shots")
	completed = true

func test_beyond3_bounty_collects_for_the_poster():
	var d = runner.bundled_db()
	var gm = game(d)
	var foe = put(gm, 1, "base:recruit")
	check(play(gm, "beyond:wanted_poster", foe["uid"]), "Wanted Poster cast")
	check(gm.has_kw(foe, "beyond:bounty") and gm.has_kw(foe, "vulnerable"), "Bounty and Vulnerable posted")
	var hand0 = gm.players[0]["hand"].size()
	var hand1 = gm.players[1]["hand"].size()
	gm.players[0]["hand"] = ["base:bolt"]
	gm.priority = 0
	check(gm.apply({"type": "play", "player": 0, "index": 0, "target": foe["uid"]}), "bolt cast")
	gm.apply({"type": "pass", "player": 1})
	check(gm.find_unit(foe["uid"]) == null, "the wanted unit died")
	check(gm.players[0]["hand"].size() == hand0 + 1, "the poster collects a card")
	check(gm.players[1]["hand"].size() == hand1, "the owner draws nothing")
	check(gm.players[0]["counters"].get("bounties", 0) == 1, "a bounty collected")
	completed = true

func test_beyond3_ada_posts_and_levels():
	var d = runner.bundled_db()
	var gm = game(d)
	put(gm, 1, "base:recruit")
	var big = put(gm, 1, "base:troll")
	check(play(gm, "beyond:ada"), "Ada played")
	gm.players[0]["counters"]["bounties"] = 3
	end_round(gm)
	check(gm.has_kw(big, "beyond:bounty"), "Round Start: Bounty on the strongest enemy")
	check(gm.players[0]["board"].any(func(u): return u["card"] == "beyond:ada_2"), "3 bounties level Ada")
	completed = true

func test_beyond3_hettie_brews_tonics():
	var d = runner.bundled_db()
	var gm = game(d)
	check(play(gm, "beyond:hettie"), "Hettie played")
	var tonics = gm.players[0]["hand"].filter(func(id): return d.cards.get(d.base_of(id), {}).get("subtypes", []).has("tonic"))
	check(tonics.size() == 1, "she brews a Tonic: " + str(gm.players[0]["hand"]))
	var tester = put(gm, 0, "beyond:tonic_tester")
	check(play(gm, "beyond:fizzy_tonic"), "a Tonic is drunk")
	check(gm.players[0]["counters"].get("tonics", 0) == 1, "counted")
	check(gm.power_of(tester) == 2 and gm.health_of(tester) == 3, "the Tonic Tester grows")
	completed = true
