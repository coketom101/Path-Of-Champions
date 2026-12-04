extends RefCounted
# Base for test suites in tests/suites/*.gd. run_tests.gd finds every suite file and runs its test_*
# functions, each on a fresh instance. Use check(ok, label) and end every test with `completed = true`.
# The runner's helpers (make_game and the rest) are on `runner`; `db` is the loaded base content.
const CardDB = preload("res://src/engine/card_db.gd")
const Combat = preload("res://src/engine/combat.gd")
const AIPlayer = preload("res://src/ai/ai_player.gd")

var runner
var db
var completed = false

func check(ok, label):
	runner.check(ok, label)

func make_game(powers = []):
	return runner.make_game(powers)

# A main.gd UI on the battle screen of a starter encounter (see run_tests.make_ui).
func make_ui(seed_value):
	return runner.make_ui(seed_value)
