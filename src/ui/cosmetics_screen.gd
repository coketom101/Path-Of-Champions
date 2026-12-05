extends RefCounted
# The Cosmetics screen (Quests > Cosmetics): card backs, board themes and Nexus styles, each with a preview drawn
# in code, how to unlock it, and Wear. The rules live in src/progression/cosmetics.gd; main.equip_cosmetic wears one.
const UITheme = preload("res://src/ui/ui_theme.gd")
const Cosmetics = preload("res://src/progression/cosmetics.gd")
const CardWidget = preload("res://src/ui/card_widget.gd")
const HudWidgets = preload("res://src/ui/hud_widgets.gd")

var ui
var fresh = []     # cosmetics unlocked since you last opened the screen (shown as NEW; tests read it)
var tiles = {}     # id -> its Wear button (tests press them)

func _init(main_ui):
	ui = main_ui

func show(page):
	var cos = ui.cosmetics()
	fresh = cos.unseen()
	cos.mark_seen()
	ui.save_profile()
	tiles = {}
	var counts = cos.owned_count()
	ui._add_label(page, "%d of %d unlocked. Achievements unlock new looks; they show in every battle against the AI." % [counts[0], counts[1]], 13, UITheme.DIM)
	var scroll = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	page.add_child(scroll)
	var body = VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 12)
	scroll.add_child(body)
	for slot in Cosmetics.SLOTS:
		UITheme.caption(ui._add_label(body, Cosmetics.SLOT_NAMES[slot].to_upper(), 14))
		var flow = HFlowContainer.new()
		flow.add_theme_constant_override("h_separation", 12)
		flow.add_theme_constant_override("v_separation", 12)
		body.add_child(flow)
		for id in cos.in_slot(slot):
			_tile(flow, cos, id)

func _tile(flow, cos, id):
	var item = cos.items[id]
	var owned = cos.is_owned(id)
	var worn = cos.equipped(item["slot"]) == id
	var panel = PanelContainer.new()
	panel.name = "Cosmetic_" + id
	var sb = UITheme.glass(worn, 10)
	if worn:
		sb.border_color = UITheme.GOLD_BRIGHT
	panel.add_theme_stylebox_override("panel", sb)
	panel.custom_minimum_size = Vector2(196, 0)
	flow.add_child(panel)
	var v = VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	panel.add_child(v)
	var holder = CenterContainer.new()
	holder.custom_minimum_size = Vector2(180, 132)
	v.add_child(holder)
	holder.add_child(preview(item))
	if not owned:
		holder.modulate = Color(0.45, 0.45, 0.5, 1.0)
	var head = HBoxContainer.new()
	v.add_child(head)
	var n = ui._add_label(head, str(item.get("name", id)), 15)
	UITheme.heading(n, 15, UITheme.TEXT if owned else UITheme.DIM, 1, 700)
	n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if fresh.has(id):
		UITheme.heading(ui._add_label(head, "NEW", 11), 11, UITheme.GOLD_BRIGHT, 2, 800)
	var t = ui._add_label(v, str(item.get("text", "")), 12, UITheme.DIM)
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	t.custom_minimum_size.x = 180
	var u = ui._add_label(v, cos.unlock_text(id), 11, UITheme.GOOD if owned else UITheme.FAINT)
	u.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	u.custom_minimum_size.x = 180
	var b = ui._add_button(v, "Wearing" if worn else ("Wear" if owned else "Locked"), wear.bind(id))
	b.disabled = worn or not owned
	if owned and not worn:
		UITheme.primary(b)
	tiles[id] = b

# A preview of a cosmetic, drawn the way the battle draws it.
func preview(item) -> Control:
	var look = item.get("look", {})
	match str(item.get("slot", "")):
		"card_back":
			var w = CardWidget.new()
			w.custom_minimum_size = Vector2(88, 124)
			w.back_override = look
			w.setup({"back": true})
			w.mouse_filter = Control.MOUSE_FILTER_IGNORE
			return w
		"nexus":
			var orb = HudWidgets.nexus(20, 20, false)
			orb.tint = Color(str(look.get("tint", "#ffd27a")))
			orb.shape = str(look.get("shape", "planet"))
			orb.tooltip_text = ""
			return orb
	var board = BoardSwatch.new()
	board.look = look
	board.custom_minimum_size = Vector2(176, 124)
	return board

func wear(id):
	if ui.equip_cosmetic(id):
		ui.message = "Now wearing %s." % str(ui.cosmetics().items[id].get("name", id))
	ui.menus.show_cosmetics()

# A small battle table in a board theme's colours: the two back rows, the lanes and the centre line.
class BoardSwatch extends Control:
	var look = {}

	func _draw():
		var w = size.x
		var h = size.y
		draw_rect(Rect2(0, 0, w, h), Color("#03040c"))
		var bands = [[0.04, 0.26, "foe", true], [0.30, 0.48, "", false], [0.52, 0.70, "", false], [0.74, 0.96, "mine", true]]
		for b in bands:
			var r = Rect2(6, h * b[0], w - 12, h * (b[1] - b[0]))
			if b[3]:
				var fill = Color(Color(str(look.get("back_bg", "#080d24"))), 0.9)
				draw_rect(r, fill)
				draw_rect(r, Color(Color(str(look.get(b[2], "#7387f2"))), 0.8), false, 1.5)
			else:
				draw_rect(r, Color(Color(str(look.get("lane_bg", "#05081a"))), 0.9))
		var line = Color(str(look.get("line", "#c8d6ff")))
		draw_line(Vector2(10, h * 0.5), Vector2(w - 10, h * 0.5), Color(line, 0.85), 1.5)
		for side in [[0.15, "foe"], [0.85, "mine"]]:
			for i in range(3):
				var c = Vector2(w * (0.3 + i * 0.2), h * side[0])
				draw_rect(Rect2(c - Vector2(9, 6), Vector2(18, 12)), Color(Color(str(look.get(side[1], "#7387f2"))), 0.55))
