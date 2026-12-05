extends SceneTree
# Dev tool: opens screens and checks that nothing is cut off and that every list that is longer than its box can be scrolled.
#   xvfb-run -a godot --path . --audio-driver Dummy -s tools/scroll_check.gd -- [width height [touch]] [heavy] [rich] [shots=<dir>] [scenario ...]
# For each screen it reports:
#  - CUT: a control that runs past the bottom or right edge of the window outside any scroll list (unreachable);
#  - SHORT: a scroll list squeezed below 80 pixels tall while its content is longer;
#  - DRAG (touch): a spot in a scroll list where a finger drag does not scroll it, or also taps what is under it;
#  - WHEEL (mouse): a spot where the mouse wheel does not scroll;
#  - TEXT: a label, button or card whose words do not all fit in its box (cut off or squeezed);
#  - CLIP: text or a button partly outside a box that clips it;
#  - WIDE: text or a button that sticks out sideways from a list that only scrolls up and down.
# DRAG and WHEEL are checked with real input events at a grid of spots over each list that is longer than its box.
# "heavy" adds the adventure screens of a late run (HEAVY below: about twenty powers and relics, a 60-card deck,
# four-choice rewards, a full shop, trader, healer, removal, events, the end of the run): the run a player has
# after an hour, which the plain scenarios never showed (0.37: such a run pushed the shop's Leave button off the
# screen). "rich" gives the profile every champion at top level, three of every relic and plenty of every currency
# before each screen. shots=<dir> saves a picture of every screen checked.
const TouchInput = preload("res://src/ui/touch_input.gd")
const SCENARIOS = ["menu", "champions", "champion_gameplan", "relic_picker", "level_rewards", "roster", "roster2", "roster3",
	"roster_stars", "astra_roster", "astra_stars", "constellation", "quests", "cosmetics", "adventures", "adventures2",
	"modes", "adventure_pick", "cards", "cards2", "cards3", "cards_items", "library", "library_detail", "deckbuilder",
	"deckbuilder_edit", "tutorials", "history", "run_history", "run_recap", "local", "codex", "codex_keyword",
	"codex_boss", "codex_beyond", "settings", "settings_display", "settings_accessibility", "settings_controls",
	"settings_gameplay", "settings_sound", "packs", "studio", "studio_rules", "studio_stars", "studio_map",
	"studio_rewards", "studio_items", "simulation", "simulation_all", "tournament_setup", "tournament_bracket",
	"tournament_rr", "sandbox_setup", "relic_builds", "map", "map_crown", "random_map", "reward", "item_reward",
	"support_reward", "midboss_reward", "shop", "event", "support_pick", "revive", "draft", "double_pick",
	"adventure_end", "guided_map", "guided_offer", "guided_reward", "replay", "mulligan", "combat", "choice",
	"victory"]

# Late-run adventure screens ("heavy"): each starts from the map scenario's run, made heavy by _heavy().
const HEAVY = ["heavy_map", "heavy_card", "heavy_power", "heavy_relic", "heavy_item", "heavy_upgrade", "heavy_champion",
	"heavy_loot", "heavy_shop", "heavy_healer", "heavy_removal", "heavy_trader", "heavy_event", "heavy_event2",
	"heavy_defeated", "heavy_won", "heavy_lost", "heavy_reward", "heavy_item_reward", "heavy_support_reward",
	"heavy_midboss_reward", "heavy_draft", "heavy_run_recap"]

var ui
var shots = ""
var rich = false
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
		elif a == "heavy":
			rest.append_array(HEAVY)
		elif a == "rich":
			rich = true
		elif a.begins_with("shots="):
			shots = a.substr(6)
			DirAccess.make_dir_recursive_absolute(shots)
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
	var cuts = 0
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
					# a spot over an inner list that scrolls up and down itself first, or over a drawing board that is
					# dragged about itself (the studio's star and map editors): as intended
					var nested = false
					var q = hit
					while q != null and q != n:
						if q != hit and q is ScrollContainer and TouchInput.scroll_room(q).y > 0:
							nested = true
						if q.has_method("owns_drag"):
							nested = true
						if q is SpinBox and not q.get_line_edit().get_global_rect().has_point(pt):
							nested = true   # a number box's arrows step while held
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
				cuts += 1
				if cuts <= 3:
					report("CUT", "%s %s runs past the window (%s)" % [n.get_class(), _path(n), r])
				else:
					problems += 1
	if cuts > 3:
		print("%-6s %-22s and %d more controls past the window" % ["CUT", list[at], cuts - 3])
	_text_checks(nodes, vr)
	# the whole screen asks for more room than the window has: name what makes it so large
	var need = ui.screen_root.get_combined_minimum_size()
	if need.x > vr.size.x + 2 or need.y > vr.size.y + 2:
		report("OVER", "the screen needs %s and the window is %s: %s" % [need, vr.size, _culprit(ui.screen_root)])
	# OVER: an adventure page that does not fit its screen (it scrolls as a whole: reachable, but it should fit)
	for sc in ui.find_children("PageScroll", "ScrollContainer", true, false):
		var content = _content(sc)
		if sc.is_visible_in_tree() and content != null and (content.size.y > sc.size.y + 2 or content.size.x > sc.size.x + 2):
			report("OVER", "the page needs %s and has %s: %s" % [content.size, sc.size, _culprit(content)])

# The chain of controls whose minimum size makes `node` as large as it is (the largest child at each step).
func _culprit(node) -> String:
	var parts = []
	var at_node = node
	while at_node != null and parts.size() < 12:
		var best = null
		for c in at_node.get_children():
			if c is Control and c.visible and (best == null or c.get_combined_minimum_size().x > best.get_combined_minimum_size().x):
				best = c
		if best == null:
			break
		var words = (" \"%s\"" % str(best.text).left(30)) if (best is Label or best is Button) and str(best.text) != "" else ""
		parts.append("%s%s %s" % [best.get_class() if str(best.name).begins_with("@") else str(best.name), words, best.get_combined_minimum_size()])
		at_node = best
	return " > ".join(PackedStringArray(parts))

# ---------- hidden text ----------
static func _widest_line(font, text, fs) -> float:
	var w = 0.0
	for line in str(text).split("\n"):
		w = max(w, font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x)
	return w

# Text that ends in "..." by design and gives the whole of it on hover or a held finger (itself or the button it is on).
static func _says_it_all(n) -> bool:
	if n.text_overrun_behavior == TextServer.OVERRUN_NO_TRIMMING:
		return false
	var p = n
	for i in range(2):
		if p is Control and str(p.tooltip_text) != "":
			return true
		p = p.get_parent()
	return false

var _told = {}
func _tell(kind, n, text):
	var key = "%s|%s|%s|%s" % [list[at], kind, _path(n), text]
	if not _told.has(key):
		_told[key] = true
		report(kind, "%s %s" % [_path(n), text])

func _text_checks(nodes, vr):
	for n in nodes:
		if not (n is Control) or not n.is_visible_in_tree():
			continue
		var r = n.get_global_rect()
		if r.size.x <= 0 or r.size.y <= 0 or not vr.intersects(r) or n.get_global_transform().get_scale().x < 0.95:
			continue
		var shown = _visible_rect(n)
		if shown.size.x < 2 or shown.size.y < 2:
			continue   # scrolled out of its list
		if n is Label and n.text.strip_edges() != "":
			var font = n.get_theme_font("font")
			var fs = n.get_theme_font_size("font_size")
			if n.autowrap_mode == TextServer.AUTOWRAP_OFF:
				var w = _widest_line(font, n.text, fs)
				if w > n.size.x + 2 and not _says_it_all(n):
					_tell("TEXT", n, "\"%s\" needs %d px, has %d" % [n.text.left(40), w, n.size.x])
			else:
				if n.get_visible_line_count() < n.get_line_count() and (n.max_lines_visible < 0 or n.get_line_count() <= n.max_lines_visible):
					_tell("TEXT", n, "\"%s\" shows %d of %d lines" % [n.text.left(40), n.get_visible_line_count(), n.get_line_count()])
				# a wrapped label squeezed so narrow that single words break
				var longest = 0.0
				for word in n.text.split(" "):
					longest = max(longest, _widest_line(font, word, fs))
				if longest > n.size.x + 2 and n.size.x < 120:
					_tell("TEXT", n, "\"%s\" is squeezed to %d px wide" % [n.text.left(40), n.size.x])
		elif n is Button and str(n.text) != "" and not (n is OptionButton):
			var font = n.get_theme_font("font")
			var fs = n.get_theme_font_size("font_size")
			var box = n.get_theme_stylebox("normal")
			var need = _widest_line(font, n.text, fs) + (box.get_minimum_size().x if box != null else 0.0)
			if n.autowrap_mode == TextServer.AUTOWRAP_OFF and need > n.size.x + 3 and n.icon == null and not _says_it_all(n):
				_tell("TEXT", n, "button \"%s\" needs %d px, has %d" % [n.text.left(40), need, n.size.x])
		elif n is RichTextLabel and not n.scroll_active and not n.fit_content and ui.screen != "combat":
			if n.get_content_height() > n.size.y + 3:
				_tell("TEXT", n, "\"%s\" shows %d of %d px of its text" % [n.get_parsed_text().left(40).replace("\n", " "), n.size.y, n.get_content_height()])
		if not (n is Label or n is BaseButton or n is RichTextLabel):
			continue
		var p = n.get_parent()
		while p != null and p != ui:
			if p is ScrollContainer:
				if p.horizontal_scroll_mode == ScrollContainer.SCROLL_MODE_DISABLED and (r.position.x < p.get_global_rect().position.x - 2 or r.end.x > p.get_global_rect().end.x + 2):
					_tell("WIDE", n, "sticks out of %s sideways (%s in %s)" % [_path(p), r, p.get_global_rect()])
				break
			if p is Control and p.clip_contents:
				# not the map (dragged about) nor the enemy's hand in a battle (card backs peeking over the edge)
				if not p.get_global_rect().grow(2).encloses(r) and not p.has_method("focus_on") and ui.screen != "combat":
					_tell("CLIP", n, "is cut by %s (%s in %s)" % [_path(p), r, p.get_global_rect()])
				break
			p = p.get_parent()

# ---------- a profile that owns everything ("rich") ----------
# Every champion at its top level with all stars, three of every relic and plenty of every currency: the lists a
# long-time player has (relic inventory, level rewards, loadouts), which a fresh profile shows nearly empty.
func _rich_profile():
	var prog = ui.progression
	if prog == null or typeof(ui.profile) != TYPE_DICTIONARY:
		return
	for id in ui.db.champions:
		prog.record(id)["xp"] = prog.total_xp_for_level(id, prog.max_level(id))
	if ui.profile.has("relics"):
		for id in ui.db.relics:
			ui.profile["relics"][id] = max(3, int(ui.profile["relics"].get(id, 0)))
	if not ui.profile.has("settings"):
		ui.profile["settings"] = {}
	ui.profile["settings"]["all_stars"] = true
	for key in ui.profile.get("currencies", {}).keys():
		ui.profile["currencies"][key] = max(50000, int(ui.profile["currencies"][key]))

# ---------- late-run screens ----------
func _heavy():
	var s = ui.run.state
	var n = 0
	for id in ui.db.powers.keys():
		var p = ui.db.powers[id]
		if n < 18 and str(id).begins_with("base:") and str(p.get("text", "")).length() > 70 and not s["powers"].has(id) and p.get("rarity", "") in ["rare", "epic", "legendary"]:
			s["powers"].append(id)
			n += 1
	if not s.has("relics"):
		s["relics"] = []
	for id in ui.db.relics.keys():
		if s["relics"].size() < 5 and str(id).begins_with("base:") and not s["relics"].has(id):
			s["relics"].append(id)
	n = 0
	for id in ui.db.content_card_ids():
		if n < 34 and ui.db.cards[id].get("type", "") == "unit" and not s["deck"].has(id) and str(id).begins_with("base:") and not ui.db.cards[id].get("champion", false):
			s["deck"].append(id)
			n += 1
	s["gold"] = 999

func _nodes_of(type) -> Array:
	return ui.run.adventure()["nodes"].filter(func(x): return x.get("type", "") == type)

func _heavy_screen(kind):
	var base = {"reward": "reward", "item_reward": "item_reward", "support_reward": "support_reward", "midboss_reward": "midboss_reward",
		"draft": "draft", "run_recap": "run_recap", "won": "adventure_end"}
	ui.screenshot_setup(base.get(kind, "map"))
	if ui.run == null:
		return
	ui.profile["settings"]["effects"] = "off"   # no card-flip reveal: the choices are checked as they end up
	_heavy()
	var run = ui.run
	var s = run.state
	match kind:
		"map":
			s["notice"] = "The road behind you closes. A storm is coming over the pass, and whatever waits at the end of it has heard your name."
		"card", "power", "relic", "item", "upgrade", "champion":
			run._grant({"choose": kind, "count": 3 if kind in ["champion", "upgrade"] else 4})
		"loot":
			var loot = ui.db.cards.keys().filter(func(id): return ui.db.cards[id].get("loot", false)).slice(0, 3)
			s["status"] = "reward"
			s["offer"] = {"kind": "loot", "options": loot, "count": 3, "pool": "", "copies": 1}
		"shop":
			s["status"] = "shop"
			s["offer"] = run._make_shop({"cards": 4, "powers": 2, "items": 1, "upgrades": 1})
		"healer":
			var healers = _nodes_of("healer")
			if not healers.is_empty():
				s["node"] = healers[0]["id"]
				s["status"] = "healer"
				s["nexus"] = 3
		"removal":
			s["status"] = "removal"
			s["offer"] = {"left": 1, "removed": 0}
		"trader":
			var traders = _nodes_of("trader")
			if not traders.is_empty():
				s["node"] = traders[0]["id"]
				s["status"] = "trader"
				s["offer"] = run.wayfarers().open_trader(traders[0])
		"event", "event2":
			var events = _nodes_of("event")
			events.sort_custom(func(a, b): return str(a["event"]).length() > str(b["event"]).length())
			if not events.is_empty():
				s["node"] = events[min(events.size() - 1, 0 if kind == "event" else 1)]["id"]
				s["status"] = "event"
		"defeated":
			s["node"] = _nodes_of("encounter")[0]["id"]
			s["status"] = "defeated"
			s["revives"] = 1
		"lost":
			s["status"] = "lost"
	if kind != "run_recap":
		ui.show_run()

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
var settled = -1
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
		if rich:
			_rich_profile()
		if list[at].begins_with("heavy_"):
			_heavy_screen(list[at].trim_prefix("heavy_"))
		else:
			ui.screenshot_setup(list[at])
		job = -2
		wait = frames + 6
		return false
	if job == -2:
		if shots != "":
			root.get_texture().get_image().save_png(shots.path_join("%s.png" % list[at]))
		settled = -1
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
		# Scroll the list back to its top, then let the page settle: rows move under the resting pointer, the
		# game shows what is under it in the Details box, and the box may grow and push the list down a frame
		# later. A spot that is no longer over this list is skipped.
		if settled != job:
			settled = job
			ui.touch_input._gliding = false
			jb[0].scroll_vertical = 0
			wait = frames + 3
			return false
		var still = TouchInput.control_at(ui, jb[1])
		if still == null or not (still == jb[0] or jb[0].is_ancestor_of(still)):
			job += 1
			return false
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
