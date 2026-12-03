# Notes for future sessions
- Read PROGRESS.md and KNOWN_ISSUES.md first. Full requirements live in the claude.ai Project instructions.
- Godot 4 + GDScript. Scripts use `preload` constants, not `class_name`, so headless runs need no editor cache.
- Last verified in Godot: 0.1 (135 checks, 0 failures, 4.7.2). 0.2 (equipment, landmarks, new UI) awaits the user's test run.
- Each test must end with `completed = true`.
- Any function that can `return null` must declare `-> Variant` (Godot 4.7 parse errors otherwise).
- State changes only through `Combat.apply(action)`. UI and AI never mutate state (tests may).
- New op/trigger/condition: update effects.gd or combat.gd, the schema, EFFECT_ENGINE.md, and add a test.
- Use `rng` from the engine, never global random functions.
- Do not mark anything done without a passing test. Do not invent official PoC values.
