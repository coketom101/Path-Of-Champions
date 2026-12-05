# Effect engine
Ability = TRIGGER -> CONDITIONS -> EFFECTS (each with TARGET, own conditions and values) -> RESTRICTION.
Cards, equipment, landmarks, adventure powers and relics all use the same format and run through `src/engine/effects.gd`.
Content is never executed as code: values are small JSON expressions with a fixed vocabulary.

## Triggers
- A unit's own (and its equipment's): on_play, on_summon, on_attack, on_strike, on_nexus_strike, on_kill, on_death, on_survive_damage, on_equip, round_start, round_end.
- Landmarks: on_play, on_summon, on_countdown, on_death, round_start, round_end.
- Side-wide (reach that side's units, landmarks, powers and relics): ally_summoned, ally_dies (event_card set; the unit is gone), ally_kills, ally_attacks, ally_strikes_nexus, ally_survives_damage, ally_equipped, ally_countdown_completes, spell_cast (event_card = the spell), champion_levels_up, enemy_dies (0.12; event_card and event_keywords are a snapshot of the dead unit, so keyword conditions still work after it is gone).
- Powers and relics only: game_start, round_start, round_end.
- Added in 0.15:
  - Unit's own: on_block (event_unit = the attacker it blocks), on_damaged (any damage taken, even lethal), on_support (Support keyword; event_unit = the ally to its right).
  - Side-wide: ally_blocks, you_heal (a heal effect healed something of yours; event_unit or -1 for the Nexus), card_drawn (not the opening hand or mulligan), card_discarded, card_created (Create, copies, Conjure), ally_forged, foreseen, landmark_destroyed, enemy_frostbitten.
- Added in 0.23 (side-wide): card_played (you played a card; event_card, event_unit = the unit it put on the board or -1), enemy_plays (your opponent played a card, same info), enemy_draws (your opponent drew a card, not opening hands), enemy_overdraws (your opponent drew with a full hand).
- Added in 0.17: nexus_half (powers and relics of the side whose Nexus first drops to half its maximum or less; once per battle). Use it for boss phases.

## Conditions
damage_is_noncombat, event_unit_is_champion, event_unit_has_keyword {keyword}, event_is_other (event unit is not the ability's source),
event_card_is {card}, event_card_type {card_type}, event_card_subtype {subtype} (0.12), event_unit_survives, source_is_champion, champion_on_board {card?},
event_unit_is_ally (0.23), compare {left, op, right} (values), counter_at_least {counter, value, scope?}, round_at_least {value}, chance {percent},
not {condition}, any {conditions}, took_path {path} (a champion on your side levelled up along that path this battle).

## Targets
chosen, self, event_unit, all_allies, other_allies, all_enemies, all_units, all_equipped_allies, random_ally, random_enemy,
strongest_ally, weakest_ally, strongest_enemy, weakest_enemy (by power; ties go to the earliest played), own_nexus, enemy_nexus,
all_ally_landmarks, all_enemy_landmarks, ally_champions (0.12; your champions on the board).
Multi-target spells: a spell with a card field `targets` (2 or 3 target kinds, e.g. ["ally_unit", "enemy_unit"]) picks that many
different targets in order. Effects name them chosen (first), chosen2, chosen3 or all_chosen (every pick still there). The play
action carries `targets` (a list of uids, `target` is the first). As the spell resolves each pick is checked on its own: a pick
that is gone or blocked by SpellShield drops out, and the spell fizzles only when none is left. legal_actions lists at most
MAX_TARGET_COMBOS (36) plays per card; the AI scores each pick with the effects aimed at it.
Six-star rework: frostbitten_enemies, stunned_enemies (each enemy with that status right now; Frostbite and Stun last until Round End, so a round_end ability still sees them), attacking_allies (your units in the current attack; empty when you are not attacking).

## Ops
- Damage and healing: damage, heal, drain (unit or Nexus targets).
- Stats and keywords: buff {power, health, duration round|permanent}, set_stats, grant_keyword, remove_keyword, silence.
- Control: frostbite, stun, kill, recall (to owner's hand), obliterate (no death triggers), transform {card}.
- Cards: draw, create, create_copy (copy of target into your hand), summon {count}, revive {count} (newest dead allies first), shuffle_into_deck, mill {side}.
- Resources: rally, refill_mana, gain_gem, gain_spell_mana.
- Landmarks: advance_countdown, destroy_landmark.
- Hand (0.15): reduce_cost {cards, amount}, buff_hand {cards, power, health} (units only), give_item {cards, item}. `cards` picks from your hand: hand, hand_units, hand_spells, hand_champions, random_hand_card, newest_hand_card, costliest_hand_card.
- Discard and deck (0.15): discard {amount, pick cheapest|costliest|random}, toss {amount} (obliterates non-champion cards from the bottom of your deck).
- Forge (0.15): forge {target, amount}: the unit's equipment gets +amount|+0 (it stays with that equipment while equipped); a unit with no equipment gets +amount|+0 itself.
- Spell copies (0.15): copy_spell, used on a spell_cast trigger: casts the same spell again on the same target. A copy is not a cast (no spell_cast, no spells_cast count) and can't copy itself, so copies never chain.
- Copies in hand (expansion batch 2): copy_to_hand {count?, amount?}, used on a trigger with an event card (spell_cast, card_played, card_discarded, ...): creates copies of that card in your hand, with its items but without its hand changes; amount makes the copies cost that much less. on_kill carries the killed unit's card as its event card (Worlds Beyond's Seal keyword: on_kill -> copy_to_hand).
- Choices (0.15): foresee {amount} looks at the top cards of your deck and lets you put one on top; conjure {card_type?, subtype?, max_cost?} offers 3 different collectible cards (no champions, tokens or levelled forms) and creates the one you pick. See "Choices" below.
- 0.23: draw {amount, side "enemy" (your opponent draws), card (draw that card from your deck, nothing if there is none)}; reduce_cost {card (only that card), deck true (copies still in your deck change too, for this battle)}; gain_power {power_id, unique} gives your side a power or relic for the rest of the battle; lose_power {power_id?} removes one copy (default: the power whose ability is running).
- Counters: add_counter {counter, amount, scope game|adventure}. A champion's level_up may name any counter (built-in or custom, e.g. "ascension"), so custom resources like Rage or Pride can drive level-ups.

## Card items (0.13)
Items (content/base/items.json) attach to a card in a deck. A card with items is a derived card whose id is the base id plus each item id joined by "@" (base:recruit@base:item_whetstone); CardDB.materialize builds it from the base card: stats, cost and countdown change, keywords are added, item abilities are appended (units, equipment, landmarks), and for spells the item's effects are appended (cast_again repeats the spell's own effects first). Derived cards run through the same engine as any card. A champion's level_up points at the levelled form with the same items, so items survive level-ups. Up to 3 items per card; the same item only once.

## Hand changes (0.15)
A card in hand whose cost or stats changed is a derived card too: its id gets "~c<cost>,p<power>,h<health>" (base:colossus~c-2,p0,h0). CardDB.with_mods builds it; base_of and items_on read through it, and pickers never list it. When the card is played, a unit keeps the stat changes as its own stats and goes on the board as the plain card; other cards drop the changes. Changes do not carry over between battles.

## Choices (0.15)
Foresee and Conjure ask a player to choose. The engine stores the choice in `choices`; until it is answered only that player can act, with {"type": "choose", "player", "index"} (the other side has no legal actions, and other actions are refused). The rest of the effect list that asked waits and runs after the choice (Seer's Glance: Foresee 3, then draw 1 draws the chosen card). Other queued triggers carry on meanwhile. Priority goes to the chooser and returns to whoever had it. Choices are recorded in the action history, so replays reproduce them. The AI picks the strongest card it can play next round.

## Level-up chains (0.12)
A levelled form may have its own level_up. After every action the engine levels each champion as many forms as its counters allow (at most 6 steps, so a chain that loops back cannot spin). Kaito, Specimen V, Grask and Vel'Zhar use 3-4 forms. Since the second level-ups (tools/level3_forms.py) every champion that levels has at least three forms; counters are cumulative for the battle, so the second condition is a bigger number of the same counter or a new counter the levelled form keeps adding.

## Branching level-ups (level_paths)
A champion card may have `level_paths` instead of `level_up`: a list of paths, each `{id, name?, text?, counter, at_least, into, requires_power?, conditions?}`.
- The first path whose counter is reached wins (Corvin: 4 allies die -> Lord of the Fen, 4 enemies die -> the Ferryman).
- When several paths finish together, the owner chooses: a choice of kind "path" (options are the forms, plus `uid` and `paths` ids), answered with the usual "choose" action. Paths that share a counter and number always ask, so that is how "pick a form at level-up" is written (Kael).
- `requires_power`: the path is open only while the side has that power, so a constellation star (or a relic) can unlock a path (Rhoswen's Lantern Saint needs her 3-star power). `conditions`: effect-engine conditions checked with the champion as source and event unit.
- A path's form can level up again, with level_up or its own level_paths (Rhoswen -> the Unfallen -> Dawnwarden or Lantern Saint).
- The path taken is kept on the unit (`paths`) and the side (`players[p].paths`); the condition `took_path {path}` lets star powers, relics and cards react to it (Corvin's 6-star power). The champion_levels_up event and the level_up fx entry carry `path` (fx also `from` and `path_name`, for the card flip).
- AI: AIPlayer.path_score rates each form from its card data and personality; Hard also plays each pick on a copy and keeps the best position. Items on the champion carry over to every path's form. Sandbox level-up takes an optional `path`.

## Built-in statuses
Corrupted (keyword, 0.12): at Round Start, after the draw, each Corrupted unit takes 1 damage. Usually granted to enemies with grant_keyword; the AI values it on enemies and never puts it on its own units.
- Flow: repeat {times, effects} (capped at 20), sequence {effects}, choose_random {options: [[effects], ...]}.
- Victory: win_game {reason}.

## Values
Anywhere a number is expected (amount, power, health, count, times, compare sides) you can write an expression:
```json
5
{"counter": "vow_kills"}                      // this battle; built-in counters: cards_played, cards_played_round, enemy_cards_played, enemy_cards_played_round (the _round ones reset at Round Start; 0.23), ally_kills, allies_survived_damage, allies_equipped, countdowns_completed, spells_cast, allies_died, nexus_strikes, enemies_died, cards_drawn, cards_discarded, cards_created, cards_tossed, forges, foresees, blocks
{"counter": "blood_tithes", "scope": "adventure"}   // kept across battles in an adventure (also: encounters_won)
{"count": "allies"}                           // allies, enemies, hand, deck, enemy_deck, landmarks, equipped_allies, dead_allies, spell_mana, mana, gems, attackers (your units in the current attack), enemy_hand (cards in the enemy's hand; the count is public, never which cards)
{"stat": "health", "of": "chosen"}            // power or health of a target
{"round": true}   {"nexus": "own"}   {"random": [1, 3]}
{"event_cost": true}                          // cost of the event card (discarded, played, cast or created card); 0 without one
{"add": [2, {"counter": "shards_detonated"}]}  // also mul, sub, div (whole numbers), min, max
```
Example: "Deal damage equal to half the enemy's Health, at least 1":
`{"op":"damage","target":"chosen","amount":{"max":[1,{"div":[{"stat":"health","of":"chosen"},2]}]}}`

## Restrictions
`restriction`: per_round, per_game, per_adventure. Round and game limits are tracked per source (each unit separately);
adventure limits per card/power/relic id, stored in the run.

## Keywords with rules in the engine
challenger, vulnerable, overwhelm, quick_attack, double_attack, tough, barrier, spellshield, regeneration, lifesteal, elusive,
fearsome, ephemeral, fury, scout (simplified), immobile, cant_block, deep, attune, hallowed, impact, fated, corrupted. last_breath is a label.
Added in 0.15 (our own rules, not official ones):
- formidable: strikes with Health instead of Power.
- titanic: can't be Stunned or Frostbitten, and Challenger or Vulnerable can't pull it.
- brash: only units with 3+ Health can block it.
- deathless: the first time it would die, it stays at 1 Health and loses Deathless.
- spirit: can block Elusive units.
- gloom: +2|+0 while its owner's Nexus has 10 or less.
- augment: +1|+0 each time its owner creates a card.
- evolve: +2|+2 once its owner's other allies together have 6+ different keywords.
- lurk: +1|+0 in hand each time its owner attacks.
- support: when attacking, runs its on_support abilities on the ally attacking to its right.
Keyword texts are our own wording (content/base/keywords.json).

## Keywords batch 1 (stacking, champion keywords, steal, recruit, volley)
Our own keywords and rules (names, rules and wording are original):
- Stacking keywords (keywords.json `"stacking": true`) have a count on the unit, shown as "Sunder 3". Counts live in `u["stacks"]`; a card prints them with `"stacks": {"sunder": 2}` (a stacking keyword in `keywords` alone is 1 stack). A permanent `grant_keyword` adds stacks (`amount`, default 1); a temporary or equipment grant adds one while it lasts. Silence clears stacks; transform takes the new card's. `stat_per_stack` ({power, health}) gives stats per stack; `harmful` marks curses that `cleanse` removes; `ai_value` is what the AI thinks one keyword (or stack) is worth.
- sunder N: when it strikes while attacking (a blocker or the Nexus), deal N to the enemy Nexus (data abilities).
- bloom N: Round Start: +N|+N for good (data ability).
- wither N (harmful): Round Start: loses N Power and N Health for good (engine, after Corrupted).
- ember N: when it attacks, spends all Ember for +N|+0 this round (data: spend_stacks).
- brood N: when it dies, summons N base:broodling (data: Last Breath reads the stacks the unit had through ctx source_stacks).
- oathbound: when one of your champions attacks, joins the attack (engine, in _attack).
- rivalry: when summoned (and at Round Start if it has none, and when it levels up) marks the enemy with the most Power as its Rival (`u["rival"]`); strikes on its Rival deal double; when the Rival dies it gets +1|+1 (counter rivals_defeated, trigger on_rival_defeated) and marks a new one. A Rival that changes sides stops being a Rival.
- legacy: at Round End and when the battle ends, the card remembers the Power and Health the unit has above its printed stats (best seen, capped at +10 each, `Combat.LEGACY_CAP`) in `persist.legacy[base card id]`; copies summoned later in the adventure start with it.
- pickpocket: when it strikes the enemy Nexus, steal_card from the top of the enemy deck (data).
- muster: when summoned, recruit the first unit in your deck costing less than it (data: max_cost = {"sub": [{"stat": "cost", "of": "self"}, 1]}).
New ops: add_stacks {target, keyword, amount} (negative removes), spend_stacks {target, keyword, effects, always?} (removes all, then runs effects once per unit with `{"spent": true}` = the number spent), cleanse {target} (harmful keywords and their stacks, Frostbite, Stun), steal_unit {target} (Seize: take control, if you have room), steal_card {from deck|hand, amount} (Filch), recruit {count, max_cost?, subtype?} (summon the first fitting unit from your deck), volley {count, card?, power?} (summon Ephemeral attacking blades, default base:volley_blade; during your attack they join it, in your main phase they make a free attack that keeps the token, otherwise they just stay until Round End).

capture {target, holder?} (holder default self): the holder takes the target off the board and keeps it in `u["captured"]`
(a full unit dict, so it comes back as it was, minus Frostbite and Stun). When the holder dies, is recalled or obliterated the
captured units go back to their owners' boards (lost if that board is full). Counter units_captured; trigger you_capture
(event_unit = the holder). A spell captures with two picks: `{"op": "capture", "target": "chosen2", "holder": "chosen"}`.
Champion spells: card field champion_spell_of names a champion card. Playing the spell moves a copy of that champion (any of
its forms) from your deck to the top, or, when there is none in your deck, hand or board, shuffles one into the deck.
New values: `{"stacks": kw, "of": target}` (default self), `{"spent": true}`, `{"stat": "cost", "of": target}`. New conditions: source_is_attacking, event_unit_has_stacks {keyword, value}. New triggers: you_steal, on_rival_defeated, ally_gains_stacks. New counters: cards_stolen, units_stolen, recruited, volley_units, rivals_defeated, stacks_added.
`python tools/keyword_audit.py` reports keyword counts and card coverage against the target (60-75 keywords, 60-70% of units).

## Keywords batch 2 (champion keywords and more)
Original names and rules. Data keywords (keyword abilities): herald (when summoned, draw a champion from your deck: draw {champion: true}), echo_of_legend (+2|+2 when one of your champions levels up), mantle (when an allied champion dies, take its keywords and stacks with op inherit, and +1|+1), warcry (+1|+1 this round when one of your champions attacks), afterimage (when it dies, summon_copy {ephemeral, without: afterimage}), undertow (when it blocks a unit with less Power, recall it), grudge (+1|+0 when another ally dies), momentum (+1|+0 for good when it attacks), thorns N (stacking; on_struck: deal N to the striker), martyr (when it dies, champions +2|+2), scavenger (+1|+1 when an enemy dies), omen (when summoned, Foresee 2), spellbound (+1|+0 this round when you cast a spell), inspire (when summoned, champions +1|+1).
Count keywords (keywords.json `stat_from_count` {count, minus, power, health}: +power|+health per counted thing beyond `minus`): brimming (+1|+0 per card in hand beyond 3), ascendant (+2|+2 per champion level-up this battle, count "levelups").
New: ops summon_copy {ephemeral?, without?} (a copy of the event card) and inherit {target} (keywords and stacks of the unit that died; ally_dies/enemy_dies carry event_keywords and event_stacks); trigger on_struck (event_unit = the striker); condition event_card_is_champion; count levelups and counter champion_levelups; on_death abilities get event_card (the dying card).

## Target filter: with_keyword
Targeted ops damage, heal, buff and grant_keyword take an optional `with_keyword` (a keyword id): of the units the target picks, only those with that keyword are affected, so `{"op": "buff", "target": "all_allies", "with_keyword": "legacy", ...}` reads "Grant all allies with Legacy +1|+1". Granting Rivalry marks a Rival straight away (otherwise only on summon and at Round Start).

## Pack keywords (0.23)
A pack keyword can carry abilities. Every unit with that keyword runs them like its own card's abilities (limits are kept per unit and keyword), so keywords granted by effects bring their abilities along.

## Power Fantasy scaling
`damage`, `heal`, `drain` and `forge` amounts and `buff`/`buff_hand` Power and Health go through `Combat.effect_amount(player, n, ctx)`, which applies the side's Power Fantasy `effects` multiplier (and `power_effects` when the ability comes from a power or relic). Other numbers (draws, mana, counts, mill) are never scaled. Summoned units, level-ups and transforms use `Combat.stat_mult`. See src/engine/power_fantasy.gd and CONTENT_SCHEMA.md.

## Safety
More than `max_effect_steps` (500) chained triggers stops resolution and sets `error`. Expressions and nesting are depth-limited (8).
Unknown ops, targets, conditions or expressions set `error` instead of crashing. The schema and validator reject them before play.

## Not yet
"Everywhere" effects. (Cost changes for cards in the deck arrived in 0.23 for named cards.)

## Graft (expansion 1, Sola)
Op `graft {target, into}`: fuses one of your units into another. `target` is the donor (default `chosen`); `into` is the receiver (default `strongest_other_ally`). The donor is obliterated (no Last Breath, no death triggers; its equipment goes back to hand). The receiver keeps the donor's current Power and Health (damage taken off) as a permanent buff, and its keywords and stacks for good, except Ephemeral and equipment keywords. With no receiver nothing happens. Each graft adds 1 to the built-in counter `grafts` and fires `ally_grafted` (event_unit = the receiver).
New targets `strongest_other_ally` and `weakest_other_ally`: your units other than the source, the chosen target and (inside a graft) the donor.
`choose_random` takes `only_valid: true` to pick only among options whose first effect's conditions pass (Nim's Finished Thought picks a keyword it has learned).
Op `gain_gold {amount}`: adventure gold, kept in the adventure counter `gold_won` and paid by AdventureRun.finish_combat only when you win the battle (a loss drops it). Counts `gold_gained` this battle. Outside adventures it does nothing lasting.
Built-in counters `attacks` and `attacks_round` (attack declarations; the _round one resets at Round Start).

## Item rarity: Outfit, Hone and Talismans (expansion 1 batch 4, Gilda and Peregrine)
Code: src/engine/item_rarity.gd (no UI; random picks use the engine rng).
- Ladder items: a card item with `ladder` (a name its four versions share) and `upgrades_to` (the next rarity's item id). Four ladders ship in Expansion 1 (Whetstone, Gambeson, Spurs, Lantern).
- Op `outfit {target, rarity}`: gives each target unit on the board a random ladder item of that rarity (default common) that it holds no version of yet. The unit's card becomes the derived `card@item` id, so item stats, keywords and abilities work as usual; buffs, damage, granted keywords and stacks stay. A card holds 3 items at most.
- Op `hone {target (default all_allies), amount, each, all_items}`: each step swaps one item for its `upgrades_to`. Default: the single lowest-rarity item among the targets; `each`: every target gets its own steps; `all_items`: every item on every target goes up each step. Each hone adds 1 to counter `hones` and fires `ally_honed` (event_unit, `rarity` = the new rarity 0-3).
- Count `fine_items`: epic and legendary items on your units.
- Kept for the adventure: at Round End and at the end of the battle the best ladder item each card wears is stored in the player's persist `outfit`; after a won adventure battle AdventureRun puts it on one copy of that card in the deck (or raises that copy's lower version). A lower version never replaces a higher one.
- Talismans: a card with `talisman: true` drawn while you have an ally on board is used at once (its effects run, free) and you draw again; with no ally it stays in hand as a normal 0-cost spell. Opening hands and mulligans skip them (they go to the bottom). Counter `talismans_drawn`.
- Op `talisman {count, luck}`: rolls a rarity (weights 60/25/12/3 for common/rare/epic/legendary; each Luck point moves 10 of common's weight up, half to rare, 30% to epic, the rest to legendary) and grants an ally +1|+1 and 1 keyword, +2|+2 and 1, +3|+3 and 2, or +4|+4, 3 keywords and Barrier this round. Allies whose card has `talisman_magnet` are picked first, then random ones. Card field `talisman_bonus` raises the roll on that unit. Player counters change it: `luck`, `talisman_rolls` (extra rolls, the best kept), `talisman_targets` (more allies), `talisman_pity` (every Nth Talisman is at least epic), `talisman_legend_all` (a legendary also blesses every other ally). Each landing adds 1 to `talismans` and fires `talisman_rolled` (event_unit, `rarity` 0-3).
- Condition `event_rarity_at_least {rarity}`: the Hone or Talisman reached that rarity.

## Sides: Fickle and Reflect (expansion 1 batch 5)
- Keyword `fickle`: at Round Start (before Round Start abilities) each Fickle unit whose side has more units than the other crosses over (Combat.switch_side), loses Fickle (it defects once) and fires `ally_joins` (event_unit) for its new side, which also counts `units_joined`. A side with a unit whose card has `fickle_anchor: true` keeps its own Fickle units.
- Op `summon` param `side`: "own" (default), "enemy" (a gift on the opponent's board) or "fewer" (the side with fewer units; ties go to you).
- Keyword `reflect` (on_summon ability) and op `reflect {target}`: the unit casts a Reflection (card base:reflection) onto the enemy's board with its current Power, 1 Health, no abilities and Vulnerable. A Reflection never reflects. When it dies (Combat._shatter) the original, if still on its side, gains the Power and Health it had when the Reflection was cast, its owner draws 1, counts `reflections_shattered` and fires `reflection_shatters` (event_unit: the original). Player counter `small_reflections` > 0 casts them with 1 Power too (same payout).
- Target `enemy_reflections`: your Reflections on the enemy's board.

## Din and Gambit (expansion 1 batch 6)
- Din: a shared meter, `Combat.din` (-1 until something stirs the Wyrm; in CLONE_FIELDS). Once stirred, every card played adds its cost plus its `clamour` field (Hushed cards add 0; `Combat.din_of`). When a played card brings it to 20 (DIN_WAKE) the Wyrm wakes on that card's player: 6 damage to their Nexus (plus the other side's counter `wyrm_bite`), their two strongest units are Stunned, the Din restarts at the larger `din_restart` counter (default 0), the other side counts `wyrm_feasts` and fires `wyrm_wakes_on_enemy`. Op `din {amount, at_least}` stirs it and moves it, but effects stop at 19: only a played card wakes the Wyrm. Count `din`. The AI takes 8 off a play that would wake the Wyrm on itself (`Combat.din_wakes`).
- Gambit: op `gambit {pay: [effects]}` asks its player to choose one of four call cards (base:call_attack, call_spell, call_unit, call_quiet; choice kind "gambit"). The call is kept in `players[p]["gambits"]` with a snapshot of the enemy's counters `attacks`, `spells_cast`, `units_played` (new, counted in _note_play) and `cards_played`. At Round End each call that came true (Quiet: no card and no attack) runs `pay` with the Gambit's source unit, adds 1 `insight` and fires `gambit_pays`. The log never shows the call; the battle bar shows your own. The AI calls from public information (AIPlayer.gambit_call).

## Knot and Masquerade (expansion 1 batch 7)
- Knot: a derived spell "knot:<id>+<id>" built on demand by CardDB.with_knot/_build_knot (never content; content_card_ids skips it). It costs the parts' total minus 2 (KNOT_DISCOUNT), takes the slowest speed (a unit counts as slow), and its effects are the parts in order: a unit part becomes `summon` (then the unit's `knotted` effects, which can aim at target `summoned`), a spell part runs its `knotted` effects if it has them, else its own. At most one part may need a target; plain unit/spell content cards only (no champions, items, hand changes or Talismans). Op `knot {pick}` ties hand cards ("cheapest": the two cheapest; "unit_and_spell"). Playing a Knot counts `knots_played` and fires `knot_played`. Its art is its first part's.
- Masquerade (keyword, on_summon op `masquerade {target, count}`): the unit gets `count` Masks, copies of it (same card, stats and keywords, random board slots) marked `mask_of` and without abilities (Combat._queue_unit skips them; they never level up). A Mask deals no damage: it shatters when it strikes, is dealt damage or is targeted by an enemy effect (Effects._on_target), adding a `ruses` counter and firing `mask_shatters` (event_unit: the real unit). Masks leave quietly (no death triggers). Only their owner sees the UI-only keyword `mask`; the AI never reads `mask_of`. Target `all_ally_masks`, count `masks`.

## Duel and enemy-side counters (Worlds Beyond batch 2)
duel {target, fighter?, on_win?} (fighter default self): the fighter strikes the target first (non-combat damage equal to its
Power). If the target dies, the fighter wins: counter duels_won, then on_win runs with the fighter as event_unit. Otherwise the
target strikes the fighter back with its own Power. A win also fires ally_wins_duel (event_unit: the winner) on the
fighter's side. A spell duels with `{"op": "duel", "target": "chosen", "fighter": "strongest_ally"}`.
add_counter takes side "enemy": the count goes to the other player. Infest (a pack keyword planted on enemy units) uses it so its
Last Breath counts hatchings for the player who planted it.

## Cadence and Seasons (expansion 1 batch 8)
- Cadence: each player's song is the list of card types played this round (players[p]["song"]); at Round Start it becomes `song_last`. A played card is On the Beat when its type matches the type at the same place in last round's song, or when counter `beat_wild` > 0 (used up one per card). Combat._cadence runs right after the card is paid for: it sets players[p]["on_beat"] (condition `on_beat`, true while that card's effects resolve), counts `beats` and `beats_round`, fires `on_beat` (event_card) and, on the third Beat of a round, counts `drumrolls` and fires `drumroll`. Combat.would_be_on_beat(p, card) lets the UI and AI check first.
- Seasons: Combat.season is -1 until op `season` starts the Wheel (Spring, firing `season_turns`); after that Round Start turns it one step (Spring, Summer, Autumn, Winter, shared by both players), counting `seasons_turned` and firing `season_turns` for each player. Op `season {amount}` starts the Wheel, or turns it `amount` steps when it is already running. Condition `season_is {season}`, count `season` (0-3, -1 not started). season is in CLONE_FIELDS.

## Ghost revives (Worlds Beyond batch 4)
revive takes `ephemeral: true` (the allies come back Ephemeral) and `keep: true` (a ghost: the dead card stays in the grave,
so the same ally can return again later). Madame Ottilie's Seance uses both.

## Tithe, shattered gems and refusing death (Worlds Beyond batch 5)
- `tax {cards, amount}`: cards in the enemy's hand (a hand selector read on the enemy side: hand, hand_units, hand_spells,
  random_hand_card, newest_hand_card, costliest_hand_card) cost `amount` more for this battle. Counter `tithed` counts the cards.
- `shatter_gem {amount}`: the enemy loses mana gems, never below 1; mana above the new gem count is lost too.
  Counter `gems_shattered`. Vizier Teremun uses both.
- Trigger `ally_refuses_death` (event_unit: the ally) fires when Deathless keeps an ally alive; counter `refused_death`.

## Boss loot (2026-12-05)
steal_card `from: "loot"` takes the boss loot card (card field `loot: true`) out of the enemy deck; nothing when there is none.
Any stolen loot card is remembered in the thief's persist `loot_stolen`, and an adventure keeps it after a won battle.
- 0.36: draw {champion true, unless_in_hand true} draws nothing when a champion card is already in that hand. The level reward power base:power_champions_call ("start every battle with your champion in hand") uses it at the first Round Start (restriction per_game 1), after every Game Start power, so a 5-star power that already drew the champion is not doubled.

## The Astralab court (tools/astralab_court.py, 2026-12-05)
Words added for the fifteen court champions of the Torment, Eternal Light and Revelation packs (tests/suites/court_engine.gd):
- `discard` and `shuffle_into_deck` take `side: "enemy"`: your opponent discards (counter `enemy_discards` for you, trigger `enemy_discards`), or the cards go into their deck. `shuffle_into_deck` `within: N` puts each card among the top N.
- `steal_unit` with `until: "round_end"` borrows a unit: it fights for you and goes home at Round End (`Combat.return_borrowed`; a unit with no room at home is lost). Counter `units_borrowed`. `mark`: a keyword the unit wears this round (Puppet).
- Follower targets: `strongest_enemy_follower`, `weakest_enemy_follower`, `random_enemy_follower`, `weakest_ally_follower` (never champions).
- `nexus_damaged` fires for the side whose Nexus took damage, with `{"event_amount": true}` = the damage. Counters `nexus_hits` and `nexus_hits_round`.
- Healing a Nexus past full counts `nexus_overhealed` and fires `nexus_overheals` with the extra as `event_amount`.
- Hex cards (card field `"hex": true`) planted in the enemy deck go off when drawn: their effects run for the planter (the drawer's opponent; `enemy_nexus` is the drawer's Nexus), counter `hexes_burst`, trigger `hex_bursts` for the planter, and the drawer draws again. Opening hands put them at the bottom.
- `execute` {amount, per_kill}: kills each enemy with `amount` Health or less (counter `executions`), then runs `per_kill` once per executed unit (event_unit).
- A Barrier that breaks fires `on_barrier_break` on the unit and `ally_barrier_breaks` for its side (counter `barriers_broken`).
- `swap_stats` (Invert): Power and Health trade places (damage healed, this round's buffs folded in; a 0-Power unit dies). Counter `inverts`, trigger `you_invert`.
- Targeted ops accept `without_keyword` (skip targets with it) and `count_as` (a counter that rises once per target reached).
- Values `{"nexus_max": "own"|"enemy"}`, `{"event_amount": true}`, `{"mod": [a, b]}`; count `enemy_hand`; hand selector `costliest_hand_unit`.
- A keyword with `"hand_growth": {power, health, cost, counter}` makes cards in hand that print it grow at Round Start after the draw (counter default `gestated`).
