"""Relic sets batch 1: relics that belong together give a bonus when you equip 2 (and 3) of them.

Writes content/base/relic_sets.json (the sets) and content/base/powers/relic_set_bonuses.json (each bonus is a power
with "set_bonus": true and weight 0, so it is never offered as a reward; src/content/relic_sets.gd turns them on).
Every set and bonus is our own design. Re-run after changing the tables below:

    python tools/relic_sets_batch1.py
"""
import json
import os

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))


def ab(trigger, effects, conditions=None, per_round=0, per_game=0):
    a = {"trigger": trigger, "effects": effects}
    if conditions:
        a["conditions"] = conditions
    if per_round or per_game:
        a["restriction"] = {"per_round": per_round} if per_round else {"per_game": per_game}
    return a


def buff(target, p, h, duration="permanent"):
    return {"op": "buff", "power": p, "health": h, "duration": duration, "target": target}


def hand_at_most(n):
    return [{"type": "compare", "left": {"count": "hand"}, "op": "<=", "right": n}]


# (set key, name, flavour, relics, {pieces: (rarity, text, [abilities])})
SETS = [
    ("deep_winter", "Deep Winter", "Three keepsakes of the long cold.",
     ["base:relic_rime_pin", "base:relic_glacier_shard", "base:relic_winters_hold"],
     {2: ("rare", "Round Start: Frostbite the strongest enemy.",
          [ab("round_start", [{"op": "frostbite", "target": "strongest_enemy"}])]),
      3: ("epic", "When you Frostbite an enemy, deal 1 to the enemy Nexus. Twice per round.",
          [ab("enemy_frostbitten", [{"op": "damage", "amount": 1, "target": "enemy_nexus"}], per_round=2)])}),
    ("crimson_covenant", "Crimson Covenant", "Pain paid forward.",
     ["base:relic_scar_salve", "base:relic_bramble_clasp", "base:relic_martyrs_brand"],
     {2: ("rare", "Round Start: Grant your strongest ally +1|+1, then deal 1 to it.",
          [ab("round_start", [buff("strongest_ally", 1, 1), {"op": "damage", "amount": 1, "target": "strongest_ally"}])]),
      3: ("epic", "When an ally survives damage, deal 1 to the enemy Nexus and heal your Nexus 1. Twice per round.",
          [ab("ally_survives_damage", [{"op": "damage", "amount": 1, "target": "enemy_nexus"},
                                       {"op": "heal", "amount": 1, "target": "own_nexus"}], per_round=2)])}),
    ("inkbound_library", "Inkbound Library", "Chalk, ink and an echo in the stacks.",
     ["base:relic_chalk_circle", "base:relic_inkwell_of_sparks", "base:relic_crown_of_echoes"],
     {2: ("rare", "When you cast a spell, grant your weakest ally +1|+1. Once per round.",
          [ab("spell_cast", [buff("weakest_ally", 1, 1)], per_round=1)]),
      3: ("epic", "When you cast a spell, draw 1. Once per round.",
          [ab("spell_cast", [{"op": "draw", "amount": 1}], per_round=1)])}),
    ("smiths_regalia", "Smith's Regalia", "Strap, bellows and anvil: a whole forge on your back.",
     ["base:relic_leather_strap", "base:relic_bellows", "base:relic_starforged_anvil"],
     {2: ("rare", "Round Start: Forge your strongest ally 1.",
          [ab("round_start", [{"op": "forge", "target": "strongest_ally", "amount": 1}])]),
      3: ("epic", "When you equip an ally, grant it Overwhelm.",
          [ab("ally_equipped", [{"op": "grant_keyword", "keyword": "overwhelm", "duration": "permanent", "target": "event_unit"}])])}),
    ("masons_almanac", "Mason's Almanac", "Measure twice, build once, wait for the bell.",
     ["base:relic_masons_level", "base:relic_cracked_sundial", "base:relic_ashen_hourglass"],
     {2: ("rare", "When an allied countdown completes, heal your Nexus 2.",
          [ab("ally_countdown_completes", [{"op": "heal", "amount": 2, "target": "own_nexus"}])]),
      3: ("epic", "Round Start: If you have a landmark, grant all allies +1|+0 this round.",
          [ab("round_start", [buff("all_allies", 1, 0, "round")],
              [{"type": "compare", "left": {"count": "landmarks"}, "op": ">=", "right": 1}])])}),
    ("warrens_banner", "Warren's Banner", "Whistle, lantern and bell: everyone home before dark.",
     ["base:relic_rally_whistle", "base:relic_warren_lantern", "base:relic_drowned_bell"],
     {2: ("rare", "Game Start: Summon a Wisp.",
          [ab("game_start", [{"op": "summon", "card": "base:wisp"}])]),
      3: ("epic", "Round Start: If you have 4 or more allies, draw 1.",
          [ab("round_start", [{"op": "draw", "amount": 1}],
              [{"type": "compare", "left": {"count": "allies"}, "op": ">=", "right": 4}])])}),
    ("mourners_vigil", "Mourners' Vigil", "The lily, the veil and the lamp that never goes out.",
     ["base:relic_grave_lily", "base:relic_mourning_veil", "base:relic_emberheart_reliquary"],
     {2: ("rare", "When an ally dies, grant your strongest ally +1|+1. Once per round.",
          [ab("ally_dies", [buff("strongest_ally", 1, 1)], per_round=1)]),
      3: ("epic", "Round Start from round 4: Revive your most recently dead ally. Once per battle.",
          [ab("round_start", [{"op": "revive", "count": 1}], [{"type": "round_at_least", "value": 4}], per_game=1)])}),
    ("silent_archive", "Silent Archive", "Pages that were never meant to be read twice.",
     ["base:relic_motheaten_page", "base:relic_silent_quill", "base:relic_unbound_index"],
     {2: ("rare", "Round End: The enemy discards the top card of their deck.",
          [ab("round_end", [{"op": "mill", "amount": 1, "side": "enemy"}])]),
      3: ("epic", "Game Start: The enemy discards the top 3 cards of their deck.",
          [ab("game_start", [{"op": "mill", "amount": 3, "side": "enemy"}])])}),
    ("tinkers_satchel", "Tinker's Satchel", "Nothing is thrown away; it is only put somewhere useful.",
     ["base:relic_tinkers_pouch", "base:relic_scrap_sack", "base:relic_tinderbox"],
     {2: ("rare", "When you discard a card, grant your weakest ally +1|+1. Once per round.",
          [ab("card_discarded", [buff("weakest_ally", 1, 1)], per_round=1)]),
      3: ("epic", "When you discard a card, draw 1. Once per round.",
          [ab("card_discarded", [{"op": "draw", "amount": 1}], per_round=1)])}),
    ("mistwalkers_garb", "Mistwalker's Garb", "Feather, cloak and a map of roads in the sky.",
     ["base:relic_feather_charm", "base:relic_mist_cloak_clasp", "base:relic_skyroad_map"],
     {2: ("rare", "When an ally strikes the enemy Nexus, draw 1. Once per round.",
          [ab("ally_strikes_nexus", [{"op": "draw", "amount": 1}], per_round=1)]),
      3: ("epic", "Round Start: Grant your strongest ally Elusive this round.",
          [ab("round_start", [{"op": "grant_keyword", "keyword": "elusive", "duration": "round", "target": "strongest_ally"}])])}),
    # pairs
    ("wanderers_pack", "Wanderer's Pack", "Good boots and a good book.",
     ["base:relic_sturdy_boots", "base:relic_old_tome"],
     {2: ("rare", "Round Start: If you have 2 or fewer cards in hand, draw 1.",
          [ab("round_start", [{"op": "draw", "amount": 1}], hand_at_most(2))])}),
    ("firebrand_kit", "Firebrand Kit", "A sharp edge and a hot coal.",
     ["base:relic_whetstone", "base:relic_ember_coal"],
     {2: ("rare", "Round Start: Deal 1 to the weakest enemy.",
          [ab("round_start", [{"op": "damage", "amount": 1, "target": "weakest_enemy"}])])}),
    ("light_fingers", "Light Fingers", "A glove that never leaves prints and a purse that is never yours.",
     ["base:relic_thiefs_glove", "base:relic_borrowed_purse"],
     {2: ("rare", "When an ally strikes the enemy Nexus, steal the top card of the enemy deck. Once per round.",
          [ab("ally_strikes_nexus", [{"op": "steal_card", "from": "deck", "amount": 1}], per_round=1)])}),
    ("turning_seasons", "Turning Seasons", "What one hand plants, the other cuts back.",
     ["base:relic_gardeners_shears", "base:relic_rotting_censer"],
     {2: ("rare", "Round Start: Grant your weakest ally 1 Bloom and give the strongest enemy 1 Wither.",
          [ab("round_start", [{"op": "add_stacks", "target": "weakest_ally", "keyword": "bloom", "amount": 1},
                              {"op": "add_stacks", "target": "strongest_enemy", "keyword": "wither", "amount": 1}])])}),
    ("forgefire", "Forgefire", "Coals for the heat, a maul for the work.",
     ["base:relic_banked_coals", "base:relic_splitting_maul"],
     {2: ("rare", "Round Start: Grant your strongest ally 1 Sunder.",
          [ab("round_start", [{"op": "add_stacks", "target": "strongest_ally", "keyword": "sunder", "amount": 1}])])}),
    ("sworn_banner", "Sworn Banner", "A ring for the oath and a charter for those who follow.",
     ["base:relic_oathstone_ring", "base:relic_order_charter"],
     {2: ("rare", "When your champion levels up, draw 2.",
          [ab("champion_levels_up", [{"op": "draw", "amount": 2}])])}),
    ("fortune_tellers_table", "Fortune Teller's Table", "A candle to read by, an hourglass to wait with.",
     ["base:relic_omen_candle", "base:relic_hourglass"],
     {2: ("rare", "When an allied countdown completes, Foresee 2.",
          [ab("ally_countdown_completes", [{"op": "foresee", "amount": 2}])])}),
    ("pit_trophies", "Pit Trophies", "Tallies on the wall and loot in the sack.",
     ["base:relic_scavengers_sack", "base:relic_duelists_tally"],
     {2: ("rare", "When an ally kills a unit, heal your Nexus 2. Once per round.",
          [ab("ally_kills", [{"op": "heal", "amount": 2, "target": "own_nexus"}], per_round=1)])}),
]


def build():
    sets, powers = [], []
    for key, name, flavour, relics, bonuses in SETS:
        entry = {"id": "base:set_" + key, "name": name, "text": flavour, "relics": relics, "bonuses": []}
        for count in sorted(bonuses):
            rarity, text, abilities = bonuses[count]
            pid = "base:set_%s_%d" % (key, count)
            entry["bonuses"].append({"count": count, "power": pid})
            powers.append({"id": pid, "name": "%s (%d)" % (name, count), "rarity": rarity, "text": text,
                           "abilities": abilities, "set_bonus": True, "weight": 0})
        sets.append(entry)
    return sets, powers


def main():
    sets, powers = build()
    with open(os.path.join(ROOT, "content/base/relic_sets.json"), "w", encoding="utf-8") as f:
        json.dump({"schema_version": 1, "relic_sets": sets}, f, indent=2, ensure_ascii=False)
        f.write("\n")
    os.makedirs(os.path.join(ROOT, "content/base/powers"), exist_ok=True)
    with open(os.path.join(ROOT, "content/base/powers/relic_set_bonuses.json"), "w", encoding="utf-8") as f:
        json.dump({"schema_version": 1, "powers": powers}, f, indent=2, ensure_ascii=False)
        f.write("\n")
    print(len(sets), "sets,", len(powers), "bonuses")


if __name__ == "__main__":
    main()
