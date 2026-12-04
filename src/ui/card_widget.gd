extends Button
# A drawn card: frame, cost gem, procedural painted art, name plate, keyword tags, rules text and stat badges.
# Everything is drawn in code from card data, so no image assets are needed (custom art can be added later).
# info: name, cost, power, health, kind, type, text, keywords, id, base_power, base_health, base_cost, damaged,
#       countdown, status, subtitle, back (draw the card back instead).
const UITheme = preload("res://src/ui/ui_theme.gd")

const FRAME_COLORS = {"unit": Color("#7f8bc4"), "champion": Color("#e2b85a"), "spell": Color("#5aa0ff"),
	"equipment": Color("#5fd0a8"), "landmark": Color("#e08a4a")}
# Sky palettes for the art: [top, horizon, glow]
const Motifs = preload("res://src/ui/art_motifs.gd")
const ArtFolder = preload("res://src/content/art_folder.gd")
const SKIES = {"unit": [Color("#141a3e"), Color("#5b4a8a"), Color("#d8b8ff")],
	"champion": [Color("#2a1a12"), Color("#b8742c"), Color("#ffe2a0")],
	"spell": [Color("#06143a"), Color("#2d6fb8"), Color("#b8e4ff")],
	"equipment": [Color("#06201e"), Color("#2f8a74"), Color("#c0ffe8")],
	"landmark": [Color("#24100a"), Color("#a8502a"), Color("#ffc890")]}
const ITEM_COLORS = {"common": Color("#9fd8c8"), "rare": Color("#6fb0ff"), "epic": Color("#c88cff"), "legendary": Color("#ffd36a")}
const MARK_COLORS = {"playable": Color(0.40, 0.95, 0.55), "selected": Color("#e2b85a"), "target": Color(0.40, 0.82, 1.0),
	"committed": Color(1.0, 0.55, 0.18)}

var info = {}
var mark = "none"
var compact = false    # board units: no rules text, bigger stats
var dim = false
var name_label
var text_label
var _art_cache = null  # [size, kind, polys...] recomputed when size changes
var stat_pop = 0.0:    # 0..1 swell of the health badge as a hit lands (battle_fx.gd)
	set(v):
		stat_pop = v
		queue_redraw()
var lift_home = null   # hand cards: where the card rests; hovering raises it, straight and in front
var lift_rot = 0.0
var held = false       # being dragged: hover does not move it
var _lift_tween = null

func stop_lift():
	if _lift_tween != null and _lift_tween.is_valid():
		_lift_tween.kill()
	_lift_tween = null

func setup(card_info, card_mark = "none", is_compact = false):
	info = card_info
	mark = card_mark
	compact = is_compact
	text = ""
	flat = true
	focus_mode = Control.FOCUS_NONE
	clip_contents = false
	if info.get("back", false) or info.get("art_only", false):
		resized.connect(queue_redraw)
		return self
	name_label = _label(13 if not compact else 11, Color(0.98, 0.96, 0.90))
	var f = UITheme.display(700, 0)
	if f != null:
		name_label.add_theme_font_override("font", f)
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	name_label.text = info.get("name", "")
	name_label.clip_text = false
	name_label.max_lines_visible = 2
	if name_label.text.length() > 13:
		name_label.add_theme_font_size_override("font_size", 10 if compact else 11)
	text_label = RichTextLabel.new()
	text_label.bbcode_enabled = true
	text_label.scroll_active = false
	text_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text_label.clip_contents = true
	var fs = 11 if not compact else 10
	text_label.add_theme_font_size_override("normal_font_size", fs)
	text_label.add_theme_font_size_override("bold_font_size", fs)
	text_label.add_theme_color_override("default_color", Color(0.88, 0.87, 0.93))
	text_label.add_theme_constant_override("line_separation", -2)
	add_child(text_label)
	var lines = []
	if not info.get("keywords", []).is_empty():
		lines.append("[color=#f3d48a][b]%s[/b][/color]" % _esc("  ".join(PackedStringArray(info["keywords"]))))
	for s in info.get("status", []):
		lines.append("[color=#ffb070]%s[/color]" % _esc(s))
	if not compact and info.get("text", "") != "":
		lines.append(_esc(info["text"]))
	if not compact and not info.get("items", []).is_empty():
		var names = []
		for it in info["items"]:
			names.append(it.get("name", ""))
		lines.append("[color=#8fe0c8]%s[/color]" % _esc("  ".join(PackedStringArray(names))))
	text_label.text = "[center]" + "\n".join(PackedStringArray(lines)) + "[/center]"
	resized.connect(_layout)
	mouse_entered.connect(func(): _hover(true))
	mouse_exited.connect(func(): _hover(false))
	_layout()
	return self

static func _esc(t):
	return str(t).replace("[", "[lb]")

func _label(font_size, color):
	var l = Label.new()
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	l.add_theme_constant_override("outline_size", 3)
	l.add_theme_constant_override("line_spacing", -2)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.clip_text = true
	add_child(l)
	return l

func _art_bottom():
	return size.y * (0.50 if not compact else 0.56)

func _layout():
	var w = size.x
	var h = size.y
	var ab = _art_bottom()
	var name_h = 30 if not compact else 28
	name_label.position = Vector2(6, ab - name_h * 0.45)
	name_label.size = Vector2(w - 12, name_h)
	text_label.position = Vector2(8, ab + name_h * 0.55)
	text_label.size = Vector2(w - 16, max(10, h - ab - name_h * 0.55 - (22 if not compact else 14)))
	pivot_offset = size / 2
	_art_cache = null
	queue_redraw()

func _hover(on):
	if held:
		return
	if lift_home != null:
		# a hand card rises from its bottom edge so the pointer stays on it, straightens and comes to the front
		pivot_offset = Vector2(size.x / 2, size.y)
		stop_lift()
		var lt = create_tween().set_parallel(true)
		_lift_tween = lt
		lt.tween_property(self, "scale", Vector2(1.16, 1.16) if on else Vector2.ONE, 0.11).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		lt.tween_property(self, "position", lift_home + (Vector2(0, -16) if on else Vector2.ZERO), 0.11).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		lt.tween_property(self, "rotation_degrees", 0.0 if on else lift_rot, 0.11)
		z_index = 20 if on else 0
		return
	var t = create_tween()
	t.tween_property(self, "scale", Vector2(1.07, 1.07) if on else Vector2.ONE, 0.09)
	z_index = 5 if on else 0

func _kind():
	return info.get("kind", "unit")

func _draw():
	var rect = Rect2(Vector2.ZERO, size)
	if MARK_COLORS.has(mark):
		var glow = MARK_COLORS[mark]
		for i in range(4):
			draw_style_box(_rounded(Color(glow, 0.10 + 0.08 * i), Color(0, 0, 0, 0), 0, 14), rect.grow(8 - i * 2))
	if info.get("back", false):
		_draw_back(rect)
		return
	if info.get("art_only", false):
		_draw_art(rect)
		draw_style_box(_rounded(Color(0, 0, 0, 0), Color(UITheme.GOLD, 0.5), 1, 10), rect)
		return
	var frame = FRAME_COLORS.get(_kind(), FRAME_COLORS["unit"])
	var champ = _kind() == "champion"
	# Shadow, body and frame
	draw_style_box(_rounded(Color(0, 0, 0, 0.45), Color(0, 0, 0, 0), 0, 12), Rect2(3, 5, size.x, size.y))
	draw_style_box(_rounded(Color("#0a0f26"), Color(0, 0, 0, 0), 0, 10), rect)
	var ab = _art_bottom()
	var art = Rect2(5, 5, size.x - 10, ab - 5)
	_draw_art(art)
	_shape_art(art, frame)
	# Text panel: dark gradient below the art
	var panel = Rect2(5, ab, size.x - 10, size.y - ab - 5)
	for i in range(8):
		var t = float(i) / 8.0
		draw_rect(Rect2(panel.position.x, panel.position.y + panel.size.y * t, panel.size.x, panel.size.y / 8.0 + 1),
			Color("#121a3c").lerp(Color("#070b1e"), t))
	# Name plate
	var plate_h = 22 if not compact else 20
	var plate = Rect2(3, ab - plate_h * 0.5, size.x - 6, plate_h)
	draw_style_box(_rounded(Color(0.02, 0.03, 0.09, 0.92), Color(frame, 0.75), 1, 4), plate)
	draw_line(Vector2(plate.position.x + 10, plate.end.y + 2), Vector2(plate.end.x - 10, plate.end.y + 2), Color(frame, 0.35), 1.0)
	# Frame border (double line for champions)
	draw_style_box(_rounded(Color(0, 0, 0, 0), Color(frame, 0.95), 2 if not champ else 3, 10), rect)
	draw_style_box(_rounded(Color(0, 0, 0, 0), Color(1, 1, 1, 0.10), 1, 8), rect.grow(-4))
	if champ:
		_draw_crest(Vector2(size.x / 2, 6), frame)
	# Cost gem: navy with a gold ring
	if info.has("cost"):
		var c = Vector2(17, 17)
		draw_circle(c, 15, Color(0, 0, 0, 0.5))
		draw_circle(c, 14, Color("#0b1640"))
		draw_circle(c, 11, Color("#14245e"))
		draw_arc(c, 14, 0, TAU, 32, UITheme.GOLD, 2.0, true)
		# Green when the cost was cut in hand, red when it went up.
		var cost_col = Color.WHITE
		if info.has("base_cost") and int(info["cost"]) != int(info["base_cost"]):
			cost_col = Color("#7dff9a") if int(info["cost"]) < int(info["base_cost"]) else Color("#ff8a7a")
		_center_text(str(info["cost"]), c, 16, cost_col, true)
	# Item gems down the left edge, coloured by rarity.
	var gems = info.get("items", [])
	for i in range(gems.size()):
		var gc = Vector2(17, 40 + i * 15)
		var gcol = ITEM_COLORS.get(gems[i].get("rarity", "common"), ITEM_COLORS["common"])
		var pts = PackedVector2Array([gc + Vector2(0, -6), gc + Vector2(5, 0), gc + Vector2(0, 6), gc + Vector2(-5, 0)])
		draw_colored_polygon(pts, Color(0, 0, 0, 0.6))
		var inner = PackedVector2Array([gc + Vector2(0, -5), gc + Vector2(4, 0), gc + Vector2(0, 5), gc + Vector2(-4, 0)])
		draw_colored_polygon(inner, gcol)
		draw_line(gc + Vector2(-2, -1), gc + Vector2(0, -3), Color(1, 1, 1, 0.6), 1.0)
	if int(info.get("countdown", -1)) >= 0:
		var cc = Vector2(size.x - 17, 17)
		draw_circle(cc, 14, Color("#2a1206"))
		draw_arc(cc, 14, 0, TAU, 32, UITheme.GOLD, 2, true)
		for k in range(12):
			var ang = TAU * k / 12.0
			draw_line(cc + Vector2(cos(ang), sin(ang)) * 10, cc + Vector2(cos(ang), sin(ang)) * 12, Color(UITheme.GOLD, 0.6), 1)
		_center_text(str(info["countdown"]), cc, 14, UITheme.GOLD_BRIGHT, true)
	# Stat badges
	var r = 13 if not compact else 14
	if info.has("power"):
		var pc = Vector2(r + 3, size.y - r - 3)
		var buffed_p = int(info["power"]) > int(info.get("base_power", info["power"]))
		_badge(pc, r, Color("#d88a1e"), Color("#5a3006"))
		_center_text(str(info["power"]), pc, 15, Color(0.7, 1.0, 0.7) if buffed_p else Color.WHITE, true)
	if info.has("health"):
		var hc = Vector2(size.x - r - 3, size.y - r - 3)
		var hr = r * (1.0 + 0.45 * stat_pop)
		_badge(hc, hr, Color("#c42a3a").lerp(Color("#ff6a5a"), stat_pop), Color("#4a0a12"))
		var col = Color.WHITE
		if info.get("damaged", false):
			col = Color(1.0, 0.6, 0.6)
		elif int(info["health"]) > int(info.get("base_health", info["health"])):
			col = Color(0.7, 1.0, 0.7)
		_center_text(str(info["health"]), hc, int(15 * (1.0 + 0.5 * stat_pop)), col, true)
	var type_line = _type_line()
	if type_line != "" and not compact:
		_center_text(type_line, Vector2(size.x / 2, size.y - 10), 9, Color(frame.lightened(0.2), 0.9), true)
	if dim:
		draw_style_box(_rounded(Color(0, 0, 0, 0.38), Color(0, 0, 0, 0), 0, 10), rect)

# Each card type gets its own art window: spells a round one, landmarks an arch, equipment a shield;
# units and champions keep the full painting. The corners outside the window are filled with the card body.
func art_shape(art: Rect2) -> PackedVector2Array:
	var k = info.get("type", "unit")
	var cx = art.position.x + art.size.x / 2.0
	var pts = PackedVector2Array()
	if k == "spell":
		var r = min(art.size.x / 2.0 - 6, art.size.y / 2.0 - 2)
		var c = Vector2(cx, art.position.y + art.size.y / 2.0 + 1)
		for i in range(49):
			var a = PI / 2 + TAU * i / 48.0
			pts.append(c + Vector2(cos(a), sin(a)) * r)
	elif k == "landmark":
		var l = art.position.x + 7
		var rr = art.end.x - 7
		var r2 = (rr - l) / 2.0
		var top = art.position.y + 3 + r2
		var bottom = art.end.y
		pts.append(Vector2(cx, bottom))
		pts.append(Vector2(l, bottom))
		for i in range(25):
			var a = PI + PI * i / 24.0
			pts.append(Vector2(cx, top) + Vector2(cos(a), sin(a) * 0.8) * r2)
		pts.append(Vector2(rr, bottom))
	elif k == "equipment":
		var l = art.position.x + 8
		var rr = art.end.x - 8
		var t = art.position.y + 4
		var b = art.end.y
		var h = b - t
		pts.append(Vector2(cx, b))
		pts.append(Vector2(l, t + h * 0.62))
		pts.append(Vector2(l, t + h * 0.16))
		pts.append(Vector2(cx, t))
		pts.append(Vector2(rr, t + h * 0.16))
		pts.append(Vector2(rr, t + h * 0.62))
	return pts

func _shape_art(art: Rect2, frame: Color):
	var pts = art_shape(art)
	if pts.size() < 3:
		return
	var body = Color("#0a0f26").lerp(frame, 0.16)
	var cx = art.position.x + art.size.x / 2.0
	# Split at the top point (the one nearest the top centre) into a left and a right half, each a simple polygon.
	var top_i = 0
	for i in range(pts.size()):
		if pts[i].y < pts[top_i].y - 0.01 or (abs(pts[i].y - pts[top_i].y) <= 0.01 and abs(pts[i].x - cx) < abs(pts[top_i].x - cx)):
			top_i = i
	var left = PackedVector2Array([Vector2(cx, art.position.y), art.position, Vector2(art.position.x, art.end.y), Vector2(cx, art.end.y)])
	for i in range(0, top_i + 1):
		left.append(pts[i])
	var right = PackedVector2Array([Vector2(cx, art.end.y), art.end, Vector2(art.end.x, art.position.y), Vector2(cx, art.position.y)])
	for i in range(top_i, pts.size()):
		right.append(pts[i])
	right.append(pts[0])
	for poly in [left, right]:
		var clean = _dedupe(poly)
		if clean.size() >= 3 and not Geometry2D.triangulate_polygon(clean).is_empty():
			draw_colored_polygon(clean, body)
	var outline = pts.duplicate()
	outline.append(pts[0])
	draw_polyline(outline, Color(frame, 0.9), 2.0, true)
	draw_polyline(outline, Color(1, 1, 1, 0.12), 1.0, true)

static func _dedupe(poly: PackedVector2Array) -> PackedVector2Array:
	var out = PackedVector2Array()
	for p in poly:
		if out.is_empty() or out[out.size() - 1].distance_to(p) > 0.5:
			out.append(p)
	if out.size() > 1 and out[0].distance_to(out[out.size() - 1]) <= 0.5:
		out.remove_at(out.size() - 1)
	return out

func _type_line():
	if info.has("subtitle"):
		return str(info["subtitle"]).to_upper()
	var t = info.get("type", "")
	if t in ["spell", "landmark", "equipment", "power"]:
		return t.to_upper()
	if _kind() == "champion" and not info.has("power"):
		return "CHAMPION"
	return ""

func _badge(c, r, fill, dark):
	draw_circle(c + Vector2(0, 1.5), r + 1, Color(0, 0, 0, 0.55))
	draw_circle(c, r, dark)
	draw_circle(c, r - 2, fill)
	draw_circle(c + Vector2(-r * 0.25, -r * 0.3), r * 0.45, Color(1, 1, 1, 0.14))
	draw_arc(c, r, 0, TAU, 28, Color(1, 0.9, 0.7, 0.55), 1.2, true)

func _draw_crest(at, color):
	var pts = PackedVector2Array([at + Vector2(-14, 0), at + Vector2(-10, -8), at + Vector2(-5, -2), at + Vector2(0, -11),
		at + Vector2(5, -2), at + Vector2(10, -8), at + Vector2(14, 0)])
	var fill = pts.duplicate()
	fill.append(at + Vector2(14, 3))
	fill.append(at + Vector2(-14, 3))
	draw_colored_polygon(fill, Color("#3a2608"))
	pts.append(at + Vector2(14, 3))
	pts.append(at + Vector2(-14, 3))
	pts.append(pts[0])
	draw_polyline(pts, color, 1.5, true)

func _draw_back(rect):
	draw_style_box(_rounded(Color(0, 0, 0, 0.45), Color(0, 0, 0, 0), 0, 10), Rect2(3, 5, size.x, size.y))
	draw_style_box(_rounded(Color("#13236a"), Color("#c9a24a"), 2, 10), rect)
	var inner = rect.grow(-6)
	for i in range(10):
		var t = float(i) / 10.0
		draw_rect(Rect2(inner.position.x, inner.position.y + inner.size.y * t, inner.size.x, inner.size.y / 10.0 + 1),
			Color("#1a2f86").lerp(Color("#0a1440"), t))
	var step = 14.0
	var off = -inner.size.y
	while off < inner.size.x:
		var a = inner.position + Vector2(off, 0)
		var b = a + Vector2(inner.size.y, inner.size.y)
		var a2 = inner.position + Vector2(off + inner.size.y, 0)
		var b2 = a2 + Vector2(-inner.size.y, inner.size.y)
		for seg in [[a, b], [a2, b2]]:
			var p0 = _clip_point(seg[0], seg[1], inner)
			var p1 = _clip_point(seg[1], seg[0], inner)
			if p0 != null and p1 != null:
				draw_line(p0, p1, Color(0.55, 0.65, 1.0, 0.06), 1.0)
		off += step
	draw_style_box(_rounded(Color(0, 0, 0, 0), Color(UITheme.GOLD, 0.35), 1, 6), inner)
	var c = rect.get_center()
	var r = min(rect.size.x, rect.size.y) * 0.18
	draw_circle(c, r * 1.8, Color(0.4, 0.5, 1.0, 0.08))
	draw_arc(c, r, 0, TAU, 40, UITheme.GOLD, 2.0, true)
	draw_arc(c, r * 0.6, 0, TAU, 40, Color(UITheme.GOLD, 0.6), 1.2, true)
	for k in range(4):
		var ang = TAU * k / 4.0 + PI / 4
		draw_line(c + Vector2(cos(ang), sin(ang)) * r * 1.15, c + Vector2(cos(ang), sin(ang)) * r * 1.55, Color(UITheme.GOLD, 0.7), 1.2, true)

# Moves `p` along the segment towards `q` until it is inside `r` (null if the segment misses `r`).
func _clip_point(p, q, r) -> Variant:
	for i in range(33):
		var t = float(i) / 32.0
		var x = p.lerp(q, t)
		if r.has_point(x):
			return x
	return null

# ---------- procedural art ----------
# A small painted scene per card, seeded by its id: sky, a glowing moon, stars, layered ridges and a
# type sigil. Shapes are cached and only rebuilt when the card is resized.
# Pack card images, loaded once per file. Imported textures are used when the project has them; otherwise
# the file is read directly (user packs, or a project without an import cache).
static var _textures = {}

static func texture(path) -> Variant:
	if path == "":
		return null
	if _textures.has(path):
		return _textures[path]
	var tex = null
	if path.begins_with("res://") and ResourceLoader.exists(path):
		tex = load(path)
	if tex == null:
		var img = ArtFolder.load_image(path)
		if img != null:
			tex = ImageTexture.create_from_image(img)
	_textures[path] = tex
	return tex

# Draws an image so it covers `area` (cropped to keep its shape; `focus` 0-1 picks how high the crop sits).
func _draw_cover(tex, area, focus = 0.3):
	var ts = tex.get_size()
	var scale_by = max(area.size.x / ts.x, area.size.y / ts.y)
	var src_size = area.size / scale_by
	var src = Rect2(Vector2((ts.x - src_size.x) * 0.5, (ts.y - src_size.y) * focus), src_size)
	draw_texture_rect_region(tex, area, src)

func _draw_art(art):
	var picture = texture(str(info.get("art_file", "")))
	if picture != null:
		_draw_cover(picture, art)
		for i in range(6):
			var t = float(i) / 6.0
			draw_rect(Rect2(art.position.x, art.end.y - 14 + 14 * t, art.size.x, 14.0 / 6.0 + 1), Color(0.02, 0.03, 0.09, t * 0.8))
		return
	var kind = _kind()
	var sky = SKIES.get(kind, SKIES["unit"])
	var rng = RandomNumberGenerator.new()
	rng.seed = hash(str(info.get("id", info.get("name", ""))).get_slice("@", 0))
	var hue_shift = 0.0 if kind == "champion" else rng.randf_range(-0.04, 0.04)
	var look = info.get("art", {})
	if typeof(look) != TYPE_DICTIONARY:
		look = {}
	if look.has("hue"):
		# A chosen hue (0-359) recolours the whole scene, keeping the type's light and dark balance.
		hue_shift = float(int(look["hue"]) % 360) / 360.0 - sky[1].h
	var top = _shift(sky[0], hue_shift)
	var horizon = _shift(sky[1], hue_shift)
	var glow = _shift(sky[2], hue_shift) if look.has("hue") else sky[2]
	var bands = 14
	for i in range(bands):
		var t = float(i) / bands
		draw_rect(Rect2(art.position.x, art.position.y + art.size.y * t, art.size.x, art.size.y / bands + 1), top.lerp(horizon, pow(t, 1.4)))
	# Stars
	for i in range(int(art.size.x * art.size.y / 900.0)):
		var p = art.position + Vector2(rng.randf() * art.size.x, rng.randf() * art.size.y * 0.55)
		draw_circle(p, rng.randf_range(0.4, 1.1), Color(1, 1, 1, rng.randf_range(0.25, 0.8)))
	# Moon or sun with halo
	var side = rng.randf_range(0.14, 0.30)
	if rng.randf() < 0.5:
		side = 1.0 - side
	var moon = art.position + Vector2(art.size.x * side, art.size.y * rng.randf_range(0.16, 0.32))
	var mr = art.size.x * rng.randf_range(0.08, 0.14)
	for k in range(5):
		_clipped_circle(moon, mr * (2.6 - k * 0.35), Color(glow, 0.05 + k * 0.02), art)
	draw_circle(moon, mr, Color(glow, 0.85))
	draw_circle(moon + Vector2(mr * 0.35, -mr * 0.2), mr * 0.85, Color(glow.lerp(horizon, 0.35), 0.5))
	# Ridges, back to front
	var ridge_cols = [horizon.darkened(0.30).lerp(top, 0.15), horizon.darkened(0.58).lerp(top, 0.35), top.darkened(0.55)]
	for layer in range(3):
		var base_y = art.position.y + art.size.y * (0.56 + layer * 0.14)
		var amp = art.size.y * (0.22 - layer * 0.05)
		var col = ridge_cols[layer]
		var pts = PackedVector2Array()
		pts.append(Vector2(art.position.x, art.end.y))
		var steps = 16 - layer * 4
		var y = base_y - rng.randf() * amp * 0.5
		for s in range(steps + 1):
			var x = art.position.x + art.size.x * s / steps
			y = clamp(y + rng.randf_range(-amp, amp) * 0.75, base_y - amp, base_y + amp * 0.35)
			pts.append(Vector2(x, min(y, art.end.y)))
		pts.append(Vector2(art.end.x, art.end.y))
		draw_colored_polygon(pts, col)
		var rim = PackedVector2Array()
		for q in range(1, pts.size() - 1):
			rim.append(pts[q])
		draw_polyline(rim, Color(glow, 0.12 + 0.05 * (2 - layer)), 1.0, true)
	# Sigil
	var center = art.position + Vector2(art.size.x * 0.5, art.size.y * 0.52)
	var sr = min(art.size.x, art.size.y) * 0.24
	draw_circle(center, sr * 1.15, Color(glow, 0.08))
	if Motifs.has(str(look.get("motif", ""))):
		Motifs.draw(self, str(look["motif"]), center, sr, Color(glow, 0.9))
	else:
		_draw_sigil(kind, center, sr, Color(glow, 0.85))
	# Bottom fade into the name plate
	for i in range(6):
		var t = float(i) / 6.0
		draw_rect(Rect2(art.position.x, art.end.y - 14 + 14 * t, art.size.x, 14.0 / 6.0 + 1), Color(0.02, 0.03, 0.09, t * 0.8))

# A filled circle cut to the art rectangle, so halos never spill over the frame.
func _clipped_circle(c: Vector2, r: float, col: Color, area: Rect2):
	var circle = PackedVector2Array()
	for i in range(32):
		var a = TAU * i / 32.0
		circle.append(c + Vector2(cos(a), sin(a)) * r)
	var box = PackedVector2Array([area.position, Vector2(area.end.x, area.position.y), area.end, Vector2(area.position.x, area.end.y)])
	for poly in Geometry2D.intersect_polygons(circle, box):
		if poly.size() >= 3:
			draw_colored_polygon(poly, col)

func _shift(c, dh):
	return Color.from_hsv(fposmod(c.h + dh, 1.0), c.s, c.v)

func _draw_sigil(kind, c, r, col):
	var lw = 1.6
	match kind:
		"unit":   # shield
			var pts = PackedVector2Array([c + Vector2(-r * 0.7, -r * 0.75), c + Vector2(r * 0.7, -r * 0.75), c + Vector2(r * 0.7, 0),
				c + Vector2(0, r * 0.9), c + Vector2(-r * 0.7, 0), c + Vector2(-r * 0.7, -r * 0.75)])
			draw_colored_polygon(pts, Color(0, 0, 0, 0.25))
			draw_polyline(pts, col, lw, true)
			draw_line(c + Vector2(0, -r * 0.6), c + Vector2(0, r * 0.6), Color(col, 0.6), lw * 0.8, true)
			draw_line(c + Vector2(-r * 0.5, -r * 0.2), c + Vector2(r * 0.5, -r * 0.2), Color(col, 0.6), lw * 0.8, true)
		"champion":   # crown over a star
			var pts = PackedVector2Array([c + Vector2(-r * 0.8, r * 0.3), c + Vector2(-r * 0.8, -r * 0.45), c + Vector2(-r * 0.4, -r * 0.05),
				c + Vector2(0, -r * 0.7), c + Vector2(r * 0.4, -r * 0.05), c + Vector2(r * 0.8, -r * 0.45), c + Vector2(r * 0.8, r * 0.3)])
			pts.append(pts[0])
			draw_colored_polygon(pts, Color(0, 0, 0, 0.25))
			draw_polyline(pts, col, lw, true)
			for x in [-0.8, 0.0, 0.8]:
				draw_circle(c + Vector2(r * x, -r * (0.45 if x != 0.0 else 0.7) - 3), 2.2, col)
			draw_line(c + Vector2(-r * 0.8, r * 0.55), c + Vector2(r * 0.8, r * 0.55), col, lw, true)
		"spell":   # rune circle
			draw_arc(c, r, 0, TAU, 40, col, lw, true)
			draw_arc(c, r * 0.72, 0, TAU, 40, Color(col, 0.6), 1.0, true)
			var tri = PackedVector2Array()
			for k in range(4):
				var ang = -PI / 2 + TAU * k / 3.0
				tri.append(c + Vector2(cos(ang), sin(ang)) * r * 0.72)
			draw_polyline(tri, col, lw, true)
			for k in range(8):
				var ang = TAU * k / 8.0
				draw_line(c + Vector2(cos(ang), sin(ang)) * r * 0.86, c + Vector2(cos(ang), sin(ang)) * r * 1.0, col, 1.0, true)
		"equipment":   # sword
			draw_line(c + Vector2(0, -r), c + Vector2(0, r * 0.45), col, lw * 1.8, true)
			draw_line(c + Vector2(-r * 0.45, r * 0.45), c + Vector2(r * 0.45, r * 0.45), col, lw * 1.4, true)
			draw_line(c + Vector2(0, r * 0.45), c + Vector2(0, r * 0.9), col, lw * 1.6, true)
			draw_circle(c + Vector2(0, r * 0.95), 2.5, col)
		"landmark":   # tower
			var pts = PackedVector2Array([c + Vector2(-r * 0.45, r * 0.8), c + Vector2(-r * 0.35, -r * 0.4), c + Vector2(-r * 0.5, -r * 0.4),
				c + Vector2(-r * 0.5, -r * 0.75), c + Vector2(r * 0.5, -r * 0.75), c + Vector2(r * 0.5, -r * 0.4), c + Vector2(r * 0.35, -r * 0.4),
				c + Vector2(r * 0.45, r * 0.8)])
			pts.append(pts[0])
			draw_colored_polygon(pts, Color(0, 0, 0, 0.25))
			draw_polyline(pts, col, lw, true)
			draw_rect(Rect2(c + Vector2(-r * 0.1, r * 0.35), Vector2(r * 0.2, r * 0.45)), Color(col, 0.7))
		_:   # star (powers, relics)
			var pts = PackedVector2Array()
			for i in range(11):
				var rad = r if i % 2 == 0 else r * 0.42
				var ang = -PI / 2 + TAU * i / 10.0
				pts.append(c + Vector2(cos(ang), sin(ang)) * rad)
			draw_colored_polygon(pts, Color(col, 0.18))
			draw_polyline(pts, col, lw, true)

func _center_text(s, at, font_size, color, display = false):
	var font = UITheme.display(800, 0) if display else null
	if font == null:
		font = get_theme_default_font()
	var dims = font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
	var pos = at + Vector2(-dims.x / 2, font.get_ascent(font_size) - dims.y / 2)
	draw_string_outline(font, pos, s, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 3, Color(0, 0, 0, 0.85))
	draw_string(font, pos, s, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)

static func _rounded(bg, border, width, radius):
	var s = StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(width)
	s.set_corner_radius_all(radius)
	s.anti_aliasing = true
	return s
