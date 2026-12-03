# Progress
## Session 1 (2026-12-03)
Written: project skeleton, 25 cards (including 2 original champions and their levelled forms), 2 decks, 2 powers, 1 encounter, combat engine, effect engine subset, heuristic AI, placeholder UI, profile saving (wins/losses), 18 GDScript tests, content validator, 7 Python tests.
Verified at the time: content validator and Python tests only (see Fix 1 for Godot results).
Next: UI usability, equipment, landmarks; see ROADMAP.md.

## Fix 1
User ran tests on Godot 4.7.2: compile failure in combat.gd. Added `-> Variant` to nullable functions, a compile test and a Python guard. Re-run passed: 135 checks, 0 failures; user also won a full match.

## Version 0.2
Added: equipment, landmarks, countdown and advance, 18 cards (43 total, 2 new original champions), 2 decks, 1 power, 1 encounter, keyword text, AI support, rebuilt combat screen with menu, 16 engine/screen tests (35 total), 6 content tests (14 total).
Verified: Python tests and content validator. Awaiting: Godot test run.

## Content coverage
Fully implemented (verified): none in engine. Partial: items listed above. Missing: all official champions, regions, adventures, progression. Unverified values: all balance numbers are placeholders.
