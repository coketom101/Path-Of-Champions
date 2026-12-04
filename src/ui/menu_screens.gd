extends RefCounted
const KeyBindings = preload("res://src/ui/key_bindings.gd")
const CardLibrary = preload("res://src/content/card_library.gd")
# Main menu, adventure selection, champion collection (levels, rewards, relic loadouts) and single battles.
const UITheme = preload("res://src/ui/ui_theme.gd")
const CardView = preload("res://src/ui/card_view.gd")
const MapView = preload("res://src/ui/map_view.gd")
const NodeButton = preload("res://src/ui/node_button.gd")
const LocalScreen = preload("res://src/ui/local_screen.gd")
const SimScreen = preload("res://src/ui/sim_screen.gd")
const ArtFolder = preload("res://src/content/art_folder.gd")
const HistoryScreen = preload("res://src/ui/history_screen.gd")
const TournamentScreen = preload("res://src/ui/tournament_screen.gd")
const PowerFantasy = preload("res://src/engine/power_fantasy.gd")
const CURRENCY_NAMES = {"fragments": "Fragments", "wild_fragments": "Wild fragments", "star_crystals": "Star crystals",
	"nova_crystals": "Nova crystals", "gemstones": "Gemstones", "stardust": "Stardust"}
const RARITY_COLORS = {"common": Color(0.75, 0.78, 0.85), "rare": Color(0.45, 0.70, 1.0), "epic": Color(0.80, 0.50, 1.0),
	"legendary": Color("#e2b85a")}

var ui
var selected_champion = ""

func _init(main_ui):
	ui = main_ui

func db():
	return ui.db

func prog():
	return ui.progression

func _panel(parent, min_size = Vector2.ZERO):
	var p = PanelContainer.new()
	p.custom_minimum_size = min_size
	parent.add_child(p)
	var v = VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	p.add_child(v)
	return v

func _header(title, back = true, back_to = null):
	ui._clear_screen()
	ui.set_mood("screen")
	var page = VBoxContainer.new()
	page.add_theme_constant_override("separation", 12)
	ui.screen_root.add_child(page)
	var top = HBoxContainer.new()
	top.add_theme_constant_override("separation", 22)
	page.add_child(top)
	if back:
		var b = ui._add_button(top, "Back", ui.show_menu if back_to == null else back_to)
		UITheme.back(b)
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var t = ui._add_label(top, title.to_upper(), 30, UITheme.GOLD)
	UITheme.heading(t, 34, UITheme.GOLD, 5, 700)
	t.autowrap_mode = TextServer.AUTOWRAP_OFF
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page.add_child(_rule())
	if ui.message != "":
		ui._add_label(page, ui.message, 15, UITheme.GOLD)
	return page

# A thin gold line that fades out to the right.
func _rule():
	var r = Rule.new()
	r.custom_minimum_size = Vector2(0, 2)
	return r

class Rule extends Control:
	func _draw():
		var n = 24
		for i in range(n):
			var t = float(i) / n
			draw_rect(Rect2(size.x * t, 0, size.x / n + 1, 1), Color(0.89, 0.72, 0.35, 0.55 * (1.0 - t)))

# Menu entry: an outlined diamond and engraved caps; the diamond fills and the text turns gold on hover.
class MenuItem extends Button:
	var caption = ""
	func _ready():
		flat = true
		alignment = HORIZONTAL_ALIGNMENT_LEFT
		focus_mode = Control.FOCUS_NONE
		mouse_entered.connect(queue_redraw)
		mouse_exited.connect(queue_redraw)
	func _draw():
		var c = Vector2(10, size.y / 2)
		var hot = is_hovered() and not disabled
		var col = Color("#e2b85a") if hot else Color(0.65, 0.55, 0.35, 0.9)
		var pts = PackedVector2Array([c + Vector2(0, -7), c + Vector2(7, 0), c + Vector2(0, 7), c + Vector2(-7, 0), c + Vector2(0, -7)])
		if hot:
			draw_colored_polygon(pts, Color(col, 0.9))
			draw_line(Vector2(36, size.y - 4), Vector2(size.x * 0.8, size.y - 4), Color(col, 0.35), 1.0)
		draw_polyline(pts, col, 1.5, true)

func _menu_item(parent, text, caption, callback, tip = ""):
	var b = MenuItem.new()
	b.caption = caption
	b.text = "    " + text
	b.tooltip_text = tip
	b.custom_minimum_size = Vector2(460, 34)
	var f = UITheme.display(700, 4)
	if f != null:
		b.add_theme_font_override("font", f)
	b.add_theme_font_size_override("font_size", 23)
	b.add_theme_color_override("font_color", UITheme.TEXT)
	b.add_theme_color_override("font_hover_color", UITheme.GOLD_BRIGHT)
	b.pressed.connect(callback)
	b.pressed.connect(ui._click)
	parent.add_child(b)
	if caption != "":
		var m = MarginContainer.new()
		m.add_theme_constant_override("margin_left", 46)
		m.add_theme_constant_override("margin_top", -8)
		parent.add_child(m)
		var l = ui._add_label(m, caption, 13, UITheme.GOLD_DIM)
		l.autowrap_mode = TextServer.AUTOWRAP_OFF
	return b

# ---------- main menu ----------
func show_menu():
	ui.screen = "menu"
	ui.run = null
	ui._clear_screen()
	ui.set_mood("menu")
	var page = Control.new()
	page.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui.screen_root.add_child(page)
	# Fanned champion cards on the right
	var fan = Control.new()
	fan.position = Vector2(640, 150)
	page.add_child(fan)
	var champs = db().champions.keys()
	champs.sort()
	var shown = []
	for id in champs:
		var card = db().champions[id].get("card", "")
		if db().cards.has(card) and shown.size() < 3:
			shown.append([id, card])
	var spots = [[Vector2(20, 70), -14.0], [Vector2(330, 70), 14.0], [Vector2(175, 20), 0.0]]
	for i in range(shown.size()):
		var w = ui._card_widget(fan, ui._card_info(shown[i][1]), "none", Vector2(220, 308), false,
			show_champions.bind(shown[i][0]), "")
		w.position = spots[i][0]
		w.rotation_degrees = spots[i][1]
		w.tooltip_text = "Open %s" % db().champions[shown[i][0]]["name"]
	# Title block
	var left = VBoxContainer.new()
	left.position = Vector2(56, 28)
	left.add_theme_constant_override("separation", 0)
	page.add_child(left)
	var t1 = ui._add_label(left, "PATH OF", 40)
	UITheme.heading(t1, 40, Color("#b48a3c"), 14, 800)
	var t2 = ui._add_label(left, "CHAMPIONS", 78)
	UITheme.heading(t2, 78, Color("#d6a64e"), 4, 900)
	t2.add_theme_color_override("font_outline_color", Color("#2a1a06"))
	t2.add_theme_constant_override("outline_size", 6)
	t2.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
	t2.add_theme_constant_override("shadow_offset_y", 4)
	var sub = ui._add_label(left, "OFFLINE EDITION  -  CARD ADVENTURES", 15)
	UITheme.heading(sub, 15, Color("#9aa3c8"), 6, 600)
	var spacer = Control.new()
	spacer.custom_minimum_size.y = 18
	left.add_child(spacer)
	var col = VBoxContainer.new()
	col.add_theme_constant_override("separation", 0)
	left.add_child(col)
	var saved = ui.saves.load_run(ui.PROFILE)
	if saved != null:
		var missing = ui.missing_content(saved)
		var name = saved["generated"].get("name", "?") if saved.has("generated") else (db().adventures[saved["adventure"]]["name"] if db().adventures.has(saved.get("adventure", "")) else "?")
		var champ = db().cards[saved["champion"]]["name"] if db().cards.has(saved.get("champion", "")) else "?"
		var caption = "%s as %s  -  Nexus %d/%d  -  %d gold" % [name, champ, saved["nexus"], saved["max_nexus"], saved["gold"]]
		if not missing.is_empty():
			caption = "Needs content that is not loaded: enable its pack to continue"
		_menu_item(col, "CONTINUE", caption, ui.resume_adventure)
		var ab = ui._add_button(col, "Abandon this run", ui.abandon_run)
		ab.flat = true
		ab.custom_minimum_size = Vector2(0, 26)
		ab.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		ab.add_theme_font_size_override("font_size", 12)
		ab.add_theme_color_override("font_color", UITheme.FAINT)
	else:
		_menu_item(col, "ADVENTURE", "", show_adventures, "Choose an adventure or a mode (random maps, daily, weekly, boss rush, endless) and a champion")
	var lessons_done = ui.profile.get("tutorials", {}).size()
	var lesson_count = ui.Tutorial.lessons().size()
	_menu_item(col, "TUTORIAL", "" if lessons_done == 0 or lessons_done >= lesson_count else "%d of %d lessons done" % [lessons_done, lesson_count],
		show_tutorials, "Short guided lessons: summoning, attacking, blocking, spells, champions and a first battle")
	_menu_item(col, "CHAMPIONS", "", show_champions, "Levels, constellations, relics and loadouts")
	_menu_item(col, "CARDS", "", ui.show_cards, "Every card with filters, and the deckbuilder for your own decks")
	var ready = ui.goals.claimable_count() if ui.goals != null else 0
	_menu_item(col, "QUESTS", "Legend %d%s" % [ui.goals.legend_level() if ui.goals != null else 1, ("  -  %d ready to claim" % ready) if ready > 0 else ""],
		show_quests, "Legend level, daily, weekly and monthly quests, and achievements")
	_menu_item(col, "BATTLES", "", show_battles, "Play local: any two decks, vs the bot or hotseat. Simulation: bots play many games for win rates. Tournament: a bot round robin, or a bracket you can enter. History: your past battles, to watch again. Set battles: fixed fights")
	_menu_item(col, "STUDIO", "", ui.show_studio, "Make your own cards, powers, relics, decks, battles and champions")
	_menu_item(col, "SANDBOX", "Sandbox profile is on" if ui.PROFILE == "sandbox" else "", ui.show_sandbox,
		"Battle lab with every testing tool, and a separate profile with everything unlocked")
	var n = ui.packs.pack_ids().size() if ui.packs != null else 0
	_menu_item(col, "PACKS", ("%d installed" % n) if n > 0 else "", ui.show_packs, "Install, enable, order and back up content packs")
	var eco_name = ui.progression.economy().get("name", "") if ui.progression != null else ""
	_menu_item(col, "SETTINGS", ("Rewards: " + eco_name) if eco_name != "" else "", show_settings, "Reward profile, display and battle options")
	if ui.message != "":
		ui._add_label(left, ui.message, 14, UITheme.GOLD)
	if not ui.content_problems.is_empty():
		ui._add_label(left, "%d custom entr%s left out because of problems. Open Packs or the studio to see them." % [ui.content_problems.size(),
			"y" if ui.content_problems.size() == 1 else "ies"], 13, UITheme.GOLD)
	# Footer
	var adv = ui.profile["adventures"]
	var stats = ui._add_label(page, "Adventures won %d   -   Battles won %d   -   Relics %d" % [adv["won"], ui.profile["wins"], _relic_count()], 12, UITheme.FAINT)
	stats.position = Vector2(56, 762)
	stats.autowrap_mode = TextServer.AUTOWRAP_OFF
	var mark = ui._add_label(page, "OFFLINE EDITION  %s" % ui.VERSION, 12)
	UITheme.heading(mark, 12, UITheme.FAINT, 5, 600)
	mark.autowrap_mode = TextServer.AUTOWRAP_OFF
	mark.position = Vector2(1000, 762)
	var cr = ui._add_button(page, "Credits", show_credits)
	cr.flat = true
	cr.add_theme_font_size_override("font_size", 12)
	cr.add_theme_color_override("font_color", UITheme.FAINT)
	cr.position = Vector2(860, 754)
	ui.render_count += 1

func _relic_count():
	var n = 0
	for id in ui.profile["relics"]:
		n += int(ui.profile["relics"][id])
	return n

# ---------- adventure selection ----------
# The list shows every adventure with its difficulty, region and lock; picking one opens the champion choice.
func show_adventures():
	ui.screen = "adventures"
	var page = _header("Choose an adventure")
	_adventure_tabs(page, "adventures")
	var scroll = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	page.add_child(scroll)
	var list = VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 12)
	scroll.add_child(list)
	for id in adventure_order():
		var adv = db().adventures[id]
		var why = prog().why_adventure_locked(id)
		var diff = int(adv.get("difficulty", 1))
		var panel = PanelContainer.new()
		list.add_child(panel)
		var row = HBoxContainer.new()
		row.add_theme_constant_override("separation", 20)
		panel.add_child(row)
		var art = ui.CardWidget.new()
		art.custom_minimum_size = Vector2(220, 150)
		var art_info = {"art_only": true, "id": id, "kind": "landmark" if adv.get("nightmare", false) else ("spell" if diff >= 3 else "unit")}
		if typeof(adv.get("art")) == TYPE_DICTIONARY:
			art_info["art"] = adv["art"]
		art_info["art_file"] = ArtFolder.find("adventures", id)
		art.setup(art_info)
		art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		art.dim = why != ""
		row.add_child(art)
		var col = VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.add_theme_constant_override("separation", 5)
		row.add_child(col)
		var title = ui._add_label(col, adv["name"].to_upper(), 24)
		UITheme.heading(title, 24, Color(0.9, 0.45, 0.5) if adv.get("nightmare", false) else UITheme.GOLD, 4, 700)
		var meta = HBoxContainer.new()
		meta.add_theme_constant_override("separation", 14)
		col.add_child(meta)
		meta.add_child(StarRow.make(diff, max(3, diff)))
		var tags = []
		if adv.has("region"):
			tags.append(adv["region"])
		if adv.get("nightmare", false):
			tags.append("NIGHTMARE")
		var done = int(ui.profile["adventures"]["completed"].get(id, 0))
		tags.append("Completed %d time(s)" % done if done > 0 else "Not completed yet")
		ui._add_label(meta, "  -  ".join(PackedStringArray(tags)), 13, UITheme.DIM)
		ui._add_label(col, adv.get("description", ""), 14)
		var foot = HBoxContainer.new()
		foot.add_theme_constant_override("separation", 14)
		col.add_child(foot)
		if why == "":
			var go = ui._add_button(foot, "Choose champion", show_adventure_champions.bind(id))
			UITheme.primary(go)
			ui._add_label(foot, "%d champions can go" % db().adventure_champions(adv).size(), 12, UITheme.DIM)
		else:
			UITheme.heading(ui._add_label(foot, "LOCKED  -  " + why, 13), 13, UITheme.FAINT, 2, 700)
	ui.render_count += 1

func _adventure_tabs(page, active):
	var tabs = HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 6)
	page.add_child(tabs)
	UITheme.tab(ui._add_button(tabs, "Adventures", show_adventures), active == "adventures").custom_minimum_size = Vector2(170, 36)
	UITheme.tab(ui._add_button(tabs, "Modes", show_modes), active == "modes").custom_minimum_size = Vector2(170, 36)

# ---------- game modes ----------
const MODE_ART = {"random": "spell", "daily": "unit", "weekly": "champion", "monthly": "relic", "boss_rush": "landmark", "endless": "equipment",
	"draft": "spell", "double": "champion", "nightmare_week": "landmark", "trial": "relic"}

func show_modes():
	ui.screen = "modes"
	var page = _header("Choose an adventure")
	_adventure_tabs(page, "modes")
	var scroll = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	page.add_child(scroll)
	var list = VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 12)
	scroll.add_child(list)
	var now = ui.local_now()
	for id in ui.modes.order():
		var m = db().modes[id]
		var why = ui.modes.why_locked(id, now)
		var panel = PanelContainer.new()
		list.add_child(panel)
		var row = HBoxContainer.new()
		row.add_theme_constant_override("separation", 20)
		panel.add_child(row)
		var art = ui.CardWidget.new()
		art.custom_minimum_size = Vector2(200, 130)
		art.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		art.setup({"art_only": true, "id": id, "kind": MODE_ART.get(m.get("kind", ""), "unit")})
		art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		art.dim = why != ""
		row.add_child(art)
		var col = VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.add_theme_constant_override("separation", 5)
		row.add_child(col)
		UITheme.heading(ui._add_label(col, m["name"].to_upper(), 24), 24, UITheme.GOLD, 4, 700)
		var meta = HBoxContainer.new()
		meta.add_theme_constant_override("separation", 14)
		col.add_child(meta)
		meta.add_child(StarRow.make(int(m.get("difficulty", 2)), 5))
		var key = ui.modes.period_key(id, now)
		var tag = "New map every run"
		match m.get("seed", ""):
			"day":
				tag = "Today's map: " + key
			"week":
				tag = "This week's %s, new in %s" % ["Nightmare" if m.get("kind", "") == "nightmare_week" else "map", _duration(ui.modes.seconds_left(id, now))]
			"month":
				tag = "This month's trial, new in " + _duration(ui.modes.seconds_left(id, now))
		ui._add_label(meta, tag, 13, UITheme.DIM)
		ui._add_label(col, m.get("description", ""), 14)
		# What this period's seed picked: the Nightmare, the enemy twist and the rule twists.
		if why == "" and m.get("seed", "") != "":
			var built = ui.modes.build(id, now, 1)
			var adv = built["adventure"]
			if m.get("kind", "") == "nightmare_week" and adv.has("source"):
				ui._add_label(col, "This week: " + adv["name"], 13, UITheme.GOLD_DIM)
			for pw in built["opts"].get("enemy_powers", []):
				ui._add_label(col, "Enemies: " + str(db().ability_source(pw)["text"]), 13, UITheme.DIM)
			for t in built["twists"]:
				ui._add_label(col, "%s: %s" % [t["name"], ui.modes.twist_text(t)], 13, UITheme.DIM)
		var rec = ui.modes.record(id)
		var best = rec.get("best", {})
		if not best.is_empty():
			var line = "Best: "
			if m.get("kind", "") == "endless":
				line += "floor %d" % int(best.get("floor", 1))
			else:
				line += ("won" if best.get("won", false) else "%d battles won" % int(best.get("battles", 0)))
			if db().champions.has(best.get("champion", "")):
				line += " with " + db().champions[best["champion"]]["name"]
			line += "   -   played %d time(s)" % int(rec.get("played", 0))
			ui._add_label(col, line, 12, UITheme.GOLD_DIM)
		var foot = HBoxContainer.new()
		foot.add_theme_constant_override("separation", 14)
		col.add_child(foot)
		if why == "":
			UITheme.primary(ui._add_button(foot, "Choose champion", show_adventure_champions.bind("", id)))
			if int(m.get("attempts", 0)) > 0:
				var left = int(m["attempts"]) - (int(rec.get("attempts", 0)) if rec.get("key", "") == key else 0)
				ui._add_label(foot, "%d attempt%s left" % [left, "" if left == 1 else "s"], 12, UITheme.DIM)
		else:
			UITheme.heading(ui._add_label(col, "LOCKED  -  " + why, 13), 13, UITheme.FAINT, 2, 700)
	ui.render_count += 1

static func _sorted(list):
	var out = list.duplicate()
	out.sort()
	return out

# Easiest first; Nightmare versions after the normal ones.
func adventure_order():
	var ids = db().adventures.keys()
	ids.sort_custom(func(a, b):
		var x = db().adventures[a]
		var y = db().adventures[b]
		var kx = [1 if x.get("nightmare", false) else 0, int(x.get("difficulty", 1)), a]
		var ky = [1 if y.get("nightmare", false) else 0, int(y.get("difficulty", 1)), b]
		return kx < ky)
	return ids

# Champion choice for an adventure, or for a game mode when `mode_id` is set (every champion can play a mode).
# Double-champion modes ask twice: `first` holds the champion already picked.
func show_adventure_champions(adv_id, mode_id = "", first = ""):
	ui.screen = "adventure_champions"
	var offers = mode_id != "" and int(db().modes[mode_id].get("champion_offers", 0)) > 0
	var adv = db().adventures[adv_id] if mode_id == "" else {"name": db().modes[mode_id]["name"], "champions": _sorted(ui.mode_champions(mode_id) if offers else db().champions.keys())}
	var double = mode_id != "" and db().modes[mode_id].get("kind", "") == "double"
	ui.message = ""
	var page = _header(adv["name"], true, show_adventures if mode_id == "" else show_modes)
	var prompt = "CHOOSE YOUR CHAMPION"
	if double:
		prompt = "CHOOSE YOUR FIRST CHAMPION" if first == "" else "CHOOSE A SECOND CHAMPION TO JOIN %s" % db().champions[first]["name"].to_upper()
	elif offers:
		prompt = "THE ROAD OFFERS %d CHAMPIONS: CHOOSE ONE" % adv["champions"].size()
	UITheme.caption(ui._add_label(page, prompt, 13))
	var scroll = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	page.add_child(scroll)
	var flow = HFlowContainer.new()
	flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	flow.add_theme_constant_override("h_separation", 16)
	flow.add_theme_constant_override("v_separation", 12)
	scroll.add_child(flow)
	for champ in db().adventure_champions(adv):
		if champ == first:
			continue
		var why = prog().why_locked(champ)
		var c = db().champions[champ]
		var holder = VBoxContainer.new()
		holder.add_theme_constant_override("separation", 2)
		flow.add_child(holder)
		var go = ui.start_adventure.bind(adv_id, champ) if mode_id == "" else ui.start_mode.bind(mode_id, champ)
		if double and first == "":
			go = show_adventure_champions.bind("", mode_id, champ)
		elif double:
			go = ui.start_mode.bind(mode_id, first, -1, champ)
		var w = ui._card_widget(holder, ui._card_info(c["card"]), "playable" if why == "" else "none", Vector2(132, 184), false, go, "")
		w.tooltip_text = ("Start as %s" % c["name"]) if why == "" else why
		w.dim = why != ""
		var lv = ui._add_label(holder, ("LEVEL %d" % prog().level(champ)) if why == "" else "LOCKED", 11)
		UITheme.heading(lv, 11, UITheme.GOLD_DIM if why == "" else UITheme.FAINT, 2, 700)
		lv.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ui.render_count += 1

# A row of drawn stars (difficulty, champion stars).
class StarRow extends Control:
	var filled = 0
	var total = 6
	static func make(f, t):
		var r = StarRow.new()
		r.filled = f
		r.total = t
		r.custom_minimum_size = Vector2(t * 22, 20)
		r.tooltip_text = "%d of %d" % [f, t]
		return r
	func _draw():
		for i in range(total):
			var c = Vector2(10 + i * 22, 10)
			var pts = PackedVector2Array()
			for k in range(11):
				var rad = 9.0 if k % 2 == 0 else 3.8
				var ang = -PI / 2 + TAU * k / 10.0
				pts.append(c + Vector2(cos(ang), sin(ang)) * rad)
			if i < filled:
				draw_colored_polygon(pts, Color("#e2b85a"))
			draw_polyline(pts, Color("#e2b85a") if i < filled else Color("#4a5280"), 1.2, true)

# ---------- champions ----------
var champion_tab = "relics"

func show_champions(champ_id = ""):
	ui.screen = "champions"
	if champ_id != "":
		selected_champion = champ_id
	if selected_champion == "" or not db().champions.has(selected_champion):
		selected_champion = db().champions.keys()[0]
	var page = _header("Champions")
	var cols = HBoxContainer.new()
	cols.add_theme_constant_override("separation", 16)
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(cols)
	_roster(cols)
	var scroll = ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	cols.add_child(scroll)
	var detail = VBoxContainer.new()
	detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail.add_theme_constant_override("separation", 12)
	scroll.add_child(detail)
	_champion_detail(detail, selected_champion)
	ui.render_count += 1

func _roster(cols):
	var panel = PanelContainer.new()
	panel.custom_minimum_size.x = 250
	cols.add_child(panel)
	var v = VBoxContainer.new()
	panel.add_child(v)
	UITheme.caption(ui._add_label(v, "ROSTER", 13))
	var scroll = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(scroll)
	var grid = GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 8)
	scroll.add_child(grid)
	for id in db().champions:
		var c = db().champions[id]
		var why = prog().why_locked(id)
		var holder = VBoxContainer.new()
		holder.add_theme_constant_override("separation", 0)
		grid.add_child(holder)
		var w = ui._card_widget(holder, ui._card_info(c["card"]), "selected" if id == selected_champion else "none", Vector2(100, 136), true,
			show_champions.bind(id), "")
		w.dim = why != ""
		w.tooltip_text = c["name"] + ("" if why == "" else "\n" + why)
		var lv = ui._add_label(holder, "LV %d%s" % [prog().level(id), "" if why == "" else "  -  LOCKED"], 11)
		UITheme.heading(lv, 11, UITheme.GOLD_DIM if why == "" else UITheme.FAINT, 2, 700)
		lv.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

# Kept for older callers and tests.
func ids_sorted(list):
	for id in db().champions:
		ui._add_button(list, db().champions[id]["name"], show_champions.bind(id))

func _champion_detail(box, id):
	var c = db().champions[id]
	var hero = HBoxContainer.new()
	hero.add_theme_constant_override("separation", 22)
	box.add_child(hero)
	var card_holder = Control.new()
	card_holder.custom_minimum_size = Vector2(210, 296)
	hero.add_child(card_holder)
	ui._card_widget(card_holder, ui._card_info(c["card"]), "none", Vector2(206, 290), false, func(): pass, "")
	var info = VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 8)
	hero.add_child(info)
	UITheme.caption(ui._add_label(info, CardLibrary.clean_region(c.get("region", "")).to_upper(), 13))
	UITheme.heading(ui._add_label(info, c["name"].to_upper(), 30), 30, UITheme.GOLD, 3, 800)
	ui._add_label(info, c.get("description", ""), 14, UITheme.DIM)
	var why = prog().why_locked(id)
	if why != "":
		ui._add_label(info, "LOCKED: " + why, 15, UITheme.GOLD)
	var lvl = prog().level(id)
	var xp = prog().xp_progress(id)
	var lrow = HBoxContainer.new()
	lrow.add_theme_constant_override("separation", 14)
	info.add_child(lrow)
	UITheme.heading(ui._add_label(lrow, "LEVEL %d" % lvl, 24), 24, Color.WHITE, 2, 800)
	var of = ui._add_label(lrow, "of %d" % prog().max_level(id), 13, UITheme.DIM)
	of.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if ui.profile.get("sandbox", false):
		var set_lvl = SpinBox.new()
		set_lvl.min_value = 1
		set_lvl.max_value = prog().max_level(id)
		set_lvl.value = lvl
		set_lvl.tooltip_text = "Sandbox: set the level directly"
		set_lvl.value_changed.connect(func(v):
			prog().set_level(id, int(v))
			ui.saves.save(ui.PROFILE, ui.profile)
			show_champions(id))
		lrow.add_child(set_lvl)
	var bar = ProgressBar.new()
	bar.max_value = max(1, xp[1])
	bar.value = xp[0] if xp[1] > 0 else 1
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(0, 10)
	info.add_child(bar)
	ui._add_label(info, "Max level" if xp[1] == 0 else "%d / %d XP to the next level" % [xp[0], xp[1]], 12, UITheme.DIM)
	var srow = HBoxContainer.new()
	srow.add_theme_constant_override("separation", 14)
	info.add_child(srow)
	srow.add_child(StarRow.make(prog().stars(id), 6))
	ui._add_label(srow, "%d fragments" % prog().currency(prog().currency_key(id, "fragments")), 13, UITheme.DIM)
	var crow = HBoxContainer.new()
	crow.add_theme_constant_override("separation", 10)
	info.add_child(crow)
	UITheme.primary(ui._add_button(crow, "Constellation", show_constellation.bind(id))).custom_minimum_size.x = 190
	if ui.goals != null and not ui.goals.achievements(id).is_empty():
		var n = ui.goals.achievement_count(id)
		var ach = ui._add_button(crow, "Achievements %d / %d" % n, _show_champion_achievements.bind(id))
		ach.tooltip_text = "This champion's achievements on the Quests screen"
	var b = prog().start_bonuses(id)
	ui._add_label(info, "Adventure bonuses: +%d Nexus  -  +%d gold  -  +%d healing  -  %d relic slot(s)" % [b["max_nexus"],
		b["start_gold"], b["heal_bonus"], b["relic_slots"]], 12, UITheme.GOLD_DIM)
	# Tabs
	var tabs = HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 4)
	box.add_child(tabs)
	for t in [["relics", "Relics"], ["rewards", "Level rewards"], ["deck", "Starting deck"]]:
		UITheme.tab(ui._add_button(tabs, t[1], _on_champion_tab.bind(id, t[0])), champion_tab == t[0]).custom_minimum_size = Vector2(0, 36)
	box.add_child(_rule())
	var body = VBoxContainer.new()
	body.add_theme_constant_override("separation", 8)
	box.add_child(body)
	match champion_tab:
		"rewards":
			for e in prog().all_rewards(id):
				var got = int(e["level"]) <= lvl
				var r = HBoxContainer.new()
				r.add_theme_constant_override("separation", 12)
				body.add_child(r)
				var lab = ui._add_label(r, "LV %d" % int(e["level"]), 13)
				UITheme.heading(lab, 13, UITheme.GOLD if got else UITheme.FAINT, 1, 800)
				lab.custom_minimum_size.x = 56
				ui._add_label(r, e.get("text", str(e["reward"])), 13, UITheme.TEXT if got else UITheme.DIM).size_flags_horizontal = Control.SIZE_EXPAND_FILL
		"deck":
			var counts = {}
			for cid in db().deck_list(c["starter_deck"]) + b["cards"]:
				counts[cid] = counts.get(cid, 0) + 1
			var ids = counts.keys()
			ids.sort_custom(func(x, y): return [db().cards[x]["cost"], db().cards[x]["name"]] < [db().cards[y]["cost"], db().cards[y]["name"]])
			var flow = HFlowContainer.new()
			flow.add_theme_constant_override("h_separation", 12)
			flow.add_theme_constant_override("v_separation", 10)
			body.add_child(flow)
			for cid in ids:
				var holder = VBoxContainer.new()
				holder.add_theme_constant_override("separation", 0)
				flow.add_child(holder)
				var w = ui._card_widget(holder, ui._card_info(cid), "none", Vector2(96, 132), true, func(): pass, "")
				w.tooltip_text = CardView.card_info(db(), cid)
				var n = ui._add_label(holder, "x%d" % counts[cid], 13)
				UITheme.heading(n, 13, UITheme.GOLD, 1, 800)
				n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_:
			_relic_tab(body, id)

func _on_champion_tab(id, tab):
	champion_tab = tab
	show_champions(id)

func _relic_tab(body, id):
	var slots = prog().loadout(id)
	var slot_row = HBoxContainer.new()
	slot_row.add_theme_constant_override("separation", 12)
	body.add_child(slot_row)
	for i in range(3):
		var panel = PanelContainer.new()
		panel.custom_minimum_size = Vector2(250, 120)
		slot_row.add_child(panel)
		var v = VBoxContainer.new()
		panel.add_child(v)
		UITheme.caption(ui._add_label(v, "SLOT %d" % (i + 1), 12))
		if i >= slots.size():
			ui._add_label(v, "Unlocks at a higher level.", 13, UITheme.FAINT)
			continue
		var pick = OptionButton.new()
		pick.fit_to_longest_item = false
		pick.clip_text = true
		pick.add_item("(empty)")
		pick.set_item_metadata(0, "")
		var options = [""]
		for rid in _relic_ids():
			if rid != slots[i] and prog().why_cannot_equip(id, i, rid) != "":
				continue
			pick.add_item(db().relics[rid]["name"])
			pick.set_item_metadata(pick.item_count - 1, rid)
			options.append(rid)
		pick.select(max(0, options.find(slots[i])))
		pick.item_selected.connect(_on_relic_picked.bind(id, i, pick))
		v.add_child(pick)
		if slots[i] != "":
			var r = db().relics[slots[i]]
			var rrow = HBoxContainer.new()
			rrow.add_theme_constant_override("separation", 8)
			v.add_child(rrow)
			var icon = ui.CardWidget.new()
			icon.custom_minimum_size = Vector2(52, 52)
			icon.setup({"art_only": true, "id": slots[i], "kind": "spell", "art_file": ArtFolder.find("relics", slots[i])})
			icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
			rrow.add_child(icon)
			var rt = ui._add_label(rrow, r["text"], 12, RARITY_COLORS.get(r.get("rarity", "common"), UITheme.TEXT))
			rt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			rt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_builds_section(body, id)
	UITheme.caption(ui._add_label(body, "RELIC INVENTORY", 13))
	if _relic_ids().is_empty():
		ui._add_label(body, "No relics yet. Bosses and some rewards give relics; champion levels unlock signature relics.", 13, UITheme.DIM)
	for rid in _relic_ids():
		var r = db().relics[rid]
		var l = ui._add_label(body, "%s  x%d   -   %s" % [r["name"], int(ui.profile["relics"].get(rid, 0)), r["text"]], 13)
		l.add_theme_color_override("font_color", RARITY_COLORS.get(r.get("rarity", "common"), UITheme.TEXT))

# Saved relic builds: name the current loadout and switch between builds outside an adventure.
func _builds_section(body, id):
	UITheme.caption(ui._add_label(body, "SAVED BUILDS", 13))
	var row = HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	body.add_child(row)
	var name_box = LineEdit.new()
	name_box.placeholder_text = "Build name"
	name_box.custom_minimum_size.x = 220
	name_box.max_length = 30
	row.add_child(name_box)
	ui._add_button(row, "Save current relics", _on_save_build.bind(id, name_box))
	var builds = prog().relic_builds(id)
	if builds.is_empty():
		ui._add_label(body, "No saved builds yet. Equip relics, name the build and save it.", 13, UITheme.DIM)
	for i in range(builds.size()):
		var b = builds[i]
		var line = HBoxContainer.new()
		line.add_theme_constant_override("separation", 8)
		body.add_child(line)
		var names = []
		for rid in b["relics"]:
			if str(rid) != "":
				names.append(db().relics.get(rid, {}).get("name", "(missing relic)"))
		var l = ui._add_label(line, "%s:  %s" % [b["name"], ", ".join(PackedStringArray(names)) if not names.is_empty() else "(no relics)"], 13)
		l.custom_minimum_size.x = 420
		ui._add_button(line, "Equip", _on_apply_build.bind(id, i))
		ui._add_button(line, "Delete", _on_delete_build.bind(id, i))

func _on_save_build(id, name_box):
	ui.message = prog().save_relic_build(id, name_box.text)
	if ui.message == "":
		ui.message = "Build saved."
		ui.saves.save(ui.PROFILE, ui.profile)
	show_champions(id)

func _on_apply_build(id, index):
	var problems = prog().apply_relic_build(id, index)
	ui.message = "Build equipped." if problems.is_empty() else "Equipped what was possible. " + " ".join(PackedStringArray(problems))
	ui.saves.save(ui.PROFILE, ui.profile)
	show_champions(id)

func _on_delete_build(id, index):
	prog().delete_relic_build(id, index)
	ui.saves.save(ui.PROFILE, ui.profile)
	show_champions(id)

func _relic_ids():
	var out = []
	for rid in db().relics:
		if int(ui.profile["relics"].get(rid, 0)) > 0 or ui.profile.get("sandbox", false):
			out.append(rid)
	return out

func _on_relic_picked(index, champ_id, slot, pick):
	var rid = pick.get_item_metadata(index)
	var why = prog().why_cannot_equip(champ_id, slot, rid)
	ui.message = why
	if why == "":
		prog().equip_relic(champ_id, slot, rid)
		ui.saves.save(ui.PROFILE, ui.profile)
	show_champions(champ_id)

# ---------- quests, challenges and achievements ----------
const PERIOD_TITLES = {"daily": "DAILY QUESTS", "weekly": "WEEKLY QUESTS", "monthly": "MONTHLY CHALLENGES"}
var quest_filter = "open"      # achievements shown: "open" or "all"
var achievement_group = "account"   # "account" or "champions"
var achievement_champion = ""  # the champion shown on the Champions tab

func show_quests():
	ui.screen = "quests"
	var g = ui.goals
	var now = ui.local_now()
	if g.refresh(now):
		ui.saves.save(ui.PROFILE, ui.profile)
	var page = _header("Quests")
	# Legend level
	var legend_box = _panel(page)
	var row = HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	legend_box.add_child(row)
	var lvl = g.legend_level()
	UITheme.heading(ui._add_label(row, "LEGEND %d" % lvl, 24), 24, UITheme.GOLD_BRIGHT, 3, 800)
	var col = VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(col)
	var pr = g.legend_progress()
	var bar = ProgressBar.new()
	bar.custom_minimum_size = Vector2(300, 12)
	bar.show_percentage = false
	bar.max_value = max(1, pr[1])
	bar.value = pr[0] if pr[1] > 0 else 1
	col.add_child(bar)
	var next = g.legend_rewards_at(lvl + 1)
	var line = "Max level" if pr[1] == 0 else "%d / %d XP to level %d" % [pr[0], pr[1], lvl + 1]
	if not next.is_empty():
		line += "   -   next reward: " + str(next[0].get("text", ""))
	ui._add_label(col, line, 12, UITheme.DIM)
	var ready = g.claimable_count()
	if ready > 0:
		var all_b = ui._add_button(row, "Claim all (%d)" % ready, _on_claim_all)
		UITheme.primary(all_b)
		all_b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ui._add_label(legend_box, "Legend XP comes from every adventure you finish and from quests. Battles, adventures, modes and tournaments all count.", 12, UITheme.FAINT)
	# Rotating quests
	var cols = HBoxContainer.new()
	cols.add_theme_constant_override("separation", 14)
	page.add_child(cols)
	for period in ["daily", "weekly", "monthly"]:
		var box = _panel(cols, Vector2(0, 0))
		box.get_parent().size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var head = HBoxContainer.new()
		box.add_child(head)
		var t = ui._add_label(head, PERIOD_TITLES[period], 14)
		UITheme.caption(t)
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var when = "new in " + _duration(g.time_left(period, now))
		if g.rerolls_for(period) > 0:
			when += "  -  swaps left: %d" % g.rerolls_left(period)
		ui._add_label(head, when, 11, UITheme.FAINT)
		if g.active(period).is_empty():
			ui._add_label(box, "No quests available.", 13, UITheme.DIM)
		for id in g.active(period):
			_quest_row(box, id, now)
	# Achievements
	var ach_head = HBoxContainer.new()
	ach_head.add_theme_constant_override("separation", 12)
	page.add_child(ach_head)
	var at = ui._add_label(ach_head, "ACHIEVEMENTS", 14)
	UITheme.caption(at)
	var acc = g.achievement_count("account")
	var champs = _achievement_champions()
	var cdone = 0
	var ctotal = 0
	for c in champs:
		var n = g.achievement_count(c)
		cdone += n[0]
		ctotal += n[1]
	for grp in [["account", "Account  %d / %d" % acc], ["champions", "Champions  %d / %d" % [cdone, ctotal]]]:
		UITheme.tab(ui._add_button(ach_head, grp[1], _on_achievement_group.bind(grp[0])), achievement_group == grp[0])
	var spacer = Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ach_head.add_child(spacer)
	for f in [["open", "Not claimed"], ["all", "All"]]:
		UITheme.tab(ui._add_button(ach_head, f[1], _on_quest_filter.bind(f[0])), quest_filter == f[0])
	var group = "account"
	if achievement_group == "champions":
		if not champs.has(achievement_champion):
			achievement_champion = _first_ready_champion(champs)
		group = achievement_champion
		var pick_row = HBoxContainer.new()
		pick_row.add_theme_constant_override("separation", 10)
		page.add_child(pick_row)
		ui._add_label(pick_row, "Champion", 13, UITheme.DIM)
		var pick = OptionButton.new()
		pick.custom_minimum_size.x = 320
		for c in champs:
			var n = g.achievement_count(c)
			var waiting = g.achievements(c).filter(func(x): return g.can_claim(x)).size()
			pick.add_item("%s   %d / %d%s" % [db().champions[c]["name"], n[0], n[1], ("   (%d ready)" % waiting) if waiting > 0 else ""])
			pick.set_item_metadata(pick.item_count - 1, c)
		pick.select(max(0, champs.find(achievement_champion)))
		pick.item_selected.connect(func(i): _on_achievement_champion(pick.get_item_metadata(i)))
		pick_row.add_child(pick)
		if champs.is_empty():
			ui._add_label(page, "Unlock a champion to see their achievements.", 13, UITheme.DIM)
	var scroll = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	page.add_child(scroll)
	var grid = GridContainer.new()
	grid.columns = 3
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 10)
	scroll.add_child(grid)
	var list = g.achievements(group) if group != "" else []
	if quest_filter == "open":
		list = list.filter(func(id): return not g.is_claimed(id))
	# Ready to claim first, then the closest to done.
	var key = func(id): return [not g.can_claim(id), -float(g.progress(id)) / max(1, int(g.quest(id)["target"]))]
	list.sort_custom(func(a, b): return key.call(a) < key.call(b))
	for id in list:
		var cell = _panel(grid, Vector2(390, 0))
		_quest_row(cell, id, now)
	if list.is_empty() and group != "":
		ui._add_label(grid, "Every achievement here is claimed." if quest_filter == "open" else "No achievements.", 13, UITheme.DIM)
	ui.render_count += 1

# Unlocked champions, in roster order, for the Champions achievement tab.
func _achievement_champions():
	var out = []
	for c in db().champions:
		if prog().is_unlocked(c) and not ui.goals.achievements(c).is_empty():
			out.append(c)
	out.sort_custom(func(a, b): return str(db().champions[a]["name"]) < str(db().champions[b]["name"]))
	return out

func _show_champion_achievements(champ):
	achievement_group = "champions"
	achievement_champion = champ
	show_quests()

func _first_ready_champion(champs):
	for c in champs:
		if ui.goals.achievements(c).any(func(x): return ui.goals.can_claim(x)):
			return c
	return champs[0] if not champs.is_empty() else ""

func _quest_row(box, id, now = -1):
	var g = ui.goals
	var q = g.quest(id)
	var row = HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	box.add_child(row)
	var col = VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 2)
	row.add_child(col)
	var name = ui._add_label(col, q["name"], 14)
	UITheme.heading(name, 14, UITheme.GOLD if not g.is_claimed(id) else UITheme.FAINT, 1, 700)
	var text = ui._add_label(col, q["text"], 12, UITheme.TEXT if not g.is_claimed(id) else UITheme.FAINT)
	# Wrapping lets the three quest columns share the screen width.
	for l in [name, text]:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var bar = ProgressBar.new()
	bar.custom_minimum_size = Vector2(160, 8)
	bar.show_percentage = false
	bar.max_value = int(q["target"])
	bar.value = g.progress(id)
	col.add_child(bar)
	ui._add_label(col, "%d / %d   -   %s" % [g.progress(id), int(q["target"]), _reward_text(q.get("reward", {}), q.get("champion", ""))], 11, UITheme.DIM).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var buttons = VBoxContainer.new()
	buttons.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(buttons)
	if g.is_claimed(id):
		ui._add_label(buttons, "CLAIMED", 11, UITheme.FAINT)
	else:
		var b = ui._add_button(buttons, "Claim", _on_claim.bind(id))
		b.disabled = not g.can_claim(id)
		if g.can_claim(id):
			UITheme.primary(b)
		if now >= 0 and g.can_reroll(id, now):
			var swap = ui._add_button(buttons, "Swap", _on_reroll.bind(id))
			swap.tooltip_text = "Replace this quest with another one (%d swap%s left)." % [g.rerolls_left(q["period"]), "" if g.rerolls_left(q["period"]) == 1 else "s"]

const REWARD_NAMES = {"legend_xp": "Legend XP", "fragments": "fragments", "wild_fragments": "wild fragments", "star_crystals": "star crystals",
	"nova_crystals": "Nova crystals", "gemstones": "gemstones", "stardust": "stardust"}

func _reward_text(r, champ):
	var parts = []
	for k in r:
		if k == "relics":
			for rid in r[k]:
				parts.append(db().relics.get(rid, {}).get("name", rid))
		else:
			var label = REWARD_NAMES.get(k, k)
			if k == "fragments" and champ != "":
				label = ui.goals.short_name(db().champions.get(champ, {}).get("name", "")) + " fragments"
			parts.append("%d %s" % [int(r[k]), label])
	return ", ".join(PackedStringArray(parts))

static func _duration(seconds):
	var s = max(0, int(seconds))
	if s >= 86400:
		return "%dd %dh" % [s / 86400, (s % 86400) / 3600]
	return "%dh %dm" % [s / 3600, (s % 3600) / 60]

func _on_quest_filter(f):
	quest_filter = f
	show_quests()

func _on_achievement_group(grp):
	achievement_group = grp
	show_quests()

func _on_achievement_champion(champ):
	achievement_champion = champ
	show_quests()

func _on_claim(id):
	var levels = ui.goals.claim(id)
	ui.sfx("reward")
	ui.message = "Claimed %s." % ui.goals.quest(id)["name"]
	if not levels.is_empty():
		ui.message += "  Legend level %d!" % int(levels[-1])
	ui.saves.save(ui.PROFILE, ui.profile)
	show_quests()

func _on_claim_all():
	var out = ui.goals.claim_all()
	if not out["claimed"].is_empty():
		ui.sfx("reward")
		ui.message = "Claimed %d reward%s." % [out["claimed"].size(), "" if out["claimed"].size() == 1 else "s"]
		if not out["legend_levels"].is_empty():
			ui.message += "  Legend level %d!" % int(out["legend_levels"][-1])
	ui.saves.save(ui.PROFILE, ui.profile)
	show_quests()

func _on_reroll(id):
	var new_id = ui.goals.reroll(id, ui.local_now())
	if new_id != "":
		ui.sfx("click")
		ui.message = "Swapped for %s." % ui.goals.quest(new_id)["name"]
		ui.saves.save(ui.PROFILE, ui.profile)
	show_quests()

# ---------- single battles ----------
var battles_tab = "local"
var local = null
var sim_screen = null
var history_screen = null
var tournament_screen = null

func tournament():
	if tournament_screen == null:
		tournament_screen = TournamentScreen.new(ui)
	return tournament_screen

func show_battles():
	ui.screen = "battles"
	var page = _header("Battles")
	var tabs = HBoxContainer.new()
	page.add_child(tabs)
	for t in [["local", "Play local"], ["sim", "Simulation"], ["tournament", "Tournament"], ["history", "History"], ["set", "Set battles"]]:
		UITheme.tab(ui._add_button(tabs, t[1], func(): battles_tab = t[0]; show_battles()), battles_tab == t[0]).custom_minimum_size = Vector2(0, 36)
	if battles_tab == "local":
		if local == null:
			local = LocalScreen.new(ui)
		local.show(page)
		ui.render_count += 1
		return
	if battles_tab == "history":
		if history_screen == null:
			history_screen = HistoryScreen.new(ui)
		history_screen.show(page)
		ui.render_count += 1
		return
	if battles_tab == "tournament":
		tournament().show(page)
		ui.render_count += 1
		return
	if battles_tab == "sim":
		if sim_screen == null:
			sim_screen = SimScreen.new(ui)
		sim_screen.show(page)
		ui.render_count += 1
		return
	var scroll = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	page.add_child(scroll)
	var grid = GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 14)
	scroll.add_child(grid)
	var ids = db().encounters.keys()
	ids.sort()
	ids.reverse()
	for id in ids:
		var enc = db().encounters[id]
		var mine = db().decks[enc["player"]["deck"]] if db().decks.has(enc["player"].get("deck", "")) else {"name": "Custom"}
		var theirs = db().decks[enc["enemy"]["deck"]] if db().decks.has(enc["enemy"].get("deck", "")) else {"name": "Custom"}
		var panel = PanelContainer.new()
		panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(panel)
		var row = HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		panel.add_child(row)
		var art = ui.CardWidget.new()
		art.custom_minimum_size = Vector2(110, 110)
		art.setup({"art_only": true, "id": id, "kind": "spell"})
		art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(art)
		var col = VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(col)
		var t = ui._add_label(col, enc["name"].to_upper(), 17)
		UITheme.heading(t, 17, UITheme.GOLD, 2, 700)
		t.clip_text = true
		ui._add_label(col, "%s  vs  %s" % [mine["name"], theirs["name"]], 12, UITheme.DIM)
		ui._add_label(col, enc.get("description", ""), 12)
		var go = ui._add_button(row, "Fight", ui.start_game.bind(id))
		UITheme.primary(go)
		go.custom_minimum_size = Vector2(90, 40)
		go.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ui.render_count += 1

# ---------- tutorial ----------
func show_tutorials():
	ui.screen = "tutorials"
	var page = _header("Tutorial")
	ui._add_label(page, "Short lessons with a guide at your side. Each one is a small battle; the tips move on as you play.", 14, UITheme.DIM)
	var done = ui.profile.get("tutorials", {})
	var all = ui.Tutorial.lessons()
	var grid = GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 14)
	page.add_child(grid)
	for i in range(all.size()):
		var l = all[i]
		var panel = PanelContainer.new()
		panel.custom_minimum_size = Vector2(600, 96)
		grid.add_child(panel)
		var row = HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		panel.add_child(row)
		var num = ui._add_label(row, str(i + 1), 34)
		UITheme.heading(num, 34, UITheme.GOLD if done.has(l["id"]) else UITheme.DIM, 0, 800)
		num.custom_minimum_size.x = 40
		num.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var col = VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(col)
		var t = ui._add_label(col, str(l["name"]).to_upper(), 17)
		UITheme.heading(t, 17, UITheme.GOLD, 2, 700)
		ui._add_label(col, str(l.get("description", "")), 13, UITheme.DIM)
		if done.has(l["id"]):
			ui._add_label(col, "Done", 12, UITheme.GOOD)
		var go = ui._add_button(row, "Play" if not done.has(l["id"]) else "Again", ui.start_tutorial.bind(l["id"]))
		if not done.has(l["id"]):
			UITheme.primary(go)
		go.custom_minimum_size = Vector2(100, 40)
		go.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ui.render_count += 1

# ---------- constellation ----------
func show_constellation(champ_id):
	ui.screen = "constellation"
	selected_champion = champ_id
	var c = db().champions[champ_id]
	var page = _header("%s  -  Constellation" % c["name"])
	var row = HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	page.add_child(row)
	var const_id = prog().active_constellation(champ_id)
	var pick = OptionButton.new()
	pick.custom_minimum_size.x = 260
	pick.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var ids = prog().constellations_for(champ_id)
	for i in range(ids.size()):
		pick.add_item(db().constellations[ids[i]]["name"])
		pick.set_item_metadata(i, ids[i])
	pick.select(max(0, ids.find(const_id)))
	pick.item_selected.connect(_on_variant.bind(champ_id, pick))
	pick.disabled = ui.saves.load_run(ui.PROFILE) != null
	row.add_child(pick)
	if pick.disabled:
		ui._add_label(row, "Finish or abandon your adventure to switch variants.", 13, UITheme.DIM).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ui._add_label(page, _currency_line(champ_id), 13, UITheme.DIM)
	var cols = HBoxContainer.new()
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_theme_constant_override("separation", 14)
	page.add_child(cols)
	var scroll = ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_child(scroll)
	var detail_box = _panel(cols, Vector2(320, 0))
	UITheme.caption(ui._add_label(detail_box, "STAR DETAILS", 13))
	var detail = ui._add_label(detail_box, "Hover over a star. Click a glowing star to unlock it.", 14)
	if const_id == "":
		ui._add_label(page, "This champion has no constellation yet.")
		ui.render_count += 1
		return
	var view = MapView.new()
	scroll.add_child(view)
	var size = Vector2(130, 100)
	var centers = {}
	var extent = Vector2.ZERO
	for n in db().constellations[const_id]["nodes"]:
		var pos = Vector2(10 + int(n["x"]) * 140, 10 + int(n["y"]) * 118)
		centers[n["id"]] = pos + Vector2(size.x / 2, 36)
		extent = extent.max(pos + size + Vector2(10, 10))
	view.custom_minimum_size = extent
	for n in db().constellations[const_id]["nodes"]:
		for req in n.get("requires", []):
			var lit = prog().node_unlocked(const_id, req) and prog().node_unlocked(const_id, n["id"])
			view.lines.append([centers[req], centers[n["id"]], UITheme.GOLD if lit else Color(0.45, 0.52, 0.85, 0.5), 3.0 if lit else 1.5])
	for n in db().constellations[const_id]["nodes"]:
		var open = prog().node_unlocked(const_id, n["id"])
		var why = prog().why_cannot_unlock(const_id, n["id"])
		var b = NodeButton.new()
		var star = n["kind"] == "star"
		var parts = n["name"].split(": ", true, 1)
		b.setup("star" if star else "bonus", "done" if open else ("open" if why == "" else "locked"), parts[0],
			parts[1] if parts.size() > 1 else "", 28.0 if star else 22.0)
		b.position = centers[n["id"]] - b.center()
		b.pressed.connect(_on_star.bind(champ_id, const_id, n["id"]))
		b.mouse_entered.connect(func(): detail.text = _star_text(const_id, n))
		view.add_child(b)
	view.queue_redraw()
	ui.render_count += 1

func _currency_line(champ_id):
	var parts = []
	for name in ["fragments", "wild_fragments", "star_crystals", "nova_crystals", "gemstones", "stardust"]:
		parts.append("%s %d" % [CURRENCY_NAMES[name], prog().currency(prog().currency_key(champ_id, name))])
	return "   |   ".join(PackedStringArray(parts))

func _star_text(const_id, n):
	var lines = [n["name"]]
	var e = n.get("effect", {})
	for pw in e.get("powers", []):
		var src = db().ability_source(pw)
		lines.append("Power: %s - %s" % [src["name"], src["text"]])
	var labels = {"max_nexus": "+%d starting Nexus health", "start_gold": "+%d starting gold", "heal_bonus": "Healers restore %d more",
		"relic_slots": "+%d relic slot"}
	for key in labels:
		if int(e.get(key, 0)) > 0:
			lines.append(labels[key] % int(e[key]))
	for cid in e.get("cards", []):
		lines.append("Adds %s to the starting deck" % db().cards[cid]["name"])
	if n.has("replaces"):
		lines.append("Replaces the power of %s." % prog().const_node(const_id, n["replaces"])["name"])
	var cost = []
	for k in n.get("cost", {}):
		cost.append("%d %s" % [int(n["cost"][k]), CURRENCY_NAMES.get(k, k).to_lower()])
	lines.append("Cost: " + (", ".join(PackedStringArray(cost)) if not cost.is_empty() else "free"))
	var why = prog().why_cannot_unlock(const_id, n["id"])
	lines.append("UNLOCKED" if prog().node_unlocked(const_id, n["id"]) else ("Available" if why == "" else why))
	return CardView.join_lines(lines, "\n\n")

func _on_star(champ_id, const_id, node_id):
	var why = prog().why_cannot_unlock(const_id, node_id)
	ui.message = why
	if why == "":
		prog().unlock_node(const_id, node_id)
		ui.saves.save(ui.PROFILE, ui.profile)
		ui.message = "Unlocked " + prog().const_node(const_id, node_id)["name"] + "."
	show_constellation(champ_id)

func _on_variant(index, champ_id, pick):
	prog().set_active_constellation(champ_id, pick.get_item_metadata(index))
	ui.saves.save(ui.PROFILE, ui.profile)
	show_constellation(champ_id)

# ---------- settings ----------
const SPEEDS = {"slow": "Slow", "normal": "Normal", "fast": "Fast"}
const AI_LEVELS = {"easy": "Easy", "normal": "Normal", "hard": "Hard"}
const PACES = {"instant": "Instant", "fast": "Fast", "normal": "Normal", "slow": "Slow"}

func show_settings():
	ui.screen = "settings"
	var page = _header("Settings")
	var settings = ui.profile.get("settings", {})
	ui.profile["settings"] = settings
	var scroll = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	page.add_child(scroll)
	settings_scroll = scroll
	var keep = settings_scroll_y
	scroll.get_v_scroll_bar().value_changed.connect(func(y): settings_scroll_y = y)
	_restore_scroll.call_deferred(weakref(scroll), keep)
	var v = VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 10)
	scroll.add_child(v)
	UITheme.caption(ui._add_label(v, "POWER FANTASY", 13))
	ui._add_label(v, "How mighty your champions and their cards are in adventures and encounters. Enemies grow too, so fights stay a challenge. A battle in progress keeps its level.", 13, UITheme.DIM)
	var pf_grid = GridContainer.new()
	pf_grid.columns = 3
	pf_grid.add_theme_constant_override("h_separation", 12)
	pf_grid.add_theme_constant_override("v_separation", 12)
	v.add_child(pf_grid)
	var pf_now = ui.power_fantasy()
	for id in PowerFantasy.ordered(db()):
		var lvl = db().power_levels[id]
		var pb = Button.new()
		pb.toggle_mode = true
		pb.button_pressed = id == pf_now
		pb.alignment = HORIZONTAL_ALIGNMENT_LEFT
		pb.text = "%s\n%s" % [lvl.get("name", id), PowerFantasy.summary(db(), id)]
		pb.tooltip_text = lvl.get("description", "")
		pb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		UITheme.chip(pb, id == pf_now)
		pb.custom_minimum_size = Vector2(360, 96)
		pb.pressed.connect(set_setting.bind("power_fantasy", id))
		pf_grid.add_child(pb)
	UITheme.caption(ui._add_label(v, "REWARD PROFILE", 13))
	ui._add_label(v, "How much adventures pay out in fragments, crystals, gemstones and stardust. Make your own in the studio's Rewards tab.", 13, UITheme.DIM)
	var grid = GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	v.add_child(grid)
	var current = ui.progression.economy().get("id", "")
	var ids = db().economy.keys()
	ids.sort()
	for id in ids:
		var eco = db().economy[id]
		var b = Button.new()
		b.toggle_mode = true
		b.button_pressed = id == current
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.text = "%s\n%s" % [eco.get("name", id), economy_summary(eco)]
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		UITheme.chip(b, id == current)
		b.custom_minimum_size = Vector2(360, 84)
		b.pressed.connect(set_economy.bind(id))
		grid.add_child(b)
	UITheme.caption(ui._add_label(v, "BATTLES", 13))
	var speed_row = HBoxContainer.new()
	speed_row.add_theme_constant_override("separation", 8)
	v.add_child(speed_row)
	ui._add_label(speed_row, "Sandbox replay pace", 14).custom_minimum_size.x = 220
	for key in SPEEDS:
		var sb = ui._add_button(speed_row, SPEEDS[key], set_setting.bind("speed", key))
		UITheme.chip(sb, settings.get("speed", "normal") == key)
	var ai_row = HBoxContainer.new()
	ai_row.add_theme_constant_override("separation", 8)
	v.add_child(ai_row)
	ui._add_label(ai_row, "Enemy AI", 14).custom_minimum_size.x = 220
	for key in AI_LEVELS:
		var ab = ui._add_button(ai_row, AI_LEVELS[key], set_setting.bind("ai_difficulty", key))
		UITheme.chip(ab, settings.get("ai_difficulty", "normal") == key)
	ui._add_label(v, "Easy sometimes misses plays and blocks. Hard tries its best moves ahead before it acts. Some battles set their own level.", 12, UITheme.DIM)
	var pace_row = HBoxContainer.new()
	pace_row.add_theme_constant_override("separation", 8)
	v.add_child(pace_row)
	ui._add_label(pace_row, "Enemy turns", 14).custom_minimum_size.x = 220
	for key in PACES:
		var pb = ui._add_button(pace_row, PACES[key], set_setting.bind("enemy_pace", key))
		UITheme.chip(pb, settings.get("enemy_pace", "normal") == key)
	var fx_row = HBoxContainer.new()
	fx_row.add_theme_constant_override("separation", 6)
	v.add_child(fx_row)
	ui._add_label(fx_row, "Battle effects", 14).custom_minimum_size.x = 220
	for key in [["full", "Full"], ["reduced", "Reduced"], ["off", "Off"]]:
		UITheme.chip(ui._add_button(fx_row, key[1], set_setting.bind("effects", key[0])), settings.get("effects", "full") == key[0])
	for opt in [["auto_pass", "Auto pass", "Pass for me when I can't play a card or attack (blocking is always mine to choose)."],
			["undo_in_runs", "Undo in adventures", "Allow Undo and Redo in adventure battles too. Free battles always have them."]]:
		var row = HBoxContainer.new()
		v.add_child(row)
		ui._add_label(row, opt[1], 14).custom_minimum_size.x = 220
		var cb = CheckBox.new()
		cb.button_pressed = settings.get(opt[0], false)
		cb.toggled.connect(func(on): set_setting(opt[0], on))
		row.add_child(cb)
		ui._add_label(row, opt[2], 12, UITheme.DIM).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_accessibility_section(v, settings)
	_controls_section(v)
	UITheme.caption(ui._add_label(v, "SOUND", 13))
	var mute_row = HBoxContainer.new()
	v.add_child(mute_row)
	ui._add_label(mute_row, "Sound on", 14).custom_minimum_size.x = 220
	var mute = CheckBox.new()
	mute.button_pressed = not settings.get("muted", false)
	mute.toggled.connect(func(on): set_setting("muted", not on))
	mute_row.add_child(mute)
	for opt in [["sfx_volume", "Effects volume", 70], ["music_volume", "Music volume", 40]]:
		var row = HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		v.add_child(row)
		ui._add_label(row, opt[1], 14).custom_minimum_size.x = 220
		var slider = HSlider.new()
		slider.min_value = 0
		slider.max_value = 100
		slider.step = 5
		slider.value = int(settings.get(opt[0], opt[2]))
		slider.custom_minimum_size = Vector2(260, 24)
		slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(slider)
		var val = ui._add_label(row, "%d" % int(slider.value) if slider.value > 0 else "Off", 13, UITheme.DIM)
		slider.value_changed.connect(func(x):
			ui.profile["settings"][opt[0]] = int(x)
			val.text = "%d" % int(x) if x > 0 else "Off"
			ui.save_profile()
			ui.apply_settings())
		slider.drag_ended.connect(func(_c): if opt[0] == "sfx_volume": ui.sound.play("summon"))
	var music_row = HBoxContainer.new()
	music_row.add_theme_constant_override("separation", 8)
	v.add_child(music_row)
	var tracks = ui.music_lib.credits().size() if ui.music_lib != null else 0
	ui._add_label(music_row, ("%d music tracks and the sound effects are all free to use (see Credits)." % tracks) if tracks > 0
		else "No music files found, so the game plays its own generated music.", 12, UITheme.DIM)
	ui._add_button(music_row, "Credits", show_credits)
	UITheme.caption(ui._add_label(v, "ART", 13))
	var counts = ArtFolder.count()
	var total = 0
	for k in counts:
		total += counts[k]
	ui._add_label(v, ("%d pictures found (%d cards, %d relics, %d powers, %d items, %d adventures, %d keyword icons, %d backgrounds). " % [total, counts["cards"], counts["relics"], counts["powers"], counts["items"], counts["adventures"], counts["keywords"], counts["backgrounds"]] if total > 0 else "No pictures yet. ")
		+ "Pictures named after a card, relic, power or adventure in the art folder replace the drawn art. The art kit lists every name and a prompt for each.", 12, UITheme.DIM)
	var art_row = HBoxContainer.new()
	art_row.add_theme_constant_override("separation", 8)
	v.add_child(art_row)
	ui._add_button(art_row, "Open art folder", open_art_folder).tooltip_text = ProjectSettings.globalize_path(ArtFolder.main_folder())
	ui._add_button(art_row, "Reload art", reload_art).tooltip_text = "Look for new pictures without restarting"
	var bg_row = HBoxContainer.new()
	v.add_child(bg_row)
	ui._add_label(bg_row, "Painted backgrounds", 14).custom_minimum_size.x = 220
	var bg = CheckBox.new()
	bg.button_pressed = settings.get("backgrounds", true)
	bg.toggled.connect(func(on):
		set_setting("backgrounds", on)
		ui.update_backdrop())
	bg_row.add_child(bg)
	ui._add_label(bg_row, "Painted scenes behind menus, maps and battles, chosen by adventure and region. Off shows the starfield only.", 12, UITheme.DIM).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UITheme.caption(ui._add_label(v, "DISPLAY", 13))
	var fs_row = HBoxContainer.new()
	v.add_child(fs_row)
	ui._add_label(fs_row, "Full screen", 14).custom_minimum_size.x = 220
	var fs = CheckBox.new()
	fs.button_pressed = settings.get("fullscreen", false)
	fs.toggled.connect(func(on): set_setting("fullscreen", on))
	fs_row.add_child(fs)
	ui.render_count += 1

# ---------- credits ----------
# Everyone whose work ships with the game: the music (from the loaded music content, packs included).
func show_credits():
	ui.screen = "credits"
	var page = _header("Credits")
	var scroll = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	page.add_child(scroll)
	var v = VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 6)
	scroll.add_child(v)
	UITheme.caption(ui._add_label(v, "MUSIC", 13))
	var lines = credit_lines()
	if lines.is_empty():
		ui._add_label(v, "No music tracks are loaded.", 13, UITheme.DIM)
	ui._add_label(v, "Every track is free to use. CC0 tracks need no credit, but these composers deserve one. Thank you!", 12, UITheme.DIM)
	for line in lines:
		var row = VBoxContainer.new()
		row.add_theme_constant_override("separation", 0)
		v.add_child(row)
		ui._add_label(row, line[0], 15, UITheme.TEXT)
		ui._add_label(row, line[1], 12, UITheme.DIM)
	UITheme.caption(ui._add_label(v, "SOUND EFFECTS", 13))
	ui._add_label(v, "From these free CC0 sound packs, trimmed and levelled for the game. Anything else you hear is made by the game's own code.", 12, UITheme.DIM)
	for line in sfx_credit_lines():
		var row = VBoxContainer.new()
		row.add_theme_constant_override("separation", 0)
		v.add_child(row)
		ui._add_label(row, line[0], 15, UITheme.TEXT)
		ui._add_label(row, line[1], 12, UITheme.DIM)
	UITheme.caption(ui._add_label(v, "ART", 13))
	ui._add_label(v, "Card, relic, power and adventure pictures were made for this game. Font: Cinzel, SIL Open Font License.", 12, UITheme.DIM)
	UITheme.caption(ui._add_label(v, "BACKGROUNDS", 13))
	ui._add_label(v, "Screen backgrounds, listed with where they show. Original ones were made for this game; any found art says its licence and source.", 12, UITheme.DIM)
	for line in background_credit_lines():
		var row = VBoxContainer.new()
		row.add_theme_constant_override("separation", 0)
		v.add_child(row)
		ui._add_label(row, line[0], 15, UITheme.TEXT)
		ui._add_label(row, line[1], 12, UITheme.DIM)
	ui.render_count += 1

# [title line, detail line] for each music piece: "Title - Author", "Licence - used for - source".
func credit_lines():
	var out = []
	if ui.music_lib == null:
		return out
	for c in ui.music_lib.credits():
		var uses = ", ".join(PackedStringArray(c["used_for"].map(func(u): return str(u).replace("_", " "))))
		var bits = [str(c["license"])]
		if uses != "":
			bits.append(uses)
		if str(c["source_url"]) != "":
			bits.append(str(c["source_url"]))
		out.append(["%s  -  %s" % [c["name"], c["author"]], "   -   ".join(PackedStringArray(bits))])
	return out

# [title line, detail line] for each painted background (assets/backgrounds/backgrounds.json).
func background_credit_lines():
	return ui.backgrounds.credit_lines() if ui.backgrounds != null else []

# [title line, detail line] for each sound pack in assets/sfx/sfx.json.
func sfx_credit_lines():
	var out = []
	for c in ui.Sound.manifest().get("credits", []):
		out.append(["%s  -  %s" % [c.get("title", ""), c.get("author", "")], "%s   -   %s   -   %s" % [c.get("license", ""),
			", ".join(PackedStringArray(c.get("used_for", []))), c.get("source_url", "")]])
	return out

# "x1 - win: 10 fragments, 15 gemstones - per battle: 2 fragments"
static func economy_summary(eco):
	var parts = ["x%d" % int(eco.get("multiplier", 1))]
	var win = eco.get("default_rewards", {}).get("win", {})
	var bits = []
	for k in win:
		if k != "relics":
			bits.append("%d %s" % [int(win[k]), k.replace("_", " ")])
	if not bits.is_empty():
		parts.append("win: " + ", ".join(PackedStringArray(bits)))
	var per = eco.get("per_battle_win", {})
	if not per.is_empty():
		var pb = []
		for k in per:
			pb.append("%d %s" % [int(per[k]), k.replace("_", " ")])
		parts.append("per battle: " + ", ".join(PackedStringArray(pb)))
	return "  -  ".join(PackedStringArray(parts))

func set_economy(id):
	set_setting("economy", id)

func open_art_folder():
	var root = ArtFolder.main_folder()
	ArtFolder.make_folders(root)
	OS.shell_open(ProjectSettings.globalize_path(root))

func reload_art():
	ArtFolder.reset()
	ui.CardWidget._textures = {}
	ui.message = "Art reloaded."
	show_settings()

# ---------- accessibility and controls ----------
var settings_scroll = null
var settings_scroll_y = 0.0
const TEXT_SIZES = [["normal", "Normal"], ["large", "Large"], ["larger", "Larger"]]

func _restore_scroll(ref, y):
	var scroll = ref.get_ref()
	if scroll != null:
		scroll.scroll_vertical = int(y)

func _setting_row(v, label):
	var row = HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	v.add_child(row)
	ui._add_label(row, label, 14).custom_minimum_size.x = 220
	return row

func _accessibility_section(v, settings):
	UITheme.caption(ui._add_label(v, "ACCESSIBILITY", 13))
	var size_row = _setting_row(v, "Card text size")
	for opt in TEXT_SIZES:
		UITheme.chip(ui._add_button(size_row, opt[1], set_setting.bind("text_size", opt[0])), str(settings.get("text_size", "normal")) == opt[0])
	for opt in [["colour_safe", "Colour-blind safe colours", "Blue and orange instead of green and red for playable cards, gains and losses. Spell speeds also have their own symbols."],
			["reduced_motion", "Reduce motion", "No card lunges, fly-ins, shakes or hover zooms. Flashes and fades stay so you can follow the battle."]]:
		var row = _setting_row(v, opt[1])
		var cb = CheckBox.new()
		cb.button_pressed = settings.get(opt[0], false)
		cb.toggled.connect(func(on): set_setting(opt[0], on))
		row.add_child(cb)
		ui._add_label(row, opt[2], 12, UITheme.DIM).size_flags_horizontal = Control.SIZE_EXPAND_FILL

func _controls_section(v):
	UITheme.caption(ui._add_label(v, "CONTROLS", 13))
	ui._add_label(v, "Keyboard shortcuts in battle. Click a key to change it, then press the new key (Escape keeps the old one).", 12, UITheme.DIM)
	var grid = GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 6)
	v.add_child(grid)
	var all = KeyBindings.bindings(ui.profile["settings"])
	for a in KeyBindings.ACTIONS:
		var name = ui._add_label(grid, a[1], 13)
		name.custom_minimum_size.x = 300
		name.autowrap_mode = TextServer.AUTOWRAP_OFF
		var b = Button.new()
		b.text = "Press a key..." if ui.key_capture == a[0] else KeyBindings.label(all[a[0]])
		b.custom_minimum_size = Vector2(140, 30)
		b.pressed.connect(capture_key.bind(a[0]))
		UITheme.chip(b, ui.key_capture == a[0])
		grid.add_child(b)
	var reset = ui._add_button(v, "Reset keys", reset_keys)
	reset.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN

func capture_key(id):
	ui.key_capture = id
	show_settings()

func reset_keys():
	KeyBindings.reset(ui.profile["settings"])
	ui.key_capture = ""
	ui.save_profile()
	show_settings()

func set_setting(key, value):
	ui.profile["settings"][key] = value
	ui.save_profile()
	ui.apply_settings()
	show_settings()
