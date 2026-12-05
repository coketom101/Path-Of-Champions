extends "res://tests/suite.gd"
# Worlds Beyond batch 10 (tools/beyond_batch10.py): three more Hikari Academy champions. Koharu (Momentum), Takumi (Pilot)
# and Tokiko (Rewind). Art is checked by worlds_beyond.gd.
const ADV = "base:adv_ashen_road"
const KEYS = ["koharu", "takumi", "tokiko"]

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

func test_beyond10_roster():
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
	completed = true

func test_beyond10_momentum_counts_cards_played():
	var d = runner.bundled_db()
	var gm = game(d)
	put(gm, 0, "base:recruit")
	check(play(gm, "beyond:quick_pass", gm.players[0]["board"][0]["uid"]), "Quick Pass cast")
	gm._settle()
	check(play(gm, "beyond:warm_up", gm.players[0]["board"][0]["uid"]), "Warm-Up cast")
	gm._settle()
	check(play(gm, "beyond:first_year_runner"), "First-Year Runner played")
	gm._settle()
	var runner_u = gm.players[0]["board"].filter(func(u): return u["card"] == "beyond:first_year_runner")[0]
	check(runner_u["power"] == 4 and runner_u["health"] == 4, "two cards before it: 2|2 + 2|2 = 4|4: " + str(runner_u["power"]) + "|" + str(runner_u["health"]))
	check(gm.players[0]["counters"].get("momentum", 0) == 2, "2 Momentum counted")
	completed = true

func test_beyond10_pilot_grows_when_equipped():
	var d = runner.bundled_db()
	var gm = game(d)
	var cadet = put(gm, 0, "beyond:cadet_pilot")
	var p0 = cadet["power"]
	var hand0 = gm.players[0]["hand"].size()
	check(play(gm, "beyond:training_frame", cadet["uid"]), "Training Frame equipped")
	gm._settle()
	check(cadet["power"] == p0 + 1 and cadet["equip"] == "beyond:training_frame", "the Pilot gets +1|+1 when equipped")
	check(gm.players[0]["hand"].size() >= 1, "and draws 1")
	check(gm.players[0]["counters"].get("sorties", 0) == 1, "1 sortie counted")
	completed = true

func test_beyond10_rewind_returns_a_copy():
	var d = runner.bundled_db()
	var gm = game(d)
	var cat = put(gm, 0, "beyond:clockwork_cat")
	cat["doomed"] = true
	gm._settle()
	check(gm.players[0]["hand"].has("beyond:clockwork_cat"), "a copy returns to hand")
	check(gm.players[0]["counters"].get("rewinds", 0) == 1, "1 Rewind counted")
	gm.players[0]["counters"]["rewinds"] = 8
	gm.players[0]["hand"] = []
	var cat2 = put(gm, 0, "beyond:clockwork_cat")
	cat2["doomed"] = true
	gm._settle()
	check(not gm.players[0]["hand"].has("beyond:clockwork_cat"), "no more Rewinds after eight")
	completed = true
