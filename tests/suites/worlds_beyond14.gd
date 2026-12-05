extends "res://tests/suite.gd"
# Worlds Beyond batch 14 (tools/beyond_batch14.py): three more Gaslit Veil champions. Linnet (Cursed Dolls for the
# enemy), Thale (Clue) and Edmund (Feral). Art is checked by worlds_beyond.gd.
const ADV = "base:adv_ashen_road"
const KEYS = ["linnet", "thale", "edmund"]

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

func test_beyond14_roster():
	var d = runner.bundled_db()
	for key in KEYS:
		var cid = "beyond:champ_" + key
		check(d.champions.has(cid), "champion " + cid)
		var ch = d.champions.get(cid, {})
		check(ch.get("region", "") == "The Gaslit Veil", key + " is from The Gaslit Veil")
		check(d.adventure_champions(d.adventures[ADV]).has(cid), key + " can take base adventures")
		var deck = d.deck_list(ch["starter_deck"])
		check(deck.size() >= 24 and deck.all(func(id): return d.cards.has(id)), key + " starter deck: " + str(deck.size()))
		check(d.relics.has(ch["signature_relic"]), key + " signature relic")
		var stars = d.powers.values().filter(func(pw): return pw.get("champion", "") == cid and pw.get("kind", "") == "star_power")
		check(stars.size() == 6, key + " has six star powers")
		check(d.cards.values().filter(func(c): return c.get("champion_spell_of", "") == ch["card"]).size() == 1, key + " champion spell")
	completed = true

func test_beyond14_dolls_go_to_the_enemy_and_hurt_them():
	var d = runner.bundled_db()
	var gm = game(d)
	var nexus = gm.players[1]["nexus"]
	check(play(gm, "beyond:gift_box"), "Gift Box cast")
	gm._settle()
	var dolls = gm.players[1]["board"].filter(func(u): return u["card"] == "beyond:cursed_doll")
	check(dolls.size() == 1, "the enemy gets a Cursed Doll")
	check(gm.players[0]["board"].is_empty(), "not you")
	var doll = dolls[0]
	check(gm.has_kw(doll, "cant_block") and gm.has_kw(doll, "vulnerable"), "it can't block and is Vulnerable")
	check(gm.players[0]["counters"].get("dolls_gifted", 0) == 1, "1 doll gifted")
	runner.end_round(gm)
	gm._settle()
	check(gm.players[1]["nexus"] == nexus - 1, "Round Start: it hurts its own Nexus: " + str(nexus - gm.players[1]["nexus"]))
	check(gm.players[0]["counters"].get("curses", 0) == 1, "the giver counts the curse")
	completed = true

func test_beyond14_marionette_grows_when_a_doll_breaks():
	var d = runner.bundled_db()
	var gm = game(d)
	var mar = put(gm, 0, "beyond:marionette")
	var p0 = mar["power"]
	var doll = put(gm, 1, "beyond:cursed_doll")
	doll["doomed"] = true
	gm._settle()
	check(mar["power"] == p0 + 1, "+1|+1 when an enemy Cursed Doll dies")
	completed = true

func test_beyond14_clue_counts_strikes():
	var d = runner.bundled_db()
	var gm = game(d)
	var hound = put(gm, 0, "beyond:bloodhound")
	put(gm, 1, "base:recruit")
	gm.players[0]["attack_token"] = true
	gm.attacking_player = 0
	gm.priority = 0
	check(gm.apply({"type": "attack", "player": 0, "attackers": [{"attacker": hound["uid"]}]}), "attack declared")
	var foe = gm.players[1]["board"][0]
	gm.apply({"type": "block", "player": 1, "blocks": {str(hound["uid"]): foe["uid"]}})
	for i in range(6):
		if gm.phase == "over":
			break
		gm.apply({"type": "pass", "player": gm.priority})
	gm._settle()
	check(gm.players[0]["counters"].get("clues", 0) >= 1, "a strike gives a Clue: " + str(gm.players[0]["counters"].get("clues", 0)))
	completed = true

func test_beyond14_feral_grows_when_it_survives():
	var d = runner.bundled_db()
	var gm = game(d)
	var wolf = put(gm, 0, "beyond:moor_hound")
	var p0 = wolf["power"]
	check(play(gm, "beyond:silver_scratch", wolf["uid"]), "Silver Scratch cast")
	gm._settle()
	check(wolf["power"] == p0 + 3, "+2|+1 from the spell and +1|+1 from Feral: " + str(wolf["power"]))
	check(gm.players[0]["counters"].get("frenzy", 0) == 1, "1 frenzy counted")
	completed = true
