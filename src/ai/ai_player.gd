extends RefCounted
# Heuristic opponent. Reads only public state and its own hand.
var personality = "midrange"

func _init(style = "midrange"):
	personality = style

func choose(c, p):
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

func _value(c, u):
	return c.power_of(u) + c.health_of(u) + 0.5 * u["keywords"].size() + (3.0 if c.is_champion(u) else 0.0)

func _best_play(c, p) -> Variant:
	var best = null
	for a in c.legal_actions(p):
		if a["type"] != "play":
			continue
		var card = c.card(c.players[p]["hand"][a["index"]])
		var score = 0.0
		if card["type"] == "unit":
			score = 1.0 + card["cost"] + (2.0 if card.get("champion", false) else 0.0)
		else:
			# Scored from effect data, so custom spells are understood too.
			for e in card["effects"]:
				score += _score_effect(c, p, e, a.get("target", -1))
			score -= card["cost"] * 0.5
		if best == null or score > best["score"]:
			best = {"action": a, "score": score}
	return best

func _score_effect(c, p, e, target):
	var u = c.find_unit(target)
	var mine = u != null and c.board_ids(p).has(target)
	match e["op"]:
		"damage", "drain":
			if u == null:
				return e.get("amount", 0) * 0.5
			if mine:
				return -5.0
			if c.has_kw(u, "barrier") or c.has_kw(u, "spellshield"):
				return -1.0
			var dealt = e["amount"] - (1 if c.has_kw(u, "tough") else 0)
			return _value(c, u) if dealt >= c.health_of(u) else 0.0
		"kill":
			return -5.0 if (u == null or mine) else _value(c, u)
		"frostbite", "stun":
			if u == null or mine or c.phase != "block":
				return -1.0
			for a in c.attacks:
				if a["attacker"] == target:
					return c.power_of(u) + 3.0
			return -1.0
		"grant_keyword":
			if not mine or c.phase == "main" or c.has_kw(u, e["keyword"]):
				return -1.0
			for a in c.attacks:
				if a["attacker"] == target or a["blocker"] == target:
					return 5.0
			return -1.0
		"draw":
			return 2.5 * e["amount"] if c.players[p]["hand"].size() < 8 else -1.0
		"buff":
			return 1.5 * c.players[p]["board"].size() - 1.0
		"rally":
			return 3.0 if not c.players[p]["attack_token"] and c.players[p]["board"].size() >= 2 else -2.0
		"summon", "create":
			return 3.0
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
		if not c.can_be_attacker(u) or c.power_of(u) <= 0:
			continue
		var entry = {"attacker": u["uid"]}
		for d in foes:
			if (c.has_kw(u, "challenger") or c.has_kw(d, "vulnerable")) and not pulled.has(d["uid"]):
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
	return group
