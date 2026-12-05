extends RefCounted
# Opponent AI. Reads only public state and its own cards (hand and deck list, never the deck order or the
# opponent's hand or deck). Every judgement comes from card and effect data, so custom content is understood.
#
# Difficulty:
#   easy   - the heuristic, but it sometimes skips a play or a block (deterministic, from the battle state).
#   normal - scores each play from its effect data (generic target and effect evaluation), attacks and blocks by
#            predicted trades (ai_combat_math.gd: Quick Attack, Barrier, Overwhelm, Tough...), and checks combat
#            tricks and answers to enemy spells on a copy of the battle against simply passing.
#   hard   - look-ahead on Combat.clone() for every decision: its best plays (and a play followed by an attack),
#            attacks judged against the defender's best block plans, block plans, tricks and answers. The copies
#            are judged only on public things; the opponent in a copy blocks from its visible board and passes.
#
# Personalities (ai_personality.gd) weight the same evaluation: aggressive, defensive, control, combo, midrange,
# landmark, equipment, champion, boss (adapts to the damage race and its deck) and auto (reads its own deck).
# The evaluation also counts champion level-up progress and alternative wins (ai_goals.gd: win_game effects).
const Effects = preload("res://src/engine/effects.gd")
const Personality = preload("res://src/ai/ai_personality.gd")
const CMath = preload("res://src/ai/ai_combat_math.gd")
const Goals = preload("res://src/ai/ai_goals.gd")
const DIFFICULTIES = ["easy", "normal", "hard"]
const LOOKAHEAD_CANDIDATES = 6
const REACTION_CANDIDATES = {"normal": 3, "hard": 6}
var personality = "midrange"
var difficulty = "normal"
var tuning = {}
var lookahead_runs = 0   # how many copies were played out (tests, tuning)
var deck_style = ""      # archetype read from its own deck (auto and boss)
var _w = {}              # the weights in use for this decision

func _init(style = "midrange", level = "normal", extra_weights = {}):
	personality = style if Personality.STYLES.has(style) else "midrange"
	difficulty = level if DIFFICULTIES.has(level) else "normal"
	tuning = extra_weights if typeof(extra_weights) == TYPE_DICTIONARY else {}
	_w = Personality.weights(personality, tuning)

func weights():
	return _w

func choose(c, p):
	_prepare(c, p)
	if not c.choices.is_empty():
		return {"type": "choose", "player": p, "index": _pick_option(c, p, c.choices[0])}
	if c.phase == "mulligan":
		return {"type": "mulligan", "player": p, "indices": _mulligan(c, p)}
	if difficulty == "easy" and _slip(c, 3):
		# A slip on defence is a sloppy block (only blocks its blocker survives), never a free hit for the player:
		# an AI that lets every attack through feels broken (Thomas, 0.35 playtest).
		if _defending(c, p):
			return {"type": "block", "player": p, "blocks": _block_plan(c, p, "safe")}
		return {"type": "pass", "player": p}
	if difficulty == "hard":
		var deep = _choose_hard(c, p)
		if deep != null:
			return deep
	return _choose_normal(c, p)

static func _defending(c, p):
	return c.phase == "block" and c.stack.is_empty() and p != c.attacking_player

static func _reactive(c):
	return not c.stack.is_empty() or c.phase == "combat_response"

func _choose_normal(c, p):
	if _defending(c, p):
		var save = _best_play(c, p)
		if save != null and save["score"] >= 4.0:
			return save["action"]
		return {"type": "block", "player": p, "blocks": _blocks(c, p)}
	if _reactive(c) and difficulty != "easy":
		var answer = _best_reaction(c, p, REACTION_CANDIDATES["normal"])
		return answer if answer != null else {"type": "pass", "player": p}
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

# ---------- personality ----------
# Sets the weights for this decision. auto and boss read their own deck once; boss also adapts to the race.
func _prepare(c, p):
	if personality != "auto" and personality != "boss":
		_w = _deck_clock(c, p, Personality.weights(personality, tuning))
		return
	if deck_style == "":
		deck_style = read_deck_style(c, p)
	var w = Personality.weights(deck_style, {})
	if personality == "boss":
		w = Personality.blend(w, Personality.weights("boss", {}), 0.5)
		var race = race_turns(c, p)
		if race[0] + 1 <= race[1]:
			w = Personality.blend(w, Personality.weights("aggressive", {}), 0.5)   # it wins the race: press
		elif race[1] < race[0]:
			w = Personality.blend(w, Personality.weights("defensive", {}), 0.5)    # it loses the race: wall up
		if c.players[p]["nexus"] * 2 <= c.players[p]["max_nexus"]:
			w["aggression"] = float(w["aggression"]) * 1.2                          # wounded bosses get desperate
	for k in tuning:
		if w.has(k) and (typeof(tuning[k]) == TYPE_INT or typeof(tuning[k]) == TYPE_FLOAT):
			w[k] = float(tuning[k])
	_w = _deck_clock(c, p, w)

# Deck exhaustion: a side whose deck is running out must win soon (press harder); against a side that is
# running out, it pays to stall (guard the Nexus instead). Deck sizes are public.
static func _deck_clock(c, p, w):
	var mine = c.players[p]["deck"].size()
	var theirs = c.players[1 - p]["deck"].size()
	if mine < 10 and mine + 3 <= theirs:
		w["aggression"] = float(w["aggression"]) * (1.0 + 0.08 * (10 - mine))
		w["chump"] = float(w["chump"]) * 0.8
		# Its deck runs out before its attackers can finish the enemy: everything goes into the race.
		if race_turns(c, p)[0] >= mine:
			w["aggression"] = float(w["aggression"]) * 1.5
			w["safety"] = float(w["safety"]) * 0.7
	elif theirs < 10 and theirs + 3 <= mine:
		w["safety"] = float(w["safety"]) * (1.0 + 0.06 * (10 - theirs))
		w["aggression"] = float(w["aggression"]) * 0.85
	return w

# Which archetype its own cards show (deck list, hand and board; never the deck order).
static func read_deck_style(c, p):
	var me = c.players[p]
	var ids = me["deck"] + me["hand"] + me["dead"]
	for u in me["board"]:
		ids.append(u["card"])
	for l in me["landmarks"]:
		ids.append(l["card"])
	var n = max(1, ids.size())
	var counts = {"landmark": 0, "equipment": 0, "spell": 0, "champion": 0, "combo_ops": 0}
	var unit_cost = 0
	var units = 0
	for id in ids:
		if not c.db.cards.has(id):
			continue
		var info = c.card(id)
		match info["type"]:
			"landmark": counts["landmark"] += 1
			"equipment": counts["equipment"] += 1
			"spell":
				counts["spell"] += 1
				var text = JSON.stringify(info.get("effects", []))
				for op in ["\"draw\"", "\"gain_spell_mana\"", "\"copy_spell\"", "\"copy_to_hand\"", "\"foresee\"", "\"conjure\""]:
					if text.contains(op):
						counts["combo_ops"] += 1
			"unit":
				units += 1
				unit_cost += int(info["cost"])
		if info.get("champion", false):
			counts["champion"] += 1
	if counts["landmark"] >= 4 or counts["landmark"] * 8 >= n:
		return "landmark"
	if counts["equipment"] >= 4 or counts["equipment"] * 8 >= n:
		return "equipment"
	if counts["spell"] * 100 >= n * 45:
		return "combo" if counts["combo_ops"] >= 4 else "control"
	if counts["champion"] >= 4:
		return "champion"
	if units > 0 and float(unit_cost) / units <= 2.6:
		return "aggressive"
	return "midrange"

# Rounds each side needs to finish the other with the power on board now: [p's clock, the enemy's clock].
static func race_turns(c, p):
	var out = []
	for side in [p, 1 - p]:
		var power = 0
		for u in c.players[side]["board"]:
			if not c.has_kw(u, "immobile"):
				power += c.strike_power(u)
		var target = c.players[1 - side]["nexus"]
		out.append(99 if power <= 0 else int(ceil(float(target) / power)))
	return out

# ---------- position value (public information only) ----------
func evaluate(c, p):
	if c.phase == "over":
		return 1000.0 if c.winner == p else (-1000.0 if c.winner == 1 - p else -500.0)
	var w = _w
	var me = c.players[p]
	var foe = c.players[1 - p]
	var score = 0.0
	for u in me["board"]:
		score += _value(c, u) * float(w["board"]) + 5.0 * float(w["champion"]) * Goals.level_fraction(c, u)
	for u in foe["board"]:
		score -= _value(c, u) * (0.6 + 0.4 * float(w["safety"])) + 4.0 * Goals.level_fraction(c, u)
	for l in me["landmarks"]:
		score += _landmark_value(c, l) * float(w["landmark"])
	for l in foe["landmarks"]:
		score -= _landmark_value(c, l)
	score += float(w["safety"]) * _nexus_value(me["nexus"]) - float(w["aggression"]) * _nexus_value(foe["nexus"])
	score += 0.7 * float(w["cards"]) * me["hand"].size() - 0.7 * foe["hand"].size()
	score += 0.3 * float(w["spells"]) * me["spell_mana"]
	# Alternative wins: progress toward its own win_game effects (the enemy's are judged without its hand).
	score += 25.0 * pow(Goals.win_progress(c, p), 2) - 25.0 * pow(_public_win_progress(c, 1 - p), 2)
	# Deck exhaustion: a side that cannot draw loses.
	score += _deck_pressure(foe["deck"].size()) - _deck_pressure(me["deck"].size())
	# Lethal threats on the board.
	if potential_damage(c, 1 - p) >= me["nexus"]:
		score -= 10.0 * float(w["safety"])
	if potential_damage(c, p) >= foe["nexus"]:
		score += 5.0 * float(w["aggression"])
	score += _reserve_value(c, p)
	return score

static func _deck_pressure(n):
	if n > 10:
		return 0.0
	return 0.3 * (10 - n) + (1.5 * (6 - n) if n <= 5 else 0.0)

# The enemy's alternative win progress, read without its hidden hand.
static func _public_win_progress(c, side):
	var hand = c.players[side]["hand"]
	c.players[side]["hand"] = []
	var out = Goals.win_progress(c, side)
	c.players[side]["hand"] = hand
	return out

# Keeping mana open is worth a little when it holds a Fast or Burst spell it can still cast (own hand only).
func _reserve_value(c, p):
	var me = c.players[p]
	if c.phase == "over" or me["hand"].is_empty():
		return 0.0
	var pool = me["mana"] + me["spell_mana"]
	for id in me["hand"]:
		var info = c.card(id)
		if info["type"] == "spell" and info.get("speed", "slow") in ["fast", "burst"] and int(info["cost"]) <= pool:
			return 0.6 * float(_w["hold"])
	return 0.0

# Nexus health is worth more as it runs low: points above 12 count 0.5, 6-12 count 0.8, the last 5 count 1.2,
# with extra steps at 5 and 2 (one good attack from death).
static func _nexus_value(n):
	var v = 0.5 * max(0, n - 12) + 0.8 * clamp(n - 5, 0, 7) + 1.2 * clamp(n, 0, 5)
	return v - (4.0 if n <= 5 else 0.0) - (6.0 if n <= 2 else 0.0)

# Damage side `att_side` could deal to the other Nexus next attack with its board as it is (public).
# The defender is assumed to block the biggest blockable attackers, one blocker each.
static func potential_damage(c, att_side):
	var hits = []
	var elusive_hits = 0
	for u in c.players[att_side]["board"]:
		if c.has_kw(u, "immobile"):
			continue
		var dmg = CMath.unblocked_damage(c, u)
		if dmg <= 0:
			continue
		if c.has_kw(u, "elusive"):
			elusive_hits += dmg
		else:
			hits.append(dmg)
	var blockers = 0
	var elusive_blockers = 0
	for b in c.players[1 - att_side]["board"]:
		if b["stunned"] or c.has_kw(b, "immobile") or c.has_kw(b, "cant_block"):
			continue
		blockers += 1
		if c.has_kw(b, "elusive") or c.has_kw(b, "spirit"):
			elusive_blockers += 1
	hits.sort()
	hits.reverse()
	var total = 0
	for i in range(hits.size()):
		if i >= blockers:
			total += hits[i]
	if elusive_blockers == 0:
		total += elusive_hits
	return total

func _value(c, u):
	var power = float(c.strike_power(u)) if not u["frozen"] else 0.5 * float(u["power"])
	var v = 0.9 * power + 0.8 * max(0, c.health_of(u)) + _keyword_value(c, u)
	if not u.get("silenced", false):
		v += _recurring_abilities(c.card(u["card"]))
	if u["equip"] != "":
		v += 1.0 * float(_w.get("equipment", 1.0))
	if c.is_champion(u):
		v += 3.0 * float(_w.get("champion", 1.0))
	if c.has_kw(u, "ephemeral") or u["doomed"]:
		v *= 0.4
	return v

# Abilities that keep giving value while the unit lives (not its one-time Play/Summon effects).
static func _recurring_abilities(info):
	var n = 0.0
	for ab in info.get("abilities", []):
		if not ab.get("trigger", "") in ["on_summon", "on_play", "game_start"]:
			n += 1.0
	return n

func _landmark_value(c, l):
	var info = c.card(l["card"])
	var v = 1.5 + 0.8 * _recurring_abilities(info)
	if l["countdown"] > 0:
		v += 3.0 / max(1, l["countdown"])
	return v

# Keywords are worth their keywords.json "ai_value" (or the built-in combat table), once per stack for
# stacking keywords; curses (negative values) lower a unit's worth.
static func _keyword_value(c, u):
	var total = 0.0
	for kw in c.keywords_of(u):
		var w = CMath.keyword_worth(c, kw)
		total += w * (c.stacks_of(u, kw) if c.is_stacking(kw) else 1)
	return total

static func _harmful(c, kw):
	return HARMFUL_KEYWORDS.has(kw) or c.db.keywords.get(kw, {}).get("harmful", false) or CMath.keyword_worth(c, kw) < 0.0

# What a unit card is worth on side p's board, from its card data (for plays, summons, transforms).
func _card_unit_value(c, p, card_id):
	if not c.db.cards.has(card_id):
		return 0.0
	var info = c.card(card_id)
	if info.get("type", "") != "unit":
		return 0.5 + float(info.get("cost", 0)) * 0.5
	var stats = c.shown_stats(p, card_id)
	var mods = c.db.mods_of(card_id)
	var v = 0.9 * (stats[0] + mods["p"]) + 0.8 * (stats[1] + mods["h"])
	for kw in info.get("keywords", []):
		v += CMath.keyword_worth(c, kw)
	v += _recurring_abilities(info)
	if info.get("champion", false):
		v += 3.0 * float(_w["champion"])
	if info.get("keywords", []).has("ephemeral"):
		v *= 0.5
	return v

# ---------- look-ahead (hard; normal uses it for combat tricks and answers) ----------
# Plays `action` on a copy and lets it settle: spells resolve, the opponent blocks from its visible board,
# combat finishes. Returns the copy, or null if the action is not legal.
func _simulate(c, p, action) -> Variant:
	var s = _copy(c)
	if not s.apply(action):
		return null
	_run_out(s)
	return s

# A copy whose random numbers come from another stream, so look-ahead never peeks at real future rolls.
func _copy(c):
	var s = c.clone()
	s.rng.state = (c.rng.state * 48271 + 7) & 0x7fffffff
	lookahead_runs += 1
	return s

func _run_out(s):
	var guard = 0
	while s.phase != "over" and guard < 40:
		guard += 1
		if not s.choices.is_empty():
			var who = s.choices[0]["player"]
			s.apply({"type": "choose", "player": who, "index": _pick_option(s, who, s.choices[0], false)})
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

func _choose_hard(c, p) -> Variant:
	if _defending(c, p):
		return _hard_defend(c, p)
	if _reactive(c):
		var answer = _best_reaction(c, p, REACTION_CANDIDATES["hard"])
		return answer if answer != null else {"type": "pass", "player": p}
	if c.phase != "main" or c.priority != p:
		return null
	return _hard_main(c, p)

# The best few plays by the heuristic: [{action, h}], best first.
func _top_plays(c, p, n):
	var plays = []
	for a in c.legal_actions(p):
		if a["type"] != "play":
			continue
		var info = c.card(c.players[p]["hand"][a["index"]])
		plays.append({"action": a, "h": _score_play(c, p, info, a.get("target", -1), a.get("targets", [])), "type": info["type"]})
	plays.sort_custom(func(x, y): return x["h"] > y["h"])
	return plays.slice(0, n)

func _hard_main(c, p):
	var base = evaluate(c, p)
	var options = []
	var can_attack = c.can_attack(p)
	var followups = 0
	for entry in _top_plays(c, p, LOOKAHEAD_CANDIDATES):
		if entry["h"] < -2.0:
			continue
		var s = _simulate(c, p, entry["action"])
		if s == null:
			continue
		# The look-ahead sees what happens now; a little of the heuristic keeps longer-term value (champions, draws).
		var score = evaluate(s, p) - base + 0.25 * entry["h"]
		# Set up an attack: play, the opponent passes (it may not; a small discount), then the best attack.
		if can_attack and followups < 2 and s.phase == "main" and s.priority == 1 - p and s.stack.is_empty():
			followups += 1
			var s2 = _copy(s)
			if s2.apply({"type": "pass", "player": 1 - p}) and s2.can_attack(p):
				var group = _attackers(s2, p)
				var v = null if group.is_empty() else _attack_value(s2, p, group, 2)
				if v != null:
					score = max(score, v - base + 0.25 * entry["h"] - 0.5)
		options.append({"action": entry["action"], "score": score})
	if can_attack:
		var att = _best_attack(c, p)
		if att != null:
			options.append({"action": att["action"], "score": att["value"] - base + 0.3 * float(_w["aggression"])})
	var best = null
	for o in options:
		if best == null or o["score"] > best["score"]:
			best = o
	if best == null or best["score"] <= 0.25:
		return {"type": "pass", "player": p}
	return best["action"]

# Attack groups judged against the defender's block plans: [{action, value}] best, or null.
func _best_attack(c, p) -> Variant:
	var best = null
	for group in _attack_options(c, p):
		var v = _attack_value(c, p, group)
		if v == null:
			continue
		if best == null or v > best["value"]:
			best = {"action": {"type": "attack", "player": p, "attackers": group}, "value": v}
	return best

# Value of attacking with `group`: mostly the defender's best answer from its visible board, partly its likely one.
func _attack_value(c, p, group, plans = 3) -> Variant:
	var s0 = _copy(c)
	if not s0.apply({"type": "attack", "player": p, "attackers": group}):
		return null
	while not s0.choices.is_empty() and s0.phase != "over":
		var who = s0.choices[0]["player"]
		s0.apply({"type": "choose", "player": who, "index": _pick_option(s0, who, s0.choices[0], false)})
	if s0.phase != "block" or not s0.stack.is_empty():
		_run_out(s0)
		return evaluate(s0, p)
	var values = []
	for plan in _block_options(s0, 1 - p, plans):
		var s = _copy(s0)
		if not s.apply({"type": "block", "player": 1 - p, "blocks": plan}):
			continue
		_run_out(s)
		values.append(evaluate(s, p))
	if values.is_empty():
		return null
	var worst = values.min()
	return 0.6 * worst + 0.4 * values[0]

func _hard_defend(c, p):
	var best = null
	for plan in _block_options(c, p, 5):
		var action = {"type": "block", "player": p, "blocks": plan}
		var s = _simulate(c, p, action)
		if s != null:
			var v = evaluate(s, p)
			if best == null or v > best["score"]:
				best = {"action": action, "score": v}
	# A trick before blocking (Stun or Frostbite an attacker, a Barrier...) must beat the best block clearly.
	for entry in _top_plays(c, p, 4):
		if entry["h"] < -1.0:
			continue
		var s = _simulate(c, p, entry["action"])
		if s != null:
			var v = evaluate(s, p) + 0.1 * entry["h"]
			if best == null or v > best["score"] + 1.0:
				best = {"action": entry["action"], "score": v}
	return best["action"] if best != null else {"type": "block", "player": p, "blocks": _blocks(c, p)}

# Answers and combat tricks: with a spell on the stack or blocks declared, compares each Fast/Burst play
# against simply passing (both played out on copies). Returns the best play, or null to pass.
func _best_reaction(c, p, n) -> Variant:
	var plays = _top_plays(c, p, n)
	if plays.is_empty():
		return null
	var pass_state = _simulate(c, p, {"type": "pass", "player": p})
	if pass_state == null:
		return null
	var base = evaluate(pass_state, p)
	var best = null
	var best_gain = 0.75
	for entry in plays:
		if entry["h"] < -3.0:
			continue
		var s = _simulate(c, p, entry["action"])
		if s == null:
			continue
		var gain = evaluate(s, p) - base + 0.1 * entry["h"]
		if gain > best_gain:
			best = entry["action"]
			best_gain = gain
	return best

# Attack groups worth trying: the heuristic group, everyone, the safe attackers, all but the champions,
# and the evasive attackers alone.
func _attack_options(c, p):
	var out = []
	var seen = {}
	var heuristic = _attackers(c, p)
	var everyone = []
	var safe = []
	var no_champions = []
	var evasive = []
	for u in c.players[p]["board"]:
		if not c.can_be_attacker(u) or c.strike_power(u) <= 0:
			continue
		var entry = {"attacker": u["uid"]}
		everyone.append(entry)
		var risky = false
		for d in c.players[1 - p]["board"]:
			if c.can_block(d, u) and CMath.duel(c, u, d)["att_dies"]:
				risky = true
		if not risky:
			safe.append(entry)
		if not c.is_champion(u):
			no_champions.append(entry)
		var blockable = false
		for d in c.players[1 - p]["board"]:
			if c.can_block(d, u):
				blockable = true
		if not blockable:
			evasive.append(entry)
	for group in [heuristic, everyone, safe, no_champions, evasive]:
		var key = JSON.stringify(group)
		if not group.is_empty() and not seen.has(key):
			seen[key] = true
			out.append(group)
	return out.slice(0, 4)

# Block plans worth trying, from p's side: the smart plan, no blocks, only safe blocks, trades, and a wall.
func _block_options(c, p, limit = 5):
	var out = []
	var seen = {}
	for mode in ["smart", "none", "safe", "trade", "wall"]:
		var plan = {} if mode == "none" else _block_plan(c, p, mode)
		var key = JSON.stringify(plan)
		if not seen.has(key):
			seen[key] = true
			out.append(plan)
	return out.slice(0, limit)

# ---------- choices ----------
# Foresee and Conjure: the AI prefers the strongest card it can play next round.
# Level-up paths: the form that suits its style best (hard: the form that leaves the best position).
func _pick_option(c, p, choice, deep = true):
	if choice.get("kind", "") == "path":
		return _pick_path(c, p, choice, deep)
	if choice.get("kind", "") == "gambit":
		return choice["options"].find(gambit_call(c, p))
	var best = 0
	var best_score = -999.0
	var mana_next = min(c.MAX_GEMS, c.players[p]["gems"] + 1)
	for i in range(choice["options"].size()):
		var id = choice["options"][i]
		if not c.db.cards.has(id):
			continue
		var info = c.card(id)
		var score = float(info["cost"]) + (3.0 if info.get("champion", false) else 0.0)
		if info["type"] == "unit":
			score += 0.3 * _card_unit_value(c, p, id)
		if info["cost"] > mana_next:
			score -= 2.0 * (info["cost"] - mana_next)
		if score > best_score:
			best = i
			best_score = score
	return best

# Gambit: a simple read of the enemy from public information (board, attack token, hand size, what it has played).
static func gambit_call(c, p):
	var e = 1 - p
	var foe = c.players[e]
	if foe["attack_token"] and not foe["board"].is_empty() and not c.players[e].get("scout_used", false):
		return "base:call_attack"
	if foe["hand"].is_empty():
		return "base:call_quiet"
	var k = foe["counters"]
	if int(k.get("spells_cast", 0)) > int(k.get("units_played", 0)) or c.has_room(e) == false:
		return "base:call_spell"
	return "base:call_unit"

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

func _pick_path(c, p, choice, deep = true):
	var best = 0
	var best_score = -INF
	for i in range(choice["options"].size()):
		var score = path_score(c, choice["options"][i])
		if difficulty == "hard" and deep:
			# Try the level-up on a copy and judge the board it leaves (public information only).
			var s = c.clone()
			lookahead_runs += 1
			if s.apply({"type": "choose", "player": p, "index": i}):
				score += evaluate(s, p)
		if score > best_score:
			best = i
			best_score = score
	return best

func _mulligan(c, p):
	var swap = []
	var hand = c.players[p]["hand"]
	var champions_kept = 0
	for i in range(hand.size()):
		var info = c.card(hand[i])
		var cost = int(info["cost"])
		var keep = cost <= 3
		if info.get("champion", false) and (cost <= 4 or float(_w["champion"]) > 1.5) and champions_kept < 2:
			keep = true
			champions_kept += 1
		if float(_w["aggression"]) > 1.3 and cost == 3 and info["type"] != "unit":
			keep = false   # aggressive hands want early units
		if not keep:
			swap.append(i)
	return swap

# ---------- heuristic play scoring ----------
# Targets that are your own side (for effects whose target is a group rather than the chosen unit).
const ALLY_SPECS = ["self", "all_allies", "other_allies", "random_ally", "ally_champions", "strongest_ally", "weakest_ally", "all_equipped_allies", "attacking_allies", "strongest_other_ally", "weakest_other_ally"]
const ENEMY_SPECS = ["all_enemies", "random_enemy", "strongest_enemy", "weakest_enemy", "frostbitten_enemies", "stunned_enemies"]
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
	var v = _score_play_raw(c, p, info, target, targets)
	# Din: a card that would wake the Wyrm on you costs Nexus health and your two strongest units' attack.
	if c.din_wakes(info["id"]):
		v -= 8.0
	# Cadence: a card On the Beat sets off Beat clauses and on_beat abilities.
	if (_listens(c, p, "on_beat") or str(info.get("text", "")).contains("Beat:")) and c.would_be_on_beat(p, info):
		v += 1.5
	return v

func _score_play_raw(c, p, info, target, targets = []):
	match info["type"]:
		"unit":
			var v = 1.0 + 0.5 * _card_unit_value(c, p, info["id"]) * float(_w["board"]) + 0.4 * float(info["cost"])
			if info.get("champion", false):
				v += 2.0 * float(_w["champion"])
				if not c.players[p]["board"].any(func(u): return c.is_champion(u)):
					v += 0.5 * float(_w["champion"])
			v += _ability_effects_score(c, p, info, ["on_play", "on_summon"])
			return v
		"landmark":
			# Keep most board slots free for units.
			if c.players[p]["landmarks"].size() >= int(_w["landmark_cap"]):
				return -1.0
			var lv = (0.5 + float(info["cost"]) + (1.0 if info.get("countdown", -1) > 0 else 0.0)) * float(_w["landmark"])
			return lv + _ability_effects_score(c, p, info, ["on_play", "on_summon"])
		"equipment":
			return _score_equipment(c, info, c.find_unit(target)) * float(_w["equipment"])
	# Spells are scored from their effect data, so custom spells are understood too.
	var total = -0.5 * info["cost"]
	for e in info.get("effects", []):
		if targets.size() > 1 and e.get("target", "") in MULTI_PICKS:
			# each pick of a multi-target spell is scored as if it were the only target
			var one = e.duplicate()
			one["target"] = "chosen"
			var at = MULTI_PICKS[e["target"]]
			for t in (targets if at == -1 else ([targets[at]] if at < targets.size() else [])):
				total += _score_effect(c, p, one, t)
		else:
			total += _score_effect(c, p, e, target)
	# Patient personalities keep Fast and Burst removal for the enemy's turn and combat.
	if c.phase == "main" and c.stack.is_empty() and float(_w["hold"]) > 1.2 and info.get("speed", "slow") in ["fast", "burst"] \
			and c.players[1 - p]["attack_token"] and total > 0.0:
		total *= 0.6
	return total

func _ability_effects_score(c, p, info, triggers):
	var total = 0.0
	for ab in info.get("abilities", []):
		if ab.get("trigger", "") in triggers:
			for e in ab.get("effects", []):
				total += 0.6 * _score_effect(c, p, e, -1)
	return total

func _score_equipment(c, info, u):
	# Never swaps equipment: the AI only equips bare units.
	if u == null or u["equip"] != "" or c.has_kw(u, "ephemeral"):
		return -1.0
	var score = 1.0 + info["power"] + 0.8 * info["health"]
	score += info.get("keywords", []).size() + 1.5 * info.get("abilities", []).size()
	if c.is_champion(u):
		score += 1.5 * float(_w["champion"])
	if c.has_kw(u, "elusive") or c.has_kw(u, "overwhelm"):
		score += 0.5
	if c.has_kw(u, "immobile"):
		score -= 1.0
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
	return total * (float(_w["landmark"]) if total > 0 else 1.0) if total != 0.0 else -1.0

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

# Triggers that side p's board, landmarks, equipment and powers listen to (for synergies such as self-damage).
func _listens(c, p, trigger):
	for u in c.players[p]["board"]:
		for ab in c.card(u["card"]).get("abilities", []):
			if ab.get("trigger", "") == trigger:
				return true
	for l in c.players[p]["landmarks"]:
		for ab in c.card(l["card"]).get("abilities", []):
			if ab.get("trigger", "") == trigger:
				return true
	for power_id in c.players[p]["powers"]:
		var src = c.db.ability_source(power_id)
		if src != null:
			for ab in src.get("abilities", []):
				if ab.get("trigger", "") == trigger:
					return true
	return false

# The units an effect's target spec would hit, as [{u, share}] (share < 1 for a random pick). Never rolls.
func _affected(c, p, e, target, source = -1):
	var spec = e.get("target", "chosen")
	var ids = []
	var share = 1.0
	match spec:
		"chosen", "chosen2", "chosen3", "all_chosen":
			ids = [target]
		"self":
			ids = [source]
		"event_unit":
			ids = []
		"random_enemy", "random_ally":
			ids = c.board_ids(1 - p if spec == "random_enemy" else p)
			share = 1.0 / max(1, ids.size())
		"strongest_ally", "weakest_ally":
			ids = Effects._extreme(c, c.board_ids(p), spec == "strongest_ally")
		"strongest_enemy", "weakest_enemy":
			ids = Effects._extreme(c, c.board_ids(1 - p), spec == "strongest_enemy")
		"strongest_enemy_follower", "weakest_enemy_follower", "weakest_ally_follower":
			ids = Effects.targets(c, spec, {"player": p, "source": source})
		"random_enemy_follower":
			ids = Effects._followers(c, 1 - p)
			share = 1.0 / max(1, ids.size())
		"all_allies", "all_enemies", "all_units", "other_allies", "all_equipped_allies", "ally_champions":
			ids = Effects.targets(c, spec, {"player": p, "source": source})
	var out = []
	for uid in ids:
		if typeof(uid) != TYPE_INT:
			continue
		var u = c.find_unit(uid)
		if u == null:
			continue
		if e.has("with_keyword") and not c.has_kw(u, e["with_keyword"]):
			continue
		if e.has("without_keyword") and c.has_kw(u, e["without_keyword"]):
			continue
		out.append({"u": u, "share": share})
	return out

func _in_combat(c, uid):
	for a in c.attacks:
		if a["attacker"] == uid or a["blocker"] == uid:
			return true
	return false

func _score_effect(c, p, e, target, depth = 0, source = -1):
	if depth > 3 or typeof(e) != TYPE_DICTIONARY:
		return 0.0
	var conds = e.get("conditions", [])
	var factor = 1.0
	if not conds.is_empty():
		var pr = Goals.conditions_progress(c, p, conds, source)
		factor = 1.0 if pr >= 1.0 else 0.25 + 0.5 * pr
	return factor * _score_op(c, p, e, target, depth, source)

func _score_op(c, p, e, target, depth, source):
	var w = _w
	var u = c.find_unit(target)
	var mine = u != null and c.board_ids(p).has(target)
	var op = e.get("op", "")
	match op:
		"repeat", "sequence":
			var inner = 0.0
			for sub in e.get("effects", []):
				inner += _score_effect(c, p, sub, target, depth + 1, source)
			return inner * (1 if op == "sequence" else min(5, _amount(c, p, e, target, "times")))
		"choose_random":
			var avg = 0.0
			for option in e.get("options", []):
				for sub in option:
					avg += _score_effect(c, p, sub, target, depth + 1, source)
			return avg / max(1, e.get("options", []).size())
		"win_game":
			return 100.0
		"damage", "drain":
			var amt = _amount(c, p, e, target)
			var spec = e.get("target", "chosen")
			if spec == "enemy_nexus":
				var foe_n = c.players[1 - p]["nexus"]
				var hit = (_nexus_value(foe_n) - _nexus_value(foe_n - amt)) * float(w["aggression"])
				return hit + (0.4 * amt if op == "drain" else 0.0) + (100.0 if amt >= foe_n else 0.0)
			if spec == "own_nexus":
				var own_n = c.players[p]["nexus"]
				return -(_nexus_value(own_n) - _nexus_value(own_n - amt)) * float(w["safety"]) - (100.0 if amt >= own_n else 0.0)
			var hits = _affected(c, p, e, target, source)
			if hits.is_empty():
				return amt * 0.5 if spec != "chosen" and spec != "self" else -1.0
			var total = 0.0
			for h in hits:
				total += h["share"] * _damage_delta(c, p, h["u"], amt, spec == "chosen")
			return total + (0.4 * amt if op == "drain" else 0.0)
		"kill", "obliterate":
			if u == null and e.get("target", "chosen") == "chosen":
				return -5.0
			var tot = 0.0
			for h in _affected(c, p, e, target, source):
				var hu = h["u"]
				if hu["owner"] == p:
					if op == "obliterate":
						tot -= h["share"] * (_value(c, hu) + 2.0)
					# Sacrifice: worth it only for cheap non-champions when the rest of the card pays it back.
					elif c.is_champion(hu):
						tot -= 20.0
					else:
						tot -= h["share"] * _value(c, hu) * 0.6 - (1.0 if _listens(c, p, "ally_dies") else 0.0)
				else:
					tot += h["share"] * _removal_gain(c, _value(c, hu) * (1.1 if op == "obliterate" else 1.0))
			return tot
		"silence", "recall":
			if u == null:
				return -1.0
			if mine:
				if op == "recall":
					return 1.5 if _worth_replaying(c, p, u) else -2.0
				var curses = 0.0
				for kw in c.keywords_of(u):
					if _harmful(c, kw):
						curses += 1.5
				return curses - 0.5 * _recurring_abilities(c.card(u["card"])) - 1.0
			if op == "recall":
				return _removal_gain(c, _value(c, u) * 0.6)
			var lost = 0.5 + _recurring_abilities(c.card(u["card"]))
			for kw in c.keywords_of(u):
				lost += max(0.0, CMath.keyword_worth(c, kw))
			return lost * 0.6
		"graft":
			# Fusing loses a body but keeps its stats: worth it for keywords the receiver lacks or to free a full board.
			if e.get("target", "chosen") != "chosen":
				return 1.0 if c.board_ids(p).size() >= 2 else 0.0
			if u == null or not mine or c.board_ids(p).size() < 2:
				return -2.0
			var gain = 0.5 + (1.5 if not c.has_room(p) else 0.0)
			for kw in c.keywords_of(u):
				gain += 0.0 if kw == "ephemeral" else 1.0
			return gain
		"revive":
			var dead = c.players[p]["dead"]
			var count = min(dead.size(), max(1, _amount(c, p, e, target, "count")))
			if count <= 0 or not c.has_room(p):
				return -1.0
			var rv = 0.0
			for i in range(count):
				rv += 0.6 * _card_unit_value(c, p, dead[dead.size() - 1 - i])
			return max(3.0 * count, rv)
		"mill":
			var n = _amount(c, p, e, target)
			if e.get("side", "enemy") == "enemy":
				var left = c.players[1 - p]["deck"].size()
				return 0.5 * n + (3.0 if left <= n + 3 else 0.0)
			var deep = c.players[p]["board"].any(func(x): return c.has_kw(x, "deep"))
			return 0.4 * n if deep else -0.3 * n
		"gain_spell_mana":
			return 0.4 * _amount(c, p, e, target) * float(w["spells"])
		"gain_gem":
			return 1.2 * max(1, _amount(c, p, e, target)) if c.players[p]["gems"] < c.MAX_GEMS else 0.0
		"tax":
			var taxed = c.players[1 - p]["hand"].size()
			var many = e.get("cards", "random_hand_card") in ["hand", "hand_units", "hand_spells"]
			return 0.5 * max(1, _amount(c, p, e, target)) * (min(taxed, 4) if many else min(taxed, 1))
		"shatter_gem":
			return 1.6 * max(1, _amount(c, p, e, target)) if c.players[1 - p]["gems"] > 1 else 0.0
		"refill_mana":
			return 0.5
		"add_counter":
			return (1.5 if _goal_counter(c, p, e.get("counter", "")) else 0.4) * max(1, _amount(c, p, e, target))
		"advance_countdown", "destroy_landmark":
			return _score_landmark_effect(c, p, e, target)
		"heal":
			var spec2 = e.get("target", "chosen")
			var amt2 = _amount(c, p, e, target)
			if spec2 == "own_nexus":
				var room = c.players[p]["max_nexus"] - c.players[p]["nexus"]
				return 0.6 * min(amt2, room) * float(w["safety"]) + (0.5 if _listens(c, p, "you_heal") else 0.0)
			if spec2 == "enemy_nexus":
				return -0.5 * amt2
			var healed = 0.0
			for h in _affected(c, p, e, target, source):
				var hu2 = h["u"]
				var heal = min(amt2, hu2["damage"]) * 0.6 * h["share"]
				healed += heal if hu2["owner"] == p else -heal
			return healed if healed != 0.0 else -0.5
		"frostbite", "stun":
			var fs = 0.0
			for h in _affected(c, p, e, target, source):
				fs += h["share"] * _disable_gain(c, p, h["u"], op)
			return fs if fs != 0.0 else -1.0
		"add_stacks":
			var kwv = CMath.keyword_worth(c, e.get("keyword", ""))
			var amount = _amount(c, p, e, target)
			var spec3 = e.get("target", "chosen")
			if u != null and spec3 == "chosen":
				return kwv * amount if mine else -kwv * amount
			var hits3 = _affected(c, p, e, target, source)
			if hits3.is_empty():
				return -1.0
			var tot3 = 0.0
			for h in hits3:
				tot3 += h["share"] * kwv * amount * (1.0 if h["u"]["owner"] == p else -1.0)
			return tot3
		"spend_stacks":
			var spent = 0.0
			for sub in e.get("effects", []):
				spent += _score_effect(c, p, sub, target, depth + 1, source)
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
			# A borrowed unit goes home at Round End: worth a swing this round, not a unit for good.
			return (0.9 if e.get("until", "") != "" else 1.8) * _value(c, u)
		"swap_stats":
			# Invert: a wall becomes a hammer. A 0-Power enemy dies.
			var sw = 0.0
			for h in _affected(c, p, e, target, source):
				var su2 = h["u"]
				var gain = 0.4 * (c.health_of(su2) - c.power_of(su2))
				if su2["owner"] == p:
					sw += h["share"] * (gain if c.power_of(su2) > 0 else -_value(c, su2))
				else:
					sw += h["share"] * (-gain + (_value(c, su2) if c.power_of(su2) <= 0 else 0.0))
			return sw if sw != 0.0 else -1.0
		"execute":
			var ex = 0.0
			for xid in c.board_ids(1 - p):
				var xu = c.find_unit(xid)
				if c.health_of(xu) <= _amount(c, p, e, target):
					ex += _value(c, xu)
			return ex
		"duel":
			# The fighter strikes first; a target it cannot kill strikes back.
			var fl = Effects.targets(c, e.get("fighter", "self"), {"player": p, "source": source, "event_unit": source})
			var fu = c.find_unit(fl[0]) if not fl.is_empty() else null
			var fp = c.power_of(fu) if fu != null else 3
			var dv = 0.0
			for h in _affected(c, p, e, target, source):
				var du = h["u"]
				if du["owner"] == p:
					dv -= 3.0 * h["share"]
					continue
				dv += h["share"] * _damage_delta(c, p, du, fp, true)
				if fp >= c.health_of(du):
					for sub in e.get("on_win", []):
						dv += h["share"] * _score_effect(c, p, sub, -1, depth + 1, source)
				elif fu != null:
					dv -= h["share"] * (_value(c, fu) if c.power_of(du) >= c.health_of(fu) else 0.5 * c.power_of(du))
			return dv if dv != 0.0 else -1.0
		"capture":
			# The target leaves the board until its holder leaves play: removal that can come undone.
			if u == null or mine:
				return -5.0
			return _removal_gain(c, 0.9 * _value(c, u))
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
			return _score_grant(c, p, e, target, depth, source)
		"remove_keyword":
			var kw2 = e.get("keyword", "")
			var rk = 0.0
			for h in _affected(c, p, e, target, source):
				if c.has_kw(h["u"], kw2):
					var worth = CMath.keyword_worth(c, kw2) * h["share"]
					rk += -worth if h["u"]["owner"] == p else worth
			return rk if rk != 0.0 else -1.0
		"buff":
			return _score_buff(c, p, e, target, source)
		"set_stats":
			var ss = 0.0
			for h in _affected(c, p, e, target, source):
				var hu3 = h["u"]
				var dp = (_amount(c, p, e, target, "power") - c.power_of(hu3)) if e.has("power") else 0
				var dh = (_amount(c, p, e, target, "health") - c.health_of(hu3)) if e.has("health") else 0
				var d = (0.9 * dp + 0.8 * dh) * h["share"]
				ss += d if hu3["owner"] == p else -d
			return ss if ss != 0.0 else -1.0
		"transform":
			var into = e.get("card", "")
			var tr = 0.0
			for h in _affected(c, p, e, target, source):
				var d2 = (_card_unit_value(c, h["u"]["owner"], into) - _value(c, h["u"])) * h["share"]
				tr += d2 if h["u"]["owner"] == p else -d2
			return tr if tr != 0.0 else -1.0
		"create_copy":
			return 0.4 * _card_unit_value(c, p, u["card"]) if u != null else -1.0
		"draw":
			var nd = _amount(c, p, e, target)
			if e.get("side", "own") == "enemy":
				var left2 = c.players[1 - p]["deck"].size()
				return 3.0 if left2 <= nd else -1.5 * nd
			var left3 = c.players[p]["deck"].size()
			if left3 <= nd:
				return -8.0    # drawing from an empty deck loses the game
			# A thin deck makes every extra draw a step toward losing by deck-out: compare what is left after the
			# draw with the rounds the game is likely to last (from both sides' damage clocks).
			var race = race_turns(c, p)
			var rounds_left = clamp(min(race[0], race[1]) + 2, 3, 12)
			var spare = left3 - nd - rounds_left
			var thin = 0.0 if spare >= 2 else 1.2 * (2 - spare)
			return (2.5 * float(w["cards"]) - thin) * nd if c.players[p]["hand"].size() < 8 else -1.0
		"rally":
			return 3.0 if not c.players[p]["attack_token"] and c.players[p]["board"].size() >= 2 else -2.0
		"summon":
			var side = e.get("side", "own")
			if side == "fewer" and c.players[1 - p]["board"].size() < c.players[p]["board"].size():
				side = "enemy"
			if side == "enemy":
				# A gift to the enemy: Fickle gifts wander back at Round Start (Agathe), anything else just helps them.
				var fickle = c.db.cards.has(e.get("card", "")) and c.card(e["card"]).get("keywords", []).has("fickle")
				return (0.8 if fickle else -1.5) * max(1, _amount(c, p, e, target, "count")) if c.has_room(1 - p) else -1.0
			if not c.has_room(p):
				return -1.0
			var cnt = max(1, _amount(c, p, e, target, "count"))
			return min(cnt, c.MAX_BOARD - c.players[p]["board"].size()) * (1.0 + 0.5 * _card_unit_value(c, p, e.get("card", "")))
		"create":
			if c.players[p]["hand"].size() >= 9:
				return -1.0
			return max(1, _amount(c, p, e, target, "count")) * (1.0 + 0.3 * _card_unit_value(c, p, e.get("card", ""))) + (0.5 if _listens(c, p, "card_created") else 0.0)
		"conjure":
			return 2.5
		"foresee":
			return 1.0 * float(w["spells"])
		"copy_spell":
			return 2.0 * float(w["spells"])
		"copy_to_hand":
			return 1.5 * float(w["spells"])
		"gain_power":
			return 3.0
		"lose_power":
			return -1.0
		"shuffle_into_deck":
			return 0.8 * max(1, _amount(c, p, e, target, "count")) if e.get("side", "own") == "enemy" else 0.3
		"reduce_cost", "buff_hand", "give_item":
			var n2 = Effects.hand_indices_preview(c, e.get("cards", "hand"), p)
			if op == "reduce_cost":
				return 0.8 * n2 * max(1, _amount(c, p, e, target))
			return 0.8 * n2
		"discard":
			if e.get("side", "own") == "enemy":
				return 1.8 * min(c.players[1 - p]["hand"].size(), _amount(c, p, e, target))
			var lost2 = min(c.players[p]["hand"].size(), _amount(c, p, e, target))
			# Discard decks: discards that level a champion or set off discard abilities pay for themselves.
			if _goal_counter(c, p, "cards_discarded"):
				return 1.0 * lost2
			return (-0.3 if _listens(c, p, "card_discarded") else -1.5) * lost2
		"toss":
			if c.players[p]["deck"].size() <= 8:
				return -0.5 * _amount(c, p, e, target)
			return 0.2
		"forge":
			if u != null and not mine:
				return -1.0
			return (1.5 if u != null and u["equip"] != "" else 1.0) * float(w["equipment"])
		"outfit":
			# A card item on a unit already on the board: worth about a +1|+1 buff per rarity.
			if u != null and not mine:
				return -1.0
			var ranks = {"common": 1.2, "rare": 2.0, "epic": 3.0, "legendary": 4.0}
			return ranks.get(e.get("rarity", "common"), 1.2) if not c.players[p]["board"].is_empty() else -1.0
		"hone":
			return 1.0 * max(1, _amount(c, p, e, target)) if not c.players[p]["board"].is_empty() else 0.0
		"talisman":
			return 2.0 * max(1, _amount(c, p, e, target, "count")) if not c.players[p]["board"].is_empty() else -1.0
		"masquerade":
			return 2.0 if c.has_room(p) else 0.0
		"season":
			return 1.0
		"knot":
			return 1.0 if c.players[p]["hand"].filter(func(id): return c.db.knot_part_ok(id)).size() >= 2 else 0.0
		"din":
			return 1.0
		"gambit":
			return 2.0
		"reflect":
			# The enemy gets a Vulnerable copy for a while; breaking it pays out the copy's stats and a card.
			if not c.has_room(1 - p) or c.players[p]["board"].is_empty():
				return -1.0
			if u == null:
				return 1.5 if e.get("target", "self") != "chosen" else -1.0
			return -1.0 if u["owner"] != p or u.has("reflection_of") else 1.5 + 0.1 * c.power_of(u)
	return 0.5

# Removal on a small target is worth less to a patient style that saves it for threats.
func _removal_gain(c, value):
	var r = float(_w["removal"])
	if r < 1.0 and value < 5.0:
		return value * r
	return value

# What `amt` non-combat damage to unit u is worth to side p.
func _damage_delta(c, p, u, amt, chosen):
	var mine = u["owner"] == p
	if not mine and chosen and c.has_kw(u, "spellshield"):
		return -1.0
	if c.has_kw(u, "barrier"):
		return -0.5 if mine else 0.5
	var dealt = amt - (1 if c.has_kw(u, "tough") else 0)
	if dealt <= 0:
		return 0.0
	var lethal = dealt >= c.health_of(u)
	var delta = 0.0
	if lethal and not c.has_kw(u, "deathless"):
		delta = _value(c, u)
	elif lethal:
		delta = 0.5 + CMath.keyword_worth(c, "deathless")
	else:
		delta = 0.0 if c.has_kw(u, "regeneration") else 0.25 * dealt
	if mine:
		# Self-damage decks: a surviving ally may set off its own or its allies' damage abilities.
		if not lethal and (_listens(c, p, "ally_survives_damage") or _listens(c, p, "on_survive_damage") or _listens(c, p, "on_damaged")):
			return 1.5 + 0.2 * dealt
		return -5.0 if lethal else -delta
	return _removal_gain(c, delta) if lethal else delta

# Frostbite or Stun on unit u (side p's view).
func _disable_gain(c, p, u, op):
	if c.has_kw(u, "titanic"):
		return -0.5
	if u["owner"] == p:
		return -1.5
	if u["frozen"] and op == "frostbite" or u["stunned"]:
		return -0.5
	var pw = float(c.power_of(u))
	for a in c.attacks:
		if a["attacker"] == u["uid"]:
			return pw + 3.0
		if a["blocker"] == u["uid"]:
			return pw + 1.5
	if c.phase == "main" and c.stack.is_empty():
		# Before its own attack: the unit blocks weakly (Frostbite) or not at all (Stun).
		if c.players[p]["attack_token"] and not c.players[p]["board"].is_empty():
			return 0.5 * pw + (1.0 if op == "stun" else 0.3)
		if op == "stun" and c.players[1 - p]["attack_token"]:
			return 0.6 * pw
	return -1.0

func _score_grant(c, p, e, target, depth, source):
	var kw = e.get("keyword", "")
	if c.is_stacking(kw):
		return _score_effect(c, p, {"op": "add_stacks", "target": e.get("target", "chosen"), "keyword": kw, "amount": e.get("amount", 1)}, target, depth + 1, source)
	var spec = e.get("target", "chosen")
	if kw == "fickle":
		# Fickle on an enemy: it crosses over to you once the enemy has more units than you. On your own units: a risk.
		var ahead = c.players[1 - p]["board"].size() > c.players[p]["board"].size()
		var gain = 0.0
		for h in _affected(c, p, e, target, source):
			if not c.has_kw(h["u"], kw):
				gain += h["share"] * (0.6 if ahead else 0.3) * _value(c, h["u"]) * (1.0 if h["u"]["owner"] != p else -1.0)
		return gain if gain != 0.0 else -1.0
	var permanent = e.get("duration", "permanent") == "permanent"
	if _harmful(c, kw) and spec != "chosen":
		var foes = c.board_ids(1 - p).size()
		return -1.0 if foes == 0 else (1.5 * foes if spec == "all_enemies" else 2.0)
	var u = c.find_unit(target)
	if u != null and spec == "chosen" and _harmful(c, kw):
		if u["owner"] == p or c.has_kw(u, kw):
			return -2.0
		# Corrupted kills a 1-health unit at the next Round Start; otherwise it is slow attrition.
		return _value(c, u) if c.health_of(u) <= 1 else 1.0 + 0.4 * _value(c, u)
	var total = 0.0
	var worth = max(0.2, CMath.keyword_worth(c, kw))
	for h in _affected(c, p, e, target, source):
		var hu = h["u"]
		if hu["owner"] != p or c.has_kw(hu, kw):
			continue
		if _in_combat(c, hu["uid"]):
			total += h["share"] * (2.5 + 2.0 * worth)
		elif permanent:
			total += h["share"] * worth
		elif c.players[p]["attack_token"] and c.phase == "main" and kw in ["elusive", "overwhelm", "quick_attack", "double_attack", "fearsome", "challenger"]:
			total += h["share"] * 0.5 * worth
	return total if total > 0.0 else -1.0

func _score_buff(c, p, e, target, source):
	var permanent = e.get("duration", "round") == "permanent"
	var hits = _affected(c, p, e, target, source)
	if hits.is_empty():
		return -1.0
	var total = 0.0
	for h in hits:
		var hu = h["u"]
		var dp = c.effect_amount(p, _amount(c, p, e, target, "power"))
		var dh = c.effect_amount(p, _amount(c, p, e, target, "health"))
		var d = 0.0
		if permanent:
			d = 0.9 * dp + 0.8 * dh
		elif _in_combat(c, hu["uid"]):
			d = _combat_swing(c, p, hu, Vector2i(dp, dh))
		elif c.players[p]["attack_token"] and c.phase == "main":
			d = 0.4 * (dp + dh)
		else:
			d = 0.15 * (dp + dh)
		total += h["share"] * (d if hu["owner"] == p else -d)
	return total

# How much a temporary +X|+Y on a unit in combat changes the trade it is in (side p's view).
func _combat_swing(c, p, u, bonus):
	for a in c.attacks:
		var att = c.find_unit(a["attacker"])
		var blk = c.find_unit(a["blocker"])
		if att == null:
			continue
		if a["attacker"] == u["uid"] or a["blocker"] == u["uid"]:
			var is_att = a["attacker"] == u["uid"]
			var before = CMath.duel(c, att, blk)
			var after = CMath.duel(c, att, blk, bonus if is_att else Vector2i.ZERO, Vector2i.ZERO if is_att else bonus)
			var att_side = att["owner"]
			var before_v = _trade_value(c, p, att, blk, before)
			var after_v = _trade_value(c, p, att, blk, after)
			return after_v - before_v + 0.2 * (bonus.x + bonus.y)
	return 0.2 * (bonus.x + bonus.y)

# A predicted trade's worth to side p: units lost on each side and Nexus damage.
func _trade_value(c, p, att, blk, out):
	var v = 0.0
	var sign = 1.0 if att["owner"] == p else -1.0
	if out["att_dies"]:
		v -= sign * _value(c, att)
	if blk != null and out["blk_dies"]:
		v += sign * _value(c, blk)
	var foe_n = c.players[1 - att["owner"]]["nexus"]
	v += sign * (_nexus_value(foe_n) - _nexus_value(foe_n - out["nexus"]))
	return v

# Counters that side p's champions level up with or its win conditions read.
func _goal_counter(c, p, counter):
	if counter == "":
		return false
	var ids = []
	for u in c.players[p]["board"]:
		ids.append(u["card"])
	ids.append_array(c.players[p]["hand"])
	for id in ids:
		if not c.db.cards.has(id):
			continue
		var info = c.card(id)
		if str(info.get("level_up", {}).get("counter", "")) == counter:
			return true
		for path in info.get("level_paths", []):
			if str(path.get("counter", "")) == counter:
				return true
		if JSON.stringify(info.get("abilities", [])).contains("\"" + counter + "\""):
			return true
	return false

# ---------- blocks ----------
func _blocks(c, p):
	return _block_plan(c, p, "smart")

# Block plans from side p's view, judged with the trade predictor:
#   smart - the best trades and chump blocks that the Nexus damage they stop pays for; never dies to lethal
#   safe  - only blocks where the blocker survives
#   trade - blocks that kill the attacker, even if the blocker dies too
#   wall  - stop as much damage as possible (biggest attackers first, cheapest blockers)
func _block_plan(c, p, mode):
	var result = {}
	var used = []
	var open = []
	for a in c.attacks:
		if a["blocker"] != -1:
			used.append(a["blocker"])
	for a in c.attacks:
		var att = c.find_unit(a["attacker"])
		if att != null and not a["was_blocked"] and a["blocker"] == -1:
			open.append(att)
	if open.is_empty():
		return result
	var nexus = c.players[p]["nexus"]
	var incoming = 0
	for att in open:
		incoming += CMath.unblocked_damage(c, att)
	var safety = float(_w["safety"])
	var chump = float(_w["chump"])
	var pairs = []
	for att in open:
		var raw = CMath.unblocked_damage(c, att)
		for b in c.players[p]["board"]:
			if used.has(b["uid"]) or not c.can_block(b, att):
				continue
			var out = CMath.duel(c, att, b)
			var stopped = raw - out["nexus"]
			var score = 0.0
			if out["att_dies"] and not c.has_kw(att, "ephemeral"):
				score += _value(c, att)
			var lost = _value(c, b) if out["blk_dies"] else 0.0
			match mode:
				"safe":
					if out["blk_dies"]:
						continue
				"trade":
					if not out["att_dies"] or c.has_kw(att, "ephemeral"):
						continue
				"wall":
					score = stopped * 10.0 - lost
					pairs.append({"att": att["uid"], "blk": b["uid"], "score": score, "stopped": stopped})
					continue
			var stop_value = (_nexus_value(nexus) - _nexus_value(nexus - stopped)) * safety
			if out["blk_dies"] and not out["att_dies"]:
				stop_value *= chump   # a chump block: only the damage it stops pays for it
			score += stop_value - lost
			pairs.append({"att": att["uid"], "blk": b["uid"], "score": score, "stopped": stopped})
	pairs.sort_custom(func(x, y): return x["score"] > y["score"])
	var blocked_damage = 0
	for pr in pairs:
		if result.has(pr["att"]) or used.has(pr["blk"]):
			continue
		if mode == "smart" and pr["score"] <= 0.3:
			continue
		result[pr["att"]] = pr["blk"]
		used.append(pr["blk"])
		blocked_damage += pr["stopped"]
	# Never take lethal when blocks can prevent it: add the blocks that stop the most damage.
	if mode in ["smart", "wall"] and incoming - blocked_damage >= nexus:
		var by_stop = pairs.duplicate()
		by_stop.sort_custom(func(x, y): return x["stopped"] > y["stopped"])
		for pr in by_stop:
			if incoming - blocked_damage < nexus:
				break
			if result.has(pr["att"]) or used.has(pr["blk"]) or pr["stopped"] <= 0:
				continue
			result[pr["att"]] = pr["blk"]
			used.append(pr["blk"])
			blocked_damage += pr["stopped"]
	return result

# ---------- attacks ----------
# The attack group by predicted trades: each attacker is matched against the defender's best block for it
# (from the defender's visible board); it joins when the trade or the Nexus damage it brings is worth it.
func _attackers(c, p):
	var foe = 1 - p
	var cands = []
	for u in c.players[p]["board"]:
		if c.can_be_attacker(u) and c.strike_power(u) > 0:
			cands.append(u)
	if cands.is_empty():
		return []
	var foe_nexus = c.players[foe]["nexus"]
	var aggression = float(_w["aggression"])
	var worth = {}
	for u in c.players[p]["board"] + c.players[foe]["board"]:
		worth[u["uid"]] = _value(c, u)
	var blockers = []
	for d in c.players[foe]["board"]:
		if not d["stunned"] and not c.has_kw(d, "immobile") and not c.has_kw(d, "cant_block"):
			blockers.append(d)
	# Challenger and Vulnerable: pull the enemy that gives the best trade.
	var pulled = []
	var challenge = {}
	for u in cands:
		var best_d = null
		var best_gain = 0.0
		for d in c.players[foe]["board"]:
			if pulled.has(d["uid"]) or not c.can_be_pulled(d) or not (c.has_kw(u, "challenger") or c.has_kw(d, "vulnerable")):
				continue
			var out = CMath.duel(c, u, d)
			var gain = (worth[d["uid"]] if out["blk_dies"] else 0.0) - (worth[u["uid"]] if out["att_dies"] else 0.0)
			if gain > best_gain:
				best_gain = gain
				best_d = d
		if best_d != null:
			challenge[u["uid"]] = best_d["uid"]
			pulled.append(best_d["uid"])
	# All in when the damage that gets through is lethal.
	var total = 0
	for u in cands:
		total += CMath.unblocked_damage(c, u)
	var free_blockers = blockers.filter(func(d): return not pulled.has(d["uid"]))
	var all_in = total >= foe_nexus and potential_damage(c, p) >= foe_nexus
	# Strongest attackers first meet the defender's best blocker.
	cands.sort_custom(func(x, y): return worth[x["uid"]] > worth[y["uid"]])
	var taken = []
	var group = []
	var threshold = 0.6 - 0.6 * aggression
	for u in cands:
		var entry = {"attacker": u["uid"]}
		var gain = 0.0
		if challenge.has(u["uid"]):
			entry["challenge"] = challenge[u["uid"]]
			var d = c.find_unit(challenge[u["uid"]])
			var out = CMath.duel(c, u, d)
			gain = (worth[d["uid"]] if out["blk_dies"] else 0.0) - (worth[u["uid"]] if out["att_dies"] else 0.0) + 0.5
		else:
			var raw = CMath.unblocked_damage(c, u)
			var hit_value = (_nexus_value(foe_nexus) - _nexus_value(foe_nexus - raw)) * aggression
			# The defender's best block against this attacker (by the defender's own trade value).
			var best_def = null
			var best_def_score = 0.3
			for d in free_blockers:
				if taken.has(d["uid"]) or not c.can_block(d, u):
					continue
				var out2 = CMath.duel(c, u, d)
				var def_score = (worth[u["uid"]] if out2["att_dies"] else 0.0) - (worth[d["uid"]] if out2["blk_dies"] else 0.0) \
					+ 0.8 * (raw - out2["nexus"]) * (0.5 if out2["blk_dies"] and not out2["att_dies"] else 1.0)
				if def_score > best_def_score:
					best_def_score = def_score
					best_def = {"d": d, "out": out2}
			if best_def == null:
				gain = hit_value
			else:
				taken.append(best_def["d"]["uid"])
				var o = best_def["out"]
				gain = (worth[best_def["d"]["uid"]] if o["blk_dies"] else 0.0) - (worth[u["uid"]] if o["att_dies"] else 0.0) \
					+ (_nexus_value(foe_nexus) - _nexus_value(foe_nexus - o["nexus"])) * aggression
		if c.has_kw(u, "ephemeral"):
			gain += 1.0     # it dies at Round End anyway
		if all_in or gain > threshold:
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
