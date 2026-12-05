extends RefCounted
# Wayfarer stops, with no UI (docs/designs/poc_gap_list.md rows 1-4). Three things live here:
#   stop tiers  - non-battle stops roll common, rare or epic; rarer stops add options, gold, healing and discounts.
#   traders     - stop type "trader": a list of services paid in gold or Nexus health, prices growing per use.
#   events      - event options with requirements, chance outcomes, optional fights and run flags.
# Every number comes from content (stops.json, kind "tiers" / "trader" / "event"); the code holds no content.
# State stays JSON-safe inside AdventureRun.state. `run` is the AdventureRun that owns this helper.
const Rng = preload("res://src/engine/rng.gd")
const AdventureStructure = preload("res://src/adventure/adventure_structure.gd")

const TIERS = ["common", "rare", "epic"]
const TIER_RANK = {"common": 0, "rare": 1, "epic": 2}
const SERVICES = ["reroll", "revive", "heal", "max_nexus", "power", "item", "sell_card", "cut_card", "copy_card",
	"trade_power", "burden_ware"]
const DECK_SERVICES = ["sell_card", "cut_card", "copy_card"]
const RARITY_UP = {"common": "rare", "rare": "epic", "epic": "legendary", "legendary": "legendary"}
const BURDEN = "burden"   # item archetype of drawback items (sold cheap by some traders, never offered elsewhere)

var run

func _init(owner):
	run = owner

func db():
	return run.db

# ---------- config ----------
func tier_rules() -> Dictionary:
	for id in db().stops:
		if db().stops[id].get("kind", "") == "tiers":
			return db().stops[id]
	return {}

func library(kind) -> Array:
	var ids = []
	for id in db().stops:
		if db().stops[id].get("kind", "") == kind:
			ids.append(id)
	ids.sort()
	return ids

# A stable roll for one stop: the same seed, floor and stop always give the same answer, so nothing is saved.
func _stop_roll(n, salt) -> Variant:
	var s = run.state
	return Rng.new(hash("%s|%d|%d|%s|%s" % [salt, int(s.get("seed", 0)), int(s.get("floor", 1)), str(s.get("adventure", "")), n.get("id", "")]) & 0x7fffffff | 1)

# ---------- stop tiers ----------
# A stop's tier: its own "tier", else a roll when the stop type is tiered (rules "types") and the adventure does
# not set "stop_tiers": false.
func stop_tier(n) -> String:
	if typeof(n) != TYPE_DICTIONARY:
		return "common"
	if TIERS.has(str(n.get("tier", ""))):
		return str(n["tier"])
	var rules = tier_rules()
	if rules.is_empty() or not run.adventure().get("stop_tiers", true) or not rules.get("types", []).has(n.get("type", "")):
		return "common"
	# The standard opening (starting boon and first support) stays plain.
	var opening = AdventureStructure.opening(run.adventure())
	if opening.get("power", "") == n.get("id", "") or opening.get("champion", "") == n.get("id", ""):
		return "common"
	var tiers = rules.get("tiers", {})
	var total = 0
	for t in TIERS:
		total += max(0, int(tiers.get(t, {}).get("weight", 0)))
	if total <= 0:
		return "common"
	var r = _stop_roll(n, "tier")
	r.next_int(5)
	var roll = r.next_int(total)
	for t in TIERS:
		roll -= max(0, int(tiers.get(t, {}).get("weight", 0)))
		if roll < 0:
			return t
	return "common"

func tier_cfg(n) -> Dictionary:
	return tier_rules().get("tiers", {}).get(stop_tier(n), {})

# The reward a tiered stop gives: more options, a higher minimum rarity for powers and relics, extra gold.
func tiered_reward(reward, n) -> Dictionary:
	var cfg = tier_cfg(n)
	var r = reward.duplicate(true)
	if cfg.is_empty():
		return r
	if r.get("choose", "") != "":
		r["count"] = int(r.get("count", 3)) + int(cfg.get("extra_options", 0))
		var floor_rarity = str(cfg.get("min_rarity", ""))
		if floor_rarity != "" and r["choose"] in ["power", "relic"]:
			if run.RARITY_RANK.get(floor_rarity, 0) > run.RARITY_RANK.get(str(r.get("min_rarity", "common")), 0):
				r["min_rarity"] = floor_rarity
	if int(cfg.get("bonus_gold", 0)) > 0:
		r["gold"] = int(r.get("gold", 0)) + int(cfg["bonus_gold"])
	return r

func price_mult(n) -> float:
	return float(tier_cfg(n).get("price_mult", 1.0)) * run.curse_price_factor()

func heal_bonus(n) -> int:
	return int(tier_cfg(n).get("heal_bonus", 0))

func extra_options(n) -> int:
	return int(tier_cfg(n).get("extra_options", 0))

# ---------- traders ----------
# A trader stop names a trader ("trader": id), carries its own "services", or rolls one from the library.
func trader_for(n) -> Dictionary:
	if typeof(n.get("services")) == TYPE_ARRAY:
		return {"id": "", "name": n.get("name", "Trader"), "description": n.get("description", ""), "services": n["services"]}
	var id = str(n.get("trader", ""))
	if db().stops.has(id):
		return db().stops[id]
	var ids = library("trader")
	if ids.is_empty():
		return {}
	var total = 0
	for t in ids:
		total += max(1, int(db().stops[t].get("weight", 10)))
	var roll = _stop_roll(n, "trader").next_int(total)
	for t in ids:
		roll -= max(1, int(db().stops[t].get("weight", 10)))
		if roll < 0:
			return db().stops[t]
	return db().stops[ids[0]]

func open_trader(n) -> Dictionary:
	var t = trader_for(n)
	var mult = price_mult(n)
	var list = []
	for s in t.get("services", []):
		if typeof(s) != TYPE_DICTIONARY or not SERVICES.has(s.get("service", "")):
			continue
		if s["service"] == "burden_ware":
			for ware in _roll_burden_wares(int(s.get("count", 2)), s.get("pool", "")):
				var e = s.duplicate(true)
				e["card"] = ware
				e["limit"] = 1
				list.append(e)
			continue
		list.append(s.duplicate(true))
	for e in list:
		e["uses"] = 0
	return {"trader": t.get("id", ""), "name": t.get("name", n.get("name", "Trader")), "text": t.get("description", ""),
		"art": t.get("art", ""), "services": list, "price_mult": mult}

# Cards from the reward pool, each wearing one burden item; the derived ids are built in the card db.
func _roll_burden_wares(count, pool_name) -> Array:
	var burdens = []
	for id in db().items:
		if db().items[id].get("archetype", "") == BURDEN:
			burdens.append(id)
	burdens.sort()
	var cards = run._pool("card", pool_name).duplicate()
	run.rng.shuffle(cards)
	var out = []
	for cid in cards:
		if out.size() >= count or burdens.is_empty():
			break
		var options = burdens.filter(func(b): return db().why_no_item(cid, b) == "")
		if options.is_empty():
			continue
		var made = db().with_item(cid, options[run.rng.next_int(options.size())])
		if made != "":
			out.append(made)
	return out

# The current price of a service: its base price, times "growth" for each earlier use, times the stop's discount.
func service_price(s, mult = 1.0) -> Dictionary:
	var out = {}
	var grow = pow(float(s.get("growth", 1.0)), int(s.get("uses", 0)))
	for k in s.get("price", {}):
		out[k] = max(0, int(round(float(s["price"][k]) * grow * (mult if k == "gold" else 1.0))))
	return out

func services() -> Array:
	if run.state.get("status", "") != "trader":
		return []
	var out = []
	var offer = run.state["offer"]
	for s in offer.get("services", []):
		var e = s.duplicate(true)
		e["cost"] = service_price(s, float(offer.get("price_mult", 1.0)))
		out.append(e)
	return out

func needs_card(s) -> bool:
	return DECK_SERVICES.has(s.get("service", ""))

func needs_power(s) -> bool:
	return s.get("service", "") == "trade_power"

func _can_pay(cost) -> String:
	if run.state["gold"] < int(cost.get("gold", 0)):
		return "Not enough gold."
	if int(cost.get("nexus", 0)) > 0 and run.state["nexus"] <= int(cost.get("nexus", 0)):
		return "That would destroy your Nexus."
	return ""

func _pay(cost):
	run.state["gold"] -= int(cost.get("gold", 0))
	run.state["nexus"] -= int(cost.get("nexus", 0))
	run.state["stats"]["damage_taken"] += int(cost.get("nexus", 0))

# The gold a card sells for: "pays" plus "pays_per_cost" for each mana it costs (all copies with "all_copies").
func sell_value(s, deck_index) -> int:
	var deck = run.state["deck"]
	if deck_index < 0 or deck_index >= deck.size():
		return 0
	var c = db().cards.get(db().base_of(deck[deck_index]), {})
	var each = int(s.get("pays", 20)) + int(s.get("pays_per_cost", 0)) * int(c.get("cost", 0))
	return each * (_copies_of(deck[deck_index]) if s.get("all_copies", false) else 1)

func _copies_of(card_id) -> int:
	var base = db().base_of(card_id)
	return run.state["deck"].filter(func(id): return db().base_of(id) == base).size()

func why_cannot_use(index, deck_index = -1, power_id = "") -> String:
	if run.state.get("status", "") != "trader":
		return "You are not at a trader."
	var list = run.state["offer"].get("services", [])
	if index < 0 or index >= list.size():
		return "No such service."
	var s = list[index]
	if int(s.get("limit", 0)) > 0 and int(s.get("uses", 0)) >= int(s["limit"]):
		return "Sold out."
	var why = _can_pay(service_price(s, float(run.state["offer"].get("price_mult", 1.0))))
	if why != "":
		return why
	var deck = run.state["deck"]
	match s["service"]:
		"sell_card", "cut_card", "copy_card":
			if deck_index < 0 or deck_index >= deck.size():
				return "Choose a card from your deck."
			var base = db().base_of(deck[deck_index])
			if base == run.state["champion"] and s["service"] != "copy_card":
				return "Your champion cannot leave the deck."
			if db().cards.get(base, {}).get("champion", false) and s["service"] == "copy_card":
				return "Champions cannot be copied here."
			var leaving = 1
			if s["service"] == "cut_card" or (s["service"] == "sell_card" and s.get("all_copies", false)):
				leaving = _copies_of(deck[deck_index])
			if s["service"] != "copy_card" and deck.size() - leaving < run.MIN_DECK:
				return "Your deck must keep at least %d cards." % run.MIN_DECK
		"trade_power":
			if not run.state["powers"].has(power_id) or not db().powers.has(power_id):
				return "Choose one of your powers."
			if _trade_candidates(power_id).is_empty():
				return "Nothing rarer to trade for."
		"revive", "reroll", "heal", "max_nexus", "power", "item", "burden_ware":
			pass
	return ""

func _trade_candidates(power_id) -> Array:
	var want = RARITY_UP.get(db().powers[power_id].get("rarity", "common"), "rare")
	var out = []
	for id in run._pool("power", ""):
		if id != power_id and db().powers.has(id) and db().powers[id].get("rarity", "common") == want and run.why_no_power(id) == "":
			out.append(id)
	return out

# Uses a service. Choices (power, item) open a reward screen and come back to the trader afterwards.
func use(index, deck_index = -1, power_id = "") -> bool:
	if why_cannot_use(index, deck_index, power_id) != "":
		return false
	var offer = run.state["offer"]
	var s = offer["services"][index]
	var cost = service_price(s, float(offer.get("price_mult", 1.0)))
	_pay(cost)
	s["uses"] = int(s.get("uses", 0)) + 1
	var amount = max(1, int(s.get("amount", 1)))
	var deck = run.state["deck"]
	match s["service"]:
		"reroll":
			run.state["rerolls"] = int(run.state.get("rerolls", 0)) + amount
			run._log("Bought %d reroll%s" % [amount, "" if amount == 1 else "s"])
		"revive":
			run.state["revives"] = int(run.state.get("revives", 0)) + amount
			run._log("Bought a revive")
		"heal":
			var heal = int(s.get("amount", 0)) if not s.has("percent") else int(ceil(run.state["max_nexus"] * float(s["percent"]) / 100.0))
			run._log("Healed %d" % run.heal_nexus(heal))
		"max_nexus":
			run.state["max_nexus"] += amount
			run.state["nexus"] += amount
			run._log("Max Nexus +%d" % amount)
		"sell_card":
			var paid = sell_value(s, deck_index)
			var base = db().base_of(deck[deck_index])
			var name = db().cards[deck[deck_index]]["name"]
			if s.get("all_copies", false):
				_remove_all(base)
			else:
				deck.remove_at(deck_index)
				run.state["stats"]["cards_removed"] += 1
			run.state["gold"] += paid
			run.state["stats"]["gold_earned"] += paid
			run._log("Sold %s for %d gold" % [name, paid])
		"cut_card":
			var base = db().base_of(deck[deck_index])
			run._log("Cut every %s" % db().cards[deck[deck_index]]["name"])
			_remove_all(base)
		"copy_card":
			var id = deck[deck_index]
			for i in range(amount):
				run._add_card(id)
		"trade_power":
			var options = _trade_candidates(power_id)
			var got = options[run.rng.next_int(options.size())]
			run.state["powers"].erase(power_id)
			run._log("Traded %s away" % db().powers[power_id]["name"])
			run._add_power(got)
		"burden_ware":
			run._add_card(s["card"])
		"power", "item":
			run.state["stay"] = {"status": "trader", "offer": offer}
			var reward = {"choose": s["service"], "count": int(s.get("count", 3))}
			for k in ["min_rarity", "target", "pool"]:
				if s.has(k):
					reward[k] = s[k]
			run._grant(reward)
	run._sync_rng()
	return true

func _remove_all(base):
	var deck = run.state["deck"]
	for i in range(deck.size() - 1, -1, -1):
		if db().base_of(deck[i]) == base:
			deck.remove_at(i)
			run.state["stats"]["cards_removed"] += 1

# ---------- events ----------
func _has_flag(name) -> bool:
	return run.state.get("flags", []).has(name)

# Why an event option cannot be picked ("" = it can): its cost, then its "requires".
func why_not_option(option) -> String:
	var cost = option.get("cost", {})
	var why = _can_pay(cost)
	if why != "":
		return why
	var req = option.get("requires", {})
	if typeof(req) != TYPE_DICTIONARY:
		return ""
	if req.has("gold") and run.state["gold"] < int(req["gold"]):
		return "Needs %d gold." % int(req["gold"])
	if req.has("powers") and run.state["powers"].size() < int(req["powers"]):
		return "Needs %d powers." % int(req["powers"])
	if req.has("nexus") and run.state["nexus"] < int(req["nexus"]):
		return "Needs %d Nexus health." % int(req["nexus"])
	if req.has("region") and not run.run_regions().has(str(req["region"])):
		return "Needs a champion from %s." % str(req["region"])
	if req.has("champion"):
		var champs = run.run_champions()
		if not champs.has(str(req["champion"])):
			return "Needs %s." % db().champions.get(str(req["champion"]), {}).get("name", "a certain champion")
	if req.has("relic") and not (run.state.get("relics", []) + run.state.get("relics_found", [])).any(func(r): return str(r).split("+")[0] == str(req["relic"])):
		return "Needs the relic %s." % db().relics.get(str(req["relic"]), {}).get("name", "?")
	if req.has("flag") and not _has_flag(str(req["flag"])):
		return str(req.get("hint", "Something earlier on the road opens this."))
	if req.has("no_flag") and _has_flag(str(req["no_flag"])):
		return "You already chose otherwise."
	return ""

# Picks an option: pays its cost, sets its flags, then rolls one of its "outcomes" (or uses the option itself) and
# grants that reward. An option with "fight" starts an optional battle whose win gives the fight's reward.
func pick(option) -> bool:
	var cost = option.get("cost", {})
	_pay(cost)
	_add_flags(option.get("flags", []))
	run._log("Event: " + option.get("label", "?"))
	var result = option
	if typeof(option.get("outcomes")) == TYPE_ARRAY and not option["outcomes"].is_empty():
		result = _roll_outcome(option["outcomes"])
		var hurt = result.get("cost", {})
		run.state["gold"] = max(0, run.state["gold"] - int(hurt.get("gold", 0)))
		var dmg = min(int(hurt.get("nexus", 0)), run.state["nexus"] - 1)
		run.state["nexus"] -= max(0, dmg)
		run.state["stats"]["damage_taken"] += max(0, dmg)
		_add_flags(result.get("flags", []))
	if str(result.get("text", "")) != "":
		run.state["notice"] = str(result["text"])
		run._log(str(result["text"]))
	if typeof(option.get("fight")) == TYPE_DICTIONARY:
		var f = option["fight"]
		run.state["fight"] = {"enemy": f.get("enemy", {}).duplicate(true), "reward": f.get("reward", {}).duplicate(true),
			"name": f.get("name", option.get("label", "Battle"))}
		run.state["status"] = "combat"
		run.state["combat"] = {"seed": run.rng.next_int(0x7fffffff), "history": []}
		run._log("Battle: " + run.state["fight"]["name"])
		run._sync_rng()
		return true
	run._grant(result.get("reward", {}))
	return true

func _add_flags(list):
	if typeof(list) != TYPE_ARRAY or list.is_empty():
		return
	var flags = run.state.get("flags", [])
	for f in list:
		if not flags.has(str(f)):
			flags.append(str(f))
	run.state["flags"] = flags

func _roll_outcome(outcomes) -> Dictionary:
	var total = 0
	for o in outcomes:
		total += max(0, int(o.get("weight", 1)))
	var roll = run.rng.next_int(max(1, total))
	for o in outcomes:
		roll -= max(0, int(o.get("weight", 1)))
		if roll < 0:
			return o
	return outcomes[0]

# The odds of an option's outcomes, for the event screen: ["60%: ...", ...].
static func odds(option) -> Array:
	var out = []
	var list = option.get("outcomes", [])
	if typeof(list) != TYPE_ARRAY or list.is_empty():
		return out
	var total = 0
	for o in list:
		total += max(0, int(o.get("weight", 1)))
	for o in list:
		out.append("%d%%: %s" % [int(round(100.0 * max(0, int(o.get("weight", 1))) / max(1, total))), o.get("label", o.get("text", "?"))])
	return out
