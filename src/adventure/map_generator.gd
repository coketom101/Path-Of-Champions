extends RefCounted
# Builds random adventures (maps) from a seed, using the loaded adventures as the source of enemies, events,
# reward pools and prices. The result is a normal adventure Dictionary: it passes the content validator and
# is stored inside the run save (state["generated"]), so a random run resumes exactly.
# Nothing here is hardcoded content: enemies and events come from content/base/adventures.json or packs.
const Rng = preload("res://src/engine/rng.gd")

var db
var rng

func _init(card_db):
	db = card_db

# opts:
#   id, name, description: shown in menus (id must look like pack:name)
#   difficulty 1-5: which source adventures enemies come from and how much Nexus they get
#   columns: map length, including the start and the boss (5-12)
#   boss_rush: every battle is a boss, with a healer or reward between bosses
#   enemy_powers: powers given to every enemy (weekly mutators)
#   enemy_nexus: extra Nexus for every enemy (endless floors)
func generate(seed_value, opts = {}):
	rng = Rng.new(max(1, int(seed_value)))
	var difficulty = clamp(int(opts.get("difficulty", 2)), 1, 5)
	var columns = clamp(int(opts.get("columns", 7)), 5, 12)
	var src = _sources(difficulty)
	var base = src["base"]
	var nodes = []
	var layout = []   # per column: node ids
	if opts.get("boss_rush", false):
		layout = _boss_rush_layout(columns)
	else:
		layout = _layout(columns)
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
	var out = {"encounter": [], "elite": [], "boss": [], "event": [], "base": {}}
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
			if n["type"] in ["encounter", "elite", "boss"] and n.has("enemy"):
				out[n["type"]].append({"enemy": n["enemy"], "name": n.get("name", ""), "description": n.get("description", ""),
					"reward": n.get("reward", {}), "difficulty": d + (3 if a.get("nightmare", false) else 0)})
			elif n["type"] == "event" and n.has("event"):
				out["event"].append({"event": n["event"], "name": n.get("name", "Event"), "description": n.get("description", "")})
	for kind in ["encounter", "elite", "boss"]:
		# Prefer enemies near the chosen difficulty; fall back to any.
		var near_list = out[kind].filter(func(e): return abs(e["difficulty"] - difficulty) <= 1)
		if not near_list.is_empty():
			out[kind] = near_list
	return out

# Stop types per column. Column 0 is a battle, the last is the boss, the one before it offers rest.
func _layout(columns):
	var out = [["encounter"]]
	var shop_at = 2 + rng.next_int(max(1, columns - 4))
	var support_at = 1 + rng.next_int(max(1, columns - 3))
	for x in range(1, columns - 2):
		var count = 2 + rng.next_int(2)
		var col = []
		for i in range(count):
			col.append(_pick_type(x))
		if x == shop_at:
			col[0] = "shop"
		if x == support_at:
			col[col.size() - 1] = "champion"
		if not col.has("encounter") and not col.has("elite"):
			col[rng.next_int(col.size())] = "encounter"
		out.append(col)
	out.append(["healer", "power"] if rng.next_int(2) == 0 else ["healer", "elite"])
	out.append(["boss"])
	return out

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
	var out = [["power", "item"], ["card", "champion"]]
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
			if src["event"].is_empty():
				n["type"] = "gold"
				n["reward"] = {"gold": 20}
				n["name"] = "Abandoned Camp"
				return
			var ev = src["event"][rng.next_int(src["event"].size())]
			n["event"] = ev["event"].duplicate(true)
			n["name"] = ev["name"]
			n["description"] = ev["description"]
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
			n["description"] = "A champion offers to travel with you."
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
