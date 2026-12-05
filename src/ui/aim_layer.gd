extends Control
# The battle screen's pointer layer: the targeting arrow and drag-to-play.
# - Arrow: while a spell waits for a target, or a chosen attacker (Challenger) or blocker waits for its enemy,
#   a curved arrow runs from that card to the pointer and snaps to valid targets (gold) or turns red over others.
# - Drag: press a hand card and move it. A card without a target follows the pointer and is played when dropped
#   above the hand; a card that needs a target rises in place and aims the arrow, and is played on the target it is
#   dropped on. Dropping anywhere else puts the card back. Clicking still works as before.
# It never changes the battle: the host (main.gd) turns a drop into an action and runs it through _do().
# Host interface: aim_source() -> {"from": Control, "valid": Callable(uid)} or {}; target_widgets (uid -> widget);
# hand_top() -> global y of the hand; drag_plan(i) -> {"targeted": bool, "valid": Callable(uid)} or {};
# drop_zone() -> global Rect2 of your board.

const DRAG_START = 12.0          # pixels the pointer must move before a press becomes a drag
const COL_AIM = Color(0.55, 0.80, 1.0)
const COL_HOT = Color("#f3d48a")
const COL_BAD = Color(1.0, 0.42, 0.38)

var host = null
var pressing = false
var dragging = false
var press_at = Vector2.ZERO
var drag_i = -1
var drag_w = null
var drag_targeted = false
var drag_valid = Callable()
var grab = Vector2.ZERO
var hot_uid = -1          # the valid target under the pointer, or -1
var _phase = 0.0

func _init():
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 40
	set_anchors_preset(Control.PRESET_FULL_RECT)

func _process(delta):
	_phase = fmod(_phase + delta * 1.6, 1.0)
	if host != null:
		host.check_restored_hover()
	if dragging or not _arrow_source().is_empty() or (host != null and (not host.preview.is_empty() or (host.game != null and not host.game.stack.is_empty()))):
		queue_redraw()

# ---------- drag ----------
func press(i, w, pos):
	pressing = true
	dragging = false
	press_at = pos
	drag_i = i
	drag_w = w

func motion(pos):
	if not pressing or not is_instance_valid(drag_w):
		return
	if not dragging:
		if pos.distance_to(press_at) < DRAG_START:
			return
		var plan = host.drag_plan(drag_i) if host != null else {}
		if plan.is_empty():
			pressing = false
			return
		dragging = true
		host._hide_inspect()
		drag_targeted = plan["targeted"]
		drag_valid = plan["valid"]
		drag_w.stop_lift()
		drag_w.held = true
		drag_w.z_index = 30
		drag_w.pivot_offset = drag_w.size / 2
		grab = pos - drag_w.global_position
		var t = drag_w.create_tween().set_parallel(true)
		t.tween_property(drag_w, "rotation_degrees", 0.0, 0.08)
		if drag_targeted:
			# the card rises out of the hand and the arrow takes over
			var home = drag_w.lift_home if drag_w.lift_home != null else drag_w.position
			t.tween_property(drag_w, "position", home + Vector2(0, -44), 0.1).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			t.tween_property(drag_w, "scale", Vector2(1.12, 1.12), 0.1)
			for uid in host.target_widgets:
				var tw = host.target_widgets[uid]
				if is_instance_valid(tw) and drag_valid.call(uid):
					tw.mark = "target"
					tw.queue_redraw()
		else:
			t.tween_property(drag_w, "scale", Vector2(0.92, 0.92), 0.08)
	if dragging and not drag_targeted:
		drag_w.global_position = pos - grab
	queue_redraw()

# Ends a drag. Returns the action to run, or {} when the card goes back.
func release(pos):
	pressing = false
	if not dragging:
		return {}
	dragging = false
	var act = {}
	if drag_targeted:
		var uid = _target_at(pos)
		if uid != -1 and drag_valid.call(uid):
			act = {"type": "play", "player": 0, "index": drag_i, "target": uid}
	elif host != null and pos.y < host.hand_top():
		act = {"type": "play", "player": 0, "index": drag_i}
	if act.is_empty():
		_put_back()
	queue_redraw()
	return act

func over_board(pos):
	return host != null and pos.y < host.hand_top()

func _put_back():
	if not is_instance_valid(drag_w):
		return
	drag_w.held = false
	drag_w.z_index = 0
	var home = drag_w.lift_home if drag_w.lift_home != null else drag_w.position
	var t = drag_w.create_tween().set_parallel(true)
	t.tween_property(drag_w, "position", home, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_property(drag_w, "scale", Vector2.ONE, 0.18)
	t.tween_property(drag_w, "rotation_degrees", drag_w.lift_rot, 0.18)
	if drag_targeted and host != null:
		t.chain().tween_callback(host._refresh)   # clears the target highlights

# ---------- arrow ----------
# {"from": Control, "valid": Callable} for the arrow now, or {}.
func _arrow_source():
	if dragging and drag_targeted and is_instance_valid(drag_w):
		return {"from": drag_w, "valid": drag_valid}
	if dragging or host == null:
		return {}
	var s = host.aim_source()
	if s.is_empty() or not is_instance_valid(s.get("from")):
		return {}
	return s

func _target_at(pos):
	if host == null:
		return -1
	for uid in host.target_widgets:
		var w = host.target_widgets[uid]
		if is_instance_valid(w) and w.is_visible_in_tree() and w.get_global_rect().has_point(pos):
			return uid
	return -1

func _draw():
	_draw_clashes()
	_draw_stack()
	_draw_picks()
	_draw_aim()
	_draw_preview(current_preview())

# The outcome to show now: the card you are aiming or dragging (CombatPreview.predict_play through
# host.play_preview), else the fight you are setting up (host.preview), else nothing.
func current_preview():
	if host == null:
		return {}
	if dragging:
		if drag_targeted:
			return host.play_preview(drag_i, hot_uid) if hot_uid != -1 else {}
		return host.play_preview(drag_i, -1) if over_board(get_global_mouse_position()) else {}
	if host.selected_hand != -1:
		return host.play_preview(host.selected_hand, hot_uid) if hot_uid != -1 else {}
	return host.preview

func _draw_aim():
	var mouse = get_global_mouse_position()
	if dragging and not drag_targeted and host != null:
		var zone = host.drop_zone()
		if zone.size.x > 0:
			var on = over_board(mouse)
			var r = Rect2(zone.position - global_position, zone.size).grow(4)
			var col = COL_HOT if on else COL_AIM
			for i in range(3):
				var box = StyleBoxFlat.new()
				box.draw_center = i == 0
				box.bg_color = Color(col, 0.06 if on else 0.0)
				box.border_color = Color(col, (0.55 if on else 0.18) - i * 0.15)
				box.set_border_width_all(2)
				box.set_corner_radius_all(18 + i * 3)
				box.anti_aliasing = true
				draw_style_box(box, r.grow(i * 4))
	var src = _arrow_source()
	if src.is_empty():
		hot_uid = -1
		return
	var from = src["from"].get_global_rect()
	var a = Vector2(from.get_center().x, from.position.y + min(from.size.y * 0.25, 30.0))
	var b = mouse
	var col = COL_AIM
	hot_uid = -1
	var under = _target_at(mouse)
	if under != -1:
		var tw = host.target_widgets[under]
		if src["valid"].call(under):
			hot_uid = under
			b = tw.get_global_rect().get_center()
			col = COL_HOT
			draw_rect(Rect2(tw.get_global_rect().position - global_position, tw.get_global_rect().size).grow(6), Color(COL_HOT, 0.5), false, 3.0)
		else:
			col = COL_BAD
	_arrow(a - global_position, b - global_position, col)

# ---------- battle lane: a crossed-blades mark between each attacker and its blocker ----------
func _draw_clashes():
	if host == null or host.game == null or not host.has_method("combat_pairs"):
		return
	for p in host.combat_pairs():
		var a = host.unit_widgets.get(p["a"])
		var b = host.unit_widgets.get(p["b"])
		if not is_instance_valid(a) or not is_instance_valid(b):
			continue
		var ra = a.get_global_rect()
		var rb = b.get_global_rect()
		var top = ra if ra.position.y < rb.position.y else rb
		# on the top card's bottom edge, between its stat gems, clear of the prompt line
		var c = Vector2(top.get_center().x, top.end.y + 2) - global_position
		clash_mark(self, c, 15.0)

# Two crossed blades in a gold-rimmed disc.
static func clash_mark(ci, c, s):
	ci.draw_circle(c, s * 1.25, Color(0.05, 0.03, 0.08, 0.92))
	ci.draw_arc(c, s * 1.25, 0, TAU, 32, COL_HOT, 2.0, true)
	var steel = Color(0.92, 0.9, 0.86)
	for d in [Vector2(1, 1), Vector2(-1, 1)]:
		var n = d.normalized()
		ci.draw_line(c - n * s * 0.85, c + n * s * 0.7, steel, 2.5, true)
		var guard = Vector2(-n.y, n.x) * s * 0.32
		var at = c + n * s * 0.45
		ci.draw_line(at - guard, at + guard, COL_HOT, 2.0, true)

# ---------- spell telegraphs: an arrow from each waiting spell to its target ----------
const COL_ENEMY_SPELL = Color(0.82, 0.5, 1.0)

func _draw_stack():
	if host == null or host.game == null or host.game.stack.is_empty():
		return
	var font = ThemeDB.fallback_font
	var top = host.board_rows[1]
	var bottom_y = host.hand_top()
	var i = 0
	for item in host.game.stack:
		# a multi-target spell points at every pick; the name rides on the first arrow
		var aims = item.get("targets", [])
		if aims.size() < 2:
			aims = [item.get("target", -1)]
		var named = false
		for t in aims:
			var tw = host.target_widgets.get(t)
			if not is_instance_valid(tw) or not is_instance_valid(top):
				continue
			var enemy = item["player"] != 0
			var x = top.get_global_rect().get_center().x + (i - (host.game.stack.size() - 1) / 2.0) * 60.0
			var from = Vector2(x, top.get_global_rect().position.y - 18) if enemy else Vector2(x, bottom_y)
			var to = tw.get_global_rect().get_center()
			var col = COL_ENEMY_SPELL if enemy else COL_AIM
			_arrow(from - global_position, to - global_position, col)
			var name = host.db.cards[item["card"]]["name"] if host.db.cards.has(item["card"]) else ""
			if name != "" and not named:
				named = true
				var mid = (from + to) / 2.0 - global_position + Vector2(18, 0)
				_pill(mid, name, col, font)
		i += 1

# ---------- multi-target spells: a numbered gold badge on each target already picked ----------
func _draw_picks():
	if host == null or host.game == null or host.picked_targets.is_empty():
		return
	var font = ThemeDB.fallback_font
	for n in range(host.picked_targets.size()):
		var tw = host.target_widgets.get(host.picked_targets[n])
		if not is_instance_valid(tw):
			continue
		var r = tw.get_global_rect()
		var c = Vector2(r.position.x + 4, r.position.y + 4) - global_position
		draw_circle(c, 15, Color(0.08, 0.06, 0.02, 0.95))
		draw_arc(c, 15, 0, TAU, 32, COL_HOT, 3.0, true)
		draw_string(font, c + Vector2(-5, 6), str(n + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, COL_HOT)

# ---------- combat outcome preview (combat_preview.gd) ----------
const MARK_STEP = 66.0   # between two outcome marks set side by side on a wide lane card
const COL_DIE = Color(1.0, 0.3, 0.28)
const COL_HURT = Color(1.0, 0.62, 0.35)

const COL_HEAL = Color(0.45, 0.95, 0.55)
const COL_BUFF = Color(0.98, 0.85, 0.42)
const COL_STATUS = Color(0.6, 0.82, 1.0)

func _draw_preview(pv):
	if host == null or pv.is_empty():
		return
	var font = ThemeDB.fallback_font
	for uid in pv["units"]:
		var w = host.target_widgets.get(uid)
		if not is_instance_valid(w):
			continue
		var r = w.get_global_rect()
		var c = Vector2(r.get_center().x, r.position.y + r.size.y * 0.36) - global_position
		var marks = marks_for(pv["units"][uid])
		# on a wide lane card the marks sit side by side over the top of the picture, clear of its name and text
		var across = "wide" in w and w.wide and r.size.x >= MARK_STEP * 2.2
		if across:
			c = Vector2(r.get_center().x - MARK_STEP * (marks.size() - 1) / 2.0, r.position.y + r.size.y * 0.3) - global_position
		for mark in marks:
			if mark[0] == "skull":
				_skull(c, 20.0)
			else:
				_pill(c, mark[1], mark[2], font)
			if across:
				c.x += MARK_STEP
			else:
				c.y += 30 if mark[0] == "skull" else 26
	for side in range(2):
		var loss = int(pv["nexus"][side])
		if loss <= 0 or side >= host.nexus_widgets.size() or not is_instance_valid(host.nexus_widgets[side]):
			continue
		var orb = host.nexus_widgets[side].get_global_rect()
		var text = "-%d" % loss
		if pv["mode"] == "attack" and side == 1:
			text += " if unblocked"
		if pv.get("lethal", false) and side == 1:
			text = "LETHAL" + (" if unblocked" if pv["mode"] == "attack" else "")
		var y = orb.end.y + 12 if side == 1 else orb.position.y - 12
		_pill(Vector2(orb.position.x + 44, y) - global_position, text, COL_DIE, font, true)

# The icons for one unit's outcome, top to bottom: ["skull"] or [kind, text, colour].
static func marks_for(o):
	var out = []
	if o.get("dies", false):
		out.append(["skull"])
	elif o.get("gone", false):
		out.append(["gone", "Captured" if o.get("captured", false) else "Leaves", COL_STATUS])
	elif o.get("dmg", 0) > 0:
		out.append(["dmg", "-%d" % o["dmg"], COL_HURT])
	if o.get("dies", false) or o.get("gone", false):
		return out
	if o.get("heal", 0) > 0:
		out.append(["heal", "+%d" % o["heal"], COL_HEAL])
	if o.has("buff"):
		var b = o["buff"]
		out.append(["buff", "%s%d|%s%d" % ["+" if b[0] >= 0 else "", b[0], "+" if b[1] >= 0 else "", b[1]], COL_BUFF if b[0] + b[1] >= 0 else COL_HURT])
	if o.get("stun", false):
		out.append(["stun", "Stunned", COL_STATUS])
	if o.get("frost", false):
		out.append(["frost", "Frozen", COL_STATUS])
	return out

func _pill(c, text, col, font, left = false):
	var fs = 15
	var tw = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var r = Rect2(c - Vector2(tw / 2 + 9, 11), Vector2(tw + 18, 22))
	if left:
		r.position.x = c.x - 34
	var box = StyleBoxFlat.new()
	box.bg_color = Color(0.08, 0.02, 0.03, 0.9)
	box.border_color = col
	box.set_border_width_all(2)
	box.set_corner_radius_all(11)
	box.anti_aliasing = true
	draw_style_box(box, r)
	draw_string(font, Vector2(r.position.x + 9, r.position.y + 16), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col.lightened(0.3))

# A small drawn skull: this unit dies in the fight as it stands.
func _skull(c, s):
	draw_circle(c, s * 1.15, Color(0.08, 0.02, 0.03, 0.88))
	draw_arc(c, s * 1.15, 0, TAU, 32, COL_DIE, 2.0, true)
	var bone = Color(0.96, 0.92, 0.86)
	draw_circle(c + Vector2(0, -s * 0.18), s * 0.62, bone)
	draw_rect(Rect2(c + Vector2(-s * 0.36, s * 0.12), Vector2(s * 0.72, s * 0.42)), bone)
	draw_circle(c + Vector2(-s * 0.25, -s * 0.18), s * 0.18, Color(0.1, 0.02, 0.02))
	draw_circle(c + Vector2(s * 0.25, -s * 0.18), s * 0.18, Color(0.1, 0.02, 0.02))
	for k in range(3):
		var x = -s * 0.24 + k * s * 0.24
		draw_line(c + Vector2(x, s * 0.2), c + Vector2(x, s * 0.52), Color(0.1, 0.02, 0.02), 1.5)

func _arrow(a, b, col):
	var dist = a.distance_to(b)
	if dist < 8.0:
		return
	var ctrl = (a + b) / 2.0 + Vector2(0, -min(170.0, dist * 0.4))
	var pts = PackedVector2Array()
	var n = 28
	for i in range(n + 1):
		var t = float(i) / n
		pts.append(a.lerp(ctrl, t).lerp(ctrl.lerp(b, t), t))
	# stop the line short of the head
	var tip_dir = (pts[n] - pts[n - 2]).normalized()
	var body = pts.slice(0, n - 1)
	draw_polyline(body, Color(col, 0.16), 14.0, true)
	draw_polyline(body, Color(col, 0.35), 7.0, true)
	draw_polyline(body, Color(col.lightened(0.4), 0.95), 3.0, true)
	# light running along the arrow towards the target
	for k in range(4):
		var t = fmod(_phase + k / 4.0, 1.0) * 0.92
		var p = a.lerp(ctrl, t).lerp(ctrl.lerp(b, t), t)
		draw_circle(p, 3.5, Color(1, 1, 1, 0.75 * sin(t * PI)))
	var side = Vector2(-tip_dir.y, tip_dir.x)
	var head = PackedVector2Array([b + tip_dir * 4.0, b - tip_dir * 20.0 + side * 12.0, b - tip_dir * 14.0, b - tip_dir * 20.0 - side * 12.0])
	draw_colored_polygon(head, Color(col.lightened(0.3), 0.95))
	head.append(head[0])
	draw_polyline(head, Color(0, 0, 0, 0.5), 1.5, true)
