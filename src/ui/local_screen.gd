extends RefCounted
# Play local: any two decks against each other, vs the AI (with a difficulty and style) or hotseat
# (you play both sides on one screen). Decks are picked from searchable tiles, or left as a random deck.
const LazyList = preload("res://src/ui/lazy_list.gd")
const UITheme = preload("res://src/ui/ui_theme.gd")
const Vocab = preload("res://src/content/vocabulary.gd")

const LEVELS = [["easy", "Easy"], ["normal", "Normal"], ["hard", "Hard"]]
const RANDOM = ""   # a side with no deck picked gets a random one when the battle starts

var ui
var mode = "bot"               # "bot" or "hotseat"
var level = "normal"
var style = "midrange"
var decks = [RANDOM, RANDOM]
var search = ["", ""]
var show_all = false
var random_seed = true
var seed_value = 1

func _init(main_ui):
	ui = main_ui

func show(page):
	var top = PanelContainer.new()
	page.add_child(top)
	var row = HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	top.add_child(row)
	var mode_col = VBoxContainer.new()
	row.add_child(mode_col)
	UITheme.caption(ui._add_label(mode_col, "MODE", 12))
	var modes = HBoxContainer.new()
	modes.add_theme_constant_override("separation", 8)
	mode_col.add_child(modes)
	UITheme.chip(ui._add_button(modes, "Vs bot", set_mode.bind("bot")), mode == "bot")
	UITheme.chip(ui._add_button(modes, "Hotseat", set_mode.bind("hotseat")), mode == "hotseat")
	if mode == "bot":
		var bot_col = VBoxContainer.new()
		row.add_child(bot_col)
		UITheme.caption(ui._add_label(bot_col, "BOT", 12))
		var lv = HBoxContainer.new()
		lv.add_theme_constant_override("separation", 4)
		bot_col.add_child(lv)
		for l in LEVELS:
			var b = ui._add_button(lv, l[1], set_level.bind(l[0]))
			b.custom_minimum_size = Vector2(78, 34)
			UITheme.chip(b, level == l[0])
		var style_col = VBoxContainer.new()
		row.add_child(style_col)
		UITheme.caption(ui._add_label(style_col, "STYLE", 12))
		var pick = OptionButton.new()
		pick.add_theme_font_override("font", ThemeDB.fallback_font)
		for i in range(Vocab.PERSONALITIES.size()):
			pick.add_item(Vocab.PERSONALITIES[i].capitalize())
			if Vocab.PERSONALITIES[i] == style:
				pick.select(i)
		pick.item_selected.connect(func(i): style = Vocab.PERSONALITIES[i])
		pick.custom_minimum_size = Vector2(150, 34)
		style_col.add_child(pick)
	else:
		ui._add_label(row, "You play both sides. The screen turns to whoever has to act.", 13, UITheme.DIM).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var spacer = Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(spacer)
	var all = CheckButton.new()
	all.text = "Show all decks"
	all.button_pressed = show_all
	all.add_theme_font_override("font", ThemeDB.fallback_font)
	all.toggled.connect(func(on): show_all = on; ui.menus.show_battles())
	all.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(all)
	var sides = HBoxContainer.new()
	sides.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sides.add_theme_constant_override("separation", 14)
	page.add_child(sides)
	for side in range(2):
		_side_panel(sides, side)
	var bottom = PanelContainer.new()
	page.add_child(bottom)
	var brow = HBoxContainer.new()
	brow.add_theme_constant_override("separation", 12)
	bottom.add_child(brow)
	var rs = CheckButton.new()
	rs.text = "Random seed"
	rs.button_pressed = random_seed
	rs.add_theme_font_override("font", ThemeDB.fallback_font)
	rs.toggled.connect(func(on): random_seed = on; ui.menus.show_battles())
	brow.add_child(rs)
	if not random_seed:
		var sb = SpinBox.new()
		sb.min_value = 1
		sb.max_value = 2147483647
		sb.value = seed_value
		sb.value_changed.connect(func(v): seed_value = int(v))
		brow.add_child(sb)
	var gap = Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	brow.add_child(gap)
	var go = ui._add_button(brow, "Start", start)
	UITheme.primary(go)
	go.custom_minimum_size = Vector2(160, 44)

func _side_panel(parent, side):
	var panel = PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(panel)
	var v = VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	panel.add_child(v)
	var head = HBoxContainer.new()
	v.add_child(head)
	var t = ui._add_label(head, "PLAYER %d" % (side + 1) if side == 0 or mode == "hotseat" else "BOT", 20)
	UITheme.heading(t, 20, UITheme.GOLD, 3, 700)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var chosen = decks[side]
	ui._add_label(head, "Random deck" if chosen == RANDOM else ui.db.decks.get(chosen, {}).get("name", chosen), 13, UITheme.GOOD)
	var find = LineEdit.new()
	find.placeholder_text = "Search decks"
	find.text = search[side]
	find.clear_button_enabled = true
	find.text_submitted.connect(func(txt): search[side] = txt; ui.menus.show_battles())
	find.text_changed.connect(func(txt): if txt == "": search[side] = ""; ui.menus.show_battles())
	v.add_child(find)
	var scroll = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.custom_minimum_size.y = 300
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(scroll)
	var grid = GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	scroll.add_child(grid)
	_deck_tile(grid, side, RANDOM)
	for id in deck_ids(search[side]):
		# Built when it scrolls into view: there are hundreds of decks (LazyList).
		LazyList.slot(grid, Vector2(250, 92), func(slot): _deck_tile(slot, side, id), true)

# A deck tile: its champions' art side by side, the deck name and card count. Gold when picked.
func _deck_tile(grid, side, id):
	var b = Button.new()
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.clip_contents = true
	b.pressed.connect(pick_deck.bind(side, id))
	var on = decks[side] == id
	var style = UITheme.glow_box(Color(0.10, 0.09, 0.12, 0.95) if id == RANDOM else Color(0.03, 0.05, 0.14, 0.95),
		UITheme.GOLD if on else UITheme.LINE_BRIGHT, Color(UITheme.GOLD, 0.35) if on else Color(0, 0, 0, 0.4), 2 if on else 1, 8, 10 if on else 4)
	for st in ["normal", "pressed", "hover", "hover_pressed", "focus"]:
		b.add_theme_stylebox_override(st, style)
	b.custom_minimum_size = Vector2(250, 92)
	grid.add_child(b)
	if id == RANDOM:
		b.text = "?\nRANDOM DECK"
		var f = UITheme.display(700, 3)
		if f != null:
			b.add_theme_font_override("font", f)
		b.add_theme_font_size_override("font_size", 15)
		b.add_theme_color_override("font_color", UITheme.GOLD)
		return
	var champs = champions_in(id).slice(0, 2)
	for i in range(champs.size()):
		var art = ui.CardWidget.new()
		var info = ui._card_info(champs[i])
		info["art_only"] = true
		art.setup(info)
		art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var share = 1.0 / champs.size()
		art.anchor_left = share * i
		art.anchor_right = share * (i + 1)
		art.anchor_top = 0
		art.anchor_bottom = 1
		art.offset_left = 3 if i == 0 else 0
		art.offset_right = -3 if i == champs.size() - 1 else 0
		art.offset_top = 3
		art.offset_bottom = -3
		art.modulate = Color(1, 1, 1, 0.75)
		b.add_child(art)
	var deck = ui.db.decks[id]
	var name = ui._add_label(b, str(deck.get("name", id)).to_upper(), 15, UITheme.TEXT)
	UITheme.heading(name, 15, UITheme.TEXT, 2, 700)
	name.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	name.add_theme_constant_override("outline_size", 5)
	name.autowrap_mode = TextServer.AUTOWRAP_OFF
	name.clip_text = true
	name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name.position = Vector2(10, 46)
	name.size = Vector2(230, 22)
	# a long deck name is written smaller so all of it shows on the tile (down to 10 px, then it ends in "...")
	var name_font = name.get_theme_font("font")
	var name_fs = UITheme.fs(15)
	while name_fs > 10 and name_font != null and name_font.get_string_size(name.text, HORIZONTAL_ALIGNMENT_LEFT, -1, name_fs).x > 228:
		name_fs -= 1
	name.add_theme_font_size_override("font_size", name_fs)
	b.tooltip_text = str(deck.get("name", id))
	name.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var n = 0
	for c in deck.get("cards", {}):
		n += int(deck["cards"][c])
	var facts = ui._add_label(b, "%d cards" % n, 12, UITheme.DIM)
	facts.autowrap_mode = TextServer.AUTOWRAP_OFF
	facts.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	facts.add_theme_constant_override("outline_size", 4)
	facts.position = Vector2(10, 68)
	facts.mouse_filter = Control.MOUSE_FILTER_IGNORE

# Decks to offer: by default only decks with a champion in them; "Show all decks" adds every deck.
func deck_ids(text = ""):
	var out = []
	var want = str(text).strip_edges().to_lower()
	for id in ui.db.decks:
		var deck = ui.db.decks[id]
		if deck.get("cards", {}).is_empty():
			continue
		if not show_all and (champions_in(id).is_empty() or deck.get("format", "") == "enemy"):
			continue
		if want != "" and not str(deck.get("name", id)).to_lower().contains(want):
			continue
		out.append(id)
	out.sort_custom(func(a, b): return str(ui.db.decks[a].get("name", a)) < str(ui.db.decks[b].get("name", b)))
	return out

func champions_in(id):
	var out = []
	for c in ui.db.decks.get(id, {}).get("cards", {}):
		if ui.db.cards.has(c) and ui.db.cards[c].get("champion", false) and not out.has(c):
			out.append(c)
	return out

# ---------- actions ----------
func set_mode(m):
	mode = m
	ui.menus.show_battles()

func set_level(l):
	level = l
	ui.menus.show_battles()

func pick_deck(side, id):
	decks[side] = id
	ui.menus.show_battles()

# The battle config: the chosen (or random) decks, the bot's level and style, hotseat or not.
func build_config(seed_used):
	var rng = RandomNumberGenerator.new()
	rng.seed = seed_used
	var pool = deck_ids()
	if pool.is_empty():
		show_all = true
		pool = deck_ids()
	var chosen = []
	for side in range(2):
		chosen.append(decks[side] if decks[side] != RANDOM and ui.db.decks.has(decks[side]) else pool[rng.randi_range(0, pool.size() - 1)])
	var names = [ui.db.decks[chosen[0]].get("name", chosen[0]), ui.db.decks[chosen[1]].get("name", chosen[1])]
	var cfg = {"name": "%s vs %s" % names, "player": {"deck": chosen[0]},
		"enemy": {"deck": chosen[1], "personality": style, "ai_level": level}, "hotseat": mode == "hotseat", "source": "local"}
	return cfg

func start():
	var s = seed_value if not random_seed else (int(Time.get_unix_time_from_system() * 1000.0) & 0x7fffffff)
	var cfg = build_config(s)
	ui.intro = {"names": ["Player 1", "Player 2" if mode == "hotseat" else "Bot (%s)" % level.capitalize()],
		"decks": [cfg["player"]["deck"], cfg["enemy"]["deck"]]}
	ui.start_config(cfg, s)
