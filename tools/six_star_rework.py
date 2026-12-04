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
              "Round Start: Grant all allies +0|+1 this round, then deal 1 to them. When an ally survives damage, drain 1 from the enemy Nexus. Twice each round.",
              [ab("round_start", [buff("all_allies", 0, 1, "round"), dmg("all_allies", 1)]),
               ab("ally_survives_damage", [{"op": "drain", "target": "enemy_nexus", "amount": 1}], per_round=2)]),
    # Every unit becomes a weapon carrier, with a free blade each round.
    "orla": ("Living Arsenal",
             "When you equip an ally, grant it Overwhelm and Tough. Round Start: Create an Iron Edge in hand, and Iron Edges in your hand cost 0.",
             [ab("ally_equipped", [kw("event_unit", "overwhelm"), kw("event_unit", "tough")]),
              ab("round_start", [{"op": "create", "card": "base:iron_edge"},
                                 {"op": "reduce_cost", "cards": "hand", "card": "base:iron_edge", "amount": 1}])]),
    # New win condition: ten kills and the crowd crowns you.
    "kael": ("Crowd's Verdict",
             "When an ally kills a unit, grant your champions +1|+0. When your allies have killed 8 units in a battle, the crowd crowns you: you win.",
             [ab("ally_kills", [buff("ally_champions", 1, 0),
                                {"op": "win_game", "reason": "the crowd's verdict",
                                 "conditions": [{"type": "counter_at_least", "counter": "ally_kills", "value": 8}]}])]),
    # Frostbite becomes removal: frozen enemies shatter at Round End.
    "ysolde": ("Shattering Cold",
               "Round End: Deal 3 to each Frostbitten enemy. When an allied countdown ends, Frostbite the strongest enemy.",
               [ab("round_end", [dmg("frostbitten_enemies", 3)]),
                ab("ally_countdown_completes", [{"op": "frostbite", "target": "strongest_enemy"}])]),
    # New win-like finisher: the thirteenth spell of a battle strikes for 13.
    "tamsin": ("The Thirteenth Hour",
               "Each card you play adds 1 Hour, and each spell you cast adds 1 more. At 13 Hours, the clock strikes: deal 13 to the enemy Nexus (once per battle).",
               [ab("card_played", [add("hours", 1)]),
                ab("spell_cast", [add("hours", 1)]),
                ab("card_played", [dmg("enemy_nexus", 13), add("hour_struck", 1)],
                   [cmp(counter("hours"), ">=", 13), cmp(counter("hour_struck"), "<", 1)]),
                ab("spell_cast", [dmg("enemy_nexus", 13), add("hour_struck", 1)],
                   [cmp(counter("hours"), ">=", 13), cmp(counter("hour_struck"), "<", 1)])]),
    # Changes the level-up: whichever path Corvin takes, he also gets the other path's gift.
    "corvin": ("Both Shores",
               "Game Start: Count 2 allied and 2 enemy deaths toward Corvin's level-up. The first time an ally dies each round, drain 1 from the enemy Nexus. Once Corvin levels up, he keeps the gift of the path he didn't take. Lord of the Fen: when an enemy dies, summon a Bone Wisp (twice each round). The Ferryman: Round End: revive your most recently dead ally.",
               [ab("game_start", [add("allies_died", 2), add("enemies_died", 2)]),
                ab("ally_dies", [{"op": "drain", "target": "enemy_nexus", "amount": 1}], per_round=1),
                ab("enemy_dies", [{"op": "summon", "card": "base:bone_wisp"}],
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
              "Round Start: Grant your strongest ally Challenger and Quick Attack, and with 4 or more Pride, Double Attack. When an ally kills a unit, grant it +2|+2, heal your Nexus 1 and add 1 Pride. With 4 or more Pride, your champions have Double Attack.",
              [ab("round_start", [kw("strongest_ally", "challenger"), kw("strongest_ally", "quick_attack")]),
               ab("round_start", [kw("strongest_ally", "double_attack"), kw("ally_champions", "double_attack")],
                  [{"type": "counter_at_least", "counter": "pride", "value": 4}]),
               ab("ally_kills", [buff("event_unit", 2, 2), {"op": "heal", "target": "own_nexus", "amount": 1}, add("pride", 1),
                                 kw("ally_champions", "double_attack",
                                    ) | {"conditions": [{"type": "counter_at_least", "counter": "pride", "value": 4}]}]),
               ab("ally_summoned", [kw("event_unit", "double_attack")],
                  [{"type": "event_unit_is_champion"}, {"type": "counter_at_least", "counter": "pride", "value": 4}])]),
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
              "Round Start: Grant all allies +1|+1 this round, then deal 1 to them. When an ally survives damage, add 1 Rage. Three times each round.",
              [ab("round_start", [buff("all_allies", 1, 1, "round"), dmg("all_allies", 1)]),
               ab("ally_survives_damage", [add("rage", 1)], per_round=3)]),
    # Corruption becomes a plague: it bites twice and spreads when a host dies.
    "velzhar": ("Rift Bloom",
                "Round Start: Corrupted enemies take 1 more damage. When a Corrupted enemy dies, Corrupt a random enemy.",
                [ab("round_start", [dict(dmg("all_enemies", 1), with_keyword="corrupted")]),
                 ab("enemy_dies", [kw("random_enemy", "corrupted")],
                    [{"type": "event_unit_has_keyword", "keyword": "corrupted"}])]),
    # The forge never cools: the whole board is Forged every round.
    "hessa": ("Every Blade Remembers",
              "Round Start: Forge all your allies 1 and grant them +0|+1.",
              [ab("round_start", [{"op": "forge", "target": "all_allies", "amount": 1}, buff("all_allies", 0, 1)])]),
    # A countdown win-burst: the ninth Foresee of a battle aligns the stars.
    "mirela": ("The Ninth Star",
               "The ninth time you Foresee in a battle, the stars align: deal 9 to the enemy Nexus and grant all allies +2|+2.",
               [ab("foreseen", [dmg("enemy_nexus", 9), buff("all_allies", 2, 2)],
                   [cmp(counter("foresees"), ">=", 9)], per_game=1)]),
    # Spell duplication every round, not just once a battle.
    "lio": ("Echoing Verse",
            "The first two spells you cast each round are cast again.",
            [ab("spell_cast", [{"op": "copy_spell"}], per_round=2)]),
    # New win condition for the wall: outlast the night.
    "rhoswen": ("The Dawn Comes",
                "When an ally blocks, grant it +1|+1 and heal your Nexus 1. When your allies have blocked 10 times in a battle, the night is over: you win.",
                [ab("ally_blocks", [buff("event_unit", 1, 1), {"op": "heal", "target": "own_nexus", "amount": 1}]),
                 ab("ally_blocks", [{"op": "win_game", "reason": "the dawn comes"}],
                    [{"type": "counter_at_least", "counter": "blocks", "value": 10}])]),
    # Wide attacks snowball: each attacker lifts the whole charge.
    "tova": ("Shoulder to Shoulder",
             "When an ally attacks, grant all attacking allies +1|+0 this round (three times each round). The first time each round you attack with 3 or more allies on board, Rally.",
             [ab("ally_attacks", [buff("attacking_allies", 1, 0, "round")], per_round=3),
              ab("ally_attacks", [{"op": "rally"}], [cmp(count("allies"), ">=", 3)], per_round=1)]),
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
              "Round Start: Your opponent discards the top card of their deck. When they draw a card, they discard the top card too. These count as pages unwritten. Round End: If their deck is empty, you win.",
              [ab("round_start", [{"op": "mill", "side": "enemy", "amount": 1}, add("pages_unwritten", 1)]),
               ab("enemy_draws", [{"op": "mill", "side": "enemy", "amount": 1}, add("pages_unwritten", 1)]),
               ab("round_end", [{"op": "win_game", "reason": "the last page"}], [cmp(count("enemy_deck"), "<=", 0)])]),
    # A once-a-battle mass revival for decks that spend their allies.
    "sefa": ("The Long Night Ends",
             "Once per battle, Round End: If 8 or more allies have died this battle, revive your 6 most recently dead allies.",
             [ab("round_end", [{"op": "revive", "count": 6}],
                 [{"type": "counter_at_least", "counter": "allies_died", "value": 8}, cmp(count("dead_allies"), ">=", 1)],
                 per_game=1)]),
    # New win condition: build the city.
    "hollis": ("The City Rises",
               "Round Start: Create a Waymarker Stone in hand. When you play a landmark, grant all allies +0|+1. When you have played 5 landmarks in a battle, the city is built: you win.",
               [ab("round_start", [{"op": "create", "card": "base:waymarker_stone"}]),
                ab("card_played", [add("city_stones", 1), buff("all_allies", 0, 1)], [{"type": "event_card_type", "card_type": "landmark"}]),
                ab("card_played", [{"op": "win_game", "reason": "the city is built"}],
                   [{"type": "event_card_type", "card_type": "landmark"},
                    {"type": "counter_at_least", "counter": "city_stones", "value": 5}])]),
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
             "When you play your first card each round (not a champion), create a copy of it in hand.",
             [ab("card_played", [{"op": "copy_to_hand"}],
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
                 "When you summon an ally, grant it Fearsome and +1|+0. Round Start: Stun the strongest enemy. With 3 or more Dread, also deal 2 to it.",
                 [ab("ally_summoned", [kw("event_unit", "fearsome"), buff("event_unit", 1, 0)]),
                  ab("round_start", [{"op": "stun", "target": "strongest_enemy"}]),
                  ab("round_start", [dmg("strongest_enemy", 2)],
                     [{"type": "counter_at_least", "counter": "dread", "value": 3}])]),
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


# Expansion 1 pack champions (content/packs/expansion1): same rules, ids expansion1:star_<champ>_6.
X = "expansion1"
EXPANSION_DESIGNS = {
    # A steady stream of cheap stolen cards: the enemy deck pays for your hand.
    "tansy": ("Grand Larceny",
              "Cards you steal cost 2 less. Round Start: If Tansy has levelled up, Filch 1 from the top of the enemy deck.",
              [ab("round_start", [{"op": "steal_card", "from": "deck", "amount": 1}], [on_board("expansion1:tansy_2")]),
               ab("you_steal", [{"op": "reduce_cost", "cards": "newest_hand_card", "amount": 2}],
                  [{"type": "not", "condition": {"type": "event_unit_is_ally"}}])]),
    # Every attacker calls a blade, and blades that reach the Nexus cut deeper.
    "seren": ("Storm of Edges",
              "When an ally attacks, Volley 1 (three times each round). When a Spectral Blade strikes the enemy Nexus, deal 1 more to it.",
              [ab("ally_attacks", [{"op": "volley", "count": 1}], per_round=3),
               ab("ally_strikes_nexus", [dmg("enemy_nexus", 1)], [{"type": "event_card_is", "card": "base:volley_blade"}])]),
    # Every hit on the Nexus arms the whole board with Sunder.
    "brannoc": ("Wildfire",
                "Round Start: Grant all allies 1 Ember. The first time each round an ally strikes the enemy Nexus, grant all allies 1 Sunder.",
                [ab("round_start", [{"op": "add_stacks", "target": "all_allies", "keyword": "ember", "amount": 1}]),
                 ab("ally_strikes_nexus", [{"op": "add_stacks", "target": "all_allies", "keyword": "sunder", "amount": 1}], per_round=1)]),
    # Bloom and Wither compound every round.
    "oriel": ("The Long Season",
              "Round Start: Each ally with Bloom gains 1 more Bloom and each enemy with Wither gains 1 more Wither. Then grant your weakest ally 1 Bloom and give the strongest enemy 1 Wither.",
              [ab("round_start", [dict(kw("all_allies", "bloom"), with_keyword="bloom"),
                                  dict(kw("all_enemies", "wither"), with_keyword="wither"),
                                  {"op": "add_stacks", "target": "weakest_ally", "keyword": "bloom", "amount": 1},
                                  {"op": "add_stacks", "target": "strongest_enemy", "keyword": "wither", "amount": 1}])]),
    # New win condition: beat six Rivals.
    "dain": ("Blood Feud",
             "Round Start: Grant your strongest ally Rivalry. Round End: If your allies have defeated 6 Rivals this battle, you win.",
             [ab("round_start", [kw("strongest_ally", "rivalry")]),
              ab("round_end", [{"op": "win_game", "reason": "a blood feud settled"}],
                 [{"type": "counter_at_least", "counter": "rivals_defeated", "value": 6}])]),
    # The hive never empties: every Broodling hatches another when it dies.
    "vessa": ("Endless Hive",
              "When you summon a Broodling, give it Brood 1 and +1|+0 (so each Broodling hatches another when it dies).",
              [ab("ally_summoned", [{"op": "add_stacks", "target": "event_unit", "keyword": "brood", "amount": 1},
                                    buff("event_unit", 1, 0)],
                  [{"type": "event_card_is", "card": "base:broodling"}])]),
    # The whole order rides with its champion.
    "hallam": ("Oath Eternal",
               "Round Start: Grant all allies Oathbound. When your champion attacks, grant your allies with Legacy +1|+1.",
               [ab("round_start", [kw("all_allies", "oathbound")]),
                ab("ally_attacks", [dict(buff("all_allies", 1, 1), with_keyword="legacy")],
                   [{"type": "event_unit_is_champion"}], per_round=1)]),
    # The line refills itself from the deck.
    "ebba": ("The Line Holds",
             "When an ally dies, recruit a unit that costs the same or less from your deck. Twice each round.",
             [ab("ally_dies", [{"op": "recruit", "count": 1, "max_cost": {"event_cost": True}}], per_round=2)]),
}


# Balance tuning done with the rework (the regional-cards thread flagged these six as outliers on Ashen Road,
# level 10, 60 runs: Sefa 51 and Oren 42 too high; Varek 5, Tamsin 6, Hollis 6, Mirela 7 too low).
# card id -> {field: value}; "level_at" sets level_up.at_least. Ability edits are functions of the card.
def _sefa_2(c):
    c["abilities"] = [c["abilities"][0]]
    c["abilities"][0]["effects"] = [{"op": "revive", "count": 1}, add("rekindled", 1)]
    c["abilities"].append(ab("ally_summoned", [buff("event_unit", 0, 1)]))
    c["text"] = "Round End: Revive your most recently dead ally. When an ally is summoned, grant it +0|+1."


def _kettu(c):
    for a in c["abilities"]:
        for cond in a.get("conditions", []):
            if cond.get("left") == {"count": "gems"}:
                cond["right"] = 9
    c["text"] = "When summoned: Gain 1 mana gem. Level up: a round starts while I'm on the board and you have 9 or more mana gems."


TUNING = {
    "base:sefa": {"power": 2, "health": 3, "level_at": 3, "text": "Round End: If an ally has died, revive the most recent one and add 1 Rekindled. Level up: 3 Rekindled."},
    "base:sefa_2": {"fn": _sefa_2},
    "base:second_dawn": {"cost": 3},
    "base:oren_stag": {"power": 3},
    "base:oren_bear": {"health": 5},
    "base:oren_2_stag": {"power": 5, "health": 4},
    "base:oren_2_bear": {"power": 4, "health": 7},
    "base:oren": {"level_at": 6, "text": "When summoned and at Round Start: I put on a random mask until Round End (Stag, Serpent or Bear). Level up: 6 masks worn."},
    "base:varek": {"cost": 3, "health": 5, "level_at": 4, "text": "When I attack, add 1 Pride. When I kill a unit, add 2 Pride. Level up: 4 Pride."},
    "base:varek_2": {"health": 6},
    "base:tamsin": {"power": 3, "health": 5, "level_at": 4, "text": "When you cast a spell, deal 1 to the enemy Nexus. Level up: cast 4 spells."},
    "base:hollis": {"cost": 2, "health": 5, "level_at": 2, "text": "When summoned: Create a Waymarker Stone in hand. When you play a landmark, grant me +1|+1 and add 1 Cornerstone. Level up: 2 Cornerstones."},
    "base:hollis_2": {"power": 5, "health": 6},
    "base:mirela": {"health": 4, "level_at": 3, "text": "When summoned: Foresee 3. Round Start: Foresee 2. Level up: you have Foreseen 3 times."},
    "base:mirela_2": {"power": 5, "health": 5},
    # Smarter AI tuning: Kettu levels later (9 gems) into a smaller mountain.
    "base:kettu": {"health": 5, "fn": _kettu},
    "base:kettu_2": {"power": 7, "health": 7},
}


# Starter deck changes, as final copy counts (0 removes the card), so re-running changes nothing.
DECK_COUNTS = {
    # 3 Steppe Hounds and 2 Thornwild Elks out, 3 Herbwives and 2 Bramble Snares in.
    "base:starter_oren": {"base:steppe_hound": 0, "base:thornwild_elk": 1, "base:herbwife": 3, "base:bramble_snare": 2},
    # One Fen Revenant out, one Spark Whelp in.
    "base:starter_sefa": {"base:fen_revenant": 1, "base:spark_whelp": 1},
    # Smarter AI (PR 36) plays ramp and deck-burn on purpose: Kettu ramps less and keeps fewer giants,
    # Idris burns fewer pages from cheap cards.
    "base:starter_kettu": {"base:shellback_hermit": 2, "base:deep_rains": 2, "base:barrowback_titan": 1,
                           "base:glacier_matriarch": 0, "base:glacier_ox": 2, "base:frozen_grasp": 3,
                           "base:quake_stride": 2},
    "base:starter_idris": {"base:margin_scribbler": 0, "base:blot_out": 0, "base:scribe": 3, "base:tune_up": 3,
                           "base:arc_lancer": 3},
}


def apply_deck_swaps():
    paths = [os.path.join(BASE, "decks.json")] + sorted(glob.glob(os.path.join(BASE, "decks", "*.json")))
    for path in paths:
        data = json.load(open(path, encoding="utf-8"))
        changed = False
        for d in data["decks"]:
            cards = d["cards"]   # {card id: copies}
            for card, n in DECK_COUNTS.get(d["id"], {}).items():
                changed = True
                if n <= 0:
                    cards.pop(card, None)
                else:
                    cards[card] = n
        if changed:
            write(path, data)


def card_files():
    return [os.path.join(BASE, "cards.json")] + sorted(glob.glob(os.path.join(BASE, "cards", "*.json")))


def apply_tuning():
    seen = set()
    for path in card_files():
        data = json.load(open(path, encoding="utf-8"))
        changed = False
        for c in data.get("cards", []):
            t = TUNING.get(c["id"])
            if not t:
                continue
            for k, v in t.items():
                if k == "fn":
                    v(c)
                elif k == "level_at":
                    c["level_up"]["at_least"] = v
                else:
                    c[k] = v
            seen.add(c["id"])
            changed = True
        if changed:
            write(path, data)
    missing = set(TUNING) - seen
    if missing:
        raise SystemExit("tuned cards not found: %s" % sorted(missing))


def power_files():
    return [os.path.join(BASE, "powers.json")] + sorted(glob.glob(os.path.join(BASE, "powers", "*.json")))


def const_files():
    return [os.path.join(BASE, "constellations.json")] + sorted(glob.glob(os.path.join(BASE, "constellations", "*.json")))


def write(path, data):
    with open(path, "w", encoding="utf-8") as f:
        json.dump(data, f, indent=2, ensure_ascii=False)
        f.write("\n")


def apply():
    _apply(DESIGNS, "base", power_files(), const_files())
    xdir = os.path.join(ROOT, "content", "packs", X)
    _apply(EXPANSION_DESIGNS, X, sorted(glob.glob(os.path.join(xdir, "powers", "*.json"))),
           sorted(glob.glob(os.path.join(xdir, "constellations", "*.json"))))


def _apply(designs, pack, powers, consts):
    done = set()
    for path in powers:
        data = json.load(open(path, encoding="utf-8"))
        changed = False
        for p in data.get("powers", []):
            for key, (name, text, abilities) in designs.items():
                if p["id"] == "%s:star_%s_6" % (pack, key):
                    p["name"], p["text"], p["abilities"] = name, text, abilities
                    done.add(key)
                    changed = True
        if changed:
            write(path, data)
    missing = set(designs) - done
    if missing:
        raise SystemExit("6-star powers not found: %s" % sorted(missing))
    for path in consts:
        data = json.load(open(path, encoding="utf-8"))
        changed = False
        for c in data.get("constellations", []):
            key = c["champion"].split("champ_", 1)[-1]
            if key not in designs:
                continue
            for n in c["nodes"]:
                if n.get("star") == 6 and "%s:star_%s_6" % (pack, key) in n.get("effect", {}).get("powers", []):
                    n["name"] = "6 Stars: " + designs[key][0]
                    changed = True
        if changed:
            write(path, data)
    print("Reworked %d six-star powers in %s." % (len(done), pack))


if __name__ == "__main__":
    apply()
    apply_tuning()
    apply_deck_swaps()
