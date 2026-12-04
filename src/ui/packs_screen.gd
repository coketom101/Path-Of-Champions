extends RefCounted
# Content packs screen (mod manager): install, update, enable/disable, order, duplicate, export, delete,
# version backups and restore. Every change reloads the game's content and shows problems and conflicts.
const UITheme = preload("res://src/ui/ui_theme.gd")
const Astralab = preload("res://src/packs/astralab_import.gd")

var ui
var io_path = "user://exports/pack.json"
var note = ""

func _init(main_ui):
	ui = main_ui

func pm():
	return ui.packs

func _changed(text):
	note = text
	ui.reload_content()
	show()

# ---------- screen ----------
func show():
	ui.screen = "packs"
	var page = ui.menus._header("Content packs")
	var top = HBoxContainer.new()
	top.add_theme_constant_override("separation", 8)
	page.add_child(top)
	ui._add_label(top, "Pack file", 13, UITheme.DIM)
	ui._add_button(top, "Browse", on_browse).tooltip_text = "Pick a pack file (.json or Astralab .astrapack)"
	var path = LineEdit.new()
	path.text = io_path
	path.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	path.text_changed.connect(func(t): io_path = t)
	top.add_child(path)
	UITheme.primary(ui._add_button(top, "Install", on_install)).tooltip_text = "Install a pack file as a new pack"
	ui._add_button(top, "Update", on_update).tooltip_text = "Replace an installed pack with the file (the old version is backed up)"
	ui._add_button(top, "Import Astralab pack", on_import_astralab).tooltip_text = "Convert an Astralab .astrapack (cards, keywords, art and a deck list .txt from the same folder) into a pack with playable champions"
	if note != "":
		ui._add_label(page, note, 14, UITheme.GOLD)
	var cols = HBoxContainer.new()
	cols.add_theme_constant_override("separation", 14)
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(cols)
	var scroll = ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	cols.add_child(scroll)
	var list = VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 10)
	scroll.add_child(list)
	_base_row(list)
	var order = pm().ordered_ids()
	if order.is_empty():
		ui._add_label(list, "No packs installed yet. Make content in the Studio (it becomes the \"custom\" pack), or install a pack file above.", 14, UITheme.DIM)
	for id in order:
		_pack_row(list, id, order)
	var side = PanelContainer.new()
	side.custom_minimum_size.x = 330
	cols.add_child(side)
	var sv = VBoxContainer.new()
	sv.add_theme_constant_override("separation", 8)
	side.add_child(sv)
	UITheme.caption(ui._add_label(sv, "LOAD ORDER", 13))
	var loaded = ["Base Content"]
	pm().problems = []
	for id in pm().load_order():
		loaded.append(pm().manifest(id)["name"])
	# In its own short scroll box with a fixed width: with about 30 packs the wrapped list grew taller than the
	# screen and the layout never settled (an endless resize loop that crashed the game).
	var order_scroll = ScrollContainer.new()
	order_scroll.custom_minimum_size = Vector2(300, min(150, 20 * (1 + loaded.size() / 2)))
	order_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sv.add_child(order_scroll)
	var order_label = ui._add_label(order_scroll, "  ->  ".join(PackedStringArray(loaded)), 12)
	order_label.custom_minimum_size.x = 280
	ui._add_label(sv, "Dependencies always load first. When two packs change the same thing, the later one wins.", 11, UITheme.DIM).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sv.add_child(HSeparator.new())
	UITheme.caption(ui._add_label(sv, "PROBLEMS AND CONFLICTS", 13))
	var ss = ScrollContainer.new()
	ss.size_flags_vertical = Control.SIZE_EXPAND_FILL
	ss.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sv.add_child(ss)
	var lines = []
	for c in ui.packs.conflicts:
		lines.append("Conflict: " + c)
	for p in ui.content_problems:
		lines.append(p)
	var l = ui._add_label(ss, "\n".join(PackedStringArray(lines)) if not lines.is_empty() else "None. All enabled packs loaded cleanly.", 12,
		Color(1.0, 0.7, 0.6) if not lines.is_empty() else UITheme.GOOD)
	l.custom_minimum_size.x = 290
	ui.render_count += 1

func _base_row(list):
	var panel = PanelContainer.new()
	list.add_child(panel)
	var row = HBoxContainer.new()
	panel.add_child(row)
	var v = VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(v)
	UITheme.heading(ui._add_label(v, "BASE CONTENT", 17), 17, UITheme.GOLD, 2, 700)
	ui._add_label(v, "Built in, always on, read-only. Packs add to it and can patch it with overrides.", 12, UITheme.DIM)

func _pack_row(list, id, order):
	var m = pm().manifest(id)
	var on = pm().is_enabled(id)
	var panel = PanelContainer.new()
	list.add_child(panel)
	var v = VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	panel.add_child(v)
	var head = HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	v.add_child(head)
	var toggle = CheckButton.new()
	toggle.button_pressed = on
	toggle.tooltip_text = "Enable or disable this pack"
	toggle.toggled.connect(func(x):
		pm().set_enabled(id, x)
		_changed(("Enabled %s." if x else "Disabled %s. Saves that use it are kept and work again when it is enabled.") % m["name"]))
	head.add_child(toggle)
	var title = ui._add_label(head, m["name"].to_upper(), 17)
	UITheme.heading(title, 17, UITheme.GOLD if on else UITheme.FAINT, 2, 700)
	var ver = ui._add_label(head, "v%s  -  id %s" % [m["version"], id], 12, UITheme.DIM)
	ver.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var i = order.find(id)
	var up = ui._add_button(head, "Up", func(): pm().move(id, -1); _changed("Moved %s earlier." % m["name"]))
	up.custom_minimum_size = Vector2(52, 30)
	up.disabled = i <= 0
	var down = ui._add_button(head, "Down", func(): pm().move(id, 1); _changed("Moved %s later." % m["name"]))
	down.custom_minimum_size = Vector2(64, 30)
	down.disabled = i >= order.size() - 1
	if str(m.get("description", "")) != "":
		ui._add_label(v, m["description"], 13)
	var counts = pm().entry_counts(id)
	var parts = []
	for k in counts:
		parts.append("%d %s" % [counts[k], k])
	var deps = m["dependencies"].filter(func(d): return d != "base")
	ui._add_label(v, "Contains: %s%s" % [", ".join(PackedStringArray(parts)) if not parts.is_empty() else "nothing yet",
		("   -   Needs: " + ", ".join(PackedStringArray(deps))) if not deps.is_empty() else ""], 12, UITheme.DIM)
	var actions = HFlowContainer.new()
	actions.add_theme_constant_override("h_separation", 6)
	actions.add_theme_constant_override("v_separation", 6)
	v.add_child(actions)
	_small(actions, "Export", func():
		var ok = pm().export_pack(id, io_path)
		note = ("Exported %s to %s." % [m["name"], io_path]) if ok else "Could not write %s." % io_path
		show())
	_small(actions, "Duplicate", func():
		var new_id = _free_id(id + "_copy")
		_changed(("Copied to %s." % new_id) if pm().duplicate_pack(id, new_id) else "Could not copy the pack."))
	_small(actions, "Back up now", func(): _changed("Backed up as %s." % pm().backup(id)))
	var bks = pm().backups(id)
	if not bks.is_empty():
		var pick = OptionButton.new()
		pick.add_theme_font_override("font", ThemeDB.fallback_font)
		pick.fit_to_longest_item = false
		pick.custom_minimum_size.x = 220
		for b in bks:
			pick.add_item(b)
		pick.select(bks.size() - 1)
		actions.add_child(pick)
		_small(actions, "Restore", func():
			var name = pick.get_item_text(pick.selected)
			_changed(("Restored %s from %s (the current files were backed up first)." % [m["name"], name]) if pm().restore(id, name) else "Restore failed."))
	if pm().is_bundled(id):
		ui._add_label(v, "Comes with the game: it can be turned off but not deleted.", 12, UITheme.DIM)
		return
	var del = _small(actions, "Delete", func(): _changed(("Deleted %s (a backup was kept)." % m["name"]) if pm().delete_pack(id) else "Could not delete."))
	del.add_theme_color_override("font_color", Color(1.0, 0.6, 0.55))

func _small(parent, text, callback):
	var b = ui._add_button(parent, text, callback)
	b.custom_minimum_size = Vector2(0, 30)
	b.add_theme_font_size_override("font_size", 12)
	return b

func _free_id(base):
	var id = base
	var n = 2
	while pm().pack_ids().has(id):
		id = "%s%d" % [base, n]
		n += 1
	return id

func on_browse():
	var dialog = FileDialog.new()
	dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	dialog.access = FileDialog.ACCESS_FILESYSTEM
	dialog.filters = PackedStringArray(["*.astrapack ; Astralab packs", "*.json ; Pack files"])
	dialog.title = "Choose a pack file"
	if OS.has_feature("android"):
		dialog.use_native_dialog = true   # the system file picker; it hands back a content:// path FileAccess can read
	dialog.size = Vector2i(900, 600)
	dialog.file_selected.connect(func(path):
		io_path = path
		dialog.queue_free()
		show())
	dialog.canceled.connect(func(): dialog.queue_free())
	ui.add_child(dialog)
	dialog.popup_centered()

# Converts an Astralab pack into one of our packs. A deck list .txt in the same folder is used when one matches.
func on_import_astralab():
	var result = import_astralab(io_path)
	if not result["ok"]:
		_changed(result["error"])
		return
	var left = result["report"].size()
	_changed("Imported %s: %d cards, %d champions.%s" % [result["name"], result["cards"], result["champions"],
		(" %d things were changed or left out; see import_report.txt in the pack folder." % left) if left > 0 else " Everything came over."])

func import_astralab(path) -> Dictionary:
	var imp = Astralab.new(ui.db)
	var src = imp.read(path)
	if src.has("error"):
		return {"ok": false, "error": src["error"]}
	var texts = []
	var dir = path.get_base_dir()
	for f in DirAccess.get_files_at(dir):
		if f.get_extension().to_lower() == "txt" and FileAccess.get_size("%s/%s" % [dir, f]) < 200000:
			texts.append(FileAccess.get_file_as_string("%s/%s" % [dir, f]))
	var result = imp.convert(src, imp.best_deck_text(src, texts))
	if result.has("error"):
		return {"ok": false, "error": result["error"]}
	var done = imp.install(result, pm().root, true)
	if not done["ok"]:
		return {"ok": false, "error": done["error"]}
	return {"ok": true, "id": result["id"], "name": result["manifest"]["name"], "cards": result["content"]["cards"].size(),
		"champions": result["content"]["champions"].size(), "report": result["report"]}

func on_install():
	var r = pm().import_pack(io_path, false)
	_changed(("Installed pack %s." % r["id"]) if r["ok"] else r["error"])

func on_update():
	var r = pm().import_pack(io_path, true)
	_changed(("Updated pack %s (old version backed up)." % r["id"]) if r["ok"] else r["error"])
