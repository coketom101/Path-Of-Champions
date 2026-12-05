extends RefCounted
# Champion Journeys, with no UI (docs/designs/poc_gap_list.md row 7): each champion walks a short story path of
# adventure legs. A leg opens when the champion has enough stars; finishing it the first time pays its reward.
# Legs come from a journey template (content/base/journeys.json): the champion's own entry ("champion": id) or
# the default one. A template leg names an adventure, or a difficulty range from which the champion's home region
# is preferred. Story lines fill in {name}, {region}, {homeland} and {adventure}.
# Progress lives in profile["journeys"][champion] = {"done": [leg indexes]} (JSON-safe).

var db
var prog   # Progression

func _init(card_db, progression):
	db = card_db
	prog = progression

# A champion's own journey wins over the default. A story journey ({champion, story: [{name?, intro, outro}]},
# tools/journey_stories.py) has no legs of its own: it tells the champion's tale over the default legs, which keep
# their adventures, stars and rewards. Its own "legs", if any, replace them.
func template_for(champ_id) -> Dictionary:
	var fallback = {}
	var own = {}
	var ids = db.journeys.keys()
	ids.sort()
	for id in ids:
		var j = db.journeys[id]
		if str(j.get("champion", "")) == champ_id and own.is_empty():
			own = j
		if j.get("default", false) and fallback.is_empty():
			fallback = j
	if own.is_empty():
		return fallback
	if typeof(own.get("legs")) == TYPE_ARRAY and not own["legs"].is_empty():
		return own
	return _with_story(fallback, own)

func _with_story(base, own) -> Dictionary:
	var out = base.duplicate(true)
	out["id"] = own.get("id", "")
	out["name"] = own.get("name", base.get("name", ""))
	out["champion"] = own.get("champion", "")
	out.erase("default")
	out["description"] = str(own.get("description", "%s. Four legs, told in the champion's own story." % str(own.get("name", ""))))
	out["story"] = true
	var story = own.get("story", [])
	var legs = out.get("legs", [])
	for i in range(min(legs.size(), story.size())):
		var part = story[i]
		for key in ["name", "intro", "outro"]:
			if str(part.get(key, "")) != "":
				legs[i][key] = str(part[key])
	return out

# True when the champion has its own hand-written story.
func has_story(champ_id) -> bool:
	return template_for(champ_id).get("story", false)

func record(champ_id) -> Dictionary:
	if typeof(prog.profile.get("journeys")) != TYPE_DICTIONARY:
		prog.profile["journeys"] = {}
	var all = prog.profile["journeys"]
	if not all.has(champ_id):
		all[champ_id] = {"done": []}
	return all[champ_id]

func is_done(champ_id, index) -> bool:
	var all = prog.profile.get("journeys", {})
	return typeof(all) == TYPE_DICTIONARY and all.get(champ_id, {}).get("done", []).has(index)

# Every leg with its adventure, text and state: {index, name, adventure, intro, outro, stars, reward, done, why}.
func legs(champ_id) -> Array:
	var t = template_for(champ_id)
	var out = []
	var used = []
	var list = t.get("legs", [])
	for i in range(list.size()):
		var leg = list[i]
		var adv = _adventure_for(champ_id, leg, used)
		if adv != "":
			used.append(adv)
		var e = {"index": i, "name": str(leg.get("name", "Leg %d" % (i + 1))), "adventure": adv,
			"stars": int(leg.get("stars", 0)), "reward": leg.get("reward", {}), "done": is_done(champ_id, i)}
		e["intro"] = _fill(str(leg.get("intro", "")), champ_id, adv)
		e["outro"] = _fill(str(leg.get("outro", "")), champ_id, adv)
		e["why"] = why_locked(champ_id, e, i)
		out.append(e)
	return out

func why_locked(champ_id, leg, index) -> String:
	if leg["adventure"] == "":
		return "No adventure fits this leg yet."
	if index > 0 and not is_done(champ_id, index - 1):
		return "Finish the leg before it first."
	if prog.stars(champ_id) < int(leg["stars"]):
		return "Needs %d star%s." % [int(leg["stars"]), "" if int(leg["stars"]) == 1 else "s"]
	return ""

# The leg's adventure: its own "adventure", else the best fit in its difficulty range that the champion may take,
# preferring the champion's home region, then the lowest difficulty, then the id (stable). Each adventure once.
func _adventure_for(champ_id, leg, used) -> String:
	var named = str(leg.get("adventure", ""))
	if named != "":
		return named if db.adventures.has(named) else ""
	var lo = int(leg.get("min_difficulty", 1))
	var hi = int(leg.get("max_difficulty", 10))
	var region = str(db.champions.get(champ_id, {}).get("region", ""))
	var best = ""
	var best_key = []
	for id in db.adventures:
		var a = db.adventures[id]
		if used.has(id) or a.get("generated", false):
			continue
		var d = int(a.get("difficulty", 1))
		if d < lo or d > hi or bool(a.get("nightmare", false)) != bool(leg.get("nightmare", false)):
			continue
		if db.champions.has(champ_id) and not db.adventure_champions(a).has(champ_id):
			continue
		var key = [0 if str(a.get("region", "")) == region else 1, d, id]
		if best == "" or key < best_key:
			best = id
			best_key = key
	return best

func _fill(text, champ_id, adv_id) -> String:
	var c = db.champions.get(champ_id, {})
	var a = db.adventures.get(adv_id, {})
	return text.replace("{name}", str(c.get("name", "The champion"))).replace("{region}", str(c.get("region", "the road"))) \
		.replace("{homeland}", str(c.get("homeland", c.get("region", "home")))).replace("{adventure}", str(a.get("name", "the road")))

func leg(champ_id, index) -> Dictionary:
	var all = legs(champ_id)
	return all[index] if index >= 0 and index < all.size() else {}

# A finished run started from a journey leg (run state "journey": {champion, leg}). A win marks the leg done and,
# the first time, pays its reward (currencies, "relic_rarity": a random relic of that rarity you do not own yet).
# Returns what was paid ({} when nothing).
func complete(run_state) -> Dictionary:
	var j = run_state.get("journey", {})
	if typeof(j) != TYPE_DICTIONARY or run_state.get("status", "") != "won":
		return {}
	var champ = str(j.get("champion", ""))
	var index = int(j.get("leg", -1))
	var l = leg(champ, index)
	if l.is_empty() or l["done"] or str(l["adventure"]) != str(run_state.get("adventure", "")):
		return {}
	record(champ)["done"].append(index)
	var paid = {"leg": l["name"], "currencies": {}, "outro": l["outro"]}
	for name in l["reward"]:
		if name == "relic_rarity":
			var r = _new_relic(str(l["reward"][name]), champ, index)
			if r != "":
				prog.grant_relic(r)
				paid["relic"] = r
			continue
		var amount = int(l["reward"][name])
		if amount > 0:
			prog.gain(champ, name, amount)
			paid["currencies"][name] = amount
	return paid

func _new_relic(rarity, champ, index) -> String:
	var ids = db.relics.keys().filter(func(id): return db.relics[id].get("rarity", "common") == rarity and not db.relics[id].get("champion", "") \
		and not prog.owned(id) and not db.relics[id].get("signature", false))
	ids.sort()
	if ids.is_empty():
		return ""
	return ids[abs(hash("%s|%d" % [champ, index])) % ids.size()]
