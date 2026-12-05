extends "res://tests/suite.gd"
# Champion Marks (src/progression/marks.gd) and the reward-profile item scope (AdventureRun._apply_item).
const Progression = preload("res://src/progression/progression.gd")
const Marks = preload("res://src/progression/marks.gd")
const AdventureRun = preload("res://src/adventure/adventure_run.gd")
const SaveSystem = preload("res://src/save/save_system.gd")

const CHAMP = "base:champ_veyra"

func _prog():
	return Progression.new(db, SaveSystem.new().new_profile("t"))

func _set_stars(prog, n):
	var c = prog.active_constellation(CHAMP)
	var ids = []
	for nd in db.constellations[c]["nodes"]:
		if nd["kind"] == "star" and int(nd.get("star", 0)) <= n:
			ids.append(nd["id"])
	prog.profile["constellations"][c] = ids

func test_marks_buy_bind_and_power():
	var prog = _prog()
	var m = Marks.new(db, prog)
	check(m.ids().size() >= 52, "the shared marks and the champions' own marks load")
	var mid = m.own_mark(CHAMP)
	check(mid == "base:mark_veyra", "Veyra has a mark of her own: " + mid)
	check(m.why_cannot_buy(mid).begins_with("Not enough"), "marks cost currency")
	prog.profile["currencies"]["stardust"] = 1000
	prog.profile["currencies"]["gemstones"] = 1000
	check(m.buy(mid) and m.owned(mid), "a mark can be bought")
	check(prog.currency("stardust") == 1000 - int(db.marks[mid]["cost"]["stardust"]), "it costs its price")
	check(not m.buy(mid), "once")
	check(m.why_cannot_bind(CHAMP, mid).begins_with("Needs"), "the slot needs stars")
	_set_stars(prog, 3)
	check(prog.stars(CHAMP) >= 3, "three stars set: %d" % prog.stars(CHAMP))
	check(m.bind(CHAMP, mid) and m.bound(CHAMP) == mid, "a bought mark binds to a three-star champion")
	check(prog.start_bonuses(CHAMP)["powers"].has(db.marks[mid]["power"]), "its power joins the champion's adventures")
	check(not prog.start_bonuses(CHAMP, {"stars": 0})["powers"].has(db.marks[mid]["power"]), "trials with fixed stars leave it out")
	m.unbind(CHAMP)
	check(not prog.start_bonuses(CHAMP)["powers"].has(db.marks[mid]["power"]), "unbinding removes it")
	check(m.why_cannot_bind("base:champ_kael", mid).begins_with("Only Veyra"), "only Veyra can carry Veyra's mark: " + m.why_cannot_bind("base:champ_kael", mid))
	completed = true

func test_shared_marks_are_kept_but_no_longer_sold():
	var prog = _prog()
	var m = Marks.new(db, prog)
	prog.profile["currencies"]["stardust"] = 5000
	prog.profile["currencies"]["gemstones"] = 5000
	check(m.why_cannot_buy("base:mark_warden") == "Shared marks are no longer sold.", "shared marks are not for sale")
	check(m.ids_for(CHAMP) == [m.own_mark(CHAMP)], "a champion sees only its own mark")
	# an old save that bought a shared great mark keeps it, and it still works on any champion with the stars
	m.data()["owned"].append("base:mark_ascent")
	check(m.ids_for(CHAMP) == [m.own_mark(CHAMP), "base:mark_ascent"], "owned shared marks are listed after the champion's own")
	check(m.why_cannot_bind(CHAMP, "base:mark_ascent") == "Needs 6 stars.", "great marks still need six stars")
	_set_stars(prog, 6)
	check(m.bind(CHAMP, "base:mark_ascent") and m.power_for(CHAMP) == db.marks["base:mark_ascent"]["power"], "and still give their power")
	# a champion mark bound to another champion's slot by an edited save gives nothing
	m.data()["owned"].append("base:mark_kael")
	m.data()["bound"][CHAMP] = "base:mark_kael"
	check(m.power_for(CHAMP) == "", "another champion's mark does nothing in this slot")
	completed = true

func test_marks_tab_draws():
	var ui = make_ui(6)
	ui.menus.champion_tab = "marks"
	ui.menus.show_champions(CHAMP)
	check(_named(ui, "Mark_base_mark_veyra") != null, "the Marks tab shows the champion's own mark")
	check(_named(ui, "Mark_base_mark_warden") == null, "and no shared marks it does not own")
	check(_named(ui, "MarkIcon") != null, "with its seal picture")
	ui.menus.champion_tab = "relics"
	completed = true

func test_item_scope_all_copies():
	var run = AdventureRun.new(db)
	run.start("base:adv_frostmere", CHAMP, 3)
	var deck = run.state["deck"]
	var dup = ""
	for id in deck:
		if deck.count(id) > 1 and db.base_of(id) != run.state["champion"]:
			dup = id
			break
	check(dup != "", "the deck has a card with copies")
	var item = ""
	for iid in db.items:
		if db.why_no_item(dup, iid) == "" and db.items[iid].get("archetype", "") == "":
			item = iid
			break
	var copies = deck.count(dup)
	run._apply_item(deck.find(dup), item, dup)
	check(run.state["deck"].count(dup) == copies - 1, "by default an item goes on one copy")
	var run2 = AdventureRun.new(db)
	run2.start("base:adv_frostmere", CHAMP, 3)
	run2.state["item_scope"] = "all_copies"
	run2._apply_item(run2.state["deck"].find(dup), item, dup)
	check(run2.state["deck"].count(dup) == 0 and run2.state["deck"].count(db.with_item(dup, item)) == copies, "with all_copies every copy gets it")
	completed = true

func test_revive_full_health():
	check(db.economy["base:economy_normal"].get("revive_full_health", false), "the normal reward profile revives at full health")
	var run = AdventureRun.new(db)
	run.start("base:adv_frostmere", CHAMP, 3)
	run.state["revives"] = 1
	run.state["revive_full"] = true
	run.state["nexus"] = 5
	run.state["status"] = "combat"
	run.state["node"] = run.adventure()["nodes"].filter(func(n): return n["type"] == "encounter")[0]["id"]
	run.state["combat"] = {"seed": 1, "history": []}
	run.finish_combat(1, 0)
	check(run.state["status"] == "defeated" and run.use_revive() and run.state["nexus"] == run.state["max_nexus"], "a revive restarts at full Nexus")
	completed = true

func _named(node, wanted) -> Variant:
	if node.name == wanted:
		return node
	for c in node.get_children():
		var hit = _named(c, wanted)
		if hit != null:
			return hit
	return null
