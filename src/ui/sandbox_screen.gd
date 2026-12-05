extends RefCounted
# Sandbox: a battle lab (any decks, starting hands, boards, mana, Nexus, powers, seed, AI or hotseat) and a
# separate sandbox profile with everything unlocked. Nothing here touches normal progression.
const UITheme = preload("res://src/ui/ui_theme.gd")
const Vocab = preload("res://src/content/vocabulary.gd")

var ui
var tab = "lab"
var config = {}
var seed_value = 1
var hotseat = false

func _init(main_ui):
	ui = main_ui
	reset_config()

func db():
	return ui.db

func reset_config():
	config = {"name": "Sandbox battle", "sandbox": true,
		"player": {"deck": "base:starter_veyra", "nexus": 20, "powers": [], "hand": [], "board": []},
		"enemy": {"deck": "base:deck_kael", "nexus": 20, "powers": [], "hand": [], "board": [], "personality": "midrange"}}
	for side in ["player", "enemy"]:
		if not db().decks.has(config[side]["deck"]):
			config[side]["deck"] = db().decks.keys()[0]

func load_encounter(id):
	var enc = db().encounters[id].duplicate(true)
	for side in ["player", "enemy"]:
		for key in ["powers", "hand", "board"]:
			if not enc[side].has(key):
				enc[side][key] = []
	enc["sandbox"] = true
	enc["name"] = "Sandbox: " + enc["name"]
	config = enc

# The battle config actually started: empty optional fields are dropped.
func battle_config():
	var c = config.duplicate(true)
	c["hotseat"] = hotseat
	for side in ["player", "enemy"]:
		for key in ["hand", "board", "powers"]:
			if c[side].get(key, []).is_empty():
				c[side].erase(key)
		if int(c[side].get("gems", 0)) == 0:
			c[side].erase("gems")
	if str(c.get("first", 0)) == "0":
		c.erase("first")
	return c

# Who attacks first in round 1: you, the opponent, or the seed decides.
const FIRST = [[0, "You"], [1, "Opponent"], ["random", "Random (seed)"]]

func first_index():
	var f = config.get("first", 0)
	for i in range(FIRST.size()):
		if str(FIRST[i][0]) == str(f):
			return i
	return 0

func set_first(value):
	config["first"] = value

# Unshuffled decks: both sides draw in list order.
func unshuffled():
	return config["player"].get("no_shuffle", false)

func set_unshuffled(on):
	for side in ["player", "enemy"]:
		if on:
			config[side]["no_shuffle"] = true
		else:
			config[side].erase("no_shuffle")

func start():
	ui.show_tools = true
	ui.start_config(battle_config(), seed_value)

# ---------- screen ----------
func show():
	ui.screen = "sandbox"
	var page = ui.menus._header("Sandbox")
	var tabs = HBoxContainer.new()
	page.add_child(tabs)
	for t in [["lab", "Battle lab"], ["profile", "Sandbox profile"]]:
		UITheme.tab(ui._add_button(tabs, t[1], func(): tab = t[0]; show()), tab == t[0]).custom_minimum_size = Vector2(0, 36)
	if tab == "profile":
		_profile_tab(page)
	else:
		_lab_tab(page)
	ui.render_count += 1

func _profile_tab(page):
	var panel = PanelContainer.new()
	page.add_child(panel)
	var v = VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	panel.add_child(v)
	var on = ui.PROFILE == "sandbox"
	UITheme.heading(ui._add_label(v, "SANDBOX PROFILE IS ON" if on else "YOUR NORMAL PROFILE IS ON", 20), 20, UITheme.GOLD if on else UITheme.TEXT, 3, 700)
	ui._add_label(v, "The sandbox profile is a separate save. Every champion and relic is unlocked, all constellation stars are active, currencies are unlimited, any relic combination can be equipped and champion levels can be set directly on the Champions screen. Adventures played here never change your normal progress.", 14)
	var row = HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	v.add_child(row)
	if on:
		UITheme.primary(ui._add_button(row, "Back to my profile", func(): ui.use_profile("default"); show()))
	else:
		UITheme.primary(ui._add_button(row, "Use the sandbox profile", func(): ui.use_profile("sandbox"); show()))
	ui._add_button(row, "Champions", func(): ui.menus.show_champions())
	ui._add_button(row, "Adventures", func(): ui.menus.show_adventures())

func _lab_tab(page):
	var top = HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	page.add_child(top)
	ui._add_label(top, "Start from", 13, UITheme.DIM)
	var preset = OptionButton.new()
	preset.add_theme_font_override("font", ThemeDB.fallback_font)
	preset.add_item("(choose a battle)")
	preset.set_item_metadata(0, "")
	var ids = db().encounters.keys()
	ids.sort()
	for id in ids:
		preset.add_item(db().encounters[id]["name"])
		preset.set_item_metadata(preset.item_count - 1, id)
	preset.item_selected.connect(func(i):
		if preset.get_item_metadata(i) != "":
			load_encounter(preset.get_item_metadata(i))
			show())
	top.add_child(preset)
	ui._add_button(top, "Clear setup", func(): reset_config(); show())
	var cols = HBoxContainer.new()
	cols.add_theme_constant_override("separation", 14)
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(cols)
	_side(cols, "player", "YOU (BOTTOM)")
	_side(cols, "enemy", "OPPONENT (TOP)")
	var bottom = HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 12)
	page.add_child(bottom)
	ui._add_label(bottom, "Seed", 13, UITheme.DIM)
	var seed_box = SpinBox.new()
	seed_box.max_value = 2147483647
	seed_box.value = seed_value
	seed_box.value_changed.connect(func(v): seed_value = int(v))
	bottom.add_child(seed_box)
	ui._add_button(bottom, "Random seed", func(): seed_value = randi() & 0x7fffffff; show())
	var hs = CheckBox.new()
	hs.text = "I play both sides (hotseat)"
	hs.button_pressed = hotseat
	hs.toggled.connect(func(on): hotseat = on)
	bottom.add_child(hs)
	var setup_row = HBoxContainer.new()
	setup_row.add_theme_constant_override("separation", 12)
	page.add_child(setup_row)
	page.move_child(setup_row, bottom.get_index())
	ui._add_label(setup_row, "Attacks first", 13, UITheme.DIM)
	var first = OptionButton.new()
	first.add_theme_font_override("font", ThemeDB.fallback_font)
	for f in FIRST:
		first.add_item(f[1])
	first.selected = first_index()
	first.item_selected.connect(func(i): set_first(FIRST[i][0]))
	setup_row.add_child(first)
	var order = CheckBox.new()
	order.text = "Decks in list order (no shuffle)"
	order.tooltip_text = "Each deck is drawn in the order it is listed, top card first, so a battle can be set up exactly"
	order.button_pressed = unshuffled()
	order.toggled.connect(set_unshuffled)
	setup_row.add_child(order)
	var gap = Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bottom.add_child(gap)
	UITheme.primary(ui._add_button(bottom, "Start battle", start)).custom_minimum_size.x = 180

func _side(cols, side, title):
	var s = config[side]
	var panel = PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_child(panel)
	var scroll = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel.add_child(scroll)
	var v = VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 6)
	scroll.add_child(v)
	UITheme.heading(ui._add_label(v, title, 16), 16, UITheme.GOLD, 3, 700)
	var deck_ids = db().decks.keys()
	deck_ids.sort()
	_pick(v, "Deck", deck_ids, s.get("deck", ""), func(x): s["deck"] = x; s.erase("cards"), func(id): return db().decks[id]["name"])
	_spin(v, "Nexus health", s, "nexus", 1, 200, 20)
	_spin(v, "Mana gems at round 1 (0 = normal)", s, "gems", 0, 10, 0)
	_spin(v, "Spell mana", s, "spell_mana", 0, 3, 0)
	if side == "enemy":
		_pick(v, "AI style", Vocab.PERSONALITIES, s.get("personality", "midrange"), func(x): s["personality"] = x, func(x): return x.capitalize())
		_pick(v, "AI level", Vocab.AI_LEVELS, s.get("ai_level", "normal"), func(x): s["ai_level"] = x, func(x): return x.capitalize())
	var card_ids = db().content_card_ids()
	card_ids.sort_custom(func(a, b): return db().cards[a]["name"] < db().cards[b]["name"])
	var board_ids = card_ids.filter(func(id): return db().cards[id]["type"] in ["unit", "landmark"])
	_list(v, "Starting hand", s, "hand", card_ids, func(id): return db().cards[id]["name"], 10)
	_list(v, "Starting board", s, "board", board_ids, func(id): return db().cards[id]["name"], 6)
	var power_ids = db().powers.keys() + db().relics.keys()
	power_ids.sort()
	_list(v, "Powers and relics", s, "powers", power_ids, func(id): return db().ability_source(id)["name"], 20)

func _row(v, label):
	var row = HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	v.add_child(row)
	var l = ui._add_label(row, label, 13, UITheme.DIM)
	l.custom_minimum_size.x = 220
	return row

func _pick(v, label, ids, current, on_pick, name_of):
	var row = _row(v, label)
	var pick = OptionButton.new()
	pick.fit_to_longest_item = false
	pick.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pick.add_theme_font_override("font", ThemeDB.fallback_font)
	for i in range(ids.size()):
		pick.add_item(name_of.call(ids[i]))
		pick.set_item_metadata(i, ids[i])
	pick.select(max(0, ids.find(current)))
	if str(current) != "" and not ids.has(current) and not ids.is_empty():
		on_pick.call(ids[0])   # the picked entry is gone (its pack was disabled or deleted): use what is shown
	pick.item_selected.connect(func(i): on_pick.call(pick.get_item_metadata(i)))
	row.add_child(pick)

func _spin(v, label, s, key, lo, hi, default):
	var row = _row(v, label)
	var spin = SpinBox.new()
	spin.min_value = lo
	spin.max_value = hi
	spin.value = int(s.get(key, default))
	spin.value_changed.connect(func(x): s[key] = int(x))
	row.add_child(spin)

func _list(v, label, s, key, ids, name_of, limit):
	var list = s.get(key, [])
	s[key] = list
	# Drop picks whose content is gone (a pack was disabled or deleted since they were chosen).
	for i in range(list.size() - 1, -1, -1):
		if not ids.has(list[i]):
			list.remove_at(i)
	var row = _row(v, label)
	var names = []
	for id in list:
		names.append(name_of.call(id))
	var shown = ui._add_label(row, ", ".join(PackedStringArray(names)) if not names.is_empty() else "(none)", 12)
	shown.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	shown.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if not list.is_empty():
		ui._add_button(row, "Clear", func(): list.clear(); show()).custom_minimum_size = Vector2(60, 30)
	var add_row = _row(v, "")
	var pick = OptionButton.new()
	pick.fit_to_longest_item = false
	pick.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pick.add_theme_font_override("font", ThemeDB.fallback_font)
	pick.add_item("(add one)")
	pick.set_item_metadata(0, "")
	# The choices (every card, or every power and relic: over a thousand) are added when the list first opens:
	# six such lists filled at once made the Battle lab slow to open.
	var fill = func():
		if pick.item_count > 1:
			return
		for id in ids:
			pick.add_item(name_of.call(id))
			pick.set_item_metadata(pick.item_count - 1, id)
	pick.get_popup().about_to_popup.connect(fill)
	pick.set_meta("fill", fill)   # tools that pick by index fill it first
	pick.item_selected.connect(func(i):
		var id = pick.get_item_metadata(i)
		if id != "" and list.size() < limit:
			list.append(id)
			show())
	pick.disabled = list.size() >= limit
	add_row.add_child(pick)
