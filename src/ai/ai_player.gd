extends RefCounted
# Opponent AI. Reads only public state and its own hand.
# Difficulty:
#   easy   - the heuristic, but it sometimes skips a play or a block (deterministic, from the battle state).
#   normal - the heuristic: scores each play from its effect data, attacks and blocks by simple trades.
#   hard   - look-ahead: tries its best plays, attacks and blocks on a copy of the battle (Combat.clone) and
#            keeps the one that leaves the best position. The copy is judged only on public things (boards,
#            Nexus, hand sizes); the opponent's answers in the copy are limited to blocks from the visible board.
const Effects = preload("res://src/engine/effects.gd")
const DIFFICULTIES = ["easy", "normal", "hard"]
const LOOKAHEAD_CANDIDATES = 6
var personality = "midrange"
var difficulty = "normal"
var lookahead_runs = 0   # how many copies were played out (tests, tuning)

func _init(style = "midrange", level = "normal"):
	personality = style
	difficulty = level if DIFFICULTIES.has(level) else "normal"

func choose(c, p):
	if not c.choices.is_empty():
		return {"type": "choose", "player": p, "index": _pick_option(c, p, c.choices[0])}
	if difficulty == "hard" and c.phase != "mulligan":
		var deep = _choose_hard(c, p)
		if deep != null:
			return deep
		if not (c.phase == "block" and c.stack.is_empty() and p != c.attacking_player):
			# The look-ahead found no attack worth making; still develop the board by the heuristic.
			var dev = _best_play(c, p)
			if dev != null and dev["score"] > 0.0:
				return dev["action"]
			return {"type": "pass", "player": p}
	if difficulty == "easy" and c.phase != "mulligan" and _slip(c, 3):
		if c.phase == "block" and c.stack.is_empty() and p != c.attacking_player:
			return {"type": "block", "player": p, "blocks": {}}
		return {"type": "pass", "player": p}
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

# Easy mode mistakes: about 1 in `every` decisions, chosen from the battle state so replays repeat them.
func _slip(c, every):
	return (c.history.size() * 7 + c.round_num * 13) % every == 0

# ---------- look-ahead (hard) ----------
# Position value for player p, from public information only.
func evaluate(c, p):
	if c.phase == "over":
		return 1000.0 if c.winner == p else (-1000.0 if c.winner == 1 - p else -500.0)
	var me = c.players[p]
	var foe = c.players[1 - p]
	var score = 0.0
	for u in me["board"]:
		score += _value(c, u)
	for u in foe["board"]:
		score -= _value(c, u)
	score += 1.5 * (me["landmarks"].size() - foe["landmarks"].size())
	score += _nexus_value(me["nexus"]) - _nexus_value(foe["nexus"])
	score += 0.7 * (me["hand"].size() - foe["hand"].size())
	return score

# Nexus health is worth more as it runs low.
static func _nexus_value(n):
	return 0.8 * n - (4.0 if n <= 5 else 0.0) - (6.0 if n <= 2 else 0.0)

# Plays `action` on a copy and lets it settle: spells resolve, the opponent blocks from its visible board,
# combat finishes. Returns the copy, or null if the action is not legal.
func _simulate(c, p, action) -> Variant:
	var s = c.clone()
	lookahead_runs += 1
	if not s.apply(action):
		return null
	var guard = 0
	while s.phase != "over" and guard < 40:
		guard += 1
		if not s.choices.is_empty():
			s.apply({"type": "choose", "player": s.choices[0]["player"], "index": _pick_option(s, s.choices[0]["player"], s.choices[0])})
			continue
		if s.stack.is_empty() and s.attacks.is_empty():
			break
		if s.phase == "block" and s.stack.is_empty() and s.priority != s.attacking_player:
			var defender = s.priority
			if not s.apply({"type": "block", "player": defender, "blocks": _blocks(s, defender)}):
				break
			continue
		if not s.apply({"type": "pass", "player": s.priority}):
			break
	return s

func _choose_hard(c, p) -> Variant:
	var base = evaluate(c, p)
	var options = []
	# The best few plays by the heuristic, each tried on a copy.
	var plays = []
	for a in c.legal_actions(p):
		if a["type"] != "play":
			continue
		var info = c.card(c.players[p]["hand"][a["index"]])
		plays.append({"action": a, "h": _score_play(c, p, info, a.get("target", -1), a.get("targets", []))})
	plays.sort_custom(func(x, y): return x["h"] > y["h"])
	for entry in plays.slice(0, LOOKAHEAD_CANDIDATES):
		if entry["h"] < -2.0:
			continue
		var s = _simulate(c, p, entry["action"])
		if s != null:
			# The look-ahead sees what happens now; a little of the heuristic keeps longer-term value (champions, draws).
			options.append({"action": entry["action"], "score": evaluate(s, p) - base + 0.25 * entry["h"]})
	var blocking = c.phase == "block" and c.stack.is_empty() and p != c.attacking_player
	if blocking:
		for blocks in _block_options(c, p):
			var action = {"type": "block", "player": p, "blocks": blocks}
			var s = _simulate(c, p, action)
			if s != null:
				options.append({"action": action, "score": evaluate(s, p) - base, "block": true})
	elif c.can_attack(p) and c.stack.is_empty():
		for group in _attack_options(c, p):
			var action = {"type": "attack", "player": p, "attackers": group}
			var s = _simulate(c, p, action)
			if s != null:
				options.append({"action": action, "score": evaluate(s, p) - base + 0.3, "attack": true})
	var best = null
	for o in options:
		if best == null or o["score"] > best["score"]:
			best = o
	if blocking:
		# A block must be declared; keep the best block unless a play is clearly better first.
		var block_best = null
		for o in options:
			if o.get("block", false) and (block_best == null or o["score"] > block_best["score"]):
				block_best = o
		if best != null and not best.get("block", false) and block_best != null and best["score"] < block_best["score"] + 2.0:
			best = block_best
		return best["action"] if best != null else null
	if best == null or best["score"] <= 0.25:
		return null   # nothing beats waiting; the normal rules decide between passing and attacking
	return best["action"]

# Attack groups worth trying: the heuristic group, everyone who can attack, and the safe attackers only.
func _attack_options(c, p):
	var out = []
	var seen = {}
	var heuristic = _attackers(c, p)
	var everyone = []
	var safe = []
	for u in c.players[p]["board"]:
		if not c.can_be_attacker(u) or c.strike_power(u) <= 0:
			continue
		everyone.append({"attacker": u["uid"]})
		var risky = false
		for d in c.players[1 - p]["board"]:
			if c.can_block(d, u) and c.power_of(d) >= c.health_of(u):
				risky = true
		if not risky:
			safe.append({"attacker": u["uid"]})
	for group in [heuristic, everyone, safe]:
		var key = JSON.stringify(group)
		if not group.is_empty() and not seen.has(key):
			seen[key] = true
			out.append(group)
	return out

# Block sets worth trying: the heuristic, no blocks, and blocking the biggest attacker with the sturdiest unit.
func _block_options(c, p):
	var out = [_blocks(c, p), {}]
	var biggest = null
	for a in c.attacks:
		var att = c.find_unit(a["attacker"])
		if att != null and not a["was_blocked"] and a["blocker"] == -1 and (biggest == null or c.power_of(att) > c.power_of(biggest)):
			biggest = att
	if biggest != null:
		var wall = null
		for b in c.players[p]["board"]:
			if c.can_block(b, biggest) and (wall == null or c.health_of(b) > c.health_of(wall)):
				wall = b
		if wall != null:
			out.append({biggest["uid"]: wall["uid"]})
	return out

# Foresee and Conjure: the AI prefers the strongest card it can play next round.
# Level-up paths: the form that suits its style best (hard: the form that leaves the best position).
func _pick_option(c, p, choice):
	if choice.get("kind", "") == "path":
		return _pick_path(c, p, choice)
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

# How much the AI likes a champion form, from its card data, so custom champions work too.
func path_score(c, card_id):
	var info = c.card(card_id)
	var pw = float(info.get("power", 0))
	var hp = float(info.get("health", 0))
	var score = pw + hp + 1.2 * info.get("keywords", []).size() + 2.0 * info.get("abilities", []).size()
	match personality:
		"aggressive":
			score += 0.6 * pw
		"defensive":
			score += 0.6 * hp
		"control", "combo":
			score += 1.0 * info.get("abilities", []).size()
	# A form that can level up again keeps more upside.
	if info.has("level_up") or info.has("level_paths"):
		score += 1.0
	return score

func _pick_path(c, p, choice):
	var best = 0
	var best_score = -INF
	for i in range(choice["options"].size()):
		var score = path_score(c, choice["options"][i])
		if difficulty == "hard":
			# Try the level-up on a copy and judge the board it leaves (public information only).
			var s = c.clone()
			lookahead_runs += 1
			if s.apply({"type": "choose", "player": p, "index": i}):
				score += evaluate(s, p)
		if score > best_score:
			best = i
			best_score = score
	return best

func _value(c, u):
	var gear = 1.0 if u["equip"] != "" else 0.0
	return c.power_of(u) + c.health_of(u) + _keyword_value(c, u) + gear + (3.0 if c.is_champion(u) else 0.0)

# Keywords are worth their keywords.json "ai_value" (default 0.5), once per stack for stacking keywords;
# curses (negative values) lower a unit's worth.
static func _keyword_value(c, u):
	var total = 0.0
	for kw in c.keywords_of(u):
		var w = float(c.db.keywords.get(kw, {}).get("ai_value", 0.5))
		total += w * (c.stacks_of(u, kw) if c.is_stacking(kw) else 1)
	return total

static func _harmful(c, kw):
	return HARMFUL_KEYWORDS.has(kw) or c.db.keywords.get(kw, {}).get("harmful", false)

# Targets that are your own side (for effects whose target is a group rather than the chosen unit).
const ALLY_SPECS = ["self", "all_allies", "other_allies", "random_ally", "ally_champions", "strongest_ally", "weakest_ally", "all_equipped_allies", "attacking_allies"]
const ENEMY_SPECS = ["all_enemies", "random_enemy", "strongest_enemy", "weakest_enemy", "frostbitten_enemies", "stunned_enemies", "corrupted_enemies"]
const MULTI_PICKS = {"chosen": 0, "chosen2": 1, "chosen3": 2, "all_chosen": -1}

func _best_play(c, p) -> Variant:
	var best = null
	for a in c.legal_actions(p):
		if a["type"] != "play":
			continue
		var info = c.card(c.players[p]["hand"][a["index"]])
		var score = _score_play(c, p, info, a.get("target", -1), a.get("targets", []))
		if best == null or score > best["score"]:
			best = {"action": a, "score": score}
	return best

func _score_play(c, p, info, target, targets = []):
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
		if targets.size() > 1 and e.get("target", "") in MULTI_PICKS:
			# each pick of a multi-target spell is scored as if it were the only target
			var one = e.duplicate()
			one["target"] = "chosen"
			var at = MULTI_PICKS[e["target"]]
			for t in (targets if at == -1 else ([targets[at]] if at < targets.size() else [])):
				total += _score_effect(c, p, one, t)
		else:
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
	var n = Effects.value(c, v, {"player": p, "source": -1, "target": target})
	# Power Fantasy scales damage and healing sizes (public information)
	return c.effect_amount(p, n) if key == "amount" and Effects.SCALED_OPS.has(e.get("op", "")) else n

# Recalling your own unit pays off when it has a When summoned or Play effect to use again and you can afford to replay it.
func _worth_replaying(c, p, u):
	var card = c.card(u["card"])
	var replay = card.get("abilities", []).any(func(a): return a.get("trigger", "") in ["on_summon", "on_play"])
	return replay and c.players[p]["mana"] >= card.get("cost", 0)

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
				return 1.5 if e["op"] == "recall" and _worth_replaying(c, p, u) else -2.0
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
		"add_stacks":
			var w = float(c.db.keywords.get(e.get("keyword", ""), {}).get("ai_value", 0.5)) * _amount(c, p, e, target)
			var spec = e.get("target", "chosen")
			if u != null:
				return w if mine else -w
			if ALLY_SPECS.has(spec):
				return w * (c.players[p]["board"].size() if spec in ["all_allies", "other_allies", "all_equipped_allies"] else 1) if not c.players[p]["board"].is_empty() else -1.0
			if ENEMY_SPECS.has(spec):
				return -w * (c.players[1 - p]["board"].size() if spec == "all_enemies" else 1) if not c.players[1 - p]["board"].is_empty() else -1.0
			return 0.0
		"spend_stacks":
			var spent = 0.0
			for sub in e.get("effects", []):
				spent += _score_effect(c, p, sub, target, depth + 1)
			return spent
		"cleanse":
			if u == null or not mine:
				return -1.0
			var bad = 1.0 if (u["frozen"] or u["stunned"]) else 0.0
			for kw in c.keywords_of(u):
				if _harmful(c, kw):
					bad += 1.5 * (c.stacks_of(u, kw) if c.is_stacking(kw) else 1)
			return bad if bad > 0.0 else -1.0
		"summon_copy":
			return 2.0 if c.has_room(p) else -1.0
		"inherit":
			return 1.5
		"steal_unit":
			if u == null or mine or not c.has_room(p):
				return -5.0
			return 1.8 * _value(c, u)
		"steal_card":
			var zone = c.players[1 - p]["hand" if e.get("from", "deck") == "hand" else "deck"]
			return 2.5 * min(zone.size(), max(1, _amount(c, p, e, target))) if c.players[p]["hand"].size() < 9 else -1.0
		"recruit":
			for id in c.players[p]["deck"]:
				if c.card(id)["type"] == "unit":
					return 3.0 * max(1, _amount(c, p, e, target, "count")) if c.has_room(p) else -1.0
			return 0.0
		"volley":
			if not c.has_room(p):
				return -1.0
			var blades = min(c.MAX_BOARD - c.players[p]["board"].size() - c.players[p]["landmarks"].size(), max(1, _amount(c, p, e, target, "count")))
			return 1.5 * blades + (2.0 if c.attacking_player == -1 and c.phase == "main" else 0.0)
		"grant_keyword":
			if c.is_stacking(e["keyword"]):
				return _score_effect(c, p, {"op": "add_stacks", "target": e.get("target", "chosen"), "keyword": e["keyword"], "amount": e.get("amount", 1)}, target, depth + 1)
			if _harmful(c, e["keyword"]) and e.get("target", "chosen") != "chosen":
				var foes = c.board_ids(1 - p).size()
				return -1.0 if foes == 0 else (1.5 * foes if e["target"] == "all_enemies" else 2.0)
			if u != null and _harmful(c, e["keyword"]):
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
