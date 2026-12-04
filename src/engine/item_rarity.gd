extends RefCounted
# Card items that climb in rarity (Gilda Rivetbright's Outfit and Hone) and Talismans (Peregrine Thimble).
# No UI. `c` is the combat engine. Everything random goes through c.rng.
#
# Ladder items: an item with "ladder" (a name shared by its four versions) and "upgrades_to" (the next rarity's
# item id). Outfit puts a random ladder item of a given rarity on a unit already on the board; Hone swaps an item
# for its upgrades_to version. The unit's card becomes the derived "card@item" id, so the item's stats, keywords
# and abilities work like any other card item.
#
# Talismans: spell cards with "talisman": true. Drawn with an ally on board, they are used at once (Combat.draw_card).
# Their op "talisman" rolls a rarity, then grants an ally that rarity's stats and random keywords.

const RANKS = ["common", "rare", "epic", "legendary"]
const TALISMAN_WEIGHTS = [60, 25, 12, 3]      # common, rare, epic, legendary (out of 100)
const LUCK_STEP = 10                          # each Luck point moves this much weight away from common
const TALISMAN_STATS = [1, 2, 3, 4]           # +N|+N by rarity
const TALISMAN_POOLS = [
	["tough", "quick_attack", "challenger", "impact"],
	["overwhelm", "lifesteal", "elusive", "fearsome", "regeneration"],
	["double_attack", "spellshield", "fury", "deathless"],
]

static func rank(rarity) -> int:
	return max(0, RANKS.find(str(rarity)))

# ---------- Outfit and Hone ----------
static func ladder_items(db, rarity):
	var out = []
	for id in db.items:
		var it = db.items[id]
		if it.has("ladder") and it.get("rarity", "common") == rarity:
			out.append(id)
	out.sort()
	return out

# Gives a unit on the board a random ladder item of that rarity it does not already have a version of.
static func outfit(c, u, rarity) -> bool:
	if u == null:
		return false
	var have = []
	for item_id in c.db.items_on(u["card"]):
		have.append(c.db.items.get(item_id, {}).get("ladder", item_id))
	var pool = ladder_items(c.db, rarity).filter(func(id): return not have.has(c.db.items[id]["ladder"]) and c.db.why_no_item(u["card"], id) == "")
	if pool.is_empty():
		return false
	var item_id = pool[c.rng.next_int(pool.size())]
	_swap_card(c, u, c.db.with_item(u["card"], item_id))
	c._log("%s is outfitted with %s" % [c.card(u["card"])["name"], c.db.items[item_id]["name"]])
	return true

# The lowest-rarity item on the unit that can still be honed, or "".
static func lowest_item(c, u):
	var best = ""
	for item_id in c.db.items_on(u["card"]):
		var it = c.db.items.get(item_id, {})
		if str(it.get("upgrades_to", "")) == "" or not c.db.items.has(it["upgrades_to"]):
			continue
		if best == "" or rank(it.get("rarity")) < rank(c.db.items[best].get("rarity")):
			best = item_id
	return best

# Swaps one item on the unit for its next rarity. Returns false if it cannot be honed.
static func hone_item(c, u, item_id) -> bool:
	if u == null or item_id == "":
		return false
	var next_id = str(c.db.items.get(item_id, {}).get("upgrades_to", ""))
	if next_id == "":
		return false
	var parts = c.db.items_on(u["card"])
	var i = parts.find(item_id)
	if i == -1:
		return false
	parts[i] = next_id
	var into = c.db.base_of(u["card"]) + c.db.ITEM_SEP + c.db.ITEM_SEP.join(PackedStringArray(parts))
	if not c.db.materialize(into):
		return false
	_swap_card(c, u, into)
	c._log("%s's %s becomes %s" % [c.card(u["card"])["name"], c.db.items[item_id]["name"], c.db.items[next_id]["name"]])
	c.honed(u, rank(c.db.items[next_id].get("rarity")))
	return true

# Hone `steps` times. Default: each step raises the single lowest-rarity item among the units (ties: the first).
# each: every unit gets its own steps. all_items: every item on every unit goes up each step.
static func hone(c, units, steps, each = false, all_items = false):
	for s in range(max(0, steps)):
		if all_items or each:
			for u in units:
				if all_items:
					for item_id in c.db.items_on(u["card"]):
						hone_item(c, u, item_id)
				else:
					hone_item(c, u, lowest_item(c, u))
			continue
		var pick = null
		var pick_item = ""
		for u in units:
			var it = lowest_item(c, u)
			if it != "" and (pick_item == "" or rank(c.db.items[it].get("rarity")) < rank(c.db.items[pick_item].get("rarity"))):
				pick = u
				pick_item = it
		if pick == null:
			return
		hone_item(c, pick, pick_item)

# Epic and legendary items on a side's units.
static func fine_items(c, p) -> int:
	var n = 0
	for u in c.players[p]["board"]:
		for item_id in c.db.items_on(u["card"]):
			if rank(c.db.items.get(item_id, {}).get("rarity", "common")) >= 2:
				n += 1
	return n

# The card changes to its new derived id: stats move by the difference and the item's new keywords are added.
# Buffs, damage, granted keywords and stacks stay.
static func _swap_card(c, u, into):
	if into == "" or into == u["card"]:
		return
	var old = c.card(u["card"])
	var next_card = c.card(into)
	c._restat(u, u["card"], into)
	for kw in next_card.get("keywords", []):
		if old.get("keywords", []).has(kw):
			continue
		if c.is_stacking(kw):
			c.add_stacks(u, kw, 1)
		elif not u["keywords"].has(kw):
			u["keywords"].append(kw)
	u["card"] = into

# The best ladder item on each of a side's units, by base card (kept for the adventure after a win).
static func best_items(c, p):
	var out = {}
	for u in c.players[p]["board"]:
		var best = ""
		for item_id in c.db.items_on(u["card"]):
			var it = c.db.items.get(item_id, {})
			if not it.has("ladder"):
				continue
			if best == "" or rank(it.get("rarity")) > rank(c.db.items[best].get("rarity")):
				best = item_id
		if best == "":
			continue
		var key = c.db.base_of(u["card"])
		var old = str(out.get(key, ""))
		if old == "" or rank(c.db.items[best].get("rarity")) > rank(c.db.items[old].get("rarity")):
			out[key] = best
	return out

# Puts a kept item on the first copy of its card in an adventure deck (or raises that copy's lower version of it).
# Returns the new deck index changed, or -1.
static func keep_in_deck(db, deck, base_id, item_id) -> int:
	var it = db.items.get(item_id, {})
	for i in range(deck.size()):
		if db.base_of(deck[i]) != base_id:
			continue
		var parts = db.items_on(deck[i])
		for j in range(parts.size()):
			var other = db.items.get(parts[j], {})
			if other.get("ladder", "") == it.get("ladder", "-"):
				if rank(other.get("rarity")) >= rank(it.get("rarity")):
					return -1
				parts[j] = item_id
				var into = db.base_of(deck[i]) + db.ITEM_SEP + db.ITEM_SEP.join(PackedStringArray(parts))
				if db.materialize(into):
					deck[i] = into
					return i
				return -1
	for i in range(deck.size()):
		if db.base_of(deck[i]) == base_id:
			var added = db.with_item(deck[i], item_id)
			if added != "":
				deck[i] = added
				return i
	return -1

# ---------- Talismans ----------
# Rarity weights after Luck (each point moves LUCK_STEP of common's weight up: half to rare, the rest split).
static func weights(luck):
	var w = TALISMAN_WEIGHTS.duplicate()
	var move = min(w[0], LUCK_STEP * max(0, luck))
	w[0] -= move
	var to_rare = move / 2
	var to_epic = move * 3 / 10
	w[1] += to_rare
	w[2] += to_epic
	w[3] += move - to_rare - to_epic
	return w

static func roll_rank(c, luck) -> int:
	var w = weights(luck)
	var total = 0
	for x in w:
		total += x
	var r = c.rng.next_int(max(1, total))
	for i in range(w.size()):
		if r < w[i]:
			return i
		r -= w[i]
	return 0

# op "talisman": rolls for `count` allies (cards with "talisman_magnet" are picked first, then at random).
# Player counters change it: luck (better odds), talisman_rolls (extra rolls, the best kept), talisman_targets
# (more allies), talisman_pity (every Nth Talisman is at least epic), talisman_legend_all (a legendary also hits
# every other ally).
static func use_talisman(c, p, count, extra_luck):
	var counters = c.players[p]["counters"]
	var ids = c.board_ids(p)
	if ids.is_empty():
		return
	var picks = []
	for uid in ids:
		if c.card(c.find_unit(uid)["card"]).get("talisman_magnet", false):
			picks.append(uid)
	var rest = ids.filter(func(uid): return not picks.has(uid))
	while not rest.is_empty():
		picks.append(rest.pop_at(c.rng.next_int(rest.size())))
	var n = max(1, count + int(counters.get("talisman_targets", 0)))
	var luck = int(counters.get("luck", 0)) + extra_luck
	for uid in picks.slice(0, n):
		var u = c.find_unit(uid)
		var r = 0
		for i in range(1 + int(counters.get("talisman_rolls", 0))):
			r = max(r, roll_rank(c, luck))
		r = min(3, r + int(c.card(u["card"]).get("talisman_bonus", 0)))
		var pity = int(counters.get("talisman_pity", 0))
		var since = int(counters.get("talismans_since_epic", 0)) + 1
		if pity > 0 and since >= pity:
			r = max(r, 2)
		counters["talismans_since_epic"] = 0 if r >= 2 else since
		var kws = _talisman_keywords(c, r)
		_bless(c, p, u, r, kws)
		if r == 3 and int(counters.get("talisman_legend_all", 0)) > 0:
			for other in c.players[p]["board"]:
				if other != u:
					_bless(c, p, other, r, kws, false)
		c.talisman_landed(p, u, r)

static func _talisman_keywords(c, r):
	var pool = []
	var n = 1
	match r:
		0: pool = TALISMAN_POOLS[0].duplicate()
		1: pool = TALISMAN_POOLS[1].duplicate()
		2:
			pool = TALISMAN_POOLS[2].duplicate()
			n = 2
		_:
			pool = TALISMAN_POOLS[1] + TALISMAN_POOLS[2]
			n = 3
	var out = []
	while out.size() < n and not pool.is_empty():
		out.append(pool.pop_at(c.rng.next_int(pool.size())))
	return out

static func _bless(c, p, u, r, kws, announce = true):
	var s = c.effect_amount(p, TALISMAN_STATS[r])
	u["power"] += s
	u["health"] += s
	for kw in kws:
		if c.is_stacking(kw):
			c.add_stacks(u, kw, 1)
		elif not u["keywords"].has(kw):
			u["keywords"].append(kw)
	if r == 3 and not u["keywords_temp"].has("barrier"):
		u["keywords_temp"].append("barrier")
	if announce:
		var names = []
		for kw in kws:
			names.append(c.db.keywords.get(kw, {}).get("name", kw))
		c._log("A %s Talisman lands on %s: +%d|+%d, %s" % [RANKS[r], c.card(u["card"])["name"], s, s, ", ".join(PackedStringArray(names))])
		c.fx.append({"t": "talisman", "uid": u["uid"], "rarity": RANKS[r], "keywords": kws})
