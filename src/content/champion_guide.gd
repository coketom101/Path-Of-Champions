extends RefCounted
# A champion's gameplan, built from its data (no UI; tested in tests/suites/champion_clarity.gd).
# The Champions page shows it on the "Gameplan" tab: how the champion wins, how each form levels up,
# the keywords its forms and starting deck use (with their rules text) and the deck at a glance.
# Nothing here is hand-written per champion, so new and custom champions get a gameplan too.
const CardDB = preload("res://src/engine/card_db.gd")
const ChampionFilters = preload("res://src/content/champion_filters.gd")
const CardText = preload("res://src/ui/card_text.gd")

const MAX_KEYWORDS = 12

# The champion card and every levelled form, in level order: [[card id, level number], ...].
static func forms(db, champ_id) -> Array:
	var c = db.champions.get(champ_id, {})
	var first = str(c.get("card", ""))
	if not db.cards.has(first):
		return []
	var out = [[first, 1]]
	var seen = {first: true}
	var at = 0
	while at < out.size() and out.size() < 12:
		var card = db.cards.get(out[at][0], {})
		for f in CardDB.level_forms(card):
			if f != "" and db.cards.has(f) and not seen.has(f):
				seen[f] = true
				out.append([f, int(out[at][1]) + 1])
		at += 1
	return out

# How a card levels up, in words: the "Level up: ..." sentence of its text, or a plain reading of its counter.
static func level_up_text(card) -> String:
	if not card.has("level_up") and not card.has("level_paths"):
		return ""
	var text = str(card.get("text", ""))
	var at = text.find("Level up:")
	if at >= 0:
		var rest = text.substr(at + "Level up:".length()).strip_edges()
		return rest[0].to_upper() + rest.substr(1) if rest != "" else ""
	var lu = card.get("level_up", {})
	if lu.has("counter"):
		return "%s reaches %d." % [str(lu["counter"]).replace("_", " ").capitalize(), int(lu.get("at_least", 1))]
	return "Meets its level-up condition."

# Steps to level up: [{"from": name, "level": n, "text": how}], one per form that levels further.
static func level_steps(db, champ_id) -> Array:
	var out = []
	for f in forms(db, champ_id):
		var card = db.cards[f[0]]
		var how = level_up_text(card)
		if how != "":
			out.append({"card": f[0], "from": str(card.get("name", "")), "level": int(f[1]) + 1, "text": how})
	return out

# The cards a champion starts with: [card id, copies] (starting deck plus support cards, champion forms first).
static func deck_cards(db, champ_id) -> Dictionary:
	var c = db.champions.get(champ_id, {})
	var counts = {}
	var deck = str(c.get("starter_deck", ""))
	if db.decks.has(deck):
		for cid in db.deck_list(deck):
			counts[cid] = counts.get(cid, 0) + 1
	return counts

# Keywords this champion plays with: [{id, name, text, cards, on_champion}], champion forms first, then by how
# many starting cards use them. Keywords named in the champions' rules text count too (as used by the champion).
static func keywords(db, champ_id) -> Array:
	var found = {}
	var champ_cards = forms(db, champ_id).map(func(f): return f[0])
	for cid in champ_cards:
		var card = db.cards[cid]
		for kw in card.get("keywords", []):
			_note(db, found, str(kw), 0, true)
		for e in CardText.glossary(str(card.get("text", "")), db.keywords):
			if e.has("keyword_id"):
				_note(db, found, str(e["keyword_id"]), 0, true)
	var counts = deck_cards(db, champ_id)
	var support = db.champions.get(champ_id, {}).get("support_cards", [])
	for cid in support:
		if not counts.has(cid):
			counts[cid] = 1
	for cid in counts:
		if champ_cards.has(cid) or not db.cards.has(cid):
			continue
		var card = db.cards[cid]
		var seen = {}
		for kw in card.get("keywords", []):
			seen[str(kw)] = true
		for e in CardText.glossary(str(card.get("text", "")), db.keywords):
			if e.has("keyword_id"):
				seen[str(e["keyword_id"])] = true
		for kw in seen:
			_note(db, found, kw, int(counts[cid]), false)
	var out = found.values()
	out.sort_custom(func(a, b):
		if a["on_champion"] != b["on_champion"]:
			return a["on_champion"]
		if a["cards"] != b["cards"]:
			return a["cards"] > b["cards"]
		return a["name"] < b["name"])
	return out.slice(0, MAX_KEYWORDS)

static func _note(db, found, kw, copies, on_champion):
	if not db.keywords.has(kw):
		return
	if not found.has(kw):
		var k = db.keywords[kw]
		found[kw] = {"id": kw, "name": str(k.get("name", kw)), "text": str(k.get("text", "")), "cards": 0,
			"on_champion": false, "harmful": bool(k.get("harmful", false))}
	found[kw]["cards"] += copies
	if on_champion:
		found[kw]["on_champion"] = true

# The starting deck at a glance: {"cards": n, "units": n, "spells": n, "other": n, "avg_cost": float}.
static func deck_summary(db, champ_id) -> Dictionary:
	var out = {"cards": 0, "units": 0, "spells": 0, "other": 0, "avg_cost": 0.0}
	var total = 0
	var counts = deck_cards(db, champ_id)
	for cid in counts:
		if not db.cards.has(cid):
			continue
		var n = int(counts[cid])
		var t = str(db.cards[cid].get("type", ""))
		out["cards"] += n
		if t == "unit":
			out["units"] += n
		elif t == "spell":
			out["spells"] += n
		else:
			out["other"] += n
		total += int(db.cards[cid].get("cost", 0)) * n
	if out["cards"] > 0:
		out["avg_cost"] = float(total) / out["cards"]
	return out

# The gameplan as short lines: [{"icon": kind, "title": ..., "text": ...}]. Icon kinds are StatIcon kinds.
static func plan(db, champ_id) -> Array:
	var out = []
	var c = db.champions.get(champ_id, {})
	var style = ChampionFilters.playstyle(db, champ_id)
	if style != "":
		out.append({"icon": "sword", "title": "How it wins: " + ChampionFilters.label_of(style),
			"text": ChampionFilters.hint_of(style) + "."})
	for t in ChampionFilters.themes(db, champ_id):
		out.append({"icon": "spark", "title": ChampionFilters.label_of(t), "text": ChampionFilters.hint_of(t) + "."})
	for step in level_steps(db, champ_id):
		out.append({"icon": "level", "title": "Level %d" % step["level"], "text": step["text"]})
	var lvl = ChampionFilters.difficulty(db, champ_id)
	if lvl != "":
		out.append({"icon": "skill", "title": "Skill: " + ChampionFilters.label_of(lvl), "text": ChampionFilters.hint_of(lvl) + "."})
	if c.has("signature_relic") and db.relics.has(c["signature_relic"]):
		var r = db.relics[c["signature_relic"]]
		out.append({"icon": "relic", "title": "Signature relic: " + str(r.get("name", "")), "text": str(r.get("text", ""))})
	return out
