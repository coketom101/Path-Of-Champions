extends RefCounted
# In-game content studio: list, search and filter content; edit it with forms and a visual
# TRIGGER -> CONDITIONS -> EFFECTS -> RESTRICTIONS rule builder; preview, validate, undo/redo,
# duplicate, save, playtest, import and export. All changes go through StudioModel.
const StudioModel = preload("res://src/studio/studio_model.gd")
const Vocab = preload("res://src/content/vocabulary.gd")
const Describe = preload("res://src/content/describe.gd")
const UITheme = preload("res://src/ui/ui_theme.gd")
const CardView = preload("res://src/ui/card_view.gd")
const KIND_LABELS = {"cards": "Cards", "powers": "Powers", "relics": "Relics", "decks": "Decks", "encounters": "Battles", "champions": "Champions"}
const MAX_UI_DEPTH = 3

var ui
var model
var kind = "cards"
var selected = ""
var working = {}
var search_text = ""
var cost_filter = -1
var filter = ""
var note = ""
var io_path = "user://exports/my_content.json"

func _init(main_ui):
	ui = main_ui
	model = StudioModel.new(ui.db, ui.packs_root)

func db():
	return ui.db

# ---------- screen ----------
func show():
	ui.screen = "studio"
	ui._clear_screen()
	var page = VBoxContainer.new()
	page.add_theme_constant_override("separation", 8)
	ui.screen_root.add_child(page)
	_toolbar(page)
	var tabs = HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 2)
	page.add_child(tabs)
	for k in StudioModel.KINDS:
		UITheme.tab(_btn(tabs, KIND_LABELS[k], select_kind.bind(k)), k == kind).custom_minimum_size = Vector2(0, 38)
	var spacer = Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tabs.add_child(spacer)
	var path = LineEdit.new()
	path.text = io_path
	path.custom_minimum_size.x = 260
	path.tooltip_text = "File used by Export and Import"
	path.text_changed.connect(func(t): io_path = t)
	tabs.add_child(path)
	_bar(tabs, "Export", on_export).tooltip_text = "Write your whole pack to the file on the left"
	_bar(tabs, "Import", on_import).tooltip_text = "Add entries from a pack file (they are validated first)"
	var line = ColorRect.new()
	line.color = Color(UITheme.GOLD, 0.25)
	line.custom_minimum_size.y = 1
	page.add_child(line)
	if note != "":
		ui._add_label(page, note, 13, UITheme.GOLD)
	var cols = HBoxContainer.new()
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_theme_constant_override("separation", 12)
	page.add_child(cols)
	_list_panel(cols)
	_editor_panel(cols)
	_preview_panel(cols)
	ui.render_count += 1

func _bar(parent, text, callback):
	var b = _btn(parent, text, callback)
	var f = UITheme.display(700, 2)
	if f != null:
		b.add_theme_font_override("font", f)
	b.add_theme_font_size_override("font_size", 12)
	b.custom_minimum_size = Vector2(84, 32)
	return b

func _toolbar(page):
	var row = HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	page.add_child(row)
	UITheme.back(_btn(row, "Back", on_back)).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var title = ui._add_label(row, "STUDIO", 30)
	UITheme.heading(title, 34, UITheme.GOLD, 6, 700)
	var status = ui._add_label(row, "UNSAVED CHANGES" if model.dirty else "SAVED", 11)
	UITheme.heading(status, 11, UITheme.GOLD_BRIGHT if model.dirty else UITheme.FAINT, 3, 700)
	status.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bar(row, "Undo", on_undo).disabled = model.undo_stack.is_empty()
	_bar(row, "Redo", on_redo).disabled = model.redo_stack.is_empty()
	UITheme.primary(_bar(row, "Save pack", on_save)).custom_minimum_size.x = 110
	_bar(row, "Playtest", on_playtest).disabled = not _can_playtest()

func _list_panel(cols):
	var panel = PanelContainer.new()
	panel.custom_minimum_size.x = 260
	cols.add_child(panel)
	var v = VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	panel.add_child(v)
	var search = LineEdit.new()
	search.placeholder_text = "Search"
	search.text = search_text
	search.text_submitted.connect(func(t): search_text = t; show())
	v.add_child(search)
	if kind == "cards":
		UITheme.caption(ui._add_label(v, "COST", 12))
		var costs = HFlowContainer.new()
		costs.add_theme_constant_override("h_separation", 4)
		costs.add_theme_constant_override("v_separation", 4)
		v.add_child(costs)
		for c in range(8):
			var b = _btn(costs, str(c) if c < 7 else "7+", func(): cost_filter = -1 if cost_filter == c else c; show())
			UITheme.chip(b, cost_filter == c)
			b.custom_minimum_size.x = 26
	if kind in ["cards", "powers", "relics"]:
		UITheme.caption(ui._add_label(v, "TYPE" if kind == "cards" else "RARITY", 12))
		var types = HFlowContainer.new()
		types.add_theme_constant_override("h_separation", 4)
		types.add_theme_constant_override("v_separation", 4)
		v.add_child(types)
		for t in (Vocab.CARD_TYPES if kind == "cards" else Vocab.RARITIES):
			UITheme.chip(_btn(types, t.capitalize(), func(): filter = "" if filter == t else t; show()), filter == t)
	var row = HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	v.add_child(row)
	var add = AddTile.new()
	add.pressed.connect(on_new)
	add.tooltip_text = "Make a new entry from a template"
	row.add_child(add)
	var side = VBoxContainer.new()
	side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(side)
	var dup = _bar(side, "Duplicate", on_duplicate)
	dup.disabled = selected == ""
	dup.tooltip_text = "Copy the selected entry into your pack (works for base content too)"
	var del = _bar(side, "Delete", on_delete)
	del.disabled = not model.is_custom(kind, selected)
	var scroll = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(scroll)
	var list = VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 2)
	scroll.add_child(list)
	for id in model.search(kind, search_text, filter):
		var e = model.get_entry(kind, id)
		if kind == "cards" and cost_filter >= 0 and (int(e.get("cost", 0)) != cost_filter if cost_filter < 7 else int(e.get("cost", 0)) < 7):
			continue
		var custom = model.is_custom(kind, id)
		var b = _btn(list, "%s%s" % [e.get("name", id), "" if custom else "   base"], select_entry.bind(id))
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.add_theme_font_override("font", ThemeDB.fallback_font)
		b.add_theme_font_size_override("font_size", 13)
		b.custom_minimum_size = Vector2(0, 28)
		b.clip_text = true
		var normal = UITheme.box(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 0, 4)
		if id == selected:
			normal = UITheme.box(Color(UITheme.GOLD, 0.12), UITheme.GOLD, 1, 4)
		b.add_theme_stylebox_override("normal", normal)
		b.add_theme_stylebox_override("hover", UITheme.box(Color("#14205a"), Color(0, 0, 0, 0), 0, 4))
		b.add_theme_color_override("font_color", Color("#f3d48a") if custom else Color("#c8cde6"))

# Dashed "+" tile for creating a new entry.
class AddTile extends Button:
	func _init():
		custom_minimum_size = Vector2(70, 70)
		flat = true
		focus_mode = Control.FOCUS_NONE
		mouse_entered.connect(queue_redraw)
		mouse_exited.connect(queue_redraw)
	func _draw():
		var col = Color("#e2b85a") if is_hovered() else Color(0.72, 0.58, 0.30, 0.8)
		var r = Rect2(Vector2(2, 2), size - Vector2(4, 4))
		for edge in [[r.position, Vector2(r.end.x, r.position.y)], [Vector2(r.end.x, r.position.y), r.end],
				[r.end, Vector2(r.position.x, r.end.y)], [Vector2(r.position.x, r.end.y), r.position]]:
			draw_dashed_line(edge[0], edge[1], col, 1.2, 4.0)
		var c = size / 2
		draw_arc(c, 13, 0, TAU, 32, col, 1.5, true)
		draw_line(c + Vector2(-6, 0), c + Vector2(6, 0), col, 1.8)
		draw_line(c + Vector2(0, -6), c + Vector2(0, 6), col, 1.8)

func _editor_panel(cols):
	var scroll = ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	cols.add_child(scroll)
	var form = VBoxContainer.new()
	form.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	form.add_theme_constant_override("separation", 6)
	scroll.add_child(form)
	if selected == "":
		ui._add_label(form, "Pick something on the left, or press New to make your own.\nBase content is read-only: press Duplicate to make an editable copy.", 15)
		return
	if not model.is_custom(kind, selected):
		ui._add_label(form, "This is base content (read-only). Press Duplicate to make an editable copy in your pack.", 14, UITheme.GOLD)
		ui._add_label(form, JSON.stringify(model.get_entry(kind, selected), "  "), 12, UITheme.DIM)
		return
	match kind:
		"cards":
			_card_form(form)
		"powers", "relics":
			_power_form(form)
		"decks":
			_deck_form(form)
		"encounters":
			_encounter_form(form)
		"champions":
			_champion_form(form)

func _preview_panel(cols):
	var panel = PanelContainer.new()
	panel.custom_minimum_size.x = 260
	cols.add_child(panel)
	var v = VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	panel.add_child(v)
	UITheme.caption(ui._add_label(v, "PREVIEW", 12))
	if selected == "":
		return
	var e = model.get_entry(kind, selected)
	if kind == "cards" or kind in ["powers", "relics"]:
		var holder = CenterContainer.new()
		v.add_child(holder)
		var info = _preview_info(e)
		var w = load("res://src/ui/card_widget.gd").new()
		w.custom_minimum_size = Vector2(170, 236)
		w.size = w.custom_minimum_size
		w.setup(info, "none", false)
		holder.add_child(w)
	var generated = Describe.entry_text(db(), e)
	if generated != "":
		ui._add_label(v, "Rules (generated):\n" + generated, 12)
	if kind == "decks":
		var total = 0
		for id in e.get("cards", {}):
			total += int(e["cards"][id])
		ui._add_label(v, "%d cards" % total, 14)
	var errors = model.validate_entry(kind, e) if model.is_custom(kind, selected) else []
	if errors.is_empty():
		ui._add_label(v, "No problems found.", 13, Color(0.5, 1.0, 0.6))
	else:
		ui._add_label(v, "PROBLEMS", 12, Color(1.0, 0.5, 0.5))
		for err in errors:
			ui._add_label(v, "- " + err.split(": ", true, 1)[-1], 12, Color(1.0, 0.65, 0.65))

func _preview_info(e):
	var info = {"id": e.get("id", ""), "name": e.get("name", ""), "kind": "spell", "type": e.get("type", "power"),
		"text": e.get("text", "") if e.get("text", "") != "" else Describe.entry_text(db(), e)}
	if kind == "cards":
		info["cost"] = e.get("cost", 0)
		info["kind"] = "champion" if e.get("champion", false) else e.get("type", "unit")
		var names = []
		for kw in e.get("keywords", []):
			names.append(db().keywords[kw]["name"] if db().keywords.has(kw) else kw)
		info["keywords"] = names
		if e.get("type", "") in ["unit", "equipment"]:
			info["power"] = e.get("power", 0)
			info["health"] = e.get("health", 0)
		if e.has("countdown"):
			info["countdown"] = e["countdown"]
		if e.get("type", "") == "spell":
			info["subtitle"] = str(e.get("speed", "")).capitalize() + " spell"
	else:
		info["subtitle"] = str(e.get("rarity", "common")).capitalize() + (" relic" if kind == "relics" else " power")
	return info

# ---------- actions ----------
func select_kind(k):
	kind = k
	selected = ""
	filter = ""
	cost_filter = -1
	note = ""
	show()

func select_entry(id):
	selected = id
	working = model.get_entry(kind, id).duplicate(true)
	note = ""
	show()

func on_new():
	selected = model.create(kind)
	working = model.get_entry(kind, selected).duplicate(true)
	note = "Created %s." % selected
	show()

func on_duplicate():
	if selected == "":
		return
	selected = model.duplicate_entry(kind, selected)
	working = model.get_entry(kind, selected).duplicate(true)
	note = "Copied into your pack as %s." % selected
	show()

func on_delete():
	if model.delete(kind, selected):
		note = "Deleted %s." % selected
		selected = ""
	show()

func on_undo():
	model.undo()
	_resync()
	show()

func on_redo():
	model.redo()
	_resync()
	show()

func _resync():
	if selected != "" and model.get_entry(kind, selected) == null:
		selected = ""
	if selected != "":
		working = model.get_entry(kind, selected).duplicate(true)

func on_save():
	var errors = model.validate_all()
	model.save_pack()
	var problems = ui.reload_content()
	note = "Saved. " + ("All content loaded." if problems.is_empty() and errors.is_empty() else
		"%d problem(s): entries with problems are left out of the game until fixed." % max(errors.size(), problems.size()))
	show()

func on_back():
	ui.show_menu()

func _can_playtest():
	return selected != "" and kind in ["encounters", "cards"] and model.validate_entry(kind, model.get_entry(kind, selected)).is_empty()

# Encounters start as they are; a card gets a quick test battle with 6 copies in a basic deck.
func on_playtest():
	if not _can_playtest():
		return
	model.save_pack()
	ui.reload_content()
	if kind == "encounters":
		if ui.db.encounters.has(selected):
			ui.start_game(selected)
		return
	var cards = []
	for i in range(6):
		cards.append(selected)
	for filler in ["base:recruit", "base:shieldbearer", "base:troll", "base:spark", "base:scribe", "base:leech", "base:brute", "base:bolt"]:
		for i in range(3):
			cards.append(filler)
	ui.start_config({"name": "Playtest: " + ui.db.cards[selected]["name"], "player": {"cards": cards, "nexus": 20, "powers": []},
		"enemy": {"deck": "base:deck_kael", "nexus": 20, "powers": [], "personality": "midrange"}})

func on_export():
	DirAccess.make_dir_recursive_absolute(io_path.get_base_dir())
	note = "Exported to %s." % io_path if model.export_to(io_path) else "Could not write %s." % io_path
	show()

func on_import():
	var r = model.import_from(io_path)
	note = "Imported %d, skipped %d existing, %d problem(s)." % [r["added"], r["skipped"], r["errors"].size()]
	if not r["errors"].is_empty():
		note += " First: " + str(r["errors"][0])
	show()

# Writes the edited copy back through the model (one undo step per change) and redraws.
func commit():
	var old = selected
	if kind == "cards":
		_fix_card_shape(working)
	if not model.update(kind, old, working):
		return
	selected = working.get("id", old)
	show()

# ---------- generic fields ----------
func _btn(parent, text, callback):
	var b = ui._add_button(parent, text, callback)
	b.custom_minimum_size = Vector2(0, 32)
	return b

func _row(form, label):
	var row = HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	form.add_child(row)
	var l = ui._add_label(row, label, 13, UITheme.DIM)
	l.custom_minimum_size.x = 150
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	return row

func _text(form, label, d, key, multiline = false):
	var row = _row(form, label)
	var edit = LineEdit.new()
	edit.text = str(d.get(key, ""))
	edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var apply = func(t):
		if str(d.get(key, "")) != t:
			d[key] = t
			commit()
	edit.text_submitted.connect(apply)
	edit.focus_exited.connect(func(): apply.call(edit.text))
	row.add_child(edit)
	return edit

func _int(form, label, d, key, lo = 0, hi = 99):
	var row = _row(form, label)
	var spin = SpinBox.new()
	spin.min_value = lo
	spin.max_value = hi
	spin.value = int(d.get(key, lo))
	spin.value_changed.connect(func(v): d[key] = int(v); commit())
	row.add_child(spin)
	return spin

func _enum(form, label, options, d, key, none_label = ""):
	var row = _row(form, label)
	return _option(row, options, d.get(key, ""), func(v):
		if v == "":
			d.erase(key)
		else:
			d[key] = v
		commit(), none_label)

func _option(parent, options, current, on_pick, none_label = ""):
	var pick = OptionButton.new()
	pick.add_theme_font_override("font", ThemeDB.fallback_font)
	pick.add_theme_font_size_override("font_size", 14)
	pick.fit_to_longest_item = false
	pick.clip_text = true
	pick.custom_minimum_size.x = 140
	pick.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for i in range(options.size()):
		var label = str(options[i])
		if label == "" and none_label != "":
			label = none_label
		pick.add_item(label)
		pick.set_item_metadata(i, options[i])
	var at = options.find(current)
	pick.select(at if at >= 0 else 0)
	pick.item_selected.connect(func(i): on_pick.call(pick.get_item_metadata(i)))
	parent.add_child(pick)
	return pick

func _bool(form, label, d, key):
	var row = _row(form, label)
	var box = CheckBox.new()
	box.button_pressed = d.get(key, false)
	box.toggled.connect(func(on):
		if on:
			d[key] = true
		else:
			d.erase(key)
		commit())
	row.add_child(box)

func _card_ids(unit_only = false):
	var out = []
	for id in db().cards:
		if not unit_only or db().cards[id]["type"] == "unit":
			out.append(id)
	for id in model.pack["cards"]:
		if not out.has(id) and (not unit_only or model.pack["cards"][id].get("type", "") == "unit"):
			out.append(id)
	out.sort()
	return out

func _ids_of(table_kind):
	var out = db().get(table_kind).keys()
	for id in model.pack.get(table_kind, {}):
		if not out.has(id):
			out.append(id)
	out.sort()
	return out

func _section(form, title):
	var l = ui._add_label(form, title, 15, UITheme.GOLD)
	UITheme.heading(l, 14, UITheme.GOLD, 3, 700)
	l.custom_minimum_size.y = 30
	l.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	return l

# ---------- kind forms ----------
func _card_form(form):
	var d = working
	_section(form, "CARD")
	_text(form, "Id", d, "id")
	_text(form, "Name", d, "name")
	_enum(form, "Type", Vocab.CARD_TYPES, d, "type")
	_fix_card_shape(d)
	_int(form, "Mana cost", d, "cost", 0, 20)
	if d["type"] in ["unit", "equipment"]:
		_int(form, "Power", d, "power", 0, 99)
		_int(form, "Health", d, "health", 0 if d["type"] == "equipment" else 1, 99)
	if d["type"] == "spell":
		_enum(form, "Speed", Vocab.SPEEDS, d, "speed")
		_enum(form, "Spell target", [""] + Vocab.CARD_TARGETS, d, "target", "(no target)")
	if d["type"] == "landmark":
		_int(form, "Countdown (0 = none)", d, "countdown", 0, 20)
		if int(d.get("countdown", 0)) == 0:
			d.erase("countdown")
	if d["type"] == "unit":
		_bool(form, "Champion", d, "champion")
	_bool(form, "Token (not in decks)", d, "token")
	_text(form, "Card text", d, "text")
	var gen = _btn(form, "Use generated rules text", func(): d["text"] = Describe.entry_text(db(), d); commit())
	gen.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	if d["type"] in ["unit", "equipment"]:
		_keywords(form, d)
	if d["type"] == "unit" and d.get("champion", false):
		_level_up(form, d)
	if d["type"] == "spell":
		_section(form, "SPELL EFFECTS")
		_effects_editor(form, d, "effects", 0)
	else:
		_abilities_editor(form, d)

# Keeps only the fields that make sense for the chosen card type.
func _fix_card_shape(d):
	var t = d["type"]
	if t in ["unit", "equipment"]:
		d["power"] = int(d.get("power", 1))
		d["health"] = int(d.get("health", 1 if t == "unit" else 0))
	else:
		d.erase("power")
		d.erase("health")
		if t == "landmark":
			d.erase("keywords")
	if t == "spell":
		d["speed"] = d.get("speed", "fast")
		if not d.has("effects"):
			d["effects"] = [{"op": "draw", "amount": 1}]
		d.erase("abilities")
	else:
		for key in ["speed", "effects", "target"]:
			d.erase(key)
	if t != "landmark":
		d.erase("countdown")
	if t != "unit":
		d.erase("champion")
		d.erase("level_up")

func _keywords(form, d):
	_section(form, "KEYWORDS")
	var flow = HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 6)
	flow.add_theme_constant_override("v_separation", 6)
	form.add_child(flow)
	var ids = db().keywords.keys()
	ids.sort()
	for kw in ids:
		var box = Button.new()
		box.toggle_mode = true
		box.text = db().keywords[kw]["name"]
		box.tooltip_text = db().keywords[kw]["text"]
		box.button_pressed = d.get("keywords", []).has(kw)
		UITheme.chip(box, box.button_pressed)
		box.toggled.connect(func(on):
			var list = d.get("keywords", [])
			if on and not list.has(kw):
				list.append(kw)
			elif not on:
				list.erase(kw)
			d["keywords"] = list
			commit())
		flow.add_child(box)

func _level_up(form, d):
	_section(form, "LEVEL UP")
	var has = d.has("level_up")
	var toggle = CheckBox.new()
	toggle.text = "This champion levels up"
	toggle.button_pressed = has
	toggle.toggled.connect(func(on):
		if on:
			d["level_up"] = {"counter": "self_kills", "at_least": 2, "into": "base:kael_2"}
		else:
			d.erase("level_up")
		commit())
	form.add_child(toggle)
	if has:
		var lu = d["level_up"]
		_enum(form, "Counts", Vocab.LEVEL_COUNTERS, lu, "counter")
		_int(form, "At least", lu, "at_least", 1, 99)
		_enum(form, "Becomes", _card_ids(true), lu, "into")

func _power_form(form):
	var d = working
	_section(form, "RELIC" if kind == "relics" else "POWER")
	_text(form, "Id", d, "id")
	_text(form, "Name", d, "name")
	_enum(form, "Rarity", Vocab.RARITIES, d, "rarity")
	_text(form, "Text", d, "text")
	_btn(form, "Use generated rules text", func(): d["text"] = Describe.entry_text(db(), d); commit()).size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	if kind == "relics":
		_enum(form, "Only for champion", [""] + _ids_of("champions"), d, "champion", "(any champion)")
	_abilities_editor(form, d)

func _deck_form(form):
	var d = working
	_section(form, "DECK")
	_text(form, "Id", d, "id")
	_text(form, "Name", d, "name")
	_enum(form, "Champion card", [""] + _card_ids(true), d, "champion", "(none)")
	_section(form, "CARDS")
	var cards = d.get("cards", {})
	var ids = cards.keys()
	ids.sort()
	for id in ids:
		var row = HBoxContainer.new()
		form.add_child(row)
		var name = ui._add_label(row, db().cards[id]["name"] if db().cards.has(id) else id, 13)
		name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var spin = SpinBox.new()
		spin.min_value = 1
		spin.max_value = 6
		spin.value = int(cards[id])
		spin.value_changed.connect(func(v): cards[id] = int(v); commit())
		row.add_child(spin)
		_btn(row, "Remove", func(): cards.erase(id); commit())
	var add = _row(form, "Add card")
	_option(add, [""] + _card_ids(), "", func(id):
		if id != "":
			cards[id] = int(cards.get(id, 0)) + 1
			d["cards"] = cards
			commit(), "(choose a card)")

func _encounter_form(form):
	var d = working
	_section(form, "BATTLE")
	_text(form, "Id", d, "id")
	_text(form, "Name", d, "name")
	_text(form, "Description", d, "description")
	for side in ["player", "enemy"]:
		var s = d[side]
		_section(form, "YOU" if side == "player" else "ENEMY")
		_enum(form, "Deck", _ids_of("decks"), s, "deck")
		_int(form, "Nexus health", s, "nexus", 1, 200)
		if side == "enemy":
			_enum(form, "AI style", Vocab.PERSONALITIES, s, "personality")
		_id_list(form, "Powers and relics", s, "powers", _ids_of("powers") + _ids_of("relics"))
		_int(form, "Mana gems at round 1 (0 = normal)", s, "gems", 0, 10)
		if int(s.get("gems", 0)) == 0:
			s.erase("gems")
		_int(form, "Starting spell mana", s, "spell_mana", 0, 3)
		if int(s.get("spell_mana", 0)) == 0:
			s.erase("spell_mana")
		_id_list(form, "Starting hand", s, "hand", _card_ids(), true)
		_id_list(form, "Starting board", s, "board", _board_ids(), true)
		for key in ["hand", "board"]:
			if s.get(key, []).is_empty():
				s.erase(key)

func _champion_form(form):
	var d = working
	_section(form, "CHAMPION")
	_text(form, "Id", d, "id")
	_text(form, "Name", d, "name")
	_text(form, "Region", d, "region")
	_text(form, "Description", d, "description")
	_enum(form, "Champion card", _card_ids(true), d, "card")
	_enum(form, "Starting deck", _ids_of("decks"), d, "starter_deck")
	_enum(form, "Signature relic", [""] + _ids_of("relics"), d, "signature_relic", "(none)")
	var unlock = d.get("unlock", {})
	d["unlock"] = unlock
	_int(form, "Adventure wins to unlock", unlock, "adventures_won", 0, 99)
	if int(unlock.get("adventures_won", 0)) == 0:
		unlock.erase("adventures_won")

func _board_ids():
	var out = []
	for id in _card_ids():
		var c = model.get_entry("cards", id)
		if c != null and c.get("type", "") in ["unit", "landmark"]:
			out.append(id)
	return out

# A list of ids with an "add" picker. `repeats` allows the same id more than once (starting hands).
func _id_list(form, label, d, key, options, repeats = false):
	var list = d.get(key, [])
	d[key] = list
	var row = _row(form, label)
	var names = []
	for id in list:
		var c = model.get_entry("cards", id)
		var src = c if c != null else db().ability_source(id)
		names.append(src["name"] if src != null else id)
	ui._add_label(row, ", ".join(PackedStringArray(names)) if not names.is_empty() else "(none)", 13).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if not list.is_empty():
		_btn(row, "Clear", func(): list.clear(); commit())
	var add = _row(form, "")
	_option(add, [""] + options, "", func(id):
		if id != "" and (repeats or not list.has(id)):
			list.append(id)
			d[key] = list
			commit(), "(add one)")

# ---------- rule builder ----------
func _abilities_editor(form, d):
	_section(form, "ABILITIES  (trigger -> conditions -> effects -> limits)")
	var list = d.get("abilities", [])
	d["abilities"] = list
	for i in range(list.size()):
		var a = list[i]
		var panel = PanelContainer.new()
		form.add_child(panel)
		var box = VBoxContainer.new()
		panel.add_child(box)
		var head = HBoxContainer.new()
		box.add_child(head)
		ui._add_label(head, "Ability %d" % (i + 1), 14, UITheme.GOLD).size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_btn(head, "Remove ability", func(): list.remove_at(i); commit())
		var trig = _row(box, "Trigger")
		var trigger_ids = Vocab.TRIGGERS.keys()
		_labeled_option(trig, trigger_ids, Vocab.TRIGGERS, a.get("trigger", ""), func(t): a["trigger"] = t; commit())
		_conditions_editor(box, a, "conditions", 0)
		ui._add_label(box, "Effects", 13, UITheme.DIM)
		_effects_editor(box, a, "effects", 0)
		var lim_row = _row(box, "Limits (0 = none)")
		var lim = HFlowContainer.new()
		lim.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lim_row.add_child(lim)
		var r = a.get("restriction", {})
		for key in Vocab.RESTRICTIONS:
			ui._add_label(lim, key.replace("per_", "per ").replace("game", "battle"), 12, UITheme.DIM).autowrap_mode = TextServer.AUTOWRAP_OFF
			var spin = SpinBox.new()
			spin.max_value = 99
			spin.value = int(r.get(key, 0))
			spin.value_changed.connect(func(v):
				if int(v) <= 0:
					r.erase(key)
				else:
					r[key] = int(v)
				if r.is_empty():
					a.erase("restriction")
				else:
					a["restriction"] = r
				commit())
			lim.add_child(spin)
	var add = _row(form, "Add ability")
	_labeled_option(add, [""] + Vocab.TRIGGERS.keys(), Vocab.TRIGGERS, "", func(t):
		if t != "":
			list.append({"trigger": t, "effects": [{"op": "draw", "amount": 1}]})
			commit(), "(choose a trigger)")

func _labeled_option(parent, ids, labels, current, on_pick, none_label = ""):
	var pick = OptionButton.new()
	pick.add_theme_font_override("font", ThemeDB.fallback_font)
	pick.add_theme_font_size_override("font_size", 14)
	pick.fit_to_longest_item = false
	pick.clip_text = true
	pick.custom_minimum_size.x = 140
	pick.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for i in range(ids.size()):
		pick.add_item(none_label if ids[i] == "" else "%s  (%s)" % [labels.get(ids[i], ids[i]), ids[i]])
		pick.set_item_metadata(i, ids[i])
	var at = ids.find(current)
	pick.select(at if at >= 0 else 0)
	pick.item_selected.connect(func(i): on_pick.call(pick.get_item_metadata(i)))
	parent.add_child(pick)
	return pick

func _effects_editor(form, owner, key, depth):
	var list = owner.get(key, [])
	owner[key] = list
	var box = VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	form.add_child(box)
	for i in range(list.size()):
		var e = list[i]
		var panel = PanelContainer.new()
		panel.add_theme_stylebox_override("panel", UITheme.box(Color(0.10, 0.10, 0.20, 0.9), Color(0.35, 0.32, 0.5), 1, 6))
		box.add_child(panel)
		var v = VBoxContainer.new()
		panel.add_child(v)
		var head = HBoxContainer.new()
		v.add_child(head)
		var ops = Vocab.OPS.keys()
		var labels = {}
		for op in ops:
			labels[op] = op.replace("_", " ").capitalize()
		_labeled_option(head, ops, labels, e.get("op", ""), func(op):
			if op != e.get("op", ""):
				list[i] = Vocab.default_effect(op)
				commit())
		if i > 0:
			_btn(head, "Up", func(): list.remove_at(i); list.insert(i - 1, e); commit())
		_btn(head, "Remove", func(): list.remove_at(i); commit())
		ui._add_label(v, Describe.effect(db(), e), 12, Color(0.75, 0.85, 1.0))
		var spec = Vocab.OPS.get(e.get("op", ""), {"params": {}})
		for name in spec["params"]:
			_param_editor(v, e, name, spec["params"][name], depth, name in spec.get("required", []))
		_conditions_editor(v, e, "conditions", depth)
	_btn(box, "+ Add effect", func(): list.append({"op": "draw", "amount": 1}); commit()).size_flags_horizontal = Control.SIZE_SHRINK_BEGIN

func _conditions_editor(form, owner, key, depth):
	var list = owner.get(key, [])
	var row = _row(form, "Only if")
	if list.is_empty():
		ui._add_label(row, "(always)", 12, UITheme.DIM)
	for i in range(list.size()):
		var c = list[i]
		var line = _row(form, "  condition")
		var labels = {}
		for t in Vocab.CONDITIONS:
			labels[t] = Vocab.CONDITIONS[t]["text"].replace("{", "<").replace("}", ">")
		_labeled_option(line, Vocab.CONDITIONS.keys(), labels, c.get("type", ""), func(t):
			if t != c.get("type", ""):
				list[i] = Vocab.default_condition(t)
				commit())
		_btn(line, "Remove", func():
			list.remove_at(i)
			if list.is_empty():
				owner.erase(key)
			commit())
		var spec = Vocab.CONDITIONS.get(c.get("type", ""), {"params": {}})
		for name in spec["params"]:
			_param_editor(form, c, name, spec["params"][name], depth + 1, name in spec.get("required", []))
	_btn(row, "+ Condition", func():
		list.append({"type": "event_unit_is_champion"})
		owner[key] = list
		commit())

func _param_editor(form, d, name, kind_name, depth, required):
	var row = _row(form, "    " + name.replace("_", " "))
	match kind_name:
		"value":
			_value_editor(row, d, name, required)
		"int", "percent":
			var spin = SpinBox.new()
			spin.max_value = 100 if kind_name == "percent" else 99
			spin.value = int(d.get(name, 0))
			spin.value_changed.connect(func(v): d[name] = int(v); commit())
			row.add_child(spin)
		"target":
			_labeled_option(row, Vocab.TARGETS.keys(), Vocab.TARGETS, d.get(name, ""), func(t): d[name] = t; commit())
		"keyword":
			var ids = db().keywords.keys()
			ids.sort()
			_option(row, ids, d.get(name, ""), func(k): d[name] = k; commit())
		"card", "unit_card":
			var ids = _card_ids(kind_name == "unit_card")
			if not required:
				ids = [""] + ids
			_option(row, ids, d.get(name, ""), func(c):
				if c == "":
					d.erase(name)
				else:
					d[name] = c
				commit(), "(any)")
		"duration":
			_option(row, ["permanent", "round"], d.get(name, "permanent"), func(x): d[name] = x; commit())
		"scope":
			_option(row, ["game", "adventure"], d.get(name, "game"), func(x): d[name] = x; commit())
		"side":
			_option(row, ["enemy", "own"], d.get(name, "enemy"), func(x): d[name] = x; commit())
		"card_type":
			_option(row, Vocab.CARD_TYPES, d.get(name, "unit"), func(x): d[name] = x; commit())
		"compare":
			_option(row, Vocab.COMPARE_OPS, d.get(name, ">="), func(x): d[name] = x; commit())
		"counter", "string":
			var edit = LineEdit.new()
			edit.text = str(d.get(name, ""))
			edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			edit.text_submitted.connect(func(t): d[name] = t; commit())
			edit.focus_exited.connect(func():
				if str(d.get(name, "")) != edit.text:
					d[name] = edit.text
					commit())
			row.add_child(edit)
		"effects":
			if depth >= MAX_UI_DEPTH:
				ui._add_label(row, "(nested too deep to edit here)", 12, UITheme.DIM)
			else:
				_effects_editor(form, d, name, depth + 1)
		"options":
			if depth >= MAX_UI_DEPTH:
				ui._add_label(row, "(nested too deep to edit here)", 12, UITheme.DIM)
			else:
				var options = d.get(name, [])
				d[name] = options
				for j in range(options.size()):
					ui._add_label(form, "      Option %d" % (j + 1), 12, UITheme.DIM)
					var holder = {"effects": options[j]}
					_effects_editor(form, holder, "effects", depth + 1)
				_btn(row, "+ Option", func(): options.append([{"op": "draw", "amount": 1}]); commit())
		"condition":
			var holder = {"conditions": [d.get(name, {"type": "event_unit_is_champion"})]}
			ui._add_label(row, Describe.condition(db(), d.get(name, {})), 12)
		"conditions":
			ui._add_label(row, "%d condition(s)" % d.get(name, []).size(), 12)

# A value is a number, or (Expression mode) a JSON value expression such as {"count":"allies"}.
func _value_editor(row, d, name, required):
	var v = d.get(name, null)
	var is_expr = typeof(v) == TYPE_DICTIONARY
	if is_expr:
		var edit = LineEdit.new()
		edit.text = JSON.stringify(v)
		edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		edit.tooltip_text = "Examples: {\"count\":\"allies\"}  {\"counter\":\"kills\"}  {\"add\":[1,{\"round\":true}]}"
		var apply = func(t):
			var parsed = JSON.parse_string(t)
			if parsed == null:
				note = "That expression is not valid JSON."
				show()
				return
			d[name] = ui.db._ints(parsed)
			commit()
		edit.text_submitted.connect(apply)
		row.add_child(edit)
		_btn(row, "Number", func(): d[name] = 1; commit())
	else:
		var spin = SpinBox.new()
		spin.min_value = -99
		spin.max_value = 99
		spin.value = int(v) if v != null else 0
		spin.value_changed.connect(func(x): d[name] = int(x); commit())
		row.add_child(spin)
		_btn(row, "Expression", func(): d[name] = {"count": "allies"}; commit())
		if not required and v != null:
			_btn(row, "Clear", func(): d.erase(name); commit())
