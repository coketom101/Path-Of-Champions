# Content schema (version 1)
Machine-readable: content/schemas/cards.schema.json. IDs are `pack:name` and must stay stable. 0.2 only adds fields and values; 0.1 content stays valid.

## cards.json
All: id, name, type, cost. Optional: text, token.
| type | required | optional |
|---|---|---|
| unit | power, health (1+) | keywords, abilities, champion, level_up {counter, at_least, into} |
| spell | speed, effects | target |
| equipment | power, health (0+) | keywords, abilities |
| landmark | - | abilities, countdown (1+) |

Spell targets: any_unit, ally_unit, enemy_unit, any_landmark, ally_landmark, enemy_landmark, ally_countdown.
Level-up counters: self_kills, ally_kills, allies_survived_damage, allies_equipped, countdowns_completed.

## Other files
- decks.json: id, name, cards {id: copies}. Optional: champion (must be in the deck), format. `format: "starter"` marks an adventure starting deck (10-40 cards); other decks must have exactly 30.
- powers.json: id, name, rarity, text, abilities.
- encounters.json: id, name, description, seed, player/enemy {deck, nexus, powers, personality}. The UI picks a new seed and ignores `seed`.
- keywords.json: id, name, text (display only).
- pack.json: manifest (not read by the game yet).
- adventures.json: see below.

## adventures.json (added in 0.3)
| field | meaning |
|---|---|
| id, name, description, difficulty | display |
| champions | starter deck ids the player may pick |
| start | {nexus, gold, powers, nodes: [start node ids]} |
| pools | named lists of ids. `cards` and `powers` are the defaults for rewards and shops |
| prices | card_base, card_per_mana, power_common/rare/epic, removal (gold) |
| power_weights | rarity -> weight for power offers |
| healer_amount | default heal for healer nodes |
| enemy_powers | optional powers given to every enemy (adventure mutator) |
| nodes | list of nodes (below) |

Node: id, type, name, x (column), y (row), next [node ids; empty = final node], description.
Types: encounter, elite, boss (need `enemy`), shop (`shop` {cards, powers, card_pool, power_pool}), healer (`heal`), card, power, gold (use `reward`), event (`event` {text, options}).
- enemy: deck or cards, nexus, powers, personality.
- reward: gold, heal, max_nexus, cards [ids], powers [ids], choose ("card" or "power"), count, pool.
- event option: label, cost {gold, nexus}, reward.
The validator rejects unknown ids, broken links, unreachable nodes and routes that loop.

## Run saves
`user://profiles/<profile>_run.json` holds one active run: deck, Nexus, gold, powers, map position, pending offer, RNG state and, during a battle, its seed and action history. Profile saves are version 2 (adds `adventures` {started, won, lost, completed}); version 1 profiles are upgraded on load.

Decks, powers, encounters, keywords and manifests have no formal schema yet. `text` is not generated from effects.
