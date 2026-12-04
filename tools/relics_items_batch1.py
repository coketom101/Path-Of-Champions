"""Relics and card items batch 1 (0.30): doubles the universal relics (+31) and card items (+18). Each one is built
around an archetype (frostbite, self-damage, spells, equipment and forge, countdowns and landmarks, swarm, revive,
deck-burn, discard, elusive tempo) or is universal, and carries a rarity. Designed fresh: original names, numbers and
text, not ports of any existing game's relics or items.
Run from the project root. Already-present ids are skipped. Kept as a reference; the JSON wins after tuning."""
import json

B = "content/base/"

def ab(trigger, effects, conditions=None, restriction=None):
    a = {"trigger": trigger, "effects": effects}
    if conditions:
        a["conditions"] = conditions
    if restriction:
        a["restriction"] = restriction
    return a

def once(n=1):
    return {"per_round": n}

def perm(target, p=0, h=0):
    return {"op": "buff", "target": target, "power": p, "health": h, "duration": "permanent"}

def temp(target, p=0, h=0):
    return {"op": "buff", "target": target, "power": p, "health": h, "duration": "round"}

def dmg(target, n):
    return {"op": "damage", "target": target, "amount": n}

def heal(n):
    return {"op": "heal", "target": "own_nexus", "amount": n}

def draw(n=1):
    return {"op": "draw", "amount": n}

def mill(n):
    return {"op": "mill", "amount": n, "side": "enemy"}

def has_kw(k):
    return {"type": "event_unit_has_keyword", "keyword": k}

RELICS = []
ITEMS = []

def relic(key, name, rarity, archetype, text, abilities):
    RELICS.append({"id": "base:relic_" + key, "name": name, "rarity": rarity, "archetype": archetype, "text": text,
                   "abilities": abilities})

def item(key, name, rarity, applies_to, archetype, text, **fields):
    i = {"id": "base:item_" + key, "name": name, "rarity": rarity, "applies_to": applies_to, "archetype": archetype,
         "text": text}
    i.update(fields)
    ITEMS.append(i)

# ---------------- relics (10 common, 10 rare, 8 epic, 3 legendary) ----------------
# Frostbite
relic("rime_pin", "Rime Pin", "common", "frostbite", "When you Frostbite an enemy, deal 1 to it. Once per round.",
      [ab("enemy_frostbitten", [dmg("event_unit", 1)], restriction=once())])
relic("glacier_shard", "Glacier Shard", "rare", "frostbite", "When an ally attacks, Frostbite the weakest enemy. Once per round.",
      [ab("ally_attacks", [{"op": "frostbite", "target": "weakest_enemy"}], restriction=once())])
relic("winters_hold", "Winter's Hold", "epic", "frostbite",
      "When you Frostbite an enemy, grant your strongest ally +1|+0 this round. Once per round. Round Start from round 3: Frostbite a random enemy.",
      [ab("enemy_frostbitten", [temp("strongest_ally", 1, 0)], restriction=once()),
       ab("round_start", [{"op": "frostbite", "target": "random_enemy"}], conditions=[{"type": "round_at_least", "value": 3}])])
# Self-damage
relic("scar_salve", "Scar Salve", "common", "self_damage", "When an ally survives damage, heal your Nexus 1. Once per round.",
      [ab("ally_survives_damage", [heal(1)], restriction=once())])
relic("bramble_clasp", "Bramble Clasp", "rare", "self_damage", "When an ally survives damage, deal 1 to the enemy Nexus. Twice per round.",
      [ab("ally_survives_damage", [dmg("enemy_nexus", 1)], restriction=once(2))])
relic("martyrs_brand", "Martyr's Brand", "epic", "self_damage", "When an ally survives damage, grant it +1|+1. Twice per round.",
      [ab("ally_survives_damage", [perm("event_unit", 1, 1)], restriction=once(2))])
# Spells
relic("chalk_circle", "Chalk Circle", "common", "spells", "Round Start: Gain 1 spell mana.",
      [ab("round_start", [{"op": "gain_spell_mana", "amount": 1}])])
relic("inkwell_of_sparks", "Inkwell of Sparks", "rare", "spells", "When you cast a spell, deal 1 to the weakest enemy. Once per round.",
      [ab("spell_cast", [dmg("weakest_enemy", 1)], restriction=once())])
relic("crown_of_echoes", "Crown of Echoes", "legendary", "spells", "The first spell you cast each round is cast again.",
      [ab("spell_cast", [{"op": "copy_spell"}], restriction=once())])
# Equipment and forge
relic("leather_strap", "Leather Strap", "common", "equipment", "When you equip an ally, grant it +0|+1.",
      [ab("ally_equipped", [perm("event_unit", 0, 1)])])
relic("bellows", "Bellows", "rare", "equipment", "When you Forge an ally, draw 1. Once per round.",
      [ab("ally_forged", [draw()], restriction=once())])
relic("starforged_anvil", "Starforged Anvil", "epic", "equipment", "When you summon an ally, Forge it 1. Once per round.",
      [ab("ally_summoned", [{"op": "forge", "target": "event_unit", "amount": 1}], restriction=once())])
# Countdowns and landmarks
relic("masons_level", "Mason's Level", "common", "landmarks", "When you play a landmark, heal your Nexus 2.",
      [ab("card_played", [heal(2)], conditions=[{"type": "event_card_type", "card_type": "landmark"}])])
relic("cracked_sundial", "Cracked Sundial", "rare", "landmarks", "Round Start: Advance your landmarks 1.",
      [ab("round_start", [{"op": "advance_countdown", "target": "all_ally_landmarks", "amount": 1}])])
relic("ashen_hourglass", "Ashen Hourglass", "epic", "landmarks",
      "When an allied countdown completes, advance your other landmarks 1 and grant all allies +1|+0 this round. Once per round.",
      [ab("ally_countdown_completes", [{"op": "advance_countdown", "target": "all_ally_landmarks", "amount": 1},
                                       temp("all_allies", 1, 0)], restriction=once())])
# Swarm
relic("rally_whistle", "Rally Whistle", "common", "swarm", "When you summon an ally, grant it +1|+0 this round. Once per round.",
      [ab("ally_summoned", [temp("event_unit", 1, 0)], restriction=once())])
relic("warren_lantern", "Warren Lantern", "rare", "swarm", "Round Start: If you have 4 or more allies, grant them all +1|+0 this round.",
      [ab("round_start", [temp("all_allies", 1, 0)],
          conditions=[{"type": "compare", "left": {"count": "allies"}, "op": ">=", "right": 4}])])
relic("drowned_bell", "Drowned Bell", "epic", "swarm", "Round Start: Summon a Wisp.",
      [ab("round_start", [{"op": "summon", "card": "base:wisp"}])])
# Revive
relic("grave_lily", "Grave Lily", "common", "revive", "When an ally dies, heal your Nexus 1. Once per round.",
      [ab("ally_dies", [heal(1)], restriction=once())])
relic("mourning_veil", "Mourning Veil", "rare", "revive", "When an ally dies, draw 1. Once per round.",
      [ab("ally_dies", [draw()], restriction=once())])
relic("emberheart_reliquary", "Emberheart Reliquary", "legendary", "revive",
      "Round Start from round 5: Revive your 2 most recently dead allies. Once per battle.",
      [ab("round_start", [{"op": "revive", "count": 2}], conditions=[{"type": "round_at_least", "value": 5}],
          restriction={"per_game": 1})])
# Deck-burn
relic("motheaten_page", "Moth-eaten Page", "common", "deck_burn", "Game Start: The enemy discards the top 2 cards of their deck.",
      [ab("game_start", [mill(2)])])
relic("silent_quill", "Silent Quill", "rare", "deck_burn",
      "When an ally strikes the enemy Nexus, the enemy discards the top card of their deck. Once per round.",
      [ab("ally_strikes_nexus", [mill(1)], restriction=once())])
relic("unbound_index", "Unbound Index", "epic", "deck_burn",
      "Round End: If the enemy has 10 or fewer cards in their deck, they discard the top 2.",
      [ab("round_end", [mill(2)], conditions=[{"type": "compare", "left": {"count": "enemy_deck"}, "op": "<=", "right": 10}])])
# Discard
relic("tinkers_pouch", "Tinker's Pouch", "common", "discard", "When you discard a card, heal your Nexus 1. Once per round.",
      [ab("card_discarded", [heal(1)], restriction=once())])
relic("scrap_sack", "Scrap Sack", "rare", "discard", "When you discard a card, grant your strongest ally +1|+0 this round. Twice per round.",
      [ab("card_discarded", [temp("strongest_ally", 1, 0)], restriction=once(2))])
relic("tinderbox", "Tinderbox", "epic", "discard", "When you discard a card, deal 1 to the enemy Nexus. Twice per round.",
      [ab("card_discarded", [dmg("enemy_nexus", 1)], restriction=once(2))])
# Elusive tempo
relic("feather_charm", "Feather Charm", "common", "elusive",
      "When an Elusive ally strikes the enemy Nexus, grant it +1|+0. Once per round.",
      [ab("ally_strikes_nexus", [perm("event_unit", 1, 0)], conditions=[has_kw("elusive")], restriction=once())])
relic("mist_cloak_clasp", "Mist Cloak Clasp", "rare", "elusive", "Round Start: Grant your weakest ally Elusive this round.",
      [ab("round_start", [{"op": "grant_keyword", "target": "weakest_ally", "keyword": "elusive", "duration": "round"}])])
relic("skyroad_map", "Skyroad Map", "epic", "elusive",
      "When an Elusive ally strikes the enemy Nexus, deal 2 more to it. Once per round.",
      [ab("ally_strikes_nexus", [dmg("enemy_nexus", 2)], conditions=[has_kw("elusive")], restriction=once())])
# Universal
relic("stoneroot_heart", "Stoneroot Heart", "legendary", "universal",
      "Game Start: Gain 1 mana gem. Round Start: Grant your weakest ally +1|+1.",
      [ab("game_start", [{"op": "gain_gem", "amount": 1}]), ab("round_start", [perm("weakest_ally", 1, 1)])])

# ---------------- card items (4 common, 8 rare, 4 epic, 2 legendary) ----------------
item("spark_rune", "Spark Rune", "common", ["spell"], "spells", "Also deal 1 to the enemy Nexus.",
     effects=[dmg("enemy_nexus", 1)])
item("rime_rune", "Rime Rune", "rare", ["spell"], "frostbite", "Also Frostbite the strongest enemy.",
     effects=[{"op": "frostbite", "target": "strongest_enemy"}])
item("tidal_rune", "Tidal Rune", "legendary", ["spell"], "spells", "Also draw 2 and gain 1 spell mana.",
     effects=[draw(2), {"op": "gain_spell_mana", "amount": 1}])
item("riveted_plate", "Riveted Plate", "common", ["equipment"], "equipment", "+0|+1.", health=1)
item("masterwork", "Masterwork", "rare", ["equipment"], "equipment", "+1|+1.", power=1, health=1)
item("mossy_footing", "Mossy Footing", "common", ["landmark"], "landmarks", "When played, grant all allies +0|+1.",
     abilities=[ab("on_play", [perm("all_allies", 0, 1)])])
item("surveyors_stake", "Surveyor's Stake", "rare", ["landmark"], "landmarks", "When played, draw 1.",
     abilities=[ab("on_play", [draw()])])
item("hasty_boots", "Hasty Boots", "common", ["unit"], "swarm", "When summoned, grant me +1|+0 this round.",
     abilities=[ab("on_summon", [temp("self", 1, 0)])])
item("blood_bandage", "Blood Bandage", "rare", ["unit", "champion"], "self_damage", "When I survive damage, grant me +1|+0.",
     abilities=[ab("on_survive_damage", [perm("self", 1, 0)])])
item("ink_stain", "Ink Stain", "rare", ["unit"], "deck_burn", "When summoned, the enemy discards the top card of their deck.",
     abilities=[ab("on_summon", [mill(1)])])
item("scrappers_glove", "Scrapper's Glove", "rare", ["unit"], "discard", "When summoned, discard your cheapest card to draw 2.",
     abilities=[ab("on_summon", [{"op": "sequence", "effects": [{"op": "discard", "amount": 1, "pick": "cheapest"}, draw(2)],
                                  "conditions": [{"type": "compare", "left": {"count": "hand"}, "op": ">=", "right": 1}]}])])
item("duelists_ribbon", "Duelist's Ribbon", "rare", ["unit", "champion"], "universal", "Challenger.", keywords=["challenger"])
item("ram_plating", "Ram Plating", "rare", ["unit", "champion"], "universal", "Overwhelm.", keywords=["overwhelm"])
item("rallying_banner", "Rallying Banner", "epic", ["champion"], "swarm", "When summoned, grant your other allies +1|+1.",
     abilities=[ab("on_summon", [perm("other_allies", 1, 1)])])
item("cinder_soul", "Cinder Soul", "epic", ["unit"], "revive", "Last Breath: Deal 2 to the enemy Nexus.",
     keywords=["last_breath"], abilities=[ab("on_death", [dmg("enemy_nexus", 2)])])
item("gale_boots", "Gale Boots", "epic", ["unit", "champion"], "elusive", "Elusive.", keywords=["elusive"])
item("spellward_charm", "Spellward Charm", "epic", ["unit", "champion"], "universal", "SpellShield.", keywords=["spellshield"])
item("giants_pulse", "Giant's Pulse", "legendary", ["unit", "champion"], "universal", "+2|+2 and Regeneration.",
     power=2, health=2, keywords=["regeneration"])

def add(kind, entries):
    path = B + kind + ".json"
    doc = json.load(open(path))
    have = {e["id"] for e in doc[kind]}
    names = {e["name"] for e in doc[kind] if e["id"] not in {x["id"] for x in entries}}
    for e in entries:
        assert e["name"] not in names, "name already used: " + e["name"]
    new = [e for e in entries if e["id"] not in have]
    doc[kind].extend(new)
    json.dump(doc, open(path, "w"), indent=2, ensure_ascii=False)
    open(path, "a").write("\n")
    print(kind, "+", len(new))
    return new

if __name__ == "__main__":
    add("relics", RELICS)
    add("items", ITEMS)
    # every new relic is universal: offer them in every adventure's relic pool
    adv = json.load(open(B + "adventures.json"))
    for a in adv["adventures"]:
        pool = a.setdefault("pools", {}).setdefault("relics", [])
        for r in RELICS:
            if r["id"] not in pool:
                pool.append(r["id"])
    json.dump(adv, open(B + "adventures.json", "w"), indent=2, ensure_ascii=False)
    open(B + "adventures.json", "a").write("\n")
