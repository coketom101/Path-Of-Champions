extends RefCounted
# Builds random adventures (maps) from a seed, using the loaded adventures as the source of enemies, events,
# reward pools and prices. The result is a normal adventure Dictionary: it passes the content validator and
# is stored inside the run save (state["generated"]), so a random run resumes exactly.
# Nothing here is hardcoded content: enemies and events come from content/base/adventures.json or packs.
const Rng = preload("res://src/engine/rng.gd")

var db
var rng
var _seed = 0

func _init(card_db):
	db = card_db

# opts:
#   id, name, description: shown in menus (id must look like pack:name)
#   difficulty 1-5: which source adventures enemies come from and how much Nexus they get
#   columns: map length, including the start and the boss (5-12; the opening adds 2)
#   boss_rush: every battle is a boss, with a healer or reward between bosses
#   enemy_powers: powers given to every enemy (weekly mutators)
#   enemy_nexus: extra Nexus for every enemy (endless floors)
#   secret_path: false leaves out the hidden trail and secret boss (on by default when the loaded adventures have
#            secret bosses to borrow; never in boss rush)
#   opening: false leaves out the standard opening (power, one battle, support champion); endless floors after
#            the first do. Maps always get a mid-boss and a champion item stop (src/adventure/adventure_structure.gd).
func generate(seed_value, opts = {}):
	rng = Rng.new(max(1, int(seed_value)))
	_seed = int(seed_value)
	var difficulty = clamp(int(opts.get("difficulty", 2)), 1, 5)
	var opening = opts.get("opening", true)
	# The opening adds two columns in front of the map's own length.
	var columns = clamp(int(opts.get("columns", 7)) + (2 if opening and not opts.get("boss_rush", false) else 0), 5, 14)
	var src = _sources(difficulty)
	var base = src["base"]
	var nodes = []
	var layout = []   # per column: node ids
	if opts.get("boss_rush", false):
		layout = _boss_rush_layout(columns)
	else:
		layout = _layout(columns, opening)
	var bonus = int(opts.get("enemy_nexus", 0))
	for x in range(layout.size()):
		var col = layout[x]
		for y in range(col.size()):
			var t = col[y]
			# Rows: one stop sits in the middle, two at the edges, three fill the column.
			var row = 1 if col.size() == 1 else (y * 2 if col.size() == 2 else y)
			var n = {"id": "n%d_%d" % [x, y], "type": t, "x": x, "y": row, "next": []}
			_fill(n, src, difficulty, bonus)
			nodes.append(n)
	_link(nodes, layout)
	# Mid-bosses (bosses with stops after them) reward a champion item and a power.
	for n in nodes:
		if n["type"] == "boss" and not n["next"].is_empty():
			n["reward"] = {"gold": int(n.get("reward", {}).get("gold", 25)), "choose": "item", "target": "champion", "then": {"choose": "power"}}
			n["description"] = "Mid-boss: beat it for a champion item and a power."
	var adv = {
		"id": opts.get("id", "gen:random"), "name": opts.get("name", "Uncharted Road"),
		"description": opts.get("description", "A road no map has drawn. Every step is new."),
		"difficulty": difficulty, "generated": true, "region": opts.get("region", "Uncharted"),
		"art": {"motif": ["moon", "lantern", "claw", "mirror", "anvil"][rng.next_int(5)], "hue": rng.next_int(360)},
		"champions": db.champions.keys(),
		"start": {"nexus": int(base.get("start", {}).get("nexus", 20)), "gold": int(base.get("start", {}).get("gold", 0)), "nodes": _column_ids(layout, 0)},
		"pools": base.get("pools", {}).duplicate(true), "prices": base.get("prices", {}).duplicate(true),
		"power_weights": base.get("power_weights", {"common": 6, "rare": 3, "epic": 1, "legendary": 1}).duplicate(),
		"healer_amount": int(base.get("healer_amount", 8)),
		"xp": {"per_win": int(base.get("xp", {}).get("per_win", 10)), "completion": int(base.get("xp", {}).get("completion", 50))},
		"nodes": nodes}
	if opts.get("secret_path", true) and not opts.get("boss_rush", false):
		_add_secret_path(nodes, src)
	var enemy_powers = opts.get("enemy_powers", [])
	if not enemy_powers.is_empty():
		adv["mutators"] = {"enemy_powers": enemy_powers.duplicate()}
	return adv

static func _column_ids(layout, x):
	var out = []
	for y in range(layout[x].size()):
		out.append("n%d_%d" % [x, y])
	return out

# Enemies, events and the adventure whose pools and prices are used, from the loaded (non-generated) adventures.
func _sources(difficulty):
	var out = {"encounter": [], "elite": [], "boss": [], "event": [], "secret": [], "base": {}}
	var ids = db.adventures.keys()
	ids.sort()
	var best = 99
	for id in ids:
		var a = db.adventures[id]
		if a.get("generated", false):
			continue
		var d = int(a.get("difficulty", 1))
		var near = abs(d - difficulty) + (2 if a.get("nightmare", false) else 0)
		if near < best:
			best = near
			out["base"] = a
		for n in a.get("nodes", []):
			if n["type"] == "boss" and n.has("secret") and n.has("enemy"):
				out["secret"].append({"enemy": n["enemy"], "name": n.get("name", ""), "description": n.get("description", ""),
					"reward": n.get("reward", {}), "difficulty": d + (3 if a.get("nightmare", false) else 0)})
				continue
			if n["type"] in ["encounter", "elite", "boss"] and n.has("enemy"):
				out[n["type"]].append({"enemy": n["enemy"], "name": n.get("name", ""), "description": n.get("description", ""),
					"reward": n.get("reward", {}), "difficulty": d + (3 if a.get("nightmare", false) else 0)})
			elif n["type"] == "event" and n.has("event"):
				out["event"].append({"event": n["event"], "name": n.get("name", "Event"), "description": n.get("description", "")})
	for kind in ["encounter", "elite", "boss", "secret"]:
		# Prefer enemies near the chosen difficulty; fall back to any.
		var near_list = out[kind].filter(func(e): return abs(e["difficulty"] - difficulty) <= 1)
		if not near_list.is_empty():
			out[kind] = near_list
	return out

# Stop types per column. With the opening: a power, one battle, then a support champion; otherwise column 0 is a
# battle. A mid-boss stands alone in a middle column, one column offers a champion item stop ("champion_item"),
# the last column is the boss and the one before it offers rest.
func _layout(columns, opening = true):
	var out = [["power"], ["encounter"], ["champion"]] if opening else [["encounter"]]
	var first = out.size()
	var last = columns - 2   # the rest column
	var mid_at = first + max(1, (last - first) / 2)
	var shop_at = first + rng.next_int(max(1, mid_at - first))
	var item_at = first + rng.next_int(max(1, last - first))
	if item_at == mid_at:
		item_at = first
	var support_at = -1 if opening else 1 + rng.next_int(max(1, columns - 3))
	for x in range(first, last):
		if x == mid_at:
			out.append(["boss"])
			continue
		var count = 2 + rng.next_int(2)
		var col = []
		for i in range(count):
			col.append(_trader_or(_pick_type(x), x, i))
		if x == shop_at:
			col[0] = "shop"
		if x == support_at:
			col[col.size() - 1] = "champion"
		if x == item_at:
			col[1] = "champion_item"
		if not col.has("encounter") and not col.has("elite"):
			var spots = range(col.size()).filter(func(i): return not col[i] in ["shop", "champion_item"])
			col[spots[rng.next_int(spots.size())] if not spots.is_empty() else 0] = "encounter"
		out.append(col)
	out.append(["healer", "power"] if rng.next_int(2) == 0 else ["healer", "elite"])
	out.append(["boss"])
	return out

func _has_traders():
	for id in db.stops:
		if db.stops[id].get("kind", "") == "trader":
			return true
	return false

# Library events (stops.json, kind "event") join the events of the loaded adventures.
func _library_events():
	var out = []
	var ids = db.stops.keys()
	ids.sort()
	for id in ids:
		var e = db.stops[id]
		if e.get("kind", "") == "event":
			out.append({"name": e.get("name", "Event"), "description": e.get("description", ""), "event": e["event"]})
	return out

# About two in five card and gold stops become traders when the content has traders. The roll is a hash of the
# seed and the spot, not the map's random stream, so maps made before traders existed keep their other stops.
func _trader_or(t, x, i):
	if not t in ["card", "gold"] or not _has_traders():
		return t
	return "trader" if (hash("trader|%d|%d|%d" % [_seed, x, i]) & 0xffff) % 5 < 2 else t

func _pick_type(x):
	var table = [["encounter", 40], ["elite", 12 if x >= 2 else 0], ["event", 12], ["card", 8], ["power", 8], ["item", 7], ["gold", 5], ["healer", 4], ["relic", 4],
		["upgrade", 4], ["removal", 3], ["treasure", 3 if x >= 2 else 0]]
	var total = 0
	for e in table:
		total += e[1]
	var roll = rng.next_int(total)
	for e in table:
		roll -= e[1]
		if roll < 0:
			return e[0]
	return "encounter"

# Boss rush: two reward columns to build the deck first, then a boss in every other column with rest or a reward between them.
func _boss_rush_layout(columns):
	var bosses = max(3, (columns - 2) / 2)
	var out = [["power"], ["champion"], ["champion_item", "card"]]
	for i in range(bosses):
		out.append(["boss"])
		if i < bosses - 1:
			out.append(["healer", ["power", "item", "card"][rng.next_int(3)]])
	return out

func _fill(n, src, difficulty, bonus):
	match n["type"]:
		"encounter", "elite", "boss":
			var list = src[n["type"]]
			if list.is_empty():
				list = src["encounter"]
			var pick = list[rng.next_int(list.size())]
			n["enemy"] = pick["enemy"].duplicate(true)
			n["enemy"]["nexus"] = clamp(int(n["enemy"].get("nexus", 20)) + bonus, 5, 200)
			n["name"] = pick["name"] if pick["name"] != "" else n["type"].capitalize()
			n["description"] = pick["description"]
			n["reward"] = pick["reward"].duplicate(true)
			n["reward"].erase("pool")   # pools belong to the source adventure
		"event":
			var events = src["event"] + _library_events()
			if events.is_empty():
				n["type"] = "gold"
				n["reward"] = {"gold": 20}
				n["name"] = "Abandoned Camp"
				return
			var ev = events[rng.next_int(events.size())]
			n["event"] = ev["event"].duplicate(true)
			n["name"] = ev["name"]
			n["description"] = ev["description"]
		"trader":
			var ids = []
			for id in db.stops:
				if db.stops[id].get("kind", "") == "trader":
					ids.append(id)
			ids.sort()
			n["trader"] = ids[rng.next_int(ids.size())]
			n["name"] = db.stops[n["trader"]].get("name", "Trader")
			n["description"] = db.stops[n["trader"]].get("description", "")
		"shop":
			n["name"] = "Wayside Market"
			n["shop"] = {"cards": 3, "powers": 1, "items": 1}
		"healer":
			n["name"] = "Quiet Spring"
		"gold":
			n["name"] = "Abandoned Camp"
			n["reward"] = {"gold": 15 + 5 * difficulty}
		"champion":
			n["name"] = "Wandering Ally"
			n["description"] = "A champion offers to travel with you. Their support cards arrive with an item each."
		"champion_item":
			n["type"] = "item"
			n["name"] = "Armsmith's Camp"
			n["description"] = "A smith who only works on champions: choose an item for one of your champion cards."
			n["reward"] = {"choose": "item", "target": "champion"}
		"card", "power", "item", "relic":
			n["name"] = {"card": "Lost Satchel", "power": "Shrine", "item": "Tinker's Cart", "relic": "Old Reliquary"}[n["type"]]
		"upgrade":
			n["name"] = "Roadside Forge"
		"removal":
			n["name"] = "Quiet Shrine"
			n["description"] = "Leave behind what you no longer need."
		"treasure":
			n["name"] = "Buried Cache"
			n["reward"] = {"gold": 20 + 5 * difficulty, "choose": "power", "min_rarity": "rare"}

# Hidden path: a secret elite (the hidden trail) branching off before the rest column, and a secret boss behind it
# that ends the map instead of the normal boss. Both stay hidden until a condition rolled from the seed holds.
# Uses its own hash-seeded roll so the rest of the map is the same with or without it.
const SECRET_CONDITIONS = [{"wins": 4}, {"flawless": 1}, {"elites": 1}, {"powers": 4}, {"wins": 5}, {"flawless": 2}]

func _add_secret_path(nodes, src):
	if src["secret"].is_empty() or src["elite"].is_empty():
		return
	var roll = Rng.new(abs(hash("secret|%d" % _seed)) % 0x7fffffff + 1)
	var final = null
	var low = 0
	for n in nodes:
		low = max(low, int(n["y"]) + 1)
		if n["type"] == "boss" and n["next"].is_empty():
			final = n
	if final == null:
		return
	var rest = nodes.filter(func(n): return n["next"].has(final["id"]))
	var before = nodes.filter(func(n): return rest.any(func(r): return n["next"].has(r["id"])))
	if before.is_empty():
		return
	var cond = SECRET_CONDITIONS[roll.next_int(SECRET_CONDITIONS.size())].duplicate()
	var guard = src["elite"][roll.next_int(src["elite"].size())]
	var boss = src["secret"][roll.next_int(src["secret"].size())]
	var trail = {"id": "hidden_trail", "type": "elite", "name": "Hidden Trail", "x": int(rest[0]["x"]), "y": low, "next": ["hidden_boss"],
		"secret": cond, "enemy": guard["enemy"].duplicate(true), "reward": {"gold": 40, "choose": "power", "min_rarity": "epic"},
		"description": "A hidden path: it appeared because you met its condition. Its guard is tough; the boss behind it is tougher."}
	trail["enemy"]["nexus"] = int(trail["enemy"].get("nexus", 10)) + 3
	var secret = cond.duplicate()
	secret["visited"] = ["hidden_trail"]
	var sb = {"id": "hidden_boss", "type": "boss", "name": boss["name"] if boss["name"] != "" else "Secret Boss", "x": int(final["x"]), "y": low,
		"next": [], "secret": secret, "secret_boss": true, "enemy": boss["enemy"].duplicate(true), "description": boss["description"],
		"reward": {"gold": int(boss["reward"].get("gold", 80)), "choose": "relic", "min_rarity": "epic", "then": {"choose": "power", "min_rarity": "legendary"}}}
	for n in before:
		n["next"].append("hidden_trail")
	nodes.append(trail)
	nodes.append(sb)

# Links each column to the next without crossing routes: node i of a column with a nodes goes to the
# nodes of the next column whose share of the height overlaps its own. Every node gets an incoming link.
func _link(nodes, layout):
	var by_id = {}
	for n in nodes:
		by_id[n["id"]] = n
	for x in range(layout.size() - 1):
		var a = layout[x].size()
		var b = layout[x + 1].size()
		for i in range(a):
			var lo = float(i) / a
			var hi = float(i + 1) / a
			var src = by_id["n%d_%d" % [x, i]]
			for j in range(b):
				var jlo = float(j) / b
				var jhi = float(j + 1) / b
				if jlo < hi and jhi > lo:
					src["next"].append("n%d_%d" % [x + 1, j])
