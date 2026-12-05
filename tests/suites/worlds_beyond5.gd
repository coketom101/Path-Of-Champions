extends "res://tests/suite.gd"
# Worlds Beyond batch 5 (tools/beyond_batch5.py): The Gilded Necropolis. Teremun (Tithe: op tax raises enemy hand costs;
# op shatter_gem), Nefrekka (Embalm: Deathless; trigger ally_refuses_death) and Takharu (Scarabs dig back into the deck).
# Art is checked by worlds_beyond.gd.
const Effects = preload("res://src/engine/effects.gd")
const ADV = "base:adv_ashen_road"
const KEYS = ["teremun", "nefrekka", "takharu"]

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

func cost(gm, p, i):
	return int(gm.card(gm.players[p]["hand"][i])["cost"])

func test_beyond5_roster():
	var d = runner.bundled_db()
	for key in KEYS:
		var cid = "beyond:champ_" + key
		check(d.champions.has(cid), "champion " + cid)
		var ch = d.champions.get(cid, {})
		check(ch.get("region", "") == "The Gilded Necropolis", key + " is from the Gilded Necropolis")
		check(d.adventure_champions(d.adventures[ADV]).has(cid), key + " can take base adventures")
		var deck = d.deck_list(ch["starter_deck"])
		check(deck.size() >= 24 and deck.all(func(id): return d.cards.has(id)), key + " starter deck: " + str(deck.size()))
		check(d.relics.has(ch["signature_relic"]), key + " signature relic")
		var stars = d.powers.values().filter(func(pw): return pw.get("champion", "") == cid and pw.get("kind", "") == "star_power")
		check(stars.size() == 6, key + " has six star powers")
		check(d.cards.values().filter(func(c): return c.get("champion_spell_of", "") == ch["card"]).size() == 1, key + " champion spell")
	completed = true

func test_beyond5_tax_and_shatter_ops():
	var d = runner.bundled_db()
	var gm = game(d)
	gm.players[1]["hand"] = ["base:recruit", "base:troll"]
	Effects.run(gm, {"op": "tax", "cards": "hand", "amount": 1}, {"player": 0})
	check(cost(gm, 1, 0) == 2 and cost(gm, 1, 1) == 5, "every enemy hand card costs 1 more: %d %d" % [cost(gm, 1, 0), cost(gm, 1, 1)])
	check(gm.players[0]["counters"].get("tithed", 0) == 2, "2 cards tithed")
	Effects.run(gm, {"op": "tax", "cards": "random_hand_card", "amount": 2}, {"player": 0})
	check(cost(gm, 1, 0) + cost(gm, 1, 1) == 9, "a random card costs 2 more")
	check(gm.players[0]["hand"].is_empty(), "your own hand is untouched")
	gm.players[1]["gems"] = 3
	gm.players[1]["mana"] = 3
	Effects.run(gm, {"op": "shatter_gem", "amount": 1}, {"player": 0})
	check(gm.players[1]["gems"] == 2 and gm.players[1]["mana"] == 2, "one gem (and its mana) shattered")
	Effects.run(gm, {"op": "shatter_gem", "amount": 5}, {"player": 0})
	check(gm.players[1]["gems"] == 1, "the enemy always keeps 1 gem")
	check(gm.players[0]["counters"].get("gems_shattered", 0) == 2, "2 gems counted")
	completed = true

func test_beyond5_teremun_levels_by_tithing():
	var d = runner.bundled_db()
	var gm = game(d)
	gm.players[1]["hand"] = ["base:recruit", "base:recruit", "base:recruit"]
	check(play(gm, "beyond:teremun"), "Teremun played")
	check(gm.players[0]["counters"].get("tithed", 0) == 1, "he tithes when summoned")
	gm.players[0]["counters"]["tithed"] = 5
	runner.end_round(gm)
	var forms = gm.players[0]["board"].map(func(u): return u["card"])
	check(forms.has("beyond:teremun_2"), "5 tithes level him: " + str(forms))
	completed = true

func test_beyond5_refuses_death_trigger():
	var d = runner.bundled_db()
	var gm = game(d)
	put(gm, 0, "beyond:sarcophagus_bearer")
	var ally = put(gm, 0, "base:recruit")
	ally["keywords"].append("deathless")
	ally["doomed"] = true
	gm._settle()
	check(gm.find_unit(ally["uid"]) != null, "Deathless keeps the ally")
	check(gm.players[0]["counters"].get("refused_death", 0) == 1, "refused_death counted")
	check(gm.power_of(ally) == 3, "ally_refuses_death fired: Sarcophagus Bearer grants +1|+1 (" + str(gm.power_of(ally)) + ")")
	completed = true

func test_beyond5_nefrekka_embalms():
	var d = runner.bundled_db()
	var gm = game(d)
	check(play(gm, "beyond:nefrekka"), "Nefrekka played")
	var big = put(gm, 0, "base:troll")
	runner.end_round(gm)
	check(gm.has_kw(big, "deathless"), "Round Start: the strongest ally is Embalmed")
	completed = true

func test_beyond5_scarabs_are_reborn():
	var d = runner.bundled_db()
	var gm = game(d)
	var deck0 = gm.players[0]["deck"].size()
	var sc = put(gm, 0, "beyond:sacred_scarab")
	sc["doomed"] = true
	gm._settle()
	check(gm.players[0]["deck"].size() == deck0 + 1 and gm.players[0]["deck"].has("beyond:sacred_scarab"), "a dead Scarab digs into the deck")
	check(gm.players[0]["counters"].get("scarabs_reborn", 0) == 1, "1 Scarab reborn")
	gm.players[0]["counters"]["scarabs_reborn"] = 6
	check(play(gm, "beyond:sacred_scarab"), "a Scarab played")
	var again = gm.players[0]["board"].filter(func(u): return u["card"] == "beyond:sacred_scarab")
	check(again.size() == 1 and gm.power_of(again[0]) == 5, "it returns +1|+0 per 2 reborn: " + str(gm.power_of(again[0]) if again.size() else -1))
	completed = true
