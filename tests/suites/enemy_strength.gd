extends "res://tests/suite.gd"
# Enemy strength modifier (settings "enemy_strength", 2026-12-05): enemy units, champions and effect numbers scaled
# on top of the Power Fantasy level; the player's side and Nexus health stay as they are.
const PowerFantasy = preload("res://src/engine/power_fantasy.gd")
const SettingsModel = preload("res://src/ui/settings_model.gd")

func _cfg(strength):
	return {"enemy_strength": strength, "power_fantasy": PowerFantasy.NORMAL,
		"player": {"deck": "base:deck_kael", "nexus": 20, "powers": []},
		"enemy": {"deck": "base:deck_kael", "nexus": 20, "powers": []}}

func test_enemy_strength_scales_enemy_side_only():
	var Combat = load("res://src/engine/combat.gd")
	var g = Combat.new(db, 7)
	g.setup(_cfg(0.7))
	check(is_equal_approx(g.players[1]["pf"]["unit_stats"], 0.7), "enemy units at 70%")
	check(is_equal_approx(g.players[1]["pf"]["effects"], 0.7), "enemy effects at 70%")
	check(is_equal_approx(g.players[0]["pf"]["unit_stats"], 1.0), "your units as printed")
	check(g.players[1]["nexus"] == 20, "enemy Nexus health is not cut")
	var mine = g.summon(0, "base:troll")
	var theirs = g.summon(1, "base:troll")
	check(g.power_of(theirs) < g.power_of(mine) or g.health_of(theirs) < g.health_of(mine), "the enemy's copy is weaker")
	completed = true

func test_enemy_strength_setting_and_default():
	check(SettingsModel.value({}, "enemy_strength") == "weaker", "enemies are weaker by default")
	check(is_equal_approx(PowerFantasy.enemy_strength("weaker"), 0.85), "weaker = 85%")
	check(is_equal_approx(PowerFantasy.enemy_strength("printed"), 1.0), "as printed = 100%")
	check(is_equal_approx(PowerFantasy.enemy_strength("nonsense"), 0.85), "unknown values fall back to the default")
	var m = PowerFantasy.with_strength({"unit_stats": 1.2}, 0.5)
	check(is_equal_approx(m["unit_stats"], 0.6) and is_equal_approx(m["effects"], 0.5), "folds into the growth multiplier")
	check(not m.has("nexus"), "Nexus untouched")
	completed = true
