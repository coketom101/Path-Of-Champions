extends "res://tests/suite.gd"
# Phone art (2026-12-04): 0.31's APK packed the pictures as plain files and Thomas's phone showed no art. The APK now
# imports them as textures (tools/android/stage_project.py), so ArtFolder must find and load imported pictures too.
const ArtFolder = preload("res://src/content/art_folder.gd")
const CardWidget = preload("res://src/ui/card_widget.gd")

const PACK_PICTURE = "res://content/packs/astra_rev/images/rev_architect.webp"   # an imported texture

func test_imported_pictures_are_found_and_loaded():
	check(ArtFolder.is_imported(PACK_PICTURE), "a pack picture is an imported texture")
	check(not ArtFolder.is_imported("res://art/cards/base--brute.jpg"), "a plain art file is not")
	check(not ArtFolder.is_imported("res://art/cards/no_such_picture.png"), "a missing file is not")
	var img = ArtFolder._imported_image(PACK_PICTURE)
	check(img is Image and img.get_width() > 0 and not img.is_compressed(), "the texture's picture can be read back")
	var tex = CardWidget.texture(PACK_PICTURE)
	check(tex is Texture2D, "CardWidget.texture gives a texture, never an Image")
	CardWidget.clear_art_cache()
	var small = CardWidget.card_texture(PACK_PICTURE, 140)
	check(small is Texture2D and small.get_width() <= CardWidget.SMALL_ART_WIDTH, "a small card copy is made from it")
	completed = true

func test_imported_pictures_count_once():
	var dir = "user://phone_art_test/cards"
	DirAccess.make_dir_recursive_absolute(dir)
	for f in ["base--a.png", "base--a.png.import", "base--b.webp.import", "base--c.jpg.remap", "notes.txt", "notes.txt.import"]:
		var fa = FileAccess.open(dir.path_join(f), FileAccess.WRITE)
		fa.store_string("x")
		fa.close()
	var names = ArtFolder.picture_files(dir)
	check(names == ["base--a.png", "base--b.webp", "base--c.jpg"], str(names))
	for f in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(f))
	DirAccess.remove_absolute(dir)
	DirAccess.remove_absolute("user://phone_art_test")
	completed = true
