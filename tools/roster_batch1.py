"""Roster batch 1 source: adds four original champions to content/base (already applied in 0.11; kept as a reference for future batches)."""
import json, sys

B = "content/base/"

def unit(id, name, cost, p, h, text="", kw=(), abilities=(), **extra):
    c = {"id": "base:" + id, "name": name, "type": "unit", "cost": cost, "power": p, "health": h,
         "keywords": list(kw), "abilities": list(abilities)}
    if text:
        c["text"] = text
    c.update(extra)
    return c

def spell(id, name, cost, speed, text, effects, target=None, **extra):
    c = {"id": "base:" + id, "name": name, "type": "spell", "cost": cost, "speed": speed, "text": text, "effects": effects}
    if target:
        c["target"] = target
    c.update(extra)
    return c

def ab(trigger, effects, conditions=None, restriction=None):
    a = {"trigger": trigger, "effects": effects}
    if conditions:
        a["conditions"] = conditions
    if restriction:
        a["restriction"] = restriction
    return a

def power(id, name, text, abilities, rarity="legendary", **extra):
    p = {"id": "base:" + id, "name": name, "rarity": rarity, "text": text, "abilities": abilities}
    p.update(extra)
    return p

CARDS, POWERS, RELICS, DECKS, CHAMPS, CONSTS = [], [], [], [], [], []

def champion(key, name, title2, region, desc, unlock, card1, card2, starter, relic, stars, level5_card, star5_card, bonus):
    cid = "base:champ_" + key
    CARDS.extend([card1, card2])
    DECKS.append({"id": "base:starter_" + key, "name": "%s (starter)" % title2, "champion": card1["id"], "format": "starter", "cards": starter})
    relic["champion"] = cid
    RELICS.append(relic)
    for s in stars:
        s["kind"] = "star_power"
        s["champion"] = cid
        POWERS.append(s)
    CHAMPS.append({"id": cid, "name": name, "card": card1["id"], "region": region, "description": desc,
                   "starter_deck": "base:starter_" + key, "progression": "base:default_levels",
                   "signature_relic": relic["id"], "unlock": unlock,
                   "level_rewards": [
                       {"level": 5, "reward": {"cards": [level5_card]}, "text": "Add a %s to the starting deck" % next(c["name"] for c in CARDS if c["id"] == level5_card)},
                       {"level": 9, "reward": {"relics": [relic["id"]]}, "text": "Unlock the %s relic" % relic["name"]}]})
    s1, s3, s6 = stars
    nodes = [
        {"id": "s1", "name": "1 Star: " + s1["name"], "kind": "star", "star": 1, "x": 0, "y": 1, "requires": [], "cost": {"fragments": 10}, "effect": {"powers": [s1["id"]]}},
        {"id": "s2", "name": "2 Stars", "kind": "star", "star": 2, "x": 1, "y": 1, "requires": ["s1"], "cost": {"fragments": 25}, "effect": {"max_nexus": 2}},
        {"id": "s3", "name": "3 Stars: " + s3["name"], "kind": "star", "star": 3, "x": 2, "y": 1, "requires": ["s2"], "cost": {"fragments": 50, "star_crystals": 1}, "effect": {"powers": [s3["id"]]}, "replaces": "s1"},
        {"id": "s4", "name": "4 Stars", "kind": "star", "star": 4, "x": 3, "y": 1, "requires": ["s3"], "cost": {"fragments": 80, "star_crystals": 2}, "effect": {"start_gold": 10}},
        {"id": "s5", "name": "5 Stars", "kind": "star", "star": 5, "x": 4, "y": 1, "requires": ["s4"], "cost": {"fragments": 120, "star_crystals": 3}, "effect": {"cards": [star5_card]}},
        {"id": "s6", "name": "6 Stars: " + s6["name"], "kind": "star", "star": 6, "x": 5, "y": 1, "requires": ["s5"], "cost": {"fragments": 200, "nova_crystals": 1}, "effect": {"powers": [s6["id"]]}},
        {"id": "b_blessing", "name": "Blessing Star", "kind": "bonus", "x": 1, "y": 0, "requires": ["s2"], "cost": {"gemstones": 40}, "effect": {"max_nexus": 2}},
        {"id": "b_bounty", "name": "Bounty Star", "kind": "bonus", "x": 2, "y": 2, "requires": ["s3"], "cost": {"gemstones": 60}, "effect": {"start_gold": 15}},
        {"id": "b_discovery", "name": "Discovery Star", "kind": "bonus", "x": 3, "y": 0, "requires": ["s4"], "cost": {"gemstones": 80}, "effect": {"heal_bonus": 2}},
        {"id": "b_wonder", "name": "Wonder Star", "kind": "bonus", "x": 4, "y": 2, "requires": ["s5"], "cost": {"gemstones": 100}, "effect": {"powers": [bonus]}},
        {"id": "b_legends", "name": "Legend Star", "kind": "bonus", "x": 5, "y": 0, "requires": ["s6"], "cost": {"gemstones": 150}, "effect": {"max_nexus": 3}},
    ]
    CONSTS.append({"id": "base:const_" + key, "name": title2 + " Path", "champion": cid, "default": True, "nodes": nodes})

# ---------- Ysolde, Rime Oracle (Frostmere): frostbite, landmarks with countdowns, frozen thralls ----------
CARDS.extend([
    unit("rime_thrall", "Rime Thrall", 1, 0, 3, "Round Start: Grant me +1|+0.", kw=["tough"],
         abilities=[ab("round_start", [{"op": "buff", "target": "self", "power": 1, "health": 0, "duration": "permanent"}])]),
    {"id": "base:frost_obelisk", "name": "Frost Obelisk", "type": "landmark", "cost": 2, "countdown": 2,
     "text": "Countdown 2: Summon a Rime Thrall.", "abilities": [ab("on_countdown", [{"op": "summon", "card": "base:rime_thrall"}])]},
    spell("rime_lance", "Rime Lance", 3, "fast", "Deal 2 to an enemy and Frostbite it.",
          [{"op": "damage", "target": "chosen", "amount": 2}, {"op": "frostbite", "target": "chosen"}], "enemy_unit"),
    unit("snowbound_seer", "Snowbound Seer", 3, 2, 4, "When an allied countdown ends, draw 1. Once per round.",
         abilities=[ab("ally_countdown_completes", [{"op": "draw", "amount": 1}], restriction={"per_round": 1})]),
])
champion("ysolde", "Ysolde, Rime Oracle", "Rime Oracle", "Frostmere",
         "Freezes the strongest enemy and raises frozen thralls from her obelisks.", {},
         unit("ysolde", "Ysolde, Rime Oracle", 4, 2, 5, "Round Start: Frostbite the strongest enemy. Level up: 2 allied countdowns end.",
              abilities=[ab("round_start", [{"op": "frostbite", "target": "strongest_enemy"}])], champion=True,
              level_up={"counter": "countdowns_completed", "at_least": 2, "into": "base:ysolde_2"}),
         unit("ysolde_2", "Ysolde, Winter's Mouth", 4, 3, 6, "Round Start: Frostbite the strongest enemy and advance your landmarks 1.",
              abilities=[ab("round_start", [{"op": "frostbite", "target": "strongest_enemy"},
                                            {"op": "advance_countdown", "target": "all_ally_landmarks", "amount": 1}])],
              champion=True, token=True),
         {"base:ysolde": 2, "base:rime_thrall": 3, "base:frost_obelisk": 3, "base:rime_lance": 2, "base:snowbound_seer": 2,
          "base:chill": 3, "base:shieldbearer": 3, "base:troll": 2, "base:glacier_cairn": 2, "base:scribe": 2, "base:recruit": 1},
         power("relic_heart_of_rime", "Heart of Rime", "Ysolde only. Game Start: Create a Frost Obelisk in hand.",
               [ab("game_start", [{"op": "create", "card": "base:frost_obelisk"}])], rarity="epic"),
         [power("star_ysolde_1", "Hoarfrost I", "When an allied countdown ends, Frostbite a random enemy.",
                [ab("ally_countdown_completes", [{"op": "frostbite", "target": "random_enemy"}])]),
          power("star_ysolde_3", "Hoarfrost III", "When an allied countdown ends, Frostbite a random enemy and grant your strongest ally +1|+1.",
                [ab("ally_countdown_completes", [{"op": "frostbite", "target": "random_enemy"},
                                                 {"op": "buff", "target": "strongest_ally", "power": 1, "health": 1, "duration": "permanent"}])]),
          power("star_ysolde_6", "Endless Winter", "Round Start: Advance your landmarks 1.",
                [ab("round_start", [{"op": "advance_countdown", "target": "all_ally_landmarks", "amount": 1}])])],
         "base:snowbound_seer", "base:frost_obelisk", "base:power_deep_roots")

# ---------- Tamsin, Clockwright (Gearhaven): spells and ticking charges ----------
CARDS.extend([
    unit("gear_sprite", "Gear Sprite", 1, 1, 1, "When you cast a spell, grant me +1|+0.",
         abilities=[ab("spell_cast", [{"op": "buff", "target": "self", "power": 1, "health": 0, "duration": "permanent"}])]),
    spell("overclock", "Overclock", 1, "burst", "Grant an ally +2|+0 this round. Draw 1.",
          [{"op": "buff", "target": "chosen", "power": 2, "health": 0, "duration": "round"}, {"op": "draw", "amount": 1}], "ally_unit"),
    spell("static_burst", "Static Burst", 3, "fast", "Deal 1 to all enemies.", [{"op": "damage", "target": "all_enemies", "amount": 1}]),
    {"id": "base:tinker_bench", "name": "Tinker's Bench", "type": "landmark", "cost": 2, "countdown": 2,
     "text": "Countdown 2: Create 2 Ticking Shards in hand.", "abilities": [ab("on_countdown", [{"op": "create", "card": "base:ticking_shard", "count": 2}])]},
])
champion("tamsin", "Tamsin, Clockwright", "Clockwright", "Gearhaven",
         "Every spell she casts winds up another blast at the enemy Nexus.", {},
         unit("tamsin", "Tamsin, Clockwright", 3, 2, 3, "When you cast a spell, deal 1 to the enemy Nexus. Level up: cast 5 spells.",
              abilities=[ab("spell_cast", [{"op": "damage", "target": "enemy_nexus", "amount": 1}])], champion=True,
              level_up={"counter": "spells_cast", "at_least": 5, "into": "base:tamsin_2"}),
         unit("tamsin_2", "Tamsin, Master of Gears", 3, 3, 4, "When you cast a spell, deal 1 to the enemy Nexus and create a Ticking Shard in hand. Once per round for the Shard.",
              abilities=[ab("spell_cast", [{"op": "damage", "target": "enemy_nexus", "amount": 1}]),
                         ab("spell_cast", [{"op": "create", "card": "base:ticking_shard"}], restriction={"per_round": 1})],
              champion=True, token=True),
         {"base:tamsin": 2, "base:gear_sprite": 3, "base:overclock": 3, "base:static_burst": 2, "base:tinker_bench": 2,
          "base:spark": 3, "base:bolt": 3, "base:study": 2, "base:shardwright": 2, "base:scribe": 2, "base:recruit": 1},
         power("relic_mainspring", "Mainspring", "Tamsin only. Game Start: Gain 2 spell mana and create a Ticking Shard in hand.",
               [ab("game_start", [{"op": "gain_spell_mana", "amount": 2}, {"op": "create", "card": "base:ticking_shard"}])], rarity="epic"),
         [power("star_tamsin_1", "Wind-Up I", "Game Start: Create a Ticking Shard in hand.",
                [ab("game_start", [{"op": "create", "card": "base:ticking_shard"}])]),
          power("star_tamsin_3", "Wind-Up III", "Round Start: Create a Ticking Shard in hand.",
                [ab("round_start", [{"op": "create", "card": "base:ticking_shard"}])]),
          power("star_tamsin_6", "Clockwork Heart", "When you cast a spell, deal 1 to the enemy Nexus. Three times per round.",
                [ab("spell_cast", [{"op": "damage", "target": "enemy_nexus", "amount": 1}], restriction={"per_round": 3})])],
         "base:tinker_bench", "base:static_burst", "base:power_kindling")

# ---------- Corvin, Grave Tender (Hollowfen): allies dying, Last Breath, revival ----------
CARDS.extend([
    unit("bone_wisp", "Bone Wisp", 1, 1, 1, "Last Breath: Summon a Wisp.", kw=["last_breath"],
         abilities=[ab("on_death", [{"op": "summon", "card": "base:wisp"}])]),
    unit("lantern_keeper", "Lantern Keeper", 3, 2, 3, "When an ally dies, draw 1. Once per round.",
         abilities=[ab("ally_dies", [{"op": "draw", "amount": 1}], restriction={"per_round": 1})]),
    spell("soul_harvest", "Soul Harvest", 2, "slow", "Kill an ally. Summon 2 Wisps.",
          [{"op": "kill", "target": "chosen"}, {"op": "summon", "card": "base:wisp", "count": 2}], "ally_unit"),
    unit("fen_revenant", "Fen Revenant", 5, 4, 4, "When summoned, revive your most recently dead ally.",
         abilities=[ab("on_summon", [{"op": "revive", "count": 1}])]),
])
champion("corvin", "Corvin, Grave Tender", "Grave Tender", "Hollowfen",
         "Grows with every fallen ally and calls the dead back each round.", {"adventures_won": 1},
         unit("corvin", "Corvin, Grave Tender", 4, 3, 4, "When an ally dies, grant me +1|+0. Level up: 4 allies have died.",
              abilities=[ab("ally_dies", [{"op": "buff", "target": "self", "power": 1, "health": 0, "duration": "permanent"}])], champion=True,
              level_up={"counter": "allies_died", "at_least": 4, "into": "base:corvin_2"}),
         unit("corvin_2", "Corvin, Lord of the Fen", 4, 5, 5, "When an ally dies, grant me +1|+0. Round End: Revive your most recently dead ally.",
              abilities=[ab("ally_dies", [{"op": "buff", "target": "self", "power": 1, "health": 0, "duration": "permanent"}]),
                         ab("round_end", [{"op": "revive", "count": 1}])], champion=True, token=True),
         {"base:corvin": 2, "base:bone_wisp": 3, "base:lantern_keeper": 2, "base:soul_harvest": 2, "base:fen_revenant": 2,
          "base:mourner": 3, "base:recruit": 3, "base:grave_call": 2, "base:troll": 2, "base:spark": 2, "base:horror": 2},
         power("relic_ferrymans_coin", "Ferryman's Coin", "Corvin only. When an ally dies, grant your strongest ally +1|+1. Once per round.",
               [ab("ally_dies", [{"op": "buff", "target": "strongest_ally", "power": 1, "health": 1, "duration": "permanent"}], restriction={"per_round": 1})], rarity="epic"),
         [power("star_corvin_1", "Restless Dead I", "Game Start: Summon a Bone Wisp.",
                [ab("game_start", [{"op": "summon", "card": "base:bone_wisp"}])]),
          power("star_corvin_3", "Restless Dead III", "Game Start: Summon 2 Bone Wisps.",
                [ab("game_start", [{"op": "summon", "card": "base:bone_wisp", "count": 2}])]),
          power("star_corvin_6", "Toll of the Fen", "When an ally dies, deal 1 to the enemy Nexus. Three times per round.",
                [ab("ally_dies", [{"op": "damage", "target": "enemy_nexus", "amount": 1}], restriction={"per_round": 3})])],
         "base:lantern_keeper", "base:fen_revenant", "base:power_red_harvest")

# ---------- Nerra, Tidecaller (Saltspire): elusive raiders and Nexus strikes ----------
CARDS.extend([
    unit("reef_runner", "Reef Runner", 2, 2, 1, kw=["elusive"]),
    unit("powder_imp", "Powder Imp", 1, 1, 1, "When I strike the enemy Nexus, deal 1 to the enemy Nexus.",
         abilities=[ab("on_nexus_strike", [{"op": "damage", "target": "enemy_nexus", "amount": 1}])]),
    spell("broadside", "Broadside", 3, "fast", "Deal 2 to an enemy and 1 to the enemy Nexus.",
          [{"op": "damage", "target": "chosen", "amount": 2}, {"op": "damage", "target": "enemy_nexus", "amount": 1}], "enemy_unit"),
    spell("riptide", "Riptide", 2, "burst", "Grant an ally +1|+0 and Elusive this round.",
          [{"op": "buff", "target": "chosen", "power": 1, "health": 0, "duration": "round"},
           {"op": "grant_keyword", "target": "chosen", "keyword": "elusive", "duration": "round"}], "ally_unit"),
])
champion("nerra", "Nerra, Tidecaller", "Tidecaller", "Saltspire",
         "Slips past blockers and turns every hit on the enemy Nexus into another raid.", {"adventures_won": 1},
         unit("nerra", "Nerra, Tidecaller", 3, 3, 3, "When an ally strikes the enemy Nexus, grant me +1|+0. Level up: allies strike the enemy Nexus 3 times.",
              kw=["elusive"], abilities=[ab("ally_strikes_nexus", [{"op": "buff", "target": "self", "power": 1, "health": 0, "duration": "permanent"}],
                                         conditions=[{"type": "event_is_other"}])], champion=True,
              level_up={"counter": "nexus_strikes", "at_least": 3, "into": "base:nerra_2"}),
         unit("nerra_2", "Nerra, Storm Admiral", 3, 4, 3, "When I strike the enemy Nexus, Rally. Once per round.",
              kw=["elusive", "quick_attack"], abilities=[ab("on_nexus_strike", [{"op": "rally"}], restriction={"per_round": 1})],
              champion=True, token=True),
         {"base:nerra": 2, "base:reef_runner": 3, "base:powder_imp": 3, "base:broadside": 2, "base:riptide": 3,
          "base:skirmisher": 3, "base:moth": 2, "base:ranger": 2, "base:bolt": 2, "base:recruit": 3},
         power("relic_tidebell", "Tidebell", "Nerra only. When an ally strikes the enemy Nexus, draw 1. Once per round.",
               [ab("ally_strikes_nexus", [{"op": "draw", "amount": 1}], restriction={"per_round": 1})], rarity="epic"),
         [power("star_nerra_1", "Undertow I", "When an ally strikes the enemy Nexus, deal 1 to the enemy Nexus. Once per round.",
                [ab("ally_strikes_nexus", [{"op": "damage", "target": "enemy_nexus", "amount": 1}], restriction={"per_round": 1})]),
          power("star_nerra_3", "Undertow III", "When an ally strikes the enemy Nexus, deal 1 to the enemy Nexus. Three times per round.",
                [ab("ally_strikes_nexus", [{"op": "damage", "target": "enemy_nexus", "amount": 1}], restriction={"per_round": 3})]),
          power("star_nerra_6", "High Tide", "When an ally attacks, grant it +1|+0 this round.",
                [ab("ally_attacks", [{"op": "buff", "target": "event_unit", "power": 1, "health": 0, "duration": "round"}])])],
         "base:powder_imp", "base:riptide", "base:power_war_banner")

# ---------- write ----------
def add(kind, entries):
    path = B + kind + ".json"
    doc = json.load(open(path))
    have = {e["id"] for e in doc[kind]}
    new = [e for e in entries if e["id"] not in have]
    doc[kind].extend(new)
    json.dump(doc, open(path, "w"), indent=2, ensure_ascii=False)
    open(path, "a").write("\n")
    print(kind, "+", len(new))

add("cards", CARDS)
add("powers", POWERS)
add("relics", RELICS)
add("decks", DECKS)
add("champions", CHAMPS)
add("constellations", CONSTS)
adv = json.load(open(B + "adventures.json"))
for a in adv["adventures"]:
    for c in CHAMPS:
        if c["id"] not in a["champions"]:
            a["champions"].append(c["id"])
    pool = a["pools"]["cards"]
    for cid in ["base:rime_lance", "base:snowbound_seer", "base:gear_sprite", "base:static_burst", "base:lantern_keeper",
                "base:bone_wisp", "base:reef_runner", "base:broadside"]:
        if cid not in pool:
            pool.append(cid)
json.dump(adv, open(B + "adventures.json", "w"), indent=2, ensure_ascii=False)
open(B + "adventures.json", "a").write("\n")
