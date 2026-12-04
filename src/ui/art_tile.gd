extends Button
# A picture tile for choosing things (adventures, modes): the picture fills the tile, a dark veil rises from the
# bottom, the title sits over it in the display face with a short line or two under it, and small tags (stars,
# region) ride along the top. The rim is thin and pale; hovering or selecting turns it gold. A locked tile is
# dimmed and shows why. Drawn in code over our own pictures.
const UITheme = preload("res://src/ui/ui_theme.gd")
const CardWidget = preload("res://src/ui/card_widget.gd")

var title = ""
var lines = []          # small lines under the title (description, counts)
var art_file = ""       # picture path (ArtFolder); a gradient stands in without one
var tint = Color("#2a3a8c")   # gradient colour when there is no picture
var stars = 0           # filled stars shown at the top left (0 = none)
var star_total = 0
var tag = ""            # short text at the top right (region, NIGHTMARE)
var tag_color = Color("#e2b85a")
var locked_reason = ""  # non-empty: dimmed, with this under a lock
var selected = false
var title_color = Color("#f3d48a")

func setup(t, sub_lines = [], picture = "") -> Button:
	title = str(t)
	lines = sub_lines
	art_file = picture
	text = ""
	flat = true
	focus_mode = Control.FOCUS_NONE
	clip_contents = true
	mouse_entered.connect(queue_redraw)
	mouse_exited.connect(queue_redraw)
	resized.connect(queue_redraw)
	tooltip_text = title if locked_reason == "" else "%s: %s" % [title, locked_reason]
	return self

func _draw():
	var rect = Rect2(Vector2.ZERO, size)
	var hot = is_hovered() and locked_reason == ""
	var radius = 10
	var body = StyleBoxFlat.new()
	body.bg_color = Color("#0a0f26")
	body.set_corner_radius_all(radius)
	draw_style_box(body, rect)
	var tex = CardWidget.card_texture(art_file, size.x, false) if art_file != "" else null
	var art = rect.grow(-2)
	if tex != null:
		var ts = tex.get_size()
		var k = max(art.size.x / ts.x, art.size.y / ts.y)
		var src_size = art.size / k
		draw_texture_rect_region(tex, art, Rect2(Vector2((ts.x - src_size.x) * 0.5, (ts.y - src_size.y) * 0.35), src_size),
			Color(1, 1, 1) if locked_reason == "" else Color(0.45, 0.45, 0.55))
	else:
		draw_polygon(PackedVector2Array([art.position, Vector2(art.end.x, art.position.y), art.end, Vector2(art.position.x, art.end.y)]),
			PackedColorArray([tint.lightened(0.15), tint, Color("#060918"), Color("#060918")]))
	# the veil the words sit on
	var veil_top = art.position.y + art.size.y * 0.38
	var dark = Color(0.02, 0.03, 0.09, 0.92)
	draw_polygon(PackedVector2Array([Vector2(art.position.x, veil_top), Vector2(art.end.x, veil_top), art.end, Vector2(art.position.x, art.end.y)]),
		PackedColorArray([Color(dark, 0.0), Color(dark, 0.0), dark, dark]))
	var font = UITheme.display(700, 2)
	if font == null:
		font = get_theme_default_font()
	var body_font = get_theme_default_font()
	var pad = 14.0
	var y = art.end.y - pad
	var small = UITheme.fs(12)
	# lines bottom-up, then the title above them
	var shown = []
	for l in lines:
		if str(l) != "":
			shown.append(str(l))
	if locked_reason != "":
		shown = ["LOCKED  -  " + locked_reason]
	var room = art.size.x - pad * 2
	for i in range(shown.size() - 1, -1, -1):
		var col = UITheme.DIM if locked_reason == "" else UITheme.FAINT
		if i == 0 and locked_reason == "":
			col = Color(0.86, 0.86, 0.92)
		# the first line (a description) may wrap onto a second line; the rest stay on one
		var text_i = CardWidget._fit_text(body_font, shown[i], room, small, 2 if i == 0 else 1)
		var h = body_font.get_multiline_string_size(text_i, HORIZONTAL_ALIGNMENT_LEFT, room, small).y if i == 0 else body_font.get_height(small)
		var top_y = y - h + body_font.get_ascent(small)
		draw_multiline_string(body_font, Vector2(art.position.x + pad, top_y), text_i, HORIZONTAL_ALIGNMENT_LEFT, room, small, 2, col)
		y -= h + 1
	var tfs = UITheme.fs(20)
	var tw = font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, tfs).x
	while tw > art.size.x - pad * 2 and tfs > 12:
		tfs -= 1
		tw = font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, tfs).x
	y -= 4
	draw_string_outline(font, Vector2(art.position.x + pad, y), title, HORIZONTAL_ALIGNMENT_LEFT, -1, tfs, 4, Color(0, 0, 0, 0.8))
	draw_string(font, Vector2(art.position.x + pad, y), title, HORIZONTAL_ALIGNMENT_LEFT, -1, tfs,
		title_color if locked_reason == "" else Color(title_color, 0.55))
	# top: stars on the left, a tag on the right, a lock in the middle when locked
	if star_total > 0:
		for i in range(star_total):
			var c = art.position + Vector2(18 + i * 18, 18)
			var pts = PackedVector2Array()
			for kk in range(11):
				var rad = 7.5 if kk % 2 == 0 else 3.2
				var ang = -PI / 2 + TAU * kk / 10.0
				pts.append(c + Vector2(cos(ang), sin(ang)) * rad)
			draw_colored_polygon(pts, Color(0, 0, 0, 0.45) if i >= stars else Color("#e2b85a"))
			draw_polyline(pts, Color("#e2b85a") if i < stars else Color(0.8, 0.8, 0.9, 0.6), 1.1, true)
	if tag != "":
		var tf = UITheme.fs(11)
		var w = body_font.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, tf).x + 16
		var chip = Rect2(art.end.x - w - 10, art.position.y + 9, w, 20)
		var cs = StyleBoxFlat.new()
		cs.bg_color = Color(0.02, 0.03, 0.10, 0.85)
		cs.border_color = Color(tag_color, 0.8)
		cs.set_border_width_all(1)
		cs.set_corner_radius_all(10)
		draw_style_box(cs, chip)
		draw_string(body_font, Vector2(chip.position.x + 8, chip.position.y + 14), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, tf, tag_color)
	if locked_reason != "":
		var c = rect.get_center() - Vector2(0, 12)
		draw_circle(c, 18, Color(0, 0, 0, 0.6))
		draw_rect(Rect2(c + Vector2(-8, -2), Vector2(16, 12)), Color(0.75, 0.75, 0.82))
		draw_arc(c + Vector2(0, -3), 5.5, PI, TAU, 12, Color(0.75, 0.75, 0.82), 2.0, true)
	# rim: pale and thin, gold and brighter when hovered or chosen
	var rim = StyleBoxFlat.new()
	rim.bg_color = Color(0, 0, 0, 0)
	rim.set_corner_radius_all(radius)
	rim.set_border_width_all(2 if (hot or selected) else 1)
	rim.border_color = UITheme.GOLD if (hot or selected) else Color(0.75, 0.8, 0.95, 0.35)
	if hot or selected:
		rim.shadow_color = Color(UITheme.GOLD, 0.25)
		rim.shadow_size = 8
	rim.anti_aliasing = true
	draw_style_box(rim, rect)
