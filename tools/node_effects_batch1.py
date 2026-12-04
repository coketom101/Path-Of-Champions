"""Enemy effects for adventure battle stops (batch 1).

Every battle stop on an adventure map gives its enemy one of these powers (AdventureRun.node_effect): named by
the stop (enemy "effect") or rolled from the run seed. They are mild on purpose: a fight should feel different,
not much harder. Several are trade-offs that also hurt the enemy. "node_effect": {"nodes": [...], "weight": n}
says which stop types may roll it; "weight": 0 keeps them out of the player's power rewards.

Writes content/base/powers/node_effects.json. Original content only.
Run: python tools/node_effects_batch1.py
"""
import json
import os

ALL = ["encounter", "elite", "boss"]
BIG = ["elite", "boss"]


def fx(id_, name, text, abilities, nodes=ALL, weight=2, rarity="common"):
    return {"id": "base:fx_" + id_, "name": name, "rarity": rarity, "text": "Enemy effect. " + text,
            "abilities": abilities, "weight": 0, "node_effect": {"nodes": nodes, "weight": weight}}


def ab(trigger, effects, conditions=None, per_round=None, per_game=None):
    a = {"trigger": trigger, "effects": effects}
    if conditions:
        a["conditions"] = conditions
    r = {}
    if per_round:
        r["per_round"] = per_round
    if per_game:
        r["per_game"] = per_game
    if r:
        a["restriction"] = r
    return a


def from_round(n):
    return [{"type": "round_at_least", "value": n}]


EFFECTS = [
    fx("stone_skin", "Stone Skin", "The first ally summoned each round gets +0|+1.",
       [ab("ally_summoned", [{"op": "buff", "target": "event_unit", "power": 0, "health": 1, "duration": "permanent"}], per_round=1)]),
    fx("war_drums", "War Drums", "The first time allies attack each round, they get +1|+0 this round.",
       [ab("ally_attacks", [{"op": "buff", "target": "attacking_allies", "power": 1, "health": 0, "duration": "round"}], per_round=1)]),
    fx("shield_line", "Shield Line", "The first time an ally blocks each round, it gets +0|+2 this round.",
       [ab("ally_blocks", [{"op": "buff", "target": "event_unit", "power": 0, "health": 2, "duration": "round"}], per_round=1)]),
    fx("warded_vanguard", "Warded Vanguard", "The first ally summoned this battle gets Barrier this round.",
       [ab("ally_summoned", [{"op": "grant_keyword", "target": "event_unit", "keyword": "barrier", "duration": "round"}], per_game=1)]),
    fx("scavengers", "Scavengers", "From round 3, the first time an ally dies each round, draw 1.",
       [ab("ally_dies", [{"op": "draw", "amount": 1}], conditions=from_round(3), per_round=1)]),
    fx("quick_wits", "Quick Wits", "Round Start from round 3: gain 1 spell mana.",
       [ab("round_start", [{"op": "gain_spell_mana", "amount": 1}], conditions=from_round(3))]),
    fx("hardy_stock", "Hardy Stock", "Summoned allies have a 25% chance to get Tough.",
       [ab("ally_summoned", [{"op": "grant_keyword", "target": "event_unit", "keyword": "tough", "duration": "permanent"}],
           conditions=[{"type": "chance", "percent": 25}])]),
    fx("second_wind", "Second Wind", "The first time the enemy Nexus falls to half health, heal it 3.",
       [ab("nexus_half", [{"op": "heal", "target": "own_nexus", "amount": 3}])]),
    fx("feeding_frenzy", "Feeding Frenzy", "The first time each round an ally strikes your Nexus, heal the enemy Nexus 2.",
       [ab("ally_strikes_nexus", [{"op": "heal", "target": "own_nexus", "amount": 2}], per_round=1)]),
    # Trade-offs: the enemy gains something and pays for it.
    fx("reckless_fervor", "Reckless Fervor", "The first ally summoned each round gets +1|+0. Round Start: the enemy takes 1 Nexus damage.",
       [ab("ally_summoned", [{"op": "buff", "target": "event_unit", "power": 1, "health": 0, "duration": "permanent"}], per_round=1),
        ab("round_start", [{"op": "damage", "target": "own_nexus", "amount": 1}])], weight=3),
    fx("glass_ranks", "Glass Ranks", "The first ally summoned each round gets +2|+0 and Vulnerable.",
       [ab("ally_summoned", [{"op": "buff", "target": "event_unit", "power": 2, "health": 0, "duration": "permanent"},
                             {"op": "grant_keyword", "target": "event_unit", "keyword": "vulnerable", "duration": "permanent"}], per_round=1)], weight=3),
    fx("weary_legion", "Weary Legion", "Summoned allies get +0|+1, but the enemy takes 1 Nexus damage each Round End until round 4.",
       [ab("ally_summoned", [{"op": "buff", "target": "event_unit", "power": 0, "health": 1, "duration": "permanent"}], per_round=2),
        ab("round_end", [{"op": "damage", "target": "own_nexus", "amount": 1}],
           conditions=[{"type": "not", "condition": {"type": "round_at_least", "value": 4}}])], weight=3),
    fx("cursed_gold", "Cursed Gold", "Round Start from round 4: draw 1 and the enemy takes 1 Nexus damage.",
       [ab("round_start", [{"op": "draw", "amount": 1}, {"op": "damage", "target": "own_nexus", "amount": 1}], conditions=from_round(4))], weight=3),
    # Elites and bosses only.
    fx("rime_breath", "Rime Breath", "Round Start from round 5: Frostbite your strongest unit.",
       [ab("round_start", [{"op": "frostbite", "target": "strongest_enemy"}], conditions=from_round(5))], nodes=BIG, rarity="rare"),
    fx("rallying_horn", "Rallying Horn", "The first time the enemy Nexus falls to half health, grant all its allies +1|+1.",
       [ab("nexus_half", [{"op": "buff", "target": "all_allies", "power": 1, "health": 1, "duration": "permanent"}])], nodes=BIG, rarity="rare"),
    fx("veteran_core", "Veteran Core", "Round Start from round 4: grant the enemy's strongest ally +1|+1.",
       [ab("round_start", [{"op": "buff", "target": "strongest_ally", "power": 1, "health": 1, "duration": "permanent"}], conditions=from_round(4))],
       nodes=BIG, rarity="rare"),
    fx("spiked_guard", "Spiked Guard", "The first time an ally blocks each round, it gets +1|+1 this round.",
       [ab("ally_blocks", [{"op": "buff", "target": "event_unit", "power": 1, "health": 1, "duration": "round"}], per_round=1)], nodes=BIG, rarity="rare"),
]


def main():
    root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    path = os.path.join(root, "content", "base", "powers", "node_effects.json")
    with open(path, "w", encoding="utf-8") as f:
        json.dump({"schema_version": 1, "powers": EFFECTS}, f, indent=1, ensure_ascii=False)
        f.write("\n")
    print(f"wrote {len(EFFECTS)} enemy effects to {path}")


if __name__ == "__main__":
    main()
