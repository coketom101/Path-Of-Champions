extends "res://tests/suite.gd"
# Worlds Beyond batch 15 (tools/beyond_batch15.py): the last four Gaslit Veil champions. Aisling (Wail), Lucan
# (Sanctify), Nell (Carrion) and Grimwald (Vigil). Art is checked by worlds_beyond.gd.
const ADV = "base:adv_ashen_road"
const KEYS = ["aisling", "lucan", "nell", "grimwald"]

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

func test_beyond15_roster():
	var d = runner.bundled_db()
	for key in KEYS:
		var cid = "beyond:champ_" + key
		check(d.champions.has(cid), "champion " + cid)
		var ch = d.champions.get(cid, {})
		check(ch.get("region", "") == "The Gaslit Veil", key + " is from The Gaslit Veil")
		check(d.adventure_champions(d.adventures[ADV]).has(cid), key + " can take base adventures")
		var deck = d.deck_list(ch["starter_deck"])
		check(deck.size() >= 24 and deck.all(func(id): return d.cards.has(id)), key + " starter deck: " + str(deck.size()))
		check(d.relics.has(ch["signature_relic"]), key + " signature relic")
		var stars = d.powers.values().filter(func(pw): return pw.get("champion", "") == cid and pw.get("kind", "") == "star_power")
		check(stars.size() == 6, key + " has six star powers")
		check(d.cards.values().filter(func(c): return c.get("champion_spell_of", "") == ch["card"]).size() == 1, key + " champion spell")
	var veil = d.champions.values().filter(func(c): return c.get("region", "") == "The Gaslit Veil")
	check(veil.size() == 10, "The Gaslit Veil has ten champions: " + str(veil.size()))
	completed = true

func test_beyond15_wail_hits_all_enemies_on_death():
	var d = runner.bundled_db()
	var gm = game(d)
	var spirit = put(gm, 0, "beyond:keening_spirit")
	var foe = put(gm, 1, "base:recruit")
	var h0 = foe["health"]
	check(play(gm, "beyond:final_lament", spirit["uid"]), "Final Lament cast")
	gm._settle()
	check(foe["health"] == h0 - 1 or not gm.players[1]["board"].has(foe), "Wail deals 1 to the enemy")
	check(gm.players[0]["counters"].get("wails", 0) == 1, "1 wail counted")
	completed = true

func test_beyond15_sanctify_silences_the_weakest_enemy():
	var d = runner.bundled_db()
	var gm = game(d)
	var foe = put(gm, 1, "beyond:keening_spirit")
	check(play(gm, "beyond:candle_bearer"), "Candle Bearer played")
	gm._settle()
	check(not gm.has_kw(foe, "beyond:wail"), "the enemy loses its keywords")
	check(gm.players[0]["counters"].get("sanctified", 0) == 1, "1 silence counted")
	completed = true

func test_beyond15_carrion_feeds_on_enemy_deaths():
	var d = runner.bundled_db()
	var gm = game(d)
	var crow = put(gm, 0, "beyond:raven_familiar")
	var p0 = crow["power"]
	var foe = put(gm, 1, "base:recruit")
	foe["doomed"] = true
	gm._settle()
	check(crow["power"] == p0 + 1, "+1|+0 when an enemy dies: " + str(crow["power"]))
	check(gm.players[0]["counters"].get("feasts", 0) == 1, "1 feast counted")
	completed = true

func test_beyond15_vigil_grows_when_it_blocks():
	var d = runner.bundled_db()
	var gm = game(d)
	var imp = put(gm, 0, "beyond:stone_imp")
	var p0 = imp["power"]
	var foe = put(gm, 1, "base:recruit")
	gm.players[1]["attack_token"] = true
	gm.attacking_player = 1
	gm.priority = 1
	check(gm.apply({"type": "attack", "player": 1, "attackers": [{"attacker": foe["uid"]}]}), "enemy attacks")
	check(gm.apply({"type": "block", "player": 0, "blocks": {str(foe["uid"]): imp["uid"]}}), "imp blocks")
	gm._settle()
	check(imp["power"] >= p0 + 1, "+1|+1 when it blocks: " + str(imp["power"]))
	check(gm.players[0]["counters"].get("vigils", 0) == 1, "1 vigil counted")
	completed = true
