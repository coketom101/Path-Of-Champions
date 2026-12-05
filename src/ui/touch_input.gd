extends Node
# Touch support (Android phones and tablets, touch screens). Godot already turns a tap into a mouse click
# (input_devices/pointing/emulate_mouse_from_touch), so buttons, card taps and graph drags work unchanged, and a
# touch also moves the "mouse", so whatever hovering shows appears when a finger lands. This adds the rest:
#  - Long-press: holding a finger still for LONG_PRESS seconds shows what hovering shows (the enlarged card with
#    its keyword boxes in battle, detail panels) plus the control's tooltip, and cancels the tap, so a long-press
#    never plays, selects or buys anything.
#  - Drag to scroll: a finger dragged over any scroll list scrolls it, wherever the drag starts (on a button, a card,
#    the constellation or map picture...), and a flick keeps it gliding. TouchInput does this itself from the
#    touch's mouse events, so no control in the list can swallow the drag (Godot's own touch scrolling stops at
#    the first control that takes the mouse, which made scrolling work on some screens and spots and not others).
#    Once the finger has moved SCROLL_SLOP pixels the press under it is cancelled (Godot's scroll-begin notice),
#    so a drag never taps a button; text boxes, sliders and graph editor nodes (owns_drag) keep their own drags.
#    Buttons and panels inside a ScrollContainer also pass pointer events on (MOUSE_FILTER_PASS).
#  - The Android back gesture closes an open popup or presses the screen's Back button instead of quitting
#    (application/config/quit_on_go_back is off).
#  - Bigger targets: every button is at least MIN_BUTTON_H tall (taller ones, like the main menu's, are unchanged);
#    UITheme.touch also enlarges chips, tabs and Back buttons.
#  - Window fit: the view fills the whole screen (no black bars). The screens are laid out for 1280x800 (some
#    footers sit at fixed spots), so the layout keeps at least that size and only grows along the screen's long side.
const UITheme = preload("res://src/ui/ui_theme.gd")
const LONG_PRESS = 0.45      # seconds a finger must stay down
const MOVE_SLOP = 16.0       # pixels a finger may drift before the press counts as a drag
const BASE_SIZE = Vector2i(1280, 800)   # the layout size the screens are designed for
const MIN_BUTTON_H = 40      # buttons are at least this tall on touch screens (about 33 with a mouse)
const SCROLL_SLOP = 10.0     # pixels a finger moves before a press becomes a scroll
const FLING_DECAY = 0.04     # share of a flick's speed left after one second
const FLING_STOP = 30.0      # pixels per second below which a flick stops

static var force = null      # tests: true / false overrides the detection

var enabled = false
var long_press_time = LONG_PRESS   # Settings > Controls "Long-press time" (settings_model.gd)
var vibrate = true                 # a short buzz when a long-press opens (phones only)
var tip = null               # the tooltip panel shown by a long-press (null when none)
var last_target = null       # the control the last long-press went to (tests read it)
var _layer = null
var _down = false
var _start = Vector2.ZERO
var _held = 0.0
var scroll_list = null       # the scroll list a finger is dragging or a flick is gliding (tests read it)
var _cands = []              # scroll lists under the finger, innermost first
var _scrolling = false
var _scroll_start = Vector2.ZERO
var _scroll_from = Vector2.ZERO
var _vel = Vector2.ZERO
var _last_pos = Vector2.ZERO
var _last_usec = 0
var _gliding = false
var test_under = null        # tests (outside the scene tree): the control a press lands on
var _blocked = ""            # "h" or "v": the control under the finger drags along that axis itself (sliders, text boxes)

static func is_touch() -> bool:
	if force != null:
		return force
	return OS.has_feature("mobile") or DisplayServer.is_touchscreen_available()

func _ready():
	set_process(false)
	configure(is_touch(), long_press_time, vibrate)

# Turns touch support on or off (Settings > Controls "Touch layout") and sets the long-press time and buzz.
func configure(on, press_time = LONG_PRESS, buzz = true):
	long_press_time = clamp(float(press_time), 0.15, 2.0)
	vibrate = bool(buzz)
	if not is_inside_tree():
		enabled = bool(on)
		return
	if bool(on) == enabled and (_layer != null or not enabled):
		return
	enabled = bool(on)
	if not enabled:
		hide_tip()
		_down = false
		set_process(false)
		if get_tree().node_added.is_connected(adapt):
			get_tree().node_added.disconnect(adapt)
		return
	if _layer == null:
		_layer = CanvasLayer.new()
		_layer.layer = 120
		add_child(_layer)
	if not get_tree().node_added.is_connected(adapt):
		get_tree().node_added.connect(adapt)
	_adapt_all(get_tree().root)
	if OS.has_feature("mobile"):
		fit_window(get_window())

# ---------- window fit ----------
# Layout size for a screen (pixels): BASE_SIZE stretched along the screen's long side, never smaller than BASE_SIZE.
static func layout_size(screen) -> Vector2i:
	var w = max(1, screen.x)
	var h = max(1, screen.y)
	var height = BASE_SIZE.y
	var width = int(round(height * float(w) / h))
	if width < BASE_SIZE.x:
		width = BASE_SIZE.x
		height = int(round(width * float(h) / w))
	return Vector2i(width, height)

func fit_window(win):
	var screen = DisplayServer.screen_get_size()
	if screen.x < screen.y:
		screen = Vector2i(screen.y, screen.x)   # the game runs in landscape
	win.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	win.content_scale_size = layout_size(screen)

# ---------- drag to scroll ----------
static func in_scroll(c) -> bool:
	var p = c.get_parent()
	while p != null:
		if p is ScrollContainer:
			return true
		p = p.get_parent()
	return false

# Run on every control as it enters the tree: buttons get a finger-sized minimum height, and buttons and plain
# panels inside a scroll list pass pointer events on, so dragging over them scrolls the list.
func adapt(n):
	if not enabled or not (n is Control):
		return
	if n is BaseButton and n.custom_minimum_size.y < MIN_BUTTON_H:
		n.custom_minimum_size.y = MIN_BUTTON_H
	if (n is OptionButton or n is MenuButton) and in_scroll(n):
		n.action_mode = BaseButton.ACTION_MODE_BUTTON_RELEASE   # opens on lift, so a drag that starts on it can scroll
	if n.mouse_filter != Control.MOUSE_FILTER_STOP:
		return
	if (n is BaseButton or n is PanelContainer or n is Panel) and in_scroll(n):
		n.mouse_filter = Control.MOUSE_FILTER_PASS

func _adapt_all(n):
	adapt(n)
	for c in n.get_children():
		_adapt_all(c)

# ---------- long-press ----------
func _input(event):
	if not enabled:
		return
	if event is InputEventMouse and event.device == InputEvent.DEVICE_ID_EMULATION:
		if touch_scroll(event):
			get_viewport().set_input_as_handled()
		return
	if event is InputEventScreenTouch and event.index == 0:
		if event.pressed:
			hide_tip()
			_down = true
			_start = event.position
			_held = 0.0
			set_process(true)
		else:
			_down = false
			set_process(false)
	elif event is InputEventScreenDrag and event.index == 0 and _down:
		if event.position.distance_to(_start) > MOVE_SLOP:
			_down = false
			set_process(false)
	elif event is InputEventScreenTouch and event.index > 0:
		_down = false   # a second finger: a gesture, not a long-press
		set_process(false)

func _process(delta):
	if _gliding:
		_glide(delta)
	if not _down:
		if not _gliding:
			set_process(false)
		return
	_held += delta
	if _held >= long_press_time:
		_down = false
		set_process(false)
		var c = get_viewport().gui_get_hovered_control()
		if c == null:
			c = control_at(get_tree().root, _start)
		long_press(c, _start)

# ---------- drag to scroll ----------
# Handles the mouse events Godot makes from a finger (device DEVICE_ID_EMULATION). Returns true when the event
# was used for scrolling and must not reach the controls (the finger is dragging a list).
func touch_scroll(event) -> bool:
	if event is InputEventMouseButton:
		if event.button_index != MOUSE_BUTTON_LEFT:
			return false
		if event.pressed:
			_gliding = false
			_scrolling = false
			scroll_list = null
			var under = control_at(get_tree().root, event.position) if is_inside_tree() else test_under
			_cands = scroll_candidates(under, event.position)
			_blocked = blocked_axis(under)
			_scroll_start = event.position
			_last_pos = event.position
			_last_usec = Time.get_ticks_usec()
			_vel = Vector2.ZERO
			return false
		var was = _scrolling
		_scrolling = false
		_cands = []
		if was and is_instance_valid(scroll_list) and _vel.length() > FLING_STOP * 4:
			_gliding = true
			set_process(true)
		return false   # the release goes on: the press it ends was already cancelled when the scroll began
	if not (event is InputEventMouseMotion) or _cands.is_empty():
		return false
	var pos = event.position
	if not _scrolling:
		var moved = pos - _scroll_start
		if moved.length() < SCROLL_SLOP:
			return true   # still a tap: keep tiny jitters from cancelling the press
		scroll_list = pick_scroll(_cands, moved, _blocked)
		if scroll_list == null:
			_cands = []
			return false
		_scrolling = true
		_down = false     # a scroll, not a long-press
		hide_tip()
		scroll_list.propagate_notification(Control.NOTIFICATION_SCROLL_BEGIN)   # cancels the press under the finger
		_scroll_from = Vector2(scroll_list.scroll_horizontal, scroll_list.scroll_vertical)
	if not is_instance_valid(scroll_list):
		_scrolling = false
		_cands = []
		return false
	var target = _scroll_from - (pos - _scroll_start)
	_set_scroll(scroll_list, target)
	var now = Time.get_ticks_usec()
	var dt = max(0.001, (now - _last_usec) / 1000000.0)
	_vel = _vel.lerp(-(pos - _last_pos) / dt, 0.6)
	_last_pos = pos
	_last_usec = now
	return true

static func _set_scroll(sc, at):
	if sc.horizontal_scroll_mode != ScrollContainer.SCROLL_MODE_DISABLED:
		sc.scroll_horizontal = int(round(at.x))
	if sc.vertical_scroll_mode != ScrollContainer.SCROLL_MODE_DISABLED:
		sc.scroll_vertical = int(round(at.y))

func _glide(delta):
	if not is_instance_valid(scroll_list) or _vel.length() < FLING_STOP:
		_gliding = false
		return
	var before = Vector2(scroll_list.scroll_horizontal, scroll_list.scroll_vertical)
	_set_scroll(scroll_list, before + _vel * delta)
	_vel *= pow(FLING_DECAY, delta)
	if Vector2(scroll_list.scroll_horizontal, scroll_list.scroll_vertical) == before:
		_gliding = false   # reached the end of the list

# How far a scroll list can move: Vector2(horizontal, vertical) in pixels (0 when the content fits).
static func scroll_room(sc) -> Vector2:
	var content = null
	for k in sc.get_children():
		if k is Control and not (k is ScrollBar):
			content = k
			break
	if content == null:
		return Vector2.ZERO
	var room = content.size - sc.size
	return Vector2(max(0.0, room.x) if sc.horizontal_scroll_mode != ScrollContainer.SCROLL_MODE_DISABLED else 0.0,
		max(0.0, room.y) if sc.vertical_scroll_mode != ScrollContainer.SCROLL_MODE_DISABLED else 0.0)

# The scroll lists a drag starting on `c` may move, innermost first; empty when the control keeps its own drags
# (text boxes, sliders, a graph editor node under the finger).
static func scroll_candidates(c, pos = Vector2.ZERO) -> Array:
	var out = []
	var n = c
	while n != null:
		if n is Window:
			break
		# A text box scrolls its own lines, and a number box's arrows step while held: those keep their drags. But
		# a text box whose text fits, and the typing part of a number box, have nothing of their own to drag up or
		# down, so the list under them scrolls (a form made mostly of such boxes could not be scrolled by finger).
		if n is TextEdit and text_scrolls(n):
			return []
		if n is SpinBox and not n.get_line_edit().get_global_rect().has_point(pos):
			return []
		if n.has_method("owns_drag") and n.owns_drag(pos):
			return []
		if n is ScrollContainer and scroll_room(n) != Vector2.ZERO:
			out.append(n)
		n = n.get_parent()
	return out

# True when a text box holds more lines than it shows (it scrolls them itself).
static func text_scrolls(box) -> bool:
	return box.get_total_visible_line_count() * box.get_line_height() > box.size.y + 1.0

# "h" when the control under the finger drags sideways itself (a horizontal slider or scroll bar, a text box:
# selecting text), "v" for vertical ones, else "".
static func blocked_axis(c) -> String:
	var n = c
	while n != null and not (n is ScrollContainer) and not (n is Window):
		if n is HSlider or n is HScrollBar or n is LineEdit or n is SpinBox:
			return "h"
		if n is VSlider or n is VScrollBar:
			return "v"
		n = n.get_parent()
	return ""

# The list a drag in direction `moved` scrolls: the innermost that can move that way, else the innermost at all.
# A drag along the axis that the control under the finger uses itself (`blocked`) scrolls nothing.
static func pick_scroll(cands, moved, blocked = "") -> Variant:
	var vertical = abs(moved.y) >= abs(moved.x)
	if blocked == ("v" if vertical else "h"):
		return null
	for sc in cands:
		var room = scroll_room(sc)
		if (vertical and room.y > 0) or (not vertical and room.x > 0):
			return sc
	return cands[0] if not cands.is_empty() else null

# The deepest visible control under `pos` that takes the mouse (drawn last wins), or null.
static func control_at(n, pos) -> Variant:
	var kids = n.get_children()
	for i in range(kids.size() - 1, -1, -1):
		var k = kids[i]
		if k is Window or (k is CanvasItem and not k.visible):
			continue
		var hit = control_at(k, pos)
		if hit != null:
			return hit
	if n is Control and n.is_visible_in_tree() and n.mouse_filter != Control.MOUSE_FILTER_IGNORE and n.get_global_rect().has_point(pos):
		return n
	return null

# What a long-press on `c` does: cancel the tap, run the hover handlers again and show the tooltip.
# Returns the control that took it (null when nothing under the finger reacts to hovering).
func long_press(c, pos = Vector2.ZERO) -> Variant:
	hide_tip()
	var n = c
	while n != null:
		if n is BaseButton:
			n.notification(Control.NOTIFICATION_SCROLL_BEGIN)   # Godot's own "cancel this press" signal
		n = n.get_parent()
	var target = hover_target(c)
	last_target = target
	if target == null:
		return null
	if vibrate and OS.has_feature("mobile"):
		Input.vibrate_handheld(30)
	if target.mouse_entered.get_connections().size() > 0:
		target.mouse_entered.emit()
	if str(target.tooltip_text) != "":
		show_tip(target.tooltip_text, pos)
	return target

# The control a long-press should "hover": `c` or its nearest ancestor with a tooltip or hover handler.
static func hover_target(c) -> Variant:
	var n = c
	while n != null:
		if n is Control and (str(n.tooltip_text) != "" or n.mouse_entered.get_connections().size() > 0):
			return n
		n = n.get_parent()
	return null

func show_tip(text, pos):
	hide_tip()
	if _layer == null:
		_layer = CanvasLayer.new()
		_layer.layer = 120
		add_child(_layer)
	var panel = PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UITheme.box(Color("#0a1230"), UITheme.GOLD_DIM, 1, 6))
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var label = Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = 320
	label.add_theme_font_size_override("font_size", 16)
	label.add_theme_color_override("font_color", UITheme.TEXT)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(label)
	_layer.add_child(panel)
	var view = get_viewport().get_visible_rect().size if is_inside_tree() else Vector2(BASE_SIZE)
	var size = panel.get_combined_minimum_size()
	var at = pos + Vector2(-size.x * 0.5, -size.y - 40)    # above the finger, so the finger doesn't cover it
	if at.y < 8:
		at.y = pos.y + 40
	at.x = clamp(at.x, 8, max(8, view.x - size.x - 8))
	at.y = clamp(at.y, 8, max(8, view.y - size.y - 8))
	panel.position = at
	tip = panel

func hide_tip():
	if tip != null and is_instance_valid(tip):
		tip.queue_free()
	tip = null

# ---------- back gesture ----------
func _notification(what):
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and enabled:
		go_back()

# Closes a tooltip or popup, else presses the screen's Back button. Returns what it did ("" when nothing).
func go_back() -> String:
	if tip != null:
		hide_tip()
		return "tip"
	for w in get_tree().root.get_children():
		if w is Window and w.visible:
			if w is ConfirmationDialog:
				w.get_cancel_button().pressed.emit()
			else:
				w.hide()
			return "popup"
	var b = back_button(get_tree().root)
	if b != null:
		b.pressed.emit()
		return "back"
	return ""

static func is_back_text(t) -> bool:
	var s = str(t).replace("<", "").strip_edges().to_lower()
	return s == "back" or s.begins_with("back to") or s == "main menu"

# The screen's Back button: one styled by UITheme.back() (meta "back"), else a visible button labelled Back.
# The last one in tree order wins (the most recently opened screen or panel).
static func back_button(root) -> Variant:
	var found = [null, null]
	_find_back(root, found)
	return found[0] if found[0] != null else found[1]

static func _find_back(n, found):
	if (n is Window or n is CanvasItem) and not n.visible:
		return   # hidden screens, panels and popups (ancestors are checked on the way down)
	if n is BaseButton and not n.disabled:
		if n.has_meta("back"):
			found[0] = n
		elif n is Button and is_back_text(n.text):
			found[1] = n
	for c in n.get_children():
		_find_back(c, found)
