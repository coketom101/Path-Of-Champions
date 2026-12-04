extends Control
# Drawn HUD pieces for the battle screen: Nexus planets, mana gems, the round PASS ring, attack-token
# badges and floating damage numbers. No image assets.
const UITheme = preload("res://src/ui/ui_theme.gd")

var kind = "nexus"     # nexus, mana, float, token
var value = 0
var max_value = 0
var extra = 0          # spell mana for the mana row
var tint = Color(0.4, 0.7, 1.0)
var label = ""
var enemy = false
var vertical = false
var mana_from = []     # mana row: [mana, gems, spell mana] before the change being animated
var mana_t = 1.0:      # 0..1 progress of that change
	set(v):
		mana_t = v
		queue_redraw()
var pop = 0.0:         # Nexus: 0..1 swell of the number as a hit lands
	set(v):
		pop = v
		queue_redraw()

static func nexus(health, max_health, is_enemy):
	var w = new()
	w.kind = "nexus"
	w.value = health
	w.max_value = max_health
	w.enemy = is_enemy
	w.tint = Color("#9ff0c8") if is_enemy else Color("#ffd27a")
	w.custom_minimum_size = Vector2(150, 92)
	w.mouse_filter = Control.MOUSE_FILTER_PASS
	w.tooltip_text = "%s Nexus: %d of %d health" % ["Enemy" if is_enemy else "Your", health, max_health]
	return w

static func mana(current, gems, spell):
	var w = new()
	w.kind = "mana"
	w.value = current
	w.max_value = gems
	w.extra = spell
	w.custom_minimum_size = Vector2(212, 22)
	w.mouse_filter = Control.MOUSE_FILTER_PASS
	w.tooltip_text = "Mana %d of %d, spell mana %d of 3" % [current, gems, spell]
	return w

static func token(has_token, is_enemy):
	var w = new()
	w.kind = "token"
	w.value = 1 if has_token else 0
	w.enemy = is_enemy
	w.custom_minimum_size = Vector2(30, 30)
	w.mouse_filter = Control.MOUSE_FILTER_PASS
	w.tooltip_text = ("Has the attack token: can attack this round" if has_token else "No attack token this round")
	return w

# Mana row animation (battle_fx.gd): show the old values now, then blend to the current ones.
func hold_mana(from):
	mana_from = from.duplicate()
	mana_t = 0.0

func play_mana(from, _to, at):
	mana_from = from.duplicate()
	mana_t = 0.0
	var t = create_tween()
	t.tween_interval(at)
	t.tween_property(self, "mana_t", 1.0, 0.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

static func floating(text, color, font_size = 28):
	var w = new()
	w.kind = "float"
	w.label = text
	w.tint = color
	w.value = font_size
	w.mouse_filter = Control.MOUSE_FILTER_IGNORE
	w.size = Vector2(60, 30) * (font_size / 28.0)
	return w

func _ready():
	if kind == "float":
		# punches in big, settles, then drifts up and fades
		pivot_offset = Vector2(size.y * 0.5, size.y * 0.5)
		scale = Vector2(1.8, 1.8)
		var t = create_tween()
		t.set_parallel(true)
		t.tween_property(self, "position:y", position.y - 46, 1.0).set_delay(0.12)
		t.tween_property(self, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		t.tween_property(self, "modulate:a", 0.0, 0.9).set_delay(0.45)
		t.chain().tween_callback(queue_free)

func _draw():
	var font = UITheme.display(800, 0)
	if font == null:
		font = get_theme_default_font()
	match kind:
		"nexus":
			_draw_planet(Vector2(44, size.y / 2), 34)
			var s = str(value)
			var fs = int(40 * (1.0 + 0.4 * pop))
			var pos = Vector2(92, size.y / 2 + font.get_ascent(fs) * 0.38)
			var col = Color.WHITE if value > max_value / 4 else Color(1, 0.55, 0.5)
			draw_string_outline(font, pos, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 6, Color(0, 0, 0, 0.8))
			draw_string(font, pos, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col.lerp(Color(1, 0.35, 0.3), pop))
		"mana":
			# while a change is animated (mana_t < 1), each gem blends from how it was to how it is now
			var was = mana_from if mana_from.size() == 3 and mana_t < 1.0 else [value, max_value, extra]
			var t = mana_t if mana_from.size() == 3 else 1.0
			var glow = sin(t * PI)
			for i in range(10):
				var center = Vector2(8 + i * 14.5, 11)
				var poly = PackedVector2Array([center + Vector2(0, -8), center + Vector2(5.5, 0), center + Vector2(0, 8), center + Vector2(-5.5, 0)])
				var slot = lerp(1.0 if i < was[1] else 0.0, 1.0 if i < max_value else 0.0, t)
				var lit = lerp(1.0 if i < was[0] else 0.0, 1.0 if i < value else 0.0, t)
				if slot > 0.0:
					draw_colored_polygon(poly, Color(Color("#122452"), slot))
				if lit > 0.0:
					draw_colored_polygon(poly, Color(Color("#4aa8ff"), lit))
					draw_colored_polygon(PackedVector2Array([center + Vector2(0, -8), center + Vector2(5.5, 0), center + Vector2(0, 0), center + Vector2(-5.5, 0)]), Color(Color("#a8dcff"), lit))
				if glow > 0.01 and (i < value) != (i < was[0] or false) and i < max(value, was[0]):
					var gc = Color("#bfe6ff") if i < value else Color("#ffffff")
					draw_circle(center, 7.0 + 5.0 * glow, Color(gc, 0.35 * glow))
				poly.append(poly[0])
				draw_polyline(poly, Color(0.6, 0.8, 1.0, 0.2 + 0.65 * slot), 1.1, true)
			for i in range(3):
				var center = Vector2(10 * 14.5 + 22 + i * 15, 11)
				var on = lerp(1.0 if i < was[2] else 0.0, 1.0 if i < extra else 0.0, t)
				draw_circle(center, 6.5, Color("#1e1236"))
				if on > 0.0:
					draw_circle(center, 6.5, Color(Color("#b46cff"), on))
					draw_circle(center + Vector2(-1.5, -2), 2.5, Color(1, 0.9, 1, 0.6 * on))
				if glow > 0.01 and (i < extra) != (i < was[2]):
					draw_circle(center, 7.0 + 5.0 * glow, Color(0.85, 0.65, 1.0, 0.35 * glow))
				draw_arc(center, 6.5, 0, TAU, 18, Color(0.85, 0.65, 1.0, 0.35 + 0.5 * on), 1.1, true)
		"token":
			var c = size / 2
			var on = value > 0
			draw_circle(c, 13, Color("#2a1a06") if on else Color(0.05, 0.07, 0.16, 0.8))
			draw_arc(c, 13, 0, TAU, 24, UITheme.GOLD if on else UITheme.FAINT, 1.5, true)
			var col = UITheme.GOLD_BRIGHT if on else UITheme.FAINT
			draw_line(c + Vector2(-6, 6), c + Vector2(6, -6), col, 2.2, true)
			draw_line(c + Vector2(-6, 2), c + Vector2(-2, 6), col, 2.0, true)
			draw_line(c + Vector2(6, -6), c + Vector2(3, -6), col, 1.5, true)
		"float":
			var fs = value if value > 0 else 28
			var base_y = fs * 0.86
			draw_string_outline(font, Vector2(0, base_y), label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 6 + fs / 14, Color.BLACK)
			draw_string(font, Vector2(0, base_y), label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, tint)

# A glowing planet: halo, shaded sphere with surface bands, rim light and a health arc.
func _draw_planet(c, r):
	for i in range(6):
		draw_circle(c, r + 18 - i * 3, Color(tint, 0.035 + i * 0.012))
	var dark = tint.darkened(0.75)
	var steps = 10
	for i in range(steps):
		var t = float(i) / steps
		var rr = r * (1.0 - t * 0.85)
		draw_circle(c + Vector2(-r * 0.25, -r * 0.25) * t, rr, dark.lerp(tint, t * 0.9))
	var rng = RandomNumberGenerator.new()
	rng.seed = 77 if enemy else 31
	for i in range(7):
		var y = rng.randf_range(-r * 0.8, r * 0.8)
		var half = sqrt(max(0.0, r * r - y * y)) * 0.92
		draw_line(c + Vector2(-half, y), c + Vector2(half, y + rng.randf_range(-3, 3)), Color(1, 1, 1, rng.randf_range(0.04, 0.12)), rng.randf_range(2, 5), true)
	draw_arc(c, r, -PI * 0.9, -PI * 0.15, 24, Color(1, 1, 1, 0.45), 2.0, true)
	var frac = clamp(float(value) / max(1, max_value), 0.0, 1.0)
	draw_arc(c, r + 5, -PI / 2, -PI / 2 + TAU, 64, Color(0, 0, 0, 0.45), 3.0, true)
	draw_arc(c, r + 5, -PI / 2, -PI / 2 + TAU * frac, 64, Color(tint.lightened(0.2), 0.9), 3.0, true)
