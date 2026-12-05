extends Button
# A drawn card in the game's own full-art style. The picture (or the painted procedural scene) fills the
# card; the name sits on a banner across the lower part with Power and Health set into its ends, and the
# rules text is laid over a dark veil below it. Each card type has its own frame:
#   units      steel frame, full art
#   champions  gold double frame, crest and corner flourishes, full art
#   spells     the picture sits in a pointed arch whose keystone and frame show the speed (colour and glyph)
#   landmarks  the picture sits behind a battlement skyline
#   equipment  the picture sits in a shield
# Compact cards keep the art, the name banner, keywords and big stats, without rules text.
# Board tiles (compact cards with info.tile: units and landmarks on the battle board) come in two shapes. In a back
# row a unit is a small card: its picture, its name, Power and Health on the edge that faces the centre line
# (info.stats_edge "top" or "bottom") and a few keyword icons on the other edge. In the battle lane it becomes the
# wide full-art card (info.full_art): the picture cropped wide around its subject (art_focus), the name and a short
# rules text, bigger stats, every keyword, status and item icon, and a champion's level. Both show each keyword's
# own look (keyword_fx.gd) on and around the picture.
# info: name, cost, power, health, kind, type, text, keywords, id, base_power, base_health, base_cost, damaged,
#       countdown, status, subtitle, speed, items, art, art_file, back (draw the card back instead), art_only,
#       tile, full_art, stats_edge, keyword_ids, fx_status, level (board tiles).
const UITheme = preload("res://src/ui/ui_theme.gd")
const CardText = preload("res://src/ui/card_text.gd")

const FRAME_COLORS = {"unit": Color("#9aa6d8"), "champion": Color("#e2b85a"), "spell": Color("#5aa0ff"),
	"equipment": Color("#5fd0a8"), "landmark": Color("#e08a4a")}
# Spell frames by speed. Each speed also has its own keystone glyph, so colour is never the only cue.
const SPEED_COLORS = {"burst": Color("#ffb54a"), "fast": Color("#b88cff"), "slow": Color("#5c9bff"), "focus": Color("#3fd6c4")}
# Sky palettes for the art: [top, horizon, glow]
const Motifs = preload("res://src/ui/art_motifs.gd")
const ArtFolder = preload("res://src/content/art_folder.gd")
const KeywordFx = preload("res://src/ui/keyword_fx.gd")
const SKIES = {"unit": [Color("#141a3e"), Color("#5b4a8a"), Color("#d8b8ff")],
	"champion": [Color("#2a1a12"), Color("#b8742c"), Color("#ffe2a0")],
	"spell": [Color("#06143a"), Color("#2d6fb8"), Color("#b8e4ff")],
	"equipment": [Color("#06201e"), Color("#2f8a74"), Color("#c0ffe8")],
	"landmark": [Color("#24100a"), Color("#a8502a"), Color("#ffc890")]}
const ITEM_COLORS = {"common": Color("#9fd8c8"), "rare": Color("#6fb0ff"), "epic": Color("#c88cff"), "legendary": Color("#ffd36a")}
const MARK_COLORS = {"playable": Color(0.40, 0.95, 0.55), "selected": Color("#e2b85a"), "target": Color(0.40, 0.82, 1.0),
	"committed": Color(1.0, 0.55, 0.18)}
const VEIL = Color(0.02, 0.03, 0.09)

# The card back you wear (Cosmetics card_back look: body, glow, frame colours, sigil, lattice); main.apply_cosmetics
# sets it. Empty = the classic Starlit Sigil.
static var back_style = {}
static var lane_text = false    # the wide lane card also shows a short rules text (settings "lane_text")
static var keyword_names = []   # every loaded keyword's name, for highlighting rules text (main.reload_content)

var info = {}
var back_override = null   # a card back look for this card only (Cosmetics screen swatches)
var mark = "none"
var compact = false    # board units: no rules text, bigger stats
var tile = false       # a board tile: picture, stats and keyword looks only (see the top of this file)
var wide = false       # a board tile in the battle lane: the wide full-art card (info.full_art)
var fx_styles = []     # the keyword looks this tile shows (KeywordFx.styles_for)
var fx_time = 0.0      # seconds the keyword looks have been moving
var _fx_seed = 0
var _fx_wait = 0.0
var dim = false
var text_label
var name_label         # hidden: holds the shown name for code that reads it (the name is drawn in _draw)
var panel_top = 0.0    # where the name banner's centre sits; the art shows above it
var _name_size = 12
var _name_lines = []   # the name split over two lines when one line would be too small to read
var _art_cache = null  # [size, kind, polys...] recomputed when size changes
var _shown_key = ""    # the picture this card last drew ("tier|path") and its texture: the card keeps it even
var _shown_tex = null  # after the shared cache lets it go, so it never re-asks for a picture it already shows
var stat_pop = 0.0:    # 0..1 swell of the health badge as a hit lands (battle_fx.gd)
	set(v):
		stat_pop = v
		queue_redraw()
var lift_home = null   # hand cards: where the card rests; hovering raises it, straight and in front
var lift_by = 16.0      # hand cards: how far hovering raises it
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
	tile = compact and info.get("tile", false)
	wide = tile and info.get("full_art", false)
	text = ""
	flat = true
	focus_mode = Control.FOCUS_NONE
	clip_contents = false
	if info.get("back", false) or info.get("art_only", false):
		resized.connect(queue_redraw)
		return self
	name_label = Label.new()
	name_label.visible = false
	name_label.text = str(info.get("name", ""))
	add_child(name_label)
	text_label = RichTextLabel.new()
	text_label.bbcode_enabled = true
	text_label.scroll_active = false
	text_label.fit_content = false
	text_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text_label.clip_contents = true
	text_label.add_theme_color_override("default_color", Color(0.93, 0.92, 0.96))
	text_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	text_label.add_theme_constant_override("outline_size", 3)
	text_label.add_theme_constant_override("line_separation", -1)
	add_child(text_label)
	text_label.text = body_bbcode()
	resized.connect(_layout)
	if not is_inside_tree():
		# Text can only be measured once the card is in the tree.
		ready.connect(_layout, CONNECT_ONE_SHOT)
	mouse_entered.connect(func(): _hover(true))
	mouse_exited.connect(func(): _hover(false))
	_layout()
	_update_fx()
	return self

# The keyword looks follow the card's keywords and statuses; moving looks redraw the tile about 30 times a second.
func _update_fx():
	fx_styles = KeywordFx.styles_for(info.get("keyword_ids", []), info.get("fx_status", [])) if tile else []
	_fx_seed = hash(str(info.get("uid", info.get("id", ""))))
	set_process(KeywordFx.animated(fx_styles))

# Godot turns processing on when the card enters the tree (because of _process below), which made every card
# (backs, hand cards, still tiles) redraw 30 times a second for nothing: only moving keyword looks need it.
func _ready():
	set_process(KeywordFx.animated(fx_styles))

func _process(delta):
	fx_time += delta
	_fx_wait -= delta
	if _fx_wait <= 0.0:
		_fx_wait = 1.0 / 30.0
		queue_redraw()

# Shows another face of the card (a champion's level-up flip): name, text, art and stats from `face`.
func show_face(face):
	info = face
	if name_label != null:
		name_label.text = str(info.get("name", ""))
	if text_label != null:
		text_label.text = body_bbcode()
		_layout()
	_update_fx()
	queue_redraw()

# The keyword line, status lines, rules text and item names as BBCode (tests read it).
func body_bbcode() -> String:
	var pal = palette()
	var p = CardText.PALETTES[pal]
	var lines = []
	if not info.get("keywords", []).is_empty():
		var kws = []
		for k in info["keywords"]:
			kws.append(_esc(k))
		lines.append("[color=%s][b]%s[/b][/color]" % [p["keyword"], "  ◆  ".join(PackedStringArray(kws))])
	for s in info.get("status", []):
		lines.append("[color=%s]%s[/color]" % [p["loss"], _esc(s)])
	if not compact and info.get("text", "") != "":
		var names = keyword_names if not keyword_names.is_empty() else info.get("keywords", [])
		lines.append(CardText.rich(str(info["text"]), names, pal))
	if not compact and not info.get("items", []).is_empty():
		var names = []
		for it in info["items"]:
			names.append(_esc(it.get("name", "")))
		lines.append("[color=#8fe0c8]%s[/color]" % "  ".join(PackedStringArray(names)))
	return "[center]" + "\n".join(PackedStringArray(lines)) + "[/center]"

static func palette():
	if UITheme.colour_mode in ["blue_yellow", "high_contrast"]:
		return UITheme.colour_mode
	return "colour_safe" if UITheme.colour_safe else "standard"

static func _esc(t):
	return str(t).replace("[", "[lb]")

# Scale of everything drawn on the card, relative to a 150-pixel-wide card.
func k() -> float:
	if tile:
		return tile_scale()
	return clamp(size.x / 150.0, 0.55, 2.0)

func _kind():
	return info.get("kind", "unit")

func _type():
	return str(info.get("type", "unit"))

func speed() -> String:
	if info.has("speed"):
		return str(info["speed"]).to_lower()
	var sub = str(info.get("subtitle", "")).to_lower()
	for s in SPEED_COLORS:
		if sub.begins_with(s):
			return s
	return "slow"

func frame_color() -> Color:
	if _type() == "spell":
		return SPEED_COLORS.get(speed(), FRAME_COLORS["spell"])
	return FRAME_COLORS.get(_kind(), FRAME_COLORS["unit"])

func _banner_h():
	return 20.0 * k()

func _layout():
	if text_label == null:
		return
	var w = size.x
	var h = size.y
	var s = k()
	var scale_t = UITheme.text_scale
	var bh = _banner_h()
	var margin = 9.0 * s
	text_label.position = Vector2(margin, 0)
	text_label.visible = not tile
	if tile:
		panel_top = tile_frame().get_center().y
		pivot_offset = size / 2
		queue_redraw()
		return
	if compact:
		# Keywords and status sit just above the banner, which sits low so the art stays big.
		panel_top = h - 17.0 * s
		var fs = int(round(9.5 * s * scale_t))
		_set_font(fs)
		text_label.size = Vector2(w - margin * 2, 200)
		var th = min(text_label.get_content_height(), h * 0.4)
		text_label.size = Vector2(w - margin * 2, th + 2)
		text_label.position = Vector2(margin, panel_top - bh * 0.5 - th - 2.0 * s)
	else:
		var fs = int(round(11.5 * s * scale_t))
		var min_fs = int(round(8.0 * s))
		var bottom = h - (14.0 if _type_line() != "" else 7.0) * s
		var top_limit = h * 0.44 + bh * 0.5 + 3.0 * s
		var tw = w - margin * 2
		var th = 0.0
		while true:
			_set_font(fs)
			text_label.size = Vector2(tw, 400)
			th = text_label.get_content_height()
			if bottom - th >= top_limit or fs <= min_fs:
				break
			fs -= 1
		var body_top = max(top_limit, bottom - th)
		# Spells, landmarks and equipment keep a taller text body so the frame reads as their own.
		var lowest = h * (0.62 if _type() in ["spell", "equipment", "landmark"] else 0.70)
		body_top = min(body_top, lowest + bh * 0.5 + 3.0 * s)
		panel_top = body_top - bh * 0.5 - 3.0 * s
		text_label.position = Vector2(margin, body_top)
		text_label.size = Vector2(tw, max(8.0, bottom - body_top + 2))
	_name_size = _fit_name(w - 2 * (2.1 * _badge_r() + 2.5 * s) if info.has("power") else w - 30.0 * s)
	pivot_offset = size / 2
	_art_cache = null
	queue_redraw()

func _set_font(fs):
	text_label.add_theme_font_size_override("normal_font_size", fs)
	text_label.add_theme_font_size_override("bold_font_size", fs)

func _badge_r():
	return (10.5 if not compact else 13.0) * k()

# The largest name size (down to a floor) that fits the banner on one line. A long name that would go
# below the floor is split over two lines instead (_name_lines).
func _fit_name(room) -> int:
	var font = _name_font()
	var name = str(info.get("name", ""))
	var fs = int(round((13.0 if not compact else 11.5) * k() * min(UITheme.text_scale, 1.15)))
	var floor_fs = int(round(9.5 * k()))
	_name_lines = []
	while fs > floor_fs and font.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > room:
		fs -= 1
	if font.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x <= room or not " " in name:
		return fs
	# Split at the space nearest the middle.
	var best = -1
	for i in range(name.length()):
		if name[i] == " " and (best == -1 or abs(i - name.length() / 2) < abs(best - name.length() / 2)):
			best = i
	_name_lines = [name.substr(0, best).strip_edges(), name.substr(best + 1).strip_edges()]
	fs = int(_banner_h() * 0.46)
	var two_floor = int(round(7.0 * k()))
	while fs > two_floor and max(font.get_string_size(_name_lines[0], HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x,
			font.get_string_size(_name_lines[1], HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x) > room:
		fs -= 1
	return fs

func _name_font():
	var font = UITheme.display(700, -1)
	return font if font != null else get_theme_default_font()

func _hover(on):
	if held:
		return
	var motion = not UITheme.reduced_motion
	if lift_home != null:
		# a hand card rises from its bottom edge so the pointer stays on it, straightens and comes to the front
		pivot_offset = Vector2(size.x / 2, size.y)
		stop_lift()
		z_index = 20 if on else 0
		if not motion:
			position = lift_home + (Vector2(0, -lift_by) if on else Vector2.ZERO)
			rotation_degrees = 0.0 if on else lift_rot
			scale = Vector2(1.16, 1.16) if on else Vector2.ONE
			return
		var lt = create_tween().set_parallel(true)
		_lift_tween = lt
		lt.tween_property(self, "scale", Vector2(1.16, 1.16) if on else Vector2.ONE, 0.11).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		lt.tween_property(self, "position", lift_home + (Vector2(0, -lift_by) if on else Vector2.ZERO), 0.11).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		lt.tween_property(self, "rotation_degrees", 0.0 if on else lift_rot, 0.11)
		return
	z_index = 5 if on else 0
	if not motion:
		scale = Vector2(1.07, 1.07) if on else Vector2.ONE
		return
	var t = create_tween()
	t.tween_property(self, "scale", Vector2(1.07, 1.07) if on else Vector2.ONE, 0.09)

func _draw():
	var rect = Rect2(Vector2.ZERO, size)
	var s = k()
	var radius = 10.0 * s
	if tile and not info.get("back", false):
		_draw_tile()
		return
	if MARK_COLORS.has(mark):
		var glow = UITheme.mark_color(mark)
		for i in range(4):
			draw_style_box(_rounded(Color(glow, 0.10 + 0.08 * i), Color(0, 0, 0, 0), 0, radius + 4), rect.grow(8 - i * 2))
	if info.get("back", false):
		_draw_back(rect)
		return
	if info.get("art_only", false):
		_draw_art(rect)
		draw_style_box(_rounded(Color(0, 0, 0, 0), Color(UITheme.GOLD, 0.5), 1, 10), rect)
		return
	var frame = frame_color()
	var champ = _kind() == "champion"
	var t = _type()
	# Shadow and body
	draw_style_box(_rounded(Color(0, 0, 0, 0.45), Color(0, 0, 0, 0), 0, radius + 2), Rect2(3, 5, size.x, size.y))
	draw_style_box(_rounded(Color("#0a0f26"), Color(0, 0, 0, 0), 0, radius), rect)
	# The picture fills the card inside the frame.
	var art = rect.grow(-3.0 * s)
	_draw_art(art)
	var windowed = t in ["spell", "equipment", "landmark"] and not champ
	var bh = _banner_h()
	if windowed:
		# The art shows through the type's window; the rest of the card is the type's own body.
		var win = Rect2(art.position, Vector2(art.size.x, panel_top - art.position.y + bh * 0.2))
		_shape_art(win, frame)
		var body = Color("#0a0f26").lerp(frame, 0.13)
		draw_rect(Rect2(art.position.x, win.end.y, art.size.x, art.end.y - win.end.y), Color(body, 0.97))
		_body_pattern(Rect2(art.position.x, win.end.y, art.size.x, art.end.y - win.end.y), frame)
	else:
		# A veil rises from the bottom so the text reads over any picture.
		var veil_top = panel_top - 34.0 * s
		var steps = 10
		for i in range(steps):
			var f = float(i) / steps
			var y0 = veil_top + (panel_top - veil_top) * f
			draw_rect(Rect2(art.position.x, y0, art.size.x, (panel_top - veil_top) / steps + 1), Color(VEIL, 0.88 * f))
		draw_rect(Rect2(art.position.x, panel_top, art.size.x, art.end.y - panel_top), Color(VEIL, 0.9))
	# Frame: steel for units, gold double line for champions, the type colour otherwise.
	draw_style_box(_rounded(Color(0, 0, 0, 0), Color(frame, 0.95), int(round((2.0 if not champ else 3.0) * s)), radius), rect)
	draw_style_box(_rounded(Color(0, 0, 0, 0), Color(1, 1, 1, 0.10), 1, max(2, radius - 3)), rect.grow(-4.0 * s))
	if champ:
		draw_style_box(_rounded(Color(0, 0, 0, 0), Color(frame, 0.55), 1, max(2, radius - 4)), rect.grow(-5.5 * s))
		_flourishes(rect.grow(-6.0 * s), frame)
		_draw_crest(Vector2(size.x / 2, 6.0 * s), frame)
	if t == "spell" and not champ:
		_keystone(Vector2(size.x / 2, 9.0 * s), frame)
	# Icons for keywords, items and stat changes, with their counts, just above the name banner.
	if not compact:
		_draw_icon_strip(Vector2(size.x / 2, panel_top - _banner_h() * 0.5 - 11.0 * s), s * 0.95, 6)
	# Name banner with Power and Health set into its ends.
	_banner(panel_top, frame, champ)
	var name_col = Color(0.99, 0.96, 0.88)
	if _name_lines.is_empty():
		_center_text(str(info.get("name", "")), Vector2(size.x / 2, panel_top), _name_size, name_col, true, _name_font())
	else:
		var gap = _name_size * 0.52
		_center_text(_name_lines[0], Vector2(size.x / 2, panel_top - gap), _name_size, name_col, true, _name_font())
		_center_text(_name_lines[1], Vector2(size.x / 2, panel_top + gap), _name_size, name_col, true, _name_font())
	# Cost gem
	if info.has("cost"):
		var c = Vector2(17, 17) * s
		var cost_col = Color.WHITE
		if info.has("base_cost") and int(info["cost"]) != int(info["base_cost"]):
			cost_col = UITheme.good() if int(info["cost"]) < int(info["base_cost"]) else UITheme.bad()
		_cost_gem(c, 13.0 * s)
		_center_text(str(info["cost"]), c, int(round(16 * s)), cost_col, true)
	# Item gems down the left edge, coloured by rarity.
	var gems = info.get("items", [])
	for i in range(gems.size()):
		var gc = Vector2(17, 40 + i * 15) * s
		var gcol = ITEM_COLORS.get(gems[i].get("rarity", "common"), ITEM_COLORS["common"])
		var g = 6.0 * s
		draw_colored_polygon(PackedVector2Array([gc + Vector2(0, -g), gc + Vector2(g * 0.83, 0), gc + Vector2(0, g), gc + Vector2(-g * 0.83, 0)]), Color(0, 0, 0, 0.6))
		g = 5.0 * s
		draw_colored_polygon(PackedVector2Array([gc + Vector2(0, -g), gc + Vector2(g * 0.8, 0), gc + Vector2(0, g), gc + Vector2(-g * 0.8, 0)]), gcol)
	if int(info.get("countdown", -1)) >= 0:
		var cc = Vector2(size.x - 17.0 * s, 17.0 * s)
		var cr = 13.0 * s
		draw_circle(cc, cr + 1, Color(0, 0, 0, 0.5))
		draw_circle(cc, cr, Color("#2a1206"))
		draw_arc(cc, cr, 0, TAU, 32, UITheme.GOLD, 2, true)
		for q in range(12):
			var ang = TAU * q / 12.0
			draw_line(cc + Vector2(cos(ang), sin(ang)) * cr * 0.72, cc + Vector2(cos(ang), sin(ang)) * cr * 0.88, Color(UITheme.GOLD, 0.6), 1)
		_center_text(str(info["countdown"]), cc, int(round(14 * s)), UITheme.GOLD_BRIGHT, true)
	# Stats
	var r = _badge_r()
	if info.has("power"):
		var pc = Vector2(r + 1.5 * s, panel_top)
		var buffed_p = int(info["power"]) > int(info.get("base_power", info["power"]))
		_power_badge(pc, r)
		_center_text(str(info["power"]), pc, int(round(15 * s * (1.1 if compact else 1.0))), UITheme.good() if buffed_p else Color.WHITE, true)
	if info.has("health"):
		var hc = Vector2(size.x - r - 1.5 * s, panel_top)
		var hr = r * (1.0 + 0.45 * stat_pop)
		_health_badge(hc, hr)
		var col = Color.WHITE
		if info.get("damaged", false):
			col = UITheme.bad().lightened(0.3)
		elif int(info["health"]) > int(info.get("base_health", info["health"])):
			col = UITheme.good()
		_center_text(str(info["health"]), hc, int(round(15 * s * (1.1 if compact else 1.0) * (1.0 + 0.5 * stat_pop))), col, true)
	var type_line = _type_line()
	if type_line != "" and not compact:
		_center_text(type_line, Vector2(size.x / 2, size.y - 8.0 * s), int(round(8.5 * s)), Color(frame.lightened(0.25), 0.95), true)
	if dim:
		draw_style_box(_rounded(Color(0, 0, 0, 0.38), Color(0, 0, 0, 0), 0, radius), rect)

# ---------- board tiles ----------
func stats_top() -> bool:
	return str(info.get("stats_edge", "bottom")) == "top"

# Scale of everything drawn on a tile: a small card follows its width, the wide lane card its height (it keeps
# its height and only gets narrower when many units fight at once).
func tile_scale() -> float:
	if wide:
		return clamp(min(size.y / 124.0, size.x / 104.0), 0.55, 2.0)
	return clamp(size.x / 112.0, 0.55, 2.0)

# Radius of a tile's stat badges; the framed picture leaves room for them above and below.
func tile_badge_r() -> float:
	if wide:
		return clamp(min(size.y * 0.115, size.x * 0.14), 8.0, 18.0)
	return clamp(size.x * 0.12, 8.0, 16.0)

# The framed picture of a board tile: the whole width, inset at top and bottom by most of a badge. The wide card
# gives the picture more of its height: the icons on its far edge need less room than the badges.
func tile_frame() -> Rect2:
	var r = tile_badge_r()
	if wide:
		var stats = r * 0.8
		var icons = r * 0.62
		return Rect2(0, stats if stats_top() else icons, size.x, max(8.0, size.y - stats - icons))
	var e = r * 0.9
	return Rect2(0, e, size.x, max(8.0, size.y - 2.0 * e))

func _draw_tile():
	var frame_r = tile_frame()
	var s = tile_scale()
	var radius = clamp(min(size.x, size.y * 1.2) * 0.08, 5.0, 14.0)
	var frame = frame_color()
	var champ = _kind() == "champion"
	var t = fx_time if KeywordFx.level == "full" else 0.0
	KeywordFx.draw(self, frame_r, fx_styles, "under", t, _fx_seed)
	if MARK_COLORS.has(mark):
		var glow = UITheme.mark_color(mark)
		for i in range(4):
			draw_style_box(_rounded(Color(glow, 0.12 + 0.09 * i), Color(0, 0, 0, 0), 0, radius + 4), frame_r.grow(8 - i * 2))
	draw_style_box(_rounded(Color(0, 0, 0, 0.5), Color(0, 0, 0, 0), 0, radius + 2), Rect2(frame_r.position + Vector2(2, 4), frame_r.size))
	draw_style_box(_rounded(Color("#0a0f26"), Color(0, 0, 0, 0), 0, radius), frame_r)
	var art = frame_r.grow(-3.0 * s)
	_draw_tile_art(art)
	KeywordFx.draw(self, art, fx_styles, "over", t, _fx_seed)
	_tile_words(art, s)
	# Frame: bright steel for units, a gold double rim for champions, the type colour for landmarks.
	var rim = Color("#c9d2ee") if _kind() == "unit" else frame
	draw_style_box(_rounded(Color(0, 0, 0, 0), Color("#1a2040"), int(round(4.0 * s)), radius), frame_r)
	draw_style_box(_rounded(Color(0, 0, 0, 0), Color(rim, 0.95), int(round((2.0 if not champ else 2.5) * s)), radius), frame_r)
	draw_style_box(_rounded(Color(0, 0, 0, 0), Color(1, 1, 1, 0.16), 1, max(2, radius - 3)), frame_r.grow(-3.0 * s))
	if champ:
		draw_style_box(_rounded(Color(0, 0, 0, 0), Color(frame, 0.6), 1, max(2, radius - 4)), frame_r.grow(-4.5 * s))
	if wide:
		_lane_trim(frame_r, s, rim, champ)
	KeywordFx.draw(self, frame_r, fx_styles, "frame", t, _fx_seed)
	var top = stats_top()
	var stat_y = frame_r.position.y if top else frame_r.end.y
	var icon_y = frame_r.end.y if top else frame_r.position.y
	var r = tile_badge_r()
	if champ:
		# a champion's crest sits between its stats, with a gold pip under it for each level it has gained
		var crest = Vector2(frame_r.get_center().x, stat_y + 4.0 * s)
		_draw_crest(crest, frame)
		_draw_level_pips(crest + Vector2(0, (11.0 if top else -17.0) * s), s)
	_draw_icon_strip(Vector2(frame_r.get_center().x, icon_y), s, tile_icon_room(s), size.x - 6.0 * s)
	# Power and Health sit on the corners of the edge that faces the centre line.
	if info.has("power"):
		var pc = Vector2(r + 1.0, stat_y)
		var buffed_p = int(info["power"]) > int(info.get("base_power", info["power"]))
		_power_badge(pc, r)
		_center_text(str(info["power"]), pc, int(round(r * 1.25)), UITheme.good() if buffed_p else Color.WHITE, true)
	if info.has("health"):
		var hc = Vector2(size.x - r - 1.0, stat_y)
		var hr = r * (1.0 + 0.45 * stat_pop)
		_health_badge(hc, hr)
		var col = Color.WHITE
		if info.get("damaged", false):
			col = UITheme.bad().lightened(0.3)
		elif int(info["health"]) > int(info.get("base_health", info["health"])):
			col = UITheme.good()
		_center_text(str(info["health"]), hc, int(round(r * 1.25 * (1.0 + 0.5 * stat_pop))), col, true)
	if int(info.get("countdown", -1)) >= 0:
		var cc = Vector2(frame_r.get_center().x, stat_y)
		var cr = r * 0.95
		draw_circle(cc, cr + 1, Color(0, 0, 0, 0.5))
		draw_circle(cc, cr, Color("#2a1206"))
		draw_arc(cc, cr, 0, TAU, 32, UITheme.GOLD, 2, true)
		_center_text(str(info["countdown"]), cc, int(round(r * 1.1)), UITheme.GOLD_BRIGHT, true)
	KeywordFx.draw(self, frame_r, fx_styles, "top", t, _fx_seed)
	if dim:
		draw_style_box(_rounded(Color(0, 0, 0, 0.38), Color(0, 0, 0, 0), 0, radius), frame_r)

# How many icons a tile's strip may hold: a small card three (then +n), the wide lane card every one that fits.
func tile_icon_room(s: float) -> int:
	if not wide:
		return 3 if size.x >= 84.0 else 2
	return max(3, int((size.x - 14.0 * s) / (ICON_SIZE_MIN * s + 2.5 * s)))

# The wide lane card's own trim: a bracket in each corner of the picture and a short rule in the middle of each
# side, in the rim's colour; a champion gets the gold flourishes of its full card instead.
func _lane_trim(frame_r: Rect2, s: float, rim: Color, champ: bool):
	var inner = frame_r.grow(-6.5 * s)
	if inner.size.x < 60.0 or inner.size.y < 40.0:
		return
	if champ:
		_flourishes(frame_r.grow(-3.5 * s), UITheme.GOLD_BRIGHT)
	else:
		var arm = 9.0 * s
		var col = Color(rim, 0.55)
		for corner in [[inner.position, Vector2(1, 1)], [Vector2(inner.end.x, inner.position.y), Vector2(-1, 1)],
				[Vector2(inner.position.x, inner.end.y), Vector2(1, -1)], [inner.end, Vector2(-1, -1)]]:
			var p = corner[0]
			var d = corner[1]
			draw_polyline(PackedVector2Array([p + Vector2(0, d.y * arm), p, p + Vector2(d.x * arm, 0)]), col, 1.2, true)
	var mid = frame_r.get_center().y
	for x in [frame_r.position.x + 1.0, frame_r.end.x - 1.0]:
		var g = 3.2 * s
		var c = Vector2(x, mid)
		draw_colored_polygon(PackedVector2Array([c + Vector2(0, -g * 1.6), c + Vector2(g, 0), c + Vector2(0, g * 1.6), c + Vector2(-g, 0)]), Color("#1a2040"))
		draw_colored_polygon(PackedVector2Array([c + Vector2(0, -g * 1.1), c + Vector2(g * 0.6, 0), c + Vector2(0, g * 1.1), c + Vector2(-g * 0.6, 0)]), Color(rim, 0.95))

# A champion that has levelled up shows one gold pip per level gained (info.level 2 or 3).
func _draw_level_pips(at: Vector2, s: float):
	var n = clamp(int(info.get("level", 1)) - 1, 0, 4)
	if n <= 0:
		return
	var g = (3.6 if wide else 3.0) * s
	var step = g * 2.6
	for i in range(n):
		var c = at + Vector2((i - (n - 1) / 2.0) * step, 0)
		draw_colored_polygon(PackedVector2Array([c + Vector2(0, -g - 1.2), c + Vector2(g + 1.2, 0), c + Vector2(0, g + 1.2), c + Vector2(-g - 1.2, 0)]), Color(0.12, 0.07, 0.01, 0.95))
		draw_colored_polygon(PackedVector2Array([c + Vector2(0, -g), c + Vector2(g, 0), c + Vector2(0, g), c + Vector2(-g, 0)]), UITheme.GOLD_BRIGHT)
		draw_colored_polygon(PackedVector2Array([c + Vector2(0, -g), c + Vector2(g, 0), c]), Color(1, 1, 1, 0.35))

# The words over a veil at the bottom of the picture: the name on one line and, on the wide lane card, the rules
# text in up to two lines (cut with "…"; the full card shows on hover). They keep clear of the badges or icons on
# that edge. A small card in a back row shows the name only.
var _words_cache = {}

func tile_text_lines() -> int:
	return 2 if wide and lane_text and size.x >= 150.0 else 0

func _tile_words(art: Rect2, s: float):
	var top = stats_top()
	var edge = 0.0
	if top and not icon_entries().is_empty():
		edge = ((ICON_SIZE_WIDE * 0.5 + 0.5) if wide else 10.5) * s
	if not top and (info.has("power") or int(info.get("countdown", -1)) >= 0):
		edge = tile_badge_r() * 1.1 - 2.0 * s   # above the badges, so the words get the full width
		if wide and _kind() == "champion" and int(info.get("level", 1)) > 1:
			edge += 5.0 * s   # and above the level pips over the crest
	var side = (9.0 if wide else 5.0) * s
	var width = art.size.x - 2.0 * side
	if width < 30:
		return
	var lines = tile_text_lines()
	var name_fs = int(round((11.5 if wide else 10.0) * s * min(UITheme.text_scale, 1.15)))
	var text_fs = int(round(9.0 * s * UITheme.text_scale))
	var body_font = get_theme_default_font()
	# a long name first gets a little smaller, and is only cut ("…") below that
	var name_floor = max(7, int(round(name_fs * 0.78)))
	var whole = str(info.get("name", ""))
	while name_fs > name_floor and _name_font().get_string_size(whole, HORIZONTAL_ALIGNMENT_LEFT, -1, name_fs).x > width:
		name_fs -= 1
	var key = "%s|%s|%d|%d|%d|%d" % [info.get("name", ""), info.get("text", ""), int(width), name_fs, text_fs, lines]
	if not _words_cache.has(key):
		_words_cache = {key: [_fit_text(_name_font(), str(info.get("name", "")), width, name_fs, 1),
			_fit_text(body_font, str(info.get("text", "")), width, text_fs, lines) if lines > 0 else ""]}
	var words = _words_cache[key]
	var text_h = 0.0
	if words[1] != "":
		text_h = body_font.get_multiline_string_size(words[1], HORIZONTAL_ALIGNMENT_CENTER, width, text_fs).y
	var name_h = _name_font().get_height(name_fs)
	var bottom = art.end.y - edge - 1.0 * s
	var top_y = bottom - text_h - name_h - (2.0 * s if text_h > 0.0 else 0.0)
	# a veil rising from the bottom so the words read over any picture
	# (lighter on the wide card, where the picture is the point and the words carry their own outline)
	var veil_top = max(art.position.y, top_y - (20.0 if wide else 12.0) * s)
	var mid = veil_top + (top_y - veil_top) * (1.0 if wide else 0.9)
	var x0 = art.position.x
	var x1 = art.end.x
	var clear = Color(VEIL, 0.0)
	var dark = Color(VEIL, 0.66 if wide else 0.84)
	draw_polygon(PackedVector2Array([Vector2(x0, veil_top), Vector2(x1, veil_top), Vector2(x1, mid), Vector2(x0, mid)]),
		PackedColorArray([clear, clear, dark, dark]))
	draw_rect(Rect2(x0, mid, art.size.x, art.end.y - mid), dark)
	var name_font = _name_font()
	var asc = name_font.get_ascent(name_fs)
	var name_col = Color(1.0, 0.9, 0.62) if _kind() == "champion" else Color(0.99, 0.96, 0.88)
	draw_string_outline(name_font, Vector2(art.position.x + side, top_y + asc), words[0], HORIZONTAL_ALIGNMENT_CENTER, width, name_fs, 3, Color(0, 0, 0, 0.9))
	draw_string(name_font, Vector2(art.position.x + side, top_y + asc), words[0], HORIZONTAL_ALIGNMENT_CENTER, width, name_fs, name_col)
	if words[1] != "":
		var ty = top_y + name_h + 1.0 * s + body_font.get_ascent(text_fs)
		draw_multiline_string_outline(body_font, Vector2(art.position.x + side, ty), words[1], HORIZONTAL_ALIGNMENT_CENTER, width, text_fs, 2, 2, Color(0, 0, 0, 0.9))
		draw_multiline_string(body_font, Vector2(art.position.x + side, ty), words[1], HORIZONTAL_ALIGNMENT_CENTER, width, text_fs, 2, Color(0.9, 0.9, 0.95))

# The text cut to fit max_lines lines of `width` at font size fs, ending in "…" when cut.
static func _fit_text(font: Font, text: String, width: float, fs: int, max_lines: int) -> String:
	text = text.strip_edges()
	if text == "" or font == null:
		return text
	var limit = font.get_height(fs) * max_lines + 1.0
	if max_lines == 1:
		if font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x <= width:
			return text
	elif font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, width, fs).y <= limit:
		return text
	var words = text.split(" ")
	while words.size() > 1:
		words.remove_at(words.size() - 1)
		var cut = " ".join(words).rstrip(",.;:") + "…"
		if max_lines == 1:
			if font.get_string_size(cut, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x <= width:
				return cut
		elif font.get_multiline_string_size(cut, HORIZONTAL_ALIGNMENT_LEFT, width, fs).y <= limit:
			return cut
	var word = words[0] if words.size() > 0 else ""
	if max_lines == 1:
		while word.length() > 1 and font.get_string_size(word + "\u2026", HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > width:
			word = word.substr(0, word.length() - 1)
		if word != words[0]:
			return word.rstrip(",.;:-") + "\u2026"
	return word

# The picture, cropped to the tile around the part of it that holds the most to see (art_focus): the face and
# upper body of most card art.
func _draw_tile_art(art):
	pending_art = false
	var path = str(info.get("art_file", ""))
	var picture = _picture()
	if picture != null:
		_draw_cover(picture, art, art_focus(path, picture, art.size.x / max(1.0, art.size.y)))
		for i in range(5):
			var f = float(i) / 5.0
			draw_rect(Rect2(art.position.x, art.end.y - 10 + 10 * f, art.size.x, 10.0 / 5.0 + 1), Color(0.02, 0.03, 0.09, f * 0.5))
		return
	_draw_art(art)

# ---------- picture focus ----------
# Card pictures are portrait; a tile shows a landscape cut of one. Where to cut is worked out from the picture
# itself, once per picture: a tiny copy is scored row by row for how much there is to see (detail, colour that
# differs from the picture's edges, weighted to the middle), and the cut is the band with the most in it, with a
# pull towards the top, where heads usually are. Works the same for pack pictures and your own art.
const FOCUS_W = 32            # pictures are judged on a copy this wide
const FOCUS_DEFAULT = 0.1     # no picture to judge: heads sit high in most card art
const FOCUS_PULL = 0.8        # how strongly the cut is pulled towards FOCUS_DEFAULT
const FOCUS_KEEP = 700        # tiny copies and row scores kept at most
static var _focus_thumbs = {}   # path -> tiny Image, kept from decoding until its rows are needed
static var _focus_rows = {}     # path -> PackedFloat32Array, one score per row of the tiny copy
static var _focus = {}          # "path|rows in the cut" -> focus

# A copy of the picture FOCUS_W wide, RGB, or null. Only fast image calls: this runs while pictures are decoded.
static func focus_thumb(img) -> Variant:
	if img == null or img.is_empty():
		return null
	var t = img.duplicate()
	if t.is_compressed() and t.decompress() != OK:
		return null
	if t.has_mipmaps():
		t.clear_mipmaps()
	while t.get_width() >= FOCUS_W * 4 and t.get_height() >= 8:
		t.shrink_x2()
	t.resize(FOCUS_W, max(4, int(round(float(FOCUS_W) * t.get_height() / t.get_width()))), Image.INTERPOLATE_BILINEAR)
	t.convert(Image.FORMAT_RGB8)
	return t

static func _note_art(path, img):
	if _focus_rows.has(path) or _focus_thumbs.has(path):
		return
	var t = focus_thumb(img)
	if t == null:
		return
	if _focus_thumbs.size() >= FOCUS_KEEP:
		_focus_thumbs.erase(_focus_thumbs.keys()[0])
	_focus_thumbs[path] = t

# One score per row of a focus_thumb: how much there is to see in that row.
static func focus_rows(t) -> PackedFloat32Array:
	var w = t.get_width()
	var h = t.get_height()
	var d = t.get_data()
	var bg = [0.0, 0.0, 0.0]
	for y in range(h):
		for x in [0, 1, w - 2, w - 1]:
			var i = (y * w + x) * 3
			bg[0] += d[i]
			bg[1] += d[i + 1]
			bg[2] += d[i + 2]
	for c in range(3):
		bg[c] /= float(h * 4)
	var weight = PackedFloat32Array()
	for x in range(w):
		var u = ((x + 0.5) / w * 2.0 - 1.0) / 0.55
		weight.append(exp(-u * u))
	var above = PackedFloat32Array()
	above.resize(w)
	var rows = PackedFloat32Array()
	rows.resize(h)
	for y in range(h):
		var sum = 0.0
		var left = 0.0
		var i = y * w * 3
		for x in range(w):
			var r = d[i]
			var g = d[i + 1]
			var b = d[i + 2]
			i += 3
			var grey = (r + g + b) / 3.0
			var detail = (abs(grey - left) if x > 0 else 0.0) + (abs(grey - above[x]) if y > 0 else 0.0)
			above[x] = grey
			left = grey
			var away = abs(r - bg[0]) + abs(g - bg[1]) + abs(b - bg[2])
			sum += (detail * 2.0 + away * 0.6 + (max(r, max(g, b)) - min(r, min(g, b))) * 0.3) * weight[x]
		rows[y] = sum / 255.0
	return rows

# Where a cut showing `share` (0-1) of the picture's height sits best: 0 = at the top, 1 = at the bottom.
static func focus_from_rows(rows: PackedFloat32Array, share: float) -> float:
	var h = rows.size()
	var win = int(round(h * share))
	if h < 2 or win < 1:
		return FOCUS_DEFAULT
	if win >= h:
		return 0.5
	var total = 0.0
	for y in range(win):
		total += rows[y]
	var best = 0
	var best_score = -1.0
	for y in range(h - win + 1):
		if y > 0:
			total += rows[y + win - 1] - rows[y - 1]
		var f = y / float(h - win)
		var score = total * (1.0 - FOCUS_PULL * abs(f - FOCUS_DEFAULT))
		if score > best_score:
			best_score = score
			best = y
	return best / float(h - win)

# The focus (for _draw_cover) of the picture at `path` shown in an area `aspect` times as wide as it is high.
static func art_focus(path, tex, aspect: float) -> float:
	if tex == null or path == "" or aspect <= 0.0:
		return FOCUS_DEFAULT
	var ts = tex.get_size()
	var share = (ts.x / aspect) / max(1.0, ts.y)
	if share >= 1.0:
		return 0.5   # the area is taller than the picture: nothing to choose
	var key = "%s|%d" % [path, int(round(share * 100.0))]
	if _focus.has(key):
		return _focus[key]
	if not _focus_rows.has(path):
		var t = _focus_thumbs.get(path)
		if t == null:
			t = focus_thumb(tex.get_image())   # a picture that was used as imported: judge it now, once
		_focus_thumbs.erase(path)
		if _focus_rows.size() >= FOCUS_KEEP:
			_focus_rows.erase(_focus_rows.keys()[0])
		_focus_rows[path] = focus_rows(t) if t != null else PackedFloat32Array()
	var f = focus_from_rows(_focus_rows[path], share)
	if _focus.size() >= FOCUS_KEEP * 2:
		_focus.clear()
	_focus[key] = f
	return f

# ---------- icon strip ----------
# The card's keywords, statuses, items and stat changes as icons, each with a count when it stacks: a stacking
# keyword's stacks (Sunder 3), how many copies of one item the card holds (x2), and the size of a buff or debuff
# (+2|+1). Statuses (info.fx_status on board tiles: frostbite, stun, silence) come after the keywords.
# [{"kind": "keyword"|"status"|"item"|"buff", "id", "name", "count", "rarity", "text"}] in that order (tested).
const ICON_SIZE = 15.0        # an icon on a small tile or a full card, times the card's scale
const ICON_SIZE_WIDE = 17.0   # on the wide lane card
const ICON_SIZE_MIN = 11.5    # the smallest the lane card makes them to fit every icon in
const STATUS_NAMES = {"frostbite": "Frostbitten", "stun": "Stunned", "silence": "Silenced"}

func icon_entries() -> Array:
	var out = []
	var ids = info.get("keyword_ids", [])
	var names = info.get("keywords", [])
	for i in range(ids.size()):
		var label = str(names[i]) if i < names.size() else str(ids[i])
		var parts = label.split(" ")
		var count = int(parts[-1]) if parts.size() > 1 and parts[-1].is_valid_int() else 1
		out.append({"kind": "keyword", "id": str(ids[i]), "name": label, "count": count})
	for st in info.get("fx_status", []):
		if STATUS_NAMES.has(str(st)):
			out.append({"kind": "status", "id": str(st), "name": STATUS_NAMES[str(st)], "count": 1})
	var items = {}
	var order = []
	for it in info.get("items", []):
		var key = str(it.get("id", it.get("name", "")))
		if not items.has(key):
			items[key] = {"kind": "item", "id": key, "name": str(it.get("name", key)), "count": 0, "rarity": it.get("rarity", "common")}
			order.append(key)
		items[key]["count"] += 1
	for key in order:
		out.append(items[key])
	if info.has("power") and info.has("base_power") and info.has("health") and info.has("base_health"):
		var dp = int(info["power"]) - int(info["base_power"])
		# damage is not a debuff: health is compared with what it would be undamaged (info.damage on board tiles)
		var dh = int(info["health"]) + int(info.get("damage", 0)) - int(info["base_health"])
		if dp != 0 or dh != 0:
			out.append({"kind": "buff", "id": "buff", "name": "buff", "count": 1, "up": dp >= 0 and dh >= 0, "down": dp <= 0 and dh <= 0,
				"text": "%s%d|%s%d" % ["+" if dp >= 0 else "", dp, "+" if dh >= 0 else "", dh]})
	return out

# How many of `n` icons the strip shows when it may hold max_icons and be max_w wide (0 = any width) beside a
# buff chip buff_w wide; the rest become "+n".
func icons_shown(n: int, max_icons: int, max_w: float, buff_w: float, icon: float, gap: float, s: float) -> int:
	var shown = min(n, max_icons)
	if max_w > 0.0:
		while shown > 1 and shown * icon + (shown - 1) * gap + 8.0 * s + (12.0 * s if n > shown else 0.0) + buff_w > max_w:
			shown -= 1
	return shown

# Draws the strip centred at `at`: a dark capsule holding up to max_icons icons (then +n), at most max_w wide.
func _draw_icon_strip(at: Vector2, s: float, max_icons: int, max_w: float = 0.0):
	var entries = icon_entries()
	if entries.is_empty():
		return
	var buff = null
	if entries[-1]["kind"] == "buff":
		buff = entries.pop_back()
	var icon = (ICON_SIZE_WIDE if wide else ICON_SIZE) * s
	var gap = 2.5 * s
	var fs = int(round(9.0 * s))
	var buff_w = 0.0
	if buff != null:
		buff_w = UITheme.display(700, 0).get_string_size(buff["text"], HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 14.0 * s if UITheme.display(700, 0) != null else 30.0 * s
	if wide and max_w > 0.0 and entries.size() > 1:
		# the lane card shows every icon: with many of them they get smaller (down to ICON_SIZE_MIN) before any is left out
		var fit = (max_w - buff_w - 8.0 * s - (entries.size() - 1) * gap) / entries.size()
		icon = clamp(fit, min(icon, ICON_SIZE_MIN * s), icon)
	var shown = icons_shown(entries.size(), max_icons, max_w, buff_w, icon, gap, s)
	var more = entries.size() - shown
	var w = shown * icon + max(0, shown - 1) * gap + 8.0 * s + (12.0 * s if more > 0 else 0.0) + buff_w
	if shown == 0:
		w = buff_w + 4.0 * s
	var h = icon + 6.0 * s
	var box = Rect2(at - Vector2(w / 2, h / 2), Vector2(w, h))
	draw_style_box(_rounded(Color(0.02, 0.03, 0.10, 0.92), Color(UITheme.GOLD, 0.55), 1, int(h / 2)), box)
	for i in range(shown):
		var e = entries[i]
		var c = Vector2(box.position.x + 4.0 * s + icon / 2 + i * (icon + gap), at.y)
		if e["kind"] == "status":
			_draw_status_icon(e["id"], c, icon * 0.5)
			continue
		var path = ArtFolder.keyword_icon(e["id"]) if e["kind"] == "keyword" else ArtFolder.find("items", e["id"])
		var tex = texture(path)
		if e["kind"] == "item":
			# items sit in a ring of their rarity's colour
			draw_circle(c, icon * 0.55, ITEM_COLORS.get(e.get("rarity", "common"), ITEM_COLORS["common"]))
		if tex != null:
			if e["kind"] == "item":
				draw_circle(c, icon * 0.45, Color(0.02, 0.03, 0.10))
				draw_texture_rect(tex, Rect2(c - Vector2(icon, icon) * 0.42, Vector2(icon, icon) * 0.84), false)
			else:
				draw_texture_rect(tex, Rect2(c - Vector2(icon, icon) / 2, Vector2(icon, icon)), false)
		else:
			var g = icon * 0.4
			draw_colored_polygon(PackedVector2Array([c + Vector2(0, -g), c + Vector2(g, 0), c + Vector2(0, g), c + Vector2(-g, 0)]),
				ITEM_COLORS.get(e.get("rarity", ""), Color(UITheme.GOLD, 0.9)))
		if int(e["count"]) > 1:
			var label = str(e["count"]) if e["kind"] == "keyword" else "x%d" % int(e["count"])
			var nc = c + Vector2(icon * 0.45, icon * 0.36)
			var nr = (6.0 if label.length() <= 1 else 8.0) * s
			draw_style_box(_rounded(Color(0.02, 0.03, 0.10, 0.97), Color(UITheme.GOLD_BRIGHT, 0.9), 1, int(nr)), Rect2(nc - Vector2(nr, 6.0 * s), Vector2(nr * 2, 12.0 * s)))
			_center_text(label, nc, int(round(10.0 * s)), UITheme.GOLD_BRIGHT, true)
	var x = box.position.x + 4.0 * s + shown * (icon + gap)
	if more > 0:
		_center_text("+%d" % more, Vector2(x + 4.0 * s, at.y), int(round(10.0 * s)), UITheme.GOLD_BRIGHT, true)
		x += 12.0 * s
	if buff != null:
		# green and pointing up for a buff, red and pointing down for a debuff, gold with no arrow when mixed
		var col = UITheme.good() if buff["up"] else (UITheme.bad().lightened(0.2) if buff["down"] else UITheme.GOLD_BRIGHT)
		var ac = Vector2(x + 4.0 * s, at.y)
		if buff["up"] or buff["down"]:
			var d = 3.5 * s * (1 if buff["up"] else -1)
			draw_colored_polygon(PackedVector2Array([ac + Vector2(-3.5 * s, d), ac + Vector2(0, -d), ac + Vector2(3.5 * s, d)]), col)
		_center_text(buff["text"], Vector2(x + 5.0 * s + buff_w / 2, at.y), fs, col, true)

# A status as an icon, drawn here (statuses are not keywords and have no picture): a snowflake for Frostbite,
# a star in a ring for Stun, a struck-out speech mark for Silence. r is the icon's radius.
func _draw_status_icon(id: String, c: Vector2, r: float):
	var lw = max(1.2, r * 0.2)
	match id:
		"frostbite":
			draw_circle(c, r, Color("#123a5c"))
			draw_arc(c, r, 0, TAU, 24, Color("#9fe0ff"), 1.0, true)
			for i in range(3):
				var d = Vector2.from_angle(PI / 2 + i * PI / 3) * r * 0.72
				draw_line(c - d, c + d, Color("#e6f8ff"), lw, true)
				for e in [-1.0, 1.0]:
					var tip = c + d * e * 0.62
					var side = d.orthogonal().normalized() * r * 0.22
					draw_line(tip, tip + d.normalized() * e * r * 0.2 + side, Color("#e6f8ff"), lw * 0.7, true)
					draw_line(tip, tip + d.normalized() * e * r * 0.2 - side, Color("#e6f8ff"), lw * 0.7, true)
		"stun":
			draw_circle(c, r, Color("#4a3606"))
			draw_arc(c, r, 0, TAU, 24, Color("#ffd86a"), 1.0, true)
			var star = PackedVector2Array()
			for i in range(10):
				star.append(c + Vector2.from_angle(-PI / 2 + i * TAU / 10.0) * r * (0.72 if i % 2 == 0 else 0.3))
			draw_colored_polygon(star, Color("#fff0b0"))
		"silence":
			draw_circle(c, r, Color("#2c2f3d"))
			draw_arc(c, r, 0, TAU, 24, Color("#c3c8d8"), 1.0, true)
			draw_style_box(_rounded(Color("#dfe3ee"), Color(0, 0, 0, 0), 0, int(r * 0.25)), Rect2(c + Vector2(-r * 0.55, -r * 0.42), Vector2(r * 1.1, r * 0.7)))
			draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.3, r * 0.2), c + Vector2(-r * 0.38, r * 0.62), c + Vector2(0.0, r * 0.2)]), Color("#dfe3ee"))
			draw_line(c + Vector2(-r * 0.62, r * 0.62), c + Vector2(r * 0.62, -r * 0.62), Color("#ff5a5a"), lw * 1.1, true)

# The name banner: a ribbon with pointed ends across the card at height y.
func _banner(y, frame, champ):
	var s = k()
	var bh = _banner_h()
	var l = 4.0 * s
	var r = size.x - 4.0 * s
	var e = bh * 0.5
	var pts = PackedVector2Array([Vector2(l, y), Vector2(l + e, y - bh / 2), Vector2(r - e, y - bh / 2), Vector2(r, y),
		Vector2(r - e, y + bh / 2), Vector2(l + e, y + bh / 2)])
	var fill = Color(0.03, 0.04, 0.11, 0.96) if not champ else Color(0.10, 0.07, 0.03, 0.96)
	draw_colored_polygon(pts, fill)
	# A lighter band along the top edge gives the ribbon some depth.
	draw_colored_polygon(PackedVector2Array([Vector2(l + e, y - bh / 2), Vector2(r - e, y - bh / 2), Vector2(r - e * 0.6, y - bh * 0.2), Vector2(l + e * 0.6, y - bh * 0.2)]), Color(frame, 0.10))
	var outline = pts.duplicate()
	outline.append(pts[0])
	draw_polyline(outline, Color(frame, 0.85), max(1.0, 1.2 * s), true)
	if champ:
		for x in [l + e * 1.6, r - e * 1.6]:
			draw_circle(Vector2(x, y - bh / 2), 1.6 * s, frame)
			draw_circle(Vector2(x, y + bh / 2), 1.6 * s, frame)

# Power: a cut diamond in amber.
func _power_badge(c, r):
	var pts = PackedVector2Array([c + Vector2(0, -r * 1.1), c + Vector2(r * 1.05, 0), c + Vector2(0, r * 1.1), c + Vector2(-r * 1.05, 0)])
	var shadow = PackedVector2Array()
	for p in pts:
		shadow.append(p + Vector2(0, 1.5))
	draw_colored_polygon(shadow, Color(0, 0, 0, 0.55))
	draw_colored_polygon(pts, Color("#5a3006"))
	var inner = PackedVector2Array()
	for p in pts:
		inner.append(c + (p - c) * 0.82)
	draw_colored_polygon(inner, Color("#d88a1e"))
	draw_colored_polygon(PackedVector2Array([inner[0], inner[1], c, inner[3]]), Color(1, 1, 1, 0.12))
	var outline = pts.duplicate()
	outline.append(pts[0])
	draw_polyline(outline, Color(1, 0.9, 0.7, 0.6), 1.2, true)

# Health: a flat-topped hexagon in crimson.
func _health_badge(c, r):
	var pts = PackedVector2Array()
	for i in range(6):
		var a = TAU * i / 6.0
		pts.append(c + Vector2(cos(a), sin(a)) * r * 1.05)
	var shadow = PackedVector2Array()
	for p in pts:
		shadow.append(p + Vector2(0, 1.5))
	draw_colored_polygon(shadow, Color(0, 0, 0, 0.55))
	draw_colored_polygon(pts, Color("#4a0a12"))
	var inner = PackedVector2Array()
	for p in pts:
		inner.append(c + (p - c) * 0.82)
	draw_colored_polygon(inner, Color("#c42a3a").lerp(Color("#ff6a5a"), stat_pop))
	draw_colored_polygon(PackedVector2Array([inner[3], inner[4], inner[5], inner[0], c]), Color(1, 1, 1, 0.10))
	var outline = pts.duplicate()
	outline.append(pts[0])
	draw_polyline(outline, Color(1, 0.9, 0.7, 0.6), 1.2, true)

# Cost: a sapphire with an eight-pointed gold ring.
func _cost_gem(c, r):
	var star = PackedVector2Array()
	for i in range(16):
		var rad = r * (1.22 if i % 2 == 0 else 1.0)
		var a = -PI / 2 + TAU * i / 16.0
		star.append(c + Vector2(cos(a), sin(a)) * rad)
	draw_colored_polygon(star, Color(0, 0, 0, 0.55))
	var ring = PackedVector2Array()
	for p in star:
		ring.append(c + (p - c) * 0.95)
	draw_colored_polygon(ring, UITheme.GOLD_DEEP)
	var outline = ring.duplicate()
	outline.append(ring[0])
	draw_polyline(outline, UITheme.GOLD, 1.3, true)
	draw_circle(c, r * 0.80, Color("#0b1640"))
	draw_circle(c, r * 0.66, Color("#17307a"))
	draw_circle(c + Vector2(-r * 0.2, -r * 0.25), r * 0.3, Color(1, 1, 1, 0.12))

# The spell keystone at the top of the arch: the speed's glyph in its colour.
func _keystone(c, col):
	var s = k()
	var r = 7.5 * s
	var pts = PackedVector2Array([c + Vector2(-r, -r * 0.6), c + Vector2(r, -r * 0.6), c + Vector2(r * 0.7, r), c + Vector2(-r * 0.7, r)])
	draw_colored_polygon(pts, Color("#0a0f26"))
	var outline = pts.duplicate()
	outline.append(pts[0])
	draw_polyline(outline, col, 1.4, true)
	var g = c + Vector2(0, r * 0.15)
	var gr = r * 0.55
	match speed():
		"burst":   # a four-point flash
			var star = PackedVector2Array()
			for i in range(8):
				var rad = gr if i % 2 == 0 else gr * 0.35
				var a = -PI / 2 + TAU * i / 8.0
				star.append(g + Vector2(cos(a), sin(a)) * rad)
			draw_colored_polygon(star, col)
		"fast":    # two chevrons
			for dx in [-gr * 0.45, gr * 0.35]:
				draw_polyline(PackedVector2Array([g + Vector2(dx - gr * 0.3, -gr * 0.7), g + Vector2(dx + gr * 0.35, 0), g + Vector2(dx - gr * 0.3, gr * 0.7)]), col, 1.6 * s, true)
		"focus":   # a ring with a dot
			draw_arc(g, gr * 0.8, 0, TAU, 20, col, 1.4 * s, true)
			draw_circle(g, gr * 0.3, col)
		_:         # slow: an hourglass
			draw_colored_polygon(PackedVector2Array([g + Vector2(-gr * 0.7, -gr * 0.8), g + Vector2(gr * 0.7, -gr * 0.8), g]), col)
			draw_colored_polygon(PackedVector2Array([g, g + Vector2(gr * 0.7, gr * 0.8), g + Vector2(-gr * 0.7, gr * 0.8)]), Color(col, 0.7))

# Faint lines across a spell, landmark or equipment body, in the frame colour.
func _body_pattern(area: Rect2, col):
	if area.size.y < 4:
		return
	var s = k()
	var y = area.position.y + 6.0 * s
	while y < area.end.y - 2:
		draw_line(Vector2(area.position.x + 10.0 * s, y), Vector2(area.end.x - 10.0 * s, y), Color(col, 0.05), 1.0)
		y += 7.0 * s

# Gold curls in a champion's corners.
func _flourishes(r: Rect2, col):
	var s = k()
	var len = 14.0 * s
	for corner in [[r.position, Vector2(1, 1)], [Vector2(r.end.x, r.position.y), Vector2(-1, 1)],
			[Vector2(r.position.x, r.end.y), Vector2(1, -1)], [r.end, Vector2(-1, -1)]]:
		var p = corner[0]
		var d = corner[1]
		draw_line(p + Vector2(d.x * 3 * s, d.y * len), p + Vector2(d.x * 3 * s, d.y * 3 * s), Color(col, 0.8), 1.3, true)
		draw_line(p + Vector2(d.x * 3 * s, d.y * 3 * s), p + Vector2(d.x * len, d.y * 3 * s), Color(col, 0.8), 1.3, true)
		draw_arc(p + Vector2(d.x * 8 * s, d.y * 8 * s), 3.0 * s, 0, TAU, 12, Color(col, 0.7), 1.0, true)

# Each windowed type gets its own window over the art: spells a pointed arch, landmarks a battlement
# skyline, equipment a shield. The parts of the card outside the window are filled with the card body.
func art_shape(art: Rect2) -> PackedVector2Array:
	var k_type = _type()
	var s = k()
	var cx = art.position.x + art.size.x / 2.0
	var pts = PackedVector2Array()
	var l = art.position.x + 6.0 * s
	var rr = art.end.x - 6.0 * s
	var b = art.end.y
	if k_type == "spell":
		# A pointed (two-centred) arch: each side is an arc centred on the opposite spring point.
		var span = rr - l
		var spring = art.position.y + span * 0.62
		pts.append(Vector2(cx, b))
		pts.append(Vector2(l, b))
		pts.append(Vector2(l, spring))
		var steps = 14
		var a0 = PI
		var a1 = PI + acos(0.5)   # where the left arc (centred on the right spring) meets the apex
		for i in range(1, steps + 1):
			var a = lerp(a0, a1, float(i) / steps)
			pts.append(Vector2(rr, spring) + Vector2(cos(a), sin(a)) * span)
		var apex = pts[pts.size() - 1]
		apex.x = cx
		pts[pts.size() - 1] = apex
		for i in range(1, steps + 1):
			var a = lerp(-acos(0.5), 0.0, float(i) / steps)
			pts.append(Vector2(l, spring) + Vector2(cos(a), sin(a)) * span)
		pts.append(Vector2(rr, b))
		# Clamp the apex inside the art.
		for i in range(pts.size()):
			pts[i].y = max(pts[i].y, art.position.y + 4.0 * s)
	elif k_type == "landmark":
		# A skyline of towers: low walls with two raised towers and a central spire.
		var top = art.position.y + 10.0 * s
		var wall = art.position.y + 30.0 * s
		var span = rr - l
		var xs = [0.0, 0.18, 0.18, 0.30, 0.30, 0.44, 0.50, 0.56, 0.70, 0.70, 0.82, 0.82, 1.0]
		var ys = [wall, wall, top + 8.0 * s, top + 8.0 * s, wall, wall, top - 4.0 * s, wall, wall, top + 8.0 * s, top + 8.0 * s, wall, wall]
		pts.append(Vector2(cx, b))
		pts.append(Vector2(l, b))
		for i in range(xs.size()):
			pts.append(Vector2(l + span * xs[i], ys[i]))
		pts.append(Vector2(rr, b))
	elif k_type == "equipment":
		var t = art.position.y + 6.0 * s
		var h = b - t
		pts.append(Vector2(cx, b))
		pts.append(Vector2(l, b - h * 0.12))
		pts.append(Vector2(l, t + h * 0.12))
		pts.append(Vector2(cx - (rr - l) * 0.18, t + h * 0.04))
		pts.append(Vector2(cx, t))
		pts.append(Vector2(cx + (rr - l) * 0.18, t + h * 0.04))
		pts.append(Vector2(rr, t + h * 0.12))
		pts.append(Vector2(rr, b - h * 0.12))
	return pts

func _shape_art(art: Rect2, frame: Color):
	var pts = art_shape(art)
	if pts.size() < 3:
		return
	var body = Color("#0a0f26").lerp(frame, 0.13)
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
			draw_colored_polygon(clean, Color(body, 0.97))
		elif clean.size() >= 3:
			for tri in Geometry2D.decompose_polygon_in_convex(clean):
				draw_colored_polygon(tri, Color(body, 0.97))
	var outline = PackedVector2Array()
	for i in range(1, pts.size()):
		outline.append(pts[i])
	draw_polyline(outline, Color(frame, 0.95), 2.0 * k(), true)
	draw_polyline(outline, Color(1, 1, 1, 0.14), 1.0, true)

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
	var s = k()
	var pts = PackedVector2Array([at + Vector2(-14, 0) * s, at + Vector2(-10, -8) * s, at + Vector2(-5, -2) * s, at + Vector2(0, -11) * s,
		at + Vector2(5, -2) * s, at + Vector2(10, -8) * s, at + Vector2(14, 0) * s])
	var fill = pts.duplicate()
	fill.append(at + Vector2(14, 3) * s)
	fill.append(at + Vector2(-14, 3) * s)
	draw_colored_polygon(fill, Color("#3a2608"))
	pts.append(at + Vector2(14, 3) * s)
	pts.append(at + Vector2(-14, 3) * s)
	pts.append(pts[0])
	draw_polyline(pts, color, 1.5, true)

static func _dedupe(poly: PackedVector2Array) -> PackedVector2Array:
	var out = PackedVector2Array()
	for p in poly:
		if out.is_empty() or out[out.size() - 1].distance_to(p) > 0.5:
			out.append(p)
	if out.size() > 1 and out[0].distance_to(out[out.size() - 1]) <= 0.5:
		out.remove_at(out.size() - 1)
	return out

# The card back: deep blue with a gold frame, a fine lattice and a star sigil, with ornaments at the top and
# bottom edges too, so a card that only peeks into view (the enemy's hand at the top of the table) still reads
# as a designed back. Drawn to scale from the 44 px deck pile to big previews.
func _draw_back(rect):
	var st = back_override if back_override != null else back_style
	var s = max(rect.size.x / 112.0, 0.4)
	var gold = Color(str(st.get("frame", "#c9a24a")))
	var edge_col = Color(str(st.get("body", "#0a1238")))
	var glow_col = Color(str(st.get("glow", "#1c2f88")))
	draw_style_box(_rounded(Color(0, 0, 0, 0.45), Color(0, 0, 0, 0), 0, 10), Rect2(3, 5, size.x, size.y))
	draw_style_box(_rounded(edge_col.lerp(glow_col, 0.3), gold.darkened(0.1), max(1, int(round(2 * s))), int(round(10 * s)) + 2), rect)
	var inner = rect.grow(-max(3.0, 6.0 * s))
	# Body: darker at the edges, a soft glow in the middle.
	for i in range(10):
		var t = float(i) / 10.0
		var mid = 1.0 - abs(t - 0.5) * 2.0
		draw_rect(Rect2(inner.position.x, inner.position.y + inner.size.y * t, inner.size.x, inner.size.y / 10.0 + 1),
			edge_col.lerp(glow_col, mid * 0.8))
	var c = inner.get_center()
	draw_circle(c, min(inner.size.x, inner.size.y) * 0.42, Color(glow_col.lightened(0.4), 0.10))
	_draw_back_lattice(str(st.get("lattice", "diagonal")), inner, s, gold)
	var lw = max(1.0, 1.4 * s)
	# Inner frame line and corner brackets.
	draw_style_box(_rounded(Color(0, 0, 0, 0), Color(gold, 0.45), 1, int(round(6 * s))), inner)
	var k = 10.0 * s
	for corner in [inner.position, Vector2(inner.end.x, inner.position.y), Vector2(inner.position.x, inner.end.y), inner.end]:
		var dx = 1.0 if corner.x < c.x else -1.0
		var dy = 1.0 if corner.y < c.y else -1.0
		var p = corner + Vector2(dx, dy) * 3.0 * s
		draw_polyline(PackedVector2Array([p + Vector2(0, dy * k), p, p + Vector2(dx * k, 0)]), gold, lw, true)
		draw_circle(p + Vector2(dx, dy) * 4.0 * s, 1.2 * s + 0.4, Color(gold, 0.8))
	# Top and bottom ornaments: a rule with a diamond in the middle.
	for edge in [inner.position.y + 13.0 * s, inner.end.y - 13.0 * s]:
		var half = inner.size.x * 0.30
		draw_line(Vector2(c.x - half, edge), Vector2(c.x - 6.0 * s, edge), Color(gold, 0.6), lw, true)
		draw_line(Vector2(c.x + 6.0 * s, edge), Vector2(c.x + half, edge), Color(gold, 0.6), lw, true)
		var d = 4.5 * s + 1.0
		var diamond = PackedVector2Array([Vector2(c.x, edge - d), Vector2(c.x + d, edge), Vector2(c.x, edge + d), Vector2(c.x - d, edge)])
		draw_colored_polygon(diamond, gold)
	# The sigil inside two rings.
	var r = min(inner.size.x, inner.size.y) * 0.24
	draw_circle(c, r * 1.05, edge_col)
	draw_arc(c, r * 1.05, 0, TAU, 48, gold, max(1.0, 2.0 * s), true)
	draw_arc(c, r * 0.82, 0, TAU, 48, Color(gold, 0.55), lw * 0.8, true)
	draw_back_sigil(self, str(st.get("sigil", "star")), c, r, gold, edge_col, lw)
	for i in range(8):
		var ang = TAU * i / 8.0 + PI / 8
		draw_line(c + Vector2(cos(ang), sin(ang)) * r * 1.12, c + Vector2(cos(ang), sin(ang)) * r * 1.38, Color(gold, 0.7), lw * 0.8, true)

# The faint pattern over a card back: diagonal (a lattice), grid, rings, dots or none.
func _draw_back_lattice(kind, inner, s, gold):
	var faint = Color(gold, 0.08)
	var step = max(6.0, 12.0 * s)
	match kind:
		"grid":
			var x = inner.position.x + step / 2
			while x < inner.end.x:
				draw_line(Vector2(x, inner.position.y), Vector2(x, inner.end.y), faint, 1.0)
				x += step
			var y = inner.position.y + step / 2
			while y < inner.end.y:
				draw_line(Vector2(inner.position.x, y), Vector2(inner.end.x, y), faint, 1.0)
				y += step
		"rings":
			var c = inner.get_center()
			var rr = step
			while rr < inner.size.length() / 2:
				_arc_in(c, rr, inner, faint)
				rr += step
		"dots":
			var y = inner.position.y + step / 2
			var row = 0
			while y < inner.end.y:
				var x = inner.position.x + step / 2 + (step / 2 if row % 2 == 1 else 0.0)
				while x < inner.end.x:
					draw_circle(Vector2(x, y), max(0.8, 1.1 * s), Color(gold, 0.14))
					x += step
				y += step
				row += 1
		"none":
			pass
		_:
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
						draw_line(p0, p1, Color(gold, 0.07), 1.0)
				off += step

# A circle drawn only where it is inside `r` (short arcs, so rings stay inside the card).
func _arc_in(c, radius, r, col):
	var n = 48
	var prev = null
	for i in range(n + 1):
		var p = c + Vector2(cos(TAU * i / n), sin(TAU * i / n)) * radius
		if prev != null and r.has_point(p) and r.has_point(prev):
			draw_line(prev, p, col, 1.0)
		prev = p

# The card back sigil: star, sun, moon, rune, leaf, wave, crown or eye. Static so the Cosmetics screen can draw
# the same sigils on its own swatches (canvas: any CanvasItem inside its _draw).
static func draw_back_sigil(canvas, kind, c, r, gold, dark, lw):
	match kind:
		"sun":
			for i in range(12):
				var ang = TAU * i / 12.0
				var tip = c + Vector2(cos(ang), sin(ang)) * r * 0.78
				var side = Vector2(-sin(ang), cos(ang)) * r * 0.09
				canvas.draw_colored_polygon(PackedVector2Array([c + Vector2(cos(ang), sin(ang)) * r * 0.36 + side, tip, c + Vector2(cos(ang), sin(ang)) * r * 0.36 - side]), Color(gold, 0.9))
			canvas.draw_circle(c, r * 0.36, Color(gold, 0.95))
			canvas.draw_circle(c, r * 0.22, Color("#fff0c8"))
		"moon":
			canvas.draw_circle(c, r * 0.62, Color(gold, 0.95))
			canvas.draw_circle(c + Vector2(r * 0.26, -r * 0.14), r * 0.52, dark)
			for spot in [Vector2(0.55, 0.45), Vector2(0.4, -0.55), Vector2(-0.1, 0.7)]:
				canvas.draw_circle(c + spot * r, r * 0.05 + 0.5, Color(gold, 0.8))
		"rune":
			for i in range(6):
				var ang = TAU * i / 6.0 - PI / 2
				var dir = Vector2(cos(ang), sin(ang))
				var tip = c + dir * r * 0.7
				canvas.draw_line(c, tip, gold, lw * 1.4, true)
				var mid = c + dir * r * 0.45
				var side = Vector2(-dir.y, dir.x) * r * 0.16
				canvas.draw_line(mid, mid + dir * r * 0.14 + side, gold, lw, true)
				canvas.draw_line(mid, mid + dir * r * 0.14 - side, gold, lw, true)
			canvas.draw_circle(c, r * 0.12, Color("#ffffff"))
		"leaf":
			var pts = PackedVector2Array()
			for i in range(25):
				var t = float(i) / 24.0
				var y = lerp(-0.72, 0.62, t)
				var w = sin(t * PI) * 0.36
				pts.append(c + Vector2(w, y) * r)
			for i in range(24, -1, -1):
				var t = float(i) / 24.0
				var y = lerp(-0.72, 0.62, t)
				var w = sin(t * PI) * 0.36
				pts.append(c + Vector2(-w, y) * r)
			canvas.draw_colored_polygon(pts, Color(gold, 0.9))
			canvas.draw_line(c + Vector2(0, -0.6) * r, c + Vector2(0, 0.8) * r, dark, lw, true)
			for k in range(3):
				var y = -0.3 + k * 0.28
				canvas.draw_line(c + Vector2(0, y) * r, c + Vector2(0.24, y - 0.16) * r, dark, lw * 0.7, true)
				canvas.draw_line(c + Vector2(0, y) * r, c + Vector2(-0.24, y - 0.16) * r, dark, lw * 0.7, true)
		"wave":
			for k in range(3):
				var y = (k - 1) * 0.3
				var pts = PackedVector2Array()
				for i in range(21):
					var x = lerp(-0.7, 0.7, float(i) / 20.0)
					pts.append(c + Vector2(x, y + sin(x * 6.0 + k) * 0.1) * r)
				canvas.draw_polyline(pts, Color(gold, 0.95 - k * 0.15), lw * 1.6, true)
		"crown":
			var base_y = 0.35
			var pts = PackedVector2Array([c + Vector2(-0.6, base_y) * r, c + Vector2(-0.62, -0.35) * r, c + Vector2(-0.3, 0.0) * r,
				c + Vector2(0, -0.6) * r, c + Vector2(0.3, 0.0) * r, c + Vector2(0.62, -0.35) * r, c + Vector2(0.6, base_y) * r])
			canvas.draw_colored_polygon(pts, Color(gold, 0.95))
			canvas.draw_rect(Rect2(c + Vector2(-0.6, base_y + 0.06) * r, Vector2(1.2, 0.16) * r), Color(gold, 0.95))
			for x in [-0.62, 0.0, 0.62]:
				canvas.draw_circle(c + Vector2(x, -0.42 if x == 0.0 else -0.38) * r + Vector2(0, -r * 0.12), r * 0.08 + 0.4, Color("#fff0c8"))
		"eye":
			var pts = PackedVector2Array()
			for i in range(21):
				var x = lerp(-0.75, 0.75, float(i) / 20.0)
				pts.append(c + Vector2(x, -sqrt(max(0.0, 0.5625 - x * x)) * 0.55) * r)
			for i in range(20, -1, -1):
				var x = lerp(-0.75, 0.75, float(i) / 20.0)
				pts.append(c + Vector2(x, sqrt(max(0.0, 0.5625 - x * x)) * 0.55) * r)
			canvas.draw_colored_polygon(pts, Color(gold, 0.9))
			canvas.draw_circle(c, r * 0.3, dark)
			canvas.draw_circle(c, r * 0.14, Color(gold, 0.95))
			canvas.draw_circle(c + Vector2(-r * 0.08, -r * 0.08), r * 0.05 + 0.4, Color("#ffffff"))
		_:
			var star = PackedVector2Array()
			for i in range(16):
				var ang = -PI / 2 + TAU * i / 16.0
				var rr = r * (0.72 if i % 4 == 0 else (0.46 if i % 2 == 0 else 0.22))
				star.append(c + Vector2(cos(ang), sin(ang)) * rr)
			canvas.draw_colored_polygon(star, Color(gold, 0.9))
			canvas.draw_circle(c, r * 0.12, Color("#fff3c4"))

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
	if ArtFolder.is_imported(path):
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

# Card pictures (704 px wide files) are kept in three sizes: a thumbnail for roster-sized cards, a small copy for
# hand, board and grid cards, and the file's own size for big previews. Every cache drops the least recently used
# picture past its limit.
# On screen, thumbnails and small copies are decoded on worker threads (the card shows a dark wash, then the
# picture), and each shrunk copy is saved under user://art_thumbs, so later visits read a small file instead of
# decoding the full picture again. Without threads (art_budget_usec 0 for screenshots, async_art false, or an
# imported picture not yet in the thumbnail cache) at most art_budget_usec per frame is spent decoding on the main
# thread and the rest load over the next frames, so opening a screen full of cards does not stall on a phone.
const THUMB_ART_WIDTH = 224
const THUMB_CARD_UP_TO = 112
const SMALL_ART_WIDTH = 352
const SMALL_CARD_UP_TO = 170
const THUMB_DIR = "user://art_thumbs"
const THUMB_VERSION = 1   # bump to drop every saved thumbnail
static var art_cache_limit = {"thumb": 420, "small": 300, "full": 40}
static var art_budget_usec = 6000   # 0 = no limit (screenshots)
static var async_art = true         # decode on worker threads when on screen (tests turn it off)
static var thumb_cache = true       # save shrunk copies under THUMB_DIR
static var _art = {}
static var _budget_frame = -1
static var _budget_used = 0
static var art_loads = 0   # pictures decoded so far (tests)

static func art_tier(width):
	if width <= THUMB_CARD_UP_TO:
		return "thumb"
	return "small" if width <= SMALL_CARD_UP_TO else "full"

static func tier_width(tier) -> int:
	return {"thumb": THUMB_ART_WIDTH, "small": SMALL_ART_WIDTH}.get(tier, 0)

# The picture at `path` for a card drawn `width` px wide, or null. With budget, a picture that is not ready yet
# returns null and pending_art is set: it is decoded on a worker thread (the card is redrawn when it arrives) or,
# without threads, in a later frame.
static var pending_art = false
static func card_texture(path, width, budget = false) -> Variant:
	if path == "":
		return null
	var tier = art_tier(width)
	var key = tier + "|" + path
	if _art.has(key):
		var hit = _art[key]
		_art.erase(key)
		_art[key] = hit
		return hit
	# On screen every size decodes on a worker thread where it can. Without threads, big previews (one picture
	# the player is looking at) load at once and the frame budget is for screens full of small cards.
	if budget and art_budget_usec > 0 and async_art and _can_thread(path, tier):
		_request(path, tier, key)
		pending_art = true
		return null
	if budget and art_budget_usec > 0 and tier != "full":
		var frame = Engine.get_process_frames()
		if frame != _budget_frame:
			_budget_frame = frame
			_budget_used = 0
		if _budget_used >= art_budget_usec:
			pending_art = true
			return null
	var start = Time.get_ticks_usec()
	var tex = null
	var img = _thumb_read(path, tier)
	if img == null:
		if ArtFolder.is_imported(path):
			var res = load(path)
			if res is Texture2D:
				tex = res
				# An imported picture is used as it is unless it can be shrunk for small cards.
				if tier != "full" and res.get_width() > tier_width(tier):
					img = res.get_image()
					if img != null and img.is_compressed():
						img = null
		if img == null and tex == null:
			img = ArtFolder.load_image(path)
		if img != null and tier != "full":
			img = _shrink(img, tier)
			_thumb_write(path, tier, img)
	if img != null:
		tex = ImageTexture.create_from_image(img)
		_note_art(path, img)   # a tiny copy, for the landscape cut board tiles show (art_focus)
	art_loads += 1
	_budget_used += Time.get_ticks_usec() - start
	_store(key, tex)
	return tex

static func _store(key, tex):
	_art[key] = tex
	var tier = key.get_slice("|", 0)
	var same_tier = _art.keys().filter(func(k): return k.begins_with(tier + "|"))
	for i in range(same_tier.size() - int(art_cache_limit.get(tier, 300))):
		_art.erase(same_tier[i])

static func _shrink(img: Image, tier) -> Image:
	var w = tier_width(tier)
	if w > 0 and img.get_width() > w:
		img.resize(w, max(1, int(round(float(w) * img.get_height() / img.get_width()))), Image.INTERPOLATE_CUBIC)
	return img

static func clear_art_cache():
	_art.clear()
	_focus_thumbs.clear()
	_focus_rows.clear()
	_focus.clear()

# ---------- saved thumbnails (user://art_thumbs) ----------
# Named after the picture's path, size and change time, so a changed picture gets a new thumbnail. Imported pictures
# (phones) have no file to stamp, so they carry the game version: a new build that replaces pictures (the themed art
# of 2026-12-05 did) makes new thumbnails instead of showing the old ones.
static var _stamps = {}
static func _thumb_path(path, tier) -> String:
	if not _stamps.has(path):
		var stamp = "imported_" + str(ProjectSettings.get_setting("application/config/version", ""))
		if FileAccess.file_exists(path):
			stamp = "%d_%d" % [FileAccess.get_modified_time(path), FileAccess.get_size(path)]
		_stamps[path] = stamp
	return THUMB_DIR.path_join("%s_%s.img" % [tier, ("%d|%s|%s" % [THUMB_VERSION, path, _stamps[path]]).md5_text()])

static func _thumb_read(path, tier) -> Variant:
	if not thumb_cache or tier == "full":
		return null
	var bytes = FileAccess.get_file_as_bytes(_thumb_path(path, tier))
	if bytes.size() < 8:
		return null
	var img = Image.new()
	# A thumbnail is a JPEG, or a WebP when the picture has see-through parts.
	var err = img.load_jpg_from_buffer(bytes) if bytes[0] == 0xFF else img.load_webp_from_buffer(bytes)
	return img if err == OK and not img.is_empty() else null

static func _thumb_write(path, tier, img: Image):
	if not thumb_cache or tier == "full" or img == null or img.is_empty():
		return
	DirAccess.make_dir_recursive_absolute(THUMB_DIR)
	var bytes = img.save_jpg_to_buffer(0.9) if img.detect_alpha() == Image.ALPHA_NONE else img.save_webp_to_buffer(true, 0.9)
	var f = FileAccess.open(_thumb_path(path, tier), FileAccess.WRITE)
	if f != null:
		f.store_buffer(bytes)
		f.close()

static func _thumb_exists(path, tier) -> bool:
	return thumb_cache and FileAccess.file_exists(_thumb_path(path, tier))

# ---------- decoding on worker threads ----------
static var _jobs = {}     # key -> WorkerThreadPool task id
static var _results = {}  # key -> Image (or null), written by the workers
static var _lock = Mutex.new()
static var _waiting = {}  # key -> [WeakRef to cards that drew without it]
static var _polling = false

# Plain files decode anywhere. An imported picture (the Android build) has to be read back from the GPU on the
# main thread the first time; after that its saved thumbnail decodes on a thread.
static func _can_thread(path, tier) -> bool:
	if OS.get_processor_count() < 2 or Engine.get_main_loop() == null:
		return false
	if tier == "full":
		return not ArtFolder.is_imported(path)   # an imported full-size picture is just loaded, no decoding
	return _thumb_exists(path, tier) or not ArtFolder.is_imported(path)

static func _request(path, tier, key):
	if _jobs.has(key):
		return
	_thumb_path(path, tier)   # fill _stamps here: the workers only read it
	_jobs[key] = WorkerThreadPool.add_task(_decode_job.bind(path, tier, key), false, "card art")
	if not _polling:
		_polling = true
		Engine.get_main_loop().process_frame.connect(_poll)

static func _decode_job(path, tier, key):
	var img = _thumb_read(path, tier)
	if img == null:
		img = ArtFolder.load_image(path)
		if img != null and tier != "full":
			img = _shrink(img, tier)
			_thumb_write(path, tier, img)
	_lock.lock()
	_results[key] = img
	_lock.unlock()

static func _poll():
	for key in _jobs.keys():
		var id = _jobs[key]
		if not WorkerThreadPool.is_task_completed(id):
			continue
		WorkerThreadPool.wait_for_task_completion(id)
		_jobs.erase(key)
		_lock.lock()
		var img = _results.get(key)
		_results.erase(key)
		_lock.unlock()
		art_loads += 1
		_store(key, ImageTexture.create_from_image(img) if img != null else null)
		if img != null and key.get_slice("|", 0) != "full":
			_note_art(key.substr(key.find("|") + 1), img)   # a tiny copy, for the landscape cut board tiles show
		var tex = _art.get(key)
		for ref in _waiting.get(key, []):
			var w = ref.get_ref()
			if w != null and is_instance_valid(w):
				# Handed over directly: other pictures arriving in this frame may push it out of the cache.
				w._shown_key = key
				w._shown_tex = tex
				w.queue_redraw()
		_waiting.erase(key)
	if _jobs.is_empty() and _polling:
		_polling = false
		if Engine.get_main_loop().process_frame.is_connected(_poll):
			Engine.get_main_loop().process_frame.disconnect(_poll)

# Waits for every picture being decoded and hands them to their cards (tests, screenshots).
static func finish_art():
	while not _jobs.is_empty():
		var busy = false
		for key in _jobs:
			if not WorkerThreadPool.is_task_completed(_jobs[key]):
				busy = true
		if busy:
			OS.delay_usec(500)
		else:
			_poll()

# The width this card's picture is picked for. The wide lane card uses the small copy (it is a cut of the picture
# at most ~250 px wide), so a unit stepping into the lane never waits for, or holds, a full-size picture.
func art_width() -> float:
	return min(size.x, float(SMALL_CARD_UP_TO)) if wide else size.x

# This card's picture at its size (see card_texture), or the one it already shows while that is reloaded.
func _picture(on_screen = null) -> Variant:
	var path = str(info.get("art_file", ""))
	pending_art = false
	var tex = card_texture(path, art_width(), is_inside_tree() if on_screen == null else on_screen)
	var key = art_tier(art_width()) + "|" + path
	if tex == null and pending_art and _shown_key == key and _shown_tex != null:
		pending_art = false
		return _shown_tex
	if tex != null:
		_shown_key = key
		_shown_tex = tex
	return tex

# Asks for a redraw when the picture this card is waiting for arrives (or polls the frame budget without threads).
func _wait_for_art(path):
	if not is_inside_tree():
		return
	var key = art_tier(art_width()) + "|" + path
	if _jobs.has(key):
		var list = _waiting.get(key, [])
		for ref in list:
			if ref.get_ref() == self:
				return
		list.append(weakref(self))
		_waiting[key] = list
	elif not get_tree().process_frame.is_connected(queue_redraw):
		# Try again next frame (never deferred within this one: that would loop while the frame's budget is spent).
		get_tree().process_frame.connect(queue_redraw, CONNECT_ONE_SHOT)

func _draw_art(art):
	pending_art = false
	var picture = _picture()
	if pending_art:
		_wait_for_art(str(info.get("art_file", "")))
	if picture == null and pending_art:
		# Still loading: a dark wash now, the picture on a later frame.
		draw_rect(art, Color(0.07, 0.08, 0.13))
		return
	if picture != null:
		_draw_cover(picture, art, 0.2)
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

func _center_text(s, at, font_size, color, display = false, use_font = null):
	var font = use_font if use_font != null else (UITheme.display(800, 0) if display else null)
	if font == null:
		font = get_theme_default_font()
	var dims = font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
	var pos = at + Vector2(-dims.x / 2, font.get_ascent(font_size) - dims.y / 2)
	draw_string_outline(font, pos, s, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 3, Color(0, 0, 0, 0.85))
	draw_string(font, pos, s, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)

# Style boxes are shared (a card draws a dozen per frame): never change one that this returns.
static var _boxes = {}
static func _rounded(bg, border, width, radius):
	var key = [bg, border, width, int(round(radius * 4))]
	var hit = _boxes.get(key)
	if hit != null:
		return hit
	if _boxes.size() > 4000:
		_boxes.clear()
	var s = StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(width)
	s.set_corner_radius_all(radius)
	s.anti_aliasing = true
	_boxes[key] = s
	return s
