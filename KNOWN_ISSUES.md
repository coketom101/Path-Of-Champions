# Known issues and limits
- 0.3 has been tested in Godot on Linux only; not yet played on Windows.
- AI (upgraded 2026-12-04, see PROGRESS.md "Smarter enemy AI"): Normal judges plays with a heuristic and checks only combat tricks and answers on a copy of the battle; Hard looks one action ahead (plus a play followed by an attack) and assumes the opponent answers only with blocks from its visible board, so neither plans multi-turn combos or guesses at the player's tricks. Both never swap equipment and never replace a unit on a full board. Look-ahead copies use a separate random stream, so the AI never sees real future rolls; it does see its own next draw when it plays a draw effect on a copy. Hidden cards are never read (tested for Normal, Hard and the boss style). Balance tests measured with the old AI (Skarn/Lio retune) now run against a stronger AI on both sides.

- Windows builds pass a headless smoke test on a Windows CI runner; the game itself was last played on a Windows PC at 0.1.
- AI: Normal is a one-step heuristic; Hard (0.22) looks one move ahead, then plays the rest with the heuristic, so it still plans little around combos and level-ups. It never swaps equipment and keeps at most 2 landmarks. Hard never plays or scores the player's hidden cards (tested by swapping them); Easy and Normal read only public state by convention. Hard does not guess at the player's tricks.
- UI: enemy moves play one at a time with the Enemy turns setting (0.22), but there is no attack/strike movement yet.
- Studio: edits only the custom pack (user://packs/custom); other packs are managed on the Packs screen (install, enable, order, back up) but edited as JSON or by exporting and re-importing. No editors yet for constellations, adventure maps, rewards or card items (edit JSON for those). The champion editor covers basic fields only. Nested effects deeper than 3 levels and condition-type parameters are shown read-only. Invalid entries stay editable in the studio; the game leaves them out until fixed.
- Full board: you replace one of your own units or landmarks (obliterated, no Last Breath) to play a new one. The AI never does this yet; it waits for room.
- Level-ups apply to units on board only (not hand/deck), checked after an action finishes.
- Win condition is not checked between individual triggers.
- Cards that do not fit in a full hand (created or returned equipment) are lost. This is the intended rule (like drawing into a full hand), not a bug.
- Equipment cannot be removed or targeted by effects.
- "summon" effects can only summon units, not landmarks.
- Balance of the new cards and encounter is untested.
- Adventures: 7 fixed maps plus generated maps in the modes (0.20). Generated maps reuse the enemies and events of the loaded adventures, so a pack that adds adventures also widens the random maps. Losing a battle ends the run unless a revive is left.
- Resuming a battle replays its saved actions. If content changed since the save, a replay can fail; the battle then restarts from its start (same seed).
- AI-vs-AI simulation of The Ashen Road wins about 27-36% of runs (most losses at the boss). A human should do better, but balance is untested with players.
- Shop and reward cards come from one pool regardless of champion.
- Map layout uses fixed x/y grid positions; very wide maps scroll.
- Champion progression numbers are placeholders, not official Path of Champions values.
- Animations (0.27) come from comparing two renders, so moves the enemy makes at Speed: instant animate together. Quick Attack strikes are shown at the same moment as the blocker's strike back. Spells that resolve show their card; a spell that fizzles shows nothing. Played landmarks and equipment have no animation of their own.
- Multi-target spells: "Cast a copy of that spell" copies only the first pick, so chosen2/chosen3 effects do nothing on the copy. (Choosing several targets arrived with Capture and champion spells; cost modifiers, Foresee/Conjure and spell copies were added in 0.15.)
- The AI scores effect data heuristically; it does not plan around alternative victory conditions.
- Packs: overrides replace whole fields (no partial merges inside effect lists). (A Browse button was added in 0.23.)
- Sandbox: replay rebuilds the battle from its seed and actions; the tools cannot yet undo a single step. Hotseat hides nothing between the two players.
- Graph editors: nodes snap to a grid (constellations x 0-40, y 0-20; maps x 0-60, y 0-20). Map playtests use the adventure's first champion. Economy reward tables (economy.json) are still edited as JSON.
- Roster batch 1 (0.11) balance is untested with players. AI-vs-AI on The Ashen Road (40 runs each): Veyra 13, Ysolde 10, Orla 9, Nerra 6, Kael 4, Corvin 3, Tamsin 3 wins. The AI plays spell-heavy decks (Tamsin) and sacrifice decks (Corvin) poorly, so these numbers understate them.
- Roster batch 2 (0.12) balance is untested with players. AI-vs-AI on The Ashen Road (40 runs each, after one tuning pass): Kaito 9, Grask 9, Sorvane 8, Specimen V 5, Vel'Zhar 4, Gorm 3, Varek 2 wins (batch 1 and the first three in the same range, 2-13). The AI picks challenge targets and sacrifice spells (Feast, Assimilate, Spend the Ranks) simply, so Varek and Gorm look weaker here than they may be.
- Card items (0.13): a card's rules text is not rewritten for its items (except the countdown number); item names and gems show on the card and full item text in the details. The AI-only simulation always takes the first item offer. There are no item removal or upgrade stops yet, and the AI opponent does not choose items (enemy items are set per battle).
- Sound (0.24): effects and music are made in code and simple by design; there is one music loop. Sounds were checked for range and timing in tests, not listened to on a Windows PC yet.
- Undo (0.24) rebuilds the battle from the start, so it reveals nothing hidden but does let you see a card you drew and take the move back. In adventures it is off unless "Undo in adventures" is on.
- Art kit (0.26.1): tools/art/generate_art.py was tested against a mock ComfyUI server and a mock OpenAI API only (no real OpenAI picture yet: needs an API key and API credit). Card pictures show in the card's art window, a band across the top of the card, so most of a portrait picture is only seen in the enlarged hover card. Since 0.29.1 every base card, relic, power and adventure has a picture (OpenAI, approved by Thomas); the Tamsin and Grask level 1/3 pictures were made with the older prompts the list has since improved. Since 0.30 card items can have their own picture (art/items), shown as an icon above an item offer; the card itself still shows the card's picture. The 0.30 relic and item pictures were made at low quality to save cost; they are shown small, so they read well.
- Match history (0.26): replays rebuild a battle from its config and seed, so a battle whose cards changed since (studio edits, a pack update or a disabled pack) may stop partway with "an action no longer applies". Replays show side 1 at the bottom, labelled "You", even for hotseat games.
- Simulation (0.25): bots on Hard look ahead with copies of the battle, so Hard games run slower. A game that reaches 3000 decisions counts as a draw (a stall). Nexus damage counts what each side dealt, not healing.
- Deckbuilder (0.25): the 40-card, 3-copy and 6-champion limits apply to cards you add; a copied deck keeps whatever it had. Decks that use cards from a pack need that pack enabled and loaded before your own pack (packs load in name order by default, and "custom" comes after the bundled packs). Saving a deck also saves any unsaved studio edits.
- Cards library (0.24): base cards have no rarity set, so they show as Common; regions come from the champion that owns each card. Only the first 400 matching cards are drawn at once.
- Astralab packs (0.23): the three bundled packs are much stronger than base content (Aurelian won 20 of 20 simulated Ashen Road runs), because they were balanced against each other in Astralab. Imported champions have no star powers or relics (a plain six-star path of Nexus, gold and healing); add them in the studio. The importer cannot convert passive abilities, castSpell, per-unit counters, filtered journal counts or Fleeting, and lists what it dropped in import_report.txt. The AI does not see abilities that come from pack keywords when it values a card.
- Pack export (poc-pack JSON) does not carry images; copy the pack folder to share a pack with art. A Windows export must include content/packs (JSON and images) in its export filter.
- The studio edits base content and the user pack only; entries that refer to bundled pack cards are not offered in its pickers.
- Rules words (0.15): only the effect list that asked for a Foresee or Conjure waits for the choice; other triggers already queued resolve first. Hand changes are lost if a card goes back to the deck. Copies of spells use the original target and fizzle if it is gone. Conjure's pool is every collectible card (no champions or tokens), including champion-specific followers.
- Balance (0.16): in AI-only simulations Rhoswen wins about half her runs while Tova and Mirela rarely finish; the simulated AI plays both sides, so these numbers only show which champions to look at first.
- Nightmare adventures: the AI-only simulation wins 0-6% at level 30 without stars and 43-56% at level 30 with all stars (no relics). Kael, Lio and Skarn won none of their Nightmare runs. Not yet checked by a player.
- The simulator always takes the first reward and never rerolls; support champion choices are therefore untuned.
- Fixed in 0.17: enemy card items set on an encounter were not passed to the battle.
- Tournaments (0.28): bot matches play one game at a time in the background only while the Tournament tab is open (leave and come back to carry on). Brackets are single elimination for 4 or 8 decks; a bracket match drawn (stalled) more than 4 extra times goes to the higher seed. You can enter brackets but not round robins.
- Idris (0.29) beats slow defensive starters almost every time (20-0 against Brisa in sims) because starter decks are 25 cards; adventure decks grow, which softens it. The AI gives deck-discard effects no special value, so it does not hold back cards against Idris.
- Expansion batch 2: the AI gives landmarks and discards no special value, so it plays Hollis and Vesna less well than a person would (it may discard cards it would have liked to play). In the starter-deck round robin Skarn (3%) and Lio (17%) were far below the rest; retuned on 2026-12-04 (now 38% and 30%).
- Astralab balance (2026-12-04): Malachar is the strongest of the three in Play local (78% against the base field) and the weakest on Ashen Road (3/20), because making the opponent draw empties the base roster's 25-card starter decks; about 1 win in 7 against them is by deck-out. Aurelian with every star wins Nightmare Ashen Road 19/20, level with Sefa.

## Music (2026-12-04)
- Music was checked by tests and in a headless run with a dummy audio driver, not listened to on a Windows PC yet. Tracks not marked as seamless loops by their authors may have a small seam where they loop.
- Exported .pck/.zip pack bundles carry JSON only, so a pack's music files have to be copied with the pack folder (like pack images).
- Gearhaven (The Undercity) has no regional track and uses the general map music.
- Sound effects were picked by name, length and level, not by ear; swap any that sound wrong in tools/sfx/build_sfx.py (SOUNDS) and re-run it.
- Android (first build, 2026-12-04): not yet run on a real device or emulator; everything Android-specific (touch input from a real screen, the file picker, app storage, performance on a phone GPU) is untested. The screens are laid out for 1280x800, so on a phone everything is small (a tablet is comfortable); long-press replaces hover, but screens built around hovering show their details only after a long-press. Pack Export and the studio's Export/Import still use a typed path under user://, which an Android user cannot reach; Packs > Browse (system file picker) is the way in. Astralab import from the picker cannot find a deck list .txt "in the same folder". Drop-in art (user://art) is not reachable on Android. APK size is about 90 MB with phone-sized pictures imported as textures (cards 352 px), down from 213 MB; the rest is the engine (26 MB) and music (24 MB). Music could be re-encoded smaller for phones if the APK grows.
- Power Fantasy (2026-12-04): Normal-level numbers in the simulator are at champion level 1 with no stars or relics, so they are much lower than a progressed player would see. Pack champions are scaled too; the Astralab packs were already strong (all three won 7-10 of 10 Ashen Road runs on Normal, 10 of 10 on Mythic). Effects that set stats (set_stats) and Evolve's +2|+2 are not scaled. Card text shows printed numbers, not the scaled ones.
- Game feel (2026-12-04): the battle screen is still rebuilt after each move; the old screen now stays up for one extra frame (about 16 ms of added delay with effects on) so nothing jumps. Drag and shake strength are tuned from frame captures only, not on real hardware.
- Windows build (2026-12-04): the .exe is not code-signed, so SmartScreen warns on first start ("More info" > "Run anyway"). Pictures live in the "art" folder beside the .exe, not in the .pck: moving the .exe alone loses them (the game still runs with drawn art). Saves use Godot's default folder (%APPDATA%\Godot\app_userdata\Path of Champions - Offline Edition), so a rename of config/name in project.godot would start fresh saves. The smoke test runs headless, so it does not cover the renderer, audio or input on a real Windows PC.


## Roster batch 7 (2026-12-04)
- Garrow is the weakest of the three in bot play: the AI does not try to keep him alone and will play support units or attack with Cairn Echoes. He is near the roster median anyway.
- Ilse's First Light reads the round's card count when an effect resolves: a Fast or Slow spell played first loses its bonus if you play another card before it resolves.

## Roster batch 8 (2026-12-04)
- Corra relies on holding cards; the bot plays greedily, so her sims undersell her and a human who holds cards will level her faster.
- Liesl is in the upper part of the roster in bot play (36 of 60); watch her if players find her too strong.
- Aldous can pay his Nexus down to 1; the bot does not weigh that risk.

## Roster batch 9 (2026-12-04)
- Oswin's Toss guard checks the deck before tossing: at 9 or 10 cards a Toss 2 can still take it to 7 or 8.
- Anselm: the bot recalls a unit only when it can afford to replay it right away, so it rarely casts Homecoming Feast.

## Roster batch 10 (2026-12-04)
- The bot does not plan Rosalind's stance swaps or value Hold the Note; it just plays the current stance.
- The bot casts Open the Lamp as soon as it scores well, usually before the lamp is big; a human can wait for a bigger release.


## Branching level-ups (2026-12-04)
- The AI picks a path by the form's stats and ability count (Hard: one look-ahead); it does not plan which path to steer towards before a level-up.
- The flip shows the old form's Power from before the move; buffs gained in the same move appear with the new face.
- Only Kael, Corvin and Rhoswen branch so far; other champions keep a single level-up.
## Adventure powers batch 2 (2026-12-04)
- Economy powers (Coin Purse, Trail Rations, Spare Die, Second Chance, Fortune's Favour) and Family Heirloom (Legacy) only show in whole-adventure sims; the battle sim measures them as +0.
- Archetype powers gated by `requires` (Gravewind, Shatterline, Oiled Gears, Pattern Book, Featherstep) measure +0 with the sample decks; they are only offered to decks that fit.
- The studio power editor has no controls for the new rule fields yet; the studio keeps them (entries are copied whole) and they can be edited in the JSON.
## Full-art frames (2026-12-04)
- The frames were checked in screenshots at 1280x800 only (hand, board, library, shop, hover preview), not on a real phone screen. Very long names on small board cards drop to about 7 px; the hover/long-press preview shows them full size.
- Rules words are highlighted by matching capitalised words, so a card name that contains one (for example a unit called "... Countdown") is highlighted too.

## Adventure powers batch 1 and accessibility (2026-12-04)
- The 48 new powers were played in one bot game each (no errors), not balanced against players. Legendary powers such as Everwinter (Frostbite all enemies each round) and Titan's Stride are meant to feel strong; watch them in play.
- Card text size scales card text and names only; the rest of the UI keeps its sizes.
- Keyboard shortcuts work in battle only (plus Escape for Back elsewhere). Keyboard focus navigation of menus is not there yet.

## Regional starter decks (2026-12-04)
- Adventure sim outliers at Ashen Road level 10 (60 runs, after the starter rework; all were outliers before it too): Sefa 51 and Oren 42 wins are high; Varek 5, Tamsin 6, Hollis 6 and Mirela 7 are low. Their decks or kits need their own tuning pass.
- Rosalind and Hesper starters have no regional cards yet (the champion thread owns them).

## Champion editor (2026-12-04)
- The champion spell is a normal spell card that the editor puts in the starting deck; the engine gives it no special rule (for example it is not created in hand at Game Start).
- A picture replaced under the same file name can show the old picture until the game restarts in places that cached it (the studio clears the cache for the champion's own cards).
- Deleting a champion keeps parts that other content still uses; a kept constellation or relic that names the deleted champion then shows as a problem until it is removed or re-pointed.
- The page was checked in screenshots at 1280x800 only.

## Quests, challenges and achievements batch 2 (2026-12-04)
- Reward amounts are placeholders, not tuned against a real play rate. Champion achievements pay a Nova crystal at level 50, at 6 stars and for a Nightmare win per champion, so a full roster pays many Nova crystals over time.
- Battle stats count battles against the AI only (adventures, Play local vs AI, tournaments). Hot-seat, replays, the tutorial and the sandbox don't count.
- Profile-stat achievements (levels, stars, unlocks) are not listed on the end-of-run screen when a run finishes them; they show as ready on the menu and the Quests screen.
- The schedule has no editor screen; change legend.json "schedule".
## Six-star rework (2026-12-04)
- Balance at 6 stars comes from bot sims only. Grask, Veyra, Tansy and Kaito gain the most from their new powers on Nightmare Ashen Road (Corvin, at 17 of 30 after the second pass, is next). The seven weakest lifts got a second pass; Lio is now the smallest 6-star lift. Re-check with `godot --headless --path . -s tools/simulate_adventure.gd -- 30 base:adv_nightmare_ashen_road level=30 stars=5` and `stars=6`.
- The bot does not play towards the new win conditions (Corra holding a full hand, Hollis's 6 landmarks, Rhoswen's 12 blocks, Dain's 6 Rivals); it reaches them by accident, so a person will hit them more often.
- reduce_cost on newest_hand_card from a you_steal trigger: when two steals happen in one effect list (levelled Tansy at Round Start), both triggers resolve afterwards and both reductions land on the newest card. Same before the rework.
- Sefa (32/60) and Oren (32/60) are still above the roster median on Ashen Road level 10 after tuning, but no longer the outliers they were (50 and 48).
- The studio's rule builder lists the new targets, but the `with_keyword` filter (used by Vel'Zhar, Oriel and Hallam) is not editable there.
- Starter round robin with the new AI (before the Kettu/Idris tuning, 4 games per pair): the median is 46%. Kettu (73%) and Idris (72%) now sit level with Liesl and Nerra (71%). Still outside the pack: Torment King (Astralab pack) 88% at the top, and Mirela (7%), Ebba (14%), Seren (20%) and Tova (21%) at the bottom. Mirela was tuned for adventures (23/60 on Ashen Road) and is very weak in starter-against-starter play.
- Backgrounds (2026-12-04): content packs can't add backgrounds through their pack folder yet; a pack adventure uses its region's picture, or a drop-in art/backgrounds/<adventure id>.jpg. Wikimedia Commons throttles the cloud environment, so found public-domain art would need downloading elsewhere.


## Release builds and bug sweep (2026-12-04)
- The 0.31 APK was built with tools/android/make_mini_sdk.sh (v2 signature only, same debug key as 0.30) because the cloud environment cannot download the Android SDK or CI artifacts. It verifies, but has not been installed on a phone yet.
- Older notes above that described 0.3-era gaps (no Windows export, procedural-only art, no key bindings, the *.ttf filter) were removed: those are done. The display font is an imported resource inside the .pck.
- Card pictures (performance pass): on a slow device a screen full of new cards shows dark art windows for a few frames while pictures decode (6 ms a frame). Small cards use a 352 px copy; the speed-up has been measured on the cloud CPU only (about 9 ms per picture there), not on a phone.

## Expansion 1 champions (2026-12-04)
- The AI plays Severine's Pacts as pure upside (it does not weigh the Debt) and does not plan repayments.
- Nim only learns from units that die while it is on the board; sandbox has no button to set adventure counters yet, so late-run Nim is tested by tests only.
- Grafting moves the donor's temporary (this round) stats permanently.
- Balance under the smarter enemy AI (PR 36) is not retuned: Wynn, Juniper, Dagny and Nim won 2-4 of 40 Ashen Road runs and Severine 22 of 40. Measure the base roster median under the new AI first, then retune these.

## Full settings (2026-12-04)
- Window mode, window size, vsync and the frame cap were checked under xvfb on Linux only, not on a real Windows PC. Phones always fill the screen and hide the window options.
- Menu text size scales text made through the shared helpers (most screens). A few labels with hand-set font sizes (some battle HUD numbers) keep their size; very large menu text can crowd the 1280x800 layout.
- Vibrate only works on Android builds (Input.vibrate_handheld) (the Android preset now asks for the VIBRATE permission, a normal permission with no prompt).

## Easier by default (2026-12-04, polish thread)
- New profiles play at the new Story power level against the Easy AI (Thomas found 0.31 too hard). Story was not balanced with simulations yet; it only scales numbers (your Nexus x1.5, champions and effects x1.25, level-ups 25% sooner, enemy units x0.85, enemy Nexus x0.8). Profiles that already chose a level or AI keep their choice.

## Art on phones (2026-12-04, polish thread)
- The fix for missing phone art (pictures imported as textures) was checked with an exported Android pack on desktop, not on a real phone; the exact reason 0.31's plain files did not show on Thomas's phone was not confirmed.

## Board tiles and keyword looks (2026-12-04)
- Rules text on board tiles is cut to two lines; longer text ends in "…" and needs a hover to read in full.
- Board tiles crop each card picture to a landscape strip around its upper middle; a few pictures with the subject low in the frame lose part of it. The full card shows on hover.
- Some keywords have no board look on purpose (ones that only act once, such as Last Breath, Attune, Herald, Omen); they show their icon only.
- Board pictures use the small art copy without mipmaps, so they can look slightly grainy when shrunk; same as the old board cards.

## Star power rework (2026-12-04)
- With all six stars at level 30 most champions beat Nightmare Ashen Road nearly every time in bot simulations, even at Normal power; Story is easier still. The adventure flow thread is raising enemy Nexus with run power and adding enemy node effects to balance this.
- Bot simulations do not use every star well (choices, timing), so a human player may find some stars stronger or weaker than the numbers say.

## Power pass (2026-12-04)
- Player powers, relics, items and cards are all stronger; enemies are unchanged here. Expect high win rates until the adventure flow thread's enemy node effects and Nexus growth land and are tuned.
- A few power and relic texts could not be matched by the pass and were left at their old numbers (listed by the script as SKIPPED).

## Phone fixes (2026-12-04, scrolling/boss HUD thread)
- The boss HUD fix is a likely cause, not a confirmed one: the HUD stayed on screen in every boss fight under xvfb at PC and phone sizes, so the camera hole and rounded corners of a real phone are the suspects. get_display_safe_area was not tested on a real phone; if part of the HUD is still hidden, Display > Screen edge space > Medium or Large adds room.
- Touch scrolling was tested with synthetic touch events under xvfb (tools/scroll_check.gd), not on a real phone.
- Playstyle categories, themes and skill levels for the bundled champions are hand-picked judgements (tools/champion_profiles.py), not measured; champions from other packs get a guessed playstyle and "intermediate" unless they set the fields.
- The "local" screenshot scenario errors (menus.local is null), a dev-tool issue only.

## Quenna on Nightmare Crown (2026-12-04)
- In bot runs Quenna still loses most Nightmare Crown runs at The Feast Lord (g1): at round 5 she often has a much bigger board and the boss is untouched, so the bot seems not to attack there. Not investigated further; may be an AI attack decision with Challenger/Vulnerable rather than a card problem.

## Second level-ups (2026-12-04)
- Eternus has no level-up by design (playing him wins), so he has no final form.
- With all six stars some final forms arrive in most Nightmare battles (star head starts count toward the same counters, for example Grask, Oriel, Brannoc, Hesper); in short Nightmare battles others rarely arrive (Sola, Tibbet, the twins, Tova). Watch these if second level-ups feel too common or too rare.

## Relic upgrades, Weekly Cache and world adventures (2026-12-04)
- Relic ranks scale only damage, heal, drain, stat, stack, forge, countdown, foresee and spell-mana numbers; card draw, mana gems and summon counts stay the same on purpose. Relics with nothing to scale get a start bonus (max Nexus, gold) instead. Ranked relics were not balanced with simulations yet.
- A relic's upgraded text is made by swapping its numbers; when one number means two things the text lists the changes instead ("Upgraded: 2 -> 3").
- World adventures reuse the existing adventures as chapters, so each chapter repeats its opening (power pick, one battle, support champion). Two of the four worlds use the adventures added in PR 58.
- The Weekly Cache counts finished adventure and mode runs only (not single battles or tournaments). Caches pile up to four; older ones open themselves (relic picks take the first choice).

## Bug sweep (2026-12-04, polish thread)
- The studio model reads base content only after a reload (main.reload_content sets studio.model.db = base_db) but was created with the full game content, so bundled pack entries show in the studio list only until the first save or reload. The pickers now list only what the model can read; making the studio see bundled packs throughout is a design choice left open.
- tools/monkey.gd presses buttons through their signals, so it does not test real touch or mouse input (tools/touch_check.gd does).

## Stop tiers, traders, journeys (2026-12-04)
- The bot simulators (tools/simulate_adventure.gd, the deterministic run test) leave traders without buying anything, so sims undersell traders.
- (Fixed 2026-12-05) Every bundled champion now has a hand-written story over the default legs, and packs load journeys.json. Champions made in the studio still use the default template text.
- Library events use pool-less rewards, so a library event's card choice draws from the adventure's default card pool.
- Burden items have no pictures; a damaged card shows the card's own art with the item's name.
## Worlds Beyond pack (2026-12-04)
- Mutations pick from Tough, Quick Attack, Overwhelm, Lifesteal, Regeneration, SpellShield and Challenger; a repeat roll of a keyword the unit already has is wasted.
- Kaiden's giant forms are champion cards outside the level chain: he levels when he shrinks back (his giant form has no level-up of its own).
- Iai only fires when the unit blocks, so Hayato depends on the enemy attacking; sims put him at 19/60, at the low end of mid-roster.
- Ottilie's seance ghosts are Ephemeral and go back to the grave when they vanish, so a dead ally can be counted again in "allies that died" (it reads as the same ghost haunting again).
- The pack's art is found art (old prints and paintings), so it looks different from the generated base art by design. Pack keywords have no icons yet (base keyword icons are only required for base keywords).

## Card power curve (2026-12-05)
- Enemies that play champion starting decks now get weaker foe copies (base:foe_starter_*) and the Enemy strength
  setting scales every enemy card, so lifting a player card no longer lifts those enemies in full.
- The curve weights are rough (tools/card_curve.py): cards built on champion resources (counters) or rare ops are scored
  with guesses, and a few strong synergy cards score far over the curve. Use sims for final balance.

## Battle juice (2026-12-05)
- Only one target per spell gets a bolt (the engine's cast record keeps the first pick of a multi-target spell); the other picks still flash when hit.
- Overwhelm spill and Impact have no strike of their own: their Nexus hit now lands with the blows, with no streak to the Nexus.
- Paying Toll from your own Nexus counts as Nexus damage, so it breaks a flawless victory.
- Feel (slow-motion length, shake strength, heartbeat strength) was tuned from recorded frames in software rendering, not yet on a real phone or with a mouse.

## Studio (2026-12-05, studio walkthrough)
- Fixed (second studio pass): trigger changes now fix words that no longer fit, relics/powers/items take pictures, custom
  keywords take icons, and long drop-downs have a Find box.
- After a trigger change the studio only offers "that unit" for effects aimed at groups of allies; other targets (enemies,
  your Nexus) are left as they are, and hand-written card text only has the trigger's name swapped.
- An exported studio pack installed beside the studio copy shows the same champions twice until one is disabled.


## Run recaps, cosmetics, Take back (2026-12-05)
- Best plays come from battle totals; they do not name the card that dealt the biggest hit.
- Runs finished before this change have no recap and are not in Battles > Runs.
- Take back is often unavailable against the AI: most of your moves pass priority and the enemy answers at once, and any
  draw or random result ends it. It is meant for a misclick, not for trying lines.
- Cosmetics come from one built-in list (assets/cosmetics/cosmetics.json); packs and the studio cannot add new ones yet.

## Release 0.34 (2026-12-05, polish thread)
- The APK is 87 MiB (about 91 MB). Card art is 63% of the pictures; another few hundred card pictures will need smaller phone pictures again (tools/android/stage_project.py MOBILE_WIDTH) or re-encoded music (22 MB of Ogg).
- On a 1280-wide window an adventure battle with several chips (enemy effect plus Din, Gambit, Season or Cadence) clips the rightmost chips and the seed; hover the chips that show for their details.
- tools/playtest.gd and the bug hunter run in the cloud with software rendering; nothing here was checked on a real phone or a Windows PC.
- The Godot test suite peaks at about 13 GB of memory in the cloud container (28258 checks); running it beside other Godot jobs gets it killed for lack of memory. Run it alone.

## Install warnings on Windows and Android (2026-12-05)
- The Windows exe is not code-signed, so SmartScreen ("Windows protected your PC") and browsers still warn on every
  new version; Smart App Control on fresh Windows 11 installs blocks it. Fixing that needs the Microsoft Store or a
  certificate (docs/SECURITY_WARNINGS.md lists the options and costs; Thomas decides).
- The Android signing key is committed to the public repository. Fine for sideloading, but it should become a
  private key (with v3 key rotation, so updates keep installing) before the app is registered for Google's
  developer verification (UK enforcement expected in 2027).
- The Android versionCode is fixed at 30 in export_presets.cfg; equal codes still install over each other, but a
  store listing would need it to rise with each release.

## Speed (2026-12-05, list speed thread)
- Sandbox Battle lab: its add lists fill when first opened (about 30-60 ms the first time a list opens).
- The first Codex visit still builds the reverse index (~180 ms of its ~380 ms on desktop); later visits are quick.
- Quests opens in ~100 ms; every battle move still rebuilds the whole battle screen (11-12 ms median on desktop,
  most of it making card widgets and the hand). Start-up is still mostly script compiling (~1 s on desktop).
- user://art_thumbs grows with every card picture seen (about 25-60 KB each); it is never pruned yet.
- Big card previews decode on a worker thread: the first time a card is hovered its picture can appear a frame or two late.
- The speed-ups were measured headless on a desktop CPU only; nobody has timed them on a phone yet.
- tests/run_tests.gd runs every test inside _initialize, so nodes queued for deletion are never freed: the run holds
  about 9-10 GB by the end (16 GB machines only just fit it). Anything that adds nodes per list row to off-screen
  UIs can get the run killed with no summary line (exit 137).

## Full-art lane cards (2026-12-05)
- The automatic picture cut (CardWidget.art_focus) is a heuristic: on museum pictures with a lot of paper margin or
  text, or busy scenes, it can pick a band without the face. There is no per-card override yet.
- Not felt on a real phone yet; checked at 1280x800 and the 1778x800 touch layout in screenshots only.

## Release 0.35 (2026-12-05, polish thread)
- The APK is 92.8 MB (88.5 MiB). Pictures are now about 60% of what can still be cut without it showing (cards are 240 px wide on
  phones, big previews are softer than on PC); the next large art batch should re-encode the music instead (23 MB of
  Ogg in the APK; needs ffmpeg in the build) or split art into a separate download.
- The Store .msix is built by release.yml but nobody has installed it from the Store yet (Thomas uploads it in Partner
  Center).
- As before, nothing here was checked on a real phone or a Windows PC: the playtests run in the cloud with software
  rendering.

## Full screen, map dragging, shop (2026-12-05, polish thread)
- Full screen itself could not be seen in the cloud: Xvfb has no window manager, so the window never really changes
  size there. The mode switch is checked (the game asks for borderless full screen on a new save) and the layout is
  checked by setting window sizes by hand (tools/window_check.gd). Not yet seen on a Windows PC.
- On start the window opens at 1280x800 for a moment before it goes full screen (the saved choice is only known once
  the profile is loaded).
- 4:3 and 5:4 screens show bars above and below, and screens wider than 2.4:1 show bars at the sides.
- Other screens than the battle keep the layout they were built with when the window changes shape while they are
  open; containers reflow, but anything sized once (a few fixed-width panels) only catches up on the next screen.
- The map's zoom and place are kept while the game runs, not saved with the adventure.
- Shop: with many wares (eight or nine) on a 1280 wide screen the cards are drawn at about two thirds size so the
  row fits; hover or long press shows the card large. The run panel (deck list, powers) is hidden in the shop when the
  wares need its width.


## Star powers and max-star difficulty (2026-12-05, star uniqueness thread)
- At level 30 with every star, base champions win 10/10 even on Nightmare: Crown of Ash (enemy strength "weaker"), on main before and after the star pass. Max-star Nightmares are close to auto-wins; the enemy scaling (enemy_scaling.stats_from_powers) needs a retune for that.
- Still weak at max stars on Nightmare Ashen Road (30 runs): Kaiden 2, Hoshi 3, Kessa 6, Ada 7, Agathe 7 (were as weak before the pass); Eternus 0/10 by design.

## Enemy blocks and Challenger picks (2026-12-05)
- The Easy AI still chump-blocks only when it is in danger, so a big attacker against a small enemy board often goes
  through; that is on purpose (Thomas wants to feel powerful). Normal and Hard block as before.
- The block pause only shows when Auto pass would otherwise resolve the fight at once; with a playable Fast spell
  you already see the blocks while you decide.

## Astralab court (2026-12-05)
- The .astrapack versions bend a few rules to fit Astralab's vocabulary: Casimir's final form buffs the unit it takes
  at Round Start (no "when you take a unit" trigger there), Thessilune's levelled forms deal their damage when you
  play a swap card, and level-ups count Astralab journal entries. Realmsworn keeps the original wording.
- astralab.win's own bot never casts Ilyth's Hatch or Star-Seed spell, so Ilyth loses most bot-vs-bot simulations
  there (1 of 20 vs Executioners). Not yet checked by hand in a game played by a person.

## Screens that fit (2026-12-05, polish thread)
- Checked at layout sizes in the cloud (Xvfb), with real touch and mouse events, not on a real phone: safe-area
  margins (camera holes) only exist on a device. If a button is still off screen on a phone, a screenshot and the
  phone model are needed.
- The sweep (tools/scroll_check.gd) reads labels, buttons and card text boxes. It cannot see text that a screen draws
  itself (map stop names, board tiles, keyword icons) or text hidden under another control.
- Card text that is too long for a small card shrinks to a floor size and is then cut; the sweep found none at reward
  and shop sizes, but support champion cards on a phone are small (scale about 0.8). Holding a finger on a card
  shows it large.
- Studio on a narrow window: a very wide form row now scrolls sideways instead of fitting. The studio's star and map
  boards keep their own drags, so a finger drag that starts on them does not scroll the form.
- The Large and Largest text sizes were not swept.

