extends Control
# Functional placeholder UI. It only reads engine state and sends actions.
const CardDB = preload("res://src/engine/card_db.gd")
const Combat = preload("res://src/engine/combat.gd")
const AIPlayer = preload("res://src/ai/ai_player.gd")
const SaveSystem = preload("res://src/save/save_system.gd")
const ME = 0
const FOE = 1

var db
var game
var ai
var saves
var profile
var root_box
var selected_hand = -1
var mulligan_pick = []
var attack_group = {}   # attacker uid -> challenged uid or -1
var blocks = {}         # attacker uid -> blocker uid
var selected_unit = -1
var recorded = false
var message = ""

func _ready():
	var bg = ColorRect.new()
	bg.color = Color(0.07, 0.06, 0.09)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var scroll = ScrollContainer.new()
	scroll.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(scroll)
	root_box = VBoxContainer.new()
	root_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(root_box)
	db = CardDB.new()
	if not db.load_pack("res://content/base"):
		_label("Content errors: " + str(db.errors))
		return
	saves = SaveSystem.new()
	profile = saves.load_profile("default")
	if profile == null:
		profile = saves.new_profile("default")
	_new_game()

func _new_game():
	var enc = db.encounters["base:enc_pit"]
	var seed_value = int(Time.get_unix_time_from_system()) & 0x7fffffff
	game = Combat.new(db, seed_value)
	game.setup(enc)
	ai = AIPlayer.new(enc["enemy"].get("personality", "midrange"))
	recorded = false
	message = "Seed %d. Pick cards to replace, then confirm." % seed_value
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
		saves.save("default", profile)
	_refresh()

func _do(action):
	if game.apply(action):
		message = ""
		_reset_selection()
	else:
		message = "That action is not legal right now."
		selected_hand = -1
	_advance()

# ---------- rendering ----------
func _label(text):
	var l = Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	root_box.add_child(l)

func _row(title):
	_label(title)
	var h = HFlowContainer.new()
	h.custom_minimum_size.y = 90
	root_box.add_child(h)
	return h

func _button(parent, text, callback, tip = ""):
	var b = Button.new()
	b.text = text
	b.tooltip_text = tip
	b.custom_minimum_size = Vector2(150, 40)
	b.pressed.connect(callback)
	parent.add_child(b)

func _card_tip(card_id):
	var c = db.cards[card_id]
	return "%s\n%s\n%s" % [c["name"], ", ".join(PackedStringArray(c.get("keywords", []))), c.get("text", "")]

func _unit_text(u):
	var t = "%s\n%d | %d" % [db.cards[u["card"]]["name"], game.power_of(u), game.health_of(u)]
	for kw in u["keywords"] + u["keywords_temp"]:
		t += "\n" + kw
	if u["frozen"]:
		t += "\nfrostbitten"
	if u["stunned"]:
		t += "\nstunned"
	for a in game.attacks:
		if a["attacker"] == u["uid"]:
			t += "\nATTACKING #%d" % u["uid"]
		if a["blocker"] == u["uid"]:
			t += "\nBLOCKING #%d" % a["attacker"]
	if attack_group.has(u["uid"]):
		t += "\n[will attack]"
		if attack_group[u["uid"]] != -1:
			t += "\nchallenges #%d" % attack_group[u["uid"]]
	for key in blocks:
		if blocks[key] == u["uid"]:
			t += "\n[will block #%d]" % key
	if selected_unit == u["uid"]:
		t = "> " + t
	return "#%d %s" % [u["uid"], t]

func _hud(p, who):
	var pl = game.players[p]
	return "%s  Nexus %d | Mana %d/%d (+%d spell) | Hand %d | Deck %d%s" % [who, pl["nexus"], pl["mana"],
		pl["gems"], pl["spell_mana"], pl["hand"].size(), pl["deck"].size(),
		" | ATTACK TOKEN" if pl["attack_token"] else ""]

func _refresh():
	for child in root_box.get_children():
		child.queue_free()
	_label("Round %d   Phase: %s   Profile: %d wins / %d losses" % [game.round_num, game.phase,
		profile["wins"], profile["losses"]])
	_label(_hud(FOE, "ENEMY"))
	var foe_row = _row("Enemy board")
	for u in game.players[FOE]["board"]:
		_button(foe_row, _unit_text(u), _on_unit.bind(u["uid"], FOE), _card_tip(u["card"]))
	if not game.stack.is_empty():
		var names = []
		for item in game.stack:
			names.append(db.cards[item["card"]]["name"])
		_label("Spell stack: " + ", ".join(PackedStringArray(names)))
	var my_row = _row("Your board")
	for u in game.players[ME]["board"]:
		_button(my_row, _unit_text(u), _on_unit.bind(u["uid"], ME), _card_tip(u["card"]))
	_label(_hud(ME, "YOU"))
	var hand = _row("Your hand (hover for text)")
	for i in range(game.players[ME]["hand"].size()):
		var c = db.cards[game.players[ME]["hand"][i]]
		var t = "%s\n%d mana" % [c["name"], c["cost"]]
		t += "\n%d | %d" % [c["power"], c["health"]] if c["type"] == "unit" else "\n%s spell" % c["speed"]
		if mulligan_pick.has(i):
			t += "\n[replace]"
		if selected_hand == i:
			t = "> " + t
		_button(hand, t, _on_hand.bind(i), _card_tip(c["id"]))
	var controls = _row(message)
	if game.phase == "over":
		_label("DRAW" if game.winner == 2 else ("VICTORY" if game.winner == ME else "DEFEAT"))
		_button(controls, "Play again", _new_game)
	elif game.phase == "mulligan":
		_button(controls, "Confirm mulligan", func(): _do({"type": "mulligan", "player": ME, "indices": mulligan_pick}))
	elif game.priority == ME:
		if game.phase == "block" and game.stack.is_empty() and game.attacking_player == FOE:
			_label("Select your unit, then the attacker it should block.")
			_button(controls, "Confirm blocks", func(): _do({"type": "block", "player": ME, "blocks": blocks}))
		else:
			_button(controls, "Pass / OK", func(): _do({"type": "pass", "player": ME}))
		if game.can_attack(ME):
			_label("Click your units to attack. For Challenger, then click an enemy unit.")
			_button(controls, "Attack", _on_attack)
	_button(controls, "Clear selection", _on_clear)
	_label("Combat log\n" + "\n".join(PackedStringArray(game.log_lines.slice(-12))))
	if game.error != "":
		_label("ENGINE ERROR: " + game.error)

# ---------- input ----------
func _on_hand(i):
	if game.phase == "mulligan":
		if mulligan_pick.has(i):
			mulligan_pick.erase(i)
		else:
			mulligan_pick.append(i)
	elif game.can_play(ME, i):
		if db.cards[game.players[ME]["hand"][i]].has("target"):
			selected_hand = i
			message = "Choose a target."
		else:
			_do({"type": "play", "player": ME, "index": i})
			return
	else:
		message = "You cannot play that card now."
	_refresh()

func _on_unit(uid, side):
	if selected_hand != -1:
		_do({"type": "play", "player": ME, "index": selected_hand, "target": uid})
		return
	if game.phase == "block" and game.attacking_player == FOE:
		if side == ME:
			selected_unit = uid
		elif selected_unit != -1:
			var b = game.find_unit(selected_unit)
			if b != null and game.can_block(b, game.find_unit(uid)):
				for key in blocks.keys():
					if blocks[key] == selected_unit:
						blocks.erase(key)
				blocks[uid] = selected_unit
			selected_unit = -1
	elif game.can_attack(ME):
		if side == ME:
			if attack_group.has(uid):
				attack_group.erase(uid)
				selected_unit = -1
			elif game.can_be_attacker(game.find_unit(uid)):
				attack_group[uid] = -1
				selected_unit = uid
		elif selected_unit != -1 and attack_group.has(selected_unit):
			var a = game.find_unit(selected_unit)
			if game.has_kw(a, "challenger") or game.has_kw(game.find_unit(uid), "vulnerable"):
				attack_group[selected_unit] = uid
	_refresh()

func _on_clear():
	_reset_selection()
	_refresh()

func _on_attack():
	var list = []
	for uid in attack_group:
		list.append({"attacker": uid, "challenge": attack_group[uid]})
	_do({"type": "attack", "player": ME, "attackers": list})
