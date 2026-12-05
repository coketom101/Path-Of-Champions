extends "res://tests/suite.gd"
# The level reward "start every battle with your champion in hand" (Thomas, 2026-12-05): the power Champion's Call
# from the default level track, for every champion in the game.
const Progression = preload("res://src/progression/progression.gd")
const SaveSystem = preload("res://src/save/save_system.gd")
const CALL = "base:power_champions_call"

func _battle(deck, powers, seed_value = 11, d = null):
	var g = Combat.new(d if d != null else db, seed_value)
	var filler = []
	for i in range(30):
		filler.append("base:recruit")
	g.setup({"player": {"cards": deck, "powers": powers, "no_shuffle": true}, "enemy": {"cards": filler}})
	g.apply({"type": "mulligan", "player": 0, "indices": []})
	g.apply({"type": "mulligan", "player": 1, "indices": []})
	return g

func _champions_in(g, zone):
	return g.players[0][zone].filter(func(id): return g.card(id).get("champion", false)).size()

# 12 fillers on top, the champion copies at the bottom: without help the champion is nowhere near the opening hand.
func _buried(champ_card, copies = 2):
	var deck = []
	for i in range(12):
		deck.append("base:recruit")
	for i in range(copies):
		deck.append(champ_card)
	return deck

func test_champions_call_draws_the_champion():
	var g = _battle(_buried("base:veyra"), [])
	check(_champions_in(g, "hand") == 0, "without the reward a buried champion is not in hand")
	g = _battle(_buried("base:veyra"), [CALL])
	check(g.round_num == 1 and _champions_in(g, "hand") == 1, "with it the champion is in hand in round 1")
	check(_champions_in(g, "deck") == 1, "one copy, taken from the deck")
	check(g.players[0]["hand"].size() == 6, "on top of the four opening cards and the round's draw")
	completed = true

func test_no_second_copy_when_the_champion_is_already_there():
	# the champion in the opening hand: nothing more is drawn
	var deck = ["base:veyra", "base:recruit", "base:recruit", "base:recruit"]
	deck.append_array(_buried("base:veyra", 1))
	var g = _battle(deck, [CALL])
	check(_champions_in(g, "hand") == 1 and _champions_in(g, "deck") == 1, "an opening hand champion is enough")
	# a 5-star power that draws the champion at Game Start: Champion's Call adds nothing, whichever is listed first
	for powers in [[CALL, "base:star_veyra_5"], ["base:star_veyra_5", CALL]]:
		g = _battle(_buried("base:veyra", 3), powers)
		check(_champions_in(g, "hand") == 1 and _champions_in(g, "deck") == 2, "with the 5-star draw there is still one copy in hand (%s)" % [powers])
	# no champion in the deck at all: nothing happens, nothing breaks
	var plain = []
	for i in range(20):
		plain.append("base:recruit")
	g = _battle(plain, [CALL])
	check(g.error == "" and g.players[0]["hand"].size() == 5, "a deck without a champion just plays on")
	# only once: a champion played or lost later is not replaced
	g = _battle(_buried("base:veyra", 3), [CALL])
	g.players[0]["hand"] = g.players[0]["hand"].filter(func(id): return not g.card(id).get("champion", false))
	var before = g.players[0]["hand"].size()
	g._start_round()
	g._resolve_events()
	check(_champions_in(g, "hand") == 0 and g.players[0]["hand"].size() == before + 1, "it is a start of battle reward, not every round")
	completed = true

func test_every_champion_gets_it_at_level_15():
	var all = runner.bundled_db()   # base plus every bundled pack
	var prog = Progression.new(all, SaveSystem.new().new_profile("t"))
	var missing = []
	var wrong_level = []
	var fails = []
	for cid in all.champions:
		var at = -1
		for e in prog.all_rewards(cid):
			if e["reward"].get("powers", []).has(CALL):
				at = int(e["level"])
				check(str(e.get("text", "")).to_lower().contains("champion in hand"), "%s: the level reward says what it does" % cid)
		if at == -1:
			missing.append(cid)
			continue
		if at != 15:
			wrong_level.append(cid)
		var lower = prog.start_bonuses(cid, {"level": at - 1, "stars": 0})
		var have = prog.start_bonuses(cid, {"level": at, "stars": 0})
		if lower["powers"].has(CALL) or not have["powers"].has(CALL):
			fails.append(cid + " (bonuses)")
			continue
		# a battle with this champion's own deck, champion copies buried under the rest
		var champ_card = all.decks[all.champions[cid]["starter_deck"]].get("champion", "")
		var deck = all.deck_list(all.champions[cid]["starter_deck"]).filter(func(id): return not all.cards[id].get("champion", false))
		if champ_card == "" or deck.size() < 8:
			fails.append(cid + " (deck)")
			continue
		deck.append(champ_card)
		var g = _battle(deck, have["powers"], 11, all)
		if g.error != "" or _champions_in(g, "hand") < 1:
			fails.append("%s (hand %d, error %s)" % [cid, _champions_in(g, "hand"), g.error])
	check(all.champions.size() >= 130, "every bundled champion is checked (%d)" % all.champions.size())
	check(missing.is_empty(), "every champion's levels hold Champion's Call (missing: %s)" % [missing])
	check(wrong_level.is_empty(), "at level 15 (others: %s)" % [wrong_level])
	check(fails.is_empty(), "and it puts the champion in hand in a battle (%s)" % [fails])
	completed = true

func test_level_screen_and_run_show_it():
	var ui = runner.make_adventure_ui()
	var prog = ui.progression
	var texts = prog.rewards_at("base:champ_veyra", 15).map(func(e): return str(e.get("text", "")))
	check(texts.any(func(t): return t.contains("champion in hand")), "level 15 lists the reward (%s)" % [texts])
	check(db.powers.has(CALL) and db.powers[CALL]["text"].contains("draw one from your deck"), "the power explains itself")
	completed = true
