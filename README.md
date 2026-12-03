# Path of Champions - Offline Edition

Fan-made, offline roguelike card game. All current cards are original placeholders; no Riot assets or card data are included.

**Version 0.2 - early prototype.** 0.1 passed its tests on Godot 4.7.2 (Windows) and was played. **0.2 has not yet been run in Godot**: only the content checks and Python tests have been executed on it.

## Run (Windows)
1. Download Godot 4 (standard build, 4.3 or newer; tested target 4.7.2).
2. Open Godot, Import, choose `project.godot`, press F5.

## Test
- Engine and screen: `run_tests.bat "C:\path\to\Godot_vX_console.exe"` (output saved to `test_output.txt`)
- Content: `python -m pytest tests` and `python tools/validate_content.py` (needs `pip install pytest jsonschema`)

## Playing
- Pick a battle in the menu. "The Keeper of Hours" uses equipment and landmarks.
- Green border: you can use it now. Blue: valid target. Gold: selected. Orange: attacking, blocking or marked.
- Equipment or targeted spell: click the card, then a blue target.
- Attack: click your units (or Select all attackers), then Attack. Challenger: after clicking it, click an enemy.
- Block: click your unit, then the attacker, then Confirm blocks.
- Hover any card for full details and keyword text. The combat log is on the right.
