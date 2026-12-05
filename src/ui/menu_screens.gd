extends RefCounted
const KeyBindings = preload("res://src/ui/key_bindings.gd")
const CardLibrary = preload("res://src/content/card_library.gd")
# Main menu, adventure selection, champion collection (levels, rewards, relic loadouts) and single battles.
const UITheme = preload("res://src/ui/ui_theme.gd")
const GameInfo = preload("res://src/game_info.gd")
const LOGO_WORDMARK = "res://assets/logo/wordmark.png"
const ChampionFilters = preload("res://src/content/champion_filters.gd")
const LazyList = preload("res://src/ui/lazy_list.gd")
# Screens loaded the first time they open, so start-up does not compile them (see main.gd STUDIO_SCREEN).
const SIM_SCREEN = "res://src/ui/sim_screen.gd"
const TOURNAMENT_SCREEN = "res://src/ui/tournament_screen.gd"
const CODEX_SCREEN = "res://src/ui/codex_screen.gd"
const HISTORY_SCREEN = "res://src/ui/history_screen.gd"
const RUN_HISTORY_SCREEN = "res://src/ui/run_history_screen.gd"
const COSMETICS_SCREEN = "res://src/ui/cosmetics_screen.gd"
const CACHE_SCREEN = "res://src/ui/cache_screen.gd"
const SETTINGS_SCREEN = "res://src/ui/settings_screen.gd"
const CardView = preload("res://src/ui/card_view.gd")
const MapView = preload("res://src/ui/map_view.gd")
const NodeButton = preload("res://src/ui/node_button.gd")
const LocalScreen = preload("res://src/ui/local_screen.gd")
const ArtTile = preload("res://src/ui/art_tile.gd")
const ArtBanner = preload("res://src/ui/art_banner.gd")
const ArtFolder = preload("res://src/content/art_folder.gd")
const PowerFantasy = preload("res://src/engine/power_fantasy.gd")
const RelicRanks = preload("res://src/progression/relic_ranks.gd")
const Journeys = preload("res://src/progression/journeys.gd")
const Marks = preload("res://src/progression/marks.gd")
const RelicSets = preload("res://src/content/relic_sets.gd")
const RunExtras = preload("res://src/adventure/run_extras.gd")
const StatIcon = preload("res://src/ui/stat_icon.gd")
const ChampionGuide = preload("res://src/content/champion_guide.gd")
const TouchInput = preload("res://src/ui/touch_input.gd")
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
	# the title bar: a dark strip across the screen with a gold hairline under it
	var strip = PanelContainer.new()
	strip.name = "TitleBar"
	strip.add_theme_stylebox_override("panel", UITheme.title_bar())
	page.add_child(strip)
	var top = HBoxContainer.new()
	top.add_theme_constant_override("separation", 22)
	strip.add_child(top)
	if back:
		var b = ui._add_button(top, "Back", ui.show_menu if back_to == null else back_to)
		UITheme.back(b)
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var t = ui._add_label(top, title.to_upper(), 30, UITheme.GOLD)
	UITheme.heading(t, 28, UITheme.GOLD, 5, 700)
	t.autowrap_mode = TextServer.AUTOWRAP_OFF
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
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
	b.custom_minimum_size = Vector2(460, 30)
	var f = UITheme.display(700, 4)
	if f != null:
		b.add_theme_font_override("font", f)
	b.add_theme_font_size_override("font_size", 21)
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
	_title_logo(left)
	var sub = ui._add_label(left, GameInfo.TAGLINE, 15)
	UITheme.heading(sub, 15, Color("#9aa3c8"), 6, 600)
	var spacer = Control.new()
	spacer.custom_minimum_size.y = 18
	left.add_child(spacer)
	var col = VBoxContainer.new()
	col.add_theme_constant_override("separation", 0)
	left.add_child(col)
	var saved = ui.saves.load_run(ui.PROFILE)
	if saved == null and wants_tutorial_offer():
		_tutorial_offer(page)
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
	var lesson_ids = ui.Tutorial.lessons().map(func(l): return l["id"])
	if not ui.Tutorial.guided().is_empty():
		lesson_ids.append(ui.Tutorial.guided()["id"])
	var lessons_done = lesson_ids.filter(func(id): return ui.profile.get("tutorials", {}).has(id)).size()
	var lesson_count = lesson_ids.size()
	_menu_item(col, "TUTORIAL", "" if lessons_done == 0 or lessons_done >= lesson_count else "%d of %d lessons done" % [lessons_done, lesson_count],
		show_tutorials, "A guided first adventure, and short lessons: summoning, attacking, blocking, spells, champions and a first battle")
	_menu_item(col, "CODEX", "", show_codex, "Every card, keyword, relic, power, boss and region, with lore and where to find each one")
	_menu_item(col, "CHAMPIONS", "", show_champions, "Levels, constellations, relics and loadouts")
	_menu_item(col, "CARDS", "", ui.show_cards, "Every card with filters, and the deckbuilder for your own decks")
	var ready = ui.goals.claimable_count() if ui.goals != null else 0
	var looks = ui.cosmetics().unseen().size() if ui.cosmetics() != null else 0
	_menu_item(col, "QUESTS", "Legend %d%s%s" % [ui.goals.legend_level() if ui.goals != null else 1, ("  -  %d ready to claim" % ready) if ready > 0 else "",
		("  -  %d new cosmetic%s" % [looks, "" if looks == 1 else "s"]) if looks > 0 else ""],
		show_quests, "Legend level, daily, weekly and monthly quests, achievements and the cosmetics they unlock")
	_menu_item(col, "CACHE", _cache_caption(), show_cache, "The Weekly Cache: it fills as you play this week and opens when the week turns over")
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
	stats.autowrap_mode = TextServer.AUTOWRAP_OFF
	_pin_bottom(stats, 56)
	var mark = ui._add_label(page, "%s  %s" % [GameInfo.NAME.to_upper(), ui.VERSION], 12)
	UITheme.heading(mark, 12, UITheme.FAINT, 5, 600)
	mark.autowrap_mode = TextServer.AUTOWRAP_OFF
	_pin_bottom(mark, 1000)
	var cr = ui._add_button(page, "Credits", show_credits)
	cr.flat = true
	cr.add_theme_font_size_override("font_size", 12)
	cr.add_theme_color_override("font_color", UITheme.FAINT)
	_pin_bottom(cr, 860)
	ui.render_count += 1

# Sits a footer control on the bottom edge of its parent, however tall the screen is (phones keep the bottom
# edge clear of rounded corners, so the page is shorter there).
func _pin_bottom(c, x):
	c.anchor_top = 1.0
	c.anchor_bottom = 1.0
	c.offset_left = x
	c.offset_right = x
	c.offset_top = 0
	c.offset_bottom = 0
	c.grow_horizontal = Control.GROW_DIRECTION_END   # grows right and up to its own size from that corner
	c.grow_vertical = Control.GROW_DIRECTION_BEGIN

# ---------- codex ----------
var codex_screen = null

func show_codex():
	if codex_screen == null:
		codex_screen = load(CODEX_SCREEN).new(ui)
	codex_screen.show()

# ---------- weekly cache ----------
var cache_screen = null

func show_cache():
	if cache_screen == null:
		cache_screen = load(CACHE_SCREEN).new(ui, self)
	cache_screen.show()

func _cache_caption():
	if ui.goals == null:
		return ""
	var v = ui.vault()
	v.refresh(ui.local_now())
	var waiting = v.sealed().size() + v.pending().size()
	if waiting > 0:
		return "%d ready to open" % waiting
	return "Tier %d  -  %d embers" % [v.tier(), v.points()] if v.points() > 0 else ""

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
	# a grid of picture tiles, three across: click one to choose a champion for it
	var list = GridContainer.new()
	list.columns = 3
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("h_separation", 14)
	list.add_theme_constant_override("v_separation", 14)
	scroll.add_child(list)
	for id in adventure_order():
		var adv = db().adventures[id]
		var why = prog().why_adventure_locked(id)
		var diff = int(adv.get("difficulty", 1))
		var done = int(ui.profile["adventures"]["completed"].get(id, 0))
		var tile = ArtTile.new()
		tile.name = "Adventure_" + id.replace(":", "_")
		tile.custom_minimum_size = Vector2(392, 220)
		tile.stars = diff
		tile.star_total = max(3, diff)
		tile.locked_reason = why
		if adv.get("nightmare", false):
			tile.tag = "NIGHTMARE"
			tile.tag_color = Color(1.0, 0.45, 0.5)
			tile.title_color = Color(1.0, 0.62, 0.62)
		elif adv.has("region"):
			tile.tag = str(adv["region"])
		var count = "%d champions can go" % db().adventure_champions(adv).size()
		var record = "Completed %d time(s)" % done if done > 0 else "Not completed yet"
		var secret_total = adv.get("nodes", []).filter(func(n): return n.get("type", "") == "boss" and n.has("secret")).size()
		if secret_total > 0:
			record += "  -  secret bosses %d of %d" % [min(secret_total, prog().secrets_beaten(id).size()), secret_total]
		if prog().best_heat(id) > 0:
			record += "  -  best heat %d" % prog().best_heat(id)
		tile.setup(adv["name"].to_upper(), [adv.get("description", ""), "%s  -  %s" % [record, count]], ArtFolder.find("adventures", id))
		tile.tooltip_text = adv.get("description", "") if why == "" else "Locked: " + why
		if why == "":
			tile.pressed.connect(show_adventure_champions.bind(id))
			tile.pressed.connect(ui._click)
		else:
			tile.disabled = true
		list.add_child(tile)
	ui.render_count += 1

func _adventure_tabs(page, active):
	var tabs = HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 6)
	page.add_child(tabs)
	UITheme.tab(ui._add_button(tabs, "Adventures", show_adventures), active == "adventures").custom_minimum_size = Vector2(170, 36)
	UITheme.tab(ui._add_button(tabs, "Modes", show_modes), active == "modes").custom_minimum_size = Vector2(170, 36)

# ---------- game modes ----------
const MODE_ART = {"random": "spell", "daily": "unit", "weekly": "champion", "monthly": "relic", "boss_rush": "landmark", "endless": "equipment",
	"draft": "spell", "double": "champion", "nightmare_week": "landmark", "trial": "relic", "world": "landmark"}

# A painted picture per mode kind, reused from the screen backgrounds (art/backgrounds/<id>.jpg); a mode can name its own with "art".
const MODE_PICTURE = {"random": "thornwild", "daily": "starweald", "weekly": "iron_dominion", "monthly": "saltspire",
	"boss_rush": "cinderholt", "endless": "rift_below", "draft": "hollowfen", "double": "crimson_reach",
	"nightmare_week": "nightmare", "trial": "frostmere"}

static func mode_picture(m) -> String:
	var id = str(m.get("art", MODE_PICTURE.get(m.get("kind", ""), "menu")))
	return ArtFolder.find("backgrounds", id)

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
		panel.name = "Mode_" + id.replace(":", "_")
		panel.add_theme_stylebox_override("panel", UITheme.glass())
		list.add_child(panel)
		var row = HBoxContainer.new()
		row.add_theme_constant_override("separation", 20)
		panel.add_child(row)
		var art = ui.CardWidget.new()
		art.name = "ModeArt"
		art.custom_minimum_size = Vector2(240, 150)
		art.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		art.setup({"art_only": true, "id": id, "kind": MODE_ART.get(m.get("kind", ""), "unit"), "art_file": mode_picture(m)})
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
		# World adventures: the chapters in order, the checkpoints and the reward for finishing.
		if m.get("kind", "") == "world":
			var names = []
			for i in range(m.get("chapters", []).size()):
				var aid = m["chapters"][i]
				names.append("%d. %s" % [i + 1, db().adventures.get(aid, {}).get("name", aid)])
			ui._add_label(col, "Chapters:  " + "   ".join(PackedStringArray(names)), 13, UITheme.GOLD_DIM)
			ui._add_label(col, "Checkpoints: %d   -   Nexus heals %d between chapters" % [int(m.get("checkpoints", 1)), int(m.get("chapter_heal", 10))], 13, UITheme.DIM)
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
			elif m.get("kind", "") == "world" and not best.get("won", false):
				line += "reached chapter %d" % int(best.get("floor", 1))
			else:
				line += ("won" if best.get("won", false) else "%d battles won" % int(best.get("battles", 0)))
			if db().champions.has(best.get("champion", "")):
				line += " with " + db().champions[best["champion"]]["name"]
			line += "   -   played %d time(s)" % int(rec.get("played", 0))
			ui._add_label(col, line, 12, UITheme.GOLD_DIM)
		var scores = ui.modes.high_scores(id)
		if not scores.is_empty():
			var sline = "High score: %d" % int(scores[0]["score"])
			if m.get("seed", "") != "":
				var today = ui.modes.high_scores(id, key)
				sline += "   -   %s: %s" % ["Today" if m.get("seed", "") == "day" else "This period", str(int(today[0]["score"])) if not today.is_empty() else "not played yet"]
			ui._add_label(col, sline, 12, UITheme.GOLD_DIM).name = "HighScoreLine"
		var foot = HBoxContainer.new()
		foot.add_theme_constant_override("separation", 14)
		col.add_child(foot)
		if not scores.is_empty():
			ui._add_button(foot, "High scores", show_high_scores.bind(id)).name = "HighScores"
		if why == "":
			UITheme.primary(ui._add_button(foot, "Choose champion", show_adventure_champions.bind("", id)))
			if int(m.get("attempts", 0)) > 0:
				var left = int(m["attempts"]) - (int(rec.get("attempts", 0)) if rec.get("key", "") == key else 0)
				ui._add_label(foot, "%d attempt%s left" % [left, "" if left == 1 else "s"], 12, UITheme.DIM)
		else:
			UITheme.heading(ui._add_label(col, "LOCKED  -  " + why, 13), 13, UITheme.FAINT, 2, 700)
	ui.render_count += 1

# A mode's high-score table (src/adventure/modes.gd), best first, stored on this device.
func show_high_scores(mode_id):
	ui.screen = "high_scores"
	var m = db().modes[mode_id]
	var page = _header(m["name"] + "  -  High scores", true, show_modes)
	var now = ui.local_now()
	var key = ui.modes.period_key(mode_id, now)
	UITheme.caption(ui._add_label(page, "YOUR BEST %d RUNS ON THIS DEVICE" % ui.modes.TABLE_SIZE, 13))
	ui._add_label(page, "Score: 100 per battle won, more for elites, bosses and secret bosses, 50 per flawless win, 1000 for finishing plus 10 per Nexus left, 800 per extra floor; then +10% per point of curse heat.", 12, UITheme.DIM)
	var panel = PanelContainer.new()
	panel.name = "ScoreTable"
	panel.add_theme_stylebox_override("panel", UITheme.glass())
	page.add_child(panel)
	var grid = GridContainer.new()
	grid.columns = 7
	grid.add_theme_constant_override("h_separation", 22)
	grid.add_theme_constant_override("v_separation", 6)
	panel.add_child(grid)
	for h in ["#", "SCORE", "CHAMPION", "RESULT", "HEAT", "DATE", "SECRETS"]:
		UITheme.heading(ui._add_label(grid, h, 12), 12, UITheme.GOLD_DIM, 2, 700)
	var table = ui.modes.high_scores(mode_id)
	for i in range(table.size()):
		var e = table[i]
		var mine = key != "" and str(e.get("key", "")) == key
		var colour = UITheme.GOLD_BRIGHT if mine else UITheme.TEXT
		ui._add_label(grid, str(i + 1), 14, colour)
		ui._add_label(grid, str(int(e.get("score", 0))), 14, colour)
		var who = db().champions.get(e.get("champion", ""), {}).get("name", "?")
		if db().champions.has(e.get("second", "")):
			who += " + " + db().champions[e["second"]]["name"]
		ui._add_label(grid, who, 13, colour)
		var res = "won" if e.get("won", false) else "%d battles" % int(e.get("battles", 0))
		if int(e.get("floor", 1)) > 1:
			res += ", floor %d" % int(e["floor"])
		ui._add_label(grid, res, 13, colour)
		ui._add_label(grid, str(int(e.get("heat", 0))), 13, colour)
		ui._add_label(grid, str(e.get("key", "")) if str(e.get("key", "")) != "" else "-", 13, colour)
		ui._add_label(grid, str(int(e.get("secrets", 0))), 13, colour)
	if table.is_empty():
		ui._add_label(page, "No runs yet.", 14, UITheme.DIM)
	elif key != "":
		ui._add_label(page, "Gold rows are from this period's map.", 12, UITheme.DIM)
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
	# A normal adventure with "Travel as a duo" on asks for a partner after the first champion.
	if mode_id == "" and (duo_on or first != ""):
		double = true
	ui.message = ""
	var page = _header(adv["name"], true, show_adventures if mode_id == "" else show_modes)
	var prompt = "CHOOSE YOUR CHAMPION"
	if double:
		prompt = "CHOOSE YOUR FIRST CHAMPION" if first == "" else "CHOOSE A SECOND CHAMPION TO JOIN %s" % db().champions[first]["name"].to_upper()
	elif offers:
		prompt = "THE ROAD OFFERS %d CHAMPIONS: CHOOSE ONE" % adv["champions"].size()
	_run_options(page, adv_id, mode_id, first)
	UITheme.caption(ui._add_label(page, prompt, 13))
	var all = db().adventure_champions(adv).filter(func(c): return c != first)
	var flow = HFlowContainer.new()
	flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	flow.add_theme_constant_override("h_separation", 16)
	flow.add_theme_constant_override("v_separation", 12)
	var count = null
	if all.size() > 6:   # a short offer (draft modes) needs no search
		count = _champion_filter_bar(page, all, _fill_adventure_champions.bind(flow, all, adv_id, mode_id, first, double))
	var scroll = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	page.add_child(scroll)
	scroll.add_child(flow)
	pick_count = count
	_fill_adventure_champions(flow, all, adv_id, mode_id, first, double)
	ui.render_count += 1

var pick_count = null    # "N of M champions" on the adventure champion choice
var pick_flow = null     # its card list (tests read it)

func _fill_adventure_champions(flow, all, adv_id, mode_id, first, double):
	if not is_instance_valid(flow):
		return
	pick_flow = flow
	for k in flow.get_children():
		flow.remove_child(k)
		k.queue_free()
	var ids = shown_champions(all) if pick_count != null else all
	if pick_count != null:
		_count_line(pick_count, ids.size(), all.size())
	var slot_h = 184 + 22 + (34 if double and first != "" else 0)
	for champ in ids:
		LazyList.slot(flow, Vector2(132, slot_h), _adventure_champion_card.bind(champ, adv_id, mode_id, first, double))
	if ids.is_empty():
		ui._add_label(flow, "No champion matches. Clear the search or filters.", 13, UITheme.DIM)

# One champion on the adventure champion choice (built when it scrolls into view, see LazyList).
func _adventure_champion_card(slot, champ, adv_id, mode_id, first, double):
	var why = prog().why_locked(champ)
	var c = db().champions[champ]
	var holder = VBoxContainer.new()
	holder.add_theme_constant_override("separation", 2)
	slot.add_child(holder)
	var curses = chosen_curses.duplicate()
	var go = ui.start_adventure.bind(adv_id, champ, -1, "", curses) if mode_id == "" else ui.start_mode.bind(mode_id, champ, -1, "", curses)
	if double and first == "":
		go = show_adventure_champions.bind(adv_id, mode_id, champ)
	elif double and mode_id == "":
		go = ui.start_adventure.bind(adv_id, first, -1, champ, curses)
	elif double:
		go = ui.start_mode.bind(mode_id, first, -1, champ, curses)
	var w = ui._card_widget(holder, ui._card_info(c["card"]), "playable" if why == "" else "none", Vector2(132, 184), false, go, "")
	w.tooltip_text = (("Start as %s" % c["name"]) if why == "" else why) + "\n" + champion_summary(champ)
	w.dim = why != ""
	var lv = ui._add_label(holder, ("LEVEL %d" % prog().level(champ)) if why == "" else "LOCKED", 11)
	UITheme.heading(lv, 11, UITheme.GOLD_DIM if why == "" else UITheme.FAINT, 2, 700)
	lv.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# Choosing a partner: the duo bonus this pair would get (named pairs stand out).
	if double and first != "":
		var duo = RunExtras.duo_for(db(), first, champ)
		if duo != null:
			var named = duo.has("champions")
			var dl = ui._add_label(holder, ("PAIR: " if named else "") + str(duo["name"]).to_upper(), 10)
			UITheme.heading(dl, 10, UITheme.GOLD_BRIGHT if named else UITheme.DIM, 1, 700)
			dl.name = "DuoBonus"
			dl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			dl.custom_minimum_size.x = 132
			dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			w.tooltip_text += "\nDuo bonus - %s: %s" % [duo["name"], _duo_text(duo)]

# A champion's gameplan in a few lines (hover or long-press on the adventure champion choice).
func champion_summary(champ) -> String:
	var lines = []
	var style = ChampionFilters.playstyle(db(), champ)
	if style != "":
		lines.append("%s: %s" % [ChampionFilters.label_of(style), ChampionFilters.hint_of(style)])
	for step in ChampionGuide.level_steps(db(), champ).slice(0, 2):
		lines.append("Level %d: %s" % [step["level"], step["text"]])
	var names = ChampionGuide.keywords(db(), champ).slice(0, 5).map(func(k): return k["name"])
	if not names.is_empty():
		lines.append("Keywords: " + ", ".join(PackedStringArray(names)))
	return "\n".join(PackedStringArray(lines))

# ---------- run options: curses and a partner champion (src/adventure/run_extras.gd) ----------
var chosen_curses = []   # curse ids for the next run (kept between screens)
var duo_on = false       # normal adventures: choose a partner after the first champion
var curses_open = false  # the curse list is shown

func _run_options(page, adv_id, mode_id, first):
	if db().curses.is_empty() and mode_id != "":
		return
	var won = int(ui.profile.get("adventures", {}).get("won", 0))
	chosen_curses = RunExtras.valid_curses(db(), chosen_curses, won)
	var panel = PanelContainer.new()
	panel.name = "RunOptions"
	panel.add_theme_stylebox_override("panel", UITheme.glass(false, 8))
	page.add_child(panel)
	var v = VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	panel.add_child(v)
	var row = HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	v.add_child(row)
	var refresh = func(): show_adventure_champions(adv_id, mode_id, first)
	if not db().curses.is_empty():
		var heat = RunExtras.heat(db(), chosen_curses)
		var pct = RunExtras.reward_percent(heat, prog().economy().get("curses", {}))
		var label = "Curses (optional)" if chosen_curses.is_empty() else "Curses: %d, heat %d, +%d%% rewards" % [chosen_curses.size(), heat, pct]
		var b = ui._add_button(row, label + ("  (hide)" if curses_open else "  (show)"), func():
			curses_open = not curses_open
			refresh.call())
		b.name = "CursesToggle"
		b.tooltip_text = "Optional curses make the run harder. Each point of heat adds to the XP and rewards the run pays, and cursed runs earn extra gold per battle won."
		UITheme.chip(b, not chosen_curses.is_empty())
		var best = prog().best_heat(mode_id if mode_id != "" else adv_id)
		if best > 0:
			ui._add_label(row, "Best heat won here: %d" % best, 12, UITheme.GOLD_DIM)
	if mode_id == "" and first == "":
		var duo = CheckButton.new()
		duo.name = "DuoToggle"
		duo.text = "Travel as a duo"
		duo.button_pressed = duo_on
		duo.tooltip_text = "Choose a partner champion too: its signature cards join your deck, some pairs get a special bonus, and the partner earns half the XP."
		duo.toggled.connect(func(on):
			duo_on = on
			refresh.call())
		row.add_child(duo)
	if curses_open and not db().curses.is_empty():
		var flow = HFlowContainer.new()
		flow.name = "CurseList"
		flow.add_theme_constant_override("h_separation", 8)
		flow.add_theme_constant_override("v_separation", 6)
		v.add_child(flow)
		for id in RunExtras.curse_ids(db()):
			var c = db().curses[id]
			var on = chosen_curses.has(id)
			var why = "" if on else RunExtras.why_not_curse(db(), id, chosen_curses, won)
			var cb = Button.new()
			cb.name = "Curse_" + id.replace(":", "_")
			cb.toggle_mode = true
			cb.button_pressed = on
			cb.text = "%s  %s" % [c["name"], "*".repeat(int(c.get("heat", 1)))]
			cb.tooltip_text = "%s\nHeat %d.%s" % [c.get("text", ""), int(c.get("heat", 1)), ("\n" + why) if why != "" else ""]
			cb.disabled = why != ""
			cb.add_theme_font_size_override("font_size", UITheme.fs(13))
			if on:
				cb.add_theme_color_override("font_color", Color("#ff9a9a"))
				cb.add_theme_color_override("font_pressed_color", Color("#ff9a9a"))
			cb.toggled.connect(func(_p): toggle_curse(id, adv_id, mode_id, first))
			flow.add_child(cb)
		if not chosen_curses.is_empty():
			ui._add_button(flow, "Clear curses", func():
				chosen_curses = []
				refresh.call()).name = "ClearCurses"

func toggle_curse(id, adv_id = "", mode_id = "", first = ""):
	if chosen_curses.has(id):
		chosen_curses.erase(id)
	elif RunExtras.why_not_curse(db(), id, chosen_curses, int(ui.profile.get("adventures", {}).get("won", 0))) == "":
		chosen_curses.append(id)
	if ui.screen == "adventure_champions":
		show_adventure_champions(adv_id, mode_id, first)

func _duo_text(duo):
	var parts = [str(duo.get("text", ""))]
	for pw in duo.get("powers", []):
		if db().ability_source(pw) != null:
			parts.append(str(db().ability_source(pw).get("text", "")).trim_prefix("Duo. "))
	var st = duo.get("start", {})
	if int(st.get("nexus", 0)) != 0:
		parts.append("+%d max Nexus." % int(st["nexus"]))
	if int(st.get("gold", 0)) != 0:
		parts.append("+%d gold." % int(st["gold"]))
	if int(st.get("rerolls", 0)) != 0:
		parts.append("+%d reroll." % int(st["rerolls"]))
	return " ".join(PackedStringArray(parts))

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
var champion_tab = "gameplan"

func show_champions(champ_id = ""):
	# Picking a champion (or changing a tab) rebuilds the page: the roster stays where it was scrolled to.
	var keep = roster_scroll.scroll_vertical if ui.screen == "champions" and is_instance_valid(roster_scroll) else 0
	# the same champion again (a tab, a relic slot, an upgrade): the details stay where they were scrolled to
	var same = ui.screen == "champions" and (champ_id == "" or champ_id == selected_champion)
	var keep_detail = detail_scroll.scroll_vertical if same and is_instance_valid(detail_scroll) else 0
	if not same:
		relic_pick_slot = -1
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
	_roster(cols, keep)
	var scroll = ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	cols.add_child(scroll)
	var detail = VBoxContainer.new()
	detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail.add_theme_constant_override("separation", 12)
	scroll.add_child(detail)
	_champion_detail(detail, selected_champion)
	detail_scroll = scroll
	_restore_scroll(scroll, keep_detail)
	ui.render_count += 1

var detail_scroll = null   # the champion details' scroll list

func _roster(cols, keep = 0):
	var panel = PanelContainer.new()
	panel.name = "RosterPanel"
	panel.custom_minimum_size.x = 250
	panel.add_theme_stylebox_override("panel", UITheme.glass())
	cols.add_child(panel)
	var v = VBoxContainer.new()
	panel.add_child(v)
	v.add_child(UITheme.SectionTitle.new("Roster"))
	var scroll = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var grid = GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 8)
	var count = _champion_filter_bar(v, db().champions.keys(), _fill_roster.bind(grid), true)
	v.add_child(scroll)
	scroll.add_child(grid)
	roster_grid = grid
	roster_count = count
	_fill_roster(grid)
	roster_scroll = scroll
	_restore_scroll(scroll, keep)

var roster_scroll = null   # the roster's scroll list (picking a champion redraws the page: it stays where it was)

var roster_grid = null    # the roster's card grid (tests read it)
var roster_count = null   # "N of M champions" under the filters

func _fill_roster(grid):
	if not is_instance_valid(grid):
		return
	for k in grid.get_children():
		grid.remove_child(k)
		k.queue_free()
	var ids = shown_champions(db().champions.keys())
	_count_line(roster_count, ids.size(), db().champions.size())
	for id in ids:
		LazyList.slot(grid, Vector2(100, 136 + 18), _roster_card.bind(id))
	if ids.is_empty():
		ui._add_label(grid, "No champion matches.", 13, UITheme.DIM)

# One roster entry (built when it scrolls into view, see LazyList).
func _roster_card(slot, id):
	var c = db().champions[id]
	var why = prog().why_locked(id)
	var holder = VBoxContainer.new()
	holder.add_theme_constant_override("separation", 0)
	slot.add_child(holder)
	var w = ui._card_widget(holder, ui._card_info(c["card"]), "selected" if id == selected_champion else "none", Vector2(100, 136), true,
		show_champions.bind(id), "")
	w.dim = why != ""
	w.tooltip_text = c["name"] + ("" if why == "" else "\n" + why)
	var lv = ui._add_label(holder, "LV %d%s" % [prog().level(id), "" if why == "" else "  -  LOCKED"], 11)
	UITheme.heading(lv, 11, UITheme.GOLD_DIM if why == "" else UITheme.FAINT, 2, 700)
	lv.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

# ---------- champion search and filters (Champions roster and adventure champion choice) ----------
var champion_query = ""    # search text
var champion_region = ""   # "" = every region
var champion_style = ""    # "" = every playstyle; a category ("aggro"), or "category/theme" (ChampionFilters)
var champion_level = ""    # "" = every skill level (ChampionFilters.DIFFICULTIES)

# The champions of `ids` that pass the search and filters, in the same order.
func shown_champions(ids):
	return ChampionFilters.filter(db(), ids, champion_query, champion_region, champion_style, champion_level)

func set_champion_filters(query = null, region = null, style = null, level = null):
	if query != null:
		champion_query = str(query)
	if region != null:
		champion_region = str(region)
	if style != null:
		champion_style = str(style)
	if level != null:
		champion_level = str(level)

func _count_line(label, n, total):
	if label != null and is_instance_valid(label):
		label.text = ("%d champions" % total) if n == total else ("%d of %d champions" % [n, total])

func _filter_pick(bar, narrow, width):
	var pick = OptionButton.new()
	pick.custom_minimum_size.x = 0 if narrow else width
	pick.fit_to_longest_item = false
	pick.clip_text = true
	bar.add_child(pick)
	return pick

func _pick_item(pick, label, value, tip = "", disabled = false):
	pick.add_item(label)
	pick.set_item_metadata(pick.item_count - 1, value)
	if tip != "":
		pick.set_item_tooltip(pick.item_count - 1, tip)
	pick.set_item_disabled(pick.item_count - 1, disabled)

# Search box, region, playstyle and skill level pickers and a Clear button. The playstyle picker lists each
# category (Aggro, Midrange, ...) with its themes indented under it. `refill` redraws the champion list (the
# box keeps the keyboard while you type). `narrow` stacks them for the roster column. Returns the count label.
func _champion_filter_bar(parent, ids, refill, narrow = false):
	var bar = VBoxContainer.new() if narrow else HFlowContainer.new()
	bar.add_theme_constant_override("separation", 6)
	if not narrow:
		bar.add_theme_constant_override("h_separation", 10)
		bar.add_theme_constant_override("v_separation", 6)
	parent.add_child(bar)
	var search = LineEdit.new()
	search.placeholder_text = "Search champions"
	search.text = champion_query
	search.clear_button_enabled = true
	search.custom_minimum_size.x = 0 if narrow else 240
	search.tooltip_text = "Search by name, region, playstyle, skill level or card text"
	bar.add_child(search)
	var region = _filter_pick(bar, narrow, 190)
	_pick_item(region, "All regions", "")
	for r in ChampionFilters.regions(db(), ids):
		_pick_item(region, r, r)
	var style = _filter_pick(bar, narrow, 210)
	_pick_item(style, "All playstyles", "")
	for ch in ChampionFilters.style_choices(db(), ids):
		var theme = ch[0].get_slice("/", 1)
		_pick_item(style, ("      " + ch[1]) if ch[2] == 1 else ch[1].to_upper(), ch[0],
			ChampionFilters.hint_of(theme if ch[2] == 1 else ch[0]))
	var level = _filter_pick(bar, narrow, 170)
	_pick_item(level, "All skill levels", "")
	for d in ChampionFilters.DIFFICULTIES:
		_pick_item(level, d[1], d[0], d[2])
	for pick in [[region, champion_region], [style, champion_style], [level, champion_level]]:
		var at = 0
		for i in range(pick[0].item_count):
			if pick[0].get_item_metadata(i) == pick[1]:
				at = i
		pick[0].select(at)
	var row = HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	bar.add_child(row)
	var count = ui._add_label(row, "", 11, UITheme.DIM)
	count.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	count.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	count.autowrap_mode = TextServer.AUTOWRAP_OFF
	var clear = ui._add_button(row, "Clear", func():
		set_champion_filters("", "", "", "")
		search.text = ""
		region.select(0)
		style.select(0)
		level.select(0)
		refill.call())
	clear.tooltip_text = "Show every champion again"
	search.text_changed.connect(func(t):
		set_champion_filters(t)
		refill.call())
	region.item_selected.connect(func(i):
		set_champion_filters(null, region.get_item_metadata(i))
		refill.call())
	style.item_selected.connect(func(i):
		set_champion_filters(null, null, style.get_item_metadata(i))
		refill.call())
	level.item_selected.connect(func(i):
		set_champion_filters(null, null, null, level.get_item_metadata(i))
		refill.call())
	return count

const LEVEL_COLOURS = {"beginner": Color("#7fd08a"), "intermediate": Color("#e2b85a"), "expert": Color("#e07a6a")}

# Playstyle, themes and skill level as small tags under a champion's description (Champions page).
func _profile_tags(parent, id):
	var row = HFlowContainer.new()
	row.name = "ProfileTags"
	row.add_theme_constant_override("h_separation", 8)
	row.add_theme_constant_override("v_separation", 6)
	parent.add_child(row)
	var style = ChampionFilters.playstyle(db(), id)
	_tag(row, ChampionFilters.label_of(style).to_upper(), UITheme.GOLD, "Playstyle: " + ChampionFilters.hint_of(style))
	for t in ChampionFilters.themes(db(), id):
		_tag(row, ChampionFilters.label_of(t), UITheme.DIM, ChampionFilters.hint_of(t))
	var lvl = ChampionFilters.difficulty(db(), id)
	_tag(row, "SKILL: " + ChampionFilters.label_of(lvl).to_upper(), LEVEL_COLOURS.get(lvl, UITheme.GOLD), ChampionFilters.hint_of(lvl))

func _tag(row, text, colour, tip):
	var p = PanelContainer.new()
	var sb = StyleBoxFlat.new()
	sb.bg_color = Color(0.02, 0.04, 0.12, 0.7)
	sb.border_color = Color(colour, 0.7)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(10)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 2
	sb.content_margin_bottom = 2
	p.add_theme_stylebox_override("panel", sb)
	p.tooltip_text = tip
	row.add_child(p)
	var l = ui._add_label(p, text, 12, colour)
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p

# Kept for older callers and tests.
func ids_sorted(list):
	for id in db().champions:
		ui._add_button(list, db().champions[id]["name"], show_champions.bind(id))

func _champion_detail(box, id):
	var c = db().champions[id]
	# the hero area sits on a glass panel with the champion's painting fading in from the right
	var hero_panel = PanelContainer.new()
	hero_panel.name = "ChampionHero"
	hero_panel.add_theme_stylebox_override("panel", UITheme.glass())
	box.add_child(hero_panel)
	var banner = ArtBanner.new()
	banner.name = "HeroBanner"
	hero_panel.add_child(banner.setup(db().art_file(c["card"])))
	var hero = HBoxContainer.new()
	hero.add_theme_constant_override("separation", 22)
	hero_panel.add_child(hero)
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
	_profile_tags(info, id)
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
	_stat_chip(srow, "shard", str(prog().currency(prog().currency_key(id, "fragments"))), "%s fragments: spend them on the constellation" % c["name"].get_slice(",", 0))
	var crow = HBoxContainer.new()
	crow.add_theme_constant_override("separation", 10)
	info.add_child(crow)
	UITheme.primary(ui._add_button(crow, "Constellation", show_constellation.bind(id))).custom_minimum_size.x = 190
	if ui.goals != null and not ui.goals.achievements(id).is_empty():
		var n = ui.goals.achievement_count(id)
		var ach = ui._add_button(crow, "Achievements %d / %d" % n, _show_champion_achievements.bind(id))
		ach.tooltip_text = "This champion's achievements on the Quests screen"
	var b = prog().start_bonuses(id)
	_bonus_chips(info, id, b)
	# Tabs
	var tabs = HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 4)
	box.add_child(tabs)
	for t in [["gameplan", "Gameplan"], ["relics", "Relics"], ["rewards", "Level rewards"], ["deck", "Starting deck"], ["journey", "Journey"], ["marks", "Marks"]]:
		UITheme.tab(ui._add_button(tabs, t[1], _on_champion_tab.bind(id, t[0])), champion_tab == t[0]).custom_minimum_size = Vector2(0, 36)
	var body_panel = PanelContainer.new()
	body_panel.name = "ChampionTabBody"
	body_panel.add_theme_stylebox_override("panel", UITheme.glass())
	box.add_child(body_panel)
	var body = VBoxContainer.new()
	body.add_theme_constant_override("separation", 8)
	body_panel.add_child(body)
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
				lab.size_flags_vertical = Control.SIZE_SHRINK_CENTER
				var ic = _reward_icon(r, e.get("reward", {}))
				ic.modulate = Color.WHITE if got else Color(1, 1, 1, 0.45)
				ui._add_label(r, prog().reward_text(id, e), 13, UITheme.TEXT if got else UITheme.DIM).size_flags_horizontal = Control.SIZE_EXPAND_FILL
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
		"journey":
			_journey_tab(body, id)
		"marks":
			_marks_tab(body, id)
		"relics":
			_relic_tab(body, id)
		_:
			_gameplan_tab(body, id)

# Champion Journey (src/progression/journeys.gd): the champion's story legs, what each pays the first time,
# and a button to set out on the next open one.
func _journey_tab(body, id):
	var j = Journeys.new(db(), prog())
	var t = j.template_for(id)
	ui._add_label(body, str(t.get("description", "")), 12, UITheme.DIM)
	for leg in j.legs(id):
		var row = HBoxContainer.new()
		row.name = "JourneyLeg%d" % leg["index"]
		row.add_theme_constant_override("separation", 12)
		body.add_child(row)
		var mark = ui._add_label(row, "DONE" if leg["done"] else ("%d★" % leg["stars"]), 13)
		UITheme.heading(mark, 13, UITheme.GOLD if leg["done"] else (UITheme.TEXT if leg["why"] == "" else UITheme.FAINT), 1, 800)
		mark.custom_minimum_size.x = 56
		var col = VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(col)
		var adv_name = db().adventures.get(leg["adventure"], {}).get("name", "?")
		UITheme.heading(ui._add_label(col, "%s  -  %s" % [leg["name"].to_upper(), adv_name], 14), 14, UITheme.GOLD_BRIGHT if leg["why"] == "" else UITheme.DIM, 1, 700)
		ui._add_label(col, leg["outro"] if leg["done"] else leg["intro"], 12, UITheme.TEXT if leg["why"] == "" else UITheme.FAINT)
		ui._add_label(col, "First clear: " + _journey_reward_text(leg["reward"]) + ("" if leg["why"] == "" or leg["done"] else "   (" + leg["why"] + ")"), 12, UITheme.GOLD_DIM)
		if not leg["done"] and leg["why"] == "":
			UITheme.primary(ui._add_button(row, "Set out", ui.start_journey.bind(id, leg["index"]))).custom_minimum_size.x = 140

# Champion Marks (src/progression/marks.gd): every champion has a mark of its own (tools/champion_marks.py), bought
# once and bound once the slot opens. Shared marks bought before 2026-12-05 are listed under it.
func _marks_tab(body, id):
	var Medallion = preload("res://src/ui/mark_medallion.gd")
	var m = Marks.new(db(), prog())
	var cur = m.bound(id)
	var need = m.slot_stars(id)
	var head = "Mark slot: %s" % (db().marks[cur]["name"] if cur != "" else "empty")
	if prog().stars(id) < need:
		head = "The mark slot opens at %d stars (%d now)." % [need, prog().stars(id)]
	UITheme.heading(ui._add_label(body, head.to_upper(), 14), 14, UITheme.GOLD_BRIGHT, 1, 700)
	ui._add_label(body, "Each champion has a mark of its own that bends its game plan. Buy it once; while it is bound, its power is with this champion from the start of every adventure.", 12, UITheme.DIM)
	var shared_shown = false
	for mid in m.ids_for(id):
		var mk = db().marks[mid]
		if m.is_shared(mid) and not shared_shown:
			shared_shown = true
			UITheme.heading(ui._add_label(body, "SHARED MARKS YOU OWN", 13), 13, UITheme.GOLD_DIM, 1, 700)
		var row = HBoxContainer.new()
		row.name = "Mark_" + mid.replace(":", "_")
		row.add_theme_constant_override("separation", 16)
		body.add_child(row)
		var own = not m.is_shared(mid)
		var pic = db().art_file(db().champions[id]["card"]) if own else ""
		var medal = Medallion.new().setup(pic, m.owned(mid) and prog().stars(id) >= int(mk.get("stars", 3)), 92 if own else 64)
		medal.name = "MarkIcon"
		medal.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(medal)
		var col = VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.add_theme_constant_override("separation", 4)
		row.add_child(col)
		var pw = db().powers[mk["power"]]
		UITheme.heading(ui._add_label(col, "%s  (%d★)" % [mk["name"].to_upper(), int(mk.get("stars", 3))], 15 if own else 13), 15 if own else 13,
			UITheme.GOLD if mid == cur else UITheme.TEXT, 1, 700)
		ui._add_label(col, str(pw.get("text", "")), 13, UITheme.TEXT)
		if str(mk.get("text", "")) != "":
			ui._add_label(col, "\"%s\"" % str(mk["text"]), 12, UITheme.FAINT)
		var state = "Bound to this champion." if mid == cur else ("Owned." if m.owned(mid) else "Costs " + _bundle_cost_text(mk.get("cost", {})) + ".")
		ui._add_label(col, state, 11, UITheme.GOLD_DIM)
		if not m.owned(mid):
			var why = m.why_cannot_buy(mid)
			var b = ui._add_button(row, "Buy: " + _bundle_cost_text(mk.get("cost", {})), _on_buy_mark.bind(id, mid))
			b.disabled = why != ""
			b.tooltip_text = why
			b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		elif mid == cur:
			ui._add_button(row, "Unbind", _on_unbind_mark.bind(id)).size_flags_vertical = Control.SIZE_SHRINK_CENTER
		else:
			var why = m.why_cannot_bind(id, mid)
			var b = ui._add_button(row, "Bind", _on_bind_mark.bind(id, mid))
			b.disabled = why != ""
			b.tooltip_text = why
			b.size_flags_vertical = Control.SIZE_SHRINK_CENTER

func _bundle_cost_text(cost) -> String:
	var bits = []
	for k in cost:
		bits.append("%d %s" % [int(cost[k]), CURRENCY_NAMES.get(k, k).to_lower()])
	return ", ".join(PackedStringArray(bits))

func _on_buy_mark(champ_id, mid):
	Marks.new(db(), prog()).buy(mid)
	ui.saves.save(ui.PROFILE, ui.profile)
	show_champions(champ_id)

func _on_bind_mark(champ_id, mid):
	Marks.new(db(), prog()).bind(champ_id, mid)
	ui.saves.save(ui.PROFILE, ui.profile)
	show_champions(champ_id)

func _on_unbind_mark(champ_id):
	Marks.new(db(), prog()).unbind(champ_id)
	ui.saves.save(ui.PROFILE, ui.profile)
	show_champions(champ_id)

func _journey_reward_text(r) -> String:
	var bits = []
	for k in r:
		if k == "relic_rarity":
			bits.append("a %s relic" % str(r[k]))
		else:
			bits.append("%d %s" % [int(r[k]), CURRENCY_NAMES.get(k, k)])
	return ", ".join(PackedStringArray(bits))

func _on_champion_tab(id, tab):
	champion_tab = tab
	show_champions(id)

# ---------- small icon helpers (src/ui/stat_icon.gd draws the symbols) ----------
# An icon and a value side by side, with an explanation on hover (PC) and on long-press (phone).
func _stat_chip(parent, kind, value, tip):
	var p = PanelContainer.new()
	p.name = "Chip_" + kind
	var sb = StyleBoxFlat.new()
	sb.bg_color = Color(0.02, 0.04, 0.12, 0.7)
	sb.border_color = Color(StatIcon.COLOURS.get(kind, UITheme.GOLD), 0.55)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(12)
	sb.content_margin_left = 8
	sb.content_margin_right = 10
	sb.content_margin_top = 2
	sb.content_margin_bottom = 2
	p.add_theme_stylebox_override("panel", sb)
	p.tooltip_text = tip
	parent.add_child(p)
	var row = HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(row)
	row.add_child(StatIcon.make(kind, 18))
	var l = ui._add_label(row, value, 13, UITheme.TEXT)
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p

# What the champion's levels and stars add to every adventure, as icons with numbers.
func _bonus_chips(parent, id, b):
	var row = HFlowContainer.new()
	row.name = "AdventureBonuses"
	row.add_theme_constant_override("h_separation", 8)
	row.add_theme_constant_override("v_separation", 6)
	parent.add_child(row)
	var cap = ui._add_label(row, "EVERY ADVENTURE", 11)
	UITheme.caption(cap)
	cap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_stat_chip(row, "heart", "+%d" % int(b["max_nexus"]), "+%d max Nexus health in every adventure" % int(b["max_nexus"]))
	_stat_chip(row, "coin", "+%d" % int(b["start_gold"]), "Start every adventure with %d more gold" % int(b["start_gold"]))
	_stat_chip(row, "heal", "+%d" % int(b["heal_bonus"]), "Healers and rests heal %d more" % int(b["heal_bonus"]))
	var sig = prog().signature_owned(id)
	_stat_chip(row, "gem", "%d%s" % [int(b["relic_slots"]), " + 1" if sig else ""],
		"%d relic slot%s%s" % [int(b["relic_slots"]), "" if int(b["relic_slots"]) == 1 else "s", " plus the signature slot" if sig else ""])
	if int(b.get("rerolls", 0)) > 0:
		_stat_chip(row, "reroll", str(int(b["rerolls"])), "%d reward reroll%s per adventure" % [int(b["rerolls"]), "" if int(b["rerolls"]) == 1 else "s"])
	if int(b.get("revives", 0)) > 0:
		_stat_chip(row, "revive", str(int(b["revives"])), "%d revive%s: a lost battle can be fought again" % [int(b["revives"]), "" if int(b["revives"]) == 1 else "s"])

# A relic's picture, square (relics without a picture show a drawn gem).
func _relic_icon(parent, rid, side, faded = false):
	var art = ArtFolder.find("relics", RelicRanks.base_of(rid))
	var icon
	if art == "":
		icon = StatIcon.make("relic", side)
	else:
		icon = ui.CardWidget.new()
		icon.custom_minimum_size = Vector2(side, side)
		icon.setup({"art_only": true, "id": rid, "kind": "spell", "art_file": art})
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.name = "RelicIcon"
	icon.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	if faded:
		icon.modulate = Color(1, 1, 1, 0.35)
	parent.add_child(icon)
	return icon

# A small square picture for a level reward: the relic, item or card it gives, else a drawn symbol.
func _reward_icon(parent, reward, side = 34):
	for rid in reward.get("relics", []):
		if db().relics.has(rid):
			return _relic_icon(parent, rid, side)
	for pair in reward.get("items", []):
		if typeof(pair) == TYPE_DICTIONARY and ArtFolder.find("items", str(pair.get("item", ""))) != "":
			var w = ui.CardWidget.new()
			w.custom_minimum_size = Vector2(side, side)
			w.setup({"art_only": true, "id": pair["item"], "kind": "spell", "art_file": ArtFolder.find("items", str(pair["item"]))})
			w.mouse_filter = Control.MOUSE_FILTER_IGNORE
			w.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			parent.add_child(w)
			return w
	for cid in reward.get("cards", []):
		if db().cards.has(cid) and db().art_file(cid) != "":
			var w = ui.CardWidget.new()
			w.custom_minimum_size = Vector2(side, side)
			w.setup({"art_only": true, "id": cid, "kind": str(db().cards[cid].get("type", "spell")), "art_file": db().art_file(cid)})
			w.mouse_filter = Control.MOUSE_FILTER_IGNORE
			w.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			parent.add_child(w)
			return w
	var kind = "star"
	for pair in [["max_nexus", "heart"], ["start_gold", "coin"], ["heal_bonus", "heal"], ["relic_slots", "gem"], ["rerolls", "reroll"],
			["revives", "revive"], ["powers", "power"], ["items", "item"], ["cards", "card"], ["relics", "relic"]]:
		if reward.has(pair[0]):
			kind = pair[1]
			break
	var holder = CenterContainer.new()
	holder.custom_minimum_size = Vector2(side, side)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(holder)
	holder.add_child(StatIcon.make(kind, int(side * 0.7)))
	return holder

# ---------- Gameplan tab: how the champion plays (src/content/champion_guide.gd) ----------
func _gameplan_tab(body, id):
	body.name = "GameplanBody"
	UITheme.caption(ui._add_label(body, "HOW TO PLAY", 13))
	for line in ChampionGuide.plan(db(), id):
		var row = HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		body.add_child(row)
		var ic = StatIcon.make(line["icon"], 22)
		ic.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		row.add_child(ic)
		var col = VBoxContainer.new()
		col.add_theme_constant_override("separation", 0)
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(col)
		UITheme.heading(ui._add_label(col, str(line["title"]).to_upper(), 13), 13, UITheme.GOLD_BRIGHT, 1, 700)
		var t = ui._add_label(col, str(line["text"]), 13, UITheme.TEXT)
		t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var kws = ChampionGuide.keywords(db(), id)
	if not kws.is_empty():
		UITheme.caption(ui._add_label(body, "KEYWORDS", 13))
		var grid = HFlowContainer.new()
		grid.name = "ChampionKeywords"
		grid.add_theme_constant_override("h_separation", 10)
		grid.add_theme_constant_override("v_separation", 10)
		body.add_child(grid)
		for kw in kws:
			_keyword_tile(grid, kw)
	# the champion and each levelled form, small, with full text on hover / long-press
	var forms = ChampionGuide.forms(db(), id)
	if forms.size() > 1:
		UITheme.caption(ui._add_label(body, "CHAMPION FORMS", 13))
		var flow = HFlowContainer.new()
		flow.name = "ChampionForms"
		flow.add_theme_constant_override("h_separation", 12)
		flow.add_theme_constant_override("v_separation", 8)
		body.add_child(flow)
		for f in forms:
			var holder = VBoxContainer.new()
			holder.add_theme_constant_override("separation", 2)
			flow.add_child(holder)
			var w = ui._card_widget(holder, ui._card_info(f[0]), "none", Vector2(112, 156), false, func(): pass, CardView.card_info(db(), f[0]))
			w.tooltip_text = CardView.card_info(db(), f[0])
			var lv = ui._add_label(holder, "LEVEL %d" % int(f[1]), 11)
			UITheme.heading(lv, 11, UITheme.GOLD_DIM, 2, 700)
			lv.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var d = ChampionGuide.deck_summary(db(), id)
	if d["cards"] > 0:
		UITheme.caption(ui._add_label(body, "STARTING DECK AT A GLANCE", 13))
		var row = HFlowContainer.new()
		row.name = "DeckGlance"
		row.add_theme_constant_override("h_separation", 8)
		row.add_theme_constant_override("v_separation", 6)
		body.add_child(row)
		_stat_chip(row, "card", "%d cards" % d["cards"], "Cards in the starting deck")
		_stat_chip(row, "unit", "%d units" % d["units"], "Units and champions")
		_stat_chip(row, "spell", "%d spells" % d["spells"], "Spells")
		if d["other"] > 0:
			_stat_chip(row, "item", "%d other" % d["other"], "Landmarks and equipment")
		_stat_chip(row, "coin", "avg cost %.1f" % d["avg_cost"], "Average mana cost")

# One keyword: its icon, name, how many starting cards use it, and its rules text.
func _keyword_tile(parent, kw):
	var p = PanelContainer.new()
	p.name = "Keyword_" + str(kw["id"]).replace(":", "_")
	p.custom_minimum_size.x = 300
	var sb = UITheme.glass(false, 8)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	if kw.get("harmful", false):
		sb.border_color = Color(UITheme.BAD, 0.45)
	p.add_theme_stylebox_override("panel", sb)
	parent.add_child(p)
	var row = HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	p.add_child(row)
	var tex = ui.CardWidget.texture(ArtFolder.keyword_icon(kw["id"]))
	if tex != null:
		var icon = TextureRect.new()
		icon.name = "KeywordIcon"
		icon.texture = tex
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.custom_minimum_size = Vector2(40, 40)
		icon.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		row.add_child(icon)
	else:
		row.add_child(StatIcon.make("spark", 32))
	var col = VBoxContainer.new()
	col.add_theme_constant_override("separation", 2)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(col)
	var head = HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	col.add_child(head)
	UITheme.heading(ui._add_label(head, str(kw["name"]).to_upper(), 13), 13, UITheme.GOLD, 2, 700)
	var where = "CHAMPION" if kw["on_champion"] and int(kw["cards"]) == 0 else ("CHAMPION + %d CARDS" % int(kw["cards"]) if kw["on_champion"] else "%d CARDS" % int(kw["cards"]))
	var tag = ui._add_label(head, where, 10, UITheme.DIM)
	tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tag.tooltip_text = "Used by the champion and %d starting cards" % int(kw["cards"]) if kw["on_champion"] else "Used by %d starting cards" % int(kw["cards"])
	var t = ui._add_label(col, str(kw["text"]), 12, UITheme.TEXT)
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	t.custom_minimum_size.x = 230

# ---------- Relics tab: slots, the relic picker, saved builds and the inventory ----------
var relic_pick_slot = -1    # the slot whose relic picker is open (-1: none)
var relic_pick_focus = ""   # the relic shown in the picker's detail panel
var relic_picker = null     # the open picker panel (tests read it)

func _relic_tab(body, id):
	var slots = prog().loadout(id)
	if relic_pick_slot >= slots.size():
		relic_pick_slot = -1
	var slot_row = HFlowContainer.new()
	slot_row.name = "RelicSlots"
	slot_row.add_theme_constant_override("h_separation", 12)
	slot_row.add_theme_constant_override("v_separation", 12)
	body.add_child(slot_row)
	_signature_slot(slot_row, id)
	for i in range(3):
		var panel = PanelContainer.new()
		panel.name = "RelicSlot%d" % i
		panel.custom_minimum_size = Vector2(240, 150)
		panel.add_theme_stylebox_override("panel", UITheme.glass(relic_pick_slot == i, 8))
		slot_row.add_child(panel)
		var v = VBoxContainer.new()
		v.add_theme_constant_override("separation", 6)
		panel.add_child(v)
		UITheme.caption(ui._add_label(v, "SLOT %d" % (i + 1), 12))
		if i >= slots.size():
			var lrow = HBoxContainer.new()
			lrow.add_theme_constant_override("separation", 8)
			v.add_child(lrow)
			lrow.add_child(StatIcon.make("lock", 22))
			ui._add_label(lrow, "Unlocks at a higher level.", 13, UITheme.FAINT)
			continue
		if slots[i] != "":
			_relic_face(v, slots[i])
		else:
			ui._add_label(v, "Empty. Choose a relic to take into every adventure.", 12, UITheme.DIM).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		var brow = HBoxContainer.new()
		brow.add_theme_constant_override("separation", 8)
		v.add_child(brow)
		var choose = ui._add_button(brow, "Close" if relic_pick_slot == i else ("Change" if slots[i] != "" else "Choose relic"), _on_relic_slot.bind(id, i))
		choose.name = "ChooseRelic%d" % i
		if slots[i] == "" and relic_pick_slot != i:
			UITheme.primary(choose)
		if slots[i] != "":
			var rm = ui._add_button(brow, "Remove", _on_relic_set.bind(id, i, ""))
			rm.name = "RemoveRelic%d" % i
	if relic_pick_slot >= 0:
		_relic_picker(body, id, relic_pick_slot)
	_relic_set_lines(body, prog().equipped_relics(id))
	_builds_section(body, id)
	UITheme.caption(ui._add_label(body, "RELIC INVENTORY", 13))
	if _relic_ids().is_empty():
		ui._add_label(body, "No relics yet. Bosses and some rewards give relics; champion levels unlock signature relics.", 13, UITheme.DIM)
	if not _relic_ids().is_empty():
		ui._add_label(body, "Upgrade a relic to raise its numbers for every champion. A relic you find again turns into wild fragments and gemstones.", 12, UITheme.FAINT)
	for rid in _sorted_relics(_relic_ids()):
		var rank = prog().relic_rank(rid)
		var r = db().ability_source(prog().ranked_relic(rid))
		var line = HBoxContainer.new()
		line.name = "Inventory_" + rid.replace(":", "_")
		line.add_theme_constant_override("separation", 10)
		body.add_child(line)
		_relic_icon(line, rid, 44)
		var col = VBoxContainer.new()
		col.add_theme_constant_override("separation", 0)
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(col)
		var colour = RARITY_COLORS.get(r.get("rarity", "common"), UITheme.TEXT)
		var title = ui._add_label(col, "%s  -  %s" % [(r["name"] if rank > 1 else r["name"] + " " + RelicRanks.numeral(1)), str(r.get("rarity", "common")).capitalize()], 13)
		UITheme.heading(title, 13, colour, 1, 700)
		var l = ui._add_label(col, r["text"], 12, UITheme.TEXT)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		if rank < prog().max_relic_rank():
			var cost = prog().relic_upgrade_cost(rid)
			var why = prog().why_cannot_upgrade_relic(rid)
			var b = ui._add_button(line, "Upgrade to %s" % RelicRanks.numeral(rank + 1), _on_upgrade_relic.bind(id, rid))
			b.name = "Upgrade_" + rid.replace(":", "_")
			b.disabled = why != ""
			b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			var next = db().ability_source(RelicRanks.ranked_id(rid, rank + 1))
			b.tooltip_text = "Costs %s.%s" % [", ".join(PackedStringArray(cost.keys().map(func(k): return "%d %s" % [int(cost[k]), CURRENCY_NAMES.get(k, k).to_lower()]))),
				("\nNext: " + next["text"]) if next != null else ""] + ("\n" + why if why != "" else "")
		else:
			ui._add_label(line, "Max rank", 12, UITheme.GOLD_DIM).size_flags_vertical = Control.SIZE_SHRINK_CENTER

const RARITY_ORDER = ["legendary", "epic", "rare", "common"]

func _sorted_relics(ids):
	var out = ids.duplicate()
	out.sort_custom(func(a, b):
		var ra = RARITY_ORDER.find(str(db().relics[a].get("rarity", "common")))
		var rb = RARITY_ORDER.find(str(db().relics[b].get("rarity", "common")))
		if ra != rb:
			return ra < rb
		return str(db().relics[a]["name"]) < str(db().relics[b]["name"]))
	return out

# A relic in a slot: its picture, name, rarity and full text.
func _relic_face(parent, rid, faded = false):
	var r = db().ability_source(prog().ranked_relic(rid))
	var row = HBoxContainer.new()
	row.name = "RelicFace"
	row.add_theme_constant_override("separation", 10)
	parent.add_child(row)
	_relic_icon(row, rid, 64, faded)
	var col = VBoxContainer.new()
	col.add_theme_constant_override("separation", 2)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(col)
	var colour = RARITY_COLORS.get(r.get("rarity", "common"), UITheme.TEXT)
	var name = ui._add_label(col, str(r["name"]), 14)
	UITheme.heading(name, 14, colour, 1, 700)
	name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var t = ui._add_label(col, str(r["text"]), 12, UITheme.TEXT)
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	t.custom_minimum_size.x = 150
	return row

# The relic picker: every relic this slot can take as a picture tile. Tapping (or hovering on PC) a tile shows
# its full effect, rarity and set in the panel above the tiles; "Equip" puts it in the slot.
func _relic_picker(body, id, slot):
	var panel = PanelContainer.new()
	panel.name = "RelicPicker"
	panel.add_theme_stylebox_override("panel", UITheme.glow_box(Color(0.03, 0.05, 0.15, 0.95), UITheme.GOLD_DIM, Color(0, 0, 0, 0.5), 1, 10, 8))
	body.add_child(panel)
	relic_picker = panel
	var v = VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	panel.add_child(v)
	var current = prog().loadout(id)[slot]
	var choices = []
	for rid in _sorted_relics(_relic_ids()):
		if rid == current or prog().why_cannot_equip(id, slot, rid) == "" or prog().why_cannot_equip(id, slot, rid) == "That relic is already equipped.":
			choices.append(rid)
	v.add_child(UITheme.SectionTitle.new("Choose a relic for slot %d" % (slot + 1), "%d owned" % choices.size()))
	if choices.is_empty():
		ui._add_label(v, "No relics to choose from yet. Bosses and some rewards give relics.", 13, UITheme.DIM)
		return
	if not choices.has(relic_pick_focus):
		relic_pick_focus = current if current != "" else choices[0]
	var detail = VBoxContainer.new()
	detail.name = "RelicDetail"
	v.add_child(detail)
	ui._add_label(v, "Tap a relic to read what it does.", 11, UITheme.FAINT)
	var flow = HFlowContainer.new()
	flow.name = "RelicChoices"
	flow.add_theme_constant_override("h_separation", 10)
	flow.add_theme_constant_override("v_separation", 10)
	v.add_child(flow)
	var tiles = {}
	for rid in choices:
		tiles[rid] = _relic_tile(flow, id, slot, rid, current, detail, tiles)
	_relic_detail(detail, id, slot, relic_pick_focus, current, tiles)

# One relic tile: picture with a rarity-coloured frame and the name under it.
func _relic_tile(flow, id, slot, rid, current, detail, tiles):
	var r = db().ability_source(prog().ranked_relic(rid))
	var b = Button.new()
	b.name = "RelicChoice_" + rid.replace(":", "_")
	b.custom_minimum_size = Vector2(104, 128)
	b.tooltip_text = "%s (%s)\n%s" % [r["name"], str(r.get("rarity", "common")).capitalize(), r["text"]]
	flow.add_child(b)
	var colour = RARITY_COLORS.get(r.get("rarity", "common"), UITheme.TEXT)
	_style_tile(b, colour, rid == relic_pick_focus)
	var v = VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_KEEP_SIZE, 6)
	b.add_child(v)
	var c = CenterContainer.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(c)
	var icon = _relic_icon(c, rid, 64)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var n = ui._add_label(v, str(r["name"]), 11, colour)
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	n.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	n.mouse_filter = Control.MOUSE_FILTER_IGNORE
	n.max_lines_visible = 2
	if rid == current:
		var tag = ui._add_label(v, "EQUIPPED", 9, UITheme.GOLD)
		tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.pressed.connect(focus_relic.bind(id, slot, rid, detail, tiles))
	b.mouse_entered.connect(func(): if not TouchInput.is_touch(): focus_relic(id, slot, rid, detail, tiles))
	return b

func _style_tile(b, colour, chosen):
	var s = UITheme.box(Color(colour, 0.16) if chosen else Color(0.03, 0.05, 0.14, 0.85), colour if chosen else Color(colour, 0.35), 2 if chosen else 1, 8)
	var h = s.duplicate()
	h.border_color = colour
	for st in ["normal", "pressed", "focus"]:
		b.add_theme_stylebox_override(st, s)
	b.add_theme_stylebox_override("hover", h)
	b.add_theme_stylebox_override("hover_pressed", h)

# Show one relic in the picker's detail panel (no page rebuild, so the list stays where it was scrolled).
func focus_relic(id, slot, rid, detail, tiles):
	if not is_instance_valid(detail):
		return
	relic_pick_focus = rid
	for k in tiles:
		if is_instance_valid(tiles[k]):
			_style_tile(tiles[k], RARITY_COLORS.get(db().relics[k].get("rarity", "common"), UITheme.TEXT), k == rid)
	_relic_detail(detail, id, slot, rid, prog().loadout(id)[slot], tiles)

func _relic_detail(detail, id, slot, rid, current, _tiles):
	for k in detail.get_children():
		detail.remove_child(k)
		k.queue_free()
	var row = HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	detail.add_child(row)
	_relic_icon(row, rid, 96)
	var col = VBoxContainer.new()
	col.add_theme_constant_override("separation", 4)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(col)
	var r = db().ability_source(prog().ranked_relic(rid))
	var colour = RARITY_COLORS.get(r.get("rarity", "common"), UITheme.TEXT)
	var name = ui._add_label(col, str(r["name"]).to_upper(), 18)
	name.name = "RelicDetailName"
	UITheme.heading(name, 18, colour, 2, 800)
	var rank = prog().relic_rank(rid)
	var sub = str(r.get("rarity", "common")).capitalize() + " relic" + ("  -  rank %s" % RelicRanks.numeral(rank) if rank > 1 else "")
	var only = str(db().relics[rid].get("champion", ""))
	if only != "" and db().champions.has(only):
		sub += "  -  %s only" % db().champions[only]["name"].get_slice(",", 0)
	ui._add_label(col, sub, 12, UITheme.DIM)
	var t = ui._add_label(col, str(r["text"]), 14, UITheme.TEXT)
	t.name = "RelicDetailText"
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var sets = RelicSets.describe(db(), rid)
	if sets != "":
		var sl = ui._add_label(col, sets, 12, UITheme.GOLD_DIM)
		sl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var brow = HBoxContainer.new()
	brow.add_theme_constant_override("separation", 10)
	col.add_child(brow)
	var why = prog().why_cannot_equip(id, slot, rid)
	if rid == current:
		ui._add_label(brow, "In slot %d now." % (slot + 1), 13, UITheme.GOLD)
	else:
		var eq = UITheme.primary(ui._add_button(brow, "Equip in slot %d" % (slot + 1), _on_relic_set.bind(id, slot, rid)))
		eq.name = "EquipRelic"
		eq.disabled = why != ""
		if why != "":
			ui._add_label(brow, why, 12, UITheme.FAINT).size_flags_vertical = Control.SIZE_SHRINK_CENTER

func _on_relic_slot(id, slot):
	relic_pick_slot = -1 if relic_pick_slot == slot else slot
	relic_pick_focus = ""
	show_champions(id)
	if relic_pick_slot >= 0:
		_scroll_to(detail_scroll, relic_picker)

# Bring a part of the page into view once it has been laid out (the relic picker opens below the slots).
func _scroll_to(sc, target):
	if not is_instance_valid(sc) or not is_instance_valid(target) or not sc.is_inside_tree():
		return
	var tree = sc.get_tree()
	await tree.process_frame
	await tree.process_frame
	if is_instance_valid(sc) and is_instance_valid(target):
		sc.scroll_vertical = int(max(0.0, target.global_position.y - sc.global_position.y + sc.scroll_vertical - 150))

func _on_relic_set(id, slot, rid):
	var why = prog().why_cannot_equip(id, slot, rid)
	ui.message = why
	if why == "":
		prog().equip_relic(id, slot, rid)
		ui.saves.save(ui.PROFILE, ui.profile)
		relic_pick_slot = -1
		if rid != "":
			ui.sfx("buy")
	show_champions(id)

# The signature slot: holds only this champion's signature relic, fills itself once the relic is owned, and can
# be switched off (Progression.signature_on).
func _signature_slot(slot_row, id):
	var panel = PanelContainer.new()
	panel.name = "SignatureSlot"
	panel.custom_minimum_size = Vector2(240, 150)
	panel.add_theme_stylebox_override("panel", UITheme.glass(false, 8))
	slot_row.add_child(panel)
	var v = VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	panel.add_child(v)
	UITheme.caption(ui._add_label(v, "SIGNATURE", 12))
	var sig = prog().signature_relic(id)
	if sig == "":
		ui._add_label(v, "No signature relic.", 13, UITheme.FAINT)
		return
	_relic_face(v, sig, not prog().signature_on(id))
	if not prog().signature_owned(id):
		ui._add_label(v, prog().why_no_signature(id), 12, UITheme.FAINT).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		return
	var on = prog().signature_on(id)
	var b = ui._add_button(v, "Switch off" if on else "Switch on", _on_signature_toggle.bind(id, not on))
	b.name = "SignatureToggle"
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN

func _on_signature_toggle(id, on):
	prog().set_signature_on(id, on)
	ui.saves.save(ui.PROFILE, ui.profile)
	show_champions(id)

# Relic sets (src/content/relic_sets.gd): which sets the equipped relics belong to and the bonuses they turn on.
func _relic_set_lines(body, equipped):
	var sets = RelicSets.progress(db(), equipped)
	for st in sets:
		var row = HBoxContainer.new()
		row.name = "RelicSet"
		row.add_theme_constant_override("separation", 10)
		body.add_child(row)
		row.add_child(StatIcon.make("gem", 20, UITheme.GOLD if st["active"] else UITheme.DIM))
		var col = VBoxContainer.new()
		col.add_theme_constant_override("separation", 0)
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(col)
		UITheme.heading(ui._add_label(col, "SET: %s  %d / %d" % [st["name"].to_upper(), int(st["have"]), int(st["size"])], 12), 12,
			UITheme.GOLD if st["active"] else UITheme.DIM, 1, 700)
		for b in st["bonuses"]:
			var l = ui._add_label(col, "%s %d relics: %s" % ["ON" if b["active"] else "-", int(b["count"]), b["text"]], 12,
				UITheme.TEXT if b["active"] else UITheme.FAINT)
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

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
		if str(rid).contains(RelicRanks.SEP):   # upgraded relics are built from these, not listed
			continue
		if int(ui.profile["relics"].get(rid, 0)) > 0 or ui.profile.get("sandbox", false):
			out.append(rid)
	return out

func _on_upgrade_relic(champ_id, relic_id):
	ui.message = prog().why_cannot_upgrade_relic(relic_id)
	if ui.message == "":
		prog().upgrade_relic(relic_id)
		ui.sfx("buy")
		ui.message = "%s upgraded." % db().relics[relic_id]["name"]
		ui.save_profile()
	show_champions(champ_id)

# ---------- quests, challenges and achievements ----------
const PERIOD_TITLES = {"daily": "DAILY QUESTS", "weekly": "WEEKLY QUESTS", "monthly": "MONTHLY CHALLENGES"}
var quests_scroll = null       # the Quests page's scroll list (tests read it)
var quest_filter = "open"      # achievements shown: "open" or "all"
var achievement_group = "account"   # "account" or "champions"
var achievement_champion = ""  # the champion shown on the Champions tab

func show_quests():
	var keep = quests_scroll.scroll_vertical if ui.screen == "quests" and is_instance_valid(quests_scroll) else 0
	ui.screen = "quests"
	var g = ui.goals
	var now = ui.local_now()
	if g.refresh(now):
		ui.saves.save(ui.PROFILE, ui.profile)
	var top = _header("Quests")
	# The whole page scrolls as one list, so the achievements get the full screen height (on a phone the quest
	# panels above them used to leave only a sliver for their own small list).
	var page_scroll = ScrollContainer.new()
	page_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	top.add_child(page_scroll)
	quests_scroll = page_scroll
	_restore_scroll(page_scroll, keep)   # claiming or switching a tab redraws the page: stay where you were
	var page = VBoxContainer.new()
	page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page.add_theme_constant_override("separation", 12)
	page_scroll.add_child(page)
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
	var new_looks = ui.cosmetics().unseen().size() if ui.cosmetics() != null else 0
	var cos_b = ui._add_button(row, "Cosmetics (%d new)" % new_looks if new_looks > 0 else "Cosmetics", show_cosmetics)
	cos_b.name = "CosmeticsButton"
	cos_b.tooltip_text = "Card backs, board themes and Nexus styles your achievements unlock"
	cos_b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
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
	var grid = GridContainer.new()
	grid.columns = 3
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 10)
	page.add_child(grid)
	var list = g.achievements(group) if group != "" else []
	if quest_filter == "open":
		list = list.filter(func(id): return not g.is_claimed(id))
	# Ready to claim first, then the closest to done.
	var keys = g.batch(func():
		var k = {}
		for id in list:
			k[id] = [not g.can_claim(id), -float(g.progress(id)) / max(1, int(g.quest(id)["target"]))]
		return k)
	list.sort_custom(func(a, b): return keys[a] < keys[b])
	for id in list:
		# Cells build as they scroll into view (LazyList); a built cell grows to fit its text.
		LazyList.slot(grid, Vector2(390, 96), func(slot): _quest_row(_panel(slot, Vector2(390, 0)), id, now), true)
	if list.is_empty() and group != "":
		ui._add_label(grid, "Every achievement here is claimed." if quest_filter == "open" else "No achievements.", 13, UITheme.DIM)
	ui.render_count += 1

# Puts a redrawn page's scroll list back where it was, once the new page has been laid out.
func _restore_scroll(sc, v):
	if v <= 0 or not sc.is_inside_tree():
		return
	sc.get_tree().process_frame.connect(func(): if is_instance_valid(sc): sc.scroll_vertical = v, CONNECT_ONE_SHOT)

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
# ---------- cosmetics ----------
var cosmetics_screen = null

func show_cosmetics():
	ui.screen = "cosmetics"
	var page = _header("Cosmetics", true, show_quests)
	if cosmetics_screen == null:
		cosmetics_screen = load(COSMETICS_SCREEN).new(ui)
	cosmetics_screen.show(page)
	ui.message = ""
	ui.render_count += 1

var battles_tab = "local"
var local = null
var sim_screen = null
var history_screen = null
var run_history_screen = null
var tournament_screen = null

func tournament():
	if tournament_screen == null:
		tournament_screen = load(TOURNAMENT_SCREEN).new(ui)
	return tournament_screen

func show_battles():
	ui.screen = "battles"
	var page = _header("Battles")
	var tabs = HBoxContainer.new()
	page.add_child(tabs)
	for t in [["local", "Play local"], ["sim", "Simulation"], ["tournament", "Tournament"], ["history", "History"], ["runs", "Runs"], ["set", "Set battles"]]:
		UITheme.tab(ui._add_button(tabs, t[1], func(): battles_tab = t[0]; show_battles()), battles_tab == t[0]).custom_minimum_size = Vector2(0, 36)
	if battles_tab == "local":
		if local == null:
			local = LocalScreen.new(ui)
		local.show(page)
		ui.render_count += 1
		return
	if battles_tab == "history":
		if history_screen == null:
			history_screen = load(HISTORY_SCREEN).new(ui)
		history_screen.show(page)
		ui.render_count += 1
		return
	if battles_tab == "runs":
		if run_history_screen == null:
			run_history_screen = load(RUN_HISTORY_SCREEN).new(ui)
		run_history_screen.show(page)
		ui.render_count += 1
		return
	if battles_tab == "tournament":
		tournament().show(page)
		ui.render_count += 1
		return
	if battles_tab == "sim":
		if sim_screen == null:
			sim_screen = load(SIM_SCREEN).new(ui)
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
# A brand-new profile is offered the guided adventure once, on the main menu (Start or Skip).
func wants_tutorial_offer() -> bool:
	var p = ui.profile
	return not p.get("tutorial_prompted", false) and p.get("tutorials", {}).is_empty() and int(p.get("adventures", {}).get("started", 0)) == 0 \
		and not ui.Tutorial.guided().is_empty() and ui.PROFILE != "sandbox"

func _tutorial_offer(page):
	var panel = PanelContainer.new()
	panel.name = "TutorialOffer"
	panel.add_theme_stylebox_override("panel", UITheme.glow_box(Color(0.03, 0.05, 0.15, 0.95), UITheme.GOLD, Color(UITheme.GOLD, 0.25), 1, 10, 12))
	panel.position = Vector2(680, 590)
	panel.custom_minimum_size.x = 540
	panel.z_index = 5
	page.add_child(panel)
	var v = VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	panel.add_child(v)
	UITheme.heading(ui._add_label(v, "NEW HERE?", 14), 14, UITheme.GOLD, 3, 700)
	ui._add_label(v, "Take the guided tutorial: a short first adventure that teaches battles, the map and rewards.", 14)
	var row = HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	v.add_child(row)
	UITheme.primary(ui._add_button(row, "Start tutorial", ui.start_guided_tutorial)).name = "StartTutorial"
	ui._add_button(row, "Skip", ui.skip_guided_tutorial).name = "SkipTutorialOffer"

func show_tutorials():
	ui.screen = "tutorials"
	var page = _header("Tutorial")
	ui._add_label(page, "Short lessons with a guide at your side. Each one is a small battle; the tips move on as you play.", 14, UITheme.DIM)
	var done = ui.profile.get("tutorials", {})
	var all = ui.Tutorial.lessons()
	var g = ui.Tutorial.guided()
	if not g.is_empty():
		var gp = PanelContainer.new()
		gp.name = "GuidedAdventure"
		gp.add_theme_stylebox_override("panel", UITheme.glass(true))
		gp.custom_minimum_size = Vector2(1214, 0)
		page.add_child(gp)
		var grow = HBoxContainer.new()
		grow.add_theme_constant_override("separation", 14)
		gp.add_child(grow)
		var gcol = VBoxContainer.new()
		gcol.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grow.add_child(gcol)
		UITheme.caption(ui._add_label(gcol, "GUIDED ADVENTURE", 12))
		UITheme.heading(ui._add_label(gcol, str(g.get("name", "")).to_upper(), 22), 22, UITheme.GOLD, 3, 700)
		ui._add_label(gcol, str(g.get("description", "")), 13, UITheme.DIM)
		var champ = ui.db.champions.get(g.get("champion", ""), {})
		ui._add_label(gcol, ("You play %s. " % champ["name"] if champ.has("name") else "") + ("Done" if done.has(g["id"]) else "About 10 minutes. No progress is lost or won."), 12, UITheme.GOOD if done.has(g["id"]) else UITheme.FAINT)
		var gb = ui._add_button(grow, "Again" if done.has(g["id"]) else "Start", ui.start_guided_tutorial)
		gb.name = "StartGuided"
		if not done.has(g["id"]):
			UITheme.primary(gb)
		gb.custom_minimum_size = Vector2(110, 44)
		gb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		UITheme.caption(ui._add_label(page, "LESSONS", 12))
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
# The Settings screen lives in settings_screen.gd (tabs: gameplay, display, sound, accessibility, controls).
var settings_screen = null

func show_settings():
	if settings_screen == null:
		settings_screen = load(SETTINGS_SCREEN).new(self)
	settings_screen.show()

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
	var found_art = art_credit_lines()
	ui._add_label(v, "Card, relic, power and adventure pictures were made for this game%s. Fonts: Cinzel, SIL Open Font License; DejaVu Sans (symbols), DejaVu Fonts licence." % (
		", except the found artworks listed below" if not found_art.is_empty() else ""), 12, UITheme.DIM)
	for line in found_art:
		var row = VBoxContainer.new()
		row.add_theme_constant_override("separation", 0)
		v.add_child(row)
		ui._add_label(row, line[0], 15, UITheme.TEXT)
		ui._add_label(row, line[1], 12, UITheme.DIM)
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

# Found artworks (public domain, CC0) used as card and relic pictures: res://assets/credits/art_*.json, one file per
# tool that fetched them. [title line, detail line] each, the line naming the card it shows. None ship today: the
# museum pictures of Worlds Beyond and boss loot were replaced with themed art made for the game (2026-12-05).
const ART_CREDIT_DIR = "res://assets/credits"

func art_credit_lines():
	var out = []
	if not DirAccess.dir_exists_absolute(ART_CREDIT_DIR):
		return out
	var names = Array(DirAccess.get_files_at(ART_CREDIT_DIR)).filter(func(n): return n.begins_with("art_") and n.ends_with(".json"))
	names.sort()
	for n in names:
		var data = JSON.parse_string(FileAccess.get_file_as_string(ART_CREDIT_DIR.path_join(n)))
		if not data is Dictionary:
			continue
		for c in data.get("credits", []):
			var id = str(c.get("id", ""))
			var shown = ui.db.cards.get(id, ui.db.relics.get(id, {})).get("name", id) if ui.db != null else id
			out.append(["%s  -  %s" % [c.get("title", ""), c.get("artist", "")],
				"%s   -   %s, %s   -   %s   -   %s" % [shown, c.get("source", ""), c.get("date", ""), c.get("license", ""), c.get("page", "")]])
	return out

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

# ---------- settings changes (the Settings screen and tests call these) ----------
func capture_key(id):
	ui.key_capture = id
	if settings_screen == null:
		settings_screen = load(SETTINGS_SCREEN).new(self)
	settings_screen.tab = "controls"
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


# The Realmsworn wordmark (assets/logo/wordmark.png, drawn by tools/art/logo/make_logo.py); a text title stands
# in if the picture is missing. Its tooltip and name carry the game's name for screen readers and tests.
func _title_logo(parent):
	var tex = load(LOGO_WORDMARK) if ResourceLoader.exists(LOGO_WORDMARK) else null
	if tex is Texture2D:
		var pic = TextureRect.new()
		pic.name = "TitleLogo"
		pic.texture = tex
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT
		var h = UITheme.fs(118)
		pic.custom_minimum_size = Vector2(h * tex.get_width() / float(tex.get_height()), h)
		pic.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		pic.tooltip_text = GameInfo.NAME
		pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		parent.add_child(pic)
		return pic
	var t2 = ui._add_label(parent, GameInfo.NAME.to_upper(), 78)
	t2.name = "TitleLogo"
	UITheme.heading(t2, 78, Color("#d6a64e"), 4, 900)
	t2.add_theme_color_override("font_outline_color", Color("#2a1a06"))
	t2.add_theme_constant_override("outline_size", 6)
	t2.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
	t2.add_theme_constant_override("shadow_offset_y", 4)
	return t2
