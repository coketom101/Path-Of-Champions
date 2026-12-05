extends RefCounted
# Keyword looks on the battle board: each keyword (and status) a unit has can show a look of its own on its board
# tile, such as mist drifting over an Elusive unit or a gold rim on a Tough one. Everything is drawn in code here
# (no pictures), so any keyword, including a pack's, can use any look.
#   styles_for(keyword ids, status ids, extra)  pure data: the looks a tile shows, in drawing order (tested)
#   draw(canvas, rect, styles, layer, t, sd)    paints one layer of those looks on a CanvasItem
# A pack keyword picks a look with "board_fx": "<style>" in its keywords.json entry (main.reload_content fills
# `extra`). Looks are drawn in four layers around the tile's own drawing: "under" (behind the tile), "over" (on the
# art, under the frame), "frame" (on or replacing the rim) and "top" (above everything).

# The effects setting: full (moving), reduced (still pictures, no motion), off (no keyword looks).
static var level = "full"
# Pack keywords' chosen looks: {keyword id: style}.
static var extra = {}

const STYLES = {
	"elusive": "mist", "tough": "gilded", "barrier": "bubble", "spellshield": "ward", "regeneration": "regrowth",
	"lifesteal": "bloodglow", "fearsome": "dread", "quick_attack": "streaks", "double_attack": "twin_streaks",
	"overwhelm": "cracks", "challenger": "reticle", "vulnerable": "exposed", "ephemeral": "ghost", "fury": "sparks",
	"ember": "embers", "scout": "wind", "immobile": "chains", "cant_block": "chains", "titanic": "stone",
	"spirit": "spectral", "deathless": "bone", "hallowed": "halo", "gloom": "shadow", "thorns": "thorns",
	"bloom": "petals", "wither": "decay", "formidable": "bulwark", "brash": "heat", "deep": "tide",
	"corrupted": "veins", "sunder": "cracks", "impact": "impact", "rivalry": "reticle", "spellbound": "runes",
	"momentum": "streaks", "grudge": "shadow", "scavenger": "dread", "ascendant": "halo", "mantle": "halo",
	"afterimage": "ghost", "brood": "veins", "evolve": "regrowth", "augment": "runes", "warcry": "sparks",
	"oathbound": "gilded_thin", "fickle": "spectral", "hushed": "spectral", "masquerade": "spectral", "mask": "spectral", "clamour": "ward", "reflect": "ward",
}
# Statuses that are not keywords: what a frozen, stunned or silenced unit looks like.
const STATUS_STYLES = {"frostbite": "frost", "stun": "daze", "silence": "hush"}
# Every look, with its layer and whether it moves.
const LOOKS = {
	"spectral": ["under", true], "halo": ["under", true], "bubble": ["over", true], "mist": ["over", true],
	"regrowth": ["over", true], "bloodglow": ["over", true], "dread": ["over", true], "streaks": ["over", true],
	"twin_streaks": ["over", true], "cracks": ["over", true], "exposed": ["frame", true], "ghost": ["over", true],
	"sparks": ["over", true], "embers": ["over", true], "wind": ["over", true], "shadow": ["over", false],
	"petals": ["over", true], "decay": ["over", false], "heat": ["over", true], "tide": ["over", true],
	"veins": ["over", true], "runes": ["over", true], "frost": ["over", true], "hush": ["over", false],
	"impact": ["over", true], "gilded": ["frame", true], "gilded_thin": ["frame", false], "stone": ["frame", false],
	"bulwark": ["frame", false], "thorns": ["frame", false], "bone": ["frame", true], "ward": ["frame", true],
	"chains": ["frame", false], "reticle": ["top", true], "daze": ["top", true],
}
const LAYERS = ["under", "over", "frame", "top"]
# Looks that also draw a part behind the tile (mist spilling out around it).
const ALSO_UNDER = {"mist": true}
# Order inside a layer: background washes first, particles after them, rims last (the order of this list).
const ORDER = ["spectral", "halo", "shadow", "decay", "dread", "tide", "heat", "bloodglow", "ghost", "frost", "hush",
	"mist", "wind", "streaks", "twin_streaks", "cracks", "veins", "runes", "impact", "regrowth", "sparks", "embers",
	"petals", "bubble", "stone", "bulwark", "gilded", "gilded_thin", "thorns", "bone", "ward", "exposed", "chains",
	"reticle", "daze"]

# The looks for a tile: one per look (two keywords with the same look show it once), in drawing order.
static func styles_for(keyword_ids, status_ids = [], more = null) -> Array:
	if level == "off":
		return []
	var picks = more if more != null else extra
	var found = {}
	for kw in keyword_ids:
		var id = str(kw)
		var style = picks.get(id, STYLES.get(id, STYLES.get(id.get_slice(":", 1) if ":" in id else "", "")))
		if LOOKS.has(style):
			found[style] = true
	for st in status_ids:
		var style = STATUS_STYLES.get(str(st), "")
		if style != "":
			found[style] = true
	var out = []
	for style in ORDER:
		if found.has(style):
			out.append(style)
	return out

# True when the look draws in this layer.
static func in_layer(style, layer) -> bool:
	return layer_of(style) == layer or (layer == "under" and ALSO_UNDER.has(style))

static func layer_of(style) -> String:
	return LOOKS[style][0] if LOOKS.has(style) else ""

# True when any of these looks moves (the tile then redraws every frame while the effects setting is full).
static func animated(styles) -> bool:
	if level != "full":
		return false
	for st in styles:
		if LOOKS.has(st) and LOOKS[st][1]:
			return true
	return false

# A pack keyword's own look, read from its keyword entry ("board_fx").
static func learn(keywords: Dictionary):
	extra = {}
	for id in keywords:
		var style = str(keywords[id].get("board_fx", ""))
		if LOOKS.has(style):
			extra[id] = style

# ---------- drawing ----------
# Paints the looks of one layer on ci (a CanvasItem inside its _draw, or anything with the same draw_* calls). rect is the tile's framed area, t the time in seconds (frozen at 0 unless the
# effects setting is full), sd a per-unit number (sd) so two units' particles do not move in step.
static func draw(ci, rect: Rect2, styles: Array, layer: String, t: float, sd: int = 0):
	if level == "off":
		return
	if level != "full":
		t = 1.3
	# a look is sized for the tile's shorter side, so it is no heavier on the wide lane card
	var s = clamp(min(rect.size.x / 130.0, rect.size.y / 96.0), 0.5, 2.0)
	for style in styles:
		if not in_layer(style, layer):
			continue
		if layer == "under" and style == "mist":
			_mist_around(ci, rect, t, s)
			continue
		match style:
			"spectral": _outer_glow(ci, rect, Color(0.55, 0.95, 1.0), 0.6 + 0.4 * sin(t * 2.2), s)
			"halo": _halo(ci, rect, t, s)
			"shadow": _vignette(ci, rect, Color(0.16, 0.0, 0.26), 1.4, s)
			"decay": _decay(ci, rect, s, sd)
			"dread": _dread(ci, rect, t, s)
			"tide": _tide(ci, rect, t, s)
			"heat": _heat(ci, rect, t, s)
			"bloodglow": _bloodglow(ci, rect, t, s, sd)
			"ghost": _ghost(ci, rect, t, s, sd)
			"frost": _frost(ci, rect, t, s)
			"hush": _hush(ci, rect, s)
			"mist": _mist(ci, rect, t, s)
			"wind": _wind(ci, rect, t, s, sd)
			"streaks": _streaks(ci, rect, t, s, sd, [Color(1.0, 0.95, 0.75)])
			"twin_streaks": _streaks(ci, rect, t, s, sd, [Color(1.0, 0.95, 0.75), Color(1.0, 0.45, 0.35)])
			"cracks": _cracks(ci, rect, t, s)
			"veins": _veins(ci, rect, t, s)
			"runes": _runes(ci, rect, t, s)
			"impact": _impact(ci, rect, t, s)
			"regrowth": _rising(ci, rect, t, s, sd, Color(0.45, 1.0, 0.5), 7, 0.35, "plus")
			"sparks": _rising(ci, rect, t, s, sd, Color(1.0, 0.42, 0.2), 10, 0.9, "spark")
			"embers": _rising(ci, rect, t, s, sd, Color(1.0, 0.68, 0.25), 8, 0.28, "dot")
			"petals": _petals(ci, rect, t, s, sd)
			"bubble": _bubble(ci, rect, t, s)
			"stone": _stone(ci, rect, s)
			"bulwark": _bulwark(ci, rect, s)
			"gilded": _gilded(ci, rect, t, s, 1.0)
			"gilded_thin": _gilded(ci, rect, t, s, 0.5)
			"thorns": _thorns(ci, rect, s)
			"bone": _bone(ci, rect, t, s)
			"ward": _ward(ci, rect, t, s)
			"exposed": _exposed(ci, rect, t, s)
			"chains": _chains(ci, rect, s)
			"reticle": _reticle(ci, rect, t, s)
			"daze": _daze(ci, rect, t, s)

# A number in [0, 1) that is the same every frame for the same inputs.
static func _hash01(i: int, sd: int) -> float:
	var x = sin(float(i) * 12.9898 + float(sd % 1000) * 78.233) * 43758.5453
	return x - floor(x)

static func _box(bg: Color, border: Color, width: int, radius: float) -> StyleBoxFlat:
	var b = StyleBoxFlat.new()
	b.bg_color = bg
	b.border_color = border
	b.set_border_width_all(width)
	b.set_corner_radius_all(int(radius))
	b.anti_aliasing = true
	return b

static func _radius(rect: Rect2) -> float:
	return clamp(rect.size.x * 0.08, 5.0, 14.0)

# A soft light around the outside of the tile.
static func _outer_glow(ci, rect, col, strength, s):
	var r = _radius(rect)
	for i in range(5):
		var grow = (10 - i * 2) * s
		ci.draw_style_box(_box(Color(col, (0.05 + 0.035 * i) * strength), Color(0, 0, 0, 0), 0, r + grow), rect.grow(grow))

# Rim lines inside the tile, from the edge inward, fading: a dark or coloured vignette.
static func _vignette(ci, rect, col, strength, s):
	var steps = 7
	for i in range(steps):
		var w = 3.0 * s
		var a = strength * pow(1.0 - float(i) / steps, 1.6) * 0.55
		ci.draw_rect(rect.grow(-w * (i + 0.5)), Color(col, a), false, w)

# A band whose upper edge is a moving wave, filled down to y_bottom, clipped to the rect's sides.
static func _wave_band(ci, rect, y_top, y_bottom, amp, wavelength, phase, col):
	var pts = PackedVector2Array()
	var steps = 14
	for i in range(steps + 1):
		var x = rect.position.x + rect.size.x * i / steps
		var y = y_top + sin((x - rect.position.x) / wavelength * TAU + phase) * amp
		pts.append(Vector2(x, clamp(y, rect.position.y, rect.end.y)))
	pts.append(Vector2(rect.end.x, clamp(y_bottom, rect.position.y, rect.end.y)))
	pts.append(Vector2(rect.position.x, clamp(y_bottom, rect.position.y, rect.end.y)))
	ci.draw_colored_polygon(pts, col)

# Gradient from one edge: rows of rects fading out over `depth` of the height.
static func _edge_wash(ci, rect, col, alpha, depth, from_top = false):
	var steps = 10
	var h = rect.size.y * depth
	for i in range(steps):
		var f = float(i) / steps
		var y = rect.position.y + h * f if from_top else rect.end.y - h * (f + 1.0 / steps)
		ci.draw_rect(Rect2(rect.position.x, y, rect.size.x, h / steps + 0.5), Color(col, alpha * (1.0 - f)))

# Elusive: pale mist drifting across the tile in slow layers, thickest along the bottom, with wisps over the top,
# and (behind the tile, _mist_around) clouds spilling out round its edges.
static func _mist(ci, rect, t, s):
	var col = Color(0.86, 0.92, 1.0)
	ci.draw_rect(rect, Color(col, 0.10))
	var h = rect.size.y
	var y0 = rect.position.y
	_wave_band(ci, rect, y0 + h * 0.50, rect.end.y, 5.0 * s, rect.size.x * 0.9, t * 0.9, Color(col, 0.18))
	_wave_band(ci, rect, y0 + h * 0.64, rect.end.y, 4.0 * s, rect.size.x * 0.6, -t * 1.3 + 1.0, Color(col, 0.22))
	_wave_band(ci, rect, y0 + h * 0.80, rect.end.y, 3.0 * s, rect.size.x * 0.45, t * 1.7 + 2.0, Color(col, 0.28))
	# wisps: long soft streaks sliding sideways over the upper half
	for i in range(3):
		var p = fmod(t * (0.06 + 0.02 * i) + i * 0.37, 1.0)
		var cx = rect.position.x + rect.size.x * (p * 1.4 - 0.2)
		var cy = y0 + h * (0.16 + 0.14 * i)
		var a = 0.30 * sin(p * PI)
		for k in range(4):
			var half = rect.size.x * (0.26 - k * 0.05)
			var x1 = max(rect.position.x, cx - half)
			var x2 = min(rect.end.x, cx + half)
			if x2 > x1:
				ci.draw_rect(Rect2(x1, cy - (3.5 - k * 0.7) * s, x2 - x1, (7.0 - k * 1.4) * s), Color(col, a * 0.45))

# The mist's clouds round the outside of the tile: soft puffs that drift and swell along its edges.
static func _mist_around(ci, rect, t, s):
	var n = 18
	for i in range(n):
		var f = float(i) / n + t * 0.012
		var p = _perimeter_point(rect, f)
		var out = (p - rect.get_center()).normalized()
		var swell = 0.75 + 0.25 * sin(t * 0.9 + i * 1.7)
		var c = p + out * 3.0 * s
		for k in range(3):
			ci.draw_circle(c, (14.0 - k * 4.0) * s * swell, Color(0.82, 0.9, 1.0, 0.07 + 0.03 * k))

# Tough: a thick gold rim with a lighter inner line and a glint running round it.
static func _gilded(ci, rect, t, s, weight):
	var r = _radius(rect)
	var gold = Color("#f2c440")
	ci.draw_style_box(_box(Color(0, 0, 0, 0), Color("#7a5410"), int(round((5.0 * weight + 1.0) * s)), r), rect)
	ci.draw_style_box(_box(Color(0, 0, 0, 0), gold, int(round(max(1.0, 3.5 * weight * s))), r), rect)
	ci.draw_style_box(_box(Color(0, 0, 0, 0), Color("#fff0a8", 0.8), 1, max(2.0, r - 3.0 * s)), rect.grow(-3.5 * weight * s))
	if weight >= 1.0:
		var at = _perimeter_point(rect, fmod(t * 0.18, 1.0))
		for k in range(4):
			ci.draw_circle(at, (5.0 - k) * s, Color(1, 0.97, 0.8, 0.10 + 0.12 * k))

# A point on the rect's edge, going round once as f goes from 0 to 1.
static func _perimeter_point(rect: Rect2, f: float) -> Vector2:
	var w = rect.size.x
	var h = rect.size.y
	var d = fposmod(f, 1.0) * 2.0 * (w + h)
	if d < w:
		return rect.position + Vector2(d, 0)
	d -= w
	if d < h:
		return rect.position + Vector2(w, d)
	d -= h
	if d < w:
		return rect.position + Vector2(w - d, h)
	d -= w
	return rect.position + Vector2(0, h - d)

# Barrier: a clear shell over the tile with a bright sheen sliding over its curve.
static func _bubble(ci, rect, t, s):
	var r = _radius(rect)
	var shell = rect.grow(3.0 * s)
	ci.draw_style_box(_box(Color(0.75, 0.92, 1.0, 0.16), Color(0.85, 0.97, 1.0, 0.9), int(max(1.0, 2.0 * s)), r + 4.0 * s), shell)
	ci.draw_style_box(_box(Color(0, 0, 0, 0), Color(0.6, 0.85, 1.0, 0.35), int(max(1.0, 4.0 * s)), r + 7.0 * s), shell.grow(2.0 * s))
	var c = rect.get_center()
	var rx = rect.size.x * 0.46
	var ry = rect.size.y * 0.42
	var a0 = -2.4 + sin(t * 1.4) * 0.35
	var pts = PackedVector2Array()
	for i in range(13):
		var a = a0 + 1.1 * i / 12.0
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	ci.draw_polyline(pts, Color(1, 1, 1, 0.7), 3.0 * s, true)
	ci.draw_circle(c + Vector2(cos(a0 + 0.3) * rx * 0.8, sin(a0 + 0.3) * ry * 0.8), 2.6 * s, Color(1, 1, 1, 0.75))
	var opp = PackedVector2Array()
	for p in pts:
		opp.append(c - (p - c) * 0.92)
	ci.draw_polyline(opp, Color(0.7, 0.9, 1.0, 0.35), 2.0 * s, true)

# SpellShield: a violet rim of turning rune marks.
static func _ward(ci, rect, t, s):
	var r = _radius(rect)
	var col = Color(0.72, 0.5, 1.0)
	ci.draw_style_box(_box(Color(0, 0, 0, 0), Color(col, 0.85), int(max(1.0, 2.0 * s)), r + 2.0 * s), rect.grow(2.0 * s))
	var n = 16
	for i in range(n):
		var f = float(i) / n + t * 0.05
		var p = _perimeter_point(rect.grow(2.0 * s), f)
		var size_k = 2.4 * s
		ci.draw_colored_polygon(PackedVector2Array([p + Vector2(0, -size_k), p + Vector2(size_k * 0.8, 0), p + Vector2(0, size_k), p + Vector2(-size_k * 0.8, 0)]),
			Color(0.88, 0.75, 1.0, 0.55 + 0.4 * sin(t * 3.0 + i)))

# Particles rising from the bottom: green pluses (Regeneration), sparks (Fury), embers (Ember).
static func _rising(ci, rect, t, s, sd, col, n, speed, shape):
	for i in range(n):
		var p = fmod(t * speed * (0.6 + _hash01(i, sd) * 0.8) + _hash01(i + 40, sd), 1.0)
		var x = rect.position.x + rect.size.x * (0.08 + 0.84 * _hash01(i + 80, sd)) + sin(t * 2.0 + i) * 2.0 * s
		var y = rect.end.y - 4.0 * s - (rect.size.y - 8.0 * s) * p
		var a = sin(p * PI)
		var at = Vector2(x, y)
		match shape:
			"plus":
				var k = 2.6 * s
				ci.draw_line(at - Vector2(k, 0), at + Vector2(k, 0), Color(col, 0.85 * a), 1.6 * s)
				ci.draw_line(at - Vector2(0, k), at + Vector2(0, k), Color(col, 0.85 * a), 1.6 * s)
			"spark":
				ci.draw_line(at, at + Vector2(0, 5.0 * s), Color(col, 0.9 * a), 1.4 * s)
				ci.draw_circle(at, 1.2 * s, Color(1, 0.85, 0.5, a))
			_:
				ci.draw_circle(at, 3.6 * s, Color(col, 0.22 * a))
				ci.draw_circle(at, 1.8 * s, Color(col.lightened(0.3), 0.95 * a))
	if shape == "dot":
		_edge_wash(ci, rect, Color(1.0, 0.45, 0.1), 0.22, 0.3)

# Lifesteal: a crimson glow that beats at the bottom of the tile, with drops rising from it.
static func _bloodglow(ci, rect, t, s, sd):
	var beat = 0.5 + 0.5 * pow(abs(sin(t * 2.0)), 3.0)
	_edge_wash(ci, rect, Color(0.85, 0.05, 0.12), 0.35 + 0.25 * beat, 0.4)
	for i in range(4):
		var p = fmod(t * 0.3 + _hash01(i, sd), 1.0)
		var at = Vector2(rect.position.x + rect.size.x * (0.15 + 0.7 * _hash01(i + 7, sd)), rect.end.y - 3.0 * s - rect.size.y * 0.45 * p)
		var a = sin(p * PI) * 0.9
		ci.draw_circle(at, 1.8 * s, Color(1.0, 0.2, 0.25, a))
		ci.draw_colored_polygon(PackedVector2Array([at + Vector2(-1.6 * s, 0), at + Vector2(0, -3.6 * s), at + Vector2(1.6 * s, 0)]), Color(1.0, 0.2, 0.25, a))

# Fearsome: dark smoke curling up from below, with a cold violet edge.
static func _dread(ci, rect, t, s):
	_edge_wash(ci, rect, Color(0.08, 0.0, 0.12), 0.75, 0.55)
	var h = rect.size.y
	_wave_band(ci, rect, rect.position.y + h * 0.66, rect.end.y, 6.0 * s, rect.size.x * 0.5, t * 1.1, Color(0.16, 0.02, 0.22, 0.45))
	_wave_band(ci, rect, rect.position.y + h * 0.80, rect.end.y, 4.0 * s, rect.size.x * 0.35, -t * 1.6, Color(0.05, 0.0, 0.08, 0.55))
	_vignette(ci, rect, Color(0.45, 0.1, 0.6), 0.45 + 0.15 * sin(t * 1.5), s)

# Quick Attack and Double Attack: speed lines sliding across the tile.
static func _streaks(ci, rect, t, s, sd, cols):
	for c in range(cols.size()):
		for i in range(4):
			var k = i + c * 4
			var p = fmod(t * (0.9 + 0.4 * _hash01(k, sd)) + _hash01(k + 20, sd), 1.0)
			var y = rect.position.y + rect.size.y * (0.12 + 0.76 * _hash01(k + 50, sd))
			var ln = rect.size.x * (0.25 + 0.15 * _hash01(k + 90, sd))
			var x2 = rect.position.x + (rect.size.x + ln) * p
			var x1 = max(rect.position.x, x2 - ln)
			x2 = min(rect.end.x, x2)
			if x2 > x1:
				var pts = PackedVector2Array([Vector2(x1, y), Vector2(x2, y)])
				ci.draw_polyline_colors(pts, PackedColorArray([Color(cols[c], 0.0), Color(cols[c], 0.75)]), 1.6 * s, true)

# Overwhelm (and Sunder): glowing cracks breaking up from the bottom corners.
static func _cracks(ci, rect, t, s):
	var glow = 0.55 + 0.35 * sin(t * 2.4)
	var col = Color(1.0, 0.55, 0.15)
	for side in [0, 1]:
		var base = Vector2(rect.position.x + (rect.size.x * 0.1 if side == 0 else rect.size.x * 0.9), rect.end.y)
		var dir = 1.0 if side == 0 else -1.0
		var pts = PackedVector2Array([base, base + Vector2(6 * dir, -9) * s, base + Vector2(3 * dir, -15) * s,
			base + Vector2(11 * dir, -22) * s, base + Vector2(9 * dir, -30) * s])
		ci.draw_polyline(pts, Color(col, 0.25 * glow), 4.0 * s, true)
		ci.draw_polyline(pts, Color(1.0, 0.85, 0.5, glow), 1.4 * s, true)
		ci.draw_line(pts[1], pts[1] + Vector2(7 * dir, -2) * s, Color(1.0, 0.8, 0.4, glow * 0.8), 1.0 * s)
		ci.draw_line(pts[3], pts[3] + Vector2(-5 * dir, -4) * s, Color(1.0, 0.8, 0.4, glow * 0.8), 1.0 * s)
	_edge_wash(ci, rect, col, 0.12 * glow, 0.25)

# Corrupted (and Brood): violet veins creeping in from the corners.
static func _veins(ci, rect, t, s):
	var a = 0.5 + 0.3 * sin(t * 1.8)
	var col = Color(0.75, 0.25, 1.0, a)
	for corner in [rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)]:
		var inward = (rect.get_center() - corner).normalized()
		var side_dir = Vector2(-inward.y, inward.x)
		var p = corner
		var pts = PackedVector2Array([p])
		for k in range(4):
			p += inward * 6.0 * s + side_dir * (3.0 if k % 2 == 0 else -3.0) * s
			pts.append(p)
		ci.draw_polyline(pts, col, 1.3 * s, true)
		ci.draw_line(pts[2], pts[2] + side_dir * 6.0 * s, Color(col, a * 0.7), 1.0 * s)

# Spellbound (and Augment): small rune marks orbiting the middle.
static func _runes(ci, rect, t, s):
	var c = rect.get_center()
	var rx = rect.size.x * 0.36
	var ry = rect.size.y * 0.30
	for i in range(5):
		var a = t * 0.8 + TAU * i / 5.0
		var p = c + Vector2(cos(a) * rx, sin(a) * ry)
		var k = 2.6 * s
		var col = Color(0.55, 0.85, 1.0, 0.45 + 0.35 * sin(a))
		ci.draw_line(p + Vector2(-k, -k), p + Vector2(k, k), col, 1.2 * s)
		ci.draw_line(p + Vector2(-k, k), p + Vector2(0, -k), col, 1.2 * s)

# Impact: a bright flare that pulses in the top corners.
static func _impact(ci, rect, t, s):
	var a = 0.5 + 0.4 * sin(t * 3.0)
	for x in [rect.position.x + 0.25 * rect.size.x, rect.end.x - 0.25 * rect.size.x]:
		var c = Vector2(x, rect.position.y + 0.3 * rect.size.y)
		ci.draw_circle(c, 7.0 * s, Color(1.0, 0.4, 0.2, a * 0.3))
		for k in range(4):
			var d = Vector2(cos(PI * k / 4.0), sin(PI * k / 4.0)) * (8.0 if k % 2 == 0 else 5.0) * s
			ci.draw_line(c - d, c + d, Color(1, 0.85, 0.6, a), 1.4 * s)

# Hallowed (and Ascendant, Mantle): warm light falling from above and a soft gold glow round the tile.
static func _halo(ci, rect, t, s):
	_outer_glow(ci, rect, Color(1.0, 0.85, 0.4), 0.55 + 0.25 * sin(t * 1.6), s)
	var c = Vector2(rect.get_center().x, rect.position.y - 4.0 * s)
	var pts = PackedVector2Array()
	for i in range(17):
		var a = PI + PI * i / 16.0
		pts.append(c + Vector2(cos(a) * rect.size.x * 0.2, sin(a) * 4.0 * s))
	ci.draw_polyline(pts, Color(1.0, 0.92, 0.6, 0.85), 2.0 * s, true)

# Ephemeral (and Afterimage): a cold see-through shimmer, with flecks drifting away.
static func _ghost(ci, rect, t, s, sd):
	var flicker = 0.18 + 0.06 * sin(t * 7.0) + 0.04 * sin(t * 13.0)
	ci.draw_rect(rect, Color(0.45, 0.75, 1.0, flicker))
	for i in range(6):
		var p = fmod(t * 0.35 + _hash01(i, sd), 1.0)
		var at = Vector2(rect.position.x + rect.size.x * _hash01(i + 9, sd), rect.position.y + rect.size.y * (0.9 - 0.8 * p))
		ci.draw_rect(Rect2(at, Vector2(2, 2) * s), Color(0.8, 0.95, 1.0, 0.7 * sin(p * PI)))

# Scout: pale green gusts curling across the tile.
static func _wind(ci, rect, t, s, sd):
	for i in range(3):
		var p = fmod(t * 0.45 + _hash01(i, sd), 1.0)
		var y = rect.position.y + rect.size.y * (0.25 + 0.25 * i)
		var pts = PackedVector2Array()
		for k in range(9):
			var f = float(k) / 8.0
			var x = rect.position.x + rect.size.x * (p * 1.3 - 0.3 + f * 0.35)
			pts.append(Vector2(clamp(x, rect.position.x, rect.end.x), y + sin(f * TAU + i) * 3.0 * s))
		ci.draw_polyline(pts, Color(0.75, 1.0, 0.8, 0.55 * sin(p * PI)), 1.5 * s, true)

# Bloom: petals drifting down and swaying.
static func _petals(ci, rect, t, s, sd):
	for i in range(7):
		var p = fmod(t * 0.18 + _hash01(i, sd), 1.0)
		var at = Vector2(rect.position.x + rect.size.x * (0.1 + 0.8 * _hash01(i + 3, sd)) + sin(t * 1.5 + i) * 5.0 * s,
			rect.position.y + 4.0 * s + (rect.size.y - 8.0 * s) * p)
		var a = sin(p * PI) * 0.9
		var ang = t * 2.0 + i
		var d = Vector2(cos(ang), sin(ang)) * 2.8 * s
		var n = Vector2(-d.y, d.x) * 0.5
		ci.draw_colored_polygon(PackedVector2Array([at - d, at + n, at + d, at - n]), Color(1.0, 0.62, 0.8, a))

# Wither: the colour drains from the bottom, with dry cracks.
static func _decay(ci, rect, s, sd):
	_edge_wash(ci, rect, Color(0.32, 0.26, 0.18), 0.6, 0.5)
	for i in range(3):
		var x = rect.position.x + rect.size.x * (0.2 + 0.3 * i)
		var y = rect.end.y
		var pts = PackedVector2Array([Vector2(x, y)])
		for k in range(3):
			x += (_hash01(i * 3 + k, sd) - 0.5) * 10.0 * s
			y -= 7.0 * s
			pts.append(Vector2(x, y))
		ci.draw_polyline(pts, Color(0.1, 0.07, 0.04, 0.8), 1.2 * s, true)

# Brash: heat shimmering up from the bottom.
static func _heat(ci, rect, t, s):
	_edge_wash(ci, rect, Color(1.0, 0.4, 0.05), 0.35, 0.35)
	_wave_band(ci, rect, rect.position.y + rect.size.y * 0.82, rect.end.y, 3.0 * s, rect.size.x * 0.25, t * 4.0, Color(1.0, 0.6, 0.15, 0.25))

# Deep: dark water swelling at the bottom.
static func _tide(ci, rect, t, s):
	_wave_band(ci, rect, rect.position.y + rect.size.y * 0.72, rect.end.y, 4.0 * s, rect.size.x * 0.55, t * 1.2, Color(0.02, 0.25, 0.35, 0.5))
	_wave_band(ci, rect, rect.position.y + rect.size.y * 0.82, rect.end.y, 3.0 * s, rect.size.x * 0.4, -t * 1.6 + 1.0, Color(0.0, 0.12, 0.2, 0.6))
	var crest = PackedVector2Array()
	for i in range(15):
		var x = rect.position.x + rect.size.x * i / 14.0
		crest.append(Vector2(x, rect.position.y + rect.size.y * 0.72 + sin((x - rect.position.x) / (rect.size.x * 0.55) * TAU + t * 1.2) * 4.0 * s))
	ci.draw_polyline(crest, Color(0.6, 0.95, 1.0, 0.45), 1.2 * s, true)

# Frostbite: an icy wash, frost creeping in from the corners and icicles along the top.
static func _frost(ci, rect, t, s):
	ci.draw_rect(rect, Color(0.55, 0.82, 1.0, 0.28))
	_vignette(ci, rect, Color(0.85, 0.95, 1.0), 0.8, s)
	var n = int(max(4, rect.size.x / (14.0 * s)))
	for i in range(n):
		var x = rect.position.x + rect.size.x * (i + 0.5) / n
		var ln = (5.0 + 4.0 * fposmod(sin(i * 3.7), 1.0)) * s
		ci.draw_colored_polygon(PackedVector2Array([Vector2(x - 2.5 * s, rect.position.y), Vector2(x + 2.5 * s, rect.position.y),
			Vector2(x, rect.position.y + ln)]), Color(0.9, 0.97, 1.0, 0.85))
	for corner in [rect.position + Vector2(8, 10) * s, Vector2(rect.end.x - 8.0 * s, rect.end.y - 8.0 * s)]:
		for k in range(3):
			var a = PI * k / 3.0 + t * 0.2
			var d = Vector2(cos(a), sin(a)) * 6.0 * s
			ci.draw_line(corner - d, corner + d, Color(1, 1, 1, 0.85), 1.2 * s)

# Silenced: a grey hush over the picture and a crossed-out seal in the middle.
static func _hush(ci, rect, s):
	ci.draw_rect(rect, Color(0.25, 0.25, 0.3, 0.5))
	var c = rect.get_center()
	var r = min(rect.size.x, rect.size.y) * 0.18
	ci.draw_circle(c, r, Color(0.05, 0.05, 0.08, 0.6))
	ci.draw_arc(c, r, 0, TAU, 24, Color(0.85, 0.85, 0.9, 0.85), 1.6 * s, true)
	ci.draw_line(c + Vector2(-r, r) * 0.7, c + Vector2(r, -r) * 0.7, Color(0.85, 0.85, 0.9, 0.85), 1.6 * s)

# Titanic: a heavy slate rim with rivets.
static func _stone(ci, rect, s):
	var r = _radius(rect)
	ci.draw_style_box(_box(Color(0, 0, 0, 0), Color("#3b3f4a"), int(round(6.0 * s)), r), rect)
	ci.draw_style_box(_box(Color(0, 0, 0, 0), Color("#8d93a3", 0.8), 1, r), rect.grow(-5.0 * s))
	for c in [rect.position + Vector2(3, 3) * s, Vector2(rect.end.x - 3.0 * s, rect.position.y + 3.0 * s),
			rect.end - Vector2(3, 3) * s, Vector2(rect.position.x + 3.0 * s, rect.end.y - 3.0 * s)]:
		ci.draw_circle(c, 2.0 * s, Color("#b9bfcc"))

# Formidable: a steel-blue rim with a ridge.
static func _bulwark(ci, rect, s):
	var r = _radius(rect)
	ci.draw_style_box(_box(Color(0, 0, 0, 0), Color("#5a7fb0"), int(round(4.0 * s)), r), rect)
	ci.draw_style_box(_box(Color(0, 0, 0, 0), Color("#cfe2ff", 0.7), 1, r), rect.grow(-3.0 * s))

# Thorns: green spikes standing out from the rim.
static func _thorns(ci, rect, s):
	var n = 22
	for i in range(n):
		var f = float(i) / n
		var p = _perimeter_point(rect, f)
		var q = _perimeter_point(rect, f + 0.004)
		var along = (q - p).normalized()
		var out = Vector2(along.y, -along.x)
		ci.draw_colored_polygon(PackedVector2Array([p - along * 2.5 * s, p + out * 5.0 * s, p + along * 2.5 * s]), Color("#5fa64a"))
	ci.draw_style_box(_box(Color(0, 0, 0, 0), Color("#3e7a2c"), int(max(1.0, 2.0 * s)), _radius(rect)), rect)

# Deathless: a bone-white rim that breathes.
static func _bone(ci, rect, t, s):
	var r = _radius(rect)
	var a = 0.55 + 0.3 * sin(t * 1.4)
	ci.draw_style_box(_box(Color(0, 0, 0, 0), Color(0.95, 0.92, 0.82, a), int(max(1.0, 2.0 * s)), r + 2.0 * s), rect.grow(2.0 * s))
	ci.draw_style_box(_box(Color(0, 0, 0, 0), Color(0.95, 0.92, 0.82, a * 0.4), int(max(1.0, 1.0 * s)), r + 5.0 * s), rect.grow(5.0 * s))

# Vulnerable: a red rim and red brackets on the corners, pulsing, like a mark for the enemy's aim.
static func _exposed(ci, rect, t, s):
	var a = 0.55 + 0.35 * sin(t * 3.2)
	var col = Color(1.0, 0.25, 0.22, a)
	ci.draw_style_box(_box(Color(0, 0, 0, 0), Color(col, a * 0.8), int(max(1.0, 1.5 * s)), _radius(rect)), rect.grow(-2.0 * s))
	var arm = min(rect.size.x, rect.size.y) * 0.2
	var r = rect.grow(3.0 * s)
	for c in [[r.position, Vector2(1, 1)], [Vector2(r.end.x, r.position.y), Vector2(-1, 1)], [r.end, Vector2(-1, -1)], [Vector2(r.position.x, r.end.y), Vector2(1, -1)]]:
		ci.draw_polyline(PackedVector2Array([c[0] + Vector2(c[1].x * arm, 0), c[0], c[0] + Vector2(0, c[1].y * arm)]), col, 2.5 * s, true)

# Immobile and Can't Block: chains crossing the tile.
static func _chains(ci, rect, s):
	var a = rect.position + Vector2(0, rect.size.y * 0.25)
	var b = rect.end - Vector2(0, rect.size.y * 0.25)
	var d = b - a
	var n = int(max(5, d.length() / (9.0 * s)))
	for i in range(n):
		var c = a + d * (i + 0.5) / n
		var ang = d.angle()
		var pts = PackedVector2Array()
		for k in range(13):
			var q = TAU * k / 12.0
			var v = Vector2(cos(q) * 5.0 * s, sin(q) * (2.4 if i % 2 == 0 else 1.0) * s).rotated(ang)
			pts.append(c + v)
		ci.draw_polyline(pts, Color(0.05, 0.05, 0.07, 0.8), 3.0 * s, true)
		ci.draw_polyline(pts, Color(0.72, 0.74, 0.8, 0.95), 1.4 * s, true)

# Challenger (and Rivalry): a red sight turning on the right-hand edge.
static func _reticle(ci, rect, t, s):
	var c = Vector2(rect.end.x - 2.0 * s, rect.get_center().y)
	var r = 7.0 * s
	ci.draw_circle(c, r + 2.0 * s, Color(0, 0, 0, 0.45))
	ci.draw_arc(c, r, 0, TAU, 24, Color(1.0, 0.3, 0.25, 0.95), 1.6 * s, true)
	for k in range(4):
		var a = t * 1.2 + TAU * k / 4.0
		var v = Vector2(cos(a), sin(a))
		ci.draw_line(c + v * r * 0.45, c + v * r * 1.35, Color(1.0, 0.45, 0.35, 0.95), 1.4 * s)
	ci.draw_circle(c, 1.4 * s, Color(1.0, 0.5, 0.4))

# Stunned: little stars wheeling above the tile.
static func _daze(ci, rect, t, s):
	var c = Vector2(rect.get_center().x, rect.position.y + rect.size.y * 0.3)
	for i in range(3):
		var a = t * 2.4 + TAU * i / 3.0
		var p = c + Vector2(cos(a) * rect.size.x * 0.22, sin(a) * 5.0 * s)
		var k = 4.0 * s * (0.8 + 0.2 * sin(a))
		var pts = PackedVector2Array()
		for q in range(8):
			var ang = TAU * q / 8.0 - PI / 2
			pts.append(p + Vector2(cos(ang), sin(ang)) * (k if q % 2 == 0 else k * 0.4))
		ci.draw_colored_polygon(pts, Color(1.0, 0.9, 0.35, 0.95))
