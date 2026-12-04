extends "res://tests/suite.gd"
# Expansion 1 batch 7 (tools/expansion1_batch7.py): Tessaly Hitch (Knot: hand cards tied into one card that plays them
# in order) and Sabine Underveil (Masquerade: Masks the enemy can't tell from the real unit).
const BatchSim = preload("res://src/sim/batch_sim.gd")
const Effects = preload("res://src/engine/effects.gd")
const ADV = "base:adv_ashen_road"

func game(d, seed_value = 7):
	var gm = Combat.new(d, seed_value)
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

func on_side(gm, p, base_id):
	return gm.players[p]["board"].filter(func(x): return gm.db.base_of(x["card"]) == base_id)

func resolve(gm):
	# both pass once so a slow or fast spell on the stack resolves
	gm.apply({"type": "pass", "player": gm.priority})

func test_batch7_roster():
	var d = runner.bundled_db()
	for key in ["tessaly", "sabine"]:
		var cid = "expansion1:champ_" + key
		check(d.champions.has(cid), "champion " + cid)
		check(d.adventure_champions(d.adventures[ADV]).has(cid), key + " can take base adventures")
		var deck = d.deck_list(d.champions[cid]["starter_deck"])
		check(deck.size() >= 28 and deck.all(func(id): return d.cards.has(id)), key + " starter deck: " + str(deck.size()))
		var nodes = d.constellations["expansion1:const_" + key]["nodes"]
		check(nodes.filter(func(n): return n.get("kind") == "star" and not n["effect"].get("powers", []).is_empty()).size() == 6,
			key + " has six star powers")
	completed = true

func test_knot_card():
	var d = runner.bundled_db()
	var id = d.with_knot(["base:recruit", "expansion1:fishers_gamble"])
	check(id != "" and d.cards.has(id), "a Knot is built on demand: " + id)
	var k = d.cards[id]
	check(k["cost"] == max(0, d.cards["base:recruit"]["cost"] + d.cards["expansion1:fishers_gamble"]["cost"] - 2), "costs the total minus 2")
	check(k["speed"] == "slow" and k["type"] == "spell", "a slow spell (a unit is inside)")
	check(k["effects"][0]["op"] == "summon" and k["effects"].filter(func(e): return e["op"] == "draw").size() == 1 and k["effects"].back()["amount"] == 3,
		"summons the unit, then the spell's Knotted effect (draw 3)")
	check(not d.content_card_ids().has(id), "Knots never show up as content")
	check(d.with_knot(["expansion1:sheepshank_snare", "expansion1:bowline_drill"]) == "", "two targeted parts can't be tied")
	check(d.with_knot(["expansion1:tessaly", "base:recruit"]) == "", "champions can't be tied")
	completed = true

func test_knot_in_play():
	var d = runner.bundled_db()
	var gm = game(d)
	gm.players[0]["hand"] = ["expansion1:fishers_gamble", "expansion1:anchor_line", "base:recruit"]
	Effects.run(gm, {"op": "knot", "pick": "unit_and_spell"}, {"player": 0})
	var hand = gm.players[0]["hand"]
	check(hand.size() == 2 and str(hand.back()).begins_with("knot:"), "the cheapest unit and spell are tied: " + str(hand))
	var knot = hand.back()
	check(d.knot_parts(knot).has("base:recruit") and d.knot_parts(knot).has("expansion1:fishers_gamble"), "recruit + Fisher's Gamble")
	# play a Knot with a Knotted unit inside
	var gm2 = game(d)
	gm2.players[0]["hand"] = [d.with_knot(["expansion1:anchor_line", "expansion1:fishers_gamble"])]
	gm2.priority = 0
	check(gm2.apply({"type": "play", "player": 0, "index": 0, "target": -1}), "Knot played")
	resolve(gm2)
	var line = on_side(gm2, 0, "expansion1:anchor_line")
	check(line.size() == 1 and gm2.has_kw(line[0], "tough"), "the Anchor Line arrives with its Knotted Tough")
	check(gm2.players[0]["hand"].size() == 3, "Fisher's Gamble Knotted draws 3")
	check(int(gm2.players[0]["counters"].get("knots_played", 0)) == 1, "knots_played counts")
	completed = true

func test_targeted_knot():
	var d = runner.bundled_db()
	var gm = game(d)
	var foe = runner.put(gm, 1, "base:troll")
	gm.players[0]["hand"] = [d.with_knot(["base:recruit", "expansion1:sheepshank_snare"])]
	gm.priority = 0
	check(gm.apply({"type": "play", "player": 0, "index": 0, "target": foe["uid"]}), "a Knot with a target")
	resolve(gm)
	check(foe["stunned"] and foe["frozen"], "Knotted Snare stuns and Frostbites")
	check(on_side(gm, 0, "base:recruit").size() == 1, "and the unit is summoned")
	completed = true

func test_tessaly_levels():
	var d = runner.bundled_db()
	var gm = game(d)
	runner.put(gm, 0, "expansion1:tessaly")
	var tes = on_side(gm, 0, "expansion1:tessaly")[0]
	for i in range(2):
		gm.players[0]["hand"] = [d.with_knot(["base:recruit", "expansion1:fishers_gamble"])]
		gm.players[0]["mana"] = 10
		gm.priority = 0
		check(gm.apply({"type": "play", "player": 0, "index": 0, "target": -1}), "Knot %d played" % i)
		resolve(gm)
	runner.end_round(gm)
	check(d.base_of(tes["card"]) == "expansion1:tessaly_2", "two Knots level Tessaly: " + tes["card"])
	completed = true

func test_masks():
	var d = runner.bundled_db()
	var gm = game(d)
	gm.players[0]["hand"] = ["expansion1:courtier_of_smoke"]
	gm.priority = 0
	check(gm.apply({"type": "play", "player": 0, "index": 0, "target": -1}), "Courtier played")
	var all = on_side(gm, 0, "expansion1:courtier_of_smoke")
	check(all.size() == 3, "the Courtier and two Masks: %d" % all.size())
	var masks = all.filter(func(u): return u.has("mask_of"))
	var real = all.filter(func(u): return not u.has("mask_of"))[0]
	check(masks.size() == 2 and masks.all(func(m): return gm.power_of(m) == gm.power_of(real) and m["card"] == real["card"]), "Masks look exactly like it")
	# enemy removal on a Mask is wasted
	var m = masks[0]
	Effects.run(gm, {"op": "damage", "target": "chosen", "amount": 5}, {"player": 1, "target": m["uid"]})
	gm._check_deaths()
	check(not gm.players[0]["board"].has(m), "the Mask shatters")
	check(int(gm.players[0]["counters"].get("ruses", 0)) == 1, "a Ruse for Sabine's side")
	# a Mask deals no damage when it blocks or strikes
	var m2 = masks[1]
	var att = runner.put(gm, 1, "base:troll")
	var hp = gm.health_of(att)
	gm._strike(m2, att)
	gm._check_deaths()
	check(gm.health_of(att) == hp and not gm.players[0]["board"].has(m2), "a striking Mask deals nothing and shatters")
	check(gm.players[0]["board"].has(real), "the real unit is untouched")
	completed = true

func test_masks_have_no_abilities():
	var d = runner.bundled_db()
	var gm = game(d)
	var sab = runner.put(gm, 0, "expansion1:sabine_2")
	gm.masquerade(sab, 2)
	var before = gm.players[0]["board"].size()
	runner.end_round(gm)
	# only the real Sabine summons Masks at Round Start (2 more), never the Masks themselves
	check(gm.players[0]["board"].size() == before + 2, "Round Start: Masks of Sabine add 2, Masks add none (%d -> %d)" % [before, gm.players[0]["board"].size()])
	completed = true

func test_sabine_levels():
	var d = runner.bundled_db()
	var gm = game(d)
	gm.players[0]["hand"] = ["expansion1:sabine"]
	gm.priority = 0
	gm.apply({"type": "play", "player": 0, "index": 0, "target": -1})
	var sab = gm.players[0]["board"].filter(func(u): return not u.has("mask_of") and d.base_of(u["card"]) == "expansion1:sabine")[0]
	for i in range(4):
		var masks = gm.players[0]["board"].filter(func(u): return u.has("mask_of"))
		if masks.is_empty():
			gm.masquerade(sab, 2)
			masks = gm.players[0]["board"].filter(func(u): return u.has("mask_of"))
		gm.shatter_mask(masks[0])
		gm._check_deaths()
	runner.end_round(gm)
	check(d.base_of(sab["card"]) == "expansion1:sabine_2", "4 Ruses level Sabine: " + sab["card"])
	check(gm.players[0]["board"].all(func(u): return u.has("mask_of") or not d.base_of(u["card"]).begins_with("expansion1:sabine") or u == sab),
		"Masks never level up")
	completed = true

func test_ai_plays_both_starters():
	var d = runner.bundled_db()
	var sim = BatchSim.new(d)
	for key in ["tessaly", "sabine"]:
		sim.add_matchup({"deck": "expansion1:starter_" + key, "level": "normal"}, {"deck": "base:starter_veyra", "level": "normal"}, 2, 1)
	sim.run_all()
	var s = sim.stats()
	check(s["games"] == 4 and s["stalls"] == 0, "starter games finish: " + str(s))
	check(s["avg_rounds"] >= 4.0, "games last a few rounds: %.1f" % s["avg_rounds"])
	completed = true
