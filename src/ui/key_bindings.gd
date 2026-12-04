extends RefCounted
# Keyboard shortcuts and their bindings. Pure data and functions (tested); main.gd turns key presses into
# actions with action_for() and the Settings screen rebinds them. Bindings live in profile settings
# "keys": {action id: {"key": keycode, "ctrl": bool, "shift": bool}}; anything not set uses the default.

# [id, label, default binding], in the order the Settings screen lists them.
const ACTIONS = [
	["confirm", "Pass, attack, block or confirm", {"key": KEY_SPACE}],
	["cancel", "Cancel a selection, close a panel or go back", {"key": KEY_ESCAPE}],
	["select_all", "Choose every attacker", {"key": KEY_A}],
	["undo", "Undo", {"key": KEY_Z, "ctrl": true}],
	["redo", "Redo", {"key": KEY_Y, "ctrl": true}],
	["skip", "Skip the enemy's moves", {"key": KEY_S}],
	["log", "Show or hide the battle log", {"key": KEY_L}],
	["hand_1", "Play hand card 1", {"key": KEY_1}],
	["hand_2", "Play hand card 2", {"key": KEY_2}],
	["hand_3", "Play hand card 3", {"key": KEY_3}],
	["hand_4", "Play hand card 4", {"key": KEY_4}],
	["hand_5", "Play hand card 5", {"key": KEY_5}],
	["hand_6", "Play hand card 6", {"key": KEY_6}],
	["hand_7", "Play hand card 7", {"key": KEY_7}],
	["hand_8", "Play hand card 8", {"key": KEY_8}],
	["hand_9", "Play hand card 9", {"key": KEY_9}],
	["hand_10", "Play hand card 10", {"key": KEY_0}],
]

static func ids() -> Array:
	var out = []
	for a in ACTIONS:
		out.append(a[0])
	return out

static func default_for(id) -> Dictionary:
	for a in ACTIONS:
		if a[0] == id:
			return _norm(a[2])
	return {}

static func _norm(b) -> Dictionary:
	if typeof(b) != TYPE_DICTIONARY or not b.has("key"):
		return {}
	return {"key": int(b["key"]), "ctrl": bool(b.get("ctrl", false)), "shift": bool(b.get("shift", false))}

# Every action's binding: the player's own where set (an empty dictionary means unbound), else the default.
static func bindings(settings) -> Dictionary:
	var own = settings.get("keys", {}) if typeof(settings) == TYPE_DICTIONARY else {}
	var out = {}
	for a in ACTIONS:
		out[a[0]] = _norm(own[a[0]]) if own.has(a[0]) else _norm(a[2])
	return out

static func from_event(event) -> Dictionary:
	var code = event.physical_keycode if event.keycode == KEY_NONE else event.keycode
	return {"key": int(code), "ctrl": event.ctrl_pressed or event.meta_pressed, "shift": event.shift_pressed}

static func same(a, b) -> bool:
	a = _norm(a)
	b = _norm(b)
	return not a.is_empty() and a == b

# The action a key press triggers, or "" (key releases and echoes count as nothing).
static func action_for(event, settings) -> String:
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return ""
	var b = from_event(event)
	var all = bindings(settings)
	for id in ids():
		if same(all[id], b):
			return id
	return ""

# Binds `id` to `binding`. A different action that had the same key loses it (swapped to this action's
# old key, so nothing is left without a key by accident). Returns that action's id, or "".
static func rebind(settings, id, binding) -> String:
	var all = bindings(settings)
	var keys = settings.get("keys", {})
	settings["keys"] = keys
	var old = all.get(id, {})
	var bumped = ""
	for other in all:
		if other != id and same(all[other], binding):
			bumped = other
			keys[other] = old.duplicate()
	keys[id] = _norm(binding)
	return bumped

static func reset(settings):
	settings.erase("keys")

static func label(binding) -> String:
	var b = _norm(binding)
	if b.is_empty():
		return "None"
	var parts = []
	if b["ctrl"]:
		parts.append("Ctrl")
	if b["shift"]:
		parts.append("Shift")
	parts.append(OS.get_keycode_string(b["key"]))
	return "+".join(PackedStringArray(parts))
