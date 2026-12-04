"""Roster batch 3 source (0.16): six original champions built around the 0.15 rules words (Forge, Foresee/Conjure, spell copies, Deathless/blocking, Support, discard). Kept as a reference; the JSON wins after tuning."""
import json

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

def art(card, motif, hue):
    card["art"] = {"motif": motif, "hue": hue}
    return card

def dmg(target, n):
    return {"op": "damage", "target": target, "amount": n}

def temp(target, p, h):
    return {"op": "buff", "target": target, "power": p, "health": h, "duration": "round"}

def forge(target, n=1):
    return {"op": "forge", "target": target, "amount": n}

ART = {}

# ---------- Hessa Brightanvil (Cinderholt): Forge and equipment ----------
CARDS.extend([
    unit("apprentice_smith", "Apprentice Smith", 1, 1, 2, "When summoned: Forge me 1.",
         abilities=[ab("on_summon", [forge("self")])]),
    spell("quench", "Quench", 1, "burst", "Forge an ally 2.", [forge("chosen", 2)], "ally_unit"),
    {"id": "base:hearthsteel_hammer", "name": "Hearthsteel Hammer", "type": "equipment", "cost": 2, "power": 1, "health": 1,
     "keywords": [], "text": "When equipped: Forge the wearer 1.", "abilities": [ab("on_equip", [forge("self")])]},
])
champion("hessa", "Hessa Brightanvil", "Brightanvil", "Cinderholt",
         "A smith who never stops tempering: every Forge makes her allies' gear hit harder.", {},
         art(unit("hessa", "Hessa Brightanvil", 3, 2, 4,
                  "When summoned: Forge your strongest ally 1. Level up: you have Forged 5 times.",
                  abilities=[ab("on_summon", [forge("strongest_ally")])],
                  champion=True, level_up={"counter": "forges", "at_least": 5, "into": "base:hessa_2"}), "anvil", 25),
         art(unit("hessa_2", "Hessa, Bellowmaster", 3, 5, 5,
                  "Round Start: Forge your equipped allies 1. When you equip an ally, Forge it 1.",
                  kw=["tough"],
                  abilities=[ab("round_start", [forge("all_equipped_allies")]), ab("ally_equipped", [forge("event_unit")])],
                  champion=True, token=True), "anvil", 25),
         {"base:hessa": 2, "base:apprentice_smith": 3, "base:quench": 3, "base:hearthsteel_hammer": 3, "base:hearth_smith": 2,
          "base:iron_edge": 3, "base:oath_plate": 2, "base:oathstone_golem": 2, "base:shieldbearer": 3, "base:recruit": 2},
         power("relic_ember_tongs", "Ember Tongs", "Hessa only. Game Start: Create a Quench in hand.",
               [ab("game_start", [{"op": "create", "card": "base:quench"}])], rarity="epic"),
         [power("star_hessa_1", "Steady Hands I", "Round Start: Forge your strongest ally 1. Once per battle.",
                [ab("round_start", [forge("strongest_ally")], restriction={"per_game": 1})]),
          power("star_hessa_3", "Steady Hands III", "Round Start: Forge your strongest ally 1.",
                [ab("round_start", [forge("strongest_ally")])]),
          power("star_hessa_6", "Masterwork", "When you Forge an ally, grant it +0|+1.",
                [ab("ally_forged", [perm("event_unit", 0, 1)])])],
         "base:hearthsteel_hammer", "base:quench", "base:power_tempered_steel")

# ---------- Mirela of the Ninth Star (Starweald): Foresee and Conjure ----------
CARDS.extend([
    unit("omen_reader", "Omen Reader", 2, 2, 2, "When you Foresee, grant me +1|+0.",
         abilities=[ab("foreseen", [perm("self", 1, 0)])]),
    spell("glimpse", "Glimpse", 0, "burst", "Foresee 2.", [{"op": "foresee", "amount": 2}]),
    {"id": "base:star_chart", "name": "Star Chart", "type": "landmark", "cost": 2, "countdown": 2,
     "text": "Round Start: Foresee 2. Countdown 2: Draw 2.",
     "abilities": [ab("round_start", [{"op": "foresee", "amount": 2}]), ab("on_countdown", [{"op": "draw", "amount": 2}])]},
])
champion("mirela", "Mirela of the Ninth Star", "Ninth Star", "Starweald",
         "Reads what is coming and pulls the right answer out of the stars.", {},
         art(unit("mirela", "Mirela of the Ninth Star", 3, 2, 3,
                  "When summoned: Foresee 3. Round Start: Foresee 2. Level up: you have Foreseen 4 times.",
                  abilities=[ab("on_summon", [{"op": "foresee", "amount": 3}]), ab("round_start", [{"op": "foresee", "amount": 2}])],
                  champion=True, level_up={"counter": "foresees", "at_least": 4, "into": "base:mirela_2"}), "moon", 300),
         art(unit("mirela_2", "Mirela, Starbound", 3, 3, 4,
                  "Round Start: Foresee 2, then Conjure a spell that costs 3 or less. When you Foresee, draw 1 (once per round).",
                  kw=["elusive"],
                  abilities=[ab("round_start", [{"op": "foresee", "amount": 2}, {"op": "conjure", "card_type": "spell", "max_cost": 3}]),
                             ab("foreseen", [{"op": "draw", "amount": 1}], restriction={"per_round": 1})],
                  champion=True, token=True), "moon", 300),
         {"base:mirela": 2, "base:omen_reader": 3, "base:lantern_ghost": 3, "base:seers_glance": 3, "base:star_chart": 2,
          "base:wild_conjuring": 2, "base:glimpse": 2, "base:moth": 3, "base:scribe": 2, "base:ward": 2, "base:spark": 1},
         power("relic_astrolabe_pendant", "Astrolabe Pendant", "Mirela only. Game Start: Foresee 3.",
               [ab("game_start", [{"op": "foresee", "amount": 3}])], rarity="epic"),
         [power("star_mirela_1", "Far Sight I", "Round Start: Foresee 2. Once per battle.",
                [ab("round_start", [{"op": "foresee", "amount": 2}], restriction={"per_game": 1})]),
          power("star_mirela_3", "Far Sight III", "Round Start: Foresee 2.",
                [ab("round_start", [{"op": "foresee", "amount": 2}])]),
          power("star_mirela_6", "Written in the Stars", "When you Foresee, grant your strongest ally +1|+1.",
                [ab("foreseen", [perm("strongest_ally", 1, 1)])])],
         "base:star_chart", "base:wild_conjuring", "base:power_quick_study")

# ---------- Lio the Twice-Spoken (Mirrorvale): spell copies ----------
CARDS.extend([
    spell("twin_bolt", "Twin Bolt", 2, "fast", "Deal 2 to a unit. If you have cast 3 or more spells this battle, deal 1 more.",
          [dmg("chosen", 2), dict(dmg("chosen", 1), conditions=[{"type": "counter_at_least", "counter": "spells_cast", "value": 3}])], "any_unit"),
    spell("chant_of_echoes", "Chant of Echoes", 1, "burst", "Draw 1. Reduce the cost of the spells in your hand by 1.",
          [{"op": "draw", "amount": 1}, {"op": "reduce_cost", "cards": "hand_spells", "amount": 1}]),
    unit("echo_novice", "Echo Novice", 2, 2, 2, "Augment. When played: Create a Spark in hand.", kw=["augment"],
         abilities=[ab("on_play", [{"op": "create", "card": "base:spark"}])]),
])
champion("lio", "Lio the Twice-Spoken", "Twice-Spoken", "Mirrorvale",
         "Every spell Lio speaks comes back as an echo once Lio finds the voice.", {"adventures_won": 1},
         art(unit("lio", "Lio the Twice-Spoken", 3, 2, 3,
                  "When you cast a spell, grant me +1|+0 this round. Level up: you have cast 6 spells.",
                  abilities=[ab("spell_cast", [temp("self", 1, 0)])],
                  champion=True, level_up={"counter": "spells_cast", "at_least": 6, "into": "base:lio_2"}), "mirror", 160),
         art(unit("lio_2", "Lio, Echo Voice", 3, 4, 4,
                  "When you cast a spell: Cast a copy of it (once per round) and grant me +1|+0 this round.",
                  abilities=[ab("spell_cast", [{"op": "copy_spell"}], restriction={"per_round": 1}), ab("spell_cast", [temp("self", 1, 0)])],
                  champion=True, token=True), "mirror", 160),
         {"base:lio": 2, "base:twin_bolt": 3, "base:chant_of_echoes": 3, "base:echo_novice": 3, "base:echo_scribe": 2,
          "base:spark": 3, "base:bolt": 2, "base:study": 2, "base:ward": 2, "base:shieldbearer": 3},
         power("relic_twin_quill", "Twin Quill", "Lio only. Game Start: Reduce the cost of the spells in your hand by 1.",
               [ab("game_start", [{"op": "reduce_cost", "cards": "hand_spells", "amount": 1}])], rarity="epic"),
         [power("star_lio_1", "Resonance I", "The first spell you cast each battle is cast again.",
                [ab("spell_cast", [{"op": "copy_spell"}], restriction={"per_game": 1})]),
          power("star_lio_3", "Resonance III", "The first spell you cast each battle is cast again. Game Start: Create a Spark in hand.",
                [ab("spell_cast", [{"op": "copy_spell"}], restriction={"per_game": 1}), ab("game_start", [{"op": "create", "card": "base:spark"}])]),
          power("star_lio_6", "Chorus", "When you cast a spell, grant your strongest ally +1|+0.",
                [ab("spell_cast", [perm("strongest_ally", 1, 0)])])],
         "base:twin_bolt", "base:chant_of_echoes", "base:power_mana_well")

# ---------- Rhoswen of the Last Watch (Greyhollow): Deathless and blocking ----------
CARDS.extend([
    unit("greyhollow_sentinel", "Greyhollow Sentinel", 3, 2, 5, "When I block: Grant me +2|+0 this round.",
         abilities=[ab("on_block", [temp("self", 2, 0)])]),
    spell("night_watch", "Night Watch", 2, "burst", "Grant an ally Deathless this round.",
          [{"op": "grant_keyword", "target": "chosen", "keyword": "deathless", "duration": "round"}], "ally_unit"),
    {"id": "base:last_watch_bell", "name": "Last Watch Bell", "type": "landmark", "cost": 3, "countdown": 3,
     "text": "Countdown 3: Grant all allies Deathless.",
     "abilities": [ab("on_countdown", [{"op": "grant_keyword", "target": "all_allies", "keyword": "deathless"}])]},
])
champion("rhoswen", "Rhoswen of the Last Watch", "Last Watch", "Greyhollow",
         "The last guard on the wall. She will not fall, and neither will those who stand with her.", {"adventures_won": 1},
         art(unit("rhoswen", "Rhoswen, Last Watch", 4, 3, 5,
                  "When an ally blocks, grant it +0|+1 this round. Level up: your allies have blocked 3 times.",
                  kw=["deathless"],
                  abilities=[ab("ally_blocks", [temp("event_unit", 0, 1)])],
                  champion=True, level_up={"counter": "blocks", "at_least": 3, "into": "base:rhoswen_2"}), "lantern", 210),
         art(unit("rhoswen_2", "Rhoswen, the Unfallen", 4, 4, 6,
                  "Round Start: Grant me Deathless. When an ally blocks, grant it +1|+1 this round.",
                  kw=["deathless", "gloom", "tough"],
                  abilities=[ab("round_start", [{"op": "grant_keyword", "target": "self", "keyword": "deathless"}]),
                             ab("ally_blocks", [temp("event_unit", 1, 1)])],
                  champion=True, token=True), "lantern", 210),
         {"base:rhoswen": 2, "base:greyhollow_sentinel": 3, "base:watchful_sentry": 3, "base:undying_squire": 3, "base:mourning_knight": 2,
          "base:night_watch": 3, "base:last_watch_bell": 1, "base:shieldbearer": 3, "base:troll": 2, "base:ward": 3},
         power("relic_watch_lantern", "Watch Lantern", "Rhoswen only. The first time an ally blocks each battle, grant it Deathless.",
               [ab("ally_blocks", [{"op": "grant_keyword", "target": "event_unit", "keyword": "deathless"}], restriction={"per_game": 1})], rarity="epic"),
         [power("star_rhoswen_1", "Hold the Line I", "When an ally blocks, grant it +0|+1 this round. Once per round.",
                [ab("ally_blocks", [temp("event_unit", 0, 1)], restriction={"per_round": 1})]),
          power("star_rhoswen_3", "Hold the Line III", "When an ally blocks, grant it +1|+1 this round.",
                [ab("ally_blocks", [temp("event_unit", 1, 1)])]),
          power("star_rhoswen_6", "Unbroken", "Round Start: If your Nexus has 10 or less health, heal it 2.",
                [ab("round_start", [{"op": "heal", "target": "own_nexus", "amount": 2}],
                    conditions=[{"type": "compare", "left": {"nexus": "own"}, "op": "<=", "right": 10}])])],
         "base:greyhollow_sentinel", "base:night_watch", "base:power_thick_hide")

# ---------- Captain Tova Reedmarsh (Harrowgate): Support ----------
CARDS.extend([
    unit("drill_sergeant", "Drill Sergeant", 3, 2, 3, "Support: Grant the supported ally Quick Attack this round.", kw=["support"],
         abilities=[ab("on_support", [{"op": "grant_keyword", "target": "event_unit", "keyword": "quick_attack", "duration": "round"}])]),
    spell("forward_march", "Forward March", 2, "fast", "Grant your allies +1|+1 this round.", [temp("all_allies", 1, 1)]),
])
champion("tova", "Captain Tova Reedmarsh", "Reedmarsh", "Harrowgate",
         "Leads from the front rank and makes everyone beside her fight better.", {"adventures_won": 2},
         art(unit("tova", "Captain Tova Reedmarsh", 3, 3, 3,
                  "Support: Grant the supported ally +2|+0 this round and add 1 Command. Level up: 4 Command.",
                  kw=["support"],
                  abilities=[ab("on_support", [temp("event_unit", 2, 0), counter("command")])],
                  champion=True, level_up={"counter": "command", "at_least": 4, "into": "base:tova_2"}), "banner", 140),
         art(unit("tova_2", "Tova, Harrow Banner", 3, 5, 5,
                  "Support: Grant the supported ally +2|+1 and Overwhelm this round. When I attack, grant my other allies +1|+0 this round.",
                  kw=["support", "challenger"],
                  abilities=[ab("on_support", [temp("event_unit", 2, 1), {"op": "grant_keyword", "target": "event_unit", "keyword": "overwhelm", "duration": "round"}]),
                             ab("on_attack", [temp("other_allies", 1, 0)])],
                  champion=True, token=True), "banner", 140),
         {"base:tova": 2, "base:banner_squire": 3, "base:drill_sergeant": 3, "base:forward_march": 3, "base:tavern_brawler": 3,
          "base:duelist": 3, "base:skirmisher": 2, "base:recruit": 3, "base:warcry": 2, "base:ward": 1},
         power("relic_signal_horn", "Signal Horn", "Tova only. Game Start: Create a Banner Squire in hand.",
               [ab("game_start", [{"op": "create", "card": "base:banner_squire"}])], rarity="epic"),
         [power("star_tova_1", "Drilled Ranks I", "When an ally attacks, grant it +1|+0 this round. Once per round.",
                [ab("ally_attacks", [temp("event_unit", 1, 0)], restriction={"per_round": 1})]),
          power("star_tova_3", "Drilled Ranks III", "When an ally attacks, grant it +1|+0 this round. Twice per round.",
                [ab("ally_attacks", [temp("event_unit", 1, 0)], restriction={"per_round": 2})]),
          power("star_tova_6", "Banner Unfurled", "When your champion levels up, Rally.",
                [ab("champion_levels_up", [{"op": "rally"}])])],
         "base:drill_sergeant", "base:forward_march", "base:power_war_banner")

# ---------- Skarn the Scrap-Picker (Scraphollow): discard ----------
CARDS.extend([
    unit("junk_rat", "Junk Rat", 1, 1, 1, "When you discard a card, grant me +1|+0.",
         abilities=[ab("card_discarded", [perm("self", 1, 0)])]),
    spell("rummage", "Rummage", 1, "burst", "Discard a random card, then draw 2.",
          [{"op": "discard", "amount": 1, "pick": "random"}, {"op": "draw", "amount": 2}]),
    unit("rubble_golem", "Rubble Golem", 4, 3, 5, "When you discard a card, grant me +1|+0.",
         abilities=[ab("card_discarded", [perm("self", 1, 0)])]),
])
champion("skarn", "Skarn the Scrap-Picker", "Scrap-Picker", "Scraphollow",
         "Throws away whatever is in his hands for something better, and gets meaner with every piece of junk.", {"adventures_won": 2},
         art(unit("skarn", "Skarn the Scrap-Picker", 2, 2, 2,
                  "When summoned: Discard your cheapest card, then draw 2. Level up: you have discarded 4 cards.",
                  abilities=[ab("on_summon", [{"op": "discard", "amount": 1, "pick": "cheapest"}, {"op": "draw", "amount": 2}])],
                  champion=True, level_up={"counter": "cards_discarded", "at_least": 4, "into": "base:skarn_2"}), "claw", 75),
         art(unit("skarn_2", "Skarn, Scrap King", 2, 4, 3,
                  "When you discard a card, grant me +1|+1 and deal 1 to the enemy Nexus.",
                  kw=["overwhelm"],
                  abilities=[ab("card_discarded", [perm("self", 1, 1), dmg("enemy_nexus", 1)])],
                  champion=True, token=True), "claw", 75),
         {"base:skarn": 2, "base:ash_scrounger": 3, "base:junk_rat": 3, "base:rummage": 3, "base:rubble_golem": 2,
          "base:clear_the_clutter": 2, "base:recruit": 3, "base:brute": 2, "base:spark": 2, "base:shieldbearer": 3},
         power("relic_rusted_hook", "Rusted Hook", "Skarn only. Game Start: Create a Rummage in hand.",
               [ab("game_start", [{"op": "create", "card": "base:rummage"}])], rarity="epic"),
         [power("star_skarn_1", "Finders Keepers I", "When you discard a card, draw 1. Once per battle.",
                [ab("card_discarded", [{"op": "draw", "amount": 1}], restriction={"per_game": 1})]),
          power("star_skarn_3", "Finders Keepers III", "When you discard a card, draw 1. Once per round.",
                [ab("card_discarded", [{"op": "draw", "amount": 1}], restriction={"per_round": 1})]),
          power("star_skarn_6", "Scrap Storm", "When you discard a card, deal 1 to a random enemy.",
                [ab("card_discarded", [dmg("random_enemy", 1)])])],
         "base:junk_rat", "base:rummage", "base:power_kindling")

# Every champion gets the level 13 Champion's Crest like the earlier batches.
for c in CHAMPS:
    c["level_rewards"].append({"level": 13, "reward": {"items": [{"card": c["card"], "item": "base:item_champions_crest"}]},
                               "text": "Your champion cards start with Champion's Crest (+1|+1 and Tough)"})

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

if __name__ == "__main__":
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
        for cid in ["base:apprentice_smith", "base:quench", "base:hearthsteel_hammer", "base:omen_reader", "base:glimpse", "base:star_chart",
                    "base:twin_bolt", "base:chant_of_echoes", "base:echo_novice", "base:greyhollow_sentinel", "base:night_watch",
                    "base:last_watch_bell", "base:drill_sergeant", "base:forward_march", "base:junk_rat", "base:rummage", "base:rubble_golem"]:
            if cid not in pool:
                pool.append(cid)
    json.dump(adv, open(B + "adventures.json", "w"), indent=2, ensure_ascii=False)
    open(B + "adventures.json", "a").write("\n")
