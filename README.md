# Realmsworn

An original, offline roguelike card game with a no-code content studio. It was called "Path of Champions - Offline Edition" until 0.35 and was renamed so it carries no other company's names; all champions, cards, art and text are our own or freely licensed, and no Riot assets or card data are included.

**Version 0.21 - early prototype.** 0.1 passed its tests on the user's Windows PC (Godot 4.7.2) and was played. 0.2 to 0.21 pass all tests in Godot 4.7.2 on Linux in the build environment; 0.21 has not yet been played on Windows.

Font: Cinzel (c) The Cinzel Project Authors, SIL Open Font License 1.1 (assets/fonts/Cinzel-OFL.txt). All other visuals are drawn in code.

Music: 28 CC0 tracks from OpenGameArt by Joth, RandomMind, cynicmusic, nene, Umplix, Kistol, HydroGene, yd, Thimras, Spring Spring, CodeManu, CleytonKauffman, TAD, Emma_MA and qubodup. Full list with titles and sources: assets/music/CREDITS.md, and the in-game Credits screen (main menu, bottom right).

Sound effects: CC0 packs from OpenGameArt by Kenney, rubberduck, JaggedStone, StarNinjas, lentikula and untamedpixels (collection). List: assets/sfx/CREDITS.md and the Credits screen.

## Run (Windows)
Ready-made build: unzip `realmsworn-<version>-windows.zip` and run `Realmsworn.exe` (see "HOW TO RUN.txt" inside; no Godot needed).

From the project:
1. Download Godot 4 (standard build, 4.3 or newer; tested target 4.7.2).
2. Open Godot, Import, choose `project.godot`, press F5.

## Run (Android)
Install the APK from the releases folder (sideload; see ANDROID.md for the steps and the touch controls), or build it
with `tools/android/build_apk.sh`. GitHub Actions builds it on every pull request ("android-apk" artifact).

## Build the Windows .exe
- GitHub: Actions > Build Windows > Run workflow (it also runs on `v*` tags). The game folder is uploaded as an artifact, and a second job starts the .exe on a Windows runner with `--smoke-test`.
- Locally (Linux or Git Bash, needs Godot 4.7.2 and its export templates): `tools/windows/build_windows.sh <godot> build` writes `build/realmsworn-<version>-windows.zip`.
- In the Godot editor: Project > Export > Windows Desktop, then copy the `art` folder next to the .exe (art/ is not packed into the .pck).
- Check any build: `Realmsworn.console.exe --headless -- --smoke-test` must end with `0 failed`.

## Test
- Engine and screen: `run_tests.bat "C:\path\to\Godot_vX_console.exe"` (output saved to `test_output.txt`)
- Content: `python -m pytest tests` and `python tools/validate_content.py` (needs `pip install pytest jsonschema`)
- AI strength: `godot --headless --path . -s tools/ai_duel.gd -- hard normal 200` (two AI levels play each other)
- Adventure balance: `godot --headless --path . -s tools/simulate_adventure.gd -- 100 [adventure id] [level=30] [stars] [power=heroic|mythic]` (AI plays whole runs; `level=N` and `stars` add progression bonuses; add `-v` for loss details)
- Touch (dev): `xvfb-run -a godot --path . --audio-driver Dummy -s tools/touch_check.gd -- <out dir>` sends real touch events to a running game (long-press, tap, back gesture) and saves phone-size screenshots
- Screenshots (dev): `godot --path . -s tools/screenshot.gd -- map out.png` (scenarios: menu, cards, battle, victory, combat, champions, constellation, adventures, map, reward, shop, event, adventure_combat, studio, studio_rules, studio_stars, studio_map, roster, roster_stars, roster2, roster3, cards2, cards3, cards_rules, choice, adventure_pick, map_crown, boss_phase, support_pick, revive, relic_builds, quests, modes, random_map, draft, double_pick, sandbox, sandbox_battle, packs, astra_battle, astra_roster, astra_stars, oren_roster, frames, library, library_detail, hover, local, intro, tutorials, tutorial_battle, simulation, simulation_all, simulation_cards, simulation_live, deckbuilder, deckbuilder_edit, history, replay)

## Playing
- Champions & relics: see levels and rewards, equip relics, and open the constellation to spend fragments, crystals and gemstones on stars.
- Adventures: seven adventures from 1 to 5 stars, plus two Nightmare adventures; harder ones unlock after adventure wins. Pick one, press "Choose champion", then pick a champion. Bosses change at half Nexus. Support champion stops let another champion join your deck. Champion levels give revives (retry a lost battle) and rerolls (new reward choices). Click a glowing stop on the map. Battles, rewards, the shop, the healer and events follow. Your Nexus health carries between battles; losing a battle ends the run. The game saves after every step, including mid-battle, so "Save and quit" and "Continue" pick up where you left off.
- Modes (Adventure, Modes tab): random maps, a daily map (one attempt), a weekly map with enemy twists, boss rush, an endless road of ever harder floors, a draft mode (build the deck one pick at a time) and Twin Banners (two champions in one deck).
- Quests: daily and weekly quests, monthly challenges and achievements, all counted from finished adventures. Claim rewards on the Quests screen; they raise your legend level, which pays currencies.
- Studio: make your own cards, powers, relics, decks, battles and champions with forms and a visual rule builder (trigger, conditions, effects, limits). Base content is read-only; Duplicate makes an editable copy. Save pack writes user://packs/custom and loads it into the game; entries with problems are listed and left out. Playtest starts a battle with the selected card or battle. Export and Import move packs as one JSON file (imports are validated, never executed).
- Sandbox: a battle lab (pick any decks, starting hands, boards, mana, spell mana, Nexus health, powers and relics, AI style and level and seed, or play both sides yourself) and a separate sandbox profile with every champion, relic and star unlocked and unlimited currencies. In a sandbox battle the Tools drawer spawns cards, sets mana and Nexus health, levels champions, ends the round, clears boards, resets, replays the battle step by step and shows the full game state and pending effect queue. Nothing in the sandbox changes your normal progress.
- Packs: import Astralab .astrapack files (cards, keywords, art, deck lists, champions; see MODDING_GUIDE.md), install pack files, enable or disable packs, change load order, update (the old version is backed up), duplicate, export, back up, restore an earlier version and delete (a backup is kept). The side panel shows the load order and every problem or conflict. A saved adventure that needs a disabled pack is kept and continues once the pack is enabled again.
- Studio, Stars and Maps tabs: drag-and-drop editors for constellations and adventure maps. Drag a node to move it, double-click an empty spot (or press Add) to add one, and right-click another node (or turn Linking on and click it) to link it to the selected node. Constellations: prerequisites, unlock costs in any currency, effects (Nexus, gold, healing, relic slots, powers, cards, relics), star upgrades that replace an earlier star, and several variants per champion. Maps: battles, elites, bosses, shops, healers, events with options, card/power/relic/gold rewards, start stops, reward pools, and "Playtest from here", which starts the adventure at the chosen stop in the sandbox profile.
- Champions (all original characters and factions): Veyra (Crimson Reach, self-damage), Orla (Anvil Hold, equipment), Kael (The Pits, duels), Ysolde (Frostmere, frostbite and countdown landmarks), Tamsin (Gearhaven, spells and ticking charges), Corvin (Hollowfen, fallen allies and revival; unlocks after 1 adventure win), Nerra (Saltspire, elusive raiders and Nexus strikes; unlocks after 1 adventure win). Each has a level-up, a starter deck, unique cards, a signature relic and a six-star constellation.
- Tutorial: six short guided lessons, from playing a unit to a first full battle.
- Cards: the card library, with filters for cost, region, type, rarity, set and keyword, grouping and card sizes. Click a card for its details. The Deckbuilder tab makes your own decks (up to 3 copies of a card and 6 champions, aim for 40 cards), with a mana curve and deck codes to share; your decks can be played at once.
- Battles: Play local puts any two decks against each other, vs the bot (Easy, Normal, Hard and a style) or hotseat. Simulation has two bots play many seeded games and shows win rates, game length, Nexus damage and which cards won. History lists your finished battles (filter by deck, kind and result) and plays any of them back.
- In battle: Speed (slow to instant), Skip (the enemy's moves or the rest of a replay), FX (full, reduced, off) and Sound are in the top bar. Set battles are fixed fights; "The Keeper of Hours" uses equipment and landmarks.
- In battle: Undo and Redo in the top bar (in adventures only with the setting on), Auto pass under the ring, and hovering a card shows it enlarged with its keywords explained. Effects and music volume are in Settings. Music changes with the screen (menu, map, battle, boss, shop, healer, victory and defeat) and crossfades; adventures have regional map music.
- Green border: you can use it now. Blue: valid target. Gold: selected. Orange: attacking, blocking or marked.
- Equipment or targeted spell: click the card, then a blue target.
- The round ring on the right is the main action: Pass, End round, Attack, Block, Keep hand, Continue. Extra actions appear under it.
- Attack: click your units (or Select all), then press the ring (ATTACK). Challenger: after clicking it, click an enemy.
- Block: click your unit, then the attacker, then press the ring (BLOCK).
- Hover any card for full details and keyword text. The battle log opens from the Log button at the top.
