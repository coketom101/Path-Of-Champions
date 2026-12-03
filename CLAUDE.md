# Notes for future sessions
- Read PROGRESS.md and KNOWN_ISSUES.md first. Full requirements live in the claude.ai Project instructions.
- Godot 4 + GDScript. Scripts use `preload` constants, not `class_name`, so headless runs need no editor cache.
- First priority: run `tests/run_tests.gd` in Godot and fix failures. Nothing in GDScript is verified yet.
- State changes only through `Combat.apply(action)`. UI and AI never mutate state (tests may).
- New op/trigger/condition: update effects.gd or combat.gd, the schema, EFFECT_ENGINE.md, and add a test.
- Use `rng` from the engine, never global random functions.
- Do not mark anything done without a passing test. Do not invent official PoC values.
