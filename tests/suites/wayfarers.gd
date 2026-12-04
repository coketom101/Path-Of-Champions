extends "res://tests/suite.gd"
# Wayfarer stops (src/adventure/wayfarers.gd): stop tiers, traders and richer events, their content and screens.
const AdventureRun = preload("res://src/adventure/adventure_run.gd")
const Validator = preload("res://src/content/validator.gd")
const MapGenerator = preload("res://src/adventure/map_generator.gd")
const Wayfarers = preload("res://src/adventure/wayfarers.gd")

# A run on a small custom map: the given stops in a row, then a final battle. Tiers are off unless asked for.
func _run_on(nodes, tiers = false, seed_value = 5):
	var run = AdventureRun.new(db)
	run.start("base:adv_ashen_road", "base:starter_veyra", seed_value)
	var adv = db.adventures["base:adv_ashen_road"].duplicate(true)
	var boss = adv["nodes"].filter(func(n): return n["type"] == "boss")[0].duplicate(true)
	boss["id"] = "end"
	boss["next"] = []
	adv["nodes"] = nodes + [boss]
	adv["start"] = {"nodes": [nodes[0]["id"]]}
	adv["stop_tiers"] = tiers
	run.state["generated"] = adv
	return run

func _service(run, kind):
	var list = run.state["offer"]["services"]
	for i in range(list.size()):
		if list[i]["service"] == kind:
			return i
	return -1

func _not_champion(run):
	for i in range(run.state["deck"].size()):
		if db.base_of(run.state["deck"][i]) != run.state["champion"]:
			return i
	return -1

func test_content_loads_and_validates():
	var rules = AdventureRun.new(db).wayfarers().tier_rules()
	check(rules.get("tiers", {}).has("epic"), "the stop tier table loads from stops.json")
	var w = AdventureRun.new(db).wayfarers()
	check(w.library("trader").size() >= 10 and w.library("event").size() >= 10, "ten traders and ten library events")
	var v = Validator.new(db)
	for id in db.stops:
		check(v.validate("stops", db.stops[id]).is_empty(), "stops entry is valid: %s %s" % [id, v.validate("stops", db.stops[id])])
	var bad = {"id": "custom:bad", "name": "Bad", "kind": "trader", "services": [{"service": "teleport"}]}
	check(not v.validate("stops", bad).is_empty(), "an unknown service is refused")
	var burdens = db.items.keys().filter(func(id): return db.items[id].get("archetype", "") == Wayfarers.BURDEN)
	check(burdens.size() >= 3, "burden items exist")
	completed = true

func test_tiers_add_options_gold_and_rarity():
	var run = _run_on([{"id": "p", "type": "power", "x": 0, "y": 0, "next": ["end"], "tier": "epic"}])
	var gold = run.state["gold"]
	check(run.stop_tier(run.node("p")) == "epic", "a stop's own tier wins")
	check(run.enter("p") and run.state["status"] == "reward", "the epic power stop opens a choice")
	check(run.state["offer"]["options"].size() == 4, "epic stops offer one more option: %d" % run.state["offer"]["options"].size())
	check(run.state["offer"]["options"].all(func(id): return AdventureRun.RARITY_RANK[db.powers[id].get("rarity", "common")] >= 1), "epic stops offer rare or better powers")
	check(run.state["gold"] == gold + 25, "and pay bonus gold")
	var plain = _run_on([{"id": "p", "type": "power", "x": 0, "y": 0, "next": ["end"]}])
	check(plain.stop_tier(plain.node("p")) == "common", "an adventure with stop_tiers false rolls no tiers")
	plain.enter("p")
	check(plain.state["offer"]["options"].size() == 3, "a common stop keeps three options")
	# rolled tiers are stable and follow the weights
	var counts = {"common": 0, "rare": 0, "epic": 0}
	for i in range(300):
		var r = _run_on([{"id": "c%d" % i, "type": "card", "x": 0, "y": 0, "next": ["end"]}], true, 7)
		counts[r.stop_tier(r.node("c%d" % i))] += 1
		check(r.stop_tier(r.node("c%d" % i)) == r.stop_tier(r.node("c%d" % i)), "the same stop always rolls the same tier")
	check(counts["common"] > counts["rare"] and counts["rare"] > counts["epic"] and counts["epic"] > 0, "tiers follow their weights: %s" % counts)
	var battle = _run_on([{"id": "b", "type": "encounter", "x": 0, "y": 0, "next": ["end"], "enemy": {"deck": "base:deck_sennet"}}], true)
	check(battle.stop_tier(battle.node("b")) == "common", "battles have no tier")
	completed = true

func test_tiered_shop_and_healer():
	var run = _run_on([{"id": "s", "type": "shop", "x": 0, "y": 0, "next": ["end"], "tier": "epic"}])
	var plain = _run_on([{"id": "s", "type": "shop", "x": 0, "y": 0, "next": ["end"]}])
	run.enter("s")
	plain.enter("s")
	var cards = run.state["offer"]["items"].filter(func(i): return i["kind"] == "card")
	check(cards.size() == plain.state["offer"]["items"].filter(func(i): return i["kind"] == "card").size() + 1, "an epic shop sells one more card")
	check(run.state["offer"]["removal_price"] < plain.state["offer"]["removal_price"], "and sells cheaper")
	var heal = _run_on([{"id": "h", "type": "healer", "x": 0, "y": 0, "next": ["end"], "tier": "rare"}])
	var heal0 = _run_on([{"id": "h", "type": "healer", "x": 0, "y": 0, "next": ["end"]}])
	heal.enter("h")
	heal0.enter("h")
	check(heal.heal_amount() == heal0.heal_amount() + 3, "a rare healer heals 3 more")
	completed = true

func test_trader_services():
	var services = [{"service": "reroll", "price": {"gold": 10}, "growth": 2.0},
		{"service": "revive", "price": {"gold": 50}, "limit": 1},
		{"service": "sell_card", "price": {}, "pays": 20, "pays_per_cost": 5},
		{"service": "cut_card", "price": {"nexus": 1}, "growth": 2.0},
		{"service": "copy_card", "price": {"gold": 20}},
		{"service": "max_nexus", "price": {"gold": 5}, "amount": 3},
		{"service": "heal", "price": {"gold": 5}, "percent": 50}]
	var run = _run_on([{"id": "t", "type": "trader", "x": 0, "y": 0, "next": ["end"], "services": services}])
	run.state["gold"] = 200
	check(run.enter("t") and run.state["status"] == "trader", "a trader stop opens the trader")
	var w = run.wayfarers()
	var rr = _service(run, "reroll")
	var before = int(run.state.get("rerolls", 0))
	check(w.use(rr) and int(run.state["rerolls"]) == before + 1 and run.state["gold"] == 190, "a reroll costs 10")
	check(w.services()[rr]["cost"]["gold"] == 20, "the next reroll costs double")
	check(w.use(rr) and run.state["gold"] == 170, "and is paid at the new price")
	var rv = _service(run, "revive")
	var revives = int(run.state.get("revives", 0))
	check(w.use(rv) and int(run.state["revives"]) == revives + 1, "a revive can be bought")
	check(w.why_cannot_use(rv) == "Sold out.", "once")
	# selling a card pays by its cost
	var i = _not_champion(run)
	var card = run.state["deck"][i]
	var size = run.state["deck"].size()
	var gold = run.state["gold"]
	var sell = _service(run, "sell_card")
	check(w.why_cannot_use(sell) != "", "selling needs a card")
	var champ_at = run.state["deck"].find(run.state["deck"].filter(func(id): return db.base_of(id) == run.state["champion"])[0])
	check(w.why_cannot_use(sell, champ_at) != "", "the champion cannot be sold")
	check(w.use(sell, i) and run.state["deck"].size() == size - 1 and run.state["gold"] == gold + 20 + 5 * int(db.cards[db.base_of(card)]["cost"]), "a sold card pays 20 + 5 per mana")
	# cutting removes every copy and costs Nexus health, doubling
	i = _not_champion(run)
	var base = db.base_of(run.state["deck"][i])
	var copies = run.state["deck"].filter(func(id): return db.base_of(id) == base).size()
	size = run.state["deck"].size()
	var nexus = run.state["nexus"]
	var cut = _service(run, "cut_card")
	check(w.use(cut, i) and run.state["deck"].size() == size - copies and run.state["nexus"] == nexus - 1, "cutting removes every copy for 1 Nexus health")
	check(not run.state["deck"].any(func(id): return db.base_of(id) == base), "none are left")
	check(w.services()[cut]["cost"]["nexus"] == 2, "the next cut costs 2")
	# copying keeps items
	i = _not_champion(run)
	var id = run.state["deck"][i]
	var count = run.state["deck"].count(id)
	check(w.use(_service(run, "copy_card"), i) and run.state["deck"].count(id) == count + 1, "a copied card joins the deck")
	var max_n = run.state["max_nexus"]
	check(w.use(_service(run, "max_nexus")) and run.state["max_nexus"] == max_n + 3, "max Nexus can be bought")
	run.state["nexus"] = 2
	check(w.use(_service(run, "heal")) and run.state["nexus"] > 2, "healing by percent")
	# the deck keeps its minimum size
	run.state["deck"] = run.state["deck"].slice(0, AdventureRun.MIN_DECK)
	i = _not_champion(run)
	check(w.why_cannot_use(_service(run, "cut_card"), i).begins_with("Your deck must keep"), "cuts never take the deck below its minimum")
	check(run.leave() and run.state["status"] == "map", "leaving the trader goes back to the map")
	completed = true

func test_trader_choices_come_back_and_trade_powers():
	var services = [{"service": "power", "price": {"nexus": 2}, "count": 3}, {"service": "trade_power", "price": {"gold": 5}}]
	var run = _run_on([{"id": "t", "type": "trader", "x": 0, "y": 0, "next": ["end"], "services": services}])
	run.state["gold"] = 100
	run.enter("t")
	var w = run.wayfarers()
	var powers = run.state["powers"].size()
	check(w.use(0) and run.state["status"] == "reward" and run.state["offer"]["kind"] == "power", "a power service opens a power choice")
	check(run.choose_reward(0) and run.state["powers"].size() == powers + 1, "the power is taken")
	check(run.state["status"] == "trader" and run.state["offer"]["services"][0]["uses"] == 1, "and the trader is open again, the service used once")
	check(run.wayfarers().services()[0]["cost"]["nexus"] == 2, "a service without growth keeps its price")
	var common = db.powers.keys().filter(func(id): return db.powers[id].get("rarity", "common") == "common" and run.why_no_power(id) == "")
	common.sort()
	run.state["powers"].append(common[0])
	check(run.wayfarers().use(1, -1, common[0]), "a common power can be traded")
	check(not run.state["powers"].has(common[0]) and db.powers[run.state["powers"][-1]].get("rarity", "") == "rare", "for a rare one")
	check(run.wayfarers().why_cannot_use(1, -1, "base:nope") != "", "only your own powers can be traded")
	completed = true

func test_burden_wares():
	var run = _run_on([{"id": "t", "type": "trader", "x": 0, "y": 0, "next": ["end"], "services": [{"service": "burden_ware", "price": {"gold": 8}, "count": 3}]}])
	run.state["gold"] = 50
	run.enter("t")
	var list = run.state["offer"]["services"]
	check(list.size() == 3, "three damaged cards for sale")
	check(list.all(func(s): return s["card"].contains("@") and db.items[s["card"].split("@")[1]].get("archetype", "") == Wayfarers.BURDEN), "each wears a burden item")
	var card = list[0]["card"]
	check(run.wayfarers().use(0) and run.state["deck"].has(card) and run.state["gold"] == 42, "a damaged card is cheap")
	check(run.wayfarers().why_cannot_use(0) == "Sold out.", "and sold once")
	# burden items never turn up as normal item rewards
	var r = _run_on([{"id": "i", "type": "item", "x": 0, "y": 0, "next": ["end"], "reward": {"choose": "item", "count": 30}}])
	r.enter("i")
	check(r.state["offer"]["options"].all(func(o): return db.items[o["item"]].get("archetype", "") != Wayfarers.BURDEN), "burden items stay out of item rewards")
	completed = true

func test_events_requirements_outcomes_and_flags():
	var ev = {"text": "x", "options": [
		{"label": "Key", "flags": ["key"], "text": "Got it.", "reward": {"gold": 1}},
		{"label": "Door", "requires": {"flag": "key", "hint": "Find the key."}, "reward": {"gold": 50}},
		{"label": "Frost", "requires": {"region": "Frostmere"}, "reward": {}},
		{"label": "Rich", "requires": {"gold": 999}, "reward": {}},
		{"label": "Dice", "outcomes": [{"weight": 1, "text": "A", "reward": {"gold": 10}}, {"weight": 1, "text": "B", "reward": {"gold": 20}, "cost": {"nexus": 3}}]}]}
	var run = _run_on([{"id": "e1", "type": "event", "x": 0, "y": 0, "next": ["e2"], "event": ev},
		{"id": "e2", "type": "event", "x": 1, "y": 0, "next": ["s"], "event": ev},
		{"id": "s", "type": "gold", "x": 2, "y": 0, "next": ["end"], "reward": {"gold": 5}, "secret": {"flags": ["key"], "hint": "take a key"}}])
	run.enter("e1")
	check(run.why_cannot_pick(1) == "Find the key.", "a flag requirement shows its hint")
	check(run.why_cannot_pick(2).contains("Frostmere"), "a region requirement names the region")
	check(run.why_cannot_pick(3).contains("999"), "a gold requirement")
	check(run.is_hidden(run.node("s")) and run.secret_hint(run.node("s")).contains("take a key"), "a flag secret is hidden with its hint")
	check(run.pick_event(0) and run.state["flags"] == ["key"] and run.state["notice"] == "Got it.", "an option sets its flag and shows its text")
	check(not run.is_hidden(run.node("s")), "the flag opens the secret stop")
	run.enter("e2")
	check(not run.state.has("notice"), "the notice clears on the next stop")
	check(run.why_cannot_pick(1) == "", "the flag opens the door")
	var gold = run.state["gold"]
	check(run.pick_event(4) and run.state["gold"] in [gold + 10, gold + 20] and run.state["notice"] in ["A", "B"], "a chance option rolls one outcome")
	check(Wayfarers.odds(ev["options"][4]) == ["50%: A", "50%: B"], "odds are shown as percentages")
	# outcomes are reproducible from the seed
	var seen = {}
	for s in range(40):
		var r = _run_on([{"id": "e1", "type": "event", "x": 0, "y": 0, "next": ["end"], "event": ev}], false, s + 1)
		r.enter("e1")
		r.pick_event(4)
		seen[r.state["notice"]] = true
		var again = _run_on([{"id": "e1", "type": "event", "x": 0, "y": 0, "next": ["end"], "event": ev}], false, s + 1)
		again.enter("e1")
		again.pick_event(4)
		check(again.state["notice"] == r.state["notice"], "the same seed rolls the same outcome")
	check(seen.size() == 2, "both outcomes happen")
	completed = true

func test_event_fight_gives_its_reward():
	var foe = {"deck": "base:deck_sennet", "nexus": 3}
	var ev = {"text": "x", "options": [{"label": "Fight", "fight": {"name": "Duel", "enemy": foe, "reward": {"gold": 33}}}, {"label": "Leave", "reward": {}}]}
	var run = _run_on([{"id": "e", "type": "event", "x": 0, "y": 0, "next": ["end"], "event": ev}])
	run.enter("e")
	check(run.pick_event(0) and run.state["status"] == "combat", "a fight option starts a battle")
	var cfg = run.encounter_config()
	check(cfg["name"] == "Duel" and cfg["enemy"]["deck"] == "base:deck_sennet", "against the fight's enemy")
	var gold = run.state["gold"]
	check(run.finish_combat(0, run.state["nexus"]), "the fight is won")
	check(run.state["gold"] == gold + 33 and not run.state.has("fight"), "and pays the fight's reward")
	check(run.state["status"] == "map" and run.available_nodes() == ["end"], "then the road goes on")
	# a lost fight uses a revive like any battle and keeps the fight
	var r2 = _run_on([{"id": "e", "type": "event", "x": 0, "y": 0, "next": ["end"], "event": ev}])
	r2.state["revives"] = 1
	r2.enter("e")
	r2.pick_event(0)
	r2.finish_combat(1, 5)
	check(r2.state["status"] == "defeated" and r2.use_revive() and r2.encounter_config()["name"] == "Duel", "a revive retries the same fight")
	completed = true

func test_generated_maps_and_base_adventures_have_traders():
	var seen_trader = false
	var seen_library = false
	var names = {}
	for id in db.stops:
		if db.stops[id].get("kind", "") == "event":
			names[db.stops[id]["name"]] = true
	for s in range(30):
		var adv = MapGenerator.new(db).generate(100 + s, {"id": "gen:test", "columns": 9})
		for n in adv["nodes"]:
			if n["type"] == "trader":
				seen_trader = seen_trader or db.stops.has(n.get("trader", ""))
			if n["type"] == "event" and names.has(n.get("name", "")):
				seen_library = true
		check(Validator.new(db).validate("adventures", adv).is_empty(), "generated maps with traders are valid")
	check(seen_trader and seen_library, "generated maps place traders and library events")
	for id in db.adventures:
		if not id.begins_with("base:"):
			continue
		var types = db.adventures[id]["nodes"].map(func(n): return n["type"])
		check(types.has("trader"), "%s has a trader stop" % id)
	completed = true

func test_trader_screen_and_tier_gems():
	var ui = make_ui(3)
	var services = [{"service": "reroll", "label": "Spin", "price": {"gold": 10}, "growth": 2.0},
		{"service": "sell_card", "label": "Pawn", "price": {}, "pays": 20}]
	var run = _run_on([{"id": "t", "type": "trader", "x": 0, "y": 0, "next": ["end"], "services": services, "tier": "rare"}])
	run.state["gold"] = 50
	ui.run = run
	run.enter("t")
	ui.show_run()
	check(ui.adventure_ui.tier_text("rare").begins_with("Rare stop"), "the tier is explained")
	var spin = _find_button(ui, "Spin")
	check(spin != null and spin.text.contains("9 gold"), "a rare trader's price is discounted: %s" % (spin.text if spin != null else "none"))
	spin.pressed.emit()
	check(int(run.state["rerolls"]) >= 1 and run.state["gold"] == 41, "pressing a service uses it")
	_find_button(ui, "Pawn").pressed.emit()
	check(_named(ui, "TraderPick") != null, "a card service opens a card picker")
	ui.adventure_ui.trader_pick = -1
	run.leave()
	ui.show_run()
	check(ui.screen == "adventure", "back on the map")
	ui.saves.delete_run(ui.PROFILE)   # the screen saved this test run; later tests start their own
	ui.run = null
	completed = true

func _find_button(node, prefix) -> Variant:
	if node is Button and node.text.begins_with(prefix):
		return node
	for c in node.get_children():
		var hit = _find_button(c, prefix)
		if hit != null:
			return hit
	return null

func _named(node, wanted) -> Variant:
	if node.name == wanted:
		return node
	for c in node.get_children():
		var hit = _named(c, wanted)
		if hit != null:
			return hit
	return null
