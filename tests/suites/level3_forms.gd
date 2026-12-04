extends "res://tests/suite.gd"
# Second level-ups (tools/level3_forms.py): every champion that levelled once now has a final form with its own
# condition, Kael and Corvin have one per path, the twins one each, Oren's masks and Rosalind's stances share one.

func bundled_db():
	return runner.bundled_db()

func end_round(gm):
	runner.end_round(gm)

func game(d):
	var gm = Combat.new(d, 7)
	var filler = []
	for i in range(30):
		filler.append("base:recruit")
	gm.setup({"player": {"cards": filler}, "enemy": {"cards": filler}})
	gm.apply({"type": "mulligan", "player": 0, "indices": []})
	gm.apply({"type": "mulligan", "player": 1, "indices": []})
	for pl in gm.players:
		pl["hand"] = []
		pl["gems"] = 10
		pl["mana"] = 10
	return gm

# Every form a champion card can reach, with how many level-ups it takes.
func depths(d, start):
	var out = {start: 0}
	var todo = [start]
	while not todo.is_empty():
		var cid = todo.pop_front()
		for nxt in CardDB.level_forms(d.cards[cid]):
			if d.cards.has(nxt) and not out.has(nxt):
				out[nxt] = out[cid] + 1
				todo.append(nxt)
	return out

# Champions that already had three or more forms before this batch.
const OLDER_CHAINS = ["base:kaito_2", "base:kaito_3", "base:specimen_v_2", "base:grask_2", "base:velzhar_2", "expansion1:nim_2"]

# The final forms this batch added: levelled forms whose level_up leads to a card from level3_forms.json.
func final_pairs(d):
	var pairs = []
	for cid in d.cards:
		var c = d.cards[cid]
		if not c.get("champion", false) or not c.get("token", false) or not c.has("level_up") or "@" in cid:
			continue
		var into = str(c["level_up"]["into"])
		if (into.ends_with("_3") or into.ends_with("_l3")) and not OLDER_CHAINS.has(cid):
			pairs.append([cid, into])
	return pairs

func test_every_champion_levels_twice():
	var d = bundled_db()
	var once = []
	for ch_id in d.champions:
		var start = d.champions[ch_id]["card"]
		var deep = 0
		for v in depths(d, start).values():
			deep = max(deep, v)
		# Eternus has no level-up at all: playing him wins.
		if ch_id != "astra_rev:champ_rev_eternus" and deep < 2:
			once.append(ch_id)
	check(once.is_empty(), "every champion that levels has a second level-up: " + str(once))
	check(d.champions.size() >= 60, "all 60 champions checked: %d" % d.champions.size())
	# Kael and Corvin: each path's form levels again
	for path_form in ["base:kael_2", "base:kael_warlord", "base:corvin_2", "base:corvin_ferryman", "base:rhoswen_2"]:
		check(not CardDB.level_forms(d.cards[path_form]).is_empty(), path_form + " levels again")
	completed = true

func test_final_forms_are_stronger_and_explained():
	var d = bundled_db()
	var pairs = final_pairs(d)
	check(pairs.size() == 60, "56 final forms, reached from 60 levelled forms (Oren's 4 and Rosalind's 2 share one): %d" % pairs.size())
	var names = {}
	for pair in pairs:
		var l2 = d.cards[pair[0]]
		var l3 = d.cards[pair[1]]
		check(l3.get("champion", false) and l3.get("token", false), pair[1] + " is a champion form, not collectible")
		check(l3["power"] + l3["health"] > l2["power"] + l2["health"], pair[1] + " has bigger stats than " + pair[0])
		check(str(l2.get("text", "")).contains("Level up: "), pair[0] + " text says how it levels: " + str(l2.get("text", "")))
		check(str(l3.get("text", "")) != "" and not str(l3["text"]).contains("Level up"), pair[1] + " has text and no further level-up")
		check(not l3.has("level_up"), pair[1] + " is the last form")
		names[l3["name"]] = names.get(l3["name"], 0) + 1
	for n in names:
		check(names[n] == 1 or n == "Oren, Every Face" or n == "Rosalind, the Whole Song", "final form name used once: " + n)
	completed = true

# Each levelled form becomes its final form once its counter is reached (on the board, with no other help).
func test_levelled_forms_level_up_again():
	var d = bundled_db()
	for pair in final_pairs(d):
		var gm = game(d)
		var u = runner.put(gm, 0, pair[0])
		var rule = d.cards[pair[0]]["level_up"]
		var needed = int(rule["at_least"])
		if rule["counter"] == "self_kills":
			u["kills"] = needed - 1
		else:
			gm.players[0]["counters"][rule["counter"]] = needed - 1
		gm._settle()
		check(u["card"] == pair[0], pair[0] + " waits below %d %s" % [needed, rule["counter"]])
		if rule["counter"] == "self_kills":
			u["kills"] = needed
		else:
			gm.players[0]["counters"][rule["counter"]] = needed
		gm._settle()
		check(u["card"] == pair[1], pair[0] + " -> " + pair[1] + " at %d %s (now %s)" % [needed, rule["counter"], u["card"]])
	completed = true

func test_items_follow_into_the_final_form():
	var d = bundled_db()
	var id = "base:veyra@base:item_champions_crest"
	check(d.materialize(id), "Veyra with an item")
	var l2 = d.cards[id]["level_up"]["into"]
	check(l2 == "base:veyra_2@base:item_champions_crest", "first level-up keeps the item: " + l2)
	check(d.materialize(l2) and d.cards[l2]["level_up"]["into"] == "base:veyra_3@base:item_champions_crest", "second level-up keeps it too")
	var gm = game(d)
	var u = runner.put(gm, 0, id)
	gm.players[0]["counters"]["allies_survived_damage"] = d.cards["base:veyra_2"]["level_up"]["at_least"]
	gm._settle()
	check(u["card"] == "base:veyra_3@base:item_champions_crest", "both level-ups happen at once with the item: " + u["card"])
	check(gm.has_kw(u, "tough") and gm.has_kw(u, "regeneration"), "item keyword and final form keyword")
	completed = true

func test_counters_keep_growing_after_the_first_level_up():
	var d = bundled_db()
	# Varek: attacking adds Pride again once levelled
	var gm = game(d)
	var varek = runner.put(gm, 0, "base:varek_2")
	gm.players[0]["counters"]["pride"] = 4
	runner.fight(gm, varek)
	check(gm.players[0]["counters"]["pride"] == 5, "levelled Varek still adds Pride when he attacks")
	# Hesper: a release counts toward Stormcrown
	gm = game(d)
	runner.put(gm, 0, "base:hesper_2")
	gm.players[0]["counters"]["charge"] = 10
	end_round(gm)
	check(gm.players[0]["counters"].get("releases", 0) == 1 and gm.players[0]["counters"]["charge"] <= 2, "a release is counted")
	# Garrow alone keeps his Vigil
	gm = game(d)
	runner.put(gm, 0, "base:garrow_2")
	gm.players[0]["counters"]["vigil"] = 3
	end_round(gm)
	check(gm.players[0]["counters"]["vigil"] == 4, "lone levelled Garrow adds Vigil at Round Start: %d" % gm.players[0]["counters"]["vigil"])
	completed = true

func test_masks_and_stances_lead_to_one_final_form():
	var d = bundled_db()
	for form in ["base:oren_2", "base:oren_2_stag", "base:oren_2_serpent", "base:oren_2_bear"]:
		check(d.cards[form]["level_up"]["into"] == "base:oren_3", form + " levels into Oren, Every Face")
	for form in ["base:rosalind_2", "base:rosalind_dirge_2"]:
		check(d.cards[form]["level_up"]["into"] == "base:rosalind_3", form + " levels into the Whole Song")
	var gm = game(d)
	var ros = runner.put(gm, 0, "base:rosalind_3")
	end_round(gm)
	check(ros["card"] == "base:rosalind_3", "the Whole Song no longer switches stance at Round End")
	var oren = runner.put(gm, 0, "base:oren_3")
	end_round(gm)
	check(oren["card"] == "base:oren_3", "Oren keeps every mask on")
	completed = true

# Star powers, relics and the twins' bond that check a levelled form also accept the final form.
func test_conditions_accept_the_final_form():
	var d = bundled_db()
	var gm = game(d)
	var corwen = runner.put(gm, 0, "expansion1:corwen_3")
	var ilka = runner.put(gm, 0, "expansion1:ilka_2")
	var before = gm.power_of(corwen)
	end_round(gm)
	check(gm.power_of(corwen) >= before + 4, "both twins levelled (one at the final form): the bond still fires twice")
	var star = d.powers["base:star_gorm_6"]
	check(JSON.stringify(star).contains("base:gorm_3"), "Gorm's 6-star power knows his final form")
	check(JSON.stringify(d.relics["base:relic_shepherds_bell"]).contains("base:mordaunt_3"), "Mordaunt's relic knows his final form")
	check(JSON.stringify(d.powers["expansion1:power_the_table"]).contains("expansion1:wynn_3"), "the Table pays the final Wynn too")
	completed = true
