#!/usr/bin/env python3
"""Star power rework (2026-12-04): every main star (1 to 5) of every base and Expansion 1 champion gets a real,
playstyle-changing power. The 6-star powers came first (tools/six_star_rework.py); the Astralab champions'
stars live in tools/balance_astralab.py.

Thomas found the stars boring: 2, 4 and 5 stars were only +Nexus, gold, an item or a card. He asked for every star
to change how the champion plays, with extra starting mana gems and strong champion-only buffs. The pattern:
  1 star  (replaced by 3 star): a head start on the champion's level-up plus their engine running from Round 1.
  2 stars: Game Start: Gain 1 mana gem, plus a small champion-specific kicker.
  3 stars: the 1-star power, much stronger.
  4 stars: a new rule that bends the deck around the champion's theme.
  5 stars: your champion arrives early and huge: draw it at Game Start, it costs 1 less this battle, and
           your champions are summoned with +1|+1 and a signature keyword.
The old 2/4/5-star bonuses (Nexus, gold, items, cards) stay on those nodes as well.
Every design is original (no Legends of Runeterra powers or text).

The 1- and 3-star powers are rewritten in place by id (art and saves keep working); new 2/4/5-star powers go in
content/base/powers/star_rework.json and content/packs/expansion1/powers/star_rework.json and are added to every
constellation of that champion. Re-runnable; the JSON stays the source of truth after tuning.

Run: python tools/star_powers_rework.py
"""
import glob
import json
import os

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
BASE = os.path.join(ROOT, "content", "base")
XDIR = os.path.join(ROOT, "content", "packs", "expansion1")
X = "expansion1"


# ---------- builders ----------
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


def gs(*effects):
    return ab("game_start", list(effects))


def rs(*effects, conditions=None):
    return ab("round_start", list(effects), conditions)


def re_(*effects, conditions=None):
    return ab("round_end", list(effects), conditions)


def buff(target, p, h, duration="permanent"):
    return {"op": "buff", "target": target, "power": p, "health": h, "duration": duration}


def kw(target, keyword, duration="permanent"):
    return {"op": "grant_keyword", "target": target, "keyword": keyword, "duration": duration}


def dmg(target, n):
    return {"op": "damage", "target": target, "amount": n}


def heal(target, n):
    return {"op": "heal", "target": target, "amount": n}


def drain(target, n):
    return {"op": "drain", "target": target, "amount": n}


def draw(n=1, card=None):
    e = {"op": "draw", "amount": n}
    if card:
        e["card"] = card
    return e


def create(card, n=1):
    e = {"op": "create", "card": card}
    if n != 1:
        e["count"] = n
    return e


def summon(card, n=1):
    e = {"op": "summon", "card": card}
    if n != 1:
        e["count"] = n
    return e


def add(counter_name, n):
    return {"op": "add_counter", "counter": counter_name, "amount": n}


def gem(n=1):
    return {"op": "gain_gem", "amount": n}


def spell_mana(n):
    return {"op": "gain_spell_mana", "amount": n}


def cheaper(card, n=1):
    """This card costs n less for the rest of the battle (in hand and still in the deck)."""
    return {"op": "reduce_cost", "cards": "hand", "card": card, "amount": n, "deck": True}


def stacks(target, keyword, n):
    return {"op": "add_stacks", "target": target, "keyword": keyword, "amount": n}


def cmp(left, op, right):
    return {"type": "compare", "left": left, "op": op, "right": right}


def counter(name):
    return {"counter": name}


def count(what):
    return {"count": what}


def is_card(card):
    return {"type": "event_card_is", "card": card}


def has_kw(keyword):
    return {"type": "event_unit_has_keyword", "keyword": keyword}


def on_board(*cards):
    conds = [{"type": "champion_on_board", "card": c} for c in cards]
    return conds[0] if len(conds) == 1 else {"type": "any", "conditions": conds}


IS_CHAMP = {"type": "event_unit_is_champion"}
IS_ALLY = {"type": "event_unit_is_ally"}
FIRST_CARD = cmp(counter("cards_played_round"), "==", 1)


# ---------- the designs ----------
# key -> {
#   "s1": (name, text, abilities), "s3": (name, text, abilities)   rewritten in place,
#   "s2": (name, kicker text, kicker abilities)                     Game Start: Gain 1 mana gem + the kicker,
#   "s4": (name, text, abilities),
#   "s5": (name, keyword id, keyword name, extra text, extra abilities, draw?)  arrival power,
# }
D = {}

D["veyra"] = {
    "s1": ("Red Oath I", "Game Start: Count 1 ally surviving damage toward Veyra's level-up. Round Start: Deal 1 to your weakest ally, then grant it +1|+0.",
           [gs(add("allies_survived_damage", 1)), rs(dmg("weakest_ally", 1), buff("weakest_ally", 1, 0))]),
    "s3": ("Red Oath III", "Game Start: Count 2 allies surviving damage toward Veyra's level-up. Round Start: Grant all allies +0|+1, then deal 1 to them and grant them +1|+0.",
           [gs(add("allies_survived_damage", 2)), rs(buff("all_allies", 0, 1), dmg("all_allies", 1), buff("all_allies", 1, 0))]),
    "s2": ("Blood Price", "When an ally survives damage, heal your Nexus 1 (once each round).",
           [ab("ally_survives_damage", [heal("own_nexus", 1)], per_round=1)]),
    "s4": ("Crimson Court", "Round Start: Grant your champions Lifesteal and +2|+0 this round. When an ally survives damage, deal 1 to the strongest enemy (twice each round).",
           [rs(kw("ally_champions", "lifesteal", "round"), buff("ally_champions", 2, 0, "round")),
            ab("ally_survives_damage", [dmg("strongest_enemy", 1)], per_round=2)]),
    "s5": ("Vow Fulfilled", "regeneration", "Regeneration", "", [], True),
}
D["orla"] = {
    "s1": ("Anvil Song I", "Game Start: Create 2 Iron Edges in hand. When you equip an ally, grant it +1|+0.",
           [gs(create("base:iron_edge", 2)), ab("ally_equipped", [buff("event_unit", 1, 0)])]),
    "s3": ("Anvil Song III", "Game Start: Create 2 Iron Edges in hand; Iron Edges cost 1 less this battle. When you equip an ally, grant it +1|+1.",
           [gs(create("base:iron_edge", 2), cheaper("base:iron_edge")), ab("ally_equipped", [buff("event_unit", 1, 1)])]),
    "s2": ("Quench Bucket", "When you equip an ally, draw 1 (once each round).",
           [ab("ally_equipped", [draw()], per_round=1)]),
    "s4": ("Tempered Line", "Round Start: Forge your equipped allies 1 and grant them Tough.",
           [rs({"op": "forge", "target": "all_equipped_allies", "amount": 1}, kw("all_equipped_allies", "tough"))]),
    "s5": ("Saint of the Anvil", "overwhelm", "Overwhelm", "", [], True),
}
D["kael"] = {
    "s1": ("Blood Sport I", "When an ally kills an enemy, grant it +1|+1.",
           [ab("ally_kills", [buff("event_unit", 1, 1)])]),
    "s3": ("Blood Sport III", "When an ally kills an enemy, grant it +2|+1 and heal your Nexus 1. Round Start: Grant your strongest ally Challenger.",
           [ab("ally_kills", [buff("event_unit", 2, 1), heal("own_nexus", 1)]), rs(kw("strongest_ally", "challenger"))]),
    "s2": ("Pit Roar", "Round Start: Grant your champions +1|+0 this round.",
           [rs(buff("ally_champions", 1, 0, "round"))]),
    "s4": ("Fed to the Pit", "When an ally kills a unit, draw 1 (once each round). When you summon an ally with 3 or more Power, grant it Challenger.",
           [ab("ally_kills", [draw()], per_round=1),
            ab("ally_summoned", [kw("event_unit", "challenger")], [cmp({"stat": "power", "of": "event_unit"}, ">=", 3)])]),
    "s5": ("Pit Legend", "quick_attack", "Quick Attack", "", [], True),
}
D["ysolde"] = {
    "s1": ("Hoarfrost I", "Game Start: Count 1 countdown toward Ysolde's level-up. When an allied countdown ends, Frostbite the strongest enemy.",
           [gs(add("countdowns_completed", 1)), ab("ally_countdown_completes", [{"op": "frostbite", "target": "strongest_enemy"}])]),
    "s3": ("Hoarfrost III", "Game Start: Count 1 countdown toward Ysolde's level-up. Round Start: Advance your landmarks 1. When an allied countdown ends, Frostbite the strongest enemy and draw 1.",
           [gs(add("countdowns_completed", 1)), rs({"op": "advance_countdown", "target": "all_ally_landmarks", "amount": 1}),
            ab("ally_countdown_completes", [{"op": "frostbite", "target": "strongest_enemy"}, draw()])]),
    "s2": ("Bitter Wind", "When you Frostbite an enemy, deal 1 to it (twice each round).",
           [ab("enemy_frostbitten", [dmg("event_unit", 1)], per_round=2)]),
    "s4": ("Glacier Throne", "When an allied countdown ends, grant all allies +1|+1.",
           [ab("ally_countdown_completes", [buff("all_allies", 1, 1)])]),
    "s5": ("Winter Incarnate", "spellshield", "SpellShield", "", [], True),
}
D["tamsin"] = {
    "s1": ("Wind-Up I", "Game Start: Count 1 spell toward Tamsin's level-up and create a Ticking Shard in hand.",
           [gs(add("spells_cast", 1), create("base:ticking_shard"))]),
    "s3": ("Wind-Up III", "Game Start: Count 2 spells toward Tamsin's level-up. Round Start: Create a Ticking Shard in hand.",
           [gs(add("spells_cast", 2)), rs(create("base:ticking_shard"))]),
    "s2": ("Spare Springs", "Game Start: Also gain 2 spell mana.", [gs(spell_mana(2))]),
    "s4": ("Overwound", "When you cast a spell, deal 1 to the enemy Nexus and grant your champions +1|+0 (three times each round).",
           [ab("spell_cast", [dmg("enemy_nexus", 1), buff("ally_champions", 1, 0)], per_round=3)]),
    "s5": ("Grand Clockwork", "elusive", "Elusive", "", [], True),
}
D["corvin"] = {
    "s1": ("Restless Dead I", "Game Start: Summon a Bone Wisp. Count 1 allied and 1 enemy death toward Corvin's level-up.",
           [gs(summon("base:bone_wisp"), add("allies_died", 1), add("enemies_died", 1))]),
    "s3": ("Restless Dead III", "Game Start: Summon 2 Bone Wisps. Count 1 allied and 1 enemy death toward Corvin's level-up. When an ally dies, deal 1 to the weakest enemy (twice each round).",
           [gs(summon("base:bone_wisp", 2), add("allies_died", 1), add("enemies_died", 1)),
            ab("ally_dies", [dmg("weakest_enemy", 1)], per_round=2)]),
    "s2": ("Mourning Bell", "When an ally dies, heal your Nexus 1 (once each round).",
           [ab("ally_dies", [heal("own_nexus", 1)], per_round=1)]),
    "s4": ("Grave Tide", "When an ally dies, summon a Wisp (once each round). Round Start: Grant your champions +1|+1 if 3 or more allies have died this battle.",
           [ab("ally_dies", [summon("base:wisp")], per_round=1),
            rs(buff("ally_champions", 1, 1), conditions=[cmp(counter("allies_died"), ">=", 3)])]),
    "s5": ("Lord of Both Shores", "regeneration", "Regeneration", "", [], True),
}
D["nerra"] = {
    "s1": ("Undertow I", "Game Start: Count 1 Nexus strike toward Nerra's level-up. When an ally strikes the enemy Nexus, deal 1 to it (once each round).",
           [gs(add("nexus_strikes", 1)), ab("ally_strikes_nexus", [dmg("enemy_nexus", 1)], per_round=1)]),
    "s3": ("Undertow III", "Game Start: Count 1 Nexus strike toward Nerra's level-up. When an ally strikes the enemy Nexus, deal 1 to it (three times each round) and draw 1 (once each round).",
           [gs(add("nexus_strikes", 1)), ab("ally_strikes_nexus", [dmg("enemy_nexus", 1)], per_round=3),
            ab("ally_strikes_nexus", [draw()], per_round=1)]),
    "s2": ("Fair Winds", "Round Start: Grant your weakest ally Elusive.", [rs(kw("weakest_ally", "elusive"))]),
    "s4": ("Riptide Raiders", "When you summon an ally with 2 or less Power, grant it +1|+0 and Quick Attack.",
           [ab("ally_summoned", [buff("event_unit", 1, 0), kw("event_unit", "quick_attack")],
               [cmp({"stat": "power", "of": "event_unit"}, "<=", 2)])]),
    "s5": ("Admiral of Storms", "lifesteal", "Lifesteal", "", [], True),
}
D["kaito"] = {
    "s1": ("Inner Peace I", "Game Start: Add 1 Ascension. Round Start: Heal your Nexus 1 and your champions 2.",
           [gs(add("ascension", 1)), rs(heal("own_nexus", 1), heal("ally_champions", 2))]),
    "s3": ("Inner Peace III", "Game Start: Add 2 Ascension. Round Start: Heal your Nexus 1, add 1 Ascension and grant your champions +1|+0 this round.",
           [gs(add("ascension", 2)), rs(heal("own_nexus", 1), add("ascension", 1), buff("ally_champions", 1, 0, "round"))]),
    "s2": ("Mountain Air", "When you heal an ally, grant it +1|+0 (twice each round).",
           [ab("you_heal", [buff("event_unit", 1, 0)], [cmp({"stat": "health", "of": "event_unit"}, ">", 0)], per_round=2)]),
    "s4": ("Open Palm", "When your champion levels up, grant it +2|+2 and heal your Nexus 3.",
           [ab("champion_levels_up", [buff("event_unit", 2, 2), heal("own_nexus", 3)])]),
    "s5": ("Peak of the World", "barrier", "Barrier", "", [], True),
}
D["varek"] = {
    "s1": ("Proud Blade I", "Game Start: Add 1 Pride. Round Start: Grant your champions +1|+0 this round.",
           [gs(add("pride", 1)), rs(buff("ally_champions", 1, 0, "round"))]),
    "s3": ("Proud Blade III", "Game Start: Add 2 Pride. Round Start: Grant your champions +2|+0 this round. When an ally kills a unit, add 1 Pride.",
           [gs(add("pride", 2)), rs(buff("ally_champions", 2, 0, "round")), ab("ally_kills", [add("pride", 1)])]),
    "s2": ("Victor's Due", "When an ally kills a unit, heal your Nexus 1.", [ab("ally_kills", [heal("own_nexus", 1)])]),
    "s4": ("Ashen Honour", "When your champion attacks, grant it +2|+0 and Quick Attack this round.",
           [ab("ally_attacks", [buff("event_unit", 2, 0, "round"), kw("event_unit", "quick_attack", "round")], [IS_CHAMP])]),
    "s5": ("Unbowed Legend", "tough", "Tough", "", [], True),
}
D["gorm"] = {
    "s1": ("Full Larder I", "Game Start: Summon a Morsel and count 1 Morsel eaten toward Gorm's level-up.",
           [gs(summon("base:morsel"), add("morsels_eaten", 1))]),
    "s3": ("Full Larder III", "Game Start: Count 1 Morsel eaten toward Gorm's level-up. Round Start: Summon a Morsel.",
           [gs(add("morsels_eaten", 1)), rs(summon("base:morsel"))]),
    "s2": ("Second Helping", "When an ally dies, heal your Nexus 1 (twice each round).",
           [ab("ally_dies", [heal("own_nexus", 1)], per_round=2)]),
    "s4": ("Bottomless", "When you summon a Morsel, grant your champions +1|+1 (twice each round).",
           [ab("ally_summoned", [buff("ally_champions", 1, 1)], [is_card("base:morsel")], per_round=2)]),
    "s5": ("The Maw Opens", "overwhelm", "Overwhelm", "", [], True),
}
D["sorvane"] = {
    "s1": ("Iron Ranks I", "Game Start: Summon a Legion Soldier and count 1 ally death toward Sorvane's level-up.",
           [gs(summon("base:legion_soldier"), add("allies_died", 1))]),
    "s3": ("Iron Ranks III", "Game Start: Summon 2 Legion Soldiers and count 1 ally death toward Sorvane's level-up. When you summon a Legion Soldier, grant it +1|+0.",
           [gs(summon("base:legion_soldier", 2), add("allies_died", 1)),
            ab("ally_summoned", [buff("event_unit", 1, 0)], [is_card("base:legion_soldier")])]),
    "s2": ("Spoils of Rank", "When a Legion Soldier dies, draw 1 (once each round).",
           [ab("ally_dies", [draw()], [is_card("base:legion_soldier")], per_round=1)]),
    "s4": ("Iron Tide", "When an ally dies, grant your champions +1|+0 (three times each round).",
           [ab("ally_dies", [buff("ally_champions", 1, 0)], per_round=3)]),
    "s5": ("Empress Ascendant", "overwhelm", "Overwhelm", "", [], True),
}
D["specimen_v"] = {
    "s1": ("Recycler I", "Game Start: Add 1 Assimilated. When an allied Construct dies, draw 1 (once each round).",
           [gs(add("assimilated", 1)), ab("ally_dies", [draw()], [{"type": "event_card_subtype", "subtype": "construct"}], per_round=1)]),
    "s3": ("Recycler III", "Game Start: Add 1 Assimilated. When an allied Construct dies, draw 1 and grant your champions +1|+1 (twice each round).",
           [gs(add("assimilated", 1)), ab("ally_dies", [draw(), buff("ally_champions", 1, 1)], [{"type": "event_card_subtype", "subtype": "construct"}], per_round=2)]),
    "s2": ("Spare Parts", "Game Start: Summon a Lab Drone.", [gs(summon("base:lab_drone"))]),
    "s4": ("Overgrowth Protocol", "Round Start: Summon a Lab Drone. When an ally dies, grant your champions +1|+0 (twice each round).",
           [rs(summon("base:lab_drone")), ab("ally_dies", [buff("ally_champions", 1, 0)], per_round=2)]),
    "s5": ("Perfected", "lifesteal", "Lifesteal", "", [], True),
}
D["grask"] = {
    "s1": ("Battle Scars I", "Game Start: Add 1 Rage. When an ally survives damage, grant it +1|+0 this round.",
           [gs(add("rage", 1)), ab("ally_survives_damage", [buff("event_unit", 1, 0, "round")])]),
    "s3": ("Battle Scars III", "Game Start: Add 2 Rage. When an ally survives damage, grant it +1|+1.",
           [gs(add("rage", 2)), ab("ally_survives_damage", [buff("event_unit", 1, 1)])]),
    "s2": ("War Paint", "Round Start: Grant your champions +2|+0 this round.", [rs(buff("ally_champions", 2, 0, "round"))]),
    "s4": ("Red Mist", "When your champion survives damage, grant it +1|+1 and Overwhelm (twice each round).",
           [ab("ally_survives_damage", [buff("event_unit", 1, 1), kw("event_unit", "overwhelm")], [IS_CHAMP], per_round=2)]),
    "s5": ("Unchained Fury", "regeneration", "Regeneration", "", [], True),
}
D["velzhar"] = {
    "s1": ("Rift Whisper I", "Game Start: Add 1 Corruption. Round Start: Corrupt a random enemy.",
           [gs(add("corruption", 1)), rs(kw("random_enemy", "corrupted"))]),
    "s3": ("Rift Whisper III", "Game Start: Add 1 Corruption. Round Start: Corrupt the strongest enemy and a random enemy.",
           [gs(add("corruption", 1)), rs(kw("strongest_enemy", "corrupted"), kw("random_enemy", "corrupted"))]),
    "s2": ("Feeding Rift", "When a Corrupted enemy dies, draw 1 (once each round).",
           [ab("enemy_dies", [draw()], [has_kw("corrupted")], per_round=1)]),
    "s4": ("Rift Rot", "Round End: Deal 1 to each Corrupted enemy.",
           [re_(dict(dmg("all_enemies", 1), with_keyword="corrupted"))]),
    "s5": ("Born of the Rift", "spellshield", "SpellShield", "", [], True),
}
D["hessa"] = {
    "s1": ("Bright Anvil I", "Game Start: Count 2 Forges toward Hessa's level-up. Round Start: Forge your strongest ally 1.",
           [gs(add("forges", 2)), rs({"op": "forge", "target": "strongest_ally", "amount": 1})]),
    "s3": ("Bright Anvil III", "Game Start: Count 2 Forges toward Hessa's level-up. Round Start: Forge your strongest ally 2 and your weakest ally 1.",
           [gs(add("forges", 2)), rs({"op": "forge", "target": "strongest_ally", "amount": 2}, {"op": "forge", "target": "weakest_ally", "amount": 1})]),
    "s2": ("Fresh Steel", "Game Start: Create a Hearthsteel Hammer in hand.", [gs(create("base:hearthsteel_hammer"))]),
    "s4": ("Living Steel", "When you Forge an ally, grant it +0|+1 and Tough (three times each round).",
           [ab("ally_forged", [buff("event_unit", 0, 1), kw("event_unit", "tough")], per_round=3)]),
    "s5": ("Bellowmaster's Pride", "quick_attack", "Quick Attack", "", [], True),
}
D["mirela"] = {
    "s1": ("Starlit Sight I", "Game Start: Count 1 Foresee toward Mirela's level-up. When you Foresee, draw 1 (once each round).",
           [gs(add("foresees", 1)), ab("foreseen", [draw()], per_round=1)]),
    "s3": ("Starlit Sight III", "Game Start: Count 2 Foresees toward Mirela's level-up. When you Foresee, draw 1 and grant your strongest ally +1|+1 (once each round).",
           [gs(add("foresees", 2)), ab("foreseen", [draw(), buff("strongest_ally", 1, 1)], per_round=1)]),
    "s2": ("Guiding Star", "Game Start: Conjure a spell that costs 3 or less.",
           [gs({"op": "conjure", "card_type": "spell", "max_cost": 3})]),
    "s4": ("Written in Stars", "When you Foresee, grant all allies +1|+0 this round and deal 1 to the enemy Nexus (twice each round).",
           [ab("foreseen", [buff("all_allies", 1, 0, "round"), dmg("enemy_nexus", 1)], per_round=2)]),
    "s5": ("Starbound Fate", "spellshield", "SpellShield", "", [], True),
}
D["lio"] = {
    "s1": ("Echo I", "Game Start: Count 1 spell toward Lio's level-up and create a Spark in hand. The first spell you cast each battle is cast again.",
           [gs(add("spells_cast", 1), create("base:spark")), ab("spell_cast", [{"op": "copy_spell"}], per_game=1)]),
    "s3": ("Echo III", "Game Start: Count 2 spells toward Lio's level-up and create a Spark in hand. The first spell you cast each battle is cast again. When you cast a spell, grant your champions +1|+1 this round.",
           [gs(add("spells_cast", 2), create("base:spark")), ab("spell_cast", [{"op": "copy_spell"}], per_game=1),
            ab("spell_cast", [buff("ally_champions", 1, 1, "round")])]),
    "s2": ("Rehearsal", "Game Start: Create a Chant of Echoes in hand.", [gs(create("base:chant_of_echoes"))]),
    "s4": ("Resonance", "When you cast a spell, deal 1 to the weakest enemy (twice each round).",
           [ab("spell_cast", [dmg("weakest_enemy", 1)], per_round=2)]),
    "s5": ("Voice of Echoes", "spellshield", "SpellShield", "", [], True),
}
D["rhoswen"] = {
    "s1": ("Night Vigil I", "Game Start: Count 1 block toward Rhoswen's level-up. When an ally blocks, grant it +0|+2 this round.",
           [gs(add("blocks", 1)), ab("ally_blocks", [buff("event_unit", 0, 2, "round")])]),
    "s3": ("Night Vigil III", "Game Start: Count 2 blocks toward Rhoswen's level-up. When an ally blocks, grant it +1|+2 this round. The first time each round, also heal your Nexus 1.",
           [gs(add("blocks", 2)), ab("ally_blocks", [buff("event_unit", 1, 2, "round")]), ab("ally_blocks", [heal("own_nexus", 1)], per_round=1)]),
    "s2": ("Sentry Post", "Game Start: Summon a Watchful Sentry.", [gs(summon("base:watchful_sentry"))]),
    "s4": ("Unbroken Line", "When you summon an ally, grant it +0|+2.", [ab("ally_summoned", [buff("event_unit", 0, 2)])]),
    "s5": ("Lantern of the Watch", "regeneration", "Regeneration", "", [], True),
}
D["tova"] = {
    "s1": ("Rally Cry I", "Game Start: Add 1 Command. When an ally attacks, grant it +1|+0 this round (twice each round).",
           [gs(add("command", 1)), ab("ally_attacks", [buff("event_unit", 1, 0, "round")], per_round=2)]),
    "s3": ("Rally Cry III", "Game Start: Add 2 Command. When an ally attacks, grant it +1|+1 this round (three times each round).",
           [gs(add("command", 2)), ab("ally_attacks", [buff("event_unit", 1, 1, "round")], per_round=3)]),
    "s2": ("Colour Guard", "Game Start: Summon a Banner Squire.", [gs(summon("base:banner_squire"))]),
    "s4": ("Warband", "Round Start: Grant all allies +1|+0 this round. The first time an ally attacks each round, draw 1.",
           [rs(buff("all_allies", 1, 0, "round")), ab("ally_attacks", [draw()], per_round=1)]),
    "s5": ("Harrow Standard", "overwhelm", "Overwhelm", "", [], True),
}
D["skarn"] = {
    "s1": ("Pick Through I", "Game Start: Count 1 discard toward Skarn's level-up. When you discard a card, draw 1 (once each round).",
           [gs(add("cards_discarded", 1)), ab("card_discarded", [draw()], per_round=1)]),
    "s3": ("Pick Through III", "Game Start: Count 2 discards toward Skarn's level-up. When you discard a card, draw 1 and grant your strongest ally +1|+0 (twice each round).",
           [gs(add("cards_discarded", 2)), ab("card_discarded", [draw(), buff("strongest_ally", 1, 0)], per_round=2)]),
    "s2": ("Pockets Full", "Game Start: Create a Rummage in hand.", [gs(create("base:rummage"))]),
    "s4": ("Scrapheap Titan", "When you discard a card, grant your champions +1|+1 (three times each round).",
           [ab("card_discarded", [buff("ally_champions", 1, 1)], per_round=3)]),
    "s5": ("Scrap Crown", "quick_attack", "Quick Attack", "", [], True),
}
D["oren"] = {
    "s1": ("Many Faces I", "Game Start: Add 2 masks worn.", [gs(add("masks_worn", 2))]),
    "s3": ("Many Faces III", "Game Start: Add 3 masks worn and create a Spirit Call in hand.",
           [gs(add("masks_worn", 3), create("base:spirit_call"))]),
    "s2": ("Spirit Paint", "Round Start: Grant your champions +1|+1 this round.", [rs(buff("ally_champions", 1, 1, "round"))]),
    "s4": ("Wild Kin", "When you summon an ally, grant it +1|+0 and one of Quick Attack, Elusive or Tough at random.",
           [ab("ally_summoned", [buff("event_unit", 1, 0),
                                 {"op": "choose_random", "options": [[kw("event_unit", "quick_attack")], [kw("event_unit", "elusive")], [kw("event_unit", "tough")]]}])]),
    "s5": ("Mask of Masks", "overwhelm", "Overwhelm", "", [], True),
}
D["brisa"] = {
    "s1": ("Hearthlight I", "Game Start: Add 1 Bond. When you cast a spell on an ally, heal your Nexus 1 and grant it +0|+1 (once each round).",
           [gs(add("bond", 1)), ab("spell_cast", [heal("own_nexus", 1), buff("event_unit", 0, 1)], [IS_ALLY], per_round=1)]),
    "s3": ("Hearthlight III", "Game Start: Add 2 Bond. When you cast a spell on an ally, heal your Nexus 1 and grant it +1|+1 (twice each round).",
           [gs(add("bond", 2)), ab("spell_cast", [heal("own_nexus", 1), buff("event_unit", 1, 1)], [IS_ALLY], per_round=2)]),
    "s2": ("Packed Lunch", "Game Start: Create a Warm Meal in hand.", [gs(create("base:warm_meal"))]),
    "s4": ("Hearthbond", "When you heal an ally, grant it +1|+1 (twice each round).",
           [ab("you_heal", [buff("event_unit", 1, 1)], [cmp({"stat": "health", "of": "event_unit"}, ">", 0)], per_round=2)]),
    "s5": ("Hearthwarden's Oath", "lifesteal", "Lifesteal", "", [], True),
}
D["idris"] = {
    "s1": ("Torn Pages I", "Game Start: Your opponent discards the top 2 cards of their deck (they count as pages unwritten).",
           [gs({"op": "mill", "side": "enemy", "amount": 2}, add("pages_unwritten", 2))]),
    "s3": ("Torn Pages III", "Game Start: Your opponent discards the top 3 cards of their deck (they count as pages unwritten). Create a Blot Out in hand.",
           [gs({"op": "mill", "side": "enemy", "amount": 3}, add("pages_unwritten", 3), create("base:blot_out"))]),
    "s2": ("Marginalia", "Game Start: Also draw 1.", [gs(draw())]),
    "s4": ("Silent Archive", "Round Start: If your opponent has 12 or fewer cards in their deck, grant all allies +1|+1.",
           [rs(buff("all_allies", 1, 1), conditions=[cmp(count("enemy_deck"), "<=", 12)])]),
    "s5": ("Last Reader", "elusive", "Elusive", "", [], True),
}
D["sefa"] = {
    "s1": ("Kindled Wick I", "Game Start: Add 1 Rekindled. When an ally dies, heal your Nexus 1 (once each round).",
           [gs(add("rekindled", 1)), ab("ally_dies", [heal("own_nexus", 1)], per_round=1)]),
    "s3": ("Kindled Wick III", "Game Start: Add 2 Rekindled. When an ally dies, heal your Nexus 1 and grant your champions +1|+0 (twice each round).",
           [gs(add("rekindled", 2)), ab("ally_dies", [heal("own_nexus", 1), buff("ally_champions", 1, 0)], per_round=2)]),
    "s2": ("Lantern Bearer", "Game Start: Summon a Kindling Acolyte.", [gs(summon("base:kindling_acolyte"))]),
    "s4": ("Ember Return", "When you summon an ally, if an ally has died this battle, grant it +1|+1.",
           [ab("ally_summoned", [buff("event_unit", 1, 1)], [cmp(counter("allies_died"), ">=", 1)])]),
    "s5": ("Undimmed Flame", "deathless", "Deathless", "", [], True),
}
D["hollis"] = {
    "s1": ("First Stone I", "Game Start: Create a Waymarker Stone in hand and add 1 Cornerstone.",
           [gs(create("base:waymarker_stone"), add("cornerstones", 1))]),
    "s3": ("First Stone III", "Game Start: Create 2 Waymarker Stones in hand and add 1 Cornerstone. When you play a landmark, heal your Nexus 1 and draw 1 (once each round).",
           [gs(create("base:waymarker_stone", 2), add("cornerstones", 1)),
            ab("card_played", [heal("own_nexus", 1), draw()], [{"type": "event_card_type", "card_type": "landmark"}], per_round=1)]),
    "s2": ("Quarry Rights", "Waymarker Stones cost 1 less this battle.", [gs(cheaper("base:waymarker_stone"))]),
    "s4": ("Raise the Walls", "Round Start: Grant all allies +1|+0 this round for each landmark you have (up to +3).",
           [rs(buff("all_allies", {"min": [3, count("landmarks")]}, 0, "round"), conditions=[cmp(count("landmarks"), ">=", 1)])]),
    "s5": ("Keeper of Cairns", "regeneration", "Regeneration", "", [], True),
}
D["vesna"] = {
    "s1": ("Kindling I", "Game Start: Count 1 discard toward Vesna's level-up and create a Burn the Notes in hand.",
           [gs(add("cards_discarded", 1), create("base:burn_the_notes"))]),
    "s3": ("Kindling III", "Game Start: Count 2 discards toward Vesna's level-up and create a Burn the Notes in hand. When you discard a card, deal 1 to the enemy Nexus (twice each round).",
           [gs(add("cards_discarded", 2), create("base:burn_the_notes")), ab("card_discarded", [dmg("enemy_nexus", 1)], per_round=2)]),
    "s2": ("Fanned Flames", "When you discard a card, grant your strongest ally +1|+0 (once each round).",
           [ab("card_discarded", [buff("strongest_ally", 1, 0)], per_round=1)]),
    "s4": ("Ash Choir", "Round Start: Discard your cheapest card, then draw 2.",
           [rs({"op": "discard", "amount": 1, "pick": "cheapest"}, draw(2), conditions=[cmp(count("hand"), ">=", 1)])]),
    "s5": ("Kindled Voice", "quick_attack", "Quick Attack", "", [], True),
}
D["caius"] = {
    "s1": ("Facets I", "Game Start: Add 1 Refraction and create a Glint Dart in hand.",
           [gs(add("refractions", 1), create("base:glint_dart"))]),
    "s3": ("Facets III", "Game Start: Add 2 Refractions and create 2 Glint Darts in hand.",
           [gs(add("refractions", 2), create("base:glint_dart", 2))]),
    "s2": ("Polished Lens", "Game Start: Also gain 2 spell mana.", [gs(spell_mana(2))]),
    "s4": ("Lens Storm", "The first spell you cast each round is cast again.",
           [ab("spell_cast", [{"op": "copy_spell"}], per_round=1)]),
    "s5": ("Thousand Panes", "spellshield", "SpellShield", "", [], True),
}
D["tibbet"] = {
    "s1": ("Burrow Call I", "Game Start: Summon a Thistling and count 1 Thistling called toward Tibbet's level-up.",
           [gs(summon("base:thistling"), add("thistlings_called", 1))]),
    "s3": ("Burrow Call III", "Game Start: Summon 2 Thistlings and count 2 Thistlings called toward Tibbet's level-up. When you summon a Thistling, grant it +1|+0.",
           [gs(summon("base:thistling", 2), add("thistlings_called", 2)),
            ab("ally_summoned", [buff("event_unit", 1, 0)], [is_card("base:thistling")])]),
    "s2": ("Hedge Warren", "When you summon a Thistling, grant it +0|+1.",
           [ab("ally_summoned", [buff("event_unit", 0, 1)], [is_card("base:thistling")])]),
    "s4": ("Burrow Lords", "Round Start: If you have 4 or more allies, grant all allies +1|+1.",
           [rs(buff("all_allies", 1, 1), conditions=[cmp(count("allies"), ">=", 4)])]),
    "s5": ("Thousand Burrows", "elusive", "Elusive", "", [], True),
}
D["rosalind"] = {
    "s1": ("Opening Bar I", "Game Start: Add 2 Harmony.", [gs(add("harmony", 2))]),
    "s3": ("Opening Bar III", "Game Start: Add 3 Harmony. Round Start: If Rosalind is in Dirge or Requiem, gain 1 spell mana; in Anthem or Crescendo, grant your weakest ally +1|+1.",
           [gs(add("harmony", 3)),
            rs(spell_mana(1), conditions=[on_board("base:rosalind_dirge", "base:rosalind_dirge_2")]),
            rs(buff("weakest_ally", 1, 1), conditions=[on_board("base:rosalind", "base:rosalind_2")])]),
    "s2": ("Warm-Up", "When you play a unit, grant it +0|+1.",
           [ab("card_played", [buff("event_unit", 0, 1)], [{"type": "event_card_type", "card_type": "unit"}])]),
    "s4": ("Encore", "When you cast a spell, grant your strongest ally +1|+1 (once each round).",
           [ab("spell_cast", [buff("strongest_ally", 1, 1)], per_round=1)]),
    "s5": ("Standing Ovation", "lifesteal", "Lifesteal", "", [], True),
}
D["hesper"] = {
    "s1": ("Stored Spark I", "Game Start: Add 3 Charge.", [gs(add("charge", 3))]),
    "s3": ("Stored Spark III", "Game Start: Add 4 Charge and create an Open the Lamp in hand.",
           [gs(add("charge", 4), create("base:open_the_lamp"))]),
    "s2": ("Lamp Oil", "Round Start: Add 1 Charge.", [rs(add("charge", 1))]),
    "s4": ("Lightning Rod", "When you cast a spell, deal 1 to the strongest enemy (twice each round).",
           [ab("spell_cast", [dmg("strongest_enemy", 1)], per_round=2)]),
    "s5": ("Lamp Unbound", "spellshield", "SpellShield", "", [], True),
}
D["garrow"] = {
    "s1": ("Lone Watch I", "Game Start: Draw a Garrow Thane from your deck and add 1 Vigil.",
           [gs(draw(1, "base:garrow"), add("vigil", 1))]),
    "s3": ("Lone Watch III", "Game Start: Draw a Garrow Thane from your deck and add 1 Vigil. Round Start: If you have exactly 1 ally, grant it +2|+2.",
           [gs(draw(1, "base:garrow"), add("vigil", 1)), rs(buff("all_allies", 2, 2), conditions=[cmp(count("allies"), "==", 1)])]),
    "s2": ("Summit Path", "Game Start: Draw a Cairn Oath from your deck.", [gs(draw(1, "base:cairn_oath"))]),
    "s4": ("Mountain's Patience", "Round Start: If you have exactly 1 ally, grant it Barrier this round and heal it 3.",
           [rs(kw("all_allies", "barrier", "round"), heal("all_allies", 3), conditions=[cmp(count("allies"), "==", 1)])]),
    "s5": ("The Pass Unbroken", "regeneration", "Regeneration", "", [], False),
}
D["ilse"] = {
    "s1": ("Morning Star I", "Game Start: Add 1 Dawn. Round Start: Reduce the cost of the costliest card in your hand by 1.",
           [gs(add("dawns", 1)), rs({"op": "reduce_cost", "cards": "costliest_hand_card", "amount": 1})]),
    "s3": ("Morning Star III", "Game Start: Add 2 Dawns. Round Start: Reduce the cost of the costliest card in your hand by 1. When you play your first card each round, draw 1.",
           [gs(add("dawns", 2)), rs({"op": "reduce_cost", "cards": "costliest_hand_card", "amount": 1}),
            ab("card_played", [draw()], [FIRST_CARD])]),
    "s2": ("Early Riser", "Round Start: Grant your champions +1|+0 this round.", [rs(buff("ally_champions", 1, 0, "round"))]),
    "s4": ("Morning Chorus", "When you play your first card each round, grant all allies +1|+1 this round.",
           [ab("card_played", [buff("all_allies", 1, 1, "round")], [FIRST_CARD])]),
    "s5": ("Morning Bell", "quick_attack", "Quick Attack", "", [], True),
}
D["kettu"] = {
    "s1": ("Deep Roots I", "Game Start: Gain 1 mana gem.", [gs(gem(1))]),
    "s3": ("Deep Roots III", "Game Start: Gain 1 mana gem and draw 1.", [gs(gem(1), draw())]),
    "s2": ("High Pasture", "Round Start: If you have 8 or more mana gems, draw 1.",
           [rs(draw(), conditions=[cmp(count("gems"), ">=", 8)])]),
    "s4": ("Stone Patience", "When you play a unit that costs 6 or more, grant it +2|+2.",
           [ab("card_played", [buff("event_unit", 2, 2)], [{"type": "event_card_type", "card_type": "unit"}, cmp({"event_cost": True}, ">=", 6)])]),
    "s5": ("Mountain Awake", "regeneration", "Regeneration", "", [], True),
}
D["aldous"] = {
    "s1": ("Old Debts I", "Game Start: Add 3 Toll.", [gs(add("toll", 3))]),
    "s3": ("Old Debts III", "Game Start: Add 4 Toll. Round Start: If your Nexus has 12 or less, draw 1 and grant your allies +1|+0 this round.",
           [gs(add("toll", 4)), rs(draw(), buff("all_allies", 1, 0, "round"), conditions=[cmp({"nexus": "own"}, "<=", 12)])]),
    "s2": ("Grey Cloaks", "When you summon an ally, grant it Gloom.", [ab("ally_summoned", [kw("event_unit", "gloom")])]),
    "s4": ("Debt Collector", "Round End: If your Nexus has 10 or less, heal it 2 and draw 1.",
           [re_(heal("own_nexus", 2), draw(), conditions=[cmp({"nexus": "own"}, "<=", 10)])]),
    "s5": ("Debt Unpaid", "overwhelm", "Overwhelm", "", [], True),
}
D["mordaunt"] = {
    "s1": ("Fog Shepherd I", "Game Start: Add 1 Dread and create a Fog Lullaby in hand.",
           [gs(add("dread", 1), create("base:fog_lullaby"))]),
    "s3": ("Fog Shepherd III", "Game Start: Add 1 Dread and create a Fog Lullaby in hand. Round Start: Grant your weakest ally Fearsome and +1|+0.",
           [gs(add("dread", 1), create("base:fog_lullaby")), rs(kw("weakest_ally", "fearsome"), buff("weakest_ally", 1, 0))]),
    "s2": ("Lullaby Hum", "Fog Lullabies cost 1 less this battle.", [gs(cheaper("base:fog_lullaby"))]),
    "s4": ("Nightmare Herd", "When an ally with Fearsome strikes the enemy Nexus, draw 1 (once each round).",
           [ab("ally_strikes_nexus", [draw()], [has_kw("fearsome")], per_round=1)]),
    "s5": ("The Long Night", "overwhelm", "Overwhelm", "", [], True),
}
D["corra"] = {
    "s1": ("Treasure Sense I", "Game Start: Add 1 Hoard and draw 1.", [gs(add("hoard", 1), draw())]),
    "s3": ("Treasure Sense III", "Game Start: Add 1 Hoard and draw 2. Round End: If you have 5 or more cards in hand, heal your Nexus 2.",
           [gs(add("hoard", 1), draw(2)), re_(heal("own_nexus", 2), conditions=[cmp(count("hand"), ">=", 5)])]),
    "s2": ("Pocket Change", "Round Start: If you have 3 or fewer cards in hand, draw 1.",
           [rs(draw(), conditions=[cmp(count("hand"), "<=", 3)])]),
    "s4": ("Glittering Pile", "Round Start: Grant all allies +1|+0 this round for every 3 cards in your hand.",
           [rs(buff("all_allies", {"div": [count("hand"), 3]}, 0, "round"), conditions=[cmp(count("hand"), ">=", 3)])]),
    "s5": ("Keeper of Debts", "tough", "Tough", "", [], True),
}
D["liesl"] = {
    "s1": ("First Thread I", "Game Start: Count 2 cards created toward Liesl's level-up and create a Loose Thread in hand.",
           [gs(add("cards_created", 2), create("base:loose_thread"))]),
    "s3": ("First Thread III", "Game Start: Count 2 cards created toward Liesl's level-up and Conjure a spell that costs 2 or less. The first time you create a card each round, grant your strongest ally +1|+1.",
           [gs(add("cards_created", 2), {"op": "conjure", "card_type": "spell", "max_cost": 2}),
            ab("card_created", [buff("strongest_ally", 1, 1)], per_round=1)]),
    "s2": ("Spare Spool", "Game Start: Create a Loose Thread in hand.", [gs(create("base:loose_thread"))]),
    "s4": ("Endless Weave", "Round End: Create a Loose Thread in hand. When you create a card, grant your champions +1|+0 (twice each round).",
           [re_(create("base:loose_thread")), ab("card_created", [buff("ally_champions", 1, 0)], per_round=2)]),
    "s5": ("Weaver of Mornings", "spellshield", "SpellShield", "", [], True),
}
D["maren"] = {
    "s1": ("Clean Water I", "Game Start: Add 2 Mended and create a Poultice in hand.",
           [gs(add("mended", 2), create("base:poultice"))]),
    "s3": ("Clean Water III", "Game Start: Add 2 Mended and create a Poultice in hand. The first time you heal each round, draw 1.",
           [gs(add("mended", 2), create("base:poultice")), ab("you_heal", [draw()], per_round=1)]),
    "s2": ("Spring Rain", "Round Start: Heal your Nexus 1.", [rs(heal("own_nexus", 1))]),
    "s4": ("Tidal Mercy", "Round End: Heal all allies 1 and grant them +0|+1.",
           [re_(heal("all_allies", 1), buff("all_allies", 0, 1))]),
    "s5": ("The Water Answers", "regeneration", "Regeneration", "", [], True),
}
D["anselm"] = {
    "s1": ("Homeward I", "Game Start: Add 1 Return and create a Turning Tide in hand.",
           [gs(add("returns", 1), create("base:turning_tide"))]),
    "s3": ("Homeward III", "Game Start: Add 1 Return and create a Turning Tide in hand. When you summon an ally, grant it +1|+1 (once each round).",
           [gs(add("returns", 1), create("base:turning_tide")), ab("ally_summoned", [buff("event_unit", 1, 1)], per_round=1)]),
    "s2": ("Harbour Pilot", "Turning Tides cost 1 less this battle.", [gs(cheaper("base:turning_tide"))]),
    "s4": ("Homecoming", "When you summon an ally, deal 1 to the strongest enemy (twice each round).",
           [ab("ally_summoned", [dmg("strongest_enemy", 1)], per_round=2)]),
    "s5": ("High Tide", "elusive", "Elusive", "", [], True),
}
D["oswin"] = {
    "s1": ("Sinking Hymn I", "Game Start: Toss 4.", [gs({"op": "toss", "amount": 4})]),
    "s3": ("Sinking Hymn III", "Game Start: Toss 6. Round Start: If your deck has 15 or fewer cards, grant your strongest ally +2|+2.",
           [gs({"op": "toss", "amount": 6}), rs(buff("strongest_ally", 2, 2), conditions=[cmp(count("deck"), "<=", 15)])]),
    "s2": ("Ballast", "When you summon an ally with Deep, grant it +1|+1.",
           [ab("ally_summoned", [buff("event_unit", 1, 1)], [has_kw("deep")])]),
    "s4": ("Drowned Hymn", "When an ally with Deep attacks, deal 1 to the enemy Nexus (twice each round).",
           [ab("ally_attacks", [dmg("enemy_nexus", 1)], [has_kw("deep")], per_round=2)]),
    "s5": ("The Bell Below", "overwhelm", "Overwhelm", "", [], True),
}


# ---------- Expansion 1 ----------
def mark_random_sigil():
    """One of Orrin's seven sigils at random (a sigil holds 2 marks; a full one is skipped)."""
    opts = []
    for s in ["blood", "ward", "ember", "tide", "crown", "star", "ash"]:
        c = [cmp(counter("sigil_" + s), "<=", 1)]
        opts.append([dict(add("marks", 1), conditions=c), dict(add("sigil_" + s, 1), conditions=c)])
    return {"op": "choose_random", "options": opts}


MARKED = [has_kw("vulnerable")]
DEBTS = {"add": [counter("owes_blood"), counter("owes_hunger"), counter("owes_stone")]}
XD = {}
XD["wynn"] = {
    "s1": ("Lucky Start I", "Game Start: Add 6 Fortune.", [gs(add("fortune", 6))]),
    "s3": ("Lucky Start III", "Game Start: Add 8 Fortune and create a Loaded Bone in hand.",
           [gs(add("fortune", 8), create(X + ":loaded_bone"))]),
    "s2": ("Pocket Dice", "Game Start: Create a Loaded Bone in hand.", [gs(create(X + ":loaded_bone"))]),
    "s4": ("House Edge", "When you play a card, grant your champions +1|+0 this round (three times each round). Once per battle, Round End: with 15 to 20 Fortune, it becomes 21.",
           [ab("card_played", [buff("ally_champions", 1, 0, "round")], per_round=3),
            re_(add("fortune", {"sub": [21, counter("fortune")]}),
                conditions=[cmp(counter("fortune"), ">=", 15), cmp(counter("fortune"), "<=", 20)]) | {"restriction": {"per_game": 1}}]),
    "s5": ("The House Always Wins", "lifesteal", "Lifesteal", "", [], True),
}
XD["twins"] = {
    "s1": ("Twin Bond I", "Game Start: Draw Ilka from your deck and add 1 Hunt.",
           [gs(draw(1, X + ":ilka"), add("hunt", 1))]),
    "s3": ("Twin Bond III", "Game Start: Draw Corwen and Ilka from your deck and add 2 Hunt.",
           [gs(draw(1, X + ":corwen"), draw(1, X + ":ilka"), add("hunt", 2))]),
    "s2": ("Shared Shield", "Round Start: Grant your champions +0|+1.", [rs(buff("ally_champions", 0, 1))]),
    "s4": ("Bound by Blood", "When you summon a champion, grant your champions +1|+1.",
           [ab("ally_summoned", [buff("ally_champions", 1, 1)], [IS_CHAMP])]),
    "s5": ("Two Crowns", "tough", "Tough", "", [], False),
}
XD["orrin"] = {
    "s1": ("Open Door I", "Game Start: Begin the Door and mark a random sigil.",
           [gs({"op": "gain_power", "power_id": X + ":power_the_door", "unique": True}, mark_random_sigil())]),
    "s3": ("Open Door III", "Game Start: Begin the Door and mark 2 random sigils.",
           [gs({"op": "gain_power", "power_id": X + ":power_the_door", "unique": True}, mark_random_sigil(), mark_random_sigil())]),
    "s2": ("Fresh Ink", "Game Start: Create a Wet Ink in hand.", [gs(create(X + ":wet_ink"))]),
    "s4": ("Half-Open", "Round Start: If 7 or more marks are set, grant all allies +1|+1 this round.",
           [rs(buff("all_allies", 1, 1, "round"), conditions=[cmp(counter("marks"), ">=", 7)])]),
    "s5": ("The Door Ajar", "spellshield", "SpellShield", "", [], True),
}
XD["severine"] = {
    "s1": ("Signed in Red I", "Game Start: Create a Pact of Blades in hand and count 1 Oath kept toward Severine's level-up.",
           [gs(create(X + ":pact_of_blades"), add("oaths_kept", 1))]),
    "s3": ("Signed in Red III", "Game Start: Create a random Pact in hand and count 1 Oath kept toward Severine's level-up. Round Start: If you owe 1 or more Debts, gain 1 spell mana and grant your champions +1|+1 this round.",
           [gs({"op": "choose_random", "options": [[create(X + ":pact_of_blades")], [create(X + ":pact_of_plenty")], [create(X + ":pact_of_stone")]]},
               add("oaths_kept", 1)),
            rs(spell_mana(1), buff("ally_champions", 1, 1, "round"), conditions=[cmp(DEBTS, ">=", 1)])]),
    "s2": ("Fine Print", "Game Start: Create a Pact of Blades in hand.", [gs(create(X + ":pact_of_blades"))]),
    "s4": ("Collateral", "Round Start: Heal your Nexus 1 for each Debt you owe.",
           [rs(heal("own_nexus", DEBTS), conditions=[cmp(DEBTS, ">=", 1)])]),
    "s5": ("Holder of Every Note", "lifesteal", "Lifesteal", "", [], True),
}


def learn(keyword):
    c = [cmp(counter("learned_" + keyword, ) | {"scope": "adventure"}, "<=", 0)]
    return [dict(add("lessons", 1), conditions=c), dict(add("learned_" + keyword, 1), scope="adventure", conditions=c)]


XD["nim"] = {
    "s1": ("First Lesson I", "Game Start: Nim learns Tough (if it doesn't know it yet).", [gs(*learn("tough"))]),
    "s3": ("First Lesson III", "Game Start: Nim learns Tough, Quick Attack and Overwhelm (if it doesn't know them yet).",
           [gs(*learn("tough"), *learn("quick_attack"), *learn("overwhelm"))]),
    "s2": ("Kiln Fire", "Game Start: Create a Kiln Lesson in hand.", [gs(create(X + ":kiln_lesson"))]),
    "s4": ("Quick Study", "When an enemy dies, grant your champions +1|+1 (twice each round).",
           [ab("enemy_dies", [buff("ally_champions", 1, 1)], per_round=2)]),
    "s5": ("Half-Formed No More", "barrier", "Barrier", "", [], True),
}
XD["sola"] = {
    "s1": ("Grafter's Kit I", "Game Start: Create a Grafting Knife in hand and add 1 Graft.",
           [gs(create(X + ":grafting_knife"), add("grafts", 1))]),
    "s3": ("Grafter's Kit III", "Game Start: Create a Grafting Knife in hand, summon a Budding Sapling and add 1 Graft. When you Graft, draw 1 (once each round).",
           [gs(create(X + ":grafting_knife"), summon(X + ":budding_sapling"), add("grafts", 1)), ab("ally_grafted", [draw()], per_round=1)]),
    "s2": ("Seedbed", "Game Start: Summon a Budding Sapling.", [gs(summon(X + ":budding_sapling"))]),
    "s4": ("Rootweave", "When you Graft, grant the receiver +2|+2.", [ab("ally_grafted", [buff("event_unit", 2, 2)])]),
    "s5": ("Six-Fruit Warden", "regeneration", "Regeneration", "", [], True),
}
XD["dagny"] = {
    "s1": ("Horn Call I", "Game Start: Summon a Horn-Bearer and add 1 Gallop.",
           [gs(summon(X + ":horn_bearer"), add("gallops", 1))]),
    "s3": ("Horn Call III", "Game Start: Summon a Horn-Bearer and a Steppe Outrider and add 1 Gallop. When an ally attacks, grant it +1|+0 this round (twice each round).",
           [gs(summon(X + ":horn_bearer"), summon(X + ":steppe_outrider"), add("gallops", 1)),
            ab("ally_attacks", [buff("event_unit", 1, 0, "round")], per_round=2)]),
    "s2": ("Saddle Up", "Round Start: Grant your champions +1|+0 this round.", [rs(buff("ally_champions", 1, 0, "round"))]),
    "s4": ("Stampede", "The first time an ally attacks each round, draw 1 and grant all allies +0|+1 this round.",
           [ab("ally_attacks", [draw(), buff("all_allies", 0, 1, "round")], per_round=1)]),
    "s5": ("Thunder of the Steppe", "overwhelm", "Overwhelm", "", [], True),
}
XD["quenna"] = {
    "s1": ("Price on Their Heads I", "Game Start: Add 1 Bounty. When a marked enemy dies, gain 1 adventure gold.",
           [gs(add("bounties", 1)), ab("enemy_dies", [{"op": "gain_gold", "amount": 1}], MARKED)]),
    "s3": ("Price on Their Heads III", "Game Start: Add 1 Bounty and create a Dead or Alive in hand. When a marked enemy dies, gain 1 adventure gold and draw 1 (once each round).",
           [gs(add("bounties", 1)), gs(create(X + ":dead_or_alive")), ab("enemy_dies", [{"op": "gain_gold", "amount": 1}], MARKED),
            ab("enemy_dies", [draw()], MARKED, per_round=1)]),
    "s2": ("Posted Notice", "Game Start: Create a Wanted Poster in hand.", [gs(create(X + ":wanted_poster"))]),
    "s4": ("Dead or Alive", "When a marked enemy dies, grant all allies +1|+0 and your champions another +1|+1.",
           [ab("enemy_dies", [buff("all_allies", 1, 0), buff("ally_champions", 1, 1)], MARKED)]),
    "s5": ("Every Name Collected", "quick_attack", "Quick Attack", "", [], True),
}
XD["juniper"] = {
    "s1": ("Tinker's Kit I", "Game Start: Add 1 Flurry and create a Spare Cog in hand.",
           [gs(add("flurries", 1), create(X + ":spare_cog"))]),
    "s3": ("Tinker's Kit III", "Game Start: Add 1 Flurry and create a Spare Cog and a Clockspring in hand. Round Start: Create a Spare Cog in hand.",
           [gs(add("flurries", 1), create(X + ":spare_cog"), create(X + ":clockspring")), rs(create(X + ":spare_cog"))]),
    "s2": ("Oiled Gears", "Game Start: Create a Spare Cog in hand.", [gs(create(X + ":spare_cog"))]),
    "s4": ("Wound Tight", "When you play your 3rd card in a round, grant all allies +1|+0 this round.",
           [ab("card_played", [buff("all_allies", 1, 0, "round")], [cmp(counter("cards_played_round"), "==", 3)])]),
    "s5": ("The Mainspring", "elusive", "Elusive", "", [], True),
}
XD["tansy"] = {
    "s1": ("Quick Hands I", "Game Start: Filch 2 from the top of the enemy deck.",
           [gs({"op": "steal_card", "from": "deck", "amount": 2})]),
    "s3": ("Quick Hands III", "Game Start: Filch 3 from the top of the enemy deck. Round Start: Filch 1 from the top of the enemy deck if you have 2 or fewer cards in hand.",
           [gs({"op": "steal_card", "from": "deck", "amount": 3}),
            rs({"op": "steal_card", "from": "deck", "amount": 1}, conditions=[cmp(count("hand"), "<=", 2)])]),
    "s2": ("Loose Purse", "Game Start: Filch 1 from the enemy hand.", [gs({"op": "steal_card", "from": "hand", "amount": 1})]),
    "s4": ("Sticky Fingers", "When you steal a card, grant your strongest ally +1|+1 (twice each round).",
           [ab("you_steal", [buff("strongest_ally", 1, 1)], per_round=2)]),
    "s5": ("Queen of Thieves", "quick_attack", "Quick Attack", "", [], True),
}
XD["seren"] = {
    "s1": ("Called Blades I", "Game Start: Create a Glinting Cut in hand. The first time an ally attacks each round, Volley 1.",
           [gs(create("base:glinting_cut")), ab("ally_attacks", [{"op": "volley", "count": 1}], per_round=1)]),
    "s3": ("Called Blades III", "Game Start: Create 2 Glinting Cuts in hand. The first time an ally attacks each round, Volley 2.",
           [gs(create("base:glinting_cut", 2)), ab("ally_attacks", [{"op": "volley", "count": 2}], per_round=1)]),
    "s2": ("Edge Song", "Round Start: Grant your champions +1|+0 this round.", [rs(buff("ally_champions", 1, 0, "round"))]),
    "s4": ("Hundred Edges", "When a Spectral Blade strikes the enemy Nexus, draw 1 (once each round) and grant your champions +1|+0.",
           [ab("ally_strikes_nexus", [buff("ally_champions", 1, 0)], [is_card("base:volley_blade")]),
            ab("ally_strikes_nexus", [draw()], [is_card("base:volley_blade")], per_round=1)]),
    "s5": ("Edge of the Veil", "elusive", "Elusive", "", [], True),
}
XD["brannoc"] = {
    "s1": ("Stoked I", "Game Start: Count 2 keyword stacks toward Brannoc's level-up. Round Start: Grant your strongest ally 1 Ember.",
           [gs(add("stacks_added", 2)), rs(stacks("strongest_ally", "ember", 1))]),
    "s3": ("Stoked III", "Game Start: Count 3 keyword stacks toward Brannoc's level-up. Round Start: Grant your strongest ally 2 Ember.",
           [gs(add("stacks_added", 3)), rs(stacks("strongest_ally", "ember", 2))]),
    "s2": ("Bellows", "Game Start: Create a Stoke in hand.", [gs(create("base:stoke"))]),
    "s4": ("Forgeheart", "Round Start: Grant your champions 1 Sunder.", [rs(stacks("ally_champions", "sunder", 1))]),
    "s5": ("Living Furnace", "tough", "Tough", "", [], True),
}
XD["oriel"] = {
    "s1": ("Green Thumb I", "Game Start: Count 2 keyword stacks toward Oriel's level-up and create a Seedling Sprite in hand.",
           [gs(add("stacks_added", 2), create("base:seedling_sprite"))]),
    "s3": ("Green Thumb III", "Game Start: Count 3 keyword stacks toward Oriel's level-up and create a Seedling Sprite in hand. Round Start: Grant your weakest ally 1 Bloom.",
           [gs(add("stacks_added", 3), create("base:seedling_sprite")), rs(stacks("weakest_ally", "bloom", 1))]),
    "s2": ("Blight Breath", "Round Start: Give the strongest enemy 1 Wither.", [rs(stacks("strongest_enemy", "wither", 1))]),
    "s4": ("Overgrowth", "Round Start: Grant your allies with Bloom +1|+1.", [rs(dict(buff("all_allies", 1, 1), with_keyword="bloom"))]),
    "s5": ("The Turning Season", "spellshield", "SpellShield", "", [], True),
}
XD["dain"] = {
    "s1": ("Old Grudge I", "Game Start: Create a Call Out in hand and count 1 Rival defeated toward Dain's level-up.",
           [gs(create("base:call_out"), add("rivals_defeated", 1))]),
    "s3": ("Old Grudge III", "Game Start: Create a Call Out in hand and count 1 Rival defeated toward Dain's level-up. When you summon an ally with Rivalry, grant it +2|+1.",
           [gs(create("base:call_out"), add("rivals_defeated", 1)),
            ab("ally_summoned", [buff("event_unit", 2, 1)], [has_kw("rivalry")])]),
    "s2": ("Hired Grudge", "Game Start: Summon a Bitter Contender.", [gs(summon("base:bitter_contender"))]),
    "s4": ("Grudge Match", "When an ally with Rivalry kills a unit, grant it +2|+2.",
           [ab("ally_kills", [buff("event_unit", 2, 2)], [has_kw("rivalry")])]),
    "s5": ("The Unrivalled", "challenger", "Challenger", "", [], True),
}
XD["vessa"] = {
    "s1": ("Clutch I", "Game Start: Count 1 Broodling toward Vessa's level-up. The first ally you summon each round gets Brood 1.",
           [gs(add("broodlings", 1)), ab("ally_summoned", [stacks("event_unit", "brood", 1)], per_round=1)]),
    "s3": ("Clutch III", "Game Start: Count 1 Broodling toward Vessa's level-up and create a Lay Eggs in hand. The first two allies you summon each round get Brood 1.",
           [gs(add("broodlings", 1), create("base:lay_eggs")), ab("ally_summoned", [stacks("event_unit", "brood", 1)], per_round=2)]),
    "s2": ("Warm Nest", "Game Start: Summon a Broodling.", [gs(summon("base:broodling"))]),
    "s4": ("Swarm Mind", "When a Broodling dies, deal 1 to the strongest enemy (twice each round).",
           [ab("ally_dies", [dmg("strongest_enemy", 1)], [is_card("base:broodling")], per_round=2)]),
    "s5": ("Mother of Thousands", "overwhelm", "Overwhelm", "", [], True),
}
XD["hallam"] = {
    "s1": ("Sworn Squire I", "Game Start: Create a Banner of Oaths in hand and add 1 Oath.",
           [gs(create("base:banner_of_oaths"), add("oaths", 1))]),
    "s3": ("Sworn Squire III", "Game Start: Create a Banner of Oaths in hand and add 1 Oath. Round Start: Grant your weakest ally Oathbound and +1|+0.",
           [gs(create("base:banner_of_oaths"), add("oaths", 1)), rs(kw("weakest_ally", "oathbound"), buff("weakest_ally", 1, 0))]),
    "s2": ("Young Page", "Game Start: Summon an Oathsworn Page.", [gs(summon("base:oathsworn_page"))]),
    "s4": ("Knightly Order", "When you summon an ally with Oathbound, grant it +1|+1.",
           [ab("ally_summoned", [buff("event_unit", 1, 1)], [has_kw("oathbound")])]),
    "s5": ("The Oath Unbroken", "challenger", "Challenger", "", [], True),
}
XD["ebba"] = {
    "s1": ("First Levy I", "Game Start: Create a Raw Levy in hand and count 1 recruit toward Ebba's level-up.",
           [gs(create("base:raw_levy"), add("recruited", 1))]),
    "s3": ("First Levy III", "Game Start: Create a Muster Horn in hand and count 2 recruits toward Ebba's level-up. Round Start: If you have 2 or fewer allies, recruit a unit that costs 2 or less.",
           [gs(create("base:muster_horn"), add("recruited", 2)),
            rs({"op": "recruit", "count": 1, "max_cost": 2}, conditions=[cmp(count("allies"), "<=", 2)])]),
    "s2": ("Call the Reserves", "Game Start: Recruit a unit that costs 2 or less.", [gs({"op": "recruit", "count": 1, "max_cost": 2})]),
    "s4": ("Standing Army", "When you summon an ally, grant it +1|+0.", [ab("ally_summoned", [buff("event_unit", 1, 0)])]),
    "s5": ("Lord Marshal", "tough", "Tough", "", [], True),
}


# ---------- building the powers ----------
def star2(key, design, champ_id):
    name, kicker, abilities = design
    if kicker.startswith("Game Start: "):
        kicker = kicker[len("Game Start: "):]
        kicker = "Game Start: Gain 1 mana gem and " + (kicker[0].lower() + kicker[1:]).replace("also ", "", 1)
    else:
        kicker = "Game Start: Gain 1 mana gem. " + kicker
    return {"name": name, "text": kicker,
            "abilities": [gs(gem(1))] + abilities}


def star5(key, design, champ_card, champ_name):
    name, kw_id, kw_name, extra_text, extra, do_draw = design
    first = ("Game Start: Draw a %s from your deck; it costs 1 less this battle. " % champ_name) if do_draw else \
        ("Game Start: %s costs 1 less this battle. " % champ_name)
    text = first + "When you summon a champion, grant it +1|+1 and %s." % kw_name
    if extra_text:
        text += " " + extra_text
    start = ([draw(1, champ_card)] if do_draw else []) + [cheaper(champ_card)]
    return {"name": name, "text": text,
            "abilities": [ab("game_start", start),
                          ab("ally_summoned", [buff("event_unit", 1, 1), kw("event_unit", kw_id)], [IS_CHAMP])] + extra}


def load_all(paths, kind):
    return [(p, json.load(open(p, encoding="utf-8"))) for p in paths]


def write(path, data):
    with open(path, "w", encoding="utf-8") as f:
        json.dump(data, f, indent=2, ensure_ascii=False)
        f.write("\n")


def files(root, kind):
    main = os.path.join(root, kind + ".json")
    return ([main] if os.path.exists(main) else []) + sorted(glob.glob(os.path.join(root, kind, "*.json")))


def apply_pack(designs, pack, root):
    champs = {}
    for _, data in load_all(files(root, "champions"), "champions"):
        for c in data["champions"]:
            champs[c["id"].split("champ_", 1)[-1]] = c
    cards = {}
    for _, data in load_all(files(root, "cards"), "cards"):
        for c in data["cards"]:
            cards[c["id"]] = c
    # 1 and 3 stars: rewrite in place.
    done = set()
    for path, data in load_all(files(root, "powers"), "powers"):
        changed = False
        for p in data.get("powers", []):
            for key, d in designs.items():
                for star in ("1", "3"):
                    if p["id"] == "%s:star_%s_%s" % (pack, key, star):
                        p["name"], p["text"], p["abilities"] = d["s" + star]
                        done.add((key, star))
                        changed = True
        if changed:
            write(path, data)
    missing = {(k, s) for k in designs for s in ("1", "3")} - done
    if missing:
        raise SystemExit("1/3-star powers not found in %s: %s" % (pack, sorted(missing)))
    # 2, 4 and 5 stars: new powers in their own fragment file.
    new = []
    for key, d in designs.items():
        champ = champs[key]
        champ_id = champ["id"]
        card = cards.get(champ["card"], {})
        cname = card.get("name", champ["name"]).split(",")[0]
        for star, p in (("2", star2(key, d["s2"], champ_id)),
                        ("4", {"name": d["s4"][0], "text": d["s4"][1], "abilities": d["s4"][2]}),
                        ("5", star5(key, d["s5"], champ["card"], cname))):
            new.append({"id": "%s:star_%s_%s" % (pack, key, star), "name": p["name"], "rarity": "legendary",
                        "kind": "star_power", "champion": champ_id, "text": p["text"], "abilities": p["abilities"]})
    write(os.path.join(root, "powers", "star_rework.json"), {"schema_version": 1, "powers": new})
    names = {p["id"]: p["name"] for p in new}
    for key, d in designs.items():
        names["%s:star_%s_1" % (pack, key)] = d["s1"][0]
        names["%s:star_%s_3" % (pack, key)] = d["s3"][0]
    # Constellations: every variant's 2/4/5-star node also gets the new power (its old bonus stays).
    for path, data in load_all(files(root, "constellations"), "constellations"):
        changed = False
        for c in data.get("constellations", []):
            key = c["champion"].split("champ_", 1)[-1]
            if key not in designs:
                continue
            for n in c["nodes"]:
                star = n.get("star")
                if n.get("kind") != "star" or star not in (1, 2, 3, 4, 5):
                    continue
                pid = "%s:star_%s_%d" % (pack, key, star)
                eff = n.setdefault("effect", {})
                if star in (2, 4, 5):
                    powers = eff.setdefault("powers", [])
                    if pid not in powers:
                        powers.append(pid)
                if pid in eff.get("powers", []):
                    n["name"] = "%d Star%s: %s" % (star, "" if star == 1 else "s", names[pid])
                changed = True
        if changed:
            write(path, data)
    print("Star rework: %d champions in %s (%d new powers)." % (len(designs), pack, len(new)))


if __name__ == "__main__":
    apply_pack(D, "base", BASE)
    apply_pack(XD, X, XDIR)
