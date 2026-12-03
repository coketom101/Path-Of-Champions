extends RefCounted
# Adventure screens: map, rewards, shop, healer, events and the end of a run.
# Like the combat screen, these only read the run state and call AdventureRun methods.
const CardView = preload("res://src/ui/card_view.gd")
const MapView = preload("res://src/ui/map_view.gd")
const NODE_SIZE = Vector2(140, 64)
const COLUMN_GAP = 154
const ROW_GAP = 130
const NODE_LABELS = {"encounter": "Battle", "elite": "Elite battle", "boss": "BOSS", "shop": "Shop",
	"healer": "Healer", "card": "Card reward", "power": "Power reward", "relic": "Relic", "gold": "Gold", "event": "Event"}
const NODE_COLORS = {"encounter": "unit", "elite": "champion", "boss": "champion", "shop": "equipment",
	"healer": "equipment", "card": "spell", "power": "spell", "relic": "champion", "gold": "landmark", "event": "landmark"}

var ui
var detail_label

func _init(main_ui):
	ui = main_ui

func run():
	return ui.run

func db():
	return ui.db

# ---------- shared layout ----------
# Returns [main column, sidebar] with the run summary and the deck in the sidebar.
func _layout(title):
	ui._clear_screen()
	var columns = HBoxContainer.new()
	columns.add_theme_constant_override("separation", 14)
	ui.screen_root.add_child(columns)
	var main = VBoxContainer.new()
	main.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main.add_theme_constant_override("separation", 10)
	columns.add_child(main)
	var side = VBoxContainer.new()
	side.custom_minimum_size.x = 300
	columns.add_child(side)
	var s = run().state
	ui._add_label(main, "%s   -   %s" % [run().adventure()["name"], title], 22, ui.PROMPT_COLOR)
	ui._add_label(main, "Nexus %d/%d    |    Gold %d    |    Deck %d cards    |    Powers %d" % [s["nexus"],
		s["max_nexus"], s["gold"], s["deck"].size(), s["powers"].size()])
	if ui.message != "":
		ui._add_label(main, ui.message, 15, ui.PROMPT_COLOR)
	_build_sidebar(side)
	return [main, side]

func _build_sidebar(side):
	var s = run().state
	ui._add_label(side, "DETAILS", 13, ui.DIM_COLOR)
	detail_label = ui._add_label(side, "Hover over anything to see its details.", 13)
	detail_label.custom_minimum_size.y = 120
	ui._add_label(side, "POWERS AND RELICS", 13, ui.DIM_COLOR)
	if s["powers"].is_empty() and s.get("relics", []).is_empty():
		ui._add_label(side, "(none yet)", 13, ui.DIM_COLOR)
	for id in s["powers"] + s.get("relics", []):
		var p = db().ability_source(id)
		ui._add_label(side, "%s (%s): %s" % [p["name"], p.get("rarity", "common"), p["text"]], 13)
	ui._add_label(side, "DECK", 13, ui.DIM_COLOR)
	var scroll = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	side.add_child(scroll)
	ui._add_label(scroll, CardView.join_lines(deck_summary()), 13).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if not run().is_over():
		ui._add_button(side, "Save and quit to menu", ui.show_menu)

func deck_summary():
	var counts = {}
	for id in run().state["deck"]:
		counts[id] = counts.get(id, 0) + 1
	var ids = counts.keys()
	ids.sort_custom(func(a, b): return [db().cards[a]["cost"], db().cards[a]["name"]] < [db().cards[b]["cost"], db().cards[b]["name"]])
	var out = []
	for id in ids:
		out.append("%dx %s (%d)" % [counts[id], db().cards[id]["name"], db().cards[id]["cost"]])
	return out

func _detail(text):
	if is_instance_valid(detail_label):
		detail_label.text = text

func _hover(control, text):
	control.mouse_entered.connect(_detail.bind(text))

# ---------- map ----------
func show_map():
	var parts = _layout("Map")
	var main = parts[0]
	var open = run().available_nodes()
	ui._add_label(main, "Choose your next stop (green border)." if not open.is_empty() else "", 16, ui.PROMPT_COLOR)
	var scroll = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main.add_child(scroll)
	var view = MapView.new()
	scroll.add_child(view)
	var nodes = run().adventure()["nodes"]
	var extent = Vector2.ZERO
	var centers = {}
	for n in nodes:
		var pos = Vector2(10 + int(n["x"]) * COLUMN_GAP, 10 + int(n["y"]) * ROW_GAP)
		centers[n["id"]] = pos + NODE_SIZE / 2
		extent = extent.max(pos + NODE_SIZE + Vector2(10, 10))
	view.custom_minimum_size = extent
	var done = run().state["completed"]
	for n in nodes:
		for nxt in n["next"]:
			var travelled = done.has(n["id"]) and (done.has(nxt) or open.has(nxt))
			var color = Color(0.85, 0.7, 0.35) if travelled else Color(0.35, 0.32, 0.42)
			view.lines.append([centers[n["id"]], centers[nxt], color, 3.0 if travelled else 2.0])
	for n in nodes:
		var b = Button.new()
		b.text = "%s\n%s" % [NODE_LABELS.get(n["type"], n["type"]), n.get("name", "")]
		b.position = centers[n["id"]] - NODE_SIZE / 2
		b.size = NODE_SIZE
		b.add_theme_font_size_override("font_size", 13)
		var mark = "playable" if open.has(n["id"]) else ("committed" if done.has(n["id"]) else "none")
		CardView.style(b, NODE_COLORS.get(n["type"], "unit"), mark)
		if not open.has(n["id"]):
			b.modulate = Color(0.75, 0.75, 0.8) if not done.has(n["id"]) else Color(0.95, 0.9, 0.8)
		b.pressed.connect(_on_node.bind(n["id"]))
		_hover(b, node_details(n))
		view.add_child(b)
	view.queue_redraw()
	ui.render_count += 1

func node_details(n):
	var lines = ["%s: %s" % [NODE_LABELS.get(n["type"], n["type"]), n.get("name", "")]]
	if n.get("description", "") != "":
		lines.append(n["description"])
	if n["type"] in ["encounter", "elite", "boss"]:
		var foe = n["enemy"]
		var deck_name = db().decks[foe["deck"]]["name"] if foe.has("deck") else "custom deck"
		lines.append("Enemy: %s, Nexus %d" % [deck_name, int(foe.get("nexus", 20))])
		for pw in foe.get("powers", []):
			lines.append("Enemy power: %s - %s" % [db().powers[pw]["name"], db().powers[pw]["text"]])
	if n["type"] == "healer":
		lines.append("Heals %d Nexus health." % int(n.get("heal", run().adventure().get("healer_amount", 8))))
	var r = n.get("reward", {})
	var bits = []
	if r.has("gold"):
		bits.append("%d gold" % int(r["gold"]))
	if r.get("choose", "") != "":
		bits.append("choose a " + r["choose"])
	if not bits.is_empty():
		lines.append("Reward: " + ", ".join(PackedStringArray(bits)))
	return CardView.join_lines(lines)

func _on_node(id):
	if not run().available_nodes().has(id):
		ui.message = "You can't go there now. Pick a stop with a green border."
		show_map()
		return
	ui.message = ""
	run().enter(id)
	ui.save_run()
	ui.show_run()

# ---------- reward choice ----------
func show_reward():
	var offer = run().state["offer"]
	var parts = _layout("Reward")
	var main = parts[0]
	var is_card = offer["kind"] == "card"
	var prompts = {"card": "Choose a card to add to your deck.", "power": "Choose a power for the rest of this adventure.",
		"relic": "Choose a relic. It goes to your inventory when the adventure ends."}
	ui._add_label(main, prompts.get(offer["kind"], "Choose a reward."), 18, ui.PROMPT_COLOR)
	var row = HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	main.add_child(row)
	for i in range(offer["options"].size()):
		var id = offer["options"][i]
		var info = ui._card_info(id) if is_card else power_info(id)
		var detail = CardView.card_info(db(), id) if is_card else power_face(id)
		var b = ui._card_widget(row, info, "playable", Vector2(180, 250), false, _on_reward.bind(i), detail)
		_hover(b, detail)
	ui._add_button(main, "Skip", _on_reward.bind(-1))
	ui.render_count += 1

func power_info(id):
	var p = db().ability_source(id)
	return {"id": id, "name": p["name"], "kind": "champion" if p.get("rarity", "") in ["epic", "legendary"] else "spell",
		"type": "power", "text": p["text"], "subtitle": p.get("rarity", "common").capitalize() + (" relic" if db().relics.has(id) else " power")}

func power_face(id):
	var p = db().ability_source(id)
	return "%s\n%s power\n\n%s" % [p["name"], p.get("rarity", "common").capitalize(), p["text"]]

func _on_reward(i):
	run().choose_reward(i)
	ui.save_run()
	ui.show_run()

# ---------- shop ----------
func show_shop():
	var offer = run().state["offer"]
	var parts = _layout("Shop")
	var main = parts[0]
	ui._add_label(main, "Buy cards and powers with gold. You may also remove one card from your deck.", 16, ui.PROMPT_COLOR)
	var row = HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	main.add_child(row)
	for i in range(offer["items"].size()):
		var item = offer["items"][i]
		var why = run().why_cannot_buy(i)
		var price = "SOLD" if item["sold"] else "%d gold" % item["price"]
		var is_card = item["kind"] == "card"
		var info = ui._card_info(item["id"]) if is_card else power_info(item["id"])
		var detail = CardView.card_info(db(), item["id"]) if is_card else power_face(item["id"])
		var col = VBoxContainer.new()
		row.add_child(col)
		var b = ui._card_widget(col, info, "playable" if why == "" else "none", Vector2(150, 210), false, _on_buy.bind(i), detail)
		_hover(b, detail)
		var tag = ui._add_label(col, price, 15, ui.PROMPT_COLOR)
		tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		if why != "":
			b.dim = true
	var removed = offer["removed"]
	ui._add_label(main, "Card removal: already used here." if removed else
		"Remove a card for %d gold (click one below):" % offer["removal_price"], 15)
	if not removed:
		var flow = HFlowContainer.new()
		flow.size_flags_vertical = Control.SIZE_EXPAND_FILL
		main.add_child(flow)
		var shown = {}
		var deck = run().state["deck"]
		for i in range(deck.size()):
			if shown.has(deck[i]):
				continue
			shown[deck[i]] = true
			var b = ui._add_button(flow, "%s (%dx)" % [db().cards[deck[i]]["name"], deck.count(deck[i])], _on_remove.bind(i))
			b.disabled = run().why_cannot_remove(i) != ""
			_hover(b, CardView.card_info(db(), deck[i]))
	ui._add_button(main, "Leave shop", _on_leave)
	ui.render_count += 1

func _on_buy(i):
	var why = run().why_cannot_buy(i)
	ui.message = why
	if why == "":
		run().buy(i)
		ui.save_run()
	show_shop()

func _on_remove(i):
	var why = run().why_cannot_remove(i)
	ui.message = why
	if why == "":
		run().remove_card(i)
		ui.save_run()
	show_shop()

func _on_leave():
	ui.message = ""
	run().leave()
	ui.save_run()
	ui.show_run()

# ---------- healer ----------
func show_healer():
	var parts = _layout("Healer")
	var main = parts[0]
	var amount = run().heal_amount()
	ui._add_label(main, run().current_node().get("name", "Healer"), 18, ui.PROMPT_COLOR)
	ui._add_label(main, "Rest here to restore up to %d Nexus health." % amount)
	ui._add_button(main, "Rest (heal %d)" % amount, _on_heal)
	ui.render_count += 1

func _on_heal():
	run().use_healer()
	ui.save_run()
	ui.show_run()

# ---------- event ----------
func show_event():
	var parts = _layout("Event")
	var main = parts[0]
	var n = run().current_node()
	ui._add_label(main, n.get("name", "Event"), 18, ui.PROMPT_COLOR)
	ui._add_label(main, n["event"].get("text", ""))
	var options = run().event_options()
	for i in range(options.size()):
		var why = run().why_cannot_pick(i)
		var b = ui._add_button(main, options[i]["label"] + ("" if why == "" else "   (" + why + ")"), _on_pick.bind(i))
		b.disabled = why != ""
	ui.render_count += 1

func _on_pick(i):
	run().pick_event(i)
	ui.save_run()
	ui.show_run()

# ---------- end of run ----------
func show_end():
	var won = run().state["status"] == "won"
	var parts = _layout("Victory!" if won else "Defeat")
	var main = parts[0]
	var st = run().state["stats"]
	ui._add_label(main, "You completed the adventure!" if won else "Your adventure has ended.", 20, ui.PROMPT_COLOR)
	ui._add_label(main, "Battles won: %d\nGold earned: %d\nCards added: %d, removed: %d\nPowers gained: %d\nNexus damage taken: %d" % [
		st["wins"], st["gold_earned"], st["cards_added"], st["cards_removed"], st["powers_gained"], st["damage_taken"]])
	var result = run().state.get("result", {})
	var champ = run().state.get("champion_id", "")
	if champ != "" and not result.is_empty():
		var line = "%s gained %d XP." % [db().champions[champ]["name"], int(result["xp"])]
		if not result["levels"].is_empty():
			line += "  Reached level %d!" % int(result["levels"][-1])
			for lvl in result["levels"]:
				for e in ui.progression.rewards_at(champ, int(lvl)):
					line += "\n  Level %d reward: %s" % [int(lvl), e.get("text", "")]
		ui._add_label(main, line, 16, ui.PROMPT_COLOR)
	for rid in run().state.get("relics_found", []):
		ui._add_label(main, "Relic added to your inventory: %s - %s" % [db().relics[rid]["name"], db().relics[rid]["text"]], 15)
	ui._add_button(main, "Back to main menu", ui.end_run)
	ui.render_count += 1
