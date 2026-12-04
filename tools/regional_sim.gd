extends SceneTree
# Balance check for the regional cards (tools/regional_cards_batch1.py): builds one 40-card deck per region from its
# regional cards (2 copies each, 1 of epics and legendaries), plays every region against every other region and
# against a spread of champion starter decks, and reports deck win rates plus per-card results, flagging cards that
# win far more often than their own deck (a sign of a degenerate card) and games that stall or error.
#   godot --headless --path . -s tools/regional_sim.gd -- [games per matchup, default 10] [level easy|normal|hard]
const CardDB = preload("res://src/engine/card_db.gd")
const BatchSim = preload("res://src/sim/batch_sim.gd")

func _initialize():
	var args = OS.get_cmdline_user_args()
	var games = int(args[0]) if args.size() > 0 else 10
	var level = args[1] if args.size() > 1 else "normal"
	var db = CardDB.new()
	db.load_pack("res://content/base")
	var by_region = {}
	for id in db.content_card_ids():
		var c = db.cards[id]
		if c.get("token", false) or c.get("champion", false) or str(c.get("region", "")) == "":
			continue
		var r = str(c["region"])
		if not by_region.has(r):
			by_region[r] = []
		by_region[r].append(id)
	var regions = by_region.keys()
	regions.sort()
	var deck_ids = {}
	for r in regions:
		var ids = by_region[r]
		ids.sort_custom(func(a, b): return int(db.cards[a]["cost"]) < int(db.cards[b]["cost"]))
		var cards = {}
		var n = 0
		for id in ids:
			var copies = 1 if db.cards[id].get("rarity", "common") in ["epic", "legendary"] else 2
			cards[id] = copies
			n += copies
		# Top up to 40 with a third copy of the cheapest commons.
		for id in ids:
			if n >= 40:
				break
			if db.cards[id].get("rarity", "common") == "common":
				cards[id] += 1
				n += 1
		var did = "sim:region_" + r.to_lower().replace(" ", "_")
		db.decks[did] = {"id": did, "name": r, "champion": "", "cards": cards}
		deck_ids[r] = did
	var starters = []
	var champs = db.champions.keys()
	champs.sort()
	for i in range(0, champs.size(), 4):
		starters.append(db.champions[champs[i]]["starter_deck"])
	var sim = BatchSim.new(db)
	var pairs = []   # [region index or -1, label]
	for i in range(regions.size()):
		for j in range(i + 1, regions.size()):
			sim.add_matchup({"deck": deck_ids[regions[i]], "level": level}, {"deck": deck_ids[regions[j]], "level": level}, games, 1000 + i * 31 + j)
			pairs.append([regions[i], regions[j]])
		for s in starters:
			sim.add_matchup({"deck": deck_ids[regions[i]], "level": level}, {"deck": s, "level": level}, games, 5000 + i * 7)
			pairs.append([regions[i], s])
	var t0 = Time.get_ticks_msec()
	sim.run_all()
	print("played %d games in %.1f s" % [sim.games_done(), (Time.get_ticks_msec() - t0) / 1000.0])
	# Deck win rates: a region is side a in its own matchups, side b when an earlier region played it.
	var record = {}
	var card_rec = {}
	var stalls = 0
	for k in range(sim.matchups.size()):
		var m = sim.matchups[k]
		var a = pairs[k][0]
		var b = pairs[k][1]
		for res in m["results"]:
			if res["stalled"]:
				stalls += 1
			for side in range(2):
				var who = a if side == 0 else b
				if not deck_ids.has(who):
					continue
				if not record.has(who):
					record[who] = {"games": 0, "wins": 0, "vs_starters": 0, "vs_starter_wins": 0}
				record[who]["games"] += 1
				if res["winner"] == side:
					record[who]["wins"] += 1
				if not deck_ids.has(b):
					record[who]["vs_starters"] += 1
					if res["winner"] == side:
						record[who]["vs_starter_wins"] += 1
				for id in res["cards"][side]:
					if not db.decks[deck_ids[who]]["cards"].has(id):
						continue   # stolen or created cards
					if not card_rec.has(id):
						card_rec[id] = {"games": 0, "wins": 0, "region": who}
					card_rec[id]["games"] += 1
					if res["winner"] == side:
						card_rec[id]["wins"] += 1
	print("stalled games: %d" % stalls)
	print("\nregion deck            win%   vs starters")
	for r in regions:
		var rec = record.get(r, {"games": 1, "wins": 0, "vs_starters": 1, "vs_starter_wins": 0})
		print("%-20s %5.0f%%   %5.0f%%" % [r, 100.0 * rec["wins"] / max(1, rec["games"]), 100.0 * rec["vs_starter_wins"] / max(1, rec["vs_starters"])])
	print("\nflagged cards (won 20+ points more often than their deck when played, in 15+ games):")
	var flagged = 0
	var ids = card_rec.keys()
	ids.sort()
	var lines = []
	for id in ids:
		var cr = card_rec[id]
		var rec = record[cr["region"]]
		var deck_rate = float(rec["wins"]) / max(1, rec["games"])
		var rate = float(cr["wins"]) / max(1, cr["games"])
		lines.append([rate - deck_rate, "%-34s %-16s played %3d  win %3.0f%%  deck %3.0f%%" % [db.cards[id]["name"], cr["region"], cr["games"], 100 * rate, 100 * deck_rate]])
		if cr["games"] >= 15 and rate - deck_rate >= 0.20:
			flagged += 1
	lines.sort_custom(func(x, y): return x[0] > y[0])
	for l in lines.slice(0, 15):
		print(("FLAG " if l[0] >= 0.20 else "     ") + l[1])
	print("...\nlowest:")
	for l in lines.slice(max(0, lines.size() - 8)):
		print("     " + l[1])
	print("flagged: %d" % flagged)
	for a in args:
		if a.begins_with("region="):
			print("\n" + a.substr(7) + ":")
			for id in ids:
				if card_rec[id]["region"] == a.substr(7):
					var cr = card_rec[id]
					print("  %-34s played %3d  win %3.0f%%" % [db.cards[id]["name"], cr["games"], 100.0 * cr["wins"] / max(1, cr["games"])])
	quit(0)
