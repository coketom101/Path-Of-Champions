# Path of Champions - Offline Edition

Fan-made, offline roguelike card game. All current cards are original placeholders; no Riot assets or card data are included.

**Version 0.7 - early prototype.** 0.1 passed its tests on the user's Windows PC (Godot 4.7.2) and was played. 0.2 to 0.7 pass all tests in Godot 4.7.2 on Linux in the build environment; 0.7 has not yet been played on Windows.

## Run (Windows)
1. Download Godot 4 (standard build, 4.3 or newer; tested target 4.7.2).
2. Open Godot, Import, choose `project.godot`, press F5.

## Test
- Engine and screen: `run_tests.bat "C:\path\to\Godot_vX_console.exe"` (output saved to `test_output.txt`)
- Content: `python -m pytest tests` and `python tools/validate_content.py` (needs `pip install pytest jsonschema`)
- Adventure balance: `godot --headless --path . -s tools/simulate_adventure.gd -- 100` (AI plays whole runs; add `-v` for loss details)
- Screenshots (dev): `godot --path . -s tools/screenshot.gd -- map out.png` (scenarios: menu, combat, map, reward, shop, event, adventure_combat)

## Playing
- Champions & relics: see levels and rewards, equip relics, and open the constellation to spend fragments, crystals and gemstones on stars.
- Adventures: Start adventure, then pick a champion. Click a stop with a green border on the map. Battles, rewards, the shop, the healer and events follow. Your Nexus health carries between battles; losing a battle ends the run. The game saves after every step, including mid-battle, so "Save and quit" and "Continue" pick up where you left off.
- Single battles: pick a battle in the menu. "The Keeper of Hours" uses equipment and landmarks.
- Green border: you can use it now. Blue: valid target. Gold: selected. Orange: attacking, blocking or marked.
- Equipment or targeted spell: click the card, then a blue target.
- Attack: click your units (or Select all attackers), then Attack. Challenger: after clicking it, click an enemy.
- Block: click your unit, then the attacker, then Confirm blocks.
- Hover any card for full details and keyword text. The combat log is on the right.
