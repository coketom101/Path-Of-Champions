extends RefCounted
# Run history (no UI, tested): every finished or abandoned adventure run with its recap (run_recap.history_entry),
# kept per profile in "<profile>_runs.json", newest first, up to MAX_RUNS. main._apply_run_result and
# main.abandon_run add runs; Battles > Runs (src/ui/run_history_screen.gd) lists them.
const MAX_RUNS = 60
const RESULTS = ["won", "lost", "abandoned"]

var saves
var profile_id = "default"
var runs = []

func _init(save_system, profile = "default"):
	saves = save_system
	profile_id = profile
	load_all()

func _file():
	return profile_id + "_runs"

func load_all():
	runs = []
	var data = saves._read(saves._path(_file()))
	if data == null:
		data = saves._read(saves._path(_file()) + ".bak")
	if typeof(data) == TYPE_DICTIONARY and typeof(data.get("runs")) == TYPE_ARRAY:
		for r in data["runs"]:
			if typeof(r) == TYPE_DICTIONARY and r.has("status"):
				runs.append(saves._ints(r))

func save_all():
	return saves.save(_file(), {"save_version": 1, "runs": runs})

func add(entry):
	runs.push_front(entry)
	while runs.size() > MAX_RUNS:
		runs.pop_back()
	save_all()

func clear():
	runs = []
	save_all()

# Filters: champion id ("" any) and result ("" any, "won", "lost", "abandoned").
func filtered(champion = "", result = ""):
	var out = []
	for r in runs:
		if champion != "" and str(r.get("champion", "")) != champion:
			continue
		if result != "" and str(r.get("status", "")) != result:
			continue
		out.append(r)
	return out

# [[champion id, name]] of every champion in the history, in name order.
func champions_seen():
	var seen = {}
	for r in runs:
		var id = str(r.get("champion", ""))
		if id != "" and not seen.has(id):
			seen[id] = str(r.get("champion_name", id))
	var out = []
	for id in seen:
		out.append([id, seen[id]])
	out.sort_custom(func(a, b): return a[1] < b[1])
	return out

# Totals for a list of runs: runs, won, lost, abandoned, battles won, damage dealt, best hit.
static func stats(list) -> Dictionary:
	var out = {"runs": list.size(), "won": 0, "lost": 0, "abandoned": 0, "battles_won": 0, "dealt": 0, "best_hit": 0}
	for r in list:
		var s = str(r.get("status", ""))
		if out.has(s):
			out[s] += 1
		out["battles_won"] += int(r.get("stats", {}).get("wins", 0))
		out["dealt"] += int(r.get("totals", {}).get("dealt", 0))
		out["best_hit"] = max(out["best_hit"], int(r.get("totals", {}).get("best_hit", 0)))
	return out
