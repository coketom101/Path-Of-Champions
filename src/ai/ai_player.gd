extends RefCounted
# Heuristic opponent. Reads only public state and its own hand.
const Effects = preload("res://src/engine/effects.gd")
var personality = "midrange"

func _init(style = "midrange"):
	personality = style

func choose(c, p):
	if not c.choices.is_empty():
		return {"type": "choose", "player": p, "index": _pick_option(c, p, c.choices[0])}
	if c.phase == "mulligan":
		var swap = []
		for i in range(c.players[p]["hand"].size()):
			if c.card(c.players[p]["hand"][i])["cost"] > 3:
				swap.append(i)
		return {"type": "mulligan", "player": p, "indices": swap}
	if c.phase == "block" and c.stack.is_empty() and p != c.attacking_player:
		var save = _best_play(c, p)
		if save != null and save["score"] >= 4.0:
			return save["action"]
		return {"type": "block", "player": p, "blocks": _blocks(c, p)}
	var best = _best_play(c, p)
	if best != null and best["score"] > 0.0:
		return best["action"]
	if c.can_attack(p):
		var group = _attackers(c, p)
		if not group.is_empty():
			return {"type": "attack", "player": p, "attackers": group}
	return {"type": "pass", "player": p}

const HARMFUL_KEYWORDS = ["corrupted", "vulnerable"]

# Foresee and Conjure: the AI prefers the strongest card it can play next round.
func _pick_option(c, p, choice):
	var best = 0
	var best_score = -999.0
	var mana_next = min(c.MAX_GEMS, c.players[p]["gems"] + 1)
	for i in range(choice["options"].size()):
		var info = c.card(choice["options"][i])
		var score = float(info["cost"]) + (3.0 if info.get("champion", false) else 0.0)
		if info["cost"] > mana_next:
			score -= 2.0 * (info["cost"] - mana_next)
		if score > best_score:
			best = i
			best_score = score
	return best

func _value(c, u):
	var gear = 1.0 if u["equip"] != "" else 0.0
	return c.power_of(u) + c.health_of(u) + 0.5 * c.keywords_of(u).size() + gear + (3.0 if c.is_champion(u) else 0.0)

func _best_play(c, p) -> Variant:
	var best = null
	for a in c.legal_actions(p):
		if a["type"] != "play":
			continue
		var info = c.card(c.players[p]["hand"][a["index"]])
		var score = _score_play(c, p, info, a.get("target", -1))
		if best == null or score > best["score"]:
			best = {"action": a, "score": score}
	return best

func _score_play(c, p, info, target):
	match info["type"]:
		"unit":
			return 1.0 + info["cost"] + (2.0 if info.get("champion", false) else 0.0)
		"landmark":
			# Keep most board slots free for units.
			if c.players[p]["landmarks"].size() >= 2:
				return -1.0
			return 0.5 + info["cost"]
		"equipment":
			return _score_equipment(c, info, c.find_unit(target))
	# Spells are scored from their effect data, so custom spells are understood too.
	var total = -0.5 * info["cost"]
	for e in info["effects"]:
		total += _score_effect(c, p, e, target)
	return total

func _score_equipment(c, info, u):
	# Never swaps equipment: the AI only equips bare units.
	if u == null or u["equip"] != "" or c.has_kw(u, "ephemeral"):
		return -1.0
	var score = 1.0 + info["power"] + 0.8 * info["health"]
	score += info.get("keywords", []).size() + 1.5 * info.get("abilities", []).size()
	if c.is_champion(u):
		score += 1.5
	return score + 0.1 * c.power_of(u)

func _score_landmark_effect(c, p, e, target):
	var affected = [target]
	if e["target"] == "all_ally_landmarks":
		affected = c.landmark_ids(p)
	elif e["target"] == "all_enemy_landmarks":
		affected = c.landmark_ids(1 - p)
	var total = 0.0
	for uid in affected:
		var l = c.find_landmark(uid)
		if l == null:
			continue
		var mine = l["owner"] == p
		if e["op"] == "destroy_landmark":
			total += -5.0 if mine else 4.0
		elif l["countdown"] > 0:
			total += 2.5 if mine else -2.5
	return total if total != 0.0 else -1.0

# Amounts may be expressions; they are evaluated read-only (random values are ignored).
func _amount(c, p, e, target, key = "amount"):
	var v = e.get(key, 0)
	if typeof(v) == TYPE_DICTIONARY and JSON.stringify(v).contains("random"):
		return 1
	return Effects.value(c, v, {"player": p, "source": -1, "target": target})

func _score_effect(c, p, e, target, depth = 0):
	var u = c.find_unit(target)
	var mine = u != null and c.board_ids(p).has(target)
	if depth > 3:
		return 0.0
	match e["op"]:
		"repeat", "sequence":
			var inner = 0.0
			for sub in e["effects"]:
				inner += _score_effect(c, p, sub, target, depth + 1)
			return inner * (1 if e["op"] == "sequence" else min(5, _amount(c, p, e, target, "times")))
		"choose_random":
			var avg = 0.0
			for option in e["options"]:
				for sub in option:
					avg += _score_effect(c, p, sub, target, depth + 1)
			return avg / max(1, e["options"].size())
		"win_game":
			return 100.0
		"silence", "recall":
			if u == null:
				return -1.0
			if mine:
				return -2.0
			return _value(c, u) * (0.6 if e["op"] == "recall" else 0.3 * c.card(u["card"]).get("abilities", []).size() + 0.5)
		"obliterate":
			return -5.0 if (u == null or mine) else _value(c, u)
		"revive":
			return 3.0 * min(c.players[p]["dead"].size(), max(1, _amount(c, p, e, target, "count")))
		"mill":
			return 0.5 * _amount(c, p, e, target)
		"gain_spell_mana", "add_counter", "gain_gem", "refill_mana":
			return 0.5
		"advance_countdown", "destroy_landmark":
			return _score_landmark_effect(c, p, e, target)
		"damage", "drain":
			if u == null:
				return _amount(c, p, e, target) * 0.5
			if mine:
				return -5.0
			if c.has_kw(u, "barrier") or c.has_kw(u, "spellshield"):
				return -1.0
			var dealt = _amount(c, p, e, target) - (1 if c.has_kw(u, "tough") else 0)
			return _value(c, u) if dealt >= c.health_of(u) else 0.0
		"kill":
			if u == null:
				return -5.0
			if mine:
				# Sacrifice: worth it only for cheap non-champions when the rest of the card pays it back.
				return -20.0 if c.is_champion(u) else -_value(c, u) * 0.6
			return _value(c, u)
		"frostbite", "stun":
			if u == null or mine or c.phase != "block":
				return -1.0
			for a in c.attacks:
				if a["attacker"] == target:
					return c.power_of(u) + 3.0
			return -1.0
		"grant_keyword":
			if HARMFUL_KEYWORDS.has(e["keyword"]) and e.get("target", "chosen") != "chosen":
				var foes = c.board_ids(1 - p).size()
				return -1.0 if foes == 0 else (1.5 * foes if e["target"] == "all_enemies" else 2.0)
			if u != null and HARMFUL_KEYWORDS.has(e["keyword"]):
				if mine or c.has_kw(u, e["keyword"]):
					return -2.0
				# Corrupted kills a 1-health unit at the next Round Start; otherwise it is slow attrition.
				return _value(c, u) if c.health_of(u) <= 1 else 1.0 + 0.4 * _value(c, u)
			if not mine or c.phase == "main" or c.has_kw(u, e["keyword"]):
				return -1.0
			for a in c.attacks:
				if a["attacker"] == target or a["blocker"] == target:
					return 5.0
			return -1.0
		"draw":
			return 2.5 * _amount(c, p, e, target) if c.players[p]["hand"].size() < 8 else -1.0
		"buff":
			return 1.5 * c.players[p]["board"].size() - 1.0
		"rally":
			return 3.0 if not c.players[p]["attack_token"] and c.players[p]["board"].size() >= 2 else -2.0
		"summon", "create":
			return 3.0
		"conjure":
			return 2.5
		"foresee":
			return 1.0
		"reduce_cost", "buff_hand", "give_item":
			var n = Effects.hand_indices_preview(c, e.get("cards", "hand"), p)
			if e["op"] == "reduce_cost":
				return 0.8 * n * max(1, _amount(c, p, e, target))
			return 0.8 * n
		"discard":
			return -1.5 * min(c.players[p]["hand"].size(), _amount(c, p, e, target))
		"toss":
			return 0.2
		"forge":
			if u != null and not mine:
				return -1.0
			return 1.5 if u != null and u["equip"] != "" else 1.0
	return 0.5

func _blocks(c, p):
	var result = {}
	var used = []
	var incoming = 0
	for a in c.attacks:
		if a["blocker"] != -1:
			used.append(a["blocker"])
		elif c.find_unit(a["attacker"]) != null:
			incoming += c.power_of(c.find_unit(a["attacker"]))
	var danger = incoming >= c.players[p]["nexus"]
	for a in c.attacks:
		var att = c.find_unit(a["attacker"])
		if att == null or a["was_blocked"]:
			continue
		var pick = -1
		var pick_score = 0.0
		for b in c.players[p]["board"]:
			if used.has(b["uid"]) or not c.can_block(b, att):
				continue
			var kills = c.power_of(b) >= c.health_of(att)
			var survives = c.health_of(b) > c.power_of(att)
			var score = c.power_of(att) * (0.3 if personality == "aggressive" else 0.7)
			if kills:
				score += _value(c, att)
			if not survives:
				score -= _value(c, b)
			if danger:
				score += 100.0
			if score > pick_score:
				pick = b["uid"]
				pick_score = score
		if pick != -1:
			result[a["attacker"]] = pick
			used.append(pick)
	return result

func _attackers(c, p):
	var foes = c.players[1 - p]["board"]
	var group = []
	var pulled = []
	var total = 0
	for u in c.players[p]["board"]:
		if c.can_be_attacker(u):
			total += c.power_of(u)
	var all_in = total >= c.players[1 - p]["nexus"]
	for u in c.players[p]["board"]:
		if not c.can_be_attacker(u) or c.strike_power(u) <= 0:
			continue
		var entry = {"attacker": u["uid"]}
		for d in foes:
			if (c.has_kw(u, "challenger") or c.has_kw(d, "vulnerable")) and not pulled.has(d["uid"]) and c.can_be_pulled(d):
				if c.power_of(u) >= c.health_of(d) and c.health_of(u) > c.power_of(d):
					entry["challenge"] = d["uid"]
					pulled.append(d["uid"])
					break
		var risky = false
		for d in foes:
			if c.can_block(d, u) and c.power_of(d) >= c.health_of(u) and c.health_of(d) > c.power_of(u):
				risky = true
		if all_in or entry.has("challenge") or not risky or personality == "aggressive":
			group.append(entry)
	# Support helps the ally attacking to its right, so Support units go first, each before a non-Support ally.
	var helpers = group.filter(func(e): return c.has_kw(c.find_unit(e["attacker"]), "support"))
	if not helpers.is_empty() and helpers.size() < group.size():
		var others = group.filter(func(e): return not helpers.has(e))
		var ordered = []
		for i in range(max(helpers.size(), others.size())):
			if i < helpers.size():
				ordered.append(helpers[i])
			if i < others.size():
				ordered.append(others[i])
		group = ordered
	return group
