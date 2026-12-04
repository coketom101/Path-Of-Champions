extends RefCounted
# Combat outcome preview: what the fight you are setting up will do if nobody casts anything more.
# Runs the battle forward on Combat.clone() and compares: which units take damage or die, and how much each
# Nexus loses. Only public actions are taken on the clone (your attack or blocks, the other side declaring no
# blocks, both sides passing), so it never acts on the opponent's hidden cards.
#   attack planning (attack_group chosen, not yet attacking): the enemy is assumed not to block ("if unblocked")
#   defending (your blocks assigned): the attacks as they stand with your blocks
#   blocks set (combat_response): the fight as it stands
#   spells waiting (main phase, stack not empty): what they do if you let them resolve now
# Returns {} when there is nothing to preview, else {"mode", "units": {uid: {"dmg", "dies", ...}}, "nexus": [loss0, loss1],
# "lethal"}. predict_play() does the same for one hand card you are about to play (mode "play"); see compare().

static func predict(game, me, attack_group, blocks):
	if game == null or game.phase == "over" or game.phase == "mulligan" or game.priority != me:
		return {}
	if not game.choices.is_empty():
		return {}
	var sim = game.clone()
	var mode = ""
	if game.phase == "main" and not attack_group.is_empty() and game.can_attack(me):
		var list = []
		for uid in attack_group:
			list.append({"attacker": uid, "challenge": attack_group[uid]})
		if not sim.apply({"type": "attack", "player": me, "attackers": list}):
			return {}
		mode = "attack"
		if not _run_to_end(sim, me, {}):
			return {}
	elif game.phase == "block" and game.attacking_player != me and game.stack.is_empty():
		mode = "block"
		if not _run_to_end(sim, me, blocks):
			return {}
	elif game.phase == "main" and not game.stack.is_empty():
		# spells waiting to resolve: what happens if you let them
		mode = "stack"
		if not sim.apply({"type": "pass", "player": me}):
			return {}
	elif game.phase == "combat_response":
		mode = "fight"
		if not _run_to_end(sim, me, {}):
			return {}
	else:
		return {}
	return compare(game, sim, mode, me)

# What one hand card does if you play it now (on target, when it needs one) and the other side lets it resolve.
# action is the play action you would send: {"type": "play", "player": me, "index": i, "target": uid}.
# During a fight (combat_response) letting the spell resolve also runs the fight, so the preview includes it.
static func predict_play(game, me, action):
	if game == null or game.phase == "over" or game.phase == "mulligan" or game.priority != me:
		return {}
	if not game.choices.is_empty() or not game.can_play(me, action.get("index", -1)):
		return {}
	var sim = game.clone()
	if not sim.apply(action):
		return {}
	if sim.choices.is_empty() and not sim.stack.is_empty() and sim.priority != me and sim.phase != "over":
		sim.apply({"type": "pass", "player": sim.priority})
	return compare(game, sim, "play", me)

# Before/after for every unit on the board now: {"dmg", "dies"} plus, when they happen, "gone" (left the board
# without dying: recalled, obliterated), "heal", "buff" [power, health], "stun" and "frost".
static func compare(game, sim, mode, me):
	var units = {}
	for p in range(2):
		for u in game.players[p]["board"]:
			var after = sim.find_unit(u["uid"])
			var o = {"dmg": 0, "dies": false}
			if after == null:
				var dead_before = game.players[p]["dead"].count(u["card"])
				var dead_after = sim.players[p]["dead"].count(u["card"])
				if dead_after > dead_before:
					o["dies"] = true
					o["dmg"] = game.health_of(u)
				else:
					o["gone"] = true
					# held inside one of the units still on the board (Capture)
					for side in range(2):
						for holder in sim.players[side]["board"]:
							for held in holder.get("captured", []):
								if held["uid"] == u["uid"]:
									o["captured"] = true
				units[u["uid"]] = o
				continue
			var was = game.health_of(u)
			var now = sim.health_of(after)
			if after["damage"] > u["damage"]:
				o["dmg"] = after["damage"] - u["damage"]
			if after["damage"] < u["damage"]:
				o["heal"] = u["damage"] - after["damage"]
			var dp = sim.power_of(after) - game.power_of(u)
			var dh = (now + after["damage"]) - (was + u["damage"])
			if dp != 0 or dh != 0:
				o["buff"] = [dp, dh]
			if after["stunned"] and not u["stunned"]:
				o["stun"] = true
			if after["frozen"] and not u["frozen"]:
				o["frost"] = true
			if o["dmg"] > 0 or o.size() > 2:
				units[u["uid"]] = o
	var nexus = [max(0, game.players[0]["nexus"] - sim.players[0]["nexus"]), max(0, game.players[1]["nexus"] - sim.players[1]["nexus"])]
	return {"mode": mode, "units": units, "nexus": nexus, "lethal": sim.phase == "over" and sim.winner == me}

# Plays the clone until the current combat is over: blocks (or none) for whoever must block, then passes.
static func _run_to_end(sim, me, blocks):
	for i in range(12):
		if sim.phase == "over" or (sim.phase == "main" and sim.attacks.is_empty()):
			return true
		if not sim.choices.is_empty():
			return false
		var p = sim.priority
		var ok = false
		if sim.phase == "block" and sim.stack.is_empty() and p != sim.attacking_player:
			ok = sim.apply({"type": "block", "player": p, "blocks": blocks if p == me else {}})
		else:
			ok = sim.apply({"type": "pass", "player": p})
		if not ok:
			return false
	return false
