extends "res://tests/suite.gd"
# Worlds Beyond batch 17 (tools/beyond_batch17.py): the last three Gilded Necropolis champions. Hekau (Riddle),
# Ourin (Sandglass) and Abaket (Pounce). Art is checked by worlds_beyond.gd.
const ADV = "base:adv_ashen_road"
const KEYS = ["hekau", "ourin", "abaket"]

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

func test_beyond17_roster():
	var d = runner.bundled_db()
	for key in KEYS:
		var cid = "beyond:champ_" + key
		check(d.champions.has(cid), "champion " + cid)
		var ch = d.champions.get(cid, {})
		check(ch.get("region", "") == "The Gilded Necropolis", key + " is from The Gilded Necropolis")
		check(d.adventure_champions(d.adventures[ADV]).has(cid), key + " can take base adventures")
		var deck = d.deck_list(ch["starter_deck"])
		check(deck.size() >= 24 and deck.all(func(id): return d.cards.has(id)), key + " starter deck: " + str(deck.size()))
		check(d.relics.has(ch["signature_relic"]), key + " signature relic")
		var stars = d.powers.values().filter(func(pw): return pw.get("champion", "") == cid and pw.get("kind", "") == "star_power")
		check(stars.size() == 6, key + " has six star powers")
		check(d.cards.values().filter(func(c): return c.get("champion_spell_of", "") == ch["card"]).size() == 1, key + " champion spell")
	var necro = d.champions.values().filter(func(c): return c.get("region", "") == "The Gilded Necropolis")
	check(necro.size() == 10, "The Gilded Necropolis has ten champions: " + str(necro.size()))
	completed = true

func test_beyond17_riddle_foresees():
	var d = runner.bundled_db()
	var gm = game(d)
	check(play(gm, "beyond:riddle_novice"), "Novice of Riddles played")
	gm._settle()
	for i in range(3):
		if gm.choices.is_empty():
			break
		var ch = gm.choices[0]
		gm.apply({"type": "choose", "player": ch.get("player", 0), "index": 0})
		gm._settle()
	check(gm.players[0]["counters"].get("foresees", 0) >= 1, "Riddle Foresees: " + str(gm.players[0]["counters"].get("foresees", 0)))
	completed = true

func test_beyond17_sandglass_fills_and_strikes():
	var d = runner.bundled_db()
	var gm = game(d)
	var w = put(gm, 0, "beyond:hour_watcher")
	var foe = put(gm, 1, "beyond:stone_sphinx")
	var h0 = gm.health_of(foe)
	runner.end_round(gm)
	gm._settle()
	check(gm.stacks_of(w, "beyond:sandglass") >= 2, "Round Start adds a Sandglass: " + str(gm.stacks_of(w, "beyond:sandglass")))
	var n = gm.stacks_of(w, "beyond:sandglass")
	gm.players[0]["attack_token"] = true
	gm.attacking_player = 0
	gm.priority = 0
	check(gm.apply({"type": "attack", "player": 0, "attackers": [{"attacker": w["uid"]}]}), "attack declared")
	gm._settle()
	check(gm.stacks_of(w, "beyond:sandglass") == 0, "the Sandglass is spent")
	check(gm.health_of(foe) <= h0 - n, "1 to the strongest enemy per Sandglass: " + str(h0 - gm.health_of(foe)))
	check(gm.players[0]["counters"].get("hours", 0) == n, "hours counted")
	completed = true

func test_beyond17_pounce_hits_the_weakest_enemy():
	var d = runner.bundled_db()
	var gm = game(d)
	var cat = put(gm, 0, "beyond:temple_kitten")
	var foe = put(gm, 1, "beyond:riddle_novice")
	var h0 = gm.health_of(foe)
	gm.players[0]["attack_token"] = true
	gm.attacking_player = 0
	gm.priority = 0
	check(gm.apply({"type": "attack", "player": 0, "attackers": [{"attacker": cat["uid"]}]}), "attack declared")
	gm._settle()
	check(gm.health_of(foe) == h0 - 1, "Pounce deals 1 to the weakest enemy")
	check(gm.players[0]["counters"].get("pounces", 0) == 1, "1 pounce counted")
	completed = true
