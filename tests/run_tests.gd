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
var completed = false

func _initialize():
	db = CardDB.new()
	check(db.load_pack("res://content/base"), "content loads: " + str(db.errors))
	var names = []
	for m in get_method_list():
		if m["name"].begins_with("test_"):
			names.append(m["name"])
	for n in names:
		current = n
		completed = false
		call(n)
		# A script error aborts a test before it can set this flag.
		check(completed, "test reached its end")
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
			"res://src/ui/main.gd", "res://src/ui/card_view.gd"]:
		var script = load(path)
		check(script != null and script.can_instantiate(), "compiles: " + path)
	completed = true

func test_round_one_and_spell_mana():
	var g = make_game()
	check(g.round_num == 1 and g.priority == 0 and g.players[0]["attack_token"], "round one state")
	g.players[0]["mana"] = 5
	g.apply({"type": "pass", "player": 0})
	g.apply({"type": "pass", "player": 1})
	check(g.round_num == 2 and g.priority == 1, "token alternates")
	check(g.players[0]["spell_mana"] == 3, "spell mana capped at 3")
	check(g.players[0]["mana"] == g.players[0]["gems"], "mana refilled")
	completed = true

func test_illegal_actions_rejected():
	var g = make_game()
	check(not g.apply({"type": "pass", "player": 1}), "no priority")
	check(not g.apply({"type": "play", "player": 0, "index": 5}), "bad index")
	g.players[0]["hand"] = ["base:spark"]
	var own = put(g, 0, "base:recruit")
	check(not g.apply({"type": "play", "player": 0, "index": 0, "target": 999}), "bad target")
	check(g.players[0]["mana"] == 10 and g.health_of(own) == 1, "nothing changed")
	completed = true

func test_unblocked_attack():
	var g = make_game()
	fight(g, put(g, 0, "base:brute"))
	check(g.players[1]["nexus"] == 16, "nexus damaged")
	check(not g.players[0]["attack_token"], "token consumed")
	completed = true

func test_overwhelm_and_tough():
	var g = make_game()
	fight(g, put(g, 0, "base:colossus"), put(g, 1, "base:recruit"))
	check(g.players[1]["nexus"] == 14, "excess goes to nexus")
	g = make_game()
	var s = put(g, 1, "base:shieldbearer")
	fight(g, put(g, 0, "base:recruit"), s)
	check(g.health_of(s) == 3, "tough reduces damage")
	completed = true

func test_quick_attack():
	var g = make_game()
	var a = put(g, 0, "base:skirmisher")
	fight(g, a, put(g, 1, "base:moth"))
	check(g.find_unit(a["uid"]) != null and g.players[1]["board"].is_empty(), "no retaliation")
	completed = true

func test_elusive_and_fearsome():
	var g = make_game()
	var r = put(g, 1, "base:recruit")
	check(not g.can_block(r, put(g, 0, "base:moth")), "elusive")
	check(not g.can_block(r, put(g, 0, "base:horror")), "fearsome")
	completed = true

func test_challenger_and_levelup():
	var g = make_game()
	var k = put(g, 0, "base:kael")
	k["kills"] = 1
	fight(g, k, put(g, 1, "base:recruit"), true)
	check(k["card"] == "base:kael_2", "levelled after second kill")
	completed = true

func test_barrier_and_lifesteal():
	var g = make_game()
	var leech = put(g, 0, "base:leech")
	var d = put(g, 1, "base:recruit")
	d["keywords"].append("barrier")
	g.players[0]["nexus"] = 10
	fight(g, leech, d)
	check(g.health_of(d) == 1 and g.players[0]["nexus"] == 10, "barrier blocks, nothing drained")
	completed = true

func test_ephemeral_trade():
	var g = make_game()
	fight(g, put(g, 0, "base:wisp"), put(g, 1, "base:brute"))
	check(g.players[0]["board"].is_empty(), "ephemeral dies")
	check(g.health_of(g.players[1]["board"][0]) == 2, "its strike landed")
	completed = true

func test_last_breath():
	var g = make_game()
	fight(g, put(g, 0, "base:mourner"), put(g, 1, "base:brute"))
	check(g.players[0]["board"].size() == 1 and g.players[0]["board"][0]["card"] == "base:wisp", "wisp summoned")
	completed = true

func test_scout_keeps_token_once():
	var g = make_game()
	fight(g, put(g, 0, "base:ranger"))
	check(g.players[0]["attack_token"], "scout keeps token")
	completed = true

func test_fast_spell_uses_stack():
	var g = make_game()
	var t = put(g, 1, "base:brute")
	g.players[0]["hand"] = ["base:bolt"]
	g.apply({"type": "play", "player": 0, "index": 0, "target": t["uid"]})
	check(g.stack.size() == 1 and g.health_of(t) == 4 and g.priority == 1, "waits for response")
	g.apply({"type": "pass", "player": 1})
	check(g.stack.is_empty() and g.health_of(t) == 1 and g.priority == 1, "resolves")
	completed = true

func test_red_harvest_once_per_round():
	var g = make_game(["base:power_red_harvest"])
	var u = put(g, 0, "base:troll")
	g.players[0]["hand"] = ["base:spark", "base:spark"]
	for i in range(2):
		g.apply({"type": "play", "player": 0, "index": 0, "target": u["uid"]})
	check(g.power_of(u) == 5 and g.players[1]["nexus"] == 17, "buff and drain exactly once")
	completed = true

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
	completed = true

func test_deck_out_loses():
	var g = make_game()
	g.players[1]["deck"] = []
	g.apply({"type": "pass", "player": 0})
	g.apply({"type": "pass", "player": 1})
	check(g.phase == "over" and g.winner == 0, "empty deck loses")
	completed = true

func simulate(seed_value, encounter = "base:enc_pit"):
	var g = Combat.new(db, seed_value)
	g.setup(db.encounters[encounter])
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
	completed = true

func test_determinism():
	var a = simulate(99)
	var b = simulate(99)
	check(str(a.history) == str(b.history) and str(a.players) == str(b.players), "same seed, same game")
	completed = true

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
	completed = true

# ---------- equipment ----------
func give(g, id, mana = 10):
	g.players[0]["hand"] = [id]
	g.players[0]["mana"] = mana

func play_on(g, target = -1):
	return g.apply({"type": "play", "player": 0, "index": 0, "target": target})

func end_round(g):
	var first = g.priority
	g.apply({"type": "pass", "player": first})
	g.apply({"type": "pass", "player": 1 - first})

func test_equipment_grants_stats_and_keywords():
	var g = make_game()
	var u = put(g, 0, "base:recruit")
	give(g, "base:fang")
	check(play_on(g, u["uid"]), "equip accepted")
	check(g.power_of(u) == 4 and g.health_of(u) == 2, "stats added")
	check(g.has_kw(u, "quick_attack"), "keyword added")
	check(g.players[0]["hand"].is_empty() and g.priority == 1, "card used and priority passed")
	completed = true

func test_equipment_may_use_spell_mana_but_landmarks_may_not():
	var g = make_game()
	var u = put(g, 0, "base:recruit")
	give(g, "base:oath_plate", 0)
	g.players[0]["spell_mana"] = 2
	check(play_on(g, u["uid"]) and g.players[0]["spell_mana"] == 0, "equipment uses spell mana")
	g.priority = 0
	give(g, "base:pyre", 0)
	g.players[0]["spell_mana"] = 3
	check(not g.can_play(0, 0), "landmark cannot")
	completed = true

func test_equipment_needs_an_ally_and_a_quiet_board():
	var g = make_game()
	put(g, 1, "base:recruit")
	give(g, "base:iron_edge")
	check(not g.can_play(0, 0) and g.why_not_playable(0, 0).contains("target"), "no ally to equip")
	var u = put(g, 0, "base:recruit")
	check(g.can_play(0, 0), "playable with an ally")
	g.apply({"type": "attack", "player": 0, "attackers": [{"attacker": u["uid"]}]})
	g.apply({"type": "block", "player": 1, "blocks": {}})
	check(g.phase == "combat_response" and not g.can_play(0, 0), "not during combat")
	completed = true

func test_equipment_returns_and_is_limited_to_once_per_round():
	var g = make_game()
	var u = put(g, 0, "base:recruit")
	give(g, "base:iron_edge")
	play_on(g, u["uid"])
	g.apply({"type": "pass", "player": 1})
	give(g, "base:spark")
	check(play_on(g, u["uid"]), "spark accepted")
	check(g.find_unit(u["uid"]) == null and g.players[0]["hand"] == ["base:iron_edge"], "returned to hand")
	var v = put(g, 0, "base:recruit")
	check(g.why_not_playable(0, 0).contains("already"), "locked this round")
	end_round(g)
	g.priority = 0
	g.players[0]["mana"] = 10
	var index = g.players[0]["hand"].find("base:iron_edge")
	check(g.apply({"type": "play", "player": 0, "index": index, "target": v["uid"]}), "playable next round")
	completed = true

func test_equipment_replacement():
	var g = make_game()
	var u = put(g, 0, "base:troll")
	give(g, "base:oath_plate")
	play_on(g, u["uid"])
	u["damage"] = 6
	g.priority = 0
	give(g, "base:iron_edge")
	check(play_on(g, u["uid"]), "swap accepted")
	check(u["equip"] == "base:iron_edge" and g.players[0]["hand"] == ["base:oath_plate"], "old one returned")
	check(g.find_unit(u["uid"]) != null and g.health_of(u) == 1, "swap never kills")
	check(g.power_of(u) == 5 and not g.has_kw(u, "tough"), "old bonuses removed")
	completed = true

func test_on_equip_and_tempered_steel():
	var g = make_game(["base:power_tempered_steel"])
	var u = put(g, 0, "base:recruit")
	give(g, "base:satchel")
	play_on(g, u["uid"])
	check(g.players[0]["hand"].size() == 1, "satchel draws")
	check(g.power_of(u) == 3 and g.health_of(u) == 3, "satchel plus power bonus")
	completed = true

func test_orla_levels_up_by_equipping():
	var g = make_game()
	var o = put(g, 0, "base:orla")
	g.players[0]["counters"]["allies_equipped"] = 2
	give(g, "base:iron_edge")
	play_on(g, o["uid"])
	check(o["card"] == "base:orla_2", "levelled")
	check(g.power_of(o) == 5 and g.health_of(o) == 5, "levelled stats keep equipment")
	completed = true

# ---------- landmarks ----------
func test_landmark_takes_a_slot_and_cannot_fight():
	var g = make_game()
	give(g, "base:pyre")
	check(play_on(g), "landmark played")
	check(g.players[0]["landmarks"].size() == 1 and g.board_ids(0).is_empty(), "not a unit")
	check(g.players[0]["landmarks"][0]["countdown"] == 2 and g.priority == 1, "countdown set")
	g.priority = 0
	check(not g.can_attack(0), "cannot attack")
	for i in range(5):
		put(g, 0, "base:recruit")
	give(g, "base:recruit")
	check(not g.can_play(0, 0) and g.summon(0, "base:recruit") == null, "board full")
	completed = true

func test_countdown_completes_after_two_rounds():
	var g = make_game()
	give(g, "base:pyre")
	play_on(g)
	end_round(g)
	check(g.players[0]["landmarks"][0]["countdown"] == 1, "ticks at round start")
	end_round(g)
	check(g.players[0]["landmarks"].is_empty(), "destroyed")
	check(g.players[0]["board"].size() == 1 and g.players[0]["board"][0]["card"] == "base:brute", "effect happened")
	completed = true

func test_hasten_and_sennet_level_up():
	var g = make_game()
	var s = put(g, 0, "base:sennet")
	g.players[0]["counters"]["countdowns_completed"] = 1
	var l = g.place_landmark(0, "base:pyre")
	g.events.clear()
	give(g, "base:hasten")
	check(play_on(g, l["uid"]), "hasten accepted")
	check(g.players[0]["landmarks"].is_empty() and g.players[0]["board"].size() == 2, "finished early")
	check(s["card"] == "base:sennet_2", "levelled")
	completed = true

func test_demolish_targets_enemy_landmarks_only():
	var g = make_game()
	var mine = g.place_landmark(0, "base:shrine")
	var theirs = g.place_landmark(1, "base:shrine")
	g.events.clear()
	give(g, "base:demolish")
	check(not play_on(g, mine["uid"]), "own landmark rejected")
	check(play_on(g, theirs["uid"]) and g.stack.size() == 1, "fast spell waits")
	g.apply({"type": "pass", "player": 1})
	check(g.players[1]["landmarks"].is_empty() and g.players[0]["landmarks"].size() == 1, "destroyed")
	completed = true

func test_shrine_heals_at_round_end():
	var g = make_game()
	g.place_landmark(0, "base:shrine")
	g.events.clear()
	g.players[0]["nexus"] = 10
	end_round(g)
	check(g.players[0]["nexus"] == 12, "healed")
	completed = true

func test_countdown_power_trigger():
	db.powers["test:bell"] = {"id": "test:bell", "abilities": [{"trigger": "ally_countdown_completes",
		"effects": [{"op": "damage", "target": "enemy_nexus", "amount": 2}]}]}
	var g = make_game(["test:bell"])
	var l = g.place_landmark(0, "base:archive")
	g.advance_countdown(l, 2)
	g.apply({"type": "pass", "player": 0})
	check(g.players[1]["nexus"] == 18 and g.players[0]["hand"].size() == 2, "power and draw")
	db.powers.erase("test:bell")
	completed = true

func test_ai_uses_new_card_types():
	var equips = 0
	var countdowns = 0
	for s in range(1, 51):
		var g = simulate(s, "base:enc_hours")
		check(g.phase == "over" and g.error == "", "seed %d finishes" % s)
		equips += g.players[0]["counters"].get("allies_equipped", 0)
		countdowns += g.players[1]["counters"].get("countdowns_completed", 0)
	check(equips > 0, "AI equips")
	check(countdowns > 0, "AI countdowns finish")
	completed = true

# ---------- UI ----------
func make_ui(seed_value):
	var ui_script = load("res://src/ui/main.gd")
	var ui = ui_script.new()
	ui.save_root = "user://test_profiles"
	ui._ready()
	check(ui.screen == "menu" and ui.render_count == 1, "menu draws")
	ui.start_game("base:enc_hours", seed_value)
	check(ui.screen == "combat" and ui.render_count == 2, "board draws")
	return ui

func test_ui_plays_a_full_match():
	var ui = make_ui(21)
	ui._on_hand(0)
	check(ui.mulligan_pick == [0], "mulligan pick")
	ui._on_hand(0)
	ui._on_confirm_mulligan()
	var bot = AIPlayer.new("midrange")
	var steps = 0
	while ui.game.phase != "over" and steps < 1500 and ui.game.error == "":
		steps += 1
		var before = ui.render_count
		ui._do(bot.choose(ui.game, 0))
		if ui.render_count <= before or ui.message != "":
			check(false, "UI failed at step %d: %s" % [steps, ui.message])
			break
	check(ui.game.phase == "over", "match finishes")
	ui.show_menu()
	check(ui.screen == "menu", "back to menu")
	ui.free()
	completed = true

func test_ui_clicks():
	var ui = make_ui(5)
	ui._on_confirm_mulligan()
	var g = ui.game
	for pl in g.players:
		pl["hand"] = []
		pl["board"] = []
		pl["mana"] = 10
	var kael = g.summon(0, "base:kael")
	var foe = g.summon(1, "base:recruit")
	g.events.clear()
	ui._refresh()
	# Challenger selection
	ui._on_unit(kael["uid"], 0)
	ui._on_unit(foe["uid"], 1)
	check(ui.attack_group.get(kael["uid"], -1) == foe["uid"], "challenge chosen")
	ui._on_clear()
	check(ui.attack_group.is_empty(), "cleared")
	# Equipment targeting
	g.players[0]["hand"] = ["base:iron_edge"]
	ui._refresh()
	ui._on_hand(0)
	check(ui.selected_hand == 0, "waiting for a target")
	ui._on_unit(foe["uid"], 1)
	check(ui.message != "", "enemy is not a valid target")
	ui._on_unit(kael["uid"], 0)
	check(kael["equip"] == "base:iron_edge", "equipped by clicking")
	# Unplayable card explains why
	g.players[0]["hand"] = ["base:colossus"]
	g.players[0]["mana"] = 0
	ui._on_hand(0)
	check(ui.message.contains("mana"), "reason shown")
	# Blocking by clicking
	g.players[0]["hand"] = []
	g.players[1]["hand"] = []
	g.phase = "main"
	g.priority = 1
	g.players[1]["attack_token"] = true
	check(g.apply({"type": "attack", "player": 1, "attackers": [{"attacker": foe["uid"]}]}), "enemy attacks")
	ui._reset_selection()
	ui._refresh()
	ui._on_unit(kael["uid"], 0)
	ui._on_unit(foe["uid"], 1)
	check(ui.blocks.get(foe["uid"], -1) == kael["uid"], "block chosen")
	ui._on_confirm_blocks()
	check(g.find_unit(foe["uid"]) == null, "combat resolved")
	ui.free()
	completed = true
