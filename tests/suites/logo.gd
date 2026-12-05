extends "res://tests/suite.gd"
# The Realmsworn logo (2026-12-05, Thomas chose the "Realm Card" design): one emblem and one wordmark drawn by
# tools/art/logo/make_logo.py, used for the window/exe icon, the Android launcher icons, the MSIX tiles and the
# main-menu title.
const GameInfo = preload("res://src/game_info.gd")

const FILES = ["res://assets/icon.png", "res://assets/icon.ico", "res://assets/logo/wordmark.png",
	"res://assets/logo/emblem_512.png", "res://assets/logo/emblem_small_128.png",
	"res://assets/logo/android/main_192.png", "res://assets/logo/android/adaptive_fg_432.png",
	"res://assets/logo/android/adaptive_bg_432.png", "res://assets/logo/android/adaptive_mono_432.png"]

func _size(path):
	var img = Image.new()
	if img.load_png_from_buffer(FileAccess.get_file_as_bytes(path)) != OK:
		return Vector2i.ZERO
	return img.get_size()

func test_logo_files_and_sizes():
	for path in FILES:
		check(FileAccess.file_exists(path), "logo file " + path)
	check(_size("res://assets/icon.png") == Vector2i(256, 256), "project icon 256")
	check(_size("res://assets/logo/android/main_192.png") == Vector2i(192, 192), "launcher 192")
	for layer in ["fg", "bg", "mono"]:
		check(_size("res://assets/logo/android/adaptive_%s_432.png" % layer) == Vector2i(432, 432), "adaptive " + layer)
	var ico = FileAccess.get_file_as_bytes("res://assets/icon.ico")
	check(ico.size() > 6 and ico[2] == 1 and ico.decode_u16(4) >= 6, "icon.ico holds several sizes")
	completed = true

func test_presets_use_the_logo():
	var presets = FileAccess.get_file_as_string("res://export_presets.cfg")
	check(presets.contains('application/icon="res://assets/icon.ico"'), "Windows exe icon")
	check(str(ProjectSettings.get_setting("application/config/icon")) == "res://assets/icon.png", "window icon")
	for key in ["main_192x192", "adaptive_foreground_432x432", "adaptive_background_432x432", "adaptive_monochrome_432x432"]:
		var at = presets.find("launcher_icons/%s=\"" % key)
		check(at >= 0, "Android launcher icon " + key)
		if at >= 0:
			var path = presets.substr(at).get_slice("\"", 1)
			check(FileAccess.file_exists(path), key + " file exists: " + path)
	completed = true

func test_main_menu_shows_the_wordmark():
	var ui = make_ui(5)
	ui.show_menu()
	var screen: Node = ui
	var found = screen.find_child("TitleLogo", true, false)
	check(found != null, "menu has a title")
	check(found is TextureRect and found.texture != null, "title is the wordmark picture")
	if found is TextureRect:
		check(found.tooltip_text == GameInfo.NAME, "wordmark named " + GameInfo.NAME)
		check(found.custom_minimum_size.y > 60, "wordmark is title-sized")
	completed = true
