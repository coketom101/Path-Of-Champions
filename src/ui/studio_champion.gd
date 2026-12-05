extends RefCounted
# The studio's champion workshop: one page that builds a whole champion without code. Tabs cover the basics
# and portrait, the champion card with its level-ups and forms, the champion spell, the starting deck, level
# 1-50 rewards on top of the level template, the six stars and bonus stars (with constellation variants), the
# signature relic, and a playtest at any star and champion level. Data work is in src/studio/champion_kit.gd.
#
# Several entries are edited at once: `s.working` is the champion entry, `subs` holds working copies of its
# other parts (cards, deck, powers, relic, constellations), and `adds` new entries made on this page. commit()
# writes them all through StudioModel.batch, so one change is one undo step.
const ChampionKit = preload("res://src/studio/champion_kit.gd")
const StudioModel = preload("res://src/studio/studio_model.gd")
const Vocab = preload("res://src/content/vocabulary.gd")
const Describe = preload("res://src/content/describe.gd")
const ArtFolder = preload("res://src/content/art_folder.gd")
const UITheme = preload("res://src/ui/ui_theme.gd")
const ChampionFilters = preload("res://src/content/champion_filters.gd")
const CardWidget = preload("res://src/ui/card_widget.gd")
const CardView = preload("res://src/ui/card_view.gd")
const TABS = [["overview", "Overview"], ["cards", "Cards and forms"], ["deck", "Starting deck"], ["levels", "Levels 1-50"],
	["stars", "Stars"], ["relic", "Signature relic"], ["test", "Playtest"]]
const GALLERY_PAGE = 24
const PART_LABELS = {"champions": "Champion", "cards": "Cards", "decks": "Deck", "constellations": "Constellations", "powers": "Star powers",
	"relics": "Relics", "items": "Card items"}
const COST_LABELS = {"fragments": "Fragments", "star_crystals": "Star crystals", "nova_crystals": "Nova crystals", "gemstones": "Gemstones"}

var s                    # the studio screen
var kit
var tab = "overview"
var subs = {}            # "kind|id" -> working copy of a part edited on this page
var adds = []            # [kind, entry] made on this page, added on the next commit
var variant = ""         # constellation shown on the Stars tab
var open_form = ""       # form card expanded on the Cards tab
var gallery_open = false
var gallery_page = 0
var gallery_search = ""
var picture_path = ""
var test = {"stars": 6, "level": 30, "bonus": true, "relic": true, "enemy_deck": "base:deck_kael", "personality": "midrange", "constellation": ""}

func _init(studio):
	s = studio
	kit = ChampionKit.new(s.model)

func ui():
	return s.ui

func model():
	return s.model

func db():
	return s.model.db

func champ_id():
	return s.working.get("id", s.selected)

# A working copy of another entry, shared by every field drawn this render (null if it doesn't exist).
func sub(kind, id) -> Variant:
	if typeof(id) != TYPE_STRING or id == "":
		return null
	var key = kind + "|" + id
	if not subs.has(key):
		var e = model().get_entry(kind, id)
		if e == null:
			return null
		subs[key] = e.duplicate(true)
	return subs[key]

func editable(kind, id):
	return model().is_custom(kind, id)

# Writes the champion and every changed part as one undo step. Returns false when nothing could be written.
func commit(old_id):
	var changes = [["champions", old_id, s.working]]
	for key in subs:
		var kind = key.get_slice("|", 0)
		var id = key.get_slice("|", 1)
		if not editable(kind, id):
			continue
		var e = subs[key]
		if kind == "cards":
			s._fix_card_shape(e)
		if JSON.stringify(e) != JSON.stringify(model().pack[kind][id]):
			changes.append([kind, id, e])
	for a in adds:
		changes.append([a[0], "", a[1]])
	adds = []
	# A new champion name carries over to the parts that still have the old one (and their ids, while automatic).
	var before = model().get_entry("champions", old_id)
	if before != null and str(before.get("name", "")) != str(s.working.get("name", "")) and s.working.get("id", old_id) == old_id:
		kit.rename_changes(old_id, str(before.get("name", "")), str(s.working.get("name", "")), changes)
	return model().batch(changes)

# A new part, added with the next commit. Returns its id.
func add_part(kind, entry, local):
	var taken = {}
	for a in adds:
		taken[a[1]["id"]] = true
	entry["id"] = kind_id(local, taken)
	adds.append([kind, entry])
	return entry["id"]

func kind_id(local, taken):
	return kit._new_id(local, taken)

func key_of():
	return ChampionKit.slug(ChampionKit.short_name(s.working.get("name", "champion")))

# ---------- page ----------
func form(f):
	subs = {}
	var d = s.working
	if not editable("champions", s.selected):
		return
	# A flow row, so the tabs wrap instead of pushing the page wider than the window.
	var head = HFlowContainer.new()
	head.add_theme_constant_override("h_separation", 2)
	head.add_theme_constant_override("v_separation", 2)
	f.add_child(head)
	for t in TABS:
		UITheme.tab(s._btn(head, t[1], select_tab.bind(t[0])), tab == t[0]).custom_minimum_size = Vector2(0, 34)
	match tab:
		"cards":
			_cards_tab(f, d)
		"deck":
			_deck_tab(f, d)
		"levels":
			_levels_tab(f, d)
		"stars":
			_stars_tab(f, d)
		"relic":
			_relic_tab(f, d)
		"test":
			_test_tab(f, d)
		_:
			_overview_tab(f, d)

func select_tab(t):
	tab = t
	s.show()

# Read-only base champions: offer a full copy.
func base_form(f):
	ui()._add_label(f, "This champion is base content (read-only). Copy it to get an editable champion with its own cards, deck, stars and relic.", 14, UITheme.GOLD)
	UITheme.primary(s._btn(f, "Copy whole champion", s.on_duplicate)).size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var p = kit.parts(s.selected)
	var lines = []
	for kind in p:
		if not p[kind].is_empty():
			lines.append("%s: %s" % [PART_LABELS.get(kind, kind.capitalize()), ", ".join(PackedStringArray(_names_of(kind, p[kind])))])
	ui()._add_label(f, "Its parts:\n" + "\n".join(PackedStringArray(lines)), 13, UITheme.DIM)

# A label that wraps inside a row instead of widening it.
func _wrap_label(row, text, size, color):
	var l = ui()._add_label(row, text, size, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.custom_minimum_size.x = 80
	return l

func _names_of(kind, ids):
	var out = []
	for id in ids:
		var e = model().get_entry(kind, id)
		out.append(e.get("name", id) if e != null else id)
	return out

# Playstyle category, themes and skill level (shown on the Champions page and used by its filters).
func _profile_fields(f, d):
	s._section(f, "PLAYSTYLE AND SKILL LEVEL")
	var cats = ChampionFilters.ids_of(ChampionFilters.CATEGORIES)
	var row = s._row(f, "Playstyle")
	var pick = s._option(row, [""] + cats, str(d.get("playstyle", "")), func(v):
		if v == "":
			d.erase("playstyle")
		else:
			d["playstyle"] = v
		s.commit(), "(guess from the card)")
	for i in range(1, pick.item_count):
		pick.set_item_text(i, ChampionFilters.label_of(pick.get_item_metadata(i)))
		pick.set_item_tooltip(i, ChampionFilters.hint_of(pick.get_item_metadata(i)))
	var lrow = s._row(f, "Skill level")
	var levels = ChampionFilters.ids_of(ChampionFilters.DIFFICULTIES)
	var lpick = s._option(lrow, levels, str(d.get("difficulty", "intermediate")), func(v): d["difficulty"] = v; s.commit())
	for i in range(lpick.item_count):
		lpick.set_item_text(i, ChampionFilters.label_of(lpick.get_item_metadata(i)))
		lpick.set_item_tooltip(i, ChampionFilters.hint_of(lpick.get_item_metadata(i)))
	var trow = s._row(f, "Themes")
	var flow = HFlowContainer.new()
	flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	flow.add_theme_constant_override("h_separation", 10)
	trow.add_child(flow)
	var have = d.get("themes", [])
	for t in ChampionFilters.THEMES:
		var box = CheckBox.new()
		box.text = t[1]
		box.tooltip_text = t[2]
		box.button_pressed = have.has(t[0])
		box.toggled.connect(func(on):
			var list = d.get("themes", []).duplicate()
			if on and not list.has(t[0]):
				list.append(t[0])
			elif not on:
				list.erase(t[0])
			if list.is_empty():
				d.erase("themes")
			else:
				d["themes"] = list
			s.commit())
		flow.add_child(box)

# ---------- overview ----------
func _overview_tab(f, d):
	s._section(f, "CHAMPION")
	s._text(f, "Id", d, "id")
	s._text(f, "Name", d, "name")
	var row = s._row(f, "Region")
	var regions = ChampionKit.REGIONS.duplicate()
	if str(d.get("region", "")) != "" and not regions.has(d["region"]):
		regions.append(d["region"])
	s._option(row, regions, d.get("region", ""), func(v): d["region"] = v; s.commit())
	s._text(f, "Own region name", d, "region").placeholder_text = "or type a new region"
	s._text(f, "Homeland", d, "homeland").placeholder_text = "flavour: where in the region they come from"
	s._text(f, "Description", d, "description", true)
	_profile_fields(f, d)
	_portrait(f, d)
	s._section(f, "UNLOCK")
	var unlock = d.get("unlock", {})
	d["unlock"] = unlock
	s._int_opt(f, "Adventure wins needed", unlock, "adventures_won", 0, 999)
	var need = unlock.get("champion_level", {})
	for other in need.keys():
		var r = s._row(f, "Needs level")
		var spin = SpinBox.new()
		spin.min_value = 1
		spin.max_value = 50
		spin.value = int(need[other])
		spin.value_changed.connect(func(v): need[other] = int(v); s.commit())
		r.add_child(spin)
		var e = model().get_entry("champions", other)
		ui()._add_label(r, "with " + (e.get("name", other) if e != null else other), 13)
		s._btn(r, "Remove", func():
			need.erase(other)
			if need.is_empty():
				unlock.erase("champion_level")
			s.commit())
	var others = s._ids_of("champions").filter(func(x): return x != s.selected and not need.has(x))
	var add = s._row(f, "Needs another champion")
	s._labeled_option(add, [""] + others, s._names("champions", others), "", func(v):
		if v != "":
			need[v] = 10
			unlock["champion_level"] = need
			s.commit(), "(add: reach a level with...)")
	s._section(f, "SUPPORT CARDS")
	ui()._add_label(f, "Up to 6 cards that join the deck when this champion is picked as a support champion in an adventure.", 12, UITheme.DIM)
	s._id_list(f, "Support cards", d, "support_cards", s._card_ids(), true)
	if d.get("support_cards", []).is_empty():
		d.erase("support_cards")
	s._section(f, "WHOLE CHAMPION")
	ui()._add_label(f, "%d parts: champion, cards and forms, deck, constellations, star powers and relic." % kit.part_count(s.selected), 12, UITheme.DIM)
	var bar = HFlowContainer.new()
	bar.add_theme_constant_override("h_separation", 6)
	f.add_child(bar)
	s._btn(bar, "Copy whole champion", s.on_duplicate)
	s._btn(bar, "Export champion", export_champion).tooltip_text = "Writes this champion and its parts (with its picture) to a file in the export folder"
	s._btn(bar, "Delete champion", s.on_delete).tooltip_text = "Removes the champion and the parts nothing else uses (Undo brings it back)"

func export_path():
	return "%s/%s.json" % [s.io_path.get_base_dir(), key_of()]

func export_champion():
	var path = export_path()
	s.note = ("Exported %s to %s. Import it from the pack file box." % [s.working.get("name", ""), path]) if kit.export_to(s.selected, path) else "Could not write " + path
	s.show()

# Portrait: the champion card's picture (a file, or art borrowed from any card), else its painted emblem.
func _portrait(f, d):
	s._section(f, "PORTRAIT")
	var card = sub("cards", d.get("card", ""))
	if card == null or not editable("cards", d.get("card", "")):
		ui()._add_label(f, "The champion card is base content. Make an editable copy on the Cards tab to change its picture.", 12, UITheme.DIM)
		return
	var pic = model().pack["cards"][card["id"]].get("art", {}).get("image", "")
	ui()._add_label(f, "Picture: " + (pic if pic != "" else "(none: the painted emblem below is used)"), 13)
	var bar = HFlowContainer.new()
	bar.add_theme_constant_override("h_separation", 6)
	f.add_child(bar)
	s._btn(bar, "Close the art gallery" if gallery_open else "Choose from game art", func(): gallery_open = not gallery_open; s.show())
	if pic != "":
		s._btn(bar, "Use the emblem instead", func(): kit.clear_picture(s.selected); s.note = "Picture removed."; s.show())
	if gallery_open:
		_gallery(f, use_picture)
	var row = s._row(f, "Picture file")
	var path = LineEdit.new()
	path.text = picture_path
	path.placeholder_text = "a .png, .jpg or .webp on this computer"
	path.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	path.text_changed.connect(func(t): picture_path = t)
	row.add_child(path)
	s._btn(row, "Use", func(): use_picture(picture_path))
	s._btn(row, "Browse", browse_picture)
	ui()._add_label(f, "Pictures are copied into your pack, shrunk to card size. Emblem and hue are used when there is no picture.", 12, UITheme.DIM)
	s._art(f, card)

func use_picture(path):
	var err = kit.set_picture(s.selected, path)
	for id in kit.picture_cards(s.selected):
		CardWidget._textures.erase(kit.picture_of(id))
	s.note = "Picture set." if err == "" else err
	if err == "":
		gallery_open = false
	s.show()
	return err

func browse_picture():
	var dialog = FileDialog.new()
	dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	dialog.access = FileDialog.ACCESS_FILESYSTEM
	dialog.filters = PackedStringArray(["*.png, *.jpg, *.jpeg, *.webp ; Pictures"])
	dialog.use_native_dialog = true
	dialog.file_selected.connect(func(p): picture_path = p; use_picture(p); dialog.queue_free())
	dialog.canceled.connect(dialog.queue_free)
	ui().add_child(dialog)
	dialog.popup_centered_ratio(0.6)

# The game-art gallery: a search box and pages of pictures; pressing one calls on_pick with its file.
func _gallery(f, on_pick, kinds = ["cards"]):
	var row = s._row(f, "Search art")
	var search = LineEdit.new()
	search.text = gallery_search
	search.placeholder_text = "card name" if kinds == ["cards"] else "name"
	search.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	search.text_submitted.connect(func(t): gallery_search = t; gallery_page = 0; s.show())
	row.add_child(search)
	var choices = kit.picture_choices(gallery_search, kinds)
	var pages = max(1, int(ceil(choices.size() / float(GALLERY_PAGE))))
	gallery_page = clamp(gallery_page, 0, pages - 1)
	var nav = HBoxContainer.new()
	nav.add_theme_constant_override("separation", 8)
	f.add_child(nav)
	s._btn(nav, "Previous", func(): gallery_page -= 1; s.show()).disabled = gallery_page == 0
	ui()._add_label(nav, "Page %d of %d (%d pictures)" % [gallery_page + 1, pages, choices.size()], 13, UITheme.DIM)
	s._btn(nav, "Next", func(): gallery_page += 1; s.show()).disabled = gallery_page >= pages - 1
	var grid = HFlowContainer.new()
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	f.add_child(grid)
	for i in range(gallery_page * GALLERY_PAGE, min(choices.size(), (gallery_page + 1) * GALLERY_PAGE)):
		var pick = choices[i]
		var b = Button.new()
		b.custom_minimum_size = Vector2(92, 120) if kinds == ["cards"] else Vector2(92, 92)
		b.tooltip_text = pick[2]
		b.expand_icon = true
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.icon = _thumb(pick[1])
		b.pressed.connect(func(): on_pick.call(pick[1]))
		grid.add_child(b)

static var _thumbs = {}
static func _thumb(path) -> Variant:
	if _thumbs.has(path):
		return _thumbs[path]
	var img = load("res://src/content/art_folder.gd").load_image(path)
	var tex = null
	if img != null:
		img.resize(88, int(88.0 * img.get_height() / max(1, img.get_width())), Image.INTERPOLATE_BILINEAR)
		tex = ImageTexture.create_from_image(img)
	_thumbs[path] = tex
	return tex

# ---------- cards and forms ----------
func _cards_tab(f, d):
	s._section(f, "CHAMPION CARD")
	var units = s._card_ids(true).filter(func(id): return model().get_entry("cards", id).get("champion", false))
	var row = s._row(f, "Card")
	s._labeled_option(row, units, s._names("cards", units), d.get("card", ""), func(v): d["card"] = v; s.commit())
	var cid = str(d.get("card", ""))
	if not editable("cards", cid):
		_copy_button(f, "cards", cid, "This card is base content.")
		return
	var card = sub("cards", cid)
	_card_fields(f, card)
	s._level_up(f, card)
	_level_buttons(f, card)
	s._abilities_editor(f, card)
	_forms_section(f, d, card)
	_spell_section(f, d)

func _copy_button(f, kind, id, why):
	if model().get_entry(kind, id) == null:
		return
	ui()._add_label(f, why + " Make an editable copy to change it here; the champion will use the copy.", 12, UITheme.DIM)
	s._btn(f, "Make an editable copy", func():
		var new_id = kit.own_part(s.selected, kind, id)
		s.working = model().get_entry("champions", s.selected).duplicate(true)
		s.note = "Copied into your pack as %s." % new_id
		s.show()).size_flags_horizontal = Control.SIZE_SHRINK_BEGIN

func _card_fields(f, card):
	s._text(f, "Name", card, "name")
	s._int(f, "Mana cost", card, "cost", 0, 100)
	if card.get("type", "") in ["unit", "equipment"]:
		s._int(f, "Power", card, "power", 0, 99)
		s._int(f, "Health", card, "health", 1, 99)
	s._enum(f, "Rarity", [""] + Vocab.RARITIES, card, "rarity", "(champion)")
	s._subtypes(f, card)
	s._text(f, "Card text", card, "text", true)
	s._text(f, "Flavour text", card, "flavor").placeholder_text = "optional"
	if card.get("type", "") == "unit":
		s._keywords(f, card)

func _level_buttons(f, card):
	# Level-ups can count the champion's own counter, raised by "Add to counter" effects in any ability.
	if card.has("level_up"):
		var row = s._row(f, "Or its own counter")
		var edit = LineEdit.new()
		var current = str(card["level_up"].get("counter", ""))
		edit.text = "" if Vocab.LEVEL_COUNTERS.has(current) else current
		edit.placeholder_text = "e.g. sigils (raised by Add to counter effects)"
		edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var apply = func(t):
			var name = ChampionKit.slug(t) if t.strip_edges() != "" else ""
			if name != "" and name != current:
				card["level_up"]["counter"] = name
				s.commit()
		edit.text_submitted.connect(apply)
		edit.focus_exited.connect(func(): apply.call(edit.text))
		row.add_child(edit)
	var bar = HFlowContainer.new()
	bar.add_theme_constant_override("h_separation", 6)
	f.add_child(bar)
	s._btn(bar, "Write card text from the rules", func(): write_card_text(card))
	s._btn(bar, "+ New level-up form", func(): new_form(card, true)).tooltip_text = "Adds a new levelled card and a level-up rule (or path) into it"
	s._btn(bar, "+ New extra form", func(): new_form(card, false)).tooltip_text = "Adds a form outside the level-ups, for stances or transformations (use a Transform effect to switch)"

# Card text from the card's rules: its keywords and abilities, then its level-up rule or paths.
func write_card_text(card):
	var lines = []
	var rules = Describe.entry_text(db(), card)
	if rules != "":
		lines.append(rules)
	if card.has("level_up"):
		lines.append(ChampionKit.level_text(card["level_up"]))
	elif card.has("level_paths"):
		var paths = []
		for p in card["level_paths"]:
			paths.append("%s: %d %s" % [CardView.path_name(p), int(p.get("at_least", 1)), CardView.counter_text(p.get("counter", ""))])
		lines.append("Level up (first to finish): " + "; ".join(PackedStringArray(paths)) + ".")
	card["text"] = "\n".join(PackedStringArray(lines))
	s.commit()

# A new form starts as a copy of `from` with +1|+1, marked as a token so it never shows in decks.
func new_form(from, levelled):
	var d = s.working
	var e = from.duplicate(true)
	for key in ["level_up", "level_paths", "id"]:
		e.erase(key)
	e["token"] = true
	e["champion"] = true
	e["power"] = int(e.get("power", 1)) + 1
	e["health"] = int(e.get("health", 1)) + 1
	var n = kit.forms_of(str(d.get("card", ""))).size() + d.get("forms", []).size() + adds.size() + 1
	e["name"] = "%s, Form %d" % [ChampionKit.short_name(from.get("name", "Champion")), n]
	var id = add_part("cards", e, key_of() + "_form_%d" % n)
	if levelled:
		if from.has("level_paths"):
			from["level_paths"].append({"id": "path_%d" % (from["level_paths"].size() + 1), "name": e["name"], "counter": "blocks", "at_least": 3, "into": id})
		elif from.has("level_up"):
			var first = from["level_up"].duplicate(true)
			first["id"] = "path_1"
			first["name"] = "Path 1"
			from["level_paths"] = [first, {"id": "path_2", "name": "Path 2", "counter": "blocks", "at_least": 3, "into": id}]
			from.erase("level_up")
		else:
			from["level_up"] = {"counter": "nexus_strikes", "at_least": 2, "into": id}
	else:
		var forms = d.get("forms", [])
		forms.append(id)
		d["forms"] = forms
	open_form = id
	s.note = "Added %s." % e["name"]
	s.commit()

func _forms_section(f, d, card):
	s._section(f, "FORMS")
	var forms = kit.forms_of(str(d.get("card", "")))
	forms.erase(d.get("card", ""))
	var extra = d.get("forms", [])
	if forms.is_empty() and extra.is_empty():
		ui()._add_label(f, "No other forms yet. Level-up forms come from the level-up rule above.", 12, UITheme.DIM)
	for id in forms + extra:
		var fc = model().get_entry("cards", id)
		if fc == null:
			continue
		var line = s._row(f, "Extra form" if extra.has(id) and not forms.has(id) else "Level-up form")
		var label = "%s  %d mana  %d|%d" % [fc.get("name", id), int(fc.get("cost", 0)), int(fc.get("power", 0)), int(fc.get("health", 0))]
		_wrap_label(line, label, 13, UITheme.GOLD)
		var head = HFlowContainer.new()
		head.add_theme_constant_override("h_separation", 6)
		f.add_child(head)
		if editable("cards", id):
			s._btn(head, "Close" if open_form == id else "Edit here", func(): open_form = "" if open_form == id else id; s.show())
		s._btn(head, "Open in card editor", func(): s.open_part("cards", id))
		if extra.has(id):
			s._btn(head, "Remove", func(): extra.erase(id); s.commit())
		if open_form == id and editable("cards", id):
			var fd = sub("cards", id)
			_card_fields(f, fd)
			s._level_up(f, fd)
			s._abilities_editor(f, fd)
			s._btn(f, "Write this form's card text from the rules", func(): write_card_text(fd)).size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	if not extra.is_empty():
		ui()._add_label(f, "Extra forms are reached with a Transform effect (for example in an ability or a spell) and count as the champion's cards.", 12, UITheme.DIM)
	var row = s._row(f, "Add an existing form")
	var units = s._card_ids(true).filter(func(x): return not forms.has(x) and not extra.has(x) and x != d.get("card", ""))
	s._labeled_option(row, [""] + units, s._names("cards", units), "", func(v):
		if v != "":
			extra.append(v)
			d["forms"] = extra
			s.commit(), "(pick a unit card)")
	if extra.is_empty():
		d.erase("forms")

func _spell_section(f, d):
	s._section(f, "CHAMPION SPELL")
	var spells = s._card_ids().filter(func(id): return model().get_entry("cards", id).get("type", "") == "spell")
	var row = s._row(f, "Spell")
	s._labeled_option(row, [""] + spells, s._names("cards", spells), d.get("champion_spell", ""), func(v):
		if v == "":
			d.erase("champion_spell")
		else:
			d["champion_spell"] = v
		s.commit(), "(none)")
	var sid = str(d.get("champion_spell", ""))
	if sid == "":
		s._btn(f, "+ Create a champion spell", new_spell).size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		return
	if not editable("cards", sid):
		_copy_button(f, "cards", sid, "This spell is base content.")
		return
	var sp = sub("cards", sid)
	s._btn(f, "Open in card editor", func(): s.open_part("cards", sid)).size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	s._text(f, "Name", sp, "name")
	s._int(f, "Mana cost", sp, "cost", 0, 100)
	s._enum(f, "Speed", Vocab.SPEEDS, sp, "speed")
	s._spell_targets(f, sp)
	s._text(f, "Card text", sp, "text", true)
	s._btn(f, "Write card text from the rules", func(): sp["text"] = Describe.entry_text(db(), sp); s.commit()).size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	s._effects_editor(f, sp, "effects", 0)
	var deck = sub("decks", str(d.get("starter_deck", "")))
	if deck != null and editable("decks", d["starter_deck"]) and not deck.get("cards", {}).has(sid):
		s._btn(f, "Put 2 in the starting deck", func(): deck["cards"][sid] = 2; s.commit()).size_flags_horizontal = Control.SIZE_SHRINK_BEGIN

func new_spell():
	var d = s.working
	var short = ChampionKit.short_name(d.get("name", "Champion"))
	var id = add_part("cards", {"name": short + "'s Gambit", "type": "spell", "cost": 2, "speed": "fast", "target": "enemy_unit",
		"effects": [{"op": "damage", "amount": 2, "target": "chosen"}], "text": "Deal 2 to an enemy unit."}, key_of() + "_spell")
	d["champion_spell"] = id
	var deck = sub("decks", str(d.get("starter_deck", "")))
	if deck != null and editable("decks", d["starter_deck"]):
		deck["cards"][id] = 2
	s.commit()

# ---------- starting deck ----------
func _deck_tab(f, d):
	s._section(f, "STARTING DECK")
	var decks = s._ids_of("decks")
	var row = s._row(f, "Deck")
	s._labeled_option(row, decks, s._names("decks", decks), d.get("starter_deck", ""), func(v): d["starter_deck"] = v; s.commit())
	var did = str(d.get("starter_deck", ""))
	if not editable("decks", did):
		_copy_button(f, "decks", did, "This deck is base content.")
		return
	var deck = sub("decks", did)
	s._text(f, "Deck name", deck, "name")
	var cards = deck.get("cards", {})
	deck["cards"] = cards
	var total = 0
	for id in cards:
		total += int(cards[id])
	var ok = total >= 10 and total <= 40
	ui()._add_label(f, "%d cards (a starting deck holds 10 to 40). Cards from levels and stars join it in adventures." % total, 13,
		UITheme.DIM if ok else Color(1.0, 0.6, 0.6))
	if deck.get("format", "") != "starter":
		s._btn(f, "Mark as a starting deck", func(): deck["format"] = "starter"; s.commit()).size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var ids = cards.keys()
	ids.sort_custom(func(a, b):
		var ca = model().get_entry("cards", a)
		var cb = model().get_entry("cards", b)
		return [int(ca.get("cost", 0)) if ca != null else 0, a] < [int(cb.get("cost", 0)) if cb != null else 0, b])
	for id in ids:
		var c = model().get_entry("cards", id)
		var line = HBoxContainer.new()
		line.add_theme_constant_override("separation", 8)
		f.add_child(line)
		var tag = ""
		if id == d.get("card", ""):
			tag = "  (champion)"
		elif id == d.get("champion_spell", ""):
			tag = "  (champion spell)"
		var name = ui()._add_label(line, "%d  %s%s" % [int(c.get("cost", 0)) if c != null else 0, c.get("name", id) if c != null else id, tag], 13)
		name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var spin = SpinBox.new()
		spin.min_value = 1
		spin.max_value = 6
		spin.value = int(cards[id])
		spin.value_changed.connect(func(v): cards[id] = int(v); s.commit())
		line.add_child(spin)
		s._btn(line, "Remove", func(): cards.erase(id); s.commit())
	var add = s._row(f, "Add card")
	var choices = s._card_ids().filter(func(x):
		var c = model().get_entry("cards", x)
		return c != null and (not c.get("token", false) or x == d.get("card", "")))
	s._labeled_option(add, [""] + choices, s._names("cards", choices), "", func(id):
		if id != "":
			cards[id] = min(6, int(cards.get(id, 0)) + 1)
			s.commit(), "(choose a card)")

# ---------- levels 1-50 ----------
func _levels_tab(f, d):
	s._section(f, "LEVEL TEMPLATE")
	var templates = db().progression.keys()
	templates.sort()
	var names = {}
	for t in templates:
		names[t] = db().progression[t].get("name", t)
	var row = s._row(f, "Levels follow")
	s._labeled_option(row, templates, names, d.get("progression", "base:default_levels"), func(v): d["progression"] = v; s.commit())
	ui()._add_label(f, "Every champion gets the template's rewards (grey). Add this champion's own rewards on top (gold): starting cards, powers, relics, card items or bonuses.", 12, UITheme.DIM)
	var rewards = d.get("level_rewards", [])
	d["level_rewards"] = rewards
	s._section(f, "REWARDS BY LEVEL")
	for r in kit.level_rows(s.selected):
		if r["template"].is_empty() and r["own"].is_empty():
			continue
		var head = HBoxContainer.new()
		head.add_theme_constant_override("separation", 10)
		f.add_child(head)
		var lv = ui()._add_label(head, "LV %d" % r["level"], 13)
		UITheme.heading(lv, 13, UITheme.GOLD, 1, 800)
		lv.custom_minimum_size.x = 56
		ui()._add_label(head, "%d XP" % r["xp"], 11, UITheme.FAINT).custom_minimum_size.x = 70
		var texts = []
		for e in r["template"]:
			texts.append(e.get("text", kit.reward_text(e.get("reward", {}))))
		ui()._add_label(head, "; ".join(PackedStringArray(texts)), 12, UITheme.DIM).size_flags_horizontal = Control.SIZE_EXPAND_FILL
		for i in r["own"]:
			_own_reward(f, rewards, i)
	_add_reward(f, rewards)

func _own_reward(f, rewards, i):
	var e = rewards[i]
	var reward = e.get("reward", {})
	e["reward"] = reward
	var panel = PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UITheme.box(Color(UITheme.GOLD, 0.06), Color(UITheme.GOLD, 0.4), 1, 6))
	f.add_child(panel)
	var box = VBoxContainer.new()
	panel.add_child(box)
	var head = HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	box.add_child(head)
	ui()._add_label(head, "Champion reward at level", 13, UITheme.GOLD)
	var lvl = SpinBox.new()
	lvl.min_value = 2
	lvl.max_value = 50
	lvl.value = int(e.get("level", 2))
	lvl.value_changed.connect(func(v): e["level"] = int(v); s.commit())
	head.add_child(lvl)
	ui()._add_label(head, "", 12).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s._btn(head, "Remove", func(): rewards.remove_at(i); s.commit())
	for key in ChampionKit.REWARD_NUMBERS:
		if reward.has(key):
			s._int_opt(box, ChampionKit.REWARD_NUMBERS[key], reward, key, -50, 100)
	if reward.has("cards"):
		s._id_list(box, "Cards in deck", reward, "cards", s._card_ids(), true)
	if reward.has("powers"):
		s._id_list(box, "Powers", reward, "powers", s._ids_of("powers") + s._ids_of("relics"))
	if reward.has("relics"):
		s._id_list(box, "Relics unlocked", reward, "relics", s._ids_of("relics"), false, "relics")
	if reward.has("items"):
		for pair in reward["items"]:
			var r = s._row(box, "Card item")
			var it = model().get_entry("items", str(pair.get("item", "")))
			var cd = model().get_entry("cards", str(pair.get("card", "")))
			ui()._add_label(r, "%s on every %s" % [it.get("name", "?") if it != null else "?", cd.get("name", "?") if cd != null else "?"], 13)
	for key in ["cards", "powers", "relics", "items"]:
		if reward.get(key, null) is Array and reward[key].is_empty():
			reward.erase(key)
	var text = s._text(box, "Text", e, "text")
	text.placeholder_text = kit.reward_text(reward)

# Adds a champion reward: a level, a kind and (for lists) what it gives.
var new_reward = {"level": 2, "kind": "max_nexus", "id": "", "card": ""}
func _add_reward(f, rewards):
	s._section(f, "ADD A REWARD")
	var row = s._row(f, "At level")
	var lvl = SpinBox.new()
	lvl.min_value = 2
	lvl.max_value = 50
	lvl.value = new_reward["level"]
	lvl.value_changed.connect(func(v): new_reward["level"] = int(v))
	row.add_child(lvl)
	var kinds = ChampionKit.REWARD_NUMBERS.keys() + ChampionKit.REWARD_LISTS.keys() + ["items"]
	var labels = ChampionKit.REWARD_NUMBERS.duplicate()
	labels.merge(ChampionKit.REWARD_LISTS)
	labels["items"] = "Card item on a starting-deck card"
	s._labeled_option(row, kinds, labels, new_reward["kind"], func(v): new_reward["kind"] = v; new_reward["id"] = ""; new_reward["card"] = ""; s.show())
	var k = new_reward["kind"]
	var options = []
	match k:
		"cards":
			options = s._card_ids()
		"powers":
			options = s._ids_of("powers") + s._ids_of("relics")
		"relics":
			options = s._ids_of("relics")
		"items":
			options = s._ids_of("items")
	if not options.is_empty():
		var pick = s._row(f, "Gives")
		s._option(pick, [""] + options, new_reward["id"], func(v): new_reward["id"] = v, "(choose)")
	if k == "items":
		var on = s._row(f, "On card")
		# the champion's own cards, then every other card in its starting deck
		var cards = kit.forms_of(str(s.working.get("card", "")))
		var deck = model().get_entry("decks", str(s.working.get("starter_deck", "")))
		if deck != null:
			var rest = deck.get("cards", {}).keys().filter(func(x): return not cards.has(x))
			rest.sort()
			cards.append_array(rest)
		if new_reward["card"] == "" and not cards.is_empty():
			new_reward["card"] = cards[0]
		s._option(on, cards, new_reward["card"], func(v): new_reward["card"] = v)
	s._btn(f, "Add reward", func(): add_reward(new_reward["level"], k, new_reward["id"], new_reward["card"])).size_flags_horizontal = Control.SIZE_SHRINK_BEGIN

func add_reward(level, k, id = "", card = ""):
	var d = s.working
	var rewards = d.get("level_rewards", [])
	var reward = {}
	if ChampionKit.REWARD_NUMBERS.has(k):
		reward[k] = 1 if k in ["relic_slots", "revives", "rerolls"] else (10 if k == "start_gold" else 2)
	elif k == "items":
		if id == "" or card == "":
			s.note = "Pick an item and a card first."
			s.show()
			return false
		reward["items"] = [{"card": card, "item": id}]
	else:
		if id == "":
			s.note = "Pick what the reward gives first."
			s.show()
			return false
		reward[k] = [id]
	var e = {"level": int(level), "reward": reward}
	e["text"] = kit.reward_text(reward)
	rewards.append(e)
	rewards.sort_custom(func(a, b): return int(a["level"]) < int(b["level"]))
	d["level_rewards"] = rewards
	s.commit()
	return true

# ---------- stars ----------
func _stars_tab(f, d):
	var consts = kit.constellations_of(s.selected)
	if not consts.has(variant):
		variant = kit.default_constellation(s.selected)
	s._section(f, "CONSTELLATION")
	if consts.is_empty():
		ui()._add_label(f, "No constellation yet.", 13, UITheme.DIM)
		s._btn(f, "+ Create a constellation", new_variant).size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		return
	var row = s._row(f, "Variant")
	var names = {}
	for id in consts:
		var c = model().get_entry("constellations", id)
		names[id] = c.get("name", id) + ("  (default)" if c.get("default", false) else "")
	s._labeled_option(row, consts, names, variant, func(v): variant = v; s.show())
	var bar = HFlowContainer.new()
	bar.add_theme_constant_override("h_separation", 6)
	f.add_child(bar)
	s._btn(bar, "+ New variant", new_variant).tooltip_text = "A copy of this constellation that players can switch to outside an adventure"
	s._btn(bar, "Open in star map editor", func(): s.open_part("constellations", variant)).tooltip_text = "Drag stars, draw links and add branches on the map"
	if not editable("constellations", variant):
		_copy_button(f, "constellations", variant, "This constellation is base content.")
		return
	var con = sub("constellations", variant)
	if not con.get("default", false):
		s._btn(bar, "Make default", func():
			for other in consts:
				var o = sub("constellations", other)
				if o != null and editable("constellations", other):
					o["default"] = other == variant
			s.commit())
	if consts.size() > 1:
		s._btn(bar, "Delete variant", func():
			model().batch([["constellations", variant, null]])
			variant = ""
			s.note = "Variant deleted (Undo brings it back)."
			s.show())
	s._text(f, "Name", con, "name")
	for n in range(1, 7):
		var node = _main_star(con, n)
		if node == null:
			s._btn(f, "+ Add the %d-star node" % n, func(): add_main_star(con, n)).size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		else:
			_star_editor(f, con, node)
	_bonus_stars(f, con)

func _main_star(con, n) -> Variant:
	for node in con.get("nodes", []):
		if node.get("kind", "") == "star" and int(node.get("star", 0)) == n:
			return node
	return null

func add_main_star(con, n):
	var nodes = con.get("nodes", [])
	var node = ChampionKit.star_nodes({})[n - 1]
	var id = node["id"]
	var k = 2
	while nodes.any(func(x): return x["id"] == id):
		id = "s%d_%d" % [n, k]
		k += 1
	node["id"] = id
	var prev = _main_star(con, n - 1) if n > 1 else null
	node["requires"] = [prev["id"]] if prev != null else []
	nodes.append(node)
	con["nodes"] = nodes
	s.commit()

func new_variant():
	var d = s.working
	var src = model().get_entry("constellations", variant) if variant != "" else null
	var e
	if src == null:
		e = {"name": ChampionKit.short_name(d.get("name", "")) + "'s Path", "champion": s.selected, "default": true, "nodes": ChampionKit.star_nodes({2: {"max_nexus": 2}, 4: {"start_gold": 10}})}
	else:
		e = src.duplicate(true)
		e["name"] = str(src.get("name", "Constellation")) + " (variant)"
		e["default"] = false
		e["champion"] = s.selected
	variant = add_part("constellations", e, key_of() + "_stars")
	s.note = "Added the %s constellation." % e["name"]
	s.commit()

func _star_editor(f, con, node):
	var n = int(node.get("star", 0))
	s._section(f, "%d STAR%s" % [n, "" if n == 1 else "S"])
	s._text(f, "Name", node, "name")
	var cost = node.get("cost", {})
	node["cost"] = cost
	var crow = HFlowContainer.new()
	crow.add_theme_constant_override("h_separation", 6)
	crow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s._row(f, "Unlock cost").add_child(crow)
	for c in ["fragments", "star_crystals", "nova_crystals", "gemstones"]:
		var pair = HBoxContainer.new()
		crow.add_child(pair)
		ui()._add_label(pair, COST_LABELS[c], 12, UITheme.DIM)
		var spin = SpinBox.new()
		spin.max_value = 99999
		spin.value = int(cost.get(c, 0))
		spin.value_changed.connect(func(v):
			if int(v) == 0:
				cost.erase(c)
			else:
				cost[c] = int(v)
			s.commit())
		pair.add_child(spin)
	var eff = node.get("effect", {})
	node["effect"] = eff
	var mode = "power" if eff.has("powers") else "reward"
	var row = s._row(f, "Gives")
	s._labeled_option(row, ["power", "reward"], {"power": "A star power", "reward": "Bonuses, cards or relics"}, mode, func(m):
		if m == mode:
			return
		if m == "power":
			eff.clear()
			eff["powers"] = [new_star_power(n)]
		else:
			eff.erase("powers")
			eff["max_nexus"] = 2
		s.commit())
	if mode == "power":
		var earlier = [""]
		for other in con.get("nodes", []):
			if other.get("kind", "") == "star" and int(other.get("star", 0)) < n and other.get("effect", {}).has("powers"):
				earlier.append(other["id"])
		if earlier.size() > 1:
			s._enum(f, "Upgrades (replaces)", earlier, node, "replaces", "(adds to earlier stars)")
		for pid in eff["powers"].duplicate():
			_power_editor(f, eff, pid)
		s._btn(f, "+ Another power on this star", func(): eff["powers"].append(new_star_power(n)); s.commit()).size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	else:
		node.erase("replaces")
		_reward_fields(f, eff)

func _reward_fields(f, eff):
	for key in ChampionKit.REWARD_NUMBERS:
		s._int_opt(f, ChampionKit.REWARD_NUMBERS[key], eff, key, -50, 100)
	s._id_list(f, "Cards in deck", eff, "cards", s._card_ids(), true)
	s._id_list(f, "Relics", eff, "relics", s._ids_of("relics"), false, "relics")
	for key in ["cards", "relics"]:
		if eff.get(key, null) is Array and eff[key].is_empty():
			eff.erase(key)

# A star power drawn inline: its name, text and abilities (the visual rule builder), or a pick of an existing power.
func _power_editor(f, eff, pid):
	var row = s._row(f, "  Star power")
	var options = s._ids_of("powers")
	s._labeled_option(row, options, s._names("powers", options), pid, func(v):
		eff["powers"][eff["powers"].find(pid)] = v
		s.commit())
	if eff["powers"].size() > 1:
		s._btn(row, "Remove", func(): eff["powers"].erase(pid); s.commit())
	if not editable("powers", pid):
		var p = model().get_entry("powers", pid)
		ui()._add_label(f, "  " + str(p.get("text", "")) if p != null else "  (unknown power)", 12, UITheme.DIM)
		return
	var p = sub("powers", pid)
	s._text(f, "  Name", p, "name")
	s._text(f, "  Text", p, "text", true)
	s._btn(f, "Write text from the rules", func(): p["text"] = Describe.entry_text(db(), p); s.commit()).size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_part_picture(f, "powers", pid, p)
	s._abilities_editor(f, p)

func new_star_power(n):
	var short = ChampionKit.short_name(s.working.get("name", "Champion"))
	var p = {"name": "%s %d-Star Power" % [short, n], "rarity": "legendary", "kind": "star_power", "champion": s.selected,
		"abilities": [{"trigger": "game_start", "effects": [{"op": "draw", "amount": 1}]}]}
	p["text"] = Describe.entry_text(db(), p)
	return add_part("powers", p, key_of() + "_star_%d" % n)

func _bonus_stars(f, con):
	s._section(f, "BONUS STARS")
	ui()._add_label(f, "Bonus stars hang off the main stars and cost gemstones by default. Move them and draw new links in the star map editor.", 12, UITheme.DIM)
	var nodes = con.get("nodes", [])
	for node in nodes.filter(func(x): return x.get("kind", "") != "star"):
		var head = s._row(f, str(node.get("name", node["id"])))
		var needs = node.get("requires", [])
		_wrap_label(head, "after %s: %s" % [", ".join(PackedStringArray(needs)) if not needs.is_empty() else "nothing",
			kit.reward_text(node.get("effect", {}))], 12, UITheme.DIM)
		s._btn(head, "Close" if open_form == con["id"] + "/" + node["id"] else "Edit", func():
			var key = con["id"] + "/" + node["id"]
			open_form = "" if open_form == key else key
			s.show())
		s._btn(head, "Remove", func():
			con["nodes"] = nodes.filter(func(x): return x["id"] != node["id"])
			for other in con["nodes"]:
				other.get("requires", []).erase(node["id"])
			s.commit())
		if open_form == con["id"] + "/" + node["id"]:
			s._text(f, "  Name", node, "name")
			var cost = node.get("cost", {})
			node["cost"] = cost
			s._int_opt(f, "  Gemstones", cost, "gemstones", 0, 99999)
			var eff = node.get("effect", {})
			node["effect"] = eff
			_reward_fields(f, eff)
			s._id_list(f, "Powers", eff, "powers", s._ids_of("powers"))
			if eff.get("powers", []).is_empty():
				eff.erase("powers")
	var add = s._row(f, "Add a bonus star after")
	var mains = []
	for node in nodes:
		mains.append(node["id"])
	s._option(add, [""] + mains, "", func(after):
		if after == "":
			return
		var parent = nodes.filter(func(x): return x["id"] == after)[0]
		var id = "b%d" % (nodes.size() + 1)
		while nodes.any(func(x): return x["id"] == id):
			id += "_"
		var y = 0 if int(parent.get("y", 1)) != 0 else 2
		nodes.append({"id": id, "name": "Bonus Star", "kind": "bonus", "x": int(parent.get("x", 0)), "y": y, "requires": [after],
			"cost": {"gemstones": 50}, "effect": {"max_nexus": 1}})
		con["nodes"] = nodes
		open_form = con["id"] + "/" + id
		s.commit(), "(choose a star)")

# ---------- signature relic ----------
func _relic_tab(f, d):
	s._section(f, "SIGNATURE RELIC")
	var relics = s._ids_of("relics")
	var row = s._row(f, "Relic")
	s._labeled_option(row, [""] + relics, s._names("relics", relics), d.get("signature_relic", ""), func(v):
		if v == "":
			d.erase("signature_relic")
		else:
			d["signature_relic"] = v
		s.commit(), "(none)")
	var rid = str(d.get("signature_relic", ""))
	if rid == "":
		s._btn(f, "+ Create a signature relic", new_relic).size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		return
	if not editable("relics", rid):
		_copy_button(f, "relics", rid, "This relic is base content.")
		return
	var r = sub("relics", rid)
	s._text(f, "Name", r, "name")
	s._enum(f, "Rarity", Vocab.RARITIES, r, "rarity")
	s._text(f, "Text", r, "text", true)
	var lock = s._row(f, "Only this champion")
	var box = CheckBox.new()
	box.button_pressed = r.get("champion", "") == s.selected
	box.toggled.connect(func(on):
		if on:
			r["champion"] = s.selected
		else:
			r.erase("champion")
		s.commit())
	lock.add_child(box)
	s._btn(f, "Write text from the rules", func():
		var prefix = (ChampionKit.short_name(d.get("name", "")) + " only. ") if r.get("champion", "") == s.selected else ""
		r["text"] = prefix + Describe.entry_text(db(), r)
		s.commit()).size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var unlocked_at = 0
	for e in d.get("level_rewards", []):
		if e.get("reward", {}).get("relics", []).has(rid):
			unlocked_at = int(e["level"])
	if unlocked_at > 0:
		ui()._add_label(f, "Players unlock it at champion level %d (Levels tab)." % unlocked_at, 12, UITheme.DIM)
	else:
		ui()._add_label(f, "Players don't get it yet: unlock it with a level reward.", 12, UITheme.GOLD)
		s._btn(f, "Unlock it at level 9", func(): add_reward(9, "relics", rid)).size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_part_picture(f, "relics", rid, r)
	s._abilities_editor(f, r)

# A picture for a relic or star power held on this page (a working copy): borrowed game art or a file.
var picture_for = ""   # "kind|id" whose art gallery is open
func _part_picture(f, kind, id, entry):
	var key = "%s|%s" % [kind, id]
	var row = s._row(f, "  Picture")
	var img = str(entry.get("image", ""))
	var what = ui()._add_label(row, img.get_file() if img != "" else "(none: the painted emblem)", 13)
	what.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	what.clip_text = true
	what.custom_minimum_size.x = 40
	s._btn(row, "Close the gallery" if picture_for == key else "Game art", func():
		picture_for = "" if picture_for == key else key
		s.show())
	if img != "":
		s._btn(row, "Remove", func():
			entry.erase("image")
			ArtFolder.remove_pack_picture(kind, id)
			s.commit())
	if picture_for == key:
		_gallery(f, func(path): use_part_picture(kind, id, entry, path), kit.PICTURE_POOLS[kind])

func use_part_picture(kind, id, entry, path):
	var saved = kit.save_entry_picture(kind, id, path)
	if saved["error"] != "":
		s.note = saved["error"]
		s.show()
		return saved["error"]
	entry["image"] = saved["image"]
	picture_for = ""
	s.note = "Picture set."
	s.commit()
	return ""

func new_relic():
	var d = s.working
	var short = ChampionKit.short_name(d.get("name", "Champion"))
	var r = {"name": short + "'s Keepsake", "rarity": "epic", "champion": s.selected,
		"abilities": [{"trigger": "round_start", "effects": [{"op": "buff", "target": "weakest_ally", "power": 1, "health": 1, "duration": "permanent"}]}]}
	r["text"] = short + " only. " + Describe.entry_text(db(), r)
	d["signature_relic"] = add_part("relics", r, key_of() + "_relic")
	s.commit()

# ---------- playtest ----------
func _test_tab(f, d):
	s._section(f, "PLAYTEST")
	ui()._add_label(f, "Try the champion at any star and champion level without unlocking anything. Your pack is saved first; normal progress is never touched.", 12, UITheme.DIM)
	var srow = s._row(f, "Stars")
	var stars = SpinBox.new()
	stars.max_value = 6
	stars.value = test["stars"]
	stars.value_changed.connect(func(v): test["stars"] = int(v); s.show())
	srow.add_child(stars)
	var lrow = s._row(f, "Champion level")
	var lvl = SpinBox.new()
	lvl.min_value = 1
	lvl.max_value = 50
	lvl.value = test["level"]
	lvl.value_changed.connect(func(v): test["level"] = int(v); s.show())
	lrow.add_child(lvl)
	var consts = kit.constellations_of(s.selected)
	if consts.size() > 1:
		var crow = s._row(f, "Constellation")
		s._labeled_option(crow, [""] + consts, s._names("constellations", consts), test["constellation"], func(v): test["constellation"] = v; s.show(), "(default)")
	for opt in [["bonus", "Bonus stars on"], ["relic", "Signature relic on"]]:
		var r = s._row(f, opt[1])
		var box = CheckBox.new()
		box.button_pressed = test[opt[0]]
		box.toggled.connect(func(on): test[opt[0]] = on; s.show())
		r.add_child(box)
	var decks = s._ids_of("decks")
	var erow = s._row(f, "Enemy deck")
	s._labeled_option(erow, decks, s._names("decks", decks), test["enemy_deck"], func(v): test["enemy_deck"] = v)
	var arow = s._row(f, "Enemy AI style")
	s._option(arow, Vocab.PERSONALITIES, test["personality"], func(v): test["personality"] = v)
	if model().get_entry("decks", str(d.get("starter_deck", ""))) != null:
		var b = kit.bonuses(s.selected, test["level"], test["stars"], test["constellation"], test["bonus"])
		var lines = ["Nexus health: %d" % (20 + b["max_nexus"])]
		var powers = _names_of("powers", b["powers"].filter(func(x): return model().get_entry("powers", x) != null))
		powers.append_array(_names_of("relics", b["powers"].filter(func(x): return model().get_entry("relics", x) != null)))
		if test["relic"] and str(d.get("signature_relic", "")) != "":
			powers.append(_names_of("relics", [d["signature_relic"]])[0] + " (relic)")
		lines.append("Powers: " + (", ".join(PackedStringArray(powers)) if not powers.is_empty() else "none"))
		if not b["cards"].is_empty():
			lines.append("Extra cards: " + ", ".join(PackedStringArray(_names_of("cards", b["cards"]))))
		if not b["items"].is_empty():
			lines.append("Card items: %d" % b["items"].size())
		ui()._add_label(f, "\n".join(PackedStringArray(lines)), 13)
	var go = UITheme.primary(s._btn(f, "Start test battle", playtest))
	go.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	go.custom_minimum_size.x = 200

# Saves the pack, reloads content and starts the battle. Returns false (with a note) when the champion or one of
# its parts has problems that keep it out of the game.
func playtest():
	var result = kit.check(s.selected)
	if not result["errors"].is_empty():
		s.note = "Fix the problems first: " + str(result["errors"][0]).split(": ", true, 1)[-1]
		s.show()
		return false
	model().save_pack()
	ui().reload_content()
	var cfg = kit.playtest_config(s.selected, test)
	var missing = []
	for id in cfg["player"]["cards"]:
		if not ui().db.cards.has(id) and not missing.has(id):
			missing.append(id)
	for id in cfg["player"]["powers"]:
		if not ui().db.powers.has(id) and not ui().db.relics.has(id) and not missing.has(id):
			missing.append(id)
	if not ui().db.champions.has(s.selected) or not missing.is_empty():
		s.note = "Some parts did not load (%s). Check the problems list." % ", ".join(PackedStringArray(missing if not missing.is_empty() else [s.selected]))
		s.show()
		return false
	ui().start_config(cfg)
	return true

# ---------- preview ----------
func preview(v):
	var c = model().get_entry("champions", s.selected)
	if c == null:
		return
	var cid = str(c.get("card", ""))
	var holder = CenterContainer.new()
	v.add_child(holder)
	var card = model().get_entry("cards", cid)
	if card != null:
		var w = CardWidget.new()
		w.custom_minimum_size = Vector2(170, 236)
		w.size = w.custom_minimum_size
		w.setup(card_info(cid), "none", false)
		holder.add_child(w)
	var forms = kit.forms_of(cid)
	forms.erase(cid)
	if not forms.is_empty():
		var row = HFlowContainer.new()
		row.add_theme_constant_override("h_separation", 4)
		v.add_child(row)
		for id in forms.slice(0, 4):
			var w = CardWidget.new()
			w.custom_minimum_size = Vector2(80, 112)
			w.size = w.custom_minimum_size
			w.setup(card_info(id), "none", true)
			w.tooltip_text = model().get_entry("cards", id).get("name", id)
			row.add_child(w)
	ui()._add_label(v, "%s\n%s" % [str(c.get("region", "")), str(c.get("description", ""))], 12, UITheme.DIM)
	if not model().is_custom("champions", s.selected):
		return
	var result = kit.check(s.selected)
	if result["errors"].is_empty():
		ui()._add_label(v, "Ready to play." if result["warnings"].is_empty() else "Playable.", 13, Color(0.5, 1.0, 0.6))
	else:
		ui()._add_label(v, "PROBLEMS", 12, Color(1.0, 0.5, 0.5))
		for err in result["errors"]:
			ui()._add_label(v, "- " + str(err).split(": ", true, 1)[-1], 12, Color(1.0, 0.65, 0.65))
	if not result["warnings"].is_empty():
		ui()._add_label(v, "TO DO", 12, UITheme.GOLD)
		for wn in result["warnings"]:
			ui()._add_label(v, "- " + wn, 12, UITheme.GOLD_DIM)

func card_info(id):
	var e = model().get_entry("cards", id)
	var info = {"id": id, "name": e.get("name", ""), "cost": e.get("cost", 0), "kind": "champion" if e.get("champion", false) else e.get("type", "unit"),
		"type": e.get("type", "unit"), "text": e.get("text", ""), "keywords": [], "keyword_ids": e.get("keywords", []).duplicate()}
	for kw in e.get("keywords", []):
		info["keywords"].append(str(s.keyword_entry(kw).get("name", kw)))
	if e.has("art"):
		info["art"] = e["art"]
	var pic = kit.picture_of(id)
	if pic != "":
		info["art_file"] = pic
	if e.get("type", "") in ["unit", "equipment"]:
		info["power"] = e.get("power", 0)
		info["health"] = e.get("health", 0)
	if e.get("type", "") == "spell":
		info["subtitle"] = str(e.get("speed", "")).capitalize() + " spell"
	return info
