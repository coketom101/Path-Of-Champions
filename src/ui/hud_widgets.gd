extends Control
# Small drawn HUD pieces for the battle screen: Nexus orb, mana gems, floating damage numbers.
const UITheme = preload("res://src/ui/ui_theme.gd")

var kind = "nexus"     # nexus, mana, float
var value = 0
var max_value = 0
var extra = 0          # spell mana for the mana row
var tint = Color(0.4, 0.7, 1.0)
var label = ""

static func nexus(health, max_health, enemy):
	var w = new()
	w.kind = "nexus"
	w.value = health
	w.max_value = max_health
	w.tint = Color(0.85, 0.25, 0.30) if enemy else Color(0.30, 0.65, 1.0)
	w.custom_minimum_size = Vector2(74, 74)
	w.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return w

static func mana(current, gems, spell):
	var w = new()
	w.kind = "mana"
	w.value = current
	w.max_value = gems
	w.extra = spell
	w.custom_minimum_size = Vector2(10 * 15 + 3 * 15 + 20, 24)
	w.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return w

static func floating(text, color):
	var w = new()
	w.kind = "float"
	w.label = text
	w.tint = color
	w.mouse_filter = Control.MOUSE_FILTER_IGNORE
	w.size = Vector2(60, 30)
	return w

func _ready():
	if kind == "float":
		var t = create_tween()
		t.set_parallel(true)
		t.tween_property(self, "position:y", position.y - 40, 0.9)
		t.tween_property(self, "modulate:a", 0.0, 0.9).set_delay(0.3)
		t.chain().tween_callback(queue_free)

func _draw():
	var font = get_theme_default_font()
	match kind:
		"nexus":
			var c = size / 2
			var r = min(size.x, size.y) / 2 - 3
			draw_circle(c, r + 3, Color(0, 0, 0, 0.5))
			draw_circle(c, r, tint.darkened(0.6))
			var frac = clamp(float(value) / max(1, max_value), 0.0, 1.0)
			draw_arc(c, r - 3, -PI / 2, -PI / 2 + TAU * frac, 48, tint, 5, true)
			draw_circle(c, r * 0.62, tint.darkened(0.25))
			draw_arc(c, r + 1, 0, TAU, 48, UITheme.GOLD, 2, true)
			var s = str(value)
			var dims = font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 24)
			draw_string_outline(font, c + Vector2(-dims.x / 2, 8), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, 4, Color.BLACK)
			draw_string(font, c + Vector2(-dims.x / 2, 8), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color.WHITE)
		"mana":
			for i in range(10):
				var center = Vector2(8 + i * 15, 12)
				var poly = PackedVector2Array([center + Vector2(0, -7), center + Vector2(6, 0), center + Vector2(0, 7), center + Vector2(-6, 0)])
				if i < value:
					draw_colored_polygon(poly, Color(0.35, 0.65, 1.0))
				elif i < max_value:
					draw_colored_polygon(poly, Color(0.12, 0.18, 0.32))
				poly.append(poly[0])
				draw_polyline(poly, Color(0.55, 0.75, 1.0, 0.8 if i < max_value else 0.25), 1.2, true)
			for i in range(3):
				var center = Vector2(10 * 15 + 18 + i * 15, 12)
				var col = Color(0.75, 0.45, 1.0) if i < extra else Color(0.25, 0.15, 0.35)
				draw_circle(center, 6, col)
				draw_arc(center, 6, 0, TAU, 16, Color(0.85, 0.65, 1.0, 0.8), 1.2, true)
		"float":
			draw_string_outline(font, Vector2(0, 22), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, 5, Color.BLACK)
			draw_string(font, Vector2(0, 22), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, tint)
