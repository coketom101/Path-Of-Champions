# Roadmap
Legend: [x] verified, [~] written but unrun or partial, [ ] not started
## Phase 1 Foundation
[x] structure [x] Git [x] architecture docs [~] schemas (cards formal; adventures validated by code) [x] test runner [x] save foundation [x] Godot UI
## Phase 2 Combat prototype
[x] mana [x] cards/units [x] attack/block [x] spells [x] priority [x] Nexus [x] basic AI [x] test encounter
## Phase 3 Effect engine
[x] triggers/conditions/targets/queue [x] keywords (34; the brief's list done in 0.15) [~] champion level-up (3 counters) [x] equipment [x] landmarks/countdown [x] expressions and scaling [x] custom counters [ ] multi-target choice [x] cost modifiers in hand (0.15) [x] discard/Toss/Forge/spell copies/Foresee/Conjure (0.15)
## Phase 4 Path of Champions play
[~] roster (20 original champions; batch 1 in 0.11, batch 2 from Thomas's concepts in 0.12, batch 3 in 0.16) [x] star powers [x] relics (inventory, slots, loadouts, saved builds) [x] items (0.13) [x] adventure powers (9, rarity weights) [x] maps (fixed, branching) [x] rewards (cards, powers, gold) [x] shops [x] healers [x] bosses (6; phases at half Nexus, 0.17) [x] events [x] adventures (7, unlocks, mutators, Nightmare; 0.17) [x] random maps (0.20) [x] revive tokens and rerolls (0.18) [x] support champions (0.18)
## Phase 5 Progression
[x] levels 1-50 (editable table) [x] constellations (variants, bonus stars) [x] currencies [x] quests/challenges/achievements (0.19) [x] legend levels (0.19) [x] unlocks (rule-based) [x] adventure records on profile [x] mid-run saving
## Phase 6 Studio
[x] studio model (undo/redo, duplicate, search, filter, validation, save, import/export) [x] card editor [x] power/relic editor [x] deck editor [x] battle (encounter) editor [~] champion editor (basic fields) [x] visual rule builder (trigger, conditions, effects, limits, nested effects, expressions) [x] playtest [x] constellation editor (0.10, drag and drop) [x] adventure map editor (0.10, drag and drop, playtest from any stop) [x] reward editor (0.14) [x] quest editor (0.19) [x] card item editor (0.13) [~] settings screen (0.14: reward profile, replay pace, full screen)
## Phase 7-9
[~] presentation pass (0.8: new menu, battle board, map, champion and studio screens) [x] pack manager (0.9: several packs, enable/disable, order, dependencies, overrides and conflicts, import/update/duplicate/export, version backups and restore) [x] sandbox (0.9: battle lab, hotseat, tools, replay, state inspector, sandbox profile) [ ] content, balancing, advanced AI, Windows export

## Next milestones (from the 0.11 gap audit, COVERAGE.md)
1. Card items: item system, starting-deck items, item stops, card item editor (done in 0.13); reward editor and settings (done in 0.14).
2. Missing rules words (done in 0.15; several targets, Capture and champion spells done since, deck cost changes for named cards in 0.23).
3. Roster batches 2 and 3 (done in 0.12 and 0.16); more relics and adventure powers next.
4. Adventures 2-5 up to Nightmare, boss phases (done in 0.17: 7 adventures, 2 Nightmare); missing stop types next.
5. Support champions, revive tokens, rerolls, saved relic builds (done in 0.18).
6. Legend levels, quests, daily/weekly/monthly challenges, achievements (done in 0.19).
7. Modes: random maps, daily seeded, weekly, boss rush, endless (done in 0.20); draft and double champion (done in 0.21); monthly trial, Nightmare of the week, Wild Draft, constellation trials and rule twists (modes batch, 2026-12-04).
8. AI look-ahead, difficulty levels, paced enemy turns (done in 0.22); more styles next.
9. Animations, settings, audio (done in 0.24), art import (card images from packs done in 0.23), accessibility, balance reports, Windows build.
10. Astralab import (done in 0.23); new original champions Oren and Brisa (0.23).
11. astralab.win baseline (0.24): Cards library, Undo/Redo, Auto pass, keyword hover boxes, card frames per type, Play local, vs splash, sound and music (done). Tutorial, Simulation screen and Deckbuilder (done in 0.25). Match history with replays, playback speed, Skip, effects level and a sound toggle (done in 0.26). Battle animations (done in 0.27). Tournaments and the sandbox extras, who goes first and unshuffled decks (done in 0.28). The astralab feature list is now covered.
12. Original archetype expansion, in tested batches (never ports of existing cards). Batch 1 (0.29): deck-burn (Idris Vellum) and revive (Sefa Lanternwake). Relics and items batch 1 (0.30): 31 relics and 18 card items built around the archetypes, with rarities and pictures. Next batches: landmark builders, discard-to-power, frostbite control variants, spell-copying, swarm tokens. After that: an original archetype expansion of champions and cards (never one-for-one ports of LoR cards).
