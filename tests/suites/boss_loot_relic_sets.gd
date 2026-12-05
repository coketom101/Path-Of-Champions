extends "res://tests/suite.gd"
# Boss loot and the Treasury (adventure_run.gd "boss loot"), relic sets (src/content/relic_sets.gd), the signature
# relic slot (progression.gd "the signature slot") and hand-written Journey stories (journeys.gd + tools/journey_stories.py).
const AdventureRun = preload("res://src/adventure/adventure_run.gd")
const Progression = preload("res://src/progression/progression.gd")
const Journeys = preload("res://src/progression/journeys.gd")
const SaveSystem = preload("res://src/save/save_system.gd")
const RelicSets = preload("res://src/content/relic_sets.gd")
const RelicRanks = preload("res://src/progression/relic_ranks.gd")
const ArtFolder = preload("res://src/content/art_folder.gd")

const ADV = "base:adv_frostmere"

func _prog():
	return Progression.new(db, SaveSystem.new().new_profile("t"))

func _loot_ids():
	return db.content_card_ids().filter(func(id): return db.cards[id].get("loot", false))

# A run standing on the adventure's final boss stop, in battle.
func _at_boss(seed_value = 5, champ = "base:champ_kael"):
	var run = AdventureRun.new(db)
	run.start(ADV, champ, seed_value)
	var boss = ""
	for n in db.adventures[ADV]["nodes"]:
		if n["type"] == "boss" and n.get("next", []).is_empty() and not n.has("secret"):
			boss = n["id"]
	run.state["node"] = boss
	run.state["status"] = "combat"
	run.state["combat"] = {"seed": 3, "history": []}
	return run

# ---------- boss loot ----------
func test_loot_cards_are_legendary_and_boss_only():
	var loot = _loot_ids()
	check(loot.size() >= 18, "%d loot cards" % loot.size())
	var regions = {}
	for id in loot:
		var c = db.cards[id]
		check(c.get("rarity", "") == "legendary", id + " is legendary")
		regions[c.get("region", "")] = int(regions.get(c.get("region", ""), 0)) + 1
		check(ArtFolder.find("cards", id) != "", id + " has a picture")
	check(regions.size() == 9 and regions.values().all(func(n): return n >= 2), "two per base region: %s" % regions)
	# never in adventure card pools, decks, conjure or drafts
	for aid in db.adventures:
		for cid in db.adventures[aid].get("pools", {}).get("cards", []):
			check(not loot.has(cid), "%s pools hold no loot (%s)" % [aid, cid])
	var g = make_game()
	for i in range(30):
		g.conjure(0, "", "", -1)
		for ch in g.choices:
			check(not ch.get("options", []).any(func(o): return loot.has(o)), "Conjure never offers loot")
		g.choices.clear()
	completed = true

func test_boss_fights_with_its_treasure_and_drops_it():
	var run = _at_boss()
	var own = run.boss_loot_card(run.current_node())
	check(own != "" and db.cards[own]["loot"], "the boss has a treasure: " + own)
	check(db.cards[own]["region"] == "Frostmere", "it favours the adventure's region: " + db.cards[own]["region"])
	check(run.boss_loot_card(run.current_node()) == own, "the pick is stable")
	var cfg = run.encounter_config()
	check(cfg["enemy"].get("bottom", []) == [own], "the boss guards its treasure under its deck")
	var gb = Combat.new(db, 3)
	gb.setup(cfg)
	check(gb.players[1]["deck"].back() == own, "at the very bottom")
	# an ordinary battle carries none
	var other = AdventureRun.new(db)
	other.start(ADV, "base:champ_kael", 5)
	for n in db.adventures[ADV]["nodes"]:
		if n["type"] == "encounter":
			other.state["node"] = n["id"]
			break
	check(other.boss_loot_card(other.current_node()) == "", "only bosses carry loot")
	# win: the boss's own reward, then the loot choice with its treasure first
	run.finish_combat(0, 12)
	check(run.state["status"] == "reward" and run.state["offer"]["kind"] == "relic", "the boss's relic first")
	run.choose_reward(0)
	var offer = run.state["offer"]
	check(run.state["status"] == "reward" and offer["kind"] == "loot" and offer["options"].size() == 3, "then a loot choice of 3")
	check(offer["options"][0] == own, "its own treasure leads the offer")
	check(offer["options"].all(func(id): return db.cards[id].get("loot", false)), "only loot cards")
	var deck = run.state["deck"].size()
	run.choose_reward(1)
	check(run.state["deck"].size() == deck + 1 and run.state["deck"].has(offer["options"][1]), "one copy joins the deck")
	check(run.state["loot_claimed"] == [offer["options"][1]], "and is claimed")
	check(run.state["status"] == "won", "the adventure ends after the last boss")
	# the Treasury keeps it, and it can show up in a later run's card offer
	var prog = _prog()
	var res = prog.apply_run(run.state)
	check(prog.treasury() == [offer["options"][1]] and res.get("treasury", []) == [offer["options"][1]], "the Treasury keeps it")
	check(not prog.add_to_treasury(offer["options"][1]) and not prog.add_to_treasury("base:recruit"), "once, and only loot")
	var later = AdventureRun.new(db)
	later.start(ADV, "base:champ_kael", 9)
	later.state["treasury"] = prog.treasury()
	db.adventures[ADV]["treasury_chance"] = 100
	var opts = later._roll_choices("card", 3, "")
	db.adventures[ADV].erase("treasury_chance")
	check(opts.size() == 3 and opts[2] == offer["options"][1], "a Treasury card takes the last card-offer slot")
	completed = true

func test_stolen_loot_is_kept():
	# the engine: steal_card from "loot" takes the boss loot out of the enemy deck and remembers it
	var loot = _loot_ids()[0]
	var deck = []
	for i in range(20):
		deck.append("base:recruit")
	var g = Combat.new(db, 4)
	g.setup({"player": {"cards": deck}, "enemy": {"cards": deck + [loot]}})
	g.steal_card(0, "loot")
	check(g.players[0]["hand"].has(loot) and not g.players[1]["deck"].has(loot), "stolen from the deck into the hand")
	check(g.players[0]["persist"].get("loot_stolen", []) == [loot], "remembered as stolen loot")
	g.steal_card(0, "loot")
	check(g.players[0]["hand"].count(loot) == 1, "nothing more to steal")
	# the run keeps it after a win, on top of the loot choice
	var run = _at_boss(6)
	var persist = {"counters": {}, "uses": {}, "loot_stolen": [loot]}
	run.finish_combat(0, 12, persist)
	check(run.state["deck"].has(loot) and run.state["loot_claimed"].has(loot), "the stolen treasure stays in the deck and is claimed")
	run.choose_reward(0)
	check(not run.state["offer"].get("options", []).has(loot), "it is not offered again")
	# the universal Treasure Hunter's Hook power steals it from round 3
	var hook = db.powers["base:power_treasure_hunters_hook"]
	check(hook.get("universal", false) and hook["abilities"][0]["effects"][0]["from"] == "loot", "the hook steals boss loot")
	completed = true

func test_loot_battles_play_out():
	var played = 0
	for i in range(4):
		var run = _at_boss(20 + i)
		var cfg = run.encounter_config()
		var g = Combat.new(db, 30 + i)
		g.setup(cfg)
		check(g.error == "", "sets up: " + g.error)
		var bots = [AIPlayer.new("midrange"), AIPlayer.new(cfg["enemy"]["personality"])]
		var steps = 0
		while g.phase != "over" and g.error == "" and steps < 3000:
			steps += 1
			var p = g.priority
			if g.phase == "mulligan":
				p = 0 if not g.players[0]["mulligan_done"] else 1
			if not g.choices.is_empty():
				p = int(g.choices[0].get("player", p))
			if not g.apply(bots[p].choose(g, p)):
				check(false, "illegal AI action in " + g.phase)
				break
		check(g.error == "", "no engine error: " + g.error)
		if g.phase == "over":
			played += 1
	check(played == 4, "boss battles with loot finish: %d" % played)
	# every loot card plays on a board without engine errors
	for id in _loot_ids():
		var g2 = make_game()
		g2.players[0]["hand"] = [id]
		g2.players[0]["mana"] = 10
		g2.players[0]["gems"] = 10
		for a in g2.legal_actions(0):
			if a.get("type", "") == "play":
				g2.apply(a)
				break
		check(g2.error == "", id + " plays cleanly")
	completed = true

# ---------- relic sets ----------
func test_relic_sets_turn_on_bonuses():
	check(db.relic_sets.size() >= 18, "%d relic sets" % db.relic_sets.size())
	var trio = db.relic_sets["base:set_deep_winter"]
	var r = trio["relics"]
	check(RelicSets.bonus_powers(db, [r[0]]).is_empty(), "one relic: no bonus")
	check(RelicSets.bonus_powers(db, [r[0], r[1]]) == ["base:set_deep_winter_2"], "two: the pair bonus")
	check(RelicSets.bonus_powers(db, r) == ["base:set_deep_winter_2", "base:set_deep_winter_3"], "three: both bonuses")
	check(RelicSets.bonus_powers(db, [RelicRanks.ranked_id(r[0], 2), r[1]]) == ["base:set_deep_winter_2"], "ranked relics count")
	var prog = RelicSets.progress(db, [r[0], r[1], "base:relic_old_tome"])
	check(prog.size() == 2 and prog.any(func(s): return s["id"] == "base:set_deep_winter" and s["have"] == 2 and s["active"]), "progress lists both sets")
	check(RelicSets.describe(db, r[0]).begins_with("Set: Deep Winter"), "a relic's description names its set")
	var seen = {}
	for sid in db.relic_sets:
		for b in db.relic_sets[sid]["bonuses"]:
			var p = db.powers[b["power"]]
			check(p.get("set_bonus", false) and int(p.get("weight", 1)) == 0 and not p.get("universal", false), b["power"] + " is never offered")
		for rid in db.relic_sets[sid]["relics"]:
			check(not seen.has(rid), rid + " is in one set")
			seen[rid] = true
			check(not db.relics[rid].has("champion"), rid + " is a universal relic")
	# in battle: the run's relics bring their set bonus
	var run = AdventureRun.new(db)
	run.start(ADV, "base:champ_kael", 5, {}, [r[0], r[2]])
	run.state["node"] = _at_boss().state["node"]
	run.state["status"] = "combat"
	var cfg = run.encounter_config()
	check(cfg["player"]["powers"].has("base:set_deep_winter_2") and not cfg["player"]["powers"].has("base:set_deep_winter_3"), "battles get the pair bonus")
	var g = Combat.new(db, 3)
	g.setup(cfg)
	check(g.error == "", "a battle with a set bonus sets up")
	completed = true

func test_every_set_bonus_runs():
	var played = 0
	for sid in db.relic_sets:
		var ids = db.relic_sets[sid]["relics"]
		var deck = []
		for i in range(30):
			deck.append(["base:recruit", "base:bolt", "base:duelist"][i % 3])
		var g = Combat.new(db, 11)
		g.setup({"player": {"cards": deck, "powers": ids + RelicSets.bonus_powers(db, ids)}, "enemy": {"cards": deck}})
		var bots = [AIPlayer.new("midrange"), AIPlayer.new("midrange")]
		var steps = 0
		while g.phase != "over" and g.error == "" and steps < 3000:
			steps += 1
			var p = g.priority
			if g.phase == "mulligan":
				p = 0 if not g.players[0]["mulligan_done"] else 1
			if not g.choices.is_empty():
				p = int(g.choices[0].get("player", p))
			if not g.apply(bots[p].choose(g, p)):
				break
		check(g.error == "", sid + ": no engine error " + g.error)
		played += 1
	check(played == db.relic_sets.size(), "every full set plays a battle")
	completed = true

# ---------- the signature slot ----------
func test_signature_slot_is_a_fourth_slot():
	var prog = _prog()
	for cid in db.champions:
		var sig = prog.signature_relic(cid)
		check(sig != "" and db.relics[sig].get("champion", "") == cid, cid + " has its own signature relic")
	var kael = "base:champ_kael"
	var sig = prog.signature_relic(kael)
	check(sig == "base:relic_pit_hunters_fang", "Kael's signature relic")
	check(not prog.signature_on(kael) and prog.why_no_signature(kael) != "", "locked until owned")
	prog.add_xp(kael, prog.total_xp_for_level(kael, 50))
	check(prog.owned(sig) == 1 and prog.signature_on(kael), "level 9 gives it and the slot fills itself")
	check(prog.loadout(kael).size() == 3, "three free slots at high level")
	for rid in ["base:relic_old_tome", "base:relic_whetstone", "base:relic_sturdy_boots"]:
		prog.grant_relic(rid)
	prog.equip_relic(kael, 0, "base:relic_old_tome")
	prog.equip_relic(kael, 1, "base:relic_whetstone")
	prog.equip_relic(kael, 2, "base:relic_sturdy_boots")
	var eq = prog.equipped_relics(kael)
	check(eq.size() == 4 and eq.has(sig), "four relics in a run: three free plus the signature")
	check(prog.why_cannot_equip(kael, 0, sig) != "", "the signature relic never takes a free slot")
	check(prog.reward_text(kael, {"level": 9, "reward": {"relics": [sig]}}).begins_with("Signature slot"), "its level reward says it opens the slot")
	check(prog.set_signature_on(kael, false) and prog.equipped_relics(kael).size() == 3, "it can be switched off")
	prog.set_signature_on(kael, true)
	# old saves: a signature relic in a free slot or a build moves to its own slot
	prog.profile["loadouts"][kael] = [sig, "base:relic_old_tome", ""]
	prog.profile["relic_builds"][kael] = [{"name": "old", "relics": [sig, "base:relic_whetstone"]}]
	check(prog.loadout(kael)[0] == "", "an old save shows that slot empty")
	check(prog.move_signatures_to_slot() == 1 and prog.profile["loadouts"][kael][0] == "", "migration frees the slot")
	check(prog.profile["relic_builds"][kael][0]["relics"] == ["", "base:relic_whetstone"], "and cleans saved builds")
	check(prog.equipped_relics(kael).count(sig) == 1, "the signature still plays, once")
	completed = true

# ---------- Journey stories ----------
func test_every_champion_has_a_story():
	var prog = _prog()
	var j = Journeys.new(db, prog)
	var default_legs = []
	for id in db.journeys:
		if db.journeys[id].get("default", false):
			default_legs = db.journeys[id]["legs"]
	var names = {}
	for cid in db.champions:
		check(j.has_story(cid), cid + " has a hand-written story")
		var legs = j.legs(cid)
		check(legs.size() == default_legs.size(), cid + " walks the standard legs")
		for i in range(legs.size()):
			check(legs[i]["reward"] == default_legs[i]["reward"] and legs[i]["stars"] == int(default_legs[i]["stars"]), cid + " keeps the leg rewards")
			check(not legs[i]["intro"].contains("{") and not legs[i]["outro"].contains("{") and legs[i]["intro"].length() > 30, cid + " text is filled in")
			check(legs[i]["intro"] != default_legs[i]["intro"], cid + " tells its own story")
		names[legs[0]["intro"]] = true
	check(names.size() == db.champions.size(), "no two champions share a story")
	completed = true

func test_pack_stories_load_from_bundled_packs():
	var pack_db = CardDB.new()
	pack_db.load_pack("res://content/base")
	var problems = pack_db.load_user_pack("res://content/packs/expansion1", "expansion1:")
	check(problems.is_empty(), "expansion1 loads: %s" % [problems.slice(0, 3)])
	check(pack_db.journeys.has("expansion1:journey_wynn"), "its stories load")
	var j = Journeys.new(pack_db, Progression.new(pack_db, SaveSystem.new().new_profile("p")))
	check(j.has_story("expansion1:champ_wynn") and j.legs("expansion1:champ_wynn")[0]["intro"].contains("knucklebones"), "a pack champion tells its story")
	completed = true
