# Test report (2026-12-03)
| Suite | Result |
|---|---|
| tests/test_content.py (pytest, 7 tests) | 7 passed |
| tools/validate_content.py | Content OK |
| tests/run_tests.gd (18 tests: rules, keywords, loop guard, 50 AI games, determinism, saves) | **NOT RUN** - no Godot available |

The Python tests check content and that names/paths line up. They do not execute or parse GDScript.
