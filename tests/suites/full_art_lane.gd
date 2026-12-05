extends "res://tests/suite.gd"
# Fighting units as wide full-art cards (CardWidget.wide): units in the back rows are small cards, a unit in the
# battle lane becomes a wide landscape card with every keyword, status and item icon, a champion's level pips and
# a picture cut around its subject (CardWidget.art_focus). Thomas asked for it on 2026-12-05 (like LoR's lanes,
# in our own frame).
const CardWidget = preload("res://src/ui/card_widget.gd")

func _lane_ui(tag):
	var ui = runner.make_studio_ui(tag)
	ui.start_game("base:enc_hours", 7)
	ui._on_confirm_mulligan()
	var gm = ui.game
	for p in range(2):
		gm.players[p]["board"].clear()
		gm.players[p]["landmarks"].clear()
	gm.phase = "main"
	gm.stack.clear()
	gm.priority = 0
	gm.players[0]["attack_token"] = true
	return ui

func test_lane_units_are_wide_full_art_cards():
	var ui = _lane_ui("wide")
	var gm = ui.game
	var a = runner.put(gm, 0, "base:veyra_2")
	var stay = runner.put(gm, 0, "base:recruit")
	var foe = runner.put(gm, 1, "base:troll")
	ui._refresh()
	var ws = ui.unit_widgets[stay["uid"]]
	check(ws.tile and not ws.wide and ws.size == ui.BOARD_CARD, "a unit in the back row is a small card")
	ui.attack_group = {a["uid"]: foe["uid"]}
	ui._refresh()
	var wa = ui.unit_widgets[a["uid"]]
	var wf = ui.unit_widgets[foe["uid"]]
	check(wa.wide and wf.wide, "the attacker and the unit it challenges are wide cards")
	check(wa.size == ui.LANE_CARD and wa.size.x > wa.size.y * 1.4, "a lane card is landscape: %s" % str(wa.size))
	check(not ui.unit_widgets[stay["uid"]].wide, "the unit left behind stays small")
	check(wa.info.get("level", 0) == 2, "the levelled champion knows its level")
	check(wa.stats_top() and not wf.stats_top(), "stats face the centre line on both sides")
	var f = wa.tile_frame()
	check(f.size.y > wa.size.y * 0.75, "the picture takes most of the card's height")
	check(wa.tile_text_lines() == 0, "no rules text over the picture by default")
	CardWidget.lane_text = true
	check(wa.tile_text_lines() == 2, "the setting adds two lines of rules text")
	CardWidget.lane_text = false
	ui.profile["settings"]["lane_text"] = true
	ui.apply_settings()
	check(CardWidget.lane_text, "settings lane_text turns it on")
	ui.profile["settings"]["lane_text"] = false
	ui.apply_settings()
	check(not CardWidget.lane_text, "and off")
	completed = true

func test_lane_cards_keep_their_height_when_many_fight():
	var ui = _lane_ui("many")
	for n in range(1, 7):
		var sz = ui.lane_card_size(n)
		check(sz.x * n + ui.LANE_GAP * (n - 1) <= ui._table_w(), "%d pairs fit across the table" % n)
		check(sz.y == ui.LANE_CARD.y, "%d pairs: the cards keep their height (%s)" % [n, str(sz)])
	check(ui.lane_card_size(2) == ui.LANE_CARD, "two pairs get the full width")
	check(ui.lane_card_size(6).x < ui.LANE_CARD.x, "six pairs are narrower")
	completed = true

func test_wide_card_shows_every_icon():
	var w = CardWidget.new()
	w.size = Vector2(240, 148)
	var ids = ["challenger", "tough", "overwhelm", "lifesteal", "regeneration", "scout", "barrier", "spellshield", "quick_attack"]
	w.setup({"name": "Test", "kind": "unit", "type": "unit", "power": 3, "health": 3, "tile": true, "full_art": true,
		"keyword_ids": ids, "keywords": [], "fx_status": ["frostbite", "stun", "silence"]}, "none", true)
	var e = w.icon_entries()
	check(e.size() == ids.size() + 3, "keywords and statuses are icons: %d" % e.size())
	check(e[ids.size()]["kind"] == "status" and e[ids.size()]["id"] == "frostbite", "statuses come after the keywords")
	var s = w.tile_scale()
	check(w.tile_icon_room(s) >= e.size(), "the wide card has room for all %d icons (%d)" % [e.size(), w.tile_icon_room(s)])
	var shown = w.icons_shown(e.size(), w.tile_icon_room(s), w.size.x - 6.0 * s, 0.0, CardWidget.ICON_SIZE_MIN * s, 2.5 * s, s)
	check(shown == e.size(), "at the smallest icon size every icon shows: %d" % shown)
	w.free()
	var small = CardWidget.new()
	small.size = Vector2(112, 116)
	small.setup({"name": "Test", "kind": "unit", "type": "unit", "power": 3, "health": 3, "tile": true, "keyword_ids": ids, "keywords": []}, "none", true)
	check(not small.wide and small.tile_icon_room(small.tile_scale()) == 3, "a small card shows three icons, then +n")
	small.free()
	completed = true

func test_champion_levels():
	var ui = _lane_ui("levels")
	check(ui.champion_level("base:veyra") == 1 and ui.champion_level("base:veyra_2") == 2 and ui.champion_level("base:veyra_3") == 3, "Veyra's forms are levels 1-3")
	check(ui.champion_level("base:recruit") == 1, "a follower is level 1")
	check(ui.champion_level("base:kael_3") == 3, "a branching champion's final form is level 3")
	completed = true

func test_ghosts_look_like_the_tile_they_were():
	var ui = _lane_ui("ghost")
	var wide = ui._fx_card("base:recruit", Vector2(256, 158))   # a lane card under a hover scale
	check(wide.tile and wide.wide, "a unit that died in the lane fades as a wide card")
	var small = ui._fx_card("base:recruit", ui.BOARD_CARD)
	check(small.tile and not small.wide, "one from a back row as a small card")
	var hand = ui._fx_card("base:recruit", Vector2(168, 236))
	check(not hand.tile, "a card shown big stays a full card")
	for w in [wide, small, hand]:
		w.free()
	completed = true

func test_picture_focus():
	# a plain picture with something to see low down: the cut moves down to it
	var img = Image.create(64, 128, false, Image.FORMAT_RGB8)
	img.fill(Color(0.2, 0.2, 0.25))
	for y in range(92, 120):
		for x in range(16, 48):
			img.set_pixel(x, y, Color(1.0, 0.6, 0.1) if (x + y) % 3 == 0 else Color(0.1, 0.9, 0.4))
	var t = CardWidget.focus_thumb(img)
	check(t != null and t.get_width() == CardWidget.FOCUS_W, "a tiny copy is made")
	var rows = CardWidget.focus_rows(t)
	check(rows.size() == t.get_height(), "one score per row")
	var low = CardWidget.focus_from_rows(rows, 0.3)
	check(low > 0.6, "the cut finds the subject near the bottom: %.2f" % low)
	# a flat picture keeps the default: heads sit high
	var flat = Image.create(64, 128, false, Image.FORMAT_RGB8)
	flat.fill(Color(0.4, 0.3, 0.3))
	var even = CardWidget.focus_from_rows(CardWidget.focus_rows(CardWidget.focus_thumb(flat)), 0.3)
	check(abs(even - CardWidget.FOCUS_DEFAULT) < 0.08, "nothing to see: the cut stays near the top (%.2f)" % even)
	check(CardWidget.focus_from_rows(rows, 1.2) == 0.5, "an area taller than the picture has nothing to choose")
	# real card art: worked out once, the same answer every time
	CardWidget.clear_art_cache()
	var f = ""
	for id in db.cards:
		if db.art_file(id).ends_with(".jpg"):
			f = db.art_file(id)
			break
	var tex = CardWidget.card_texture(f, 112)
	var a = CardWidget.art_focus(f, tex, 1.6)
	check(a >= 0.0 and a <= 1.0, "a real picture gets a focus: %.2f" % a)
	check(CardWidget.art_focus(f, tex, 1.6) == a, "cached")
	CardWidget.clear_art_cache()
	completed = true

func test_long_names_are_cut_cleanly():
	var font = ThemeDB.fallback_font
	var cut = CardWidget._fit_text(font, "Unbelievablylongsinglewordname", 60, 12, 1)
	check(cut.ends_with("…") and font.get_string_size(cut, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x <= 60, "one long word is cut by letters: %s" % cut)
	completed = true
