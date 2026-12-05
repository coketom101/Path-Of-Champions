extends RefCounted
# Adventure screens: map, rewards, shop, healer, events and the end of a run.
# Like the combat screen, these only read the run state and call AdventureRun methods.
const CardView = preload("res://src/ui/card_view.gd")
const MapView = preload("res://src/ui/map_view.gd")
const MapPan = preload("res://src/ui/map_pan.gd")
const UITheme = preload("res://src/ui/ui_theme.gd")
const ArtFolder = preload("res://src/content/art_folder.gd")
const RewardReveal = preload("res://src/ui/reward_reveal.gd")
const NodeButton = preload("res://src/ui/node_button.gd")
const AdventureRunScript = preload("res://src/adventure/adventure_run.gd")
const ArtBanner = preload("res://src/ui/art_banner.gd")
const Wayfarers = preload("res://src/adventure/wayfarers.gd")
const RelicSets = preload("res://src/content/relic_sets.gd")
const Tutorial = preload("res://src/tutorial/tutorial.gd")
const NODE_SIZE = Vector2(130, 92)
const RARITY_COLORS = {"common": Color(0.75, 0.78, 0.85), "rare": Color(0.45, 0.70, 1.0), "epic": Color(0.80, 0.50, 1.0), "legendary": Color("#f3d48a")}
const NODE_GLYPHS = {"encounter": "battle", "elite": "elite", "boss": "boss", "shop": "shop", "healer": "healer", "card": "card",
	"power": "power", "relic": "relic", "gold": "gold", "event": "event", "item": "item", "champion": "champion",
	"upgrade": "upgrade", "removal": "removal", "treasure": "treasure", "trader": "shop"}
const COLUMN_GAP = 136
const ROW_GAP = 130
const NODE_LABELS = {"encounter": "Battle", "elite": "Elite battle", "boss": "BOSS", "shop": "Shop",
	"healer": "Healer", "card": "Card reward", "power": "Power reward", "relic": "Relic", "gold": "Gold", "event": "Event", "item": "Item", "champion": "Support",
	"upgrade": "Upgrade", "removal": "Card removal", "treasure": "Treasure", "trader": "Trader"}
const NODE_COLORS = {"encounter": "unit", "elite": "champion", "boss": "champion", "shop": "equipment",
	"healer": "equipment", "card": "spell", "power": "spell", "relic": "champion", "gold": "landmark", "event": "landmark", "item": "equipment", "champion": "champion",
	"upgrade": "equipment", "removal": "spell", "treasure": "landmark", "trader": "equipment"}

var ui
var detail_label
var run_panel               # the run panel of the page being shown
var _footer                 # the page's footer, under its scroll list (page_footer())

# The strip under the page's scroll list, for the buttons that leave the screen: always on screen.
func page_footer():
	_footer.visible = true
	return _footer
const RUN_PANEL_W = 270

# The width the run panel takes beside the page (itself and the gap): its contents may make it wider than
# RUN_PANEL_W (a deck row with a long name, a wide scroll bar on phones).
func run_panel_room() -> float:
	var w = float(RUN_PANEL_W)
	if is_instance_valid(run_panel):
		w = max(w, run_panel.get_combined_minimum_size().x)
	return w + 14.0
var detail_scroll
const DETAIL_MIN_H = 96    # the Details box: this tall, growing with its text up to DETAIL_MAX_H, then it scrolls
const DETAIL_MAX_H = 230
var revealed_offer = ""     # the reward offer whose cards have already flipped over (shown once per offer)
var last_reveal_plan = []   # RewardReveal steps of the last reward screen, for tests

func _init(main_ui):
	ui = main_ui

func run():
	return ui.run

func db():
	return ui.db

# ---------- shared layout ----------
# Returns [main column, sidebar] with the run summary and the deck in the sidebar.
func _layout(title):
	ui._clear_screen()
	var page = VBoxContainer.new()
	page.add_theme_constant_override("separation", 10)
	ui.screen_root.add_child(page)
	var s = run().state
	# the title bar: a dark strip with a gold hairline, holding Back, the titles and the run's numbers as chips
	var strip = PanelContainer.new()
	strip.name = "TitleBar"
	strip.add_theme_stylebox_override("panel", UITheme.title_bar())
	page.add_child(strip)
	var top = HBoxContainer.new()
	top.add_theme_constant_override("separation", 12)
	strip.add_child(top)
	if not run().is_over():
		var back = ui._add_button(top, "Back", ui.show_menu)
		UITheme.back(back)
		back.text = "<  SAVE & QUIT"
		back.custom_minimum_size.x = 150
		back.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	else:
		# a finished run: Back ends it (rewards are already applied) and goes to the main menu, like the footer button
		var done = ui._add_button(top, "Back", ui.end_run)
		done.name = "EndRunBack"
		UITheme.back(done)
		done.text = "<  MAIN MENU"
		done.custom_minimum_size.x = 150
		done.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var titles = VBoxContainer.new()
	titles.add_theme_constant_override("separation", -4)
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(titles)
	UITheme.caption(ui._add_label(titles, run().adventure()["name"].to_upper(), 12))
	UITheme.heading(ui._add_label(titles, title.to_upper(), 26), 26, UITheme.GOLD, 5, 700)
	for pill in [["NEXUS", "%d / %d" % [s["nexus"], s["max_nexus"]], Color("#ffd27a")], ["GOLD", str(s["gold"]), UITheme.GOLD_BRIGHT],
			["DECK", str(s["deck"].size()), Color("#a8c4ff")], ["POWERS", str(s["powers"].size() + s.get("relics", []).size()), Color("#d8a8ff")],
			["REVIVES", str(int(s.get("revives", 0))), Color("#9ff0c0")], ["REROLLS", str(int(s.get("rerolls", 0))), Color("#9fd8f0")]]:
		_pill(top, pill[0], pill[1], pill[2])
	var columns = HBoxContainer.new()
	columns.add_theme_constant_override("separation", 14)
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(columns)
	# The page's own column sits in a scroll list that fills the room beside the run panel. Screens are sized to
	# fit it (the shop and the rewards shrink their cards), so normally nothing scrolls; but when one is still
	# taller or wider than the screen (a long event, large text, a small window), it scrolls here instead of
	# pushing its bottom buttons off the screen, where nothing could reach them.
	# A screen's way out (Leave shop, the buttons that end a run) goes in the footer under that list (page_footer()),
	# where no scrolling can move it.
	var page_side = VBoxContainer.new()
	page_side.name = "PageSide"
	page_side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page_side.add_theme_constant_override("separation", 10)
	columns.add_child(page_side)
	var page_scroll = ScrollContainer.new()
	page_scroll.name = "PageScroll"
	page_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page_side.add_child(page_scroll)
	_footer = VBoxContainer.new()
	_footer.name = "PageFooter"
	_footer.visible = false
	page_side.add_child(_footer)
	var main = VBoxContainer.new()
	main.name = "PageColumn"
	main.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main.add_theme_constant_override("separation", 10)
	page_scroll.add_child(main)
	var side_panel = PanelContainer.new()
	side_panel.name = "RunPanel"
	side_panel.custom_minimum_size.x = RUN_PANEL_W
	run_panel = side_panel
	side_panel.add_theme_stylebox_override("panel", UITheme.glass())
	columns.add_child(side_panel)
	var side = VBoxContainer.new()
	side.add_theme_constant_override("separation", 6)
	side_panel.add_child(side)
	if ui.message != "":
		ui._add_label(main, ui.message, 15, ui.PROMPT_COLOR)
	_guide_box(side)
	_build_sidebar(side)
	# Hovering a card on these screens shows it large with its keywords and items (main._show_inspect).
	var hover = Control.new()
	hover.name = "InspectPanel"
	hover.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hover.visible = false
	hover.z_index = 20
	hover.top_level = false
	ui.screen_root.add_child(hover)
	ui.inspect_panel = hover
	ui.inspect_label = null
	return [main, side]

# The guided adventure's coach: a tip for this screen at the top of the run panel, and a way out.
func _guide_box(side):
	if not run().state.has("guided"):
		return
	var tip = Tutorial.guided_tip(Tutorial.guided(), run().state["status"], run().state.get("node", ""))
	if tip == "":
		return
	var box = PanelContainer.new()
	box.name = "GuideTip"
	box.add_theme_stylebox_override("panel", UITheme.glow_box(Color(0.03, 0.05, 0.15, 0.97), UITheme.GOLD, Color(UITheme.GOLD, 0.25), 1, 10, 10))
	side.add_child(box)
	var v = VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	box.add_child(v)
	UITheme.heading(ui._add_label(v, "GUIDE", 12), 12, UITheme.GOLD, 3, 700)
	var text = ui._add_label(v, tip, 13)
	text.custom_minimum_size.x = 240
	text.name = "GuideText"
	if not run().is_over():
		var skip = ui._add_button(v, "Skip tutorial", ui.skip_guided_tutorial)
		skip.name = "SkipTutorial"
		skip.flat = true
		skip.add_theme_font_size_override("font_size", 12)
		skip.add_theme_color_override("font_color", UITheme.FAINT)
		skip.size_flags_horizontal = Control.SIZE_SHRINK_END
		skip.tooltip_text = "End the guided adventure. You can play it again from Tutorial on the main menu."

func _pill(parent, name, value, color):
	var p = PanelContainer.new()
	var st = UITheme.box(Color(0.03, 0.04, 0.12, 0.85), Color(color, 0.35), 1, 14)
	st.content_margin_left = 10
	st.content_margin_right = 10
	st.content_margin_top = 2
	st.content_margin_bottom = 2
	p.add_theme_stylebox_override("panel", st)
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	parent.add_child(p)
	var row = HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	p.add_child(row)
	UITheme.caption(ui._add_label(row, name, 10), UITheme.DIM)
	var v = ui._add_label(row, value, 16)
	UITheme.heading(v, 16, color, 1, 800)

func _build_sidebar(side):
	var s = run().state
	side.add_theme_constant_override("separation", 8)
	side.add_child(UITheme.SectionTitle.new("Details"))
	# Nothing in this panel may ask for more height than the page has: a panel taller than the screen pushes the
	# bottom of every adventure screen off it (0.37, Thomas's phone: a run with many powers and relics lost the
	# shop's Leave button that way). So the details sit in a box of a set height that scrolls when the text is
	# longer, and everything under them (duo, curses, powers, relics, the deck) shares one scroll list.
	detail_scroll = ScrollContainer.new()
	detail_scroll.name = "DetailScroll"
	detail_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	detail_scroll.custom_minimum_size.y = DETAIL_MIN_H
	side.add_child(detail_scroll)
	detail_label = ui._add_label(detail_scroll, "Hold a finger on anything to see its details." if UITheme.touch else "Hover over anything to see its details.", 13)
	detail_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_label.custom_minimum_size.x = 0
	var run_scroll = ScrollContainer.new()
	run_scroll.name = "RunScroll"
	run_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	run_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	side.add_child(run_scroll)
	side = VBoxContainer.new()
	side.name = "RunList"
	side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	side.add_theme_constant_override("separation", 8)
	run_scroll.add_child(side)
	# Duo partner and curses taken for this run (src/adventure/run_extras.gd).
	if db().champions.has(s.get("second_champion", "")):
		var duo = db().duos.get(s.get("duo", ""), {})
		var dl = ui._add_label(side, "Duo with %s%s" % [db().champions[s["second_champion"]]["name"], ("  -  " + duo["name"]) if duo.has("name") else ""], 13, UITheme.GOLD_BRIGHT)
		dl.name = "RunDuo"
		_hover(dl, str(duo.get("text", "Two champions travel together.")))
	if not s.get("curses", []).is_empty():
		var names = []
		for id in s["curses"]:
			names.append(db().curses.get(id, {}).get("name", id))
		var cl = ui._add_label(side, "Curses (heat %d): %s" % [int(s.get("heat", 0)), ", ".join(PackedStringArray(names))], 12, Color("#e07a7a"))
		cl.name = "RunCurses"
		var texts = []
		for id in s["curses"]:
			texts.append("%s: %s" % [db().curses.get(id, {}).get("name", id), db().curses.get(id, {}).get("text", "")])
		_hover(cl, "\n".join(PackedStringArray(texts)))
	var owned = s["powers"] + s.get("relics", [])
	side.add_child(UITheme.SectionTitle.new("Powers and relics", str(owned.size()) if not owned.is_empty() else ""))
	if owned.is_empty():
		ui._add_label(side, "(none yet)", 13, ui.DIM_COLOR)
	var shown = {}
	for id in owned:
		if shown.has(id):
			continue
		shown[id] = true
		var p = db().ability_source(id)
		var copies = s["powers"].count(id)
		var l = ui._add_label(side, "%s%s  -  %s" % [p["name"], "" if copies < 2 else " x%d" % copies, p["text"]], 12)
		l.add_theme_color_override("font_color", {"rare": Color("#8fc0ff"), "epic": Color("#d0a0ff"), "legendary": UITheme.GOLD_BRIGHT}.get(p.get("rarity", "common"), UITheme.TEXT))
	# Relic set bonuses that the run's relics turn on (src/content/relic_sets.gd).
	for pw in RelicSets.bonus_powers(db(), s.get("relics", [])):
		var sp = db().powers[pw]
		var sl = ui._add_label(side, "Set bonus: %s  -  %s" % [sp["name"], sp["text"]], 12)
		sl.name = "SetBonus_" + pw.replace(":", "_")
		sl.add_theme_color_override("font_color", UITheme.GOLD)
	side.add_child(UITheme.SectionTitle.new("Deck", str(s["deck"].size())))
	var rows = VBoxContainer.new()
	rows.name = "DeckRows"
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.add_theme_constant_override("separation", 3)
	side.add_child(rows)
	for line in deck_rows():
		rows.add_child(_deck_row(line))

# The deck as rows for the run panel: [{id, name, cost, copies, items}] by cost, then name.
func deck_rows() -> Array:
	var counts = {}
	for id in run().state["deck"]:
		counts[id] = counts.get(id, 0) + 1
	var ids = counts.keys()
	ids.sort_custom(func(a, b): return [db().cards[a]["cost"], db().cards[a]["name"]] < [db().cards[b]["cost"], db().cards[b]["name"]])
	var out = []
	for id in ids:
		var names = []
		for iid in db().cards[id].get("items", []):
			names.append(db().items.get(iid, {}).get("name", iid))
		out.append({"id": id, "name": db().cards[id]["name"], "cost": int(db().cards[id]["cost"]), "copies": counts[id], "items": names})
	return out

# One deck row: a cost gem, the name (items under it) and the number of copies, on a slim dark bar
# tinted at its left edge by the card's type.
func _deck_row(line):
	var bar = PanelContainer.new()
	var st = UITheme.box(Color(0.05, 0.06, 0.16, 0.85), Color(0, 0, 0, 0), 0, 6)
	st.border_width_left = 3
	var data = db().cards[line["id"]]
	st.border_color = ui.CardWidget.FRAME_COLORS.get(CardView.kind_of(data), ui.CardWidget.FRAME_COLORS["unit"])
	st.content_margin_left = 6
	st.content_margin_right = 8
	st.content_margin_top = 2
	st.content_margin_bottom = 2
	bar.add_theme_stylebox_override("panel", st)
	var row = HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	bar.add_child(row)
	var gem = PanelContainer.new()
	var gs = UITheme.box(Color("#13245e"), Color(UITheme.GOLD, 0.7), 1, 11)
	gs.content_margin_left = 0
	gs.content_margin_right = 0
	gem.add_theme_stylebox_override("panel", gs)
	gem.custom_minimum_size = Vector2(22, 22)
	row.add_child(gem)
	var c = ui._add_label(gem, str(line["cost"]), 12)
	c.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	c.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	UITheme.heading(c, 12, Color.WHITE, 0, 800)
	var name = ui._add_label(row, line["name"] + ("" if line["items"].is_empty() else "\n+ " + ", ".join(PackedStringArray(line["items"]))), 12)
	name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var n = ui._add_label(row, "x%d" % line["copies"], 12, UITheme.GOLD_BRIGHT if line["copies"] > 1 else UITheme.DIM)
	n.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_hover(bar, "%s (%d): %s" % [line["name"], line["cost"], data.get("text", "")])
	bar.mouse_filter = Control.MOUSE_FILTER_PASS
	return bar

func deck_summary():
	var counts = {}
	for id in run().state["deck"]:
		counts[id] = counts.get(id, 0) + 1
	var ids = counts.keys()
	ids.sort_custom(func(a, b): return [db().cards[a]["cost"], db().cards[a]["name"]] < [db().cards[b]["cost"], db().cards[b]["name"]])
	var out = []
	for id in ids:
		var line = "%dx %s (%d)" % [counts[id], db().cards[id]["name"], db().cards[id]["cost"]]
		var names = []
		for iid in db().cards[id].get("items", []):
			names.append(db().items.get(iid, {}).get("name", iid))
		if not names.is_empty():
			line += " + " + ", ".join(PackedStringArray(names))
		out.append(line)
	return out

func _detail(text):
	if is_instance_valid(detail_label):
		detail_label.text = text
	# The box grows with the text up to DETAIL_MAX_H; longer text scrolls inside it and never makes the panel
	# taller. It only grows while a screen is up, never shrinks back: the lists under it would jump about as a
	# finger scrolling them passes over one row after another.
	if is_instance_valid(detail_scroll):
		var width = max(detail_scroll.size.x - 10.0, 200.0)
		var font = detail_label.get_theme_font("font")
		var need = font.get_multiline_string_size(str(text), HORIZONTAL_ALIGNMENT_LEFT, width, detail_label.get_theme_font_size("font_size")).y
		detail_scroll.custom_minimum_size.y = max(detail_scroll.custom_minimum_size.y, clamp(need + 6.0, DETAIL_MIN_H, DETAIL_MAX_H))
		detail_scroll.scroll_vertical = 0

func _hover(control, text):
	control.mouse_entered.connect(_detail.bind(text))

# ---------- map ----------
func show_map():
	var parts = _layout("Map")
	var main = parts[0]
	var open = run().available_nodes()
	ui._add_label(main, "Choose your next stop: glowing nodes are open." if not open.is_empty() else "", 15, ui.PROMPT_COLOR)
	if run().can_claim_comeback():
		var cb = UITheme.primary(ui._add_button(main, "Claim your comeback boon: a free power", _on_comeback))
		cb.name = "ComebackBoon"
		cb.tooltip_text = "Your last adventure with this champion ended early. Choose a power for this one."
	if str(run().state.get("notice", "")) != "":
		ui._add_label(main, str(run().state["notice"]), 14, UITheme.GOLD_BRIGHT).name = "RunNotice"
	# Hints for hidden stops (at most two; stops hidden behind another hidden stop give none).
	var hints = []
	for n in run().adventure()["nodes"]:
		if run().is_hidden(n) and hints.size() < 2:
			var behind = n.get("secret", {}).get("visited", []).any(func(v): return run().node(v) != null and run().node(v).has("secret"))
			var h = run().secret_hint(n)
			if not behind and h != "" and not hints.has(h):
				hints.append(h)
	for h in hints:
		var hint = ui._add_label(main, "A secret stop is hidden on this road. To find it: %s." % h, 13, Color(0.78, 0.6, 1.0))
		hint.name = "SecretHint"
		hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	# the map sits on a glass panel under a section title, like the run panel beside it
	var panel = PanelContainer.new()
	panel.name = "MapPanel"
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", UITheme.glass())
	main.add_child(panel)
	var inner = VBoxContainer.new()
	inner.add_theme_constant_override("separation", 6)
	panel.add_child(inner)
	var stops = run().adventure()["nodes"].filter(func(n): return not run().is_hidden(n))
	var how = "drag to move, pinch to zoom" if UITheme.touch else "drag to move, scroll to zoom"
	inner.add_child(UITheme.SectionTitle.new("The road", "%d of %d stops  -  %s" % [run().state["completed"].size(), stops.size(), how]))
	# The map is bigger than its panel: MapPan moves it under the mouse or a finger and zooms it. It opens centred
	# on the stops you can go to next, at the zoom you last used.
	var pan = MapPan.new()
	pan.name = "MapPan"
	inner.add_child(pan)
	var view = MapView.new()
	var nodes = run().adventure()["nodes"].filter(func(n): return not run().is_hidden(n))
	var extent = Vector2.ZERO
	var centers = {}
	for n in nodes:
		var pos = Vector2(10 + int(n["x"]) * COLUMN_GAP, 10 + int(n["y"]) * ROW_GAP)
		centers[n["id"]] = pos + NODE_SIZE / 2
		extent = extent.max(pos + NODE_SIZE + Vector2(10, 10))
	pan.zoom = clamp(ui.map_zoom, MapPan.ZOOM_MIN, MapPan.ZOOM_MAX)
	pan.set_content(view, extent)
	pan.zoom_changed = func(z): ui.map_zoom = z
	# "You are here": the middle of where you stand and the stops you can go to next. The map opens there; after a
	# stop it starts where the last map was and glides over, and Back to me returns there after looking around.
	var here = []
	for id in open:
		if centers.has(id):
			here.append(centers[id])
	if centers.has(run().state.get("position", "")):
		here.append(centers[run().state["position"]])
	if not here.is_empty():
		var lo = here[0]
		var hi = here[0]
		for c in here:
			lo = lo.min(c)
			hi = hi.max(c)
		var back = UITheme.primary(Button.new())
		back.name = "BackToMe"
		back.add_theme_font_size_override("font_size", UITheme.fs(13))
		back.text = "BACK TO ME"
		back.tooltip_text = "Centre the map on where you are."
		back.focus_mode = Control.FOCUS_NONE
		back.size = Vector2(132, 44 if UITheme.touch else 34)
		pan.set_home_button(back)
		var key = "%s|%s" % [run().state.get("adventure", ""), run().state.get("seed", 0)]
		pan.smooth = not UITheme.reduced_motion and ui.effects_level() != "off"
		pan.open_on((lo + hi) / 2, ui.map_last.get("offset") if ui.map_last.get("key", "") == key else null)
		pan.moved = func(o): ui.map_last = {"key": key, "offset": o}
	var done = run().state["completed"]
	for n in nodes:
		for nxt in n["next"]:
			if not centers.has(nxt):
				continue   # a secret stop that is still hidden
			var travelled = done.has(n["id"]) and (done.has(nxt) or open.has(nxt))
			var color = Color(0.89, 0.72, 0.35) if travelled else Color(0.45, 0.52, 0.85, 0.55)
			view.lines.append([centers[n["id"]], centers[nxt], color, 3.0 if travelled else 1.5])
	for n in nodes:
		var state = "open" if open.has(n["id"]) else ("done" if done.has(n["id"]) else "locked")
		if n["id"] == run().state.get("position", "") and not open.has(n["id"]):
			state = "current"
		var b = NodeButton.new()
		var label = ("SECRET " + node_label(n).to_upper()) if n.has("secret") else node_label(n)
		b.setup(NODE_GLYPHS.get(n["type"], "battle"), state, label, n.get("name", ""),
			30.0 if n["type"] == "boss" or n.has("secret") else 24.0)
		var fx = run().node_effect(n)
		if fx != "" and state != "done":
			b.mark = db().ability_source(fx)["name"]
		b.tier = run().stop_tier(n)
		b.position = centers[n["id"]] - b.center()
		b.pressed.connect(_on_node.bind(n["id"]))
		_hover(b, node_details(n))
		view.add_child(b)
	view.queue_redraw()
	ui.render_count += 1

# Map caption of a stop: a boss with more stops after it is a mid-boss; item stops for champions say so.
func node_label(n):
	if run().is_midboss(n):
		return "Mid-boss"
	if n["type"] == "item" and n.get("reward", {}).get("target", "") == "champion":
		return "Champion item"
	return NODE_LABELS.get(n["type"], n["type"])

func node_details(n):
	var lines = ["%s: %s" % [node_label(n), n.get("name", "")]]
	if n.get("description", "") != "":
		lines.append(n["description"])
	if n["type"] in ["encounter", "elite", "boss"]:
		var foe = n["enemy"]
		var deck_name = db().decks[foe["deck"]]["name"] if foe.has("deck") else "custom deck"
		var nexus = int(foe.get("nexus", 20)) + int(run().adventure().get("mutators", {}).get("enemy_nexus", 0))
		var grown = run().enemy_nexus_bonus(nexus)
		lines.append("Enemy: %s, Nexus %d%s" % [deck_name, nexus + grown, (" (+%d for your strength)" % grown) if grown > 0 else ""])
		var growth = run().enemy_power_growth()
		if growth > 0.0:
			var mult = run().enemy_power_mult(growth)
			var gems = run().enemy_extra_gems(growth)
			lines.append("Enemy grows with your powers: stats +%d%%, effects +%d%%%s" % [int(round((mult["unit_stats"] - 1.0) * 100)),
				int(round((mult["effects"] - 1.0) * 100)), (", +%d starting mana" % gems) if gems > 0 and not foe.has("gems") else ""])
		var fx = run().node_effect(n)
		if fx != "":
			lines.append("Enemy effect: %s - %s" % [db().ability_source(fx)["name"], db().ability_source(fx)["text"].trim_prefix("Enemy effect. ")])
		for pw in foe.get("powers", []):
			lines.append("Enemy power: %s - %s" % [db().powers[pw]["name"], db().powers[pw]["text"]])
	if n["type"] == "healer":
		lines.append("Heals %d Nexus health." % int(n.get("heal", run().adventure().get("healer_amount", 8))))
	if n["type"] == "upgrade":
		lines.append("Choose one of your cards to upgrade for the rest of this adventure.")
	if n["type"] == "removal":
		var k = int(n.get("removals", 1))
		lines.append("Remove up to %d card%s from your deck for free." % [k, "" if k == 1 else "s"])
	if n["type"] == "treasure" and not n.has("reward"):
		lines.append("Gold and a choice of rare or better powers.")
	if n.has("secret"):
		lines.append("A secret stop: it appeared because you met its condition.")
	var tier = run().stop_tier(n)
	if tier != "common":
		lines.append(tier_text(tier))
	if n["type"] == "trader":
		var t = run().wayfarers().trader_for(n)
		var wares = []
		for sv in t.get("services", []):
			wares.append(sv.get("label", sv.get("service", "")))
		if not wares.is_empty():
			lines.append("Sells: " + ", ".join(PackedStringArray(wares)))
	var r = n.get("reward", {})
	var bits = []
	if r.has("gold"):
		bits.append("%d gold" % int(r["gold"]))
	var step = r
	while typeof(step) == TYPE_DICTIONARY:
		if step.get("choose", "") == "item" and step.get("target", "") == "champion":
			bits.append("choose an item for a champion")
		elif step.get("choose", "") == "champion":
			bits.append("choose a support champion (their support cards come with items)" if int(step.get("support_items", 1)) > 0 else "choose a support champion")
		elif step.get("choose", "") != "":
			bits.append("choose a " + step["choose"])
		step = step.get("then")
	if not bits.is_empty():
		lines.append("Reward: " + ", ".join(PackedStringArray(bits)))
	return CardView.join_lines(lines)

# What a rare or epic stop adds, for the map hover and the trader screen.
func tier_text(tier) -> String:
	var cfg = run().wayfarers().tier_rules().get("tiers", {}).get(tier, {})
	var bits = []
	if int(cfg.get("extra_options", 0)) > 0:
		bits.append("+%d option" % int(cfg["extra_options"]))
	if int(cfg.get("bonus_gold", 0)) > 0:
		bits.append("+%d gold" % int(cfg["bonus_gold"]))
	if str(cfg.get("min_rarity", "")) != "":
		bits.append("powers and relics %s or better" % cfg["min_rarity"])
	if int(cfg.get("heal_bonus", 0)) > 0:
		bits.append("healers +%d" % int(cfg["heal_bonus"]))
	if float(cfg.get("price_mult", 1.0)) < 1.0:
		bits.append("prices -%d%%" % int(round(100 - 100 * float(cfg["price_mult"]))))
	return "%s stop: %s." % [tier.capitalize(), ", ".join(PackedStringArray(bits))]

func _on_comeback():
	run().claim_comeback()
	ui.save_run()
	ui.show_run()

func _on_node(id):
	if not run().available_nodes().has(id):
		ui.message = "You can't go there now. Pick a stop with a green border."
		show_map()
		return
	ui.message = ""
	ui.sfx("map_move")
	run().enter(id)
	ui.save_run()
	ui.show_run()

# ---------- reward choice ----------
func show_reward():
	var offer = run().state["offer"]
	var parts = _layout("Reward")
	var main = parts[0]
	var is_card = offer["kind"] in ["card", "loot"]
	var prompts = {"card": "Choose a card to add to your deck.", "power": "Choose a power for the rest of this adventure.",
		"item": "Choose an item. It stays on that card for the rest of this adventure.",
		"upgrade": "Choose a card to upgrade. The upgrade stays on it for the rest of this adventure.",
		"relic": "Choose a relic. It goes to your inventory when the adventure ends.",
		"champion": "Choose a support champion. Their card and signature cards join your deck.",
		"loot": "Boss loot! Take one legendary treasure. One copy joins your deck, and it stays in your Treasury for later runs."}
	if offer["kind"] == "item" and offer.get("target", "") == "champion":
		prompts["item"] = "Choose an item for one of your champions. It stays on that card for the rest of this adventure."
	if offer["kind"] == "champion" and not offer.get("support_items", {}).is_empty():
		prompts["champion"] = "Choose a support champion. Their card and signature cards join your deck, armed with items."
	# the choices sit on a glass panel under a section title, with the prompt over them
	var panel = PanelContainer.new()
	panel.name = "RewardPanel"
	panel.add_theme_stylebox_override("panel", UITheme.glass())
	main.add_child(panel)
	var box = VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	panel.add_child(box)
	main = box
	var kinds = {"card": "Card reward", "power": "Power reward", "item": "Item reward", "upgrade": "Upgrade", "relic": "Relic",
		"champion": "Support champion", "loot": "Boss loot"}
	box.add_child(UITheme.SectionTitle.new(kinds.get(offer["kind"], "Reward"), "%d to choose from" % offer["options"].size()))
	var head = ui._add_label(main, prompts.get(offer["kind"], "Choose a reward."), 18, ui.PROMPT_COLOR)
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var gap = Control.new()
	gap.custom_minimum_size.y = 14
	main.add_child(gap)
	if offer["kind"] == "champion":
		gap.custom_minimum_size.y = 6
	if offer["kind"] == "upgrade" and offer["options"].any(func(o): return AdventureRunScript.upgrade_versions(o).size() > 1):
		prompts["upgrade"] = "Choose a card and one of its upgraded versions. It stays on that card for the rest of this adventure."
		head.text = prompts["upgrade"]
	# The choices are drawn as large as the page allows (0.37: three support champions, or three upgrades with two
	# versions each, were taller or wider than a phone's page and took Reroll and Skip off the screen with them).
	var room = reward_room()
	var font = head.get_theme_font("font")
	if font != null and font.get_string_size(head.text, HORIZONTAL_ALIGNMENT_LEFT, -1, head.get_theme_font_size("font_size")).x > room.x:
		room.y -= 28   # the prompt takes a second line
	var fit = _fit_row(func(scale, wrap): return _build_reward_row(main, offer, scale, wrap), room, REWARD_SCALE_MIN)
	reward_scale = fit[1]
	var faces = _reward_faces
	_reveal_rewards(offer, faces)
	var gap2 = Control.new()
	gap2.custom_minimum_size.y = 24
	main.add_child(gap2)
	var skip_row = HBoxContainer.new()
	skip_row.alignment = BoxContainer.ALIGNMENT_CENTER
	skip_row.add_theme_constant_override("separation", 16)
	main.add_child(skip_row)
	var left = int(run().state.get("rerolls", 0))
	var rb = ui._add_button(skip_row, "Reroll (%d left)" % left, _on_reroll)
	rb.custom_minimum_size.x = 180
	rb.disabled = run().why_cannot_reroll() != ""
	rb.tooltip_text = "Spend a reroll for new choices. Champion levels give rerolls."
	if not rb.disabled:
		UITheme.primary(rb)
	ui._add_button(skip_row, "Skip", _on_reward.bind(-1)).custom_minimum_size.x = 160
	ui.render_count += 1

const REWARD_CARD = Vector2(204, 286)    # a card, power or relic to choose at full size
const REWARD_SCALE_MIN = 0.6
const REWARD_PAGE_REST = 272             # the reward page's height around the choices (title bar, panel, titles,
                                         # Reroll and Skip), without the screen's edge margins
var reward_scale = 1.0                   # the size the last reward's choices were drawn at (tests and tools read it)
var _reward_faces = []

# The room the reward choices have: Vector2(width, height), beside the run panel.
func reward_room() -> Vector2:
	var m = ui.edge_margins
	var page_h = ui.size.y if ui.is_inside_tree() and ui.size.y >= 600 else 800.0
	var w = ui._content_w() - UITheme.glass().get_minimum_size().x - run_panel_room()
	var h = page_h - m[1] - m[3] - REWARD_PAGE_REST - (36 if ui.message != "" else 0)
	return Vector2(max(w, 200.0), max(h, 200.0))

# The row of choices of a reward at `scale`; the cards that the reveal flips are left in _reward_faces.
func _build_reward_row(parent, offer, scale, wrap):
	var row = HFlowContainer.new() if wrap else HBoxContainer.new()
	row.name = "RewardRow"
	row.alignment = FlowContainer.ALIGNMENT_CENTER if wrap else BoxContainer.ALIGNMENT_CENTER
	var gap = 34
	if offer["kind"] == "champion":
		gap = 16
	elif offer["kind"] == "upgrade" and offer["options"].any(func(o): return AdventureRunScript.upgrade_versions(o).size() > 1):
		gap = 18
	gap = int(round(gap * lerp(0.4, 1.0, inverse_lerp(REWARD_SCALE_MIN, 1.0, scale))))
	if wrap:
		row.add_theme_constant_override("h_separation", gap)
		row.add_theme_constant_override("v_separation", 12)
	else:
		row.add_theme_constant_override("separation", gap)
	parent.add_child(row)
	var is_card = offer["kind"] in ["card", "loot"]
	var card = (REWARD_CARD * scale).round()
	var icon = int(round(72 * scale))
	var faces = []
	last_support_panels = []
	for i in range(offer["options"].size()):
		var id = offer["options"][i]
		if offer["kind"] == "upgrade":
			faces.append(_upgrade_offer(row, id, i, Callable(), (UPGRADE_CARD * scale).round(), true, icon, card))
			continue
		if offer["kind"] == "item":
			faces.append(_item_offer(row, id["item"], id["card"], _on_reward.bind(i), card, "playable", icon))
			continue
		if offer["kind"] == "champion":
			faces.append(_support_offer(row, id, int(offer.get("copies", 2)), _on_reward.bind(i), offer.get("support_items", {}).get(id, []), scale))
			continue
		var info = ui._card_info(id) if is_card else power_info(id)
		var detail = CardView.card_info(db(), id) if is_card else power_face(id)
		var b = ui._card_widget(row, info, "playable", card, false, _on_reward.bind(i), detail)
		_hover(b, detail)
		faces.append(b)
	_reward_faces = faces
	_settle_labels(row)
	return row

# The offered cards flip over the first time this offer is shown (again after a reroll, which makes a new offer).
func _reveal_rewards(offer, faces):
	var key = JSON.stringify(offer) + ":" + str(run().state.get("floor", 0)) + ":" + str(run().state.get("node", ""))
	if key == revealed_offer:
		last_reveal_plan = []
		return
	var rarities = []
	for id in offer["options"]:
		rarities.append(reward_rarity(offer["kind"], id))
	last_reveal_plan = RewardReveal.plan(rarities, ui.effects_level())
	if last_reveal_plan.is_empty() or not ui.is_inside_tree():
		revealed_offer = key
		return
	revealed_offer = key
	RewardReveal.hold(faces, last_reveal_plan)
	RewardReveal.play(faces, last_reveal_plan, ui.sfx)

# How rare an offered reward is: powers, relics and items carry a rarity; champions are legendary; a champion's
# card is epic and other cards common.
func reward_rarity(kind, id):
	match kind:
		"item", "upgrade":
			return db().items.get(id["item"], {}).get("rarity", "common")
		"champion":
			return "legendary"
		"card":
			return "epic" if db().cards.get(id, {}).get("champion", false) else ("legendary" if db().cards.get(id, {}).get("loot", false) else "common")
		"loot":
			return "legendary"
	var src = db().ability_source(id)
	return src.get("rarity", "common") if src != null else "common"

func _on_reroll():
	ui.message = "" if run().reroll() else "No rerolls left."
	ui.save_run()
	ui.show_run()

# A support champion offer: one framed panel with the champion card and every support card that joins with it,
# each shown with the items it arrives with. Hovering any card shows it large with its items; clicking any card
# or the button below picks this champion. Returns the champion card (the reward reveal flips it).
const SUPPORT_CARD = Vector2(150, 210)
const SUPPORT_SMALL = Vector2(108, 151)
var last_support_panels = []   # [{champion, cards: [shown card ids]}] of the last support screen, for tests

func _support_offer(parent, champ_id, copies, on_press, items = [], scale = 1.0):
	var c = db().champions[champ_id]
	var big = (SUPPORT_CARD * scale).round()
	var small = (SUPPORT_SMALL * scale).round()
	var panel = PanelContainer.new()
	var st = UITheme.glow_box(Color(0.03, 0.05, 0.15, 0.9), UITheme.GOLD_DIM, Color(0, 0, 0, 0.5), 1, 12, 10)
	st.content_margin_left = 12
	st.content_margin_right = 12
	st.content_margin_top = 10
	st.content_margin_bottom = 10
	panel.add_theme_stylebox_override("panel", st)
	panel.name = "SupportPanel_%d" % last_support_panels.size()
	panel.set_meta("support_champion", champ_id)
	parent.add_child(panel)
	var col = VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	panel.add_child(col)
	var title = ui._add_label(col, c["name"].to_upper(), 14)
	UITheme.heading(title, 14, UITheme.GOLD_BRIGHT, 2, 800)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.custom_minimum_size.x = small.x * 2 + 12
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var region = str(c.get("region", ""))
	if region != "":
		var r = ui._add_label(col, region, 11, UITheme.DIM)
		r.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# The champion card, with how many copies join.
	var top = VBoxContainer.new()
	top.alignment = BoxContainer.ALIGNMENT_CENTER
	top.add_theme_constant_override("separation", 2)
	col.add_child(top)
	var champ_detail = "%s\n%s\n\n%dx champion card joins your deck.\n\n%s" % [c["name"], c.get("description", ""), copies, CardView.card_info(db(), c["card"])]
	var holder = CenterContainer.new()
	top.add_child(holder)
	var face = ui._card_widget(holder, ui._card_info(c["card"]), "playable", big, false, on_press, champ_detail)
	_hover(face, champ_detail)
	var copies_label = ui._add_label(top, "x%d CHAMPION" % copies, 12)
	UITheme.heading(copies_label, 12, UITheme.GOLD, 2, 700)
	copies_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# The support cards, each with its items.
	var shown = []
	var row = HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	col.add_child(row)
	for id in c.get("support_cards", []):
		if not db().cards.has(id):
			continue
		var with = []
		for pair in items:
			if pair[0] == id and db().items.has(pair[1]):
				with.append(pair[1])
		var card_id = id
		for it in with:
			var armed = db().with_item(card_id, it)
			if armed != "":
				card_id = armed
		shown.append(card_id)
		var cell = VBoxContainer.new()
		cell.add_theme_constant_override("separation", 3)
		row.add_child(cell)
		var lines = []
		for it in with:
			lines.append("Item: %s - %s" % [db().items[it]["name"], db().items[it]["text"]])
		var detail = "%s\n%s\n\n%s" % [db().cards[id]["name"], CardView.join_lines(lines) if not lines.is_empty() else "No item.", CardView.card_info(db(), card_id)]
		var w = ui._card_widget(cell, ui._card_info(card_id), "playable", small, false, on_press, detail)
		_hover(w, detail)
		for it in with:
			var line = HBoxContainer.new()
			line.add_theme_constant_override("separation", 4)
			line.custom_minimum_size.x = small.x
			cell.add_child(line)
			item_icon(line, it, 20)
			var name = ui._add_label(line, db().items[it]["name"], 11)
			name.add_theme_color_override("font_color", RARITY_COLORS.get(db().items[it].get("rarity", "common"), UITheme.TEXT))
			name.custom_minimum_size.x = small.x - 24
			name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var pick = ui._add_button(col, "Choose", on_press)
	UITheme.primary(pick)
	pick.custom_minimum_size = Vector2(0, 34)
	last_support_panels.append({"champion": champ_id, "cards": shown})
	return face

# ---------- draft ----------
func show_draft():
	var d = run().state["draft"]
	var parts = _layout("Draft")
	var main = parts[0]
	var head = ui._add_label(main, "Pick a card for your deck.  %d pick%s left." % [int(d["left"]), "" if int(d["left"]) == 1 else "s"], 18, ui.PROMPT_COLOR)
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var gap = Control.new()
	gap.custom_minimum_size.y = 30
	main.add_child(gap)
	var row = HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 34)
	main.add_child(row)
	var hint = run().draft_suggest()
	for i in range(d["options"].size()):
		var id = d["options"][i]
		var detail = CardView.card_info(db(), id)
		var holder = VBoxContainer.new()
		holder.add_theme_constant_override("separation", 6)
		row.add_child(holder)
		var b = ui._card_widget(holder, ui._card_info(id), "playable", Vector2(204, 286), false, _on_draft.bind(i), detail)
		_hover(b, detail)
		var note = ui._add_label(holder, "SUGGESTED" if i == hint else " ", 11)
		UITheme.heading(note, 11, UITheme.GOLD_DIM, 2, 700)
		note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var foot = HBoxContainer.new()
	foot.alignment = BoxContainer.ALIGNMENT_CENTER
	main.add_child(foot)
	var rr = ui._add_button(foot, "Reroll the offer (%d left)" % int(run().state.get("rerolls", 0)), _on_draft_reroll)
	rr.disabled = int(run().state.get("rerolls", 0)) <= 0
	ui.render_count += 1

func _on_draft_reroll():
	if run().draft_reroll():
		ui.sfx("draw")
		ui.save_run()
	ui.show_run()

func _on_draft(i):
	ui.sfx("draw")
	run().draft_pick(i)
	ui.save_run()
	ui.show_run()

# ---------- defeat with a revive left ----------
func show_defeated():
	var parts = _layout("Defeated")
	var main = parts[0]
	var n = run().current_node()
	var left = int(run().state.get("revives", 0))
	var text = "Your Nexus fell. Spend a revive to fight this battle again from the start (your Nexus health is as it was before the battle), or end the adventure."
	var cps = run().checkpoints_left()
	if run().state.has("world"):
		text = "Your Nexus fell. Spend a revive to fight this battle again, go back to the checkpoint at the start of this chapter (with the deck, Nexus and gold you had then), or end the world adventure. Chapter rewards you banked are kept either way."
	var box = _scene(main, n.get("name", "Battle"), text, "champion", "defeat")
	var rb = ui._add_button(box, "Revive and retry (%d left)" % left, _on_revive)
	rb.custom_minimum_size = Vector2(300, 46)
	rb.disabled = left <= 0
	if left > 0:
		UITheme.primary(rb)
	if run().state.has("world"):
		var cb = ui._add_button(box, "Back to the chapter checkpoint (%d left)" % cps, _on_checkpoint)
		cb.name = "CheckpointButton"
		cb.custom_minimum_size = Vector2(300, 46)
		cb.disabled = not run().can_restore_checkpoint()
		if left <= 0 and not cb.disabled:
			UITheme.primary(cb)
	ui._add_button(box, "End the adventure", _on_give_up).custom_minimum_size = Vector2(300, 40)
	ui.render_count += 1

func _on_revive():
	run().use_revive()
	ui.save_run()
	ui.show_run()

func _on_checkpoint():
	run().restore_checkpoint()
	ui.save_run()
	ui.show_run()

# ---------- world adventures ----------
# Between chapters: what the chapter banked, what the run has banked so far, and the way on to the next chapter.
func show_chapter():
	var w = run().state["world"]
	var parts = _layout("Chapter complete")
	var main = parts[0]
	var done = int(w["chapter"]) + 1
	var total = w["chapters"].size()
	var next_id = w["chapters"][done] if done < total else ""
	var next_name = db().adventures.get(next_id, {}).get("name", next_id)
	var lines = ["Chapter %d of %d is done. Your deck, powers, gold and support champions carry on." % [done, total]]
	var got = w.get("last_reward", {})
	if not got.is_empty():
		lines.append("Banked for this chapter: " + _bundle_text(got) + ".")
	lines.append("Banked so far: " + (_bundle_text(w.get("earned", {})) if not w.get("earned", {}).is_empty() else "nothing yet") + ". You keep it even if a later chapter falls.")
	lines.append("Next: Chapter %d, %s. Your Nexus heals %d on the way. Checkpoints left: %d." % [done + 1, next_name, int(w.get("heal", 10)), int(w.get("checkpoints", 0))])
	if not w.get("win", {}).is_empty():
		lines.append("Finish every chapter for: " + _bundle_text(w["win"]) + ".")
	var box = _scene(main, w.get("name", "World adventure"), "\n".join(PackedStringArray(lines)), "landmark")
	var b = ui._add_button(box, "Begin chapter %d" % (done + 1), _on_next_chapter)
	b.name = "NextChapter"
	UITheme.primary(b).custom_minimum_size = Vector2(300, 46)
	ui.render_count += 1

func _bundle_text(bundle):
	var parts = []
	for k in bundle:
		if k == "relics":
			parts.append("%d relic%s" % [bundle[k].size(), "" if bundle[k].size() == 1 else "s"])
		else:
			parts.append("%d %s" % [int(bundle[k]), str(k).replace("_", " ")])
	return ", ".join(PackedStringArray(parts))

func _on_next_chapter():
	ui.sfx("reward")
	run().next_chapter()
	ui.save_run()
	ui.show_run()

func _on_give_up():
	run().give_up()
	ui.save_run()
	ui.show_run()

# An item offer: the card as it would look with the item, with the item's name and text above it.
func _item_offer(parent, item_id, card_id, on_press, card_size, mark = "playable", icon_side = 72):
	var it = db().items[item_id]
	var col = VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	parent.add_child(col)
	item_icon(col, item_id, icon_side)
	var title = ui._add_label(col, it["name"].to_upper(), 14)
	UITheme.heading(title, 14, RARITY_COLORS.get(it.get("rarity", "common"), UITheme.TEXT), 2, 800)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var sub = ui._add_label(col, it["text"], 12, UITheme.DIM)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.custom_minimum_size.x = max(card_size.x, 110.0)   # a small card keeps readable lines of text above it
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var preview = db().with_item(card_id, item_id)
	var shown = preview if preview != "" else card_id
	var detail = "%s (%s item)\n%s\n\nOn:\n%s" % [it["name"], it.get("rarity", "common"), it["text"], CardView.card_info(db(), shown)]
	var b = ui._card_widget(col, ui._card_info(shown), mark, card_size, false, on_press, detail)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER   # the card keeps its shape when the text above it is wider
	_hover(b, detail)
	return b

# The item's picture (art/items/<id>), centred, when there is one. Returns the TextureRect or null.
func item_icon(parent, item_id, side) -> Variant:
	var tex = ui.CardWidget.texture(ArtFolder.find("items", item_id))
	if tex == null:
		return null
	var icon = TextureRect.new()
	icon.name = "ItemIcon"
	icon.texture = tex
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.custom_minimum_size = Vector2(side, side)
	icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	parent.add_child(icon)
	return icon

func power_info(id):
	var p = db().ability_source(id)
	return {"id": id, "name": p["name"], "kind": "champion" if p.get("rarity", "") in ["epic", "legendary"] else "spell",
		"type": "power", "text": p["text"], "subtitle": p.get("rarity", "common").capitalize() + (" relic" if db().relics.has(id) else (" %s power" % db().champions[p["champion"]]["name"].get_slice(",", 0) if p.has("champion") and db().champions.has(p["champion"]) and p.get("kind", "") != "star_power" else " power")),
		"art_file": ArtFolder.find("relics" if db().relics.has(id) else "powers", id)}

func power_face(id):
	var p = db().ability_source(id)
	var sets = RelicSets.describe(db(), id) if db().relics.has(RelicSets.RelicRanks.base_of(id)) else ""
	return "%s\n%s power\n\n%s%s" % [p["name"], p.get("rarity", "common").capitalize(), p["text"], ("\n\n" + sets) if sets != "" else ""]

func _on_reward(i):
	if i >= 0:
		ui.sfx("reward")
	run().choose_reward(i)
	ui.save_run()
	ui.show_run()

# An upgrade offer: one framed group per card with each upgraded version side by side; clicking a version takes it.
# Returns the first version's card (the reward reveal flips it).
const UPGRADE_CARD = Vector2(150, 210)
func _upgrade_offer(parent, option, i, on_pick = Callable(), card_size = UPGRADE_CARD, can = true, icon_side = 72, single_size = REWARD_CARD):
	var versions = AdventureRunScript.upgrade_versions(option)
	if versions.size() <= 1:
		var press = on_pick.bind(0) if on_pick.is_valid() else _on_reward.bind(i)
		return _item_offer(parent, versions[0], option["card"], press, card_size if on_pick.is_valid() else single_size, "playable" if can else "none", icon_side)
	var panel = PanelContainer.new()
	panel.name = "UpgradeChoice"
	panel.add_theme_stylebox_override("panel", UITheme.glass())
	parent.add_child(panel)
	var col = VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	panel.add_child(col)
	var title = ui._add_label(col, db().cards.get(option["card"], {}).get("name", "Card").to_upper(), 14)
	UITheme.heading(title, 14, UITheme.GOLD_BRIGHT, 2, 800)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.custom_minimum_size.x = card_size.x * 2   # a long card name wraps between words, not wider than its versions
	title.autowrap_mode = TextServer.AUTOWRAP_WORD
	var sub = ui._add_label(col, "Choose one version", 12, UITheme.DIM)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var row = HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	col.add_child(row)
	var first = null
	for v in range(versions.size()):
		var press = on_pick.bind(v) if on_pick.is_valid() else _on_upgrade.bind(i, v)
		var b = _item_offer(row, versions[v], option["card"], press, card_size, "playable" if can else "none", icon_side)
		b.name = "Version%d" % v
		if not can:
			b.dim = true
		if first == null:
			first = b
	return first

func _on_upgrade(i, v):
	ui.sfx("reward")
	run().choose_upgrade(i, v)
	ui.save_run()
	ui.show_run()

# ---------- shop ----------
func show_shop():
	var offer = run().state["offer"]
	var parts = _layout("Shop")
	var main = parts[0]
	ui._add_label(main, "Buy cards, powers and items with gold. You may also remove one card from your deck.", 16, ui.PROMPT_COLOR)
	# Everything for sale and the removal list scroll together; Leave shop sits in the page's footer, outside every
	# scroll list, so it is always on screen. (0.35: every card bought added a removal chip, and a big deck's list pushed the
	# Leave button off the bottom of the screen.)
	var shelf_scroll = ScrollContainer.new()
	shelf_scroll.name = "ShopScroll"
	shelf_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	shelf_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	main.add_child(shelf_scroll)
	var leave_row = HBoxContainer.new()
	leave_row.name = "ShopLeaveRow"
	leave_row.alignment = BoxContainer.ALIGNMENT_END
	page_footer().add_child(leave_row)
	var leave = UITheme.primary(ui._add_button(leave_row, "Leave shop", _on_leave))
	leave.name = "LeaveShop"
	leave.custom_minimum_size.x = 180
	main = VBoxContainer.new()
	main.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main.add_theme_constant_override("separation", 10)
	shelf_scroll.add_child(main)
	# the wares sit on a glass counter under a "For sale" title
	var counter = PanelContainer.new()
	counter.name = "ShopCounter"
	counter.add_theme_stylebox_override("panel", UITheme.glass())
	main.add_child(counter)
	var ware_box = VBoxContainer.new()
	ware_box.add_theme_constant_override("separation", 8)
	counter.add_child(ware_box)
	ware_box.add_child(UITheme.SectionTitle.new("For sale", str(offer["items"].filter(func(x): return not x["sold"]).size())))
	# Everything for sale fits on one page (Thomas, 0.35: eight wares ran off the right edge of his phone and took
	# Leave shop with them). The wares are made as large as the room allows; when that would leave them small, the
	# run panel gives its width to the shelf (the title bar keeps the run's numbers, the removal list names the deck).
	var side_panel = parts[1].get_parent()
	var bar = shelf_scroll.get_v_scroll_bar().get_combined_minimum_size().x
	var fit = _fit_wares(ware_box, offer, ware_room(true, bar))
	if fit[1] < WARE_PANEL_SCALE and not run().state.has("guided"):   # the guided adventure's coach lives in that panel
		_drop_wares(fit[0])
		side_panel.visible = false
		fit = _fit_wares(ware_box, offer, ware_room(false, bar))
	ware_scale = fit[1]
	var removed = offer["removed"]
	main.add_child(UITheme.SectionTitle.new("Card removal: already used here" if removed else
		"Remove a card for %d gold" % offer["removal_price"]))
	if not removed:
		var flow = HFlowContainer.new()
		flow.name = "RemovalList"
		main.add_child(flow)
		var shown = {}
		var deck = run().state["deck"]
		for i in range(deck.size()):
			if shown.has(deck[i]):
				continue
			shown[deck[i]] = true
			var b = ui._add_button(flow, "%s  x%d" % [db().cards[deck[i]]["name"], deck.count(deck[i])], _on_remove.bind(i))
			UITheme.chip(b, false)
			b.disabled = run().why_cannot_remove(i) != ""
			# the card itself pops up beside the chip, as for the wares (the Details panel may be put away)
			b.mouse_entered.connect(ui._show_inspect.bind(CardView.card_info(db(), deck[i]), b, ui._card_info(deck[i])))
			b.mouse_exited.connect(ui._hide_inspect)
	ui.render_count += 1

const WARE_CARD = Vector2(150, 210)      # a card or power for sale at full size
const WARE_VERSION = Vector2(120, 168)   # each card of an upgrade offer
const WARE_SCALE_MIN = 0.55
const WARE_PANEL_SCALE = 0.85            # wares smaller than this: the run panel makes room for them
const WARE_PAGE_REST = 305               # the shop page's height around the wares (title bar, titles, one row of
                                         # removal chips, Leave shop), without the screen's edge margins
var ware_scale = 1.0                     # the size the shop's wares were last drawn at (tests and tools read it)

# The room the wares have: Vector2(width, height) of the shelf, with or without the run panel beside it.
# `bar` is the width of the shelf's scroll bar, which shows (and takes that much) once the removal list is long.
func ware_room(with_panel, bar = 0.0) -> Vector2:
	var m = ui.edge_margins
	var page_h = ui.size.y if ui.is_inside_tree() and ui.size.y >= 600 else 800.0
	var w = ui._content_w() - UITheme.glass().get_minimum_size().x - (run_panel_room() if with_panel else 0.0) - bar
	var h = page_h - m[1] - m[3] - WARE_PAGE_REST - (26 if ui.message != "" else 0)
	return Vector2(max(w, 200.0), max(h, 200.0))

func _drop_wares(row):
	if row != null and is_instance_valid(row):
		if row.get_parent() != null:
			row.get_parent().remove_child(row)
		row.queue_free()

# Builds the wares at the largest size (1 down to WARE_SCALE_MIN) at which one row fits `room`; if even the smallest
# is too wide, the row wraps. Returns [the row, the scale]. The row's own minimum size is the measure, so the fit
# follows whatever is for sale (cards, powers, items, upgrades with one or two versions).
func _fit_wares(parent, offer, room) -> Array:
	return _fit_row(func(scale, wrap): return _build_wares(parent, offer, scale, wrap), room, WARE_SCALE_MIN)

# The same for any row of choices: `build` is func(scale, wrap) -> the row it added (measured by its minimum size).
func _fit_row(build: Callable, room, least_scale) -> Array:
	var row = build.call(1.0, false)
	var full = row.get_combined_minimum_size()
	if full.x <= room.x and full.y <= room.y:
		return [row, 1.0]
	_drop_wares(row)
	row = build.call(least_scale, false)
	var least = row.get_combined_minimum_size()
	if least.x > room.x:
		_drop_wares(row)
		return [build.call(least_scale, true), least_scale]
	# the size grows about evenly between the two measured scales: take the scale that just fits, then check it
	var s = 1.0
	for axis in [0, 1]:
		var per = (full[axis] - least[axis]) / (1.0 - least_scale)
		if full[axis] > room[axis] and per > 0.0:
			s = min(s, least_scale + (room[axis] - least[axis]) / per)
	s = clamp(snappedf(s - 0.005, 0.01), least_scale, 1.0)
	while s > least_scale:
		_drop_wares(row)
		row = build.call(s, false)
		var need = row.get_combined_minimum_size()
		if need.x <= room.x and need.y <= room.y + 1.0:
			return [row, s]
		s = max(least_scale, s - 0.04)
	_drop_wares(row)
	return [build.call(least_scale, false), least_scale]

func _build_wares(parent, offer, scale, wrap):
	var row = HFlowContainer.new() if wrap else HBoxContainer.new()
	row.name = "Wares"
	row.alignment = FlowContainer.ALIGNMENT_CENTER if wrap else BoxContainer.ALIGNMENT_CENTER
	var gap = int(round(lerp(8.0, 22.0, inverse_lerp(WARE_SCALE_MIN, 1.0, scale))))
	if wrap:
		row.add_theme_constant_override("h_separation", gap)
		row.add_theme_constant_override("v_separation", 12)
	else:
		row.add_theme_constant_override("separation", gap)
	parent.add_child(row)
	var card = (WARE_CARD * scale).round()
	var version = (WARE_VERSION * scale).round()
	var icon = int(round(72 * scale))
	var short_price = scale < 0.9   # a narrow ware shows the coin and the number only
	for i in range(offer["items"].size()):
		var item = offer["items"][i]
		var why = run().why_cannot_buy(i)
		var price = "SOLD" if item["sold"] else (str(int(item["price"])) if short_price else "%d gold" % item["price"])
		var is_card = item["kind"] == "card"
		var col = VBoxContainer.new()
		col.name = "Ware%d" % i
		row.add_child(col)
		var b
		if item["kind"] == "upgrade":
			b = _upgrade_offer(col, item, i, _on_buy_version.bind(i), version, why == "", icon)
		elif item["kind"] == "item":
			b = _item_offer(col, item["id"], item["card"], _on_buy.bind(i), card, "playable" if why == "" else "none", icon)
		else:
			# Same header height as an item offer, so every card in the row lines up.
			var head = ui._add_label(col, ("CARD" if is_card else "POWER"), 14)
			UITheme.heading(head, 14, UITheme.FAINT, 2, 800)
			head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			if scale >= 0.9:
				ui._add_label(col, " ", 12)
			var info = ui._card_info(item["id"]) if is_card else power_info(item["id"])
			var detail = CardView.card_info(db(), item["id"]) if is_card else power_face(item["id"])
			b = ui._card_widget(col, info, "playable" if why == "" else "none", card, false, _on_buy.bind(i), detail)
			_hover(b, detail)
		col.add_child(_price_chip(price.to_upper(), why == "", item["sold"]))
		if why != "":
			b.dim = true
	_settle_labels(row)
	return row

# A wrapping label only knows its height once it has a width, and before the first layout it has none (it would
# report one word per line). Gives every wrapping label under `node` the width its column will have, so the row's
# minimum size can be measured at once. Returns the width of `node` with those labels left out.
func _settle_labels(node) -> float:
	var own = node.custom_minimum_size.x
	if node is Label and node.autowrap_mode != TextServer.AUTOWRAP_OFF:
		return own
	if not (node is Container):
		if node is Label:
			node.update_minimum_size()   # turning wrapping off (UITheme.heading) leaves the old size cached
		return max(own, node.get_combined_minimum_size().x)
	var widest = 0.0
	var total = 0.0
	var count = 0
	for c in node.get_children():
		if not (c is Control) or not c.visible:
			continue
		var w = _settle_labels(c)
		widest = max(widest, w)
		total += w
		count += 1
	var inner = widest
	if node is HBoxContainer:
		inner = total + node.get_theme_constant("separation") * max(0, count - 1)
	for c in node.get_children():
		if c is Label and c.autowrap_mode != TextServer.AUTOWRAP_OFF:
			c.size.x = max(c.custom_minimum_size.x, inner, 40.0)
			c.update_minimum_size()
	if node is PanelContainer:
		inner += node.get_theme_stylebox("panel").get_minimum_size().x
	return max(own, inner)

# A price under a ware: a gold coin and the price in a dark capsule (faint when it cannot be bought, SOLD when gone).
func _price_chip(text, can_buy, sold):
	var holder = CenterContainer.new()
	var chip = PanelContainer.new()
	chip.name = "Price"
	var st = UITheme.box(Color(0.03, 0.04, 0.12, 0.92), Color(UITheme.GOLD, 0.75 if can_buy else 0.25), 1, 13)
	st.content_margin_left = 10
	st.content_margin_right = 12
	st.content_margin_top = 2
	st.content_margin_bottom = 2
	chip.add_theme_stylebox_override("panel", st)
	holder.add_child(chip)
	var row = HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	chip.add_child(row)
	if not sold:
		var coin = Coin.new()
		coin.custom_minimum_size = Vector2(16, 16)
		coin.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(coin)
	var l = ui._add_label(row, text, 14)
	UITheme.heading(l, 14, UITheme.GOLD_BRIGHT if can_buy else UITheme.FAINT, 2, 800)
	return holder

class Coin extends Control:
	func _draw():
		var c = size / 2
		var r = min(size.x, size.y) / 2 - 1
		draw_circle(c, r, Color("#8a6420"))
		draw_circle(c, r * 0.8, Color("#e2b85a"))
		draw_arc(c, r * 0.55, 0, TAU, 16, Color("#8a6420"), 1.2, true)

func _on_buy(i):
	var why = run().why_cannot_buy(i)
	ui.message = why
	if why == "":
		run().buy(i)
		ui.sfx("buy")
		ui.save_run()
	show_shop()

# Buys an upgrade ware's version v (Callable.bind puts the bound shop index last).
func _on_buy_version(v, i):
	var why = run().why_cannot_buy(i)
	ui.message = why
	if why == "":
		run().buy(i, v)
		ui.sfx("buy")
		ui.save_run()
	show_shop()

func _on_remove(i):
	var why = run().why_cannot_remove(i)
	ui.message = why
	if why == "":
		run().remove_card(i)
		ui.sfx("buy")
		ui.save_run()
	show_shop()

func _on_leave():
	ui.message = ""
	run().leave()
	ui.save_run()
	ui.show_run()

# ---------- healer ----------
func show_healer():
	var parts = _layout("Healer")
	var main = parts[0]
	var amount = run().heal_amount()
	var box = _scene(main, run().current_node().get("name", "Healer"), "Rest here to restore up to %d Nexus health." % amount, "equipment", scene_id(run().current_node()))
	UITheme.primary(ui._add_button(box, "Rest (heal %d)" % amount, _on_heal)).custom_minimum_size = Vector2(260, 46)
	ui.render_count += 1

# ---------- card removal ----------
func show_removal():
	var parts = _layout("Card removal")
	var main = parts[0]
	var offer = run().state["offer"]
	var left = int(offer.get("left", 0))
	var head = ui._add_label(main, "Remove up to %d more card%s from your deck. Click a card to remove it." % [left, "" if left == 1 else "s"], 16, ui.PROMPT_COLOR)
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var panel = PanelContainer.new()
	panel.name = "RemovalPanel"
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", UITheme.glass())
	main.add_child(panel)
	var inner = VBoxContainer.new()
	inner.add_theme_constant_override("separation", 6)
	panel.add_child(inner)
	var deck = run().state["deck"]
	inner.add_child(UITheme.SectionTitle.new("Your deck", "%d cards" % deck.size()))
	var scroll = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	inner.add_child(scroll)
	var flow = HFlowContainer.new()
	flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	flow.add_theme_constant_override("h_separation", 12)
	flow.add_theme_constant_override("v_separation", 12)
	scroll.add_child(flow)
	var shown = {}
	for i in range(deck.size()):
		if shown.has(deck[i]):
			continue
		shown[deck[i]] = true
		var info = ui._card_info(deck[i])
		var copies = deck.count(deck[i])
		if copies > 1:
			info["status"] = ["x%d in deck" % copies]
		var why = run().why_cannot_purge(i)
		var b = ui._card_widget(flow, info, "none" if why != "" else "playable", Vector2(120, 168), true, _on_purge.bind(i),
			CardView.card_info(db(), deck[i]) + ("" if why == "" else "\n\n" + why))
		b.dim = why != ""
	var leave_row = HBoxContainer.new()
	leave_row.alignment = BoxContainer.ALIGNMENT_END
	main.add_child(leave_row)
	UITheme.primary(ui._add_button(leave_row, "Done" if int(offer.get("removed", 0)) > 0 else "Keep my deck", _on_leave)).custom_minimum_size.x = 180
	ui.render_count += 1

func _on_purge(i):
	var why = run().why_cannot_purge(i)
	ui.message = why
	if why == "":
		run().purge_card(i)
		ui.sfx("death")
		ui.save_run()
	ui.show_run()

# The painted scene picture for a stop (art/scenes/<id>.jpg): an event's "art", else the stop's own "art", else one
# picture per stop type ("healer", "event"). A pack names its own scenes "<pack>:<id>".
static func scene_id(n) -> String:
	if typeof(n) != TYPE_DICTIONARY:
		return ""
	var ev = n.get("event", {})
	if typeof(ev) == TYPE_DICTIONARY and str(ev.get("art", "")) != "":
		return str(ev["art"])
	if str(n.get("art", "")) != "":
		return str(n["art"])
	return str(n.get("type", ""))

# The picture file for a scene id, falling back to the stop type's picture ("event" for an unknown event), or "".
static func scene_file(id, fallback = "") -> String:
	var hit = ArtFolder.find("scenes", id) if str(id) != "" else ""
	if hit == "" and fallback != "":
		hit = ArtFolder.find("scenes", fallback)
	return hit

# A painted scene with a title and text; returns the column to put choices in.
func _scene(main, title, text, kind, scene = ""):
	var panel = PanelContainer.new()
	panel.name = "ScenePanel"
	panel.add_theme_stylebox_override("panel", UITheme.glass())
	main.add_child(panel)
	var row = HBoxContainer.new()
	row.add_theme_constant_override("separation", 24)
	panel.add_child(row)
	var art = ui.CardWidget.new()
	art.name = "SceneArt"
	art.custom_minimum_size = Vector2(450, 300)
	art.size = art.custom_minimum_size
	var picture = scene_file(scene, {"landmark": "event", "equipment": "healer", "champion": "defeat"}.get(kind, ""))
	art.setup({"art_only": true, "id": title, "kind": kind, "art_file": picture})
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(art)
	var col = VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 10)
	row.add_child(col)
	UITheme.heading(ui._add_label(col, title.to_upper(), 26), 26, UITheme.GOLD, 4, 700)
	var t = ui._add_label(col, text, 16)
	t.custom_minimum_size.x = 300
	var gap = Control.new()
	gap.custom_minimum_size.y = 10
	col.add_child(gap)
	return col

func _on_heal():
	ui.sfx("heal")
	run().use_healer()
	ui.save_run()
	ui.show_run()

# ---------- event ----------
func show_event():
	var parts = _layout("Event")
	var main = parts[0]
	var n = run().current_node()
	var box = _scene(main, n.get("name", "Event"), n["event"].get("text", ""), "landmark", scene_id(n))
	var options = run().event_options()
	for i in range(options.size()):
		var why = run().why_cannot_pick(i)
		var b = ui._add_button(box, options[i]["label"] + ("" if why == "" else "   (" + why + ")"), _on_pick.bind(i))
		b.custom_minimum_size = Vector2(0, 46)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.disabled = why != ""
		# Chance outcomes show their odds under the option (src/adventure/wayfarers.gd).
		var chances = Wayfarers.odds(options[i])
		if not chances.is_empty():
			var odds = ui._add_label(box, "      " + "   ".join(PackedStringArray(chances)), 12, UITheme.DIM)
			odds.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	ui.render_count += 1

# ---------- trader ----------
# A trader's services: each button pays and uses one; deck services pick a card first, trade_power a power.
var trader_pick = -1   # the service waiting for a card or power choice (-1 = none)

func show_trader():
	var offer = run().state["offer"]
	var parts = _layout("Trader")
	var main = parts[0]
	var n = run().current_node()
	var text = str(offer.get("text", ""))
	var tier = run().stop_tier(n)
	if tier != "common":
		text += "\n\n" + tier_text(tier)
	var art = str(offer.get("art", ""))
	var box = _scene(main, str(offer.get("name", n.get("name", "Trader"))), text, "equipment", art if art != "" else scene_id(n))
	var list = run().wayfarers().services()
	for i in range(list.size()):
		var sv = list[i]
		var why = run().wayfarers().why_cannot_use(i, 0 if run().wayfarers().needs_card(sv) else -1,
			run().state["powers"][0] if run().wayfarers().needs_power(sv) and not run().state["powers"].is_empty() else "")
		if run().wayfarers().needs_card(sv) or run().wayfarers().needs_power(sv):
			why = why if why in ["Sold out.", "Not enough gold.", "That would destroy your Nexus."] else ""
		var label = str(sv.get("label", sv["service"]))
		if sv["service"] == "burden_ware":
			label = "%s: %s" % [label, db().cards[sv["card"]]["name"]]
		var price = _cost_text(sv["cost"])
		var b = ui._add_button(box, "%s  -  %s%s" % [label, price, "" if why == "" else "   (" + why + ")"], _on_service.bind(i))
		b.custom_minimum_size = Vector2(0, 42)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.disabled = why != ""
		if sv["service"] == "burden_ware":
			_hover(b, CardView.card_info(db(), sv["card"]))
	if trader_pick >= 0 and trader_pick < list.size():
		_trader_choice(main, list[trader_pick])
	var leave_row = HBoxContainer.new()
	leave_row.alignment = BoxContainer.ALIGNMENT_END
	main.add_child(leave_row)
	UITheme.primary(ui._add_button(leave_row, "Leave", _on_trader_leave)).custom_minimum_size.x = 180
	ui.render_count += 1

static func _cost_text(cost) -> String:
	var bits = []
	if int(cost.get("gold", 0)) > 0:
		bits.append("%d gold" % int(cost["gold"]))
	if int(cost.get("nexus", 0)) > 0:
		bits.append("%d Nexus health" % int(cost["nexus"]))
	return "free" if bits.is_empty() else " and ".join(PackedStringArray(bits))

# The card or power picker for the service in trader_pick.
func _trader_choice(main, sv):
	var panel = PanelContainer.new()
	panel.name = "TraderPick"
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", UITheme.glass())
	main.add_child(panel)
	var inner = VBoxContainer.new()
	panel.add_child(inner)
	var scroll = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var flow = HFlowContainer.new()
	flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	flow.add_theme_constant_override("h_separation", 10)
	flow.add_theme_constant_override("v_separation", 10)
	scroll.add_child(flow)
	var w = run().wayfarers()
	if w.needs_power(sv):
		inner.add_child(UITheme.SectionTitle.new("Choose a power to trade", "%d powers" % run().state["powers"].size()))
		inner.add_child(scroll)
		for pw in run().state["powers"]:
			var why = w.why_cannot_use(trader_pick, -1, pw)
			var b = ui._add_button(flow, db().powers[pw]["name"], _on_trade_power.bind(pw))
			b.disabled = why != ""
			_hover(b, db().powers[pw].get("text", "") + ("" if why == "" else "\n\n" + why))
		return
	var deck = run().state["deck"]
	inner.add_child(UITheme.SectionTitle.new("Choose a card: " + str(sv.get("label", "")), "%d cards" % deck.size()))
	inner.add_child(scroll)
	var shown = {}
	for i in range(deck.size()):
		if shown.has(deck[i]):
			continue
		shown[deck[i]] = true
		var info = ui._card_info(deck[i])
		var copies = deck.count(deck[i])
		var status = ["x%d in deck" % copies] if copies > 1 else []
		if sv["service"] == "sell_card":
			status.append("sells for %d" % w.sell_value(sv, i))
		info["status"] = status
		var why = w.why_cannot_use(trader_pick, i)
		var b = ui._card_widget(flow, info, "none" if why != "" else "playable", Vector2(110, 154), true, _on_trade_card.bind(i),
			CardView.card_info(db(), deck[i]) + ("" if why == "" else "\n\n" + why))
		b.dim = why != ""

func _on_service(i):
	var sv = run().wayfarers().services()[i]
	if run().wayfarers().needs_card(sv) or run().wayfarers().needs_power(sv):
		trader_pick = -1 if trader_pick == i else i
		show_trader()
		return
	_use_service(i)

func _use_service(i, deck_index = -1, power_id = ""):
	var why = run().wayfarers().why_cannot_use(i, deck_index, power_id)
	ui.message = why
	trader_pick = -1
	if why == "":
		run().wayfarers().use(i, deck_index, power_id)
		ui.sfx("buy")
		ui.save_run()
	ui.show_run()

func _on_trade_card(deck_index):
	_use_service(trader_pick, deck_index)

func _on_trade_power(pw):
	_use_service(trader_pick, -1, pw)

func _on_trader_leave():
	trader_pick = -1
	_on_leave()

func _on_pick(i):
	run().pick_event(i)
	ui.save_run()
	ui.show_run()

# ---------- end of run ----------
func show_end():
	var won = run().state["status"] == "won"
	var parts = _layout("Victory!" if won else "Defeat")
	var main = parts[0]
	var st = run().state["stats"]
	var result = run().state.get("result", {})
	var champ = run().state.get("champion_id", "")
	var has_champ = champ != "" and db().champions.has(champ)
	var scroll = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	main.add_child(scroll)
	var body = VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 12)
	scroll.add_child(body)
	# the hero: your champion's card and painting, the verdict and the XP bar filling up through any level-ups
	var hero_panel = PanelContainer.new()
	hero_panel.name = "ResultsHero"
	hero_panel.add_theme_stylebox_override("panel", UITheme.glass(won))
	body.add_child(hero_panel)
	if has_champ:
		var banner = ArtBanner.new()
		banner.name = "HeroBanner"
		if won:
			banner.tint = Color(0.10, 0.08, 0.06)   # the warm glass of a won run
		hero_panel.add_child(banner.setup(db().art_file(db().champions[champ]["card"])))
	var hero = HBoxContainer.new()
	hero.add_theme_constant_override("separation", 22)
	hero_panel.add_child(hero)
	if has_champ:
		var holder = Control.new()
		holder.custom_minimum_size = Vector2(164, 230)
		hero.add_child(holder)
		ui._card_widget(holder, ui._card_info(db().champions[champ]["card"]), "none", Vector2(160, 225), false, func(): pass, "")
	var info = VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 8)
	hero.add_child(info)
	UITheme.caption(ui._add_label(info, run().adventure()["name"].to_upper(), 13))
	UITheme.heading(ui._add_label(info, "VICTORY" if won else "DEFEAT", 40), 40, UITheme.GOLD_BRIGHT if won else Color("#e07a7a"), 8, 800)
	ui._add_label(info, "You completed the adventure!" if won else "Your adventure has ended.", 16, ui.PROMPT_COLOR)
	if has_champ and not result.is_empty():
		var xp = xp_bar_plan(int(result.get("xp", 0)), result.get("levels", []), ui.progression.level(champ), ui.progression.xp_progress(champ))
		var lrow = HBoxContainer.new()
		lrow.add_theme_constant_override("separation", 14)
		info.add_child(lrow)
		UITheme.heading(ui._add_label(lrow, "%s  -  LEVEL %d" % [db().champions[champ]["name"].to_upper(), xp["level"]], 20), 20, Color.WHITE, 2, 800)
		var gained = ui._add_label(lrow, "+%d XP" % int(result.get("xp", 0)), 16, UITheme.GOLD_BRIGHT)
		gained.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var bar = ProgressBar.new()
		bar.name = "XpBar"
		bar.max_value = 1000
		bar.step = 0.1
		bar.value = xp["from"] * 1000
		bar.show_percentage = false
		bar.custom_minimum_size = Vector2(0, 12)
		info.add_child(bar)
		if bar.is_inside_tree() and ui.effects_level() != "off":
			var tw = bar.create_tween()
			tw.tween_interval(0.35)
			tw.tween_property(bar, "value", xp["to"] * 1000, 1.1).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		else:
			bar.value = xp["to"] * 1000
		ui._add_label(info, xp["caption"], 12, UITheme.DIM)
		if not result.get("levels", []).is_empty():
			var chips = HFlowContainer.new()
			chips.name = "LevelRewards"
			chips.add_theme_constant_override("h_separation", 8)
			chips.add_theme_constant_override("v_separation", 6)
			info.add_child(chips)
			for lvl in result["levels"]:
				var texts = []
				for e in ui.progression.rewards_at(champ, int(lvl)):
					texts.append(e.get("text", ""))
				_result_chip(chips, "LEVEL %d" % int(lvl), ", ".join(PackedStringArray(texts)) if not texts.is_empty() else "Level up!", UITheme.GOLD_BRIGHT)
	# the run in numbers
	var stats_panel = _results_panel(body, "ResultsStats", "The run")
	var grid = HFlowContainer.new()
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	stats_panel.add_child(grid)
	for t in result_stats(st):
		_stat_tile(grid, t[0], t[1])
	# the recap: damage dealt over the run, best plays and the powers picked (src/progression/run_recap.gd)
	var tot = ui.RunRecap.totals(run().state)
	if tot["battles"] > 0:
		for t in recap_stats(tot):
			_stat_tile(grid, t[0], t[1])
	# Rewards: currencies, relics, the cache, legend, quests, worlds and modes. They come before the best plays and
	# the powers picked: after a long run that list fills more than a page, and what the run paid was far below
	# it (Thomas, 0.37: "there have been times where I can not see details such as rewards").
	var lines = result_lines(result, run().state, won)
	var relics = run().state.get("relics_found", []).filter(func(r): return db().relics.has(r))
	if not lines.is_empty() or not relics.is_empty():
		var rewards = _results_panel(body, "ResultsRewards", "Rewards")
		var flow = HFlowContainer.new()
		flow.add_theme_constant_override("h_separation", 8)
		flow.add_theme_constant_override("v_separation", 8)
		rewards.add_child(flow)
		for rid in relics:
			_result_chip(flow, "RELIC", "%s - %s" % [db().relics[rid]["name"], db().relics[rid]["text"]], Color("#d8a8ff"))
		for l in lines:
			_result_chip(flow, l[0], l[1], l[2])
	var best = ui.RunRecap.highlights(run().state, db())
	if not best.is_empty():
		var hp = _results_panel(body, "ResultsHighlights", "Best plays")
		var hflow = HFlowContainer.new()
		hflow.add_theme_constant_override("h_separation", 8)
		hflow.add_theme_constant_override("v_separation", 8)
		hp.add_child(hflow)
		for h in best:
			_result_chip(hflow, h["title"], h["text"], UITheme.GOLD_BRIGHT)
	var picked = ui.RunRecap.powers_picked(run().state, db())
	if not picked.is_empty():
		var pp = _results_panel(body, "ResultsPowers", "Powers picked (%d)" % picked.size())
		var pflow = HFlowContainer.new()
		pflow.add_theme_constant_override("h_separation", 8)
		pflow.add_theme_constant_override("v_separation", 8)
		pp.add_child(pflow)
		for pw in picked:
			var chip_tag = pw["rarity"].to_upper() if pw["rarity"] != "" else "POWER"
			_result_chip(pflow, chip_tag, "%s - %s" % [pw["name"], pw["text"]] if pw["text"] != "" else pw["name"], RECAP_RARITY.get(pw["rarity"], Color("#9fc6ff")))
	var foot = HBoxContainer.new()
	foot.alignment = BoxContainer.ALIGNMENT_END
	page_footer().add_child(foot)
	foot.add_theme_constant_override("separation", 12)
	var again = ui._add_button(foot, "Choose another adventure", ui.end_run_to_adventures)
	again.name = "EndRunAdventures"
	again.custom_minimum_size = Vector2(260, 46)
	UITheme.primary(ui._add_button(foot, "Back to main menu", ui.end_run)).custom_minimum_size = Vector2(240, 46)
	ui.render_count += 1


# ---------- results screen helpers ----------
# Where the XP bar starts and ends (0..1 of the current level) and its caption. When the run levelled the champion
# up, the bar fills from empty to the new level's progress; otherwise from before the run's XP to now.
static func xp_bar_plan(gained, levels, level_now, progress) -> Dictionary:
	var into = int(progress[0])
	var needed = int(progress[1])
	if needed <= 0:
		return {"level": level_now, "from": 1.0, "to": 1.0, "caption": "Max level"}
	var to = clamp(float(into) / needed, 0.0, 1.0)
	var from = 0.0 if not levels.is_empty() else clamp(float(into - gained) / needed, 0.0, 1.0)
	var caption = "%d / %d XP to level %d" % [into, needed, level_now + 1]
	if not levels.is_empty():
		caption = "Reached level %d!   " % int(levels[-1]) + caption
	return {"level": level_now, "from": from, "to": to, "caption": caption}

# Colours of the power rarities on the results screen.
const RECAP_RARITY = {"common": Color("#b8c4d8"), "rare": Color("#6fb6ff"), "epic": Color("#d08cff"), "legendary": Color("#ffc65a")}

# [[number text, caption]] for the recap tiles (run_recap.totals).
static func recap_stats(tot) -> Array:
	return [[str(int(tot.get("dealt", 0))), "Nexus damage dealt"], [str(int(tot.get("best_hit", 0))), "Biggest hit"],
		[str(int(tot.get("cards", 0))), "Cards played"], [str(int(tot.get("kills", 0))), "Enemies destroyed"]]

# [[number text, caption]] for the run's stat tiles.
static func result_stats(st) -> Array:
	return [[str(int(st.get("wins", 0))), "Battles won"], [str(int(st.get("gold_earned", 0))), "Gold earned"],
		[str(int(st.get("cards_added", 0))), "Cards added"], [str(int(st.get("cards_removed", 0))), "Cards removed"],
		[str(int(st.get("powers_gained", 0))), "Powers gained"], [str(int(st.get("damage_taken", 0))), "Nexus damage taken"]]

# [[tag, text, colour]] for every reward line of a finished run (relics found are shown apart).
func result_lines(result, state, won) -> Array:
	var out = []
	if not result.get("currencies", {}).is_empty():
		out.append(["REWARDS", _bundle_text(result["currencies"]), UITheme.GOLD_BRIGHT])
	if not result.get("converted", {}).is_empty():
		out.append(["CONVERTED", "Duplicates and spare progress: " + _bundle_text(result["converted"]), UITheme.DIM])
	if not result.get("treasury", []).is_empty():
		var names = result["treasury"].map(func(id): return db().cards.get(id, {}).get("name", id))
		out.append(["TREASURY", "Boss loot claimed for good: %s. It can turn up in later card rewards." % ", ".join(PackedStringArray(names)), UITheme.GOLD_BRIGHT])
	if not result.get("first_win", {}).is_empty():
		out.append(["FIRST VICTORY", "First victory here with this champion: " + _bundle_text(result["first_win"]), UITheme.GOLD_BRIGHT])
	if not result.get("journey", {}).is_empty():
		var j = result["journey"]
		var got = _bundle_text(j.get("currencies", {}))
		if j.has("relic") and db().relics.has(j["relic"]):
			got += (", " if got != "" else "") + "the relic " + db().relics[j["relic"]]["name"]
		var jline = "Leg complete: %s. %s" % [j.get("leg", ""), j.get("outro", "")]
		if got != "":
			jline += " Reward: %s." % got
		out.append(["JOURNEY", jline.strip_edges(), UITheme.GOLD_BRIGHT])
	var w = state.get("world", {})
	if typeof(w) == TYPE_DICTIONARY and not w.is_empty():
		out.append(["WORLD", "%s: %d of %d chapters finished" % [w.get("name", "World"), int(w["chapter"]) + (1 if won else 0), w["chapters"].size()], UITheme.GOLD_BRIGHT])
	var vault = result.get("vault", {})
	if int(vault.get("points", 0)) > 0:
		var vline = "+%d embers" % int(vault["points"])
		if not vault.get("tiers", []).is_empty():
			vline += ", tier %d reached!" % int(vault["tiers"][-1])
		out.append(["WEEKLY CACHE", vline, UITheme.GOLD])
	var mode = result.get("mode", {})
	if not mode.is_empty():
		var mline = "Floor reached: %d" % int(mode.get("floor", 1)) if state.get("mode", "") == "endless" else "Battles won: %d" % int(mode.get("battles", 0))
		if mode.get("new_best", false):
			mline += ". New best!"
		out.append(["MODE", mline, UITheme.GOLD_BRIGHT])
		if mode.has("score"):
			var sline = "%d points" % int(mode["score"])
			if int(mode.get("rank", 0)) > 0:
				sline += ", #%d on your high-score table%s" % [int(mode["rank"]), "!" if int(mode["rank"]) == 1 else ""]
			out.append(["SCORE", sline, UITheme.GOLD_BRIGHT])
	if int(result.get("curse_bonus", 0)) > 0:
		out.append(["CURSES", "Heat %d: +%d%% XP and rewards" % [int(state.get("heat", 0)), int(result["curse_bonus"])], Color("#e07a7a")])
	if not state.get("secret_bosses", []).is_empty():
		var sb = []
		for id in state["secret_bosses"]:
			var nd = run().node(id) if run() != null else null
			sb.append(str(nd.get("name", id)) if nd != null else str(id))
		out.append(["SECRET", "Secret boss defeated: " + ", ".join(PackedStringArray(sb)), Color(0.78, 0.6, 1.0)])
	var partner = result.get("partner", {})
	if db().champions.has(partner.get("champion", "")):
		var pline = "%s earned %d XP as your partner" % [db().champions[partner["champion"]]["name"], int(partner.get("xp", 0))]
		if not partner.get("levels", []).is_empty():
			pline += " and reached level %d" % int(partner["levels"][-1])
		out.append(["DUO", pline + ".", UITheme.GOLD])
	if int(result.get("legend_xp", 0)) > 0:
		var legend_line = "+%d Legend XP" % int(result["legend_xp"])
		if not result.get("legend_levels", []).is_empty():
			legend_line += ", Legend level %d!" % int(result["legend_levels"][-1])
		out.append(["LEGEND", legend_line, ui.PROMPT_COLOR])
	for qid in result.get("quests_done", []):
		if ui.goals != null and ui.goals.has_quest(qid):
			var kind = "ACHIEVEMENT" if ui.goals.quest(qid).get("period", "") == "achievement" else "QUEST"
			out.append([kind, "%s complete (claim it on the Quests screen)" % ui.goals.quest(qid)["name"], UITheme.GOLD_BRIGHT])
	return out

func _results_panel(parent, panel_name, title):
	var panel = PanelContainer.new()
	panel.name = panel_name
	panel.add_theme_stylebox_override("panel", UITheme.glass())
	parent.add_child(panel)
	var v = VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	panel.add_child(v)
	v.add_child(UITheme.SectionTitle.new(title))
	return v

func _stat_tile(parent, number, caption):
	var tile = PanelContainer.new()
	tile.name = "StatTile_" + caption.replace(" ", "_")
	tile.add_theme_stylebox_override("panel", UITheme.glass(false, 8))
	tile.custom_minimum_size = Vector2(138, 0)
	parent.add_child(tile)
	var v = VBoxContainer.new()
	v.add_theme_constant_override("separation", -2)
	tile.add_child(v)
	var n = ui._add_label(v, number, 30)
	UITheme.heading(n, 30, Color.WHITE, 1, 800)
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var c = ui._add_label(v, caption, 12, UITheme.DIM)
	c.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

func _result_chip(parent, tag, text, colour):
	var chip = PanelContainer.new()
	chip.name = "ResultChip"
	var sb = UITheme.glass(false, 14)
	sb.border_color = Color(colour, 0.6)
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	chip.add_theme_stylebox_override("panel", sb)
	parent.add_child(chip)
	var h = HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	chip.add_child(h)
	var t = ui._add_label(h, tag, 11)
	UITheme.heading(t, 11, colour, 2, 800)
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var l = ui._add_label(h, text, 13)
	if text.length() > 70:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = 460
	else:
		l.autowrap_mode = TextServer.AUTOWRAP_OFF
	return chip
