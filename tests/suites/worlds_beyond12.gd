extends "res://tests/suite.gd"
# Worlds Beyond batch 12 (tools/beyond_batch12.py): three more Ashfall Frontier champions. Ezra (Lockup), Grady (Fuse)
# and Jed (Prospect). Art is checked by worlds_beyond.gd.
const ADV = "base:adv_ashen_road"
const KEYS = ["ezra", "grady", "jed"]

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

func test_beyond12_roster():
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
	completed = true

func test_beyond12_lockup_captures_the_weakest_enemy():
	var d = runner.bundled_db()
	var gm = game(d)
	put(gm, 1, "base:duelist")
	var small = put(gm, 1, "base:recruit")
	check(play(gm, "beyond:jail_deputy"), "Jail Deputy played")
	gm._settle()
	var deputy = gm.players[0]["board"].filter(func(u): return u["card"] == "beyond:jail_deputy")[0]
	check(gm.players[1]["board"].size() == 1, "one enemy is taken off the board")
	check(deputy.get("captured", []).size() == 1 and deputy["captured"][0]["uid"] == small["uid"], "the weakest one is in the cell")
	check(gm.players[0]["counters"].get("units_captured", 0) == 1, "1 capture counted")
	deputy["doomed"] = true
	gm._settle()
	check(gm.players[1]["board"].size() == 2, "it walks free when the deputy leaves")
	completed = true

func test_beyond12_fuse_burns_down_and_explodes():
	var d = runner.bundled_db()
	var gm = game(d)
	var foe = put(gm, 1, "base:duelist")
	var nexus = gm.players[1]["nexus"]
	check(play(gm, "beyond:tnt_crate"), "Crate played")
	gm._settle()
	var crate = gm.players[0]["board"].filter(func(u): return u["card"] == "beyond:tnt_crate")[0]
	check(gm.stacks_of(crate, "beyond:fuse") == 2, "Fuse 2: " + str(gm.stacks_of(crate, "beyond:fuse")) + " " + str(crate.get("stacks")) + str(crate["keywords"]))
	runner.end_round(gm)
	gm._settle()
	check(gm.stacks_of(crate, "beyond:fuse") == 1 and gm.players[0]["board"].has(crate), "one Fuse burns, still there")
	check(gm.players[1]["nexus"] == nexus, "no blast yet")
	runner.end_round(gm)
	gm._settle()
	check(not gm.players[0]["board"].any(func(u): return u["card"] == "beyond:tnt_crate"), "the crate is gone")
	check(gm.players[1]["nexus"] == nexus - 3, "the enemy Nexus takes its Power: " + str(nexus - gm.players[1]["nexus"]))
	check(foe["damage"] >= 3 or not gm.players[1]["board"].has(foe), "and so does the strongest enemy")
	check(gm.players[0]["counters"].get("blasts", 0) == 1, "1 blast counted")
	completed = true

func test_beyond12_prospect_digs_gold():
	var d = runner.bundled_db()
	var gm = game(d)
	put(gm, 0, "beyond:pack_mule")
	var brawler = put(gm, 0, "beyond:boomtown_brawler")
	var p0 = brawler["power"]
	runner.end_round(gm)
	gm._settle()
	check(gm.players[0]["hand"].has("beyond:gold_nugget"), "a Gold Nugget is dug up")
	check(gm.players[0]["counters"].get("nuggets", 0) == 1, "1 nugget counted")
	gm.players[0]["mana"] = 3
	check(play(gm, "beyond:gold_nugget", brawler["uid"]), "Gold Nugget played")
	gm._settle()
	check(gm.players[0]["mana"] == 4, "refills 1 mana: " + str(gm.players[0]["mana"]))
	check(gm.power_of(brawler) == p0 + 2, "+1|+0 from the nugget and +1|+0 from the Brawler: " + str(gm.power_of(brawler)))
	completed = true

func test_beyond12_light_the_fuse_makes_a_bomb():
	var d = runner.bundled_db()
	var gm = game(d)
	var mine = put(gm, 0, "base:recruit")
	var nexus = gm.players[1]["nexus"]
	var p0 = mine["power"]
	check(play(gm, "beyond:light_the_fuse", mine["uid"]), "Light the Fuse cast")
	gm._settle()
	check(gm.stacks_of(mine, "beyond:fuse") == 1, "Fuse 1")
	runner.end_round(gm)
	gm._settle()
	check(not gm.players[0]["board"].has(mine), "it explodes at the next Round Start")
	check(gm.players[1]["nexus"] == nexus - (p0 + 1), "for its Power: " + str(nexus - gm.players[1]["nexus"]))
	completed = true
