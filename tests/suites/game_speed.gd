extends "res://tests/suite.gd"
# Whole-game speed sweep (2026-12-05, Thomas: "sweep optimisation throughout the game"), after the faster lists
# (list_speed.gd). Each shortcut must give the same answers as the slow way it replaced.
const Codex = preload("res://src/content/codex.gd")
const CardLibrary = preload("res://src/content/card_library.gd")
const Progression = preload("res://src/progression/progression.gd")
const Goals = preload("res://src/progression/goals.gd")
const SaveSystem = preload("res://src/save/save_system.gd")
const UITheme = preload("res://src/ui/ui_theme.gd")
const CardWidget = preload("res://src/ui/card_widget.gd")
const SmokeTest = preload("res://src/build/smoke_test.gd")
const Main = preload("res://src/ui/main.gd")

# The Codex shows each tab's count without building every tab when it opens.
func test_codex_counts_match_entries():
	var cx = Codex.new(db)
	var counts = {}
	for k in Codex.KINDS:
		counts[k] = cx.count(k)
	for k in ["cards", "champions", "keywords", "relics", "powers"]:
		check(not cx._entries.has(k), "counting does not build the %s tab" % k)
	for k in Codex.KINDS:
		check(counts[k] == cx.entries(k).size(), "%s: count %d, entries %d" % [k, counts[k], cx.entries(k).size()])
	completed = true

# The keyword index and the reverse index give what walking every card did.
func test_codex_indexes_match_the_slow_way():
	var cx = Codex.new(db)
	var kws = db.keywords.keys()
	kws.sort()
	for kw in kws.slice(0, 12):
		var slow = []
		for cid in cx._all:
			if db.cards[cid].get("keywords", []).has(kw):
				slow.append(cid)
		check(cx._keyword_cards(kw) == slow, "cards with %s" % kw)
	var copy = cx._keyword_cards(kws[0])
	copy.append("x")
	check(not cx._keyword_cards(kws[0]).has("x"), "the keyword list is a copy")
	var dupes = 0
	var seen_ids = 0
	for id in cx._refs:
		seen_ids += 1
		var keys = {}
		for src in cx._refs[id]:
			var key = "%s|%s|%s|%s" % [src["kind"], src["id"], src.get("node", ""), src["field"]]
			if keys.has(key):
				dupes += 1
			keys[key] = true
	check(seen_ids > 100 and dupes == 0, "every source listed once (%d ids, %d repeats)" % [seen_ids, dupes])
	check(not cx.refs("base:recruit").is_empty(), "a starter card is used somewhere")
	completed = true

func test_card_library_order_is_made_once():
	var lib = CardLibrary.new(db)
	var ids = lib.all_ids()
	var slow = db.content_card_ids()
	slow.sort_custom(func(a, b): return lib._sort_key(a) < lib._sort_key(b))
	check(ids == slow, "same order as sorting by cost then name")
	ids.clear()
	check(lib.all_ids().size() == slow.size(), "callers get a copy")
	completed = true

func test_constellation_index_by_champion():
	var pr = Progression.new(db, SaveSystem.new().new_profile("speed"))
	for champ in db.champions:
		var slow = []
		for id in db.constellations:
			if db.constellations[id]["champion"] == champ:
				slow.append(id)
		slow.sort()
		check(pr.constellations_for(champ) == slow, "constellations of " + champ)
	var champ = db.champions.keys()[0]
	pr.constellations_for(champ).append("x")
	check(not pr.constellations_for(champ).has("x"), "callers get a copy")
	# content that changes in place (tests, the studio) is seen
	var d = CardDB.new()
	d.load_pack("res://content/base")
	var pr2 = Progression.new(d, SaveSystem.new().new_profile("speed2"))
	var before = pr2.constellations_for(champ).size()
	d.constellations["test:extra"] = {"id": "test:extra", "champion": champ, "nodes": []}
	check(pr2.constellations_for(champ).size() == before + 1, "a new constellation shows up")
	completed = true

# The quest count on the menu: the same quests as asking each one on its own, shared stats counted once.
func test_claimable_quests_match_one_by_one():
	var profile = SaveSystem.new().new_profile("speed_goals")
	var pr = Progression.new(db, profile)
	var gl = Goals.new(db, profile, pr)
	gl.refresh(1767225600)
	# some progress: a levelled champion, bought stars and lifetime counters
	var champ = db.champions.keys()[0]
	pr.record(champ)["xp"] = 999999
	var cid = pr.active_constellation(champ)
	var owned = []
	for n in db.constellations[cid]["nodes"]:
		owned.append(n["id"])
	profile["constellations"][cid] = owned
	for key in ["adventures_won", "champion_levelups", "nightmares_won"]:
		gl.goals()["lifetime"][key] = 50
	var slow = []
	for period in Goals.PERIODS:
		for id in gl.active(period):
			if gl.can_claim(id):
				slow.append(id)
	for id in gl.achievements():
		if gl.can_claim(id):
			slow.append(id)
	var fast = gl.claimable()
	check(fast == slow and not fast.is_empty(), "same claimable quests (%d)" % fast.size())
	check(gl._state_cache == null, "the shared counts are dropped afterwards")
	check(gl.batch(func(): return gl.batch(func(): return 7)) == 7 and gl._state_cache == null, "batches nest")
	var list = gl.achievements("account")
	list.clear()
	check(not gl.achievements("account").is_empty(), "the achievement list is a copy")
	completed = true

# Symbols missing from the display font (keyword diamonds, stars, swords) come from the bundled symbols font,
# so measuring a text never searches the device's own fonts.
func test_symbols_font_backs_the_display_font():
	var sym = UITheme.symbols()
	check(sym != null, "the symbols font loads")
	if sym == null:
		completed = true
		return
	for ch in [0x25C6, 0x2605, 0x2694, 0x2026, 0x2192, 0x2713]:
		check(sym.has_char(ch), "symbols font has U+%04X" % ch)
	check(UITheme._base_font().fallbacks.has(sym), "the display font falls back to it")
	UITheme.build()
	check(ThemeDB.fallback_font.fallbacks.has(sym), "and so does the engine's text font")
	UITheme._with_symbols(ThemeDB.fallback_font)
	check(ThemeDB.fallback_font.fallbacks.count(sym) == 1, "added once")
	completed = true

# Cards whose looks do not move stop redrawing every frame once they enter the tree.
func test_still_cards_do_not_process():
	var back = CardWidget.new()
	back.setup({"back": true})
	back._ready()
	check(not back.is_processing(), "a card back")
	var card = CardWidget.new()
	card.size = Vector2(134, 188)
	card.setup(db.cards["base:recruit"].duplicate(true))
	card._ready()
	check(not card.is_processing(), "a hand card")
	back.free()
	card.free()
	completed = true

# Rarely opened screens load on first use; the smoke test switch still works without loading its script.
func test_screens_load_on_first_use():
	check(Main.SMOKE_TEST_ARG == SmokeTest.ARG, "smoke test switch in step")
	for path in [Main.STUDIO_SCREEN, Main.SANDBOX_SCREEN, Main.PACKS_SCREEN, Main.CARDS_SCREEN, Main.SMOKE_TEST]:
		check(ResourceLoader.exists(path) and load(path) is GDScript, "loads " + path)
	var src = FileAccess.get_file_as_string("res://src/ui/main.gd")
	for path in [Main.STUDIO_SCREEN, Main.SANDBOX_SCREEN, Main.PACKS_SCREEN, Main.SMOKE_TEST]:
		check(not src.contains('preload("%s")' % path), "main.gd does not preload " + path)
	completed = true

# A battle redraw puts a fresh screen under the old one instead of moving every old node.
func test_battle_redraw_swaps_the_screen():
	var ui = Main.new()
	ui.save_root = "user://test_profiles"
	ui._ready()
	var old = ui.screen_root
	var kids = old.get_child_count()
	var at = old.get_index()
	var stale = ui._swap_screen_root()
	check(stale == old and ui.screen_root != old, "the old screen is handed back")
	check(ui.screen_root is MarginContainer and ui.screen_root.get_child_count() == 0, "the new screen starts empty")
	check(ui.screen_root.get_index() == at and old.get_index() == at + 1, "in the same place among the layers, the old one above")
	check(old.get_child_count() == kids and old.z_index == 30 and old.mouse_behavior_recursive == Control.MOUSE_BEHAVIOR_DISABLED, "the old screen keeps its nodes, on top, taking no clicks")
	for edge in ["margin_left", "margin_top"]:
		check(ui.screen_root.get_theme_constant(edge) == old.get_theme_constant(edge), "same " + edge)
	ui.screen_root.free()
	ui.screen_root = old
	completed = true

# The content database for the studio is made when asked for, and again after content changes.
func test_base_content_is_built_on_demand():
	var ui = Main.new()
	ui.save_root = "user://test_profiles"
	ui._ready()
	check(ui._base_db == null, "not built at start-up")
	var b = ui.base_db
	var fresh = CardDB.new()
	fresh.load_pack("res://content/base")
	check(b != null and b.cards.size() == fresh.cards.size() and not is_same(b, ui.db), "base content only, its own copy")
	check(is_same(ui.base_db, b), "made once")
	ui.reload_content()
	check(ui._base_db == null, "a content reload drops it")
	completed = true

# The Battle lab's long add lists fill when they first open.
func test_sandbox_lists_fill_when_opened():
	var ui = Main.new()
	ui.save_root = "user://test_profiles"
	ui._ready()
	ui.show_sandbox()
	var lazy = ui.screen_root.find_children("*", "OptionButton", true, false).filter(func(o): return o.has_meta("fill"))
	check(lazy.size() == 6, "three add lists a side: %d" % lazy.size())
	if lazy.size() > 0:
		var o = lazy[0]
		check(o.item_count == 1, "only the prompt before opening")
		o.get_popup().about_to_popup.emit()
		var n = o.item_count
		check(n > 100, "filled on opening: %d" % n)
		o.get_meta("fill").call()
		check(o.item_count == n, "filled once")
	completed = true
