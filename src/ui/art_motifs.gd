extends RefCounted
# Emblems that card art can use instead of the type sigil (card field "art": {"motif": ..., "hue": 0-359}).
# Each is plain vector drawing on the given CanvasItem, centred on c with radius r, so packs need no image files.
const Vocab = preload("res://src/content/vocabulary.gd")
const NAMES = Vocab.ART_MOTIFS

static func has(name):
	return NAMES.has(name)

static func draw(ci, name, c, r, col):
	var lw = 1.7
	var shade = Color(0, 0, 0, 0.25)
	match name:
		"crown":
			var pts = PackedVector2Array([c + Vector2(-r * 0.8, r * 0.3), c + Vector2(-r * 0.8, -r * 0.45), c + Vector2(-r * 0.4, -r * 0.05),
				c + Vector2(0, -r * 0.7), c + Vector2(r * 0.4, -r * 0.05), c + Vector2(r * 0.8, -r * 0.45), c + Vector2(r * 0.8, r * 0.3)])
			_closed(ci, pts, shade, col, lw)
			ci.draw_line(c + Vector2(-r * 0.8, r * 0.55), c + Vector2(r * 0.8, r * 0.55), col, lw, true)
		"flame":
			var pts = PackedVector2Array()
			for i in range(25):
				var t = float(i) / 24.0
				var ang = PI / 2 + TAU * t
				var rad = r * (0.55 + 0.35 * pow(abs(sin(ang * 0.5 + PI / 4)), 3.0))
				var p = Vector2(cos(ang) * rad * 0.75, sin(ang) * rad * 0.8)
				p.y -= r * 0.55 * pow(max(0.0, -sin(ang)), 2.0)
				pts.append(c + p + Vector2(0, r * 0.15))
			_closed(ci, pts, Color(col, 0.18), col, lw)
			var inner = PackedVector2Array([c + Vector2(0, r * 0.65), c + Vector2(-r * 0.28, r * 0.25), c + Vector2(0, -r * 0.35), c + Vector2(r * 0.28, r * 0.25), c + Vector2(0, r * 0.65)])
			ci.draw_polyline(inner, Color(col, 0.7), 1.2, true)
		"eye":
			var pts = PackedVector2Array()
			for i in range(33):
				var t = TAU * i / 32.0
				pts.append(c + Vector2(cos(t) * r, sin(t) * r * 0.45 * (1.0 if sin(t) >= 0 else 1.0)))
			_closed(ci, pts, shade, col, lw)
			ci.draw_circle(c, r * 0.32, Color(col, 0.85))
			ci.draw_circle(c, r * 0.14, Color(0, 0, 0, 0.8))
			for k in range(5):
				var ang = -PI * 0.15 - PI * 0.7 * k / 4.0
				ci.draw_line(c + Vector2(cos(ang), sin(ang)) * r * 0.62, c + Vector2(cos(ang), sin(ang)) * r * 0.9, Color(col, 0.6), 1.0, true)
		"skull":
			ci.draw_circle(c + Vector2(0, -r * 0.15), r * 0.62, shade)
			ci.draw_arc(c + Vector2(0, -r * 0.15), r * 0.62, PI * 0.82, PI * 2.18, 28, col, lw, true)
			var jaw = PackedVector2Array([c + Vector2(-r * 0.48, r * 0.22), c + Vector2(-r * 0.36, r * 0.7), c + Vector2(r * 0.36, r * 0.7), c + Vector2(r * 0.48, r * 0.22)])
			ci.draw_polyline(jaw, col, lw, true)
			ci.draw_circle(c + Vector2(-r * 0.24, -r * 0.1), r * 0.15, Color(col, 0.85))
			ci.draw_circle(c + Vector2(r * 0.24, -r * 0.1), r * 0.15, Color(col, 0.85))
			for x in [-0.18, 0.0, 0.18]:
				ci.draw_line(c + Vector2(r * x, r * 0.42), c + Vector2(r * x, r * 0.68), Color(col, 0.7), 1.0, true)
		"gear":
			var pts = PackedVector2Array()
			for i in range(49):
				var ang = TAU * i / 48.0
				var tooth = 1.0 if (i / 3) % 2 == 0 else 0.78
				pts.append(c + Vector2(cos(ang), sin(ang)) * r * 0.9 * tooth)
			_closed(ci, pts, shade, col, lw)
			ci.draw_arc(c, r * 0.32, 0, TAU, 24, col, lw, true)
		"wave":
			for row in range(3):
				var pts = PackedVector2Array()
				for i in range(25):
					var t = float(i) / 24.0
					pts.append(c + Vector2((t - 0.5) * r * 1.9, (row - 1) * r * 0.42 + sin(t * TAU * 1.5 + row) * r * 0.16))
				ci.draw_polyline(pts, Color(col, 1.0 - row * 0.2), lw, true)
			ci.draw_arc(c + Vector2(r * 0.35, -r * 0.55), r * 0.3, PI * 0.5, PI * 1.9, 16, col, lw, true)
		"snowflake":
			for k in range(6):
				var ang = TAU * k / 6.0 - PI / 2
				var d = Vector2(cos(ang), sin(ang))
				ci.draw_line(c, c + d * r, col, lw, true)
				for f in [0.45, 0.72]:
					var b = c + d * r * f
					ci.draw_line(b, b + d.rotated(0.7) * r * 0.22, Color(col, 0.8), 1.2, true)
					ci.draw_line(b, b + d.rotated(-0.7) * r * 0.22, Color(col, 0.8), 1.2, true)
			ci.draw_circle(c, r * 0.12, col)
		"horns":
			ci.draw_circle(c + Vector2(0, r * 0.3), r * 0.36, shade)
			ci.draw_arc(c + Vector2(0, r * 0.3), r * 0.36, 0, TAU, 20, col, lw, true)
			for sgn in [-1.0, 1.0]:
				# Quadratic curve: from the brow, out and up, hooking back in at the tip.
				var a = c + Vector2(sgn * r * 0.28, r * 0.05)
				var ctrl = c + Vector2(sgn * r * 1.15, -r * 0.1)
				var tip = c + Vector2(sgn * r * 0.55, -r * 0.95)
				var pts = PackedVector2Array()
				for i in range(15):
					var t = float(i) / 14.0
					pts.append(a.lerp(ctrl, t).lerp(ctrl.lerp(tip, t), t))
				ci.draw_polyline(pts, col, lw * 2.0 * 0.9, true)
				ci.draw_polyline(pts, Color(col, 0.35), lw * 3.6, true)
			ci.draw_circle(c + Vector2(-r * 0.13, r * 0.26), r * 0.06, col)
			ci.draw_circle(c + Vector2(r * 0.13, r * 0.26), r * 0.06, col)
		"blade":
			var pts = PackedVector2Array([c + Vector2(0, -r), c + Vector2(r * 0.14, -r * 0.75), c + Vector2(r * 0.12, r * 0.35),
				c + Vector2(-r * 0.12, r * 0.35), c + Vector2(-r * 0.14, -r * 0.75)])
			_closed(ci, pts, Color(col, 0.2), col, lw)
			ci.draw_line(c + Vector2(-r * 0.5, r * 0.38), c + Vector2(r * 0.5, r * 0.38), col, lw * 1.4, true)
			ci.draw_line(c + Vector2(0, r * 0.4), c + Vector2(0, r * 0.85), col, lw * 1.6, true)
			ci.draw_line(c + Vector2(-r * 0.9, r * 0.1), c + Vector2(r * 0.9, -r * 0.55), Color(col, 0.35), 1.0, true)
		"spiral":
			var pts = PackedVector2Array()
			for i in range(70):
				var t = float(i) / 69.0
				var ang = t * TAU * 2.6
				pts.append(c + Vector2(cos(ang), sin(ang)) * r * (0.08 + 0.9 * t))
			ci.draw_polyline(pts, col, lw, true)
			ci.draw_circle(c, r * 0.1, col)
		"sun":
			ci.draw_circle(c, r * 0.42, Color(col, 0.25))
			ci.draw_arc(c, r * 0.42, 0, TAU, 28, col, lw, true)
			for k in range(12):
				var ang = TAU * k / 12.0
				var long = 1.0 if k % 2 == 0 else 0.78
				ci.draw_line(c + Vector2(cos(ang), sin(ang)) * r * 0.56, c + Vector2(cos(ang), sin(ang)) * r * long, col, lw, true)
		"helix":
			for strand in [0.0, PI]:
				var pts = PackedVector2Array()
				for i in range(31):
					var t = float(i) / 30.0
					pts.append(c + Vector2(sin(t * TAU * 1.5 + strand) * r * 0.45, (t - 0.5) * r * 1.9))
				ci.draw_polyline(pts, col, lw, true)
			for i in range(1, 9):
				var t = float(i) / 9.0
				var y = (t - 0.5) * r * 1.9
				ci.draw_line(c + Vector2(sin(t * TAU * 1.5) * r * 0.45, y), c + Vector2(sin(t * TAU * 1.5 + PI) * r * 0.45, y), Color(col, 0.45), 1.0, true)
		"maw":
			ci.draw_circle(c, r * 0.85, shade)
			ci.draw_arc(c, r * 0.85, 0, TAU, 32, col, lw, true)
			for k in range(10):
				var ang = TAU * k / 10.0
				var base = c + Vector2(cos(ang), sin(ang)) * r * 0.85
				var tip = c + Vector2(cos(ang + 0.15), sin(ang + 0.15)) * r * 0.45
				ci.draw_line(base, tip, Color(col, 0.85), 1.4, true)
			ci.draw_circle(c, r * 0.18, Color(0, 0, 0, 0.7))
		"banner":
			ci.draw_line(c + Vector2(-r * 0.55, -r * 0.9), c + Vector2(-r * 0.55, r * 0.95), col, lw * 1.3, true)
			var pts = PackedVector2Array([c + Vector2(-r * 0.5, -r * 0.8), c + Vector2(r * 0.7, -r * 0.8), c + Vector2(r * 0.45, -r * 0.3),
				c + Vector2(r * 0.7, r * 0.2), c + Vector2(-r * 0.5, r * 0.2)])
			_closed(ci, pts, Color(col, 0.18), col, lw)
			ci.draw_circle(c + Vector2(0.05 * r, -r * 0.3), r * 0.16, col)
		"anvil":
			# Anvil body with a horn to the left, a hammer raised above.
			var body = PackedVector2Array([c + Vector2(-r * 0.85, -r * 0.05), c + Vector2(r * 0.7, -r * 0.05), c + Vector2(r * 0.55, r * 0.2),
				c + Vector2(r * 0.25, r * 0.25), c + Vector2(r * 0.35, r * 0.7), c + Vector2(-r * 0.35, r * 0.7), c + Vector2(-r * 0.25, r * 0.25),
				c + Vector2(-r * 0.45, r * 0.2)])
			_closed(ci, body, shade, col, lw)
			ci.draw_line(c + Vector2(-r * 0.2, -r * 0.95), c + Vector2(r * 0.45, -r * 0.4), col, lw * 1.4, true)
			var head = PackedVector2Array([c + Vector2(-r * 0.45, -r * 0.75), c + Vector2(-r * 0.05, -r * 1.05), c + Vector2(r * 0.1, -r * 0.85), c + Vector2(-r * 0.3, -r * 0.55)])
			_closed(ci, head, Color(col, 0.5), col, lw)
			for k in range(3):
				var ang = -PI * 0.15 - k * 0.35
				ci.draw_line(c + Vector2(r * 0.6, -r * 0.2) + Vector2(cos(ang), sin(ang)) * r * 0.1, c + Vector2(r * 0.6, -r * 0.2) + Vector2(cos(ang), sin(ang)) * r * 0.32, Color(col, 0.7), 1.0, true)
		"moon":
			# Crescent with three small stars.
			var pts = PackedVector2Array()
			for i in range(25):
				var a = PI * 0.25 + PI * 1.5 * i / 24.0
				pts.append(c + Vector2(cos(a), sin(a)) * r * 0.8)
			# The inner arc runs between the outer arc's two ends, so the outline never crosses itself.
			var inner = c + Vector2(r * 0.35, 0)
			var tip = pts[24] - inner
			var rho = tip.length()
			var a0 = atan2(tip.y, tip.x)   # the end at the top (negative y), then round the left side to the bottom end
			if a0 < 0:
				a0 += TAU
			var a1 = TAU - a0
			for i in range(1, 24):
				var a = a0 - (a0 - a1) * i / 24.0
				pts.append(inner + Vector2(cos(a), sin(a)) * rho)
			_closed(ci, pts, Color(col, 0.22), col, lw)
			for sp in [Vector2(r * 0.55, -r * 0.6), Vector2(r * 0.8, r * 0.1), Vector2(r * 0.45, r * 0.65)]:
				ci.draw_line(c + sp + Vector2(-r * 0.09, 0), c + sp + Vector2(r * 0.09, 0), col, 1.2, true)
				ci.draw_line(c + sp + Vector2(0, -r * 0.09), c + sp + Vector2(0, r * 0.09), col, 1.2, true)
		"mirror":
			# Two overlapping diamonds: a shape and its echo.
			for k in [-1.0, 1.0]:
				var o = c + Vector2(k * r * 0.25, 0)
				var pts = PackedVector2Array([o + Vector2(0, -r * 0.8), o + Vector2(r * 0.5, 0), o + Vector2(0, r * 0.8), o + Vector2(-r * 0.5, 0)])
				_closed(ci, pts, Color(col, 0.12 if k < 0 else 0.25), Color(col, 0.6 if k < 0 else 1.0), lw)
			ci.draw_circle(c, r * 0.1, col)
		"lantern":
			ci.draw_arc(c + Vector2(0, -r * 0.62), r * 0.22, PI, TAU, 12, col, lw, true)
			var frame = PackedVector2Array([c + Vector2(-r * 0.4, -r * 0.45), c + Vector2(r * 0.4, -r * 0.45), c + Vector2(r * 0.5, r * 0.55), c + Vector2(-r * 0.5, r * 0.55)])
			_closed(ci, frame, shade, col, lw)
			ci.draw_line(c + Vector2(-r * 0.55, r * 0.62), c + Vector2(r * 0.55, r * 0.62), col, lw * 1.3, true)
			ci.draw_circle(c + Vector2(0, r * 0.1), r * 0.24, Color(col, 0.35))
			var fl = PackedVector2Array([c + Vector2(0, -r * 0.2), c + Vector2(r * 0.12, r * 0.12), c + Vector2(0, r * 0.3), c + Vector2(-r * 0.12, r * 0.12)])
			_closed(ci, fl, Color(col, 0.9), col, 1.0)
		"claw":
			# Three curved talon marks.
			for k in range(3):
				var x = (k - 1) * r * 0.42
				var pts = PackedVector2Array()
				for i in range(13):
					var t = float(i) / 12.0
					pts.append(c + Vector2(x + sin(t * PI * 0.6) * r * 0.25, -r * 0.85 + t * r * 1.7))
				ci.draw_polyline(pts, col, lw * (2.2 - abs(k - 1) * 0.5), true)
				ci.draw_polyline(pts, Color(col, 0.3), lw * 4.0, true)

static func _closed(ci, pts, fill, col, lw):
	# A shape that cannot be filled (it crosses itself) keeps just its outline instead of logging an engine error.
	if not Geometry2D.triangulate_polygon(pts).is_empty():
		ci.draw_colored_polygon(pts, fill)
	var line = pts.duplicate()
	line.append(pts[0])
	ci.draw_polyline(line, col, lw, true)
