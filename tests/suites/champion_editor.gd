extends "res://tests/suite.gd"
# The studio's champion workshop: ChampionKit (build, gather, copy, rename, delete, check, export, playtest)
# and the champion page in the studio (every tab, multi-entry undo, forms, rewards, variants, picture, playtest).
const StudioModel = preload("res://src/studio/studio_model.gd")
const ChampionKit = preload("res://src/studio/champion_kit.gd")
const Validator = preload("res://src/content/validator.gd")

func _model(name):
	var root = "user://test_champion_kit_" + name
	for sub in ["/custom/images", "/custom"]:
		if DirAccess.dir_exists_absolute(root + sub):
			for f in DirAccess.get_files_at(root + sub):
				DirAccess.remove_absolute(root + sub + "/" + f)
	return StudioModel.new(db, root)

func _play_out(g):
	var bot = AIPlayer.new("midrange")
	var steps = 0
	while g.phase != "over" and steps < 3000 and g.error == "":
		steps += 1
		var p = g.priority
		if g.phase == "mulligan":
			p = 0 if not g.players[0]["mulligan_done"] else 1
		if not g.apply(bot.choose(g, p)):
			break
	return g.phase == "over" and g.error == ""

func test_new_champion_is_complete_and_playable():
	var m = _model("new")
	var kit = ChampionKit.new(m)
	var undo_before = m.undo_stack.size()
	var ch = kit.create("Ember Warden, the Test", "Cinderholt")
	check(ch == "custom:ember_warden", "champion id from the short name: " + ch)
	check(m.undo_stack.size() == undo_before + 1, "the whole champion is one undo step")
	var p = kit.parts(ch)
	check(p["cards"].size() == 3 and p["decks"].size() == 1 and p["constellations"].size() == 1 and p["powers"].size() == 3 and p["relics"].size() == 1,
		"card, level-up form, spell, deck, constellation, 3 star powers and relic: " + str(p))
	check(m.validate_all().is_empty(), "every part is valid: " + str(m.validate_all()))
	var result = kit.check(ch)
	check(result["errors"].is_empty() and result["warnings"].is_empty(), "nothing left to do: " + str(result))
	var c = m.get_entry("champions", ch)
	check(c["region"] == "Cinderholt" and c["champion_spell"] == p["cards"][2], "region and champion spell set")
	check(kit.level_rows(ch).size() == 50 and kit.level_rows(ch)[8]["own"].size() == 1, "50 level rows; the relic unlocks at level 9")
	# Star levels: 1 star gives the 1-star power; 3 stars replace it with the 3-star power; bonus stars add Nexus.
	var p1 = m.get_entry("constellations", p["constellations"][0])["nodes"][0]["effect"]["powers"][0]
	var b1 = kit.bonuses(ch, 1, 1)
	var b3 = kit.bonuses(ch, 1, 3)
	var b6 = kit.bonuses(ch, 1, 6, "", false)
	check(b1["powers"] == [p1], "1 star: the 1-star power")
	check(not b3["powers"].has(p1) and b3["powers"].size() == 1, "3 stars: the 3-star power replaces it")
	check(b3["max_nexus"] == 4 and b6["max_nexus"] == 2, "bonus stars count only when on: %d / %d" % [b3["max_nexus"], b6["max_nexus"]])
	check(kit.bonuses(ch, 50, 0)["relic_slots"] == 3, "the level template still applies")
	check(m.undo() and m.get_entry("champions", ch) == null and m.get_entry("cards", p["cards"][0]) == null, "undo removes every part")
	check(m.redo() and kit.part_count(ch) == 10, "redo brings them back")
	# Saved, the pack loads into the game and a playtest at 6 stars plays to the end.
	check(m.save_pack(), "saved")
	var db2 = CardDB.new()
	db2.load_pack("res://content/base")
	var problems = db2.load_user_pack(m.dir())
	check(problems.is_empty() and db2.champions.has(ch) and db2.constellations.has(p["constellations"][0]), "champion loads into the game: " + str(problems))
	var cfg = kit.playtest_config(ch, {"stars": 6, "level": 30})
	check(cfg["player"]["powers"].has(c["signature_relic"]) and cfg["player"]["nexus"] > 20, "playtest has the relic and bonuses")
	var g = Combat.new(db2, 7)
	g.setup(cfg)
	check(_play_out(g), "the new champion plays a battle to the end")
	completed = true

func test_copy_a_base_champion():
	var m = _model("copy")
	var kit = ChampionKit.new(m)
	var ch = kit.duplicate("base:champ_veyra", "Rowan, the Grey Vow")
	check(ch.begins_with("custom:") and m.is_custom("champions", ch), "copied champion: " + ch)
	var c = m.get_entry("champions", ch)
	var card = m.get_entry("cards", c["card"])
	check(m.is_custom("cards", c["card"]) and card["champion"] and card["name"].begins_with("Rowan"), "own champion card, renamed: " + card["name"])
	check(m.is_custom("cards", card["level_up"]["into"]), "level-up form copied too")
	var deck = m.get_entry("decks", c["starter_deck"])
	check(m.is_custom("decks", c["starter_deck"]) and deck["champion"] == c["card"] and deck["cards"].has(c["card"]) and not deck["cards"].has("base:veyra"),
		"deck points at the copied card")
	var shared = deck["cards"].keys().filter(func(id): return id.begins_with("base:"))
	check(not shared.is_empty() and db.cards.has(shared[0]), "shared deck cards stay base cards: " + str(shared))
	var consts = kit.constellations_of(ch)
	check(consts.size() == ChampionKit.new(m).constellations_of("base:champ_veyra").size() and consts.size() >= 1, "every constellation variant copied")
	for cid in consts:
		check(m.is_custom("constellations", cid), "variant is the copy's own: " + cid)
	for pid in kit.parts(ch)["powers"]:
		check(m.is_custom("powers", pid) and m.get_entry("powers", pid)["champion"] == ch, "star power belongs to the copy: " + pid)
	check(m.get_entry("relics", c["signature_relic"])["champion"] == ch, "signature relic belongs to the copy")
	check(db.cards["base:veyra"]["name"].begins_with("Veyra") and db.champions["base:champ_veyra"]["card"] == "base:veyra", "base content untouched")
	check(m.validate_all().is_empty(), "copy is valid: " + str(m.validate_all()))
	check(kit.check(ch)["errors"].is_empty(), "copy has no problems: " + str(kit.check(ch)))
	completed = true

func test_renaming_a_champion_moves_its_references():
	var m = _model("rename")
	var kit = ChampionKit.new(m)
	var ch = kit.create("Hollow Saint")
	var e = m.get_entry("champions", ch).duplicate(true)
	e["id"] = "custom:hollow_saint_v2"
	check(m.update("champions", ch, e), "renamed")
	var p = kit.parts("custom:hollow_saint_v2")
	check(p["constellations"].size() == 1 and p["powers"].size() == 3 and p["relics"].size() == 1, "parts follow the new id: " + str(p))
	check(m.get_entry("relics", p["relics"][0])["champion"] == "custom:hollow_saint_v2", "relic lock follows")
	check(m.validate_all().is_empty(), "still valid: " + str(m.validate_all()))
	completed = true

func test_delete_keeps_parts_used_elsewhere():
	var m = _model("delete")
	var kit = ChampionKit.new(m)
	var ch = kit.create("Lantern Keeper")
	var p = kit.parts(ch)
	var eid = m.create("encounters", "Uses The Deck")
	var enc = m.get_entry("encounters", eid).duplicate(true)
	enc["player"]["deck"] = p["decks"][0]
	m.update("encounters", eid, enc)
	var removed = kit.delete(ch)
	check(m.get_entry("champions", ch) == null and removed > 1, "champion removed with parts: %d" % removed)
	check(m.get_entry("decks", p["decks"][0]) != null, "deck an encounter uses stays")
	check(m.get_entry("cards", p["cards"][0]) != null and m.get_entry("cards", p["cards"][1]) != null, "cards the kept deck needs stay (and their forms)")
	check(m.get_entry("constellations", p["constellations"][0]) == null and m.get_entry("powers", p["powers"][0]) == null, "stars and star powers go")
	check(m.undo() and m.get_entry("champions", ch) != null and kit.part_count(ch) == 10, "one undo restores it all")
	completed = true

func test_export_import_with_picture():
	var m = _model("export")
	var kit = ChampionKit.new(m)
	var ch = kit.create("Tide Caller")
	check(kit.set_picture(ch, "res://README.md") != "", "a non-picture is refused")
	var big = Image.create(1000, 800, false, Image.FORMAT_RGB8)
	big.fill(Color(0.2, 0.4, 0.8))
	big.save_png("user://test_champion_picture.png")
	check(kit.set_picture(ch, "user://test_champion_picture.png") == "", "picture set")
	var card = m.get_entry("cards", m.get_entry("champions", ch)["card"])
	var path = kit.picture_of(card["id"])
	check(Validator.valid_image_path(card["art"]["image"]) and FileAccess.file_exists(path), "picture copied into the pack: " + path)
	var img = Image.load_from_file(ProjectSettings.globalize_path(path))
	check(img != null and img.get_width() == ChampionKit.PICTURE_WIDTH, "shrunk to card size")
	var form = m.get_entry("cards", card["level_up"]["into"])
	check(form["art"].get("image", "") == card["art"]["image"], "level forms share the picture")
	check(kit.export_to(ch, "user://test_champion_export.json"), "exported")
	var data = JSON.parse_string(FileAccess.get_file_as_string("user://test_champion_export.json"))
	check(data["images"].has(card["art"]["image"]), "picture travels inside the file")
	var other = _model("import")
	var r = other.import_from("user://test_champion_export.json")
	check(r["errors"].is_empty() and r["added"] == 10, "whole champion imported: " + str(r))
	check(FileAccess.file_exists("%s/%s" % [other.dir(), card["art"]["image"]]), "picture written into the importing pack")
	check(ChampionKit.new(other).check(ch)["errors"].is_empty(), "imported champion has no problems")
	# A bundle with a bad picture keeps the content and skips the picture.
	data["images"] = {"images/evil.png": Marshalls.raw_to_base64("not a picture".to_utf8_buffer()), "../outside.png": "AAAA"}
	var f = FileAccess.open("user://test_champion_bad_images.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(data))
	f.close()
	var third = _model("import_bad")
	var r3 = third.import_from("user://test_champion_bad_images.json")
	check(r3["added"] == 10 and r3["errors"].size() == 2, "bad pictures skipped: " + str(r3["errors"]))
	check(not FileAccess.file_exists(third.dir() + "/images/evil.png"), "nothing written for them")
	check(not kit.clear_picture(ch) or not m.get_entry("cards", card["id"]).get("art", {}).has("image"), "back to the emblem")
	completed = true

func test_validator_checks_champion_fields():
	var m = _model("validate")
	var kit = ChampionKit.new(m)
	var ch = kit.create("Rule Breaker")
	var v = Validator.new(db)
	var good = m.get_entry("champions", ch)
	var cases = [
		["champion_spell", good["card"], "the champion spell must be a spell"],
		["forms", ["base:bolt"], "must be a unit"],
		["unlock", {"wins": 3}, "unknown unlock rule"],
		["unlock", {"champion_level": {ch: 5}}, "unlock needs an unknown champion"],
		["level_rewards", [{"level": 1, "reward": {"max_nexus": 1}}], "level must be 2 to 50"],
		["level_rewards", [{"level": 4, "reward": {"gold_rain": 1}}], "unknown effect"],
		["level_rewards", [{"level": 4, "reward": {"cards": ["base:nope"]}}], "unknown card"]]
	for c in cases:
		var e = good.duplicate(true)
		e[c[0]] = c[1]
		var errs = v.validate("champions", e, m.pack)
		check(" ".join(PackedStringArray(errs)).contains(c[2]), "%s rejected: %s" % [c[0], errs])
	check(v.validate("champions", good, m.pack).is_empty(), "the good one passes")
	completed = true

func test_champion_page_every_tab_and_playtest():
	var ui = runner.make_studio_ui("champion_page")
	ui.show_studio()
	var s = ui.studio
	var page = s.champ
	s.select_kind("champions")
	s.on_new()
	var ch = s.selected
	check(ch.begins_with("custom:") and s.model.is_custom("champions", ch), "New makes a whole champion")
	for t in page.TABS:
		var before = ui.render_count
		page.select_tab(t[0])
		check(ui.render_count == before + 1 and page.tab == t[0], "tab renders: " + t[0])
	check(s._can_playtest(), "a new champion can be playtested")
	# A change to a part and a change to the champion are each one undo step.
	page.select_tab("cards")
	var cid = s.working["card"]
	page.sub("cards", cid)["power"] = 7
	s.commit()
	check(s.model.get_entry("cards", cid)["power"] == 7, "card edit from the champion page")
	s.on_undo()
	check(s.model.get_entry("cards", cid)["power"] == 3, "undone")
	s.working["name"] = "Ash Herald"
	s.commit()
	# a new champion's automatic id (and its parts' ids) follow the name
	check(s.selected == "custom:ash_herald" and s.model.get_entry("champions", ch) == null, "id follows the new name: " + s.selected)
	ch = s.selected
	cid = s.working["card"]
	check(s.model.get_entry("champions", ch)["name"] == "Ash Herald" and cid == "custom:ash_herald_card", "name saved, parts moved: " + cid)
	# Forms: a second level-up form turns the rule into branching paths; an extra form joins the champion's cards.
	page.new_form(page.sub("cards", cid), true)
	var card = s.model.get_entry("cards", cid)
	check(card.has("level_paths") and card["level_paths"].size() == 2 and not card.has("level_up"), "two level-up paths")
	page.new_form(page.sub("cards", cid), false)
	check(s.model.get_entry("champions", ch)["forms"].size() == 1, "extra form listed")
	check(page.kit.parts(ch)["cards"].size() == 5, "forms count as the champion's cards")
	check(s.model.validate_all().is_empty(), "still valid: " + str(s.model.validate_all()))
	page.open_form = page.kit.parts(ch)["cards"][1]
	page.select_tab("cards")
	# Spell, rewards, variants and the relic.
	page.select_tab("levels")
	var n = s.model.get_entry("champions", ch)["level_rewards"].size()
	check(page.add_reward(5, "max_nexus") and s.model.get_entry("champions", ch)["level_rewards"].size() == n + 1, "level reward added")
	check(not page.add_reward(6, "cards"), "a card reward needs a card")
	check(page.add_reward(6, "items", "base:item_champions_crest", cid), "card item reward added")
	page.select_tab("levels")
	page.select_tab("stars")
	page.new_variant()
	check(page.kit.constellations_of(ch).size() == 2, "second constellation variant")
	var defaults = page.kit.constellations_of(ch).filter(func(x): return s.model.get_entry("constellations", x).get("default", false))
	check(defaults.size() == 1, "only one default")
	var con = page.sub("constellations", page.variant)
	var star2 = page._main_star(con, 2)
	star2["effect"] = {"powers": [page.new_star_power(2)]}
	s.commit()
	check(page.kit.parts(ch)["powers"].size() == 4, "a new star power on star 2")
	page.select_tab("relic")
	page.select_tab("overview")
	page.gallery_open = true
	s.show()
	var pics = page.kit.picture_choices("veyra")
	check(not pics.is_empty(), "game art to borrow")
	check(page.use_picture(pics[0][1]) == "" and not page.gallery_open, "borrowed a picture")
	check(s.model.validate_all().is_empty(), "valid after all edits: " + str(s.model.validate_all()))
	# Open a part in its own editor and come back.
	s.open_part("constellations", page.variant)
	check(s.kind == "constellations" and s.return_to == ["champions", ch], "part opened with a way back")
	s.go_back()
	check(s.kind == "champions" and s.selected == ch, "back on the champion")
	# Playtest at 3 stars: saves, loads and starts a battle with the star powers.
	page.test["stars"] = 3
	page.test["level"] = 10
	page.select_tab("test")
	var expect = page.kit.bonuses(ch, 10, 3)["powers"]
	check(page.playtest(), "playtest starts")
	check(ui.screen == "combat" and ui.battle_name.contains("Ash Herald") and ui.battle_name.contains("3 stars"), "battle named: " + ui.battle_name)
	check(ui.db.champions.has(ch), "champion loaded into the game")
	for pid in expect:
		check(ui.battle_config["player"]["powers"].has(pid), "star power in the battle: " + pid)
	ui.show_studio()
	completed = true

func test_base_champion_page_copies_everything():
	var ui = runner.make_studio_ui("champion_base")
	ui.show_studio()
	var s = ui.studio
	s.select_kind("champions")
	s.select_entry("base:champ_veyra")
	check(not s._can_playtest(), "base champions are read-only")
	s.on_duplicate()
	check(s.model.is_custom("champions", s.selected) and s.champ.kit.part_count(s.selected) >= 8, "Duplicate copies the whole champion: %d parts" % s.champ.kit.part_count(s.selected))
	var ch = s.selected
	s.on_delete()
	check(s.selected == "" and s.model.get_entry("champions", ch) == null, "Delete removes it")
	s.on_undo()
	check(s.model.get_entry("champions", ch) != null, "and Undo brings it back")
	completed = true
