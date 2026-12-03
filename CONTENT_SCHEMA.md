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
- decks.json: id, name, champion, cards {id: copies}.
- powers.json: id, name, rarity, text, abilities.
- encounters.json: id, name, description, seed, player/enemy {deck, nexus, powers, personality}. The UI picks a new seed and ignores `seed`.
- keywords.json: id, name, text (display only).
- pack.json: manifest (not read by the game yet).

Decks, powers, encounters, keywords and manifests have no formal schema yet. `text` is not generated from effects.
