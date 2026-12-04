extends Button
# A round, drawn map node used by the adventure map and the constellation: an orb with a glyph,
# a caption underneath, and a state (open = can be chosen, done, locked, current).
const UITheme = preload("res://src/ui/ui_theme.gd")

var glyph = "battle"   # battle, elite, boss, shop, healer, card, power, relic, gold, event, star, bonus
var state = "locked"
var caption = ""
var sub = ""
var radius = 24.0
var pulse = 0.0
var mark = ""   # a third line, such as the enemy effect of a battle stop; draws a small rune on the orb too
const MARK_COLOR = Color(0.82, 0.6, 1.0)
var tier = ""   # "rare" or "epic": a stop tier gem on the lower left of the orb (src/adventure/wayfarers.gd)
const TIER_COLORS = {"rare": Color(0.45, 0.70, 1.0), "epic": Color(0.80, 0.50, 1.0)}

func setup(glyph_name, node_state, caption_text, sub_text = "", r = 24.0):
	glyph = glyph_name
	state = node_state
	caption = caption_text
	sub = sub_text
	radius = r
	text = ""
	flat = true
	focus_mode = Control.FOCUS_NONE
	custom_minimum_size = Vector2(max(r * 2 + 70, 120), r * 2 + 44)
	size = custom_minimum_size
	mouse_entered.connect(queue_redraw)
	mouse_exited.connect(queue_redraw)
	return self

func center():
	return Vector2(size.x / 2, radius + 6)

func _process(delta):
	if state == "open":
		pulse = fmod(pulse + delta, 2.0)
		queue_redraw()

func _draw():
	var c = center()
	var r = radius
	var hot = is_hovered()
	var gold = UITheme.GOLD
	var wave = 0.5 + 0.5 * sin(pulse * PI)
	var ring = Color("#3a4677")
	var fill = Color("#0a1233")
	var ink = Color("#6f78a8")
	match state:
		"open":
			for i in range(6):
				draw_circle(c, r + 12 - i * 2, Color(gold, (0.03 + i * 0.015) * (0.6 + 0.4 * wave)))
			ring = UITheme.GOLD_BRIGHT
			fill = Color("#141e4e")
			ink = UITheme.GOLD_BRIGHT
		"done":
			ring = gold
			fill = Color("#2e220a")
			ink = gold
		"current":
			for i in range(5):
				draw_circle(c, r + 10 - i * 2, Color(0.5, 0.7, 1.0, 0.05 + i * 0.02))
			ring = Color("#8fb4ff")
			fill = Color("#122458")
			ink = Color.WHITE
	if hot and state != "locked":
		ring = ring.lightened(0.3)
	draw_circle(c + Vector2(0, 2), r + 1, Color(0, 0, 0, 0.5))
	draw_circle(c, r, fill)
	draw_circle(c + Vector2(-r * 0.25, -r * 0.3), r * 0.5, Color(1, 1, 1, 0.05))
	draw_arc(c, r, 0, TAU, 48, ring, 2.0 if state != "locked" else 1.2, true)
	if glyph == "boss":
		draw_arc(c, r + 4, 0, TAU, 48, Color(ring, 0.6), 1.0, true)
	_glyph(c, r * 0.5, ink)
	if TIER_COLORS.has(tier):
		var gat = c + Vector2(-r * 0.72, r * 0.62)
		var g = 6.5 if tier == "epic" else 5.5
		var gem = PackedVector2Array([gat + Vector2(0, -g), gat + Vector2(g * 0.8, 0), gat + Vector2(0, g), gat + Vector2(-g * 0.8, 0)])
		draw_colored_polygon(gem, Color(TIER_COLORS[tier], 0.95 if state != "locked" else 0.6))
		gem.append(gem[0])
		draw_polyline(gem, Color(1, 1, 1, 0.8), 1.0, true)
	var font = UITheme.display(700, 1)
	if font == null:
		font = get_theme_default_font()
	var fs = 11
	var col = UITheme.TEXT if state != "locked" else UITheme.FAINT
	if state == "open":
		col = UITheme.GOLD_BRIGHT
	_text_center(font, caption.to_upper(), Vector2(c.x, c.y + r + 16), fs, col)
	if sub != "":
		_text_center(get_theme_default_font(), sub, Vector2(c.x, c.y + r + 30), 10, Color(UITheme.DIM, 0.9 if state != "locked" else 0.6))
	if mark != "":
		var at = c + Vector2(r * 0.72, -r * 0.72)
		var d = 6.0
		var rune = PackedVector2Array([at + Vector2(0, -d), at + Vector2(d, 0), at + Vector2(0, d), at + Vector2(-d, 0)])
		draw_colored_polygon(rune, Color("#2a1440"))
		rune.append(rune[0])
		draw_polyline(rune, MARK_COLOR, 1.5, true)
		_text_center(get_theme_default_font(), mark, Vector2(c.x, c.y + r + (43 if sub != "" else 30)), 10,
			Color(MARK_COLOR, 0.95 if state != "locked" else 0.65))

func _text_center(font, s, at, fs, col):
	var w = font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	draw_string_outline(font, at - Vector2(w / 2, 0), s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 3, Color(0, 0, 0, 0.8))
	draw_string(font, at - Vector2(w / 2, 0), s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)

func _glyph(c, s, col):
	var lw = 2.0
	match glyph:
		"battle", "elite":
			draw_line(c + Vector2(-s, s), c + Vector2(s, -s), col, lw, true)
			draw_line(c + Vector2(s, s), c + Vector2(-s, -s), col, lw, true)
			draw_line(c + Vector2(-s * 0.9, s * 0.4), c + Vector2(-s * 0.4, s * 0.9), col, lw, true)
			draw_line(c + Vector2(s * 0.9, s * 0.4), c + Vector2(s * 0.4, s * 0.9), col, lw, true)
			if glyph == "elite":
				_crown(c + Vector2(0, -s * 1.45), s * 0.55, col)
		"boss":
			_crown(c + Vector2(0, s * 0.1), s * 1.1, col)
		"shop":
			draw_arc(c + Vector2(0, s * 0.25), s * 0.8, 0, TAU, 24, col, lw, true)
			draw_line(c + Vector2(-s * 0.35, -s * 0.55), c + Vector2(s * 0.35, -s * 0.55), col, lw, true)
			draw_line(c + Vector2(-s * 0.2, -s * 0.9), c + Vector2(0, -s * 0.55), col, lw, true)
			draw_line(c + Vector2(s * 0.2, -s * 0.9), c + Vector2(0, -s * 0.55), col, lw, true)
		"healer":
			draw_rect(Rect2(c + Vector2(-s * 0.25, -s * 0.85), Vector2(s * 0.5, s * 1.7)), col)
			draw_rect(Rect2(c + Vector2(-s * 0.85, -s * 0.25), Vector2(s * 1.7, s * 0.5)), col)
		"card":
			draw_rect(Rect2(c + Vector2(-s * 0.6, -s * 0.85), Vector2(s * 1.2, s * 1.7)), col, false, lw)
			draw_line(c + Vector2(-s * 0.3, -s * 0.2), c + Vector2(s * 0.3, -s * 0.2), col, 1.2, true)
			draw_line(c + Vector2(-s * 0.3, s * 0.2), c + Vector2(s * 0.3, s * 0.2), col, 1.2, true)
		"power", "bonus":
			var k = 1.0 if glyph == "power" else 0.75
			var pts = PackedVector2Array()
			for i in range(9):
				var rad = s * k if i % 2 == 0 else s * 0.28 * k
				var ang = -PI / 2 + TAU * i / 8.0
				pts.append(c + Vector2(cos(ang), sin(ang)) * rad)
			draw_colored_polygon(pts, Color(col, 0.35))
			draw_polyline(pts, col, 1.5, true)
		"relic":
			var pts = PackedVector2Array([c + Vector2(0, -s), c + Vector2(s * 0.75, -s * 0.2), c + Vector2(0, s),
				c + Vector2(-s * 0.75, -s * 0.2), c + Vector2(0, -s)])
			draw_colored_polygon(pts, Color(col, 0.3))
			draw_polyline(pts, col, lw, true)
			draw_line(c + Vector2(-s * 0.75, -s * 0.2), c + Vector2(s * 0.75, -s * 0.2), col, 1.2, true)
		"item":   # a gem
			var pts = PackedVector2Array([c + Vector2(-s * 0.55, -s * 0.45), c + Vector2(s * 0.55, -s * 0.45), c + Vector2(s * 0.85, -s * 0.05),
				c + Vector2(0, s * 0.85), c + Vector2(-s * 0.85, -s * 0.05), c + Vector2(-s * 0.55, -s * 0.45)])
			draw_colored_polygon(pts, Color(col, 0.3))
			draw_polyline(pts, col, lw, true)
			draw_line(c + Vector2(-s * 0.85, -s * 0.05), c + Vector2(s * 0.85, -s * 0.05), col, 1.2, true)
			draw_line(c + Vector2(-s * 0.2, -s * 0.05), c + Vector2(0, s * 0.85), Color(col, 0.7), 1.0, true)
			draw_line(c + Vector2(s * 0.2, -s * 0.05), c + Vector2(0, s * 0.85), Color(col, 0.7), 1.0, true)
		"champion":   # two allies, one behind the other
			draw_circle(c + Vector2(s * 0.35, -s * 0.45), s * 0.26, Color(col, 0.45))
			draw_arc(c + Vector2(s * 0.35, s * 0.55), s * 0.5, PI, TAU, 16, Color(col, 0.6), 1.4, true)
			draw_circle(c + Vector2(-s * 0.2, -s * 0.3), s * 0.32, Color(col, 0.35))
			draw_arc(c + Vector2(-s * 0.2, -s * 0.3), s * 0.32, 0, TAU, 20, col, lw, true)
			draw_arc(c + Vector2(-s * 0.2, s * 0.85), s * 0.65, PI, TAU, 18, col, lw, true)
			draw_line(c + Vector2(-s * 0.85, s * 0.85), c + Vector2(s * 0.45, s * 0.85), col, lw, true)
		"upgrade":   # an arrow rising from an anvil
			draw_rect(Rect2(c + Vector2(-s * 0.85, s * 0.35), Vector2(s * 1.7, s * 0.3)), Color(col, 0.5))
			draw_rect(Rect2(c + Vector2(-s * 0.35, s * 0.65), Vector2(s * 0.7, s * 0.3)), Color(col, 0.5))
			draw_line(c + Vector2(0, s * 0.2), c + Vector2(0, -s * 0.9), col, lw, true)
			draw_line(c + Vector2(-s * 0.45, -s * 0.45), c + Vector2(0, -s * 0.9), col, lw, true)
			draw_line(c + Vector2(s * 0.45, -s * 0.45), c + Vector2(0, -s * 0.9), col, lw, true)
		"removal":   # a card struck through
			draw_rect(Rect2(c + Vector2(-s * 0.55, -s * 0.8), Vector2(s * 1.1, s * 1.6)), col, false, lw)
			draw_line(c + Vector2(-s * 0.9, s * 0.9), c + Vector2(s * 0.9, -s * 0.9), col, lw + 0.5, true)
		"treasure":   # a chest
			draw_rect(Rect2(c + Vector2(-s * 0.9, -s * 0.15), Vector2(s * 1.8, s * 0.95)), Color(col, 0.3))
			draw_rect(Rect2(c + Vector2(-s * 0.9, -s * 0.15), Vector2(s * 1.8, s * 0.95)), col, false, lw)
			draw_arc(c + Vector2(0, -s * 0.15), s * 0.9, PI, TAU, 18, col, lw, true)
			draw_rect(Rect2(c + Vector2(-s * 0.15, -s * 0.05), Vector2(s * 0.3, s * 0.35)), col)
		"gold":
			draw_circle(c, s * 0.85, Color(col, 0.25))
			draw_arc(c, s * 0.85, 0, TAU, 24, col, lw, true)
			draw_arc(c, s * 0.5, 0, TAU, 24, col, 1.2, true)
		"event":
			var font = UITheme.display(900, 0)
			if font == null:
				font = get_theme_default_font()
			var fs = int(s * 2.2)
			var w = font.get_string_size("?", HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			draw_string(font, c + Vector2(-w / 2, s * 0.75), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
		"star":
			var pts = PackedVector2Array()
			for i in range(11):
				var rad = s * 1.05 if i % 2 == 0 else s * 0.45
				var ang = -PI / 2 + TAU * i / 10.0
				pts.append(c + Vector2(cos(ang), sin(ang)) * rad)
			draw_colored_polygon(pts, Color(col, 0.45 if state == "done" else 0.15))
			draw_polyline(pts, col, 1.6, true)
		_:
			draw_circle(c, s * 0.4, col)

func _crown(c, s, col):
	var pts = PackedVector2Array([c + Vector2(-s, s * 0.5), c + Vector2(-s, -s * 0.5), c + Vector2(-s * 0.5, 0), c + Vector2(0, -s * 0.8),
		c + Vector2(s * 0.5, 0), c + Vector2(s, -s * 0.5), c + Vector2(s, s * 0.5), c + Vector2(-s, s * 0.5)])
	draw_colored_polygon(pts, Color(col, 0.3))
	draw_polyline(pts, col, 1.8, true)
