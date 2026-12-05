extends SceneTree
# Balance tool: runs whole adventures with the AI playing both sides.
# godot --headless --path . -s tools/simulate_adventure.gd -- [runs] [adventure_id] [level=N] [-v]
# level=N plays each champion with the start bonuses of champion level N (Nexus, gold, revives, rerolls; relic slots stay empty).
# "stars" adds every constellation star of the champion's default constellation.
# stars=N adds only the main stars 1..N of the active constellation (no bonus stars), to compare star levels (e.g. 5 vs 6).
# The packs that ship with the game (content/packs) are loaded too; "nopacks" leaves them out.
# power=heroic (or a level id such as base:power_mythic) plays at that Power Fantasy level (power_levels.json).
# enemy=weaker (or 0.85, much_weaker, printed) applies the enemy strength modifier; the default is as printed.
# Draft modes: the bot takes the suggested card (AdventureRun.draft_suggest); pick=first takes the first one offered.
# curses=a,b takes those curses (ids or the part after "curse_", e.g. curses=early_embers,stubborn_foes; "all" = every curse
# that fits together); duo=<champion> brings that partner (duo=next pairs each champion with the next one in id order).
# secrets: on the map the bot walks into a secret stop whenever one is open.
# only=a,b plays just those champions (ids or the part after the colon, e.g. only=champ_oren,champ_torment_king).
# relics=a,b equips those relics (ids or the part after "base:"); "signature" adds each champion's signature relic
# (its own fourth slot); "noloot" turns boss loot off.
const CardDB = preload("res://src/engine/card_db.gd")
const Combat = preload("res://src/engine/combat.gd")
const AIPlayer = preload("res://src/ai/ai_player.gd")
const AdventureRun = preload("res://src/adventure/adventure_run.gd")
const Progression = preload("res://src/progression/progression.gd")
const SaveSystem = preload("res://src/save/save_system.gd")
const Modes = preload("res://src/adventure/modes.gd")

func _initialize():
	var args = OS.get_cmdline_user_args()
	var runs = int(args[0]) if args.size() > 0 else 20
	var db = CardDB.new()
	db.load_pack("res://content/base")
	if not args.has("nopacks"):
		for p in load("res://src/packs/pack_manager.gd").new("user://sim_no_user_packs", "res://content/packs").load_into(db):
			print("pack problem: ", p)
	var verbose = args.has("-v")
	var power = ""
	for a in args:
		if a.begins_with("power="):
			power = a.substr(6)
			if not power.contains(":"):
				power = "base:power_" + power
			if not db.power_levels.has(power):
				printerr("Unknown Power Fantasy level: " + power)
				quit(1)
				return
	# enemy=0.85 (or much_weaker/weaker/printed) plays with that enemy strength modifier (settings "enemy_strength").
	var enemy_strength = 1.0
	for a in args:
		if a.begins_with("enemy="):
			var ev = a.substr(6)
			enemy_strength = float(ev) if ev.is_valid_float() else load("res://src/engine/power_fantasy.gd").enemy_strength(ev)
	var adv_id = args[1] if args.size() > 1 and args[1].contains(":") else db.adventures.keys()[0]
	var level = 1
	for a in args:
		if a.begins_with("level="):
			level = int(a.substr(6))
	var profile = SaveSystem.new().new_profile("sim")
	profile["settings"]["all_stars"] = args.has("stars")
	var star_cap = -1
	for a in args:
		if a.begins_with("stars="):
			star_cap = int(a.substr(6))
	var prog = Progression.new(db, profile)
	# ai=hard plays the player's side with the look-ahead AI.
	var player_level = "normal"
	for a in args:
		if a.begins_with("ai="):
			player_level = a.substr(3)
	# A mode id (base:mode_random, base:mode_endless, ...) plays a generated map per run.
	var mode_id = adv_id if db.modes.has(adv_id) else ""
	var modes = Modes.new(db, profile)
	var floors = 0
	var champs = db.champions.keys() if mode_id != "" else db.adventure_champions(db.adventures[adv_id])
	for a in args:
		if a.begins_with("only="):
			var wanted = a.substr(5).split(",")
			champs = champs.filter(func(id): return wanted.has(id) or wanted.has(id.get_slice(":", 1)))
	for deck in champs:
		floors = 0
		var won = 0
		var battles = 0
		var first_battles = 0
		var second_battles = 0
		var ends = {}
		var nexus_total = 0
		var secret_wins = 0
		for seed_value in range(1, runs + 1):
			var run = AdventureRun.new(db)
			var target = adv_id
			var kind = ""
			var gen_opts = {}
			var run_seed = seed_value
			if mode_id != "":
				var built = modes.build(mode_id, 1796342400 + seed_value * 86400, seed_value)
				target = built["adventure"]
				kind = db.modes[mode_id].get("kind", "")
				gen_opts = built["opts"]
				if kind == "double":
					var ids = db.champions.keys()
					ids.sort()
					gen_opts["second"] = ids[(ids.find(deck) + 1) % ids.size()]
				run_seed = built["seed"]
			var bonuses = {}
			if db.champions.has(deck) and star_cap >= 0:
				var cid = prog.active_constellation(deck)
				if cid != "":
					var picked = []
					for n in db.constellations[cid]["nodes"]:
						if n.get("kind", "") == "star" and int(n.get("star", 0)) <= star_cap:
							picked.append(n["id"])
					profile["constellations"][cid] = picked
			if db.champions.has(deck) and (level > 1 or args.has("stars") or star_cap >= 0):
				prog.record(deck)["xp"] = prog.total_xp_for_level(deck, level)
				bonuses = prog.start_bonuses(deck)
			if mode_id != "" and db.champions.has(deck) and not modes.fixed_progress(mode_id).is_empty():
				bonuses = prog.start_bonuses(deck, modes.fixed_progress(mode_id))
			for a in args:
				if a.begins_with("curses="):
					var want = []
					for c in (db.curses.keys() if a.substr(7) == "all" else Array(a.substr(7).split(","))):
						want.append(c if str(c).contains(":") else "base:curse_" + c)
					gen_opts["curses"] = want
				if a.begins_with("duo="):
					var ids = db.champions.keys()
					ids.sort()
					var partner = a.substr(4)
					if partner == "next":
						partner = ids[(ids.find(deck) + 1) % ids.size()]
					elif not partner.contains(":"):
						partner = "base:champ_" + partner
					if partner != deck:
						gen_opts["second"] = partner
			var relics = []
			for a in args:
				if a.begins_with("relics="):
					for r in a.substr(7).split(","):
						relics.append(r if r.contains(":") else "base:" + r)
			if args.has("signature") and db.champions.has(deck) and db.relics.has(str(db.champions[deck].get("signature_relic", ""))):
				relics.append(db.champions[deck]["signature_relic"])
			run.start(target, deck, run_seed, bonuses, relics, kind, gen_opts)
			if args.has("noloot"):
				run.state["boss_loot"] = false
			if seed_value == 1 and run.heat() > 0 and deck == champs[0]:
				print("curses taken: %s (heat %d)" % [str(run.state["curses"]), run.heat()])
			run.state["power_fantasy"] = power
			run.state["enemy_strength"] = enemy_strength
			var guard = 0
			while not run.is_over() and guard < (400 if kind == "endless" else 60):
				guard += 1
				match run.state["status"]:
					"map":
						var opts = run.available_nodes()
						var hidden = opts.filter(func(id): return run.node(id).has("secret"))
						if args.has("secrets") and not hidden.is_empty():
							run.enter(hidden[0])
						else:
							run.enter(opts[run.rng.next_int(opts.size())])
					"combat":
						var g = Combat.new(db, run.state["combat"]["seed"])
						var cfg = run.encounter_config()
						g.setup(cfg)
						var bots = [AIPlayer.new("midrange", player_level), AIPlayer.new(cfg["enemy"]["personality"], cfg["enemy"].get("ai_level", "normal"))]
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
							run.finish_combat(g.winner, g.base_nexus(0))
						# "forms": how often your champions level up once and twice (a levelled form levelling again)
						battles += 1
						var firsts = 0
						var seconds = 0
						for f in g.fx:
							if f.get("t", "") == "level_up" and f.get("p", -1) == 0:
								var to = db.base_of(str(f["card"]))
								if to.ends_with("_3") or to.ends_with("_l3") or to.ends_with("_4"):
									seconds += 1
								else:
									firsts += 1
						first_battles += 1 if firsts + seconds > 0 else 0
						second_battles += 1 if seconds > 0 else 0
					"reward":
						run.choose_reward(0)
					"defeated":
						run.use_revive()
					"draft":
						run.draft_pick(0 if args.has("pick=first") else run.draft_suggest())
					"shop":
						for i in range(run.state["offer"]["items"].size()):
							run.buy(i)
						run.leave()
					"healer":
						run.use_healer()
					"removal", "trader":
						run.leave()
					"event":
						run.pick_event(run.event_options().size() - 1)
			floors += int(run.state.get("floor", 1))
			secret_wins += run.state.get("secret_bosses", []).size()
			if run.state["status"] == "won":
				won += 1
				nexus_total += run.state["nexus"]
			else:
				var at = run.state["node"]
				ends[at] = ends.get(at, 0) + 1
		if args.has("forms"):
			print("  %s level-ups: first in %d of %d battles, second in %d" % [deck, first_battles, battles, second_battles])
		print("%s%s%s: won %d/%d%s, average Nexus left on wins %.1f, losses at %s" % [deck, ("" if power == "" else " [%s]" % db.power_levels[power]["name"]), ("" if level <= 1 else " (level %d)" % level) + (" (all stars)" if args.has("stars") else "") + ("" if star_cap < 0 else " (%d stars)" % star_cap), won, runs, (" (secret bosses beaten %d)" % secret_wins) if secret_wins > 0 else "", float(nexus_total) / max(1, won), str(ends)] + ("" if mode_id != "base:mode_endless" else "  average floor %.1f" % (float(floors) / runs)))
	quit()
