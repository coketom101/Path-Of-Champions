extends "res://tests/suite.gd"
# Star uniqueness pass (tools/star_uniqueness_pass.py, 2026-12-05): no star repeats another star's card, the new
# 4-stars and 6-stars do what they say. tools/star_audit.py (tests/test_star_audit.py) checks every champion.

func put(gm, p, id):
	return runner.put(gm, p, id)

func game(d, powers = []):
	var gm = Combat.new(d, 7)
	var filler = []
	for i in range(30):
		filler.append("base:recruit")
	gm.setup({"player": {"cards": filler, "powers": powers}, "enemy": {"cards": filler}})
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

func count_in_hand(gm, id):
	return gm.players[0]["hand"].filter(func(c): return gm.db.base_of(c) == id).size()

func test_stars_takumi_no_more_frames():
	var d = runner.bundled_db()
	var made = []
	for n in range(1, 7):
		var pw = d.powers["beyond:star_takumi_%d" % n]
		if n != 1 and JSON.stringify(pw["abilities"]).contains("beyond:training_frame"):
			made.append(n)
	check(made == [3], "only the 3-star (which replaces the 1-star) makes a Training Frame: " + str(made))
	completed = true

func test_stars_takumi_pilot_licence_and_squadron():
	var d = runner.bundled_db()
	var gm = game(d, ["beyond:star_takumi_4", "beyond:star_takumi_6"])
	check(play(gm, "base:recruit"), "ally played")
	gm._settle()
	var a = gm.players[0]["board"][0]
	check(a["keywords"].has("beyond:pilot"), "4-star: summoned allies become Pilots")
	check(play(gm, "base:recruit"), "second ally played")
	gm._settle()
	var b = gm.players[0]["board"][1]
	var pa = gm.power_of(a)
	check(play(gm, "beyond:training_frame", a["uid"]), "frame equipped")
	gm._settle()
	check(gm.players[0]["hand"].size() == 1, "Pilot drew a card: " + str(gm.players[0]["hand"].size()))
	var pb = gm.power_of(b)
	check(play(gm, "beyond:training_frame", b["uid"]), "second frame equipped")
	gm._settle()
	check(gm.power_of(a) >= pa + 1 + 1, "6-star: the first equipped ally grew when the second was equipped: " + str(gm.power_of(a)))
	check(gm.has_kw(a, "overwhelm") and gm.has_kw(b, "overwhelm"), "6-star: the squadron has Overwhelm")
	completed = true

func test_stars_hoshi_grand_seal_summons_the_kill():
	var d = runner.bundled_db()
	var gm = game(d, ["beyond:star_hoshi_6"])
	var mine = put(gm, 0, "base:duelist")
	var foe = put(gm, 1, "base:recruit")
	var before = gm.players[0]["board"].size()
	gm.priority = 0
	gm.players[0]["attack_token"] = true
	runner.fight(gm, mine, foe)
	gm._settle()
	check(gm.find_unit(foe["uid"]) == null, "the enemy died")
	var copies = gm.players[0]["board"].filter(func(u): return gm.db.base_of(u["card"]) == "base:recruit")
	check(copies.size() == 1, "6-star: a copy of the killed unit fights for you: " + str(gm.players[0]["board"].size() - before))
	completed = true

func test_stars_koharu_first_card_counts_twice():
	var d = runner.bundled_db()
	var gm = game(d, ["beyond:star_koharu_4"])
	var a = put(gm, 0, "base:recruit")
	check(play(gm, "beyond:quick_pass", a["uid"]), "first card")
	gm._settle()
	check(gm.players[0]["counters"].get("cards_played_round", 0) == 2, "4-star: the first card counts twice: "
		+ str(gm.players[0]["counters"].get("cards_played_round", 0)))
	completed = true

func test_stars_tokiko_rewinds_the_day():
	var d = runner.bundled_db()
	var gm = game(d, ["beyond:star_tokiko_6"])
	var a = put(gm, 0, "base:recruit")
	a["doomed"] = true
	gm._settle()
	check(gm.players[0]["board"].is_empty(), "the ally died")
	var full = gm.players[0]["max_nexus"]
	gm.damage_nexus(0, int(full / 2) + 1)
	gm._settle()
	check(gm.players[0]["nexus"] == full, "6-star: the Nexus is back to full: " + str(gm.players[0]["nexus"]) + "/" + str(full))
	check(gm.players[0]["board"].size() == 1, "and the dead ally is back")
	completed = true

func test_stars_reiko_unanimous_wins():
	var d = runner.bundled_db()
	var gm = game(d, ["beyond:star_reiko_6"])
	gm.players[0]["counters"]["votes"] = 30
	check(play(gm, "beyond:council_treasurer"), "Council ally played")
	gm._settle()
	check(gm.winner == 0, "6-star: 30 Council growths win the game")
	completed = true

func test_stars_starfall_capstones():
	var d = runner.bundled_db()
	# Kessa-9: the first Ephemeral ally each round is copied, and clones lose Ephemeral.
	var gm = game(d, ["beyond:star_kessa_5", "beyond:star_kessa_6"])
	check(play(gm, "beyond:vat_tender"), "Vat Tender played")
	gm._settle()
	var board = gm.players[0]["board"]
	check(board.size() >= 3, "5-star: the Ephemeral copy was copied again: " + str(board.size()))
	check(board.filter(func(u): return gm.has_kw(u, "ephemeral")).size() <= board.size() - 2,
		"6-star: two clones lost Ephemeral")
	# Oxx: 4 unspent mana at Round End swallows the strongest enemy.
	gm = game(d, ["beyond:star_oxx_6"])
	var big = put(gm, 1, "base:duelist")
	gm.players[0]["mana"] = 5
	runner.end_round(gm)
	gm._settle()
	check(gm.find_unit(big["uid"]) == null, "6-star: Oxx ate the strongest enemy")
	# Ul-Shen: Silence and Study the strongest enemy for free.
	gm = game(d, ["beyond:star_ulshen_6"])
	var foe = put(gm, 1, "base:duelist")
	runner.end_round(gm)
	gm._settle()
	check(gm.players[0]["hand"].any(func(c): return gm.db.base_of(c) == "base:duelist" and gm.card(c)["cost"] == 0),
		"6-star: a free copy of the strongest enemy: " + str(gm.players[0]["hand"]))
	check(foe.get("silenced", false) or gm.find_unit(foe["uid"]).get("silenced", false), "and it was Silenced")
	# Aunee: an 8-Power ally shines on the enemy Nexus at Round End.
	gm = game(d, ["beyond:star_aunee_6"])
	var star_u = put(gm, 0, "base:recruit")
	star_u["power"] = 9
	var nexus = gm.players[1]["nexus"]
	runner.end_round(gm)
	gm._settle()
	check(gm.players[1]["nexus"] <= nexus - 9, "6-star: 9 damage to the enemy Nexus: " + str(nexus - gm.players[1]["nexus"]))
	completed = true

func test_stars_velorrun_black_hole_chains():
	var d = runner.bundled_db()
	var gm = game(d, ["beyond:star_velorrun_6"])
	var a = put(gm, 1, "base:recruit")
	var b = put(gm, 1, "base:recruit")
	a["power"] = 0
	b["power"] = 1
	var nexus = gm.players[1]["nexus"]
	a["doomed"] = true
	gm._settle()
	check(gm.players[1]["nexus"] <= nexus - 2, "6-star: a collapse hits the enemy Nexus")
	check(gm.find_unit(b["uid"]) == null, "and Crushes the next enemy into collapse too")
	completed = true
