extends "res://tests/suite.gd"
# Six-star rework (2026-12-04): every champion's 6-star power was reworked to be build-defining
# (tools/six_star_rework.py for base, tools/balance_astralab.py for the Astralab packs).
const Effects = preload("res://src/engine/effects.gd")

func put(g, p, id):
	return runner.put(g, p, id)

func give(g, id, mana = 10):
	runner.give(g, id, mana)

func play_on(g, target = -1):
	return runner.play_on(g, target)

func end_round(g):
	runner.end_round(g)

func run_effect(g, effect, extra = {}):
	runner.run_effect(g, effect, extra)

func fight(g, a, b = null, challenge = false):
	runner.fight(g, a, b, challenge)

func bundled_db():
	return runner.bundled_db()
func cast(g, id, target = -1):
	give(g, id)
	g.priority = 0
	var ok = play_on(g, target)
	g.apply({"type": "pass", "player": 1})
	return ok

func make_bundled_game(powers):
	var gm = Combat.new(bundled_db(), 7)
	var filler = []
	for i in range(30):
		filler.append("base:recruit")
	gm.setup({"player": {"cards": filler, "powers": powers}, "enemy": {"cards": filler}})
	gm.apply({"type": "mulligan", "player": 0, "indices": []})
	gm.apply({"type": "mulligan", "player": 1, "indices": []})
	for pl in gm.players:
		pl["hand"] = []
		pl["gems"] = 10
		pl["mana"] = 10
	return gm

func fire(g, p, trigger, info = {}):
	g._fire_powers(p, trigger, info)
	g._resolve_events()
	g._check_deaths()
	g._settle()

func test_six_star_new_targets_and_event_cost():
	var g = make_game()
	var a = put(g, 1, "base:recruit")
	var b = put(g, 1, "base:brute")
	var c = put(g, 1, "base:colossus")
	a["frozen"] = true
	b["stunned"] = true
	c["keywords"].append("corrupted")
	var ctx = {"player": 0, "source": -1}
	check(Effects.targets(g, "frostbitten_enemies", ctx) == [a["uid"]], "frostbitten_enemies")
	check(Effects.targets(g, "stunned_enemies", ctx) == [b["uid"]], "stunned_enemies")
	check(Effects.targets(g, "corrupted_enemies", ctx) == [c["uid"]], "corrupted_enemies")
	check(Effects.targets(g, "attacking_allies", ctx).is_empty(), "no attack: no attacking allies")
	check(Effects.value(g, {"event_cost": true}, {"player": 0, "event_card": "base:colossus"}) == 7, "event_cost reads the card cost")
	check(Effects.value(g, {"event_cost": true}, {"player": 0}) == 0, "event_cost without an event card is 0")
	completed = true

func test_six_star_veyra_grask_hessa_round_start():
	var g = make_game(["base:star_veyra_6"])
	var r = put(g, 0, "base:recruit")
	var nexus = g.players[1]["nexus"]
	end_round(g)
	check(g.find_unit(r["uid"]) != null and r["damage"] == 1 and g.health_of(r) == 1, "Blood Tide: +0|+1 then 1 damage, the ally survives")
	check(g.players[1]["nexus"] == nexus - 1, "Blood Tide: the survivor drains 1")
	var g2 = make_game(["base:star_grask_6"])
	var r2 = put(g2, 0, "base:recruit")
	end_round(g2)
	check(g2.find_unit(r2["uid"]) != null and g2.power_of(r2) == 4, "Blood Frenzy: +2|+1 this round, survives the 1 damage")
	check(int(g2.players[0]["counters"].get("rage", 0)) == 1, "Blood Frenzy: a survivor adds Rage")
	var g3 = make_game(["base:star_hessa_6"])
	var r3 = put(g3, 0, "base:recruit")
	end_round(g3)
	check(g3.power_of(r3) == 3, "Every Blade Remembers: Round Start Forges every ally")
	completed = true

func test_six_star_orla_kael_varek():
	var g = make_game(["base:star_orla_6"])
	var r = put(g, 0, "base:recruit")
	cast(g, "base:fang", r["uid"])
	check(g.has_kw(r, "overwhelm") and g.has_kw(r, "tough"), "Living Arsenal: equipped allies get Overwhelm and Tough")
	g.players[0]["hand"] = []
	end_round(g)
	var edges = g.players[0]["hand"].filter(func(id): return CardDB.base_of(id) == "base:iron_edge")
	check(edges.size() == 1 and g.card(edges[0])["cost"] == 0, "Living Arsenal: a free Iron Edge each round")
	# Crowd's Verdict: the 10th kill wins.
	var k = make_game(["base:star_kael_6"])
	var kael = put(k, 0, "base:kael")
	k.players[0]["counters"]["ally_kills"] = 9
	fight(k, put(k, 0, "base:brute"), put(k, 1, "base:recruit"))
	check(k.phase == "over" and k.winner == 0, "Crowd's Verdict: ten kills win the battle")
	check(k.power_of(kael) == 4, "Crowd's Verdict: kills grant your champions +1|+0")
	# Duel to the Last: Pride from kills, Double Attack at 10.
	var v = make_game(["base:star_varek_6"])
	var varek = put(v, 0, "base:varek")
	v.players[0]["counters"]["pride"] = 6
	fight(v, put(v, 0, "base:brute"), put(v, 1, "base:recruit"))
	check(int(v.players[0]["counters"]["pride"]) == 7 and not v.has_kw(varek, "double_attack"), "a kill adds 1 Pride")
	v.players[0]["counters"]["pride"] = 10
	end_round(v)
	check(v.find_unit(varek["uid"]) != null and v.has_kw(v.find_unit(varek["uid"]), "double_attack"), "10 Pride: champions have Double Attack")
	completed = true

func test_six_star_ysolde_gorm_velzhar_removal():
	var g = make_game(["base:star_ysolde_6"])
	var e = put(g, 1, "base:brute")
	var e2 = put(g, 1, "base:recruit")
	run_effect(g, {"op": "frostbite", "target": "chosen"}, {"target": e["uid"]})
	end_round(g)
	check(g.find_unit(e["uid"]) != null and e["damage"] == 3, "Shattering Cold: 3 to each Frostbitten enemy at Round End")
	check(g.find_unit(e2["uid"]) != null, "Shattering Cold: other enemies are spared")
	var go = make_game(["base:star_gorm_6"])
	put(go, 0, "base:gorm")
	var weak = put(go, 1, "base:recruit")
	end_round(go)
	check(go.find_unit(weak["uid"]) != null, "Devour needs a levelled Gorm")
	go.players[0]["board"] = []
	put(go, 0, "base:gorm_2")
	end_round(go)
	check(go.find_unit(weak["uid"]) == null, "Devour: levelled Gorm eats the weakest enemy at Round End")
	var vz = make_game(["base:star_velzhar_6"])
	var big = put(vz, 1, "base:brute")
	var other = put(vz, 1, "base:brute")
	big["keywords"].append("corrupted")
	end_round(vz)
	check(big["damage"] == 2, "Rift Bloom: Corrupted enemies take 1 more at Round Start (%d)" % big["damage"])
	var host = put(vz, 1, "base:recruit")
	host["keywords"].append("corrupted")
	run_effect(vz, {"op": "kill", "target": "chosen"}, {"target": host["uid"]})
	check(vz.find_unit(host["uid"]) == null and vz.has_kw(other, "corrupted"), "Rift Bloom: a dying host corrupts another enemy")
	completed = true

func test_six_star_tamsin_mirela_caius_burn():
	var g = make_game(["base:star_tamsin_6"])
	run_effect(g, {"op": "create", "card": "base:ticking_shard"})
	check(g.card(g.players[0]["hand"][0])["cost"] == 0, "The Thirteenth Hour: Ticking Shards cost 0")
	var foe = put(g, 1, "base:colossus")
	g.players[0]["counters"]["spells_cast"] = 11
	var nexus = g.players[1]["nexus"]
	cast(g, "base:spark", foe["uid"])
	check(g.players[1]["nexus"] == nexus, "the 12th spell does nothing")
	cast(g, "base:spark", foe["uid"])
	check(g.players[1]["nexus"] == nexus - 13, "the 13th spell deals 13 to the enemy Nexus")
	cast(g, "base:spark", foe["uid"])
	check(g.players[1]["nexus"] == nexus - 13, "only once a battle")
	var m = make_game(["base:star_mirela_6"])
	var r = put(m, 0, "base:recruit")
	m.players[0]["counters"]["foresees"] = 7
	var mn = m.players[1]["nexus"]
	run_effect(m, {"op": "foresee", "amount": 1})
	check(m.players[1]["nexus"] == mn, "8 Foresees: nothing yet")
	run_effect(m, {"op": "foresee", "amount": 1})
	check(m.players[1]["nexus"] == mn - 9 and m.power_of(r) == 4, "The Ninth Star: 9 to the Nexus and +2|+2")
	var c = make_game(["base:star_caius_6"])
	var cf = put(c, 1, "base:brute")
	var cn = c.players[1]["nexus"]
	cast(c, "base:spark", cf["uid"])
	cast(c, "base:spark", cf["uid"])
	check(c.players[1]["nexus"] == cn - 3, "Prism Storm: 1 for the first spell of the round, 2 for the second (%d)" % (cn - c.players[1]["nexus"]))
	completed = true

func test_six_star_nerra_mordaunt_oswin_aurelian_summons():
	var g = make_game(["base:star_nerra_6"])
	run_effect(g, {"op": "summon", "card": "base:recruit"})
	run_effect(g, {"op": "summon", "card": "base:colossus"})
	check(g.has_kw(g.players[0]["board"][0], "elusive") and not g.has_kw(g.players[0]["board"][1], "elusive"), "Undercurrent: only 3-Power-or-less allies get Elusive")
	var m = make_game(["base:star_mordaunt_6"])
	run_effect(m, {"op": "summon", "card": "base:recruit"})
	check(m.has_kw(m.players[0]["board"][0], "fearsome"), "Dread Dominion: allies get Fearsome")
	var strong = put(m, 1, "base:colossus")
	m.players[0]["counters"]["dread"] = 5
	fire(m, 0, "round_start")
	check(strong["stunned"], "Dread Dominion: 5 Dread stuns the strongest enemy at Round Start")
	var o = make_game(["base:star_oswin_6"])
	run_effect(o, {"op": "summon", "card": "base:recruit"})
	check(o.has_kw(o.players[0]["board"][0], "deep"), "Abyssal Chorus: allies get Deep")
	o.players[0]["deck"] = ["base:recruit"]
	end_round(o)
	check(o.players[0]["deck"].count("base:tidecell_novice") == 3, "Abyssal Chorus: a thin deck gets 3 Tide-Cell Novices")
	var a = make_bundled_game(["astra_elight:star_aurelian_6"])
	run_effect(a, {"op": "summon", "card": "base:recruit"})
	check(a.has_kw(a.players[0]["board"][0], "astra_elight:judgement_keyword"), "Every Blade Judges: allies get Judgement")
	completed = true

func test_six_star_corvin_sorvane_specimen_sefa_deaths():
	var g = make_game(["base:star_sorvane_6"])
	var s1 = put(g, 0, "base:legion_soldier")
	var s2 = put(g, 0, "base:legion_soldier")
	run_effect(g, {"op": "kill", "target": "all_allies"})
	check(g.players[0]["board"].is_empty(), "both Soldiers died")
	end_round(g)
	check(g.players[0]["board"].filter(func(u): return u["card"] == "base:legion_soldier").size() == 2, "The Legion Returns: 2 Soldiers come back")
	end_round(g)
	check(g.players[0]["board"].size() == 2, "the count resets after Round End")
	var v = make_game(["base:star_specimen_v_6"])
	var spec = put(v, 0, "base:specimen_v")
	for i in range(3):
		run_effect(v, {"op": "kill", "target": "chosen"}, {"target": put(v, 1, "base:recruit")["uid"]})
	v._settle()
	check(int(v.players[0]["counters"].get("assimilated", 0)) == 2, "Hunger of the Vat: enemy deaths add Assimilated, twice a round")
	check(spec["card"] == "base:specimen_v_2", "Hunger of the Vat: Specimen V levels from enemy deaths")
	var s = make_game(["base:star_sefa_6"])
	for i in range(3):
		var dead = put(s, 0, "base:recruit")
		run_effect(s, {"op": "kill", "target": "chosen"}, {"target": dead["uid"]})
	s.players[0]["counters"]["allies_died"] = 7
	end_round(s)
	check(s.players[0]["board"].is_empty(), "7 allies died: no mass revival yet")
	s.players[0]["counters"]["allies_died"] = 8
	end_round(s)
	check(s.players[0]["board"].size() == 3, "The Long Night Ends: 8 deaths revive the dead (%d)" % s.players[0]["board"].size())
	completed = true

func test_six_star_rhoswen_hollis_corra_win_conditions():
	var g = make_game(["base:star_rhoswen_6"])
	var r = put(g, 0, "base:recruit")
	g.players[0]["counters"]["blocks"] = 14
	g._count(0, "blocks", 1)
	g._broadcast(0, "ally_blocks", {"event_unit": r["uid"]})
	g._resolve_events()
	check(g.phase == "over" and g.winner == 0, "The Dawn Comes: 15 blocks win")
	var h = make_game(["base:star_hollis_6"])
	h.players[0]["counters"]["city_stones"] = 6
	cast(h, "base:waymarker_stone")
	check(h.phase != "over", "7 landmarks: not yet")
	check(h.players[0]["hand"].any(func(id): return CardDB.base_of(id) == "base:waymarker_stone"), "The City Rises: a landmark makes a Waymarker Stone")
	cast(h, "base:waymarker_stone")
	check(h.phase == "over" and h.winner == 0, "The City Rises: the 8th landmark wins")
	var c = make_game(["base:star_corra_6"])
	for i in range(9):
		c.players[0]["hand"].append("base:recruit")
	end_round(c)
	check(c.phase != "over" and c.players[0]["hand"].size() >= 10, "9 cards at Round End: no win; Round Start draws")
	c.players[0]["hand"] = []
	for i in range(10):
		c.players[0]["hand"].append("base:recruit")
	end_round(c)
	check(c.phase == "over" and c.winner == 0, "A Dragon's Hoard: 10 cards at Round End win")
	completed = true

func test_six_star_lio_tova_rosalind_play():
	var g = make_game(["base:star_lio_6"])
	var foe = put(g, 1, "base:brute")
	cast(g, "base:spark", foe["uid"])
	check(foe["damage"] == 2, "Echoing Verse: the first spell of the round is cast again")
	cast(g, "base:spark", foe["uid"])
	check(foe["damage"] == 3, "only the first spell each round")
	var t = make_game(["base:star_tova_6"])
	var list = []
	for i in range(3):
		list.append({"attacker": put(t, 0, "base:recruit")["uid"]})
	t.players[0]["attack_token"] = true
	check(t.apply({"type": "attack", "player": 0, "attackers": list}), "attack with 3")
	var powers = []
	for a in list:
		powers.append(t.power_of(t.find_unit(a["attacker"])))
	check(powers == [5, 5, 5], "Shoulder to Shoulder: each attacker lifts every attacker (%s)" % str(powers))
	var ro = make_game(["base:star_rosalind_6"])
	put(ro, 0, "base:rosalind")
	var weak = put(ro, 1, "base:recruit")
	var big = put(ro, 1, "base:colossus")
	cast(ro, "base:spark", big["uid"])
	check(ro.find_unit(weak["uid"]) == null, "Duet (Anthem): a spell also hits the weakest enemy")
	var rd = make_game(["base:star_rosalind_6"])
	put(rd, 0, "base:rosalind_dirge")
	cast(rd, "base:recruit")
	var rec = rd.players[0]["board"].filter(func(u): return u["card"] == "base:recruit")
	check(rec.size() == 1 and rd.power_of(rec[0]) == 3 and rd.health_of(rec[0]) == 2, "Duet (Dirge): a played unit gets +1|+1")
	completed = true

func test_six_star_skarn_vesna_discards():
	var g = make_game(["base:star_skarn_6"])
	g.players[0]["hand"] = ["base:colossus", "base:recruit"]
	g.discard(0, 1, "cheapest")
	g._resolve_events()
	check(g.players[0]["hand"].size() == 1 and g.card(g.players[0]["hand"][0])["cost"] == 6, "Junk to Treasure: a discard makes the costliest card cheaper")
	var v = make_game(["base:star_vesna_6"])
	var big = put(v, 1, "base:brute")
	var small = put(v, 1, "base:recruit")
	v.players[0]["hand"] = ["base:brute"]
	v.discard(0, 1, "cheapest")
	v._resolve_events()
	v._check_deaths()
	check(v.find_unit(big["uid"]) == null and v.find_unit(small["uid"]) != null, "Bonfire of Pages: a 4-cost discard deals 4 to the strongest enemy")
	completed = true

func test_six_star_oren_brisa_maren_anselm_buffs():
	var g = make_game(["base:star_oren_6"])
	put(g, 0, "base:oren_bear")
	var r = put(g, 0, "base:recruit")
	fire(g, 0, "round_start")
	check(g.has_kw(r, "tough") and g.health_of(r) == 3, "Pack Spirit (Bear): allies get +0|+2 and Tough")
	check(not g.has_kw(r, "elusive") and not g.has_kw(r, "quick_attack"), "only the worn mask counts")
	var b = make_game(["base:star_brisa_6"])
	var hurt = put(b, 0, "base:brute")
	hurt["damage"] = 3
	end_round(b)
	check(hurt["damage"] == 0, "Kindred Shield: Round Start heals allies fully")
	var other = put(b, 0, "base:recruit")
	b.priority = 0
	cast(b, "base:spirit_call", hurt["uid"])
	check(b.has_kw(other, "barrier") and b.has_kw(hurt, "barrier"), "Kindred Shield: a spell on an ally gives every ally Barrier")
	var m = make_game(["base:star_maren_6"])
	var mr = put(m, 0, "base:brute")
	mr["damage"] = 2
	run_effect(m, {"op": "heal", "target": "chosen", "amount": 1}, {"target": mr["uid"]})
	check(m.power_of(mr) == 5, "Wellspring: healing an ally grants +1|+1")
	var a = make_game(["base:star_anselm_6"])
	a.players[0]["counters"]["returns"] = 5
	run_effect(a, {"op": "summon", "card": "base:recruit"})
	check(a.power_of(a.players[0]["board"][0]) == 4, "Full Tide: 5 Returns grant +2|+2")
	a.players[0]["hand"] = []
	end_round(a)
	check(a.players[0]["hand"].any(func(id): return CardDB.base_of(id) == "base:turning_tide"), "Full Tide: a Turning Tide each Round End")
	completed = true

func test_six_star_garrow_ilse_liesl_cards():
	var g = make_game(["base:star_garrow_6"])
	var garrow = put(g, 0, "base:garrow")
	cast(g, "base:brute")
	check(g.players[0]["board"].size() == 1 and g.power_of(garrow) == 7 and g.health_of(garrow) == 9, "The Mountain Takes: Garrow absorbs a summoned ally")
	var i = make_game(["base:star_ilse_6"])
	cast(i, "base:brute")
	var copies = i.players[0]["hand"].filter(func(id): return CardDB.base_of(id) == "base:brute")
	check(copies.size() == 1 and i.card(copies[0])["cost"] == 3, "Second Light: the first card makes a cheaper copy")
	i.players[0]["hand"] = []
	cast(i, "base:recruit")
	check(i.players[0]["hand"].is_empty(), "only the first card each round")
	var l = make_game(["base:star_liesl_6"])
	run_effect(l, {"op": "create", "card": "base:spark"})
	check(l.card(l.players[0]["hand"][0])["cost"] == 0, "Night Loom: created cards cost 1 less")
	end_round(l)
	check(l.choices.size() == 1 and l.choices[0]["player"] == 0, "Night Loom: Round Start Conjures")
	completed = true

func test_six_star_kaito_hesper_kettu_tibbet_idris_round_rules():
	var g = make_game(["base:star_kaito_6"])
	check(int(g.players[0]["counters"].get("ascension", 0)) == 3, "Summit Unending: Game Start adds 2 Ascension, round 1 adds 1")
	var k = put(g, 0, "base:recruit")
	g.players[0]["counters"]["ascension"] = 11
	end_round(g)
	check(int(g.players[0]["counters"]["ascension"]) == 12 and g.power_of(k) == 2, "12 Ascension: only champions grow")
	var h = make_game(["base:star_hesper_6"])
	var foe = put(h, 1, "base:recruit")
	h.players[0]["counters"]["charge"] = 5
	end_round(h)
	check(int(h.players[0]["counters"]["charge"]) == 6 and h.find_unit(foe["uid"]) == null, "Storm Front: +1 Charge, then 6 Charge pings all enemies")
	var ke = make_game(["base:star_kettu_6"])
	ke.players[0]["gems"] = 8
	end_round(ke)
	ke.players[0]["hand"] = ["base:colossus"]
	end_round(ke)
	check(ke.players[0]["gems"] == 10, "Mountain Wakes: an extra mana gem each round")
	check(ke.card(ke.players[0]["hand"][0])["cost"] == 5, "Mountain Wakes: 10 gems make units in hand cost 2 less")
	var t = make_game(["base:star_tibbet_6"])
	check(t.players[0]["board"].size() == 4, "Hedge Tide: round 1 starts with 4 Thistlings")
	t.players[0]["board"] = []
	put(t, 0, "base:recruit")
	end_round(t)
	check(t.players[0]["board"].size() == 4, "Hedge Tide: Thistlings fill the board up to 4")
	var d = make_game(["base:star_idris_6"])
	var deck = d.players[1]["deck"].size()
	var pages = int(d.players[0]["counters"].get("pages_unwritten", 0))
	end_round(d)
	check(d.players[1]["deck"].size() == deck - 2, "Every Page Burns: each enemy draw burns a page too")
	check(int(d.players[0]["counters"].get("pages_unwritten", 0)) == pages + 1, "the burnt page counts for Idris")
	completed = true

func test_six_star_aldous_eternus_malachar_scaling():
	var g = make_game(["base:star_aldous_6"])
	g.players[0]["counters"]["toll"] = 9
	g.players[0]["nexus"] = 10
	var nexus = g.players[1]["nexus"]
	end_round(g)
	check(g.players[1]["nexus"] == nexus - 2 and g.players[0]["nexus"] == 12, "Blood Ledger: 9 Toll drains 2")
	var e = make_bundled_game(["astra_rev:star_eternus_6"])
	e.players[0]["hand"] = ["astra_rev:rev_eternus"]
	end_round(e)
	end_round(e)
	var cost = e.card(e.players[0]["hand"].filter(func(id): return CardDB.base_of(id) == "astra_rev:rev_eternus")[0])["cost"]
	check(cost == 100 - 2 - 3, "The Hour Approaches: Awakening 2 then 3 (%d)" % cost)
	var m = make_bundled_game(["astra_torment:star_malachar_6"])
	var mn = m.players[1]["nexus"]
	m.players[1]["counters"]["cards_played_round"] = 3
	m.players[0]["counters"]["enemy_cards_played_round"] = 3
	end_round(m)
	check(m.players[1]["nexus"] == mn - 3, "Reckoning: 1 for each card the opponent played this round")
	completed = true
