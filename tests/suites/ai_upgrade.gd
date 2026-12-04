extends "res://tests/suite.gd"
# Enemy AI upgrade (2026-12-04): trade predictor, effect-aware scoring, combat tricks and answers, goals
# (level-ups, alternative wins, deck-out), personalities and boss adaptation, and the new AI against the old one.
const CMath = preload("res://src/ai/ai_combat_math.gd")
const Goals = preload("res://src/ai/ai_goals.gd")
const Personality = preload("res://src/ai/ai_personality.gd")
const LegacyAI = preload("res://tools/ai/legacy_ai_player.gd")
const Versus = preload("res://tools/ai/ai_versus.gd")
const Validator = preload("res://src/content/validator.gd")
const Vocab = preload("res://src/content/vocabulary.gd")

# Test-only cards, removed at the end of each test.
func card(id, power, health, keywords = [], extra = {}):
	var c = {"id": id, "name": id, "type": "unit", "cost": int(extra.get("cost", 2)), "power": power, "health": health,
		"keywords": keywords, "abilities": [], "text": ""}
	c.merge(extra, true)
	db.cards[id] = c
	return id

func spell(id, cost, speed, target, effects):
	var c = {"id": id, "name": id, "type": "spell", "cost": cost, "speed": speed, "effects": effects, "text": ""}
	if target != "":
		c["target"] = target
	db.cards[id] = c
	return id

func cleanup():
	for id in db.cards.keys():
		if str(id).begins_with("aitest:"):
			db.cards.erase(id)

func put(g, p, id):
	return runner.put(g, p, id)

func test_trade_predictor_reads_combat_keywords():
	var g = make_game()
	var a = put(g, 0, card("aitest:a33", 3, 3))
	var b = put(g, 1, card("aitest:b24", 2, 4))
	var out = CMath.duel(g, a, b)
	check(not out["att_dies"] and not out["blk_dies"], "3|3 into 2|4: both live")
	var q = put(g, 0, card("aitest:q33", 3, 3, ["quick_attack"]))
	var weak = put(g, 1, card("aitest:w32", 3, 2))
	out = CMath.duel(g, q, weak)
	check(out["blk_dies"] and not out["att_dies"], "Quick Attack kills first and takes no damage")
	var shield = put(g, 1, card("aitest:s21b", 2, 1, ["barrier"]))
	out = CMath.duel(g, a, shield)
	check(not out["blk_dies"], "Barrier stops the strike")
	var big = put(g, 0, card("aitest:o61", 6, 1, ["overwhelm"]))
	out = CMath.duel(g, big, b)
	check(out["nexus"] == 2 and out["blk_dies"] and out["att_dies"], "Overwhelm: 2 of 6 go through, both die")
	var tough = put(g, 1, card("aitest:t33", 1, 3, ["tough"]))
	check(not CMath.duel(g, a, tough)["blk_dies"], "Tough takes 1 less")
	var dbl = put(g, 0, card("aitest:d23", 2, 3, ["double_attack"]))
	var four = put(g, 1, card("aitest:f14", 1, 4))
	check(CMath.duel(g, dbl, four)["blk_dies"], "Double Attack strikes twice")
	check(CMath.unblocked_damage(g, dbl) == 4, "Double Attack hits the Nexus twice")
	var undying = put(g, 1, card("aitest:u21", 2, 1, ["deathless"]))
	check(not CMath.duel(g, a, undying)["blk_dies"], "Deathless survives the first death")
	cleanup()
	completed = true

func test_blocks_stop_lethal_but_do_not_chump_needlessly():
	var g = make_game()
	var ai = AIPlayer.new("midrange")
	var att = put(g, 1, card("aitest:att", 3, 3))
	var mine = put(g, 0, card("aitest:small", 1, 1))
	g.priority = 1
	g.players[1]["attack_token"] = true
	check(g.apply({"type": "attack", "player": 1, "attackers": [{"attacker": att["uid"]}]}), "enemy attacks")
	var act = ai.choose(g, 0)
	check(act["type"] == "block" and act["blocks"].is_empty(), "at 20 Nexus it does not throw a 1|1 in front of a 3|3: " + str(act))
	var g2 = make_game()
	var att2 = put(g2, 1, card("aitest:att", 3, 3))
	var mine2 = put(g2, 0, card("aitest:small", 1, 1))
	g2.players[0]["nexus"] = 3
	g2.priority = 1
	g2.players[1]["attack_token"] = true
	g2.apply({"type": "attack", "player": 1, "attackers": [{"attacker": att2["uid"]}]})
	var act2 = ai.choose(g2, 0)
	check(act2["type"] == "block" and int(act2["blocks"].get(att2["uid"], -1)) == mine2["uid"], "at 3 Nexus it chump-blocks the lethal attacker: " + str(act2))
	# A good trade: a 3|4 blocks a 3|3 (kills it and survives).
	var g3 = make_game()
	var att3 = put(g3, 1, card("aitest:att", 3, 3))
	var wall = put(g3, 0, card("aitest:wall", 3, 4))
	g3.priority = 1
	g3.players[1]["attack_token"] = true
	g3.apply({"type": "attack", "player": 1, "attackers": [{"attacker": att3["uid"]}]})
	check(int(ai.choose(g3, 0)["blocks"].get(att3["uid"], -1)) == wall["uid"], "it takes the winning block")
	cleanup()
	completed = true

func test_attacks_weigh_the_defenders_best_block():
	var g = make_game()
	var ai = AIPlayer.new("midrange")
	var mine = put(g, 0, card("aitest:m22", 2, 2))
	var wall = put(g, 1, card("aitest:wall", 3, 5))
	check(g.can_attack(0), "can attack")
	check(ai._attackers(g, 0).is_empty(), "a 2|2 does not attack into a 3|5 that kills it for free")
	var flyer = put(g, 0, card("aitest:e22", 2, 2, ["elusive"]))
	var group = ai._attackers(g, 0)
	check(group.size() == 1 and group[0]["attacker"] == flyer["uid"], "the Elusive unit attacks alone: " + str(group))
	var g2 = make_game()
	var ch = put(g2, 0, card("aitest:c44", 4, 4, ["challenger"]))
	var weak = put(g2, 1, card("aitest:w12", 1, 2))
	var big = put(g2, 1, card("aitest:b66", 6, 6))
	var g2group = ai._attackers(g2, 0)
	check(g2group.size() == 1 and g2group[0].get("challenge", -1) == weak["uid"], "Challenger pulls the unit it kills safely: " + str(g2group))
	cleanup()
	completed = true

func test_combat_tricks_and_answers_are_checked_against_passing():
	# Attacker blocked by a bigger unit: a +2|+2 trick wins the fight.
	var g = make_game()
	var ai = AIPlayer.new("midrange", "normal")
	var a = put(g, 0, card("aitest:a33", 3, 3))
	var b = put(g, 1, card("aitest:b34", 3, 4))
	check(g.apply({"type": "attack", "player": 0, "attackers": [{"attacker": a["uid"]}]}), "attack")
	check(g.apply({"type": "block", "player": 1, "blocks": {a["uid"]: b["uid"]}}), "block")
	g.players[0]["hand"] = [spell("aitest:pump", 1, "burst", "ally_unit", [{"op": "buff", "target": "chosen", "power": 2, "health": 2}])]
	var act = ai.choose(g, 0)
	check(act["type"] == "play" and act.get("target", -1) == a["uid"], "it casts the trick on its attacker: " + str(act))
	# Nothing to gain: a +1|+0 trick that changes no outcome is kept.
	var g2 = make_game()
	var a2 = put(g2, 0, card("aitest:a33", 3, 3))
	var b2 = put(g2, 1, card("aitest:b19", 1, 9))
	g2.apply({"type": "attack", "player": 0, "attackers": [{"attacker": a2["uid"]}]})
	g2.apply({"type": "block", "player": 1, "blocks": {a2["uid"]: b2["uid"]}})
	g2.players[0]["hand"] = [spell("aitest:tiny", 1, "burst", "ally_unit", [{"op": "buff", "target": "chosen", "power": 1, "health": 0}])]
	check(ai.choose(g2, 0)["type"] == "pass", "a pointless trick stays in hand")
	# The enemy aims removal at its unit: it answers with a Barrier.
	var g3 = make_game()
	var u = put(g3, 0, card("aitest:v45", 4, 5))
	g3.priority = 1
	g3.players[1]["hand"] = [spell("aitest:zap", 1, "fast", "enemy_unit", [{"op": "damage", "target": "chosen", "amount": 5}])]
	check(g3.apply({"type": "play", "player": 1, "index": 0, "target": u["uid"]}), "enemy casts removal")
	g3.players[0]["hand"] = [spell("aitest:ward", 1, "burst", "ally_unit", [{"op": "grant_keyword", "target": "chosen", "keyword": "barrier", "duration": "round"}])]
	var answer = ai.choose(g3, 0)
	check(answer["type"] == "play" and answer.get("target", -1) == u["uid"], "it protects the unit: " + str(answer))
	check(g3.apply(answer), "the answer is legal")
	g3.apply({"type": "pass", "player": g3.priority})
	check(g3.find_unit(u["uid"]) != null, "and the unit lives")
	cleanup()
	completed = true

func test_effect_scoring_reads_targets_and_synergies():
	var g = make_game()
	var ai = AIPlayer.new("midrange")
	for i in range(3):
		put(g, 1, card("aitest:e11", 1, 1))
	var sweep = {"op": "damage", "target": "all_enemies", "amount": 1}
	check(ai._score_effect(g, 0, sweep, -1) > 4.0, "a sweep that kills three 1|1s scores like three kills")
	var mine = put(g, 0, card("aitest:m11", 1, 1))
	check(ai._score_effect(g, 0, {"op": "damage", "target": "all_units", "amount": 1}, -1) < ai._score_effect(g, 0, sweep, -1), "hitting its own unit too scores less")
	check(ai._score_effect(g, 0, {"op": "damage", "target": "enemy_nexus", "amount": 3}, -1) > 0.0, "Nexus damage scores")
	g.players[1]["nexus"] = 3
	check(ai._score_effect(g, 0, {"op": "damage", "target": "enemy_nexus", "amount": 3}, -1) >= 100.0, "lethal Nexus damage wins")
	# Self-damage synergy: an ally that survives damage with something listening is worth hitting.
	var g2 = make_game()
	var host = put(g2, 0, card("aitest:host", 2, 5, [], {"abilities": [{"trigger": "on_survive_damage", "effects": [{"op": "buff", "target": "self", "power": 1, "health": 0}]}]}))
	check(ai._score_effect(g2, 0, {"op": "damage", "target": "chosen", "amount": 1}, host["uid"]) > 0.0, "self-damage that sets off a survive-damage ability is good")
	# Stun before its own attack: the enemy blocker cannot block.
	var g3 = make_game()
	put(g3, 0, card("aitest:m33", 3, 3))
	var blocker = put(g3, 1, card("aitest:b45", 4, 5))
	check(ai._score_effect(g3, 0, {"op": "stun", "target": "chosen"}, blocker["uid"]) > 0.0, "stunning a blocker before attacking is good")
	# Draws near an empty deck are bad.
	g3.players[0]["deck"] = ["base:recruit"]
	check(ai._score_effect(g3, 0, {"op": "draw", "amount": 2}, -1) < 0.0, "it does not draw itself out")
	cleanup()
	completed = true

func test_goals_level_ups_and_alternative_wins():
	var g = make_game()
	var ai = AIPlayer.new("midrange")
	var sable = put(g, 0, "base:sable")
	var before = Goals.win_progress(g, 0)
	g.players[0]["counters"]["vow_kills"] = 3
	check(is_equal_approx(Goals.win_progress(g, 0), 0.75), "Sable at 3 of 4 kills is 75%% of the way: %.2f" % Goals.win_progress(g, 0))
	check(before < 0.1, "and nothing before")
	var e_low = ai.evaluate(g, 0)
	g.players[0]["counters"]["vow_kills"] = 0
	check(e_low > ai.evaluate(g, 0), "the position is worth more near the win")
	# Deck-burn win: "if the enemy deck is empty" gets closer as the enemy deck shrinks.
	var cond = {"type": "compare", "left": {"count": "enemy_deck"}, "op": "<=", "right": 0}
	g.players[1]["deck"] = []
	for i in range(18):
		g.players[1]["deck"].append("base:recruit")
	var far = Goals.condition_progress(g, 0, cond)
	g.players[1]["deck"].resize(2)
	check(Goals.condition_progress(g, 0, cond) > far, "deck-burn progress grows as the deck shrinks")
	# Champion level-ups: progress raises a champion's worth in the evaluation.
	var g2 = make_game()
	var skarn = put(g2, 0, "base:skarn")
	var base = ai.evaluate(g2, 0)
	g2.players[0]["counters"]["cards_discarded"] = 3
	check(Goals.level_fraction(g2, skarn) > 0.7 and ai.evaluate(g2, 0) > base + 2.0, "a champion close to levelling is worth more")
	# The enemy's alternative win is judged without its hidden hand.
	var g3 = make_game()
	g3.players[1]["hand"] = ["base:sable"]
	check(AIPlayer._public_win_progress(g3, 1) == 0.0 and g3.players[1]["hand"] == ["base:sable"], "enemy hand not read, and left as it was")
	cleanup()
	completed = true

func test_personalities_and_boss_adaptation():
	for style in Vocab.PERSONALITIES:
		check(Personality.STYLES.has(style), "personality %s has weights" % style)
	var w = Personality.weights("aggressive", {"safety": 2.5, "nope": 1})
	check(w["aggression"] > 1.0 and w["safety"] == 2.5 and not w.has("nope"), "ai_weights tune a personality")
	check(AIPlayer.new("not_a_style").personality == "midrange", "unknown styles play as midrange")
	# Landmark style keeps building landmarks where midrange stops at 2.
	var g = make_game()
	var lm = card("aitest:lm", 0, 0, [], {"type": "landmark", "cost": 2})
	db.cards[lm].erase("power")
	db.cards[lm].erase("health")
	for i in range(2):
		g.place_landmark(0, lm)
	check(AIPlayer.new("midrange")._score_play(g, 0, db.cards[lm], -1) < 0.0, "midrange keeps 2 landmarks")
	check(AIPlayer.new("landmark")._score_play(g, 0, db.cards[lm], -1) > 0.0, "landmark style plays a third")
	# Equipment and champion styles value their focus more.
	var g2 = make_game()
	var champ = put(g2, 0, "base:skarn")
	check(AIPlayer.new("champion")._value(g2, champ) > AIPlayer.new("midrange")._value(g2, champ), "champion style values champions more")
	# auto reads its own deck.
	var g3 = make_game()
	g3.players[0]["deck"] = []
	for i in range(10):
		g3.players[0]["deck"].append(lm)
	check(AIPlayer.read_deck_style(g3, 0) == "landmark", "a landmark deck reads as landmark")
	# Boss: presses when it wins the damage race, walls up when it loses it.
	var g4 = make_game()
	for i in range(3):
		put(g4, 1, card("aitest:boss55", 5, 5))
	g4.players[0]["nexus"] = 8
	var boss = AIPlayer.new("boss")
	boss._prepare(g4, 1)
	var ahead = float(boss.weights()["aggression"])
	var g5 = make_game()
	for i in range(3):
		put(g5, 0, card("aitest:boss55", 5, 5))
	g5.players[1]["nexus"] = 8
	var boss2 = AIPlayer.new("boss")
	boss2._prepare(g5, 1)
	check(ahead > float(boss2.weights()["aggression"]) and float(boss2.weights()["safety"]) > float(boss.weights()["safety"]), "boss presses when ahead (%.2f) and guards when behind" % ahead)
	cleanup()
	completed = true

func test_ai_weights_are_validated():
	var v = Validator.new(db)
	var enc = db.encounters.values()[0].duplicate(true)
	enc["enemy"]["personality"] = "boss"
	enc["enemy"]["ai_weights"] = {"aggression": 1.5}
	check(v.validate("encounters", enc).is_empty(), "boss personality with weights is valid")
	enc["enemy"]["ai_weights"] = {"aggression": "lots", "made_up": 1}
	check(v.validate("encounters", enc).size() >= 2, "bad weights are rejected")
	completed = true

func test_every_personality_and_level_plays_legal_games():
	var champs = db.champions.keys()
	champs.sort()
	var i = 0
	for style in Vocab.PERSONALITIES:
		var level = ["easy", "normal", "hard"][i % 3]
		var gm = Combat.new(db, 300 + i)
		gm.setup({"player": {"deck": db.champions[champs[i % champs.size()]]["starter_deck"]}, "enemy": {"deck": db.champions[champs[(i * 5 + 2) % champs.size()]]["starter_deck"]}})
		var bots = [AIPlayer.new("midrange", "normal"), AIPlayer.new(style, level)]
		var steps = 0
		var illegal = 0
		while gm.phase != "over" and gm.error == "" and steps < 3000:
			steps += 1
			var p = gm.priority
			if gm.phase == "mulligan":
				p = 0 if not gm.players[0]["mulligan_done"] else 1
			if not gm.apply(bots[p].choose(gm, p)):
				illegal += 1
				break
		check(illegal == 0 and gm.phase == "over" and gm.error == "", "%s (%s) plays a whole legal game" % [style, level])
		i += 1
	completed = true

func test_normal_and_boss_use_only_public_information():
	var decks = ["base:starter_veyra", "base:starter_orla", "base:starter_kael"]
	var compared = 0
	for i in range(3):
		var gm = Combat.new(db, 60 + i)
		gm.setup({"player": {"deck": decks[i], "nexus": 20}, "enemy": {"deck": decks[(i + 1) % 3], "nexus": 20}})
		var bots = [AIPlayer.new("midrange", "normal"), AIPlayer.new("midrange", "normal")]
		var thinkers = [AIPlayer.new("midrange", "normal"), AIPlayer.new("boss", "hard")]
		var steps = 0
		while gm.phase != "over" and steps < 300:
			steps += 1
			var p = gm.priority
			if gm.phase == "mulligan":
				p = 0 if not gm.players[0]["mulligan_done"] else 1
			if p == 1 and gm.phase != "mulligan" and steps % 4 == 0:
				for t in thinkers:
					var before = JSON.stringify(gm.players)
					var rng_before = gm.rng.state
					var pick = JSON.stringify(t.choose(gm, 1))
					check(JSON.stringify(gm.players) == before and gm.rng.state == rng_before, "thinking leaves the battle and its random numbers alone")
					var other = gm.clone()
					var hand = other.players[0]["hand"]
					for k in range(hand.size()):
						hand[k] = "base:spark" if hand[k] != "base:spark" else "base:recruit"
					other.players[0]["deck"].reverse()
					check(JSON.stringify(t.choose(other, 1)) == pick, "%s: same decision with different hidden cards (step %d)" % [t.personality, steps])
					compared += 1
			if not gm.apply(bots[p].choose(gm, p)):
				break
	check(compared >= 10, "compared %d decisions" % compared)
	completed = true

func test_new_ai_beats_the_old_ai():
	var r = Versus.duel(db, func(): return AIPlayer.new("midrange", "normal"), func(): return LegacyAI.new("midrange", "normal"), 80, 500)
	check(r["illegal"] == 0, "no illegal moves")
	check(r["a"] > r["b"] + 8, "new Normal beats old Normal: %d - %d" % [r["a"], r["b"]])
	var e = Versus.duel(db, func(): return AIPlayer.new("midrange", "easy"), func(): return AIPlayer.new("midrange", "normal"), 30, 700)
	check(e["a"] < e["b"], "Easy still loses to Normal: %d - %d" % [e["a"], e["b"]])
	completed = true
