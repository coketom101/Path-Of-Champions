extends "res://tests/suite.gd"
# Quenna retune (2026-12-04): she won almost no Nightmare runs after the star rework, so her marks now hurt.

func _game(d, powers = []):
	var g = Combat.new(d, 3)
	var cards = []
	while cards.size() < 30:
		cards.append("base:recruit")
	g.setup({"player": {"cards": cards, "powers": powers}, "enemy": {"cards": cards.duplicate()}})
	g.apply({"type": "mulligan", "player": 0, "indices": []})
	g.apply({"type": "mulligan", "player": 1, "indices": []})
	return g

func test_quenna_marks_and_hurts_the_strongest_enemy():
	var d = runner.bundled_db()
	check(d.cards["expansion1:quenna"].get("keywords", []).has("challenger"), "Quenna has Challenger")
	check(d.cards["expansion1:quenna_2"].get("keywords", []).has("challenger"), "and keeps it when she levels up")
	var g = _game(d)
	var big = g.summon(1, "base:troll")
	g._resolve_events()
	var q = g.summon(0, "expansion1:quenna")
	g._resolve_events()
	g._settle()
	check(g.has_kw(big, "vulnerable"), "the strongest enemy is marked")
	check(int(big.get("damage", 0)) == 2 or not g.players[1]["board"].has(big), "and takes 2 (%d)" % int(big.get("damage", 0)))
	check(q != null, "Quenna is on the board")
	completed = true

func test_open_season_hurts_marked_enemies():
	var d = runner.bundled_db()
	var p = d.powers["expansion1:star_quenna_6"]
	var hits = false
	for ab in p["abilities"]:
		for e in ab["effects"]:
			if e.get("op", "") == "damage" and e.get("with_keyword", "") == "vulnerable":
				hits = true
	check(hits, "6-star: Round Start deals damage to each marked enemy")
	var four = d.powers["expansion1:star_quenna_4"]
	check(str(four["text"]).contains("all allies"), "4-star buffs all allies: " + str(four["text"]))
	completed = true
