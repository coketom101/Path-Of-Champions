extends Control
# A wide painted banner behind a screen's hero area (the champion page): the picture covers the right part of the
# rect and fades into the dark panel towards the left, so text on the left stays readable. Draws nothing without art.
const CardWidget = preload("res://src/ui/card_widget.gd")

var art_file = ""
var tint = Color(0.035, 0.05, 0.13)   # the colour the picture fades into
var cover = 0.62                      # share of the width the picture covers, from the right
var focus = 0.22                      # 0 = keep the top of the picture, 1 = the bottom

func setup(picture) -> Control:
	art_file = str(picture)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	queue_redraw()
	return self

func _draw():
	var tex = CardWidget.card_texture(art_file, 704, false) if art_file != "" else null
	if tex == null:
		return
	var area = Rect2(Vector2(size.x * (1.0 - cover), 0), Vector2(size.x * cover, size.y))
	var ts = tex.get_size()
	var k = max(area.size.x / ts.x, area.size.y / ts.y)
	var src = area.size / k
	draw_texture_rect_region(tex, area, Rect2(Vector2((ts.x - src.x) * 0.5, (ts.y - src.y) * focus), src), Color(1, 1, 1, 0.42))
	# fade from the panel colour on the left to clear on the right, and darken the bottom edge a little
	var l = area.position.x
	var w = area.size.x * 0.8
	draw_polygon(PackedVector2Array([Vector2(l, 0), Vector2(l + w, 0), Vector2(l + w, size.y), Vector2(l, size.y)]),
		PackedColorArray([tint, Color(tint, 0.0), Color(tint, 0.0), tint]))
	draw_polygon(PackedVector2Array([Vector2(l, size.y * 0.7), Vector2(size.x, size.y * 0.7), Vector2(size.x, size.y), Vector2(l, size.y)]),
		PackedColorArray([Color(tint, 0.0), Color(tint, 0.0), Color(tint, 0.8), Color(tint, 0.8)]))
