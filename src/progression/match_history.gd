extends RefCounted
# Match history (no UI, tested): every finished battle with who played, the result, and what is needed to watch it
# again (the battle config, its seed and every action). Kept per profile in "<profile>_matches.json", newest first,
# up to MAX_MATCHES. Used by src/ui/history_screen.gd; main.gd records a battle when it ends.
const MAX_MATCHES = 50
const KIND_NAMES = {"adventure": "Adventure", "local": "Play local", "hotseat": "Hotseat", "set": "Set battle",
	"sandbox": "Sandbox", "custom": "Custom battle", "tournament": "Tournament"}

var saves
var profile_id = "default"
var matches = []

func _init(save_system, profile = "default"):
	saves = save_system
	profile_id = profile
	load_all()

func _file():
	return profile_id + "_matches"

func load_all():
	matches = []
	var data = saves._read(saves._path(_file()))
	if data == null:
		data = saves._read(saves._path(_file()) + ".bak")
	if typeof(data) == TYPE_DICTIONARY and typeof(data.get("matches")) == TYPE_ARRAY:
		for m in data["matches"]:
			if typeof(m) == TYPE_DICTIONARY and m.has("winner"):
				matches.append(saves._ints(m))

func save_all():
	return saves.save(_file(), {"save_version": 1, "matches": matches})

func add(entry):
	matches.push_front(entry)
	while matches.size() > MAX_MATCHES:
		matches.pop_back()
	save_all()

func clear():
	matches = []
	save_all()

# "win", "loss" or "draw" for you; in hotseat ("you" is -1) the side that won: "p1", "p2" or "draw".
static func result_of(m):
	var w = int(m.get("winner", 2))
	if w not in [0, 1]:
		return "draw"
	var you = int(m.get("you", 0))
	if you < 0:
		return "p1" if w == 0 else "p2"
	return "win" if w == you else "loss"

# Filters: deck ("" any; matches either side's deck id), result ("" any, "win", "loss", "draw"), kind ("" any).
func filtered(deck = "", result = "", kind = ""):
	var out = []
	for m in matches:
		if deck != "" and not m.get("sides", []).any(func(s): return str(s.get("deck", "")) == deck):
			continue
		if result != "" and result_of(m) != result:
			continue
		if kind != "" and str(m.get("kind", "")) != kind:
			continue
		out.append(m)
	return out

# Decks seen in the history: [[id, name]], by name.
func decks_seen():
	var seen = {}
	for m in matches:
		for s in m.get("sides", []):
			var id = str(s.get("deck", ""))
			if id != "":
				seen[id] = str(s.get("deck_name", id))
	var out = []
	for id in seen:
		out.append([id, seen[id]])
	out.sort_custom(func(a, b): return a[1] < b[1])
	return out

static func stats(list):
	var out = {"games": list.size(), "win": 0, "loss": 0, "draw": 0, "rounds": 0.0}
	for m in list:
		var r = result_of(m)
		if out.has(r):
			out[r] += 1
		out["rounds"] += float(m.get("rounds", 0))
	if not list.is_empty():
		out["rounds"] /= list.size()
	return out
