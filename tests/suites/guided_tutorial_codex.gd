extends "res://tests/suite.gd"
# The guided first adventure (tutorials.json "guided", src/tutorial/tutorial.gd + main.start_guided_tutorial) and
# the Codex (src/content/codex.gd + src/ui/codex_screen.gd).
const Tutorial = preload("res://src/tutorial/tutorial.gd")
const Codex = preload("res://src/content/codex.gd")

func _fresh_ui(name):
	var ui = load("res://src/ui/main.gd").new()
	ui.save_root = "user://test_guided_" + name
	ui.packs_root = "user://test_guided_packs_" + name
	ui._ready()
	ui.saves.delete_run(ui.PROFILE)
	ui.profile.erase("tutorials")
	ui.profile.erase("tutorial_prompted")
	ui.profile["adventures"]["started"] = 0
	return ui

func _find(node, name) -> Variant:
	if node.is_queued_for_deletion():
		return null
	if node.name == name:
		return node
	for c in node.get_children():
		var f = _find(c, name)
		if f != null:
			return f
	return null

func _guide_text(ui) -> String:
	var l = _find(ui.screen_root, "GuideText")
	return l.text if l != null else ""

func test_guided_adventure_data_is_valid():
	var guide = Tutorial.guided()
	check(not guide.is_empty(), "tutorials.json has a guided adventure")
	var problems = Tutorial.check_guided(guide, db)
	check(problems.is_empty(), "guided adventure data: %s" % [problems])
	var adv = guide["adventure"]
	var types = adv["nodes"].map(func(n): return n["type"])
	for t in ["encounter", "power", "shop", "healer", "boss"]:
		check(types.has(t), "the guided map teaches a %s stop" % t)
	for n in adv["nodes"]:
		if n["type"] in ["encounter", "elite", "boss"]:
			check(Tutorial.guided_lesson(guide, n["id"]) != null, "battle %s has coach steps" % n["id"])
	var waits = {}
	for id in guide["battles"]:
		for s in guide["battles"][id]:
			waits[s["wait"]] = true
	for w in ["play_unit", "pass", "attack", "block", "kill", "play_spell", "level_up", "win"]:
		check(waits.has(w), "a battle step teaches: " + w)
	check(Tutorial.guided_tip(guide, "map", "") != "" and Tutorial.guided_tip(guide, "map", "") == guide["tips"]["map:start"], "the first map tip")
	check(Tutorial.guided_tip(guide, "reward", "g1") == guide["tips"]["reward:g1"], "a tip for one stop")
	check(Tutorial.guided_tip(guide, "reward", "zz") == guide["tips"]["reward"], "falls back to the status tip")
	completed = true

func test_first_launch_offers_the_tutorial_and_skip_remembers():
	var ui = _fresh_ui("offer")
	check(ui.menus.wants_tutorial_offer(), "a new profile is offered the tutorial")
	ui.show_menu()
	check(_find(ui.screen_root, "TutorialOffer") != null, "the offer shows on the main menu")
	ui.skip_guided_tutorial()
	check(ui.profile.get("tutorial_prompted", false), "Skip is remembered")
	check(_find(ui.screen_root, "TutorialOffer") == null, "the offer is gone after Skip")
	ui.menus.show_tutorials()
	check(_find(ui.screen_root, "StartGuided") != null, "the guided adventure can be started from the Tutorial screen")
	ui.free()
	completed = true

func test_guided_adventure_plays_start_to_finish():
	var ui = _fresh_ui("play")
	var champ = Tutorial.guided()["champion"]
	var level_before = ui.progression.level(champ)
	var wins_before = ui.profile["wins"]
	ui.start_guided_tutorial()
	check(ui.run != null and ui.run.state.has("guided"), "a guided run starts")
	check(ui.screen == "adventure" and _guide_text(ui) == Tutorial.guided()["tips"]["map:start"], "the map shows the first tip: " + _guide_text(ui))
	check(_find(ui.screen_root, "SkipTutorial") != null, "the coach offers Skip")
	var bot = AIPlayer.new("aggressive", "hard")
	var stops = 0
	var battles = 0
	var tips_seen = {}
	while not ui.run.is_over() and stops < 40:
		stops += 1
		var st = ui.run.state["status"]
		tips_seen[_guide_text(ui)] = true
		match st:
			"map":
				var open = ui.run.available_nodes()
				ui.run.enter(open[open.size() - 1])   # the healer at the fork, to see both kinds of tip over the tests
				ui.show_run()
			"combat":
				battles += 1
				check(ui.tutorial != null and ui.tutorial.lesson.get("guided", false), "battle %s is coached" % ui.run.state["node"])
				var steps = 0
				while ui.game.phase != "over" and steps < 3000:
					steps += 1
					if ui.tutorial.current().get("wait", "") == "continue":
						ui.on_tutorial_continue()
						continue
					ui._do(bot.choose(ui.game, 0))
				ui._refresh()
				check(ui.game.winner == 0, "won battle %s" % ui.run.state["node"])
				check(ui.tutorial.finished, "a won battle finishes the coach in %s (step %d)" % [ui.run.state["node"], ui.tutorial.step])
				ui._on_battle_done()
			"reward":
				ui.run.choose_reward(0)
				ui.show_run()
			"shop", "healer":
				if st == "healer":
					ui.run.use_healer()
				else:
					ui.run.leave()
				ui.show_run()
			"defeated":
				ui.run.use_revive()
				ui.show_run()
			_:
				check(false, "unexpected status " + st)
				break
	check(ui.run.state["status"] == "won", "the guided adventure can be won (%s)" % ui.run.state["status"])
	check(battles >= 3, "three battles: %d" % battles)
	check(tips_seen.size() >= 5, "the coach changes its tip along the way: %d" % tips_seen.size())
	check(_guide_text(ui) == Tutorial.guided()["tips"]["won"], "the end screen congratulates")
	check(ui.profile.get("tutorials", {}).has(Tutorial.guided()["id"]), "the guided adventure is marked done")
	check(ui.progression.level(champ) == level_before and ui.profile["wins"] == wins_before, "no XP or win counts from the tutorial")
	check(int(ui.profile["adventures"]["started"]) == 0, "the tutorial is not counted as an adventure")
	ui.end_run()
	check(ui.run == null and ui.saves.load_run(ui.PROFILE) == null, "the run is cleared")
	check(not ui.menus.wants_tutorial_offer(), "no offer once done")
	ui.free()
	completed = true

func test_skip_tutorial_part_way_ends_the_run():
	var ui = _fresh_ui("skip")
	ui.start_guided_tutorial()
	ui.run.enter("g1")
	ui.show_run()
	check(ui.screen == "combat" and ui.tutorial != null, "in the first battle")
	ui._refresh()
	check(_find(ui.screen_root, "SkipTutorial") != null, "Skip shows in battle")
	ui.skip_guided_tutorial()
	check(ui.run == null and ui.saves.load_run(ui.PROFILE) == null and ui.screen == "menu", "Skip ends the guided run")
	ui.free()
	completed = true

func test_codex_covers_every_kind_and_pack_content():
	var ui = make_ui(5)
	var c = Codex.new(ui.db)
	for k in Codex.KINDS:
		check(c.count(k) > 0, "codex has %s: %d" % [k, c.count(k)])
	check(c.count("cards") == ui.db.content_card_ids().size(), "every content card is in the codex")
	check(c.count("champions") == ui.db.champions.size(), "every champion")
	check(c.count("keywords") == ui.db.keywords.size(), "every keyword")
	var sets = c.facets("cards")["sets"]
	for s in ["base", "expansion1", "beyond"]:
		check(sets.has(s), "cards from the %s pack show up" % s)
	check(c.facets("keywords")["sets"].has("beyond"), "pack keywords show up")
	# details for every entry build, and nothing is left without lore or a place to find it
	for k in Codex.KINDS:
		var no_lore = []
		var no_where = []
		for e in c.entries(k):
			var d = c.detail(k, e["id"])
			if str(d.get("lore", "")) == "":
				no_lore.append(e["id"])
			if d.get("where", []).is_empty():
				no_where.append(e["id"])
		check(no_lore.is_empty(), "%s all have lore: %s" % [k, no_lore.slice(0, 5)])
		check(no_where.is_empty(), "%s all say where they are: %s" % [k, no_where.slice(0, 5)])
	completed = true

func test_codex_where_and_lore_are_right():
	var c = Codex.new(db)
	var w = c.card_where("base:pit_cur")
	check(w.any(func(x): return x.begins_with("Starting deck of") and x.contains("Kael")), "a starter card names its champion: %s" % [w])
	check(c.card_where("base:duelist").any(func(x): return x.begins_with("Rewards and shops in")), "a pool card names its adventures")
	var kael = c.detail("cards", "base:kael")
	check(kael["lore"] == db.champions["base:champ_kael"]["description"], "a champion card's lore is the champion's description")
	check(kael["related"].any(func(r): return r[0] == "keywords" and r[1] == "challenger"), "a card links to its keywords")
	check(c.detail("cards", "base:kael_warlord")["lore"] == db.cards["base:kael_warlord"]["flavor"], "a card's own flavour text wins")
	check(c.card_where("base:kael_warlord").any(func(x): return x.begins_with("Levelled form of")), "levelled forms say what they come from")
	var a = c.card_lore("base:duelist")
	check(a != "" and a == c.card_lore("base:duelist"), "lore lines are stable per card")
	var sig = db.champions["base:champ_veyra"]["signature_relic"]
	check(c.relic_where(sig).any(func(x): return x.contains("Signature relic of") and x.contains("Veyra")), "signature relics name their champion")
	var boss = c.entry("bosses", "base:adv_ashen_road/f1")
	check(boss["name"] == "The Iron Warden", "bosses are listed by stop")
	var bd = c.detail("bosses", "base:adv_ashen_road/f1")
	check(bd["where"].any(func(x): return x.begins_with("The Ashen Road")) and bd["where"].any(func(x): return x.begins_with("Enemy Nexus")), "a boss says where it is: %s" % [bd["where"]])
	check(bd["where"].any(func(x): return x.begins_with("Power:")), "a boss lists its powers")
	check(c.entry("bosses", "base:adv_ashen_road/hidden_boss")["caption"].begins_with("Secret boss"), "secret bosses are marked")
	var kw = c.detail("keywords", "challenger")
	check(kw["where"][0].begins_with("Printed on") and not kw["related"].is_empty(), "a keyword lists its cards")
	var region = c.detail("regions", "Frostmere")
	check(region["lore"] != "" and region["where"].any(func(x): return x.begins_with("Champions")), "regions have lore and champions")
	var hits = c.filtered("cards", {"text": "iron warden"})
	check(hits.is_empty() or hits.all(func(e): return e["search"].contains("iron") and e["search"].contains("warden")), "every search word must match")
	check(c.filtered("bosses", {"text": "ashen road"}).size() >= 2, "bosses are found by adventure name")
	var frost = c.filtered("cards", {"regions": ["Frostmere"], "rarities": ["rare"]})
	check(not frost.is_empty() and frost.all(func(e): return e["region"] == "Frostmere" and e["rarity"] == "rare"), "filters combine")
	completed = true

func test_codex_lore_file_covers_every_region():
	var c = Codex.new(db)
	var missing = []
	var all = CardDB.new()
	all.load_pack("res://content/base")
	for p in DirAccess.get_directories_at("res://content/packs"):
		all.load_pack("res://content/packs/" + p)
	var full = Codex.new(all)
	for e in full.entries("regions"):
		if not full.lore.get("regions", {}).has(e["id"]) and e["id"] != "Neutral":
			missing.append(e["id"])
	check(missing.is_empty(), "every region, packs included, has its own lore: %s" % [missing])
	check(c.lore.get("schema_version", 0) == 1, "the lore file loads")
	completed = true

func test_codex_screen_search_open_and_follow():
	var ui = make_ui(6)
	ui.menus.show_codex()
	var cs = ui.menus.codex_screen
	check(ui.screen == "codex" and not cs.shown.is_empty(), "the codex opens on cards")
	check(_find(ui.screen_root, "CodexLore") != null and _find(ui.screen_root, "CodexWhere") != null, "the first entry shows lore and where to find it")
	cs.set_text("pit hunter")
	check(cs.shown.has("base:kael"), "search finds Kael: %s" % [cs.shown.slice(0, 5)])
	cs.open("cards", "base:kael")
	check(cs.selected["cards"] == "base:kael" and _find(ui.screen_root, "CodexRelated") != null, "Kael opens with links")
	cs.follow("keywords", "challenger")
	check(cs.kind == "keywords" and cs.selected["keywords"] == "challenger", "a link jumps to the keyword")
	check(_find(ui.screen_root, "CodexBack") != null, "and offers a way back")
	cs.go_back()
	check(cs.kind == "cards" and cs.selected["cards"] == "base:kael", "Back returns to Kael")
	for k in Codex.KINDS:
		cs.set_kind(k)
		check(ui.screen == "codex" and _find(ui.screen_root, "CodexDetail") != null, "the %s tab draws" % k)
	cs.set_kind("relics")
	cs.toggle("rarities", "epic")
	check(not cs.shown.is_empty() and cs.shown.all(func(id): return ui.db.relics[id]["rarity"] == "epic"), "rarity chips filter")
	cs.set_text("zzzz no such thing")
	check(cs.shown.is_empty(), "no matches shows an empty list")
	ui.free()
	completed = true
