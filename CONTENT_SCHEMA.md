# Content schema (version 1)
Machine-readable: content/schemas/cards.schema.json. IDs are `pack:name` and must stay stable.
- cards.json: id, name, type (unit|spell), cost; units: power, health, keywords, abilities, champion, level_up {counter, at_least, into}; spells: speed, target, effects. Optional text, token.
- decks.json: id, name, champion, cards {id: copies}.
- powers.json: id, name, rarity, text, abilities.
- encounters.json: id, name, seed, player/enemy {deck, nexus, powers, personality}. The UI currently picks a new seed and ignores `seed`.
- pack.json: manifest (not read by the game yet).
Decks, powers, encounters and manifests have no formal schema yet; the validator checks references and abilities.
`text` is display only and is not generated from effects.
