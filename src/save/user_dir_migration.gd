# Carries save data over from the folder the game used before its rename (see src/game_info.gd).
# Godot's user:// was <data dir>/Godot/app_userdata/<old name>; it is now <data dir>/Realmsworn
# (project.godot use_custom_user_dir). On Android user:// is the app's own folder and never moved,
# so the old folder is simply not found there. The old folder is copied, never deleted.
const GameInfo = preload("res://src/game_info.gd")
const MARKER = "moved_from_old_name.txt"

# Absolute path of the pre-rename save folder on this computer.
static func old_dir() -> String:
	return OS.get_data_dir().path_join("Godot").path_join("app_userdata").path_join(GameInfo.OLD_USER_DIR_NAME)

# Copies old_root into new_root once. Skips when the new folder already holds profiles (the player has
# started the renamed game) or the marker says it was done. Returns the number of files copied.
static func migrate(old_root: String, new_root: String) -> int:
	if not DirAccess.dir_exists_absolute(old_root):
		return 0
	if FileAccess.file_exists(new_root.path_join(MARKER)):
		return 0
	if DirAccess.dir_exists_absolute(new_root.path_join("profiles")):
		return 0
	DirAccess.make_dir_recursive_absolute(new_root)
	var copied = _copy_tree(old_root, new_root)
	var f = FileAccess.open(new_root.path_join(MARKER), FileAccess.WRITE)
	if f != null:
		f.store_line("Save data copied from %s (%d files). The old folder was left as it was." % [old_root, copied])
	return copied

static func _copy_tree(src: String, dst: String) -> int:
	var count = 0
	var dir = DirAccess.open(src)
	if dir == null:
		return 0
	DirAccess.make_dir_recursive_absolute(dst)
	for name in dir.get_directories():
		count += _copy_tree(src.path_join(name), dst.path_join(name))
	for name in dir.get_files():
		var to = dst.path_join(name)
		if FileAccess.file_exists(to):
			continue
		if DirAccess.copy_absolute(src.path_join(name), to) == OK:
			count += 1
	return count
