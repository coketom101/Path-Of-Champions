"""Second level-ups: a third form for every champion that levelled only once (2026-12-04, Thomas asked).

Each champion's levelled form gets a `level_up` into a new final form (id <form>_3, or _l3 in the Astralab
packs): its own condition, bigger stats and a stronger, playstyle-defining effect. Kael and Corvin get one
final form for each path; the twins get one each; Oren's masks and Rosalind's two stances all lead into a
single final form that keeps every part at once. Eternus has no level-up (playing him wins), so he has none.

What the script does (idempotent, run from the repo root: python tools/level3_forms.py):
  - adds the new forms to fragment files content/base/cards/level3_forms.json and
    content/packs/expansion1/cards/level3_forms.json, and appends the Astralab ones to their packs' cards.json
    (tools/balance_astralab.py applies the same patch through astra_patch(), so a re-balance keeps them);
  - edits the levelled forms in place: level_up, "Level up: ..." text, and the extra counter they now keep
    adding when their counter used to stop at the first level-up (Pride, Command, Bond, ...);
  - widens every `champion_on_board` / `event_card_is` condition that names a levelled form so the final
    form counts too (star powers, relics, the twins' bond, Rosalind's stances, Wynn's Table, ...).
The JSON is the source of truth after tuning; re-running rewrites the new forms from DESIGNS.
Everything is original (names, numbers, text)."""
import copy
import glob
import json
import os
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
FRAGMENT = "level3_forms.json"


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

def drain(target, n):
    return {"op": "drain", "target": target, "amount": n}

def perm(target, p, h, **extra):
    return dict({"op": "buff", "target": target, "power": p, "health": h, "duration": "permanent"}, **extra)

def temp(target, p, h, **extra):
    return dict({"op": "buff", "target": target, "power": p, "health": h, "duration": "round"}, **extra)

def grant(target, keyword, duration="permanent"):
    return {"op": "grant_keyword", "target": target, "keyword": keyword, "duration": duration}

def draw(n):
    return {"op": "draw", "amount": n}

def counter(name, n=1):
    return {"op": "add_counter", "counter": name, "amount": n}

def reset(name):
    return {"op": "add_counter", "counter": name, "amount": {"sub": [0, {"counter": name}]}}

def summon(card, n=1):
    e = {"op": "summon", "card": card}
    if n != 1:
        e["count"] = n
    return e

def create(card):
    return {"op": "create", "card": card}

def cheaper(n, cards="newest_hand_card"):
    return {"op": "reduce_cost", "cards": cards, "amount": n}

def stacks(target, keyword, n):
    return {"op": "add_stacks", "target": target, "keyword": keyword, "amount": n}

def cmp(left, op, right):
    return {"type": "compare", "left": left, "op": op, "right": right}

def ctr(name):
    return {"counter": name}

def count(what):
    return {"count": what}

def is_type(t):
    return {"type": "event_card_type", "card_type": t}

def on_board(*cards):
    conds = [{"type": "champion_on_board", "card": c} for c in cards]
    return conds[0] if len(conds) == 1 else {"type": "any", "conditions": conds}

ALONE = [cmp(count("allies"), "==", 1)]
FIRST_CARD = [cmp(ctr("cards_played_round"), "==", 1)]
B, X = "base:", "expansion1:"
E, T = "astra_elight:", "astra_torment:"


def chord(effects):
    """Rosalind's Chord bookkeeping (a unit and a spell in one round), as on her stance forms."""
    return [
        ab("round_start", [reset("chord_u"), reset("chord_s"), reset("chord_done")]),
        ab("card_played", [counter("chord_u")], [is_type("unit")]),
        ab("card_played", [counter("chord_s")], [is_type("spell")]),
        ab("card_played", [counter("chord_done")] + effects,
           [cmp(ctr("chord_u"), ">=", 1), cmp(ctr("chord_s"), ">=", 1), cmp(ctr("chord_done"), "<=", 0)]),
    ]


def hesper_release(at_least, cap):
    spend = [dmg("all_enemies", ctr("charge")), dmg("enemy_nexus", {"min": [cap, {"div": [ctr("charge"), 2]}]}),
             reset("charge"), counter("releases")]
    return ab("round_end", spend, [cmp(ctr("charge"), ">=", at_least)])


TWINS_LEVELLED = [on_board(X + "corwen_2", X + "corwen_3"), on_board(X + "ilka_2", X + "ilka_3")]
DEBTS = {"add": [ctr("owes_blood"), ctr("owes_hunger"), ctr("owes_stone")]}
CORRA_HOARD = [ab("round_end", [counter("hoard")], [cmp(count("hand"), ">=", 5)]),
               ab("round_end", [draw(1)], [cmp(count("hand"), "<", 5)])]
QUAKE = [is_type("unit"), cmp({"event_cost": True}, ">=", 6)]


# ---------- designs ----------
# from: the levelled form(s) that level up into this one; level: the condition on them (counter, at_least, text);
# l2_abilities / l2_text: what the levelled forms gain so the counter keeps growing after the first level-up.
DESIGNS = [
    dict(frm=[B + "veyra_2"], id=B + "veyra_3", name="Veyra, Crimson Sovereign", power=6, health=8,
         keywords=["lifesteal", "regeneration"], level=("allies_survived_damage", 12, "allies survived damage 12 times"),
         text="Round Start: Deal 1 to all allies. When an ally survives damage, grant it +1|+1 (three times each round).",
         abilities=[ab("round_start", [dmg("all_allies", 1)]),
                    ab("ally_survives_damage", [perm("event_unit", 1, 1)], per_round=3)],
         look="enthroned on a seat of red crystal above a field of kneeling warriors who bear healed scars, a crown of floating blood-red glass"),
    dict(frm=[B + "orla_2"], id=B + "orla_3", name="Orla, Mother of Blades", power=5, health=7, keywords=[],
         level=("allies_equipped", 7, "you equip allies 7 times"),
         text="Round Start: Grant your equipped allies +2|+1. When you equip an ally, grant it Quick Attack; the first time each round, also draw 1.",
         abilities=[ab("round_start", [perm("all_equipped_allies", 2, 1)]),
                    ab("ally_equipped", [grant("event_unit", "quick_attack")]),
                    ab("ally_equipped", [draw(1)], per_round=1)],
         look="standing before a towering forge wall hung with dozens of glowing new blades, handing a sword to a kneeling knight"),
    dict(frm=[B + "kael_2"], id=B + "kael_3", name="Kael, the Undefeated", power=6, health=6,
         keywords=["challenger", "fury", "quick_attack"], level=("self_kills", 5, "I get 5 kills"),
         text="When I kill a unit, heal me fully. The first time each round, also draw 1.",
         abilities=[ab("on_kill", [heal("self", 99)]), ab("on_kill", [draw(1)], per_round=1)],
         look="alone in the centre of a roaring sand arena, raising a notched blade over his head, the crowd on its feet"),
    dict(frm=[B + "kael_warlord"], id=B + "kael_warlord_3", name="Kael, Arena Sovereign", power=6, health=7,
         keywords=["challenger", "tough"], level=("ally_kills", 7, "your allies kill 7 units"),
         text="Round Start: Grant other allies +1|+1 this round. When an ally kills a unit, grant it +1|+0 and me +1|+1.",
         abilities=[ab("round_start", [temp("other_allies", 1, 1)]),
                    ab("ally_kills", [perm("event_unit", 1, 0), perm("self", 1, 1)])],
         form_look="a battle-scarred bald pit warlord with tribal paint, now wearing a crown of bronze arena spikes and a long orange war cloak, "
                   "seated on a throne of shields above the arena, his fighters saluting him with raised blades, torchlight"),
    dict(frm=[B + "ysolde_2"], id=B + "ysolde_3", name="Ysolde, the Long Winter", power=5, health=8, keywords=[],
         level=("countdowns_completed", 4, "4 allied countdowns end"),
         text="Round Start: Frostbite the strongest enemy and advance your landmarks 1. When an allied countdown ends, deal 2 to each Frostbitten enemy; once each round, also create a Frost Obelisk in hand.",
         abilities=[ab("round_start", [{"op": "frostbite", "target": "strongest_enemy"},
                                       {"op": "advance_countdown", "target": "all_ally_landmarks", "amount": 1}]),
                    ab("ally_countdown_completes", [dmg("frostbitten_enemies", 2)]),
                    ab("ally_countdown_completes", [create(B + "frost_obelisk")], per_round=1)],
         look="hovering above a frozen sea in a storm of snow, a ring of ice obelisks rising around her, enemies frozen mid-stride"),
    dict(frm=[B + "tamsin_2"], id=B + "tamsin_3", name="Tamsin, the Thirteenth Hour", power=5, health=6, keywords=[],
         level=("spells_cast", 8, "cast 8 spells"),
         text="Round Start: Gain 1 spell mana. When you cast a spell, deal 2 to the enemy Nexus. Twice each round, also create a Ticking Shard in hand.",
         abilities=[ab("round_start", [{"op": "gain_spell_mana", "amount": 1}]),
                    ab("spell_cast", [dmg("enemy_nexus", 2)]),
                    ab("spell_cast", [create(B + "ticking_shard")], per_round=2)],
         look="inside a giant clock tower at the stroke of thirteen, brass gears spinning around her, glowing shards ticking in the air"),
    dict(frm=[B + "corvin_2"], id=B + "corvin_3", name="Corvin, King Beneath the Fen", power=7, health=7, keywords=[],
         level=("allies_died", 10, "10 allies die"),
         text="When an ally dies, grant me +1|+0; twice each round, also heal your Nexus 1. Round End: Revive your 2 most recently dead allies.",
         abilities=[ab("ally_dies", [perm("self", 1, 0)]), ab("ally_dies", [heal("own_nexus", 1)], per_round=2),
                    ab("round_end", [{"op": "revive", "count": 2}])],
         look="crowned with antlers of black bog-oak, standing waist-deep in a glowing green fen as an army of the risen dead climbs out around him"),
    dict(frm=[B + "corvin_ferryman"], id=B + "corvin_ferryman_3", name="Corvin, Toll of the Last River", power=7, health=7, keywords=[],
         level=("enemies_died", 10, "10 enemies die"),
         text="When an ally dies, grant me +1|+0. When an enemy dies, summon a Bone Wisp and drain 1 from the enemy Nexus. Three times per round.",
         abilities=[ab("ally_dies", [perm("self", 1, 0)]),
                    ab("enemy_dies", [summon(B + "bone_wisp"), drain("enemy_nexus", 1)], per_round=3)],
         form_look="a gaunt hooded ferryman in a tattered green coat standing on the prow of a vast black barge on a teal river of mist, "
                   "a great lantern held high, a crowd of pale wisps rowing for him, one single scene"),
    dict(frm=[B + "nerra_2"], id=B + "nerra_3", name="Nerra, Queen of the Open Sea", power=6, health=6,
         keywords=["elusive", "quick_attack"], level=("nexus_strikes", 5, "allies strike the enemy Nexus 5 times"),
         text="When an ally strikes the enemy Nexus, deal 1 more to it. When I strike the enemy Nexus, Rally and grant your other allies Elusive this round. Once per round.",
         abilities=[ab("ally_strikes_nexus", [dmg("enemy_nexus", 1)]),
                    ab("on_nexus_strike", [{"op": "rally"}, grant("other_allies", "elusive", "round")], per_round=1)],
         look="standing on the bow of a storm-lashed flagship leading a fleet through lightning, her sabre pointing at a burning harbour"),
    dict(frm=[B + "varek_2"], id=B + "varek_3", name="Varek, Pride Unbroken", power=8, health=8,
         keywords=["challenger", "quick_attack", "tough"], level=("pride", 12, "12 Pride"),
         l2_text="When I attack, grant me +1|+0 and add 1 Pride. When I kill a unit, deal 2 to the enemy Nexus and add 2 Pride.",
         l2_abilities=[ab("on_attack", [counter("pride")]), ab("on_kill", [counter("pride", 2)])],
         text="When I attack, grant me +1|+0 and add 1 Pride. When I kill a unit, deal 3 to the enemy Nexus and add 2 Pride; the first time each round, also Rally.",
         abilities=[ab("on_attack", [perm("self", 1, 0), counter("pride")]),
                    ab("on_kill", [dmg("enemy_nexus", 3), counter("pride", 2)]),
                    ab("on_kill", [{"op": "rally"}], per_round=1)],
         look="standing on a heap of broken enemy shields in an ash-grey duelling ring, blade lowered, a cloak of ember sparks behind him"),
    dict(frm=[B + "gorm_2"], id=B + "gorm_3", name="Gorm, Maw of the Marsh", power=8, health=10,
         keywords=["regeneration", "overwhelm"], level=("morsels_eaten", 10, "10 Morsels eaten"),
         text="Round Start: Summon 3 Morsels. When I kill a unit, heal your Nexus 3.",
         abilities=[ab("round_start", [summon(B + "morsel", 3)]), ab("on_kill", [heal("own_nexus", 3)])],
         look="grown as large as a hill, half-sunk in a steaming marsh, his gaping jaws swallowing a whole fallen tree"),
    dict(frm=[B + "sorvane_2"], id=B + "sorvane_3", name="Sorvane, the Endless Legion", power=8, health=8,
         keywords=["fearsome", "overwhelm"], level=("allies_died", 12, "12 allies have died"),
         text="Round Start: Summon 3 Legion Soldiers. When an allied Soldier dies, grant your champions +1|+1.",
         abilities=[ab("round_start", [summon(B + "legion_soldier", 3)]),
                    ab("ally_dies", [perm("ally_champions", 1, 1)], [{"type": "event_card_subtype", "subtype": "soldier"}])],
         look="on a black iron throne carried by soldiers, an endless column of legionaries marching past beneath crimson banners"),
    dict(frm=[B + "hessa_2"], id=B + "hessa_3", name="Hessa, Flame That Never Cools", power=7, health=7,
         keywords=["tough", "overwhelm"], level=("forges", 15, "you have Forged 15 times"),
         text="Round Start: Forge your equipped allies 2. When you equip an ally, Forge it 2 and grant it Overwhelm.",
         abilities=[ab("round_start", [{"op": "forge", "target": "all_equipped_allies", "amount": 2}]),
                    ab("ally_equipped", [{"op": "forge", "target": "event_unit", "amount": 2}, grant("event_unit", "overwhelm")])],
         look="her hammer raised over an anvil of white-hot metal, a river of molten steel flowing behind her, sparks forming a halo"),
    dict(frm=[B + "mirela_2"], id=B + "mirela_3", name="Mirela, the Ninth Sky", power=7, health=7, keywords=["elusive"],
         level=("foresees", 10, "you have Foreseen 10 times"),
         text="Round Start: Foresee 2, then Conjure a spell that costs 4 or less; it costs 2 less. When you Foresee, draw 1 (once per round).",
         abilities=[ab("round_start", [{"op": "foresee", "amount": 2}, {"op": "conjure", "card_type": "spell", "max_cost": 4}, cheaper(2)]),
                    ab("foreseen", [draw(1)], per_round=1)],
         look="floating among nine burning stars that orbit her outstretched hands, a whole constellation unfolding behind her"),
    dict(frm=[B + "lio_2"], id=B + "lio_3", name="Lio, the Endless Chorus", power=6, health=7, keywords=["quick_attack"],
         level=("spells_cast", 12, "you have cast 12 spells"),
         text="When you cast a spell: Cast a copy of it (twice per round) and grant me +2|+2 this round.",
         abilities=[ab("spell_cast", [{"op": "copy_spell"}], per_round=2), ab("spell_cast", [temp("self", 2, 2)])],
         look="singing on a starlit hill while a choir of glowing echoes of themself sings back from every direction"),
    dict(frm=[B + "tova_2"], id=B + "tova_3", name="Tova, Marshal of the Reed Line", power=7, health=7,
         keywords=["support", "challenger"], level=("command", 6, "6 Command"),
         l2_text="Support: Grant it +2|+1 and Overwhelm this round and add 1 Command. When I attack, grant other allies +1|+0 this round.",
         l2_abilities=[ab("on_support", [counter("command")])],
         text="Support: Grant it +3|+1 and Overwhelm this round. When I attack, grant other allies +1|+1 this round.",
         abilities=[ab("on_support", [temp("event_unit", 3, 1), grant("event_unit", "overwhelm", "round"), counter("command")]),
                    ab("on_attack", [temp("other_allies", 1, 1)])],
         look="at the front of a long shield wall in a reed marsh, her banner planted, a hundred soldiers advancing in step behind her"),
    dict(frm=[B + "skarn_2"], id=B + "skarn_3", name="Skarn, Lord of the Heap", power=7, health=6, keywords=["overwhelm"],
         level=("cards_discarded", 7, "you have discarded 7 cards"),
         text="When you discard a card, grant me +1|+1 and deal 1 to the enemy Nexus. Twice each round, also draw 1.",
         abilities=[ab("card_discarded", [perm("self", 1, 1), dmg("enemy_nexus", 1)]), ab("card_discarded", [draw(1)], per_round=2)],
         look="sitting on a mountain of scrap metal like a throne, a crown hammered from bottle caps and gears, junk golems at his feet"),
    dict(frm=[B + "oren_2", B + "oren_2_stag", B + "oren_2_serpent", B + "oren_2_bear"], id=B + "oren_3", name="Oren, Every Face",
         power=7, health=7, keywords=["quick_attack", "tough"], level=("masks_worn", 10, "10 masks worn"),
         text="Wears every great mask at once. When I attack, deal 2 to all enemies. When I strike the enemy Nexus, draw 1 and heal your Nexus 3. When I block, grant me +3|+0 this round. Round Start: Grant my other allies +1|+1 this round.",
         abilities=[ab("on_attack", [dmg("all_enemies", 2)]),
                    ab("on_nexus_strike", [draw(1), heal("own_nexus", 3)]),
                    ab("on_block", [temp("self", 3, 0)]),
                    ab("round_start", [temp("other_allies", 1, 1)])],
         look="his face hidden behind a great mask that merges a stag, a serpent and a bear, spirit animals of all three rising behind him in a storm-lit forest"),
    dict(frm=[B + "brisa_2"], id=B + "brisa_3", name="Brisa, Shield of the Village", power=6, health=8,
         keywords=["tough", "challenger"], level=("bond", 8, "8 Bond"),
         l2_text="When you cast a spell on an ally, grant it +1|+1 and Barrier this round and add 1 Bond. Round Start: Heal all allies 2 and your Nexus 2.",
         l2_abilities=[ab("spell_cast", [counter("bond")], [{"type": "event_unit_is_ally"}])],
         text="When you cast a spell on an ally, grant it +2|+2 and Barrier this round and heal your Nexus 1. Round Start: Heal all allies 3 and grant them +0|+1.",
         abilities=[ab("spell_cast", [temp("event_unit", 2, 2), grant("event_unit", "barrier", "round"), heal("own_nexus", 1)],
                       [{"type": "event_unit_is_ally"}]),
                    ab("round_start", [heal("all_allies", 3), perm("all_allies", 0, 1)])],
         look="standing in front of the whole village with her arms spread wide, a dome of warm golden light shielding everyone behind her"),
    dict(frm=[B + "idris_2"], id=B + "idris_3", name="Idris, the Final Chapter", power=6, health=8, keywords=["tough"],
         level=("pages_unwritten", 18, "18 of their cards discarded by your cards"),
         text="Round Start: The enemy discards the top 2 cards of their deck. When they draw a card, deal 1 to their Nexus. Round End: If their deck is empty, you win.",
         abilities=[ab("round_start", [{"op": "mill", "side": "enemy", "amount": 2}, counter("pages_unwritten", 2)]),
                    ab("enemy_draws", [dmg("enemy_nexus", 1)]),
                    ab("round_end", [{"op": "win_game", "reason": "the last page"}], [cmp(count("enemy_deck"), "<=", 0)])],
         look="closing an enormous book whose pages are blowing away as ash, the last library shelf crumbling behind her"),
    dict(frm=[B + "sefa_2"], id=B + "sefa_3", name="Sefa, Vault of Lanterns", power=7, health=8, keywords=[],
         level=("rekindled", 7, "7 Rekindled"),
         text="Round Start: Grant your strongest other ally Deathless. Round End: Revive your 2 most recently dead allies. When an ally is summoned, grant it +1|+1.",
         abilities=[ab("round_start", [grant("strongest_other_ally", "deathless")]),
                    ab("round_end", [{"op": "revive", "count": 2}, counter("rekindled")], [cmp(count("dead_allies"), ">=", 1)]),
                    ab("ally_summoned", [perm("event_unit", 1, 1)])],
         look="in a vast vault lit by a thousand floating lanterns, each one holding a small sleeping flame shaped like a person"),
    dict(frm=[B + "hollis_2"], id=B + "hollis_3", name="Hollis, Builder of Roads", power=7, health=8, keywords=["tough"],
         level=("cornerstones", 5, "5 Cornerstones"),
         l2_text="When you play a landmark, grant all allies +1|+1 and add 1 Cornerstone. Round End: Deal 1 to the enemy Nexus for each landmark you have.",
         l2_abilities=[ab("card_played", [counter("cornerstones")], [is_type("landmark")])],
         text="When you play a landmark, grant all allies +1|+1 and draw 1. Round End: Deal 2 to the enemy Nexus for each landmark you have.",
         abilities=[ab("card_played", [perm("all_allies", 1, 1), draw(1), counter("cornerstones")], [is_type("landmark")]),
                    ab("round_end", [dmg("enemy_nexus", {"mul": [2, count("landmarks")]})], [cmp(count("landmarks"), ">=", 1)])],
         look="setting the keystone of a great stone arch at the end of a road of cairns that stretches back across the whole moor"),
    dict(frm=[B + "vesna_2"], id=B + "vesna_3", name="Vesna, the Burning Library", power=7, health=6, keywords=[],
         level=("cards_discarded", 9, "you have discarded 9 cards"),
         text="When you discard a card, deal 2 to the weakest enemy and 1 to the enemy Nexus. Round Start: Discard your cheapest card, then draw 2.",
         abilities=[ab("card_discarded", [dmg("weakest_enemy", 2), dmg("enemy_nexus", 1)]),
                    ab("round_start", [{"op": "discard", "amount": 1, "pick": "cheapest"}, draw(2)], [cmp(count("hand"), ">=", 1)])],
         look="standing in a library on fire, burning pages swirling around her like a flock of birds and turning into sparks"),
    dict(frm=[B + "caius_2"], id=B + "caius_3", name="Caius, the Unending Light", power=5, health=6, keywords=[],
         level=("refractions", 7, "7 Refractions"),
         text="When you cast a spell, create a copy of it in hand that costs 2 less. Three times per round.",
         abilities=[ab("spell_cast", [{"op": "copy_to_hand", "amount": 2}, counter("refractions")], per_round=3)],
         look="at the top of a mirrored tower, a single beam of light splitting through his lens into a hundred rainbow rays over the city"),
    dict(frm=[B + "tibbet_2"], id=B + "tibbet_3", name="Tibbet, Piper of the Moor", power=5, health=6, keywords=[],
         level=("thistlings_called", 14, "14 Thistlings called"),
         text="Round Start: Summon 3 Thistlings. When I attack, grant all other allies +2|+1 this round.",
         abilities=[ab("round_start", [summon(B + "thistling", 3), counter("thistlings_called", 3)]),
                    ab("on_attack", [temp("other_allies", 2, 1)])],
         look="piping on top of a great hedge-mound while hundreds of tiny thistle creatures pour out of every burrow on the moor"),
    dict(frm=[B + "rosalind_2", B + "rosalind_dirge_2"], id=B + "rosalind_3", name="Rosalind, the Whole Song", power=7, health=8,
         keywords=[], level=("harmony", 12, "12 Harmony"),
         l2_texts={B + "rosalind_2": "When you play a unit, grant it +1|+1 and add 1 Harmony. Chord (a unit and a spell in one round): Rally. Round End: switch to Requiem unless Held.",
                   B + "rosalind_dirge_2": "When you cast a spell, deal 1 to all enemies (twice each round) and add 1 Harmony. Chord (a unit and a spell in one round): draw 1. Round End: switch to Crescendo unless Held."},
         l2_abilities_by={B + "rosalind_2": [ab("card_played", [counter("harmony")], [is_type("unit")])],
                          B + "rosalind_dirge_2": [ab("spell_cast", [counter("harmony")])]},
         text="Sings both parts and no longer switches. When you play a unit, grant it +1|+1. When you cast a spell, deal 1 to all enemies (twice each round). Chord (a unit and a spell in one round): Rally and draw 1.",
         abilities=[ab("card_played", [perm("event_unit", 1, 1)], [is_type("unit")]),
                    ab("spell_cast", [dmg("all_enemies", 1)], per_round=2)] + chord([{"op": "rally"}, draw(1)]),
         look="playing her lute at dawn between a wedding feast and a candlelit wake, one half of the scene golden and the other violet, notes of both colours swirling together"),
    dict(frm=[B + "hesper_2"], id=B + "hesper_3", name="Hesper, Stormcrown", power=7, health=9, keywords=[],
         level=("releases", 1, "release the Lamp once"),
         l2_text="Round Start: Add 2 Charge. When you cast a spell, add 1 Charge. Round End: With 10 or more Charge, spend it all (a release): deal that much to the strongest enemy and half (up to 5) to the enemy Nexus. With 15 or more, hit all enemies instead.",
         l2_counter_on_release=True,
         text="Round Start: Add 3 Charge. When you cast a spell, add 1 Charge; twice each round, also deal 1 to the strongest enemy. Round End: With 8 or more Charge, spend it all: deal that much to all enemies and half (up to 6) to the enemy Nexus.",
         abilities=[ab("round_start", [counter("charge", 3)]), ab("spell_cast", [counter("charge")]),
                    ab("spell_cast", [dmg("strongest_enemy", 1)], per_round=2), hesper_release(8, 6)],
         look="standing on top of the lighthouse with a crown of lightning, the great lamp blazing white and bolts arcing from her copper rod across the sea"),
    dict(frm=[B + "garrow_2"], id=B + "garrow_3", name="Garrow, the Last Watch", power=9, health=10, keywords=["tough", "overwhelm"],
         level=("vigil", 6, "6 Vigil"),
         l2_text="Round Start: If I'm your only ally, grant me +2|+0 and Barrier this round and add 1 Vigil. When I attack while I'm your only ally, draw 1. When I block while I'm your only ally, grant me +2|+0 this round and add 1 Vigil.",
         l2_abilities=[ab("round_start", [counter("vigil")], ALONE), ab("on_block", [counter("vigil")], ALONE)],
         text="Round Start: If I'm your only ally, grant me +2|+2 and Barrier this round. When I attack while I'm your only ally, draw 1 and deal 2 to the enemy Nexus. When I block while I'm your only ally, grant me +3|+0 this round.",
         abilities=[ab("round_start", [temp("self", 2, 2), grant("self", "barrier", "round"), counter("vigil")], ALONE),
                    ab("on_attack", [draw(1), dmg("enemy_nexus", 2)], ALONE),
                    ab("on_block", [temp("self", 3, 0), counter("vigil")], ALONE)],
         look="alone at the top of a snowbound mountain pass at night, three hundred stone cairns lit with watchfires behind him"),
    dict(frm=[B + "ilse_2"], id=B + "ilse_3", name="Ilse, Bell of the First Hour", power=6, health=7, keywords=[],
         level=("dawns", 8, "8 Dawns"),
         l2_text="When you play your first card each round, grant all allies +1|+0 this round, draw 1 and add 1 Dawn.",
         l2_abilities=[ab("card_played", [counter("dawns")], FIRST_CARD)],
         text="When you play your first card each round, grant all allies +1|+1 this round, draw 1 and reduce the cost of the costliest card in your hand by 1.",
         abilities=[ab("card_played", [temp("all_allies", 1, 1), draw(1), cheaper(1, "costliest_hand_card"), counter("dawns")], FIRST_CARD)],
         look="ringing a giant golden bell at sunrise from the top of the monastery, the first light of day pouring out of the bell itself"),
    dict(frm=[B + "kettu_2"], id=B + "kettu_3", name="Old Kettu, the Walking Country", power=10, health=10,
         keywords=["titanic", "overwhelm"], level=("quakes", 1, "play a unit that costs 6 or more"),
         l2_text="Round Start: Reduce the cost of the costliest card in your hand by 1.",
         l2_abilities=[ab("card_played", [counter("quakes")], QUAKE)],
         text="Round Start: Reduce the cost of the units in your hand by 1. When you play a unit that costs 6 or more, grant it +2|+2 and Overwhelm.",
         abilities=[ab("round_start", [cheaper(1, "hand_units")]),
                    ab("card_played", [perm("event_unit", 2, 2), grant("event_unit", "overwhelm"), counter("quakes")], QUAKE)],
         look="walking across the land with whole villages, forests and a waterfall on its shell, mountains shaking under each step"),
    dict(frm=[B + "aldous_2"], id=B + "aldous_3", name="Aldous, the Toll Collected", power=8, health=7, keywords=["gloom", "lifesteal"],
         level=("toll", 11, "you have paid 11 Toll"),
         text="Round Start: Grant your allies Gloom and +1|+0 this round. When an ally with Gloom strikes the enemy Nexus, drain 2 from it.",
         abilities=[ab("round_start", [grant("all_allies", "gloom"), temp("all_allies", 1, 0)]),
                    ab("ally_strikes_nexus", [drain("enemy_nexus", 2)], [{"type": "event_unit_has_keyword", "keyword": "gloom"}])],
         look="standing at the ferry landing of the ash river holding a ledger of years, ghostly travellers paying him back in drifting light"),
    dict(frm=[B + "mordaunt_2"], id=B + "mordaunt_3", name="Mordaunt, Shepherd of Nightmares", power=8, health=9, keywords=["fearsome"],
         level=("dread", 7, "7 Dread"),
         l2_text="When I attack: Stun the strongest enemy. When an ally with Fearsome strikes the enemy Nexus, deal 1 more to it and add 1 Dread.",
         l2_abilities=[ab("ally_strikes_nexus", [counter("dread")], [{"type": "event_unit_has_keyword", "keyword": "fearsome"}])],
         text="When I attack: Stun the strongest enemy and grant my other allies Fearsome this round. When an ally with Fearsome strikes the enemy Nexus, deal 1 more to it.",
         abilities=[ab("on_attack", [{"op": "stun", "target": "strongest_enemy"}, grant("other_allies", "fearsome", "round")]),
                    ab("ally_strikes_nexus", [dmg("enemy_nexus", 1), counter("dread")], [{"type": "event_unit_has_keyword", "keyword": "fearsome"}])],
         look="leading an enormous herd of shadowy nightmare beasts across the moonlit moor, his crook glowing with violet fog"),
    dict(frm=[B + "corra_2"], id=B + "corra_3", name="Corra, the Ledger Closed", power=7, health=9, keywords=[],
         level=("hoard", 8, "8 Hoard"),
         l2_text="Round Start: Grant me +1|+0 this round for each card in your hand (up to +6). When I strike the enemy Nexus, draw 1. Round End: If you have 5 or more cards in hand, add 1 Hoard; otherwise draw 1.",
         l2_abilities=CORRA_HOARD,
         text="Round Start: Grant me +1|+0 this round for each card in your hand (up to +8) and your other allies +1|+0 for every 3. When I strike the enemy Nexus, draw 1. Round End: If you have 5 or more cards in hand, add 1 Hoard; otherwise draw 1.",
         abilities=[ab("round_start", [temp("self", {"min": [count("hand"), 8]}, 0),
                                       temp("other_allies", {"div": [count("hand"), 3]}, 0)]),
                    ab("on_nexus_strike", [draw(1)])] + CORRA_HOARD,
         look="behind the counter of her pawnshop, every shelf to the ceiling glowing with keepsakes, a ledger closing in her hands with a golden snap"),
    dict(frm=[B + "liesl_2"], id=B + "liesl_3", name="Liesl, Loom of the World", power=6, health=8, keywords=["augment"],
         level=("cards_created", 16, "you have created 16 cards"),
         text="When you create a card, reduce its cost by 1 (three times each round). Round Start: Conjure a unit that costs 4 or less and create a Loose Thread in hand.",
         abilities=[ab("card_created", [cheaper(1)], per_round=3),
                    ab("round_start", [{"op": "conjure", "card_type": "unit", "max_cost": 4}, create(B + "loose_thread")])],
         look="at a loom as tall as a cathedral, the tapestry spilling off it into living people, animals and houses walking out into the street"),
    dict(frm=[B + "maren_2"], id=B + "maren_3", name="Maren, Wellspring Unbound", power=6, health=8, keywords=[],
         level=("mended", 15, "15 Mended"),
         l2_text="When you heal, deal 1 to the enemy Nexus (twice each round) and add 1 Mended. Round End: Heal all allies 2.",
         l2_abilities=[ab("you_heal", [counter("mended")])],
         text="When you heal, deal 1 to the enemy Nexus (three times each round). Round End: Heal all allies 3 and your Nexus 2.",
         abilities=[ab("you_heal", [dmg("enemy_nexus", 1)], per_round=3),
                    ab("round_end", [heal("all_allies", 3), heal("own_nexus", 2)])],
         look="rising out of a scalding hot spring, a column of steaming water spiralling around her like a dragon"),
    dict(frm=[B + "anselm_2"], id=B + "anselm_3", name="Anselm, Master of the Flood", power=6, health=7, keywords=[],
         level=("returns", 7, "7 Returns"),
         text="When you summon another ally, grant it +2|+1. Round End: Create a Turning Tide in hand; it costs 0.",
         abilities=[ab("ally_summoned", [perm("event_unit", 2, 1)], [{"type": "event_is_other"}]),
                    ab("round_end", [create(B + "turning_tide"), cheaper(1)])],
         look="on the harbour wall at full flood tide, a whole fleet sailing home past him under a golden sunset"),
    dict(frm=[B + "oswin_2"], id=B + "oswin_3", name="Oswin, the Abyss Bell", power=7, health=7, keywords=["deep"],
         level=("cards_tossed", 18, "you have Tossed 18 cards"),
         text="Round Start: Toss 2 (not below 8 cards in your deck), then if your deck has 15 or fewer cards, draw 1. When I attack: Grant your other allies +2|+1 this round.",
         abilities=[ab("round_start", [{"op": "toss", "amount": 2, "conditions": [cmp(count("deck"), ">", 8)]},
                                       dict(draw(1), conditions=[cmp(count("deck"), "<=", 15)])]),
                    ab("on_attack", [temp("other_allies", 2, 1)])],
         look="ringing a colossal bronze bell at the bottom of the sea, the sound rippling out as glowing rings through the dark water"),
    dict(frm=[E + "elight_aurelian_l2"], id=E + "elight_aurelian_l3", name="Aurelian – Eternal Verdict", power=6, health=8,
         keywords=["tough", "lifesteal", E + "judgement_keyword"], level=("cards_drawn", 17, "You've drawn 17+ cards"),
         text="Round Start: Heal all allies and your Nexus 2 and create a Divine Blessing in hand. Attack: Deal 2 to all enemy units.",
         abilities=[ab("round_start", [heal("all_allies", 2), heal("own_nexus", 2), create(E + "elight_divine_blessing")]),
                    ab("on_attack", [dmg("all_enemies", 2)])],
         form_look="a bearded king-judge with a golden crown and a blazing halo, in ornate white-and-gold plate armour with vast wings of golden light, "
                   "a radiant scale in one hand and a greatsword of light in the other, standing above a cathedral of light, rays of judgement falling on a battlefield"),
    dict(frm=[T + "torment_king_l2"], id=T + "torment_king_l3", name="Malachar – Sovereign of Agony", power=7, health=8,
         keywords=["tough", "fearsome", T + "torment_keyword"], level=("enemy_cards_played", 15, "Your opponent has played 15+ cards"),
         text="Torment. Whenever your opponent plays a card, deal 1 to their Nexus. On their second and third card each round, drain 2 and grant me +1|+1.",
         abilities=[ab("enemy_plays", [dmg("enemy_nexus", 1)]),
                    ab("enemy_plays", [drain("enemy_nexus", 2), perm("self", 1, 1)],
                       [{"type": "any", "conditions": [cmp(ctr("enemy_cards_played_round"), "==", 2), cmp(ctr("enemy_cards_played_round"), "==", 3)]}])],
         form_look="a pale king with long silver-white hair, glowing red eyes and a tall spiked crimson crown, in black and crimson spiked armour, "
                   "seated on a towering throne of chains, crimson lightning crackling around him, chained shadows writhing below, a sky of red smoke"),
    dict(frm=[X + "wynn_2"], id=X + "wynn_3", name="Wynn, the Loaded Hand", power=7, health=7, keywords=[],
         level=("jackpots", 2, "2 Jackpots"),
         text="When you play a card, add 1 to 3 Fortune at random. Round End: at 15 to 20 Fortune, it becomes 21. Jackpots grant your allies +3|+3. With 4 Jackpots, you win at Round End.",
         abilities=[ab("card_played", [counter("fortune", {"random": [1, 3]})]),
                    ab("round_end", [counter("fortune", {"sub": [21, ctr("fortune")]})],
                       [cmp(ctr("fortune"), ">=", 15), cmp(ctr("fortune"), "<=", 20)])],
         look="at a gambling table in a smoky tavern, every knucklebone in the air landing on its winning face, a pile of gold before her"),
    dict(frm=[X + "corwen_2"], id=X + "corwen_3", name="Corwen, the Gate Eternal", power=6, health=10, keywords=["tough"],
         level=("hunt", 9, "9 Hunt"),
         text="When an ally blocks, grant it +2|+2 this round and add 1 Guard. Round Start: Grant your other allies +0|+1. If both twins are levelled, they get +2|+2 this round.",
         abilities=[ab("ally_blocks", [temp("event_unit", 2, 2), counter("guard")]),
                    ab("round_start", [perm("other_allies", 0, 1)]),
                    ab("round_start", [temp("ally_champions", 2, 2)], TWINS_LEVELLED)],
         look="holding the gate of a white castle alone with a tower shield, the half crown now whole and glowing on his brow"),
    dict(frm=[X + "ilka_2"], id=X + "ilka_3", name="Ilka, the Hunt Unending", power=6, health=4, keywords=["quick_attack", "elusive"],
         level=("guard", 9, "9 Guard"),
         text="When an ally strikes the enemy Nexus, add 1 Hunt and deal 1 more to it. When I strike the enemy Nexus, grant your champions +2|+2. Round Start: If both twins are levelled, they get +2|+2 this round.",
         abilities=[ab("ally_strikes_nexus", [counter("hunt"), dmg("enemy_nexus", 1)]),
                    ab("on_nexus_strike", [perm("ally_champions", 2, 2)]),
                    ab("round_start", [temp("ally_champions", 2, 2)], TWINS_LEVELLED)],
         form_look="a young woman archer on a rearing white horse, wearing the whole glowing crown of Twinholt, loosing a volley of silver arrows "
                   "that become a flock of light over an open plain"),
    dict(frm=[X + "orrin_2"], id=X + "orrin_3", name="Orrin, the Door Opening", power=8, health=10, keywords=[],
         level=("marks", 12, "12 marks"),
         text="Round Start: Create a Wet Ink in hand and grant me Barrier this round. Round End: If all 14 marks are set, you win.",
         abilities=[ab("round_start", [create(X + "wet_ink"), grant("self", "barrier", "round")]),
                    ab("round_end", [{"op": "win_game", "reason": "the door opens"}], [cmp(ctr("marks"), ">=", 14)])],
         look="before a vast door of fourteen glowing sigils standing half open, pure white light pouring through the gap onto him"),
    dict(frm=[X + "severine_2"], id=X + "severine_3", name="Severine, Every Debt Called", power=7, health=9, keywords=[],
         level=("oaths_kept", 5, "keep 5 Oaths"),
         text="Round Start: Grant me +3|+1 this round for each Debt you owe. If you owe none, draw 1 and create a random Pact in hand; it costs 3 less. When you repay a Debt, heal your Nexus 3.",
         abilities=[ab("round_start", [temp("self", {"mul": [3, DEBTS]}, DEBTS)], [cmp(DEBTS, ">=", 1)]),
                    ab("round_start", [draw(1), {"op": "choose_random", "options": [
                        [create(X + "pact_of_blades"), cheaper(3)], [create(X + "pact_of_plenty"), cheaper(3)],
                        [create(X + "pact_of_stone"), cheaper(3)]]}], [cmp(DEBTS, "<=", 0)])],
         look="tearing up a long contract while its glowing clauses unravel into ribbons of light that bind the shadowy creditors around her"),
    dict(frm=[X + "sola_2"], id=X + "sola_3", name="Sola, the Six-Fruit Tree", power=6, health=8, keywords=[],
         level=("grafts", 7, "7 Grafts"),
         text="Round Start: Graft your weakest other ally into your strongest other ally. When you Graft, grant the receiver +2|+2 and Regeneration; once a round, also draw 1.",
         abilities=[ab("round_start", [{"op": "graft", "target": "weakest_other_ally", "into": "strongest_other_ally"}]),
                    ab("ally_grafted", [perm("event_unit", 2, 2), grant("event_unit", "regeneration")]),
                    ab("ally_grafted", [draw(1)], per_round=1)],
         look="standing beneath a giant orchard tree that bears six different glowing fruits, its branches woven into the armour of her knights"),
    dict(frm=[X + "dagny_2"], id=X + "dagny_3", name="Dagny, the Unending Charge", power=7, health=7, keywords=[],
         level=("gallops", 4, "4 Gallops"),
         l2_text="When I attack, grant your allies +1|+0 this round and add 1 Gallop. The first time I attack each round, Rally.",
         l2_abilities=[ab("on_attack", [counter("gallops")])],
         text="When I attack, grant your allies +1|+1 this round. The first time I attack each round, Rally and draw 1.",
         abilities=[ab("on_attack", [temp("all_allies", 1, 1)]), ab("on_attack", [{"op": "rally"}, draw(1)], per_round=1)],
         look="charging at the head of an endless horde of riders across the steppe, her war horn raised, thunderclouds racing with them"),
    dict(frm=[X + "quenna_2"], id=X + "quenna_3", name="Quenna, the Last Warrant", power=8, health=8, keywords=["challenger", "tough"],
         level=("bounties", 6, "6 Bounties"),
         text="Challenger, Tough. Round Start: Mark the strongest enemy, then deal 3 to each marked enemy. When a marked enemy dies, collect a Bounty (2 adventure gold), draw 1 and grant your champions +1|+1.",
         abilities=[ab("round_start", [grant("strongest_enemy", "vulnerable"),
                                       {"op": "damage", "target": "all_enemies", "amount": 3, "with_keyword": "vulnerable"}]),
                    ab("enemy_dies", [{"op": "gain_gold", "amount": 2}, counter("bounties"), draw(1), perm("ally_champions", 1, 1)],
                       [{"type": "event_unit_has_keyword", "keyword": "vulnerable"}])],
         look="nailing the last wanted poster to a harbour board covered in crossed-out faces, a heavy crossbow on her shoulder at dusk"),
    dict(frm=[X + "juniper_2"], id=X + "juniper_3", name="Juniper, the Mainspring Unwound", power=7, health=6, keywords=[],
         level=("flurries", 6, "6 Flurries"),
         l2_text="When you play your 3rd card in a round: draw 1, deal 2 to the enemy Nexus and add 1 Flurry (once a round). Each card you play after that this round deals 1 to a random enemy.",
         l2_add_counter_to_first=("flurries", 1),
         text="When you play your 3rd card in a round: draw 1, refill 1 mana and deal 2 to the enemy Nexus (once a round). Each card you play after that this round deals 1 to a random enemy and 1 to the enemy Nexus.",
         abilities=[ab("card_played", [draw(1), {"op": "refill_mana", "amount": 1}, dmg("enemy_nexus", 2), counter("flurries")],
                       [cmp(ctr("cards_played_round"), ">=", 3)], per_round=1),
                    ab("card_played", [dmg("random_enemy", 1), dmg("enemy_nexus", 1)], [cmp(ctr("cards_played_round"), ">=", 4)])],
         look="in a workshop exploding with clockwork birds and spinning gears, all her machines working at once around her"),
    dict(frm=[X + "tansy_2"], id=X + "tansy_3", name="Tansy, Queen of Every Lock", power=5, health=5, keywords=["elusive", "pickpocket"],
         level=("cards_stolen", 9, "you've stolen 9 cards"),
         text="Elusive. Pickpocket. When you steal a card, reduce its cost by 2 and grant me +1|+1. Round Start: Filch 1 from the enemy hand and 1 from the top of their deck.",
         abilities=[ab("you_steal", [cheaper(2), perm("self", 1, 1)], [{"type": "not", "condition": {"type": "event_unit_is_ally"}}]),
                    ab("round_start", [{"op": "steal_card", "from": "hand", "amount": 1}, {"op": "steal_card", "from": "deck", "amount": 1}])],
         look="sitting on a crescent moon above the canal city with a ring of a hundred keys, stolen crowns and jewels floating around her"),
    dict(frm=[X + "seren_2"], id=X + "seren_3", name="Seren, the Thousand Edges", power=7, health=7, keywords=["quick_attack"],
         level=("volley_units", 12, "12 Spectral Blades have been called"),
         text="Quick Attack. When I attack, Volley 4. The blades have +2|+0.",
         abilities=[ab("on_attack", [{"op": "volley", "count": 4, "power": 2}])],
         look="mid-leap above the frozen lake, a storm of a thousand spectral blue swords falling like rain around her"),
    dict(frm=[X + "brannoc_2"], id=X + "brannoc_3", name="Brannoc, the Forge Unbound", power=8, health=8, keywords=["overwhelm", "sunder"],
         stacks={"sunder": 3}, level=("stacks_added", 20, "your allies have gained 20 stacks of keywords"),
         text="Overwhelm. Sunder 3. Round Start: Grant me 3 Ember and your other allies 2 Ember.",
         abilities=[ab("round_start", [stacks("self", "ember", 3), stacks("other_allies", "ember", 2)])],
         look="his whole body glowing like molten iron, smashing a hammer into the ground and splitting it with rivers of fire"),
    dict(frm=[X + "oriel_2"], id=X + "oriel_3", name="Oriel, Season Without End", power=5, health=8, keywords=["regeneration"],
         level=("stacks_added", 20, "your allies have gained 20 stacks of keywords"),
         text="Regeneration. Round Start: Grant your allies 1 Bloom and your weakest ally 1 more, and give all enemies 1 Wither.",
         abilities=[ab("round_start", [stacks("all_allies", "bloom", 1), stacks("weakest_ally", "bloom", 1),
                                       stacks("all_enemies", "wither", 1)])],
         look="standing where her garden splits in two, one half in full spring bloom and the other withering into autumn ash"),
    dict(frm=[X + "dain_2"], id=X + "dain_3", name="Dain, the Last Corrowmark", power=6, health=6,
         keywords=["challenger", "quick_attack", "rivalry"], level=("rivals_defeated", 8, "8 Rivals have been defeated"),
         text="Challenger. Quick Attack. Rivalry. When my Rival dies, draw 1 and grant your other allies +1|+1.",
         abilities=[ab("on_rival_defeated", [draw(1), perm("other_allies", 1, 1)])],
         look="alone on a hill of broken rival banners at sunset, his red sash streaming, sabre planted in the ground"),
    dict(frm=[X + "vessa_2"], id=X + "vessa_3", name="Vessa, the Hive Eternal", power=5, health=6, keywords=["brood"], stacks={"brood": 4},
         level=("broodlings", 10, "10 Broodlings have hatched"),
         text="Brood 4. Round Start: Grant your allies Brood 1. When a Broodling dies, deal 1 to the enemy Nexus and grant your champions +1|+0.",
         abilities=[ab("round_start", [stacks("all_allies", "brood", 1)]),
                    ab("ally_dies", [dmg("enemy_nexus", 1), perm("ally_champions", 1, 0)],
                       [{"type": "event_card_is", "card": B + "broodling"}])],
         look="inside a cathedral-sized hive of amber wax, a living storm of insects forming the shape of wings behind her"),
    dict(frm=[X + "hallam_2"], id=X + "hallam_3", name="Hallam, the Order Reborn", power=6, health=7, keywords=["tough", "legacy"],
         level=("oaths", 4, "I've attacked 4 times"),
         l2_text="Tough. Legacy. When I attack, grant your allies with Oathbound +2|+1 and your allies with Legacy +0|+1.",
         l2_abilities=[ab("on_attack", [counter("oaths")])],
         text="Tough. Legacy. Round Start: Grant your other allies Oathbound. When I attack, grant your allies with Oathbound +2|+1 and your allies with Legacy +1|+1.",
         abilities=[ab("round_start", [grant("other_allies", "oathbound")]),
                    ab("on_attack", [perm("other_allies", 2, 1, with_keyword="oathbound"),
                                     perm("other_allies", 1, 1, with_keyword="legacy"), counter("oaths")])],
         look="knighting a long line of young squires beneath the great oak, a new banner of his reborn order unfurling above them"),
    dict(frm=[X + "ebba_2"], id=X + "ebba_3", name="Ebba, Marshal of Greywall", power=6, health=7, keywords=[],
         level=("recruited", 9, "you've recruited 9 units"),
         text="Round Start: Recruit 2 units that cost 2 or less. When I attack, grant your other allies +1|+1 this round.",
         abilities=[ab("round_start", [{"op": "recruit", "count": 2, "max_cost": 2}]), ab("on_attack", [temp("other_allies", 1, 1)])],
         look="on the walls of Greywall as a whole city's worth of townsfolk pours out of the gate in arms, banners and horns everywhere"),
]


# ---------- applying ----------
def pack_of(card_id):
    return card_id.split(":")[0]

def card_files():
    files = [os.path.join(ROOT, "content", "base", "cards.json")] + sorted(glob.glob(os.path.join(ROOT, "content", "base", "cards", "*.json")))
    for p in sorted(glob.glob(os.path.join(ROOT, "content", "packs", "*"))):
        main = os.path.join(p, "cards.json")
        files += ([main] if os.path.exists(main) else []) + sorted(glob.glob(os.path.join(p, "cards", "*.json")))
    return [f for f in files if os.path.basename(f) != FRAGMENT]

def read(path):
    with open(path, encoding="utf-8") as f:
        text = f.read()
    return json.loads(text), text

def write(path, data, like_text=None, sort_keys=False):
    out = json.dumps(data, indent=2, ensure_ascii=False, sort_keys=sort_keys)
    if like_text is None or like_text.endswith("\n"):
        out += "\n"
    with open(path, "w", encoding="utf-8") as f:
        f.write(out)

def strip_level(text):
    text = text.strip()
    return text[:text.index("Level up:")].strip() if "Level up:" in text else text

def level_text(base_text, level):
    base_text = strip_level(base_text)
    return (base_text + " " if base_text else "") + "Level up: %s." % level

def new_card(d, l2):
    c = {"id": d["id"], "name": d["name"], "type": "unit", "cost": l2["cost"], "power": d["power"], "health": d["health"],
         "keywords": list(d["keywords"]), "abilities": copy.deepcopy(d["abilities"]), "text": d["text"],
         "champion": True, "token": True}
    if d.get("stacks"):
        c["stacks"] = dict(d["stacks"])
    if isinstance(l2.get("art"), dict) and not l2["art"].get("image"):
        c["art"] = dict(l2["art"])
    return c

def l2_patch(d, form_id, l2):
    """The fields the levelled form gets: level_up, text and any counter abilities (applied to a copy of l2)."""
    counter_name, at_least, words = d["level"]
    out = {"level_up": {"counter": counter_name, "at_least": at_least, "into": d["id"]}}
    abilities = copy.deepcopy(l2.get("abilities", []))
    extra = d.get("l2_abilities_by", {}).get(form_id, d.get("l2_abilities", []))
    for a in extra:
        if a not in abilities:
            abilities.append(copy.deepcopy(a))
    if d.get("l2_counter_on_release"):
        for a in abilities:
            if a["trigger"] == "round_end" and any(e.get("counter") == "charge" and isinstance(e.get("amount"), dict) for e in a["effects"]):
                if not any(e.get("counter") == "releases" for e in a["effects"]):
                    a["effects"].append(counter("releases"))
    if d.get("l2_add_counter_to_first"):
        name, n = d["l2_add_counter_to_first"]
        first = abilities[0]
        if not any(e.get("counter") == name for e in first["effects"]):
            first["effects"].append(counter(name, n))
    out["abilities"] = abilities
    base = d.get("l2_texts", {}).get(form_id, d.get("l2_text", strip_level(l2.get("text", ""))))
    out["text"] = level_text(base, words)
    return out

def widen(node, alias):
    """champion_on_board / event_card_is naming a levelled form also accepts its final form."""
    if isinstance(node, list):
        return [widen(x, alias) for x in node]
    if not isinstance(node, dict):
        return node
    if node.get("type") in ("champion_on_board", "event_card_is") and node.get("card") in alias:
        return {"type": "any", "conditions": [node, dict(node, card=alias[node["card"]])]}
    if node.get("type") == "any":
        conds = node.get("conditions", [])
        named = {c.get("card") for c in conds if isinstance(c, dict)}
        out = []
        for c in conds:
            out.append(c)
            if isinstance(c, dict) and c.get("type") in ("champion_on_board", "event_card_is") and c.get("card") in alias \
                    and alias[c["card"]] not in named:
                out.append(dict(c, card=alias[c["card"]]))
                named.add(alias[c["card"]])
        return dict(node, conditions=[widen(c, alias) if c.get("type") == "any" else c for c in out])
    return {k: widen(v, alias) for k, v in node.items()}

def designs_by_l2():
    return {f: d for d in DESIGNS for f in d["frm"]}

def apply():
    by_l2 = designs_by_l2()
    alias = {f: d["id"] for d in DESIGNS for f in d["frm"]}
    new_ids = {d["id"] for d in DESIGNS}
    l2_cards = {}
    # 1. levelled forms (in whichever file holds them) and condition widening in cards
    for path in card_files():
        data, text = read(path)
        changed = False
        astra = "/astra_" in path.replace("\\", "/")
        entries = [e for e in data["cards"] if e["id"] not in new_ids]
        if len(entries) != len(data["cards"]):
            changed = True
        for e in entries:
            if e["id"] in by_l2:
                l2_cards[e["id"]] = copy.deepcopy(e)
                patch = l2_patch(by_l2[e["id"]], e["id"], e)
                for k, v in patch.items():
                    if e.get(k) != v:
                        e[k] = v
                        changed = True
            if e["id"] not in new_ids:
                w = widen(e, alias)
                if w != e:
                    e.clear()
                    e.update(w)
                    changed = True
        if astra:
            for d in DESIGNS:
                if pack_of(d["id"]) == os.path.basename(os.path.dirname(path)):
                    entries.append(new_card(d, l2_cards[d["frm"][0]]))
                    changed = True
        data["cards"] = entries
        if changed:
            write(path, data, text, sort_keys=astra)
    # 2. new forms, one fragment per pack (Astralab ones went into their cards.json above)
    for pack, folder in (("base", os.path.join(ROOT, "content", "base", "cards")),
                         ("expansion1", os.path.join(ROOT, "content", "packs", "expansion1", "cards"))):
        out = [new_card(d, l2_cards[d["frm"][0]]) for d in DESIGNS if pack_of(d["id"]) == pack]
        write(os.path.join(folder, FRAGMENT), {"schema_version": 1, "cards": out})
    # 3. star powers, relics and other powers that check a levelled form
    for kind in ("powers", "relics"):
        paths = [os.path.join(ROOT, "content", "base", kind + ".json")] + sorted(glob.glob(os.path.join(ROOT, "content", "base", kind, "*.json")))
        for p in sorted(glob.glob(os.path.join(ROOT, "content", "packs", "*"))):
            main = os.path.join(p, kind + ".json")
            paths += ([main] if os.path.exists(main) else []) + sorted(glob.glob(os.path.join(p, kind, "*.json")))
        for path in paths:
            data, text = read(path)
            w = widen(data, alias)
            if w != data:
                write(path, w, text, sort_keys="/astra_" in path.replace("\\", "/"))
    # 4. the final forms already have the power pass's +1|+1 in their numbers (tools/power_level_pass.py skips them)
    done_path = os.path.join(ROOT, "tools", "power_level_pass_done.json")
    if os.path.exists(done_path):
        done, text = read(done_path)
        add = ["cards|" + d["id"] for d in DESIGNS if "cards|" + d["id"] not in done]
        if add:
            with open(done_path, "w", encoding="utf-8") as f:
                f.write("[\n" + ",\n".join(json.dumps(x) for x in sorted(done + add)) + "\n]\n")
    print("%d final forms written" % len(DESIGNS))


def astra_patch(patches):
    """For tools/balance_astralab.py: the same level_up/text on the Astralab levelled forms and the new forms."""
    for d in DESIGNS:
        pack = pack_of(d["id"])
        if pack not in patches:
            continue
        sets = patches[pack]["set"].setdefault("cards", {})
        for f in d["frm"]:
            fields = sets.setdefault(f, {})
            counter_name, at_least, words = d["level"]
            fields["level_up"] = {"counter": counter_name, "at_least": at_least, "into": d["id"]}
            fields["text"] = level_text(strip_level(fields.get("text", "")), words)
        base = sets.get(d["frm"][0], {})
        l2 = {"cost": base.get("cost", 4)}
        card = new_card(d, l2)
        adds = patches[pack]["add"].setdefault("cards", [])
        adds[:] = [a for a in adds if a["id"] != card["id"]] + [card]


if __name__ == "__main__":
    os.chdir(ROOT)
    apply()
