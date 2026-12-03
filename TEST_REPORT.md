# Test report (2026-12-03)
## Version 0.2
| Suite | Where | Result |
|---|---|---|
| tests/test_content.py (pytest, 14 tests) | build environment | 14 passed |
| tools/validate_content.py | build environment | Content OK |
| tests/run_tests.gd (35 tests, incl. 50 AI games per encounter and screen tests) | - | **NOT RUN** on 0.2 |

The Python tests include checks that method names referenced across scripts exist. They do not parse or execute GDScript.

## Version 0.1
- user's PC, Godot 4.7.2: 135 checks, 0 failures, 19 tests. One full match played and won.
- First run failed to compile (inferred `null` return type, cf. godotengine/godot#98152); fixed with `-> Variant`.
