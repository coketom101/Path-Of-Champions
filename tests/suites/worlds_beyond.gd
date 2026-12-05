extends "res://tests/suite.gd"
# Worlds Beyond pack (tools/beyond_batch1.py): nine champions in three themed sets with pack keywords Abduct, Mutagen,
# Iai, Blossom, Ambush, Seal and Bonded, Ixa's countdown beacons and Kaiden's Light gauge. Art: themed looks in tools/art/themed_looks/.
const ArtFolder = preload("res://src/content/art_folder.gd")
const ADV = "base:adv_ashen_road"
const KEYS = ["ixa", "quorra", "nnel", "hayato", "chiyo", "kuroha", "hoshi", "haru", "kaiden"]

func put(gm, p, id):
	return runner.put(gm, p, id)

func end_round(gm):
	runner.end_round(gm)

func fight(gm, a, b = null, challenge = false):
	runner.fight(gm, a, b, challenge)

func bundled_db():
	return runner.bundled_db()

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

func play(gm, id, target = -1):
	gm.players[0]["hand"] = [id]
	gm.priority = 0
	return gm.apply({"type": "play", "player": 0, "index": 0, "target": target})

func test_beyond_roster():
	var d = bundled_db()
	var regions = {}
	for key in KEYS:
		var cid = "beyond:champ_" + key
		check(d.champions.has(cid), "champion " + cid)
		var ch = d.champions.get(cid, {})
		regions[ch.get("region", "")] = true
		check(d.adventure_champions(d.adventures[ADV]).has(cid), key + " can take base adventures")
		var deck = d.deck_list(ch["starter_deck"])
		check(deck.size() >= 24 and deck.all(func(id): return d.cards.has(id)), key + " starter deck: " + str(deck.size()))
		check(d.relics.has(ch["signature_relic"]), key + " signature relic")
		var stars = d.powers.values().filter(func(pw): return pw.get("champion", "") == cid and pw.get("kind", "") == "star_power")
		check(stars.size() == 6, key + " has six star powers")
		var spells = d.cards.values().filter(func(c): return c.get("champion_spell_of", "") == ch["card"])
		check(spells.size() == 1, key + " has a champion spell")
		check(str(ch.get("homeland", "")) != "" and ch.has("playstyle"), key + " homeland and profile")
	check(regions.keys().size() == 3 and regions.has("The Starfall") and regions.has("The Moonward Isles") and regions.has("Hikari Academy"),
		"three themed regions: " + str(regions.keys()))
	for kw in ["abduct", "mutagen", "iai", "blossom", "ambush", "seal", "bonded"]:
		check(d.keywords.has("beyond:" + kw), "pack keyword " + kw)
	check(not db.champions.has("beyond:champ_ixa"), "pack champions are not in the base game")
	completed = true

func test_beyond_every_card_has_themed_art():
	# Every Worlds Beyond card, relic and star power has its own picture (themed AI art since 2026-12-05; the museum
	# pictures and their credits are gone).
	var d = bundled_db()
	var counts = {"cards": 0, "relics": 0, "stars": 0}
	for id in d.cards:
		if str(id).begins_with("beyond:") and not "@" in str(id) and not "~" in str(id):
			counts["cards"] += 1
			check(ArtFolder.find("cards", id) != "", id + " has a picture")
	for id in d.relics:
		if str(id).begins_with("beyond:"):
			counts["relics"] += 1
			check(ArtFolder.find("relics", id) != "", id + " relic picture")
	for id in d.powers:
		if str(id).begins_with("beyond:star_"):
			counts["stars"] += 1
			check(ArtFolder.find("powers", id) != "", id + " star power icon")
	check(counts["cards"] >= 600 and counts["relics"] >= 60 and counts["stars"] >= 360, "all checked: " + str(counts))
	check(not FileAccess.file_exists("res://assets/credits/art_beyond.json"), "no museum credits left for replaced pictures")
	completed = true

func test_beyond_abduct_and_quorra():
	var d = bundled_db()
	var gm = game(d)
	var weak = put(gm, 1, "base:recruit")
	var big = put(gm, 1, "base:troll")
	check(play(gm, "beyond:quorra"), "Quorra-Vel played")
	check(gm.find_unit(weak["uid"]) == null and gm.find_unit(big["uid"]) != null, "Abduct takes the weakest enemy")
	var q = gm.players[0]["board"][0]
	check(gm.power_of(q) == 4 and gm.health_of(q) == 6, "a capture grants her +1|+1: %d|%d" % [gm.power_of(q), gm.health_of(q)])
	check(gm.players[0]["counters"].get("units_captured", 0) == 1, "counted")
	gm.obliterate(q)
	check(gm.find_unit(weak["uid"]) != null, "the captive comes back when she leaves play")
	completed = true

func test_beyond_iai_cuts_the_attacker():
	var d = bundled_db()
	var gm = game(d)
	var att = put(gm, 0, "base:troll")
	var guard = put(gm, 1, "beyond:rain_ronin")
	var before = gm.health_of(att)
	fight(gm, att, guard)
	check(gm.players[1]["counters"].get("blocks", 0) >= 1, "the block counted")
	check(gm.find_unit(att["uid"]) == null or gm.health_of(att) <= before - 4, "Iai dealt 2 before the strikes (then 2 more in combat)")
	completed = true

func test_beyond_blossom_and_chiyo():
	var d = bundled_db()
	var gm = game(d)
	check(play(gm, "beyond:chiyo"), "Chiyo played")
	check(gm.players[0]["board"].size() == 2 and gm.players[0]["board"][1]["card"] == "beyond:petal_spirit", "she brings a Petal Spirit")
	var nexus = gm.players[1]["nexus"]
	end_round(gm)
	check(gm.players[1]["nexus"] == nexus - 1, "the Ephemeral spirit dies at Round End and its petal hits the Nexus")
	check(gm.players[0]["counters"].get("petals", 0) == 1, "one petal fell")
	gm.players[0]["counters"]["petals"] = 6
	end_round(gm)
	check(gm.players[0]["board"][0]["card"] == "beyond:chiyo_2", "6 petals level Chiyo: " + gm.players[0]["board"][0]["card"])
	completed = true

func test_beyond_ambush_and_lurk():
	var d = bundled_db()
	var gm = game(d)
	var target = put(gm, 1, "base:troll")
	var dmg_before = target["damage"]
	check(play(gm, "beyond:kuroha"), "Kuroha played")
	check(target["damage"] == dmg_before + 2, "Ambush: 4 Power deals 2 to the weakest enemy")
	check(gm.players[0]["counters"].get("ambushes", 0) == 1, "an Ambush counted")
	var gm2 = game(d)
	var t2 = put(gm2, 1, "base:troll")
	check(play(gm2, "beyond:shadow_genin"), "Shadow Genin played")
	check(t2["damage"] == 0 and gm2.players[0]["counters"].get("ambushes", 0) == 0, "1 Power: no Ambush")
	completed = true

func test_beyond_seal_copies_the_kill():
	var d = bundled_db()
	var gm = game(d)
	var sealer = put(gm, 0, "beyond:library_golem")
	var victim = put(gm, 1, "base:recruit")
	fight(gm, sealer, victim)
	check(gm.find_unit(victim["uid"]) == null, "the blocker died")
	check(gm.players[0]["hand"].has("base:recruit"), "Seal put a copy of it in hand: " + str(gm.players[0]["hand"]))
	check(gm.players[0]["counters"].get("seals", 0) == 1, "a seal counted")
	completed = true

func test_beyond_bonded_and_haru():
	var d = bundled_db()
	var gm = game(d)
	var lone = game(d)
	check(play(lone, "beyond:transfer_student"), "played alone")
	check(lone.players[0]["counters"].get("bonds", 0) == 0, "no champion: no Bond")
	var haru = put(gm, 0, "beyond:haru")
	check(play(gm, "beyond:transfer_student"), "student played")
	var s = gm.players[0]["board"][1]
	check(gm.power_of(s) == 2 and gm.health_of(s) == 3, "the student gets +1|+1")
	check(gm.power_of(haru) == 5 and gm.health_of(haru) == 6, "Haru gets +1|+1 from the Bond and +1|+1 for a Bonded ally: %d|%d" % [gm.power_of(haru), gm.health_of(haru)])
	check(gm.players[0]["counters"].get("bonds", 0) == 1, "a Bond formed")
	completed = true

func test_beyond_mutagen():
	var d = bundled_db()
	var gm = game(d)
	check(play(gm, "beyond:spore_larva"), "Spore Larva played")
	var larva = gm.players[0]["board"][0]
	check(gm.power_of(larva) == 1 and gm.health_of(larva) == 1, "Mutagen changes no stats")
	check(gm.keywords_of(larva).size() == 2, "it gains a random keyword beside Mutagen: " + str(gm.keywords_of(larva)))
	check(gm.players[0]["counters"].get("mutations", 0) == 1, "a mutation counted")
	put(gm, 0, "beyond:nnel")
	end_round(gm)
	check(gm.keywords_of(larva).size() >= 2 and gm.players[0]["counters"].get("mutations", 0) == 2, "Nnel mutates the weakest other ally at Round Start")
	check(gm.players[0]["counters"].get("mutations", 0) >= 2, "counted too")
	completed = true

func test_beyond_ixa_calls_down_the_ark():
	var d = bundled_db()
	var gm = game(d)
	check(play(gm, "beyond:ixa"), "Ixa played")
	check(gm.players[0]["hand"].has("beyond:signal_spire"), "she makes a Signal Spire")
	gm.players[0]["hand"] = ["beyond:signal_spire"]
	gm.priority = 0
	check(gm.apply({"type": "play", "player": 0, "index": 0, "target": -1}), "spire built")
	var before = gm.players[0]["board"].size()
	end_round(gm)   # Round Start: the spire ticks and Ixa advances it too
	check(gm.players[0]["board"].any(func(u): return u["card"] == "beyond:ark_sentinel") or gm.players[0]["landmarks"].size() == 1,
		"the spire counts down")
	end_round(gm)
	check(gm.players[0]["board"].any(func(u): return u["card"] == "beyond:ark_sentinel"), "an Ark Sentinel lands")
	check(gm.players[0]["counters"].get("countdowns_completed", 0) == 1, "countdown counted")
	completed = true

func test_beyond_kaiden_grows_and_shrinks():
	var d = bundled_db()
	var gm = game(d)
	var k = put(gm, 0, "beyond:kaiden")
	gm.players[0]["counters"]["light"] = 2
	end_round(gm)
	check(k["card"] == "beyond:kaiden_giant", "2 Light: Kaiden grows at Round Start: " + k["card"])
	check(gm.power_of(k) == 8 and gm.health_of(k) == 8, "8|8 giant")
	check(gm.players[0]["counters"].get("light", 0) == 0 and gm.players[0]["counters"].get("giant_forms", 0) == 1, "Light spent, growth counted")
	gm.players[0]["counters"]["light"] = 2
	end_round(gm)
	check(gm.find_unit(k["uid"]) != null, "still alive after shrinking")
	check(k["card"] == "beyond:kaiden_giant" or k["card"] == "beyond:kaiden_2_giant", "grew again this round: " + k["card"])
	end_round(gm)
	var form = gm.find_unit(k["uid"])["card"]
	check(form.begins_with("beyond:kaiden_2"), "two growths level him up: " + form)
	completed = true

func test_beyond_credits_screen():
	var ui = make_ui(5)
	ui.menus.show_credits()
	var lines = ui.menus.art_credit_lines()
	check(ui.screen == "credits" and lines.is_empty(), "no found artworks are listed any more: %d" % lines.size())
	completed = true
