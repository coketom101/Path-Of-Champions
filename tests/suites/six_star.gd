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
	check(Effects.targets(g, "attacking_allies", ctx).is_empty(), "no attack: no attacking allies")
	check(Effects.value(g, {"event_cost": true}, {"player": 0, "event_card": "base:colossus"}) == 7, "event_cost reads the card cost")
	check(Effects.value(g, {"event_cost": true}, {"player": 0}) == 0, "event_cost without an event card is 0")
	completed = true

func test_six_star_veyra_grask_hessa_round_start():
	var g = make_game(["base:star_veyra_6"])
	var r = put(g, 0, "base:recruit")
	var nexus = g.players[1]["nexus"]
	end_round(g)
	check(g.find_unit(r["uid"]) != null and g.health_of(r) == 1, "Blood Tide: +0|+1 this round then 1 damage, the ally survives")
	check(g.players[1]["nexus"] == nexus - 1, "Blood Tide: the survivor drains 1")
	var g2 = make_game(["base:star_grask_6"])
	var r2 = put(g2, 0, "base:recruit")
	end_round(g2)
	check(g2.find_unit(r2["uid"]) != null and g2.power_of(r2) == 3, "Blood Frenzy: +1|+1 this round, survives the 1 damage")
	check(int(g2.players[0]["counters"].get("rage", 0)) == 1, "Blood Frenzy: a survivor adds Rage")
	var g3 = make_game(["base:star_hessa_6"])
	var r3 = put(g3, 0, "base:recruit")
	end_round(g3)
	check(g3.power_of(r3) == 3 and g3.health_of(r3) == 2, "Every Blade Remembers: Round Start Forges every ally and grants +0|+1")
	completed = true

func test_six_star_orla_kael_varek():
	var g = make_game(["base:star_orla_6"])
	var r = put(g, 0, "base:recruit")
	cast(g, "base:fang", r["uid"])
	check(g.has_kw(r, "overwhelm") and g.has_kw(r, "tough"), "Living Arsenal: equipped allies get Overwhelm and Tough")
	g.players[0]["hand"] = []
	end_round(g)
	var edges = g.players[0]["hand"].filter(func(id): return CardDB.base_of(id) == "base:iron_edge")
	check(edges.is_empty(), "Proving Strike: no Iron Edge each round (Orla's own card makes them)")
	# Crowd's Verdict: the 10th kill wins.
	var k = make_game(["base:star_kael_6"])
	var kael = put(k, 0, "base:kael")
	k.players[0]["counters"]["ally_kills"] = 7
	fight(k, put(k, 0, "base:brute"), put(k, 1, "base:recruit"))
	check(k.phase == "over" and k.winner == 0, "Crowd's Verdict: eight kills win the battle")
	check(k.power_of(kael) == db.cards["base:kael"]["power"] + 1, "Crowd's Verdict: kills grant your champions +1|+0")
	# Duel to the Last: kills grow the killer, heal and add Pride; Double Attack at 4 Pride.
	var v = make_game(["base:star_varek_6"])
	var varek = put(v, 0, "base:varek")
	v.players[0]["counters"]["pride"] = 2
	v.players[0]["nexus"] -= 5
	var vnexus = v.players[0]["nexus"]
	var brute = put(v, 0, "base:brute")
	var bpow = v.power_of(brute)
	fight(v, brute, put(v, 1, "base:recruit"))
	check(int(v.players[0]["counters"]["pride"]) == 3 and not v.has_kw(varek, "double_attack"), "a kill adds 1 Pride")
	check(v.power_of(brute) == bpow + 2, "Duel to the Last: the killer gets +2|+2")
	check(v.players[0]["nexus"] == vnexus + 1, "Duel to the Last: a kill heals your Nexus 1")
	var v3 = make_game(["base:star_varek_6"])
	var varek3 = put(v3, 0, "base:varek")
	v3.players[0]["counters"]["pride"] = 3
	fight(v3, put(v3, 0, "base:brute"), put(v3, 1, "base:recruit"))
	check(v3.has_kw(varek3, "double_attack"), "4 Pride: champions have Double Attack at once")
	var v2 = make_game(["base:star_varek_6"])
	var big = put(v2, 0, "base:colossus")
	put(v2, 0, "base:recruit")
	end_round(v2)
	check(v2.has_kw(big, "challenger") and v2.has_kw(big, "quick_attack") and not v2.has_kw(big, "double_attack"), "Round Start: the strongest ally duels (Challenger, Quick Attack)")
	v2.players[0]["counters"]["pride"] = 4
	end_round(v2)
	check(v2.has_kw(big, "double_attack"), "with 4 Pride the strongest ally also gets Double Attack")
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
	var foe = put(g, 1, "base:colossus")
	g.players[0]["counters"]["hours"] = 9
	var nexus = g.players[1]["nexus"]
	cast(g, "base:spark", foe["uid"])
	check(int(g.players[0]["counters"]["hours"]) == 11 and g.players[1]["nexus"] == nexus, "a spell adds 2 Hours; 11 does nothing")
	cast(g, "base:spark", foe["uid"])
	check(g.players[1]["nexus"] == nexus - 13, "The Thirteenth Hour: 13 Hours deal 13 to the enemy Nexus")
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
	check(m.power_of(m.players[0]["board"][0]) == m.card("base:recruit")["power"] + 1, "Dread Dominion: and +1|+0")
	var strong = put(m, 1, "base:brute")
	fire(m, 0, "round_start")
	check(strong["stunned"] and strong["damage"] == 0, "Dread Dominion: Round Start stuns the strongest enemy")
	m.players[0]["counters"]["dread"] = 3
	fire(m, 0, "round_start")
	check(strong["damage"] == 2, "with 3 Dread it also takes 2")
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
	var rpow = g.power_of(r)
	g.players[0]["nexus"] -= 3
	var rnexus = g.players[0]["nexus"]
	g.players[0]["counters"]["blocks"] = 8
	g._count(0, "blocks", 1)
	g._broadcast(0, "ally_blocks", {"event_unit": r["uid"]})
	g._resolve_events()
	check(g.phase != "over", "9 blocks: not yet")
	check(g.power_of(r) == rpow + 1 and g.players[0]["nexus"] == rnexus + 1, "The Dawn Comes: a blocker gets +1|+1 and heals your Nexus 1")
	g._count(0, "blocks", 1)
	g._broadcast(0, "ally_blocks", {"event_unit": r["uid"]})
	g._resolve_events()
	check(g.phase == "over" and g.winner == 0, "The Dawn Comes: 10 blocks win")
	var h = make_game(["base:star_hollis_6"])
	h.players[0]["hand"] = []
	end_round(h)
	check(not h.players[0]["hand"].any(func(id): return CardDB.base_of(id) == "base:waymarker_stone"), "The City Rises: no Waymarker Stone each round (Hollis makes them)")
	var ally = put(h, 0, "base:recruit")
	h.players[0]["counters"]["city_stones"] = 3
	cast(h, "base:waymarker_stone")
	check(h.phase != "over", "4 landmarks: not yet")
	check(h.health_of(ally) == h.card("base:recruit")["health"] + 1, "The City Rises: a landmark grants allies +0|+1")
	cast(h, "base:waymarker_stone")
	check(h.phase == "over" and h.winner == 0, "The City Rises: the 5th landmark wins")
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
	check(foe["damage"] == 4, "so is the second")
	var foe2 = put(g, 1, "base:brute")
	cast(g, "base:spark", foe2["uid"])
	check(foe2["damage"] == 1, "not the third")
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
	check(t.players[0]["attack_token"], "Shoulder to Shoulder: attacking with 3 allies Rallies")
	var t2 = make_game(["base:star_tova_6"])
	var one = put(t2, 0, "base:recruit")
	t2.players[0]["attack_token"] = true
	t2.apply({"type": "attack", "player": 0, "attackers": [{"attacker": one["uid"]}]})
	check(not t2.players[0]["attack_token"], "no Rally with fewer than 3 allies")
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
	g.players[0]["hand"] = ["base:colossus", "base:bolt"]
	g.discard(0, 1, "cheapest")
	g._resolve_events()
	check(g.players[0]["hand"].size() == 1 and g.card(g.players[0]["hand"][0])["cost"] == 6, "Junk to Treasure: a discarded spell makes the costliest card cheaper")
	g.players[0]["hand"] = ["base:colossus", "base:recruit"]
	g.discard(0, 1, "cheapest")
	g._resolve_events()
	check(g.players[0]["board"].any(func(u): return CardDB.base_of(u["card"]) == "base:recruit"), "Junk to Treasure: a discarded unit crawls out of the heap")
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
	check(not a.players[0]["hand"].any(func(id): return CardDB.base_of(id) == "base:turning_tide"), "Full Tide: no Turning Tide each Round End (Anselm makes them)")
	completed = true

func test_six_star_garrow_ilse_liesl_cards():
	var g = make_game(["base:star_garrow_6"])
	var garrow = put(g, 0, "base:garrow")
	cast(g, "base:brute")
	check(g.players[0]["board"].size() == 1 and g.power_of(garrow) == db.cards["base:garrow"]["power"] + db.cards["base:brute"]["power"] and g.health_of(garrow) == db.cards["base:garrow"]["health"] + db.cards["base:brute"]["health"], "The Mountain Takes: Garrow absorbs a summoned ally")
	var i = make_game(["base:star_ilse_6"])
	cast(i, "base:brute")
	var copies = i.players[0]["hand"].filter(func(id): return CardDB.base_of(id) == "base:brute")
	check(copies.size() == 1 and i.card(copies[0])["cost"] == 4, "Second Light: the first card makes a copy")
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
	var c = make_game(["base:star_corvin_6"])
	check(int(c.players[0]["counters"].get("allies_died", 0)) == 2 and int(c.players[0]["counters"].get("enemies_died", 0)) == 2, "Both Shores: a head start on both paths")
	var cn = c.players[1]["nexus"]
	run_effect(c, {"op": "kill", "target": "chosen"}, {"target": put(c, 0, "base:recruit")["uid"]})
	run_effect(c, {"op": "kill", "target": "chosen"}, {"target": put(c, 0, "base:recruit")["uid"]})
	check(c.players[1]["nexus"] == cn - 1, "Both Shores: the first ally death each round drains 1")
	var d = make_game(["base:star_idris_6"])
	var deck = d.players[1]["deck"].size()
	var pages = int(d.players[0]["counters"].get("pages_unwritten", 0))
	end_round(d)
	check(d.players[1]["deck"].size() == deck - 3, "Every Page Burns: Round Start burns a page and each enemy draw burns one too")
	check(int(d.players[0]["counters"].get("pages_unwritten", 0)) == pages + 2, "the burnt pages count for Idris")
	d.players[1]["deck"] = []
	d.players[1]["hand"] = []
	d._end_round()
	check(d.phase == "over" and d.winner == 0, "Every Page Burns: an empty enemy deck at Round End wins")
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

func test_six_star_expansion1():
	var d = bundled_db()
	var g = _bundled(d, ["expansion1:star_tansy_6"])
	g.summon(0, "expansion1:tansy_2")
	g.events.clear()
	g.players[1]["deck"].push_front("base:colossus")
	g.players[1]["deck"].push_front("base:colossus")   # the enemy draws one at Round Start, Tansy filches the next
	end_round(g)
	var stolen = g.players[0]["hand"].filter(func(id): return CardDB.base_of(id) == "base:colossus")
	var total = 0
	for id in stolen:
		total += g.card(id)["cost"]
	# Both steal triggers resolve after both steals, so the reductions land on the newest card (see KNOWN_ISSUES).
	check(stolen.size() == 2 and total == 14 - 6, "Grand Larceny: levelled Tansy filches from the deck too, and each steal takes 2 off (%d)" % total)
	var s = _bundled(d, ["expansion1:star_seren_6"])
	var list = []
	for i in range(2):
		list.append({"attacker": put(s, 0, "base:recruit")["uid"]})
	s.players[0]["attack_token"] = true
	s.apply({"type": "attack", "player": 0, "attackers": list})
	check(s.players[0]["board"].filter(func(u): return u["card"] == "base:volley_blade").size() == 2, "Storm of Edges: one blade per attacker")
	var o = _bundled(d, ["expansion1:star_oriel_6"])
	var ally = put(o, 0, "base:recruit")
	var foe = put(o, 1, "base:colossus")
	end_round(o)
	end_round(o)
	check(o.stacks_of(ally, "bloom") == 3 and o.stacks_of(foe, "wither") == 3, "The Long Season: stacks compound (%d, %d)" % [o.stacks_of(ally, "bloom"), o.stacks_of(foe, "wither")])
	var v = _bundled(d, ["expansion1:star_vessa_6"])
	run_effect(v, {"op": "summon", "card": "base:broodling"})
	var b = v.players[0]["board"][0]
	check(v.stacks_of(b, "brood") == 1 and v.power_of(b) == 2, "Endless Hive: Broodlings get Brood 1 and +1|+0")
	run_effect(v, {"op": "kill", "target": "chosen"}, {"target": b["uid"]})
	check(v.players[0]["board"].size() == 1 and v.players[0]["board"][0]["card"] == "base:broodling", "a dying Broodling hatches another")
	var dn = _bundled(d, ["expansion1:star_dain_6"])
	dn.players[0]["counters"]["rivals_defeated"] = 6
	end_round(dn)
	check(dn.phase == "over" and dn.winner == 0, "Blood Feud: 6 Rivals defeated win")
	var h = _bundled(d, ["expansion1:star_hallam_6"])
	var hr = put(h, 0, "base:recruit")
	end_round(h)
	check(h.has_kw(hr, "oathbound"), "Oath Eternal: allies get Oathbound")
	var e = _bundled(d, ["expansion1:star_ebba_6"])
	e.players[0]["deck"] = ["base:colossus", "base:recruit"]
	var dead = put(e, 0, "base:brute")
	run_effect(e, {"op": "kill", "target": "chosen"}, {"target": dead["uid"]})
	check(e.players[0]["board"].size() == 1 and e.players[0]["board"][0]["card"] == "base:recruit", "The Line Holds: a 4-cost death recruits a cheaper unit")
	var br = _bundled(d, ["expansion1:star_brannoc_6"])
	var bu = put(br, 0, "base:recruit")
	br._broadcast(0, "ally_strikes_nexus", {"event_unit": bu["uid"]})
	br._broadcast(0, "ally_strikes_nexus", {"event_unit": bu["uid"]})
	br._resolve_events()
	check(br.stacks_of(bu, "sunder") == 1, "Wildfire: the first Nexus strike each round arms all allies with Sunder")
	completed = true

func _bundled(d, powers):
	var gm = Combat.new(d, 7)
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

func test_kettu_idris_ai_tuning():
	# Smarter-AI tuning: Kettu levels at 9 gems (not 8) into a 7|7; the starter decks ramp and burn less.
	var g = make_game([])
	var k = put(g, 0, "base:kettu")
	g.players[0]["gems"] = 7
	end_round(g)
	check(g.players[0]["gems"] == 8 and g.find_unit(k["uid"])["card"] == "base:kettu", "Kettu does not level at 8 gems")
	end_round(g)
	check(g.find_unit(k["uid"])["card"] == "base:kettu_2", "Kettu levels at 9 gems")
	check(g.power_of(g.find_unit(k["uid"])) == 8, "levelled Kettu is an 8|8")
	var kd = db.decks["base:starter_kettu"]["cards"]
	check(kd.get("base:shellback_hermit", 0) == 2 and kd.get("base:deep_rains", 0) == 2 and not kd.has("base:glacier_matriarch"), "Kettu's starter ramps less")
	var idd = db.decks["base:starter_idris"]["cards"]
	check(not idd.has("base:margin_scribbler") and not idd.has("base:blot_out") and idd.get("base:arc_lancer", 0) == 3, "Idris's starter burns fewer pages")
	completed = true
