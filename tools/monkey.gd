extends SceneTree
# Bug hunter: runs the real game and presses random buttons (and, in battles, mostly plays sensible moves through
# the AI) for a number of steps, and reports every engine or script error with the steps that led to it.
#   godot --headless --path . --audio-driver Dummy -s tools/monkey.gd -- [steps=3000] [seed=1] [phone] [-v]
# "phone" lays the game out at 1778x800 with touch input, as on a 20:9 phone. Saves and packs go to user://monkey_profiles/s<seed>
# (wiped first, so different seeds can run side by side). Prints "MONKEY ERROR ..." blocks and ends with "monkey: N errors (M distinct) in S steps";
# the exit code is the number of distinct errors. Also reports a screen that stays without buttons ("stuck").
const AIPlayer = preload("res://src/ai/ai_player.gd")
const TouchInput = preload("res://src/ui/touch_input.gd")
const CardWidget = preload("res://src/ui/card_widget.gd")

# Buttons the monkey never presses: they leave the game, open the OS file manager or a file picker.
const SKIP = ["quit", "exit", "open art folder", "open folder", "browse", "open save folder", "open user folder"]

class Catcher extends Logger:
	var errors = []
	func _log_error(function, file, line, code, rationale, _editor_notify, error_type, script_backtraces):
		var text = "%s %s (%s:%d %s)" % ["SCRIPT ERROR" if error_type == ERROR_TYPE_SCRIPT else "ERROR", rationale if rationale != "" else code, file, line, function]
		var trace = ""
		for bt in script_backtraces:
			trace += str(bt)
		errors.append({"text": text, "trace": trace})
	func _log_message(_message, _error):
		pass

var ui
var rng = RandomNumberGenerator.new()
var catcher = Catcher.new()
var steps = 3000
var step = 0
var frame = 0
var history = []
var distinct = {}
var total = 0
var verbose = false
var idle = 0
var bot = AIPlayer.new("midrange", "normal")
var screens = {}
var trace = null   # every step is also written (and flushed) here, so a hard crash still shows what led to it

func _initialize():
	var seed_value = 1
	var phone = false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("steps="):
			steps = int(a.substr(6))
		elif a.begins_with("seed="):
			seed_value = int(a.substr(5))
		elif a == "phone":
			phone = true
		elif a == "-v":
			verbose = true
	rng.seed = seed_value
	OS.add_logger(catcher)
	_wipe("user://monkey_profiles/s%d" % seed_value)
	_wipe("user://monkey_profiles/s%d_packs" % seed_value)
	var view = Vector2i(1778, 800) if phone else Vector2i(1280, 800)
	if phone:
		TouchInput.force = true
	DisplayServer.window_set_size(view)
	root.content_scale_size = view
	CardWidget.art_budget_usec = 0
	DirAccess.make_dir_recursive_absolute("user://monkey_profiles")
	trace = FileAccess.open("user://monkey_profiles/s%d_trace.txt" % seed_value, FileAccess.WRITE)
	ui = load("res://src/ui/main.gd").new()
	ui.save_root = "user://monkey_profiles/s%d" % seed_value
	ui.packs_root = "user://monkey_profiles/s%d_packs" % seed_value   # never the real user://packs
	ui.size = Vector2(view)
	root.add_child(ui)

func _process(_delta):
	frame += 1
	_collect()
	if frame < 3 or frame % 2 != 0:
		return false
	if step >= steps:
		_finish()
		return true
	step += 1
	_act()
	return false

func _collect():
	for e in catcher.errors:
		total += 1
		var key = e["text"]
		if distinct.has(key):
			distinct[key] += 1
			continue
		distinct[key] = 1
		print("MONKEY ERROR at step %d on screen '%s': %s" % [step, ui.screen, key])
		if e["trace"] != "":
			print("  backtrace: " + e["trace"].replace("\n", "\n  "))
		print("  last steps:")
		for h in history.slice(max(0, history.size() - 8)):
			print("    " + h)
	catcher.errors = []

func _act():
	screens[ui.screen] = screens.get(ui.screen, 0) + 1
	# In a battle where it is your move, mostly play like a player would (the AI picks a legal move).
	if ui.screen == "combat" and ui.game != null and ui.game.phase != "over" and not ui._ai_must_act() and rng.randf() < 0.8:
		var me = ui.ME
		var action = bot.choose(ui.game, me)
		_note("play %s" % [action])
		ui._do(action)
		idle = 0
		return
	var buttons = _buttons()
	if buttons.is_empty():
		idle += 1
		if idle == 40:
			print("MONKEY STUCK at step %d: screen '%s' has had no button for 40 steps" % [step, ui.screen])
			distinct["stuck on " + ui.screen] = 1
		if idle > 60:
			ui.show_menu()
			idle = 0
		return
	idle = 0
	var b = buttons[rng.randi_range(0, buttons.size() - 1)]
	if b is OptionButton:
		if b.has_meta("fill"):
			b.get_meta("fill").call()   # lists filled when they first open (sandbox_screen.gd)
		if b.item_count > 0:
			var i = rng.randi_range(0, b.item_count - 1)
			_note("choose '%s' in option %s" % [b.get_item_text(i), _label(b)])
			b.select(i)
			b.item_selected.emit(i)
		return
	if b.toggle_mode:
		_note("toggle %s" % _label(b))
		b.button_pressed = not b.button_pressed
		return
	_note("press %s" % _label(b))
	b.pressed.emit()

func _note(text):
	var line = "%d [%s] %s" % [step, ui.screen, text]
	history.append(line)
	if history.size() > 40:
		history.pop_front()
	if verbose:
		print(line)
	if trace != null:
		trace.store_line(line)
		trace.flush()

func _label(b):
	var t = b.text if "text" in b else ""
	if t == "" and b.tooltip_text != "":
		t = "(" + b.tooltip_text.left(40) + ")"
	return "'%s'" % t.left(50).replace("\n", " ")

func _buttons():
	var out = []
	_walk(ui, out)
	return out

func _walk(n, out):
	if n is CanvasItem and not n.visible:
		return
	if n is Window:
		return
	if n is BaseButton and not n.disabled and n.is_visible_in_tree():
		var t = (n.text if "text" in n else "").to_lower()
		var skip = false
		for s in SKIP:
			if t.contains(s):
				skip = true
		if not skip:
			out.append(n)
	for c in n.get_children():
		_walk(c, out)

func _finish():
	_collect()
	print("screens visited: ", screens)
	print("monkey: %d errors (%d distinct) in %d steps" % [total, distinct.size(), step])
	quit(distinct.size())

static func _wipe(dir):
	if not DirAccess.dir_exists_absolute(dir):
		return
	for d in DirAccess.get_directories_at(dir):
		_wipe(dir.path_join(d))
	for f in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(f))
	DirAccess.remove_absolute(dir)
