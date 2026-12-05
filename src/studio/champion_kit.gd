extends RefCounted
# The studio's champion workshop model. A champion is several entries working together: the champion entry,
# its champion card and every form it can turn into, its champion spell, its starting deck, one or more
# constellations (with their star powers) and a signature relic. This builds, gathers, copies, checks,
# exports and playtests them as one. No UI here: every change goes through StudioModel as one undo step.
const StudioModel = preload("res://src/studio/studio_model.gd")
const Progression = preload("res://src/progression/progression.gd")
const CardDB = preload("res://src/engine/card_db.gd")
const CardView = preload("res://src/ui/card_view.gd")
const Describe = preload("res://src/content/describe.gd")
const Validator = preload("res://src/content/validator.gd")
const ArtFolder = preload("res://src/content/art_folder.gd")
const PICTURE_WIDTH = 704   # card pictures are kept at display size (CLAUDE.md "Card art")

# The nine base regions (CLAUDE.md "Regions"); champions may also use their own region name.
const REGIONS = ["Crimson Reach", "Iron Dominion", "Frostmere", "Gearhaven", "Cinderholt", "Hollowfen", "Saltspire", "Starweald", "Thornwild"]
# Base cards that fill a new champion's starting deck (the player swaps them out in the deck tab).
const FILLER = {"base:recruit": 3, "base:shieldbearer": 3, "base:troll": 2, "base:spark": 3, "base:scribe": 2, "base:bolt": 2, "base:leech": 2, "base:brute": 2}
const STAR_COSTS = [{"fragments": 10}, {"fragments": 25}, {"fragments": 50, "star_crystals": 1}, {"fragments": 80, "star_crystals": 2},
	{"fragments": 120, "star_crystals": 3}, {"fragments": 200, "nova_crystals": 1}]
# Bonus stars of a new constellation: [id, name, after star, x, y, gemstones, effect].
const BONUS_STARS = [["b_blessing", "Blessing Star", "s2", 1, 0, 40, {"max_nexus": 2}], ["b_bounty", "Bounty Star", "s3", 2, 2, 60, {"start_gold": 15}],
	["b_discovery", "Discovery Star", "s4", 3, 0, 80, {"heal_bonus": 2}], ["b_wonder", "Wonder Star", "s5", 4, 2, 100, {"rerolls": 1}],
	["b_legends", "Legend Star", "s6", 5, 0, 150, {"max_nexus": 3}]]
# Level reward kinds the editor offers: whole numbers, then lists of ids.
const REWARD_NUMBERS = {"max_nexus": "Max Nexus health", "start_gold": "Starting gold", "heal_bonus": "Healing bonus",
	"relic_slots": "Relic slots", "revives": "Revives", "rerolls": "Rerolls"}
const REWARD_LISTS = {"cards": "Card in starting deck", "powers": "Power at adventure start", "relics": "Relic unlocked"}

var model

func _init(studio_model):
	model = studio_model

func db():
	return model.db

func get_entry(kind, id) -> Variant:
	if typeof(id) != TYPE_STRING or id == "":
		return null
	return model.get_entry(kind, id)

static func slug(text):
	var out = ""
	for ch in str(text).to_lower():
		out += ch if (ch >= "a" and ch <= "z") or (ch >= "0" and ch <= "9") else "_"
	while out.contains("__"):
		out = out.replace("__", "_")
	out = out.trim_prefix("_").trim_suffix("_")
	return out if out != "" else "champion"

# The part of a champion's name before the first comma ("Veyra, the Red Vow" -> "Veyra").
static func short_name(name):
	return str(name).split(",")[0].strip_edges()

# A free custom id for `local`, also avoiding ids handed out earlier in the same operation.
func _new_id(local, taken):
	var base = "%s:%s" % [StudioModel.PACK_ID, slug(local)]
	var id = base
	var n = 2
	while model._id_taken(id) or taken.has(id):
		id = "%s_%d" % [base, n]
		n += 1
	taken[id] = true
	return id

static func level_text(rule):
	return "Level up: %d %s." % [int(rule.get("at_least", 1)), CardView.counter_text(rule.get("counter", ""))]

# ---------- a new champion ----------
# Builds a complete, playable champion in one undo step and returns its id. Every part is a normal entry in
# the pack (cards, deck, powers, relic, constellation), so each can also be opened in its own editor.
func create(name = "New Champion", region = "Crimson Reach"):
	var short = short_name(name)
	var taken = {}
	var ch = _new_id(short, taken)
	var key = ch.get_slice(":", 1)
	var card_id = _new_id(key + "_card", taken)
	var form_id = _new_id(key + "_2", taken)
	var spell_id = _new_id(key + "_spell", taken)
	var deck_id = _new_id(key + "_starter", taken)
	var relic_id = _new_id(key + "_relic", taken)
	var const_id = _new_id(key + "_stars", taken)
	var p1 = _new_id(key + "_star_1", taken)
	var p3 = _new_id(key + "_star_3", taken)
	var p6 = _new_id(key + "_star_6", taken)
	var art = {"motif": "crown", "hue": 40}
	var rule = {"counter": "nexus_strikes", "at_least": 2, "into": form_id}
	var card = {"id": card_id, "name": name, "type": "unit", "cost": 3, "power": 3, "health": 3, "champion": true, "keywords": [],
		"abilities": [], "level_up": rule, "text": level_text(rule), "art": art.duplicate()}
	var form = {"id": form_id, "name": short + ", Ascended", "type": "unit", "cost": 3, "power": 4, "health": 4, "champion": true, "token": true,
		"keywords": ["overwhelm"], "abilities": [{"trigger": "on_attack", "effects": [{"op": "buff", "target": "self", "power": 1, "health": 0, "duration": "round"}]}],
		"art": art.duplicate()}
	form["text"] = Describe.entry_text(db(), form)
	var spell = {"id": spell_id, "name": short + "'s Gambit", "type": "spell", "cost": 2, "speed": "fast", "target": "enemy_unit",
		"effects": [{"op": "damage", "amount": 2, "target": "chosen"}], "text": "Deal 2 to an enemy unit.", "art": {"motif": "blade", "hue": 40}}
	var cards = {card_id: 2, spell_id: 2}
	cards.merge(FILLER)
	var deck = {"id": deck_id, "name": short + " (starter)", "champion": card_id, "format": "starter", "cards": cards}
	var powers = [
		_power(p1, short + "'s Resolve I", ch, [{"trigger": "game_start", "effects": [{"op": "draw", "amount": 1, "champion": true}]}]),
		_power(p3, short + "'s Resolve III", ch, [{"trigger": "game_start", "effects": [{"op": "draw", "amount": 1, "champion": true}, {"op": "gain_spell_mana", "amount": 1}]}]),
		_power(p6, short + "'s Ascension", ch, [{"trigger": "round_start", "effects": [{"op": "buff", "target": "ally_champions", "power": 1, "health": 1, "duration": "permanent"}]}])]
	var relic = {"id": relic_id, "name": short + "'s Keepsake", "rarity": "epic", "champion": ch,
		"abilities": [{"trigger": "round_start", "effects": [{"op": "buff", "target": "weakest_ally", "power": 1, "health": 1, "duration": "permanent"}]}]}
	relic["text"] = short + " only. " + Describe.entry_text(db(), relic)
	var constellation = {"id": const_id, "name": short + "'s Path", "champion": ch, "default": true,
		"nodes": star_nodes({1: {"powers": [p1]}, 2: {"max_nexus": 2}, 3: {"powers": [p3]}, 4: {"start_gold": 10}, 5: {"cards": [spell_id]}, 6: {"powers": [p6]}},
			[short + "'s Resolve", "", short + "'s Resolve III", "", "", short + "'s Ascension"])}
	var champ = {"id": ch, "name": name, "card": card_id, "region": region, "homeland": "", "description": "",
		"starter_deck": deck_id, "progression": "base:default_levels", "signature_relic": relic_id, "champion_spell": spell_id,
		"unlock": {}, "level_rewards": [{"level": 9, "reward": {"relics": [relic_id]}, "text": "Unlock the %s relic" % relic["name"]}]}
	var changes = [["champions", "", champ], ["cards", "", card], ["cards", "", form], ["cards", "", spell], ["decks", "", deck],
		["relics", "", relic], ["constellations", "", constellation]]
	for p in powers:
		changes.append(["powers", "", p])
	model.batch(changes)
	return ch

# Renaming a champion carries over to its parts: names and texts that still say the old name get the new one, and
# while the champion has the id made from its old name ("New Champion" -> custom:new_champion), it and its parts
# move to ids made from the new name (references follow, see StudioModel.batch). Extends `changes`
# ([kind, old_id, entry], the champion's own change included) so the rename is one undo step. Returns the new id.
func rename_changes(champ_id, old_name, new_name, changes):
	var old_short = short_name(old_name)
	var new_short = short_name(new_name)
	if old_short == "" or new_short == "" or old_name == new_name:
		return champ_id
	var old_key = champ_id.get_slice(":", 1)
	var rekey = is_auto_key(champ_id, old_short)
	var taken = {}
	var new_key = ""
	if rekey:
		new_key = _new_id(new_short, taken).get_slice(":", 1)
		taken.clear()
		rekey = new_key != old_key
	var new_champ = champ_id
	var p = parts(champ_id)
	for kind in p:
		for id in p[kind]:
			if not model.is_custom(kind, id):
				continue
			var entry = null
			for ch in changes:
				if ch[0] == kind and ch[1] == id and ch[2] != null:
					entry = ch[2]
					break
			var fresh = entry == null
			if fresh:
				entry = model.pack[kind][id].duplicate(true)
			var touched = false
			for key in ["name", "text"]:
				var v = str(entry.get(key, ""))
				if v == "":
					continue
				var nv = new_name if key == "name" and v == old_name else v.replace(old_short, new_short)
				if nv != v:
					entry[key] = nv
					touched = true
			for r in entry.get("level_rewards", []):
				if typeof(r) == TYPE_DICTIONARY and r.has("text") and str(r["text"]).contains(old_short):
					r["text"] = str(r["text"]).replace(old_short, new_short)
					touched = true
			var prefix = "%s:%s" % [StudioModel.PACK_ID, old_key]
			if rekey and (id == prefix or id.begins_with(prefix + "_")):
				var nid = "%s:%s%s" % [StudioModel.PACK_ID, new_key, id.substr(prefix.length())]
				if not model._id_taken(nid) and not taken.has(nid):
					taken[nid] = true
					entry["id"] = nid
					touched = true
					if id == champ_id:
						new_champ = nid
			if touched and fresh:
				changes.append([kind, id, entry])
	return new_champ

# True when the champion's id is the one made from `short` (custom:<slug> or custom:<slug>_<n>).
static func is_auto_key(champ_id, short):
	var base = "%s:%s" % [StudioModel.PACK_ID, slug(short)]
	return champ_id == base or (champ_id.begins_with(base + "_") and champ_id.substr(base.length() + 1).is_valid_int())

func _power(id, name, champ, abilities):
	var p = {"id": id, "name": name, "rarity": "legendary", "kind": "star_power", "champion": champ, "abilities": abilities}
	p["text"] = Describe.entry_text(db(), p)
	return p

# Six main stars in a row plus the five bonus stars. `effects` maps star number -> effect; star 3 upgrades star 1
# when both give powers (the 1-star power stops counting once the 3-star one is unlocked).
static func star_nodes(effects, titles = []):
	var nodes = []
	for i in range(6):
		var n = i + 1
		var title = titles[i] if i < titles.size() else ""
		var node = {"id": "s%d" % n, "name": "%d Star%s%s" % [n, "" if n == 1 else "s", (": " + title) if title != "" else ""], "kind": "star", "star": n,
			"x": i, "y": 1, "requires": [] if n == 1 else ["s%d" % (n - 1)], "cost": STAR_COSTS[i].duplicate(), "effect": effects.get(n, {}).duplicate(true)}
		if n == 3 and effects.get(1, {}).has("powers") and effects.get(3, {}).has("powers"):
			node["replaces"] = "s1"
		nodes.append(node)
	for b in BONUS_STARS:
		nodes.append({"id": b[0], "name": b[1], "kind": "bonus", "x": b[3], "y": b[4], "requires": [b[2]], "cost": {"gemstones": b[5]}, "effect": b[6].duplicate()})
	return nodes

# ---------- the parts of a champion ----------
# Every form of a card: its level-up forms, their forms, and so on (branching paths included).
func forms_of(card_id):
	var out = []
	var todo = [card_id]
	while not todo.is_empty() and out.size() < 30:
		var id = str(todo.pop_front())
		var c = get_entry("cards", id)
		if c == null or out.has(id):
			continue
		out.append(id)
		todo.append_array(CardDB.level_forms(c))
	return out

func constellations_of(champ_id):
	var out = []
	for id in model.pack["constellations"].keys() + db().constellations.keys():
		var c = get_entry("constellations", id)
		if c != null and c.get("champion", "") == champ_id and not out.has(id):
			out.append(id)
	out.sort()
	return out

# The constellation players get unless they pick another: the one marked default, else the first.
func default_constellation(champ_id):
	var all = constellations_of(champ_id)
	for id in all:
		if get_entry("constellations", id).get("default", false):
			return id
	return all[0] if not all.is_empty() else ""

# Ids of every entry that belongs to the champion, by kind. Shared things (filler cards in the deck, base
# powers on bonus stars, other champions' relics) are not parts; only what is made for this champion is.
func parts(champ_id):
	var out = {"champions": [], "cards": [], "decks": [], "constellations": [], "powers": [], "relics": [], "items": []}
	var c = get_entry("champions", champ_id)
	if c == null:
		return out
	out["champions"].append(champ_id)
	var cards = forms_of(str(c.get("card", "")))
	for f in c.get("forms", []):
		for id in forms_of(str(f)):
			if not cards.has(id):
				cards.append(id)
	if get_entry("cards", str(c.get("champion_spell", ""))) != null:
		cards.append(c["champion_spell"])
	out["cards"] = cards
	if get_entry("decks", str(c.get("starter_deck", ""))) != null:
		out["decks"].append(c["starter_deck"])
	out["constellations"] = constellations_of(champ_id)
	var effects = []
	for cid in out["constellations"]:
		for n in get_entry("constellations", cid).get("nodes", []):
			effects.append(n.get("effect", {}))
	for r in c.get("level_rewards", []):
		effects.append(r.get("reward", {}))
	var power_ids = []
	for e in effects:
		power_ids.append_array(e.get("powers", []))
	for id in cards:
		for path in get_entry("cards", id).get("level_paths", []):
			if str(path.get("requires_power", "")) != "":
				power_ids.append(path["requires_power"])
	for pid in power_ids:
		var p = get_entry("powers", pid)
		if p != null and p.get("champion", "") == champ_id and not out["powers"].has(pid):
			out["powers"].append(pid)
	var relic_ids = [str(c.get("signature_relic", ""))]
	for e in effects:
		relic_ids.append_array(e.get("relics", []))
	for rid in relic_ids:
		var r = get_entry("relics", rid)
		if r != null and (r.get("champion", "") == champ_id or rid == c.get("signature_relic", "")) and not out["relics"].has(rid):
			out["relics"].append(rid)
	for e in effects:
		for pair in e.get("items", []):
			var it = get_entry("items", str(pair.get("item", ""))) if typeof(pair) == TYPE_DICTIONARY else null
			if it != null and it.get("champion", "") == champ_id and not out["items"].has(pair["item"]):
				out["items"].append(pair["item"])
	return out

func part_count(champ_id):
	var n = 0
	var p = parts(champ_id)
	for k in p:
		n += p[k].size()
	return n

# ---------- copying, removing, sharing ----------
# Copies a whole champion (base or custom) into the pack under a new name: every part gets a new id and every
# reference between the parts follows. Returns the new champion id ("" if there is nothing to copy).
func duplicate(champ_id, new_name = ""):
	var src = get_entry("champions", champ_id)
	if src == null:
		return ""
	var old_short = short_name(src.get("name", ""))
	if new_name == "":
		new_name = str(src.get("name", "Champion")) + " (copy)"
	var new_short = short_name(new_name)
	var old_key = slug(str(src.get("card", champ_id)).get_slice(":", 1))
	var new_key = slug(new_short)
	var p = parts(champ_id)
	var taken = {}
	var ids = {}
	for kind in p:
		for id in p[kind]:
			var local = id.get_slice(":", 1)
			local = local.replace(old_key, new_key) if old_key != "" and local.contains(old_key) else new_key + "_" + local
			ids[id] = _new_id(local, taken)
	var changes = []
	for kind in p:
		for id in p[kind]:
			var e = StudioModel.remap_ids(get_entry(kind, id), ids)
			for field in ["name", "text"]:
				if e.has(field) and old_short != "":
					e[field] = str(e[field]).replace(old_short, new_short)
			if kind == "champions":
				e["name"] = new_name
			changes.append([kind, "", e])
	model.batch(changes)
	return ids[champ_id]

# Removes a custom champion with its parts. Parts that something outside the champion still uses (a deck an
# encounter plays, a card another deck holds) stay. Returns the number of entries removed.
func delete(champ_id):
	if not model.is_custom("champions", champ_id):
		return 0
	var p = parts(champ_id)
	var mine = {}
	for kind in p:
		for id in p[kind]:
			if model.is_custom(kind, id):
				mine[id] = kind
	# Keep whatever an outside entry uses, then whatever a kept part uses, until nothing changes.
	var keep = {}
	var grew = true
	while grew:
		grew = false
		for id in mine:
			if id != champ_id and not keep.has(id) and _used_by_others(id, mine, keep):
				keep[id] = true
				grew = true
	var changes = []
	for id in mine:
		if not keep.has(id):
			changes.append([mine[id], id, null])
	model.batch(changes)
	return changes.size()

func _used_by_others(id, mine, keep):
	var needle = "\"%s\"" % id
	for kind in StudioModel.KINDS:
		for other in model.pack[kind]:
			if other != id and (not mine.has(other) or keep.has(other)) and JSON.stringify(model.pack[kind][other]).contains(needle):
				return true
	return false

# Writes the champion's custom parts (and their pictures) to a pack file that Import can read.
func export_to(champ_id, path):
	if not model.is_custom("champions", champ_id):
		return false
	var only = {}
	var p = parts(champ_id)
	for kind in p:
		only[kind] = p[kind].filter(func(id): return model.is_custom(kind, id))
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	return model.export_to(path, only)

# Base parts can't be edited, so a custom champion that still uses one (an old template's base card or deck)
# gets an editable copy, and the champion and its other parts point at the copy. Returns the new id.
func own_part(champ_id, kind, id):
	if model.is_custom(kind, id) or get_entry(kind, id) == null:
		return id
	var taken = {}
	var champ = get_entry("champions", champ_id)
	var new_id = _new_id(slug(short_name(champ.get("name", ""))) + "_" + id.get_slice(":", 1), taken)
	var e = get_entry(kind, id).duplicate(true)
	e["id"] = new_id
	var ids = {id: new_id}
	var changes = [[kind, "", e]]
	var p = parts(champ_id)
	for k in p:
		for pid in p[k]:
			if pid != id and model.is_custom(k, pid):
				var after = StudioModel.remap_ids(model.pack[k][pid], ids)
				if JSON.stringify(after) != JSON.stringify(model.pack[k][pid]):
					changes.append([k, pid, after])
	model.batch(changes)
	return new_id

# ---------- checks ----------
# Problems that stop the champion from loading (errors) and things that work but are probably unfinished
# (warnings). Each part is also validated on its own.
func check(champ_id):
	var errors = []
	var warnings = []
	var c = get_entry("champions", champ_id)
	if c == null:
		return {"errors": ["No such champion."], "warnings": []}
	var p = parts(champ_id)
	for kind in p:
		for id in p[kind]:
			if model.is_custom(kind, id):
				for e in model.validate_entry(kind, get_entry(kind, id)):
					errors.append(e)
	var card = get_entry("cards", str(c.get("card", "")))
	if card == null:
		errors.append("Pick a champion card.")
	elif not card.get("champion", false) or card.get("type", "") != "unit":
		errors.append("The champion card must be a unit marked Champion.")
	elif CardDB.level_forms(card).is_empty():
		warnings.append("The champion never levels up: give its card a level-up rule.")
	for id in p["cards"]:
		var f = get_entry("cards", id)
		if id != c.get("champion_spell", "") and f.get("type", "") == "unit" and not f.get("champion", false):
			warnings.append("%s is a form of the champion but is not marked Champion." % f.get("name", id))
	var spell_id = str(c.get("champion_spell", ""))
	var deck = get_entry("decks", str(c.get("starter_deck", "")))
	if spell_id == "":
		warnings.append("No champion spell yet.")
	if deck == null:
		errors.append("Pick a starting deck.")
	else:
		var total = 0
		for id in deck.get("cards", {}):
			total += int(deck["cards"][id])
		if card != null and not deck.get("cards", {}).has(c.get("card", "")):
			errors.append("The starting deck must hold the champion card.")
		if spell_id != "" and not deck.get("cards", {}).has(spell_id):
			warnings.append("The champion spell is not in the starting deck.")
		if deck.get("format", "") != "starter":
			warnings.append("The starting deck is not marked as a starter deck (needs 10-40 cards).")
		elif total < 10 or total > 40:
			errors.append("A starting deck needs 10 to 40 cards (has %d)." % total)
	var consts = p["constellations"]
	if consts.is_empty():
		warnings.append("No constellation: stars give nothing yet.")
	else:
		var defaults = consts.filter(func(id): return get_entry("constellations", id).get("default", false))
		if defaults.size() != 1:
			warnings.append("Mark exactly one constellation as the default (%d are)." % defaults.size())
		for cid in consts:
			var have = {}
			for n in get_entry("constellations", cid).get("nodes", []):
				if n.get("kind", "") == "star":
					have[int(n.get("star", 0))] = true
			var missing = []
			for s in range(1, 7):
				if not have.has(s):
					missing.append(str(s))
			if not missing.is_empty():
				warnings.append("%s has no star %s." % [get_entry("constellations", cid).get("name", cid), ", ".join(PackedStringArray(missing))])
	var relic = get_entry("relics", str(c.get("signature_relic", "")))
	if relic == null:
		warnings.append("No signature relic yet.")
	elif relic.get("champion", "") != champ_id:
		warnings.append("The signature relic is not locked to this champion (anyone can equip it).")
	var max_level = int(db().progression.get(c.get("progression", "base:default_levels"), {}).get("max_level", 50))
	for r in c.get("level_rewards", []):
		if int(r.get("level", 0)) > max_level:
			errors.append("A level %d reward is past the last level (%d)." % [int(r["level"]), max_level])
	if str(c.get("region", "")).strip_edges() == "":
		warnings.append("No region: its cards show as Neutral.")
	return {"errors": errors, "warnings": warnings}

# ---------- levels 1-50 ----------
# One row per level: the XP to reach it, what the template gives there and what the champion adds.
func level_rows(champ_id):
	var c = get_entry("champions", champ_id)
	var t = db().progression.get(c.get("progression", "base:default_levels"), {})
	var steps = t.get("xp_to_next", [])
	var rows = []
	var xp = 0
	for lvl in range(1, int(t.get("max_level", 50)) + 1):
		if lvl > 1 and lvl - 2 < steps.size():
			xp += int(steps[lvl - 2])
		var row = {"level": lvl, "xp": xp, "template": [], "own": []}
		for e in t.get("rewards", []):
			if int(e.get("level", 0)) == lvl:
				row["template"].append(e)
		var rewards = c.get("level_rewards", [])
		for i in range(rewards.size()):
			if int(rewards[i].get("level", 0)) == lvl:
				row["own"].append(i)
		rows.append(row)
	return rows

# Readable text for a reward bundle ({"max_nexus": 2, "cards": [...]}), used when a reward has no text of its own.
func reward_text(r):
	var parts_out = []
	for key in REWARD_NUMBERS:
		if int(r.get(key, 0)) != 0:
			parts_out.append("%s %+d" % [REWARD_NUMBERS[key], int(r[key])])
	for key in REWARD_LISTS:
		for id in r.get(key, []):
			var kind = {"cards": "cards", "powers": "powers", "relics": "relics"}[key]
			var e = get_entry(kind, id)
			if e == null and key == "powers":
				e = get_entry("relics", id)
			parts_out.append("%s: %s" % [REWARD_LISTS[key], e.get("name", id) if e != null else id])
	for pair in r.get("items", []):
		var it = get_entry("items", str(pair.get("item", "")))
		var cd = get_entry("cards", str(pair.get("card", "")))
		parts_out.append("%s on %s" % [it.get("name", "?") if it != null else "?", cd.get("name", "?") if cd != null else "?"])
	return ", ".join(PackedStringArray(parts_out)) if not parts_out.is_empty() else "(nothing)"

# ---------- playtest ----------
# Nodes counted as unlocked when testing at `stars`: main stars up to that number, and (with bonus) every other
# node whose prerequisites are unlocked. Upgraded stars (`replaces`) are dropped.
func star_effects(const_id, stars, bonus = true):
	var con = get_entry("constellations", const_id)
	if con == null:
		return []
	var open = {}
	for n in con.get("nodes", []):
		if n.get("kind", "") == "star" and int(n.get("star", 0)) <= stars:
			open[n["id"]] = true
	var grew = bonus
	while grew:
		grew = false
		for n in con.get("nodes", []):
			if n.get("kind", "") != "star" and not open.has(n["id"]):
				var ok = true
				for r in n.get("requires", []):
					ok = ok and open.has(r)
				if ok and not n.get("requires", []).is_empty():
					open[n["id"]] = true
					grew = true
	var replaced = {}
	for n in con.get("nodes", []):
		if open.has(n["id"]) and str(n.get("replaces", "")) != "":
			replaced[n["replaces"]] = true
	var out = []
	for n in con.get("nodes", []):
		if open.has(n["id"]) and not replaced.has(n["id"]):
			out.append(n.get("effect", {}))
	return out

# What the champion starts an adventure with at `level` and `stars` (see Progression.start_bonuses).
func bonuses(champ_id, level, stars, const_id = "", bonus = true):
	var c = get_entry("champions", champ_id)
	var t = db().progression.get(c.get("progression", "base:default_levels"), {})
	var sources = []
	for e in t.get("rewards", []) + c.get("level_rewards", []):
		if int(e.get("level", 0)) <= level:
			sources.append(e.get("reward", {}))
	if const_id == "":
		const_id = default_constellation(champ_id)
	sources.append_array(star_effects(const_id, stars, bonus))
	return Progression.combine_bonuses(sources, int(t.get("base_relic_slots", 1)))

# A battle config for trying the champion at any star level and champion level, without unlocking anything.
# opts: level, stars, constellation, bonus (bonus stars on), relic (signature relic on), relics (extra ids),
# enemy_deck, personality, nexus.
func playtest_config(champ_id, opts = {}):
	var c = get_entry("champions", champ_id)
	var level = int(opts.get("level", 1))
	var stars = int(opts.get("stars", 0))
	var b = bonuses(champ_id, level, stars, opts.get("constellation", ""), opts.get("bonus", true))
	var deck = get_entry("decks", c["starter_deck"])
	var cards = []
	var ids = deck["cards"].keys()
	ids.sort()
	for id in ids:
		for i in range(int(deck["cards"][id])):
			cards.append(id)
	cards.append_array(b["cards"])
	var powers = b["powers"].duplicate()
	if opts.get("relic", true) and str(c.get("signature_relic", "")) != "" and not powers.has(c["signature_relic"]):
		powers.append(c["signature_relic"])
	for r in opts.get("relics", []):
		if not powers.has(r):
			powers.append(r)
	var player = {"cards": cards, "nexus": int(opts.get("nexus", 20)) + b["max_nexus"], "powers": powers}
	if not b["items"].is_empty():
		player["items"] = b["items"]
	return {"name": "Playtest: %s (%d star%s, level %d)" % [c.get("name", champ_id), stars, "" if stars == 1 else "s", level],
		"player": player,
		"enemy": {"deck": opts.get("enemy_deck", "base:deck_kael"), "nexus": 20, "powers": [], "personality": opts.get("personality", "midrange")}}

# ---------- portrait ----------
# The champion's picture is the art of its champion card (and of each form that is in the pack). A picture
# is copied into the pack's images folder, shrunk to display size, so the pack (and an exported file) has it.
func picture_cards(champ_id):
	var c = get_entry("champions", champ_id)
	var out = []
	if c == null:
		return out
	for id in forms_of(str(c.get("card", ""))) + c.get("forms", []):
		if model.is_custom("cards", id) and not out.has(id):
			out.append(id)
	return out

# The picture file a card shows, or "": its pack image, else its drop-in or base art.
func picture_of(card_id):
	var c = get_entry("cards", card_id)
	if c == null:
		return ""
	var img = StudioModel.image_of(c)
	if img != "" and FileAccess.file_exists("%s/%s" % [model.dir(), img]):
		return "%s/%s" % [model.dir(), img]
	return db().art_file(card_id)

# Uses a picture file (any png, jpg or webp on disk, or another card's art) as the champion's portrait.
# Returns "" when it worked, else what went wrong.
func set_picture(champ_id, src_path):
	var targets = picture_cards(champ_id)
	if targets.is_empty():
		return "The champion card is base content: make an editable copy first."
	return set_card_picture(targets, src_path)

# Uses a picture file for the given cards of your pack (any card: followers, spells, landmarks too).
func set_card_picture(targets, src_path):
	targets = targets.filter(func(id): return model.is_custom("cards", id))
	if targets.is_empty():
		return "That card is base content: make an editable copy first."
	var ext = str(src_path).get_extension().to_lower()
	if not ext in ["png", "jpg", "jpeg", "webp"]:
		return "Pick a .png, .jpg or .webp picture."
	var img = ArtFolder.load_image(src_path)
	if img == null:
		return "Could not read that picture."
	if img.get_width() > PICTURE_WIDTH:
		img.resize(PICTURE_WIDTH, int(round(img.get_height() * float(PICTURE_WIDTH) / img.get_width())), Image.INTERPOLATE_LANCZOS)
	var name = "images/%s.%s" % [slug(targets[0].get_slice(":", 1)).replace("_", "-"), "png" if ext == "png" else "jpg"]
	DirAccess.make_dir_recursive_absolute("%s/images" % model.dir())
	var err = img.save_png("%s/%s" % [model.dir(), name]) if ext == "png" else img.save_jpg("%s/%s" % [model.dir(), name], 0.88)
	if err != OK:
		return "Could not save the picture into the pack."
	var changes = []
	for id in targets:
		var e = model.pack["cards"][id].duplicate(true)
		var look = e.get("art", {})
		look["image"] = name
		e["art"] = look
		changes.append(["cards", id, e])
	model.batch(changes)
	return ""

# Back to the painted emblem.
func clear_picture(champ_id):
	return clear_card_picture(picture_cards(champ_id))

func clear_card_picture(ids):
	var changes = []
	for id in ids:
		if not model.is_custom("cards", id):
			continue
		var e = model.pack["cards"][id].duplicate(true)
		if typeof(e.get("art")) == TYPE_DICTIONARY and e["art"].has("image"):
			e["art"].erase("image")
			if e["art"].is_empty():
				e.erase("art")
			changes.append(["cards", id, e])
	return model.batch(changes)

# Cards whose art can be borrowed: [card id, picture path], filtered by name, sorted by name.
# Pictures to borrow: [id, path, name] for every entry of `kinds` that has one, sorted by name.
func picture_choices(search = "", kinds = ["cards"]):
	var out = []
	var needle = str(search).to_lower()
	for k in kinds:
		var ids = db().content_card_ids() if k == "cards" else db().get(k).keys()
		for id in ids:
			var e = db().get(k)[id]
			var name = str(e.get("name", id))
			if needle != "" and not name.to_lower().contains(needle):
				continue
			var path = db().art_file(id) if k == "cards" else (ArtFolder.keyword_icon(id) if k == "keywords" else ArtFolder.find(k, id))
			if path != "":
				out.append([id, path, name])
	out.sort_custom(func(a, b): return a[2] < b[2])
	return out

# ---------- pictures for relics, powers, card items and keywords ----------
# Saved as images/<kind>-<name>.<ext> in the pack and named by the entry's "image" (ArtFolder shows them).
const ENTRY_PICTURE_WIDTH = {"relics": 512, "powers": 512, "items": 512, "keywords": 128}
# Where to borrow pictures from for each kind (the studio's gallery).
const PICTURE_POOLS = {"relics": ["relics", "powers", "items"], "powers": ["powers", "relics", "items"], "items": ["items", "relics", "powers"], "keywords": ["keywords"]}

func set_entry_picture(kind, id, src_path):
	if not kind in ENTRY_PICTURE_WIDTH:
		return "Only relics, powers, card items and keywords take a picture here."
	if not model.is_custom(kind, id):
		return "That is base content: make an editable copy first."
	var saved = save_entry_picture(kind, id, src_path)
	if saved["error"] != "":
		return saved["error"]
	var e = model.pack[kind][id].duplicate(true)
	e["image"] = saved["image"]
	model.update(kind, id, e)
	return ""

# Copies a picture into the pack for an entry (no content change): {"error", "image" (pack path), "full"}.
# The champion page uses it for parts it holds as working copies, then sets their "image" itself.
func save_entry_picture(kind, id, src_path):
	var out = {"error": "", "image": "", "full": ""}
	if not str(id).begins_with(StudioModel.PACK_ID + ":"):
		out["error"] = "That is base content: make an editable copy first."
		return out
	var ext = str(src_path).get_extension().to_lower()
	if not ext in ["png", "jpg", "jpeg", "webp"]:
		out["error"] = "Pick a .png, .jpg or .webp picture."
		return out
	var img = ArtFolder.load_image(src_path)
	if img == null:
		out["error"] = "Could not read that picture."
		return out
	var width = ENTRY_PICTURE_WIDTH.get(kind, 512)
	if img.get_width() > width:
		img.resize(width, int(round(img.get_height() * float(width) / img.get_width())), Image.INTERPOLATE_LANCZOS)
	# keyword icons keep their see-through background, so they stay png
	var png = ext == "png" or kind == "keywords"
	var name = "images/%s-%s.%s" % [kind.trim_suffix("s"), slug(str(id).get_slice(":", 1)).replace("_", "-"), "png" if png else "jpg"]
	DirAccess.make_dir_recursive_absolute("%s/images" % model.dir())
	var full = "%s/%s" % [model.dir(), name]
	var err = img.save_png(full) if png else img.save_jpg(full, 0.88)
	if err != OK:
		out["error"] = "Could not save the picture into the pack."
		return out
	ArtFolder.add_pack_picture(kind, id, full)
	load("res://src/ui/card_widget.gd")._textures.erase(full)
	out["image"] = name
	out["full"] = full
	return out

func clear_entry_picture(kind, id):
	if not model.is_custom(kind, id) or not model.pack[kind][id].has("image"):
		return
	var e = model.pack[kind][id].duplicate(true)
	e.erase("image")
	model.update(kind, id, e)
	ArtFolder.remove_pack_picture(kind, id)

# The picture an entry shows: its pack picture, else drop-in art ("" when it has none).
func entry_picture(kind, id):
	var e = get_entry(kind, id)
	if e != null:
		var img = StudioModel.image_of(e)
		if img != "" and FileAccess.file_exists("%s/%s" % [model.dir(), img]):
			return "%s/%s" % [model.dir(), img]
	return ArtFolder.keyword_icon(id) if kind == "keywords" else ArtFolder.find(kind, id)
