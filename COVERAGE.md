# Coverage report (gap audit, version 0.11, 2026-12-04)
78 features from the project brief: 30 done, 16 partial, 32 missing. Checked against the code and tests (92 tests, 1,007 checks).
All champions, cards and adventures are original (agreed with Thomas); no Riot or fan-site data is used.
Shared copy with editable status dropdowns: https://claude.ai/artifact/89RyK7QSg3tLUCDXvBxU9J

## Combat and rules
- Done: turn structure (mana, spell mana, token, priority, rounds, mulligan, draw, board 6, hand 10, Nexus); attacks, blocks, Rally, Scout, free attacks; spell stack (Burst/Focus/Fast/Slow); equipment, landmarks, Countdown; level-ups (8 counters); transform, create, copy, summon, revive, recall, obliterate, kill; alternative victory, deck exhaustion, seeds and replay.
- Done (0.15): discard from hand and Toss; Forge effect and trigger; cost changes and buffs for cards in hand; give items to cards in hand; spell copying; Foresee (look at the top cards and choose one) and Conjure (choose 1 of 3 to create), with an in-battle choice picker.
- Done (multi-target, Capture, champion spells): spells that pick 2 or 3 different targets (card "targets", effect targets chosen2, chosen3, all_chosen; click each in turn on the board), Capture (op capture with a holder; the unit comes back when the holder leaves play), champion spells (card field champion_spell_of moves the champion to the top of the deck or shuffles one in). Cost changes for cards in the deck arrived in 0.23 for named cards.

## Keywords and archetypes
- Done: 23 keywords (Challenger, Vulnerable, Overwhelm, Quick Attack, Double Attack, Tough, Barrier, SpellShield, Regeneration, Lifesteal, Elusive, Fearsome, Ephemeral, Last Breath, Fury, Scout, Immobile, Can't Block, Deep, Attune, Hallowed, Impact, Fated) plus Frostbite, Stun, Silence effects.
- Partial: ticking bombs and frozen thralls (original Ticking Shard, Rime Thrall).
- Done (0.15): Formidable, Titanic, Brash, Deathless, Spirit, Gloom, Augment, Evolve, Lurk, Support (34 keywords in all; our own rules, see EFFECT_ENGINE.md).
- Missing: other archetypes (blade dance, celestial, moon weapons, world runes, sand soldiers, darkness, traps, boons, mecha units, stance swaps, weaponmasters, portals, mists, day/night, reputation, plunder, flow).

## Effect engine
- Done: trigger/condition/target/effect/limit pipeline with loop guard; per round/battle/adventure limits; expressions, counters, scaling; imports validated, never run.
- Partial: triggers (36; 0.17 added nexus_half; 0.15 added on block, ally blocks, on damaged, heal, draw, discard, create, Forge, Foresee, landmark destroyed, enemy Frostbitten, Support; missing on battle won, on adventure finished); effects (41; 0.15 added cost changes, hand buffs, give items, discard, Toss, Forge, copy spells, Foresee, Conjure; missing gold in battle, duplicate landmarks).

## Champions and progression
- Done: full champion kit for all 7; levels 1-50 with editable rewards and template; XP, fragments, unlock rules.
- Partial: roster (24 original champions; 0.12 added 7 from Thomas's concepts, 0.16 added 6 built on the 0.15 rules words, 0.23 Oren and Brisa, 0.29 Idris (deck-burn) and Sefa (revive)); art (procedural, each champion has its own emblem and colour, no image import).
- Done (0.18): support champions (stop type, support cards per champion), revive tokens, rerolls, saved relic builds.
- Done (0.19): legend levels 1-50 with rewards; daily, weekly and monthly quests that rotate locally by date; 33 achievements including one per champion; quest editor in the studio; quests in packs.
- Missing: accelerated progression profile; quests that count in-battle events (cards played, spells cast).

## Constellations, relics, items, powers
- Done: constellations (stars, bonus stars, upgrades, costs, variants, switching); relics (rarities, exclusives, inventory, slots, loadouts); adventure powers (rarities, weights, pools).
- Partial: regional/celestial scopes (kinds only); content volume (11 adventure powers). Relics: 62 (0.30 added 31 universal relics built around ten archetypes plus universal, 10 common, 10 rare, 8 epic, 3 legendary).
- Done (0.13): card item system (36 original items since 0.30, which added 18 archetype items in all four rarities, with their own pictures; for followers, champions, spells, equipment and landmarks; up to 3 per card; stats, keywords, cost, countdown, extra effects, spell doubling, extra abilities; kept through level-ups; starting items from champion levels and stars; item stops, item rewards and shop items; enemy items).
- Missing: several relic builds per champion; power prerequisites, exclusions, stacking rules; item removal and item upgrades.

## Adventures and encounters
- Done: branching map with 10 stop types and editor; adventure settings; encounters (deck, Nexus, mana, hand, board, powers, AI style) with editor and playtest.
- Done (0.17): 7 adventures (difficulty 1 to 5, 2 Nightmare), unlock rules (wins, completed adventures), region and map art, mutators (enemy/player powers, enemy Nexus, enemy card items), enemy starting mana, spell mana, hand and board, boss phases at half Nexus (nexus_half).
- Partial: boss objectives (only via powers); Nightmare tuned for players with progression, not checked by players.
- Missing: card upgrade, removal, treasure, secret boss stops; music. Random adventures added in 0.20 (map generator). (Item stops and enemy card items added in 0.13.)

## Astralab import (0.23)
- Done: .astrapack importer (cards, keywords with abilities, emblems as temporary powers, art, deck lists, champions with a plain six-star path), bundled original packs (Malachar, Aurelian, Eternus).
- Partial: passive abilities, castSpell, per-unit counters, filtered journal counts and Fleeting are not converted.

## Enemy AI
- Partial: effect-reading AI with 5 styles and 3 levels (0.22: Easy, Normal, Hard with a one-move look-ahead on a cloned battle that never reads the player's hidden cards); still weak with spells and sacrifice, no level-up or alt-win planning.
- Missing: difficulty levels; landmark, equipment, champion, boss styles.

## Studio, sandbox, modes, packs
- Done: card/power/relic/deck/battle editors with rule builder etc.; constellation and map editors; sandbox lab, tools, replay, state view, profile; normal and custom adventures; pack manager.
- Partial: champion editor (basic fields); sandbox relic-combination switch and run-deck editing.
- Done (0.13): card item editor (Items tab). Done (0.14): reward editor (Rewards tab: reward profiles with currencies per battle, per adventure, win and loss, relic payouts, multiplier) and a Settings screen (reward profile, sandbox replay pace, full screen; partial: no audio or key settings yet). Done (0.20): modes (random maps, daily seeded map with one attempt, weekly map with enemy twists, boss rush, endless floors) with records. Done (0.21): draft and double-champion modes. Done (modes batch): monthly trial, Nightmare of the week, champion draft (Wild Draft), constellation challenges (Starfall Trial, Starless Road) and seeded rule twists. Missing: custom art import; art/music/sound in packs; file browser.

## Interface, saves, testing, release
- Done: all main screens; saves (profiles, progression, mid-run, backups, migration); tests and seeded simulator; this coverage report.
- Partial: several player profiles (normal and sandbox only).
- Missing: settings screen; attack/strike animations and effect previews; world map; accessibility; balance reports (star levels, constellations, relic combos, resources); Windows build; music and sound.

## astralab.win baseline (0.24)
- Done: Cards library with astralab-style filters and grouping; Undo and Redo; Auto pass; enlarged hover card with keyword boxes; card frames per type; Play local (vs bot with level and style, hotseat, deck search, random deck, seed); vs splash; generated sound effects and music with volume settings; card rarity, region and flavour fields.
- Done (0.25): tutorial (six guided lessons), Simulation screen (matchup and all decks, results and card stats), Deckbuilder (your decks, limits, mana curve, deck codes).
- Done (0.26): match history with filters and replays; battle Speed, Skip, FX (effects level) and Sound buttons.
- Missing: battle animations (attacks, plays, hits, deaths), offline tournaments, sandbox "goes first" and unshuffled decks, card-size "board frames" view. Online play is out of scope (the game is offline).
