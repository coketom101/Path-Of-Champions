extends RefCounted
# Keeps an ability's words in step with its trigger (studio rule builder, no UI, tested).
# Changing a trigger used to keep every effect as it was, so "that unit" could point at nothing
# and the card text still named the old trigger. retrigger() changes the trigger, fixes what can
# no longer work, rewrites the card text's wording, and returns notes plus suggestions for the
# studio to show (each suggestion names an effect that could aim at the new trigger's unit).
const Vocab = preload("res://src/content/vocabulary.gd")
const Describe = preload("res://src/content/describe.gd")

# Triggers whose event names a unit ("that unit"). Checked against the engine's fire sites.
const EVENT_UNIT = ["ally_equipped", "ally_summoned", "ally_kills", "ally_strikes_nexus", "ally_attacks", "spell_cast",
	"champion_levels_up", "on_block", "ally_blocks", "on_damaged", "you_heal", "ally_forged", "enemy_frostbitten",
	"on_support", "you_steal", "you_capture", "ally_wins_duel", "ally_refuses_death", "ally_gains_stacks", "on_struck",
	"ally_grafted", "ally_honed", "ally_joins", "talisman_rolled", "mask_shatters", "knot_played", "gambit_pays",
	"on_survive_damage", "ally_survives_damage", "reflection_shatters", "card_played", "enemy_plays"]
# Triggers whose event names a card ("that card").
const EVENT_CARD = ["on_kill", "on_death", "spell_cast", "card_drawn", "card_discarded", "card_created", "landmark_destroyed",
	"you_steal", "you_capture", "ally_refuses_death", "on_rival_defeated", "ally_joins", "on_beat", "knot_played",
	"card_played", "enemy_plays", "ally_dies", "enemy_dies", "reflection_shatters"]
# Targets that a "When an ally ..." trigger most likely meant as "that unit".
const GROUP_TARGETS = ["ally_champions", "all_allies", "other_allies", "strongest_ally", "weakest_ally", "random_ally",
	"strongest_other_ally", "weakest_other_ally", "all_equipped_allies", "attacking_allies", "summoned"]
const UNIT_CONDITIONS = ["event_unit_is_champion", "event_unit_has_keyword", "event_is_other", "event_unit_survives",
	"event_unit_is_ally", "event_unit_has_stacks"]
const CARD_CONDITIONS = ["event_card_is", "event_card_type", "event_card_subtype", "event_card_is_champion"]

static func has_unit(trigger) -> bool:
	return trigger in EVENT_UNIT

static func has_card(trigger) -> bool:
	return trigger in EVENT_CARD

# Changes `a`'s trigger in place. `entry` is the card, power or relic holding it (its "text" is
# reworded); `on_unit` says whether "me" is a unit. Returns {"notes": [String], "suggest": [path]}.
static func retrigger(db, entry, a, trigger, on_unit) -> Dictionary:
	var old = str(a.get("trigger", ""))
	var notes = []
	if old == trigger:
		return {"notes": notes, "suggest": []}
	var old_words = Describe.ability(db, a)
	a["trigger"] = trigger
	# Conditions about "that unit"/"that card" can never be true without one: drop them.
	var conds = a.get("conditions", [])
	if typeof(conds) == TYPE_ARRAY:
		for c in conds.duplicate():
			var why = _dead_condition(c, trigger)
			if why != "":
				conds.erase(c)
				notes.append("Removed the condition \"%s\": %s." % [Describe.condition(db, c), why])
		if conds.is_empty():
			a.erase("conditions")
	# Effects aimed at "that unit" need a unit to aim at.
	if not has_unit(trigger):
		var to = "self" if on_unit else "strongest_ally"
		for path in _paths_with_target(a.get("effects", []), "event_unit", []):
			var e = effect_at(a, path)
			e["target"] = to
			notes.append("Effect %s aimed at \"that unit\", which \"%s\" doesn't have: it now aims at %s." % [_path_name(path), Vocab.TRIGGERS.get(trigger, trigger), Vocab.TARGETS[to]])
	var reworded = reword(db, entry, old, old_words, a)
	if reworded != "":
		notes.append(reworded)
	return {"notes": notes, "suggest": suggestions(a)}

# Effects that aim at a group of allies while the trigger names a unit: likely meant "that unit".
static func suggestions(a) -> Array:
	if not has_unit(str(a.get("trigger", ""))):
		return []
	var out = []
	for t in GROUP_TARGETS:
		out.append_array(_paths_with_target(a.get("effects", []), t, []))
	out.sort()
	return out

static func aim_at_unit(a, path):
	var e = effect_at(a, path)
	if e != null:
		e["target"] = "event_unit"

static func describe_suggestion(a, path) -> String:
	var e = effect_at(a, path)
	if e == null:
		return ""
	return "Effect %s aims at %s. Aim it at that unit instead?" % [_path_name(path), Vocab.TARGETS.get(str(e.get("target", "")), str(e.get("target", "")))]

# Rewrites the entry's text after a trigger change: the generated wording of the whole ability
# when the text holds it, otherwise the old trigger's name. Returns a note, or "" if nothing changed.
static func reword(db, entry, old_trigger, old_words, a) -> String:
	if entry == null or typeof(entry.get("text")) != TYPE_STRING or entry["text"] == "":
		return ""
	var text = str(entry["text"])
	var new_words = Describe.ability(db, a)
	if old_words != "" and text.find(old_words) >= 0:
		entry["text"] = text.replace(old_words, new_words)
		return "The card text now reads \"%s\"." % new_words
	var old_label = str(Vocab.TRIGGERS.get(old_trigger, ""))
	var new_label = str(Vocab.TRIGGERS.get(a.get("trigger", ""), ""))
	# Hand-written text: swap the old trigger's name when it appears exactly once.
	for form in [old_label, old_label.split(" (")[0]]:
		if form != "" and text.count(form) == 1:
			entry["text"] = text.replace(form, new_label.split(" (")[0])
			return "The card text now says \"%s\" where it said \"%s\"; check the rest of the sentence." % [new_label.split(" (")[0], form]
	return ""

static func effect_at(a, path) -> Variant:
	var list = a.get("effects", [])
	var e = null
	var i = 0
	while i < path.size():
		var step = path[i]
		if typeof(step) == TYPE_STRING:
			if e == null or typeof(e.get(step)) != TYPE_ARRAY:
				return null
			list = e[step]
			i += 1
			if _kind(e, step) == "options":
				if i >= path.size() or int(path[i]) >= list.size():
					return null
				list = list[int(path[i])]
				i += 1
			continue
		if typeof(list) != TYPE_ARRAY or int(step) >= list.size():
			return null
		e = list[int(step)]
		i += 1
	return e

static func _paths_with_target(list, target, prefix) -> Array:
	var out = []
	if typeof(list) != TYPE_ARRAY:
		return out
	for i in range(list.size()):
		var e = list[i]
		if typeof(e) != TYPE_DICTIONARY:
			continue
		var here = prefix + [i]
		if str(e.get("target", "")) == target:
			out.append(here)
		for key in e:
			if typeof(e[key]) != TYPE_ARRAY:
				continue
			match _kind(e, key):
				"effects":
					out.append_array(_paths_with_target(e[key], target, here + [key]))
				"options":
					for j in range(e[key].size()):
						out.append_array(_paths_with_target(e[key][j], target, here + [key, j]))
	return out

# The param kind of `key` on effect `e` ("effects", "options", ...), from the vocabulary.
static func _kind(e, key) -> String:
	return str(Vocab.OPS.get(str(e.get("op", "")), {}).get("params", {}).get(key, ""))

static func _path_name(path) -> String:
	var nums = []
	for step in path:
		if typeof(step) != TYPE_STRING:
			nums.append(str(int(step) + 1))
	return ".".join(PackedStringArray(nums))

static func _dead_condition(c, trigger) -> String:
	if typeof(c) != TYPE_DICTIONARY:
		return ""
	var t = str(c.get("type", ""))
	if t in UNIT_CONDITIONS and not has_unit(trigger):
		return "\"%s\" has no \"that unit\"" % Vocab.TRIGGERS.get(trigger, trigger)
	if t in CARD_CONDITIONS and not has_card(trigger):
		return "\"%s\" has no \"that card\"" % Vocab.TRIGGERS.get(trigger, trigger)
	if t == "not":
		return _dead_condition(c.get("condition", {}), trigger)
	return ""
