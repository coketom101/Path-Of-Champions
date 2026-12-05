extends RefCounted
# The Codex screen: a tab per kind (cards, champions, keywords, relics, powers, bosses, regions), a search box and
# filters on the left with the matching entries, and the chosen entry on the right: its picture, rules text, lore,
# where to find it and related entries to jump to. The data and rules live in src/content/codex.gd.
const UITheme = preload("res://src/ui/ui_theme.gd")
const ArtFolder = preload("res://src/content/art_folder.gd")
const Codex = preload("res://src/content/codex.gd")

const MAX_ROWS = 150
const RARITY_NAMES = {"common": "Common", "rare": "Rare", "epic": "Epic", "legendary": "Legendary", "champion": "Champion",
	"beginner": "Beginner", "intermediate": "Intermediate", "expert": "Expert"}

var ui
var codex = null
var kind = "cards"
var filters = {"text": "", "sets": [], "regions": [], "rarities": []}
var selected = {}       # kind -> entry id shown on the right
var shown = []          # entry ids the list shows, in order (tests read it)
var history = []        # [kind, id] pairs opened through "See also", for Back
var _list = null
var _detail = null
var _count = null
var _db_seen = null     # the database the codex was built for (rebuilt when content reloads)

func _init(main_ui):
	ui = main_ui

func model():
	if codex == null or _db_seen != ui.db:
		codex = Codex.new(ui.db)
		_db_seen = ui.db
		if ui.packs != null:
			for s in ui.packs.pack_ids():
				var info = ui.packs.manifest(s)
				if typeof(info) == TYPE_DICTIONARY and str(info.get("name", "")) != "":
					codex.pack_names[s] = str(info["name"])
	return codex

func show():
	ui.screen = "codex"
	model()
	var page = ui.menus._header("Codex")
	var tabs = HFlowContainer.new()
	tabs.add_theme_constant_override("h_separation", 2)
	page.add_child(tabs)
	for k in Codex.KINDS:
		var b = ui._add_button(tabs, "%s  %d" % [Codex.KIND_NAMES[k], codex.count(k)], set_kind.bind(k))
		UITheme.tab(b, kind == k)
		b.name = "Tab_" + k
	var body = HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 14)
	page.add_child(body)
	_left(body)
	var panel = PanelContainer.new()
	panel.name = "CodexDetail"
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", UITheme.glass())
	body.add_child(panel)
	var scroll = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel.add_child(scroll)
	_detail = VBoxContainer.new()
	_detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detail.add_theme_constant_override("separation", 8)
	scroll.add_child(_detail)
	_fill_list()
	_fill_detail()
	ui.render_count += 1

# ---------- the list ----------
func _left(body):
	var panel = PanelContainer.new()
	panel.name = "CodexList"
	panel.custom_minimum_size.x = 430
	panel.add_theme_stylebox_override("panel", UITheme.glass())
	body.add_child(panel)
	var v = VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	panel.add_child(v)
	var search = LineEdit.new()
	search.name = "CodexSearch"
	search.placeholder_text = "Search names, rules and lore"
	search.text = filters["text"]
	search.clear_button_enabled = true
	search.text_changed.connect(set_text)
	v.add_child(search)
	var f = codex.facets(kind)
	if f["sets"].size() > 1:
		_chips(v, "sets", f["sets"].map(func(s): return [s, codex.pack_name(s)]))
	if f["rarities"].size() > 1:
		_chips(v, "rarities", f["rarities"].map(func(r): return [r, RARITY_NAMES.get(r, str(r).capitalize())]))
	if f["regions"].size() > 1:
		var pick = OptionButton.new()
		pick.name = "RegionPick"
		pick.add_theme_font_override("font", ThemeDB.fallback_font)
		pick.add_item("Every region")
		for i in range(f["regions"].size()):
			pick.add_item(f["regions"][i])
			if filters["regions"].has(f["regions"][i]):
				pick.select(i + 1)
		pick.item_selected.connect(func(i): set_region("" if i == 0 else f["regions"][i - 1]))
		v.add_child(pick)
	_count = ui._add_label(v, "", 12, UITheme.DIM)
	var scroll = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(scroll)
	_list = VBoxContainer.new()
	_list.name = "CodexRows"
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 2)
	scroll.add_child(_list)

func _chips(v, key, options):
	var flow = HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 4)
	flow.add_theme_constant_override("v_separation", 4)
	v.add_child(flow)
	for opt in options:
		var b = ui._add_button(flow, str(opt[1]), toggle.bind(key, opt[0]))
		UITheme.chip(b, filters[key].has(opt[0]))

func _fill_list():
	for c in _list.get_children():
		_list.remove_child(c)
		c.queue_free()
	var found = codex.filtered(kind, filters)
	shown = []
	_count.text = "%d of %d" % [found.size(), codex.count(kind)]
	if found.is_empty():
		ui._add_label(_list, "Nothing matches. Try fewer words or clear a filter.", 14, UITheme.DIM)
		return
	if not selected.has(kind) or not found.any(func(e): return e["id"] == selected[kind]):
		selected[kind] = found[0]["id"]
	for e in found.slice(0, MAX_ROWS):
		shown.append(e["id"])
		var b = Button.new()
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.text = "%s\n%s" % [e["name"], e["caption"]]
		b.clip_text = true
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_override("font", ThemeDB.fallback_font)
		b.add_theme_font_size_override("font_size", UITheme.fs(13))
		_row_style(b, e["id"] == selected[kind])
		b.pressed.connect(open.bind(kind, e["id"]))
		b.set_meta("entry", e["id"])
		_list.add_child(b)
	if found.size() > MAX_ROWS:
		ui._add_label(_list, "Showing the first %d. Search or filter to see the rest." % MAX_ROWS, 12, UITheme.DIM)

func _row_style(b, on):
	var s = UITheme.box(Color(UITheme.GOLD, 0.14) if on else Color(0.03, 0.05, 0.14, 0.55), UITheme.GOLD if on else Color(0.2, 0.25, 0.45, 0.5), 1, 6)
	s.content_margin_left = 10
	s.content_margin_top = 4
	s.content_margin_bottom = 4
	var h = s.duplicate()
	h.border_color = UITheme.GOLD
	for st in ["normal", "pressed", "focus"]:
		b.add_theme_stylebox_override(st, s)
	b.add_theme_stylebox_override("hover", h)
	b.add_theme_color_override("font_color", UITheme.GOLD_BRIGHT if on else Color("#d4d9ef"))

# ---------- the chosen entry ----------
func _fill_detail():
	for c in _detail.get_children():
		_detail.remove_child(c)
		c.queue_free()
	var id = selected.get(kind, "")
	var e = codex.entry(kind, id)
	if e.is_empty():
		ui._add_label(_detail, "Choose an entry on the left.", 15, UITheme.DIM)
		return
	var d = codex.detail(kind, id)
	var top = HBoxContainer.new()
	top.add_theme_constant_override("separation", 18)
	_detail.add_child(top)
	_picture(top, e)
	var col = VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 6)
	top.add_child(col)
	if not history.is_empty():
		var back = ui._add_button(col, "<  " + str(codex.entry(history[-1][0], history[-1][1]).get("name", "Back")), go_back)
		back.flat = true
		back.name = "CodexBack"
		back.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		back.add_theme_color_override("font_color", UITheme.DIM)
	UITheme.caption(ui._add_label(col, "%s  -  %s" % [Codex.KIND_NAMES[kind].to_upper(), codex.pack_name(e["set"]).to_upper()], 12))
	var t = ui._add_label(col, e["name"].to_upper(), 24)
	UITheme.heading(t, 24, UITheme.GOLD, 3, 700)
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var facts = [e["caption"]]
	if e["region"] != "" and kind != "regions" and not e["caption"].contains(e["region"]):
		facts.append(e["region"])
	ui._add_label(col, "  -  ".join(PackedStringArray(facts)), 13, UITheme.DIM)
	var rules = _rules_text(e)
	if rules != "":
		var r = ui._add_label(col, rules, 15)
		r.name = "CodexRules"
		r.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if str(d.get("lore", "")) != "":
		_section("Lore")
		var l = ui._add_label(_detail, str(d["lore"]), 15, Color("#d8cfae"))
		l.name = "CodexLore"
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.add_theme_font_override("font", _italic())
	if not d.get("where", []).is_empty():
		_section("Where to find it" if kind not in ["regions", "keywords"] else "Where it turns up")
		var w = ui._add_label(_detail, "\n".join(PackedStringArray(d["where"].map(func(x): return "-  " + str(x)))), 14)
		w.name = "CodexWhere"
		w.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if not d.get("related", []).is_empty():
		_section("See also")
		var flow = HFlowContainer.new()
		flow.name = "CodexRelated"
		flow.add_theme_constant_override("h_separation", 6)
		flow.add_theme_constant_override("v_separation", 6)
		_detail.add_child(flow)
		for r in d["related"]:
			if codex.entry(r[0], r[1]).is_empty():
				continue
			var b = ui._add_button(flow, str(r[2]), follow.bind(r[0], r[1]))
			UITheme.chip(b, false)
			b.tooltip_text = Codex.KIND_NAMES.get(r[0], "")

func _section(title):
	var gap = Control.new()
	gap.custom_minimum_size.y = 4
	_detail.add_child(gap)
	_detail.add_child(UITheme.SectionTitle.new(title))

func _italic():
	var f = SystemFont.new()
	f.font_italic = true
	return f

func _rules_text(e) -> String:
	match kind:
		"cards":
			return codex.card_rules(e["id"])
		"champions":
			var ch = ui.db.champions[e["id"]]
			var c = ui.db.cards.get(ch.get("card", ""), {})
			return str(c.get("text", ""))
		"regions":
			return ""
	return e["text"]

func _picture(parent, e):
	var holder = Control.new()
	var size = Vector2(200, 280)
	var info = {}
	match kind:
		"cards":
			info = ui._card_info(e["id"])
		"champions":
			var card = str(ui.db.champions[e["id"]].get("card", ""))
			if ui.db.cards.has(card):
				info = ui._card_info(card)
		"bosses":
			var card = codex.boss_art_card(e["id"])
			if card != "":
				info = ui._card_info(card)
		"relics", "powers":
			size = Vector2(150, 150)
			info = {"art_only": true, "id": e["id"], "kind": "spell", "art_file": ArtFolder.find(kind, e["id"])}
		"keywords":
			var path = ArtFolder.keyword_icon(e["id"])
			if path != "":
				var tex = ui.CardWidget.texture(path)
				if tex != null:
					var r = TextureRect.new()
					r.texture = tex
					r.custom_minimum_size = Vector2(96, 96)
					r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
					r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
					r.name = "CodexPicture"
					parent.add_child(r)
			return
		"regions":
			return
	if info.is_empty():
		return
	holder.custom_minimum_size = size
	holder.name = "CodexPicture"
	parent.add_child(holder)
	var w = ui.CardWidget.new()
	w.custom_minimum_size = size
	w.size = size
	w.setup(info)
	w.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(w)

# ---------- actions ----------
func set_kind(k):
	kind = k
	filters = {"text": filters["text"], "sets": [], "regions": [], "rarities": []}
	history = []
	show()

func set_text(t):
	filters["text"] = t
	if _list != null and is_instance_valid(_list):
		_fill_list()
		_fill_detail()

func set_region(r):
	filters["regions"] = [] if r == "" else [r]
	show()

func toggle(key, value):
	if filters[key].has(value):
		filters[key].erase(value)
	else:
		filters[key].append(value)
	show()

func open(k, id):
	selected[k] = id
	if k != kind or _list == null or not is_instance_valid(_list):
		kind = k
		show()
		return
	if _list != null and is_instance_valid(_list):
		for b in _list.get_children():
			if b is Button:
				_row_style(b, b.get_meta("entry", "") == id)
		_fill_detail()

# "See also": jump to another entry (clearing filters that would hide it), remembering where you were.
func follow(k, id):
	history.append([kind, selected.get(kind, "")])
	if k != kind or not codex.filtered(k, filters).any(func(e): return e["id"] == id):
		kind = k
		filters = {"text": "", "sets": [], "regions": [], "rarities": []}
	selected[k] = id
	show()

func go_back():
	if history.is_empty():
		return
	var last = history.pop_back()
	kind = last[0]
	selected[kind] = last[1]
	if not codex.filtered(kind, filters).any(func(e): return e["id"] == last[1]):
		filters = {"text": "", "sets": [], "regions": [], "rarities": []}
	show()
