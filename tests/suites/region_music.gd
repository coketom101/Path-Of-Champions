extends "res://tests/suite.gd"
# Region music batch 1 (2026-12-05): every base region and every Worlds Beyond set has its own map music, most have
# battle music too (track field region_slots), and battles outside adventures use the enemy champion's region.
const MusicLibrary = preload("res://src/content/music_library.gd")
const Validator = preload("res://src/content/validator.gd")

const BASE_REGIONS = ["Crimson Reach", "Iron Dominion", "Frostmere", "Gearhaven", "Cinderholt", "Hollowfen", "Saltspire", "Starweald", "Thornwild"]
const BEYOND_SETS = ["The Starfall", "The Moonward Isles", "Hikari Academy", "The Ashfall Frontier", "The Gaslit Veil", "The Gilded Necropolis"]

func test_every_region_has_map_music():
	var lib = MusicLibrary.new(db)
	for region in BASE_REGIONS + BEYOND_SETS:
		var maps = lib.regional({"id": "t:adv", "region": region}, "", "map")
		check(not maps.is_empty(), "%s has map music" % region)
		var t = lib.track_for({"slot": "map", "adventure": {"id": "t:" + region, "region": region}})
		check(maps.has(t), "%s's map plays its own music (%s)" % [region, t])
		for id in maps:
			check(lib.stream(id) != null, "%s loads" % id)
	for region in BEYOND_SETS + ["Crimson Reach", "Gearhaven", "Cinderholt", "Starweald", "Thornwild", "Iron Dominion"]:
		check(not lib.regional({"region": region}, "", "battle").is_empty(), "%s has battle music" % region)
	completed = true

func test_region_battles_alternate_with_the_battle_pool():
	var lib = MusicLibrary.new(db)
	var adv = {"id": "t:reach", "region": "Crimson Reach"}
	var picks = []
	for i in range(4):
		picks.append(lib.track_for({"slot": "battle", "adventure": adv}))
	check(picks[0] == "base:music_crimson_reach_battle" and picks[2] == "base:music_crimson_reach_battle", "every other battle in the Reach plays its battle track: " + str(picks))
	check(lib.pool("battle").has(picks[1]) and lib.pool("battle").has(picks[3]), "the battles between use the normal battle pool")
	check(not lib.regional(adv, "", "map").has("base:music_crimson_reach_battle"), "battle tracks stay off the map")
	check(lib.pool("battle").has(lib.track_for({"slot": "battle", "adventure": {"id": "t:fm", "region": "Frostmere"}})), "a region without battle music uses the pool")
	var boss = lib.track_for({"slot": "boss", "adventure": adv})
	check(lib.pool("boss").has(boss), "bosses keep the boss music")
	# Outside an adventure the battle's own region decides; an adventure's region wins over it.
	check(lib.track_for({"slot": "battle", "region": "Hikari Academy"}) == "base:music_hikari_battle", "a Play local battle against a Hikari champion plays Hikari music")
	check(lib.track_for({"slot": "battle", "adventure": {"id": "t:reach2", "region": "Crimson Reach"}, "region": "The Starfall"}) == "base:music_crimson_reach_battle", "the adventure's region wins over the champion's")
	completed = true

func test_main_passes_the_battle_region():
	var ui = make_ui(5)
	var req = ui.music_request()
	check(req["ctx"].has("region") and req["ctx"]["region"] == ui._battle_region(), "a battle outside an adventure asks for its champions' region: " + str(req["ctx"].get("region")))
	completed = true

func test_region_slots_are_checked():
	var v = Validator.new(db)
	var good = {"id": "t:m", "name": "x", "author": "y", "license": "CC0", "file": "music/x.ogg", "regions": ["Hollowfen"], "region_slots": ["map", "battle"]}
	check(v.validate("music", good, {}).is_empty(), "map and battle are region slots: " + str(v.validate("music", good, {})))
	var bad = good.duplicate()
	bad["region_slots"] = ["lobby"]
	check(not v.validate("music", bad, {}).is_empty(), "an unknown region slot is refused")
	completed = true
