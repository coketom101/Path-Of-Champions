extends SceneTree
# Dev tool: opens screens and checks that every list that is longer than its box can be scrolled.
#   xvfb-run -a godot --path . --audio-driver Dummy -s tools/scroll_check.gd -- [width height [touch]] [scenario ...]
# For each screen it reports:
#  - CUT: a control that runs past the bottom or right edge of the window outside any scroll list (unreachable);
#  - SHORT: a scroll list squeezed below 80 pixels tall while its content is longer;
#  - DRAG (touch): a spot in a scroll list where a finger drag does not scroll it, or also taps what is under it;
#  - WHEEL (mouse): a spot where the mouse wheel does not scroll.
# Both are checked with real input events at a grid of spots over each list that is longer than its box.
const TouchInput = preload("res://src/ui/touch_input.gd")
const SCENARIOS = ["menu", "champions", "roster", "constellation", "quests", "adventures", "modes", "adventure_pick",
	"cards", "library", "deckbuilder", "tutorials", "history", "local", "settings", "settings_display",
	"settings_accessibility", "settings_controls", "settings_gameplay", "settings_sound", "packs", "studio",
	"studio_rules", "studio_stars", "studio_map", "studio_rewards", "studio_items", "simulation", "tournament_setup",
	"tournament_bracket", "sandbox_setup", "relic_builds", "map", "reward", "shop", "event", "draft", "replay"]

var ui
var frames = 0
var view = Vector2i(1280, 800)
var touch = false
var list = []
var at = 0
var wait = 0
var problems = 0
var wheel_jobs = []   # [scroll, point, label]
var job = -1
var before = 0

func _initialize():
	var args = OS.get_cmdline_user_args()
	var rest = []
	var nums = []
	for a in args:
		if a.is_valid_int():
			nums.append(int(a))
		elif a == "touch":
			touch = true
		else:
			rest.append(a)
	if nums.size() >= 2:
		view = Vector2i(nums[0], nums[1])
	list = rest if not rest.is_empty() else SCENARIOS
	TouchInput.force = touch
	load("res://src/ui/card_widget.gd").art_budget_usec = 0
	DisplayServer.window_set_size(view)
	if touch:
		root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
		root.content_scale_size = TouchInput.layout_size(view)
	ui = load("res://src/ui/main.tscn").instantiate()
	ui.save_root = "user://scroll_check_profiles"
	root.add_child(ui)

func report(kind, text):
	problems += 1
	print("%-6s %-22s %s" % [kind, list[at], text])

func _all(n, out):
	out.append(n)
	for c in n.get_children():
		_all(c, out)
	return out

func _path(n):
	var parts = []
	var p = n
	while p != null and p != ui and parts.size() < 4:
		parts.push_front(p.get_class() if str(p.name).begins_with("@") else str(p.name))
		p = p.get_parent()
	return "/".join(parts)

# Clip rect of a control: its own rect cut by every clipping ancestor and the window.
func _visible_rect(c):
	var r = c.get_global_rect().intersection(root.get_visible_rect())
	var p = c.get_parent()
	while p != null:
		if p is Control and (p.clip_contents or p is ScrollContainer):
			r = r.intersection(p.get_global_rect())
		p = p.get_parent()
	return r

func _inside_scroll(c):
	var p = c.get_parent()
	while p != null:
		if p is ScrollContainer:
			return true
		p = p.get_parent()
	return false

func _content(sc) -> Variant:
	for k in sc.get_children():
		if k is Control and not (k is ScrollBar):
			return k
	return null

# Would a wheel event at this control be eaten before it reaches `sc`?
func _eats_wheel(c, sc):
	if c == sc:
		return false
	if c is Range or c is ItemList or c is TextEdit or c is Tree:
		return true
	if c is ScrollContainer and c.vertical_scroll_mode != ScrollContainer.SCROLL_MODE_DISABLED and _content(c) != null and _content(c).size.y > c.size.y + 2:
		return true
	if c is RichTextLabel and c.scroll_active and not c.fit_content:
		return true
	if c.mouse_filter == Control.MOUSE_FILTER_STOP and not c.mouse_force_pass_scroll_events:
		return true
	return false

func analyse():
	var vr = root.get_visible_rect()
	wheel_jobs = []
	var nodes = _all(ui, [])
	for n in nodes:
		if not (n is Control) or not n.is_visible_in_tree():
			continue
		if n is ScrollContainer:
			var content = _content(n)
			if content == null:
				continue
			var over_v = n.vertical_scroll_mode != ScrollContainer.SCROLL_MODE_DISABLED and content.size.y > n.size.y + 4
			var over_h = n.horizontal_scroll_mode != ScrollContainer.SCROLL_MODE_DISABLED and content.size.x > n.size.x + 4
			if over_v and n.size.y < 80:
				report("SHORT", "%s is %d px tall for %d px of content" % [_path(n), n.size.y, content.size.y])
			if not over_v and not over_h:
				continue
			var vis = _visible_rect(n)
			if vis.size.x < 4 or vis.size.y < 4:
				continue
			var touch_bad = {}
			var steps = 6
			for ix in range(steps):
				for iy in range(steps):
					var pt = vis.position + Vector2((ix + 0.5) * vis.size.x / steps, (iy + 0.5) * vis.size.y / steps)
					var hit = TouchInput.control_at(ui, pt)
					if hit == null or not (n == hit or n.is_ancestor_of(hit)):
						continue
					var c = hit
					while c != null and c != n:
						if c is Control and c.mouse_filter == Control.MOUSE_FILTER_STOP and not (c is LineEdit or c is TextEdit or c is Range):
							touch_bad[_path(c)] = true
							break
						c = c.get_parent()
					var nested = false   # a spot over an inner list that scrolls up and down itself first (as intended)
					var q = hit.get_parent()
					while q != null and q != n:
						if q is ScrollContainer and TouchInput.scroll_room(q).y > 0:
							nested = true
						q = q.get_parent()
					if over_v and (ix + iy) % 2 == 0 and not nested:
						wheel_jobs.append([n, pt, _path(hit)])
		elif not _inside_scroll(n) and n.get_global_rect().size.x > 0 and n.mouse_filter != Control.MOUSE_FILTER_IGNORE or n is Label:
			if _inside_scroll(n) or ui.screen == "combat":
				continue
			var r = n.get_global_rect()
			var clipped = false
			var p = n.get_parent()
			while p != null:
				if p is Control and p.clip_contents:
					clipped = true
				p = p.get_parent()
			if not clipped and r.size.y > 0 and (r.end.y > vr.end.y + 2 or r.end.x > vr.end.x + 2) and r.position.y < vr.end.y + 400:
				report("CUT", "%s %s runs past the window (%s)" % [n.get_class(), _path(n), r])

func _wheel(layout_pt, pressed):
	var pt = root.get_final_transform() * layout_pt   # events arrive in window pixels
	var m = InputEventMouseMotion.new()
	m.position = pt
	m.global_position = pt
	root.push_input(m)
	var e = InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_WHEEL_DOWN
	e.pressed = pressed
	e.factor = 1.0
	e.position = pt
	e.global_position = pt
	root.push_input(e)

# A finger drag upwards from `layout_pt` (as a phone sends it: screen touches, which Godot also turns into mouse events).
func _drag(layout_pt):
	var xf = root.get_final_transform()
	var t = InputEventScreenTouch.new()
	t.index = 0
	t.position = xf * layout_pt
	t.pressed = true
	Input.parse_input_event(t)
	for i in range(1, 7):
		var d = InputEventScreenDrag.new()
		d.index = 0
		d.position = xf * (layout_pt - Vector2(0, 20 * i))
		d.relative = xf.basis_xform(Vector2(0, -20))
		Input.parse_input_event(d)
	var r = InputEventScreenTouch.new()
	r.index = 0
	r.position = xf * (layout_pt - Vector2(0, 120))
	r.pressed = false
	Input.parse_input_event(r)

var renders = 0
var screen_before = ""

func _process(_d):
	frames += 1
	if frames < wait:
		return false
	if job == -1:
		if at >= list.size():
			print("scroll check: %d problems" % problems)
			quit()
			return false
		if frames == 1:
			wait = 3
			return false
		ui.screenshot_setup(list[at])
		job = -2
		wait = frames + 6
		return false
	if job == -2:
		analyse()
		job = 0
		return false
	if job >= wheel_jobs.size():
		var bad = {}
		for j in wheel_jobs:
			if j.size() > 4 and j[4] != "" and is_instance_valid(j[0]):
				var key = _path(j[0])
				if not bad.has(key):
					bad[key] = {}
				bad[key][j[2] + " (" + j[4] + ")"] = true
		for key in bad:
			report("DRAG" if touch else "WHEEL", "%s: %s" % [key, ", ".join(PackedStringArray(bad[key].keys().slice(0, 3)))])
		job = -1
		at += 1
		return false
	var jb = wheel_jobs[job]
	if not is_instance_valid(jb[0]):
		job = wheel_jobs.size()
		return false
	if jb.size() == 3:
		ui.touch_input._gliding = false
		jb[0].scroll_vertical = 0
		jb.append(0)
		return false
	if jb.size() == 4:
		renders = ui.render_count
		screen_before = ui.screen
		if touch:
			_drag(jb[1])
		else:
			_wheel(jb[1], true)
			_wheel(jb[1], false)
		jb.append("")
		return false
	if jb[0].scroll_vertical <= 0:
		var moved = ui.touch_input.scroll_list
		jb[4] = "did not scroll" + ((", moved " + _path(moved)) if touch and moved != null and is_instance_valid(moved) and moved != jb[0] else "")
	elif ui.render_count != renders or ui.screen != screen_before:
		jb[4] = "the drag also pressed something"
	job += 1
	return false
