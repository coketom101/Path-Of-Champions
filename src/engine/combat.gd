extends RefCounted
# Deterministic combat engine with no UI dependencies.
# State changes only through apply(action). Units and landmarks are plain Dictionaries.
const Rng = preload("res://src/engine/rng.gd")
const Effects = preload("res://src/engine/effects.gd")
const PowerFantasy = preload("res://src/engine/power_fantasy.gd")
const ItemRarity = preload("res://src/engine/item_rarity.gd")
const MAX_BOARD = 6
const MAX_HAND = 10
const MAX_GEMS = 10
const MAX_SPELL_MANA = 3
const SPELL_MANA_TYPES = ["spell", "equipment"]
const DEEP_THRESHOLD = 15
const MAX_FORMS = 6
const MAX_TARGET_COMBOS = 36  # legal_actions lists at most this many multi-target plays per card

var db
var rng
var players = []
var round_num = 0
var priority = 0
var phase = "mulligan"  # mulligan, main, block, combat_response, over
var winner = -1         # 0, 1, or 2 for a draw
var attacks = []        # [{attacker: uid, blocker: uid or -1, was_blocked: bool}]
var attacking_player = -1
var stack = []          # [{player, card, target}]
var passes = 0
var next_uid = 1
var events = []         # pending triggered abilities
var history = []        # applied actions, for replay
var log_lines = []
var first_attacker = 0  # who has the attack token in round 1 (0 you, 1 the enemy); it alternates after
var fx = []              # what happened, for the UI's animations: {t: play|cast|strike, ...}; not game state
var error = ""
var max_effect_steps = 500
var _resolving = false
var sandbox = false      # allows "sandbox" actions (testing tools); set from the battle config
# Pending choices (Foresee, Conjure): [{player, kind, options, then: [{effects, ctx}], resume, open}].
# While one is pending only its player may act, with a "choose" action.
var choices = []
const CONJURE_OPTIONS = 3
const GLOOM_NEXUS = 10
const EVOLVE_KEYWORDS = 6
const LEGACY_CAP = 10    # Legacy remembers at most this much extra Power and Health per card
const VOLLEY_CARD = "base:volley_blade"
const REFLECTION_CARD = "base:reflection"   # Reflect: the copy a unit casts onto the enemy's board
const DIN_WAKE = 20      # Din: the sleeping Wyrm wakes when the Din reaches this
const WYRM_BITE = 6      # ...and deals this much to the Nexus of the player whose card woke it
const GAMBIT_CALLS = ["base:call_attack", "base:call_spell", "base:call_unit", "base:call_quiet"]
var din = -1   # the shared Din meter (Wenna); -1 while the Wyrm has not stirred this battle
var season = -1   # the Wheel of seasons (Almer): -1 until started, then 0 Spring, 1 Summer, 2 Autumn, 3 Winter
const SEASONS = ["Spring", "Summer", "Autumn", "Winter"]
var _round_starting = false   # true while Round Start runs (a Volley then does not start a free attack)

func _init(card_db, seed_value = 1):
	db = card_db
	rng = Rng.new(seed_value)

# A copy of the whole battle for AI look-ahead. Changes to the copy never touch this battle.
# The copy has no history or log; its random numbers continue from the same state.
const CLONE_FIELDS = ["players", "round_num", "priority", "phase", "winner", "attacks", "attacking_player", "stack", "passes",
	"next_uid", "events", "choices", "sandbox", "max_effect_steps", "error", "first_attacker", "din", "season"]

func clone():
	var c = get_script().new(db, 1)
	c.rng.state = rng.state
	for key in CLONE_FIELDS:
		var v = get(key)
		c.set(key, v.duplicate(true) if typeof(v) == TYPE_ARRAY or typeof(v) == TYPE_DICTIONARY else v)
	return c

# config: {player: {deck, nexus, powers}, enemy: {...}}
# config "power_fantasy": a Power Fantasy level id (see power_fantasy.gd); a side's "power" block overrides its numbers.
func setup(config):
	players = []
	for side in ["player", "enemy"]:
		var s = config[side]
		var deck = s["cards"].duplicate() if s.has("cards") else db.deck_list(s["deck"])
		deck = _with_items(db.materialize_all(deck), s.get("items", []))
		if not s.get("no_shuffle", false):
			rng.shuffle(deck)
		# "bottom": cards placed under the shuffled deck (a boss guards its loot there; steal_card "loot" finds it).
		deck.append_array(db.materialize_all(s.get("bottom", [])))
		var mult = s.get("power_mult", {})
		if side == "enemy":   # config "enemy_strength": 0.85 = enemy stats and effects at 85% (power_fantasy.gd)
			mult = PowerFantasy.with_strength(mult, float(config.get("enemy_strength", 1.0)))
		var pf = PowerFantasy.side(db, config.get("power_fantasy", ""), side, s.get("power", {}), mult)
		players.append({"nexus": PowerFantasy.scale(int(s.get("nexus", 20)), pf["nexus"]),
			"max_nexus": PowerFantasy.scale(int(s.get("max_nexus", s.get("nexus", 20))), pf["nexus"]), "pf": pf,
			"deck": deck, "hand": [], "board": [], "landmarks": [], "gems": 0, "mana": 0, "spell_mana": 0,
			"attack_token": false, "scout_used": false, "powers": s.get("powers", []).duplicate(),
			"counters": {}, "uses": {}, "equip_locked": {}, "mulligan_done": false, "decked": false, "dead": [], "paths": [],
			"persist": _persist(s.get("persist", {}))})
	sandbox = config.get("sandbox", false)
	if players[0]["pf"]["level"] != "":
		_log("Power Fantasy: " + players[0]["pf"]["name"])
	# config "first": 0 (you, the default), 1 (the enemy) or "random" (decided by the seed)
	var first = config.get("first", 0)
	first_attacker = rng.next_int(2) if str(first) == "random" else clamp(int(first), 0, 1)
	# Optional starting state (encounters and sandbox): gems at round 1, spell mana, fixed hand, starting board.
	for p in range(2):
		var s = config["player" if p == 0 else "enemy"]
		var pl = players[p]
		if s.has("gems"):
			pl["gems"] = clamp(int(s["gems"]) - 1, 0, MAX_GEMS - 1)
		pl["spell_mana"] = clamp(int(s.get("spell_mana", 0)), 0, MAX_SPELL_MANA)
		for id in s.get("hand", []):
			if db.materialize(id) and pl["hand"].size() < MAX_HAND:
				pl["hand"].append(id)
		for id in s.get("board", []):
			if db.materialize(id):
				var c = card(id)
				if c["type"] == "unit":
					summon(p, id)
				elif c["type"] == "landmark":
					place_landmark(p, id)
		for i in range(max(0, 4 - pl["hand"].size())):
			draw_card(p, true)
	events = []   # a starting board does not trigger Summon abilities

# Encounter card items: [{card, item}] puts the item on every copy of that card in the deck.
func _with_items(deck, list):
	for entry in list:
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		for i in range(deck.size()):
			if db.base_of(deck[i]) == entry.get("card", ""):
				var id = db.with_item(deck[i], entry.get("item", ""))
				if id != "":
					deck[i] = id
	return deck

# Adventure-wide counters and once-per-adventure uses travel in and out of a battle here.
func _persist(src):
	var out = src.duplicate(true)
	for key in ["counters", "uses", "legacy", "outfit"]:
		if typeof(out.get(key)) != TYPE_DICTIONARY:
			out[key] = {}
	return out

# ---------- queries ----------
func card(card_id):
	return db.cards[card_id]

func find_unit(uid) -> Variant:
	if typeof(uid) != TYPE_INT:
		return null
	for pl in players:
		for u in pl["board"]:
			if u["uid"] == uid:
				return u
	return null

func find_landmark(uid) -> Variant:
	if typeof(uid) != TYPE_INT:
		return null
	for pl in players:
		for l in pl["landmarks"]:
			if l["uid"] == uid:
				return l
	return null

func board_ids(p):
	var out = []
	for u in players[p]["board"]:
		out.append(u["uid"])
	return out

func equipped_ids(p):
	var out = []
	for u in players[p]["board"]:
		if u["equip"] != "":
			out.append(u["uid"])
	return out

func landmark_ids(p):
	var out = []
	for l in players[p]["landmarks"]:
		out.append(l["uid"])
	return out

func countdown_ids(p):
	var out = []
	for l in players[p]["landmarks"]:
		if l["countdown"] > 0:
			out.append(l["uid"])
	return out

# Units and landmarks share the board slots.
func has_room(p):
	return players[p]["board"].size() + players[p]["landmarks"].size() < MAX_BOARD

func has_kw(u, kw):
	return u["keywords"].has(kw) or u["keywords_temp"].has(kw) or u["keywords_equip"].has(kw) or int(u.get("stacks", {}).get(kw, 0)) > 0

func keywords_of(u):
	var out = []
	for list_name in ["keywords", "keywords_temp", "keywords_equip"]:
		for kw in u[list_name]:
			if not out.has(kw):
				out.append(kw)
	for kw in u.get("stacks", {}):
		if not out.has(kw) and int(u["stacks"][kw]) > 0:
			out.append(kw)
	return out

# ---------- stacking keywords ----------
# A stacking keyword (keywords.json "stacking": true) has a count on the unit: Sunder 3, Bloom 2...
# Stacks live in u["stacks"]; a temporary or equipment grant of the keyword adds one more while it lasts.
func is_stacking(kw):
	return db.keywords.has(kw) and db.keywords[kw].get("stacking", false)

func stacks_of(u, kw):
	if u == null:
		return 0
	var n = int(u.get("stacks", {}).get(kw, 0))
	if u["keywords_temp"].has(kw):
		n += 1
	if u["keywords_equip"].has(kw):
		n += 1
	return n

# Every stacking keyword on a unit with its count (for Last Breath effects that read a unit that has died).
func stack_counts(u):
	var out = {}
	for kw in keywords_of(u):
		if is_stacking(kw):
			out[kw] = stacks_of(u, kw)
	return out

func add_stacks(u, kw, n):
	if u == null or n == 0:
		return
	if not u.has("stacks"):
		u["stacks"] = {}
	var v = max(0, int(u["stacks"].get(kw, 0)) + n)
	if v == 0:
		u["stacks"].erase(kw)
	else:
		u["stacks"][kw] = v
	if n > 0:
		_count(u["owner"], "stacks_added", n)
		_broadcast(u["owner"], "ally_gains_stacks", {"event_unit": u["uid"]})

# Removes all stored stacks of a keyword and returns how many there were.
func take_stacks(u, kw):
	if u == null:
		return 0
	var n = int(u.get("stacks", {}).get(kw, 0))
	if u.has("stacks"):
		u["stacks"].erase(kw)
	return n

# Stats that stacking keywords give per stack (keywords.json "stat_per_stack": {"power": 1, "health": 0}),
# and keywords whose stats follow a count ("stat_from_count": {"count": "hand", "minus": 3, "power": 1, "health": 0}:
# +power|+health for each of the owner's counted things beyond `minus`).
func _stack_stat(u, stat):
	var total = 0
	for kw in keywords_of(u):
		var kd = db.keywords.get(kw)
		if kd != null and kd.has("stat_from_count"):
			var rule = kd["stat_from_count"]
			var n = max(0, int(Effects.count(self, rule.get("count", "hand"), u["owner"])) - int(rule.get("minus", 0)))
			total += n * int(rule.get(stat, 0))
	for kw in u.get("stacks", {}):
		var k = db.keywords.get(kw)
		if k != null and k.has("stat_per_stack"):
			total += int(k["stat_per_stack"].get(stat, 0)) * stacks_of(u, kw)
	return total

# Sets a unit's keywords from a card: plain keywords go in the list, stacking ones become stacks
# (one each, or the card's "stacks" count).
func _card_keywords(u, c, keep_stacks = false):
	u["keywords"] = []
	if not keep_stacks:
		u["stacks"] = {}
	var counts = c.get("stacks", {})
	for kw in c.get("keywords", []):
		if is_stacking(kw):
			u["stacks"][kw] = max(int(u["stacks"].get(kw, 0)), int(counts.get(kw, 1)))
		elif not u["keywords"].has(kw):
			u["keywords"].append(kw)
	for kw in counts:
		if is_stacking(kw):
			u["stacks"][kw] = max(int(u["stacks"].get(kw, 0)), int(counts[kw]))

# Hone (ItemRarity): an item on one of your units just went up to rarity r (1 rare .. 3 legendary).
func honed(u, r):
	_count(u["owner"], "hones", 1)
	_broadcast(u["owner"], "ally_honed", {"event_unit": u["uid"], "rarity": r})

# A Talisman (ItemRarity.use_talisman) landed on a unit with rarity r (0 common .. 3 legendary).
func talisman_landed(p, u, r):
	_count(p, "talismans", 1)
	_broadcast(p, "talisman_rolled", {"event_unit": u["uid"], "rarity": r})

# Rivalry: marks the strongest enemy (ties: the one played first) as this unit's Rival.
func mark_rival(u):
	if u == null or not has_kw(u, "rivalry"):
		return
	u["rival"] = -1
	var best = -1
	for e in players[1 - u["owner"]]["board"]:
		if best == -1 or power_of(e) > power_of(find_unit(best)):
			best = e["uid"]
	u["rival"] = best
	if best != -1:
		_log("%s marks %s as its Rival" % [card(u["card"])["name"], card(find_unit(best)["card"])["name"]])

func rival_of(u) -> Variant:
	if u == null or not has_kw(u, "rivalry"):
		return null
	var r = find_unit(u.get("rival", -1))
	return r if r != null and r["owner"] != u["owner"] else null

func is_champion(u):
	return card(u["card"]).get("champion", false)

func equip_bonus(u, stat):
	if u["equip"] == "":
		return 0
	return card(u["equip"]).get(stat, 0) + (u.get("forge", 0) if stat == "power" else 0)

func power_of(u):
	if u["frozen"]:
		return 0
	return max(0, u["power"] + u["power_temp"] + equip_bonus(u, "power") + _deep_bonus(u) + _gloom_bonus(u) + _stack_stat(u, "power"))

# Formidable units strike with their Health instead of their Power.
func strike_power(u):
	if has_kw(u, "formidable"):
		return 0 if u["frozen"] else max(0, health_of(u))
	return power_of(u)

# Gloom: +2|+0 while its owner's Nexus has 10 or less health.
func _gloom_bonus(u):
	return 2 if has_kw(u, "gloom") and players[u["owner"]]["nexus"] <= GLOOM_NEXUS else 0

# Challenger and Vulnerable cannot pull a Titanic unit.
func can_be_pulled(u):
	return not has_kw(u, "titanic")

func health_of(u):
	return u["health"] + u["health_temp"] + equip_bonus(u, "health") + _deep_bonus(u) + _stack_stat(u, "health") - u["damage"]

# Deep: +3|+3 while its owner's deck has 15 or fewer cards.
func _deep_bonus(u):
	return 3 if has_kw(u, "deep") and players[u["owner"]]["deck"].size() <= DEEP_THRESHOLD else 0

# How close a champion card is to levelling up: {value, needed, counter, into}, or null if it never levels.
# A card with level_paths also gets "paths": the progress of each path open to this side (see level_paths),
# and the top-level numbers are those of the path closest to finishing.
func level_progress(p, card_id, kills = 0) -> Variant:
	var c = card(card_id)
	if c.has("level_paths"):
		var list = []
		var best = null
		for path in c["level_paths"]:
			if not path_open(p, path):
				continue
			var one = _rule_progress(p, path, kills)
			one["path"] = str(path["id"])
			one["name"] = str(path.get("name", ""))
			list.append(one)
			if best == null or float(one["value"]) / one["needed"] > float(best["value"]) / best["needed"]:
				best = one
		if best == null:
			return null
		var out = best.duplicate()
		out["paths"] = list
		return out
	var rule = c.get("level_up", {})
	if rule.is_empty():
		return null
	return _rule_progress(p, rule, kills)

func _rule_progress(p, rule, kills):
	var value = kills if rule["counter"] == "self_kills" else players[p]["counters"].get(rule["counter"], 0)
	var needed = max(1, PowerFantasy.scale(int(rule["at_least"]), pf(p)["level_up_needed"]))
	return {"value": value, "needed": needed, "counter": rule["counter"], "into": rule["into"]}

# Branching level-ups: a card's level_paths lists several forms it can become, each with its own
# counter. A path can be closed by "requires_power" (a star power or relic power the side must have,
# so constellations can unlock paths) or by "conditions" (effect-engine conditions checked on the unit).
func path_open(p, path, u = null):
	var need = str(path.get("requires_power", ""))
	if need != "" and not players[p]["powers"].has(need):
		return false
	var conds = path.get("conditions", [])
	if conds.is_empty():
		return true
	var uid = -1 if u == null else u["uid"]
	return Effects.conditions_met(self, conds, {"player": p, "source": uid, "event_unit": uid})

# The paths a unit has completed right now (in content order).
func ready_paths(u):
	var out = []
	var p = u["owner"]
	for path in card(u["card"]).get("level_paths", []):
		if path_open(p, path, u):
			var pr = _rule_progress(p, path, u["kills"])
			if pr["value"] >= pr["needed"]:
				out.append(path)
	return out

func can_afford(p, c):
	var pool = players[p]["mana"]
	if c["type"] in SPELL_MANA_TYPES:
		pool += players[p]["spell_mana"]
	return pool >= c["cost"]

func target_spec(c):
	if c["type"] == "equipment":
		return "ally_unit"
	return c.get("target", "")

func needs_target(c):
	return not target_specs(c).is_empty()

# Multi-target cards list one target kind per pick in "targets" (2 or 3, chosen in order, all different);
# their effects name them "chosen" (first), "chosen2", "chosen3" or "all_chosen".
func target_specs(c):
	var many = c.get("targets", [])
	if typeof(many) == TYPE_ARRAY and not many.is_empty():
		return many
	var one = target_spec(c)
	return [] if one == "" else [one]

func target_options(p, c, slot = 0):
	var specs = target_specs(c)
	if slot < 0 or slot >= specs.size():
		return []
	return _options_for(p, specs[slot])

# Whether every pick of a multi-target card can get its own different target.
func _targets_fillable(p, c):
	var specs = target_specs(c)
	var used = {}
	for i in range(specs.size()):
		var found = false
		for t in target_options(p, c, i):
			if not used.has(t):
				used[t] = true
				found = true
				break
		if not found:
			return false
	return true

func _options_for(p, spec):
	match spec:
		"any_unit":
			return board_ids(p) + board_ids(1 - p)
		"ally_unit":
			return board_ids(p)
		"enemy_unit":
			return board_ids(1 - p)
		"any_landmark":
			return landmark_ids(p) + landmark_ids(1 - p)
		"ally_landmark":
			return landmark_ids(p)
		"enemy_landmark":
			return landmark_ids(1 - p)
		"ally_countdown":
			return countdown_ids(p)
	return []

# Empty string means the card can be played now; otherwise a reason for the player.
# replace: with a full board, the uid of your own unit or landmark to obliterate to make room (as in "play" actions).
func why_not_playable(p, hand_index, replace = -1):
	if phase == "over":
		return "The game is over."
	if not choices.is_empty():
		return "A choice must be made first."
	if phase == "mulligan":
		return "Finish the mulligan first."
	if p != priority:
		return "It is not your turn to act."
	if hand_index < 0 or hand_index >= players[p]["hand"].size():
		return "No such card."
	var id = players[p]["hand"][hand_index]
	var c = card(id)
	if not can_afford(p, c):
		return "Not enough mana: %s costs %d." % [c["name"], c["cost"]]
	var quiet = phase == "main" and stack.is_empty()
	if c["type"] != "spell" and not quiet:
		return "Only spells can be played during combat or while a spell is waiting."
	if c["type"] == "spell" and c["speed"] in ["slow", "focus"] and not quiet:
		return "Slow and Focus spells can't be played now."
	if c["type"] in ["unit", "landmark"] and not has_room(p) and not replace_options(p).has(replace):
		return "Your board is full: choose an ally to replace."
	if c["type"] == "equipment" and _hand_count(p, db.strip_mods(id)) <= players[p]["equip_locked"].get(db.strip_mods(id), 0):
		return "That equipment was already played this round."
	if needs_target(c) and (target_options(p, c).is_empty() or not _targets_fillable(p, c)):
		return "There is no valid target for %s." % c["name"]
	return ""

# Every way to fill a multi-target card's picks with different targets, in order.
func _target_combos(p, c):
	var combos = [[]]
	for slot in range(target_specs(c).size()):
		var next = []
		for done in combos:
			for t in target_options(p, c, slot):
				if not done.has(t):
					next.append(done + [t])
		combos = next
	return combos

func _hand_count(p, clean_id):
	return players[p]["hand"].filter(func(x): return db.strip_mods(x) == clean_id).size()

func can_play(p, hand_index, replace = -1):
	return why_not_playable(p, hand_index, replace) == ""

# A full board: what you can obliterate to make room for a new unit or landmark (your units, then landmarks).
func replace_options(p):
	if has_room(p):
		return []
	return board_ids(p) + players[p]["landmarks"].map(func(l): return l["uid"])

# True when the card at hand_index could be played only by replacing something on a full board.
func needs_replace(p, hand_index):
	if has_room(p) or hand_index < 0 or hand_index >= players[p]["hand"].size():
		return false
	var opts = replace_options(p)
	return not can_play(p, hand_index) and not opts.is_empty() and can_play(p, hand_index, opts[0])

func can_attack(p):
	if not choices.is_empty() or phase != "main" or p != priority or not stack.is_empty() or not players[p]["attack_token"]:
		return false
	for u in players[p]["board"]:
		if can_be_attacker(u):
			return true
	return false

func can_be_attacker(u):
	return not u["stunned"] and not has_kw(u, "immobile")

func can_block(blocker, attacker):
	if blocker["stunned"] or has_kw(blocker, "immobile") or has_kw(blocker, "cant_block"):
		return false
	if has_kw(attacker, "elusive") and not (has_kw(blocker, "elusive") or has_kw(blocker, "spirit")):
		return false
	if has_kw(attacker, "fearsome") and power_of(blocker) < 3:
		return false
	if has_kw(attacker, "brash") and health_of(blocker) < 3:
		return false
	return true

# Single-card and single-block actions. Attack groups are built by the caller.
func legal_actions(p):
	var out = []
	if phase == "over":
		return out
	if phase == "mulligan":
		if not players[p]["mulligan_done"]:
			out.append({"type": "mulligan", "player": p, "indices": []})
		return out
	if not choices.is_empty():
		if choices[0]["player"] == p:
			for i in range(choices[0]["options"].size()):
				out.append({"type": "choose", "player": p, "index": i})
		return out
	if p != priority:
		return out
	for i in range(players[p]["hand"].size()):
		if not can_play(p, i):
			continue
		var c = card(players[p]["hand"][i])
		if target_specs(c).size() > 1:
			for pick in _target_combos(p, c).slice(0, MAX_TARGET_COMBOS):
				out.append({"type": "play", "player": p, "index": i, "target": pick[0], "targets": pick})
		elif needs_target(c):
			for t in target_options(p, c):
				out.append({"type": "play", "player": p, "index": i, "target": t})
		else:
			out.append({"type": "play", "player": p, "index": i})
	if phase == "block" and stack.is_empty() and p != attacking_player:
		out.append({"type": "block", "player": p, "blocks": {}})
	else:
		out.append({"type": "pass", "player": p})
	return out

# ---------- actions ----------
func apply(action):
	if phase == "over":
		return false
	var p = action.get("player", -1)
	if p != 0 and p != 1:
		return false
	var ok = false
	if not choices.is_empty() and action.get("type", "") != "choose":
		return false
	match action.get("type", ""):
		"mulligan":
			ok = _mulligan(p, action.get("indices", []))
		"play":
			ok = _play(p, action.get("index", -1), action.get("target", -1), action.get("targets", []), action.get("replace", -1))
		"attack":
			ok = _attack(p, action.get("attackers", []))
		"block":
			ok = _block(p, action.get("blocks", {}))
		"pass":
			ok = _pass(p)
		"sandbox":
			ok = _sandbox(p, action)
		"choose":
			ok = _choose(p, int(action.get("index", -1)))
	if ok:
		history.append(action.duplicate(true))
		_settle()
	return ok

func _mulligan(p, indices):
	var pl = players[p]
	if phase != "mulligan" or pl["mulligan_done"]:
		return false
	var chosen = []
	for i in indices:
		if i < 0 or i >= pl["hand"].size() or chosen.has(i):
			return false
		chosen.append(i)
	chosen.sort()
	chosen.reverse()
	var back = []
	for i in chosen:
		back.append(pl["hand"][i])
		pl["hand"].remove_at(i)
	for i in range(back.size()):
		draw_card(p, true)
	pl["deck"].append_array(back)
	if not back.is_empty():
		rng.shuffle(pl["deck"])
	pl["mulligan_done"] = true
	if players[0]["mulligan_done"] and players[1]["mulligan_done"]:
		phase = "main"
		for side in range(2):
			_fire_powers(side, "game_start", {})
		_resolve_events()
		_start_round()
	return true

func _pay(p, c):
	var pl = players[p]
	var cost = c["cost"]
	if c["type"] in SPELL_MANA_TYPES:
		var from_bank = min(cost, pl["spell_mana"])
		pl["spell_mana"] -= from_bank
		cost -= from_bank
	pl["mana"] -= cost

func _play(p, index, target, targets = [], replace = -1):
	if not can_play(p, index, replace):
		return false
	var id = players[p]["hand"][index]
	var c = card(id)
	var specs = target_specs(c)
	if specs.size() > 1:
		if typeof(targets) != TYPE_ARRAY or targets.size() != specs.size():
			return false
		for i in range(specs.size()):
			if not target_options(p, c, i).has(targets[i]) or targets.find(targets[i]) != i:
				return false
		target = targets[0]
	else:
		targets = []
	if replace != -1 and (target == replace or (typeof(targets) == TYPE_ARRAY and targets.has(replace))):
		return false
	if needs_target(c) and not target_options(p, c).has(target):
		return false
	# A full board: the chosen ally or landmark is obliterated first (no Last Breath), as the rules for a full board say.
	if c["type"] in ["unit", "landmark"] and not has_room(p):
		var gone = find_unit(replace)
		if gone != null:
			obliterate(gone)
		else:
			var l = find_landmark(replace)
			players[p]["landmarks"].erase(l)
			_log("%s is obliterated" % card(l["card"])["name"])
	_pay(p, c)
	players[p]["hand"].remove_at(index)
	_cadence(p, c)
	# Hand changes end here: a unit keeps its stat changes (see summon); other cards go back to plain.
	if c["type"] != "unit":
		id = db.strip_mods(id)
	passes = 0
	_log("P%d: played %s" % [p, c["name"]])
	fx.append({"t": "play", "p": p, "card": id, "type": c["type"]})
	if c["type"] == "unit":
		var u = summon(p, id)
		_queue_unit(u, "on_play", {})
		_note_play(p, id, u["uid"] if u != null else -1)
		_resolve_events()
		priority = 1 - p
	elif c["type"] == "landmark":
		var l = place_landmark(p, id)
		_queue_landmark(l, "on_play", {})
		_note_play(p, id)
		_resolve_events()
		priority = 1 - p
	elif c["type"] == "equipment":
		equip(find_unit(target), id)
		_note_play(p, id)
		_resolve_events()
		priority = 1 - p
	elif c["speed"] in ["burst", "focus"]:
		_champion_spell(p, c)
		_cast({"player": p, "card": id, "target": target, "targets": targets})
		_note_play(p, id)
		_resolve_events()
		_check_winner()
	else:
		_champion_spell(p, c)
		stack.append({"player": p, "card": id, "target": target, "targets": targets})
		_note_play(p, id)
		_resolve_events()
		priority = 1 - p
	return true

# Counts a played card for both sides and tells them (card_played for its owner, enemy_plays for the other side).
# event_unit is the unit it put on the board (-1 for other cards).
func _note_play(p, id, uid = -1):
	for key in ["cards_played", "cards_played_round"]:
		_count(p, key, 1)
		_count(1 - p, "enemy_" + key, 1)
	if db.cards.has(id) and card(id)["type"] == "unit":
		_count(p, "units_played", 1)
	if db.cards.has(id) and card(id).has("knot_parts"):
		_count(p, "knots_played", 1)
		_broadcast(p, "knot_played", {"event_card": id, "event_unit": uid})
	if din >= 0:
		_add_din(p, din_of(id))
	_recap_play(p, id)
	var info = {"event_card": id, "event_unit": uid}
	_broadcast(p, "card_played", info)
	_broadcast(1 - p, "enemy_plays", info.duplicate())

# Run recaps: how often each card (by its base id) was played this battle, in players[p]["plays"].
func _recap_play(p, id):
	var base = db.base_of(str(id))
	if not players[p].has("plays"):
		players[p]["plays"] = {}
	players[p]["plays"][base] = int(players[p]["plays"].get(base, 0)) + 1

func _cast(item):
	var c = card(item["card"])
	var t = item["target"]
	var many = item.get("targets", [])
	if many.size() > 1:
		# each pick is checked on its own: a lost or shielded target drops out, the spell fizzles only when none is left
		var specs = target_specs(c)
		var kept = []
		for i in range(many.size()):
			kept.append(_check_target(item, c, specs[min(i, specs.size() - 1)], many[i]))
		if kept.all(func(x): return x == -1):
			_log(c["name"] + " fizzles")
			return
		many = kept
		t = many[0]
	elif needs_target(c):
		t = _check_target(item, c, target_spec(c), t)
		if t == -1:
			return
	var ctx = {"player": item["player"], "source": -1, "target": t}
	if many.size() > 1:
		ctx["targets"] = many
	fx.append({"t": "cast", "p": item["player"], "card": item["card"], "target": t})
	Effects.run_list(self, c["effects"], ctx)
	_count(item["player"], "spells_cast", 1)
	_broadcast(item["player"], "spell_cast", {"event_card": item["card"], "event_unit": t if typeof(t) == TYPE_INT else -1, "event_target": t})
	_resolve_events()
	_check_winner()

# Champion spells (card field champion_spell_of) call their champion: when played, a copy of the champion
# in your deck moves to the top; if there is none in your deck, hand or board, one is shuffled into the deck.
func _champion_spell(p, c):
	var champ = str(c.get("champion_spell_of", ""))
	if champ == "" or not db.cards.has(champ):
		return
	var family = {champ: true}
	var todo = [champ]
	while not todo.is_empty() and family.size() <= MAX_FORMS * 3:
		for form in db.level_forms(card(todo.pop_back())):
			if form != "" and db.cards.has(form) and not family.has(form):
				family[form] = true
				todo.append(form)
	var pl = players[p]
	for i in range(pl["deck"].size()):
		if family.has(db.base_of(pl["deck"][i])):
			pl["deck"].push_front(pl["deck"].pop_at(i))
			_log("P%d: %s calls %s to the top of the deck" % [p, c["name"], card(champ)["name"]])
			fx.append({"t": "champion_call", "p": p, "card": champ, "how": "top"})
			return
	for id in pl["hand"]:
		if family.has(db.base_of(id)):
			return
	for u in pl["board"]:
		if family.has(db.base_of(u["card"])):
			return
	pl["deck"].insert(rng.next_int(pl["deck"].size() + 1), champ)
	_log("P%d: %s shuffles %s into the deck" % [p, c["name"], card(champ)["name"]])
	fx.append({"t": "champion_call", "p": p, "card": champ, "how": "shuffle"})

# One target of a spell as it resolves: the target, or -1 when it is gone or SpellShield stops the spell.
func _check_target(item, c, spec, t):
	if spec.ends_with("_unit"):
		var u = find_unit(t)
		if u == null:
			_log(c["name"] + " fizzles")
			return -1
		if board_ids(1 - item["player"]).has(t) and has_kw(u, "spellshield"):
			_remove_kw(u, "spellshield")
			_log("SpellShield blocks " + c["name"])
			return -1
		# Fated: the first time each round an ally targets it, it gets +1|+1.
		if board_ids(item["player"]).has(t) and has_kw(u, "fated") and u.get("fated_round", 0) != round_num:
			u["fated_round"] = round_num
			u["power"] += 1
			u["health"] += 1
	elif find_landmark(t) == null:
		_log(c["name"] + " fizzles")
		return -1
	return t

func _attack(p, list):
	if not can_attack(p) or list.is_empty() or list.size() > MAX_BOARD:
		return false
	var used = []
	var pulled = []
	var built = []
	for entry in list:
		var u = find_unit(entry.get("attacker", -1))
		if u == null or not board_ids(p).has(u["uid"]) or used.has(u["uid"]) or not can_be_attacker(u):
			return false
		used.append(u["uid"])
		var forced = entry.get("challenge", -1)
		if forced != -1:
			var d = find_unit(forced)
			if d == null or not board_ids(1 - p).has(forced) or pulled.has(forced):
				return false
			if not (has_kw(u, "challenger") or has_kw(d, "vulnerable")) or not can_be_pulled(d):
				return false
			pulled.append(forced)
		built.append({"attacker": u["uid"], "blocker": forced, "was_blocked": forced != -1, "forced": forced != -1})
	# Oathbound: when one of your champions attacks, your Oathbound allies join the attack.
	var champion_attacks = false
	for uid in used:
		if is_champion(find_unit(uid)):
			champion_attacks = true
	if champion_attacks:
		for u in players[p]["board"]:
			if has_kw(u, "oathbound") and not used.has(u["uid"]) and can_be_attacker(u) and built.size() < MAX_BOARD:
				used.append(u["uid"])
				built.append({"attacker": u["uid"], "blocker": -1, "was_blocked": false, "forced": false})
	var all_scout = true
	var names = []
	for uid in used:
		var attacker = find_unit(uid)
		names.append(card(attacker["card"])["name"])
		if not has_kw(attacker, "scout"):
			all_scout = false
	if all_scout and not players[p]["scout_used"]:
		players[p]["scout_used"] = true  # token is kept for one more attack
	else:
		players[p]["attack_token"] = false
	attacks = built
	attacking_player = p
	phase = "block"
	passes = 0
	priority = 1 - p
	_log("P%d: attacked with %s" % [p, ", ".join(PackedStringArray(names))])
	_count(p, "attacks", 1)
	_count(p, "attacks_round", 1)
	for i in range(used.size()):
		var uid = used[i]
		_queue_unit(find_unit(uid), "on_attack", {})
		_broadcast(p, "ally_attacks", {"event_unit": uid})
		# Support: an attacker helps the ally attacking to its right (the next one in the attack order).
		if i + 1 < used.size() and has_kw(find_unit(uid), "support"):
			_queue_unit(find_unit(uid), "on_support", {"event_unit": used[i + 1]})
	# Lurk: units with Lurk in hand grow each time you attack.
	var hand = players[p]["hand"]
	for i in range(hand.size()):
		if card(hand[i])["type"] == "unit" and card(hand[i]).get("keywords", []).has("lurk"):
			change_hand_card(p, i, 0, 1, 0)
	_resolve_events()
	return true

func _block(p, blocks):
	if phase != "block" or p != priority or p == attacking_player or not stack.is_empty():
		return false
	var used = []
	for a in attacks:
		if a["blocker"] != -1:
			used.append(a["blocker"])
	var plan = {}
	for key in blocks:
		var attacker_uid = int(key)
		var b = find_unit(blocks[key])
		var att = find_unit(attacker_uid)
		var slot = null
		for a in attacks:
			if a["attacker"] == attacker_uid:
				slot = a
		if slot == null or att == null or b == null or slot["was_blocked"]:
			return false
		if not board_ids(p).has(b["uid"]) or used.has(b["uid"]) or not can_block(b, att):
			return false
		used.append(b["uid"])
		plan[attacker_uid] = b["uid"]
	for a in attacks:
		if plan.has(a["attacker"]):
			a["blocker"] = plan[a["attacker"]]
			a["was_blocked"] = true
			var blocker = find_unit(a["blocker"])
			var blocked = find_unit(a["attacker"])
			_log("P%d: %s blocks %s" % [p, card(blocker["card"])["name"], card(blocked["card"])["name"]])
			_count(p, "blocks", 1)
			_queue_unit(blocker, "on_block", {"event_unit": blocked["uid"]})
			_broadcast(p, "ally_blocks", {"event_unit": blocker["uid"]})
	if plan.is_empty():
		_log("P%d: declared no new blocks" % p)
	phase = "combat_response"
	priority = attacking_player
	return true

func _pass(p):
	if p != priority or phase == "mulligan":
		return false
	# The defender must declare blocks (possibly none) instead of passing.
	if phase == "block" and stack.is_empty() and p != attacking_player:
		return false
	if not stack.is_empty():
		var first_caster = stack[0]["player"]
		while not stack.is_empty() and phase != "over":
			_cast(stack.pop_back())
		passes = 0
		if phase == "combat_response":
			_resolve_combat()
		elif phase == "main":
			priority = 1 - first_caster
		elif phase == "block":
			priority = 1 - attacking_player
		return true
	if phase == "combat_response":
		_resolve_combat()
		return true
	_log("P%d: passed" % p)
	passes += 1
	if passes >= 2:
		_end_round()
	else:
		priority = 1 - p
	return true

# ---------- combat ----------
func remove_from_combat(uid):
	var kept = []
	for a in attacks:
		if a["attacker"] == uid:
			continue
		if a["blocker"] == uid:
			a["blocker"] = -1
		kept.append(a)
	attacks = kept

func _resolve_combat():
	var defender = 1 - attacking_player
	for a in attacks.duplicate():
		if phase == "over":
			break
		var att = find_unit(a["attacker"])
		if att == null:
			continue
		var quick = has_kw(att, "quick_attack")
		var twice = has_kw(att, "double_attack")
		if quick or twice:
			_strike_attacker(a, defender)
			_check_deaths()
			att = find_unit(a["attacker"])
			var blk = find_unit(a["blocker"])
			if blk != null and att != null:
				_strike(blk, att)
			if twice and att != null and find_unit(a["attacker"]) != null:
				_strike_attacker(a, defender)
		else:
			var blk = find_unit(a["blocker"])
			var back = 0 if blk == null else strike_power(blk)
			_strike_attacker(a, defender)
			if blk != null:
				_strike(blk, att, back)
		_check_deaths()
		_resolve_events()
		_check_winner()
	attacks = []
	attacking_player = -1
	if phase != "over":
		phase = "main"
		passes = 0
		priority = defender

func _strike_attacker(a, defender):
	var att = find_unit(a["attacker"])
	if att == null:
		return
	if att.has("mask_of"):
		shatter_mask(att)   # a Mask never deals damage: it shatters the moment it strikes
		return
	var blk = find_unit(a["blocker"])
	if blk != null:
		var lethal = max(0, health_of(blk))
		var power = strike_power(att)
		var excess = 0
		if has_kw(att, "overwhelm"):
			var needed = lethal + (1 if has_kw(blk, "tough") else 0)
			if has_kw(blk, "barrier"):
				needed = power
			excess = max(0, power - needed)
		_strike(att, blk, power - excess)
		if excess > 0:
			_lifesteal(att, damage_nexus(defender, excess))
		if has_kw(att, "impact") and power > 0:
			damage_nexus(defender, 1)
	elif not a["was_blocked"] or has_kw(att, "overwhelm"):
		if strike_power(att) <= 0:
			return
		var dealt = damage_nexus(defender, strike_power(att))
		fx.append({"t": "strike", "src": att["uid"], "nexus": defender, "amount": dealt, "nx": players[defender]["nexus"],
			"card": att["card"], "blade": att.get("volley", false)})
		_lifesteal(att, dealt)
		if has_kw(att, "impact"):
			damage_nexus(defender, 1)
		_queue_unit(att, "on_nexus_strike", {})
		_count(att["owner"], "nexus_strikes", 1)
		_broadcast(att["owner"], "ally_strikes_nexus", {"event_unit": att["uid"]})
		_after_strike(att)

func _strike(source, target, amount = -1):
	if source.has("mask_of"):
		shatter_mask(source)
		return
	if amount < 0:
		amount = strike_power(source)
	if strike_power(source) <= 0:
		return
	# Rivalry: double damage when striking its Rival.
	if rival_of(source) == target:
		amount *= 2
	var dealt = damage_unit(target, amount, false)
	fx.append({"t": "strike", "src": source["uid"], "dst": target["uid"], "amount": dealt, "hp": health_of(target),
		"card": source["card"], "blade": source.get("volley", false)})
	_lifesteal(source, dealt)
	_queue_unit(source, "on_strike", {})
	_queue_unit(target, "on_struck", {"event_unit": source["uid"]})
	if health_of(target) <= 0:
		_count(source["owner"], "ally_kills", 1)
		source["kills"] += 1
		if has_kw(source, "fury"):
			source["power"] += 1
			source["health"] += 1
		_queue_unit(source, "on_kill", {"event_card": target["card"]})   # the card it killed (Seal copies it)
		_broadcast(source["owner"], "ally_kills", {"event_unit": source["uid"], "event_card": target["card"]})
	_after_strike(source)

func _after_strike(u):
	# Applied at the next death check, so simultaneous strikes still land.
	if has_kw(u, "ephemeral"):
		u["spent"] = true

func _lifesteal(u, dealt):
	if has_kw(u, "lifesteal") and dealt > 0:
		heal_nexus(u["owner"], dealt)

# ---------- state changes ----------
func summon(p, card_id) -> Variant:
	if not has_room(p):
		return null
	# Stat changes made in hand become the unit's own stats; the unit uses the plain card.
	var mods = db.mods_of(card_id)
	card_id = db.strip_mods(card_id)
	var c = card(card_id)
	var mult = stat_mult(p, card_id)
	var u = {"uid": next_uid, "owner": p, "spent": false, "card": card_id, "power": max(0, PowerFantasy.scale(c["power"] + mods["p"], mult)),
		"health": max(1, PowerFantasy.scale(c["health"] + mods["h"], mult)),
		"power_temp": 0, "health_temp": 0, "damage": 0, "keywords": [], "stacks": {},
		"keywords_temp": [], "keywords_equip": [], "equip": "", "equip_round": 0, "rival": -1,
		"frozen": false, "stunned": false, "doomed": false, "kills": 0, "silenced": false, "forge": 0}
	_card_keywords(u, c)
	next_uid += 1
	players[p]["board"].append(u)
	# Legacy: copies start with the stats this card kept from earlier battles of the adventure.
	if has_kw(u, "legacy"):
		var kept = players[p]["persist"].get("legacy", {}).get(db.base_of(card_id), {})
		u["power"] += int(kept.get("p", 0))
		u["health"] += int(kept.get("h", 0))
	mark_rival(u)
	if has_kw(u, "attune"):
		players[p]["spell_mana"] = min(MAX_SPELL_MANA, players[p]["spell_mana"] + 1)
	_queue_unit(u, "on_summon", {})
	_broadcast(p, "ally_summoned", {"event_unit": u["uid"]})
	return u

# Removes all keywords, abilities and buffs printed on the card; stat changes and equipment stay.
func silence(u):
	u["silenced"] = true
	u["keywords"] = []
	u["keywords_temp"] = []
	u["stacks"] = {}
	u["rival"] = -1
	_log("%s is silenced" % card(u["card"])["name"])

# Returns a unit to its owner's hand as a fresh card. Equipment goes back to hand too.
func recall(u):
	var p = u["owner"]
	players[p]["board"].erase(u)
	remove_from_combat(u["uid"])
	if u["equip"] != "":
		_return_equipment(p, u["equip"], u["equip_round"])
	add_to_hand(p, u["card"])
	_log("%s is recalled" % card(u["card"])["name"])
	release_captured(u)

# Removes a unit with no Last Breath or death triggers.
func obliterate(u):
	players[u["owner"]]["board"].erase(u)
	remove_from_combat(u["uid"])
	_log("%s is obliterated" % card(u["card"])["name"])
	release_captured(u)

# Becomes a different card: new base stats and keywords, buffs and damage kept.
func transform(u, into):
	# A champion changing form (a stance swap) keeps the items on its card.
	if card(into).get("champion", false):
		for item_id in db.items_on(u["card"]):
			var kept = db.with_item(into, item_id)
			if kept != "":
				into = kept
	var old = card(u["card"])
	var next_card = card(into)
	_restat(u, u["card"], into)
	_card_keywords(u, next_card)
	u["card"] = into
	u["silenced"] = false
	_log("%s transforms into %s" % [old["name"], next_card["name"]])

# A unit carries one equipment; a replaced one goes back to its owner's hand.
func equip(u, equip_id):
	if u == null:
		return
	var p = u["owner"]
	var old_id = u["equip"]
	var old_round = u["equip_round"]
	u["equip"] = equip_id
	u["equip_round"] = round_num
	u["keywords_equip"] = card(equip_id).get("keywords", []).duplicate()
	if old_id != "":
		u["forge"] = 0   # Forging belongs to the equipment that was on the unit
		_return_equipment(p, old_id, old_round)
		# Swapping equipment never kills the wearer.
		var max_health = u["health"] + u["health_temp"] + equip_bonus(u, "health")
		u["damage"] = min(u["damage"], max(0, max_health - 1))
	_log("P%d: equipped %s on %s" % [p, card(equip_id)["name"], card(u["card"])["name"]])
	_count(p, "allies_equipped", 1)
	_queue_unit(u, "on_equip", {})
	_broadcast(p, "ally_equipped", {"event_unit": u["uid"]})

func _return_equipment(p, equip_id, equipped_round):
	if players[p]["hand"].size() >= MAX_HAND:
		_log("P%d: hand full; %s is lost" % [p, card(equip_id)["name"]])
		return
	players[p]["hand"].append(equip_id)
	# Each equipment can be played at most once per round.
	if equipped_round == round_num:
		var locked = players[p]["equip_locked"]
		locked[equip_id] = locked.get(equip_id, 0) + 1

func place_landmark(p, card_id) -> Variant:
	if not has_room(p):
		return null
	var l = {"uid": next_uid, "owner": p, "card": card_id, "countdown": card(card_id).get("countdown", -1)}
	next_uid += 1
	players[p]["landmarks"].append(l)
	_queue_landmark(l, "on_summon", {})
	return l

func advance_countdown(l, amount):
	if l == null or amount <= 0 or l["countdown"] <= 0 or find_landmark(l["uid"]) == null:
		return
	l["countdown"] = max(0, l["countdown"] - amount)
	if l["countdown"] > 0:
		return
	var p = l["owner"]
	_log("P%d: %s finished its countdown" % [p, card(l["card"])["name"]])
	_count(p, "countdowns_completed", 1)
	_queue_landmark(l, "on_countdown", {})
	_broadcast(p, "ally_countdown_completes", {})
	destroy_landmark(l)

func destroy_landmark(l):
	if l == null or find_landmark(l["uid"]) == null:
		return
	_queue_landmark(l, "on_death", {})
	players[l["owner"]]["landmarks"].erase(l)
	_broadcast(l["owner"], "landmark_destroyed", {"event_card": l["card"]})

func add_to_hand(p, card_id):
	if players[p]["hand"].size() < MAX_HAND:
		players[p]["hand"].append(card_id)

# `quiet`: opening hands and mulligans do not count as draws for triggers.
# `wanted`: draw the first copy of that card in the deck instead of the top card (nothing if there is none).
func draw_card(p, quiet = false, wanted = ""):
	var pl = players[p]
	if pl["deck"].is_empty():
		if wanted == "":
			pl["decked"] = true
		return
	var at = 0
	if wanted != "":
		at = -1
		for i in range(pl["deck"].size()):
			if db.base_of(pl["deck"][i]) == wanted:
				at = i
				break
		if at == -1:
			return
	var id = pl["deck"].pop_at(at)
	# Talismans are used the moment they are drawn (free, with an ally on board) and replaced with another draw.
	# Opening hands and mulligans skip them: they go to the bottom of the deck.
	if card(id).get("talisman", false) and (quiet or not pl["board"].is_empty()):
		if quiet:
			pl["deck"].append(id)
			if pl["deck"].any(func(x): return not card(x).get("talisman", false)):
				draw_card(p, quiet, wanted)
			return
		_count(p, "talismans_drawn", 1)
		_log("P%d draws a Talisman" % p)
		Effects.run_list(self, card(id).get("effects", []), {"player": p, "source": -1, "event_card": id}, 1)
		draw_card(p, quiet, wanted)
		return
	# Hex cards (card field "hex") planted by the opponent go off when drawn: their effects run for the player who
	# planted them (the opponent of the drawer), then the drawer draws again. Opening hands put them at the bottom.
	if card(id).get("hex", false):
		if quiet:
			pl["deck"].append(id)
			if pl["deck"].any(func(x): return not card(x).get("hex", false)):
				draw_card(p, quiet, wanted)
			return
		_count(1 - p, "hexes_burst", 1)
		_log("P%d draws a Hex: %s" % [p, card(id)["name"]])
		Effects.run_list(self, card(id).get("effects", []), {"player": 1 - p, "source": -1, "event_card": id}, 1)
		_broadcast(1 - p, "hex_bursts", {"event_card": id})
		draw_card(p, quiet, wanted)
		return
	if pl["hand"].size() < MAX_HAND:
		pl["hand"].append(id)
		if not quiet:
			_count(p, "cards_drawn", 1)
			_broadcast(p, "card_drawn", {"event_card": id})
			_broadcast(1 - p, "enemy_draws", {})
	else:
		_log("P%d: hand full; a card is obliterated" % p)
		if not quiet:
			_broadcast(1 - p, "enemy_overdraws", {})

# Cards made by effects (Create, copies, Conjure). Augment allies grow each time.
func create_in_hand(p, card_id):
	if not db.materialize(card_id) or players[p]["hand"].size() >= MAX_HAND:
		return
	players[p]["hand"].append(card_id)
	_count(p, "cards_created", 1)
	for u in players[p]["board"]:
		if has_kw(u, "augment"):
			u["power"] += 1
	_broadcast(p, "card_created", {"event_card": card_id})

# Event hooks used by Effects for heals and Frostbite.
func healed(p, uid):
	_broadcast(p, "you_heal", {"event_unit": uid})

func frostbit_enemy(p, uid):
	_broadcast(p, "enemy_frostbitten", {"event_unit": uid})

# Changes a card in hand (cost, power, health); see CardDB.with_mods.
func change_hand_card(p, index, cost, power, health):
	var hand = players[p]["hand"]
	if index < 0 or index >= hand.size():
		return
	var id = db.with_mods(hand[index], cost, power, health)
	if id != "":
		hand[index] = id

# Changes the cost of cards still in the deck (only copies of `only`, or all when it is ""), for this battle.
func change_deck_cards(p, only, cost):
	var deck = players[p]["deck"]
	for i in range(deck.size()):
		if only == "" or db.base_of(deck[i]) == only:
			var id = db.with_mods(deck[i], cost, 0, 0)
			if id != "":
				deck[i] = id

func discard(p, amount, pick = "cheapest"):
	var hand = players[p]["hand"]
	for n in range(amount):
		if hand.is_empty():
			return
		var i = 0
		match pick:
			"random":
				i = rng.next_int(hand.size())
			"costliest", "cheapest":
				for k in range(hand.size()):
					var ck = card(hand[k])["cost"]
					var ci = card(hand[i])["cost"]
					if (pick == "costliest" and ck > ci) or (pick == "cheapest" and ck < ci):
						i = k
		var id = hand[i]
		hand.remove_at(i)
		_log("P%d: discarded %s" % [p, card(id)["name"]])
		_count(p, "cards_discarded", 1)
		_count(1 - p, "enemy_discards", 1)
		_broadcast(p, "card_discarded", {"event_card": db.strip_mods(id)})
		_broadcast(1 - p, "enemy_discards", {"event_card": db.strip_mods(id)})

# Toss: obliterates non-champion cards from the bottom of the deck.
func toss(p, amount):
	var deck = players[p]["deck"]
	var i = deck.size() - 1
	var done = 0
	while i >= 0 and done < amount:
		if not card(deck[i]).get("champion", false):
			deck.remove_at(i)
			done += 1
		i -= 1
	if done > 0:
		_count(p, "cards_tossed", done)
		_log("P%d: tossed %d" % [p, done])

# Forge: the unit's equipment gets +N|+0 (a unit with no equipment gets it itself).
func forge(u, amount):
	if u["equip"] != "":
		u["forge"] = u.get("forge", 0) + amount
	else:
		u["power"] += amount
	_count(u["owner"], "forges", 1)
	_broadcast(u["owner"], "ally_forged", {"event_unit": u["uid"]})

# Casts the spell from a spell_cast event again, on the same target. Copies never count as casts
# and cannot copy themselves, so a copy can never chain into more copies.
func copy_spell(p, ctx):
	if ctx.get("copy", false) or not db.cards.has(ctx.get("event_card", "")):
		return
	var c = card(ctx["event_card"])
	if c["type"] != "spell":
		return
	var t = ctx.get("event_target", -1)
	if needs_target(c) and typeof(t) == TYPE_INT and find_unit(t) == null and find_landmark(t) == null:
		_log(c["name"] + " copy fizzles")
		return
	_log("P%d: casts a copy of %s" % [p, c["name"]])
	Effects.run_list(self, c["effects"], {"player": p, "source": -1, "target": t, "copy": true}, 1)

# Foresee N: look at the top N cards of your deck and choose one to put on top.
func foresee(p, amount):
	var deck = players[p]["deck"]
	var n = min(max(0, amount), deck.size())
	_count(p, "foresees", 1)
	_broadcast(p, "foreseen", {})
	if n >= 2:
		_ask(p, "top", deck.slice(0, n))

# Conjure: choose one of three different cards (optionally of a type, subtype or at most a cost) to create.
func conjure(p, card_type, subtype, max_cost):
	var pool = []
	for id in db.content_card_ids():
		var c = card(id)
		if c.get("token", false) or c.get("champion", false) or c.get("level", 1) > 1 or c.get("enemy_only", false) or c.get("loot", false):
			continue
		if card_type != "" and c["type"] != card_type:
			continue
		if subtype != "" and not c.get("subtypes", []).has(subtype):
			continue
		if max_cost >= 0 and c["cost"] > max_cost:
			continue
		pool.append(id)
	pool.sort()
	var options = []
	while not pool.is_empty() and options.size() < CONJURE_OPTIONS:
		options.append(pool.pop_at(rng.next_int(pool.size())))
	if options.size() == 1:
		create_in_hand(p, options[0])
	elif options.size() > 1:
		_ask(p, "create", options)

# Legacy: each Legacy unit's card remembers the Power and Health it has above its printed stats
# (the best seen this adventure, capped). Kept in persist, so it carries to the next battle of the run.
func _store_legacy():
	for p in range(players.size()):
		# Outfit: the best ladder item on each card is kept for the adventure (AdventureRun applies it after a win).
		var best = ItemRarity.best_items(self, p)
		if not best.is_empty():
			var kept = players[p]["persist"].get("outfit", {})
			for key in best:
				var old_item = str(kept.get(key, ""))
				if old_item == "" or ItemRarity.rank(db.items[best[key]].get("rarity")) > ItemRarity.rank(db.items.get(old_item, {}).get("rarity")):
					kept[key] = best[key]
			players[p]["persist"]["outfit"] = kept
		for u in players[p]["board"]:
			if not has_kw(u, "legacy"):
				continue
			var c = card(u["card"])
			var mult = stat_mult(p, u["card"])
			var gained_p = clamp(u["power"] - PowerFantasy.scale(int(c.get("power", 0)), mult), 0, LEGACY_CAP)
			var gained_h = clamp(u["health"] - PowerFantasy.scale(int(c.get("health", 0)), mult), 0, LEGACY_CAP)
			if not players[p]["persist"].has("legacy"):
				players[p]["persist"]["legacy"] = {}
			var store = players[p]["persist"]["legacy"]
			var key = db.base_of(u["card"])
			var old = store.get(key, {"p": 0, "h": 0})
			store[key] = {"p": max(int(old.get("p", 0)), gained_p), "h": max(int(old.get("h", 0)), gained_h)}

# Summons a fresh copy of a card (Afterimage): optionally Ephemeral and without one keyword (so it can't copy itself again).
func summon_copy(p, card_id, ephemeral, without) -> Variant:
	if card_id == "" or not db.materialize(card_id):
		return null
	var u = summon(p, db.strip_mods(card_id))
	if u == null:
		return null
	if without != "":
		_remove_kw(u, without)
	if ephemeral and not has_kw(u, "ephemeral"):
		u["keywords"].append("ephemeral")
	return u

# Mantle: a unit takes the keywords (and stacks) that a dead unit had.
func inherit(u, keywords, stacks):
	if u == null:
		return
	for kw in keywords:
		if is_stacking(kw):
			add_stacks(u, kw, int(stacks.get(kw, 1)))
		elif not u["keywords"].has(kw):
			u["keywords"].append(kw)

# Graft: the donor is obliterated (no Last Breath) and the receiver gains its Power, Health and keywords for good.
# Equipment goes back to hand; equipment and Ephemeral are not passed on (stacks move as stacks, not as stats). Counts "grafts", then ally_grafted.
func graft(donor, receiver):
	if donor == null or receiver == null or donor == receiver or donor["owner"] != receiver["owner"]:
		return
	var p = donor["owner"]
	var pw = max(0, donor["power"] + donor["power_temp"])
	var hp = max(0, donor["health"] + donor["health_temp"] - donor["damage"])
	var kws = []
	for kw in donor["keywords"] + donor["keywords_temp"]:
		if kw != "ephemeral" and not kws.has(kw):
			kws.append(kw)
	var stacks = donor.get("stacks", {}).duplicate()
	for kw in stacks:
		if not kws.has(kw):
			kws.append(kw)
	players[p]["board"].erase(donor)
	remove_from_combat(donor["uid"])
	if donor["equip"] != "":
		_return_equipment(p, donor["equip"], donor["equip_round"])
	receiver["power"] += pw
	receiver["health"] += hp
	inherit(receiver, kws, stacks)
	_log("%s is grafted into %s" % [card(donor["card"])["name"], card(receiver["card"])["name"]])
	_count(p, "grafts", 1)
	_broadcast(p, "ally_grafted", {"event_unit": receiver["uid"]})

# Seize: takes control of an enemy unit (it keeps its stats, damage and equipment).
func steal_unit(p, u, until = "", mark = ""):
	if u == null or u["owner"] == p or not has_room(p):
		return
	if mark != "" and not u["keywords_temp"].has(mark):
		u["keywords_temp"].append(mark)
	# Borrowed (Strings): the unit goes home at Round End (return_borrowed). Counter units_borrowed.
	if until == "round_end":
		if not u.has("borrowed_from"):
			u["borrowed_from"] = u["owner"]
		_count(p, "units_borrowed", 1)
	players[u["owner"]]["board"].erase(u)
	remove_from_combat(u["uid"])
	u["owner"] = p
	u["rival"] = -1
	players[p]["board"].append(u)
	mark_rival(u)
	_count(p, "units_stolen", 1)
	_count(p, "cards_stolen", 1)
	_log("P%d: seized %s" % [p, card(u["card"])["name"]])
	_broadcast(p, "you_steal", {"event_unit": u["uid"], "event_card": u["card"]})

# Round End: borrowed units go back to the side they were taken from (a unit with no room there is lost).
func return_borrowed():
	for p in range(2):
		for u in players[p]["board"].duplicate():
			if not u.has("borrowed_from"):
				continue
			var home = int(u["borrowed_from"])
			u.erase("borrowed_from")
			if home == p:
				continue
			players[p]["board"].erase(u)
			remove_from_combat(u["uid"])
			u["rival"] = -1
			if players[home]["board"].size() + players[home]["landmarks"].size() >= MAX_BOARD:
				_log("%s has nowhere to go home to" % card(u["card"])["name"])
				players[home]["dead"].append(u["card"])
				continue
			u["owner"] = home
			players[home]["board"].append(u)
			_log("%s goes home" % card(u["card"])["name"])

# Invert: Power and Health trade places. Damage is healed first and this round's buffs fold into the new
# numbers (counter inverts for the player who did it; trigger you_invert). A 0-Power unit becomes 0 Health and dies.
func swap_stats(u, p):
	var pw = power_of(u)
	var hp = health_of(u)
	u["damage"] = 0
	u["power_temp"] = 0
	u["health_temp"] = 0
	u["power"] += hp - power_of(u)
	u["health"] += pw - health_of(u)
	_count(p, "inverts", 1)
	_log("%s is inverted (%d|%d)" % [card(u["card"])["name"], power_of(u), health_of(u)])
	_broadcast(p, "you_invert", {"event_unit": u["uid"]})

# Moves a unit to the other side of the board (Fickle). Fires ally_joins for its new side.
func switch_side(u):
	var to = 1 - u["owner"]
	if not has_room(to):
		return
	players[u["owner"]]["board"].erase(u)
	remove_from_combat(u["uid"])
	u["owner"] = to
	u["rival"] = -1
	players[to]["board"].append(u)
	mark_rival(u)
	_count(to, "units_joined", 1)
	_log("P%d: %s crosses over" % [to, card(u["card"])["name"]])
	_broadcast(to, "ally_joins", {"event_unit": u["uid"], "event_card": u["card"]})

# Gestate: at Round Start each card in hand with a keyword that has "hand_growth" {power, health, counter}
# grows (a hand change, CardDB.with_mods). The counter (default "gestated") counts each growth.
func _grow_hand(p):
	var hand = players[p]["hand"]
	for i in range(hand.size()):
		for kw in card(hand[i]).get("keywords", []):
			var grow = db.keywords.get(kw, {}).get("hand_growth", {})
			if grow.is_empty():
				continue
			change_hand_card(p, i, int(grow.get("cost", 0)), int(grow.get("power", 0)), int(grow.get("health", 0)))
			_count(p, str(grow.get("counter", "gestated")), 1)

# Fickle: at Round Start each Fickle unit crosses to the other side if that side has fewer units, and stops being
# Fickle (a unit defects once). A side with a unit whose card has "fickle_anchor" keeps its own Fickle units.
func _fickle_drift():
	for p in range(2):
		if players[p]["board"].any(func(x): return card(x["card"]).get("fickle_anchor", false)):
			continue
		for u in players[p]["board"].duplicate():
			if u["owner"] == p and has_kw(u, "fickle") and players[1 - p]["board"].size() < players[p]["board"].size() and has_room(1 - p):
				_remove_kw(u, "fickle")
				switch_side(u)

# Reflect: summons a glass copy of u on the enemy's board (u's current Power, 1 Health, no abilities, Vulnerable).
# When it dies, u gains u's Power and Health as they were when it was cast (see _shatter).
# Player counter small_reflections: the copy has 1 Power too but still pays out in full.
func reflect(u) -> Variant:
	if u == null or u.has("reflection_of"):
		return null
	var foe = 1 - u["owner"]
	var r = summon(foe, REFLECTION_CARD)
	if r == null:
		return null
	var pw = power_of(u)
	var hp = max(1, health_of(u))
	var small = int(players[u["owner"]]["counters"].get("small_reflections", 0)) > 0
	r["power"] = 1 if small else pw
	r["health"] = 1
	r["reflection_of"] = u["uid"]
	r["reflector"] = u["owner"]
	r["pays"] = [pw, hp]
	_log("%s casts its Reflection" % card(u["card"])["name"])
	return r

# A Reflection died: its original (if still on its side) grows by the Reflection's stats and its owner draws 1.
func _shatter(r):
	var p = int(r.get("reflector", 1 - r["owner"]))
	var orig = find_unit(r["reflection_of"])
	var info = {"event_unit": -1, "event_card": ""}
	if orig != null and orig["owner"] == p:
		orig["power"] += int(r["pays"][0])
		orig["health"] += int(r["pays"][1])
		info = {"event_unit": orig["uid"], "event_card": orig["card"]}
	_count(p, "reflections_shattered", 1)
	_log("A Reflection shatters")
	draw_card(p)
	_broadcast(p, "reflection_shatters", info)

# ---------- Masquerade (Sabine) ----------
# A Masquerade unit summons Masks: copies with its card, stats and keywords that have no abilities. A Mask never deals
# damage: it shatters (and its owner counts a Ruse) when it strikes, is dealt damage or is targeted by an enemy effect.
# Nothing in the battle data marks a Mask for the enemy except u["mask_of"], which the AI never reads.
func masquerade(u, count = 2):
	if u == null or u.has("mask_of"):
		return
	var p = u["owner"]
	for i in range(count):
		if not has_room(p):
			return
		var m = u.duplicate(true)
		m["uid"] = next_uid
		next_uid += 1
		m["mask_of"] = u["uid"]
		m["damage"] = 0
		m["equip"] = ""
		m.erase("captured")
		m["spent"] = false
		# a Mask takes a random slot, so the real unit does not always sit first
		players[p]["board"].insert(rng.next_int(players[p]["board"].size() + 1), m)
	_count(p, "masks_made", count)
	_log("P%d: %s and its Masks" % [p, card(u["card"])["name"]])

func shatter_mask(m):
	if m.get("shattered", false):
		return
	m["shattered"] = true
	m["doomed"] = true
	_count(m["owner"], "ruses", 1)
	_log("A Mask shatters")
	_broadcast(m["owner"], "mask_shatters", {"event_unit": m["mask_of"]})

func _mask_leaves(m):
	var p = m["owner"]
	players[p]["board"].erase(m)
	if attacking_player != -1:
		for a in attacks:
			if a["blocker"] == m["uid"]:
				a["blocker"] = -1
	if not m.get("shattered", false):
		_count(p, "ruses", 1)
		_broadcast(p, "mask_shatters", {"event_unit": m["mask_of"]})

# ---------- Knot (Tessaly) ----------
# Ties hand cards into one Knot card (CardDB.with_knot). pick: "cheapest" (the two cheapest), "unit_and_spell"
# (the cheapest unit and the cheapest spell). Only plain content cards are tied, at most one that needs a target.
func knot_hand(p, pick = "cheapest"):
	var hand = players[p]["hand"]
	var ok = []
	for i in range(hand.size()):
		var id = str(hand[i])
		if db.cards.has(id) and db.knot_part_ok(id):
			ok.append(i)
	ok.sort_custom(func(a, b): return card(hand[a])["cost"] < card(hand[b])["cost"] or (card(hand[a])["cost"] == card(hand[b])["cost"] and a < b))
	var chosen = []
	if pick == "unit_and_spell":
		for want in ["unit", "spell"]:
			for i in ok:
				if card(hand[i])["type"] == want and not chosen.has(i):
					chosen.append(i)
					break
	for i in ok:
		if chosen.size() >= 2:
			break
		if not chosen.has(i) and not (chosen.size() == 1 and needs_target(card(hand[chosen[0]])) and needs_target(card(hand[i]))):
			chosen.append(i)
	if chosen.size() < 2:
		return
	chosen.sort()
	var parts = [hand[chosen[0]], hand[chosen[1]]]
	var knot = db.with_knot(parts)
	if knot == "":
		return
	hand.remove_at(chosen[1])
	hand.remove_at(chosen[0])
	hand.append(knot)
	_count(p, "knots_tied", 1)
	_log("P%d: ties a Knot" % p)

# ---------- Cadence (Kesh) ----------
# Each card you play is compared with the card you played in the same place last round (first with first...). Same card
# type: it is On the Beat (players[p]["on_beat"] is true while it resolves; condition on_beat). Counter beat_wild > 0 makes
# the next card On the Beat whatever its type. Three On the Beat in one round: a Drumroll (trigger drumroll).
# Would this card be On the Beat if played now? (The AI checks this.)
func would_be_on_beat(p, c):
	var pl = players[p]
	var i = pl.get("song", []).size()
	var last = pl.get("song_last", [])
	return int(pl["counters"].get("beat_wild", 0)) > 0 or (i < last.size() and last[i] == c["type"])

func _cadence(p, c):
	var pl = players[p]
	var song = pl.get("song", [])
	var last = pl.get("song_last", [])
	var i = song.size()
	var wild = int(pl["counters"].get("beat_wild", 0)) > 0
	var beat = wild or (i < last.size() and last[i] == c["type"])
	if wild:
		pl["counters"]["beat_wild"] = int(pl["counters"]["beat_wild"]) - 1
	song.append(c["type"])
	pl["song"] = song
	pl["on_beat"] = beat
	if not beat:
		return
	_count(p, "beats", 1)
	_count(p, "beats_round", 1)
	_log("P%d: On the Beat" % p)
	_broadcast(p, "on_beat", {"event_card": c["id"]})
	if int(pl["counters"].get("beats_round", 0)) == 3:
		_count(p, "drumrolls", 1)
		_log("P%d: Drumroll!" % p)
		_broadcast(p, "drumroll", {})

# ---------- Seasons (Almer) ----------
func start_season():
	if season < 0:
		season = 0
		_log("The Wheel starts: Spring")
		for p in range(2):
			_broadcast(p, "season_turns", {})

func turn_season(steps = 1):
	if season < 0:
		return
	season = (season + steps) % 4
	_log("The Wheel turns: " + SEASONS[season])
	for p in range(2):
		_count(p, "seasons_turned", 1)
		_broadcast(p, "season_turns", {})

# ---------- Din (Wenna) ----------
# How much Din a played card adds: its cost plus Clamour (card field "clamour"); Hushed cards add none.
func din_of(card_id):
	if not db.cards.has(card_id):
		return 0
	var c = card(db.strip_mods(card_id))
	if c.get("keywords", []).has("hushed"):
		return 0
	return max(0, int(c.get("cost", 0)) + int(c.get("clamour", 0)))

# Would playing this card wake the Wyrm on its player? (The AI checks this.)
func din_wakes(card_id):
	return din >= 0 and din + din_of(card_id) >= DIN_WAKE and din_of(card_id) > 0

# A played card adds Din; at DIN_WAKE the Wyrm wakes on the player who played it.
func _add_din(p, n):
	if n <= 0:
		return
	din += n
	if din >= DIN_WAKE:
		_wyrm_wakes(p)

# Effects stir the Wyrm (the Din starts, at least `at_least`) and move the Din by `amount`. Effects alone never wake
# it: the Din stops at DIN_WAKE - 1, so only a played card can tip it.
func stir_din(amount, at_least = 0):
	din = clamp(max(max(din, 0) + amount, at_least), 0, DIN_WAKE - 1)
	_log("The Din is %d" % din)

func _wyrm_wakes(victim):
	var other = 1 - victim
	_log("The Wyrm wakes on P%d!" % victim)
	fx.append({"t": "wyrm", "p": victim})
	damage_nexus(victim, WYRM_BITE + int(players[other]["counters"].get("wyrm_bite", 0)))
	var units = players[victim]["board"].filter(func(x): return not has_kw(x, "titanic"))
	units.sort_custom(func(a, b): return power_of(a) > power_of(b))
	for u in units.slice(0, 2):
		u["stunned"] = true
		remove_from_combat(u["uid"])
	din = max(int(players[0]["counters"].get("din_restart", 0)), int(players[1]["counters"].get("din_restart", 0)))
	_count(other, "wyrm_feasts", 1)
	_broadcast(other, "wyrm_wakes_on_enemy", {})
	_check_winner()

# ---------- Gambit (Corisande) ----------
# A Gambit asks its player to call, in secret, what the enemy does before Round End (one of GAMBIT_CALLS).
func ask_gambit(p, pay, ctx):
	choices.append({"player": p, "kind": "gambit", "options": GAMBIT_CALLS.duplicate(), "then": [], "resume": -1, "open": true,
		"pay": pay, "source": ctx.get("source", -1)})

func _gambit_snapshot(p):
	var k = players[p]["counters"]
	return [int(k.get("attacks", 0)), int(k.get("spells_cast", 0)), int(k.get("units_played", 0)), int(k.get("cards_played", 0))]

# Did the enemy of p do what the call says since the snapshot?
func gambit_came_true(p, call, snap):
	var now = _gambit_snapshot(1 - p)
	match call:
		"base:call_attack": return now[0] > snap[0]
		"base:call_spell": return now[1] > snap[1]
		"base:call_unit": return now[2] > snap[2]
		"base:call_quiet": return now[0] == snap[0] and now[3] == snap[3]
	return false

# Round End: each Gambit that came true pays (its effects run), adds 1 Insight and fires gambit_pays.
func _settle_gambits():
	for p in range(2):
		var list = players[p].get("gambits", [])
		players[p]["gambits"] = []
		for gb in list:
			var name = card(gb["call"])["name"] if db.cards.has(gb["call"]) else gb["call"]
			if gambit_came_true(p, gb["call"], gb["snap"]):
				_log("P%d: Gambit pays (%s)" % [p, name])
				_count(p, "insight", 1)
				fx.append({"t": "gambit", "p": p, "call": gb["call"], "paid": true})
				var src = gb["source"] if find_unit(gb["source"]) != null else -1
				Effects.run_list(self, gb["pay"], {"player": p, "source": src})
				_broadcast(p, "gambit_pays", {"event_unit": src})
			else:
				_log("P%d: Gambit misses (%s)" % [p, name])
	_resolve_events()

# Capture: the holder takes another unit off the board and keeps it inside itself (u["captured"]).
# The captured unit comes back to its owner's board when the holder dies, is recalled or obliterated.
func capture(holder, u):
	if holder == null or u == null or holder == u:
		return
	players[u["owner"]]["board"].erase(u)
	remove_from_combat(u["uid"])
	# anything the captured unit held comes back with it later, not now
	if not holder.has("captured"):
		holder["captured"] = []
	holder["captured"].append(u)
	_count(holder["owner"], "units_captured", 1)
	fx.append({"t": "capture", "uid": u["uid"], "by": holder["uid"]})
	_log("%s captures %s" % [card(holder["card"])["name"], card(u["card"])["name"]])
	_broadcast(holder["owner"], "you_capture", {"event_unit": holder["uid"], "event_card": u["card"]})

# Frees what a unit leaving the board had captured: each goes back to its owner's board (lost when that board is full).
func release_captured(holder):
	for u in holder.get("captured", []):
		if has_room(u["owner"]):
			u["frozen"] = false
			u["stunned"] = false
			players[u["owner"]]["board"].append(u)
			fx.append({"t": "release", "uid": u["uid"]})
			_log("%s is freed" % card(u["card"])["name"])
		else:
			_log("%s is lost (no room)" % card(u["card"])["name"])
	holder["captured"] = []

# Filch: takes a card from the enemy's hand (at random) or the top of their deck into your hand.
func steal_card(p, from):
	var foe = players[1 - p]
	var id = ""
	if from == "hand":
		if foe["hand"].is_empty():
			return
		id = foe["hand"].pop_at(rng.next_int(foe["hand"].size()))
	elif from == "loot":
		# Boss loot (cards with "loot": true) in the enemy deck; nothing when there is none.
		for i in range(foe["deck"].size()):
			if card(foe["deck"][i]).get("loot", false):
				id = foe["deck"].pop_at(i)
				break
		if id == "":
			return
	else:
		if foe["deck"].is_empty():
			return
		id = foe["deck"].pop_front()
	if players[p]["hand"].size() >= MAX_HAND:
		_log("P%d: hand full; a stolen card is obliterated" % p)
		return
	players[p]["hand"].append(id)
	_count(p, "cards_stolen", 1)
	# Stolen boss loot is yours to keep after the battle (AdventureRun.finish_combat reads persist "loot_stolen").
	if card(id).get("loot", false):
		var kept = players[p]["persist"].get("loot_stolen", [])
		kept.append(db.base_of(id))
		players[p]["persist"]["loot_stolen"] = kept
	_log("P%d: stole a card from the enemy %s" % [p, from])
	_broadcast(p, "you_steal", {"event_card": id, "event_unit": -1})

# Recruit: summons the first unit in your deck that fits (cost at most max_cost, a subtype), if there is room.
func recruit(p, max_cost, subtype) -> Variant:
	if not has_room(p):
		return null
	var deck = players[p]["deck"]
	for i in range(deck.size()):
		var c = card(deck[i])
		if c["type"] != "unit" or (max_cost >= 0 and c["cost"] > max_cost):
			continue
		if subtype != "" and not c.get("subtypes", []).has(subtype):
			continue
		var id = deck.pop_at(i)
		_count(p, "recruited", 1)
		_log("P%d: recruited %s from the deck" % [p, c["name"]])
		return summon(p, id)
	return null

# Volley: summons Ephemeral blades that are attacking. During your attack they join it; outside combat
# (in your main phase) they make a free attack of their own that does not use the attack token.
func volley(p, card_id, count, bonus = 0):
	if card_id == "" or not db.materialize(card_id) or card(card_id)["type"] != "unit":
		card_id = VOLLEY_CARD
	var made = []
	for i in range(max(0, count)):
		var u = summon(p, card_id)
		if u == null:
			break
		if not has_kw(u, "ephemeral"):
			u["keywords"].append("ephemeral")
		u["power"] += bonus
		u["volley"] = true   # UI only: its strikes fly as blades (battle_fx.gd)
		made.append(u["uid"])
	if made.is_empty():
		return
	_count(p, "volley_units", made.size())
	if attacking_player == p:
		for uid in made:
			attacks.append({"attacker": uid, "blocker": -1, "was_blocked": false, "forced": false})
	elif attacking_player == -1 and phase == "main" and round_num > 0 and not _round_starting:
		attacks = []
		for uid in made:
			attacks.append({"attacker": uid, "blocker": -1, "was_blocked": false, "forced": false})
		attacking_player = p
		phase = "block"
		passes = 0
		priority = 1 - p
		_log("P%d: a volley attacks" % p)
		for uid in made:
			_queue_unit(find_unit(uid), "on_attack", {})
			_broadcast(p, "ally_attacks", {"event_unit": uid})

func _ask(p, kind, options):
	choices.append({"player": p, "kind": kind, "options": options, "then": [], "resume": -1, "open": true})

# Effects.run_list asks these while running a list of effects.
func choice_open():
	return not choices.is_empty() and choices.back()["open"]

func defer(effects, ctx):
	if not effects.is_empty() and choice_open():
		choices.back()["then"].append({"effects": effects, "ctx": ctx})

func close_choices():
	for ch in choices:
		ch["open"] = false

func _choose(p, index):
	if choices.is_empty() or choices[0]["player"] != p:
		return false
	var ch = choices[0]
	if index < 0 or index >= ch["options"].size():
		return false
	choices.pop_front()
	var picked = ch["options"][index]
	match ch["kind"]:
		"create":
			_log("P%d: chose %s" % [p, card(picked)["name"]])
			create_in_hand(p, picked)
		"top":
			var deck = players[p]["deck"]
			var at = -1
			if index < deck.size() and deck[index] == picked:
				at = index
			else:
				at = deck.slice(0, ch["options"].size()).find(picked)
			if at > 0:
				deck.remove_at(at)
				deck.push_front(picked)
			_log("P%d: put a card on top of the deck" % p)
		"gambit":
			# The call stays secret: the log only says a Gambit was made.
			var list = players[p].get("gambits", [])
			list.append({"call": picked, "pay": ch.get("pay", []), "source": ch.get("source", -1), "snap": _gambit_snapshot(1 - p)})
			players[p]["gambits"] = list
			_log("P%d: makes a Gambit" % p)
		"path":
			# The champion may have left the board (or changed form) while the choice waited.
			var u = find_unit(ch.get("uid", -1))
			if u != null:
				u.erase("path_pending")
				var still = false
				for path in ready_paths(u):
					if str(path["id"]) == ch["paths"][index] and path["into"] == picked:
						still = true
				if still:
					_log("P%d: chose the %s path" % [p, ch["paths"][index]])
					_level_up(u, picked, ch["paths"][index])
	# The rest of the effects that waited for this choice run now; if they ask again, what is left waits for that choice.
	var frames = ch["then"]
	for i in range(frames.size()):
		Effects.run_list(self, frames[i]["effects"], frames[i]["ctx"], 1)
		if choice_open():
			for k in range(i + 1, frames.size()):
				choices.back()["then"].append(frames[k])
			break
	close_choices()
	_resolve_events()
	if not choices.is_empty():
		if choices[0]["resume"] == -1:
			choices[0]["resume"] = ch["resume"]
		priority = choices[0]["player"]
	elif ch["resume"] != -1:
		priority = ch["resume"]
	return true

func damage_unit(u, amount, noncombat):
	if amount <= 0 or u["doomed"]:
		return 0
	if u.has("mask_of"):
		shatter_mask(u)
		return 0
	if has_kw(u, "barrier"):
		_remove_kw(u, "barrier")
		# Aegis and friends: a Barrier that breaks is an event of its own (counter barriers_broken).
		_count(u["owner"], "barriers_broken", 1)
		_queue_unit(u, "on_barrier_break", {"event_unit": u["uid"]})
		_broadcast(u["owner"], "ally_barrier_breaks", {"event_unit": u["uid"]})
		return 0
	if has_kw(u, "tough"):
		amount -= 1
	if amount <= 0:
		return 0
	var dealt = min(amount, max(0, health_of(u)))
	u["damage"] += amount
	_queue_unit(u, "on_damaged", {"event_unit": u["uid"], "noncombat": noncombat})
	if health_of(u) > 0:
		var p = u["owner"]
		_count(p, "allies_survived_damage", 1)
		var info = {"event_unit": u["uid"], "noncombat": noncombat}
		_queue_unit(u, "on_survive_damage", info)
		_broadcast(p, "ally_survives_damage", info)
	return dealt

func damage_nexus(p, amount):
	var dealt = min(max(0, amount), players[p]["nexus"])
	players[p]["nexus"] -= dealt
	if dealt > 0:
		_log("P%d: Nexus took %d damage" % [p, dealt])
		players[p]["nexus_lost"] = int(players[p].get("nexus_lost", 0)) + dealt   # a flawless win has none (UI only)
		# the biggest single hit on this Nexus (run recaps, src/progression/run_recap.gd)
		players[p]["biggest_hit"] = max(int(players[p].get("biggest_hit", 0)), dealt)
		# Spite: each hit is an event for the side that took it (counters nexus_hits, nexus_hits_round).
		_count(p, "nexus_hits", 1)
		_count(p, "nexus_hits_round", 1)
		_broadcast(p, "nexus_damaged", {"amount": dealt})
		# Boss phases: fires once per battle, the first time the Nexus is at half health or less.
		var pl = players[p]
		if not pl.get("half_fired", false) and pl["nexus"] > 0 and pl["nexus"] * 2 <= pl["max_nexus"]:
			pl["half_fired"] = true
			_log("P%d: Nexus at half health" % p)
			_broadcast(p, "nexus_half", {})
	return dealt

func heal_nexus(p, amount):
	var room = players[p]["max_nexus"] - players[p]["nexus"]
	players[p]["nexus"] = min(players[p]["max_nexus"], players[p]["nexus"] + max(0, amount))
	# Radiance: healing past full is counted (nexus_overhealed) and fires nexus_overheals with the extra.
	var extra = max(0, amount) - max(0, room)
	if extra > 0 and players[p]["nexus"] > 0:
		_count(p, "nexus_overhealed", extra)
		_broadcast(p, "nexus_overheals", {"amount": extra})

func _remove_kw(u, kw):
	u["keywords"].erase(kw)
	u["keywords_temp"].erase(kw)
	u["keywords_equip"].erase(kw)
	if u.has("stacks"):
		u["stacks"].erase(kw)

# Op duel: the fighter on side p killed its target (counter duels_won, trigger ally_wins_duel with the winner).
func won_duel(p, uid):
	_count(p, "duels_won", 1)
	_broadcast(p, "ally_wins_duel", {"event_unit": uid})

func _count(p, key, n):
	players[p]["counters"][key] = players[p]["counters"].get(key, 0) + n

func _check_deaths():
	for p in range(2):
		for u in players[p]["board"].duplicate():
			if u["doomed"] or u["spent"] or health_of(u) <= 0:
				if u.has("mask_of"):
					_mask_leaves(u)
					continue
				# Deathless: the first time it would die, it stays with 1 Health and loses Deathless.
				if has_kw(u, "deathless"):
					_remove_kw(u, "deathless")
					u["doomed"] = false
					u["spent"] = false
					u["damage"] = max(0, u["damage"] - (1 - health_of(u)))
					_log("%s refuses to die" % card(u["card"])["name"])
					_count(p, "refused_death", 1)
					_broadcast(p, "ally_refuses_death", {"event_unit": u["uid"], "event_card": u["card"]})
					continue
				_queue_unit(u, "on_death", {"source_stacks": stack_counts(u), "event_card": u["card"]}, p)
				players[p]["board"].erase(u)
				players[p]["dead"].append(u["card"])
				if has_kw(u, "hallowed"):
					for ally in players[p]["board"]:
						ally["power_temp"] += 1
				var dead_info = {"event_unit": -1, "event_card": u["card"], "event_keywords": keywords_of(u), "event_stacks": stack_counts(u)}
				_count(p, "allies_died", 1)
				_count(1 - p, "enemies_died", 1)
				_broadcast(p, "ally_dies", dead_info)
				_broadcast(1 - p, "enemy_dies", dead_info.duplicate())
				if attacking_player != -1:
					for a in attacks:
						if a["blocker"] == u["uid"]:
							a["blocker"] = -1
				_log("%s dies" % card(u["card"])["name"])
				if u["equip"] != "":
					_return_equipment(p, u["equip"], u["equip_round"])
				release_captured(u)
				if u.has("reflection_of"):
					_shatter(u)
				# Rivalry: a unit whose Rival dies grows and marks a new Rival.
				for e in players[1 - p]["board"]:
					if e.get("rival", -1) == u["uid"] and has_kw(e, "rivalry"):
						e["power"] += 1
						e["health"] += 1
						_count(e["owner"], "rivals_defeated", 1)
						_queue_unit(e, "on_rival_defeated", {"event_card": u["card"]})
						mark_rival(e)

# ---------- triggers ----------
# A unit triggers both its own abilities and those of its equipment.
func _queue_unit(u, trigger, info, p = -1):
	if u == null:
		return
	if p == -1:
		p = u["owner"]
	if not u.get("silenced", false) and not u.has("mask_of"):
		_queue_abilities(u["card"], trigger, info, p, u["uid"], "u%d:%s" % [u["uid"], u["card"]])  # per form, so a levelled form starts with fresh limits
		# Pack keywords can carry abilities (Torment, Blessed...): every unit with the keyword has them.
		for kw in keywords_of(u):
			var k = db.keywords.get(kw)
			if k != null and k.has("abilities"):
				_queue_list(k["abilities"], trigger, info, p, u["uid"], "k%d:%s" % [u["uid"], kw], kw)
	if u["equip"] != "":
		_queue_abilities(u["equip"], trigger, info, p, u["uid"], "q%d:%s" % [u["uid"], u["equip"]])

func _queue_landmark(l, trigger, info):
	if l == null:
		return
	_queue_abilities(l["card"], trigger, info, l["owner"], l["uid"], "l%d" % l["uid"])

func _queue_abilities(card_id, trigger, info, p, source, key_prefix):
	_queue_list(card(card_id).get("abilities", []), trigger, info, p, source, key_prefix, card_id)

func _queue_list(abilities, trigger, info, p, source, key_prefix, adv_id):
	for i in range(abilities.size()):
		if abilities[i]["trigger"] == trigger:
			var ctx = {"player": p, "source": source, "event_unit": source}
			ctx.merge(info, true)
			events.append({"ability": abilities[i], "ctx": ctx, "key": "%s:%d" % [key_prefix, i], "adv_key": "%s:%d" % [adv_id, i]})

# Side-wide events reach that side's units, landmarks, powers and relics.
func _broadcast(p, trigger, info):
	for u in players[p]["board"]:
		_queue_unit(u, trigger, info)
	for l in players[p]["landmarks"]:
		_queue_landmark(l, trigger, info)
	_fire_powers(p, trigger, info)

func _fire_powers(p, trigger, info):
	var copies = {}
	for power_id in players[p]["powers"]:
		var source = db.ability_source(power_id)
		if source == null:
			fail("Unknown power or relic: " + str(power_id))
			continue
		# A stacked power (two copies of the same id) fires once per copy, each with its own use limits.
		var n = int(copies.get(power_id, 0))
		copies[power_id] = n + 1
		var tag = power_id if n == 0 else "%s#%d" % [power_id, n + 1]
		var abilities = source.get("abilities", [])
		for i in range(abilities.size()):
			if abilities[i]["trigger"] == trigger:
				var ctx = {"player": p, "source": -1, "power": power_id}
				ctx.merge(info, true)
				events.append({"ability": abilities[i], "ctx": ctx, "key": "%s:%d" % [tag, i], "adv_key": "%s:%d" % [tag, i]})

func _resolve_events():
	if _resolving:
		return
	_resolving = true
	var steps = 0
	while not events.is_empty() and error == "" and phase != "over":
		steps += 1
		if steps > max_effect_steps:
			fail("Effect loop: more than %d chained triggers" % max_effect_steps)
			break
		var ev = events.pop_front()
		var ability = ev["ability"]
		if not Effects.conditions_met(self, ability.get("conditions", []), ev["ctx"]):
			continue
		var owner = players[ev["ctx"]["player"]]
		var uses = owner["uses"]
		var limit = ability.get("restriction", {})
		var used = uses.get(ev["key"], {"round": 0, "game": 0})
		if limit.has("per_round") and used["round"] >= limit["per_round"]:
			continue
		if limit.has("per_game") and used["game"] >= limit["per_game"]:
			continue
		# Adventure-wide limits are keyed by the ability's source (card, power or relic), not by unit.
		var adv_key = ev.get("adv_key", ev["key"])
		var adv_used = int(owner["persist"]["uses"].get(adv_key, 0))
		if limit.has("per_adventure") and adv_used >= limit["per_adventure"]:
			continue
		if limit.has("per_adventure"):
			owner["persist"]["uses"][adv_key] = adv_used + 1
		used["round"] += 1
		used["game"] += 1
		uses[ev["key"]] = used
		Effects.run_list(self, ability["effects"], ev["ctx"])
	events.clear()
	_resolving = false

func fail(message):
	error = message
	_log("ENGINE ERROR: " + message)

# Level-ups and win checks, run after every action.
func _settle():
	_check_deaths()
	_resolve_events()
	_check_evolve()
	for p in range(2):
		for u in players[p]["board"]:
			# A levelled form can have its own level-up, so a champion can climb several forms at once
			# (capped, so a badly made chain that loops back cannot spin forever).
			for step in range(MAX_FORMS):
				if u.get("path_pending", false) or u.has("mask_of"):
					break
				if card(u["card"]).has("level_paths"):
					# One finished path levels up along it; several at once (or paths that share a counter) ask the owner.
					var ready = ready_paths(u)
					if ready.is_empty():
						break
					if ready.size() == 1:
						_level_up(u, ready[0]["into"], str(ready[0]["id"]))
						continue
					u["path_pending"] = true
					var options = []
					var ids = []
					for path in ready:
						options.append(path["into"])
						ids.append(str(path["id"]))
					_ask(p, "path", options)
					choices.back()["uid"] = u["uid"]
					choices.back()["paths"] = ids
					_log("P%d: %s can level up along %d paths" % [p, card(u["card"])["name"], ids.size()])
					break
				var progress = level_progress(p, u["card"], u["kills"])
				if progress == null or progress["value"] < progress["needed"]:
					break
				_level_up(u, progress["into"])
	_resolve_events()
	_check_deaths()
	_check_winner()
	# A pending choice takes priority; the player who had it gets it back after choosing.
	if not choices.is_empty() and phase != "over":
		close_choices()
		if choices[0]["resume"] == -1:
			choices[0]["resume"] = priority
		priority = choices[0]["player"]
	elif phase == "over":
		choices.clear()

# Evolve: +2|+2 once, when your other allies together have 6 or more different keywords.
func _check_evolve():
	for p in range(2):
		for u in players[p]["board"]:
			if u.get("evolved", false) or not has_kw(u, "evolve"):
				continue
			var seen = {}
			for ally in players[p]["board"]:
				if ally != u:
					for kw in keywords_of(ally):
						seen[kw] = true
			if seen.size() >= EVOLVE_KEYWORDS:
				u["evolved"] = true
				u["power"] += 2
				u["health"] += 2
				_log("%s evolves" % card(u["card"])["name"])

func _level_up(u, into, path = ""):
	var from_card = u["card"]
	var next_card = card(into)
	_restat(u, u["card"], into)
	var old_list = u["keywords"].duplicate()
	_card_keywords(u, next_card, true)
	for kw in old_list:
		if not u["keywords"].has(kw):
			u["keywords"].append(kw)
	u["card"] = into
	mark_rival(u)
	u.erase("path_pending")
	if path != "":
		u["paths"] = u.get("paths", []) + [path]
		if not players[u["owner"]]["paths"].has(path):
			players[u["owner"]]["paths"].append(path)
	_log("Level up: " + next_card["name"] + (" (path: %s)" % path if path != "" else ""))
	# Power Fantasy: the side's extra level-up payoff
	var bonus = pf(u["owner"])["level_up"]
	u["power"] += bonus["power"]
	u["health"] += bonus["health"]
	for kw in bonus["keywords"]:
		if not u["keywords"].has(kw):
			u["keywords"].append(kw)
	if bonus["heal"]:
		u["damage"] = 0
	var path_name = ""
	for one in card(from_card).get("level_paths", []):
		if str(one["id"]) == path:
			path_name = str(one.get("name", path))
	fx.append({"t": "level_up", "uid": u["uid"], "p": u["owner"], "card": into, "from": from_card, "path": path, "path_name": path_name})
	_count(u["owner"], "champion_levelups", 1)
	_broadcast(u["owner"], "champion_levels_up", {"event_unit": u["uid"], "path": path})

# ---------- Power Fantasy ----------
func pf(p):
	return players[p].get("pf", PowerFantasy.plain()) if p >= 0 and p < players.size() else PowerFantasy.plain()

# The stat multiplier a side applies to a card: champion_stats for champions, unit_stats for the rest.
func stat_mult(p, card_id):
	var s = pf(p)
	return s["champion_stats"] if card(card_id).get("champion", false) else s["unit_stats"]

# Changes a unit's base stats from one card's (scaled) stats to another's; buffs and damage stay.
func _restat(u, from_id, into):
	var p = u["owner"]
	var old = card(from_id)
	var next_card = card(into)
	u["power"] += PowerFantasy.scale(next_card.get("power", 0), stat_mult(p, into)) - PowerFantasy.scale(old.get("power", 0), stat_mult(p, from_id))
	u["health"] += PowerFantasy.scale(next_card.get("health", 0), stat_mult(p, into)) - PowerFantasy.scale(old.get("health", 0), stat_mult(p, from_id))

# A number in one of a side's effects (damage, healing, buffs); powers and relics also get power_effects.
func effect_amount(p, n, ctx = {}):
	var s = pf(p)
	var mult = s["effects"] * (s["power_effects"] if ctx.get("power", "") != "" else 1.0)
	return PowerFantasy.scale(n, mult)

# The Power and Health a unit card in this side's hand would be summoned with (for the hand display).
func shown_stats(p, card_id):
	var c = card(card_id)
	var mult = stat_mult(p, db.strip_mods(card_id))
	return [max(0, PowerFantasy.scale(int(c.get("power", 0)), mult)), max(1, PowerFantasy.scale(int(c.get("health", 0)), mult))]

# A side's Nexus without the Power Fantasy multiplier (what an adventure keeps after the battle).
func base_nexus(p):
	var n = players[p]["nexus"]
	var mult = pf(p)["nexus"]
	if is_equal_approx(mult, 1.0) or n <= 0:
		return n
	return max(1, int(ceil(n / mult)))

# ---------- sandbox tools ----------
# Testing tools for sandbox battles. They go through apply() like any action, so they are logged and replay exactly.
func _sandbox(p, action):
	if not sandbox:
		return false
	var id = action.get("card", "")
	match action.get("op", ""):
		"add_hand":
			if not db.materialize(id) or players[p]["hand"].size() >= MAX_HAND:
				return false
			players[p]["hand"].append(id)
		"summon":
			if not db.materialize(id):
				return false
			if card(id)["type"] == "landmark":
				if place_landmark(p, id) == null:
					return false
			elif card(id)["type"] != "unit" or summon(p, id) == null:
				return false
		"set_nexus":
			players[p]["nexus"] = clamp(int(action.get("value", 20)), 1, 999)
			players[p]["max_nexus"] = max(players[p]["max_nexus"], players[p]["nexus"])
		"set_mana":
			players[p]["gems"] = clamp(int(action.get("value", 0)), 0, MAX_GEMS)
			players[p]["mana"] = players[p]["gems"]
			players[p]["spell_mana"] = clamp(int(action.get("spell", players[p]["spell_mana"])), 0, MAX_SPELL_MANA)
		"level_up":
			var leveled = false
			for u in players[p]["board"]:
				var rule = card(u["card"]).get("level_up", {})
				if is_champion(u) and rule.has("into") and db.cards.has(rule["into"]):
					_level_up(u, rule["into"])
					leveled = true
				elif is_champion(u) and card(u["card"]).has("level_paths"):
					# Sandbox: the named path ("path" in the action), else the first open one.
					for path in card(u["card"]).get("level_paths", []):
						if path_open(p, path, u) and db.cards.has(path["into"]) and (action.get("path", "") == "" or action["path"] == path["id"]):
							_level_up(u, path["into"], str(path["id"]))
							leveled = true
							break
			if not leveled:
				return false
		"end_round":
			if phase == "mulligan" or not stack.is_empty() or not attacks.is_empty():
				return false
			_end_round()
		"clear_board":
			for u in players[p]["board"]:
				u["doomed"] = true
			_check_deaths()
		_:
			return false
	_log("P%d: [sandbox] %s %s" % [p, action.get("op", ""), card(id)["name"] if db.cards.has(id) else str(action.get("value", ""))])
	return true

# Alternative victory conditions end the game through here.
func declare_winner(p, reason):
	if phase == "over":
		return
	_store_legacy()
	winner = p
	phase = "over"
	events.clear()
	_log("P%d: won the game (%s)" % [p, reason])

func _check_winner():
	if phase == "over":
		return
	var lost = []
	for p in range(2):
		lost.append(players[p]["nexus"] <= 0 or players[p]["decked"])
	if lost[0] and lost[1]:
		winner = 2
	elif lost[0]:
		winner = 1
	elif lost[1]:
		winner = 0
	else:
		return
	_store_legacy()
	phase = "over"
	_log("Game over: draw" if winner == 2 else "P%d: won the game" % winner)

# ---------- rounds ----------
func _start_round():
	round_num += 1
	var attacker = (round_num - 1 + first_attacker) % 2
	passes = 0
	phase = "main"
	priority = attacker
	_log("--- Round %d ---" % round_num)
	for p in range(2):
		var pl = players[p]
		pl["gems"] = min(MAX_GEMS, pl["gems"] + 1)
		pl["mana"] = pl["gems"]
		pl["attack_token"] = p == attacker
		pl["scout_used"] = false
		pl["equip_locked"] = {}
		for key in pl["uses"]:
			pl["uses"][key]["round"] = 0
		for key in ["cards_played_round", "enemy_cards_played_round", "attacks_round", "beats_round", "nexus_hits_round"]:
			pl["counters"].erase(key)
		pl["song_last"] = pl.get("song", [])
		pl["song"] = []
		pl["on_beat"] = false
		for u in pl["board"]:
			if has_kw(u, "regeneration"):
				u["damage"] = 0
		draw_card(p)
		_grow_hand(p)
	# Corrupted units take 1 damage at Round Start (after healing, so Regeneration does not undo it).
	for p in range(2):
		for u in players[p]["board"].duplicate():
			if has_kw(u, "corrupted"):
				damage_unit(u, 1, true)
			# Wither N: loses N Power and N Health for good (Cleanse removes Wither).
			var w = stacks_of(u, "wither")
			if w > 0:
				u["power"] = max(0, u["power"] - w)
				u["health"] -= w
				_log("%s withers (%d)" % [card(u["card"])["name"], w])
			if has_kw(u, "rivalry") and rival_of(u) == null:
				mark_rival(u)
	_fickle_drift()
	if season >= 0:
		turn_season(1)
	_check_deaths()
	_round_starting = true
	for p in [attacker, 1 - attacker]:
		for u in players[p]["board"]:
			_queue_unit(u, "round_start", {})
		for l in players[p]["landmarks"]:
			_queue_landmark(l, "round_start", {})
		_fire_powers(p, "round_start", {})
	_resolve_events()
	_round_starting = false
	# Countdowns tick after Round Start abilities.
	for p in [attacker, 1 - attacker]:
		for l in players[p]["landmarks"].duplicate():
			advance_countdown(l, 1)
			_resolve_events()

func _end_round():
	_store_legacy()
	_settle_gambits()
	for p in range(2):
		for u in players[p]["board"]:
			_queue_unit(u, "round_end", {})
		for l in players[p]["landmarks"]:
			_queue_landmark(l, "round_end", {})
		_fire_powers(p, "round_end", {})
	_resolve_events()
	return_borrowed()
	for p in range(2):
		var pl = players[p]
		pl["spell_mana"] = min(MAX_SPELL_MANA, pl["spell_mana"] + pl["mana"])
		for u in pl["board"]:
			if has_kw(u, "ephemeral"):
				u["doomed"] = true
	_check_deaths()
	_resolve_events()
	for pl in players:
		for u in pl["board"]:
			# Damage beyond the base health must not kill a unit when a temporary buff expires.
			if u["health_temp"] > 0:
				u["damage"] = max(0, u["damage"] - u["health_temp"])
			u["power_temp"] = 0
			u["health_temp"] = 0
			u["keywords_temp"] = []
			u["keywords"].erase("barrier")
			u["keywords_equip"].erase("barrier")
			u["frozen"] = false
			u["stunned"] = false
	_check_winner()
	if phase != "over":
		_start_round()

func _log(line):
	log_lines.append(line)
