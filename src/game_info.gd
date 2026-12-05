# The game's name in one place. project.godot (config/name, custom_user_dir_name) and the export presets
# must say the same (tests/suites/game_name.gd checks). Renamed from "Path of Champions - Offline Edition"
# to Realmsworn on 2026-12-05 so the game no longer carries another company's mode name.
const NAME = "Realmsworn"
const TAGLINE = "ROGUELIKE CARD ADVENTURES"
# Save folder used before the rename (Godot's default user:// for the old config/name). UserDirMigration
# copies it into the new folder once, so old saves, settings and packs carry over.
const OLD_USER_DIR_NAME = "Path of Champions - Offline Edition"
