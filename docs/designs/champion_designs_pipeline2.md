# Original champion designs: pipeline 2 (complex)

Eight champions with more moving parts than pipeline 1: stance swaps, twin champions, a gambling resource, pacts with debts, a champion that learns across a whole adventure, an alternative win built from seven different deeds, a charge-and-release champion and a fusion champion. Each is a full champion package with every section, as in [pipeline 1](champion_designs_pipeline1.md), which also explains the notation (`trigger [conditions] -> op target args`).

All names, lore, card names and text are original. Nothing is taken from Legends of Runeterra or any other franchise, and none of these is a port of an existing champion. They use general card game mechanics only.

Written 2026-12-04 against main at 0.30. Names checked against main and against the expansion batch 2 PR (Hollis Cairnwright, Vesna Charwick, Caius Prismhand, Tibbet Moorwhistle), which also takes `tools/roster_batch6.py`; these would go in batch 7 or 8.

## Contents
- [At a glance](#at-a-glance)
- [Engine patterns these designs rely on](#engine-patterns-these-designs-rely-on)
- [11. Rosalind Vey: two stances that swap every round](#11-rosalind-vey-the-two-key-bard)
- [12. Wynn Ashgrave: hit exactly 21 Fortune](#12-wynn-ashgrave-the-bone-caster)
- [13. Severine Marrow: pacts now, debts later](#13-severine-marrow-the-oath-broker)
- [14. Nim: learns keywords for the whole adventure](#14-nim-the-unfinished)
- [15. Corwen and Ilka: twin champions](#15-corwen-and-ilka-brightwater-the-split-crown)
- [16. Orrin Sevenfold: seven sigils, then you win](#16-orrin-sevenfold-the-sigil-scribe)
- [17. Hesper Vane: store a charge, then release it](#17-hesper-vane-the-lamplighter-of-gale-point)
- [18. Sola Brindlethorn: fuse two allies into one](#18-sola-brindlethorn-the-graftwarden)
- [Engine and UI work for pipeline 2](#engine-and-ui-work-for-pipeline-2)

## At a glance

| # | Champion | Region (new) | What makes it complex | Forms | Engine work |
|---|---|---|---|---|---|
| 11 | Rosalind Vey | Chorale Hollow | Two stances that swap at Round End, each with its own level-up; a "Hold" to stay put; a per-round Chord bonus | 4 | None. Optional `ally_card` target for one card |
| 12 | Wynn Ashgrave | Knucklebone Crossing | A Fortune total you push to exactly 21 for a Jackpot; over 21 you Bust; 4 Jackpots win | 2 | None. Needs a counter display on the board |
| 13 | Severine Marrow | Tithemarket | Pact cards give a benefit now and a Debt power that hurts each round until you meet its repay condition | 2 | None. Optional "give the enemy a power" |
| 14 | Nim, the Unfinished | Potter's Deep | Learns keywords from enemies that die near it, kept for the whole adventure; three forms by lessons learned | 3 | None |
| 15 | Corwen and Ilka | Twinholt | Two champion cards in one deck; each levels only from the deeds of the other's kind, so you need both | 2 + 2 | None. Optional `ally_card` target to merge them |
| 16 | Orrin Sevenfold | Inkspire | Alternative win: mark 7 different sigils twice each (kill, block, spell, heal, champion, Nexus strike, ally death), then survive to Round End | 2 | None. Needs a sigil display |
| 17 | Hesper Vane | Gale Point | Build up Charge over several rounds, then spend all of it at once; a big enough release levels her, and levelled she releases by herself | 2 | None. Needs a counter display |
| 18 | Sola Brindlethorn | Graftholm | Graft: fuse one ally into another, which keeps both units' stats and keywords and frees a board slot | 2 | **Needs** a new `graft` op and `other_ally` targets |

Champions 17 and 18 answer Thomas's request (2026-12-04) to use ideas from his Dragon Ball concepts. As agreed for the earlier ones (Kaito, Varek, Gorm, Sorvane, Specimen V, Grask and Vel'Zhar in 0.12), they take only broad, generic playstyles (charging up a big release, two fighters fusing into one). They use no names, looks, outfits, attack names, transformation names, catchphrases or story from that franchise. Multi-stage power-ups, rivals who grow by fighting and absorbing others are already in the roster (Kaito, Varek, Specimen V, Gorm), so they are not repeated here.

## Engine patterns these designs rely on

These are tricks that work in the 0.30 engine today. I checked each one in the code.

1. **Per-round custom counters.** Custom counters never reset by themselves, but `add_counter X` with amount `{"sub": [0, {"counter": "X"}]}` sets X back to 0. Run it at Round Start and any custom counter becomes "this round" (Rosalind's Chord, Wynn's resets).
2. **Stance swap.** `transform self <other form>` at Round End, guarded by a `held` counter: the first ability transforms only if `held <= 0`, the second lowers `held` by 1 if it is above 0. Conditions are checked when each queued ability resolves, in order, so this works. `transform` keeps damage and stat changes (it applies the stat difference) but **replaces keywords** with the new card's, so keywords granted by spells are lost on a swap. Level-ups are different: they keep existing keywords and add the new ones.
3. **Battle-long trackers.** A champion can `gain_power` a token power (`token: true`, `unique: true`) when summoned. The power keeps listening to side-wide triggers after the champion dies (Wynn's Table, Orrin's Door, Severine's Debts).
4. **Adventure-long progress.** `add_counter ... scope adventure` writes to the run save. A champion's `level_up` only reads battle counters, so on summon the champion copies the adventure total into a battle counter: `add_counter lessons {sub: [ADVENTURE_TOTAL, counter(lessons)]}`.
5. **No self-kills.** Self-damage uses `min(N, nexus(own) - 1)`, as in pipeline 1.

---

## 11. Rosalind Vey, the Two-Key Bard

**Region:** Chorale Hollow, a valley of travelling musicians. **Key:** `rosalind`. **Unlock:** adventures_won 2.

**Lore:** Rosalind plays one song: in a major key for the living and in a minor key for the dead. She has played it at a thousand weddings and a thousand wakes, and she still has not decided which is the real version.

**Playstyle:** Rosalind changes stance every Round End. In **Anthem** she rewards playing units; in **Dirge** she rewards casting spells. Both stances add **Harmony**, and she levels into the matching levelled stance. Once levelled, playing a unit and a spell in the same round strikes a **Chord** for a bonus. **Hold the Note** keeps her in a stance for another round. The skill is planning two rounds at a time.

### Forms
| Form | Id | Cost, stats | Text |
|---|---|---|---|
| Anthem | `base:rosalind` | 3, 3/3 | When you play a unit, grant it +1\|+0 this round and add 1 Harmony. Round End: switch to Dirge unless Held. Level up: 6 Harmony. |
| Dirge | `base:rosalind_dirge` | 3, 2/4 | When you cast a spell, deal 1 to the weakest enemy and add 1 Harmony. Round End: switch to Anthem unless Held. Level up: 6 Harmony. |
| Crescendo (levelled Anthem) | `base:rosalind_2` | 3, 5/5 | When you play a unit, grant it +1\|+1. Chord: Rally. Round End: switch to Requiem unless Held. |
| Requiem (levelled Dirge) | `base:rosalind_dirge_2` | 3, 4/6 | When you cast a spell, deal 1 to all enemies (twice each round). Chord: Draw 1. Round End: switch to Crescendo unless Held. |

Only `base:rosalind` is collectible; the other three are `champion: true, token: true`.

```
SWAP(to) = round_end [counter(held) <= 0] -> transform self to
           round_end [counter(held) >= 1] -> add_counter held -1
base:rosalind          card_played [event_card_type unit] -> +1|+0 (round) event_unit ; add_counter harmony 1
                       SWAP(base:rosalind_dirge)
                       level_up {counter: harmony, at_least: 6, into: base:rosalind_2}
base:rosalind_dirge    spell_cast -> damage weakest_enemy 1 ; add_counter harmony 1
                       SWAP(base:rosalind)
                       level_up {counter: harmony, at_least: 6, into: base:rosalind_dirge_2}
CHORD(effects) =       round_start -> reset chord_u, chord_s, chord_done       (pattern 1)
                       card_played [event_card_type unit] -> add_counter chord_u 1
                       card_played [event_card_type spell] -> add_counter chord_s 1
                       card_played [chord_u >= 1, chord_s >= 1, chord_done <= 0] -> add_counter chord_done 1 ; effects
base:rosalind_2        ally_summoned [event_is_other] -> +1|+1 event_unit
                       CHORD(rally)
                       SWAP(base:rosalind_dirge_2)
base:rosalind_dirge_2  spell_cast -> damage all_enemies 1   (per_round 2)
                       CHORD(draw 1)
                       SWAP(base:rosalind_2)
```
The swap transform applies the stat difference (Anthem 3/3 to Dirge 2/4 is -1|+1), so damage and permanent buffs carry over. Granted keywords do not (pattern 2); the cards are written so that does not matter.

### Unique cards
| Card | Type | Cost | Stats | Text | Effects | Art |
|---|---|---|---|---|---|---|
| Hold the Note | Spell, Burst | 1 | | Rosalind keeps her stance at the next Round End. Draw 1. | add_counter held 1 ; draw 1 | mirror, 290 |
| Duet Busker | Unit | 2 | 2/2 | When summoned: If Rosalind is in Anthem or Crescendo, grant me +1\|+1. Otherwise create a Spark in hand. | on_summon [any: champion_on_board rosalind, rosalind_2] -> +1\|+1 self ; on_summon [not that] -> create base:spark | banner, 300 |
| Minor Fall | Spell, Fast, enemy | 2 | | Deal 2 to an enemy. Add 1 Harmony. | damage chosen 2 ; add_counter harmony 1 | moon, 240 |
| Major Lift | Spell, Burst, ally | 2 | | Grant an ally +2\|+2 this round. Add 1 Harmony. | +2\|+2 (round) chosen ; add_counter harmony 1 | sun, 50 |
| Key Change | Spell, Burst | 0 | | Rosalind switches stance now. **[new: `ally_card` target]** | transform ally_card{rosalind} into rosalind_dirge (and the other three pairings, each with its own condition) | spiral, 280 |

Key Change needs a target that picks "my unit whose card is X" (`ally_card {card}`); `ally_champions` would also transform a support champion. If that target is not added, replace Key Change with **Tempo Rubato** (Burst 1: "Add 2 Harmony. Draw 1.").

### Starter deck (27)
Rosalind 2, Hold the Note 3, Duet Busker 3, Minor Fall 3, Major Lift 3, Key Change 2, Recruit 2, Banner Squire 2, Skirmisher 2, Spark 2, Scribe 3.

### Constellation
| Star | Node | Effect |
|---|---|---|
| 1 | Overture I | Game Start: Add 1 Harmony. |
| 2 | 2 Stars | +2 max Nexus |
| 3 | Overture III (replaces 1) | Game Start: Add 2 Harmony. Round Start: If Rosalind is in Dirge or Requiem, gain 1 spell mana; if she is in Anthem or Crescendo, grant your weakest ally +1\|+0. |
| 4 | 4 Stars | Rosalind cards start with Spellward Charm (SpellShield) |
| 5 | 5 Stars | Add a Hold the Note to the starting deck |
| 6 | Grand Finale | Round End: If you played both a unit and a spell this round, grant all allies +1\|+1. (Own counters `gf_u`, `gf_s`, reset at Round Start.) |
| Bonus | as standard | Wonder: War Banner power |

### Signature relic
**Tuning Fork** (epic, Rosalind only): Game Start: Create a Hold the Note in hand. Round Start: Add 1 Harmony.

### Level rewards
5: add a Duet Busker. 9: Tuning Fork. 13: Champion's Crest (it is an item, so it survives every swap: items live on the derived card id, which `transform` keeps only if the target id carries the item; **check this in a test**; if not, move the Crest bonus into the four forms' stats). 20: your Major Lifts start with Insight Rune.

**Support cards:** Duet Busker, Major Lift.

### Art
- Base: "a wiry travelling bard woman in her thirties with a mane of auburn curls, a patched green-and-black coat, a battered lute slung across her back and a tin whistle in her hand, standing at a crossroads where a wedding party and a funeral procession pass each other"
- Ascended: "one half of the scene lit in warm gold and the other in cool violet, musical notes made of light streaming from her lute between the two crowds"
- Dirge forms use the same prompts with "playing slowly, eyes closed, cool violet light".

### AI and balance
- **AI:** The AI plays the current stance correctly (each form is an ordinary card). It will not plan the swap or value Hold the Note, which makes it weaker but never wrong. As an enemy, give it a midrange personality.
- **Balance:** The swap means every round is "unit round" or "spell round", so a starter deck with both types is required (it has 15 units and 12 spells). Requiem's 1 to all enemies twice a round can wipe tokens; watch it against swarm bosses.
- **Engine:** none (Key Change optional). Tests: swap at Round End, Held for one round, Chord once per round, level-up from either stance, Champion's Crest after a swap.

---

## 12. Wynn Ashgrave, the Bone-Caster

**Region:** Knucklebone Crossing, a gambling town on a caravan road. **Key:** `wynn`. **Unlock:** adventures_won 2.

**Lore:** Wynn reads the future in thrown knucklebones and has never been wrong about the odds. She has only ever been wrong about what she was willing to bet.

**Playstyle:** Push your luck. Units you play add a **random** 1 to 3 **Fortune**; your spells add **exact** amounts or reset it. At every Round End, the **Table** checks the total: exactly 21 is a **Jackpot** (5 damage to the enemy Nexus, draw 2, reset), over 21 is a **Bust** (you pay 3 from your Nexus, reset), anything under 21 carries over. Two Jackpots level Wynn; four Jackpots with levelled Wynn on the board win the game.

### Champion cards
| | Base `base:wynn` | Levelled `base:wynn_2` |
|---|---|---|
| Cost, stats | 2, 2/2 | 2, 4/4 |
| Text | When summoned: Open the Table. When you play a unit, add 1 to 3 Fortune at random. Level up: 2 Jackpots. | When you play a unit, add 1 to 3 Fortune at random. When you hit a Jackpot, also grant all allies +2\|+2. Round End: If you have hit 4 Jackpots, you win. |

```
base:wynn    on_summon -> gain_power base:power_the_table unique
             card_played [event_card_type unit] -> add_counter fortune {random: [1, 3]}
             level_up {counter: jackpots, at_least: 2, into: base:wynn_2}
base:wynn_2  card_played [event_card_type unit] -> add_counter fortune {random: [1, 3]}

base:power_the_table (token power, "The Table")
  round_end [fortune == 21] -> damage enemy_nexus 5 ; draw 2 ; add_counter jackpots 1 ;
                               +2|+2 all_allies, if champion_on_board base:wynn_2 ;
                               add_counter fortune -counter(fortune)
  round_end [fortune > 21]  -> damage own_nexus min(3, nexus(own)-1) ; add_counter fortune -counter(fortune)
  round_end [jackpots >= 4, champion_on_board base:wynn_2] -> win_game "the house pays out"
```
Abilities of one source resolve in order, so a Jackpot resets Fortune before the Bust check, and the win check sees the Jackpot just scored. Wynn's play trigger counts herself when she is played (she is on the board when `card_played` resolves), which is fine.

### Unique cards
| Card | Type | Cost | Stats | Text | Effects | Art |
|---|---|---|---|---|---|---|
| Loaded Bone | Spell, Burst | 0 | | Add 1 Fortune. | add_counter fortune 1 | skull, 40 |
| Double or Nothing | Spell, Burst | 2 | | Double your Fortune. | add_counter fortune counter(fortune) | spiral, 45 |
| Fold | Spell, Burst | 1 | | Set your Fortune to 0. Draw 1. | add_counter fortune -counter(fortune) ; draw 1 | skull, 30 |
| Bonecaster Apprentice | Unit | 2 | 2/1 | When summoned: Add 1 to 6 Fortune at random. | on_summon -> add_counter fortune {random: [1, 6]} | eye, 35 |
| High Roller | Unit | 4 | 4/4 | When summoned: If your Fortune is 17 or more, grant me +3\|+0 and Overwhelm. | on_summon [fortune >= 17] -> +3\|+0 self ; grant_keyword self overwhelm | crown, 45 |

### Starter deck (27)
Wynn 2, Loaded Bone 3, Double or Nothing 2, Fold 2, Bonecaster Apprentice 3, High Roller 2, Recruit 3, Duelist 2, Skirmisher 2, Moth 2, Bolt 2, Scribe 2.

### Constellation
| Star | Node | Effect |
|---|---|---|
| 1 | Lucky Start I | Game Start: Add 5 Fortune. |
| 2 | 2 Stars | +2 max Nexus |
| 3 | Lucky Start III (replaces 1) | Game Start: Add 5 Fortune and create a Loaded Bone in hand. |
| 4 | 4 Stars | Wynn cards start with Swift Greaves (Quick Attack) |
| 5 | 5 Stars | Add a Double or Nothing to the starting deck |
| 6 | Close Enough | Round End: If your Fortune is 19 or 20, deal 3 to the enemy Nexus and set Fortune to 0. |
| Bonus | as standard | Wonder: Quick Study power |

### Signature relic
**Lucky Knucklebone** (epic, Wynn only): Round End: If your Fortune is exactly 20, add 1. (Give it a `round_end` that runs before the Table: put the check in Round **Start** instead if ordering between powers is not guaranteed: "Round Start: if your Fortune is 20, add 1.")

### Level rewards
5: add a Bonecaster Apprentice. 9: Lucky Knucklebone. 13: Champion's Crest. 20: your Folds start with Thrift Rune (cost 0).

**Support cards:** Bonecaster Apprentice, Loaded Bone. (As a support, Wynn opens her own Table; that is fine.)

### Art
- Base: "a sharp-featured woman fortune-teller in her fifties with silver-streaked black hair in a long braid, a scarf of coins over a dusty travelling coat, tossing a handful of carved knucklebones onto a caravan tabletop by lantern light"
- Ascended: "the knucklebones frozen mid-air and glowing gold, a pile of coins and gemstones spilling across the table, her grin wide"

### AI and balance
- **AI:** No AI level understands the Round End check, so add one rule: before passing to end a round, if Fortune + 1 = 21 play Loaded Bone; if doubling lands on 21 play Double or Nothing; if Fortune > 21 play Fold. Hidden information is safe: Fortune is a public counter.
- **Balance:** The randomness uses the engine `rng`, so seeds reproduce results. Expect a Jackpot every 3 to 4 rounds with good play, so the alternative win lands around round 10 to 14 and needs levelled Wynn alive. Bust costs 3 Nexus. If sims show too many Jackpots, make units add 1 to 4.
- **UI (needed):** Fortune must be visible on the board. Today custom counters only appear in the debug state text. See [Engine and UI work](#engine-and-ui-work-for-pipeline-2).

---

## 13. Severine Marrow, the Oath-Broker

**Region:** Tithemarket, a night market where some stalls sell to things that are not people. **Key:** `severine`. **Unlock:** adventures_won 3.

**Lore:** Severine brokers bargains between people and things that should not be bargained with. She always reads the small print aloud. Somehow nobody ever listens.

**Playstyle:** Borrow power, then pay it back. Each **Pact** gives a strong effect now and saddles you with a **Debt**: a power that hurts you every round until you meet its **repay** condition, which removes it and adds an **Oath Kept**. Severine grows with the Debts you owe and levels by keeping three Oaths. You choose which Debts you can afford and steer the game to repay them.

### Debts (token powers)
Each Debt is `unique` (you cannot owe the same one twice). A Pact whose Debt you already owe charges the drawback once, immediately, instead.

| Debt | Drawback | Repay when | On repay |
|---|---|---|---|
| Debt of Blood `base:debt_blood` | Round Start: Pay 2 from your Nexus. | An ally kills a unit (`ally_kills`) | lose_power ; add_counter oaths_kept 1 ; add_counter owes_blood -1 ; heal own_nexus 3, if levelled Severine is on the board |
| Debt of Hunger `base:debt_hunger` | Round Start: Discard your cheapest card. | You play your 3rd card in a round (`card_played [cards_played_round >= 3]`) | same pattern with `owes_hunger` |
| Debt of Stone `base:debt_stone` | Round End: Deal 1 to all your allies. | An ally blocks (`ally_blocks`) | same pattern with `owes_stone` |

Each Debt's repay ability has `restriction: {per_game: 1}` as a backstop, and `lose_power` with no id removes the power whose ability is running.

### Champion cards
| | Base `base:severine` | Levelled `base:severine_2` |
|---|---|---|
| Cost, stats | 3, 2/4 | 3, 4/6 |
| Text | Round Start: Grant me +2\|+0 this round for each Debt you owe. Level up: 3 Oaths kept. | Round Start: Grant me +2\|+1 this round for each Debt you owe. If you owe no Debts, create a random Pact in hand that costs 0. When you repay a Debt, heal your Nexus 3. |

```
OWED = {add: [counter(owes_blood), counter(owes_hunger), counter(owes_stone)]}
base:severine    round_start -> +{mul: [2, OWED]}|+0 (round) self
                 level_up {counter: oaths_kept, at_least: 3, into: base:severine_2}
base:severine_2  round_start -> +{mul: [2, OWED]}|+OWED (round) self
                 round_start [OWED == 0] -> choose_random [[create pact_of_blades], [create pact_of_plenty], [create pact_of_stone]] ;
                                             reduce_cost newest_hand_card 3
```
(The "heal 3 on repay" lives in the Debt powers, guarded by `any: champion_on_board severine_2`.)

### Unique cards
| Card | Type | Cost | Stats | Text | Effects | Art |
|---|---|---|---|---|---|---|
| Pact of Blades | Spell, Burst, ally | 1 | | Grant an ally +3\|+2. Take the Debt of Blood. | +3\|+2 chosen ; TAKE(blood) | blade, 0 |
| Pact of Plenty | Spell, Burst | 2 | | Draw 3. Take the Debt of Hunger. | draw 3 ; TAKE(hunger) | crown, 40 |
| Pact of Stone | Spell, Burst | 2 | | Grant all allies +0\|+3. Take the Debt of Stone. | +0\|+3 all_allies ; TAKE(stone) | anvil, 20 |
| Tithemarket Bailiff | Unit | 3 | 3/3 | When summoned: If you owe a Debt, grant me +2\|+2. | on_summon [OWED >= 1] -> +2\|+2 self | eye, 10 |
| Settle Accounts | Spell, Burst | 2 | | Repay all your Debts. Draw 1. | for each Debt you owe: lose_power that id ; add_counter oaths_kept 1 ; set owes_x to 0 (one conditional block per Debt) ; draw 1 | crown, 50 |

```
TAKE(x) = add_counter debts_taken 1 ;
          gain_power base:debt_x unique, if counter(owes_x) <= 0 ;
          <the Debt's drawback, once>, if counter(owes_x) >= 1 ;
          add_counter owes_x 1, if counter(owes_x) <= 0
```
(Conditions are per effect and read the counter when each effect runs, so order the "already owed" drawback before the `owes_x` raise.)

### Starter deck (27)
Severine 2, Pact of Blades 3, Pact of Plenty 2, Pact of Stone 2, Tithemarket Bailiff 3, Settle Accounts 2, Duelist 3, Ash Guard 2, Skirmisher 2, Shieldbearer 2, Greyhollow Sentinel 2, Bolt 2.

### Constellation
| Star | Node | Effect |
|---|---|---|
| 1 | Fine Print I | Game Start: Create a Pact of Blades in hand. |
| 2 | 2 Stars | +2 max Nexus |
| 3 | Fine Print III (replaces 1) | Game Start: Create a random Pact in hand. Round Start: If you owe 2 or more Debts, gain 1 spell mana. |
| 4 | 4 Stars | Severine cards start with Duelist's Ribbon (Challenger, so she can pick kills to repay Blood) |
| 5 | 5 Stars | Add a Settle Accounts to the starting deck |
| 6 | Compound Interest | Round End: Deal 2 to the enemy Nexus for each Debt you owe. |
| Bonus | as standard | Wonder: Mana Well power |

**Optional 6-star with engine work, "Transfer of Debt":** "When you repay a Debt, the enemy takes it." This needs `gain_power` to accept `side: "enemy"` (a few lines in effects.gd, plus the schema and vocabulary). The Debt's drawback would then hit its new owner and its repay condition would apply to their actions.

### Signature relic
**Wax-Sealed Contract** (epic, Severine only): Game Start: Take the Debt of Blood. Grant the champions in your hand +2\|+2. (`buff_hand hand_champions 2 2`)

### Level rewards
5: add a Tithemarket Bailiff. 9: Wax-Sealed Contract. 13: Champion's Crest. 20: your Pacts of Plenty start with Thrift Rune (cost 1).

**Support cards:** Tithemarket Bailiff, Pact of Blades.

### Art
- Base: "an elegant woman broker in her forties with ink-black hair in a severe bun, a high-collared crimson coat with brass buttons, a long scroll of contract unrolling from her gloved hand, standing at a candle-lit market stall where shadowy hands reach out of the dark to sign"
- Ascended: "every signature on the scroll burning gold, the shadowy hands bowing back into the dark, wax seals floating around her like coins"
- Relic and Debt icons: a cracked wax seal (Blood: red, Hunger: amber, Stone: grey).

### AI and balance
- **AI:** The AI sees a Pact as pure upside because the Debt hurts later. Add a scoring rule: a Pact costs roughly (drawback per round × 3) unless the AI can repay this round. Also teach it to cast Settle Accounts when it owes 2 or more.
- **Balance:** Pact of Plenty (draw 3 for 2 mana) is the riskiest card; Debt of Hunger takes one card back each round until you play 3 cards in a round. Debts are unique, so the worst case is 3 drawbacks a round. Compound Interest turns owing into damage; watch it with the Contract relic.
- **UI (needed):** show active powers (Debts) on the board during a battle, with their text. Check whether the battle screen already lists powers; if not, it is part of the UI item below.

---

## 14. Nim, the Unfinished

**Region:** Potter's Deep, a valley of kilns. **Key:** `nim`. **Unlock:** adventures_won 1.

**Lore:** Nim is a clay figure its maker never finished. It has no face of its own, so it borrows from everything it sees. Each time it comes home from a fight, it has learned something new.

**Playstyle:** A champion that grows over a whole adventure rather than one battle. When an enemy with a keyword dies while Nim is on the board, Nim **learns** that keyword for the rest of the adventure. Every later time Nim is summoned, it has every keyword it has learned. It levels at 3 and 6 lessons, so late in a run it can enter the board already levelled. The deck is built around removal to choose which enemies die near Nim.

**Learnable keywords (10):** Barrier, Elusive, Overwhelm, Quick Attack, Lifesteal, Tough, Regeneration, SpellShield, Fearsome, Challenger. (Not Double Attack, Titanic or Deathless, on purpose.)

### Forms
| Form | Id | Cost, stats | Text |
|---|---|---|---|
| Nim | `base:nim` | 2, 1/3 | When an enemy with a keyword I don't know dies, I learn it for this adventure. When summoned: I have every keyword I've learned. Level up: 3 lessons. |
| Nim, Half-Formed | `base:nim_2` | 2, 3/4 | Learns and keeps keywords as before. When summoned: Grant me +1\|+1 for each lesson beyond 3. Level up: 6 lessons. |
| Nim, Finished Thought | `base:nim_3` | 2, 5/6 | Learns and keeps keywords. Round Start: Pick one of my learned keywords at random; your other allies have it this round. |

```
For each learnable keyword K (10 copies of each pair, on all three forms):
  enemy_dies [event_unit_has_keyword K, counter(learned_K, adventure) <= 0]
      -> add_counter learned_K 1 scope adventure ; add_counter lessons 1
  on_summon [counter(learned_K, adventure) >= 1] -> grant_keyword self K
LEARNED = {add: [counter(learned_barrier, adventure), ... all 10]}
on_summon -> add_counter lessons {sub: [LEARNED, counter(lessons)]}     (pattern 4: sync the battle counter)
base:nim     level_up {counter: lessons, at_least: 3, into: base:nim_2}
base:nim_2   on_summon -> +{max: [0, {sub: [LEARNED, 3]}]}|+same self
             level_up {counter: lessons, at_least: 6, into: base:nim_3}
base:nim_3   round_start -> choose_random [[grant_keyword other_allies K duration round, if learned_K] for each K]
```
`enemy_dies` gives `event_keywords`, a snapshot of the dead unit's keywords, so the keyword condition works after the unit is gone. Level-ups keep a unit's current keywords and add the new form's (combat.gd), so learned keywords survive leveling with no extra work. The ability list is long (about 22 abilities per form); generate it in the batch script with a loop rather than by hand.

Nim, Finished Thought's random pick can land on a keyword not yet learned, which does nothing that round. Accept it, or (engine work) add a `choose_random` option filter.

### Unique cards
| Card | Type | Cost | Stats | Text | Effects | Art |
|---|---|---|---|---|---|---|
| Kiln Lesson | Spell, Slow, enemy | 3 | | Kill an enemy with 3 or less Power. | kill chosen, if {stat: power, of: chosen} <= 3 | flame, 25 |
| Clay Apprentice | Unit | 1 | 1/1 | When summoned: Grant me Barrier, Elusive or Quick Attack at random. | on_summon -> choose_random [[grant barrier], [grant elusive], [grant quick_attack]] | helix, 30 |
| Unfired Golem | Unit | 4 | 2/5 | When summoned: Grant me every keyword Nim has learned this adventure. | 10 conditional grant_keyword self | anvil, 25 |
| Mirror Glaze | Spell, Burst, ally | 2 | | Grant an ally +1\|+1 and Tough, Lifesteal or Overwhelm at random this round. | +1\|+1 (round) chosen ; choose_random of 3 grant_keyword chosen (round) | mirror, 35 |
| Sculptor's Patience | Spell, Slow | 2 | | Grant your champions +1\|+1 for each keyword Nim has learned this adventure (at most +5\|+5). | +{min: [5, LEARNED]}\|+same ally_champions | helix, 20 |

### Starter deck (27)
Nim 2, Kiln Lesson 3, Clay Apprentice 3, Unfired Golem 2, Mirror Glaze 3, Sculptor's Patience 2, Spark 3, Bolt 2, Duelist 2, Shieldbearer 2, Scribe 3.

### Constellation
| Star | Node | Effect |
|---|---|---|
| 1 | First Lesson I | Game Start: If Nim has learned nothing this adventure, it learns Tough. |
| 2 | 2 Stars | +2 max Nexus |
| 3 | First Lesson III (replaces 1) | Game Start: Nim knows Tough and Quick Attack (learns each one it doesn't know yet). |
| 4 | 4 Stars | Nim cards start with Padded Vest (+0\|+2) |
| 5 | 5 Stars | Add an Unfired Golem to the starting deck |
| 6 | Graduate | Round Start: If Nim has learned 6 or more keywords this adventure, grant all allies +1\|+1. |
| Bonus | as standard | Wonder: Quick Study power |

### Signature relic
**Maker's Thumbprint** (epic, Nim only): Game Start: Nim learns a random keyword from the ten (it may already know it). Over a run this teaches it several keywords for free.

### Level rewards
5: add a Clay Apprentice. 9: Maker's Thumbprint. 13: Champion's Crest. 20: your Kiln Lessons start with Insight Rune (also draw 1).

**Support cards:** Clay Apprentice, Kiln Lesson. (As a support champion, Nim learns into the same adventure counters, so it still grows across the run.)

### Art
- Base: "a small faceless figure of unfired grey clay with fingerprints all over it, tool marks on its smooth blank face, standing on a potter's wheel in a warm workshop full of kilns and half-made pots"
- Ascended: "the clay now glazed and kiln-fired in patches of many colours, each patch glowing with a different symbol, a faint face beginning to form"

### AI and balance
- **AI:** The AI never needs to plan learning; it simply plays the cards. As an enemy, Nim would learn into the enemy's adventure counters only if enemies had adventures, so use Nim as a player champion; for a boss version give it fixed keywords.
- **Balance:** Weak in the first battles of a run and strong at the end, which is the intended shape. Ten keywords on a 5/6 for 2 mana is the extreme case; Graduate and Unfired Golem amplify it. If late-run Nim dominates in adventure sims, cut the list to 8 keywords or raise its cost to 3.
- **Sandbox:** add a way to set adventure counters (or a "learn all" button) so the late-run form can be tested.
- **Engine:** none. Optional: `on_kill` carrying the victim's keywords, if you want Nim to learn only from its own kills.

---

## 15. Corwen and Ilka Brightwater, the Split Crown

**Region:** Twinholt, a border fort with two gates. **Key:** `twins` (champion entry), cards `corwen` and `ilka`. **Unlock:** adventures_won 3.

**Lore:** The crown of Twinholt could only go to one of the twins, so their mother broke it in half. Corwen wears the half that guards the gate. Ilka wears the half that rides out from it. Neither has ever needed the whole thing.

**Playstyle:** Two champions in one deck. Each levels only from the deeds the **other** inspires: **Ilka** levels from your allies' blocks, which only count while **Corwen** is on the board; **Corwen** levels from your allies' Nexus strikes, which only count while **Ilka** is on the board. You need both alive at the same time, defending one round and attacking the next.

### Champion cards
| | Corwen `base:corwen` | Corwen levelled `base:corwen_2` | Ilka `base:ilka` | Ilka levelled `base:ilka_2` |
|---|---|---|---|---|
| Cost, stats | 4, 2/6, Tough | 4, 4/8, Tough | 3, 3/2, Quick Attack | 3, 5/3, Quick Attack, Elusive |
| Text | When an ally blocks, grant it +0\|+2 this round and add 1 Guard. Level up: 4 Hunt. | When an ally blocks, grant it +1\|+2 this round and add 1 Guard. When Ilka is summoned, give her Barrier this round. | When an ally strikes the enemy Nexus, add 1 Hunt. Level up: 4 Guard. | When an ally strikes the enemy Nexus, add 1 Hunt and deal 1 more to it. When I strike the enemy Nexus, grant your champions +1\|+1. |

```
base:corwen    ally_blocks -> +0|+2 (round) event_unit ; add_counter guard 1
               level_up {counter: hunt, at_least: 4, into: base:corwen_2}
base:corwen_2  ally_blocks -> +1|+2 (round) event_unit ; add_counter guard 1
               ally_summoned [any: event_card_is ilka, event_card_is ilka_2] -> grant_keyword event_unit barrier (round)
base:ilka      ally_strikes_nexus -> add_counter hunt 1
               level_up {counter: guard, at_least: 4, into: base:ilka_2}
base:ilka_2    ally_strikes_nexus -> add_counter hunt 1 ; damage enemy_nexus 1
               on_nexus_strike -> +1|+1 ally_champions
```
The champion entry points `card` at Corwen; the starter deck holds both. Both are `champion: true`, so the default champion draw and level progress work for each.

**Together (no engine work):** both levelled cards carry `round_start [champion_on_board corwen_2, champion_on_board ilka_2] -> +2|+2 (round) ally_champions`.
**Rejoined (optional engine work):** with an `ally_card {card}` target, the 6-star power could instead obliterate Ilka and transform Corwen into **The Crown Rejoined** (9/9 Tough, Quick Attack, Elusive, both texts). Same new target as Rosalind's Key Change.

### Unique cards
| Card | Type | Cost | Stats | Text | Effects | Art |
|---|---|---|---|---|---|---|
| Call of the Twins | Spell, Slow | 3 | | Draw Corwen and Ilka from your deck. | draw {card: corwen} ; draw {card: ilka} | crown, 210 |
| Half-Crown Vow | Spell, Burst, ally | 2 | | Grant an ally +1\|+3 this round. If both twins are on the board, draw 1. | +1\|+3 (round) chosen ; draw 1, if both on board | crown, 200 |
| Twin Arrows | Spell, Fast, enemy | 2 | | Deal 2 to an enemy. If Ilka is on the board, deal 3 instead. | conditional damage 2 / 3 | blade, 215 |
| Twinholt Shieldmaiden | Unit | 2 | 1/4 Tough | | | banner, 205 |
| Hunt-Sworn Ranger | Unit | 3 | 3/2 Elusive | | | claw, 220 |

### Starter deck (28)
Corwen 2, Ilka 2, Call of the Twins 2, Half-Crown Vow 3, Twin Arrows 3, Twinholt Shieldmaiden 3, Hunt-Sworn Ranger 3, Shieldbearer 2, Moth 2, Reef Runner 2, Greyhollow Sentinel 2, Ward 2.

### Constellation
| Star | Node | Effect |
|---|---|---|
| 1 | Bond I | Game Start: Draw Ilka from your deck. |
| 2 | 2 Stars | +2 max Nexus |
| 3 | Bond III (replaces 1) | Game Start: Draw Corwen and Ilka from your deck. |
| 4 | 4 Stars | Corwen cards start with Padded Vest and Ilka cards with Gale Boots (node `items` lists both) |
| 5 | 5 Stars | Add a Half-Crown Vow to the starting deck |
| 6 | One Crown | Round Start: If both twins are on the board, grant them +2\|+2. (Rejoin version with engine work, above.) |
| Bonus | as standard | Wonder: War Banner power |

### Signature relic
**Broken Circlet** (epic, the twins only): Game Start: Add 1 Guard and 1 Hunt.

### Level rewards
5: add a Twinholt Shieldmaiden. 9: Broken Circlet. 13: Champion's Crest on both twins (two `items` entries). 20: your Twin Arrows start with Spark Rune.

**Support cards:** Ilka, Twinholt Shieldmaiden. As a support champion, Corwen brings Ilka with him. **Check** that `support_cards` may list a champion card (adventure_run.gd `support_cards`); if not, list Half-Crown Vow instead.

### Art
- Corwen base: "a broad-shouldered young man with close-cut fair hair, heavy blue-steel armour and a tall kite shield, wearing one jagged half of a silver crown, standing in a fortress gateway"
- Corwen ascended: "the half crown glowing, a wall of blue light rising from his shield across the gate"
- Ilka base: "a lean young woman archer with long fair hair in a single braid, light leather armour and a recurve bow, wearing the other jagged half of the same silver crown, riding out of a fortress gate at dawn"
- Ilka ascended: "arrows of silver light trailing behind her horse, the half crown blazing"

### AI and balance
- **AI:** Ordinary cards for the AI. It will not plan "keep both alive", which is fine.
- **Balance:** Two champion cards in one slot is strong, so each twin is modest alone. Corwen levels slowly (needs Ilka attacking); Ilka levels faster (Corwen blocking). Watch Ilka levelled with Elusive and the extra Nexus damage per strike.
- **Engine:** none (Rejoined optional). Tests: Guard and Hunt only count while the right twin is on the board; both level paths; Barrier on Ilka when summoned with levelled Corwen.

---

## 16. Orrin Sevenfold, the Sigil-Scribe

**Region:** Inkspire, a tower of scribes. **Key:** `orrin`. **Unlock:** adventures_won 4.

**Lore:** Orrin is copying a door into the world, one sigil at a time. Each sigil can only be set by a different kind of deed. Nobody knows what is on the other side. Orrin says that is the point of doors.

**Playstyle:** An alternative win that asks for a varied game. When Orrin is summoned he begins **the Door**, a token power that watches for seven kinds of deed. Each deed marks its sigil, up to 2 marks per sigil (14 in all). At 7 marks Orrin levels. If all 14 marks are set and levelled Orrin is on the board at Round End, you win. The enemy can stop it by killing Orrin, so the deck must both do everything and protect him.

**The seven sigils:**
| Sigil | Marked when | Trigger |
|---|---|---|
| Blood | an ally kills a unit | `ally_kills` |
| Ward | an ally blocks | `ally_blocks` |
| Ember | you cast a spell | `spell_cast` |
| Tide | you heal something | `you_heal` |
| Crown | you play a champion | `card_played [event_unit_is_champion]` |
| Star | an ally strikes the enemy Nexus | `ally_strikes_nexus` |
| Ash | an ally dies | `ally_dies` |

### Champion cards
| | Base `base:orrin` | Levelled `base:orrin_2` |
|---|---|---|
| Cost, stats | 4, 3/5 | 4, 5/7 |
| Text | When summoned: Begin the Door. Level up: 7 marks. | Round Start: If 12 or more marks are set, grant me Barrier this round. Round End: If all 14 marks are set, you win. |

```
base:orrin    on_summon -> gain_power base:power_the_door unique
              level_up {counter: marks, at_least: 7, into: base:orrin_2}
base:orrin_2  round_start [marks >= 12] -> grant_keyword self barrier (round)
              round_end [marks >= 14] -> win_game "the door opens"

base:power_the_door (token power, "The Unfinished Door"), one ability per sigil S:
  <trigger of S> [counter(sigil_S) <= 1] -> add_counter sigil_S 1 ; add_counter marks 1
```
Marks are capped per sigil, so `marks >= 14` means every sigil is fully set. Playing Orrin marks Crown once (he is a champion), so a second champion card or a support champion sets the second Crown mark.

### Unique cards
| Card | Type | Cost | Stats | Text | Effects | Art |
|---|---|---|---|---|---|---|
| Wet Ink | Spell, Burst | 0 | | Mark a random sigil that isn't fully set. | choose_random over 7 options, each: add sigil_S 1 and marks 1, if sigil_S <= 1 | spiral, 210 |
| Inkblade Duelist | Unit | 2 | 3/2 Challenger | | (sets Blood) | blade, 220 |
| Salve Seal | Spell, Burst, ally | 2 | | Heal an ally 2 and your Nexus 2. | heal chosen 2 ; heal own_nexus 2 (sets Tide, possibly twice) | lantern, 180 |
| Ash Seal | Spell, Burst, ally | 1 | | Kill an ally. Create a Wet Ink in hand. | kill chosen ; create base:wet_ink (sets Ash and Ember) | skull, 210 |
| Doorframe Golem | Unit | 5 | 4/6 Tough | When summoned: If 10 or more marks are set, grant me +3\|+3 and Barrier. | on_summon [marks >= 10] -> +3\|+3 self ; grant_keyword self barrier | anvil, 215 |

Wet Ink's random pick can land on a full sigil (nothing happens). Accept that, or filter options (engine work, same as Nim).

### Starter deck (28)
Orrin 2, Wet Ink 3, Inkblade Duelist 3, Salve Seal 3, Ash Seal 2, Doorframe Golem 2, Shieldbearer 3, Bone Wisp 2, Bolt 2, Scribe 2, Reef Runner 2, Spark 2.

### Constellation
| Star | Node | Effect |
|---|---|---|
| 1 | First Strokes I | Game Start: Begin the Door. (Sigils count from round 1, before Orrin is played.) |
| 2 | 2 Stars | +2 max Nexus |
| 3 | First Strokes III (replaces 1) | Game Start: Begin the Door and mark a random sigil. |
| 4 | 4 Stars | Orrin cards start with Spellward Charm (SpellShield) |
| 5 | 5 Stars | Add a Wet Ink to the starting deck |
| 6 | The Door Opens | Round Start: If 12 or more marks are set, grant your champions Barrier this round. |
| Bonus | as standard | Wonder: Quick Study power |

### Signature relic
**Gilded Stylus** (epic, Orrin only): Game Start: Create a Wet Ink in hand. When you mark your 7th mark, draw 2 (`compare marks == 7` on each sigil ability; put it in the Door power as an eighth ability on the same triggers, or simpler: Round Start: if marks >= 7, draw 1, once per game).

### Level rewards
5: add a Salve Seal. 9: Gilded Stylus. 13: Champion's Crest. 20: your Wet Inks start with Insight Rune (also draw 1).

**Support cards:** Inkblade Duelist, Wet Ink. As a support champion, Orrin still opens the Door and can win.

### Art
- Base: "an elderly scribe man with a bald head, a long grey moustache and ink-stained fingers, wearing layered dark blue robes covered in written symbols, painting a tall glowing door outline onto the stone wall of a candle-lit tower room"
- Ascended: "the painted door half open and pouring white light into the room, seven great sigils glowing around its frame"

### AI and balance
- **AI:** As the player's opponent, Orrin makes a good boss objective ("kill Orrin before the Door is finished"); the AI already attacks champions. As the player AI, add a value per mark that rises near 14 and a rule to protect Orrin (Barrier, blocks) once 12 marks are set.
- **Balance:** Most sigils get marked naturally; the hard ones are a second Crown and two heals (Tide). Expect the win around round 9 to 12 if Orrin survives. If sims show it too fast, raise to 3 marks per sigil (21), or make the Door start only when Orrin is played (drop First Strokes I's early start).
- **UI (needed):** a small seven-sigil tracker on the board while the Door power is active.

---

## 17. Hesper Vane, the Lamplighter of Gale Point

**Region:** Gale Point, a storm-beaten headland. **Key:** `hesper`. **Unlock:** adventures_won 2.

**Lore:** The lighthouse at Gale Point burns on caught lightning, not oil. In every storm Hesper climbs the tower with a copper rod and fills the great lamp, bolt by bolt. Ships see the light from a hundred miles away. Hesper is the only one who knows how much is still stored up there.

**Playstyle:** Patience, then one huge turn. **Charge** builds every round and with every spell. **Open the Lamp** spends all of it at once on one enemy and the enemy Nexus. The longer you wait, the bigger the release, but the board must survive meanwhile. A release of 6 or more is a **Great Release** and levels Hesper. Once levelled she releases by herself when the lamp is full.

### Champion cards
| | Base `base:hesper` | Levelled `base:hesper_2` |
|---|---|---|
| Cost, stats | 3, 2/4 | 3, 4/6 |
| Text | Round Start: Add 1 Charge. When you cast a spell, add 1 Charge. Level up: 1 Great Release (spend 6 or more Charge at once). | Round Start: Add 2 Charge. When you cast a spell, add 1 Charge. Round End: If you have 10 or more Charge, spend it all: deal that much to the strongest enemy and half (up to 5) to the enemy Nexus. At 15 or more, hit all enemies instead. |

```
RESET = add_counter charge {sub: [0, counter(charge)]}
base:hesper    round_start -> add_counter charge 1
               spell_cast -> add_counter charge 1
               level_up {counter: great_releases, at_least: 1, into: base:hesper_2}
base:hesper_2  round_start -> add_counter charge 2
               spell_cast -> add_counter charge 1
               round_end [charge >= 15] -> damage all_enemies counter(charge) ; damage enemy_nexus {min: [5, {div: [counter(charge), 2]}]} ; RESET
               round_end [charge >= 10] -> damage strongest_enemy counter(charge) ; damage enemy_nexus {min: [5, {div: [counter(charge), 2]}]} ; RESET
```
The first Round End ability resets Charge, so the second one never also fires. Casting Open the Lamp itself adds 1 Charge through `spell_cast`, but that trigger resolves after the spell's own effects, so it lands on the freshly emptied lamp (a 1-Charge head start, intended).

### Unique cards
| Card | Type | Cost | Stats | Text | Effects | Art |
|---|---|---|---|---|---|---|
| Open the Lamp | Spell, Slow, enemy | 2 | | Spend all your Charge: deal that much to an enemy and half (up to 5) to the enemy Nexus. If you spent 6 or more, that's a Great Release. | add_counter great_releases 1, if charge >= 6 ; damage chosen counter(charge) ; damage enemy_nexus {min: [5, half]} ; RESET | sun, 55 |
| Catch the Bolt | Spell, Burst | 1 | | Add 2 Charge. | add_counter charge 2 | sun, 60 |
| Storm Kite | Unit | 2 | 1/3 | Round Start: Add 1 Charge. | round_start -> add_counter charge 1 | wave, 205 |
| Copper Rod | Equipment | 1 | +1/+0 | When equipped: Add 2 Charge. | on_equip -> add_counter charge 2 | anvil, 30 |
| Lamp Warden | Unit | 4 | 3/5 | When summoned: If you have 5 or more Charge, grant me +2\|+0 and Barrier. | on_summon [charge >= 5] -> +2\|+0 self ; grant_keyword self barrier | lantern, 50 |

### Starter deck (26)
Hesper 2, Open the Lamp 3, Catch the Bolt 3, Storm Kite 3, Copper Rod 2, Lamp Warden 2, Shieldbearer 3, Troll 2, Study 2, Chill 2, Ward 2.

### Constellation
| Star | Node | Effect |
|---|---|---|
| 1 | Stored Storm I | Game Start: Add 2 Charge. |
| 2 | 2 Stars | +2 max Nexus |
| 3 | Stored Storm III (replaces 1) | Game Start: Add 3 Charge and create an Open the Lamp in hand. |
| 4 | 4 Stars | Hesper cards start with Padded Vest (+0\|+2) |
| 5 | 5 Stars | Add a Catch the Bolt to the starting deck |
| 6 | Crackling Air | Round Start: If you have 8 or more Charge, deal 1 to all enemies. |
| Bonus | as standard | Wonder: Mana Well power |

### Signature relic
**Glass Lamp-Heart** (epic, Hesper only): Game Start: Add 3 Charge. Round Start: If you have 6 or more Charge, grant your strongest ally +0\|+2 this round.

### Level rewards
5: add a Storm Kite. 9: Glass Lamp-Heart. 13: Champion's Crest. 20: your Open the Lamp cards start with Thrift Rune (cost 1).

**Support cards:** Storm Kite, Catch the Bolt.

### Art
- Base: "a weathered middle-aged woman lighthouse keeper in a heavy oilcloth coat and thick gloves, salt-crusted grey hair tied back, holding a long copper rod up toward a storm cloud from the gallery of a stone lighthouse while rain lashes the sea below"
- Ascended: "the great lighthouse lamp blazing with captured white-blue lightning, a single bolt arcing from the lamp out over the dark sea, Hesper silhouetted against it"

### AI and balance
- **AI:** Waiting is the hard part for any AI. Rule: cast Open the Lamp when Charge is at least the strongest enemy's Health, or when Charge is 6 or more and Hesper is not levelled. Levelled Hesper needs no rule (her release is automatic).
- **Balance:** Unit damage is uncapped on purpose (that is the fantasy) but Nexus damage is capped at 5 per release. Around round 6 a release is about 8. The 15-Charge "all enemies" release is the board wipe to watch, and Crackling Air keeps chip damage going meanwhile.
- **UI (needed):** Charge must be visible (same counter display as Wynn).
- **Engine:** none.

---

## 18. Sola Brindlethorn, the Graftwarden

**Region:** Graftholm, an orchard fortress whose walls are living trees. **Key:** `sola`. **Unlock:** adventures_won 3.

**Lore:** Sola is the orchard-knight of Graftholm. She grafts living things the way her grandmother grafted apple trees: cut clean, bind tight, and wait. Her proudest tree bears six kinds of fruit. Her proudest soldier used to be two.

**Playstyle:** Fusion. **Graft** removes one ally and adds its Power, Health and keywords to another ally permanently. Two small units become one big unit with both sets of keywords, and a board slot is freed for more. Sola levels after 3 Grafts. Levelled, she grafts every round on her own, so your best unit keeps collecting keywords.

### New engine pieces (required)
This is the one design in either pipeline that needs engine work before it can be built:
- **Op `graft {target, into}`**: `target` is the donor (obliterated: no Last Breath, no death triggers); `into` is a target spec for the receiver (default `strongest_other_ally`). The receiver gains the donor's current Power and Health as a permanent buff and each of its keywords permanently (not equipment keywords). If there is no valid receiver, nothing happens. Adds 1 to a built-in counter `grafts` and broadcasts `ally_grafted` (event_unit = the receiver). Add to effects.gd, the schema, vocabulary.gd and EFFECT_ENGINE.md, with tests.
- **Targets `weakest_other_ally` and `strongest_other_ally`**: the same as `weakest_ally`/`strongest_ally` without the source unit (also the optional target in pipeline 1's Anselm). For a spell there is no source unit, so "other" means "other than the chosen target".

### Champion cards
| | Base `base:sola` | Levelled `base:sola_2` |
|---|---|---|
| Cost, stats | 3, 2/3 | 3, 4/5 |
| Text | When summoned: Graft your weakest other ally into me. When you Graft, grant the receiver +1\|+1. Level up: 3 Grafts. | Round Start: Graft your weakest other ally into your strongest other ally. When you Graft, grant the receiver +1\|+1 and draw 1 (once per round). |

```
base:sola    on_summon -> graft weakest_other_ally into self
             ally_grafted -> +1|+1 event_unit
             level_up {counter: grafts, at_least: 3, into: base:sola_2}
base:sola_2  round_start -> graft weakest_other_ally into strongest_other_ally
             ally_grafted -> +1|+1 event_unit
             ally_grafted -> draw 1   (per_round 1)
```
The levelled Round Start graft needs at least 2 other allies; with fewer, nothing happens.

### Unique cards
| Card | Type | Cost | Stats | Text | Effects | Art |
|---|---|---|---|---|---|---|
| Grafting Knife | Spell, Burst, ally | 1 | | Graft an ally into your strongest other ally. | graft chosen into strongest_other_ally | blade, 100 |
| Budding Sapling | Unit | 1 | 1/1 | When summoned: Grant me Elusive, Quick Attack or Lifesteal at random. | on_summon -> choose_random of 3 grant_keyword self | helix, 110 |
| Rootstock Guard | Unit | 2 | 1/4 Tough | | (a sturdy receiver) | banner, 95 |
| Orchard Hound | Unit | 2 | 2/2 Overwhelm | | (a donor that passes on Overwhelm) | claw, 90 |
| Hundred-Branch Tree | Unit | 6 | 3/8 Regeneration | When summoned: Graft your 2 weakest other allies into me. | on_summon -> repeat 2 [graft weakest_other_ally into self] | helix, 105 |

### Starter deck (27)
Sola 2, Grafting Knife 3, Budding Sapling 3, Rootstock Guard 3, Orchard Hound 3, Hundred-Branch Tree 2, Recruit 2, Moth 2, Steppe Hound 2, Leech 2, Skirmisher 3.

### Constellation
| Star | Node | Effect |
|---|---|---|
| 1 | Clean Cut I | Game Start: Create a Grafting Knife in hand. |
| 2 | 2 Stars | +2 max Nexus |
| 3 | Clean Cut III (replaces 1) | Game Start: Create a Grafting Knife in hand and summon a Budding Sapling. |
| 4 | 4 Stars | Sola cards start with Ram Plating (Overwhelm) |
| 5 | 5 Stars | Add a Hundred-Branch Tree to the starting deck |
| 6 | Six Fruits | Round End: Grant your strongest ally +2\|+2 and Regeneration. |
| Bonus | as standard | Wonder: Thick Hide power |

### Signature relic
**Waxed Grafting Twine** (epic, Sola only): Game Start: Add 1 Graft and create a Grafting Knife in hand.

### Level rewards
5: add a Budding Sapling. 9: Waxed Grafting Twine. 13: Champion's Crest. 20: your Grafting Knives start with Insight Rune (also draw 1).

**Support cards:** Budding Sapling, Grafting Knife.

### Art
- Base: "a sturdy young woman orchard-knight in green-lacquered armour with bark-like plates, a pruning hook at her belt and twine wound around her forearm, binding two different branches together on a huge tree inside a walled orchard"
- Ascended: "the tree behind her heavy with six different kinds of glowing fruit, roots and branches curling protectively around her armour"

### AI and balance
- **AI:** Grafting loses a unit, so a naive board score sees it as a loss. Add a scoring rule: graft when the donor has a keyword the receiver lacks, or when the board is full. Levelled Sola grafts automatically.
- **Balance:** Grafting concentrates power into one unit, which makes it a big target: one removal spell answers two cards. That is the built-in risk. Watch Hundred-Branch Tree (a 6-mana unit that can take two keyword sets) and Six Fruits on an already-grafted unit.
- **Engine:** the `graft` op and two targets above (small to medium; mostly copying stats and keyword lists).

---

## Engine and UI work for pipeline 2

Champions 11 to 17 can be built on the 0.30 engine with the patterns above. Sola (18) needs the `graft` op. The other items would make the designs clearer or unlock the optional versions.

| Item | Used by | Kind | Size | What |
|---|---|---|---|---|
| Op `graft` and targets `weakest_other_ally`, `strongest_other_ally` | Sola (required); Anselm in pipeline 1 (optional) | Engine | Small to medium | See Sola's section. |
| Counter display on the board | Wynn, Orrin, Severine, Rosalind, Hesper | UI | Medium | Let a champion card or power declare `display_counters` (for example `[{"counter": "fortune", "label": "Fortune", "max": 21}]`); the battle screen shows them by the Nexus. Also list active powers with their text (Severine's Debts, Wynn's Table, Orrin's Door). |
| Target `ally_card {card}` | Rosalind (Key Change), the twins (Rejoined) | Engine | Small | Your units whose base card is that id. Add to effects.gd targets, the schema and vocabulary.gd, plus a test. |
| `gain_power` with `side: "enemy"` | Severine (Transfer of Debt) | Engine | Small | Gives the power to the opponent for the battle. |
| `choose_random` that skips options whose conditions fail | Nim (Finished Thought), Orrin (Wet Ink) | Engine | Small | Optional `only_valid: true`: pick among options whose first effect's conditions pass. |
| `on_kill` passes the victim (`event_card`, `event_keywords`) | Nim (optional) | Engine | Small | Lets "my own kills" conditions read the dead unit. |
| Sandbox: set adventure counters | Nim | UI | Small | Needed to test late-run Nim. |
| AI heuristics | Wynn, Severine, Orrin | AI | Small each | Fortune check before passing, Debt cost, value of marks. |

Tests to write when building them (new block at the end of run_tests.gd): Rosalind swap, Hold and Chord; Wynn Jackpot, Bust and the 4-Jackpot win; Severine take, unique-Debt "pay now" and repay; Nim learn, keep across battles (adventure counter) and level on summon; twins cross level-up; Orrin marks capped at 2 per sigil and the win needing levelled Orrin on the board; Hesper's release, Great Release level-up and the automatic release at 10 and 15; Sola's graft moving stats and keywords, freeing the slot, and doing nothing without a receiver.
