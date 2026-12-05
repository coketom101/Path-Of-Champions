extends RefCounted
# Shared look: deep navy panels, thin blue borders, a gold accent and an engraved serif display face
# (Cinzel, SIL Open Font License, assets/fonts). Colours and helpers live here so screens stay consistent.
const GOLD = Color("#e2b85a")
const GOLD_BRIGHT = Color("#f3d48a")
const GOLD_DIM = Color("#9a7a3a")
const GOLD_DEEP = Color("#6e5222")
const TEXT = Color("#ece6d6")
const DIM = Color("#8f97b8")
const FAINT = Color("#5a6390")
const NAVY = Color(0.035, 0.055, 0.15, 0.90)
const NAVY_LIGHT = Color(0.065, 0.10, 0.25, 0.95)
const LINE = Color("#1f2b5e")
const LINE_BRIGHT = Color("#3a4a8c")
const PANEL = NAVY
const PANEL_LIGHT = NAVY_LIGHT
const SKY_TOP = Color("#03061a")
const SKY_BOTTOM = Color("#0a0b24")
const GOOD = Color(0.45, 0.95, 0.60)
const BAD = Color(1.0, 0.45, 0.45)
const FONT_PATH = "res://assets/fonts/Cinzel.ttf"
const SYMBOLS_PATH = "res://assets/fonts/DejaVuSans.ttf"

static var _fonts = {}
# Accessibility (settings, applied by main.apply_settings):
static var text_scale = 1.0      # card text size: 1.0, 1.15 or 1.3
static var ui_scale = 1.0        # menu and panel text size (labels, buttons): 0.9 to 1.25
static var colour_mode = "standard"   # standard, red_green, blue_yellow or high_contrast (settings_model.gd)
static var colour_safe = false   # any palette other than standard: gains, losses and glows avoid red/green pairs
static var reduced_motion = false  # no hover tweens, screen fades or shakes

const GOOD_SAFE = Color("#6cc4ff")
const BAD_SAFE = Color("#ffb347")
const MARKS = {"playable": Color(0.40, 0.95, 0.55), "selected": Color("#e2b85a"), "target": Color(0.40, 0.82, 1.0),
	"committed": Color(1.0, 0.55, 0.18)}
# Colour-safe marks keep playable, target and committed apart by brightness and hue, without red/green.
const MARKS_SAFE = {"playable": Color("#4fb0ff"), "selected": Color("#ffe08a"), "target": Color("#f0f0ff"),
	"committed": Color("#ff9a2e")}
# Blue-yellow safe (tritan): red and cyan stay apart where blue/yellow and blue/green do not.
const PALETTES = {
	"red_green": {"good": GOOD_SAFE, "bad": BAD_SAFE, "marks": MARKS_SAFE},
	"blue_yellow": {"good": Color("#3fe0e0"), "bad": Color("#ff5a7a"),
		"marks": {"playable": Color("#3fe0e0"), "selected": Color("#ff9ad0"), "target": Color("#ffffff"), "committed": Color("#ff4060")}},
	"high_contrast": {"good": Color("#7dff9a"), "bad": Color("#ff6060"),
		"marks": {"playable": Color("#00ff66"), "selected": Color("#ffff00"), "target": Color("#00e5ff"), "committed": Color("#ff3d00")}},
}

static func set_colour_mode(mode):
	colour_mode = mode if PALETTES.has(mode) else "standard"
	colour_safe = colour_mode != "standard"

static func good() -> Color:
	if PALETTES.has(colour_mode):
		return PALETTES[colour_mode]["good"]
	return GOOD_SAFE if colour_safe else Color(0.55, 1.0, 0.62)

static func bad() -> Color:
	if PALETTES.has(colour_mode):
		return PALETTES[colour_mode]["bad"]
	return BAD_SAFE if colour_safe else Color(1.0, 0.42, 0.42)

static func mark_color(name) -> Color:
	if PALETTES.has(colour_mode):
		return PALETTES[colour_mode]["marks"].get(name, Color.WHITE)
	return (MARKS_SAFE if colour_safe else MARKS).get(name, Color.WHITE)

# A menu font size after the interface text size setting.
static func fs(size) -> int:
	return int(round(size * ui_scale))
static var touch = false   # set by main on touch screens (TouchInput.is_touch()): taller chips, tabs and Back
                           # buttons; TouchInput.adapt gives every other button at least TouchInput.MIN_BUTTON_H

# The display face at a weight (400-900) and letter spacing in pixels. Null if the font file is missing.
static func display(weight = 700, spacing = 1) -> Variant:
	var key = "%d_%d" % [weight, spacing]
	if _fonts.has(key):
		return _fonts[key]
	var base = _base_font()
	if base == null:
		return null
	var v = FontVariation.new()
	v.base_font = base
	v.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): weight}
	v.spacing_glyph = spacing
	_fonts[key] = v
	return v

static func _base_font() -> Variant:
	if _fonts.has("base"):
		return _fonts["base"]
	var f = _font_file(FONT_PATH)
	if f != null:
		_with_symbols(f)
	_fonts["base"] = f
	return f

static func _font_file(path) -> Variant:
	if ResourceLoader.exists(path):
		return load(path)
	if FileAccess.file_exists(path):
		var f = FontFile.new()
		f.data = FileAccess.get_file_as_bytes(path)
		return f
	return null

# The symbols font (DejaVu Sans, free licence, assets/fonts): the fallback for characters the display font and
# the engine's text font lack, such as the diamond between a card's keywords, stars and the crossed swords.
# Without it every text holding one made the engine search the device's own fonts each time the text was
# measured (about a millisecond a time on a PC), and the symbol's look depended on the device.
static func symbols() -> Variant:
	if not _fonts.has("symbols"):
		_fonts["symbols"] = _font_file(SYMBOLS_PATH)
	return _fonts["symbols"]

static func _with_symbols(font):
	var sym = symbols()
	if font == null or sym == null or font == sym:
		return
	var list = font.fallbacks
	if not list.has(sym):
		list.append(sym)
		font.fallbacks = list

static func box(bg, border, width = 1, radius = 8):
	var s = StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(width)
	s.set_corner_radius_all(radius)
	s.content_margin_left = 12
	s.content_margin_right = 12
	s.content_margin_top = 6
	s.content_margin_bottom = 6
	s.anti_aliasing = true
	return s

static func glow_box(bg, border, glow, width = 1, radius = 8, glow_size = 8):
	var s = box(bg, border, width, radius)
	s.shadow_color = glow
	s.shadow_size = glow_size
	return s

static func panel_box(radius = 12):
	var s = box(NAVY, LINE, 1, radius)
	s.shadow_color = Color(0, 0, 0, 0.45)
	s.shadow_size = 14
	s.content_margin_left = 16
	s.content_margin_right = 16
	s.content_margin_top = 14
	s.content_margin_bottom = 14
	return s

static func build():
	var t = Theme.new()
	_with_symbols(ThemeDB.fallback_font)   # texts in the engine's own font find symbols here too
	var btn_font = display(600, 1)
	t.set_color("font_color", "Label", TEXT)
	for cls in ["Button", "OptionButton", "CheckBox", "CheckButton"]:
		t.set_color("font_color", cls, TEXT)
		t.set_color("font_hover_color", cls, GOLD_BRIGHT)
		t.set_color("font_pressed_color", cls, GOLD)
		t.set_color("font_focus_color", cls, TEXT)
		t.set_color("font_hover_pressed_color", cls, GOLD_BRIGHT)
		t.set_color("font_disabled_color", cls, Color("#4f5878"))
		t.set_stylebox("focus", cls, StyleBoxEmpty.new())
	if btn_font != null:
		t.set_font("font", "Button", btn_font)
		t.set_font("font", "OptionButton", btn_font)
	t.set_font_size("font_size", "Button", fs(15))
	t.set_font_size("font_size", "OptionButton", fs(14))
	t.set_default_font_size(fs(16))
	t.set_stylebox("normal", "Button", box(Color("#0b1436"), Color("#2a3770")))
	t.set_stylebox("hover", "Button", glow_box(Color("#101c48"), GOLD, Color(GOLD, 0.22), 1, 8, 6))
	t.set_stylebox("pressed", "Button", box(Color("#1d1a24"), GOLD, 2))
	t.set_stylebox("hover_pressed", "Button", box(Color("#1d1a24"), GOLD_BRIGHT, 2))
	t.set_stylebox("disabled", "Button", box(Color(0.03, 0.05, 0.14, 0.7), Color("#1a2246")))
	t.set_stylebox("panel", "PanelContainer", panel_box())
	t.set_stylebox("normal", "OptionButton", box(Color("#0b1436"), Color("#2a3770")))
	t.set_stylebox("hover", "OptionButton", box(Color("#101c48"), GOLD))
	t.set_stylebox("pressed", "OptionButton", box(Color("#101c48"), GOLD))
	t.set_stylebox("disabled", "OptionButton", box(Color(0.03, 0.05, 0.14, 0.7), Color("#1a2246")))
	t.set_color("font_disabled_color", "OptionButton", Color("#4f5878"))
	var popup = box(Color("#0a1230"), LINE_BRIGHT, 1, 6)
	popup.shadow_color = Color(0, 0, 0, 0.5)
	popup.shadow_size = 10
	t.set_stylebox("panel", "PopupMenu", popup)
	t.set_stylebox("hover", "PopupMenu", box(Color("#18265e"), Color(0, 0, 0, 0), 0, 4))
	t.set_color("font_color", "PopupMenu", TEXT)
	t.set_color("font_hover_color", "PopupMenu", GOLD_BRIGHT)
	for cls in ["LineEdit", "TextEdit"]:
		t.set_stylebox("normal", cls, box(Color("#060c24"), Color("#24306a"), 1, 6))
		t.set_stylebox("focus", cls, box(Color("#060c24"), GOLD, 1, 6))
		t.set_stylebox("read_only", cls, box(Color("#060c24"), LINE, 1, 6))
		t.set_color("font_color", cls, TEXT)
		t.set_color("font_placeholder_color", cls, FAINT)
		t.set_color("caret_color", cls, GOLD)
		t.set_color("selection_color", cls, Color(GOLD, 0.3))
	t.set_stylebox("panel", "TooltipPanel", box(Color("#0a1230"), GOLD_DIM, 1, 6))
	t.set_color("font_color", "TooltipLabel", TEXT)
	for cls in ["VScrollBar", "HScrollBar"]:
		t.set_stylebox("scroll", cls, box(Color(0, 0, 0, 0.15), Color(0, 0, 0, 0), 0, 3))
		t.set_stylebox("grabber", cls, box(Color("#2a3770"), Color(0, 0, 0, 0), 0, 3))
		t.set_stylebox("grabber_highlight", cls, box(GOLD_DIM, Color(0, 0, 0, 0), 0, 3))
		t.set_stylebox("grabber_pressed", cls, box(GOLD, Color(0, 0, 0, 0), 0, 3))
	t.set_stylebox("background", "ProgressBar", box(Color("#060c24"), LINE, 1, 4))
	t.set_stylebox("fill", "ProgressBar", box(GOLD, GOLD, 0, 4))
	t.set_color("font_color", "ProgressBar", TEXT)
	# Check boxes: a clear box when off, a gold box with a dark tick when on (the default icons are hard to see on navy).
	var off = check_icon(false, true)
	var on = check_icon(true, true)
	for cls in ["CheckBox"]:
		t.set_icon("unchecked", cls, off)
		t.set_icon("checked", cls, on)
		t.set_icon("unchecked_disabled", cls, check_icon(false, false))
		t.set_icon("checked_disabled", cls, check_icon(true, false))
		t.set_stylebox("normal", cls, StyleBoxEmpty.new())
		t.set_stylebox("hover", cls, StyleBoxEmpty.new())
		t.set_stylebox("pressed", cls, StyleBoxEmpty.new())
		t.set_stylebox("hover_pressed", cls, StyleBoxEmpty.new())
	return t

# ---------- styling helpers ----------
# Engraved serif heading.
# The title bar across the top of a screen: a dark strip with a gold hairline along its bottom.
static func title_bar() -> StyleBoxFlat:
	var s = StyleBoxFlat.new()
	s.bg_color = Color(0.02, 0.03, 0.10, 0.78)
	s.border_color = Color(GOLD, 0.35)
	s.border_width_bottom = 1
	s.corner_radius_top_left = 10
	s.corner_radius_top_right = 10
	s.content_margin_left = 12
	s.content_margin_right = 12
	s.content_margin_top = 8
	s.content_margin_bottom = 8
	return s

# A glass panel: dark, see-through, with a thin pale rim (gold and warmer when chosen).
static func glass(chosen = false, radius = 10) -> StyleBoxFlat:
	var s = StyleBoxFlat.new()
	s.bg_color = Color(0.10, 0.08, 0.06, 0.82) if chosen else Color(0.03, 0.04, 0.12, 0.78)
	s.border_color = Color(GOLD, 0.85) if chosen else Color(0.70, 0.76, 0.95, 0.22)
	s.set_border_width_all(1)
	s.set_corner_radius_all(radius)
	s.shadow_color = Color(0, 0, 0, 0.35)
	s.shadow_size = 6
	s.content_margin_left = 16
	s.content_margin_right = 16
	s.content_margin_top = 12
	s.content_margin_bottom = 12
	s.anti_aliasing = true
	return s

# A section title: small gold caps with an optional count, and a fine line running on to the right.
class SectionTitle extends HBoxContainer:
	func _init(text = "", count = ""):
		add_theme_constant_override("separation", 10)
		var l = Label.new()
		l.text = str(text).to_upper()
		l.add_theme_font_size_override("font_size", 13)
		l.add_theme_color_override("font_color", Color("#e2b85a"))
		var f = preload("res://src/ui/ui_theme.gd").display(700, 3)
		if f != null:
			l.add_theme_font_override("font", f)
		add_child(l)
		if str(count) != "":
			var c = Label.new()
			c.text = str(count)
			c.add_theme_font_size_override("font_size", 12)
			c.add_theme_color_override("font_color", Color("#8f97b8"))
			add_child(c)
		var line = ColorRect.new()
		line.color = Color(0.89, 0.72, 0.35, 0.28)
		line.custom_minimum_size = Vector2(0, 1)
		line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		add_child(line)

static func heading(label, font_size = 28, color = GOLD, spacing = 3, weight = 700):
	var f = display(weight, spacing)
	if f != null:
		label.add_theme_font_override("font", f)
	label.add_theme_font_size_override("font_size", fs(font_size))
	label.add_theme_color_override("font_color", color)
	if label is Label:
		label.autowrap_mode = TextServer.AUTOWRAP_OFF
	return label

# Small spaced caps label used above groups ("MODE", "COST", "FACTION").
static func caption(label, color = GOLD_DIM):
	return heading(label, 13, color, 2, 700)

# Underlined tab: gold text and a gold underline when active.
static func tab(b, active):
	var on = StyleBoxFlat.new()
	on.bg_color = Color(0, 0, 0, 0)
	on.border_color = GOLD if active else Color(0, 0, 0, 0)
	on.border_width_bottom = 2
	on.content_margin_left = 14
	on.content_margin_right = 14
	on.content_margin_top = 12 if touch else 8
	on.content_margin_bottom = 12 if touch else 8
	var hover = on.duplicate()
	hover.border_color = GOLD_DIM if not active else GOLD
	for state in ["normal", "pressed", "disabled", "focus"]:
		b.add_theme_stylebox_override(state, on)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("hover_pressed", hover)
	b.add_theme_color_override("font_color", GOLD if active else Color("#aab2d4"))
	var f = display(700, 3)
	if f != null:
		b.add_theme_font_override("font", f)
	b.add_theme_font_size_override("font_size", fs(15))
	return b

# Rounded filter chip ("pill").
static func chip(b, active):
	var s = box(Color(GOLD, 0.12) if active else Color(0, 0, 0, 0), GOLD if active else Color("#3a4677"), 1, 14)
	s.content_margin_left = 10
	s.content_margin_right = 10
	s.content_margin_top = 2
	s.content_margin_bottom = 2
	var h = s.duplicate()
	h.border_color = GOLD
	b.add_theme_stylebox_override("normal", s)
	b.add_theme_stylebox_override("pressed", s)
	b.add_theme_stylebox_override("hover", h)
	b.add_theme_stylebox_override("hover_pressed", h)
	b.add_theme_font_override("font", ThemeDB.fallback_font)
	b.add_theme_font_size_override("font_size", fs(13))
	b.add_theme_color_override("font_color", GOLD if active else Color("#c8cde6"))
	b.custom_minimum_size = Vector2(0, 40 if touch else 26)
	return b

# Compact "< BACK" style button used at the top-left of every screen.
static func back(b):
	b.text = "<  BACK"
	b.set_meta("back", true)   # the Android back gesture presses it (TouchInput.go_back)
	var f = display(700, 3)
	if f != null:
		b.add_theme_font_override("font", f)
	b.add_theme_font_size_override("font_size", fs(13))
	b.add_theme_color_override("font_color", Color("#aab2d4"))
	b.add_theme_stylebox_override("normal", glow_box(Color("#081030"), Color("#2a3770"), Color(0.2, 0.3, 0.8, 0.18), 1, 6, 6))
	b.custom_minimum_size = Vector2(120, 48) if touch else Vector2(104, 36)
	return b

# Big call-to-action (gold border, warm glow).
static func primary(b):
	b.add_theme_stylebox_override("normal", glow_box(Color("#1a1608"), GOLD, Color(GOLD, 0.18), 1, 8, 8))
	b.add_theme_stylebox_override("hover", glow_box(Color("#2a210c"), GOLD_BRIGHT, Color(GOLD, 0.35), 2, 8, 12))
	b.add_theme_color_override("font_color", GOLD_BRIGHT)
	return b

# A 22-pixel check box icon drawn in code: a rounded outline, filled gold with a tick when checked.
static func check_icon(checked, enabled = true) -> ImageTexture:
	var n = 22
	var img = Image.create(n, n, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var border = (GOLD if checked else LINE_BRIGHT.lightened(0.25)) if enabled else Color("#2a3360")
	var fill = (GOLD if checked else Color("#060c24")) if enabled else Color("#0a1030")
	for y in range(n):
		for x in range(n):
			# Rounded square: skip the corner pixels outside a radius of 4.
			var cx = clamp(x, 4, n - 5)
			var cy = clamp(y, 4, n - 5)
			var d = Vector2(x - cx, y - cy).length()
			if d > 4.5:
				continue
			var edge = x < 2 or y < 2 or x > n - 3 or y > n - 3 or d > 3.0
			img.set_pixel(x, y, border if edge else fill)
	if checked:
		var tick = Color("#1a1206") if enabled else Color("#4f5878")
		var pts = [Vector2(5, 11), Vector2(9, 15), Vector2(17, 6)]
		for seg in [[pts[0], pts[1]], [pts[1], pts[2]]]:
			for i in range(41):
				var p = seg[0].lerp(seg[1], i / 40.0)
				for dx in [-1, 0, 1]:
					for dy in [-1, 0, 1]:
						if abs(dx) + abs(dy) <= 1:
							img.set_pixel(clamp(int(round(p.x)) + dx, 0, n - 1), clamp(int(round(p.y)) + dy, 0, n - 1), tick)
	return ImageTexture.create_from_image(img)
