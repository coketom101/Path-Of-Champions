extends "res://tests/suite.gd"
# Board tiles and keyword looks: units on the battle board show their picture in a landscape tile with stats on the
# edge facing the centre line, and each keyword or status shows its own look (src/ui/keyword_fx.gd).
const KeywordFx = preload("res://src/ui/keyword_fx.gd")
const CardWidget = preload("res://src/ui/card_widget.gd")

func test_keyword_fx_styles():
	var old = KeywordFx.level
	KeywordFx.level = "full"
	check(KeywordFx.styles_for(["elusive"]) == ["mist"], "Elusive shows mist")
	check(KeywordFx.styles_for(["tough"]) == ["gilded"], "Tough shows a gold rim")
	check(KeywordFx.styles_for(["base:barrier"]) == ["bubble"], "ids with the base pack prefix work")
	check(KeywordFx.styles_for(["tough", "elusive", "challenger"]) == ["mist", "gilded", "reticle"], "looks come in drawing order: washes, rims, then marks on top")
	check(KeywordFx.styles_for(["immobile", "cant_block"]) == ["chains"], "two keywords with one look show it once")
	check(KeywordFx.styles_for([], ["frostbite", "stun", "silence"]) == ["frost", "hush", "daze"], "statuses have looks too")
	check(KeywordFx.styles_for(["last_breath", "attune"]).is_empty(), "keywords with no look show only their icon")
	check(KeywordFx.styles_for(["mypack:shiny"], [], {"mypack:shiny": "halo"}) == ["halo"], "a pack keyword can pick a look")
	check(KeywordFx.styles_for(["mypack:shiny"], [], {"mypack:shiny": "no_such_look"}).is_empty(), "an unknown look is ignored")
	KeywordFx.learn({"mypack:glow": {"board_fx": "spectral"}, "mypack:plain": {}})
	check(KeywordFx.extra == {"mypack:glow": "spectral"}, "learn() reads board_fx from keyword data")
	check(KeywordFx.styles_for(["mypack:glow"]) == ["spectral"], "learned looks are used")
	KeywordFx.learn({})
	# every look has a layer and is drawn in some order, and every mapped keyword exists
	for style in KeywordFx.LOOKS:
		check(KeywordFx.LOOKS[style][0] in KeywordFx.LAYERS, "%s has a known layer" % style)
		check(KeywordFx.ORDER.has(style), "%s has a place in the drawing order" % style)
	for kw in KeywordFx.STYLES:
		check(db.keywords.has(kw) or db.keywords.has("base:" + kw), "keyword %s exists" % kw)
		check(KeywordFx.LOOKS.has(KeywordFx.STYLES[kw]), "keyword %s maps to a real look" % kw)
	# the effects setting
	check(KeywordFx.animated(["mist"]) and not KeywordFx.animated(["stone"]), "mist moves, a stone rim does not")
	KeywordFx.level = "reduced"
	check(not KeywordFx.animated(["mist"]) and KeywordFx.styles_for(["elusive"]) == ["mist"], "reduced: looks stay but hold still")
	KeywordFx.level = "off"
	check(KeywordFx.styles_for(["elusive", "tough"]).is_empty(), "off: no looks")
	KeywordFx.level = old
	completed = true

# Stands in for a CanvasItem: counts the draw calls and checks every point is a real number.
class Pen:
	var calls = 0
	var bad = 0
	func _pts(list):
		calls += 1
		for p in list:
			if not (is_finite(p.x) and is_finite(p.y)):
				bad += 1
	func draw_rect(r, _c, _f = true, _w = -1.0): _pts([r.position, r.end])
	func draw_circle(c, _r, _col, _f = true, _w = -1.0, _aa = false): _pts([c])
	func draw_line(a, b, _c, _w = -1.0, _aa = false): _pts([a, b])
	func draw_arc(c, _r, _a, _b, _n, _col, _w = -1.0, _aa = false): _pts([c])
	func draw_polyline(p, _c, _w = -1.0, _aa = false): _pts(p)
	func draw_polyline_colors(p, _c, _w = -1.0, _aa = false): _pts(p)
	func draw_colored_polygon(p, _c, _uv = null, _t = null): _pts(p)
	func draw_style_box(_b, r): _pts([r.position, r.end])

func test_keyword_fx_draws_every_look():
	# Every look draws something, with real numbers, on a tile, with the effects setting full and reduced.
	var old = KeywordFx.level
	for lvl in ["full", "reduced"]:
		KeywordFx.level = lvl
		var w = CardWidget.new()
		w.size = Vector2(148, 126)
		w.setup({"id": "base:recruit", "name": "Recruit", "kind": "unit", "type": "unit", "power": 2, "health": 2,
			"keyword_ids": KeywordFx.STYLES.keys(), "keywords": [], "fx_status": KeywordFx.STATUS_STYLES.keys(), "tile": true}, "none", true)
		check(w.tile and w.fx_styles.size() == KeywordFx.LOOKS.size(), "%s: the tile shows every look" % lvl)
		for style in w.fx_styles:
			var pen = Pen.new()
			for layer in KeywordFx.LAYERS:
				KeywordFx.draw(pen, w.tile_frame(), [style], layer, 2.5, 7)
			check(pen.calls > 0 and pen.bad == 0, "%s: %s draws (%d calls)" % [lvl, style, pen.calls])
		w.free()
	KeywordFx.level = "off"
	var none = Pen.new()
	for layer in KeywordFx.LAYERS:
		KeywordFx.draw(none, Rect2(0, 0, 100, 80), ["mist", "gilded"], layer, 1.0)
	check(none.calls == 0, "off: nothing is drawn")
	KeywordFx.level = old
	completed = true

func test_board_tiles_on_the_table():
	var ui = runner.make_studio_ui("tiles")
	ui.start_game("base:enc_hours", 7)
	ui._on_confirm_mulligan()
	var gm = ui.game
	for p in range(2):
		gm.players[p]["board"].clear()
		gm.players[p]["landmarks"].clear()
	var mine = runner.put(gm, 0, "base:recruit")
	var theirs = runner.put(gm, 1, "base:recruit")
	mine["keywords"].append("elusive")
	mine["keywords"].append("tough")
	theirs["frozen"] = true
	gm.phase = "main"
	gm.stack.clear()
	gm.priority = 0
	ui._refresh()
	var wm = ui.unit_widgets[mine["uid"]]
	var wt = ui.unit_widgets[theirs["uid"]]
	check(wm.tile and wt.tile, "board units are drawn as tiles")
	check(ui.LANE_CARD.x > ui.LANE_CARD.y * 1.4, "fighting units are wide landscape cards")
	check(wm.info["stats_edge"] == "top" and wt.info["stats_edge"] == "bottom", "stats sit on the edge that faces the centre line")
	check(wm.fx_styles.has("mist") and wm.fx_styles.has("gilded"), "my Elusive, Tough unit shows mist and a gold rim")
	check(wt.fx_styles == ["frost"], "the frozen enemy shows frost")
	check(not wm.text_label.visible, "tiles show no rules text (hover shows the full card)")
	check("Elusive" in wm.body_bbcode(), "the keyword names are still known to the tile")
	var f = wm.tile_frame()
	check(f.size.x == wm.size.x and f.position.y > 0 and f.end.y < wm.size.y, "the frame leaves room for the badges above and below")
	completed = true

func test_keyword_board_fx_is_validated():
	var Validator = preload("res://src/content/validator.gd")
	var v = Validator.new(db)
	check(v.validate("keywords", {"id": "p:a", "name": "A", "text": "x", "board_fx": "mist"}).is_empty(), "a known look is accepted")
	check(not v.validate("keywords", {"id": "p:b", "name": "B", "text": "x", "board_fx": "sparkles"}).is_empty(), "an unknown look is refused")
	completed = true

func test_tile_words_and_attack_all():
	# board tiles carry the name and a short rules text, cut with "…" when too long
	var font = ThemeDB.fallback_font
	check(CardWidget._fit_text(font, "Short text.", 300, 10, 2) == "Short text.", "short text is kept")
	var long_text = "When I am summoned, deal 2 damage to every enemy unit, then draw a card for each unit that died and heal your Nexus by that much."
	var cut = CardWidget._fit_text(font, long_text, 120, 10, 2)
	check(cut.ends_with("…") and cut.length() < long_text.length(), "long text is cut: %s" % cut)
	check(font.get_multiline_string_size(cut, HORIZONTAL_ALIGNMENT_LEFT, 120, 10).y <= font.get_height(10) * 2 + 1, "the cut text fits two lines")
	check(not CardWidget._fit_text(font, "A Very Long Champion Name Indeed", 60, 12, 1).is_empty(), "a long name is cut, not dropped")
	# one button in the empty lane sends every unit that can attack
	var ui = runner.make_studio_ui("attack_all")
	ui.start_game("base:enc_hours", 7)
	ui._on_confirm_mulligan()
	var gm = ui.game
	for p in range(2):
		gm.players[p]["board"].clear()
		gm.players[p]["landmarks"].clear()
	var a = runner.put(gm, 0, "base:recruit")
	var b = runner.put(gm, 0, "base:recruit")
	gm.phase = "main"
	gm.stack.clear()
	gm.priority = 0
	gm.players[0]["attack_token"] = true
	ui._refresh()
	var button = ui.lane_rows[0].find_child("AttackAll", true, false)
	check(button != null, "the empty lane offers Attack with all")
	if button != null:
		button.pressed.emit()
	check(ui.attack_group.has(a["uid"]) and ui.attack_group.has(b["uid"]), "both units are lined up to attack")
	check(ui.lane_rows[0].is_ancestor_of(ui.unit_widgets[a["uid"]]), "they stand in the lane")
	check(ui.lane_rows[0].find_child("AttackAll", true, false) == null, "the button goes once the lane is full")
	completed = true

func test_icon_strip_counts():
	var w = CardWidget.new()
	w.size = Vector2(134, 188)
	w.setup({"id": "x", "name": "X", "kind": "unit", "type": "unit", "power": 5, "health": 3, "base_power": 3, "base_health": 3,
		"keywords": ["Sunder 3", "Tough"], "keyword_ids": ["sunder", "tough"],
		"items": [{"id": "base:a", "name": "A", "rarity": "rare"}, {"id": "base:b", "name": "B"}, {"id": "base:a", "name": "A", "rarity": "rare"}]}, "none", false)
	var e = w.icon_entries()
	check(e.size() == 5, "two keywords, two kinds of item and a buff: %s" % [e])
	check(e[0]["kind"] == "keyword" and e[0]["id"] == "sunder" and e[0]["count"] == 3, "a stacking keyword shows its stacks")
	check(e[1]["id"] == "tough" and e[1]["count"] == 1, "a plain keyword counts one")
	check(e[2]["kind"] == "item" and e[2]["id"] == "base:a" and e[2]["count"] == 2 and e[3]["count"] == 1, "two copies of one item show x2")
	check(e[4]["kind"] == "buff" and e[4]["text"] == "+2|+0" and e[4]["up"], "a buff shows its size")
	w.info["power"] = 2
	w.info["health"] = 1
	check(w.icon_entries()[-1]["text"] == "-1|-2" and w.icon_entries()[-1]["down"], "a debuff too")
	w.info["power"] = 3
	w.info["health"] = 3
	check(w.icon_entries()[-1]["kind"] == "item", "no change, no buff icon")
	w.info["health"] = 1
	w.info["damage"] = 2
	check(w.icon_entries()[-1]["kind"] == "item", "damage alone is not a debuff")
	w.free()
	completed = true
