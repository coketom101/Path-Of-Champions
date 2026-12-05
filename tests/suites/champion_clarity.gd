extends "res://tests/suite.gd"
# Champion page usability pass: the Gameplan tab (src/content/champion_guide.gd), icon chips
# (src/ui/stat_icon.gd) and the relic picker that shows every relic's picture and full effect before equipping.
const ChampionGuide = preload("res://src/content/champion_guide.gd")
const StatIcon = preload("res://src/ui/stat_icon.gd")

const CHAMP = "base:champ_veyra"

# Old pages wait to be freed outside the scene tree: search the newest page only.
func _find(ui, name):
	var pages = ui.screen_root.get_children().filter(func(n): return not n.is_queued_for_deletion())
	return pages[-1].find_child(name, true, false) if not pages.is_empty() else null

func test_every_champion_has_a_gameplan():
	var missing = []
	var no_level = []
	for id in db.champions:
		var plan = ChampionGuide.plan(db, id)
		if plan.is_empty():
			missing.append(id)
		var card = db.cards.get(db.champions[id]["card"], {})
		if (card.has("level_up") or card.has("level_paths")) and ChampionGuide.level_steps(db, id).is_empty():
			no_level.append(id)
	check(missing.is_empty(), "every champion has a gameplan: %s" % str(missing))
	check(no_level.is_empty(), "every levelling champion explains how it levels: %s" % str(no_level))
	completed = true

func test_veyra_guide_reads_her_data():
	var forms = ChampionGuide.forms(db, CHAMP)
	check(forms.size() >= 3 and forms[0] == ["base:veyra", 1] and forms[1][1] == 2, "forms in level order: %s" % str(forms))
	var steps = ChampionGuide.level_steps(db, CHAMP)
	check(steps.size() >= 2 and steps[0]["level"] == 2 and steps[0]["text"].begins_with("Allies survived damage 3"), "level steps: %s" % str(steps))
	var kws = ChampionGuide.keywords(db, CHAMP)
	var ids = kws.map(func(k): return k["id"])
	check(ids.has("lifesteal") and kws[0]["on_champion"], "champion keywords come first: %s" % str(ids))
	for k in kws:
		check(k["text"] != "" and db.keywords.has(k["id"]), "keyword %s has rules text" % k["id"])
	check(kws.size() <= ChampionGuide.MAX_KEYWORDS, "the list stays short")
	var d = ChampionGuide.deck_summary(db, CHAMP)
	check(d["cards"] == db.deck_list(db.champions[CHAMP]["starter_deck"]).size() and d["units"] + d["spells"] + d["other"] == d["cards"],
		"deck at a glance adds up: %s" % str(d))
	check(d["avg_cost"] > 0.5 and d["avg_cost"] < 8.0, "average cost")
	var plan = ChampionGuide.plan(db, CHAMP)
	check(plan[0]["title"].begins_with("How it wins") and plan.any(func(p): return p["icon"] == "relic"), "plan lines: %s" % str(plan.map(func(p): return p["title"])))
	for p in plan:
		check(StatIcon.COLOURS.has(p["icon"]), "plan icon %s is drawn" % p["icon"])
	check(ChampionGuide.level_up_text({"level_up": {"counter": "kills", "at_least": 2}, "text": "Strikes hard."}) == "Kills reaches 2.",
		"cards without a Level up sentence still explain the counter")
	completed = true

func test_champion_page_shows_gameplan_and_icons():
	var ui = make_ui(5)
	ui.menus.champion_tab = "gameplan"
	ui.menus.show_champions(CHAMP)
	check(_find(ui, "GameplanBody") != null, "the Gameplan tab opens")
	var kw = _find(ui, "ChampionKeywords")
	check(kw != null and kw.get_child_count() > 0, "keywords are listed")
	check(_find(ui, "Keyword_lifesteal") != null and _find(ui, "Keyword_lifesteal").find_child("KeywordIcon", true, false) != null,
		"each keyword shows its icon")
	check(_find(ui, "ChampionForms") != null and _find(ui, "ChampionForms").get_child_count() >= 3, "every form is shown")
	check(_find(ui, "DeckGlance") != null, "deck at a glance")
	var bonuses = _find(ui, "AdventureBonuses")
	check(bonuses != null and bonuses.find_child("Chip_heart", true, false) != null and bonuses.find_child("Chip_coin", true, false) != null,
		"adventure bonuses are icon chips")
	check(bonuses.find_child("Chip_heart", true, false).tooltip_text.contains("Nexus"), "chips explain themselves")
	ui.menus.champion_tab = "rewards"
	ui.menus.show_champions(CHAMP)
	check(_find(ui, "ChampionTabBody").find_child("RelicIcon", true, false) != null, "level rewards show the relic they unlock")
	check(ui.menus.champion_summary(CHAMP).contains("Level 2") and ui.menus.champion_summary(CHAMP).contains("Keywords"),
		"the adventure champion choice explains the gameplan on hover")
	ui.menus.champion_tab = "gameplan"
	completed = true

func test_relic_picker_shows_effects_before_equipping():
	var ui = make_ui(6)
	for rid in ["base:relic_whetstone", "base:relic_ember_coal", "base:relic_old_tome"]:
		ui.progression.grant_relic(rid)
	ui.progression.add_xp(CHAMP, 6000)
	ui.menus.champion_tab = "relics"
	ui.menus.show_champions(CHAMP)
	check(_find(ui, "ChampionTabBody").find_children("*", "OptionButton", true, false).is_empty(), "no relic drop-down lists")
	check(_find(ui, "RelicPicker") == null, "the picker starts closed")
	_find(ui, "ChooseRelic0").pressed.emit()
	var picker = _find(ui, "RelicPicker")
	check(picker != null and ui.menus.relic_pick_slot == 0, "choosing a slot opens the picker")
	var tile = _find(ui, "RelicChoice_base_relic_ember_coal")
	check(tile != null and tile.find_child("RelicIcon", true, false) != null, "relics are picture tiles")
	check(tile.tooltip_text.contains(ui.db.relics["base:relic_ember_coal"]["text"]), "hover shows the full effect")
	tile.pressed.emit()
	var text = _find(ui, "RelicDetailText")
	check(ui.menus.relic_pick_focus == "base:relic_ember_coal" and text != null and text.text == ui.db.relics["base:relic_ember_coal"]["text"],
		"tapping a relic shows what it does")
	check(ui.progression.loadout(CHAMP)[0] == "", "looking does not equip")
	var eq = _find(ui, "EquipRelic")
	check(eq != null and not eq.disabled, "equip button")
	eq.pressed.emit()
	check(ui.progression.loadout(CHAMP)[0] == "base:relic_ember_coal", "equipped from the picker")
	check(ui.menus.relic_pick_slot == -1 and _find(ui, "RelicPicker") == null, "the picker closes after equipping")
	check(_find(ui, "RelicSlot0").find_child("RelicFace", true, false) != null, "the slot shows the relic's picture and text")
	_find(ui, "RemoveRelic0").pressed.emit()
	check(ui.progression.loadout(CHAMP)[0] == "", "remove empties the slot")
	check(_find(ui, "Inventory_base_relic_old_tome") != null and _find(ui, "Inventory_base_relic_old_tome").find_child("RelicIcon", true, false) != null,
		"the inventory lists relics with pictures")
	ui.menus.champion_tab = "gameplan"
	completed = true
