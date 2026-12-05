extends RefCounted
# Data-driven effect resolution. No content is executed as code.
# `c` is the combat engine. `ctx`: {player, source (uid or -1), target, event_unit, event_card, noncombat}
# Numbers in effects may be plain integers or value expressions (see value()).
const ItemRarity = preload("res://src/engine/item_rarity.gd")
const MAX_REPEAT = 20
const MAX_DEPTH = 8

# ---------- values ----------
# Expressions are small JSON objects, never code:
#   5 | {"counter": name, "scope": "game"|"adventure"} | {"count": what} | {"stat": "power"|"health", "of": target}
#   {"round": true} | {"nexus": "own"|"enemy"} | {"random": [min, max]}
#   {"stacks": keyword, "of": target (default "self")} | {"spent": true} (stacks spent by spend_stacks)
#   {"stat": "cost", "of": target} (a unit's card cost) | {"event_cost": true} (cost of the event card)
#   {"nexus_max": "own"|"enemy"} | {"event_amount": true} | {"mod": [a, b]} (a modulo b, never negative)
#   {"add": [...]} {"mul": [...]} {"sub": [a, b]} {"div": [a, b]} {"min": [...]} {"max": [...]}
static func value(c, v, ctx, depth = 0) -> int:
	if typeof(v) == TYPE_INT:
		return v
	if typeof(v) == TYPE_FLOAT:
		return int(v)
	if typeof(v) != TYPE_DICTIONARY or depth > MAX_DEPTH:
		return 0
	var p = ctx["player"]
	if v.has("counter"):
		if v.get("scope", "game") == "adventure":
			return int(c.players[p]["persist"]["counters"].get(v["counter"], 0))
		return int(c.players[p]["counters"].get(v["counter"], 0))
	if v.has("count"):
		return count(c, v["count"], p)
	if v.has("stacks"):
		var spec = v.get("of", "self")
		var st = targets(c, spec, ctx) if spec != "self" else [ctx.get("source", -1)]
		var su = c.find_unit(st[0]) if not st.is_empty() else null
		if su == null:
			# A unit that just died: its Last Breath reads the stacks it had.
			return int(ctx.get("source_stacks", {}).get(v["stacks"], 0)) if spec == "self" else 0
		return c.stacks_of(su, v["stacks"])
	if v.has("spent"):
		return int(ctx.get("spent", 0))
	if v.has("event_cost"):
		# The cost of the event card (the card discarded, played, cast or created), hand changes included.
		var ec = str(_event_card(c, ctx))
		return int(c.card(ec).get("cost", 0)) if ec != "" and c.db.materialize(ec) else 0
	if v.has("stat"):
		var ts = targets(c, v.get("of", "event_unit"), ctx)
		var u = c.find_unit(ts[0]) if not ts.is_empty() else null
		if u == null:
			return 0
		if v["stat"] == "cost":
			return int(c.card(u["card"]).get("cost", 0))
		return c.power_of(u) if v["stat"] == "power" else max(0, c.health_of(u))
	if v.has("round"):
		return c.round_num
	if v.has("nexus"):
		return c.players[p if v["nexus"] == "own" else 1 - p]["nexus"]
	if v.has("nexus_max"):
		return c.players[p if v["nexus_max"] == "own" else 1 - p]["max_nexus"]
	if v.has("event_amount"):
		# How much the event moved: the damage a Nexus took (nexus_damaged), the healing past full (nexus_overheals).
		return int(ctx.get("amount", 0))
	if v.has("mod"):
		var m = value(c, v["mod"][1], ctx, depth + 1)
		return 0 if m == 0 else posmod(value(c, v["mod"][0], ctx, depth + 1), m)
	if v.has("random"):
		var lo = value(c, v["random"][0], ctx, depth + 1)
		var hi = value(c, v["random"][1], ctx, depth + 1)
		return lo + c.rng.next_int(max(1, hi - lo + 1))
	for op in ["add", "mul", "min", "max", "sub", "div"]:
		if v.has(op):
			var args = []
			for a in v[op]:
				args.append(value(c, a, ctx, depth + 1))
			if args.is_empty():
				return 0
			var out = args[0]
			for i in range(1, args.size()):
				match op:
					"add": out += args[i]
					"mul": out *= args[i]
					"min": out = min(out, args[i])
					"max": out = max(out, args[i])
					"sub": out -= args[i]
					"div": out = out / args[i] if args[i] != 0 else 0
			return out
	c.fail("Unknown value expression: " + str(v))
	return 0

static func count(c, what, p):
	match what:
		"allies": return c.players[p]["board"].size()
		"enemies": return c.players[1 - p]["board"].size()
		"hand": return c.players[p]["hand"].size()
		"enemy_hand": return c.players[1 - p]["hand"].size()
		"attack_token": return 1 if c.players[p]["attack_token"] else 0
		"deck": return c.players[p]["deck"].size()
		"enemy_deck": return c.players[1 - p]["deck"].size()
		"enemy_hand": return c.players[1 - p]["hand"].size()
		"landmarks": return c.players[p]["landmarks"].size()
		"equipped_allies": return c.equipped_ids(p).size()
		"dead_allies": return c.players[p]["dead"].size()
		"spell_mana": return c.players[p]["spell_mana"]
		"mana": return c.players[p]["mana"]
		"gems": return c.players[p]["gems"]
		"levelups": return int(c.players[p]["counters"].get("champion_levelups", 0))
		"fine_items": return ItemRarity.fine_items(c, p)
		"din": return max(0, c.din)
		"season": return c.season
		"masks": return c.players[p]["board"].filter(func(u): return u.has("mask_of")).size()
		"attackers": return c.attacks.size() if c.attacking_player == p else 0
	c.fail("Unknown count: " + str(what))
	return 0

# ---------- conditions ----------
static func conditions_met(c, conditions, ctx):
	for cond in conditions:
		if not condition(c, cond, ctx):
			return false
	return true

static func condition(c, cond, ctx):
	var ev = c.find_unit(ctx.get("event_unit", -1))
	var p = ctx["player"]
	match cond["type"]:
		"damage_is_noncombat":
			return ctx.get("noncombat", false)
		"event_unit_is_champion":
			return ev != null and c.is_champion(ev)
		"event_unit_has_keyword":
			if ev == null:
				return ctx.get("event_keywords", []).has(cond["keyword"])   # a unit that just died
			return c.has_kw(ev, cond["keyword"])
		"event_is_other":
			return ctx.get("event_unit", -1) != ctx.get("source", -2)
		"event_card_is":
			return c.db.base_of(_event_card(c, ctx)) == cond["card"]
		"event_card_type":
			var id = _event_card(c, ctx)
			return id != "" and c.card(id)["type"] == cond["card_type"]
		"event_card_subtype":
			var sid = _event_card(c, ctx)
			return sid != "" and c.card(sid).get("subtypes", []).has(cond.get("subtype", ""))
		"event_unit_survives":
			return ev != null and c.health_of(ev) > 0
		"event_unit_is_ally":
			return ev != null and ev["owner"] == p
		"source_is_champion":
			var s = c.find_unit(ctx.get("source", -1))
			return s != null and c.is_champion(s)
		"source_is_attacking":
			for a in c.attacks:
				if a["attacker"] == ctx.get("source", -1):
					return true
			return false
		"event_card_is_champion":
			var cid = _event_card(c, ctx)
			return cid != "" and c.db.cards.has(cid) and c.card(cid).get("champion", false)
		"event_unit_has_stacks":
			if ev == null:
				return int(ctx.get("event_stacks", {}).get(cond["keyword"], 0)) >= value(c, cond.get("value", 1), ctx)
			return c.stacks_of(ev, cond["keyword"]) >= value(c, cond.get("value", 1), ctx)
		"champion_on_board":
			for u in c.players[p]["board"]:
				if c.is_champion(u) and (not cond.has("card") or c.db.base_of(u["card"]) == cond["card"] or c.card(u["card"]).get("base", "") == cond["card"]):
					return true
			return false
		"compare":
			var a = value(c, cond["left"], ctx)
			var b = value(c, cond["right"], ctx)
			match cond.get("op", ">="):
				">=": return a >= b
				">": return a > b
				"<=": return a <= b
				"<": return a < b
				"==": return a == b
				"!=": return a != b
			return false
		"on_beat":
			# Cadence: the card being played is On the Beat (Combat._cadence).
			return c.players[p].get("on_beat", false)
		"season_is":
			return c.season >= 0 and c.SEASONS[c.season].to_lower() == str(cond.get("season", "")).to_lower()
		"counter_at_least":
			return value(c, {"counter": cond["counter"], "scope": cond.get("scope", "game")}, ctx) >= value(c, cond["value"], ctx)
		"round_at_least":
			return c.round_num >= int(cond["value"])
		"event_rarity_at_least":
			# A Talisman's roll (talisman_rolled): 0 common, 1 rare, 2 epic, 3 legendary.
			return int(ctx.get("rarity", -1)) >= ItemRarity.rank(cond.get("rarity", "common"))
		"took_path":
			# Branching level-ups: a champion on this side levelled up along that path this battle.
			return c.players[p].get("paths", []).has(str(cond.get("path", "")))
		"chance":
			return c.rng.next_int(100) < int(cond["percent"])
		"not":
			return not condition(c, cond["condition"], ctx)
		"any":
			for sub in cond["conditions"]:
				if condition(c, sub, ctx):
					return true
			return false
	c.fail("Unknown condition: " + str(cond["type"]))
	return false

static func _event_card(c, ctx):
	if ctx.has("event_card"):
		return ctx["event_card"]
	var ev = c.find_unit(ctx.get("event_unit", -1))
	return ev["card"] if ev != null else ""

# ---------- targets ----------
static func targets(c, spec, ctx):
	var p = ctx["player"]
	match spec:
		"chosen":
			return [ctx.get("target", -1)]
		"chosen2", "chosen3":
			# the second or third pick of a multi-target spell (-1 when it was lost)
			var picks = ctx.get("targets", [])
			var at = 1 if spec == "chosen2" else 2
			return [picks[at]] if at < picks.size() else []
		"all_chosen":
			var picks = ctx.get("targets", [ctx.get("target", -1)])
			return picks.filter(func(t): return t != -1)
		"self":
			return [ctx.get("source", -1)]
		"event_unit":
			return [ctx.get("event_unit", -1)]
		"all_allies":
			return c.board_ids(p)
		"all_enemies":
			return c.board_ids(1 - p)
		"all_units":
			return c.board_ids(p) + c.board_ids(1 - p)
		"other_allies":
			var ids = c.board_ids(p)
			ids.erase(ctx.get("source", -1))
			return ids
		"all_equipped_allies":
			return c.equipped_ids(p)
		"all_ally_landmarks":
			return c.landmark_ids(p)
		"all_enemy_landmarks":
			return c.landmark_ids(1 - p)
		"random_enemy":
			return _random_one(c, c.board_ids(1 - p))
		"random_ally":
			return _random_one(c, c.board_ids(p))
		"ally_champions":
			return c.board_ids(p).filter(func(uid): return c.is_champion(c.find_unit(uid)))
		# Six-star rework: enemies with a status, and your allies in the current attack.
		"frostbitten_enemies":
			return c.board_ids(1 - p).filter(func(uid): return c.find_unit(uid).get("frozen", false))
		"stunned_enemies":
			return c.board_ids(1 - p).filter(func(uid): return c.find_unit(uid).get("stunned", false))
		"attacking_allies":
			var ids = []
			for a in c.attacks:
				if c.attacking_player == p and c.find_unit(a["attacker"]) != null:
					ids.append(a["attacker"])
			return ids
		"strongest_ally":
			return _extreme(c, c.board_ids(p), true)
		"weakest_ally":
			return _extreme(c, c.board_ids(p), false)
		"strongest_other_ally":
			return _extreme(c, _other_allies(c, p, ctx), true)
		"weakest_other_ally":
			return _extreme(c, _other_allies(c, p, ctx), false)
		"strongest_enemy":
			return _extreme(c, c.board_ids(1 - p), true)
		"weakest_enemy":
			return _extreme(c, c.board_ids(1 - p), false)
		# Followers: units that are not champions.
		"strongest_enemy_follower":
			return _extreme(c, _followers(c, 1 - p), true)
		"weakest_enemy_follower":
			return _extreme(c, _followers(c, 1 - p), false)
		"random_enemy_follower":
			return _random_one(c, _followers(c, 1 - p))
		"weakest_ally_follower":
			return _extreme(c, _followers(c, p), false)
		"own_nexus":
			return ["nexus%d" % p]
		"enemy_nexus":
			return ["nexus%d" % (1 - p)]
		"summoned":
			var sid = ctx.get("summoned", -1)
			return [sid] if c.find_unit(sid) != null else []
		"all_ally_masks":
			return c.board_ids(p).filter(func(uid): return c.find_unit(uid).has("mask_of"))
		"enemy_reflections":
			return c.board_ids(1 - p).filter(func(uid): return int(c.find_unit(uid).get("reflector", -1)) == p)
	c.fail("Unknown target: " + str(spec))
	return []

# Your units other than the source, the chosen target and (inside a graft) the donor.
static func _other_allies(c, p, ctx):
	var skip = [ctx.get("source", -1), ctx.get("target", -1), ctx.get("exclude", -1)]
	return c.board_ids(p).filter(func(uid): return not skip.has(uid))

static func _followers(c, side):
	return c.board_ids(side).filter(func(uid): return not c.is_champion(c.find_unit(uid)))

static func _random_one(c, ids):
	return [] if ids.is_empty() else [ids[c.rng.next_int(ids.size())]]

# Highest (or lowest) power; ties go to the unit played first, so results are deterministic.
static func _extreme(c, ids, highest):
	var best = -1
	var best_power = 0
	for uid in ids:
		var pw = c.power_of(c.find_unit(uid))
		if best == -1 or (highest and pw > best_power) or (not highest and pw < best_power):
			best = uid
			best_power = pw
	return [] if best == -1 else [best]

# ---------- effects ----------
# Ops whose amount is a size the Power Fantasy level scales (Combat.effect_amount). Draws, mana and counts never scale.
const SCALED_OPS = ["damage", "heal", "drain", "forge"]
const TARGETED_OPS = ["damage", "heal", "drain", "buff", "grant_keyword", "remove_keyword", "frostbite", "stun", "kill",
	"advance_countdown", "destroy_landmark", "silence", "recall", "transform", "create_copy", "obliterate", "set_stats", "forge",
	"add_stacks", "cleanse", "steal_unit", "capture", "duel", "swap_stats"]

# Hand positions an effect changes. Picks of one card are deterministic apart from the random one.
static func hand_indices(c, which, p):
	var hand = c.players[p]["hand"]
	var all = range(hand.size())
	match which:
		"hand":
			return all
		"hand_units":
			return all.filter(func(i): return c.card(hand[i])["type"] == "unit")
		"hand_spells":
			return all.filter(func(i): return c.card(hand[i])["type"] == "spell")
		"hand_champions":
			return all.filter(func(i): return c.card(hand[i]).get("champion", false))
		"random_hand_card":
			return [] if hand.is_empty() else [c.rng.next_int(hand.size())]
		"newest_hand_card":
			return [] if hand.is_empty() else [hand.size() - 1]
		"costliest_hand_card", "costliest_hand_unit":
			var best = -1
			for i in all:
				if which == "costliest_hand_unit" and c.card(hand[i])["type"] != "unit":
					continue
				if best == -1 or c.card(hand[i])["cost"] > c.card(hand[best])["cost"]:
					best = i
			return [] if best == -1 else [best]
	c.fail("Unknown hand cards: " + str(which))
	return []

# Runs a list of effects in order. When one of them asks a player to choose (Foresee, Conjure), the rest
# of the list waits and runs after the choice (Combat.defer); the rest of the engine carries on.
static func run_list(c, list, ctx, depth = 0):
	for i in range(list.size()):
		run(c, list[i], ctx, depth)
		c._check_deaths()
		if c.choice_open():
			c.defer(list.slice(i + 1), ctx)
			break
	if depth == 0:
		c.close_choices()

static func run(c, effect, ctx, depth = 0):
	if depth > MAX_DEPTH:
		c.fail("Effects nested too deeply")
		return
	if not conditions_met(c, effect.get("conditions", []), ctx):
		return
	var p = ctx["player"]
	var amount = value(c, effect.get("amount", 0), ctx)
	if SCALED_OPS.has(effect["op"]):
		amount = c.effect_amount(p, amount, ctx)
	match effect["op"]:
		"draw":
			# side "enemy": the opponent draws. card: draw that card from the deck (if there is one).
			var who = 1 - p if effect.get("side", "own") == "enemy" else p
			# unless_in_hand: nothing is drawn when a champion card is already in that hand (the level reward
			# "start with your champion in hand" must not add a second copy to a 5-star power's draw).
			if effect.get("unless_in_hand", false) and c.players[who]["hand"].any(func(id): return c.card(id).get("champion", false)):
				amount = 0
			for i in range(amount):
				var wanted = effect.get("card", "")
				# champion: true draws the first champion card in the deck (nothing if there is none).
				if effect.get("champion", false):
					wanted = ""
					for id in c.players[who]["deck"]:
						if c.card(id).get("champion", false):
							wanted = c.db.base_of(id)
							break
					if wanted == "":
						break
				c.draw_card(who, false, wanted)
		"summon":
			# side: "own" (default), "enemy" (a gift for the opponent) or "fewer" (whichever side has fewer units, ties: own).
			var who = p
			match effect.get("side", "own"):
				"enemy":
					who = 1 - p
				"fewer":
					who = 1 - p if c.players[1 - p]["board"].size() < c.players[p]["board"].size() else p
			for i in range(max(1, value(c, effect.get("count", 1), ctx))):
				var su = c.summon(who, effect["card"])
				if su != null:
					ctx["summoned"] = su["uid"]   # target "summoned": the unit this list just summoned (Knotted bonuses)
		"create":
			for i in range(max(1, value(c, effect.get("count", 1), ctx))):
				c.create_in_hand(p, effect["card"])
		"shuffle_into_deck":
			# side "enemy": into the opponent's deck (Hexes and other curse cards). within N: among the top N cards.
			var into_side = 1 - p if effect.get("side", "own") == "enemy" else p
			for i in range(max(1, value(c, effect.get("count", 1), ctx))):
				var deck = c.players[into_side]["deck"]
				var span = deck.size() + 1
				if effect.has("within"):
					span = clamp(value(c, effect["within"], ctx), 1, deck.size() + 1)
				deck.insert(c.rng.next_int(span), effect["card"])
		"rally":
			c.players[p]["attack_token"] = true
		"mill":
			# Removes cards from the top of a deck. An empty deck loses at its next draw.
			var side = 1 - p if effect.get("side", "enemy") == "enemy" else p
			for i in range(amount):
				if c.players[side]["deck"].is_empty():
					break
				c.players[side]["deck"].pop_front()
		"gain_gold":
			# Adventure gold, paid after the battle if you win it (AdventureRun.finish_combat); counts gold_gained.
			var store = c.players[p]["persist"]["counters"]
			store["gold_won"] = int(store.get("gold_won", 0)) + max(0, amount)
			c._count(p, "gold_gained", max(0, amount))
		"win_game":
			c.declare_winner(p, effect.get("reason", "special victory"))
		"refill_mana":
			c.players[p]["mana"] = min(c.players[p]["gems"], c.players[p]["mana"] + amount)
		"gain_gem":
			c.players[p]["gems"] = min(10, c.players[p]["gems"] + amount)
		"tax":
			# Raises the cost of cards in the enemy's hand (cards: a hand selector read on the enemy side). Counter "tithed".
			var foe = 1 - p
			var picked = hand_indices(c, effect.get("cards", "random_hand_card"), foe)
			for i in picked:
				c.change_hand_card(foe, i, max(0, amount), 0, 0)
			c._count(p, "tithed", picked.size())
		"shatter_gem":
			# The enemy loses mana gems (never below 1); unspent mana above the new gem count goes too. Counter "gems_shattered".
			var them = c.players[1 - p]
			var lost = min(max(0, amount), max(0, them["gems"] - 1))
			them["gems"] -= lost
			them["mana"] = min(them["mana"], them["gems"])
			c._count(p, "gems_shattered", lost)
		"gain_spell_mana":
			c.players[p]["spell_mana"] = min(c.MAX_SPELL_MANA, c.players[p]["spell_mana"] + amount)
		"revive":
			# Summons the most recently dead allies, newest first. ephemeral: they come back Ephemeral.
			# keep: a ghost; the dead card stays in the grave (the same ally can haunt again).
			var dead = c.players[p]["dead"]
			var keep = effect.get("keep", false)
			for i in range(max(1, value(c, effect.get("count", 1), ctx))):
				if dead.is_empty() or (keep and i >= dead.size()):
					break
				var rid = dead[dead.size() - 1 - i] if keep else dead.pop_back()
				if effect.get("ephemeral", false):
					c.summon_copy(p, rid, true, "")
				else:
					c.summon(p, rid)
		"add_counter":
			if effect.get("scope", "game") == "adventure":
				var store = c.players[p]["persist"]["counters"]
				store[effect["counter"]] = int(store.get(effect["counter"], 0)) + amount
			else:
				# side "enemy": the count goes to the other player (a keyword planted on an enemy unit counting for you).
				c._count(1 - p if effect.get("side", "own") == "enemy" else p, effect["counter"], amount)
		"repeat":
			var times = min(MAX_REPEAT, value(c, effect.get("times", 1), ctx))
			for i in range(times):
				run_list(c, effect["effects"], ctx, depth + 1)
				if c.choice_open():
					var rest = []
					for k in range(times - i - 1):
						rest.append_array(effect["effects"])
					c.defer(rest, ctx)
					return
		"sequence":
			run_list(c, effect["effects"], ctx, depth + 1)
		"choose_random":
			var options = effect["options"]
			# only_valid: skip options whose first effect's conditions fail (a keyword not learned yet...).
			if effect.get("only_valid", false):
				options = options.filter(func(o): return not o.is_empty() and conditions_met(c, o[0].get("conditions", []), ctx))
			if not options.is_empty():
				run_list(c, options[c.rng.next_int(options.size())], ctx, depth + 1)
		"reduce_cost":
			# card: only copies of that card. deck: true also changes the copies still in your deck (for this battle).
			var only = effect.get("card", "")
			for i in hand_indices(c, effect.get("cards", "hand"), p):
				if only == "" or c.db.base_of(c.players[p]["hand"][i]) == only:
					c.change_hand_card(p, i, -amount, 0, 0)
			if effect.get("deck", false):
				c.change_deck_cards(p, only, -amount)
		"gain_power":
			# Gives this side a power or relic for the rest of the battle (unique: not if it has one already).
			var pid = effect.get("power_id", "")
			if c.db.ability_source(pid) != null and not (effect.get("unique", false) and c.players[p]["powers"].has(pid)):
				c.players[p]["powers"].append(pid)
		"lose_power":
			# Removes one copy of a power (default: the power whose ability is running).
			c.players[p]["powers"].erase(effect.get("power_id", ctx.get("power", "")))
		"buff_hand":
			var pw = c.effect_amount(p, value(c, effect.get("power", 0), ctx), ctx)
			var hp = c.effect_amount(p, value(c, effect.get("health", 0), ctx), ctx)
			for i in hand_indices(c, effect.get("cards", "hand"), p):
				if c.card(c.players[p]["hand"][i])["type"] == "unit":
					c.change_hand_card(p, i, 0, pw, hp)
		"give_item":
			for i in hand_indices(c, effect.get("cards", "hand"), p):
				var added = c.db.with_item(c.players[p]["hand"][i], effect.get("item", ""))
				if added != "":
					c.players[p]["hand"][i] = added
		"discard":
			# side "enemy": your opponent discards (Despair).
			c.discard(1 - p if effect.get("side", "own") == "enemy" else p, amount, effect.get("pick", "cheapest"))
		"execute":
			# Kills each enemy unit with amount Health or less (counter executions); then runs effects once per
			# executed unit (per_kill) with it as event_unit.
			var doomed = []
			for uid in c.board_ids(1 - p):
				var xu = c.find_unit(uid)
				if xu != null and not xu["doomed"] and c.health_of(xu) <= amount:
					xu["doomed"] = true
					doomed.append(uid)
			c._count(p, "executions", doomed.size())
			for uid in doomed:
				var sub = ctx.duplicate()
				sub["event_unit"] = uid
				run_list(c, effect.get("per_kill", []), sub, depth + 1)
		"toss":
			c.toss(p, amount)
		"copy_spell":
			c.copy_spell(p, ctx)
		"copy_to_hand":
			# Creates copies of the event card (the spell cast, card played or card discarded) in your hand,
			# with its items but not its hand changes. amount: the copies cost that much less.
			var ev = c.db.strip_mods(str(_event_card(c, ctx)))
			if ev != "" and c.db.materialize(ev):
				var copy_id = ev if amount <= 0 else c.db.with_mods(ev, -amount)
				for i in range(max(1, value(c, effect.get("count", 1), ctx))):
					c.create_in_hand(p, copy_id if copy_id != "" else ev)
		"foresee":
			c.foresee(p, amount)
		"spend_stacks":
			# Removes all of a stacking keyword from the targets, then runs the effects once per unit
			# with {"spent": n} as the number spent (nothing happens for a unit that had none).
			for t in targets(c, effect.get("target", "self"), ctx):
				var su = c.find_unit(t)
				var n = c.take_stacks(su, effect.get("keyword", ""))
				if n <= 0 and not effect.get("always", false):
					continue
				var sub = ctx.duplicate()
				sub["spent"] = n
				run_list(c, effect.get("effects", []), sub, depth + 1)
		"summon_copy":
			# A copy of the event card (the unit that just died, the card played...).
			c.summon_copy(p, str(_event_card(c, ctx)), effect.get("ephemeral", false), effect.get("without", ""))
		"inherit":
			# The targets take the keywords and stacks of the unit that just died (ally_dies / enemy_dies).
			for t in targets(c, effect.get("target", "self"), ctx):
				c.inherit(c.find_unit(t), ctx.get("event_keywords", []), ctx.get("event_stacks", {}))
		"steal_card":
			for i in range(max(1, amount)):
				c.steal_card(p, effect.get("from", "deck"))
		"recruit":
			var max_cost = value(c, effect["max_cost"], ctx) if effect.has("max_cost") else -1
			for i in range(max(1, value(c, effect.get("count", 1), ctx))):
				c.recruit(p, max_cost, effect.get("subtype", ""))
		"volley":
			c.volley(p, effect.get("card", ""), max(1, value(c, effect.get("count", 1), ctx)), c.effect_amount(p, value(c, effect.get("power", 0), ctx), ctx))
		"graft":
			# Fuses each donor (target) into a receiver (into, default your strongest other ally): the donor is
			# obliterated and the receiver keeps its Power, Health and keywords for good. Nothing happens without a receiver.
			for d in targets(c, effect.get("target", "chosen"), ctx):
				var donor = c.find_unit(d)
				if donor == null or donor["owner"] != p:
					continue
				var sub = ctx.duplicate()
				sub["exclude"] = d
				var into = targets(c, effect.get("into", "strongest_other_ally"), sub)
				if not into.is_empty() and into[0] != d:
					c.graft(donor, c.find_unit(into[0]))
		"din":
			# Stirs the Wyrm (Wenna): the Din starts (at least `at_least`) and moves by amount (effects never wake it).
			c.stir_din(value(c, effect.get("amount", 0), ctx), value(c, effect.get("at_least", 0), ctx))
		"season":
			# Almer: starts the Wheel (Spring) or turns it `amount` seasons on.
			if c.season < 0:
				c.start_season()
			elif value(c, effect.get("amount", 0), ctx) > 0:
				c.turn_season(value(c, effect.get("amount", 1), ctx))
		"masquerade":
			# Sabine: each target unit summons `count` Masks of itself (Combat.masquerade).
			for t in targets(c, effect.get("target", "self"), ctx):
				c.masquerade(c.find_unit(t), max(1, value(c, effect.get("count", 2), ctx)))
		"knot":
			# Tessaly: ties two hand cards into a Knot (pick "cheapest" or "unit_and_spell").
			c.knot_hand(p, effect.get("pick", "cheapest"))
		"gambit":
			# Corisande: its player secretly calls the enemy's next move; `pay` runs at Round End if the call came true.
			c.ask_gambit(p, effect.get("pay", []), ctx)
		"reflect":
			# Each target unit casts its Reflection onto the enemy's board (Combat.reflect).
			for t in targets(c, effect.get("target", "self"), ctx):
				c.reflect(c.find_unit(t))
		"outfit":
			# Gives each target unit a random ladder item of that rarity (Gilda's Outfit).
			for t in targets(c, effect.get("target", "chosen"), ctx):
				ItemRarity.outfit(c, c.find_unit(t), effect.get("rarity", "common"))
		"hone":
			# Raises items on the targets a rarity per step (amount, default 1). See ItemRarity.hone.
			var hu = []
			for t in targets(c, effect.get("target", "all_allies"), ctx):
				var u2 = c.find_unit(t)
				if u2 != null:
					hu.append(u2)
			ItemRarity.hone(c, hu, max(1, amount), effect.get("each", false), effect.get("all_items", false))
		"talisman":
			# Rolls a rarity and blesses an ally (count allies) with its stats and keywords. luck: extra Luck for this roll.
			ItemRarity.use_talisman(c, p, max(1, value(c, effect.get("count", 1), ctx)), value(c, effect.get("luck", 0), ctx))
		"conjure":
			c.conjure(p, effect.get("card_type", ""), effect.get("subtype", ""), value(c, effect["max_cost"], ctx) if effect.has("max_cost") else -1)
		_:
			if TARGETED_OPS.has(effect["op"]):
				var list = targets(c, effect["target"], ctx)
				for t in list:
					# with_keyword: only the units among the targets that have that keyword.
					if effect.has("with_keyword") and typeof(t) == TYPE_INT:
						var tu = c.find_unit(t)
						if tu == null or not c.has_kw(tu, effect["with_keyword"]):
							continue
					# without_keyword: skips the targets that have that keyword (Endure shrugs off Entropy).
					if effect.has("without_keyword") and typeof(t) == TYPE_INT:
						var wu = c.find_unit(t)
						if wu == null or c.has_kw(wu, effect["without_keyword"]):
							continue
					_on_target(c, effect, t, ctx, amount)
					# count_as: a counter that goes up by one for each target the effect reached.
					if effect.has("count_as"):
						c._count(p, effect["count_as"], 1)
			else:
				c.fail("Unknown effect: " + str(effect["op"]))

static func _on_target(c, effect, t, ctx, amount):
	var p = ctx["player"]
	# Masquerade: an enemy effect aimed at a Mask is wasted and the Mask shatters.
	if typeof(t) == TYPE_INT:
		var mu = c.find_unit(t)
		if mu != null and mu.has("mask_of") and mu["owner"] != p:
			c.shatter_mask(mu)
			return
	if typeof(t) == TYPE_STRING:
		var side = 0 if t == "nexus0" else 1
		if effect["op"] in ["damage", "drain"] and amount > 0:
			c.fx.append({"t": "zap", "p": p, "src": ctx.get("source", -1), "nexus": side, "amount": amount})   # UI only (battle_fx.gd)
		match effect["op"]:
			"damage":
				c.damage_nexus(side, amount)
			"heal":
				var before = c.players[side]["nexus"]
				c.heal_nexus(side, amount)
				if c.players[side]["nexus"] > before and side == p:
					c.healed(p, -1)
			"drain":
				c.heal_nexus(p, c.damage_nexus(side, amount))
		return
	if effect["op"] == "advance_countdown":
		c.advance_countdown(c.find_landmark(t), amount)
		return
	if effect["op"] == "destroy_landmark":
		c.destroy_landmark(c.find_landmark(t))
		return
	var u = c.find_unit(t)
	if u == null:
		return
	if effect["op"] in ["damage", "drain"] and amount > 0:
		c.fx.append({"t": "zap", "p": p, "src": ctx.get("source", -1), "dst": u["uid"], "amount": amount})   # UI only (battle_fx.gd)
	match effect["op"]:
		"damage":
			c.damage_unit(u, amount, true)
		"heal":
			var healed = min(u["damage"], max(0, amount))
			u["damage"] -= healed
			if healed > 0 and u["owner"] == p:
				c.healed(p, u["uid"])
		"drain":
			c.heal_nexus(p, c.damage_unit(u, amount, true))
		"buff":
			var suffix = "" if effect.get("duration", "round") == "permanent" else "_temp"
			u["power" + suffix] += c.effect_amount(p, value(c, effect.get("power", 0), ctx), ctx)
			u["health" + suffix] += c.effect_amount(p, value(c, effect.get("health", 0), ctx), ctx)
		"set_stats":
			if effect.has("power"):
				u["power"] = value(c, effect["power"], ctx)
				u["power_temp"] = 0
			if effect.has("health"):
				u["health"] = max(1, value(c, effect["health"], ctx))
				u["health_temp"] = 0
				u["damage"] = 0
		"grant_keyword":
			var list = "keywords" if effect.get("duration", "permanent") == "permanent" else "keywords_temp"
			# A permanent grant of a stacking keyword adds stacks (amount, default 1).
			if list == "keywords" and c.is_stacking(effect["keyword"]):
				c.add_stacks(u, effect["keyword"], max(1, value(c, effect.get("amount", 1), ctx)))
			elif not u[list].has(effect["keyword"]):
				u[list].append(effect["keyword"])
			if effect["keyword"] == "rivalry" and c.rival_of(u) == null:
				c.mark_rival(u)
		"remove_keyword":
			c._remove_kw(u, effect["keyword"])
		"frostbite":
			if c.has_kw(u, "titanic"):
				return
			u["frozen"] = true
			if u["owner"] != p:
				c.frostbit_enemy(p, u["uid"])
		"stun":
			if c.has_kw(u, "titanic"):
				return
			u["stunned"] = true
			c.remove_from_combat(u["uid"])
		"forge":
			c.forge(u, max(1, amount))
		"kill":
			u["doomed"] = true
		"silence":
			c.silence(u)
		"recall":
			c.recall(u)
		"obliterate":
			c.obliterate(u)
		"transform":
			c.transform(u, effect["card"])
		"create_copy":
			c.create_in_hand(p, u["card"])
		"add_stacks":
			# Adds (or with a negative amount removes) stacks of a stacking keyword.
			c.add_stacks(u, effect["keyword"], amount)
		"cleanse":
			# Removes harmful keywords (keywords.json "harmful": true, with their stacks), Frostbite and Stun.
			for kw in c.keywords_of(u):
				if c.db.keywords.has(kw) and c.db.keywords[kw].get("harmful", false):
					c._remove_kw(u, kw)
			u["frozen"] = false
			u["stunned"] = false
		"steal_unit":
			# until "round_end": a borrowed unit (a puppet) that goes home at Round End.
			# mark: a keyword the unit wears this round (Puppet), so cards can tell borrowed units apart.
			c.steal_unit(p, u, effect.get("until", ""), effect.get("mark", ""))
		"swap_stats":
			# Invert: the unit's Power and Health trade places (its damage is healed, this round's buffs fold in).
			c.swap_stats(u, p)
		"duel":
			# The fighter (default: the unit with this ability) strikes the target first. If the target dies, the fighter
			# wins (counter duels_won, then on_win runs with the fighter as event_unit); otherwise the target strikes back.
			var fs = targets(c, effect.get("fighter", "self"), ctx)
			var f = c.find_unit(fs[0]) if not fs.is_empty() else null
			if f == null or f["doomed"] or f["uid"] == u["uid"]:
				return
			c.fx.append({"t": "strike", "src": f["uid"], "dst": u["uid"], "amount": c.damage_unit(u, c.power_of(f), true), "hp": c.health_of(u), "card": f["card"]})
			if u["doomed"] or c.health_of(u) <= 0:
				var wctx = ctx.duplicate()
				wctx["event_unit"] = f["uid"]
				run_list(c, effect.get("on_win", []), wctx, 1)
				c.won_duel(p, f["uid"])
			elif c.power_of(u) > 0:
				c.fx.append({"t": "strike", "src": u["uid"], "dst": f["uid"], "amount": c.damage_unit(f, c.power_of(u), true), "hp": c.health_of(f), "card": u["card"]})
		"capture":
			# holder (default: the unit with this ability) keeps the target until it leaves play
			var held = targets(c, effect.get("holder", "self"), ctx)
			c.capture(c.find_unit(held[0]) if not held.is_empty() else null, u)

# How many hand cards an effect would change, without rolling the random pick (for the AI).
static func hand_indices_preview(c, which, p):
	if which == "random_hand_card":
		return min(1, c.players[p]["hand"].size())
	return hand_indices(c, which, p).size()
