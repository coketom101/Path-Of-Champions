extends SceneTree
# Dev tool: converts an Astralab pack into one of our packs.
# godot --headless --path . -s tools/import_astralab.gd -- <pack.astrapack> <packs folder> [deck list .txt]
const CardDB = preload("res://src/engine/card_db.gd")
const Importer = preload("res://src/packs/astralab_import.gd")

func _initialize():
	var args = OS.get_cmdline_user_args()
	if args.size() < 2:
		print("usage: -- <pack.astrapack> <packs folder> [deck.txt]")
		quit(1)
		return
	var db = CardDB.new()
	db.load_pack("res://content/base")
	var imp = Importer.new(db)
	var deck = FileAccess.get_file_as_string(args[2]) if args.size() > 2 else ""
	var result = imp.convert(imp.read(args[0]), deck)
	if result.has("error"):
		print("Error: ", result["error"])
		quit(1)
		return
	var done = imp.install(result, args[1], true)
	print("%s -> %s/%s" % [args[0], args[1], result["id"]])
	for kind in result["content"]:
		print("  %s: %d" % [kind, result["content"][kind].size()])
	print("  images: %d" % result["images"].size())
	for line in result["report"]:
		print("  - ", line)
	quit(0 if done["ok"] else 1)
