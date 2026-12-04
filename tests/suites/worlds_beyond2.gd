extends "res://tests/suite.gd"
# Worlds Beyond batch 2 (tools/beyond_batch2.py): Seskra (Infest), Tomoe (Duel: op duel, trigger ally_wins_duel) and
# Rin (Promote). Art and credits are checked for every beyond: card by tests/suites/worlds_beyond.gd.
const ADV = "base:adv_ashen_road"
const KEYS = ["seskra", "tomoe", "rin"]

func put(gm, p, id):
	return runner.put(gm, p, id)

func end_round(gm):
	runner.end_round(gm)

func fight(gm, a, b = null):
	runner.fight(gm, a, b)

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

func test_beyond2_roster():
	var d = runner.bundled_db()
	for key in KEYS:
		var cid = "beyond:champ_" + key
		check(d.champions.has(cid), "champion " + cid)
		var ch = d.champions.get(cid, {})
		check(d.adventure_champions(d.adventures[ADV]).has(cid), key + " can take base adventures")
		var deck = d.deck_list(ch["starter_deck"])
		check(deck.size() >= 24 and deck.all(func(id): return d.cards.has(id)), key + " starter deck: " + str(deck.size()))
		check(d.relics.has(ch["signature_relic"]), key + " signature relic")
		var stars = d.powers.values().filter(func(pw): return pw.get("champion", "") == cid and pw.get("kind", "") == "star_power")
		check(stars.size() == 6, key + " has six star powers")
		check(d.cards.values().filter(func(c): return c.get("champion_spell_of", "") == ch["card"]).size() == 1, key + " champion spell")
	check(d.keywords.get("beyond:infest", {}).get("harmful", false), "Infest is a harmful keyword (Cleanse removes it)")
	check(d.keywords.has("beyond:duel") and d.keywords.has("beyond:promote"), "Duel and Promote")
	completed = true

func test_beyond2_infest_hatches_on_your_side():
	var d = runner.bundled_db()
	var gm = game(d)
	var host = put(gm, 1, "base:troll")
	check(play(gm, "beyond:spore_lance", host["uid"]), "Spore Lance cast")
	check(gm.has_kw(host, "beyond:infest") and host["damage"] == 1, "the enemy is infested and took 1")
	var small = put(gm, 1, "base:recruit")
	check(play(gm, "beyond:spore_lance", small["uid"]), "second lance")
	check(gm.find_unit(small["uid"]) == null, "the 2|1 died")
	var mine = gm.players[0]["board"].filter(func(u): return u["card"] == "beyond:skitterling")
	check(mine.size() == 1 and gm.players[1]["board"].all(func(u): return u["card"] != "beyond:skitterling"),
		"the Skitterling hatches on the infester's side")
	check(gm.players[0]["counters"].get("hatchings", 0) == 1 and gm.players[1]["counters"].get("hatchings", 0) == 0,
		"the hatching counts for the infester")
	completed = true

func test_beyond2_infest_gnaws_each_round_and_seskra_levels():
	var d = runner.bundled_db()
	var gm = game(d)
	var host = put(gm, 1, "base:recruit")
	check(play(gm, "beyond:seskra"), "Seskra played")
	check(gm.has_kw(host, "beyond:infest"), "she infests the strongest enemy")
	var seskra = gm.players[0]["board"][0]
	gm.players[0]["counters"]["hatchings"] = 3
	end_round(gm)
	check(gm.find_unit(host["uid"]) == null, "Round Start: the infested unit takes 1 and dies")
	check(gm.power_of(seskra) >= 4, "Seskra grows when an infested enemy dies")
	check(gm.players[0]["board"].any(func(u): return u["card"] == "beyond:seskra_2"), "4 hatchings level Seskra")
	completed = true

func test_beyond2_duel_on_attack():
	var d = runner.bundled_db()
	var gm = game(d)
	var me = put(gm, 0, "beyond:crane_disciple")
	var weak = put(gm, 1, "base:recruit")
	var other = put(gm, 1, "base:troll")
	var nexus = gm.players[1]["nexus"]
	fight(gm, me, null)
	check(gm.find_unit(weak["uid"]) == null and gm.find_unit(other["uid"]) != null, "Duel: the weakest enemy fell before the blocks")
	check(gm.health_of(me) == 2, "a dead foe does not strike back")
	check(gm.players[0]["counters"].get("duels_won", 0) == 1, "duels_won counted")
	check(gm.players[1]["nexus"] == nexus - 2, "then the attack went on to the Nexus")
	completed = true

func test_beyond2_duel_strike_back_and_spell():
	var d = runner.bundled_db()
	var gm = game(d)
	var me = put(gm, 0, "base:recruit")
	var foe = put(gm, 1, "base:troll")
	check(play(gm, "beyond:thrown_gauntlet", foe["uid"]), "Thrown Gauntlet cast")
	check(gm.apply({"type": "pass", "player": 1}), "the fast spell resolves")
	check(foe["damage"] == 2, "the strongest ally strikes first")
	check(gm.find_unit(me["uid"]) == null, "the survivor strikes back (3 into a 2|1)")
	check(gm.players[0]["counters"].get("duels_won", 0) == 0, "no win")
	completed = true

func test_beyond2_tomoe_rewards_duel_winners():
	var d = runner.bundled_db()
	var gm = game(d)
	put(gm, 0, "beyond:tomoe")
	var me = put(gm, 0, "beyond:crane_disciple")
	var kensei = put(gm, 0, "beyond:wandering_kensei")
	put(gm, 1, "base:recruit")
	put(gm, 1, "base:recruit")
	fight(gm, me, null)
	check(gm.power_of(me) == 3 and gm.health_of(me) == 3, "Tomoe: the winner gets +1|+1 (%d|%d)" % [gm.power_of(me), gm.health_of(me)])
	check(gm.power_of(kensei) == 4, "the Kensei grows only from its own wins")
	completed = true

func test_beyond2_promote_once_then_again():
	var d = runner.bundled_db()
	var gm = game(d)
	var pawn = put(gm, 0, "beyond:lance_runner")
	fight(gm, pawn, null)
	check(gm.power_of(pawn) == 4 and gm.health_of(pawn) == 4, "it promotes on the Nexus strike: %d|%d" % [gm.power_of(pawn), gm.health_of(pawn)])
	check(not gm.has_kw(pawn, "beyond:promote"), "and loses Promote")
	check(gm.players[0]["counters"].get("promotions", 0) == 1, "promotion counted")
	var rin = put(gm, 0, "beyond:rin")
	end_round(gm)
	check(gm.has_kw(pawn, "beyond:promote") and not gm.has_kw(rin, "beyond:promote") == false, "Rin re-arms her weakest other ally")
	completed = true
