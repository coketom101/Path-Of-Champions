extends "res://tests/suite.gd"
# Expansion 1 champions by the champion thread (tools/expansion1_batch1.py to batch3.py): Wynn, Corwen and Ilka, Orrin,
# Severine, Nim, Sola (graft), Dagny (rally, attack counters), Quenna (gain_gold) and Juniper.
const Effects = preload("res://src/engine/effects.gd")
const ADV = "base:adv_ashen_road"

func put(gm, p, id):
	return runner.put(gm, p, id)

func play_on(gm, target = -1):
	return runner.play_on(gm, target)

func end_round(gm):
	runner.end_round(gm)

func fight(gm, a, b = null, challenge = false):
	runner.fight(gm, a, b, challenge)

func bundled_db():
	return runner.bundled_db()

func new_run(seed_value = 99, deck = "base:starter_veyra"):
	return runner.new_run(seed_value, deck)

# ---------- expansion 1 batch 1: Wynn, Corwen and Ilka, Orrin ----------
func exp1_game(d):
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

func test_exp1_batch1_roster():
	var d = bundled_db()
	var sizes = {"wynn": 27, "twins": 28, "orrin": 28}
	for key in sizes:
		var cid = "expansion1:champ_" + key
		check(d.champions.has(cid), "champion " + cid)
		check(d.adventure_champions(d.adventures[ADV]).has(cid), key + " can take base adventures")
		var deck = d.deck_list(d.champions[cid]["starter_deck"])
		check(deck.size() == sizes[key] and deck.all(func(id): return d.cards.has(id)), key + " starter deck: " + str(deck.size()))
		check(d.relics.has(d.champions[cid]["signature_relic"]), key + " signature relic")
	check(not db.champions.has("expansion1:champ_wynn"), "expansion champions are not in the base game")
	completed = true

func test_exp1_wynn_table():
	var d = bundled_db()
	var gm = exp1_game(d)
	gm.players[0]["hand"] = ["expansion1:wynn"]
	gm.priority = 0
	check(gm.apply({"type": "play", "player": 0, "index": 0, "target": -1}), "Wynn played")
	check(gm.players[0]["powers"].has("expansion1:power_the_table"), "When summoned: the Table opens")
	var f = gm.players[0]["counters"].get("fortune", 0)
	check(f >= 1 and f <= 3, "playing Wynn herself rolls 1 to 3 Fortune: %d" % f)
	gm.players[0]["counters"]["fortune"] = 21
	var nexus = gm.players[1]["nexus"]
	end_round(gm)
	check(gm.players[1]["nexus"] == nexus - 5 and gm.players[0]["counters"]["jackpots"] == 1, "exactly 21: a Jackpot")
	check(gm.players[0]["counters"]["fortune"] == 0, "Fortune resets")
	gm.players[0]["counters"]["fortune"] = 23
	var own = gm.players[0]["nexus"]
	end_round(gm)
	check(gm.players[0]["nexus"] == own - 2 and gm.players[0]["counters"]["fortune"] == 0, "over 21: a Bust costs 2")
	# Double or Nothing only doubles a small Fortune
	gm.players[0]["counters"]["fortune"] = 9
	gm.players[0]["hand"] = ["expansion1:double_or_nothing"]
	gm.priority = 0
	gm.apply({"type": "play", "player": 0, "index": 0, "target": -1})
	var f2 = gm.players[0]["counters"]["fortune"]
	check(f2 >= 19 and f2 <= 24, "9 doubles to 18, and the card itself rolls 1 to 3: %d" % f2)
	# Two Jackpots level her; four with levelled Wynn win
	var wynn = gm.players[0]["board"][0]
	check(wynn["card"] == "expansion1:wynn_2", "a Jackpot levels Wynn")
	gm.players[0]["counters"]["jackpots"] = 3
	gm.players[0]["counters"]["fortune"] = 21
	end_round(gm)
	check(gm.phase == "over" and gm.winner == 0, "the 4th Jackpot with levelled Wynn wins")
	completed = true

func test_exp1_twins():
	var d = bundled_db()
	var gm = exp1_game(d)
	var corwen = gm.summon(0, "expansion1:corwen")
	var ilka = gm.summon(0, "expansion1:ilka")
	gm.events.clear()
	fight(gm, ilka)
	check(gm.players[0]["counters"].get("hunt", 0) == 1, "Ilka's Nexus strike adds Hunt")
	gm.players[0]["counters"]["guard"] = 4
	gm.players[0]["counters"]["hunt"] = 3
	end_round(gm)
	check(ilka["card"] == "expansion1:ilka_2" and corwen["card"] == "expansion1:corwen", "4 Guard levels Ilka; 3 Hunt is not enough for Corwen")
	gm.players[0]["counters"]["hunt"] = 4
	end_round(gm)
	check(corwen["card"] == "expansion1:corwen_2", "4 Hunt levels Corwen")
	var tem = d.champions["expansion1:champ_twins"]
	var crest = tem["level_rewards"].filter(func(r): return r["level"] == 13)[0]["reward"]["items"]
	check(crest.size() == 2, "the Crest goes on both twins")
	completed = true

func test_exp1_orrin_door():
	var d = bundled_db()
	var gm = exp1_game(d)
	gm.players[0]["hand"] = ["expansion1:orrin"]
	gm.priority = 0
	check(gm.apply({"type": "play", "player": 0, "index": 0, "target": -1}), "Orrin played")
	check(gm.players[0]["powers"].has("expansion1:power_the_door"), "the Door begins")
	gm.players[0]["hand"] = ["base:garrow"]
	gm.priority = 0
	gm.apply({"type": "play", "player": 0, "index": 0, "target": -1})
	check(gm.players[0]["counters"].get("sigil_crown", 0) == 1, "playing another champion marks Crown")
	for i in range(3):
		gm.players[0]["hand"] = ["base:spark"]
		gm.priority = 0
		var foe = gm.summon(1, "base:recruit")
		gm.events.clear()
		gm.apply({"type": "play", "player": 0, "index": 0, "target": foe["uid"]})
		gm.apply({"type": "pass", "player": 1})
	check(gm.players[0]["counters"]["sigil_ember"] == 2, "a sigil holds 2 marks at most: %d" % gm.players[0]["counters"]["sigil_ember"])
	var orrin = gm.players[0]["board"][0]
	gm.players[0]["counters"]["marks"] = 7
	end_round(gm)
	check(orrin["card"] == "expansion1:orrin_2", "7 marks: Orrin levels")
	gm.players[0]["counters"]["marks"] = 14
	end_round(gm)
	check(gm.phase == "over" and gm.winner == 0, "14 marks with levelled Orrin: the Door opens")
	completed = true

# ---------- expansion 1 batch 2: Severine, Nim, Sola (and the graft op) ----------
func test_exp1_batch2_roster():
	var d = bundled_db()
	for key in ["severine", "nim", "sola"]:
		var cid = "expansion1:champ_" + key
		check(d.champions.has(cid), "champion " + cid)
		var deck = d.deck_list(d.champions[cid]["starter_deck"])
		check(deck.size() == 27 and deck.all(func(id): return d.cards.has(id)), key + " starter deck: " + str(deck.size()))
		check(d.relics.has(d.champions[cid]["signature_relic"]), key + " signature relic")
	completed = true

func test_exp1_graft_op():
	var d = bundled_db()
	var gm = exp1_game(d)
	var guard = put(gm, 0, "expansion1:rootstock_guard")
	var hound = put(gm, 0, "expansion1:orchard_hound")
	hound["damage"] = 1
	hound["keywords"].append("ephemeral")
	gm.players[0]["hand"] = []
	Effects.run(gm, {"op": "graft", "target": "chosen", "into": "strongest_other_ally"}, {"player": 0, "source": -1, "target": hound["uid"]})
	check(gm.players[0]["board"].size() == 1 and gm.find_unit(hound["uid"]) == null, "the donor leaves the board")
	check(guard["power"] == 3 and guard["health"] == 5, "the receiver keeps the donor's Power and remaining Health: %d|%d" % [guard["power"], guard["health"]])
	check(gm.has_kw(guard, "overwhelm") and gm.has_kw(guard, "tough") and not gm.has_kw(guard, "ephemeral"), "keywords pass on, Ephemeral does not")
	check(gm.players[0]["counters"].get("grafts", 0) == 1, "grafts counted")
	check(gm.players[0]["dead"].is_empty(), "a grafted unit does not die")
	gm._resolve_events()
	check(guard["health"] == 7, "Rootstock Guard: +0|+2 when grafted into")
	# No receiver: nothing happens
	Effects.run(gm, {"op": "graft", "target": "chosen", "into": "strongest_other_ally"}, {"player": 0, "source": -1, "target": guard["uid"]})
	check(gm.players[0]["board"].size() == 1, "no receiver, no graft")
	# An enemy cannot be grafted
	var foe = put(gm, 1, "base:recruit")
	Effects.run(gm, {"op": "graft", "target": "chosen", "into": "strongest_ally"}, {"player": 0, "source": -1, "target": foe["uid"]})
	check(gm.find_unit(foe["uid"]) != null, "enemies are not grafted")
	completed = true

func test_exp1_sola():
	var d = bundled_db()
	var gm = exp1_game(d)
	var small = put(gm, 0, "base:recruit")
	small["keywords"].append("elusive")
	gm.players[0]["hand"] = ["expansion1:sola"]
	gm.priority = 0
	check(play_on(gm), "Sola played")
	var sola = gm.players[0]["board"][0]
	var base_power = d.cards["base:recruit"]["power"]
	check(gm.players[0]["board"].size() == 1 and sola["card"] == "expansion1:sola", "Sola grafts the recruit into herself")
	check(sola["power"] == d.cards["expansion1:sola"]["power"] + base_power + 1 and gm.has_kw(sola, "elusive"), "she keeps its Power, keywords and +1|+1: %d" % sola["power"])
	# Grafting Knife: two more grafts level her
	put(gm, 0, "base:recruit")
	put(gm, 0, "base:recruit")
	gm.players[0]["counters"]["grafts"] = 2
	gm.players[0]["hand"] = ["expansion1:grafting_knife"]
	gm.priority = 0
	check(play_on(gm, gm.players[0]["board"][1]["uid"]), "Grafting Knife cast")
	check(gm.players[0]["board"].size() == 2 and sola["card"] == "expansion1:sola_2", "3 Grafts level Sola")
	# Levelled: Round Start grafts the weakest other ally into the strongest other ally
	var keep = gm.players[0]["board"][1]
	keep["power"] += 2
	put(gm, 0, "base:recruit")
	var hand_before = gm.players[0]["hand"].size()
	end_round(gm)
	check(gm.players[0]["board"].size() == 2 and gm.find_unit(keep["uid"]) != null, "Round Start: the weakest other ally is grafted")
	check(gm.players[0]["hand"].size() >= hand_before + 2, "and Sola draws 1 (plus the round draw)")
	completed = true

func test_exp1_severine():
	var d = bundled_db()
	var gm = exp1_game(d)
	var ally = put(gm, 0, "base:recruit")
	gm.players[0]["hand"] = ["expansion1:pact_of_blades", "expansion1:pact_of_blades"]
	gm.priority = 0
	check(play_on(gm, ally["uid"]), "Pact of Blades cast")
	check(ally["power"] == d.cards["base:recruit"]["power"] + 3, "+3|+2 now")
	check(gm.players[0]["powers"].has("expansion1:debt_blood") and gm.players[0]["counters"]["owes_blood"] == 1, "and the Debt of Blood")
	var nexus = gm.players[0]["nexus"]
	gm.priority = 0
	check(play_on(gm, ally["uid"]), "a second Pact of Blades")
	check(gm.players[0]["powers"].count("expansion1:debt_blood") == 1 and gm.players[0]["nexus"] == nexus - 1, "an owed Debt charges once instead")
	nexus = gm.players[0]["nexus"]
	end_round(gm)
	check(gm.players[0]["nexus"] == nexus - 1, "Round Start: the Debt of Blood costs 1")
	# Repaid when an ally kills
	gm._broadcast(0, "ally_kills", {"event_unit": ally["uid"]})
	gm._resolve_events()
	check(not gm.players[0]["powers"].has("expansion1:debt_blood") and gm.players[0]["counters"]["oaths_kept"] == 1, "a kill repays it: 1 Oath")
	# Hunger discards the cheapest card each Round Start
	gm.players[0]["hand"] = ["expansion1:pact_of_plenty"]
	gm.priority = 0
	check(play_on(gm), "Pact of Plenty cast")
	check(gm.players[0]["hand"].size() == 3, "draw 3")
	end_round(gm)
	check(gm.players[0]["hand"].size() == 3, "Round Start: draw 1, discard 1 for the Debt of Hunger")
	# Settle Accounts repays everything; three Oaths level Severine
	var sev = put(gm, 0, "expansion1:severine")
	gm.players[0]["counters"]["oaths_kept"] = 1
	gm.players[0]["hand"] = ["expansion1:settle_accounts"]
	gm.priority = 0
	check(play_on(gm), "Settle Accounts cast")
	check(not gm.players[0]["powers"].has("expansion1:debt_hunger") and gm.players[0]["counters"]["owes_hunger"] == 0, "Debt of Hunger repaid")
	check(sev["card"] == "expansion1:severine_2", "2 Oaths level Severine")
	completed = true

func test_exp1_nim():
	var d = bundled_db()
	var gm = exp1_game(d)
	var nim = put(gm, 0, "expansion1:nim")
	for i in range(2):
		var foe = put(gm, 1, "base:recruit")
		foe["keywords"].append("barrier")
		foe["doomed"] = true
		gm._settle()
	var store = gm.players[0]["persist"]["counters"]
	check(store.get("learned_barrier", 0) == 1 and gm.players[0]["counters"].get("lessons", 0) == 1, "learns Barrier once for the adventure")
	# A later battle of the run: Nim enters with what it learned and levels from the adventure total
	var gm2 = exp1_game(d)
	gm2.players[0]["persist"]["counters"] = {"learned_barrier": 1, "learned_elusive": 1, "learned_tough": 1, "learned_lifesteal": 1,
		"learned_fearsome": 1, "learned_overwhelm": 1}
	put(gm2, 0, "base:recruit")
	gm2.players[0]["hand"] = ["expansion1:nim"]
	gm2.priority = 0
	check(play_on(gm2), "Nim played")
	var nim2 = gm2.players[0]["board"][1]
	check(gm2.has_kw(nim2, "barrier") and gm2.has_kw(nim2, "lifesteal") and not gm2.has_kw(nim2, "quick_attack"), "summoned with every learned keyword")
	check(nim2["card"] == "expansion1:nim_3", "6 lessons: straight to Finished Thought (%s)" % nim2["card"])
	end_round(gm2)
	var other = gm2.players[0]["board"][0]
	check(other["keywords_temp"].size() == 1, "Round Start: another ally borrows one learned keyword (%s)" % str(other["keywords_temp"]))
	check(["barrier", "elusive", "tough", "lifesteal", "fearsome", "overwhelm"].has(other["keywords_temp"][0]), "only a learned one")
	completed = true

# ---------- expansion 1 batch 3: Dagny, Quenna, Juniper (gain_gold, attack counters) ----------
func test_exp1_batch3_roster():
	var d = bundled_db()
	for key in ["dagny", "quenna", "juniper"]:
		var cid = "expansion1:champ_" + key
		check(d.champions.has(cid), "champion " + cid)
		var deck = d.deck_list(d.champions[cid]["starter_deck"])
		check(deck.size() == 27 and deck.all(func(id): return d.cards.has(id)), key + " starter deck: " + str(deck.size()))
		check(d.relics.has(d.champions[cid]["signature_relic"]), key + " signature relic")
	completed = true

func test_exp1_dagny_rally():
	var d = bundled_db()
	var gm = exp1_game(d)
	var dagny = put(gm, 0, "expansion1:dagny")
	var lancer = put(gm, 0, "expansion1:second_wave_lancer")
	gm.players[0]["counters"]["gallops"] = 2
	gm._settle()
	check(dagny["card"] == "expansion1:dagny_2", "2 Gallops level Dagny")
	gm.players[0]["attack_token"] = true
	gm.priority = 0
	fight(gm, dagny)
	check(gm.players[0]["counters"]["attacks"] == 1 and gm.players[0]["counters"]["attacks_round"] == 1, "attacks counted")
	check(gm.players[0]["attack_token"], "levelled Dagny's first attack each round Rallies")
	var power_before = lancer["power"] + lancer["power_temp"]
	gm.priority = 0
	fight(gm, lancer)
	check(lancer["power_temp"] >= 2 and gm.has_kw(lancer, "overwhelm"), "Second-Wave Lancer: +2|+1 and Overwhelm in the second attack")
	check(not gm.players[0]["attack_token"], "no third attack (once a round)")
	end_round(gm)
	check(gm.players[0]["counters"].get("attacks_round", 0) == 0, "attacks_round resets at Round Start")
	# Horn-Bearer: Last Breath Rally
	var gm2 = exp1_game(d)
	var hb = put(gm2, 0, "expansion1:horn_bearer")
	gm2.players[0]["attack_token"] = false
	hb["doomed"] = true
	gm2._settle()
	check(gm2.players[0]["attack_token"], "Horn-Bearer's Last Breath: Rally")
	completed = true

func test_exp1_quenna_bounty():
	var d = bundled_db()
	var gm = exp1_game(d)
	var big = put(gm, 1, "base:troll")
	gm.players[0]["hand"] = ["expansion1:quenna"]
	gm.priority = 0
	check(play_on(gm), "Quenna played")
	check(gm.has_kw(big, "vulnerable"), "When summoned: the strongest enemy is marked")
	big["doomed"] = true
	gm._settle()
	check(gm.players[0]["persist"]["counters"].get("gold_won", 0) == 2 and gm.players[0]["counters"]["bounties"] == 1, "a Bounty: 2 gold")
	var foe = put(gm, 1, "base:recruit")
	foe["doomed"] = true
	gm._settle()
	check(gm.players[0]["counters"]["bounties"] == 1, "unmarked enemies pay nothing")
	# The adventure pays bounty gold only for a win
	var plain = new_run(5)
	plain.enter("a1")
	plain.finish_combat(0, 10, {"counters": {}, "uses": {}})
	var run = new_run(5)
	run.enter("a1")
	run.finish_combat(0, 10, {"counters": {"gold_won": 4}, "uses": {}})
	check(run.state["gold"] == plain.state["gold"] + 4 and not run.state["persist"]["counters"].has("gold_won"), "won: bounty gold paid")
	var lost = new_run(5)
	lost.enter("a1")
	lost.finish_combat(1, 0, {"counters": {"gold_won": 4}, "uses": {}})
	check(not lost.state["persist"]["counters"].has("gold_won"), "lost: the bounty is dropped")
	completed = true

func test_exp1_juniper():
	var d = bundled_db()
	var gm = exp1_game(d)
	var jun = put(gm, 0, "expansion1:juniper")
	gm.players[0]["hand"] = ["expansion1:spare_cog", "expansion1:clockspring", "expansion1:wind_up_sparrow"]
	gm.priority = 0
	check(play_on(gm, jun["uid"]), "Spare Cog")
	gm.priority = 0
	gm.players[0]["mana"] = 5
	check(play_on(gm), "Clockspring")
	check(gm.players[0]["mana"] == 7, "Clockspring costs 0 and refills 2: %d" % gm.players[0]["mana"])
	gm.priority = 0
	check(play_on(gm), "Wind-Up Sparrow, the 3rd card")
	var sparrow = gm.players[0]["board"][1]
	check(sparrow["power"] == 3, "the Sparrow as a 3rd card: +2|+2")
	check(jun["power"] == d.cards["expansion1:juniper"]["power"] + 2 and gm.players[0]["counters"]["flurries"] == 1, "Juniper: +2|+1 and a Flurry")
	completed = true
