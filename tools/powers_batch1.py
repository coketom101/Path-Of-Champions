"""Adventure powers batch 1: 48 new powers for adventure rewards, shops and modes, in four rarities and many
playstyles (aggro, defence, spells, equipment, frostbite, self-damage, countdowns, swarm, revive, deck-burn,
discard, card draw, champions, mana and keywords). Each power carries an "archetype" tag like the relics.
Designed fresh: original names, numbers and text, not ports of any other game's powers.

Writes content/base/powers/adventure_powers_batch1.json and adds every power to each adventure's power pool.
Run from the project root. Already-present ids are skipped. Kept as a reference; the JSON wins after tuning."""
import json
import os

B = "content/base/"
OUT = B + "powers/adventure_powers_batch1.json"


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


def dmg(target, n):
    return {"op": "damage", "target": target, "amount": n}


def heal(n, target="own_nexus"):
    return {"op": "heal", "target": target, "amount": n}


def draw(n=1):
    return {"op": "draw", "amount": n}


def round_at_least(n):
    return {"type": "round_at_least", "value": n}


POWERS = []


def power(key, name, rarity, archetype, text, abilities):
    POWERS.append({"id": "base:power_" + key, "name": name, "rarity": rarity, "archetype": archetype,
                   "text": text, "abilities": abilities})


# ---------------- common (16) ----------------
power("hearthfire", "Hearthfire", "common", "universal", "Game Start: Heal your Nexus 3.",
      [ab("game_start", [heal(3)])])
power("sharpened_spears", "Sharpened Spears", "common", "aggro", "Game Start: Grant the units in your hand +1|+0.",
      [ab("game_start", [{"op": "buff_hand", "cards": "hand_units", "power": 1, "health": 0}])])
power("padded_gambeson", "Padded Gambeson", "common", "defence", "Game Start: Grant the units in your hand +0|+1.",
      [ab("game_start", [{"op": "buff_hand", "cards": "hand_units", "power": 0, "health": 1}])])
power("loose_sparks", "Loose Sparks", "common", "spells", "Game Start: Create 2 Sparks in hand.",
      [ab("game_start", [{"op": "create", "card": "base:spark", "count": 2}])])
power("first_blood", "First Blood", "common", "aggro", "The first time an ally strikes the enemy Nexus each round, deal 1 more to it.",
      [ab("ally_strikes_nexus", [dmg("enemy_nexus", 1)], restriction=per_round())])
power("watchful_eye", "Watchful Eye", "common", "defence", "When an ally blocks, grant it +0|+2 this round. Once per round.",
      [ab("ally_blocks", [temp("event_unit", 0, 2)], restriction=per_round())])
power("spare_whetstone", "Spare Whetstone", "common", "equipment", "When you equip an ally, grant it +1|+0.",
      [ab("ally_equipped", [perm("event_unit", 1, 0)])])
power("cold_snap", "Cold Snap", "common", "frostbite", "Round Start from round 4: Frostbite the strongest enemy.",
      [ab("round_start", [{"op": "frostbite", "target": "strongest_enemy"}], conditions=[round_at_least(4)])])
power("scarred_resolve", "Scarred Resolve", "common", "self_damage", "When an ally survives damage, grant it +1|+0. Once per round.",
      [ab("ally_survives_damage", [perm("event_unit", 1, 0)], restriction=per_round())])
power("winding_key", "Winding Key", "common", "countdown", "Game Start: Create a Ticking Shard in hand.",
      [ab("game_start", [{"op": "create", "card": "base:ticking_shard"}])])
power("call_to_arms", "Call to Arms", "common", "swarm", "Round Start from round 3: Summon an Ashen Recruit.",
      [ab("round_start", [{"op": "summon", "card": "base:recruit"}], conditions=[round_at_least(3)])])
power("grave_whispers", "Grave Whispers", "common", "revive", "When an ally dies, heal your Nexus 1. Once per round.",
      [ab("ally_dies", [heal(1)], restriction=per_round())])
power("leaking_satchel", "Leaking Satchel", "common", "deck_burn", "Round End: The enemy discards the top card of their deck.",
      [ab("round_end", [{"op": "mill", "amount": 1, "side": "enemy"}])])
power("light_pockets", "Light Pockets", "common", "discard", "When you discard a card, deal 1 to the enemy Nexus.",
      [ab("card_discarded", [dmg("enemy_nexus", 1)])])
power("map_of_the_road", "Map of the Road", "common", "draw", "Game Start: Foresee 3.",
      [ab("game_start", [{"op": "foresee", "amount": 3}])])
power("rallying_horn", "Rallying Horn", "common", "champion", "When your champion levels up, heal your Nexus 3.",
      [ab("champion_levels_up", [heal(3)])])

# ---------------- rare (14) ----------------
power("twin_fangs", "Twin Fangs", "rare", "aggro", "When an ally attacks, grant it +1|+0 this round. Twice per round.",
      [ab("ally_attacks", [temp("event_unit", 1, 0)], restriction=per_round(2))])
power("living_bulwark", "Living Bulwark", "rare", "defence", "Round Start: Grant your weakest ally +0|+2.",
      [ab("round_start", [perm("weakest_ally", 0, 2)])])
power("arcane_reserve", "Arcane Reserve", "rare", "spells", "Round Start: Gain 1 spell mana. The first spell you cast each round deals 1 to the enemy Nexus.",
      [ab("round_start", [{"op": "gain_spell_mana", "amount": 1}]),
       ab("spell_cast", [dmg("enemy_nexus", 1)], restriction=per_round())])
power("smiths_tithe", "Smith's Tithe", "rare", "equipment", "When you equip an ally, Forge it by 1 and draw 1. Once per round.",
      [ab("ally_equipped", [{"op": "forge", "target": "event_unit", "amount": 1}, draw(1)], restriction=per_round())])
power("hoarfrost_veil", "Hoarfrost Veil", "rare", "frostbite", "When you Frostbite an enemy, grant your weakest ally +1|+1. Once per round.",
      [ab("enemy_frostbitten", [perm("weakest_ally", 1, 1)], restriction=per_round())])
power("bloodletter", "Bloodletter", "rare", "self_damage", "When an ally survives damage, deal 1 to a random enemy. Twice per round.",
      [ab("ally_survives_damage", [dmg("random_enemy", 1)], restriction=per_round(2))])
power("gearwound_heart", "Gearwound Heart", "rare", "countdown", "Round Start: Advance your landmarks 1.",
      [ab("round_start", [{"op": "advance_countdown", "target": "all_ally_landmarks", "amount": 1}])])
power("muster_drums", "Muster Drums", "rare", "swarm", "When you summon an ally, grant it +1|+0. Twice per round.",
      [ab("ally_summoned", [perm("event_unit", 1, 0)], restriction=per_round(2))])
power("second_wind", "Second Wind", "rare", "revive", "Once per battle, when your Nexus first falls to half health, revive your 2 most recently dead allies.",
      [ab("nexus_half", [{"op": "revive", "count": 2}])])
power("ink_drinker", "Ink Drinker", "rare", "deck_burn", "When an enemy dies, the enemy discards the top card of their deck. Twice per round.",
      [ab("enemy_dies", [{"op": "mill", "amount": 1, "side": "enemy"}], restriction=per_round(2))])
power("rummage_sale", "Rummage Sale", "rare", "discard", "Round Start: Discard your cheapest card, then draw 2.",
      [ab("round_start", [{"op": "discard", "amount": 1, "pick": "cheapest"}, draw(2)])])
power("lantern_of_plenty", "Lantern of Plenty", "rare", "draw", "Round Start from round 3: Draw 1.",
      [ab("round_start", [draw(1)], conditions=[round_at_least(3)])])
power("heralds_banner", "Herald's Banner", "rare", "champion", "When your champion levels up, grant all allies +1|+1.",
      [ab("champion_levels_up", [perm("all_allies", 1, 1)])])
power("deep_pockets", "Deep Pockets", "rare", "mana", "Game Start: Reduce the cost of the costliest card in your hand by 2.",
      [ab("game_start", [{"op": "reduce_cost", "cards": "costliest_hand_card", "amount": 2}])])

# ---------------- epic (12) ----------------
power("storm_of_blades", "Storm of Blades", "epic", "aggro", "When an ally strikes the enemy Nexus, grant all other allies +1|+0 this round. Once per round.",
      [ab("ally_strikes_nexus", [temp("other_allies", 1, 0)], restriction=per_round())])
power("unbreaking_oath", "Unbreaking Oath", "epic", "defence", "Game Start: Grant the units in your hand +0|+2. Your champions have Tough.",
      [ab("game_start", [{"op": "buff_hand", "cards": "hand_units", "power": 0, "health": 2}]),
       ab("ally_summoned", [kw("event_unit", "tough")], conditions=[{"type": "event_unit_is_champion"}])])
power("echoing_verse", "Echoing Verse", "epic", "spells", "When you cast a spell, create a copy of it in hand that costs 1 less. Once per round.",
      [ab("spell_cast", [{"op": "copy_to_hand", "count": 1, "amount": 1}], restriction=per_round())])
power("masterwork_kit", "Masterwork Kit", "epic", "equipment", "Game Start: Create an Iron Edge in hand. When you equip an ally, grant it +1|+1.",
      [ab("game_start", [{"op": "create", "card": "base:iron_edge"}]),
       ab("ally_equipped", [perm("event_unit", 1, 1)])])
power("white_silence", "White Silence", "epic", "frostbite", "Round Start: Frostbite the strongest enemy. When you Frostbite an enemy, deal 1 to the enemy Nexus.",
      [ab("round_start", [{"op": "frostbite", "target": "strongest_enemy"}]),
       ab("enemy_frostbitten", [dmg("enemy_nexus", 1)])])
power("covenant_of_scars", "Covenant of Scars", "epic", "self_damage", "Round Start: Deal 1 to all allies, then grant them +1|+1.",
      [ab("round_start", [dmg("all_allies", 1), perm("all_allies", 1, 1)])])
power("hastened_hours", "Hastened Hours", "epic", "countdown", "When an allied countdown ends, draw 1 and refill 1 mana.",
      [ab("ally_countdown_completes", [draw(1), {"op": "refill_mana", "amount": 1}])])
power("endless_column", "Endless Column", "epic", "swarm", "Round Start: Summon a Legion Soldier. Your Legion Soldiers have Challenger.",
      [ab("round_start", [{"op": "summon", "card": "base:legion_soldier"}]),
       ab("ally_summoned", [kw("event_unit", "challenger")],
          conditions=[{"type": "event_card_is", "card": "base:legion_soldier"}])])
power("restless_dead", "Restless Dead", "epic", "revive", "Round Start from round 3: Revive your most recently dead ally.",
      [ab("round_start", [{"op": "revive", "count": 1}], conditions=[round_at_least(3)])])
power("unwritten_end", "Unwritten End", "epic", "deck_burn", "Round Start: The enemy discards the top 2 cards of their deck.",
      [ab("round_start", [{"op": "mill", "amount": 2, "side": "enemy"}])])
power("cartographers_luck", "Cartographer's Luck", "epic", "draw", "Game Start: Draw 2. Round Start: Foresee 1.",
      [ab("game_start", [draw(2)]), ab("round_start", [{"op": "foresee", "amount": 1}])])
power("overflowing_well", "Overflowing Well", "epic", "mana", "Round Start: Refill 1 mana. Game Start: Gain 1 spell mana.",
      [ab("round_start", [{"op": "refill_mana", "amount": 1}]), ab("game_start", [{"op": "gain_spell_mana", "amount": 1}])])

# ---------------- legendary (6) ----------------
power("crown_of_conquest", "Crown of Conquest", "legendary", "aggro", "The first time an ally attacks, grant all allies +1|+1 this round and Rally. Once per battle.",
      [ab("ally_attacks", [temp("all_allies", 1, 1), {"op": "rally"}], restriction=per_game())])
power("everwinter", "Everwinter", "legendary", "frostbite", "Round Start from round 2: Frostbite all enemies.",
      [ab("round_start", [{"op": "frostbite", "target": "all_enemies"}], conditions=[round_at_least(2)])])
power("phoenix_ember", "Phoenix Ember", "legendary", "revive", "When an allied champion dies, revive it. Once per battle.",
      [ab("ally_dies", [{"op": "revive", "count": 1}], conditions=[{"type": "event_unit_is_champion"}], restriction=per_game())])
power("library_of_ages", "Library of Ages", "legendary", "spells", "Round Start: Create a Spark or a Cinder Bolt in hand at random. Game Start: Reduce the cost of the spells in your hand by 1.",
      [ab("round_start", [{"op": "choose_random", "options": [[{"op": "create", "card": "base:spark"}], [{"op": "create", "card": "base:bolt"}]]}]),
       ab("game_start", [{"op": "reduce_cost", "cards": "hand_spells", "amount": 1}])])
power("titans_stride", "Titan's Stride", "legendary", "champion", "Your champions enter with +2|+2 and Overwhelm.",
      [ab("ally_summoned", [perm("event_unit", 2, 2), kw("event_unit", "overwhelm")], conditions=[{"type": "event_unit_is_champion"}])])
power("star_well", "Star Well", "legendary", "mana", "Game Start: Gain 1 mana gem and draw 1.",
      [ab("game_start", [{"op": "gain_gem", "amount": 1}, draw(1)])])


def main():
    have = set()
    names = set()
    paths = [B + "powers.json"] + sorted(B + "powers/" + f for f in os.listdir(B + "powers") if f.endswith(".json"))
    for p in paths:
        if os.path.abspath(p) == os.path.abspath(OUT):
            continue
        for e in json.load(open(p))["powers"]:
            have.add(e["id"])
            names.add(e["name"])
    for e in POWERS:
        assert e["name"] not in names, "name already used: " + e["name"]
    new = [e for e in POWERS if e["id"] not in have]
    json.dump({"schema_version": 1, "powers": new}, open(OUT, "w"), indent=2, ensure_ascii=False)
    open(OUT, "a").write("\n")
    print("powers +", len(new))
    adv = json.load(open(B + "adventures.json"))
    for a in adv["adventures"]:
        pool = a.setdefault("pools", {}).setdefault("powers", [])
        for p in new:
            if p["id"] not in pool:
                pool.append(p["id"])
        w = a.setdefault("power_weights", {})
        w.setdefault("legendary", 1)
    json.dump(adv, open(B + "adventures.json", "w"), indent=2, ensure_ascii=False)
    open(B + "adventures.json", "a").write("\n")


if __name__ == "__main__":
    main()
