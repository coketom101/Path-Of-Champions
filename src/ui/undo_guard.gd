extends RefCounted
# Take back (no UI, tested): the one-step undo adventures allow. A move can be taken back only while it revealed
# nothing and the opponent has not answered it:
#   - it is your own last move (only passes, by either side, may have followed it);
#   - since it, nothing hidden came out: the random stream is where it was, both decks are as they were and the
#     enemy hand has not changed (no draws, no random picks, no enemy plays).
# Mulligans can never be taken back. Taking a move back rebuilds the battle from its seed without that move
# (main._rebuild), so it is deterministic and goes through Combat.apply like everything else.
# main.gd marks the state just before each of your moves (mark) and asks safe_index whether that move can go.

# What a move must not change for it to be taken back. `me` is your side.
static func signature(game, me) -> String:
	var foe = 1 - me
	return var_to_str([int(game.rng.state), game.players[me]["deck"], game.players[foe]["deck"], game.players[foe]["hand"]])

# Taken just before your move is applied.
static func mark(game, me) -> Dictionary:
	return {"size": game.history.size(), "sig": signature(game, me)}

# The history index of the move that can be taken back, or -1.
static func safe_index(game, marked, me) -> int:
	if game == null or typeof(marked) != TYPE_DICTIONARY or marked.is_empty() or game.phase == "over":
		return -1
	var i = int(marked.get("size", -1))
	var h = game.history
	if i < 0 or i >= h.size():
		return -1
	var a = h[i]
	if int(a.get("player", -1)) != me or str(a.get("type", "")) in ["mulligan", "sandbox"]:
		return -1
	for j in range(i + 1, h.size()):
		if str(h[j].get("type", "")) != "pass":
			return -1
	if signature(game, me) != str(marked.get("sig", "")):
		return -1
	return i
