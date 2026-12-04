extends "res://tests/suite.gd"
# Star power rework (2026-12-04): every main star of every champion carries a star power
# (tools/star_powers_rework.py for base and Expansion 1, tools/balance_astralab.py for the Astralab packs).

func bundled_db():
	return runner.bundled_db()

func _default_constellation(d, champ_id) -> Variant:
	for c in d.constellations.values():
		if c.get("champion", "") == champ_id and c.get("default", true):
			return c
	return null

func test_every_star_has_a_power():
	var d = bundled_db()
	var champs = 0
	for champ in d.champions.values():
		var con = _default_constellation(d, champ["id"])
		if con == null:
			continue
		champs += 1
		var stars = {}
		for n in con["nodes"]:
			if n.get("kind", "") == "star":
				stars[int(n["star"])] = n
		for s in range(1, 7):
			var powers = stars.get(s, {}).get("effect", {}).get("powers", [])
			var own = powers.filter(func(id): return d.powers.has(id) and d.powers[id].get("kind", "") == "star_power" and d.powers[id].get("champion", "") == champ["id"])
			check(own.size() == 1, "%s: star %d has its own star power" % [champ["id"], s])
			for id in own:
				check(str(d.powers[id].get("text", "")) != "" and not d.powers[id].get("abilities", []).is_empty(), "%s has text and abilities" % id)
		check(stars.get(3, {}).get("replaces", "") == "s1", "%s: the 3-star power replaces the 1-star one" % champ["id"])
	check(champs >= 60, "every champion checked (%d)" % champs)
	completed = true

func _game(d, powers, deck = [], seed_value = 7):
	var g = Combat.new(d, seed_value)
	var cards = deck.duplicate()
	while cards.size() < 30:
		cards.append("base:recruit")
	g.setup({"player": {"cards": cards, "powers": powers}, "enemy": {"cards": cards.duplicate()}})
	g.apply({"type": "mulligan", "player": 0, "indices": []})
	g.apply({"type": "mulligan", "player": 1, "indices": []})
	return g

func test_two_star_gives_a_mana_gem():
	var d = bundled_db()
	var g = _game(d, ["base:star_veyra_2"])
	check(g.players[0]["gems"] == 2 and g.players[1]["gems"] == 1, "Round 1: 2 mana gems with the 2-star power (%d)" % g.players[0]["gems"])
	var x = _game(d, ["expansion1:star_wynn_2", "astra_torment:star_malachar_2"])
	check(x.players[0]["gems"] == 3, "two gem powers stack (%d)" % x.players[0]["gems"])
	completed = true

func test_five_star_brings_the_champion_early():
	var d = bundled_db()
	var g = _game(d, ["base:star_kael_5"], ["base:kael"])
	var kael = -1
	for i in range(g.players[0]["hand"].size()):
		if d.base_of(g.players[0]["hand"][i]) == "base:kael":
			kael = i
	check(kael >= 0, "Game Start: Kael is drawn from the deck")
	if kael >= 0:
		check(g.card(g.players[0]["hand"][kael])["cost"] == d.cards["base:kael"]["cost"] - 1, "and costs 1 less")
	var u = g.summon(0, "base:kael")
	g._resolve_events()
	g._settle()
	check(g.power_of(u) == d.cards["base:kael"]["power"] + 2 and g.has_kw(u, "quick_attack"), "summoned champions get +2|+2 and Quick Attack")
	var f = g.summon(0, "base:recruit")
	g._resolve_events()
	check(g.power_of(f) == d.cards["base:recruit"]["power"], "followers don't")
	completed = true

func test_head_starts_count_toward_level_ups():
	var d = bundled_db()
	var g = _game(d, ["base:star_veyra_3", "base:star_varek_3", "expansion1:star_dain_3"])
	var c = g.players[0]["counters"]
	check(int(c.get("allies_survived_damage", 0)) == 2, "Veyra: 2 survivals counted")
	check(int(c.get("pride", 0)) == 2, "Varek: 2 Pride")
	check(int(c.get("rivals_defeated", 0)) == 1, "Dain: 1 Rival counted")
	completed = true

func test_four_star_rules():
	var d = bundled_db()
	# Kettu: big units get +2|+2.
	var g = _game(d, ["base:star_kettu_4"])
	for pl in g.players:
		pl["gems"] = 10
		pl["mana"] = 10
	g.players[0]["hand"] = ["base:barrowback_titan"]
	g.priority = 0
	check(g.apply({"type": "play", "player": 0, "index": 0}), "Titan played")
	g.apply({"type": "pass", "player": 1})
	g._settle()
	var titan = g.players[0]["board"].filter(func(u): return u["card"] == "base:barrowback_titan")
	check(titan.size() == 1 and g.power_of(titan[0]) == d.cards["base:barrowback_titan"]["power"] + 2, "Stone Patience: +2|+2 on a 6+ cost unit")
	# Caius: the first spell each round is cast again.
	var h = _game(d, ["base:star_caius_4"])
	for pl in h.players:
		pl["gems"] = 10
		pl["mana"] = 10
	var e = h.summon(1, "base:troll")
	h.events.clear()
	var before = e["health"] - e.get("damage", 0)
	h.players[0]["hand"] = ["base:bolt"]
	h.priority = 0
	h.apply({"type": "play", "player": 0, "index": 0, "target": e["uid"]})
	h.apply({"type": "pass", "player": 1})
	h._settle()
	check(e.get("damage", 0) >= 2 or not h.players[1]["board"].has(e), "Lens Storm: Bolt hits twice (%d damage)" % e.get("damage", 0))
	completed = true

func _bot_game(d, champ, seed_value):
	var g = Combat.new(d, seed_value)
	var powers = []
	var con = _default_constellation(d, champ["id"])
	for n in con["nodes"]:
		if n.get("kind", "") == "star" and int(n["star"]) != 1:
			powers.append_array(n.get("effect", {}).get("powers", []))
	g.setup({"player": {"cards": d.deck_list(champ["starter_deck"]), "powers": powers},
		"enemy": {"cards": d.deck_list("base:starter_orla")}})
	var bots = [AIPlayer.new("auto"), AIPlayer.new("midrange")]
	var steps = 0
	while g.phase != "over" and steps < 3000 and g.error == "":
		steps += 1
		var p = g.priority
		if g.phase == "mulligan":
			p = 0 if not g.players[0]["mulligan_done"] else 1
		if not g.choices.is_empty():
			p = int(g.choices[0].get("player", p))
		if not g.apply(bots[p].choose(g, p)):
			check(false, "%s: illegal AI action in %s" % [champ["id"], g.phase])
			break
	return g

func test_every_champion_plays_with_all_stars():
	var d = bundled_db()
	var finished = 0
	var total = 0
	for champ in d.champions.values():
		if _default_constellation(d, champ["id"]) == null or not d.decks.has(champ.get("starter_deck", "")):
			continue
		total += 1
		var g = _bot_game(d, champ, 5)
		check(g.error == "", "%s: no engine error (%s)" % [champ["id"], g.error])
		if g.phase == "over":
			finished += 1
	check(finished >= total - 2, "bot games with every star finish (%d of %d)" % [finished, total])
	completed = true
