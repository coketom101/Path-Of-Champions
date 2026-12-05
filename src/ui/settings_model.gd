extends RefCounted
# Player settings: defaults, allowed values, checks and old-save migration. Pure data and functions (tested);
# main.apply_settings() applies them and menu_screens.show_settings() edits them. Settings live in the profile
# (profile["settings"]), so they are saved with it and come back on the next start.
#
# Older saves used "fullscreen" (bool) and "colour_safe" (bool); migrate() turns them into "window_mode" and
# "colour_mode" and keeps the old keys in step, so older builds reading the same save still see them.

# Choice settings: key -> [[value, label], ...]. The first value is not always the default; see DEFAULTS.
const CHOICES = {
	"text_size": [["normal", "Normal"], ["large", "Large"], ["larger", "Largest"]],
	"ui_text_size": [["small", "Small"], ["normal", "Normal"], ["large", "Large"], ["larger", "Largest"]],
	"colour_mode": [["standard", "Standard"], ["red_green", "Red-green safe"], ["blue_yellow", "Blue-yellow safe"], ["high_contrast", "High contrast"]],
	"anim_speed": [["slow", "Slow"], ["normal", "Normal"], ["fast", "Fast"], ["fastest", "Fastest"]],
	"window_mode": [["windowed", "Window"], ["borderless", "Borderless full screen"], ["fullscreen", "Exclusive full screen"]],
	"max_fps": [[30, "30"], [60, "60"], [120, "120"], [144, "144"], [0, "No limit"]],
	"touch_layout": [["auto", "Automatic"], ["on", "Always"], ["off", "Never"]],
	"long_press": [["short", "Short"], ["normal", "Normal"], ["long", "Long"]],
	"edge_margin": [["auto", "Automatic"], ["off", "None"], ["small", "Small"], ["medium", "Medium"], ["large", "Large"]],
	"enemy_strength": [["much_weaker", "Much weaker (70%)"], ["weaker", "Weaker (85%)"], ["printed", "As printed"]],
	"battle_speed": [["1x", "1x"], ["2x", "2x"], ["3x", "3x"]],
}

const DEFAULTS = {
	"master_volume": 100, "sfx_volume": 70, "music_volume": 40, "muted": false,
	"text_size": "normal", "ui_text_size": "normal", "colour_mode": "standard", "reduced_motion": false,
	"screen_shake": true, "flashes": true, "anim_speed": "normal",
	"window_mode": "borderless", "window_size": "1280x800", "vsync": true, "max_fps": 0,
	"touch_layout": "auto", "long_press": "normal", "vibrate": true, "backgrounds": true,
	"edge_margin": "auto", "enemy_strength": "weaker", "battle_speed": "1x", "take_back": true,
	"auto_pass": true, "auto_continue": true, "lane_text": false,
}

# The PC game starts full screen since 0.36 (Thomas asked, 2026-12-05): "borderless" is the default window mode.
# main._apply_window only uses that default for the real game (tools and tests that host the game keep their window).

# Windowed sizes offered on desktop (the layout is drawn for 1280x800 and stretches to any of them).
const WINDOW_SIZES = ["1280x800", "1366x768", "1440x900", "1600x900", "1680x1050", "1920x1080", "1920x1200", "2560x1440", "3840x2160"]

const CARD_TEXT_SCALES = {"normal": 1.0, "large": 1.15, "larger": 1.3}
const UI_TEXT_SCALES = {"small": 0.9, "normal": 1.0, "large": 1.12, "larger": 1.25}
const ANIM_SPEEDS = {"slow": 0.7, "normal": 1.0, "fast": 1.5, "fastest": 2.2}
# Battle speed (the 1x/2x/3x button in battle): multiplies the animation speed and divides the pause between
# enemy moves. Which animations play (Battle effects, Reduce motion) does not change.
const BATTLE_SPEEDS = {"1x": 1.0, "2x": 2.0, "3x": 3.0}
const LONG_PRESS_SECONDS = {"short": 0.3, "normal": 0.45, "long": 0.75}

# Which settings each tab of the Settings screen resets with "Restore defaults".
const TAB_KEYS = {
	"sound": ["master_volume", "sfx_volume", "music_volume", "muted"],
	"display": ["window_mode", "window_size", "vsync", "max_fps", "fullscreen", "backgrounds", "edge_margin"],
	"accessibility": ["text_size", "ui_text_size", "colour_mode", "colour_safe", "reduced_motion", "screen_shake", "flashes", "anim_speed"],
	"controls": ["keys", "touch_layout", "long_press", "vibrate"],
	"gameplay": ["speed", "ai_difficulty", "enemy_pace", "effects", "auto_pass", "auto_continue", "undo_in_runs", "take_back", "enemy_strength", "battle_speed", "lane_text"],
}

static func default_of(key) -> Variant:
	return DEFAULTS.get(key)

# The setting's value: the saved one when it is allowed, else the default.
static func value(settings, key) -> Variant:
	var d = DEFAULTS.get(key)
	if typeof(settings) != TYPE_DICTIONARY or not settings.has(key):
		return d
	var v = settings[key]
	if CHOICES.has(key):
		for c in CHOICES[key]:
			if typeof(c[0]) == TYPE_INT and (typeof(v) == TYPE_INT or typeof(v) == TYPE_FLOAT) and int(v) == c[0]:
				return c[0]
			if typeof(c[0]) == TYPE_STRING and str(v) == c[0]:
				return c[0]
		return d
	if key == "window_size":
		return str(v) if parse_size(v) != Vector2i.ZERO else d
	if typeof(d) == TYPE_BOOL:
		return bool(v) if typeof(v) in [TYPE_BOOL, TYPE_INT, TYPE_FLOAT] else d
	if typeof(d) == TYPE_INT:
		return clamp(int(v), 0, 100) if typeof(v) in [TYPE_INT, TYPE_FLOAT] else d
	return v

# "1600x900" -> Vector2i(1600, 900); anything else -> Vector2i.ZERO.
static func parse_size(text) -> Vector2i:
	var parts = str(text).split("x")
	if parts.size() != 2 or not parts[0].is_valid_int() or not parts[1].is_valid_int():
		return Vector2i.ZERO
	var s = Vector2i(int(parts[0]), int(parts[1]))
	return s if s.x >= 640 and s.y >= 400 else Vector2i.ZERO

# Window sizes that fit on a screen of `screen` pixels (always at least the smallest one).
static func sizes_for(screen) -> Array:
	var out = []
	for s in WINDOW_SIZES:
		var v = parse_size(s)
		if screen == null or (v.x <= screen.x and v.y <= screen.y):
			out.append(s)
	if out.is_empty():
		out.append(WINDOW_SIZES[0])
	return out

# Brings an older save's settings up to date (in place) and returns them.
static func migrate(settings) -> Dictionary:
	if typeof(settings) != TYPE_DICTIONARY:
		return {}
	if not settings.has("window_mode") and settings.has("fullscreen"):
		settings["window_mode"] = "borderless" if bool(settings["fullscreen"]) else "windowed"
	if not settings.has("colour_mode") and settings.has("colour_safe"):
		settings["colour_mode"] = "red_green" if bool(settings["colour_safe"]) else "standard"
	# Auto pass is on by default since 0.35 (Thomas asked, 2026-12-05). Before, it was off unless switched on and a
	# save cannot tell a deliberate "off" from never touching it, so every older save gets the new default once;
	# switching it off afterwards sticks (the marker is saved with the settings).
	if not settings.get("auto_pass_default_on", false):
		settings.erase("auto_pass")
		settings["auto_pass_default_on"] = true
	# The PC game starts full screen since 0.36 (Thomas asked, 2026-12-05). A save that says "window" without a
	# chosen window size never really picked one (it was the default), so it gets the new default once; a player
	# who picked a window size keeps the window, and switching back to a window afterwards sticks.
	if not settings.get("fullscreen_default_on", false):
		if settings.get("window_mode", "") == "windowed" and not settings.has("window_size"):
			settings.erase("window_mode")
			settings.erase("fullscreen")
		settings["fullscreen_default_on"] = true
	sync_legacy(settings)
	return settings

# How the 1280x800 layout fills a desktop window of `window` pixels: [layout size, expand].
# 16:10 and wider screens are filled edge to edge (the layout grows sideways, like on phones: 1422x800 on 16:9,
# about 1900x800 on 21:9); anything wider than MAX_LAYOUT_WIDTH keeps that width with bars at the sides, and
# screens taller than 16:10 (4:3, 5:4) keep 1280x800 with bars above and below, because the battle table has a
# fixed height. expand false = keep the layout's shape (bars), true = let it grow to the window's shape.
const LAYOUT_SIZE = Vector2i(1280, 800)
const MAX_LAYOUT_WIDTH = 1920
static func desktop_fit(window) -> Array:
	var layout = desktop_layout(window)
	return [layout, layout.x > LAYOUT_SIZE.x and layout.x < MAX_LAYOUT_WIDTH]

# The layout size (in layout pixels) the game is drawn at in a desktop window of `window` pixels.
static func desktop_layout(window) -> Vector2i:
	var w = max(1, int(window.x))
	var h = max(1, int(window.y))
	var width = int(round(LAYOUT_SIZE.y * float(w) / h))
	return Vector2i(clamp(width, LAYOUT_SIZE.x, MAX_LAYOUT_WIDTH), LAYOUT_SIZE.y)

# Keeps the old keys that older builds read in step with the new ones.
static func sync_legacy(settings):
	if settings.has("window_mode"):
		settings["fullscreen"] = value(settings, "window_mode") != "windowed"
	if settings.has("colour_mode"):
		settings["colour_safe"] = value(settings, "colour_mode") != "standard"

# Puts one tab's settings back to their defaults (by removing them). Returns how many were set.
static func reset_tab(settings, tab) -> int:
	var n = 0
	for key in TAB_KEYS.get(tab, []):
		if settings.has(key):
			settings.erase(key)
			n += 1
	return n

static func card_text_scale(settings) -> float:
	return CARD_TEXT_SCALES.get(value(settings, "text_size"), 1.0)

static func ui_text_scale(settings) -> float:
	return UI_TEXT_SCALES.get(value(settings, "ui_text_size"), 1.0)

# Animation speed multiplier (2.0 = animations take half as long).
static func anim_speed(settings) -> float:
	return ANIM_SPEEDS.get(value(settings, "anim_speed"), 1.0)

static func battle_speed(settings) -> float:
	return BATTLE_SPEEDS.get(value(settings, "battle_speed"), 1.0)

# The next battle speed after `current` (the in-battle button cycles 1x, 2x, 3x).
static func next_battle_speed(current) -> String:
	var order = CHOICES["battle_speed"].map(func(c): return c[0])
	var i = order.find(str(current))
	return order[(i + 1) % order.size()]

static func long_press_seconds(settings) -> float:
	return LONG_PRESS_SECONDS.get(value(settings, "long_press"), 0.45)

# Effective volumes 0-100 after the master volume and the mute switch: [effects, music].
static func volumes(settings) -> Array:
	if value(settings, "muted"):
		return [0, 0]
	var m = value(settings, "master_volume") / 100.0
	return [int(round(value(settings, "sfx_volume") * m)), int(round(value(settings, "music_volume") * m))]

# Whether touch-screen layout is on: "auto" follows the device.
static func touch_on(settings, device_is_touch) -> bool:
	match value(settings, "touch_layout"):
		"on":
			return true
		"off":
			return false
	return bool(device_is_touch)

# Screen edge margins, in layout pixels: [left, top, right, bottom].
# Phones draw under camera holes and rounded corners in full screen, and the battle HUD sits right at the edges
# (Nexus health on the left, mana on the right, deck and hand counts in the corners), so the screen keeps clear of
# the display's unsafe area (`safe` inside `window`, both in device pixels; `scale` = layout pixels per device pixel)
# plus the padding the "edge_margin" setting asks for. "auto" adds a little on touch screens for rounded corners.
const EDGE_PADDING = {"off": 0, "small": 12, "medium": 24, "large": 40}
const AUTO_TOUCH_PADDING = 10
const BASE_MARGIN = 14

static func edge_margins(settings, safe = Rect2i(), window = Vector2i.ZERO, scale = 1.0, touch = false) -> Array:
	var pick = value(settings, "edge_margin")
	var pad = AUTO_TOUCH_PADDING if touch else 0
	if pick != "auto":
		pad = EDGE_PADDING.get(pick, 0)
	var cut = [0.0, 0.0, 0.0, 0.0]
	if safe.size.x > 0 and safe.size.y > 0 and window.x > 0 and window.y > 0:
		cut = [safe.position.x, safe.position.y, window.x - safe.end.x, window.y - safe.end.y]
	var out = []
	for i in range(4):
		var limit = (window.x if i % 2 == 0 else window.y) * 0.2   # never give up more than a fifth of the screen
		var c = clamp(float(cut[i]), 0.0, max(0.0, float(limit))) * scale
		# rounded corners hide more along the long sides; top and bottom get half, the battle table needs the height
		var p = pad if i % 2 == 0 else pad / 2
		out.append(BASE_MARGIN + int(round(c)) + p)
	return out

static func label_of(key, v) -> String:
	for c in CHOICES.get(key, []):
		if c[0] == v:
			return c[1]
	return str(v)
