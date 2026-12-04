extends "res://tests/suite.gd"
# Reward card flips (src/ui/reward_reveal.gd, adventure_screens._reveal_rewards).
const RewardRevealT = preload("res://src/ui/reward_reveal.gd")
const SaveSystem = preload("res://src/save/save_system.gd")

func test_reward_cards_flip_once_per_offer():
	var steps = RewardRevealT.plan(["common", "rare", "legendary"], "full")
	check(steps.size() == 3 and steps[0]["flip"] and steps[1]["at"] > steps[0]["at"], "each card turns over, one after another")
	check(not steps[0]["burst"] and steps[1]["burst"] and steps[2]["rarity"] == "legendary", "rare and better finish with a burst")
	check(RewardRevealT.plan(["epic"], "reduced")[0]["flip"] == false and not RewardRevealT.plan(["epic"], "reduced")[0]["burst"], "reduced effects: a fade")
	check(RewardRevealT.plan(["rare"], "off").is_empty(), "effects off: nothing")
	check(RewardRevealT.plan(["mystery"], "full")[0]["rarity"] == "common", "unknown rarity counts as common")
	check(RewardRevealT.duration(steps) > steps[2]["at"], "a reveal has a length")
	# on the reward screen
	SaveSystem.new("user://test_adv_profiles").delete_run("default")   # start fresh even after an earlier run
	var ui = runner.make_adventure_ui()
	ui.profile["settings"]["effects"] = "full"
	ui.start_adventure("base:adv_ashen_road", "base:starter_orla", 314)
	var powers = ui.db.powers.keys().slice(0, 3)
	ui.run.state["status"] = "reward"
	ui.run.state["offer"] = {"kind": "power", "options": powers}
	ui.show_run()
	var plan = ui.adventure_ui.last_reveal_plan
	check(plan.size() == 3 and plan[0]["rarity"] == ui.db.powers[powers[0]].get("rarity", "common"), "the offer is revealed with each power's rarity")
	ui.show_run()
	check(ui.adventure_ui.last_reveal_plan.is_empty(), "shown again (a redraw): no second reveal")
	ui.run.state["offer"] = {"kind": "power", "options": [powers[2], powers[1], powers[0]]}
	ui.show_run()
	check(ui.adventure_ui.last_reveal_plan.size() == 3, "a new offer (a reroll) is revealed again")
	check(ui.adventure_ui.reward_rarity("champion", "x") == "legendary", "champions are legendary")
	check(ui.adventure_ui.reward_rarity("card", "base:veyra") == "epic" and ui.adventure_ui.reward_rarity("card", "base:recruit") == "common", "champion cards are epic, others common")
	completed = true
