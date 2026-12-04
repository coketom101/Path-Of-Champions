extends "res://tests/suite.gd"
# A full board (6 units and landmarks): a new unit or landmark is played by obliterating one of your own
# units or landmarks first ("replace" in the play action, picked on the battle screen).

func _full_game():
	var deck = []
	for i in range(30):
		deck.append("base:recruit")
	var g = Combat.new(db, 5)
	g.setup({"player": {"cards": deck}, "enemy": {"cards": deck}})
	g.apply({"type": "mulligan", "player": 0, "indices": []})
	g.apply({"type": "mulligan", "player": 1, "indices": []})
	for i in range(5):
		g.summon(0, "base:mourner")
	g.place_landmark(0, "base:pyre")
	g.players[0]["gems"] = 10
	g.players[0]["mana"] = 10
	g.priority = 0
	g.players[0]["hand"] = ["base:recruit", "base:archive"]
	return g

func test_full_board_play_needs_a_replacement():
	var g = _full_game()
	check(g.phase == "main" and not g.has_room(0), "board is full")
	check(not g.can_play(0, 0), "a unit can't be played without a replacement")
	check(g.needs_replace(0, 0) and g.needs_replace(0, 1), "units and landmarks can replace")
	check(g.replace_options(0).size() == 6, "every ally and landmark can be replaced: %d" % g.replace_options(0).size())
	check(not g.apply({"type": "play", "player": 0, "index": 0}), "plain play is refused")
	var foe = g.summon(1, "base:recruit")
	check(not g.apply({"type": "play", "player": 0, "index": 0, "replace": foe["uid"]}), "an enemy can't be replaced")
	var victim = g.players[0]["board"][0]
	var wisps_before = g.players[0]["board"].filter(func(u): return u["card"] == "base:wisp").size()
	check(g.apply({"type": "play", "player": 0, "index": 0, "replace": victim["uid"]}), "play with a replacement")
	check(g.find_unit(victim["uid"]) == null, "the chosen ally is gone")
	check(g.players[0]["board"].filter(func(u): return u["card"] == "base:wisp").size() == wisps_before, "obliterated: no Last Breath")
	check(g.players[0]["board"].any(func(u): return u["card"] == "base:recruit"), "the new unit is on the board")
	check(g.players[0]["board"].size() + g.players[0]["landmarks"].size() == 6, "still 6 slots used")
	check(g.players[0]["mana"] == 9, "paid for the card: %d" % g.players[0]["mana"])
	completed = true

func test_full_board_landmark_replaces_landmark():
	var g = _full_game()
	var old = g.players[0]["landmarks"][0]
	check(g.apply({"type": "play", "player": 0, "index": 1, "replace": old["uid"]}), "landmark replaces a landmark")
	check(g.find_landmark(old["uid"]) == null and g.players[0]["landmarks"].size() == 1, "the old landmark is gone")
	check(g.players[0]["landmarks"][0]["card"] == "base:archive", "the new landmark is in")
	completed = true

func test_full_board_replace_from_the_battle_screen():
	var ui = make_ui(21)
	var bot = AIPlayer.new("midrange")
	var guard = 0
	while ui.game.phase == "mulligan" and guard < 10:
		ui._do(bot.choose(ui.game, 0 if not ui.game.players[0]["mulligan_done"] else 1))
		guard += 1
	guard = 0
	while ui.game.phase != "over" and ui.game.priority != ui.ME and guard < 50:
		ui._do(bot.choose(ui.game, ui.game.priority))
		guard += 1
	var g = ui.game
	while g.has_room(ui.ME):
		g.summon(ui.ME, "base:recruit")
	g.players[ui.ME]["hand"] = ["base:mourner"]
	g.players[ui.ME]["gems"] = 10
	g.players[ui.ME]["mana"] = 10
	check(g.priority == ui.ME and g.stack.is_empty() and g.attacks.is_empty(), "our turn, nothing pending")
	ui._on_hand(0)
	check(ui.selected_hand == 0 and ui._replacing(), "picking a card on a full board asks for a replacement")
	check(ui.message.contains("replace"), "and says so: " + ui.message)
	var victim = g.players[ui.ME]["board"][2]["uid"]
	check(ui._is_target(victim), "own units are offered")
	ui._on_unit(victim, ui.ME)
	check(ui.game.find_unit(victim) == null, "the chosen ally was replaced")
	check(ui.game.players[ui.ME]["board"].any(func(u): return u["card"] == "base:mourner"), "the new unit came in")
	completed = true
