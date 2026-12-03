# Known issues and limits
- GDScript has not yet compiled and passed in Godot; the compile fix is awaiting a re-run.
- No mid-combat save/resume; saves hold only win/loss counts. History replay is not exposed.
- AI is a one-step heuristic: no lookahead, little combo or level-up planning, weak with unusual custom effects. It reads only its own hand and public state by convention, not enforced.
- UI: no target highlighting, animations or card art; challenger selection is basic.
- Level-ups apply to units on board only (not hand/deck), checked after an action finishes.
- Win condition is not checked between individual triggers.
- Created cards beyond hand size are silently dropped.
- Windows export not set up.
