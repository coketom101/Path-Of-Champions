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

func test_stars_hoshi_grand_seal_makes_the_copy_free():
	var d = runner.bundled_db()
	var gm = game(d, ["beyond:star_hoshi_6"])
	var mine = put(gm, 0, "base:duelist")
	mine["keywords"].append("beyond:seal")
	var foe = put(gm, 1, "base:recruit")
	gm.priority = 0
	gm.players[0]["attack_token"] = true
	runner.fight(gm, mine, foe)
	gm._settle()
	check(gm.find_unit(foe["uid"]) == null, "the enemy died")
	var copies = gm.players[0]["hand"].filter(func(c): return gm.db.base_of(c) == "base:recruit")
	check(copies.size() == 1, "Seal: a copy of the killed unit in hand: " + str(gm.players[0]["hand"]))
	if copies.size() == 1:
		gm.db.materialize(copies[0])
		var info = gm.db.cards[copies[0]]
		check(int(info["cost"]) == 0, "6-star: the sealed copy costs 0: " + str(info["cost"]))
		check(int(info["power"]) == int(d.cards["base:recruit"]["power"]) + 1, "6-star: and has +1|+1")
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

func test_stars_ashfall_capstones():
	var d = runner.bundled_db()
	# Grady: every follower you summon gets a bomb.
	var gm = game(d, ["beyond:star_grady_6"])
	check(play(gm, "base:recruit"), "recruit played")
	gm._settle()
	var u = gm.players[0]["board"][0]
	check(gm.stacks_of(u, "beyond:fuse") == 3, "6-star: Fuse 3 strapped on: " + str(gm.stacks_of(u, "beyond:fuse")))
	# Hosea: a 6-cost unit smashes the strongest enemy.
	gm = game(d, ["beyond:star_hosea_6"])
	var foe = put(gm, 1, "base:recruit")
	check(play(gm, "beyond:iron_horse"), "Iron Horse played")
	gm._settle()
	check(gm.find_unit(foe["uid"]) == null, "6-star: the train runs the enemy over")
	# Hettie: the third Tonic in a round powers everyone up.
	gm = game(d, ["beyond:star_hettie_6"])
	var ally = put(gm, 0, "base:recruit")
	var p0 = gm.power_of(ally)
	var tonics = d.cards.values().filter(func(c): return c.get("subtypes", []).has("tonic") and c.get("target", null) == null)
	check(tonics.size() >= 1, "a Tonic with no target: " + str(tonics.size()))
	for i in range(3):
		check(play(gm, tonics[0]["id"]), "Tonic %d" % (i + 1))
		gm._settle()
	check(gm.power_of(ally) >= p0 + 2 and gm.has_kw(ally, "quick_attack"), "6-star: +2|+2 and Quick Attack after 3 Tonics")
	# Odessa: a Venomous strongest enemy is Stunned at Round Start.
	gm = game(d, ["beyond:star_odessa_6"])
	var snake = put(gm, 1, "base:duelist")
	gm.add_stacks(snake, "beyond:venom", 2)
	runner.end_round(gm)
	gm._settle()
	check(snake.get("stunned", false), "6-star: paralysed")
	check(gm.stacks_of(snake, "beyond:venom") == 4, "and 2 more Venom: " + str(gm.stacks_of(snake, "beyond:venom")))
	completed = true

func test_stars_wren_counts_attackers():
	var d = runner.bundled_db()
	var gm = game(d, ["beyond:star_wren_4"])
	var a = put(gm, 0, "base:recruit")
	var b = put(gm, 0, "base:recruit")
	var c = put(gm, 0, "base:recruit")
	gm.priority = 0
	gm.players[0]["attack_token"] = true
	var hand = gm.players[0]["hand"].size()
	check(gm.apply({"type": "attack", "player": 0, "attackers": [{"attacker": a["uid"]}, {"attacker": b["uid"]}, {"attacker": c["uid"]}]}), "three attack")
	gm._settle()
	check(gm.players[0]["hand"].size() == hand + 1, "4-star: attacking with 3 draws 1")
	completed = true

func test_stars_necropolis_capstones():
	var d = runner.bundled_db()
	# Teremun: Round End interest on every card the enemy holds, once 3 cards are tithed.
	var gm = game(d, ["beyond:star_teremun_6"])
	gm.players[1]["hand"] = ["base:recruit", "base:recruit", "base:recruit"]
	gm._count(0, "tithed", 3)
	var nx = gm.players[1]["nexus"]
	runner.end_round(gm)
	gm._settle()
	check(gm.players[1]["nexus"] <= nx - 3, "6-star: 3 cards in hand, 3 interest: " + str(nx - gm.players[1]["nexus"]))
	# Nefrekka: a refusal re-wraps the ally.
	gm = game(d, ["beyond:star_nefrekka_6"])
	var mummy = put(gm, 0, "base:recruit")
	mummy["keywords"].append("deathless")
	mummy["damage"] = 99
	gm._settle()
	check(gm.find_unit(mummy["uid"]) != null, "it refused to die")
	check(gm.has_kw(mummy, "deathless"), "6-star: Deathless again")
	# Nebkhet: a wall marches to war.
	gm = game(d, ["beyond:star_nebkhet_6"])
	check(play(gm, "beyond:guardian_statue"), "Guardian Statue played")
	gm._settle()
	var st = gm.players[0]["board"][0]
	check(gm.power_of(st) == 7, "6-star: Power rises to Health 7: " + str(gm.power_of(st)))
	# Ashenti: enemies at 0 Power are buried at Round End.
	gm = game(d, ["beyond:star_ashenti_6"])
	var weak = put(gm, 1, "base:recruit")
	var strong = put(gm, 1, "base:duelist")
	weak["power"] = 0
	runner.end_round(gm)
	gm._settle()
	check(gm.find_unit(weak["uid"]) == null, "6-star: the 0-Power enemy is buried")
	check(gm.find_unit(strong["uid"]) != null, "the armed one is not")
	# Hekau: Stunned enemies turn to stone when you attack.
	gm = game(d, ["beyond:star_hekau_6"])
	var me = put(gm, 0, "base:duelist")
	var foe = put(gm, 1, "base:recruit")
	foe["stunned"] = true
	gm.priority = 0
	gm.players[0]["attack_token"] = true
	check(gm.apply({"type": "attack", "player": 0, "attackers": [{"attacker": me["uid"]}]}), "attack")
	gm._settle()
	check(gm.find_unit(foe["uid"]) == null, "6-star: the Stunned enemy turned to stone")
	# Ourin: attacking turns the glass.
	gm = game(d, ["beyond:star_ourin_6"])
	var keeper = put(gm, 0, "base:duelist")
	nx = gm.players[1]["nexus"]
	gm.priority = 0
	gm.players[0]["attack_token"] = true
	check(gm.apply({"type": "attack", "player": 0, "attackers": [{"attacker": keeper["uid"]}]}), "attack")
	gm._settle()
	check(gm.stacks_of(keeper, "beyond:sandglass") == 2, "6-star: 2 Sandglass gained: " + str(gm.stacks_of(keeper, "beyond:sandglass")))
	check(gm.players[1]["nexus"] == nx - 1, "6-star: the hour tolls on the enemy Nexus")
	# Abaket: Pounce hits the enemy Nexus too.
	gm = game(d, ["beyond:star_abaket_6"])
	var cat = put(gm, 0, "beyond:temple_kitten")
	nx = gm.players[1]["nexus"]
	gm.priority = 0
	gm.players[0]["attack_token"] = true
	check(gm.apply({"type": "attack", "player": 0, "attackers": [{"attacker": cat["uid"]}]}), "attack")
	gm._settle()
	check(gm.has_kw(cat, "overwhelm"), "6-star: Overwhelm this round")
	check(gm.players[1]["nexus"] == nx - 1, "6-star: the kitten pounces on the enemy Nexus: " + str(nx - gm.players[1]["nexus"]))
	# Takharu: a dead Scarab hatches a new one.
	gm = game(d, ["beyond:star_takharu_6"])
	var scarab = put(gm, 0, "beyond:sacred_scarab")
	scarab["damage"] = 9
	gm._settle()
	var scarabs = gm.players[0]["board"].filter(func(u): return gm.db.base_of(u["card"]) == "beyond:sacred_scarab")
	check(scarabs.size() == 1 and scarabs[0]["uid"] != scarab["uid"], "6-star: a new Scarab hatched")
	if scarabs.size() == 1:
		check(gm.power_of(scarabs[0]) >= 3, "6-star: with +1|+1: " + str(gm.power_of(scarabs[0])))
	# Mereku: opening a jar blesses everyone.
	gm = game(d, ["beyond:star_mereku_6"])
	var x = put(gm, 0, "base:recruit")
	var y = put(gm, 0, "base:recruit")
	var py = gm.power_of(y)
	check(play(gm, "beyond:canopic_jar", x["uid"]), "jar opened")
	gm._settle()
	check(gm.power_of(y) == py + 1, "6-star: the other ally got +1|+1 too")
	# Saphiri: the first spell each round is cast twice.
	gm = game(d, ["beyond:star_saphiri_6"])
	var target = put(gm, 1, "base:duelist")
	check(play(gm, "beyond:sunbeam", target["uid"]), "Sunbeam cast")
	if not gm.stack.is_empty():
		gm.apply({"type": "pass", "player": 1})
	gm._settle()
	check(gm.find_unit(target["uid"]) == null or target["damage"] >= 4, "6-star: two Sunbeams")
	completed = true

func test_stars_rin_checkmate():
	var d = runner.bundled_db()
	var gm = game(d, ["beyond:star_rin_6"])
	gm._count(0, "promotions", 12)
	runner.end_round(gm)
	gm._settle()
	check(gm.winner == 0, "6-star: 12 promotions is checkmate")
	completed = true

func test_stars_base_repeat_fixes():
	var d = runner.bundled_db()
	# Orla: an equipped ally proves the blade on the weakest enemy.
	var gm = game(d, ["base:star_orla_6"])
	var knight = put(gm, 0, "base:duelist")
	var foe = put(gm, 1, "base:recruit")
	check(play(gm, "base:iron_edge", knight["uid"]), "Iron Edge equipped")
	gm._settle()
	check(gm.find_unit(foe["uid"]) == null, "6-star: the equipped ally struck the weakest enemy")
	check(gm.has_kw(knight, "overwhelm") and gm.has_kw(knight, "tough"), "6-star: Overwhelm and Tough")
	check(count_in_hand(gm, "base:iron_edge") == 0, "6-star: no Iron Edge made")
	# Hollis: landmarks refill mana at Round Start; no Waymarker Stone.
	gm = game(d, ["base:star_hollis_6"])
	check(play(gm, "base:waymarker_stone"), "landmark played")
	gm._settle()
	gm.players[0]["hand"] = []
	runner.end_round(gm)
	gm._settle()
	check(count_in_hand(gm, "base:waymarker_stone") == 0, "6-star: no Waymarker Stone made")
	# Skarn: a discarded unit crawls out of the heap.
	gm = game(d, ["base:star_skarn_6"])
	gm.players[0]["hand"] = ["base:duelist"]
	gm.discard(0, 1)
	gm._settle()
	check(gm.players[0]["board"].any(func(u): return gm.db.base_of(u["card"]) == "base:duelist"), "6-star: the discarded unit was summoned")
	completed = true

func test_stars_expansion1_capstones():
	var d = runner.bundled_db()
	# Agathe: a bigger enemy board loses its weakest unit to you.
	var gm = game(d, ["expansion1:star_agathe_6"])
	var a = put(gm, 1, "base:recruit")
	put(gm, 1, "base:duelist")
	runner.end_round(gm)
	gm._settle()
	check(gm.players[0]["board"].any(func(u): return u["uid"] == a["uid"]), "6-star: the weakest enemy wandered over")
	# Juniper: the 4th card refills 2 mana and grows everyone.
	gm = game(d, ["expansion1:star_juniper_6"])
	var ally = put(gm, 0, "base:duelist")
	var pw = gm.power_of(ally)
	for i in range(4):
		check(play(gm, "base:recruit"), "card %d" % (i + 1))
		gm._settle()
	check(gm.power_of(ally) == pw + 1, "6-star: +1|+1 on the 4th card: " + str(gm.power_of(ally) - pw))
	# Almer: every turn of the Wheel grows the team.
	gm = game(d, ["expansion1:star_almer_6"])
	ally = put(gm, 0, "base:duelist")
	pw = gm.power_of(ally)
	check(play(gm, "expansion1:turn_of_the_year"), "Turn of the Year")
	if not gm.stack.is_empty():
		gm.apply({"type": "pass", "player": 1})
	gm._settle()
	check(gm.power_of(ally) == pw + 1, "6-star: the Wheel started and the team grew: " + str(gm.power_of(ally) - pw))
	completed = true
