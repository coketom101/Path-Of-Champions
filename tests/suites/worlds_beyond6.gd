extends "res://tests/suite.gd"
# Worlds Beyond batch 6 (tools/beyond_batch6.py): three more Starfall champions. Vel-Orrun (Crush: enemies lose Power for
# good and collapse at 0), Oxx (Hunger: unspent mana at Round End) and Kessa-9 (Clone the first follower played each round).
# Art is checked by worlds_beyond.gd.
const ADV = "base:adv_ashen_road"
const KEYS = ["velorrun", "oxx", "kessa"]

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

func test_beyond6_roster():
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

func test_beyond6_crush_and_collapse():
	var d = runner.bundled_db()
	var gm = game(d)
	var foe = put(gm, 1, "base:recruit")
	check(play(gm, "beyond:event_horizon", foe["uid"]), "Event Horizon cast")
	gm.apply({"type": "pass", "player": 1})
	check(gm.find_unit(foe["uid"]) == null, "a 2-Power enemy crushed twice collapses")
	check(gm.players[0]["counters"].get("collapsed", 0) == 1, "1 collapse counted")
	var troll = put(gm, 1, "base:troll")
	check(play(gm, "beyond:graviton_sentry"), "Graviton Sentry played")
	check(gm.find_unit(troll["uid"]) != null and gm.power_of(troll) == 2, "the strongest enemy loses 1 Power for good: " + str(gm.power_of(troll)))
	check(gm.players[0]["counters"].get("crushed", 0) == 2, "crushes counted")
	completed = true

func test_beyond6_oxx_feeds_on_unspent_mana():
	var d = runner.bundled_db()
	var gm = game(d)
	var oxx = put(gm, 0, "beyond:oxx")
	gm.players[0]["mana"] = 2
	runner.end_round(gm)
	check(gm.power_of(oxx) == 4, "2 unspent mana: +2|+2 (" + str(gm.power_of(oxx)) + ")")
	check(gm.players[0]["counters"].get("hunger", 0) == 2, "2 mana eaten")
	completed = true

func test_beyond6_kessa_clones_first_follower():
	var d = runner.bundled_db()
	var gm = game(d)
	put(gm, 0, "beyond:kessa")
	check(play(gm, "base:troll"), "a follower played")
	var trolls = gm.players[0]["board"].filter(func(u): return u["card"] == "base:troll")
	check(trolls.size() == 2, "it is cloned: " + str(trolls.size()))
	check(trolls.filter(func(u): return gm.has_kw(u, "ephemeral")).size() == 1, "the clone is Ephemeral")
	check(play(gm, "base:recruit"), "a second follower played")
	check(gm.players[0]["board"].filter(func(u): return u["card"] == "base:recruit").size() == 1, "only the first follower each round is cloned")
	check(gm.players[0]["counters"].get("clones", 0) == 1, "1 clone counted")
	completed = true
