extends SceneTree
# Dev tool: screens of the Weekly Cache, world chapters, upgrade choices, the shop upgrade ware and relic upgrades.
# xvfb-run -a godot --path . --audio-driver Dummy -s tools/systems_shots.gd -- <cache|chapter|checkpoint|upgrade|shop|relics|marks> <out.png>
var ui
var frames = 0
var scenario = "cache"
var out = "user://systems_shot.png"
const NOW = 1796342400

func _initialize():
	var args = OS.get_cmdline_user_args()
	scenario = args[0] if args.size() > 0 else "cache"
	if args.size() > 1:
		out = args[1]
	load("res://src/ui/card_widget.gd").art_budget_usec = 0
	var dir = "user://systems_shot_profiles"
	if DirAccess.dir_exists_absolute(dir):
		for f in DirAccess.get_files_at(dir):
			DirAccess.remove_absolute(dir + "/" + f)
	ui = load("res://src/ui/main.gd").new()
	ui.save_root = dir
	ui.size = Vector2(1280, 800)
	root.add_child(ui)

func _process(_delta):
	frames += 1
	if frames == 2:
		_setup()
	if frames == 12:
		root.get_texture().get_image().save_png(out)
		quit()
	return false

func _world():
	ui.profile["adventures"]["won"] = 5
	ui.start_mode("base:world_long_ember", "base:champ_veyra", 3)

func _win_chapter():
	var run = ui.run
	for n in run.adventure()["nodes"]:
		if n["next"].is_empty():
			run.state["node"] = n["id"]
	run.state["status"] = "combat"
	run.state["combat"] = {"seed": 1, "history": []}
	run.finish_combat(0, 14)
	while run.state["status"] == "reward":
		run.choose_reward(-1)

func _setup():
	ui.clock_override = NOW
	ui.profile["settings"]["enemy_pace"] = "instant"
	match scenario:
		"cache":
			var v = ui.vault()
			v.record({"battles_won": 30, "bosses_won": 6, "adventures_won": 2}, NOW - 8 * 86400)
			v.refresh(NOW)
			v.record({"battles_won": 12, "elites_won": 2, "bosses_won": 2, "adventures_won": 1}, NOW)
			ui.menus.show_cache()
		"cache_pick":
			var v = ui.vault()
			v.record({"battles_won": 30, "bosses_won": 6, "adventures_won": 2}, NOW - 8 * 86400)
			v.refresh(NOW)
			ui.menus.show_cache()
			ui.menus.cache_screen._on_open(0)
		"chapter":
			_world()
			_win_chapter()
			ui.show_run()
		"checkpoint":
			_world()
			_win_chapter()
			ui.run.next_chapter()
			ui.run.state["revives"] = 0
			ui.run.state["status"] = "defeated"
			ui.run.state["node"] = ui.run.adventure()["start"]["nodes"][0]
			ui.show_run()
		"upgrade":
			_world()
			ui.run.state["node"] = ui.run.adventure()["start"]["nodes"][0]
			ui.run._grant({"choose": "upgrade", "count": 3})
			ui.show_run()
		"shop":
			_world()
			ui.run.state["gold"] = 200
			ui.run.state["status"] = "shop"
			ui.run.state["offer"] = ui.run._make_shop({})
			ui.show_run()
		"relics":
			for rid in ["base:relic_ember_coal", "base:relic_war_horn", "base:relic_whetstone", "base:relic_sturdy_boots"]:
				ui.progression.grant_relic(rid)
			ui.progression.add_currency("gemstones", 400)
			ui.progression.add_currency("stardust", 400)
			ui.progression.upgrade_relic("base:relic_ember_coal")
			ui.progression.equip_relic("base:champ_veyra", 0, "base:relic_ember_coal")
			ui.menus.champion_tab = "relics"
			ui.menus.show_champions("base:champ_veyra")
		"marks":
			var champ = "base:champ_veyra"
			var c = ui.progression.active_constellation(champ)
			ui.progression.profile["constellations"][c] = ui.db.constellations[c]["nodes"].filter(func(nd): return nd["kind"] == "star" and int(nd.get("star", 0)) <= 3).map(func(nd): return nd["id"])
			ui.progression.add_currency("gemstones", 400)
			ui.progression.add_currency("stardust", 400)
			var m = load("res://src/progression/marks.gd").new(ui.db, ui.progression)
			m.buy(m.own_mark(champ))
			m.bind(champ, m.own_mark(champ))
			ui.menus.champion_tab = "marks"
			ui.menus.show_champions(champ)
		"modes":
			ui.profile["adventures"]["won"] = 5
			ui.menus.show_modes()
