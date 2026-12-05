extends Control
# A Champion Mark's icon (Marks tab): the champion's own painting cut into a round seal with a gold rim and a ring of
# small notches, drawn in code over our own art. `lit` false dims it (mark not bought or slot still closed).
const CardWidget = preload("res://src/ui/card_widget.gd")
const UITheme = preload("res://src/ui/ui_theme.gd")

var art_file = ""
var lit = true
var tint = Color("#2a3a8c")   # fill when there is no picture

func setup(picture, is_lit = true, size_px = 92) -> Control:
	art_file = str(picture)
	lit = is_lit
	custom_minimum_size = Vector2(size_px, size_px)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)
	return self

func _ring(c, r, n = 48) -> PackedVector2Array:
	var pts = PackedVector2Array()
	for i in range(n):
		var a = TAU * i / n
		pts.append(c + Vector2(cos(a), sin(a)) * r)
	return pts

func _draw():
	var c = size * 0.5
	var r = min(size.x, size.y) * 0.5 - 2
	var gold = UITheme.GOLD if lit else Color(0.45, 0.42, 0.36)
	draw_colored_polygon(_ring(c, r + 1), Color("#0a0f26"))
	var inner = r - 6
	var tex = CardWidget.card_texture(art_file, 256, false) if art_file != "" else null
	var face = _ring(c, inner)
	var shade = Color(1, 1, 1) if lit else Color(0.4, 0.4, 0.5)
	if tex != null:
		# a close square from the upper middle of the painting (where faces usually are)
		var ts = tex.get_size()
		var side = min(ts.x, ts.y) * 0.62
		var origin = Vector2((ts.x - side) * 0.5, ts.y * 0.1)
		var uvs = PackedVector2Array()
		for p in face:
			var local = (p - c) / (inner * 2.0) + Vector2(0.5, 0.5)
			uvs.append((origin + local * side) / ts)
		draw_colored_polygon(face, shade, uvs, tex)
	else:
		draw_colored_polygon(face, tint.darkened(0.2 if lit else 0.6))
	# a soft dark edge inside the rim so the picture sinks into the seal
	draw_arc(c, inner - 2, 0, TAU, 48, Color(0, 0, 0, 0.45), 4, true)
	draw_arc(c, inner + 1, 0, TAU, 48, gold.darkened(0.25), 2, true)
	draw_arc(c, r - 1, 0, TAU, 48, gold, 2.5, true)
	# notches around the rim, like a wax seal
	for i in range(12):
		var a = TAU * i / 12.0 - PI * 0.5
		var d = Vector2(cos(a), sin(a))
		draw_line(c + d * (inner + 2), c + d * (r - 2), gold.darkened(0.1), 1.5, true)
	# a small diamond at the top marks it as a mark rather than a portrait
	var top = c + Vector2(0, -r)
	draw_colored_polygon(PackedVector2Array([top + Vector2(0, -5), top + Vector2(5, 0), top + Vector2(0, 5), top + Vector2(-5, 0)]), gold)
