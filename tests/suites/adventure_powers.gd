extends "res://tests/suite.gd"
# Adventure powers batch 1 (tools/powers_batch1.py): every new power is offered in every adventure, has a
# rarity and an archetype, and plays out in full bot games without engine errors.

func _batch():
	var out = []
	var doc = JSON.parse_string(FileAccess.get_file_as_string("res://content/base/powers/adventure_powers_batch1.json"))
	for p in doc["powers"]:
		out.append(p)
	return out

func test_batch_powers_are_offered_everywhere():
	var batch = _batch()
	check(batch.size() == 48, "48 powers: %d" % batch.size())
	var by_rarity = {}
	for p in batch:
		by_rarity[p["rarity"]] = by_rarity.get(p["rarity"], 0) + 1
		check(db.powers.has(p["id"]), "loaded: " + p["id"])
		check(str(p.get("archetype", "")) != "", "archetype: " + p["id"])
		check(str(p.get("text", "")) != "" and not p["abilities"].is_empty(), "text and abilities: " + p["id"])
	check(by_rarity.get("common", 0) >= 12 and by_rarity.get("rare", 0) >= 10 and by_rarity.get("epic", 0) >= 10 and by_rarity.get("legendary", 0) >= 4,
		"every rarity is covered: " + str(by_rarity))
	for aid in db.adventures:
		var pool = db.adventures[aid].get("pools", {}).get("powers", [])
		var missing = 0
		for p in batch:
			if not pool.has(p["id"]):
				missing += 1
		check(missing == 0, "%s offers every new power (%d missing)" % [aid, missing])
		check(int(db.adventures[aid].get("power_weights", {}).get("legendary", 0)) >= 1, aid + " can roll legendaries")
	completed = true

func _bot_game(power_id, seed_value):
	var g = Combat.new(db, seed_value)
	var deck = db.deck_list("base:starter_veyra") if db.decks.has("base:starter_veyra") else []
	if deck.is_empty():
		for i in range(25):
			deck.append("base:recruit")
	g.setup({"player": {"cards": deck, "powers": [power_id]}, "enemy": {"cards": deck}})
	var bots = [AIPlayer.new("midrange"), AIPlayer.new("aggressive")]
	var steps = 0
	while g.phase != "over" and steps < 2500 and g.error == "":
		steps += 1
		var p = g.priority
		if g.phase == "mulligan":
			p = 0 if not g.players[0]["mulligan_done"] else 1
		if not g.apply(bots[p].choose(g, p)):
			check(false, "%s: illegal AI action in %s" % [power_id, g.phase])
			break
	return g

func test_batch_powers_play_out():
	var finished = 0
	for p in _batch():
		var g = _bot_game(p["id"], 11)
		check(g.error == "", "%s: no engine error (%s)" % [p["id"], g.error])
		if g.phase == "over":
			finished += 1
	check(finished >= 46, "games finish: %d of 48" % finished)
	completed = true

func test_some_batch_powers_do_what_they_say():
	var deck = []
	for i in range(30):
		deck.append("base:recruit")
	var g = Combat.new(db, 3)
	g.setup({"player": {"cards": deck, "powers": ["base:power_star_well", "base:power_loose_sparks"]}, "enemy": {"cards": deck}})
	g.apply({"type": "mulligan", "player": 0, "indices": []})
	g.apply({"type": "mulligan", "player": 1, "indices": []})
	var sparks = g.players[0]["hand"].filter(func(c): return c == "base:spark").size()
	check(sparks == 2, "Loose Sparks creates 2 Sparks: %d" % sparks)
	check(g.players[0]["gems"] >= 2, "Star Well adds a mana gem: %d" % g.players[0]["gems"])
	completed = true
