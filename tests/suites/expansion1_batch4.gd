extends "res://tests/suite.gd"
# Expansion 1 batch 4 (tools/expansion1_batch4.py): Gilda Rivetbright (Outfit, Hone: card items that climb the rarities)
# and Peregrine Thimble (Talismans used when drawn, Luck). Engine: src/engine/item_rarity.gd.
const ItemRarity = preload("res://src/engine/item_rarity.gd")
const BatchSim = preload("res://src/sim/batch_sim.gd")
const AdventureRun = preload("res://src/adventure/adventure_run.gd")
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

func items_of(d, u):
	return d.items_on(u["card"])

func test_batch4_roster():
	var d = runner.bundled_db()
	for key in ["gilda", "peregrine"]:
		var cid = "expansion1:champ_" + key
		check(d.champions.has(cid), "champion " + cid)
		check(d.adventure_champions(d.adventures[ADV]).has(cid), key + " can take base adventures")
		var deck = d.deck_list(d.champions[cid]["starter_deck"])
		check(deck.size() >= 28 and deck.all(func(id): return d.cards.has(id)), key + " starter deck: " + str(deck.size()))
		check(d.relics.has(d.champions[cid]["signature_relic"]), key + " signature relic")
		var nodes = d.constellations["expansion1:const_" + key]["nodes"]
		check(nodes.filter(func(n): return n.get("kind") == "star" and not n["effect"].get("powers", []).is_empty()).size() == 6,
			key + " has six star powers")
	# four ladders of four rarities, each climbing to the next
	var ladders = {}
	for id in d.items:
		if d.items[id].has("ladder"):
			ladders[d.items[id]["ladder"]] = ladders.get(d.items[id]["ladder"], 0) + 1
	check(ladders.size() == 4 and ladders.values().all(func(n): return n == 4), "four ladders of four items: " + str(ladders))
	completed = true

func test_outfit_and_hone():
	var d = runner.bundled_db()
	var gm = game(d)
	var u = runner.put(gm, 0, "base:recruit")
	var p0 = gm.power_of(u)
	var h0 = gm.health_of(u)
	check(ItemRarity.outfit(gm, u, "common"), "outfit works on a board unit")
	var list = items_of(d, u)
	check(list.size() == 1 and d.items[list[0]]["rarity"] == "common", "one common ladder item: " + str(list))
	var it = d.items[list[0]]
	check(gm.power_of(u) == p0 + int(it.get("power", 0)) and gm.health_of(u) == h0 + int(it.get("health", 0)), "item stats apply")
	u["damage"] = 1
	u["power"] += 2
	# Hone climbs the ladder; buffs and damage stay
	ItemRarity.hone(gm, [u], 3)
	list = items_of(d, u)
	var top = d.items[list[0]]
	check(top["rarity"] == "legendary" and top["ladder"] == it["ladder"], "three Hones reach legendary: " + str(list))
	check(gm.power_of(u) == p0 + 2 + int(top.get("power", 0)) and u["damage"] == 1, "buffs and damage kept")
	for kw in top.get("keywords", []):
		check(gm.has_kw(u, kw), "legendary item keyword " + kw)
	check(gm.players[0]["counters"].get("hones", 0) == 3, "hones counted")
	ItemRarity.hone(gm, [u], 1)
	check(gm.players[0]["counters"].get("hones", 0) == 3, "a legendary item can't be honed further")
	# Outfit never doubles a ladder, and a unit holds three items at most
	ItemRarity.outfit(gm, u, "common")
	ItemRarity.outfit(gm, u, "common")
	var ladders = items_of(d, u).map(func(x): return d.items[x]["ladder"])
	check(ladders.size() == 3 and ladders.size() == {}.merged(Dictionary(ladders.reduce(func(acc, x): acc[x] = true; return acc, {}))).size(),
		"three items from three different ladders: " + str(ladders))
	check(not ItemRarity.outfit(gm, u, "common"), "no fourth item")
	check(ItemRarity.fine_items(gm, 0) == 1, "one legendary item counts as fine")
	completed = true

func test_gilda_levels_and_buffs():
	var d = runner.bundled_db()
	var gm = game(d)
	var a = runner.put(gm, 0, "base:recruit")
	var b = runner.put(gm, 0, "base:recruit")
	ItemRarity.outfit(gm, b, "common")
	gm.players[0]["hand"] = ["expansion1:gilda"]
	gm.priority = 0
	check(runner.play_on(gm), "Gilda played")
	var gilda = gm.players[0]["board"].filter(func(x): return d.base_of(x["card"]) == "expansion1:gilda")[0]
	var outfitted = gm.players[0]["board"].filter(func(x): return not items_of(d, x).is_empty()).size()
	check(outfitted >= 1, "When summoned: allies are outfitted (%d)" % outfitted)
	for i in range(6):
		runner.end_round(gm)
		if d.base_of(gilda["card"]) == "expansion1:gilda_2":
			break
	check(d.base_of(gilda["card"]) == "expansion1:gilda_2", "four Hones level Gilda: " + str(gm.players[0]["counters"].get("hones", 0)))
	check(gm.players[0]["board"].any(func(x): return not items_of(d, x).is_empty()), "items stay on the board")
	check(ItemRarity.fine_items(gm, 0) >= 1, "honed items reached epic or better")
	completed = true

func test_outfit_kept_for_the_adventure():
	var d = runner.bundled_db()
	var run = AdventureRun.new(d)
	run.start(ADV, "expansion1:starter_gilda", 5)
	var deck_before = run.state["deck"].duplicate()
	var persist = {"counters": {}, "uses": {}, "outfit": {"base:recruit": "expansion1:item_whetstone_3"}}
	runner.skip_stop(run, "boon0")
	check(run.enter("a1") and run.state["status"] == "combat", "first battle entered")
	run.finish_combat(0, run.state["nexus"], persist)
	var with_item = run.state["deck"].filter(func(id): return d.base_of(id) == "base:recruit" and d.items_on(id).has("expansion1:item_whetstone_3"))
	check(with_item.size() == 1, "a won battle keeps the best item on one copy of its card")
	check(run.state["persist"].get("outfit", {}).is_empty(), "kept items are used up")
	# a lower version of the same ladder never replaces a higher one
	run.state["status"] = "combat"
	run.finish_combat(0, run.state["nexus"], {"counters": {}, "uses": {}, "outfit": {"base:recruit": "expansion1:item_whetstone_1"}})
	check(run.state["deck"].filter(func(id): return d.items_on(id).has("expansion1:item_whetstone_1")).is_empty(), "no downgrade")
	check(run.state["deck"].size() == deck_before.size(), "deck size unchanged")
	completed = true

func test_talisman_drawn_and_rolled():
	var d = runner.bundled_db()
	var gm = game(d)
	var u = runner.put(gm, 0, "base:recruit")
	var p0 = gm.power_of(u)
	gm.players[0]["deck"].push_front("expansion1:talisman")
	var hand = gm.players[0]["hand"].size()
	gm.draw_card(0)
	check(gm.players[0]["hand"].size() == hand + 1 and not gm.players[0]["hand"].has("expansion1:talisman"), "a drawn Talisman is used and replaced")
	check(gm.power_of(u) > p0, "the Talisman blessed the only ally")
	check(gm.players[0]["counters"].get("talismans", 0) == 1, "talismans counted")
	# without allies a Talisman stays in hand as a free spell
	var gm2 = game(d)
	gm2.players[0]["deck"].push_front("expansion1:talisman")
	gm2.draw_card(0)
	check(gm2.players[0]["hand"].has("expansion1:talisman"), "no ally: the Talisman stays in hand")
	# opening hands skip Talismans
	var gm3 = Combat.new(d, 3)
	var cards = []
	for i in range(10):
		cards.append("expansion1:talisman")
	for i in range(20):
		cards.append("base:recruit")
	gm3.setup({"player": {"cards": cards, "no_shuffle": true}, "enemy": {"cards": cards}})
	check(not gm3.players[0]["hand"].has("expansion1:talisman"), "opening hands never hold a Talisman")
	completed = true

func test_luck_moves_the_odds():
	var w0 = ItemRarity.weights(0)
	var w3 = ItemRarity.weights(3)
	check(w0 == [60, 25, 12, 3], "base odds")
	check(w3[0] == 30 and w3[1] + w3[2] + w3[3] == 70 and w3[3] > w0[3], "3 Luck: common 30%%, the rest higher: " + str(w3))
	check(ItemRarity.weights(9)[0] == 0, "enough Luck removes common")
	# many rolls with high Luck land more epics than with none
	var d = runner.bundled_db()
	var gm = game(d, 21)
	var hi = 0
	var lo = 0
	for i in range(400):
		if ItemRarity.roll_rank(gm, 6) >= 2:
			hi += 1
		if ItemRarity.roll_rank(gm, 0) >= 2:
			lo += 1
	check(hi > lo * 2, "Luck 6 rolls far more epics: %d vs %d" % [hi, lo])
	completed = true

func test_talisman_pity_rolls_and_jackpot():
	var d = runner.bundled_db()
	var gm = game(d, 5)
	var a = runner.put(gm, 0, "base:recruit")
	var b = runner.put(gm, 0, "base:recruit")
	gm.players[0]["counters"]["talisman_pity"] = 2
	var epics = 0
	for i in range(6):
		ItemRarity.use_talisman(gm, 0, 1, 0)
	# with a pity of 2, at least every second roll is epic or better
	check(gm.players[0]["counters"].get("talismans", 0) == 6, "six Talismans landed")
	check(int(gm.players[0]["counters"].get("talismans_since_epic", 0)) < 2, "pity keeps the streak short")
	# legendary for everyone
	var gm2 = game(d, 5)
	var x = runner.put(gm2, 0, "base:recruit")
	var y = runner.put(gm2, 0, "base:recruit")
	gm2.players[0]["counters"]["talisman_legend_all"] = 1
	gm2.players[0]["counters"]["luck"] = 30
	gm2.players[0]["counters"]["talisman_rolls"] = 4
	ItemRarity.use_talisman(gm2, 0, 1, 0)
	check(gm2.power_of(x) >= 5 and gm2.power_of(y) >= 5, "a legendary with Jackpot blesses every ally: %d %d" % [gm2.power_of(x), gm2.power_of(y)])
	completed = true

func test_peregrine_levels():
	var d = runner.bundled_db()
	var gm = game(d, 9)
	gm.players[0]["hand"] = ["expansion1:peregrine"]
	gm.priority = 0
	check(runner.play_on(gm), "Peregrine played")
	check(gm.players[0]["deck"].count("expansion1:talisman") == 2, "two Talismans shuffled in")
	check(gm.players[0]["counters"].get("luck", 0) == 0, "no Luck yet")
	var per = gm.players[0]["board"][0]
	gm.players[0]["counters"]["luck"] = 30   # every roll rare or better
	for i in range(3):
		ItemRarity.use_talisman(gm, 0, 1, 0)
		gm._resolve_events()
		gm._settle()
	check(d.base_of(per["card"]) == "expansion1:peregrine_2", "three rare-or-better Talismans level Peregrine")
	check(gm.players[0]["counters"].get("talisman_targets", 0) == 1, "levelled: Talismans bless one more ally")
	completed = true

func test_ai_plays_both_starters():
	var d = runner.bundled_db()
	var sim = BatchSim.new(d)
	for key in ["gilda", "peregrine"]:
		sim.add_matchup({"deck": "expansion1:starter_" + key, "level": "normal"}, {"deck": "base:starter_veyra", "level": "normal"}, 2, 1)
	sim.run_all()
	var s = sim.stats()
	check(s["games"] == 4 and s["stalls"] == 0, "starter games finish: " + str(s))
	check(s["avg_rounds"] >= 4.0, "games last a few rounds: %.1f" % s["avg_rounds"])
	completed = true
