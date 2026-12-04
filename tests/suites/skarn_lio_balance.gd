extends "res://tests/suite.gd"
# Skarn and Lio retune (2026-12-04): Skarn's starter deck no longer burns itself out, and both champions
# win a fair share of starter-deck games against the rest of the field.
const BatchSim = preload("res://src/sim/batch_sim.gd")

func test_retuned_numbers():
	check(db.cards["base:skarn"]["abilities"][0]["effects"][1]["amount"] == 1, "Skarn draws 1 when summoned")
	check(not db.decks["base:starter_skarn"]["cards"].has("base:clear_the_clutter"), "no self-Toss in Skarn's starter")
	check(db.cards["base:lio"]["power"] == 3 and db.cards["base:lio"]["level_up"]["at_least"] == 5, "Lio 3 Power, levels after 5 spells")
	check(db.cards["base:lio_2"]["keywords"].has("quick_attack"), "levelled Lio has Quick Attack")
	for id in ["base:starter_skarn", "base:starter_lio"]:
		check(db.deck_list(id).size() == 25, id + " has 25 cards")
	completed = true

func _rate(champ, foes, games):
	var sim = BatchSim.new(db)
	for other in foes:
		sim.add_matchup({"deck": db.champions[champ]["starter_deck"], "level": "normal"},
			{"deck": db.champions[other]["starter_deck"], "level": "normal"}, games, 1)
	sim.run_all()
	return sim.stats()

func test_skarn_and_lio_hold_their_own():
	var foes = ["base:champ_veyra", "base:champ_kael", "base:champ_orla", "base:champ_ysolde", "base:champ_tamsin", "base:champ_nerra"]
	for champ in ["base:champ_skarn", "base:champ_lio"]:
		var s = _rate(champ, foes, 4)
		check(s["win_rate"][0] >= 0.2, "%s wins at least 1 in 5 against starters: %.0f%%" % [champ, 100.0 * s["win_rate"][0]])
		check(s["avg_rounds"] >= 7.5, "%s games last past round 7 (no deck-out): %.1f" % [champ, s["avg_rounds"]])
	completed = true
