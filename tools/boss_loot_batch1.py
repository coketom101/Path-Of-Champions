"""Boss loot batch 1: 18 legendary cards that only bosses carry (two per base region), plus one universal power
that steals a boss's treasure mid-fight.

Cards have "loot": true: they are never in card pools, Conjure or drafts. A boss fights with one shuffled into its
deck (AdventureRun.boss_loot_card, favouring the adventure's region); beating the boss offers it with two other loot
cards, and stealing it during the fight keeps it too. Claimed loot goes to the profile's Treasury and can turn up in
later card offers. All names and text are our own.

    python tools/boss_loot_batch1.py   # writes content/base/cards/boss_loot.json and content/base/powers/boss_loot.json
"""
import json
import os

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
HUES = {"Crimson Reach": 355, "Iron Dominion": 30, "Frostmere": 200, "Gearhaven": 45, "Cinderholt": 18,
        "Hollowfen": 120, "Saltspire": 190, "Starweald": 260, "Thornwild": 95}


def ab(trigger, effects, conditions=None, per_round=0):
    a = {"trigger": trigger, "effects": effects}
    if conditions:
        a["conditions"] = conditions
    if per_round:
        a["restriction"] = {"per_round": per_round}
    return a


def buff(target, p, h, duration="permanent"):
    return {"op": "buff", "target": target, "power": p, "health": h, "duration": duration}


def card(key, name, region, kind, cost, text, motif, **kw):
    c = {"id": "base:loot_" + key, "name": name, "type": kind, "cost": cost}
    for k in ("power", "health", "speed", "keywords", "abilities", "effects", "target", "countdown"):
        if k in kw:
            c[k] = kw[k]
    if kind in ("unit", "equipment") and "keywords" not in c:
        c["keywords"] = []
    if kind in ("unit", "equipment", "landmark") and "abilities" not in c:
        c["abilities"] = []
    c.update({"text": text, "rarity": "legendary", "region": region, "loot": True,
              "art": {"motif": motif, "hue": HUES[region]}})
    return c


CARDS = [
    # Crimson Reach: pain turned into strength
    card("heartsblood_chalice", "Heartsblood Chalice", "Crimson Reach", "equipment", 3,
         "When equipped: Deal 1 to the wearer and grant it Fury.", "claw", power=2, health=2, keywords=["lifesteal"],
         abilities=[ab("on_equip", [{"op": "damage", "target": "self", "amount": 1},
                                    {"op": "grant_keyword", "target": "self", "keyword": "fury", "duration": "permanent"}])]),
    card("sanguine_reaver", "The Sanguine Reaver", "Crimson Reach", "unit", 5,
         "Attack: Deal 1 to my other allies, then grant them +2|+0 this round.", "blade", power=5, health=4,
         keywords=["overwhelm", "lifesteal"],
         abilities=[ab("on_attack", [{"op": "damage", "target": "other_allies", "amount": 1},
                                     buff("other_allies", 2, 0, "round")])]),
    # Iron Dominion: the army that never breaks
    card("iron_crown_banner", "Banner of the Iron Crown", "Iron Dominion", "landmark", 4,
         "Round Start: Grant your allies +1|+0 this round and your strongest ally +1|+1.", "banner",
         abilities=[ab("round_start", [buff("all_allies", 1, 0, "round"), buff("strongest_ally", 1, 1)])]),
    card("warlords_decree", "Warlord's Decree", "Iron Dominion", "spell", 6,
         "Rally. Grant your allies +2|+1 this round.", "banner", speed="slow",
         effects=[{"op": "rally"}, buff("all_allies", 2, 1, "round")]),
    # Frostmere: the cold that does not end
    card("hoarfrost_tyrant", "The Hoarfrost Tyrant", "Frostmere", "unit", 6,
         "When summoned: Frostbite the 2 strongest enemies. Round Start: Frostbite the strongest enemy.", "snowflake",
         power=5, health=6, keywords=["tough"],
         abilities=[ab("on_summon", [{"op": "frostbite", "target": "strongest_enemy"}, {"op": "frostbite", "target": "strongest_enemy"}]),
                    ab("round_start", [{"op": "frostbite", "target": "strongest_enemy"}])]),
    card("still_sea_shard", "Shard of the Still Sea", "Frostmere", "spell", 4,
         "Frostbite all enemies. Draw 1.", "snowflake", speed="fast",
         effects=[{"op": "frostbite", "target": "all_enemies"}, {"op": "draw", "amount": 1}]),
    # Gearhaven: machines that build machines
    card("perpetual_engine", "The Perpetual Engine", "Gearhaven", "landmark", 4,
         "Round Start: Gain 1 spell mana and reduce the cost of the costliest card in your hand by 1.", "gear",
         abilities=[ab("round_start", [{"op": "gain_spell_mana", "amount": 1},
                                       {"op": "reduce_cost", "cards": "costliest_hand_card", "amount": 1}])]),
    card("colossus_core", "Colossus Core", "Gearhaven", "equipment", 4,
         "A heart of brass the size of a barrel.", "gear", power=3, health=3, keywords=["tough", "overwhelm"]),
    # Cinderholt: what the fire keeps
    card("ashborn_phoenix", "The Ashborn Phoenix", "Cinderholt", "unit", 5,
         "When summoned: Give my other allies Ember 1.", "flame", power=5, health=3,
         keywords=["quick_attack", "deathless"],
         abilities=[ab("on_summon", [{"op": "add_stacks", "target": "other_allies", "keyword": "ember", "amount": 1}])]),
    card("great_forge_heart", "Heart of the Great Forge", "Cinderholt", "spell", 5,
         "Forge your allies 2, then give them Ember 1.", "anvil", speed="slow",
         effects=[{"op": "forge", "target": "all_allies", "amount": 2},
                  {"op": "add_stacks", "target": "all_allies", "keyword": "ember", "amount": 1}]),
    # Hollowfen: the marsh gives back what it takes
    card("drowned_lantern", "The Drowned Lantern", "Hollowfen", "landmark", 3,
         "Countdown 3: Revive your 2 most recently dead allies and grant them +1|+1.", "lantern", countdown=3,
         abilities=[ab("on_countdown", [{"op": "revive", "count": 2}, buff("all_allies", 1, 1)])]),
    card("marsh_sovereign", "The Marsh Sovereign", "Hollowfen", "unit", 6,
         "Round Start: Give all enemies Wither 1.", "skull", power=4, health=7, keywords=["regeneration"],
         abilities=[ab("round_start", [{"op": "add_stacks", "target": "all_enemies", "keyword": "wither", "amount": 1}])]),
    # Saltspire: the deep and the storm
    card("leviathan_tooth", "Leviathan's Tooth", "Saltspire", "equipment", 3,
         "When the wearer strikes the enemy Nexus, draw 1.", "wave", power=3, health=0, keywords=["elusive"],
         abilities=[ab("on_nexus_strike", [{"op": "draw", "amount": 1}])]),
    card("stormcallers_conch", "Stormcaller's Conch", "Saltspire", "spell", 6,
         "Deal 3 to all enemies and 3 to the enemy Nexus.", "wave", speed="slow",
         effects=[{"op": "damage", "target": "all_enemies", "amount": 3}, {"op": "damage", "target": "enemy_nexus", "amount": 3}]),
    # Starweald: the sky's own ledger
    card("last_star_chart", "The Last Star Chart", "Starweald", "spell", 3,
         "Foresee 3, then draw 2.", "sun", speed="burst",
         effects=[{"op": "foresee", "amount": 3}, {"op": "draw", "amount": 2}]),
    card("orrery_guardian", "The Orrery Guardian", "Starweald", "unit", 5,
         "When you cast a spell, grant me +1|+1. Round Start: Gain 1 spell mana.", "spiral", power=3, health=6,
         keywords=["spellshield"],
         abilities=[ab("spell_cast", [buff("self", 1, 1)]), ab("round_start", [{"op": "gain_spell_mana", "amount": 1}])]),
    # Thornwild: the old forest wakes
    card("heartwood_seed", "Heartwood Seed", "Thornwild", "spell", 2,
         "Give an ally Bloom 3 and +1|+2.", "spiral", speed="burst", target="ally_unit",
         effects=[{"op": "add_stacks", "target": "chosen", "keyword": "bloom", "amount": 3}, buff("chosen", 1, 2)]),
    card("ancient_briarlord", "The Ancient Briarlord", "Thornwild", "unit", 7,
         "Round Start: Grant my other allies +1|+1.", "horns", power=7, health=8, keywords=["regeneration", "overwhelm"],
         abilities=[ab("round_start", [buff("other_allies", 1, 1)])]),
]

POWERS = [
    {"id": "base:power_treasure_hunters_hook", "name": "Treasure Hunter's Hook", "rarity": "rare", "universal": True,
     "text": "Round Start from round 3: Steal the boss loot from the enemy deck, if it is there. Once per battle.",
     "abilities": [{"trigger": "round_start", "effects": [{"op": "steal_card", "from": "loot", "amount": 1}],
                    "conditions": [{"type": "round_at_least", "value": 3}], "restriction": {"per_game": 1}}]},
]


def main():
    with open(os.path.join(ROOT, "content/base/cards/boss_loot.json"), "w", encoding="utf-8") as f:
        json.dump({"schema_version": 1, "cards": CARDS}, f, indent=2, ensure_ascii=False)
        f.write("\n")
    with open(os.path.join(ROOT, "content/base/powers/boss_loot.json"), "w", encoding="utf-8") as f:
        json.dump({"schema_version": 1, "powers": POWERS}, f, indent=2, ensure_ascii=False)
        f.write("\n")
    print(len(CARDS), "loot cards,", len(POWERS), "power")


if __name__ == "__main__":
    main()
