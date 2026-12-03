extends RefCounted
# In-game content validator. Imported and studio-made content is untrusted: every entry is checked
# against the vocabulary and the loaded database before the game uses it. Returns readable errors.
const Vocab = preload("res://src/content/vocabulary.gd")
const MAX_DEPTH = 8

var db
var errors = []
var where = ""
var keyword_ids = {}

func _init(card_db):
	db = card_db
	for k in db.keywords:
		keyword_ids[k] = true

func _err(msg):
	errors.append("%s: %s" % [where, msg])

static func valid_id(id):
	if typeof(id) != TYPE_STRING:
		return false
	var parts = id.split(":")
	if parts.size() != 2 or parts[0] == "" or parts[1] == "":
		return false
	for part in parts:
		for ch in part:
			if not (ch >= "a" and ch <= "z") and not (ch >= "0" and ch <= "9") and ch != "_":
				return false
	return true

func _is_int(v):
	return typeof(v) == TYPE_INT or (typeof(v) == TYPE_FLOAT and v == floor(v))

# `extra` holds entries from the pack being checked, so new entries can refer to each other.
func validate(kind, entry, extra = {}) -> Array:
	errors = []
	where = "%s %s" % [kind, str(entry.get("id", "?"))]
	if typeof(entry) != TYPE_DICTIONARY:
		return ["%s is not an object" % kind]
	if not valid_id(entry.get("id")):
		_err("id must look like pack:name using a-z, 0-9 and _")
	if typeof(entry.get("name", null)) != TYPE_STRING or entry.get("name", "") == "":
		_err("needs a name")
	match kind:
		"cards":
			_card(entry, extra)
		"powers", "relics":
			_power(entry, extra)
		"decks":
			_deck(entry, extra)
		"encounters":
			_encounter(entry, extra)
		"champions":
			_champion(entry, extra)
		"keywords":
			if typeof(entry.get("text")) != TYPE_STRING:
				_err("needs text")
		_:
			_err("this content type cannot be checked in game yet")
	return errors

func _has(table, id, extra, kind):
	return db.get(kind).has(id) or extra.get(kind, {}).has(id)

func _card_ref(id, extra, unit_only = false):
	if not _has(null, id, extra, "cards"):
		_err("unknown card " + str(id))
		return
	var c = db.cards.get(id, extra.get("cards", {}).get(id, {}))
	if unit_only and c.get("type", "") != "unit":
		_err("%s must be a unit" % id)

func _card(c, extra):
	var t = c.get("type", "")
	if not Vocab.CARD_TYPES.has(t):
		_err("type must be one of " + str(Vocab.CARD_TYPES))
		return
	if not _is_int(c.get("cost")) or int(c.get("cost", -1)) < 0 or int(c.get("cost", 0)) > 20:
		_err("cost must be a whole number from 0 to 20")
	if t in ["unit", "equipment"]:
		for stat in ["power", "health"]:
			if not _is_int(c.get(stat)) or int(c.get(stat, -1)) < 0 or int(c.get(stat, 0)) > 99:
				_err("%s must be a whole number from 0 to 99" % stat)
		if t == "unit" and int(c.get("health", 0)) < 1:
			_err("a unit needs at least 1 health")
	if t == "spell":
		if not Vocab.SPEEDS.has(c.get("speed", "")):
			_err("a spell needs a speed")
		if typeof(c.get("effects")) != TYPE_ARRAY or c["effects"].is_empty():
			_err("a spell needs at least one effect")
		else:
			_effects(c["effects"], extra, 0, c.get("target", ""))
		if c.has("target") and not Vocab.CARD_TARGETS.has(c["target"]):
			_err("unknown spell target " + str(c["target"]))
	elif c.has("effects") or c.has("speed"):
		_err("only spells have speed and effects")
	if t == "landmark" and c.has("countdown") and (not _is_int(c["countdown"]) or int(c["countdown"]) < 1):
		_err("countdown must be 1 or more")
	for kw in c.get("keywords", []):
		if not keyword_ids.has(kw):
			_err("unknown keyword " + str(kw))
	_abilities(c.get("abilities", []), extra)
	if c.has("level_up"):
		var lu = c["level_up"]
		if not Vocab.LEVEL_COUNTERS.has(lu.get("counter", "")):
			_err("unknown level-up counter")
		if not _is_int(lu.get("at_least")) or int(lu.get("at_least", 0)) < 1:
			_err("level-up needs at_least 1 or more")
		_card_ref(lu.get("into", ""), extra, true)

func _power(p, extra):
	if not Vocab.RARITIES.has(p.get("rarity", "common")):
		_err("unknown rarity")
	if typeof(p.get("abilities")) != TYPE_ARRAY or p["abilities"].is_empty():
		_err("needs at least one ability")
		return
	_abilities(p["abilities"], extra)
	if p.has("champion") and not _has(null, p["champion"], extra, "champions"):
		_err("unknown champion " + str(p["champion"]))

func _deck(d, extra):
	var cards = d.get("cards", {})
	if typeof(cards) != TYPE_DICTIONARY or cards.is_empty():
		_err("a deck needs cards")
		return
	var total = 0
	for id in cards:
		_card_ref(id, extra)
		if not _is_int(cards[id]) or int(cards[id]) < 1 or int(cards[id]) > 6:
			_err("copies of %s must be 1 to 6" % id)
		total += int(cards[id])
	if total < 10 or total > 60:
		_err("a deck needs 10 to 60 cards (has %d)" % total)
	if d.has("champion") and d["champion"] != "" and not cards.has(d["champion"]):
		_err("the champion card must be in the deck")

func _encounter(e, extra):
	for side in ["player", "enemy"]:
		var s = e.get(side, {})
		if typeof(s) != TYPE_DICTIONARY:
			_err("needs a %s section" % side)
			continue
		if not _has(null, s.get("deck", ""), extra, "decks"):
			_err("%s needs a known deck" % side)
		if not _is_int(s.get("nexus", 20)) or int(s.get("nexus", 20)) < 1 or int(s.get("nexus", 20)) > 200:
			_err("%s Nexus must be 1 to 200" % side)
		for pw in s.get("powers", []):
			if not _has(null, pw, extra, "powers") and not _has(null, pw, extra, "relics"):
				_err("unknown power " + str(pw))
		if s.has("gems") and (not _is_int(s["gems"]) or int(s["gems"]) < 0 or int(s["gems"]) > 10):
			_err("%s starting mana gems must be 0 to 10" % side)
		if s.has("spell_mana") and (not _is_int(s["spell_mana"]) or int(s["spell_mana"]) < 0 or int(s["spell_mana"]) > 3):
			_err("%s starting spell mana must be 0 to 3" % side)
		for key in ["hand", "board"]:
			if typeof(s.get(key, [])) != TYPE_ARRAY:
				_err("%s %s must be a list of cards" % [side, key])
				continue
			if s.get(key, []).size() > (10 if key == "hand" else 6):
				_err("%s starting %s is too big" % [side, key])
			for cid in s.get(key, []):
				_card_ref(cid, extra)
				if key == "board" and _has(null, cid, extra, "cards"):
					var t = db.cards.get(cid, extra.get("cards", {}).get(cid, {})).get("type", "")
					if not t in ["unit", "landmark"]:
						_err("%s can only start on the board as a unit or landmark" % cid)
	if not Vocab.PERSONALITIES.has(e.get("enemy", {}).get("personality", "midrange")):
		_err("unknown AI personality")

func _champion(c, extra):
	_card_ref(c.get("card", ""), extra, true)
	if not _has(null, c.get("starter_deck", ""), extra, "decks"):
		_err("needs a known starter deck")
	if not db.progression.has(c.get("progression", "base:default_levels")):
		_err("unknown progression template")
	if c.get("signature_relic", "") != "" and not _has(null, c["signature_relic"], extra, "relics"):
		_err("unknown signature relic")

func _abilities(list, extra):
	if typeof(list) != TYPE_ARRAY:
		_err("abilities must be a list")
		return
	for a in list:
		if not Vocab.TRIGGERS.has(a.get("trigger", "")):
			_err("unknown trigger " + str(a.get("trigger")))
		_conditions(a.get("conditions", []), extra, 0)
		for key in a.get("restriction", {}):
			if not Vocab.RESTRICTIONS.has(key) or not _is_int(a["restriction"][key]) or int(a["restriction"][key]) < 1:
				_err("bad restriction " + str(key))
		if typeof(a.get("effects")) != TYPE_ARRAY or a["effects"].is_empty():
			_err("an ability needs at least one effect")
		else:
			_effects(a["effects"], extra, 0, "")

func _effects(list, extra, depth, card_target):
	if depth > MAX_DEPTH:
		_err("effects nested too deeply")
		return
	for e in list:
		if typeof(e) != TYPE_DICTIONARY or not Vocab.OPS.has(e.get("op", "")):
			_err("unknown effect " + str(e.get("op") if typeof(e) == TYPE_DICTIONARY else e))
			continue
		var spec = Vocab.OPS[e["op"]]
		for name in spec["required"]:
			if not e.has(name):
				_err("%s needs %s" % [e["op"], name])
		for name in e:
			if name in ["op", "conditions"]:
				continue
			if not spec["params"].has(name):
				_err("%s does not use %s" % [e["op"], name])
				continue
			_param(spec["params"][name], e[name], extra, depth)
		if e.get("target", "") == "chosen" and card_target == "":
			_err("'chosen' needs a spell with a target")
		_conditions(e.get("conditions", []), extra, depth)

func _conditions(list, extra, depth):
	if depth > MAX_DEPTH:
		_err("conditions nested too deeply")
		return
	for c in list:
		if typeof(c) != TYPE_DICTIONARY or not Vocab.CONDITIONS.has(c.get("type", "")):
			_err("unknown condition " + str(c))
			continue
		var spec = Vocab.CONDITIONS[c["type"]]
		for name in spec["required"]:
			if not c.has(name):
				_err("%s needs %s" % [c["type"], name])
		for name in c:
			if name == "type":
				continue
			if not spec["params"].has(name):
				_err("%s does not use %s" % [c["type"], name])
				continue
			_param(spec["params"][name], c[name], extra, depth + 1)

func _param(kind, v, extra, depth):
	match kind:
		"value":
			_value(v, depth)
		"int", "percent":
			if not _is_int(v):
				_err("expected a whole number, got " + str(v))
		"target":
			if not Vocab.TARGETS.has(v):
				_err("unknown target " + str(v))
		"keyword":
			if not keyword_ids.has(v):
				_err("unknown keyword " + str(v))
		"card":
			_card_ref(v, extra)
		"unit_card":
			_card_ref(v, extra, true)
		"duration":
			if not v in ["round", "permanent"]:
				_err("duration must be round or permanent")
		"counter":
			if typeof(v) != TYPE_STRING or v == "" or not valid_id("x:" + v):
				_err("counter names use a-z, 0-9 and _")
		"scope":
			if not v in ["game", "adventure"]:
				_err("scope must be game or adventure")
		"side":
			if not v in ["enemy", "own"]:
				_err("side must be enemy or own")
		"card_type":
			if not Vocab.CARD_TYPES.has(v):
				_err("unknown card type")
		"compare":
			if not Vocab.COMPARE_OPS.has(v):
				_err("unknown comparison " + str(v))
		"effects":
			if typeof(v) != TYPE_ARRAY or v.is_empty():
				_err("needs a list of effects")
			else:
				_effects(v, extra, depth + 1, "x")
		"options":
			if typeof(v) != TYPE_ARRAY or v.is_empty():
				_err("needs a list of options")
			else:
				for option in v:
					_effects(option, extra, depth + 1, "x")
		"condition":
			_conditions([v], extra, depth + 1)
		"conditions":
			_conditions(v if typeof(v) == TYPE_ARRAY else [v], extra, depth + 1)
		"string":
			if typeof(v) != TYPE_STRING:
				_err("expected text")

const VALUE_KEYS = ["counter", "count", "stat", "round", "nexus", "random", "add", "mul", "min", "max", "sub", "div"]

func _value(v, depth):
	if _is_int(v):
		return
	if typeof(v) != TYPE_DICTIONARY or depth > MAX_DEPTH:
		_err("expected a number or a value expression")
		return
	var key = ""
	for k in v:
		if VALUE_KEYS.has(k):
			key = k
	if key == "":
		_err("unknown value expression " + JSON.stringify(v))
		return
	match key:
		"count":
			if not Vocab.COUNTS.has(v["count"]):
				_err("unknown count " + str(v["count"]))
		"stat":
			if not v["stat"] in ["power", "health"]:
				_err("stat must be power or health")
		"nexus":
			if not v["nexus"] in ["own", "enemy"]:
				_err("nexus must be own or enemy")
		"add", "mul", "min", "max", "sub", "div", "random":
			if typeof(v[key]) != TYPE_ARRAY or v[key].is_empty():
				_err("%s needs a list" % key)
			else:
				for x in v[key]:
					_value(x, depth + 1)
