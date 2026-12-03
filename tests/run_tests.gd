extends SceneTree
# Run: godot --headless --path . -s tests/run_tests.gd
const CardDB = preload("res://src/engine/card_db.gd")
const Combat = preload("res://src/engine/combat.gd")
const AIPlayer = preload("res://src/ai/ai_player.gd")
const SaveSystem = preload("res://src/save/save_system.gd")

var db
var failures = 0
var checks = 0
var current = ""

func _init():
	db = CardDB.new()
	check(db.load_pack("res://content/base"), "content loads: " + str(db.errors))
	var names = []
	for m in get_method_list():
		if m["name"].begins_with("test_"):
			names.append(m["name"])
	for n in names:
		current = n
		var before = checks
		call(n)
		check(checks > before, "test ran at least one assertion")
	print("%d checks, %d failures, %d tests" % [checks, failures, names.size()])
	quit(1 if failures > 0 else 0)

func check(ok, label):
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL %s: %s" % [current, label])

# A game in round 1 with empty hands and boards; player 0 holds priority and the token.
func make_game(powers = []):
	var g = Combat.new(db, 7)
	var filler = []
	for i in range(30):
		filler.append("base:recruit")
	g.setup({"player": {"cards": filler, "powers": powers}, "enemy": {"cards": filler}})
	g.apply({"type": "mulligan", "player": 0, "indices": []})
	g.apply({"type": "mulligan", "player": 1, "indices": []})
	for pl in g.players:
		pl["hand"] = []
		pl["gems"] = 10
		pl["mana"] = 10
	return g

func put(g, p, id) -> Variant:
	var u = g.summon(p, id)
	g.events.clear()
	return u

func fight(g, a, b = null, challenge = false):
	var entry = {"attacker": a["uid"]}
	if challenge:
		entry["challenge"] = b["uid"]
	check(g.apply({"type": "attack", "player": 0, "attackers": [entry]}), "attack accepted")
	var blocks = {}
	if b != null and not challenge:
		blocks[a["uid"]] = b["uid"]
	check(g.apply({"type": "block", "player": 1, "blocks": blocks}), "block accepted")
	check(g.apply({"type": "pass", "player": 0}), "combat resolves")

func test_all_scripts_compile():
	for path in ["res://src/engine/rng.gd", "res://src/engine/card_db.gd", "res://src/engine/effects.gd",
			"res://src/engine/combat.gd", "res://src/ai/ai_player.gd", "res://src/save/save_system.gd",
			"res://src/ui/main.gd"]:
		var script = load(path)
		check(script != null and script.can_instantiate(), "compiles: " + path)

func test_round_one_and_spell_mana():
	var g = make_game()
	check(g.round_num == 1 and g.priority == 0 and g.players[0]["attack_token"], "round one state")
	g.players[0]["mana"] = 5
	g.apply({"type": "pass", "player": 0})
	g.apply({"type": "pass", "player": 1})
	check(g.round_num == 2 and g.priority == 1, "token alternates")
	check(g.players[0]["spell_mana"] == 3, "spell mana capped at 3")
	check(g.players[0]["mana"] == g.players[0]["gems"], "mana refilled")

func test_illegal_actions_rejected():
	var g = make_game()
	check(not g.apply({"type": "pass", "player": 1}), "no priority")
	check(not g.apply({"type": "play", "player": 0, "index": 5}), "bad index")
	g.players[0]["hand"] = ["base:spark"]
	var own = put(g, 0, "base:recruit")
	check(not g.apply({"type": "play", "player": 0, "index": 0, "target": 999}), "bad target")
	check(g.players[0]["mana"] == 10 and g.health_of(own) == 1, "nothing changed")

func test_unblocked_attack():
	var g = make_game()
	fight(g, put(g, 0, "base:brute"))
	check(g.players[1]["nexus"] == 16, "nexus damaged")
	check(not g.players[0]["attack_token"], "token consumed")

func test_overwhelm_and_tough():
	var g = make_game()
	fight(g, put(g, 0, "base:colossus"), put(g, 1, "base:recruit"))
	check(g.players[1]["nexus"] == 14, "excess goes to nexus")
	g = make_game()
	var s = put(g, 1, "base:shieldbearer")
	fight(g, put(g, 0, "base:recruit"), s)
	check(g.health_of(s) == 3, "tough reduces damage")

func test_quick_attack():
	var g = make_game()
	var a = put(g, 0, "base:skirmisher")
	fight(g, a, put(g, 1, "base:moth"))
	check(g.find_unit(a["uid"]) != null and g.players[1]["board"].is_empty(), "no retaliation")

func test_elusive_and_fearsome():
	var g = make_game()
	var r = put(g, 1, "base:recruit")
	check(not g.can_block(r, put(g, 0, "base:moth")), "elusive")
	check(not g.can_block(r, put(g, 0, "base:horror")), "fearsome")

func test_challenger_and_levelup():
	var g = make_game()
	var k = put(g, 0, "base:kael")
	k["kills"] = 1
	fight(g, k, put(g, 1, "base:recruit"), true)
	check(k["card"] == "base:kael_2", "levelled after second kill")

func test_barrier_and_lifesteal():
	var g = make_game()
	var leech = put(g, 0, "base:leech")
	var d = put(g, 1, "base:recruit")
	d["keywords"].append("barrier")
	g.players[0]["nexus"] = 10
	fight(g, leech, d)
	check(g.health_of(d) == 1 and g.players[0]["nexus"] == 10, "barrier blocks, nothing drained")

func test_ephemeral_trade():
	var g = make_game()
	fight(g, put(g, 0, "base:wisp"), put(g, 1, "base:brute"))
	check(g.players[0]["board"].is_empty(), "ephemeral dies")
	check(g.health_of(g.players[1]["board"][0]) == 2, "its strike landed")

func test_last_breath():
	var g = make_game()
	fight(g, put(g, 0, "base:mourner"), put(g, 1, "base:brute"))
	check(g.players[0]["board"].size() == 1 and g.players[0]["board"][0]["card"] == "base:wisp", "wisp summoned")

func test_scout_keeps_token_once():
	var g = make_game()
	fight(g, put(g, 0, "base:ranger"))
	check(g.players[0]["attack_token"], "scout keeps token")

func test_fast_spell_uses_stack():
	var g = make_game()
	var t = put(g, 1, "base:brute")
	g.players[0]["hand"] = ["base:bolt"]
	g.apply({"type": "play", "player": 0, "index": 0, "target": t["uid"]})
	check(g.stack.size() == 1 and g.health_of(t) == 4 and g.priority == 1, "waits for response")
	g.apply({"type": "pass", "player": 1})
	check(g.stack.is_empty() and g.health_of(t) == 1 and g.priority == 1, "resolves")

func test_red_harvest_once_per_round():
	var g = make_game(["base:power_red_harvest"])
	var u = put(g, 0, "base:troll")
	g.players[0]["hand"] = ["base:spark", "base:spark"]
	for i in range(2):
		g.apply({"type": "play", "player": 0, "index": 0, "target": u["uid"]})
	check(g.power_of(u) == 5 and g.players[1]["nexus"] == 17, "buff and drain exactly once")

func test_effect_loop_is_stopped():
	db.cards["test:looper"] = {"id": "test:looper", "name": "Looper", "type": "unit", "cost": 1,
		"power": 1, "health": 999999, "abilities": [{"trigger": "on_survive_damage",
		"effects": [{"op": "damage", "target": "self", "amount": 1}]}]}
	var g = make_game()
	var u = put(g, 0, "test:looper")
	g.players[0]["hand"] = ["base:spark"]
	g.apply({"type": "play", "player": 0, "index": 0, "target": u["uid"]})
	check(g.error.begins_with("Effect loop"), "loop detected")
	db.cards.erase("test:looper")

func test_deck_out_loses():
	var g = make_game()
	g.players[1]["deck"] = []
	g.apply({"type": "pass", "player": 0})
	g.apply({"type": "pass", "player": 1})
	check(g.phase == "over" and g.winner == 0, "empty deck loses")

func simulate(seed_value):
	var g = Combat.new(db, seed_value)
	g.setup(db.encounters["base:enc_pit"])
	var bots = [AIPlayer.new("midrange"), AIPlayer.new("aggressive")]
	var steps = 0
	while g.phase != "over" and steps < 2000 and g.error == "":
		steps += 1
		var p = g.priority
		if g.phase == "mulligan":
			p = 0 if not g.players[0]["mulligan_done"] else 1
		var action = bots[p].choose(g, p)
		if not g.apply(action):
			check(false, "seed %d illegal AI action %s in %s" % [seed_value, str(action), g.phase])
			break
	return g

func test_ai_games_finish():
	for s in range(1, 51):
		var g = simulate(s)
		check(g.phase == "over" and g.error == "", "seed %d finishes" % s)

func test_determinism():
	var a = simulate(99)
	var b = simulate(99)
	check(str(a.history) == str(b.history) and str(a.players) == str(b.players), "same seed, same game")

func test_save_backup_recovery():
	var s = SaveSystem.new("user://test_profiles")
	var d = s.new_profile("t")
	check(s.save("t", d), "first save")
	d["wins"] = 3
	check(s.save("t", d), "second save")
	check(s.load_profile("t")["wins"] == 3, "reload")
	var f = FileAccess.open("user://test_profiles/t.json", FileAccess.WRITE)
	f.store_string("{broken")
	f.close()
	check(s.load_profile("t")["wins"] == 0, "falls back to backup")
