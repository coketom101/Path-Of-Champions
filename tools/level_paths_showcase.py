"""Branching level-ups showcase (level_paths): turns three existing champions into branching ones.

- Kael, Pit Hunter: at 2 kills the player CHOOSES Apex Hunter (the old form) or the new Pit Warlord.
- Corvin, Grave Tender: whichever comes FIRST: 4 allies die (Lord of the Fen, the old form) or 4 enemies
  die (the new Ferryman). His 6-star power gains a Ferryman-only part (condition took_path).
- Rhoswen: a CHAIN with a branch at the second step. Rhoswen -> the Unfallen (3 blocks, unchanged) ->
  Dawnwarden (7 blocks) or, only with her 3-star power (requires_power, a constellation hook), Lantern Saint
  (5 allies survive damage).

New forms go in content/base/cards/level_paths.json; the three champions and the star power are edited in place.
Re-running is safe (it rewrites the same values). All names, text and looks are original.
"""
import json, pathlib

ROOT = pathlib.Path(__file__).resolve().parent.parent
BASE = ROOT / "content/base"


def save(path, doc):
    path.write_text(json.dumps(doc, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")


def buff(target, p, h, duration="permanent"):
    return {"op": "buff", "target": target, "power": p, "health": h, "duration": duration}


NEW_CARDS = [
    {"id": "base:kael_warlord", "name": "Kael, Pit Warlord", "type": "unit", "cost": 3, "power": 4, "health": 5,
     "keywords": ["challenger", "tough"], "champion": True, "token": True,
     "abilities": [
         {"trigger": "round_start", "effects": [buff("other_allies", 1, 0, "round")]},
         {"trigger": "ally_kills", "effects": [buff("self", 1, 1)]},
     ],
     "text": "Round Start: Grant other allies +1|+0 this round. When an ally kills a unit, grant me +1|+1.",
     "flavor": "The crowd stopped chanting his name and started chanting his orders.",
     "art": {"motif": "banner", "hue": 20}},
    {"id": "base:corvin_ferryman", "name": "Corvin, the Ferryman", "type": "unit", "cost": 4, "power": 5, "health": 5,
     "keywords": [], "champion": True, "token": True,
     "abilities": [
         {"trigger": "ally_dies", "effects": [buff("self", 1, 0)]},
         {"trigger": "enemy_dies", "restriction": {"per_round": 2},
          "effects": [{"op": "summon", "card": "base:bone_wisp"}]},
     ],
     "text": "When an ally dies, grant me +1|+0. When an enemy dies, summon a Bone Wisp. Twice per round.",
     "flavor": "Every soul pays the toll. Some of them row.",
     "art": {"motif": "skull", "hue": 175}},
    {"id": "base:rhoswen_dawn", "name": "Rhoswen, Dawnwarden", "type": "unit", "cost": 4, "power": 5, "health": 7,
     "keywords": ["deathless", "tough"], "champion": True, "token": True,
     "abilities": [
         {"trigger": "round_start", "effects": [{"op": "grant_keyword", "target": "self", "keyword": "deathless"}]},
         {"trigger": "ally_blocks", "effects": [buff("event_unit", 1, 2, "round")]},
         {"trigger": "round_end", "effects": [{"op": "heal", "target": "all_allies", "amount": 2}]},
     ],
     "text": "Round Start: Grant me Deathless. When an ally blocks, grant it +1|+2 this round. Round End: Heal all allies 2.",
     "flavor": "The night watch ends. Hers never will.",
     "art": {"motif": "sun", "hue": 45}},
    {"id": "base:rhoswen_saint", "name": "Rhoswen, Lantern Saint", "type": "unit", "cost": 4, "power": 4, "health": 7,
     "keywords": ["deathless", "barrier"], "champion": True, "token": True,
     "abilities": [
         {"trigger": "round_start", "effects": [{"op": "grant_keyword", "target": "self", "keyword": "deathless"},
                                                {"op": "grant_keyword", "target": "weakest_ally", "keyword": "barrier", "duration": "round"}]},
         {"trigger": "ally_survives_damage", "effects": [buff("event_unit", 0, 1), {"op": "heal", "target": "own_nexus", "amount": 1}]},
     ],
     "text": "Round Start: Grant me Deathless and grant your weakest ally Barrier this round. When an ally survives damage, grant it +0|+1 and heal your Nexus 1.",
     "flavor": "Those who stood beside her are still standing, in a way.",
     "art": {"motif": "lantern", "hue": 195}},
]

PATHS = {
    "base:kael": ([
        {"id": "apex", "name": "Apex Hunter", "counter": "self_kills", "at_least": 2, "into": "base:kael_2",
         "text": "Challenger and Fury: grows with every kill."},
        {"id": "warlord", "name": "Pit Warlord", "counter": "self_kills", "at_least": 2, "into": "base:kael_warlord",
         "text": "Tough leader who strengthens the whole board."},
    ], "Level up: I get 2 kills. Then choose: Apex Hunter or Pit Warlord."),
    "base:corvin": ([
        {"id": "fen_lord", "name": "Lord of the Fen", "counter": "allies_died", "at_least": 4, "into": "base:corvin_2",
         "text": "Revives your fallen each Round End."},
        {"id": "ferryman", "name": "The Ferryman", "counter": "enemies_died", "at_least": 4, "into": "base:corvin_ferryman",
         "text": "Turns enemy deaths into Bone Wisps."},
    ], "When an ally dies, grant me +1|+0. Level up: 4 allies die (Lord of the Fen) or 4 enemies die (the Ferryman), whichever comes first."),
    "base:rhoswen_2": ([
        {"id": "dawnwarden", "name": "Dawnwarden", "counter": "blocks", "at_least": 7, "into": "base:rhoswen_dawn",
         "text": "Blockers grow and the line heals each Round End."},
        {"id": "lantern_saint", "name": "Lantern Saint", "counter": "allies_survived_damage", "at_least": 5,
         "into": "base:rhoswen_saint", "requires_power": "base:star_rhoswen_3",
         "text": "Needs Rhoswen's 3-star power. Shields the weakest ally and heals the Nexus."},
    ], "Round Start: Grant me Deathless. When an ally blocks, grant it +1|+1 this round. Level up: your allies have blocked 7 times (Dawnwarden), or with 3 stars, allies survived damage 5 times (Lantern Saint)."),
}

CORVIN_6 = "base:star_corvin_6"
CORVIN_6_TEXT = ("When an ally dies, deal 1 to the enemy Nexus. Three times per round. "
                 "If Corvin became the Ferryman, enemy deaths do it too (three more times per round).")
FERRYMAN_TOLL = {"trigger": "enemy_dies", "conditions": [{"type": "took_path", "path": "ferryman"}],
                 "effects": [{"op": "damage", "target": "enemy_nexus", "amount": 1}], "restriction": {"per_round": 3}}


def main():
    save(BASE / "cards/level_paths.json", {"schema_version": 1, "cards": NEW_CARDS})
    cards_doc = json.loads((BASE / "cards.json").read_text(encoding="utf-8"))
    for c in cards_doc["cards"]:
        if c["id"] in PATHS:
            paths, text = PATHS[c["id"]]
            c.pop("level_up", None)
            c["level_paths"] = paths
            c["text"] = text
    save(BASE / "cards.json", cards_doc)
    powers_doc = json.loads((BASE / "powers.json").read_text(encoding="utf-8"))
    for p in powers_doc["powers"]:
        if p["id"] == CORVIN_6:
            p["text"] = CORVIN_6_TEXT
            p["abilities"] = [a for a in p["abilities"] if a.get("trigger") != "enemy_dies"] + [FERRYMAN_TOLL]
    save(BASE / "powers.json", powers_doc)
    print("level paths: %d new forms, %d champions branched" % (len(NEW_CARDS), len(PATHS)))


if __name__ == "__main__":
    main()
