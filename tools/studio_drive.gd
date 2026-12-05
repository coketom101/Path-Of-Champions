extends SceneTree
const LazyList = preload("res://src/ui/lazy_list.gd")
# Drives the real Content Studio the way a player would: it only presses buttons, types into boxes, picks from
# lists and ticks boxes that are on screen (found by their visible labels), never touching content files or the
# studio's data model. A script of steps (JSON) says what to do; every step that cannot be done on screen is
# reported as a gap. Screenshots are written along the way.
#   xvfb-run -a godot --path . --audio-driver Dummy -s tools/studio_drive.gd -- <steps.json[,more.json]> <out_dir> [-v]
# Steps (each an array):
#   ["press", text, {after, nth, exact, tooltip}]  a button whose text (or tooltip) matches (case-insensitive; contains unless exact)
#   ["type", row_label, text, {after}]        the first text box at or after the row with that label
#   ["pick", row_label, item_text, {after}]   the first drop-down at or after that row; the item containing item_text
#   ["spin", row_label, number, {after, nth}] the first (or nth) number box at or after that row
#   ["check", row_label, on, {after}]         the first tick box at or after that row
#   ["option", shows, item_text, {after}]     a drop-down without a label, found by the item it shows now
#   ["chip", text, on, {after}]               a toggle button (keyword chips, "goes on" chips)
#   ["expect", text]                          some label or button on screen contains text
#   ["shot", name, {scroll_to}]               a screenshot (scroll_to: scroll the editor so this text is at the top)
#   ["gap", text]                             write down a gap found by hand at this point
#   ["play_battle", max_steps]                play the battle on screen with the AI choosing your moves
#   ["section", title]                        a heading in the report
# Any step can end with {"gap": "what is missing"}: if the step cannot be done it is reported as a known gap
# (not a failure); once it can be done the report says "now works".
# {before: text} stops the search at the first label/button containing that text.
# {after} narrows the search to controls drawn after the first label/button containing that text; it can be a list
# (each anchor is searched after the one before it).
const AIPlayer = preload("res://src/ai/ai_player.gd")

class Catcher extends Logger:
	var errors = []
	func _log_error(function, file, line, code, rationale, _editor_notify, error_type, _script_backtraces):
		errors.append("%s %s (%s:%d %s)" % ["SCRIPT ERROR" if error_type == ERROR_TYPE_SCRIPT else "ERROR", rationale if rationale != "" else code, file, line, function])
	func _log_message(_message, _error):
		pass

var ui
var steps = []
var out_dir = "user://studio_drive"
var at = 0
var wait = 3
var verbose = false
var catcher = Catcher.new()
var report = []
var failures = 0
var gaps = 0
var bot = AIPlayer.new("midrange", "normal")
var battle = null   # {"left": steps, "max": n}

func _initialize():
	var args = OS.get_cmdline_user_args()
	if args.size() < 1:
		print("usage: studio_drive.gd -- <steps.json> <out_dir> [-v]")
		quit(2)
		return
	# several step files can be given, joined with commas; they run in order on the same studio
	for file in args[0].split(","):
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(file))
		if typeof(parsed) != TYPE_ARRAY:
			print("steps file is not a JSON list: " + file)
			quit(2)
			return
		steps.append_array(parsed)
	if args.size() > 1:
		out_dir = args[1]
	verbose = args.has("-v")
	DirAccess.make_dir_recursive_absolute(out_dir)
	OS.add_logger(catcher)
	var packs = "user://studio_drive_packs"
	_wipe_tree(packs)   # a clean start: the studio pack and any pack installed by an earlier run
	_wipe_tree("user://studio_drive_profiles")
	ui = load("res://src/ui/main.gd").new()
	ui.save_root = "user://studio_drive_profiles"
	ui.packs_root = packs
	DisplayServer.window_set_size(Vector2i(1280, 800))
	ui.size = Vector2(1280, 800)
	root.add_child(ui)

func _wipe_tree(dir):
	if not DirAccess.dir_exists_absolute(dir):
		return
	for sub in DirAccess.get_directories_at(dir):
		_wipe_tree(dir + "/" + sub)
		DirAccess.remove_absolute(dir + "/" + sub)
	for f in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir + "/" + f)

func _process(_delta):
	if wait > 0:
		wait -= 1
		return false
	if battle != null:
		_battle_step()
		return false
	if at == 0 and ui.studio == null:
		ui.profile["settings"]["enemy_pace"] = "instant"
		ui.show_studio()
		wait = 2
		return false
	if at >= steps.size():
		_finish()
		return true
	var step = steps[at]
	at += 1
	var errors_before = catcher.errors.size()
	var result = _run(step)
	for i in range(errors_before, catcher.errors.size()):
		_log("  !! " + catcher.errors[i])
		failures += 1
	var gap = str(step[-1].get("gap", "")) if typeof(step[-1]) == TYPE_DICTIONARY else ""
	if result != "" and gap != "":
		gaps += 1
		_log("GAP  %d %s (%s)" % [at, gap, result])
	elif result != "":
		failures += 1
		_log("FAIL %d %s: %s" % [at, JSON.stringify(step), result])
		# the rest of this section depends on the step that failed: skip to the next section
		var skipped = 0
		while at < steps.size() and str(steps[at][0]) != "section":
			at += 1
			skipped += 1
		if skipped > 0:
			_log("     (skipped %d more steps of this section)" % skipped)
	elif gap != "":
		_log("now works %d: %s" % [at, gap])
	elif verbose:
		_log("ok   %d %s" % [at, JSON.stringify(step)])
	wait = 2
	return false

func _log(line):
	print(line)
	report.append(line)

func _finish():
	_log("studio_drive: %d steps, %d failures, %d known gaps, %d engine errors" % [steps.size(), failures, gaps, catcher.errors.size()])
	var f = FileAccess.open(out_dir + "/report.txt", FileAccess.WRITE)
	if f != null:
		f.store_string("\n".join(PackedStringArray(report)) + "\n")
	quit(min(failures, 100))

# ---------- finding things on screen ----------
func _controls():
	var out = []
	# Long lists only build what is on screen (LazyList): build every row so the drive can find any entry.
	LazyList.build_all(ui)
	_walk(ui, out)
	return out

func _walk(node, out):
	for child in node.get_children():
		if child is CanvasItem and (not child.is_visible_in_tree() or child.is_queued_for_deletion()):
			continue
		if child is Control:
			out.append(child)
		_walk(child, out)

func _text_of(c):
	if c is Label or c is Button:
		return str(c.text)
	return ""

# Text a player can read on screen: labels and buttons, and what is written in text boxes.
func _screen_text(c):
	if c is LineEdit or c is TextEdit or c is RichTextLabel:
		return str(c.text) if not (c is RichTextLabel) else c.get_parsed_text()
	return _text_of(c)

func _start(list, opts):
	var start = 0
	var anchors = opts.get("after", [])
	if typeof(anchors) == TYPE_STRING:
		anchors = [anchors]
	for a in anchors:
		# an exact label or button text wins over one that only contains the anchor
		var found = -1
		var want = str(a).strip_edges().to_lower()
		for i in range(start, list.size()):
			if _text_of(list[i]).strip_edges().to_lower() == want:
				found = i
				break
		if found < 0:
			for i in range(start, list.size()):
				if _text_of(list[i]).to_lower().contains(want):
					found = i
					break
		if found < 0:
			return -1
		start = found + 1
	return start

func _matches(c, text, exact, tooltip = false):
	var t = (str(c.tooltip_text) if tooltip else _text_of(c)).strip_edges().to_lower()
	var want = str(text).strip_edges().to_lower()
	if want == "" and not exact:
		return true
	return t == want if exact else t.contains(want)

# Where the search stops: the first label/button containing opts.before after `start` (else the end).
func _end(list, start, opts):
	if not opts.has("before"):
		return list.size()
	for i in range(start, list.size()):
		if _text_of(list[i]).to_lower().contains(str(opts["before"]).to_lower()):
			return i
	return list.size()

func _find_button(text, opts) -> Variant:
	var list = _controls()
	var start = _start(list, opts)
	if start < 0:
		return null
	var nth = int(opts.get("nth", 1))
	var exact = opts.get("exact", false)
	for i in range(start, _end(list, start, opts)):
		var c = list[i]
		if c is Button and not (c is OptionButton) and _matches(c, text, exact, opts.get("tooltip", false)):
			nth -= 1
			if nth == 0:
				return c
	return null

# The first control of `type` at or after the row whose label is `label`.
func _find_in_row(label, type, opts) -> Variant:
	var list = _controls()
	var start = _start(list, opts)
	if start < 0:
		return null
	var end = _end(list, start, opts)
	for i in range(start, end):
		var c = list[i]
		if c is Label and c.get_parent() is HBoxContainer and c.get_parent().get_child(0) == c and c.text.strip_edges().to_lower() == str(label).strip_edges().to_lower():
			var nth = int(opts.get("nth", 1))
			for j in range(i + 1, end):
				var types = type if typeof(type) == TYPE_ARRAY else [type]
				for t in types:
					if is_instance_of(list[j], t) and not (t == Button and (list[j] is OptionButton or list[j] is CheckBox)):
						nth -= 1
						if nth == 0:
							return list[j]
			return null
	# a label that is not first in its row (a caption beside other boxes): the next box after it
	for i in range(start, end):
		var c = list[i]
		if c is Label and c.text.strip_edges().to_lower() == str(label).strip_edges().to_lower():
			for j in range(i + 1, end):
				var types = type if typeof(type) == TYPE_ARRAY else [type]
				for t in types:
					if is_instance_of(list[j], t):
						return list[j]
			return null
	return null

func _all_text():
	var out = []
	for c in _controls():
		var t = _screen_text(c)
		if t != "":
			out.append(t)
	return out

# ---------- steps ----------
func _run(step) -> String:
	var op = str(step[0])
	var opts = {}
	if step.size() > 0 and typeof(step[-1]) == TYPE_DICTIONARY:
		opts = step[-1]
	match op:
		"section":
			_log("")
			_log("== " + str(step[1]))
			return ""
		"gap":
			_log("GAP  " + str(step[1]))
			return ""
		"press":
			var b = _find_button(step[1], opts)
			if b == null:
				return "no button '%s' on screen" % step[1]
			if b.disabled:
				return "button '%s' is greyed out" % step[1]
			if b.toggle_mode:
				b.button_pressed = not b.button_pressed
			else:
				b.pressed.emit()
			return ""
		"option":
			# a drop-down without a row label (an effect's kind, a condition's kind): found by what it shows now
			var list = _controls()
			var start = _start(list, opts)
			if start < 0:
				return "no '%s' on screen to search after" % str(opts.get("after", ""))
			for i in range(start, list.size()):
				var o = list[i]
				if o is OptionButton and o.selected >= 0 and o.get_item_text(o.selected).to_lower().contains(str(step[1]).to_lower()):
					for k in range(o.item_count):
						if o.get_item_text(k).to_lower().contains(str(step[2]).to_lower()):
							o.select(k)
							o.item_selected.emit(k)
							return ""
					return "drop-down showing '%s' has no item '%s'" % [step[1], step[2]]
			return "no drop-down showing '%s'" % step[1]
		"chip":
			var b = _find_button(step[1], opts)
			if b == null:
				return "no toggle '%s' on screen" % step[1]
			if b.button_pressed != bool(step[2]):
				b.button_pressed = bool(step[2])
			return ""
		"type":
			var e = _find_in_row(step[1], [LineEdit, TextEdit], opts)
			if e == null:
				return "no text box in row '%s'" % step[1]
			e.text = str(step[2])
			if e is LineEdit:
				e.text_changed.emit(e.text)   # as typing does
				e.text_submitted.emit(e.text)
			else:
				e.focus_exited.emit()   # a many-line box keeps what was typed when you click elsewhere
			return ""
		"pick":
			var p = _find_in_row(step[1], OptionButton, opts)
			if p == null:
				return "no drop-down in row '%s'" % step[1]
			var want = str(step[2]).to_lower()
			for i in range(p.item_count):
				if p.get_item_text(i).to_lower().contains(want):
					p.select(i)
					p.item_selected.emit(i)
					return ""
			var some = []
			for i in range(min(p.item_count, 12)):
				some.append(p.get_item_text(i))
			return "drop-down '%s' has no item '%s' (%d items, first: %s)" % [step[1], step[2], p.item_count, ", ".join(PackedStringArray(some))]
		"find":
			# ["find", row label, query]: the drop-down's Find button, type the query, Enter picks the first match
			var fp = _find_in_row(step[1], OptionButton, opts)
			if fp == null:
				return "no drop-down in row '%s'" % step[1]
			var fb = null
			var sibs = fp.get_parent().get_children()
			for i in range(sibs.find(fp) + 1, sibs.size()):
				if sibs[i] is Button and sibs[i].text == "Find":
					fb = sibs[i]
					break
			if fb == null:
				return "drop-down '%s' has no Find button (%d items)" % [step[1], fp.item_count]
			fb.pressed.emit()
			var pop = ui.studio.search_popup
			if pop == null:
				return "Find opened no search box"
			var sb = pop.find_child("SearchBox", true, false)
			var sl = pop.find_child("SearchList", true, false)
			sb.text = str(step[2])
			sb.text_changed.emit(sb.text)
			if sl.item_count == 0:
				ui.studio.close_search()
				return "searching '%s' in '%s' found nothing" % [step[2], step[1]]
			_log("     find '%s': %d matches, picks %s" % [step[2], sl.item_count, sl.get_item_text(0)])
			sb.text_submitted.emit(sb.text)
			return ""
		"spin":
			var sp = _find_in_row(step[1], SpinBox, opts)
			if sp == null:
				return "no number box in row '%s'" % step[1]
			if float(step[2]) > sp.max_value or float(step[2]) < sp.min_value:
				return "number box '%s' only takes %d to %d (wanted %s)" % [step[1], sp.min_value, sp.max_value, step[2]]
			sp.value = float(step[2])
			return ""
		"check":
			var cb = _find_in_row(step[1], CheckBox, opts)
			if cb == null:
				return "no tick box in row '%s'" % step[1]
			if cb.button_pressed != bool(step[2]):
				cb.button_pressed = bool(step[2])
			return ""
		"expect":
			for t in _all_text():
				if t.to_lower().contains(str(step[1]).to_lower()):
					return ""
			var near = _all_text().filter(func(t): return t.to_lower().contains(str(step[1]).split(" ")[0].to_lower())).slice(0, 3)
			return "nothing on screen says '%s' (closest: %s)" % [step[1], " | ".join(PackedStringArray(near))]
		"shot":
			_shot(str(step[1]), opts)
			return ""
		"play_battle":
			if ui.screen != "combat" or ui.game == null:
				return "no battle on screen (screen: %s)" % ui.screen
			battle = {"left": int(step[1]) if step.size() > 1 and typeof(step[1]) != TYPE_DICTIONARY else 400, "taken": 0}
			return ""
	return "unknown step " + op

func _shot(name, opts):
	if opts.has("scroll_to"):
		var target = null
		for c in _controls():
			if _text_of(c).to_lower().contains(str(opts["scroll_to"]).to_lower()):
				target = c
				break
		if target != null:
			var p = target.get_parent()
			while p != null and not (p is ScrollContainer):
				p = p.get_parent()
			if p != null:
				p.scroll_vertical = int(target.global_position.y - p.global_position.y + p.scroll_vertical - 8)
	await process_frame
	await process_frame
	root.get_texture().get_image().save_png(out_dir + "/" + name + ".png")

# Plays the battle on screen: your moves come from the AI and go through the same handler as clicks.
func _battle_step():
	var g = ui.game
	if g == null or g.phase == "over" or battle["left"] <= 0:
		var res = "no battle" if g == null else ("over, winner: %s, round %d, your Nexus %d, enemy Nexus %d" % [
			"you" if g.winner == 0 else ("enemy" if g.winner == 1 else str(g.winner)), g.round_num, g.players[0]["nexus"], g.players[1]["nexus"]])
		if g != null and g.phase != "over":
			res = "stopped after %d moves (round %d)" % [battle["taken"], g.round_num]
		if g != null and g.error != "":
			res += " ENGINE ERROR: " + g.error
		_log("     battle " + res)
		if g != null:
			var levelled = []
			for line in g.log_lines:
				if str(line).to_lower().contains("level"):
					levelled.append(str(line))
			if not levelled.is_empty():
				_log("     level-up log: " + " | ".join(PackedStringArray(levelled.slice(0, 4))))
		battle = null
		wait = 3
		return
	var p = g.priority
	if g.phase == "mulligan":
		p = 0 if not g.players[0]["mulligan_done"] else 1
	if p != 0 and g.phase != "mulligan":
		ui._advance()   # the enemy AI plays on its own (pace is instant)
		battle["left"] -= 1
		return
	var action = bot.choose(g, 0)
	ui._do(action)
	battle["left"] -= 1
	battle["taken"] += 1
	wait = 1
