"""Balance pass for the three bundled Astralab packs (Thomas's own champions Aurelian, Malachar and Eternus).

The packs are made by tools/import_astralab.gd from Thomas's .astrapack files. Imported as they were, all three won
nearly every game against the base roster, so this script retunes them on top of the import and adds what PoC-style
champions need (six star powers, a signature relic, a constellation and level rewards). It only touches
content/packs/astra_*; every change keeps the card's idea and only moves numbers, keyword spread and text.

Run after every re-import:   python tools/balance_astralab.py            (rewrites the pack JSON, idempotent)
Change list for review:      python tools/balance_astralab.py --report [file.md]  (compares with the imported packs,
                             git a403f14, or with --base <git rev>)
"""
import argparse
import copy
import json
import os
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PACKS = os.path.join(ROOT, "content", "packs")
KINDS = ["keywords", "cards", "powers", "relics", "decks", "champions", "constellations"]


# ---------- helpers ----------
def ab(trigger, effects, conditions=None, per_round=None):
    a = {"trigger": trigger, "effects": effects}
    if conditions:
        a["conditions"] = conditions
    if per_round:
        a["restriction"] = {"per_round": per_round}
    return a

def dmg(target, n):
    return {"op": "damage", "target": target, "amount": n}

def heal(target, n):
    return {"op": "heal", "target": target, "amount": n}

def drain(n):
    return {"op": "drain", "target": "enemy_nexus", "amount": n}

def draw(n, side=None):
    e = {"op": "draw", "amount": n}
    if side:
        e["side"] = side
    return e

def perm(target, p, h):
    return {"op": "buff", "target": target, "power": p, "health": h, "duration": "permanent"}

def temp(target, p, h):
    return {"op": "buff", "target": target, "power": p, "health": h, "duration": "round"}

def create(card):
    return {"op": "create", "card": card}

def kw(target, keyword, duration="permanent"):
    return {"op": "grant_keyword", "target": target, "keyword": keyword, "duration": duration}

def enemy_round_cards(op, n):
    return [{"type": "compare", "left": {"counter": "enemy_cards_played_round"}, "op": op, "right": n}]

def power(pack, id, name, text, abilities, rarity="legendary", **extra):
    p = {"id": "%s:%s" % (pack, id), "name": name, "rarity": rarity, "text": text, "abilities": abilities}
    p.update(extra)
    return p


def constellation(pack, key, title, champ_id, stars, star5_card, wonder_power):
    """Six main stars, each with its own star power (the 3-star power replaces the 1-star one, as in PoC),
    plus the usual five bonus stars."""
    s = stars
    def node(i, x, req, cost, effect, **extra):
        n = {"id": "s%d" % i, "name": "%d Star%s: %s" % (i, "" if i == 1 else "s", s[i - 1]["name"]), "kind": "star",
             "star": i, "x": x, "y": 1, "requires": req, "cost": cost, "effect": effect}
        n.update(extra)
        return n
    nodes = [
        node(1, 0, [], {"fragments": 10}, {"powers": [s[0]["id"]]}),
        node(2, 1, ["s1"], {"fragments": 25}, {"powers": [s[1]["id"]], "max_nexus": 1}),
        node(3, 2, ["s2"], {"fragments": 50, "star_crystals": 1}, {"powers": [s[2]["id"]]}, replaces="s1"),
        node(4, 3, ["s3"], {"fragments": 80, "star_crystals": 2}, {"powers": [s[3]["id"]], "start_gold": 10}),
        node(5, 4, ["s4"], {"fragments": 120, "star_crystals": 3}, {"powers": [s[4]["id"]], "cards": [star5_card]}),
        node(6, 5, ["s5"], {"fragments": 200, "nova_crystals": 1}, {"powers": [s[5]["id"]]}),
        {"id": "b_blessing", "name": "Blessing Star", "kind": "bonus", "x": 1, "y": 0, "requires": ["s2"], "cost": {"gemstones": 40}, "effect": {"max_nexus": 2}},
        {"id": "b_bounty", "name": "Bounty Star", "kind": "bonus", "x": 2, "y": 2, "requires": ["s3"], "cost": {"gemstones": 60}, "effect": {"start_gold": 15}},
        {"id": "b_discovery", "name": "Discovery Star", "kind": "bonus", "x": 3, "y": 0, "requires": ["s4"], "cost": {"gemstones": 80}, "effect": {"heal_bonus": 2}},
        {"id": "b_wonder", "name": "Wonder Star", "kind": "bonus", "x": 4, "y": 2, "requires": ["s5"], "cost": {"gemstones": 100}, "effect": {"powers": [wonder_power]}},
        {"id": "b_legends", "name": "Legend Star", "kind": "bonus", "x": 5, "y": 0, "requires": ["s6"], "cost": {"gemstones": 150}, "effect": {"max_nexus": 3}},
    ]
    return {"id": "%s:const_%s" % (pack, key), "name": title + " Path", "champion": champ_id, "default": True, "nodes": nodes}


def level_rewards(level5_card, level5_name, relic, champ_card):
    return [
        {"level": 5, "reward": {"cards": [level5_card]}, "text": "Add a %s to the starting deck" % level5_name},
        {"level": 9, "reward": {"relics": [relic["id"]]}, "text": "Unlock the %s relic" % relic["name"]},
        {"level": 13, "reward": {"items": [{"card": champ_card, "item": "base:item_champions_crest"}]},
         "text": "Your champion cards start with Champion's Crest (+1|+1 and Tough)"},
    ]


# Each pack: "set" = fields to overwrite on existing entries (by id), "add" = entries to add or replace whole.
PATCHES = {}

# ======================================================================================================
# Aurelian (Order of the Eternal Light): holy midrange. Healing, Judgement pings on attack, Conviction growth.
# Imported: nearly every unit carried two or three of Judgement/Blessed/Conviction, units were 2-3 stats over the
# curve and most cards healed 4-8. Now each unit keeps one or two of the order's keywords, the keywords are smaller
# and the healing is about a third, so the deck still out-heals and outlasts but can be raced.
# ======================================================================================================
E = "astra_elight"
JUDGEMENT, BLESSED, CONVICTION = E + ":judgement_keyword", E + ":blessed_keyword", E + ":conviction_keyword"
BLESSING = E + ":elight_divine_blessing"
E_CHAMP = E + ":champ_elight_aurelian"
e_stars = [
    # Star rework (2026-12-04): every star changes how Aurelian plays (see tools/star_powers_rework.py for the pattern).
    power(E, "star_aurelian_1", "Dawn Vow I", "Game Start: Create a Divine Blessing in hand and count 2 cards drawn toward Aurelian's level-up.",
          [ab("game_start", [create(BLESSING), {"op": "add_counter", "counter": "cards_drawn", "amount": 2}])], kind="star_power", champion=E_CHAMP),
    power(E, "star_aurelian_2", "Lantern of Mercy", "Game Start: Gain 1 mana gem. Round End: Heal all allies 1.",
          [ab("game_start", [{"op": "gain_gem", "amount": 1}]), ab("round_end", [heal("all_allies", 1)])], kind="star_power", champion=E_CHAMP),
    power(E, "star_aurelian_3", "Dawn Vow III", "Game Start: Create a Divine Blessing and a Mark of Judgement in hand and count 4 cards drawn toward Aurelian's level-up.",
          [ab("game_start", [create(BLESSING), create(E + ":elight_mark"), {"op": "add_counter", "counter": "cards_drawn", "amount": 4}])], kind="star_power", champion=E_CHAMP),
    power(E, "star_aurelian_4", "Unbroken Faith",
          "When an ally with Judgement attacks, deal 1 more to the enemy Nexus (twice each round). Round Start: Grant your champions +1|+1 this round.",
          [ab("ally_attacks", [dmg("enemy_nexus", 1)], [{"type": "event_unit_has_keyword", "keyword": JUDGEMENT}], per_round=2),
           ab("round_start", [temp("ally_champions", 1, 1)])],
          kind="star_power", champion=E_CHAMP),
    power(E, "star_aurelian_5", "Choir Ascendant", "Game Start: Draw an Aurelian from your deck; it costs 1 less this battle. When you summon a champion, grant it +1|+1 and Lifesteal. Round Start: From round 4, grant all allies +0|+1.",
          [ab("game_start", [{"op": "draw", "amount": 1, "card": E + ":elight_aurelian"},
                             {"op": "reduce_cost", "cards": "hand", "card": E + ":elight_aurelian", "amount": 1, "deck": True}]),
           ab("ally_summoned", [perm("event_unit", 1, 1), kw("event_unit", "lifesteal")], [{"type": "event_unit_is_champion"}]),
           ab("round_start", [perm("all_allies", 0, 1)], [{"type": "round_at_least", "value": 4}])], kind="star_power", champion=E_CHAMP),
    # Six-star rework: the whole order judges, so a wide board pings the Nexus on every attack.
    power(E, "star_aurelian_6", "Every Blade Judges", "When you summon an ally, grant it Judgement.",
          [ab("ally_summoned", [kw("event_unit", JUDGEMENT)])], kind="star_power", champion=E_CHAMP),
]
e_relic = power(E, "relic_sunforged_censer", "Sunforged Censer", "Aurelian only. Game Start: Create a Holy Retribution in hand.",
                [ab("game_start", [create(E + ":elight_retribution")])], rarity="epic", champion=E_CHAMP)
PATCHES[E] = {
    "set": {
        "keywords": {
            JUDGEMENT: {"text": "Attack: Deal 1 to the enemy Nexus.",
                        "abilities": [ab("on_attack", [dmg("enemy_nexus", 1)])]},
            BLESSED: {"text": "Round Start: Heal me 1 and your Nexus 1.",
                      "abilities": [ab("round_start", [heal("self", 1), heal("own_nexus", 1)])]},
            CONVICTION: {"text": "Attack: Grant me +1|+0.", "abilities": [ab("on_attack", [perm("self", 1, 0)])]},
        },
        "cards": {
            E + ":elight_aurelian": {
                "cost": 4, "power": 3, "health": 4, "keywords": ["tough", JUDGEMENT],
                "abilities": [ab("on_summon", [heal("own_nexus", 2), create(BLESSING)])],
                "level_up": {"at_least": 10, "counter": "cards_drawn", "into": E + ":elight_aurelian_l2"},
                "text": "When I'm summoned, heal your Nexus 2 and create a Divine Blessing in hand. Level up: You've drawn 10+ cards."},
            E + ":elight_aurelian_l2": {
                "power": 4, "health": 6, "keywords": ["tough", "lifesteal", JUDGEMENT],
                "abilities": [ab("round_start", [heal("all_allies", 1), heal("own_nexus", 1), create(BLESSING)]),
                              ab("on_attack", [dmg("all_enemies", 1)])],
                "text": "Round Start: Heal all allies and your Nexus 1 and create a Divine Blessing in hand. Attack: Deal 1 to all enemy units."},
            E + ":elight_arbiter": {
                "cost": 6, "power": 4, "health": 4, "keywords": [JUDGEMENT],
                "abilities": [ab("on_summon", [dmg("all_enemies", 1)]), ab("on_attack", [temp("other_allies", 1, 1)])],
                "text": "When I'm summoned, deal 1 to all enemy units. Attack: Give other allies +1|+1 this round."},
            E + ":elight_blade": {
                "cost": 5, "power": 3, "health": 3, "keywords": ["challenger", JUDGEMENT],
                "abilities": [ab("on_attack", [dmg("all_enemies", 1)])],
                "text": "Attack: Deal 1 to all enemy units."},
            E + ":elight_cathedral": {
                "cost": 5,
                "abilities": [ab("round_start", [draw(1)])],
                "text": "Round Start: Draw 1."},
            BLESSING: {
                "cost": 2, "effects": [heal("own_nexus", 1), {"duration": "round", "health": 1, "op": "buff", "power": 1, "target": "chosen"}],
                "text": "Heal your Nexus 1. Give an ally +1|+1 this round."},
            E + ":elight_final": {
                "effects": [dmg("all_enemies", 2), heal("own_nexus", 3), draw(1)],
                "text": "Deal 2 to all enemy units. Heal your Nexus 3 and draw 1."},
            E + ":elight_herald": {
                "cost": 5, "power": 3, "health": 4, "keywords": ["lifesteal", BLESSED],
                "abilities": [ab("on_summon", [heal("own_nexus", 2)]), ab("round_start", [heal("all_allies", 1)])],
                "text": "When I'm summoned, heal your Nexus 2. Round Start: Heal all allies 1."},
            E + ":elight_holy_retribution": {
                "effects": [dmg("chosen", 3), heal("own_nexus", 1), {"card": E + ":elight_aurelian", "op": "shuffle_into_deck"}],
                "text": "Deal 3 to an enemy unit. Heal your Nexus 1. Create an Aurelian in your deck."},
            E + ":elight_initiate": {
                "power": 1, "health": 2, "keywords": [BLESSED],
                "abilities": [ab("on_summon", [heal("own_nexus", 1)])],
                "text": "When I'm summoned, heal your Nexus 1."},
            E + ":elight_inquisitor": {
                "power": 2, "health": 3, "keywords": ["overwhelm", CONVICTION], "abilities": [], "text": "Conviction."},
            E + ":elight_light": {
                "effects": [create(E + ":elight_initiate"), heal("own_nexus", 2)],
                "text": "Create an Initiate of Light in hand. Heal your Nexus 2."},
            E + ":elight_mark": {
                "effects": [kw("chosen", JUDGEMENT), perm("chosen", 1, 0)],
                "text": "Grant an ally Judgement and +1|+0."},
            E + ":elight_oracle": {
                "power": 2, "health": 3, "keywords": [BLESSED],
                "abilities": [ab("on_summon", [draw(1)])],
                "text": "When I'm summoned, draw 1."},
            E + ":elight_protection": {
                "effects": [kw("all_allies", "spellshield", "round"), kw("all_allies", "tough", "round"), heal("own_nexus", 2)],
                "text": "Give all allies SpellShield and Tough this round. Heal your Nexus 2."},
            E + ":elight_retribution": {
                "effects": [dmg("chosen", 3), heal("own_nexus", 1)],
                "text": "Deal 3 to an enemy unit. Heal your Nexus 1."},
            E + ":elight_sacrifice": {
                "cost": 3, "effects": [draw(2), heal("own_nexus", 1)],
                "text": "Draw 2. Heal your Nexus 1."},
            E + ":elight_shield": {
                "power": 2, "health": 3, "keywords": ["tough"],
                "abilities": [ab("on_summon", [heal("own_nexus", 1)])],
                "text": "When I'm summoned, heal your Nexus 1."},
            E + ":elight_throne": {
                "cost": 6,
                "abilities": [ab("on_summon", [create(E + ":elight_retribution")]),
                              ab("round_start", [heal("all_allies", 1), heal("own_nexus", 1)])],
                "text": "When I'm summoned, create a Holy Retribution in hand. Round Start: Heal all allies and your Nexus 1."},
        },
        "champions": {
            E_CHAMP: {"signature_relic": e_relic["id"], "support_cards": [E + ":elight_oracle", E + ":elight_shield"],
                      "level_rewards": level_rewards(E + ":elight_oracle", "Divine Oracle", e_relic, E + ":elight_aurelian")},
        },
    },
    "add": {"powers": e_stars, "relics": [e_relic],
            "constellations": [constellation(E, "elight_aurelian", "Aurelian", E_CHAMP, e_stars, E + ":elight_mark", "base:power_thick_hide")]},
}

# ======================================================================================================
# Malachar (Reign of Torment): punishes the opponent for playing and drawing, and makes them draw.
# Imported: every unit had Torment with no limit, so each forced draw or card played hit the Nexus once per unit
# (3-6 damage a card with a normal board). Now Torment fires at most once per round for plays, draws and overdraws
# each, only the champion, the Acolyte, the Punisher and the Colossus carry it, and the Nexus numbers are smaller.
# ======================================================================================================
T = "astra_torment"
TORMENT = T + ":torment_keyword"
T_CHAMP = T + ":champ_torment_king"
t_stars = [
    # Star rework (2026-12-04): every star changes how Malachar plays; he is already strong, so these stay lean.
    power(T, "star_malachar_1", "Cruel Tithe I", "Game Start: Create a Blood Toll in hand and count 2 enemy cards played toward Malachar's level-up.",
          [ab("game_start", [create(T + ":torment_toll"), {"op": "add_counter", "counter": "enemy_cards_played", "amount": 2}])], kind="star_power", champion=T_CHAMP),
    power(T, "star_malachar_2", "Weight of Chains", "Game Start: Gain 1 mana gem. The first time your opponent draws a card each round, heal your Nexus 1.",
          [ab("game_start", [{"op": "gain_gem", "amount": 1}]), ab("enemy_draws", [heal("own_nexus", 1)], per_round=1)], kind="star_power", champion=T_CHAMP),
    power(T, "star_malachar_3", "Cruel Tithe III", "Game Start: Create a Blood Toll and a Painful Decision in hand and count 3 enemy cards played toward Malachar's level-up.",
          [ab("game_start", [create(T + ":torment_toll"), create(T + ":torment_decision"), {"op": "add_counter", "counter": "enemy_cards_played", "amount": 3}])], kind="star_power", champion=T_CHAMP),
    # Star uniqueness pass (2026-12-05): the 6-star already punishes plays at Round End, so the 4-star hurts units.
    power(T, "star_malachar_4", "Rack and Ruin", "When your opponent plays a card, deal 1 to their strongest unit (twice each round).",
          [ab("enemy_plays", [dmg("strongest_enemy", 1)], [{"type": "compare", "left": {"count": "enemies"}, "op": ">=", "right": 1}], per_round=2)],
          kind="star_power", champion=T_CHAMP),
    power(T, "star_malachar_5", "Spiteful Court", "Game Start: Draw a Malachar from your deck; it costs 1 less this battle. When you summon a champion, grant it +1|+1 and SpellShield. When your champion levels up, create a Retribution in hand.",
          [ab("game_start", [{"op": "draw", "amount": 1, "card": T + ":torment_king"},
                             {"op": "reduce_cost", "cards": "hand", "card": T + ":torment_king", "amount": 1, "deck": True}]),
           ab("ally_summoned", [perm("event_unit", 1, 1), kw("event_unit", "spellshield")], [{"type": "event_unit_is_champion"}]),
           ab("champion_levels_up", [create(T + ":torment_retribution")])], kind="star_power", champion=T_CHAMP),
    # Six-star rework: every card the opponent plays is a debt paid at Round End.
    power(T, "star_malachar_6", "Reckoning", "Round End: Deal 1 to the enemy Nexus for each card your opponent played this round (up to 4).",
          [ab("round_end", [dmg("enemy_nexus", {"min": [4, {"counter": "enemy_cards_played_round"}]})],
              [{"type": "compare", "left": {"counter": "enemy_cards_played_round"}, "op": ">=", "right": 1}])],
          kind="star_power", champion=T_CHAMP),
]
t_relic = power(T, "relic_thorned_diadem", "Thorned Diadem",
                "Malachar only. Game Start: Create a Chains of Agony in hand. Your opponent draws 1.",
                [ab("game_start", [create(T + ":torment_chains"), draw(1, "enemy")])], rarity="epic", champion=T_CHAMP)
PATCHES[T] = {
    "set": {
        "keywords": {
            TORMENT: {"text": "Each round, the first card your opponent draws and the first card they overdraw each deal 1 to their Nexus.",
                      "abilities": [ab("enemy_draws", [dmg("enemy_nexus", 1)], per_round=1),
                                    ab("enemy_overdraws", [dmg("enemy_nexus", 1)], per_round=1)]},
        },
        "cards": {
            T + ":torment_king": {
                "cost": 4, "power": 3, "health": 5, "keywords": ["tough", TORMENT],
                "level_up": {"at_least": 10, "counter": "enemy_cards_played", "into": T + ":torment_king_l2"},
                "text": "Torment. Level up: Your opponent has played 10+ cards."},
            T + ":torment_king_l2": {
                "power": 5, "health": 6, "keywords": ["tough", "fearsome", TORMENT],
                "abilities": [ab("enemy_plays", [dmg("enemy_nexus", 1)]),
                              ab("enemy_plays", [drain(2), perm("self", 1, 1)], enemy_round_cards("==", 3))],
                "text": "Torment. Whenever your opponent plays a card, deal 1 to their Nexus. On their third card each round, drain 2 and grant me +1|+1."},
            T + ":torment_king_spell": {
                "effects": [dmg("enemy_nexus", 2), draw(1), draw(1, "enemy"), {"card": T + ":torment_king", "op": "shuffle_into_deck"}],
                "text": "Deal 2 to the enemy Nexus. Both players draw 1. Create a Malachar in your deck."},
            T + ":torment_acolyte": {"power": 1, "health": 1, "keywords": [TORMENT], "text": "Torment."},
            T + ":torment_chains": {
                "effects": [{"op": "stun", "target": "chosen"}, dmg("chosen", 2), draw(1, "enemy")],
                "text": "Stun an enemy and deal 2 to it. Your opponent draws 1."},
            T + ":torment_collector": {
                "power": 2, "health": 3, "keywords": [],
                "abilities": [ab("enemy_plays", [drain(1)], [{"card_type": "spell", "type": "event_card_type"}]),
                              ab("round_start", [draw(1, "enemy")])],
                "text": "When your opponent plays a spell, drain 1 from their Nexus. Round Start: Your opponent draws 1."},
            T + ":torment_colossus": {
                "power": 6, "health": 6, "keywords": ["overwhelm", TORMENT],
                "abilities": [ab("enemy_plays", [dmg("random_enemy", 1)]), ab("round_start", [draw(1, "enemy")])],
                "text": "Torment. Whenever your opponent plays a card, deal 1 to a random enemy unit. Round Start: Your opponent draws 1."},
            T + ":torment_decision": {
                "effects": [dmg("enemy_nexus", 1), draw(1, "enemy"), {"op": "gain_power", "power_id": T + ":power_torment_decision_e"}],
                "text": "Deal 1 to the enemy Nexus. Your opponent draws 1. The next enemy card played this round deals 1 to their Nexus."},
            T + ":torment_eternal": {
                "effects": [dmg("enemy_nexus", 3), draw(2, "enemy"), {"op": "gain_power", "power_id": T + ":power_torment_eternal_e", "unique": True}],
                "text": "Deal 3 to the enemy Nexus. Your opponent draws 2. For the rest of the game, the first enemy card each round deals 1 to their Nexus."},
            T + ":torment_harvester": {
                "power": 3, "health": 5, "keywords": ["lifesteal"],
                "abilities": [ab("enemy_plays", [heal("own_nexus", 2), perm("self", 0, 1)])],
                "text": "Whenever your opponent plays a card, heal your Nexus 2 and grant me +0|+1."},
            T + ":torment_inquisitor": {
                "power": 2, "health": 3, "keywords": ["fearsome"],
                "abilities": [ab("enemy_plays", [temp("self", 1, 0)])],
                "text": "Whenever your opponent plays a card, give me +1|+0 this round."},
            T + ":torment_punisher": {
                "power": 4, "health": 5, "keywords": ["challenger", TORMENT],
                "abilities": [ab("enemy_plays", [dmg("all_enemies", 2), dmg("enemy_nexus", 1)], enemy_round_cards("==", 3)),
                              ab("round_start", [draw(1, "enemy")])],
                "text": "Torment. Round Start: Your opponent draws 1. On their third card each round, deal 2 to all enemy units and 1 to their Nexus."},
            T + ":torment_retribution": {
                "effects": [dmg("all_enemies", 1), {"amount": {"counter": "enemy_cards_played_round"}, "op": "damage", "target": "all_enemies"},
                            dmg("enemy_nexus", 1), draw(1, "enemy")],
                "text": "Deal 1 to all enemy units, then 1 more to them for each enemy card played this round. Deal 1 to the enemy Nexus. Your opponent draws 1."},
            T + ":torment_silence": {
                "effects": [dmg("enemy_nexus", 1), draw(1, "enemy"), {"op": "gain_power", "power_id": T + ":power_torment_silence_e"}],
                "text": "Deal 1 to the enemy Nexus. Your opponent draws 1. This round, each enemy spell played deals 1 to their Nexus."},
            T + ":torment_temple": {
                "abilities": [ab("round_start", [draw(1, "enemy")]),
                              ab("enemy_plays", [dmg("enemy_nexus", 1), draw(1), heal("own_nexus", 1)], enemy_round_cards("==", 2))],
                "text": "Round Start: Your opponent draws 1. On their second card each round, deal 1 to their Nexus, heal yours 1 and draw 1."},
            T + ":torment_throne": {
                "abilities": [ab("round_start", [draw(1, "enemy")]),
                              ab("enemy_plays", [dmg("enemy_nexus", 1)], enemy_round_cards("<=", 1))],
                "text": "Round Start: Your opponent draws 1. The first card they play each round deals 1 to their Nexus."},
            T + ":torment_toll": {
                "cost": 3, "effects": [dmg("enemy_nexus", 2), draw(1), draw(1, "enemy")],
                "text": "Deal 2 to the enemy Nexus. Both players draw 1."},
            T + ":torment_warden": {
                "power": 1, "health": 3, "keywords": ["tough"],
                "abilities": [ab("enemy_plays", [dmg("event_unit", 1)], [{"card_type": "unit", "type": "event_card_type"}], per_round=1)],
                "text": "The first time each round your opponent plays a unit, deal 1 to it."},
        },
        "powers": {
            T + ":power_torment_decision_e": {"abilities": [ab("enemy_plays", [dmg("enemy_nexus", 1), {"op": "lose_power"}]),
                                                            ab("round_end", [{"op": "lose_power"}])]},
            T + ":power_torment_eternal_e": {"abilities": [ab("enemy_plays", [dmg("enemy_nexus", 1)], enemy_round_cards("<=", 1))]},
            T + ":power_torment_silence_e": {"abilities": [ab("enemy_plays", [dmg("enemy_nexus", 1)], [{"card_type": "spell", "type": "event_card_type"}]),
                                                           ab("round_end", [{"op": "lose_power"}])]},
        },
        "champions": {
            T_CHAMP: {"signature_relic": t_relic["id"], "support_cards": [T + ":torment_warden", T + ":torment_temple"],
                      "level_rewards": level_rewards(T + ":torment_warden", "Chain Warden", t_relic, T + ":torment_king")},
        },
    },
    "add": {"powers": t_stars, "relics": [t_relic],
            "constellations": [constellation(T, "torment_king", "Malachar", T_CHAMP, t_stars, T + ":torment_chains", "base:power_thick_hide")]},
}

# ======================================================================================================
# Eternus (The Final Revelation): a 100-cost champion that wins on Play (999 to the enemy Nexus); every card
# lowers its cost (Awakening). Imported: Awakening totals reached 90+ by round 6-8. Now the Awakening numbers are
# about half, and the protective units are on the curve, so Eternus lands around round 10-12 if the deck survives.
# ======================================================================================================
R = "astra_rev"
ETERNUS = R + ":rev_eternus"
R_CHAMP = R + ":champ_rev_eternus"

def awaken(n):
    return {"amount": n, "card": ETERNUS, "cards": "hand", "deck": True, "op": "reduce_cost"}

r_stars = [
    # Star rework (2026-12-04): every star moves the seal; Eternus wins on Play, so the Awakening stays measured.
    power(R, "star_eternus_1", "Patient Vigil I", "Game Start: Awakening 6.", [ab("game_start", [awaken(6)])], kind="star_power", champion=R_CHAMP),
    power(R, "star_eternus_2", "Martyr's Due", "Game Start: Gain 1 mana gem. When an ally dies, Awakening 2.",
          [ab("game_start", [{"op": "gain_gem", "amount": 1}]), ab("ally_dies", [awaken(2)])], kind="star_power", champion=R_CHAMP),
    power(R, "star_eternus_3", "Patient Vigil III", "Game Start: Awakening 12 and create an Ancient Prayer in hand.",
          [ab("game_start", [awaken(12), create(R + ":rev_prayer")])], kind="star_power", champion=R_CHAMP),
    power(R, "star_eternus_4", "Turning Ages", "Round End: Awakening 3.", [ab("round_end", [awaken(3)])], kind="star_power", champion=R_CHAMP),
    power(R, "star_eternus_5", "Wardens of the Seal", "Game Start: Draw an Eternus from your deck. The first time you summon an ally each round, grant it +1|+2.",
          [ab("game_start", [{"op": "draw", "amount": 1, "card": ETERNUS}]),
           ab("ally_summoned", [perm("event_unit", 1, 2)], per_round=1)], kind="star_power", champion=R_CHAMP),
    # Six-star rework: the seal weakens faster every round (Awakening 1, 2, 3, ...).
    power(R, "star_eternus_6", "The Hour Approaches", "Round Start: Awakening equal to the round number.",
          [ab("round_start", [awaken({"round": True})])], kind="star_power", champion=R_CHAMP),
]
r_relic = power(R, "relic_sealbreaker_key", "Sealbreaker Key", "Eternus only. Game Start: Awakening 8.",
                [ab("game_start", [awaken(8)])], rarity="epic", champion=R_CHAMP)
PATCHES[R] = {
    "set": {
        "keywords": {
            R + ":rev_meditation": {"text": "Round Start: Awakening 3.", "abilities": [ab("round_start", [awaken(3)])]},
            R + ":rev_devotion": {"text": "Attack: Awakening 1.", "abilities": [ab("on_attack", [awaken(1)])]},
            R + ":rev_sacrifice": {"text": "When I am destroyed: Awakening 3.", "abilities": [ab("on_death", [awaken(3)])]},
            R + ":rev_preservation": {"text": "Round Start: Heal your Nexus 1.", "abilities": [ab("round_start", [heal("own_nexus", 1)])]},
        },
        "cards": {
            R + ":rev_architect": {
                "power": 4, "health": 6, "abilities": [ab("on_summon", [awaken(6)]), ab("round_start", [awaken(2)])],
                "text": "When summoned: Awakening 6. Round Start: Awakening 2 (in addition to Meditation)."},
            R + ":rev_cataclysm": {"effects": [awaken(6), dmg("all_enemies", 2)], "text": "Awakening 6. Deal 2 to all enemy units."},
            R + ":rev_champion_spell": {
                "effects": [awaken(15), heal("own_nexus", 4), draw(1), {"card": ETERNUS, "op": "shuffle_into_deck"}],
                "text": "Awakening 15. Heal your Nexus 4 and draw 1. Create an Eternus in your deck at base cost."},
            R + ":rev_crusader": {
                "power": 4, "health": 5, "keywords": [R + ":rev_devotion", "challenger"],
                "abilities": [ab("on_nexus_strike", [awaken(4)])], "text": "Nexus Strike: Awakening 4."},
            R + ":rev_disciple": {"power": 1, "health": 3, "abilities": [ab("on_summon", [awaken(2)])], "text": "When summoned: Awakening 2."},
            R + ":rev_gateway": {
                "abilities": [ab("on_summon", [awaken(10)]), ab("round_start", [awaken(5), heal("own_nexus", 2)])],
                "text": "When summoned: Awakening 10. Round Start: Awakening 5 and heal your Nexus 2."},
            R + ":rev_guardian": {
                "power": 2, "health": 4, "abilities": [ab("on_summon", [awaken(3), heal("own_nexus", 1)])],
                "text": "When summoned: Awakening 3 and heal your Nexus 1."},
            R + ":rev_herald": {
                "power": 6, "health": 7, "abilities": [ab("on_summon", [awaken(12), dmg("all_enemies", 2), heal("own_nexus", 3)]), ab("round_start", [awaken(3)])],
                "text": "When summoned: Awakening 12, deal 2 to all enemy units and heal your Nexus 3. Round Start: Awakening 3."},
            R + ":rev_hourglass": {
                "abilities": [ab("on_summon", [awaken(5)]), ab("round_start", [awaken(3)])],
                "text": "When summoned: Awakening 5. Round Start: Awakening 3."},
            R + ":rev_intervention": {"effects": [awaken(3), dmg("chosen", 3), heal("own_nexus", 2)], "text": "Awakening 3. Deal 3 to an enemy unit and heal your Nexus 2."},
            R + ":rev_keeper": {
                "power": 2, "health": 5, "abilities": [ab("on_summon", [draw(1)]), ab("round_start", [{"amount": 1, "op": "gain_spell_mana"}])],
                "text": "When summoned, draw 1. Round Start: Gain 1 spell mana."},
            R + ":rev_prayer": {"effects": [awaken(2), heal("own_nexus", 2)], "text": "Awakening 2. Heal your Nexus 2."},
            R + ":rev_prophet": {
                "power": 2, "health": 4, "abilities": [ab("on_summon", [awaken(5), {"amount": 1, "card": ETERNUS, "op": "draw"}])],
                "text": "When summoned: Awakening 5, then draw an Eternus from your deck."},
            R + ":rev_protection": {"effects": [awaken(2), kw("chosen", "spellshield"), perm("chosen", 0, 2)],
                                    "text": "Awakening 2. Grant an ally SpellShield and +0|+2."},
            R + ":rev_ritual": {"effects": [awaken(20), heal("own_nexus", 4), draw(1)], "text": "Awakening 20. Heal your Nexus 4 and draw 1."},
            R + ":rev_sacrificial": {
                "power": 3, "health": 6, "abilities": [ab("on_summon", [heal("own_nexus", 2)]), ab("on_death", [draw(1)])],
                "text": "When summoned, heal your Nexus 2. When I am destroyed, draw 1."},
            R + ":rev_scriptures": {"effects": [awaken(3), draw(1)], "text": "Awakening 3. Draw 1."},
            R + ":rev_shatter": {"effects": [awaken(12), heal("own_nexus", 2)], "text": "Awakening 12. Heal your Nexus 2."},
            R + ":rev_temple": {"abilities": [ab("on_summon", [awaken(3)]), ab("round_start", [awaken(3)])], "text": "When summoned: Awakening 3. Round Start: Awakening 3."},
            R + ":rev_time": {"effects": [awaken(5), {"amount": 2, "op": "gain_spell_mana"}], "text": "Awakening 5. Gain 2 spell mana."},
        },
        "champions": {
            R_CHAMP: {"signature_relic": r_relic["id"], "support_cards": [R + ":rev_guardian", R + ":rev_prophet"],
                      "level_rewards": level_rewards(R + ":rev_prophet", "Prophet of Revelation", r_relic, ETERNUS)},
        },
    },
    "add": {"powers": r_stars, "relics": [r_relic],
            "constellations": [constellation(R, "rev_eternus", "Eternus", R_CHAMP, r_stars, R + ":rev_shatter", "base:power_thick_hide")]},
}


# Second level-ups (tools/level3_forms.py): the levelled Aurelian and Malachar level up once more.
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from level3_forms import astra_patch  # noqa: E402
astra_patch(PATCHES)


# Pack versions after this pass (so installed copies and the pack screen show the balanced version).
PACK_META = {
    E: {"version": "4", "balance": "Balanced for the base roster by tools/balance_astralab.py (see BALANCE_ASTRALAB.md)."},
    T: {"version": "6", "balance": "Balanced for the base roster by tools/balance_astralab.py (see BALANCE_ASTRALAB.md)."},
    R: {"version": "5", "balance": "Balanced for the base roster by tools/balance_astralab.py (see BALANCE_ASTRALAB.md)."},
}


# ---------- applying ----------
def path(pack, kind):
    return os.path.join(PACKS, pack, kind + ".json")

def load(pack, kind):
    p = path(pack, kind)
    if not os.path.exists(p):
        return {"schema_version": 1, kind: []}
    with open(p, encoding="utf-8") as f:
        return json.load(f)

def save(pack, kind, data):
    with open(path(pack, kind), "w", encoding="utf-8") as f:
        f.write(json.dumps(data, indent=2, sort_keys=True, ensure_ascii=False))

def apply_all():
    for pack, patch in PATCHES.items():
        for kind in KINDS:
            sets = patch["set"].get(kind, {})
            adds = patch["add"].get(kind, [])
            if not sets and not adds:
                continue
            data = load(pack, kind)
            entries = data[kind]
            by_id = {e["id"]: e for e in entries}
            for id, fields in sets.items():
                if id not in by_id:
                    sys.exit("%s/%s: no entry %s to change (was the pack re-imported with different ids?)" % (pack, kind, id))
                for k, v in fields.items():
                    by_id[id][k] = copy.deepcopy(v)
            if adds:
                new_ids = {e["id"] for e in adds}
                if kind == "constellations":
                    # one default constellation per champion: the balanced one replaces the imported placeholder
                    champs = {e["champion"] for e in adds}
                    entries = [e for e in entries if e["id"] not in new_ids and e.get("champion") not in champs]
                else:
                    entries = [e for e in entries if e["id"] not in new_ids]
                for e in adds:
                    entries.append(copy.deepcopy(e))
            data[kind] = entries
            save(pack, kind, data)
        meta_path = os.path.join(PACKS, pack, "pack.json")
        with open(meta_path, encoding="utf-8") as f:
            meta = json.load(f)
        meta.update(PACK_META.get(pack, {}))
        with open(meta_path, "w", encoding="utf-8") as f:
            f.write(json.dumps(meta, indent=2, sort_keys=True, ensure_ascii=False))
        print("balanced", pack)


# ---------- change list ----------
def git_json(rev, pack, kind):
    rel = "content/packs/%s/%s.json" % (pack, kind)
    try:
        out = subprocess.run(["git", "show", "%s:%s" % (rev, rel)], cwd=ROOT, capture_output=True, text=True, check=True).stdout
    except subprocess.CalledProcessError:
        return {}
    return {e["id"]: e for e in json.loads(out).get(kind, [])}

def stats(c):
    if c.get("type") in ("unit",) or "power" in c:
        return "%s mana %s|%s" % (c.get("cost"), c.get("power"), c.get("health"))
    return "%s mana" % c.get("cost")

def kw_names(ids, names):
    return ", ".join(names.get(k, k.split(":")[-1].replace("_", " ").title()) for k in ids) or "none"

def report(base_rev, out):
    lines = ["# Astralab packs: balance changes", "",
             "Generated by `python tools/balance_astralab.py --report`. Old values are the packs as imported (git `%s`), new values are what the script sets." % base_rev, ""]
    for pack in PATCHES:
        with open(os.path.join(PACKS, pack, "pack.json"), encoding="utf-8") as f:
            meta = json.load(f)
        lines += ["## %s (%s)" % (meta.get("name", pack), pack), ""]
        old_kw, new_kw = git_json(base_rev, pack, "keywords"), {e["id"]: e for e in load(pack, "keywords")["keywords"]}
        names = {k: v["name"] for k, v in new_kw.items()}
        for id, e in new_kw.items():
            o = old_kw.get(id)
            if o and o.get("text") != e.get("text"):
                lines.append("- **%s** (keyword): %s → %s" % (e["name"], o.get("text"), e.get("text")))
        old_c, new_c = git_json(base_rev, pack, "cards"), {e["id"]: e for e in load(pack, "cards")["cards"]}
        for id, c in sorted(new_c.items(), key=lambda kv: kv[1]["name"]):
            o = old_c.get(id)
            if not o or o == c:
                continue
            parts = []
            if stats(o) != stats(c):
                parts.append("%s → %s" % (stats(o), stats(c)))
            if o.get("keywords", []) != c.get("keywords", []):
                parts.append("keywords %s → %s" % (kw_names(o.get("keywords", []), names), kw_names(c.get("keywords", []), names)))
            if o.get("level_up") != c.get("level_up") and c.get("level_up"):
                parts.append("level up %s %s → %s" % (c["level_up"]["counter"], o.get("level_up", {}).get("at_least"), c["level_up"]["at_least"]))
            if o.get("text") != c.get("text"):
                parts.append("text: “%s” → “%s”" % (o.get("text", ""), c.get("text", "")))
            lines.append("- **%s**: %s" % (c["name"], "; ".join(parts)))
        old_p, new_p = git_json(base_rev, pack, "powers"), {e["id"]: e for e in load(pack, "powers")["powers"]}
        for id, p in new_p.items():
            o = old_p.get(id)
            if o and o.get("abilities") != p.get("abilities"):
                lines.append("- **%s** (effect of a spell): numbers lowered to match the card text" % p["name"])
        lines += ["", "New:", ""]
        for id, p in new_p.items():
            if p.get("kind") == "star_power" and id not in old_p:
                lines.append("- Star power **%s**: %s" % (p["name"], p["text"]))
        for r in load(pack, "relics")["relics"]:
            lines.append("- Signature relic **%s** (%s): %s" % (r["name"], r["rarity"], r["text"]))
        lines += ["- Constellation: each of the six stars gives a star power (3 stars replaces the 1-star one), plus Nexus, gold, a card and the five bonus stars.",
                  "- Level rewards: level 5 adds a support card, level 9 unlocks the signature relic, level 13 gives the champion Champion's Crest.", ""]
    text = "\n".join(lines) + "\n"
    if out:
        with open(out, "w", encoding="utf-8") as f:
            f.write(text)
    else:
        sys.stdout.write(text)

if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("--report", nargs="?", const="", default=None, help="print (or write to a file) the change list instead")
    ap.add_argument("--base", default="a403f14", help="git revision with the imported values for --report (default: main before the balance pass)")
    a = ap.parse_args()
    if a.report is not None:
        report(a.base, a.report)
    else:
        apply_all()
