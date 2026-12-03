extends Button
# A drawn card: frame, cost gem, procedural sigil art, name banner, rules text and stat badges.
# Everything is drawn in code from card data, so no image assets are needed (custom art can be added later).
const UITheme = preload("res://src/ui/ui_theme.gd")

const FRAME_COLORS = {"unit": Color(0.32, 0.26, 0.45), "champion": Color("#e2b85a"), "spell": Color(0.30, 0.52, 0.86),
	"equipment": Color(0.32, 0.74, 0.60), "landmark": Color(0.78, 0.48, 0.30)}
const BODY_COLORS = {"unit": Color(0.10, 0.09, 0.17), "champion": Color(0.16, 0.12, 0.07), "spell": Color(0.06, 0.10, 0.20),
	"equipment": Color(0.05, 0.14, 0.12), "landmark": Color(0.16, 0.09, 0.06)}
const MARK_COLORS = {"playable": Color(0.40, 0.95, 0.55), "selected": Color("#e2b85a"), "target": Color(0.40, 0.82, 1.0),
	"committed": Color(1.0, 0.55, 0.18)}

var info = {}          # name, cost, power, health, kind, type, text, keywords, id, base_power, base_health, damaged, countdown, status
var mark = "none"
var compact = false    # board units: no rules text, bigger stats
var dim = false
var name_label
var text_label

func setup(card_info, card_mark = "none", is_compact = false):
	info = card_info
	mark = card_mark
	compact = is_compact
	text = ""
	flat = true
	focus_mode = Control.FOCUS_NONE
	clip_contents = false
	name_label = _label(13 if not compact else 12, Color(0.97, 0.95, 0.90))
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.text = info.get("name", "")
	name_label.clip_text = false
	name_label.max_lines_visible = 2
	if name_label.text.length() > 14:
		name_label.add_theme_font_size_override("font_size", 11 if compact else 12)
	text_label = _label(11, Color(0.86, 0.85, 0.92))
	text_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var lines = []
	if not info.get("keywords", []).is_empty():
		lines.append(", ".join(PackedStringArray(info["keywords"])))
	for s in info.get("status", []):
		lines.append(s)
	if not compact and info.get("text", "") != "":
		lines.append(info["text"])
	text_label.text = "\n".join(PackedStringArray(lines))
	resized.connect(_layout)
	mouse_entered.connect(func(): _hover(true))
	mouse_exited.connect(func(): _hover(false))
	_layout()
	return self

func _label(font_size, color):
	var l = Label.new()
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	l.add_theme_constant_override("outline_size", 3)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.clip_text = true
	add_child(l)
	return l

func _layout():
	var w = size.x
	var h = size.y
	var art_bottom = h * (0.42 if not compact else 0.40)
	name_label.position = Vector2(8, art_bottom + 2)
	var name_h = 36 if not compact else 34
	name_label.size = Vector2(w - 12, name_h)
	name_label.position.x = 6
	name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	text_label.position = Vector2(8, art_bottom + name_h)
	text_label.size = Vector2(w - 16, max(10, h - art_bottom - name_h - 26))
	text_label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	pivot_offset = size / 2
	queue_redraw()

func _hover(on):
	var t = create_tween()
	t.tween_property(self, "scale", Vector2(1.06, 1.06) if on else Vector2.ONE, 0.08)
	z_index = 5 if on else 0

func _kind():
	return info.get("kind", "unit")

func _draw():
	var w = size.x
	var h = size.y
	var frame = FRAME_COLORS.get(_kind(), FRAME_COLORS["unit"])
	var body = BODY_COLORS.get(_kind(), BODY_COLORS["unit"])
	var rect = Rect2(Vector2.ZERO, size)
	# Highlight glow
	if MARK_COLORS.has(mark):
		var glow = MARK_COLORS[mark]
		for i in range(3):
			var pad = 6 - i * 2
			draw_style_box(_rounded(Color(glow, 0.18 + 0.12 * i), Color(0, 0, 0, 0), 0, 12), rect.grow(pad))
	draw_style_box(_rounded(body, frame, 2 if mark == "none" else 3, 10), rect)
	# Art window with a procedural sigil
	var art_bottom = h * (0.42 if not compact else 0.40)
	var art = Rect2(6, 6, w - 12, art_bottom - 6)
	_draw_art(art, frame)
	# Cost gem
	if info.has("cost"):
		var c = Vector2(16, 16)
		draw_circle(c, 14, Color(0.06, 0.10, 0.25))
		draw_circle(c, 12, Color(0.20, 0.45, 0.95))
		draw_arc(c, 13, 0, TAU, 24, Color(0.75, 0.88, 1.0), 1.5, true)
		_center_text(str(info["cost"]), c, 15, Color.WHITE)
	# Countdown badge
	if int(info.get("countdown", -1)) >= 0:
		var cc = Vector2(w - 16, 16)
		draw_circle(cc, 13, Color(0.35, 0.15, 0.05))
		draw_arc(cc, 13, 0, TAU, 24, UITheme.GOLD, 2, true)
		_center_text(str(info["countdown"]), cc, 14, UITheme.GOLD)
	# Stat badges
	if info.has("power"):
		var pc = Vector2(16, h - 16)
		var buffed_p = int(info["power"]) > int(info.get("base_power", info["power"]))
		draw_circle(pc, 14, Color(0.25, 0.12, 0.04))
		draw_circle(pc, 12, Color(0.85, 0.52, 0.12))
		_center_text(str(info["power"]), pc, 15, Color(0.6, 1.0, 0.6) if buffed_p else Color.WHITE)
	if info.has("health"):
		var hc = Vector2(w - 16, h - 16)
		draw_circle(hc, 14, Color(0.25, 0.04, 0.06))
		draw_circle(hc, 12, Color(0.78, 0.15, 0.20))
		var col = Color.WHITE
		if info.get("damaged", false):
			col = Color(1.0, 0.55, 0.55)
		elif int(info["health"]) > int(info.get("base_health", info["health"])):
			col = Color(0.6, 1.0, 0.6)
		_center_text(str(info["health"]), hc, 15, col)
	if info.get("type", "") in ["spell", "landmark", "equipment", "power"] and not compact:
		_center_text(info.get("subtitle", info["type"].capitalize()), Vector2(w / 2, h - 12), 10, Color(frame, 0.9))
	if dim:
		draw_rect(rect, Color(0, 0, 0, 0.35))

func _draw_art(art, frame):
	var seed_value = hash(info.get("id", info.get("name", "")))
	var a = Color(frame.darkened(0.55), 1.0)
	var b = Color(frame.darkened(0.15), 1.0)
	var bands = 10
	for i in range(bands):
		var t = float(i) / bands
		draw_rect(Rect2(art.position.x, art.position.y + art.size.y * t, art.size.x, art.size.y / bands + 1), a.lerp(b, t * t))
	var center = art.get_center()
	var r = min(art.size.x, art.size.y) * 0.34
	var points = 3 + abs(seed_value) % 5
	var turn = float(abs(seed_value >> 4) % 100) / 100.0 * TAU
	var glow = Color(1, 1, 1, 0.10)
	draw_circle(center, r * 1.25, glow)
	var poly = PackedVector2Array()
	for i in range(points * 2):
		var rad = r if i % 2 == 0 else r * 0.45
		var ang = turn + TAU * i / (points * 2)
		poly.append(center + Vector2(cos(ang), sin(ang)) * rad)
	draw_colored_polygon(poly, Color(1, 1, 1, 0.22))
	poly.append(poly[0])
	draw_polyline(poly, Color(1, 1, 1, 0.55), 1.5, true)
	draw_arc(center, r * 0.32, 0, TAU, 20, Color(1, 1, 1, 0.6), 1.5, true)

func _center_text(s, at, font_size, color):
	var font = get_theme_default_font()
	var dims = font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
	var pos = at + Vector2(-dims.x / 2, dims.y / 4 + 1)
	draw_string_outline(font, pos, s, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 3, Color(0, 0, 0, 0.8))
	draw_string(font, pos, s, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)

static func _rounded(bg, border, width, radius):
	var s = StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(width)
	s.set_corner_radius_all(radius)
	s.anti_aliasing = true
	return s
