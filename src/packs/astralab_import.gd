extends RefCounted
# Converts an Astralab pack (.astrapack: a zip holding pack.json, content.json and images/) into one of our
# content packs: cards, pack keywords (with their abilities), temporary powers for Astralab emblems, a deck and
# a playable champion for every champion card. The file is untrusted data: nothing in it is run, every name is
# checked, sizes are capped, and the result goes through the normal pack validator when the game loads it.
# Anything that has no match in our engine is left out or approximated, and listed in `report`.
const MAX_FILES = 3000
const MAX_TOTAL_BYTES = 200 * 1024 * 1024
const MAX_IMAGE_BYTES = 12 * 1024 * 1024
const MAX_STAT = 99
const DECK_SIZE = 40

# Astralab keyword ids that differ from ours. A keyword with no entry here and no match in our keyword list
# is left out (and reported).
const KEYWORD_ALIASES = {"undying": "deathless", "quickattack": "quick_attack", "spell_shield": "spellshield", "doubleattack": "double_attack"}
const SELF_TRIGGERS = {"play": "on_play", "summon": "on_summon", "attack": "on_attack", "roundStart": "round_start",
	"roundEnd": "round_end", "nexusStrike": "on_nexus_strike", "destroyed": "on_death", "strike": "on_strike", "kill": "on_kill",
	"block": "on_block", "damaged": "on_damaged"}
const PLAYABLE = ["unit", "spell", "landmark", "equipment"]

var db            # loaded content (for our keyword list)
var report = []
var pid = ""      # our pack id
var src_cards = {}
var src_keywords = {}
var emblems = {}   # Astralab emblem card id -> our power id
var pack_name = ""

func _init(card_db):
	db = card_db

# ---------- reading ----------
# Returns {"pack", "content", "images": {name: bytes}} or {"error": text}.
func read(path) -> Dictionary:
	var zip = ZIPReader.new()
	if zip.open(path) != OK:
		return {"error": "This is not an Astralab pack (it could not be opened as a zip file)."}
	var files = zip.get_files()
	if files.size() > MAX_FILES:
		zip.close()
		return {"error": "The pack holds too many files."}
	var out = {"pack": {}, "content": {}, "images": {}}
	var total = 0
	for name in files:
		if name.ends_with("/"):
			continue
		if name.contains("..") or name.begins_with("/") or name.contains("\\") or name.contains(":"):
			report.append("Skipped a file with an unsafe name: " + name)
			continue
		if name in ["pack.json", "content.json"]:
			var bytes = zip.read_file(name)
			total += bytes.size()
			var data = JSON.parse_string(bytes.get_string_from_utf8())
			if typeof(data) != TYPE_DICTIONARY:
				zip.close()
				return {"error": name + " is not valid JSON."}
			out["pack" if name == "pack.json" else "content"] = data
		elif name.begins_with("images/") and name.count("/") == 1:
			var img = zip.read_file(name)
			total += img.size()
			if img.size() > MAX_IMAGE_BYTES:
				report.append("Skipped an image over 12 MB: " + name)
				continue
			out["images"][name.substr(7)] = img
		if total > MAX_TOTAL_BYTES:
			zip.close()
			return {"error": "The pack is too large (over 200 MB)."}
	zip.close()
	if out["pack"].get("format", "") != "astralab-pack":
		return {"error": "pack.json does not describe an Astralab pack."}
	if typeof(out["content"].get("cards")) != TYPE_ARRAY:
		return {"error": "content.json has no card list."}
	return out

# The deck list (of several .txt files) that names the most cards of this pack ("" when none does).
func best_deck_text(src, texts) -> String:
	var ids = {}
	for c in src.get("content", {}).get("cards", []):
		if typeof(c) == TYPE_DICTIONARY:
			ids[str(c.get("id", ""))] = true
	var rx = RegEx.new()
	rx.compile("\\[([A-Za-z0-9_\\-]+)\\]")
	var best = ""
	var best_hits = 0
	for t in texts:
		var hits = 0
		for m in rx.search_all(str(t)):
			if ids.has(m.get_string(1)):
				hits += 1
		if hits > best_hits:
			best = t
			best_hits = hits
	return best

# ---------- converting ----------
static func slug(text, limit = 40):
	var out = ""
	for ch in str(text).to_lower():
		out += ch if (ch >= "a" and ch <= "z") or (ch >= "0" and ch <= "9") else "_"
	while out.contains("__"):
		out = out.replace("__", "_")
	out = out.strip_edges().trim_prefix("_").trim_suffix("_")
	return out.substr(0, limit) if out != "" else "pack"

func card_id(src_id):
	return "%s:%s" % [pid, slug(src_id, 60)]

func _source_id(our_id):
	for id in src_cards:
		if card_id(id) == our_id:
			return id
	return ""

# Full conversion. `deck_text`: an optional Astralab deck list ("3x Name [card_id]" per line).
# Returns {"id", "manifest", "content": {kind: [...]}, "images": {"images/x.webp": bytes}, "report"} or {"error"}.
func convert(src, deck_text = "") -> Dictionary:
	if src.has("error"):
		return src
	var pack = src["pack"]
	pid = "astra_" + slug(pack.get("prefix", pack.get("id", "pack")), 33)
	pack_name = str(pack.get("name", pid))
	src_cards = {}
	for c in src["content"]["cards"]:
		if typeof(c) == TYPE_DICTIONARY and typeof(c.get("id")) == TYPE_STRING:
			src_cards[c["id"]] = c
	src_keywords = {}
	var sets = {}
	for item in src["content"].get("items", []):
		if typeof(item) == TYPE_DICTIONARY and item.get("kind", "") == "keyword":
			src_keywords[str(item.get("id", ""))] = item
		elif typeof(item) == TYPE_DICTIONARY and item.get("kind", "") == "set":
			sets[str(item.get("id", ""))] = str(item.get("description", ""))
	emblems = {}
	for id in src_cards:
		if src_cards[id].get("type", "") == "emblem":
			emblems[id] = "%s:power_%s" % [pid, slug(id, 50)]
	var content = {"keywords": [], "cards": [], "powers": [], "decks": [], "champions": [], "constellations": []}
	var images = {}
	# Pack keywords (with abilities)
	for kid in src_keywords:
		var k = src_keywords[kid]
		var entry = {"id": "%s:%s" % [pid, slug(kid, 50)], "name": str(k.get("name", kid)), "text": str(k.get("description", ""))}
		var abilities = _abilities(k.get("abilities", []), "keyword " + entry["name"], "unit")
		if not abilities.is_empty():
			entry["abilities"] = abilities
		content["keywords"].append(entry)
	# Cards and emblems
	var ids = src_cards.keys()
	ids.sort()
	for id in ids:
		var c = src_cards[id]
		var t = str(c.get("type", ""))
		var out = null
		if t == "emblem":
			out = _emblem(c)
			if out != null:
				content["powers"].append(out)
			continue
		out = _card(c)
		if out == null:
			continue
		var image = _image(c, src["images"])
		if image != "":
			out["art"] = {"image": image}
			images[image] = src["images"][_image_key(c)]
		content["cards"].append(out)
	var made = {}
	for c in content["cards"]:
		made[c["id"]] = c
	# Drop references to cards that did not come over (and the effects that used them).
	for c in content["cards"]:
		_prune(c, made)
	# Deck and champions
	var deck = _deck(deck_text, made)
	if not deck.is_empty():
		content["decks"].append(deck)
	for c in content["cards"]:
		if not c.get("champion", false) or c.get("token", false):
			continue
		var origin = src_cards.get(_source_id(c["id"]), {})
		var about = sets.get(str(origin.get("set", "")), "")
		if about == "":
			about = _first_sentence(str(pack.get("description", "")))
		var starter = deck if not deck.is_empty() and deck["cards"].has(c["id"]) else _auto_deck(c["id"], made)
		if starter.is_empty():
			report.append("No deck could be built for " + c["name"])
			continue
		if starter != deck:
			content["decks"].append(starter)
		content["champions"].append({"id": "%s:champ_%s" % [pid, c["id"].get_slice(":", 1)], "name": _short_name(c["name"]),
			"card": c["id"], "region": str(pack.get("name", "Astralab")), "description": about,
			"starter_deck": starter["id"], "progression": "base:default_levels", "unlock": {}, "level_rewards": [], "support_cards": []})
		content["constellations"].append(_constellation(content["champions"][-1]))
	var manifest = {"id": pid, "name": str(pack.get("name", pid)), "version": str(pack.get("version", "1")),
		"description": str(pack.get("description", "")), "author": str(pack.get("author", "")),
		"credits": str(pack.get("credits", "")), "source": "Astralab pack " + str(pack.get("id", "")), "dependencies": ["base"]}
	return {"id": pid, "manifest": manifest, "content": content, "images": images, "report": report}

func _card(c) -> Variant:
	var t = str(c.get("type", ""))
	var name = str(c.get("name", c.get("id", "?")))
	if t == "skill":
		t = "spell"
	if not t in PLAYABLE:
		report.append("%s: card type %s is not supported; left out" % [name, t])
		return null
	var out = {"id": card_id(c["id"]), "name": name, "type": t, "cost": clamp(int(c.get("cost", 0)), 0, 100),
		"text": str(c.get("text", ""))}
	if c.get("collectible", true) == false or str(c.get("type", "")) == "skill":
		out["token"] = true
	if str(c.get("rarity", "")) in ["common", "rare", "epic"]:
		out["rarity"] = c["rarity"]
	if t in ["unit", "equipment"]:
		for pair in [["attack", "power"], ["health", "health"]]:
			var v = int(c.get(pair[0], 0))
			if v > MAX_STAT:
				report.append("%s: %s %d lowered to %d (our limit)" % [name, pair[1], v, MAX_STAT])
			out[pair[1]] = clamp(v, 1 if pair[1] == "health" and t == "unit" else 0, MAX_STAT)
	var kws = []
	for kw in c.get("keywords", []):
		var mapped = _keyword(str(kw), name)
		if mapped != "" and not kws.has(mapped):
			kws.append(mapped)
	if not kws.is_empty():
		out["keywords"] = kws
	var subs = []
	for st in c.get("subtypes", []):
		var s = slug(st, 24)
		if s != "pack" and subs.size() < 4:
			subs.append(s)
	if not subs.is_empty():
		out["subtypes"] = subs
	if t == "spell":
		var speed = str(c.get("speed", "burst" if str(c.get("type", "")) == "skill" else "slow"))
		out["speed"] = speed if speed in ["burst", "focus", "fast", "slow"] else "slow"
		var resolve = c.get("resolve", {})
		var targets = resolve.get("targets", [])
		if typeof(targets) == TYPE_ARRAY and not targets.is_empty():
			out["target"] = _card_target(targets[0])
			if targets.size() > 1:
				report.append("%s: only its first target is used" % name)
		var effects = _effects(resolve.get("effects", []), name, "spell")
		if effects.is_empty():
			report.append("%s: none of its effects could be converted; left out" % name)
			return null
		out["effects"] = effects
	else:
		var abilities = _abilities(c.get("abilities", []), name, t)
		if not abilities.is_empty():
			out["abilities"] = abilities
	if t == "landmark" and c.get("countdown") != null and int(c["countdown"]) >= 1:
		out["countdown"] = int(c["countdown"])
	var champ = c.get("champion")
	if typeof(champ) == TYPE_DICTIONARY or str(c.get("rarity", "")) == "champion":
		out["champion"] = true
		if typeof(champ) == TYPE_DICTIONARY and typeof(champ.get("levelUp")) == TYPE_DICTIONARY:
			var lu = _level_up(champ["levelUp"], name)
			if not lu.is_empty():
				out["level_up"] = lu
				if str(champ["levelUp"].get("text", "")) != "":
					out["text"] += " Level up: " + str(champ["levelUp"]["text"])
	return out

func _emblem(c) -> Variant:
	var name = str(c.get("name", c["id"]))
	var abilities = _abilities(c.get("abilities", []), name + " (emblem)", "power")
	if abilities.is_empty():
		report.append("%s (emblem): no abilities could be converted; left out" % name)
		return null
	return {"id": emblems[c["id"]], "name": name, "rarity": "common", "token": true,
		"text": str(c.get("notes", "Made by a card.")) if str(c.get("text", "")) == "" else str(c["text"]), "abilities": abilities}

func _keyword(kw, where) -> String:
	if src_keywords.has(kw):
		return "%s:%s" % [pid, slug(kw, 50)]
	var k = kw.to_lower()
	if KEYWORD_ALIASES.has(k):
		if k == "undying":
			report.append("%s: Undying is treated as Deathless (survives its first death)" % where)
		return KEYWORD_ALIASES[k]
	if db.keywords.has(k):
		return k
	report.append("%s: keyword %s has no match; left out" % [where, kw])
	return ""

func _level_up(lu, name) -> Dictionary:
	var conds = lu.get("conditions", [])
	if typeof(conds) != TYPE_ARRAY or conds.size() != 1 or conds[0].get("kind", "") != "compare" or not conds[0].get("op", "") in [">=", ">"]:
		report.append("%s: its level-up condition has no match; it does not level up" % name)
		return {}
	var left = _value(conds[0].get("left"))
	if typeof(left) != TYPE_DICTIONARY or not left.has("counter") or str(left["counter"]).ends_with("_round"):
		report.append("%s: its level-up condition has no match; it does not level up" % name)
		return {}
	var need = int(conds[0].get("right", 1)) + (1 if conds[0]["op"] == ">" else 0)
	if not src_cards.has(str(lu.get("into", ""))):
		report.append("%s: its levelled form is missing" % name)
		return {}
	return {"counter": left["counter"], "at_least": max(1, need), "into": card_id(lu["into"])}

# ---------- abilities ----------
func _abilities(list, where, owner_type) -> Array:
	var out = []
	if typeof(list) != TYPE_ARRAY:
		return out
	for a in list:
		if typeof(a) != TYPE_DICTIONARY:
			continue
		if a.get("kind", "triggered") != "triggered":
			report.append("%s: a %s ability has no match; left out" % [where, str(a.get("kind", "?"))])
			continue
		var trig = _trigger(a.get("trigger", {}), owner_type)
		if trig.is_empty():
			report.append("%s: trigger %s has no match; that ability is left out" % [where, JSON.stringify(a.get("trigger", {}))])
			continue
		var conds = trig["conditions"]
		var ok = true
		for cond in a.get("conditions", []):
			var mapped = _condition(cond)
			if mapped.is_empty():
				ok = false
				break
			conds.append(mapped)
		if not ok:
			report.append("%s: a condition has no match; that ability is left out" % where)
			continue
		var effects = _effects(a.get("effects", []), where, owner_type)
		if effects.is_empty():
			continue
		var ability = {"trigger": trig["trigger"], "effects": effects}
		if not conds.is_empty():
			ability["conditions"] = conds
		out.append(ability)
	return out

# {"trigger", "conditions"} or {} when there is no match.
func _trigger(t, owner_type) -> Dictionary:
	if typeof(t) != TYPE_DICTIONARY:
		return {}
	var on = str(t.get("on", ""))
	var subject = t.get("subject", {})
	var side = str(subject.get("side", t.get("side", ""))) if typeof(subject) == TYPE_DICTIONARY else str(t.get("side", ""))
	var conds = []
	if typeof(subject) == TYPE_DICTIONARY and subject.has("kinds"):
		var kinds = subject["kinds"].filter(func(k): return k in PLAYABLE)
		if not kinds.is_empty() and kinds.size() < PLAYABLE.size():
			if kinds.size() == 1:
				conds.append({"type": "event_card_type", "card_type": kinds[0]})
			else:
				conds.append({"type": "any", "conditions": kinds.map(func(k): return {"type": "event_card_type", "card_type": k})})
	var has_subject = typeof(subject) == TYPE_DICTIONARY and not subject.is_empty()
	match on:
		"play":
			if has_subject:
				return {"trigger": "enemy_plays" if side == "enemy" else "card_played", "conditions": conds}
		"draw":
			return {"trigger": "enemy_draws" if side == "enemy" else "card_drawn", "conditions": []}
		"overdrawn":
			return {"trigger": "enemy_overdraws", "conditions": []} if side == "enemy" else {}
		"summon":
			if has_subject:
				return {"trigger": "ally_summoned", "conditions": []} if side == "ally" else {}
		"attack":
			if has_subject:
				return {"trigger": "ally_attacks", "conditions": []} if side == "ally" else {}
		"destroyed":
			if has_subject:
				return {"trigger": "ally_dies" if side == "ally" else "enemy_dies", "conditions": []}
	if has_subject or not SELF_TRIGGERS.has(on):
		return {}
	var trig = SELF_TRIGGERS[on]
	if owner_type == "power" and not trig in ["round_start", "round_end"]:
		return {}
	return {"trigger": trig, "conditions": conds}

func _condition(c) -> Dictionary:
	if typeof(c) != TYPE_DICTIONARY or c.get("kind", "") != "compare" or not c.get("op", "") in [">=", ">", "<=", "<", "==", "!="]:
		return {}
	var left = _value(c.get("left"))
	var right = _value(c.get("right"))
	if left == null or right == null:
		return {}
	return {"type": "compare", "left": left, "op": c["op"], "right": right}

# Number or value expression, or null when there is no match.
func _value(v) -> Variant:
	if typeof(v) in [TYPE_INT, TYPE_FLOAT]:
		return int(v)
	if typeof(v) != TYPE_DICTIONARY:
		return null
	match str(v.get("kind", "")):
		"journalCount":
			if typeof(v.get("where")) == TYPE_ARRAY and not v["where"].is_empty():
				return null
			var round_only = str(v.get("period", "game")) == "thisRound"
			var enemy = str(v.get("side", "ally")) == "enemy"
			match str(v.get("entry", "")):
				"played":
					return {"counter": ("enemy_" if enemy else "") + "cards_played" + ("_round" if round_only else "")}
				"drawn":
					if not enemy and not round_only:
						return {"counter": "cards_drawn"}
			return null
		"sum":
			var parts = []
			for x in v.get("values", []):
				var y = _value(x)
				if y == null:
					return null
				parts.append(y)
			return {"add": parts} if not parts.is_empty() else 0
	return null

func _target(to) -> String:
	if typeof(to) != TYPE_DICTIONARY:
		return ""
	match str(to.get("ref", "")):
		"nexus":
			return "enemy_nexus" if str(to.get("side", "")) == "enemy" else "own_nexus"
		"self":
			return "self"
		"target":
			return "chosen" if int(to.get("index", 0)) == 0 else ""
		"eventSubject":
			return "event_unit"
		"all":
			var f = to.get("filter", {})
			if typeof(f) != TYPE_DICTIONARY or (typeof(f.get("where")) == TYPE_ARRAY and not f["where"].is_empty()):
				return ""
			if f.has("kinds") and not f["kinds"].has("unit"):
				return ""
			match str(f.get("side", "")):
				"enemy":
					return "all_enemies"
				"ally":
					return "all_allies"
			return "all_units"
	return ""

func _card_target(t) -> String:
	var f = t.get("filter", {}) if typeof(t) == TYPE_DICTIONARY else {}
	var side = str(f.get("side", ""))
	var landmark = typeof(f.get("kinds")) == TYPE_ARRAY and f["kinds"].has("landmark") and not f["kinds"].has("unit")
	var prefix = "enemy" if side == "enemy" else ("ally" if side == "ally" else "any")
	return prefix + ("_landmark" if landmark else "_unit")

func _effects(list, where, owner_type) -> Array:
	var out = []
	if typeof(list) != TYPE_ARRAY:
		return out
	for e in list:
		var mapped = _effect(e, owner_type)
		if mapped.is_empty():
			report.append("%s: effect %s has no match; left out" % [where, str(e.get("op", "?")) if typeof(e) == TYPE_DICTIONARY else "?"])
			continue
		out.append(mapped)
	return out

func _effect(e, owner_type) -> Dictionary:
	if typeof(e) != TYPE_DICTIONARY:
		return {}
	var target = _target(e.get("to"))
	match str(e.get("op", "")):
		"dealDamage", "heal", "drain":
			var amount = _value(e.get("amount", 0))
			if target == "" or amount == null:
				return {}
			return {"op": {"dealDamage": "damage", "heal": "heal", "drain": "drain"}[e["op"]], "target": target, "amount": amount}
		"buffStats":
			if target == "" or target.ends_with("nexus"):
				return {}
			return {"op": "buff", "target": target, "power": int(e.get("attack", 0)), "health": int(e.get("health", 0)),
				"duration": "permanent" if str(e.get("duration", "permanent")) == "permanent" else "round"}
		"grantKeyword":
			if target == "" or target.ends_with("nexus"):
				return {}
			var kw = str(e.get("keyword", ""))
			if kw == "stun":
				return {"op": "stun", "target": target}
			if kw == "frostbite":
				return {"op": "frostbite", "target": target}
			var mapped = _keyword(kw, "grant")
			if mapped == "":
				return {}
			return {"op": "grant_keyword", "target": target, "keyword": mapped,
				"duration": "permanent" if str(e.get("duration", "permanent")) == "permanent" else "round"}
		"drawCards":
			var out = {"op": "draw", "amount": max(1, int(e.get("count", 1)))}
			if str(e.get("player", "ally")) == "enemy":
				out["side"] = "enemy"
			var only = _only_card(e.get("where", []))
			if only == null:
				return {}
			if only != "":
				out["card"] = card_id(only)
			return out
		"createCard":
			var where_to = str(e.get("to", "hand"))
			var id = card_id(e.get("card", ""))
			if where_to == "hand":
				return {"op": "create", "card": id}
			if where_to.begins_with("deck"):
				return {"op": "shuffle_into_deck", "card": id}
			return {}
		"summonUnit":
			return {"op": "summon", "card": card_id(e.get("card", ""))}
		"gainSpellMana":
			return {"op": "gain_spell_mana", "amount": max(1, int(e.get("amount", 1)))}
		"gainAttackToken":
			return {"op": "rally"}
		"changeCost":
			var to = e.get("to", {})
			var f = to.get("filter", {}) if typeof(to) == TYPE_DICTIONARY else {}
			if typeof(f) != TYPE_DICTIONARY or str(f.get("side", "ally")) != "ally":
				return {}
			var only = _only_card(f.get("where", []))
			if only == null:
				return {}
			var out = {"op": "reduce_cost", "cards": "hand", "amount": -int(e.get("delta", 0))}
			if only != "":
				out["card"] = card_id(only)
			if typeof(f.get("kinds")) == TYPE_ARRAY and f["kinds"].has("deckCard"):
				out["deck"] = true
			return out
		"emblem":
			if not emblems.has(str(e.get("card", ""))):
				return {}
			var out = {"op": "gain_power", "power_id": emblems[e["card"]]}
			if e.get("once", false):
				out["unique"] = true
			return out
		"endEmblem":
			return {"op": "lose_power"} if owner_type == "power" else {}
		"destroy":
			if target == "self":
				return {"op": "destroy_landmark", "target": "self"} if owner_type == "landmark" else {"op": "kill", "target": "self"}
			return {} if target == "" or target.ends_with("nexus") else {"op": "kill", "target": target}
	return {}

# The one card a filter names ("" when it names none, null when it uses something else).
func _only_card(where) -> Variant:
	if typeof(where) != TYPE_ARRAY or where.is_empty():
		return ""
	if where.size() == 1 and typeof(where[0]) == TYPE_DICTIONARY and where[0].get("kind", "") == "card" and where[0].get("cards", []).size() == 1:
		return str(where[0]["cards"][0])
	return null

# Removes effects that name cards which did not come over.
func _prune(c, made):
	var lists = []
	if c.has("effects"):
		lists.append(c["effects"])
	for a in c.get("abilities", []):
		lists.append(a["effects"])
	for list in lists:
		for e in list.duplicate():
			if e.has("card") and not made.has(e["card"]):
				report.append("%s: an effect names a card that was left out; removed" % c["name"])
				list.erase(e)
	if c.has("level_up") and not made.has(c["level_up"]["into"]):
		c.erase("level_up")
	if c.has("abilities"):
		c["abilities"] = c["abilities"].filter(func(a): return not a["effects"].is_empty())

# ---------- art ----------
func _image_key(c):
	var look = c.get("art", {})
	if typeof(look) != TYPE_DICTIONARY:
		return ""
	var ref = str(look.get("image", ""))
	return ref.get_slice(":", 1) if ref.contains(":") else ref

# The image's path inside our pack ("" when it has none). The type comes from the file's bytes, not its name.
func _image(c, images) -> String:
	var key = _image_key(c)
	if key == "" or not images.has(key):
		return ""
	var ext = image_type(images[key])
	if ext == "":
		report.append("%s: its image is not a PNG, JPEG or WebP file; left out" % str(c.get("name", "")))
		return ""
	return "images/%s.%s" % [slug(key, 60), ext]

static func image_type(bytes) -> String:
	if bytes.size() >= 12 and bytes.slice(0, 4).get_string_from_ascii() == "RIFF" and bytes.slice(8, 12).get_string_from_ascii() == "WEBP":
		return "webp"
	if bytes.size() >= 8 and bytes[0] == 0x89 and bytes.slice(1, 4).get_string_from_ascii() == "PNG":
		return "png"
	if bytes.size() >= 3 and bytes[0] == 0xFF and bytes[1] == 0xD8 and bytes[2] == 0xFF:
		return "jpg"
	return ""

# ---------- decks and champions ----------
# Reads "3x Name [card_id]" lines. Cards that did not come over are skipped and reported.
func _deck(text, made) -> Dictionary:
	if str(text).strip_edges() == "":
		return {}
	var cards = {}
	var champ = ""
	var rx = RegEx.new()
	rx.compile("^\\s*(\\d+)\\s*[xX]?\\s+.*\\[([A-Za-z0-9_\\-]+)\\]\\s*$")
	for line in str(text).split("\n"):
		var m = rx.search(line)
		if m == null:
			continue
		var id = card_id(m.get_string(2))
		if not made.has(id) or made[id].get("token", false):
			report.append("Deck list: %s is not in the pack; skipped" % m.get_string(2))
			continue
		cards[id] = clamp(int(cards.get(id, 0)) + int(m.get_string(1)), 1, 6)
		if made[id].get("champion", false) and champ == "":
			champ = id
	if cards.is_empty():
		return {}
	var deck = {"id": "%s:deck" % pid, "name": pack_name, "cards": cards}
	if champ != "":
		deck["champion"] = champ
	return deck

# Without a deck list: 3 copies of the champion and 2 of each other collectible card, up to 40 cards.
func _auto_deck(champ, made) -> Dictionary:
	var cards = {champ: 3}
	var total = 3
	var ids = made.keys()
	ids.sort()
	for id in ids:
		var c = made[id]
		if id == champ or c.get("token", false) or c.get("champion", false):
			continue
		if total >= DECK_SIZE:
			break
		cards[id] = 2
		total += 2
	if total < 10:
		return {}
	return {"id": "%s:deck_%s" % [pid, champ.get_slice(":", 1)], "name": _short_name(made[champ]["name"]), "champion": champ, "cards": cards}

# Astralab packs have no star powers, so imported champions get a plain six-star path (Nexus, gold, healing).
# Star powers can be added in the studio.
func _constellation(champ) -> Dictionary:
	var steps = [{"max_nexus": 1}, {"start_gold": 5}, {"max_nexus": 2}, {"heal_bonus": 1}, {"start_gold": 10}, {"max_nexus": 3}]
	var costs = [{"fragments": 10}, {"fragments": 25}, {"fragments": 50, "star_crystals": 1}, {"fragments": 80, "star_crystals": 2},
		{"fragments": 120, "star_crystals": 3}, {"fragments": 200, "nova_crystals": 1}]
	var nodes = []
	for i in range(6):
		nodes.append({"id": "s%d" % (i + 1), "name": "%d Star%s" % [i + 1, "" if i == 0 else "s"], "kind": "star", "star": i + 1,
			"x": i, "y": 1, "requires": [] if i == 0 else ["s%d" % i], "cost": costs[i], "effect": steps[i]})
	return {"id": champ["id"].replace(":champ_", ":const_"), "name": champ["name"] + " Path", "champion": champ["id"], "default": true, "nodes": nodes}

static func _short_name(name):
	for sep in [" – ", " — ", " - ", ", "]:
		if name.contains(sep):
			return name.get_slice(sep, 0)
	return name

static func _first_sentence(text):
	var i = text.find(". ")
	return text.substr(0, i + 1) if i > 0 else text

# ---------- installing ----------
# Writes the converted pack to <packs_root>/<id>/ (json files, images/ and import_report.txt).
# An installed pack with the same id is replaced only when `replace` is true.
func install(result, packs_root, replace = false) -> Dictionary:
	if result.has("error"):
		return {"ok": false, "error": result["error"]}
	var dir = "%s/%s" % [packs_root, result["id"]]
	if DirAccess.dir_exists_absolute(dir):
		if not replace:
			return {"ok": false, "error": "A pack called %s is installed already." % result["id"]}
		_clear(dir)
	DirAccess.make_dir_recursive_absolute(dir + "/images")
	_write_json(dir + "/pack.json", result["manifest"])
	for kind in result["content"]:
		_write_json("%s/%s.json" % [dir, kind], {"schema_version": 1, kind: result["content"][kind]})
	for path in result["images"]:
		var f = FileAccess.open("%s/%s" % [dir, path], FileAccess.WRITE)
		if f != null:
			f.store_buffer(result["images"][path])
			f.close()
	var r = FileAccess.open(dir + "/import_report.txt", FileAccess.WRITE)
	if r != null:
		r.store_string("Imported from an Astralab pack.\n" + ("Nothing was left out or changed." if result["report"].is_empty() else "\n".join(PackedStringArray(result["report"]))) + "\n")
		r.close()
	return {"ok": true, "id": result["id"], "error": ""}

static func _write_json(path, data):
	var f = FileAccess.open(path, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(data, "  "))
		f.close()

static func _clear(dir):
	for d in DirAccess.get_directories_at(dir):
		_clear("%s/%s" % [dir, d])
		DirAccess.remove_absolute("%s/%s" % [dir, d])
	for f in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute("%s/%s" % [dir, f])
