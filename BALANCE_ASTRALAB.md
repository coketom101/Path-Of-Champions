# Astralab champions: balance pass

Aurelian (Order of the Eternal Light), Malachar (Reign of Torment) and Eternus (The Final Revelation) are Thomas's own
designs, imported from his Astralab packs. As imported they won almost every game, so this pass moves their numbers into
the same band as the strongest base champions and gives each the PoC kit the base roster has. Every card keeps its idea:
the changes are numbers, how many units carry each keyword, a few costs and the card text that goes with them.
To redo it after a re-import: `python tools/balance_astralab.py` (it only sets values, so it can run again safely).

## Simulation results

All runs use the Normal AI on both sides. "Vs base field" is `tools/champion_matchups.gd`: each starter deck against every
base champion's starter deck, Play local rules (20 Nexus, seats swap). "Ashen Road" is `tools/simulate_adventure.gd`
at champion level 1, seeds 1-20.

| Champion | Ashen Road, before | Ashen Road, after | Vs base field, before | Vs base field, after |
|---|---|---|---|---|
| Aurelian | 20/20 | 6/20 (25/50) | 100% (won every matchup, took 0 Nexus damage) | 74% |
| Malachar | 16/20 | 3/20 (8/50) | 99% (games over by round 5) | 78% |
| Eternus | 15/20 | 5/20 (11/50) | 94% | 74% |

The base roster for comparison (same tools, same seeds): Ashen Road Sefa 14/20, Oren 10, Rhoswen 7, the rest 0-4.
Vs base field: Oren 71%, Orla 69%, Sefa 68%, Idris 63%, Hessa 61%, Tamsin 56%, median about 42%.

With progression (level 10, every star): Ashen Road Aurelian, Malachar and Eternus 20/20, like Sefa 20, Oren 19, Orla 19,
Kael 16. Nightmare Ashen Road at level 20 with every star: Aurelian 19/20, Malachar 13, Eternus 5; Sefa 19, Orla 9, Oren 6.

Notes:
- All three now sit at or a little above the strongest base champions in Play local and in the middle of the strong group
  on Ashen Road. Malachar is the strongest in Play local and the weakest on Ashen Road: making the opponent draw empties the
  base roster's 25-card starter decks (about 1 win in 7 is by deck-out), which matters less against adventure enemies.
- Eternus still wins by playing a 100-cost Eternus (999 to the enemy Nexus). The Awakening numbers are about half, so
  that now happens around round 10-12 instead of 6-8, if the deck survives.
- The before numbers are from main before this change (git `a403f14`), with the same commands.

## Main changes

- **Keywords got smaller and are spread thinner.** Judgement 3 Nexus damage + heal 2 → 1 damage. Blessed heal 2/3 → 1/1.
  Conviction +2|+2 → +1|+0. Torment hit for every enemy card played, drawn or overdrawn with no limit, on every unit →
  only the first enemy draw and the first overdraw each round, and only on Malachar, the Acolyte, the Punisher and the
  Colossus. Awakening values are about half.
- **Units are back on the curve.** Most units carried two or three extra stats and two or three keywords (Celestial Arbiter
  was a 6-mana 9|9 with five keywords). They are now close to the strongest base units of the same cost.
- **Healing is about a third** (most cards healed 4-8, now 1-3), so Aurelian still out-heals but can be raced.
- **A few costs went up** where one card carried the deck: Blade of Retribution 4 → 5, Cathedral 3 → 5, Divine Blessing
  1 → 2, Sacred Sacrifice 2 → 3, Throne of Judgement 5 → 6, Blood Toll 2 → 3.
- **Level-ups take longer:** Aurelian 6 → 10 cards drawn, Malachar 8 → 10 enemy cards played.
- **New kit (all original):** six star powers each (the 3-star power replaces the 1-star one, as in PoC), a signature relic,
  a constellation with the five bonus stars, and level rewards (level 5 support card, level 9 the relic, level 13
  Champion's Crest).
- The decks are unchanged (40 cards, 3 champions).

## Every change, card by card

### Order of the Eternal Light (astra_elight)

- **Judgement** (keyword): Attack: Deal 3 to the enemy Nexus and heal your Nexus 2. → Attack: Deal 1 to the enemy Nexus.
- **Blessed** (keyword): Round Start: Heal me 2 and your Nexus 3. → Round Start: Heal me 1 and your Nexus 1.
- **Conviction** (keyword): Attack: Grant me +2/+2. → Attack: Grant me +1|+0.
- **Aurelian – Divine Retribution**: 4 mana 6|9 → 4 mana 4|6; keywords Tough, Lifesteal, Judgement, Blessed, Conviction → Tough, Lifesteal, Judgement; text: “Round Start: Heal all allies and your Nexus 4, grant all allies +1/+1 and create a Divine Blessing in hand. Attack: Deal 2 to all enemy units.” → “Round Start: Heal all allies and your Nexus 1 and create a Divine Blessing in hand. Attack: Deal 1 to all enemy units.”
- **Aurelian – The Eternal Judge**: 4 mana 4|7 → 4 mana 3|4; keywords Tough, Judgement, Blessed, Conviction → Tough, Judgement; level up cards_drawn 6 → 10; text: “When I'm summoned, heal your Nexus 4 and create a Divine Blessing in hand. Level up: You've drawn 6+ cards.” → “When I'm summoned, heal your Nexus 2 and create a Divine Blessing in hand. Level up: You've drawn 10+ cards.”
- **Aurelian's Holy Retribution**: text: “Deal 5 to an enemy unit. Heal your Nexus 4. Create an Aurelian in your deck.” → “Deal 3 to an enemy unit. Heal your Nexus 1. Create an Aurelian in your deck.”
- **Blade of Retribution**: 4 mana 5|6 → 5 mana 3|3; keywords Challenger, Conviction, Judgement → Challenger, Judgement; text: “Attack: Deal 2 to all enemy units and heal your Nexus 2.” → “Attack: Deal 1 to all enemy units.”
- **Cathedral of Eternal Light**: 3 mana → 5 mana; text: “When I'm summoned, heal your Nexus 4. Round Start: Heal your Nexus 4 and draw 1.” → “Round Start: Draw 1.”
- **Celestial Arbiter**: 6 mana 9|9 → 6 mana 4|4; keywords Tough, Overwhelm, Judgement, Conviction, Blessed → Judgement; text: “When I'm summoned, deal 4 to all enemy units and heal your Nexus 6. Attack: Grant all allies +2/+2.” → “When I'm summoned, deal 1 to all enemy units. Attack: Give other allies +1|+1 this round.”
- **Divine Blessing**: 1 mana → 2 mana; text: “Heal your Nexus 5. Give an ally +2/+3 this round.” → “Heal your Nexus 1. Give an ally +1|+1 this round.”
- **Divine Oracle**: 3 mana 3|5 → 3 mana 2|3; keywords Blessed, Judgement → Blessed; text: “When I'm summoned, heal your Nexus 3. Round Start: Draw 1.” → “When I'm summoned, draw 1.”
- **Divine Protection**: text: “Give all allies SpellShield and Tough this round. Heal your Nexus 6.” → “Give all allies SpellShield and Tough this round. Heal your Nexus 2.”
- **Final Judgement**: text: “Deal 6 to all enemy units and 4 to their Nexus. Heal your Nexus 8 and draw 2.” → “Deal 2 to all enemy units. Heal your Nexus 3 and draw 1.”
- **Herald of Salvation**: 5 mana 5|8 → 5 mana 3|4; keywords Lifesteal, Blessed, Judgement → Lifesteal, Blessed; text: “When I'm summoned, heal your Nexus 5. Round Start: Heal all allies and your Nexus 3.” → “When I'm summoned, heal your Nexus 2. Round Start: Heal all allies 1.”
- **Holy Retribution**: text: “Deal 5 to an enemy unit. Heal your Nexus 4.” → “Deal 3 to an enemy unit. Heal your Nexus 1.”
- **Initiate of Light**: 1 mana 2|3 → 1 mana 1|2; keywords Blessed, Judgement → Blessed; text: “When I'm summoned, heal your Nexus 2.” → “When I'm summoned, heal your Nexus 1.”
- **Inquisitor of Dawn**: 3 mana 4|5 → 3 mana 2|3; keywords Judgement, Conviction, Overwhelm → Overwhelm, Conviction; text: “When I'm summoned and at Round Start, grant me +1/+1.” → “Conviction.”
- **Light Unending**: text: “Create an Initiate of Light in hand. Draw 1 and heal your Nexus 5.” → “Create an Initiate of Light in hand. Heal your Nexus 2.”
- **Mark of Judgement**: text: “Grant an ally Judgement, Blessed and +2/+2.” → “Grant an ally Judgement and +1|+0.”
- **Sacred Sacrifice**: 2 mana → 3 mana; text: “Draw 2. Heal your Nexus 5.” → “Draw 2. Heal your Nexus 1.”
- **Shield of the Faithful**: 2 mana 3|5 → 2 mana 2|3; keywords Tough, Blessed → Tough; text: “When I'm summoned, heal your Nexus 4. Round Start: Grant me +0/+1.” → “When I'm summoned, heal your Nexus 1.”
- **Throne of Judgement**: 5 mana → 6 mana; text: “When I'm summoned, heal your Nexus 5. Round Start: Heal all allies 3 and your Nexus 5. Create a Holy Retribution in hand.” → “When I'm summoned, create a Holy Retribution in hand. Round Start: Heal all allies and your Nexus 1.”

New:

- Star power **Dawn Vow I**: Game Start: Create a Divine Blessing in hand.
- Star power **Lantern of Mercy**: Round End: Heal all allies 1.
- Star power **Dawn Vow III**: Game Start: Create a Divine Blessing and a Mark of Judgement in hand.
- Star power **Unbroken Faith**: When an ally with Judgement attacks, deal 1 more to the enemy Nexus. Once per round.
- Star power **Choir Ascendant**: Round Start: From round 4, grant all allies +0|+1.
- Star power **The Eternal Verdict**: When your champion levels up, create a Final Judgement in hand.
- Signature relic **Sunforged Censer** (epic): Aurelian only. Game Start: Create a Holy Retribution in hand.
- Constellation: each of the six stars gives a star power (3 stars replaces the 1-star one), plus Nexus, gold, a card and the five bonus stars.
- Level rewards: level 5 adds a support card, level 9 unlocks the signature relic, level 13 gives the champion Champion's Crest.

### Reign of Torment (astra_torment)

- **Torment** (keyword): Whenever your opponent plays, draws or overdraws a card, deal 1 damage to their Nexus. → Each round, the first card your opponent draws and the first card they overdraw each deal 1 to their Nexus.
- **Agony Colossus**: 6 mana 8|8 → 6 mana 6|6; keywords Overwhelm, Tough, Torment → Overwhelm, Torment; text: “Torment. Whenever your opponent plays a card, deal 1 to all enemy units. Round Start: Your opponent draws 2.” → “Torment. Whenever your opponent plays a card, deal 1 to a random enemy unit. Round Start: Your opponent draws 1.”
- **Blood Tax Collector**: 3 mana 4|4 → 3 mana 2|3; keywords Torment → none; text: “Torment. When your opponent plays a spell, drain 2 from their Nexus. Round Start: Your opponent draws 1.” → “When your opponent plays a spell, drain 1 from their Nexus. Round Start: Your opponent draws 1.”
- **Blood Toll**: 2 mana → 3 mana; text: “Deal 3 to the enemy Nexus. Both players draw 1.” → “Deal 2 to the enemy Nexus. Both players draw 1.”
- **Chain Warden**: 2 mana 3|4 → 2 mana 1|3; keywords Tough, Torment → Tough; text: “Torment. When your opponent plays a unit, deal 2 to it.” → “The first time each round your opponent plays a unit, deal 1 to it.”
- **Chains of Agony**: text: “Stun an enemy and deal 4 to it. Deal 1 to the enemy Nexus. Your opponent draws 1.” → “Stun an enemy and deal 2 to it. Your opponent draws 1.”
- **Crimson Inquisitor**: 3 mana 4|5 → 3 mana 2|3; keywords Fearsome, Overwhelm, Torment → Fearsome; text: “Torment. Whenever your opponent plays a card, permanently grant me +2/+1.” → “Whenever your opponent plays a card, give me +1|+0 this round.”
- **Curse of Silence**: text: “Deal 2 to the enemy Nexus. Your opponent draws 2. This round, each enemy spell played deals 3 to their Nexus.” → “Deal 1 to the enemy Nexus. Your opponent draws 1. This round, each enemy spell played deals 1 to their Nexus.”
- **Eternal Suffering**: text: “Deal 4 to the enemy Nexus. Your opponent draws 2. For the rest of the game, the first two enemy cards each round deal 3 to their Nexus.” → “Deal 3 to the enemy Nexus. Your opponent draws 2. For the rest of the game, the first enemy card each round deals 1 to their Nexus.”
- **Malachar – Lord of Agony**: 4 mana 5|8 → 4 mana 5|6; keywords Tough, Fearsome, Lifesteal, Torment → Tough, Fearsome, Torment; text: “Torment. Whenever your opponent plays a card, deal 1 additional damage to their Nexus. On their third card each round, drain 3 and grant me +2/+2.” → “Torment. Whenever your opponent plays a card, deal 1 to their Nexus. On their third card each round, drain 2 and grant me +1|+1.”
- **Malachar – The Torment King**: 4 mana 4|6 → 4 mana 3|5; keywords Tough, Fearsome, Torment → Tough, Torment; level up enemy_cards_played 8 → 10; text: “Torment. Level up: Your opponent has played 8+ cards.” → “Torment. Level up: Your opponent has played 10+ cards.”
- **Malachar's Blood Toll**: text: “Deal 3 to the enemy Nexus. Both players draw 1. Create a Malachar in your deck.” → “Deal 2 to the enemy Nexus. Both players draw 1. Create a Malachar in your deck.”
- **Painful Decision**: text: “Deal 2 to the enemy Nexus. Your opponent draws 1. The next enemy card played this round deals 3 to their Nexus.” → “Deal 1 to the enemy Nexus. Your opponent draws 1. The next enemy card played this round deals 1 to their Nexus.”
- **Retribution**: text: “Deal 2 to all enemy units, then deal 1 more to them for each enemy card played this round. Deal 2 to the enemy Nexus. Your opponent draws 1.” → “Deal 1 to all enemy units, then 1 more to them for each enemy card played this round. Deal 1 to the enemy Nexus. Your opponent draws 1.”
- **Soul Harvester**: 4 mana 4|6 → 4 mana 3|5; keywords Lifesteal, Torment → Lifesteal; text: “Torment. Whenever your opponent plays a card, heal your Nexus 2 and grant me +1/+1.” → “Whenever your opponent plays a card, heal your Nexus 2 and grant me +0|+1.”
- **Temple of Agony**: text: “Round Start: Your opponent draws 1. On their second card each round, deal 2 to their Nexus, heal yours 2 and draw 1.” → “Round Start: Your opponent draws 1. On their second card each round, deal 1 to their Nexus, heal yours 1 and draw 1.”
- **The Punisher**: 5 mana 6|6 → 5 mana 4|5; text: “Torment. Round Start: Your opponent draws 1. On their third card each round, deal 4 to all enemy units and 2 to their Nexus.” → “Torment. Round Start: Your opponent draws 1. On their third card each round, deal 2 to all enemy units and 1 to their Nexus.”
- **Throne of Torment**: text: “Round Start: Your opponent draws 2. Each of their first three cards played each round deals 2 to their Nexus.” → “Round Start: Your opponent draws 1. The first card they play each round deals 1 to their Nexus.”
- **Torment Acolyte**: 1 mana 2|3 → 1 mana 1|1
- **Painful Decision** (effect of a spell): numbers lowered to match the card text
- **Eternal Suffering** (effect of a spell): numbers lowered to match the card text
- **Curse of Silence** (effect of a spell): numbers lowered to match the card text

New:

- Star power **Cruel Tithe I**: Game Start: Create a Blood Toll in hand.
- Star power **Weight of Chains**: The first time your opponent draws a card each round, heal your Nexus 1.
- Star power **Cruel Tithe III**: Game Start: Create a Blood Toll and a Painful Decision in hand.
- Star power **Rack and Ruin**: Round End: If your opponent played 3+ cards this round, deal 2 to their Nexus.
- Star power **Spiteful Court**: When your champion levels up, create a Retribution in hand.
- Star power **Endless Torment**: The first card your opponent plays each round deals 1 to their Nexus.
- Signature relic **Thorned Diadem** (epic): Malachar only. Game Start: Create a Chains of Agony in hand. Your opponent draws 1.
- Constellation: each of the six stars gives a star power (3 stars replaces the 1-star one), plus Nexus, gold, a card and the five bonus stars.
- Level rewards: level 5 adds a support card, level 9 unlocks the signature relic, level 13 gives the champion Champion's Crest.

### The Final Revelation (astra_rev)

- **Devotion** (keyword): Attack: Awakening 2. → Attack: Awakening 1.
- **Sacrifice** (keyword): When I am destroyed: Awakening 5. → When I am destroyed: Awakening 3.
- **Preservation** (keyword): Round Start: Heal your Nexus 3. → Round Start: Heal your Nexus 1.
- **Ancient Prayer**: text: “Awakening 3. Heal your Nexus 3.” → “Awakening 2. Heal your Nexus 2.”
- **Architect of Destiny**: 5 mana 5|7 → 5 mana 4|6; text: “When summoned: Awakening 10. Round Start: Awakening 4 (in addition to Meditation).” → “When summoned: Awakening 6. Round Start: Awakening 2 (in addition to Meditation).”
- **Celestial Cataclysm**: text: “Awakening 10. Deal 4 to all enemy units.” → “Awakening 6. Deal 2 to all enemy units.”
- **Disciple of Eternity**: 1 mana 2|3 → 1 mana 1|3; text: “When summoned: Awakening 3.” → “When summoned: Awakening 2.”
- **Divine Intervention**: text: “Awakening 5. Deal 5 to an enemy unit and heal your Nexus 4.” → “Awakening 3. Deal 3 to an enemy unit and heal your Nexus 2.”
- **Eternal Crusader**: 4 mana 5|6 → 4 mana 4|5; keywords Devotion, Challenger, Lifesteal → Devotion, Challenger; text: “Nexus Strike: Awakening 8.” → “Nexus Strike: Awakening 4.”
- **Eternal Protection**: text: “Awakening 4. Grant an ally SpellShield and +0/+3.” → “Awakening 2. Grant an ally SpellShield and +0|+2.”
- **Eternus's Final Ritual**: text: “Awakening 25. Heal your Nexus 8 and draw 2. Create an Eternus in your deck at base cost.” → “Awakening 15. Heal your Nexus 4 and draw 1. Create an Eternus in your deck at base cost.”
- **Gateway of Revelation**: text: “When summoned: Awakening 15. Round Start: Awakening 10 and heal your Nexus 4.” → “When summoned: Awakening 10. Round Start: Awakening 5 and heal your Nexus 2.”
- **Guardian of the Seal**: 2 mana 3|5 → 2 mana 2|4; text: “When summoned: Awakening 5 and heal your Nexus 2.” → “When summoned: Awakening 3 and heal your Nexus 1.”
- **Herald of the Absolute**: 7 mana 8|10 → 7 mana 6|7; text: “When summoned: Awakening 20, deal 4 to all enemy units and heal your Nexus 5. Round Start: Awakening 5.” → “When summoned: Awakening 12, deal 2 to all enemy units and heal your Nexus 3. Round Start: Awakening 3.”
- **Hourglass of Destiny**: text: “When summoned: Awakening 8. Round Start: Awakening 5 and draw 1.” → “When summoned: Awakening 5. Round Start: Awakening 3.”
- **Keeper of Time**: 3 mana 3|5 → 3 mana 2|5; text: “When summoned, draw 1. Round Start: Gain 2 spell mana.” → “When summoned, draw 1. Round Start: Gain 1 spell mana.”
- **Prophet of Revelation**: 3 mana 3|4 → 3 mana 2|4; text: “When summoned: Awakening 8, then draw an Eternus from your deck.” → “When summoned: Awakening 5, then draw an Eternus from your deck.”
- **Sacrificial Guardian**: 4 mana 4|7 → 4 mana 3|6; text: “When summoned, heal your Nexus 5. When I am destroyed, draw 2.” → “When summoned, heal your Nexus 2. When I am destroyed, draw 1.”
- **Shatter the Seals**: text: “Awakening 15. Heal your Nexus 3.” → “Awakening 12. Heal your Nexus 2.”
- **Temple of Eternity**: text: “When summoned: Awakening 4. Round Start: Awakening 4.” → “When summoned: Awakening 3. Round Start: Awakening 3.”
- **The Final Ritual**: text: “Awakening 25. Heal your Nexus 8 and draw 2.” → “Awakening 20. Heal your Nexus 4 and draw 1.”
- **Time Distortion**: text: “Awakening 8. Gain 2 spell mana.” → “Awakening 5. Gain 2 spell mana.”
- **Unseal the Scriptures**: text: “Awakening 5. Draw 2.” → “Awakening 3. Draw 1.”

New:

- Star power **Patient Vigil I**: Game Start: Awakening 5.
- Star power **Martyr's Due**: When an ally dies, Awakening 2.
- Star power **Patient Vigil III**: Game Start: Awakening 10 and create an Ancient Prayer in hand.
- Star power **Turning Ages**: Round End: Awakening 2.
- Star power **Wardens of the Seal**: The first time you summon an ally each round, grant it +0|+2.
- Star power **The Last Revelation**: Round Start: From round 6, Awakening 5.
- Signature relic **Sealbreaker Key** (epic): Eternus only. Game Start: Awakening 8.
- Constellation: each of the six stars gives a star power (3 stars replaces the 1-star one), plus Nexus, gold, a card and the five bonus stars.
- Level rewards: level 5 adds a support card, level 9 unlocks the signature relic, level 13 gives the champion Champion's Crest.

