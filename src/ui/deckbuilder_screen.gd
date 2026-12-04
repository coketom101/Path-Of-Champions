extends RefCounted
# Deckbuilder (the Decks tab of the Cards screen): your own decks as tiles, a New deck button, copying any
# deck to start from, deck codes to share, and an editor with the card pool on the left and the deck on the
# right (counts, mana curve, card list). Decks are saved to your own pack ("custom"), so they show up in
# Play local, Simulation and the studio straight away. The rules live in src/content/deck_rules.gd.
const UITheme = preload("res://src/ui/ui_theme.gd")
const DeckRules = preload("res://src/content/deck_rules.gd")
const CardLibrary = preload("res://src/content/card_library.gd")
const StudioModel = preload("res://src/studio/studio_model.gd")
const Validator = preload("res://src/content/validator.gd")

const POOL_MAX = 150
const POOL_CARD = Vector2(118, 165)
const KIND_CHIPS = [["champion", "Champions"], ["unit", "Units"], ["spell", "Spells"], ["landmark", "Landmarks"], ["equipment", "Equipment"]]

var ui
var editing = ""            # deck id being edited ("" = the deck list); a new deck has no id until saved
var is_new = false
var rules = null            # DeckRules for the deck being edited
var filters = {"text": "", "costs": [], "kinds": []}
var note = ""
var code = ""               # last exported deck code (shown so it can be copied)
var import_text = ""
var start_from = ""         # deck to copy for a new deck
var confirm_delete = ""
var pool_ids = []           # what the pool showed last (tests read it)
var _own_model = null
var _deck_holder = null
var _badges = {}            # card id -> Label on its pool card

func _init(main_ui):
	ui = main_ui

# The studio's model when the studio is open (so both edit the same pack), else our own.
func model():
	if ui.studio != null:
		return ui.studio.model
	if _own_model == null:
		_own_model = StudioModel.new(ui.db, ui.packs_root)
	return _own_model

func my_deck_ids():
	var ids = model().pack["decks"].keys()
	ids.sort_custom(func(a, b): return str(model().pack["decks"][a].get("name", a)).to_lower() < str(model().pack["decks"][b].get("name", b)).to_lower())
	return ids

func show(page):
	if editing != "" or is_new:
		_editor(page)
	else:
		_list(page)

# ---------- deck list ----------
func _list(page):
	var bar = PanelContainer.new()
	page.add_child(bar)
	var row = HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	bar.add_child(row)
	var nb = ui._add_button(row, "New deck", new_deck)
	UITheme.primary(nb)
	nb.custom_minimum_size = Vector2(150, 40)
	ui._add_label(row, "or copy", 13, UITheme.DIM).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var pick = OptionButton.new()
	pick.add_theme_font_override("font", ThemeDB.fallback_font)
	pick.custom_minimum_size = Vector2(240, 36)
	pick.fit_to_longest_item = false
	var sources = copy_sources()
	pick.add_item("Pick a deck to copy")
	for i in range(sources.size()):
		pick.add_item(str(ui.db.decks[sources[i]].get("name", sources[i])))
	pick.item_selected.connect(func(i): if i > 0: copy_deck(sources[i - 1]))
	row.add_child(pick)
	var spacer = Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(spacer)
	var code_in = LineEdit.new()
	code_in.placeholder_text = "Paste a deck code"
	code_in.text = import_text
	code_in.custom_minimum_size = Vector2(260, 36)
	code_in.text_changed.connect(func(t): import_text = t)
	code_in.text_submitted.connect(func(t): import_text = t; import_deck())
	row.add_child(code_in)
	ui._add_button(row, "Import", import_deck)
	if note != "":
		ui._add_label(page, note, 14, UITheme.GOLD)
	var scroll = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	page.add_child(scroll)
	var grid = GridContainer.new()
	grid.columns = 3
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	scroll.add_child(grid)
	var ids = my_deck_ids()
	if ids.is_empty():
		ui._add_label(page, "You have no decks of your own yet. Start a new one, copy a starter deck, or paste a deck code.", 15, UITheme.DIM)
	for id in ids:
		_tile(grid, id)

# Decks you can copy: every loaded deck with cards that isn't already yours, decks with champions first.
func copy_sources():
	var out = []
	for id in ui.db.decks:
		if str(id).begins_with(StudioModel.PACK_ID + ":") or ui.db.decks[id].get("cards", {}).is_empty():
			continue
		out.append(id)
	var champ = func(id):
		for c in ui.db.decks[id]["cards"]:
			if ui.db.cards.get(c, {}).get("champion", false):
				return 0
		return 1
	out.sort_custom(func(a, b): return [champ.call(a), str(ui.db.decks[a].get("name", a))] < [champ.call(b), str(ui.db.decks[b].get("name", b))])
	return out

func _tile(grid, id):
	var d = model().pack["decks"][id]
	var r = DeckRules.new(ui.db, d)
	var panel = PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", UITheme.glow_box(Color(0.03, 0.05, 0.14, 0.95), UITheme.LINE_BRIGHT, Color(0, 0, 0, 0.4), 1, 8, 4))
	grid.add_child(panel)
	var v = VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	panel.add_child(v)
	var art_row = Control.new()
	art_row.custom_minimum_size = Vector2(0, 84)
	art_row.clip_contents = true
	v.add_child(art_row)
	var champs = []
	for row in r.rows():
		if ui.db.cards.get(row["id"], {}).get("champion", false) and champs.size() < 2:
			champs.append(row["id"])
	for i in range(champs.size()):
		var art = ui.CardWidget.new()
		var info = ui._card_info(champs[i])
		info["art_only"] = true
		art.setup(info)
		art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		art.anchor_left = float(i) / champs.size()
		art.anchor_right = float(i + 1) / champs.size()
		art.anchor_bottom = 1
		art_row.add_child(art)
	if champs.is_empty():
		var empty = ColorRect.new()
		empty.color = Color(0.08, 0.08, 0.14)
		empty.set_anchors_preset(Control.PRESET_FULL_RECT)
		art_row.add_child(empty)
	var t = ui._add_label(v, str(d.get("name", id)).to_upper(), 15)
	UITheme.heading(t, 15, UITheme.TEXT, 2, 700)
	t.autowrap_mode = TextServer.AUTOWRAP_OFF
	t.clip_text = true
	var ok = r.size() == DeckRules.DECK_SIZE
	ui._add_label(v, "%d cards  -  %d champion%s" % [r.size(), r.champion_count(), "" if r.champion_count() == 1 else "s"], 12, UITheme.GOOD if ok else UITheme.DIM)
	var buttons = HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 6)
	v.add_child(buttons)
	var del = null
	for b in [["Edit", edit_deck.bind(id)], ["Copy", duplicate_deck.bind(id)], ["Sure?" if confirm_delete == id else "Delete", delete_deck.bind(id)]]:
		del = ui._add_button(buttons, b[0], b[1])
		del.add_theme_font_override("font", ThemeDB.fallback_font)
		del.add_theme_font_size_override("font_size", 13)
		del.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		del.custom_minimum_size = Vector2(0, 32)
	if confirm_delete == id:
		del.add_theme_color_override("font_color", UITheme.BAD)

# ---------- editor ----------
func _editor(page):
	var body = HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 14)
	page.add_child(body)
	_pool(body)
	_deck_holder = PanelContainer.new()
	_deck_holder.custom_minimum_size = Vector2(350, 0)
	body.add_child(_deck_holder)
	_deck_panel()

func _pool(body):
	var left = VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 6)
	body.add_child(left)
	var row = HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	left.add_child(row)
	var find = LineEdit.new()
	find.placeholder_text = "Search cards"
	find.text = filters["text"]
	find.clear_button_enabled = true
	find.custom_minimum_size = Vector2(220, 0)
	find.text_submitted.connect(func(t): filters["text"] = t; refresh())
	find.text_changed.connect(func(t): if t == "": filters["text"] = ""; refresh())
	row.add_child(find)
	for k in KIND_CHIPS:
		_chip(row, k[1], filters["kinds"].has(k[0]), toggle.bind("kinds", k[0]))
	var costs = HBoxContainer.new()
	costs.add_theme_constant_override("separation", 4)
	left.add_child(costs)
	UITheme.caption(ui._add_label(costs, "COST", 12))
	for i in range(8):
		_chip(costs, "7+" if i == 7 else str(i), filters["costs"].has(i), toggle.bind("costs", i))
	var scroll = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	left.add_child(scroll)
	var flow = HFlowContainer.new()
	flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	flow.add_theme_constant_override("h_separation", 10)
	flow.add_theme_constant_override("v_separation", 10)
	scroll.add_child(flow)
	_badges = {}
	var ids = pool_filtered()
	pool_ids = ids.slice(0, POOL_MAX)
	for id in pool_ids:
		var w = ui.CardWidget.new()
		w.custom_minimum_size = POOL_CARD
		w.size = POOL_CARD
		w.setup(ui._card_info(id))
		w.tooltip_text = str(ui.db.cards[id]["name"]) + "\nClick to add to the deck."
		w.pressed.connect(add_card.bind(id))
		flow.add_child(w)
		var badge = Label.new()
		badge.add_theme_font_size_override("font_size", 13)
		badge.add_theme_color_override("font_color", UITheme.GOLD_BRIGHT)
		badge.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.95))
		badge.add_theme_constant_override("outline_size", 6)
		badge.position = Vector2(POOL_CARD.x - 34, 4)
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		w.add_child(badge)
		_badges[id] = badge
		_set_badge(id)
	if ids.size() > POOL_MAX:
		ui._add_label(left, "Showing %d of %d cards. Search or filter to find the rest." % [POOL_MAX, ids.size()], 12, UITheme.DIM)

func _chip(parent, text, on, callback):
	var b = ui._add_button(parent, text, callback)
	b.custom_minimum_size = Vector2(0, 26)
	b.add_theme_font_override("font", ThemeDB.fallback_font)
	b.add_theme_font_size_override("font_size", 12)
	UITheme.chip(b, on)
	b.custom_minimum_size = Vector2(0, 26)
	return b

func _set_badge(id):
	if _badges.has(id) and is_instance_valid(_badges[id]):
		var n = rules.copies(id)
		_badges[id].text = "" if n == 0 else "x%d" % n

func pool_filtered():
	var lib = CardLibrary.new(ui.db)
	var f = {"text": filters["text"], "costs": filters["costs"], "kinds": filters["kinds"], "collectible": "collectible"}
	return lib.filtered(f).filter(func(id): return rules.in_pool(id))

func _deck_panel():
	for c in _deck_holder.get_children():
		c.queue_free()
	var v = VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	_deck_holder.add_child(v)
	var name_edit = LineEdit.new()
	name_edit.text = str(rules.deck.get("name", ""))
	name_edit.placeholder_text = "Deck name"
	name_edit.max_length = 60
	name_edit.text_changed.connect(func(t): rules.deck["name"] = t)
	v.add_child(name_edit)
	var n = rules.size()
	var counts = HBoxContainer.new()
	v.add_child(counts)
	ui._add_label(counts, "%d / %d cards" % [n, DeckRules.DECK_SIZE], 15, UITheme.GOOD if n == DeckRules.DECK_SIZE else UITheme.TEXT)
	var gap = Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	counts.add_child(gap)
	ui._add_label(counts, "%d / %d champions" % [rules.champion_count(), DeckRules.MAX_CHAMPIONS], 13, UITheme.DIM)
	v.add_child(curve_chart(rules.curve()))
	var scroll = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(scroll)
	var list = VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 2)
	scroll.add_child(list)
	if rules.rows().is_empty():
		ui._add_label(list, "Click cards on the left to add them.", 13, UITheme.DIM)
	for r in rules.rows():
		_deck_row(list, r)
	if note != "":
		ui._add_label(v, note, 13, UITheme.GOLD)
	if code != "":
		var code_box = LineEdit.new()
		code_box.text = code
		code_box.editable = false
		code_box.select_all_on_focus = true
		v.add_child(code_box)
	var buttons = HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 6)
	v.add_child(buttons)
	var save_b = ui._add_button(buttons, "Save", save)
	UITheme.primary(save_b)
	save_b.custom_minimum_size = Vector2(96, 38)
	save_b.disabled = not rules.can_save()
	ui._add_button(buttons, "Deck code", export_deck)
	ui._add_button(buttons, "Done", close_editor)

func _deck_row(list, r):
	var c = ui.db.cards.get(r["id"], {})
	var row = PanelContainer.new()
	var champ = c.get("champion", false)
	row.add_theme_stylebox_override("panel", UITheme.box(Color(0.10, 0.08, 0.04, 0.9) if champ else Color(0.04, 0.06, 0.16, 0.9),
		UITheme.GOLD_DIM if champ else UITheme.LINE, 1, 5))
	list.add_child(row)
	var h = HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	row.add_child(h)
	var cost = ui._add_label(h, str(int(c.get("cost", 0))), 15, Color(0.55, 0.8, 1.0))
	cost.custom_minimum_size = Vector2(20, 0)
	cost.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var nm = ui._add_label(h, str(c.get("name", r["id"])), 13, UITheme.GOLD_BRIGHT if champ else UITheme.TEXT)
	nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nm.clip_text = true
	ui._add_label(h, "x%d" % r["n"], 13, UITheme.DIM)
	for pm in [["-", remove_card.bind(r["id"])], ["+", add_card.bind(r["id"])]]:
		var b = ui._add_button(h, pm[0], pm[1])
		b.custom_minimum_size = Vector2(26, 24)
		b.add_theme_font_override("font", ThemeDB.fallback_font)

# Eight bars for costs 0 to 7+, scaled to the tallest.
func curve_chart(counts):
	var box = HBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	box.custom_minimum_size = Vector2(0, 74)
	var top = 1
	for n in counts:
		top = max(top, n)
	for i in range(counts.size()):
		var col = VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.add_theme_constant_override("separation", 1)
		box.add_child(col)
		var num = ui._add_label(col, str(counts[i]) if counts[i] > 0 else "", 10, UITheme.DIM)
		num.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var space = Control.new()
		space.size_flags_vertical = Control.SIZE_EXPAND_FILL
		col.add_child(space)
		var bar = ColorRect.new()
		bar.color = Color(UITheme.GOLD, 0.85)
		bar.custom_minimum_size = Vector2(0, max(2.0, 40.0 * counts[i] / top))
		col.add_child(bar)
		var lab = ui._add_label(col, "7+" if i == 7 else str(i), 10, UITheme.FAINT)
		lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return box

# ---------- actions ----------
func refresh():
	ui.cards_ui.show()

func toggle(key, value):
	if filters[key].has(value):
		filters[key].erase(value)
	else:
		filters[key].append(value)
	refresh()

func _start_editing(id, deck, fresh):
	editing = id
	is_new = fresh
	rules = DeckRules.new(ui.db, deck)
	note = ""
	code = ""
	confirm_delete = ""
	refresh()

func new_deck():
	_start_editing("", {"name": "New Deck", "cards": {}}, true)

func copy_deck(id):
	var src = ui.db.decks.get(id, null)
	if src == null:
		return
	_start_editing("", {"name": str(src.get("name", "Deck")) + " (copy)", "cards": src.get("cards", {}).duplicate()}, true)

func edit_deck(id):
	var d = model().pack["decks"].get(id, null)
	if d == null:
		return
	_start_editing(id, d, false)

func duplicate_deck(id):
	var m = model()
	var new_id = m.duplicate_entry("decks", id)
	if new_id != "":
		m.save_pack()
		ui.reload_content()
		note = "Copied."
	refresh()

func delete_deck(id):
	if confirm_delete != id:
		confirm_delete = id
		refresh()
		return
	var m = model()
	m.delete("decks", id)
	m.save_pack()
	ui.reload_content()
	confirm_delete = ""
	note = "Deleted."
	refresh()

func add_card(id):
	var why = rules.why_not(id)
	if why != "":
		note = why
	else:
		rules.add(id)
		note = ""
	_changed(id)

func remove_card(id):
	rules.remove(id)
	note = ""
	_changed(id)

# Only the deck side and the card's badge are redrawn, so the pool keeps its scroll position.
func _changed(id):
	code = ""
	if _deck_holder != null and is_instance_valid(_deck_holder):
		_set_badge(id)
		_deck_panel()

# Saves to your own pack and reloads the game's content so the deck can be played at once.
func save():
	if not rules.can_save():
		note = "A deck needs a name and %d to %d cards." % [DeckRules.MIN_CARDS, DeckRules.MAX_CARDS]
		_changed("")
		return false
	var m = model()
	var entry = rules.deck.duplicate(true)
	entry["name"] = str(entry["name"]).strip_edges()
	entry.erase("champion")
	var id = editing
	if is_new or not m.pack["decks"].has(id):
		id = m.create("decks", entry["name"])
	entry["id"] = id
	var errors = Validator.new(ui.db).validate("decks", entry, m.pack)
	if not errors.is_empty():
		if is_new:
			m.delete("decks", id)
		note = "Can't save: " + str(errors[0])
		_changed("")
		return false
	m.update("decks", id, entry)
	m.save_pack()
	ui.reload_content()
	editing = id
	is_new = false
	rules = DeckRules.new(ui.db, entry)
	var left = rules.notes()
	note = "Saved." + ("" if left.is_empty() else "  " + " ".join(PackedStringArray(left)))
	_changed("")
	return true

func export_deck():
	code = DeckRules.export_code(rules.deck)
	DisplayServer.clipboard_set(code)
	note = "Deck code copied to the clipboard."
	_deck_panel()

func import_deck():
	var r = DeckRules.new(ui.db).import_code(import_text)
	if r.has("error"):
		note = r["error"]
		refresh()
		return
	import_text = ""
	_start_editing("", r["deck"], true)
	if r["dropped"] > 0:
		note = "%d card%s in the code couldn't be added." % [r["dropped"], "" if r["dropped"] == 1 else "s"]
		_changed("")

func close_editor():
	editing = ""
	is_new = false
	rules = null
	note = ""
	code = ""
	refresh()
