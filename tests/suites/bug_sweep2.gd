extends "res://tests/suite.gd"
# Bugs found by the bug hunter and the release playtest for 0.34 (tools/monkey.gd, tools/playtest.gd), 2026-12-05.

func test_studio_reopens_after_a_reload_took_its_card_away():
	# Studio: a bundled pack card picked, Playtest (reloads content, so the studio sees base content only),
	# Menu, Studio again: the toolbar's playtest check read the missing card (script error).
	var ui = runner.make_studio_ui("bug_sweep2_studio")
	ui.show_studio()
	var s = ui.studio
	s.select_kind("cards")
	var pack_id = ""
	for id in s.model.search("cards", "", ""):
		if not str(id).begins_with("base:") and not str(id).begins_with("custom:"):
			pack_id = id
			break
	check(pack_id != "", "a bundled pack card is listed")
	if pack_id != "":
		s.select_entry(pack_id)
		ui.reload_content()
		ui.show_menu()
		ui.show_studio()
		check(ui.screen == "studio", "the studio opens again")
		check(s.selected == "" or s.model.get_entry("cards", s.selected) != null, "a card that is gone is no longer selected")
		check(not s._can_playtest() or s.selected != "", "nothing to playtest without a card")
	completed = true

func test_battle_top_bar_fits_a_1280_screen():
	# Adventure battles with an enemy effect chip (and the Take back and speed buttons) made the top bar wider
	# than a 1280-wide window, so the whole battle screen grew and the right column (deck, Pass) went off screen.
	var ui = make_ui(5)
	ui.battle_effect = "base:fx_mustered_ranks"
	ui.battle_name = "A battle with a very long name that goes on and on"
	ui._refresh()
	var rest = _named(ui, "BarRest")
	check(rest != null and _named(rest, "EffectChip") != null, "the enemy effect chip sits in the clipped part of the bar")
	if rest != null:
		var bar = rest.get_parent()
		check(bar.get_combined_minimum_size().x <= ui._content_w(), "the bar fits the screen: %d" % bar.get_combined_minimum_size().x)
	check(_named(ui, "SongChip") == null, "no Cadence chip without Cadence cards")
	ui.free()
	completed = true

func _named(n, name) -> Variant:
	if n is CanvasItem and not n.visible:   # screens being replaced are hidden until they are freed
		return null
	if n.name == name:
		return n
	for c in n.get_children():
		var f = _named(c, name)
		if f != null:
			return f
	return null

func test_a_saved_run_with_an_itemed_card_resumes_after_a_restart():
	# Save & quit with a card item in the deck, start the game again, Continue: the derived card id
	# ("card@item") had not been built yet, so the run was refused as using content that is not loaded.
	var root = "user://bug_sweep2_resume"
	var ui = load("res://src/ui/main.gd").new()
	ui.save_root = root
	ui._ready()
	ui.saves.delete_run(ui.PROFILE)
	var adv = "base:adv_ashen_road"
	var champ = ui.db.adventure_champions(ui.db.adventures[adv]).filter(func(id): return ui.progression.is_unlocked(id))[0]
	ui.start_adventure(adv, champ, 3)
	check(ui.run != null, "a run starts")
	var itemed = ""
	for i in ui.run.state["deck"].size():
		var id = ui.db.with_item(ui.run.state["deck"][i], "base:item_whetstone")
		if id != "":
			ui.run.state["deck"][i] = id
			itemed = id
			break
	check(itemed != "", "a deck card takes the Whetstone")
	ui.save_run()
	ui.free()
	var again = load("res://src/ui/main.gd").new()
	again.save_root = root
	again._ready()
	again.resume_adventure()
	check(again.run != null and again.run.state["deck"].has(itemed), "the run resumes with the itemed card: " + str(again.message))
	again.saves.delete_run(again.PROFILE)
	again.free()
	completed = true
