extends RefCounted
# Deterministic combat engine with no UI dependencies.
# State changes only through apply(action). Units are plain Dictionaries.
const Rng = preload("res://src/engine/rng.gd")
const Effects = preload("res://src/engine/effects.gd")
const MAX_BOARD = 6
const MAX_HAND = 10
const MAX_GEMS = 10
const MAX_SPELL_MANA = 3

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

func _init(card_db, seed_value = 1):
	db = card_db
	rng = Rng.new(seed_value)

# config: {player: {deck, nexus, powers}, enemy: {...}}
func setup(config):
	players = []
	for side in ["player", "enemy"]:
		var s = config[side]
		var deck = s["cards"].duplicate() if s.has("cards") else db.deck_list(s["deck"])
		if not s.get("no_shuffle", false):
			rng.shuffle(deck)
		players.append({"nexus": int(s.get("nexus", 20)), "max_nexus": int(s.get("nexus", 20)),
			"deck": deck, "hand": [], "board": [], "gems": 0, "mana": 0, "spell_mana": 0,
			"attack_token": false, "scout_used": false, "powers": s.get("powers", []).duplicate(),
			"counters": {}, "uses": {}, "mulligan_done": false, "decked": false})
	for p in range(2):
		for i in range(4):
			draw_card(p)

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

func board_ids(p):
	var out = []
	for u in players[p]["board"]:
		out.append(u["uid"])
	return out

func has_kw(u, kw):
	return u["keywords"].has(kw) or u["keywords_temp"].has(kw)

func is_champion(u):
	return card(u["card"]).get("champion", false)

func power_of(u):
	if u["frozen"]:
		return 0
	return max(0, u["power"] + u["power_temp"])

func health_of(u):
	return u["health"] + u["health_temp"] - u["damage"]

func can_afford(p, c):
	var pool = players[p]["mana"]
	if c["type"] == "spell":
		pool += players[p]["spell_mana"]
	return pool >= c["cost"]

func target_options(p, c):
	match c.get("target", ""):
		"any_unit":
			return board_ids(p) + board_ids(1 - p)
		"ally_unit":
			return board_ids(p)
		"enemy_unit":
			return board_ids(1 - p)
	return []

func can_play(p, hand_index):
	if phase == "over" or phase == "mulligan" or p != priority:
		return false
	if hand_index < 0 or hand_index >= players[p]["hand"].size():
		return false
	var c = card(players[p]["hand"][hand_index])
	if not can_afford(p, c):
		return false
	var quiet = phase == "main" and stack.is_empty()
	if c["type"] == "unit":
		return quiet and players[p]["board"].size() < MAX_BOARD
	if c.has("target") and target_options(p, c).is_empty():
		return false
	if c["speed"] in ["slow", "focus"]:
		return quiet
	return true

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
		if c.has("target"):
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
	if c["type"] == "spell":
		var from_bank = min(cost, pl["spell_mana"])
		pl["spell_mana"] -= from_bank
		cost -= from_bank
	pl["mana"] -= cost

func _play(p, index, target):
	if not can_play(p, index):
		return false
	var c = card(players[p]["hand"][index])
	if c.has("target") and not target_options(p, c).has(target):
		return false
	_pay(p, c)
	players[p]["hand"].remove_at(index)
	passes = 0
	_log("P%d plays %s" % [p, c["name"]])
	if c["type"] == "unit":
		var u = summon(p, c["id"])
		_queue_unit(u, "on_play", {})
		_resolve_events()
		priority = 1 - p
	elif c["speed"] in ["burst", "focus"]:
		_cast({"player": p, "card": c["id"], "target": target})
	else:
		stack.append({"player": p, "card": c["id"], "target": target})
		priority = 1 - p
	return true

func _cast(item):
	var c = card(item["card"])
	var t = item["target"]
	var u = find_unit(t)
	if c.has("target"):
		if u == null:
			_log(c["name"] + " fizzles")
			return
		if board_ids(1 - item["player"]).has(t) and has_kw(u, "spellshield"):
			_remove_kw(u, "spellshield")
			_log("SpellShield blocks " + c["name"])
			return
	var ctx = {"player": item["player"], "source": -1, "target": t}
	for e in c["effects"]:
		Effects.run(self, e, ctx)
		_check_deaths()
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
	for uid in used:
		if not has_kw(find_unit(uid), "scout"):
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
	for uid in used:
		var u = find_unit(uid)
		if u != null:
			_queue_unit(u, "on_attack", {})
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
	elif not a["was_blocked"] or has_kw(att, "overwhelm"):
		if power_of(att) <= 0:
			return
		var dealt = damage_nexus(defender, power_of(att))
		_lifesteal(att, dealt)
		_queue_unit(att, "on_nexus_strike", {})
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
		_count(_owner(source), "ally_kills", 1)
		source["kills"] += 1
		if has_kw(source, "fury"):
			source["power"] += 1
			source["health"] += 1
		_queue_unit(source, "on_kill", {})
	_after_strike(source)

func _after_strike(u):
	# Applied at the next death check, so simultaneous strikes still land.
	if has_kw(u, "ephemeral"):
		u["spent"] = true

func _lifesteal(u, dealt):
	if has_kw(u, "lifesteal") and dealt > 0:
		heal_nexus(_owner(u), dealt)

# ---------- state changes ----------
func summon(p, card_id) -> Variant:
	if players[p]["board"].size() >= MAX_BOARD:
		return null
	var c = card(card_id)
	var u = {"uid": next_uid, "owner": p, "spent": false, "card": card_id, "power": c["power"], "health": c["health"],
		"power_temp": 0, "health_temp": 0, "damage": 0, "keywords": c.get("keywords", []).duplicate(),
		"keywords_temp": [], "frozen": false, "stunned": false, "doomed": false, "kills": 0}
	next_uid += 1
	players[p]["board"].append(u)
	_queue_unit(u, "on_summon", {})
	return u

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
		_log("P%d hand full; a card is obliterated" % p)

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
		var p = _owner(u)
		_count(p, "allies_survived_damage", 1)
		var info = {"event_unit": u["uid"], "noncombat": noncombat}
		_queue_unit(u, "on_survive_damage", info)
		_fire_powers(p, "ally_survives_damage", info)
	return dealt

func damage_nexus(p, amount):
	var dealt = min(max(0, amount), players[p]["nexus"])
	players[p]["nexus"] -= dealt
	return dealt

func heal_nexus(p, amount):
	players[p]["nexus"] = min(players[p]["max_nexus"], players[p]["nexus"] + max(0, amount))

func _remove_kw(u, kw):
	u["keywords"].erase(kw)
	u["keywords_temp"].erase(kw)

func _owner(u):
	return u["owner"]

func _count(p, key, n):
	players[p]["counters"][key] = players[p]["counters"].get(key, 0) + n

func _check_deaths():
	for p in range(2):
		for u in players[p]["board"].duplicate():
			if u["doomed"] or u["spent"] or health_of(u) <= 0:
				_queue_unit(u, "on_death", {}, p)
				players[p]["board"].erase(u)
				if attacking_player != -1:
					for a in attacks:
						if a["blocker"] == u["uid"]:
							a["blocker"] = -1
				_log("%s dies" % card(u["card"])["name"])

# ---------- triggers ----------
func _queue_unit(u, trigger, info, p = -1):
	if u == null:
		return
	if p == -1:
		p = _owner(u)
	var abilities = card(u["card"]).get("abilities", [])
	for i in range(abilities.size()):
		if abilities[i]["trigger"] == trigger:
			var ctx = {"player": p, "source": u["uid"], "event_unit": u["uid"]}
			ctx.merge(info, true)
			events.append({"ability": abilities[i], "ctx": ctx, "key": "u%d:%d" % [u["uid"], i]})

func _fire_powers(p, trigger, info):
	for power_id in players[p]["powers"]:
		var abilities = db.powers[power_id]["abilities"]
		for i in range(abilities.size()):
			if abilities[i]["trigger"] == trigger:
				var ctx = {"player": p, "source": -1}
				ctx.merge(info, true)
				events.append({"ability": abilities[i], "ctx": ctx, "key": "%s:%d" % [power_id, i]})

func _resolve_events():
	if _resolving:
		return
	_resolving = true
	var steps = 0
	while not events.is_empty() and error == "":
		steps += 1
		if steps > max_effect_steps:
			fail("Effect loop: more than %d chained triggers" % max_effect_steps)
			break
		var ev = events.pop_front()
		var ability = ev["ability"]
		if not Effects.conditions_met(self, ability.get("conditions", []), ev["ctx"]):
			continue
		var uses = players[ev["ctx"]["player"]]["uses"]
		var limit = ability.get("restriction", {})
		var used = uses.get(ev["key"], {"round": 0, "game": 0})
		if limit.has("per_round") and used["round"] >= limit["per_round"]:
			continue
		if limit.has("per_game") and used["game"] >= limit["per_game"]:
			continue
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
			var rule = card(u["card"]).get("level_up", {})
			if rule.is_empty():
				continue
			var value = u["kills"] if rule["counter"] == "self_kills" else players[p]["counters"].get(rule["counter"], 0)
			if value >= rule["at_least"]:
				_level_up(u, rule["into"])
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
	_log("Game over: draw" if winner == 2 else "Game over: P%d wins" % winner)

# ---------- rounds ----------
func _start_round():
	round_num += 1
	var attacker = (round_num - 1) % 2
	passes = 0
	phase = "main"
	priority = attacker
	for p in range(2):
		var pl = players[p]
		pl["gems"] = min(MAX_GEMS, pl["gems"] + 1)
		pl["mana"] = pl["gems"]
		pl["attack_token"] = p == attacker
		pl["scout_used"] = false
		for key in pl["uses"]:
			pl["uses"][key]["round"] = 0
		for u in pl["board"]:
			if has_kw(u, "regeneration"):
				u["damage"] = 0
		draw_card(p)
	_log("--- Round %d ---" % round_num)
	for p in [attacker, 1 - attacker]:
		for u in players[p]["board"]:
			_queue_unit(u, "round_start", {})
		_fire_powers(p, "round_start", {})
	_resolve_events()

func _end_round():
	for p in range(2):
		for u in players[p]["board"]:
			_queue_unit(u, "round_end", {})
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
			u["frozen"] = false
			u["stunned"] = false
	_check_winner()
	if phase != "over":
		_start_round()

func _log(line):
	log_lines.append(line)
