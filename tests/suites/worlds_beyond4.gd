extends "res://tests/suite.gd"
# Worlds Beyond batch 4 (tools/beyond_batch4.py): The Gaslit Veil. Morwen (Embrace raises dead enemy followers as
# Ephemeral thralls), Ottilie (seances: ghost revives that leave the dead in the grave) and Pike (Spare Parts stitch
# Patchwork Horrors). Art is checked by worlds_beyond.gd.
const Effects = preload("res://src/engine/effects.gd")
const ADV = "base:adv_ashen_road"
const KEYS = ["morwen", "ottilie", "pike"]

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

func kill(gm, u):
	u["doomed"] = true
	gm._settle()

func board_ids(gm, p):
	return gm.players[p]["board"].map(func(u): return u["card"])

func test_beyond4_roster():
	var d = runner.bundled_db()
	for key in KEYS:
		var cid = "beyond:champ_" + key
		check(d.champions.has(cid), "champion " + cid)
		var ch = d.champions.get(cid, {})
		check(ch.get("region", "") == "The Gaslit Veil", key + " is from the Gaslit Veil")
		check(d.adventure_champions(d.adventures[ADV]).has(cid), key + " can take base adventures")
		var deck = d.deck_list(ch["starter_deck"])
		check(deck.size() >= 24 and deck.all(func(id): return d.cards.has(id)), key + " starter deck: " + str(deck.size()))
		check(d.relics.has(ch["signature_relic"]), key + " signature relic")
		var stars = d.powers.values().filter(func(pw): return pw.get("champion", "") == cid and pw.get("kind", "") == "star_power")
		check(stars.size() == 6, key + " has six star powers")
		check(d.cards.values().filter(func(c): return c.get("champion_spell_of", "") == ch["card"]).size() == 1, key + " champion spell")
	check(d.keywords.has("beyond:embrace"), "Embrace keyword")
	completed = true

func test_beyond4_revive_ephemeral_and_keep():
	var d = runner.bundled_db()
	var gm = game(d)
	gm.players[0]["dead"] = ["base:recruit", "base:troll"]
	Effects.run(gm, {"op": "revive", "count": 1, "ephemeral": true, "keep": true}, {"player": 0})
	check(board_ids(gm, 0) == ["base:troll"], "the newest dead ally comes back: " + str(board_ids(gm, 0)))
	check(gm.has_kw(gm.players[0]["board"][0], "ephemeral"), "as an Ephemeral ghost")
	check(gm.players[0]["dead"].size() == 2, "and stays in the grave")
	Effects.run(gm, {"op": "revive", "count": 5, "keep": true}, {"player": 0})
	check(gm.players[0]["board"].size() == 3, "keep never summons more ghosts than the grave holds: " + str(gm.players[0]["board"].size()))
	Effects.run(gm, {"op": "revive", "count": 1}, {"player": 0})
	check(gm.players[0]["dead"] == ["base:recruit"], "a plain revive still takes the card out of the grave")
	completed = true

func test_beyond4_embrace_raises_thralls():
	var d = runner.bundled_db()
	var gm = game(d)
	check(play(gm, "beyond:morwen"), "Morwen played")
	var foe = put(gm, 1, "base:recruit")
	kill(gm, foe)
	var mine = gm.players[0]["board"].filter(func(u): return u["card"] == "base:recruit")
	check(mine.size() == 1 and gm.has_kw(mine[0], "ephemeral"), "the dead recruit rises on Morwen's side as an Ephemeral thrall")
	check(gm.players[0]["counters"].get("thralls", 0) == 1, "1 thrall counted")
	kill(gm, put(gm, 1, "base:recruit"))
	check(gm.players[0]["counters"].get("thralls", 0) == 1, "Embrace works once a round")
	completed = true

func test_beyond4_morwen_final_form_keeps_thralls():
	var d = runner.bundled_db()
	var gm = game(d)
	put(gm, 0, "beyond:morwen_3")
	kill(gm, put(gm, 1, "base:recruit"))
	var mine = gm.players[0]["board"].filter(func(u): return u["card"] == "base:recruit")
	check(mine.size() == 1, "a thrall rises")
	if mine.size() == 1:
		check(not gm.has_kw(mine[0], "ephemeral"), "the Eternal Countess's thralls stay")
		check(gm.power_of(mine[0]) >= 2, "and grow: " + str(gm.power_of(mine[0])))
	completed = true

func test_beyond4_ottilie_seance():
	var d = runner.bundled_db()
	var gm = game(d)
	check(play(gm, "beyond:ottilie"), "Ottilie played")
	gm.players[0]["dead"] = ["base:troll"]
	runner.end_round(gm)
	var ghosts = gm.players[0]["board"].filter(func(u): return u["card"] == "base:troll")
	check(ghosts.size() == 1 and gm.has_kw(ghosts[0], "ephemeral"), "Round Start: a dead ally returns as an Ephemeral ghost")
	check(gm.players[0]["dead"].has("base:troll"), "the dead ally stays in the grave")
	check(gm.players[0]["counters"].get("ghosts", 0) == 1, "1 ghost counted")
	completed = true

func test_beyond4_pike_stitches_horrors():
	var d = runner.bundled_db()
	var gm = game(d)
	check(play(gm, "beyond:pike"), "Pike played")
	kill(gm, put(gm, 0, "base:recruit"))
	kill(gm, put(gm, 1, "base:recruit"))
	check(gm.players[0]["counters"].get("horrors", 0) == 1, "2 dead units (either side) stitch a Horror: " + str(gm.players[0]["counters"]))
	check(gm.players[0]["counters"].get("spare_parts", 0) == 0, "the parts are spent")
	check(gm.players[0]["hand"].has("beyond:patchwork_horror"), "a Patchwork Horror is created in hand")
	gm.players[0]["hand"] = ["beyond:patchwork_horror"]
	gm.priority = 0
	check(gm.apply({"type": "play", "player": 0, "index": 0, "target": -1}), "Horror played")
	var horror = gm.players[0]["board"].filter(func(u): return u["card"] == "beyond:patchwork_horror")
	check(horror.size() == 1 and gm.power_of(horror[0]) == 4, "it grows +1|+1 per dead ally (1 here): " + str(gm.power_of(horror[0]) if horror.size() else -1))
	completed = true

func test_beyond4_lab_assistant_brings_parts():
	var d = runner.bundled_db()
	var gm = game(d)
	put(gm, 0, "beyond:pike_2")
	kill(gm, put(gm, 0, "beyond:lab_assistant"))
	check(gm.players[0]["counters"].get("horrors", 0) == 1, "a Lab Assistant's 2 parts plus its own death stitch a Horror")
	check(board_ids(gm, 0).has("beyond:patchwork_horror"), "Master of the Slab summons it")
	completed = true
