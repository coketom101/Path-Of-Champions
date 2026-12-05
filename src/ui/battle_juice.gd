extends RefCounted
# The bigger battle moments layered on top of battle_fx.gd ("juice"):
#   plan side (pure data, tested): extra(before, after, events, full, out, timing) adds steps to a BattleFx plan:
#     buff/debuff (stat changes), keyword (keywords gained), status (stunned, frostbitten, silenced),
#     bolt (a spell flying from its card to its target), callout (DOUBLE KILL...), combo (cards played this round),
#     finisher (the blow that ends the battle: slow motion, the loser's Nexus shatters) and flawless (won with no
#     Nexus damage taken). danger() says how hard the low-Nexus heartbeat beats.
#   play side (only inside the scene tree): small Controls that draw themselves (no textures, no shaders, no
#     particles nodes), each one tween and freed when done, so phones stay smooth.
# BattleFx.play sets speed/shake/flashes here before it runs a plan (they follow the settings).

const KILL_WORDS = {2: "DOUBLE KILL", 3: "TRIPLE KILL"}   # 4 or more: RAMPAGE
const DANGER_AT = 5         # your Nexus at or below this (or a quarter of its maximum, if more) beats red
const COMBO_MIN = 2         # cards played in a round before the combo counter shows
const SLOW_SCALE = 0.3      # how slow time runs during the finishing blow
const SLOW_SECONDS = 0.7    # for this long (real seconds)
const BOLT_TIME = 0.2       # a spell bolt's flight
const BOLT_COLOURS = {"hurt": Color(1.0, 0.5, 0.2), "heal": Color(0.45, 1.0, 0.55), "buff": Color(1.0, 0.85, 0.35),
	"curse": Color(0.78, 0.45, 1.0), "frost": Color(0.55, 0.85, 1.0), "stun": Color(1.0, 0.95, 0.45), "magic": Color(0.6, 0.75, 1.0)}
const STATUS_TEXT = {"frostbite": ["FROSTBITTEN", Color(0.6, 0.88, 1.0)], "stun": ["STUNNED", Color(1.0, 0.92, 0.4)],
	"silence": ["SILENCED", Color(0.78, 0.8, 0.88)]}
const UITheme = preload("res://src/ui/ui_theme.gd")

static var speed = 1.0
static var shake = true
static var flashes = true

# ---------- plan side ----------

static func kill_word(n) -> String:
	if n < 2:
		return ""
	return KILL_WORDS.get(n, "RAMPAGE")

# 0 while your Nexus is safe; 0.35 to 1 as it nears zero (how strong the red heartbeat at the screen edges is).
static func danger(nexus, max_nexus) -> float:
	var limit = max(DANGER_AT, int(ceil(float(max_nexus) * 0.25)))
	if nexus <= 0 or nexus > limit:
		return 0.0
	return clamp(1.0 - float(nexus - 1) / float(limit), 0.35, 1.0)

# "+2|+1", "-1|+0": a stat change as a chip.
static func stat_text(dp, dh) -> String:
	return "%s%d|%s%d" % ["+" if dp >= 0 else "-", abs(dp), "+" if dh >= 0 else "-", abs(dh)]

# Adds the extra steps to `out` (a BattleFx plan being built). timing: {after_cast, struck, strikes}.
static func extra(before, after, events, full, out, timing):
	var after_cast = float(timing.get("after_cast", 0.0))
	var struck = float(timing.get("struck", 0.0)) if int(timing.get("strikes", 0)) > 0 else 0.0
	var land = max(after_cast, struck)
	var levelled = {}
	var deaths = {}
	for st in out:
		if st["anim"] == "level_up":
			levelled[st["uid"]] = true
		elif st["anim"] == "death":
			deaths[st["uid"]] = float(st["at"])
	# stat changes, keywords and statuses on units that were already there
	for uid in after["units"]:
		if not before["units"].has(uid) or levelled.has(uid):
			continue
		var was = before["units"][uid]
		var now = after["units"][uid]
		if not was.has("max") or not now.has("max"):
			continue
		var new_status = []
		for st in now.get("status", []):
			if not was.get("status", []).has(st):
				new_status.append(st)
		var dp = int(now["power"]) - int(was["power"])
		var dh = int(now["max"]) - int(was["max"])
		if new_status.has("frostbite") or was.get("status", []).has("frostbite") != now.get("status", []).has("frostbite"):
			dp = 0   # Frostbite sets Power to 0 (or gives it back): its own pop says so
		if dp != 0 or dh != 0:
			var up = dp + dh >= 0 and min(dp, dh) >= 0
			out.append({"anim": "buff" if up or (dp + dh > 0) else "debuff", "at": land, "uid": uid, "power": dp, "health": dh,
				"text": stat_text(dp, dh), "rise": full})
		var gained = []
		for kw in now.get("kw", []):
			if not was.get("kw", []).has(kw):
				gained.append(kw)
		if not gained.is_empty():
			out.append({"anim": "keyword", "at": land + 0.05, "uid": uid, "ids": gained.slice(0, 2), "punch": full})
		for st in new_status:
			if STATUS_TEXT.has(st):
				out.append({"anim": "status", "at": land, "uid": uid, "what": st})
	# spells fly from their card to their target (full effects)
	if full:
		var casts = out.filter(func(s): return s["anim"] == "cast")
		var k = 0
		for e in events:
			if e.get("t") != "cast":
				continue
			var cast_at = float(casts[k]["at"]) if k < casts.size() else 0.0
			k += 1
			var t = e.get("target", -1)
			if typeof(t) != TYPE_INT or t < 0:
				continue
			var unit = after["units"].get(t, before["units"].get(t, {}))
			if unit.is_empty():
				continue
			out.append({"anim": "bolt", "at": cast_at + 0.12, "uid": t, "side": int(e.get("p", 0)),
				"kind": bolt_kind(out, t)})
	# several enemies falling in one move: a callout
	var fallen = 0
	var last = 0.0
	for uid in before["units"]:
		if before["units"][uid]["side"] == 1 and deaths.has(uid):
			fallen += 1
			last = max(last, deaths[uid])
	if fallen >= 2:
		out.append({"anim": "callout", "at": last + 0.15, "text": kill_word(fallen), "n": fallen, "punch": full})
	# your cards played this round: a combo counter from the second one on
	if int(after.get("round", 0)) == int(before.get("round", 0)) and int(after.get("played", 0)) > int(before.get("played", 0)) \
			and int(after.get("played", 0)) >= COMBO_MIN:
		out.append({"anim": "combo", "at": 0.05, "n": int(after["played"]), "punch": full})
	# the blow that ends the battle
	if after.get("over", false) and not before.get("over", false) and int(after.get("winner", -1)) in [0, 1]:
		var winner = int(after["winner"])
		var loser = 1 - winner
		# as the last blow on the loser's Nexus lands (or once everything else has, for other kinds of win)
		var at = -1.0
		for st in out:
			if st["anim"] == "nexus_hit" and st["side"] == loser:
				at = max(at, float(st["at"]))
		if at < 0.0:
			at = land
		var flawless = winner == 0 and int(after.get("lost", [0, 0])[0]) == 0
		out.append({"anim": "finisher", "at": at, "loser": loser, "win": winner == 0, "slow": full, "flawless": flawless})
		if flawless:
			out.append({"anim": "flawless", "at": at + 0.9, "punch": full})

# What a spell did to its target, for the bolt's colour.
static func bolt_kind(steps, uid) -> String:
	var kind = "magic"
	for st in steps:
		if st.get("uid", -2) != uid:
			continue
		match st["anim"]:
			"hit", "death":
				return "hurt"
			"heal":
				kind = "heal" if kind == "magic" else kind
			"buff":
				kind = "buff" if kind in ["magic", "heal"] else kind
			"debuff":
				kind = "curse"
			"status":
				kind = "frost" if st["what"] == "frostbite" else ("stun" if st["what"] == "stun" else "curse")
	return kind

static func duration_of(anim) -> float:
	return {"finisher": 1.7, "flawless": 1.4, "callout": 1.1, "combo": 0.9, "keyword": 1.0, "bolt": 0.5, "zap": 0.5}.get(anim, 0.5)

# ---------- play side ----------

static func _tw(node) -> Tween:
	var t = node.create_tween()
	t.set_speed_scale(clamp(speed, 0.25, 8.0))
	return t

static func _local(layer, global_pos) -> Vector2:
	return global_pos - layer.get_global_rect().position

# A light streak behind an attacker as it lunges (the line it charges along).
static func streak(layer, from, to, at, color):
	var s = Streak.new()
	s.a = _local(layer, from)
	s.b = _local(layer, from.lerp(to, 0.8))
	s.color = color
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	s.modulate.a = 0.0
	layer.add_child(s)
	var t = _tw(s)
	t.tween_interval(at)
	t.tween_property(s, "modulate:a", 1.0, 0.04)
	t.tween_property(s, "grow", 1.0, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	t.tween_property(s, "modulate:a", 0.0, 0.25)
	t.tween_callback(s.queue_free)

class Streak extends Control:
	var a = Vector2.ZERO
	var b = Vector2.ZERO
	var color = Color.WHITE
	var grow = 0.0:
		set(v):
			grow = v
			queue_redraw()

	func _draw():
		var end = a.lerp(b, max(0.05, grow))
		var dir = end - a
		if dir.length() < 2.0:
			return
		var n = dir.normalized().orthogonal()
		# a tapering wedge of light, bright at the head, with a white core
		for i in range(3):
			var w = [10.0, 5.0, 2.0][i]
			var c = [Color(color, 0.18), Color(color, 0.45), Color(1, 1, 1, 0.85)][i]
			draw_colored_polygon(PackedVector2Array([a, end + n * w, end - n * w]), c)
		draw_circle(end, 5.0, Color(1, 1, 1, 0.8))

# A spell flying from its card in the middle of the table to its target, bursting where it lands.
static func bolt(layer, from, to, at, color, flight = BOLT_TIME):
	var b = Bolt.new()
	b.a = _local(layer, from)
	b.b = _local(layer, to)
	b.color = color
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.modulate.a = 0.0
	layer.add_child(b)
	var t = _tw(b)
	t.tween_interval(at)
	t.tween_property(b, "modulate:a", 1.0, 0.03)
	t.tween_property(b, "t", 1.0, flight).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	t.tween_property(b, "modulate:a", 0.0, 0.08)
	t.tween_callback(b.queue_free)
	ring(layer, to, color, at + flight, 1.1)

# A Volley's Spectral Blade: a sword of light that flies point first from its card into its target in `flight`
# seconds, leaves a fading wake, and cuts a bright slash where it lands. One self-drawing Control and one ring.
static func blade(layer, from, to, at, flight, color):
	var b = Blade.new()
	b.a = _local(layer, from)
	b.b = _local(layer, to)
	b.color = color
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.modulate.a = 0.0
	layer.add_child(b)
	var t = _tw(b)
	t.tween_interval(at)
	t.tween_property(b, "modulate:a", 1.0, 0.02)
	t.tween_property(b, "t", 1.0, flight).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.tween_property(b, "cut", 1.0, 0.1).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	t.tween_property(b, "modulate:a", 0.0, 0.22)
	t.tween_callback(b.queue_free)
	ring(layer, to, color, at + flight, 0.9)

class Blade extends Control:
	var a = Vector2.ZERO
	var b = Vector2.ZERO
	var color = Color.WHITE
	var t = 0.0:
		set(v):
			t = v
			queue_redraw()
	var cut = 0.0:      # the slash where it lands, opening once the blade arrives
		set(v):
			cut = v
			queue_redraw()

	func _draw():
		var dir = b - a
		if dir.length() < 2.0:
			return
		var d = dir.normalized()
		var n = d.orthogonal()
		var head = a.lerp(b, t)
		# the wake: a tapering wedge of light from where it was launched to the blade's hilt
		var tail = a.lerp(head, 0.35)
		draw_colored_polygon(PackedVector2Array([tail, head - d * 20.0 + n * 6.0, head - d * 20.0 - n * 6.0]), Color(color, 0.25))
		draw_colored_polygon(PackedVector2Array([a.lerp(head, 0.7), head - d * 20.0 + n * 2.5, head - d * 20.0 - n * 2.5]), Color(1, 1, 1, 0.45))
		if cut < 1.0:
			# the sword: a glowing blade (point first), a crossguard and a short grip
			var tip = head + d * 26.0
			var base = head - d * 18.0
			draw_colored_polygon(PackedVector2Array([tip, base + n * 9.0, base - n * 9.0]), Color(color, 0.3))
			draw_colored_polygon(PackedVector2Array([tip, base + n * 4.5, base - n * 4.5]), Color(color.lightened(0.35), 0.95))
			draw_line(base + d * 2.0, tip - d * 4.0, Color(1, 1, 1, 0.95), 1.6)
			draw_line(base + n * 9.0, base - n * 9.0, Color(color.lightened(0.5), 0.95), 3.0)
			draw_line(base, base - d * 9.0, Color(color.darkened(0.2), 0.95), 3.0)
		if cut > 0.0:
			# two crossing cuts of light at the target, growing from the middle
			for k in [-1.0, 1.0]:
				var arm = (d + n * 0.85 * k).normalized() * 34.0 * cut
				draw_line(b - arm, b + arm, Color(color, 0.5), 7.0)
				draw_line(b - arm, b + arm, Color(1, 1, 1, 0.95), 2.5)

class Bolt extends Control:
	var a = Vector2.ZERO
	var b = Vector2.ZERO
	var color = Color.WHITE
	var t = 0.0:
		set(v):
			t = v
			queue_redraw()

	func _at(k):
		# a gentle arc: the control point sits off the straight line
		var mid = (a + b) / 2.0 + (b - a).orthogonal().normalized() * min(90.0, (b - a).length() * 0.25)
		return a.lerp(mid, k).lerp(mid.lerp(b, k), k)

	func _draw():
		for i in range(10, 0, -1):
			var k = max(0.0, t - i * 0.035)
			var f = 1.0 - i / 11.0
			draw_circle(_at(k), 3.0 + 7.0 * f, Color(color, 0.12 + 0.35 * f))
		var head = _at(t)
		draw_circle(head, 13.0, Color(color, 0.35))
		draw_circle(head, 8.0, Color(color.lightened(0.4), 0.9))
		draw_circle(head, 4.0, Color(1, 1, 1, 0.95))

# A thin expanding ring (where a bolt lands, where a status takes hold).
static func ring(layer, at_pos, color, at, mul = 1.0):
	var r = Ring.new()
	r.color = color
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.size = Vector2(110, 110) * mul
	r.position = _local(layer, at_pos) - r.size / 2
	r.modulate.a = 0.0
	layer.add_child(r)
	var t = _tw(r)
	t.tween_interval(at)
	t.tween_property(r, "modulate:a", 1.0, 0.03)
	t.set_parallel(true)
	t.tween_property(r, "grow", 1.0, 0.32).set_delay(0.03).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	t.tween_property(r, "modulate:a", 0.0, 0.32).set_delay(0.03)
	t.chain().tween_callback(r.queue_free)

class Ring extends Control:
	var color = Color.WHITE
	var grow = 0.0:
		set(v):
			grow = v
			queue_redraw()

	func _draw():
		var c = size / 2
		draw_arc(c, size.x * (0.12 + 0.36 * grow), 0, TAU, 36, Color(color, 0.85), 2.0 + 4.0 * (1.0 - grow), true)
		draw_circle(c, size.x * 0.3 * (1.0 - grow), Color(color, 0.22))

# Sparks where an attacker and its blocker meet.
static func clash(layer, at_pos, at, seed_value):
	if not flashes:
		return
	var s = Sparks.new()
	s.seed_value = seed_value
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	s.size = Vector2(180, 180)
	s.position = _local(layer, at_pos) - s.size / 2
	s.modulate.a = 0.0
	layer.add_child(s)
	var t = _tw(s)
	t.tween_interval(at)
	t.tween_property(s, "modulate:a", 1.0, 0.02)
	t.tween_property(s, "t", 1.0, 0.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	t.tween_callback(s.queue_free)

class Sparks extends Control:
	var seed_value = 0
	var t = 0.0:
		set(v):
			t = v
			queue_redraw()

	func _draw():
		var c = size / 2
		var rng = RandomNumberGenerator.new()
		rng.seed = int(seed_value) * 7919 + 13
		# a four-pointed star flash that shrinks away
		var star = 34.0 * (1.0 - t)
		if star > 1.0:
			for d in [Vector2(1, 0), Vector2(0, 1)]:
				draw_colored_polygon(PackedVector2Array([c - d * star * 1.6, c + d.orthogonal() * star * 0.18, c + d * star * 1.6, c - d.orthogonal() * star * 0.18]),
					Color(1.0, 0.97, 0.85, 0.9 * (1.0 - t)))
			draw_circle(c, star * 0.4, Color(1, 0.9, 0.6, 0.6 * (1.0 - t)))
		for i in range(14):
			var ang = rng.randf() * TAU
			var spd = rng.randf_range(40.0, 85.0)
			var d = Vector2(cos(ang), sin(ang))
			var p0 = c + d * spd * t
			var p1 = c + d * spd * max(0.0, t - 0.18)
			draw_line(p1, p0 + Vector2(0, 10.0 * t * t), Color(1.0, 0.75 + 0.2 * rng.randf(), 0.35, 1.0 - t), 2.0, true)

# A dying unit breaks into shards and embers (full effects).
static func shatter(layer, rect, color, at, seed_value, mul = 1.0):
	var s = Shards.new()
	s.seed_value = seed_value
	s.color = color
	s.mul = mul
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	s.size = rect.size * 2.2
	s.position = _local(layer, rect.get_center()) - s.size / 2
	s.modulate.a = 0.0
	layer.add_child(s)
	var t = _tw(s)
	t.tween_interval(at)
	t.tween_property(s, "modulate:a", 1.0, 0.02)
	t.tween_property(s, "t", 1.0, 0.75 * clamp(mul, 1.0, 1.6)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	t.tween_callback(s.queue_free)

class Shards extends Control:
	var seed_value = 0
	var color = Color.WHITE
	var mul = 1.0
	var t = 0.0:
		set(v):
			t = v
			queue_redraw()

	func _draw():
		var c = size / 2
		var rng = RandomNumberGenerator.new()
		rng.seed = int(seed_value) * 104729 + 7
		var fade = 1.0 - t
		var half = size / 4.4
		# shards of the card: thin dark slivers with a lit edge, flung out and falling
		for i in range(int(10 * mul)):
			var start = c + Vector2(rng.randf_range(-half.x, half.x), rng.randf_range(-half.y, half.y))
			var vel = (start - c).normalized() * rng.randf_range(60.0, 140.0) * mul + Vector2(0, -rng.randf_range(10.0, 50.0))
			var p = start + vel * t + Vector2(0, 160.0 * t * t)
			var rot = rng.randf_range(-6.0, 6.0) * t + rng.randf() * TAU
			var r = rng.randf_range(6.0, 14.0) * mul
			var pts = PackedVector2Array()
			for k in range(3):
				var a = rot + k * TAU / 3.0 + rng.randf_range(-0.4, 0.4)
				pts.append(p + Vector2(cos(a), sin(a)) * r * (1.0 if k != 1 else 0.45))
			draw_colored_polygon(pts, Color(0.1, 0.11, 0.16, 0.9 * fade))
			pts.append(pts[0])
			draw_polyline(pts, Color(color, 0.9 * fade), 1.5, true)
		# embers rising
		for i in range(int(14 * mul)):
			var p = c + Vector2(rng.randf_range(-half.x, half.x), rng.randf_range(-half.y, half.y) * 0.6)
			p += Vector2(rng.randf_range(-20.0, 20.0) * t, -rng.randf_range(30.0, 90.0) * t)
			draw_circle(p, rng.randf_range(1.5, 3.2) * (1.0 - t * 0.5), Color(color.lightened(0.35), fade * rng.randf_range(0.5, 1.0)))

# A stat change: chevrons rising (buff) or sinking (debuff) through the unit.
static func rise(w, color, at, up):
	var r = Rise.new()
	r.color = color
	r.up = up
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.size = w.size
	r.modulate.a = 0.0
	w.add_child(r)
	var t = _tw(r)
	t.tween_interval(at)
	t.tween_property(r, "modulate:a", 1.0, 0.05)
	t.tween_property(r, "t", 1.0, 0.6)
	t.tween_callback(r.queue_free)

class Rise extends Control:
	var color = Color.WHITE
	var up = true
	var t = 0.0:
		set(v):
			t = v
			queue_redraw()

	func _draw():
		var fade = sin(t * PI)
		draw_rect(Rect2(Vector2.ZERO, size), Color(color, 0.16 * fade))
		for i in range(3):
			var k = fmod(t * 1.4 + i / 3.0, 1.0)
			var y = size.y * (1.0 - k) if up else size.y * k
			var x = size.x / 2
			var d = -10.0 if up else 10.0
			draw_polyline(PackedVector2Array([Vector2(x - 16, y - d * 0.0), Vector2(x, y + d), Vector2(x + 16, y)]), Color(color, 0.9 * fade), 3.0, true)

# A keyword (or status) just gained: its icon and name pop above the unit.
static func tag(layer, w, text, icon, color, at, punch, slot = 0):
	var p = Tag.new()
	p.text = text
	p.icon = icon
	p.color = color
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.size = Vector2(max(110.0, 26.0 + 9.5 * text.length() + (24.0 if icon != null else 0.0)), 30)
	var top = w.get_global_rect()
	p.position = _local(layer, Vector2(top.get_center().x, top.position.y + 6 + slot * 32)) - Vector2(p.size.x / 2, 0)
	p.pivot_offset = p.size / 2
	p.modulate.a = 0.0
	layer.add_child(p)
	var t = _tw(p)
	t.tween_interval(at + slot * 0.12)
	t.set_parallel(true)
	t.chain().tween_property(p, "modulate:a", 1.0, 0.1)
	if punch:
		p.scale = Vector2(1.6, 1.6)
		t.tween_property(p, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.chain().tween_interval(0.55)
	t.chain().tween_property(p, "modulate:a", 0.0, 0.35)
	t.tween_property(p, "position:y", p.position.y - (24 if punch else 0), 0.35)
	t.chain().tween_callback(p.queue_free)

class Tag extends Control:
	const UITheme = preload("res://src/ui/ui_theme.gd")
	var text = ""
	var icon = null
	var color = Color.WHITE

	func _draw():
		var r = Rect2(Vector2.ZERO, size)
		var sb = StyleBoxFlat.new()
		sb.bg_color = Color(0.03, 0.04, 0.1, 0.92)
		sb.border_color = Color(color, 0.95)
		sb.set_border_width_all(2)
		sb.set_corner_radius_all(int(size.y / 2))
		sb.shadow_color = Color(color, 0.35)
		sb.shadow_size = 8
		draw_style_box(sb, r)
		var x = 12.0
		if icon != null:
			draw_texture_rect(icon, Rect2(8, 3, 24, 24), false)
			x = 36.0
		var font = UITheme.display(800, 2)
		if font == null:
			font = get_theme_default_font()
		var fs = 14
		var tw = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		x = max(x, (size.x - tw) / 2 + (12.0 if icon != null else 0.0))
		draw_string(font, Vector2(x, size.y / 2 + fs * 0.36), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(color.lightened(0.25), 1.0))

# Big words across the table: DOUBLE KILL, COMBO x3, FLAWLESS.
static func callout(layer, text, at_pos, at, color, font_size, punch, sub = "", hold = 0.6):
	var c = Callout.new()
	c.text = text
	c.sub = sub
	c.color = color
	c.font_size = font_size
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.size = Vector2(max(260.0, font_size * 0.75 * text.length() + 60.0), font_size * 1.6 + (22 if sub != "" else 0))
	c.position = _local(layer, at_pos) - c.size / 2
	c.pivot_offset = c.size / 2
	c.modulate.a = 0.0
	layer.add_child(c)
	var t = _tw(c)
	t.tween_interval(at)
	t.set_parallel(true)
	t.chain().tween_property(c, "modulate:a", 1.0, 0.08)
	t.tween_property(c, "sweep", 1.0, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	if punch:
		c.scale = Vector2(1.9, 1.9)
		c.rotation_degrees = -5.0
		t.tween_property(c, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		t.tween_property(c, "rotation_degrees", -2.0, 0.25)
	t.chain().tween_interval(hold)
	t.chain().tween_property(c, "modulate:a", 0.0, 0.3)
	if punch:
		t.tween_property(c, "scale", Vector2(1.12, 1.12), 0.3)
	t.chain().tween_callback(c.queue_free)
	return c

class Callout extends Control:
	const UITheme = preload("res://src/ui/ui_theme.gd")
	var text = ""
	var sub = ""
	var color = Color.WHITE
	var font_size = 44
	var sweep = 0.0:
		set(v):
			sweep = v
			queue_redraw()

	func _draw():
		var font = UITheme.display(900, 4)
		if font == null:
			font = get_theme_default_font()
		var mid = size.x / 2
		var tw = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		var y = font_size * 1.05
		# a glow bar behind the words that sweeps out from the middle
		var half = (tw / 2 + 30) * sweep
		draw_rect(Rect2(mid - half, y - font_size * 0.62, half * 2, font_size * 0.8), Color(0.02, 0.02, 0.06, 0.55))
		draw_line(Vector2(mid - half, y + font_size * 0.22), Vector2(mid + half, y + font_size * 0.22), Color(color, 0.95), 3.0, true)
		draw_string_outline(font, Vector2(mid - tw / 2, y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 10, Color(0, 0, 0, 0.85))
		draw_string(font, Vector2(mid - tw / 2, y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color.lightened(0.15))
		if sub != "":
			var sf = 16
			var sw = font.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, sf).x
			draw_string_outline(font, Vector2(mid - sw / 2, y + 30), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, sf, 6, Color(0, 0, 0, 0.85))
			draw_string(font, Vector2(mid - sw / 2, y + 30), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, sf, Color(1.0, 0.95, 0.8))

# A white or red flash over the whole table.
static func screen_flash(layer, color, at, strength = 0.55):
	if not flashes:
		return
	var f = ColorRect.new()
	f.color = color
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	f.position = -layer.get_global_rect().position
	f.size = layer.get_viewport_rect().size
	f.modulate.a = 0.0
	layer.add_child(f)
	var t = _tw(f)
	t.set_ignore_time_scale(true)   # a flash, not a slow fade, even while the finishing blow slows time
	t.tween_interval(at)
	t.tween_property(f, "modulate:a", strength, 0.04)
	t.tween_property(f, "modulate:a", 0.0, 0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	t.tween_callback(f.queue_free)

# The result banner (VICTORY/DEFEAT) waits until the finishing blow has played out.
static func hold_banner(banner, delay, punch):
	if not is_instance_valid(banner):
		return
	if banner.has_meta("tween"):
		var old = banner.get_meta("tween")
		if old != null and old.is_valid():
			old.kill()
	banner.modulate.a = 0.0
	banner.scale = Vector2(1.6, 1.6) if punch else Vector2.ONE
	var t = _tw(banner)
	t.tween_interval(delay)
	t.set_parallel(true)
	t.chain().tween_property(banner, "modulate:a", 1.0, 0.2)
	t.tween_property(banner, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

# The red heartbeat at the screen edges while your Nexus is low. strength from danger(); beat: pulse (full effects).
class Danger extends Control:
	var strength = 0.5
	var beat = true

	func start():
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		modulate.a = 0.75
		if beat:
			var t = create_tween().set_loops()
			# lub-dub, then a rest; quicker as the Nexus nears zero
			var gap = lerp(0.9, 0.35, strength)
			t.tween_property(self, "modulate:a", 1.0, 0.08)
			t.tween_property(self, "modulate:a", 0.55, 0.14)
			t.tween_property(self, "modulate:a", 0.95, 0.08)
			t.tween_property(self, "modulate:a", 0.45, 0.3)
			t.tween_interval(gap)

	func _draw():
		var w = size.x
		var h = size.y
		var d = lerp(50.0, 120.0, strength)
		var a = lerp(0.16, 0.38, strength)
		var red = Color(0.75, 0.02, 0.05, a)
		var clear = Color(0.75, 0.02, 0.05, 0.0)
		# four edge bands that fade towards the middle (vertex colours: one draw call each, cheap on phones)
		draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(w, 0), Vector2(w - d, d), Vector2(d, d)]), PackedColorArray([red, red, clear, clear]))
		draw_polygon(PackedVector2Array([Vector2(0, h), Vector2(d, h - d), Vector2(w - d, h - d), Vector2(w, h)]), PackedColorArray([red, clear, clear, red]))
		draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(d, d), Vector2(d, h - d), Vector2(0, h)]), PackedColorArray([red, clear, clear, red]))
		draw_polygon(PackedVector2Array([Vector2(w, 0), Vector2(w, h), Vector2(w - d, h - d), Vector2(w - d, d)]), PackedColorArray([red, red, clear, clear]))

# Sounds for blows after the first: the first hit, death and Nexus boom play straight away (main._sounds_from_changes),
# later ones play when they land. Returns [[at, name], ...] (at most 8, the same sound never twice within 0.08 s).
static func sound_times(steps) -> Array:
	var out = []
	var names = {"hit": "hit", "nexus_hit": "nexus", "death": "death", "clash": "block", "finisher": "nexus", "flawless": "reward"}
	for st in steps:
		var name = names.get(st["anim"], "")
		var at = float(st.get("at", 0.0))
		if name == "" or (at < 0.2 and st["anim"] != "finisher" and st["anim"] != "flawless"):
			continue
		var dup = false
		for o in out:
			if o[1] == name and abs(o[0] - at) < 0.08:
				dup = true
		if not dup:
			out.append([at, name])
	out.sort_custom(func(x, y): return x[0] < y[0])
	return out.slice(0, 8)

static func schedule_sounds(steps, host, sfx):
	if not sfx.is_valid() or not is_instance_valid(host):
		return
	for st in sound_times(steps):
		var t = _tw(host)
		t.tween_interval(st[0])
		var name = st[1]
		t.tween_callback(func(): sfx.call(name))
