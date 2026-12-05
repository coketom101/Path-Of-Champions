extends "res://tests/suite.gd"
# Worlds Beyond batch 8 (tools/beyond_batch8.py): three more Moonward Isles champions. Sumi (Inked), Daigo (Drumbeat)
# and Hisoka (Gust). Art is checked by worlds_beyond.gd.
const ADV = "base:adv_ashen_road"
const KEYS = ["sumi", "daigo", "hisoka"]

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

func test_beyond8_roster():
	var d = runner.bundled_db()
	for key in KEYS:
		var cid = "beyond:champ_" + key
		check(d.champions.has(cid), "champion " + cid)
		var ch = d.champions.get(cid, {})
		check(ch.get("region", "") == "The Moonward Isles", key + " is from the Moonward Isles")
		check(d.adventure_champions(d.adventures[ADV]).has(cid), key + " can take base adventures")
		var deck = d.deck_list(ch["starter_deck"])
		check(deck.size() >= 24 and deck.all(func(id): return d.cards.has(id)), key + " starter deck: " + str(deck.size()))
		check(d.relics.has(ch["signature_relic"]), key + " signature relic")
		var stars = d.powers.values().filter(func(pw): return pw.get("champion", "") == cid and pw.get("kind", "") == "star_power")
		check(stars.size() == 6, key + " has six star powers")
		check(d.cards.values().filter(func(c): return c.get("champion_spell_of", "") == ch["card"]).size() == 1, key + " champion spell")
	completed = true

func test_beyond8_inked_grows_on_spells():
	var d = runner.bundled_db()
	var gm = game(d)
	var sumi = put(gm, 0, "beyond:sumi")
	var p0 = sumi["power"]
	check(play(gm, "beyond:flowing_stroke", sumi["uid"]), "Flowing Stroke cast")
	gm._settle()
	var sketches = gm.players[0]["board"].filter(func(u): return u["card"] == "beyond:ink_sketch")
	check(sketches.size() >= 1, "the spell paints an Ink Sketch: " + str(sketches.size()))
	check(sumi["power"] >= p0 + 1, "Inked Sumi grows when you cast a spell")
	check(gm.players[0]["counters"].get("ink_grown", 0) >= 1, "Inked growth counted")
	completed = true

func test_beyond8_drumbeat_spent_on_attack():
	var d = runner.bundled_db()
	var gm = game(d)
	check(play(gm, "beyond:taiko_apprentice"), "Taiko Apprentice played")
	var drummer = gm.players[0]["board"][0]
	check(gm.stacks_of(drummer, "beyond:drumbeat") == 2, "it beats 2 Drumbeats on itself")
	var nexus = gm.players[1]["nexus"]
	gm.priority = 0
	runner.fight(gm, drummer, null)
	check(gm.stacks_of(drummer, "beyond:drumbeat") == 0, "attacking spends every Drumbeat")
	check(gm.players[0]["counters"].get("beats_spent", 0) == 2, "2 beats counted")
	check(gm.players[1]["nexus"] == nexus - 3, "the 1|2 hits for 3 with two beats: " + str(nexus - gm.players[1]["nexus"]))
	completed = true

func test_beyond8_gust_recalls_weakest_enemy():
	var d = runner.bundled_db()
	var gm = game(d)
	put(gm, 1, "base:troll")
	var small = put(gm, 1, "base:recruit")
	check(play(gm, "beyond:kite_runner"), "Kite Runner played")
	check(gm.find_unit(small["uid"]) == null, "the weakest enemy is blown away")
	check(gm.players[1]["hand"].has("base:recruit"), "back to its owner's hand")
	check(gm.players[0]["counters"].get("gusted", 0) == 1, "1 Gust counted")
	completed = true
