extends "res://tests/suite.gd"
# Themed AI art (2026-12-05): the boss loot pictures were replaced too (Worlds Beyond is checked in worlds_beyond.gd),
# and phones (imported pictures, no file to stamp) make new thumbnails when a new build changes pictures.

const ArtFolder = preload("res://src/content/art_folder.gd")
const CardWidget = preload("res://src/ui/card_widget.gd")

func test_boss_loot_has_pictures():
	var n = 0
	for id in db.cards:
		if db.cards[id].get("loot", false):
			n += 1
			check(ArtFolder.find("cards", id) != "", id + " has a picture")
	check(n >= 18, "every loot card checked: %d" % n)
	check(ArtFolder.find("relics", "base:relic_pit_hunters_fang") != "", "Pit Hunter's Fang picture")
	check(ArtFolder.find("powers", "base:power_treasure_hunters_hook") != "", "Treasure Hunter's Hook picture")
	completed = true

func test_imported_picture_thumbnails_follow_the_game_version():
	var p = "res://art/cards/no_such_picture_for_this_test.jpg"
	CardWidget._stamps.erase(p)
	var path = CardWidget._thumb_path(p, "small")
	var version = str(ProjectSettings.get_setting("application/config/version", ""))
	check(version != "" and str(CardWidget._stamps[p]).ends_with(version), "the stamp names the build: " + str(CardWidget._stamps[p]))
	CardWidget._stamps[p] = "imported_0.0.0-old"
	check(CardWidget._thumb_path(p, "small") != path, "an older build's thumbnail is a different file")
	CardWidget._stamps.erase(p)
	completed = true
