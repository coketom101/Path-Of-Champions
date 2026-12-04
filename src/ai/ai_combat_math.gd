extends RefCounted
# Combat arithmetic for the AI, from public board state only. Predicts what one attacker and one blocker do to
# each other with the keywords that change a strike (Quick Attack, Double Attack, Tough, Barrier, Overwhelm,
# Deathless, Thorns, Formidable, Rivalry, Ephemeral), so the AI can judge trades without playing them out.
# The engine (combat.gd) stays the source of truth: Hard checks its plans on Combat.clone().

# Worth of a keyword on a unit when keywords.json gives no "ai_value". Combat keywords are worth more on a
# unit that can use them; curses and drawbacks are negative.
const KEYWORD_VALUES = {
	"elusive": 2.0, "overwhelm": 0.8, "quick_attack": 1.2, "double_attack": 2.2, "tough": 1.0, "barrier": 1.2,
	"spellshield": 1.2, "regeneration": 1.2, "lifesteal": 1.0, "fearsome": 1.0, "challenger": 1.0, "scout": 0.6,
	"fury": 1.0, "deathless": 1.8, "formidable": 0.6, "titanic": 0.6, "brash": 0.8, "spirit": 0.3, "impact": 0.8,
	"hallowed": 0.5, "last_breath": 0.6, "fated": 0.3, "gloom": 0.6, "deep": 0.6, "augment": 0.5, "evolve": 0.6,
	"lurk": 0.3, "support": 0.6, "attune": 0.2,
	"ephemeral": -1.0, "immobile": -2.0, "cant_block": -0.8, "vulnerable": -1.5, "corrupted": -1.5,
}

static func keyword_worth(c, kw):
	var info = c.db.keywords.get(kw, {})
	if info.has("ai_value"):
		return float(info["ai_value"])
	return float(KEYWORD_VALUES.get(kw, 0.5))

# One side of a fight: [hp, barrier, tough, deathless, thorns] (an array is cheaper than a dictionary here).
static func _body(c, u, extra_hp):
	return [c.health_of(u) + extra_hp, c.has_kw(u, "barrier"), c.has_kw(u, "tough"), c.has_kw(u, "deathless"),
		c.stacks_of(u, "thorns") if c.has_kw(u, "thorns") else 0]

# Applies `amount` of strike damage to a body; returns the damage dealt.
static func _hit(body, amount):
	if amount <= 0:
		return 0
	if body[1]:
		body[1] = false
		return 0
	if body[2]:
		amount -= 1
	if amount <= 0:
		return 0
	body[0] -= amount
	return amount

static func _dead(body):
	if body[0] > 0:
		return false
	if body[3]:
		body[3] = false
		body[0] = 1
		return false
	return true

# What happens when `att` attacks and `blk` blocks (blk may be null: an unblocked attack).
# Returns {att_dies, blk_dies, nexus (damage to the defender's Nexus)}.
# att_bonus/blk_bonus let callers ask "what if this unit had +X|+Y" (combat tricks).
static func duel(c, att, blk, att_bonus = Vector2i.ZERO, blk_bonus = Vector2i.ZERO):
	if blk == null:
		var dmg = unblocked_damage(c, att)
		if att_bonus.x != 0 and dmg > 0:
			dmg += att_bonus.x * (2 if c.has_kw(att, "double_attack") else 1)
		return {"att_dies": c.has_kw(att, "ephemeral") and dmg > 0, "blk_dies": false, "nexus": max(0, dmg)}
	var ap = 0 if att["frozen"] else max(0, c.strike_power(att) + att_bonus.x)
	var bp = 0 if blk["frozen"] else max(0, c.strike_power(blk) + blk_bonus.x)
	if att.get("rival", -1) == blk["uid"] and c.has_kw(att, "rivalry"):
		ap *= 2
	if blk.get("rival", -1) == att["uid"] and c.has_kw(blk, "rivalry"):
		bp *= 2
	var quick = c.has_kw(att, "quick_attack")
	var twice = c.has_kw(att, "double_attack")
	var overwhelm = c.has_kw(att, "overwhelm")
	var a = _body(c, att, att_bonus.y)
	var b = _body(c, blk, blk_bonus.y)
	var nexus = 0
	var strikes = 2 if twice else 1
	var att_dead = false
	var blk_dead = false
	if quick or twice:
		nexus += _att_strike(a, b, ap, overwhelm)
		blk_dead = _dead(b)
		if not blk_dead:
			_blk_strike(a, b, bp)
		att_dead = _dead(a)
		if twice and not att_dead and not blk_dead:
			nexus += _att_strike(a, b, ap, overwhelm)
			blk_dead = _dead(b)
	else:
		nexus += _att_strike(a, b, ap, overwhelm)
		_blk_strike(a, b, bp)
		blk_dead = _dead(b)
		att_dead = _dead(a)
	if c.has_kw(att, "impact") and ap > 0:
		nexus += 1
	return {"att_dies": att_dead or c.has_kw(att, "ephemeral"), "blk_dies": blk_dead, "nexus": nexus}

static func _att_strike(a, b, ap, overwhelm):
	if ap <= 0:
		return 0
	var to_blocker = ap
	var excess = 0
	if overwhelm:
		var needed = max(0, b[0]) + (1 if b[2] else 0)
		if b[1]:
			needed = ap
		excess = max(0, ap - needed)
		to_blocker = ap - excess
	_hit(b, to_blocker)
	if b[4] > 0:
		_hit(a, b[4])
	return excess

static func _blk_strike(a, b, bp):
	if bp <= 0:
		return
	_hit(a, bp)
	if a[4] > 0:
		_hit(b, a[4])

# Damage an attack would deal to the Nexus if nothing blocks it.
static func unblocked_damage(c, att):
	if att["frozen"]:
		return 0
	var ap = c.strike_power(att)
	if ap <= 0:
		return 0
	var per_hit = ap + (1 if c.has_kw(att, "impact") else 0) + (c.stacks_of(att, "sunder") if c.has_kw(att, "sunder") else 0)
	return per_hit * (2 if c.has_kw(att, "double_attack") else 1)
