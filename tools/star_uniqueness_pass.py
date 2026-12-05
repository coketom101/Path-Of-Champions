"""Star uniqueness pass (2026-12-05): every champion's six stars feel distinct and powerful.

Thomas, playing Takumi Seno: his 6-star made yet another Training Frame, which his 1- and 3-stars and his own
levelled card already make, so his hand filled with copies of one card. He asked for every champion's stars to be
unique: no repeated "create card X" stars, no hand-clogging, and each star should feel powerful (big keywords, new
rules, silly interactions, playstyle shifts). tools/star_audit.py finds the problems; this script rewrites the
star powers it flags (and the dull ones it can't see) in place, by id, in whichever content file holds them, and
renames their constellation nodes to match.

Conventions kept from the base rework (tools/star_powers_rework.py):
  1-star  a head start (a card or a counter); the 3-star replaces it with a bigger head start.
  2-star  Game Start: gain 1 mana gem, plus a small themed perk.
  4-star  bends how the champion's mechanic works.
  5-star  a strong themed power (the champion draw lives here for base champions).
  6-star  the capstone: a rule change, a team-wide keyword, a win condition or something silly.

The JSON stays the source of truth: re-run this script after re-running any batch script that rewrites star powers
(tools/beyond_batchN.py, tools/expansion1_batchN.py, tools/star_powers_rework.py), then tools/beyond_keywords_retrofit.py.

    python tools/star_uniqueness_pass.py          # apply
    python tools/star_uniqueness_pass.py --check  # exit 1 if any listed power differs from this script
"""
import glob
import json
import os
import sys

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
CONTENT = os.path.join(ROOT, "content")


# ---------------------------------------------------------------------------------------------------- helpers
def ab(trigger, effects, conditions=None, per_round=None, per_game=None):
    a = {"trigger": trigger, "effects": effects}
    if conditions:
        a["conditions"] = conditions
    if per_round or per_game:
        a["restriction"] = {"per_round": per_round} if per_round else {"per_game": per_game}
    return a


def buff(target, p, h, duration="permanent"):
    return {"op": "buff", "target": target, "power": p, "health": h, "duration": duration}


def temp(target, p, h):
    return buff(target, p, h, "round")


def grant(target, kw, duration="permanent"):
    return {"op": "grant_keyword", "target": target, "keyword": kw, "duration": duration}


def dmg(target, n):
    return {"op": "damage", "target": target, "amount": n}


def heal(target, n):
    return {"op": "heal", "target": target, "amount": n}


def drain(target, n):
    return {"op": "drain", "target": target, "amount": n}


def draw(n=1, **extra):
    d = {"op": "draw", "amount": n}
    d.update(extra)
    return d


def gem(n=1):
    return {"op": "gain_gem", "amount": n}


def create(card, count=None):
    e = {"op": "create", "card": card}
    if count:
        e["count"] = count
    return e


def summon(card, count=None):
    e = {"op": "summon", "card": card}
    if count:
        e["count"] = count
    return e


def counter(name, n=1):
    return {"op": "add_counter", "counter": name, "amount": n}


def stacks(target, kw, n):
    return {"op": "add_stacks", "target": target, "keyword": kw, "amount": n}


def op(name, **params):
    e = {"op": name}
    e.update(params)
    return e


def when(effect, conditions):
    e = dict(effect)
    e["conditions"] = conditions
    return e


def cmp(left, o, right):
    return {"type": "compare", "left": left, "op": o, "right": right}


def at_least(name, n):
    return {"type": "counter_at_least", "counter": name, "value": n}


def card_is(card):
    return {"type": "event_card_is", "card": card}


def has_kw(kw):
    return {"type": "event_unit_has_keyword", "keyword": kw}


def not_(c):
    return {"type": "not", "condition": c}


def any_(*cs):
    return {"type": "any", "conditions": list(cs)}


def C(name):
    return {"counter": name}


def N(what):
    return {"count": what}


def gem_game_start(*more):
    """The 2-star convention: Game Start: gain 1 mana gem (and more)."""
    return ab("game_start", [gem(1)] + list(more))


# Each entry: power id -> (name, text, abilities). Node names follow ("6 Stars: <name>").
CHANGES = {}


def star(pid, name, text, abilities):
    assert pid not in CHANGES, pid
    CHANGES[pid] = (name, text, abilities)


# ====================================================================================== Hikari Academy: Takumi Seno
# Pilot (equipped: +1|+1 and draw 1), Training Frames, Assault Frames. His own cards already make a Training Frame
# when he's summoned and every Round Start once levelled, so no star makes another one.
star("beyond:star_takumi_2", "Spare Parts Bin", "Game Start: Gain 1 mana gem. When you equip an ally, heal your Nexus 1.",
     [gem_game_start(), ab("ally_equipped", [heal("own_nexus", 1)])])
star("beyond:star_takumi_4", "Pilot Licence", "When you summon an ally, grant it Pilot (when it's equipped, it gets +1|+1 "
     "and you draw 1).", [ab("ally_summoned", [grant("event_unit", "beyond:pilot")],
                              [not_(has_kw("beyond:pilot"))])])
star("beyond:star_takumi_6", "Full Squadron", "When you equip an ally, grant all your equipped allies +1|+1 and "
     "Overwhelm. The whole squadron grows with every frame.",
     [ab("ally_equipped", [buff("all_equipped_allies", 1, 1), grant("all_equipped_allies", "overwhelm")])])

# ------------------------------------------------------------------------------------- Haru Kazemiya (Bonded)
star("beyond:star_haru_2", "Lunch Together", "Game Start: Gain 1 mana gem. When you summon an ally with Bonded, heal "
     "your Nexus 1.", [gem_game_start(), ab("ally_summoned", [heal("own_nexus", 1)], [has_kw("beyond:bonded")])])
star("beyond:star_haru_4", "Transfer Day", "The first time you summon an ally each round, a Transfer Student joins it "
     "(summon one).", [ab("ally_summoned", [summon("beyond:transfer_student")],
                          [not_(card_is("beyond:transfer_student"))], per_round=1)])
star("beyond:star_haru_6", "Power of Friendship", "Round Start: Grant your champions +1|+1 this round for each other "
     "ally you have.", [ab("round_start", [temp("ally_champions", {"sub": [N("allies"), 1]}, {"sub": [N("allies"), 1]})],
                           [cmp(N("allies"), ">=", 2)])])

# ----------------------------------------------------------------------------------------- Hoshi Amane (Seal)
star("beyond:star_hoshi_4", "Study Hall", "When you summon an ally, grant it Seal (when it kills a unit, a copy of "
     "that unit goes to your hand).", [ab("ally_summoned", [grant("event_unit", "beyond:seal")],
                                          [not_(has_kw("beyond:seal"))])])
star("beyond:star_hoshi_6", "Grand Seal", "When you create a unit card (like a sealed copy), it costs 0 and gets "
     "+1|+1 (twice a round).",
     [ab("card_created", [op("reduce_cost", cards="newest_hand_card", amount=9),
                          op("buff_hand", cards="newest_hand_card", power=1, health=1)],
         [{"type": "event_card_type", "card_type": "unit"}], per_round=2)])
star("beyond:star_hoshi_2", "Bookmark", "Game Start: Gain 1 mana gem. When you create a card, heal your Nexus 1 (once "
     "a round).", [gem_game_start(), ab("card_created", [heal("own_nexus", 1)], per_round=1)])

# ------------------------------------------------------------------------------------- Kaiden Hoshiro (Light)
KAIDEN_GIANT = any_(*[{"type": "champion_on_board", "card": c} for c in
                      ("beyond:kaiden_giant", "beyond:kaiden_2_giant", "beyond:kaiden_3_giant")])
star("beyond:star_kaiden_2", "Inner Light", "Game Start: Gain 1 mana gem and 1 Light.", [gem_game_start(counter("light", 1))])
star("beyond:star_kaiden_6", "Ultra Formation", "Round Start: If Kaiden is a giant, the whole team powers up with him: "
     "grant your allies +2|+2 and Overwhelm this round.",
     [ab("round_start", [temp("all_allies", 2, 2), grant("all_allies", "overwhelm", "round")], [KAIDEN_GIANT])])

# -------------------------------------------------------------------------------------- Koharu Ibuki (Tempo)
star("beyond:star_koharu_2", "Team Spirit", "Game Start: Gain 1 mana gem. When you summon an ally with Tempo, grant it "
     "+0|+1.", [gem_game_start(), ab("ally_summoned", [buff("event_unit", 0, 1)], [has_kw("beyond:momentum")])])
star("beyond:star_koharu_4", "Give and Go", "The first card you play each round counts as two cards for Tempo.",
     [ab("card_played", [counter("cards_played_round", 1)], [cmp(C("cards_played_round"), "==", 1)])])
star("beyond:star_koharu_6", "Hat Trick", "When you play your third card in a round, grant your allies Quick Attack "
     "and +1|+0 this round. On your fifth, Rally.",
     [ab("card_played", [temp("all_allies", 1, 0), grant("all_allies", "quick_attack", "round")],
         [cmp(C("cards_played_round"), "==", 3)]),
      ab("card_played", [op("rally")], [cmp(C("cards_played_round"), "==", 5)])])

# -------------------------------------------------------------------------------------- Tokiko Minase (Rewind)
star("beyond:star_tokiko_2", "Remembered Steps", "Game Start: Gain 1 mana gem. When you summon a Rewind ally, grant it "
     "+0|+1.", [gem_game_start(), ab("ally_summoned", [buff("event_unit", 0, 1)], [has_kw("beyond:rewind")])])
star("beyond:star_tokiko_4", "Déjà Vu", "When a Rewind ally dies, the copy that returns to your hand gets +1|+1 and "
     "costs 1 less.", [ab("ally_dies", [op("buff_hand", cards="newest_hand_card", power=1, health=1),
                                       op("reduce_cost", cards="newest_hand_card", amount=1)], [has_kw("beyond:rewind")])])
star("beyond:star_tokiko_6", "Rewind the Day", "When your Nexus first falls to half health, turn back time: heal it to "
     "full and revive your 3 most recently dead allies.",
     [ab("nexus_half", [heal("own_nexus", 40), op("revive", count=3)])])

# ---------------------------------------------------------------------------------- Ayame Kurosawa (Detention)
star("beyond:star_ayame_2", "Order in the Halls", "Game Start: Gain 1 mana gem. Round Start: Heal your Nexus 1.",
     [gem_game_start(), ab("round_start", [heal("own_nexus", 1)])])
star("beyond:star_ayame_4", "Hall Pass Revoked", "Round Start: Give the strongest enemy Detention.",
     [ab("round_start", [grant("strongest_enemy", "beyond:detention")])])
star("beyond:star_ayame_6", "Expelled", "Round End: Deal 4 to each Stunned enemy. Detention hurts.",
     [ab("round_end", [dmg("stunned_enemies", 4)])])

# ------------------------------------------------------------------------------------------- Kyo Amane (Psi)
star("beyond:star_kyo_2", "Focus", "Game Start: Gain 1 mana gem. When you summon a Psi ally, grant it +0|+1.",
     [gem_game_start(), ab("ally_summoned", [buff("event_unit", 0, 1)], [has_kw("beyond:psi")])])
star("beyond:star_kyo_4", "Mind Lock", "When you summon a Psi ally, the strongest enemy can't block this round.",
     [ab("ally_summoned", [grant("strongest_enemy", "cant_block", "round")], [has_kw("beyond:psi")])])
star("beyond:star_kyo_6", "Hive Mind", "Psi reaches every mind: when you summon a Psi ally, all enemies get -2|-0 this "
     "round.", [ab("ally_summoned", [temp("all_enemies", -2, 0)], [has_kw("beyond:psi")])])

# -------------------------------------------------------------------------------------- Reiko Shirogane (Council)
star("beyond:star_reiko_2", "Minutes Taken", "Game Start: Gain 1 mana gem. When you summon a Council ally, heal your "
     "Nexus 1.", [gem_game_start(), ab("ally_summoned", [heal("own_nexus", 1)], [has_kw("beyond:council")])])
star("beyond:star_reiko_4", "Motion Seconded", "The first time you summon a Council ally each round, summon a Council "
     "Treasurer too.", [ab("ally_summoned", [summon("beyond:council_treasurer")],
                           [has_kw("beyond:council"), not_(card_is("beyond:council_treasurer"))], per_round=1)])
star("beyond:star_reiko_6", "Unanimous", "When you summon a Council ally, draw 1 (once a round). When your Council "
     "allies have grown 30 times in a battle, the motion passes: you win.",
     [ab("ally_summoned", [draw(1)], [has_kw("beyond:council")], per_round=1),
      ab("ally_summoned", [op("win_game", reason="a unanimous vote")], [at_least("votes", 30)]),
      ab("round_end", [op("win_game", reason="a unanimous vote")], [at_least("votes", 30)])])


# ============================================================================================== The Starfall
def crush(target):
    """Vel-Orrun's Crush: -1 Power for good; at 0 Power the unit collapses and dies."""
    return op("sequence", effects=[
        buff(target, -1, 0), counter("crushed", 1),
        op("sequence", conditions=[cmp({"stat": "power", "of": target}, "<=", 0)],
           effects=[op("kill", target=target), counter("collapsed", 1)])])


MUTAGEN = ["tough", "quick_attack", "overwhelm", "lifesteal", "regeneration", "spellshield", "challenger"]

# Ixa Thrumm (countdowns)
star("beyond:star_ixa_2", "Carrier Wave", "Game Start: Gain 1 mana gem. When an allied countdown ends, draw 1.",
     [gem_game_start(), ab("ally_countdown_completes", [draw(1)])])
star("beyond:star_ixa_4", "Relay Network", "When you play a landmark, advance all your landmarks 1 and draw 1 (once a "
     "round).", [ab("card_played", [op("advance_countdown", target="all_ally_landmarks", amount=1), draw(1)],
                    [{"type": "event_card_type", "card_type": "landmark"}], per_round=1)])
star("beyond:star_ixa_6", "The Ark Answers", "When an allied countdown ends, summon an Ark Sentinel (once a round). "
     "Your sixth countdown of a battle calls down the Ark Herald itself.",
     [ab("ally_countdown_completes", [summon("beyond:ark_sentinel")], per_round=1),
      ab("ally_countdown_completes", [summon("beyond:ark_herald")], [cmp(C("countdowns_completed"), "==", 6)])])
# Quorra-Vel (Abduct: capture)
star("beyond:star_quorra_2", "Field Notes", "Game Start: Gain 1 mana gem. When you capture a unit, heal your Nexus 2.",
     [gem_game_start(), ab("you_capture", [heal("own_nexus", 2)])])
star("beyond:star_quorra_4", "Tractor Beam", "The first time you capture each round, a Hull Drone beams down to help "
     "(summon one; it captures too).", [ab("you_capture", [summon("beyond:hull_drone")], per_round=1)])
star("beyond:star_quorra_6", "The Grand Collection", "Round Start: Your strongest ally captures the weakest enemy. When "
     "you have captured 10 units in a battle, the collection is complete: you win.",
     [ab("round_start", [op("capture", target="weakest_enemy", holder="strongest_ally")], [cmp(N("enemies"), ">=", 1)]),
      ab("you_capture", [op("win_game", reason="the collection is complete")], [at_least("units_captured", 10)])])
# Nnel the Many (Mutagen)
star("beyond:star_nnel_2", "Hardy Strain", "Game Start: Gain 1 mana gem. Round Start: Mutate your weakest ally.",
     [gem_game_start(), ab("round_start", [op("choose_random", options=[[grant("weakest_ally", k)] for k in MUTAGEN])])])
star("beyond:star_nnel_4", "Contagious Genes", "When you summon an ally, mutate it (it gains a random keyword).",
     [ab("ally_summoned", [op("choose_random", only_valid=True, options=[[grant("event_unit", k)] for k in MUTAGEN])])])
star("beyond:star_nnel_6", "Perfect Organism", "When your champion levels up, it completes itself: grant it Tough, Quick "
     "Attack, Overwhelm, Lifesteal, Regeneration, SpellShield and Challenger.",
     [ab("champion_levels_up", [grant("ally_champions", k) for k in MUTAGEN])])
# Kessa-9 (Ephemeral clones)
star("beyond:star_kessa_2", "Recycled Matter", "Game Start: Gain 1 mana gem. When an Ephemeral ally dies, heal your "
     "Nexus 1.", [gem_game_start(), ab("ally_dies", [heal("own_nexus", 1)], [has_kw("ephemeral")])])
star("beyond:star_kessa_5", "Overflowing Vats", "The first time you summon an Ephemeral ally each round, summon another "
     "Ephemeral copy of it.", [ab("ally_summoned", [op("summon_copy", ephemeral=True)], [has_kw("ephemeral")], per_round=1)])
star("beyond:star_kessa_6", "Clone Army", "Your clones are real: when you summon an Ephemeral ally, it loses Ephemeral "
     "(twice a round).", [ab("ally_summoned", [op("remove_keyword", target="event_unit", keyword="ephemeral")],
                             [has_kw("ephemeral")], per_round=2)])
# Oxx (Hunger: unspent mana)
star("beyond:star_oxx_2", "Slow Digestion", "Game Start: Gain 1 mana gem. Round End: If you have unspent mana, heal "
     "your Nexus 1.", [gem_game_start(), ab("round_end", [heal("own_nexus", 1)], [cmp(N("mana"), ">=", 1)])])
star("beyond:star_oxx_4", "Event Horizon", "Round End: Unspent mana falls into the void: deal 1 to the enemy Nexus for "
     "each (up to 3).", [ab("round_end", [dmg("enemy_nexus", {"min": [N("mana"), 3]})], [cmp(N("mana"), ">=", 1)])])
star("beyond:star_oxx_6", "Eat the Sun", "Round End: If you left 4 or more mana unspent, Oxx swallows the strongest "
     "enemy whole (kill it).", [ab("round_end", [op("kill", target="strongest_enemy")],
                                   [cmp(N("mana"), ">=", 4), cmp(N("enemies"), ">=", 1)])])
# Vel-Orrun (Crush)
star("beyond:star_velorrun_2", "Tidal Pull", "Game Start: Gain 1 mana gem. When an enemy collapses, heal your Nexus 2.",
     [gem_game_start(), ab("enemy_dies", [heal("own_nexus", 2)], [cmp({"stat": "power", "of": "event_unit"}, "<=", 0)])])
star("beyond:star_velorrun_4", "Accretion", "When an enemy collapses, its mass is yours: grant your allies +1|+1.",
     [ab("enemy_dies", [buff("all_allies", 1, 1)], [cmp({"stat": "power", "of": "event_unit"}, "<=", 0)])])
star("beyond:star_velorrun_6", "Black Hole", "When an enemy dies with 0 Power, the pull deepens: deal 2 to the enemy "
     "Nexus and Crush the strongest enemy (chain reactions welcome).",
     [ab("enemy_dies", [dmg("enemy_nexus", 2), crush("strongest_enemy")],
         [cmp({"stat": "power", "of": "event_unit"}, "<=", 0)], per_round=4)])
# Ul-Shen (Study)
star("beyond:star_ulshen_2", "Careful Notes", "Game Start: Gain 1 mana gem. Round End: If you've Studied 3 or more "
     "enemies, heal your Nexus 1.", [gem_game_start(), ab("round_end", [heal("own_nexus", 1)], [at_least("studied", 3)])])
star("beyond:star_ulshen_4", "Dissection Notes", "When you create a unit card, it costs 1 less.",
     [ab("card_created", [op("reduce_cost", cards="newest_hand_card", amount=1)],
         [{"type": "event_card_type", "card_type": "unit"}])])
star("beyond:star_ulshen_6", "Know Thy Enemy", "Round Start: Silence the strongest enemy and Study it; the copy costs 0.",
     [ab("round_start", [op("silence", target="strongest_enemy"), op("create_copy", target="strongest_enemy"),
                         counter("studied", 1), op("reduce_cost", cards="newest_hand_card", amount=9)],
         [cmp(N("enemies"), ">=", 1)])])
# Vrell (Hive)
star("beyond:star_vrell_2", "Royal Jelly", "Game Start: Gain 1 mana gem. When you summon a Hive ally, grant it +0|+1.",
     [gem_game_start(), ab("ally_summoned", [buff("event_unit", 0, 1)], [has_kw("beyond:hive")])])
star("beyond:star_vrell_4", "One Mind", "When you summon an ally, grant it Hive (when it dies, every ally inherits its "
     "keywords).", [ab("ally_summoned", [grant("event_unit", "beyond:hive")], [not_(has_kw("beyond:hive"))])])
star("beyond:star_vrell_6", "Swarm Tide", "When a Hive ally dies, summon a Spine Drone and grant your allies +1|+0 "
     "(three times a round).", [ab("ally_dies", [summon("beyond:spine_drone"), buff("all_allies", 1, 0)],
                                   [has_kw("beyond:hive")], per_round=3)])
# Aunee (Ascend)
star("beyond:star_aunee_2", "Gentle Light", "Game Start: Gain 1 mana gem. Round End: If your strongest ally has 6+ "
     "Power, heal your Nexus 2.", [gem_game_start(), ab("round_end", [heal("own_nexus", 2)],
                                                         [cmp({"stat": "power", "of": "strongest_ally"}, ">=", 6)])])
star("beyond:star_aunee_5", "Constellation", "Round End: If your strongest ally has 6+ Power, its light spreads: grant "
     "your allies +1|+1.", [ab("round_end", [buff("all_allies", 1, 1)],
                                [cmp({"stat": "power", "of": "strongest_ally"}, ">=", 6)])])
star("beyond:star_aunee_6", "Shooting Star", "Round End: If your strongest ally has 8 or more Power, it shines down on "
     "the enemy: deal damage equal to its Power to the enemy Nexus.",
     [ab("round_end", [dmg("enemy_nexus", {"stat": "power", "of": "strongest_ally"})],
         [cmp({"stat": "power", "of": "strongest_ally"}, ">=", 8)])])
# Seskra the Seeder (Infest)
star("beyond:star_seskra_2", "Compost", "Game Start: Gain 1 mana gem. When an infested enemy dies, heal your Nexus 1.",
     [gem_game_start(), ab("enemy_dies", [heal("own_nexus", 1)], [has_kw("beyond:infest")])])
star("beyond:star_seskra_6", "Spore Burst", "When an infested enemy dies, it bursts: deal 1 to every enemy (three times "
     "a round). Plagues spread.", [ab("enemy_dies", [dmg("all_enemies", 1)], [has_kw("beyond:infest")], per_round=3)])


# ========================================================================================= The Moonward Isles
NO_ATTACK = not_(at_least("attacks_round", 1))

# Hayato Kirisame (Iai: blocks)
star("beyond:star_hayato_2", "Patient Guard", "Game Start: Gain 1 mana gem. When an ally blocks, heal your Nexus 1.",
     [gem_game_start(), ab("ally_blocks", [heal("own_nexus", 1)])])
star("beyond:star_hayato_5", "Still Water", "Round Start: Grant your allies +0|+2 this round.",
     [ab("round_start", [temp("all_allies", 0, 2)])])
star("beyond:star_hayato_6", "Iaijutsu", "When an ally blocks, grant it Quick Attack and +2|+2 this round: it always "
     "cuts first.", [ab("ally_blocks", [temp("event_unit", 2, 2), grant("event_unit", "quick_attack", "round")])])
# Chiyo Hanabira (Blossom petals)
star("beyond:star_chiyo_2", "Petal Rain", "Game Start: Gain 1 mana gem. When an ally with Blossom dies, heal your "
     "Nexus 1.", [gem_game_start(), ab("ally_dies", [heal("own_nexus", 1)], [has_kw("beyond:blossom")])])
star("beyond:star_chiyo_4", "Hanami", "When you summon an ally, grant it Blossom (when it dies, a petal hits the "
     "enemy Nexus).", [ab("ally_summoned", [grant("event_unit", "beyond:blossom")], [not_(has_kw("beyond:blossom"))])])
star("beyond:star_chiyo_6", "Thousand Petals", "When an ally with Blossom dies, a Petal Spirit blooms in its place and "
     "your allies get +1|+0 this round (three times a round).",
     [ab("ally_dies", [summon("beyond:petal_spirit"), temp("all_allies", 1, 0)], [has_kw("beyond:blossom")], per_round=3)])
# Kuroha (Lurk + Ambush)
star("beyond:star_kuroha_2", "Patient Shadows", "Game Start: Gain 1 mana gem. Round Start: Grant the units in your hand "
     "+1|+0.", [gem_game_start(), ab("round_start", [op("buff_hand", cards="hand_units", power=1, health=0)])])
star("beyond:star_kuroha_6", "Killing Moon", "Ambush reaches the throne: when you summon an ally with Ambush, it also "
     "deals 1 to the enemy Nexus for every 2 Power it has.",
     [ab("ally_summoned", [dmg("enemy_nexus", {"div": [{"stat": "power", "of": "event_unit"}, 2]})],
         [has_kw("beyond:ambush")])])
# Tomoe Shirasagi (Duel)
star("beyond:star_tomoe_2", "Honoured Victor", "Game Start: Gain 1 mana gem. When an ally wins a duel, heal your Nexus 1.",
     [gem_game_start(), ab("ally_wins_duel", [heal("own_nexus", 1)])])
star("beyond:star_tomoe_6", "The Thousand Duels", "When an ally wins a duel, it bows and challenges the next one: it "
     "duels the weakest enemy (twice a round).",
     [ab("ally_wins_duel", [op("duel", target="weakest_enemy", fighter="event_unit")], [cmp(N("enemies"), ">=", 1)],
         per_round=2)])
# Sumi Kurogane (Inked, Ink Sketches)
star("beyond:star_sumi_2", "Wet Ink", "Game Start: Gain 1 mana gem. When you summon an Ink Sketch, grant it +1|+0.",
     [gem_game_start(), ab("ally_summoned", [buff("event_unit", 1, 0)], [card_is("beyond:ink_sketch")])])
star("beyond:star_sumi_4", "Bleeding Ink", "When you summon an ally, grant it Inked (it grows +1|+0 whenever you cast "
     "a spell).", [ab("ally_summoned", [grant("event_unit", "beyond:inked")], [not_(has_kw("beyond:inked"))])])
star("beyond:star_sumi_6", "Masterwork", "Sumi's sketches come alive: when you summon an Ink Sketch, it becomes an Ink "
     "Tiger (twice a round).", [ab("ally_summoned", [op("transform", target="event_unit", card="beyond:ink_tiger")],
                                   [card_is("beyond:ink_sketch")], per_round=2)])
# Daigo Raiko (Drumbeat)
star("beyond:star_daigo_2", "Steady Rhythm", "Game Start: Gain 1 mana gem. When you summon an ally, Beat 1 on it.",
     [gem_game_start(), ab("ally_summoned", [stacks("event_unit", "beyond:drumbeat", 1)])])
star("beyond:star_daigo_4", "The Band Plays On", "When an ally attacks, Beat 1 on every ally (once a round).",
     [ab("ally_attacks", [stacks("all_allies", "beyond:drumbeat", 1)], per_round=1)])
star("beyond:star_daigo_6", "Storm Festival", "Round Start: If you have 3 or more allies, the festival marches: Rally "
     "(you may attack again).", [ab("round_start", [op("rally")], [cmp(N("allies"), ">=", 3)])])
# Hisoka Tsumuji (Gust)
star("beyond:star_hisoka_2", "Tailwind", "Game Start: Gain 1 mana gem. When you summon an Elusive ally, grant it +1|+0.",
     [gem_game_start(), ab("ally_summoned", [buff("event_unit", 1, 0)], [has_kw("elusive")])])
star("beyond:star_hisoka_4", "Sky Roads", "When you summon an Elusive ally, draw 1 (once a round).",
     [ab("ally_summoned", [draw(1)], [has_kw("elusive")], per_round=1)])
star("beyond:star_hisoka_6", "Divine Wind", "Round Start: Gust the strongest enemy too (it's blown back to its owner's "
     "hand).", [ab("round_start", [op("recall", target="strongest_enemy"), counter("gusted", 1)],
                   [cmp(N("enemies"), ">=", 1)])])
# Tsubaki (Foxfire)
star("beyond:star_tsubaki_2", "Warm Lanterns", "Game Start: Gain 1 mana gem. Round End: Heal your Nexus 1.",
     [gem_game_start(), ab("round_end", [heal("own_nexus", 1)])])
star("beyond:star_tsubaki_4", "Fox Feast", "When an enemy with Foxfire dies, heal your Nexus 2 and draw 1 (once a round).",
     [ab("enemy_dies", [heal("own_nexus", 2), draw(1)], [has_kw("beyond:foxfire")], per_round=1)])
star("beyond:star_tsubaki_6", "Kitsune Pyre", "Round End: The strongest enemy's Foxfire bursts: deal damage equal to its "
     "Foxfire to every enemy.", [ab("round_end", [dmg("all_enemies", {"stacks": "beyond:foxfire", "of": "strongest_enemy"})],
                                    [cmp({"stacks": "beyond:foxfire", "of": "strongest_enemy"}, ">=", 1)])])
# Hanae Shizuka (Serenity)
star("beyond:star_hanae_2", "Warm Welcome", "Game Start: Gain 1 mana gem. When you summon an ally with Serenity, grant "
     "it +0|+1.", [gem_game_start(), ab("ally_summoned", [buff("event_unit", 0, 1)], [has_kw("beyond:serenity")])])
star("beyond:star_hanae_4", "Second Cup", "Round End: If you didn't attack this round, draw 1.",
     [ab("round_end", [draw(1)], [NO_ATTACK])])
star("beyond:star_hanae_6", "The Long Ceremony", "Each round you don't attack adds 1 Calm; attacking pours it out. At 5 "
     "Calm, the ceremony is complete and your opponent bows out: you win.",
     [ab("round_end", [counter("calm", 1)], [NO_ATTACK]),
      ab("round_end", [counter("calm", {"sub": [0, C("calm")]})], [at_least("attacks_round", 1)]),
      ab("round_end", [op("win_game", reason="the long ceremony")], [at_least("calm", 5)])])
# Kenzo Matsuda (Prune)
star("beyond:star_kenzo_4", "Graft the Cutting", "When you summon an ally with 2 or more Health, Prune it (deal 1 to it, "
     "then grant it +1|+2).", [ab("ally_summoned", [dmg("event_unit", 1), buff("event_unit", 1, 2), counter("pruned", 1)],
                                  [cmp({"stat": "health", "of": "event_unit"}, ">=", 2)])])
star("beyond:star_kenzo_6", "Thousand-Year Tree", "When an ally survives damage, grant it +2|+2 and Regeneration (three "
     "times a round).", [ab("ally_survives_damage", [buff("event_unit", 2, 2), grant("event_unit", "regeneration")],
                            per_round=3)])


# ======================================================================================= The Ashfall Frontier
TONIC = {"type": "event_card_subtype", "subtype": "tonic"}
NUGGET = card_is("beyond:gold_nugget")
FIRE_ROUNDS = op("spend_stacks", target="all_allies", keyword="beyond:rounds", effects=[
    op("repeat", times={"spent": True}, effects=[dmg("random_enemy", 1), counter("shots_fired", 1)])])

# Silas Crowe (Rounds)
star("beyond:star_silas_2", "Steady Aim", "Game Start: Gain 1 mana gem. Round Start: Load 1 on your strongest ally.",
     [gem_game_start(), ab("round_start", [stacks("strongest_ally", "beyond:rounds", 1)])])
star("beyond:star_silas_6", "Six-Shooter Sunset", "Round End: Your allies fire every Round they hold (each deals 1 to a "
     "random enemy).", [ab("round_end", [FIRE_ROUNDS], [cmp(N("enemies"), ">=", 1)])])
# Ada Vance (Bounty)
star("beyond:star_ada_2", "Reward Money", "Game Start: Gain 1 mana gem. When a Bounty enemy dies, gain 1 adventure gold.",
     [gem_game_start(), ab("enemy_dies", [op("gain_gold", amount=1)], [has_kw("beyond:bounty")])])
star("beyond:star_ada_6", "The Posse Rides Again", "When a Bounty enemy dies, post a Bounty on the strongest enemy and "
     "Rally (once a round).", [ab("enemy_dies", [grant("strongest_enemy", "beyond:bounty"), grant("strongest_enemy", "vulnerable"),
                                                 op("rally")], [has_kw("beyond:bounty")], per_round=1)])
# Hettie Brine (Tonics)
star("beyond:star_hettie_2", "Repeat Customer", "Game Start: Gain 1 mana gem. When you drink a Tonic, grant your "
     "strongest ally +1|+0.", [gem_game_start(), ab("spell_cast", [buff("strongest_ally", 1, 0)], [TONIC])])
star("beyond:star_hettie_4", "Snake Oil Discount", "When you Brew a Tonic, it costs 0.",
     [ab("card_created", [op("reduce_cost", cards="newest_hand_card", amount=1)], [TONIC])])
star("beyond:star_hettie_6", "Bottled Lightning", "When you drink your third Tonic in a round, your allies get +2|+2, "
     "Overwhelm and Quick Attack this round.",
     [ab("round_start", [counter("tonics_round", {"sub": [0, C("tonics_round")]})]),
      ab("spell_cast", [counter("tonics_round", 1)], [TONIC]),
      ab("spell_cast", [temp("all_allies", 2, 2), grant("all_allies", "overwhelm", "round"),
                        grant("all_allies", "quick_attack", "round")], [TONIC, cmp(C("tonics_round"), "==", 3)])])
# Ezra Thorne (Lockup: capture)
star("beyond:star_ezra_2", "Iron Cuffs", "Game Start: Gain 1 mana gem. When you capture an enemy, grant the captor "
     "+0|+2.", [gem_game_start(), ab("you_capture", [buff("event_unit", 0, 2)])])
star("beyond:star_ezra_4", "Bail Money", "When you capture an enemy, grant the captor Tough and gain 1 adventure gold "
     "(up to 5 a battle).", [ab("you_capture", [grant("event_unit", "tough")]),
                             ab("you_capture", [op("gain_gold", amount=1)], per_game=5)])
star("beyond:star_ezra_6", "Martial Law", "Round Start: Your strongest ally captures the strongest enemy.",
     [ab("round_start", [op("capture", target="strongest_enemy", holder="strongest_ally")],
         [cmp(N("enemies"), ">=", 1), cmp(N("allies"), ">=", 1)])])
# Grady Burke (Fuse)
star("beyond:star_grady_4", "Short Fuse", "When you summon an ally with Fuse, grant it +2|+0 (bigger bangs).",
     [ab("ally_summoned", [buff("event_unit", 2, 0)], [has_kw("beyond:fuse")])])
star("beyond:star_grady_6", "Everything Explodes", "When you summon a follower without Fuse, strap a bomb to it: give it "
     "Fuse 3 and +1|+0. In three rounds it explodes for its Power on the strongest enemy and the enemy Nexus.",
     [ab("ally_summoned", [stacks("event_unit", "beyond:fuse", 3), buff("event_unit", 1, 0)],
         [not_(has_kw("beyond:fuse")), not_({"type": "event_unit_is_champion"})])])
# Jed Cole (Prospect: Gold Nuggets)
star("beyond:star_jed_2", "Fool's Gold", "Game Start: Gain 1 mana gem. When you play a Gold Nugget, heal your Nexus 1.",
     [gem_game_start(), ab("spell_cast", [heal("own_nexus", 1)], [NUGGET])])
star("beyond:star_jed_4", "Boomtown", "When you play a Gold Nugget, draw 1 (once a round) and gain 1 adventure gold (up "
     "to 5 a battle).", [ab("spell_cast", [draw(1)], [NUGGET], per_round=1),
                         ab("spell_cast", [op("gain_gold", amount=1)], [NUGGET], per_game=5)])
star("beyond:star_jed_6", "Gold Fever", "When you play a Gold Nugget, deal 1 to the enemy Nexus. When you've dug up 20 "
     "Gold Nuggets in a battle, you buy out the whole frontier: you win.",
     [ab("spell_cast", [dmg("enemy_nexus", 1)], [NUGGET]),
      ab("spell_cast", [op("win_game", reason="you bought the frontier")], [NUGGET, at_least("nuggets", 20)])])
# Mae Holloway (Quickdraw)
star("beyond:star_mae_2", "Steady Hand", "Game Start: Gain 1 mana gem. When you summon a Quickdraw ally, grant it +0|+1.",
     [gem_game_start(), ab("ally_summoned", [buff("event_unit", 0, 1)], [has_kw("beyond:quickdraw")])])
star("beyond:star_mae_4", "Trick Shot", "When you summon a Quickdraw ally, it also fires at the enemy Nexus (deal 1).",
     [ab("ally_summoned", [dmg("enemy_nexus", 1)], [has_kw("beyond:quickdraw")])])
star("beyond:star_mae_6", "Itchy Trigger Finger", "When your opponent plays a card, Mae fires: deal 2 to the weakest "
     "enemy and 1 to the enemy Nexus (three times a round).",
     [ab("enemy_plays", [dmg("weakest_enemy", 2), dmg("enemy_nexus", 1)], per_round=3)])
# Wren Calloway (Stampede)
star("beyond:star_wren_4", "Cattle Drive", "When you attack with 3 or more allies, draw 1.",
     [ab("ally_attacks", [draw(1)], [cmp({"count": "attackers"}, ">=", 3)], per_round=1)])
star("beyond:star_wren_6", "Thunder of the Plains", "When you attack, your attackers get Overwhelm this round. The first "
     "time an ally strikes the enemy Nexus each round, Rally.",
     [ab("ally_attacks", [grant("attacking_allies", "overwhelm", "round")], per_round=1),
      ab("ally_strikes_nexus", [op("rally")], per_round=1)])
# Odessa Wick (Venom)
star("beyond:star_odessa_2", "Antivenom", "Game Start: Gain 1 mana gem. Round Start: Heal your Nexus 1.",
     [gem_game_start(), ab("round_start", [heal("own_nexus", 1)])])
star("beyond:star_odessa_4", "Milking the Fangs", "When an enemy with Venom dies, draw 1 and heal your Nexus 2 (once a "
     "round).", [ab("enemy_dies", [draw(1), heal("own_nexus", 2)], [has_kw("beyond:venom")], per_round=1)])
star("beyond:star_odessa_6", "Paralysing Venom", "Round Start: If the strongest enemy has 2 or more Venom, it's "
     "paralysed: Stun it and give it 2 more Venom.",
     [ab("round_start", [op("stun", target="strongest_enemy"), stacks("strongest_enemy", "beyond:venom", 2),
                         counter("venom_given", 2)],
         [cmp({"stacks": "beyond:venom", "of": "strongest_enemy"}, ">=", 2)])])
# Hosea Grant (Rails)
star("beyond:star_hosea_2", "Company Town", "Game Start: Gain 1 mana gem. Round Start: Heal your Nexus 1.",
     [gem_game_start(), ab("round_start", [heal("own_nexus", 1)])])
star("beyond:star_hosea_4", "Express Line", "When you play a unit that costs 5 or more, draw 1.",
     [ab("ally_summoned", [draw(1)], [cmp({"stat": "cost", "of": "event_unit"}, ">=", 5)])])
star("beyond:star_hosea_5", "Full Steam", "When you summon a unit that costs 5 or more, grant it +2|+2.",
     [ab("ally_summoned", [buff("event_unit", 2, 2)], [cmp({"stat": "cost", "of": "event_unit"}, ">=", 5)])])
star("beyond:star_hosea_6", "Runaway Train", "When you summon a unit that costs 6 or more, it smashes through: deal "
     "damage equal to its Power to the strongest enemy.",
     [ab("ally_summoned", [dmg("strongest_enemy", {"stat": "power", "of": "event_unit"})],
         [cmp({"stat": "cost", "of": "event_unit"}, ">=", 6), cmp(N("enemies"), ">=", 1)])])


# ============================================================================================ The Gaslit Veil
EPH = has_kw("ephemeral")

# Morwen Ashgrave (Embrace)
star("beyond:star_morwen_2", "Sanguine Toast", "Game Start: Gain 1 mana gem. When you summon an Ephemeral ally, heal "
     "your Nexus 1.", [gem_game_start(), ab("ally_summoned", [heal("own_nexus", 1)], [EPH])])
star("beyond:star_morwen_4", "The Invitation", "When you summon an ally, grant it Embrace (enemy followers that die rise "
     "on your side as thralls).", [ab("ally_summoned", [grant("event_unit", "beyond:embrace")], [not_(has_kw("beyond:embrace"))])])
star("beyond:star_morwen_6", "The Ball Never Ends", "When an enemy follower dies, it rises on your side for good, not as "
     "a thrall (once a round).", [ab("enemy_dies", [op("summon_copy"), counter("thralls", 1)],
                                     [not_({"type": "event_card_is_champion"})], per_round=1)])
# Madame Ottilie Grisewood (Seance)
star("beyond:star_ottilie_2", "Kind Spirits", "Game Start: Gain 1 mana gem. When an ally dies, heal your Nexus 1.",
     [gem_game_start(), ab("ally_dies", [heal("own_nexus", 1)])])
star("beyond:star_ottilie_4", "Spirit Guide", "When you summon an Ephemeral ally, draw 1 (once a round).",
     [ab("ally_summoned", [draw(1)], [EPH], per_round=1)])
star("beyond:star_ottilie_6", "Possession", "When a ghost (an Ephemeral ally) fades or dies, it possesses the weakest "
     "enemy: take control of it (once a round).",
     [ab("ally_dies", [op("steal_unit", target="weakest_enemy")], [EPH, cmp(N("enemies"), ">=", 1)], per_round=1)])
# Dr. Ignatius Pike (Spare Parts, Patchwork Horrors)
star("beyond:star_pike_2", "Bedside Manner", "Game Start: Gain 1 mana gem. When an ally dies, heal your Nexus 1.",
     [gem_game_start(), ab("ally_dies", [heal("own_nexus", 1)])])
star("beyond:star_pike_4", "Bigger Stitches", "When you summon a Patchwork Horror, grant it +2|+2.",
     [ab("ally_summoned", [buff("event_unit", 2, 2)], [card_is("beyond:patchwork_horror")])])
star("beyond:star_pike_6", "It Lives! Again!", "Every unit that dies adds 1 more Spare Part. When a Patchwork Horror "
     "dies, Pike stitches it back together (revive it, once a round).",
     [ab("ally_dies", [counter("spare_parts", 1)]), ab("enemy_dies", [counter("spare_parts", 1)]),
      ab("ally_dies", [op("revive", count=1)], [card_is("beyond:patchwork_horror")], per_round=1)])
# Linnet Hargreave (Gift: Cursed Dolls)
star("beyond:star_linnet_4", "Porcelain Smile", "When an enemy Cursed Doll dies, draw 1 (once a round).",
     [ab("enemy_dies", [draw(1)], [card_is("beyond:cursed_doll")], per_round=1)])
star("beyond:star_linnet_6", "A Doll for Every Bed", "Round Start: Give the enemy Cursed Dolls until they have 4 units.",
     [ab("round_start", [op("summon", card="beyond:cursed_doll", count={"sub": [4, N("enemies")]}, side="enemy"),
                         counter("dolls_gifted", 1)], [cmp(N("enemies"), "<", 4)])])
# Ambrose Thale (Clue)
star("beyond:star_thale_4", "Interrogation", "When an ally with Clue strikes the enemy Nexus, draw 1 (once a round).",
     [ab("ally_strikes_nexus", [draw(1)], [has_kw("beyond:clue")], per_round=1)])
star("beyond:star_thale_6", "The Culprit Is...", "Round End: For every 5 Clues you gather, Thale names a culprit: kill "
     "the strongest enemy.",
     [ab("round_end", [op("kill", target="strongest_enemy"), counter("culprits", 1)],
         [cmp(C("clues"), ">=", {"add": [{"mul": [C("culprits"), 5]}, 5]}), cmp(N("enemies"), ">=", 1)])])
# Edmund Gray (Feral)
star("beyond:star_edmund_4", "Blood Frenzy", "When an ally with Feral attacks, deal 1 to it (it survives and grows).",
     [ab("ally_attacks", [dmg("event_unit", 1)], [has_kw("beyond:feral"), cmp({"stat": "health", "of": "event_unit"}, ">=", 2)])])
star("beyond:star_edmund_6", "Night of the Wolf", "Round Start: The moon bites everyone: deal 1 to every unit. Your "
     "Feral survivors grow; theirs just bleed.", [ab("round_start", [dmg("all_units", 1)])])
# Aisling (Wail)
star("beyond:star_aisling_4", "Keening", "When a Wail ally dies, draw 1 (once a round).",
     [ab("ally_dies", [draw(1)], [has_kw("beyond:wail")], per_round=1)])
star("beyond:star_aisling_6", "Chorus of the Lost", "Every Wail echoes: when a Wail ally dies, deal 1 to all enemies and "
     "the enemy Nexus again.", [ab("ally_dies", [dmg("all_enemies", 1), dmg("enemy_nexus", 1)], [has_kw("beyond:wail")])])
# Lucan Ashby (Sanctify: Silence)
star("beyond:star_lucan_4", "Exorcist's Aim", "When you summon an ally with Sanctify, deal 2 to the weakest enemy too.",
     [ab("ally_summoned", [dmg("weakest_enemy", 2)], [has_kw("beyond:sanctify"), cmp(N("enemies"), ">=", 1)])])
star("beyond:star_lucan_6", "Banishing Light", "Round Start: Silence every enemy.",
     [ab("round_start", [op("silence", target="all_enemies"), counter("sanctified", 1)], [cmp(N("enemies"), ">=", 1)])])
# Nell Blackwing (Carrion)
star("beyond:star_nell_4", "Murder of Crows", "When an enemy dies, a Carrion Crow comes for the scraps (summon one, once "
     "a round).", [ab("enemy_dies", [summon("beyond:carrion_crow")], per_round=1)])
star("beyond:star_nell_6", "Pecking Order", "Round Start: The flock dives: deal 1 to the weakest enemy for each ally you "
     "have.", [ab("round_start", [dmg("weakest_enemy", N("allies"))], [cmp(N("enemies"), ">=", 1)])])
# Grimwald (Vigil)
star("beyond:star_grimwald_4", "Stone Skin", "When you summon an ally with Vigil, grant it Tough.",
     [ab("ally_summoned", [grant("event_unit", "tough")], [has_kw("beyond:vigil")])])
star("beyond:star_grimwald_6", "Six Hundred Years", "When an ally blocks, the whole cathedral stirs: grant your allies "
     "+1|+1.", [ab("ally_blocks", [buff("all_allies", 1, 1)])])
# The 2-star mana gem for the five whose 2-star was "+0|+1 on summon".
for _key, _name in (("linnet", "Stitched Together"), ("thale", "Keen Eye"), ("edmund", "Thick Hide"),
                    ("aisling", "Echoes"), ("lucan", "Blessed Bread"), ("nell", "Nest Lining"),
                    ("grimwald", "Weathered")):
    star("beyond:star_%s_2" % _key, _name, "Game Start: Gain 1 mana gem. When you summon an ally, grant it +0|+1.",
         [gem_game_start(), ab("ally_summoned", [buff("event_unit", 0, 1)])])


# ======================================================================================== The Gilded Necropolis
# Vizier Teremun (Tithe: enemy cards cost more, shattered gems)
star("beyond:star_teremun_6", "Debts Come Due", "Round End: Once you've tithed 3 cards, the enemy pays interest: deal 1 "
     "to the enemy Nexus for each card left in their hand (up to 4).",
     [ab("round_end", [dmg("enemy_nexus", {"min": [N("enemy_hand"), 4]})],
         [at_least("tithed", 3), cmp(N("enemy_hand"), ">=", 1)])])
# Queen Nefrekka (Deathless, Embalm)
star("beyond:star_nefrekka_6", "Dynasty Without End", "When an ally refuses to die, it is wrapped again: it gets "
     "Deathless back and +1|+1 (twice a round). Your dead just won't stay dead.",
     [ab("ally_refuses_death", [grant("event_unit", "deathless"), buff("event_unit", 1, 1)], per_round=2)])
# Takharu (Sacred Scarabs reborn into the deck)
star("beyond:star_takharu_4", "Burning Wings", "When a Sacred Scarab dies, it bursts into sparks: deal 1 to the enemy "
     "Nexus.", [ab("ally_dies", [dmg("enemy_nexus", 1)], [card_is("beyond:sacred_scarab")])])
star("beyond:star_takharu_6", "The Sun Always Rises", "When a Sacred Scarab dies, a new one hatches at once with "
     "+1|+1 (summon a Sacred Scarab, twice a round). The dawn never ends.",
     [ab("ally_dies", [summon("beyond:sacred_scarab"), buff("summoned", 1, 1)], [card_is("beyond:sacred_scarab")],
         per_round=2)])
# Mereku (Canopic jars)
star("beyond:star_mereku_4", "Every Tomb Has a Jar", "When you summon an ally, grant it Canopic (when it dies, create a "
     "Canopic Jar in hand).", [ab("ally_summoned", [grant("event_unit", "beyond:canopic")],
                                   [not_(has_kw("beyond:canopic"))])])
star("beyond:star_mereku_6", "The Weighing of the Heart", "When you open a Canopic Jar, its blessing spreads: grant all "
     "your allies +1|+1.", [ab("card_played", [buff("all_allies", 1, 1)], [card_is("beyond:canopic_jar")])])
# Ashenti (Shroud: the strongest enemy gets -2|-0)
star("beyond:star_ashenti_4", "Sandstorm", "When you summon an ally with Shroud, the weakest enemy gets -2|-0 too.",
     [ab("ally_summoned", [buff("weakest_enemy", -2, 0)], [has_kw("beyond:shroud"), cmp(N("enemies"), ">=", 1)])])
star("beyond:star_ashenti_6", "Buried Alive", "Round End: The sand swallows every enemy with 0 Power (kill up to 3).",
     [ab("round_end", [op("repeat", times=3, effects=[
         when(op("kill", target="weakest_enemy"),
              [cmp(N("enemies"), ">=", 1), cmp({"stat": "power", "of": "weakest_enemy"}, "<=", 0)])])])])
# Nebkhet (Monument)
star("beyond:star_nebkhet_4", "Scaffolding", "When you summon an ally with Monument, the work starts at once: grant your "
     "strongest other ally +1|+1.", [ab("ally_summoned", [buff("strongest_other_ally", 1, 1), counter("monuments", 1)],
                                        [has_kw("beyond:monument")])])
star("beyond:star_nebkhet_6", "A City of Stone", "When you summon an ally, its Power rises to match its Health. Statues "
     "and walls march to war.",
     [ab("ally_summoned", [op("set_stats", target="event_unit", power={"stat": "health", "of": "event_unit"})],
         [cmp({"stat": "health", "of": "event_unit"}, ">", {"stat": "power", "of": "event_unit"})])])
# Saphiri (Solar, spells)
star("beyond:star_saphiri_4", "Burning Prayer", "When you cast a spell, deal 1 to the weakest enemy (twice a round).",
     [ab("spell_cast", [dmg("weakest_enemy", 1)], [cmp(N("enemies"), ">=", 1)], per_round=2)])
star("beyond:star_saphiri_6", "High Noon", "The first spell you cast each round is cast twice.",
     [ab("spell_cast", [op("copy_spell")], per_round=1)])
# Hekau (Riddle, Foresee, Stun)
star("beyond:star_hekau_4", "Riddle of the Sphinx", "When you summon an ally with Riddle, Stun the weakest enemy (once a "
     "round). It can't answer.", [ab("ally_summoned", [op("stun", target="weakest_enemy")],
                                     [has_kw("beyond:riddle"), cmp(N("enemies"), ">=", 1)], per_round=1)])
star("beyond:star_hekau_6", "Turned to Stone", "When you attack, every Stunned enemy turns to stone: kill it.",
     [ab("ally_attacks", [op("kill", target="stunned_enemies")], per_round=1)])
# Ourin (Sandglass)
star("beyond:star_ourin_4", "Quickened Hours", "When you summon an ally, give it 1 Sandglass.",
     [ab("ally_summoned", [stacks("event_unit", "beyond:sandglass", 1)])])
star("beyond:star_ourin_6", "Midnight", "When an ally attacks, the hour tolls: deal 1 to the enemy Nexus, and the "
     "ally turns its glass (it gains 2 Sandglass for its next attack).",
     [ab("ally_attacks", [dmg("enemy_nexus", 1), stacks("event_unit", "beyond:sandglass", 2)])])
# Abaket (Pounce)
star("beyond:star_abaket_4", "Pack Hunters", "When you summon an ally, grant it Pounce.",
     [ab("ally_summoned", [grant("event_unit", "beyond:pounce")], [not_(has_kw("beyond:pounce"))])])
star("beyond:star_abaket_5", "Sharp Claws", "When an ally with Pounce attacks, it pounces twice: deal 1 more to the "
     "weakest enemy.", [ab("ally_attacks", [dmg("weakest_enemy", 1)], [has_kw("beyond:pounce"), cmp(N("enemies"), ">=", 1)])])
star("beyond:star_abaket_6", "Hunting Season", "When an ally with Pounce attacks, it pounces on the enemy Nexus too "
     "(deal 1) and gets Overwhelm this round.",
     [ab("ally_attacks", [dmg("enemy_nexus", 1), grant("event_unit", "overwhelm", "round")], [has_kw("beyond:pounce")])])

# ============================================================================== Hikari Academy: Rin Kagehara
star("beyond:star_rin_4", "Castling", "When you summon an ally, grant it Promote (once a round).",
     [ab("ally_summoned", [grant("event_unit", "beyond:promote")], [not_(has_kw("beyond:promote"))], per_round=1)])
star("beyond:star_rin_6", "Endgame", "When an ally strikes the enemy Nexus, deal 1 more to it. Once your units have "
     "promoted 12 times, you win.",
     [ab("ally_strikes_nexus", [dmg("enemy_nexus", 1)]),
      ab("round_end", [op("win_game", reason="the endgame is won")], [at_least("promotions", 12)])])

# The 2-star mana gem for every champion whose 2-star lacks it (the base rework gave every base champion one). Their
# themed perk stays; apply() puts "Game Start: Gain 1 mana gem." in front.
ADD_GEM = ["beyond:star_%s_2" % k for k in ("kenzo", "teremun", "nefrekka", "takharu", "mereku", "ashenti", "nebkhet",
                                             "saphiri", "wren", "rin", "grady", "hekau", "ourin", "abaket")]


# ============================================================================== Expansion 1 (pipeline 3 champions)
# Their stars were already themed; the 2-stars get the mana gem (ADD_GEM_E1 below) and four capstones that repeated a
# levelled form or did little get rebuilt.
star("expansion1:star_gilda_6", "Masterwork", "When an item on an ally is Honed to legendary, grant that ally +2|+2 and "
     "Overwhelm, and the whole workshop cheers: Hone every ally's items once more (twice a round).",
     [ab("ally_honed", [buff("event_unit", 2, 2), grant("event_unit", "overwhelm"),
                        op("hone", target="all_allies", amount=1, each=True)],
         [{"type": "event_rarity_at_least", "rarity": "legendary"}], per_round=2)])
star("expansion1:star_agathe_6", "The Long Procession", "Round Start: If the enemy has more units than you, their weakest "
     "unit wanders over to your side (take it).",
     [ab("round_start", [op("steal_unit", target="weakest_enemy")], [cmp(N("enemies"), ">", N("allies"))])])
star("expansion1:star_corisande_6", "Three Moves Ahead", "Round Start: Make one more Gambit. If it comes true, deal 2 to "
     "the enemy's strongest unit and draw 1.",
     [ab("round_start", [op("gambit", pay=[dmg("strongest_enemy", 2), draw(1)])])])
star("expansion1:star_almer_6", "Year-Keeper", "Every time the Wheel turns, grant your allies +1|+1.",
     [ab("season_turns", [buff("all_allies", 1, 1)])])

# ============================================================================= base and Expansion 1 repeat fixes
# Anselm: his levelled forms already make a Turning Tide every Round End.
star("base:star_anselm_6", "Full Tide", "When you summon an ally, grant it +1|+1 for every 2 Returns you have (up to "
     "+3|+3) and Elusive this round: the tide carries it past the guards.",
     [ab("ally_summoned", [buff("event_unit", {"min": [3, {"div": [C("returns"), 2]}]}, {"min": [3, {"div": [C("returns"), 2]}]}),
                           grant("event_unit", "elusive", "round")], [at_least("returns", 2)])])
# Hollis: no more Waymarker Stones every round (his own card makes them).
star("base:star_hollis_6", "The City Rises", "Round Start: Refill 1 mana for each landmark you have (up to 3). When you "
     "play a landmark, grant all allies +0|+1. When you have played 5 landmarks in a battle, the city is built: you win.",
     [ab("round_start", [op("refill_mana", amount={"min": [N("landmarks"), 3]})], [cmp(N("landmarks"), ">=", 1)]),
      ab("card_played", [counter("city_stones", 1), buff("all_allies", 0, 1)],
         [{"type": "event_card_type", "card_type": "landmark"}]),
      ab("card_played", [op("win_game", reason="the city is built")],
         [{"type": "event_card_type", "card_type": "landmark"}, at_least("city_stones", 5)])])
# Liesl: the 1-star and her final form make Loose Threads; the 2- and 4-stars don't any more.
star("base:star_liesl_2", "Spare Spool", "Game Start: Gain 1 mana gem. The first time you create a card each round, "
     "heal your Nexus 1.",
     [gem_game_start(), ab("card_created", [heal("own_nexus", 1)], per_round=1)])
star("base:star_liesl_4", "Endless Weave", "When you create a card, grant your champions +1|+0 and deal 1 to the enemy "
     "Nexus (twice each round).",
     [ab("card_created", [buff("ally_champions", 1, 0), dmg("enemy_nexus", 1)], per_round=2)])
# Orla: her own card makes the Iron Edges.
star("base:star_orla_6", "Proving Strike", "When you equip an ally, grant it Overwhelm and Tough, and it proves the "
     "blade at once: it deals damage equal to its Power to the weakest enemy (twice each round).",
     [ab("ally_equipped", [grant("event_unit", "overwhelm"), grant("event_unit", "tough")]),
      ab("ally_equipped", [dmg("weakest_enemy", {"stat": "power", "of": "event_unit"})], [cmp(N("enemies"), ">=", 1)],
         per_round=2)])
# Tamsin: her levelled forms make Ticking Shards when she casts.
star("base:star_tamsin_3", "Wind-Up III", "Game Start: Count 2 spells toward Tamsin's level-up and create a Ticking "
     "Shard in hand. The first spell you cast each round draws 1.",
     [ab("game_start", [counter("spells_cast", 2), create("base:ticking_shard")]),
      ab("spell_cast", [draw(1)], per_round=1)])
# Juniper: one Spare Cog star (the 1-star, replaced by the 3-star).
star("expansion1:star_juniper_2", "Oiled Gears", "Game Start: Gain 1 mana gem and add 1 Flurry.",
     [gem_game_start(counter("flurries", 1))])
star("expansion1:star_juniper_6", "Perpetual Motion", "When you play your 4th card in a round, refill 2 mana and grant "
     "your allies +1|+1 (once a round). The clock never winds down.",
     [ab("card_played", [op("refill_mana", amount=2), buff("all_allies", 1, 1)],
         [cmp(C("cards_played_round"), ">=", 4)], per_round=1)])
# Severine and Wynn: the 2-star no longer repeats the 1-/3-star card.
star("expansion1:star_severine_2", "Fine Print", "Game Start: Gain 1 mana gem. The first time an ally dies each round, "
     "the debt is collected: deal 1 to the enemy Nexus.",
     [gem_game_start(), ab("ally_dies", [dmg("enemy_nexus", 1)], per_round=1)])
star("expansion1:star_wynn_2", "Pocket Dice", "Game Start: Gain 1 mana gem. The first time you play a card each round, "
     "heal your Nexus 1.", [gem_game_start(), ab("card_played", [heal("own_nexus", 1)], per_round=1)])

# Skarn: a capstone worth the climb.
star("base:star_skarn_6", "Junk to Treasure", "When you discard a unit, it crawls out of the heap: summon a copy of it "
     "(once a round). When you discard a spell, the costliest card in your hand costs 1 less (twice a round).",
     [ab("card_discarded", [op("summon_copy")], [{"type": "event_card_type", "card_type": "unit"}], per_round=1),
      ab("card_discarded", [op("reduce_cost", cards="costliest_hand_card", amount=1)],
         [{"type": "event_card_type", "card_type": "spell"}], per_round=2)])
# Dagny: the second charge hits like the first.
star("expansion1:star_dagny_6", "Endless Charge", "When an ally attacks in your second attack of a round, grant it "
     "+2|+1 and Overwhelm. The first time an ally strikes the enemy Nexus each round, add 1 Gallop.",
     [ab("ally_attacks", [buff("event_unit", 2, 1), grant("event_unit", "overwhelm")],
         [cmp(C("attacks_round"), ">=", 2)]),
      ab("ally_strikes_nexus", [counter("gallops", 1)], per_round=1)])

# Specimen V: the 4-star summons the Lab Drones, so the 2-star doesn't.
star("base:star_specimen_v_2", "Spare Parts", "Game Start: Gain 1 mana gem. The first time an ally dies each round, "
     "heal your Nexus 1.", [gem_game_start(), ab("ally_dies", [heal("own_nexus", 1)], per_round=1)])
# Nell: the 6-star dives every Round Start, so the 5-star feeds on deaths instead.
star("beyond:star_nell_5", "Carrion Feast", "When an enemy dies, grant your strongest ally +1|+0 (twice a round).",
     [ab("enemy_dies", [buff("strongest_ally", 1, 0)], per_round=2)])

# Malachar (astra_torment): mirrors tools/balance_astralab.py, which owns the Astralab stars (change both together).
star("astra_torment:star_malachar_4", "Rack and Ruin", "When your opponent plays a card, deal 1 to their strongest unit "
     "(twice each round).", [ab("enemy_plays", [dmg("strongest_enemy", 1)], [cmp(N("enemies"), ">=", 1)], per_round=2)])

ADD_GEM += ["expansion1:star_%s_2" % k for k in ("gilda", "peregrine", "agathe", "dorrit", "wenna", "corisande",
                                                  "tessaly", "sabine", "kesh", "almer")]


# ------------------------------------------------------------------------------------------------- apply
def _files(kind):
    out = []
    for pack in [os.path.join(CONTENT, "base")] + sorted(glob.glob(os.path.join(CONTENT, "packs", "*"))):
        if os.path.exists(os.path.join(pack, kind + ".json")):
            out.append(os.path.join(pack, kind + ".json"))
        out += sorted(glob.glob(os.path.join(pack, kind, "*.json")))
    return out


def _write(path, data):
    with open(path, "w", encoding="utf-8") as f:
        json.dump(data, f, indent=2, ensure_ascii=False)
        f.write("\n")


def node_name(star_n, name):
    return "%d Star%s: %s" % (star_n, "" if star_n == 1 else "s", name)


def apply(check=False):
    found, differ = set(), []
    for path in _files("powers"):
        with open(path, encoding="utf-8") as f:
            data = json.load(f)
        changed = False
        for p in data.get("powers", []):
            if p["id"] in ADD_GEM:
                found.add(p["id"])
                if "gain_gem" not in json.dumps(p.get("abilities", [])):
                    differ.append(p["id"])
                    p["abilities"] = [gem_game_start()] + p.get("abilities", [])
                    p["text"] = "Game Start: Gain 1 mana gem. " + p.get("text", "")
                    changed = True
            if p["id"] in CHANGES:
                name, text, abilities = CHANGES[p["id"]]
                found.add(p["id"])
                if p.get("name") != name or p.get("text") != text or p.get("abilities") != abilities:
                    differ.append(p["id"])
                    p["name"], p["text"], p["abilities"] = name, text, abilities
                    changed = True
        if changed and not check:
            _write(path, data)
    for path in _files("constellations"):
        with open(path, encoding="utf-8") as f:
            data = json.load(f)
        changed = False
        for const in data.get("constellations", []):
            for n in const.get("nodes", []):
                pw = n.get("effect", {}).get("powers", [])
                if n.get("kind") == "star" and len(pw) == 1 and pw[0] in CHANGES:
                    want = node_name(n.get("star", 0), CHANGES[pw[0]][0])
                    if n.get("name") != want:
                        differ.append(const["id"] + "/" + n["id"])
                        n["name"] = want
                        changed = True
        if changed and not check:
            _write(path, data)
    missing = sorted((set(CHANGES) | set(ADD_GEM)) - found)
    if missing:
        print("Unknown star powers:", ", ".join(missing))
        return 1
    if check:
        if differ:
            print("Differ from tools/star_uniqueness_pass.py:", ", ".join(differ))
            return 1
        print("All %d star powers match." % (len(CHANGES) + len(ADD_GEM)))
        return 0
    print("Rewrote %d of %d star powers and node names." % (len(differ), len(CHANGES)))
    return 0


if __name__ == "__main__":
    sys.exit(apply("--check" in sys.argv))
