extends "res://tests/suite.gd"
# Worlds Beyond batch 11 (tools/beyond_batch11.py): Hikari Academy's last three champions. Ayame (Detention), Kyo (Psi)
# and Reiko (Council). Art is checked by worlds_beyond.gd.
const ADV = "base:adv_ashen_road"
const KEYS = ["ayame", "kyo", "reiko"]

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

func test_beyond11_roster():
	var d = runner.bundled_db()
	for key in KEYS:
		var cid = "beyond:champ_" + key
		check(d.champions.has(cid), "champion " + cid)
		var ch = d.champions.get(cid, {})
		check(ch.get("region", "") == "Hikari Academy", key + " is from Hikari Academy")
		check(d.adventure_champions(d.adventures[ADV]).has(cid), key + " can take base adventures")
		var deck = d.deck_list(ch["starter_deck"])
		check(deck.size() >= 24 and deck.all(func(id): return d.cards.has(id)), key + " starter deck: " + str(deck.size()))
		check(d.relics.has(ch["signature_relic"]), key + " signature relic")
		var stars = d.powers.values().filter(func(pw): return pw.get("champion", "") == cid and pw.get("kind", "") == "star_power")
		check(stars.size() == 6, key + " has six star powers")
		check(d.cards.values().filter(func(c): return c.get("champion_spell_of", "") == ch["card"]).size() == 1, key + " champion spell")
	var hikari = d.champions.values().filter(func(ch): return ch.get("region", "") == "Hikari Academy")
	check(hikari.size() == 10, "Hikari Academy has ten champions: " + str(hikari.size()))
	completed = true

func test_beyond11_detention_stuns_next_round():
	var d = runner.bundled_db()
	var gm = game(d)
	var foe = put(gm, 1, "base:recruit")
	check(play(gm, "beyond:late_slip", foe["uid"]), "Late Slip cast")
	gm._settle()
	check(foe["keywords"].has("beyond:detention"), "the enemy has Detention")
	check(gm.players[0]["counters"].get("detentions", 0) == 1, "1 Detention given")
	check(not foe.get("stunned", false), "not Stunned yet")
	runner.end_round(gm)
	gm._settle()
	check(foe.get("stunned", false), "Round Start: Stunned")
	check(not foe["keywords"].has("beyond:detention"), "and Detention is gone")
	check(gm.players[0]["counters"].get("detained", 0) == 1, "the giver counts the served Detention")
	runner.end_round(gm)
	gm._settle()
	check(not foe.get("stunned", false), "free again the round after")
	completed = true

func test_beyond11_psi_weakens_the_strongest_enemy():
	var d = runner.bundled_db()
	var gm = game(d)
	var big = put(gm, 1, "base:duelist")
	var p0 = gm.power_of(big)
	check(play(gm, "beyond:spoon_bender"), "Spoon Bender played")
	gm._settle()
	check(gm.power_of(big) == max(0, p0 - 2), "the strongest enemy gets -2|-0: " + str(gm.power_of(big)))
	check(gm.players[0]["counters"].get("psi", 0) == 1, "1 Psi counted")
	completed = true

func test_beyond11_council_grows_together():
	var d = runner.bundled_db()
	var gm = game(d)
	var first = put(gm, 0, "beyond:council_secretary")
	var p0 = first["power"]
	check(play(gm, "beyond:council_treasurer"), "Council Treasurer played")
	gm._settle()
	check(first["power"] == p0 + 1, "the other Council ally gets +1|+1")
	var treasurer = gm.players[0]["board"].filter(func(u): return u["card"] == "beyond:council_treasurer")[0]
	check(treasurer["power"] == 1, "the new one does not count itself: " + str(treasurer["power"]))
	check(gm.players[0]["counters"].get("votes", 0) == 1, "1 vote counted")
	check(play(gm, "beyond:council_vice_president"), "Vice-President played")
	gm._settle()
	check(first["power"] == p0 + 2 and treasurer["power"] == 2, "both earlier Council allies grow")
	check(gm.players[0]["counters"].get("votes", 0) == 3, "3 votes counted")
	completed = true
