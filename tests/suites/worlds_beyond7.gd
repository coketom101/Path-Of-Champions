extends "res://tests/suite.gd"
# Worlds Beyond batch 7 (tools/beyond_batch7.py): the last three Starfall champions. Ul-Shen (Study), Vrell (Hive) and Aunee (Ascend).
# Art is checked by worlds_beyond.gd.
const ADV = "base:adv_ashen_road"
const KEYS = ["ulshen", "vrell", "aunee"]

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

func test_beyond7_roster():
	var d = runner.bundled_db()
	for key in KEYS:
		var cid = "beyond:champ_" + key
		check(d.champions.has(cid), "champion " + cid)
		var ch = d.champions.get(cid, {})
		check(ch.get("region", "") == "The Starfall", key + " is from the Starfall")
		check(d.adventure_champions(d.adventures[ADV]).has(cid), key + " can take base adventures")
		var deck = d.deck_list(ch["starter_deck"])
		check(deck.size() >= 24 and deck.all(func(id): return d.cards.has(id)), key + " starter deck: " + str(deck.size()))
		check(d.relics.has(ch["signature_relic"]), key + " signature relic")
		var stars = d.powers.values().filter(func(pw): return pw.get("champion", "") == cid and pw.get("kind", "") == "star_power")
		check(stars.size() == 6, key + " has six star powers")
		check(d.cards.values().filter(func(c): return c.get("champion_spell_of", "") == ch["card"]).size() == 1, key + " champion spell")
	completed = true

func test_beyond7_study_copies_enemies():
	var d = runner.bundled_db()
	var gm = game(d)
	put(gm, 1, "base:troll")
	check(play(gm, "beyond:ulshen"), "Ul-Shen played")
	check(gm.players[0]["hand"].has("base:troll"), "a copy of the strongest enemy comes to hand: " + str(gm.players[0]["hand"]))
	check(gm.players[0]["counters"].get("studied", 0) == 1, "1 Study counted")
	check(gm.has_kw(gm.players[0]["board"].filter(func(u): return u["card"] == "beyond:ulshen")[0], "beyond:study"), "Ul-Shen has the Study keyword")
	completed = true

func test_beyond7_hive_passes_on_keywords():
	var d = runner.bundled_db()
	var gm = game(d)
	put(gm, 0, "beyond:vrell")
	var other = put(gm, 0, "base:recruit")
	var drone = put(gm, 0, "beyond:leech_drone")
	drone["doomed"] = true
	gm._settle()
	check(gm.has_kw(other, "lifesteal") and gm.has_kw(other, "beyond:hive"), "a dead Leech Drone passes Lifesteal (and Hive) to every ally")
	check(gm.players[0]["counters"].get("inherited", 0) == 1, "1 inheritance counted")
	completed = true

func test_beyond7_ascend_at_six_power():
	var d = runner.bundled_db()
	var gm = game(d)
	put(gm, 0, "beyond:aunee")
	var big = put(gm, 0, "base:troll")
	big["power"] = 6
	runner.end_round(gm)
	check(gm.has_kw(big, "elusive") and gm.has_kw(big, "beyond:ascended"), "an ally with 6+ Power Ascends at Round End")
	check(gm.players[0]["counters"].get("ascended", 0) == 1, "1 Ascension counted")
	completed = true
