# Test report (2026-12-04)
## Version 0.30 (Godot 4.7.2 Linux headless)
tests/run_tests.gd: 2847 checks, 0 failures, 179 tests. New: the 31 relics and 18 items exist with archetypes and the planned rarity spread, every item fits each slot it names, and every adventure offers the new relics. In battle: Rime Pin deals 1 to a Frostbitten enemy once per round; Bramble Clasp counts 2 of 3 survived hits; Crown of Echoes casts the first spell again (a 3-damage bolt kills a 5-health unit); Drowned Bell summons a Wisp and Warren Lantern buffs 4 allies; Tinderbox burns 2 of 3 discards; Skyroad Map only counts Elusive allies; Moth-eaten Page mills 2; Unbound Index waits until the enemy deck is 10 or fewer; Emberheart Reliquary revives 2 in round 5, once. Items: Giant's Pulse, Ink Stain, Rallying Banner, Spark Rune, Scrapper's Glove. Item pictures: found in art/items, shown as an offer icon, counted in Settings. Python: 24 passed. Screens checked with the 67 new pictures in place: an item reward and a shop.

## Version 0.29.1 (Godot 4.7.2 Linux headless)
tests/run_tests.gd: 2736 checks, 0 failures, 175 tests with the 349 pictures in art/; Python 24 passed. Screens checked: a battle, the card library, Idris's roster page and the adventure list all show the new pictures.

## Version 0.29 (Godot 4.7.2 Linux headless)
tests/run_tests.gd: 2736 checks, 0 failures, 175 tests. New: Idris (When summoned the enemy loses its top card and 1 page is counted; Blot Out adds 2; she levels up at 10 pages; levelled, Round End with an empty enemy deck wins "for the last page"; Lost Chapter draws 2 only at 10 or fewer enemy cards) and Sefa (Pyre Offering kills an ally and draws 2, the Kindling Acolyte's Last Breath heals 2; Round End revives the most recent dead ally and counts 1 Rekindled; nothing dead, nothing happens; she levels up at 2 Rekindled; Ember Pilgrim is 2|2, or 4|4 once an ally has died). Python: 24 passed (content valid, the art list covers the new cards). Bot sims, 20 games each against Veyra, Brisa, Hessa and Oren starters: Idris 16-4, 20-0, 4-16, 3-17 (54%); Sefa 19-1, 11-9, 14-6, 5-15 (61%). The first versions won 68 and 23 of 80 and were retuned.

## Version 0.28 (Godot 4.7.2 Linux headless)
tests/run_tests.gd: 2695 checks, 0 failures, 173 tests. New: who goes first and unshuffled decks (an unshuffled deck is drawn in list order; first: 1 gives the enemy round 1 and it alternates; look-ahead copies keep it; "random" is fixed by the seed and both sides get it across seeds; the default is you; the sandbox lab passes and shows both and starts the battle that way). Tournaments: a 4-deck round robin plays 12 games, every deck 6, the table is sorted and the same seed gives the same result; a saved tournament loads back; a bracket with you in it stops at your match, best of 3 needs two wins (a draw does not count), winners meet in the final, losing it crowns the other deck; an 8-deck bracket plays 7 matches; ties on points go to the head-to-head result. The Tournament tab: setup with your deck, bots play until your match, your match opens as a battle whose result goes back to the tournament and into the match history as a tournament game, BRACKET leads back, it resumes from the profile, New asks first, a bot round robin plays out. Python: 24 passed (new: an encounter's "first" is checked; also fixes the 2 static checks the 0.27 zip failed).
Screens checked: Tournament setup, a bracket in progress with your match next, a finished round robin table, the sandbox lab's new row.

## Version 0.27 (Godot 4.7.2 Linux headless)
tests/run_tests.gd: 2608 checks, 0 failures, 169 tests. New: battle animation plans (the engine records strikes; a blocked attack plans two lunges and both deaths after the hits land; an unblocked attack lunges at the Nexus and the Nexus flashes when it lands; a spell shows its card and the unit it hurts flashes and shakes; a new unit flies in; reduced keeps fades but drops movement and shakes; off and the first render of a battle plan nothing) and the combat screen wiring (units sit in their own slots, every unit has a widget, both Nexus orbs are known, a rebuilt battle starts clean, effects off plans nothing). Python: 23 passed before the final screen wiring; the 0.27 zip then failed 2 static checks (a `game.get_instance_id()` reference and a nullable function without `-> Variant`), fixed in 0.28 (new: the OpenAI art backend against a local mock API: retry after a busy answer, skip pictures already made in any format, stop at once on a refused key or an empty account).
Checked by eye: tools/anim_frames.gd recorded a combat (blocked, overwhelm and unblocked attackers), a burst spell and a summon frame by frame (screenshots/0.27/battle_animations.gif). The "battle" screenshot scenario now reaches round 5 again (it had stopped at the mulligan because the enemy was paced).

## Version 0.26.1 (Godot 4.7.2 Linux headless)
tests/run_tests.gd: 2575 checks, 0 failures, 167 tests. New: drop-in art (no picture keeps the drawn art; -- file names; the first folder wins; found pictures are cached until Reload art; cards with items share the picture; relics and JPG; counts; the picture loads as a texture; card, relic and power faces get it; other cards keep drawn art). Python: 22 passed (new: the art list covers every base card and relic, file names match ids, and no prompt names a game, studio, artist or franchise). The batch generator made pictures through a mock ComfyUI server (FLUX and SDXL graphs, skip existing, --redo, --limit). A real picture was shown on Brisa's card in the library (a placeholder image).

## Version 0.26 (Godot 4.7.2 Linux headless)
tests/run_tests.gd: 2560 checks, 0 failures, 166 tests. New checks:
- Match history: a Play local battle played to the end is recorded once, with kind, seed, winner, rounds, decks, champions and every action. Watch plays it back: one step at a time, your clicks do nothing, Skip ends it the same way, and the replay is not recorded. Hotseat games say which player won; set battles are recorded. Filters by deck, kind and result, totals, decks seen; the history is saved, and a battle loaded from the save plays back the same; only the newest 50 are kept. The History tab lists, filters, watches and clears (asking first).
- Playback controls: Speed cycles fast, instant, slow, normal; FX cycles reduced, off, full and off shows no floating numbers; Sound off mutes effects and music; nothing to skip on your own move; unknown settings fall back.

Python: 21 passed. Screens checked: History tab with results, a replay in progress with the new battle bar.

## Version 0.25 (Godot 4.7.2 Linux headless)
tests/run_tests.gd: 2520 checks, 0 failures, 164 tests. New checks:
- Tutorial: every lesson is played to the end by a bot pressing Continue, and each finishes; steps wait for the right move (a pass only counts when it is yours, a unit only when played), Continue only works on Continue steps, and progress is saved.
- Simulation: games run a few milliseconds at a time and all finish; every game is a win or a draw; seats swap every other game; seeds count up; the winner dealt the loser's whole Nexus; the Nexus setting is used; cards played are counted; card results use base card ids; seeded runs repeat exactly; per-matchup and overall totals. The screen runs a matchup and All decks (one row per opponent, worst first) and shows card results for either side.
- Deckbuilder rules: the pool leaves out tokens and levelled forms; 3 copies and 6 champions at most, with the reason shown; champions listed first; mana curve; notes; names required; deck codes round-trip; damaged codes are refused and unknown cards dropped, copies capped.
- Deckbuilder screen: new deck, pool filters, adding with limits, save to your pack (loaded into the game), editing saves over the same deck, export and import a code, copy, start from any deck, delete asks once, your decks show in Play local, and a deck under 10 cards isn't saved.

Python: 21 passed. Screens checked: Tutorial lessons and a lesson in progress, Simulation (matchup, all decks, cards, a run in progress), Deckbuilder list and editor, Cards library with the new tabs.

## Version 0.24 (Godot 4.7.2 Linux headless)
tests/run_tests.gd: 2414 checks, 0 failures, 158 tests. New checks:
- Undo and Redo: undo takes back your move and the enemy moves after it, and gives back exactly the same state. Redo plays the move again, and a new move clears redo. Undo is off in adventures unless the setting allows it.
- Auto pass: off by default; passes when nothing can be played or attack; stops when it is no longer due; never passes a block for you.
- Card library: regions from champions (forms, starter decks, rewards), a card's own region wins, rarity and set rules. Cost (7+), type, set, keyword, collectible and token filters, search by name and keyword, and grouping by type, cost and region (Neutral last, every card in one group). The Cards screen filters, clears, groups, resizes and opens details.
- Hover preview: hand cards carry keyword ids; the panel shows an enlarged card and a box per keyword, without repeating the keyword in the details.
- Play local: deck offer, search and Show all; random decks come from the seed; picked decks, bot level and style reach the battle; the battle starts with the chosen seed; the vs splash is only shown in the running game; a hotseat game played to the end leaves the win record alone.
- Sound: every effect is a real sound within range, effects become 16-bit clips, the music loop has no click where it wraps, and the battle asks for the draw, spell, summon, Nexus and victory sounds at the right moments (once).

Python: 21 passed. The game ran for 10 seconds with sound on and no errors. Synthesis cost: about 6 ms per frame while the music loop is made (first few seconds), effects one per frame at start.
Screens checked: card frames by type, Cards library and details, the hover panel with keyword boxes, Play local, the vs splash, Settings with sound sliders, the battle top bar with Undo and Redo, the main menu with Cards.

## Version 0.23 (Godot 4.7.2 Linux headless)
tests/run_tests.gd: 2317 checks, 0 failures, 152 tests. New checks:
- Engine: play and draw counters and triggers for both sides (Torment on plays, draws and overdraws but not opening hands; round counters reset); Chain Warden hits the unit just played; Awakening lowers Eternus's cost in hand and deck; named draw (and nothing when no copy is left).
- Powers and keywords: temporary powers end themselves and unique ones are added once; granted pack keywords bring their abilities, and Silence removes them.
- Importer: a test pack built in the test converts its cards, stats, keywords, level-up, art type and deck list; unsupported parts are reported; unsafe zip names are skipped, other files are refused; it installs, validates, loads as a texture and deletes with its images.
- Bundled packs: listed, can't be deleted, can be turned off. Their three champions have 40-card decks and six-star paths, can take base adventures and play a battle. Malachar levels after 8 enemy cards; a 100-cost champion is never offered as support.
- New champions: Oren takes masks, counts them, levels up and wears great masks; Brisa's Bond counts only spells on allies and levels her at 4; Hearth Guard heals only when it is the target.
- Validator, text and screens: image paths, the cost limit of 100, keyword abilities, the new effect fields, any_champion; generated text for the new effects; the Packs screen imports an Astralab pack and the game sees the new champion.

Python: 21 passed. Simulation, The Ashen Road at level 1, 20 runs each: Aurelian 20/20, Eternus 16/20, Malachar 13/20, Oren 6/20, Brisa 3/20, Veyra 4/20, Rhoswen 3/20. Screens checked: a battle with pack art, Malachar on the champions screen, his constellation, Oren, Packs screen with bundled packs.

## Version 0.22 (Godot 4.7.2 Linux headless)
tests/run_tests.gd: 2161 checks, 0 failures, 143 tests (new: a cloned battle plays on without changing the original; Hard beats Normal and Easy loses to it over seeded duels; Hard's look-ahead leaves the battle untouched and makes the same decision when the player's hidden hand and deck are swapped; AI level setting, a battle's own level wins, stale paced steps do nothing, settings buttons, validator refuses unknown AI levels, adventure mutator sets the level). Python: 21 passed. AI duel (tools/ai_duel.gd, 200 games): Hard 64% against Normal, Easy 19% against Normal. Screens checked: Settings with Enemy AI and Enemy turns.

## Version 0.21 (Godot 4.7.2 Linux headless)
tests/run_tests.gd: 2098 checks, 0 failures, 139 tests (new: draft starts with the champion and bonus cards, offers 3 non-champion, non-token cards, survives save and load, ends after 22 picks with at most 3 copies; double-champion deck keeps its size, adds 3 second-champion copies and its support cards, records the second champion, does not offer it as a support, plays a battle, ignores the same champion twice; two-step champion picker, different champions required, draft screen and picks). Python: 21 passed. Simulation at level 1, 3 runs per champion: Draft Road 5%, Twin Banners 27%. Screens checked: draft, second champion picker.

## Version 0.20 (Godot 4.7.2 Linux headless)
tests/run_tests.gd: 1957 checks, 0 failures, 136 tests (new: 120 generated maps over every difficulty, length and boss rush pass the validator, each has one final boss, boss rush has no other battles, all stop types appear, the same seed gives the same map; a generated run survives save and load, plays to its end and counts its boss for quests; endless opens floor 2 with a fresh map and ends on a loss; modes unlock, daily and weekly maps are the same for the whole day or week and change after, daily blessing and weekly twist, one daily attempt, best results kept, every mode builds a valid map; Modes tab, mode champion picker, mode runs start, save, need no content adventure and record results; the simulator and screenshot tools compile). Python: 21 passed (validator checks modes). Simulation at level 1, 3 runs per champion (60 runs): Uncharted Road 17%, Daily Road 15%, Weekly Gauntlet 3%, Boss Rush 5%, Endless average floor 1.6. Screens checked: Modes tab, a weekly map.

## Version 0.19 (Godot 4.7.2 Linux headless)
tests/run_tests.gd: 1721 checks, 0 failures, 131 tests (new: period keys and reset times for day, week (Monday) and month; rotation sizes, same quests for the same day on any profile, quests change between days; progress capped at the target, daily, monthly and achievement progress from a finished run, champion achievements count per champion and only wins, legend XP from a run, claims pay once, champion fragments, daily reset while the month continues; legend levels pay rewards and stop at 50; every base quest validates, a bad quest is refused on 7 counts, the studio template validates; Quests screen draws, run end records quests and bosses, claim from the screen, claims saved on the profile). Python: 21 passed (validator checks quests and the legend table). Screens checked: Quests, main menu.

## Version 0.18 (Godot 4.7.2 Linux headless)
tests/run_tests.gd: 1607 checks, 0 failures, 127 tests (new: revive tokens wait after a loss, restart the battle with a new shuffle, survive save and load, giving up keeps them; level bonuses give revives and rerolls; rerolls give new card and power options and run out; support champion stop offers three other champions, adds two champion copies plus support cards, respects a champion pool and copies, the cards reach the battle; validator refuses unknown pool champions, bad copies, unknown support cards; saved relic builds save, replace by name, equip (moving relics between slots), report locked slots and missing relics, delete, limit 8, old saves migrate; the defeat, reroll, support and build buttons work on screen). Python: 21 passed. Simulation, 5 runs per champion (100 runs): The Ashen Road at level 1 13%; Nightmare: The Ashen Road 6% at level 30 and 56% at level 30 with all stars; Nightmare: Crown of Ash 0% at level 30 and 43% at level 30 with all stars (Kael, Lio and Skarn won none). Screens checked: support champion choice, defeat with a revive, saved relic builds, Ashen Road map with the support stop.

## Version 0.17 (Godot 4.7.2 Linux headless)
tests/run_tests.gd: 1513 checks, 0 failures, 122 tests (new: nexus_half boss phase fires once; encounter gems, spell mana, hand, board and items reach the battle; adventure mutators reach the battle; adventure unlocks and the champion picker; validator checks for unlocks, mutators and enemy setup; each new adventure can be played through). Python: 21 passed. Simulation, 5 runs per champion (100 runs each): The Ashen Road 13%, Frostmere Crossing 15%, Gearhaven Undercity 6%, The Rift Below about 4%, Crown of Ash about 9%, both Nightmares 0% (the simulation plays with no levels, stars or relics). Screens checked: adventures list, champion picker, Crown of Ash map, boss phase.

## Version 0.16 (Godot 4.7.2 Linux headless)
tests/run_tests.gd: 1471 checks, 0 failures, 117 tests (new: Hessa forges and levels after 5 Forges, levelled Hessa forges equipped allies; Mirela foresees on summon, levels at 4 Foresees, draws on Foresee; Lio levels at 6 spells and copies Twin Bolt; Rhoswen levels at 3 blocks and regains Deathless; Tova's Support and level-up; Skarn discards, levels at 4 discards and burns on discard; all six have a 25-card starter, relic, art, three stars and adventure access). Python: 21 passed. Simulation, 20 runs each: Hessa 7, Mirela 2, Lio 4, Rhoswen 11, Tova 1, Skarn 3 wins (older champions range 1 to 8). Screens checked: batch 3 champion cards, champions screen.

## Version 0.15 (Godot 4.7.2 Linux headless)
tests/run_tests.gd: 1375 checks, 0 failures, 114 tests (new: cost cuts and hand buffs carried onto the board, items plus hand changes, give_item; discard, Toss skipping champions, Forge with and without equipment, draw/discard/heal/landmark/create/Forge/Frostbite triggers, on_block; all 10 new keywords; Foresee waits and the draw takes the chosen card, Conjure filters and priority return, AI answers choices, choices refused for the other side, spell copies once per round and not counted as casts, choices in the replay history; validator and card text for the new words; battle screen choice picker and changed costs). Python: 21 passed. Simulation (20 runs per champion) completes without engine errors; win rates are in the same range as 0.14. Screens checked: Conjure picker, hand with changed costs.

## Version 0.14 (Godot 4.7.2 Linux headless)
tests/run_tests.gd: 1228 checks, 0 failures, 108 tests (new: reward profile chosen in Settings changes adventure payouts; studio reward profile saved in the user pack and validated; relics paid out on a win; settings saved on the profile). Python: 21 passed, content validator passes. Screens checked: Settings, studio Rewards tab, menu.

## Version 0.13 (Godot 4.7.2 Linux headless)
tests/run_tests.gd: 1214 checks, 0 failures, 107 tests (new: derived item cards with stats, keywords, cost, countdown, Echo Rune doubling, slot rules, 3-item limit, unknown items refused; items in battle and kept through a champion level-up; enemy deck items; item reward offers on different cards, choosing, save/load rebuilding item cards, battle deck carrying items, starting items on every champion copy; shop item still finds its card after a removal; level 13 Champion's Crest; validator checks for items and enemy item pairs; pack items load and bad ones are refused; studio spell item with doubling and generated text). Python: 21 passed, content validator covers items. Simulation (20 runs each) completes with item rewards, shop items and the boss's items. Screens checked: item reward, shop with an item, cards with items, studio Items tab.

## Version 0.12 (Godot 4.7.2 Linux headless)
tests/run_tests.gd: 1154 checks, 0 failures, 101 tests (new: a custom counter climbs several forms at once; Kaito Ascension, healing and Mountain Herb level-up; Varek Pride from attacks and kills; Gorm's Morsels wait for a champion, feed champions and Feast passes stats; Sorvane's Soldier subtype trigger and Legion Soldier Last Breath; Specimen V assimilates Constructs through two level-ups; Grask Rage from surviving damage and allied deaths through two level-ups; Vel'Zhar's Corrupted damage at Round Start, keyword snapshot on enemy death, Rift Fiend and level-ups; validator checks for subtypes, subtype conditions, custom counter names and card art). In-game validator passes all base content. Python: 21 passed. Simulation: see KNOWN_ISSUES. Screens checked: new champion cards, Vel'Zhar on the champions screen, battle.

## Version 0.11 (Godot 4.7.2 Linux headless)
tests/run_tests.gd: 1007 checks, 0 failures, 92 tests (new: Ysolde frostbite, Frost Obelisk countdown and level-up; Tamsin spell damage, Gear Sprite growth, level-up and Ticking Shards; Corvin growth per fallen ally, Soul Harvest, Bone Wisp Last Breath, level-up and Round End revive; Nerra Nexus-strike growth, Powder Imp, Undertow star power and level-up; every new champion has a level-up card, starter deck, signature relic, six stars and adventure access). In-game validator passes all base content. Python: 21 passed. Simulation: see KNOWN_ISSUES. Screens checked: champions roster, Tamsin constellation.

## Version 0.10 (Godot 4.7.2 Linux headless)
tests/run_tests.gd: 935 checks, 0 failures, 87 tests (new: in-game validation of constellations and adventures incl. loops, unreachable stops, unknown content; constellation editor with real mouse click, drag, right-click link, add, rename, delete, undo, save and champion variant; adventure map editor with branches, loops, unreachable stops, events, every stop type, renaming a start stop, playtest from a chosen stop in the sandbox profile; base adventure duplicated and drawn). Python: 21 passed. Screens checked by screenshot: studio constellation editor, studio map editor.

## Version 0.9 (Godot 4.7.2 Linux headless)
tests/run_tests.gd: 880 checks, 0 failures, 84 tests (new: sandbox starting state and tools, replay, hotseat, sandbox profile kept separate, pack load order and dependencies, prefix enforcement, override conflicts and validation, circular/missing dependencies, import/update/duplicate/delete, version backups, restore and pruning, unsafe pack ids refused, disabled pack keeps saves and relic loadouts, Packs screen actions). Python: 21 passed. Screens checked by screenshot: sandbox lab, sandbox battle with tools, packs, menu.

## Version 0.8 (Godot 4.7.2 Linux headless)
tests/run_tests.gd: 777 checks, 0 failures, 76 tests (new: studio model, studio screen edit/save/playtest, every form and every rule-builder op and condition drawn, broken user pack reported not fatal, every restyled screen draws, round ring actions). Python: 21 passed. Screens checked by screenshot: menu, cards, battle, victory, champions, constellation, adventures, map, reward, shop, event, studio, studio rule builder.

## Version 0.7 (Godot 4.7.2 Linux headless)
tests/run_tests.gd: 692 checks, 0 failures, 68 tests (includes in-game validator over all base content, vocabulary vs schema). Python: 21 passed. Screens checked by screenshot: battle (round 5), shop, reward.

## Version 0.6 (Godot 4.7.2 Linux headless)
tests/run_tests.gd: 523 checks, 0 failures, 64 tests. Python: 21 passed. Constellation screen checked by screenshot.

## Version 0.5 (Godot 4.7.2 Linux headless)
tests/run_tests.gd: 499 checks, 0 failures, 61 tests (incl. 40 AI games of the Mechanics Showcase: player 16, enemy 24). Python: 20 passed. Adventure simulation (60 runs each): Veyra 16, Orla 18, Kael 11 wins.

## Version 0.4 (Godot 4.7.2 Linux headless)
tests/run_tests.gd: 401 checks, 0 failures, 50 tests. tests/test_content.py: 20 passed. Validator: Content OK. Screens checked by screenshot: menu, adventure select, champions, map, adventure battle.

## Version 0.3 (build environment, Godot 4.7.2 Linux headless)
| Suite | Result |
|---|---|
| 0.2 tests before any change | 257 checks, 0 failures, 35 tests |
| tests/run_tests.gd (44 tests) | 359 checks, 0 failures, no script errors |
| tests/test_content.py (18 tests) | 18 passed |
| tools/validate_content.py | Content OK |
| Screens rendered under Xvfb | menu, map, reward, shop, event, adventure battle checked by screenshot |

Adventure simulation (`tools/simulate_adventure.gd -- 100`, AI plays both sides, random routes, always picks the first reward):
| Starter | Runs won | Most losses |
|---|---|---|
| Veyra | 36/100 | boss (45) |
| Orla | 27/100 | first battle (25), boss (30) |
Tuning made: starter decks 20 -> 25/26 cards (small decks lost the boss fight to deck-out), boss Nexus 25 -> 16, boss deck lowered in cost.

## Version 0.2
| Suite | Where | Result |
|---|---|---|
| tests/test_content.py (pytest, 14 tests) | build environment | 14 passed |
| tools/validate_content.py | build environment | Content OK |
| tests/run_tests.gd (35 tests, incl. 50 AI games per encounter and screen tests) | - | **NOT RUN** on 0.2 |

The Python tests include checks that method names referenced across scripts exist. They do not parse or execute GDScript.

## Version 0.1
- user's PC, Godot 4.7.2: 135 checks, 0 failures, 19 tests. One full match played and won.
- First run failed to compile (inferred `null` return type, cf. godotengine/godot#98152); fixed with `-> Variant`.
