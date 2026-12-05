extends "res://tests/suite.gd"
# The rename to Realmsworn (2026-12-05): the name lives in src/game_info.gd and must match the project
# settings and export presets; saves from the old folder are copied once and never deleted.
const GameInfo = preload("res://src/game_info.gd")
const UserDirMigration = preload("res://src/save/user_dir_migration.gd")

func test_name_matches_project_and_presets():
	check(str(ProjectSettings.get_setting("application/config/name")) == GameInfo.NAME, "config/name is " + GameInfo.NAME)
	check(ProjectSettings.get_setting("application/config/use_custom_user_dir") == true, "own save folder")
	check(str(ProjectSettings.get_setting("application/config/custom_user_dir_name")) == GameInfo.NAME, "save folder named " + GameInfo.NAME)
	var presets = FileAccess.get_file_as_string("res://export_presets.cfg")
	check(presets.contains('product_name="%s"' % GameInfo.NAME), "Windows product name")
	check(presets.contains('export_path="build/windows/%s.exe"' % GameInfo.NAME), "Windows exe name")
	check(presets.contains('package/name="%s"' % GameInfo.NAME), "Android app label")
	# The package id and key stay, so new APKs install over old ones and keep the saves.
	check(presets.contains('package/unique_name="com.pathofchampions.offline"'), "Android package id unchanged")
	check(not presets.to_lower().contains("path of champions"), "no old name in the presets")
	check(UserDirMigration.old_dir().ends_with("Godot/app_userdata/" + GameInfo.OLD_USER_DIR_NAME), "old folder: " + UserDirMigration.old_dir())
	completed = true

func _write(path, text):
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var f = FileAccess.open(path, FileAccess.WRITE)
	f.store_string(text)
	f.close()

func _wipe(path):
	var dir = DirAccess.open(path)
	if dir == null:
		return
	for d in dir.get_directories():
		_wipe(path.path_join(d))
	for f in dir.get_files():
		DirAccess.remove_absolute(path.path_join(f))
	DirAccess.remove_absolute(path)

func test_old_saves_are_copied_once():
	var base = ProjectSettings.globalize_path("user://rename_test")
	_wipe(base)
	var old_root = base.path_join("old")
	var new_root = base.path_join("new")
	_write(old_root.path_join("profiles/player.json"), '{"wins": 7}')
	_write(old_root.path_join("packs/custom/pack.json"), '{"id": "custom"}')
	_write(old_root.path_join("settings.json"), "{}")
	check(UserDirMigration.migrate(base.path_join("missing"), new_root) == 0, "no old folder: nothing to do")
	check(UserDirMigration.migrate(old_root, new_root) == 3, "three files copied")
	check(FileAccess.get_file_as_string(new_root.path_join("profiles/player.json")) == '{"wins": 7}', "profile carried over")
	check(FileAccess.file_exists(new_root.path_join("packs/custom/pack.json")), "custom pack carried over")
	check(FileAccess.file_exists(old_root.path_join("profiles/player.json")), "old folder left in place")
	check(FileAccess.file_exists(new_root.path_join(UserDirMigration.MARKER)), "marker written")
	# Second start: new progress is never overwritten.
	_write(new_root.path_join("profiles/player.json"), '{"wins": 9}')
	check(UserDirMigration.migrate(old_root, new_root) == 0, "copies only once")
	check(FileAccess.get_file_as_string(new_root.path_join("profiles/player.json")) == '{"wins": 9}', "newer save kept")
	# A player who already started the renamed game (profiles there, no marker) is left alone too.
	var fresh = base.path_join("fresh")
	_write(fresh.path_join("profiles/player.json"), '{"wins": 1}')
	check(UserDirMigration.migrate(old_root, fresh) == 0, "existing new saves win")
	check(FileAccess.get_file_as_string(fresh.path_join("profiles/player.json")) == '{"wins": 1}', "untouched")
	_wipe(base)
	completed = true
