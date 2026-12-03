# Architecture
```
content/<pack>/*.json -> CardDB -> Combat <- actions <- UI / AIPlayer / tests
                                     |-> Effects (data-driven ops)
                                     |-> Rng (seeded)
SaveSystem (user://profiles)
```
## Built
| Module | Path |
|---|---|
| Combat engine | src/engine/combat.gd |
| Effect engine | src/engine/effects.gd |
| Card database | src/engine/card_db.gd |
| AI | src/ai/ai_player.gd |
| Save system | src/save/save_system.gd |
| UI | src/ui/ |
| Validator | tools/validate_content.py |

## Planned modules
champion, constellation, relic, item, adventure, encounter (phases/special rules), reward, progression, studio, mods. Each gets its own folder under src/ and its own JSON kind and schema.

## Decisions
- Units are Dictionaries, so state can be serialised and compared.
- Determinism: seed + action history reproduces a game (same content version).
- Champions, powers and spells are data. Champion-specific code is not allowed in the engine.
- Triggers go through one FIFO queue with a configurable step budget (`max_effect_steps`) against loops.
- Relics, star powers and adventure powers will all be "powers": ability lists attached to a player.
- Content is never executed as code.
- Python is a development tool only. The game will need its own in-engine validator before pack import ships.
