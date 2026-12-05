extends "res://tests/suite.gd"
# Worlds Beyond batch 9 (tools/beyond_batch9.py): the last three Moonward Isles champions. Tsubaki (Foxfire), Hanae (Serenity)
# and Kenzo (Prune). Art is checked by worlds_beyond.gd.
const ADV = "base:adv_ashen_road"
const KEYS = ["tsubaki", "hanae", "kenzo"]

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

func test_beyond9_roster():
	var d = runner.bundled_db()
	for key in KEYS:
		var cid = "beyond:champ_" + key
		check(d.champions.has(cid), "champion " + cid)
		var ch = d.champions.get(cid, {})
		check(ch.get("region", "") == "The Moonward Isles", key + " is from the Moonward Isles")
		check(d.adventure_champions(d.adventures[ADV]).has(cid), key + " can take base adventures")
		var deck = d.deck_list(ch["starter_deck"])
		check(deck.size() >= 24 and deck.all(func(id): return d.cards.has(id)), key + " starter deck: " + str(deck.size()))
		check(d.relics.has(ch["signature_relic"]), key + " signature relic")
		var stars = d.powers.values().filter(func(pw): return pw.get("champion", "") == cid and pw.get("kind", "") == "star_power")
		check(stars.size() == 6, key + " has six star powers")
		check(d.cards.values().filter(func(c): return c.get("champion_spell_of", "") == ch["card"]).size() == 1, key + " champion spell")
	completed = true

func test_beyond9_foxfire_burns_at_round_end():
	var d = runner.bundled_db()
	var gm = game(d)
	var foe = put(gm, 1, "base:duelist")
	check(play(gm, "beyond:will_o_wisp", foe["uid"]), "Will-o'-Wisp cast")
	gm._settle()
	check(gm.stacks_of(foe, "beyond:foxfire") == 2, "2 Foxfire lit: " + str(gm.stacks_of(foe, "beyond:foxfire")))
	check(gm.players[0]["counters"].get("foxfire_lit", 0) == 2, "2 Foxfire counted")
	runner.end_round(gm)
	check(gm.find_unit(foe["uid"]) == null, "the 3|2 burns for 2 at Round End and dies")
	var big = put(gm, 1, "base:troll")
	gm.add_stacks(big, "beyond:foxfire", 3)
	runner.end_round(gm)
	check(gm.stacks_of(big, "beyond:foxfire") == 2, "then one Foxfire goes out")
	completed = true

func test_beyond9_serenity_when_you_do_not_attack():
	var d = runner.bundled_db()
	var gm = game(d)
	var server = put(gm, 0, "beyond:tea_server")
	var h0 = server["health"]
	runner.end_round(gm)
	check(server["health"] == h0 + 1, "a calm round grows the Serene unit +0|+1")
	check(gm.players[0]["counters"].get("serene", 0) == 1, "1 Serenity counted")
	completed = true

func test_beyond9_prune_cuts_and_grows():
	var d = runner.bundled_db()
	var gm = game(d)
	var tree = put(gm, 0, "base:troll")
	var p0 = tree["power"]
	check(play(gm, "beyond:garden_apprentice"), "Garden Apprentice played")
	gm._settle()
	check(tree["power"] == p0 + 1 and tree["damage"] == 1, "the other ally is cut for 1 and grows +1|+2")
	check(gm.players[0]["counters"].get("pruned", 0) == 1, "1 Prune counted")
	completed = true
