extends Control
# Placeholder-art UI. It reads engine state and sends actions; it never changes state itself.
const CardDB = preload("res://src/engine/card_db.gd")
const Combat = preload("res://src/engine/combat.gd")
const AIPlayer = preload("res://src/ai/ai_player.gd")
const SaveSystem = preload("res://src/save/save_system.gd")
const CardView = preload("res://src/ui/card_view.gd")
const AdventureRun = preload("res://src/adventure/adventure_run.gd")
const AdventureScreens = preload("res://src/ui/adventure_screens.gd")
const PROFILE = "default"
const ME = 0
const FOE = 1
const CARD_WIDTH = 140
const TEXT_COLOR = Color(0.92, 0.90, 0.95)
const DIM_COLOR = Color(0.62, 0.58, 0.72)
const PROMPT_COLOR = Color(1.0, 0.88, 0.55)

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

func _ready():
	var bg = ColorRect.new()
	bg.color = Color(0.07, 0.06, 0.09)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var margin = MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for edge in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		margin.add_theme_constant_override(edge, 14)
	add_child(margin)
	screen_root = margin
	db = CardDB.new()
	if not db.load_pack("res://content/base"):
		_add_label(screen_root, "Content errors: " + str(db.errors))
		return
	saves = SaveSystem.new(save_root)
	profile = saves.load_profile(PROFILE)
	if profile == null:
		profile = saves.new_profile(PROFILE)
	adventure_ui = AdventureScreens.new(self)
	show_menu()

# ---------- menu ----------
func show_menu():
	screen = "menu"
	_clear_screen()
	var box = VBoxContainer.new()
	box.add_theme_constant_override("separation", 16)
	screen_root.add_child(box)
	_add_label(box, "PATH OF CHAMPIONS - Offline Edition", 30, PROMPT_COLOR)
	var adv_rec = profile["adventures"]
	_add_label(box, "Battles: %d wins / %d losses    |    Adventures: %d won / %d lost" % [profile["wins"], profile["losses"],
		adv_rec["won"], adv_rec["lost"]])
	_build_adventure_menu(box)
	_add_label(box, "Single battles:", 20)
	var ids = db.encounters.keys()
	ids.sort()
	ids.reverse()
	for id in ids:
		var enc = db.encounters[id]
		var mine = db.decks[enc["player"]["deck"]]
		var theirs = db.decks[enc["enemy"]["deck"]]
		var text = "%s\nYou: %s (%s)      Enemy: %s (%s)\n%s" % [enc["name"], mine["name"],
			db.cards[mine["champion"]]["name"], theirs["name"], db.cards[theirs["champion"]]["name"],
			enc.get("description", "")]
		var b = _add_button(box, text, start_game.bind(id))
		b.custom_minimum_size = Vector2(0, 100)
	_add_label(box, "All cards are original placeholders. Relics, champion levels and the content studio are not built yet.", 13, DIM_COLOR)
	render_count += 1

func _build_adventure_menu(box):
	run = null
	_add_label(box, "Adventures:", 20)
	var saved = saves.load_run(PROFILE)
	if saved != null and db.adventures.has(saved.get("adventure", "")):
		var adv = db.adventures[saved["adventure"]]
		var champ = db.cards[saved["champion"]]["name"] if db.cards.has(saved.get("champion", "")) else "?"
		var row = HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		box.add_child(row)
		var b = _add_button(row, "Continue: %s as %s    (Nexus %d/%d, %d gold)" % [adv["name"], champ, saved["nexus"],
			saved["max_nexus"], saved["gold"]], resume_adventure)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size.y = 56
		_add_button(row, "Abandon run", abandon_run)
		return
	var ids = db.adventures.keys()
	ids.sort()
	for id in ids:
		var adv = db.adventures[id]
		_add_label(box, "%s  (difficulty %d)  -  %s" % [adv["name"], int(adv.get("difficulty", 1)), adv.get("description", "")], 15)
		var row = HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		box.add_child(row)
		for deck_id in adv["champions"]:
			var deck = db.decks[deck_id]
			var b = _add_button(row, "Start as %s\n%s, %d cards" % [db.cards[deck["champion"]]["name"], deck["name"],
				db.deck_list(deck_id).size()], start_adventure.bind(id, deck_id))
			b.custom_minimum_size = Vector2(260, 56)

# ---------- adventure flow ----------
func start_adventure(adventure_id, deck_id, seed_value = -1):
	if seed_value < 0:
		seed_value = int(Time.get_unix_time_from_system()) & 0x7fffffff
	run = AdventureRun.new(db)
	run.start(adventure_id, deck_id, seed_value)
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
			adventure_ui.show_end()

# Rebuilds the battle from its seed and replays saved actions, so a battle can be resumed.
func start_run_battle():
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
	run.finish_combat(game.winner, game.players[ME]["nexus"])
	save_run()
	show_run()

# Records the finished run on the profile and removes its save.
func end_run():
	if run != null and run.is_over():
		var rec = profile["adventures"]
		if run.state["status"] == "won":
			rec["won"] += 1
			rec["completed"][run.state["adventure"]] = rec["completed"].get(run.state["adventure"], 0) + 1
		else:
			rec["lost"] += 1
		saves.save(PROFILE, profile)
		saves.delete_run(PROFILE)
	run = null
	show_menu()

# ---------- game flow ----------
func start_game(id, seed_value = -1):
	encounter_id = id
	if seed_value < 0:
		seed_value = int(Time.get_unix_time_from_system()) & 0x7fffffff
	seed_used = seed_value
	var enc = db.encounters[id]
	run = null
	battle_name = enc["name"]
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
func _refresh():
	if screen != "combat":
		return
	_clear_screen()
	var columns = HBoxContainer.new()
	columns.add_theme_constant_override("separation", 14)
	screen_root.add_child(columns)
	var scroll = ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	columns.add_child(scroll)
	var table = VBoxContainer.new()
	table.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(table)
	var sidebar = VBoxContainer.new()
	sidebar.custom_minimum_size.x = 290
	columns.add_child(sidebar)
	_build_table(table)
	_build_sidebar(sidebar)
	render_count += 1

func _build_table(box):
	_add_label(box, "%s   -   Round %d" % [battle_name, game.round_num], 19, PROMPT_COLOR)
	_add_label(box, _status_line(FOE, "ENEMY"))
	_fill_board(_add_strip(box, 148), FOE)
	_add_label(box, _prompt(), 16, PROMPT_COLOR)
	var controls = HBoxContainer.new()
	controls.custom_minimum_size.y = 38
	box.add_child(controls)
	_build_controls(controls)
	_add_label(box, _stack_line(), 13, DIM_COLOR)
	_fill_board(_add_strip(box, 148), ME)
	_add_label(box, _status_line(ME, "YOU"))
	_fill_hand(_add_strip(box, 180))

func _build_sidebar(box):
	_add_label(box, "CARD DETAILS", 13, DIM_COLOR)
	var detail_scroll = ScrollContainer.new()
	detail_scroll.custom_minimum_size.y = 330
	detail_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(detail_scroll)
	inspect_label = _add_label(detail_scroll, inspect_text, 13)
	inspect_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_add_label(box, "COMBAT LOG (newest first)", 13, DIM_COLOR)
	var log_scroll = ScrollContainer.new()
	log_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	log_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(log_scroll)
	var log_label = _add_label(log_scroll, _log_text(), 13)
	log_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_add_label(box, "Seed %d" % seed_used, 12, DIM_COLOR)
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
		_add_button(row, "Play again", start_game.bind(encounter_id))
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
		var kind = "champion" if game.is_champion(u) else "unit"
		_add_card(row, CardView.unit_face(game, u, _unit_markers(u)), kind, _unit_mark(u, side), 148,
			_on_unit.bind(u["uid"], side), CardView.unit_details(game, u))
	for l in pl["landmarks"]:
		var markers = ["(valid target)"] if _is_target(l["uid"]) else []
		_add_card(row, CardView.landmark_face(game, l, markers), "landmark", "target" if _is_target(l["uid"]) else "none",
			148, _on_landmark.bind(l["uid"]), CardView.details(game, side, l["card"]))

func _fill_hand(row):
	for i in range(game.players[ME]["hand"].size()):
		var id = game.players[ME]["hand"][i]
		var text = CardView.face(db, id)
		var mark = "none"
		if game.phase == "mulligan":
			if mulligan_pick.has(i):
				mark = "committed"
				text = "SWAP\n" + text
		elif selected_hand == i:
			mark = "selected"
		elif game.can_play(ME, i):
			mark = "playable"
		var b = _add_card(row, text, CardView.kind_of(db.cards[id]), mark, 180, _on_hand.bind(i), CardView.details(game, ME, id))
		if mark == "none" and game.phase != "mulligan":
			b.modulate = Color(0.70, 0.70, 0.74)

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
