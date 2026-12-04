extends Control
# Drag-and-drop node graph for the studio's constellation and adventure map editors.
# Nodes sit on a grid. Click a node to select it, drag it to move it, double-click an empty cell to add one.
# With linking on (or with a right-click), clicking another node toggles a link from the selected node.
# The canvas only reports what happened through signals; the studio changes the data.
const NodeButton = preload("res://src/ui/node_button.gd")
const UITheme = preload("res://src/ui/ui_theme.gd")

signal node_selected(id)
signal node_moved(id, x, y)
signal link_toggled(from_id, to_id)
signal empty_cell(x, y)

const CELL = Vector2(136, 108)
const PAD = Vector2(18, 14)
const RADIUS = 22.0
const NODE_W = 120.0

var items = []       # [{id, x, y, glyph, caption, sub, start}]
var edges = []       # [[from_id, to_id]]
var selected = ""
var link_mode = false
var origin = Vector2i.ZERO
var span = Vector2i.ONE
var buttons = {}
var drag_id = ""
var drag_from = Vector2.ZERO
var dragging = false
var hover_cell = Vector2i(-999, -999)

func setup(node_items, node_edges, selected_id = "", linking = false):
	items = node_items
	edges = node_edges
	selected = selected_id
	link_mode = linking
	mouse_filter = Control.MOUSE_FILTER_STOP
	var lo = Vector2i(0, 0)
	var hi = Vector2i(0, 0)
	for it in items:
		lo = Vector2i(min(lo.x, int(it["x"])), min(lo.y, int(it["y"])))
		hi = Vector2i(max(hi.x, int(it["x"])), max(hi.y, int(it["y"])))
	origin = lo
	# One spare column and row, so there is always room to drag a node or add one.
	span = hi - lo + Vector2i(2, 2)
	custom_minimum_size = PAD * 2 + Vector2(span) * CELL
	size = custom_minimum_size
	for c in get_children():
		c.queue_free()
	buttons = {}
	for it in items:
		var b = NodeButton.new()
		var state = "current" if it["id"] == selected else ("open" if it.get("start", false) else "done")
		b.setup(it.get("glyph", "battle"), state, it.get("caption", it["id"]), it.get("sub", ""), RADIUS)
		b.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.position = cell_pos(int(it["x"]), int(it["y"]))
		add_child(b)
		buttons[it["id"]] = b
	queue_redraw()
	return self

# Top-left of the node button for a grid cell.
func cell_pos(x, y):
	return PAD + Vector2(x - origin.x, y - origin.y) * CELL + Vector2((CELL.x - NODE_W) / 2, 0)

func center_of(id):
	var b = buttons[id]
	return b.position + Vector2(NODE_W / 2, RADIUS + 6)

func cell_at(p):
	var g = ((p - PAD) / CELL).floor()
	return Vector2i(int(g.x) + origin.x, int(g.y) + origin.y)

func node_at(p):
	for id in buttons:
		if center_of(id).distance_to(p) <= RADIUS + 8:
			return id
	return ""

func occupied(cell, except = ""):
	for it in items:
		if it["id"] != except and int(it["x"]) == cell.x and int(it["y"]) == cell.y:
			return true
	return false

# A finger pressed on a node drags the node, so touch scrolling leaves it alone (TouchInput.scroll_candidates).
func owns_drag(global_pos) -> bool:
	var local = (get_global_transform().affine_inverse() * global_pos) if is_inside_tree() else global_pos - position
	return node_at(local) != ""

# ---------- input ----------
func _accept():
	if is_inside_tree():
		accept_event()

func _gui_input(event):
	if event is InputEventMouseButton:
		_mouse_button(event)
	elif event is InputEventMouseMotion:
		_mouse_motion(event)

func _mouse_button(event):
	var hit = node_at(event.position)
	if event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
		if hit != "" and selected != "" and hit != selected:
			link_toggled.emit(selected, hit)
		_accept()
		return
	if event.button_index != MOUSE_BUTTON_LEFT:
		return
	if event.pressed:
		if hit != "":
			if link_mode and selected != "" and hit != selected:
				link_toggled.emit(selected, hit)
			else:
				drag_id = hit
				drag_from = event.position
				dragging = false
		elif event.double_click:
			var cell = cell_at(event.position)
			if not occupied(cell) and cell.x >= 0 and cell.y >= 0:
				empty_cell.emit(cell.x, cell.y)
		_accept()
	elif drag_id != "":
		var id = drag_id
		drag_id = ""
		if dragging:
			dragging = false
			var cell = cell_at(event.position)
			if occupied(cell, id) or cell.x < 0 or cell.y < 0:
				setup(items, edges, selected, link_mode)   # snap back
			else:
				node_moved.emit(id, cell.x, cell.y)
		else:
			node_selected.emit(id)
		_accept()

func _mouse_motion(event):
	if drag_id != "":
		if not dragging and event.position.distance_to(drag_from) > 6:
			dragging = true
		if dragging:
			buttons[drag_id].position = event.position - Vector2(NODE_W / 2, RADIUS + 6)
			hover_cell = cell_at(event.position)
			queue_redraw()
	elif hover_cell != Vector2i(-999, -999):
		hover_cell = Vector2i(-999, -999)
		queue_redraw()

# Moves a node as a drag would (tests and keyboard use).
func drag_to(id, x, y):
	if occupied(Vector2i(x, y), id) or x < 0 or y < 0:
		return false
	node_moved.emit(id, x, y)
	return true

# ---------- drawing ----------
func _draw():
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.03, 0.10, 0.55))
	draw_rect(Rect2(Vector2.ZERO, size), Color(UITheme.GOLD, 0.18), false, 1.0)
	for gx in range(span.x):
		for gy in range(span.y):
			var c = PAD + Vector2(gx, gy) * CELL + Vector2(CELL.x / 2, RADIUS + 6)
			draw_circle(c, 1.6, Color(0.6, 0.65, 0.9, 0.25))
	if dragging and drag_id != "":
		var hc = PAD + Vector2(hover_cell.x - origin.x, hover_cell.y - origin.y) * CELL
		var ok = not occupied(hover_cell, drag_id) and hover_cell.x >= origin.x and hover_cell.y >= origin.y
		draw_rect(Rect2(hc + Vector2(6, 2), CELL - Vector2(12, 24)), Color(UITheme.GOLD if ok else UITheme.BAD, 0.12))
	for e in edges:
		if not buttons.has(e[0]) or not buttons.has(e[1]):
			continue
		var a = center_of(e[0])
		var b = center_of(e[1])
		if a.distance_to(b) < 1:
			continue
		var dir = (b - a).normalized()
		var hot = e[0] == selected or e[1] == selected
		var col = UITheme.GOLD_BRIGHT if hot else Color(UITheme.GOLD, 0.55)
		var start = a + dir * (RADIUS + 4)
		var tip = b - dir * (RADIUS + 5)
		draw_line(start, tip, Color(0, 0, 0, 0.5), 5.0, true)
		draw_line(start, tip, col, 2.4 if hot else 1.8, true)
		var side = Vector2(-dir.y, dir.x)
		draw_colored_polygon(PackedVector2Array([tip, tip - dir * 10 + side * 5, tip - dir * 10 - side * 5]), col)
