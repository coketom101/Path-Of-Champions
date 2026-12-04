extends RefCounted
# Battle animations. The combat screen is rebuilt after every move, so animations come from what changed
# between two renders: plan() compares a snapshot of the board before with the battle now (plus the engine's
# fx list of plays, casts and strikes) and returns a list of steps; play() runs them on the new widgets.
# plan() is plain data and tested headless. The "effects" setting picks how much runs:
#   full: everything (lunges, fly-ins, shakes, the cast card); reduced: flashes and fades only; off: nothing.

const STRIKE_GAP = 0.2      # seconds between one strike and the next in a combat
const LUNGE_IN = 0.13       # attacker moving to its target
const LUNGE_OUT = 0.22      # and back
const CAST_GAP = 0.45
const HudWidgets = preload("res://src/ui/hud_widgets.gd")

# What the board looks like now, for the next plan().
static func snapshot(game):
	var units = {}
	for p in range(2):
		var i = 0
		for u in game.players[p]["board"]:
			units[u["uid"]] = {"side": p, "card": u["card"], "health": game.health_of(u), "slot": i}
			i += 1
	return {"units": units, "nexus": [game.players[0]["nexus"], game.players[1]["nexus"]],
		"round": game.round_num}

# The steps to show for the change from `before` (a snapshot) to `after` (a snapshot), given the engine fx
# entries added in between. Each step: {anim, at (seconds from now), ...}.
static func plan(before, after, events, level):
	if level == "off" or before.is_empty():
		return []
	var full = level == "full"
	var out = []
	var impact = {}        # uid or "nexus0"/"nexus1" -> when it is first struck
	var t = 0.0
	# spells resolving: the card shows in the middle of the table, one after another
	var cast_t = 0.0
	for e in events:
		if e.get("t") == "cast":
			out.append({"anim": "cast", "at": cast_t, "card": e["card"], "side": e["p"]})
			cast_t += CAST_GAP if full else 0.25
	# effects of a spell land once its card has been seen
	var after_cast = 0.3 if cast_t > 0.0 else 0.0
	# strikes in combat: the attacker lunges at its target, the target flashes when hit
	var n = 0
	var prev = {}
	for e in events:
		if e.get("t") != "strike":
			continue
		# a blocker strikes back at the same moment as the attacker strikes it
		var counter = prev.has("dst") and e.has("dst") and prev["dst"] == e["src"] and prev["src"] == e["dst"]
		if counter:
			n -= 1
		var at = n * STRIKE_GAP
		prev = {} if counter else e
		var key = ("nexus%d" % e["nexus"]) if e.has("nexus") else e["dst"]
		if not impact.has(key):
			impact[key] = at + (LUNGE_IN if full else 0.0)
		if full:
			var step = {"anim": "lunge", "at": at, "uid": e["src"]}
			if e.has("nexus"):
				step["nexus"] = e["nexus"]
			else:
				step["target"] = e["dst"]
			out.append(step)
		n += 1
	var struck = n * STRIKE_GAP + (LUNGE_IN if full else 0.0)
	# units: damage, healing, deaths and arrivals
	for uid in after["units"]:
		var now = after["units"][uid]
		if before["units"].has(uid):
			var was = before["units"][uid]["health"]
			if now["health"] < was:
				out.append({"anim": "hit", "at": impact.get(uid, after_cast), "uid": uid, "amount": was - now["health"], "shake": full})
			elif now["health"] > was:
				out.append({"anim": "heal", "at": after_cast, "uid": uid, "amount": now["health"] - was})
		else:
			out.append({"anim": "summon", "at": 0.0, "uid": uid, "side": now["side"], "fly": full})
	for uid in before["units"]:
		if not after["units"].has(uid):
			var was = before["units"][uid]
			out.append({"anim": "death", "at": impact.get(uid, struck if n > 0 else after_cast) + 0.08, "uid": uid,
				"side": was["side"], "card": was["card"], "fall": full})
	# survivors stay where they were until the dead have faded, then slide to their new places
	var settle = 0.0
	for st in out:
		if st["anim"] == "death":
			settle = max(settle, float(st["at"]) + 0.35)
	out.append({"anim": "settle", "at": settle})
	for p in range(2):
		var d = after["nexus"][p] - before["nexus"][p]
		if d < 0:
			out.append({"anim": "nexus_hit", "at": impact.get("nexus%d" % p, after_cast), "side": p, "amount": -d, "shake": full})
		elif d > 0:
			out.append({"anim": "nexus_heal", "at": after_cast, "side": p, "amount": d})
	return out

# How long a plan takes to finish, in seconds.
static func duration(steps):
	var end = 0.0
	for s in steps:
		end = max(end, float(s["at"]) + (1.0 if s["anim"] == "cast" else 0.5))
	return end

# ---------- running a plan on widgets (only inside the scene tree) ----------
# host: a node in the tree to own the tweens; layer: a full-screen Control for ghosts and bursts;
# widgets: uid -> CardWidget now on the board; old_rects: uid -> global Rect2 from the previous render;
# orbs: [your Nexus orb, enemy Nexus orb]; make_card: Callable(card_id, size) -> a CardWidget for ghosts.
static func play(steps, layer, widgets, old_rects, orbs, make_card, center = Vector2.ZERO):
	# first put every survivor back where it was drawn before, so nothing jumps while the dead fade out
	var settle_at = 0.0
	for s in steps:
		if s["anim"] == "settle":
			settle_at = float(s["at"])
	for uid in widgets:
		var w = widgets[uid]
		if is_instance_valid(w) and old_rects.has(uid):
			var shift = old_rects[uid].position - w.get_global_rect().position
			if shift.length() > 2.0:
				var home = w.position
				w.position = home + shift
				var t = w.create_tween()
				t.tween_interval(settle_at)
				t.tween_property(w, "position", home, 0.28).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	for s in steps:
		var a = s["anim"]
		var at = float(s["at"])
		match a:
			"lunge":
				var w = widgets.get(s["uid"])
				var to = Vector2.ZERO
				if s.has("nexus"):
					to = _center_of(orbs[s["nexus"]]) if s["nexus"] < orbs.size() else Vector2.ZERO
				else:
					var tw = widgets.get(s["target"])
					if is_instance_valid(tw):
						to = _center_of(tw)
					elif old_rects.has(s["target"]):
						to = old_rects[s["target"]].get_center()
				if is_instance_valid(w) and to != Vector2.ZERO:
					_lunge(w, to, at)
			"hit":
				var w = widgets.get(s["uid"])
				if is_instance_valid(w):
					_flash(w, Color(1.9, 0.6, 0.55), at)
					_number(w, "-%d" % s["amount"], Color(1.0, 0.4, 0.4), at)
					if s.get("shake", false):
						_shake(w, at)
					_burst(layer, _center_of(w), Color(1.0, 0.45, 0.3), at)
			"heal":
				var w = widgets.get(s["uid"])
				if is_instance_valid(w):
					_flash(w, Color(0.7, 1.6, 0.8), at)
					_number(w, "+%d" % s["amount"], Color(0.5, 1.0, 0.5), at)
			"summon":
				var w = widgets.get(s["uid"])
				if is_instance_valid(w):
					_arrive(w, s["side"], s.get("fly", false), at)
			"death":
				if old_rects.has(s["uid"]) and make_card.is_valid():
					var r = old_rects[s["uid"]]
					var ghost = make_card.call(s["card"], r.size)
					if ghost != null:
						_fall(layer, ghost, r, s.get("fall", false), at)
			"nexus_hit", "nexus_heal":
				var orb = orbs[s["side"]] if s["side"] < orbs.size() else null
				if is_instance_valid(orb):
					var hurt = a == "nexus_hit"
					_flash(orb, Color(1.9, 0.6, 0.55) if hurt else Color(0.7, 1.6, 0.8), at)
					_number(orb, ("-%d" if hurt else "+%d") % s["amount"], Color(1.0, 0.4, 0.4) if hurt else Color(0.5, 1.0, 0.5), at)
					if hurt:
						_burst(layer, _center_of(orb), Color(1.0, 0.35, 0.25), at, 1.4)
			"cast":
				if make_card.is_valid():
					var c = make_card.call(s["card"], Vector2(168, 236))
					if c != null:
						_show_cast(layer, c, s["side"], at, center)

# A damage or healing number rising from a widget, when the hit lands.
static func _number(w, text, color, at):
	var t = w.create_tween()
	t.tween_interval(at)
	t.tween_callback(func():
		var f = HudWidgets.floating(text, color)
		f.position = Vector2(w.size.x / 2 - 14, 0)
		w.add_child(f))

static func _center_of(n):
	return n.get_global_rect().get_center()

static func _lunge(w, to, at):
	var home = w.position
	var reach = (to - _center_of(w)) * 0.6
	if reach.length() > 150:
		reach = reach.normalized() * 150
	w.z_index = 5
	var t = w.create_tween()
	t.tween_interval(at)
	t.tween_property(w, "position", home + reach, LUNGE_IN).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.tween_property(w, "position", home, LUNGE_OUT).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_callback(func(): w.z_index = 0)

static func _flash(w, color, at):
	var base = w.modulate
	var t = w.create_tween()
	t.tween_interval(at)
	t.tween_property(w, "modulate", color, 0.06)
	t.tween_property(w, "modulate", base, 0.3)

static func _shake(w, at):
	var home = w.position
	var t = w.create_tween()
	t.tween_interval(at + 0.02)
	for dx in [7, -6, 4, -2]:
		t.tween_property(w, "position", home + Vector2(dx, 0), 0.04)
	t.tween_property(w, "position", home, 0.05)

static func _arrive(w, side, fly, at):
	var home = w.position
	w.modulate.a = 0.0
	w.pivot_offset = w.size / 2
	var t = w.create_tween()
	t.tween_interval(at)
	if fly:
		w.position = home + Vector2(0, 110 if side == 0 else -110)
		w.scale = Vector2(0.7, 0.7)
		t.set_parallel(true)
		t.tween_property(w, "position", home, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).set_delay(at)
		t.tween_property(w, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).set_delay(at)
		t.tween_property(w, "modulate:a", 1.0, 0.18).set_delay(at)
	else:
		t.tween_property(w, "modulate:a", 1.0, 0.22)

static func _fall(layer, ghost, rect, fall, at):
	ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(ghost)
	ghost.global_position = rect.position
	ghost.size = rect.size
	ghost.pivot_offset = rect.size / 2
	var t = ghost.create_tween()
	t.tween_interval(at)
	t.tween_property(ghost, "modulate", Color(2.0, 0.6, 0.5, 1.0), 0.08)
	t.set_parallel(true)
	t.tween_property(ghost, "modulate", Color(0.4, 0.3, 0.35, 0.0), 0.45).set_delay(0.08)
	if fall:
		t.tween_property(ghost, "scale", Vector2(0.72, 0.72), 0.45).set_delay(0.08).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		t.tween_property(ghost, "rotation_degrees", 9.0, 0.45).set_delay(0.08)
		t.tween_property(ghost, "position:y", ghost.position.y + 26, 0.45).set_delay(0.08)
	t.chain().tween_callback(ghost.queue_free)

static func _show_cast(layer, card, side, at, center):
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(card)
	if center == Vector2.ZERO:
		center = layer.get_viewport_rect().size / 2
	var home = center - card.size / 2
	card.position = home + Vector2(0, -60 if side == 1 else 60)
	card.pivot_offset = card.size / 2
	card.scale = Vector2(0.75, 0.75)
	card.modulate.a = 0.0
	var t = card.create_tween()
	t.tween_interval(at)
	t.set_parallel(true)
	t.tween_property(card, "position", home, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT).set_delay(at)
	t.tween_property(card, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).set_delay(at)
	t.tween_property(card, "modulate:a", 1.0, 0.16).set_delay(at)
	t.chain().tween_interval(0.5)
	t.chain().tween_property(card, "modulate:a", 0.0, 0.25)
	t.chain().tween_callback(card.queue_free)

static func _burst(layer, at_pos, color, delay, size_mul = 1.0):
	var b = Burst.new()
	b.color = color
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.size = Vector2(120, 120) * size_mul
	b.global_position = at_pos - b.size / 2
	b.modulate.a = 0.0
	layer.add_child(b)
	var t = b.create_tween()
	t.tween_interval(delay)
	t.tween_property(b, "modulate:a", 1.0, 0.04)
	t.set_parallel(true)
	t.tween_property(b, "grow", 1.0, 0.35).set_delay(0.04).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	t.tween_property(b, "modulate:a", 0.0, 0.35).set_delay(0.04)
	t.chain().tween_callback(b.queue_free)

# An expanding ring with a soft glow, for hits.
class Burst extends Control:
	var color = Color.WHITE
	var grow = 0.0:
		set(v):
			grow = v
			queue_redraw()

	func _draw():
		var c = size / 2
		var r = size.x * (0.18 + 0.3 * grow)
		draw_circle(c, r * 0.8, Color(color, 0.25 * (1.0 - grow)))
		draw_arc(c, r, 0, TAU, 40, Color(color, 0.9), 3.0 + 3.0 * (1.0 - grow), true)
		for i in range(8):
			var a = TAU * i / 8.0 + 0.3
			var d = Vector2(cos(a), sin(a))
			draw_line(c + d * r * 0.9, c + d * r * (1.15 + 0.25 * grow), Color(color.lightened(0.3), 0.9), 2.0, true)
