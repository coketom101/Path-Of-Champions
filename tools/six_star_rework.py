#!/usr/bin/env python3
"""Six-star rework (2026-12-04): every base champion's 6-star power is replaced by a build-defining one.

Thomas asked for each 6-star power to feel game-changing: change how the champion levels up, add a new way
to win, or change how the whole deck plays. Every design here is original (no Legends of Runeterra powers).

The power ids stay the same (base:star_<champ>_6), so constellations, art and saves keep working; this script
rewrites the name, text and abilities of each one in place, wherever the power lives (powers.json or a
fragment in powers/), and renames the 6-star node of the champion's constellations to match.
The Astralab champions' 6-star powers live in tools/balance_astralab.py (their packs are rebuilt by that script).

Run: python tools/six_star_rework.py   (idempotent; the JSON stays the source of truth after tuning)
"""
import glob
import json
import os

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
BASE = os.path.join(ROOT, "content", "base")


# ---------- small builders ----------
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


def cmp(left, op, right):
    return {"type": "compare", "left": left, "op": op, "right": right}


def counter(name):
    return {"counter": name}


def count(what):
    return {"count": what}


def on_board(*cards):
    conds = [{"type": "champion_on_board", "card": c} for c in cards]
    return conds[0] if len(conds) == 1 else {"type": "any", "conditions": conds}


def buff(target, p, h, duration="permanent"):
    return {"op": "buff", "target": target, "power": p, "health": h, "duration": duration}


def kw(target, keyword, duration="permanent"):
    return {"op": "grant_keyword", "target": target, "keyword": keyword, "duration": duration}


def dmg(target, n):
    return {"op": "damage", "target": target, "amount": n}


def add(counter_name, n):
    return {"op": "add_counter", "counter": counter_name, "amount": n}


def reset(counter_name):
    return add(counter_name, {"sub": [0, counter(counter_name)]})


# ---------- the designs ----------
# champion key -> (name, text, abilities)
DESIGNS = {
    # Self-damage engine: the whole board bleeds every round, and every survivor feeds the drain.
    "veyra": ("Blood Tide",
              "Round Start: Grant all allies +0|+1, then deal 1 to them. When an ally survives damage, drain 1 from the enemy Nexus. Three times each round.",
              [ab("round_start", [buff("all_allies", 0, 1), dmg("all_allies", 1)]),
               ab("ally_survives_damage", [{"op": "drain", "target": "enemy_nexus", "amount": 1}], per_round=3)]),
    # Every unit becomes a weapon carrier, with a free blade each round.
    "orla": ("Living Arsenal",
             "When you equip an ally, grant it Overwhelm and Tough. Round Start: Create an Iron Edge in hand, and Iron Edges in your hand cost 0.",
             [ab("ally_equipped", [kw("event_unit", "overwhelm"), kw("event_unit", "tough")]),
              ab("round_start", [{"op": "create", "card": "base:iron_edge"},
                                 {"op": "reduce_cost", "cards": "hand", "card": "base:iron_edge", "amount": 1}])]),
    # New win condition: ten kills and the crowd crowns you.
    "kael": ("Crowd's Verdict",
             "When an ally kills a unit, grant your champions +1|+0. When your allies have killed 10 units in a battle, the crowd crowns you: you win.",
             [ab("ally_kills", [buff("ally_champions", 1, 0),
                                {"op": "win_game", "reason": "the crowd's verdict",
                                 "conditions": [{"type": "counter_at_least", "counter": "ally_kills", "value": 10}]}])]),
    # Frostbite becomes removal: frozen enemies shatter at Round End.
    "ysolde": ("Shattering Cold",
               "Round End: Deal 3 to each Frostbitten enemy. When an allied countdown ends, Frostbite the strongest enemy.",
               [ab("round_end", [dmg("frostbitten_enemies", 3)]),
                ab("ally_countdown_completes", [{"op": "frostbite", "target": "strongest_enemy"}])]),
    # New win-like finisher: the thirteenth spell of a battle strikes for 13.
    "tamsin": ("The Thirteenth Hour",
               "Ticking Shards you create cost 0. When you cast your 13th spell in a battle, the clock strikes: deal 13 to the enemy Nexus.",
               [ab("card_created", [{"op": "reduce_cost", "cards": "hand", "card": "base:ticking_shard", "amount": 1}],
                   [{"type": "event_card_is", "card": "base:ticking_shard"}]),
                ab("spell_cast", [dmg("enemy_nexus", 13)], [cmp(counter("spells_cast"), ">=", 13)], per_game=1)]),
    # Changes the level-up: whichever path Corvin takes, he also gets the other path's gift.
    "corvin": ("Both Shores",
               "Once Corvin levels up, he keeps the gift of the path he didn't take. Lord of the Fen: when an enemy dies, summon a Bone Wisp (twice each round). The Ferryman: Round End: revive your most recently dead ally.",
               [ab("enemy_dies", [{"op": "summon", "card": "base:bone_wisp"}],
                   [{"type": "took_path", "path": "fen_lord"}], per_round=2),
                ab("round_end", [{"op": "revive", "count": 1}],
                   [{"type": "took_path", "path": "ferryman"}, cmp(count("dead_allies"), ">=", 1)])]),
    # The whole deck slips past blockers.
    "nerra": ("Undercurrent",
              "When you summon an ally with 3 or less Power, grant it Elusive.",
              [ab("ally_summoned", [kw("event_unit", "elusive")],
                  [cmp({"stat": "power", "of": "event_unit"}, "<=", 3)])]),
    # Changes the level-up: Kaito starts the climb early and keeps climbing past his last form.
    "kaito": ("Summit Unending",
              "Game Start: Add 2 Ascension. Round Start: Add 1 Ascension. Then, with 12 or more Ascension, grant your champions +2|+2 and deal 1 to all enemies.",
              [ab("game_start", [add("ascension", 2)]),
               ab("round_start", [add("ascension", 1)]),
               ab("round_start", [buff("ally_champions", 2, 2), dmg("all_enemies", 1)],
                  [{"type": "counter_at_least", "counter": "ascension", "value": 12}])]),
    # Every kill feeds Pride, and enough Pride gives your champions Double Attack.
    "varek": ("Duel to the Last",
              "When an ally kills a unit, add 1 Pride. With 10 or more Pride, your champions have Double Attack.",
              [ab("ally_kills", [add("pride", 1),
                                 kw("ally_champions", "double_attack",
                                    ) | {"conditions": [{"type": "counter_at_least", "counter": "pride", "value": 10}]}]),
               ab("round_start", [kw("ally_champions", "double_attack")],
                  [{"type": "counter_at_least", "counter": "pride", "value": 10}]),
               ab("ally_summoned", [kw("event_unit", "double_attack")],
                  [{"type": "event_unit_is_champion"}, {"type": "counter_at_least", "counter": "pride", "value": 10}])]),
    # Removal every round once Gorm has levelled: he eats the weakest enemy.
    "gorm": ("Devour",
             "Round End: If Gorm has levelled up, he devours the weakest enemy (kill it) and you heal your Nexus 2.",
             [ab("round_end", [{"op": "kill", "target": "weakest_enemy"}, {"op": "heal", "target": "own_nexus", "amount": 2}],
                 [on_board("base:gorm_2"), cmp(count("enemies"), ">=", 1)])]),
    # The legion refills itself: fallen Soldiers return at Round End.
    "sorvane": ("The Legion Returns",
                "Round End: Summon a Legion Soldier for each allied Soldier that died this round (up to 4).",
                [ab("ally_dies", [add("legion_fallen", 1)], [{"type": "event_card_subtype", "subtype": "soldier"}]),
                 ab("round_end", [{"op": "repeat", "times": {"min": [4, counter("legion_fallen")]},
                                   "effects": [{"op": "summon", "card": "base:legion_soldier"}]},
                                  reset("legion_fallen")],
                    [cmp(counter("legion_fallen"), ">=", 1)]),
                 ab("round_start", [reset("legion_fallen")])]),
    # Changes the level-up: Specimen V assimilates the enemy's dead too.
    "specimen_v": ("Hunger of the Vat",
                   "When an enemy dies, add 1 Assimilated and grant your champions +1|+1. Twice each round.",
                   [ab("enemy_dies", [add("assimilated", 1), buff("ally_champions", 1, 1)], per_round=2)]),
    # The whole board frenzies each round, and every survivor feeds Grask's Rage.
    "grask": ("Blood Frenzy",
              "Round Start: Grant all allies +2|+1 this round, then deal 1 to them. When an ally survives damage, add 1 Rage. Three times each round.",
              [ab("round_start", [buff("all_allies", 2, 1, "round"), dmg("all_allies", 1)]),
               ab("ally_survives_damage", [add("rage", 1)], per_round=3)]),
    # Corruption becomes a plague: it bites twice and spreads when a host dies.
    "velzhar": ("Rift Bloom",
                "Round Start: Corrupted enemies take 1 more damage. When a Corrupted enemy dies, Corrupt a random enemy.",
                [ab("round_start", [dmg("corrupted_enemies", 1)]),
                 ab("enemy_dies", [kw("random_enemy", "corrupted")],
                    [{"type": "event_unit_has_keyword", "keyword": "corrupted"}])]),
    # The forge never cools: the whole board is Forged every round.
    "hessa": ("Every Blade Remembers",
              "Round Start: Forge all your allies 1.",
              [ab("round_start", [{"op": "forge", "target": "all_allies", "amount": 1}])]),
    # A countdown win-burst: the ninth Foresee of a battle aligns the stars.
    "mirela": ("The Ninth Star",
               "The ninth time you Foresee in a battle, the stars align: deal 9 to the enemy Nexus and grant all allies +2|+2.",
               [ab("foreseen", [dmg("enemy_nexus", 9), buff("all_allies", 2, 2)],
                   [cmp(counter("foresees"), ">=", 9)], per_game=1)]),
    # Spell duplication every round, not just once a battle.
    "lio": ("Echoing Verse",
            "The first spell you cast each round is cast again.",
            [ab("spell_cast", [{"op": "copy_spell"}], per_round=1)]),
    # New win condition for the wall: outlast the night.
    "rhoswen": ("The Dawn Comes",
                "When your allies have blocked 15 times in a battle, the night is over: you win.",
                [ab("ally_blocks", [{"op": "win_game", "reason": "the dawn comes"}],
                    [{"type": "counter_at_least", "counter": "blocks", "value": 15}])]),
    # Wide attacks snowball: each attacker lifts the whole charge.
    "tova": ("Shoulder to Shoulder",
             "When an ally attacks, grant all attacking allies +1|+0 this round. Three times each round.",
             [ab("ally_attacks", [buff("attacking_allies", 1, 0, "round")], per_round=3)]),
    # Discards become ramp: junk pays for the big cards.
    "skarn": ("Junk to Treasure",
              "When you discard a card, reduce the cost of the costliest card in your hand by 1. Three times each round.",
              [ab("card_discarded", [{"op": "reduce_cost", "cards": "costliest_hand_card", "amount": 1}], per_round=3)]),
    # The pack wears Oren's mask with him.
    "oren": ("Pack Spirit",
             "Round Start: Your allies share Oren's mask this round. Stag: Quick Attack. Serpent: Elusive. Bear: +0|+2 and Tough.",
             [ab("round_start", [kw("all_allies", "quick_attack", "round")], [on_board("base:oren_stag", "base:oren_2_stag")]),
              ab("round_start", [kw("all_allies", "elusive", "round")], [on_board("base:oren_serpent", "base:oren_2_serpent")]),
              ab("round_start", [buff("all_allies", 0, 2, "round"), kw("all_allies", "tough", "round")],
                 [on_board("base:oren_bear", "base:oren_2_bear")])]),
    # A protective deck: one spell on an ally shields everyone, and the board heals fully each round.
    "brisa": ("Kindred Shield",
              "Round Start: Heal all allies fully. The first time each round you cast a spell on an ally, grant all allies Barrier this round.",
              [ab("round_start", [{"op": "heal", "target": "all_allies", "amount": 20}]),
               ab("spell_cast", [kw("all_allies", "barrier", "round")], [{"type": "event_unit_is_ally"}], per_round=1)]),
    # Doubles the mill: every enemy draw burns a page too (and counts toward Idris's level-up).
    "idris": ("Every Page Burns",
              "When your opponent draws a card, they discard the top card of their deck too (it counts as a page unwritten).",
              [ab("enemy_draws", [{"op": "mill", "side": "enemy", "amount": 1}, add("pages_unwritten", 1)])]),
    # A once-a-battle mass revival for decks that spend their allies.
    "sefa": ("The Long Night Ends",
             "Once per battle, Round End: If 8 or more allies have died this battle, revive your 6 most recently dead allies.",
             [ab("round_end", [{"op": "revive", "count": 6}],
                 [{"type": "counter_at_least", "counter": "allies_died", "value": 8}, cmp(count("dead_allies"), ">=", 1)],
                 per_game=1)]),
    # New win condition: build the city.
    "hollis": ("The City Rises",
               "When you play a landmark, create a Waymarker Stone in hand (once each round). When you have played 8 landmarks in a battle, the city is built: you win.",
               [ab("card_played", [add("city_stones", 1)], [{"type": "event_card_type", "card_type": "landmark"}]),
                ab("card_played", [{"op": "create", "card": "base:waymarker_stone"}],
                   [{"type": "event_card_type", "card_type": "landmark"}], per_round=1),
                ab("card_played", [{"op": "win_game", "reason": "the city is built"}],
                   [{"type": "event_card_type", "card_type": "landmark"},
                    {"type": "counter_at_least", "counter": "city_stones", "value": 8}])]),
    # Discards become removal: the costlier the card you burn, the bigger the fire.
    "vesna": ("Bonfire of Pages",
              "When you discard a card, deal damage equal to its cost (at least 1) to the strongest enemy.",
              [ab("card_discarded", [dmg("strongest_enemy", {"max": [1, {"event_cost": True}]})])]),
    # Spell chains burn the Nexus.
    "caius": ("Prism Storm",
              "When you cast a spell, deal damage to the enemy Nexus equal to the number of spells you've cast this round, counting it (up to 3).",
              [ab("spell_cast", [add("prism_round", 1), dmg("enemy_nexus", {"min": [3, counter("prism_round")]})]),
               ab("round_start", [reset("prism_round")])]),
    # The warren never empties.
    "tibbet": ("Hedge Tide",
               "Round Start: If you have fewer than 4 allies, summon Thistlings until you have 4.",
               [ab("round_start", [{"op": "summon", "card": "base:thistling", "count": {"sub": [4, count("allies")]}}],
                   [cmp(count("allies"), "<", 4)])]),
    # Rosalind plays both halves of her song in every stance.
    "rosalind": ("Duet",
                 "Rosalind sings both parts. In Anthem or Crescendo, when you cast a spell, deal 1 to the weakest enemy. In Dirge or Requiem, when you play a unit, grant it +1|+1.",
                 [ab("spell_cast", [dmg("weakest_enemy", 1)], [on_board("base:rosalind", "base:rosalind_2")]),
                  ab("card_played", [buff("event_unit", 1, 1)],
                     [{"type": "event_card_type", "card_type": "unit"}, on_board("base:rosalind_dirge", "base:rosalind_dirge_2")])]),
    # Changes the level-up: Charge builds twice as fast, and a stored storm crackles every round.
    "hesper": ("Storm Front",
               "Round Start and when you cast a spell: Add 1 more Charge. Round Start: With 6 or more Charge, deal 1 to all enemies.",
               [ab("round_start", [add("charge", 1)]),
                ab("spell_cast", [add("charge", 1)]),
                ab("round_start", [dmg("all_enemies", 1)], [cmp(counter("charge"), ">=", 6)])]),
    # The lone champion absorbs the army: every other unit becomes stats for Garrow.
    "garrow": ("The Mountain Takes",
               "While Garrow is on the board, when you summon a non-champion ally, your champions absorb it: they gain its Power and Health and it is obliterated.",
               [ab("ally_summoned", [buff("ally_champions", {"stat": "power", "of": "event_unit"}, {"stat": "health", "of": "event_unit"}),
                                     {"op": "obliterate", "target": "event_unit"}],
                   [{"type": "not", "condition": {"type": "event_unit_is_champion"}}, on_board("base:garrow", "base:garrow_2")])]),
    # The first card of each round comes back for a second play.
    "ilse": ("Second Light",
             "When you play your first card each round (not a champion), create a copy of it in hand that costs 1 less.",
             [ab("card_played", [{"op": "copy_to_hand", "amount": 1}],
                 [cmp(counter("cards_played_round"), "==", 1), {"type": "not", "condition": {"type": "event_unit_is_champion"}}])]),
    # Ramp twice as fast, then units get cheap at the top.
    "kettu": ("Mountain Wakes",
              "Round Start: Gain 1 mana gem. Then, with 10 mana gems, reduce the cost of units in your hand by 2.",
              [ab("round_start", [{"op": "gain_gem", "amount": 1}]),
               ab("round_start", [{"op": "reduce_cost", "cards": "hand_units", "amount": 2}], [cmp(count("gems"), ">=", 10)])]),
    # The Toll you pay comes back as a drain every round.
    "aldous": ("Blood Ledger",
               "Round End: Drain 1 from the enemy Nexus for every 4 Toll you have paid this battle (up to 4).",
               [ab("round_end", [{"op": "drain", "target": "enemy_nexus", "amount": {"min": [4, {"div": [counter("toll"), 4]}]}}],
                   [{"type": "counter_at_least", "counter": "toll", "value": 4}])]),
    # Every ally is a nightmare, and enough Dread locks the strongest enemy down.
    "mordaunt": ("Dread Dominion",
                 "When you summon an ally, grant it Fearsome. Round Start: With 5 or more Dread, Stun the strongest enemy.",
                 [ab("ally_summoned", [kw("event_unit", "fearsome")]),
                  ab("round_start", [{"op": "stun", "target": "strongest_enemy"}],
                     [{"type": "counter_at_least", "counter": "dread", "value": 5}])]),
    # New win condition: hold a full hand.
    "corra": ("A Dragon's Hoard",
              "Round Start: Draw 1. Round End: If you have 10 cards in hand, the hoard is complete: you win.",
              [ab("round_start", [{"op": "draw", "amount": 1}]),
               ab("round_end", [{"op": "win_game", "reason": "a dragon's hoard"}], [cmp(count("hand"), ">=", 10)])]),
    # Everything Liesl makes is cheaper, and she weaves a new spell each round.
    "liesl": ("Night Loom",
              "Cards you create cost 1 less. Round Start: Conjure a spell that costs 3 or less.",
              [ab("card_created", [{"op": "reduce_cost", "cards": "newest_hand_card", "amount": 1}]),
               ab("round_start", [{"op": "conjure", "card_type": "spell", "max_cost": 3}])]),
    # Healing becomes growth.
    "maren": ("Wellspring",
              "Round End: Heal all allies 2 and your Nexus 2. When you heal an ally, grant it +1|+1. Three times each round.",
              [ab("round_end", [{"op": "heal", "target": "all_allies", "amount": 2}, {"op": "heal", "target": "own_nexus", "amount": 2}]),
               ab("you_heal", [buff("event_unit", 1, 1)], [{"type": "event_unit_is_ally"}], per_round=3)]),
    # Every Return makes the next arrival stronger.
    "anselm": ("Full Tide",
               "When you summon an ally, grant it +1|+1 for every 2 Returns you have (up to +3|+3). Round End: Create a Turning Tide in hand.",
               [ab("ally_summoned", [buff("event_unit", {"min": [3, {"div": [counter("returns"), 2]}]},
                                         {"min": [3, {"div": [counter("returns"), 2]}]})],
                   [{"type": "counter_at_least", "counter": "returns", "value": 2}]),
                ab("round_end", [{"op": "create", "card": "base:turning_tide"}])]),
    # The whole deck goes Deep.
    "oswin": ("Abyssal Chorus",
              "When you summon an ally, grant it Deep. Round End: If your deck has 5 or fewer cards, shuffle 3 Tide-Cell Novices into it.",
              [ab("ally_summoned", [kw("event_unit", "deep")]),
               ab("round_end", [{"op": "shuffle_into_deck", "card": "base:tidecell_novice", "count": 3}],
                  [cmp(count("deck"), "<=", 5)])]),
}


def power_files():
    return [os.path.join(BASE, "powers.json")] + sorted(glob.glob(os.path.join(BASE, "powers", "*.json")))


def const_files():
    return [os.path.join(BASE, "constellations.json")] + sorted(glob.glob(os.path.join(BASE, "constellations", "*.json")))


def write(path, data):
    with open(path, "w", encoding="utf-8") as f:
        json.dump(data, f, indent=2, ensure_ascii=False)
        f.write("\n")


def apply():
    done = set()
    for path in power_files():
        data = json.load(open(path, encoding="utf-8"))
        changed = False
        for p in data.get("powers", []):
            for key, (name, text, abilities) in DESIGNS.items():
                if p["id"] == "base:star_%s_6" % key:
                    p["name"], p["text"], p["abilities"] = name, text, abilities
                    done.add(key)
                    changed = True
        if changed:
            write(path, data)
    missing = set(DESIGNS) - done
    if missing:
        raise SystemExit("6-star powers not found: %s" % sorted(missing))
    for path in const_files():
        data = json.load(open(path, encoding="utf-8"))
        changed = False
        for c in data.get("constellations", []):
            key = c["champion"].split("champ_", 1)[-1]
            if key not in DESIGNS:
                continue
            for n in c["nodes"]:
                if n.get("star") == 6 and "base:star_%s_6" % key in n.get("effect", {}).get("powers", []):
                    n["name"] = "6 Stars: " + DESIGNS[key][0]
                    changed = True
        if changed:
            write(path, data)
    print("Reworked %d six-star powers." % len(done))


if __name__ == "__main__":
    apply()
