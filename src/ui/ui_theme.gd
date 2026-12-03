extends RefCounted
# Shared look: deep night-sky panels with a gold accent. Colours live here so screens stay consistent.
const GOLD = Color("#e2b85a")
const GOLD_DIM = Color("#8c7238")
const TEXT = Color(0.92, 0.90, 0.95)
const DIM = Color(0.62, 0.60, 0.74)
const PANEL = Color(0.07, 0.07, 0.14, 0.88)
const PANEL_LIGHT = Color(0.12, 0.12, 0.22, 0.92)
const SKY_TOP = Color(0.03, 0.03, 0.08)
const SKY_BOTTOM = Color(0.09, 0.05, 0.16)

static func box(bg, border, width = 1, radius = 8):
	var s = StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(width)
	s.set_corner_radius_all(radius)
	s.content_margin_left = 10
	s.content_margin_right = 10
	s.content_margin_top = 6
	s.content_margin_bottom = 6
	return s

static func build():
	var t = Theme.new()
	t.set_color("font_color", "Label", TEXT)
	t.set_color("font_color", "Button", TEXT)
	t.set_color("font_hover_color", "Button", GOLD)
	t.set_color("font_pressed_color", "Button", GOLD)
	t.set_color("font_disabled_color", "Button", Color(0.5, 0.48, 0.58))
	t.set_stylebox("normal", "Button", box(PANEL_LIGHT, Color(0.30, 0.28, 0.42)))
	t.set_stylebox("hover", "Button", box(Color(0.16, 0.14, 0.26, 0.95), GOLD, 2))
	t.set_stylebox("pressed", "Button", box(Color(0.20, 0.16, 0.10, 0.95), GOLD, 2))
	t.set_stylebox("disabled", "Button", box(Color(0.06, 0.06, 0.10, 0.8), Color(0.18, 0.17, 0.24)))
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	t.set_stylebox("panel", "PanelContainer", box(PANEL, Color(0.25, 0.22, 0.36), 1, 10))
	t.set_color("font_color", "OptionButton", TEXT)
	t.set_stylebox("normal", "OptionButton", box(PANEL_LIGHT, GOLD_DIM))
	t.set_stylebox("hover", "OptionButton", box(PANEL_LIGHT, GOLD, 2))
	t.set_stylebox("normal", "LineEdit", box(Color(0.04, 0.04, 0.09), GOLD_DIM))
	t.set_stylebox("normal", "TextEdit", box(Color(0.04, 0.04, 0.09), GOLD_DIM))
	t.set_stylebox("normal", "SpinBox", box(Color(0.04, 0.04, 0.09), GOLD_DIM))
	t.set_stylebox("background", "ProgressBar", box(Color(0.05, 0.05, 0.1), Color(0.25, 0.22, 0.36), 1, 4))
	t.set_stylebox("fill", "ProgressBar", box(GOLD, GOLD, 0, 4))
	return t
