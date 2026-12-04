extends RefCounted
# Combat outcome preview: what the fight you are setting up will do if nobody casts anything more.
# Runs the battle forward on Combat.clone() and compares: which units take damage or die, and how much each
# Nexus loses. Only public actions are taken on the clone (your attack or blocks, the other side declaring no
# blocks, both sides passing), so it never acts on the opponent's hidden cards.
#   attack planning (attack_group chosen, not yet attacking): the enemy is assumed not to block ("if unblocked")
#   defending (your blocks assigned): the attacks as they stand with your blocks
#   blocks set (combat_response): the fight as it stands
#   spells waiting (main phase, stack not empty): what they do if you let them resolve now
# Returns {} when there is nothing to preview, else {"mode", "units": {uid: {"dmg", "dies"}}, "nexus": [loss0, loss1]}.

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
	var units = {}
	for p in range(2):
		for u in game.players[p]["board"]:
			var after = sim.find_unit(u["uid"])
			var was = game.health_of(u)
			if after == null:
				units[u["uid"]] = {"dmg": was, "dies": true}
			elif sim.health_of(after) < was:
				units[u["uid"]] = {"dmg": was - sim.health_of(after), "dies": false}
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
