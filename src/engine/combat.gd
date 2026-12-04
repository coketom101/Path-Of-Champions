extends RefCounted
# Deterministic combat engine with no UI dependencies.
# State changes only through apply(action). Units and landmarks are plain Dictionaries.
const Rng = preload("res://src/engine/rng.gd")
const Effects = preload("res://src/engine/effects.gd")
const MAX_BOARD = 6
const MAX_HAND = 10
const MAX_GEMS = 10
const MAX_SPELL_MANA = 3
const SPELL_MANA_TYPES = ["spell", "equipment"]
const DEEP_THRESHOLD = 15
const MAX_FORMS = 6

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
var error = ""
var max_effect_steps = 500
var _resolving = false
var sandbox = false      # allows "sandbox" actions (testing tools); set from the battle config

func _init(card_db, seed_value = 1):
	db = card_db
	rng = Rng.new(seed_value)

# config: {player: {deck, nexus, powers}, enemy: {...}}
func setup(config):
	players = []
	for side in ["player", "enemy"]:
		var s = config[side]
		var deck = s["cards"].duplicate() if s.has("cards") else db.deck_list(s["deck"])
		deck = _with_items(db.materialize_all(deck), s.get("items", []))
		if not s.get("no_shuffle", false):
			rng.shuffle(deck)
		players.append({"nexus": int(s.get("nexus", 20)), "max_nexus": int(s.get("max_nexus", s.get("nexus", 20))),
			"deck": deck, "hand": [], "board": [], "landmarks": [], "gems": 0, "mana": 0, "spell_mana": 0,
			"attack_token": false, "scout_used": false, "powers": s.get("powers", []).duplicate(),
			"counters": {}, "uses": {}, "equip_locked": {}, "mulligan_done": false, "decked": false, "dead": [],
			"persist": _persist(s.get("persist", {}))})
	sandbox = config.get("sandbox", false)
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
			draw_card(p)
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
	for key in ["counters", "uses"]:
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
	return u["keywords"].has(kw) or u["keywords_temp"].has(kw) or u["keywords_equip"].has(kw)

func keywords_of(u):
	var out = []
	for list_name in ["keywords", "keywords_temp", "keywords_equip"]:
		for kw in u[list_name]:
			if not out.has(kw):
				out.append(kw)
	return out

func is_champion(u):
	return card(u["card"]).get("champion", false)

func equip_bonus(u, stat):
	if u["equip"] == "":
		return 0
	return card(u["equip"]).get(stat, 0)

func power_of(u):
	if u["frozen"]:
		return 0
	return max(0, u["power"] + u["power_temp"] + equip_bonus(u, "power") + _deep_bonus(u))

func health_of(u):
	return u["health"] + u["health_temp"] + equip_bonus(u, "health") + _deep_bonus(u) - u["damage"]

# Deep: +3|+3 while its owner's deck has 15 or fewer cards.
func _deep_bonus(u):
	return 3 if has_kw(u, "deep") and players[u["owner"]]["deck"].size() <= DEEP_THRESHOLD else 0

func level_progress(p, card_id, kills = 0) -> Variant:
	var rule = card(card_id).get("level_up", {})
	if rule.is_empty():
		return null
	var value = kills if rule["counter"] == "self_kills" else players[p]["counters"].get(rule["counter"], 0)
	return {"value": value, "needed": rule["at_least"], "counter": rule["counter"], "into": rule["into"]}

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
	return target_spec(c) != ""

func target_options(p, c):
	match target_spec(c):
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
func why_not_playable(p, hand_index):
	if phase == "over":
		return "The game is over."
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
	if c["type"] in ["unit", "landmark"] and not has_room(p):
		return "Your board is full."
	if c["type"] == "equipment" and players[p]["hand"].count(id) <= players[p]["equip_locked"].get(id, 0):
		return "That equipment was already played this round."
	if needs_target(c) and target_options(p, c).is_empty():
		return "There is no valid target for %s." % c["name"]
	return ""

func can_play(p, hand_index):
	return why_not_playable(p, hand_index) == ""

func can_attack(p):
	if phase != "main" or p != priority or not stack.is_empty() or not players[p]["attack_token"]:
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
	if has_kw(attacker, "elusive") and not has_kw(blocker, "elusive"):
		return false
	if has_kw(attacker, "fearsome") and power_of(blocker) < 3:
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
	if p != priority:
		return out
	for i in range(players[p]["hand"].size()):
		if not can_play(p, i):
			continue
		var c = card(players[p]["hand"][i])
		if needs_target(c):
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
	match action.get("type", ""):
		"mulligan":
			ok = _mulligan(p, action.get("indices", []))
		"play":
			ok = _play(p, action.get("index", -1), action.get("target", -1))
		"attack":
			ok = _attack(p, action.get("attackers", []))
		"block":
			ok = _block(p, action.get("blocks", {}))
		"pass":
			ok = _pass(p)
		"sandbox":
			ok = _sandbox(p, action)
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
		draw_card(p)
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

func _play(p, index, target):
	if not can_play(p, index):
		return false
	var id = players[p]["hand"][index]
	var c = card(id)
	if needs_target(c) and not target_options(p, c).has(target):
		return false
	_pay(p, c)
	players[p]["hand"].remove_at(index)
	passes = 0
	_log("P%d: played %s" % [p, c["name"]])
	if c["type"] == "unit":
		var u = summon(p, id)
		_queue_unit(u, "on_play", {})
		_resolve_events()
		priority = 1 - p
	elif c["type"] == "landmark":
		var l = place_landmark(p, id)
		_queue_landmark(l, "on_play", {})
		_resolve_events()
		priority = 1 - p
	elif c["type"] == "equipment":
		equip(find_unit(target), id)
		_resolve_events()
		priority = 1 - p
	elif c["speed"] in ["burst", "focus"]:
		_cast({"player": p, "card": id, "target": target})
	else:
		stack.append({"player": p, "card": id, "target": target})
		priority = 1 - p
	return true

func _cast(item):
	var c = card(item["card"])
	var t = item["target"]
	if needs_target(c):
		if target_spec(c).ends_with("_unit"):
			var u = find_unit(t)
			if u == null:
				_log(c["name"] + " fizzles")
				return
			if board_ids(1 - item["player"]).has(t) and has_kw(u, "spellshield"):
				_remove_kw(u, "spellshield")
				_log("SpellShield blocks " + c["name"])
				return
			# Fated: the first time each round an ally targets it, it gets +1|+1.
			if board_ids(item["player"]).has(t) and has_kw(u, "fated") and u.get("fated_round", 0) != round_num:
				u["fated_round"] = round_num
				u["power"] += 1
				u["health"] += 1
		elif find_landmark(t) == null:
			_log(c["name"] + " fizzles")
			return
	var ctx = {"player": item["player"], "source": -1, "target": t}
	for e in c["effects"]:
		Effects.run(self, e, ctx)
		_check_deaths()
	_count(item["player"], "spells_cast", 1)
	_broadcast(item["player"], "spell_cast", {"event_card": item["card"], "event_unit": t if typeof(t) == TYPE_INT else -1})
	_resolve_events()
	_check_winner()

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
			if not (has_kw(u, "challenger") or has_kw(d, "vulnerable")):
				return false
			pulled.append(forced)
		built.append({"attacker": u["uid"], "blocker": forced, "was_blocked": forced != -1, "forced": forced != -1})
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
	for uid in used:
		_queue_unit(find_unit(uid), "on_attack", {})
		_broadcast(p, "ally_attacks", {"event_unit": uid})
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
			var back = 0 if blk == null else power_of(blk)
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
	var blk = find_unit(a["blocker"])
	if blk != null:
		var lethal = max(0, health_of(blk))
		var power = power_of(att)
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
		if power_of(att) <= 0:
			return
		var dealt = damage_nexus(defender, power_of(att))
		_lifesteal(att, dealt)
		if has_kw(att, "impact"):
			damage_nexus(defender, 1)
		_queue_unit(att, "on_nexus_strike", {})
		_count(att["owner"], "nexus_strikes", 1)
		_broadcast(att["owner"], "ally_strikes_nexus", {"event_unit": att["uid"]})
		_after_strike(att)

func _strike(source, target, amount = -1):
	if amount < 0:
		amount = power_of(source)
	if power_of(source) <= 0:
		return
	var dealt = damage_unit(target, amount, false)
	_lifesteal(source, dealt)
	_queue_unit(source, "on_strike", {})
	if health_of(target) <= 0:
		_count(source["owner"], "ally_kills", 1)
		source["kills"] += 1
		if has_kw(source, "fury"):
			source["power"] += 1
			source["health"] += 1
		_queue_unit(source, "on_kill", {})
		_broadcast(source["owner"], "ally_kills", {"event_unit": source["uid"]})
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
	var c = card(card_id)
	var u = {"uid": next_uid, "owner": p, "spent": false, "card": card_id, "power": c["power"], "health": c["health"],
		"power_temp": 0, "health_temp": 0, "damage": 0, "keywords": c.get("keywords", []).duplicate(),
		"keywords_temp": [], "keywords_equip": [], "equip": "", "equip_round": 0,
		"frozen": false, "stunned": false, "doomed": false, "kills": 0, "silenced": false}
	next_uid += 1
	players[p]["board"].append(u)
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

# Removes a unit with no Last Breath or death triggers.
func obliterate(u):
	players[u["owner"]]["board"].erase(u)
	remove_from_combat(u["uid"])
	_log("%s is obliterated" % card(u["card"])["name"])

# Becomes a different card: new base stats and keywords, buffs and damage kept.
func transform(u, into):
	var old = card(u["card"])
	var next_card = card(into)
	u["power"] += next_card.get("power", 0) - old.get("power", 0)
	u["health"] += next_card.get("health", 0) - old.get("health", 0)
	u["keywords"] = next_card.get("keywords", []).duplicate()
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

func add_to_hand(p, card_id):
	if players[p]["hand"].size() < MAX_HAND:
		players[p]["hand"].append(card_id)

func draw_card(p):
	var pl = players[p]
	if pl["deck"].is_empty():
		pl["decked"] = true
		return
	var id = pl["deck"].pop_front()
	if pl["hand"].size() < MAX_HAND:
		pl["hand"].append(id)
	else:
		_log("P%d: hand full; a card is obliterated" % p)

func damage_unit(u, amount, noncombat):
	if amount <= 0 or u["doomed"]:
		return 0
	if has_kw(u, "barrier"):
		_remove_kw(u, "barrier")
		return 0
	if has_kw(u, "tough"):
		amount -= 1
	if amount <= 0:
		return 0
	var dealt = min(amount, max(0, health_of(u)))
	u["damage"] += amount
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
	return dealt

func heal_nexus(p, amount):
	players[p]["nexus"] = min(players[p]["max_nexus"], players[p]["nexus"] + max(0, amount))

func _remove_kw(u, kw):
	u["keywords"].erase(kw)
	u["keywords_temp"].erase(kw)
	u["keywords_equip"].erase(kw)

func _count(p, key, n):
	players[p]["counters"][key] = players[p]["counters"].get(key, 0) + n

func _check_deaths():
	for p in range(2):
		for u in players[p]["board"].duplicate():
			if u["doomed"] or u["spent"] or health_of(u) <= 0:
				_queue_unit(u, "on_death", {}, p)
				players[p]["board"].erase(u)
				players[p]["dead"].append(u["card"])
				if has_kw(u, "hallowed"):
					for ally in players[p]["board"]:
						ally["power_temp"] += 1
				var dead_info = {"event_unit": -1, "event_card": u["card"], "event_keywords": keywords_of(u)}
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

# ---------- triggers ----------
# A unit triggers both its own abilities and those of its equipment.
func _queue_unit(u, trigger, info, p = -1):
	if u == null:
		return
	if p == -1:
		p = u["owner"]
	if not u.get("silenced", false):
		_queue_abilities(u["card"], trigger, info, p, u["uid"], "u%d" % u["uid"])
	if u["equip"] != "":
		_queue_abilities(u["equip"], trigger, info, p, u["uid"], "q%d:%s" % [u["uid"], u["equip"]])

func _queue_landmark(l, trigger, info):
	if l == null:
		return
	_queue_abilities(l["card"], trigger, info, l["owner"], l["uid"], "l%d" % l["uid"])

func _queue_abilities(card_id, trigger, info, p, source, key_prefix):
	var abilities = card(card_id).get("abilities", [])
	for i in range(abilities.size()):
		if abilities[i]["trigger"] == trigger:
			var ctx = {"player": p, "source": source, "event_unit": source}
			ctx.merge(info, true)
			events.append({"ability": abilities[i], "ctx": ctx, "key": "%s:%d" % [key_prefix, i], "adv_key": "%s:%d" % [card_id, i]})

# Side-wide events reach that side's units, landmarks, powers and relics.
func _broadcast(p, trigger, info):
	for u in players[p]["board"]:
		_queue_unit(u, trigger, info)
	for l in players[p]["landmarks"]:
		_queue_landmark(l, trigger, info)
	_fire_powers(p, trigger, info)

func _fire_powers(p, trigger, info):
	for power_id in players[p]["powers"]:
		var source = db.ability_source(power_id)
		if source == null:
			fail("Unknown power or relic: " + str(power_id))
			continue
		var abilities = source["abilities"]
		for i in range(abilities.size()):
			if abilities[i]["trigger"] == trigger:
				var ctx = {"player": p, "source": -1}
				ctx.merge(info, true)
				events.append({"ability": abilities[i], "ctx": ctx, "key": "%s:%d" % [power_id, i], "adv_key": "%s:%d" % [power_id, i]})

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
		for e in ability["effects"]:
			Effects.run(self, e, ev["ctx"])
			_check_deaths()
	events.clear()
	_resolving = false

func fail(message):
	error = message
	_log("ENGINE ERROR: " + message)

# Level-ups and win checks, run after every action.
func _settle():
	_check_deaths()
	_resolve_events()
	for p in range(2):
		for u in players[p]["board"]:
			# A levelled form can have its own level-up, so a champion can climb several forms at once
			# (capped, so a badly made chain that loops back cannot spin forever).
			for step in range(MAX_FORMS):
				var progress = level_progress(p, u["card"], u["kills"])
				if progress == null or progress["value"] < progress["needed"]:
					break
				_level_up(u, progress["into"])
	_resolve_events()
	_check_deaths()
	_check_winner()

func _level_up(u, into):
	var old = card(u["card"])
	var next_card = card(into)
	u["power"] += next_card["power"] - old["power"]
	u["health"] += next_card["health"] - old["health"]
	for kw in next_card.get("keywords", []):
		if not u["keywords"].has(kw):
			u["keywords"].append(kw)
	u["card"] = into
	_log("Level up: " + next_card["name"])
	_broadcast(u["owner"], "champion_levels_up", {"event_unit": u["uid"]})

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
	phase = "over"
	_log("Game over: draw" if winner == 2 else "P%d: won the game" % winner)

# ---------- rounds ----------
func _start_round():
	round_num += 1
	var attacker = (round_num - 1) % 2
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
		for u in pl["board"]:
			if has_kw(u, "regeneration"):
				u["damage"] = 0
		draw_card(p)
	# Corrupted units take 1 damage at Round Start (after healing, so Regeneration does not undo it).
	for p in range(2):
		for u in players[p]["board"].duplicate():
			if has_kw(u, "corrupted"):
				damage_unit(u, 1, true)
	_check_deaths()
	for p in [attacker, 1 - attacker]:
		for u in players[p]["board"]:
			_queue_unit(u, "round_start", {})
		for l in players[p]["landmarks"]:
			_queue_landmark(l, "round_start", {})
		_fire_powers(p, "round_start", {})
	_resolve_events()
	# Countdowns tick after Round Start abilities.
	for p in [attacker, 1 - attacker]:
		for l in players[p]["landmarks"].duplicate():
			advance_countdown(l, 1)
			_resolve_events()

func _end_round():
	for p in range(2):
		for u in players[p]["board"]:
			_queue_unit(u, "round_end", {})
		for l in players[p]["landmarks"]:
			_queue_landmark(l, "round_end", {})
		_fire_powers(p, "round_end", {})
	_resolve_events()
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
