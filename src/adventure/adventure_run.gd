extends RefCounted
# Adventure run state and rules, with no UI. The whole run is one JSON-safe Dictionary (`state`),
# so it can be saved at any point and resumed. Randomness comes from a seeded Rng whose state is
# stored in the run, so the same seed and the same choices give the same adventure.
const Rng = preload("res://src/engine/rng.gd")
const MapGenerator = preload("res://src/adventure/map_generator.gd")
const CardLibrary = preload("res://src/content/card_library.gd")
const World = preload("res://src/adventure/world.gd")
const ItemRarity = preload("res://src/engine/item_rarity.gd")
const Wayfarers = preload("res://src/adventure/wayfarers.gd")
const RelicSets = preload("res://src/content/relic_sets.gd")
const RunExtras = preload("res://src/adventure/run_extras.gd")
const VERSION = 1
const COMBAT_TYPES = ["encounter", "elite", "boss"]
const NODE_TYPES = ["encounter", "elite", "boss", "shop", "healer", "card", "power", "relic", "gold", "event", "item", "champion",
	"upgrade", "removal", "treasure", "trader"]
# A treasure stop with no "reward" of its own: some gold and a choice of rare-or-better powers.
const TREASURE = {"gold": 30, "choose": "power", "min_rarity": "rare"}
const RARITY_RANK = {"common": 0, "rare": 1, "epic": 2, "legendary": 3}
const MIN_DECK = 10   # removal stops never take the deck below this
const ITEM_PRICES = {"common": 25, "rare": 40, "epic": 60, "legendary": 80}

var db
var state = {}
var rng
var _library = null   # CardLibrary for card regions, built on first use

func _init(card_db, saved = null):
	db = card_db
	rng = Rng.new(1)
	if saved != null:
		state = saved
		rng.state = int(state["rng"])
		# Cards with items are derived cards; build them again (ids whose content is missing are kept as they are).
		for id in state.get("deck", []):
			db.materialize(id)
		# Upgraded relics ("<id>+<rank>") are derived relics; build them again too.
		for id in state.get("relics", []):
			db.ability_source(id)

# Stop tiers, traders and richer events (src/adventure/wayfarers.gd). Made on demand so no reference cycle is kept.
func wayfarers():
	return Wayfarers.new(self)

func stop_tier(n) -> String:
	return wayfarers().stop_tier(n)

# Comeback boon (economy "comeback", src/progression/progression.gd take_comeback): a free choice of `count` powers
# of `rarity` (rerolls keep the rarity), claimed from the map whenever the player likes, plus `rerolls` rerolls.
func offer_comeback(cfg) -> bool:
	if typeof(cfg) != TYPE_DICTIONARY or cfg.is_empty():
		return false
	state["rerolls"] = int(state.get("rerolls", 0)) + int(cfg.get("rerolls", 0))
	state["comeback"] = {"count": int(cfg.get("count", 3)), "rarity": str(cfg.get("rarity", "common"))}
	_log("Comeback boon waiting: a free power choice")
	return true

func can_claim_comeback() -> bool:
	return typeof(state.get("comeback")) == TYPE_DICTIONARY and state.get("status", "") == "map"

func claim_comeback() -> bool:
	if not can_claim_comeback():
		return false
	var cfg = state["comeback"]
	state.erase("comeback")
	state["stay"] = {"status": "map", "offer": {}}
	state["comeback_rarity"] = str(cfg.get("rarity", "common"))   # rerolls of this choice keep the rarity
	_grant({"choose": "power", "count": int(cfg.get("count", 3))})
	return state["status"] == "reward"

# ---------- setup ----------
# `who` is a champion id (uses its starter deck) or a deck id (tests, sandbox).
# `bonuses` comes from Progression.start_bonuses(); `relics` are the equipped relic ids.
# `adventure_id` can also be a generated adventure Dictionary (random maps and modes); it is kept in the save.
# `mode` names the game mode ("" for a normal adventure); `mode_opts` are the generator options for endless floors,
# plus "second" (double champion: the second champion) and "picks"/"champion_copies" (draft).
# Any run (a mode or a normal adventure) can take "second" (a partner champion: duo bonus, src/adventure/run_extras.gd)
# and "curses" (curse ids picked before the run; their heat raises the rewards).
func start(adventure_id, who, seed_value, bonuses = {}, relics = [], mode = "", mode_opts = {}):
	var generated = null
	if typeof(adventure_id) == TYPE_DICTIONARY:
		generated = adventure_id
		adventure_id = generated["id"]
	var adv = generated if generated != null else db.adventures[adventure_id]
	rng = Rng.new(seed_value)
	var begin = adv.get("start", {})
	var champion_id = who if db.champions.has(who) else ""
	var deck_id = db.champions[who]["starter_deck"] if champion_id != "" else who
	var nexus = max(1, int(begin.get("nexus", 20)) + int(bonuses.get("max_nexus", 0)))
	var deck = db.deck_list(deck_id)
	var champ_card = db.decks[deck_id].get("champion", "")
	var partner = str(mode_opts.get("second", ""))
	if mode == "double" or (partner != "" and db.champions.has(partner) and partner != champion_id):
		deck = _double_deck(deck, champion_id, partner)
	elif mode == "draft":
		deck = []
		for i in range(int(mode_opts.get("champion_copies", 3))):
			deck.append(champ_card)
	deck.append_array(bonuses.get("cards", []))
	# Starting items (champion levels, constellation stars) go on every copy of that card.
	for pair in bonuses.get("items", []):
		for i in range(deck.size()):
			if db.base_of(deck[i]) == pair.get("card", ""):
				var id = db.with_item(deck[i], pair.get("item", ""))
				if id != "":
					deck[i] = id
	var powers = begin.get("powers", []).duplicate()
	for pw in bonuses.get("powers", []):
		if not powers.has(pw):
			powers.append(pw)
	state = {"save_version": VERSION, "adventure": adventure_id, "deck_id": deck_id, "champion_id": champion_id,
		"champion": db.decks[deck_id].get("champion", ""), "seed": seed_value,
		"deck": deck, "nexus": nexus, "max_nexus": nexus, "relics": relics.duplicate(), "relics_found": [], "xp": 0,
		"heal_bonus": int(bonuses.get("heal_bonus", 0)), "persist": {"counters": {}, "uses": {}},
		"gold": max(0, int(begin.get("gold", 0)) + int(bonuses.get("start_gold", 0))), "powers": powers,
		"revives": max(0, int(begin.get("revives", 0)) + int(bonuses.get("revives", 0))),
		"rerolls": max(0, int(begin.get("rerolls", 0)) + int(bonuses.get("rerolls", 0))), "supports": [],
		"position": "", "completed": [], "status": "map", "node": "", "offer": {}, "combat": {},
		"log": [], "stats": {"wins": 0, "gold_earned": 0, "cards_added": 0, "cards_removed": 0,
		"powers_gained": 0, "damage_taken": 0}}
	if generated != null:
		state["generated"] = generated
	_relic_start_bonuses()
	if mode != "":
		state["mode"] = mode
		state["mode_opts"] = mode_opts.duplicate(true)
		state["floor"] = 1
	if mode == "world" and typeof(mode_opts.get("world")) == TYPE_DICTIONARY:
		state["world"] = mode_opts["world"].duplicate(true)
		state["mode_opts"].erase("world")
	if db.champions.has(partner) and partner != champion_id and champion_id != "":
		state["second_champion"] = partner
		state["supports"] = [partner]
		_apply_duo()
	_apply_curses(mode_opts.get("curses", []))
	if mode == "draft":
		state["status"] = "draft"
		state["draft"] = {"left": int(mode_opts.get("picks", 20)), "options": [], "picked": 0}
		_roll_draft()
	_sync_rng()
	_log("Adventure started: %s with %s" % [adv["name"], db.decks[deck_id]["name"]])
	if state.has("world"):
		state["world"]["checkpoint"] = World.snapshot(state)

# Upgraded relics with no numbers to grow give a start bonus instead (src/progression/relic_ranks.gd "fallback").
func _relic_start_bonuses():
	for id in state["relics"]:
		var src = db.ability_source(id)
		if src == null:
			continue
		var b = src.get("start_bonus", {})
		if int(b.get("max_nexus", 0)) > 0:
			state["max_nexus"] += int(b["max_nexus"])
			state["nexus"] += int(b["max_nexus"])
		if int(b.get("gold", 0)) > 0:
			state["gold"] += int(b["gold"])

# ---------- double champion ----------
# The first champion's starter deck makes room for the second champion: 3 copies of its card and two copies of
# each of its support cards replace the most common other cards, so the deck keeps its size.
# ---------- duos and curses (src/adventure/run_extras.gd) ----------
# The duo bonus of the run's two champions: its powers and start changes.
func _apply_duo():
	var d = RunExtras.duo_for(db, state.get("champion_id", ""), state.get("second_champion", ""))
	if d == null:
		return
	state["duo"] = d["id"]
	for pw in d.get("powers", []):
		if db.ability_source(pw) != null and not state["powers"].has(pw):
			state["powers"].append(pw)
	_start_changes(d.get("start", {}))
	_log("Duo bonus: " + str(d.get("name", d["id"])))

func _apply_curses(ids):
	var valid = RunExtras.valid_curses(db, ids)
	if valid.is_empty():
		return
	var rules = RunExtras.curse_rules(db, valid)
	state["curses"] = valid
	state["heat"] = RunExtras.heat(db, valid)
	state["curse_rules"] = {"mutators": rules["mutators"], "run": rules["run"]}
	state["curse_gold"] = RunExtras.gold_per_win(state["heat"])
	_start_changes(rules["start"])
	_log("Curses taken: %d (heat %d)" % [valid.size(), state["heat"]])

func _start_changes(start):
	for k in start:
		match k:
			"nexus":
				state["max_nexus"] = max(1, int(state["max_nexus"]) + int(start[k]))
				state["nexus"] = clamp(int(state["nexus"]) + int(start[k]), 1, state["max_nexus"])
			"gold", "rerolls", "revives":
				state[k] = max(0, int(state.get(k, 0)) + int(start[k]))

# The run's heat (0 without curses) and a curse rule for shops, healers and reward choices (0 when none).
func heat():
	return int(state.get("heat", 0))

func curse_run(key):
	return int(state.get("curse_rules", {}).get("run", {}).get(key, 0))

func curse_price_factor() -> float:
	return max(0.1, 1.0 + curse_run("price_percent") / 100.0)

# Mutators for every battle: the adventure's own (Nightmares, modes) plus the curses'.
func run_mutators():
	var mut = adventure().get("mutators", {})
	var extra = state.get("curse_rules", {}).get("mutators", {})
	if typeof(extra) != TYPE_DICTIONARY or extra.is_empty():
		return mut
	return RunExtras.merge_mutators(mut, extra)

func _double_deck(deck, first_id, second_id):
	if not db.champions.has(second_id) or second_id == first_id:
		return deck
	var c2 = db.champions[second_id]
	var add = [c2["card"], c2["card"], c2["card"]]
	for id in c2.get("support_cards", []):
		if db.cards.has(id):
			add.append_array([id, id])
	var counts = {}
	for id in deck:
		if not db.cards[id].get("champion", false):
			counts[id] = counts.get(id, 0) + 1
	var out = deck.duplicate()
	var removed = 0
	while removed < add.size() and not counts.is_empty():
		var ids = counts.keys()
		ids.sort_custom(func(a, b): return [-counts[a], a] < [-counts[b], b])
		for id in ids:
			if removed >= add.size():
				break
			out.erase(id)
			counts[id] -= 1
			if counts[id] <= 0:
				counts.erase(id)
			removed += 1
	out.append_array(add)
	return out

# ---------- draft ----------
# Draft mode: the deck starts with the champion only; the player picks one of three cards until the picks run out.
# Offers come from the adventure's card pool and the champion's own starter deck; at most 3 copies of a card.
func _draft_pool():
	var pool = {}
	for id in adventure().get("pools", {}).get("cards", []):
		pool[id] = true
	if state.get("deck_id", "") != "" and db.decks.has(state["deck_id"]):
		for id in db.decks[state["deck_id"]]["cards"]:
			pool[id] = true
	var out = []
	for id in pool:
		if db.cards.has(id) and not db.cards[id].get("token", false) and not db.cards[id].get("champion", false) and not db.cards[id].get("loot", false) and state["deck"].count(id) < 3:
			out.append(id)
	out.sort()
	return out

# Each offer holds, when it can, one card from the champion's own deck and support cards, one from the champion's
# region and one from anywhere in the pool, in random order, so every draft can follow the champion's plan.
func _roll_draft():
	var pool = _draft_pool()
	rng.shuffle(pool)
	var own = {}
	var champ = state.get("champion_id", "")
	if db.champions.has(champ):
		for id in db.champions[champ].get("support_cards", []):
			own[id] = true
	if state.get("deck_id", "") != "" and db.decks.has(state["deck_id"]):
		for id in db.decks[state["deck_id"]]["cards"]:
			own[id] = true
	var regions = run_regions()
	var offer = []
	for want in ["own", "region"]:
		for id in pool:
			if offer.has(id):
				continue
			if (want == "own" and own.has(id)) or (want == "region" and regions.has(region_of(id)) and not own.has(id)):
				offer.append(id)
				break
	for id in pool:
		if offer.size() >= 3:
			break
		if not offer.has(id):
			offer.append(id)
	rng.shuffle(offer)
	state["draft"]["options"] = offer

# Spends a reroll for a new draft offer.
func draft_reroll():
	if state["status"] != "draft" or int(state.get("rerolls", 0)) <= 0:
		return false
	state["rerolls"] = int(state["rerolls"]) - 1
	_roll_draft()
	_sync_rng()
	return true

# The offer a careful player would take (used by the simulator's bot and as a hint): the champion's own cards
# first, then the champion's region, then whatever fills the mana curve and keeps about 60% units.
func draft_suggest():
	var opts = state.get("draft", {}).get("options", [])
	if opts.is_empty():
		return -1
	var own = {}
	var champ = state.get("champion_id", "")
	if db.champions.has(champ):
		for id in db.champions[champ].get("support_cards", []):
			own[id] = 3.0
	if state.get("deck_id", "") != "" and db.decks.has(state["deck_id"]):
		for id in db.decks[state["deck_id"]]["cards"]:
			own[id] = max(own.get(id, 0.0), 2.0)
	var curve = {}
	var units = 0
	for id in state["deck"]:
		var c = db.cards.get(db.base_of(id), {})
		var cost = min(int(c.get("cost", 0)), 6)
		curve[cost] = curve.get(cost, 0) + 1
		if c.get("type", "") == "unit":
			units += 1
	var target = {0: 1, 1: 3, 2: 5, 3: 5, 4: 4, 5: 3, 6: 2}
	var unit_share = float(units) / max(1, state["deck"].size())
	var regions = run_regions()
	var best = 0
	var best_score = -999.0
	for i in range(opts.size()):
		var c = db.cards[opts[i]]
		var cost = min(int(c.get("cost", 0)), 6)
		var score = own.get(opts[i], 0.0)
		if regions.has(region_of(opts[i])):
			score += 1.5
		score += 0.5 * (target.get(cost, 1) - curve.get(cost, 0))
		if c.get("type", "") == "unit":
			score += 1.0 if unit_share < 0.6 else -0.5
		score += 0.3 * c.get("keywords", []).size()
		if score > best_score:
			best_score = score
			best = i
	return best

func draft_pick(index):
	if state["status"] != "draft" or index < 0 or index >= state["draft"]["options"].size():
		return false
	var id = state["draft"]["options"][index]
	state["deck"].append(id)
	state["draft"]["left"] = int(state["draft"]["left"]) - 1
	state["draft"]["picked"] = int(state["draft"].get("picked", 0)) + 1
	if state["draft"]["left"] <= 0 or _draft_pool().is_empty():
		state["status"] = "map"
		state["draft"]["options"] = []
		_log("Draft finished: %d cards" % state["deck"].size())
	else:
		_roll_draft()
	_sync_rng()
	return true

func adventure():
	if state.has("generated"):
		return state["generated"]
	return db.adventures[state["adventure"]]

func node(node_id) -> Variant:
	for n in adventure()["nodes"]:
		if n["id"] == node_id:
			return n
	return null

func current_node() -> Variant:
	return node(state["node"])

func is_over():
	return state["status"] in ["won", "lost"]

func available_nodes():
	if state["status"] != "map":
		return []
	var out = adventure()["start"]["nodes"].duplicate() if state["position"] == "" else node(state["position"])["next"].duplicate()
	return out.filter(func(id): return node(id) != null and not is_hidden(node(id)))

# ---------- secret stops ----------
# A node with "secret": {conditions} stays hidden (not drawn, not reachable) until every condition holds:
# "elites" elite battles won, "gold" gold in hand, "powers" powers held, "nexus" Nexus health, "visited" node ids done,
# "flags" set by event options, "wins" battles won, "flawless" battles won without losing Nexus health,
# "heat" curse heat of the run, "duo" (1) a partner champion. A node with "secret_boss" marks a secret boss.
func is_hidden(n):
	return n.has("secret") and not secret_open(n)

func secret_open(n):
	var cond = n.get("secret", {})
	if typeof(cond) != TYPE_DICTIONARY:
		return true
	if cond.has("elites"):
		var won = 0
		for id in state["completed"]:
			var c = node(id)
			if c != null and c["type"] == "elite":
				won += 1
		if won < int(cond["elites"]):
			return false
	if cond.has("gold") and int(state["gold"]) < int(cond["gold"]):
		return false
	if cond.has("powers") and state["powers"].size() < int(cond["powers"]):
		return false
	if cond.has("nexus") and int(state["nexus"]) < int(cond["nexus"]):
		return false
	for id in cond.get("visited", []):
		if not state["completed"].has(id):
			return false
	for f in cond.get("flags", []):
		if not state.get("flags", []).has(str(f)):
			return false
	if cond.has("wins") and int(state.get("stats", {}).get("wins", 0)) < int(cond["wins"]):
		return false
	if cond.has("flawless") and int(state.get("stats", {}).get("flawless", 0)) < int(cond["flawless"]):
		return false
	if cond.has("heat") and heat() < int(cond["heat"]):
		return false
	if int(cond.get("duo", 0)) > 0 and not state.has("second_champion"):
		return false
	return true

# The reason a secret stop is still hidden, for hints ("" when it is open).
func secret_hint(n):
	var cond = n.get("secret", {})
	if typeof(cond) != TYPE_DICTIONARY or secret_open(n):
		return ""
	var bits = []
	if cond.has("elites"):
		bits.append("win %d elite battle%s" % [int(cond["elites"]), "" if int(cond["elites"]) == 1 else "s"])
	if cond.has("gold"):
		bits.append("hold %d gold" % int(cond["gold"]))
	if cond.has("powers"):
		bits.append("hold %d powers" % int(cond["powers"]))
	if cond.has("nexus"):
		bits.append("keep %d Nexus health" % int(cond["nexus"]))
	if not cond.get("visited", []).is_empty():
		bits.append("visit certain stops")
	if not cond.get("flags", []).is_empty():
		bits.append(str(cond.get("hint", "make a certain choice on the road")))
	if cond.has("wins"):
		bits.append("win %d battles" % int(cond["wins"]))
	if cond.has("flawless"):
		bits.append("win %d battle%s without losing Nexus health" % [int(cond["flawless"]), "" if int(cond["flawless"]) == 1 else "s"])
	if cond.has("heat"):
		bits.append("travel under curses of heat %d or more" % int(cond["heat"]))
	if int(cond.get("duo", 0)) > 0:
		bits.append("travel with a partner champion")
	return " and ".join(PackedStringArray(bits))

func _sync_rng():
	state["rng"] = rng.state

func _log(line):
	state["log"].append(line)

# ---------- moving on the map ----------
func enter(node_id):
	if not available_nodes().has(node_id):
		return false
	var n = node(node_id)
	state["node"] = node_id
	state["offer"] = {}
	state.erase("notice")
	state.erase("fight")
	var w = wayfarers()
	match n["type"]:
		"encounter", "elite", "boss":
			state["status"] = "combat"
			state["combat"] = {"seed": rng.next_int(0x7fffffff), "history": []}
			_log("Battle: " + n.get("name", n["type"]))
		"shop":
			state["status"] = "shop"
			var cfg = n.get("shop", {}).duplicate()
			cfg["cards"] = int(cfg.get("cards", 3)) + w.extra_options(n)
			state["offer"] = _make_shop(cfg, w.price_mult(n))
		"trader":
			state["status"] = "trader"
			state["offer"] = w.open_trader(n)
		"healer":
			state["status"] = "healer"
		"card", "power", "relic", "item", "champion":
			_grant(w.tiered_reward(n.get("reward", {"choose": n["type"]}), n))
		"gold":
			_grant(w.tiered_reward(n.get("reward", {}), n))
		"event":
			state["status"] = "event"
		"upgrade":
			_grant(w.tiered_reward(n.get("reward", {"choose": "upgrade", "count": 3}), n))
		"removal":
			state["status"] = "removal"
			state["offer"] = {"left": int(n.get("removals", 1)), "removed": 0}
		"treasure":
			_grant(w.tiered_reward(n.get("reward", TREASURE), n))
		_:
			return false
	_sync_rng()
	return true

# Gives fixed rewards, then opens a choice if the reward has one; otherwise finishes the node.
func _grant(reward):
	var gold = int(reward.get("gold", 0))
	if gold != 0:
		state["gold"] = max(0, state["gold"] + gold)
		if gold > 0:
			state["stats"]["gold_earned"] += gold
	if reward.has("heal"):
		heal_nexus(int(reward["heal"]))
	if reward.has("max_nexus"):
		state["max_nexus"] += int(reward["max_nexus"])
		state["nexus"] += int(reward["max_nexus"])
	for card_id in reward.get("cards", []):
		_add_card(card_id)
	for power_id in reward.get("powers", []):
		_add_power(power_id)
	var choose = reward.get("choose", "")
	if choose != "":
		var target = reward.get("target", "")
		_versions = int(reward.get("versions", UPGRADE_VERSIONS))
		var count = int(reward.get("count", 3))
		if curse_run("reward_options") != 0 and count >= 2:
			count = max(2, count + curse_run("reward_options"))   # curse Narrow Roads
		var options = _roll_choices(choose, count, reward.get("pool", ""), [], reward.get("min_rarity", ""), target)
		if not options.is_empty():
			state["status"] = "reward"
			state["offer"] = {"kind": choose, "options": options, "count": count,
				"pool": reward.get("pool", ""), "copies": int(reward.get("copies", 2))}
			if reward.has("min_rarity"):
				state["offer"]["min_rarity"] = reward["min_rarity"]
			if target != "":
				state["offer"]["target"] = target
			if choose == "upgrade":
				state["offer"]["versions"] = _versions
			if choose == "champion":
				state["offer"]["items_per_card"] = int(reward.get("support_items", SUPPORT_ITEMS))
				state["offer"]["support_items"] = _roll_support_items(options, state["offer"]["items_per_card"])
			if typeof(reward.get("then")) == TYPE_DICTIONARY:
				state["offer"]["then"] = reward["then"].duplicate(true)
			_sync_rng()
			return
	if typeof(reward.get("then")) == TYPE_DICTIONARY:
		_grant(reward["then"])
		return
	_finish_node()

func _finish_node():
	# A trader's choice (a power or an item) comes back to the trader afterwards.
	state.erase("comeback_rarity")
	if typeof(state.get("stay")) == TYPE_DICTIONARY:
		var stay = state["stay"]
		state.erase("stay")
		state["status"] = stay["status"]
		state["offer"] = stay["offer"]
		_sync_rng()
		return
	var id = state["node"]
	if not state["completed"].has(id):
		state["completed"].append(id)
	state["position"] = id
	state["offer"] = {}
	state["combat"] = {}
	if node(id)["next"].is_empty() and state.get("mode", "") == "endless":
		_next_floor()
	elif node(id)["next"].is_empty() and state.has("world") and not World.is_last_chapter(state["world"]):
		_chapter_done()
	elif node(id)["next"].is_empty():
		state["status"] = "won"
		state["xp"] += int(adventure().get("xp", {}).get("completion", 0))
		_log("Adventure complete!")
	else:
		state["status"] = "map"
	_sync_rng()

# Endless: the last boss of a floor leads to a new, harder floor instead of ending the run.
func _next_floor():
	state["floor"] = int(state.get("floor", 1)) + 1
	var opts = state.get("mode_opts", {}).duplicate(true)
	var f = int(state["floor"])
	opts["difficulty"] = min(5, int(opts.get("difficulty", 1)) + (f - 1) / 2)
	opts["enemy_nexus"] = int(opts.get("enemy_nexus", 0)) + 2 * (f - 1)
	opts["name"] = "%s - Floor %d" % [state.get("mode_opts", {}).get("name", "Endless Road"), f]
	opts["id"] = state["adventure"]
	opts["opening"] = false   # the opening (power, battle, support) is only for the first floor
	state["generated"] = MapGenerator.new(db).generate(rng.next_int(0x7fffffff), opts)
	state["xp"] += int(adventure().get("xp", {}).get("completion", 0))
	state["position"] = ""
	state["completed"] = []
	state["node"] = ""
	state["status"] = "map"
	heal_nexus(int(adventure().get("healer_amount", 8)))
	_log("Floor %d begins." % f)

# ---------- world adventures (src/adventure/world.gd) ----------
# A chapter's last stop banks the chapter reward and waits on the "chapter" screen; next_chapter() opens the next map.
func _chapter_done():
	var w = state["world"]
	var reward = World.chapter_reward(w, int(w["chapter"]))
	World.bank(w, reward)
	w["last_reward"] = reward
	state["xp"] += int(adventure().get("xp", {}).get("completion", 0))
	state["status"] = "chapter"
	_log("Chapter %d complete!" % (int(w["chapter"]) + 1))

func next_chapter():
	if state["status"] != "chapter" or not state.has("world"):
		return false
	var w = state["world"]
	var adv = World.chapter_adventure(db, w, int(w["chapter"]) + 1)
	if adv == null:
		return false
	w["chapter"] = int(w["chapter"]) + 1
	w.erase("last_reward")
	state["generated"] = adv
	state["floor"] = int(w["chapter"]) + 1
	state["position"] = ""
	state["completed"] = []
	state["node"] = ""
	state["offer"] = {}
	state["combat"] = {}
	state["status"] = "map"
	heal_nexus(int(w.get("heal", World.DEFAULT_HEAL)))
	_log("Chapter %d begins: %s" % [int(w["chapter"]) + 1, adv["name"]])
	_sync_rng()
	w["checkpoint"] = World.snapshot(state)
	return true

func checkpoints_left():
	return int(state.get("world", {}).get("checkpoints", 0)) if state.has("world") else 0

func can_restore_checkpoint():
	return state["status"] == "defeated" and checkpoints_left() > 0 and typeof(state["world"].get("checkpoint")) == TYPE_DICTIONARY

# Goes back to the start of the chapter the run fell in (the deck, Nexus and gold it had then). The bank and the
# log stay; the map's rolls are reseeded so the chapter does not replay the same way.
func restore_checkpoint():
	if not can_restore_checkpoint():
		return false
	var w = state["world"]
	var log = state["log"]
	var snap = w["checkpoint"].duplicate(true)
	w["checkpoints"] = int(w["checkpoints"]) - 1
	w["restored"] = int(w.get("restored", 0)) + 1
	state = snap
	state["world"] = w
	state["log"] = log
	for id in state.get("deck", []):
		db.materialize(id)
	rng = Rng.new(abs(hash("%d:checkpoint:%d" % [int(state.get("seed", 0)), int(w["restored"])])) % 0x7fffffff + 1)
	_sync_rng()
	w["checkpoint"] = World.snapshot(state)
	_log("Back to the checkpoint: chapter %d (%d checkpoint%s left)" % [int(w["chapter"]) + 1, int(w["checkpoints"]), "" if int(w["checkpoints"]) == 1 else "s"])
	return true

# ---------- combat ----------
# Builds the Combat.setup() config for the current battle node.
func encounter_config():
	var n = current_node()
	# An event's optional fight (src/adventure/wayfarers.gd) brings its own enemy.
	var fight = state.get("fight", {})
	var foe = fight["enemy"] if typeof(fight) == TYPE_DICTIONARY and fight.has("enemy") else n["enemy"]
	var adv = adventure()
	# Adventure mutators (Nightmare and others): extra enemy powers, Nexus and card items; player curses.
	var mut = run_mutators()
	var enemy_powers = foe.get("powers", []).duplicate()
	for pw in adv.get("enemy_powers", []) + mut.get("enemy_powers", []):
		if not enemy_powers.has(pw):
			enemy_powers.append(pw)
	# The stop's enemy effect (authored or rolled) and the Nexus the enemy gains from the player's strength.
	var effect = node_effect(n)
	if effect != "" and not enemy_powers.has(effect):
		enemy_powers.append(effect)
	var nexus = int(foe.get("nexus", 20)) + int(mut.get("enemy_nexus", 0))
	var grown = enemy_nexus_bonus(nexus)
	var enemy = {"nexus": nexus + grown, "powers": enemy_powers,
		"personality": foe.get("personality", "midrange"), "items": foe.get("items", []) + mut.get("enemy_items", [])}
	if foe.has("cards"):
		enemy["cards"] = foe["cards"].duplicate()
	else:
		enemy["deck"] = foe["deck"]
	# Boss loot: the boss guards its legendary treasure at the bottom of its deck (steal it, or win it after).
	var loot = boss_loot_card(n) if typeof(fight) != TYPE_DICTIONARY or not fight.has("enemy") else ""
	if loot != "":
		enemy["bottom"] = [loot]
	# Encounter starting state: mana gems, spell mana, a fixed hand and a starting board.
	if foe.has("ai_level") or mut.has("ai_level"):
		enemy["ai_level"] = foe.get("ai_level", mut.get("ai_level", "normal"))
	for key in ["gems", "spell_mana", "hand", "board", "ai_weights"]:
		if foe.has(key):
			enemy[key] = foe[key].duplicate() if typeof(foe[key]) == TYPE_ARRAY else foe[key]
	# Enemy stats, effects and starting gems that grow with the powers you hold (off unless the adventure sets it).
	var growth = enemy_power_growth()
	if growth > 0.0:
		enemy["power_mult"] = enemy_power_mult(growth)
		var extra_gems = enemy_extra_gems(growth)
		if extra_gems > 0 and not foe.has("gems"):
			enemy["gems"] = 1 + extra_gems
	var player_powers = state["powers"] + state.get("relics", [])
	# Relic sets (src/content/relic_sets.gd): matching relics turn on their set bonuses.
	for pw in RelicSets.bonus_powers(db, state.get("relics", [])):
		if not player_powers.has(pw):
			player_powers.append(pw)
	for pw in mut.get("player_powers", []):
		if not player_powers.has(pw):
			player_powers.append(pw)
	# Power Fantasy: the level frozen into this battle when it started (main.start_run_battle), else the run's.
	var level = state.get("combat", {}).get("power_fantasy", state.get("power_fantasy", ""))
	# Enemy strength: frozen per battle the same way (main.start_run_battle); 1.0 = as printed.
	var strength = float(state.get("combat", {}).get("enemy_strength", state.get("enemy_strength", 1.0)))
	return {"enemy_strength": strength, "name": fight.get("name", n.get("name", "Battle")) if typeof(fight) == TYPE_DICTIONARY else n.get("name", "Battle"), "description": n.get("description", ""), "power_fantasy": level,
		"node_effect": effect, "enemy_nexus_bonus": grown, "enemy_power_growth": growth,
		"player": {"cards": state["deck"].duplicate(), "nexus": state["nexus"],
			"max_nexus": state["max_nexus"], "powers": player_powers,
			"persist": state.get("persist", {"counters": {}, "uses": {}}).duplicate(true)},
		"enemy": enemy}

# ---------- enemy effects on battle stops ----------
# Every battle stop gives its enemy one extra power, its "effect", shown on the map before you choose the stop.
# A stop can name one (enemy "effect": a power id, or "none" for no effect); otherwise one is rolled from the
# effect pool: the adventure's "node_effect_pool", else every power with a "node_effect" block whose "nodes" list
# has the stop's type. The roll comes from the run seed, the floor and the stop id, so it never changes during a
# run and needs nothing saved. An adventure with "node_effects": false rolls none (named effects still apply).
const NO_EFFECT = "none"

func node_effect_pool(node_type):
	var ids = adventure().get("node_effect_pool", [])
	var out = []
	if not ids.is_empty():
		out = ids.filter(func(id): return db.powers.has(id))
	else:
		for id in db.powers:
			var ne = db.powers[id].get("node_effect")
			if typeof(ne) == TYPE_DICTIONARY and ne.get("nodes", COMBAT_TYPES).has(node_type):
				out.append(id)
	out.sort()
	return out

func node_effect(n) -> String:
	if n == null or not COMBAT_TYPES.has(n.get("type", "")):
		return ""
	var named = str(n.get("enemy", {}).get("effect", ""))
	if named == NO_EFFECT:
		return ""
	if named != "":
		return named if db.ability_source(named) != null else ""
	if not adventure().get("node_effects", true):
		return ""
	var pool = node_effect_pool(n["type"])
	if pool.is_empty():
		return ""
	var roll = Rng.new(hash("%d|%d|%s|%s" % [int(state.get("seed", 0)), int(state.get("floor", 1)), str(state.get("adventure", "")), n["id"]]) & 0x7fffffff | 1)
	roll.next_int(7)
	var total = 0
	for id in pool:
		total += _effect_weight(id)
	var pick = roll.next_int(max(1, total))
	for id in pool:
		pick -= _effect_weight(id)
		if pick < 0:
			return id
	return pool[0]

func _effect_weight(id):
	return max(0, int(db.powers[id].get("node_effect", {}).get("weight", 1)))

# A boss stop with more stops after it is a mid-boss (the last boss ends the adventure).
func is_midboss(n):
	return n != null and n.get("type", "") == "boss" and not n.get("next", []).is_empty()

# ---------- enemy Nexus grows with the player's strength ----------
# The stronger your run (powers held, support champions, card items), the more Nexus health enemies get, so
# battles stay real fights while your deck feels powerful. Percent of the enemy's Nexus, per thing you hold,
# capped at "max". An adventure can change any of these with "enemy_scaling" ({"max": 0} turns it off).
const ENEMY_SCALING = {"per_power": 4, "per_support": 6, "per_item": 2, "max": 60}
# enemy_scaling "stats_from_powers" (off unless an adventure sets it; Nightmares do): with x = clamp((powers held -
# start) / per, 0, max), enemy unit and champion stats are multiplied by 1 + stats * x, enemy effect numbers by
# 1 + effects * x, and the enemy starts with round(gems * min(x, 1)) extra mana gems unless the foe sets its own.
# It multiplies the Power Fantasy enemy numbers (Combat setup side "power_mult"), so Story stays easier than Normal.
# Tuned by the star powers thread (2026-12-04): start 3.5 keeps max-star Nightmare runs around 14 of 20 wins.
const STATS_FROM_POWERS = {"start": 3.5, "per": 4.0, "max": 1.1, "stats": 0.9, "effects": 0.45, "gems": 2}

func enemy_scaling():
	var out = ENEMY_SCALING.duplicate()
	var own = adventure().get("enemy_scaling", {})
	if typeof(own) == TYPE_DICTIONARY:
		for k in own:
			if out.has(k):
				out[k] = own[k]
		var sfp = own.get("stats_from_powers", null)
		if typeof(sfp) == TYPE_DICTIONARY:
			var full = STATS_FROM_POWERS.duplicate()
			for k in sfp:
				if full.has(k):
					full[k] = float(sfp[k])
			out["stats_from_powers"] = full
	return out

# x in the stats_from_powers rule (0 when the adventure does not use it).
func enemy_power_growth() -> float:
	var sfp = enemy_scaling().get("stats_from_powers", null)
	if sfp == null or float(sfp["per"]) <= 0.0:
		return 0.0
	var held = float(state.get("powers", []).size())
	return clamp((held - float(sfp["start"])) / float(sfp["per"]), 0.0, max(0.0, float(sfp["max"])))

func enemy_power_mult(growth) -> Dictionary:
	var sfp = enemy_scaling().get("stats_from_powers", STATS_FROM_POWERS)
	var stats = 1.0 + float(sfp["stats"]) * growth
	return {"unit_stats": stats, "champion_stats": stats, "effects": 1.0 + float(sfp["effects"]) * growth}

func enemy_extra_gems(growth) -> int:
	var sfp = enemy_scaling().get("stats_from_powers", STATS_FROM_POWERS)
	return int(round(float(sfp["gems"]) * min(growth, 1.0)))

func run_items():
	var n = 0
	for id in state.get("deck", []):
		n += str(id).count("@")
	return n

func enemy_scaling_percent():
	var sc = enemy_scaling()
	var pct = float(sc["per_power"]) * state.get("powers", []).size() + float(sc["per_support"]) * state.get("supports", []).size() \
		+ float(sc["per_item"]) * run_items()
	return clamp(pct, 0.0, max(0.0, float(sc["max"])))

func enemy_nexus_bonus(nexus):
	return int(round(float(nexus) * enemy_scaling_percent() / 100.0))

func record_combat(history):
	if state["status"] == "combat":
		state["combat"]["history"] = history.duplicate(true)

# winner: 0 = player, 1 = enemy, 2 = draw (counts as a loss).
# `persist` is the player's adventure-wide counters and uses after the battle (Combat.players[0]["persist"]).
# flawless_gold: paid on a win when your Nexus took no damage in the battle (economy "flawless", main.flawless_gold).
func finish_combat(winner, nexus_left, persist = null, flawless_gold = 0):
	if state["status"] != "combat":
		return false
	if persist != null:
		state["persist"] = persist.duplicate(true)
	if not state.has("persist"):
		state["persist"] = {"counters": {}, "uses": {}}
	# Gold won in battle (op gain_gold) is paid only for a win.
	var gold_won = int(state["persist"]["counters"].get("gold_won", 0))
	state["persist"]["counters"].erase("gold_won")
	if winner != 0:
		state["combat"] = {}
		# A revive token restarts this battle (new shuffle, same Nexus as before it) instead of ending the run;
		# in a world adventure a checkpoint can take the run back to the start of the chapter.
		if int(state.get("revives", 0)) > 0 or can_restore_checkpoint_after_loss():
			state["status"] = "defeated"
			_log("Defeated at %s (a revive can retry it)" % current_node().get("name", "a battle"))
			return true
		state["status"] = "lost"
		_log("Defeated at " + current_node().get("name", "a battle"))
		return true
	state["stats"]["damage_taken"] += max(0, state["nexus"] - nexus_left)
	# Flawless: won without the Nexus ending lower than it started (secret conditions and scores count these).
	if nexus_left >= int(state["nexus"]):
		state["stats"]["flawless"] = int(state["stats"].get("flawless", 0)) + 1
	var won_node = current_node()
	if won_node != null and typeof(state.get("fight")) != TYPE_DICTIONARY:
		match won_node.get("type", ""):
			"elite":
				state["stats"]["elites_won"] = int(state["stats"].get("elites_won", 0)) + 1
			"boss":
				state["stats"]["bosses_won"] = int(state["stats"].get("bosses_won", 0)) + 1
				if won_node.has("secret"):
					state["secret_bosses"] = state.get("secret_bosses", []) + [won_node["id"]]
	state["nexus"] = clamp(nexus_left, 1, state["max_nexus"])
	state["stats"]["wins"] += 1
	# Curses pay extra gold for every battle won (economy "curses" gold_per_win_per_heat; main sets it).
	if int(state.get("curse_gold", 0)) > 0:
		state["gold"] += int(state["curse_gold"])
		state["stats"]["gold_earned"] += int(state["curse_gold"])
	var counters = state["persist"]["counters"]
	counters["encounters_won"] = int(counters.get("encounters_won", 0)) + 1
	state["xp"] += int(adventure().get("xp", {}).get("per_win", 0))
	if gold_won > 0:
		state["gold"] += gold_won
		state["stats"]["gold_earned"] += gold_won
		_log("Bounties paid: %d gold" % gold_won)
	if int(flawless_gold) > 0:
		state["gold"] += int(flawless_gold)
		state["stats"]["gold_earned"] += int(flawless_gold)
		_log("Flawless victory: %d gold" % int(flawless_gold))
	state["combat"] = {}
	_log("Victory: " + current_node().get("name", "battle"))
	for pw in state["powers"]:
		if db.powers.has(pw):
			_power_bonus(db.powers[pw].get("after_win", {}))
	# Outfit (Gilda): the best ladder item each card wore stays on one copy of it for the rest of the adventure.
	var kept = state["persist"].get("outfit", {})
	for base_id in kept:
		if db.items.has(kept[base_id]) and ItemRarity.keep_in_deck(db, state["deck"], base_id, kept[base_id]) != -1:
			_log("Kept: %s on %s" % [db.items[kept[base_id]]["name"], db.cards.get(base_id, {}).get("name", base_id)])
	state["persist"]["outfit"] = {}
	var reward = current_node().get("reward", {})
	var event_fight = typeof(state.get("fight")) == TYPE_DICTIONARY
	if event_fight:
		reward = state["fight"].get("reward", {})
		state.erase("fight")
	# Boss loot stolen during the battle (steal_card) is kept: it joins the deck and the Treasury.
	for id in state["persist"].get("loot_stolen", []):
		if db.cards.has(id):
			_add_card(id)
			_claim_loot(id)
			_log("Stolen loot kept: " + db.cards[id]["name"])
	state["persist"].erase("loot_stolen")
	if not event_fight and current_node().get("type", "") == "boss" and boss_loot_on():
		reward = _with_loot_choice(reward)
	_grant(reward)
	return true

# ---------- boss loot ----------
# Legendary cards marked "loot": true are never in card pools: a boss fights with one shuffled into its deck (the
# node's enemy "loot", else one picked from the run seed, favouring the adventure's region). Win the battle and a
# "loot" choice follows the boss's own reward: its treasure plus other legendary loot, one copy into your deck.
# Steal it during the fight (steal_card, from "loot" too) and you keep it as well. Every claimed loot card is
# recorded in state["loot_claimed"]; Progression.apply_run adds it to the profile's Treasury, and Treasury cards
# can turn up in later runs' card offers (adventure "treasury_chance", percent, default 20).
const LOOT_OFFER = 3
const TREASURY_CHANCE = 20

# Off when the adventure sets "boss_loot": false (or the run state does, e.g. balance sims comparing without it).
func boss_loot_on() -> bool:
	return state.get("boss_loot", true) and adventure().get("boss_loot", true) and not loot_pool().is_empty()

# Every loot card (sorted ids).
func loot_pool() -> Array:
	var out = db.content_card_ids().filter(func(id): return db.cards[id].get("loot", false))
	out.sort()
	return out

# The boss stop's treasure ("" for other stops and when loot is off).
func boss_loot_card(n) -> String:
	if n == null or n.get("type", "") != "boss" or not boss_loot_on():
		return ""
	var named = str(n.get("enemy", {}).get("loot", ""))
	if named != "":
		return named if db.cards.has(named) and db.cards[named].get("loot", false) else ""
	var pool = loot_pool()
	var region = CardLibrary.clean_region(str(adventure().get("region", "")))
	var home = pool.filter(func(id): return CardLibrary.clean_region(str(db.cards[id].get("region", ""))) == region)
	if not home.is_empty():
		pool = home
	var roll = abs(hash("%d|%d|%s|%s|loot" % [int(state.get("seed", 0)), int(state.get("floor", 1)), str(state.get("adventure", "")), str(n.get("id", ""))]))
	return pool[roll % pool.size()]

# Adds the loot choice at the end of a reward's chain.
func _with_loot_choice(reward) -> Dictionary:
	var out = reward.duplicate(true)
	var tail = out
	while typeof(tail.get("then")) == TYPE_DICTIONARY:
		tail = tail["then"]
	var loot = {"choose": "loot", "count": LOOT_OFFER, "copies": 1}
	if tail.get("choose", "") == "":
		for k in loot:
			tail[k] = loot[k]
	else:
		tail["then"] = loot
	return out

# Loot options: the boss's own treasure first (unless it is already yours), then other loot at random.
func _roll_loot(count, exclude) -> Array:
	var own = boss_loot_card(current_node())
	var out = []
	if own != "" and not exclude.has(own) and not state["deck"].has(own):
		out.append(own)
	var rest = loot_pool().filter(func(id): return id != own and not exclude.has(id) and not state["deck"].has(id))
	rng.shuffle(rest)
	for id in rest:
		if out.size() >= count:
			break
		out.append(id)
	return out

func _claim_loot(id):
	var claimed = state.get("loot_claimed", [])
	if not claimed.has(id):
		claimed.append(id)
	state["loot_claimed"] = claimed

# Treasury cards (state "treasury", copied from the profile at run start) sometimes take the last slot of a card offer.
func _treasury_pick(exclude) -> String:
	var known = state.get("treasury", []).filter(func(id): return db.cards.has(id) and not exclude.has(id) and not state["deck"].has(id))
	if known.is_empty() or rng.next_int(100) >= int(adventure().get("treasury_chance", TREASURY_CHANCE)):
		return ""
	known.sort()
	return known[rng.next_int(known.size())]

func can_restore_checkpoint_after_loss():
	return checkpoints_left() > 0 and typeof(state.get("world", {}).get("checkpoint")) == TYPE_DICTIONARY

# ---------- revive tokens ----------
func use_revive():
	if state["status"] != "defeated" or int(state.get("revives", 0)) <= 0:
		return false
	state["revives"] = int(state["revives"]) - 1
	state["stats"]["revives_used"] = int(state["stats"].get("revives_used", 0)) + 1
	# Reward profile "revive_full_health" (main copies it into the run): the retry starts at full Nexus health.
	if state.get("revive_full", false):
		state["nexus"] = state["max_nexus"]
	state["status"] = "combat"
	state["combat"] = {"seed": rng.next_int(0x7fffffff), "history": []}
	_log("Revived: retrying " + current_node().get("name", "the battle"))
	_sync_rng()
	return true

func give_up():
	if state["status"] != "defeated":
		return false
	state["status"] = "lost"
	_log("Adventure ended at " + current_node().get("name", "a battle"))
	return true

# ---------- rerolls ----------
func why_cannot_reroll():
	if state["status"] != "reward":
		return "There is nothing to reroll."
	if int(state.get("rerolls", 0)) <= 0:
		return "No rerolls left."
	return ""

# Spends a reroll for new options. Options just shown are left out when there are enough others.
func reroll():
	if why_cannot_reroll() != "":
		return false
	var offer = state["offer"]
	var old = offer["options"]
	var target = offer.get("target", "")
	_versions = int(offer.get("versions", UPGRADE_VERSIONS))
	var fresh = _roll_choices(offer["kind"], int(offer.get("count", old.size())), offer.get("pool", ""), old, offer.get("min_rarity", ""), target)
	if fresh.size() < old.size():
		fresh = _roll_choices(offer["kind"], int(offer.get("count", old.size())), offer.get("pool", ""), [], offer.get("min_rarity", ""), target)
	if fresh.is_empty():
		return false
	offer["options"] = fresh
	if offer["kind"] == "champion":
		offer["support_items"] = _roll_support_items(fresh, int(offer.get("items_per_card", 0)))
	state["rerolls"] = int(state["rerolls"]) - 1
	state["stats"]["rerolls_used"] = int(state["stats"].get("rerolls_used", 0)) + 1
	_log("Rerolled the reward")
	_sync_rng()
	return true

# ---------- support champions ----------
# A support champion adds `copies` of its champion card and its support cards (champions.json "support_cards").
func support_cards(champ_id, copies = 2):
	var c = db.champions[champ_id]
	var out = []
	for i in range(copies):
		out.append(c["card"])
	for id in c.get("support_cards", []):
		if db.cards.has(id):
			out.append(id)
	return out

func _support_candidates(pool_name):
	var pools = adventure().get("pools", {})
	var ids = pools.get(pool_name if pool_name != "" else "champions", [])
	if ids.is_empty():
		ids = db.champions.keys()
		ids.sort()
	var in_deck = {}
	for id in state["deck"]:
		in_deck[db.base_of(id)] = true
	var out = []
	for id in ids:
		# A champion that costs more than a full mana bar (an alternate-win card) is never offered as support.
		if db.champions.has(id) and id != state.get("champion_id", "") and not in_deck.has(db.champions[id]["card"]) \
				and int(db.cards.get(db.champions[id]["card"], {}).get("cost", 0)) <= 10:
			out.append(id)
	return out

# `items`: [[card id, item id], ...] rolled with the offer (_roll_support_items); each goes on one added copy.
func _add_support(champ_id, copies, items = []):
	var todo = items.duplicate(true)
	for id in support_cards(champ_id, copies):
		for i in range(todo.size()):
			if todo[i][0] == id:
				var with = db.with_item(id, todo[i][1])
				if with != "":
					id = with
					state["stats"]["items_added"] = int(state["stats"].get("items_added", 0)) + 1
				todo.remove_at(i)
				break
		state["deck"].append(id)
	state["supports"] = state.get("supports", []) + [champ_id]
	_log("Support champion joined: " + db.champions[champ_id]["name"])

# Support champions arrive armed: `per_card` random items (from the item pool, by rarity weight) on each of their
# support cards (the units and spells that come with them, not the champion card). Rolled with the offer so the
# reward screen can show them: {champion id: [[card id, item id], ...]}.
const SUPPORT_ITEMS = 1
func _roll_support_items(champ_ids, per_card):
	var out = {}
	if per_card <= 0:
		return out
	var weights = adventure().get("power_weights", {"common": 6, "rare": 3, "epic": 1, "legendary": 1})
	var pool = _pool("item", "").filter(func(i): return db.items.has(i))
	for cid in champ_ids:
		var pairs = []
		for card in db.champions[cid].get("support_cards", []):
			if not db.cards.has(card):
				continue
			var fits = pool.filter(func(i): return db.why_no_item(card, i) == "")
			for k in range(per_card):
				if fits.is_empty():
					break
				var item = _weighted_item(fits, weights)
				fits.erase(item)
				pairs.append([card, item])
		out[cid] = pairs
	return out

func _weighted_item(ids, weights):
	var total = 0
	for id in ids:
		total += int(weights.get(_rarity("item", id), 1))
	var roll = rng.next_int(max(1, total))
	for id in ids:
		roll -= int(weights.get(_rarity("item", id), 1))
		if roll < 0:
			return id
	return ids[0]

# ---------- rewards ----------
func _pool(kind, pool_name):
	var pools = adventure().get("pools", {})
	var key = pool_name if pool_name != "" else {"card": "cards", "power": "powers", "relic": "relics", "item": "items", "upgrade": "upgrades"}[kind]
	if kind in ["item", "upgrade"] and not pools.has(key):
		# by default upgrade stops use the items marked "archetype": "upgrade", and item rewards everything else
		var all = db.items.keys().filter(func(id): return (db.items[id].get("archetype", "") == "upgrade") == (kind == "upgrade"))
		all.sort()
		return all
	if kind == "power" and pool_name == "" and adventure().get("universal_powers", true):
		# Powers marked "universal" join every adventure's power pool (packs' powers too).
		var out = pools.get(key, []).duplicate()
		var extra = []
		for id in db.powers:
			if db.powers[id].get("universal", false) and not out.has(id):
				extra.append(id)
		extra.sort()
		out.append_array(extra)
		return out
	return pools.get(key, [])

# ---------- power rules: champion powers, prerequisites, exclusions, weights, stacking ----------
# Power fields (all optional): champion / champions (only offered when one of them is your champion or a support),
# requires [{power} | {any_power: [...]} | {deck: tag, at_least} | {powers_at_least}], excludes [ids] (both ways),
# weight (times the rarity weight; 0 = never offered at random), synergy {deck: tag, at_least, times} (weight bonus),
# stack (how many copies you may hold, default 1), on_gain and after_win ({gold, heal, max_nexus, rerolls, revives}).
func power_copies(id):
	return state["powers"].count(id)

# Champions whose powers can be offered: yours, the double-mode second and the support champions.
func run_champions():
	var out = [state.get("champion_id", "")]
	if state.has("second_champion"):
		out.append(state["second_champion"])
	out.append_array(state.get("supports", []))
	return out

# Why a power can't be offered or added right now ("" = it can).
func why_no_power(id):
	var p = db.powers.get(id)
	if p == null:
		return "unknown power"
	if power_copies(id) >= max(1, int(p.get("stack", 1))):
		return "already held"
	var champs = p.get("champions", [])
	if p.has("champion"):
		champs = champs + [p["champion"]]
	if not champs.is_empty():
		var mine = run_champions()
		if not champs.any(func(c): return mine.has(c)):
			return "for another champion"
	for x in p.get("excludes", []):
		if state["powers"].has(x):
			return "excluded by " + db.powers.get(x, {}).get("name", x)
	for held in state["powers"]:
		if db.powers.get(held, {}).get("excludes", []).has(id):
			return "excluded by " + db.powers[held]["name"]
	for r in p.get("requires", []):
		if r.has("power") and not state["powers"].has(r["power"]):
			return "needs " + db.powers.get(r["power"], {}).get("name", r["power"])
		if r.has("any_power") and not r["any_power"].any(func(x): return state["powers"].has(x)):
			return "needs a related power"
		if r.has("deck") and deck_tag_count(r["deck"]) < int(r.get("at_least", 1)):
			return "needs %d %s cards in your deck" % [int(r.get("at_least", 1)), r["deck"]]
		if r.has("powers_at_least") and state["powers"].size() < int(r["powers_at_least"]):
			return "needs %d powers" % int(r["powers_at_least"])
	return ""

# Offer weight of a power, in hundredths: rarity weight x weight x synergy bonus.
func power_weight(id, weights):
	var p = db.ability_source(id)
	var w = float(weights.get(p.get("rarity", "common"), 1)) * float(p.get("weight", 1.0))
	var syn = p.get("synergy", {})
	if not syn.is_empty() and deck_tag_count(syn.get("deck", "")) >= int(syn.get("at_least", 1)):
		w *= float(syn.get("times", 2))
	if w <= 0.0:
		return 0
	return max(1, int(round(w * 100.0)))

# How many deck cards carry a tag: card type, keyword (or keyword stacks), subtype, or a word its abilities use
# (an op such as "frostbite", a keyword it grants, a card it makes).
func deck_tag_count(tag):
	if tag == "":
		return 0
	var n = 0
	var cache = {}
	for id in state["deck"]:
		if not cache.has(id):
			cache[id] = _card_has_tag(db.cards.get(id, db.cards.get(db.base_of(id), {})), tag)
		if cache[id]:
			n += 1
	return n

func _card_has_tag(c, tag):
	if c.is_empty():
		return false
	if c.get("type", "") == tag or c.get("keywords", []).has(tag) or c.get("stacks", {}).has(tag):
		return true
	for s in c.get("subtypes", []):
		if str(s).to_lower() == tag:
			return true
	var quoted = "\"" + tag + "\""
	return JSON.stringify(c.get("abilities", [])).contains(quoted) or JSON.stringify(c.get("effects", [])).contains(quoted)

# Pick-time and after-battle bonuses of powers ({gold, heal, max_nexus, rerolls, revives}).
func _power_bonus(b):
	var gold = int(b.get("gold", 0))
	if gold > 0:
		state["gold"] += gold
		state["stats"]["gold_earned"] += gold
	if b.has("max_nexus"):
		state["max_nexus"] += int(b["max_nexus"])
		state["nexus"] += int(b["max_nexus"])
	if b.has("heal"):
		heal_nexus(int(b["heal"]))
	if b.has("rerolls"):
		state["rerolls"] = int(state.get("rerolls", 0)) + int(b["rerolls"])
	if b.has("revives"):
		state["revives"] = int(state.get("revives", 0)) + int(b["revives"])

# ---------- upgrade stops ----------
# Up to `count` different cards from the deck, each with `versions` different upgrade items that fit it
# ({"item": the first version, "items": every version, "index", "card"}). The player picks a card and one of its
# versions (choose_upgrade); choose_reward(i) takes the first version. An upgrade reward or shop can set "versions"
# (1 to 3; default UPGRADE_VERSIONS). A card with fewer fitting upgrades offers what it has.
const UPGRADE_VERSIONS = 2

func _roll_upgrade_offers(count, pool_name, versions = UPGRADE_VERSIONS):
	var ups = _pool("upgrade", pool_name).filter(func(id): return db.items.has(id))
	var cards = []
	var seen = {}
	for i in range(state["deck"].size()):
		var id = state["deck"][i]
		if seen.has(db.base_of(id)):
			continue
		var fits = ups.filter(func(u): return db.why_no_item(id, u) == "" and not (int(db.items[u].get("cost", 0)) < 0 and int(db.cards[db.base_of(id)]["cost"]) <= 0))
		if fits.is_empty():
			continue
		seen[db.base_of(id)] = true
		cards.append({"index": i, "fits": fits})
	rng.shuffle(cards)
	var out = []
	for c in cards.slice(0, count):
		var fits = c["fits"].duplicate()
		var picks = []
		for k in range(clamp(int(versions), 1, 3)):
			if fits.is_empty():
				break
			var item = fits[rng.next_int(fits.size())]
			fits.erase(item)
			picks.append(item)
		out.append({"item": picks[0], "items": picks, "index": c["index"], "card": state["deck"][c["index"]]})
	return out

# The versions an upgrade offer holds (old saves have only "item").
static func upgrade_versions(offer) -> Array:
	return offer.get("items", [offer.get("item", "")])

# Picks the card of upgrade option `index` with its version `version` (0 = first).
func choose_upgrade(index, version):
	if state["status"] != "reward" or state["offer"].get("kind", "") != "upgrade":
		return false
	var opts = state["offer"]["options"]
	if index < 0 or index >= opts.size():
		return false
	var versions = upgrade_versions(opts[index])
	if version < 0 or version >= versions.size():
		return false
	opts[index]["item"] = versions[version]
	return choose_reward(index)

# ---------- card removal stops ----------
# Removes cards from the deck for free (the node's "removals", default 1). The champion cannot be removed and
# the deck keeps at least MIN_DECK cards.
func why_cannot_purge(deck_index):
	if state["status"] != "removal":
		return "You are not at a removal stop."
	if int(state["offer"].get("left", 0)) <= 0:
		return "No removals left here."
	if deck_index < 0 or deck_index >= state["deck"].size():
		return "No such card."
	if db.base_of(state["deck"][deck_index]) == state["champion"]:
		return "Your champion cannot be removed."
	if state["deck"].size() <= MIN_DECK:
		return "Your deck must keep at least %d cards." % MIN_DECK
	return ""

func purge_card(deck_index):
	if why_cannot_purge(deck_index) != "":
		return false
	_log("Removed card: " + db.cards[state["deck"][deck_index]]["name"])
	state["deck"].remove_at(deck_index)
	state["stats"]["cards_removed"] += 1
	state["offer"]["left"] = int(state["offer"]["left"]) - 1
	state["offer"]["removed"] = int(state["offer"].get("removed", 0)) + 1
	if int(state["offer"]["left"]) <= 0:
		_finish_node()
	return true

func _rarity(kind, id):
	if kind == "item":
		return db.items[id].get("rarity", "common")
	return db.ability_source(id).get("rarity", "common")

# Item offers are pairs: an item and the deck card it would go on ({"item", "index", "card"}).
# Each offer picks a different card where it can, and only items that fit some card in the deck.
# target "champion" offers only items for the run's champion cards (yours and your supports').
func _roll_item_offers(count, pool_name, target = ""):
	var weights = adventure().get("power_weights", {"common": 6, "rare": 3, "epic": 1, "legendary": 1})
	var candidates = []
	for id in _pool("item", pool_name):
		if db.items.has(id) and db.items[id].get("archetype", "") != Wayfarers.BURDEN and not item_targets(id, target).is_empty():
			candidates.append(id)
	var out = []
	var used_cards = []
	while out.size() < count and not candidates.is_empty():
		var total = 0
		for id in candidates:
			total += int(weights.get(_rarity("item", id), 1))
		var roll = rng.next_int(max(1, total))
		var pick = candidates[0]
		for id in candidates:
			roll -= int(weights.get(_rarity("item", id), 1))
			if roll < 0:
				pick = id
				break
		candidates.erase(pick)
		var targets = item_targets(pick, target)
		var fresh = targets.filter(func(i): return not used_cards.has(db.base_of(state["deck"][i])))
		var pool = fresh if not fresh.is_empty() else targets
		var index = pool[rng.next_int(pool.size())]
		used_cards.append(db.base_of(state["deck"][index]))
		out.append({"item": pick, "index": index, "card": state["deck"][index]})
	return out

# Deck positions that can take this item (one per distinct card, first copy).
func item_targets(item_id, target = ""):
	var out = []
	var seen = {}
	for i in range(state["deck"].size()):
		var id = state["deck"][i]
		if seen.has(id):
			continue
		seen[id] = true
		if target == "champion" and not db.cards.get(db.base_of(id), {}).get("champion", false):
			continue
		if db.why_no_item(id, item_id) == "":
			out.append(i)
	return out

# Puts an item on the card at deck_index. `expected` guards against the deck having changed since the offer.
func _apply_item(deck_index, item_id, expected = ""):
	if expected != "" and (deck_index >= state["deck"].size() or state["deck"][deck_index] != expected):
		deck_index = state["deck"].find(expected)
	if deck_index < 0 or deck_index >= state["deck"].size():
		return false
	var old = state["deck"][deck_index]
	var id = db.with_item(old, item_id)
	if id == "":
		return false
	state["deck"][deck_index] = id
	# Reward profile "item_scope": "all_copies" puts the item on every copy of that card (main sets it per run).
	if state.get("item_scope", "card") == "all_copies":
		for i in range(state["deck"].size()):
			if state["deck"][i] == old:
				state["deck"][i] = id
	state["stats"]["items_added"] = int(state["stats"].get("items_added", 0)) + 1
	_log("Item: %s on %s" % [db.items[item_id]["name"], db.cards[id]["name"]])
	return true

var _versions = UPGRADE_VERSIONS   # upgrade versions for the roll in progress (reward/offer "versions")

func _roll_choices(kind, count, pool_name, exclude = [], min_rarity = "", target = ""):
	if kind == "upgrade":
		var seen_cards = exclude.map(func(o): return o["card"])
		var ups = _roll_upgrade_offers(count + exclude.size(), pool_name, _versions)
		var fresh = ups.filter(func(o): return not seen_cards.has(o["card"]))
		return fresh.slice(0, count)
	if kind == "loot":
		return _roll_loot(count, exclude)
	if kind == "item":
		var offers = _roll_item_offers(count + exclude.size(), pool_name, target)
		var seen = exclude.map(func(o): return o["item"])
		var kept = offers.filter(func(o): return not seen.has(o["item"]))
		return kept.slice(0, count)
	var candidates = []
	var source = _support_candidates(pool_name) if kind == "champion" else _pool(kind, pool_name)
	for id in source:
		if exclude.has(id):
			continue
		if kind == "power" and (not db.powers.has(id) or why_no_power(id) != ""):
			continue
		if kind == "relic" and state["relics_found"].has(id):
			continue
		if min_rarity != "" and kind in ["power", "relic"] and RARITY_RANK.get(db.ability_source(id).get("rarity", "common"), 0) < RARITY_RANK.get(min_rarity, 0):
			continue
		if kind == "power" and state.has("comeback_rarity") and db.powers[id].get("rarity", "common") != state["comeback_rarity"]:
			continue
		candidates.append(id)
	var out = []
	if kind in ["power", "relic"]:
		# Rarity weights let rarer powers and relics appear less often.
		var weights = adventure().get("power_weights", {"common": 6, "rare": 3, "epic": 1, "legendary": 1})
		if kind == "power":
			candidates = candidates.filter(func(id): return power_weight(id, weights) > 0)
		while out.size() < count and not candidates.is_empty():
			var total = 0
			for id in candidates:
				total += _offer_weight(kind, id, weights)
			var roll = rng.next_int(max(1, total))
			for id in candidates:
				roll -= _offer_weight(kind, id, weights)
				if roll < 0:
					out.append(id)
					candidates.erase(id)
					break
	else:
		rng.shuffle(candidates)
		out = candidates.slice(0, count)
		if kind == "card":
			out = _favour_regions(candidates, count)
			# A Treasury card (boss loot claimed in an earlier run) may take the last slot.
			var t = _treasury_pick(exclude + out) if not state.get("treasury", []).is_empty() else ""
			if t != "" and not out.is_empty():
				out[out.size() - 1] = t
	return out

# ---------- regions ----------
# The regions of the run's champions (the main champion and its supports), as the card library names them.
func run_regions():
	var out = []
	var ids = [state.get("champion_id", "")]
	ids.append_array(state.get("supports", []))
	for cid in ids:
		if db.champions.has(cid):
			var r = CardLibrary.clean_region(db.champions[cid].get("region", ""))
			if r != "" and not out.has(r):
				out.append(r)
	return out

func region_of(card_id):
	if _library == null:
		_library = CardLibrary.new(db)
	return _library.region_of(card_id)

# Card offers favour the run's regions: up to `regional_offers` cards of each offer (adventure setting, default 2)
# come from the champions' regions, the rest from anywhere in the pool. `shuffled` is already in random order.
func _favour_regions(shuffled, count):
	var wanted = int(adventure().get("regional_offers", 2))
	var regions = run_regions()
	if wanted <= 0 or regions.is_empty():
		return shuffled.slice(0, count)
	var out = []
	for id in shuffled:
		if out.size() >= min(wanted, count):
			break
		if regions.has(region_of(id)):
			out.append(id)
	for id in shuffled:
		if out.size() >= count:
			break
		if not out.has(id):
			out.append(id)
	return out

# Relics keep plain rarity weights; powers add their own weight and synergy (scaled the same way).
func _offer_weight(kind, id, weights):
	if kind == "power":
		return power_weight(id, weights)
	return int(weights.get(db.ability_source(id).get("rarity", "common"), 1)) * 100

# index -1 skips the reward.
func choose_reward(index):
	if state["status"] != "reward":
		return false
	var offer = state["offer"]
	if index >= offer["options"].size():
		return false
	if index >= 0:
		var id = offer["options"][index]
		if offer["kind"] == "card":
			_add_card(id)
			if db.cards[id].get("loot", false):
				_claim_loot(id)
		elif offer["kind"] == "loot":
			_add_card(id)
			_claim_loot(id)
		elif offer["kind"] == "champion":
			_add_support(id, int(offer.get("copies", 2)), offer.get("support_items", {}).get(id, []))
		elif offer["kind"] in ["item", "upgrade"]:
			_apply_item(int(id["index"]), id["item"], id["card"])
		elif offer["kind"] == "relic":
			state["relics_found"].append(id)
			_log("Found relic: " + db.relics[id]["name"])
		else:
			_add_power(id)
	# A chained reward ("then") opens the next choice of the same stop.
	if typeof(offer.get("then")) == TYPE_DICTIONARY:
		_grant(offer["then"])
		return true
	_finish_node()
	return true

func _add_card(card_id):
	state["deck"].append(card_id)
	state["stats"]["cards_added"] += 1
	_log("Added card: " + db.cards[card_id]["name"])

func _add_power(power_id):
	var p = db.powers.get(power_id, {})
	if power_copies(power_id) >= max(1, int(p.get("stack", 1))):
		return
	state["powers"].append(power_id)
	state["stats"]["powers_gained"] += 1
	var copies = power_copies(power_id)
	_log("Gained power: " + p.get("name", power_id) + ("" if copies < 2 else " (x%d)" % copies))
	_power_bonus(p.get("on_gain", {}))

# ---------- shop ----------
func _make_shop(cfg, mult = 1.0):
	var items = []
	var prices = adventure().get("prices", {}).duplicate()
	if mult != 1.0:
		for k in prices:
			prices[k] = max(1, int(round(float(prices[k]) * mult)))
	for id in _roll_choices("card", int(cfg.get("cards", 3)), cfg.get("card_pool", "")):
		items.append({"kind": "card", "id": id, "price": _card_price(id, prices), "sold": false})
	for id in _roll_choices("power", int(cfg.get("powers", 1)), cfg.get("power_pool", "")):
		var rarity = db.powers[id].get("rarity", "common")
		items.append({"kind": "power", "id": id, "price": int(prices.get("power_" + rarity, 40)), "sold": false})
	for offer in _roll_item_offers(int(cfg.get("items", 1)), cfg.get("item_pool", "")):
		var r = _rarity("item", offer["item"])
		items.append({"kind": "item", "id": offer["item"], "index": offer["index"], "card": offer["card"],
			"price": int(prices.get("item_" + r, ITEM_PRICES.get(r, 40))), "sold": false})
	# Upgrade wares (shop "upgrades", default 1): a card from your deck with two upgraded versions to choose from.
	for offer in _roll_upgrade_offers(int(cfg.get("upgrades", 1)), cfg.get("upgrade_pool", ""), int(cfg.get("versions", UPGRADE_VERSIONS))):
		var r = _rarity("item", offer["item"])
		items.append({"kind": "upgrade", "id": offer["item"], "items": offer["items"], "index": offer["index"], "card": offer["card"],
			"price": int(prices.get("upgrade_" + r, int(prices.get("item_" + r, ITEM_PRICES.get(r, 40))) - 5)), "sold": false})
	return {"items": items, "removal_price": int(prices.get("removal", 25)), "removed": false}

func _card_price(card_id, prices):
	return int(prices.get("card_base", 10)) + int(prices.get("card_per_mana", 3)) * int(db.cards[card_id]["cost"])

func why_cannot_buy(index):
	if state["status"] != "shop":
		return "You are not in a shop."
	var items = state["offer"]["items"]
	if index < 0 or index >= items.size():
		return "No such item."
	if items[index]["sold"]:
		return "Already bought."
	if items[index]["kind"] in ["item", "upgrade"] and not state["deck"].has(items[index]["card"]):
		return "That card is no longer in your deck."
	if state["gold"] < items[index]["price"]:
		return "Not enough gold."
	return ""

# `version` picks which upgraded version an upgrade ware gives (0 = first).
func buy(index, version = 0):
	if why_cannot_buy(index) != "":
		return false
	var item = state["offer"]["items"][index]
	if item["kind"] == "upgrade" and (version < 0 or version >= upgrade_versions(item).size()):
		return false
	state["gold"] -= item["price"]
	item["sold"] = true
	if item["kind"] == "card":
		_add_card(item["id"])
	elif item["kind"] == "item":
		_apply_item(int(item["index"]), item["id"], item["card"])
	elif item["kind"] == "upgrade":
		item["id"] = upgrade_versions(item)[version]
		_apply_item(int(item["index"]), item["id"], item["card"])
	else:
		_add_power(item["id"])
	return true

# Removes one card from the deck for gold, once per shop. The champion cannot be removed.
func why_cannot_remove(deck_index):
	if state["status"] != "shop":
		return "You are not in a shop."
	if state["offer"]["removed"]:
		return "You already removed a card here."
	if deck_index < 0 or deck_index >= state["deck"].size():
		return "No such card."
	if db.base_of(state["deck"][deck_index]) == state["champion"]:
		return "Your champion cannot be removed."
	if state["gold"] < state["offer"]["removal_price"]:
		return "Not enough gold."
	return ""

func remove_card(deck_index):
	if why_cannot_remove(deck_index) != "":
		return false
	state["gold"] -= state["offer"]["removal_price"]
	state["offer"]["removed"] = true
	_log("Removed card: " + db.cards[state["deck"][deck_index]]["name"])
	state["deck"].remove_at(deck_index)
	state["stats"]["cards_removed"] += 1
	return true

func leave():
	if state["status"] not in ["shop", "healer", "removal", "trader"]:
		return false
	_finish_node()
	return true

# ---------- healer ----------
func heal_amount():
	var n = current_node()
	if n == null:
		return 0
	var amount = int(n.get("heal", adventure().get("healer_amount", 8))) + int(state.get("heal_bonus", 0)) + wayfarers().heal_bonus(n)
	# Curse "heal_percent" (Cold Hearths): healers heal less.
	return max(0, int(round(amount * max(0.0, 1.0 + curse_run("heal_percent") / 100.0))))

func heal_nexus(amount):
	var before = state["nexus"]
	state["nexus"] = min(state["max_nexus"], state["nexus"] + max(0, amount))
	return state["nexus"] - before

func use_healer():
	if state["status"] != "healer":
		return false
	_log("Healed %d" % heal_nexus(heal_amount()))
	_finish_node()
	return true

# ---------- events ----------
func event_options():
	if state["status"] != "event":
		return []
	return current_node()["event"]["options"]

func why_cannot_pick(index):
	var options = event_options()
	if index < 0 or index >= options.size():
		return "No such option."
	return wayfarers().why_not_option(options[index])

func pick_event(index):
	if state["status"] != "event" or why_cannot_pick(index) != "":
		return false
	return wayfarers().pick(event_options()[index])
