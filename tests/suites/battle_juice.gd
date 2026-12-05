extends "res://tests/suite.gd"
# The bigger battle moments (src/ui/battle_juice.gd on top of battle_fx.gd): stat, keyword and status pops,
# spell bolts, attack streaks and clash sparks, kill callouts, the combo counter, the finishing blow, flawless
# victories (and their adventure gold), the low-Nexus heartbeat and timed sounds.
const BattleFx = preload("res://src/ui/battle_fx.gd")
const Juice = preload("res://src/ui/battle_juice.gd")
const AdventureRun = preload("res://src/adventure/adventure_run.gd")

func _find(steps, anim, key = "", value = null) -> Variant:
	for s in steps:
		if s["anim"] == anim and (key == "" or s.get(key) == value):
			return s
	return null

func _plan_of(g, before, start, level = "full"):
	return BattleFx.plan(before, BattleFx.snapshot(g), g.fx.slice(start), level)

func test_stat_keyword_and_status_pops():
	var g = make_game()
	var ally = runner.put(g, 0, "base:recruit")
	var foe = runner.put(g, 1, "base:troll")
	# a permanent +1|+1 on an ally: a gold chip, a bolt that says "buff", and no green heal for the new Health
	var before = BattleFx.snapshot(g)
	var start = g.fx.size()
	runner.give(g, "base:tempering_call")
	g.priority = 0
	check(runner.play_on(g, ally["uid"]), "buff spell played")
	var steps = _plan_of(g, before, start)
	var b = _find(steps, "buff", "uid", ally["uid"])
	check(b != null and b["text"] == "+1|+1" and b["rise"], "the buffed unit shows +1|+1 with rising chevrons")
	check(_find(steps, "heal", "uid", ally["uid"]) == null, "the extra Health is not shown as healing")
	var bolt = _find(steps, "bolt", "uid", ally["uid"])
	check(bolt != null and bolt["kind"] == "buff" and bolt["side"] == 0, "a gold bolt flies from the spell to its target")
	check(bolt["at"] > _find(steps, "cast")["at"], "after the card shows")
	var red = _plan_of(g, before, start, "reduced")
	check(_find(red, "bolt") == null and _find(red, "buff") != null and not _find(red, "buff")["rise"], "reduced: the chip stays, no bolt or chevrons")
	# a keyword granted: its name pops over the unit
	before = BattleFx.snapshot(g)
	start = g.fx.size()
	runner.give(g, "base:ward")
	g.priority = 0
	check(runner.play_on(g, ally["uid"]), "keyword spell played")
	var kw = _find(_plan_of(g, before, start), "keyword", "uid", ally["uid"])
	check(kw != null and kw["ids"].has("barrier") and kw["punch"], "Barrier pops over the unit")
	# Frostbite: a status pop, no "-n|+0" chip for the Power it takes away, and an icy bolt
	before = BattleFx.snapshot(g)
	start = g.fx.size()
	runner.give(g, "base:chill")
	g.priority = 0
	check(runner.play_on(g, foe["uid"]), "frostbite played")
	steps = _plan_of(g, before, start)
	var st = _find(steps, "status", "uid", foe["uid"])
	check(st != null and st["what"] == "frostbite", "FROSTBITTEN pops on the enemy")
	check(_find(steps, "debuff", "uid", foe["uid"]) == null, "no debuff chip for the frozen Power")
	check(_find(steps, "bolt", "uid", foe["uid"])["kind"] == "frost", "the bolt is icy")
	check(BattleFx.plan(before, BattleFx.snapshot(g), g.fx.slice(start), "off").is_empty(), "off: nothing")
	check(Juice.stat_text(2, -1) == "+2|-1" and Juice.stat_text(0, 0) == "+0|+0", "chip text")
	completed = true

func test_strike_streaks_and_clash_sparks():
	var g = make_game()
	var a = runner.put(g, 0, "base:recruit")
	var b = runner.put(g, 1, "base:recruit")
	var before = BattleFx.snapshot(g)
	var start = g.fx.size()
	runner.fight(g, a, b)
	var steps = _plan_of(g, before, start)
	var lunge = _find(steps, "lunge", "uid", a["uid"])
	check(lunge["trail"] and lunge["side"] == 0, "the attacker charges along a streak of light")
	check(_find(steps, "lunge", "uid", b["uid"])["side"] == 1, "the blocker's streak is the enemy's colour")
	var clash = _find(steps, "clash")
	check(clash != null and clash["a"] == a["uid"] and clash["b"] == b["uid"] and is_equal_approx(clash["at"], lunge["at"] + BattleFx.LUNGE_IN), "sparks fly where they meet, as the blows land")
	check(_find(_plan_of(g, before, start, "reduced"), "clash") != null, "reduced effects keep the sparks (no movement in them)")
	completed = true

func test_kill_callouts_and_combo_counter():
	check(Juice.kill_word(1) == "" and Juice.kill_word(2) == "DOUBLE KILL" and Juice.kill_word(3) == "TRIPLE KILL" and Juice.kill_word(6) == "RAMPAGE", "callout words")
	var g = make_game()
	var e1 = runner.put(g, 1, "base:recruit")
	var e2 = runner.put(g, 1, "base:recruit")
	var mine = runner.put(g, 0, "base:recruit")
	var before = BattleFx.snapshot(g)
	g.players[1]["board"].erase(e1)
	g.players[1]["board"].erase(e2)
	var steps = BattleFx.plan(before, BattleFx.snapshot(g), [], "full")
	var c = _find(steps, "callout")
	check(c != null and c["text"] == "DOUBLE KILL" and c["at"] > _find(steps, "death")["at"], "two enemies down in one move: DOUBLE KILL after they fall")
	before = BattleFx.snapshot(g)
	g.players[0]["board"].erase(mine)
	check(_find(BattleFx.plan(before, BattleFx.snapshot(g), [], "full"), "callout") == null, "losing your own units is no callout")
	# cards played this round: the counter shows from the second one
	g = make_game()
	runner.give(g, "base:recruit")
	g.priority = 0
	before = BattleFx.snapshot(g)
	var start = g.fx.size()
	check(runner.play_on(g), "first card")
	check(_find(_plan_of(g, before, start), "combo") == null, "one card is no combo")
	runner.give(g, "base:recruit")
	g.priority = 0
	before = BattleFx.snapshot(g)
	start = g.fx.size()
	check(runner.play_on(g), "second card")
	var combo = _find(_plan_of(g, before, start), "combo")
	check(combo != null and combo["n"] == 2, "COMBO x2")
	completed = true

func test_finishing_blow_and_flawless():
	var g = make_game()
	var a = runner.put(g, 0, "base:recruit")
	g.players[1]["nexus"] = 1
	var before = BattleFx.snapshot(g)
	var start = g.fx.size()
	runner.fight(g, a)
	check(g.phase == "over" and g.winner == 0, "the strike wins")
	var steps = _plan_of(g, before, start)
	var fin = _find(steps, "finisher")
	var hit = _find(steps, "nexus_hit", "side", 1)
	check(fin != null and fin["loser"] == 1 and fin["win"] and fin["slow"] and is_equal_approx(fin["at"], hit["at"]), "the winning blow slows time as it lands on the enemy Nexus")
	var fl = _find(steps, "flawless")
	check(fin["flawless"] and fl != null and fl["at"] > fin["at"], "no Nexus damage taken: FLAWLESS after the blow")
	check(BattleFx.duration(steps) >= fl["at"] + 1.0, "the plan lasts until the moment is over")
	var red = _plan_of(g, before, start, "reduced")
	check(_find(red, "finisher") != null and not _find(red, "finisher")["slow"], "reduced: no slow motion")
	# a hurt Nexus: still a finishing blow, but no flawless
	g = make_game()
	a = runner.put(g, 0, "base:recruit")
	g.damage_nexus(0, 2)
	check(int(g.players[0]["nexus_lost"]) == 2, "the engine counts Nexus damage taken")
	g.players[1]["nexus"] = 1
	before = BattleFx.snapshot(g)
	start = g.fx.size()
	runner.fight(g, a)
	steps = _plan_of(g, before, start)
	check(_find(steps, "finisher") != null and not _find(steps, "finisher")["flawless"] and _find(steps, "flawless") == null, "hurt: no flawless")
	# a defeat: the finishing blow hits your Nexus
	g = make_game()
	var foe = runner.put(g, 1, "base:recruit")
	g.players[0]["nexus"] = 1
	g.players[0]["attack_token"] = false
	g.players[1]["attack_token"] = true
	g.priority = 1
	before = BattleFx.snapshot(g)
	start = g.fx.size()
	check(g.apply({"type": "attack", "player": 1, "attackers": [{"attacker": foe["uid"]}]}), "enemy attacks")
	g.apply({"type": "block", "player": 0, "blocks": {}})
	g.apply({"type": "pass", "player": 1})
	steps = _plan_of(g, before, start)
	fin = _find(steps, "finisher")
	check(g.winner == 1 and fin != null and fin["loser"] == 0 and not fin["win"] and _find(steps, "flawless") == null, "a loss: your Nexus breaks")
	completed = true

func test_flawless_gold_in_adventures():
	var eco = db.economy
	check(int(eco["base:economy_normal"]["flawless"]["gold"]) == 10 and int(eco["base:economy_fast"]["flawless"]["gold"]) == 15, "economy pays 10 (normal) or 15 (fast) gold")
	var plain = runner.new_run(31)
	runner.to_first_battle(plain)
	check(plain.state["status"] == "combat", "in a battle")
	plain.finish_combat(0, 18)
	var run = runner.new_run(31)
	runner.to_first_battle(run)
	run.finish_combat(0, 18, null, 10)
	check(int(run.state["gold"]) == int(plain.state["gold"]) + 10, "a flawless win pays 10 gold more")
	run = runner.new_run(31)
	runner.to_first_battle(run)
	var gold = int(run.state["gold"])
	run.finish_combat(1, 0, null, 10)
	check(int(run.state["gold"]) == gold, "a loss pays nothing")
	# the validator checks the block
	var V = load("res://src/content/validator.gd")
	var v = V.new(db)
	var bad = eco["base:economy_normal"].duplicate(true)
	bad["flawless"] = {"gold": -3, "gems": 1}
	v._economy(bad, null)
	check(v.errors.size() >= 2, "bad flawless blocks are refused: %s" % [v.errors])
	completed = true

func test_danger_heartbeat_and_sounds():
	check(Juice.danger(20, 20) == 0.0 and Juice.danger(6, 20) == 0.0, "safe: no heartbeat")
	check(Juice.danger(5, 20) > 0.0 and Juice.danger(1, 20) == 1.0 and Juice.danger(3, 20) > Juice.danger(5, 20), "it beats harder as the Nexus nears zero")
	check(Juice.danger(10, 40) > 0.0 and Juice.danger(11, 40) == 0.0, "a big Nexus starts beating at a quarter")
	check(Juice.danger(0, 20) == 0.0, "nothing once the battle is lost")
	var times = Juice.sound_times([{"anim": "hit", "at": 0.13}, {"anim": "hit", "at": 0.41}, {"anim": "hit", "at": 0.45},
		{"anim": "death", "at": 0.6}, {"anim": "finisher", "at": 0.1}, {"anim": "lunge", "at": 0.5}])
	check(times == [[0.1, "nexus"], [0.41, "hit"], [0.6, "death"]], "later blows sound when they land, once each: %s" % [times])
	# the screen: heartbeat at the edges with a low Nexus, gone when off
	var ui = runner.make_studio_ui("juice")
	ui.start_game("base:enc_hours", 7)
	ui._on_confirm_mulligan()
	ui.game.players[0]["nexus"] = 3
	ui._refresh()
	check(ui.danger_edges != null and ui.danger_edges.strength > 0.5 and not ui.danger_edges.beat, "a low Nexus glows red at the edges (no beat outside the scene tree)")
	ui.profile["settings"]["effects"] = "off"
	ui._refresh()
	check(ui.danger_edges == null, "effects off: no glow")
	ui.profile["settings"]["effects"] = "full"
	ui.game.players[0]["nexus"] = 20
	ui._refresh()
	check(ui.danger_edges == null, "a healthy Nexus: no glow")
	check(ui._fx_keyword("barrier")["name"] == "Barrier", "keyword pops know the keyword's name")
	check(ui.flawless_gold() == 0, "no flawless gold outside adventures")
	ui.free()
	completed = true
