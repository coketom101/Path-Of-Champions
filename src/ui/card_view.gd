extends RefCounted
# Builds card faces, descriptions and button styles from content data.
const TYPE_COLORS = {"unit": Color(0.17, 0.14, 0.23), "champion": Color(0.30, 0.21, 0.08),
	"spell": Color(0.09, 0.17, 0.30), "equipment": Color(0.08, 0.23, 0.19), "landmark": Color(0.27, 0.15, 0.11)}
# Border colour and width for each highlight.
const MARKS = {"none": [Color(0.38, 0.35, 0.45), 1], "playable": [Color(0.35, 0.90, 0.45), 3],
	"selected": [Color(1.0, 0.84, 0.25), 4], "target": [Color(0.35, 0.80, 1.0), 4],
	"committed": [Color(1.0, 0.52, 0.15), 3]}
const SPEED_TEXT = {"burst": "Burst: resolves at once and you keep your turn.",
	"focus": "Focus: resolves at once, but only outside combat with no spell waiting.",
	"fast": "Fast: the enemy may respond. Can be used in combat.",
	"slow": "Slow: only outside combat with no spell waiting; the enemy may respond."}
const COUNTER_TEXT = {"self_kills": "kills by this unit", "ally_kills": "kills by your units",
	"allies_survived_damage": "times your units survived damage", "allies_equipped": "times you equipped a unit",
	"countdowns_completed": "countdowns finished", "spells_cast": "spells cast", "allies_died": "allied deaths",
	"nexus_strikes": "strikes on the enemy Nexus", "enemies_died": "enemy deaths", "cards_played": "cards played",
	"enemy_cards_played": "cards your opponent played", "cards_drawn": "cards drawn", "cards_discarded": "cards discarded",
	"cards_created": "cards created", "cards_tossed": "cards tossed", "forges": "Forges", "foresees": "Foresees", "blocks": "blocks",
	"units_captured": "units captured", "grafts": "Grafts"}

# Built-in counters have their own wording; custom ones ("masks_worn") read as "masks worn".
static func counter_text(counter):
	return COUNTER_TEXT.get(counter, str(counter).replace("_", " "))

# A level path's display name ("name", else its id).
static func path_name(path):
	var n = str(path.get("name", ""))
	if n == "":
		n = str(path.get("path", path.get("id", ""))).replace("_", " ").capitalize()
	return n

# "soldier, construct" -> "Soldier · Construct" (shown along the card's bottom edge).
static func subtype_line(data):
	var words = []
	for st in data.get("subtypes", []):
		words.append(str(st).replace("_", " ").capitalize())
	return " · ".join(PackedStringArray(words))

static func join_lines(lines, separator = "\n"):
	return separator.join(PackedStringArray(lines))

static func keyword_names(db, list):
	var out = []
	for kw in list:
		out.append(db.keywords[kw]["name"] if db.keywords.has(kw) else kw)
	return join_lines(out, ", ")

static func keyword_line(db, kw):
	if not db.keywords.has(kw):
		return kw
	return "%s: %s" % [db.keywords[kw]["name"], db.keywords[kw]["text"]]

static func kind_of(data):
	return "champion" if data.get("champion", false) else data["type"]

static func face(db, card_id):
	var data = db.cards[card_id]
	var lines = [data["name"]]
	match data["type"]:
		"unit":
			lines.append("%d mana%s" % [data["cost"], " - Champion" if data.get("champion", false) else ""])
			lines.append("%d | %d" % [data["power"], data["health"]])
		"spell":
			lines.append("%d mana - %s %sspell" % [data["cost"], data["speed"].capitalize(), "champion " if data.has("champion_spell_of") else ""])
		"equipment":
			lines.append("%d mana - Equipment" % data["cost"])
			lines.append("+%d | +%d" % [data["power"], data["health"]])
		"landmark":
			lines.append("%d mana - Landmark" % data["cost"])
	if not data.get("keywords", []).is_empty():
		lines.append(keyword_names(db, data["keywords"]))
	if data.get("text", "") != "":
		lines.append(data["text"])
	lines.append_array(item_lines(db, data))
	return join_lines(lines)

# "Item: Whetstone - +1|+0." for each item on a card.
static func item_lines(db, data):
	var out = []
	for iid in data.get("items", []):
		var it = db.items.get(iid, {})
		out.append("Item: %s - %s" % [it.get("name", iid), it.get("text", "")])
	return out

static func unit_face(game, u, markers):
	var data = game.card(u["card"])
	var lines = [data["name"], "%d | %d" % [game.power_of(u), game.health_of(u)]]
	lines.append_array(markers)
	if u["frozen"]:
		lines.append("FROSTBITTEN")
	if u["stunned"]:
		lines.append("STUNNED")
	var words = game.keywords_of(u)
	if not words.is_empty():
		lines.append(keyword_names(game.db, words))
	if u["equip"] != "":
		lines.append("[" + game.card(u["equip"])["name"] + "]")
	if data.get("text", "") != "":
		lines.append(data["text"])
	return join_lines(lines)

static func landmark_face(game, l, markers):
	var data = game.card(l["card"])
	var lines = [data["name"], "Landmark"]
	if l["countdown"] >= 0:
		lines.append("COUNTDOWN %d" % l["countdown"])
	lines.append_array(markers)
	if data.get("text", "") != "":
		lines.append(data["text"])
	return join_lines(lines)

static func details(game, p, card_id, kills = 0):
	var lines = [card_info(game.db, card_id)]
	var progress = game.level_progress(p, card_id, kills)
	if progress != null and progress.has("paths"):
		# Branching level-up: progress on every open path (the forms themselves are listed by card_info).
		var parts = []
		for one in progress["paths"]:
			parts.append("%s: %d / %d %s" % [path_name(one), one["value"], one["needed"], counter_text(one["counter"])])
		lines.append("Level up paths:\n" + join_lines(parts))
	elif progress != null:
		lines.append("Level up progress: %d / %d %s" % [progress["value"], progress["needed"], counter_text(progress["counter"])])
		if game.db.cards.get(card_id, {}).get("level_up", {}).is_empty():
			lines.append("Becomes:\n" + face(game.db, progress["into"]))
	var tallies = counter_lines(game, p, card_id, progress)
	if tallies != "":
		lines.append(tallies)
	return join_lines(lines, "\n\n")

# Custom counters the card's own rules use (Charge, Harmony and so on), with your current totals.
static func counter_lines(game, p, card_id, progress = null):
	var data = game.db.cards.get(game.db.base_of(card_id), {})
	var used = []
	var found = RegEx.create_from_string("\"counter\":\\s*\"([a-z0-9_]+)\"").search_all(JSON.stringify(data.get("abilities", [])))
	for m in found:
		var name = m.get_string(1)
		if not used.has(name) and (progress == null or progress["counter"] != name) and not name.begins_with("chord") and not name.begins_with("gf_") and name != "key_change":
			used.append(name)
	var parts = []
	for name in used:
		parts.append("%s %d" % [counter_text(name).capitalize(), game.players[p]["counters"].get(name, 0)])
	return "" if parts.is_empty() else "Your counters: " + ", ".join(parts)

# Card description without a game in progress (rewards, shop, deck lists).
static func card_info(db, card_id):
	var data = db.cards[card_id]
	var lines = [face(db, card_id)]
	for kw in data.get("keywords", []):
		lines.append(keyword_line(db, kw))
	match data["type"]:
		"spell":
			lines.append(SPEED_TEXT[data["speed"]])
			var picks = data.get("targets", [])
			if picks.size() > 1:
				lines.append("Choose %d different targets, in order. If one is gone or shielded when the spell resolves, the rest still happen." % picks.size())
			var champ = str(data.get("champion_spell_of", ""))
			if champ != "":
				var champ_name = db.cards[champ]["name"] if db.cards.has(champ) else champ
				lines.append("Champion spell: when you play it, %s moves to the top of your deck, or is shuffled in if you have none in your deck, hand or board." % champ_name)
		"equipment":
			lines.append("Equip to an ally. Returns to your hand if that ally dies. Can be played once per round.")
		"landmark":
			lines.append("Takes a board slot. Cannot attack, block or be damaged.")
	if JSON.stringify(data.get("effects", []) + data.get("abilities", [])).contains("\"op\":\"capture\""):
		lines.append("Capture: the captured unit leaves the board and is held by its captor. It comes back to its owner's board when the captor dies, is recalled or obliterated (it is lost if that board is full).")
	if data.has("countdown"):
		lines.append("Countdown %d: drops by 1 each Round Start. At 0 the effect happens and the landmark is destroyed." % data["countdown"])
	for path in data.get("level_paths", []):
		var gate = ""
		if str(path.get("requires_power", "")) != "" and db.powers.has(path["requires_power"]):
			gate = " (needs %s)" % db.powers[path["requires_power"]].get("name", path["requires_power"])
		lines.append("%s path%s: levels up after %d %s, becoming:\n%s" % [path_name(path), gate, path["at_least"], counter_text(path["counter"]),
			face(db, path["into"]) if db.cards.has(path["into"]) else path["into"]])
	var rule = data.get("level_up", {})
	if not rule.is_empty():
		lines.append("Levels up after %d %s, becoming:\n%s" % [rule["at_least"], counter_text(rule["counter"]), face(db, rule["into"])])
	if str(data.get("flavor", "")) != "":
		lines.append("\"%s\"" % data["flavor"])
	return join_lines(lines, "\n\n")

static func unit_details(game, u):
	var data = game.card(u["card"])
	var lines = [details(game, u["owner"], u["card"], u["kills"])]
	for kw in game.keywords_of(u):
		if not data.get("keywords", []).has(kw):
			lines.append("Gained " + keyword_line(game.db, kw))
	if u["equip"] != "":
		lines.append("Equipped:\n" + face(game.db, u["equip"]))
	return join_lines(lines, "\n\n")

static func style(button, kind, mark):
	var color = TYPE_COLORS[kind]
	var border = MARKS[mark]
	button.add_theme_stylebox_override("normal", _box(color, border[0], border[1]))
	button.add_theme_stylebox_override("hover", _box(color.lightened(0.10), border[0], border[1]))
	button.add_theme_stylebox_override("pressed", _box(color.lightened(0.18), border[0], border[1]))
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())

static func _box(color, border_color, width):
	var box = StyleBoxFlat.new()
	box.bg_color = color
	box.border_color = border_color
	box.set_border_width_all(width)
	box.set_corner_radius_all(8)
	box.set_content_margin_all(7)
	return box
