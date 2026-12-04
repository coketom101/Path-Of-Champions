extends RefCounted
# Battles > Tournament. Set up a round robin (bots only) or a 4/8-deck bracket that you can enter with your own
# deck; bots play their matches a few milliseconds per frame, your matches open as normal battles and their
# results come back here. The tournament is kept in the profile (profile["tournament"]), so it survives a restart.
# The rules live in src/sim/tournament.gd.
const UITheme = preload("res://src/ui/ui_theme.gd")
const Tournament = preload("res://src/sim/tournament.gd")
const SimScreen = preload("res://src/ui/sim_screen.gd")

const LEVELS = [["easy", "Easy"], ["normal", "Normal"], ["hard", "Hard"]]
const FRAME_MS = 12

var ui
var t = null                  # the Tournament (active or finished), or null
var format = "bracket"
var size = 4                  # bracket size, or round robin deck count
var best_of = 1
var games = 2                 # round robin games per pairing
var level = "normal"
var seed_value = 1
var yours = ""                # your deck in a bracket ("" = bots only)
var picks = []                # entrant decks for the setup (bots)
var running = false
var confirm_new = false
var _timer = null

func _init(main_ui):
	ui = main_ui
	var saved = ui.profile.get("tournament", {})
	if typeof(saved) == TYPE_DICTIONARY and not saved.is_empty():
		t = Tournament.new(ui.db, saved)
		if not _decks_known():
			t = null

func _decks_known():
	for e in t.state.get("entrants", []):
		if not ui.db.decks.has(e["deck"]):
			return false
	return true

# Decks bots can use (champion decks), plus your own decks for "your deck".
func deck_ids():
	var sim = SimScreen.new(ui)
	return sim.deck_ids()

func _name(id):
	return str(ui.db.decks.get(id, {}).get("name", id))

func save():
	ui.profile["tournament"] = {} if t == null else t.state
	ui.save_profile()

func _fill_picks():
	var ids = deck_ids()
	var want = size - (1 if format == "bracket" and yours != "" else 0)
	var out = []
	for id in picks:
		if ids.has(id) and out.size() < want and id != yours:
			out.append(id)
	for id in ids:
		if out.size() >= want:
			break
		if not out.has(id) and id != yours:
			out.append(id)
	picks = out

func entrants():
	_fill_picks()
	var out = []
	if format == "bracket" and yours != "":
		out.append({"deck": yours, "name": "You (%s)" % _name(yours), "you": true})
	for id in picks:
		out.append({"deck": id, "level": level})
	return out

func start():
	var why = Tournament.why_not(format, entrants())
	if why != "":
		ui.message = why
		refresh()
		return
	t = Tournament.new(ui.db)
	t.start(format, entrants(), {"seed": seed_value, "games": games, "best_of": best_of, "level": level})
	confirm_new = false
	save()
	run()

func new_tournament():
	if not confirm_new:
		confirm_new = true
		refresh()
		return
	confirm_new = false
	stop()
	t = null
	save()
	refresh()

# Bot matches play in the background until your match is next or the tournament ends.
func run():
	if t == null:
		return
	running = true
	if not ui.is_inside_tree():
		t.run_bots()
		running = false
		save()
		refresh()
		return
	if _timer == null or not is_instance_valid(_timer):
		_timer = Timer.new()
		_timer.wait_time = 0.02
		_timer.timeout.connect(_tick)
		ui.add_child(_timer)
	_timer.start()
	refresh()

func stop():
	running = false
	if _timer != null and is_instance_valid(_timer):
		_timer.stop()

func _tick():
	if t == null or ui.screen != "battles" or ui.menus.battles_tab != "tournament":
		stop()
		return
	var before = t.games_played()
	var done = t.step(FRAME_MS)
	if done:
		stop()
		save()
		refresh()
	elif t.games_played() != before:
		save()
		refresh()

func play_yours():
	var i = t.next_match()
	if i < 0 or not t.state["matches"][i]["you"]:
		return
	ui.start_config(t.your_battle(i), t.seed_for_next_game())
	save()

# Called by main when a tournament battle ends: winner is the seat that won (0 you, 1 the bot, else a draw).
func battle_over(cfg, winner_seat):
	if t == null:
		return
	var i = int(cfg.get("tournament_match", -1))
	if i < 0 or i >= t.state["matches"].size():
		return
	var m = t.state["matches"][i]
	var es = t.state["entrants"]
	var mine = m["a"] if es[m["a"]]["you"] else m["b"]
	var foe = m["b"] if mine == m["a"] else m["a"]
	t.record_game(i, mine if winner_seat == 0 else (foe if winner_seat == 1 else -1), {"rounds": ui.game.round_num if ui.game != null else 0})
	# Winning the whole bracket counts for quests and achievements, once.
	var champ = int(t.state.get("champion", -1))
	if champ >= 0 and es[champ].get("you", false) and not t.state.get("goal_counted", false) and ui.goals != null:
		t.state["goal_counted"] = true
		ui.goals.record_event({"tournaments_won": 1}, ui.local_now())
		ui.saves.save(ui.PROFILE, ui.profile)
	save()

func refresh():
	if ui.screen == "battles" and ui.menus.battles_tab == "tournament":
		ui.menus.show_battles()

# ---------- screen ----------
func show(page):
	if t == null:
		_setup(page)
	else:
		_view(page)

func _setup(page):
	_fill_picks()
	var panel = PanelContainer.new()
	page.add_child(panel)
	var v = VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	panel.add_child(v)
	var row = HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	v.add_child(row)
	ui._add_label(row, "Format", 13, UITheme.DIM)
	for f in [["bracket", "Bracket"], ["round_robin", "Round robin"]]:
		_chip(row, f[1], format == f[0], func(): format = f[0]; size = 4 if f[0] == "bracket" else 5; refresh())
	_gap(row, 20)
	if format == "bracket":
		ui._add_label(row, "Decks", 13, UITheme.DIM)
		for n in [4, 8]:
			_chip(row, str(n), size == n, func(): size = n; refresh())
		_gap(row, 20)
		ui._add_label(row, "Matches", 13, UITheme.DIM)
		for b in [[1, "Best of 1"], [3, "Best of 3"]]:
			_chip(row, b[1], best_of == b[0], func(): best_of = b[0]; refresh())
	else:
		ui._add_label(row, "Decks", 13, UITheme.DIM)
		var sp = SpinBox.new()
		sp.min_value = 3
		sp.max_value = 10
		sp.value = size
		sp.value_changed.connect(func(x): size = int(x); refresh())
		row.add_child(sp)
		_gap(row, 20)
		ui._add_label(row, "Games per pairing", 13, UITheme.DIM)
		var gp = SpinBox.new()
		gp.min_value = 1
		gp.max_value = 10
		gp.value = games
		gp.value_changed.connect(func(x): games = int(x))
		row.add_child(gp)
	var row2 = HBoxContainer.new()
	row2.add_theme_constant_override("separation", 8)
	v.add_child(row2)
	ui._add_label(row2, "Bot level", 13, UITheme.DIM)
	for l in LEVELS:
		_chip(row2, l[1], level == l[0], func(): level = l[0]; refresh())
	_gap(row2, 20)
	ui._add_label(row2, "Seed", 13, UITheme.DIM)
	var sb = SpinBox.new()
	sb.max_value = 2147483647
	sb.value = seed_value
	sb.value_changed.connect(func(x): seed_value = int(x))
	row2.add_child(sb)
	var ids = deck_ids()
	if format == "bracket":
		var row3 = HBoxContainer.new()
		row3.add_theme_constant_override("separation", 8)
		v.add_child(row3)
		ui._add_label(row3, "Your deck", 13, UITheme.DIM)
		var yp = _deck_picker(["(watch: bots only)"] , ids, yours)
		yp.item_selected.connect(func(i): yours = "" if i == 0 else ids[i - 1]; refresh())
		row3.add_child(yp)
		ui._add_label(row3, "You play your own matches; bots play the rest.", 12, UITheme.FAINT)
	var head = ui._add_label(v, "ENTRANTS", 13)
	UITheme.caption(head)
	var grid = GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 6)
	v.add_child(grid)
	if format == "bracket" and yours != "":
		var you = ui._add_label(grid, "You: " + _name(yours), 14, UITheme.GOLD)
		you.custom_minimum_size = Vector2(300, 32)
	for k in range(picks.size()):
		var p = _deck_picker([], ids, picks[k])
		p.custom_minimum_size = Vector2(300, 32)
		p.item_selected.connect(func(i): picks[k] = ids[i]; refresh())
		grid.add_child(p)
	var bottom = HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 12)
	page.add_child(bottom)
	var why = Tournament.why_not(format, entrants())
	var note = ui._add_label(bottom, why if why != "" else _summary(), 13, UITheme.BAD if why != "" else UITheme.DIM)
	note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var go = UITheme.primary(ui._add_button(bottom, "Start tournament", start))
	go.custom_minimum_size.x = 200
	go.disabled = why != ""

func _summary():
	if format == "round_robin":
		var pairs = size * (size - 1) / 2
		return "%d decks, %d pairings, %d games in all. A won game is worth 1 point." % [size, pairs, pairs * games]
	return "%d decks, single elimination, best of %d. %s" % [size, best_of, "You play your own matches." if yours != "" else "Bots play every match."]

func _view(page):
	var st = t.state
	var bar = PanelContainer.new()
	page.add_child(bar)
	var row = HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	bar.add_child(row)
	var title = ui._add_label(row, ("Round robin" if st["format"] == "round_robin" else "Bracket") + "  -  %d games played" % t.games_played(), 15)
	UITheme.heading(title, 15, UITheme.TEXT, 1, 700)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if t.is_over():
		var w = t.winner()
		var champ = ui._add_label(row, "WINNER: " + (st["entrants"][w]["name"] if w >= 0 else "-"), 15)
		UITheme.heading(champ, 15, UITheme.GOLD, 2, 700)
		champ.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	elif t.waiting_for_you():
		UITheme.primary(ui._add_button(row, "Play your match", play_yours)).custom_minimum_size.x = 190
	elif running:
		ui._add_label(row, "Bots are playing...", 13, UITheme.DIM).size_flags_vertical = Control.SIZE_SHRINK_CENTER
		ui._add_button(row, "Pause", func(): stop(); refresh())
	else:
		UITheme.primary(ui._add_button(row, "Play bot matches", run))
	var nb = ui._add_button(row, "Sure? Discard it" if confirm_new else "New tournament", new_tournament)
	if confirm_new:
		nb.add_theme_color_override("font_color", UITheme.BAD)
	var scroll = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(scroll)
	if st["format"] == "bracket":
		_bracket(scroll)
	else:
		_table(scroll)

func _table(scroll):
	var cols = HBoxContainer.new()
	cols.add_theme_constant_override("separation", 24)
	scroll.add_child(cols)
	var grid = GridContainer.new()
	grid.columns = 7
	grid.add_theme_constant_override("h_separation", 18)
	grid.add_theme_constant_override("v_separation", 6)
	cols.add_child(grid)
	for h in ["#", "DECK", "PLAYED", "WON", "LOST", "DRAWN", "POINTS"]:
		UITheme.caption(ui._add_label(grid, h, 12))
	var rank = 0
	for r in t.standings():
		rank += 1
		var lead = rank == 1 and t.is_over()
		ui._add_label(grid, str(rank), 14, UITheme.GOLD if lead else UITheme.DIM)
		var n = ui._add_label(grid, r["name"], 14, UITheme.GOLD if lead else UITheme.TEXT)
		n.custom_minimum_size.x = 260
		for k in ["played", "won", "lost", "drawn", "points"]:
			ui._add_label(grid, str(r[k]), 14, UITheme.TEXT if k == "points" else UITheme.DIM)
	var list = VBoxContainer.new()
	list.add_theme_constant_override("separation", 4)
	cols.add_child(list)
	UITheme.caption(ui._add_label(list, "PAIRINGS", 12))
	for m in t.state["matches"]:
		var es = t.state["entrants"]
		var done = m["games"].size() >= t.state["games"]
		var line = ui._add_label(list, "%s  %d - %d  %s%s" % [es[m["a"]]["name"], m["wins"][0], m["wins"][1], es[m["b"]]["name"],
			"" if done else "  (%d/%d)" % [m["games"].size(), t.state["games"]]], 13, UITheme.TEXT if done else UITheme.FAINT)
		line.autowrap_mode = TextServer.AUTOWRAP_OFF

func _bracket(scroll):
	var cols = HBoxContainer.new()
	cols.add_theme_constant_override("separation", 28)
	scroll.add_child(cols)
	var total = t.rounds_total()
	var slots = t.state["entrants"].size() / 2
	for rnd in range(1, total + 1):
		var col = VBoxContainer.new()
		col.add_theme_constant_override("separation", 10)
		col.custom_minimum_size.x = 280
		col.alignment = BoxContainer.ALIGNMENT_CENTER
		col.size_flags_vertical = Control.SIZE_EXPAND_FILL
		cols.add_child(col)
		var names = {1: "Round 1", total: "Final"}
		if total == 3 and rnd == 2:
			names[2] = "Semi-finals"
		elif total == 2 and rnd == 1:
			names[1] = "Semi-finals"
		UITheme.caption(ui._add_label(col, str(names.get(rnd, "Round %d" % rnd)).to_upper(), 12))
		var ms = t.round_matches(rnd)
		for k in range(slots):
			_match_box(col, ms[k] if k < ms.size() else -1)
		slots = max(1, slots / 2)

func _match_box(col, i):
	var panel = PanelContainer.new()
	var you = i >= 0 and t.state["matches"][i]["you"]
	var next = i >= 0 and t.next_match() == i
	panel.add_theme_stylebox_override("panel", UITheme.box(Color(0.03, 0.05, 0.14, 0.95), UITheme.GOLD if next and you else Color(UITheme.LINE_BRIGHT, 0.5), 1, 8))
	col.add_child(panel)
	var v = VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	panel.add_child(v)
	if i < 0:
		ui._add_label(v, "to be decided", 13, UITheme.FAINT)
		ui._add_label(v, " ", 13)
		return
	var m = t.state["matches"][i]
	var es = t.state["entrants"]
	for s in range(2):
		var e = m["a"] if s == 0 else m["b"]
		var line = HBoxContainer.new()
		v.add_child(line)
		var won = m["winner"] == e
		var lost = m["winner"] >= 0 and not won
		var n = ui._add_label(line, es[e]["name"], 14, UITheme.GOLD if won else (UITheme.FAINT if lost else UITheme.TEXT))
		n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		n.clip_text = true
		ui._add_label(line, str(m["wins"][s]), 14, UITheme.GOLD if won else UITheme.DIM)

func _chip(row, text, active, cb):
	var b = ui._add_button(row, text, cb)
	b.add_theme_font_override("font", ThemeDB.fallback_font)
	b.add_theme_font_size_override("font_size", 12)
	UITheme.chip(b, active)
	b.custom_minimum_size = Vector2(0, 28)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return b

func _gap(row, w):
	var g = Control.new()
	g.custom_minimum_size.x = w
	row.add_child(g)

func _deck_picker(extra, ids, current):
	var p = OptionButton.new()
	p.add_theme_font_override("font", ThemeDB.fallback_font)
	p.fit_to_longest_item = false
	p.custom_minimum_size = Vector2(260, 32)
	for x in extra:
		p.add_item(x)
	for k in range(ids.size()):
		p.add_item(_name(ids[k]))
		if ids[k] == current:
			p.select(k + extra.size())
	return p
