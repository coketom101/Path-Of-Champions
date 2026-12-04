"""Adventures 2-5 and two Nightmare adventures (0.17). Original names and bosses; enemies use the roster's starter
decks plus boss powers. Kept as a reference; the JSON wins after tuning."""
import json, copy

B = "content/base/"

def ab(trigger, effects, conditions=None, restriction=None):
    a = {"trigger": trigger, "effects": effects}
    if conditions:
        a["conditions"] = conditions
    if restriction:
        a["restriction"] = restriction
    return a

def power(id, name, text, abilities, rarity="epic"):
    return {"id": "base:" + id, "name": name, "rarity": rarity, "text": text, "abilities": abilities}

def perm(target, p, h):
    return {"op": "buff", "target": target, "power": p, "health": h, "duration": "permanent"}

POWERS = [
    power("boss_rime_matron", "Matron's Chill", "Boss power. Round Start from round 3: Summon a Rime Thrall. At half Nexus health: Frostbite all enemies and summon two Rime Thralls.",
          [ab("round_start", [{"op": "summon", "card": "base:rime_thrall"}], conditions=[{"type": "round_at_least", "value": 3}]),
           ab("nexus_half", [{"op": "frostbite", "target": "all_enemies"}, {"op": "summon", "card": "base:rime_thrall", "count": 2}])]),
    power("boss_brass_foreman", "Foreman's Shift", "Boss power. Round Start: Grant your strongest ally +1|+1. At half Nexus health: Summon two Gear Sprites and heal your Nexus 6.",
          [ab("round_start", [perm("strongest_ally", 1, 1)]),
           ab("nexus_half", [{"op": "summon", "card": "base:gear_sprite", "count": 2}, {"op": "heal", "target": "own_nexus", "amount": 6}])]),
    power("boss_hollow_king", "Crown of Hollows", "Boss power. Round Start: Revive your most recently dead ally. At half Nexus health: Grant all enemies Corrupted.",
          [ab("round_start", [{"op": "revive", "count": 1}]),
           ab("nexus_half", [{"op": "grant_keyword", "target": "all_enemies", "keyword": "corrupted"}])]),
    power("boss_ash_tyrant", "Tyrant's Mantle", "Boss power. Your units are Titanic. At half Nexus health: Summon a Reedback Colossus and grant all allies +2|+0.",
          [ab("ally_summoned", [{"op": "grant_keyword", "target": "event_unit", "keyword": "titanic"}]),
           ab("nexus_half", [{"op": "summon", "card": "base:reedback_colossus"}, perm("all_allies", 2, 0)])], "legendary"),
    power("boss_gatekeeper", "Gatekeeper's Toll", "Miniboss power. Round Start: Deal 1 to the enemy Nexus.",
          [ab("round_start", [{"op": "damage", "target": "enemy_nexus", "amount": 1}])], "rare"),
    power("nightmare_vigor", "Nightmare: Vigor", "Nightmare. When an ally is summoned, grant it +1|+1.",
          [ab("ally_summoned", [perm("event_unit", 1, 1)])], "legendary"),
    power("nightmare_dread", "Nightmare: Dread", "Nightmare. Round Start from round 6: Deal 1 to the enemy Nexus.",
          [ab("round_start", [{"op": "damage", "target": "enemy_nexus", "amount": 1}], conditions=[{"type": "round_at_least", "value": 6}])], "legendary"),
]

def foe(deck, nexus, personality="midrange", powers=(), **extra):
    e = {"deck": "base:" + deck, "nexus": nexus, "powers": ["base:" + p for p in powers], "personality": personality}
    e.update(extra)
    return e

SHRINE = {"text": "A cracked shrine hums with old power.", "options": [
    {"label": "Bleed on the altar (lose 3 Nexus health, choose a power)", "cost": {"nexus": 3}, "reward": {"choose": "power"}},
    {"label": "Leave an offering (pay 20 gold, heal 6)", "cost": {"gold": 20}, "reward": {"heal": 6}},
    {"label": "Search the ruins (gain 15 gold)", "reward": {"gold": 15}}]}

def event(text, options):
    return {"text": text, "options": options}

# Columns of stops: each stop is (id, type, name, extra). Links: every stop in a column goes to the stops listed in `links`
# (default: every stop in the next column).
def build(columns, links=None):
    links = links or {}
    nodes = []
    for x, col in enumerate(columns):
        nxt = [s[0] for s in columns[x + 1]] if x + 1 < len(columns) else []
        rows = len(col)
        for i, (sid, typ, name, extra) in enumerate(col):
            y = 1 if rows == 1 else (i * 2 if rows == 2 else i)
            n = {"id": sid, "type": typ, "name": name, "x": x, "y": y, "next": links.get(sid, nxt)}
            n.update(extra)
            nodes.append(n)
    return nodes

ADVS = []
base_adv = json.load(open(B + "adventures.json"))["adventures"][0]
CHAMPS = list(base_adv["champions"])
POOLS = copy.deepcopy(base_adv["pools"])
PRICES = dict(base_adv["prices"])

def adventure(id, name, difficulty, region, description, columns, links, xp, unlock=None, **extra):
    a = {"id": "base:" + id, "name": name, "difficulty": difficulty, "region": region, "description": description,
         "champions": CHAMPS, "start": {"nexus": 20, "gold": 0, "nodes": [s[0] for s in columns[0]]},
         "healer_amount": 8, "prices": PRICES, "power_weights": {"common": 5, "rare": 3, "epic": 2}, "pools": POOLS,
         "nodes": build(columns, links), "xp": xp}
    if unlock:
        a["unlock"] = unlock
    a.update(extra)
    ADVS.append(a)
    return a

# ---------- 2. Frostmere Crossing ----------
adventure("adv_frostmere", "Frostmere Crossing", 2, "Frostmere",
    "Cross the frozen lake to the Rime Matron's hall. Eight stops, two elites and a boss who calls the cold.",
    [[("a1", "encounter", "Lost Patrol", {"enemy": foe("deck_hollow", 10), "reward": {"gold": 10, "choose": "card"}})],
     [("b1", "card", "Fisher's Cache", {}), ("b2", "event", "Frozen Shrine", {"event": SHRINE})],
     [("c1", "encounter", "Saltspire Raiders", {"enemy": foe("starter_nerra", 12, "aggressive"), "reward": {"gold": 15, "choose": "card"}}),
      ("c2", "elite", "Steppe Warband", {"enemy": foe("starter_grask", 14, "aggressive", ["power_thick_hide"]), "reward": {"gold": 25, "choose": "power"}})],
     [("d1", "shop", "Ice Market", {"shop": {"cards": 3, "powers": 1}})],
     [("e1", "healer", "Hot Spring", {"heal": 8}), ("e2", "encounter", "Grave Tenders", {"enemy": foe("starter_corvin", 13), "reward": {"gold": 20, "choose": "item"}}),
      ("e3", "relic", "Sunken Reliquary", {})],
     [("f1", "elite", "The Last Watch", {"enemy": foe("starter_rhoswen", 15, "midrange"), "reward": {"gold": 30, "choose": "relic"},
                                            "description": "Elite: the old wall guard will not fall easily."}),
      ("f2", "encounter", "Frozen Monks", {"enemy": foe("starter_kaito", 12), "reward": {"gold": 20, "choose": "card"}})],
     [("g1", "healer", "Matron's Gate", {"heal": 10})],
     [("h1", "boss", "The Rime Matron", {"enemy": foe("starter_ysolde", 22, "control", ["boss_rime_matron"],
                                          items=[{"card": "base:rime_thrall", "item": "base:item_padded_vest"}]),
                                          "reward": {"gold": 50, "choose": "relic"},
                                          "description": "Boss: summons a Rime Thrall every round. At half health she freezes your board and calls a Colossus."})]],
    {"a1": ["b1", "b2"], "b1": ["c1"], "b2": ["c1", "c2"], "e1": ["f1", "f2"], "e2": ["f1", "f2"], "e3": ["f2"]},
    {"per_win": 50, "completion": 400})

# ---------- 3. Gearhaven Undercity ----------
adventure("adv_undercity", "Gearhaven Undercity", 3, "Gearhaven",
    "Below the clock city the Brass Foreman keeps the machines running at any cost. Nine stops with a mid-run miniboss.",
    [[("a1", "encounter", "Loose Gears", {"enemy": foe("starter_tamsin", 11), "reward": {"gold": 10, "choose": "card"}}),
      ("a2", "encounter", "Vat Leak", {"enemy": foe("starter_specimen_v", 11), "reward": {"gold": 10, "choose": "card"}})],
     [("b1", "item", "Tinker's Bench", {}), ("b2", "event", "Steam Vent", {"event": event("A broken valve spits scalding steam over a locked chest.", [
         {"label": "Force the chest (lose 4 Nexus health, gain 40 gold)", "cost": {"nexus": 4}, "reward": {"gold": 40}},
         {"label": "Fix the valve (pay 15 gold, choose an item)", "cost": {"gold": 15}, "reward": {"choose": "item"}},
         {"label": "Walk on", "reward": {}}])})],
     [("c1", "elite", "Forge Hall", {"enemy": foe("starter_hessa", 15, "midrange"), "reward": {"gold": 25, "choose": "power"}}),
      ("c2", "encounter", "Clockwork Patrol", {"enemy": foe("starter_tamsin", 12), "reward": {"gold": 15, "choose": "card"}})],
     [("d1", "shop", "Scrap Bazaar", {"shop": {"cards": 4, "powers": 1}}), ("d2", "power", "Overclock", {})],
     [("e1", "boss", "The Gatekeeper", {"enemy": foe("starter_lio", 16, "combo", ["boss_gatekeeper"]), "reward": {"gold": 30, "choose": "relic"},
                                         "description": "Miniboss: chips at your Nexus every round."})],
     [("f1", "healer", "Coolant Pool", {"heal": 10}), ("f2", "encounter", "Scrap Pickers", {"enemy": foe("starter_skarn", 14, "aggressive"), "reward": {"gold": 20, "choose": "card"}})],
     [("g1", "gold", "Payroll Office", {"reward": {"gold": 35}})],
     [("h1", "boss", "The Brass Foreman", {"enemy": foe("starter_tamsin", 24, "midrange", ["boss_brass_foreman"]),
                                            "reward": {"gold": 60, "choose": "relic"},
                                            "description": "Boss: strengthens his best machine every round, and calls in repairs at half health."})]],
    {}, {"per_win": 60, "completion": 500}, {"adventures_won": 1})

# ---------- 4. The Rift Below ----------
adventure("adv_rift_below", "The Rift Below", 4, "The Rift",
    "The Hollow King rules the dead under the Rift and will not let them rest. Ten stops; the dead come back.",
    [[("a1", "encounter", "Restless Dead", {"enemy": foe("starter_corvin", 12), "reward": {"gold": 12, "choose": "card"}})],
     [("b1", "card", "Bone Library", {}), ("b2", "encounter", "Rift Touched", {"enemy": foe("starter_velzhar", 12), "reward": {"gold": 15, "choose": "item"}})],
     [("c1", "event", "Whispering Pit", {"event": event("Voices in the dark offer power for blood.", [
         {"label": "Listen (lose 5 Nexus health, choose a power)", "cost": {"nexus": 5}, "reward": {"choose": "power"}},
         {"label": "Pay them off (pay 25 gold, heal 8)", "cost": {"gold": 25}, "reward": {"heal": 8}},
         {"label": "Seal the pit (gain 10 gold)", "reward": {"gold": 10}}])})],
     [("d1", "elite", "Feeding Grounds", {"enemy": foe("starter_gorm", 16, "aggressive", ["power_thick_hide"]), "reward": {"gold": 30, "choose": "power"}}),
      ("d2", "shop", "Ghost Market", {"shop": {"cards": 3, "powers": 1}})],
     [("e1", "healer", "Lantern Shrine", {"heal": 10})],
     [("f1", "boss", "The Seer Below", {"enemy": foe("starter_mirela", 18, "control", ["boss_gatekeeper"]), "reward": {"gold": 30, "choose": "relic"},
                                         "description": "Miniboss: sees your plays coming."})],
     [("g1", "encounter", "Rift Legion", {"enemy": foe("starter_sorvane", 16), "reward": {"gold": 20, "choose": "card"}}),
      ("g2", "relic", "Fallen Knight's Grave", {})],
     [("h1", "shop", "Last Stall", {"shop": {"cards": 3, "powers": 2}}), ("h2", "healer", "Still Water", {"heal": 12})],
     [("i1", "boss", "The Hollow King", {"enemy": foe("starter_velzhar", 26, "control", ["boss_hollow_king"], gems=3,
                                         board=["base:bone_wisp"]),
                                         "reward": {"gold": 70, "choose": "relic"},
                                         "description": "Boss: revives his dead every round and corrupts your army at half health."})]],
    {}, {"per_win": 70, "completion": 600}, {"adventures_won": 2})

# ---------- 5. Crown of Ash ----------
adventure("adv_crown_of_ash", "Crown of Ash", 5, "Ashfall Keep",
    "Storm the Ash Tyrant's keep. Eleven stops, two minibosses and a Titanic final boss.",
    [[("a1", "encounter", "Outer Wall", {"enemy": foe("starter_varek", 13, "aggressive"), "reward": {"gold": 12, "choose": "card"}}),
      ("a2", "encounter", "Siege Camp", {"enemy": foe("starter_tova", 13, "aggressive"), "reward": {"gold": 12, "choose": "card"}})],
     [("b1", "power", "War Council", {})],
     [("c1", "boss", "The Duelist of Ash", {"enemy": foe("starter_varek", 18, "aggressive"), "reward": {"gold": 30, "choose": "relic"},
                                             "description": "Miniboss: a champion duelist and his banner."})],
     [("d1", "shop", "Keep Armoury", {"shop": {"cards": 4, "powers": 1}}), ("d2", "item", "Smithy", {})],
     [("e1", "elite", "Dominion Guard", {"enemy": foe("starter_sorvane", 18, "midrange", ["power_thick_hide"]), "reward": {"gold": 30, "choose": "power"}}),
      ("e2", "event", "Throne Room Door", {"event": SHRINE})],
     [("f1", "healer", "Field Hospital", {"heal": 12})],
     [("g1", "boss", "The Feast Lord", {"enemy": foe("starter_gorm", 22, "aggressive", ["boss_gatekeeper"]), "reward": {"gold": 40, "choose": "relic"},
                                         "description": "Miniboss: eats his own army to grow."})],
     [("h1", "card", "Treasury", {}), ("h2", "encounter", "Royal Guard", {"enemy": foe("starter_rhoswen", 18, "defensive"), "reward": {"gold": 25, "choose": "item"}})],
     [("i1", "shop", "Black Market", {"shop": {"cards": 3, "powers": 2}})],
     [("j1", "healer", "Last Rest", {"heal": 15})],
     [("k1", "boss", "The Ash Tyrant", {"enemy": foe("starter_grask", 30, "midrange", ["boss_ash_tyrant"], gems=4,
                                         items=[{"card": "base:grask", "item": "base:item_champions_crest"}]),
                                         "reward": {"gold": 100, "choose": "relic"},
                                         "description": "Final boss: every unit he summons is Titanic. At half health a Colossus joins him."})]],
    {}, {"per_win": 80, "completion": 700}, {"adventures_won": 3})

# ---------- tuning ----------
# Enemy Nexus by stop kind, and normal battles leave the enemy champion out of its deck, so early stops stay winnable.
DECKS = {d["id"]: d for d in json.load(open(B + "decks.json"))["decks"]}
CARDS = {c["id"]: c for c in json.load(open(B + "cards.json"))["cards"]}

def tune(adv):
    k = adv["difficulty"]
    for n in adv["nodes"]:
        e = n.get("enemy")
        if not e:
            continue
        if n["type"] == "encounter":
            e["nexus"] = 5 + k
            deck = DECKS[e.pop("deck")]["cards"]
            e["cards"] = [cid for cid, count in deck.items() for _ in range(count) if not CARDS[cid].get("champion")]
        elif n["type"] == "elite":
            e["nexus"] = 6 + k
            deck = DECKS[e.pop("deck")]["cards"]
            e["cards"] = [cid for cid, count in deck.items() for _ in range(count) if not CARDS[cid].get("champion")]
        elif n["next"]:
            e["nexus"] = 8 + k
        else:
            e["nexus"] = 10 + 2 * k

for adv in ADVS:
    tune(adv)

# ---------- Nightmares ----------
nm1 = copy.deepcopy(base_adv)
nm1.update({"id": "base:adv_nightmare_ashen_road", "name": "Nightmare: The Ashen Road", "difficulty": 8, "nightmare": True,
            "region": "Placeholder: Crimson Reach",
            "description": "The first road, twisted. Enemies have +4 Nexus, every enemy unit arrives with +1|+1, and from round 6 the dark bites your Nexus.",
            "unlock": {"completed": ["base:adv_ashen_road"], "adventures_won": 3},
            "mutators": {"enemy_powers": ["base:nightmare_vigor", "base:nightmare_dread"], "enemy_nexus": 4},
            "xp": {"per_win": 100, "completion": 1000}})
ADVS.append(nm1)
nm2 = copy.deepcopy(next(a for a in ADVS if a["id"] == "base:adv_crown_of_ash"))
nm2.update({"id": "base:adv_nightmare_crown", "name": "Nightmare: Crown of Ash", "difficulty": 10, "nightmare": True,
            "description": "The keep at full strength. Enemies have +6 Nexus, +1|+1 on every unit and Whetstones on their recruits; the dark bites from round 6.",
            "unlock": {"completed": ["base:adv_crown_of_ash"]},
            "mutators": {"enemy_powers": ["base:nightmare_vigor", "base:nightmare_dread"], "enemy_nexus": 6,
                         "enemy_items": [{"card": "base:recruit", "item": "base:item_whetstone"}]},
            "xp": {"per_win": 140, "completion": 1500}})
ADVS.append(nm2)

def add(kind, entries):
    path = B + kind + ".json"
    doc = json.load(open(path))
    have = {e["id"] for e in doc[kind]}
    new = [e for e in entries if e["id"] not in have]
    doc[kind].extend(new)
    json.dump(doc, open(path, "w"), indent=2, ensure_ascii=False)
    open(path, "a").write("\n")
    print(kind, "+", len(new))

ARTS = {"adv_frostmere": ("snowflake", 205), "adv_undercity": ("gear", 175), "adv_rift_below": ("eye", 265),
        "adv_crown_of_ash": ("crown", 20), "adv_nightmare_ashen_road": ("skull", 350), "adv_nightmare_crown": ("skull", 330)}
for a in ADVS:
    m, h = ARTS[a["id"].split(":")[1]]
    a["art"] = {"motif": m, "hue": h}

if __name__ == "__main__":
    add("powers", POWERS)
    add("adventures", ADVS)
