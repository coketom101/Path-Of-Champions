extends SceneTree
# Balance tool for adventure powers: plays bot battles with and without each power and reports the change in
# win rate and length, then plays chosen combos (pairs of strong powers, stacked copies) and flags outliers.
# godot --headless --path . -s tools/power_sim.gd -- [battles=N] [champs=N] [only=part,part] [combos] [out=path]
#   battles: battles per champion per power (default 6, spread over the foes of the five normal adventures)
#   champs: how many champions play the universal powers (default 8, every fifth champion of the sorted roster)
#   only: just the powers whose id contains one of these parts
#   combos: also run the combo list (COMBOS below and every pair of legendary powers)
#   out: also write the report as Markdown to this path
const CardDB = preload("res://src/engine/card_db.gd")
const Combat = preload("res://src/engine/combat.gd")
const AIPlayer = preload("res://src/ai/ai_player.gd")
const AdventureRun = preload("res://src/adventure/adventure_run.gd")

# Combos worth checking on purpose: engines that feed each other, and stacked copies.
const COMBOS = [
	["base:power_hive_mother", "base:power_gravewind", "base:power_nesting_straw"],
	["base:power_kindling_wind", "base:power_tinderbox", "base:power_warlords_banner"],
	["base:power_shatterline", "base:power_splitting_wedge", "base:power_warlords_banner"],
	["base:power_pact_of_fury", "base:power_warlords_banner", "base:power_sharpened_spears", "base:power_twin_fangs"],
	["base:power_pact_of_stone", "base:power_bulwark_oath", "base:power_quilted_coats", "base:power_watchful_eye"],
	["base:power_endless_winter", "base:power_hoarfrost_road", "base:power_white_silence", "base:power_everwinter"],
	["base:power_mirrored_script", "base:power_grand_library", "base:power_quiet_study", "base:power_wet_ink"],
	["base:power_gravekeepers_lantern", "base:power_hollow_choir", "base:power_shallow_graves", "base:power_restless_dead"],
	["base:power_blade_tempest", "base:power_chorus_of_blades", "base:power_warlords_banner", "base:power_storm_of_blades"],
	["base:power_ravenous_tide", "base:power_paper_moths", "base:power_unwritten_end", "base:power_leaking_satchel"],
	["base:power_thieves_guildmark", "base:power_gilded_glove", "base:power_light_fingers"],
	["base:power_champions_ascent", "base:power_champions_crest", "base:power_rallying_cry", "base:power_titans_stride", "base:power_heralds_banner"],
	["base:power_thunderclap", "base:power_blight_dust", "base:power_warlords_banner"],
	["base:power_giants_footfall", "base:power_late_bloom", "base:power_trampling_hooves"],
	["base:power_star_well", "base:power_pact_of_plenty", "base:power_overstuffed_satchel"],
	["base:power_thornwall_seeds", "base:power_bramble_mail", "base:power_bulwark_oath"],
	["base:power_rising_chorus", "base:power_heirs_oath", "base:power_mirror_veil", "base:power_champions_ascent"],
	["base:power_running_start", "base:power_long_memory", "base:power_carrion_feast", "base:power_twin_fangs"],
]

var db
var foes = []

func _initialize():
	var args = OS.get_cmdline_user_args()
	var battles = 6
	var champ_count = 8
	var only = []
	var out_path = ""
	for a in args:
		if a.begins_with("battles="):
			battles = int(a.substr(8))
		elif a.begins_with("champs="):
			champ_count = int(a.substr(7))
		elif a.begins_with("only="):
			only = Array(a.substr(5).split(","))
		elif a.begins_with("out="):
			out_path = a.substr(4)
	db = CardDB.new()
	db.load_pack("res://content/base")
	_collect_foes(["base:adv_ashen_road", "base:adv_frostmere", "base:adv_undercity", "base:adv_rift_below", "base:adv_crown_of_ash"])
	var roster = db.champions.keys()
	roster.sort()
	var champs = []
	for i in range(champ_count):
		champs.append(roster[(i * 5) % roster.size()])
	var ids = []
	for id in db.powers:
		var p = db.powers[id]
		if p.get("kind", "") == "star_power" or id.begins_with("base:boss_") or id.begins_with("base:nightmare_") or p["text"].contains("Boss power") or p["text"].contains("Enemy power") or p["text"].contains("Miniboss"):
			continue
		if not only.is_empty() and not only.any(func(o): return id.contains(o)):
			continue
		ids.append(id)
	ids.sort()
	var lines = ["# Adventure power sim", "", "Bot battles (AI on both sides) against the foes of %d adventure battles; %d battles per champion per power." % [foes.size(), battles], ""]
	# Baselines per champion
	var base = {}
	for c in champs:
		base[c] = _play(c, [], battles)
	var rows = []
	for id in ids:
		var p = db.powers[id]
		var who = [p["champion"]] if p.has("champion") else champs
		var wins = 0
		var games = 0
		var rounds = 0
		var bwins = 0
		var brounds = 0
		var errors = []
		for c in who:
			if not base.has(c):
				base[c] = _play(c, [], battles)
			var r = _play(c, [id], battles)
			wins += r["wins"]
			games += r["games"]
			rounds += r["rounds"]
			bwins += base[c]["wins"]
			brounds += base[c]["rounds"]
			errors.append_array(r["errors"])
		var delta = 100.0 * (wins - bwins) / max(1, games)
		rows.append({"id": id, "name": p["name"], "rarity": p.get("rarity", "common"), "delta": delta,
			"win": 100.0 * wins / max(1, games), "rounds": float(rounds) / max(1, games) - float(brounds) / max(1, games), "errors": errors})
	rows.sort_custom(func(a, b): return a["delta"] > b["delta"])
	lines.append("## Single powers (win rate change against the same battles without the power)")
	lines.append("")
	lines.append("| Power | Rarity | Win % | Change | Rounds change | Flag |")
	lines.append("|---|---|---|---|---|---|")
	var limits = {"common": 12.0, "rare": 18.0, "epic": 25.0, "legendary": 35.0}
	for r in rows:
		var flag = ""
		if not r["errors"].is_empty():
			flag = "ERRORS " + str(r["errors"].slice(0, 2))
		elif r["delta"] > limits.get(r["rarity"], 20.0):
			flag = "too strong for its rarity"
		elif r["delta"] < -6.0:
			flag = "hurts"
		lines.append("| %s | %s | %.0f | %+.1f | %+.2f | %s |" % [r["name"], r["rarity"], r["win"], r["delta"], r["rounds"], flag])
		print("%-28s %-9s win %5.1f  change %+6.1f  rounds %+5.2f %s" % [r["name"], r["rarity"], r["win"], r["delta"], r["rounds"], flag])
	if args.has("combos"):
		var combos = COMBOS.duplicate()
		var legendaries = ids.filter(func(i): return db.powers[i].get("rarity", "") == "legendary" and not db.powers[i].has("champion") and db.powers[i].get("universal", false))
		for i in range(legendaries.size()):
			for j in range(i + 1, legendaries.size()):
				var a = db.powers[legendaries[i]]
				if a.get("excludes", []).has(legendaries[j]) or db.powers[legendaries[j]].get("excludes", []).has(legendaries[i]):
					continue
				combos.append([legendaries[i], legendaries[j]])
		lines.append("")
		lines.append("## Combos")
		lines.append("")
		lines.append("| Combo | Win % | Change | Rounds change | Flag |")
		lines.append("|---|---|---|---|---|")
		var base_rate = 0.0
		var base_games = 0
		for c in champs:
			base_rate += base[c]["wins"]
			base_games += base[c]["games"]
		for combo in combos:
			var wins = 0
			var games = 0
			var rounds = 0
			var brounds = 0
			var errors = []
			for c in champs:
				var r = _play(c, combo, battles)
				wins += r["wins"]
				games += r["games"]
				rounds += r["rounds"]
				brounds += base[c]["rounds"]
				errors.append_array(r["errors"])
			var delta = 100.0 * (wins - base_rate) / max(1, games)
			var names = ", ".join(PackedStringArray(combo.map(func(x): return db.powers[x]["name"])))
			var flag = "ERRORS " + str(errors.slice(0, 2)) if not errors.is_empty() else ("degenerate?" if 100.0 * wins / max(1, games) >= 95.0 else "")
			lines.append("| %s | %.0f | %+.1f | %+.2f | %s |" % [names, 100.0 * wins / max(1, games), delta, float(rounds - brounds) / max(1, games), flag])
			print("COMBO %s: win %.1f change %+.1f %s" % [names, 100.0 * wins / max(1, games), delta, flag])
	if out_path != "":
		var f = FileAccess.open(out_path, FileAccess.WRITE)
		f.store_string("\n".join(PackedStringArray(lines)) + "\n")
		f.close()
	quit()

# Every battle node of these adventures, as an enemy config (the player side is filled in per battle).
func _collect_foes(adventures):
	for adv_id in adventures:
		var run = AdventureRun.new(db)
		run.start(adv_id, "base:champ_veyra", 1)
		for n in run.adventure()["nodes"]:
			if n["type"] in ["encounter", "elite", "boss"] and n.has("enemy"):
				run.state["node"] = n["id"]
				foes.append(run.encounter_config()["enemy"])

func _play(champ, powers, battles):
	var res = {"wins": 0, "games": 0, "rounds": 0, "errors": []}
	var deck = db.champions[champ]["starter_deck"]
	for i in range(battles):
		var foe = foes[(i * 7 + champ.length()) % foes.size()].duplicate(true)
		var g = Combat.new(db, 1000 + i * 31)
		g.setup({"player": {"deck": deck, "nexus": 20, "powers": powers.duplicate()}, "enemy": foe})
		var bots = [AIPlayer.new("midrange"), AIPlayer.new(foe.get("personality", "midrange"), foe.get("ai_level", "normal"))]
		var steps = 0
		while g.phase != "over" and g.error == "" and steps < 3000:
			steps += 1
			var p = g.priority
			if g.phase == "mulligan":
				p = 0 if not g.players[0]["mulligan_done"] else 1
			if not g.apply(bots[p].choose(g, p)):
				break
		res["games"] += 1
		if g.error != "":
			res["errors"].append(g.error)
		elif g.phase != "over":
			res["errors"].append("stalled")
		if g.phase == "over" and g.winner == 0:
			res["wins"] += 1
		res["rounds"] += g.round_num
	return res
