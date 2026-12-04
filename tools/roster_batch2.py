"""Roster batch 2 source: seven original champions built from Thomas's concepts (original names, text and art; applied in 0.12, kept as a reference; stats were tuned in the JSON afterwards, so the JSON wins)."""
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

def counter(name, amount=1):
    return {"op": "add_counter", "counter": name, "amount": amount}

def perm(target, p, h):
    return {"op": "buff", "target": target, "power": p, "health": h, "duration": "permanent"}

# ---------- Kaito, Wandering Fist (Skyreach): Ascension builds through four forms, healing ----------
CARDS.extend([
    unit("sky_monk", "Sky Monk", 2, 2, 2, "Round Start: Add 1 Ascension.",
         abilities=[ab("round_start", [counter("ascension")])]),
    spell("spirit_bean", "Spirit Bean", 1, "burst", "Heal an ally 3 and add 1 Ascension.",
          [{"op": "heal", "target": "chosen", "amount": 3}, counter("ascension")], "ally_unit"),
    spell("ki_burst", "Ki Burst", 2, "fast", "Deal 2 to an enemy. Add 1 Ascension.",
          [{"op": "damage", "target": "chosen", "amount": 2}, counter("ascension")], "enemy_unit"),
    {"id": "base:summit_dojo", "name": "Summit Dojo", "type": "landmark", "cost": 2, "countdown": 2,
     "text": "Countdown 2: Add 2 Ascension and grant your strongest ally +1|+1.",
     "abilities": [ab("on_countdown", [counter("ascension", 2), perm("strongest_ally", 1, 1)])]},
    unit("kaito_3", "Kaito, Golden Aura", 3, 5, 5,
         "Round Start: Add 1 Ascension. When I strike, add 1 Ascension and deal 1 to all enemies. Level up: 10 Ascension.",
         kw=["quick_attack"],
         abilities=[ab("round_start", [counter("ascension")]),
                    ab("on_strike", [counter("ascension"), {"op": "damage", "target": "all_enemies", "amount": 1}])],
         champion=True, token=True, level_up={"counter": "ascension", "at_least": 10, "into": "base:kaito_4"}),
    unit("kaito_4", "Kaito, Limitless", 3, 7, 7,
         "Round Start: Heal your Nexus 2 and grant your allies +1|+1. When I strike the enemy Nexus, deal 2 to it.",
         kw=["quick_attack", "overwhelm"],
         abilities=[ab("round_start", [{"op": "heal", "target": "own_nexus", "amount": 2}, perm("all_allies", 1, 1)]),
                    ab("on_nexus_strike", [{"op": "damage", "target": "enemy_nexus", "amount": 2}])],
         champion=True, token=True),
])
champion("kaito", "Kaito, Wandering Fist", "Wandering Fist", "Skyreach",
         "Trains every round, climbing through four forms as his Ascension grows, and heals as he goes.", {},
         unit("kaito", "Kaito, Wandering Fist", 3, 3, 3,
              "Round Start: Add 1 Ascension. When I strike, add 1 Ascension. Level up: 3 Ascension.",
              abilities=[ab("round_start", [counter("ascension")]), ab("on_strike", [counter("ascension")])],
              champion=True, level_up={"counter": "ascension", "at_least": 3, "into": "base:kaito_2"}),
         unit("kaito_2", "Kaito, Risen Spirit", 3, 4, 4,
              "Round Start: Add 1 Ascension and heal me 2. When I strike, add 1 Ascension. Level up: 6 Ascension.",
              abilities=[ab("round_start", [counter("ascension"), {"op": "heal", "target": "self", "amount": 2}]),
                         ab("on_strike", [counter("ascension")])],
              champion=True, token=True, level_up={"counter": "ascension", "at_least": 6, "into": "base:kaito_3"}),
         {"base:kaito": 2, "base:sky_monk": 3, "base:spirit_bean": 3, "base:ki_burst": 3, "base:summit_dojo": 2,
          "base:duelist": 3, "base:skirmisher": 2, "base:scribe": 2, "base:ward": 2, "base:leech": 2, "base:recruit": 1},
         power("relic_lotus_band", "Lotus Band", "Kaito only. Game Start: Add 2 Ascension.",
               [ab("game_start", [counter("ascension", 2)])], rarity="epic"),
         [power("star_kaito_1", "Inner Calm I", "Round Start: Heal your Nexus 1.",
                [ab("round_start", [{"op": "heal", "target": "own_nexus", "amount": 1}])]),
          power("star_kaito_3", "Inner Calm III", "Round Start: Heal your Nexus 1 and add 1 Ascension.",
                [ab("round_start", [{"op": "heal", "target": "own_nexus", "amount": 1}, counter("ascension")])]),
          power("star_kaito_6", "Rival's Fire", "When your champion levels up, grant your champions +1|+1.",
                [ab("champion_levels_up", [perm("ally_champions", 1, 1)])])],
         "base:summit_dojo", "base:spirit_bean", "base:power_quick_study")

# ---------- Varek, Prince of Ash (Ashen Throne): Challenger duels and Pride ----------
CARDS.extend([
    unit("throne_guard", "Throne Guard", 2, 2, 3, kw=["challenger"]),
    spell("prideful_strike", "Prideful Strike", 2, "burst", "Grant an ally +2|+1 this round. Add 1 Pride.",
          [{"op": "buff", "target": "chosen", "power": 2, "health": 1, "duration": "round"}, counter("pride")], "ally_unit"),
    spell("rivals_call", "Rival's Call", 1, "fast", "Grant an ally Challenger this round. Draw 1.",
          [{"op": "grant_keyword", "target": "chosen", "keyword": "challenger", "duration": "round"}, {"op": "draw", "amount": 1}], "ally_unit"),
    spell("ashen_lance", "Ashen Lance", 5, "slow", "Deal 5 to an enemy and 2 to the enemy Nexus.",
          [{"op": "damage", "target": "chosen", "amount": 5}, {"op": "damage", "target": "enemy_nexus", "amount": 2}], "enemy_unit"),
])
champion("varek", "Varek, Prince of Ash", "Prince of Ash", "Ashen Throne",
         "A proud duelist who picks his fights. Every attack and kill feeds his Pride.", {"adventures_won": 1},
         unit("varek", "Varek, Prince of Ash", 4, 4, 3,
              "When I attack, add 1 Pride. When I kill a unit, add 2 Pride. Level up: 5 Pride.",
              kw=["challenger"],
              abilities=[ab("on_attack", [counter("pride")]), ab("on_kill", [counter("pride", 2)])],
              champion=True, level_up={"counter": "pride", "at_least": 5, "into": "base:varek_2"}),
         unit("varek_2", "Varek, Unbowed", 4, 6, 4,
              "When I attack, grant me +1|+0. When I kill a unit, deal 2 to the enemy Nexus.",
              kw=["challenger", "quick_attack"],
              abilities=[ab("on_attack", [perm("self", 1, 0)]), ab("on_kill", [{"op": "damage", "target": "enemy_nexus", "amount": 2}])],
              champion=True, token=True),
         {"base:varek": 2, "base:throne_guard": 3, "base:prideful_strike": 3, "base:rivals_call": 3, "base:ashen_lance": 1,
          "base:duelist": 3, "base:skirmisher": 2, "base:brute": 2, "base:bolt": 2, "base:iron_edge": 2, "base:recruit": 2},
         power("relic_ember_crown", "Ember Crown", "Varek only. When an ally attacks, add 1 Pride. Once per round.",
               [ab("ally_attacks", [counter("pride")], restriction={"per_round": 1})], rarity="epic"),
         [power("star_varek_1", "Royal Blood I", "Round Start: Grant your champions +1|+0 this round.",
                [ab("round_start", [{"op": "buff", "target": "ally_champions", "power": 1, "health": 0, "duration": "round"}])]),
          power("star_varek_3", "Royal Blood III", "Round Start: Grant your champions +2|+0 this round.",
                [ab("round_start", [{"op": "buff", "target": "ally_champions", "power": 2, "health": 0, "duration": "round"}])]),
          power("star_varek_6", "Never Second", "When an ally kills a unit, add 1 Pride and grant your champions +1|+0.",
                [ab("ally_kills", [counter("pride"), perm("ally_champions", 1, 0)])])],
         "base:rivals_call", "base:ashen_lance", "base:power_vanguard")

# ---------- Gorm the Devourer (Sweetmire): Morsels feed your champions ----------
CARDS.extend([
    unit("morsel", "Morsel", 0, 0, 1, "Round End: If you have a champion, grant your champions +1|+1, add 1 Morsel Eaten and kill me.",
         subtypes=["morsel"], token=True,
         abilities=[ab("round_end", [perm("ally_champions", 1, 1), counter("morsels_eaten"), {"op": "kill", "target": "self"}],
                       conditions=[{"type": "champion_on_board"}])]),
    unit("sugar_imp", "Sugar Imp", 1, 1, 1, "Last Breath: Summon a Morsel.", kw=["last_breath"],
         abilities=[ab("on_death", [{"op": "summon", "card": "base:morsel"}])]),
    unit("gluttonous_grub", "Gluttonous Grub", 3, 2, 3, "When summoned, summon a Morsel.",
         abilities=[ab("on_summon", [{"op": "summon", "card": "base:morsel"}])]),
    spell("feast", "Feast", 3, "slow", "Grant your champions an ally's Power and Health, then kill that ally. Add 1 Morsel Eaten.",
          [{"op": "buff", "target": "ally_champions", "power": {"stat": "power", "of": "chosen"}, "health": {"stat": "health", "of": "chosen"}, "duration": "permanent"},
           {"op": "kill", "target": "chosen"}, counter("morsels_eaten")], "ally_unit"),
    {"id": "base:candied_pantry", "name": "Candied Pantry", "type": "landmark", "cost": 2, "countdown": 2,
     "text": "Countdown 2: Summon 2 Morsels.", "abilities": [ab("on_countdown", [{"op": "summon", "card": "base:morsel", "count": 2}])]},
])
champion("gorm", "Gorm the Devourer", "Devourer", "Sweetmire",
         "Turns small allies into Morsels and eats them to grow ever larger.", {"adventures_won": 1},
         unit("gorm", "Gorm the Devourer", 4, 3, 5, "Round Start: Summon a Morsel. Level up: 3 Morsels eaten.",
              abilities=[ab("round_start", [{"op": "summon", "card": "base:morsel"}])],
              champion=True, level_up={"counter": "morsels_eaten", "at_least": 3, "into": "base:gorm_2"}),
         unit("gorm_2", "Gorm, Endless Maw", 4, 5, 7, "Round Start: Summon 2 Morsels. When I kill a unit, heal your Nexus 2.",
              kw=["regeneration"],
              abilities=[ab("round_start", [{"op": "summon", "card": "base:morsel", "count": 2}]),
                         ab("on_kill", [{"op": "heal", "target": "own_nexus", "amount": 2}])],
              champion=True, token=True),
         {"base:gorm": 2, "base:sugar_imp": 3, "base:gluttonous_grub": 3, "base:feast": 2, "base:candied_pantry": 2,
          "base:shieldbearer": 3, "base:troll": 2, "base:leech": 2, "base:mourner": 2, "base:study": 2, "base:recruit": 2},
         power("relic_sweet_tooth", "Sweet Tooth", "Gorm only. Game Start: Summon 2 Morsels.",
               [ab("game_start", [{"op": "summon", "card": "base:morsel", "count": 2}])], rarity="epic"),
         [power("star_gorm_1", "Second Helping I", "Game Start: Summon a Morsel.",
                [ab("game_start", [{"op": "summon", "card": "base:morsel"}])]),
          power("star_gorm_3", "Second Helping III", "Round Start: Summon a Morsel.",
                [ab("round_start", [{"op": "summon", "card": "base:morsel"}])]),
          power("star_gorm_6", "Bottomless", "When an allied Morsel dies, heal your Nexus 1 and deal 1 to the enemy Nexus.",
                [ab("ally_dies", [{"op": "heal", "target": "own_nexus", "amount": 1}, {"op": "damage", "target": "enemy_nexus", "amount": 1}],
                    conditions=[{"type": "event_card_subtype", "subtype": "morsel"}])])],
         "base:gluttonous_grub", "base:feast", "base:power_thick_hide")

# ---------- Empress Sorvane (Iron Dominion): Legion Soldiers are spent for power ----------
CARDS.extend([
    unit("legion_soldier", "Legion Soldier", 1, 1, 1, "Last Breath: Deal 1 to the enemy Nexus.", kw=["last_breath"],
         subtypes=["soldier"], token=True, abilities=[ab("on_death", [{"op": "damage", "target": "enemy_nexus", "amount": 1}])]),
    unit("dominion_recruiter", "Dominion Recruiter", 2, 2, 2, "When summoned, summon a Legion Soldier.", subtypes=["soldier"],
         abilities=[ab("on_summon", [{"op": "summon", "card": "base:legion_soldier"}])]),
    spell("spend_the_ranks", "Spend the Ranks", 1, "burst", "Kill an ally. Draw 1.",
          [{"op": "kill", "target": "chosen"}, {"op": "draw", "amount": 1}], "ally_unit"),
    spell("legion_muster", "Legion Muster", 3, "slow", "Summon 3 Legion Soldiers.",
          [{"op": "summon", "card": "base:legion_soldier", "count": 3}]),
    {"id": "base:dominion_warship", "name": "Dominion Warship", "type": "landmark", "cost": 3, "countdown": 2,
     "text": "Countdown 2: Summon 2 Legion Soldiers and grant your allies +1|+0.",
     "abilities": [ab("on_countdown", [{"op": "summon", "card": "base:legion_soldier", "count": 2}, perm("all_allies", 1, 0)])]},
])
champion("sorvane", "Empress Sorvane", "Tyrant Empress", "Iron Dominion",
         "Commands an endless legion and spends her soldiers' lives to break the enemy.", {"adventures_won": 2},
         unit("sorvane", "Empress Sorvane", 5, 4, 5, "Round Start: Summon a Legion Soldier. Level up: 5 allies have died.",
              abilities=[ab("round_start", [{"op": "summon", "card": "base:legion_soldier"}])],
              champion=True, level_up={"counter": "allies_died", "at_least": 5, "into": "base:sorvane_2"}),
         unit("sorvane_2", "Sorvane, Tyrant Ascendant", 5, 6, 6,
              "Round Start: Summon 2 Legion Soldiers. When an allied Soldier dies, grant your champions +1|+0.",
              kw=["fearsome"],
              abilities=[ab("round_start", [{"op": "summon", "card": "base:legion_soldier", "count": 2}]),
                         ab("ally_dies", [perm("ally_champions", 1, 0)], conditions=[{"type": "event_card_subtype", "subtype": "soldier"}])],
              champion=True, token=True),
         {"base:sorvane": 2, "base:dominion_recruiter": 3, "base:spend_the_ranks": 3, "base:legion_muster": 2, "base:dominion_warship": 2,
          "base:recruit": 3, "base:mourner": 2, "base:horror": 2, "base:warcry": 2, "base:bolt": 2, "base:shieldbearer": 2},
         power("relic_tyrants_seal", "Tyrant's Seal", "Sorvane only. When an allied Soldier dies, draw 1. Once per round.",
               [ab("ally_dies", [{"op": "draw", "amount": 1}], conditions=[{"type": "event_card_subtype", "subtype": "soldier"}],
                   restriction={"per_round": 1})], rarity="epic"),
         [power("star_sorvane_1", "Conscription I", "Game Start: Summon a Legion Soldier.",
                [ab("game_start", [{"op": "summon", "card": "base:legion_soldier"}])]),
          power("star_sorvane_3", "Conscription III", "Game Start: Summon 2 Legion Soldiers.",
                [ab("game_start", [{"op": "summon", "card": "base:legion_soldier", "count": 2}])]),
          power("star_sorvane_6", "Iron Decree", "When an allied Soldier dies, deal 1 to the enemy Nexus. Three times per round.",
                [ab("ally_dies", [{"op": "damage", "target": "enemy_nexus", "amount": 1}],
                    conditions=[{"type": "event_card_subtype", "subtype": "soldier"}], restriction={"per_round": 3})])],
         "base:dominion_recruiter", "base:legion_muster", "base:power_war_banner")

# ---------- Specimen V (Vatworks): assimilates allied Constructs, three forms ----------
CARDS.extend([
    unit("lab_drone", "Lab Drone", 1, 1, 2, subtypes=["construct"]),
    unit("twin_automaton", "Twin Automaton", 3, 3, 3, "Last Breath: Summon a Lab Drone.", kw=["last_breath"], subtypes=["construct"],
         abilities=[ab("on_death", [{"op": "summon", "card": "base:lab_drone"}])]),
    spell("assimilate", "Assimilate", 2, "slow", "Kill an ally. Grant your champions +1|+1.",
          [{"op": "kill", "target": "chosen"}, perm("ally_champions", 1, 1)], "ally_unit"),
    spell("gene_splice", "Gene Splice", 1, "burst", "Grant an ally +1|+1 and Regeneration this round.",
          [{"op": "buff", "target": "chosen", "power": 1, "health": 1, "duration": "round"},
           {"op": "grant_keyword", "target": "chosen", "keyword": "regeneration", "duration": "round"}], "ally_unit"),
    {"id": "base:growth_vat", "name": "Growth Vat", "type": "landmark", "cost": 2, "countdown": 2,
     "text": "Countdown 2: Summon 2 Lab Drones.", "abilities": [ab("on_countdown", [{"op": "summon", "card": "base:lab_drone", "count": 2}])]},
    unit("specimen_v_3", "Specimen V, Perfected", 4, 7, 8,
         "Round Start: Summon a Lab Drone. When an allied Construct dies, deal 2 to the enemy Nexus.",
         kw=["regeneration", "overwhelm"],
         abilities=[ab("round_start", [{"op": "summon", "card": "base:lab_drone"}]),
                    ab("ally_dies", [{"op": "damage", "target": "enemy_nexus", "amount": 2}],
                       conditions=[{"type": "event_card_subtype", "subtype": "construct"}])],
         champion=True, token=True),
])
assim = ab("ally_dies", [perm("self", 1, 1), counter("assimilated")], conditions=[{"type": "event_card_subtype", "subtype": "construct"}])
champion("specimen_v", "Specimen V", "Specimen V", "Vatworks",
         "A grown weapon that absorbs fallen Constructs, refining itself twice toward perfection.", {"adventures_won": 2},
         unit("specimen_v", "Specimen V", 4, 3, 4,
              "When an allied Construct dies, grant me +1|+1 and add 1 Assimilated. Level up: 2 Assimilated.",
              abilities=[assim], champion=True, level_up={"counter": "assimilated", "at_least": 2, "into": "base:specimen_v_2"}),
         unit("specimen_v_2", "Specimen V, Refined", 4, 5, 6,
              "When an allied Construct dies, grant me +1|+1 and add 1 Assimilated. Level up: 4 Assimilated.",
              kw=["regeneration"], abilities=[assim], champion=True, token=True,
              level_up={"counter": "assimilated", "at_least": 4, "into": "base:specimen_v_3"}),
         {"base:specimen_v": 2, "base:lab_drone": 3, "base:twin_automaton": 3, "base:assimilate": 3, "base:gene_splice": 2,
          "base:growth_vat": 2, "base:smith": 2, "base:shieldbearer": 2, "base:troll": 2, "base:spark": 2, "base:scribe": 2},
         power("relic_cell_core", "Cell Core", "Specimen V only. Game Start: Summon 2 Lab Drones.",
               [ab("game_start", [{"op": "summon", "card": "base:lab_drone", "count": 2}])], rarity="epic"),
         [power("star_specimen_v_1", "Adaptive Tissue I", "When an allied Construct dies, draw 1. Once per round.",
                [ab("ally_dies", [{"op": "draw", "amount": 1}], conditions=[{"type": "event_card_subtype", "subtype": "construct"}],
                    restriction={"per_round": 1})]),
          power("star_specimen_v_3", "Adaptive Tissue III", "When an allied Construct dies, draw 1 and grant your champions +1|+0. Once per round.",
                [ab("ally_dies", [{"op": "draw", "amount": 1}, perm("ally_champions", 1, 0)],
                    conditions=[{"type": "event_card_subtype", "subtype": "construct"}], restriction={"per_round": 1})]),
          power("star_specimen_v_6", "Perfect Design", "Round Start: Summon a Lab Drone.",
                [ab("round_start", [{"op": "summon", "card": "base:lab_drone"}])])],
         "base:twin_automaton", "base:growth_vat", "base:power_tempered_steel")

# ---------- Grask the Berserker (Shattered Steppe): Rage thresholds, three forms ----------
rage = [ab("on_survive_damage", [counter("rage")]), ab("ally_dies", [counter("rage")])]
CARDS.extend([
    unit("steppe_hound", "Steppe Hound", 2, 3, 2, kw=["fury"]),
    unit("scarred_veteran", "Scarred Veteran", 3, 2, 5, "When I survive damage, grant me +1|+0.", kw=["tough"],
         abilities=[ab("on_survive_damage", [perm("self", 1, 0)])]),
    spell("primal_roar", "Primal Roar", 2, "burst", "Deal 1 to an ally, then grant it +3|+0 this round.",
          [{"op": "damage", "target": "chosen", "amount": 1}, {"op": "buff", "target": "chosen", "power": 3, "health": 0, "duration": "round"}], "ally_unit"),
    {"id": "base:trial_pit", "name": "Trial Pit", "type": "landmark", "cost": 3, "countdown": 2,
     "text": "Countdown 2: Deal 1 to all allies, then grant them +1|+1.",
     "abilities": [ab("on_countdown", [{"op": "damage", "target": "all_allies", "amount": 1}, perm("all_allies", 1, 1)])]},
    unit("grask_3", "Grask, Calamity", 4, 9, 9, "Round Start: Deal 1 to all enemies. When I attack, deal 2 to the enemy Nexus.",
         kw=["overwhelm", "tough"],
         abilities=[ab("round_start", [{"op": "damage", "target": "all_enemies", "amount": 1}]),
                    ab("on_attack", [{"op": "damage", "target": "enemy_nexus", "amount": 2}])],
         champion=True, token=True),
])
champion("grask", "Grask the Berserker", "Berserker", "Shattered Steppe",
         "Pain only makes him stronger: every wound he survives and every ally lost fuels his Rage.", {"adventures_won": 2},
         unit("grask", "Grask the Berserker", 4, 4, 4,
              "When I survive damage or an ally dies, add 1 Rage. Level up: 3 Rage.",
              abilities=rage, champion=True, level_up={"counter": "rage", "at_least": 3, "into": "base:grask_2"}),
         unit("grask_2", "Grask, Unchained", 4, 6, 6,
              "When I survive damage or an ally dies, add 1 Rage. When I survive damage, grant me +1|+0. Level up: 7 Rage.",
              kw=["overwhelm"], abilities=rage + [ab("on_survive_damage", [perm("self", 1, 0)])], champion=True, token=True,
              level_up={"counter": "rage", "at_least": 7, "into": "base:grask_3"}),
         {"base:grask": 2, "base:steppe_hound": 3, "base:scarred_veteran": 3, "base:primal_roar": 3, "base:trial_pit": 2,
          "base:troll": 2, "base:brute": 2, "base:sanguine_rite": 2, "base:blood_tithe": 2, "base:recruit": 2, "base:skirmisher": 2},
         power("relic_chain_of_fury", "Chain of Fury", "Grask only. Game Start: Add 1 Rage. Round Start: Deal 1 to your strongest ally.",
               [ab("game_start", [counter("rage")]), ab("round_start", [{"op": "damage", "target": "strongest_ally", "amount": 1}])], rarity="epic"),
         [power("star_grask_1", "Bloodlust I", "When an ally survives damage, grant it +1|+0 this round.",
                [ab("ally_survives_damage", [{"op": "buff", "target": "event_unit", "power": 1, "health": 0, "duration": "round"}])]),
          power("star_grask_3", "Bloodlust III", "When an ally survives damage, grant it +1|+1.",
                [ab("ally_survives_damage", [perm("event_unit", 1, 1)])]),
          power("star_grask_6", "Unbound", "When an ally survives damage, add 1 Rage. Three times per round.",
                [ab("ally_survives_damage", [counter("rage")], restriction={"per_round": 3})])],
         "base:scarred_veteran", "base:trial_pit", "base:power_ember")

# ---------- Vel'Zhar the Chaos-born (The Rift): Corrupted enemies, three forms ----------
corrupt_death = [{"type": "event_unit_has_keyword", "keyword": "corrupted"}]
def corrupt(target):
    return {"op": "grant_keyword", "target": target, "keyword": "corrupted", "duration": "permanent"}
CARDS.extend([
    unit("rift_fragment", "Rift Fragment", 1, 1, 1, "When summoned, Corrupt a random enemy.",
         abilities=[ab("on_summon", [corrupt("random_enemy")])]),
    unit("mirror_fiend", "Mirror Fiend", 3, 3, 3, "When a Corrupted enemy dies, grant me +1|+1.",
         abilities=[ab("enemy_dies", [perm("self", 1, 1)], conditions=corrupt_death)]),
    spell("rift_touch", "Rift Touch", 1, "burst", "Corrupt an enemy.", [corrupt("chosen")], "enemy_unit"),
    spell("unmaking", "Unmaking", 6, "slow", "Deal 2 to all enemies and Corrupt them.",
          [{"op": "damage", "target": "all_enemies", "amount": 2}, corrupt("all_enemies")]),
    {"id": "base:rift_gate", "name": "Rift Gate", "type": "landmark", "cost": 2, "countdown": 2,
     "text": "Countdown 2: Corrupt all enemies.", "abilities": [ab("on_countdown", [corrupt("all_enemies")])]},
    unit("velzhar_3", "Vel'Zhar, Absolute Chaos", 4, 7, 7,
         "Round Start: Corrupt all enemies. When a Corrupted enemy dies, deal 2 to the enemy Nexus.",
         kw=["fearsome"],
         abilities=[ab("round_start", [corrupt("all_enemies")]),
                    ab("enemy_dies", [{"op": "damage", "target": "enemy_nexus", "amount": 2}], conditions=corrupt_death)],
         champion=True, token=True),
])
feed = ab("enemy_dies", [counter("corruption")], conditions=corrupt_death)
champion("velzhar", "Vel'Zhar the Chaos-born", "Chaos-born", "The Rift",
         "Spreads Corruption that eats enemies away each round, and grows from every corrupted death.", {"adventures_won": 3},
         unit("velzhar", "Vel'Zhar the Chaos-born", 4, 3, 4,
              "When summoned, Corrupt the strongest enemy. When a Corrupted enemy dies, add 1 Corruption. Level up: 3 Corruption.",
              abilities=[ab("on_summon", [corrupt("strongest_enemy")]), feed],
              champion=True, level_up={"counter": "corruption", "at_least": 3, "into": "base:velzhar_2"}),
         unit("velzhar_2", "Vel'Zhar, Rift Tyrant", 4, 5, 5,
              "Round Start: Corrupt a random enemy. When a Corrupted enemy dies, add 1 Corruption. Level up: 6 Corruption.",
              abilities=[ab("round_start", [corrupt("random_enemy")]), feed],
              champion=True, token=True, level_up={"counter": "corruption", "at_least": 6, "into": "base:velzhar_3"}),
         {"base:velzhar": 2, "base:rift_fragment": 3, "base:mirror_fiend": 3, "base:rift_touch": 3, "base:unmaking": 1,
          "base:rift_gate": 2, "base:static_burst": 2, "base:spark": 2, "base:shieldbearer": 3, "base:horror": 2, "base:hush": 2},
         power("relic_rift_shard", "Rift Shard", "Vel'Zhar only. Game Start: Create a Rift Touch in hand.",
               [ab("game_start", [{"op": "create", "card": "base:rift_touch"}])], rarity="epic"),
         [power("star_velzhar_1", "Spreading Rot I", "Round Start: Corrupt a random enemy. Once per battle.",
                [ab("round_start", [corrupt("random_enemy")], restriction={"per_game": 1})]),
          power("star_velzhar_3", "Spreading Rot III", "Round Start: Corrupt a random enemy.",
                [ab("round_start", [corrupt("random_enemy")])]),
          power("star_velzhar_6", "Chaos Feast", "When a Corrupted enemy dies, deal 1 to the enemy Nexus and draw 1. Once per round for the draw.",
                [ab("enemy_dies", [{"op": "damage", "target": "enemy_nexus", "amount": 1}], conditions=corrupt_death),
                 ab("enemy_dies", [{"op": "draw", "amount": 1}], conditions=corrupt_death, restriction={"per_round": 1})])],
         "base:mirror_fiend", "base:rift_gate", "base:power_mana_well")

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
    for cid in ["base:sky_monk", "base:ki_burst", "base:throne_guard", "base:prideful_strike", "base:sugar_imp",
                "base:dominion_recruiter", "base:legion_muster", "base:lab_drone", "base:gene_splice", "base:steppe_hound",
                "base:scarred_veteran", "base:rift_fragment", "base:rift_touch"]:
        if cid not in pool:
            pool.append(cid)
json.dump(adv, open(B + "adventures.json", "w"), indent=2, ensure_ascii=False)
open(B + "adventures.json", "a").write("\n")
