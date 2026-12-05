extends "res://tests/suite.gd"
# Studio fixes found by building three champions with the studio alone (tools/studio_drive.gd walkthrough):
# names in pickers, ids that follow names, champion renames, value builder, not/any conditions, keywords,
# pictures for any card, item rewards on deck cards, spell targets on the champion page, export as a pack.
const StudioModel = preload("res://src/studio/studio_model.gd")
const StudioScreen = preload("res://src/ui/studio_screen.gd")
const ChampionKit = preload("res://src/studio/champion_kit.gd")
const PackManager = preload("res://src/packs/pack_manager.gd")
const Vocab = preload("res://src/content/vocabulary.gd")
const Describe = preload("res://src/content/describe.gd")

func _studio(name):
	var ui = runner.make_studio_ui("gaps_" + name)
	ui.show_studio()
	return ui

func _options(control):
	var out = []
	for i in range(control.item_count):
		out.append(control.get_item_text(i))
	return out

func _find_option(root, showing) -> Variant:
	for o in root.find_children("*", "OptionButton", true, false):
		if o.selected >= 0 and o.get_item_text(o.selected).contains(showing):
			return o
	return null

func test_pickers_show_names_with_your_entries_first():
	var ui = _studio("names")
	var s = ui.studio
	s.select_kind("cards")
	s.on_new()
	s.working["name"] = "Patchwork Buckler"
	s.commit()
	check(s.selected == "custom:patchwork_buckler", "a new card's id follows its name: " + s.selected)
	var holder = HBoxContainer.new()
	var pick = s._option(holder, s._card_ids(), "", func(_v): pass)
	var items = _options(pick)
	check(items[0] == "Patchwork Buckler  (custom:patchwork_buckler)", "your own card comes first, by name: " + items[0])
	var base_items = items.filter(func(t): return t.contains("  (base:"))
	check(items.size() > 100 and not base_items.is_empty() and not base_items[0].begins_with("base:"), "base cards show names too: " + str(base_items.slice(0, 1)))
	var plain = s._option(holder, Vocab.RARITIES, "rare", func(_v): pass)
	check(_options(plain) == Vocab.RARITIES and plain.get_item_text(plain.selected) == "rare", "plain word lists stay as they are")
	# Items and powers made in the studio are offered before the pack is saved.
	s.select_kind("items")
	s.on_new()
	check(s._ids_of("items").has(s.selected) and not ui.db.items.has(s.selected), "unsaved item offered: " + s.selected)
	holder.free()
	ui.free()
	completed = true

func test_ids_follow_names_only_while_automatic():
	var ui = _studio("ids")
	var s = ui.studio
	var m = s.model
	s.select_kind("cards")
	s.on_new()
	var first = s.selected
	s.select_kind("decks")
	s.on_new()
	var deck = s.selected
	s.working["cards"] = {first: 3}
	s.commit()
	s.select_kind("cards")
	s.select_entry(first)
	s.working["name"] = "Supply Runner"
	s.commit()
	check(s.selected == "custom:supply_runner" and m.get_entry("cards", first) == null, "renamed card moved to its new id")
	check(m.get_entry("decks", deck)["cards"].has("custom:supply_runner"), "the deck follows the new id")
	check(m.is_auto_id("custom:supply_runner_3", "Supply Runner") and not m.is_auto_id("custom:runner_x", "Supply Runner"), "automatic ids are recognised")
	s.working["id"] = "custom:my_runner"
	s.commit()
	s.working["name"] = "Supply Rider"
	s.commit()
	check(s.selected == "custom:my_runner", "an id typed by hand stays")
	ui.free()
	completed = true

func test_champion_rename_carries_to_its_parts_in_one_step():
	var ui = _studio("rename")
	var s = ui.studio
	var m = s.model
	s.select_kind("champions")
	s.champ.tab = "playtest"
	s.on_new()
	check(s.champ.tab == "overview", "a new champion opens on Overview")
	var old = s.selected
	var undo = m.undo_stack.size()
	s.working["name"] = "Tolliver Brask, the Quartermaster"
	s.commit()
	var ch = s.selected
	check(ch == "custom:tolliver_brask" and m.get_entry("champions", old) == null, "champion id follows the name: " + ch)
	check(m.undo_stack.size() == undo + 1, "the whole rename is one undo step")
	var c = m.get_entry("champions", ch)
	var p = s.champ.kit.parts(ch)
	var names = []
	for kind in ["cards", "decks", "relics", "powers", "constellations"]:
		for id in p[kind]:
			check(id.begins_with("custom:tolliver_brask_"), "part moved: " + id)
			names.append(m.get_entry(kind, id)["name"])
	check(m.get_entry("cards", c["card"])["name"] == "Tolliver Brask, the Quartermaster", "the champion card takes the full name")
	check(names.has("Tolliver Brask, Ascended") and names.has("Tolliver Brask's Gambit") and names.has("Tolliver Brask's Keepsake"), "parts renamed: " + str(names))
	check(not str(names).contains("New Champion"), "nothing still says New Champion: " + str(names))
	check(m.get_entry("relics", c["signature_relic"])["text"].begins_with("Tolliver Brask only.") and m.get_entry("relics", c["signature_relic"])["champion"] == ch, "relic text and lock follow")
	check(str(c["level_rewards"][0]["text"]) == "Unlock the Tolliver Brask's Keepsake relic", "level reward text follows: " + str(c["level_rewards"]))
	check(m.validate_all().is_empty() and s.champ.kit.check(ch)["errors"].is_empty(), "still valid: " + str(m.validate_all()))
	s.on_undo()
	check(m.get_entry("champions", old) != null and m.get_entry("champions", ch) == null, "undo brings the old champion back")
	ui.free()
	completed = true

func test_value_builder_round_trips():
	var cases = [[3, ["number", 3, 1, 0]], [{"count": "allies"}, ["count", {"count": "allies"}, 1, 0]],
		[{"add": [{"counter": "omens"}, 2]}, ["counter", {"counter": "omens"}, 1, 2]],
		[{"add": [{"mul": [{"count": "hand"}, 2]}, -1]}, ["count", {"count": "hand"}, 2, -1]],
		[{"counter": "kills", "scope": "adventure"}, ["counter", {"counter": "kills", "scope": "adventure"}, 1, 0]],
		[{"max": [1, {"count": "allies"}]}, ["advanced", {"max": [1, {"count": "allies"}]}, 1, 0]]]
	for c in cases:
		var parts = StudioScreen.value_parts(c[0])
		check(parts == c[1], "split %s: %s" % [JSON.stringify(c[0]), str(parts)])
		if parts[0] != "advanced" and parts[0] != "number":
			check(StudioScreen.value_join(parts[1], parts[2], parts[3]) == c[0], "joined back: " + JSON.stringify(c[0]))
	completed = true

func test_not_and_any_conditions_are_editable():
	var ui = _studio("conds")
	var s = ui.studio
	s.select_kind("cards")
	s.on_new()
	s.working["abilities"] = [{"trigger": "ally_dies", "conditions": [{"type": "not", "condition": {"type": "event_unit_has_keyword", "keyword": "ephemeral"}},
		{"type": "any", "conditions": [{"type": "event_unit_is_champion"}, {"type": "chance", "percent": 25}]}],
		"effects": [{"op": "draw", "amount": 1}]}]
	s.commit()
	var shown = _find_option(ui.screen_root, "(event_unit_has_keyword)")
	check(shown != null, "the condition inside NOT has its own picker")
	check(_find_option(ui.screen_root, "(chance)") != null and _find_option(ui.screen_root, "(event_unit_is_champion)") != null, "each condition inside ANY has a picker")
	# Picking a new kind inside NOT replaces the inner condition.
	var i = range(shown.item_count).filter(func(k): return shown.get_item_text(k).contains("(event_is_other)"))[0]
	shown.select(i)
	shown.item_selected.emit(i)
	check(s.model.get_entry("cards", s.selected)["abilities"][0]["conditions"][0]["condition"]["type"] == "event_is_other", "inner condition changed")
	check(Vocab.default_condition("compare")["op"] == ">=" and Describe.condition(db, {"type": "compare", "left": 1, "right": 2}).contains(">="), "compare shows its sign")
	check(s.model.validate_all().is_empty(), "valid: " + str(s.model.validate_all()))
	ui.free()
	completed = true

func test_keywords_tab_makes_a_working_keyword():
	var m = StudioModel.new(db, "user://test_studio_gaps_kw")
	for k in StudioModel.KINDS:
		m.pack[k] = {}
	var kw = m.create("keywords", "Omen-Touched")
	var e = m.get_entry("keywords", kw).duplicate(true)
	e["abilities"] = [{"trigger": "on_summon", "effects": [{"op": "add_counter", "counter": "omens", "amount": 1}]}]
	e["text"] = "When I'm summoned: Add 1 to counter omens."
	m.update("keywords", kw, e)
	var card = m.create("cards", "Star-Chart Acolyte")
	var c = m.get_entry("cards", card).duplicate(true)
	c["cost"] = 0
	c["keywords"] = [kw]
	m.update("cards", card, c)
	check(m.validate_all().is_empty(), "keyword and card valid: " + str(m.validate_all()))
	check(m.save_pack(), "saved")
	var db2 = CardDB.new()
	db2.load_pack("res://content/base")
	var problems = db2.load_user_pack(m.dir())
	check(problems.is_empty() and db2.keywords.has(kw), "the keyword loads into the game: " + str(problems))
	var g = Combat.new(db2, 3)
	var deck = []
	for i in range(20):
		deck.append(card)
	g.setup({"player": {"cards": deck, "nexus": 20, "powers": []}, "enemy": {"deck": "base:deck_kael", "nexus": 20, "powers": []}})
	g.apply({"type": "mulligan", "player": 0, "indices": []})
	g.apply({"type": "mulligan", "player": 1, "indices": []})
	if g.priority != 0:
		g.apply({"type": "pass", "player": 1})
	var at = g.players[0]["hand"].find(card)
	check(at >= 0 and g.apply({"type": "play", "player": 0, "index": at, "target": -1}), "the card is played: " + g.error)
	check(int(g.players[0]["counters"].get("omens", 0)) == 1, "the keyword's ability fired: " + str(g.players[0]["counters"]))
	completed = true

func test_pictures_for_any_card_and_export_as_pack():
	var ui = _studio("export")
	var s = ui.studio
	var m = s.model
	s.select_kind("cards")
	s.on_new()
	s.working["name"] = "Vigil Lantern"
	s.working["type"] = "landmark"
	s.commit()
	var lantern = s.selected
	var art = s.champ.kit.picture_choices("")[0][1]
	check(s.use_card_picture(art) == "", "a follower/landmark gets a picture from the game's art")
	var img = StudioModel.image_of(m.get_entry("cards", lantern))
	check(img.begins_with("images/") and FileAccess.file_exists("%s/%s" % [m.dir(), img]), "the picture is copied into the pack: " + img)
	s.select_kind("champions")
	s.on_new()
	s.working["name"] = "Ysmay Candlewright"
	s.commit()
	var path = "user://test_studio_gaps_export/studio_champions.json"
	var r = m.export_as_pack(path, "Studio Champions")
	check(r["ok"] and r["id"] == "studio_champions", "exported as a pack: " + str(r))
	check(not FileAccess.get_file_as_string(path).contains("\"custom:"), "no studio ids left in the file")
	check(StudioModel.pack_id_for("custom") == "custom_pack" and StudioModel.pack_id_for("  ") == "", "pack ids never clash with the studio's own")
	var root = "user://test_studio_gaps_packs"
	var pm = PackManager.new(root)
	if pm.pack_ids().has("studio_champions"):
		pm.delete_pack("studio_champions")
	var inst = pm.import_pack(path)
	check(inst["ok"], "the Packs screen installs it: " + str(inst))
	check(FileAccess.file_exists("%s/studio_champions/%s" % [root, img]), "its pictures come along")
	var db2 = CardDB.new()
	db2.load_pack("res://content/base")
	pm.load_into(db2)
	check(db2.champions.has("studio_champions:ysmay_candlewright") and db2.cards.has("studio_champions:vigil_lantern"), "the pack's champion and cards load")
	check(db2.art_file("studio_champions:vigil_lantern").ends_with(img.get_file()), "the card shows its picture from the pack: " + db2.art_file("studio_champions:vigil_lantern"))
	check(pm.problems.is_empty(), "no problems: " + str(pm.problems))
	ui.free()
	completed = true

func test_item_rewards_on_deck_cards_and_spell_targets_on_the_champion_page():
	var ui = _studio("items")
	var s = ui.studio
	var page = s.champ
	s.select_kind("champions")
	s.on_new()
	var ch = s.selected
	var deck = s.model.get_entry("decks", s.working["starter_deck"])
	page.new_reward["kind"] = "items"
	page.select_tab("levels")
	var on_card = null
	for o in ui.screen_root.find_children("*", "OptionButton", true, false):
		if _options(o).any(func(t): return t.contains("(base:recruit)")):
			on_card = o
	check(on_card != null, "a starting-deck card can carry a card item reward")
	check(page.add_reward(6, "items", "base:item_champions_crest", "base:recruit"), "item reward on a deck card added")
	var b = page.kit.bonuses(ch, 10, 0)
	check(b["items"].any(func(x): return x["card"] == "base:recruit"), "the reward reaches the adventure deck: " + str(b["items"]))
	page.select_tab("cards")
	check(_find_option(ui.screen_root, "An enemy unit  (enemy_unit)") != null, "the champion spell's target reads in words")
	var labels = ui.screen_root.find_children("*", "Label", true, false).map(func(l): return l.text)
	check(labels.has("Second target"), "the champion spell can take a second target on the champion page")
	check(deck != null, "deck exists")
	ui.free()
	completed = true
