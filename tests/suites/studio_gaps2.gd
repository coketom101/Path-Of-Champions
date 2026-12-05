extends "res://tests/suite.gd"
# The four studio gaps left open by the walkthrough: wording that follows a trigger change (RuleFit), pictures for
# relics, powers and card items, icons for custom keywords, and search in long drop-downs.
const StudioModel = preload("res://src/studio/studio_model.gd")
const StudioScreen = preload("res://src/ui/studio_screen.gd")
const RuleFit = preload("res://src/studio/rule_fit.gd")
const ArtFolder = preload("res://src/content/art_folder.gd")
const PackManager = preload("res://src/packs/pack_manager.gd")
const Describe = preload("res://src/content/describe.gd")
const Vocab = preload("res://src/content/vocabulary.gd")

func _studio(name):
	var ui = runner.make_studio_ui("gaps2_" + name)
	ui.show_studio()
	return ui

func test_trigger_change_fixes_words_that_no_longer_fit():
	var a = {"trigger": "ally_equipped", "conditions": [{"type": "event_unit_is_champion"}],
		"effects": [{"op": "buff", "target": "event_unit", "power": 1, "health": 1, "duration": "permanent"},
			{"op": "repeat", "times": 2, "effects": [{"op": "damage", "target": "event_unit", "amount": 1}]}]}
	var card = {"type": "unit", "text": ""}
	card["abilities"] = [a]
	card["text"] = Describe.ability(db, a)
	var old_text = card["text"]
	var fit = RuleFit.retrigger(db, card, a, "round_start", true)
	check(a["trigger"] == "round_start", "the trigger changes")
	check(not a.has("conditions"), "a 'that unit' condition that can never be true is dropped")
	check(a["effects"][0]["target"] == "self" and a["effects"][1]["effects"][0]["target"] == "self", "effects aimed at 'that unit' aim at me on a unit, nested ones too")
	check(fit["notes"].size() >= 3, "each change is explained: " + str(fit["notes"]))
	check(card["text"] != old_text and card["text"] == Describe.ability(db, a), "generated card text is rewritten: " + card["text"])
	# On a relic there is no "me": the strongest ally stands in.
	var b = {"trigger": "ally_summoned", "effects": [{"op": "buff", "target": "event_unit", "power": 1, "health": 0, "duration": "round"}]}
	RuleFit.retrigger(db, {"text": "x"}, b, "round_end", false)
	check(b["effects"][0]["target"] == "strongest_ally", "a relic's effect falls back to the strongest ally")
	# The walkthrough's case: Round Start on "your champions" moved to "When you equip an ally".
	var c = {"trigger": "round_start", "effects": [{"op": "grant_keyword", "target": "ally_champions", "keyword": "barrier", "duration": "round"}]}
	var power = {"text": "Round Start: give your champions Barrier this round."}
	fit = RuleFit.retrigger(db, power, c, "ally_equipped", false)
	check(fit["suggest"] == [[0]], "it suggests aiming the group effect at that unit: " + str(fit["suggest"]))
	check(power["text"].begins_with("When you equip an ally:"), "hand-written text swaps the trigger's name: " + power["text"])
	check(RuleFit.describe_suggestion(c, [0]).contains("your champions"), "the suggestion names the old target")
	RuleFit.aim_at_unit(c, [0])
	check(c["effects"][0]["target"] == "event_unit" and RuleFit.suggestions(c).is_empty(), "taking it aims at that unit")
	# Choices (options) are walked too, and conditions inside NOT.
	var d = {"trigger": "ally_dies", "conditions": [{"type": "not", "condition": {"type": "event_card_is_champion"}}],
		"effects": [{"op": "choose_random", "options": [[{"op": "damage", "target": "event_unit", "amount": 1}], [{"op": "draw", "amount": 1}]]}]}
	RuleFit.retrigger(db, null, d, "card_drawn", false)
	check(d.has("conditions"), "'that card' conditions stay where the trigger names a card")
	check(d["effects"][0]["options"][0][0]["target"] == "strongest_ally", "effects inside a random choice are fixed")
	RuleFit.retrigger(db, null, d, "round_start", false)
	check(not d.has("conditions"), "a NOT around a 'that card' condition goes too")
	completed = true

func test_trigger_tables_name_real_triggers():
	for t in RuleFit.EVENT_UNIT + RuleFit.EVENT_CARD:
		check(Vocab.TRIGGERS.has(t), "RuleFit names a real trigger: " + t)
	for c in RuleFit.UNIT_CONDITIONS + RuleFit.CARD_CONDITIONS:
		check(Vocab.CONDITIONS.has(c), "RuleFit names a real condition: " + c)
	for t in RuleFit.GROUP_TARGETS:
		check(Vocab.TARGETS.has(t), "RuleFit names a real target: " + t)
	check(RuleFit.has_unit("ally_summoned") and not RuleFit.has_unit("round_start") and RuleFit.has_card("card_drawn"), "the tables read as expected")
	completed = true

func test_studio_trigger_change_shows_what_changed():
	var ui = _studio("trigger")
	var s = ui.studio
	s.select_kind("powers")
	s.on_new()
	s.working["name"] = "Everyone Gets a Shield"
	s.working["abilities"] = [{"trigger": "round_start", "effects": [{"op": "grant_keyword", "target": "ally_champions", "keyword": "barrier", "duration": "round"}]}]
	s.working["text"] = "Round Start: give your champions Barrier this round."
	s.commit()
	var a = s.working["abilities"][0]
	s.change_trigger(s.working, a, "ally_equipped")
	var e = s.model.get_entry("powers", s.selected)
	check(e["abilities"][0]["trigger"] == "ally_equipped", "the new trigger is saved")
	check(str(e["text"]).begins_with("When you equip an ally:"), "the power's text follows: " + str(e["text"]))
	var labels = []
	for l in ui.screen_root.find_children("*", "Label", true, false):
		labels.append(l.text)
	check(labels.has("Trigger changed"), "a note says what changed")
	var aim = null
	for b in ui.screen_root.find_children("*", "Button", true, false):
		if b.text == "Aim at that unit":
			aim = b
	check(aim != null, "a button offers to aim at that unit")
	if aim != null:
		aim.pressed.emit()
		e = s.model.get_entry("powers", s.selected)
		check(e["abilities"][0]["effects"][0]["target"] == "event_unit", "pressing it aims the effect at that unit")
		check(str(e["text"]).begins_with("When you equip an ally:"), "the text keeps its new trigger")
	s.on_undo()
	check(s.model.get_entry("powers", s.selected)["abilities"][0]["effects"][0]["target"] == "ally_champions", "undo puts the target back")
	ui.free()
	completed = true

func test_pictures_for_relics_powers_items_and_keyword_icons():
	var ui = _studio("pictures")
	var s = ui.studio
	var m = s.model
	var kit = s.champ.kit
	var made = {}
	for k in ["relics", "powers", "items", "keywords"]:
		s.select_kind(k)
		s.on_new()
		s.working["name"] = "Pictured " + k
		s.commit()
		var id = s.selected
		made[k] = id
		var pool = kit.picture_choices("", kit.PICTURE_POOLS[k])
		check(not pool.is_empty() and pool[0].size() == 3, "%s: game art to borrow (%d)" % [k, pool.size()])
		if pool.is_empty():
			continue
		check(s.use_entry_picture(pool[0][1]) == "", k + ": the picture is set")
		var img = StudioModel.image_of(m.get_entry(k, id))
		check(img.begins_with("images/" + k.trim_suffix("s") + "-") and FileAccess.file_exists("%s/%s" % [m.dir(), img]), k + ": copied into the pack as " + img)
		check(m.validate_entry(k, m.get_entry(k, id)).is_empty(), k + ": still valid with a picture: " + str(m.validate_entry(k, m.get_entry(k, id))))
		var shown = ArtFolder.keyword_icon(id) if k == "keywords" else ArtFolder.find(k, id)
		check(shown.ends_with(img.get_file()), k + ": the game shows it: " + shown)
		var pic = Image.load_from_file(ProjectSettings.globalize_path(kit.entry_picture(k, id)))
		check(pic != null and pic.get_width() <= kit.ENTRY_PICTURE_WIDTH[k], k + ": kept at display size")
	check(s.champ.kit.set_entry_picture("relics", "base:relic_whetstone", "user://nothing.png") != "", "base entries are refused")
	check(kit.set_entry_picture("items", made["items"], "user://nothing.txt") != "", "only pictures are taken")
	# A keyword icon shows up in the hover box.
	var box = ui._keyword_box({"id": made["keywords"], "name": "Pictured", "text": "x"})
	check(box.find_children("KeywordIcon", "TextureRect", true, false).size() == 1, "a custom keyword's hover box shows its icon")
	box.free()
	# Removing goes back to none.
	s.select_kind("relics")
	s.select_entry(made["relics"])
	kit.clear_entry_picture("relics", made["relics"])
	check(not m.get_entry("relics", made["relics"]).has("image") and ArtFolder.find("relics", made["relics"]) == "", "a removed picture is gone")
	# The pictures travel in an exported pack and load from it.
	var path = "user://test_studio_gaps2/pictured.json"
	var r = m.export_as_pack(path, "Pictured Pack")
	check(r["ok"], "exported: " + str(r))
	var root = "user://test_studio_gaps2_packs"
	var pm = PackManager.new(root)
	if pm.pack_ids().has("pictured_pack"):
		pm.delete_pack("pictured_pack")
	var inst = pm.import_pack(path)
	check(inst["ok"], "installed: " + str(inst))
	var db2 = CardDB.new()
	db2.load_pack("res://content/base")
	pm.load_into(db2)
	var item_id = made["items"].replace("custom:", "pictured_pack:")
	check(db2.items.has(item_id) and ArtFolder.find("items", item_id).begins_with(root), "the installed pack's item shows its picture: " + ArtFolder.find("items", item_id))
	check(pm.problems.is_empty(), "no problems: " + str(pm.problems))
	ui.free()
	completed = true

func test_find_box_searches_long_drop_downs():
	check(StudioScreen.search_matches(["Vigil Lantern  (custom:vigil_lantern)", "Lantern Wisp  (custom:lantern_wisp)", "Recruit  (base:recruit)"], "lantern vig") == [0], "every word must match")
	check(StudioScreen.search_matches(["A", "B"], "") == [0, 1], "an empty search lists everything")
	var ui = _studio("search")
	var s = ui.studio
	var holder = HBoxContainer.new()
	var picked = []
	var pick = s._option(holder, s._card_ids(), "", func(v): picked.append(v))
	var find = null
	for b in holder.find_children("*", "Button", true, false):
		if b.text == "Find":
			find = b
	check(find != null, "a long card list gets a Find button")
	var short = HBoxContainer.new()
	s._option(short, ["a", "b", "c"], "a", func(_v): pass)
	check(short.find_children("*", "Button", true, false).filter(func(b): return b.text == "Find").is_empty(), "short lists don't")
	if find != null:
		find.pressed.emit()
		var popup = s.search_popup
		check(popup != null, "Find opens the search box")
		var box = popup.find_child("SearchBox", true, false)
		var list = popup.find_child("SearchList", true, false)
		box.text = "recruit"
		box.text_changed.emit("recruit")
		check(list.item_count >= 1 and list.item_count < pick.item_count, "typing narrows the list to %d" % list.item_count)
		box.text_submitted.emit("recruit")
		check(picked.size() == 1 and str(picked[0]).contains("recruit"), "Enter picks the first match: " + str(picked))
		check(s.search_popup == null, "the box closes")
	holder.free()
	short.free()
	ui.free()
	completed = true
