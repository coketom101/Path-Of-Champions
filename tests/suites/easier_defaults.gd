extends "res://tests/suite.gd"
# Easier by default (Thomas, 2026-12-04): new profiles play at the Story power level against the Easy AI,
# and Story makes your side stronger and enemies a little weaker. Both stay changeable in Settings.
const PowerFantasy = preload("res://src/engine/power_fantasy.gd")

func test_story_level_helps_the_player():
	var me = PowerFantasy.side(db, "base:power_story", "player")
	var foe = PowerFantasy.side(db, "base:power_story", "enemy")
	check(me["nexus"] > 1.0 and me["champion_stats"] > 1.0 and me["level_up_needed"] < 1.0, "your side is sturdier and levels faster")
	check(foe["unit_stats"] < 1.0 and foe["nexus"] < 1.0, "enemies are a little weaker")
	check(PowerFantasy.scale(1, foe["unit_stats"]) >= 1, "a 1-health enemy keeps its 1 health")
	completed = true

func test_new_profiles_default_to_story_and_easy():
	var ui = make_ui(3)
	ui.profile["settings"].erase("power_fantasy")
	ui.profile["settings"].erase("ai_difficulty")
	check(ui.power_fantasy() == "base:power_story", "Story by default: " + ui.power_fantasy())
	check(ui.ai_level({}) == "easy", "Easy AI by default")
	check(ui.ai_level({"ai_level": "hard"}) == "hard", "an encounter can still ask for Hard")
	ui.profile["settings"]["power_fantasy"] = "base:power_normal"
	ui.profile["settings"]["ai_difficulty"] = "normal"
	check(ui.power_fantasy() == "base:power_normal" and ui.ai_level({}) == "normal", "a chosen setting wins")
	completed = true

func test_story_battle_scales_both_sides():
	var deck = []
	for i in range(30):
		deck.append("base:recruit")
	var g = Combat.new(db, 4)
	g.setup({"power_fantasy": "base:power_story", "player": {"cards": deck}, "enemy": {"cards": deck}})
	check(g.players[0]["nexus"] > g.players[1]["nexus"], "your Nexus is bigger: %d vs %d" % [g.players[0]["nexus"], g.players[1]["nexus"]])
	completed = true
