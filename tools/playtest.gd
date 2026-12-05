extends SceneTree
# Release playtest: plays the real game (main.gd in a SceneTree, with real timers, paced enemy moves and battle
# animations) through a fixed route and saves a screenshot of each new screen, so a release can be checked by eye.
# Your side is played by the Hard AI. Route ("only=" picks some, comma separated):
#   tutorial   the guided adventure (The Proving Path), start to finish
#   duo        a normal adventure with two curses and a duo partner, to its end (boss and boss loot included)
#   beyond     an adventure with a Worlds Beyond champion
#   codex      every Codex tab, and a pack card's entry
#   menus      the main screens (champions, adventures, quests, cosmetics, battles, settings, packs, studio, credits)
#   oldsave    with old=<folder of an older version's saves>: copies them in, checks the profile, resumes the saved
#              run (a battle left half way) and plays it to the end (save compatibility)
# Run with a display for screenshots:
#   xvfb-run -a godot --path . --audio-driver Dummy -s tools/playtest.gd -- [phone] [out=<dir>] [only=a,b] [seed=N]
# (--headless also works: no screenshots then). Prints "PLAYTEST ERROR ..." for every engine or script error with the
# step that led to it, a line per stop, and ends with "playtest: N errors"; the exit code is the number of errors.
const AIPlayer = preload("res://src/ai/ai_player.gd")
const TouchInput = preload("res://src/ui/touch_input.gd")
const CardWidget = preload("res://src/ui/card_widget.gd")
const RunExtras = preload("res://src/adventure/run_extras.gd")
const Codex = preload("res://src/content/codex.gd")

class Catcher extends Logger:
	var errors = []
	func _log_error(function, file, line, code, rationale, _editor_notify, error_type, _script_backtraces):
		errors.append("%s %s (%s:%d %s)" % ["SCRIPT ERROR" if error_type == ERROR_TYPE_SCRIPT else "ERROR", rationale if rationale != "" else code, file, line, function])
	func _log_message(_message, _error):
		pass

var ui
var catcher = Catcher.new()
var bot = AIPlayer.new("midrange", "hard")
var out_dir = ""
var shots = 0
var seen_screens = {}
var where = "start"
var errors = []
var only = []
var seed_value = 7
var rendering = true
var lines = []
var old_saves = ""

func _initialize():
	var phone = false
	for a in OS.get_cmdline_user_args():
		if a == "phone":
			phone = true
		elif a.begins_with("out="):
			out_dir = a.substr(4)
		elif a.begins_with("only="):
			only = Array(a.substr(5).split(","))
		elif a.begins_with("seed="):
			seed_value = int(a.substr(5))
		elif a.begins_with("old="):
			old_saves = a.substr(4)
	rendering = DisplayServer.get_name() != "headless"
	OS.add_logger(catcher)
	var view = Vector2i(1778, 800) if phone else Vector2i(1280, 800)
	if phone:
		TouchInput.force = true
	DisplayServer.window_set_size(view)
	root.content_scale_size = view
	var tag = "phone" if phone else "pc"
	if out_dir == "":
		out_dir = "user://playtest_shots/" + tag
	DirAccess.make_dir_recursive_absolute(out_dir)
	for f in DirAccess.get_files_at(out_dir):
		DirAccess.remove_absolute(out_dir.path_join(f))
	_wipe("user://playtest_profiles/" + tag)
	_wipe("user://playtest_profiles/" + tag + "_packs")
	if old_saves != "" and (only.is_empty() or only.has("oldsave")):
		DirAccess.make_dir_recursive_absolute("user://playtest_profiles/" + tag)
		for f in DirAccess.get_files_at(old_saves):
			DirAccess.copy_absolute(old_saves.path_join(f), "user://playtest_profiles/%s/%s" % [tag, f])
	CardWidget.art_budget_usec = 0   # every picture on the first frame, so the shots show the art
	ui = load("res://src/ui/main.gd").new()
	ui.save_root = "user://playtest_profiles/" + tag
	ui.packs_root = "user://playtest_profiles/" + tag + "_packs"
	ui.size = Vector2(view)
	root.add_child(ui)
	_route.call_deferred()

func _route():
	await _frames(5)
	var s = ui.profile["settings"]
	s["enemy_pace"] = "fast"   # real timers between enemy moves, but quick
	s["effects"] = "full"
	ui.saves.save(ui.PROFILE, ui.profile)
	ui.apply_settings()
	for step in ["oldsave", "tutorial", "menus", "codex", "duo", "beyond"]:
		if only.is_empty() or only.has(step):
			_say("== " + step)
			await call("_" + step)
			_collect()
	_say("playtest: %d errors" % errors.size())
	for e in errors:
		_say("  " + e)
	quit(errors.size())

# ---------- the route ----------
func _oldsave():
	if old_saves == "":
		_say("(no old=<folder>: skipped)")
		return
	var p = ui.profile
	_say("old profile: %d wins, %d adventures won, version %s" % [int(p.get("wins", 0)), int(p["adventures"].get("won", 0)), str(p.get("version", p.get("schema_version", "?")))])
	ui.show_menu()
	await _shot("old_menu")
	ui.menus.show_champions()
	await _shot("old_champions")
	if ui.saves.load_run(ui.PROFILE) == null:
		_fail("the old save's run did not load")
		return
	ui.resume_adventure()
	if ui.run == null:
		_fail("the old run could not be resumed: " + str(ui.message))
		return
	_say("resumed the old run at %s (%s), %d moves into the battle" % [ui.run.state["node"], ui.run.state["status"], ui.run.state.get("combat", {}).get("history", []).size()])
	await _play_run("oldsave")

func _tutorial():
	ui.show_menu()
	await _shot("menu")
	ui.start_guided_tutorial()
	await _play_run("tutorial")

func _menus():
	ui.show_menu()
	for name in ["show_champions", "show_adventures", "show_modes", "show_quests", "show_cosmetics", "show_battles", "show_tutorials", "show_cache", "show_settings", "show_credits"]:
		if ui.menus.has_method(name):
			where = "menus." + name
			ui.menus.call(name)
			await _shot(name.substr(5))
	for name in ["show_studio", "show_packs", "show_cards", "show_history", "show_tournament"]:
		if ui.has_method(name):
			where = name
			ui.call(name)
			await _shot(name.substr(5))
	ui.show_menu()

func _codex():
	ui.menus.show_codex()
	var cs = ui.menus.codex_screen
	for k in Codex.KINDS:
		where = "codex " + k
		cs.set_kind(k)
		await _shot("codex_" + k)
	var pack_card = ""
	for id in ui.db.cards:
		if str(id).begins_with("beyond:") and ui.db.cards[id].get("champion", false):
			pack_card = id
			break
	if pack_card != "":
		cs.set_kind("cards")
		cs.open("cards", pack_card)
		await _shot("codex_pack_card")
	ui.show_menu()

func _duo():
	ui.profile["adventures"]["won"] = 5   # curses unlock with wins
	var adv = _adventure_with_boss()
	var champs = _unlocked_for(adv).filter(func(id): return str(id).begins_with("base:"))
	if champs.size() < 2:
		_fail("fewer than two champions for " + adv)
		return
	var a = champs[0]
	var b = champs[1]
	for c in champs.slice(1):   # a pair with a named duo bonus when there is one
		if RunExtras.duo_for(ui.db, a, c) != null:
			b = c
			break
	var curses = []
	for id in RunExtras.curse_ids(ui.db):
		if curses.size() < 2 and RunExtras.why_not_curse(ui.db, id, curses, 5) == "":
			curses.append(id)
	_say("adventure %s with %s + %s, curses %s (heat %d)" % [adv, a, b, curses, RunExtras.heat(ui.db, curses)])
	ui.menus.chosen_curses = curses.duplicate()
	ui.menus.duo_on = true
	ui.menus.curses_open = true
	where = "champion choice"
	ui.menus.show_adventure_champions(adv, "", a)
	await _shot("run_options")
	ui.start_adventure(adv, a, seed_value, b, curses)
	if ui.run == null:
		_fail("the duo run did not start: " + str(ui.message))
		return
	_check(ui.run.heat() > 0 and ui.run.state.get("second_champion", "") == b, "the run has the curses and the partner")
	await _play_run("duo")
	ui.menus.duo_on = false
	ui.menus.chosen_curses = []

func _beyond():
	var adv = _adventure_with_boss()
	var champ = ""
	for c in _unlocked_for(adv):
		if str(c).begins_with("beyond:"):
			champ = c
			break
	if champ == "":
		# pack champions may need unlocking: take the first one the adventure allows and unlock it
		for c in ui.db.adventure_champions(ui.db.adventures[adv]):
			if str(c).begins_with("beyond:"):
				champ = c
				break
		if champ != "" and not ui.progression.is_unlocked(champ):
			_fail("%s is locked: %s" % [champ, ui.progression.why_locked(champ)])
			return
	if champ == "":
		_fail("no Worlds Beyond champion can take " + adv)
		return
	_say("adventure %s with %s" % [adv, champ])
	ui.menus.show_champions(champ)
	await _shot("beyond_champion")
	ui.start_adventure(adv, champ, seed_value + 1)
	if ui.run == null:
		_fail("the Worlds Beyond run did not start: " + str(ui.message))
		return
	await _play_run("beyond")

# ---------- playing a run ----------
func _play_run(tag):
	var stops = 0
	var battles = 0
	var loot = false
	while ui.run != null and not ui.run.is_over() and stops < 60:
		stops += 1
		var st = ui.run.state["status"]
		where = "%s %s at %s" % [tag, st, ui.run.state.get("node", "")]
		await _shot("%s_%s" % [tag, st], st != "combat")
		match st:
			"map":
				var open = ui.run.available_nodes()
				if open.is_empty():
					_fail("no open stop on the map at " + str(ui.run.state.get("node", "")))
					return
				ui.run.enter(open[0])
				ui.show_run()
			"combat":
				battles += 1
				var won = await _play_battle(tag)
				_say("  battle %d at %s (%s): %s" % [battles, ui.run.state["node"], ui.battle_name, "won" if won else "lost"])
				if ui.screen == "combat":   # the result screen's button finishes the battle
					if not _press_text(["continue"]):
						ui._on_battle_done()
				await _frames(3)
			"reward":
				if str(ui.run.state["offer"].get("kind", "")) == "loot":
					loot = true
					await _shot(tag + "_boss_loot")
				ui.run.choose_reward(0)
				ui.show_run()
			"shop":
				for i in range(ui.run.state["offer"]["items"].size()):
					ui.run.buy(i)
				ui.run.leave()
				ui.show_run()
			"healer":
				ui.run.use_healer()
				ui.show_run()
			"event":
				ui.run.pick_event(ui.run.event_options().size() - 1)
				ui.show_run()
			"removal", "trader":
				ui.run.leave()
				ui.show_run()
			"defeated":
				ui.run.use_revive()
				ui.show_run()
			"draft":
				ui.run.draft_pick(0)
				ui.show_run()
			"chapter":
				ui.run.next_chapter()
				ui.show_run()
			_:
				_fail("unknown run status " + st)
				return
		ui.save_run()
		await _frames(2)
	if ui.run == null:
		_fail(tag + ": the run went away")
		return
	where = tag + " end"
	ui.show_run()
	await _shot(tag + "_end_" + str(ui.run.state["status"]))
	_say("  %s: %s after %d stops, %d battles%s, heat %d" % [tag, ui.run.state["status"], stops, battles, ", boss loot offered" if loot else "", ui.run.heat()])
	ui.end_run()
	await _frames(3)

func _play_battle(tag):
	var steps = 0
	var start = Time.get_ticks_msec()
	await _shot(tag + "_battle_start")
	var mid_shot = false
	while ui.game != null and ui.game.phase != "over" and steps < 4000:
		steps += 1
		if Time.get_ticks_msec() - start > 600000:
			_fail("battle took over 10 minutes at " + where)
			break
		if ui.tutorial != null and ui.tutorial.current().get("wait", "") == "continue":
			ui.on_tutorial_continue()
			await _frames(1)
			continue
		if ui._ai_must_act() or ui.ai_busy:
			await _frames(2)   # the enemy moves on its timer
			continue
		if not mid_shot and ui.game.round_num >= 3:
			mid_shot = true
			await _shot(tag + "_battle_round3")
		var action = bot.choose(ui.game, ui.ME)
		ui._do(action)
		await _frames(1)
	await _frames(30)   # let the end animations play
	await _shot(tag + "_battle_over")
	return ui.game != null and ui.game.winner == ui.ME

# ---------- helpers ----------
func _adventure_with_boss():
	var best = ""
	var best_stars = 99
	for id in ui.db.adventures:
		var adv = ui.db.adventures[id]
		if not str(id).begins_with("base:") or adv.get("hidden", false) or adv.has("guided"):
			continue
		if ui.progression.why_adventure_locked(id) != "":
			continue
		if not adv.get("nodes", []).any(func(n): return n.get("type", "") == "boss"):
			continue
		var stars = float(adv.get("difficulty", adv.get("stars", 5)))
		if stars < best_stars:
			best_stars = stars
			best = id
	return best

func _unlocked_for(adv):
	return ui.db.adventure_champions(ui.db.adventures[adv]).filter(func(id): return ui.progression.is_unlocked(id))

func _press_text(words):
	var out = []
	_walk(ui, out)
	for b in out:
		var t = str(b.text).to_lower() if "text" in b else ""
		for w in words:
			if t.contains(w):
				b.pressed.emit()
				return true
	return false

func _walk(n, out):
	if n is CanvasItem and not n.visible:
		return
	if n is BaseButton and not n.disabled and n.is_visible_in_tree():
		out.append(n)
	for c in n.get_children():
		_walk(c, out)

func _frames(n):
	for i in n:
		await process_frame
	_collect()

# Saves a screenshot the first time each name comes up (always when `always`).
func _shot(name, always = false):
	await _frames(4)
	if seen_screens.has(name) and not always:
		return
	seen_screens[name] = true
	if not rendering:
		return
	await RenderingServer.frame_post_draw
	shots += 1
	root.get_texture().get_image().save_png(out_dir.path_join("%03d_%s.png" % [shots, name.validate_filename()]))

func _collect():
	for e in catcher.errors:
		var line = "PLAYTEST ERROR during %s on screen '%s': %s" % [where, ui.screen if ui != null else "", e]
		if not errors.has(e):
			errors.append(e)
			_say(line)
	catcher.errors = []

func _check(ok, what):
	if not ok:
		_fail(what)

func _fail(what):
	errors.append("FAILED " + what)
	_say("PLAYTEST FAILED during %s: %s" % [where, what])

func _say(text):
	print(text)
	lines.append(text)

static func _wipe(dir):
	if not DirAccess.dir_exists_absolute(dir):
		return
	for d in DirAccess.get_directories_at(dir):
		_wipe(dir.path_join(d))
	for f in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(f))
	DirAccess.remove_absolute(dir)
