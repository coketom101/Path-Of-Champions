# Progress
## Session 1 (2026-12-03)
Written: project skeleton, 25 cards (including 2 original champions and their levelled forms), 2 decks, 2 powers, 1 encounter, combat engine, effect engine subset, heuristic AI, placeholder UI, profile saving (wins/losses), 18 GDScript tests, content validator, 7 Python tests.
Verified at the time: content validator and Python tests only (see Fix 1 for Godot results).
Next: UI usability, equipment, landmarks; see ROADMAP.md.

## Fix 1
User ran tests on Godot 4.7.2: compile failure in combat.gd. Added `-> Variant` to nullable functions, a compile test and a Python guard. Re-run passed: 135 checks, 0 failures; user also won a full match.

## Version 0.2
Added: equipment, landmarks, countdown and advance, 18 cards (43 total, 2 new original champions), 2 decks, 1 power, 1 encounter, keyword text, AI support, rebuilt combat screen with menu, 16 engine/screen tests (35 total), 6 content tests (14 total).
Verified: Python tests and content validator. Awaiting: Godot test run.

## Content coverage
Fully implemented (verified): none in engine. Partial: items listed above. Missing: all official champions, regions, adventures, progression. Unverified values: all balance numbers are placeholders.

## Version 0.3 (2026-12-03)
Godot 4.7.2 is now available in the build environment, so engine tests run here.
- 0.2 checked first: 257 checks, 0 failures. No fixes needed.
- Added: adventure engine (src/adventure/adventure_run.gd): branching map, battles, elites, boss, card and power rewards with rarity weights, shop (buy cards/powers, remove one card), healer, events with costs, gold, Nexus carry-over, run stats.
- Saving: one active run per profile, saved after every step. Battles resume exactly by replaying seed + action history. Profile save v2 with adventure records.
- Content: "The Ashen Road" (9 stops), 2 starter decks (25-26 cards), 2 enemy decks, 8 powers (6 player, 2 enemy).
- UI: adventure menu (start/continue/abandon), map screen with routes, reward, shop, healer, event and results screens.
- Tools: simulate_adventure.gd (AI plays whole runs), screenshot.gd. Validator checks adventures and routes.
- Tests: 44 GDScript tests (359 checks, incl. a whole adventure played through the UI with quit and resume), 18 Python tests.
Next: champion progression (levels, XP), relics, then expressions/scaling in the effect engine.

## Version 0.4 (2026-12-03)
- Champions (content/base/champions.json): Veyra, Orla, Kael (Kael unlocks after 1 adventure win). Each has a starter deck, progression template, own level rewards, signature relic, unlock rule.
- Progression (src/progression/progression.gd, content/base/progression.json): levels 1-50 from an editable XP table, template rewards (Nexus, gold, healing, relic slots, starting powers) plus per-champion rewards (cards, relics). XP per battle win and per completed adventure. Adventure history per champion.
- Relics (content/base/relics.json): 10 original relics (common/rare/epic, 2 champion-only). Inventory, 1-3 slots by level, loadouts per champion, no duplicate equips. Relics use the same ability format as powers. The boss offers a relic choice.
- Profile save v3 (champions, relics, loadouts). Run results are applied once, even if the game is closed on the results screen.
- UI restyle: starfield background, gold accent (#e2b85a, from the user's design reference astralab.win), new main menu, adventure select, Champions & relics screen with XP bar, relic slot pickers, inventory, level reward list, starting deck.
- Tests: 50 GDScript tests (401 checks), 20 Python tests.

## Version 0.5 (2026-12-03)
- Effect engine: value expressions (counters, counts, stats, arithmetic, random), 12 new conditions incl. not/any/compare, 7 new targets, 15 new ops (silence, recall, obliterate, transform, revive, mill, repeat, choose_random, add_counter, win_game, ...), side-wide triggers (ally_summoned, ally_dies, ally_kills, spell_cast, ...), per_adventure limits and adventure-wide counters carried between battles.
- Keywords added: Deep, Attune, Hallowed, Impact, Fated.
- 17 original showcase cards demonstrating the archetypes from the brief (countdown giants + deck destruction, self-damage drain, scaling time shards, four-kill duel victory, forging) and a "Mechanics Showcase" single battle. New cards join the adventure reward pool.
- AI understands value expressions and the new ops.
- Tests: 61 GDScript tests (499 checks), 20 Python tests.

## Version 0.6 (2026-12-03)
- Constellations (content/base/constellations.json): per-champion node graphs with six main stars, bonus stars (Blessing, Bounty, Discovery, Wonder, Legend), prerequisites, costs, `replaces` (3-star power replaces the 1-star power instead of stacking), and saved variants (Veyra has two). Variants switch outside adventures only.
- Star powers are powers with kind "star_power" (11 original ones for Veyra, Orla, Kael).
- Currencies: champion fragments, wild fragments (cover missing fragments), star crystals, nova crystals, gemstones, stardust. Earned from adventures through content/base/economy.json (Normal and Accelerated profiles).
- Profile save v4. Setting `all_stars` (and sandbox) unlocks every star for testing.
- Constellation screen: variant picker, currency bar, star map with unlock-by-click and details.
- Tests: 64 GDScript tests (523 checks), 21 Python tests.

## Version 0.7 (2026-12-03)
- Presentation: drawn cards (src/ui/card_widget.gd) with frames by type, cost gem, procedural sigil art (original, generated from the card id), name banner, rules text, power/health badges (green when buffed, red when damaged), countdown badge, highlight glow, hover lift. Fanned hand, board zones, Nexus orbs with health rings, mana and spell-mana gem rows, floating damage/heal numbers, summon fade-in. Rewards and shop use the same cards.
- Studio foundations: src/content/vocabulary.gd (single in-game list of triggers, ops, targets, conditions with parameter kinds), validator.gd (in-game validation of untrusted content), describe.gd (rules text generated from effect data).
- Design reference: user wants astralab.win's quality bar. The site is blocked by the cloud network policy; the user declined the environment change once (do not re-ask). Asked for screenshots.
- Tests: 68 GDScript tests (692 checks), 21 Python tests.

## Version 0.8 (2026-12-03)
- Content studio (Phase 6 start): StudioModel (undo/redo, duplicate, search, filter, validation, save, import/export, untrusted imports validated) and an in-game Studio screen with editors for cards, powers, relics, decks, battles and champions, a visual rule builder (trigger, conditions, effects, limits, nested effects, number/expression values), live card preview with generated rules text and problem list, playtest. The game loads base content plus the player's pack; bad entries are left out and reported on the menu.
- New look, aimed at the user's reference (astralab.win) and Legends of Runeterra presentation, all original: Cinzel display font (OFL), navy/gold theme, animated spiral-nebula background shader, new main menu (title, diamond menu, fanned champion cards), redrawn cards (painted sky/ridges art, cost gem, name plate, gold keywords, stat badges, card backs), battle board (Nexus planets, round PASS ring with the main action, deck piles, enemy hand backs, battle log drawer, hover card details, victory/defeat banner), map and constellation nodes, adventure/battle/champion screens with tabs, filter chips and dashed add tiles.
- Tests: 76 GDScript tests (777 checks), 21 Python tests.
Next: sandbox mode and pack manager; constellation and adventure map editors.

## Version 0.9 (2026-12-03)
- Sandbox (Phase 8): battle lab with any decks, starting hands and boards, mana gems, spell mana, Nexus health, powers and relics, AI style, seed and hotseat; in-battle tools (spawn cards, set mana/Nexus, level up, end round, clear board, reset, step-by-step replay, game state and effect queue view) through `{"type":"sandbox"}` actions that the engine accepts only in sandbox battles; a separate sandbox profile with everything unlocked and settable champion levels. Encounters can set starting gems, spell mana, hand and board.
- Pack manager (src/packs/pack_manager.gd, src/ui/packs_screen.gd): several packs with prefixed ids, enable/disable, load order, dependencies (missing, disabled and circular reported), overrides with validation and conflict reports, install/update/export/duplicate/delete, timestamped version backups (10 kept) and restore. The studio backs up the custom pack before each save.
- Save safety: disabling a pack never edits saves; missing relics show as empty slots and stay saved; a run that needs missing content is kept and continues when the pack returns; a new adventure never overwrites a saved run.
- Tests: 84 GDScript tests (880 checks), 21 Python tests.
Next: constellation and adventure map editors (drag and drop), reward and card item editors; card items; more champions and adventures.

## Version 0.10 (2026-12-04)
- Studio graph editors (src/ui/graph_canvas.gd): a drag-and-drop node canvas used by the new Stars (constellations) and Maps (adventures) tabs. Constellations: prerequisites, costs, effects, kinds, star numbers, upgrades that replace earlier stars, champion and default variant. Maps: stop types, routes, start stops, enemies, rewards, healers, shops, events with options, reward pools, XP, and playtest from any stop (sandbox profile).
- Constellations and adventures are now pack content (studio, pack manager, CardDB.load_user_pack) with in-game validation (validator.gd): loops, reachability, references, costs, positions.
- Tests: 87 GDScript tests (935 checks), 21 Python tests.
Next: reward and card item editors, card items, quests and challenges, more champions and adventures, attack animations, Windows export.

## Version 0.11 (2026-12-04)
- Original roster, batch 1 (Thomas asked for the full PoC roster; we agreed on original champions in the same style instead of Riot's): Ysolde, Rime Oracle (Frostmere); Tamsin, Clockwright (Gearhaven); Corvin, Grave Tender (Hollowfen); Nerra, Tidecaller (Saltspire). Each has a champion card with a level-up and a levelled form, 4 unique cards, a 25-card starter deck, a signature relic, 3 star powers (1-star, 3-star upgrade that replaces it, 6-star) in a constellation with bonus stars, level rewards and access to The Ashen Road. New cards joined the adventure reward pool.
- Engine: new built-in counters allies_died and nexus_strikes; spells_cast, allies_died and nexus_strikes can drive level-ups (schema, vocabulary, validator, docs).
- Tests: 92 GDScript tests (1007 checks), 21 Python tests.
Next: roster batch 2, reward and card item editors, card items, quests and challenges.

## Version 0.12 (2026-12-04)
- Original roster, batch 2, built from Thomas's own champion concepts (the uploaded concepts used another franchise's characters, so the mechanics were kept and the names, text and art are original): Kaito, Wandering Fist (Skyreach; Ascension through four forms, healing); Varek, Ashen Duelist (Ashfall Keep; Challenger duels and Pride); Gorm the Devourer (Mawfen; Morsels that feed your champions); Empress Sorvane (Iron Dominion; Legion Soldiers spent for power); Specimen V (Vatworks; assimilates allied Constructs, three forms); Grask the Berserker (Shattered Steppe; Rage thresholds, three forms); Vel'Zhar the Rift-born (The Rift; Corrupted enemies, three forms). Each has unique cards, a 25-card starter deck, a signature relic, 3 star powers, a constellation, level rewards and access to The Ashen Road; 13 of the new cards joined the reward pool.
- Engine: level-ups from any custom counter; multi-form level-up chains; enemy_dies trigger with a snapshot of the dead unit's keywords; ally_champions target; Corrupted keyword (1 damage each Round Start); card subtypes with the event_card_subtype condition; enemies_died counter.
- Art: optional card field art {motif, hue}; 14 drawn emblems (src/ui/art_motifs.gd). Every champion now has its own emblem and colour. Studio card editor gained Subtypes, Art emblem and Art hue fields.
- AI: values Corrupted/Vulnerable on enemies (including mass and random targets) and weighs sacrifice spells by the unit given up instead of refusing them.
- Tests: 101 GDScript tests (1154 checks), 21 Python tests.
Next (gap audit order): card items and the card item and reward editors, missing rules words, more roster batches, adventures 2-5 and Nightmare.

## Version 0.12.1 (2026-12-04)
- Originality pass on batch 2: renamed every name, form, card, relic, star power, region, colour and description that pointed at the characters behind Thomas's concepts (for example Mountain Herb, Palm Strike, Kaito, Tempest Form / Sky Sage, Varek, Ashen Duelist, Mawfen, Vat Core, Specimen V, Apex, Vel'Zhar the Rift-born). Card ids changed with them (0.12 was not played yet). Mechanics unchanged. Rule for future batches: generic mechanics (forms, absorbing, rage) are fine; no names, signature attacks, looks or colours that point to the source.
- Tests: 101 GDScript tests (1154 checks), 21 Python tests.

## Version 0.13 (2026-12-04)
- Card items (gap audit item 1): 18 original items (content/base/items.json) for followers, champions, spells, equipment and landmarks. A card can hold up to 3; items change stats, cost or countdown, add keywords or abilities, add spell effects or make a spell happen twice. Items stay on a champion through level-ups. Cards with items are derived cards (id base@item...), built on demand and rebuilt when a saved run loads.
- Where items come from: item stops and item rewards (three offers, each on a different deck card; the Pit Veterans battle now rewards an item), one item in every shop, champion level 13 (Champion's Crest on the champion cards), constellation and level rewards can grant items, and battles can give the enemy items (the Iron Warden boss has two).
- Studio: new Items tab with a card item editor (what it goes on, stat changes, keywords, abilities or extra spell effects, generated text, preview); packs can carry items (validated like other content). Studio export/import moved to its own row so the tabs fit the window.
- UI: item gems and item names on cards, item text in card details, item offers show the card as it will look, deck list shows items, map glyph for item stops.
- Tests: 107 GDScript tests (1214 checks), 21 Python tests.

## Version 0.14 (2026-12-04)
- Studio Rewards tab (reward editor): reward profiles with a multiplier, currencies for each battle won, default win and loss payouts, per-adventure win and loss payouts, relics paid out on a win, and whether wild fragments stand in for champion fragments. Packs can carry reward profiles; they are validated (known currencies, relics and adventures).
- Settings screen from the main menu: choose the reward profile (normal, accelerated, sandbox or a pack profile), sandbox replay pace and full screen. Settings are saved on the profile.
- Progression pays out relics from reward bundles.
- Tests: 108 GDScript tests (1228 checks), 21 Python tests.

## Version 0.15 (2026-12-04)
- Rules words (gap audit item 2): cost cuts, stat buffs and items for cards in hand (shown in green on the card); discard from hand; Toss; Forge; casting a copy of a spell; Foresee (look at the top cards of your deck and put one on top) and Conjure (choose 1 of 3 cards to create). Foresee and Conjure pause for the player's choice with a picker on the battle screen; the AI makes its own choices.
- 12 new triggers (block, damaged, heal, draw, discard, create, Forge, Foresee, landmark destroyed, Frostbite, Support) and 7 new counters for level-ups.
- 10 new keywords with our own rules: Formidable, Titanic, Brash, Deathless, Spirit, Gloom, Augment, Evolve, Lurk, Support (34 keywords in all).
- 19 new original cards that use them (for example Oathstone Golem, Seer's Glance, Wild Conjuring, Haggle, Echo Scribe), added to the adventure card pool.
- Studio rule builder, validator, schema, card text generator and AI all know the new words.
- Tests: 114 GDScript tests (1375 checks), 21 Python tests.

## Version 0.16 (2026-12-04)
- Roster batch 3 (tools/roster_batch3.py): six original champions built on the 0.15 rules words, each with two forms, a 25-card starter deck, a signature relic, three star powers, a six-star constellation and a level 13 Champion's Crest:
  - Hessa Brightanvil (Cinderholt): Forge and equipment.
  - Mirela of the Ninth Star (Starweald): Foresee and Conjure.
  - Lio the Twice-Spoken (Mirrorvale): spell echoes.
  - Rhoswen, Last Watch (Greyhollow): Deathless and blocking.
  - Captain Tova Reedmarsh (Harrowgate): Support.
  - Skarn the Scrap-Picker (Scraphollow): discard.
  - 17 new support cards were added to the adventure card pool.
- Five new card-art emblems: anvil, moon, mirror, lantern, claw.
- Fix: limits such as "once per round" are now kept per champion form, so a champion that levels up mid-round can use its new form's abilities.
- AI: Support units attack just before an ally so their Support lands.
- Tests: 117 GDScript tests (1471 checks), 21 Python tests.
Next (gap audit order): adventures 2-5 and Nightmare, support champions and revive tokens, quests and challenges.

## Version 0.17 (2026-12-04)
- Five new adventures (tools/adventures_batch2.py builds them; the JSON is the source of truth after tuning):
  - Frostmere Crossing (2 stars), Gearhaven Undercity (3, unlocks after 1 adventure win), The Rift Below (4, after 2 wins), Crown of Ash (5, after 3 wins).
  - Two Nightmare adventures: Nightmare: The Ashen Road (needs The Ashen Road completed and 3 wins) and Nightmare: Crown of Ash (needs Crown of Ash completed). Enemies get extra Nexus, powers and card items.
- Boss phases: new `nexus_half` trigger fires once per battle when a Nexus first drops to half or less. Five bosses use it (Rime Matron, Brass Foreman, Hollow King, Ash Tyrant, Gatekeeper).
- Adventure settings: `unlock` (adventures won, adventures completed), `region`, `nightmare`, `art` (emblem and hue), `mutators` (enemy powers, player powers, enemy Nexus, enemy card items).
- Encounters can set the enemy's starting mana gems, spell mana, hand and board.
- Adventures screen rebuilt: art, stars, region, NIGHTMARE tag, lock reason; a champion picker screen follows.
- Fix: enemy card items set on an encounter now reach the battle.
- Validators (game and Python) check unlocks, mutators and enemy starting setup.
- Tests: 122 GDScript tests (1513 checks), 21 Python tests.
Next (gap audit order): support champions, revive tokens, rerolls, saved relic builds; then quests and challenges.

## Version 0.18 (2026-12-04)
- Revive tokens: losing a battle with a revive left offers "Revive and retry" (the battle restarts with a new shuffle and your Nexus as it was before it) or "End the adventure". Saved mid-defeat too.
- Rerolls: a Reroll button on every reward choice (cards, powers, relics, items, support champions) gives new options and leaves out the ones just shown where it can.
- Revives and rerolls come from champion levels (placeholder values: rerolls at 5, 14, 33; revives at 7, 24), constellation stars, or an adventure's start settings. The studio star editor has both.
- Support champions: new "champion" map stop. Pick one of three other champions; its champion card (2 copies by default) and its support cards join your deck and level up like your own. Every adventure has one support stop. Each champion has two support cards (champions.json `support_cards`, editable in the studio).
- Saved relic builds: name the current relics on the champion screen, then equip or delete builds later. A build only equips what fits now and says what did not.
- Simulator: `level=N` and `stars` options play with level bonuses and every star; it uses revives.
- Tests: 127 GDScript tests (1607 checks), 21 Python tests.
Next (gap audit order): legend levels, quests, daily/weekly/monthly challenges and achievements.

## Version 0.19 (2026-12-04)
- Legend levels 1-50 (legend.json, placeholder values): XP from every finished adventure (win, loss, battles won) and from quests; each level pays currencies.
- Quests: daily (3), weekly (3) and monthly challenges (2) picked from pools by date, so the same day shows the same quests; they reset at local midnight, on Monday and on the 1st. Progress comes from finished adventures (battles, elites, bosses, gold, cards, items, powers, support champions, relics, champion levels, adventure and Nightmare wins). Claim rewards on the new Quests screen.
- Achievements: 33 (13 general, one per champion: win 3 adventures with them). Champion quests pay that champion's fragments.
- New content kind `quests` (validated, works in packs) and a Quests tab in the studio.
- The end-of-adventure screen shows legend XP and quests completed. Main menu: new Quests entry, tighter spacing.
- Tests: 131 GDScript tests (1721 checks), 21 Python tests.
Next (gap audit order): modes (random maps, daily seeded, weekly, boss rush, endless, draft, double champion).

## Version 0.20 (2026-12-04)
- Map generator (src/adventure/map_generator.gd): random branching maps from a seed, built from the enemies, events, reward pools and prices of the loaded adventures. Routes never cross; every map has a shop, a support champion stop, rest before the boss and one final boss. Every generated map passes the content validator (tested over 120 seeds and all difficulties).
- Modes (modes.json, src/adventure/modes.gd), on a new Modes tab of the adventure screen:
  - Uncharted Road: a new random map each run.
  - Daily Road: the same map and battles for everyone today, one attempt per day, a daily blessing power.
  - Weekly Gauntlet: a harder map that changes on Monday, with an enemy twist for the week.
  - Boss Rush: bosses back to back with a healer or reward between them.
  - Endless Road: each boss opens a new, harder floor until you fall.
  Records per mode: best result, deepest endless floor, times played. Generated maps are saved inside the run, so mode runs resume exactly.
- Simulator: pass a mode id to play generated maps.
- Boss rush starts with two reward columns and its bosses have 3 less Nexus; tuned with the simulator.
- Tests: 136 GDScript tests (1957 checks), 21 Python tests.
Next: draft and double-champion modes, then AI improvements, polish and the Windows build.

## Version 0.21 (2026-12-04)
- Draft Road: start with 3 copies of your champion and draft the rest, one of three cards at a time (22 picks, at most 3 copies each), from the map's card pool and your champion's own cards, then play a random map. A new "draft" run status with its own screen; it saves mid-draft.
- Twin Banners (double champion): pick two champions; 3 copies of the second champion and 2 of each of its support cards replace the most common cards of the first champion's starter deck, so the deck keeps its size. The picker asks for the first, then the second champion.
- Simulation at level 1, 3 runs per champion: Draft 5% (the bot takes the first card offered), Twin Banners 27% at difficulty 4.
- Tests: 139 GDScript tests (2098 checks), 21 Python tests.
Next: AI (look-ahead, difficulty levels, paced enemy turns), then polish and the Windows build.

## Version 0.22 (2026-12-04)
- Enemy AI levels: Easy (sometimes misses plays and blocks, chosen by the battle seed so it is reproducible), Normal (the existing heuristic) and Hard (tries its best few moves, attacks and blocks on a copy of the battle, plays them out and keeps the one that leaves it best off).
- Hard uses only public information: on its copy the player only blocks with visible units and passes, and the score counts the player's hand size, never its cards. A test swaps the player's hidden hand and deck and checks the decision does not change.
- Combat.clone() copies a battle exactly (used by the look-ahead).
- Settings: "Enemy AI" (Easy/Normal/Hard) and "Enemy turns" (Instant/Fast/Normal/Slow). With a pace, the enemy's moves play one at a time so you can follow them.
- A battle can set its own level: `ai_level` on an encounter's enemy, a map enemy or an adventure's mutators, with pickers in the studio and the sandbox.
- AI duel tool (tools/ai_duel.gd): Hard beat Normal in 64% of 200 games; Easy won 19% against Normal. About 0.6 ms per Hard decision.
- Tests: 143 GDScript tests (2161 checks), 21 Python tests.
Next: polish (card art variety, animations, audio, accessibility), constellation challenge mode and the Windows build.

## Version 0.23 (2026-12-04)
- Astralab import: an importer for Astralab `.astrapack` files (src/packs/astralab_import.gd), with an Import Astralab pack button and a Browse button on the Packs screen. It converts cards, pack keywords with abilities, emblems (as temporary powers), WebP/PNG/JPEG art and deck lists. Each champion becomes playable, with a plain six-star path. Anything without a match is listed in import_report.txt. The file is never run, names and sizes are checked, and the result goes through the normal pack validator.
- Thomas's three original Astralab packs ship with the game as bundled packs (content/packs/), with his art: Reign of Torment (Malachar), Order of the Eternal Light (Aurelian) and The Final Revelation (Eternus). They can be turned off on the Packs screen but not deleted. Ben 10 and CLANNAD material was not imported.
- New original champions in the playstyles Thomas asked for (tools/roster_batch4.py):
  - Oren Ashmask (Thornwild) puts on a random beast mask every round (Stag, Serpent or Bear), and greater masks once he levels up.
  - Brisa Hollowell (Hollowmere) grows stronger each time you cast a spell on an ally (Bond).
  - Each has a starter deck, signature relic, six-star constellation and support cards, plus 9 new cards in the adventure pools.
- Engine:
  - Triggers when either side plays or draws a card, and per-round play counters.
  - Pack keywords that carry abilities.
  - Draw for the opponent, or draw a named card.
  - Cost changes for named cards in the deck.
  - Temporary powers (gain_power, lose_power).
  - New condition event_unit_is_ally. Card cost limit raised to 100.
  - Card art from image files.
  - Adventures can allow any champion (any_champion), and all base adventures now do.
  - A champion costing more than 10 is never offered as a support champion.
- Simulator: loads the bundled packs and takes only=<champion ids>.
- Simulation, The Ashen Road at level 1, 20 runs each: Aurelian 20/20, Eternus 16/20, Malachar 13/20, Oren 6/20, Brisa 3/20 (Veyra 4/20, Rhoswen 3/20). The Astralab packs are far stronger than base content, as designed in Astralab.
- Tests: 152 GDScript tests (2317 checks), 21 Python tests.
Next: balance options for the Astralab packs if Thomas wants them, then polish (card art variety, animations, audio, accessibility) and the Windows build.

## Version 0.24 (2026-12-04): astralab.win as the baseline
Thomas asked to use astralab.win as the baseline. He allowed the site in the cloud environment, so its menu, Play Local, Cards, Sandbox, Workshop, Deckbuilder, Simulation, tutorial and a live battle were studied with a headless browser. These features follow it, made in this game's own style. No art, sound or text was copied.
- Cards library (menu > Cards; src/content/card_library.gd + src/ui/cards_screen.gd):
  - Every loaded card, with search and filter chips for cost (0-7+), region, type, rarity, set (pack), keyword and collectible/tokens.
  - Grouping by type, region or cost, and four card sizes. Clicking a card opens its details.
  - A card's region is its own `region` field, else the region of the champion that owns it, else Neutral.
- Battle:
  - Undo and Redo: the battle is rebuilt from its seed and every move except your last. Always available in free battles; in adventures only with the "Undo in adventures" setting.
  - Auto pass toggle: passes for you when nothing can be played and no unit can attack; choosing blockers is always left to you.
  - A step counter in the top bar.
  - Hovering a card shows it enlarged, with a box for each of its keywords and the details beside it.
- Card frames per type: spells have a round art window, landmarks an arch, equipment a shield. Units and champions keep the full painting. Halos no longer spill over card edges.
- Play local (Battles > Play local):
  - Vs bot (Easy, Normal or Hard, plus an AI style) or hotseat, with any two decks.
  - Searchable deck tiles show the decks' champions; "Show all decks" adds decks without champions. A side left on Random deck gets one from the seed.
  - Random seed or a fixed seed.
  - A "vs" splash opens the battle. Hotseat games do not change your win record.
- Sound: effects (click, draw, play, summon, spell, attack, hit, Nexus hit, death, level-up, victory, defeat) and an ambient music loop. All are made in code from waves and noise, with no audio files. Effects and music volume sliders are in Settings.
- Cards can now set `rarity`, `region` and `flavor` (schema, validator and studio card editor); flavour text shows in card details. Custom level-up counters read as words ("masks worn").
- Tests: 158 GDScript tests (2414 checks), 21 Python tests.
Next: astralab's tutorial (a guided first battle), a Simulation screen (bot vs bot matchups with win rates), a deckbuilder screen, then balance options for the Astralab packs, animations and the Windows build.

## Version 0.25 (2026-12-04): tutorial, Simulation and Deckbuilder
Three more features from the astralab.win baseline, made in this game's own style with original text.
- Tutorial (menu > Tutorial; src/tutorial/tutorial.gd + content/base/tutorials.json):
  - Six lessons: summoning, attacking, blocking, spells, champions, and a first full battle against an easy bot.
  - A tip panel walks through each lesson. Each step waits for the right move (play a unit, attack, block, cast a spell, pass, damage the Nexus, level up, win) or for Continue, with a step count.
  - Losing a lesson offers Try again; finishing one offers the next. The menu shows how many lessons are done. Lessons are content, so packs and the studio can add more.
- Simulation (Battles > Simulation; src/sim/batch_sim.gd + src/ui/sim_screen.gd):
  - Two bots, each with a level (Easy, Normal, Hard), a style and a deck. Set the number of games, the first seed and the starting Nexus.
  - Matchup plays one deck against another; All decks plays Side 1's deck against every deck, worst matchups first.
  - Results: win rates with a win bar, average rounds, Nexus damage dealt, cards played, and how often the first seat won. Seats swap every other game; each side keeps its bot and deck.
  - Cards: for either side, how many games each card was played in and how often its side won those games.
  - Games run a few milliseconds per frame, so the screen stays responsive, and can be stopped. The same settings give the same results.
- Deckbuilder (Cards > Deckbuilder; src/content/deck_rules.gd + src/ui/deckbuilder_screen.gd):
  - Your own decks as tiles with their champions' art: New deck, copy any deck, edit, copy, delete (asks once).
  - The editor shows the card pool (search, type and cost filters; click a card to add it, with a copy count on it) beside the deck (name, cards out of 40, champions out of 6, mana curve, card list with - and +).
  - Limits: up to 3 copies of a card and 6 champion cards; tokens and levelled forms can't be added. A deck can be saved from 10 cards, and the save notes what is left (for example "25 of 40 cards").
  - Deck codes: "Deck code" copies a code to the clipboard; pasting one imports it as a new deck. Codes are checked as untrusted text (unknown cards dropped, copies capped).
  - Decks are saved to your own pack and loaded at once, so they appear in Play local, Simulation and the studio.
- Labels in grids no longer wrap one letter per line.
- First balance read from the Simulation screen: Ashmask's starter deck on Hard wins 76% against every deck on Normal, but 0% against the three Astralab pack decks.
- Tests: 164 GDScript tests (2520 checks), 21 Python tests.
Next: balance options for the Astralab packs and star powers for the imported champions, animations, effects level and playback speed settings, and the Windows build.

## Version 0.26 (2026-12-04): match history and playback controls
Thomas asked to keep going until the game matches astralab.win. astralab.win has no Path of Champions mode (its code has no adventures, relics or constellations), so this means bringing its features and polish into this game. Gaps found after 0.25: match history with replays, battle playback controls, animations, tournaments, and sandbox extras. This version does the first two.
- Match history (Battles > History; src/progression/match_history.gd + src/ui/history_screen.gd):
  - Every finished battle is recorded: adventure battles, Play local, hotseat, set battles, sandbox and studio playtests (tutorial lessons are not).
  - Each entry keeps both sides (names, decks, champions), the result, rounds, the seed, the battle config and every action. Kept per profile in `<profile>_matches.json`, newest first, up to 50.
  - Filters by deck, kind of game and result, with totals (games, won, lost, win rate) and Clear (asks first).
  - Watch plays a battle back from its seed at the playback speed. Your clicks do nothing while watching, and Skip jumps to the end. A replay is not recorded again.
- Battle bar (all battles):
  - Speed: slow, normal, fast or instant, for enemy moves and replays. This is the same setting as Enemy turns in Settings.
  - Skip: plays the waiting enemy moves (or the rest of a replay) at once.
  - FX: full, reduced (no bounces or vs splash) or off (no floating numbers or banner animation). Also in Settings as Battle effects.
  - Sound: mutes effects and music. Also in Settings as Sound on.
- Long battle titles end with "..." instead of being cut on both sides.
- Tests: 166 GDScript tests (2560 checks), 21 Python tests.
Next: animations (attacks, plays, hits, deaths), then tournaments and sandbox extras, then an original archetype expansion (new champions and cards for frostbite control, self-damage, spells, equipment, countdowns, swarm, revive, deck-burn and discard, designed fresh, never one-for-one ports of LoR cards).

## Version 0.26.1 (2026-12-04): art kit
Thomas asked for an art list and a free AI art tool.
- Drop-in art (src/content/art_folder.gd): a picture named after a card, relic, power or adventure id replaces the drawn art. Names: `art/<cards|relics|powers|adventures>/<id with ":" as "--">.png|jpg|jpeg|webp`. Folders, first match wins: `art` next to the exported .exe, the project's `art/` (it has a .gdignore so Godot doesn't import the pictures), then `user://art`. Anything without a picture keeps the drawn art. A picture overrides a pack image too.
  - Used by card widgets (CardDB.art_file), relic and power faces, adventure tiles, and new relic icons in the champion relic slots.
  - Settings > Art: how many pictures were found, Open art folder, and Reload art (no restart).
- Art list (tools/art/make_art_list.py; output in tools/art/art_list/ and /mnt/project-files/art/): 327 pictures (202 cards including champion forms, 29 relics, 89 powers, 7 adventures), each with file name, size to generate at, where it shows, and a prompt in one shared painted dark-fantasy style plus a shared negative prompt. Champion looks are written by hand as clearly original characters. The prompts name no game, studio, artist or franchise (a Python test checks).
- Batch generator (tools/art/generate_art.py, standard library only): drives ComfyUI running on the player's PC with FLUX.1 schnell (Apache 2.0) or SDXL base 1.0. It saves each picture under its game name, skips existing ones, and has --only, --limit, --redo and --seed. It was tested against a mock ComfyUI server, not a real one (this build machine has no graphics card).
- How-to for Thomas: tools/art/HOW_TO.md (also in /mnt/project-files/art/).
- Tests: 167 GDScript tests (2575 checks), 22 Python tests.

## 0.26.1 addendum (2026-12-04): OpenAI art backend
- tools/art/generate_art.py: `--backend openai` (key from OPENAI_API_KEY, never printed; default model gpt-image-2.6-flare, `--quality low|medium|high`, JPEG output saved as .jpg), `--sample N` (a test batch spread over categories, champions first), `--dry-run`, `--api-base`, `--key-from-network` (a proxy network secret adds the key). Pictures in any format the game reads count as already made. A refused key (401) or an empty account (insufficient_quota) stops the run after one request; 429/5xx are retried with doubling waits.
- Verified: new Python test test_art_generator_openai_backend runs the script against a local mock API (retry, skip, key/credit stops); ComfyUI path re-run against the mock ComfyUI. 23 Python tests pass. No real OpenAI call yet: no key in the cloud environment, and api.openai.com is not on its network allowlist.

## Version 0.27 (2026-12-04): battle animations
- src/ui/battle_fx.gd: each render compares the board with the last one (plus Combat.fx, a new UI-only list of plays, casts and strikes) and animates the difference. Attackers lunge at their blocker or the enemy Nexus and spring back; a blocker strikes back at the same moment; struck units flash red and shake, with an impact ring and the damage number rising when the hit lands; the dead flash and fall away in their old place while survivors wait, then slide together; new units fly in from their owner's side; a resolving spell's card is shown between the two rows before its effect lands; Nexus hits flash the orb. Healing flashes green with a + number.
- Follows Settings > Battle effects (FX in the battle bar): full runs everything; reduced keeps flashes, numbers and fades without movement or shakes; off shows nothing.
- Board units now sit in fixed slots so animations (and the raised "attacking" offset) are not undone by the row layout.
- tools/anim_frames.gd records the animations frame by frame (used for screenshots/0.27/battle_animations.gif). The "battle" screenshot scenario was fixed (it stopped at the mulligan).
- Verified: 2608 checks, 0 failures, 169 tests; Python 23 passed; frames checked by eye.

## Version 0.28 (2026-12-04): tournaments and sandbox extras
- Battles > Tournament: a bot round robin (3 to 10 decks, 1 to 10 games per pairing, a won game is 1 point, ties go to the head-to-head result) or a single elimination bracket for 4 or 8 decks, best of 1 or 3. In a bracket you can enter your own deck: bots play their matches, yours open as normal battles, and the result goes back to the bracket (and into match history as a tournament game). The tournament is saved in the profile and resumes after a restart. Bot level and seed are set up front; the same seed gives the same tournament.
- Sandbox: "Attacks first" (you, opponent, or random by seed) and "Decks in list order (no shuffle)". Encounters can use the same fields ("first", and "no_shuffle" per side; see CONTENT_SCHEMA.md), and both validators check "first".
- Fixed the two static checks the 0.27 zip failed. With 0.28 the astralab feature list from the gap review is covered; next is the original archetype expansion.
- Verified: 2695 checks, 0 failures, 173 tests; Python 24 passed; screens checked.

## Version 0.29 (2026-12-04): archetype expansion, batch 1
- Two original champions in archetypes the roster lacked, designed fresh (names, text, numbers and looks are our own): Idris Vellum of the Hushed Stacks, an archivist who makes the enemy discard the top of their deck and, levelled, wins outright if their deck is empty at Round End; and Sefa Lanternwake of Embervault, a lamp-keeper who revives the most recent fallen ally each Round End (levelled: two, and new allies get +1|+0).
- Each has a levelled form, a 25-card starter deck, 5 new cards, three star powers, a signature relic, a constellation, support cards and level rewards; both join every adventure's champion list and card pool. Source: tools/roster_batch5.py.
- The art list now has 349 rows (22 new) with hand-written original looks for both.
- tests/run_tests.gd accepts TEST_FILTER to re-run only some tests.
- Verified: 2736 checks, 0 failures, 175 tests; Python 24 passed; bot sims above; roster screens checked.

## Version 0.29.1 (2026-12-04): card art
- All 349 entries of the art list now have a painted picture (made with OpenAI's image API in a separate thread; Thomas approved the style): 216 cards and champion forms, 31 relics, 95 powers and 7 adventures, in art/. They replace the code-drawn art everywhere the game shows them. Pictures were shrunk to display size (91 MB to 50 MB); the originals are kept in the project files.
- make_art_list.py now carries the three prompt fixes from that run (a clearer face for Grask's ascended form, Tamsin's "clockwork contraptions", and a described hearth-stone amulet for Hearthstone Charm instead of its name).
- Verified: 2736 checks, 0 failures; Python 24 passed; screens checked.

## Version 0.30 (2026-12-04): relics and card items doubled
- 31 new relics (62 in all) and 18 new card items (36 in all), designed fresh around the archetypes: frostbite, self-damage, spells, equipment and forge, countdowns and landmarks, swarm, revive, deck-burn, discard and elusive tempo, plus a few universal ones. Relics: 10 common, 10 rare, 8 epic, 3 legendary. Items: 4 common, 8 rare, 4 epic, 2 legendary. Each carries an "archetype" tag. Every new relic joins every adventure's relic pool; items are offered from the full item list as before. Source: tools/relics_items_batch1.py.
- Card items can now have their own pictures (art/items/<id>), shown as an icon above each item offer and in the studio preview; Settings counts them. The studio preview also shows relic and power pictures.
- The art list has 416 rows; the 67 new ones (31 relics, all 36 items) each have a hand-written object description. They were painted at low quality to save cost ($1.70 in all), shrunk to 512 and ship in art/relics and art/items (kept out of git like the other pictures).
- Verified: 2847 checks, 0 failures, 179 tests; Python 24 passed.

## Moved to GitHub (2026-12-04)
- Code is now at github.com/coketom101/path-of-champions, renamed coketom101/Realmsworn on 2026-12-05 (main = 0.30 history). Work happens on branches merged through pull requests; see "Working in parallel" in CLAUDE.md.
- The 416 display-size pictures under art/ are now committed (56 MB, plain git, no LFS) so every branch and CI run has them.
- Content fragments: each kind also loads from `content/<pack>/<kind>/*.json` after `<kind>.json`, so batches can live in their own files (CardDB.content_files, validate_content.content_files).
- GitHub Actions (.github/workflows/tests.yml): content validator, Python tests and the Godot 4.7.2 headless suite on every PR and on main.
- Verified: 2852 checks, 0 failures, 180 tests; Python 25 passed.

## Expansion batch 2 (2026-12-04): landmarks, discard, spell copies, swarm
- Four original champions in LoR-style archetypes, designed fresh (names, numbers, text and looks are our own; nothing maps one-for-one to an existing card or champion):
  - Hollis Cairnwright of Cairnmoor (landmark builder): makes a Waymarker Stone when summoned, grows +1|+1 and adds a Cornerstone for every landmark you play; at 3 Cornerstones becomes Hollis, Keeper of Cairns (every landmark grants all allies +1|+1; Round End deals 1 to the enemy Nexus per landmark).
  - Vesna Charwick of Smoulderdeep (discard for power): every discard deals 1 to the weakest enemy; after 5 discards becomes Vesna, Kindled Voice (2 damage per discard, and discards and redraws at Round Start). Her cards pay with a discard: Burn the Notes, Ashreader, Feed the Flame; Kindled Script and Cinder Hound scale with cards discarded.
  - Caius Prismhand of Prismhold (spell copying): once per round a cast spell comes back to hand as a copy (1 Refraction); at 3 Refractions becomes Caius, the Thousand Panes (copies cost 1 less, twice per round).
  - Tibbet Moorwhistle of Burrowmere (swarm tokens): calls a Thistling (1|1) when summoned and every Round Start; at 6 Thistlings called becomes Tibbet of the Thousand Burrows (2 a round; when Tibbet attacks, all other allies get +1|+1 this round). Swarming Bite deals damage equal to your ally count.
- Each has a levelled form, 5-6 new cards, a 25-card starter deck, three star powers (1, 3 and 6 stars), a signature relic, a six-star constellation with bonus stars, support cards and level rewards (5, 9, 13); all four join every adventure's champion list and card pool. Source: tools/roster_batch6.py, which writes its own fragment files (content/base/<kind>/expansion_batch2.json).
- New effect: copy_to_hand {count?, amount?} creates copies of the event card (the spell cast, card played or discarded) in your hand, keeping items and dropping hand changes; amount lowers their cost. Schema, vocabulary and EFFECT_ENGINE.md updated.
- make_art_list.py reads fragment files too and has CARD_LOOKS for made-up creature and place names; the art list now has 461 rows. The 45 new pictures (29 cards at medium quality, 16 relics and powers at low) were made with the OpenAI API and ship at display size; originals are in the project files (art/generated/).
- Bot sims, The Ashen Road, 60 runs each: level 10 Caius 14, Hollis 11, Tibbet 10, Vesna 9 (roster range 0-25 of 30 at level 10, median about 7 of 30); level 1 Caius 4, Vesna 3, Hollis 1, Tibbet 0 (the whole roster struggles at level 1). Starter-deck round robin (10 games against each of the 27 others, normal AI): Hollis 46%, Vesna 45%, Caius 34%, Tibbet 32% (roster range 3-77%).
- Verified: 2979 checks, 0 failures, 186 tests; Python 25 passed; validator OK; roster screen checked for Hollis and Tibbet. Art cost $1.42 (45 pictures).
## Music (branch claude/project-thread-727zcx, 2026-12-04)
- 28 CC0 tracks (the picks from the "Add free licensed music" thread, Thomas approved) ship in assets/music as normal Godot imports, so they go into exported builds. Re-encoded to Ogg quality 1: 22 MB instead of 38 MB. The boss piece's opening and loop are one file that loops at 39.724 s, so the intro plays once without a gap.
- Tracks are content: content/base/music.json (kind "music", CardDB.music). Each has credits, "slots" (menu, map, battle, boss, final_boss, victory, defeat, shop, healer), optional "regions" / "adventures" for map music, "loop", "loop_offset" and "volume_db". Pools rotate, so battles take turns between the 4 battle tracks, maps between 3, and so on.
- src/content/music_library.gd (no UI, tested) picks the track: an encounter's or map node's "music" (track id or slot name), then the adventure's "music" ({"<slot>": id or list, "region": tag}), then regional tracks for the map (Frostmere: frost, The Rift: depths, Ashfall Keep and the Ashen Road adventures: war), then the slot pool. The last boss of a map, and every Nightmare boss, gets final_boss.
- src/ui/music_player.gd crossfades (1.5 s) between two players. main.music_request() names the moment (menu, map:<adventure>, shop/healer, battle:<n>, victory/defeat:<n>); a redraw with the same moment never restarts the music, and two screens with the same track keep playing it. Victory and defeat stingers play once; the screens after a battle wait for the stinger, a new battle cuts it.
- Music volume slider and Sound on/off drive it. The generated pad in sound.gd only plays when no tracks are loaded.
- Packs can ship music: music.json in the pack plus .ogg files (for example music/theme.ogg); the file must exist and the path stay inside the pack. Pack tracks join pools after the base ones and can be named by the pack's adventures and encounters.
- Credits screen (main menu, bottom right; also Settings > Sound) lists every loaded track with composer, licence and source; assets/music/CREDITS.md has the same.
- Both validators check music entries and every music reference.
- Verified: 2923 checks, 0 failures, 185 tests; Python 27 passed; ran the game under xvfb with the Dummy audio driver: the menu theme plays and crossfades to battle music.

## Sound effects (same branch, 2026-12-04)
- Thomas asked for free licensed sound effects that fit the theme. 38 sounds from 8 CC0 packs on OpenGameArt (Kenney's casino cards, interface, RPG and impact sounds; rubberduck's 80 CC0 RPG SFX; JaggedStone's Magic Spell SFX; StarNinjas' swords and shield blocks; lentikula's healing spell impacts), each licence checked on its page. 0.4 MB in assets/sfx as normal imports. tools/sfx/build_sfx.py makes them mono, trims, caps length and levels them, and writes assets/sfx/sfx.json (sound -> files, and credits).
- Sounds: click, draw (card slides), play (equipment: a blade drawn), summon (card placed), spells by speed (burst/focus quick, fast, slow big), attack (sword swings), block (shield blocks), hit, Nexus (low boom), death, level-up and heal (shimmer), reward (gem), shop buy and card removal (coins), map moves (footsteps), quest claims (reward). A sound with several files plays them in turn. Victory and defeat use the music stingers; the generated chimes remain for when no music is loaded, and any sound without files uses a generated clip.
- Credits screen lists the sound packs; assets/sfx/CREDITS.md too.
- Verified: 2958 checks, 0 failures, 187 tests; Python 28 passed.

## Astralab champions balanced (2026-12-04, branch claude/project-thread-akjnj4)
- Thomas's Aurelian, Malachar and Eternus (bundled packs astra_elight, astra_torment, astra_rev) won 94-100% against the base roster and 15-20 of 20 Ashen Road runs. tools/balance_astralab.py retunes them on top of the import (smaller keywords spread over fewer units, units on the curve, about a third of the healing, half the Awakening, a few higher costs, slower level-ups) and adds six star powers, a signature relic, a constellation and level rewards for each. After: 74-78% against the base field (best base champion 71%) and 3-6 of 20 on Ashen Road (base Sefa 14, Oren 10, Rhoswen 7). Before/after numbers and every change: BALANCE_ASTRALAB.md.
- New balance tool tools/champion_matchups.gd: each champion's starter deck against every base champion's (Play local rules), with games=, only=, vs=, level=.
- Tests: the Astralab pack tests follow the new numbers; new block "Astralab balance" checks the star powers, relics, constellations and that the powers run.
- Signature relic pictures (OpenAI, low quality, approved by Thomas) in art/relics/astra_*--relic_*.jpg at 512; originals in /mnt/project-files/art/generated/relics/. Careful: generate_art.py skips only pictures already in its --out folder, so pointing --out at an empty folder makes every picture of that kind again (it did here: 62 unneeded low-quality base relic pictures, kept in /mnt/project-files/art/generated/relics_extra_lowq/, not shipped). Generate straight into art/ or use --redo <ids>.
## Android version (2026-12-04, branch claude/project-thread-kfeqcc)
- Android export preset in export_presets.cfg ("Android": arm64, no internet permission, landscape, package com.pathofchampions.offline, version code 30, version name from application/config/version). project.godot: ETC2/ASTC texture import (required for Android), sensor landscape on handhelds, and the back gesture no longer quits.
- Card art in the APK: art/ has a .gdignore, so exports leave it out (Windows ships it beside the .exe). tools/android/stage_project.py copies the project to build/android_stage, takes the .gdignore off the copy and gives each picture a "keep" .import file, so the 416 pictures go into the APK as plain stored files and the game finds them at res://art as usual. tools/android/build_apk.sh stages, imports, exports and checks that the pictures are inside.
- Fix for every exported build: pictures were read with Image.load_from_file(globalize_path(res://...)), a disk path that doesn't exist inside an APK or .pck. ArtFolder.load_image now reads through FileAccess (png, jpg, webp).
- Touch support (src/ui/touch_input.gd, added by main): long-press shows what hovering shows (the enlarged card and keyword boxes in battle, detail panels, tooltips) and cancels the tap; buttons and panels inside scroll lists pass drags on so lists scroll by finger; the back gesture closes a popup or tooltip or presses the screen's Back button (UITheme.back marks it); buttons are at least 40 px tall and chips, tabs and Back buttons are bigger (UITheme.touch); on Android the view fills the screen (layout at least 1280x800, wider on long phones, no black bars). Desktop behaviour is unchanged (touch support is off without a touch screen).
- Packs > Browse uses Android's own file picker on Android (Godot reads the content:// file it returns).
- Signing: tools/android/debug.keystore (debug key, password "android") is committed so every build installs over the last one and keeps saves.
- CI: .github/workflows/build-android.yml builds the APK on every PR and on main and uploads it ("android-apk").
- Verified here: Godot headless suite, Python tests, an APK export (416 pictures inside, signature checked), the same export as a .pck run by desktop Godot (content, bundled packs, art and pack textures all load from res:// inside the pack; the game starts with no errors), and tools/touch_check.gd under xvfb at 1778x800 (long-press shows the card without playing it, a tap plays it, the back gesture leaves Settings). Not verified: a real phone or tablet, or an Android emulator (neither is available in the build environment).
## Power Fantasy levels (2026-12-04)
- Settings > Power Fantasy picks Normal, Heroic or Mythic. It is a layer on top of the card data (no card was changed), so it reaches every champion and card, including pack champions and future ones. Adventures and encounters use it; local, tournament, tutorial and sandbox battles stay as printed. A battle keeps the level it started with (resume and undo replay the same numbers); the next battle picks up a changed setting.
- Levels live in content/base/power_levels.json (src/engine/power_fantasy.gd reads them). Each has a player and an enemy block: unit_stats and champion_stats (summoned Power and Health, also the stat change of level-ups and transforms), effects (damage, healing, drain, forge and buff numbers), power_effects (extra for star powers and relics), nexus, level_up_needed (level-up thresholds) and level_up (an extra payoff: +Power|+Health, keywords, full heal). Draws, mana and counts never scale.
- Heroic: your champions x2, followers x1.5, effects x1.5, star powers x2, Nexus x1.5, level up in 3/4 of the time with +2|+2 and a full heal; enemies x1.2 with Nexus x1.25. Mythic: champions x3, followers x2, effects x2, star powers x3, Nexus x2, level up in half the time with +4|+4, Overwhelm and a full heal; enemies x1.4 with Nexus x1.5.
- Hand cards show the stats they will be summoned with; the AI counts scaled damage. An adventure keeps the unscaled Nexus after a battle (Combat.base_nexus).
- Battle animations: damage of 5+ shows a bigger number and burst, 10+ a huge golden one; champion level-ups get a golden flourish (flash, pop, double burst and a LEVEL UP banner) at every power level.
- Sims (tools/simulate_adventure.gd power=normal|heroic|mythic; champion level 1, no stars, relics or packs, 10 runs per champion per adventure, all 28 champions on the 7 base adventures, 1960 runs per level): Normal 5%, Heroic 59%, Mythic 78%. Main adventures: Normal 5-9%, Heroic 68-84%, Mythic 85-93%. Nightmares: Normal 0%, Heroic 16-20%, Mythic 46-48%. Weakest on Mythic: Skarn, Hessa, Rhoswen (63-64%); strongest: Oren, Sefa, Veyra (90-94%).
- Verified: 3187 checks, 0 failures, 204 tests (power fantasy block: 5 tests); Python 32 passed; screens checked (Settings, a Mythic battle: screenshot scenario mythic_combat).

## Game feel quick wins (2026-12-04): drag to play, aim arrow, held numbers, impacts, level-ups, round banner
- Audit (headless screenshots and frame recordings): the battle screen is rebuilt after every move (about 12 ms, so not slow), which showed final health and Nexus numbers before the hits landed, reset hover, and gave a one-frame jump before animations start. Planned next: a live board that updates in place and plays combat strike by strike.
- Held numbers: BattleFx.hold() puts the old health and Nexus values on the new widgets before the first frame; play() lands each new value as its hit lands, with a swell of the health badge (CardWidget.stat_pop) or the Nexus number (HudWidgets.pop). Arriving units stay hidden until they fly in.
- Impacts (full effects only): Nexus hits shake the whole battle screen (quake_for(amount), 4-16 px; a new shake replaces a running one and always returns home); hits of 4+ on a unit or 3+ on a Nexus freeze time for 0.07 s (hit-stop through Engine.time_scale, restored to its earlier value, so tools that slow time keep working); damage numbers (sized by the Power Fantasy hit sizes) punch in big and settle.
- Hand: a hovered card rises from its bottom edge, straightens and comes to the front (CardWidget.lift_home/lift_rot).
- Drag to play (src/ui/aim_layer.gd): drag a card above the hand to play it (your board glows as the drop zone); a card that needs a target rises and aims the arrow, and is cast on the target you drop it on; anything else puts it back. Clicking still works. The layer never changes the battle: main turns a drop into an action for _do().
- Targeting arrow: a curved arrow with running lights from a chosen spell, Challenger attacker or blocker to the pointer; it snaps gold to valid targets and turns red over others (main.aim_source()).
- Play arc: the card you play flies from where it left your hand (or where you dropped it) to its board slot and lands with a thud; your spells rise from the hand into the middle (main.play_origin).
- Big moments: a ROUND n banner with whose attack it is (YOUR ATTACK / ENEMY ATTACK, plan step "round"); the level-up flourish from the Power Fantasy work now also shakes the screen.
- Preview GIFs: /mnt/project-files/feel/.
- Verified: 3012 checks, 0 failures, 189 tests; Python 25 passed; validator OK. Feel (timing, drag, shake strength) still needs a person with a real mouse; frame rates on Windows are unchecked.
## Windows build (2026-12-04)
- export_presets.cfg has a "Windows Desktop" preset: PathOfChampions.exe + PathOfChampions.pck (not embedded) + PathOfChampions.console.exe (same game with a console for error output). Product name, description and an original icon (assets/icon.ico, drawn by tools/make_icon.py) are written into the .exe; its file and product version come from project.godot `config/version` (0.30 -> 0.30.0.0). A test checks that `config/version` equals main.VERSION, so a version bump changes both.
- What goes where: scripts, scenes, the font, bundled pack pictures (imported) and every content JSON (include_filter "*.json": base content, fragment folders, bundled packs, tutorials) are in the .pck; tests/, tools/ and build/ are left out. art/ has a .gdignore, so the 416 pictures ship as an "art" folder beside the .exe, which ArtFolder already checks first (players can drop in more there). Saves, settings, user packs and studio exports stay in user:// (%APPDATA%\Godot\app_userdata\Path of Champions - Offline Edition).
- `--smoke-test` (src/build/smoke_test.gd, started at the end of main._ready): checks base content, bundled packs, tutorials, art pictures and pack art, music tracks and sound effects (imported .ogg in the .pck), the profile save, a save round trip, a pack export and import in user://, and a bot battle; prints "SMOKE ..." lines and exits with the number of failures.
- tools/windows/build_windows.sh exports, copies art/, "HOW TO RUN.txt" (tools/windows/HOW_TO_RUN.txt) and the font licence, and zips the folder. .github/workflows/build-windows.yml runs it on demand and on `v*` tags, uploads the folder as an artifact, then runs the smoke test with the .exe on a windows-latest runner.
- Verified in the cloud: the exported .exe carries the icon and version info (read with pefile); the exported .pck run by Godot's Linux release engine passes the smoke test (13/13 after the rebase onto music, sound effects and expansion batch 2), a content fragment folder loads from the .pck, and the windowed game draws the main menu with pack art. Wine crashes on start in the cloud container, so the .exe itself was not run here; the GitHub Windows job is the first real-Windows run. Not checked: a GPU window on Windows, audio, input, SmartScreen.
- Verified: 3198 checks, 0 failures, 206 tests; Python 32 passed (after the rebase onto main with music, sound effects, expansion batch 2, the Astralab balance, Android and Power Fantasy levels; Windows is [preset.0], Android [preset.1]).

## Roster batch 7 (2026-12-04): Garrow, Ilse, Kettu
- The first three champions from the design pipeline (docs/designs/champion_designs_pipeline1.md), picked as the most distinct and needing no engine work. Original names, text and looks.
  - Garrow Thane of Cairnreach (lone champion): grows +1|+1 and adds Vigil at Round Start while he is your only ally; blocking alone gives +2|+0 this round. At 3 Vigil becomes Garrow, the Pass Unbroken (6|8 Tough, Overwhelm; alone: +2|+0 and Barrier each round, draws when he attacks). Spell deck around him: Summit Horn draws him, Cairn Oath is permanent while he is alone, Pass Collapse hits harder with no company. Cairn Echoes (Ephemeral) block early and are gone by Round Start, so he is still alone.
  - Ilse Morrowlark of Lark's Rest (First Light): bonuses for the first card you play each round, using the existing cards_played_round counter (no engine change). At 4 Dawns becomes Ilse, Morning Bell (the first card each round gives allies +1|+0 this round and draws 1).
  - Old Kettu of Barrowback Steppe (ramp): gains a mana gem when summoned; levels when a round starts with 8+ gems; levelled 8|8 Titanic, Overwhelm, makes the costliest card in hand 1 cheaper each Round Start. Barrowback Titan (9 mana 9|9) and Quake Stride finish games.
- Each has a levelled form, 5-7 new cards, a starter deck (30, 27, 27), three star powers, a signature relic, a constellation whose star 4 gives the champion card an item, support cards, and level rewards at 5, 9, 13 and 20 (20 puts an item on one of their cards). All three join every adventure. Source: tools/roster_batch7.py (fragment files content/base/<kind>/roster_batch7.json).
- Tuning from the design: Garrow costs 3 (3|5) instead of 4 and gained the block bonus, Cairn Echo and Roll Call (he won 1 of 60 at first); Ilse levels at 4 Dawns, her base growth is this round only and the levelled buff is +1|+0; Kettu's levelled form is 8|8 and cuts 1 instead of 2; Barrowback Titan deals 2. The design doc keeps the original numbers; the JSON is the source of truth.
- Bot sims, The Ashen Road, level 10, 60 runs each: Garrow 17, Ilse 25, Kettu 28 (whole roster today 0-52, median about 17).
- Art: CHAMPION_LOOKS, CARD_LOOKS and OBJECT_LOOKS entries added and the 35 pictures generated (OpenAI, cards medium, relics and star powers low), shrunk to display size in art/; originals in /mnt/project-files/art/generated/. Spend is logged in /mnt/project-files/art/spend_log.csv.
- tools/art/generate_art.py: with --out pointing somewhere other than art/, pictures the game's art folder already has are now skipped too (--include-game-art makes them anyway). An empty scratch folder had made it redraw 47 existing champion cards.

## Live board (2026-12-04): strike by strike, no jumps between moves
- Strike by strike: each strike in Combat.fx now records what it left behind ("hp" for a unit, "nx" for a Nexus; UI-only, not cloned or saved). BattleFx.plan makes one hit per strike that lands, each starting where the last one left the number, so two attackers tick the Nexus down twice instead of once; anything else (Overwhelm spill, Last Breath, healing) lands once the fighting is over. Strikes are 0.28 s apart (was 0.2) so each one reads. Big single strikes still freeze and shake.
- No jumps: with effects on, the old battle screen stays on top (reparented to a holder) while the new one is laid out hidden; the swap happens in the same frame the animations take hold, so dead units no longer vanish and survivors no longer jump for a frame.
- Hover kept: after a move, the hand card under the pointer is lifted again straight away (main._restore_hover; dropped when the pointer leaves).
- Verified: tests below; frame captures checked for the combat, drag and play arc.

## Combat outcome previews and spell telegraphs (2026-12-04)
- src/ui/combat_preview.gd (no UI, tested): predict(game, me, attack_group, blocks) runs the battle forward on Combat.clone() with public moves only (your attack or blocks, no blocks from the other side, passes) and returns which units take damage or die and what each Nexus loses. Modes: attack (while choosing attackers; the enemy is assumed not to block), block (your blocks as assigned), fight (blocks set) and stack (spells waiting: what they do if you let them resolve). main.preview is computed in _refresh.
- Drawn by aim_layer.gd: a skull on units that die, "-N" on units that are hurt, "-N" (or "LETHAL") by the Nexus; "if unblocked" while you are choosing attackers.
- Spell telegraphs: each waiting spell with a target gets an arrow from its side of the table to the target, labelled with the spell's name (purple for the enemy, blue for yours), with the preview showing what it will do.
- Known limit: the preview assumes nobody casts anything more; effects that pick at random use the clone's copy of the random state.
## Keywords batch 1: engine (2026-12-04, branch claude/project-thread-mx4zlp)
- Thomas asked for more keywords and playstyles (steal, recruit, spawn, blade-dance style attacks, stacking keywords, champion keywords), all with our own names and rules. Target he set: 60-75 keywords, 60-70% of units with one, unique icons for all. Audit before: 34 keywords, 42% of collectible units, 20 keywords on at most one card (tools/keyword_audit.py prints this).
- Engine (details in EFFECT_ENGINE.md "Keywords batch 1"): stacking keywords with visible counts (Sunder, Bloom, Wither, Ember, Brood), champion keywords (Oathbound, Rivalry, Legacy), Pickpocket and Muster; ops add_stacks, spend_stacks, cleanse, steal_unit (Seize), steal_card (Filch), recruit, volley; values stacks/spent/cost; keywords.json fields stacking, harmful, ai_value, stat_per_stack (the in-game validator accepts them). Most new keywords are data (keyword abilities); Wither, Oathbound, Rivalry and Legacy have engine rules.
- AI: unit value uses each keyword's ai_value (per stack), curses count against a unit, and the new ops are scored. Studio: the new ops, conditions, triggers and counters appear in the rule builder (param kind "zone" for steal_card). Battle: units show "Sunder 3" style counts and a RIVAL marker.
- Tokens: base:volley_blade (Spectral Blade), base:broodling in content/base/cards/keywords_batch1.json.
- Next: supporting cards, relics and champions for each new keyword, spreading unused keywords onto cards, keyword icons, then keyword batch 2.
- Verified: 3293 checks, 0 failures, 209 tests (block "keywords batch 1": 5 tests); Python 33 passed; validator OK.

## Roster batch 8 (2026-12-04): Aldous, Mordaunt, Corra, Liesl
- Four more champions from docs/designs/champion_designs_pipeline1.md, original names, text and looks, no engine changes. Source tools/roster_batch8.py (fragment files content/base/<kind>/roster_batch8.json); all four join every adventure.
  - Aldous Graymourn of Duskmarrow (pay with your own Nexus): Toll cards take health from your Nexus (never below 1) and count it as Toll; Ledger of Years hits for the Toll paid, Duskmarrow Collector and Last Coin get Lifesteal once your Nexus is at 10 or less. Levels at 8 Toll into a 6|5 Gloom Lifesteal that gives allies Gloom and drains with them.
  - Mordaunt Vale of Bleakfold (stun the blocker, attack with Fearsome): stuns the strongest enemy when summoned; Fearsome allies hitting the Nexus add Dread. Levels at 3 Dread; levelled he stuns the strongest enemy whenever he attacks. Fog Lamb, Fog Lullaby, Moor Hound, Shepherd's Crook (equipment) and Herd the Nightmares.
  - Corra Tallowmere of Magpie Row (big hand): +1|+1 this round per 2 cards in hand; at Round End adds Hoard with 5+ cards, otherwise draws. Levels at 3 Hoard. Heap of Heirlooms' Power is your hand size, Interest Due hits for half of it, Magpie Fence and Keepsake Peddler grow while the hand is full.
  - Liesl Vantorre of Loomhaven (created cards): Augment champion who Conjures; Loose Threads, Pattern Apprentice and Tapestry Golem make cards, Fray the Edges counts them. Levels at 7 cards created; levelled she makes created cards cheaper and Conjures a unit each Round Start.
- Tuning from the design (the JSON wins): Mordaunt 4|5 and levels at 3 Dread, cheaper Fog Lullaby, sturdier Fog Lamb and Moor Hound (he won 1 of 60 at first); Corra's threshold is 5 cards, her buff is +1|+1, she draws when short, Magpie Fence replaces a draw spell (0 of 60 at first); Liesl levels at 7 and Tapestry Golem makes one Thread.
- Bot sims, The Ashen Road, level 10, 60 runs each: Aldous 23, Mordaunt 32, Corra 21, Liesl 36 (roster median about 17).

## Roster batch 9 (2026-12-04): Maren, Anselm, Oswin
- The last three champions of docs/designs/champion_designs_pipeline1.md, original names, text and looks. Source tools/roster_batch9.py (fragment files content/base/<kind>/roster_batch9.json); all three join every adventure. Base roster cap is 40 (Thomas, via the coordinator): after batch 10 (Rosalind, Hesper) new champions go into content packs.
  - Maren Quillwater of Wellmoor (healing): every heal adds Mended (only real heals count); heals all allies 1 at Round End. Levels at 6 Mended into Maren, the Water Answers: heals also deal 1 to the enemy Nexus (twice each round), Round End heals 2.
  - Anselm Rook of Ebbmarch (recall and replay): Turning Tide recalls an ally 1 cheaper and adds a Return; Tide-Pilot, Dockside Recruiter and Salt Cache have When summoned effects worth replaying. Levels at 3 Returns; levelled, every ally you summon gets +1|+1.
  - Oswin Drownbell of Brinechapel (self-Toss and Deep): Tosses your own deck, never below 8 cards; Sunken Toll and Low Tide Prayer get stronger at 15 cards or fewer. Levels after 12 Tossed.
- AI: recalling your own unit now scores well when the unit has a When summoned or Play effect and you have the mana to replay it (AIPlayer._worth_replaying); otherwise it is still avoided.
- Tuning from the design (the JSON wins): Maren 2|3, levels at 6, levelled ping twice a round and no Lifesteal, Tidewell Rite costs 5 (she won 46 of 60 at first); Anselm 3|3 and levels at 3 Returns (13 of 60 at first).
- Bot sims, The Ashen Road, level 10, 60 runs each: Maren 30, Anselm 23, Oswin 33 (roster median about 17).
- Art: 33 pictures (cards medium, relics and star powers low); spend logged in /mnt/project-files/art/spend_log.csv.

## Draw and mana animations (2026-12-04)
- Draws: BattleFx.snapshot keeps your hand; new_hand_cards(before, after) finds the cards that joined it (drawn or created). Each one is hidden by hold() and then slides out of your deck pile, small and tilted, turning into its place in the fan (0.12 s apart). Reduced effects fade them in.
- Mana: snapshot keeps [mana, gems, spell mana] per side; a "mana" step blends the row from the old values to the new ones: spent gems fade with a glow, refilled and new gems light up, spell mana the same (HudWidgets.hold_mana/play_mana, mana_t).
- Lesson for tweens: a property tween that shares a parallel step with a callback reads its start value before the callback runs, so start values are given with from().

## Spell target preview (2026-12-04)
- While you aim a card at a target (drag or click-then-point) or drag an untargeted card over the board, the board shows what it will do before you let go: a skull on units that die, a damage pill on units that live, plus "+N" heals, "+a|+b" stat changes, "Stunned", "Frozen" and "Leaves" (recalled or obliterated), and Nexus damage or LETHAL by the orbs.
- CombatPreview.predict_play(game, me, action) plays the card on Combat.clone() and lets the other side pass once (public moves only), then CombatPreview.compare() lists the changes. Played during a fight, it includes the fight. main.play_preview(index, target) caches it per card, target and battle step; AimLayer.current_preview() picks it over the fight preview while you aim; AimLayer.marks_for(outcome) turns an outcome into icons (tested).
- Damage is now measured from the unit's damage counter, so Tough and stat buffs are read correctly (Cinder Bolt on a Tough unit shows -2).

## Roster batch 10 (2026-12-04): Rosalind, Hesper (base roster complete at 40)
- The last two base champions, from docs/designs/champion_designs_pipeline2.md, original names, text and looks. Source tools/roster_batch10.py (fragment files content/base/<kind>/roster_batch10.json). A test checks the base game has exactly 40 champions; new ones go into content packs (expansion1).
  - Rosalind Vey of Chorale Hollow (stance swap): four forms. Anthem rewards playing units, Dirge rewards casting spells; she swaps at every Round End unless Held (Hold the Note), and Key Change swaps her at once (a key_change counter her forms read on spell_cast, so no new target was needed). Both add Harmony; at 5 she levels into the matching stance (Crescendo, Requiem), whose Chord (a unit and a spell in the same round) Rallies or draws.
  - Hesper Vane of Gale Point (charge and release): Charge builds each Round Start and with each spell; Open the Lamp spends it all on one enemy plus half (up to 5) to the Nexus, drawing 1 if 6 or more was spent. Levels at 8 Charge stored; levelled she releases by herself at Round End with 10 or more (all enemies at 15).
- Engine: transforming into a champion card keeps the items on the card (Combat.transform), so star and level items survive Rosalind's swaps.
- UI: card details now list the custom counters a card's own rules use ("Your counters: Charge 4"), next to the level-up progress (CardView.counter_lines). Internal helpers (chord_*, gf_*, key_change) are hidden.
- Tuning from the design (the JSON wins): Rosalind 3|4 (Dirge 2|5), levels at 5 Harmony, sturdier starter deck (5 of 60 at first); Hesper 3|5, levels at 8 Charge instead of a Great Release (the bot spends Charge early and never levelled), Open the Lamp draws instead of counting releases, Storm Kite 2|3, Lamp Warden 4|5 (1 of 60 at first).
- Bot sims, The Ashen Road, level 10, 60 runs each: Rosalind 26, Hesper 19 (roster median about 17).
- Art: 24 pictures (cards medium, relics and star powers low); spend logged in /mnt/project-files/art/spend_log.csv.

## Branching level-ups and the level-up card flip (2026-12-04)
- Engine: champion cards can have `level_paths` (several forms) instead of `level_up`. The first path whose counter is reached wins; paths that finish together, or share a counter, let the owner choose (a "path" choice answered with "choose"). Paths can need a power (`requires_power`, so constellation stars unlock paths) or effect-engine `conditions`, and forms can chain further. The path taken is recorded per unit and side; the new condition `took_path` lets star powers, relics and cards react. Items carry over to every path's form. Details in EFFECT_ENGINE.md "Branching level-ups".
- AI: rates each form from its card data and personality (AIPlayer.path_score); Hard tries each pick on a copy. Studio: LEVEL UP has three modes (none, one form, branching paths) with add, remove and duplicate per path, counter, form, required power and conditions. Validators (in-game and tools/validate_content.py) and the schema check paths. Card details show progress on every open path; the choice panel names each path.
- Content (tools/level_paths_showcase.py): Kael picks Apex Hunter or the new Pit Warlord at 2 kills; Corvin becomes Lord of the Fen (4 allies die) or the new Ferryman (4 enemies die), whichever comes first, and his 6-star power adds a Ferryman-only part; Rhoswen's Unfallen form goes on to Dawnwarden (7 blocks) or, with her 3-star power, Lantern Saint (5 allies survive damage). 4 new pictures (medium, $0.20 incl. 2 redos).
- Animation (src/ui/battle_fx.gd): a levelling champion keeps its old face until its moment, then rises, turns edge-on and comes back as the new form with light rays, two bursts, "LEVEL UP" and the path name; the new form's extra Health lands with the flip instead of as a heal. Reduced effects: just the turn. A chain of forms in one move flips once. Record: tools/anim_frames.gd -- <dir> full level_up; screenshot scenario "level_paths" shows the choice panel.
- Balance (tools/champion_matchups.gd, 6 games vs each of 37 champions, before -> after): Kael 31% -> 32%, Corvin 45% -> 43%, Rhoswen 47% -> 49% (within noise).
- Tests: block "branching level-ups (level_paths)", 7 tests.
## Regional cards batch 1 (2026-12-04): nine regions, 213 general cards
- Nine base regions, each grouping 3-5 champion homelands: Crimson Reach (Veyra, Kael, Grask, Aldous), Iron Dominion (Sorvane, Varek, Tova), Frostmere (Ysolde, Rhoswen, Garrow, Kettu), Gearhaven (Tamsin, Specimen V, Skarn, Liesl, Idris), Cinderholt (Orla, Hessa, Vesna, Sefa), Hollowfen (Corvin, Gorm, Vel'Zhar, Mordaunt, Rosalind), Saltspire (Nerra, Oswin, Anselm, Corra, Hesper), Starweald (Mirela, Lio, Caius, Ilse, Kaito), Thornwild (Oren, Brisa, Hollis, Tibbet, Maren). A champion's `region` is now the region; the old value is kept as `homeland`. Mapping in tools/regional_cards_batch1.py (HOMELANDS, assign_regions); switching back only needs `region` set from `homeland`.
- 213 general collectible cards (22-25 per region: units, spells, landmarks, equipment; mostly common, some rare, a few epic, one legendary each), all original. Source tools/regional_cards_batch1.py, fragment files content/base/cards/regional_<region>.json, every card in every base adventure's pool. Each card prints its `region`.
- Keywords: collectible units with a keyword went from 42% to 70%. Every keyword is on at least 8 cards counting the keywords thread's 24 keyword cards (Brood, Rivalry, Legacy and Muster stay light; that thread is building their archetypes).
- Card rewards now favour the run's regions (AdventureRun._favour_regions): 2 of every 3 offered cards come from the regions of the champion and its supports, the third from the whole pool. Adventure setting `regional_offers` (default 2; 0 turns it off). Shops use the same offers.
- Balance: tools/regional_sim.gd builds a deck per region and plays 3,000 bot games (regions against each other and against starter decks). After tuning, region decks win 41-62%, no stalls, and no card wins far above its deck except a few expensive late-game cards (they are played in long games). Re-run after changes: `godot --headless --path . -s tools/regional_sim.gd -- 24 normal region=Frostmere`.
- Quality pass before merging: cut 6 near-duplicates (a second Vulnerable lookout, a second plain Muster unit, two Lurk-only bodies, a third Double Attack monk, a keyword-only lamplighter); gave every keyword-only body a small ability that ties into its region (e.g. Molten Charger gains Ember on Nexus hits, Spectral Hound leaves a Wisp, Mossback Toad Blooms when it survives); spread Pickpocket and Lurk over several regions instead of five elusive thieves; renamed cards whose names were too close to existing card-game names (Rimefall, Raid the Hold, Strip for Parts, Pikeline Lancer, Sandpit Veteran, Duel Marshal, Wound for Wound).
## Adventure powers batch 2 and power rules (2026-12-04)
- Thomas asked for many more adventure powers with variety and art. With the polish thread's batch 1 (48) and this batch, a run can now offer 192 powers (was 9): this batch adds 97 universal powers (33 common, 33 rare, 19 epic, 12 legendary) and one power for every base champion (38), all original designs. Source tools/powers_batch2.py (fragment files content/base/powers/adventure_powers2.json and champion_powers2.json; the JSON wins after tuning).
- Coverage: every archetype (frostbite, self-damage, spells, equipment, landmarks, swarm, revive, deck-burn, discard, heal, hand size, created cards, lone champion, first card, ramp, Toll), keyword batch 1 (Sunder, Bloom, Wither, Ember, Brood, Oathbound, Rivalry, Legacy, Volley, Pickpocket, Muster), keyword batch 2 (Thorns, Grudge, Momentum, Scavenger, Spellbound, Omen, Afterimage, Martyr, Ascendant, Inspire/Herald, Brimming, Undertow, Mantle/Echo of Legend, Warcry) plus Elusive, Challenger, Tough, Fearsome, Overwhelm, Barrier, Lifesteal, Last Breath, Stun. Economy powers give gold, max Nexus, rerolls or a revive.
- Merged with batch 1: 4 of this batch's powers duplicated batch 1 and were dropped (Whetted Ranks, Grave Candles, Leaky Inkpot, Loose Pockets); 7 that overlapped were reworked (Quilted Coats, Hoarfrost Road, Ravenous Tide, Endless Winter, Champion's Crest, Champion's Ascent, Warlord's Banner); id clashes renamed (Steady Breath, Blade Tempest, Giant's Footfall, Shallow Graves). Prerequisites point at batch 1 powers too (Hollow Choir needs Grave Whispers, Shallow Graves, Ancestor Bell or Restless Dead).
- Power rules (AdventureRun "power rules", documented in CONTENT_SCHEMA.md): `universal` (joins every adventure's pool, no adventures.json edits), `champion`/`champions` (only for that champion or a support), `requires` (another power, any of several, N deck cards with a tag, N powers held), `excludes` (both ways; the three Pacts exclude each other; Late Bloom excludes Mana Well and Star Well), `weight` and `synergy` (offers lean toward powers your deck fits), `stack` (take a power again; each copy fires with its own limits; the run sidebar shows "x2"), `on_gain` and `after_win` (gold, heal, max Nexus, rerolls, revives). The in-game and Python validators check them. Reward cards name a champion power as "<Champion> power". Batch 1 powers can use the same fields.
- Balance: tools/power_sim.gd plays each power with 10 champions against the foes of the five normal adventures (24 battles each, same seeds with and without the power), then hand-picked combos plus every pair of legendaries. Report: docs/balance/powers_batch2_sim.md. Baseline win rate is about 70% (bot vs bot). First pass flagged 13 powers; tuned: Gilded Glove (rounds 3 and 5 only), Thieves' Guildmark (from round 3, buff once a round), Seed Packet (first two summons), Unwritten Margins, Star-Reader's Ink, Pact of Fury (1 self-damage, was 2), Pact of Plenty (reworked), Thornskin Draught (spares 1-Health units), Scrap Heap and Bell Below (counters instead of cards that hurt the bot), Giant's Footfall (cost 5+). Second pass on the merged pool (192 powers, baseline about 63%): tuned 11 powers, mostly batch 1 Round Start powers that fired every round (Endless Column, Unwritten End, Restless Dead, White Silence, Call to Arms, Cold Snap, Muster Drums, Rummage Sale) plus Warlord's Banner, Blight Dust and Pact of Stone; before/after numbers at the end of the report. Batch 1 tunes were made in the JSON (the JSON is the source of truth; tools/powers_batch1.py would undo them). No power errors or stalls in any battle. Strongest left: Everwinter (+29, legendary, within its +35 line), White Silence (+25, epic) and Thieves' Guildmark (+26, legendary).
- Art: 139 icons (OpenAI, low quality, $3.48, logged), 512 px in art/powers, originals in /mnt/project-files/art/generated/powers; looks in tools/art/power_looks.json (make_art_list.py reads it).
- Tests: block "adventure powers batch 2" in run_tests.gd (content valid, pool and champion rules, requires/excludes/stack/on_gain/after_win, stacked copies fire twice, a bot battle with every power). Four roster tests now count only `kind: star_power` powers as star powers.

## Battle lane (2026-12-04)
- While a fight is declared, or you are lining up an attack, the units in it leave the bench and face each other in the lane as big full-art cards (140x192, the art fills the card with stats and keywords on top): each attacker above or below its blocker, or an empty place marked OPEN (attack planning) or UNBLOCKED. A gold crossed-blades mark sits between each attacker and its blocker. Units not in the fight wait on a small bench at the left of each row (overlapping when there are many); both benches have the same width so the pairs line up.
- main.combat_pairs() lists the pairs (declared attacks with your planned blocks, or attack_group with challenges); _fill_battle_lane builds both rows; lane_card_size(n) shrinks the cards so six pairs still fit; bench_width() follows the fuller side.
- A finished fight stays in the lane while its blows play out (fight_lane, held for that battle step only and only with effects on), then the survivors glide back to the bench. BattleFx.play now also animates a size change (bench to lane and back), not only the position.
- The cards use CardWidget, so the full-art frame from the polish thread applies to the lane automatically when it lands.

## Reward card flips (2026-12-04)
- Reward offers arrive face down and turn over one after another (src/ui/reward_reveal.gd): each card narrows to its edge showing a card back, then opens on its face. Rare and better rewards finish with a ring of light in their rarity colour; legendary ones add rays and the reward sound. Reduced effects fade the faces in; effects off shows them at once.
- Played once per offer: adventure_screens.revealed_offer remembers the offer it has shown, so redraws do not replay it and a reroll (a new offer) does. Rarity comes from the power, relic or item; support champions are legendary, champion cards epic, other cards common (AdventureScreens.reward_rarity).

## Full-art card frames and readable rules text (2026-12-04, polish thread)
- CardWidget (src/ui/card_widget.gd) is redrawn in the game's own full-art style. The picture (or the procedural scene) fills the card; a dark veil rises from the bottom; the name sits on a ribbon banner with Power (amber cut diamond) and Health (crimson hexagon) set into its ends; the cost is a sapphire in an eight-pointed gold ring. Units have a steel frame, champions a gold double frame with crest and corner flourishes. Spells show their picture in a pointed arch whose frame colour and keystone glyph give the speed (Burst amber flash, Fast violet chevrons, Slow blue hourglass, Focus teal ring), so speed never relies on colour alone. Landmarks sit behind a battlement skyline, equipment in a shield. The API is unchanged (setup(info, mark, compact)); compact board cards keep big stats, keywords and the banner.
- The text panel grows with the text: font shrinks down to a floor before the art gives up more than its top 44%; long names shrink to fit the banner and split over two lines when one line would be too small.
- Rules text is highlighted by src/ui/card_text.gd (pure, tested): trigger labels bold, keyword names gold, rules words (Stun, Recall, Foresee, Countdown...) blue, stat changes green/red (blue/orange in the colour-safe palette). The hover panel explains up to three keywords and rules words named in a card's text (CardText.glossary).
- Tests now live in separate files too: run_tests.gd finds tests/suites/*.gd (base tests/suite.gd) by itself, so branches stop editing the end of one shared file. First suite: tests/suites/card_frames.gd.

## Adventure powers batch 1 and accessibility (2026-12-04, polish thread)
- 48 new adventure powers (tools/powers_batch1.py, content/base/powers/adventure_powers_batch1.json): 16 common, 14 rare, 12 epic, 6 legendary, across 16 playstyles (aggro, defence, spells, equipment, frostbite, self-damage, countdown, swarm, revive, deck-burn, discard, draw, champion, mana, universal). Each has an "archetype" tag, a picture (art/powers, low quality, $1.20) and is in every adventure's power pool; every adventure can now roll legendaries (power_weights legendary 1). Before this batch the adventure pools held 9 powers. Tests: tests/suites/adventure_powers.gd (a full bot game with each power, no engine errors).
- Accessibility settings (Settings > Accessibility): card text size (Normal, Large, Larger: UITheme.text_scale), colour-blind safe colours (UITheme.colour_safe: blue/orange for gains, losses and playable glows; CardText "colour_safe" palette), and Reduce motion (UITheme.reduced_motion: no hover tweens; battle effects capped at Reduced).
- Keyboard play and rebindable keys (src/ui/key_bindings.gd, pure and tested; Settings > Controls). Defaults: Space pass/attack/block/confirm, Escape cancel or Back, A choose every attacker, Ctrl+Z/Ctrl+Y undo/redo, S skip, L log, 1-9 and 0 play hand cards. Rebinding swaps with an action that already used the key; Escape keeps the old key. main.handle_key(event) runs them (tests drive it directly). Tests: tests/suites/accessibility.gd.

## Map stops: upgrade, card removal, treasure, secret bosses (2026-12-04)
- Upgrade stops offer three different deck cards, each with an upgrade that fits it (content/base/items/upgrades.json: Honed +1|+1 for units and champions, Refined costs 1 less for spells, equipment and landmarks; items marked `"archetype": "upgrade"`, kept out of ordinary item rewards). The choice goes through the reward screen and flips like other rewards; rerolls work.
- Card removal stops remove up to `removals` cards for free on a full-deck screen (adventure_screens.show_removal, AdventureRun.why_cannot_purge/purge_card); never the champion, the deck keeps at least 10, and you may leave without removing anything.
- Treasure stops give their `reward`, by default 30 gold and a choice of rare or better powers (reward `min_rarity`, also usable on relic and power choices).
- Secret stops: a node with `secret` conditions (elites won, gold, powers, Nexus, visited stops) is hidden and unreachable until they all hold; the map shows a purple hint meanwhile and labels the stop SECRET once found. Frostmere has a secret boss, The Pale Sovereign, after both elite battles (epic or better relic choice).
- Generated maps (random, endless, daily) now include upgrade, removal and treasure stops; the studio map editor has the new types, Cards removed and a Secret stop section; both validators check them. New map glyphs: arrow on an anvil, struck-through card, chest.

## Keywords content 1 and the Expansion 1 pack (2026-12-04, branch claude/project-thread-mx4zlp)
- Thomas capped the base game at 40 champions (2026-12-04). Champions beyond that go in the bundled pack content/packs/expansion1 (id "expansion1", depends on base, ids "expansion1:", fragment files per batch so threads never share a file). Bundled and installed packs now load fragment files <kind>/*.json too (CardDB.load_user_pack, same order as base).
- tools/keywords_content1.py builds four champions for the keyword batch 1 playstyles, each with two forms, a 25-card starter deck, 1/3/6 star powers, a signature relic and a constellation (the roster batch 7 package): Tansy Gallowglass (thief: Pickpocket and Filch, stolen cards cost 1 less; levels after 5 steals), Seren Vael (blade-caller: Volley on attack, Oathbound followers; levels after 6 blades), Brannoc Emberjaw (smith: Ember every Round Start, Sunder; levels after 8 keyword stacks), Oriel Mossveil (grove witch: Bloom, Wither, Cleanse; levels after 8 stacks).
- In base (content/base/<kind>/keywords_content1.json, added to every adventure's pools): 24 keyword cards (6 per playstyle: steal, volley/Oathbound, Ember/Sunder, Bloom/Wither) and 8 universal relics (Thief's Glove, Borrowed Purse, Phantom Quiver, Oathstone Ring, Banked Coals, Splitting Maul, Gardener's Shears, Rotting Censer).
- Engine fix: a card steal's you_steal event has no event unit (it used to default to the listening unit).
- Bot sims (Ashen Road, level 10, 60 runs; roster median about 17): Tansy 16, Seren 13, Brannoc 15, Oriel 20. Tuning on the way: Seren's Volley 1 -> 2 and blades +1|+0 on Glinting Cut (was 4/60); Oriel's Wither only on summon, Seedling Sprite 2 mana, Rot Whisper 3 mana, Blight Tender withers one enemy (was 34/60).

## Keywords batch 2: engine (2026-12-04, branch claude/project-thread-mx4zlp)
- 16 more original keywords, mostly data (keyword abilities): Herald, Echo of Legend, Mantle, Warcry, Afterimage, Brimming, Undertow, Grudge, Momentum, Thorns N (stacking), Martyr, Scavenger, Omen, Spellbound, Ascendant, Inspire. 60 keywords now (target 60-75). Details in EFFECT_ENGINE.md "Keywords batch 2".
- Engine: ops summon_copy and inherit, trigger on_struck, condition event_card_is_champion, keyword field stat_from_count (Brimming, Ascendant), draw {champion: true}, count levelups.
- Verified: block "keywords batch 2" (2 tests).
- Brimming was first called Hoard; renamed because Corra (roster batch 8) already uses a Hoard counter.

## Keyword icons (2026-12-04, branch claude/project-thread-mx4zlp)
- One original icon per keyword (all 60), one shared style (gold emblem on a dark round badge), made with OpenAI at low quality from tools/art/keyword_icons.py (GLYPHS: one symbol per keyword; a Python test checks it covers keywords.json and that every icon file exists). Shipped as 128 px PNGs in art/keywords/base--<id>.png (tools/art/shrink_art.py copies display-size pictures out of /mnt/project-files/art/generated).
- ArtFolder kind "keywords" and ArtFolder.keyword_icon(id) (plain ids are base). The hover keyword boxes show the icon beside the name; Settings counts keyword icons. Card faces still list keywords as text (left for the battle board rework).
- New keywords need a GLYPHS entry and an icon: run keyword_icons.py, generate_art.py --backend openai --quality low on that CSV, then shrink_art.py --only keywords.
- Verified: test_keyword_icons_for_every_keyword and test_keyword_icon_list_covers_every_keyword.

## Keywords content 2, keyword spread 1 and content 3 (2026-12-04, branch claude/project-thread-mx4zlp)
- tools/keywords_content2.py: 35 base cards for the batch 2 keywords (two or more units per keyword, plus Herald's Summons, Fading Double and Briar Coat) and 6 universal relics (Herald's Horn, Saga Medallion, Briar Bracer, Grief Token, Omen Candle, Scavenger's Sack). Fragment files content/base/<kind>/keywords_content2.json; all in every adventure's card and relic pools.
- tools/keyword_spread1.py: four existing units got the keyword their champion's deck wants (Gluttonous Grub Brood 1, Veil Squire and Echo Duelist Oathbound, Bellows Hand Ember 1). Stats unchanged. A wider spread was dropped because the regional cards (PR 19) already lifted coverage.
- Coverage (tools/keyword_audit.py), with the regional cards: 255 of 348 collectible base units carry a keyword (73%; target 60-70%, over because every keyword card has one); a Python test keeps it at 60% or more.
- Verified: test_kwc2_cards_use_their_keywords, test_kwc2_relics, test_keyword_audit_runs.
- tools/keywords_content3.py: four more Expansion 1 champions for the batch 1 keywords that had none, with supporting base cards (23) and 4 universal relics (Duelist's Tally, Brood Jar, Order Charter, Recruiting Drum):
  - Dain Corrowmark (Rivalry): Rival kills draw; levels after 3 Rivals defeated; Call Out grants Rivalry, Blood Feud pumps Rivalry allies.
  - Vessa Hivecroft (Brood): hatches a Broodling when summoned, spreads Brood; levels after 4 Broodlings (the Broodling token now counts "broodlings"); levelled, dying Broodlings hit the enemy Nexus.
  - Hallam Oakes (Oathbound and Legacy): when he attacks, Oathbound allies get +1|+1 for good (Legacy keeps it for the next battles); levels after 2 attacks.
  - Ebba Stonemarch (Muster): recruits from the deck at Round End when the board is thin; levels after 5 recruits.
- Engine: effect field with_keyword (damage, heal, buff, grant_keyword) limits the targets to units with that keyword ("your allies with Legacy"); granting Rivalry marks a Rival at once.
- Bot sims (Ashen Road, level 10, 60 runs; roster median about 17): Dain 21, Vessa 15, Hallam 21, Ebba 22 (first pass: 31, 3, 7, 55).
- Verified: test_kwc3_expansion_champions, test_kwc3_level_ups_and_filters.
## Skarn and Lio retune, screen fades, check boxes (2026-12-04, polish thread)
- Skarn was losing to his own deck: the starter drew and tossed so much that most games ended by deck-out around round 7. Skarn now draws 1 (not 2) when summoned, and his starter swaps 2 Clear the Clutter for a third Rubble Golem and a third Spark. Lio is 3|3 (was 2|3), creates a Spark when summoned, gains +1|+1 (was +1|+0) per spell this round, and levels after 5 spells (was 6); levelled Lio is 4|5 with Quick Attack. Starter round robin (champion_matchups.gd, 6 games each vs 39 champions): Skarn 5% to 38%, Lio 18% to 30%. Ashen Road at level 10 (60 runs): Skarn 10 to 33, Lio 14 to 27 (Veyra 28, Ilse 22, Kael 21). Tests: tests/suites/skarn_lio_balance.gd.
- Screens fade in over 0.2 s when the screen changes (main._fade_in; not on battle refreshes, not with Reduce motion or effects off).
- Check boxes use clear drawn icons (UITheme.check_icon): an outlined box when off, gold with a tick when on.
- Veyra's region no longer reads "Placeholder: Crimson Reach" on the Champions screen.

## Release 0.31 (2026-12-04, release owner: polish thread)
- VERSION 0.31 in main.gd and project.godot. Notes in docs/releases/0.31.md. The Windows zip and Android APK come from this PR's CI build artifacts (Build Windows and Android build workflows) and are copied to /mnt/project-files/releases/.

## Regional starter decks (2026-12-04)
- Every base starter deck except Rosalind's and Hesper's now plays cards from its champion's region in place of generic filler (Ashen Recruit, Gate Shieldbearer, Mire Troll, Dusk Skirmisher, Cellar Horror and the like): 2 to 14 regional cards per deck, no cards from other regions, same deck sizes, champion cards untouched (batch 7-9 unique-card counts kept, as the champion thread asked). Neutral removal and draw (Cinder Bolt, Spark, Wandering Scribe) stay where decks need them. Source: tools/starter_decks_regional.py (SWAPS per champion; safe to re-run; the JSON is the source of truth after tuning).
- The 6 regional card pictures committed at full size in batch 1 are now display size, and the 207 missing ones are in (OpenAI, low quality; Meteor Shower needed a gentler prompt). Every regional card has a picture.
- Balance: `simulate_adventure.gd -- 60 base:adv_ashen_road level=10 nopacks`, old against new starters: roster median 20 -> 23 wins of 60, mean 21.2 -> 22.0. Swaps that cost a champion more than noise were retested at 120-200 runs and replaced (Corvin, Ysolde, Gorm, Aldous, Anselm, Vesna kept their tougher filler or got different regional cards; Kaito and Ilse dropped Cloudstep Monk, which made them win 60%+). Biggest moves after tuning: Maren 43 -> 23 and Oswin 36 -> 23 (were top), Vel'Zhar 12 -> 26, Brisa 27 -> 39, Hessa 17 -> 28, Kael 23 -> 33. Skarn and Lio were rechecked on top of the polish thread's retune (120 runs: Skarn 65 -> 67, Lio 53 -> 52). Outliers that were already outliers before the change: Sefa (51), Oren (42) high; Varek, Tamsin, Hollis, Mirela (5-7) low.

## Full champion editor (2026-12-04, branch claude/project-thread-s0601w)
- Studio Champions tab is now a champion workshop (src/ui/studio_champion.gd, data in src/studio/champion_kit.gd, no UI there). Tabs: Overview (id, name, region from the nine or your own, homeland, description, portrait, unlock rules, support cards, copy/export/delete the whole champion), Cards and forms (champion card stats, keywords, level-up rule or branching paths with conditions, own counters, abilities in the rule builder, new level-up forms and extra forms, champion spell), Starting deck, Levels 1-50 (level template picker, template rewards in grey, the champion's own rewards: numbers, cards, powers, relics, card items), Stars (constellation variants, make default, the 6 main stars with inline star powers in the rule builder or bonuses, upgrades via replaces, bonus stars, a link to the star map editor), Signature relic (create, lock to the champion, unlock at a level, abilities), Playtest (any star 0-6 and level 1-50, bonus stars, signature relic, enemy deck and AI).
- New makes a complete playable champion in one undo step: champion card, levelled form, champion spell, starter deck, 3 star powers, a 6-star constellation with 5 bonus stars, signature relic and a level 9 relic unlock. Duplicate copies a whole champion (base ones too) with new ids and every reference remapped; Delete removes the champion and the parts nothing else uses. Every edit on the page (champion plus any part) is one undo step (StudioModel.batch). Renaming an id now moves references across the pack.
- Portrait: borrow any game picture from a gallery, or use a picture file from disk (copied into the pack's images folder, shrunk to 704 wide); the painted emblem and hue stay as the fallback. Pack exports now carry the pictures the cards use (base64 "images"), and imports write only valid pictures under images/.
- Champion fields: `champion_spell` (a spell card) and `forms` (extra unit forms reached by Transform) are new and optional; both validators check them, and the in-game validator now also checks level rewards and unlock rules. Progression.combine_bonuses is shared with the playtest. Describe now says "Draw 1 champion from your deck" for draw {champion: true}.
- tools/champion_editor_shot.gd renders any tab (xvfb-run, see the header).
- Verified: tests/suites/champion_editor.gd (8 tests: complete new champion that loads and plays a battle, copying Veyra, rename, delete with shared parts, export/import with picture, validator, every tab with forms/rewards/variants/picture/playtest at 3 stars, base champion copy).

## Multi-target spells, Capture and champion spells (2026-12-04, game feel thread)
- Multi-target spells: card field `targets` (2 or 3 target kinds, chosen in order, all different); effects aim at chosen, chosen2, chosen3 or all_chosen. Combat.target_specs/target_options(p, c, slot), legal_actions lists the combinations (at most 36 per card), and each pick is checked on its own when the spell resolves (a lost or shielded pick drops out). The AI scores each pick with the effects aimed at it.
- Battle screen: click a multi-target card, then click each target in turn ("Choose target 1 of 2"); picked units glow gold and show TARGET 1/2. Dragging the card onto a unit makes the first pick. The outcome preview icons appear when the last pick is aimed at (a captured unit shows "Captured"); picked targets carry a numbered gold badge, and spells waiting on the stack point an arrow at every pick.
- Capture: op capture {target, holder} (Combat.capture/release_captured). The captured unit sits inside its holder and comes back to its owner when the holder dies, is recalled or obliterated (lost if the board is full). Counter units_captured, trigger you_capture.
- Champion spells: card field champion_spell_of. Playing one moves that champion (any form) from your deck to the top, or shuffles one in when you have none in deck, hand or board. Card text says "champion spell"; the details explain the rule.
- Studio: Second/Third target pickers and "Champion spell of" on spell cards; capture's holder appears in the rule builder like any target.
- New cards (content/base/cards/champion_spells_capture.json, with OpenAI pictures at medium quality, about $0.25): Rite of the Red Vow (Veyra), Tempering Call (Orla), Tidecaller's Summons (Nerra), Forked Ember, Threefold Chill, Lantern Binding, Mire Gaoler.
- Verified: tests/suites/champion_spells_capture.gd (10 tests).

## Quests, challenges and achievements batch 2 (2026-12-04, branch claude/project-thread-1d7moy)
- Schedule in legend.json "schedule": reset hour, first day of the week, quests per period and swaps per period (1 daily, 1 weekly). Goals.key_for/time_left use it; keys for the default midnight and Monday are unchanged, so saved quests carry over.
- Generated challenges: rotating quests can "pick" a champion, region or adventure from the period's seed (Featured Champion, Regional Patrol, Champion of the Week, Road of the Week, Pride of a region). Quests have weights, and daily quests can be limited to weekdays (Weekend Warrior on Saturday and Sunday). The same day gives the same quests and picks on every machine, offline.
- Swap: one daily and one weekly quest can be swapped for another (seeded, so it is the same swap everywhere).
- New stats: battle stats counted from every battle against the AI (cards played, spells cast, champion level-ups, Nexus strikes, enemy units destroyed, blocks), single battles won, tournaments won, mode wins (per mode), and live profile stats (champion level, bought stars, champions unlocked, legend level, deepest Endless floor, regions won).
- Achievements: 32 new account achievements (cards, spells, level-ups, modes, tournaments, legend levels, unlocks, stars, regions, Endless floors) and 10 champion templates that give every champion (base and packs) achievements: first win, 3 wins (the old per-champion Path achievements stay as they were), 10 wins, a Nightmare win, levels 10/30/50, 3 and 6 stars, 10 level-ups in battle. 40 base champions now have 10 achievements each.
- 21 new daily, weekly and monthly quests (content/base/quests/challenges_batch2.json).
- Quests screen: Claim all, Swap buttons, achievements split into Account and Champions tabs with a champion picker and per-champion counts. The end-of-run screen names achievements as achievements. Studio quest editor: region, mode, every-champion templates, pick, weight and weekdays.
- Rewards use only existing currencies; a test checks every currency can be earned offline (adventures, legend levels or quests).
- Fixed: the "Mirela of's Path" and "Rhoswen of's Path" names.
- Verified: tests/suites/quests_challenges.gd (8 tests), plus the 0.19 quest tests.

## Modes batch: monthly trial, Nightmare of the week, champion draft, constellation trials, rule twists (2026-12-04, branch claude/project-thread-2x1kxt)
- The five modes the coordinator listed (endless, boss rush, daily seeded, draft, double champion) already shipped in 0.20/0.21. This batch fixes their weak spots and adds the modes from the spec that were still missing. 12 modes now.
- Rule twists: modes.json `twists` + `twist_count`, picked by the seed, so everyone gets the same twist that day or month. A twist is adventure mutators (enemy powers, Nexus, items, AI level) and/or start changes (Nexus, gold, revives, rerolls, powers); Modes._apply_rules merges them. Modes can also carry fixed `mutators`/`start`. The Daily Road now has one twist from nine (for example "Lean Road: 4 less Nexus, 60 more gold").
- Monthly Trial (seed "month", 3 attempts a month): a 10-column map at difficulty 5, enemies on Hard with 4 more Nexus and two curses for the month, plus one legendary blessing.
- Nightmare of the Week: a copy of one loaded Nightmare adventure picked by the week, open to every champion before its unlock, with one blessing. Counts as a Nightmare win for quests.
- Wild Draft (champion draft): `champion_offers: 3` offers three random unlocked champions (main.mode_champions; a new set after each run), then a card draft.
- Draft offers: each offer now holds one of the champion's own cards and one from its region when it can. Draft Road gives 2 rerolls (Wild Draft 3) to spend on new offers, and the screen marks a suggested pick (AdventureRun.draft_suggest, which the simulator bot now uses; pick=first for the old behaviour).
- Constellation trials (`level`, `stars`, `bonus_nodes`, `relics`): Starfall Trial plays every champion at level 30 with all six stars and every bonus star of its chosen constellation (custom variants too) against Hard enemies; Starless Road plays with no stars, no level rewards and no relics. Progression.start_bonuses(champ, fixed) computes this without touching the profile.
- Modes screen: the Weekly card no longer wraps its subtitle one letter per line; seeded modes list this period's Nightmare, enemy twist and rule twists.
- Validator (tools/validate_content.py): new kinds, seed month, twists, mutators/start keys, level/stars/champion_offers ranges.
- Bot sims (simulate_adventure.gd, 6 champions x 8 runs, level 1): Uncharted Road 21%, Draft Road 19% with suggested picks (22% before with random offers, 5% in 0.21). Level 20 with all stars: Monthly Trial 12/12, Nightmare of the Week 6/12. Starfall Trial 4/12, Starless Road 1/12. Small samples; the monthly could be harder for maxed champions.
- Verified: tests/suites/modes_extra.gd (7 tests): twists, monthly seed and attempts, the weekly Nightmare copy, fixed level and stars, draft offers and rerolls, Wild Draft offers and the screens.
## Six-star rework (2026-12-04)
Thomas asked for every 6-star power to feel game-changing and build-defining. All 51 champions (40 base, 3 Astralab, 8 Expansion 1) got a new, original 6-star power: some change the level-up (Corvin keeps both paths' gifts, Kaito and Specimen V climb faster, Hesper charges twice as fast), some add a way to win (Kael 8 kills, Rhoswen 12 blocks, Hollis 6 landmarks, Corra a full hand, Dain 6 Rivals, Idris an empty enemy deck before levelling, Tamsin's 13 Hours), and some change how the whole deck plays (Nerra's small allies are Elusive, Garrow absorbs every other unit, Vessa's Broodlings hatch forever, Hallam's whole order is Oathbound).
- Source: tools/six_star_rework.py (base and Expansion 1; rewrites the powers in place by id, so constellations, art and saves keep working, and renames the 6-star node) and tools/balance_astralab.py (Astralab). Both are re-runnable; the JSON stays the source of truth after tuning.
- Engine: new targets frostbitten_enemies, stunned_enemies, attacking_allies; new value {"event_cost": true} (cost of the event card). Schema, vocabulary, validators, describe and EFFECT_ENGINE.md updated. tools/simulate_adventure.gd takes stars=N (only main stars 1..N, no bonus stars) to compare star levels.
- The new powers:
  - Veyra: **Blood Tide**. Round Start: Grant all allies +0|+1 this round, then deal 1 to them. When an ally survives damage, drain 1 from the enemy Nexus. Twice each round.
  - Orla: **Living Arsenal**. When you equip an ally, grant it Overwhelm and Tough. Round Start: Create an Iron Edge in hand, and Iron Edges in your hand cost 0.
  - Kael: **Crowd's Verdict**. When an ally kills a unit, grant your champions +1|+0. When your allies have killed 8 units in a battle, the crowd crowns you: you win.
  - Ysolde: **Shattering Cold**. Round End: Deal 3 to each Frostbitten enemy. When an allied countdown ends, Frostbite the strongest enemy.
  - Tamsin: **The Thirteenth Hour**. Each card you play adds 1 Hour, and each spell you cast adds 1 more. At 13 Hours, the clock strikes: deal 13 to the enemy Nexus (once per battle).
  - Corvin: **Both Shores**. Game Start: Count 1 allied and 1 enemy death toward Corvin's level-up. Once Corvin levels up, he keeps the gift of the path he didn't take. Lord of the Fen: when an enemy dies, summon a Bone Wisp (twice each round). The Ferryman: Round End: revive your most recently dead ally.
  - Nerra: **Undercurrent**. When you summon an ally with 3 or less Power, grant it Elusive.
  - Kaito: **Summit Unending**. Game Start: Add 2 Ascension. Round Start: Add 1 Ascension. Then, with 12 or more Ascension, grant your champions +2|+2 and deal 1 to all enemies.
  - Varek: **Duel to the Last**. When an ally kills a unit, add 1 Pride. With 8 or more Pride, your champions have Double Attack.
  - Gorm: **Devour**. Round End: If Gorm has levelled up, he devours the weakest enemy (kill it) and you heal your Nexus 2.
  - Sorvane: **The Legion Returns**. Round End: Summon a Legion Soldier for each allied Soldier that died this round (up to 4).
  - Specimen V: **Hunger of the Vat**. When an enemy dies, add 1 Assimilated and grant your champions +1|+1. Twice each round.
  - Grask: **Blood Frenzy**. Round Start: Grant all allies +1|+1 this round, then deal 1 to them. When an ally survives damage, add 1 Rage. Three times each round.
  - Vel'Zhar: **Rift Bloom**. Round Start: Corrupted enemies take 1 more damage. When a Corrupted enemy dies, Corrupt a random enemy.
  - Hessa: **Every Blade Remembers**. Round Start: Forge all your allies 1 and grant them +0|+1.
  - Mirela: **The Ninth Star**. The ninth time you Foresee in a battle, the stars align: deal 9 to the enemy Nexus and grant all allies +2|+2.
  - Lio: **Echoing Verse**. The first two spells you cast each round are cast again.
  - Rhoswen: **The Dawn Comes**. When your allies have blocked 12 times in a battle, the night is over: you win.
  - Tova: **Shoulder to Shoulder**. When an ally attacks, grant all attacking allies +1|+0 this round. Three times each round.
  - Skarn: **Junk to Treasure**. When you discard a card, reduce the cost of the costliest card in your hand by 1. Three times each round.
  - Oren: **Pack Spirit**. Round Start: Your allies share Oren's mask this round. Stag: Quick Attack. Serpent: Elusive. Bear: +0|+2 and Tough.
  - Brisa: **Kindred Shield**. Round Start: Heal all allies fully. The first time each round you cast a spell on an ally, grant all allies Barrier this round.
  - Idris: **Every Page Burns**. When your opponent draws a card, they discard the top card of their deck too (it counts as a page unwritten). Round End: If their deck is empty, you win.
  - Sefa: **The Long Night Ends**. Once per battle, Round End: If 8 or more allies have died this battle, revive your 6 most recently dead allies.
  - Hollis: **The City Rises**. When you play a landmark, create a Waymarker Stone in hand (once each round). When you have played 6 landmarks in a battle, the city is built: you win.
  - Vesna: **Bonfire of Pages**. When you discard a card, deal damage equal to its cost (at least 1) to the strongest enemy.
  - Caius: **Prism Storm**. When you cast a spell, deal damage to the enemy Nexus equal to the number of spells you've cast this round, counting it (up to 3).
  - Tibbet: **Hedge Tide**. Round Start: If you have fewer than 4 allies, summon Thistlings until you have 4.
  - Rosalind: **Duet**. Rosalind sings both parts. In Anthem or Crescendo, when you cast a spell, deal 1 to the weakest enemy. In Dirge or Requiem, when you play a unit, grant it +1|+1.
  - Hesper: **Storm Front**. Round Start and when you cast a spell: Add 1 more Charge. Round Start: With 6 or more Charge, deal 1 to all enemies.
  - Garrow: **The Mountain Takes**. While Garrow is on the board, when you summon a non-champion ally, your champions absorb it: they gain its Power and Health and it is obliterated.
  - Ilse: **Second Light**. When you play your first card each round (not a champion), create a copy of it in hand.
  - Kettu: **Mountain Wakes**. Round Start: Gain 1 mana gem. Then, with 10 mana gems, reduce the cost of units in your hand by 2.
  - Aldous: **Blood Ledger**. Round End: Drain 1 from the enemy Nexus for every 4 Toll you have paid this battle (up to 4).
  - Mordaunt: **Dread Dominion**. When you summon an ally, grant it Fearsome. Round Start: With 3 or more Dread, Stun the strongest enemy.
  - Corra: **A Dragon's Hoard**. Round Start: Draw 1. Round End: If you have 10 cards in hand, the hoard is complete: you win.
  - Liesl: **Night Loom**. Cards you create cost 1 less. Round Start: Conjure a spell that costs 3 or less.
  - Maren: **Wellspring**. Round End: Heal all allies 2 and your Nexus 2. When you heal an ally, grant it +1|+1. Three times each round.
  - Anselm: **Full Tide**. When you summon an ally, grant it +1|+1 for every 2 Returns you have (up to +3|+3). Round End: Create a Turning Tide in hand.
  - Oswin: **Abyssal Chorus**. When you summon an ally, grant it Deep. Round End: If your deck has 5 or fewer cards, shuffle 3 Tide-Cell Novices into it.
  - Aurelian: **Every Blade Judges**. When you summon an ally, grant it Judgement.
  - Eternus: **The Hour Approaches**. Round Start: Awakening equal to the round number.
  - Malachar: **Reckoning**. Round End: Deal 1 to the enemy Nexus for each card your opponent played this round (up to 4).
  - Tansy (Expansion 1): **Grand Larceny**. Cards you steal cost 2 less. Round Start: If Tansy has levelled up, Filch 1 from the top of the enemy deck.
  - Seren (Expansion 1): **Storm of Edges**. When an ally attacks, Volley 1 (three times each round). When a Spectral Blade strikes the enemy Nexus, deal 1 more to it.
  - Brannoc (Expansion 1): **Wildfire**. Round Start: Grant all allies 1 Ember. The first time each round an ally strikes the enemy Nexus, grant all allies 1 Sunder.
  - Oriel (Expansion 1): **The Long Season**. Round Start: Each ally with Bloom gains 1 more Bloom and each enemy with Wither gains 1 more Wither. Then grant your weakest ally 1 Bloom and give the strongest enemy 1 Wither.
  - Dain (Expansion 1): **Blood Feud**. Round Start: Grant your strongest ally Rivalry. Round End: If your allies have defeated 6 Rivals this battle, you win.
  - Vessa (Expansion 1): **Endless Hive**. When you summon a Broodling, give it Brood 1 and +1|+0 (so each Broodling hatches another when it dies).
  - Hallam (Expansion 1): **Oath Eternal**. Round Start: Grant all allies Oathbound. When your champion attacks, grant your allies with Legacy +1|+1.
  - Ebba (Expansion 1): **The Line Holds**. When an ally dies, recruit a unit that costs the same or less from your deck. Twice each round.
- Balance at 6 stars (tools/simulate_adventure.gd, Nightmare: The Ashen Road, level 30, 30 runs, stars=5 vs stars=6): roster median 5 -> 14 wins, mean 7.4 -> 14.4. The old 6-star powers added about +3 on Ashen Road. Biggest lifts after tuning: Grask, Veyra, Tansy, Kaito, Nerra (big swings are the point of the power, but watch them); smallest: Rhoswen, Varek, Tova, Corvin, Hollis, Idris, Mordaunt, Lio (weak champions at Nightmare whose powers need a board to work). Tuned during the work: Veyra drains twice a round and her +0|+1 lasts the round; Grask's frenzy is +1|+1; Tansy only filches once levelled and stolen cards cost 2 less (was 0); Tamsin no longer makes free Ticking Shards (13 Hours instead of the 13th spell); Ilse's copy keeps its cost; Hessa adds +0|+1; win thresholds lowered for Kael, Rhoswen, Hollis, Varek and Mordaunt.
- Outlier tuning asked by the coordinator (Ashen Road, level 10, 60 runs, no stars, after the regional starter decks): Sefa 50 -> 32 (2|3, levels at 3 Rekindled, levelled form revives 1 and grants +0|+1, Second Dawn costs 3, one Fen Revenant swapped for a Spark Whelp), Oren 48 -> 32 (levels at 6 masks, weaker Stag and Bear masks, starter swaps 3 Steppe Hounds and 2 Thornwild Elks for 3 Herbwives and 2 Bramble Snares), Varek 2 -> 13 (3 mana, 4|5, levels at 4 Pride, levelled 6|6), Tamsin 4 -> 15 (3|5, levels at 4 spells), Hollis 2 -> 14 (2 mana, 3|5, levels at 2 Cornerstones, levelled 5|6), Mirela 5 -> 23 (3|4, levels at 3 Foresees, levelled 5|5). Roster median there is about 17.
- Tests: tests/suites/six_star.gd (15 tests, every new power); the two Corvin tests in run_tests.gd now test Both Shores.
- Second pass (coordinator, same day): the seven weakest lifts were redesigned so they work from Round 1, even before the champion lands. Nightmare Ashen Road, level 30, 30 runs, 6 stars (before -> after): Rhoswen 0 -> 11 (blockers get +1|+1 and heal 1; 10 blocks win), Varek 1 -> 12 (Round Start: strongest ally gets Challenger and Quick Attack, plus Double Attack at 4 Pride; kills grant +2|+2 and heal 1), Tova 2 -> 11 (attackers +1|+0 three times a round; attacking with 3 or more allies on board Rallies once a round), Corvin 2 -> 17 (Game Start counts 2 and 2 deaths; first ally death each round drains 1), Hollis 2 -> 10 (Round Start creates a Waymarker Stone; landmarks give allies +0|+1; 5 landmarks win), Idris 2 -> 14 (Round Start burns a page as well), Mordaunt 1 -> 15 (allies also get +1|+0; Round Start always stuns the strongest enemy, and deals 2 to it with 3 Dread). The roster median at 6 stars there is 14.
- Smarter-AI tuning (after PR 36, coordinator): the new AI plays ramp and deck-burn on purpose, so Kettu and Idris were re-measured with tools/champion_matchups.gd (starter decks, 6 games against each of 39 base champions) and Ashen Road (level 10, 60 runs; new-AI reference median about 26/60). Kettu 91% -> 73%, Ashen Road 40 -> 38/60: levels at 9 gems instead of 8, base form 3|5 (was 3|6), levelled 7|7 (was 8|8); starter (still 27 cards) has 2 Shellback Hermits, 2 Deep Rains, 1 Barrowback Titan and no Glacier Matriarch, with 2 Glacier Oxen, a third Frozen Grasp and a second Quake Stride. Idris 78% -> 72%, Ashen Road 14/60 unchanged: starter drops the cheap pure-burn cards (3 Margin Scribblers, 2 Blot Outs) for 3 Arc Lancers, a third Scribe and a third Tune Up. Cutting the card-drawing burn spells or the Hush Wardens lowered his matchups but halved his adventure wins (7-10/60), so they stay. Starter round-robin median is 46%. Kettu's and Idris's deck changes are in DECK_COUNTS in tools/six_star_rework.py, which now also edits content/base/decks/*.json. Test: six_star.test_kettu_idris_ai_tuning.

## Smarter enemy AI (2026-12-04, branch claude/project-thread-o473vz)
- Rebuilt src/ai/ai_player.gd on reusable evaluation (no scripted moves), split into ai_combat_math.gd (trade predictor: Quick Attack, Double Attack, Tough, Barrier, Overwhelm, Deathless, Thorns, Formidable, Rivalry, Impact, Sunder, Ephemeral), ai_goals.gd (champion level-up progress and win_game progress read from effect data: counters, compares such as "enemy deck empty", rounds) and ai_personality.gd (weights).
- Effect scoring resolves each effect's targets (chosen, multi-target picks, groups, strongest/weakest, random as an average, never rolling): sweeps count every kill, removal on spell-shielded or barriered units is avoided, Frostbite/Stun are valued in combat and before its own attack, temporary buffs are judged by the trade they change, self-damage counts as good when survive-damage abilities listen, discards are good when they level a champion, draws are refused when they would deck it, ramp, mill, transform, set stats, capture, silence of curses and the rest score from their data.
- Attacks: each attacker meets the defender's best block (from the visible board); Challenger/Vulnerable pull the best trade; all-in when the damage that gets through is lethal. Blocks: value trades, chump blocks only when the Nexus damage they stop pays for them, and never die to lethal when blocks can prevent it.
- Combat tricks and answers (Normal and Hard): with a spell on the stack or blocks declared, each Fast/Burst play is played out on a copy and compared with simply passing.
- Evaluation: board (keyword table with keywords.json ai_value overrides), landmarks and countdowns, a Nexus curve that matters more when low, cards, spell mana, kept-open mana for its own tricks, alternative-win progress (the enemy's read without its hand), deck-out pressure and lethal threats on board.
- Hard: every decision is looked ahead on Combat.clone() with a separate random stream (AIPlayer._copy): its best plays, a play followed by an attack, attacks judged against up to 3 defender block plans (60% worst, 40% likely), 5 block plans, pre-block tricks.
- Personalities: aggressive, defensive, control, combo, midrange plus new landmark (keeps up to 4 landmarks), equipment, champion, boss and auto. auto reads its own deck (landmark, equipment, spells, champions, curve). boss starts from its deck's style, presses when it wins the damage race, walls up when it loses it and gets more aggressive below half Nexus. Every style also races when its deck will run out first and stalls when the enemy's will. Enemies can tune a style with "ai_weights" (validated; Vocab.AI_WEIGHTS). The final bosses that were midrange (Iron Warden, Undercity's Tamsin boss, Crown of Ash's Grask boss and their Nightmares) now use boss.
- Measured (tools/ai/ai_versus.gd, starter decks, seats swapped, against the frozen old AI in tools/ai/legacy_ai_player.gd): new Normal beat old Normal 136-64 (200 games), new Hard beat old Hard 67-31 (100), new Normal is even with old Hard (95-103), new Hard beats new Normal 69-31, new Easy is even with old Easy (96-101). Personalities against midrange (100 games, Normal): boss 58, auto 56, aggressive 56, defensive 61, control 61. Speed: Normal about 0.7 ms, Hard about 4 ms per decision.
- Adventures (Ashen Road, level 10, 12 champions, 10 runs each): old AI on both sides 46/120; new AI on both sides 41-44/120; old-AI player against the new enemy 26-30/120. Easy and Power Fantasy stay available for players who find Normal harder now.
- Starter round robin with the new AI (4 games against each base champion): 24% (Tova) to 92% (Kettu); outliers Kettu 92%, Idris 83% (the AI now plays deck-burn and ramp on purpose), Garrow and Mordaunt 77%.
- Tests: tests/suites/ai_upgrade.gd (trade predictor, blocks, attacks, tricks and answers, effect scoring, goals, personalities and boss adaptation, ai_weights validation, legal games for every style and level, hidden-information checks for Normal and the boss style, new AI against old AI).
## Screen backgrounds (2026-12-04, branch claude/project-thread-v2cmna)
- 14 painted backgrounds behind the menus, adventure maps and battles: main menu, free battles, the nine base regions, The Rift Below, Crown of Ash and the Nightmare runs. Made with OpenAI (medium, 1536x1024, about $0.70) from original prompts in tools/art/art_list/backgrounds.csv; shipped in art/backgrounds/ (about 3.7 MB, JPEG q82), licences in art/backgrounds/LICENSES.md. Free found art was tried first: OpenGameArt's CC0 backgrounds didn't fit the painted look, and Wikimedia Commons (public-domain paintings) throttled the cloud's IP to about one download per 30 minutes, so Thomas chose generation.
- src/content/backgrounds.gd (no UI) picks a picture from assets/backgrounds/backgrounds.json: a picture named after the adventure id (drop-in), the adventure's "background" field, entries listing the adventure, its region (homelands such as "The Rift" map to regions through "aliases"; "Placeholder:" is ignored), the battle's region (enemy champion, else yours), then the screen (menu, battle). Several matches rotate by seed. Nothing found: starfield only.
- src/ui/backdrop.gd sits over the starfield: covers the window, darkens per mood (menu 0.32 ... battle 0.66), slight desaturation, navy tint and vignette, 0.6 s cross-fade (none with effects off). main.update_backdrop()/backdrop_context() run at the end of the frame like music. ArtFolder kind "backgrounds". Settings > Art > Painted backgrounds turns it off; Credits lists every background.
- New adventures or packs: add an entry to backgrounds.json (or drop art/backgrounds/<adventure id with -- for :>.jpg), shrink new pictures with tools/art/shrink_backgrounds.py.
- Verified: tests/suites/backgrounds.gd (4 tests); screenshots of menu, map and battle checked by eye.

## Full board replace, release build tools (2026-12-04, polish thread)
- Full board: a unit or landmark can be played onto a full board by naming one of your own units or landmarks to obliterate first (`"replace": uid` on the play action; Combat.replace_options/needs_replace; can_play/why_not_playable take an optional replace). The battle screen asks for the replacement after you pick the card. The AI does not use it yet. Tests: tests/suites/full_board.gd.
- Windows zip: build_windows.sh now copies every art/<kind> folder (keyword icons were missing). Android without the SDK: tools/android/make_mini_sdk.sh (see ANDROID.md).
- Card art cache (performance): CardWidget.card_texture(path, width, budget) keeps a 352 px copy for cards up to 170 px wide and the full picture for big previews, drops the least recently used past art_cache_limit, and spends at most art_budget_usec (6 ms) per frame decoding on screen. tools/screenshot.gd and anim_frames.gd set the budget to 0. Tests: tests/suites/art_cache.gd.

## Expansion 1 champions, batches 1 to 3 (2026-12-04, branch claude/project-thread-xzfp7w)
Nine champions in the bundled Expansion 1 pack (content/packs/expansion1, ids `expansion1:`), batches 1-2 from docs/designs/champion_designs_pipeline2.md, built by tools/expansion1_batch1.py to tools/expansion1_batch3.py (fragment files expansion1_batch<n>.json; the JSON is the source of truth after tuning). The base game stays at 40 champions.
- Wynn Ashgrave: push Fortune to exactly 21 at Round End for a Jackpot (token power The Table); over 21 Busts; 4 Jackpots with levelled Wynn win.
- Corwen and Ilka Brightwater (champion entry `twins`): two champion cards in one deck; Ilka levels from Guard (blocks while Corwen is out), Corwen from Hunt (Nexus strikes while Ilka is out).
- Orrin Sevenfold: the Door (token power) marks seven sigils twice each; 7 marks level him, all 14 with levelled Orrin on board win.
- Severine Marrow: Pacts give a strong effect and a Debt (token power) that hurts each round until repaid; 2 repaid Debts (Oaths) level her.
- Nim: learns the keywords of any other unit that dies while it is out, kept for the whole adventure (adventure-scope counters); three forms at 3 and 6 lessons.
- Sola Brindlethorn: Graft. New engine op `graft {target, into}`, targets `strongest_other_ally` / `weakest_other_ally`, trigger `ally_grafted`, counter `grafts` (EFFECT_ENGINE.md). Also `choose_random` `only_valid`.
- AI: scores a graft by the keywords it moves and a full board.
- Regions: each takes one of the nine broad regions, with its own land as `homeland`: Wynn Crimson Reach, the twins Iron Dominion, Orrin Starweald, Severine Hollowfen, Nim Cinderholt, Sola Thornwild.
- Batch 3 (tools/expansion1_batch3.py), new designs for archetypes the roster lacked: Dagny Hornblow (Crimson Reach; Rally, a second attack each round once levelled; Horn-Bearer's Last Breath Rallies), Quenna Halloway (Saltspire; marks enemies Vulnerable, a marked enemy's death pays a Bounty in adventure gold), Juniper Quickwick (Gearhaven; rewards the 3rd and later cards each round). Engine: op `gain_gold` (paid by AdventureRun.finish_combat on a win), counters `attacks`, `attacks_round`, `gold_gained`.
- Sims (The Ashen Road, level 10, 60 runs; roster median about 17): Wynn 12, twins 22, Orrin 14, Severine 17, Nim 16, Sola 21, Dagny 23, Quenna 19, Juniper 15.
- Tests: tests/suites/expansion1_champions.gd (13 tests).
- Re-check after the smarter enemy AI (PR 36), 40 runs each: Wynn 2, Juniper 3, Dagny 4, Nim 4, Quenna 11, twins 14, Sola 16, Orrin 19, Severine 22. The spread widened; retune against a fresh roster median under the new AI (see KNOWN_ISSUES.md).

## Full settings and accessibility (2026-12-04, branch claude/project-thread-iwmsxp)
- The Settings screen has five tabs (src/ui/settings_screen.gd; menus.show_settings opens it): Gameplay (Power Fantasy, reward profile, AI, enemy turns, battle effects, replay pace, auto pass, undo in runs), Display (window mode, window size, vsync, frame rate limit, art folder), Sound (master, effects and music volume, mute, credits), Accessibility (card text size, menu text size, colour palette with a live preview, reduce motion, screen shake, bright flashes, animation speed) and Controls (key remapping, touch layout, long-press time, vibrate). Each tab has Restore defaults.
- src/ui/settings_model.gd (pure, tested): defaults, allowed values, value() checks every saved value and falls back, migrate() turns old saves' "fullscreen" and "colour_safe" into "window_mode" and "colour_mode" and keeps the old keys in step for older builds, reset_tab(), volumes() (master x slider, mute).
- Applied in main.apply_settings: master volume; UITheme.ui_scale (UITheme.fs(size) used by _add_label, _add_button, heading/caption/tab/chip/back and the theme; the theme is rebuilt when it changes); UITheme.set_colour_mode (standard, red_green, blue_yellow, high_contrast: good/bad/mark colours, CardText palettes, battle damage and heal numbers); BattleFx.speed (every battle tween goes through BattleFx._tween with set_speed_scale; screen fades too), BattleFx.shake (off with Reduce motion too) and BattleFx.flashes (no white-hot flashes or bursts); TouchInput.configure (touch layout auto/on/off, long-press time, vibrate on long-press, phones only); window mode/size, vsync and Engine.max_fps on desktop. Window size is applied only after the player picks one.
- Screenshot scenarios settings_<tab> (tools/screenshot.gd).
- Verified: tests/suites/settings.gd (8 tests), existing accessibility suite, touch_check.gd 0 failures.

## Easier by default (2026-12-04, polish thread)
- Power level "Story" (base:power_story, order -1) in power_levels.json; PowerFantasy.DEFAULT = Story and DEFAULT_AI = "easy" are what main.power_fantasy()/ai_level() fall back to when the profile has no choice. Settings shows the four levels in a 2x2 grid. Smoke test also checks the small card picture copy. Tests: tests/suites/easier_defaults.gd.

## Art on phones (2026-12-04, polish thread)
- Thomas saw no card, champion or adventure art on his phone in 0.31. That APK packed the pictures as plain "keep" files; the Android stage (tools/android/stage_project.py) now gives each picture a texture .import (lossy, quality 0.70, no mipmaps; keyword icons lossless) so they load through ResourceLoader like every other texture. ArtFolder.is_imported/_imported_image/picture_files handle pictures that exist only as imports (find, load_image, count); CardWidget uses is_imported instead of ResourceLoader.exists (which was also true for plain .gdignore'd files and logged load errors). Cards are staged 352 px wide (= SMALL_ART_WIDTH, no resize on the phone), powers 256: APK 89.5 MB with 1340 pictures.
- Verified: an "Android" export-pack run with --main-pack passes the smoke test (14/14, art loads checks for a Texture2D now) and shows art on the champions, combat and adventure screens; tests/suites/phone_art.gd; tests/test_android.py. Not yet seen on a real phone.

## Combat table in the astralab.win style (2026-12-04, branch claude/project-thread-kc0gls)
Thomas asked for the battle screen to play and feel like astralab.win's combat. Studied there with Playwright (layout and flow only; no art, code or text taken).
- Four bands (main._build_table): enemy back row, enemy attack lane, your attack lane, your back row. The lanes meet at the centre line (src/ui/centre_line.gd, with "ROUND n" above its left end). Units wait in the back rows at one size (main.BOARD_CARD; a full row shrinks, board_card_size). Attackers and blockers step into the lanes and face each other across the line, one column per pair (main._fill_lane; open places read OPEN / UNBLOCKED / BLOCK HERE). The old bench-and-lane inside one row and bench_width are gone.
- Side columns line up with the centre line: both Nexus orbs sit just above and below it (left), with your deck at the bottom left and the enemy's deck at the top right. The round button sits on the line with each side's attack-token moon and mana right above (enemy) and below (you); the moon is lit gold with a sword while that side holds the token (HudWidgets.token). Mana is a count, a pip per gem and three spell-mana orbs (HudWidgets mana). The prompt and the Select all / Clear buttons moved under the dial; the side plates show PASSED.
- Hand: rests low, partly below the screen; a hovered card rises all the way out (main.HAND_LIFT, CardWidget.lift_by). The mulligan shows bigger cards in the middle of the empty table.
- Drag units: press one of your units and drag it up into the lanes to attack (onto an enemy to challenge, for a Challenger), or into an attacker's column to block; drag it back down to undo (main._on_unit_input, _drop_unit, drop_unit_on). Clicking works as before. The empty lane says DRAG UNITS HERE TO ATTACK while you can attack.
- Screenshot scenario "mulligan".
- Tests: tests/suites/battle_lane.gd (3 tests: bands, lanes, dragging).

## Board tiles and keyword looks (2026-12-04, branch claude/project-thread-tnu2or)
Thomas asked for the battle board to look like astralab.win as much as possible, with a look per keyword on board cards (mist round Elusive units, a yellow rim on Tough ones). Studied there with Playwright for layout only; every look is our own, drawn in code (no art, code or text taken).
- Board tiles: units and landmarks on the board (back rows and lanes) are landscape tiles (main.BOARD_CARD 148x126): the picture, cropped to the upper middle, in a steel frame (gold double rim for champions, with the crest between the stats). Power and Health sit on the corners of the edge that faces the centre line (info.stats_edge: "top" for you, "bottom" for the enemy), keyword icons in a capsule on the other edge (four, then +n; stacking keywords show their count), item gems down the left. Hovering still shows the full card. CardWidget.tile (compact + info.tile), tile_frame(), _draw_tile(); main._tile_info adds tile, stats_edge, uid and fx_status (frostbite, stun, silence).
- Keyword looks: src/ui/keyword_fx.gd. styles_for(keyword ids, status ids) is pure data (tested); draw(canvas, rect, styles, layer, t, seed) paints them in four layers (under, over, frame, top). 35 looks for the base keywords and statuses, for example Elusive mist drifting over the art and spilling round the edges, Tough a gold rim with a running glint, Barrier a clear shell, SpellShield a violet rune rim, Lifesteal a beating crimson glow, Fearsome dark smoke, Quick/Double Attack speed lines, Overwhelm glowing cracks, Challenger a turning red sight, Vulnerable red corner brackets, Ephemeral a cold flicker, Frostbite ice and icicles, Stun wheeling stars, Silence a grey hush and seal. Moving looks redraw the tile about 30 times a second; the Effects setting decides: full moves, reduced holds them still, off shows none (KeywordFx.level, set in main.apply_settings).
- Words on tiles (Thomas asked, same day): each tile shows the name and up to two lines of rules text over a dark veil at the bottom of the picture (CardWidget._tile_words, _fit_text cuts long text with "…"); on enemy tiles the words sit above the stat badges. The full card still shows on hover.
- Attack with all: while you can attack, the empty lane shows an "Attack with all" button next to the drag hint (main._fill_lane, button "AttackAll"; same as Select all and the A key).
- Icon strip (Thomas asked, same day): board tiles and full cards (hand, previews) show a capsule of icons: keyword icons with their stack count (Sunder 3), item pictures in a ring of their rarity with x2 when a card holds two of one item, and a buff chip (+2|+1 green and up, -1|-2 red and down, gold when mixed; damage is not a debuff). On full cards it sits just above the name banner (up to six icons), on tiles on the edge away from the centre line (up to four, then +n). CardWidget.icon_entries() is the data (tested), _draw_icon_strip draws it; the old item gems on tiles are replaced by it. tools/keyword_fx_sheet.gd -- out.png 1 full icons shows examples.
- Packs: a keyword can pick a look with "board_fx" in keywords.json (KeywordFx.learn in main.reload_content; the validator refuses unknown looks).
- Contact sheet of every look: xvfb-run -a godot --path . --audio-driver Dummy -s tools/keyword_fx_sheet.gd -- out.png [seconds] [full|reduced|off].
- Tests: tests/suites/keyword_fx.gd (looks per keyword, ordering, settings, every look draws with real numbers, tiles on the table, board_fx validation).

## Star power rework (2026-12-04, branch claude/project-thread-qm8foc)
Thomas found the star powers dull and asked for each one to change how its champion plays, with extra starting mana gems and strong champion buffs.
- Every main star (1 to 6) of every champion now carries its own star power: 40 base, 17 Expansion 1 and the 3 Astralab champions. Built by tools/star_powers_rework.py (base and Expansion 1; the 1- and 3-star powers are rewritten in place, the 2-, 4- and 5-star ones go to content/<pack>/powers/star_rework.json and onto the s2/s4/s5 nodes of every constellation of that champion, old node bonuses kept) and tools/balance_astralab.py (Astralab). Both scripts are idempotent: edit them and re-run, do not edit the JSON by hand.
- Shape: 1 star = a head start on the champion's level-up or a changed rule for its plan; 2 stars = Game Start: gain 1 mana gem plus a small kicker; 3 stars = an upgraded 1-star (still replaces it); 4 stars = a rule that changes the deck's plan (for example Old Kettu's 6+ cost units arrive with +2|+2, Caius casts his first spell each round twice); 5 stars = Game Start: draw your champion (it costs 1 less) and every champion you summon gets +1|+1 and a signature keyword; 6 stars = the earlier six-star rework.
- Balance (tools/simulate_adventure.gd, Nightmare Ashen Road, level 30, Normal power): see the PR. A first version gave the 5-star +2|+2 and turned nearly every champion into a 20/20 winner; it is +1|+1 now.
- Tests: tests/suites/star_rework.gd (every star has its own power, 2-star gem and stacking, 5-star arrival, head-start counters, 4-star rules, bot games with every star for every champion); run_tests.gd star checks updated.

## Power pass: stronger powers, relics, items and cards (2026-12-04, branch claude/project-thread-qm8foc)
Thomas asked for stronger adventure powers and relics, stronger champion and support cards, stronger card items, and level-ups that put items on starting-deck cards, while enemies stay a little easier.
- tools/power_level_pass.py, run once on top of the star rework: player adventure powers (88) and relics (35) get +1 on damage, heal, drain and Forge amounts and on every non-zero buff number (star powers, enemy-only powers from encounters/adventures/modes, boss/nightmare/mutator/node-effect powers, card-granted mechanic powers and damage to your own side are skipped); card items (17) get +1 on each non-zero stat; every champion card and form (136) gets +1|+1; support cards (116) get +1|+1 for units or cost -1 for the rest. Texts are rewritten to match; entries whose text could not be matched are left alone.
- Level rewards (299): at levels 3, 7, 11, 16 and 24 each champion's most-played starter cards start with Whetstone, Thrift Rune, Ward Charm, Insight Rune and Giant's Pulse (fallbacks Padded Vest and Blood Thorn when no spell fits). They go through the normal start_bonuses items, on every copy.
- Idempotent through tools/power_level_pass_done.json ("kind|id"). After re-importing or re-balancing the Astralab packs (tools/balance_astralab.py), delete the astra_* lines from that file and run the pass again.
- Tests: tests/suites/power_pass.gd (level 30 puts at least 4 items on every champion's starting deck, items stronger, no enemy or star power touched); older checks now read numbers from the db or use the new values.

## Adventure flow, enemy effects and enemy growth (2026-12-04, branch claude/project-thread-k6mbv4)
Thomas asked for an effect on every adventure battle, a fair opening, armed support champions, mid-bosses that give champion items and a power, champion item stops, and enemy health that grows with the player's power.
- Opening: every adventure starts with a power pick ("Starting Boon", stop boon0), then one battle you cannot skip, then a support champion ("Sworn Ally", ally0) whose two support cards arrive with an item each (reward `support_items`, rolled with the offer and shown on the reward screen). tools/adventure_structure.py converted the seven base adventures (columns shift right by two); src/adventure/adventure_structure.gd checks and applies the structure (studio button too).
- Mid-bosses: every adventure has one (new: The Ember Sentinel on both Ashen Roads, The Frost Herald on Frostmere). A boss stop with stops after it shows as MID-BOSS and rewards gold, a champion item, then a power (reward `then` chains choices; `target: "champion"` limits item offers to champion cards).
- Champion item stops ("Armsmith's Camp" and the old item stops) on every map.
- Enemy effects: 17 mild enemy powers (tools/node_effects_batch1.py -> content/base/powers/node_effects.json; 4 elite/boss only, 4 are trade-offs that also cost the enemy Nexus). Each battle stop rolls one from the run seed (AdventureRun.node_effect) unless it names one (enemy `effect`, or "none"). Shown on the map node (purple rune and name), in the stop details, and as an ENEMY EFFECT chip in the battle bar.
- Enemy growth: enemy Nexus gains 4% per power held, 6% per support champion, 2% per card item (max 60%; adventure `enemy_scaling`). The map shows the grown Nexus.
- Generated maps (random, modes, boss rush) have the same structure; endless floors after the first skip the opening.
- Studio map editor: enemy effect picker, item target, items on support cards, a "then choose" step, the effects switch, enemy growth numbers and a structure check.
- Tests: tests/suites/adventure_flow.gd (13 tests); older adventure tests walk through the opening (new_run skips the starting power by default).

## Support champion panel (adventure flow thread, 2026-12-04)
- Support champion offers now show one framed panel per champion: the champion card, every support card it brings (built as the armed derived card, so its items are on it), each item's icon and name, and a Choose button (adventure_screens._support_offer, last_support_panels for tests).
- Adventure screens have their own hover overlay (InspectPanel in adventure_screens._layout), so hovering any card in the panel shows the big card preview with its item text.
- Screenshot scenario `support_hover`; test test_support_offer_panel_shows_armed_cards_and_hover in tests/suites/adventure_flow.gd.

## Screens in the astralab.win look (2026-12-04, branch claude/project-thread-tnu2or)
Thomas asked for the other screens to come closer to astralab.win the way the board did. Studied there with Playwright (layout and feel only; no art, code or text taken).
- Title bars: menu screens (menu_screens._header) and adventure screens (adventure_screens._layout) put Back, the title and (in a run) the stat chips in a dark strip with a gold hairline (UITheme.title_bar(), node "TitleBar").
- New shared pieces in ui_theme.gd: glass() (dark see-through panel with a thin pale rim, gold when chosen) and SectionTitle (small gold caps, an optional count and a fine line running on).
- Adventure choice: a grid of picture tiles, three across (src/ui/art_tile.gd: art cover, veil, title, two-line description, stars, region or NIGHTMARE tag, a lock and the reason when locked; gold rim on hover). Click a tile to choose a champion.
- Run panel (right of every adventure screen): a glass panel with section titles and the deck as rows (cost gem, name, items, xN, tinted by card type; adventure_screens.deck_rows() is the data).
- Shop: the wares sit on a glass "For sale" counter with gold price chips (coin + price); card removal has a section title.
- Tests: tests/suites/astral_screens.gd.

## Nightmare enemy growth from powers (adventure flow thread, 2026-12-04)
- Tuned with the star powers thread's sims (level 30, Normal, 12 champions x 10 runs): enemy Nexus alone could not hold max-star Nightmare runs (9.6-9.8 of 10). New `enemy_scaling.stats_from_powers` (AdventureRun.STATS_FROM_POWERS, enemy_power_growth/enemy_power_mult/enemy_extra_gems) grows enemy stats, effects and starting gems with the powers held; on for both Nightmares only. Their sims: Ashen Road 6 stars 7.2, 3 stars 6.7, Crown 6 stars 6.3 of 10.
- Combat setup side `power_mult` multiplies the resolved Power Fantasy numbers (PowerFantasy.side's new `mult`), so Story's 0.85 enemy stats stay. The map details show "Enemy grows with your powers"; the studio map editor has a checkbox. Test: adventure_flow.test_nightmare_enemy_stats_grow_with_powers.

## Phone fixes: scrolling, boss HUD, champion search (2026-12-04, branch claude/project-thread-qri4mz)
Thomas, playing 0.32 on his phone: lists often would not scroll (constellations, achievements), the battle HUD (health, mana, card counts) went missing in full screen in boss fights, and the Champions page needed search and filters.
- Scrolling: TouchInput.touch_scroll now scrolls lists itself from the mouse events Godot makes from a finger, so a drag scrolls wherever it starts. Before, Godot's own touch scrolling stopped at the first control that takes the mouse (the constellation and map pictures, cards, progress bars, drop-downs that opened on press), which is why it worked on some screens and spots and not others. A press only turns into a scroll after SCROLL_SLOP (10 px), so small jitters no longer cancel taps; then the press under the finger is cancelled (Godot's scroll-begin notice). Flicks glide (FLING_DECAY). Nested lists: the innermost list that can move in the drag's direction scrolls. Text areas, sideways drags on sliders and text boxes (blocked_axis), and graph editor nodes (GraphCanvas.owns_drag) keep their own drags. Drop-downs inside lists open when the finger lifts (touch only).
- Quests: the whole page is one scroll list, so achievements get the full height (they used to get a sliver under the quest panels); the scroll position stays put when you claim or switch tabs (menus._restore_scroll).
- Boss HUD: played all 14 bosses with a bot at PC and phone sizes (tools/hud_check.gd) and the HUD was always inside the window, so the likely cause is the phone itself: in immersive full screen the game draws under the camera hole and rounded corners, which sit exactly where the Nexus orbs (left middle), mana dial (right middle) and deck/hand counts (corners) are. New setting Display > "Screen edge space" (edge_margin: auto, off, small, medium, large; SettingsModel.edge_margins, main.apply_edges): automatic keeps every screen clear of the display's unsafe area (DisplayServer.get_display_safe_area, re-checked every second on phones since turning the phone round moves the hole) and adds 10 px on touch screens. The battle now also uses the real screen width (main._content_w instead of a fixed 1252), so on wide phones the hand and enemy hand are centred on the table.
- Main menu footer is pinned to the bottom edge (menus._pin_bottom) instead of fixed y positions.
- Champion search: src/content/champion_filters.gd (search over name, region, homeland, description, card text and playstyle; region; 12 playstyles, PLAYSTYLE_OF for the bundled 60 champions, an optional "playstyle" field on a champion wins, otherwise guessed from the champion card). Shown on the Champions roster (stacked in the roster column) and on the adventure/mode champion choice (when it offers more than 6), with a count and Clear.
- Dev tools: tools/scroll_check.gd (real wheel and finger-drag events over every list on 38 screens; reports lists that don't scroll, drags that also tap, cut-off controls, squeezed lists), tools/hud_check.gd, tools/size_shot.gd (screenshot at any window size, phone layout with "touch").
- Tests: tests/suites/scrolling_and_edges.gd (7), tests/suites/champion_search.gd (4). scroll_check: 0 problems at 2400x1080 touch and 1280x800.
## Champion skill levels and playstyle categories (2026-12-04, branch claude/project-thread-qri4mz)
- Each champion now stores "playstyle" (one category: Aggro, Midrange, Control, Combo, Tempo, Ramp), "themes" (swarm, growth, spells, equipment, defence, removal, death, sacrifice, evasion, engine, alt_win) and "difficulty" (Beginner, Intermediate, Expert). tools/champion_profiles.py writes them for all 60 bundled champions (base, Expansion 1, astra packs).
- Champion page: tags under the description (category, themes, "SKILL: X" coloured green/gold/red). Filter bar: search, region, playstyle (categories with their themes indented under them) and skill level, on the roster and the adventure/mode champion choice. Search also matches the skill level name.
- Studio champion editor Overview tab: Playstyle and Skill level pickers plus theme check boxes. Validator refuses unknown values. Older custom champions without the fields get a guessed playstyle and "intermediate".
- Tests: tests/suites/champion_search.gd (5 tests).

## Scene art for events, healers and defeat (astralab look thread, 2026-12-04)
- Thomas asked for art on events. New art kind `scenes` (art/scenes/<id>.jpg, 960 wide; originals in /mnt/project-files/art/generated/scenes/; prompts tools/art/art_list/scenes.csv; 8 pictures at medium, about $0.40, logged).
- An event node's `event.art` names its picture (the five base events have their own); events without one show `event.jpg`, healers `healer.jpg` (or the node's `art`), the revive screen `defeat.jpg`. AdventureScreens.scene_id / scene_file pick them; the validator checks `event.art` is a string.
- Test: tests/suites/astral_screens.gd test_event_healer_and_defeat_scene_art.

## Champion page in the astralab.win look (astralab look thread, 2026-12-04)
- The champion page's hero area sits on a glass panel ("ChampionHero") with the champion's painting fading in from the right (src/ui/art_banner.gd, "HeroBanner"); the roster ("RosterPanel") and the tab body ("ChampionTabBody") are glass panels, the roster heading is a section title.
- Test: tests/suites/astral_screens.gd test_champion_page_hero_banner; tools/scroll_check.gd reports 0 problems at 1280x800 and 2400x1080 touch.

## Quenna retune and star text cleanup (2026-12-04, branch claude/project-thread-qm8foc)
- After the star rework and the Nightmare enemy scaling, Quenna won almost no Nightmare runs (0 to 3 of 10). Her marks now hurt: both forms have Challenger and Tough; Quenna's summon marks the strongest enemy and deals 2 to each marked enemy; each Bounty also grants her +1|+1; her level 2 deals 2 to each marked enemy at Round Start. Stars: 3-star also creates a Dead or Alive, 4-star grants all allies +1|+0 and champions another +1|+1, 6-star deals 1 to each marked enemy after marking. Starter deck: 2 Recruits out, a third Dead or Alive and Bounty Collector in; Bounty Collector has Tough.
- Sims (level 30, 6 stars, Normal, 20 runs, with the Nightmare enemy scaling): Nightmare Ashen Road 0/10 before, 13/20 now; Nightmare Crown 1/10 before, 4/20 now (most losses are to The Feast Lord at g1, see KNOWN_ISSUES).
- tools/star_powers_rework.py: 2-star texts that start with "Game Start:" now read "Game Start: Gain 1 mana gem and ..." instead of repeating "Game Start:".
- Tests: tests/suites/quenna_retune.gd.

## Modes with painted pictures (astralab look thread, 2026-12-04)
- Each mode row on the Modes tab is a glass panel with a painted picture reused from the screen backgrounds (menu_screens MODE_PICTURE by kind; a mode can name its own background id with "art"). No new art was generated.
- Test: tests/suites/astral_screens.gd test_modes_show_painted_pictures.

## Second level-ups (2026-12-04, branch claude/project-thread-ob4pex)
Thomas asked whether every champion had a second or third level-up form; 53 of 60 levelled only once. Now every champion that levels has a final form (Eternus has no level-up: playing him wins).
- tools/level3_forms.py (idempotent; the JSON wins after tuning): 56 final forms with original names, text and art, in content/base/cards/level3_forms.json and content/packs/expansion1/cards/level3_forms.json (Aurelian and Malachar in their packs' cards.json, mirrored in tools/balance_astralab.py through astra_patch). Kael and Corvin have a final form for each path, Corwen and Ilka one each; Oren's four mask forms lead to Oren, Every Face (all three masks at once) and Rosalind's two stances to the Whole Song (both parts, no more switching).
- Conditions: a bigger number of the same counter (counters are cumulative for the battle) or a counter the levelled form now keeps adding where it used to stop (Varek's Pride, Tova's Command, Brisa's Bond, Hollis's Cornerstones, Garrow's Vigil, Ilse's Dawns, Mordaunt's Dread, Corra's Hoard, Maren's Mended, Rosalind's Harmony, Dagny's Gallops, Juniper's Flurries, Hallam's Oaths; Hesper counts releases of the Lamp, Old Kettu wakes fully when you play a 6+ cost unit). The levelled forms' texts end with "Level up: ...".
- Star powers, relics and the twins' bond that checked a levelled form (champion_on_board / event_card_is) also accept the final form; items ride through both level-ups (CardDB.materialize already followed chains). The final forms are listed in tools/power_level_pass_done.json because their numbers already include the power pass.
- Art: 56 OpenAI pictures at medium quality ($1.94 with one redo), art/cards/*_3.jpg and *_l3.jpg; looks in level3_forms.DESIGNS ("look" = a final-form scene for the champion's usual look, "form_look" = a complete look), read by tools/art/make_art_list.py.
- Balance (tools/simulate_adventure.gd, new `forms` argument prints how often the first and second level-up happen): The Ashen Road, level 10, 30 runs per champion, before -> after: roster median 17 -> 17, mean 15.8 -> 16.0. The second level-up happens in 9-71% of the battles where the champion levels at all (most 20-50%). Biggest lifts: Corvin 6 -> 12, Veyra 19 -> 23, Maren 20 -> 23; no champion lost more than noise. Conditions were tuned twice from these counts. Nightmare: The Ashen Road (level 30, all 6 stars, 10 runs, on main with the enemy growth of PR 49): mean 7.9 -> 8.0 wins of 10, median 10 -> 10; biggest lifts Orrin 5 -> 8, Brannoc 2 -> 4. With star head starts the final form arrives in most Nightmare battles for about half the roster.
- Tests: tests/suites/level3_forms.gd (every champion levels twice, each final form is reached at exactly its condition, stronger stats, texts, items through both level-ups, counters still growing after the first level-up, masks and stances, widened conditions).

## Relic upgrades, duplicates, upgrade choices, Weekly Cache and world adventures (2026-12-04, branch claude/project-thread-yws3oq)
Five progression systems, all our own take, with every number in content/base/economy.json or modes.json:
- Relic upgrades (src/progression/relic_ranks.gd, Progression "relic ranks"): an owned relic goes from rank I to III for currencies (economy `relic_upgrades.costs` per rarity). An upgraded relic is a derived relic `<id>+<rank>` built on demand by CardDB.ability_source: its damage, heal, stat, stack, countdown and spell-mana numbers grow by the rank's `scale` (x1.5, x2, at least +1) and its text is rewritten; relics with no such numbers get the rank's `fallback` start bonus (max Nexus, gold). Loadouts hand runs the ranked id (Progression.equipped_relics). Upgrade buttons are on Champions > Relics.
- Duplicates (Progression "duplicates and overflow", economy `duplicates`): a relic you already own turns into wild fragments and gemstones (by rarity); old saves' extra copies convert once at load. Fragments for a champion whose fragment stars are all bought go to wild fragments; XP past level 50 pays 1 wild fragment per 200 XP. The end-of-run screen lists what converted.
- Card upgrade choices (AdventureRun "upgrade stops"): upgrade offers carry two versions per card (`items`; reward/shop field `versions`, 1-3, default 2) and choose_upgrade(i, version) takes one; every shop sells one upgrade ware (shop `upgrades`, default 1) bought with buy(i, version). Ten new upgrade versions in content/base/items/upgrade_versions.json give every card type at least two choices.
- Weekly Cache (src/progression/vault.gd, src/ui/cache_screen.gd, main menu CACHE): runs add embers (economy `vault.points`, from Goals.run_stats); five tiers; at the weekly reset (the quest schedule's) the cache is sealed and waits to be opened; tiers 3 and 5 offer 1 of 3 relics (unowned first).
- World adventures (src/adventure/world.gd, modes.json kind `world`, content/base/modes/worlds.json): one run through several adventures as chapters; deck, powers, gold and supports carry; each chapter banks a reward kept even on a later loss; the start of each chapter is a checkpoint (`checkpoints` retries for the whole world) offered on the defeated screen; the last chapter pays `rewards.win`. Two worlds: The Long Ember Road (Ashen Road, Frostmere, Undercity) and Descent to the Crown (Undercity, Rift Below, Crown of Ash).
- Studio: the Rewards form edits relic upgrade costs, duplicate values, max-level XP and the cache's embers and tiers. Worlds are edited as modes.json entries (validated by tools/validate_content.py).
- Tests: tests/suites/pocs_systems.gd. Screens: xvfb-run -a godot --path . --audio-driver Dummy -s tools/systems_shots.gd -- <cache|cache_pick|chapter|checkpoint|upgrade|shop|relics|modes> out.png.

## Bug sweep and 0.33 (2026-12-04, polish thread)
- tools/monkey.gd: random-play bug hunter. Runs the real game (main.gd in a SceneTree), presses random visible buttons and, in battles, mostly plays AI moves for you; catches every engine/script error through a Logger with the last steps; flags screens with no buttons ("stuck"). `-- steps=N seed=S [phone] [-v]`; each seed has its own save and pack folders (user://monkey_profiles/s<seed>) and a flushed step trace (s<seed>_trace.txt) for hard crashes. Exit code = distinct errors. 54,000 steps over 18 seeds before 0.33.
- Fixed from it: Packs screen endless layout loop with ~30 packs (the wrapped load order label taller than the screen; now in its own bounded scroll box); use_profile left goals and modes on the old profile and an old Progression (quest progress written to the wrong profile, missing-champion errors after pack changes); sandbox Lab kept card/deck ids from removed packs (_list drops them, _pick falls back to the shown entry); studio Save with a bundled pack entry selected (_resync after reload, preview null guard) and the champion Cards tab after a reload (_card_ids lists only cards the model can read); art_motifs moon crescent self-intersection (and _closed skips the fill of shapes that cannot be triangulated).
- Card backs redrawn (CardWidget._draw_back: frame, lattice, star sigil, edge ornaments) and the enemy hand peeks 46 px instead of 36 (Thomas's phone screenshot showed bare outlines). tools/screenshot.gd takes a WxH size (1733x800 = 19.5:9 phone).
- Tests: tests/suites/bug_sweep.gd.
## Adventures batch 3: nine new adventures and new enemy encounters (2026-12-04, branch claude/project-thread-57x244)
Thomas asked for more adventures and more varied enemy encounters at every level. All original; no new art was generated.
- tools/adventures_batch3.py writes content/base/adventures/adventures_batch3.json (nine adventures), content/base/powers/encounters_batch3.json (15 boss and 6 elite powers, enemy-only), content/base/powers/node_effects2.json (11 more enemy node effects, rolled on every adventure's battle stops, 3 of them elite/boss only) and the adventures' rewards in economy.json. Tile pictures in art/adventures are crops of the painted region backgrounds (art/backgrounds), Nightmares tinted red.
- Adventures: Thornwild Ramble (1 star, short and gentle), Saltspire Shallows (2, secret boss The Storm Lantern), Hollowfen Vigil (3), Starweald Observatory (4), The Iron March (5, two mid-bosses), The Deep Forge (6, secret boss The Unquenched Flame), The Blood Pits (7, two mid-bosses), Nightmare: Hollowfen Vigil (7) and Nightmare: The Ninefold Gauntlet (9, one battle from each region; the final boss gains a new power at rounds 3, 6 and 9). Both Nightmares use the Nightmare mutators and enemy_scaling.stats_from_powers.
- Every adventure has the standard structure (Starting Boon, one battle, Sworn Ally, a mid-boss with a champion item and a power, a champion item stop). 37 region-themed enemy decks built from the regions' general cards; some fights start with a landmark or unit on the board or with extra mana gems; elites carry elite powers (Shield Wall, Bloodthirst, Undertow, Ember Heart, Star Ward, Deep Roots); every boss has a half-health phase. Eight new events.
- Unlocks: 1 and 2 stars open from the start; 3 to 7 stars need 1 to 5 adventure wins; Nightmare Hollowfen needs Hollowfen Vigil and 3 wins; the Gauntlet needs The Blood Pits and 5 wins.
- Sims (tools/simulate_adventure.gd, every champion incl. packs, 5 runs each = 300 runs). Story, level 1: old Ashen Road 241, Frostmere 223, Undercity 171, Rift Below 155, Crown of Ash 188; new Thornwild 255, Saltspire 207, Hollowfen 205, Starweald 209, Iron March 204, Deep Forge 199, Blood Pits 202. Normal, level 10: old 167 / 211 / 111 / 96 / 125; new 229 / 191 / 159 / 118 / 131 / 175 / 160. Nightmares at level 30 with all stars: Ashen Road 271, Nightmare Hollowfen 250, Gauntlet 218, Crown 221. So the new adventures are a little easier than the old ones at the same stars, and the Nightmares stay the hardest.
- Tests: tests/suites/adventures_batch3.gd (structure, levels 1-7 and 9, unlock chain, every new battle stop plays out between bots, boss phases, the herald's learned powers, new node effects roll and fire once).

## Two more world adventures (2026-12-04, branch claude/project-thread-yws3oq)
- With the adventures thread's new maps merged (PR 58), content/base/modes/worlds.json adds The Wildwater Road (Thornwild Ramble, Saltspire Shallows, Hollowfen Vigil; 2 stars) and The Iron Descent (Starweald Observatory, Iron March, Deep Forge, Blood Pits; 4 chapters, 5 stars). Test: pocs_systems test_longer_world_reaches_its_fourth_chapter.

## Expansion 1 batch 4: Gilda and Peregrine (2026-12-04, branch claude/project-thread-tolslr)
Two champions from Thomas's own ideas, designed fresh (design doc: Claude Doc "New champions and keywords: proposal").
- Gilda Rivetbright (Gearhaven, Rivet Row): Outfit gives units on the board card items; Hone raises them common -> rare -> epic -> legendary every round; her allies get +1|+0 each round per epic or legendary item on the board. After a won battle each card's best ladder item stays on one copy in the deck for the adventure. Levels at 4 Hones.
- Peregrine Thimble (Hollowfen, Thimblewick): shuffles Talismans into the deck. A Talisman drawn with an ally on board is used at once (free, replaced): it rolls a rarity and grants that rarity's stats and random keywords. Luck bends the odds; her six star powers chase epic and legendary rolls (pity, double rolls, a legendary for everyone). Levels at 3 rare-or-better rolls.
- Engine: src/engine/item_rarity.gd; ops outfit, hone, talisman; triggers ally_honed, talisman_rolled; condition event_rarity_at_least; count fine_items; item fields ladder/upgrades_to; card fields talisman, talisman_magnet, talisman_bonus (schema, vocabulary, validators, describe, studio rarity picker, EFFECT_ENGINE.md, CONTENT_SCHEMA.md). AI scores the new ops.
- Content: tools/expansion1_batch4.py -> content/packs/expansion1/<kind>/expansion1_batch4.json (16 ladder items, 15 cards, 2 relics, 12 star powers with all six stars). Art: 33 OpenAI pictures ($0.96; the four rarities of a ladder share one picture).
- Tests: tests/suites/expansion1_batch4.gd (9 tests).

## Expansion 1 batch 5: Agathe and Dorrit (2026-12-04, branch claude/project-thread-tolslr)
Two champions whose keywords put units on the enemy's side (pipeline 3 design doc).
- Agathe Gloamwick (Hollowfen, Wickmere): Fickle units cross at Round Start to a side with fewer units and stop being Fickle. Agathe keeps her own Fickle units (fickle_anchor), gifts the enemy Bog Mites, lures enemies with Fickle (Marsh Lantern, Whispered Promise) and grants every unit that crosses to her +2|+2. Levels at 3 and 8 units crossed over.
- Dorrit Glasswright (Saltspire, Glassmouth): Reflect casts a glass copy (the unit's Power, 1 Health, Vulnerable) onto the enemy's board. When it dies, the original gains its own stats again and you draw 1. Shatterpoint and Hall of Mirrors break them; the final form casts 1|1 Reflections. Levels at 3 and 8 Reflections shattered.
- Engine: Combat.switch_side, _fickle_drift, reflect, _shatter; summon `side` (own/enemy/fewer); op reflect; target enemy_reflections; triggers ally_joins, reflection_shatters; AI scores gifts, Fickle on enemies and Reflect. Keywords fickle and reflect (icons, board looks).
- Content: tools/expansion1_batch5.py -> content/packs/expansion1/<kind>/expansion1_batch5.json; token base:reflection in content/base/cards/reflection.json. Art: 36 OpenAI pictures ($1.08).
- Balance (Ashen Road level 10, 60 runs): Agathe 20, Dorrit 22. First tries were 4 and 4 (full-stat Reflections gave the enemy too much; Fickle swung units back and forth).
- Tests: tests/suites/expansion1_batch5.gd (11 tests).

## Expansion 1 batch 6: Wenna and Corisande (2026-12-04, branch claude/project-thread-tolslr)
Two champions who play the opponent (pipeline 3 design doc).
- Wenna Hushfoot (Frostmere, Rimecairn): the Din. Once she stirs the Wyrm, every card played adds its cost to a shared meter shown in the battle bar; at 20 the Wyrm wakes on whoever played the card (6 Nexus damage, their two strongest units Stunned). Hushed cards add nothing, Clamour adds more, effects can push it to 19 but never wake it. Levels when the Wyrm wakes on the enemy (1, then 3 times).
- Corisande Pike (Iron Dominion, Pikehold): Gambit. Secretly call the enemy's move before Round End (attack, spell, unit, quiet); a correct call pays and adds Insight. Levels at 4 and 9 Insight.
- Engine: Combat din/_add_din/stir_din/_wyrm_wakes and ask_gambit/_settle_gambits; ops din, gambit; triggers wyrm_wakes_on_enemy, gambit_pays; AI avoids tipping the Din and reads the enemy for its calls; battle bar chips DIN and GAMBIT; choice panel title GAMBIT.
- Content: tools/expansion1_batch6.py -> content/packs/expansion1/<kind>/expansion1_batch6.json; call cards in content/base/cards/gambit_calls.json. Art: 38 OpenAI pictures ($1.15).
- Balance (Ashen Road level 10, 60 runs): Wenna 19, Corisande 19 (first try 31: no Gambit on summon, Read the Field costs 2, smaller payouts, level-ups at 4/9 Insight).
- Tests: tests/suites/expansion1_batch6.gd (12 tests).

## Expansion 1 batch 7: Tessaly and Sabine (2026-12-04, branch claude/project-thread-tolslr)
The last two of the eight pipeline-3 champions Thomas picked.
- Tessaly Hitch (Saltspire, Hitchwater): Knot. Ties hand cards into one Knot that costs their total minus 2 and plays them in order; Knotted cards do more inside a Knot (Snare also Frostbites, Anchor Line arrives Tough with Barrier, Fisher's Gamble draws 3, Deckhand Pair brings a twin). Levels at 2 and 5 Knots played.
- Sabine Underveil (Starweald, the Star-Court): Masquerade. Her units arrive with two Masks the enemy can't tell apart; Masks deal no damage and shatter when they strike, are hit or are targeted by an enemy effect (a Ruse). Levels at 4 and 10 Ruses.
- Engine: CardDB knots (with_knot, knot_parts, knot_part_ok), Combat.knot_hand, masquerade, shatter_mask; ops knot, masquerade; targets summoned, all_ally_masks; count masks; triggers knot_played, mask_shatters. UI: your own Masks show a Mask keyword; Knots show in hand with their first part's art.
- Content: tools/expansion1_batch7.py -> content/packs/expansion1/<kind>/expansion1_batch7.json. Art: 33 OpenAI pictures ($0.98).
- Balance (Ashen Road level 10, 60 runs): Tessaly 19, Sabine 23 (first runs 14 and 27: Knots now cost 2 less instead of 1, cheaper Tessaly supports; Courtier costs 3, Sabine levels at 4/10 Ruses).
- Tests: tests/suites/expansion1_batch7.gd (10 tests).
## Champion tracker and results screen (astralab look thread, 2026-12-04)
- Thomas asked what astralab.win can bring us closer to Path of Champions. astralab.win has no adventure or progression mode (menus: tutorial, play online/local, tournaments, deckbuilder, match history, sandbox, simulation, workshop, cards), so the useful pieces are its deck-side champion tracker and PoC-style results. The PoC gaps thread owns stop rarity, traders, richer events, first-win rewards, comeback boons and journeys.
- Champion tracker (src/ui/champion_tracker.gd): beside your deck pile in battle, one round portrait per champion of yours that can still level (board, then hand, then deck), with a ring for its level-up counter and "value/needed". Only your side (the enemy deck is hidden). entries(game, side) is pure data.
- Results screen (AdventureScreens.show_end): glass hero with the champion's card and painting, VICTORY/DEFEAT, an XP bar that fills (xp_bar_plan; tween only in the scene tree with effects on), a chip per level gained with its rewards, six stat tiles (result_stats) and reward chips (result_lines: currencies, relics, conversions, world, cache, mode, legend, quests). Screenshot scenario "adventure_end".
- Tests: tests/suites/results_and_tracker.gd. scroll_check (1778x800 touch) and hud_check: 0 problems.

## Path of Champions gaps: stop tiers, traders, richer events, first wins, comebacks, journeys (2026-12-04, branch claude/project-thread-fupygf)
- Gap audit against the official mode's systems (public wiki pages and patch notes, read for how systems work; nothing copied): docs/designs/poc_gap_list.md lists what we had, what was missing and what this branch builds.
- Stop tiers (src/adventure/wayfarers.gd): non-battle stops roll common/rare/epic from stops.json (66/25/9); rare and epic stops add an option, gold, a rarity floor, heal more and discount prices. Gems on the map orbs, explained on hover. The Ashen Road stays plain (stop_tiers false); the opening's boon and support stops never roll.
- Traders (stop type "trader"): ten original traders with services paid in gold or Nexus health at prices that grow per use: rerolls, revives, healing, max Nexus, power or item choices (the trader reopens after the choice), sell a card, cut every copy, copy a card, trade a power for a rarer one, and cheap damaged cards (four burden items). Every base adventure gained a trader stop and most a library event (tools/wayfarers_batch1.py adds them beside an existing middle stop; re-run it after tools/adventures_batch3.py). Generated maps turn about two in five card/gold stops into traders.
- Richer events: requirements (gold, powers, region, champion, relic, flags), chance outcomes with shown odds, optional fights for a reward, flags that open secret stops or later options. Ten library events use them.
- First victory bonus per champion and adventure, comeback boon (a free common power choice, claimed from the map, after a run lost before any win), Champion Journeys (four story legs per champion gated by stars, first-clear rewards including a rare and an epic relic; Journey tab on the champion page, "Set out" starts the leg).
- Champion Marks (src/progression/marks.gd, content/base/marks.json): twelve marks bought once with stardust and gemstones and bound to a champion with 3 stars (great marks: 6); a bound mark adds its power to every adventure. Marks tab on the champion page.
- Reward profile switches: item_scope (Studio > Rewards, "Items go on every copy", off by default) and revive_full_health (a revive restarts at full Nexus health, on by default, as the official mode changed in 2024).
- Tests: tests/suites/wayfarers.gd, tests/suites/journeys.gd, tests/suites/marks.gd.
## Worlds Beyond pack: nine themed champions with free art (2026-12-04, branch claude/project-thread-kgkmix)
- New bundled pack `content/packs/beyond` ("Worlds Beyond", togglable on the Packs screen), built by `tools/beyond_batch1.py` (fragment files `<kind>/beyond_batch1.json`; the JSON is the source of truth after tuning). Three themed sets, each its own region, all original characters:
  - **The Starfall** (star-born visitors): Ixa Thrumm (countdown beacons that land Ark Sentinels and the Ark Herald), Quorra-Vel (Abduct: capture the weakest enemy while the unit lives), Nnel the Many (Mutagen: random keywords).
  - **The Moonward Isles** (samurai, ronin, shadow clans): Hayato Kirisame (Iai: cut the attacker for 2 when blocking), Chiyo Hanabira (Blossom: each death drops a petal on the enemy Nexus; Ephemeral Petal Spirits), Kuroha (Lurk + Ambush: grow in hand, hit the weakest enemy on arrival).
  - **Hikari Academy** (anime-style heroes): Hoshi Amane (Seal: a unit that kills puts a copy of its victim in your hand), Haru Kazemiya (Bonded: friendship buffs your champion), Kaiden Hoshiro (Light gauge: grows into a giant for one round, shrinks back at Round End).
- Each champion: base + two level-ups, a champion spell, six star powers (one-star replaced by three-star), signature relic, constellation, level rewards with starting-deck items, 5-7 support cards. 95 cards, 54 star powers, 9 relics, 7 pack keywords (`beyond:abduct`, `mutagen`, `iai`, `blossom`, `ambush`, `seal`, `bonded`, defined with abilities, so no engine code per keyword).
- Engine: on_kill now carries the killed unit's card as event_card (Seal = on_kill -> copy_to_hand). Nothing else changed in the engine.
- Art with no AI credits: 104 public-domain artworks released as CC0 by the Art Institute of Chicago, the Cleveland Museum of Art and the Met (Redon lithographs and pastels for the Starfall; Yoshitoshi, Kuniyoshi, Hokusai and Hiroshige prints for the Isles and the Academy; Mucha posters; armour, tsuba, inro and netsuke photographs for relics and mechs). `tools/art/beyond_art.py` downloads (cached in /mnt/project-files/art/free_sources/beyond/), trims paper margins, crops to 704x905 / 512x512 and tones them; `tools/art/beyond_art.json` holds every source page and licence. Credits: art/LICENSES_BEYOND.md and the Credits screen (new list read from assets/credits/art_*.json). The museum APIs were added to the "Open AI Art" environment's allowed hosts (Thomas pre-approved); Wikimedia stays throttled.
- Balance (Ashen Road level 10, 60 runs; roster median 27/60 on this main): Quorra 32, Haru 29, Nnel 29, Hoshi 27, Chiyo 23, Ixa 20, Kaiden 20, Hayato 19, Kuroha 19. First tries were Nnel 59 (a random Elusive/Fearsome plus +1|+1 on every unit every round) and Ixa/Kaiden/Hayato 10-14.
- Tests: tests/suites/worlds_beyond.gd (roster, credits for every picture, each keyword, Ixa's landing, Kaiden growing and levelling).

## Worlds Beyond batch 2 (2026-12-04, tools/beyond_batch2.py)
- Three more champions in the Worlds Beyond pack, one per set, with base form, two level-ups, champion spell, six star powers,
  signature relic and support cards: Seskra the Seeder (The Starfall; Infest: a harmful keyword on enemy units that deals 1 to
  them each Round Start and hatches a Skitterling on your side when they die), Tomoe Shirasagi (The Moonward Isles; Duel: when
  she attacks she first strikes the weakest enemy one on one), Rin Kagehara (Hikari Academy; Promote: +2|+2 on a Nexus strike,
  then the keyword is gone until granted again).
- Engine: op `duel {target, fighter?, on_win?}`, trigger `ally_wins_duel` (Combat.won_duel, counter duels_won), add_counter
  `side: "enemy"`. AI scores duels (ai_player.gd). Schema, vocabulary and EFFECT_ENGINE.md updated.
- Art: 32 more public-domain museum pictures (Redon, Harunobu, Kunimasa, Hiroshige, Met chess pieces...), rows in
  tools/art/beyond_art.json, credits regenerated. No AI spend.
- Sims (Ashen Road L10, 60 runs; roster median 27): Seskra 31, Tomoe 31, Rin 23. Tests: tests/suites/worlds_beyond2.gd.

## Worlds Beyond batch 3: The Ashfall Frontier (2026-12-05, tools/beyond_batch3.py)
- A fourth themed set (region "The Ashfall Frontier": gunslingers, marshals and peddlers of the ash plains), three original
  champions with two level-ups, champion spell, six star powers, signature relic and support cards each:
  Silas Crowe (Rounds: a stacking keyword; a unit fires every Round at random enemies when it attacks or blocks),
  Ada Vance (Bounty: a harmful keyword plus Vulnerable; when the unit dies its poster draws 1; Ada grows and earns gold),
  Hettie Brine (Brew: create a random 1-cost Tonic spell; Tonic drinkers grow). No engine changes.
- Art: 34 public-domain museum pictures (Remington bronzes and paintings, 19th-century tintypes and daguerreotypes,
  Met Colt revolvers, apothecary bottles and jars), rows in tools/art/beyond_art.json, credits regenerated. No AI spend.
- Sims (Ashen Road L10, 60 runs; roster median 27): Silas 33, Ada 26, Hettie 22. Tests: tests/suites/worlds_beyond3.gd.

## Expansion 1 batch 8: Kesh and Almer (2026-12-04, branch claude/project-thread-tolslr)
The two extra pipeline-3 champions Thomas asked for if art credit remained.
- Kesh Thrumhollow (Crimson Reach, the Thrum Pits): Cadence. A card is On the Beat when it is the same type as the card you played in that place last round; Beat: clauses hit harder, Kesh grows +1|+1 per Beat, and three Beats in a round make a Drumroll (Rally). Change of Tempo makes the next card On the Beat. Levels at 5 and 14 Beats.
- Almer Turnwheel (Thornwild, Turnwheel Hollow): Seasons. Summoning him starts the Wheel; it turns Spring, Summer, Autumn, Winter each Round Start for both players. Almer grows each turn and gets a gift per season (Sprouts, an army buff, draw, Frostbite); his supports have season bonuses on a plain baseline. Levels at 3 and 7 turns.
- Engine: Combat._cadence/would_be_on_beat, start_season/turn_season (season in CLONE_FIELDS); op season; conditions on_beat, season_is; count season; triggers on_beat, drumroll, season_turns. UI chips show your song and the season. AI: small bonus for plays that land On the Beat, scoring for the season op.
- Content: tools/expansion1_batch8.py -> content/packs/expansion1/<kind>/expansion1_batch8.json. Art: 31 OpenAI pictures ($0.93).
- Balance (Ashen Road level 10, 60 runs): Kesh 20, Almer 17 (first runs 16 and 8: Kesh +1|+1 per Beat and levels at 5; Almer 3|4, grows when the Wheel turns, levels at 3/7 turns, supports got a baseline).
- Tests: tests/suites/expansion1_batch8.gd (9 tests).
## Worlds Beyond batch 4: The Gaslit Veil (2026-12-05, tools/beyond_batch4.py)
- A fifth themed set (region "The Gaslit Veil": gothic horror in a fog-bound city of lamplight), three original champions with
  two level-ups, champion spell, six star powers, signature relic and support cards each:
  Morwen Ashgrave (Embrace: when an enemy follower dies it rises on your side as an Ephemeral thrall, once a round per unit;
  her final form makes thralls permanent), Madame Ottilie Grisewood (seances: dead allies return as Ephemeral ghosts while
  staying in the grave), Dr. Ignatius Pike (Spare Parts from any death stitch Patchwork Horrors that grow with your dead).
- Engine: revive takes keep (a ghost revive; the card stays in the grave). Schema, vocabulary and EFFECT_ENGINE.md updated.
- Art: 30 public-domain museum pictures (Goya, Fuseli, Doré, Redon, Munch, Church; a Roman cameo, a hair-work mourning brooch,
  an 18th-century sundial), rows in tools/art/beyond_art.json, credits regenerated. No AI spend.
- Sims (Ashen Road L10, 60 runs; roster median 27): Morwen 33, Pike 26, Ottilie 24. Tests: tests/suites/worlds_beyond4.gd.

## Worlds Beyond batch 5: The Gilded Necropolis (2026-12-05, tools/beyond_batch5.py)
- A sixth themed set (region "The Gilded Necropolis": a desert kingdom of tombs, tithes and scarabs; invented names only,
  no real gods or pharaohs), three original champions with two level-ups, champion spell, six star powers, signature relic
  and support cards each:
  Vizier Teremun (Tithe: enemy hand cards cost more; shatters enemy mana gems; Thomas asked for a mana-tax champion),
  Queen Nefrekka (Embalm: grants allies Deathless and grows them when they refuse to die),
  Takharu, Scarab Warden (Sacred Scarabs dig back into the deck when they die and return stronger).
- Engine: ops `tax` and `shatter_gem` (enemy keeps at least 1 gem), trigger `ally_refuses_death` (counter refused_death);
  AI scores both ops. Schema, vocabulary and EFFECT_ENGINE.md updated.
- Art: 31 public-domain museum pictures (Met and Cleveland Egyptian collections: statues, coffins, canopic jars, scarabs,
  reliefs; Louis Haghe lithographs of the Nile), rows in tools/art/beyond_art.json, credits regenerated. No AI spend.
- Sims (Ashen Road L10, 60 runs; roster median 27): Nefrekka 35, Takharu 32, Teremun 24. Tests: tests/suites/worlds_beyond5.gd.

## Card power audit and power curve check (2026-12-05, branch claude/project-thread-y61kqm)
- Thomas asked for every card to match the power level we want (player cards "high and strong", enemy cards weaker), for
  the cards being made now as well. New tool tools/card_curve.py scores all 1,070 cards (base, Expansion 1, Worlds Beyond,
  the three Astralab packs) in stat points against a curve per type and cost, fitted to the median player card. It knows
  which cards the player can get and which only enemies use. The validator (and so CI) runs it: player cards must reach
  0.8 x curve, enemy-only cards stay under 1.15 x, and each inline enemy deck list must average at most 0.95 x the
  champions' starting decks. `python tools/card_curve.py` lists flagged cards; `--card <id>` explains one score.
- tools/card_power_pass.py lifted the 139 player cards under the floor (134, then 5 from Worlds Beyond batches 4 and 5 after rebases) to about 0.88 (units +1 to +3 stats, spells and
  landmarks +1 on their numbers with the text rewritten, faster countdowns, or cost -1) and swapped 332 copies in 52 enemy
  deck lists toward weaker cards of the same list, or of the same region, type and cost. Change list:
  docs/balance/card_power_pass_2026-12-05.md. The enemy-only Beacon Pyre and the engine test cards (Ashen Recruit, Spark,
  Cinder Bolt, Iron Edge) keep their numbers (tests rely on them; listed in card_curve.ALLOW).
- Sims, all 83 champions, before -> after: Ashen Road L10 (60 runs) median 28 -> 27/60, total wins 2496 -> 2510;
  Nightmare Ashen Road L30 all stars (10 runs) median 9 -> 9, mean 6.2 -> 6.3; Nightmare Crown median 6 -> 7, mean
  5.6 -> 5.6. Win rates hardly move because most adventure enemies play champion starting decks, which share the lifted
  cards; the enemy-only lists got weaker. Nightmares stay as hard as before.
- Tests: tests/test_card_curve.py (pytest); 12 Godot checks updated for the new card numbers.

## Worlds Beyond batch 6: The Starfall grows (2026-12-05, tools/beyond_batch6.py)
- Thomas asked for each of the first four Worlds Beyond sets to reach 10 champions. Three more for The Starfall (now 7):
  Vel-Orrun, the Gravity Well (Crush: enemies lose Power for good and collapse at 0 Power),
  Oxx, the Star-Eater (Hunger: unspent mana at Round End feeds him; holding mana back is the decision),
  Kessa-9, Clonemother (the first follower you play each round gets an Ephemeral clone). No engine changes.
- Art: 32 public-domain pictures (19th-century moon and eclipse photographs, NASA Lunar Orbiter frames, Klinger and Redon
  prints, Met orreries, microscopes and astrolabes), rows in tools/art/beyond_art.json, credits regenerated. No AI spend.
- Sims (Ashen Road L10, 60 runs; roster median 27): Kessa 27, Oxx 25, Vel-Orrun 22. Tests: tests/suites/worlds_beyond6.gd.

## Worlds Beyond batch 7: The Starfall complete (2026-12-05, tools/beyond_batch7.py)
- The last three Starfall champions (the set now has 10), each with its own pack keyword and tooltip:
  Ul-Shen, the Cataloguer (Study: when summoned, create a copy of the strongest enemy in your hand),
  Vrell, the Hive Queen (Hive drones: when one dies, every ally inherits its keywords),
  Aunee, the Ascendant (Ascended: at Round End your strongest ally with 6+ Power ascends: Elusive and +0|+2).
  No engine changes.
- Art: 31 public-domain pictures (Blake engravings and wood engravings, Met insect studies and
  Hoefnagel plates, Cleveland and AIC drawings, an Augsburg curiosity cabinet), rows in tools/art/beyond_art.json. No AI spend.
- Sims (Ashen Road L10, 60 runs; roster median 27): Aunee 32, Ul-Shen 28, Vrell 25. Tests: tests/suites/worlds_beyond7.gd.

## Worlds Beyond keyword retrofit (2026-12-05, tools/beyond_keywords_retrofit.py)
- Thomas asked whether every Worlds Beyond champion has its own keyword. Eleven champions had their mechanic only as
  card text, so it is now a named pack keyword with a tooltip, printed on the champion (every form) and the cards that
  use it: Signal (Ixa), Kindle (Kaiden), Brew (Hettie), Seance (Ottilie), Salvage (Pike), Tithe (Teremun),
  Embalm (Nefrekka), Rebirth (Takharu), Crush (Vel-Orrun), Hunger (Oxx), Clone (Kessa-9). 85 cards.
- They are markers (no abilities of their own): the cards keep their tuned abilities, so balance is unchanged.
  The script edits the JSON in place and is idempotent. tests/test_beyond_keywords.py checks every Beyond champion
  prints or plants a pack keyword.

## Worlds Beyond batches 8-9: The Moonward Isles complete (2026-12-05, tools/beyond_batch8.py, beyond_batch9.py)
- Six more Moonward Isles champions (the set now has 10), each with its own pack keyword:
  Sumi Kurogane (Inked: grows +1|+0 when you cast a spell; spells paint Ink Sketches),
  Daigo Raiko (Drumbeat: stacking, spent on attack or block for +1|+0 for good and +0|+1 this round each),
  Hisoka Tsumuji (Gust: when summoned, the weakest enemy returns to its owner's hand),
  Tsubaki (Foxfire: harmful stacking burn on enemies, 1 damage per stack at Round End, then one goes out),
  Hanae Shizuka (Serenity: Round End, if you didn't attack this round, +0|+1), Kenzo Matsuda (Prune: deal 1 to an ally,
  then +1|+2). Every new champion has a Journey story (also added for Ul-Shen, Vrell and Aunee).
- Engine/validator: pack keywords may now be named in value expressions ({"stacks": "<pack>:kw"}) inside the same pack
  (Validator._extra); Foxfire burns by its own stack count.
- Art: 67 public-domain ukiyo-e prints, ink paintings and tea/garden objects (Met, Cleveland, AIC). No AI spend.
- Sims (Ashen Road L10, 60 runs, main with hidden trails; reference Hayato 15, Silas 25, Quorra 26, Tomoe 28):
  Sumi 21, Daigo 17, Hisoka 30, Tsubaki 29, Hanae 26, Kenzo 31. Tests: tests/suites/worlds_beyond8.gd, worlds_beyond9.gd.

## Worlds Beyond batches 10-11: Hikari Academy complete (2026-12-05, tools/beyond_batch10.py, beyond_batch11.py)
- Six more Hikari Academy champions (the set now has 10), each with its own pack keyword:
  Koharu Ibuki (Tempo: when summoned, +1|+1 for each other card you played this round),
  Takumi Seno (Pilot: when equipped, +1|+1 and draw 1; Mecha Frames are equipment),
  Tokiko Minase (Rewind: when a Rewind ally dies, a copy returns to your hand, eight Rewinds a game),
  Ayame Kurosawa (Detention: harmful; at Round Start the unit is Stunned and loses Detention),
  Kyo Amane (Psi: when summoned, the strongest enemy gets -2|-0 this round),
  Reiko Shirogane (Council: when you summon another Council ally, I get +1|+1; uses condition event_is_other).
  Each has a final form, champion spell, six star powers, signature relic, Journey story and profile. No engine changes.
- Art: 68 public-domain pictures (Met, Cleveland, AIC): Japanese armour as mecha frames, clocks and watches, crystal
  balls, ukiyo-e and Mucha. No AI spend.
- Sims (Ashen Road L10, 60 runs): Koharu 23, Takumi 28, Tokiko 22, Ayame 28, Kyo 20, Reiko 23.
  Tests: tests/suites/worlds_beyond10.gd, worlds_beyond11.gd.

## Worlds Beyond batches 12-13: The Ashfall Frontier complete (2026-12-05, tools/beyond_batch12.py, beyond_batch13.py)
- Seven more Ashfall Frontier champions (the set now has 10), each with its own pack keyword:
  Ezra Thorne (Lockup: when summoned, capture the weakest enemy until I leave play; levels on units_captured),
  Grady Burke (Fuse: stacking; loses 1 each Round Start and the unit explodes at 0 for its Power on the strongest enemy and
  the enemy Nexus; Light the Fuse turns any ally into a bomb), Jed Cole (Prospect: Round Start, dig up a 0-cost Gold
  Nugget), Mae Holloway (Quickdraw: when summoned, deal 1 to the weakest enemy), Wren Calloway (Stampede: attacking allies
  get +1|+0), Odessa Wick (Venom: harmful and stacking, the unit takes 1 per Venom when it attacks or blocks) and Hosea
  Grant (Rails: Round Start, the costliest hand card costs 1 less). No engine changes. Note: a printed stacking keyword
  already brings one stack, so "start with Fuse N" adds N-1 on summon; effects may carry their own "conditions" (checked
  when that effect runs, used for the Fuse blast).
- Art: 78 public-domain pictures (Met, Cleveland, AIC): Remington bronzes and paintings, Winslow Homer, Rosa Bonheur
  horses, tintypes and daguerreotypes, Colt revolvers, railroad photographs, powder horns and snake jewellery. No AI spend.
- Sims (Ashen Road L10, 60 runs): Ezra 28, Grady 24, Jed 31, Mae 25, Wren 19, Odessa 27, Hosea 24.
  Tests: tests/suites/worlds_beyond12.gd, worlds_beyond13.gd.
- Koharu's keyword is now called Tempo (id beyond:momentum kept) so it no longer shares a name with the base Momentum.

## Worlds Beyond batches 14-15: The Gaslit Veil complete (2026-12-05, tools/beyond_batch14.py, beyond_batch15.py)
- Seven more Gaslit Veil champions (the set now has 10), each with its own pack keyword:
  Linnet Hargreave the Dollmaker (Gift: when summoned, give the enemy a Cursed Doll, a 0|2 token that can't block, is
  Vulnerable and carries Cursed, a harmful keyword that deals 1 to its own Nexus every Round Start; Linnet levels on
  curses; Thomas asked for a champion who hands the opponent units with heavy downsides), Ambrose Thale (Clue: striking a
  unit or the Nexus gathers a Clue; his levelled forms hit the strongest enemy for every 2 Clues), Edmund Gray (Feral: +1|+1
  when I survive damage), Aisling (Wail: when I die, 1 to all enemies), Father Lucan Ashby (Sanctify: when summoned,
  Silence the weakest enemy), Nell Blackwing (Carrion: +1|+0 when an enemy dies) and Grimwald (Vigil: +1|+1 when I
  block). No engine changes; the Cursed Doll is summoned with summon side "enemy".
- Art: 78 public-domain pictures (Met, Cleveland, AIC): 19th-century dolls and music boxes, Rowlandson watchmen, Tiepolo's
  old man with a magnifying glass, Oudry wolves, Hamlet ghost prints, a ghost stereoscope card, Manet's ravens for Poe,
  Kyosai crows, Meryon's gargoyles and cathedral photographs. No AI spend.
- Sims (Ashen Road L10, 60 runs): Linnet 31, Thale 19, Edmund 28, Aisling 29, Lucan 24, Nell 31, Grimwald 21.
  Tests: tests/suites/worlds_beyond14.gd, worlds_beyond15.gd.

## Worlds Beyond batches 16-17: The Gilded Necropolis complete (2026-12-05, tools/beyond_batch16.py, beyond_batch17.py)
- Seven more Gilded Necropolis champions (the set now has 10, so all six Worlds Beyond sets are at 10), each with its own
  pack keyword and invented names only: Mereku the Jar-Keeper (Canopic: when I die, create a Canopic Jar, a 0-cost spell
  that grants +2|+1; she levels on jars opened), Ashenti the Sand Witch (Shroud: when summoned, the strongest enemy gets
  -2|-0 for good), Nebkhet the Architect (Monument: Round Start, grant your strongest other ally +1|+1; statues with big
  health), Saphiri the Sun-Priestess (Solar: Round Start, gain 1 spell mana; levels on spells cast), Hekau the Riddling
  Sphinx (Riddle: when summoned, Foresee 2; levels on Foresees), Ourin Keeper of the Hours (Sandglass: stacking, +1 each
  Round Start, spent on attack for 1 damage each to the strongest enemy) and Abaket the Cat-Priestess (Pounce: when I
  attack, deal 1 to the weakest enemy and get +1|+0 this round). No engine changes.
- Art: 78 public-domain pictures (Met, Cleveland, AIC): canopic jars and mummy masks, veiled-woman sculptures, Hubert
  Robert ruins, obelisk and sphinx photographs, solar-hymn statues, water clocks and hourglasses, Egyptian cat bronzes.
  No AI spend. Pictures of human remains were left out.
- Sims (Ashen Road L10, 60 runs): Mereku 28, Ashenti 19, Nebkhet 28, Saphiri 20, Hekau 18, Ourin 21, Abaket 30.
  Tests: tests/suites/worlds_beyond16.gd, worlds_beyond17.gd. Gotcha: the champion() level-5 card and the fourth
  extra_items card must be units (they get unit items).

## Themed AI art for Worlds Beyond and boss loot (2026-12-05, branch claude/project-thread-hge5id)
- Thomas raised the art budget to $50 and asked for every royalty-free/museum picture to be replaced with AI art that
  fits each set's theme while keeping the game's look. All 1,042 pictures are new: 602 Worlds Beyond cards (every
  champion form, follower, spell, landmark and token), 60 Worlds Beyond relics, 360 Worlds Beyond star power icons (were
  drawn placeholders), the 18 boss loot cards, Pit Hunter's Fang and Treasure Hunter's Hook.
- Styles: The Starfall alien science-fantasy (crashed sky-ship, bioluminescent teal/violet), The Moonward Isles feudal
  samurai/shinobi/spirits under moonlight, Hikari Academy anime (a modern magic academy, adult students), The Ashfall
  Frontier weird west under volcanic ash, The Gaslit Veil gothic horror (fog, sickly gaslight), The Gilded Necropolis an
  invented tomb kingdom (gold, lapis, torchlit halls). All share the dark painted lighting. Thomas approved a 12-picture
  test sheet first. Every look is hand-written per card from its name and text (tools/art/themed_looks/<set>.json,
  boss_loot.json; star emblems tools/art/themed_star_motifs.json) and kept original: no franchise lookalikes (seal-card
  magical girl, silver/red giant hero, famous robots, deerstalker detective, flat-head neck-bolt monster were steered
  away from in the wording).
- Tools: tools/art/openai_batch.py (parallel generation with a dollar --cap and a ledger of each picture's real cost),
  make_art_list.py reads the themed looks and builds star power emblem prompts (motif + effect cue + rim by star tier),
  tools/art/themed_cards_shot.gd screenshots the real Cards library per set. Every contact sheet was checked by eye;
  20 pictures were remade (wrong framing, people in relic icons, a figure that leaned towards a known anime hero, four
  prompts the image filter refused). Spend: $35.60 of the $50 cap (ledger
  /mnt/project-files/art/openai_run/themed_ledger.jsonl, spend_log.csv).
- Removed: tools/art/beyond_art.py/.json, boss_loot_art.py/.json, art/LICENSES_BEYOND.md, LICENSES_BOSS_LOOT.md and
  assets/credits/art_*.json (the Credits screen now says every picture was made for the game; it still lists found
  art if a future art_*.json appears). Pack description updated.
- Phones: thumbnails of imported pictures (no file to stamp) now carry the game version in their cache name, so a new
  build that replaces pictures makes new thumbnails instead of showing the old museum ones.
- Tests: tests/test_themed_art.py (a look for every card/relic/loot id, looks name only real content, star emblem
  prompts and icons, no museum tools/credits left, openai_batch dry run skips ledgered pictures),
  tests/suites/themed_art.gd (loot pictures, phone thumbnail stamp), worlds_beyond.gd art/credits tests rewritten.

## Boss loot, relic sets, signature relic slot and Journey stories (2026-12-05, branch claude/project-thread-1skip3)
- Boss loot: 18 legendary boss-only cards (2 per region, tools/boss_loot_batch1.py -> content/base/cards/boss_loot.json,
  card field `loot: true`). Every boss carries one under its deck (Combat side "bottom": appended after the shuffle, so it
  is there to steal rather than to play). After a boss win the reward chain offers 3 loot cards (the boss's own first);
  the one you take joins your deck and goes to the profile's Treasury (profile["treasury"]), from where it can show up in
  later runs' card offers (20% of offers). steal_card with `from: "loot"` takes a loot card out of the enemy deck
  (new rare power Treasure Hunter's Hook does that from round 3). Adventures can switch it off with `"boss_loot": false`.
- Relic sets: content kind `relic_sets` (src/content/relic_sets.gd, tools/relic_sets_batch1.py): 18 sets (10 trios,
  8 pairs) over the existing universal relics; owning 2 (and 3) pieces adds hidden bonus powers (`set_bonus: true`,
  weight 0). Shown on the relic tab, on relic tooltips and in the adventure sidebar.
- Signature relic slot: every champion now has 4 relic slots, 3 free ones plus a signature slot for its signature
  relic (unlocked at its level 9 as before; Progression.signature_*). Free slots refuse the signature relic; old saves
  move an equipped signature relic out of the free slots once (move_signatures_to_slot), freeing that slot. The relic
  tab shows the signature slot with an on/off switch. Kael was the only champion without a signature relic: added Pit
  Hunter's Fang.
- Journey stories: every champion (base 40, Expansion 1 27, Worlds Beyond 24, Astralab 3) has hand-written original
  story text for its Journey (tools/journey_stories*.py -> journeys/stories.json per pack; Journeys.template_for merges
  the story into the default legs). New champions need a story (tests check).
- Art: 20 CC0 public-domain pictures from the Art Institute of Chicago open-access API (tools/art/boss_loot_art.py +
  boss_loot_art.json; credits art/LICENSES_BOSS_LOOT.md and assets/credits/art_boss_loot.json). Zero OpenAI spend.
- Sims (Ashen Road L10, 40 runs, all 85 champions): no loot median 21, mean 20.8; loot under the deck median 20, mean
  20.5 (neutral); loot + signature slot median 24, mean 24.0 (the signature slot adds a fourth relic, a deliberate power
  boost). Highest with the signature slot: Kettu 40, Veyra 40, Chiyo 39. tools/simulate_adventure.gd takes `relics=a,b`,
  `signature` and `noloot`.
- Tests: tests/suites/boss_loot_relic_sets.gd (9 tests); full suite 23992 checks, 0 failures.
## Run extras: curses, duos, secret bosses and high scores (2026-12-05, branch claude/project-thread-nfy8je)
- Curses (run mutators): 17 optional curses (content/base/curses.json) picked on the champion choice screen before any adventure or mode. Enemy curses (extra mana gems, Nexus, stats, Hard AI, extra draws, Wisps, burn), and road curses (less Nexus, no revives/rerolls, dearer shops, weaker healers, fewer reward options). Each has heat (tuned by sims: no curse 39% bot wins on the Undercity at level 15; one heat-1 curse 31-36%, heat 2 about 24%, heat 3 15-21%, heat 5 7%). Heat adds 15% per point to the run's XP and currencies (max +200%) and 3 gold per battle won (economy.json "curses"). Best heat won is shown per adventure.
- Champion duos: "Travel as a duo" on normal adventures (and Twin Banners): pick a partner whose cards join the deck. Duo bonuses (content/base/duos.json): 16 named pairs with their own power, plus Kindred Banners (same region), Sword and Shield (aggro + control), Quick and Steady (tempo + combo), Like Minds (same playstyle) and Two Banners (anyone). The partner earns half the XP.
- Secret bosses and hidden paths: every base adventure now has a hidden trail and secret boss (13 new, 3 already there) plus a hidden cache; new secret conditions: wins, flawless wins, curse heat, travelling as a duo. Random maps get a hidden trail and secret boss too. Secret bosses beaten are counted per adventure.
- High scores: every mode run scores points (battles, elites, bosses, secret bosses, flawless wins, Nexus left, floors, heat bonus); each mode keeps a top-10 table on the device (Modes > High scores; the daily shows today's best).
- Studio: Curses and Duos tabs (forms, undo, duplicate, validation). Validators: tools/validate_content.py and src/content/validator.gd know both kinds and the new secret keys.
- Engine: src/adventure/run_extras.gd; AdventureRun (curse rules, duo bonus, run_mutators, new secret conditions, flawless/elite/boss counts), Progression.apply_run (heat bonus, partner XP, secret and heat records), Modes (score table), MapGenerator (hidden path). Content script: tools/run_extras_batch1.py. Sims: tools/simulate_adventure.gd takes curses=..., duo=... and secrets.
- No new art: curses, duos and secret stops reuse existing pictures and map icons. Tests: tests/suites/run_extras.gd.

## Weaker enemies: foe deck copies and the Enemy strength setting (2026-12-05, branch claude/project-thread-y61kqm)
- Thomas asked for enemy cards to be weaker, "like a power modifier". Two parts:
  - Settings > Gameplay > Enemy strength (settings "enemy_strength": much_weaker 70%, weaker 85% (default),
    printed 100%). It multiplies the enemy side's unit and champion stats and effect numbers on top of the Power Fantasy
    level (PowerFantasy.with_strength, Combat config "enemy_strength"); Nexus health and level-ups are untouched. It is
    frozen per battle like the Power Fantasy level (run.state.combat.enemy_strength, encounters in main.start_game).
    tools/simulate_adventure.gd takes enemy=weaker|0.85.
  - Foe deck copies: champion starting decks that enemies play and that average over the enemy deck line get an enemy
    copy (base:foe_starter_<name>, format "enemy", content/base/decks/enemy_decks.json), with strong cards swapped for
    weaker ones; enemy references point at the copy. tools/card_power_pass.py rebuilds the copies from their source
    decks on every run; card_curve.py also checks decks named under "enemy" keys. Play local and Simulation hide
    "enemy" decks unless "Show all decks" is on.
- Sims (88 champions, enemy=weaker plus foe decks; before = current main at Normal):
  Ashen Road L10 median 27 -> 42/60; Nightmare Ashen Road L30 all stars mean 6.1 -> 7.0/10 (14/20, the target);
  Nightmare Crown 5.4 -> 6.5/10.
- Tests: tests/suites/enemy_strength.gd.


## Battle juice: bolts, sparks, shatters, pops and big moments (2026-12-05, branch claude/project-thread-84sejp)
Thomas asked for the battle board to feel alive and thrilling, with whatever PoC and astralab.win have that we lacked. Studied astralab.win with Playwright (look only, nothing copied); everything is drawn in code (no pictures, no AI spend, no shaders).
- src/ui/battle_juice.gd: plan side is pure data (BattleJuice.extra adds steps to BattleFx.plan), play side is small self-drawing Controls freed when done.
- Attacks: a light streak behind each lunging attacker (gold for you, red for the enemy); sparks and a star flash where an attacker and its blocker meet (step "clash"). Dying units break into shards and embers (full effects).
- Spells: a comet bolt flies from the cast card to its target, coloured by what it does (fire for damage, green heal, gold buff, violet curse, ice Frostbite, yellow stun) and bursts on arrival.
- Pops: stat changes show a "+2|+1" chip with rising (or sinking) chevrons, and Health that comes with a buff no longer shows as healing; keywords gained pop over the unit with their icon and name; FROSTBITTEN, STUNNED and SILENCED pop with a ring.
- Big moments: DOUBLE KILL / TRIPLE KILL / RAMPAGE when several enemies fall in one move; COMBO xN beside your hand from your second card in a round; the finishing blow slows time (0.3x for 0.7 s), shakes the screen, flashes and shatters the loser's Nexus, and VICTORY/DEFEAT waits for it (BattleJuice.hold_banner); FLAWLESS when you win without your Nexus taking damage (Combat players[p]["nexus_lost"], counted in damage_nexus). In adventures that pays economy `flawless` gold (Normal 10, Fast 15; AdventureRun.finish_combat(..., flawless_gold); Studio > Rewards edits it).
- Low Nexus: at 5 or less (or a quarter of a bigger Nexus) the screen edges glow red and beat like a heart, faster as it nears zero (main._danger_edges, BattleJuice.danger). One draw of four gradient bands; reduced effects keep it still.
- Sound: hits, deaths, clashes and the finishing blow after the first one now sound when they land (BattleJuice.sound_times, more["sfx"]), not all at once.
- Nexus damage without its own strike (Overwhelm spill, Impact) now lands with the blows instead of before them.
- Settings: everything follows Battle effects (full/reduced/off), Reduce motion (= reduced: no bolts, shards, slow motion or punches), Screen shake and Bright flashes (no sparks or screen flash); the screen flash ignores the slow motion so it never lingers.
- Record: xvfb-run -a godot --path . --audio-driver Dummy -s tools/anim_frames.gd -- <dir> full juice (screenshot scenario "fx_juice", main.fx_demo_step 7-11).
- Tests: tests/suites/battle_juice.gd (6 tests). Fixed on the way: tweens that used an interval then set_parallel started at once; the new code chains instead.

## Studio walkthrough: three champions built with the studio alone (2026-12-05, branch claude/project-thread-9lw6o7)
Thomas asked for the studio to be tested by making three champions with nothing but the studio, and for every gap to be fixed.
- tools/studio_drive.gd plays the studio like a player: it presses buttons, types into boxes and picks from lists found by their
  visible labels (never the data model), takes screenshots, and plays battles with the AI choosing your moves. Steps are JSON
  (tools/studio_drive/*.json); a step marked `gap` reports a known gap, or "now works" once it can be done.
  `xvfb-run -a godot --path . --audio-driver Dummy -s tools/studio_drive.gd -- tools/studio_drive/tolliver.json,tools/studio_drive/ysmay.json,tools/studio_drive/quillon.json,tools/studio_drive/trials.json,tools/studio_drive/export.json <out dir>`
- The champions (original): Tolliver Brask (Iron Dominion, equipment: levels after equipping 3 times; Patchwork Buckler,
  Quartermaster's Pike, Supply Runner, item Oiled Straps), Ysmay Candlewright (Hollowfen, landmarks: two level-up paths,
  Lamplighter after 2 countdowns or Ashkeeper after 4 allies die; Vigil Lantern, Candle Shrine, Lantern Wisp, item Tallow Seal),
  Quillon Varr (Starweald, spells: counts omens, levels at 5, wins at Round End with 12; Read the Stars, Falling Omen (2 + omens
  damage), Star-Chart Acolyte with his own keyword Omen-Touched, item Gilded Quill). Each has a champion spell, six stars, a
  signature relic, level rewards and a starting deck, and each was playtested on the champion page and in its own Battles entry.
  Art is borrowed from the game's own pictures (zero AI spend). The walkthrough ends by exporting them as the pack
  "Studio Champions" and installing it on the Packs screen.
- Gaps found and fixed (tests in tests/suites/studio_gaps.gd): id pickers show names, your entries first (StudioScreen._option);
  unsaved items/powers/keywords are offered; new entries' ids follow their names while automatic (StudioModel.is_auto_id) and
  undo/redo keep the entry selected; renaming a champion renames and re-ids its parts (ChampionKit.rename_changes); a new
  champion opens on Overview; forms get a write-text button; card item rewards on any starting-deck card; the champion
  spell takes three targets and opens in the card editor; multi-line text boxes; compare shows its sign; readable spell targets;
  keyword chips by name; optional keyword settings start empty; NOT / any-of conditions are editable; a value builder (Count
  of / Counter x multiplier + bonus, Advanced JSON otherwise; StudioScreen.value_parts/value_join); pictures for any card
  (ChampionKit.set_card_picture, the gallery is shared); a Keywords tab (StudioModel.KINDS has "keywords"); Export as pack
  (StudioModel.export_as_pack renames custom: ids, carries pictures; PackManager.import_pack/export_pack carry `images`).

## Studio walkthrough, second pass: the four open gaps (2026-12-05, branch claude/project-thread-9lw6o7)
Thomas asked for every gap the walkthrough found to be built, so the four left open are done (tests in tests/suites/studio_gaps2.gd,
walkthrough steps updated: 595 steps, 0 failures, 0 gaps).
- Trigger changes fit the words (src/studio/rule_fit.gd, no UI): changing a trigger drops "that unit"/"that card" conditions the new
  trigger can't meet (inside NOT too), re-aims effects at "that unit" when the new trigger has none (me on a unit, else your
  strongest ally; nested effects and random choices included), and rewrites the card text (the whole generated sentence when the text
  holds it, else the old trigger's name). The studio shows a "Trigger changed" box listing each change and an "Aim at that unit" button
  for effects aimed at a group of allies when the new trigger names a unit. EVENT_UNIT/EVENT_CARD list which triggers name a unit or card.
- Pictures for relics, powers and card items, icons for keywords: entries take `"image": "images/<name>.png"` in their pack (validator,
  schema for items). CardDB registers them with ArtFolder.add_pack_picture as packs load, so ArtFolder.find / keyword_icon show them
  everywhere (drop-in art still wins). Studio: Game art / Keyword icons gallery (ChampionKit.picture_choices with kinds, PICTURE_POOLS)
  or a file; ChampionKit.set_entry_picture / save_entry_picture / clear_entry_picture (512 wide, keyword icons 128 png). The champion
  page's signature relic and star powers have the same row. Exported packs carry every kind's pictures.
- Find in long drop-downs: any drop-down with more than 20 choices gets a Find button (StudioScreen.open_search, search_matches: every
  word must match the name or id; Enter or a click picks). The driver has a `find` step.
- Rules text names your unsaved cards, items and keywords (Describe.extra_names, refreshed by the studio) instead of their ids.


## Guided tutorial adventure and the Codex (2026-12-05, branch claude/project-thread-edg35k)
- **Guided adventure** "The Proving Path" (tutorials.json `guided`; src/tutorial/tutorial.gd guided/guided_tip/guided_lesson/check_guided;
  main.start_guided_tutorial / skip_guided_tutorial). A five-stop run on its own inline map (played as a generated run, so it is not in
  the adventure list): Training Yard (mana, summoning, passing, the attack token, attacking), Mentor's Gift (powers), a fork between a
  shop and a healer, Shieldwall Drill (keywords, blocking, trades) and a boss, The Drillmaster (enemy effects, spells, Kael's level-up).
  You play Kael's starter deck whatever is unlocked. Battle stops are coached with lesson steps (the same tip panel as the lessons, plus
  Skip tutorial); a won battle completes any steps left. Map, reward, shop, healer, defeat and end screens show a GUIDE box at the top of
  the run panel (AdventureScreens._guide_box; tips keyed "<status>:<last stop>"). The run pays nothing (no XP, relics, quests, wins or
  adventure counts; main._apply_run_result) and only marks profile["tutorials"]["first_path"] when won. Replay it from Tutorial
  (featured panel above the lessons). A new profile gets a "New here?" Start/Skip offer on the main menu once (menus.wants_tutorial_offer,
  profile["tutorial_prompted"]).
- **Codex** (main menu CODEX; model src/content/codex.gd, screen src/ui/codex_screen.gd): tabs for cards, champions, keywords, relics,
  powers, bosses (every boss stop of every adventure, secret and mid-bosses marked) and regions. Search (every word must match name,
  rules, caption, region or keywords), pack chips, rarity chips and a region picker; the entry shows its picture, short rules, lore,
  "where to find it" and See also links (with Back). "Where" comes from one reverse index over champions, decks, cards, powers, relics,
  items, constellations, relic sets, adventure stops and the economy, so pack and studio content is covered with no extra data. Lore:
  a card's own flavor, a champion's description, else a stable line per card from content/base/codex/lore.json (regions, keywords,
  rarity pools for relics and powers, boss lines; all original text). New regions need a lore entry (a test checks every region).
- Main menu items are a little smaller (21 pt) so the extra CODEX row fits above the footer.
- Tests: tests/suites/guided_tutorial_codex.gd (data checks, the first-launch offer, a bot plays the whole guided run, Skip part-way,
  codex coverage of every entry incl. packs, where/lore rules, the screen's search/filters/links). Screens:
  `tools/screenshot.gd -- guided_offer|guided_map|guided_battle|guided_reward|codex|codex_boss|codex_keyword|codex_beyond`.
## Run recaps, run history, cosmetics, Take back and battle speed (2026-12-05, branch claude/project-thread-ecec2x)
Thomas approved the last three items of the coordinator's list: a recap after each run with a list of past runs, unlockable
cosmetics, and a safe undo plus a battle speed option.
- Run recap (src/progression/run_recap.gd, no UI, tested): main._on_battle_done sums up every adventure battle from the
  finished Combat into run.state["recap"]["battles"] (result, rounds, Nexus damage dealt and taken, biggest single hit,
  cards, spells, level-ups, enemies destroyed, plays per card by base id). Combat keeps players[p]["plays"] (_recap_play in
  _note_play) and players[p]["biggest_hit"] (damage_nexus). The results screen adds four tiles (damage dealt, biggest hit,
  cards played, enemies destroyed), "Best plays" (biggest hit, boss down, fastest win, onslaught, star card, level-ups,
  flawless, reaper; up to five) and "Powers picked" by rarity.
- Run history (src/progression/run_history.gd + src/ui/run_history_screen.gd, Battles > Runs): finished runs are added once in
  main._apply_run_result, abandoned runs (with at least one battle) in main.abandon_run. Saved per profile in
  "<profile>_runs.json", newest first, up to 60, with champion/result filters, totals and an open recap per run.
- Cosmetics (src/progression/cosmetics.gd + src/ui/cosmetics_screen.gd, Quests > Cosmetics): 8 card backs, 6 board themes and
  6 Nexus styles in assets/cosmetics/cosmetics.json, all drawn in code (no picture files, zero spend). Each is a default or
  unlocked by an existing achievement being done (claimed or not) or a Legend level. Worn items live in
  profile["cosmetics"]; CardWidget.back_style (every card back, sigils star/sun/moon/rune/leaf/wave/crown/eye, lattices
  diagonal/grid/rings/dots), main.board_look (back rows, lanes, centre line), HudWidgets.shape (planet/sun/crystal/ring on
  your Nexus). Hotseat keeps the classic table. Cosmetics.check validates the list against the quest ids (tested).
- Take back (src/ui/undo_guard.gd): adventures now offer a one-step Take back by default (setting "take_back"). Your move can
  be taken back only while only passes followed it and nothing hidden came out: the random stream, both decks and the enemy
  hand are unchanged (no draws, random picks or enemy plays). Mulligans never. It rebuilds from the seed like Undo, so it
  is deterministic; Redo plays it again. "Full undo in adventures" (the old undo_in_runs) still replaces it; free battles
  keep full undo.
- Battle speed (settings "battle_speed" 1x/2x/3x, the 1x button on the battle bar and Settings > Gameplay): multiplies
  BattleFx/BattleJuice tween speed (clamp raised to 8) and divides the pause between enemy moves. Battle effects and Reduce
  motion still decide what plays.
- Screenshot scenarios: cosmetics, cosmetics_battle, run_recap, run_history. Tests: tests/suites/run_stats_cosmetics_undo.gd.

## Release 0.34 playtest and fixes (2026-12-05, polish thread)
- tools/playtest.gd: a fixed playtest route through the real game in a SceneTree (real timers, paced enemy moves, battle animations), your side played by the Hard AI, a screenshot of each new screen: `xvfb-run -a godot --path . --audio-driver Dummy -s tools/playtest.gd -- [phone] [out=<dir>] [only=oldsave,tutorial,menus,codex,duo,beyond] [old=<folder of older saves>]`. Steps: the guided tutorial, every main screen, every Codex tab, a base adventure with two curses and a duo (reports boss loot), an adventure with a Worlds Beyond champion, and with old= an older version's saves (profile plus a run left mid-battle) resumed and played out. Ends with "playtest: N errors" (exit code).
- Fixed from it and the bug hunter: the battle top bar's title, chips and seed now sit in a clipped box (an enemy effect chip made the bar wider than a 1280 window, pushing the Pass column off screen); the Cadence "Next beat" chip only shows for decks with Cadence cards; main.missing_content builds derived card ids (cards with items) before calling them missing, so a saved run with a card item resumes after a restart; the studio drops a selection whose entry a reload took away (playtest of a bundled pack card, Menu, Studio).
- Android: phone pictures are now cards 256 px, relics/items 288, powers 224, quality 0.65 (main built a 108 MiB APK with the Worlds Beyond art; now 87 MiB).
- Tests: tests/suites/bug_sweep2.gd.

## Renamed to Realmsworn (2026-12-05, rename thread)
- Thomas asked to drop "Path of Champions" (Riot's mode name) from the game and the repository. He picked Realmsworn from three
  options checked against existing games. The name lives in src/game_info.gd (NAME, TAGLINE) and must match project.godot
  config/name + custom_user_dir_name and the export presets (tests/suites/game_name.gd).
- Player-visible: title screen and footer, window title, Windows Realmsworn.exe/.pck/.console.exe and realmsworn-<v>-windows.zip,
  Android app label and realmsworn-<v>-android.apk, HOW TO RUN.txt, README, ANDROID.md, MODDING_GUIDE, release workflow titles,
  bundled pack authors. Old release notes (docs/releases/0.31-0.34) keep their old title as history.
- Saves: user:// is now <data dir>/Realmsworn (Windows %APPDATA%\Realmsworn) via use_custom_user_dir. On start, main._ready copies
  the old <data dir>/Godot/app_userdata/Path of Champions - Offline Edition folder once (src/save/user_dir_migration.gd: skips if
  the new folder has profiles or the marker file, never overwrites, never deletes the old folder). Android keeps its app folder
  and package id com.pathofchampions.offline with the same debug key, so updates install over old builds with saves intact.
- Repository renamed by Thomas from coketom101/Path-Of-Champions to coketom101/Realmsworn (GitHub settings; cloud sessions get a 403 there); GitHub redirects old clone and web URLs. Releases: github.com/coketom101/Realmsworn/releases.

## Fewer "virus" warnings: release APK, Defender scan, provenance (2026-12-05, branch claude/project-thread-0td6lh)
- tools/android/build_apk.sh now exports a release APK (not debuggable; same certificate SHA-256 08:0F:27:...:28:CF
  as every earlier build, checked against 0.31, so it installs over old versions). APK_MODE=debug keeps the old
  build. Target SDK 36 already.
- tools/windows/defender_scan.ps1: Microsoft Defender scan with fresh signatures. Build Windows scans the game
  folder; release.yml scans the zip and APK on a Windows runner and stops publishing on a detection
  (allow_flagged=yes overrides), then adds SHA256SUMS.txt and a GitHub build-provenance attestation.
- docs/SECURITY_WARNINGS.md: what each warning means, how to report false positives, and the paid/account options
  (Microsoft Store free, Certum OSS certificate, Azure not open to UK individuals, Google developer verification).
- Checked locally: exported exe carries FileVersion 0.34.0.0, product/company names and the icon; neither exe is
  signed.
- Microsoft Store (Thomas's choice, 2026-12-05): tools/windows/msix/ (make_msix_layout.py, AppxManifest template,
  store_identity.json, build_msix.ps1) makes the Store upload and a test-signed copy; Build Windows and release.yml
  install the test copy on a Windows runner and run the smoke test through its app execution alias. Steps for
  Thomas in docs/MICROSOFT_STORE.md; store_identity.json waits for his Partner Center values.
- Store identity filled in (2026-12-05): tools/windows/msix/store_identity.json holds Thomas's Partner Center values
  (LastBitOfColaProductions.Realmsworn, Store ID 9NDJ8Z3NR4TS), so Build Windows and release.yml now also make the
  unsigned -store.msix for upload.

## Realmsworn logo (2026-12-05, branch claude/project-thread-gng3fd)
- Thomas picked direction B of three ("Realm Card"): a tilted gold-framed card over a second card, an R monogram
  under an arc of nine linked stars (the nine realms as a constellation), and the wordmark REALMSWORN in Cinzel
  Black with a large R and N. All drawn in SVG by tools/art/logo/make_logo.py (rendered with Playwright's
  Chromium via tools/art/logo/render.js); the only outside piece is the Cinzel font (OFL, already in assets/fonts).
  No AI art. Editable sources: tools/art/logo/source/*.svg.
- Game: assets/icon.png (window), assets/icon.ico (exe; 16-48 px use a simpler drawing), assets/logo/wordmark.png
  (main-menu title, MenuScreens._title_logo, text title if the picture is missing), assets/logo/android/*
  (launcher_icons main 192 + adaptive foreground/background/monochrome 432 in the Android preset),
  assets/logo/emblem_512.png + emblem_small_128.png (MSIX tiles, make_msix_layout.write_logos).
- Store artwork: `python tools/art/logo/make_logo.py --store <dir>` (box art, posters, 300x300 logo, emblem,
  wordmarks); delivered to the project files at store/logo/. Tests: tests/suites/logo.gd.

## Thomas's 0.34 playtest fixes (2026-12-05, branch claude/project-thread-mg2hjp)
- **Back to the map after a win**: a won adventure battle now carries on by itself to the rewards (and from there the map) once the victory has shown: the last animations (at most 3 s) plus `main.WIN_PAUSE` (2 s, shorter at 2x/3x battle speed). CONTINUE on the ring still goes on at once; `_on_battle_done` ignores a second call. Settings > Gameplay "Go on after a win" (`auto_continue`, default on) switches it off. Losses still wait for the player.
- **Auto pass on by default**: `auto_pass` is in SettingsModel.DEFAULTS (true) and main.auto_pass_on reads it through SettingsModel.value. Older saves had it off unless switched on and can't tell a deliberate off apart, so SettingsModel.migrate turns it on once (marker `auto_pass_default_on`); switching it off later sticks.
- **Dragging units into the lane**: dragging already worked (PR 45); tools/drag_check.gd now proves it with real mouse and finger events, including press-and-hold before moving (`xvfb-run -a godot --path . --audio-driver Dummy -s tools/drag_check.gd -- touch 1778x800 out.png hold`). To make it easier on a phone: a drop counts as "into the lanes" once the finger is above the top 35% of your back row (`DROP_SLACK`; the finger covers the card), the lane lights up while you drag and says what a drop does (attack, block, keep home), and the prompts say "drag units up". Attack with all and Select all stay as extras.
- **Finished run**: the results screen has a "< MAIN MENU" Back in its title bar (the Android back gesture finds it) and a "Choose another adventure" button beside "Back to main menu" (main.end_run_to_adventures).
- Tests: tests/suites/playtest_034_fixes.gd.

## Faster long lists and card pictures (2026-12-05, branch claude/project-thread-kft758)
- Thomas: "major lag when looking at all champions" (130 champions since Worlds Beyond). Measured with the new
  tools/list_perf.gd (headless CPU times per screen; `-- screens` sweeps every menu, studio and Codex tab).
- src/ui/lazy_list.gd: LazyList.slot(parent, size, build) puts a cheap placeholder in a list and builds the entry
  only when it scrolls within a screen of view; entries four screens away are freed again (they keep their height).
  The first 24 of a list build at once. Outside the scene tree (the test runner) there are no slots: slot() calls
  build with the list itself and returns null, so tests see the same nodes as before. (The runner does all its work
  in _initialize, where nothing queued for deletion is ever freed; it already holds about 9 GB on main by the end,
  and a slot node per list row pushed it past 16 GB and got it killed.)
  LazyList.build_all(root) builds everything (tools/studio_drive.gd does, to find entries by label).
  Used by: Champions roster, adventure champion choice, Cards library (on screen it now lists every card, not the
  first 400; off screen it still builds the first MAX_SHOWN = 400), studio entry lists, Play local deck tiles,
  achievements.
- Champions page: picking a champion keeps the roster where it was scrolled to.
- Card pictures (CardWidget.card_texture): a third size, "thumb" (224 px) for cards up to 112 px wide; on screen,
  thumbnails and small copies decode on worker threads (WorkerThreadPool) and the card redraws when its picture
  arrives; shrunk copies are saved in user://art_thumbs (JPEG, WebP when see-through) so later visits read a small
  file. Full-size previews decode on a thread too when on screen, so a hover preview can show a dark wash for a
  frame or two. Imported pictures (Android) are read back on the main thread once, then use their saved copy. A card keeps
  the texture it shows, which fixed a reload loop on Battles > Play local (over 8,000 decodes, frames of ~1.8 s,
  because more deck pictures were on the page than the cache held). StyleBoxes in card drawing are shared.
- Before/after (desktop CPU, headless; a phone is several times slower): Champions open 150 -> 55-75 ms, picking a
  champion 190 -> 40-60 ms, a search keystroke 175 -> 25-45 ms, frames while pictures load 70 -> 9 ms; Cards library
  open 755 -> 180 ms; studio Cards 738 -> 150 ms; Play local frames 1,850 -> 19 ms.
- Tests: tests/suites/list_speed.gd (build/free plan, lists outside the tree, growing slots, roster, thumbnails,
  saved copies, worker decode, a card keeping its picture); tests/suites/art_cache.gd updated for the new tier.
- How it was checked: the times above are headless runs on the cloud machine's CPU (no drawing), not a phone.
  tools/scroll_check.gd at 2400x1080 touch: 0 problems (its "local" step used to crash when another Battles tab was
  open, so Play local was skipped; main.screenshot_setup now sets the tab first). Finger drags (real touch events)
  on the roster build the champions they scroll to; the other lists share that code but were not dragged the same
  way. tools/studio_drive.gd: 596 steps, 0 failures. Not checked: a real phone or an Android build; the imported
  picture path there is covered by tests/suites/phone_art.gd only and was not timed.
- tools/game_perf.gd times start-up, a bot battle through the real UI and the adventure map. First numbers (same
  headless measure): start-up 1.4-1.7 s (content load about 360 ms, the rest mostly script loading), a battle move
  with its redraw 14-17 ms median and up to 190 ms, map screens 30-90 ms to open. Not acted on in this change.

## Full-art cards in the battle lanes (2026-12-05, thread "Show full art on attacking units")
Thomas asked (with a Legends of Runeterra screenshot as a layout reference) for units that attack or block to show
their full art with every detail and keyword icon, while the units waiting on the board stay small. Our own frame
and icons; nothing copied.
- Back rows: units are small cards now (main.BOARD_CARD 112x116, was a 148x126 landscape tile): picture, name, Power
  and Health on the edge facing the centre line, three keyword icons then +n. The back-row band is 128 high (was 148)
  and each lane band 160 (was 140), so the table is the same height as before.
- Battle lanes: a unit that steps in becomes a wide full-art card (main.LANE_CARD 240x148; main._tile_info(..., lane)
  sets info.full_art, CardWidget.wide). The picture fills most of it, with the name over a light veil, big stats on
  the centre-line edge and a strip with every keyword, status (new drawn icons for Frostbitten, Stunned, Silenced),
  item and buff on the far edge; icons shrink down to ICON_SIZE_MIN before any is hidden. Its own trim: corner
  brackets and side studs (gold flourishes for champions). Champions show a gold pip per level gained under their
  crest (main.champion_level walks the level_up / level_paths chains, so final forms are 3).
- Many fighters: lane_card_size keeps the height and narrows the cards (six pairs still fit at 1280 and on phones);
  long names shrink a little before they are cut.
- Setting "Rules text on fighting units" (Settings > Gameplay, lane_text, off by default) lays two lines of rules
  text over the lane card's picture; hover / long press still shows the whole card.
- Picture cut: card art is portrait, so CardWidget.art_focus picks the landscape band with the most to see (row
  scores on a 32 px copy: detail, colour away from the picture's edges, centre-weighted, pulled towards the top where
  heads are). Worked out once per picture from the copy made while decoding (also on the worker threads from PR 99),
  so it works for new themed art and for players' own pictures with no data files. Lane cards use the "small" picture
  copy (art_width), so stepping into the lane never decodes a full-size picture.
- Battle effects: death ghosts and level-up flips are drawn as the tile the unit was (small or wide, judged by shape
  so a hover scale does not matter); keyword looks scale with the tile's shorter side; the fight preview marks
  (skull, damage, buffs) sit side by side over the top of a wide card. Checked with tools/anim_frames.gd (fight,
  level_up) at full effects.
- Tests: tests/suites/full_art_lane.gd (small vs wide cards, sizes for 1-6 pairs, all icons fit, statuses as icons,
  champion levels, ghosts, the picture cut on synthetic and real art, long names, the setting); keyword_fx.gd's
  landscape check now looks at the lane card.
- Look at it: xvfb-run -a godot --path . --audio-driver Dummy -s tools/lane_shot.gd -- out.png [W H] [touch]
  [mix|six|block] [text]. Screenshots for Thomas: /mnt/project-files/screenshots/full-art-lanes/.

## Start-up and battle speed sweep (2026-12-05, branch claude/project-thread-kft758, second PR)
- Thomas: "Can you do sweep optimisation throughout the game". Profiled with tools/game_perf.gd and
  tools/list_perf.gd (headless desktop CPU), then fixed the biggest costs found:
- Battle redraws (main._refresh rebuilds the whole table on every move): the old screen used to be kept for the
  animations by moving every one of its nodes to another parent, which made each node leave and re-enter the tree
  (about a third of each redraw). main._swap_screen_root now hands the old screen_root itself over as the stale
  layer (z 30, mouse_behavior_recursive disabled) and puts a fresh MarginContainer with the same margins in its place.
- Symbols font: texts holding a character the fonts lack (the ◆ between a card's keywords, ★, ⚔ on "Attack with
  all") made Godot search the device's system fonts every time the text was measured, about 1 ms each (the attack
  lane hint alone cost 10-20 ms per redraw). assets/fonts/DejaVuSans.ttf (DejaVu/Bitstream Vera licence,
  assets/fonts/DejaVu-LICENSE.txt, named on the Credits screen) is the fallback of the display font and of the
  engine's text font (UITheme.symbols, UITheme._with_symbols in UITheme.build). Symbols also look the same on
  every device now.
- Cards redrew 30 times a second while still: Godot switches processing on when a node with _process enters the
  tree, so card backs, hand cards and still tiles all redrew. CardWidget._ready now sets processing from the
  card's keyword looks (only moving looks animate). Card draws in a test battle: 4,400 -> 1,100.
- Start-up ("Start-up"): main.gd and menu_screens.gd load the studio, sandbox, packs, Cards, Codex, settings,
  tournament, simulation, history, cosmetics and cache screens and the smoke test with load() when first opened
  instead of preload (constants STUDIO_SCREEN etc.; main._smoke_test_wanted checks the switch without loading the
  smoke test). main.base_db (base content only, for the studio) is built on first use instead of reading the base
  pack twice on every content reload.
- Quests and the menu's quest count: Goals.batch(f) counts stats shared by many achievements once (every
  champion's stars, the best level), Goals.achievements(group) keeps its sorted list until the quest list is
  rebuilt, can_claim checks visibility before progress, and Progression.constellations_for uses an index by
  champion (it walked every constellation for each champion). The Quests sort computes each key once.
- Cards library: CardLibrary.all_ids makes each sort key once and keeps the order; the Cards screen keeps its
  library while the content stays the same (a search keystroke no longer re-sorts every card).
- Codex: tab counts no longer build every tab (Codex.count), keyword cards come from one index, and the reverse
  index checks repeats with a key set instead of comparing with every earlier source.
- Battle lab: the three add-a-card/power lists per side (over a thousand entries each) fill when first opened
  (popup about_to_popup; meta "fill" for tools; tools/monkey.gd calls it).
- Before -> after (desktop CPU, headless): start-up scripts + content about 1.9 -> 1.4 s; one battle move with
  its redraw median 15 -> 11-12 ms, frames over 33 ms in a bot battle 17-25 -> 6-10 of ~700; main menu 70-80 ->
  30 ms; Battle lab 230 -> 100 ms; Quests 230 -> 100 ms; Cards library 240 -> 175 ms; first Codex visit
  850 -> 380 ms. Still not timed on a phone.
- Tests: tests/suites/game_speed.gd (each shortcut against the slow way: Codex counts and indexes, card order,
  constellation index, claimable quests, symbols font, still cards, lazy screens, the screen swap, base content on
  demand, Battle lab lists).

## Release 0.35, the first as Realmsworn (2026-12-05, polish thread)
- Version 0.35 (main.VERSION + project.godot), notes in docs/releases/0.35.md: everything since 0.34 (PRs 90-102: rename
  and logo, install-warning work and the Store package, Thomas's playtest fixes, faster lists, the privacy policy,
  full-art lane cards, themed AI art, the speed sweep).
- Release checks on the finished main: 27,015 checks, 0 failures (the count fell from 28,388 because the themed art PR
  replaced the per-picture museum credit checks); validator and pytest pass; tools/playtest.gd at PC and phone (with a
  0.33 save) 0 errors; tools/studio_drive.gd 596 steps, 0 failures; tools/monkey.gd 2,000 steps on PC and phone, 0 errors.
- Android: the themed art made a 98 MB APK (AI pictures hold more detail than the museum ones, and 360 star power
  icons are new), so tools/android/stage_project.py MOBILE_WIDTH is now cards 240 (the width of a full-art lane card),
  relics 256, powers 176: 92.8 MB (88.5 MiB).

## Region music (2026-12-05, thread "Find royalty-free music for each region")
- Thomas asked for royalty-free music fitting each region. 25 new CC0 tracks from OpenGameArt (licence checked on each page): a map track for every base region and every Worlds Beyond set, and a battle track for 12 of them; five older tracks now name their region too (Hollowfen, Saltspire, Iron Dominion, The Gilded Necropolis). Credits in assets/music/CREDITS.md and the in-game Credits screen.
- Built by tools/music/region_music.py (download, -16 LUFS, Ogg Vorbis q0 stereo) into assets/music/regions and content/base/music/regions.json.
- Engine: track field `region_slots` (map/battle, default map; validator + validate_content.py). MusicLibrary.track_for plays a region's battle track on every other normal battle there (bosses keep the boss pools); outside adventures main.music_request passes the enemy champion's region (main._battle_region), so Play local, tournaments and sims against Worlds Beyond champions get their set's music.
- APK size: tools/android/stage_project.py re-encodes all music to mono 32 kbps Vorbis for phones (53 tracks: 39.8 MB -> 20.5 MB, against 22 MB of phone music in 0.35), so the APK gets a little smaller despite the new tracks. The Android workflows install ffmpeg; without it the stage stops (PHONE_MUSIC=keep skips).
- Tests: tests/suites/region_music.gd, tests/test_content.py (every region has map music; repo music limit now 45 MB), tests/test_android.py (phone music is mono and smaller).
- Listening page for Thomas: https://claude.ai/artifact/Fa7CCcW5n6KoQktv6Kpbxi (Keep/Swap per track). Picks were made from titles, tags and descriptions, not by ear.

## Full screen on PC, a map you can drag, and the shop's Leave button (2026-12-05, polish thread)
- Thomas: "can we make the pc version full screen as well". The window mode default is now "borderless" (full screen;
  SettingsModel.DEFAULTS). main.window_mode(settings) only uses that default for the real game (main.owns_window: the
  game's scene is the tree's current scene), so tools and tests that host the game keep their own window; Godot's
  --windowed / --resolution switches also keep a window. F11 and Alt+Enter switch between full screen and a window
  (main._input, toggle_fullscreen; saved like the Settings choice). Old saves: SettingsModel.migrate moves a save that
  says "window" without a chosen window size to the new default once (marker fullscreen_default_on); a save with a
  chosen window size keeps its window, and full screen choices are untouched.
- Screen shapes: the project's stretch kept 1280x800 with black bars. SettingsModel.desktop_fit / desktop_layout now
  decide the layout for the window's shape and main.fit_window_shape applies it when the window changes size or mode:
  16:10 and wider screens are filled edge to edge by a wider layout (1422x800 on 16:9, about 1900x800 on 21:9, like
  phones), wider than 1920 layout pixels keeps bars at the sides, and 4:3 / 5:4 keep 1280x800 with bars above and
  below (the battle table has a fixed height). A battle is laid out again when the layout width changes.
- Thomas: "can we navigate around the map using your mouse or finger" and "we are not locked to the position we
  currently are on the map". src/ui/map_pan.gd (MapPan) replaces the map's ScrollContainer: drag with the left, middle
  or right mouse button or a finger to move the map (a press that moves under 10 px still taps the stop; a drag cancels
  the press), mouse wheel, two-finger pinch or trackpad gestures zoom (0.5x to 1.6x, kept in main.map_zoom). The map
  opens centred on "you are here" (the middle of your stop and the stops open next), starts where the last map was and
  glides over after each stop (main.map_last; no glide with reduced motion), and a BACK TO ME button appears in the
  corner once you have moved the map away.
- Thomas: "the leave button disappears" in the shop. Two causes, both layout: every different card in the deck adds a
  removal chip, so buying cards grew that list until it pushed Leave shop off the bottom (about 30 different cards on a
  phone, 40 on PC); and six wares with a two-version upgrade among them were wider than the column at 1280, which
  pushed the run panel and the Leave button off the right edge. The wares (now a wrapping flow) and the removal list
  share one scroll list (ShopScroll) and Leave shop is pinned under it.
- Tools: tools/window_check.gd (the real game as current scene: layout at 16:9, 21:9, 16:10 and 4:3 with screenshots,
  F11, then real mouse or touch input on the map: drag does not enter a stop, wheel zooms, a short press enters) and
  tools/shop_check.gd (Leave shop stays on screen while 40 different cards are added; PC and phone sizes).
- Tests: tests/suites/fullscreen_map_pan.gd (defaults and migration, screen shapes, keys, pan/zoom/drag/pinch rules,
  follow and Back to me, the shop's structure); settings.gd and astral_screens.gd updated.

## Champion in hand from level 15 (polish thread, 2026-12-05)
- Thomas asked to check "the power that starts you off with a champion in hand" on the levels. Found: no level gave
  it. It only existed as a star power (drawn at Game Start), for 59 of the 130 champions: 39 base champions at 5
  stars and one at 3, the three Astralab champions, 16 Expansion 1 champions at 5 stars and one at 3. All 60 Worlds
  Beyond champions and ten Expansion 1 champions (Gilda, Peregrine, Agathe, Dorrit, Wenna, Corisande, Tessaly, Sabine,
  Kesh, Almer) never got it.
- Now a level reward: the default level track (base:default_levels, used by every bundled champion and by studio
  champions) gives the power Champion's Call (base:power_champions_call, content/base/powers/level_powers.json) at
  level 15 (Thomas chose level 15 over level 5 on a decision card, so the power jump comes later). At the start of round 1 it draws a champion from your deck unless one is already in your hand, so it adds
  nothing on top of a star power that already drew one (no second copy at 5 stars) and never draws again later.
- Engine: draw takes "unless_in_hand" (with "champion": true the draw is skipped while a champion is in hand).
- Tests: tests/suites/champion_in_hand.gd (draws the champion, no second copy, once per battle, every bundled
  champion gets it at level 15 and it works with its own starting deck, the level screen names it).
- Balance (tools/simulate_adventure.gd, level 10, 0 stars, enemy=weaker, 12 runs per champion, with the reward against
  without): Frostmere Crossing 73% -> 72% (39 champions), Crown of Ash 64% -> 71% (130), The Blood Pits 47% -> 50%
  (130). A few points, no enemy tuning. One icon was generated for the power (4 cents, in the spend log).

## Shop wares fit one page (polish thread, 2026-12-05)
- Thomas sent a 0.35 phone screenshot: a shop with eight wares (four cards, two powers, an item, a two-version
  upgrade) ran off the right edge of the screen and took Leave shop with it. PR 105 had made the wares wrap; he asked
  for everything on one page.
- AdventureScreens._fit_wares builds the shelf as one row and measures the row's own minimum size: full size if it
  fits, else the largest size between 1 and WARE_SCALE_MIN (0.55) that fits ware_room() (width of the shelf, and the
  page height left after the title bar, one row of removal chips and Leave shop). Cards, version cards, item icons,
  gaps and price chips (coin and number only when small) all follow the size. If the wares would be smaller than
  0.85 the run panel is put away and the shelf takes its width (not in the guided adventure, whose coach lives
  there). A shelf too full even at the smallest size wraps.
- Removal chips now pop up the card itself on hover or long press (they used to write to the run panel's Details).
- Measured sizes: Thomas's shop at his screen (1433x800 layout) 0.87; nine wares 0.76 there and 0.66 at 1280x800; the
  usual six wares 1.0 at 1280 and on a 20:9 phone.
- Godot notes: a wrapping Label reports one word per line until it has a width, and Label.set_autowrap_mode does not
  refresh the cached minimum size, so _settle_labels gives labels their column width and calls
  update_minimum_size() before the row is measured.
- tools/shop_check.gd takes wares=C,P,I,U and checks that every ware is on the page without scrolling; tests in
  tests/suites/fullscreen_map_pan.gd (test_shop_wares_fit_one_page).


## Unique star powers for every champion (2026-12-05, thread "Make every champion's star powers unique")
Thomas, playing Takumi: his 6-star only made another Training Frame, which his 1-/3-star and his own levelled card already make, so his hand filled with copies. He asked for every champion's stars to feel unique and powerful.
- `tools/star_audit.py` (in CI through tests/test_star_audit.py) checks every champion in every pack: no two stars create the same card (a 3-star replacing the 1-star is fine), no star makes a card every round that the champion's own forms already make, no 4-/6-star that only adds a head-start counter, and no 6-star that is one small effect. `--warnings` also lists repeated summons/effects. 0 errors now (was 120+).
- `tools/star_uniqueness_pass.py` rewrites about 180 star powers by id (and their constellation node names): all six Worlds Beyond sets, Expansion 1's pipeline-3 champions and the base/Expansion 1 repeats (Anselm, Hollis, Liesl, Orla, Tamsin, Juniper, Severine, Wynn, Skarn, Dagny, Specimen V), plus Malachar's 4-star (mirrored in tools/balance_astralab.py). Every 2-star now includes "Game Start: Gain 1 mana gem" (Worlds Beyond and Expansion 1 lacked it). 4-stars bend the champion's mechanic, 6-stars are capstones (Takumi's Full Squadron, Nebkhet's City of Stone, Hekau's Turned to Stone, Teremun's Debts Come Due, Rin's Endgame...).
- Engine: Combat broadcasts ally_kills with the killed card; new counts `attackers` (your units in the current attack) and `enemy_hand` (size only).
- Tests: tests/suites/star_uniqueness.gd (15 tests), six_star.gd follows the new Orla/Hollis/Skarn/Anselm stars.
- Sims (Nightmare Ashen Road, level 30, all stars, enemy weaker, 10 runs each, before -> after): base 384 -> 384 of 400 (unchanged), Expansion 1 172 -> 211 of 270, Worlds Beyond 138 -> 353 of 600 (median 1 -> 6.5 of 10), Astralab 17 -> 18 of 30. Abaket re-checked at 30 runs: 9 -> 19.

## Enemy blocks and picking a Challenger's target (2026-12-05, thread "Fix enemy blocking and Challenger")
Thomas (0.35 playtest): "the enemy does not block" and "no way to pick who my Challenger challenges".
- Why the enemy seemed never to block: the Easy AI (the default) skipped every block on a third of its decisions
  (its deterministic slip returned no blocks), and with Auto pass on the fight resolved in the same moment the
  enemy declared its blocks, so a block never stood on screen. Measured over every base champion's adventure with
  the player attacking with everything (Story, enemies weaker): Easy blocked in 52% of the attacks it could block,
  57% of those where a blocker survives; now 68% and 94%. Normal is unchanged. Player win rates did not move
  (80/80 Story, 61 vs 62 of 80 at Normal power), so the game is as beatable as before.
- AIPlayer: an Easy slip on defence now takes the "safe" block plan (only blocks its blocker survives) instead of
  none. main.gd: when the enemy has blocked and Auto pass would resolve the fight at once, the blockers stand in the
  lanes for BLOCK_PAUSE (0.9 s / battle speed) first (block_pause_due, _after_block_pause; not with effects off,
  Skip or outside the scene tree).
- Challenger: a unit that can pull an enemy in (Challenger, or any unit against a Vulnerable enemy; never a Titanic
  one: main.can_pull / challenge_targets) stays picked after you drop or tap it into the attack, with a prompt, the
  targeting arrow and the pullable enemies marked; tap an enemy to challenge it (tap it again to let it go). Tapping
  an attacker that is not picked picks it again instead of removing it (a second tap removes it). While you drag
  it, the enemies it can challenge glow red and the lane says "or on a glowing enemy to challenge it"; dropping on
  an enemy still challenges it. The open place across from it says "Tap here to challenge an enemy" and picks it.
- Tests: tests/suites/enemy_blocks_challenge.gd; tools/drag_check.gd now also drags a Challenger and taps/drops onto
  enemies with real mouse and touch events (0 failures, mouse and touch, 1280x800 and 1778x800).
## The Astralab court: 15 champions for the Torment, Eternal Light and Revelation packs (2026-12-05)
- Thomas asked for five new champions per Astralab pack at the same power level, each with a unique playstyle on the
  pack's theme and no clones. tools/astralab_court.py writes `content/packs/astra_*/<kind>/court.json`: Sorrowyn,
  Casimir, Ysgarde, Grizelda, Brask (Torment); Celestine, Aldwin, Mirabel, Seraphine, Halvard (Eternal Light); Ilyth,
  Azrakel, Vaeth, Thessilune, Morvath (Revelation). Design notes: docs/designs/astralab_court.md.
- Engine words (EFFECT_ENGINE.md "The Astralab court"): enemy discards, borrowing units until Round End, follower
  targets, nexus_damaged / nexus_overheals events, Hex cards planted in the enemy deck, execute, Barrier-break triggers,
  swap_stats, without_keyword / count_as, hand_growth keywords. Tests: tests/suites/court_engine.gd.
- Star powers follow Thomas's 16:42 feedback: six different stars per champion, 3-star replaces the 1-star, 6-star is a
  capstone; tools/star_audit.py finds no errors.
- Themed art for all 15 (182 pictures, $7.01, ledger /mnt/project-files/art/openai_run/court_ledger.jsonl).
- tools/export_astralab.py builds updated .astrapack files for astralab.win (Torment v5, Eternal Light v3,
  Revelation v4) with a ready-made deck per champion; copies in /mnt/project-files/astralab/.
- Sims (Nightmare Ashen Road, level 30, all stars + signature relic, 30 runs, after PR 106's level-15 Champion's Call):
  Sorrowyn 30, Casimir 30, Grizelda 30, Ysgarde 26, Brask 21 (lifted from 10: sturdier forms, level-ups 2/7, 6-star
  executes at 3); Celestine 29, Seraphine 29, Aldwin 28, Halvard 17, Mirabel 17; Thessilune 28, Vaeth 23, Ilyth 19,
  Azrakel 16, Morvath 16 (both lifted: +1 Health per form, easier level-ups). Pack originals: Malachar 18, Aurelian 18.
- astralab.win Simulation (Normal bots, 20 games each vs the core deck Executioners): every deck plays full games with
  no errors; 14 of 15 win 8-20 games. Ilyth won 1: Astralab's bot never casts Hatch or the Star-Seed spell.

## Release 0.37 (polish thread, 2026-12-05)
- Thomas asked for the finished work to be merged and published soon: the Astralab court (PR 109), unique star powers
  (PR 108) and enemy blocking + Challenger targets (PR 107) on top of 0.36. Version 0.37, notes in
  docs/releases/0.37.md.
- Checks on the combined main: 28,105 checks, 0 failures; playtest route at PC and phone sizes, studio walkthrough
  (596 steps) and the bug hunter (2,000 steps each on PC and phone) with 0 errors.
- The APK is about 95 MB (CI artifact 93.1 MB before the release build): 182 new pictures added about 3 MB. The
  next art batch needs a cut first (smaller phone pictures are at their limit: split art out or drop a tier).

## Champion page and relic picker usability pass (2026-12-05)
- Thomas (playing on Android): champion pages didn't explain keywords or the gameplan, too much was text, and relics
  couldn't be read before picking one from the drop-down list.
- New default Champions tab "Gameplan" (src/content/champion_guide.gd, built from data so every champion, pack and
  studio champion gets one): how it wins (playstyle), themes, how each form levels up, skill level, signature relic;
  the keywords its forms and starting deck use, each with its icon, rules text and how many starting cards use it
  (champion keywords first); every champion form as a card; the starting deck at a glance (units, spells, avg cost).
- Icons drawn in code (src/ui/stat_icon.gd, no picture files): the hero area's "Adventure bonuses" sentence and the
  fragment count are icon chips with hover/long-press explanations; level rewards show the relic, item or card
  picture they give (else a symbol); relic sets show a gem icon with each bonus on its own line.
- Relic slots: the drop-downs are gone. Each slot shows the relic's picture, name and full text with Change/Remove;
  "Choose relic" opens a picker of picture tiles under the slots (rarity frames, legendary first). Tapping (or
  hovering on PC) a tile shows its full effect, rarity, set bonus and an "Equip in slot N" button; nothing equips by
  just looking. The page keeps its scroll place and scrolls to the picker. The inventory lists relics with pictures.
- The adventure champion choice's hover/long-press now adds playstyle, level-up steps and keywords
  (menus.champion_summary).
- Screenshot scenarios: champion_gameplan, relic_picker, level_rewards (tools/size_shot.gd ... 2400 1080 touch).
  Tests: tests/suites/champion_clarity.gd. Marks tab untouched (the Marks thread owns it).

## A Champion Mark of its own for every champion (2026-12-05, thread "Give every champion a unique Mark")
Thomas: "make each mark unique to all champions to give different play styles". Until now every champion chose from the same 12 shared marks.
- `tools/champion_marks.py` gives all 145 champions (base, Astralab, Worlds Beyond, Expansion 1) a Mark of their own that leans into their game plan (Veyra rewards allies that survive damage, Idris mills two cards every Round End, Linnet leaves Cursed Dolls on the enemy side, Almer's Wheel freezes the enemy board when it turns to Winter...). It writes `<pack>/marks/champion_marks.json` and `<pack>/powers/champion_marks.json` (powers with archetype/kind "mark", never offered in adventures). `--check` (tests/test_champion_marks.py, CI) fails when a champion has no mark or more than one, or two marks share a name, rules text, flavour or abilities, or the JSON is out of date.
- Rules (src/progression/marks.gd): a champion mark (`"champion": id`) binds only to its own champion, costs 200 stardust + 50 gemstones (was 300 + 80 for a shared one) and opens at 3 stars. The old shared marks are no longer sold; saves that bought one keep it and can still bind it (listed under the champion's own mark). Packs can now ship marks (CardDB.USER_KINDS, validator `_mark`).
- Marks tab (menu_screens._marks_tab): the champion's own mark first, with a round seal cut from the champion's painting (src/ui/mark_medallion.gd), its rules text, flavour line and state. Screenshot: `xvfb-run -a godot --path . --audio-driver Dummy -s tools/systems_shots.gd -- marks out.png`.
- Balance: `tools/mark_sim.gd` plays each champion's starting deck against the 43 battles of five base adventures with and without its mark (same seeds) and counts how often each ability fired. 40 battles each way: 68.6% -> 74.1% wins on average (+5.5 points), no engine errors, every mark fired. Report: docs/balance/champion_marks_sim.md. Then 12 outliers were retuned and re-simmed at 60 battles: Rin (+32 -> +23, Elusive/Promote on the weakest ally), Ebba (+32 -> +17, recruits 1), marks that rarely fired (Mae, Wren, Koharu, Hosea, Orrin, Dagny) now fire every battle, and draw-based marks that dipped (Hollis, Quenna, Almer, Ixa) now give stats instead (all 0 to +8 now).
- Tests: tests/suites/champion_marks.gd (every champion's mark loads and plays a bot battle without engine errors, most fire; Veyra, Kessa, Teremun, Linnet and Lio checked effect by effect), tests/suites/marks.gd follows the new rules.

## Screens that fit: hidden buttons, hidden text, scrolling (2026-12-05, polish thread)
Thomas (0.37, Android): "Still have the error with shops getting rid of the Leave button", then "do a sweep through the
game and identify and fix any text that is hidden or scroll bars not working correctly; there have been times where I
can not see details such as rewards".
- Cause of the missing Leave button: the run panel listed every power and relic of the run as plain wrapped labels.
  With a dozen or more, the panel asked for more height than the screen has, the whole page grew past the bottom of
  the screen, and whatever sat at the bottom went with it: Leave shop, Reroll and Skip, the end-of-run buttons, and
  the lower part of every scroll list (which could then never be scrolled into view). The 0.36 shop work only looked
  at a long deck and wide wares, with a run that owned two powers.
- Run panel (AdventureScreens._build_sidebar): the Details text has its own box (DetailScroll: 96 px, grows with its
  text to 230 px and never shrinks back while the screen is up, so the lists under it do not jump under a scrolling
  finger); duo, curses, powers, relics and the deck share one scroll list under it (RunScroll > RunList). The panel's
  height no longer depends on what the run owns.
- Every adventure page (_layout): PageSide = PageScroll (the page's column, PageColumn) + PageFooter. A page that is
  still taller or wider than its room scrolls as a whole instead of leaving the screen. Ways out go in
  `page_footer()` (Leave shop, the end-of-run buttons): outside every scroll list.
- Rewards fit the page like the shop's wares: `_fit_row(build, room, least_scale)` is the shared fitter;
  `_build_reward_row` draws cards, powers, relics, items, upgrades and support champions at a scale
  (reward_scale, REWARD_SCALE_MIN 0.6; `reward_room()`). Three support champions were 34 px too tall for a phone's
  page and three two-version upgrades a few pixels too wide. The rooms use the run panel's real width
  (`run_panel_room()`, wider than 270 on phones) and leave out the shop list's scroll bar.
- End of a run: Rewards come right after "The run" numbers, before Best plays and Powers picked (a long run's powers
  filled more than a page above them).
- Phones: the Details box says "Hold a finger on anything to see its details."
- Studio: the editor form scrolls sideways when a row is wider than its room (EditorScroll; before, the widest row set
  the screen's width and pushed the right-hand side off a 1280 window and off phones); the long picture line and the
  Nightmare check box wrap; list rows end in "..." with the whole name as tooltip. Play local: long deck names are
  written smaller to fit their tile. Battle title: the full name on hover/hold when squeezed.
- Finger scrolling (TouchInput.scroll_candidates): a drag that starts on the typing part of a number box, or on a text
  box whose text fits (text_scrolls), scrolls the list under it; the arrows of a number box and a long text keep
  their own drags. The studio's reward tables and the sandbox set-up are mostly number boxes.
- Tools: `tools/scroll_check.gd` is the sweep. New reports TEXT (words that do not fit their label, button or card),
  CLIP, WIDE and OVER (a page or the whole screen needs more room than it has, with the chain of controls that makes
  it so); `heavy` adds 23 late-run adventure screens (about 20 powers and relics, a 60-card deck, four-choice
  rewards, full shop, trader, healer, removal, events, defeat, the end of a run); `shots=<dir>` saves each screen.
  `tools/shop_check.gd` takes `powers=N` and now uses the shop with real input: taps that buy a card, a power and an
  upgrade, a drag that scrolls the page, a tap that removes a card, a held finger on a ware and a tap on Leave shop,
  looking for the button after every step.
- Checked: scroll_check on all 77 scenarios plus the 23 heavy ones at 1433x800 and 1778x800 touch, 1280x800 touch,
  and 1280x800, 1422x800 mouse: 0 problems. shop_check: 0 failures at six sizes with 0, 14 and 25 extra powers.
  Tests: tests/suites/page_fits.gd.

## Release 0.38 (polish thread, 2026-12-05)
Holds the screens-that-fit work above, the Champions page (PR 111) and the unique Champion Marks (PR 112). Notes in
docs/releases/0.38.md. Thomas asked for it to go out as soon as the shop fix and the sweep were done.

