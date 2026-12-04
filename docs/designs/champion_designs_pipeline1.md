# Original champion designs: pipeline 1

Ten new champions, each with a playstyle the roster does not have yet, written so a batch script can be built straight from this page. Design only: no code or content has changed.

All names, lore, card names and card text are original. No champion, card, relic or line of text comes from Legends of Runeterra or any other franchise, and none of them is a one-for-one port of an existing champion. They use only general card game mechanics (Stun, Fearsome, Deep, Lifesteal and so on) that the engine already has.

Written 2026-12-04 against main at 0.30 (EFFECT_ENGINE.md, CONTENT_SCHEMA.md, tools/roster_batch5.py).

## Contents
- [At a glance](#at-a-glance)
- [How to read the designs](#how-to-read-the-designs)
- [1. Maren Quillwater: healing that hits back](#1-maren-quillwater-the-tidewell-physician)
- [2. Hollis Graymourn: pay with your own Nexus](#2-hollis-graymourn-toll-keeper-of-duskmarrow)
- [3. Anselm Rook: recall and replay](#3-anselm-rook-the-returning-tide)
- [4. Garrow Thane: the lone champion](#4-garrow-thane-the-last-sentinel)
- [5. Old Kettu: ramp into giants](#5-old-kettu-the-walking-hill)
- [6. Ilse Morrowlark: the first card each round](#6-ilse-morrowlark-first-light)
- [7. Corra Tallowmere: a full hand is power](#7-corra-tallowmere-the-hoard-keeper)
- [8. Mordaunt Vale: stun and Fearsome](#8-mordaunt-vale-the-dread-shepherd)
- [9. Liesl Vantorre: create cards](#9-liesl-vantorre-the-dreamloom)
- [10. Oswin Drownbell: toss your own deck, Deep](#10-oswin-drownbell-bell-warden-of-brinechapel)
- [Engine work summary](#engine-work-summary)
- [Implementation plan](#implementation-plan)
- [Worked JSON example: Garrow Thane](#worked-json-example-garrow-thane)

## At a glance

| # | Champion | Region (new) | Playstyle | Level-up | Engine work |
|---|---|---|---|---|---|
| 1 | Maren Quillwater | Wellmoor | Heal allies, heals turn into Nexus damage | 6 Mended (heals) | None needed. Optional: Lifesteal and drain count as heals |
| 2 | Hollis Graymourn | Duskmarrow | Pay your own Nexus for power, Gloom | 8 Toll paid | None |
| 3 | Anselm Rook | Ebbmarch | Recall allies, replay When summoned effects | 4 Returns | None for the default text. Optional new target `weakest_other_ally` |
| 4 | Garrow Thane | Cairnreach | One champion alone, buffed by spells | 3 Vigil | None |
| 5 | Old Kettu | Barrowback Steppe | Gain mana gems, play giants | Start a round with 8+ gems | None. AI must value `gain_gem` |
| 6 | Ilse Morrowlark | Lark's Rest | Bonus for the first card each round | 3 Dawns | None |
| 7 | Corra Tallowmere | Magpie Row | Keep a big hand, scale with it | 3 Hoard | None |
| 8 | Mordaunt Vale | Bleakfold | Stun blockers, Fearsome attackers | 4 Dread | None. Optional `enemy_stunned` trigger |
| 9 | Liesl Vantorre | Loomhaven | Create and Conjure cards, Augment | 6 cards created | None |
| 10 | Oswin Drownbell | Brinechapel | Toss your own deck, Deep allies | 12 cards Tossed | None |

None of these overlaps the expansion batch 2 thread (landmark builders, discard, spell copying, swarm). The nearest neighbours in the current roster and how each design differs:
- Maren vs Brisa: Brisa rewards casting spells on allies; Maren rewards any heal and turns heals into Nexus damage.
- Hollis vs Veyra: Veyra damages her own units; Hollis spends his own Nexus.
- Garrow vs Varek: Varek is a duelist who earns Pride by attacking; Garrow wants an empty board around him.
- Corra vs Skarn: Skarn empties his hand; Corra fills hers.
- Oswin vs Idris: Idris mills the enemy to win; Oswin tosses his own deck to power Deep.

## How to read the designs

Every champion follows the same package as tools/roster_batch5.py, so a batch 6 script can reuse its `champion()` helper:

- **Champion entry**: `base:champ_<key>`, region, description (the lore line), `starter_deck`, progression `base:default_levels`, `signature_relic`, `unlock`, `level_rewards`, `support_cards`.
- **Base card** and **levelled card** (`level_up {counter, at_least, into}`; the levelled card is `champion: true, token: true`).
- **Five unique cards** (collectible, joined to every adventure's card pool).
- **Starter deck** (format `starter`, 10 to 40 cards, at most 3 copies).
- **Constellation**: six main stars and five bonus stars. Stars 1, 3 and 6 are star powers (3 replaces 1), star 2 is +2 max Nexus, star 4 gives the champion card an item (node effect `items`), star 5 adds a card to the starting deck. Bonus stars follow the batch 5 layout (Blessing +2 Nexus, Bounty +15 gold, Discovery +2 healing, Wonder a themed generic power, Legend +3 Nexus).
- **Signature relic**: epic, champion-only.
- **Level rewards**: the default template plus level 5 (a card), level 9 (the signature relic), level 13 (Champion's Crest on the champion card, like every batch) and level 20 (an item on one of the unique cards).
- **Art**: a base and an ascended look in the `CHAMPION_LOOKS` format of tools/art/make_art_list.py (no game or artist names), plus a motif and hue for each card.

Effect notation, one ability per line:

```
trigger [conditions] -> op target args ; op target args   (restriction)
```

- `+X|+Y` is a permanent `buff`; `+X|+Y (round)` is `duration: round`.
- `hand`, `allies`, `gems`, `deck` mean `{"count": ...}`; `nexus(own)` is `{"nexus": "own"}`; `counter(x)` is `{"counter": "x"}`.
- `if ...` on a single effect means that effect carries its own `conditions` (supported: "each effect with its own conditions").
- Every op, trigger, target, condition and value named here exists in 0.30 unless it is marked **[new]**. I checked the trickier ones in the code: restriction counts above 1 (`per_round: 3` works), conditions are evaluated when a trigger resolves (so `cards_played_round` is already counted), `gems` already includes the Round Start gem when round_start abilities run, and `shuffle_into_deck` takes `count`.

---

## 1. Maren Quillwater, the Tidewell Physician

**Region:** Wellmoor, a fen town built over hot springs. **Key:** `maren`. **Unlock:** none.

**Lore:** Maren runs the bathhouse infirmary where Wellmoor's springs come up scalding. She keeps a ledger of every wound she has closed and says the world owes her for each one. When she calls the debt in, the water answers.

**Playstyle:** Sustain and attrition. Your units trade, Maren and her cards heal them, and every heal adds **Mended**. Once she levels, every heal also pings the enemy Nexus, so a defensive deck closes games without attacking much.

### Champion cards
| | Base `base:maren` | Levelled `base:maren_2` |
|---|---|---|
| Cost, stats | 3, 2/4 | 3, 4/6, Lifesteal |
| Text | When you heal an ally or your Nexus, add 1 Mended. Round End: Heal all allies 1. Level up: 6 Mended. | When you heal, deal 1 to the enemy Nexus (3 times each round). Round End: Heal all allies 2. |

```
base:maren    you_heal -> add_counter mended 1
              round_end -> heal all_allies 1
              level_up {counter: mended, at_least: 6, into: base:maren_2}
base:maren_2  you_heal -> damage enemy_nexus 1   (per_round 3)
              round_end -> heal all_allies 2
```
`you_heal` fires once per unit actually healed (and for the Nexus only when it was below maximum), so healing three damaged allies adds 3 Mended. A heal on an undamaged unit adds nothing, which is intended.

### Unique cards
| Card | Type | Cost | Stats | Text | Effects | Art |
|---|---|---|---|---|---|---|
| Poultice | Spell, Burst, ally | 1 | | Heal an ally 3 and grant it +0\|+1. | heal chosen 3 ; +0\|+1 chosen | lantern, 170 |
| Spring Warden | Unit | 2 | 1/4 Tough | When I survive damage, heal your Nexus 1. | on_survive_damage -> heal own_nexus 1 | wave, 175 |
| Bathhouse Orderly | Unit | 3 | 2/3 | When you heal, grant me +1\|+0. Once per round. | you_heal -> +1\|+0 self (per_round 1) | lantern, 160 |
| Scalding Draught | Spell, Fast, any unit | 3 | | Deal 3 to a unit, then heal your Nexus 2. | damage chosen 3 ; heal own_nexus 2 | wave, 15 |
| Tidewell Rite | Spell, Slow | 4 | | Heal all allies 3 and your Nexus 3, then grant all allies +0\|+2. | heal all_allies 3 ; heal own_nexus 3 ; +0\|+2 all_allies | wave, 180 |

### Starter deck (28)
Maren 2, Poultice 3, Spring Warden 3, Bathhouse Orderly 3, Scalding Draught 2, Tidewell Rite 2, Leech 3, Troll 2, Warm Meal 2, Hearth Guard 2, Village Lookout 2, Shieldbearer 2.

### Constellation
| Star | Node | Effect |
|---|---|---|
| 1 | Mended I | Game Start: Create a Poultice in hand. |
| 2 | 2 Stars | +2 max Nexus |
| 3 | Mended III (replaces 1) | Game Start: Create a Poultice in hand. The first time you heal each round, draw 1. (`you_heal -> draw 1, per_round 1`) |
| 4 | 4 Stars | Maren cards start with Blood Thorn (Lifesteal) |
| 5 | 5 Stars | Add a Tidewell Rite to the starting deck |
| 6 | Spring Eternal | When you heal an ally, grant it +1\|+0. Twice per round. (`you_heal [event_unit_is_ally] -> +1|+0 event_unit, per_round 2`) |
| Bonus | Blessing / Bounty / Discovery / Wonder / Legend | +2 Nexus / +15 gold / +2 healing / Deep Roots power / +3 Nexus |

### Signature relic
**Copper Lancet** (epic, Maren only): Game Start: Add 2 Mended. Round Start: Heal your Nexus 1.
`game_start -> add_counter mended 2` ; `round_start -> heal own_nexus 1`

### Level rewards
5: add a Spring Warden. 9: Copper Lancet. 13: Champion's Crest. 20: your Poultices start with Insight Rune (also draw 1).

**Support cards:** Spring Warden, Poultice.

### Art
- Base: "a lean middle-aged woman physician with steam-curled black hair tied in a linen wrap, rolled sleeves, a copper lancet and a leather ledger on her belt, standing waist-deep in a steaming stone bath-house pool lit by lanterns"
- Ascended: "the steam rising around her in luminous spirals shaped like waves, the pool glowing teal, her ledger open and every page lit"

### AI and balance
- **AI:** Plays a defensive or midrange personality. The AI should not cast heals on undamaged units; Hard AI already sees that on its clone, but Easy and Normal need a check that the target has damage (or the Nexus is below maximum) before valuing a heal.
- **Balance:** Levels around round 4 to 6. The levelled ping is capped at 3 per round, so the worst case is 3 extra Nexus damage per round plus Lifesteal. Watch Tidewell Rite with Spring Eternal (up to +2 power spread over the board each round). If she wins too slowly in sims, lower the level-up to 5 Mended.
- **Engine (optional):** Lifesteal and `drain` heal the Nexus through `heal_nexus` without firing `you_heal`. Making them fire it (two lines in combat.gd `_lifesteal` and the drain branch in effects.gd) would let Leech and the levelled Lifesteal feed Mended. The design works without it.

---

## 2. Hollis Graymourn, Toll-Keeper of Duskmarrow

**Region:** Duskmarrow, a toll bridge over a river of ash. **Key:** `hollis`. **Unlock:** adventures_won 2.

**Lore:** Travellers crossing the ash river pay Hollis in years rather than coins. For a century he has quietly paid every traveller's toll himself, which is why he is grey to the bone. He does not mind. He knows exactly how much he has left.

**Playstyle:** Aggressive brinkmanship. Hollis and his cards deal damage to your own Nexus to draw, grow and add **Toll**. Below 10 Nexus your Gloom units get +2|+0 and his Lifesteal pulls you back up. The skill is choosing how low to go.

**Safety rule for every Toll card:** the self-damage is `min(N, nexus(own) - 1)`, so no card can kill its own player, and Toll counts what was actually paid. This needs only the existing `min`/`sub` expressions.

### Champion cards
| | Base `base:hollis` | Levelled `base:hollis_2` |
|---|---|---|
| Cost, stats | 3, 3/3, Gloom | 3, 6/5, Gloom, Lifesteal |
| Text | When summoned: Pay 2 from your Nexus, draw 1 and add 2 Toll. Level up: 8 Toll. | Round Start: Grant your allies Gloom. When an ally with Gloom strikes the enemy Nexus, drain 1 from it. |

```
PAY(n) = damage own_nexus {min: [n, {sub: [nexus(own), 1]}]} ; add_counter toll {same expression}
base:hollis    on_summon -> PAY(2) ; draw 1
               level_up {counter: toll, at_least: 8, into: base:hollis_2}
base:hollis_2  round_start -> grant_keyword all_allies gloom
               ally_strikes_nexus [event_unit_has_keyword gloom] -> drain enemy_nexus 1
```
(Evaluate the Toll amount before the damage, so put `add_counter` first in the list.)

### Unique cards
| Card | Type | Cost | Stats | Text | Effects | Art |
|---|---|---|---|---|---|---|
| Ferry Fare | Spell, Burst | 0 | | Pay 2 from your Nexus. Draw 1. | PAY(2) ; draw 1 | moon, 20 |
| Greyward Pilgrim | Unit | 2 | 2/2 Gloom | When summoned: Pay 1 from your Nexus. | on_summon -> PAY(1) | lantern, 10 |
| Duskmarrow Collector | Unit | 4 | 4/4 | When summoned: If your Nexus has 10 or less, grant me +2\|+2 and Lifesteal. | on_summon [nexus(own) <= 10] -> +2\|+2 self ; grant_keyword self lifesteal | skull, 25 |
| Ledger of Years | Spell, Slow, enemy | 3 | | Deal damage to an enemy equal to the Toll you have paid, at most 6. | damage chosen {min: [6, counter(toll)]} | spiral, 30 |
| Last Coin | Spell, Fast, ally | 2 | | Grant an ally +3\|+0 this round. If your Nexus has 10 or less, it also gets Lifesteal this round. | +3\|+0 (round) chosen ; grant_keyword chosen lifesteal duration round, if nexus(own) <= 10 | crown, 40 |

### Starter deck (26)
Hollis 2, Ferry Fare 3, Greyward Pilgrim 3, Duskmarrow Collector 2, Ledger of Years 2, Last Coin 3, Mourning Knight 3, Leech 2, Tavern Brawler 2, Steppe Hound 2, Brute 2.

### Constellation
| Star | Node | Effect |
|---|---|---|
| 1 | Old Debts I | Game Start: Add 2 Toll. |
| 2 | 2 Stars | +2 max Nexus |
| 3 | Old Debts III (replaces 1) | Game Start: Add 3 Toll. Round Start: If your Nexus has 10 or less, draw 1. |
| 4 | 4 Stars | Hollis cards start with Blood Thorn (Lifesteal) |
| 5 | 5 Stars | Add a Ledger of Years to the starting deck |
| 6 | Paid in Full | The first time your Nexus drops to half: Heal it 6 and grant all allies +2\|+2. (`nexus_half -> heal own_nexus 6 ; +2|+2 all_allies`) |
| Bonus | as standard | Wonder: Kindling power |

### Signature relic
**Bridge-Keeper's Ledger** (epic, Hollis only): Game Start: Pay 3 from your Nexus, add 3 Toll and draw 1.

### Level rewards
5: add a Duskmarrow Collector. 9: Bridge-Keeper's Ledger. 13: Champion's Crest. 20: your Greyward Pilgrims start with Whetstone (+1|+0).

**Support cards:** Greyward Pilgrim, Last Coin.

### Art
- Base: "a gaunt old toll-keeper man with ash-grey skin and long white hair, a heavy coat of grey wool hung with tarnished bridge keys, holding a lantern on a narrow stone bridge over a slow river of glowing ash"
- Ascended: "the ash river rising behind him like a tide of embers, his eyes lit pale gold, coins of light drifting up from the bridge"

### AI and balance
- **AI:** The `min(N, nexus - 1)` rule means no AI level can kill itself with Toll. Hard AI evaluates its own Nexus loss on the clone. Easy and Normal should treat a Toll card as "costs N Nexus" and skip it when the enemy board threatens lethal; that is a small rule in the AI's card scoring.
- **Balance:** The deck is fast and fragile. Against aggressive bosses it can die to its own payments; Paid in Full (6 stars) is the safety valve. Watch Ledger of Years: 6 damage for 3 mana is strong but needs 6 Toll first. If it wins too often, cap at 5.
- **Engine:** none.

---

## 3. Anselm Rook, the Returning Tide

**Region:** Ebbmarch, a coast where the tide goes out for days. **Key:** `anselm`. **Unlock:** none.

**Lore:** Ebbmarch's harbourmaster signs every ship out and insists on signing it back in. His crews leave on the long ebb and come home on the flood, every time with more to show for it. Nobody has ever seen Anselm leave the harbour.

**Playstyle:** Value and tempo. Your units have strong When summoned effects; Anselm's **Turning Tide** recalls one to your hand cheaper so you can play it again. Each recall adds a **Return**.

### Champion cards
| | Base `base:anselm` | Levelled `base:anselm_2` |
|---|---|---|
| Cost, stats | 3, 2/3 | 3, 4/5 |
| Text | When summoned: Create a Turning Tide in hand. When you summon another ally, grant me +1\|+0 this round. Level up: 4 Returns. | When an ally is summoned, grant it +1\|+1. Round End: Create a Turning Tide in hand. |

```
base:anselm    on_summon -> create base:turning_tide
               ally_summoned [event_is_other] -> +1|+0 (round) self
               level_up {counter: returns, at_least: 4, into: base:anselm_2}
base:anselm_2  ally_summoned [event_is_other] -> +1|+1 event_unit
               round_end -> create base:turning_tide
```
A recalled unit goes back to hand as its plain card, so the +1|+1 applies again each time it returns. That is the payoff.

**Optional better levelled text [new]:** "Round End: Recall your weakest other ally. It costs 1 less." This needs a new target `weakest_other_ally` (like `weakest_ally` without the source). The default text above needs no engine work.

### Unique cards
| Card | Type | Cost | Stats | Text | Effects | Art |
|---|---|---|---|---|---|---|
| Turning Tide | Spell, Burst, ally | 1 | | Recall an ally. It costs 1 less. Add 1 Return. | recall chosen ; reduce_cost newest_hand_card 1 ; add_counter returns 1 | wave, 200 |
| Dockside Recruiter | Unit | 2 | 2/2 | When summoned: Grant your weakest ally +1\|+1. | on_summon -> +1\|+1 weakest_ally | banner, 205 |
| Tide-Pilot | Unit | 3 | 2/3 | When summoned: Deal 2 to the strongest enemy. | on_summon -> damage strongest_enemy 2 | wave, 190 |
| Salt Cache | Unit | 1 | 1/2 | When summoned: Gain 1 spell mana. | on_summon -> gain_spell_mana 1 | anvil, 210 |
| Homecoming Feast | Spell, Slow | 5 | | Recall all your other allies and add 1 Return for each. Units in your hand cost 1 less. | add_counter returns {sub: [allies, 1]} ; recall other_allies ; reduce_cost hand_units 1 | sun, 35 |

Turning Tide is the champion's own tool: the 1 mana lands in spell mana thanks to Salt Cache.

### Starter deck (24)
Anselm 2, Turning Tide 3, Dockside Recruiter 3, Tide-Pilot 3, Salt Cache 3, Homecoming Feast 1, Homeward 2, Scribe 3, Lantern Ghost 2, Echo Novice 2.

### Constellation
| Star | Node | Effect |
|---|---|---|
| 1 | Ebb and Flow I | Game Start: Create a Turning Tide in hand. |
| 2 | 2 Stars | +2 max Nexus |
| 3 | Ebb and Flow III (replaces 1) | Game Start: Create a Turning Tide in hand. When an ally is summoned, grant it +0\|+1. Once per round. |
| 4 | 4 Stars | Anselm cards start with Hero's Mantle (When summoned, draw 1) |
| 5 | 5 Stars | Add a Homecoming Feast to the starting deck |
| 6 | High Tide | Round End: Create a Turning Tide in hand. It costs 0. (`create ; reduce_cost newest_hand_card 1`) |
| Bonus | as standard | Wonder: Quick Study power |

### Signature relic
**Harbour Logbook** (epic, Anselm only): Round Start: Gain 1 spell mana.

### Level rewards
5: add a Tide-Pilot. 9: Harbour Logbook. 13: Champion's Crest. 20: your Dockside Recruiters start with Hero's Mantle.

**Support cards:** Tide-Pilot, Salt Cache.

### Art
- Base: "a weathered harbourmaster man in his fifties with a close-cropped grey beard, a long navy oilskin coat and a brass spyglass, standing on a wet pier at low tide with beached boats stretching far out on the mudflats"
- Ascended: "the tide rushing back in a great silver wave behind him, ships lifting off the mud, his coat snapping in the wind"

### AI and balance
- **AI:** Recalling your own unit looks like a loss to a simple board evaluation. Hard AI on the clone sees the replay only if it also plans the next play, so add a scoring rule: recall a damaged ally, or an ally whose card has an `on_summon` or `on_play` ability, when you have the mana to replay it. Without that rule the AI will mostly never cast Turning Tide (harmless, just weak).
- **Balance:** No loop risk: each replay costs mana. Recalling a levelled Anselm returns the levelled card to hand; add a test that it can be played again and keeps its form.
- **Engine:** none for the default text.

---

## 4. Garrow Thane, the Last Sentinel

**Region:** Cairnreach, a mountain pass marked with three hundred cairns. **Key:** `garrow`. **Unlock:** adventures_won 1.

**Lore:** The watch order that held Cairnreach pass numbered three hundred. Garrow built the other two hundred and ninety-nine cairns himself. He still says the evening roll call, and he still answers for everyone.

**Playstyle:** "Voltron". The deck is almost all spells and two support landmarks. Garrow wants to be your **only ally**: then he grows every round, gains **Vigil**, and becomes a barriered, overwhelming wall that your spells protect.

### Champion cards
| | Base `base:garrow` | Levelled `base:garrow_2` |
|---|---|---|
| Cost, stats | 4, 4/5 | 4, 7/8, Tough, Overwhelm |
| Text | Round Start: If I'm your only ally, grant me +1\|+1 and add 1 Vigil. When I block while I'm your only ally, add 1 Vigil. Level up: 3 Vigil. | Round Start: If I'm your only ally, grant me +2\|+0 and Barrier this round. When I attack while I'm your only ally, draw 1. |

```
ALONE = compare allies == 1
base:garrow    round_start [ALONE] -> +1|+1 self ; add_counter vigil 1
               on_block [ALONE] -> add_counter vigil 1
               level_up {counter: vigil, at_least: 3, into: base:garrow_2}
base:garrow_2  round_start [ALONE] -> +2|+0 (round) self ; grant_keyword self barrier duration round
               on_attack [ALONE] -> draw 1
```
Landmarks do not count as allies, so Watchfire Cairn keeps him "alone".

### Unique cards
| Card | Type | Cost | Stats | Text | Effects | Art |
|---|---|---|---|---|---|---|
| Summit Horn | Spell, Burst | 1 | | Draw a Garrow Thane from your deck. | draw {card: base:garrow} | horns, 30 |
| Cairn Oath | Spell, Burst, ally | 2 | | Grant an ally +2\|+2 this round. If it's your only ally, grant it permanently instead. | +2\|+2 (round) chosen, if allies != 1 ; +2\|+2 chosen, if ALONE | banner, 35 |
| Sentinel's Ward | Spell, Fast, ally | 3 | | Grant an ally Barrier and SpellShield this round. | grant_keyword chosen barrier (round) ; grant_keyword chosen spellshield (round) | mirror, 45 |
| Pass Collapse | Spell, Slow | 5 | | Deal 2 to all enemies. If you have 1 or fewer allies, deal 3 instead. | damage all_enemies 2, if allies > 1 ; damage all_enemies 3, if allies <= 1 | claw, 25 |
| Watchfire Cairn | Landmark | 2 | | Round Start: If you have exactly 1 ally, grant it +1\|+0 and heal it 2. | round_start [ALONE] -> +1\|+0 strongest_ally ; heal strongest_ally 2 | flame, 30 |

### Starter deck (30)
Garrow 3, Summit Horn 3, Cairn Oath 3, Sentinel's Ward 2, Pass Collapse 2, Watchfire Cairn 2, Bolt 3, Ward 2, Study 2, Unbroken Promise 2, Stand Together 2, Spark 2, Oath Plate 2.

(Oath Plate is equipment, which also keeps the board to one unit.)

### Constellation
| Star | Node | Effect |
|---|---|---|
| 1 | Lone Vigil I | Game Start: Draw a Garrow Thane from your deck. |
| 2 | 2 Stars | +2 max Nexus |
| 3 | Lone Vigil III (replaces 1) | Game Start: Draw a Garrow Thane from your deck. Round Start: If you have exactly 1 ally, grant it +1\|+1. |
| 4 | 4 Stars | Garrow cards start with Ward Charm (Barrier) |
| 5 | 5 Stars | Add a Cairn Oath to the starting deck |
| 6 | The Pass Holds | Round End: If you have exactly 1 ally, heal it fully, grant it +1\|+1 and heal your Nexus 2. (`heal strongest_ally 99`) |
| Bonus | as standard | Wonder: War Banner power |

### Signature relic
**Cairnstone Shard** (epic, Garrow only): Game Start: Draw a Garrow Thane from your deck. Round Start: If you have exactly 1 ally, grant it SpellShield this round.

### Level rewards
5: add a Sentinel's Ward. 9: Cairnstone Shard. 13: Champion's Crest. 20: your Cairn Oaths start with Thrift Rune (costs 1 less).

**Support cards:** Watchfire Cairn, Cairn Oath. (As a support champion his "alone" text rarely fires; that is fine, he is still a solid 4-drop.)

### Art
- Base: "a towering grey-bearded sentinel man in battered steel scale armour and a long fur-lined cloak, a tall shield planted in the snow, standing alone in a narrow mountain pass lined with hundreds of stone cairns at dusk"
- Ascended: "every cairn behind him lit by a small watchfire, faint shapes of armoured comrades standing in the firelight, his shield glowing"

### AI and balance
- **AI:** As an enemy this is a strong boss pattern: one big unit and protective spells. The AI's Sentinel's Ward timing (in response to removal) uses existing Fast-spell logic. The player AI in Simulation will sometimes play support units and break "alone"; the deck has almost none, so that rarely matters.
- **Balance:** High variance: no Garrow means no board. Summit Horn, the 1-star power and the default champion draw make him show up by round 3 or 4 nearly every game. He is weak to Stun, Frostbite and Challenger pulls, and strong against swarm decks only with Pass Collapse. Watch Cairn Oath (permanent +2|+2 for 2 mana while alone).
- **Engine:** none.

---

## 5. Old Kettu, the Walking Hill

**Region:** Barrowback Steppe. **Key:** `kettu`. **Unlock:** adventures_won 3.

**Lore:** Kettu is a tortoise the size of a hill, with a village of hermits living on its shell. It sleeps for years at a time. When it wakes and walks, maps have to be redrawn.

**Playstyle:** Ramp. Gain extra mana gems early, survive with Tough blockers, then land giants that cost 7 to 9. Kettu levels when you start a round with 8 or more gems, then makes your biggest card cheaper every round.

### Champion cards
| | Base `base:kettu` | Levelled `base:kettu_2` |
|---|---|---|
| Cost, stats | 4, 3/6, Tough | 4, 9/9, Titanic, Overwhelm |
| Text | When summoned: Gain 1 mana gem. Level up: a round starts while I'm on the board and you have 8 or more mana gems. | Round Start: Reduce the cost of the costliest card in your hand by 2. |

```
base:kettu    on_summon -> gain_gem 1
              round_start [gems >= 8] -> add_counter high_ground 1
              level_up {counter: high_ground, at_least: 1, into: base:kettu_2}
base:kettu_2  round_start -> reduce_cost costliest_hand_card 2
```
Gems are raised before round_start abilities run (checked in `_start_round`), so the condition sees the new gem.

### Unique cards
| Card | Type | Cost | Stats | Text | Effects | Art |
|---|---|---|---|---|---|---|
| Shellback Hermit | Unit | 3 | 1/4 | When summoned: Gain 1 mana gem. | on_summon -> gain_gem 1 | horns, 95 |
| Deep Rains | Spell, Slow | 3 | | Gain 1 mana gem. Draw 1. | gain_gem 1 ; draw 1 | wave, 110 |
| Stonebloom | Landmark | 3 | | Countdown 3: Gain 1 mana gem and refill 3 mana. | on_countdown -> gain_gem 1 ; refill_mana 3 | sun, 90 |
| Barrowback Titan | Unit | 9 | 9/9 Titanic, Overwhelm | When summoned: Deal 3 to all enemies. | on_summon -> damage all_enemies 3 | horns, 80 |
| Quake Stride | Spell, Slow | 6 | | Deal damage to all enemies equal to half your strongest ally's Power (at least 1). | damage all_enemies {max: [1, {div: [{stat: power, of: strongest_ally}, 2]}]} | claw, 70 |

### Starter deck (27)
Kettu 2, Shellback Hermit 3, Deep Rains 3, Stonebloom 2, Barrowback Titan 2, Quake Stride 1, Colossus 2, Reedback Colossus 2, Shieldbearer 3, Troll 3, Oathstone Golem 2, Bolt 2.

### Constellation
| Star | Node | Effect |
|---|---|---|
| 1 | Rooted I | Game Start: Gain 1 mana gem. |
| 2 | 2 Stars | +2 max Nexus |
| 3 | Rooted III (replaces 1) | Game Start: Gain 1 mana gem and draw 1. |
| 4 | 4 Stars | Kettu cards start with Padded Vest (+0\|+2) |
| 5 | 5 Stars | Add a Barrowback Titan to the starting deck |
| 6 | The Land Moves | Round Start: If you have 10 mana gems, grant your strongest ally +3\|+3 and Overwhelm. |
| Bonus | as standard | Wonder: Thick Hide power (Round Start: allies +0\|+1) |

### Signature relic
**Moss-Grown Bell** (epic, Kettu only): Game Start: Gain 1 mana gem. Round Start: If you have 8 or more mana gems, heal your Nexus 2.

### Level rewards
5: add a Deep Rains. 9: Moss-Grown Bell. 13: Champion's Crest. 20: your Barrowback Titans start with Lean Build (costs 1 less).

**Support cards:** Shellback Hermit, Deep Rains.

### Art
- Base: "an ancient giant tortoise the size of a hill, its mossy shell covered in small stone huts, prayer flags and tiny hermit figures, walking slowly across a wide windswept steppe at dawn"
- Ascended: "the tortoise rearing up as the ground cracks around it, the shell village lit with lanterns, distant mountains seeming to bow"

### AI and balance
- **AI:** A gem gives nothing on the board this round, so the AI's evaluation probably scores `gain_gem` near zero and will skip Deep Rains. Add a heuristic: a gem is worth about one card's value before round 6 and little after. The AI already plays big units well.
- **Balance:** Slow start (Tough blockers and Troll fill the gap), very strong from round 6. With 2 ramp cards Kettu levels around round 6 or 7; with the 1-star power, about round 5. Watch the levelled Kettu plus Barrowback Titan: a 9-cost Titan for 5 or 7 mana a round early.
- **Engine:** none.

---

## 6. Ilse Morrowlark, First Light

**Region:** Lark's Rest, a cliffside bell monastery. **Key:** `ilse`. **Unlock:** none.

**Lore:** The bell-ringers of Lark's Rest strike one note at sunrise, and they believe the first thing done each day decides the rest of it. Ilse is the youngest ringer the monastery has ever had, and she has never once rung late.

**Playstyle:** Rhythm. Many of her cards have a **First Light** bonus that only happens when it is the first card you play that round. You plan each round around one strong opener, then fill in. Ilse grows and gains **Dawns** whenever you open a round.

**First Light** = condition `compare counter(cards_played_round) == 1`. The engine counts the card in `_note_play` before any of its triggers resolve, and resets the counter at Round Start, so this needs no engine change. A unit's own On summon ability sees itself as card 1.

### Champion cards
| | Base `base:ilse` | Levelled `base:ilse_2` |
|---|---|---|
| Cost, stats | 2, 2/3 | 2, 4/5 |
| Text | When you play your first card each round, grant me +1\|+0 and add 1 Dawn. Level up: 3 Dawns. | When you play your first card each round, grant all allies +1\|+1 this round and draw 1. |

```
FIRST = compare counter(cards_played_round) == 1
base:ilse    card_played [FIRST] -> +1|+0 self ; add_counter dawns 1
             level_up {counter: dawns, at_least: 3, into: base:ilse_2}
base:ilse_2  card_played [FIRST] -> +1|+1 (round) all_allies ; draw 1
```
Playing Ilse herself as the first card of a round counts (she is on the board when `card_played` resolves). Add a test that pins this.

### Unique cards
| Card | Type | Cost | Stats | Text | Effects | Art |
|---|---|---|---|---|---|---|
| Matins Novice | Unit | 1 | 1/2 | First Light: Grant me +1\|+1. | on_summon [FIRST] -> +1\|+1 self | sun, 45 |
| Sunrise Charge | Spell, Fast, enemy | 2 | | Deal 2 to an enemy. First Light: deal 4 instead. | damage chosen 2, if not FIRST ; damage chosen 4, if FIRST | sun, 35 |
| Bellrope Acolyte | Unit | 3 | 3/3 | First Light: Draw 1. | on_summon [FIRST] -> draw 1 | banner, 50 |
| Long Shadow | Spell, Slow | 3 | | Grant all allies +1\|+0 this round. First Light: +2\|+1 instead. | +1\|+0 (round) all_allies, if not FIRST ; +2\|+1 (round) all_allies, if FIRST | moon, 260 |
| Sunrise Vigil | Unit | 5 | 4/5 | First Light: Summon a Matins Novice. | on_summon [FIRST] -> summon base:matins_novice | sun, 40 |

Note for Fast and Slow spells: the condition is read when the spell resolves. If you open with Long Shadow and then play a Burst spell before it resolves, the count is already 2 and Long Shadow loses its bonus. The opponent's cards never count (they go to `enemy_cards_played_round`). Either accept this (it is readable: "the first card you played this round") or, for a stricter rule, have the spell remember the count when it is played (that would be engine work).

### Starter deck (27)
Ilse 2, Matins Novice 3, Sunrise Charge 3, Bellrope Acolyte 3, Long Shadow 2, Sunrise Vigil 2, Skirmisher 2, Duelist 2, Overclock 2, Forward March 2, Scribe 2, Brute 2.

### Constellation
| Star | Node | Effect |
|---|---|---|
| 1 | Morning Bell I | Game Start: Add 1 Dawn. |
| 2 | 2 Stars | +2 max Nexus |
| 3 | Morning Bell III (replaces 1) | Game Start: Add 1 Dawn. Round Start: Reduce the cost of the costliest card in your hand by 1. |
| 4 | 4 Stars | Ilse cards start with Swift Greaves (Quick Attack) |
| 5 | 5 Stars | Add a Bellrope Acolyte to the starting deck |
| 6 | Daylong | When you play your first card each round: if it's a unit, grant it +2\|+2; if it's a spell, draw 1. (`card_played [FIRST, event_card_type unit] -> +2|+2 event_unit` and `[FIRST, event_card_type spell] -> draw 1`) |
| Bonus | as standard | Wonder: Ember power |

### Signature relic
**Bronze Matin Bell** (epic, Ilse only): When you play your first card each round, heal your Nexus 1 and gain 1 spell mana.

### Level rewards
5: add a Matins Novice. 9: Bronze Matin Bell. 13: Champion's Crest. 20: your Sunrise Charges start with Spark Rune (also deal 1 to the enemy Nexus).

**Support cards:** Matins Novice, Bellrope Acolyte.

### Art
- Base: "a slight young woman bell-ringer with short sandy hair and a pale blue monastic robe, hands on a thick bell rope, standing in an open stone belfry on a sea cliff with the first light of sunrise behind her"
- Ascended: "a great bronze bell ringing above her, rings of golden light spreading across the clouds, larks circling the tower"

### AI and balance
- **AI:** The AI should pick which card to play first each round. Hard AI already searches candidates on the clone and will find the First Light bonus; Easy and Normal need a small rule: if any card in hand has a FIRST condition, prefer it as the round's first play.
- **Balance:** Level-up at 3 Dawns means round 3 or 4 if she is played early. The levelled draw 1 each round is strong card advantage; if sims show it too strong, make the draw happen only when the first card is a spell (`event_card_type spell`), or cut the ally buff to +1|+0.
- **Engine:** none. Optional sugar: a `first_card_this_round` condition so card authors in the studio do not have to type the compare.

---

## 7. Corra Tallowmere, the Hoard-Keeper

**Region:** Magpie Row, the pawnshop quarter of a river city. **Key:** `corra`. **Unlock:** adventures_won 1.

**Lore:** Corra runs a pawnshop that never sells anything. Her shop is a maze of other people's keepsakes, and every one of them is a favour owed. She can name what is on every shelf, and who still owes her for it.

**Playstyle:** Card advantage. Keep 6 or more cards in hand: Corra and her cards scale with hand size and add **Hoard** at Round End. The opposite of the discard archetype, and it punishes overdrawing (hand limit 10) so the skill is pacing your plays.

### Champion cards
| | Base `base:corra` | Levelled `base:corra_2` |
|---|---|---|
| Cost, stats | 3, 1/4 | 3, 3/6 |
| Text | Round Start: Grant me +1\|+0 this round for every 2 cards in your hand. Round End: If you have 6 or more cards in hand, add 1 Hoard. Level up: 3 Hoard. | Round Start: Grant me +1\|+0 this round for each card in your hand (up to +6). When I strike the enemy Nexus, draw 1. |

```
base:corra    round_start -> +{div: [hand, 2]}|+0 (round) self
              round_end [hand >= 6] -> add_counter hoard 1
              level_up {counter: hoard, at_least: 3, into: base:corra_2}
base:corra_2  round_start -> +{min: [hand, 6]}|+0 (round) self
              on_nexus_strike -> draw 1
```

### Unique cards
| Card | Type | Cost | Stats | Text | Effects | Art |
|---|---|---|---|---|---|---|
| Pawn Ticket | Spell, Burst | 1 | | Draw 1. Then if you have 6 or more cards in hand, add 1 Hoard. | draw 1 ; add_counter hoard 1, if hand >= 6 | crown, 50 |
| Keepsake Peddler | Unit | 2 | 2/2 | Round Start: If you have 6 or more cards in hand, grant me +2\|+0 this round. | round_start [hand >= 6] -> +2\|+0 (round) self | lantern, 55 |
| Heap of Heirlooms | Unit | 5 | 0/6 | Round Start: My Power becomes the number of cards in your hand. | round_start -> set_stats self power=hand | crown, 45 |
| Rainy-Day Fund | Spell, Slow | 2 | | Draw 2. Reduce the cost of the costliest card in your hand by 1. | draw 2 ; reduce_cost costliest_hand_card 1 | crown, 60 |
| Interest Due | Spell, Fast, enemy | 3 | | Deal damage to an enemy equal to half the cards in your hand (at least 1). | damage chosen {max: [1, {div: [hand, 2]}]} | eye, 50 |

### Starter deck (27)
Corra 2, Pawn Ticket 3, Keepsake Peddler 3, Heap of Heirlooms 2, Rainy-Day Fund 3, Interest Due 2, Scribe 3, Study 2, Seer's Glance 2, Shieldbearer 3, Troll 2.

### Constellation
| Star | Node | Effect |
|---|---|---|
| 1 | Squirrelled Away I | Game Start: Draw 1. |
| 2 | 2 Stars | +2 max Nexus |
| 3 | Squirrelled Away III (replaces 1) | Game Start: Draw 1. Round End: If you have 6 or more cards in hand, heal your Nexus 2. |
| 4 | 4 Stars | Corra cards start with Hero's Mantle (When summoned, draw 1) |
| 5 | 5 Stars | Add a Heap of Heirlooms to the starting deck |
| 6 | Nothing Is Wasted | Round Start: If you have 8 or more cards in hand, reduce the cost of the costliest card in your hand by 2. |
| Bonus | as standard | Wonder: Quick Study power |

### Signature relic
**Pawnbroker's Scale** (epic, Corra only): Game Start: Draw 1 and add 1 Hoard.

### Level rewards
5: add a Rainy-Day Fund. 9: Pawnbroker's Scale. 13: Champion's Crest. 20: your Keepsake Peddlers start with Padded Vest (+0|+2).

**Support cards:** Keepsake Peddler, Pawn Ticket.

### Art
- Base: "a sharp-eyed woman pawnbroker in her forties with copper hair in a messy bun, round spectacles and a waistcoat covered in tiny pinned trinkets, standing behind a counter in a cluttered shop piled to the ceiling with clocks, lamps and keepsakes"
- Ascended: "every keepsake on the shelves glowing faintly like a held promise, a ring of floating trinkets orbiting her raised hand"

### AI and balance
- **AI:** "Hold cards" runs against the AI's habit of spending mana. For the player this is fine. For an enemy using this deck, give it a control personality, and add a rule to skip low-value plays while the hand is 6 to 9. The AI only reads its own hand size, so no hidden information leaks.
- **Balance:** Levelled Corra is up to 9/6 on her attack rounds. Heap of Heirlooms is a 5-mana 0/6 that is 6 to 10 power with a full hand; it is the main threat to watch. Overdrawing obliterates cards, which is the built-in check.
- **Engine:** none. Optional: a `card_burned` (own overdraw) trigger would allow "When your hand is full..." effects later.

---

## 8. Mordaunt Vale, the Dread Shepherd

**Region:** Bleakfold, a moor where the fog moves on its own. **Key:** `mordaunt`. **Unlock:** adventures_won 2.

**Lore:** Some shepherds herd sheep. Mordaunt herds nightmares, walking them across the moor every night so they do not wander into the towns. The towns are grateful, and none of them will let him in.

**Playstyle:** Tempo aggression. **Stun** the enemy's best blocker before combat, then attack with **Fearsome** units that only big units can block. Stuns and Fearsome Nexus strikes add **Dread**.

### Champion cards
| | Base `base:mordaunt` | Levelled `base:mordaunt_2` |
|---|---|---|
| Cost, stats | 4, 3/4, Fearsome | 4, 5/6, Fearsome |
| Text | When summoned: Stun the strongest enemy and add 1 Dread. When an ally with Fearsome strikes the enemy Nexus, add 1 Dread. Level up: 4 Dread. | When I attack: Stun the strongest enemy. When an ally with Fearsome strikes the enemy Nexus, deal 1 more to it. |

```
base:mordaunt    on_summon -> stun strongest_enemy ; add_counter dread 1
                 ally_strikes_nexus [event_unit_has_keyword fearsome] -> add_counter dread 1
                 level_up {counter: dread, at_least: 4, into: base:mordaunt_2}
base:mordaunt_2  on_attack -> stun strongest_enemy
                 ally_strikes_nexus [event_unit_has_keyword fearsome] -> damage enemy_nexus 1
```
Stun removes a unit from combat and stops it blocking this round (combat.gd `can_block`); it clears at Round End. Titanic units ignore Stun.

### Unique cards
| Card | Type | Cost | Stats | Text | Effects | Art |
|---|---|---|---|---|---|---|
| Fog Lamb | Unit | 1 | 2/1 Fearsome | | | skull, 270 |
| Moor Hound | Unit | 3 | 3/2 Fearsome, Quick Attack | | | claw, 265 |
| Shepherd's Crook | Equipment | 2 | +1/+1 | When equipped: Grant the wearer Fearsome. | on_equip -> grant_keyword self fearsome | moon, 275 |
| Fog Lullaby | Spell, Fast, enemy | 2 | | Stun an enemy. Add 1 Dread. | stun chosen ; add_counter dread 1 | moon, 280 |
| Herd the Nightmares | Spell, Slow | 4 | | Stun the strongest enemy. Grant your allies Fearsome this round. | stun strongest_enemy ; grant_keyword all_allies fearsome (round) | eye, 285 |

### Starter deck (26)
Mordaunt 2, Fog Lamb 3, Moor Hound 3, Shepherd's Crook 2, Fog Lullaby 3, Herd the Nightmares 2, Horror 3, Skirmisher 2, Chill 2, Hush 2, Duelist 2.

### Constellation
| Star | Node | Effect |
|---|---|---|
| 1 | Long Night I | Game Start: Create a Fog Lullaby in hand. |
| 2 | 2 Stars | +2 max Nexus |
| 3 | Long Night III (replaces 1) | Game Start: Create a Fog Lullaby in hand. Round Start: Grant your weakest ally Fearsome. |
| 4 | 4 Stars | Mordaunt cards start with Duelist's Ribbon (Challenger) |
| 5 | 5 Stars | Add a Herd the Nightmares to the starting deck |
| 6 | Nothing Sleeps | When an ally with Fearsome strikes the enemy Nexus, draw 1. Twice per round. |
| Bonus | as standard | Wonder: Kindling power |

### Signature relic
**Shepherd's Bell** (epic, Mordaunt only): Round Start: If Mordaunt Vale is on the board, stun the weakest enemy. (`round_start [any: champion_on_board base:mordaunt, champion_on_board base:mordaunt_2] -> stun weakest_enemy`. `champion_on_board` compares exact card ids, or a card's `base` field, which levelled cards do not set today, so list both forms.)

### Level rewards
5: add a Fog Lullaby. 9: Shepherd's Bell. 13: Champion's Crest. 20: your Fog Lambs start with Whetstone (+1|+0).

**Support cards:** Moor Hound, Fog Lullaby.

### Art
- Base: "a tall hollow-cheeked shepherd man in a long tattered grey cloak and a wide-brimmed hat, a crooked black staff hung with small bells, walking across a dark moor while pale fog shaped like sleeping animals drifts around his feet"
- Ascended: "the fog rising into a towering herd of shadowy beasts that follow him, the bells on his staff glowing violet"

### AI and balance
- **AI:** The AI must stun before it declares the attack, not after. Hard AI plans on the clone and will see a blocker removed; Easy and Normal need "cast Stun on the strongest potential blocker when you hold the attack token". As the defender, the AI already respects Fearsome block rules (engine-enforced).
- **Balance:** Stun-lock is the risk. The levelled stun is only on attack (every other round). Shepherd's Bell is the weakest enemy, not the strongest, on purpose. Watch Nothing Sleeps: two draws a round on an aggressive deck.
- **Engine:** none needed. Optional: an `enemy_stunned` trigger and `stuns` counter would let Dread count every stun automatically instead of each card adding it. Separately, `champion_on_board {card}` only matches a levelled form if that card has a `base` field (none do today); the relic lists both ids with `any`, which works now.

---

## 9. Liesl Vantorre, the Dreamloom

**Region:** Loomhaven, a weaving town where cloth is spun at night. **Key:** `liesl`. **Unlock:** none.

**Lore:** Liesl's loom weaves things that were not there the day before. By morning her tapestries have usually walked off the frame. The town has stopped asking where the new neighbours came from.

**Playstyle:** Generation. Create and Conjure cards; Augment units grow each time. Once levelled, every created card is cheaper, so the hand never runs dry. Different from batch 2's spell copying: this makes new cards rather than recasting spells.

### Champion cards
| | Base `base:liesl` | Levelled `base:liesl_2` |
|---|---|---|
| Cost, stats | 2, 1/3, Augment | 2, 3/5, Augment |
| Text | When summoned: Conjure a spell that costs 2 or less. Level up: you have created 6 cards. | When you create a card, reduce its cost by 1 (twice each round). Round Start: Conjure a unit that costs 3 or less. |

```
base:liesl    on_summon -> conjure {card_type: spell, max_cost: 2}
              level_up {counter: cards_created, at_least: 6, into: base:liesl_2}
base:liesl_2  card_created -> reduce_cost newest_hand_card 1   (per_round 2)
              round_start -> conjure {card_type: unit, max_cost: 3}
```
`create_in_hand` appends to the end of the hand, so `newest_hand_card` is always the card just created.

### Unique cards
| Card | Type | Cost | Stats | Text | Effects | Art |
|---|---|---|---|---|---|---|
| Loose Thread | Spell, Burst | 0 | | Create a Spark in hand. | create base:spark | spiral, 300 |
| Pattern Apprentice | Unit | 2 | 2/2 Augment | Round End: Create a Loose Thread in hand. | round_end -> create base:loose_thread | spiral, 310 |
| Dream Weft | Spell, Slow | 2 | | Conjure a unit that costs 4 or less. It costs 1 less. | conjure {card_type: unit, max_cost: 4} ; reduce_cost newest_hand_card 1 | mirror, 305 |
| Tapestry Golem | Unit | 4 | 3/4 Augment | When summoned: Create 2 Loose Threads in hand. | on_summon -> create base:loose_thread count 2 | spiral, 295 |
| Fray the Edges | Spell, Fast, enemy | 3 | | Deal damage to an enemy equal to the cards you have created this battle, at most 5. | damage chosen {min: [5, counter(cards_created)]} | spiral, 320 |

Loose Thread costs 0 and creates a 1-mana Spark: two cards created per thread, no loop (each step needs a play).

### Starter deck (27)
Liesl 2, Loose Thread 3, Pattern Apprentice 3, Dream Weft 3, Tapestry Golem 2, Fray the Edges 2, Echo Novice 3, Tinker Apprentice 3, Wild Conjuring 2, Spark 2, Shieldbearer 2.

### Constellation
| Star | Node | Effect |
|---|---|---|
| 1 | Night Weaving I | Game Start: Create a Loose Thread in hand. |
| 2 | 2 Stars | +2 max Nexus |
| 3 | Night Weaving III (replaces 1) | Game Start: Conjure a spell that costs 2 or less. The first time you create a card each round, grant your strongest ally +1\|+0. |
| 4 | 4 Stars | Liesl cards start with Gale Boots (Elusive) |
| 5 | 5 Stars | Add a Dream Weft to the starting deck |
| 6 | Waking Dream | Round End: Create a random one of Loose Thread, Dream Weft or Tapestry Golem in hand. (`choose_random`) |
| Bonus | as standard | Wonder: Ember power |

### Signature relic
**Silver Shuttle** (epic, Liesl only): Game Start: Create a Dream Weft in hand.

### Level rewards
5: add a Pattern Apprentice. 9: Silver Shuttle. 13: Champion's Crest. 20: your Dream Wefts start with Insight Rune (also draw 1).

**Support cards:** Pattern Apprentice, Loose Thread.

### Art
- Base: "a dreamy young woman weaver with long dark braids threaded with silver, an indigo smock dusted with lint, working a huge wooden loom at night where the half-finished tapestry shows creatures stepping out of the cloth"
- Ascended: "the tapestry fully alive, woven beasts and figures leaping from the loom in ribbons of silver thread, moonlight pouring through the workshop windows"

### AI and balance
- **AI:** Conjure already has an AI pick rule (strongest card it can play next round). Liesl's own Round Start Conjure is a choice that pauses the effect list, which the engine and AI handle.
- **Balance:** Card-flood risk with Augment: each created card is +1|+0 on every Augment ally. Watch Tapestry Golem plus Loose Threads (4 created cards, +4 to each Augment unit over a round). If sims show runaway Augment, drop Pattern Apprentice's Augment.
- **Engine:** none.

---

## 10. Oswin Drownbell, Bell-Warden of Brinechapel

**Region:** Brinechapel, an abbey the sea swallowed. **Key:** `oswin`. **Unlock:** adventures_won 3.

**Lore:** When the sea rose over Brinechapel abbey, Oswin stayed in the tower and kept ringing the bell. He is still ringing it. Ships in fog hear it from somewhere under the water, and they turn for home.

**Playstyle:** Self-mill. Toss cards from the bottom of your own deck. Once 15 or fewer cards are left, every **Deep** unit gets +3|+3, and Oswin levels after 12 tossed cards. Every Toss is guarded so it never tosses your deck below 8 cards, which keeps deck-out a choice rather than an accident.

**Safe Toss:** `toss n, if deck > 8`. Toss already skips champion cards.

### Champion cards
| | Base `base:oswin` | Levelled `base:oswin_2` |
|---|---|---|
| Cost, stats | 3, 2/4 | 3, 4/5, Deep |
| Text | When summoned and Round Start: Toss 2. Level up: you have Tossed 12 cards. | Round Start: Toss 2. When I attack: Grant your other allies +2\|+0 this round. |

```
base:oswin    on_summon -> toss 2, if deck > 8
              round_start -> toss 2, if deck > 8
              level_up {counter: cards_tossed, at_least: 12, into: base:oswin_2}
base:oswin_2  round_start -> toss 2, if deck > 8
              on_attack -> +2|+0 (round) other_allies
```

### Unique cards
| Card | Type | Cost | Stats | Text | Effects | Art |
|---|---|---|---|---|---|---|
| Tide-Cell Novice | Unit | 1 | 1/2 | When summoned: Toss 2. | on_summon -> toss 2, if deck > 8 | wave, 205 |
| Drowned Choir | Unit | 4 | 3/3 Deep | When summoned: Toss 3. | on_summon -> toss 3, if deck > 8 | lantern, 195 |
| Sunken Toll | Spell, Fast, enemy | 2 | | Deal 2 to an enemy. If you have 15 or fewer cards in your deck, deal 4 instead. | damage chosen 2, if deck > 15 ; damage chosen 4, if deck <= 15 | wave, 215 |
| Barnacled Abbot | Unit | 6 | 5/5 Deep | When summoned: Toss 4. | on_summon -> toss 4, if deck > 8 | maw, 190 |
| Low Tide Prayer | Spell, Slow | 3 | | Grant all allies +1\|+1. If you have 15 or fewer cards in your deck, +2\|+2 instead. | +1\|+1 all_allies, if deck > 15 ; +2\|+2 all_allies, if deck <= 15 | wave, 200 |

### Starter deck (27)
Oswin 2, Tide-Cell Novice 3, Drowned Choir 3, Sunken Toll 3, Barnacled Abbot 2, Low Tide Prayer 2, Abyss Lurker 3, Clear the Clutter 3, Shieldbearer 2, Troll 2, Scribe 2.

### Constellation
| Star | Node | Effect |
|---|---|---|
| 1 | Bell Below I | Game Start: Toss 3. |
| 2 | 2 Stars | +2 max Nexus |
| 3 | Bell Below III (replaces 1) | Game Start: Toss 4. Round Start: If you have 15 or fewer cards in your deck, grant your strongest ally +1\|+1. |
| 4 | 4 Stars | Oswin cards start with Ram Plating (Overwhelm) |
| 5 | 5 Stars | Add a Barnacled Abbot to the starting deck |
| 6 | The Tide Keeps Time | Round End: If you have 5 or fewer cards in your deck, shuffle 3 Tide-Cell Novices into it. (`shuffle_into_deck base:tidecell_novice count 3`) |
| Bonus | as standard | Wonder: Thick Hide power |

### Signature relic
**Cracked Abbey Bell** (epic, Oswin only): Game Start: Toss 4 and draw 1.

### Level rewards
5: add a Drowned Choir. 9: Cracked Abbey Bell. 13: Champion's Crest. 20: your Abyss Lurkers start with Padded Vest (+0|+2).

**Support cards:** Tide-Cell Novice, Drowned Choir.

### Art
- Base: "an old monk with a long white beard tangled with seaweed, a barnacle-crusted brown habit, gripping a thick bell rope in a flooded stone bell tower, green underwater light and drifting bubbles all around"
- Ascended: "a huge bronze bell swinging in the deep water above him, rings of pale green light spreading through the sea, shadowy ships turning overhead"

### AI and balance
- **AI:** Toss has no target, so the AI only needs to value "deck size <= 15" as worth +3|+3 per Deep ally. The deck > 8 guard means the AI never decks itself through Toss.
- **Balance:** With a 27-card deck Deep turns on around round 4. Level-up at 12 tossed lands around round 4 to 5. Deck-out is still possible in long fights (draws continue), which is why the 6-star power refills the deck. Watch Barnacled Abbot: 8/8 for 6 once Deep is on.
- **Engine:** none.

---

## Engine work summary

All ten designs can be built with the 0.30 engine. Nothing below is required; each item is an optional improvement the design names.

| Item | Used by | Size | What |
|---|---|---|---|
| Lifesteal and drain fire `you_heal` | Maren | Small | Call `healed(p, -1)` when `_lifesteal` or `drain` actually restores Nexus health |
| Target `weakest_other_ally` | Anselm (optional levelled text) | Small | `weakest_ally` without the source unit. Add to effects.gd, the schema and vocabulary.gd |
| Trigger `enemy_stunned` and counter `stuns` | Mordaunt | Small | Like `enemy_frostbitten`; lets Dread count every stun |
| `champion_on_board` matches levelled forms | Mordaunt relic | Small | It already reads a card's `base` field; set `base` on levelled champion cards (or keep using `any` with both ids) |
| Condition `first_card_this_round` | Ilse | Sugar | Same as `compare counter(cards_played_round) == 1`, easier in the studio |
| Trigger for your own overdraw | Corra (future) | Small | Mirror of `enemy_overdraws` |

AI work that would make these decks play well in the hands of the AI (all in the AI's scoring, none in the rules):
- Value `gain_gem` early in the game (Kettu).
- Do not heal undamaged targets (Maren).
- Recall your own ally when it can be replayed for value (Anselm).
- Prefer a First Light card as the first play each round (Ilse).
- Cast Stun on the best blocker before attacking (Mordaunt).
- Treat Toll as a cost in Nexus and skip it when facing lethal (Hollis).
- Hold cards at 6 to 9 in hand (Corra).

## Implementation plan

1. Pick a batch (2 to 4 champions keeps a PR reviewable).
2. Write `tools/roster_batch6.py` from roster_batch5.py, but have it write fragment files (`content/base/cards/roster_batch6.json`, `champions/`, `powers/`, `relics/`, `decks/`, `constellations/`) as CLAUDE.md asks, instead of appending to the big files. Extend the `champion()` helper so star 4 can carry `items` and star 5 a card, as in this document.
3. Add the uniques to every adventure's card pool, and the champions to every adventure's `champions` list.
4. Tests (new block at the end of run_tests.gd): one per champion for the level-up path and one per new interaction, especially: Ilse's First Light counter, Hollis's Toll never killing its own player, Oswin's deck > 8 guard, Anselm recalling a levelled form, Liesl's cost reduction hitting the created card.
5. Run the batch simulator against the existing roster and tune numbers (the JSON wins after tuning, as with earlier batches).
6. Rebuild the art list and generate pictures with `generate_art.py --backend openai`, then shrink to display size. Per champion: 2 champion pictures, 5 cards, 1 relic and 1 item icon if new (about 8 to 9 pictures each).

## Worked JSON example: Garrow Thane

The exact content shape for one champion, so the batch script has a target. Ids follow the `base:` convention.

```json
{"id": "base:garrow", "name": "Garrow Thane", "type": "unit", "cost": 4, "power": 4, "health": 5,
 "keywords": [], "champion": true, "art": {"motif": "banner", "hue": 30},
 "text": "Round Start: If I'm your only ally, grant me +1|+1 and add 1 Vigil. When I block while I'm your only ally, add 1 Vigil. Level up: 3 Vigil.",
 "abilities": [
   {"trigger": "round_start",
    "conditions": [{"type": "compare", "left": {"count": "allies"}, "op": "==", "right": 1}],
    "effects": [{"op": "buff", "target": "self", "power": 1, "health": 1, "duration": "permanent"},
                {"op": "add_counter", "counter": "vigil", "amount": 1}]},
   {"trigger": "on_block",
    "conditions": [{"type": "compare", "left": {"count": "allies"}, "op": "==", "right": 1}],
    "effects": [{"op": "add_counter", "counter": "vigil", "amount": 1}]}],
 "level_up": {"counter": "vigil", "at_least": 3, "into": "base:garrow_2"}}
```

```json
{"id": "base:garrow_2", "name": "Garrow, the Pass Unbroken", "type": "unit", "cost": 4, "power": 7, "health": 8,
 "keywords": ["tough", "overwhelm"], "champion": true, "token": true, "art": {"motif": "banner", "hue": 30},
 "text": "Round Start: If I'm your only ally, grant me +2|+0 and Barrier this round. When I attack while I'm your only ally, draw 1.",
 "abilities": [
   {"trigger": "round_start",
    "conditions": [{"type": "compare", "left": {"count": "allies"}, "op": "==", "right": 1}],
    "effects": [{"op": "buff", "target": "self", "power": 2, "health": 0, "duration": "round"},
                {"op": "grant_keyword", "target": "self", "keyword": "barrier", "duration": "round"}]},
   {"trigger": "on_attack",
    "conditions": [{"type": "compare", "left": {"count": "allies"}, "op": "==", "right": 1}],
    "effects": [{"op": "draw", "amount": 1}]}]}
```

```json
{"id": "base:cairn_oath", "name": "Cairn Oath", "type": "spell", "cost": 2, "speed": "burst", "target": "ally_unit",
 "text": "Grant an ally +2|+2 this round. If it's your only ally, grant it permanently instead.",
 "art": {"motif": "banner", "hue": 35},
 "effects": [
   {"op": "buff", "target": "chosen", "power": 2, "health": 2, "duration": "round",
    "conditions": [{"type": "compare", "left": {"count": "allies"}, "op": "!=", "right": 1}]},
   {"op": "buff", "target": "chosen", "power": 2, "health": 2, "duration": "permanent",
    "conditions": [{"type": "compare", "left": {"count": "allies"}, "op": "==", "right": 1}]}]}
```

```json
{"id": "base:star_garrow_6", "name": "The Pass Holds", "rarity": "legendary", "kind": "star_power", "champion": "base:champ_garrow",
 "text": "Round End: If you have exactly 1 ally, heal it fully, grant it +1|+1 and heal your Nexus 2.",
 "abilities": [{"trigger": "round_end",
   "conditions": [{"type": "compare", "left": {"count": "allies"}, "op": "==", "right": 1}],
   "effects": [{"op": "heal", "target": "strongest_ally", "amount": 99},
               {"op": "buff", "target": "strongest_ally", "power": 1, "health": 1, "duration": "permanent"},
               {"op": "heal", "target": "own_nexus", "amount": 2}]}]}
```
