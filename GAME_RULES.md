# Rules as implemented
Values reflect general Runeterra play; simplifications and unverified points are marked.
- Start: 20 Nexus, 4 cards, one mulligan. 30-card decks, max 3 copies (no champion-copy cap yet).
- Round: gems +1 (max 10), mana refills, each player draws 1, attack token alternates.
- Spell mana: unspent mana banks at round end, max 3, spells only.
- Board 6, hand 10 (overdraw obliterates). Drawing from an empty deck loses.
- Two consecutive passes end the round.
- Units use only mana and pass priority. Burst/Focus resolve at once and keep priority; Slow/Focus need an empty stack outside combat. Fast/Slow use a LIFO stack and the opponent may respond.
- Combat: attack, defender may respond and then declares blocks, attacker may respond, strikes resolve left to right.
- SIMPLIFIED: only one response window per side around blocks; attacking with units from hand/Rally edge cases not modelled.
- SIMPLIFIED: Round Start order is attacker first.
- UNVERIFIED: Challenger ignores Elusive/Fearsome here.
- Frostbite: power 0 this round. Stun: removed from combat, cannot attack or block this round. Barrier expires at round end.

## Keywords implemented
challenger, vulnerable, overwhelm, quick_attack, double_attack, tough, barrier, spellshield, regeneration, lifesteal, elusive, fearsome, ephemeral, last_breath (label; use an on_death ability), fury, scout (simplified: first all-Scout attack each round keeps the token), immobile, cant_block.
All others in the requirements are not implemented.
