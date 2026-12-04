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
