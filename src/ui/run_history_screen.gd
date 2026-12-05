extends RefCounted
# Run history (Battles > Runs): your finished and abandoned adventure runs, newest first, with filters for champion
# and result, totals for what is shown, and each run's recap (battles, best plays, powers, relics) one tap away.
# The rules live in src/progression/run_history.gd and src/progression/run_recap.gd.
const UITheme = preload("res://src/ui/ui_theme.gd")
const RunHistory = preload("res://src/progression/run_history.gd")

const RESULTS = [["", "All runs"], ["won", "Won"], ["lost", "Lost"], ["abandoned", "Abandoned"]]

var ui
var champion = ""
var result = ""
var open_time = -1      # the run whose recap is open (by its time stamp)
var confirm_clear = false
var shown = []          # the runs the last render listed (tests read it)

func _init(main_ui):
	ui = main_ui

func show(page):
	var h = ui.run_history
	var bar = PanelContainer.new()
	page.add_child(bar)
	var row = HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	bar.add_child(row)
	var cp = OptionButton.new()
	cp.add_theme_font_override("font", ThemeDB.fallback_font)
	cp.custom_minimum_size = Vector2(220, 34)
	cp.fit_to_longest_item = false
	cp.add_item("All champions")
	var seen = h.champions_seen()
	for i in range(seen.size()):
		cp.add_item(seen[i][1])
		if seen[i][0] == champion:
			cp.select(i + 1)
	cp.item_selected.connect(func(i): champion = "" if i == 0 else seen[i - 1][0]; refresh())
	row.add_child(cp)
	for r in RESULTS:
		var b = ui._add_button(row, r[1], set_result.bind(r[0]))
		b.add_theme_font_override("font", ThemeDB.fallback_font)
		b.add_theme_font_size_override("font_size", 12)
		UITheme.chip(b, result == r[0])
		b.custom_minimum_size = Vector2(0, 28)
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var spacer = Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(spacer)
	shown = h.filtered(champion, result)
	var st = RunHistory.stats(shown)
	var summary = "%d run%s" % [st["runs"], "" if st["runs"] == 1 else "s"]
	if st["won"] + st["lost"] > 0:
		summary += "  -  %d won, %d lost" % [st["won"], st["lost"]]
	if st["best_hit"] > 0:
		summary += "  -  best hit %d" % st["best_hit"]
	ui._add_label(row, summary, 13, UITheme.DIM).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if not h.runs.is_empty():
		var cb = ui._add_button(row, "Sure? Clear all" if confirm_clear else "Clear", clear)
		cb.add_theme_font_override("font", ThemeDB.fallback_font)
		cb.add_theme_font_size_override("font_size", 12)
		if confirm_clear:
			cb.add_theme_color_override("font_color", UITheme.BAD)
	var scroll = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	page.add_child(scroll)
	var list = VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 8)
	scroll.add_child(list)
	if h.runs.is_empty():
		ui._add_label(list, "No adventure runs yet. Every finished or abandoned run shows here with its best plays, the powers you picked and each battle.", 15, UITheme.DIM)
	elif shown.is_empty():
		ui._add_label(list, "No runs match these filters.", 15, UITheme.DIM)
	for r in shown:
		_row(list, r)

# "just now", "5 min ago", "3 h ago", or the date.
static func when(t):
	if t <= 0:
		return ""
	var ago = int(Time.get_unix_time_from_system()) - t
	if ago < 60:
		return "just now"
	if ago < 3600:
		return "%d min ago" % (ago / 60)
	if ago < 86400:
		return "%d h ago" % (ago / 3600)
	var d = Time.get_date_dict_from_unix_time(t)
	return "%04d-%02d-%02d" % [d["year"], d["month"], d["day"]]

static func status_text(r):
	match str(r.get("status", "")):
		"won":
			return "VICTORY"
		"lost":
			return "DEFEAT"
	return "ABANDONED"

func _row(list, r):
	var s = str(r.get("status", ""))
	var edge = UITheme.GOOD if s == "won" else (UITheme.BAD if s == "lost" else UITheme.LINE_BRIGHT)
	var panel = PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UITheme.box(Color(0.03, 0.05, 0.14, 0.95), Color(edge, 0.55), 1, 8))
	list.add_child(panel)
	var v = VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	panel.add_child(v)
	var row = HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	v.add_child(row)
	row.add_child(_champ_art(str(r.get("champion_card", ""))))
	var col = VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 2)
	row.add_child(col)
	var title = ui._add_label(col, "%s  -  %s" % [str(r.get("adventure_name", "Adventure")), str(r.get("champion_name", ""))], 15)
	UITheme.heading(title, 15, UITheme.TEXT, 1, 700)
	title.autowrap_mode = TextServer.AUTOWRAP_OFF
	title.clip_text = true
	var tot = r.get("totals", {})
	var facts = ["%d battle%s won" % [int(r.get("stats", {}).get("wins", 0)), "" if int(r.get("stats", {}).get("wins", 0)) == 1 else "s"],
		"%d Nexus damage dealt" % int(tot.get("dealt", 0)), "%d powers" % r.get("powers", []).size()]
	if int(r.get("heat", 0)) > 0:
		facts.append("heat %d" % int(r["heat"]))
	facts.append(when(int(r.get("time", 0))))
	var f = ui._add_label(col, "  -  ".join(PackedStringArray(facts.filter(func(x): return x != ""))), 12, UITheme.DIM)
	f.autowrap_mode = TextServer.AUTOWRAP_OFF
	f.clip_text = true
	var badge = ui._add_label(row, status_text(r), 16)
	UITheme.heading(badge, 16, UITheme.GOOD if s == "won" else (UITheme.BAD if s == "lost" else UITheme.GOLD), 3, 700)
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	badge.custom_minimum_size.x = 120
	badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var is_open = int(r.get("time", 0)) == open_time
	var b = ui._add_button(row, "Hide" if is_open else "Recap", toggle.bind(int(r.get("time", 0))))
	UITheme.primary(b)
	b.custom_minimum_size = Vector2(100, 38)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if is_open:
		_recap(v, r)

# The open recap: best plays, powers, relics and every battle.
func _recap(v, r):
	var sections = [["BEST PLAYS", r.get("highlights", []).map(func(h): return "%s: %s" % [str(h.get("title", "")).capitalize(), h.get("text", "")])],
		["POWERS", r.get("powers", []).map(func(p): return str(p.get("name", p.get("id", ""))))],
		["RELICS", r.get("relics", []).map(func(id): return str(ui.db.relics.get(id, {}).get("name", id)))],
		["BATTLES", r.get("battles", []).map(func(b): return "%s %s (%d rounds, %d dealt, %d taken)" % [
			"Won" if b.get("won", false) else "Lost", b.get("name", ""), int(b.get("rounds", 0)), int(b.get("dealt", 0)), int(b.get("taken", 0))])]]
	for sec in sections:
		if sec[1].is_empty():
			continue
		UITheme.caption(ui._add_label(v, sec[0], 12))
		var text = ui._add_label(v, "\n".join(PackedStringArray(sec[1])) if sec[0] in ["BATTLES", "BEST PLAYS"] else ", ".join(PackedStringArray(sec[1])), 13, UITheme.TEXT)
		text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

func _champ_art(card_id):
	var box = Control.new()
	box.custom_minimum_size = Vector2(64, 64)
	box.clip_contents = true
	if not ui.db.cards.has(card_id):
		var c = ColorRect.new()
		c.color = Color(0.08, 0.08, 0.14)
		c.set_anchors_preset(Control.PRESET_FULL_RECT)
		box.add_child(c)
		return box
	var art = ui.CardWidget.new()
	var info = ui._card_info(card_id)
	info["art_only"] = true
	art.setup(info)
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.add_child(art)
	return box

# ---------- actions ----------
func refresh():
	ui.menus.show_battles()

func set_result(r):
	result = r
	refresh()

func toggle(t):
	open_time = -1 if open_time == t else t
	refresh()

func clear():
	if not confirm_clear:
		confirm_clear = true
		refresh()
		return
	confirm_clear = false
	ui.run_history.clear()
	refresh()
