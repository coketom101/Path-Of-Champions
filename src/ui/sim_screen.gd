extends RefCounted
# Simulation: two bots play many seeded games and the screen shows who wins and how. "Matchup" plays one deck
# against another; "All decks" plays Side 1's deck against every deck in turn. Results show win rates, game
# length and Nexus damage; Cards shows how often each card was played and how often its side won when it was.
# The games run a few milliseconds per frame (BatchSim.step), so the screen stays responsive.
const UITheme = preload("res://src/ui/ui_theme.gd")
const Vocab = preload("res://src/content/vocabulary.gd")
const BatchSim = preload("res://src/sim/batch_sim.gd")

const LEVELS = [["easy", "Easy"], ["normal", "Normal"], ["hard", "Hard"]]
const FRAME_MS = 12

var ui
var view = "matchup"          # "matchup" or "all"
var results_tab = "results"   # "results" or "cards"
var card_side = 0
var sides = [{"deck": "", "level": "normal", "style": "midrange"}, {"deck": "", "level": "normal", "style": "midrange"}]
var games = 20
var first_seed = 1
var nexus = 20
var sim = null                # the last (or running) BatchSim
var running = false
var _progress = null
var _timer = null

func _init(main_ui):
	ui = main_ui

# Decks a bot can use: every deck with a champion (falls back to every deck with cards).
func deck_ids():
	var out = []
	var any = []
	for id in ui.db.decks:
		var deck = ui.db.decks[id]
		if deck.get("cards", {}).is_empty() or deck.get("format", "") == "enemy":   # foes' weaker deck copies
			continue
		any.append(id)
		for c in deck["cards"]:
			if ui.db.cards.has(c) and ui.db.cards[c].get("champion", false):
				out.append(id)
				break
	if out.is_empty():
		out = any
	out.sort_custom(func(a, b): return _deck_name(a) < _deck_name(b))
	return out

func _deck_name(id):
	return str(ui.db.decks.get(id, {}).get("name", id))

func _fill_defaults():
	var ids = deck_ids()
	for s in range(2):
		if not ui.db.decks.has(sides[s]["deck"]) and not ids.is_empty():
			sides[s]["deck"] = ids[min(s, ids.size() - 1)]

func show(page):
	_fill_defaults()
	var top = PanelContainer.new()
	page.add_child(top)
	var row = HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	top.add_child(row)
	var vcol = VBoxContainer.new()
	row.add_child(vcol)
	UITheme.caption(ui._add_label(vcol, "PLAY", 12))
	var vrow = HBoxContainer.new()
	vrow.add_theme_constant_override("separation", 6)
	vcol.add_child(vrow)
	UITheme.chip(ui._add_button(vrow, "Matchup", set_view.bind("matchup")), view == "matchup")
	UITheme.chip(ui._add_button(vrow, "All decks", set_view.bind("all")), view == "all")
	_number(row, "GAMES", games, 1, 1000, func(v): games = int(v))
	_number(row, "FIRST SEED", first_seed, 1, 2147483647, func(v): first_seed = int(v))
	_number(row, "NEXUS", nexus, 1, 99, func(v): nexus = int(v))
	var spacer = Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(spacer)
	_progress = ui._add_label(row, progress_text(), 13, UITheme.DIM)
	_progress.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var go = ui._add_button(row, "Stop" if running else "Run", stop if running else run)
	UITheme.primary(go)
	go.custom_minimum_size = Vector2(130, 44)
	ui._add_label(page, "Seats swap every other game; each side keeps its bot and deck.", 12, UITheme.FAINT)
	var body = HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 14)
	page.add_child(body)
	var left = VBoxContainer.new()
	left.custom_minimum_size = Vector2(380, 0)
	left.add_theme_constant_override("separation", 10)
	body.add_child(left)
	for s in range(2):
		_side_panel(left, s)
	_results_panel(body)
	if running and ui.is_inside_tree():
		_timer = Timer.new()
		_timer.wait_time = 0.016
		_timer.timeout.connect(_on_timer)
		page.add_child(_timer)
		_timer.start()

func _number(parent, title, value, lo, hi, on_change):
	var col = VBoxContainer.new()
	parent.add_child(col)
	UITheme.caption(ui._add_label(col, title, 12))
	var sb = SpinBox.new()
	sb.min_value = lo
	sb.max_value = hi
	sb.value = value
	sb.custom_minimum_size = Vector2(110, 0)
	sb.value_changed.connect(on_change)
	col.add_child(sb)

func _side_panel(parent, s):
	var panel = PanelContainer.new()
	parent.add_child(panel)
	var v = VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	panel.add_child(v)
	var t = ui._add_label(v, "SIDE %d" % (s + 1), 18)
	UITheme.heading(t, 18, UITheme.GOLD if s == 0 else Color(0.55, 0.75, 1.0), 3, 700)
	var lv = HBoxContainer.new()
	lv.add_theme_constant_override("separation", 4)
	v.add_child(lv)
	for l in LEVELS:
		var b = ui._add_button(lv, l[1], set_level.bind(s, l[0]))
		UITheme.chip(b, sides[s]["level"] == l[0])
		b.custom_minimum_size = Vector2(70, 30)
	var style = OptionButton.new()
	style.add_theme_font_override("font", ThemeDB.fallback_font)
	for i in range(Vocab.PERSONALITIES.size()):
		style.add_item("Style: " + Vocab.PERSONALITIES[i].capitalize())
		if Vocab.PERSONALITIES[i] == sides[s]["style"]:
			style.select(i)
	style.item_selected.connect(func(i): sides[s]["style"] = Vocab.PERSONALITIES[i])
	v.add_child(style)
	if s == 1 and view == "all":
		ui._add_label(v, "Plays every deck in turn (%d decks)." % deck_ids().size(), 13, UITheme.DIM)
		return
	var pick = OptionButton.new()
	pick.add_theme_font_override("font", ThemeDB.fallback_font)
	var ids = deck_ids()
	for i in range(ids.size()):
		pick.add_item(_deck_name(ids[i]))
		if ids[i] == sides[s]["deck"]:
			pick.select(i)
	pick.item_selected.connect(func(i): sides[s]["deck"] = ids[i])
	v.add_child(pick)

func _results_panel(body):
	var panel = PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(panel)
	var v = VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	panel.add_child(v)
	var tabs = HBoxContainer.new()
	v.add_child(tabs)
	for t in [["results", "Results"], ["cards", "Cards"]]:
		UITheme.tab(ui._add_button(tabs, t[1], set_results_tab.bind(t[0])), results_tab == t[0]).custom_minimum_size = Vector2(0, 34)
	if sim == null or sim.games_done() == 0:
		ui._add_label(v, "The first results appear when a game finishes." if running else "Pick two bots and decks, then Run. Results appear here as the games finish.", 14, UITheme.DIM)
		return
	var scroll = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(scroll)
	var list = VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 6)
	scroll.add_child(list)
	if results_tab == "cards":
		_card_table(list)
	elif sim.matchups.size() == 1:
		_matchup_summary(list, 0)
	else:
		_all_decks_table(list)

func _side_label(s):
	var m = sim.matchups[0]
	var side = m["a"] if s == 0 else m["b"]
	return "%s (%s)" % [_deck_name(side["deck"]), str(side["level"]).capitalize()]

func _matchup_summary(list, index):
	var st = sim.stats(index)
	var m = sim.matchups[index]
	var tiles = HBoxContainer.new()
	tiles.add_theme_constant_override("separation", 12)
	list.add_child(tiles)
	_win_tile(tiles, _side_label(0), st["win_rate"][0], UITheme.GOLD)
	_win_tile(tiles, _side_label(1), st["win_rate"][1], Color(0.55, 0.75, 1.0))
	list.add_child(win_bar(st))
	var lines = [
		["Wins", "%d  -  %d   (draws %d)" % [st["wins"][0], st["wins"][1], st["draws"]]],
		["Win rate", "%d%%  -  %d%%" % [round(st["win_rate"][0] * 100), round(st["win_rate"][1] * 100)]],
		["Average rounds", "%.1f" % st["avg_rounds"]],
		["Nexus damage dealt", "%.1f  -  %.1f" % [st["avg_damage"][0], st["avg_damage"][1]]],
		["Cards played", "%.1f  -  %.1f" % [st["avg_played"][0], st["avg_played"][1]]],
		["Won by the first seat", "%d of %d" % [st["first_seat_wins"], st["games"]]],
		["Games", "%d of %d, seeds %d to %d" % [st["games"], m["games"], m["first_seed"], m["first_seed"] + st["games"] - 1]]]
	if st["stalls"] > 0:
		lines.append(["Stalled (counted as draws)", str(st["stalls"])])
	var grid = GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 24)
	list.add_child(grid)
	for l in lines:
		UITheme.caption(ui._add_label(grid, str(l[0]).to_upper(), 12))
		ui._add_label(grid, l[1], 15)

func _win_tile(parent, title, rate, color):
	var panel = PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", UITheme.box(Color(0.02, 0.03, 0.10, 0.9), Color(color, 0.6), 1, 8))
	parent.add_child(panel)
	var v = VBoxContainer.new()
	panel.add_child(v)
	var t = ui._add_label(v, title.to_upper(), 13)
	UITheme.heading(t, 13, color, 2, 700)
	var big = ui._add_label(v, "%d%%" % round(rate * 100), 40)
	UITheme.heading(big, 40, UITheme.TEXT, 1, 700)
	UITheme.caption(ui._add_label(v, "WINS", 11))

# Side 1's share of wins in gold, draws grey, Side 2's in blue.
func win_bar(st):
	var bar = HBoxContainer.new()
	bar.custom_minimum_size = Vector2(0, 18)
	bar.add_theme_constant_override("separation", 0)
	var parts = [[st["wins"][0], UITheme.GOLD], [st["draws"], Color(0.4, 0.4, 0.45)], [st["wins"][1], Color(0.45, 0.65, 1.0)]]
	for p in parts:
		if p[0] <= 0:
			continue
		var r = ColorRect.new()
		r.color = p[1]
		r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		r.size_flags_stretch_ratio = float(p[0])
		bar.add_child(r)
	return bar

func _all_decks_table(list):
	var total = sim.stats()
	var head = ui._add_label(list, "%s  vs  every deck" % _side_label(0), 16)
	UITheme.heading(head, 16, UITheme.TEXT, 1, 700)
	ui._add_label(list, "Overall: %d%% wins over %d games, %.1f rounds on average" % [round(total["win_rate"][0] * 100), total["games"], total["avg_rounds"]], 14, UITheme.DIM)
	var grid = GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 18)
	grid.add_theme_constant_override("v_separation", 4)
	list.add_child(grid)
	for h in ["OPPONENT", "GAMES", "WIN %", "ROUNDS", "DAMAGE"]:
		UITheme.caption(ui._add_label(grid, h, 12))
	for row in matchup_rows():
		ui._add_label(grid, row["name"], 14)
		ui._add_label(grid, str(row["games"]), 14, UITheme.DIM)
		ui._add_label(grid, "%d%%" % round(row["win_rate"] * 100), 14, UITheme.GOOD if row["win_rate"] >= 0.5 else UITheme.BAD)
		ui._add_label(grid, "%.1f" % row["avg_rounds"], 14, UITheme.DIM)
		ui._add_label(grid, "%.1f" % row["avg_damage"], 14, UITheme.DIM)

# One row per opponent that has finished games, worst matchup for Side 1 first.
func matchup_rows():
	var out = []
	for i in range(sim.matchups.size()):
		var st = sim.stats(i)
		if st["games"] == 0:
			continue
		out.append({"deck": sim.matchups[i]["b"]["deck"], "name": _deck_name(sim.matchups[i]["b"]["deck"]), "games": st["games"],
			"win_rate": st["win_rate"][0], "avg_rounds": st["avg_rounds"], "avg_damage": st["avg_damage"][0]})
	out.sort_custom(func(a, b): return a["win_rate"] < b["win_rate"] if a["win_rate"] != b["win_rate"] else a["name"] < b["name"])
	return out

func _card_table(list):
	var pick = HBoxContainer.new()
	pick.add_theme_constant_override("separation", 6)
	list.add_child(pick)
	for s in range(2):
		UITheme.chip(ui._add_button(pick, "Side %d" % (s + 1), set_card_side.bind(s)), card_side == s)
	ui._add_label(list, "Games where the card was played, and how often its side won those games.", 12, UITheme.FAINT)
	var grid = GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 24)
	grid.add_theme_constant_override("v_separation", 3)
	list.add_child(grid)
	for h in ["CARD", "PLAYED IN", "WON"]:
		UITheme.caption(ui._add_label(grid, h, 12))
	for c in sim.card_stats(card_side).slice(0, 60):
		ui._add_label(grid, str(ui.db.cards.get(c["id"], {}).get("name", c["id"])), 14)
		ui._add_label(grid, "%d game%s" % [c["games"], "" if c["games"] == 1 else "s"], 14, UITheme.DIM)
		ui._add_label(grid, "%d%%" % round(c["win_rate"] * 100), 14, UITheme.GOOD if c["win_rate"] >= 0.5 else UITheme.BAD)

func progress_text():
	if sim == null:
		return ""
	var done = sim.games_done()
	var total = sim.total_games()
	if running:
		return "Playing game %d of %d" % [min(done + 1, total), total]
	if done < total:
		return "Stopped after %d of %d games" % [done, total]
	return "%d games played" % total

# ---------- actions ----------
func refresh():
	ui.menus.show_battles()

func set_view(v):
	view = v
	refresh()

func set_level(s, l):
	sides[s]["level"] = l
	refresh()

func set_results_tab(t):
	results_tab = t
	refresh()

func set_card_side(s):
	card_side = s
	refresh()

# Builds the queue of matchups from the current settings.
func build():
	_fill_defaults()
	var out = BatchSim.new(ui.db)
	if view == "all":
		for id in deck_ids():
			var b = sides[1].duplicate()
			b["deck"] = id
			out.add_matchup(sides[0], b, games, first_seed, nexus)
	else:
		out.add_matchup(sides[0], sides[1], games, first_seed, nexus)
	return out

func run():
	sim = build()
	running = true
	results_tab = "results"
	if not ui.is_inside_tree():
		run_now()
		return
	refresh()

# Plays everything at once (tests, and anywhere outside the running game).
func run_now():
	sim.run_all()
	running = false
	refresh()

func stop():
	running = false
	refresh()

func _on_timer():
	if not running or sim == null:
		return
	var finished = sim.step(FRAME_MS)
	if finished:
		running = false
		refresh()
		return
	if _progress != null and is_instance_valid(_progress):
		_progress.text = progress_text()
	# Redraw the results now and then so they fill in as the games finish.
	if sim.games_done() > 0 and Time.get_ticks_msec() - _last_drawn > 1500:
		_last_drawn = Time.get_ticks_msec()
		refresh()

var _last_drawn = 0
