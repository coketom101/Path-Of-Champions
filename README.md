# Path of Champions - Offline Edition

Fan-made, offline roguelike card game. All current cards are original placeholders; no Riot assets or data are included.

**Status: early prototype (Phases 1-3 partial). The GDScript has not yet passed its tests in Godot** - the first run found a compile error; the fix awaits a re-run. Only the content validator and content tests have been executed.

## Run (Windows)
1. Download Godot 4 (standard build, 4.2 or newer) from godotengine.org.
2. Open Godot, Import, choose `project.godot`, press F5.

## Test
- Engine: `run_tests.bat "C:\path\to\Godot_vX_console.exe"` (output saved to `test_output.txt`)
- Content: `python -m pytest tests` and `python tools/validate_content.py` (needs `pip install pytest jsonschema`)

## Controls
Click cards to play, then click a target if asked. To attack, click your units, then Attack. For Challenger, click your unit then an enemy. To block, click your unit then the attacker, then Confirm blocks.
