extends RefCounted
# The Weekly Cache screen (main menu > CACHE): this week's embers and tiers, the caches sealed at the end of past
# weeks waiting to be opened, and relic picks from opened caches. The rules live in src/progression/vault.gd.
const UITheme = preload("res://src/ui/ui_theme.gd")

var ui
var menus
var last_opened = {}   # what the last Open paid (shown once, read by tests)

func _init(main_ui, menu_screens):
	ui = main_ui
	menus = menu_screens

func show():
	var v = ui.vault()
	var now = ui.local_now()
	v.refresh(now)
	ui.save_profile()
	var rules = v.rules()
	ui.screen = "cache"
	var page = menus._header(str(rules.get("name", "Weekly Cache")))
	var scroll = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	page.add_child(scroll)
	var box = VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 10)
	scroll.add_child(box)
	ui._add_label(box, "Your cache fills with embers as you play adventures and modes this week. When the week turns over it is sealed with every tier you reached, and waits here for you to open it.", 15, UITheme.DIM)
	# picks waiting from opened caches come first
	for i in range(min(1, v.pending().size())):
		_relic_pick(box, v, v.pending()[0])
	if not last_opened.is_empty():
		ui._add_label(box, "Opened: " + _bundle(last_opened.get("currencies", {})) + ".", 16, UITheme.GOLD_BRIGHT)
	# sealed caches
	box.add_child(UITheme.SectionTitle.new("Sealed caches", str(v.sealed().size())))
	if v.sealed().is_empty():
		ui._add_label(box, "Nothing waiting. This week's cache is sealed in %s." % menus._duration(v.seconds_left(now)), 14, UITheme.FAINT)
	for i in range(v.sealed().size()):
		var e = v.sealed()[i]
		var row = HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		box.add_child(row)
		ui._add_label(row, "%s  -  tier %d  (%d embers)" % [v.week_label(e["week"]).capitalize(), int(e["tier"]), int(e["points"])], 15)
		var c = v.contents(int(e["tier"]))
		var what = _bundle(c["currencies"])
		if not c["relic_choices"].is_empty():
			what += ", %d relic pick%s" % [c["relic_choices"].size(), "" if c["relic_choices"].size() == 1 else "s"]
		var l = ui._add_label(row, what, 13, UITheme.DIM)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var b = ui._add_button(row, "Open", _on_open.bind(i))
		b.name = "Open%d" % i
		UITheme.primary(b)
	# this week
	box.add_child(UITheme.SectionTitle.new("This week", "%d embers" % v.points()))
	var tiers = rules["tiers"]
	var bar = ProgressBar.new()
	bar.custom_minimum_size = Vector2(0, 18)
	bar.show_percentage = false
	bar.max_value = max(1, int(tiers[-1]["points"])) if not tiers.is_empty() else 1
	bar.value = v.points()
	box.add_child(bar)
	var next = v.to_next()
	ui._add_label(box, ("%d embers to tier %d." % [next, v.tier() + 1]) if next > 0 else "Every tier reached this week!", 14, UITheme.GOLD)
	for i in range(tiers.size()):
		var t = tiers[i]
		var reached = v.points() >= int(t["points"])
		var line = "Tier %d  (%d embers):  %s" % [i + 1, int(t["points"]), _bundle(t.get("rewards", {}))]
		if typeof(t.get("relic_choice")) == TYPE_DICTIONARY:
			line += ", choose 1 of %d %s+ relics" % [int(t["relic_choice"].get("count", 3)), str(t["relic_choice"].get("min_rarity", "common"))]
		ui._add_label(box, ("[x] " if reached else "[  ] ") + line, 14, UITheme.TEXT if reached else UITheme.DIM)
	var how = []
	for k in rules["points"]:
		how.append("%s %d" % [str(k).replace("_", " ").replace(" won", " won:"), int(rules["points"][k])])
	ui._add_label(box, "Embers: " + ", ".join(PackedStringArray(how)) + ".", 13, UITheme.FAINT)
	ui.render_count += 1

func _relic_pick(box, v, options):
	box.add_child(UITheme.SectionTitle.new("Choose a relic", "%d waiting" % v.pending().size()))
	var row = HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 22)
	box.add_child(row)
	for i in range(options.size()):
		var id = options[i]
		var info = ui.adventure_ui.power_info(id) if ui.adventure_ui != null else {"id": id, "name": id, "kind": "spell", "type": "power", "text": ""}
		var face = ui._card_widget(row, info, "playable", Vector2(170, 238), false, _on_pick.bind(i), ui.db.relics[id]["text"])
		face.name = "RelicPick%d" % i
		if ui.progression.owned(id) > 0:
			face.tooltip_text = "You own this relic: it would turn into " + _bundle(ui.progression.duplicate_value(id)) + "."

func _on_open(i):
	ui.sfx("reward")
	last_opened = ui.vault().open_sealed(i)
	ui.save_profile()
	show()

func _on_pick(i):
	ui.sfx("reward")
	var got = ui.vault().choose_relic(i)
	ui.message = "" if got == null or got.is_empty() else "Already owned: converted into " + _bundle(got) + "."
	ui.save_profile()
	show()

static func _bundle(b):
	var parts = []
	for k in b:
		parts.append("%d %s" % [int(b[k]), str(k).replace("_", " ")])
	return ", ".join(PackedStringArray(parts)) if not parts.is_empty() else "nothing"
