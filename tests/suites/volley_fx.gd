extends "res://tests/suite.gd"
# Volley blades and other damage outside combat get an animation of their own (battle_fx.gd, battle_juice.gd):
# a Volley's Spectral Blades fly into their targets as swords of light (even though they vanish in the same
# move), attackers that die in the move still charge in (as their ghost), and damage from abilities and spells
# (op damage/drain, Duel, the Wyrm) flies as a bolt from its source and lands when the bolt arrives.
const BattleFx = preload("res://src/ui/battle_fx.gd")
const Juice = preload("res://src/ui/battle_juice.gd")
const Effects = preload("res://src/engine/effects.gd")

func _find_all(steps, anim) -> Array:
	return steps.filter(func(s): return s["anim"] == anim)

func _find(steps, anim, key = "", value = null) -> Variant:
	for s in steps:
		if s["anim"] == anim and (key == "" or s.get(key) == value):
			return s
	return null

func _resolve(g):
	check(g.apply({"type": "block", "player": 1, "blocks": {}}), "no blocks")
	check(g.apply({"type": "pass", "player": 0}), "combat resolves")

func test_volley_blades_fly_into_the_nexus():
	var g = make_game()
	g.volley(0, "", 2)
	check(g.phase == "block" and g.attacks.size() == 2, "two blades attack")
	var blades = g.players[0]["board"].map(func(u): return u["uid"])
	check(g.players[0]["board"].all(func(u): return u.get("volley", false)), "the blades are marked as a Volley's")
	# the blades were drawn in the lanes, then strike and vanish in one move
	var before = BattleFx.snapshot(g)
	var start = g.fx.size()
	_resolve(g)
	check(g.players[0]["board"].is_empty() and g.players[1]["nexus"] == 18, "the blades struck and vanished")
	var strikes = g.fx.slice(start).filter(func(e): return e.get("t") == "strike")
	check(strikes.size() == 2 and strikes.all(func(e): return e["blade"] and e["card"] == Combat.VOLLEY_CARD), "strikes say they were blades")
	var steps = BattleFx.plan(before, BattleFx.snapshot(g), g.fx.slice(start), "full")
	var lunges = _find_all(steps, "lunge")
	check(lunges.size() == 2 and lunges.all(func(s): return s["blade"] and s["nexus"] == 1 and s["side"] == 0 and blades.has(s["uid"])),
		"each blade flies at the enemy Nexus: " + str(lunges))
	var hits = _find_all(steps, "nexus_hit")
	check(hits.size() == 2 and is_equal_approx(hits[0]["at"], lunges[0]["at"] + BattleFx.LUNGE_IN)
		and is_equal_approx(hits[1]["at"], lunges[1]["at"] + BattleFx.LUNGE_IN), "each hit lands as its blade arrives")
	var deaths = _find_all(steps, "death")
	check(deaths.size() == 2 and deaths.all(func(d): return d["at"] > lunges[1]["at"]), "the blades fade after they have struck")
	# reduced effects: no flying (flashes and numbers only)
	var red = BattleFx.plan(before, BattleFx.snapshot(g), g.fx.slice(start), "reduced")
	check(_find(red, "lunge") == null and _find(red, "nexus_hit") != null, "reduced: the hits show without the flight")
	completed = true

func test_blades_never_drawn_still_fly():
	# summoned, striking and gone between two renders (Auto pass): they fly in from your side of the table
	var g = make_game()
	var before = BattleFx.snapshot(g)
	var start = g.fx.size()
	g.volley(0, "", 1, 2)
	_resolve(g)
	var steps = BattleFx.plan(before, BattleFx.snapshot(g), g.fx.slice(start), "full")
	var lunge = _find(steps, "lunge")
	check(lunge != null and lunge["blade"] and lunge["nexus"] == 1 and lunge["card"] == Combat.VOLLEY_CARD, "the blade still flies")
	check(_find(steps, "nexus_hit", "side", 1)["amount"] == 3, "and hits for its Power")
	completed = true

func test_blocked_blade_strikes_the_blocker():
	var g = make_game()
	var wall = runner.put(g, 1, "base:troll")
	g.volley(0, "", 1)
	var blade = g.players[0]["board"][0]
	var before = BattleFx.snapshot(g)
	var start = g.fx.size()
	check(g.apply({"type": "block", "player": 1, "blocks": {blade["uid"]: wall["uid"]}}), "blocked")
	check(g.apply({"type": "pass", "player": 0}), "resolves")
	var steps = BattleFx.plan(before, BattleFx.snapshot(g), g.fx.slice(start), "full")
	var lunge = _find(steps, "lunge", "uid", blade["uid"])
	check(lunge != null and lunge["blade"] and lunge["target"] == wall["uid"], "the blade flies at its blocker")
	check(_find(steps, "hit", "uid", wall["uid"]) != null, "the blocker is hit")
	# an ordinary attacker is no blade
	var g2 = make_game()
	var a = runner.put(g2, 0, "base:recruit")
	before = BattleFx.snapshot(g2)
	start = g2.fx.size()
	runner.fight(g2, a)
	check(not _find(BattleFx.plan(before, BattleFx.snapshot(g2), g2.fx.slice(start), "full"), "lunge")["blade"], "a unit charges as before")
	completed = true

func test_ability_damage_flies_from_its_source():
	var g = make_game()
	var src = runner.put(g, 0, "base:recruit")
	var e1 = runner.put(g, 1, "base:troll")
	var e2 = runner.put(g, 1, "base:troll")
	var before = BattleFx.snapshot(g)
	var start = g.fx.size()
	Effects.run_list(g, [{"op": "damage", "target": "all_enemies", "amount": 1}, {"op": "damage", "target": "enemy_nexus", "amount": 2}],
		{"player": 0, "source": src["uid"]}, 1)
	var zaps_fx = g.fx.slice(start).filter(func(e): return e.get("t") == "zap")
	check(zaps_fx.size() == 3, "one zap per target: " + str(zaps_fx))
	var steps = BattleFx.plan(before, BattleFx.snapshot(g), g.fx.slice(start), "full")
	var zaps = _find_all(steps, "zap")
	check(zaps.size() == 3 and zaps.all(func(z): return z["src"] == src["uid"] and z["side"] == 0 and z["kind"] == "hurt"), "bolts fly from the unit")
	check(_find(steps, "zap", "uid", e1["uid"]) != null and _find(steps, "zap", "uid", e2["uid"]) != null and _find(steps, "zap", "nexus", 1) != null,
		"to each enemy and the enemy Nexus")
	var hit = _find(steps, "hit", "uid", e1["uid"])
	check(is_equal_approx(hit["at"], _find(steps, "zap", "uid", e1["uid"])["at"] + BattleFx.ZAP_FLIGHT), "the hit lands when the bolt arrives")
	check(is_equal_approx(_find(steps, "nexus_hit", "side", 1)["at"], BattleFx.ZAP_FLIGHT), "so does the Nexus hit")
	check(_find_all(BattleFx.plan(before, BattleFx.snapshot(g), g.fx.slice(start), "reduced"), "zap").is_empty(), "reduced: no bolts")
	# damage to itself flies nowhere
	before = BattleFx.snapshot(g)
	start = g.fx.size()
	Effects.run_list(g, [{"op": "damage", "target": "self", "amount": 1}], {"player": 0, "source": src["uid"]}, 1)
	check(_find(BattleFx.plan(before, BattleFx.snapshot(g), g.fx.slice(start), "full"), "zap") == null, "no bolt from a unit to itself")
	completed = true

func test_spell_bolt_is_not_doubled():
	var g = make_game()
	var foe = runner.put(g, 1, "base:troll")
	var before = BattleFx.snapshot(g)
	var start = g.fx.size()
	runner.give(g, "base:bolt")
	g.priority = 0
	check(runner.play_on(g, foe["uid"]), "bolt cast")
	if not g.stack.is_empty():
		check(g.apply({"type": "pass", "player": g.priority}), "the spell resolves")
	var steps = BattleFx.plan(before, BattleFx.snapshot(g), g.fx.slice(start), "full")
	check(_find(steps, "bolt", "uid", foe["uid"]) != null and _find(steps, "zap", "uid", foe["uid"]) == null, "the spell's own bolt, no second one: ")
	completed = true

func test_zap_cap_and_duel_strikes():
	var g = make_game()
	for i in range(6):
		runner.put(g, 1, "base:troll")
	var before = BattleFx.snapshot(g)
	var start = g.fx.size()
	for i in range(3):
		Effects.run_list(g, [{"op": "damage", "target": "all_enemies", "amount": 1}], {"player": 0, "source": -1}, 1)
	check(_find_all(BattleFx.plan(before, BattleFx.snapshot(g), g.fx.slice(start), "full"), "zap").size() == BattleFx.ZAP_MAX, "at most a dozen bolts in one move")
	# Duel: the fighter charges its target, the target strikes back
	var g2 = make_game()
	var f = runner.put(g2, 0, "base:troll")
	var t = runner.put(g2, 1, "base:troll")
	before = BattleFx.snapshot(g2)
	start = g2.fx.size()
	Effects.run_list(g2, [{"op": "duel", "target": "all_enemies"}], {"player": 0, "source": f["uid"]}, 1)
	var steps = BattleFx.plan(before, BattleFx.snapshot(g2), g2.fx.slice(start), "full")
	check(_find(steps, "lunge", "uid", f["uid"]) != null and _find(steps, "lunge", "uid", t["uid"]) != null and _find(steps, "clash") != null,
		"a duel is shown as a fight: " + str(steps.map(func(s): return s["anim"])))
	completed = true
