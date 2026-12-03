extends RefCounted
# Data-driven effect resolution. No content is executed as code.
# `c` is the combat engine. `ctx`: {player, source (uid or -1), target, event_unit, noncombat}

static func conditions_met(c, conditions, ctx):
	for cond in conditions:
		var ev = c.find_unit(ctx.get("event_unit", -1))
		match cond["type"]:
			"damage_is_noncombat":
				if not ctx.get("noncombat", false):
					return false
			"event_unit_is_champion":
				if ev == null or not c.is_champion(ev):
					return false
			"event_unit_has_keyword":
				if ev == null or not c.has_kw(ev, cond["keyword"]):
					return false
			_:
				c.fail("Unknown condition: " + str(cond["type"]))
				return false
	return true

static func targets(c, spec, ctx):
	var p = ctx["player"]
	match spec:
		"chosen":
			return [ctx.get("target", -1)]
		"self":
			return [ctx.get("source", -1)]
		"event_unit":
			return [ctx.get("event_unit", -1)]
		"all_allies":
			return c.board_ids(p)
		"all_enemies":
			return c.board_ids(1 - p)
		"all_equipped_allies":
			return c.equipped_ids(p)
		"all_ally_landmarks":
			return c.landmark_ids(p)
		"all_enemy_landmarks":
			return c.landmark_ids(1 - p)
		"random_enemy":
			var ids = c.board_ids(1 - p)
			return [] if ids.is_empty() else [ids[c.rng.next_int(ids.size())]]
		"own_nexus":
			return ["nexus%d" % p]
		"enemy_nexus":
			return ["nexus%d" % (1 - p)]
	c.fail("Unknown target: " + str(spec))
	return []

static func run(c, effect, ctx):
	if not conditions_met(c, effect.get("conditions", []), ctx):
		return
	var p = ctx["player"]
	var amount = int(effect.get("amount", 0))
	match effect["op"]:
		"draw":
			for i in range(amount):
				c.draw_card(p)
		"summon":
			c.summon(p, effect["card"])
		"create":
			c.add_to_hand(p, effect["card"])
		"rally":
			c.players[p]["attack_token"] = true
		"refill_mana":
			c.players[p]["mana"] = min(c.players[p]["gems"], c.players[p]["mana"] + amount)
		"gain_gem":
			c.players[p]["gems"] = min(10, c.players[p]["gems"] + amount)
		"damage", "heal", "drain", "buff", "grant_keyword", "frostbite", "stun", "kill", "advance_countdown", "destroy_landmark":
			for t in targets(c, effect["target"], ctx):
				_on_target(c, effect, t, ctx)
		_:
			c.fail("Unknown effect: " + str(effect["op"]))

static func _on_target(c, effect, t, ctx):
	var p = ctx["player"]
	var amount = int(effect.get("amount", 0))
	if typeof(t) == TYPE_STRING:
		var side = 0 if t == "nexus0" else 1
		match effect["op"]:
			"damage":
				c.damage_nexus(side, amount)
			"heal":
				c.heal_nexus(side, amount)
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
	match effect["op"]:
		"damage":
			c.damage_unit(u, amount, true)
		"heal":
			u["damage"] = max(0, u["damage"] - amount)
		"drain":
			c.heal_nexus(p, c.damage_unit(u, amount, true))
		"buff":
			var suffix = "" if effect.get("duration", "round") == "permanent" else "_temp"
			u["power" + suffix] += int(effect.get("power", 0))
			u["health" + suffix] += int(effect.get("health", 0))
		"grant_keyword":
			var list = "keywords" if effect.get("duration", "permanent") == "permanent" else "keywords_temp"
			if not u[list].has(effect["keyword"]):
				u[list].append(effect["keyword"])
		"frostbite":
			u["frozen"] = true
		"stun":
			u["stunned"] = true
			c.remove_from_combat(u["uid"])
		"kill":
			u["doomed"] = true
