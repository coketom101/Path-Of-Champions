extends Control
# Placeholder-art UI. It reads engine state and sends actions; it never changes state itself.
const CardDB = preload("res://src/engine/card_db.gd")
const Combat = preload("res://src/engine/combat.gd")
const PowerFantasy = preload("res://src/engine/power_fantasy.gd")
const AIPlayer = preload("res://src/ai/ai_player.gd")
const SaveSystem = preload("res://src/save/save_system.gd")
const UserDirMigration = preload("res://src/save/user_dir_migration.gd")
const CardView = preload("res://src/ui/card_view.gd")
const AdventureRun = preload("res://src/adventure/adventure_run.gd")
const Journeys = preload("res://src/progression/journeys.gd")
const AdventureScreens = preload("res://src/ui/adventure_screens.gd")
const Progression = preload("res://src/progression/progression.gd")
const Goals = preload("res://src/progression/goals.gd")
const Vault = preload("res://src/progression/vault.gd")
const Modes = preload("res://src/adventure/modes.gd")
const RunExtras = preload("res://src/adventure/run_extras.gd")
const MenuScreens = preload("res://src/ui/menu_screens.gd")
const UITheme = preload("res://src/ui/ui_theme.gd")
const Starfield = preload("res://src/ui/starfield.gd")
const CardWidget = preload("res://src/ui/card_widget.gd")
const CardText = preload("res://src/ui/card_text.gd")
const KeyBindings = preload("res://src/ui/key_bindings.gd")
const ArtFolder = preload("res://src/content/art_folder.gd")
const HudWidgets = preload("res://src/ui/hud_widgets.gd")
const PackManager = preload("res://src/packs/pack_manager.gd")
const Sound = preload("res://src/ui/sound.gd")
const MusicPlayer = preload("res://src/ui/music_player.gd")
const MusicLibrary = preload("res://src/content/music_library.gd")
const Tutorial = preload("res://src/tutorial/tutorial.gd")
const MatchHistory = preload("res://src/progression/match_history.gd")
const RunHistory = preload("res://src/progression/run_history.gd")
const RunRecap = preload("res://src/progression/run_recap.gd")
const Cosmetics = preload("res://src/progression/cosmetics.gd")
const UndoGuard = preload("res://src/ui/undo_guard.gd")
const PassRing = preload("res://src/ui/pass_ring.gd")
const BattleFx = preload("res://src/ui/battle_fx.gd")
const BattleJuice = preload("res://src/ui/battle_juice.gd")
const ChampionTracker = preload("res://src/ui/champion_tracker.gd")
const KeywordFx = preload("res://src/ui/keyword_fx.gd")
const SettingsModel = preload("res://src/ui/settings_model.gd")
const TouchInput = preload("res://src/ui/touch_input.gd")
const AimLayer = preload("res://src/ui/aim_layer.gd")
const CombatPreview = preload("res://src/ui/combat_preview.gd")
# Screens most visits never open are loaded the first time they are (load(), not preload), so their code is not
# read and compiled at start-up: see "Start-up" in PROGRESS.md.
const STUDIO_SCREEN = "res://src/ui/studio_screen.gd"
const SANDBOX_SCREEN = "res://src/ui/sandbox_screen.gd"
const PACKS_SCREEN = "res://src/ui/packs_screen.gd"
const CARDS_SCREEN = "res://src/ui/cards_screen.gd"
const SMOKE_TEST = "res://src/build/smoke_test.gd"
const SMOKE_TEST_ARG = "--smoke-test"   # SmokeTest.ARG (a test keeps them equal)
const Backgrounds = preload("res://src/content/backgrounds.gd")
const Backdrop = preload("res://src/ui/backdrop.gd")
const CentreLine = preload("res://src/ui/centre_line.gd")
const LEFT_W = 160
const RIGHT_W = 220
const TOOLS_W = 300
var PROFILE = "default"      # "sandbox" while the sandbox profile is in use
const VERSION = "0.37"
var step_delay = 0.4
var ME = 0     # the side this screen shows at the bottom (swaps in hotseat sandbox battles)
var FOE = 1
const CARD_WIDTH = 140
const TEXT_COLOR = Color(0.92, 0.90, 0.95)
const DIM_COLOR = Color(0.62, 0.58, 0.72)
const PROMPT_COLOR = Color("#e2b85a")

var db
var game
var ai
var saves
var profile
var save_root = "user://profiles"  # tests point this elsewhere
var screen_root
var screen = "menu"
var map_zoom = 1.0   # the adventure map's zoom (MapPan), kept from stop to stop while the game runs
var map_last = {}    # {"key": adventure and seed, "offset": where the map was}: the next map glides on from there
var encounter_id = ""
var seed_used = 0
var selected_hand = -1
var picked_targets = []   # targets already chosen for selected_hand when it picks more than one
var replace_for = {}   # full board: {"hand": i, "uid": chosen ally or -1 while picking}
var selected_unit = -1
var mulligan_pick = []
var attack_group = {}   # attacker uid -> challenged uid or -1
var blocks = {}         # attacker uid -> blocker uid
var recorded = false
var message = ""
var inspect_text = "Hover over any card to see its details."
var inspect_label
var render_count = 0    # increases only when a screen finishes drawing
var run = null          # AdventureRun while an adventure is active
var adventure_ui
var battle_name = ""
var progression
var goals          # legend level, quests, challenges and achievements
var modes          # random maps, daily/weekly maps, boss rush, endless
var menus
var studio = null
var background
var show_log = false
var ai_enabled = true      # false: you play both sides (sandbox hotseat)
var sandbox_ui = null
var packs = null
var packs_ui = null
var cards_ui = null
var sound = null         # Sound node: effects (and the generated pad when no music files are loaded)
var music = null         # MusicPlayer node: the music tracks, crossfaded between screens
var music_lib = null     # MusicLibrary over the loaded music content
var battle_serial = 0    # counts battles started, so each battle (and its stinger) is a new music moment
var _music_queued = false
var backdrop = null       # Backdrop node: the painted picture over the starfield (src/ui/backdrop.gd)
var backgrounds = null    # Backgrounds: which picture suits each screen, adventure and region
var _backdrop_queued = false
var log_seen = 0         # battle log lines already turned into sounds
var over_sounded = false
var tutorial = null      # Tutorial in progress (set by start_config when the battle is a lesson)
var intro = {}           # {names, decks}: a "vs" splash shown once when a local battle starts
var history = null       # MatchHistory of the current profile
var run_history = null   # RunHistory of the current profile (finished and abandoned adventure runs)
var watching = false     # true while a battle from the match history is being played back
var skip_pending = false # Skip: the paced enemy moves run at once until it is your move
var show_tools = false
var show_state = false
var replay_queue = []
var inspect_panel = null
# Base content only; the studio edits on top of this. Built the first time something asks for it (the studio),
# so start-up and every content reload read the base pack once instead of twice.
var _base_db = null
var base_db:
	get:
		if _base_db == null and db != null:
			_base_db = CardDB.new()
			_base_db.load_pack("res://content/base")
		return _base_db
	set(value):
		_base_db = value
var packs_root = "user://packs"   # tests point this elsewhere
var bundled_packs_root = "res://content/packs"   # packs that ship with the game (read-only, can be disabled)
var content_problems = []
var battle_config = {}    # last battle started outside an adventure, for "Play again"
var battle_effect = ""    # the enemy effect of the adventure stop being fought ("" outside adventures)

var touch_input = null   # TouchInput: long-press, drag-scroll and the back gesture on touch screens

func _ready():
	# Saves from before the rename to Realmsworn live in the old folder: copy them over once
	# (only for the real save folders; tests point save_root/packs_root elsewhere).
	if save_root == "user://profiles" and packs_root == "user://packs":
		UserDirMigration.migrate(UserDirMigration.old_dir(), OS.get_user_data_dir())
	UITheme.touch = TouchInput.is_touch()
	theme = UITheme.build()
	touch_input = TouchInput.new()
	add_child(touch_input)
	sound = Sound.new()
	add_child(sound)
	music = MusicPlayer.new()
	add_child(music)
	var bg = Starfield.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	background = bg
	backgrounds = Backgrounds.new()
	backdrop = Backdrop.new()
	add_child(backdrop)
	var margin = MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for edge in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		margin.add_theme_constant_override(edge, 14)
	add_child(margin)
	screen_root = margin
	if reload_content() == null:
		_add_label(screen_root, "Content errors: " + str(db.errors))
		if _smoke_test_wanted():
			_smoke_test.call_deferred()
		return
	saves = SaveSystem.new(save_root)
	profile = saves.load_profile(PROFILE)
	if profile == null:
		profile = saves.new_profile(PROFILE)
	saves.save(PROFILE, profile)
	progression = Progression.new(db, profile)
	progression.convert_old_duplicates()   # old saves kept extra relic copies
	progression.move_signatures_to_slot()   # the signature relic has its own slot now
	goals = Goals.new(db, profile, progression)
	goals.refresh(local_now())
	modes = Modes.new(db, profile)
	history = MatchHistory.new(saves, PROFILE)
	run_history = RunHistory.new(saves, PROFILE)
	apply_settings()
	# once more when the tree knows its current scene (owns_window): full screen and the screen-shape fit
	_apply_window.call_deferred(profile.get("settings", {}))
	adventure_ui = AdventureScreens.new(self)
	menus = MenuScreens.new(self)
	show_menu()
	if _smoke_test_wanted():
		_smoke_test.call_deferred()

# Exported-build check: `Realmsworn.exe --headless -- --smoke-test` (src/build/smoke_test.gd).
func _smoke_test():
	get_tree().quit(load(SMOKE_TEST).new().run(self))

static func _smoke_test_wanted():
	return Array(OS.get_cmdline_user_args()).has(SMOKE_TEST_ARG)

func set_mood(mood):
	if background != null:
		background.set_mood(mood)
	if backdrop != null:
		backdrop.set_mood(mood)

# ---------- content ----------
# Rebuilds the card database from the base pack plus the player's own pack. Entries that fail
# validation are left out and reported. Returns the problem list, or null if base content is broken.
func reload_content() -> Variant:
	var fresh = CardDB.new()
	if not fresh.load_pack("res://content/base"):
		db = fresh
		return null
	packs = PackManager.new(packs_root, bundled_packs_root)
	content_problems = packs.load_into(fresh)
	db = fresh
	_base_db = null
	CardWidget.keyword_names = _all_keyword_names()
	KeywordFx.learn(db.keywords)
	music_lib = MusicLibrary.new(db)
	if music != null:
		music.library = music_lib
	if progression != null:
		progression.db = db
	if goals != null:
		goals.db = db
		goals.invalidate()
	if modes != null:
		modes.db = db
	if studio != null:
		studio.model.db = base_db
	return content_problems

func _all_keyword_names():
	var out = []
	for id in db.keywords:
		out.append(str(db.keywords[id].get("name", "")))
	return out

func show_studio():
	if studio == null:
		studio = load(STUDIO_SCREEN).new(self)
	studio.show()

# ---------- menu ----------
func show_menu():
	menus.show_menu()

# ---------- adventure flow ----------
# `who` is a champion id (normal play) or a deck id (tests and sandbox).
# `second`: a partner champion (duo, src/adventure/run_extras.gd); `curses`: curse ids picked for this run.
func start_adventure(adventure_id, who, seed_value = -1, second = "", curses = []):
	if seed_value < 0:
		seed_value = int(Time.get_unix_time_from_system()) & 0x7fffffff
	if saves.load_run(PROFILE) != null:
		message = "Finish or abandon your current adventure first."
		show_menu()
		return
	if db.champions.has(who) and not progression.is_unlocked(who):
		message = progression.why_locked(who)
		menus.show_adventures()
		return
	if progression.why_adventure_locked(adventure_id) != "":
		message = progression.why_adventure_locked(adventure_id)
		menus.show_adventures()
		return
	if db.champions.has(who) and not db.adventure_champions(db.adventures[adventure_id]).has(who):
		message = "That champion can't take this adventure."
		menus.show_adventures()
		return
	var why_partner = _why_not_partner(who, second)
	if why_partner != "":
		message = why_partner
		menus.show_adventures()
		return
	run = AdventureRun.new(db)
	if db.champions.has(who):
		run.start(adventure_id, who, seed_value, progression.start_bonuses(who), progression.equipped_relics(who), "", _run_extras(second, curses))
		run.offer_comeback(progression.take_comeback(who))   # a free power choice after an early loss
	else:
		run.start(adventure_id, who, seed_value)
	_pay_curses()
	profile["adventures"]["started"] += 1
	run.state["item_scope"] = str(progression.economy().get("item_scope", "card"))   # items on one card or every copy
	run.state["revive_full"] = bool(progression.economy().get("revive_full_health", false))
	run.state["treasury"] = progression.treasury()   # boss loot claimed before can show up in card offers
	saves.save(PROFILE, profile)
	save_run()
	show_run()

# Starts a champion journey leg (src/progression/journeys.gd): its adventure, marked so a win completes the leg.
func start_journey(champ_id, index, seed_value = -1):
	var leg = Journeys.new(db, progression).leg(champ_id, index)
	if saves.load_run(PROFILE) != null:
		start_adventure(leg.get("adventure", ""), champ_id, seed_value)   # says to finish the current one first
		return
	if leg.is_empty() or leg["why"] != "":
		message = leg.get("why", "No such journey leg.")
		menus.show_champions(champ_id)
		return
	start_adventure(leg["adventure"], champ_id, seed_value)
	if run != null and run.state.get("adventure", "") == leg["adventure"] and not run.state.has("journey"):
		run.state["journey"] = {"champion": champ_id, "leg": index}
		run.state["notice"] = "%s: %s" % [leg["name"], leg["intro"]]
		save_run()
		show_run()

# The champions a mode offers: every unlocked champion, or a few picked at random (champion draft modes).
func mode_champions(mode_id):
	var unlocked = db.champions.keys().filter(func(id): return progression.is_unlocked(id))
	return modes.champion_offers(mode_id, local_now(), unlocked)

# A partner must be another unlocked champion ("" = no partner).
func _why_not_partner(who, second):
	if second == "":
		return ""
	if not db.champions.has(second) or second == who or not db.champions.has(who):
		return "Choose two different champions."
	if not progression.is_unlocked(second):
		return progression.why_locked(second)
	return ""

# Run options for AdventureRun.start: the partner and the curses the player may take.
func _run_extras(second, curses):
	var out = {}
	if second != "":
		out["second"] = second
	var ok = RunExtras.valid_curses(db, curses, int(profile.get("adventures", {}).get("won", 0)))
	if not ok.is_empty():
		out["curses"] = ok
	return out

# Curses pay gold per battle won from the reward profile (economy "curses").
func _pay_curses():
	if run != null and run.heat() > 0:
		run.state["curse_gold"] = RunExtras.gold_per_win(run.heat(), progression.economy().get("curses", {}))

# Starts a game mode run: the mode builds a generated map (seeded by the date for daily and weekly).
func start_mode(mode_id, who, seed_value = -1, second = "", curses = []):
	if seed_value < 0:
		seed_value = int(Time.get_unix_time_from_system()) & 0x7fffffff
	if saves.load_run(PROFILE) != null:
		message = "Finish or abandon your current adventure first."
		show_menu()
		return
	var why = modes.why_locked(mode_id, local_now())
	if why == "" and db.champions.has(who) and not progression.is_unlocked(who):
		why = progression.why_locked(who)
	if why != "":
		message = why
		menus.show_modes()
		return
	var kind = db.modes[mode_id].get("kind", "random")
	if why == "" and db.champions.has(who) and not mode_champions(mode_id).has(who):
		why = "That champion is not offered in this mode right now."
	if why == "" and kind == "double":
		if not db.champions.has(second) or second == who:
			why = "Choose two different champions."
		elif not progression.is_unlocked(second):
			why = progression.why_locked(second)
	if why != "":
		message = why
		menus.show_modes()
		return
	var built = modes.build(mode_id, local_now(), seed_value)
	if kind == "double":
		built["opts"]["second"] = second
	var extras = _run_extras("", curses)
	if extras.has("curses"):
		built["opts"]["curses"] = extras["curses"]
	run = AdventureRun.new(db)
	if db.champions.has(who):
		# Constellation trials play at a set level and star count; "relics": false leaves the relic slots empty.
		var relics = progression.equipped_relics(who) if db.modes[mode_id].get("relics", true) else []
		run.start(built["adventure"], who, built["seed"], progression.start_bonuses(who, modes.fixed_progress(mode_id)), relics, kind, built["opts"])
	else:
		run.start(built["adventure"], who, built["seed"], {}, [], kind, built["opts"])
	run.state["mode_id"] = mode_id
	_pay_curses()
	modes.start_attempt(mode_id, local_now())
	profile["adventures"]["started"] += 1
	run.state["item_scope"] = str(progression.economy().get("item_scope", "card"))   # items on one card or every copy
	run.state["revive_full"] = bool(progression.economy().get("revive_full_health", false))
	run.state["treasury"] = progression.treasury()   # boss loot claimed before can show up in card offers
	saves.save(PROFILE, profile)
	save_run()
	show_run()

func resume_adventure():
	var saved = saves.load_run(PROFILE)
	if saved == null:
		show_menu()
		return
	var missing = missing_content(saved)
	if not missing.is_empty():
		message = "This adventure uses content that is not loaded (%s). Enable its content pack to continue; the save is kept." % ", ".join(PackedStringArray(missing.slice(0, 3)))
		show_menu()
		return
	run = AdventureRun.new(db, saved)
	show_run()

# Ids a saved run needs that the loaded content does not have (for example from a disabled pack).
func missing_content(state):
	var out = []
	if not state.has("generated") and not db.adventures.has(state.get("adventure", "")):
		out.append(str(state.get("adventure", "")))
	for id in state.get("deck", []):
		# cards with items or hand changes are derived ids, built on demand: a fresh start has not built them yet
		if not db.materialize(id) and not out.has(id):
			out.append(id)
	for id in state.get("powers", []) + state.get("relics", []):
		if db.ability_source(id) == null and not out.has(id):
			out.append(id)
	var champ = state.get("champion_id", "")
	if champ != "" and not db.champions.has(champ):
		out.append(champ)
	return out

func abandon_run():
	# an abandoned run still goes in the run history (once it has fought a battle)
	var saved = saves.load_run(PROFILE)
	if run_history != null and typeof(saved) == TYPE_DICTIONARY and not RunRecap.battles(saved).is_empty() and not saved.get("applied", false):
		run_history.add(RunRecap.history_entry(saved, db, int(Time.get_unix_time_from_system()),
			"" if str(saved.get("status", "")) in ["won", "lost"] else "abandoned"))
	saves.delete_run(PROFILE)
	run = null
	show_menu()

func save_run():
	if run != null:
		saves.save_run(PROFILE, run.state)

# Shows whatever the run is waiting for.
func show_run():
	message = ""
	screen = "adventure"
	match run.state["status"]:
		"map":
			adventure_ui.show_map()
		"combat":
			start_run_battle()
		"reward":
			adventure_ui.show_reward()
		"shop":
			adventure_ui.show_shop()
		"healer":
			adventure_ui.show_healer()
		"removal":
			adventure_ui.show_removal()
		"event":
			adventure_ui.show_event()
		"trader":
			adventure_ui.show_trader()
		"defeated":
			adventure_ui.show_defeated()
		"chapter":
			adventure_ui.show_chapter()
		"draft":
			adventure_ui.show_draft()
		"won", "lost":
			_apply_run_result()
			adventure_ui.show_end()

# Rebuilds the battle from its seed and replays saved actions, so a battle can be resumed.
func start_run_battle():
	_reset_animation_memory()
	battle_serial += 1
	watching = false
	skip_pending = false
	redo_stack = []
	undo_mark = {}
	tutorial = null
	# The Power Fantasy level is fixed per battle, so resuming and undo replay with the same numbers.
	if not run.state["combat"].has("power_fantasy"):
		run.state["combat"]["power_fantasy"] = power_fantasy()
	if not run.state["combat"].has("enemy_strength"):
		run.state["combat"]["enemy_strength"] = enemy_strength()
	var cfg = run.encounter_config()
	game = Combat.new(db, run.state["combat"]["seed"])
	game.setup(cfg)
	for action in run.state["combat"]["history"]:
		if not game.apply(action):
			push_warning("Saved battle could not be replayed; restarting it.")
			game = Combat.new(db, run.state["combat"]["seed"])
			game.setup(cfg)
			run.record_combat([])
			break
	ai = AIPlayer.new(cfg["enemy"].get("personality", "midrange"), ai_level(cfg["enemy"]), cfg["enemy"].get("ai_weights", {}))
	ai_token += 1
	if run.state.has("guided"):   # the guided adventure coaches its battles like lessons
		var lesson = Tutorial.guided_lesson(Tutorial.guided(), run.state["node"])
		if lesson != null:
			tutorial = Tutorial.new(lesson)
	battle_name = cfg["name"]
	battle_effect = str(cfg.get("node_effect", ""))
	encounter_id = ""
	seed_used = run.state["combat"]["seed"]
	screen = "combat"
	recorded = false
	message = ""
	inspect_text = "Hover over any card to see its details."
	_reset_selection()
	_advance()

func _on_battle_done():
	if run == null or run.state.get("status", "") != "combat":
		return   # already done (CONTINUE pressed while the run was about to go on by itself)
	var node_type = ""
	if run.current_node() != null:
		node_type = str(run.current_node().get("type", ""))
	RunRecap.add_battle(run.state, RunRecap.battle_summary(game, ME, battle_name, node_type))
	var flawless = flawless_gold() if game.winner == ME and int(game.players[ME].get("nexus_lost", 0)) == 0 else 0
	run.finish_combat(game.winner, game.base_nexus(ME), game.players[ME]["persist"], flawless)
	save_run()
	show_run()

# Applies XP, relics and records once per finished run. The flag is saved with the run,
# so quitting on the results screen and coming back does not apply them twice.
func _apply_run_result():
	if run.state.get("applied", false):
		return
	if run.state.has("guided"):   # the guided adventure only marks itself done: no XP, relics or quests
		if run.state["status"] == "won":
			if not profile.has("tutorials"):
				profile["tutorials"] = {}
			profile["tutorials"][run.state["guided"]] = true
		run.state["result"] = {}
		run.state["applied"] = true
		saves.save(PROFILE, profile)
		save_run()
		return
	run.state["result"] = progression.apply_run(run.state)
	var g = goals.record_run(run.state, run.state["result"].get("levels", []).size(), local_now())
	run.state["result"]["quests_done"] = g["quests_done"]
	run.state["result"]["legend_levels"] = g["legend_levels"]
	run.state["result"]["legend_xp"] = g["legend_xp"]
	run.state["result"]["vault"] = vault().record(goals.run_stats(run.state, run.state["result"].get("levels", []).size()), local_now())
	if run.state.has("mode_id"):
		run.state["result"]["mode"] = modes.finish(run.state)
	run.state["applied"] = true
	if run_history != null:
		run_history.add(RunRecap.history_entry(run.state, db, int(Time.get_unix_time_from_system())))
	saves.save(PROFILE, profile)
	save_run()

func end_run():
	if run != null and run.is_over():
		_apply_run_result()
		saves.delete_run(PROFILE)
	run = null
	show_menu()

# From a finished run's results straight to the adventure list.
func end_run_to_adventures():
	end_run()
	menus.show_adventures()

# ---------- game flow ----------
func _reset_animation_memory():
	last_health = {}
	last_nexus = [-1, -1]
	seen_units = {}
	log_seen = -1          # catch up with the log on the next screen without playing anything
	over_sounded = false

func start_game(id, seed_value = -1):
	var enc = db.encounters[id].duplicate(true)
	if not enc.has("power_fantasy"):
		enc["power_fantasy"] = power_fantasy()
	if not enc.has("enemy_strength"):
		enc["enemy_strength"] = enemy_strength()
	start_config(enc, seed_value)
	encounter_id = id

# Starts a battle from any encounter-shaped config (studio playtests use this directly).
func start_config(enc, seed_value = -1):
	_reset_animation_memory()
	battle_serial += 1
	ME = 0
	FOE = 1
	ai_enabled = not enc.get("hotseat", false)
	replay_queue = []
	watching = false
	skip_pending = false
	redo_stack = []
	undo_mark = {}
	encounter_id = ""
	battle_config = enc
	battle_effect = ""
	if seed_value < 0:
		seed_value = int(Time.get_unix_time_from_system()) & 0x7fffffff
	seed_used = seed_value
	run = null
	battle_name = enc.get("name", "Battle")
	game = Combat.new(db, seed_value)
	game.setup(enc)
	tutorial = null
	if enc.has("tutorial"):
		var lesson = Tutorial.find(enc["tutorial"])
		if lesson != null:
			tutorial = Tutorial.new(lesson)
	if enc.get("auto_keep", false):
		for side in range(2):
			game.apply({"type": "mulligan", "player": side, "indices": []})
	ai = AIPlayer.new(enc["enemy"].get("personality", "midrange"), ai_level(enc["enemy"]), enc["enemy"].get("ai_weights", {}))
	ai_token += 1
	screen = "combat"
	recorded = false
	message = ""
	inspect_text = "Hover over any card to see its details."
	_reset_selection()
	_advance()

# Hotseat: the screen always shows the side that has to act at the bottom.
func _hotseat_swap():
	var actor = game.priority
	if game.phase == "mulligan":
		actor = 0 if not game.players[0]["mulligan_done"] else 1
	if actor != ME:
		ME = actor
		FOE = 1 - actor
		_reset_selection()
		_reset_animation_memory()

# ---------- profiles ----------
# The sandbox profile is a separate save: everything unlocked, free stars, unlimited currencies.
func use_profile(name):
	PROFILE = name
	profile = saves.load_profile(PROFILE)
	if profile == null:
		profile = saves.new_profile(PROFILE)
	if name == "sandbox":
		profile["sandbox"] = true
	saves.save(PROFILE, profile)
	progression = Progression.new(db, profile)
	progression.convert_old_duplicates()
	progression.move_signatures_to_slot()
	# Quests and modes keep their own reference to the profile: rebuild them too, or they would keep
	# recording into the profile that was left (and read a stale content database).
	goals = Goals.new(db, profile, progression)
	goals.refresh(local_now())
	modes = Modes.new(db, profile)
	history = MatchHistory.new(saves, PROFILE)
	run_history = RunHistory.new(saves, PROFILE)
	apply_settings()
	run = null

# The clock quests rotate by: Unix seconds shifted to the computer's time zone, so days start at local midnight.
# Tests set `clock_override`.
var clock_override = -1
func local_now():
	if clock_override >= 0:
		return clock_override
	return int(Time.get_unix_time_from_system()) + int(Time.get_time_zone_from_system().get("bias", 0)) * 60

func save_profile():
	saves.save(PROFILE, profile)

# Cosmetics (src/progression/cosmetics.gd): card backs, board themes and Nexus styles unlocked by achievements.
# Kept on the profile, so a fresh one is cheap; rebuilt when the profile or content changes.
var _cosmetics = null
func cosmetics() -> Variant:
	if profile == null:
		return null
	if _cosmetics == null or _cosmetics.profile != profile or _cosmetics.goals != goals:
		_cosmetics = Cosmetics.new(profile, goals)
	return _cosmetics

# The board theme you wear (empty in hotseat, the classic table).
func board_look() -> Dictionary:
	if not ai_enabled or cosmetics() == null:
		return {}
	return cosmetics().look("board")

# Puts the card back you wear on every card back (CardWidget.back_style).
func apply_cosmetics():
	CardWidget.back_style = cosmetics().look("card_back") if cosmetics() != null else {}

func equip_cosmetic(id):
	if cosmetics() == null or not cosmetics().equip(id):
		return false
	save_profile()
	apply_cosmetics()
	return true

# The Weekly Cache (src/progression/vault.gd); it keeps its state on the profile, so a fresh one is cheap.
func vault():
	return Vault.new(db, profile, progression, goals)

# Applies profile settings (settings_model.gd): sound, text sizes, colours, motion, animation speed, the window
# and touch layout. Called at start and after every change on the Settings screen.
func apply_settings():
	var settings = SettingsModel.migrate(profile.get("settings", {}))
	if progression != null:
		progression.sync_relic_rules()   # the economy setting picks the relic upgrade rules
	step_delay = {"slow": 0.8, "normal": 0.4, "fast": 0.15}.get(settings.get("speed", "normal"), 0.4)
	var vol = SettingsModel.volumes(settings)
	if sound != null:
		sound.pad_enabled = music_lib == null or not music_lib.has_music()
		sound.set_volumes(vol[0], vol[1])
	if music != null:
		music.set_volume(vol[1])
	UITheme.text_scale = SettingsModel.card_text_scale(settings)
	UITheme.set_colour_mode(SettingsModel.value(settings, "colour_mode"))
	UITheme.reduced_motion = SettingsModel.value(settings, "reduced_motion")
	BattleFx.speed = SettingsModel.anim_speed(settings) * SettingsModel.battle_speed(settings)
	BattleFx.shake = SettingsModel.value(settings, "screen_shake") and not UITheme.reduced_motion
	BattleFx.flashes = SettingsModel.value(settings, "flashes")
	KeywordFx.level = effects_level()
	CardWidget.lane_text = SettingsModel.value(settings, "lane_text")
	var ui_scale = SettingsModel.ui_text_scale(settings)
	var touch_now = SettingsModel.touch_on(settings, TouchInput.is_touch())
	if not is_equal_approx(ui_scale, UITheme.ui_scale) or touch_now != UITheme.touch:
		UITheme.ui_scale = ui_scale
		UITheme.touch = touch_now
		theme = UITheme.build()
	if touch_input != null and is_instance_valid(touch_input):
		touch_input.configure(touch_now, SettingsModel.long_press_seconds(settings), SettingsModel.value(settings, "vibrate"))
	_apply_window(settings)
	apply_edges()
	apply_cosmetics()

var _window_size_applied = ""
var edge_margins = [14, 14, 14, 14]   # the screen's margins now: left, top, right, bottom (tests read them)
var _edge_timer = null

# Keeps every screen clear of camera holes and rounded corners (SettingsModel.edge_margins). Runs when settings
# change, when the window resizes and, on phones, every second (turning the phone round moves the camera hole
# to the other side without changing the window size).
func apply_edges():
	if screen_root == null or not is_instance_valid(screen_root):
		return
	if is_inside_tree() and not get_viewport().size_changed.is_connected(apply_edges):
		get_viewport().size_changed.connect(apply_edges)
	if is_inside_tree() and OS.has_feature("mobile") and _edge_timer == null:
		_edge_timer = Timer.new()
		_edge_timer.wait_time = 1.0
		_edge_timer.timeout.connect(apply_edges)
		add_child(_edge_timer)
		_edge_timer.start()
	var settings = profile.get("settings", {}) if typeof(profile) == TYPE_DICTIONARY else {}
	var safe = Rect2i()
	var win = Vector2i.ZERO
	var scale = 1.0
	if is_inside_tree() and OS.has_feature("mobile"):
		safe = DisplayServer.get_display_safe_area()
		win = DisplayServer.window_get_size()
		if win.x > 0:
			scale = get_viewport().get_visible_rect().size.x / float(win.x)
	var m = SettingsModel.edge_margins(settings, safe, win, scale, UITheme.touch)
	if m == edge_margins and screen_root.get_theme_constant("margin_left") == m[0]:
		return
	edge_margins = m
	var keys = ["margin_left", "margin_top", "margin_right", "margin_bottom"]
	for i in range(4):
		screen_root.add_theme_constant_override(keys[i], m[i])


# True when this is the game itself (its scene is the one the engine started), not a tool or a test that made
# the game inside its own window: those size their window themselves, so the full screen default and the
# screen-shape fit leave it alone.
func owns_window() -> bool:
	return is_inside_tree() and get_tree().current_scene == self

# The window mode to use: the saved choice, else full screen for the real game on a PC (Godot's own --windowed
# switch asks for a window) and a window for tools.
func window_mode(settings) -> String:
	if settings.has("window_mode") or (owns_window() and not _asked_for_window()):
		return SettingsModel.value(settings, "window_mode")
	return "windowed"

static func _asked_for_window() -> bool:
	var args = OS.get_cmdline_args()
	return args.has("--windowed") or args.has("-w") or args.has("--resolution")

# Window mode, window size, vsync and frame cap. Desktop only: phones and headless runs keep their own.
func _apply_window(settings):
	if DisplayServer.get_name() == "headless" or Engine.is_editor_hint() or OS.has_feature("mobile"):
		return
	var modes = {"windowed": DisplayServer.WINDOW_MODE_WINDOWED, "borderless": DisplayServer.WINDOW_MODE_FULLSCREEN,
		"fullscreen": DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN}
	var want = modes.get(window_mode(settings), DisplayServer.WINDOW_MODE_WINDOWED)
	var now = DisplayServer.window_get_mode()
	if want == DisplayServer.WINDOW_MODE_WINDOWED:
		if now in [DisplayServer.WINDOW_MODE_FULLSCREEN, DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN]:
			DisplayServer.window_set_mode(want)
		# Only once the player picks a size, and then only when it changes (or the window leaves full screen),
		# so a window resized by hand stays put and tools that size the window themselves are left alone.
		var key = str(SettingsModel.value(settings, "window_size")) if settings.has("window_size") else ""
		var size = SettingsModel.parse_size(key)
		var changed = key != _window_size_applied or now != DisplayServer.WINDOW_MODE_WINDOWED
		_window_size_applied = key
		if changed and size != Vector2i.ZERO and now != DisplayServer.WINDOW_MODE_MAXIMIZED and DisplayServer.window_get_size() != size:
			var screen = DisplayServer.screen_get_usable_rect(DisplayServer.window_get_current_screen())
			size = Vector2i(min(size.x, screen.size.x), min(size.y, screen.size.y))
			DisplayServer.window_set_size(size)
			DisplayServer.window_set_position(screen.position + (screen.size - size) / 2)
	elif now != want:
		DisplayServer.window_set_mode(want)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if SettingsModel.value(settings, "vsync") else DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = SettingsModel.value(settings, "max_fps")
	if owns_window():
		var win = get_window()
		if not win.size_changed.is_connected(fit_window_shape):
			win.size_changed.connect(fit_window_shape)
		fit_window_shape()

# Fills the PC window whatever its shape (SettingsModel.desktop_fit): wide screens get a wider layout instead of
# black bars at the sides. Runs when the window changes size or mode; a battle is laid out again for the new width.
var layout_size = Vector2i(SettingsModel.LAYOUT_SIZE)   # the layout the window shows now (tests read it)
func fit_window_shape(window_size = null):
	var win = get_window() if is_inside_tree() else null
	if window_size == null:
		if win == null:
			return
		window_size = win.size
	var fit = SettingsModel.desktop_fit(window_size)
	if win != null and owns_window():
		var aspect = Window.CONTENT_SCALE_ASPECT_EXPAND if fit[1] else Window.CONTENT_SCALE_ASPECT_KEEP
		if win.content_scale_aspect != aspect:
			win.content_scale_aspect = aspect
		var base = SettingsModel.LAYOUT_SIZE if fit[1] else fit[0]
		if win.content_scale_size != base:
			win.content_scale_size = base
	if fit[0] == layout_size:
		return
	layout_size = fit[0]
	if screen == "combat" and game != null:
		_refresh.call_deferred()

# F11 or Alt+Enter: between full screen and a window (PC only). The choice is saved like the one in Settings.
static func is_fullscreen_key(event) -> bool:
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return false
	var code = event.physical_keycode if event.keycode == KEY_NONE else event.keycode
	return (code == KEY_F11 and not event.alt_pressed) or (code in [KEY_ENTER, KEY_KP_ENTER] and event.alt_pressed)

func toggle_fullscreen():
	if OS.has_feature("mobile") or profile == null:
		return
	var settings = profile.get("settings", {})
	profile["settings"] = settings
	settings["window_mode"] = "borderless" if window_mode(settings) == "windowed" else "windowed"
	SettingsModel.sync_legacy(settings)
	save_profile()
	_apply_window(settings)
	if screen == "settings" and menus != null:
		menus.show_settings()

func _input(event):
	if key_capture == "" and is_fullscreen_key(event):
		toggle_fullscreen()
		if is_inside_tree():
			get_viewport().set_input_as_handled()

# Keyboard shortcuts (KeyBindings; rebound on the Settings screen). Returns the action handled, or "".
func _unhandled_key_input(event):
	if handle_key(event) != "":
		get_viewport().set_input_as_handled()

var key_capture = ""   # the Settings screen is waiting for a new key for this action

func handle_key(event) -> String:
	if key_capture != "" and event is InputEventKey and event.pressed and not event.echo:
		if event.keycode in [KEY_CTRL, KEY_SHIFT, KEY_ALT, KEY_META]:
			return ""
		var id = key_capture
		key_capture = ""
		if event.keycode != KEY_ESCAPE:
			KeyBindings.rebind(profile["settings"], id, KeyBindings.from_event(event))
			save_profile()
		if screen == "settings":
			menus.show_settings()
		return "rebind"
	var action = KeyBindings.action_for(event, profile.get("settings", {}) if profile != null else {})
	if action == "":
		return ""
	if screen != "combat" or game == null:
		if action == "cancel" and touch_input != null and is_instance_valid(touch_input):
			return action if touch_input.go_back() != "" else ""
		return ""
	match action:
		"confirm":
			var p = _primary()
			if p[1] == null:
				return ""
			p[1].call()
		"cancel":
			if selected_hand == -1 and selected_unit == -1 and attack_group.is_empty() and blocks.is_empty():
				return ""
			_on_clear()
		"select_all":
			if watching or game.priority != ME or _defending() or not game.can_attack(ME):
				return ""
			_on_select_all()
		"undo":
			if not undo_allowed():
				return ""
			undo()
		"redo":
			if redo_stack.is_empty():
				return ""
			redo()
		"skip":
			if not can_skip():
				return ""
			skip()
		"log":
			_on_toggle_log()
		_:
			var i = int(action.trim_prefix("hand_")) - 1
			if watching or i < 0 or i >= game.players[ME]["hand"].size():
				return ""
			_on_hand(i)
	return action

func show_packs():
	if packs_ui == null:
		packs_ui = load(PACKS_SCREEN).new(self)
	packs_ui.show()

func show_cards():
	if cards_ui == null:
		cards_ui = load(CARDS_SCREEN).new(self)
	cards_ui.show()

func show_sandbox():
	if sandbox_ui == null:
		sandbox_ui = load(SANDBOX_SCREEN).new(self)
	sandbox_ui.show()

# ---------- sandbox tools in battle ----------
func sandbox_do(op, side, extra = {}):
	redo_stack = []
	undo_mark = {}
	var action = {"type": "sandbox", "player": side, "op": op}
	action.merge(extra)
	if not game.apply(action):
		message = "That tool can't be used right now."
	else:
		message = ""
		_reset_selection()
	_advance()

func sandbox_reset():
	start_config(battle_config, seed_used)

# Restarts the battle with the same seed and plays the recorded actions back one by one.
func sandbox_replay():
	var actions = game.history.duplicate(true)
	var hotseat = not ai_enabled
	var config = battle_config.duplicate(true)
	config["hotseat"] = true
	start_config(config, seed_used)
	battle_config["hotseat"] = hotseat
	replay_queue = actions
	message = "Replaying %d action(s)..." % actions.size()
	_refresh()
	if is_inside_tree():
		get_tree().create_timer(step_delay).timeout.connect(replay_step)

func replay_step():
	if replay_queue.is_empty() or screen != "combat":
		return
	if not game.apply(replay_queue.pop_front()):
		replay_queue = []
		message = "Replay stopped: an action no longer applies."
	elif replay_queue.is_empty():
		message = "Replay finished."
		if not watching:
			ai_enabled = not battle_config.get("hotseat", false)
	_refresh()
	if not replay_queue.is_empty() and is_inside_tree():
		get_tree().create_timer(max(0.05, playback_delay()) if watching else step_delay).timeout.connect(replay_step)

func state_text():
	var lines = ["Round %d   phase %s   priority P%d   seed %d" % [game.round_num, game.phase, game.priority, seed_used]]
	for p in range(2):
		var pl = game.players[p]
		lines.append("")
		lines.append("P%d %s  Nexus %d/%d  mana %d/%d  spell %d  deck %d  token %s" % [p, "(you)" if p == ME else "", pl["nexus"], pl["max_nexus"],
			pl["mana"], pl["gems"], pl["spell_mana"], pl["deck"].size(), str(pl["attack_token"])])
		var hand = []
		for id in pl["hand"]:
			hand.append(db.cards[id]["name"])
		lines.append("  hand: " + ", ".join(PackedStringArray(hand)))
		for u in pl["board"]:
			lines.append("  [%d] %s %d/%d%s %s" % [u["uid"], game.card(u["card"])["name"], game.power_of(u), game.health_of(u),
				" dmg %d" % u["damage"] if u["damage"] > 0 else "", str(game.keywords_of(u))])
		for l in pl["landmarks"]:
			lines.append("  [%d] %s countdown %d" % [l["uid"], game.card(l["card"])["name"], l["countdown"]])
		if not pl["powers"].is_empty():
			lines.append("  powers: " + str(pl["powers"]))
		if not pl["counters"].is_empty():
			lines.append("  counters: " + str(pl["counters"]))
	lines.append("")
	lines.append("Spell stack (top last): " + (str(game.stack) if not game.stack.is_empty() else "empty"))
	lines.append("Pending triggers: %d" % game.events.size())
	for e in game.events:
		lines.append("  " + str(e).left(160))
	lines.append("Attacks: " + (str(game.attacks) if not game.attacks.is_empty() else "none"))
	lines.append("Actions so far: %d" % game.history.size())
	return "\n".join(PackedStringArray(lines))

func _reset_selection():
	selected_hand = -1
	picked_targets = []
	selected_unit = -1
	mulligan_pick = []
	attack_group = {}
	blocks = {}

func _ai_must_act():
	if not ai_enabled or game.phase == "over" or game.error != "":
		return false
	if game.phase == "mulligan":
		return not game.players[FOE]["mulligan_done"]
	return game.priority == FOE

# How hard the AI plays: the battle's own "ai_level" if it sets one, else the player's setting.
func ai_level(enemy_cfg):
	return enemy_cfg.get("ai_level", profile.get("settings", {}).get("ai_difficulty", PowerFantasy.DEFAULT_AI))

# Watching enemy turns: in the running game the AI makes one move at a time with a pause between moves.
# Tests and the headless tools are not in the scene tree, so the AI acts at once there.
const ENEMY_PACES = {"instant": 0.0, "fast": 0.3, "normal": 0.6, "slow": 1.0}
var ai_busy = false
var ai_token = 0

func _paced():
	return is_inside_tree() and ai_enabled and not skip_pending and ENEMY_PACES.get(profile.get("settings", {}).get("enemy_pace", "normal"), 0.6) > 0.0

func _ai_step(token):
	ai_busy = false
	if token != ai_token or game == null or screen != "combat" or not _ai_must_act():
		return
	var action = ai.choose(game, FOE)
	if not _apply_with_sound(action):
		message = "AI produced an illegal action: " + str(action)
	elif not game.log_lines.is_empty():
		message = "Enemy: " + str(game.log_lines[-1])
	_advance()

func _advance():
	var guard = 0
	var paced = _paced()
	# The AI acts until it is your move; with Auto pass on, moves where you can do nothing are passed for you.
	while guard < 120:
		guard += 1
		if _ai_must_act():
			if paced:
				if not ai_busy:
					# a fresh token, so a timer left over from before a Skip does nothing
					ai_token += 1
					ai_busy = true
					get_tree().create_timer(playback_delay()).timeout.connect(_ai_step.bind(ai_token))
				break
			var action = ai.choose(game, FOE)
			if not _apply_with_sound(action):
				message = "AI produced an illegal action: " + str(action)
				break
			continue
		if _auto_pass_due():
			if paced and block_pause_due():
				# the enemy has just blocked: hold the fight in the lanes for a beat so you see who blocks whom
				block_pause_step = game.history.size()
				get_tree().create_timer(BLOCK_PAUSE / battle_speed()).timeout.connect(_after_block_pause.bind(game, block_pause_step))
				break
			if not game.apply({"type": "pass", "player": ME}):
				break
			continue
		break
	skip_pending = false
	var won_run_battle = false
	if game.phase == "over" and not recorded:
		recorded = true
		won_run_battle = run != null and game.winner == ME and not watching
		if not game.sandbox and ai_enabled and tutorial == null:
			if game.winner == 0:
				profile["wins"] += 1
			elif game.winner == 1:
				profile["losses"] += 1
			_record_battle_goals()
			saves.save(PROFILE, profile)
		if not watching and tutorial == null:
			_record_match()
		if not watching and battle_config.get("source", "") == "tournament":
			menus.tournament().battle_over(battle_config, game.winner)
	if not ai_enabled and game.phase != "over":
		_hotseat_swap()
	if run != null:
		run.record_combat(game.history)
		save_run()
	_refresh()
	if won_run_battle:
		_queue_auto_continue()

# When the enemy blocks your attack and Auto pass would resolve the fight at once, the blockers first stand in the
# lanes across from your attackers for BLOCK_PAUSE seconds (shorter at a higher battle speed), so a block is never
# invisible (Thomas, 0.35 playtest: "the enemy does not block").
const BLOCK_PAUSE = 0.9
var block_pause_step = -1

func block_pause_due():
	if game == null or game.phase != "combat_response" or game.attacking_player != ME or not game.stack.is_empty():
		return false
	if block_pause_step == game.history.size() or effects_level() == "off":
		return false
	return game.attacks.any(func(a): return a["blocker"] != -1)

func _after_block_pause(for_game, step):
	if not is_same(game, for_game) or screen != "combat" or game.history.size() != step:
		return   # you moved yourself, skipped, or left the battle meanwhile
	_advance()

# After a won adventure battle the run carries on by itself (to the rewards, then the map) once the victory has
# shown: the battle's last animations, then WIN_PAUSE seconds (shorter at a higher battle speed). Settings >
# Gameplay "Go on after a win" switches it off; CONTINUE on the round ring still goes on at once.
const WIN_PAUSE = 2.0

func auto_continue_on():
	return SettingsModel.value(profile.get("settings", {}), "auto_continue")

func auto_continue_delay():
	var fx = min(BattleFx.duration(last_fx_plan), 3.0) if not last_fx_plan.is_empty() and effects_level() != "off" else 0.0
	return fx + WIN_PAUSE / battle_speed()

func _queue_auto_continue():
	if not is_inside_tree() or not auto_continue_on():
		return
	get_tree().create_timer(auto_continue_delay()).timeout.connect(_auto_continue.bind(battle_serial))

func _auto_continue(serial):
	if serial != battle_serial or screen != "combat" or run == null or game == null or game.phase != "over" or game.winner != ME:
		return
	_on_battle_done()

# ---------- playback: speed, skip, effects, sound ----------
const SPEEDS = ["slow", "normal", "fast", "instant"]
const EFFECTS = ["full", "reduced", "off"]

func playback_speed():
	var v = str(profile.get("settings", {}).get("enemy_pace", "normal"))
	return v if SPEEDS.has(v) else "normal"

# Seconds between enemy moves and between replay steps (shorter at a higher battle speed).
func playback_delay():
	return ENEMY_PACES.get(playback_speed(), 0.6) / battle_speed()

# The battle speed multiplier (settings "battle_speed": 1x, 2x or 3x).
func battle_speed() -> float:
	return SettingsModel.battle_speed(profile.get("settings", {}))

func cycle_battle_speed():
	_set_setting("battle_speed", SettingsModel.next_battle_speed(SettingsModel.value(profile.get("settings", {}), "battle_speed")))
	_refresh()

# How much animation battles show: "full", "reduced" (no bounces or splash) or "off".
func effects_level():
	var v = str(profile.get("settings", {}).get("effects", "full"))
	v = v if EFFECTS.has(v) else "full"
	# Reduce motion keeps flashes and fades but drops lunges, fly-ins and shakes.
	if v == "full" and profile.get("settings", {}).get("reduced_motion", false):
		return "reduced"
	return v

# The Power Fantasy level id from the settings (adventures and encounters use it; see power_fantasy.gd).
func power_fantasy():
	var v = str(profile.get("settings", {}).get("power_fantasy", PowerFantasy.DEFAULT))
	if db.power_levels.has(v):
		return v
	return PowerFantasy.DEFAULT if db.power_levels.has(PowerFantasy.DEFAULT) else PowerFantasy.NORMAL

# The enemy strength modifier from the settings (0.85 = enemy stats and effects at 85%; power_fantasy.gd).
func enemy_strength() -> float:
	return PowerFantasy.enemy_strength(SettingsModel.value(profile.get("settings", {}), "enemy_strength"))

func sound_on():
	return not profile.get("settings", {}).get("muted", false)

func _set_setting(key, value):
	profile["settings"][key] = value
	saves.save(PROFILE, profile)
	apply_settings()

func cycle_speed():
	_set_setting("enemy_pace", SPEEDS[(SPEEDS.find(playback_speed()) + 1) % SPEEDS.size()])
	_refresh()

func cycle_effects():
	_set_setting("effects", EFFECTS[(EFFECTS.find(effects_level()) + 1) % EFFECTS.size()])
	_refresh()

func toggle_sound():
	_set_setting("muted", sound_on())
	_refresh()

# Skip: plays the waiting enemy moves (or the rest of a replay) at once.
func can_skip():
	if game == null or screen != "combat":
		return false
	if watching:
		return not replay_queue.is_empty()
	return ai_busy or (_ai_must_act() and game.phase != "over")

func skip():
	if not can_skip():
		return
	if watching:
		while not replay_queue.is_empty():
			if not game.apply(replay_queue.pop_front()):
				replay_queue = []
				message = "Replay stopped: an action no longer applies."
				break
		if message == "":
			message = "Replay finished."
		_refresh()
		return
	ai_busy = false
	ai_token += 1
	skip_pending = true
	_advance()

func _playback_buttons(bar):
	var sp = _bar_button(bar, "Speed: " + playback_speed(), cycle_speed)
	sp.custom_minimum_size = Vector2(116, 30)
	sp.tooltip_text = "How fast enemy moves and replays play: slow, normal, fast or instant"
	var bs = _bar_button(bar, str(SettingsModel.value(profile.get("settings", {}), "battle_speed")), cycle_battle_speed)
	bs.name = "BattleSpeed"
	bs.custom_minimum_size = Vector2(44, 30)
	bs.tooltip_text = "Battle speed: 1x, 2x or 3x (animations and enemy moves)"
	var sk = _bar_button(bar, "Skip", skip)
	sk.custom_minimum_size = Vector2(58, 30)
	sk.disabled = not can_skip()
	sk.tooltip_text = "Play the enemy's moves (or the rest of a replay) at once"
	var fx = _bar_button(bar, "FX: " + effects_level(), cycle_effects)
	fx.custom_minimum_size = Vector2(96, 30)
	fx.tooltip_text = "Animations: full, reduced or off"
	var so = _bar_button(bar, "Sound" if sound_on() else "Muted", toggle_sound)
	so.custom_minimum_size = Vector2(72, 30)
	so.tooltip_text = "Sound effects and music on or off"

# ---------- match history ----------
func show_history():
	menus.battles_tab = "history"
	menus.show_battles()

# What kind of battle this is, for the history.
# Back to Battles > Tournament (after a tournament battle); bot matches carry on from there.
func show_tournament():
	menus.battles_tab = "tournament"
	menus.show_battles()
	var tt = menus.tournament()
	if tt.t != null and not tt.t.is_over() and not tt.t.waiting_for_you():
		tt.run()

func _match_kind():
	if run != null:
		return "adventure"
	if game.sandbox:
		return "sandbox"
	if not ai_enabled:
		return "hotseat"
	if encounter_id != "":
		return "set"
	return str(battle_config.get("source", "custom"))

func _side_entry(cfg, side_name, fallback):
	var deck_id = str(cfg.get("deck", ""))
	var cards = cfg.get("cards", []) if typeof(cfg.get("cards")) == TYPE_ARRAY else (db.deck_list(deck_id) if db.decks.has(deck_id) else [])
	var champs = []
	for c in cards:
		var base = CardDB.base_of(c)
		if db.cards.get(base, {}).get("champion", false) and not champs.has(base) and champs.size() < 2:
			champs.append(base)
	var deck_name = str(db.decks[deck_id].get("name", deck_id)) if db.decks.has(deck_id) else ""
	return {"name": side_name if side_name != "" else (deck_name if deck_name != "" else fallback), "deck": deck_id, "deck_name": deck_name, "champions": champs}

# Quests and achievements count every battle against the AI (cards played, spells cast, level-ups...).
func _record_battle_goals():
	if goals == null or watching:
		return
	var champ = run.state.get("champion_id", "") if run != null else ""
	var adv = run.state.get("adventure", "") if run != null else ""
	var mode = run.state.get("mode_id", "") if run != null else ""
	goals.record_battle(game.players[ME]["counters"], game.winner == ME, champ, adv, mode, local_now())

func _record_match():
	if history == null:
		return
	var cfg = run.encounter_config() if run != null else battle_config
	var kind = _match_kind()
	var names = ["", ""]
	if run != null and db.champions.has(run.state.get("champion", "")):
		names[0] = str(db.champions[run.state["champion"]].get("name", ""))
		names[1] = battle_name
	var entry = {"time": int(Time.get_unix_time_from_system()), "kind": kind, "name": battle_name,
		"sides": [_side_entry(cfg.get("player", {}), names[0], "Player 1"), _side_entry(cfg.get("enemy", {}), names[1], "Player 2")],
		"you": -1 if kind == "hotseat" else 0, "winner": game.winner, "rounds": game.round_num, "seed": seed_used,
		"config": cfg.duplicate(true), "actions": game.history.duplicate(true)}
	entry["config"].erase("tutorial")
	entry["config"].erase("auto_keep")
	history.add(entry)

# Plays a recorded battle back from its seed, one action at a time at the playback speed.
func watch_match(m):
	var cfg = m.get("config", {}).duplicate(true)
	if typeof(cfg.get("player")) != TYPE_DICTIONARY or typeof(cfg.get("enemy")) != TYPE_DICTIONARY:
		message = "That battle can't be played back."
		show_history()
		return false
	cfg["hotseat"] = true
	cfg["name"] = "Replay: " + str(m.get("name", "Battle"))
	start_config(cfg, int(m.get("seed", 1)))
	watching = true
	recorded = true
	ME = 0
	FOE = 1
	replay_queue = m.get("actions", []).duplicate(true)
	message = ""
	_refresh()
	if is_inside_tree() and not replay_queue.is_empty():
		get_tree().create_timer(max(0.05, playback_delay())).timeout.connect(replay_step)
	return true

# ---------- undo, redo and auto pass ----------
var redo_stack = []    # your undone moves, newest last
var undo_mark = {}     # the state just before your last move (UndoGuard.mark), for Take back in adventures

# Undo works in free battles (Battles, Play local, sandbox, studio playtests), and in adventures when the
# "Full undo in adventures" setting is on. It rebuilds the battle from its seed and replays every move but your last.
# Otherwise adventures offer Take back (setting "take_back", on by default): one step, only while the move revealed
# nothing and the enemy has not answered it (src/ui/undo_guard.gd).
func undo_allowed():
	if game == null or screen != "combat" or not replay_queue.is_empty() or watching:
		return false
	if run != null and not profile.get("settings", {}).get("undo_in_runs", false):
		return take_back_on() and UndoGuard.safe_index(game, undo_mark, ME) >= 0
	return _last_own_action() >= 0

# True when this battle uses the one-step Take back instead of full undo.
func take_back_mode():
	return run != null and not profile.get("settings", {}).get("undo_in_runs", false)

func take_back_on():
	return SettingsModel.value(profile.get("settings", {}), "take_back")

func _is_own(action):
	if action.get("type", "") == "sandbox" or not ai_enabled:
		return true
	return int(action.get("player", -1)) == ME

func _last_own_action():
	for i in range(game.history.size() - 1, -1, -1):
		if _is_own(game.history[i]):
			return i
	return -1

func undo():
	if not undo_allowed():
		return
	var hist = game.history.duplicate(true)
	var i = UndoGuard.safe_index(game, undo_mark, ME) if take_back_mode() else _last_own_action()
	redo_stack.append(hist[i])
	_rebuild(hist.slice(0, i))
	undo_mark = {}   # one step: the move before this one stays played
	message = "Move taken back." if take_back_mode() else "Move undone."
	_advance()

func redo():
	if redo_stack.is_empty() or game == null:
		return
	var action = redo_stack.pop_back()
	undo_mark = UndoGuard.mark(game, ME)
	if game.apply(action):
		message = ""
		_reset_selection()
	else:
		redo_stack = []
		message = "That move can't be redone now."
	_advance()

# Plays the battle again from its seed up to the given moves.
func _rebuild(actions):
	_reset_animation_memory()
	var cfg = run.encounter_config() if run != null else battle_config
	var seed_value = int(run.state["combat"]["seed"]) if run != null else seed_used
	game = Combat.new(db, seed_value)
	game.setup(cfg)
	for a in actions:
		if not game.apply(a):
			push_warning("Undo could not replay a move.")
			break
	ai_token += 1
	ai_busy = false
	_reset_selection()

func auto_pass_on():
	return SettingsModel.value(profile.get("settings", {}), "auto_pass")

func set_auto_pass(on):
	profile["settings"]["auto_pass"] = on
	save_profile()
	_advance()

# Auto pass skips your move only when nothing in hand can be played and no unit can attack.
# Choosing blockers is always left to you.
func _auto_pass_due():
	if not auto_pass_on() or not ai_enabled or not replay_queue.is_empty():
		return false
	if game.phase == "over" or game.phase == "mulligan" or game.priority != ME or not game.choices.is_empty() or game.error != "":
		return false
	if game.phase == "block" and game.stack.is_empty() and game.attacking_player != ME:
		return false
	if game.can_attack(ME):
		return false
	for a in game.legal_actions(ME):
		if a["type"] == "play":
			return false
	return true

# The sound a move makes: a unit or landmark lands with a chime, a spell sparkles, attacks swoosh.
func _action_sound(action):
	match action.get("type", ""):
		"play":
			var p = int(action.get("player", 0))
			var i = int(action.get("index", -1))
			if game != null and i >= 0 and i < game.players[p]["hand"].size():
				var t = game.card(game.players[p]["hand"][i]).get("type", "unit")
				if t == "spell":
					return Sound.spell_sound(game.card(game.players[p]["hand"][i]).get("speed", ""))
				return "play" if t == "equipment" else "summon"
		"attack":
			return "attack"
		"block":
			return "block" if not action.get("blocks", {}).is_empty() else ""
		"mulligan":
			return "draw"
		"choose":
			return "click"
	return ""

func _apply_with_sound(action):
	var name = _action_sound(action)
	var ok = game.apply(action)
	if ok and name != "" and sound != null:
		sound.play(name)
	return ok

# Sounds for what the last moves changed: Nexus damage, hurt units, deaths, level-ups and the result.
func _sounds_from_changes():
	if sound == null or game == null:
		return
	for p in range(2):
		if last_nexus[p] >= 0 and game.players[p]["nexus"] < last_nexus[p]:
			sound.play("nexus")
			break
	var alive = {}
	var hurt = false
	for p in range(2):
		for u in game.players[p]["board"]:
			alive[u["uid"]] = true
			if last_health.has(u["uid"]) and game.health_of(u) < last_health[u["uid"]]:
				hurt = true
	if hurt:
		sound.play("hit")
	for uid in last_health:
		if not alive.has(uid):
			sound.play("death")
			break
	if log_seen < 0 or log_seen > game.log_lines.size():
		log_seen = game.log_lines.size()
		over_sounded = game.phase == "over"
	for i in range(log_seen, game.log_lines.size()):
		if str(game.log_lines[i]).begins_with("Level up"):
			sound.play("level_up")
			break
	log_seen = game.log_lines.size()
	if game.phase == "over" and not over_sounded:
		over_sounded = true
		# with music loaded, the victory and defeat stingers are the sound of the result
		if music_lib == null or not music_lib.has_music():
			sound.play("victory" if game.winner == ME else "defeat")

func _do(action):
	if watching:
		return
	redo_stack = []
	undo_mark = UndoGuard.mark(game, ME)
	play_origin = {}
	if action.get("type", "") == "play" and int(action.get("player", -1)) == ME:
		var hi = int(action.get("index", -1))
		if hi >= 0 and hi < hand_widgets.size() and is_instance_valid(hand_widgets[hi]) and hi < game.players[ME]["hand"].size():
			play_origin = {"card": game.players[ME]["hand"][hi], "rect": hand_widgets[hi].get_global_rect()}
	if _apply_with_sound(action):
		message = ""
		_reset_selection()
	else:
		message = "That action is not legal right now."
		selected_hand = -1
		picked_targets = []
	_advance()

# A sound effect from a screen (adventure stops, rewards, the shop).
func sfx(name):
	if sound != null:
		sound.play(name)

# ---------- music ----------
# Screens ask for music whenever they redraw; the check runs once at the end of the frame, after the screen has
# set ui.screen and the run status. The same moment (key) never restarts its track.
func _queue_music():
	if _music_queued or not is_inside_tree():
		return
	_music_queued = true
	call_deferred("update_music")

func update_music():
	_music_queued = false
	if music == null or music_lib == null:
		return
	var req = music_request()
	if req["key"] == music.current_key or (not music.pending.is_empty() and music.pending["key"] == req["key"]):
		return
	music.request(req["key"], music_lib.track_for(req["ctx"]), req["wait"])

# ---------- painted backgrounds ----------
# Like music: screens ask on every redraw and the choice is made at the end of the frame.
func _queue_backdrop():
	if _backdrop_queued or not is_inside_tree():
		return
	_backdrop_queued = true
	call_deferred("update_backdrop")

func update_backdrop():
	_backdrop_queued = false
	if backdrop == null or backgrounds == null:
		return
	backdrop.animate = is_inside_tree() and effects_level() != "off"
	var on = profile == null or profile.get("settings", {}).get("backgrounds", true)
	backdrop.show_picture(backgrounds.pick(backdrop_context()).get("path", "") if on else "")

# What the background should suit now (Backgrounds.candidates ctx).
func backdrop_context() -> Dictionary:
	var adv = run.adventure() if run != null else {}
	if screen == "combat" and game != null:
		return {"screen": "battle", "adventure": adv, "region": _battle_region(), "seed": battle_serial}
	if screen == "adventure" and run != null:
		return {"screen": "map", "adventure": adv}
	return {"screen": "menu"}

# The enemy champion's region (else your champion's), for battles outside adventures.
func _battle_region() -> String:
	for side in [FOE, ME]:
		var p = game.players[side]
		for zone in ["board", "hand", "deck"]:
			for c in p.get(zone, []):
				var id = str(c.get("card", "")) if c is Dictionary else str(c)
				var data = db.cards.get(CardDB.base_of(id), {})
				if data.get("champion", false) and str(data.get("region", "")) != "":
					return str(data["region"])
	return ""

# What should play now: {key, ctx (for MusicLibrary.track_for), wait (true: let a stinger finish first)}.
func music_request() -> Dictionary:
	var adv = run.adventure() if run != null else {}
	var aid = str(adv.get("id", run.state.get("adventure", "") if run != null else ""))
	if screen == "combat" and game != null:
		if game.phase == "over":
			var slot = "victory" if game.winner == ME else "defeat"
			return {"key": "%s:%d" % [slot, battle_serial], "ctx": {"slot": slot, "adventure": adv}, "wait": false}
		var ctx = {"slot": "battle", "adventure": adv}
		if run != null and run.state.get("status", "") == "combat":
			var node = run.current_node()
			ctx["node"] = node
			ctx["slot"] = MusicLibrary.battle_slot(adv, node)
		else:
			ctx["encounter"] = battle_config
		if str(adv.get("region", "")) == "":
			ctx["region"] = _battle_region()   # region music outside adventures (MusicLibrary.track_for)
		return {"key": "battle:%d" % battle_serial, "ctx": ctx, "wait": false}
	if screen == "adventure" and run != null:
		var status = run.state.get("status", "map")
		match status:
			"shop", "healer":
				return {"key": "%s:%s" % [status, aid], "ctx": {"slot": status, "adventure": adv}, "wait": true}
			"won", "lost":
				var slot = "victory" if status == "won" else "defeat"
				return {"key": "%s:%d" % [slot, battle_serial], "ctx": {"slot": slot, "adventure": adv}, "wait": true}
		return {"key": "map:" + aid, "ctx": {"slot": "map", "adventure": adv}, "wait": true}
	return {"key": "menu", "ctx": {"slot": "menu"}, "wait": true}

# ---------- widgets ----------
func _clear_screen():
	set_mood("screen")
	_queue_music()
	_queue_backdrop()
	screen_root.modulate.a = 1.0
	for child in screen_root.get_children():
		child.hide()
		child.queue_free()
	_fade_in.call_deferred()

# A new screen fades in over a fifth of a second. Battle refreshes (same screen) and Reduce motion do not fade.
var _faded_screen = ""
func _fade_in():
	if screen == _faded_screen:
		return
	_faded_screen = screen
	if not is_inside_tree() or UITheme.reduced_motion or effects_level() == "off":
		return
	screen_root.modulate.a = 0.0
	var t = create_tween()
	t.tween_property(screen_root, "modulate:a", 1.0, 0.2 / max(0.25, BattleFx.speed)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

func _add_label(parent, text, font_size = 15, color = TEXT_COLOR):
	var l = Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", UITheme.fs(font_size))
	l.add_theme_color_override("font_color", color)
	# Short labels beside other controls would otherwise collapse to one letter per line.
	if (parent is HBoxContainer or parent is HFlowContainer or parent is GridContainer) and text.length() < 48 and not text.contains("\n"):
		l.autowrap_mode = TextServer.AUTOWRAP_OFF
	parent.add_child(l)
	return l

func _add_button(parent, text, callback):
	var b = Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(130, 38)
	# Engraved caps suit short labels; sentences and multi-line buttons read better in the body face.
	if text.length() > 26 or text.contains("\n"):
		b.add_theme_font_override("font", ThemeDB.fallback_font)
		b.add_theme_font_size_override("font_size", UITheme.fs(14))
	b.pressed.connect(callback)
	b.pressed.connect(_click)
	parent.add_child(b)
	return b

func _click():
	if sound != null:
		sound.play("click")

func _add_strip(parent, height):
	var scroll = ScrollContainer.new()
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size.y = height + 12
	parent.add_child(scroll)
	var row = HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	row.custom_minimum_size.y = height
	scroll.add_child(row)
	return row

func _add_card(parent, text, kind, mark, height, callback, detail):
	var b = Button.new()
	b.text = text
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.custom_minimum_size = Vector2(CARD_WIDTH, height)
	b.add_theme_font_size_override("font_size", 13)
	CardView.style(b, kind, mark)
	b.pressed.connect(callback)
	b.mouse_entered.connect(_on_inspect.bind(detail))
	parent.add_child(b)
	return b

# ---------- combat screen ----------
var last_health = {}    # uid -> health at the previous render, for damage numbers
var last_nexus = [-1, -1]
var seen_units = {}
var unit_widgets = {}   # uid -> CardWidget on the board now
var nexus_widgets = [null, null]
var board_rows = [null, null]   # each side's back row (units not in the fight)
var lane_rows = [null, null]    # each side's attack lane, meeting at the centre line
var unit_drag = {}      # a board unit being dragged into or out of the lane: {uid, side, w, at, grab, dragging}
var fx_before = {}      # BattleFx.snapshot at the previous render
var result_banner = null  # the VICTORY/DEFEAT words while a battle is over (the finishing blow holds them back)
var danger_edges = null   # the red heartbeat at the screen edges while your Nexus is low (BattleJuice.Danger)
var fx_seen = 0         # how much of game.fx the last render has shown
var fx_game = null      # the battle fx_seen belongs to
var last_fx_plan = []   # the animation steps of the latest render (tests read it)
var aim = null          # AimLayer: targeting arrow and drag-to-play
var hand_widgets = []   # hand index -> CardWidget
var hand_holder = null
var target_widgets = {} # uid -> widget for every unit and landmark (arrow snapping, drops)
var play_origin = {}    # {"card", "rect"} of the card you just played, so it flies from your hand
var restored_hover = null  # a hand card lifted by _restore_hover after a rebuild
var mana_widgets = [null, null]
var deck_piles = [null, null]
var preview = {}        # CombatPreview.predict for the fight you are setting up (drawn by aim_layer.gd)

# Battle redraws: the screen that was showing becomes the returned layer (on top, takes no clicks) and a new,
# empty screen_root takes its place. Moving the old screen's contents to another parent instead made every
# node leave and re-enter the tree, which cost about a third of each redraw.
func _swap_screen_root() -> Control:
	var old = screen_root
	var fresh = MarginContainer.new()
	fresh.set_anchors_preset(Control.PRESET_FULL_RECT)
	for edge in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		fresh.add_theme_constant_override(edge, old.get_theme_constant(edge))
	add_child(fresh)
	move_child(fresh, old.get_index())   # under the old screen, in its place among the layers
	old.z_index = 30
	old.modulate.a = 1.0
	old.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
	screen_root = fresh
	return old

func _refresh():
	if screen != "combat":
		return
	# where each unit was drawn, so a unit that has just died can fade out in its old place
	var old_rects = {}
	for uid in unit_widgets:
		var w = unit_widgets[uid]
		if is_instance_valid(w) and w.is_inside_tree():
			old_rects[uid] = w.get_global_rect()
	unit_widgets = {}
	nexus_widgets = [null, null]
	hand_widgets = []
	target_widgets = {}
	# The old screen stays on top until the new one has been laid out and its animations have taken hold,
	# so nothing jumps for a frame (dead units vanishing, survivors in their new slots).
	var stale = null
	if is_inside_tree() and effects_level() != "off" and not fx_before.is_empty() and is_same(fx_game, game):
		stale = _swap_screen_root()
	preview = {} if watching else CombatPreview.predict(game, ME, attack_group, blocks)
	_keep_fight_lane()
	_clear_screen()
	if stale != null:
		screen_root.modulate.a = 0.0   # the new screen shows when the old one goes
	set_mood("battle")
	var layout = VBoxContainer.new()
	layout.add_theme_constant_override("separation", 4)
	screen_root.add_child(layout)
	_top_bar(layout)
	var cols = HBoxContainer.new()
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_theme_constant_override("separation", 10)
	layout.add_child(cols)
	if game.sandbox and show_tools:
		_tools_drawer(cols)
	var left = VBoxContainer.new()
	left.custom_minimum_size.x = LEFT_W
	cols.add_child(left)
	var table = VBoxContainer.new()
	table.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	table.add_theme_constant_override("separation", 4)
	cols.add_child(table)
	var right = VBoxContainer.new()
	right.custom_minimum_size.x = RIGHT_W
	right.add_theme_constant_override("separation", 6)
	cols.add_child(right)
	_build_left(left)
	_build_table(table)
	_build_right(right)
	_build_overlays()
	if tutorial != null:
		_tutorial_panel()
	_sounds_from_changes()
	_plan_fx(old_rects, stale)
	_remember_state()
	if not intro.is_empty():
		if is_inside_tree() and effects_level() == "full":
			_show_intro(intro)
		intro = {}
	render_count += 1

# Width inside the screen margins: 1252 on the 1280-wide layout, more on wide phones (TouchInput.layout_size).
func _content_w():
	var w = size.x if is_inside_tree() and size.x >= 1280 else 1280.0
	return w - edge_margins[0] - edge_margins[2]

func _table_w():
	return _content_w() - LEFT_W - RIGHT_W - 20 - ((TOOLS_W + 10) if game != null and game.sandbox and show_tools else 0)

func _bar_button(parent, text, callback):
	var b = _add_button(parent, text, callback)
	var f = UITheme.display(700, 2)
	if f != null:
		b.add_theme_font_override("font", f)
	b.add_theme_font_size_override("font_size", 12)
	b.custom_minimum_size = Vector2(96, 30)
	return b

func _top_bar(box):
	var bar = HBoxContainer.new()
	bar.add_theme_constant_override("separation", 8)
	box.add_child(bar)
	_bar_button(bar, "Save & quit" if run != null else "Menu", show_menu)
	if run == null and game.phase != "over" and not watching:
		_bar_button(bar, "Restart", start_config.bind(battle_config))
	if not watching and (not take_back_mode() or take_back_on()):
		var ub = _bar_button(bar, "Take back" if take_back_mode() else "Undo", undo)
		ub.disabled = not undo_allowed()
		ub.tooltip_text = ("Take back your last move: one step, before the enemy answers it and while it revealed nothing (no draws or random results)"
			if take_back_mode() else "Take back your last move")
		var rb = _bar_button(bar, "Redo", redo)
		rb.disabled = redo_stack.is_empty()
		rb.tooltip_text = "Play the move you took back again"
	var log_btn = _bar_button(bar, "Hide log" if show_log else "Log", _on_toggle_log)
	log_btn.tooltip_text = "Show the battle log"
	_playback_buttons(bar)
	if game.sandbox:
		UITheme.primary(_bar_button(bar, "Close tools" if show_tools else "Tools", _on_toggle_tools))
		_bar_button(bar, "Hide state" if show_state else "State", _on_toggle_state).tooltip_text = "Inspect the game state and the effect queue"
	# The title, chips and seed sit in a clipped box: however many chips there are, the bar can never push the
	# screen wider than the window (on a 1280-wide screen an enemy effect chip pushed the right column off it).
	var rest_box = Control.new()
	rest_box.name = "BarRest"
	rest_box.clip_contents = true
	rest_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rest_box.custom_minimum_size.y = 30
	bar.add_child(rest_box)
	var rest = HBoxContainer.new()
	rest.add_theme_constant_override("separation", 8)
	rest.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rest_box.add_child(rest)
	var title = _add_label(rest, battle_name.to_upper(), 13)
	UITheme.heading(title, 13, UITheme.DIM, 4, 600)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.clip_text = true
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_effect_chip(rest)
	_din_chip(rest)
	_gambit_chip(rest)
	_season_chip(rest)
	_song_chip(rest)
	var seed_label = _add_label(rest, "Seed %d  -  step %d" % [seed_used, game.history.size()], 11, UITheme.FAINT)
	seed_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	seed_label.custom_minimum_size.x = 130
	seed_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

# Din (Wenna): once the Wyrm has stirred, the shared meter shows in the top bar; red when one more card could wake it.
func _din_chip(bar) -> Variant:
	if game == null or game.din < 0:
		return null
	var chip = Button.new()
	chip.text = "DIN %d / %d" % [game.din, game.DIN_WAKE]
	chip.focus_mode = Control.FOCUS_NONE
	UITheme.chip(chip, false)
	chip.add_theme_color_override("font_color", Color(1.0, 0.45, 0.4) if game.din >= game.DIN_WAKE - 6 else Color(0.6, 0.85, 1.0))
	var text = "Din\nEvery card played adds its cost to the Din (Hushed cards add none, Clamour adds more). When it reaches %d the Wyrm wakes: 6 damage to the Nexus of whoever played the card, and their two strongest units are Stunned." % game.DIN_WAKE
	chip.tooltip_text = text
	chip.mouse_entered.connect(_on_inspect.bind(text))
	chip.pressed.connect(_on_inspect.bind(text))
	chip.name = "DinChip"
	bar.add_child(chip)
	return chip

# Seasons (Almer): the Wheel's current season, once it has started.
func _season_chip(bar) -> Variant:
	if game == null or game.season < 0:
		return null
	var chip = Button.new()
	chip.text = game.SEASONS[game.season].to_upper()
	chip.focus_mode = Control.FOCUS_NONE
	UITheme.chip(chip, false)
	chip.add_theme_color_override("font_color", [Color(0.6, 1.0, 0.6), Color(1.0, 0.85, 0.4), Color(1.0, 0.6, 0.3), Color(0.7, 0.9, 1.0)][game.season])
	chip.tooltip_text = "The Wheel of seasons turns one step at each Round Start: Spring, Summer, Autumn, Winter."
	chip.name = "SeasonChip"
	bar.add_child(chip)
	return chip

# Cadence (Kesh): last round's song, so you can see which card type is On the Beat next.
func _song_chip(bar) -> Variant:
	if game == null or not _deck_has_cadence():   # any deck lands a beat by chance: only Cadence decks show it
		return null
	var last = game.players[ME].get("song_last", [])
	var i = game.players[ME].get("song", []).size()
	if i >= last.size():
		return null
	var chip = Button.new()
	chip.text = "NEXT BEAT: " + str(last[i]).to_upper()
	chip.focus_mode = Control.FOCUS_NONE
	UITheme.chip(chip, false)
	chip.add_theme_color_override("font_color", Color(1.0, 0.55, 0.45))
	chip.tooltip_text = "Cadence: a card of this type is On the Beat (it matches the card you played in this place last round)."
	chip.name = "SongChip"
	bar.add_child(chip)
	return chip

func _deck_has_cadence():
	var ids = game.players[ME]["hand"] + game.players[ME]["deck"]
	for u in game.players[ME]["board"]:
		ids.append(u.get("card", ""))
	for id in ids:
		if game.db.cards.has(id) and str(game.card(id).get("text", "")).contains("On the Beat"):
			return true
	return false

# Your own secret Gambit calls this round (the enemy's stay hidden).
func _gambit_chip(bar) -> Variant:
	if game == null or game.players[ME].get("gambits", []).is_empty():
		return null
	var names = []
	for gb in game.players[ME]["gambits"]:
		names.append(str(game.card(gb["call"])["name"]).replace("Call: ", ""))
	var chip = Button.new()
	chip.text = "GAMBIT: " + ", ".join(PackedStringArray(names)).to_upper()
	chip.focus_mode = Control.FOCUS_NONE
	UITheme.chip(chip, false)
	chip.add_theme_color_override("font_color", UITheme.GOLD)
	chip.tooltip_text = "Your secret calls. Each one that comes true pays at Round End."
	chip.name = "GambitChip"
	bar.add_child(chip)
	return chip

# The enemy effect of this adventure stop, as a chip in the top bar; hover shows what it does.
func _effect_chip(bar) -> Variant:
	var src = db.ability_source(battle_effect) if battle_effect != "" else null
	if src == null:
		return null
	var chip = Button.new()
	chip.text = "ENEMY EFFECT: " + str(src["name"]).to_upper()
	chip.focus_mode = Control.FOCUS_NONE
	UITheme.chip(chip, false)
	chip.add_theme_color_override("font_color", Color(0.82, 0.6, 1.0))
	var text = "%s\n%s" % [src["name"], str(src["text"])]
	chip.tooltip_text = text
	chip.mouse_entered.connect(_on_inspect.bind(text))
	chip.pressed.connect(_on_inspect.bind(text))
	chip.name = "EffectChip"
	bar.add_child(chip)
	return chip

func _build_left(box):
	# the enemy's Nexus sits just above the centre line and yours just below it; your deck at the bottom
	box.add_theme_constant_override("separation", 0)
	_side_plate(box, FOE)
	_spacer(box, CENTRE_Y - 4 - 92 - 30)
	box.add_child(_nexus_orb(FOE))
	_spacer(box, 8)
	box.add_child(_nexus_orb(ME))
	var gap = Control.new()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(gap)
	box.add_child(ChampionTracker.new().setup(game, ME))   # your champions' level-up progress
	_spacer(box, 4)
	_deck_pile(box, ME)
	_spacer(box, 6)
	_side_plate(box, ME)

func _spacer(box, h):
	var c = Control.new()
	c.custom_minimum_size.y = max(0, h)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(c)
	return c

func _side_plate(box, side):
	var pl = game.players[side]
	var row = HBoxContainer.new()
	row.custom_minimum_size.y = 30
	row.add_theme_constant_override("separation", 6)
	box.add_child(row)
	var name = _add_label(row, "ENEMY" if side == FOE else "YOU", 13)
	UITheme.heading(name, 13, UITheme.GOLD if pl["attack_token"] else UITheme.TEXT, 3, 700)
	name.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if pl.get("passed", false) or (game.passes >= 1 and game.priority != side and game.phase == "main" and game.stack.is_empty()):
		var passed = _add_label(row, "PASSED", 10)
		UITheme.heading(passed, 10, UITheme.DIM, 2, 600)
		passed.size_flags_vertical = Control.SIZE_SHRINK_CENTER

func _nexus_orb(side):
	var pl = game.players[side]
	var orb = HudWidgets.nexus(pl["nexus"], pl["max_nexus"], side == FOE)
	if side == ME and ai_enabled:   # your Nexus style (Cosmetics); hotseat keeps the two classic colours
		var nl = cosmetics().look("nexus") if cosmetics() != null else {}
		orb.tint = Color(str(nl.get("tint", "#ffd27a")))
		orb.shape = str(nl.get("shape", "planet"))
	nexus_widgets[side] = orb
	return orb

# The table has four bands, like a card table seen from above: the enemy's back row, the enemy's attack lane,
# your attack lane and your back row, with the two lanes meeting at the centre line. Units wait in the back
# rows; attackers and blockers step into the lanes and face each other there, one column per fight.
const ENEMY_HAND_H = 30
const BACK_H = 128    # small cards wait here
const LANE_H = 160    # the wide full-art cards of the fight
const BAND_GAP = 6
const CENTRE_Y = ENEMY_HAND_H + BACK_H + BAND_GAP + LANE_H + 1   # the centre line, from the top of the table
const TABLE_H = CENTRE_Y + 1 + LANE_H + BAND_GAP + BACK_H

func _build_table(box):
	box.add_theme_constant_override("separation", 0)
	_enemy_hand(box)
	var foe_back = _board_zone(box, FOE, BACK_H, true)
	_spacer(box, BAND_GAP)
	var foe_lane = _board_zone(box, FOE, LANE_H, false)
	var line = CentreLine.new().setup(game.round_num, not combat_pairs().is_empty())
	if board_look().has("line"):
		line.tint = Color(str(board_look()["line"]))
	box.add_child(line)
	var my_lane = _board_zone(box, ME, LANE_H, false)
	_spacer(box, BAND_GAP)
	var my_back = _board_zone(box, ME, BACK_H, true)
	lane_rows = [my_lane, foe_lane] if ME == 0 else [foe_lane, my_lane]
	var pairs = combat_pairs()
	_fill_board(foe_back, FOE, pairs)
	_fill_lane(foe_lane, FOE, pairs)
	_fill_lane(my_lane, ME, pairs)
	_fill_board(my_back, ME, pairs)
	_fill_hand(box)

func _enemy_hand(box):
	var strip = Control.new()
	strip.custom_minimum_size.y = 40
	strip.clip_contents = true
	strip.mouse_filter = Control.MOUSE_FILTER_PASS
	box.add_child(strip)
	var n = game.players[FOE]["hand"].size()
	var step = 34.0
	var left = (_table_w() - (58 + step * max(0, n - 1))) / 2.0
	strip.tooltip_text = "Enemy hand: %d card(s)" % n
	for i in range(n):
		var w = CardWidget.new()
		w.custom_minimum_size = Vector2(58, 82)
		w.size = w.custom_minimum_size
		w.setup({"back": true})
		w.mouse_filter = Control.MOUSE_FILTER_IGNORE
		w.position = Vector2(left + step * i, -36)   # a little over half of each card shows below the top bar
		w.rotation_degrees = (i - (n - 1) / 2.0) * -2.0
		strip.add_child(w)

# A back row (framed, tinted for its side) or an attack lane (open, only a faint edge) holding one centred row.
func _board_zone(box, side, height, back):
	var panel = PanelContainer.new()
	var s
	var look = board_look()   # the board theme you wear (Cosmetics)
	if back:
		s = UITheme.box(Color(Color(str(look.get("back_bg", "#080d24"))), 0.45), Color(0.30, 0.38, 0.70, 0.35), 1, 14)
		if side == ME:
			s.border_color = Color(Color(str(look.get("mine", "#7387f2"))), 0.5)
		else:
			s.border_color = Color(Color(str(look.get("foe", "#b3668c"))), 0.42)
	else:
		s = StyleBoxFlat.new()
		s.bg_color = Color(Color(str(look.get("lane_bg", "#05081a"))), 0.14 if look.is_empty() else 0.22)
		s.set_corner_radius_all(10)
	s.content_margin_top = 4
	s.content_margin_bottom = 4
	panel.add_theme_stylebox_override("panel", s)
	panel.custom_minimum_size.y = height
	panel.mouse_filter = Control.MOUSE_FILTER_PASS
	box.add_child(panel)
	var row = HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 10 if back else LANE_GAP)
	panel.add_child(row)
	return row

# The right column is the dial: the enemy's deck at the top, then each side's attack-token moon and mana
# (enemy above, yours below) around the round button, which sits on the centre line. The prompt for your
# move and the secondary buttons go under it.
func _build_right(box):
	box.add_theme_constant_override("separation", 0)
	_deck_pile(box, FOE)
	_spacer(box, CENTRE_Y - 66 - 132 / 2 - 4 - 38)
	box.add_child(_mana_row(FOE))
	_spacer(box, 4)
	var p = _primary()
	var holder = CenterContainer.new()
	box.add_child(holder)
	var ring = PassRing.new()
	ring.setup(p[0], p[1] != null and game.error == "", p[2], game.round_num)
	if p[1] != null:
		ring.pressed.connect(p[1])
	holder.add_child(ring)
	_spacer(box, 4)
	box.add_child(_mana_row(ME))
	_spacer(box, 8)
	var prompt = _add_label(box, _prompt(), 13, PROMPT_COLOR)
	prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt.custom_minimum_size.x = RIGHT_W
	prompt_label = prompt
	var stack_text = _stack_line()
	if stack_text.strip_edges() != "":
		var st = _add_label(box, stack_text, 11, Color(0.75, 0.65, 1.0))
		st.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		st.custom_minimum_size.x = RIGHT_W
	_spacer(box, 6)
	var controls = VBoxContainer.new()
	controls.alignment = BoxContainer.ALIGNMENT_CENTER
	controls.add_theme_constant_override("separation", 6)
	box.add_child(controls)
	_build_controls(controls)
	if ai_enabled and game.phase != "over":
		var ap = CheckButton.new()
		ap.text = "AUTO PASS"
		ap.button_pressed = auto_pass_on()
		ap.focus_mode = Control.FOCUS_NONE
		ap.tooltip_text = "Pass for me when I can't play a card or attack"
		var apf = UITheme.display(700, 2)
		if apf != null:
			ap.add_theme_font_override("font", apf)
		ap.add_theme_font_size_override("font_size", 12)
		ap.add_theme_color_override("font_color", UITheme.GOLD if auto_pass_on() else UITheme.DIM)
		ap.toggled.connect(set_auto_pass)
		var apc = CenterContainer.new()
		apc.add_child(ap)
		controls.add_child(apc)

var prompt_label = null
var token_widgets = [null, null]   # each side's attack-token moon beside its mana

# One side's attack-token moon and its mana (count, gem pips, spell-mana orbs).
func _mana_row(side):
	var pl = game.players[side]
	var row = HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 4)
	row.custom_minimum_size.y = 38
	var tok = HudWidgets.token(pl["attack_token"], side == FOE)
	token_widgets[side] = tok
	var mw = HudWidgets.mana(pl["mana"], pl["gems"], pl["spell_mana"])
	mana_widgets[side] = mw
	mw.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(tok)
	row.add_child(mw)
	return row

func _deck_pile(box, side):
	var pl = game.players[side]
	var row = HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	box.add_child(row)
	var pile = Control.new()
	pile.custom_minimum_size = Vector2(50, 66)
	row.add_child(pile)
	deck_piles[side] = pile
	for i in range(min(3, pl["deck"].size())):
		var w = CardWidget.new()
		w.custom_minimum_size = Vector2(44, 60)
		w.size = w.custom_minimum_size
		w.setup({"back": true})
		w.mouse_filter = Control.MOUSE_FILTER_IGNORE
		w.position = Vector2(i * 2, 4 - i * 2)
		pile.add_child(w)
	var col = VBoxContainer.new()
	col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	col.add_theme_constant_override("separation", -4)
	row.add_child(col)
	var count = _add_label(col, str(pl["deck"].size()), 28)
	UITheme.heading(count, 28, Color.WHITE, 0, 800)
	var facts = _add_label(col, "deck  -  hand %d" % pl["hand"].size(), 11, UITheme.DIM)
	facts.autowrap_mode = TextServer.AUTOWRAP_OFF
	row.tooltip_text = "%s deck: %d card(s). Hand: %d." % ["Enemy" if side == FOE else "Your", pl["deck"].size(), pl["hand"].size()]

func _build_overlays():
	result_banner = null
	_danger_edges()
	var overlay = Control.new()
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen_root.add_child(overlay)
	aim = AimLayer.new()
	aim.host = self
	screen_root.add_child(aim)
	if _my_choice():
		_choice_panel(overlay)
	inspect_panel = Control.new()
	inspect_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inspect_panel.visible = false
	inspect_panel.z_index = 20
	overlay.add_child(inspect_panel)
	inspect_label = null
	if show_log:
		var logs = PanelContainer.new()
		logs.position = Vector2(_content_w() - 380, 44)
		logs.size = Vector2(380, 560)
		overlay.add_child(logs)
		var lv = VBoxContainer.new()
		logs.add_child(lv)
		var h = _add_label(lv, "BATTLE LOG", 13)
		UITheme.caption(h)
		var log_scroll = ScrollContainer.new()
		log_scroll.custom_minimum_size = Vector2(348, 500)
		log_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		lv.add_child(log_scroll)
		var log_label = _add_label(log_scroll, _log_text(), 12)
		log_label.custom_minimum_size.x = 336
	if game.sandbox and show_state:
		var sp = PanelContainer.new()
		sp.position = Vector2(_content_w() - RIGHT_W - 10 - _table_w(), 44)
		sp.size = Vector2(560, 600)
		overlay.add_child(sp)
		var sv = VBoxContainer.new()
		sp.add_child(sv)
		UITheme.caption(_add_label(sv, "GAME STATE AND EFFECT QUEUE", 13))
		var ss = ScrollContainer.new()
		ss.custom_minimum_size = Vector2(528, 540)
		sv.add_child(ss)
		var st = _add_label(ss, state_text(), 12)
		st.custom_minimum_size.x = 510
	if game.phase == "over":
		var banner = _add_label(overlay, "VICTORY" if game.winner == ME else ("DRAW" if game.winner == 2 else "DEFEAT"), 72)
		UITheme.heading(banner, 72, UITheme.GOLD_BRIGHT if game.winner == ME else Color(0.85, 0.55, 0.55), 14, 900)
		banner.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
		banner.add_theme_constant_override("outline_size", 10)
		banner.add_theme_color_override("font_shadow_color", Color(UITheme.GOLD, 0.35) if game.winner == ME else Color(0, 0, 0, 0.5))
		banner.add_theme_constant_override("shadow_outline_size", 24)
		banner.position = Vector2(_content_w() - RIGHT_W - 10 - _table_w(), 300)
		banner.size = Vector2(_table_w(), 100)
		banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
		banner.pivot_offset = banner.size / 2
		if effects_level() != "off":
			banner.scale = Vector2(0.8, 0.8) if effects_level() == "full" else Vector2.ONE
			banner.modulate.a = 0.0
			var t = banner.create_tween().set_parallel(true)
			t.tween_property(banner, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			t.tween_property(banner, "modulate:a", 1.0, 0.3)
			banner.set_meta("tween", t)   # the finishing blow (battle_juice.gd) holds it back until it has played
		result_banner = banner

# Your Nexus is low: the screen edges glow red, beating like a heart (still with reduced effects; none when off).
func _danger_edges():
	danger_edges = null
	if game == null or game.phase == "over" or effects_level() == "off":
		return
	var me = game.players[ME]
	var d = BattleJuice.danger(int(me["nexus"]), int(me.get("max_nexus", me["nexus"])))
	if d <= 0.0:
		return
	var v = BattleJuice.Danger.new()
	v.name = "DangerEdges"
	v.strength = d
	v.beat = effects_level() == "full" and is_inside_tree()
	v.z_index = 12
	v.position = Vector2(-edge_margins[0], -edge_margins[1])
	v.size = Vector2(_content_w() + edge_margins[0] + edge_margins[2], max(800.0, size.y))
	screen_root.add_child(v)
	v.start()
	danger_edges = v

# Foresee and Conjure ask the player to pick a card; the battle waits until they do.
func _my_choice():
	return game != null and not game.choices.is_empty() and game.choices[0]["player"] == ME and game.phase != "over"

func _choice_panel(overlay):
	var ch = game.choices[0]
	var shade = ColorRect.new()
	shade.color = Color(0, 0, 0, 0.55)
	shade.position = Vector2(-edge_margins[0], -edge_margins[1])
	shade.size = Vector2(_content_w() + edge_margins[0] + edge_margins[2], max(800.0, size.y))
	overlay.add_child(shade)
	var panel = PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UITheme.glow_box(Color(0.03, 0.05, 0.15, 0.97), UITheme.GOLD, Color(0, 0, 0, 0.7), 2, 12, 18))
	overlay.add_child(panel)
	var v = VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	panel.add_child(v)
	var titles = {"top": "FORESEE", "create": "CONJURE", "path": "LEVEL UP: CHOOSE A PATH", "gambit": "GAMBIT"}
	var hints = {"top": "Choose the card to put on top of your deck.", "create": "Choose a card to create in your hand.",
		"gambit": "Secretly call what the enemy does before Round End. If you are right, the Gambit pays.",
		"path": "Your champion is ready to level up. Choose the form it becomes."}
	var title = _add_label(v, titles.get(ch["kind"], "CHOOSE"), 24)
	UITheme.heading(title, 24)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var hint = _add_label(v, hints.get(ch["kind"], "Choose one."), 14, UITheme.DIM)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var row = HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(row)
	var card_size = Vector2(150, 210)
	for i in range(ch["options"].size()):
		var col = VBoxContainer.new()
		col.add_theme_constant_override("separation", 6)
		row.add_child(col)
		var holder = Control.new()
		holder.custom_minimum_size = card_size
		col.add_child(holder)
		var id = ch["options"][i]
		_card_widget(holder, _card_info(id), "playable", card_size, false, _on_choose.bind(i), CardView.details(game, ME, id))
		if ch["kind"] == "path":
			var label = _add_label(col, _path_label(ch, i), 14, UITheme.GOLD)
			label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			label.custom_minimum_size.x = card_size.x
			label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var w = 60 + ch["options"].size() * (card_size.x + 16)
	panel.position = Vector2((_content_w() - w) / 2.0, 170)
	panel.custom_minimum_size = Vector2(w, 0)

# The name of a level-up path offered in a choice (from the champion card's level_paths).
func _path_label(ch, i):
	var pid = ch["paths"][i]
	var u = game.find_unit(ch.get("uid", -1))
	if u != null:
		for path in game.card(u["card"]).get("level_paths", []):
			if str(path["id"]) == pid:
				return CardView.path_name(path)
	return CardView.path_name({"id": pid})

func _on_choose(i):
	_do({"type": "choose", "player": ME, "index": i})

var tool_side = 0
var tool_card = ""

func _on_toggle_tools():
	show_tools = not show_tools
	_refresh()

func _on_toggle_state():
	show_state = not show_state
	_refresh()

func _tools_drawer(cols):
	var panel = PanelContainer.new()
	panel.custom_minimum_size.x = TOOLS_W
	cols.add_child(panel)
	var v = VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	panel.add_child(v)
	UITheme.caption(_add_label(v, "SANDBOX TOOLS", 13))
	var sides = HBoxContainer.new()
	v.add_child(sides)
	for side in [0, 1]:
		UITheme.chip(_add_button(sides, "Bottom side" if side == ME else "Top side", func(): tool_side = side; _refresh()), tool_side == side)
	if tool_card == "" or not db.cards.has(tool_card):
		tool_card = db.content_card_ids()[0]
	var pick = OptionButton.new()
	pick.fit_to_longest_item = false
	pick.add_theme_font_override("font", ThemeDB.fallback_font)
	var ids = db.content_card_ids()
	ids.sort_custom(func(a, b): return db.cards[a]["name"] < db.cards[b]["name"])
	for i in range(ids.size()):
		pick.add_item("%s  (%d)" % [db.cards[ids[i]]["name"], db.cards[ids[i]]["cost"]])
		pick.set_item_metadata(i, ids[i])
	pick.select(max(0, ids.find(tool_card)))
	pick.item_selected.connect(func(i): tool_card = pick.get_item_metadata(i))
	v.add_child(pick)
	var r1 = HBoxContainer.new()
	v.add_child(r1)
	_bar_button(r1, "To hand", func(): sandbox_do("add_hand", tool_side, {"card": tool_card}))
	_bar_button(r1, "To board", func(): sandbox_do("summon", tool_side, {"card": tool_card}))
	var r2 = HBoxContainer.new()
	v.add_child(r2)
	var nexus = SpinBox.new()
	nexus.min_value = 1
	nexus.max_value = 999
	nexus.value = game.players[tool_side]["nexus"]
	r2.add_child(nexus)
	_bar_button(r2, "Set Nexus", func(): sandbox_do("set_nexus", tool_side, {"value": int(nexus.value)}))
	var r3 = HBoxContainer.new()
	v.add_child(r3)
	var mana = SpinBox.new()
	mana.max_value = 10
	mana.value = game.players[tool_side]["gems"]
	r3.add_child(mana)
	_bar_button(r3, "Set mana", func(): sandbox_do("set_mana", tool_side, {"value": int(mana.value), "spell": 3}))
	var r4 = HFlowContainer.new()
	v.add_child(r4)
	_bar_button(r4, "Level up", func(): sandbox_do("level_up", tool_side))
	_bar_button(r4, "End round", func(): sandbox_do("end_round", tool_side))
	_bar_button(r4, "Clear board", func(): sandbox_do("clear_board", tool_side))
	var ai_box = CheckBox.new()
	ai_box.text = "AI plays the other side"
	ai_box.button_pressed = ai_enabled
	ai_box.toggled.connect(func(on):
		ai_enabled = on
		battle_config["hotseat"] = not on
		if on:
			ME = 0
			FOE = 1
			_reset_animation_memory()
		_advance())
	v.add_child(ai_box)
	var r5 = HBoxContainer.new()
	v.add_child(r5)
	_bar_button(r5, "Reset", sandbox_reset).tooltip_text = "Start this battle again with the same seed"
	_bar_button(r5, "Replay", sandbox_replay).tooltip_text = "Start again and play back every action so far"
	if show_tools and sandbox_ui != null:
		_bar_button(r5, "Setup", show_sandbox).tooltip_text = "Back to the sandbox battle setup"

func _on_toggle_log():
	show_log = not show_log
	_refresh()

# Hovering a card in battle shows it enlarged, with a box for each of its keywords and the full details beside it.
func _show_inspect(text, w, info = {}):
	if is_instance_valid(aim) and aim.dragging:
		return   # no hover panels while a card is being dragged
	_on_inspect(text)
	if not is_instance_valid(inspect_panel) or text == "":
		return
	for child in inspect_panel.get_children():
		child.queue_free()
	var row = HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inspect_panel.add_child(row)
	var preview_w = 0
	if not info.is_empty() and not info.get("back", false) and info.has("name"):
		var big = CardWidget.new()
		big.custom_minimum_size = Vector2(220, 308)
		big.size = big.custom_minimum_size
		big.setup(info, "none", false)
		big.mouse_filter = Control.MOUSE_FILTER_IGNORE
		big.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		row.add_child(big)
		preview_w = 230
	var col = VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.custom_minimum_size.x = 280
	row.add_child(col)
	var shown = []
	for kw in info.get("keyword_ids", []):
		if db.keywords.has(kw):
			col.add_child(_keyword_box(db.keywords[kw]))
			shown.append(CardView.keyword_line(db, kw))
	# Keywords and rules words named in the card's text get a short explanation too (at most three).
	var extra = 0
	for e in CardText.glossary(str(info.get("text", "")), db.keywords):
		if extra < 3 and not info.get("keyword_ids", []).has(e.get("keyword_id", "")):
			col.add_child(_keyword_box(e))
			extra += 1
	# The keyword boxes already explain these, so the details leave them out.
	var parts = []
	for para in text.split("\n\n"):
		if not shown.has(para) and not shown.has(para.trim_prefix("Gained ")):
			parts.append(para)
	text = "\n\n".join(PackedStringArray(parts))
	var panel = PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UITheme.glow_box(Color(0.03, 0.05, 0.15, 0.96), UITheme.GOLD_DIM, Color(0, 0, 0, 0.6), 1, 10, 12))
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(panel)
	inspect_label = _add_label(panel, text, 13)
	inspect_label.custom_minimum_size.x = 256
	inspect_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var width = preview_w + 290
	var gp = w.global_position - screen_root.global_position
	var x = gp.x + w.size.x * w.scale.x + 16 if gp.x + w.size.x / 2 < 640 else gp.x - width - 16
	var y = clamp(gp.y - 60, 40, 772 - 330)
	inspect_panel.position = Vector2(clamp(x, 0, _content_w() - width), y)
	inspect_panel.visible = true
	_fit_inspect.call_deferred(row)

# Once laid out, the hover panel is moved up if it would run off the bottom of the window.
func _fit_inspect(row):
	if not is_instance_valid(row) or not is_instance_valid(inspect_panel):
		return
	var h = row.get_combined_minimum_size().y
	inspect_panel.position.y = max(0.0, min(inspect_panel.position.y, 772 - h))

# ---------- tutorial ----------
# The guided adventure (tutorials.json "guided"): a short run on its own map, with a coach on every screen.
# It needs the run slot, takes no unlocks, and pays nothing (see _apply_run_result).
func start_guided_tutorial():
	var guide = Tutorial.guided()
	if guide.is_empty() or not db.champions.has(guide.get("champion", "")):
		return
	profile["tutorial_prompted"] = true
	saves.save(PROFILE, profile)
	if saves.load_run(PROFILE) != null:
		message = "Finish or abandon your current adventure first."
		show_menu()
		return
	run = AdventureRun.new(db)
	run.start(guide["adventure"].duplicate(true), guide["champion"], int(guide.get("seed", 1)))
	run.state["guided"] = str(guide.get("id", "guided"))
	save_run()
	show_run()

# Skips the guided adventure: from the first-launch offer, or by ending a guided run part-way.
func skip_guided_tutorial():
	profile["tutorial_prompted"] = true
	if run != null and run.state.has("guided"):
		saves.delete_run(PROFILE)
		run = null
	saves.save(PROFILE, profile)
	show_menu()

func start_tutorial(id):
	var lesson = Tutorial.find(id)
	if lesson == null:
		return
	start_config(Tutorial.battle_config(lesson), 1000 + Tutorial.lessons().find(lesson))

func next_lesson_id():
	var all = Tutorial.lessons()
	for i in range(all.size() - 1):
		if all[i]["id"] == tutorial.lesson["id"]:
			return all[i + 1]["id"]
	return ""

func on_tutorial_continue():
	if tutorial != null:
		tutorial.press_continue(game)
		_click()
		_refresh()

# The lesson card at the top left: lesson name, step count, the tip, and Continue when the step asks for it.
func _tutorial_panel():
	tutorial.update(game)
	var guided = tutorial.lesson.get("guided", false)
	if tutorial.finished and not guided and not profile.get("tutorials", {}).has(tutorial.lesson["id"]):
		if not profile.has("tutorials"):
			profile["tutorials"] = {}
		profile["tutorials"][tutorial.lesson["id"]] = true
		save_profile()
		if sound != null:
			sound.play("level_up")
	var panel = PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UITheme.glow_box(Color(0.03, 0.05, 0.15, 0.97), UITheme.GOLD, Color(UITheme.GOLD, 0.25), 1, 10, 12))
	panel.position = Vector2(4, 40)
	panel.custom_minimum_size = Vector2(330, 0)
	panel.z_index = 10
	var overlay = Control.new()
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen_root.add_child(overlay)
	overlay.add_child(panel)
	var v = VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	panel.add_child(v)
	var head = HBoxContainer.new()
	v.add_child(head)
	var t = _add_label(head, str(tutorial.lesson.get("name", "")).to_upper(), 13)
	UITheme.heading(t, 13, UITheme.GOLD, 3, 700)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var n = tutorial.steps().size()
	_add_label(head, "%d/%d" % [min(tutorial.step + 1, n), n], 12, UITheme.DIM)
	if tutorial.finished:
		_add_label(v, "Battle won!" if guided else "Lesson complete!", 15, UITheme.GOOD).custom_minimum_size.x = 300
		if guided:
			_add_label(v, "Press Continue on the round ring to move on.", 13, UITheme.DIM).custom_minimum_size.x = 300
			return
		var row = HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		v.add_child(row)
		var next = next_lesson_id()
		if next != "":
			UITheme.primary(_bar_button(row, "Next lesson", start_tutorial.bind(next)))
		_bar_button(row, "Lessons", menus.show_tutorials)
		return
	if tutorial.lost(game) and guided:
		_add_label(v, "Not this time. Press Results on the round ring: a revive lets you try this battle again.", 14, UITheme.BAD).custom_minimum_size.x = 300
		return
	if tutorial.lost(game):
		_add_label(v, "Not this time. Try the lesson again?", 14, UITheme.BAD).custom_minimum_size.x = 300
		var row2 = HBoxContainer.new()
		row2.add_theme_constant_override("separation", 8)
		v.add_child(row2)
		UITheme.primary(_bar_button(row2, "Try again", start_tutorial.bind(tutorial.lesson["id"])))
		_bar_button(row2, "Lessons", menus.show_tutorials)
		return
	var tip = _add_label(v, str(tutorial.current().get("text", "")), 14)
	tip.custom_minimum_size.x = 306
	var foot = HBoxContainer.new()
	foot.add_theme_constant_override("separation", 8)
	v.add_child(foot)
	if tutorial.current().get("wait", "") == "continue":
		var b = _bar_button(foot, "Continue", on_tutorial_continue)
		UITheme.primary(b)
		b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	else:
		_add_label(foot, "Do it to go on.", 11, UITheme.FAINT).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if guided:
		var gap = Control.new()
		gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		foot.add_child(gap)
		var sk = _bar_button(foot, "Skip tutorial", skip_guided_tutorial)
		sk.name = "SkipTutorial"
		sk.tooltip_text = "End the guided adventure. You can play it again from Tutorial on the main menu."

# The "vs" splash: both sides' names, decks and champions, then it fades away (or on a click).
func _show_intro(info):
	var root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.z_index = 50
	add_child(root)
	var shade = ColorRect.new()
	shade.color = Color(0.01, 0.02, 0.07, 0.92)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(shade)
	var line = ColorRect.new()
	line.color = Color(UITheme.GOLD, 0.7)
	line.position = Vector2(639, 0)
	line.size = Vector2(2, 800)
	root.add_child(line)
	for side in range(2):
		var cx = 320 + side * 640
		var name = _add_label(root, str(info["names"][side]).to_upper(), 44)
		UITheme.heading(name, 44, UITheme.GOLD_BRIGHT, 4, 800)
		name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name.position = Vector2(cx - 300, 170)
		name.size = Vector2(600, 60)
		var deck_id = info["decks"][side]
		var deck_name = _add_label(root, str(db.decks.get(deck_id, {}).get("name", deck_id)), 18, UITheme.DIM)
		deck_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		deck_name.position = Vector2(cx - 300, 232)
		deck_name.size = Vector2(600, 30)
		var champs = []
		for c in db.decks.get(deck_id, {}).get("cards", {}):
			if db.cards.has(c) and db.cards[c].get("champion", false) and champs.size() < 2:
				champs.append(c)
		for i in range(champs.size()):
			var w = CardWidget.new()
			var cinfo = _card_info(champs[i])
			cinfo["art_only"] = true
			w.setup(cinfo)
			w.mouse_filter = Control.MOUSE_FILTER_IGNORE
			w.size = Vector2(130, 200)
			w.position = Vector2(cx - (champs.size() * 140) / 2.0 + i * 140 + 5, 290)
			root.add_child(w)
			var cn = _add_label(root, db.cards[champs[i]]["name"], 13, UITheme.TEXT)
			cn.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			cn.position = Vector2(w.position.x - 10, 496)
			cn.size = Vector2(150, 40)
	var vs = Label.new()
	vs.text = "VS"
	UITheme.heading(vs, 54, UITheme.GOLD, 4, 900)
	vs.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vs.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	vs.position = Vector2(560, 340)
	vs.size = Vector2(160, 100)
	vs.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	vs.add_theme_constant_override("outline_size", 10)
	root.add_child(vs)
	root.modulate.a = 0.0
	var t = root.create_tween()
	t.tween_property(root, "modulate:a", 1.0, 0.25)
	t.tween_interval(1.4)
	t.tween_property(root, "modulate:a", 0.0, 0.35)
	t.tween_callback(root.queue_free)
	shade.gui_input.connect(func(e): if e is InputEventMouseButton and e.pressed and is_instance_valid(root): root.queue_free())

func _hover_shot():
	ai_token += 1
	ai_enabled = false
	_refresh()
	for i in range(3):
		await get_tree().process_frame
	for w in _all_card_widgets(screen_root):
		if w.info.get("id", "") == "astra_torment:torment_king":
			_show_inspect(CardView.unit_details(game, game.players[FOE]["board"][0]), w, w.info)
			break

func _all_card_widgets(node):
	var out = []
	for c in node.get_children():
		if c.is_queued_for_deletion():
			continue
		if c is CardWidget:
			out.append(c)
		out.append_array(_all_card_widgets(c))
	return out

# One keyword explained: its name in gold above its rules text.
func _keyword_box(kw):
	var box = PanelContainer.new()
	box.add_theme_stylebox_override("panel", UITheme.glow_box(Color(0.03, 0.05, 0.15, 0.96), UITheme.LINE_BRIGHT, Color(0, 0, 0, 0.5), 1, 8, 8))
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var v = VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(v)
	var head = HBoxContainer.new()
	head.add_theme_constant_override("separation", 6)
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(head)
	var tex = CardWidget.texture(ArtFolder.keyword_icon(kw.get("id", "")))
	if tex != null:
		var icon = TextureRect.new()
		icon.name = "KeywordIcon"
		icon.texture = tex
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.custom_minimum_size = Vector2(26, 26)
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		head.add_child(icon)
	var name = _add_label(head, ("" if tex != null else "\u25C6  ") + str(kw.get("name", "")).to_upper(), 13)
	name.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UITheme.heading(name, 13, UITheme.GOLD, 2, 700)
	name.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var t = _add_label(v, str(kw.get("text", "")), 12, UITheme.TEXT)
	t.custom_minimum_size.x = 256
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return box

func _hide_inspect():
	if is_instance_valid(inspect_panel):
		inspect_panel.visible = false

func _float_number(parent, text, color):
	if effects_level() == "off":
		return
	var f = HudWidgets.floating(text, color)
	f.position = Vector2(parent.custom_minimum_size.x / 2 - 14, 0)
	parent.add_child(f)

# Animations for what changed since the last render (see battle_fx.gd).
func _plan_fx(old_rects, stale = null):
	if not is_same(fx_game, game):
		fx_game = game   # a new or rebuilt battle (undo, replay, restart): nothing to animate yet
		fx_seen = game.fx.size()
		fx_before = {}
	var events = game.fx.slice(fx_seen)
	fx_seen = game.fx.size()
	last_fx_plan = BattleFx.plan(fx_before, BattleFx.snapshot(game), events, effects_level())
	if last_fx_plan.is_empty() or not is_inside_tree():
		if stale != null:
			stale.queue_free()
		screen_root.modulate.a = 1.0
		if is_inside_tree():
			_restore_hover.call_deferred()
		return
	var more = {"hand": hand_widgets.duplicate(), "mana": mana_widgets.duplicate(), "deck_nodes": deck_piles.duplicate(),
		"sfx": sfx, "keyword": _fx_keyword, "banner": result_banner, "flawless_reward": _flawless_text()}
	BattleFx.hold(last_fx_plan, unit_widgets, nexus_widgets, more)
	var layer = Control.new()
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.z_index = 15
	screen_root.add_child(layer)
	_run_fx.call_deferred(last_fx_plan, layer, unit_widgets.duplicate(), old_rects, nexus_widgets.duplicate(), play_origin, stale, more)
	play_origin = {}

func _run_fx(steps, layer, widgets, old_rects, orbs, origin = {}, stale = null, more = {}):
	if not is_instance_valid(layer):
		if is_instance_valid(stale):
			stale.queue_free()
		screen_root.modulate.a = 1.0
		return
	await get_tree().process_frame   # let the new screen lay out first
	if is_instance_valid(stale):
		stale.queue_free()
	screen_root.modulate.a = 1.0
	_restore_hover()
	if is_instance_valid(layer):
		# spells show in the middle of the table, between the two rows of units
		var center = Vector2.ZERO
		if is_instance_valid(board_rows[0]) and is_instance_valid(board_rows[1]):
			center = (board_rows[0].get_global_rect().get_center() + board_rows[1].get_global_rect().get_center()) / 2.0
		var decks = []
		for n in more.get("deck_nodes", []):
			decks.append(n.get_global_rect() if is_instance_valid(n) else Rect2())
		more["deck"] = decks
		_fx_sides = {}
		for st in steps:
			if st.get("anim", "") == "death" and st.has("card"):
				_fx_sides[st["card"]] = st.get("side", ME)
		BattleFx.play(steps, layer, widgets, old_rects, orbs, _fx_card, center, origin, more)

# The screen is rebuilt after each move, so the hand card under the pointer is lifted again straight away
# instead of waiting for the pointer to move.
func _restore_hover():
	if not is_inside_tree() or screen != "combat" or (is_instance_valid(aim) and aim.dragging):
		return
	var mp = get_global_mouse_position()
	for i in range(hand_widgets.size() - 1, -1, -1):
		var w = hand_widgets[i]
		if is_instance_valid(w) and w.get_global_rect().has_point(mp):
			w._hover(true)
			restored_hover = w
			return

# Drops a lift made by _restore_hover once the pointer leaves the card (Godot never saw it enter).
func check_restored_hover():
	if restored_hover == null:
		return
	if not is_instance_valid(restored_hover):
		restored_hover = null
		return
	if not restored_hover.get_global_rect().has_point(get_global_mouse_position()):
		if not restored_hover.held:
			restored_hover._hover(false)
		restored_hover = null

# A keyword's name and icon for the "keyword gained" pop (battle_juice.gd).
func _fx_keyword(kw) -> Dictionary:
	var id = str(kw)
	var data = db.keywords.get(id, db.keywords.get(id.get_slice(":", 1) if ":" in id else id, {}))
	return {"name": str(data.get("name", id)), "icon": CardWidget.texture(ArtFolder.keyword_icon(id.get_slice(":", 1) if id.begins_with("base:") else id))}

# Adventure gold for a battle won without your Nexus taking damage (economy "flawless": {"gold"}); 0 outside runs.
func flawless_gold() -> int:
	if run == null:
		return 0
	return max(0, int(progression.economy().get("flawless", {}).get("gold", 0)))

func _flawless_text() -> String:
	var g = flawless_gold()
	return ("+%d gold for a flawless victory" % g) if g > 0 else "Your Nexus took no damage"

func _fx_card(card_id, card_size) -> Variant:
	if game == null or not db.cards.has(card_id):
		return null
	var w = CardWidget.new()
	w.custom_minimum_size = card_size
	w.size = card_size
	var info = _card_info(card_id)
	# a unit that has just died or is about to turn is drawn like the board tile it was: small, or wide in the lane.
	# Board tiles are about square or wider, cards in hand are tall (the size may include a hover scale).
	var board = db.cards[card_id]["type"] == "unit" and card_size.y > 0 and card_size.x / card_size.y >= 0.85
	if board:
		info.erase("cost")
		info["level"] = champion_level(card_id)
		_tile_info(info, _fx_sides.get(card_id, ME), null, card_size.x / card_size.y >= 1.3)
	w.setup(info, "none", board)
	return w

var _fx_sides = {}   # card id -> side of the units that die in the step being played (which edge a ghost's stats sit on)

func _remember_state():
	fx_before = BattleFx.snapshot(game)
	last_health = {}
	for p in range(2):
		last_nexus[p] = game.players[p]["nexus"]
		for u in game.players[p]["board"]:
			last_health[u["uid"]] = game.health_of(u)
			seen_units[u["uid"]] = true

func _card_info(id):
	var data = db.cards[id]
	var out = {"id": id, "name": data["name"], "cost": data["cost"], "kind": CardView.kind_of(data), "type": data["type"],
		"keywords": _kw_names(data.get("keywords", [])), "keyword_ids": data.get("keywords", []).duplicate(), "text": data.get("text", "")}
	if data.has("art"):
		out["art"] = data["art"]
	if db.art_file(id) != "":
		out["art_file"] = db.art_file(id)
	if data.has("items"):
		out["items"] = _item_marks(data["items"])
	if data["type"] in ["unit", "equipment"]:
		out["power"] = data["power"]
		out["health"] = data["health"]
	if data["type"] == "spell":
		out["subtitle"] = data["speed"].capitalize() + " spell"
	elif data.has("subtypes"):
		out["subtitle"] = CardView.subtype_line(data)
	if data.has("countdown"):
		out["countdown"] = data["countdown"]
	# A card changed in hand shows its new cost and stats against the plain card.
	if data.has("hand_mods"):
		var plain = db.cards[db.strip_mods(id)]
		out["base_cost"] = plain["cost"]
		if data["type"] == "unit":
			out["base_power"] = plain["power"]
			out["base_health"] = plain["health"]
	return out

# A unit in hand shows the stats it will be summoned with at this battle's Power Fantasy level.
func _with_power_fantasy(info, p):
	if info.get("type", "") != "unit" or game == null:
		return info
	var shown = game.shown_stats(p, info["id"])
	if shown[0] != info["power"] or shown[1] != info["health"]:
		info["base_power"] = info.get("base_power", info["power"])
		info["base_health"] = info.get("base_health", info["health"])
		info["power"] = shown[0]
		info["health"] = shown[1]
	return info

# Item gems on a card: [{name, rarity}].
func _item_marks(list):
	var out = []
	for iid in list:
		var it = db.items.get(iid, {})
		out.append({"id": iid, "name": it.get("name", iid), "rarity": it.get("rarity", "common")})
	return out

func _kw_names(list):
	var out = []
	for kw in list:
		out.append(db.keywords[kw]["name"] if db.keywords.has(kw) else kw)
	return out

# A unit's keyword names, with the count for stacking keywords ("Sunder 3").
func _unit_kw_names(u):
	var out = []
	for kw in game.keywords_of(u):
		var name = db.keywords[kw]["name"] if db.keywords.has(kw) else kw
		out.append("%s %d" % [name, game.stacks_of(u, kw)] if game.is_stacking(kw) else name)
	return out

func _unit_info(u):
	var data = game.card(u["card"])
	var status = _unit_markers(u)
	if u["frozen"]:
		status.append("FROSTBITTEN")
	if u["stunned"]:
		status.append("STUNNED")
	if u["equip"] != "":
		status.append("[" + game.card(u["equip"])["name"] + "]")
	if u.get("silenced", false):
		status.append("SILENCED")
	return {"id": u["card"], "name": data["name"], "kind": "champion" if game.is_champion(u) else "unit", "type": "unit",
		"power": game.power_of(u), "health": game.health_of(u), "base_power": data["power"], "base_health": data["health"],
		"damaged": u["damage"] > 0, "keywords": _unit_kw_names(u), "keyword_ids": game.keywords_of(u), "status": status, "text": data.get("text", ""),
		"art": data.get("art", {}), "art_file": db.art_file(u["card"]), "items": _item_marks(data.get("items", [])),
		"level": champion_level(u["card"])}

# Which form of its champion a card is: 1 for the card you play, 2 after one level-up, 3 for the final form
# (also 1 for cards that are no champion form). Board tiles show a pip per level gained.
var _form_levels = {}
var _form_levels_db = null

func champion_level(card_id) -> int:
	if not is_same(_form_levels_db, db):
		_form_levels_db = db
		_form_levels = {}
		var parent = {}
		for id in db.cards:
			for form in CardDB.level_forms(db.cards[id]):
				if form != "" and form != id and not parent.has(form):
					parent[form] = id
		for form in parent:
			var level = 1
			var at = form
			while parent.has(at) and level < 6:
				at = parent[at]
				level += 1
			_form_levels[form] = level
	return int(_form_levels.get(CardDB.base_of(str(card_id)), 1))

func _log_text():
	var lines = []
	var first = max(0, game.log_lines.size() - 30)
	for i in range(game.log_lines.size() - 1, first - 1, -1):
		lines.append(game.log_lines[i].replace("P0:", "You:").replace("P1:", "Enemy:"))
	return CardView.join_lines(lines)

func _status_line(p, who):
	var pl = game.players[p]
	return "%s    Nexus %d    |    Mana %d/%d    Spell mana %d    |    Hand %d    Deck %d%s" % [who, pl["nexus"],
		pl["mana"], pl["gems"], pl["spell_mana"], pl["hand"].size(), pl["deck"].size(),
		"    |    ATTACK TOKEN" if pl["attack_token"] else ""]

func _stack_line():
	if game.stack.is_empty():
		return " "
	var names = []
	for item in game.stack:
		var who = "yours" if item["player"] == ME else "enemy"
		var aim = ""
		var u = game.find_unit(item["target"])
		var l = game.find_landmark(item["target"])
		if u != null:
			aim = " on " + game.card(u["card"])["name"]
		elif l != null:
			aim = " on " + game.card(l["card"])["name"]
		names.append("%s (%s)%s" % [db.cards[item["card"]]["name"], who, aim])
	return "Spells waiting: " + CardView.join_lines(names, ", ")

func _defending():
	return game.phase == "block" and game.stack.is_empty() and game.priority == ME and game.attacking_player == FOE

func _prompt():
	if message != "":
		return message
	if watching and not replay_queue.is_empty():
		return "Watching a replay: step %d of %d. Skip jumps to the end." % [game.history.size(), game.history.size() + replay_queue.size()]
	if game.phase == "over":
		if game.winner == 2:
			return "DRAW"
		return "VICTORY!" if game.winner == ME else "DEFEAT"
	if game.phase == "mulligan":
		return "Mulligan: click any cards you want to swap, then confirm."
	if _my_choice():
		return "Choose one of the cards."
	if game.priority != ME:
		return "Waiting for the enemy."
	if selected_hand != -1:
		var chosen = game.card(game.players[ME]["hand"][selected_hand])
		var picks = game.target_specs(chosen).size()
		if picks > 1:
			return "Choose target %d of %d (blue border) for %s." % [picked_targets.size() + 1, picks, chosen["name"]]
		return "Choose a target (blue border) for %s." % chosen["name"]
	if _defending():
		return "Enemy attack! Drag a unit up across from an attacker to block it, or tap your unit, then the attacker."
	if not game.stack.is_empty():
		return "A spell is waiting. Respond with a green card, or let it resolve."
	if game.phase == "combat_response":
		return "Blocks are set. Play a combat spell, or start the fight."
	if game.can_attack(ME):
		return "Your turn: drag units up to attack, play a green card, or pass."
	return "Your turn: play a green card, or pass."

func _pass_text():
	if not game.stack.is_empty():
		return "Resolve"
	if game.phase == "combat_response":
		return "Fight!"
	if game.phase == "block":
		return "OK"
	return "End round" if game.passes >= 1 else "Pass"

# The main action shown on the round ring: [caption, callback or null, highlighted].
func _primary():
	if watching:
		if game.phase == "over" or replay_queue.is_empty():
			return ["HISTORY", show_history, true]
		return ["WATCHING", null, false]
	if game.phase == "over":
		if run != null:
			return ["CONTINUE" if game.winner == ME else "RESULTS", _on_battle_done, true]
		if battle_config.get("source", "") == "tournament":
			return ["BRACKET", show_tournament, true]
		return ["AGAIN", start_config.bind(battle_config), false]
	if game.phase == "mulligan":
		return ["KEEP" if mulligan_pick.is_empty() else "SWAP %d" % mulligan_pick.size(), _on_confirm_mulligan, true]
	if _my_choice():
		return ["CHOOSE", null, false]
	if game.priority != ME:
		return ["WAIT", null, false]
	if selected_hand != -1:
		return ["CANCEL", _on_clear, false]
	if _defending():
		return ["NO BLOCK" if blocks.is_empty() else "BLOCK %d" % blocks.size(), _on_confirm_blocks, not blocks.is_empty()]
	if not attack_group.is_empty() and game.can_attack(ME):
		return ["ATTACK %d" % attack_group.size(), _on_attack, true]
	return [_pass_text().to_upper(), _on_pass, false]

# Secondary actions under the ring.
func _build_controls(box):
	if watching:
		_bar_button(box, "Main menu", show_menu)
		return
	if game.phase == "over":
		if run == null:
			if studio != null and (battle_name.begins_with("Playtest") or encounter_id.begins_with("custom:")):
				_bar_button(box, "Back to studio", show_studio)
			_bar_button(box, "Main menu", show_menu)
		return
	if game.phase == "mulligan" or game.priority != ME or selected_hand != -1 or _my_choice():
		return
	if not _defending() and game.can_attack(ME):
		var all = _bar_button(box, "Select all", _on_select_all)
		all.tooltip_text = "Choose every unit that can attack"
		if not attack_group.is_empty():
			_bar_button(box, "Pass instead", _on_clear_and_pass)
	if not blocks.is_empty() or not attack_group.is_empty():
		_bar_button(box, "Clear", _on_clear)

func _on_clear_and_pass():
	attack_group = {}
	selected_unit = -1
	_on_pass()

# A back row: the side's units that are not in the fight, and its landmarks. Cards shrink to fit a full row.
func _fill_board(row, side, pairs = []):
	board_rows[side] = row
	var pl = game.players[side]
	var in_lane = _lane_units(side, pairs)
	var units = pl["board"].filter(func(u): return not in_lane.has(u["uid"]))
	var n = units.size() + pl["landmarks"].size()
	if n == 0:
		var empty = _add_label(row, "ENEMY BOARD" if side == FOE else "YOUR BOARD", 13)
		UITheme.heading(empty, 13, Color(UITheme.FAINT, 0.5), 6, 600)
		return
	var size = board_card_size(n)
	row.add_theme_constant_override("separation", 10 if size == BOARD_CARD else 4)
	for u in units:
		_unit_slot(row, u, side, size, true)
	for l in pl["landmarks"]:
		_landmark_card(row, l, side, size)

# Units of this side standing in the lane for the fight in pairs.
func _lane_units(side, pairs):
	var out = {}
	for p in pairs:
		var uid = p["a"] if p["side"] == side else p["b"]
		if uid != -1:
			out[uid] = true
	return out

# Card size in a back row of n cards: full size while they fit, narrower after that.
func board_card_size(n):
	var room = _table_w() - 24
	if n * (BOARD_CARD.x + 10) - 10 <= room:
		return BOARD_CARD
	var w = floor((room - 4 * (n - 1)) / float(max(1, n)))
	return Vector2(w, round(w * BOARD_CARD.y / BOARD_CARD.x))

# Each unit sits in a fixed slot, so animations can move the card without the row re-laying it out.
func _unit_slot(parent, u, side, card_size, compact, lane = false):
	var slot = Control.new()
	slot.custom_minimum_size = card_size
	slot.size = card_size
	slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(slot)
	var w = _card_widget(slot, _tile_info(_unit_info(u), side, u, lane), _unit_mark(u, side), card_size, compact,
		_on_unit.bind(u["uid"], side), CardView.unit_details(game, u))
	unit_widgets[u["uid"]] = w
	target_widgets[u["uid"]] = w
	if side == ME:
		w.gui_input.connect(_on_unit_input.bind(u["uid"], side, w))
	return slot

# Board cards are drawn as tiles (CardWidget): stats on the edge facing the centre line, and the looks of the
# unit's keywords and statuses (KeywordFx). A unit in the battle lane is the wide full-art card (lane).
func _tile_info(info, side, u = null, lane = false):
	info["tile"] = true
	if lane:
		info["full_art"] = true
	info["stats_edge"] = "top" if side == ME else "bottom"
	if u != null:
		info["uid"] = u["uid"]
		info["damage"] = u["damage"]
		var st = []
		if u["frozen"]:
			st.append("frostbite")
		if u["stunned"]:
			st.append("stun")
		if u.get("silenced", false):
			st.append("silence")
		info["fx_status"] = st
		# Masquerade: only the Mask's owner sees that it is a Mask.
		if u.has("mask_of") and side == ME:
			info["keyword_ids"] = info.get("keyword_ids", []) + ["mask"]
			info["subtitle"] = "Mask"
	return info

# ---------- dragging units into the lane ----------
# Press one of your units and move it: while you can attack, drop it into the lanes to make it an attacker (or on an
# enemy to challenge it, for a Challenger) and drag an attacker back down to take it out again. While you block,
# drop it in the column of an enemy attacker (or on the attacker) to block it, and drag it back down to stop.
# Clicking still works as before; a drop is never also a click.
const UNIT_DRAG_START = 12.0

func _on_unit_input(event, uid, side, w):
	if watching or game == null or game.priority != ME or game.phase in ["mulligan", "over"] or selected_hand != -1:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			unit_drag = {"uid": uid, "side": side, "w": w, "at": event.global_position, "dragging": false}
		elif unit_drag.get("dragging", false) and unit_drag.get("uid") == uid:
			w.accept_event()   # a drop is not also a click
			var at = event.global_position
			unit_drag = {}
			_drop_unit(uid, at)
		else:
			unit_drag = {}
	elif event is InputEventMouseMotion and unit_drag.get("uid", -1) == uid:
		var pos = event.global_position
		if not unit_drag["dragging"]:
			if pos.distance_to(unit_drag["at"]) < UNIT_DRAG_START or not _unit_draggable(uid):
				return
			unit_drag["dragging"] = true
			unit_drag["grab"] = pos - w.global_position
			_hide_inspect()
			w.held = true
			w.z_index = 30
			w.scale = Vector2(1.05, 1.05)
			_show_drop_zone(uid)
		w.global_position = pos - unit_drag["grab"]

func _unit_draggable(uid):
	if _defending():
		return true
	return game.phase == "main" and game.can_attack(ME) and game.stack.is_empty()

# While you drag a unit, your lane lights up and says what a drop there does (attack, block or stay home).
func _show_drop_zone(uid):
	var row = lane_rows[ME] if lane_rows.size() > ME else null
	if row == null or not is_instance_valid(row) or not is_instance_valid(row.get_parent()):
		return
	var zone = Panel.new()
	zone.name = "DropZone"
	zone.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box = StyleBoxFlat.new()
	box.bg_color = Color(UITheme.GOLD, 0.08)
	box.border_color = Color(UITheme.GOLD_BRIGHT, 0.75)
	box.set_border_width_all(2)
	box.set_corner_radius_all(10)
	zone.add_theme_stylebox_override("panel", box)
	var label = Label.new()
	label.text = drop_zone_text(uid)
	label.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	label.offset_top = 6
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UITheme.heading(label, 12, Color(UITheme.GOLD_BRIGHT, 0.9), 4, 700)
	zone.add_child(label)
	row.get_parent().add_child(zone)
	if not _defending():
		_glow_challenge_targets(uid)

# While you drag a unit that can pull enemies into blocking (Challenger, or Vulnerable enemies), those enemies glow
# red: drop it on one to challenge it. The glow goes with the next refresh (a drop always refreshes).
func _glow_challenge_targets(uid):
	for e in challenge_targets(uid):
		var w = unit_widgets.get(e)
		if not is_instance_valid(w):
			continue
		var glow = Panel.new()
		glow.name = "ChallengeGlow"
		glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
		glow.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var box = StyleBoxFlat.new()
		box.bg_color = Color(0.9, 0.15, 0.1, 0.12)
		box.border_color = Color(1.0, 0.35, 0.25, 0.95)
		box.set_border_width_all(3)
		box.set_corner_radius_all(8)
		glow.add_theme_stylebox_override("panel", box)
		w.add_child(glow)

# What the lighted lane says while you drag unit uid.
func drop_zone_text(uid):
	if _defending():
		var blocking = blocks.values().has(uid)
		return "DROP ACROSS FROM AN ATTACKER TO BLOCK" + ("  -  DRAG DOWN TO STOP BLOCKING" if blocking else "")
	var pull = not challenge_targets(uid).is_empty()
	if attack_group.has(uid):
		return "DRAG DOWN TO YOUR ROW TO KEEP IT HOME" + ("  -  DROP ON A GLOWING ENEMY TO CHALLENGE IT" if pull else "")
	return "DROP HERE TO ATTACK" + ("  -  OR ON A GLOWING ENEMY TO CHALLENGE IT" if pull else "")

# How far into your back row (share of its height, from its top) a drop still counts as a drop into the lanes:
# on a phone the finger covers the card, so a unit that is mostly out of its row counts as moved up.
const DROP_SLACK = 0.35

# What dropping your unit at a point does: works out where it landed, then drop_unit_on decides.
func _drop_unit(uid, at):
	var back_top = INF
	if is_instance_valid(board_rows[ME]) and is_instance_valid(board_rows[ME].get_parent()):
		var r = board_rows[ME].get_parent().get_global_rect()
		back_top = r.position.y + r.size.y * DROP_SLACK
	var into_lanes = at.y < back_top
	return drop_unit_on(uid, into_lanes, _unit_at(at, FOE) if into_lanes else -1, _attacker_at(at) if into_lanes else -1)

# Your unit dropped into the lanes (into_lanes) or back in your back row, over enemy unit foe and in the column of
# enemy attacker attacker (-1 for none). Returns true when your attack or blocks changed.
func drop_unit_on(uid, into_lanes, foe, attacker):
	var changed = false
	if _defending():
		var blocking = -1
		for key in blocks:
			if blocks[key] == uid:
				blocking = key
		if into_lanes and attacker != -1 and attacker != blocking:
			if _can_assign_block(uid, attacker):
				if blocking != -1:
					blocks.erase(blocking)
				blocks[attacker] = uid
				changed = true
			else:
				message = "That unit can't block this attacker."
		elif not into_lanes and blocking != -1:
			blocks.erase(blocking)
			changed = true
		selected_unit = -1
	elif game.can_attack(ME):
		var joined = false
		if into_lanes and not attack_group.has(uid) and game.can_be_attacker(game.find_unit(uid)):
			attack_group[uid] = -1
			changed = true
			joined = true
		selected_unit = -1
		if into_lanes and foe != -1 and attack_group.has(uid):
			if _can_challenge(uid, foe):
				attack_group[uid] = foe
				changed = true
				message = "%s challenges %s." % [_unit_name(uid), _unit_name(foe)]
			elif foe != attack_group[uid]:
				message = "Only a Challenger can pull that enemy into blocking."
		elif into_lanes and joined:
			_offer_challenge(uid)   # dropped in the lane: pick who it challenges with a tap
		elif not into_lanes and attack_group.has(uid):
			attack_group.erase(uid)
			changed = true
	_refresh()
	return changed

# The enemy unit whose card is under the point, or -1.
func _unit_at(at, side):
	for u in game.players[side]["board"]:
		var w = unit_widgets.get(u["uid"])
		if is_instance_valid(w) and w.get_global_rect().has_point(at):
			return u["uid"]
	return -1

# The enemy attacker whose lane column holds the point (its card, or the space across from it), or -1.
func _attacker_at(at):
	var best = -1
	var best_d = INF
	for a in game.attacks:
		var w = unit_widgets.get(a["attacker"])
		if not is_instance_valid(w):
			continue
		var r = w.get_global_rect()
		var d = abs(r.get_center().x - at.x)
		if d <= r.size.x / 2 + LANE_GAP / 2 and d < best_d:
			best = a["attacker"]
			best_d = d
	return best

func _landmark_card(parent, l, side, card_size):
	var info = _card_info(l["card"])
	info["countdown"] = l["countdown"]
	info.erase("cost")
	if _is_target(l["uid"]):
		info["status"] = ["(valid target)"]
	target_widgets[l["uid"]] = _card_widget(parent, _tile_info(info, side), "target" if _is_target(l["uid"]) else "none", card_size, true,
		_on_landmark.bind(l["uid"]), CardView.details(game, side, l["card"]))

# ---------- battle lanes ----------
# While a fight is declared (or you are lining up an attack or blocks) the units in it leave the back rows and face
# each other in the two lanes: each attacker in its side's lane, its blocker straight across the centre line (or an
# open place), one column per pair, so the columns of the two lanes line up.
const BOARD_CARD = Vector2(112, 116)   # a small card in a back row; the stat badges sit on its top or bottom edge
const LANE_CARD = Vector2(240, 148)    # the wide full-art card a unit becomes in the battle lane
const LANE_CARD_MIN_W = 104.0          # narrower than this (very many pairs) and the lane card shrinks as a whole
const LANE_GAP = 14

# [{"a": attacker uid, "b": blocker uid or -1, "side": attacking side}] in lane order, or [] when there is no fight.
func combat_pairs():
	if game != null and not fight_lane.is_empty() and fight_lane_step == game.history.size() and game.attacks.is_empty():
		return fight_lane
	return _live_pairs()

# A fight that has just been resolved stays in the lanes while its blows play out (fight_lane, set in _refresh),
# then the survivors go back to the back rows.
var fight_lane = []
var fight_lane_step = -1
var _last_fight = []

func _live_pairs():
	var out = []
	if game == null or game.phase in ["mulligan", "over"]:
		return out
	if not game.attacks.is_empty():
		for a in game.attacks:
			var b = a["blocker"]
			if b == -1 and blocks.has(a["attacker"]):
				b = blocks[a["attacker"]]
			out.append({"a": a["attacker"], "b": b, "side": game.attacking_player})
	elif game.phase == "main" and not attack_group.is_empty():
		for uid in attack_group:
			out.append({"a": uid, "b": attack_group[uid], "side": ME})
	return out

# When the declared fight has just been resolved, keep its pairs on screen for this step (dead units leave an
# empty place) and send the survivors back once the animation is over.
func _keep_fight_lane():
	var declared = [] if game.attacks.is_empty() else _live_pairs()
	if declared.is_empty() and not _last_fight.is_empty() and is_inside_tree() and effects_level() != "off" \
			and is_same(fx_game, game) and fight_lane_step != game.history.size():
		fight_lane = []
		for p in _last_fight:
			fight_lane.append({"a": p["a"], "b": p["b"], "side": p["side"], "done": true})
		fight_lane_step = game.history.size()
		_end_fight_lane.call_deferred(game, fight_lane_step)
	_last_fight = declared

func _end_fight_lane(for_game, step):
	if not is_inside_tree():
		return
	await get_tree().create_timer(BattleFx.duration(last_fx_plan) + 0.2).timeout
	if is_same(game, for_game) and fight_lane_step == step:
		fight_lane = []
		fight_lane_step = -1
		if screen == "combat" and game.history.size() == step:
			_refresh()

# Size of one lane card for n pairs: full width while they fit across the table. With more pairs the cards get
# narrower but keep their height (the picture is cut narrower, the stats and icons stay as big).
func lane_card_size(n):
	var room = _table_w() - 24
	var w = floor(min(LANE_CARD.x, (room - LANE_GAP * max(0, n - 1)) / float(max(1, n))))
	if w >= LANE_CARD_MIN_W:
		return Vector2(w, LANE_CARD.y)
	return Vector2(w, round(w * LANE_CARD.y / LANE_CARD_MIN_W))

# One side's lane: its attacker or blocker for each pair (or an open place), in the shared column order.
# An empty lane shows a faint hint while you can attack or must block.
func _fill_lane(row, side, pairs):
	lane_rows[side] = row
	if pairs.is_empty():
		var hint = ""
		if side == ME and not watching and game.priority == ME and game.phase == "main" and game.can_attack(ME) and selected_hand == -1:
			hint = "DRAG UNITS HERE TO ATTACK"
		if hint != "":
			var l = _add_label(row, hint, 11)
			UITheme.heading(l, 11, Color(UITheme.FAINT, 0.55), 5, 600)
			# one press sends every unit that can attack into the lane (the A key does the same)
			if game.players[ME]["board"].any(func(u): return game.can_be_attacker(u)):
				var all = _bar_button(row, "\u2694  Attack with all", _on_select_all)
				all.name = "AttackAll"
				all.size_flags_vertical = Control.SIZE_SHRINK_CENTER
				UITheme.primary(all)
				all.tooltip_text = "Send every unit that can attack into the lane (key A)"
		return
	var size = lane_card_size(pairs.size())
	for p in pairs:
		var uid = p["a"] if p["side"] == side else p["b"]
		var u = game.find_unit(uid) if uid != -1 else null
		if u != null and u["owner"] == side:
			_unit_slot(row, u, side, size, true, true)
		else:
			var text = ""
			var challenger = -1
			if not p.has("done"):
				text = "UNBLOCKED" if not game.attacks.is_empty() else "OPEN"
				if side == ME and _defending():
					text = "BLOCK HERE"
				elif side == FOE and game.attacks.is_empty() and p["side"] == ME and not challenge_targets(p["a"]).is_empty():
					# across from an attacker that can challenge: pick its enemy from here
					challenger = p["a"]
					text = "NOW TAP AN ENEMY TO CHALLENGE" if selected_unit == challenger else "TAP HERE TO CHALLENGE AN ENEMY"
			var slot = _open_slot(size, text)
			if challenger != -1:
				_challenge_slot(slot, challenger)
			row.add_child(slot)

# The open place across from your Challenger while you line up an attack: tapping it picks that attacker, so the
# next tap on an enemy challenges it.
func _challenge_slot(slot, attacker_uid):
	slot.name = "ChallengeSlot"
	slot.mouse_filter = Control.MOUSE_FILTER_STOP
	slot.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	slot.tooltip_text = "Pick which enemy %s pulls into blocking" % _unit_name(attacker_uid)
	var box = slot.get_theme_stylebox("panel").duplicate()
	box.border_color = Color(1.0, 0.35, 0.25, 0.8 if selected_unit == attacker_uid else 0.45)
	box.set_border_width_all(2)
	slot.add_theme_stylebox_override("panel", box)
	for l in slot.get_children():
		if l is Label:
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			l.add_theme_color_override("font_color", Color(1.0, 0.55, 0.45, 0.85))
	slot.gui_input.connect(func(event):
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
			pick_challenger(attacker_uid))

# Picks your attacker so the next tap on an enemy chooses who it challenges.
func pick_challenger(attacker_uid):
	if game == null or game.priority != ME or not attack_group.has(attacker_uid) or challenge_targets(attacker_uid).is_empty():
		return false
	selected_hand = -1
	selected_unit = attacker_uid
	message = CHALLENGE_HINT
	_refresh()
	return true

# An empty place across from an attacker: nobody blocks it (yet).
func _open_slot(size, text):
	var slot = PanelContainer.new()
	slot.custom_minimum_size = size
	slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box = StyleBoxFlat.new()
	box.bg_color = Color(0.02, 0.03, 0.10, 0.35)
	box.border_color = Color(UITheme.GOLD, 0.22)
	box.set_border_width_all(1)
	box.set_corner_radius_all(10)
	slot.add_theme_stylebox_override("panel", box)
	var label = Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	UITheme.heading(label, 11, Color(UITheme.FAINT, 0.55), 3, 600)
	slot.add_child(label)
	return slot

func _card_widget(parent, info, mark, card_size, compact, callback, detail):
	var w = CardWidget.new()
	w.custom_minimum_size = card_size
	w.size = card_size
	w.setup(info, mark, compact)
	w.pressed.connect(callback)
	w.mouse_entered.connect(func(): _show_inspect(detail, w, info))
	w.mouse_exited.connect(_hide_inspect)
	parent.add_child(w)
	return w

const HAND_REST_Y = 10.0   # top of a resting hand card inside the hand strip
const HAND_LIFT = 70.0     # how far a hovered hand card rises

# The hand is fanned: cards overlap and tilt away from the centre.
func _fill_hand(box):
	var hand = game.players[ME]["hand"]
	# the hand sits low, partly below the screen's edge, like cards held in front of you: a card under the pointer
	# rises all the way out (HAND_LIFT) so it can be read in full
	var holder = Control.new()
	holder.custom_minimum_size = Vector2(0, 96)
	holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(holder)
	hand_holder = holder
	var card_size = Vector2(134, 188) if game.phase != "mulligan" else Vector2(166, 233)
	var avail = _table_w()
	var n = hand.size()
	var step = 142.0 if n <= 1 else min(142.0, (avail - card_size.x - 20) / float(n - 1))
	var total = card_size.x + step * max(0, n - 1)
	var left = max(0.0, (avail - total) / 2.0)
	var mid = (n - 1) / 2.0
	for i in range(n):
		var id = hand[i]
		var mark = "none"
		var info = _with_power_fantasy(_card_info(id), ME)
		if game.phase == "mulligan":
			if mulligan_pick.has(i):
				mark = "committed"
				info["status"] = ["SWAP"]
		elif selected_hand == i:
			mark = "selected"
		elif game.can_play(ME, i) or game.needs_replace(ME, i):
			mark = "playable"
		var w = _card_widget(holder, info, mark, card_size, false, _on_hand.bind(i), CardView.details(game, ME, id))
		var offset = i - mid
		# while choosing a mulligan the hand is lifted to the middle of the empty table
		var rest_y = float(CENTRE_Y - card_size.y / 2 - TABLE_H) if game.phase == "mulligan" else HAND_REST_Y
		w.position = Vector2(left + step * i, rest_y + abs(offset) * abs(offset) * 1.8 - (18 if mark == "selected" else 0))
		w.rotation_degrees = offset * 2.4
		w.lift_home = w.position
		w.lift_rot = w.rotation_degrees
		w.lift_by = HAND_LIFT if game.phase != "mulligan" else 16.0
		w.gui_input.connect(_on_hand_input.bind(i, w))
		hand_widgets.append(w)
		if mark == "none" and game.phase != "mulligan":
			w.dim = true

# ---------- highlighting ----------
func _unit_name(uid):
	var u = game.find_unit(uid)
	return "" if u == null else game.card(u["card"])["name"]

func _is_target(uid):
	if selected_hand == -1:
		return false
	if _replacing() and replace_for["uid"] == -1:
		return game.replace_options(ME).has(uid)
	if _replacing() and uid == replace_for["uid"]:
		return false
	var data = game.card(game.players[ME]["hand"][selected_hand])
	return game.target_options(ME, data, picked_targets.size()).has(uid) and not picked_targets.has(uid)

func _in_combat(uid):
	for a in game.attacks:
		if a["attacker"] == uid or a["blocker"] == uid:
			return true
	return false

func _unit_markers(u):
	var uid = u["uid"]
	var out = []
	for a in game.attacks:
		if a["attacker"] == uid:
			out.append("ATTACKING" if a["blocker"] == -1 else "ATTACKING (blocked)")
		if a["blocker"] == uid:
			out.append("BLOCKING " + _unit_name(a["attacker"]))
	if attack_group.has(uid):
		out.append("WILL ATTACK")
		if attack_group[uid] != -1:
			out.append("challenges " + _unit_name(attack_group[uid]))
	for key in blocks:
		if blocks[key] == uid:
			out.append("WILL BLOCK " + _unit_name(key))
		if key == uid:
			out.append("blocked by " + _unit_name(blocks[key]))
	if _is_target(uid):
		out.append("(replace this)" if _replacing() and replace_for["uid"] == -1 else "(valid target)")
	if picked_targets.has(uid):
		out.append("TARGET %d" % (picked_targets.find(uid) + 1))
	for other in game.players[1 - u["owner"]]["board"]:
		if game.rival_of(other) == u:
			out.append("RIVAL of " + _unit_name(other["uid"]))
	return out

func _unit_mark(u, side):
	var uid = u["uid"]
	if selected_hand != -1:
		if picked_targets.has(uid):
			return "selected"
		return "target" if _is_target(uid) else "none"
	if selected_unit == uid:
		return "selected"
	var my_turn = game.phase != "mulligan" and game.phase != "over" and game.priority == ME
	if my_turn and _defending() and side == FOE and selected_unit != -1 and _can_assign_block(selected_unit, uid):
		return "target"
	if _in_combat(uid) or attack_group.has(uid) or blocks.values().has(uid):
		return "committed"
	if not my_turn:
		return "none"
	if _defending():
		return "playable" if side == ME and _can_block_any(u) else "none"
	if game.can_attack(ME):
		if side == ME:
			return "playable" if game.can_be_attacker(u) else "none"
		if selected_unit != -1 and _can_challenge(selected_unit, uid):
			return "target"
	return "none"

func _can_assign_block(blocker_uid, attacker_uid):
	var b = game.find_unit(blocker_uid)
	var att = game.find_unit(attacker_uid)
	if b == null or att == null:
		return false
	var open = false
	for a in game.attacks:
		if a["blocker"] == blocker_uid:
			return false
		if a["attacker"] == attacker_uid and not a["was_blocked"]:
			open = true
	return open and game.can_block(b, att)

func _can_block_any(u):
	for a in game.attacks:
		if _can_assign_block(u["uid"], a["attacker"]):
			return true
	return false

func _can_challenge(attacker_uid, enemy_uid):
	return attack_group.has(attacker_uid) and can_pull(attacker_uid, enemy_uid)

# Whether your unit could pull enemy_uid into blocking (it has Challenger or the enemy is Vulnerable, the enemy is
# not Titanic and no other attacker of yours has already picked it). The unit need not be in the attack yet.
func can_pull(attacker_uid, enemy_uid):
	var a = game.find_unit(attacker_uid)
	var d = game.find_unit(enemy_uid)
	if a == null or d == null or a["owner"] != ME or d["owner"] != FOE or not game.can_be_pulled(d):
		return false
	for key in attack_group:
		if key != attacker_uid and attack_group[key] == enemy_uid:
			return false
	return game.has_kw(a, "challenger") or game.has_kw(d, "vulnerable")

# The enemies your unit could pull into blocking right now.
func challenge_targets(attacker_uid):
	var out = []
	for d in game.players[FOE]["board"]:
		if can_pull(attacker_uid, d["uid"]):
			out.append(d["uid"])
	return out

const CHALLENGE_HINT = "Pick who it challenges: tap a glowing enemy (or drag your attacker onto it). Tap your attacker again to take it out."

# After your unit joins the attack: a unit that can pull an enemy in stays picked, so the next tap on an enemy
# (or the targeting arrow) chooses who it challenges.
func _offer_challenge(uid):
	if attack_group.has(uid) and attack_group[uid] == -1 and not challenge_targets(uid).is_empty():
		selected_unit = uid
		message = CHALLENGE_HINT
	else:
		selected_unit = -1

# ---------- drag to play and the targeting arrow (aim_layer.gd) ----------
func _on_hand_input(event, i, w):
	if aim == null or watching or game == null or game.phase == "mulligan" or game.priority != ME or _my_choice():
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			aim.press(i, w, event.global_position)
		elif aim.dragging:
			w.accept_event()   # a drop is not also a click
			var act = aim.release(event.global_position)
			if not act.is_empty() and act.has("target") and game.target_specs(game.card(game.players[ME]["hand"][i])).size() > 1:
				# a card with more picks: the drop makes the first one, the rest are clicked
				selected_hand = i
				selected_unit = -1
				picked_targets = []
				_pick_target(act["target"])
			elif not act.is_empty():
				_do(act)
		else:
			aim.pressing = false
	elif event is InputEventMouseMotion and aim.pressing:
		aim.motion(event.global_position)

# What a dragged hand card does: {} when it can't be played now.
func drag_plan(i):
	if game == null or i >= game.players[ME]["hand"].size() or not game.can_play(ME, i):
		return {}
	var data = game.card(game.players[ME]["hand"][i])
	if game.needs_target(data):
		var options = game.target_options(ME, data)
		return {"targeted": true, "valid": func(uid): return options.has(uid)}
	return {"targeted": false, "valid": func(_uid): return false}

func hand_top():
	return hand_holder.get_global_rect().position.y + 10 if is_instance_valid(hand_holder) else 600.0

func drop_zone():
	var row = board_rows[ME]
	if is_instance_valid(row) and is_instance_valid(row.get_parent()):
		return row.get_parent().get_global_rect()
	return Rect2()

# What a hand card would do if played now (on target uid, or -1 for none): CombatPreview.predict_play, cached
# per card and target until the battle changes. Drawn by aim_layer.gd while you aim or drag the card.
var _play_preview_key = ""
var _play_preview = {}
var _play_preview_game = null
func play_preview(index, target = -1):
	if game == null or watching or index < 0:
		return {}
	var key = "%d:%d:%d:%s" % [game.history.size(), index, target, str(picked_targets)]
	if key != _play_preview_key or not is_same(_play_preview_game, game):
		_play_preview_key = key
		_play_preview_game = game
		var act = {"type": "play", "player": ME, "index": index}
		if target != -1:
			act["target"] = target
		_play_preview = {}
		var picks = game.target_specs(game.card(game.players[ME]["hand"][index])).size() if index < game.players[ME]["hand"].size() else 0
		if picks > 1:
			# a multi-target card shows its outcome once the last pick is aimed at
			var all = (picked_targets if index == selected_hand else []) + [target]
			if target != -1 and all.size() == picks:
				act["target"] = all[0]
				act["targets"] = all
				_play_preview = CombatPreview.predict_play(game, ME, act)
		else:
			_play_preview = CombatPreview.predict_play(game, ME, act)
	return _play_preview

# Where the targeting arrow starts and which targets it snaps to: {} for no arrow.
func aim_source():
	if game == null or watching or game.priority != ME or game.phase == "over":
		return {}
	if selected_hand != -1 and selected_hand < hand_widgets.size():
		return {"from": hand_widgets[selected_hand], "valid": _is_target}
	if selected_unit == -1 or not unit_widgets.has(selected_unit):
		return {}
	var valid = Callable()
	if _defending():
		valid = func(uid): return _can_assign_block(selected_unit, uid)
	elif game.can_attack(ME) and attack_group.has(selected_unit):
		valid = func(uid): return _can_challenge(selected_unit, uid)
	else:
		return {}
	for u in game.players[FOE]["board"]:
		if valid.call(u["uid"]):
			return {"from": unit_widgets[selected_unit], "valid": valid}
	return {}

# ---------- input ----------
func _on_inspect(text):
	inspect_text = text
	if is_instance_valid(inspect_label):
		inspect_label.text = text

func _on_hand(i):
	message = ""
	if game.phase == "mulligan":
		if mulligan_pick.has(i):
			mulligan_pick.erase(i)
		else:
			mulligan_pick.append(i)
	elif selected_hand == i:
		selected_hand = -1
		picked_targets = []
	elif game.can_play(ME, i):
		replace_for = {}
		if game.needs_target(game.card(game.players[ME]["hand"][i])):
			selected_hand = i
			selected_unit = -1
			picked_targets = []
		else:
			_do({"type": "play", "player": ME, "index": i})
			return
	elif game.needs_replace(ME, i):
		# A full board: pick one of your own units or landmarks to obliterate for the new card.
		selected_hand = i
		selected_unit = -1
		replace_for = {"hand": i, "uid": -1}
		message = "Your board is full: choose an ally or landmark to replace."
	else:
		selected_hand = -1
		message = game.why_not_playable(ME, i)
	_refresh()

func _on_unit(uid, side):
	if game.phase == "over" or game.phase == "mulligan" or game.priority != ME:
		return
	message = ""
	if selected_hand != -1:
		_pick_target(uid)
		return
	if _defending():
		_click_blocking(uid, side)
	elif game.can_attack(ME):
		_click_attacking(uid, side)
	_refresh()

func _on_landmark(uid):
	if game.phase == "over" or game.priority != ME or selected_hand == -1:
		return
	message = ""
	_pick_target(uid)

func _replacing():
	return selected_hand != -1 and replace_for.get("hand", -2) == selected_hand

func _pick_target(uid):
	if _replacing() and replace_for["uid"] == -1:
		if not game.replace_options(ME).has(uid):
			message = "Choose one of your own units or landmarks to replace."
		elif game.needs_target(game.card(game.players[ME]["hand"][selected_hand])):
			replace_for["uid"] = uid
			message = "Now choose a target."
		else:
			_do({"type": "play", "player": ME, "index": selected_hand, "replace": uid})
			return
		_refresh()
	elif _is_target(uid):
		var picks = game.target_specs(game.card(game.players[ME]["hand"][selected_hand])).size()
		var act = {"type": "play", "player": ME, "index": selected_hand, "target": uid}
		if _replacing():
			act["replace"] = replace_for["uid"]
		if picks <= 1:
			_do(act)
			return
		picked_targets.append(uid)
		if picked_targets.size() >= picks:
			var all = picked_targets.duplicate()
			act["target"] = all[0]
			act["targets"] = all
			_do(act)
		else:
			_refresh()
	else:
		message = "That is not a valid target."
		_refresh()

func _click_blocking(uid, side):
	if side == ME:
		# Clicking an assigned blocker again removes its block.
		for key in blocks.keys():
			if blocks[key] == uid:
				blocks.erase(key)
				selected_unit = -1
				return
		if _can_block_any(game.find_unit(uid)):
			selected_unit = uid
		else:
			selected_unit = -1
			message = "That unit can't block any of these attackers."
	elif selected_unit != -1:
		if _can_assign_block(selected_unit, uid):
			blocks[uid] = selected_unit
			selected_unit = -1
		else:
			message = "That unit can't block this attacker."

# Your unit: the first tap sends it into the attack (and a Challenger stays picked so the next tap on an enemy
# challenges it); tapping an attacker that is not picked picks it again to change its challenge, tapping the picked
# one takes it out of the attack. An enemy: challenged by the picked attacker; tapping its challenged enemy again
# lets that enemy go.
func _click_attacking(uid, side):
	if side == ME:
		if attack_group.has(uid):
			if selected_unit != uid and not challenge_targets(uid).is_empty():
				selected_unit = uid
				message = CHALLENGE_HINT
			else:
				attack_group.erase(uid)
				selected_unit = -1
		elif game.can_be_attacker(game.find_unit(uid)):
			attack_group[uid] = -1
			selected_unit = uid
			if not challenge_targets(uid).is_empty():
				message = CHALLENGE_HINT
	elif selected_unit != -1:
		if attack_group.get(selected_unit, -1) == uid:
			attack_group[selected_unit] = -1
			message = "%s no longer challenges %s." % [_unit_name(selected_unit), _unit_name(uid)]
		elif _can_challenge(selected_unit, uid):
			attack_group[selected_unit] = uid
			message = "%s challenges %s." % [_unit_name(selected_unit), _unit_name(uid)]
			selected_unit = -1
		else:
			message = "Only a Challenger can pull that enemy into blocking."

func _on_confirm_mulligan():
	_do({"type": "mulligan", "player": ME, "indices": mulligan_pick})

func _on_confirm_blocks():
	_do({"type": "block", "player": ME, "blocks": blocks})

func _on_pass():
	_do({"type": "pass", "player": ME})

func _on_select_all():
	for u in game.players[ME]["board"]:
		if game.can_be_attacker(u) and not attack_group.has(u["uid"]):
			attack_group[u["uid"]] = -1
	message = ""
	_refresh()

func _on_clear():
	selected_hand = -1
	picked_targets = []
	selected_unit = -1
	attack_group = {}
	blocks = {}
	message = ""
	_refresh()

func _on_attack():
	var list = []
	for uid in attack_group:
		list.append({"attacker": uid, "challenge": attack_group[uid]})
	_do({"type": "attack", "player": ME, "attackers": list})

# Dev tool hook for tools/anim_frames.gd: the moves that the "fx_combat" scenario animates, one per call.
func fx_demo_step(n):
	var pace = playback_speed()
	profile["settings"]["enemy_pace"] = "instant"
	match n:
		1:
			_do({"type": "pass", "player": ME})
		2:
			game.players[ME]["hand"] = ["base:spark"]
			game.players[ME]["mana"] = 10
			game.priority = ME
			var foe = game.players[FOE]["board"]
			_do({"type": "play", "player": ME, "index": 0, "target": foe[-1]["uid"] if not foe.is_empty() else -1})
		3:
			game.players[ME]["hand"] = ["base:moth"]
			game.players[ME]["mana"] = 10
			game.priority = ME
			_do({"type": "play", "player": ME, "index": 0})
		4, 5:
			# "fx_level_up": Corvin's path finishes on its own (4: flip); Kael's two paths ask for a choice (5)
			if n == 4:
				game.players[ME]["counters"]["enemies_died"] = 4
			else:
				for u in game.players[ME]["board"]:
					if u["card"] == "base:kael":
						u["kills"] = 2
			game.players[ME]["hand"] = ["base:moth"]
			game.players[ME]["mana"] = 10
			game.priority = ME
			_do({"type": "play", "player": ME, "index": 0})
		6:
			_do({"type": "choose", "player": ME, "index": 1})
		7, 8, 9:
			# "fx_juice": a buff, a keyword and Frostbite, each flying from its card to its target
			var mine = game.players[ME]["board"]
			var foe = game.players[FOE]["board"]
			var plays = {7: ["base:tempering_call", mine[0]["uid"] if not mine.is_empty() else -1],
				8: ["base:ward", mine[1]["uid"] if mine.size() > 1 else -1], 9: ["base:chill", foe[-1]["uid"] if not foe.is_empty() else -1]}
			game.players[ME]["hand"] = [plays[n][0]]
			game.players[ME]["mana"] = 10
			game.priority = ME
			_do({"type": "play", "player": ME, "index": 0, "target": plays[n][1]})
		10:
			# everyone attacks; both blockers fall and the last blow ends the battle
			var mine = game.players[ME]["board"]
			var foe = game.players[FOE]["board"]
			game.priority = ME
			game.attacking_player = -1
			game.players[ME]["attack_token"] = true
			var atk = []
			for u in mine:
				atk.append({"attacker": u["uid"]})
			game.apply({"type": "attack", "player": ME, "attackers": atk})
			var blk = {}
			for i in range(min(foe.size(), mine.size() - 1)):
				blk[mine[i]["uid"]] = foe[i]["uid"]
			game.apply({"type": "block", "player": FOE, "blocks": blk})
			_refresh()
		11:
			_do({"type": "pass", "player": ME})
		12, 14:
			# "fx_juice" + volley: a Volley spell (12; the blades fly once both sides pass, 13), then a spell that
			# burns every enemy (14: a bolt to each)
			game.players[ME]["hand"] = ["base:storm_of_edges" if n == 12 else "base:static_burst"]
			game.players[ME]["mana"] = 10
			game.priority = ME
			game.players[FOE]["nexus"] = 20
			_do({"type": "play", "player": ME, "index": 0})
			if not game.stack.is_empty() and game.priority == FOE:
				_do({"type": "pass", "player": FOE})
		13:
			if game.phase == "block" and game.priority == FOE:
				game.apply({"type": "block", "player": FOE, "blocks": {}})
			_do({"type": "pass", "player": ME})
	profile["settings"]["enemy_pace"] = pace

# Dev tool hook for tools/screenshot.gd: puts the UI into a named state.
func _guided_codex_shot(scenario):
	saves.delete_run(PROFILE)
	match scenario:
		"guided_offer":
			profile.erase("tutorials")
			profile.erase("tutorial_prompted")
			profile["adventures"]["started"] = 0
			show_menu()
		"guided_map", "guided_battle", "guided_reward":
			start_guided_tutorial()
			if scenario != "guided_map":
				run.enter("g1")
				show_run()
				game.apply({"type": "mulligan", "player": 0, "indices": []})
				_refresh()
			if scenario == "guided_reward":
				run.state["combat"] = {"seed": 1, "history": []}
				run.finish_combat(0, run.state["nexus"])
				show_run()
		"codex", "codex_boss", "codex_keyword", "codex_beyond":
			menus.show_codex()
			var cs = menus.codex_screen
			match scenario:
				"codex":
					cs.open("cards", "base:kael")
				"codex_boss":
					cs.set_kind("bosses")
					cs.open("bosses", "base:adv_ashen_road/f1")
				"codex_keyword":
					cs.set_kind("keywords")
					cs.open("keywords", "challenger")
				"codex_beyond":
					cs.toggle("sets", "beyond")

func screenshot_setup(scenario):
	if scenario.begins_with("settings_"):   # settings_display, settings_accessibility, ...: one Settings tab
		menus.show_settings()
		menus.settings_screen.set_tab(scenario.trim_prefix("settings_"))
		return
	if scenario.begins_with("guided_") or scenario.begins_with("codex"):   # guided adventure and Codex shots
		_guided_codex_shot(scenario)
		return
	match scenario:
		"tournament_setup", "tournament_bracket", "tournament_rr", "sandbox_setup":
			if scenario == "sandbox_setup":
				show_sandbox()
				sandbox_ui.set_first("random")
				sandbox_ui.set_unshuffled(true)
				sandbox_ui.show()
				return
			var tt = menus.tournament()
			tt.t = null
			menus.battles_tab = "tournament"
			if scenario != "tournament_setup":
				tt.format = "bracket" if scenario == "tournament_bracket" else "round_robin"
				tt.size = 8 if scenario == "tournament_bracket" else 6
				tt.games = 2
				tt.yours = "base:starter_brisa" if scenario == "tournament_bracket" else ""
				tt.seed_value = 12
				tt.t = tt.Tournament.new(db)
				tt.t.start(tt.format, tt.entrants(), {"seed": 12, "games": 2, "best_of": 1})
				tt.t.run_bots()
				if scenario == "tournament_bracket":
					# you win your first match, so the picture shows a bracket in progress
					var i = tt.t.next_match()
					var m = tt.t.state["matches"][i]
					tt.t.record_game(i, m["a"] if tt.t.state["entrants"][m["a"]]["you"] else m["b"])
					tt.t.run_bots()
			menus.show_battles()
		"fx_combat":
			start_game("base:enc_hours", 21)
			_on_confirm_mulligan()
			for p in range(2):
				game.players[p]["board"] = []
				game.players[p]["hand"] = game.players[p]["hand"].slice(0, 4)
			var mine = []
			for id in ["base:brute", "base:duelist", "base:ranger"]:
				mine.append(game.summon(ME, id)["uid"])
			var theirs = []
			for id in ["base:recruit", "base:troll"]:
				theirs.append(game.summon(FOE, id)["uid"])
			game.events.clear()
			game.phase = "main"
			game.priority = ME
			game.attacking_player = -1
			game.players[ME]["attack_token"] = true
			game.apply({"type": "attack", "player": ME, "attackers": [{"attacker": mine[0]}, {"attacker": mine[1]}, {"attacker": mine[2]}]})
			game.apply({"type": "block", "player": FOE, "blocks": {mine[0]: theirs[0], mine[1]: theirs[1]}})
			_refresh()
		"fx_juice":
			# the bigger moments (battle_juice.gd): your Nexus is low (red heartbeat), the enemy's nearly gone
			start_game("base:enc_hours", 21)
			_on_confirm_mulligan()
			for p in range(2):
				game.players[p]["board"] = []
				game.players[p]["hand"] = game.players[p]["hand"].slice(0, 4)
			for id in ["base:brute", "base:duelist", "base:ranger"]:
				game.summon(ME, id)
			for id in ["base:recruit", "base:recruit"]:
				game.summon(FOE, id)
			game.players[ME]["nexus"] = 4
			game.players[FOE]["nexus"] = 5
			game.events.clear()
			game.phase = "main"
			game.priority = ME
			_refresh()
		"fx_level_up", "level_paths":
			# Branching level-ups: Corvin and Kael on the board (fx_demo_step 4-6 level them up)
			start_game("base:enc_hours", 21)
			_on_confirm_mulligan()
			for p in range(2):
				game.players[p]["board"] = []
				game.players[p]["hand"] = game.players[p]["hand"].slice(0, 3)
			for id in ["base:corvin", "base:kael", "base:brute"]:
				game.summon(ME, id)
			for id in ["base:recruit", "base:troll"]:
				game.summon(FOE, id)
			game.events.clear()
			game.phase = "main"
			game.priority = ME
			if scenario == "level_paths":
				# the path choice panel, for a screenshot
				game.players[ME]["board"][1]["kills"] = 2
				game._settle()
			_refresh()
		"combat":
			start_game("base:enc_hours", 21)
			_on_confirm_mulligan()
		"mulligan":
			start_game("base:enc_hours", 21)
		"mythic_combat":
			# Power Fantasy at Mythic: scaled stats in hand and on the board
			profile["settings"]["power_fantasy"] = "base:power_mythic"
			start_game("base:enc_hours", 21)
			_on_confirm_mulligan()
			game.players[ME]["hand"] = ["base:veyra", "base:recruit", "base:troll", "base:bolt"]
			for id in ["base:veyra", "base:brute"]:
				game.summon(ME, id)
			for id in ["base:troll", "base:recruit"]:
				game.summon(FOE, id)
			game.events.clear()
			profile["settings"]["power_fantasy"] = PowerFantasy.NORMAL
			_refresh()
		"battle":
			# the enemy must answer at once here, or the loop below waits on its paced moves
			var pace = playback_speed()
			profile["settings"]["enemy_pace"] = "instant"
			start_game("base:enc_hours", 21)
			_on_confirm_mulligan()
			var bot = AIPlayer.new("midrange")
			var steps = 0
			while steps < 400 and game.phase != "over" and not (game.round_num >= 5 and game.priority == ME and game.phase == "main"):
				steps += 1
				_do(bot.choose(game, ME))
			profile["settings"]["enemy_pace"] = pace
			_refresh()
		"choice", "cards_rules":
			start_game("base:enc_hours", 21)
			_on_confirm_mulligan()
			game.players[ME]["hand"] = ["base:wild_conjuring", "base:haggle", "base:letters_home", "base:colossus", "base:reed_stalker", "base:oathstone_golem"]
			game.players[ME]["gems"] = 10
			game.players[ME]["mana"] = 10
			game.priority = ME
			if scenario == "choice":
				_do({"type": "play", "player": ME, "index": 0})
				_advance()
			else:
				_do({"type": "play", "player": ME, "index": 1})
				_do({"type": "play", "player": ME, "index": 1})
				if game.priority != ME:
					_advance()
				var g = game
				if not g.stack.is_empty():
					g.apply({"type": "pass", "player": FOE})
				_refresh()
		"sandbox", "sandbox_battle":
			show_sandbox()
			sandbox_ui.load_encounter("base:enc_showcase")
			sandbox_ui.config["player"]["board"] = ["base:troll", "base:war_drum"]
			sandbox_ui.config["enemy"]["gems"] = 10
			sandbox_ui.show()
			if scenario == "sandbox_battle":
				sandbox_ui.start()
				_on_confirm_mulligan()
				show_state = false
				_refresh()
		"victory":
			start_game("base:enc_hours", 21)
			_on_confirm_mulligan()
			var bot2 = AIPlayer.new("aggressive")
			var n = 0
			while n < 2000 and game.phase != "over":
				n += 1
				_do(bot2.choose(game, ME))
		"champions":
			progression.add_xp("base:champ_veyra", 2500)
			progression.grant_relic("base:relic_old_tome")
			progression.equip_relic("base:champ_veyra", 0, "base:relic_crimson_vial")
			progression.equip_relic("base:champ_veyra", 1, "base:relic_old_tome")
			menus.show_champions("base:champ_veyra")
		"champion_gameplan":
			progression.add_xp("base:champ_veyra", 2500)
			menus.champion_tab = "gameplan"
			menus.show_champions("base:champ_veyra")
			menus._scroll_to(menus.detail_scroll, screen_root.find_child("GameplanBody", true, false))
		"relic_picker", "level_rewards":
			for rid in ["base:relic_whetstone", "base:relic_ember_coal", "base:relic_sturdy_boots", "base:relic_old_tome"]:
				progression.grant_relic(rid)
			progression.add_xp("base:champ_veyra", 6000)
			progression.equip_relic("base:champ_veyra", 0, "base:relic_ember_coal")
			menus.champion_tab = "relics" if scenario == "relic_picker" else "rewards"
			menus.show_champions("base:champ_veyra")
			if scenario == "relic_picker":
				menus._on_relic_slot("base:champ_veyra", 1)
		"roster":
			progression.add_xp("base:champ_ysolde", 1200)
			menus.show_champions("base:champ_ysolde")
		"astra_roster":
			menus.show_champions("astra_torment:champ_torment_king")
		"astra_stars":
			menus.show_constellation("astra_torment:champ_torment_king")
		"oren_roster":
			menus.show_champions("base:champ_oren")
		"astra_battle":
			show_sandbox()
			sandbox_ui.config["player"]["deck"] = "astra_elight:deck"
			sandbox_ui.config["enemy"]["deck"] = "astra_torment:deck"
			sandbox_ui.config["player"]["hand"] = ["astra_elight:elight_aurelian", "astra_elight:elight_arbiter", "astra_elight:elight_divine_blessing", "base:oren"]
			sandbox_ui.config["player"]["board"] = ["astra_elight:elight_herald", "astra_elight:elight_cathedral"]
			sandbox_ui.config["enemy"]["board"] = ["astra_torment:torment_king", "astra_torment:torment_warden", "base:brisa"]
			sandbox_ui.config["player"]["gems"] = 6
			sandbox_ui.start()
			_on_confirm_mulligan()
			show_state = false
			_refresh()
		"hover":
			screenshot_setup("astra_battle")
			_hover_shot()
		"roster2":
			progression.add_xp("base:champ_velzhar", 1200)
			menus.show_champions("base:champ_velzhar")
		"roster_stars":
			progression.add_currency("fragments:base:champ_tamsin", 200)
			progression.add_currency("star_crystals", 3)
			for n in ["s1", "s2", "s3"]:
				progression.unlock_node("base:const_tamsin", n)
			menus.show_constellation("base:champ_tamsin")
		"adventures":
			menus.show_adventures()
		"cards":
			_clear_screen()
			var flow = HFlowContainer.new()
			flow.add_theme_constant_override("h_separation", 18)
			flow.add_theme_constant_override("v_separation", 18)
			screen_root.add_child(flow)
			for id in ["base:veyra", "base:recruit", "base:bolt", "base:oath_plate", "base:war_drum", "base:frost_colossus", "base:sable", "base:troll"]:
				if db.cards.has(id):
					_card_widget(flow, _card_info(id), "playable" if id == "base:bolt" else "none", Vector2(170, 240), false, func(): pass, "")
			for id in ["base:troll", "base:shieldbearer"]:
				_card_widget(flow, _card_info(id), "none", Vector2(112, 150), true, func(): pass, "")
			_card_widget(flow, {"back": true}, "none", Vector2(112, 150), true, func(): pass, "")
		"cards2":
			_clear_screen()
			var flow2 = HFlowContainer.new()
			flow2.add_theme_constant_override("h_separation", 18)
			flow2.add_theme_constant_override("v_separation", 18)
			screen_root.add_child(flow2)
			for id in ["base:kaito_4", "base:varek", "base:gorm", "base:sorvane", "base:specimen_v_3", "base:grask_3", "base:velzhar",
					"base:legion_soldier", "base:morsel", "base:lab_drone", "base:rift_touch", "base:feast"]:
				_card_widget(flow2, _card_info(id), "none", Vector2(170, 240), false, func(): pass, "")
		"adventures2":
			profile["adventures"]["won"] = 2
			profile["adventures"]["completed"] = {"base:adv_ashen_road": 1}
			menus.show_adventures()
		"adventure_pick":
			menus.show_adventure_champions("base:adv_frostmere")
		"cards3":
			_clear_screen()
			var flow4 = HFlowContainer.new()
			flow4.add_theme_constant_override("h_separation", 18)
			flow4.add_theme_constant_override("v_separation", 18)
			screen_root.add_child(flow4)
			for id in ["base:hessa", "base:mirela", "base:lio", "base:rhoswen", "base:tova", "base:skarn",
					"base:hessa_2", "base:mirela_2", "base:lio_2", "base:rhoswen_2", "base:tova_2", "base:skarn_2"]:
				_card_widget(flow4, _card_info(id), "none", Vector2(170, 240), false, func(): pass, "")
		"library":
			show_cards()
		"tutorials":
			profile["tutorials"] = {"summoning": true}
			menus.show_tutorials()
		"tutorial_battle":
			start_tutorial("summoning")
			tutorial.press_continue(game)
			_refresh()
		"simulation", "simulation_all", "simulation_cards", "simulation_live":
			menus.battles_tab = "sim"
			menus.show_battles()
			var sc = menus.sim_screen
			sc.sides[0] = {"deck": "base:starter_oren", "level": "hard", "style": "aggressive"}
			sc.sides[1] = {"deck": "base:starter_brisa", "level": "normal", "style": "midrange"}
			sc.games = 30 if scenario == "simulation" else 4
			if scenario == "simulation_all":
				sc.view = "all"
			if scenario == "simulation_live":
				sc.games = 200
				sc.run()
				return
			sc.sim = sc.build()
			sc.sim.run_all()
			sc.results_tab = "cards" if scenario == "simulation_cards" else "results"
			menus.show_battles()
		"history", "replay":
			ai_token += 1
			if history.matches.size() < 4:
				var pace = playback_speed()
				profile["settings"]["enemy_pace"] = "instant"
				var bot = AIPlayer.new("aggressive", "normal")
				var games = [["base:starter_oren", "base:starter_brisa", false], ["base:starter_veyra", "base:starter_kael", false],
					["base:starter_hessa", "base:starter_oren", true], ["base:starter_brisa", "base:starter_corvin", false]]
				for i in range(games.size()):
					start_config({"name": "%s vs %s" % [db.decks[games[i][0]]["name"], db.decks[games[i][1]]["name"]], "player": {"deck": games[i][0]},
						"enemy": {"deck": games[i][1], "personality": "midrange", "ai_level": "normal"}, "hotseat": games[i][2], "source": "local"}, 40 + i)
					var guard = 0
					while game.phase != "over" and guard < 3000:
						guard += 1
						var p = game.priority if game.phase != "mulligan" else (0 if not game.players[0]["mulligan_done"] else 1)
						if ai_enabled and p == FOE:
							break
						_do(bot.choose(game, p))
				profile["settings"]["enemy_pace"] = pace
				save_profile()
			if scenario == "history":
				show_history()
			else:
				watch_match(history.matches[1])
				ai_token += 1
				for i in range(int(replay_queue.size() * 0.6)):
					game.apply(replay_queue.pop_front())
				_refresh()
		"deckbuilder", "deckbuilder_edit":
			show_cards()
			cards_ui.set_tab("decks")
			var d = cards_ui.decks
			if scenario == "deckbuilder" and d.my_deck_ids().size() < 3:
				for src in ["base:starter_oren", "base:starter_brisa", "base:starter_veyra"]:
					d.copy_deck(src)
					d.save()
				d.close_editor()
			if scenario == "deckbuilder_edit":
				d.copy_deck("base:starter_oren")
				d.rules.deck["name"] = "Ashmask Tempo"
				d.refresh()
		"local":
			menus.battles_tab = "local"
			menus.show_battles()
			menus.local.decks = ["base:starter_oren", "astra_elight:deck"]
			menus.show_battles()
		"intro":
			menus.show_battles()
			menus.local.decks = ["base:starter_oren", "astra_elight:deck"]
			menus.local.random_seed = false
			menus.local.start()
		"library_detail":
			show_cards()
			cards_ui.filters["kinds"] = ["champion"]
			cards_ui.group_by = "region"
			cards_ui.open("base:oren")
		"frames":
			_clear_screen()
			var flow5 = HFlowContainer.new()
			flow5.add_theme_constant_override("h_separation", 18)
			flow5.add_theme_constant_override("v_separation", 18)
			screen_root.add_child(flow5)
			var picks = {}
			for id in db.content_card_ids():
				var c = db.cards[id]
				var k = "champion" if c.get("champion", false) else c["type"]
				if c.get("token", false) or picks.get(k, []).size() >= (2 if k != "spell" else 3):
					continue
				if not picks.has(k):
					picks[k] = []
				picks[k].append(id)
			for k in ["spell", "unit", "champion", "landmark", "equipment"]:
				for id in picks.get(k, []):
					_card_widget(flow5, _card_info(id), "none", Vector2(170, 240), false, func(): pass, "")
		"idris_roster", "sefa_roster":
			var cid = "base:champ_idris" if scenario == "idris_roster" else "base:champ_sefa"
			progression.add_xp(cid, 1200)
			menus.show_champions(cid)
		"roster3":
			progression.add_xp("base:champ_mirela", 1200)
			menus.show_champions("base:champ_mirela")
		"studio_stars", "studio_map":
			packs_root = "user://shot_packs"
			reload_content()
			show_studio()
			if scenario == "studio_stars":
				studio.select_kind("constellations")
				studio.selected = "base:const_veyra"
				studio.on_duplicate()
				studio.graph_node = "s3"
			else:
				studio.select_kind("adventures")
				studio.selected = "base:adv_ashen_road"
				studio.on_duplicate()
				studio.graph_node = "d1"
			studio.show()
		"settings":
			menus.show_settings()
		"studio_rewards":
			packs_root = "user://shot_packs"
			reload_content()
			show_studio()
			studio.select_kind("economy")
			studio.selected = "base:economy_normal"
			studio.on_duplicate()
			studio.show()
		"studio_items":
			packs_root = "user://shot_packs"
			reload_content()
			show_studio()
			studio.select_kind("items")
			studio.selected = "base:item_ember_heart"
			studio.on_duplicate()
			studio.show()
		"cards_items":
			_clear_screen()
			var flow3 = HFlowContainer.new()
			flow3.add_theme_constant_override("h_separation", 18)
			screen_root.add_child(flow3)
			var a = db.with_item(db.with_item("base:recruit", "base:item_whetstone"), "base:item_swift_greaves")
			var b2 = db.with_item(db.with_item("base:veyra", "base:item_champions_crest"), "base:item_heros_mantle")
			for id in [a, b2, db.with_item("base:bolt", "base:item_echo_rune"), db.with_item("base:pyre", "base:item_quick_gears")]:
				_card_widget(flow3, _card_info(id), "none", Vector2(170, 240), false, func(): pass, "")
		"studio", "studio_rules":
			packs_root = "user://shot_packs"
			reload_content()
			show_studio()
			if scenario == "studio":
				studio.selected = "base:frost_colossus"
				studio.on_duplicate()
			else:
				studio.select_kind("powers")
				studio.on_new()
				studio.working["name"] = "Crimson Resolve"
				studio.working["abilities"] = [{"trigger": "ally_survives_damage", "conditions": [{"type": "damage_is_noncombat"}],
					"effects": [{"op": "buff", "target": "event_unit", "power": 2, "health": 2},
					{"op": "drain", "target": "enemy_nexus", "amount": 3}]}]
				studio.commit()
		"packs":
			packs_root = "user://shot_packs_mgr"
			var pm = PackManager.new(packs_root)
			for id in pm.pack_ids():
				pm.delete_pack(id)
			var wolf = db.cards["base:recruit"].duplicate(true)
			wolf["id"] = "frost_tales:wolf"
			wolf["name"] = "Rime Wolf"
			var bundles = [
				{"id": "frost_tales", "manifest": {"name": "Frost Tales", "version": "1.2.0", "description": "A winter expansion: new followers and a balance pass."},
					"content": {"cards": [wolf]}, "overrides": {"cards": [{"id": "base:recruit", "power": 3}]}},
				{"id": "boss_rush", "manifest": {"name": "Boss Rush Tweaks", "version": "0.3.0", "dependencies": ["base", "frost_tales"],
					"description": "Harder bosses. Needs Frost Tales."}, "content": {}, "overrides": {"cards": [{"id": "base:recruit", "power": 4}]}}]
			for b in bundles:
				b["format"] = "poc-pack"
				var path = "user://shot_exports/%s.json" % b["id"]
				DirAccess.make_dir_recursive_absolute(path.get_base_dir())
				var f = FileAccess.open(path, FileAccess.WRITE)
				f.store_string(JSON.stringify(b))
				f.close()
				pm.import_pack(path)
			pm.backup("frost_tales")
			reload_content()
			show_packs()
			packs_ui.note = "Installed pack boss_rush."
			packs_ui.show()
		"constellation":
			saves.delete_run(PROFILE)
			progression.add_currency("fragments:base:champ_veyra", 120)
			progression.add_currency("star_crystals", 3)
			progression.add_currency("gemstones", 100)
			for n in ["s1", "s2", "s3", "b_blessing"]:
				progression.unlock_node("base:const_veyra", n)
			menus.show_constellation("base:champ_veyra")
		"map_crown", "boss_phase":
			saves.delete_run(PROFILE)
			profile["sandbox"] = true
			start_adventure("base:adv_crown_of_ash", "base:starter_veyra", 42)
			if scenario == "boss_phase":
				run.state["position"] = "j1"
				run.state["completed"] = ["a1", "b1", "c1", "d1", "e1", "f1", "g1", "h1", "i1", "j1"]
				run.enter("k1")
				show_run()
				_on_confirm_mulligan()
				game.players[FOE]["nexus"] = game.players[FOE]["max_nexus"] / 2 + 1
				game.damage_nexus(FOE, 2)
				game._resolve_events()
				_refresh()
		"support_pick", "revive":
			saves.delete_run(PROFILE)
			start_adventure("base:adv_ashen_road", "base:champ_veyra", 42)
			run.state["revives"] = 1
			run.state["rerolls"] = 2
			run.enter("a1")
			if scenario == "revive":
				run.finish_combat(1, 0)
			else:
				run.finish_combat(0, 15)
				run.choose_reward(-1)
				run.enter("b3")
			show_run()
		"draft", "double_pick":
			profile["adventures"]["won"] = 3
			clock_override = 1796342400
			saves.delete_run(PROFILE)
			if scenario == "draft":
				start_mode("base:mode_draft", "base:champ_mirela", 9)
				for i in range(7):
					run.draft_pick(i % 3)
				show_run()
			else:
				menus.show_adventure_champions("", "base:mode_double", "base:champ_hessa")
		"modes", "random_map":
			profile["adventures"]["won"] = 3
			clock_override = 1796342400
			if scenario == "modes":
				modes.record("base:mode_endless")["best"] = {"floor": 4, "won": false, "battles": 11, "champion": "base:champ_orla"}
				modes.record("base:mode_endless")["played"] = 3
				menus.show_modes()
			else:
				saves.delete_run(PROFILE)
				start_mode("base:mode_weekly", "base:champ_veyra", 5)
		"cosmetics", "cosmetics_battle":
			profile["goals"]["achievements"] = ["base:q_a_first", "base:q_a_ten", "base:q_a_strikes250", "base:q_a_b100", "base:q_a_nm1"]
			goals = Goals.new(db, profile, progression)
			if scenario == "cosmetics":
				equip_cosmetic("back_ember")
				menus.show_cosmetics()
			else:
				equip_cosmetic("back_frost")
				equip_cosmetic("board_ember")
				equip_cosmetic("nexus_ember")
				start_game("base:enc_hours", 7)
				game.apply({"type": "mulligan", "player": ME, "indices": []})
				_advance()
		"run_recap", "run_history":
			saves.delete_run(PROFILE)
			start_adventure("base:adv_ashen_road", "base:champ_veyra", 317)
			var picks = db.powers.keys().filter(func(id): return db.powers[id].get("rarity", "") != "").slice(0, 4)
			run.state["powers"] = picks
			RunRecap.add_battle(run.state, {"name": "Roadside Ambush", "type": "normal", "won": true, "rounds": 5, "dealt": 22, "taken": 4, "best_hit": 7, "cards": 11, "kills": 6, "levelups": 1, "plays": {"base:spark": 3}})
			RunRecap.add_battle(run.state, {"name": "The Ashen Warlord", "type": "boss", "won": true, "rounds": 8, "dealt": 30, "taken": 9, "best_hit": 12, "cards": 15, "kills": 8, "levelups": 1, "plays": {"base:spark": 2, "base:recruit": 1}})
			run.state["stats"]["wins"] = 2
			run.state["status"] = "won"
			run.state["xp"] = 600
			show_run()
			if scenario == "run_history":
				end_run()
				menus.battles_tab = "runs"
				menus.show_battles()
				menus.run_history_screen.toggle(int(run_history.runs[0]["time"]))
		"quests":
			profile["goals"] = {}
			goals = Goals.new(db, profile, progression)
			clock_override = 1796342400
			goals.refresh(local_now())
			var fake = {"status": "won", "adventure": "base:adv_ashen_road", "champion_id": "base:champ_veyra", "completed": ["a1", "c2", "f1"],
				"stats": {"wins": 5, "gold_earned": 90, "cards_added": 3, "items_added": 1, "powers_gained": 2}, "supports": ["base:champ_orla"], "relics_found": []}
			for i in range(3):
				goals.record_run(fake, 3, local_now())
			goals.claim(goals.active("daily")[0]) if goals.can_claim(goals.active("daily")[0]) else null
			menus.show_quests()
		"relic_builds":
			for rid in ["base:relic_whetstone", "base:relic_ember_coal", "base:relic_sturdy_boots"]:
				progression.grant_relic(rid)
			progression.add_xp("base:champ_veyra", 6000)
			profile["relic_builds"] = {}
			progression.equip_relic("base:champ_veyra", 0, "base:relic_whetstone")
			progression.equip_relic("base:champ_veyra", 1, "base:relic_sturdy_boots")
			progression.save_relic_build("base:champ_veyra", "Sturdy")
			progression.equip_relic("base:champ_veyra", 1, "base:relic_ember_coal")
			progression.save_relic_build("base:champ_veyra", "Burn")
			menus.champion_tab = "relics"
			menus.show_champions("base:champ_veyra")
		"map", "reward", "shop", "event", "adventure_combat", "item_reward", "support_reward", "support_hover", "midboss_reward", "adventure_end":
			saves.delete_run(PROFILE)
			start_adventure("base:adv_ashen_road", "base:starter_veyra", 42)
			if scenario == "map":
				return
			run.enter("boon0")   # the opening power
			run.choose_reward(0)
			if scenario == "adventure_combat":
				run.enter("a1")
				show_run()
				_on_confirm_mulligan()
				return
			run.state["gold"] = 80
			run.enter("a1")
			run.finish_combat(0, 15)
			if scenario == "adventure_end":   # the results screen after a won run
				run.state["status"] = "won"
				run.state["xp"] = 1400
				run.state["champion_id"] = "base:champ_veyra"
				run.state["relics_found"] = ["base:relic_old_tome"]
			elif scenario == "event":
				run.choose_reward(0)
				run.enter("ally0")
				run.choose_reward(-1)
				run.enter("b2")
			elif scenario == "support_reward" or scenario == "support_hover":
				run.choose_reward(0)
				run.enter("ally0")
				if scenario == "support_hover":   # hover the first support card of the first panel
					profile["settings"]["effects"] = "off"
					show_run()
					var cards = []
					for n in screen_root.find_children("*", "Button", true, false):
						if n is CardWidget and str(n.info.get("id", "")).contains("@"):
							cards.append(n)
					if not cards.is_empty():
						cards[0].mouse_entered.emit()
					return
			elif scenario == "midboss_reward":
				run.choose_reward(0)
				run.enter("ally0")
				run.choose_reward(0)
				run.state["status"] = "map"
				run.state["position"] = "d1"
				run.enter("mid1")
				run.finish_combat(0, 15)
			elif scenario == "item_reward":
				run.choose_reward(0)
				run.state["node"] = "e2"
				run._grant({"choose": "item"})
			elif scenario == "shop":
				run.choose_reward(0)
				run.state["position"] = "c1"
				run.state["completed"] = ["a1", "b1", "c1"]
				run.enter("d1")
			show_run()
