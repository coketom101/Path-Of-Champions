extends RefCounted
# The card library: every loaded card with filters for cost, region, type, rarity, set, keyword and
# collectible, grouping by type, region or cost, and a choice of card size. Clicking a card opens its details.
# The Deckbuilder tab (src/ui/deckbuilder_screen.gd) makes and edits your own decks.
# The rules live in src/content/card_library.gd.
const LazyList = preload("res://src/ui/lazy_list.gd")
const UITheme = preload("res://src/ui/ui_theme.gd")
const CardView = preload("res://src/ui/card_view.gd")
const CardLibrary = preload("res://src/content/card_library.gd")
const DeckbuilderScreen = preload("res://src/ui/deckbuilder_screen.gd")

const SIZES = [140, 170, 200, 240]
const GROUPS = [["kind", "Type"], ["region", "Region"], ["cost", "Cost"], ["none", "None"]]
const RARITY_NAMES = {"common": "Common", "rare": "Rare", "epic": "Epic", "legendary": "Legendary", "champion": "Champion"}
const MAX_SHOWN = 400   # most cards built at once; on screen cards build as they scroll into view (LazyList), so every card is listed

var ui
var lib = null
var filters = {"text": "", "costs": [], "regions": [], "kinds": [], "rarities": [], "sets": [], "keyword": "", "collectible": "all"}
var group_by = "kind"
var card_w = 170
var opened = ""          # card shown in the details panel
var shown_ids = []       # what the last render showed, in order (tests read it)
var _search = null
var tab = "library"      # "library" or "decks" (the deckbuilder)
var decks = null

var lib_cards = -1

func _init(main_ui):
	ui = main_ui

func show():
	ui.screen = "cards"
	# one library per content database: typing in the search box rebuilds the screen, not the card order
	if lib == null or not is_same(lib.db, ui.db) or lib_cards != ui.db.cards.size():
		lib = CardLibrary.new(ui.db)
		lib_cards = ui.db.cards.size()
	var page = ui.menus._header("Cards")
	var tabs = HBoxContainer.new()
	page.add_child(tabs)
	for t in [["library", "Library"], ["decks", "Deckbuilder"]]:
		UITheme.tab(ui._add_button(tabs, t[1], set_tab.bind(t[0])), tab == t[0]).custom_minimum_size = Vector2(0, 36)
	if tab == "decks":
		if decks == null:
			decks = DeckbuilderScreen.new(ui)
		decks.show(page)
		ui.render_count += 1
		return
	var body = HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 14)
	page.add_child(body)
	_filter_panel(body)
	_results(body)
	if opened != "" and ui.db.cards.has(opened):
		_details_overlay()
	ui.render_count += 1

# ---------- filters ----------
func _filter_panel(body):
	var panel = PanelContainer.new()
	panel.custom_minimum_size = Vector2(320, 0)
	body.add_child(panel)
	var scroll = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel.add_child(scroll)
	var v = VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 6)
	scroll.add_child(v)
	_search = LineEdit.new()
	_search.placeholder_text = "Search names, text and keywords"
	_search.text = filters["text"]
	_search.clear_button_enabled = true
	_search.text_submitted.connect(set_text)
	_search.text_changed.connect(func(t): if t == "": set_text(""))
	v.add_child(_search)
	_chips(v, "COST", "costs", range(8).map(func(i): return [i, "7+" if i == 7 else str(i)]))
	_chips(v, "REGION", "regions", lib.region_names().map(func(r): return [r, r]))
	_chips(v, "TYPE", "kinds", CardLibrary.KINDS.map(func(k): return [k, CardLibrary.KIND_NAMES[k]]))
	_chips(v, "RARITY", "rarities", CardLibrary.RARITY_ORDER.map(func(r): return [r, RARITY_NAMES[r]]))
	_chips(v, "SET", "sets", lib.set_ids().map(func(s): return [s, _set_name(s)]))
	UITheme.caption(ui._add_label(v, "KEYWORD", 13))
	var kw = OptionButton.new()
	kw.add_theme_font_override("font", ThemeDB.fallback_font)
	kw.add_item("Any")
	var kws = lib.keyword_ids()
	for i in range(kws.size()):
		kw.add_item(str(ui.db.keywords.get(kws[i], {}).get("name", kws[i])))
		if kws[i] == filters["keyword"]:
			kw.select(i + 1)
	kw.item_selected.connect(func(i): set_keyword("" if i == 0 else kws[i - 1]))
	v.add_child(kw)
	UITheme.caption(ui._add_label(v, "COLLECTIBLE", 13))
	var crow = HFlowContainer.new()
	v.add_child(crow)
	for opt in [["all", "All"], ["collectible", "Collectible"], ["other", "Tokens"]]:
		var b = ui._add_button(crow, opt[1], set_collectible.bind(opt[0]))
		_small(b)
		UITheme.chip(b, filters["collectible"] == opt[0])
	var reset = ui._add_button(v, "Clear filters", clear_filters)
	reset.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN

func _chips(v, title, key, options):
	UITheme.caption(ui._add_label(v, title, 13))
	var flow = HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 4)
	flow.add_theme_constant_override("v_separation", 4)
	v.add_child(flow)
	for opt in options:
		var b = ui._add_button(flow, str(opt[1]), toggle.bind(key, opt[0]))
		_small(b)
		UITheme.chip(b, filters[key].has(opt[0]))

func _small(b):
	b.custom_minimum_size = Vector2(0, 26)
	b.add_theme_font_override("font", ThemeDB.fallback_font)
	b.add_theme_font_size_override("font_size", 12)

func _set_name(s):
	if s == "base":
		return "Base game"
	if s == "custom":
		return "My cards"
	if ui.packs != null and ui.packs.pack_ids().has(s):
		var info = ui.packs.manifest(s)
		if typeof(info) == TYPE_DICTIONARY and str(info.get("name", "")) != "":
			return str(info["name"])
	return s.replace("_", " ").capitalize()

# ---------- results ----------
func _results(body):
	var right = VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 8)
	body.add_child(right)
	var bar = HBoxContainer.new()
	bar.add_theme_constant_override("separation", 6)
	right.add_child(bar)
	var ids = lib.filtered(filters)
	var count = ui._add_label(bar, "%d card%s" % [ids.size(), "" if ids.size() == 1 else "s"], 14, UITheme.DIM)
	count.custom_minimum_size.x = 90
	var spacer = Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(spacer)
	UITheme.caption(ui._add_label(bar, "GROUP BY", 12))
	for g in GROUPS:
		var b = ui._add_button(bar, g[1], set_group.bind(g[0]))
		_small(b)
		UITheme.chip(b, group_by == g[0])
	var gap = Control.new()
	gap.custom_minimum_size.x = 12
	bar.add_child(gap)
	UITheme.caption(ui._add_label(bar, "SIZE", 12))
	for w in SIZES:
		var b = ui._add_button(bar, str(w), set_size.bind(w))
		_small(b)
		UITheme.chip(b, card_w == w)
	var scroll = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right.add_child(scroll)
	var list = VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 10)
	scroll.add_child(list)
	shown_ids = []
	if ids.is_empty():
		ui._add_label(list, "No cards match these filters.", 15, UITheme.DIM)
		return
	var card_size = Vector2(card_w, round(card_w * 1.4))
	var limit = 1000000 if list.is_inside_tree() else MAX_SHOWN
	for grp in lib.grouped(ids, group_by):
		if shown_ids.size() >= limit:
			break
		var head = HBoxContainer.new()
		list.add_child(head)
		var t = ui._add_label(head, str(grp[0]).to_upper(), 18)
		UITheme.heading(t, 18, UITheme.GOLD, 3, 700)
		ui._add_label(head, "  %d" % grp[1].size(), 13, UITheme.FAINT)
		var flow = HFlowContainer.new()
		flow.add_theme_constant_override("h_separation", 14)
		flow.add_theme_constant_override("v_separation", 14)
		list.add_child(flow)
		for id in grp[1]:
			if shown_ids.size() >= limit:
				break
			shown_ids.append(id)
			LazyList.slot(flow, card_size, _card.bind(id, card_size))
	if ids.size() > limit:
		ui._add_label(list, "Showing the first %d. Narrow the filters to see the rest." % MAX_SHOWN, 13, UITheme.DIM)

# One card of the results (built when it scrolls into view, see LazyList).
func _card(slot, id, card_size):
	var w = ui.CardWidget.new()
	w.custom_minimum_size = card_size
	w.size = card_size
	w.setup(ui._card_info(id))
	w.tooltip_text = ui.db.cards[id]["name"]
	w.pressed.connect(open.bind(id))
	slot.add_child(w)

# ---------- details ----------
func _details_overlay():
	var overlay = Control.new()
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.screen_root.add_child(overlay)
	var shade = ColorRect.new()
	shade.color = Color(0, 0, 0, 0.6)
	shade.position = Vector2(-ui.edge_margins[0], -ui.edge_margins[1])
	shade.size = Vector2(ui._content_w() + ui.edge_margins[0] + ui.edge_margins[2], max(800.0, ui.size.y))   # wider than 1280 on a phone
	shade.gui_input.connect(func(e): if e is InputEventMouseButton and e.pressed: close())
	overlay.add_child(shade)
	var panel = PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UITheme.glow_box(Color(0.03, 0.05, 0.15, 0.97), UITheme.GOLD, Color(0, 0, 0, 0.7), 2, 12, 18))
	panel.position = Vector2((ui._content_w() - 940) / 2.0, 110)
	panel.custom_minimum_size = Vector2(940, 560)
	overlay.add_child(panel)
	var row = HBoxContainer.new()
	row.add_theme_constant_override("separation", 24)
	panel.add_child(row)
	var holder = Control.new()
	holder.custom_minimum_size = Vector2(300, 420)
	row.add_child(holder)
	var w = ui.CardWidget.new()
	w.custom_minimum_size = Vector2(300, 420)
	w.size = Vector2(300, 420)
	w.setup(ui._card_info(opened))
	holder.add_child(w)
	var col = VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 8)
	row.add_child(col)
	var c = ui.db.cards[opened]
	var t = ui._add_label(col, str(c["name"]).to_upper(), 24)
	UITheme.heading(t, 24, UITheme.GOLD, 3, 700)
	var facts = [{"champion": "Champion", "unit": "Unit", "spell": "Spell", "landmark": "Landmark", "equipment": "Equipment"}.get(lib.kind_of(opened), "")]
	if lib.rarity_of(opened) != "champion":
		facts.append(RARITY_NAMES.get(lib.rarity_of(opened), ""))
	if c.get("token", false):
		facts.append("Token")
	facts.append_array([lib.region_of(opened), _set_name(lib.set_of(opened))])
	ui._add_label(col, "  -  ".join(PackedStringArray(facts)), 13, UITheme.DIM)
	var scroll = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(scroll)
	var text = ui._add_label(scroll, CardView.card_info(ui.db, opened), 14)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var close_btn = ui._add_button(col, "Close", close)
	close_btn.size_flags_horizontal = Control.SIZE_SHRINK_END

# ---------- actions ----------
func set_tab(t):
	tab = t
	show()

func toggle(key, value):
	if filters[key].has(value):
		filters[key].erase(value)
	else:
		filters[key].append(value)
	show()

func set_text(t):
	filters["text"] = t
	show()

func set_keyword(kw):
	filters["keyword"] = kw
	show()

func set_collectible(v):
	filters["collectible"] = v
	show()

func set_group(g):
	group_by = g
	show()

func set_size(w):
	card_w = w
	show()

func clear_filters():
	filters = {"text": "", "costs": [], "regions": [], "kinds": [], "rarities": [], "sets": [], "keyword": "", "collectible": "all"}
	show()

func open(id):
	opened = id
	show()

func close():
	opened = ""
	show()
