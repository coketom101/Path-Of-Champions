extends RefCounted
# In-game content validator. Imported and studio-made content is untrusted: every entry is checked
# against the vocabulary and the loaded database before the game uses it. Returns readable errors.
const Vocab = preload("res://src/content/vocabulary.gd")
const ChampionFilters = preload("res://src/content/champion_filters.gd")
const MAX_DEPTH = 8

var db
var errors = []
var where = ""
var keyword_ids = {}
var _extra = {}   # the pack's own entries while validate() runs (value expressions can name a pack keyword)

func _init(card_db):
	db = card_db
	for k in db.keywords:
		keyword_ids[k] = true

func _err(msg):
	errors.append("%s: %s" % [where, msg])

# Pack images: "images/<name>.<png|jpg|jpeg|webp>", lowercase letters, digits, _ and -; nothing outside the pack.
static func valid_image_path(path):
	if typeof(path) != TYPE_STRING or not path.begins_with("images/") or path.length() > 80:
		return false
	var name = path.substr(7)
	var ext = name.get_extension()
	if not ext in ["png", "jpg", "jpeg", "webp"] or name.get_basename() == "":
		return false
	for ch in name.get_basename():
		if not ((ch >= "a" and ch <= "z") or (ch >= "0" and ch <= "9") or ch == "_" or ch == "-"):
			return false
	return true

# Music files: a relative path to an .ogg, at most one folder deep ("music/theme.ogg" in a pack,
# "core/menu_main.ogg" in the base game), lowercase letters, digits, _ and -; nothing outside the folder.
static func valid_music_path(path):
	if typeof(path) != TYPE_STRING or path.length() > 80 or path.get_extension() != "ogg":
		return false
	var parts = path.get_basename().split("/")
	if parts.size() > 2:
		return false
	for part in parts:
		if part == "":
			return false
		for ch in part:
			if not ((ch >= "a" and ch <= "z") or (ch >= "0" and ch <= "9") or ch == "_" or ch == "-"):
				return false
	return true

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

static func _subtype_name(s):
	return _counter_name(s) and s.length() <= 30

static func _counter_name(s):
	if s == "" or s.length() > 40 or not (s[0] >= "a" and s[0] <= "z"):
		return false
	for ch in s:
		if not ((ch >= "a" and ch <= "z") or (ch >= "0" and ch <= "9") or ch == "_"):
			return false
	return true

func _is_int(v):
	return typeof(v) == TYPE_INT or (typeof(v) == TYPE_FLOAT and v == floor(v))

# `extra` holds entries from the pack being checked, so new entries can refer to each other.
func validate(kind, entry, extra = {}) -> Array:
	errors = []
	_extra = extra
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
		"items":
			_item(entry, extra)
			_image_field(entry)
		"economy":
			_economy(entry, extra)
		"quests":
			_quest(entry, extra)
		"powers", "relics":
			_power(entry, extra)
			_image_field(entry)
		"decks":
			_deck(entry, extra)
		"encounters":
			_encounter(entry, extra)
		"champions":
			_champion(entry, extra)
		"constellations":
			_constellation(entry, extra)
		"adventures":
			_adventure(entry, extra)
		"music":
			_music(entry)
		"stops":
			_stop(entry, extra)
		"relic_sets":
			_relic_set(entry, extra)
		"journeys":
			_journey(entry, extra)
		"curses":
			_curse(entry, extra)
		"duos":
			_duo(entry, extra)
		"marks":
			_mark(entry, extra)
		"keywords":
			_image_field(entry)
			# Pack keywords: a name, rules text and optional abilities that every unit with the keyword has.
			if typeof(entry.get("text")) != TYPE_STRING:
				_err("needs text")
			for key in entry:
				if not key in KEYWORD_KEYS:
					_err("keywords only have " + ", ".join(PackedStringArray(KEYWORD_KEYS)))
			if entry.has("stat_per_stack") and typeof(entry["stat_per_stack"]) != TYPE_DICTIONARY:
				_err("stat_per_stack must be {power, health}")
			if entry.has("board_fx") and not preload("res://src/ui/keyword_fx.gd").LOOKS.has(str(entry["board_fx"])):
				_err("board_fx must be one of the board looks: " + ", ".join(PackedStringArray(preload("res://src/ui/keyword_fx.gd").ORDER)))
			if entry.has("stat_from_count") and (typeof(entry["stat_from_count"]) != TYPE_DICTIONARY or not Vocab.COUNTS.has(entry["stat_from_count"].get("count", ""))):
				_err("stat_from_count must be {count, minus, power, health} with a known count")
			if entry.has("abilities"):
				if typeof(entry["abilities"]) != TYPE_ARRAY:
					_err("abilities must be a list")
				else:
					_abilities(entry["abilities"], extra)
		_:
			_err("this content type cannot be checked in game yet")
	return errors

# id, name, text, abilities; stacking (a count on the unit), harmful (Cleanse removes it),
# ai_value (how much the AI likes one, per stack; negative for curses), stat_per_stack ({power, health}),
# board_fx (the look a unit with it shows on the board, src/ui/keyword_fx.gd).
const KEYWORD_KEYS = ["id", "name", "text", "abilities", "stacking", "harmful", "ai_value", "stat_per_stack", "stat_from_count", "board_fx", "image", "hand_growth"]

func _is_keyword(kw, extra):
	return keyword_ids.has(kw) or db.keywords.has(kw) or extra.get("keywords", {}).has(kw)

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
	if not _is_int(c.get("cost")) or int(c.get("cost", -1)) < 0 or int(c.get("cost", 0)) > 100:
		_err("cost must be a whole number from 0 to 100")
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
			var many = c.get("targets", [])
			_picks = many.size() if typeof(many) == TYPE_ARRAY else 0
			var first = many[0] if _picks > 0 else c.get("target", "")
			_effects(c["effects"], extra, 0, str(first))
			_picks = 0
		if c.has("target") and not Vocab.CARD_TARGETS.has(c["target"]):
			_err("unknown spell target " + str(c["target"]))
		if c.has("targets"):
			if typeof(c["targets"]) != TYPE_ARRAY or c["targets"].size() < 2 or c["targets"].size() > 3:
				_err("targets lists 2 or 3 target kinds")
			elif c["targets"].any(func(x): return not Vocab.CARD_TARGETS.has(x)):
				_err("unknown spell target in " + str(c["targets"]))
		if c.has("champion_spell_of"):
			var champ = db.cards.get(c["champion_spell_of"], extra.get("cards", {}).get(c["champion_spell_of"], {}))
			if not champ.get("champion", false):
				_err("champion_spell_of must name a champion card")
	elif c.has("effects") or c.has("speed") or c.has("targets") or c.has("champion_spell_of"):
		_err("only spells have speed, effects, targets and champion_spell_of")
	if t == "landmark" and c.has("countdown") and (not _is_int(c["countdown"]) or int(c["countdown"]) < 1):
		_err("countdown must be 1 or more")
	for kw in c.get("keywords", []):
		if not _is_keyword(kw, extra):
			_err("unknown keyword " + str(kw))
	if c.has("art"):
		var look = c["art"]
		if typeof(look) != TYPE_DICTIONARY:
			_err("art must be an object with motif and hue")
		else:
			for key in look:
				if not key in ["motif", "hue", "image"]:
					_err("unknown art field " + str(key))
			if look.has("image") and not valid_image_path(look["image"]):
				_err("art image must be a .png, .jpg or .webp file inside the pack's images folder")
			if look.has("motif") and not Vocab.ART_MOTIFS.has(look["motif"]):
				_err("unknown art motif " + str(look["motif"]))
			if look.has("hue") and (not _is_int(look["hue"]) or int(look["hue"]) < 0 or int(look["hue"]) > 359):
				_err("art hue must be a whole number from 0 to 359")
	if c.has("rarity") and not Vocab.RARITIES.has(c["rarity"]):
		_err("rarity must be one of " + str(Vocab.RARITIES))
	for key in [["region", 40], ["flavor", 300]]:
		if c.has(key[0]) and (typeof(c[key[0]]) != TYPE_STRING or str(c[key[0]]).length() > key[1]):
			_err("%s must be text of up to %d characters" % [key[0], key[1]])
	if c.has("subtypes"):
		var subs = c["subtypes"]
		if typeof(subs) != TYPE_ARRAY or subs.size() > 4:
			_err("subtypes must be a list of up to 4 words")
		else:
			for st in subs:
				if typeof(st) != TYPE_STRING or not _subtype_name(st):
					_err("subtype %s must be a lowercase word (a-z, 0-9, _)" % str(st))
	_abilities(c.get("abilities", []), extra)
	if c.has("level_up"):
		var lu = c["level_up"]
		var counter = str(lu.get("counter", ""))
		if not Vocab.LEVEL_COUNTERS.has(counter) and not _counter_name(counter):
			_err("level-up counter must be a built-in counter or a custom counter name (a-z, 0-9, _)")
		if not _is_int(lu.get("at_least")) or int(lu.get("at_least", 0)) < 1:
			_err("level-up needs at_least 1 or more")
		_card_ref(lu.get("into", ""), extra, true)
	if c.has("level_paths"):
		_level_paths(c, extra)

# Branching level-ups: each path is a level_up rule with an id, plus an optional power or conditions that open it.
func _level_paths(c, extra):
	var list = c["level_paths"]
	if c.has("level_up"):
		_err("use level_up or level_paths, not both")
	if typeof(list) != TYPE_ARRAY or list.is_empty() or list.size() > 6:
		_err("level_paths must be a list of 1 to 6 paths")
		return
	var seen = {}
	for path in list:
		if typeof(path) != TYPE_DICTIONARY:
			_err("each level path must be an object")
			continue
		var pid = str(path.get("id", ""))
		if not _counter_name(pid):
			_err("level path id must be a lowercase word (a-z, 0-9, _)")
		elif seen.has(pid):
			_err("level path %s is listed twice" % pid)
		seen[pid] = true
		var counter = str(path.get("counter", ""))
		if not Vocab.LEVEL_COUNTERS.has(counter) and not _counter_name(counter):
			_err("level path %s: counter must be a built-in counter or a custom counter name" % pid)
		if not _is_int(path.get("at_least")) or int(path.get("at_least", 0)) < 1:
			_err("level path %s needs at_least 1 or more" % pid)
		_card_ref(path.get("into", ""), extra, true)
		if str(path.get("requires_power", "")) != "" and not _is_power(path["requires_power"], extra):
			_err("level path %s requires unknown power %s" % [pid, path["requires_power"]])
		if path.has("conditions"):
			if typeof(path["conditions"]) != TYPE_ARRAY:
				_err("level path %s: conditions must be a list" % pid)
			else:
				_conditions(path["conditions"], extra, 1)
		for k in path:
			if not ["id", "name", "text", "counter", "at_least", "into", "requires_power", "conditions"].has(k):
				_err("level path %s does not use %s" % [pid, k])

# A list of {card, item} pairs (level rewards, stars, enemy decks): both must exist and the item must fit the card.
func _card_items(list, w, extra):
	if typeof(list) != TYPE_ARRAY:
		_err(w + ": items must be a list of {card, item}")
		return
	for p in list:
		if typeof(p) != TYPE_DICTIONARY:
			_err(w + ": each item entry needs a card and an item")
			continue
		var cid = p.get("card", "")
		var iid = p.get("item", "")
		if not _has(null, cid, extra, "cards"):
			_err("%s: unknown card %s" % [w, cid])
		elif not _has(null, iid, extra, "items"):
			_err("%s: unknown item %s" % [w, iid])
		else:
			var c = db.cards.get(cid, extra.get("cards", {}).get(cid, {}))
			var it = db.items.get(iid, extra.get("items", {}).get(iid, {}))
			var slot = "champion" if c.get("type", "") == "unit" and c.get("champion", false) else c.get("type", "")
			if not it.get("applies_to", []).has(slot):
				_err("%s: %s cannot go on %s" % [w, it.get("name", iid), c.get("name", cid)])

# Reward profiles (economy.json): what adventures pay out in currencies and relics.
func _economy(e, extra):
	if e.has("multiplier") and not _int_range(e["multiplier"], 1, 100):
		_err("multiplier must be 1 to 100")
	if e.has("wild_fragment_substitute") and typeof(e["wild_fragment_substitute"]) != TYPE_BOOL:
		_err("wild_fragment_substitute must be true or false")
	_bundle(e.get("per_battle_win", {}), "per battle win", extra, false)
	var d = e.get("default_rewards", {})
	if typeof(d) != TYPE_DICTIONARY:
		_err("default_rewards must be an object")
	else:
		_outcomes(d, "default", extra)
	for key in ["relic_upgrades", "duplicates", "vault", "first_win", "comeback"]:
		if e.has(key) and typeof(e[key]) != TYPE_DICTIONARY:
			_err(key + " must be an object")
	# Flawless victories (no Nexus damage taken in a won adventure battle) pay adventure gold (main.flawless_gold).
	if e.has("flawless"):
		var fl = e["flawless"]
		if typeof(fl) != TYPE_DICTIONARY:
			_err("flawless must be an object")
		else:
			for k in fl:
				if k != "gold":
					_err("flawless has only gold")
				elif not _int_range(fl[k], 0, 1000):
					_err("flawless gold must be 0 to 1000")
	if e.has("revive_full_health") and typeof(e["revive_full_health"]) != TYPE_BOOL:
		_err("revive_full_health must be true or false")
	if e.has("item_scope") and not e["item_scope"] in ["card", "all_copies"]:
		_err("item_scope must be card or all_copies")
	# First victory per champion and adventure, and the comeback boon after an early loss (progression.gd).
	if typeof(e.get("first_win", {})) == TYPE_DICTIONARY:
		for k in e.get("first_win", {}):
			if k in ["rewards", "per_difficulty"]:
				_bundle(e["first_win"][k], "first_win " + k, extra, false)
			else:
				_err("first_win has rewards and per_difficulty")
	if typeof(e.get("comeback", {})) == TYPE_DICTIONARY:
		var cb = e.get("comeback", {})
		for k in cb:
			if k in ["max_wins", "count", "rerolls"]:
				if not _int_range(cb[k], 0, 10):
					_err("comeback %s must be 0 to 10" % k)
			elif k == "rarity":
				if not cb[k] in ["common", "rare", "epic", "legendary"]:
					_err("comeback rarity must be common, rare, epic or legendary")
			else:
				_err("comeback has max_wins, count, rarity and rerolls")
	if typeof(e.get("vault", {})) == TYPE_DICTIONARY:
		var last = -1
		for t in e.get("vault", {}).get("tiers", []):
			if typeof(t) != TYPE_DICTIONARY or not _int_range(t.get("points"), last + 1, 100000):
				_err("vault tiers need points that rise from tier to tier")
				break
			last = int(t["points"])
			_bundle(t.get("rewards", {}), "vault tier", extra, false)
	if typeof(e.get("relic_upgrades", {})) == TYPE_DICTIONARY and e.get("relic_upgrades", {}).has("max_rank") \
			and not _int_range(e["relic_upgrades"]["max_rank"], 1, 5):
		_err("relic_upgrades max_rank must be 1 to 5")
	var per = e.get("adventure_rewards", {})
	if typeof(per) != TYPE_DICTIONARY:
		_err("adventure_rewards must be an object")
		return
	for adv in per:
		if not _has(null, adv, extra, "adventures"):
			_err("unknown adventure " + str(adv))
		if typeof(per[adv]) != TYPE_DICTIONARY:
			_err(str(adv) + ": rewards must be an object")
		else:
			_outcomes(per[adv], str(adv), extra)
	for key in e:
		if not key in ["id", "name", "multiplier", "wild_fragment_substitute", "per_battle_win", "default_rewards", "adventure_rewards",
				"relic_upgrades", "duplicates", "vault", "first_win", "comeback", "item_scope", "revive_full_health", "flawless"]:
			_err("unknown field " + str(key))

func _quest(q, extra):
	if typeof(q.get("text")) != TYPE_STRING:
		_err("needs text")
	if not Vocab.QUEST_PERIODS.has(q.get("period", "")):
		_err("period must be one of %s" % [Vocab.QUEST_PERIODS])
	if not Vocab.GOAL_STATS.has(q.get("stat", "")):
		_err("unknown stat " + str(q.get("stat")))
	if not _int_range(q.get("target", 0), 1, 100000):
		_err("target must be 1 to 100000")
	if q.get("champion", "") != "" and not _has(null, q["champion"], extra, "champions"):
		_err("unknown champion " + str(q["champion"]))
	if q.get("adventure", "") != "" and not _has(null, q["adventure"], extra, "adventures"):
		_err("unknown adventure " + str(q["adventure"]))
	if q.get("mode", "") != "" and not db.modes.has(q["mode"]):
		_err("unknown mode " + str(q["mode"]))
	if q.has("region") and typeof(q["region"]) != TYPE_STRING:
		_err("region must be text")
	var period = q.get("period", "")
	if Vocab.STATE_GOAL_STATS.has(q.get("stat", "")) and period != "achievement":
		_err("%s can only be counted by an achievement" % q["stat"])
	if (q.get("region", "") != "" or q.get("mode", "") != "") and (q.get("champion", "") != "" or q.get("adventure", "") != ""):
		_err("region and mode can't be combined with a champion or adventure")
	if q.get("region", "") != "" and q.get("mode", "") != "":
		_err("use region or mode, not both")
	if q.has("each_champion"):
		if typeof(q["each_champion"]) != TYPE_BOOL:
			_err("each_champion must be true or false")
		elif q["each_champion"] and (period != "achievement" or q.get("champion", "") != ""):
			_err("each_champion is for achievements without a champion")
	if q.has("pick"):
		if not Vocab.QUEST_PICKS.has(q["pick"]):
			_err("pick must be one of %s" % [Vocab.QUEST_PICKS])
		elif period == "achievement":
			_err("pick is for daily, weekly and monthly quests")
		elif q.get(q["pick"], "") != "":
			_err("pick %s and a fixed %s can't be used together" % [q["pick"], q["pick"]])
		elif q["pick"] == "region" and q.get("mode", "") != "" or q["pick"] != "region" and (q.get("region", "") != "" or q.get("mode", "") != ""):
			_err("pick can't be combined with a region or mode")
	if q.has("weight") and not _int_range(q["weight"], 1, 100):
		_err("weight must be 1 to 100")
	if q.has("weekdays"):
		if period != "daily" or typeof(q["weekdays"]) != TYPE_ARRAY or q["weekdays"].is_empty() or q["weekdays"].any(func(d): return not Vocab.WEEKDAYS.has(d)):
			_err("weekdays: a daily quest's list of %s" % [Vocab.WEEKDAYS])
	var rw = q.get("reward", {})
	if typeof(rw) != TYPE_DICTIONARY:
		_err("reward must be an object")
	else:
		if rw.has("legend_xp") and not _int_range(rw["legend_xp"], 0, 100000):
			_err("legend_xp must be 0 to 100000")
		var rest = rw.duplicate()
		rest.erase("legend_xp")
		_bundle(rest, "reward", extra, true)
	for key in q:
		if not key in ["id", "name", "text", "period", "stat", "target", "champion", "adventure", "region", "mode", "each_champion", "pick", "weight", "weekdays", "reward", "order"]:
			_err("unknown field " + str(key))

func _outcomes(t, w, extra):
	for k in t:
		if not k in ["win", "loss"]:
			_err("%s: outcome must be win or loss, not %s" % [w, k])
		else:
			_bundle(t[k], "%s %s" % [w, k], extra, k == "win")

# A payout: currency amounts, plus relic ids on a win.
func _bundle(b, w, extra, relics_ok):
	if typeof(b) != TYPE_DICTIONARY:
		_err(w + ": must be an object")
		return
	for k in b:
		if k == "relics" and relics_ok:
			for rid in _ids_list(b[k], w + " relics"):
				if not _has(null, rid, extra, "relics"):
					_err("%s: unknown relic %s" % [w, rid])
		elif not Vocab.CURRENCIES.has(k):
			_err("%s: unknown currency %s" % [w, k])
		elif not _int_range(b[k], 0, 100000):
			_err("%s: %s must be 0 to 100000" % [w, k])

func _item(it, extra):
	if not Vocab.RARITIES.has(it.get("rarity", "")):
		_err("unknown rarity")
	if typeof(it.get("text")) != TYPE_STRING:
		_err("needs text")
	var slots = it.get("applies_to", [])
	if typeof(slots) != TYPE_ARRAY or slots.is_empty():
		_err("needs at least one card kind it can go on")
		slots = []
	for slot in slots:
		if not Vocab.ITEM_SLOTS.has(slot):
			_err("unknown card kind " + str(slot))
	for key in ["power", "health", "cost", "countdown"]:
		if it.has(key) and (not _is_int(it[key]) or abs(int(it[key])) > 9):
			_err("%s must be a whole number from -9 to 9" % key)
	if it.has("upgrades_to") and not _has(null, it["upgrades_to"], extra, "items"):
		_err("upgrades_to: unknown item " + str(it["upgrades_to"]))
	if it.has("countdown") and slots != ["landmark"]:
		_err("countdown changes fit landmark items only")
	for kw in it.get("keywords", []):
		if not keyword_ids.has(kw):
			_err("unknown keyword " + str(kw))
	var spell_only = slots == ["spell"]
	if it.has("effects") or it.get("cast_again", false):
		if not spell_only:
			_err("spell effects only fit items that go on spells only")
		elif it.has("effects"):
			_effects(it["effects"], extra, 0, "")
	if it.has("abilities"):
		if slots.has("spell"):
			_err("abilities do not fit spells")
		else:
			_abilities(it["abilities"], extra)
	if it.has("champion") and not _has(null, it["champion"], extra, "champions"):
		_err("unknown champion " + str(it["champion"]))
	for key in it:
		if not key in ["id", "name", "rarity", "text", "applies_to", "champion", "power", "health", "cost", "countdown", "keywords", "abilities", "effects", "cast_again", "archetype", "ladder", "upgrades_to", "image"]:
			_err("unknown field " + str(key))

# Relics, powers, card items and keywords may name a picture in the pack: "image": "images/<name>.png".
func _image_field(e):
	if e.has("image") and not valid_image_path(e["image"]):
		_err("image must be a .png, .jpg or .webp file inside the pack's images folder")

func _power(p, extra):
	if not Vocab.RARITIES.has(p.get("rarity", "common")):
		_err("unknown rarity")
	# A power with only adventure bonuses (on_gain / after_win) may have no abilities.
	var bonus_only = p.has("on_gain") or p.has("after_win")
	if typeof(p.get("abilities", [])) != TYPE_ARRAY or (p.get("abilities", []).is_empty() and not bonus_only):
		_err("needs at least one ability")
		return
	_abilities(p.get("abilities", []), extra)
	if p.has("champion") and not _has(null, p["champion"], extra, "champions"):
		_err("unknown champion " + str(p["champion"]))
	_power_rules(p, extra)
	# An enemy effect for battle stops: {"nodes": [stop types], "weight": n} (AdventureRun.node_effect).
	if p.has("node_effect"):
		var ne = p["node_effect"]
		if typeof(ne) != TYPE_DICTIONARY:
			_err("node_effect must be an object")
		else:
			for t in _ids_list(ne.get("nodes", []), "node_effect nodes"):
				if not Vocab.COMBAT_NODE_TYPES.has(t):
					_err("node_effect nodes must be encounter, elite or boss")
			if ne.has("weight") and not _int_range(ne["weight"], 0, 100):
				_err("node_effect weight must be 0 to 100")

# Adventure power rules (src/adventure/adventure_run.gd "power rules").
const POWER_BONUS_KEYS = ["gold", "heal", "max_nexus", "rerolls", "revives"]
func _power_rules(p, extra):
	for c in _ids_list(p.get("champions", []), "champions"):
		if not _has(null, c, extra, "champions"):
			_err("unknown champion " + str(c))
	for x in _ids_list(p.get("excludes", []), "excludes"):
		if not _has(null, x, extra, "powers"):
			_err("excludes unknown power " + str(x))
	if typeof(p.get("requires", [])) != TYPE_ARRAY:
		_err("requires must be a list")
	else:
		for r in p.get("requires", []):
			if typeof(r) != TYPE_DICTIONARY or r.is_empty():
				_err("each requirement is an object")
				continue
			for k in r:
				if not k in ["power", "any_power", "deck", "at_least", "powers_at_least"]:
					_err("unknown requirement " + str(k))
			if r.has("power") and not _has(null, r["power"], extra, "powers"):
				_err("requires unknown power " + str(r["power"]))
			for x in _ids_list(r.get("any_power", []), "any_power"):
				if not _has(null, x, extra, "powers"):
					_err("requires unknown power " + str(x))
	for key in ["weight", "stack"]:
		if p.has(key) and not (typeof(p[key]) in [TYPE_INT, TYPE_FLOAT] and float(p[key]) >= 0):
			_err(key + " must be a number of 0 or more")
	if p.has("synergy") and (typeof(p["synergy"]) != TYPE_DICTIONARY or typeof(p["synergy"].get("deck")) != TYPE_STRING):
		_err("synergy needs {deck, at_least, times}")
	for key in ["on_gain", "after_win"]:
		if p.has(key):
			if typeof(p[key]) != TYPE_DICTIONARY:
				_err(key + " must be an object")
				continue
			for k in p[key]:
				if not k in POWER_BONUS_KEYS or not _is_int(p[key][k]):
					_err("%s: %s is not one of %s with a whole number" % [key, k, ", ".join(PackedStringArray(POWER_BONUS_KEYS))])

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
	var first = e.get("first", 0)
	if not (str(first) == "random" or (_is_int(first) and int(first) in [0, 1])):
		_err("first must be 0 (you), 1 (the enemy) or \"random\"")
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
		_card_items(s.get("items", []), side, extra)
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
	if e.has("music"):
		_music_ref(e["music"], "music", extra)
	if not Vocab.AI_LEVELS.has(e.get("enemy", {}).get("ai_level", "normal")):
		_err("ai_level must be easy, normal or hard")
	if not Vocab.PERSONALITIES.has(e.get("enemy", {}).get("personality", "midrange")):
		_err("unknown AI personality")
	_ai_weights(e.get("enemy", {}), "enemy")

# "ai_weights": {weight name: number from 0 to 6} tunes the enemy's personality (Vocab.AI_WEIGHTS).
func _ai_weights(foe, where):
	if not foe.has("ai_weights"):
		return
	var aw = foe["ai_weights"]
	if typeof(aw) != TYPE_DICTIONARY:
		_err(where + ": ai_weights must be an object")
		return
	for k in aw:
		if not Vocab.AI_WEIGHTS.has(k):
			_err("%s: unknown AI weight %s" % [where, k])
		elif not (typeof(aw[k]) == TYPE_INT or typeof(aw[k]) == TYPE_FLOAT) or aw[k] < 0 or aw[k] > 6:
			_err("%s: AI weight %s must be a number from 0 to 6" % [where, k])

func _music(m):
	if not valid_music_path(m.get("file")):
		_err("file must be a relative path to an .ogg file, like music/theme.ogg")
	for key in ["author", "license"]:
		if typeof(m.get(key, "")) != TYPE_STRING or m.get(key, "") == "":
			_err("needs %s (who made it and under which licence)" % key)
	for slot in _ids_list(m.get("slots", []), "slots"):
		if not Vocab.MUSIC_SLOTS.has(slot):
			_err("unknown music slot %s (one of %s)" % [slot, Vocab.MUSIC_SLOTS])
	_ids_list(m.get("regions", []), "regions")
	_ids_list(m.get("adventures", []), "adventures")
	for use in _ids_list(m.get("region_slots", []), "region_slots"):
		if not use in ["map", "battle"]:
			_err("unknown region slot %s (map or battle)" % use)
	if m.has("loop") and typeof(m["loop"]) != TYPE_BOOL:
		_err("loop must be true or false")
	if m.has("loop_offset") and (not typeof(m["loop_offset"]) in [TYPE_INT, TYPE_FLOAT] or float(m["loop_offset"]) < 0.0 or float(m["loop_offset"]) > 3600.0):
		_err("loop_offset must be 0 to 3600 seconds")
	if m.has("volume_db") and (not typeof(m["volume_db"]) in [TYPE_INT, TYPE_FLOAT] or abs(float(m["volume_db"])) > 24.0):
		_err("volume_db must be -24 to 24")
	for key in m:
		if not key in ["id", "name", "author", "license", "source_url", "file", "slots", "regions", "adventures", "region_slots", "loop", "loop_offset", "volume_db", "notes"]:
			_err("unknown field " + str(key))

# An encounter, map node or adventure slot picks music by track id or by slot name ("boss" uses the boss pool).
func _music_ref(v, w, extra):
	if typeof(v) != TYPE_STRING or not (Vocab.MUSIC_SLOTS.has(v) or _has(null, v, extra, "music")):
		_err("%s: unknown music %s (a track id or one of %s)" % [w, str(v), Vocab.MUSIC_SLOTS])

func _adventure_music(am, extra):
	if typeof(am) != TYPE_DICTIONARY:
		_err("music must be an object of slot: track")
		return
	for slot in am:
		if slot == "region":
			if typeof(am[slot]) != TYPE_STRING:
				_err("music region must be text")
		elif not Vocab.MUSIC_SLOTS.has(slot):
			_err("unknown music slot " + str(slot))
		else:
			var list = am[slot] if typeof(am[slot]) == TYPE_ARRAY else [am[slot]]
			for id in list:
				_music_ref(id, "music " + slot, extra)

func _champion(c, extra):
	_card_ref(c.get("card", ""), extra, true)
	if not _has(null, c.get("starter_deck", ""), extra, "decks"):
		_err("needs a known starter deck")
	if not db.progression.has(c.get("progression", "base:default_levels")):
		_err("unknown progression template")
	if c.get("signature_relic", "") != "" and not _has(null, c["signature_relic"], extra, "relics"):
		_err("unknown signature relic")
	var support = _ids_list(c.get("support_cards", []), "support cards")
	if support.size() > 6:
		_err("at most 6 support cards")
	for cid in support:
		_card_ref(cid, extra)
	# Studio champion fields: the champion spell and extra forms (stances, transformations) beyond level-ups.
	if str(c.get("champion_spell", "")) != "":
		_card_ref(c["champion_spell"], extra)
		var sp = db.cards.get(c["champion_spell"], extra.get("cards", {}).get(c["champion_spell"], {}))
		if not sp.is_empty() and sp.get("type", "") != "spell":
			_err("the champion spell must be a spell")
	var forms = _ids_list(c.get("forms", []), "forms")
	if forms.size() > 8:
		_err("at most 8 extra forms")
	for cid in forms:
		_card_ref(cid, extra, true)
	for key in ["region", "homeland", "description"]:
		if c.has(key) and (typeof(c[key]) != TYPE_STRING or c[key].length() > 300):
			_err(key + " must be text (up to 300 letters)")
	# Playstyle category, themes and skill level (src/content/champion_filters.gd).
	if c.has("playstyle") and not ChampionFilters.ids_of(ChampionFilters.CATEGORIES).has(c["playstyle"]):
		_err("playstyle must be one of " + ", ".join(PackedStringArray(ChampionFilters.ids_of(ChampionFilters.CATEGORIES))))
	if c.has("difficulty") and not ChampionFilters.ids_of(ChampionFilters.DIFFICULTIES).has(c["difficulty"]):
		_err("difficulty must be beginner, intermediate or expert")
	if c.has("themes"):
		if typeof(c["themes"]) != TYPE_ARRAY:
			_err("themes must be a list")
		else:
			for t in c["themes"]:
				if not ChampionFilters.ids_of(ChampionFilters.THEMES).has(t):
					_err("unknown theme " + str(t))
	var unlock = c.get("unlock", {})
	if typeof(unlock) != TYPE_DICTIONARY:
		_err("unlock must be an object")
	else:
		for k in unlock:
			if not k in ["adventures_won", "champion_level"]:
				_err("unknown unlock rule " + str(k))
		if unlock.has("adventures_won") and not _int_range(unlock["adventures_won"], 0, 999):
			_err("unlock adventures_won must be 0 to 999")
		var need = unlock.get("champion_level", {})
		if typeof(need) != TYPE_DICTIONARY:
			_err("unlock champion_level must be {champion id: level}")
		else:
			for other in need:
				if other == c.get("id", "") or not _has(null, other, extra, "champions"):
					_err("unlock needs an unknown champion " + str(other))
				elif not _int_range(need[other], 1, 50):
					_err("unlock champion level must be 1 to 50")
	var rewards = c.get("level_rewards", [])
	for r in _ids_list(rewards, "level rewards"):
		if typeof(r) != TYPE_DICTIONARY or typeof(r.get("reward")) != TYPE_DICTIONARY:
			_err("each level reward needs a level and a reward")
			continue
		var w = "level %s reward" % str(r.get("level", "?"))
		if not _int_range(r.get("level", 0), 2, 50):
			_err(w + ": level must be 2 to 50")
		_star_effect(r["reward"], w, extra)

func _is_power(id, extra):
	return _has(null, id, extra, "powers") or _has(null, id, extra, "relics")

func _int_range(v, lo, hi):
	return _is_int(v) and int(v) >= lo and int(v) <= hi

func _ids_list(v, label):
	if typeof(v) != TYPE_ARRAY:
		_err(label + " must be a list")
		return []
	return v

# Constellation: nodes with ids, kind, position, prerequisites, cost and effect. Prerequisites must not loop.
func _constellation(c, extra):
	if not _has(null, c.get("champion", ""), extra, "champions"):
		_err("unknown champion " + str(c.get("champion", "")))
	var list = c.get("nodes")
	if typeof(list) != TYPE_ARRAY or list.is_empty():
		_err("needs at least one node")
		return
	if list.size() > 60:
		_err("at most 60 nodes")
	var nodes = {}
	for n in list:
		if typeof(n) != TYPE_DICTIONARY or typeof(n.get("id")) != TYPE_STRING or n["id"] == "":
			_err("every node needs an id")
			return
		if nodes.has(n["id"]):
			_err("two nodes are called " + n["id"])
		nodes[n["id"]] = n
	for n in list:
		var w = "node " + n["id"]
		if not Vocab.STAR_NODE_KINDS.has(n.get("kind", "")):
			_err("%s: kind must be one of %s" % [w, Vocab.STAR_NODE_KINDS])
		if n.get("kind", "") == "star" and not _int_range(n.get("star", 0), 1, 6):
			_err("%s: a star node needs a star number from 1 to 6" % w)
		if not _int_range(n.get("x", 0), 0, 40) or not _int_range(n.get("y", 0), 0, 20):
			_err("%s: position out of range (x 0-40, y 0-20)" % w)
		for r in _ids_list(n.get("requires", []), w + " requires"):
			if not nodes.has(r):
				_err("%s requires unknown node %s" % [w, r])
			elif r == n["id"]:
				_err("%s requires itself" % w)
		if n.get("replaces", "") != "" and not nodes.has(n["replaces"]):
			_err("%s replaces unknown node %s" % [w, n["replaces"]])
		var cost = n.get("cost", {})
		if typeof(cost) != TYPE_DICTIONARY:
			_err(w + ": cost must be an object")
		else:
			for k in cost:
				if not Vocab.CURRENCIES.has(k):
					_err("%s: unknown currency %s" % [w, k])
				elif not _int_range(cost[k], 0, 100000):
					_err("%s: cost of %s must be 0 to 100000" % [w, k])
		_star_effect(n.get("effect", {}), w, extra)
	var state = {}
	for id in nodes:
		if _loops(id, nodes, "requires", state):
			_err("prerequisites loop back at node " + id)
			break

func _star_effect(e, w, extra):
	if typeof(e) != TYPE_DICTIONARY:
		_err(w + ": effect must be an object")
		return
	for k in e:
		if not Vocab.STAR_EFFECT_KEYS.has(k):
			_err("%s: unknown effect %s" % [w, k])
		elif k == "items":
			_card_items(e[k], w, extra)
		elif k in ["powers", "cards", "relics"]:
			for id in _ids_list(e[k], w + " " + k):
				if k == "cards":
					_card_ref(id, extra)
				elif k == "relics" and not _has(null, id, extra, "relics"):
					_err("%s: unknown relic %s" % [w, id])
				elif k == "powers" and not _is_power(id, extra):
					_err("%s: unknown power %s" % [w, id])
		elif not _int_range(e[k], -100, 100):
			_err("%s: %s must be a whole number" % [w, k])

# Depth-first search for a cycle through `key` links. state: 1 = on the current path, 2 = done.
func _loops(id, nodes, key, state):
	if state.get(id, 0) == 1:
		return true
	if state.get(id, 0) == 2 or not nodes.has(id):
		return false
	state[id] = 1
	for nxt in nodes[id].get(key, []):
		if _loops(nxt, nodes, key, state):
			return true
	state[id] = 2
	return false

# Adventure: champions, start, nodes (type, position, routes), enemies, rewards, events and pools.
# Every stop must be reachable from a start and routes must not loop.
func _adventure(a, extra):
	if not _int_range(a.get("difficulty", 1), 0, 10):
		_err("difficulty must be 0 to 10")
	var req = a.get("unlock", {})
	if typeof(req) != TYPE_DICTIONARY:
		_err("unlock must be an object")
	else:
		if req.has("adventures_won") and not _int_range(req["adventures_won"], 0, 99):
			_err("unlock adventures_won must be 0 to 99")
		for other in _ids_list(req.get("completed", []), "unlock completed"):
			if not _has(null, other, extra, "adventures") and other != a.get("id", ""):
				_err("unlock needs unknown adventure " + str(other))
	if a.has("music"):
		_adventure_music(a["music"], extra)
	for n in a.get("nodes", []) if typeof(a.get("nodes")) == TYPE_ARRAY else []:
		if typeof(n) == TYPE_DICTIONARY and n.has("music"):
			_music_ref(n["music"], "node %s music" % str(n.get("id", "?")), extra)
	for pw in _ids_list(a.get("node_effect_pool", []), "node_effect_pool"):
		if not _is_power(pw, extra):
			_err("node_effect_pool: unknown power " + str(pw))
	if a.has("node_effects") and typeof(a["node_effects"]) != TYPE_BOOL:
		_err("node_effects must be true or false")
	if a.has("stop_tiers") and typeof(a["stop_tiers"]) != TYPE_BOOL:
		_err("stop_tiers must be true or false")
	var scaling = a.get("enemy_scaling", {})
	if typeof(scaling) != TYPE_DICTIONARY:
		_err("enemy_scaling must be an object")
	else:
		for k in scaling:
			if k == "stats_from_powers":
				var sfp = scaling[k]
				if typeof(sfp) != TYPE_DICTIONARY:
					_err("enemy_scaling stats_from_powers must be an object")
					continue
				for k2 in sfp:
					if not Vocab.STATS_FROM_POWERS_KEYS.has(k2) or not typeof(sfp[k2]) in [TYPE_INT, TYPE_FLOAT] or float(sfp[k2]) < 0 or float(sfp[k2]) > 20:
						_err("enemy_scaling stats_from_powers %s must be one of %s, 0 to 20" % [str(k2), Vocab.STATS_FROM_POWERS_KEYS])
				continue
			if not Vocab.ENEMY_SCALING_KEYS.has(k) or not typeof(scaling[k]) in [TYPE_INT, TYPE_FLOAT] or float(scaling[k]) < 0 or float(scaling[k]) > 200:
				_err("enemy_scaling %s must be one of %s, 0 to 200" % [str(k), Vocab.ENEMY_SCALING_KEYS])
	var mut = a.get("mutators", {})
	if typeof(mut) != TYPE_DICTIONARY:
		_err("mutators must be an object")
	else:
		for key in ["enemy_powers", "player_powers"]:
			for pw in _ids_list(mut.get(key, []), "mutators " + key):
				if not _is_power(pw, extra):
					_err("mutators: unknown power " + str(pw))
		if mut.has("enemy_nexus") and not _int_range(mut["enemy_nexus"], -50, 100):
			_err("mutators enemy_nexus must be -50 to 100")
		_card_items(mut.get("enemy_items", []), "mutators", extra)
	var champs = a.get("champions", [])
	if a.has("any_champion") and typeof(a["any_champion"]) != TYPE_BOOL:
		_err("any_champion must be true or false")
	if typeof(champs) != TYPE_ARRAY or (champs.is_empty() and not a.get("any_champion", false)):
		_err("needs at least one champion (or any_champion)")
		champs = []
	for ch in champs:
		if not _has(null, ch, extra, "champions") and not _has(null, ch, extra, "decks"):
			_err("unknown champion " + str(ch))
	var pools = a.get("pools", {})
	if typeof(pools) != TYPE_DICTIONARY:
		_err("pools must be an object")
		pools = {}
	for name in pools:
		for id in _ids_list(pools[name], "pool " + name):
			if name == "items":
				if not _has(null, id, extra, "items"):
					_err("item pool has unknown item " + str(id))
			elif name == "champions":
				if not _has(null, id, extra, "champions"):
					_err("champion pool has unknown champion " + str(id))
			elif _has(null, id, extra, "cards"):
				if db.cards.get(id, extra.get("cards", {}).get(id, {})).get("token", false):
					_err("pool %s contains token %s" % [name, id])
			elif not _is_power(id, extra):
				_err("pool %s has unknown id %s" % [name, id])
	var list = a.get("nodes")
	if typeof(list) != TYPE_ARRAY or list.is_empty():
		_err("needs at least one stop")
		return
	if list.size() > 80:
		_err("at most 80 stops")
	var nodes = {}
	for n in list:
		if typeof(n) != TYPE_DICTIONARY or typeof(n.get("id")) != TYPE_STRING or n["id"] == "":
			_err("every stop needs an id")
			return
		if nodes.has(n["id"]):
			_err("two stops are called " + n["id"])
		nodes[n["id"]] = n
	for n in list:
		var w = "stop " + n["id"]
		var t = n.get("type", "")
		if not Vocab.MAP_NODE_TYPES.has(t):
			_err("%s: type must be one of %s" % [w, Vocab.MAP_NODE_TYPES])
			continue
		if not _int_range(n.get("x", 0), 0, 60) or not _int_range(n.get("y", 0), 0, 20):
			_err(w + ": position out of range (x 0-60, y 0-20)")
		for x in _ids_list(n.get("next", []), w + " next"):
			if not nodes.has(x):
				_err("%s links to unknown stop %s" % [w, x])
		if Vocab.COMBAT_NODE_TYPES.has(t):
			var foe = n.get("enemy", {})
			if typeof(foe) != TYPE_DICTIONARY:
				_err(w + ": enemy must be an object")
				continue
			if typeof(foe.get("cards")) == TYPE_ARRAY:
				for cid in foe["cards"]:
					_card_ref(cid, extra)
			elif not _has(null, foe.get("deck", ""), extra, "decks"):
				_err(w + ": enemy needs a known deck")
			if not _int_range(foe.get("nexus", 20), 1, 200):
				_err(w + ": enemy Nexus must be 1 to 200")
			for pw in _ids_list(foe.get("powers", []), w + " powers"):
				if not _is_power(pw, extra):
					_err("%s: unknown power %s" % [w, pw])
			var fx = str(foe.get("effect", "none"))
			if fx != "none" and not _is_power(fx, extra):
				_err("%s: unknown enemy effect %s" % [w, fx])
			if not Vocab.PERSONALITIES.has(foe.get("personality", "midrange")):
				_err(w + ": unknown AI personality")
			_ai_weights(foe, w)
			if not Vocab.AI_LEVELS.has(foe.get("ai_level", "normal")):
				_err(w + ": ai_level must be easy, normal or hard")
			_card_items(foe.get("items", []), w, extra)
			if foe.has("gems") and not _int_range(foe["gems"], 1, 10):
				_err(w + ": enemy gems must be 1 to 10")
			if foe.has("spell_mana") and not _int_range(foe["spell_mana"], 0, 3):
				_err(w + ": enemy spell mana must be 0 to 3")
			for key in ["hand", "board"]:
				var ids = _ids_list(foe.get(key, []), w + " " + key)
				if ids.size() > (10 if key == "hand" else 6):
					_err("%s: enemy %s is too big" % [w, key])
				for cid in ids:
					_card_ref(cid, extra)
		if n.has("reward"):
			_reward(n["reward"], w, extra, pools)
		if t == "healer" and not _int_range(n.get("heal", 0), 0, 200):
			_err(w + ": heal must be 0 to 200")
		if t == "removal" and not _int_range(n.get("removals", 1), 1, 5):
			_err(w + ": removals must be 1 to 5")
		if n.has("tier") and not Vocab.STOP_TIERS.has(str(n["tier"])):
			_err(w + ": tier must be common, rare or epic")
		if t == "trader":
			if n.has("trader") and not _has(null, str(n["trader"]), extra, "stops"):
				_err("%s: unknown trader %s" % [w, str(n["trader"])])
			if n.has("services"):
				_services(n["services"], w, extra)
		if n.has("secret"):
			var sc = n["secret"]
			if typeof(sc) != TYPE_DICTIONARY or sc.is_empty():
				_err(w + ": secret must be an object of conditions")
			else:
				for k in sc:
					if not Vocab.SECRET_KEYS.has(k):
						_err("%s: unknown secret condition %s" % [w, k])
					elif k == "visited":
						for x in _ids_list(sc[k], w + " secret visited"):
							if not nodes.has(x):
								_err("%s: secret needs unknown stop %s" % [w, x])
					elif k == "flags":
						_ids_list(sc[k], w + " secret flags")
					elif k == "hint":
						if typeof(sc[k]) != TYPE_STRING:
							_err(w + ": secret hint must be text")
					elif not _int_range(sc[k], 0, 999):
						_err("%s: secret %s must be 0 to 999" % [w, k])
		if t == "event":
			var opts = n.get("event", {}).get("options", []) if typeof(n.get("event")) == TYPE_DICTIONARY else []
			if typeof(n.get("event")) == TYPE_DICTIONARY and n["event"].has("art") and typeof(n["event"]["art"]) != TYPE_STRING:
				_err(w + ": an event's art must be a scene picture name")
			if typeof(opts) != TYPE_ARRAY or opts.is_empty():
				_err(w + ": an event needs options")
			else:
				for i in range(opts.size()):
					var o = opts[i]
					if typeof(o) != TYPE_DICTIONARY:
						_err("%s option %d is not an object" % [w, i + 1])
						continue
					_event_option(o, "%s option %d" % [w, i + 1], extra, pools)
	var start = a.get("start", {})
	var starts = start.get("nodes", []) if typeof(start) == TYPE_DICTIONARY else []
	if typeof(starts) != TYPE_ARRAY or starts.is_empty():
		_err("needs a start stop")
		return
	for sid in starts:
		if not nodes.has(sid):
			_err("unknown start stop " + str(sid))
	if not _int_range(start.get("nexus", 20), 1, 200):
		_err("starting Nexus must be 1 to 200")
	var state = {}
	for sid in starts:
		if _loops(sid, nodes, "next", state):
			_err("a route loops back on itself")
			break
	var seen = {}
	var stack = starts.duplicate()
	while not stack.is_empty():
		var id = stack.pop_back()
		if seen.has(id) or not nodes.has(id):
			continue
		seen[id] = true
		stack.append_array(nodes[id].get("next", []))
	for id in nodes:
		if not seen.has(id):
			_err("stop %s cannot be reached from the start" % id)

# One event option: label, cost, reward, and the wayfarer extras (requires, outcomes, fight, flags, text).
func _event_option(o, w, extra, pools):
	_reward(o.get("reward", {}), w, extra, pools)
	_cost(o.get("cost", {}), w)
	var req = o.get("requires", {})
	if typeof(req) != TYPE_DICTIONARY:
		_err(w + ": requires must be an object")
	else:
		for k in req:
			if not Vocab.EVENT_REQUIRES.has(k):
				_err("%s: unknown requirement %s" % [w, k])
			elif k in ["gold", "powers", "nexus"] and not _int_range(req[k], 0, 999):
				_err("%s: requires %s must be 0 to 999" % [w, k])
			elif k == "champion" and not _has(null, str(req[k]), extra, "champions"):
				_err("%s: requires unknown champion %s" % [w, str(req[k])])
			elif k == "relic" and not _has(null, str(req[k]), extra, "relics"):
				_err("%s: requires unknown relic %s" % [w, str(req[k])])
	_ids_list(o.get("flags", []), w + " flags")
	if o.has("outcomes"):
		if typeof(o["outcomes"]) != TYPE_ARRAY or o["outcomes"].is_empty():
			_err(w + ": outcomes must be a list")
		else:
			for j in range(o["outcomes"].size()):
				var oc = o["outcomes"][j]
				var ow = "%s outcome %d" % [w, j + 1]
				if typeof(oc) != TYPE_DICTIONARY:
					_err(ow + " is not an object")
					continue
				if not _int_range(oc.get("weight", 1), 0, 1000):
					_err(ow + ": weight must be 0 to 1000")
				_reward(oc.get("reward", {}), ow, extra, pools)
				_cost(oc.get("cost", {}), ow)
				_ids_list(oc.get("flags", []), ow + " flags")
	if o.has("fight"):
		var f = o["fight"]
		var foe = f.get("enemy", {}) if typeof(f) == TYPE_DICTIONARY else null
		if typeof(foe) != TYPE_DICTIONARY:
			_err(w + ": fight needs an enemy")
		else:
			if typeof(foe.get("cards")) == TYPE_ARRAY:
				for cid in foe["cards"]:
					_card_ref(cid, extra)
			elif not _has(null, foe.get("deck", ""), extra, "decks"):
				_err(w + ": the fight's enemy needs a known deck")
			if not _int_range(foe.get("nexus", 20), 1, 200):
				_err(w + ": the fight's enemy Nexus must be 1 to 200")
			for pw in _ids_list(foe.get("powers", []), w + " fight powers"):
				if not _is_power(pw, extra):
					_err("%s: unknown power %s" % [w, pw])
			_reward(f.get("reward", {}), w + " fight", extra, pools)

func _cost(c, w):
	if typeof(c) != TYPE_DICTIONARY:
		_err(w + ": cost must be an object")
		return
	for k in c:
		if not k in ["gold", "nexus"] or not _int_range(c[k], 0, 999):
			_err("%s: bad cost %s" % [w, k])

# Trader services (src/adventure/wayfarers.gd).
func _services(list, w, extra):
	if typeof(list) != TYPE_ARRAY or list.is_empty():
		_err(w + ": services must be a non-empty list")
		return
	for i in range(list.size()):
		var sv = list[i]
		var sw = "%s service %d" % [w, i + 1]
		if typeof(sv) != TYPE_DICTIONARY or not Vocab.TRADER_SERVICES.has(sv.get("service", "")):
			_err("%s: service must be one of %s" % [sw, Vocab.TRADER_SERVICES])
			continue
		_cost(sv.get("price", {}), sw + " price")
		var growth = sv.get("growth", 1.0)
		if not (typeof(growth) in [TYPE_INT, TYPE_FLOAT]) or growth < 1.0 or growth > 5.0:
			_err(sw + ": growth must be 1 to 5")
		for k in ["limit", "amount", "count", "percent", "pays", "pays_per_cost"]:
			if sv.has(k) and not _int_range(sv[k], 0, 999):
				_err("%s: %s must be 0 to 999" % [sw, k])
		if sv.has("min_rarity") and not sv["min_rarity"] in ["common", "rare", "epic", "legendary"]:
			_err(sw + ": min_rarity must be common, rare, epic or legendary")
		if sv.has("target") and not Vocab.REWARD_TARGETS.has(sv["target"]):
			_err(sw + ": unknown target")

# Stops library (stops.json): the tier table, traders and library events.
# Curses and duos (src/adventure/run_extras.gd).
func _curse(c, extra):
	for k in c:
		if not Vocab.CURSE_FIELDS.has(k):
			_err("unknown field " + str(k))
	if typeof(c.get("text")) != TYPE_STRING or c.get("text", "") == "":
		_err("needs text")
	if not _int_range(c.get("heat"), 1, 5):
		_err("heat must be 1 to 5")
	var mut = c.get("mutators", {})
	if typeof(mut) != TYPE_DICTIONARY:
		_err("mutators must be an object")
		mut = {}
	for k in mut:
		if not Vocab.CURSE_MUTATORS.has(k):
			_err("unknown mutator " + str(k))
	for k in ["enemy_powers", "player_powers"]:
		for id in _ids_list(mut.get(k, []), k):
			if not _has(null, id, extra, "powers") and not _has(null, id, extra, "relics"):
				_err("unknown power " + str(id))
	if not Vocab.AI_LEVELS.has(mut.get("ai_level", "normal")):
		_err("ai_level must be easy, normal or hard")
	if not _int_range(mut.get("enemy_nexus", 0), -20, 50):
		_err("enemy_nexus must be -20 to 50")
	for part in ["start", "run"]:
		var keys = Vocab.CURSE_START if part == "start" else Vocab.CURSE_RUN
		var d = c.get(part, {})
		if typeof(d) != TYPE_DICTIONARY:
			_err(part + " must be an object")
			continue
		for k in d:
			if not keys.has(k):
				_err("unknown %s change %s" % [part, k])
			elif not _int_range(d[k], -999 if part == "start" else -100, 999 if part == "start" else 500):
				_err("%s %s is out of range" % [part, k])
	for k in c.get("unlock", {}):
		if k != "adventures_won" or not _int_range(c["unlock"][k], 0, 999):
			_err("unlock only knows adventures_won (0-999)")
	if c.get("mutators", {}).is_empty() and c.get("start", {}).is_empty() and c.get("run", {}).is_empty():
		_err("a curse needs mutators, start or run changes")

# Champion Marks (src/progression/marks.gd): {id, name, power, stars?, cost?, text?, champion?}.
func _mark(m, extra):
	for k in m:
		if not ["id", "name", "power", "stars", "cost", "text", "champion"].has(k):
			_err("unknown field " + str(k))
	if not _has(null, str(m.get("power", "")), extra, "powers"):
		_err("unknown power " + str(m.get("power", "")))
	if m.has("champion") and not _has(null, str(m["champion"]), extra, "champions"):
		_err("unknown champion " + str(m["champion"]))
	if not _int_range(m.get("stars", 3), 0, 6):
		_err("stars must be 0 to 6")
	var cost = m.get("cost", {})
	if typeof(cost) != TYPE_DICTIONARY:
		_err("cost must be {currency: amount}")
	else:
		for k in cost:
			if not Vocab.CURRENCIES.has(k) or not _int_range(cost[k], 0, 100000):
				_err("cost: unknown currency or bad amount " + str(k))

func _duo(d, extra):
	for k in d:
		if not Vocab.DUO_FIELDS.has(k):
			_err("unknown field " + str(k))
	var has_pair = d.has("champions")
	if has_pair == d.has("match"):
		_err("needs either champions (a pair) or match (a rule)")
	if has_pair:
		var pair = d["champions"]
		if typeof(pair) != TYPE_ARRAY or pair.size() != 2 or pair[0] == pair[1]:
			_err("champions must be two different champions")
		else:
			for id in pair:
				if not _has(null, id, extra, "champions"):
					_err("unknown champion " + str(id))
	if d.has("match"):
		var m = d["match"]
		var ok = typeof(m) == TYPE_DICTIONARY and m.size() == 1 and (["region", "playstyle"].has(m.get("same", "")) or m.get("any", false) == true \
			or (typeof(m.get("styles")) == TYPE_ARRAY and m["styles"].size() == 2))
		if not ok:
			_err("match must be {same: region|playstyle}, {styles: [a, b]} or {any: true}")
	for id in _ids_list(d.get("powers", []), "powers"):
		if not _has(null, id, extra, "powers") and not _has(null, id, extra, "relics"):
			_err("unknown power " + str(id))
	for k in d.get("start", {}):
		if not Vocab.CURSE_START.has(k) or not _int_range(d["start"][k], -50, 200):
			_err("start %s must be nexus, gold, rerolls or revives, -50 to 200" % k)
	if not _int_range(d.get("priority", 0), 0, 1000):
		_err("priority must be 0 to 1000")

func _stop(e, extra):
	var kind = e.get("kind", "")
	if not Vocab.STOP_KINDS.has(kind):
		_err("kind must be one of %s" % [Vocab.STOP_KINDS])
		return
	match kind:
		"tiers":
			var tiers = e.get("tiers", {})
			if typeof(tiers) != TYPE_DICTIONARY:
				_err("tiers must be an object")
				return
			for t in tiers:
				if not Vocab.STOP_TIERS.has(t) or typeof(tiers[t]) != TYPE_DICTIONARY:
					_err("tiers are common, rare and epic objects")
					continue
				for k in tiers[t]:
					if k == "min_rarity":
						if not tiers[t][k] in ["common", "rare", "epic", "legendary"]:
							_err("tier %s: bad min_rarity" % t)
					elif k == "price_mult":
						if not (typeof(tiers[t][k]) in [TYPE_INT, TYPE_FLOAT]) or tiers[t][k] < 0.1 or tiers[t][k] > 3.0:
							_err("tier %s: price_mult must be 0.1 to 3" % t)
					elif k in ["weight", "extra_options", "bonus_gold", "heal_bonus"]:
						if not _int_range(tiers[t][k], 0, 999):
							_err("tier %s: %s must be 0 to 999" % [t, k])
					else:
						_err("tier %s: unknown field %s" % [t, k])
			for t in _ids_list(e.get("types", []), "types"):
				if not Vocab.MAP_NODE_TYPES.has(t):
					_err("types: unknown stop type " + str(t))
		"trader":
			_services(e.get("services", []), "trader", extra)
			if e.has("weight") and not _int_range(e["weight"], 0, 1000):
				_err("weight must be 0 to 1000")
		"event":
			var ev = e.get("event", {})
			var opts = ev.get("options", []) if typeof(ev) == TYPE_DICTIONARY else []
			if typeof(opts) != TYPE_ARRAY or opts.is_empty():
				_err("an event needs options")
				return
			for i in range(opts.size()):
				if typeof(opts[i]) != TYPE_DICTIONARY or typeof(opts[i].get("label")) != TYPE_STRING:
					_err("option %d needs a label" % (i + 1))
					continue
				_event_option(opts[i], "option %d" % (i + 1), extra, {})

func _reward(r, w, extra, pools):
	if typeof(r) != TYPE_DICTIONARY:
		_err(w + ": reward must be an object")
		return
	for k in r:
		if not Vocab.REWARD_KEYS.has(k):
			_err("%s: unknown reward %s" % [w, k])
	for cid in _ids_list(r.get("cards", []), w + " cards"):
		_card_ref(cid, extra)
	for pid in _ids_list(r.get("powers", []), w + " powers"):
		if not _is_power(pid, extra):
			_err("%s: unknown power %s" % [w, pid])
	if not Vocab.REWARD_CHOICES.has(r.get("choose", "")):
		_err(w + ": choose must be card, power, relic, item, champion or upgrade")
	if r.has("min_rarity") and not ["common", "rare", "epic", "legendary"].has(r["min_rarity"]):
		_err(w + ": min_rarity must be common, rare, epic or legendary")
	if r.has("copies") and not _int_range(r["copies"], 1, 3):
		_err(w + ": copies must be 1 to 3")
	if r.get("pool", "") != "" and not pools.has(r["pool"]):
		_err("%s: unknown pool %s" % [w, r["pool"]])
	if not Vocab.REWARD_TARGETS.has(r.get("target", "")):
		_err(w + ": target must be champion")
	if r.has("support_items") and not _int_range(r["support_items"], 0, 3):
		_err(w + ": support_items must be 0 to 3")
	if r.has("versions") and not _int_range(r["versions"], 1, 3):
		_err(w + ": versions must be 1 to 3")
	if r.has("then"):
		if typeof(r["then"]) != TYPE_DICTIONARY:
			_err(w + ": then must be a reward object")
		else:
			_reward(r["then"], w + " then", extra, pools)
	for k in ["gold", "heal", "max_nexus", "count"]:
		if r.has(k) and not _int_range(r[k], 0, 999):
			_err("%s: %s must be 0 to 999" % [w, k])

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

var _picks = 0  # how many targets the spell being checked picks (chosen2, chosen3, all_chosen need them)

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
		for key in ["target", "holder"]:
			var aim = e.get(key, "")
			if aim == "chosen" and card_target == "":
				_err("'chosen' needs a spell with a target")
			elif aim in ["chosen2", "chosen3", "all_chosen"] and _picks < {"chosen2": 2, "chosen3": 3, "all_chosen": 2}[aim]:
				_err("'%s' needs a spell with that many targets" % aim)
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
			if not _is_keyword(v, extra):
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
		"hand":
			if not Vocab.HAND_CARDS.has(v):
				_err("unknown hand cards " + str(v))
		"pick":
			if not Vocab.PICKS.has(v):
				_err("pick must be one of " + str(Vocab.PICKS.keys()))
		"zone":
			if not Vocab.ZONES.has(v):
				_err("from must be one of " + str(Vocab.ZONES.keys()))
		"season":
			if not Vocab.SEASON_NAMES.has(v):
				_err("season must be one of " + str(Vocab.SEASON_NAMES))
		"knot_pick":
			if not Vocab.KNOT_PICKS.has(v):
				_err("pick must be one of " + str(Vocab.KNOT_PICKS.keys()))
		"until":
			if v != "round_end":
				_err("until must be round_end")
		"summon_side":
			if not Vocab.SUMMON_SIDES.has(v):
				_err("side must be one of " + str(Vocab.SUMMON_SIDES.keys()))
		"rarity":
			if not Vocab.RARITIES.has(v):
				_err("rarity must be one of " + str(Vocab.RARITIES))
		"item":
			if not _has(null, v, extra, "items"):
				_err("unknown item " + str(v))
		"bool":
			if typeof(v) != TYPE_BOOL:
				_err("expected true or false")
		"power":
			if not _is_power(v, extra):
				_err("unknown power or relic " + str(v))

const VALUE_KEYS = ["counter", "count", "stat", "round", "nexus", "random", "add", "mul", "min", "max", "sub", "div", "stacks", "spent", "event_cost", "nexus_max", "event_amount", "mod"]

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
			if not v["stat"] in ["power", "health", "cost"]:
				_err("stat must be power, health or cost")
		"stacks":
			if not _is_keyword(v["stacks"], _extra):
				_err("unknown keyword " + str(v["stacks"]))
		"nexus", "nexus_max":
			if not v[key] in ["own", "enemy"]:
				_err("%s must be own or enemy" % key)
		"add", "mul", "min", "max", "sub", "div", "random", "mod":
			if typeof(v[key]) != TYPE_ARRAY or v[key].is_empty():
				_err("%s needs a list" % key)
			else:
				for x in v[key]:
					_value(x, depth + 1)

# Relic sets (src/content/relic_sets.gd): 2 to 6 known relics and bonuses {count 2..size, power}.
func _relic_set(e, extra):
	var relics = _ids_list(e.get("relics", []), "relics")
	if relics.size() < 2 or relics.size() > 6:
		_err("a set needs 2 to 6 relics")
	for r in relics:
		if not _has(null, r, extra, "relics"):
			_err("unknown relic " + str(r))
	if typeof(e.get("bonuses")) != TYPE_ARRAY or e["bonuses"].is_empty():
		_err("needs bonuses")
		return
	for b in e["bonuses"]:
		if typeof(b) != TYPE_DICTIONARY or not _int_range(b.get("count"), 2, max(2, relics.size())):
			_err("each bonus needs a count from 2 to the number of relics")
			continue
		if not _has(null, str(b.get("power", "")), extra, "powers"):
			_err("bonus has an unknown power " + str(b.get("power", "")))

# Champion journeys (src/progression/journeys.gd). A pack's journeys tell a champion's story over the default legs:
# {champion, story: [{name?, intro, outro}]}; their own "legs" follow the base format.
func _journey(e, extra):
	if e.has("champion") and not _has(null, str(e["champion"]), extra, "champions"):
		_err("unknown champion " + str(e["champion"]))
	if e.get("default", false):
		_err("only the base game has the default journey")
	var story = e.get("story", [])
	if typeof(story) != TYPE_ARRAY:
		_err("story must be a list")
		return
	for part in story:
		if typeof(part) != TYPE_DICTIONARY or typeof(part.get("intro", "")) != TYPE_STRING or typeof(part.get("outro", "")) != TYPE_STRING:
			_err("each story part is {name, intro, outro} with text")
	if story.is_empty() and typeof(e.get("legs")) != TYPE_ARRAY:
		_err("needs a story or legs")
	for leg in e.get("legs", []):
		if typeof(leg) != TYPE_DICTIONARY or (leg.has("adventure") and not _has(db.adventures, str(leg["adventure"]), extra, "adventures")):
			_err("a leg names an unknown adventure")
