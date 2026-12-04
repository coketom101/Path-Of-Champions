extends "res://tests/suite.gd"
# Full-art card frames (CardWidget) and highlighted rules text (CardText).
const CardText = preload("res://src/ui/card_text.gd")
const CardWidget = preload("res://src/ui/card_widget.gd")
const UITheme = preload("res://src/ui/ui_theme.gd")

func _kw_names():
	var out = []
	for id in db.keywords:
		out.append(db.keywords[id]["name"])
	return out

func test_rules_text_highlights_keywords_triggers_and_stats():
	var pal = CardText.PALETTES["standard"]
	var t = CardText.rich("Round Start: Grant an ally Barrier and +2|+1. Level up: Stun 2 enemies.", _kw_names())
	check(t.contains("[b]Round Start:[/b]"), "trigger label bold: " + t)
	check(t.contains("[color=%s]Barrier[/color]" % pal["keyword"]), "keyword gold")
	check(t.contains("[color=%s]+2|+1[/color]" % pal["gain"]), "stat gain coloured")
	check(t.contains("[color=%s]Stun[/color]" % pal["term"]), "rules word blue")
	check(t.contains("[b]Level up:[/b]"), "a trigger that is also a rules word is bold, not blue: " + t)
	var loss = CardText.rich("Give an enemy -2|-0 this round.", [])
	check(loss.contains("[color=%s]-2|-0[/color]" % pal["loss"]), "stat loss coloured")
	# Plural and past forms count; words inside other words do not.
	var forms = CardText.rich("Forged twice, Stuns. Restunned no.", [])
	check(forms.contains("Forged[/color]") and forms.contains("Stuns[/color]"), "word endings: " + forms)
	check(not forms.contains("Restunned[/color]") and not forms.contains("Re[color"), "no partial words")
	# Brackets in text cannot inject BBCode.
	check(CardText.rich("Deal [X] damage.", []).contains("[lb]X]"), "brackets escaped")
	completed = true

func test_colour_safe_palette_avoids_red_green():
	var safe = CardText.PALETTES["colour_safe"]
	var t = CardText.rich("Grant +1|+1. Give -1|-0.", [], "colour_safe")
	check(t.contains(safe["gain"]) and t.contains(safe["loss"]), "safe colours used")
	for key in ["gain", "loss"]:
		var c = Color(safe[key])
		check(not (c.g > c.r + 0.25 and c.g > c.b + 0.25), key + " is not a green")
		check(not (c.r > c.g + 0.4 and c.r > c.b + 0.4 and c.g < 0.5), key + " is not a red")
	UITheme.colour_safe = true
	check(UITheme.good() == UITheme.GOOD_SAFE and UITheme.mark_color("playable") == UITheme.MARKS_SAFE["playable"], "theme swaps")
	UITheme.colour_safe = false
	check(UITheme.mark_color("playable") == UITheme.MARKS["playable"], "theme back")
	completed = true

func test_glossary_lists_named_keywords_and_rules_words():
	var g_list = CardText.glossary("When summoned, grant an ally Barrier. Stun an enemy, then Stun another. Foresee 2.", db.keywords)
	var names = []
	for e in g_list:
		names.append(e["name"])
	check(names == ["Barrier", "Stun", "Foresee"], "in order, once each: " + str(names))
	check(g_list[0].get("keyword_id", "") == "barrier" and g_list[0]["text"] != "", "keyword entry carries its id and text")
	check(g_list[1]["text"] == CardText.TERMS["Stun"], "rules word explained")
	check(CardText.glossary("Draw 1.", db.keywords).is_empty(), "nothing to explain")
	completed = true

func _widget(info, w, h, compact = false):
	var cw = CardWidget.new()
	cw.size = Vector2(w, h)
	cw.custom_minimum_size = cw.size
	runner.root.add_child(cw)
	cw.setup(info, "none", compact)
	cw._layout()
	return cw

func _info(id):
	var data = db.cards[id]
	var info = {"id": id, "name": data["name"], "cost": data["cost"], "type": data["type"],
		"kind": "champion" if data.get("champion", false) or data["type"] == "champion" else data["type"],
		"keywords": [], "text": data.get("text", "")}
	if data["type"] == "unit":
		info["power"] = data["power"]
		info["health"] = data["health"]
	if data["type"] == "spell":
		info["subtitle"] = str(data["speed"]).capitalize() + " spell"
	return info

func test_card_text_fits_and_art_keeps_the_top():
	CardWidget.keyword_names = _kw_names()
	var longest = ""
	for id in db.cards:
		if str(db.cards[id].get("text", "")).length() > str(db.cards.get(longest, {}).get("text", "")).length():
			longest = id
	for size in [Vector2(140, 196), Vector2(220, 308)]:
		var cw = _widget(_info(longest), size.x, size.y)
		var label = cw.text_label
		check(cw.panel_top >= size.y * 0.44, "art keeps the top 44% at %s: panel at %.0f" % [size, cw.panel_top])
		check(label.position.y + label.size.y <= size.y, "text stays on the card at %s" % size)
		if size.x >= 200:
			check(label.get_content_height() <= label.size.y + 2, "the longest text fits a preview card: %s" % longest)
		cw.queue_free()
	# A short text leaves more of the picture showing.
	var short = _widget({"name": "Brute", "cost": 2, "power": 3, "health": 2, "type": "unit", "kind": "unit", "keywords": ["Tough"], "text": ""}, 140, 196)
	check(short.panel_top > 196 * 0.6, "short text sits low: %.0f" % short.panel_top)
	short.queue_free()
	completed = true

func test_names_fit_the_banner():
	var font = UITheme.display(700, -1)
	for name in ["Bolt", "Malachar - The Torment King", "Liesl, Weaver of Mornings"]:
		var cw = _widget({"name": name, "cost": 3, "power": 3, "health": 5, "type": "unit", "kind": "champion", "keywords": [], "text": "Draw 1."}, 140, 196)
		var room = 140 - 2 * (2.1 * cw._badge_r() + 2.5 * cw.k())
		var lines = [name] if cw._name_lines.is_empty() else cw._name_lines
		for line in lines:
			check(font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, cw._name_size).x <= room + 0.5, "%s fits (%d px)" % [line, cw._name_size])
		check(cw._name_size >= 6, "readable size for " + name)
		if name == "Bolt":
			check(cw._name_lines.is_empty() and cw._name_size >= 11, "short names stay big on one line")
		cw.queue_free()
	completed = true

func test_spell_frames_follow_speed():
	var cw = CardWidget.new()
	for sp in ["Burst", "Fast", "Slow", "Focus"]:
		cw.info = {"type": "spell", "kind": "spell", "subtitle": sp + " spell"}
		check(cw.speed() == sp.to_lower(), "speed from subtitle: " + sp)
		check(cw.frame_color() == CardWidget.SPEED_COLORS[sp.to_lower()], "frame colour for " + sp)
	cw.info = {"type": "spell", "kind": "spell", "speed": "burst"}
	check(cw.speed() == "burst", "speed field wins")
	cw.info = {"type": "unit", "kind": "unit"}
	check(cw.frame_color() == CardWidget.FRAME_COLORS["unit"], "units keep their frame")
	# Windowed types have a window shape; units and champions are full art.
	cw.size = Vector2(140, 196)
	for t in ["spell", "landmark", "equipment"]:
		cw.info = {"type": t, "kind": t}
		var pts = cw.art_shape(Rect2(3, 3, 134, 120))
		check(pts.size() >= 6, t + " has a window")
		var inside = true
		for p in pts:
			inside = inside and Rect2(2, 2, 136, 122).has_point(p)
		check(inside, t + " window stays inside the art")
	cw.info = {"type": "unit", "kind": "unit"}
	check(cw.art_shape(Rect2(3, 3, 134, 120)).is_empty(), "units are full art")
	cw.free()
	completed = true
