extends "res://tests/suite.gd"
# Bugs found by the random-play bug hunter (tools/monkey.gd), 2026-12-04.

func test_studio_save_keeps_working_when_a_pack_entry_is_selected():
	# A bundled pack entry (shown in the studio list) picked, then Save pack: the reload left the studio
	# with only base content and the preview read a missing entry (script errors).
	var ui = runner.make_studio_ui("bug_sweep_save")
	ui.show_studio()
	var s = ui.studio
	s.select_kind("constellations")
	var pack_id = ""
	for id in s.model.search("constellations", "", ""):
		if str(id).begins_with("expansion1:") or str(id).begins_with("astra_"):
			pack_id = id
			break
	check(pack_id != "", "a bundled pack constellation is listed")
	if pack_id != "":
		s.select_entry(pack_id)
		s.on_save()
		check(s.selected == "" or s.model.get_entry("constellations", s.selected) != null, "the selection is cleared when its entry is gone")
		check(ui.screen == "studio", "the studio is still shown")
	completed = true

func test_battle_layout_follows_the_screen_width():
	# On a phone the game is wider than 1280 (it stretches to 800 high): the hands were laid out for 1280 and sat
	# left of the table. Out of the scene tree the width stays 1280.
	var ui = make_ui(5)
	check(ui._content_w() == 1280.0 - ui.edge_margins[0] - ui.edge_margins[2], "1280 wide outside the scene tree")
	check(ui._table_w() == ui._content_w() - ui.LEFT_W - ui.RIGHT_W - 20, "the table fills the width between the side columns")
	completed = true

func test_switching_profile_moves_quests_and_modes_along():
	# use_profile (the sandbox profile and back) left quests and modes on the old profile and an old content
	# database: quest progress went to the wrong profile and the menu hit missing champions after a pack change.
	var ui = make_ui(6)
	var first = ui.profile
	ui.use_profile("sandbox")
	check(ui.goals.profile == ui.profile and ui.modes.profile == ui.profile, "quests and modes follow the new profile")
	check(ui.goals.prog == ui.progression, "quests use the new progression")
	check(ui.goals.profile != first, "the old profile is no longer written to")
	ui.reload_content()
	check(ui.goals.prog.db == ui.db, "after a reload quests read the current content")
	ui.goals.claimable_count()
	ui.use_profile(ui.PROFILE if ui.PROFILE != "sandbox" else "default")
	completed = true

func test_sandbox_setup_forgets_content_that_is_gone():
	# A sandbox setup kept a card or deck from a pack that was later disabled; the Lab tab then failed on it.
	var ui = make_ui(7)
	ui.show_sandbox()
	var s = ui.sandbox_ui
	var any = {"hand": ["gone_pack:no_such_card", "base:recruit"]}
	s._list(VBoxContainer.new(), "Starting hand", any, "hand", ui.db.content_card_ids(), func(id): return ui.db.cards[id]["name"], 10)
	check(any["hand"] == ["base:recruit"], "the missing card is dropped: " + str(any["hand"]))
	var deck = {"deck": "gone_pack:deck"}
	var ids = ui.db.decks.keys()
	s._pick(VBoxContainer.new(), "Deck", ids, deck["deck"], func(x): deck["deck"] = x, func(id): return ui.db.decks[id]["name"])
	check(ids.has(deck["deck"]), "a missing deck is replaced by the one shown")
	completed = true

func test_packs_screen_load_order_stays_in_a_box():
	# About 30 packs made the load order list taller than the screen and the layout looped until the game
	# crashed (seen with tools/monkey.gd duplicating packs). The list now sits in its own scroll box.
	var ui = make_ui(8)
	ui.show_packs()
	var boxes = []
	_find_scrolls(ui.screen_root, boxes)
	var found = false
	for b in boxes:
		for c in b.get_children():
			if c is Label and c.text.begins_with("Base Content"):
				found = b.custom_minimum_size.y <= 150 and c.custom_minimum_size.x > 0
	check(found, "the load order label is in a bounded scroll box with a fixed width")
	completed = true

func _find_scrolls(n, out):
	if n is ScrollContainer:
		out.append(n)
	for c in n.get_children():
		_find_scrolls(c, out)

func test_champion_cards_tab_after_a_reload():
	# After a reload the studio model reads base content only, but the card pickers listed the game's cards
	# (bundled packs too): the Cards and forms tab then read a card the model did not have.
	var ui = runner.make_studio_ui("bug_sweep_cards")
	ui.show_studio()
	var s = ui.studio
	s.select_kind("champions")
	s.on_new()
	ui.reload_content()
	s.champ.select_tab("cards")
	for id in s._card_ids():
		if s.model.get_entry("cards", id) == null:
			check(false, "a listed card the model cannot read: " + id)
			break
	check(s.champ.tab == "cards", "the tab opens")
	completed = true
