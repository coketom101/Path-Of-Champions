extends RefCounted
# Main menu, adventure selection, champion collection (levels, rewards, relic loadouts) and single battles.
const UITheme = preload("res://src/ui/ui_theme.gd")
const CardView = preload("res://src/ui/card_view.gd")
const MapView = preload("res://src/ui/map_view.gd")
const CURRENCY_NAMES = {"fragments": "Fragments", "wild_fragments": "Wild fragments", "star_crystals": "Star crystals",
	"nova_crystals": "Nova crystals", "gemstones": "Gemstones", "stardust": "Stardust"}
const RARITY_COLORS = {"common": Color(0.75, 0.78, 0.85), "rare": Color(0.45, 0.70, 1.0), "epic": Color(0.80, 0.50, 1.0),
	"legendary": Color("#e2b85a")}

var ui
var selected_champion = ""

func _init(main_ui):
	ui = main_ui

func db():
	return ui.db

func prog():
	return ui.progression

func _panel(parent, min_size = Vector2.ZERO):
	var p = PanelContainer.new()
	p.custom_minimum_size = min_size
	parent.add_child(p)
	var v = VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	p.add_child(v)
	return v

func _header(title, back = true):
	ui._clear_screen()
	var page = VBoxContainer.new()
	page.add_theme_constant_override("separation", 12)
	ui.screen_root.add_child(page)
	var top = HBoxContainer.new()
	page.add_child(top)
	var t = ui._add_label(top, title, 28, UITheme.GOLD)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if back:
		ui._add_button(top, "Back", ui.show_menu)
	if ui.message != "":
		ui._add_label(page, ui.message, 15, UITheme.GOLD)
	return page

# ---------- main menu ----------
func show_menu():
	ui.screen = "menu"
	ui.run = null
	var page = _header("PATH OF CHAMPIONS", false)
	ui._add_label(page, "Offline Edition  -  a roguelike card adventure", 16, UITheme.DIM)
	var adv = ui.profile["adventures"]
	ui._add_label(page, "Adventures won %d / lost %d     Battles won %d / lost %d     Relics owned %d" % [adv["won"], adv["lost"],
		ui.profile["wins"], ui.profile["losses"], _relic_count()], 14, UITheme.DIM)
	var center = CenterContainer.new()
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(center)
	var col = VBoxContainer.new()
	col.add_theme_constant_override("separation", 14)
	col.custom_minimum_size.x = 520
	center.add_child(col)
	var saved = ui.saves.load_run(ui.PROFILE)
	if saved != null and db().adventures.has(saved.get("adventure", "")):
		var name = db().adventures[saved["adventure"]]["name"]
		var champ = db().cards[saved["champion"]]["name"] if db().cards.has(saved.get("champion", "")) else "?"
		_big(col, "CONTINUE ADVENTURE\n%s as %s  -  Nexus %d/%d, %d gold" % [name, champ, saved["nexus"], saved["max_nexus"],
			saved["gold"]], ui.resume_adventure)
		ui._add_button(col, "Abandon this run", ui.abandon_run)
	else:
		_big(col, "START ADVENTURE\nChoose an adventure and a champion", show_adventures)
	_big(col, "CHAMPIONS & RELICS\nLevels, rewards and relic loadouts", show_champions)
	_big(col, "SINGLE BATTLES\nQuick fights with fixed decks", show_battles)
	_big(col, "CONTENT STUDIO\nMake cards, powers, relics, decks, battles and champions", ui.show_studio)
	if not ui.content_problems.is_empty():
		ui._add_label(col, "%d custom entr%s left out because of problems. Open the studio to fix them." % [ui.content_problems.size(),
			"y" if ui.content_problems.size() == 1 else "ies"], 13, UITheme.GOLD)
	ui._add_label(page, "All cards, champions and art are original placeholders.", 12, UITheme.DIM)
	ui.render_count += 1

func _big(parent, text, callback):
	var b = ui._add_button(parent, text, callback)
	b.custom_minimum_size = Vector2(520, 74)
	b.add_theme_font_size_override("font_size", 17)
	return b

func _relic_count():
	var n = 0
	for id in ui.profile["relics"]:
		n += int(ui.profile["relics"][id])
	return n

# ---------- adventure selection ----------
func show_adventures():
	ui.screen = "adventures"
	var page = _header("Choose an adventure")
	var ids = db().adventures.keys()
	ids.sort()
	for id in ids:
		var adv = db().adventures[id]
		var box = _panel(page)
		var stars = ""
		for i in range(int(adv.get("difficulty", 1))):
			stars += "*"
		ui._add_label(box, "%s   %s" % [adv["name"], stars], 20, UITheme.GOLD)
		ui._add_label(box, adv.get("description", ""), 14)
		var done = int(ui.profile["adventures"]["completed"].get(id, 0))
		ui._add_label(box, "Completed %d time(s)." % done if done > 0 else "Not completed yet.", 13, UITheme.DIM)
		var row = HFlowContainer.new()
		row.add_theme_constant_override("h_separation", 10)
		box.add_child(row)
		for champ in adv["champions"]:
			var why = prog().why_locked(champ)
			var c = db().champions[champ]
			var b = ui._add_button(row, "%s\nLevel %d%s" % [c["name"], prog().level(champ), "" if why == "" else "  -  " + why],
				ui.start_adventure.bind(id, champ))
			b.custom_minimum_size = Vector2(250, 56)
			b.disabled = why != ""
	ui.render_count += 1

# ---------- champions ----------
func show_champions(champ_id = ""):
	ui.screen = "champions"
	if champ_id != "":
		selected_champion = champ_id
	if selected_champion == "" or not db().champions.has(selected_champion):
		selected_champion = db().champions.keys()[0]
	var page = _header("Champions & relics")
	var cols = HBoxContainer.new()
	cols.add_theme_constant_override("separation", 14)
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(cols)
	var list = _panel(cols, Vector2(260, 0))
	ids_sorted(list)
	var scroll = ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	cols.add_child(scroll)
	var detail = VBoxContainer.new()
	detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail.add_theme_constant_override("separation", 10)
	scroll.add_child(detail)
	_champion_detail(detail, selected_champion)
	ui.render_count += 1

func ids_sorted(list):
	ui._add_label(list, "ROSTER", 13, UITheme.DIM)
	for id in db().champions:
		var c = db().champions[id]
		var why = prog().why_locked(id)
		var b = ui._add_button(list, "%s\nLevel %d%s" % [c["name"], prog().level(id), "" if why == "" else "  (locked)"], show_champions.bind(id))
		b.custom_minimum_size = Vector2(240, 54)
		if id == selected_champion:
			b.add_theme_stylebox_override("normal", UITheme.box(UITheme.PANEL_LIGHT, UITheme.GOLD, 2))

func _champion_detail(box, id):
	var c = db().champions[id]
	var top = _panel(box)
	ui._add_label(top, c["name"], 24, UITheme.GOLD)
	ui._add_label(top, "%s  -  %s" % [c.get("region", ""), c.get("description", "")], 14, UITheme.DIM)
	var why = prog().why_locked(id)
	if why != "":
		ui._add_label(top, "LOCKED: " + why, 15, UITheme.GOLD)
	var lvl = prog().level(id)
	var xp = prog().xp_progress(id)
	ui._add_label(top, "Level %d / %d" % [lvl, prog().max_level(id)] + ("" if xp[1] == 0 else "   -   %d / %d XP to next level" % [xp[0], xp[1]]), 16)
	var bar = ProgressBar.new()
	bar.max_value = max(1, xp[1])
	bar.value = xp[0] if xp[1] > 0 else 1
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(0, 12)
	top.add_child(bar)
	var stars_row = HBoxContainer.new()
	stars_row.add_theme_constant_override("separation", 10)
	top.add_child(stars_row)
	var star_text = ""
	for i in range(6):
		star_text += "*" if i < prog().stars(id) else "."
	ui._add_label(stars_row, "Stars  %s   (%d fragments)" % [star_text, prog().currency(prog().currency_key(id, "fragments"))], 16, UITheme.GOLD)
	ui._add_button(stars_row, "Open constellation", show_constellation.bind(id))
	ui._add_label(top, "Champion card:\n" + CardView.card_info(db(), c["card"]), 13)
	# Relic loadout
	var relics = _panel(box)
	ui._add_label(relics, "RELIC SLOTS", 13, UITheme.DIM)
	var slots = prog().loadout(id)
	for i in range(slots.size()):
		var row = HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		relics.add_child(row)
		ui._add_label(row, "Slot %d" % (i + 1), 14).custom_minimum_size.x = 60
		var pick = OptionButton.new()
		pick.custom_minimum_size.x = 320
		pick.add_item("(empty)")
		pick.set_item_metadata(0, "")
		var options = [""]
		for rid in _relic_ids():
			if rid != slots[i] and prog().why_cannot_equip(id, i, rid) != "":
				continue
			pick.add_item("%s (%s)" % [db().relics[rid]["name"], db().relics[rid].get("rarity", "common")])
			pick.set_item_metadata(pick.item_count - 1, rid)
			options.append(rid)
		pick.select(max(0, options.find(slots[i])))
		pick.item_selected.connect(_on_relic_picked.bind(id, i, pick))
		row.add_child(pick)
		if slots[i] != "":
			ui._add_label(row, db().relics[slots[i]]["text"], 13).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var total_slots = 3
	if slots.size() < total_slots:
		ui._add_label(relics, "More slots unlock at higher levels.", 13, UITheme.DIM)
	# Inventory
	var inv = _panel(box)
	ui._add_label(inv, "RELIC INVENTORY", 13, UITheme.DIM)
	if _relic_ids().is_empty():
		ui._add_label(inv, "No relics yet. Bosses and some rewards give relics; champion levels unlock signature relics.", 13)
	for rid in _relic_ids():
		var r = db().relics[rid]
		var l = ui._add_label(inv, "%s x%d  (%s)  -  %s" % [r["name"], int(ui.profile["relics"].get(rid, 0)), r.get("rarity", "common"), r["text"]], 13)
		l.add_theme_color_override("font_color", RARITY_COLORS.get(r.get("rarity", "common"), UITheme.TEXT))
	# Level rewards
	var rew = _panel(box)
	ui._add_label(rew, "LEVEL REWARDS", 13, UITheme.DIM)
	for e in prog().all_rewards(id):
		var got = int(e["level"]) <= lvl
		ui._add_label(rew, "%s Level %d: %s" % ["[x]" if got else "[ ]", int(e["level"]), e.get("text", str(e["reward"]))], 13,
			UITheme.TEXT if got else UITheme.DIM)
	var b = prog().start_bonuses(id)
	ui._add_label(rew, "Current adventure bonuses: +%d Nexus, +%d gold, +%d healing, %d relic slot(s)." % [b["max_nexus"],
		b["start_gold"], b["heal_bonus"], b["relic_slots"]], 13, UITheme.GOLD)
	# Starting deck
	var deck = _panel(box)
	ui._add_label(deck, "STARTING DECK", 13, UITheme.DIM)
	var counts = {}
	for cid in db().deck_list(c["starter_deck"]) + b["cards"]:
		counts[cid] = counts.get(cid, 0) + 1
	var lines = []
	for cid in counts:
		lines.append("%dx %s (%d)" % [counts[cid], db().cards[cid]["name"], db().cards[cid]["cost"]])
	ui._add_label(deck, CardView.join_lines(lines), 13)

func _relic_ids():
	var out = []
	for rid in db().relics:
		if int(ui.profile["relics"].get(rid, 0)) > 0 or ui.profile.get("sandbox", false):
			out.append(rid)
	return out

func _on_relic_picked(index, champ_id, slot, pick):
	var rid = pick.get_item_metadata(index)
	var why = prog().why_cannot_equip(champ_id, slot, rid)
	ui.message = why
	if why == "":
		prog().equip_relic(champ_id, slot, rid)
		ui.saves.save(ui.PROFILE, ui.profile)
	show_champions(champ_id)

# ---------- single battles ----------
func show_battles():
	ui.screen = "battles"
	var page = _header("Single battles")
	var ids = db().encounters.keys()
	ids.sort()
	ids.reverse()
	for id in ids:
		var enc = db().encounters[id]
		var mine = db().decks[enc["player"]["deck"]]
		var theirs = db().decks[enc["enemy"]["deck"]]
		var text = "%s\nYou: %s      Enemy: %s\n%s" % [enc["name"], mine["name"], theirs["name"], enc.get("description", "")]
		var b = ui._add_button(page, text, ui.start_game.bind(id))
		b.custom_minimum_size = Vector2(0, 90)
	ui.render_count += 1

# ---------- constellation ----------
func show_constellation(champ_id):
	ui.screen = "constellation"
	selected_champion = champ_id
	var c = db().champions[champ_id]
	var page = _header("%s  -  Constellation" % c["name"])
	var row = HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	page.add_child(row)
	var const_id = prog().active_constellation(champ_id)
	var pick = OptionButton.new()
	pick.custom_minimum_size.x = 260
	pick.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var ids = prog().constellations_for(champ_id)
	for i in range(ids.size()):
		pick.add_item(db().constellations[ids[i]]["name"])
		pick.set_item_metadata(i, ids[i])
	pick.select(max(0, ids.find(const_id)))
	pick.item_selected.connect(_on_variant.bind(champ_id, pick))
	pick.disabled = ui.saves.load_run(ui.PROFILE) != null
	row.add_child(pick)
	if pick.disabled:
		ui._add_label(row, "Finish or abandon your adventure to switch variants.", 13, UITheme.DIM).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ui._add_label(page, _currency_line(champ_id), 14)
	var cols = HBoxContainer.new()
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_theme_constant_override("separation", 14)
	page.add_child(cols)
	var scroll = ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_child(scroll)
	var detail_box = _panel(cols, Vector2(320, 0))
	ui._add_label(detail_box, "STAR DETAILS", 13, UITheme.DIM)
	var detail = ui._add_label(detail_box, "Hover over a star. Click an available star (green) to unlock it.", 14)
	if const_id == "":
		ui._add_label(page, "This champion has no constellation yet.")
		ui.render_count += 1
		return
	var view = MapView.new()
	scroll.add_child(view)
	var size = Vector2(130, 62)
	var centers = {}
	var extent = Vector2.ZERO
	for n in db().constellations[const_id]["nodes"]:
		var pos = Vector2(10 + int(n["x"]) * 145, 10 + int(n["y"]) * 120)
		centers[n["id"]] = pos + size / 2
		extent = extent.max(pos + size + Vector2(10, 10))
	view.custom_minimum_size = extent
	for n in db().constellations[const_id]["nodes"]:
		for req in n.get("requires", []):
			var lit = prog().node_unlocked(const_id, req) and prog().node_unlocked(const_id, n["id"])
			view.lines.append([centers[req], centers[n["id"]], UITheme.GOLD if lit else Color(0.35, 0.33, 0.5), 3.0 if lit else 1.5])
	for n in db().constellations[const_id]["nodes"]:
		var b = Button.new()
		var open = prog().node_unlocked(const_id, n["id"])
		var why = prog().why_cannot_unlock(const_id, n["id"])
		b.text = n["name"]
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.position = centers[n["id"]] - size / 2
		b.size = size
		b.add_theme_font_size_override("font_size", 12)
		var mark = "committed" if open else ("playable" if why == "" else "none")
		CardView.style(b, "champion" if n["kind"] == "star" else "spell", mark)
		if open:
			b.add_theme_stylebox_override("normal", UITheme.box(Color(0.30, 0.22, 0.08, 0.95), UITheme.GOLD, 3))
		elif why != "":
			b.modulate = Color(0.6, 0.6, 0.7)
		b.pressed.connect(_on_star.bind(champ_id, const_id, n["id"]))
		b.mouse_entered.connect(func(): detail.text = _star_text(const_id, n))
		view.add_child(b)
	view.queue_redraw()
	ui.render_count += 1

func _currency_line(champ_id):
	var parts = []
	for name in ["fragments", "wild_fragments", "star_crystals", "nova_crystals", "gemstones", "stardust"]:
		parts.append("%s %d" % [CURRENCY_NAMES[name], prog().currency(prog().currency_key(champ_id, name))])
	return "   |   ".join(PackedStringArray(parts))

func _star_text(const_id, n):
	var lines = [n["name"]]
	var e = n.get("effect", {})
	for pw in e.get("powers", []):
		var src = db().ability_source(pw)
		lines.append("Power: %s - %s" % [src["name"], src["text"]])
	var labels = {"max_nexus": "+%d starting Nexus health", "start_gold": "+%d starting gold", "heal_bonus": "Healers restore %d more",
		"relic_slots": "+%d relic slot"}
	for key in labels:
		if int(e.get(key, 0)) > 0:
			lines.append(labels[key] % int(e[key]))
	for cid in e.get("cards", []):
		lines.append("Adds %s to the starting deck" % db().cards[cid]["name"])
	if n.has("replaces"):
		lines.append("Replaces the power of %s." % prog().const_node(const_id, n["replaces"])["name"])
	var cost = []
	for k in n.get("cost", {}):
		cost.append("%d %s" % [int(n["cost"][k]), CURRENCY_NAMES.get(k, k).to_lower()])
	lines.append("Cost: " + (", ".join(PackedStringArray(cost)) if not cost.is_empty() else "free"))
	var why = prog().why_cannot_unlock(const_id, n["id"])
	lines.append("UNLOCKED" if prog().node_unlocked(const_id, n["id"]) else ("Available" if why == "" else why))
	return CardView.join_lines(lines, "\n\n")

func _on_star(champ_id, const_id, node_id):
	var why = prog().why_cannot_unlock(const_id, node_id)
	ui.message = why
	if why == "":
		prog().unlock_node(const_id, node_id)
		ui.saves.save(ui.PROFILE, ui.profile)
		ui.message = "Unlocked " + prog().const_node(const_id, node_id)["name"] + "."
	show_constellation(champ_id)

func _on_variant(index, champ_id, pick):
	prog().set_active_constellation(champ_id, pick.get_item_metadata(index))
	ui.saves.save(ui.PROFILE, ui.profile)
	show_constellation(champ_id)
