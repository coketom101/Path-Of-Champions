# The Astralab court: 15 champions for Thomas's Astralab packs (2026-12-05)

Thomas asked for five more champions for each of his three Astralab packs, at the same power level, each with its own
playstyle built around the pack's theme, no clones of existing champions, "really fun to play". They live in
Realmsworn (bundled packs astra_torment / astra_elight / astra_rev, fragment files `<kind>/court.json`) and in
updated .astrapack files he loads into astralab.win.

Design doc (Claude Doc): https://claude.ai/artifact/Y9kZBUJRpdzChp4thCyPb8

| Pack | Champion | Keyword | Plan |
|---|---|---|---|
| Reign of Torment | Lady Sorrowyn | Despair | The enemy discards; punish an empty hand |
| | Casimir | Strings / Puppet | Borrow enemy units until Round End |
| | Ysgarde | Spite | Every hit on your Nexus hits theirs back |
| | Grizelda | Hex | Plant Hexes in the enemy deck that go off when drawn |
| | Brask | Execute | Wound, then execute the weak at Round End |
| Order of the Eternal Light | Mother Celestine | Anoint | Bless the big units waiting in hand |
| | Ser Aldwin | Aegis | Barriers that pay out when they break |
| | Sister Mirabel | Vow | Empty hand, growing pilgrims |
| | Seraphine | Radiance | Overheal the Nexus, burst the stored light |
| | Halvard | Valor | Attackers that grow, more when the Nexus is low |
| The Final Revelation | Ilyth | Gestate | Units that grow in hand before they hatch |
| | Azrakel | Petrify | Turn enemy followers into Ash Statues |
| | Vaeth | Doom | Units that grow as the rounds pass; the end is coming |
| | Thessilune | Invert / Upturned | Swap Power and Health on both sides |
| | Morvath | Entropy / Endure | Everything without Endure wastes away |

## Building and changing them
- `python tools/astralab_court.py` writes every court fragment (cards, champions, keywords, decks, relics, powers,
  constellations). Change numbers there, not in the JSON. Re-run tools/champion_profiles.py and
  tools/journey_stories.py after adding a champion.
- Star powers (tools/astralab_court.py `court_stars`): each of the six stars does something different; 2-star adds a
  mana gem at Game Start, 5-star makes the champion cost 1 less (the champion draw is the level-15 reward Champion's
  Call since PR 106), 3-star upgrades and replaces the 1-star, 6-star is a capstone. tools/star_audit.py: 0 errors.
- Art: 182 themed OpenAI pictures ($7.01) from tools/art/themed_looks/astra_{torment,elight,rev}.json.

## Astralab export
`python tools/export_astralab.py <dir with Thomas's original .astrapacks> <out dir>` translates the court cards into
Astralab's own vocabulary and merges them into his packs (Torment v5, Eternal Light v3, Revelation v4), with webp
pictures and one ready-made deck per champion. Words Astralab lacks are rewritten per card in `overrides()`:
Casimir's "when you take a unit" rides on the take itself, Thessilune's "when you swap an enemy" fires on playing a
swap card, Radiance is a counter on the unit, Hex is an Astralab trap card, our level-up counters become journal
counts. Checked on astralab.win (2026-12-05): all three import with nothing set aside.
