extends SceneTree
# Dev tool: the shop's Leave button must stay on screen however big the deck gets (0.35: every card bought added a
# removal chip, the list grew and pushed Leave off the bottom of the screen).
#   xvfb-run -a godot --path . --audio-driver Dummy -s tools/shop_check.gd -- [WxH] [touch] [wares=C,P,I,U] [out.png]
# Opens a shop, adds `extra` different cards to the deck as if bought, and checks at each step that Leave shop is
# fully inside the window and can be pressed, and that every ware is on the page without scrolling.
# wares=4,2,1,1 stocks the shop with that many cards, powers, items and two-version upgrades (a big shop: Thomas's
# 0.35 screenshot had eight wares running off the right edge). With out.png the first page is saved beside it as
# <out>_start.png. Prints "shop check: N failures".
const TouchInput = preload("res://src/ui/touch_input.gd")

var ui
var view = Vector2i(1280, 800)
var out = ""
var failures = 0
var frame = 0
var added = 0
var ids = []
var wares = []

func _initialize():
	for a in OS.get_cmdline_user_args():
		if a == "touch":
			TouchInput.force = true
		elif a.begins_with("wares="):
			wares = Array(a.substr(6).split(",")).map(func(x): return int(x))
		elif "x" in a and a.get_slice("x", 0).is_valid_int():
			view = Vector2i(int(a.get_slice("x", 0)), int(a.get_slice("x", 1)))
		else:
			out = a
	DisplayServer.window_set_size(view)
	root.content_scale_size = view
	load("res://src/ui/card_widget.gd").art_budget_usec = 0
	ui = load("res://src/ui/main.gd").new()
	ui.save_root = "user://scroll_check_profiles"   # the profile tools/scroll_check.gd uses: its shop has a two-version upgrade ware
	ui.size = Vector2(view)
	root.add_child(ui)

func check(ok, label):
	print(("ok   " if ok else "FAIL ") + label)
	if not ok:
		failures += 1

func _leave() -> Variant:
	for b in ui.screen_root.find_children("*", "Button", true, false):
		if b.text == "Leave shop" and b.is_visible_in_tree():
			return b
	return null

func _look(label):
	var b = _leave()
	var screen = Rect2(Vector2.ZERO, root.get_visible_rect().size)
	check(b != null, "%s: there is a Leave shop button" % label)
	if b != null:
		var r = b.get_global_rect()
		check(screen.encloses(r), "%s: Leave shop is on screen (%s in %s)" % [label, r, screen.size])
	var panel = ui.screen_root.find_child("RunPanel", true, false)
	var counter = ui.screen_root.find_child("ShopCounter", true, false)
	check(panel != null and (not panel.is_visible_in_tree() or screen.encloses(panel.get_global_rect())), "%s: the run panel is on the page or put away" % label)
	check(counter != null and counter.get_global_rect().position.x >= 0 and counter.get_global_rect().end.x <= screen.size.x, "%s: the page is no wider than the screen" % label)
	var scroll = ui.screen_root.find_child("ShopScroll", true, false)
	var shelf = scroll.get_global_rect() if scroll != null else screen
	var n = 0
	var off = []
	for w in ui.screen_root.find_children("Ware*", "VBoxContainer", true, false):
		if w.get_parent().name != "Wares":
			continue
		n += 1
		if not shelf.grow(1).encloses(w.get_global_rect()):
			off.append("%s %s" % [w.name, w.get_global_rect()])
	check(n == ui.run.state["offer"]["items"].size() and off.is_empty(), "%s: all %d wares are on the page without scrolling, at size %.2f (off: %s, shelf %s)" % [label, n, ui.adventure_ui.ware_scale, off, shelf])

func _process(_delta):
	frame += 1
	if frame == 3:
		ui.screenshot_setup("shop")
		if wares.size() == 4:
			ui.run.state["offer"] = ui.run._make_shop({"cards": wares[0], "powers": wares[1], "items": wares[2], "upgrades": wares[3]})
			ui.show_run()
		for id in ui.db.content_card_ids():
			if ui.db.cards[id].get("type", "") == "unit" and not ui.run.state["deck"].has(id) and str(id).begins_with("base:") and ids.size() < 40:
				ids.append(id)
	if frame == 12:
		_look("a new shop (%d different cards)" % _different())
		if out != "":
			root.get_texture().get_image().save_png(out.get_basename() + "_start.png")
	if frame > 12 and frame % 10 == 0 and added < 40:
		for i in range(10):
			ui.run.state["deck"].append(ids[added])
			added += 1
		ui.show_run()
	if frame > 12 and frame % 10 == 6 and added > 0:
		_look("after %d more cards (%d different)" % [added, _different()])
		if added >= 40:
			if out != "":
				root.get_texture().get_image().save_png(out)
			var b = _leave()
			if b != null:
				b.pressed.emit()
				check(ui.run.state["status"] != "shop", "Leave shop leaves")
			print("shop check: %d failures" % failures)
			quit(1 if failures > 0 else 0)
			return true
	return false

func _different() -> int:
	var seen = {}
	for c in ui.run.state["deck"]:
		seen[c] = true
	return seen.size()
