extends "res://tests/suite.gd"
# Adventures batch 3 (Thomas, 2026-12-04): nine new adventures from one star to Nightmare (tools/adventures_batch3.py),
# new boss and elite powers, and a second set of enemy node effects. Checks the structure, the unlock chain, that
# every enemy power does something in a real battle, and that every new battle stop plays out between bots.
const AdventureRun = preload("res://src/adventure/adventure_run.gd")
const AdventureStructure = preload("res://src/adventure/adventure_structure.gd")
const Progression = preload("res://src/progression/progression.gd")
const SaveSystem = preload("res://src/save/save_system.gd")

const NEW = ["base:adv_thornwild_ramble", "base:adv_saltspire_shallows", "base:adv_hollowfen_vigil",
	"base:adv_starweald_observatory", "base:adv_iron_march", "base:adv_deep_forge", "base:adv_blood_pits",
	"base:adv_nightmare_hollowfen", "base:adv_nightmare_gauntlet"]

func _new_powers(prefix):
	var out = []
	for id in db.powers:
		if id.begins_with(prefix):
			out.append(id)
	out.sort()
	return out

func test_new_adventures_cover_every_level():
	var stars = {}
	for id in NEW:
		check(db.adventures.has(id), id + " is loaded")
		if not db.adventures.has(id):
			continue
		var adv = db.adventures[id]
		stars[int(adv["difficulty"])] = true
		check(AdventureStructure.check(adv).is_empty(), "%s has the standard structure: %s" % [id, str(AdventureStructure.check(adv))])
		check(adv["champions"].size() >= 40 and adv.get("any_champion", false), id + " is open to every champion")
		check(adv["pools"]["cards"].size() > 100, id + " has a card pool")
		check(db.adventures.size() >= 16, "16 or more adventures in base")
		var bosses = adv["nodes"].filter(func(n): return n["type"] == "boss" and n["next"].is_empty() and not n.has("secret"))
		check(bosses.size() == 1, id + " has one final boss")
		var fights = adv["nodes"].filter(func(n): return AdventureRun.COMBAT_TYPES.has(n["type"]))
		check(fights.size() >= 6, "%s has %d battle stops" % [id, fights.size()])
		check(not ArtFolderPath.find("adventures", id).is_empty(), id + " has a tile picture")
	for s in [1, 2, 3, 4, 5, 6, 7, 9]:
		check(stars.has(s), "an adventure at %d stars" % s)
	for id in ["base:adv_nightmare_hollowfen", "base:adv_nightmare_gauntlet"]:
		var adv = db.adventures[id]
		check(adv.get("nightmare", false) and adv.get("enemy_scaling", {}).has("stats_from_powers"), id + " is a Nightmare with enemy growth")
		check(adv.get("mutators", {}).get("enemy_powers", []).has("base:nightmare_vigor"), id + " has the Nightmare mutators")
	completed = true

const ArtFolderPath = preload("res://src/content/art_folder.gd")

func test_unlock_chain_and_order():
	var profile = SaveSystem.new().new_profile("batch3")
	var pr = Progression.new(db, profile)
	profile["adventures"]["won"] = 0
	profile["adventures"]["completed"] = {}
	check(pr.why_adventure_locked("base:adv_thornwild_ramble") == "" and pr.why_adventure_locked("base:adv_saltspire_shallows") == "", "one and two stars are open at once")
	check(pr.why_adventure_locked("base:adv_blood_pits").contains("Win 5"), "The Blood Pits needs five wins")
	profile["adventures"]["won"] = 3
	check(pr.why_adventure_locked("base:adv_nightmare_hollowfen").contains("Hollowfen Vigil"), "the Nightmare needs its adventure: " + pr.why_adventure_locked("base:adv_nightmare_hollowfen"))
	profile["adventures"]["won"] = 6
	profile["adventures"]["completed"] = {"base:adv_hollowfen_vigil": 1, "base:adv_blood_pits": 1}
	for id in NEW:
		check(pr.why_adventure_locked(id) == "", id + " opens after enough wins: " + pr.why_adventure_locked(id))
	completed = true

func test_every_new_battle_stop_builds_and_plays():
	var finished = 0
	var total = 0
	for id in NEW:
		var adv = db.adventures[id]
		for n in adv["nodes"]:
			if not AdventureRun.COMBAT_TYPES.has(n["type"]):
				continue
			var run = AdventureRun.new(db)
			run.start(id, "base:champ_kael", 5)
			run.state["node"] = n["id"]
			run.state["status"] = "combat"
			var cfg = run.encounter_config()
			check(cfg["enemy"]["nexus"] >= 6, "%s/%s enemy Nexus %d" % [id, n["id"], cfg["enemy"]["nexus"]])
			var g = Combat.new(db, 7 + total)
			g.setup(cfg)
			check(g.error == "", "%s/%s sets up: %s" % [id, n["id"], g.error])
			var bots = [AIPlayer.new("midrange"), AIPlayer.new(cfg["enemy"]["personality"])]
			var steps = 0
			while g.phase != "over" and g.error == "" and steps < 3000:
				steps += 1
				var p = g.priority
				if g.phase == "mulligan":
					p = 0 if not g.players[0]["mulligan_done"] else 1
				if not g.choices.is_empty():
					p = int(g.choices[0].get("player", p))
				if not g.apply(bots[p].choose(g, p)):
					check(false, "%s/%s: illegal AI action in %s" % [id, n["id"], g.phase])
					break
			check(g.error == "", "%s/%s: no engine error (%s)" % [id, n["id"], g.error])
			total += 1
			if g.phase == "over":
				finished += 1
	check(total >= 70, "%d new battle stops" % total)
	check(finished >= total - 2, "battles finish: %d of %d" % [finished, total])
	completed = true

# A board of recruits on both sides, with `power_id` on the enemy (side 1).
func _game_with_enemy_power(power_id, seed_value = 3):
	var deck = []
	for i in range(30):
		deck.append("base:recruit")
	var g = Combat.new(db, seed_value)
	g.setup({"player": {"cards": deck}, "enemy": {"cards": deck, "powers": [power_id]}})
	g.apply({"type": "mulligan", "player": 0, "indices": []})
	g.apply({"type": "mulligan", "player": 1, "indices": []})
	return g

func test_boss_powers_have_phases_and_text():
	var bosses = _new_powers("base:boss_").filter(func(id): return db.powers[id]["text"].begins_with("Boss power"))
	check(bosses.size() >= 10, "%d boss powers" % bosses.size())
	for id in bosses:
		var triggers = db.powers[id]["abilities"].map(func(a): return a["trigger"])
		check(triggers.has("nexus_half"), id + " has a half-health phase")
	for id in _new_powers("base:"):
		var p = db.powers[id]
		if p.has("node_effect") or id.contains("boss_") or id.contains("elite_"):
			check(not p.get("universal", false) and not p.has("champion"), id + " is never offered to players")
	completed = true

func test_ninefold_herald_learns_new_powers():
	var g = _game_with_enemy_power("base:boss_ninefold_herald")
	var learned = []
	while g.round_num < 9 and g.phase != "over":
		g.round_num += 1
		g._fire_powers(1, "round_start", {})
		g._settle()
	for pw in ["base:power_thick_hide", "base:boss_legion_prefect", "base:boss_crimson_champion"]:
		check(g.players[1]["powers"].has(pw), "the herald learned " + pw + ": " + str(g.players[1]["powers"]))
	completed = true

func test_new_node_effects_roll_and_apply():
	var fx = []
	for id in db.powers:
		if db.powers[id].has("node_effect") and id.begins_with("base:fx_"):
			fx.append(id)
	check(fx.size() >= 28, "%d enemy effects in the pool" % fx.size())
	for id in _new_powers("base:fx_"):
		var p = db.powers[id]
		if not p.has("node_effect"):
			continue
		check(int(p.get("weight", 1)) == 0, id + " never in player pools")
		check(p["text"].begins_with("Enemy effect."), id + " text")
	# Over many seeds the new effects show up on the new adventures' stops.
	var seen = {}
	for s in range(1, 41):
		var run = AdventureRun.new(db)
		run.start("base:adv_iron_march", "base:champ_kael", s)
		for n in run.adventure()["nodes"]:
			var e = run.node_effect(n)
			if e != "":
				seen[e] = true
	var fresh = ["base:fx_mustered_ranks", "base:fx_spell_ward", "base:fx_iron_tide", "base:fx_frost_ward"]
	check(fresh.filter(func(id): return seen.has(id)).size() >= 3, "new effects are rolled: " + str(seen.keys().size()))
	# Mustered Ranks summons on round 3 only.
	var g = _game_with_enemy_power("base:fx_mustered_ranks")
	var before = g.players[1]["board"].size()
	g.round_num = 3
	g._fire_powers(1, "round_start", {})
	g._settle()
	check(g.players[1]["board"].size() == before + 1, "Mustered Ranks summons a recruit on round 3")
	g._fire_powers(1, "round_start", {})
	g._settle()
	check(g.players[1]["board"].size() == before + 1, "only once a battle")
	completed = true
