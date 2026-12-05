extends RefCounted
# In-game content studio: list, search and filter content; edit it with forms and a visual
# TRIGGER -> CONDITIONS -> EFFECTS -> RESTRICTIONS rule builder; preview, validate, undo/redo,
# duplicate, save, playtest, import and export. All changes go through StudioModel.
const LazyList = preload("res://src/ui/lazy_list.gd")
const RelicRanksScript = preload("res://src/progression/relic_ranks.gd")
const ProgressionScript = preload("res://src/progression/progression.gd")
const VaultScript = preload("res://src/progression/vault.gd")
const StudioModel = preload("res://src/studio/studio_model.gd")
const Vocab = preload("res://src/content/vocabulary.gd")
const Describe = preload("res://src/content/describe.gd")
const UITheme = preload("res://src/ui/ui_theme.gd")
const CardView = preload("res://src/ui/card_view.gd")
const ArtFolder = preload("res://src/content/art_folder.gd")
const CardDB = preload("res://src/engine/card_db.gd")
const KIND_LABELS = {"cards": "Cards", "items": "Items", "powers": "Powers", "relics": "Relics", "decks": "Decks", "encounters": "Battles", "champions": "Champions",
	"constellations": "Stars", "adventures": "Maps", "economy": "Rewards", "quests": "Quests", "curses": "Curses", "duos": "Duos", "keywords": "Keywords"}
const GraphCanvas = preload("res://src/ui/graph_canvas.gd")
const AdventureStructure = preload("res://src/adventure/adventure_structure.gd")
const AdventureRun = preload("res://src/adventure/adventure_run.gd")
const StudioChampion = preload("res://src/ui/studio_champion.gd")
const RuleFit = preload("res://src/studio/rule_fit.gd")
const KeywordFx = preload("res://src/ui/keyword_fx.gd")
const STAR_GLYPHS = {"star": "star", "bonus": "bonus", "regional": "power", "custom": "relic"}
const MAP_GLYPHS = {"encounter": "battle", "elite": "elite", "boss": "boss", "shop": "shop", "healer": "healer", "card": "card",
	"power": "power", "relic": "relic", "gold": "gold", "event": "event", "item": "item", "champion": "champion",
	"upgrade": "upgrade", "removal": "removal", "treasure": "treasure", "trader": "shop"}
const CURRENCY_LABELS = {"fragments": "Fragments", "wild_fragments": "Wild fragments", "star_crystals": "Star crystals",
	"nova_crystals": "Nova crystals", "gemstones": "Gemstones", "stardust": "Stardust"}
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
var pack_name = "My Content Pack"
var graph_node = ""     # selected star or stop in the graph editors
var link_mode = false
var canvas = null       # the graph editor on screen (tests drive it)
var champ = null        # the champion workshop page (src/ui/studio_champion.gd)
var return_to = []      # [kind, id] to go back to after opening a champion's part in its own editor
var id_moves = {}       # id -> id for renames that moved an entry (both ways), so undo/redo keep it selected
var fit_hint = {}       # after a trigger change: {"key": the ability as JSON, "notes": [...]} (RuleFit)

func _init(main_ui):
	ui = main_ui
	model = StudioModel.new(ui.db, ui.packs_root)
	champ = StudioChampion.new(self)

func db():
	return ui.db

# Lets generated rules text name your unsaved cards, items and keywords instead of showing their ids.
func _share_names():
	var names = {}
	for k in ["cards", "items", "keywords"]:
		names[k] = {}
		for id in model.pack.get(k, {}):
			names[k][id] = str(model.pack[k][id].get("name", id))
	Describe.extra_names = names

# ---------- screen ----------
func show():
	ui.screen = "studio"
	_names_cache = {}
	_resync()   # a reload (playtest, save) can take away the entry that was open, e.g. a bundled pack card
	_share_names()
	ui._clear_screen()
	var page = VBoxContainer.new()
	page.add_theme_constant_override("separation", 8)
	ui.screen_root.add_child(page)
	_toolbar(page)
	var tabs = HFlowContainer.new()   # wraps instead of pushing the page wider than the window
	tabs.add_theme_constant_override("h_separation", 2)
	page.add_child(tabs)
	for k in StudioModel.KINDS:
		UITheme.tab(_btn(tabs, KIND_LABELS[k], select_kind.bind(k)), k == kind).custom_minimum_size = Vector2(0, 38)
	# Export/import sit on their own row so the tabs never push the page wider than the window.
	var io = HFlowContainer.new()   # wraps on narrow windows instead of widening the page
	io.alignment = FlowContainer.ALIGNMENT_END
	io.add_theme_constant_override("h_separation", 6)
	io.add_theme_constant_override("v_separation", 4)
	page.add_child(io)
	UITheme.caption(ui._add_label(io, "PACK FILE", 11))
	var path = LineEdit.new()
	path.text = io_path
	path.custom_minimum_size.x = 260
	path.tooltip_text = "File used by Export and Import"
	path.text_changed.connect(func(t): io_path = t)
	io.add_child(path)
	_bar(io, "Export", on_export).tooltip_text = "Write your whole pack to the file on the left"
	_bar(io, "Import", on_import).tooltip_text = "Add entries from a pack file (they are validated first)"
	UITheme.caption(ui._add_label(io, "PACK NAME", 11))
	var pname = LineEdit.new()
	pname.text = pack_name
	pname.custom_minimum_size.x = 160
	pname.tooltip_text = "The name your content pack gets on the Packs screen"
	pname.text_changed.connect(func(t): pack_name = t)
	pname.text_submitted.connect(func(t): pack_name = t)
	io.add_child(pname)
	var as_pack = _bar(io, "Export as pack", on_export_pack)
	as_pack.custom_minimum_size.x = 140
	as_pack.tooltip_text = "Write everything you made as a content pack of its own (with its pictures) that the Packs screen installs"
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
	if not return_to.is_empty() and model.get_entry(return_to[0], return_to[1]) != null:
		var back_name = str(model.get_entry(return_to[0], return_to[1]).get("name", return_to[1]))
		_bar(row, "Back to " + back_name, go_back).custom_minimum_size.x = 160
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
		# Rows build as they scroll into view (LazyList): the card list alone has well over a thousand entries.
		LazyList.slot(list, Vector2(0, 28), _entry_row.bind(id, e), true)

# One entry of the list on the left.
func _entry_row(slot, id, e):
	var custom = model.is_custom(kind, id)
	var b = _btn(slot, "%s%s" % [e.get("name", id), "" if custom else "   base"], select_entry.bind(id))
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_font_override("font", ThemeDB.fallback_font)
	b.add_theme_font_size_override("font_size", 13)
	b.custom_minimum_size = Vector2(0, 28)
	b.clip_text = true
	# a name longer than the row ends in "..." and the whole name shows when the pointer or a held finger rests on it
	b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	b.tooltip_text = b.text
	if _row_boxes.is_empty():
		_row_boxes = [UITheme.box(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 0, 4), UITheme.box(Color(UITheme.GOLD, 0.12), UITheme.GOLD, 1, 4),
			UITheme.box(Color("#14205a"), Color(0, 0, 0, 0), 0, 4)]
	b.add_theme_stylebox_override("normal", _row_boxes[1] if id == selected else _row_boxes[0])
	b.add_theme_stylebox_override("hover", _row_boxes[2])
	b.add_theme_color_override("font_color", Color("#f3d48a") if custom else Color("#c8cde6"))

var _row_boxes = []   # the list rows' shared style boxes: plain, selected, hover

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
	scroll.name = "EditorScroll"
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# Sideways too when a row is wider than the room (a long field on a narrow window): with sideways scrolling
	# off, the widest row decided the whole screen's width and pushed its right-hand side off the window.
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	cols.add_child(scroll)
	var form = VBoxContainer.new()
	form.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	form.add_theme_constant_override("separation", 6)
	scroll.add_child(form)
	if selected == "":
		ui._add_label(form, "Pick something on the left, or press New to make your own.\nBase content is read-only: press Duplicate to make an editable copy.", 15)
		return
	if kind == "champions":
		if model.is_custom(kind, selected):
			champ.form(form)
		else:
			champ.base_form(form)
		return
	if not model.is_custom(kind, selected):
		ui._add_label(form, "This is base content (read-only). Press Duplicate to make an editable copy in your pack.", 14, UITheme.GOLD)
		ui._add_label(form, JSON.stringify(model.get_entry(kind, selected), "  "), 12, UITheme.DIM)
		return
	match kind:
		"cards":
			_card_form(form)
		"items":
			_item_form(form)
		"powers", "relics":
			_power_form(form)
		"decks":
			_deck_form(form)
		"encounters":
			_encounter_form(form)
		"champions":
			_champion_form(form)
		"constellations":
			_constellation_form(form)
		"adventures":
			_adventure_form(form)
		"economy":
			_economy_form(form)
		"quests":
			_quest_form(form)
		"curses":
			_curse_form(form)
		"duos":
			_duo_form(form)
		"keywords":
			_keyword_form(form)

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
	if kind == "champions":
		champ.preview(v)
		return
	var e = model.get_entry(kind, selected)
	if e == null:
		return   # gone since it was picked (deleted, or a pack entry no longer loaded after a reload)
	if kind == "cards" or kind in ["powers", "relics", "items"]:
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
	if kind == "constellations":
		var totals = {}
		for n in e.get("nodes", []):
			for k in n.get("cost", {}):
				totals[k] = int(totals.get(k, 0)) + int(n["cost"][k])
		var parts = []
		for k in totals:
			parts.append("%d %s" % [totals[k], CURRENCY_LABELS.get(k, k).to_lower()])
		ui._add_label(v, "%d nodes\nFull cost: %s" % [e.get("nodes", []).size(), ", ".join(PackedStringArray(parts)) if not parts.is_empty() else "free"], 13)
		var champ = db().champions.get(e.get("champion", ""), model.pack["champions"].get(e.get("champion", ""), {}))
		ui._add_label(v, "Champion: " + str(champ.get("name", e.get("champion", "?"))), 13, UITheme.DIM)
	if kind == "adventures":
		var counts = {}
		for n in e.get("nodes", []):
			counts[n.get("type", "?")] = int(counts.get(n.get("type", "?"), 0)) + 1
		var parts = []
		for t in counts:
			parts.append("%d %s" % [counts[t], t])
		ui._add_label(v, "%d stops: %s\nDifficulty %d" % [e.get("nodes", []).size(), ", ".join(PackedStringArray(parts)), int(e.get("difficulty", 1))], 13)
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
		if e.has("art"):
			info["art"] = e["art"]
		var pic = champ.kit.picture_of(e.get("id", ""))
		if pic != "":
			info["art_file"] = pic
		var names = []
		for kw in e.get("keywords", []):
			names.append(str(keyword_entry(kw).get("name", kw)))
		info["keywords"] = names
		if e.get("type", "") in ["unit", "equipment"]:
			info["power"] = e.get("power", 0)
			info["health"] = e.get("health", 0)
		if e.has("countdown"):
			info["countdown"] = e["countdown"]
		if e.get("type", "") == "spell":
			info["subtitle"] = str(e.get("speed", "")).capitalize() + " spell"
		elif e.has("subtypes"):
			info["subtitle"] = CardView.subtype_line(e)
	else:
		info["subtitle"] = str(e.get("rarity", "common")).capitalize() + {"relics": " relic", "items": " item"}.get(kind, " power")
		if kind in ArtFolder.KINDS:
			info["art_file"] = champ.kit.entry_picture(kind, e.get("id", "")) if kind in champ.kit.ENTRY_PICTURE_WIDTH else ArtFolder.find(kind, e.get("id", ""))
	return info

# ---------- actions ----------
func select_kind(k):
	kind = k
	return_to = []
	selected = ""
	graph_node = ""
	link_mode = false
	filter = ""
	cost_filter = -1
	note = ""
	show()

func select_entry(id):
	selected = id
	graph_node = ""
	fit_hint = {}
	working = model.get_entry(kind, id).duplicate(true)
	note = ""
	show()

func on_new():
	graph_node = ""
	if kind == "champions":
		champ.tab = "overview"   # a new champion starts on its first tab, whatever tab was open before
	selected = champ.kit.create() if kind == "champions" else model.create(kind)
	working = model.get_entry(kind, selected).duplicate(true)
	note = "Created %s." % selected
	show()

func on_duplicate():
	if selected == "":
		return
	if kind == "champions":
		var from = selected
		selected = champ.kit.duplicate(selected)
		note = "Copied the whole champion (%d parts) into your pack." % champ.kit.part_count(selected) if selected != "" else "Nothing to copy."
		if selected == "":
			selected = from
	else:
		selected = model.duplicate_entry(kind, selected)
		note = "Copied into your pack as %s." % selected
	working = model.get_entry(kind, selected).duplicate(true)
	show()

func on_delete():
	if kind == "champions" and model.is_custom(kind, selected):
		var n = champ.kit.delete(selected)
		note = "Deleted %s and %d of its parts (Undo brings them back)." % [selected, n - 1]
		selected = ""
		show()
		return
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
	# Undo or redo of a rename that moved the id: follow the entry to its other id.
	if selected != "" and model.get_entry(kind, selected) == null and id_moves.has(selected) and model.get_entry(kind, id_moves[selected]) != null:
		selected = id_moves[selected]
	if selected != "" and model.get_entry(kind, selected) == null:
		selected = ""
	if selected != "":
		working = model.get_entry(kind, selected).duplicate(true)

func on_save():
	var errors = model.validate_all()
	model.save_pack()
	var problems = ui.reload_content()
	_resync()
	note = "Saved. " + ("All content loaded." if problems.is_empty() and errors.is_empty() else
		"%d problem(s): entries with problems are left out of the game until fixed." % max(errors.size(), problems.size()))
	show()

func on_back():
	ui.show_menu()

# Opens one of a champion's parts (a form card, a constellation) in its own editor, with a way back.
func open_part(part_kind, id):
	var back = [kind, selected]
	select_kind(part_kind)
	return_to = back
	if model.get_entry(part_kind, id) != null:
		select_entry(id)

func go_back():
	var back = return_to
	select_kind(back[0])
	if model.get_entry(back[0], back[1]) != null:
		select_entry(back[1])

func _can_playtest():
	if kind == "champions":
		return selected != "" and model.is_custom(kind, selected) and champ.kit.check(selected)["errors"].is_empty()
	var entry = model.get_entry(kind, selected) if selected != "" else null
	return entry != null and kind in ["encounters", "cards", "adventures"] and model.validate_entry(kind, entry).is_empty()

# Encounters start as they are; a card gets a quick test battle with 6 copies in a basic deck.
func on_playtest():
	if not _can_playtest():
		return
	if kind == "champions":
		champ.playtest()
		return
	model.save_pack()
	ui.reload_content()
	if kind == "encounters":
		if ui.db.encounters.has(selected):
			ui.start_game(selected)
		return
	if kind == "adventures":
		playtest_adventure(selected, graph_node)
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

# Everything in your pack as an installable content pack, written beside the pack file (<pack id>.json).
func on_export_pack():
	var id = StudioModel.pack_id_for(pack_name)
	var path = "%s/%s.json" % [io_path.get_base_dir(), id if id != "" else "pack"]
	var r = model.export_as_pack(path, pack_name)
	note = ("Exported the pack %s to %s. Install it on the Packs screen (main menu, Packs)." % [pack_name, path]) if r["ok"] else r["error"]
	if r["ok"]:
		io_path = path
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
	# A new entry's id follows its name while it is still the one made from the old name ("New Unit" -> custom:new_unit).
	if kind != "champions" and model.is_custom(kind, old) and working.get("id", old) == old:
		var before = model.get_entry(kind, old)
		if before != null and str(before.get("name", "")) != str(working.get("name", "")) and model.is_auto_id(old, str(before.get("name", ""))):
			working["id"] = model.free_id(str(working.get("name", "")))
	if kind == "champions" and model.is_custom(kind, old):
		if not champ.commit(old):
			return
		selected = working.get("id", old)
		working = model.get_entry(kind, selected).duplicate(true)   # a rename may have moved its parts' ids
		_note_move(old, selected)
		show()
		return
	elif not model.update(kind, old, working):
		return
	selected = working.get("id", old)
	_note_move(old, selected)
	show()

func _note_move(old, now):
	if old != now and old != "":
		id_moves[old] = now
		id_moves[now] = old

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
	if multiline:
		# Card and rules texts: several lines (a new line shows as a line break on the card).
		var box = TextEdit.new()
		box.text = str(d.get(key, ""))
		box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		box.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
		box.scroll_fit_content_height = true
		box.custom_minimum_size.y = 64
		box.focus_exited.connect(func():
			if str(d.get(key, "")) != box.text:
				d[key] = box.text
				commit())
		row.add_child(box)
		return box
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

# Pickers of ids show names: "Name  (id)", your own entries first, then by name. Lists of plain words are left as they are.
const NAMED_KINDS = ["cards", "items", "powers", "relics", "decks", "champions", "constellations", "encounters", "adventures", "keywords"]
var _names_cache = {}
func name_of_id(id) -> String:
	if typeof(id) != TYPE_STRING or not id.contains(":"):
		return ""
	if _names_cache.has(id):
		return _names_cache[id]
	var out = ""
	for k in NAMED_KINDS:
		var e = model.pack.get(k, {}).get(id, null)
		if e == null:
			var table = db().get(k)
			if typeof(table) == TYPE_DICTIONARY:
				e = table.get(id, null)
		if e != null:
			out = str(e.get("name", ""))
			break
	_names_cache[id] = out
	return out

func _named_order(options):
	var named = {}
	for o in options:
		var n = name_of_id(o)
		if n != "":
			named[o] = n
	if named.is_empty():
		return [options, named]
	var sorted = options.duplicate()
	sorted.sort_custom(func(a, b):
		var ka = [0 if str(a) == "" else (1 if str(a).begins_with(StudioModel.PACK_ID + ":") else 2), str(named.get(a, a)).to_lower(), str(a)]
		var kb = [0 if str(b) == "" else (1 if str(b).begins_with(StudioModel.PACK_ID + ":") else 2), str(named.get(b, b)).to_lower(), str(b)]
		return ka < kb)
	return [sorted, named]

func _option(parent, options, current, on_pick, none_label = ""):
	var order = _named_order(options)
	options = order[0]
	var named = order[1]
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
		elif named.has(options[i]):
			label = "%s  (%s)" % [named[options[i]], options[i]]
		pick.add_item(label)
		pick.set_item_metadata(i, options[i])
	var at = options.find(current)
	pick.select(at if at >= 0 else 0)
	pick.item_selected.connect(func(i): on_pick.call(pick.get_item_metadata(i)))
	parent.add_child(pick)
	_add_search(parent, pick, on_pick)
	return pick

# ---------- search in long drop-downs ----------
# A drop-down with more than SEARCH_AT choices gets a "Find" button: a box where typing part of a name (or id)
# narrows the list; Enter or a click picks. search_popup is the open box (tests drive it).
const SEARCH_AT = 20
const SEARCH_SHOWN = 200
var search_popup = null

func _add_search(parent, pick, on_pick):
	if pick.item_count <= SEARCH_AT:
		return
	var find = _btn(parent, "Find", func(): open_search(pick, on_pick))
	find.tooltip_text = "Search this list of %d by name" % pick.item_count

# Indexes of the labels that hold every word of the query (case ignored), in list order.
static func search_matches(labels, query) -> Array:
	var words = str(query).to_lower().split(" ", false)
	var out = []
	for i in range(labels.size()):
		var l = str(labels[i]).to_lower()
		var ok = true
		for w in words:
			if not l.contains(w):
				ok = false
				break
		if ok:
			out.append(i)
	return out

func open_search(pick, on_pick):
	close_search()
	var labels = []
	for i in range(pick.item_count):
		labels.append(pick.get_item_text(i))
	var popup = PopupPanel.new()
	popup.name = "SearchPopup"
	var v = VBoxContainer.new()
	v.custom_minimum_size = Vector2(420, 360)
	popup.add_child(v)
	var box = LineEdit.new()
	box.name = "SearchBox"
	box.placeholder_text = "type part of a name, then Enter"
	v.add_child(box)
	var list = ItemList.new()
	list.name = "SearchList"
	list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(list)
	var count = Label.new()
	count.add_theme_font_size_override("font_size", 12)
	v.add_child(count)
	var fill = func(q):
		list.clear()
		var hits = search_matches(labels, q)
		for i in hits.slice(0, SEARCH_SHOWN):
			list.add_item(labels[i])
			list.set_item_metadata(list.item_count - 1, i)
		count.text = "%d of %d" % [hits.size(), labels.size()] + (" (first %d shown)" % SEARCH_SHOWN if hits.size() > SEARCH_SHOWN else "")
	var choose = func(row):
		if row < 0 or row >= list.item_count:
			return
		var i = int(list.get_item_metadata(row))
		close_search()
		pick.select(i)
		on_pick.call(pick.get_item_metadata(i))
	fill.call("")
	box.text_changed.connect(func(t): fill.call(t))
	box.text_submitted.connect(func(_t): choose.call(0))
	list.item_activated.connect(func(row): choose.call(row))
	list.item_clicked.connect(func(row, _at, _button): choose.call(row))
	popup.popup_hide.connect(func():
		if search_popup == popup:
			search_popup = null
		popup.queue_free())
	pick.add_child(popup)
	search_popup = popup
	if pick.is_inside_tree():
		popup.popup(Rect2i(Vector2i(pick.get_screen_position()) + Vector2i(0, int(pick.size.y)), Vector2i(420, 360)))
		box.grab_focus.call_deferred()
	return popup

func close_search():
	if search_popup != null and is_instance_valid(search_popup):
		var p = search_popup
		search_popup = null
		if p.visible:
			p.hide()
		else:
			p.queue_free()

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
	for id in db().content_card_ids():
		# Only cards the studio model knows (the game's content can hold bundled pack cards the model does not see).
		if (not unit_only or db().cards[id]["type"] == "unit") and model.get_entry("cards", id) != null:
			out.append(id)
	for id in model.pack["cards"]:
		if not out.has(id) and (not unit_only or model.pack["cards"][id].get("type", "") == "unit"):
			out.append(id)
	out.sort()
	return out

# Every keyword (base, packs and your own), sorted by name.
func keyword_ids():
	var ids = _ids_of("keywords")
	ids.sort_custom(func(a, b): return [str(keyword_entry(a).get("name", a)).to_lower(), a] < [str(keyword_entry(b).get("name", b)).to_lower(), b])
	return ids

func keyword_entry(kw):
	var e = model.pack.get("keywords", {}).get(kw, null)
	if e == null:
		e = db().keywords.get(kw, {})
	return e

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

const CARD_TARGET_LABELS = {"any_unit": "Any unit", "ally_unit": "An ally", "enemy_unit": "An enemy unit", "any_landmark": "Any landmark",
	"ally_landmark": "Your landmark", "enemy_landmark": "An enemy landmark", "ally_countdown": "Your landmark or unit with a countdown"}
# Up to three picks: the first is "target"; with a second or third the card also lists them all in "targets"
# (effects then aim at chosen, chosen2, chosen3 or all_chosen).
func _spell_targets(form, d):
	var picks = d.get("targets", [])
	if typeof(picks) != TYPE_ARRAY or picks.is_empty():
		picks = [d.get("target", "")]
	var labels = ["Spell target", "Second target", "Third target"]
	for slot in range(3):
		if slot > 0 and (picks.size() < slot or str(picks[slot - 1]) == ""):
			break
		var row = _row(form, labels[slot])
		var at = slot
		_labeled_option(row, [""] + Vocab.CARD_TARGETS, CARD_TARGET_LABELS, picks[slot] if slot < picks.size() else "", func(v):
			var next = picks.slice(0, at)
			if v != "":
				next.append(v)
				next.append_array(picks.slice(at + 1).filter(func(x): return x != ""))
			_set_spell_targets(d, next)
			commit(), "(no target)" if slot == 0 else "(none)")

static func _set_spell_targets(d, picks):
	d.erase("targets")
	d.erase("target")
	if picks.is_empty():
		return
	d["target"] = picks[0]
	if picks.size() > 1:
		d["targets"] = picks.slice(0, 3)

func _champion_card_ids():
	var out = []
	for id in _card_ids(true):
		if db().cards.get(id, model.pack["cards"].get(id, {})).get("champion", false):
			out.append(id)
	return out

# ---------- kind forms ----------
func _card_form(form):
	var d = working
	_section(form, "CARD")
	_text(form, "Id", d, "id")
	_text(form, "Name", d, "name")
	_enum(form, "Type", Vocab.CARD_TYPES, d, "type")
	_fix_card_shape(d)
	_int(form, "Mana cost", d, "cost", 0, 100)
	if d["type"] in ["unit", "equipment"]:
		_int(form, "Power", d, "power", 0, 99)
		_int(form, "Health", d, "health", 0 if d["type"] == "equipment" else 1, 99)
	if d["type"] == "spell":
		_enum(form, "Speed", Vocab.SPEEDS, d, "speed")
		_spell_targets(form, d)
		_enum(form, "Champion spell of", [""] + _champion_card_ids(), d, "champion_spell_of", "(not a champion spell)")
	if d["type"] == "landmark":
		_int(form, "Countdown (0 = none)", d, "countdown", 0, 20)
		if int(d.get("countdown", 0)) == 0:
			d.erase("countdown")
	if d["type"] == "unit":
		_bool(form, "Champion", d, "champion")
	_bool(form, "Token (not in decks)", d, "token")
	_enum(form, "Rarity", [""] + Vocab.RARITIES, d, "rarity", "(not set)")
	_text(form, "Region", d, "region").placeholder_text = "empty: the region of its champion"
	_subtypes(form, d)
	_card_picture(form, d)
	_art(form, d)
	_text(form, "Card text", d, "text", true)
	_text(form, "Flavour text", d, "flavor").placeholder_text = "optional, shown in the card details"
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
		for key in ["speed", "effects", "target", "targets", "champion_spell_of"]:
			d.erase(key)
	if t != "landmark":
		d.erase("countdown")
	if t != "unit":
		d.erase("champion")
		d.erase("level_up")
		d.erase("level_paths")

# A picture for any card of your pack: borrowed from the game's art, or a file on this computer (copied into the pack).
var card_picture_path = ""
func _card_picture(form, d):
	var pic = StudioModel.image_of(model.pack["cards"].get(selected, {}))
	var row = _row(form, "Picture")
	var pic_label = ui._add_label(row, pic if pic != "" else "(none: the emblem and hue below paint the card)", 13)
	pic_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pic_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART   # a long file name wraps instead of widening the form
	pic_label.custom_minimum_size.x = 120
	_btn(row, "Close the art gallery" if champ.gallery_open else "Choose from game art", func(): champ.gallery_open = not champ.gallery_open; show())
	if pic != "":
		_btn(row, "Use the emblem instead", func():
			champ.kit.clear_card_picture([selected])
			_resync()
			note = "Picture removed."
			show())
	if champ.gallery_open:
		champ._gallery(form, use_card_picture)
	var frow = _row(form, "Picture file")
	var path = LineEdit.new()
	path.text = card_picture_path
	path.placeholder_text = "a .png, .jpg or .webp on this computer"
	path.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	path.text_changed.connect(func(t): card_picture_path = t)
	path.text_submitted.connect(func(t): card_picture_path = t; use_card_picture(t))
	frow.add_child(path)
	_btn(frow, "Use", func(): use_card_picture(card_picture_path))

# A picture for a relic, power, card item or keyword of your pack (ChampionKit.set_entry_picture).
var entry_picture_path = ""
func _entry_picture(form):
	var label = "Icon" if kind == "keywords" else "Picture"
	var pic = StudioModel.image_of(model.pack[kind].get(selected, {}))
	var row = _row(form, label)
	var shown = champ.kit.entry_picture(kind, selected)
	if shown != "":
		var tex = load("res://src/ui/card_widget.gd").texture(shown)
		if tex != null:
			var icon = TextureRect.new()
			icon.texture = tex
			icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			icon.custom_minimum_size = Vector2(40, 40)
			row.add_child(icon)
	var none = "(none: a plain diamond)" if kind == "keywords" else "(none: the painted emblem)"
	var what = ui._add_label(row, pic.get_file() if pic != "" else (none if shown == "" else "(from the art folder)"), 13)
	what.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	what.clip_text = true
	what.custom_minimum_size.x = 40
	_btn(row, "Close the gallery" if champ.gallery_open else ("Keyword icons" if kind == "keywords" else "Game art"), func(): champ.gallery_open = not champ.gallery_open; show())
	if pic != "":
		_btn(row, "Remove", func():
			champ.kit.clear_entry_picture(kind, selected)
			_resync()
			note = label + " removed."
			show())
	if champ.gallery_open:
		champ._gallery(form, use_entry_picture, champ.kit.PICTURE_POOLS[kind])
	var frow = _row(form, label + " file")
	var path = LineEdit.new()
	path.text = entry_picture_path
	path.placeholder_text = "a .png, .jpg or .webp on this computer"
	path.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	path.text_changed.connect(func(t): entry_picture_path = t)
	path.text_submitted.connect(func(t): entry_picture_path = t; use_entry_picture(t))
	frow.add_child(path)
	_btn(frow, "Use", func(): use_entry_picture(entry_picture_path))

func use_entry_picture(path):
	var err = champ.kit.set_entry_picture(kind, selected, path)
	load("res://src/ui/card_widget.gd")._textures.erase(champ.kit.entry_picture(kind, selected))
	_resync()
	note = ("Icon set." if kind == "keywords" else "Picture set.") if err == "" else err
	if err == "":
		champ.gallery_open = false
	show()
	return err

func use_card_picture(path):
	var err = champ.kit.set_card_picture([selected], path)
	load("res://src/ui/card_widget.gd")._textures.erase(champ.kit.picture_of(selected))
	_resync()
	note = "Picture set." if err == "" else err
	if err == "":
		champ.gallery_open = false
	show()
	return err

# Card art: an emblem and a hue for the painted scene (no image files needed).
func _art(form, d):
	var look = d.get("art", {}).duplicate()
	var row = _row(form, "Art emblem")
	var pick = OptionButton.new()
	pick.add_item("(card type sigil)")
	for m in Vocab.ART_MOTIFS:
		pick.add_item(m.capitalize())
	pick.selected = Vocab.ART_MOTIFS.find(look.get("motif", "")) + 1
	pick.item_selected.connect(func(i):
		if i == 0:
			look.erase("motif")
		else:
			look["motif"] = Vocab.ART_MOTIFS[i - 1]
		_set_art(d, look))
	row.add_child(pick)
	var hue_row = _row(form, "Art hue")
	var hue = SpinBox.new()
	hue.min_value = -1
	hue.max_value = 359
	hue.value = int(look.get("hue", -1))
	hue.value_changed.connect(func(v):
		if int(v) < 0:
			look.erase("hue")
		else:
			look["hue"] = int(v)
		_set_art(d, look))
	hue_row.add_child(hue)

func _set_art(d, look):
	if look.is_empty():
		d.erase("art")
	else:
		d["art"] = look.duplicate()
	commit()

# Subtypes are typed as words separated by commas ("soldier, construct").
func _subtypes(form, d):
	var row = _row(form, "Subtypes")
	var edit = LineEdit.new()
	edit.text = ", ".join(d.get("subtypes", []))
	edit.placeholder_text = "e.g. soldier, construct"
	edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var apply = func(t):
		var list = []
		for part in t.split(","):
			var w = part.strip_edges().to_lower().replace(" ", "_")
			if w != "" and not list.has(w):
				list.append(w)
		if list == d.get("subtypes", []):
			return
		if list.is_empty():
			d.erase("subtypes")
		else:
			d["subtypes"] = list
		commit()
	edit.text_submitted.connect(apply)
	edit.focus_exited.connect(func(): apply.call(edit.text))
	row.add_child(edit)
	return edit

func _keywords(form, d):
	_section(form, "KEYWORDS")
	var flow = HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 6)
	flow.add_theme_constant_override("v_separation", 6)
	form.add_child(flow)
	for kw in keyword_ids():
		var k = keyword_entry(kw)
		var box = Button.new()
		box.toggle_mode = true
		box.text = str(k.get("name", kw))
		box.tooltip_text = str(k.get("text", ""))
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
	# Three shapes: no level-up, one form (level_up), or branching paths (level_paths).
	var modes = ["none", "one", "paths"]
	var labels = {"none": "Does not level up", "one": "Levels up into one form", "paths": "Branching paths (several forms)"}
	var mode = "paths" if d.has("level_paths") else ("one" if d.has("level_up") else "none")
	var row = _row(form, "Level up")
	_labeled_option(row, modes, labels, mode, func(m):
		if m == mode:
			return
		var into = _first_form(d)
		d.erase("level_up")
		d.erase("level_paths")
		if m == "one":
			d["level_up"] = {"counter": "self_kills", "at_least": 2, "into": into}
		elif m == "paths":
			d["level_paths"] = [{"id": "path_a", "name": "Path A", "counter": "self_kills", "at_least": 2, "into": into},
				{"id": "path_b", "name": "Path B", "counter": "blocks", "at_least": 3, "into": into}]
		commit())
	if mode == "one":
		var lu = d["level_up"]
		_enum(form, "Counts", Vocab.LEVEL_COUNTERS, lu, "counter")
		_int(form, "At least", lu, "at_least", 1, 99)
		_enum(form, "Becomes", _card_ids(true), lu, "into")
	elif mode == "paths":
		ui._add_label(form, "The first path whose counter is reached wins. Paths that finish together (or share a counter and number) let the player choose. A path can need a power (for example a star power) or conditions to be open.", 12, UITheme.DIM).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		var paths = d["level_paths"]
		for i in range(paths.size()):
			var path = paths[i]
			var head = _row(form, "Path %d" % (i + 1))
			ui._add_label(head, CardView.path_name(path), 13, UITheme.GOLD)
			if paths.size() > 1:
				_btn(head, "Remove", func(): paths.remove_at(i); commit())
			_btn(head, "Duplicate", func():
				var copy = path.duplicate(true)
				copy["id"] = str(path.get("id", "path")) + "_copy"
				paths.insert(i + 1, copy)
				commit())
			_text(form, "  Id", path, "id")
			_text(form, "  Name", path, "name")
			_enum(form, "  Counts", Vocab.LEVEL_COUNTERS, path, "counter")
			_int(form, "  At least", path, "at_least", 1, 99)
			_enum(form, "  Becomes", _card_ids(true), path, "into")
			_enum(form, "  Needs power", [""] + _ids_of("powers") + _ids_of("relics"), path, "requires_power", "(always open)")
			_conditions_editor(form, path, "conditions", 1)
		if paths.size() < 6:
			_btn(form, "+ Add path", func():
				paths.append({"id": "path_%d" % (paths.size() + 1), "name": "Path %d" % (paths.size() + 1), "counter": "self_kills", "at_least": 2, "into": _first_form(d)})
				commit()).size_flags_horizontal = Control.SIZE_SHRINK_BEGIN

# A sensible "becomes" for a new level-up rule: the form it already had, else the first unit card.
func _first_form(d):
	var forms = CardDB.level_forms(d)
	if not forms.is_empty() and forms[0] != "":
		return forms[0]
	var ids = _card_ids(true)
	return ids[0] if not ids.is_empty() else ""

# Your own keywords: a name, rules text and the abilities every unit with the keyword has ("me" is that unit).
func _keyword_form(form):
	var d = working
	_section(form, "KEYWORD")
	_text(form, "Id", d, "id")
	_text(form, "Name", d, "name")
	_text(form, "Rules text", d, "text", true)
	_btn(form, "Use generated rules text", func(): d["text"] = Describe.entry_text(db(), d); commit()).size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	if model.is_custom(kind, selected):
		_entry_picture(form)
	_bool(form, "Stacks (shows a count)", d, "stacking")
	_bool(form, "Harmful (Cleanse removes it)", d, "harmful")
	_int_signed(form, "AI likes it (per stack)", d, "ai_value")
	if d.get("stacking", false):
		var per = d.get("stat_per_stack", {})
		d["stat_per_stack"] = per
		_int_signed(form, "Power per stack", per, "power")
		_int_signed(form, "Health per stack", per, "health")
		if per.is_empty():
			d.erase("stat_per_stack")
	else:
		d.erase("stat_per_stack")
	_enum(form, "Board look", [""] + KeywordFx.ORDER, d, "board_fx", "(none)")
	ui._add_label(form, "Every unit with this keyword has the abilities below; \"me\" is that unit. Give the keyword to cards on the Cards tab.", 12, UITheme.DIM).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_abilities_editor(form, d)

func _power_form(form):
	var d = working
	_section(form, "RELIC" if kind == "relics" else "POWER")
	_text(form, "Id", d, "id")
	_text(form, "Name", d, "name")
	_enum(form, "Rarity", Vocab.RARITIES, d, "rarity")
	_text(form, "Text", d, "text", true)
	_btn(form, "Use generated rules text", func(): d["text"] = Describe.entry_text(db(), d); commit()).size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	if model.is_custom(kind, selected):
		_entry_picture(form)
	if kind == "relics":
		_enum(form, "Only for champion", [""] + _ids_of("champions"), d, "champion", "(any champion)")
	_abilities_editor(form, d)

# Card items: what they go on, what they change and what they add.
func _item_form(form):
	var d = working
	_section(form, "CARD ITEM")
	_text(form, "Id", d, "id")
	_text(form, "Name", d, "name")
	_enum(form, "Rarity", Vocab.RARITIES, d, "rarity")
	_text(form, "Text", d, "text", true)
	_btn(form, "Use generated rules text", func(): d["text"] = Describe.entry_text(db(), d); commit()).size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	if model.is_custom(kind, selected):
		_entry_picture(form)
	_section(form, "GOES ON")
	var slots = d.get("applies_to", [])
	d["applies_to"] = slots
	var flow = HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 6)
	form.add_child(flow)
	for slot in Vocab.ITEM_SLOTS:
		var b = Button.new()
		b.toggle_mode = true
		b.text = {"unit": "Followers", "champion": "Champions", "spell": "Spells", "equipment": "Equipment", "landmark": "Landmarks"}[slot]
		b.button_pressed = slots.has(slot)
		UITheme.chip(b, b.button_pressed)
		b.toggled.connect(func(on):
			if on and not slots.has(slot):
				slots.append(slot)
			elif not on and slots.size() > 1:
				slots.erase(slot)
			commit())
		flow.add_child(b)
	_enum(form, "Only for champion", [""] + _ids_of("champions"), d, "champion", "(any)")
	_section(form, "CHANGES")
	_int_signed(form, "Power", d, "power")
	_int_signed(form, "Health", d, "health")
	_int_signed(form, "Mana cost", d, "cost")
	if slots == ["landmark"]:
		_int_signed(form, "Countdown", d, "countdown")
	else:
		d.erase("countdown")
	if slots.has("spell"):
		for key in ["keywords", "abilities"]:
			d.erase(key)
	else:
		_keywords(form, d)
		if d.get("keywords", []).is_empty():
			d.erase("keywords")
	if slots == ["spell"]:
		_bool(form, "Spell happens twice", d, "cast_again")
		_section(form, "EXTRA SPELL EFFECTS")
		if d.get("effects", []).is_empty():
			d.erase("effects")
			_btn(form, "Add an extra effect", func(): d["effects"] = [{"op": "draw", "amount": 1}]; commit()).size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		else:
			_effects_editor(form, d, "effects", 0)
	else:
		d.erase("effects")
		d.erase("cast_again")
		if not slots.has("spell"):
			_abilities_editor(form, d)

# A -9..9 number that is left out of the data when it is 0.
func _int_signed(form, label, d, key):
	var row = _row(form, label)
	var spin = SpinBox.new()
	spin.min_value = -9
	spin.max_value = 9
	spin.value = int(d.get(key, 0))
	spin.value_changed.connect(func(v):
		if int(v) == 0:
			d.erase(key)
		else:
			d[key] = int(v)
		commit())
	row.add_child(spin)
	return spin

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
			_enum(form, "AI level", [""] + Vocab.AI_LEVELS, s, "ai_level", "(player's setting)")
			if s.get("ai_level", "") == "":
				s.erase("ai_level")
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
	_id_list(form, "Support cards", d, "support_cards", _card_ids(), true)
	if d.get("support_cards", []).is_empty():
		d.erase("support_cards")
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
func _id_list(form, label, d, key, options, repeats = false, name_kind = ""):
	var list = d.get(key, [])
	d[key] = list
	var row = _row(form, label)
	var names = []
	for id in list:
		var c = model.get_entry(name_kind if name_kind != "" else "cards", id)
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
		_labeled_option(trig, trigger_ids, Vocab.TRIGGERS, a.get("trigger", ""), func(t): change_trigger(d, a, t))
		if not fit_hint.is_empty() and fit_hint.get("key", "") == JSON.stringify(a):
			_fit_panel(box, d, a)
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

# Changing a trigger fixes words that no longer fit (RuleFit) and shows what changed.
func change_trigger(d, a, t):
	if t == a.get("trigger", ""):
		return
	var fit = RuleFit.retrigger(db(), d, a, t, str(d.get("type", "")) == "unit")
	fit_hint = {}
	if not fit["notes"].is_empty() or not fit["suggest"].is_empty():
		fit_hint = {"key": JSON.stringify(a), "notes": fit["notes"]}
	commit()

func _fit_panel(box, d, a):
	var panel = PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UITheme.box(Color(0.22, 0.18, 0.06, 0.9), Color(0.8, 0.65, 0.25), 1, 6))
	box.add_child(panel)
	var v = VBoxContainer.new()
	panel.add_child(v)
	ui._add_label(v, "Trigger changed", 13, UITheme.GOLD)
	for n in fit_hint.get("notes", []):
		ui._add_label(v, n, 12).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	for path in RuleFit.suggestions(a):
		var row = HBoxContainer.new()
		v.add_child(row)
		var l = ui._add_label(row, RuleFit.describe_suggestion(a, path), 12)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_btn(row, "Aim at that unit", func():
			var before = Describe.ability(db(), a)
			RuleFit.aim_at_unit(a, path)
			if typeof(d.get("text")) == TYPE_STRING:
				d["text"] = str(d["text"]).replace(before, Describe.ability(db(), a))
			fit_hint["key"] = JSON.stringify(a)
			commit())
	_btn(v, "OK", func(): fit_hint = {}; show()).size_flags_horizontal = Control.SIZE_SHRINK_BEGIN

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
	_add_search(parent, pick, on_pick)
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

# A drop-down of condition kinds, written as their rules text.
func _condition_kind(row, current, on_pick):
	var labels = {}
	for t in Vocab.CONDITIONS:
		labels[t] = Vocab.CONDITIONS[t]["text"].replace("{", "<").replace("}", ">")
	return _labeled_option(row, Vocab.CONDITIONS.keys(), labels, current, on_pick)

func _conditions_editor(form, owner, key, depth, title = "Only if", drop_when_empty = true):
	var list = owner.get(key, [])
	var row = _row(form, title)
	if list.is_empty():
		ui._add_label(row, "(always)" if drop_when_empty else "(none yet)", 12, UITheme.DIM)
	for i in range(list.size()):
		var c = list[i]
		var line = _row(form, "  condition")
		_condition_kind(line, c.get("type", ""), func(t):
			if t != c.get("type", ""):
				list[i] = Vocab.default_condition(t)
				commit())
		_btn(line, "Remove", func():
			list.remove_at(i)
			if list.is_empty() and drop_when_empty:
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
			# optional keyword settings (such as "with keyword") start empty instead of showing the first keyword
			var kws = keyword_ids() if required else [""] + keyword_ids()
			_option(row, kws, d.get(name, ""), func(k):
				if k == "":
					d.erase(name)
				else:
					d[name] = k
				commit(), "(none)")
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
			_option(row, ["enemy", "own"], d.get(name, "own" if d.get("op", "") in ["draw", "discard", "shuffle_into_deck"] else "enemy"), func(x): d[name] = x; commit())
		"until":
			_option(row, ["", "round_end"], d.get(name, ""), func(x):
				if x == "":
					d.erase(name)
				else:
					d[name] = x
				commit(), "(for good)")
		"card_type":
			if required:
				_option(row, Vocab.CARD_TYPES, d.get(name, "unit"), func(x): d[name] = x; commit())
			else:
				_option(row, [""] + Vocab.CARD_TYPES, d.get(name, ""), func(x):
					if x == "":
						d.erase(name)
					else:
						d[name] = x
					commit(), "(any)")
		"hand":
			_labeled_option(row, Vocab.HAND_CARDS.keys(), Vocab.HAND_CARDS, d.get(name, "hand"), func(x): d[name] = x; commit())
		"pick":
			_labeled_option(row, Vocab.PICKS.keys(), Vocab.PICKS, d.get(name, "cheapest"), func(x): d[name] = x; commit())
		"zone":
			_labeled_option(row, Vocab.ZONES.keys(), Vocab.ZONES, d.get(name, "deck"), func(x): d[name] = x; commit())
		"rarity":
			_option(row, Vocab.RARITIES, d.get(name, "common"), func(x): d[name] = x; commit())
		"season":
			_option(row, Vocab.SEASON_NAMES, d.get(name, "spring"), func(x): d[name] = x; commit())
		"knot_pick":
			_labeled_option(row, Vocab.KNOT_PICKS.keys(), Vocab.KNOT_PICKS, d.get(name, "cheapest"), func(x): d[name] = x; commit())
		"summon_side":
			_labeled_option(row, Vocab.SUMMON_SIDES.keys(), Vocab.SUMMON_SIDES, d.get(name, "own"), func(x): d[name] = x; commit())
		"item":
			_option(row, _ids_of("items"), d.get(name, ""), func(x): d[name] = x; commit())
		"compare":
			_option(row, Vocab.COMPARE_OPS, d.get(name, ">="), func(x): d[name] = x; commit())
		"bool":
			var box = CheckBox.new()
			box.button_pressed = d.get(name, false) == true
			box.toggled.connect(func(on):
				if on:
					d[name] = true
				else:
					d.erase(name)
				commit())
			row.add_child(box)
		"power":
			_option(row, _ids_of("powers") + _ids_of("relics"), d.get(name, ""), func(x): d[name] = x; commit())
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
			# "not": one condition, edited in place (its kind, then its own settings)
			if depth >= MAX_UI_DEPTH:
				ui._add_label(row, Describe.condition(db(), d.get(name, {})), 12)
			else:
				var inner = d.get(name, {"type": "event_unit_is_champion"})
				d[name] = inner
				_condition_kind(row, inner.get("type", ""), func(t):
					if t != inner.get("type", ""):
						d[name] = Vocab.default_condition(t)
						commit())
				var spec = Vocab.CONDITIONS.get(inner.get("type", ""), {"params": {}})
				for pname in spec["params"]:
					_param_editor(form, inner, pname, spec["params"][pname], depth + 1, pname in spec.get("required", []))
		"conditions":
			# "any of": a list of conditions, any one of which is enough
			if depth >= MAX_UI_DEPTH:
				ui._add_label(row, "%d condition(s)" % d.get(name, []).size(), 12)
			else:
				ui._add_label(row, "(any one of the conditions below)", 12, UITheme.DIM)
				if typeof(d.get(name)) != TYPE_ARRAY:
					d[name] = []
				_conditions_editor(form, d, name, depth + 1, "    any of", false)

# A value: a number, or a number that scales: the count of something (allies, cards in hand...) or a counter
# (your own, raised by Add to counter effects), times a multiplier, plus a bonus. Anything else (min, max...)
# stays editable as an expression typed in the box ("Advanced").
const COUNT_LABELS = {"allies": "your allies", "enemies": "enemy units", "hand": "cards in your hand", "deck": "cards in your deck",
	"enemy_deck": "cards in the enemy deck", "landmarks": "your landmarks", "equipped_allies": "your equipped allies",
	"dead_allies": "allies that died this battle", "spell_mana": "your spell mana", "mana": "your mana", "gems": "your mana gems",
	"levelups": "level-ups this battle", "fine_items": "fine items on your allies", "din": "the Din", "masks": "your Masks", "season": "the season",
	"attackers": "your attacking units", "enemy_hand": "cards in the enemy's hand"}
const VALUE_MODES = {"number": "Number", "count": "Count of...", "counter": "Counter...", "advanced": "Advanced"}

# Splits a value into [mode, base, times, plus]; mode "advanced" when it is not one of the simple shapes.
static func value_parts(v) -> Array:
	if typeof(v) != TYPE_DICTIONARY:
		return ["number", int(v) if v != null else 0, 1, 0]
	var plus = 0
	var inner = v
	if v.size() == 1 and v.has("add") and typeof(v["add"]) == TYPE_ARRAY and v["add"].size() == 2 and typeof(v["add"][1]) in [TYPE_INT, TYPE_FLOAT]:
		inner = v["add"][0]
		plus = int(v["add"][1])
	var times = 1
	if typeof(inner) == TYPE_DICTIONARY and inner.size() == 1 and inner.has("mul") and typeof(inner["mul"]) == TYPE_ARRAY and inner["mul"].size() == 2 and typeof(inner["mul"][1]) in [TYPE_INT, TYPE_FLOAT]:
		times = int(inner["mul"][1])
		inner = inner["mul"][0]
	if typeof(inner) == TYPE_DICTIONARY and inner.size() == 1 and inner.has("count") and COUNT_LABELS.has(str(inner["count"])):
		return ["count", inner, times, plus]
	if typeof(inner) == TYPE_DICTIONARY and inner.has("counter") and inner.size() <= 2 and (inner.size() == 1 or inner.has("scope")):
		return ["counter", inner, times, plus]
	return ["advanced", v, 1, 0]

static func value_join(base, times, plus):
	var v = base
	if times != 1:
		v = {"mul": [v, times]}
	if plus != 0:
		v = {"add": [v, plus]}
	return v

func _value_editor(row, d, name, required):
	var parts = value_parts(d.get(name, null))
	var mode = parts[0]
	_labeled_option(row, VALUE_MODES.keys(), VALUE_MODES, mode, func(m):
		if m == mode:
			return
		match m:
			"number":
				d[name] = 1
			"count":
				d[name] = {"count": "allies"}
			"counter":
				d[name] = {"counter": "my_counter"}
			"advanced":
				d[name] = {"add": [1, {"count": "allies"}]}
		commit()).custom_minimum_size.x = 110
	match mode:
		"number":
			var spin = SpinBox.new()
			spin.min_value = -99
			spin.max_value = 99
			spin.value = int(parts[1]) if d.get(name, null) != null else 0
			spin.value_changed.connect(func(x): d[name] = int(x); commit())
			row.add_child(spin)
			if not required and d.get(name, null) != null:
				_btn(row, "Clear", func(): d.erase(name); commit())
			return
		"advanced":
			var edit = LineEdit.new()
			edit.text = JSON.stringify(d[name])
			edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			edit.tooltip_text = "Examples: {\"count\":\"allies\"}  {\"counter\":\"kills\"}  {\"add\":[1,{\"round\":true}]}  {\"stacks\":\"sunder\"}  {\"spent\":true}"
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
			return
	var base = parts[1]
	var write = func(new_base, times, plus): d[name] = value_join(new_base, times, plus); commit()
	if mode == "count":
		_labeled_option(row, COUNT_LABELS.keys(), COUNT_LABELS, str(base["count"]), func(c): write.call({"count": c}, parts[2], parts[3]))
	else:
		var edit = LineEdit.new()
		edit.text = str(base["counter"])
		edit.placeholder_text = "counter name"
		edit.custom_minimum_size.x = 110
		edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var apply = func(t):
			var c = base.duplicate()
			c["counter"] = t.strip_edges()
			if t.strip_edges() != "" and c != base:
				write.call(c, parts[2], parts[3])
		edit.text_submitted.connect(apply)
		edit.focus_exited.connect(func(): apply.call(edit.text))
		row.add_child(edit)
		_labeled_option(row, ["game", "adventure"], {"game": "this battle", "adventure": "whole adventure"}, str(base.get("scope", "game")), func(sc):
			var c = base.duplicate()
			if sc == "game":
				c.erase("scope")
			else:
				c["scope"] = sc
			write.call(c, parts[2], parts[3])).custom_minimum_size.x = 110
	ui._add_label(row, "x", 13, UITheme.DIM)
	var times = SpinBox.new()
	times.min_value = -20
	times.max_value = 20
	times.value = parts[2]
	times.tooltip_text = "times"
	times.value_changed.connect(func(x): write.call(base, int(x), parts[3]))
	row.add_child(times)
	ui._add_label(row, "+", 13, UITheme.DIM)
	var plus = SpinBox.new()
	plus.min_value = -99
	plus.max_value = 99
	plus.value = parts[3]
	plus.tooltip_text = "plus"
	plus.value_changed.connect(func(x): write.call(base, parts[2], int(x)))
	row.add_child(plus)

# ---------- graph editors (constellations and adventure maps) ----------
# Draws the drag-and-drop canvas with its toolbar. `link_key` is "requires" (constellations: an arrow from a
# prerequisite to the star that needs it) or "next" (maps: an arrow along the route).
func _graph(form, d, link_key, glyphs, type_key, add_label):
	var nodes = d.get("nodes", [])
	d["nodes"] = nodes
	if _node(d, graph_node) == null:
		graph_node = ""
	var bar = HBoxContainer.new()
	bar.add_theme_constant_override("separation", 6)
	form.add_child(bar)
	_btn(bar, add_label, func(): add_graph_node(-999, -999)).tooltip_text = "Adds a node next to the selected one and links them"
	UITheme.chip(_btn(bar, "Linking: on" if link_mode else "Linking: off", func(): link_mode = not link_mode; show()), link_mode).tooltip_text = \
		"When on, clicking another node adds or removes a link from the selected node (right-click always does)"
	var del = _btn(bar, "Delete node", func(): delete_graph_node(graph_node))
	del.disabled = graph_node == ""
	var hint = ui._add_label(form, "Drag to move. Double-click an empty spot to add. Right-click a node to link it to the selected one.", 12, UITheme.DIM)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var items = []
	var edges = []
	var starts = d.get("start", {}).get("nodes", []) if link_key == "next" else []
	for n in nodes:
		var caption = str(n.get("name", n["id"]))
		var sub = ""
		if link_key == "requires":
			caption = caption.split(": ")[-1]
			var cost = []
			for k in n.get("cost", {}):
				cost.append("%d %s" % [int(n["cost"][k]), CURRENCY_LABELS.get(k, k).split(" ")[-1].to_lower()])
			sub = ", ".join(PackedStringArray(cost))
		else:
			sub = str(n.get(type_key, ""))
		items.append({"id": n["id"], "x": int(n.get("x", 0)), "y": int(n.get("y", 0)), "glyph": glyphs.get(n.get(type_key, ""), "battle"),
			"caption": caption, "sub": sub, "start": starts.has(n["id"])})
		for other in n.get(link_key, []):
			edges.append([other, n["id"]] if link_key == "requires" else [n["id"], other])
	var scroll = ScrollContainer.new()
	form.add_child(scroll)
	canvas = GraphCanvas.new()
	canvas.setup(items, edges, graph_node, link_mode)
	var h = canvas.custom_minimum_size.y + 18
	scroll.custom_minimum_size = Vector2(0, min(h, 500))
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED if h <= 500 else ScrollContainer.SCROLL_MODE_AUTO
	scroll.add_child(canvas)
	canvas.node_selected.connect(func(id): graph_node = id; show())
	canvas.node_moved.connect(func(id, x, y):
		var n = _node(d, id)
		n["x"] = x
		n["y"] = y
		graph_node = id
		commit())
	canvas.link_toggled.connect(func(a, b): toggle_link(a, b))
	canvas.empty_cell.connect(func(x, y): add_graph_node(x, y))

func _node(d, id) -> Variant:
	for n in d.get("nodes", []):
		if n["id"] == id:
			return n
	return null

func _graph_key():
	return "requires" if kind == "constellations" else "next"

# Links a -> b (a route from a to b, or a as a prerequisite of b); a second call removes the link.
func toggle_link(a, b):
	var key = _graph_key()
	var owner = _node(working, b if key == "requires" else a)
	var other = a if key == "requires" else b
	if owner == null or _node(working, other) == null or a == b:
		return
	var list = owner.get(key, [])
	if list.has(other):
		list.erase(other)
		note = "Link removed."
	else:
		list.append(other)
		note = "Linked %s to %s." % [a, b]
	owner[key] = list
	commit()

func _free_node_id(prefix):
	var n = 1
	while _node(working, "%s%d" % [prefix, n]) != null:
		n += 1
	return "%s%d" % [prefix, n]

# Adds a node at a grid cell (or next to the selected node) and links it after the selected node.
func add_graph_node(x, y):
	var key = _graph_key()
	var sel = _node(working, graph_node)
	if x == -999:
		var base = sel if sel != null else {"x": -1, "y": 1}
		x = int(base.get("x", 0)) + 1
		y = int(base.get("y", 0))
		while _cell_taken(x, y):
			y += 1
	var id = _free_node_id("n" if key == "requires" else "s")
	var n
	if key == "requires":
		n = {"id": id, "name": "Bonus Star", "kind": "bonus", "x": x, "y": y, "requires": [], "cost": {"gemstones": 40}, "effect": {"max_nexus": 1}}
	else:
		n = {"id": id, "type": "gold", "name": "Treasure", "x": max(0, x), "y": max(0, y), "next": [], "reward": {"gold": 20}}
	if sel != null:
		if key == "requires":
			n["requires"] = [sel["id"]]
		else:
			sel["next"].append(id)
	working["nodes"].append(n)
	graph_node = id
	commit()

func _cell_taken(x, y):
	for n in working.get("nodes", []):
		if int(n.get("x", 0)) == x and int(n.get("y", 0)) == y:
			return true
	return false

func delete_graph_node(id):
	if _node(working, id) == null:
		return
	working["nodes"] = working["nodes"].filter(func(n): return n["id"] != id)
	for n in working["nodes"]:
		for key in ["requires", "next"]:
			if n.has(key):
				n[key].erase(id)
		if n.get("replaces", "") == id:
			n.erase("replaces")
	if working.has("start"):
		working["start"]["nodes"].erase(id)
	graph_node = ""
	note = "Deleted %s." % id
	commit()

# Renames a node and every reference to it.
func rename_graph_node(old_id, new_id):
	new_id = new_id.strip_edges()
	if new_id == "" or new_id == old_id or _node(working, new_id) != null:
		return false
	for n in working["nodes"]:
		if n["id"] == old_id:
			n["id"] = new_id
		for key in ["requires", "next"]:
			if n.has(key) and n[key].has(old_id):
				n[key][n[key].find(old_id)] = new_id
		if n.get("replaces", "") == old_id:
			n["replaces"] = new_id
	if working.has("start") and working["start"]["nodes"].has(old_id):
		working["start"]["nodes"][working["start"]["nodes"].find(old_id)] = new_id
	graph_node = new_id
	commit()
	return true

func _node_id_field(form, n):
	var row = _row(form, "Node id")
	var edit = LineEdit.new()
	edit.text = n["id"]
	edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var old = n["id"]
	edit.text_submitted.connect(func(t): rename_graph_node(old, t))
	edit.focus_exited.connect(func(): rename_graph_node(old, edit.text))
	row.add_child(edit)

# A number that is left out of the data when it is 0.
func _int_opt(form, label, d, key, lo, hi):
	var row = _row(form, label)
	var spin = SpinBox.new()
	spin.min_value = lo
	spin.max_value = hi
	spin.value = int(d.get(key, 0))
	spin.value_changed.connect(func(v):
		if int(v) == 0:
			d.erase(key)
		else:
			d[key] = int(v)
		commit())
	row.add_child(spin)
	return spin

func _links_label(form, label, ids, hint):
	var row = _row(form, label)
	ui._add_label(row, (", ".join(PackedStringArray(ids)) if not ids.is_empty() else "(none)") + "   " + hint, 12, UITheme.DIM)

# ---------- constellation editor ----------
func _constellation_form(form):
	var d = working
	_section(form, "CONSTELLATION  " + str(d.get("name", "")).to_upper())
	_graph(form, d, "requires", STAR_GLYPHS, "kind", "Add star")
	var n = _node(d, graph_node)
	if n == null:
		ui._add_label(form, "Select a star to edit it.", 13, UITheme.DIM)
	else:
		_star_form(form, d, n)
	_section(form, "SETTINGS")
	_text(form, "Id", d, "id")
	_text(form, "Name", d, "name")
	var champs = _ids_of("champions")
	var row = _row(form, "Champion")
	_labeled_option(row, champs, _names("champions", champs), d.get("champion", ""), func(v): d["champion"] = v; commit())
	_bool(form, "Default for this champion", d, "default")
	ui._add_label(form, "Players can switch between a champion's constellations outside an adventure.", 12, UITheme.DIM)

func _star_form(form, d, n):
	_section(form, "STAR  " + n["id"])
	_node_id_field(form, n)
	_text(form, "Name", n, "name")
	_enum(form, "Kind", Vocab.STAR_NODE_KINDS, n, "kind")
	if n.get("kind", "") == "star":
		_int(form, "Star number", n, "star", 1, 6)
	else:
		n.erase("star")
	_links_label(form, "Needs", n.get("requires", []), "(link from another star)")
	var others = [""]
	for o in d["nodes"]:
		if o["id"] != n["id"]:
			others.append(o["id"])
	_enum(form, "Upgrades (replaces)", others, n, "replaces", "(nothing)")
	ui._add_label(form, "A star that replaces another turns the old one's effect off, for example a 3-star power upgrading the 1-star power.", 12, UITheme.DIM)
	_section(form, "UNLOCK COST")
	var cost = n.get("cost", {})
	n["cost"] = cost
	for c in Vocab.CURRENCIES:
		_int_opt(form, CURRENCY_LABELS[c], cost, c, 0, 99999)
	_section(form, "EFFECT WHEN UNLOCKED")
	var eff = n.get("effect", {})
	n["effect"] = eff
	_int_opt(form, "Max Nexus health", eff, "max_nexus", -50, 50)
	_int_opt(form, "Starting gold", eff, "start_gold", -100, 100)
	_int_opt(form, "Healing bonus", eff, "heal_bonus", -50, 50)
	_int_opt(form, "Relic slots", eff, "relic_slots", 0, 3)
	_int_opt(form, "Revives", eff, "revives", 0, 5)
	_int_opt(form, "Rerolls", eff, "rerolls", 0, 9)
	_id_list(form, "Powers", eff, "powers", _ids_of("powers"))
	_id_list(form, "Cards in deck", eff, "cards", _card_ids(), true)
	_id_list(form, "Relics", eff, "relics", _ids_of("relics"))
	for key in ["powers", "cards", "relics"]:
		if eff.get(key, null) is Array and eff[key].is_empty():
			eff.erase(key)

func _names(table_kind, ids):
	var out = {}
	for id in ids:
		var e = model.get_entry(table_kind, id)
		out[id] = e.get("name", id) if e != null else id
	return out

# ---------- adventure map editor ----------
func _adventure_form(form):
	var d = working
	var start = d.get("start", {"nexus": 20, "gold": 0, "nodes": []})
	d["start"] = start
	_section(form, "MAP  " + str(d.get("name", "")).to_upper())
	_graph(form, d, "next", MAP_GLYPHS, "type", "Add stop")
	var n = _node(d, graph_node)
	if n == null:
		ui._add_label(form, "Select a stop to edit it. Glowing stops are where the adventure starts.", 13, UITheme.DIM)
	else:
		_stop_form(form, d, n)
	_section(form, "SETTINGS")
	_text(form, "Id", d, "id")
	_text(form, "Name", d, "name")
	_text(form, "Description", d, "description")
	_int(form, "Difficulty (stars)", d, "difficulty", 0, 10)
	_id_list(form, "Champions", d, "champions", _ids_of("champions"), false, "champions")
	_int(form, "Starting Nexus", start, "nexus", 1, 200)
	_int(form, "Starting gold", start, "gold", 0, 999)
	_int(form, "Healer amount", d, "healer_amount", 0, 99)
	var xp = d.get("xp", {})
	d["xp"] = xp
	_int(form, "XP per battle won", xp, "per_win", 0, 9999)
	_int(form, "XP for finishing", xp, "completion", 0, 99999)
	_adventure_structure_form(form, d)
	_section(form, "REWARD POOLS")
	var pools = d.get("pools", {})
	d["pools"] = pools
	var cards = _card_ids().filter(func(id):
		var c = model.get_entry("cards", id)
		if c == null:
			c = db().cards.get(id, {})
		return not c.get("token", false))
	_id_list(form, "Cards", pools, "cards", cards)
	_id_list(form, "Powers", pools, "powers", _ids_of("powers"))
	_id_list(form, "Relics", pools, "relics", _ids_of("relics"))

# Standard structure (power, one battle, support champion; a mid-boss; a champion item stop), enemy effects and
# enemy Nexus growth.
func _adventure_structure_form(form, d):
	_section(form, "STRUCTURE AND ENEMIES")
	var missing = AdventureStructure.check(d)
	if missing.is_empty():
		ui._add_label(form, "Standard structure: a starting power, one battle, a support champion, a mid-boss and a champion item stop.", 13, UITheme.DIM)
	else:
		for line in missing:
			ui._add_label(form, "! " + line, 13, Color(1.0, 0.75, 0.45))
		var fix = _btn(form, "Add the standard opening and mid-boss rewards", func():
			working = AdventureStructure.apply(working)
			commit())
		fix.tooltip_text = "Puts a power stop, your first battle and a support champion stop at the start; mid-bosses reward a champion item and a power"
	var row = _row(form, "Enemy effects on battle stops")
	var box = CheckBox.new()
	box.button_pressed = d.get("node_effects", true)
	box.tooltip_text = "Each battle stop without its own effect rolls one at random"
	box.toggled.connect(func(on):
		if on:
			d.erase("node_effects")
		else:
			d["node_effects"] = false
		commit())
	row.add_child(box)
	var sc = d.get("enemy_scaling", {})
	ui._add_label(form, "Enemy Nexus grows with your strength (%% of its Nexus; defaults %d per power, %d per support, %d per item, at most %d)" % [
		AdventureRun.ENEMY_SCALING["per_power"], AdventureRun.ENEMY_SCALING["per_support"], AdventureRun.ENEMY_SCALING["per_item"], AdventureRun.ENEMY_SCALING["max"]], 13, UITheme.DIM)
	for pair in [["per_power", "Per power held"], ["per_support", "Per support champion"], ["per_item", "Per card item"], ["max", "Most in total"]]:
		var key = pair[0]
		var r2 = _row(form, pair[1])
		var spin = SpinBox.new()
		spin.min_value = 0
		spin.max_value = 200
		spin.value = float(sc.get(key, AdventureRun.ENEMY_SCALING[key]))
		spin.value_changed.connect(func(v):
			var own = d.get("enemy_scaling", {}).duplicate()
			if int(v) == AdventureRun.ENEMY_SCALING[key]:
				own.erase(key)
			else:
				own[key] = int(v)
			if own.is_empty():
				d.erase("enemy_scaling")
			else:
				d["enemy_scaling"] = own
			commit())
		r2.add_child(spin)
	var grow = CheckBox.new()
	grow.text = "Enemy stats, effects and starting mana also grow with your powers (Nightmare tuning)"
	grow.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	grow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grow.button_pressed = sc.has("stats_from_powers")
	grow.tooltip_text = "From %s powers held; uses AdventureRun.STATS_FROM_POWERS" % str(AdventureRun.STATS_FROM_POWERS["start"])
	grow.toggled.connect(func(on):
		var own = d.get("enemy_scaling", {}).duplicate()
		if on:
			own["stats_from_powers"] = AdventureRun.STATS_FROM_POWERS.duplicate()
		else:
			own.erase("stats_from_powers")
		if own.is_empty():
			d.erase("enemy_scaling")
		else:
			d["enemy_scaling"] = own
		commit())
	form.add_child(grow)

func _stop_form(form, d, n):
	_section(form, "STOP  " + n["id"])
	var head = HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	form.add_child(head)
	var starts = d["start"].get("nodes", [])
	d["start"]["nodes"] = starts
	var is_start = starts.has(n["id"])
	_btn(head, "Remove from start" if is_start else "Make a start stop", func():
		if starts.has(n["id"]):
			starts.erase(n["id"])
		else:
			starts.append(n["id"])
		commit())
	var play = UITheme.primary(_btn(head, "Playtest from here", func(): on_playtest()))
	play.disabled = not _can_playtest()
	play.tooltip_text = "Saves, then starts this adventure in the sandbox profile at this stop"
	_node_id_field(form, n)
	_text(form, "Name", n, "name")
	_enum(form, "Type", Vocab.MAP_NODE_TYPES, n, "type")
	_text(form, "Description", n, "description")
	_links_label(form, "Leads to", n.get("next", []), "(link to another stop; no links = the adventure ends here)")
	var t = n.get("type", "")
	if Vocab.COMBAT_NODE_TYPES.has(t):
		var foe = n.get("enemy", {"deck": "base:deck_kael", "nexus": 10, "personality": "midrange"})
		n["enemy"] = foe
		var decks = _ids_of("decks")
		var row = _row(form, "Enemy deck")
		_labeled_option(row, decks, _names("decks", decks), foe.get("deck", ""), func(v): foe["deck"] = v; foe.erase("cards"); commit())
		_int(form, "Enemy Nexus", foe, "nexus", 1, 200)
		_enum(form, "AI style", Vocab.PERSONALITIES, foe, "personality")
		_enum(form, "AI level", [""] + Vocab.AI_LEVELS, foe, "ai_level", "(player's setting)")
		if foe.get("ai_level", "") == "":
			foe.erase("ai_level")
		_id_list(form, "Enemy powers", foe, "powers", _ids_of("powers") + _ids_of("relics"))
		if foe.get("powers", []).is_empty():
			foe.erase("powers")
		# The stop's enemy effect: rolled from the effect pool (default), none, or a chosen power.
		var effects = ["", "none"] + node_effect_ids()
		var fx_names = _names("powers", effects)
		fx_names["none"] = "No effect"
		var fx_row = _row(form, "Enemy effect")
		_labeled_option(fx_row, effects, fx_names, foe.get("effect", ""), func(v):
			if v == "":
				foe.erase("effect")
			else:
				foe["effect"] = v
			commit(), "(rolled at random for each run)")
	else:
		n.erase("enemy")
	match t:
		"healer":
			_int(form, "Heal", n, "heal", 0, 200)
		"shop":
			var shop = n.get("shop", {"cards": 3, "powers": 1})
			n["shop"] = shop
			_int(form, "Cards for sale", shop, "cards", 0, 8)
			_int(form, "Powers for sale", shop, "powers", 0, 4)
		"event":
			_event_editor(form, n)
		"removal":
			_int(form, "Cards removed", n, "removals", 1, 5)
		"trader":
			# A trader from the stops library (stops.json); none = rolled for each run.
			var traders = [""] + _ids_of("stops").filter(func(id): return db().stops.get(id, model.pack.get("stops", {}).get(id, {})).get("kind", "") == "trader")
			var names = {"": "(rolled for each run)"}
			for tid in traders:
				if tid != "":
					names[tid] = db().stops.get(tid, model.pack.get("stops", {}).get(tid, {})).get("name", tid)
			_labeled_option(_row(form, "Trader"), traders, names, n.get("trader", ""), func(v):
				if v == "":
					n.erase("trader")
				else:
					n["trader"] = v
				commit())
	if not Vocab.COMBAT_NODE_TYPES.has(t):
		_enum(form, "Stop tier", [""] + Vocab.STOP_TIERS, n, "tier", "(rolled: common, rare or epic)")
	if t in ["card", "power", "relic", "item", "champion"] and typeof(n.get("reward")) != TYPE_DICTIONARY:
		n["reward"] = {"choose": t}   # what the stop gives when it has no reward of its own
	if t in ["encounter", "elite", "boss", "gold", "card", "power", "relic", "treasure", "item", "champion"]:
		_reward_editor(form, n, "reward", "REWARD" if t != "treasure" else "REWARD (none = 30 gold and a rare or better power)")
	_secret_editor(form, n)

# A secret stop stays hidden on the map until every condition set here holds (all 0 = a normal stop).
func _secret_editor(form, n):
	ui._add_label(form, "SECRET STOP (hidden until all set conditions hold; all 0 = always shown)", 13, UITheme.GOLD)
	for pair in [["elites", "Elite battles won", 20], ["gold", "Gold held", 999], ["powers", "Powers held", 30], ["nexus", "Nexus health", 200]]:
		var key = pair[0]
		var row = _row(form, pair[1])
		var spin = SpinBox.new()
		spin.min_value = 0
		spin.max_value = pair[2]
		spin.value = int(n.get("secret", {}).get(key, 0))
		spin.value_changed.connect(func(v):
			var sc = n.get("secret", {}).duplicate()
			if int(v) == 0:
				sc.erase(key)
			else:
				sc[key] = int(v)
			if sc.is_empty():
				n.erase("secret")
			else:
				n["secret"] = sc
			commit())
		row.add_child(spin)

# Items on a support champion's support cards: 1 by default, 0 for none.
func _support_items_field(form, r):
	var row = _row(form, "Items on each support card")
	var spin = SpinBox.new()
	spin.min_value = 0
	spin.max_value = 3
	spin.value = int(r.get("support_items", 1))
	spin.value_changed.connect(func(v):
		if int(v) == 1:
			r.erase("support_items")
		else:
			r["support_items"] = int(v)
		commit())
	row.add_child(spin)

# Powers made for battle stops (a "node_effect" block), base and custom.
func node_effect_ids():
	var out = []
	for id in _ids_of("powers"):
		var p = model.get_entry("powers", id)
		if p == null:
			p = db().powers.get(id, {})
		if typeof(p) == TYPE_DICTIONARY and p.has("node_effect"):
			out.append(id)
	return out

func _reward_editor(form, owner, key, title):
	ui._add_label(form, title, 13, UITheme.GOLD)
	var r = owner.get(key, {})
	owner[key] = r
	_int_opt(form, "Gold", r, "gold", -999, 999)
	_int_opt(form, "Heal", r, "heal", 0, 99)
	_int_opt(form, "Max Nexus", r, "max_nexus", 0, 20)
	_enum(form, "Choose one", Vocab.REWARD_CHOICES, r, "choose", "(no choice)")
	if r.get("choose", "") != "":
		_int_opt(form, "Options shown (0 = 3)", r, "count", 0, 5)
	if r.get("choose", "") == "champion":
		_int_opt(form, "Champion copies (0 = 2)", r, "copies", 0, 3)
		_support_items_field(form, r)
	if r.get("choose", "") == "item":
		_enum(form, "Item goes on", Vocab.REWARD_TARGETS, r, "target", "(any card)")
	# A chained choice ("then") opens after this one at the same stop, e.g. a champion item, then a power.
	if r.get("choose", "") != "":
		var then = r.get("then", {})
		_option(_row(form, "Then choose"), Vocab.REWARD_CHOICES, then.get("choose", ""), func(v):
			if v == "":
				r.erase("then")
			else:
				r["then"] = {"choose": v}
			commit(), "(nothing more)")
		if then.get("choose", "") == "item":
			_enum(form, "Then the item goes on", Vocab.REWARD_TARGETS, then, "target", "(any card)")

func _event_editor(form, n):
	var ev = n.get("event", {"text": "", "options": []})
	n["event"] = ev
	_text(form, "Event text", ev, "text")
	var opts = ev.get("options", [])
	ev["options"] = opts
	for i in range(opts.size()):
		var o = opts[i]
		var head = HBoxContainer.new()
		form.add_child(head)
		ui._add_label(head, "Option %d" % (i + 1), 13, UITheme.GOLD).size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_btn(head, "Remove option", func(): opts.remove_at(i); commit())
		_text(form, "Label", o, "label")
		var cost = o.get("cost", {})
		o["cost"] = cost
		_int_opt(form, "Costs gold", cost, "gold", 0, 999)
		_int_opt(form, "Costs Nexus health", cost, "nexus", 0, 99)
		_reward_editor(form, o, "reward", "Option %d reward" % (i + 1))
	_btn(form, "Add option", func(): opts.append({"label": "Walk away", "reward": {}}); commit()).size_flags_horizontal = Control.SIZE_SHRINK_BEGIN

# ---------- quests, challenges and achievements ----------
func _quest_form(form):
	var d = working
	_section(form, "QUEST")
	_text(form, "Id", d, "id")
	_text(form, "Name", d, "name")
	_text(form, "Text", d, "text")
	_enum(form, "Kind", Vocab.QUEST_PERIODS, d, "period")
	_enum(form, "Counts", Vocab.GOAL_STATS, d, "stat")
	_int(form, "Target", d, "target", 1, 100000)
	_enum(form, "Only with champion", [""] + _ids_of("champions"), d, "champion", "(any)")
	_enum(form, "Only in adventure", [""] + _ids_of("adventures"), d, "adventure", "(any)")
	_enum(form, "Only with region", [""] + _quest_regions(), d, "region", "(any)")
	_enum(form, "Only in mode", [""] + _sorted_keys(db().modes), d, "mode", "(any)")
	for key in ["champion", "adventure", "region", "mode"]:
		if d.get(key, "") == "":
			d.erase(key)
	_section(form, "SCHEDULE AND TEMPLATES")
	ui._add_label(form, "Names and text can use {champion}, {region}, {adventure} and {mode}.", 12, UITheme.FAINT)
	if d.get("period", "") == "achievement":
		_bool(form, "One for every champion", d, "each_champion")
	else:
		_enum(form, "Pick each period", [""] + Vocab.QUEST_PICKS, d, "pick", "(nothing)")
		_int_opt(form, "Weight (how often it comes up)", d, "weight", 1, 100)
	if d.get("period", "") == "daily":
		var row = _row(form, "Only on")
		var days = d.get("weekdays", [])
		for day in Vocab.WEEKDAYS:
			var box = CheckBox.new()
			box.text = day.capitalize()
			box.button_pressed = days.has(day)
			box.toggled.connect(func(on):
				var now = d.get("weekdays", []).duplicate()
				if on and not now.has(day):
					now.append(day)
				elif not on:
					now.erase(day)
				if now.is_empty():
					d.erase("weekdays")
				else:
					d["weekdays"] = Vocab.WEEKDAYS.filter(func(x): return now.has(x))
				commit())
			row.add_child(box)
	_section(form, "REWARD")
	var rw = d.get("reward", {})
	d["reward"] = rw
	_int_opt(form, "Legend XP", rw, "legend_xp", 0, 100000)
	_bundle_editor(form, d, "reward", true)

# ---------- curses and duos (src/adventure/run_extras.gd) ----------
func _signed(form, label, d, key, lo, hi):
	var spin = _int_opt(form, label, d, key, lo, hi)
	return spin

func _sub(d, key):
	if typeof(d.get(key)) != TYPE_DICTIONARY:
		d[key] = {}
	return d[key]

func _drop_empty(d, keys):
	for k in keys:
		if typeof(d.get(k)) == TYPE_DICTIONARY and d[k].is_empty():
			d.erase(k)

func _curse_form(form):
	var d = working
	_section(form, "CURSE")
	_text(form, "Id", d, "id")
	_text(form, "Name", d, "name")
	_text(form, "Text", d, "text")
	_int(form, "Heat (1-5)", d, "heat", 1, 5)
	_text(form, "Group (can't combine)", d, "group")
	if str(d.get("group", "")) == "":
		d.erase("group")
	_int_opt(form, "Unlock: adventures won", _sub(d, "unlock"), "adventures_won", 0, 999)
	ui._add_label(form, "Each point of heat adds to the run's rewards (Rewards tab, curses block). Players pick curses before a run.", 12, UITheme.FAINT)
	_section(form, "EVERY BATTLE")
	var mut = _sub(d, "mutators")
	_id_list(form, "Enemy powers", mut, "enemy_powers", _ids_of("powers"), false, "powers")
	_id_list(form, "Your powers", mut, "player_powers", _ids_of("powers"), false, "powers")
	if mut.get("enemy_powers", []).is_empty():
		mut.erase("enemy_powers")
	if mut.get("player_powers", []).is_empty():
		mut.erase("player_powers")
	_signed(form, "Enemy Nexus", mut, "enemy_nexus", -20, 50)
	_enum(form, "Enemy AI level", [""] + Vocab.AI_LEVELS, mut, "ai_level", "(unchanged)")
	_section(form, "RUN START")
	var st = _sub(d, "start")
	for k in Vocab.CURSE_START:
		_signed(form, k.capitalize(), st, k, -99, 99)
	_section(form, "ON THE ROAD")
	var rn = _sub(d, "run")
	_signed(form, "Shop and trader prices %", rn, "price_percent", -100, 500)
	_signed(form, "Healing %", rn, "heal_percent", -100, 500)
	_signed(form, "Reward options", rn, "reward_options", -3, 3)
	_drop_empty(d, ["unlock", "start", "run"])

const DUO_RULES = ["pair", "same region", "same playstyle", "two playstyles", "any pair"]

func _duo_form(form):
	var d = working
	_section(form, "DUO BONUS")
	_text(form, "Id", d, "id")
	_text(form, "Name", d, "name")
	_text(form, "Text", d, "text")
	_int_opt(form, "Priority (best match wins)", d, "priority", 0, 1000)
	var rule = "pair" if d.has("champions") else "any pair"
	var m = d.get("match", {})
	if typeof(m) == TYPE_DICTIONARY:
		if m.get("same", "") == "region":
			rule = "same region"
		elif m.get("same", "") == "playstyle":
			rule = "same playstyle"
		elif m.has("styles"):
			rule = "two playstyles"
	var row = _row(form, "Who gets it")
	_option(row, DUO_RULES, rule, func(v):
		d.erase("champions")
		d.erase("match")
		match v:
			"pair":
				var ids = _ids_of("champions")
				d["champions"] = [ids[0], ids[1] if ids.size() > 1 else ids[0]]
			"same region":
				d["match"] = {"same": "region"}
			"same playstyle":
				d["match"] = {"same": "playstyle"}
			"two playstyles":
				d["match"] = {"styles": ["aggro", "control"]}
			_:
				d["match"] = {"any": true}
		commit())
	if d.has("champions") and typeof(d["champions"]) == TYPE_ARRAY and d["champions"].size() == 2:
		for i in range(2):
			var r = _row(form, "Champion %d" % (i + 1))
			_option(r, _ids_of("champions"), d["champions"][i], func(v):
				d["champions"][i] = v
				commit())
	elif typeof(m) == TYPE_DICTIONARY and m.has("styles"):
		var styles = ["aggro", "midrange", "control", "combo", "tempo", "ramp"]
		for i in range(2):
			var r = _row(form, "Playstyle %d" % (i + 1))
			_option(r, styles, m["styles"][i], func(v):
				m["styles"][i] = v
				commit())
	_section(form, "BONUS")
	_id_list(form, "Powers", d, "powers", _ids_of("powers"), false, "powers")
	if d.get("powers", []).is_empty():
		d.erase("powers")
	var st = _sub(d, "start")
	for k in Vocab.CURSE_START:
		_signed(form, k.capitalize(), st, k, -50, 200)
	_drop_empty(d, ["start"])

func _quest_regions():
	var out = []
	for c in db().champions:
		var r = str(db().champions[c].get("region", ""))
		if r != "" and not out.has(r):
			out.append(r)
	out.sort()
	return out

func _sorted_keys(d):
	var out = d.keys()
	out.sort()
	return out

# ---------- reward profiles (economy) ----------
# What adventures pay out after they end: currencies per battle won, per outcome, per adventure, and relics on a win.
# The player picks the active profile in Settings.
func _economy_form(form):
	var d = working
	_section(form, "REWARD PROFILE")
	_text(form, "Id", d, "id")
	_text(form, "Name", d, "name")
	_int(form, "Multiplier (x)", d, "multiplier", 1, 100)
	var row = _row(form, "Wild fragments can pay")
	var box = CheckBox.new()
	box.button_pressed = d.get("wild_fragment_substitute", true)
	box.tooltip_text = "Wild fragments can be spent in place of champion fragments on constellation stars."
	box.toggled.connect(func(on): d["wild_fragment_substitute"] = on; commit())
	row.add_child(box)
	var srow = _row(form, "Items go on every copy")
	var scope = CheckBox.new()
	scope.button_pressed = d.get("item_scope", "card") == "all_copies"
	scope.tooltip_text = "On: an item found in an adventure goes on every copy of that card in your deck. Off: on one copy."
	scope.toggled.connect(func(on): d["item_scope"] = "all_copies" if on else "card"; commit())
	srow.add_child(scope)
	_section(form, "FIRST VICTORY (ONCE PER CHAMPION AND ADVENTURE)")
	var fw = d.get("first_win", {})
	d["first_win"] = fw
	ui._add_label(form, "Every first victory", 13, UITheme.GOLD)
	_bundle_editor(form, fw, "rewards", false)
	ui._add_label(form, "Plus, times the adventure's difficulty", 13, UITheme.GOLD)
	_bundle_editor(form, fw, "per_difficulty", false)
	_section(form, "EVERY BATTLE WON")
	_bundle_editor(form, d, "per_battle_win", false)
	var fl = d.get("flawless", {})
	d["flawless"] = fl
	_int(form, "Flawless win: adventure gold", fl, "gold", 0, 1000).tooltip_text = "Paid in an adventure for each battle won without your Nexus taking damage."
	_section(form, "ANY ADVENTURE (DEFAULT)")
	var dflt = d.get("default_rewards", {})
	d["default_rewards"] = dflt
	ui._add_label(form, "Win", 13, UITheme.GOLD)
	_bundle_editor(form, dflt, "win", true)
	ui._add_label(form, "Loss", 13, UITheme.GOLD)
	_bundle_editor(form, dflt, "loss", false)
	var per = d.get("adventure_rewards", {})
	d["adventure_rewards"] = per
	for adv in per.keys():
		var head = HBoxContainer.new()
		form.add_child(head)
		var name = model.get_entry("adventures", adv)
		var title = ui._add_label(head, (name["name"] if name != null else adv).to_upper(), 14)
		UITheme.heading(title, 14, UITheme.GOLD, 2, 800)
		title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_btn(head, "Remove", func(): per.erase(adv); commit())
		var t = per[adv]
		ui._add_label(form, "Win", 13, UITheme.GOLD)
		_bundle_editor(form, t, "win", true)
		ui._add_label(form, "Loss", 13, UITheme.GOLD)
		_bundle_editor(form, t, "loss", false)
	var add = _row(form, "Rewards for one adventure")
	var choices = _ids_of("adventures").filter(func(a): return not per.has(a))
	_option(add, [""] + choices, "", func(a):
		if a != "":
			per[a] = {"win": dflt.get("win", {}).duplicate(true), "loss": dflt.get("loss", {}).duplicate(true)}
			commit(), "(add an adventure)")
	_economy_extras(form, d)

# Relic upgrades, duplicate conversion and the Weekly Cache (src/progression/relic_ranks.gd, progression.gd, vault.gd).
# A profile without these blocks uses the defaults, shown here; any edit writes the block into the profile.
const ECO_RARITIES = ["common", "rare", "epic", "legendary"]
func _economy_extras(form, d):
	if typeof(d.get("relic_upgrades")) != TYPE_DICTIONARY:
		d["relic_upgrades"] = RelicRanksScript.DEFAULT_RULES.duplicate(true)
	var ru = d["relic_upgrades"]
	_section(form, "RELIC UPGRADES")
	ui._add_label(form, "Each rank multiplies the relic's damage, heal, stat and stack numbers (at least +1). Relics with no numbers give the start bonus instead.", 12, UITheme.DIM)
	_int(form, "Highest rank", ru, "max_rank", 1, 5)
	var costs = ru.get("costs", {})
	ru["costs"] = costs
	for rarity in ECO_RARITIES:
		var list = costs.get(rarity, [])
		costs[rarity] = list
		for i in range(max(0, int(ru.get("max_rank", 3)) - 1)):
			while list.size() <= i:
				list.append(list[-1].duplicate() if not list.is_empty() else {"gemstones": 50})
			ui._add_label(form, "%s relic, rank %d" % [rarity.capitalize(), i + 2], 13, UITheme.GOLD)
			_bundle_editor(form, {"b": list[i]}, "b", false)
	if typeof(d.get("duplicates")) != TYPE_DICTIONARY:
		d["duplicates"] = ProgressionScript.DEFAULT_DUPLICATES.duplicate(true)
	var du = d["duplicates"]
	_section(form, "DUPLICATE RELICS")
	ui._add_label(form, "A relic found again turns into these. Fragments of a champion whose stars are all bought become wild fragments.", 12, UITheme.DIM)
	var table = du.get("relic", {})
	du["relic"] = table
	for rarity in ECO_RARITIES:
		ui._add_label(form, rarity.capitalize(), 13, UITheme.GOLD)
		_bundle_editor(form, table, rarity, false)
	var mx = du.get("max_level_xp", {})
	du["max_level_xp"] = mx
	_int(form, "Max-level XP per wild fragment", mx, "per", 0, 100000)
	if typeof(d.get("vault")) != TYPE_DICTIONARY:
		d["vault"] = VaultScript.DEFAULTS.duplicate(true)
	var va = d["vault"]
	_section(form, "WEEKLY CACHE")
	var pts = va.get("points", {})
	va["points"] = pts
	for stat in ["battles_won", "elites_won", "bosses_won", "adventures_won", "nightmares_won", "modes_won"]:
		_int(form, "Embers per " + stat.replace("_", " ").trim_suffix(" won") + " won", pts, stat, 0, 999)
	var tiers = va.get("tiers", [])
	va["tiers"] = tiers
	for i in range(tiers.size()):
		var t = tiers[i]
		var head = HBoxContainer.new()
		form.add_child(head)
		var title = ui._add_label(head, "TIER %d" % (i + 1), 14)
		UITheme.heading(title, 14, UITheme.GOLD, 2, 800)
		title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_btn(head, "Remove", func(): tiers.remove_at(i); commit())
		_int(form, "Embers needed", t, "points", 0, 100000)
		_bundle_editor(form, t, "rewards", false)
		var row = _row(form, "Relic choice (1 of 3)")
		var on = CheckBox.new()
		on.button_pressed = typeof(t.get("relic_choice")) == TYPE_DICTIONARY
		on.toggled.connect(func(v):
			if v:
				t["relic_choice"] = {"count": 3, "min_rarity": "rare"}
			else:
				t.erase("relic_choice")
			commit())
		row.add_child(on)
		if on.button_pressed:
			_option(row, ECO_RARITIES, t["relic_choice"].get("min_rarity", "rare"), func(v): t["relic_choice"]["min_rarity"] = v; commit())
	_btn(form, "Add a tier", func():
		var last = int(tiers[-1]["points"]) if not tiers.is_empty() else 0
		tiers.append({"points": last + 50, "rewards": {"gemstones": 50}})
		commit())

func _bundle_editor(form, owner, key, relics_ok):
	var b = owner.get(key, {})
	owner[key] = b
	# Three currencies per line keeps a whole profile on one or two screens.
	var grid = GridContainer.new()
	grid.columns = 6
	grid.add_theme_constant_override("h_separation", 8)
	form.add_child(grid)
	for c in Vocab.CURRENCIES:
		var l = ui._add_label(grid, CURRENCY_LABELS.get(c, c), 13, UITheme.DIM)
		l.custom_minimum_size.x = 110
		var spin = SpinBox.new()
		spin.max_value = 99999
		spin.value = int(b.get(c, 0))
		spin.custom_minimum_size.x = 96
		spin.value_changed.connect(func(v):
			if int(v) == 0:
				b.erase(c)
			else:
				b[c] = int(v)
			commit())
		grid.add_child(spin)
	if relics_ok:
		_id_list(form, "Relics", b, "relics", _ids_of("relics"), false, "relics")
		if b.get("relics", []).is_empty():
			b.erase("relics")

# Saves, then plays the adventure in the sandbox profile (so normal progress is untouched), starting at `stop`
# when one is selected: the run is placed just before that stop so it is the next choice on the map.
func playtest_adventure(id, stop = ""):
	model.save_pack()
	ui.reload_content()
	if not ui.db.adventures.has(id):
		note = "Fix the problems first: this adventure is not loaded."
		show()
		return false
	var adv = ui.db.adventures[id]
	var who = ui.db.adventure_champions(adv)[0]
	if ui.PROFILE != "sandbox":
		ui.use_profile("sandbox")
	ui.saves.delete_run(ui.PROFILE)
	ui.start_adventure(id, who, int(Time.get_unix_time_from_system()) & 0x7fffffff)
	if ui.run == null:
		return false
	if stop != "" and not adv["start"]["nodes"].has(stop):
		for n in adv["nodes"]:
			if n.get("next", []).has(stop):
				ui.run.state["position"] = n["id"]
				ui.run.state["completed"].append(n["id"])
				break
		ui.save_run()
		ui.show_run()
	return true
