extends SceneTree
# Balance tool: runs whole adventures with the AI playing both sides.
# godot --headless --path . -s tools/simulate_adventure.gd -- [runs] [adventure_id] [level=N] [-v]
# level=N plays each champion with the start bonuses of champion level N (Nexus, gold, revives, rerolls; relic slots stay empty).
# "stars" adds every constellation star of the champion's default constellation.
const CardDB = preload("res://src/engine/card_db.gd")
const Combat = preload("res://src/engine/combat.gd")
const AIPlayer = preload("res://src/ai/ai_player.gd")
const AdventureRun = preload("res://src/adventure/adventure_run.gd")
const Progression = preload("res://src/progression/progression.gd")
const SaveSystem = preload("res://src/save/save_system.gd")

func _initialize():
	var args = OS.get_cmdline_user_args()
	var runs = int(args[0]) if args.size() > 0 else 20
	var db = CardDB.new()
	db.load_pack("res://content/base")
	var verbose = args.has("-v")
	var adv_id = args[1] if args.size() > 1 and args[1].contains(":") else db.adventures.keys()[0]
	var level = 1
	for a in args:
		if a.begins_with("level="):
			level = int(a.substr(6))
	var profile = SaveSystem.new().new_profile("sim")
	profile["settings"]["all_stars"] = args.has("stars")
	var prog = Progression.new(db, profile)
	for deck in db.adventures[adv_id]["champions"]:
		var won = 0
		var ends = {}
		var nexus_total = 0
		for seed_value in range(1, runs + 1):
			var run = AdventureRun.new(db)
			if db.champions.has(deck) and (level > 1 or args.has("stars")):
				prog.record(deck)["xp"] = prog.total_xp_for_level(deck, level)
				run.start(adv_id, deck, seed_value, prog.start_bonuses(deck))
			else:
				run.start(adv_id, deck, seed_value)
			var guard = 0
			while not run.is_over() and guard < 60:
				guard += 1
				match run.state["status"]:
					"map":
						var opts = run.available_nodes()
						run.enter(opts[run.rng.next_int(opts.size())])
					"combat":
						var g = Combat.new(db, run.state["combat"]["seed"])
						var cfg = run.encounter_config()
						g.setup(cfg)
						var bots = [AIPlayer.new("midrange"), AIPlayer.new(cfg["enemy"]["personality"])]
						var steps = 0
						while g.phase != "over" and g.error == "" and steps < 3000:
							steps += 1
							var p = g.priority
							if g.phase == "mulligan":
								p = 0 if not g.players[0]["mulligan_done"] else 1
							if not g.apply(bots[p].choose(g, p)):
								break
						if g.phase != "over":
							printerr("Battle stalled: seed %d %s" % [seed_value, g.error])
							run.finish_combat(1, 0)
						else:
							if g.winner != 0 and verbose:
								print("  lost %s round %d: nexus %d decked %s" % [run.state["node"], g.round_num, g.players[0]["nexus"], g.players[0]["decked"]])
							run.finish_combat(g.winner, g.players[0]["nexus"])
					"reward":
						run.choose_reward(0)
					"defeated":
						run.use_revive()
					"shop":
						for i in range(run.state["offer"]["items"].size()):
							run.buy(i)
						run.leave()
					"healer":
						run.use_healer()
					"event":
						run.pick_event(run.event_options().size() - 1)
			if run.state["status"] == "won":
				won += 1
				nexus_total += run.state["nexus"]
			else:
				var at = run.state["node"]
				ends[at] = ends.get(at, 0) + 1
		print("%s%s: won %d/%d, average Nexus left on wins %.1f, losses at %s" % [deck, ("" if level <= 1 else " (level %d)" % level) + (" (all stars)" if args.has("stars") else ""), won, runs, float(nexus_total) / max(1, won), str(ends)])
	quit()
