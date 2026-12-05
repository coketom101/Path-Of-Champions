extends "res://tests/suite.gd"
# Engine words for the Astralab court champions (tools/astralab_court.py): enemy discards, borrowed units
# (steal until Round End), Nexus-hit and overheal events, Hexes planted in the enemy deck, Execute,
# Barrier breaks, Invert (swap_stats), Entropy filters (without_keyword, count_as), hand growth and
# follower targets.
const Effects = preload("res://src/engine/effects.gd")

func game():
	var gm = Combat.new(db, 11)
	var filler = []
	for i in range(30):
		filler.append("base:recruit")
	gm.setup({"player": {"cards": filler}, "enemy": {"cards": filler}})
	gm.apply({"type": "mulligan", "player": 0, "indices": []})
	gm.apply({"type": "mulligan", "player": 1, "indices": []})
	for pl in gm.players:
		pl["hand"] = []
		pl["gems"] = 10
		pl["mana"] = 10
	return gm

func put(gm, p, id):
	return runner.put(gm, p, id)

func champion_card():
	for ch in db.champions.values():
		return ch["card"]
	return ""

func test_court_enemy_discard():
	var gm = game()
	gm.players[1]["hand"] = ["base:recruit", "base:troll", "base:bolt"]
	Effects.run_list(gm, [{"op": "discard", "side": "enemy", "amount": 2, "pick": "random"}], {"player": 0})
	check(gm.players[1]["hand"].size() == 1, "the enemy discarded 2")
	check(gm.players[0]["hand"].is_empty(), "your hand is untouched")
	check(int(gm.players[0]["counters"].get("enemy_discards", 0)) == 2, "counter enemy_discards: " + str(gm.players[0]["counters"]))
	check(int(gm.players[1]["counters"].get("cards_discarded", 0)) == 2, "the enemy counts its own discards")
	completed = true

func test_court_borrowed_unit_goes_home():
	var gm = game()
	var champ = put(gm, 1, champion_card())
	var small = put(gm, 1, "base:recruit")
	var big = put(gm, 1, "base:troll")
	var got = Effects.targets(gm, "strongest_enemy_follower", {"player": 0})
	check(got == [big["uid"]], "strongest enemy follower skips the champion")
	check(Effects.targets(gm, "weakest_enemy_follower", {"player": 0}) == [small["uid"]], "weakest enemy follower")
	check(champ != null, "champion on the board")
	Effects.run_list(gm, [{"op": "steal_unit", "target": "strongest_enemy_follower", "until": "round_end"},
		{"op": "grant_keyword", "target": "strongest_ally", "keyword": "fury", "duration": "round"}], {"player": 0})
	check(big["owner"] == 0 and gm.players[0]["board"].has(big), "the troll fights for you this round")
	check(int(gm.players[0]["counters"].get("units_borrowed", 0)) == 1, "counter units_borrowed")
	gm.return_borrowed()
	check(big["owner"] == 1 and gm.players[1]["board"].has(big) and not big.has("borrowed_from"), "it goes home at Round End")
	# A unit stolen for good stays.
	Effects.run_list(gm, [{"op": "steal_unit", "target": "weakest_enemy_follower"}], {"player": 0})
	gm.return_borrowed()
	check(small["owner"] == 0, "a seized unit is not borrowed")
	completed = true

func test_court_nexus_hits_and_overheal():
	var gm = game()
	gm.players[0]["powers"] = []
	gm.damage_nexus(0, 3)
	gm.damage_nexus(0, 0)
	gm.damage_nexus(0, 2)
	check(int(gm.players[0]["counters"].get("nexus_hits", 0)) == 2, "two hits counted")
	check(int(gm.players[0]["counters"].get("nexus_hits_round", 0)) == 2, "two hits this round")
	var ctx = {"player": 0, "amount": 4}
	check(Effects.value(gm, {"event_amount": true}, ctx) == 4, "event_amount value")
	check(Effects.value(gm, {"nexus_max": "own"}, ctx) == gm.players[0]["max_nexus"], "nexus_max value")
	check(Effects.value(gm, {"mod": [7, 3]}, ctx) == 1, "mod value")
	gm.heal_nexus(0, 8)   # 5 to full, 3 past it
	check(gm.players[0]["nexus"] == gm.players[0]["max_nexus"], "healed to full")
	check(int(gm.players[0]["counters"].get("nexus_overhealed", 0)) == 3, "3 healing past full counted")
	completed = true

func test_court_hex_goes_off_for_its_planter():
	var gm = game()
	var hex = ""
	for id in db.cards:
		if db.cards[id].get("hex", false):
			hex = id
			break
	if hex == "":
		hex = "test:hex"
		db.cards[hex] = {"id": hex, "name": "Test Hex", "type": "spell", "cost": 0, "speed": "burst", "hex": true,
			"effects": [{"op": "damage", "target": "enemy_nexus", "amount": 2}]}
	gm.players[1]["deck"] = ["base:recruit", "base:troll"]
	var own_deck = gm.players[0]["deck"].size()
	Effects.run_list(gm, [{"op": "shuffle_into_deck", "side": "enemy", "card": hex, "count": 2}], {"player": 0})
	check(gm.players[1]["deck"].size() == 4 and gm.players[0]["deck"].size() == own_deck, "two Hexes in the enemy deck only")
	gm.players[1]["deck"] = [hex, hex, "base:troll"]
	var before = gm.players[1]["nexus"]
	gm.draw_card(1)
	check(gm.players[1]["hand"] == ["base:troll"], "the Hexes go off and the drawer gets the next card: " + str(gm.players[1]["hand"]))
	check(gm.players[1]["nexus"] < before, "the drawer's Nexus took the Hex damage")
	check(int(gm.players[0]["counters"].get("hexes_burst", 0)) == 2, "the planter counts hexes_burst")
	db.cards.erase("test:hex")
	completed = true

func test_court_execute_and_barrier_break():
	var gm = game()
	var a = put(gm, 1, "base:recruit")
	var b = put(gm, 1, "base:troll")
	b["damage"] = 3   # 2 Health left
	Effects.run_list(gm, [{"op": "execute", "amount": 1, "per_kill": [{"op": "drain", "target": "enemy_nexus", "amount": 1}]}], {"player": 0})
	gm._check_deaths()
	check(not gm.players[1]["board"].has(a), "the 1-Health recruit is executed")
	check(gm.players[1]["board"].has(b), "the troll at 2 Health is spared")
	check(int(gm.players[0]["counters"].get("executions", 0)) == 1, "counter executions")
	var mine = put(gm, 0, "base:troll")
	mine["keywords"].append("barrier")
	gm.damage_unit(mine, 3, true)
	check(mine["damage"] == 0 and not gm.has_kw(mine, "barrier"), "the Barrier took the hit")
	check(int(gm.players[0]["counters"].get("barriers_broken", 0)) == 1, "counter barriers_broken")
	completed = true

func test_court_invert_and_entropy():
	var gm = game()
	var t = put(gm, 0, "base:troll")   # 3|5
	t["damage"] = 1
	Effects.run_list(gm, [{"op": "swap_stats", "target": "self"}], {"player": 0, "source": t["uid"]})
	check(gm.power_of(t) == 4 and gm.health_of(t) == 3, "3|4 becomes 4|3: %d|%d" % [gm.power_of(t), gm.health_of(t)])
	check(int(gm.players[0]["counters"].get("inverts", 0)) == 1, "counter inverts")
	var r = put(gm, 1, "base:recruit")
	r["power"] = 0
	Effects.run_list(gm, [{"op": "swap_stats", "target": "weakest_enemy"}], {"player": 0})
	check(not gm.players[1]["board"].has(r), "a 0-Power unit inverted to 0 Health dies")
	var e1 = put(gm, 1, "base:troll")
	t["keywords"].append("tough")
	Effects.run_list(gm, [{"op": "buff", "target": "all_units", "power": -1, "health": -1, "duration": "permanent",
		"without_keyword": "tough", "count_as": "entropy_touched"}], {"player": 0})
	check(gm.power_of(t) == 4, "a unit with the keyword is spared")
	check(gm.power_of(e1) == 2 and gm.health_of(e1) == 4, "the others wither")
	check(int(gm.players[0]["counters"].get("entropy_touched", 0)) == 1, "count_as counts each unit reached")
	completed = true

func test_court_hand_growth_and_costliest_unit():
	var gm = game()
	db.keywords["test:gestate"] = {"id": "test:gestate", "name": "Gestate", "text": "", "hand_growth": {"power": 1, "health": 1}}
	db.cards["test:egg"] = {"id": "test:egg", "name": "Egg", "type": "unit", "cost": 2, "power": 1, "health": 1, "keywords": ["test:gestate"]}
	gm.players[0]["hand"] = ["test:egg", "base:troll", "base:bolt"]
	gm._grow_hand(0)
	var egg = gm.card(gm.players[0]["hand"][0])
	check(egg["power"] == 2 and egg["health"] == 2, "the egg grew in hand: %d|%d" % [egg["power"], egg["health"]])
	check(gm.card(gm.players[0]["hand"][1])["power"] == 3, "cards without the keyword stay")
	check(int(gm.players[0]["counters"].get("gestated", 0)) == 1, "counter gestated")
	check(Effects.hand_indices(gm, "costliest_hand_unit", 0) == [1], "the costliest unit, not the spell")
	db.keywords.erase("test:gestate")
	db.cards.erase("test:egg")
	completed = true

func test_court_packs_load_without_problems():
	# The in-game pack loader drops any entry it can't validate (a missing vocabulary param is enough),
	# which the Python validator does not see. Every court champion must survive it.
	for p in ["astra_torment", "astra_elight", "astra_rev"]:
		var d = CardDB.new()
		d.load_pack("res://content/base")
		var problems = d.load_user_pack("res://content/packs/" + p, p + ":")
		check(problems.is_empty(), "%s loads cleanly: %s" % [p, problems])
	var d2 = CardDB.new()
	d2.load_pack("res://content/base")
	for p in ["astra_torment", "astra_elight", "astra_rev"]:
		d2.load_user_pack("res://content/packs/" + p, p + ":")
	for id in ["astra_torment:champ_sorrowyn", "astra_torment:champ_casimir", "astra_torment:champ_ysgarde",
			"astra_torment:champ_grizelda", "astra_torment:champ_brask", "astra_elight:champ_celestine",
			"astra_elight:champ_aldwin", "astra_elight:champ_mirabel", "astra_elight:champ_seraphine",
			"astra_elight:champ_halvard", "astra_rev:champ_ilyth", "astra_rev:champ_azrakel", "astra_rev:champ_vaeth",
			"astra_rev:champ_thessilune", "astra_rev:champ_morvath"]:
		check(d2.champions.has(id), id + " is in the game")
	completed = true
