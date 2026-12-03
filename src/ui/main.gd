extends Control
# Placeholder-art UI. It reads engine state and sends actions; it never changes state itself.
const CardDB = preload("res://src/engine/card_db.gd")
const Combat = preload("res://src/engine/combat.gd")
const AIPlayer = preload("res://src/ai/ai_player.gd")
const SaveSystem = preload("res://src/save/save_system.gd")
const CardView = preload("res://src/ui/card_view.gd")
const AdventureRun = preload("res://src/adventure/adventure_run.gd")
const AdventureScreens = preload("res://src/ui/adventure_screens.gd")
const Progression = preload("res://src/progression/progression.gd")
const MenuScreens = preload("res://src/ui/menu_screens.gd")
const UITheme = preload("res://src/ui/ui_theme.gd")
const Starfield = preload("res://src/ui/starfield.gd")
const CardWidget = preload("res://src/ui/card_widget.gd")
const HudWidgets = preload("res://src/ui/hud_widgets.gd")
const StudioScreen = preload("res://src/ui/studio_screen.gd")
const PROFILE = "default"
const ME = 0
const FOE = 1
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
var encounter_id = ""
var seed_used = 0
var selected_hand = -1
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
var menus
var studio = null
var base_db               # base content only; the studio edits on top of this
var packs_root = "user://packs"   # tests point this elsewhere
var content_problems = []
var battle_config = {}    # last battle started outside an adventure, for "Play again"

func _ready():
	theme = UITheme.build()
	var bg = Starfield.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var margin = MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for edge in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		margin.add_theme_constant_override(edge, 14)
	add_child(margin)
	screen_root = margin
	if reload_content() == null:
		_add_label(screen_root, "Content errors: " + str(db.errors))
		return
	saves = SaveSystem.new(save_root)
	profile = saves.load_profile(PROFILE)
	if profile == null:
		profile = saves.new_profile(PROFILE)
	saves.save(PROFILE, profile)
	progression = Progression.new(db, profile)
	adventure_ui = AdventureScreens.new(self)
	menus = MenuScreens.new(self)
	show_menu()

# ---------- content ----------
# Rebuilds the card database from the base pack plus the player's own pack. Entries that fail
# validation are left out and reported. Returns the problem list, or null if base content is broken.
func reload_content() -> Variant:
	var fresh = CardDB.new()
	if not fresh.load_pack("res://content/base"):
		db = fresh
		return null
	var base = CardDB.new()
	base.load_pack("res://content/base")
	content_problems = fresh.load_user_pack("%s/custom" % packs_root)
	db = fresh
	base_db = base
	if progression != null:
		progression.db = db
	if studio != null:
		studio.model.db = base_db
	return content_problems

func show_studio():
	if studio == null:
		studio = StudioScreen.new(self)
	studio.show()

# ---------- menu ----------
func show_menu():
	menus.show_menu()

# ---------- adventure flow ----------
# `who` is a champion id (normal play) or a deck id (tests and sandbox).
func start_adventure(adventure_id, who, seed_value = -1):
	if seed_value < 0:
		seed_value = int(Time.get_unix_time_from_system()) & 0x7fffffff
	if db.champions.has(who) and not progression.is_unlocked(who):
		message = progression.why_locked(who)
		menus.show_adventures()
		return
	run = AdventureRun.new(db)
	if db.champions.has(who):
		run.start(adventure_id, who, seed_value, progression.start_bonuses(who), progression.equipped_relics(who))
	else:
		run.start(adventure_id, who, seed_value)
	profile["adventures"]["started"] += 1
	saves.save(PROFILE, profile)
	save_run()
	show_run()

func resume_adventure():
	var saved = saves.load_run(PROFILE)
	if saved == null:
		show_menu()
		return
	run = AdventureRun.new(db, saved)
	show_run()

func abandon_run():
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
		"event":
			adventure_ui.show_event()
		"won", "lost":
			_apply_run_result()
			adventure_ui.show_end()

# Rebuilds the battle from its seed and replays saved actions, so a battle can be resumed.
func start_run_battle():
	_reset_animation_memory()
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
	ai = AIPlayer.new(cfg["enemy"].get("personality", "midrange"))
	battle_name = cfg["name"]
	encounter_id = ""
	seed_used = run.state["combat"]["seed"]
	screen = "combat"
	recorded = false
	message = ""
	inspect_text = "Hover over any card to see its details."
	_reset_selection()
	_advance()

func _on_battle_done():
	run.finish_combat(game.winner, game.players[ME]["nexus"], game.players[ME]["persist"])
	save_run()
	show_run()

# Applies XP, relics and records once per finished run. The flag is saved with the run,
# so quitting on the results screen and coming back does not apply them twice.
func _apply_run_result():
	if run.state.get("applied", false):
		return
	run.state["result"] = progression.apply_run(run.state)
	run.state["applied"] = true
	saves.save(PROFILE, profile)
	save_run()

func end_run():
	if run != null and run.is_over():
		_apply_run_result()
		saves.delete_run(PROFILE)
	run = null
	show_menu()

# ---------- game flow ----------
func _reset_animation_memory():
	last_health = {}
	last_nexus = [-1, -1]
	seen_units = {}

func start_game(id, seed_value = -1):
	start_config(db.encounters[id], seed_value)
	encounter_id = id

# Starts a battle from any encounter-shaped config (studio playtests use this directly).
func start_config(enc, seed_value = -1):
	_reset_animation_memory()
	encounter_id = ""
	battle_config = enc
	if seed_value < 0:
		seed_value = int(Time.get_unix_time_from_system()) & 0x7fffffff
	seed_used = seed_value
	run = null
	battle_name = enc.get("name", "Battle")
	game = Combat.new(db, seed_value)
	game.setup(enc)
	ai = AIPlayer.new(enc["enemy"].get("personality", "midrange"))
	screen = "combat"
	recorded = false
	message = ""
	inspect_text = "Hover over any card to see its details."
	_reset_selection()
	_advance()

func _reset_selection():
	selected_hand = -1
	selected_unit = -1
	mulligan_pick = []
	attack_group = {}
	blocks = {}

func _ai_must_act():
	if game.phase == "over" or game.error != "":
		return false
	if game.phase == "mulligan":
		return not game.players[FOE]["mulligan_done"]
	return game.priority == FOE

func _advance():
	var guard = 0
	while _ai_must_act() and guard < 100:
		guard += 1
		var action = ai.choose(game, FOE)
		if not game.apply(action):
			message = "AI produced an illegal action: " + str(action)
			break
	if game.phase == "over" and not recorded:
		recorded = true
		if game.winner == ME:
			profile["wins"] += 1
		elif game.winner == FOE:
			profile["losses"] += 1
		saves.save(PROFILE, profile)
	if run != null:
		run.record_combat(game.history)
		save_run()
	_refresh()

func _do(action):
	if game.apply(action):
		message = ""
		_reset_selection()
	else:
		message = "That action is not legal right now."
		selected_hand = -1
	_advance()

# ---------- widgets ----------
func _clear_screen():
	for child in screen_root.get_children():
		child.hide()
		child.queue_free()

func _add_label(parent, text, font_size = 15, color = TEXT_COLOR):
	var l = Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	parent.add_child(l)
	return l

func _add_button(parent, text, callback):
	var b = Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(130, 38)
	b.pressed.connect(callback)
	parent.add_child(b)
	return b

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

func _refresh():
	if screen != "combat":
		return
	_clear_screen()
	var columns = HBoxContainer.new()
	columns.add_theme_constant_override("separation", 12)
	screen_root.add_child(columns)
	var table = VBoxContainer.new()
	table.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	table.add_theme_constant_override("separation", 6)
	columns.add_child(table)
	var sidebar = VBoxContainer.new()
	sidebar.custom_minimum_size.x = 270
	columns.add_child(sidebar)
	_build_table(table)
	_build_sidebar(sidebar)
	_remember_state()
	render_count += 1

func _build_table(box):
	_player_bar(box, FOE)
	_fill_board(_board_zone(box), FOE)
	var middle = HBoxContainer.new()
	middle.custom_minimum_size.y = 52
	middle.add_theme_constant_override("separation", 10)
	box.add_child(middle)
	var info = VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 0)
	middle.add_child(info)
	_add_label(info, "%s   -   Round %d" % [battle_name, game.round_num], 13, DIM_COLOR)
	_add_label(info, _prompt(), 16, PROMPT_COLOR)
	var stack_text = _stack_line()
	if stack_text.strip_edges() != "":
		_add_label(info, stack_text, 12, Color(0.75, 0.6, 1.0))
	var controls = HBoxContainer.new()
	controls.alignment = BoxContainer.ALIGNMENT_END
	controls.add_theme_constant_override("separation", 8)
	controls.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	middle.add_child(controls)
	_build_controls(controls)
	_fill_board(_board_zone(box), ME)
	_player_bar(box, ME)
	_fill_hand(box)

func _player_bar(box, side):
	var pl = game.players[side]
	var row = HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	box.add_child(row)
	var orb = HudWidgets.nexus(pl["nexus"], pl["max_nexus"], side == FOE)
	row.add_child(orb)
	if last_nexus[side] > pl["nexus"]:
		_float_number(orb, "-%d" % (last_nexus[side] - pl["nexus"]), Color(1.0, 0.4, 0.4))
	elif last_nexus[side] != -1 and last_nexus[side] < pl["nexus"]:
		_float_number(orb, "+%d" % (pl["nexus"] - last_nexus[side]), Color(0.5, 1.0, 0.5))
	var col = VBoxContainer.new()
	col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(col)
	var who = "ENEMY" if side == FOE else "YOU"
	var title = _add_label(col, who + ("   -   ATTACK TOKEN" if pl["attack_token"] else ""), 14, PROMPT_COLOR if pl["attack_token"] else TEXT_COLOR)
	title.autowrap_mode = TextServer.AUTOWRAP_OFF
	col.add_child(HudWidgets.mana(pl["mana"], pl["gems"], pl["spell_mana"]))
	var facts = _add_label(col, "Mana %d/%d   Spell mana %d   Hand %d   Deck %d" % [pl["mana"], pl["gems"], pl["spell_mana"],
		pl["hand"].size(), pl["deck"].size()], 12, DIM_COLOR)
	facts.autowrap_mode = TextServer.AUTOWRAP_OFF

func _board_zone(box):
	var panel = PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UITheme.box(Color(0.05, 0.05, 0.11, 0.55), Color(0.35, 0.30, 0.50, 0.6), 1, 14))
	panel.custom_minimum_size.y = 166
	box.add_child(panel)
	var row = HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 10)
	panel.add_child(row)
	return row

func _float_number(parent, text, color):
	var f = HudWidgets.floating(text, color)
	f.position = Vector2(parent.custom_minimum_size.x / 2 - 14, 0)
	parent.add_child(f)

func _remember_state():
	last_health = {}
	for p in range(2):
		last_nexus[p] = game.players[p]["nexus"]
		for u in game.players[p]["board"]:
			last_health[u["uid"]] = game.health_of(u)
			seen_units[u["uid"]] = true

func _card_info(id):
	var data = db.cards[id]
	var out = {"id": id, "name": data["name"], "cost": data["cost"], "kind": CardView.kind_of(data), "type": data["type"],
		"keywords": _kw_names(data.get("keywords", [])), "text": data.get("text", "")}
	if data["type"] in ["unit", "equipment"]:
		out["power"] = data["power"]
		out["health"] = data["health"]
	if data["type"] == "spell":
		out["subtitle"] = data["speed"].capitalize() + " spell"
	if data.has("countdown"):
		out["countdown"] = data["countdown"]
	return out

func _kw_names(list):
	var out = []
	for kw in list:
		out.append(db.keywords[kw]["name"] if db.keywords.has(kw) else kw)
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
		"damaged": u["damage"] > 0, "keywords": _kw_names(game.keywords_of(u)), "status": status, "text": data.get("text", "")}

func _build_sidebar(box):
	var details = PanelContainer.new()
	box.add_child(details)
	var dv = VBoxContainer.new()
	details.add_child(dv)
	_add_label(dv, "CARD DETAILS", 12, DIM_COLOR)
	var detail_scroll = ScrollContainer.new()
	detail_scroll.custom_minimum_size.y = 300
	detail_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	dv.add_child(detail_scroll)
	inspect_label = _add_label(detail_scroll, inspect_text, 13)
	inspect_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var logs = PanelContainer.new()
	logs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(logs)
	var lv = VBoxContainer.new()
	logs.add_child(lv)
	_add_label(lv, "BATTLE LOG (newest first)", 12, DIM_COLOR)
	var log_scroll = ScrollContainer.new()
	log_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	log_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	lv.add_child(log_scroll)
	var log_label = _add_label(log_scroll, _log_text(), 12)
	log_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_add_label(box, "Seed %d" % seed_used, 11, DIM_COLOR)
	_add_button(box, "Save and quit to menu" if run != null else "Leave to main menu", show_menu)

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
	if game.phase == "over":
		if game.winner == 2:
			return "DRAW"
		return "VICTORY!" if game.winner == ME else "DEFEAT"
	if game.phase == "mulligan":
		return "Mulligan: click any cards you want to swap, then confirm."
	if game.priority != ME:
		return "Waiting for the enemy."
	if selected_hand != -1:
		return "Choose a target (blue border) for %s." % game.card(game.players[ME]["hand"][selected_hand])["name"]
	if _defending():
		return "Enemy attack! Click your unit, then the attacker it should block."
	if not game.stack.is_empty():
		return "A spell is waiting. Respond with a green card, or let it resolve."
	if game.phase == "combat_response":
		return "Blocks are set. Play a combat spell, or start the fight."
	if game.can_attack(ME):
		return "Your turn: play a green card, choose attackers, or pass."
	return "Your turn: play a green card, or pass."

func _pass_text():
	if not game.stack.is_empty():
		return "Let spell resolve"
	if game.phase == "combat_response":
		return "Fight!"
	if game.phase == "block":
		return "OK"
	return "End round" if game.passes >= 1 else "Pass"

func _build_controls(row):
	if game.phase == "over" and run != null:
		_add_button(row, "Continue adventure" if game.winner == ME else "See results", _on_battle_done)
		return
	if game.phase == "over":
		_add_button(row, "Play again", start_config.bind(battle_config))
		if studio != null and (battle_name.begins_with("Playtest") or encounter_id.begins_with("custom:")):
			_add_button(row, "Back to studio", show_studio)
		_add_button(row, "Main menu", show_menu)
		return
	if game.phase == "mulligan":
		var keep = "Keep this hand" if mulligan_pick.is_empty() else "Swap %d card(s)" % mulligan_pick.size()
		_add_button(row, keep, _on_confirm_mulligan)
		return
	if game.priority != ME:
		return
	if selected_hand != -1:
		_add_button(row, "Cancel", _on_clear)
		return
	if _defending():
		var text = "No blocks" if blocks.is_empty() else "Confirm %d block(s)" % blocks.size()
		_add_button(row, text, _on_confirm_blocks)
	else:
		_add_button(row, _pass_text(), _on_pass)
	if game.can_attack(ME):
		var attack = _add_button(row, "Attack with %d" % attack_group.size(), _on_attack)
		attack.disabled = attack_group.is_empty()
		_add_button(row, "Select all attackers", _on_select_all)
	if not blocks.is_empty() or not attack_group.is_empty():
		_add_button(row, "Clear", _on_clear)

func _fill_board(row, side):
	var pl = game.players[side]
	if pl["board"].is_empty() and pl["landmarks"].is_empty():
		var empty = _add_label(row, "(enemy board is empty)" if side == FOE else "(your board is empty)", 13, DIM_COLOR)
		empty.autowrap_mode = TextServer.AUTOWRAP_OFF
	for u in pl["board"]:
		var w = _card_widget(row, _unit_info(u), _unit_mark(u, side), Vector2(112, 150), true,
			_on_unit.bind(u["uid"], side), CardView.unit_details(game, u))
		if last_health.has(u["uid"]) and last_health[u["uid"]] > game.health_of(u):
			_float_number(w, "-%d" % (last_health[u["uid"]] - game.health_of(u)), Color(1.0, 0.4, 0.4))
		if not seen_units.has(u["uid"]):
			w.scale = Vector2(0.5, 0.5)
			w.modulate.a = 0.0
			var t = w.create_tween().set_parallel(true)
			t.tween_property(w, "scale", Vector2.ONE, 0.18)
			t.tween_property(w, "modulate:a", 1.0, 0.18)
	for l in pl["landmarks"]:
		var info = _card_info(l["card"])
		info["countdown"] = l["countdown"]
		info.erase("cost")
		if _is_target(l["uid"]):
			info["status"] = ["(valid target)"]
		_card_widget(row, info, "target" if _is_target(l["uid"]) else "none", Vector2(112, 150), true,
			_on_landmark.bind(l["uid"]), CardView.details(game, side, l["card"]))

func _card_widget(parent, info, mark, card_size, compact, callback, detail):
	var w = CardWidget.new()
	w.custom_minimum_size = card_size
	w.size = card_size
	w.setup(info, mark, compact)
	w.pressed.connect(callback)
	w.mouse_entered.connect(_on_inspect.bind(detail))
	parent.add_child(w)
	return w

# The hand is fanned: cards overlap and tilt away from the centre.
func _fill_hand(box):
	var hand = game.players[ME]["hand"]
	var holder = Control.new()
	holder.custom_minimum_size = Vector2(0, 196)
	holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_child(holder)
	var card_size = Vector2(128, 180)
	var avail = 1280 - 2 * 14 - 270 - 12
	var n = hand.size()
	var step = 136.0 if n <= 1 else min(136.0, (avail - card_size.x - 20) / float(n - 1))
	var total = card_size.x + step * max(0, n - 1)
	var left = max(0.0, (avail - total) / 2.0)
	var mid = (n - 1) / 2.0
	for i in range(n):
		var id = hand[i]
		var mark = "none"
		var info = _card_info(id)
		if game.phase == "mulligan":
			if mulligan_pick.has(i):
				mark = "committed"
				info["status"] = ["SWAP"]
		elif selected_hand == i:
			mark = "selected"
		elif game.can_play(ME, i):
			mark = "playable"
		var w = _card_widget(holder, info, mark, card_size, false, _on_hand.bind(i), CardView.details(game, ME, id))
		var offset = i - mid
		w.position = Vector2(left + step * i, 10 + abs(offset) * abs(offset) * 1.6 - (12 if mark == "selected" else 0))
		w.rotation_degrees = offset * 2.2
		if mark == "none" and game.phase != "mulligan":
			w.dim = true

# ---------- highlighting ----------
func _unit_name(uid):
	var u = game.find_unit(uid)
	return "" if u == null else game.card(u["card"])["name"]

func _is_target(uid):
	if selected_hand == -1:
		return false
	var data = game.card(game.players[ME]["hand"][selected_hand])
	return game.target_options(ME, data).has(uid)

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
		out.append("(valid target)")
	return out

func _unit_mark(u, side):
	var uid = u["uid"]
	if selected_hand != -1:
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
	var a = game.find_unit(attacker_uid)
	var d = game.find_unit(enemy_uid)
	if a == null or d == null or not attack_group.has(attacker_uid):
		return false
	for key in attack_group:
		if key != attacker_uid and attack_group[key] == enemy_uid:
			return false
	return game.has_kw(a, "challenger") or game.has_kw(d, "vulnerable")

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
	elif game.can_play(ME, i):
		if game.needs_target(game.card(game.players[ME]["hand"][i])):
			selected_hand = i
			selected_unit = -1
		else:
			_do({"type": "play", "player": ME, "index": i})
			return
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

func _pick_target(uid):
	if _is_target(uid):
		_do({"type": "play", "player": ME, "index": selected_hand, "target": uid})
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

func _click_attacking(uid, side):
	if side == ME:
		if attack_group.has(uid):
			attack_group.erase(uid)
			selected_unit = -1
		elif game.can_be_attacker(game.find_unit(uid)):
			attack_group[uid] = -1
			selected_unit = uid
	elif selected_unit != -1:
		if _can_challenge(selected_unit, uid):
			attack_group[selected_unit] = uid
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

# Dev tool hook for tools/screenshot.gd: puts the UI into a named state.
func screenshot_setup(scenario):
	match scenario:
		"combat":
			start_game("base:enc_hours", 21)
			_on_confirm_mulligan()
		"battle":
			start_game("base:enc_hours", 21)
			_on_confirm_mulligan()
			var bot = AIPlayer.new("midrange")
			var steps = 0
			while steps < 400 and game.phase != "over" and not (game.round_num >= 5 and game.priority == ME and game.phase == "main"):
				steps += 1
				_do(bot.choose(game, ME))
		"champions":
			progression.add_xp("base:champ_veyra", 2500)
			progression.grant_relic("base:relic_old_tome")
			progression.equip_relic("base:champ_veyra", 0, "base:relic_crimson_vial")
			progression.equip_relic("base:champ_veyra", 1, "base:relic_old_tome")
			menus.show_champions("base:champ_veyra")
		"adventures":
			menus.show_adventures()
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
		"constellation":
			saves.delete_run(PROFILE)
			progression.add_currency("fragments:base:champ_veyra", 120)
			progression.add_currency("star_crystals", 3)
			progression.add_currency("gemstones", 100)
			for n in ["s1", "s2", "s3", "b_blessing"]:
				progression.unlock_node("base:const_veyra", n)
			menus.show_constellation("base:champ_veyra")
		"map", "reward", "shop", "event", "adventure_combat":
			saves.delete_run(PROFILE)
			start_adventure("base:adv_ashen_road", "base:starter_veyra", 42)
			if scenario == "map":
				return
			if scenario == "adventure_combat":
				run.enter("a1")
				show_run()
				_on_confirm_mulligan()
				return
			run.state["gold"] = 80
			run.enter("a1")
			run.finish_combat(0, 15)
			if scenario == "event":
				run.choose_reward(0)
				run.enter("b2")
			elif scenario == "shop":
				run.choose_reward(0)
				run.state["position"] = "c1"
				run.state["completed"] = ["a1", "b1", "c1"]
				run.enter("d1")
			show_run()
