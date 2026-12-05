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
var shape = "planet"   # Nexus style (Cosmetics): planet, sun, crystal or ring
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
	w.custom_minimum_size = Vector2(176, 34)
	w.mouse_filter = Control.MOUSE_FILTER_PASS
	w.tooltip_text = "Mana %d of %d, spell mana %d of 3" % [current, gems, spell]
	return w

static func token(has_token, is_enemy):
	var w = new()
	w.kind = "token"
	w.value = 1 if has_token else 0
	w.enemy = is_enemy
	w.custom_minimum_size = Vector2(38, 38)
	w.mouse_filter = Control.MOUSE_FILTER_PASS
	w.tooltip_text = ("%s the attack token: %s attack this round" % (["Enemy has", "they can"] if is_enemy else ["You have", "you can"])) if has_token \
		else ("%s no attack token this round" % ("The enemy has" if is_enemy else "You have"))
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
			_draw_nexus_shape(Vector2(44, size.y / 2), 34)
			var s = str(value)
			var fs = int(40 * (1.0 + 0.4 * pop))
			var pos = Vector2(92, size.y / 2 + font.get_ascent(fs) * 0.38)
			var col = Color.WHITE if value > max_value / 4 else Color(1, 0.55, 0.5)
			draw_string_outline(font, pos, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 6, Color(0, 0, 0, 0.8))
			draw_string(font, pos, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col.lerp(Color(1, 0.35, 0.3), pop))
		"mana":
			# the mana count, a pip for each gem (lit while unspent) and three spell-mana orbs;
			# while a change is animated (mana_t < 1), each pip blends from how it was to how it is now
			var was = mana_from if mana_from.size() == 3 and mana_t < 1.0 else [value, max_value, extra]
			var t = mana_t if mana_from.size() == 3 else 1.0
			var glow = sin(t * PI)
			var cy = size.y / 2
			var shown = int(round(lerp(float(was[0]), float(value), t)))
			var nfs = 26
			var npos = Vector2(15 - font.get_string_size(str(shown), HORIZONTAL_ALIGNMENT_LEFT, -1, nfs).x / 2, cy + font.get_ascent(nfs) * 0.36)
			draw_string_outline(font, npos, str(shown), HORIZONTAL_ALIGNMENT_LEFT, -1, nfs, 5, Color(0, 0, 0, 0.75))
			draw_string(font, npos, str(shown), HORIZONTAL_ALIGNMENT_LEFT, -1, nfs, Color("#bfe2ff") if value > 0 else Color(UITheme.DIM, 0.8))
			for i in range(10):
				var center = Vector2(38 + i * 9.6, cy)
				var slot = lerp(1.0 if i < was[1] else 0.0, 1.0 if i < max_value else 0.0, t)
				var lit = lerp(1.0 if i < was[0] else 0.0, 1.0 if i < value else 0.0, t)
				draw_circle(center, 3.9, Color(Color("#0c1534"), 0.55 + 0.45 * slot))
				if lit > 0.0:
					draw_circle(center, 3.9, Color(Color("#4aa8ff"), lit))
					draw_circle(center + Vector2(-1, -1.2), 1.5, Color(Color("#e6f4ff"), 0.8 * lit))
				if glow > 0.01 and (i < value) != (i < was[0]) and i < max(value, was[0]):
					var gc = Color("#bfe6ff") if i < value else Color("#ffffff")
					draw_circle(center, 4.0 + 4.0 * glow, Color(gc, 0.35 * glow))
				draw_arc(center, 3.9, 0, TAU, 14, Color(0.6, 0.8, 1.0, 0.18 + 0.6 * slot), 1.0, true)
			for i in range(3):
				var center = Vector2(38 + 10 * 9.6 + 6 + i * 12.5, cy)
				var on = lerp(1.0 if i < was[2] else 0.0, 1.0 if i < extra else 0.0, t)
				draw_circle(center, 5.2, Color("#1e1236"))
				if on > 0.0:
					draw_circle(center, 5.2, Color(Color("#b46cff"), on))
					draw_circle(center + Vector2(-1.3, -1.6), 2.0, Color(1, 0.9, 1, 0.6 * on))
				if glow > 0.01 and (i < extra) != (i < was[2]):
					draw_circle(center, 6.0 + 4.0 * glow, Color(0.85, 0.65, 1.0, 0.35 * glow))
				draw_arc(center, 5.2, 0, TAU, 18, Color(0.85, 0.65, 1.0, 0.35 + 0.5 * on), 1.1, true)
		"token":
			# the attack token: a small grey moon, lit gold with a sword across it while this side holds the token
			var c = size / 2
			var r = min(size.x, size.y) / 2 - 3
			var on = value > 0
			if on:
				for i in range(5):
					draw_circle(c, r + 7 - i * 1.5, Color(UITheme.GOLD, 0.05 + i * 0.03))
			var dark = Color("#1b1d2a")
			var lite = Color("#9a96a0") if not on else Color("#c9b183")
			for i in range(8):
				var k = float(i) / 8
				draw_circle(c + Vector2(-r * 0.22, -r * 0.22) * k, r * (1.0 - k * 0.8), dark.lerp(lite, k * 0.8))
			for spot in [Vector2(0.32, 0.18), Vector2(-0.28, 0.35), Vector2(0.05, -0.38)]:
				draw_circle(c + spot * r, r * 0.16, Color(0, 0, 0, 0.18))
			draw_arc(c, r, 0, TAU, 32, UITheme.GOLD if on else Color(UITheme.FAINT, 0.8), 1.5 if on else 1.0, true)
			if on:
				var col = UITheme.GOLD_BRIGHT
				var a = c + Vector2(-r * 0.55, r * 0.55)
				var b = c + Vector2(r * 0.55, -r * 0.55)
				draw_line(a, b, Color(0, 0, 0, 0.6), 4.5, true)
				draw_line(a, b, col, 2.6, true)
				var n = (b - a).normalized()
				var guard = Vector2(-n.y, n.x) * r * 0.3
				var at = a + n * r * 0.32
				draw_line(at - guard, at + guard, col, 2.2, true)
		"float":
			var fs = value if value > 0 else 28
			var base_y = fs * 0.86
			draw_string_outline(font, Vector2(0, base_y), label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 6 + fs / 14, Color.BLACK)
			draw_string(font, Vector2(0, base_y), label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, tint)

# The Nexus style drawn over the planet: a sun's corona, a crystal's facets or an orbiting ring.
func _draw_nexus_shape(c, r):
	match shape:
		"sun":
			for i in range(16):
				var ang = TAU * i / 16.0 + pop * 0.6
				var a = c + Vector2(cos(ang), sin(ang)) * (r + 2)
				var b = c + Vector2(cos(ang), sin(ang)) * (r + (9 if i % 2 == 0 else 5) + 6 * pop)
				draw_line(a, b, Color(tint.lightened(0.3), 0.75), 2.0, true)
		"crystal":
			var pts = PackedVector2Array()
			for i in range(6):
				var ang = -PI / 2 + TAU * i / 6.0
				pts.append(c + Vector2(cos(ang), sin(ang)) * r * 0.86)
			pts.append(pts[0])
			draw_polyline(pts, Color(tint.lightened(0.5), 0.8), 1.6, true)
			for i in range(0, 6, 2):
				draw_line(c, pts[i], Color(1, 1, 1, 0.22), 1.0, true)
			draw_colored_polygon(PackedVector2Array([c, pts[0], pts[1]]), Color(1, 1, 1, 0.10))
		"ring":
			var pts = PackedVector2Array()
			for i in range(49):
				var ang = TAU * i / 48.0
				pts.append(c + Vector2(cos(ang) * (r + 12), sin(ang) * (r * 0.32)).rotated(-0.35))
			draw_polyline(pts, Color(tint.lightened(0.35), 0.75), 2.2, true)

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
