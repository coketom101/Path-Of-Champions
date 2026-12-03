# Test report (2026-12-03)
| Suite | Where | Result |
|---|---|---|
| tests/run_tests.gd (19 tests) | user's PC, Godot 4.7.2, Windows | 135 checks, 0 failures |
| tests/test_content.py (pytest, 8 tests) | build environment | 8 passed |
| tools/validate_content.py | build environment | Content OK |
| Manual play | user's PC | one full match played and won |

History: the first Godot run failed to compile combat.gd (inferred `null` return type, cf. godotengine/godot#98152); fixed with `-> Variant`.
Not covered by tests: UI interaction, and many keyword and rule combinations.
