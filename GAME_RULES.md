# Rules as implemented
All balance numbers are placeholders.

## Basics
- 20 Nexus, 4 cards, one mulligan. 30-card decks, max 3 copies (no champion-copy cap yet).
- Round: gems +1 (max 10), mana refills, each player draws 1, attack token alternates.
- Spell mana: unspent mana banks at round end, max 3; spells and equipment can use it.
- Board 6 slots shared by units and landmarks, hand 10. Drawing from an empty deck loses.
- Two consecutive passes end the round.
- Units, landmarks and equipment pass priority when played. Burst/Focus resolve at once; Slow/Focus need an empty stack outside combat. Fast/Slow use a LIFO stack.

## Equipment
- Equipped to an ally; grants stats, keywords and abilities. One per unit.
- Returns to hand when the wearer dies or the equipment is replaced.
- Each equipment can be played at most once per round.
- ASSUMED: can only be played outside combat with an empty stack.
- ASSUMED: replacing equipment never kills the wearer (it is left with at least 1 health).

## Landmarks
- Take a board slot; cannot attack, block or be damaged. Can be destroyed by effects.
- Countdown drops by 1 at Round Start; at 0 the effect happens and the landmark is destroyed.
- ASSUMED: countdowns tick after Round Start abilities; landmarks use normal mana only.
- Full board: to play a unit or landmark, choose one of your own units or landmarks to obliterate first (no Last Breath).

## Sources for equipment and landmark rules
- https://support.riotgames.com/en-us/legends-of-runeterra/gameplay/card-types-and-how-they-work (official: landmarks)
- https://runeterra-guide.pages.dev/keywords/ (fan guide: equipment, countdown, advance)
- https://vip-develop.dotesports.com/?p=659544 (press article: equipment uses spell mana, passes priority, one per unit)

## Other simplifications
- One response window per side around blocks; strikes resolve left to right.
- Round Start order is attacker first.
- UNVERIFIED: Challenger ignores Elusive/Fearsome.
- Frostbite: power 0 this round. Stun: removed from combat, cannot attack or block this round. Barrier expires at round end.

## Keywords implemented
See content/base/keywords.json (34 keywords). Scout is simplified; last_breath is a label (use an on_death ability). 0.15 added Formidable, Titanic, Brash, Deathless, Spirit, Gloom, Augment, Evolve, Lurk and Support with our own rules (see EFFECT_ENGINE.md); they are not copies of any official wording or values.
Foresee and Conjure are our own names for "look at the top cards and choose one" and "choose one of three cards to create".

## Champions and relics (0.4)
Placeholder values: XP from level n to n+1 is 100 + 40 x (n - 1); 40 XP per battle win, 300 for completing The Ashen Road. Relic slots: 1 at level 1, 2 at level 4, 3 at level 10. Relics are not used up. A relic found in a run joins the inventory when the run ends, win or lose.

## Constellations (0.6)
Placeholder costs: stars cost 10/25/50/80/120/200 fragments, with crystals from 3 stars up; bonus stars cost gemstones. Completing The Ashen Road pays 20 fragments, 1 star crystal, 30 gemstones and 50 stardust (loss: 5 fragments, 5 gemstones), plus 2 fragments per battle won.

## Adventures (0.3)
Values are our own placeholders, not official Path of Champions numbers.
- Nexus health carries over between battles (minimum 1 after a win). Max Nexus 20 at the start.
- Losing (or drawing) a battle ends the run. No revive tokens yet.
- Rewards: battles pay gold and may offer a choice of 3 cards or powers (skippable). Powers already owned are not offered.
- Shop: 3 cards (price 10 + 3 x cost) and 1 power (30/45/60 by rarity); remove one card for 25 gold per shop. The champion cannot be removed.
- Healer: restores 8 Nexus health, up to the maximum.
- Events: options can cost gold or Nexus health; an option that would drop Nexus to 0 cannot be picked.
