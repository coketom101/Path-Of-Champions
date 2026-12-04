extends RefCounted
# AI personalities: weight tables that steer the same reusable evaluation (ai_player.gd) toward a playstyle.
# No personality has scripted moves; each only changes how much the AI cares about each part of a position.
#
# Weights (1.0 = neutral):
#   aggression  - how much damage to the enemy Nexus is worth, and how much risk an attack may carry
#   safety      - how much its own Nexus health is worth, and how readily it blocks
#   board       - value of units on the board
#   cards       - value of cards in hand (card advantage)
#   removal     - how readily it spends removal on small targets (low = saves removal for threats)
#   hold        - how strongly it keeps Fast/Burst combat tricks for combat instead of casting them early
#   landmark    - value of landmarks and countdowns
#   equipment   - value of equipment and equipped units
#   champion    - value of champions, their level-up progress and keeping them alive
#   spells      - value of spell mana, draws, Foresee and spell copies (combo decks)
#   chump       - willingness to block with a unit that dies without killing
#   landmark_cap - how many landmarks it keeps before it stops playing more
const BASE = {"aggression": 1.0, "safety": 1.0, "board": 1.0, "cards": 1.0, "removal": 1.0, "hold": 1.0,
	"landmark": 1.0, "equipment": 1.0, "champion": 1.0, "spells": 1.0, "chump": 1.0, "landmark_cap": 2}

const STYLES = {
	"midrange": {},
	"aggressive": {"aggression": 1.6, "safety": 0.7, "cards": 0.8, "hold": 0.6, "chump": 0.5, "removal": 1.2},
	"defensive": {"aggression": 0.6, "safety": 1.5, "board": 1.15, "chump": 1.6, "hold": 1.3},
	"control": {"aggression": 0.8, "safety": 1.3, "cards": 1.5, "removal": 0.6, "hold": 1.6, "spells": 1.2},
	"combo": {"aggression": 0.8, "cards": 1.3, "spells": 1.8, "hold": 1.2, "safety": 1.1},
	"landmark": {"landmark": 2.0, "safety": 1.2, "landmark_cap": 4, "aggression": 0.9},
	"equipment": {"equipment": 2.0, "board": 1.1, "aggression": 1.1},
	"champion": {"champion": 2.0, "aggression": 1.0, "safety": 1.1},
	# Bosses adapt: they start from the archetype their deck shows (ai_player.deck_style) and switch between
	# racing and walling up by who is winning the damage race (see ai_player._boss_weights).
	"boss": {"champion": 1.4, "safety": 1.1, "cards": 1.1, "hold": 1.2},
	# Picks the archetype from its own deck when the battle starts.
	"auto": {},
}

# The playstyle weights for a personality id; unknown ids play as midrange.
static func weights(style, extra = {}):
	var w = BASE.duplicate()
	for k in STYLES.get(style, {}):
		w[k] = STYLES[style][k]
	# Encounters may tune a personality further with "ai_weights": {name: number}.
	if typeof(extra) == TYPE_DICTIONARY:
		for k in extra:
			if w.has(k) and (typeof(extra[k]) == TYPE_INT or typeof(extra[k]) == TYPE_FLOAT):
				w[k] = float(extra[k])
	return w

# Blends a second set of weights into w (t = 0 keeps w, 1 takes the other).
static func blend(w, other, t):
	var out = w.duplicate()
	for k in other:
		if out.has(k):
			out[k] = lerp(float(out[k]), float(other[k]), t)
	return out
