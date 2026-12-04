"""Adventure powers batch 2: about 80 universal powers and one power for every base champion.

Universal powers ("universal": true) join every adventure's power pool by themselves (AdventureRun._pool), so the
adventures do not list them. Each carries a rarity and an archetype tag, and some use the power rules
(src/adventure/adventure_run.gd "power rules"): requires, excludes, weight, synergy, stack, on_gain, after_win.
Champion powers ("champion") are only offered when that champion is yours or a support.
Designed fresh: original names, numbers and text, not ports of any other game's powers.
Run from the project root. It rewrites its own fragment files (content/base/powers/adventure_powers2.json and
champion_powers2.json) and keeps hand edits only by re-running after you change this script; the JSON wins after
tuning, so edit the JSON for small changes."""
import json
import os

OUT = "content/base/powers/"

# ---------------- helpers ----------------
def ab(trigger, effects, conditions=None, restriction=None):
    a = {"trigger": trigger, "effects": effects}
    if conditions:
        a["conditions"] = conditions
    if restriction:
        a["restriction"] = restriction
    return a

def per_round(n=1):
    return {"per_round": n}

def per_game(n=1):
    return {"per_game": n}

def perm(target, p=0, h=0):
    return {"op": "buff", "target": target, "power": p, "health": h, "duration": "permanent"}

def temp(target, p=0, h=0):
    return {"op": "buff", "target": target, "power": p, "health": h, "duration": "round"}

def kw(target, k, duration="permanent"):
    return {"op": "grant_keyword", "target": target, "keyword": k, "duration": duration}

def stacks(target, k, n=1):
    return {"op": "add_stacks", "target": target, "keyword": k, "amount": n}

def dmg(target, n):
    return {"op": "damage", "target": target, "amount": n}

def heal(target, n):
    return {"op": "heal", "target": target, "amount": n}

def draw(n=1):
    return {"op": "draw", "amount": n}

def create(card, n=1):
    e = {"op": "create", "card": card}
    if n != 1:
        e["count"] = n
    return e

def summon(card, n=1):
    e = {"op": "summon", "card": card}
    if n != 1:
        e["count"] = n
    return e

def counter(name, n=1):
    return {"op": "add_counter", "counter": name, "amount": n}

def has_kw(k):
    return {"type": "event_unit_has_keyword", "keyword": k}

def cmp(left, op, right):
    return {"type": "compare", "left": left, "op": op, "right": right}

def round_is(n):
    return cmp({"round": True}, "==", n)

def from_round(n):
    return {"type": "round_at_least", "value": n}

def cost_of_event(op, n):
    return cmp({"stat": "cost", "of": "event_unit"}, op, n)

def power_of_event(op, n):
    return cmp({"stat": "power", "of": "event_unit"}, op, n)

def count(what, op, n):
    return cmp({"count": what}, op, n)

def deck(tag, n):
    return {"deck": tag, "at_least": n}

POWERS = []
CHAMPION_POWERS = []

def power(key, name, rarity, archetype, text, abilities, **rules):
    p = {"id": "base:power_" + key, "name": name, "rarity": rarity, "archetype": archetype, "universal": True,
         "text": text, "abilities": abilities}
    p.update(rules)
    POWERS.append(p)
    return p["id"]

def pid(key):
    return "base:power_" + key

# =====================================================================================================
# COMMON (30): small, readable boosts. Many stack (take them again for more).
# =====================================================================================================
power("quilted_coats", "Quilted Coats", "common", "defence",
      "When you summon an ally with 1 Health, grant it +0|+2.",
      [ab("ally_summoned", [perm("event_unit", 0, 2)], [cmp({"stat": "health", "of": "event_unit"}, "==", 1)])])
power("coin_purse", "Coin Purse", "common", "economy",
      "After each battle you win, gain 8 gold. (Stacks up to 3.)", [], after_win={"gold": 8}, stack=3)
power("trail_rations", "Trail Rations", "common", "economy",
      "When you take this, gain 4 max Nexus health. (Stacks up to 2.)", [], on_gain={"max_nexus": 4}, stack=2)
power("spare_die", "Spare Die", "common", "economy",
      "When you take this, gain a reroll and 10 gold.", [], on_gain={"rerolls": 1, "gold": 10}, stack=2)
power("steady_breath", "Steady Breath", "common", "universal",
      "When your Nexus first falls to half health in a battle, heal it 5.",
      [ab("nexus_half", [heal("own_nexus", 5)])])
power("late_letters", "Late Letters", "common", "draw",
      "Round Start in rounds 3 and 6: Draw 1.",
      [ab("round_start", [draw(1)], [{"type": "any", "conditions": [round_is(3), round_is(6)]}])])
power("warding_bell", "Warding Bell", "common", "universal",
      "Game Start: Create a Ward in hand.", [ab("game_start", [create("base:ward")])])
power("rime_breath", "Rime Breath", "common", "frostbite",
      "Game Start: Create a Chill in hand.", [ab("game_start", [create("base:chill")])],
      synergy={"deck": "frostbite", "at_least": 2, "times": 2})
power("callused_hands", "Callused Hands", "common", "self_damage",
      "When an ally survives damage, grant it +0|+1. Twice per round.",
      [ab("ally_survives_damage", [perm("event_unit", 0, 1)], restriction=per_round(2))],
      synergy={"deck": "ally_survives_damage", "at_least": 2, "times": 2})
power("wet_ink", "Wet Ink", "common", "spells",
      "When you cast a spell, grant your weakest ally +1|+0 this round. Once per round.",
      [ab("spell_cast", [temp("weakest_ally", 1, 0)], restriction=per_round())],
      synergy={"deck": "spell", "at_least": 6, "times": 2})
power("spare_buckles", "Spare Buckles", "common", "equipment",
      "Game Start: Create an Iron Edge in hand.", [ab("game_start", [create("base:iron_edge")])],
      synergy={"deck": "equipment", "at_least": 2, "times": 3})
power("wound_spring", "Wound Spring", "common", "landmarks",
      "When you play a landmark, advance your landmarks 1. Once per round.",
      [ab("card_played", [{"op": "advance_countdown", "target": "all_ally_landmarks", "amount": 1}],
          [{"type": "event_card_type", "card_type": "landmark"}], per_round())],
      requires=[deck("landmark", 2)])
power("little_drums", "Little Drums", "common", "swarm",
      "When you summon an ally that costs 1 or less, grant it +1|+0.",
      [ab("ally_summoned", [perm("event_unit", 1, 0)], [cost_of_event("<=", 1)])],
      synergy={"deck": "summon", "at_least": 3, "times": 2})
power("featherstep", "Featherstep", "common", "elusive",
      "When you summon an ally with Elusive, grant it +1|+1.",
      [ab("ally_summoned", [perm("event_unit", 1, 1)], [has_kw("elusive")])], requires=[deck("elusive", 2)])
power("thrown_gauntlet", "Thrown Gauntlet", "common", "challenger",
      "When you summon an ally with Challenger, grant it +1|+2.",
      [ab("ally_summoned", [perm("event_unit", 1, 2)], [has_kw("challenger")])], requires=[deck("challenger", 2)])
power("herb_satchel", "Herb Satchel", "common", "heal",
      "When you heal, grant your weakest ally +0|+1. Twice per round.",
      [ab("you_heal", [perm("weakest_ally", 0, 1)], restriction=per_round(2))],
      synergy={"deck": "heal", "at_least": 3, "times": 2})
power("seed_packet", "Seed Packet", "common", "bloom",
      "The first two times you summon an ally each battle, give it 1 Bloom.",
      [ab("ally_summoned", [stacks("event_unit", "bloom")], restriction=per_game(2))])
power("roll_call_bell", "Roll Call Bell", "common", "muster",
      "Round Start in round 4: Recruit 1 (summon the first unit in your deck that costs 2 or less).",
      [ab("round_start", [{"op": "recruit", "count": 1, "max_cost": 2}], [round_is(4)])])
power("ironbark_sap", "Ironbark Sap", "common", "tough",
      "When an ally with Tough blocks, grant it +2|+0 this round.",
      [ab("ally_blocks", [temp("event_unit", 2, 0)], [has_kw("tough")])], requires=[deck("tough", 2)])
power("moss_poultice", "Moss Poultice", "common", "heal",
      "Round End: Heal your weakest ally 2.", [ab("round_end", [heal("weakest_ally", 2)])])
power("packrats_pouch", "Packrat's Pouch", "common", "hand",
      "Round End: If you have 2 or fewer cards in hand, draw 1.",
      [ab("round_end", [draw(1)], [count("hand", "<=", 2)])])
power("lone_lantern", "Lone Lantern", "common", "lone",
      "Round Start: If you have exactly one ally, grant it +1|+1.",
      [ab("round_start", [perm("all_allies", 1, 1)], [count("allies", "==", 1)])])
power("morning_dew", "Morning Dew", "common", "first_card",
      "When you play your first card each round, heal your Nexus 1.",
      [ab("card_played", [heal("own_nexus", 1)], [cmp({"counter": "cards_played_round"}, "==", 1)])])
power("augurs_kit", "Augur's Kit", "common", "created",
      "Game Start: Conjure a spell that costs 2 or less (choose 1 of 3 to create in hand).",
      [ab("game_start", [{"op": "conjure", "card_type": "spell", "max_cost": 2}])])
power("parting_gift", "Parting Gift", "common", "last_breath",
      "When an ally with Last Breath dies, draw 1. Once per round.",
      [ab("ally_dies", [draw(1)], [has_kw("last_breath")], per_round())], requires=[deck("last_breath", 2)])
power("trampling_hooves", "Trampling Hooves", "common", "overwhelm",
      "When you summon an ally with 5 or more Power, grant it Overwhelm.",
      [ab("ally_summoned", [kw("event_unit", "overwhelm")], [power_of_event(">=", 5)])])
power("ghost_stories", "Ghost Stories", "common", "fearsome",
      "When you summon an ally with Fearsome, grant it +1|+1.",
      [ab("ally_summoned", [perm("event_unit", 1, 1)], [has_kw("fearsome")])], requires=[deck("fearsome", 2)])
power("tinderbox", "Tinderbox", "common", "ember",
      "Round Start: Give your strongest ally 1 Ember.",
      [ab("round_start", [stacks("strongest_ally", "ember")])])

# =====================================================================================================
# RARE (24): archetype engines and keyword makers.
# =====================================================================================================
power("splitting_wedge", "Splitting Wedge", "rare", "sunder",
      "When you summon an ally with 4 or more Power, give it 1 Sunder.",
      [ab("ally_summoned", [stacks("event_unit", "sunder")], [power_of_event(">=", 4)])])
power("nesting_straw", "Nesting Straw", "rare", "brood",
      "When you summon an ally that costs 3 or more, give it 1 Brood.",
      [ab("ally_summoned", [stacks("event_unit", "brood")], [cost_of_event(">=", 3)])])
power("blight_dust", "Blight Dust", "rare", "wither",
      "Round Start from round 4: Give the strongest enemy 1 Wither.",
      [ab("round_start", [stacks("strongest_enemy", "wither")], [from_round(4)])])
power("light_fingers", "Light Fingers", "rare", "pickpocket",
      "The first time each round an ally strikes the enemy Nexus, Filch 1 (steal the top card of the enemy deck).",
      [ab("ally_strikes_nexus", [{"op": "steal_card", "from": "deck", "amount": 1}], restriction=per_round())])
power("lantern_ward", "Lantern Ward", "rare", "barrier",
      "When you summon your first ally each round, grant it Barrier this round.",
      [ab("ally_summoned", [kw("event_unit", "barrier", "round")], restriction=per_round())])
power("late_bloom", "Late Bloom", "rare", "ramp",
      "Round Start in round 4: Gain 1 mana gem.",
      [ab("round_start", [{"op": "gain_gem", "amount": 1}], [round_is(4)])], excludes=["base:power_mana_well", "base:power_star_well"])
power("quench_barrel", "Quench Barrel", "rare", "equipment",
      "When you equip an ally, Forge it 1. Once per round.",
      [ab("ally_equipped", [{"op": "forge", "target": "event_unit", "amount": 1}], restriction=per_round())],
      requires=[deck("equipment", 2)])
power("leech_jar", "Leech Jar", "rare", "lifesteal",
      "Game Start: Create a Charm in hand. When an ally with Lifesteal strikes the enemy Nexus, draw 1. Once per round.",
      [ab("game_start", [create("base:charm")]),
       ab("ally_strikes_nexus", [draw(1)], [has_kw("lifesteal")], per_round())])
power("blood_price", "Blood Price", "rare", "toll",
      "Round Start: If your Nexus has 10 or less, grant your allies +1|+0 this round.",
      [ab("round_start", [temp("all_allies", 1, 0)], [cmp({"nexus": "own"}, "<=", 10)])])
power("quiet_study", "Quiet Study", "rare", "spells",
      "When you cast a spell, reduce the cost of a random card in your hand by 1. Once per round.",
      [ab("spell_cast", [{"op": "reduce_cost", "cards": "random_hand_card", "amount": 1}], restriction=per_round())],
      requires=[deck("spell", 6)])
power("hoarfrost_road", "Hoarfrost Road", "rare", "frostbite",
      "When you Frostbite an enemy, draw 1. Once per round.",
      [ab("enemy_frostbitten", [draw(1)], restriction=per_round())],
      synergy={"deck": "frostbite", "at_least": 2, "times": 2})
power("oiled_gears", "Oiled Gears", "rare", "landmarks",
      "When an allied countdown ends, draw 1. Once per round.",
      [ab("ally_countdown_completes", [draw(1)], restriction=per_round())], requires=[deck("landmark", 2)])
power("crowded_lanes", "Crowded Lanes", "rare", "swarm",
      "Round Start: If you have 4 or more allies, grant them +1|+0 this round.",
      [ab("round_start", [temp("all_allies", 1, 0)], [count("allies", ">=", 4)])])
power("shallow_graves", "Shallow Graves", "rare", "revive",
      "Round End from round 4: Revive your most recently dead ally. Once per battle.",
      [ab("round_end", [{"op": "revive", "count": 1}], [from_round(4), count("dead_allies", ">=", 1)], per_game())])
power("paper_moths", "Paper Moths", "rare", "deck_burn",
      "When an ally strikes the enemy Nexus, the enemy discards the top 2 cards of their deck. Once per round.",
      [ab("ally_strikes_nexus", [{"op": "mill", "amount": 2, "side": "enemy"}], restriction=per_round())])
power("rag_and_bone", "Rag and Bone", "rare", "discard",
      "When you discard a card, grant your weakest ally +1|+1. Twice per round.",
      [ab("card_discarded", [perm("weakest_ally", 1, 1)], restriction=per_round(2))], requires=[deck("discard", 2)])
power("warm_springs", "Warm Springs", "rare", "heal",
      "Round End: Heal your Nexus 1 and all allies 1.",
      [ab("round_end", [heal("own_nexus", 1), heal("all_allies", 1)])])
power("thornskin_draught", "Thornskin Draught", "rare", "self_damage",
      "Round Start: If your strongest ally has 2 or more Health, deal 1 to it, then grant it +2|+0 this round.",
      [ab("round_start", [dmg("strongest_ally", 1), temp("strongest_ally", 2, 0)],
          [count("allies", ">=", 1), cmp({"stat": "health", "of": "strongest_ally"}, ">=", 2)])])
power("fog_cloak", "Fog Cloak", "rare", "elusive",
      "Round Start in rounds 3 and 5: Grant your weakest ally Elusive.",
      [ab("round_start", [kw("weakest_ally", "elusive")], [{"type": "any", "conditions": [round_is(3), round_is(5)]}])])
power("pattern_book", "Pattern Book", "rare", "created",
      "When you create a card, grant your weakest ally +1|+0. Twice per round.",
      [ab("card_created", [perm("weakest_ally", 1, 0)], restriction=per_round(2))],
      synergy={"deck": "create", "at_least": 3, "times": 2})
power("overstuffed_satchel", "Overstuffed Satchel", "rare", "hand",
      "Round Start: If you have 6 or more cards in hand, grant your allies +1|+1 this round.",
      [ab("round_start", [temp("all_allies", 1, 1)], [count("hand", ">=", 6)])])
power("ancestor_bell", "Ancestor Bell", "rare", "last_breath",
      "When an ally dies, grant your strongest ally +1|+0. Twice per round.",
      [ab("ally_dies", [perm("strongest_ally", 1, 0)], restriction=per_round(2))])
power("royal_summons", "Royal Summons", "rare", "champion",
      "Round Start in rounds 1 to 3: Reduce the cost of the champions in your hand by 1.",
      [ab("round_start", [{"op": "reduce_cost", "cards": "hand_champions", "amount": 1}], [cmp({"round": True}, "<=", 3)])])
power("rivals_mark", "Rival's Mark", "rare", "rivalry",
      "Round Start in round 3: Grant your strongest ally Rivalry and +1|+1.",
      [ab("round_start", [kw("strongest_ally", "rivalry"), perm("strongest_ally", 1, 1)], [round_is(3)])])
power("champions_crest", "Champion's Crest", "rare", "champion",
      "When your champion levels up, draw 2.",
      [ab("champion_levels_up", [draw(2)])])
power("second_chance", "Second Chance", "rare", "economy",
      "When you take this, gain a revive (a lost battle can be retried).", [], on_gain={"revives": 1})

# =====================================================================================================
# EPIC (16): strong engines, some with requirements.
# =====================================================================================================
power("thunderclap", "Thunderclap", "epic", "stun",
      "Round Start from round 4: Stun the strongest enemy.",
      [ab("round_start", [{"op": "stun", "target": "strongest_enemy"}], [from_round(4)])])
power("mirrored_script", "Mirrored Script", "epic", "spells",
      "From round 4, the first spell you cast each round is cast again.",
      [ab("spell_cast", [{"op": "copy_spell"}], [from_round(4)], per_round())], requires=[deck("spell", 6)])
power("warlords_banner", "Warlord's Banner", "epic", "aggro",
      "The first two times each round an ally attacks, grant it +1|+0 and Overwhelm this round.",
      [ab("ally_attacks", [temp("event_unit", 1, 0), kw("event_unit", "overwhelm", "round")], restriction=per_round(2))])
power("bulwark_oath", "Bulwark Oath", "epic", "defence",
      "When an ally blocks, grant it +1|+2 this round.",
      [ab("ally_blocks", [temp("event_unit", 1, 2)])])
power("forge_heart", "Forge Heart", "epic", "equipment",
      "When you equip an ally, grant it +1|+1 and draw 1. Once per round.",
      [ab("ally_equipped", [perm("event_unit", 1, 1), draw(1)], restriction=per_round())],
      requires=[deck("equipment", 3)])
power("hollow_choir", "Hollow Choir", "epic", "revive",
      "Round End from round 3: Revive your most recently dead ally. Twice per battle.",
      [ab("round_end", [{"op": "revive", "count": 1}], [from_round(3), count("dead_allies", ">=", 1)], per_game(2))],
      requires=[{"any_power": [pid("grave_whispers"), pid("shallow_graves"), pid("ancestor_bell"), pid("restless_dead")]}])
power("ravenous_tide", "Ravenous Tide", "epic", "deck_burn",
      "Round Start: If the enemy has 10 or fewer cards in their deck, deal 2 to the enemy Nexus.",
      [ab("round_start", [dmg("enemy_nexus", 2)], [count("enemy_deck", "<=", 10)])],
      synergy={"deck": "mill", "at_least": 2, "times": 3})
power("kindling_wind", "Kindling Wind", "epic", "ember",
      "Round Start: Give all allies 1 Ember.", [ab("round_start", [stacks("all_allies", "ember")])])
power("shatterline", "Shatterline", "epic", "sunder",
      "When an ally with Sunder attacks, give it 1 Sunder.",
      [ab("ally_attacks", [stacks("event_unit", "sunder")], [{"type": "event_unit_has_stacks", "keyword": "sunder", "value": 1}])],
      requires=[{"any_power": [pid("splitting_wedge")]}])
power("gravewind", "Gravewind", "epic", "brood",
      "When an allied Broodling dies, deal 1 to the enemy Nexus. Three times per round.",
      [ab("ally_dies", [dmg("enemy_nexus", 1)], [{"type": "event_card_is", "card": "base:broodling"}], per_round(3))],
      requires=[{"any_power": [pid("nesting_straw"), pid("hive_mother")]}])
power("gilded_glove", "Gilded Glove", "epic", "pickpocket",
      "Round Start in rounds 3 and 5: Filch 1 from the enemy hand (steal a random card).",
      [ab("round_start", [{"op": "steal_card", "from": "hand", "amount": 1}], [{"type": "any", "conditions": [round_is(3), round_is(5)]}])])
power("chorus_of_blades", "Chorus of Blades", "epic", "volley",
      "When an ally attacks, Volley 1 (summon an attacking Spectral Blade). Once per round.",
      [ab("ally_attacks", [{"op": "volley", "count": 1}], restriction=per_round())])
power("muster_horn", "Muster Horn", "epic", "muster",
      "Round Start in rounds 3 and 6: Recruit 1 (summon the first unit in your deck that costs 3 or less).",
      [ab("round_start", [{"op": "recruit", "count": 1, "max_cost": 3}], [{"type": "any", "conditions": [round_is(3), round_is(6)]}])])
power("rallying_cry", "Rallying Cry", "epic", "oathbound",
      "When your champion attacks, grant all allies +1|+0 this round.",
      [ab("ally_attacks", [temp("all_allies", 1, 0)], [{"type": "event_unit_is_champion"}])])
power("family_heirloom", "Family Heirloom", "epic", "legacy",
      "When you summon a champion, grant it Legacy (its card remembers what it gains for the rest of the adventure).",
      [ab("ally_summoned", [kw("event_unit", "legacy")], [{"type": "event_unit_is_champion"}])])
power("fortunes_favour", "Fortune's Favour", "epic", "economy",
      "After each battle you win, gain 12 gold and heal your Nexus 3.", [], after_win={"gold": 12, "heal": 3})

# =====================================================================================================
# LEGENDARY (12): build-arounds. The two Pacts exclude each other.
# =====================================================================================================
power("endless_winter", "Endless Winter", "legendary", "frostbite",
      "When you Frostbite an enemy, give it 1 Wither and deal 1 to the enemy Nexus. Twice per round.",
      [ab("enemy_frostbitten", [stacks("event_unit", "wither"), dmg("enemy_nexus", 1)], restriction=per_round(2))],
      requires=[deck("frostbite", 2)])
power("pact_of_fury", "Pact of Fury", "legendary", "aggro",
      "When you summon an ally, grant it +2|+0. Round Start: Deal 1 to your Nexus. (You can hold only one Pact.)",
      [ab("ally_summoned", [perm("event_unit", 2, 0)]), ab("round_start", [dmg("own_nexus", 1)])],
      excludes=[pid("pact_of_stone"), pid("pact_of_plenty")])
power("pact_of_stone", "Pact of Stone", "legendary", "defence",
      "When you summon an ally, grant it +0|+2. Round End: The enemy draws 1. (You can hold only one Pact.)",
      [ab("ally_summoned", [perm("event_unit", 0, 2)]), ab("round_end", [{"op": "draw", "amount": 1, "side": "enemy"}])],
      excludes=[pid("pact_of_fury"), pid("pact_of_plenty")])
power("pact_of_plenty", "Pact of Plenty", "legendary", "draw",
      "Round Start: Reduce the cost of the costliest card in your hand by 2. Round End: Heal the enemy Nexus 2. (You can hold only one Pact.)",
      [ab("round_start", [{"op": "reduce_cost", "cards": "costliest_hand_card", "amount": 2}]), ab("round_end", [heal("enemy_nexus", 2)])],
      excludes=[pid("pact_of_fury"), pid("pact_of_stone")])
power("grand_library", "Grand Library", "legendary", "spells",
      "When you cast a spell, grant all allies +1|+0 this round and draw 1. Once per round.",
      [ab("spell_cast", [temp("all_allies", 1, 0), draw(1)], restriction=per_round())], requires=[deck("spell", 8)])
power("hive_mother", "Hive Mother", "legendary", "brood",
      "When you summon an ally that isn't a Broodling, give it 1 Brood.",
      [ab("ally_summoned", [stacks("event_unit", "brood")], [{"type": "not", "condition": {"type": "event_card_is", "card": "base:broodling"}}])])
power("gravekeepers_lantern", "Gravekeeper's Lantern", "legendary", "revive",
      "Round End: Revive your most recently dead ally.",
      [ab("round_end", [{"op": "revive", "count": 1}], [count("dead_allies", ">=", 1)], per_round())],
      requires=[{"any_power": [pid("grave_whispers"), pid("shallow_graves"), pid("ancestor_bell"), pid("hollow_choir"), pid("restless_dead")]}])
power("clockmakers_heart", "Clockmaker's Heart", "legendary", "landmarks",
      "Round Start: Advance your landmarks 1. When an allied countdown ends, grant your allies +1|+1.",
      [ab("round_start", [{"op": "advance_countdown", "target": "all_ally_landmarks", "amount": 1}]),
       ab("ally_countdown_completes", [perm("all_allies", 1, 1)])], requires=[deck("landmark", 3)])
power("giants_footfall", "Giant's Footfall", "legendary", "big",
      "When you summon an ally that costs 5 or more, grant it +3|+3 and Overwhelm, and draw 1.",
      [ab("ally_summoned", [perm("event_unit", 3, 3), kw("event_unit", "overwhelm"), draw(1)], [cost_of_event(">=", 5)])],
      synergy={"deck": "titanic", "at_least": 1, "times": 2})
power("champions_ascent", "Champion's Ascent", "legendary", "champion",
      "Round Start: Grant your champions on the board +1|+1.",
      [ab("round_start", [perm("ally_champions", 1, 1)])])
power("thieves_guildmark", "Thieves' Guildmark", "legendary", "pickpocket",
      "Round Start from round 3: Filch 1 from the top of the enemy deck. When you steal a card or unit, grant your allies +1|+0 this round. Once per round.",
      [ab("round_start", [{"op": "steal_card", "from": "deck", "amount": 1}], [from_round(3)]),
       ab("you_steal", [temp("all_allies", 1, 0)], restriction=per_round())])
power("blade_tempest", "Blade Tempest", "legendary", "volley",
      "When an ally attacks, Volley 2 with +1|+0 blades. Once per round.",
      [ab("ally_attacks", [{"op": "volley", "count": 2, "power": 1}], restriction=per_round())],
      requires=[{"any_power": [pid("chorus_of_blades"), pid("warlords_banner"), pid("twin_fangs")]}])

# =====================================================================================================
# KEYWORDS BATCH 2 (15): Thorns, Grudge, Momentum, Scavenger, Spellbound, Omen, Afterimage, Martyr,
# Ascendant, Inspire, Herald, Brimming, Undertow, Mantle, Echo of Legend, Warcry.
# =====================================================================================================
power("thornwall_seeds", "Thornwall Seeds", "common", "thorns",
      "Round Start: Give your weakest ally 1 Thorns.",
      [ab("round_start", [stacks("weakest_ally", "thorns")])])
power("bramble_mail", "Bramble Mail", "rare", "thorns",
      "When an ally blocks, give it 1 Thorns.",
      [ab("ally_blocks", [stacks("event_unit", "thorns")])])
power("long_memory", "Long Memory", "rare", "grudge",
      "When you summon an ally that costs 3 or more, grant it Grudge.",
      [ab("ally_summoned", [kw("event_unit", "grudge")], [cost_of_event(">=", 3)])])
power("running_start", "Running Start", "rare", "momentum",
      "The first time an ally attacks each round, grant it Momentum.",
      [ab("ally_attacks", [kw("event_unit", "momentum")], restriction=per_round())])
power("carrion_feast", "Carrion Feast", "common", "scavenger",
      "Round Start in rounds 2 and 4: Grant your weakest ally Scavenger.",
      [ab("round_start", [kw("weakest_ally", "scavenger")], [{"type": "any", "conditions": [round_is(2), round_is(4)]}])])
power("ink_bound", "Ink-Bound", "rare", "spellbound",
      "When you cast your first spell each round, grant your strongest ally Spellbound.",
      [ab("spell_cast", [kw("strongest_ally", "spellbound")], restriction=per_round())], requires=[deck("spell", 5)])
power("portent_bones", "Portent Bones", "common", "omen",
      "When you summon an ally with Omen, draw 1. Once per round.",
      [ab("ally_summoned", [draw(1)], [has_kw("omen")], per_round())], requires=[deck("omen", 2)])
power("mirror_veil", "Mirror Veil", "epic", "afterimage",
      "When you summon a champion, grant it Afterimage.",
      [ab("ally_summoned", [kw("event_unit", "afterimage")], [{"type": "event_unit_is_champion"}])])
power("martyrs_candle", "Martyr's Candle", "rare", "martyr",
      "Round Start in round 3: Grant your weakest ally Martyr.",
      [ab("round_start", [kw("weakest_ally", "martyr")], [round_is(3)])])
power("rising_chorus", "Rising Chorus", "epic", "ascendant",
      "When your champion levels up, grant all allies Ascendant.",
      [ab("champion_levels_up", [kw("all_allies", "ascendant")])])
power("court_musicians", "Court Musicians", "common", "inspire",
      "When you summon an ally with Inspire or Herald, grant it +1|+1.",
      [ab("ally_summoned", [perm("event_unit", 1, 1)], [{"type": "any", "conditions": [has_kw("inspire"), has_kw("herald")]}])],
      requires=[deck("inspire", 1)], synergy={"deck": "herald", "at_least": 1, "times": 2})
power("misers_lockbox", "Miser's Lockbox", "rare", "brimming",
      "When you summon your first ally each round, grant it Brimming.",
      [ab("ally_summoned", [kw("event_unit", "brimming")], restriction=per_round())])
power("riptide_charm", "Riptide Charm", "rare", "undertow",
      "When you summon an ally with 4 or more Health, grant it Undertow.",
      [ab("ally_summoned", [kw("event_unit", "undertow")], [cmp({"stat": "health", "of": "event_unit"}, ">=", 4)])])
power("heirs_oath", "Heir's Oath", "epic", "mantle",
      "When you summon an ally that costs 4 or more, grant it Mantle and Echo of Legend.",
      [ab("ally_summoned", [kw("event_unit", "mantle"), kw("event_unit", "echo_of_legend")], [cost_of_event(">=", 4)])])
power("battle_hymn", "Battle Hymn", "common", "warcry",
      "Round Start in round 2: Grant your strongest ally Warcry.",
      [ab("round_start", [kw("strongest_ally", "warcry")], [round_is(2)])])

# =====================================================================================================
# CHAMPION POWERS: one for every base champion, offered only to that champion (or when it is a support).
# Rare, weight 3 (likely to show up when it can). Most speed up the champion's level-up and add a twist.
# =====================================================================================================
def champ(key, champion, name, text, abilities, rarity="rare"):
    p = {"id": "base:power_" + key, "name": name, "rarity": rarity, "archetype": "champion", "universal": True,
         "champion": "base:champ_" + champion, "weight": 3, "text": text, "abilities": abilities}
    CHAMPION_POWERS.append(p)

def on_board(card):
    return {"type": "champion_on_board", "card": "base:" + card}

def is_card(card):
    return {"type": "event_card_is", "card": "base:" + card}

def corrupt(target):
    return kw(target, "corrupted")

champ("scarlet_tithe", "veyra", "Scarlet Tithe",
      "Round Start: Deal 1 to your weakest ally, then grant it +1|+1.",
      [ab("round_start", [dmg("weakest_ally", 1), perm("weakest_ally", 1, 1)], [count("allies", ">=", 1)])])
champ("anvil_blessing", "orla", "Anvil Blessing",
      "Game Start: Create an Iron Edge in hand. When you equip an ally, grant it +0|+1.",
      [ab("game_start", [create("base:iron_edge")]), ab("ally_equipped", [perm("event_unit", 0, 1)])])
champ("pit_bounty", "kael", "Pit Bounty",
      "When you summon Kael, grant him +1|+1 and Quick Attack.",
      [ab("ally_summoned", [perm("event_unit", 1, 1), kw("event_unit", "quick_attack")], [is_card("kael")])])
champ("rime_clock", "ysolde", "Rime Clock",
      "Game Start: Create a Frost Obelisk in hand. When an allied countdown ends, heal your Nexus 2.",
      [ab("game_start", [create("base:frost_obelisk")]), ab("ally_countdown_completes", [heal("own_nexus", 2)])])
champ("spring_wound_hands", "tamsin", "Spring-Wound Hands",
      "Game Start and Round Start in round 3: Create a Spark in hand.",
      [ab("game_start", [create("base:spark")]), ab("round_start", [create("base:spark")], [round_is(3)])])
champ("grave_tenders_lamp", "corvin", "Grave Tender's Lamp",
      "Game Start: Add 1 to allies died (for Corvin's level-up). When an ally dies, heal your Nexus 1. Once per round.",
      [ab("game_start", [counter("allies_died")]), ab("ally_dies", [heal("own_nexus", 1)], restriction=per_round())])
champ("tide_runner", "nerra", "Tide Runner",
      "Game Start: Create a Reef Runner in hand. When an ally with Elusive strikes the enemy Nexus, heal your Nexus 1.",
      [ab("game_start", [create("base:reef_runner")]), ab("ally_strikes_nexus", [heal("own_nexus", 1)], [has_kw("elusive")])])
champ("summit_breath", "kaito", "Summit Breath",
      "Game Start: Add 1 Ascension. Round Start: If Kaito is on the board, heal your Nexus 1.",
      [ab("game_start", [counter("ascension")]), ab("round_start", [heal("own_nexus", 1)], [on_board("kaito")])])
champ("duelists_pride", "varek", "Duelist's Pride",
      "Game Start: Add 1 Pride. When an ally kills a unit, add 1 Pride. Once per round.",
      [ab("game_start", [counter("pride")]), ab("ally_kills", [counter("pride")], restriction=per_round())])
champ("bottomless_gullet", "gorm", "Bottomless Gullet",
      "Game Start: Summon a Morsel. When Gorm levels up, heal your Nexus 4.",
      [ab("game_start", [summon("base:morsel")]), ab("champion_levels_up", [heal("own_nexus", 4)], [on_board("gorm_2")])])
champ("legion_muster", "sorvane", "Legion Muster",
      "Round Start in round 2: Summon 2 Legion Soldiers.",
      [ab("round_start", [summon("base:legion_soldier", 2)], [round_is(2)])])
champ("spare_parts", "specimen_v", "Spare Parts",
      "Round Start in rounds 2 and 4: Summon a Lab Drone.",
      [ab("round_start", [summon("base:lab_drone")], [{"type": "any", "conditions": [round_is(2), round_is(4)]}])])
champ("boiling_blood", "grask", "Boiling Blood",
      "Game Start: Add 1 Rage. When an ally survives damage, grant it +1|+0 this round. Once per round.",
      [ab("game_start", [counter("rage")]), ab("ally_survives_damage", [temp("event_unit", 1, 0)], restriction=per_round())])
champ("rift_seep", "velzhar", "Rift Seep",
      "Round Start from round 2: Corrupt a random enemy.",
      [ab("round_start", [corrupt("random_enemy")], [from_round(2)])])
champ("bellows_song", "hessa", "Bellows Song",
      "When you summon an ally, Forge it 1. Once per round.",
      [ab("ally_summoned", [{"op": "forge", "target": "event_unit", "amount": 1}], restriction=per_round())])
champ("star_readers_ink", "mirela", "Star-Reader's Ink",
      "When you Foresee, grant your weakest ally +1|+0. Once per round.",
      [ab("foreseen", [perm("weakest_ally", 1, 0)], restriction=per_round())])
champ("second_voice", "lio", "Second Voice",
      "Game Start: Create 2 Sparks in hand.", [ab("game_start", [create("base:spark", 2)])])
champ("last_watch_oath", "rhoswen", "Last Watch Oath",
      "When an ally blocks, grant it +0|+2 this round.", [ab("ally_blocks", [temp("event_unit", 0, 2)])])
champ("harbour_drums", "tova", "Harbour Drums",
      "Game Start: Add 1 Command. When an ally with Support attacks, grant it +1|+1 this round.",
      [ab("game_start", [counter("command")]), ab("ally_attacks", [temp("event_unit", 1, 1)], [has_kw("support")])])
champ("scrap_heap", "skarn", "Scrap Heap",
      "Game Start: Add 1 to cards discarded (for Skarn's level-up). When you discard a card, grant your weakest ally +1|+0. Once per round.",
      [ab("game_start", [counter("cards_discarded")]), ab("card_discarded", [perm("weakest_ally", 1, 0)], restriction=per_round())])
champ("mask_rack", "oren", "Mask Rack",
      "Game Start: Add 1 Mask worn. When you summon Oren, draw 1.",
      [ab("game_start", [counter("masks_worn")]), ab("ally_summoned", [draw(1)], [is_card("oren")])])
champ("hearth_promise", "brisa", "Hearth Promise",
      "Game Start: Create a Ward in hand and add 1 Bond.",
      [ab("game_start", [create("base:ward"), counter("bond")])])
champ("unwritten_margins", "idris", "Unwritten Margins",
      "Game Start: The enemy discards the top 3 cards of their deck.",
      [ab("game_start", [{"op": "mill", "amount": 3, "side": "enemy"}])])
champ("ember_vigil", "sefa", "Ember Vigil",
      "Game Start: Add 1 Rekindled. Round End: If Sefa is on the board, heal your Nexus 1.",
      [ab("game_start", [counter("rekindled")]), ab("round_end", [heal("own_nexus", 1)], [on_board("sefa")])])
champ("surveyors_chalk", "hollis", "Surveyor's Chalk",
      "Game Start: Create a Waymarker Stone in hand. When you play a landmark, heal your Nexus 2. Once per round.",
      [ab("game_start", [create("base:waymarker_stone")]),
       ab("card_played", [heal("own_nexus", 2)], [{"type": "event_card_type", "card_type": "landmark"}], per_round())])
champ("charwick_kindling", "vesna", "Charwick Kindling",
      "Game Start: Create a Rummage in hand. When you discard a card, deal 1 to the enemy Nexus. Once per round.",
      [ab("game_start", [create("base:rummage")]), ab("card_discarded", [dmg("enemy_nexus", 1)], restriction=per_round())])
champ("prism_shard", "caius", "Prism Shard",
      "Game Start: Add 1 Refraction and create a Spark in hand.",
      [ab("game_start", [counter("refractions"), create("base:spark")])])
champ("thistle_horn", "tibbet", "Thistle Horn",
      "Round Start in round 2: Summon a Thistling and add 1 Thistling called.",
      [ab("round_start", [summon("base:thistling"), counter("thistlings_called")], [round_is(2)])])
champ("cairn_silence", "garrow", "Cairn Silence",
      "Round Start: If Garrow is your only ally, grant him Barrier this round.",
      [ab("round_start", [kw("all_allies", "barrier", "round")], [count("allies", "==", 1), on_board("garrow")])])
champ("larks_promise", "ilse", "Lark's Promise",
      "Game Start: Add 1 Dawn. When you play your first card each round, grant your weakest ally +0|+1.",
      [ab("game_start", [counter("dawns")]),
       ab("card_played", [perm("weakest_ally", 0, 1)], [cmp({"counter": "cards_played_round"}, "==", 1)])])
champ("steppe_wells", "kettu", "Steppe Wells",
      "Round Start in round 3: Gain 1 mana gem.",
      [ab("round_start", [{"op": "gain_gem", "amount": 1}], [round_is(3)])])
champ("toll_ledger", "aldous", "Toll Ledger",
      "Game Start: Add 2 Toll. When your Nexus first falls to half health, draw 2.",
      [ab("game_start", [counter("toll", 2)]), ab("nexus_half", [draw(2)])])
champ("nightmare_bell", "mordaunt", "Nightmare Bell",
      "Game Start: Add 1 Dread. When you summon an ally with Fearsome, grant it +1|+0.",
      [ab("game_start", [counter("dread")]), ab("ally_summoned", [perm("event_unit", 1, 0)], [has_kw("fearsome")])])
champ("magpies_nest", "corra", "Magpie's Nest",
      "Game Start: Add 1 Hoard. Round Start in round 2: Draw 1.",
      [ab("game_start", [counter("hoard")]), ab("round_start", [draw(1)], [round_is(2)])])
champ("spare_spool", "liesl", "Spare Spool",
      "Game Start: Conjure a spell that costs 2 or less (choose 1 of 3 to create in hand).",
      [ab("game_start", [{"op": "conjure", "card_type": "spell", "max_cost": 2}])])
champ("wellspring", "maren", "Wellspring",
      "Game Start: Add 1 Mended. Round Start: Heal your Nexus 1.",
      [ab("game_start", [counter("mended")]), ab("round_start", [heal("own_nexus", 1)])])
champ("tide_ledger", "anselm", "Tide Ledger",
      "Game Start: Add 1 Return. When you summon an ally while Anselm is on the board, heal your Nexus 1. Once per round.",
      [ab("game_start", [counter("returns")]), ab("ally_summoned", [heal("own_nexus", 1)], [on_board("anselm")], per_round())])
champ("bell_below", "oswin", "Bell Below",
      "Game Start: Add 3 to cards Tossed (for Oswin's level-up). When you summon an ally with Deep, grant it +1|+1.",
      [ab("game_start", [counter("cards_tossed", 3)]), ab("ally_summoned", [perm("event_unit", 1, 1)], [has_kw("deep")])])


def write(name, entries):
    path = OUT + name
    with open(path, "w", encoding="utf-8") as f:
        json.dump({"schema_version": 1, "powers": entries}, f, indent=2, ensure_ascii=False)
        f.write("\n")
    print("%d powers -> %s" % (len(entries), path))


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    write("adventure_powers2.json", POWERS)
    write("champion_powers2.json", CHAMPION_POWERS)
    from collections import Counter
    print(Counter(p["rarity"] for p in POWERS))


# ---------------- icon looks (tools/art/power_looks.json, read by make_art_list.py) ----------------
LOOKS = {
    "whetted_ranks": "a row of short swords on a rack, their edges freshly sharpened and gleaming",
    "quilted_coats": "a stack of thick quilted gambesons tied with twine, warm lamplight on the stitching",
    "coin_purse": "a fat leather coin purse spilling bright gold coins onto a wooden table",
    "trail_rations": "a traveller's bundle of bread, dried meat and a water skin tied in cloth",
    "spare_die": "a single carved bone die mid-tumble, gold coins scattered beneath it",
    "steady_breath": "a swirl of pale wind lifting a fallen banner back into the air",
    "late_letters": "a bundle of sealed letters tied with string, one wax seal glowing",
    "warding_bell": "a small silver bell ringing out a shimmering dome of protective light",
    "rime_breath": "a cloud of frosty breath forming ice crystals in the cold air",
    "callused_hands": "two rough scarred hands gripping a rope, knuckles bandaged",
    "wet_ink": "a quill dripping glowing ink onto a page where runes are forming",
    "spare_buckles": "a pile of iron buckles and leather straps beside a short blade",
    "wound_spring": "a coiled brass spring inside an open clockwork casing, tension glowing",
    "little_drums": "a pair of tiny war drums with drumsticks, little marching footprints around them",
    "grave_candles": "three tall candles burning on a mossy gravestone, wax dripping",
    "leaky_inkpot": "a cracked inkpot leaking black ink that eats away the pages beneath it",
    "loose_pockets": "an open coat pocket with cards and coins falling out of it",
    "featherstep": "a single white feather floating above a soft footprint in snow",
    "thrown_gauntlet": "a steel gauntlet lying on flagstones, thrown down as a challenge",
    "herb_satchel": "an open satchel of green healing herbs and small glass vials",
    "seed_packet": "a paper seed packet with sprouts bursting out and blooming",
    "roll_call_bell": "a brass bell on a post in a training yard, soldiers' boots lined up",
    "ironbark_sap": "amber sap oozing from dark iron-hard tree bark",
    "moss_poultice": "a green moss poultice wrapped in linen, a soft healing glow",
    "packrats_pouch": "a small rat peeking out of a stuffed pouch of trinkets and scraps",
    "lone_lantern": "a single lantern glowing on a dark empty mountain path",
    "morning_dew": "dewdrops on a leaf catching the first golden ray of dawn",
    "augurs_kit": "a fortune teller's kit with bones, cards and a small crystal on velvet",
    "parting_gift": "a small wrapped gift left on a stone step, a faint ghostly hand letting go",
    "trampling_hooves": "heavy hooves pounding into the ground, dirt and stones flying",
    "ghost_stories": "a candle in the dark with frightening shadow shapes rising from its smoke",
    "tinderbox": "an open tinderbox striking a spark onto dry kindling",
    "splitting_wedge": "a steel wedge driven into a cracked boulder, the crack glowing",
    "nesting_straw": "a nest of straw full of small dark eggs, one hatching",
    "blight_dust": "a hand blowing grey-green blight dust that withers a flower",
    "light_fingers": "nimble gloved fingers lifting a card from a deck",
    "lantern_ward": "a lantern casting a shimmering protective bubble of light",
    "late_bloom": "a blue crystal flower opening late in the evening, mana sparkles",
    "quench_barrel": "a glowing red-hot blade plunged into a barrel of water, steam bursting",
    "leech_jar": "a glass jar of crimson leeches glowing faintly red",
    "blood_price": "a single gold coin resting in a pool of blood on a stone altar",
    "quiet_study": "an open book on a desk by candlelight, the pages turning by themselves",
    "hoarfrost_road": "a frozen road lined with frost-covered stones stretching into blue mist",
    "oiled_gears": "interlocking brass gears gleaming with oil, turning smoothly",
    "crowded_lanes": "a narrow lane packed with many small hooded figures marching",
    "shallow_graves": "a grave mound with the soil cracking as a hand pushes up",
    "paper_moths": "a swarm of moths made of torn paper flying out of a book",
    "rag_and_bone": "a cart piled with rags, bones and junk, a lantern hanging from it",
    "warm_springs": "a steaming hot spring in a rocky cave, soft golden light",
    "thornskin_draught": "a vial of red liquid with thorny vines growing out of the bottle",
    "fog_cloak": "a grey hooded cloak dissolving into rolling fog",
    "pattern_book": "an open weaver's pattern book with glowing thread patterns lifting off the page",
    "overstuffed_satchel": "a satchel stuffed so full of cards and scrolls the buckles are bursting",
    "ancestor_bell": "an old bronze bell with ghostly faces in its glowing patina",
    "royal_summons": "a royal scroll with a crown seal unrolling in golden light",
    "rivals_mark": "two crossed swords over a glowing red target mark",
    "champions_crest": "an ornate heraldic crest with a rising star at its centre",
    "second_chance": "a cracked hourglass mending itself, sand flowing back up",
    "thunderclap": "a burst of lightning and thunder over a stunned silhouette",
    "mirrored_script": "a glowing rune reflected perfectly in a dark mirror",
    "warlords_banner": "a tattered red war banner on a spear planted in a battlefield",
    "bulwark_oath": "a tower shield planted in the ground, glowing oath runes across it",
    "forge_heart": "a glowing heart of molten metal inside an anvil",
    "hollow_choir": "a ring of ghostly singers in a ruined chapel, pale light rising",
    "ravenous_tide": "a dark wave devouring a shoreline of scattered pages",
    "kindling_wind": "a gust of wind carrying burning embers across a dark field",
    "shatterline": "a jagged glowing fracture line splitting a stone wall",
    "gravewind": "a cold wind blowing small dark insect wings across a graveyard",
    "gilded_glove": "a golden glove reaching into an open hand of cards",
    "chorus_of_blades": "a circle of spectral floating swords singing with light",
    "muster_horn": "a curved horn sounding, soldiers' silhouettes answering in the distance",
    "rallying_cry": "a champion's raised sword with allies' spears lifting behind",
    "family_heirloom": "an old jewelled locket on a worn chain, glowing with memories",
    "fortunes_favour": "a golden scale tipping with coins and a healing herb",
    "endless_winter": "a crown of ice above a frozen battlefield under a blizzard",
    "pact_of_fury": "a burning contract sealed with a clawed red handprint",
    "pact_of_stone": "a stone tablet contract carved with runes and sealed with a granite seal",
    "pact_of_plenty": "an overflowing cornucopia of cards and scrolls sealed with a ribbon contract",
    "grand_library": "a towering library hall with glowing books flying between shelves",
    "hive_mother": "a huge dark insect queen in a glowing hive chamber full of eggs",
    "gravekeepers_lantern": "a gravekeeper's iron lantern whose green flame lights rising spirits",
    "clockmakers_heart": "a golden clockwork heart ticking, gears visible through glass",
    "giants_footfall": "a colossal stone foot stepping down and cracking the earth",
    "champions_ascent": "a hero silhouette rising up a stairway of light toward a star",
    "thieves_guildmark": "a dagger and a golden key crossed over a stolen crown, dark velvet",
    "blade_tempest": "a whirlwind of glowing spectral swords over a battlefield",
    "thornwall_seeds": "a handful of seeds sprouting into a small wall of sharp thorns",
    "bramble_mail": "a shirt of chain mail woven through with thorny brambles",
    "long_memory": "an old knotted cord with a knot for every wrong remembered, glowing red",
    "running_start": "dust kicked up by a sprinting warrior's boots, streaks of speed",
    "carrion_feast": "black crows circling over an empty battlefield at dusk",
    "ink_bound": "a forearm wrapped in glowing ink runes like bindings",
    "portent_bones": "carved bones scattered on a cloth, glowing omen symbols rising from them",
    "mirror_veil": "a sheer veil hanging before a mirror, a ghostly double behind it",
    "martyrs_candle": "a single white candle burning down to the last of its wax, golden light",
    "rising_chorus": "a choir of glowing figures rising upward in a column of light",
    "court_musicians": "a lute, a hand drum and a flute resting on a velvet royal cushion",
    "misers_lockbox": "a heavy iron lockbox overflowing with cards and coins, a big padlock",
    "riptide_charm": "a seashell charm on a cord with a swirling whirlpool inside",
    "heirs_oath": "a signet ring pressed into wax beside a heavy sword hilt",
    "battle_hymn": "an open hymn book on a battlefield, glowing notes rising like banners",
    # champion powers
    "scarlet_tithe": "a crimson chalice with a thin cut ribbon of blood rising from it",
    "anvil_blessing": "a blacksmith's anvil glowing with a blessing rune, a short blade on top",
    "pit_bounty": "a bounty poster nailed to a fighting pit wall beside a hunting spear",
    "rime_clock": "a clock made of ice, its hands frozen near midnight",
    "spring_wound_hands": "clockwork gloves with springs and sparks at the fingertips",
    "grave_tenders_lamp": "a small oil lamp hanging on a grave marker in the mist",
    "tide_runner": "a pair of sandals leaving glowing footprints across shallow sea water",
    "summit_breath": "mountain wind swirling around a high stone peak at dawn",
    "duelists_pride": "a duelling rapier and a laurel crown on a velvet cushion",
    "bottomless_gullet": "a huge gaping stone bowl overflowing with food",
    "legion_muster": "rows of identical iron helmets lined up on racks",
    "spare_parts": "a workbench of glass vials, brass limbs and spare mechanical parts",
    "boiling_blood": "a cauldron of boiling red liquid with steam shaped like a roaring face",
    "rift_seep": "violet rift energy seeping from a crack in the ground",
    "bellows_song": "forge bellows breathing a stream of sparks that form musical notes",
    "star_readers_ink": "a pot of ink full of tiny stars, a quill drawing a constellation",
    "second_voice": "two glowing sparks circling each other like twin echoes",
    "last_watch_oath": "a watchtower at night with a single guard's spear silhouetted",
    "harbour_drums": "drums on a wooden harbour pier, ropes and sails behind",
    "scrap_heap": "a heap of scrap metal and junk with something glinting at the top",
    "mask_rack": "a wooden rack holding carved animal masks of a stag, serpent and bear",
    "hearth_promise": "two hands clasped above a warm hearth fire",
    "unwritten_margins": "the blank margins of an old book with writing fading away",
    "ember_vigil": "a vigil candle with an ember-orange flame guarded by a lantern",
    "surveyors_chalk": "a stick of chalk and a surveyor's map with a standing stone marked",
    "charwick_kindling": "charred kindling sticks with a curling ember of burning paper",
    "prism_shard": "a crystal prism splitting light into a rainbow fan",
    "thistle_horn": "a small horn made of a thistle stem with purple thistle flowers",
    "cairn_silence": "a lone stone cairn on a windswept pass under a starry sky",
    "larks_promise": "a lark taking flight over a field at sunrise",
    "steppe_wells": "a deep stone well on the open steppe glowing with blue mana",
    "toll_ledger": "a toll collector's ledger with a coin dropped on the open page",
    "nightmare_bell": "a black iron bell with fog pouring out of it",
    "magpies_nest": "a magpie's nest full of shiny trinkets and rings",
    "spare_spool": "a spool of glowing thread unwinding into small woven shapes",
    "wellspring": "a natural spring bubbling out of mossy rocks, healing light",
    "tide_ledger": "a ship captain's ledger with a compass and a returning tide mark",
    "bell_below": "a sunken bell on the sea floor with bubbles rising from it",
}


def write_looks():
    path = "tools/art/power_looks.json"
    ids = {p["id"] for p in POWERS + CHAMPION_POWERS}
    looks = {"base:power_" + k: v for k, v in LOOKS.items() if "base:power_" + k in ids}
    missing = sorted(ids - set(looks))
    with open(path, "w", encoding="utf-8") as f:
        json.dump(looks, f, indent=1, ensure_ascii=False)
        f.write("\n")
    print("%d looks -> %s; missing: %s" % (len(looks), path, missing))


if __name__ == "__main__":
    write_looks()
