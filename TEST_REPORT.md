# Test report (2026-12-03)
## First Godot run (user, Godot 4.7.2, Windows)
23 checks, 17 failures, 18 tests: combat.gd failed to compile (untyped function returning null inferred as `null`, cf. godotengine/godot#98152). Fix applied (`-> Variant`); **not yet re-run**. A compile test was added (19 engine tests).

## Table below: current state
| Suite | Result |
|---|---|
| tests/test_content.py (pytest, 8 tests) | 8 passed |
| tools/validate_content.py | Content OK |
| tests/run_tests.gd (19 tests: rules, keywords, loop guard, 50 AI games, determinism, saves) | **NOT RE-RUN** since the compile fix |

The Python tests check content and that names/paths line up. They do not execute or parse GDScript.
