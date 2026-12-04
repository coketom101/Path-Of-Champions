"""Regional cards batch 1: general (non-champion) collectible cards for the nine base regions.

Every card is designed fresh for this game (original names, numbers, text and looks; no card is a port of any
existing game's card). Each region gets about 20 cards covering several playstyles, with a mana curve, a rarity
spread (mostly common, some rare, a few epic, one legendary) and broad keyword coverage.

    python tools/regional_cards_batch1.py

Writes content/base/cards/regional_<region>.json (one fragment file per region) and adds every card to every base
adventure's card pool. Kept as a reference; the JSON wins after tuning (delete the fragment files and re-run to
rebuild from scratch)."""
import json
import os

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
B = os.path.join(ROOT, "content", "base")

# The nine regions. Each groups the homelands of 3-5 base champions (see REGION_OF_CHAMPION in tools/regions.py).
REGIONS = {
    "crimson_reach": ("Crimson Reach", 355),
    "iron_dominion": ("Iron Dominion", 30),
    "frostmere": ("Frostmere", 200),
    "gearhaven": ("Gearhaven", 45),
    "cinderholt": ("Cinderholt", 18),
    "hollowfen": ("Hollowfen", 275),
    "saltspire": ("Saltspire", 190),
    "starweald": ("Starweald", 245),
    "thornwild": ("Thornwild", 105),
}

# Which region each champion's homeland belongs to. The champion's "region" becomes the region's name and the old
# value is kept as "homeland" (flavour). Card rewards in adventures favour the champion's region.
HOMELANDS = {
    "crimson_reach": ["Crimson Reach", "The Pits", "Shattered Steppe", "Duskmarrow"],
    "iron_dominion": ["Iron Dominion", "Ashfall Keep", "Harrowgate"],
    "frostmere": ["Frostmere", "Greyhollow", "Cairnreach", "Barrowback Steppe"],
    "gearhaven": ["Gearhaven", "Vatworks", "Scraphollow", "Loomhaven", "The Hushed Stacks"],
    "cinderholt": ["Cinderholt", "Anvil Hold", "Smoulderdeep", "Embervault"],
    "hollowfen": ["Hollowfen", "Mawfen", "The Rift", "Bleakfold", "Chorale Hollow"],
    "saltspire": ["Saltspire", "Brinechapel", "Ebbmarch", "Magpie Row", "Gale Point"],
    "starweald": ["Starweald", "Mirrorvale", "Prismhold", "Lark's Rest", "Skyreach"],
    "thornwild": ["Thornwild", "Hollowmere", "Cairnmoor", "Burrowmere", "Wellmoor"],
}

CARDS = {k: [] for k in REGIONS}
_region = None


def region(key):
    global _region
    _region = key


def _add(c, rarity, motif, hue=None):
    c["rarity"] = rarity
    c["region"] = REGIONS[_region][0]
    c["art"] = {"motif": motif, "hue": REGIONS[_region][1] if hue is None else hue}
    CARDS[_region].append(c)
    return c


def unit(id, name, cost, p, h, kw, text, abilities, rarity, motif, hue=None, stacks=None, subtypes=None):
    c = {"id": "base:" + id, "name": name, "type": "unit", "cost": cost, "power": p, "health": h,
         "keywords": list(kw), "abilities": list(abilities)}
    if text:
        c["text"] = text
    if stacks:
        c["stacks"] = stacks
    if subtypes:
        c["subtypes"] = subtypes
    return _add(c, rarity, motif, hue)


def spell(id, name, cost, speed, text, effects, rarity, motif, target=None, hue=None):
    c = {"id": "base:" + id, "name": name, "type": "spell", "cost": cost, "speed": speed, "text": text, "effects": effects}
    if target:
        c["target"] = target
    return _add(c, rarity, motif, hue)


def landmark(id, name, cost, text, abilities, rarity, motif, countdown=None, hue=None):
    c = {"id": "base:" + id, "name": name, "type": "landmark", "cost": cost, "text": text, "abilities": abilities}
    if countdown:
        c["countdown"] = countdown
    return _add(c, rarity, motif, hue)


def equipment(id, name, cost, p, h, kw, text, abilities, rarity, motif, hue=None, stacks=None):
    c = {"id": "base:" + id, "name": name, "type": "equipment", "cost": cost, "power": p, "health": h,
         "keywords": list(kw), "abilities": list(abilities), "text": text}
    if stacks:
        c["stacks"] = stacks
    return _add(c, rarity, motif, hue)


def ab(trigger, effects, conditions=None, per_round=None, per_game=None):
    a = {"trigger": trigger, "effects": effects}
    if conditions:
        a["conditions"] = conditions
    if per_round:
        a["restriction"] = {"per_round": per_round}
    elif per_game:
        a["restriction"] = {"per_game": per_game}
    return a


def when(effect, *conditions):
    e = dict(effect)
    e["conditions"] = list(conditions)
    return e


def cmp(left, op, right):
    return {"type": "compare", "left": left, "op": op, "right": right}


def perm(t, p, h):
    return {"op": "buff", "target": t, "power": p, "health": h, "duration": "permanent"}


def temp(t, p, h):
    return {"op": "buff", "target": t, "power": p, "health": h, "duration": "round"}


def grant(t, kw, duration="permanent"):
    return {"op": "grant_keyword", "target": t, "keyword": kw, "duration": duration}


def stacks(t, kw, n):
    return {"op": "add_stacks", "target": t, "keyword": kw, "amount": n}


def dmg(t, n):
    return {"op": "damage", "target": t, "amount": n}


def heal(t, n):
    return {"op": "heal", "target": t, "amount": n}


def drain(t, n):
    return {"op": "drain", "target": t, "amount": n}


def draw(n=1):
    return {"op": "draw", "amount": n}


def summon(card, n=1):
    e = {"op": "summon", "card": "base:" + card}
    if n != 1:
        e["count"] = n
    return e


def create(card, n=1):
    e = {"op": "create", "card": "base:" + card}
    if n != 1:
        e["count"] = n
    return e


def op(name, **kw):
    e = {"op": name}
    e.update(kw)
    return e


def pay(n):
    """Pay N from your own Nexus, never below 1; counts as Toll (Aldous Graymourn)."""
    amount = {"min": [n, {"sub": [{"nexus": "own"}, 1]}]}
    return [op("add_counter", counter="toll", amount=amount), dmg("own_nexus", amount)]


def toss_safe(n):
    return when(op("toss", amount=n), cmp({"count": "deck"}, ">", 8))


ALLIES = {"count": "allies"}
DEEP = cmp({"count": "deck"}, "<=", 15)
LOW_NEXUS = cmp({"nexus": "own"}, "<=", 10)
RANDOM_KW = ["elusive", "quick_attack", "overwhelm", "lifesteal", "tough", "regeneration"]


def random_keyword(t):
    return op("choose_random", options=[[grant(t, k)] for k in RANDOM_KW])


# ======================================================================================================
# Crimson Reach: blood pays for power. Self-wounding allies that grow when they survive, duelists that feed on
# kills, and berserkers who fight hardest with their Nexus low.
# ======================================================================================================
region("crimson_reach")
unit("veincut_initiate", "Vein-Cut Initiate", 1, 1, 3, ["brash"],
     "When summoned: Deal 1 to me. When I survive damage, grant me +1|+0.",
     [ab("on_summon", [dmg("self", 1)]), ab("on_survive_damage", [perm("self", 1, 0)])], "common", "blade")
unit("pit_cur", "Pit Cur", 1, 1, 1, ["fury", "quick_attack"],
     "When I kill a unit, heal your Nexus 1.", [ab("on_kill", [heal("own_nexus", 1)])], "common", "claw")
unit("scabmail_knight", "Scabmail Knight", 2, 1, 4, ["regeneration"],
     "When I survive damage, grant me +1|+0.", [ab("on_survive_damage", [perm("self", 1, 0)])], "common", "blade")
unit("bloodsworn_duelist", "Bloodsworn Duelist", 2, 2, 2, ["challenger", "fury"],
     "When summoned: Deal 1 to me.", [ab("on_summon", [dmg("self", 1)])], "common", "blade")
unit("blood_pledge_squire", "Blood-Pledge Squire", 2, 2, 1, ["deathless"],
     "When I survive damage, draw 1. Once each round.", [ab("on_survive_damage", [draw()], per_round=1)], "common", "banner")
unit("gloomsworn_reaver", "Gloomsworn Reaver", 3, 3, 3, ["gloom", "lurk"],
     "When summoned: Pay 2 from your Nexus.", [ab("on_summon", pay(2))], "common", "skull")
unit("lash_matron", "Lash Matron", 3, 3, 3, ["brash"],
     "When summoned: Deal 1 to my other allies, then grant them +1|+0.",
     [ab("on_summon", [dmg("other_allies", 1), perm("other_allies", 1, 0)])], "rare", "claw")
unit("marrow_drinker", "Marrow-Drinker", 3, 2, 4, ["lifesteal"],
     "When an ally survives damage, grant me +1|+0. Twice each round.",
     [ab("ally_survives_damage", [perm("self", 1, 0)], per_round=2)], "rare", "maw")
unit("sandpit_veteran", "Sandpit Veteran", 4, 3, 4, ["fury", "rivalry"],
     "When I kill a unit, heal me fully.", [ab("on_kill", [heal("self", 20)])], "rare", "blade")
unit("crimson_hemomancer", "Crimson Hemomancer", 4, 3, 5, ["lifesteal"],
     "Round Start: Deal 1 to my other allies, then grant them +1|+1.",
     [ab("round_start", [dmg("other_allies", 1), perm("other_allies", 1, 1)])], "epic", "spiral")
unit("last_stand_berserker", "Last-Stand Berserker", 5, 5, 4, ["deathless", "gloom", "brash"],
     "When I survive damage, grant me +1|+1.", [ab("on_survive_damage", [perm("self", 1, 1)])], "rare", "horns")
unit("red_tide_warlord", "Red-Tide Warlord", 6, 6, 5, ["overwhelm", "lifesteal"],
     "When summoned: Deal 1 to all other units, then grant my other allies +1|+1.",
     [ab("on_summon", [dmg("all_enemies", 1), dmg("other_allies", 1), perm("other_allies", 1, 1)])], "epic", "crown")
unit("scarlet_paragon", "The Scarlet Paragon", 7, 6, 6, ["double_attack", "lifesteal"],
     "When an ally survives damage, grant me +1|+1.", [ab("ally_survives_damage", [perm("self", 1, 1)])], "legendary", "crown")
spell("open_vein", "Open Vein", 1, "burst", "Deal 1 to an ally, then grant it +1|+0 and Quick Attack this round.",
      [dmg("chosen", 1), temp("chosen", 1, 0), grant("chosen", "quick_attack", "round")], "common", "blade", "ally_unit")
spell("red_oath", "Red Oath", 2, "burst", "Grant an ally +1|+0 and Fury. If your Nexus has 10 or less, also grant it Double Attack this round.",
      [perm("chosen", 1, 0), grant("chosen", "fury"), when(grant("chosen", "double_attack", "round"), LOW_NEXUS)], "common", "banner", "ally_unit")
spell("bleed_them_dry", "Bleed Them Dry", 3, "fast",
      "Drain 2 from an enemy. If your Nexus has 10 or less, drain 4 instead.",
      [when(drain("chosen", 2), cmp({"nexus": "own"}, ">", 10)), when(drain("chosen", 4), LOW_NEXUS)], "rare", "maw", "enemy_unit")
spell("blood_price", "Blood Price", 3, "burst", "Pay 3 from your Nexus. Grant an ally +2|+2.",
      pay(3) + [perm("chosen", 2, 2)], "rare", "spiral", "ally_unit")
spell("crimson_frenzy", "Crimson Frenzy", 4, "slow", "Deal 1 to all your allies, then grant them +2|+0 and Lifesteal this round.",
      [dmg("all_allies", 1), temp("all_allies", 2, 0), grant("all_allies", "lifesteal", "round")], "rare", "flame")
landmark("bleeding_ring", "The Bleeding Ring", 3, "Round Start: Grant your strongest ally +1|+2, then deal 1 to it.",
         [ab("round_start", [perm("strongest_ally", 1, 2), dmg("strongest_ally", 1)])], "epic", "spiral")
equipment("thorned_gauntlet", "Thorned Gauntlet", 2, 2, 0, ["fury"], "When equipped: Deal 1 to the wearer.",
          [ab("on_equip", [dmg("self", 1)])], "common", "claw")

# ======================================================================================================
# Iron Dominion: ranks, banners and duels. Soldiers that go wide, Support formations, Challenger duelists who
# expose the enemy, and guards sworn to the champion.
# ======================================================================================================
region("iron_dominion")
unit("sworn_second", "Sworn Second", 1, 1, 1, ["oathbound", "last_breath"],
     "Last Breath: Grant your champions +1|+1.", [ab("on_death", [perm("ally_champions", 1, 1)])], "common", "banner")
unit("shieldwall_recruit", "Shieldwall Recruit", 1, 2, 2, ["tough"],
     "When summoned: If you have another ally, grant me +1|+0.",
     [ab("on_summon", [when(perm("self", 1, 0), cmp(ALLIES, ">=", 2))])], "common", "banner")
unit("dominion_drummer", "Dominion Drummer", 2, 2, 3, ["support"],
     "Support: Grant the supported ally Challenger this round.",
     [ab("on_support", [grant("event_unit", "challenger", "round")])], "common", "banner")
unit("pikeline_lancer", "Pikeline Lancer", 2, 3, 2, ["scout"], "When summoned: Grant the strongest enemy Vulnerable this round.",
     [ab("on_summon", [grant("strongest_enemy", "vulnerable", "round")])], "common", "blade")
unit("honor_guard", "Honor Guard", 2, 2, 3, ["oathbound"],
     "When I attack: Grant your champions +0|+2 this round.", [ab("on_attack", [temp("ally_champions", 0, 2)])], "common", "banner")
unit("duel_marshal", "Duel Marshal", 3, 3, 3, ["challenger"], "When I attack: Grant the strongest enemy Vulnerable this round. When I kill a unit while attacking, Rally (once each round).",
     [ab("on_attack", [grant("strongest_enemy", "vulnerable", "round")]),
      ab("on_kill", [op("rally")], [{"type": "source_is_attacking"}], per_round=1)], "rare", "crown")
unit("banner_captain", "Banner Captain", 3, 2, 4, ["support", "hallowed"],
     "Support: Grant the supported ally +2|+0 this round.", [ab("on_support", [temp("event_unit", 2, 0)])], "common", "banner")
unit("legion_quartermaster", "Legion Quartermaster", 3, 2, 3, ["support"],
     "Support: Summon a Legion Soldier.", [ab("on_support", [summon("legion_soldier")])], "rare", "anvil")
unit("twin_blade_adept", "Twin-Blade Adept", 4, 2, 3, ["double_attack", "challenger"],
     "When I kill a unit, grant me +1|+0.", [ab("on_kill", [perm("self", 1, 0)])], "rare", "blade")
unit("dominion_centurion", "Dominion Centurion", 4, 4, 4, ["muster"], "", [], "common", "crown")
unit("oathkeeper_knight", "Oathkeeper Knight", 5, 4, 5, ["oathbound", "tough"],
     "When summoned: Grant your champions +1|+1.", [ab("on_summon", [perm("ally_champions", 1, 1)])], "rare", "banner")
unit("legion_tribune", "Legion Tribune", 5, 3, 4, ["hallowed"],
     "When summoned: Summon 2 Legion Soldiers. Round End: Grant your other allies +1|+0.",
     [ab("on_summon", [summon("legion_soldier", 2)]), ab("round_end", [perm("other_allies", 1, 0)])], "epic", "crown")
unit("grand_marshal", "Grand Marshal of the Iron Road", 7, 6, 6, ["challenger"],
     "When summoned: Fill your board with Legion Soldiers. When I attack: Grant my other allies +1|+0 this round.",
     [ab("on_summon", [when(summon("legion_soldier", {"sub": [6, {"add": [ALLIES, {"count": "landmarks"}]}]}),
                            cmp({"add": [ALLIES, {"count": "landmarks"}]}, "<", 6))]),
      ab("on_attack", [temp("other_allies", 1, 0)])], "legendary", "crown")
spell("hold_the_line", "Hold the Line", 2, "fast", "Grant your allies +0|+2 this round. If you have 4 or more allies, also grant them Tough this round.",
      [temp("all_allies", 0, 2), when(grant("all_allies", "tough", "round"), cmp(ALLIES, ">=", 4))], "common", "banner")
spell("gauntlet_thrown", "Gauntlet Thrown", 2, "fast", "Grant an enemy Vulnerable this round. Grant your strongest ally +2|+0 this round.",
      [grant("chosen", "vulnerable", "round"), temp("strongest_ally", 2, 0)], "common", "blade", "enemy_unit")
spell("veterans_honor", "Veteran's Honor", 1, "burst", "Grant an ally +1|+1 and Legacy.",
      [perm("chosen", 1, 1), grant("chosen", "legacy")], "rare", "crown", "ally_unit")
spell("iron_discipline", "Iron Discipline", 4, "slow", "Grant your allies +1|+1.", [perm("all_allies", 1, 1)], "rare", "anvil")
spell("sound_the_charge", "Sound the Charge", 5, "slow", "Rally. Grant your allies +2|+0 this round.",
      [op("rally"), temp("all_allies", 2, 0)], "epic", "banner")
landmark("drill_yard", "Drill Yard", 2, "Round Start: If you have 2 or more allies, grant your weakest ally +1|+1.",
         [ab("round_start", [when(perm("weakest_ally", 1, 1), cmp(ALLIES, ">=", 2))])], "rare", "anvil")
equipment("legion_standard", "Legion Standard", 2, 0, 2, ["challenger"], "When equipped: Summon a Legion Soldier.",
          [ab("on_equip", [summon("legion_soldier")])], "common", "banner")

# ======================================================================================================
# Frostmere: endure the long winter. Frostbite control, walls that will not fall, ramp into Titanic giants, and
# the lone warden of the pass.
# ======================================================================================================
region("frostmere")
unit("rimeling", "Rimeling", 1, 1, 2, ["spirit"], "When summoned: Frostbite the weakest enemy.",
     [ab("on_summon", [op("frostbite", target="weakest_enemy")])], "common", "snowflake")
unit("hailstone_slinger", "Hailstone Slinger", 2, 2, 2, ["impact", "cant_block"], "When summoned: Deal 1 to the weakest enemy.",
     [ab("on_summon", [dmg("weakest_enemy", 1)])], "common", "snowflake")
unit("rime_totem", "Rime Totem", 3, 0, 4, ["immobile", "tough"], "Round Start: Frostbite the strongest enemy.",
     [ab("round_start", [op("frostbite", target="strongest_enemy")])], "rare", "eye")
unit("frostfang_wolf", "Frostfang Wolf", 2, 2, 2, ["regeneration", "lurk"], "When I attack: Frostbite the weakest enemy.",
     [ab("on_attack", [op("frostbite", target="weakest_enemy")])], "rare", "claw")
unit("rime_stalker", "Rime Stalker", 3, 3, 2, ["quick_attack", "lurk"], "When you Frostbite an enemy, grant me +1|+0.",
     [ab("enemy_frostbitten", [perm("self", 1, 0)])], "common", "claw")
unit("cairn_keeper", "Cairn-Keeper", 3, 2, 4, ["deathless"], "Round Start: If you have exactly 1 ally, grant it Barrier.",
     [ab("round_start", [when(grant("all_allies", "barrier", "round"), cmp(ALLIES, "==", 1))])], "rare", "snowflake")
unit("glacier_ox", "Glacier Ox", 4, 1, 5, ["formidable"], "When I survive damage, grant me +0|+1.",
     [ab("on_survive_damage", [perm("self", 0, 1)])], "common", "horns")
unit("hoarfrost_bulwark", "Hoarfrost Bulwark", 4, 2, 6, ["tough"], "Round Start: Grant me Barrier.",
     [ab("round_start", [grant("self", "barrier", "round")])], "common", "snowflake")
unit("moraine_druid", "Moraine Druid", 4, 3, 4, ["regeneration"], "When summoned: Gain 1 mana gem.",
     [ab("on_summon", [op("gain_gem", amount=1)])], "rare", "spiral")
unit("avalanche_ram", "Avalanche Ram", 5, 5, 4, ["overwhelm", "titanic"], "When summoned: If you have 8 or more mana gems, grant me +2|+2.",
     [ab("on_summon", [when(perm("self", 2, 2), cmp({"count": "gems"}, ">=", 8))])], "common", "horns")
unit("rimebound_watcher", "Rimebound Watcher", 5, 3, 7, ["spirit", "tough"], "When I block: Frostbite the attacker.",
     [ab("on_block", [op("frostbite", target="event_unit")])], "rare", "eye")
unit("barrow_giant", "Barrow Giant", 7, 7, 7, ["titanic", "regeneration"], "When summoned: Frostbite the two strongest enemies.",
     [ab("on_summon", [op("frostbite", target="strongest_enemy"), op("frostbite", target="strongest_enemy")])], "epic", "horns")
unit("glacier_matriarch", "Glacier Matriarch", 8, 8, 8, ["titanic", "overwhelm"], "When summoned: Frostbite all enemies.",
     [ab("on_summon", [op("frostbite", target="all_enemies")])], "legendary", "snowflake")
spell("frozen_grasp", "Frozen Grasp", 2, "fast", "Frostbite an enemy and grant it Vulnerable this round.",
      [op("frostbite", target="chosen"), grant("chosen", "vulnerable", "round")], "common", "snowflake", "enemy_unit")
spell("shield_of_rime", "Shield of Rime", 2, "burst", "Grant an ally Barrier this round and +0|+1.",
      [grant("chosen", "barrier", "round"), perm("chosen", 0, 1)], "common", "snowflake", "ally_unit")
spell("hibernate", "Hibernate", 3, "burst", "Heal an ally fully and grant it Deathless this round.",
      [heal("chosen", 30), grant("chosen", "deathless", "round")], "common", "moon", "ally_unit")
spell("longest_night", "The Longest Night", 5, "slow", "Grant your allies +0|+2 and Regeneration.",
      [perm("all_allies", 0, 2), grant("all_allies", "regeneration")], "rare", "moon")
spell("rimefall", "Rimefall", 6, "slow", "Deal 2 to all enemies, then Frostbite the strongest enemy and grant it Vulnerable this round.",
      [dmg("all_enemies", 2), op("frostbite", target="strongest_enemy"), grant("strongest_enemy", "vulnerable", "round")], "epic", "snowflake")
landmark("hollow_of_winter", "Hollow of Winter", 3, "Countdown 2: Summon a Rimebound Watcher.",
         [ab("on_countdown", [summon("rimebound_watcher")])], "rare", "snowflake", countdown=2)
equipment("glacier_shield", "Glacier Shield", 3, 0, 2, ["formidable"], "", [], "rare", "snowflake")

# ======================================================================================================
# Gearhaven: invention and study. Spell-powered automata, constructs that gather keywords and Evolve, scrap that
# turns discards into sparks, and archives that wear down the enemy deck.
# ======================================================================================================
region("gearhaven")
unit("brass_mite", "Brass Mite", 1, 1, 1, ["augment", "attune"], "When summoned: Create a Spark in hand.",
     [ab("on_summon", [create("spark")])], "common", "gear")
unit("formula_student", "Formula Student", 2, 2, 3, ["attune", "evolve"], "When you cast a spell, grant me +0|+1.",
     [ab("spell_cast", [perm("self", 0, 1)])], "common", "gear")
unit("brass_turret", "Brass Turret", 2, 0, 3, ["immobile"], "When you cast a spell, deal 1 to a random enemy. Twice each round.",
     [ab("spell_cast", [dmg("random_enemy", 1)], per_round=2)], "rare", "gear")
unit("junkyard_tinkerer", "Junkyard Tinkerer", 2, 2, 2, ["augment"], "When you discard a card, create a Spark in hand. Once each round.",
     [ab("card_discarded", [create("spark")], per_round=1)], "common", "gear")
unit("vat_homunculus", "Vat-Grown Homunculus", 2, 2, 2, ["evolve"],
     "When summoned: Grant me Elusive, Quick Attack, Overwhelm, Lifesteal, Tough or Regeneration at random.",
     [ab("on_summon", [random_keyword("self")])], "rare", "helix")
unit("scrapheap_construct", "Scrapheap Construct", 3, 3, 3, ["evolve", "last_breath"], "Last Breath: Create a Spark in hand.",
     [ab("on_death", [create("spark")])], "common", "gear")
unit("arc_lancer", "Arc Lancer", 3, 3, 3, ["quick_attack", "attune"], "When summoned: If you have played another card this round, deal 1 to the weakest enemy.",
     [ab("on_summon", [when(dmg("weakest_enemy", 1), cmp({"counter": "cards_played_round"}, ">=", 2))])], "common", "helix")
unit("piston_brawler", "Piston Brawler", 4, 4, 4, ["impact", "cant_block"], "When you cast a spell, grant me +1|+0 this round.",
     [ab("spell_cast", [temp("self", 1, 0)])], "common", "anvil")
unit("lexicon_automaton", "Lexicon Automaton", 4, 3, 4, ["spellshield"],
     "When you cast a spell, the enemy discards the top card of their deck.",
     [ab("spell_cast", [op("mill", side="enemy", amount=1)])], "rare", "eye")
unit("prototype_seven", "Prototype Seven", 5, 4, 4, ["evolve", "spellshield", "tough"],
     "When summoned: Grant your other allies SpellShield.", [ab("on_summon", [grant("other_allies", "spellshield")])], "epic", "gear")
unit("clockwork_colossus", "The Clockwork Colossus", 7, 6, 7, ["evolve", "overwhelm", "titanic"],
     "When summoned: Grant each other ally Elusive, Quick Attack, Overwhelm, Lifesteal, Tough or Regeneration at random.",
     [ab("on_summon", [random_keyword("other_allies")])], "legendary", "gear")
spell("tune_up", "Tune-Up", 1, "burst", "Grant an ally +1|+1 and SpellShield this round.",
      [temp("chosen", 1, 1), grant("chosen", "spellshield", "round")], "common", "gear", "ally_unit")
spell("chain_spark", "Chain Spark", 2, "fast", "Deal 1 to a unit. Create a Spark in hand.",
      [dmg("chosen", 1), create("spark")], "common", "helix", "any_unit")
spell("strip_for_parts", "Strip for Parts", 1, "burst", "Discard your cheapest card. Create 2 Sparks in hand.",
      [op("discard", amount=1, pick="cheapest"), create("spark", 2)], "common", "gear")
spell("experimental_serum", "Experimental Serum", 2, "burst",
      "Twice: grant an ally Elusive, Quick Attack, Overwhelm, Lifesteal, Tough or Regeneration at random.",
      [random_keyword("chosen"), random_keyword("chosen")], "rare", "helix", "ally_unit")
spell("index_the_archive", "Index the Archive", 4, "slow", "The enemy discards the top 3 cards of their deck. Draw 2.",
      [op("mill", side="enemy", amount=3), draw(2)], "rare", "eye")
spell("grand_calculation", "Grand Calculation", 6, "slow", "Draw 3. Reduce the cost of the spells in your hand by 1.",
      [draw(3), op("reduce_cost", cards="hand_spells", amount=1)], "epic", "spiral")
landmark("grand_orrery", "The Grand Orrery", 3,
         "When you cast a spell, advance your landmarks 1. Countdown 5: Deal 4 to the enemy Nexus and create 2 Sparks in hand.",
         [ab("spell_cast", [op("advance_countdown", target="all_ally_landmarks", amount=1)]),
          ab("on_countdown", [dmg("enemy_nexus", 4), create("spark", 2)])], "epic", "gear", countdown=5)
equipment("tinkers_harness", "Tinker's Harness", 2, 1, 1, ["augment"], "When equipped: Create a Spark in hand.",
          [ab("on_equip", [create("spark")])], "common", "gear")

# ======================================================================================================
# Cinderholt: forge and flame. Equipment and Forge, Ember stacks spent in one blow, Sunder that cracks the Nexus,
# discards that feed the kiln, and lanterns that call the fallen back.
# ======================================================================================================
region("cinderholt")
unit("spark_whelp", "Spark Whelp", 1, 1, 1, ["ember", "last_breath"], "Last Breath: Give a random ally Ember 2.",
     [ab("on_death", [stacks("random_ally", "ember", 2)])], "common", "flame", stacks={"ember": 2})
unit("kiln_guard", "Kiln Guard", 2, 2, 4, ["tough"], "When you equip an ally, grant me +1|+0.",
     [ab("ally_equipped", [perm("self", 1, 0)])], "common", "anvil")
unit("hammerhand_courier", "Hammerhand Courier", 2, 2, 2, ["quick_attack"], "When summoned: Forge your strongest ally 1.",
     [ab("on_summon", [op("forge", target="strongest_ally", amount=1)])], "common", "anvil")
unit("molten_charger", "Molten Charger", 3, 3, 3, ["sunder", "ember"], "When I strike the enemy Nexus, give me Ember 1.",
     [ab("on_nexus_strike", [stacks("self", "ember", 1)])], "common", "horns", stacks={"sunder": 1, "ember": 2})
unit("lantern_warden", "Lantern Warden", 3, 2, 3, ["hallowed", "last_breath"], "Last Breath: Create a Second Dawn in hand.",
     [ab("on_death", [create("second_dawn")])], "rare", "lantern")
unit("kilnmother", "Kilnmother", 3, 1, 4, ["formidable"], "Round End: Give your strongest ally Ember 2.",
     [ab("round_end", [stacks("strongest_ally", "ember", 2)])], "rare", "flame")
unit("cinder_scholar", "Cinder Scholar", 3, 2, 3, ["impact"], "When you discard a card, deal 1 to the enemy Nexus. Twice each round.",
     [ab("card_discarded", [dmg("enemy_nexus", 1)], per_round=2)], "common", "flame")
unit("furnace_golem", "Furnace Golem", 4, 4, 5, ["ember"], "Round Start: Give me Ember 1.",
     [ab("round_start", [stacks("self", "ember", 1)])], "common", "anvil", stacks={"ember": 1})
unit("tempered_duelist", "Tempered Duelist", 4, 3, 4, ["challenger", "brash"], "When I'm equipped: Grant me Double Attack.",
     [ab("on_equip", [grant("self", "double_attack")])], "rare", "blade")
unit("steelsworn_breaker", "Steelsworn Breaker", 5, 4, 5, ["sunder"], "When you equip an ally, give it Sunder 1.",
     [ab("ally_equipped", [stacks("event_unit", "sunder", 1)])], "rare", "anvil", stacks={"sunder": 2})
unit("slag_colossus", "Slag Colossus", 6, 3, 7, ["formidable", "tough"], "When summoned: Forge all allies 1.",
     [ab("on_summon", [op("forge", target="all_allies", amount=1)])], "epic", "anvil")
unit("eternal_flamekeeper", "The Eternal Flamekeeper", 7, 5, 6, ["hallowed"],
     "Round Start: Revive your most recently dead ally. Give all allies Ember 1.",
     [ab("round_start", [when(op("revive", count=1), cmp({"count": "dead_allies"}, ">=", 1)), stacks("all_allies", "ember", 1)])],
     "legendary", "lantern")
spell("temper", "Temper", 1, "burst", "Forge an ally 1 and grant it Tough this round.",
      [op("forge", target="chosen", amount=1), grant("chosen", "tough", "round")], "common", "anvil", "ally_unit")
spell("bank_the_coals", "Bank the Coals", 1, "burst", "Give an ally Ember 3 and +0|+1.", [stacks("chosen", "ember", 3), perm("chosen", 0, 1)], "common", "flame", "ally_unit")
spell("kindle_the_vault", "Kindle the Vault", 3, "slow", "Revive your most recently dead ally. Grant your allies +1|+0 this round.",
      [op("revive", count=1), temp("all_allies", 1, 0)], "common", "lantern")
spell("masterwork", "Masterwork", 3, "slow", "Forge all allies 1, then Forge equipped allies 1 more. Draw 1.",
      [op("forge", target="all_allies", amount=1), op("forge", target="all_equipped_allies", amount=1), draw()], "rare", "anvil")
spell("molten_spill", "Molten Spill", 4, "slow", "Discard your cheapest card, then deal 2 to all enemies.",
      [op("discard", amount=1, pick="cheapest"), dmg("all_enemies", 2)], "rare", "flame")
spell("hammerfall", "Hammerfall", 5, "fast", "Deal damage to an enemy equal to your strongest ally's Power.",
      [dmg("chosen", {"stat": "power", "of": "strongest_ally"})], "rare", "anvil", "enemy_unit")
landmark("undying_forge", "The Undying Forge", 3, "Round Start: Forge your strongest ally 1.",
         [ab("round_start", [op("forge", target="strongest_ally", amount=1)])], "epic", "anvil")
equipment("emberbrand", "Emberbrand", 2, 2, 1, ["sunder"], "When equipped: Give the wearer Ember 2.",
          [ab("on_equip", [stacks("self", "ember", 2)])], "common", "flame")

# ======================================================================================================
# Hollowfen: the drowned dead and the rot. Last Breath and Ephemeral spirits, curses that Corrupt and Wither the
# enemy, nightmares that frighten blockers away, and graves that do not stay closed.
# ======================================================================================================
region("hollowfen")
unit("bog_lantern", "Bog Lantern", 1, 1, 1, ["spirit", "last_breath"], "Last Breath: Corrupt a random enemy.",
     [ab("on_death", [grant("random_enemy", "corrupted")])], "common", "lantern")
unit("witherroot_crawler", "Witherroot Crawler", 1, 1, 2, [], "When summoned: Give the strongest enemy Wither 1.",
     [ab("on_summon", [stacks("strongest_enemy", "wither", 1)])], "common", "spiral")
unit("rot_hound", "Rot Hound", 2, 3, 2, ["last_breath", "cant_block"], "Last Breath: Give a random enemy Wither 1.",
     [ab("on_death", [stacks("random_enemy", "wither", 1)])], "common", "claw")
unit("fen_haunt", "Fen Haunt", 2, 3, 2, ["ephemeral", "spirit", "last_breath"], "Last Breath: Summon a Wisp.",
     [ab("on_death", [summon("wisp")])], "common", "skull")
unit("nightmare_foal", "Nightmare Foal", 2, 2, 1, ["fearsome", "pickpocket"], "", [], "common", "horns")
unit("gibbet_lantern", "Gibbet Lantern", 2, 0, 3, ["immobile"], "When an ally dies, Corrupt a random enemy. Once each round.",
     [ab("ally_dies", [grant("random_enemy", "corrupted")], per_round=1)], "rare", "lantern")
unit("marrow_witch", "Marrow Witch", 3, 2, 3, [], "When an ally dies, give a random enemy Wither 1. Twice each round.",
     [ab("ally_dies", [stacks("random_enemy", "wither", 1)], per_round=2)], "rare", "skull")
unit("blight_leech", "Blight Leech", 3, 3, 3, ["lifesteal"],
     "When summoned: Corrupt the strongest enemy. When a Corrupted enemy dies, draw 1. Once each round.",
     [ab("on_summon", [grant("strongest_enemy", "corrupted")]),
      ab("enemy_dies", [draw()], [{"type": "event_unit_has_keyword", "keyword": "corrupted"}], per_round=1)], "common", "maw")
unit("gloomcaller", "Gloomcaller", 3, 3, 3, ["fearsome", "lurk"], "When I attack: Stun the weakest enemy.",
     [ab("on_attack", [op("stun", target="weakest_enemy")])], "rare", "eye")
unit("swamp_broodmother", "Swamp Broodmother", 4, 3, 4, ["brood"], "When an ally dies, grant me +1|+0.",
     [ab("ally_dies", [perm("self", 1, 0)])], "common", "maw", stacks={"brood": 2})
unit("barrow_wight", "Barrow Wight", 4, 4, 3, ["deathless", "fearsome"], "When I survive damage, Corrupt a random enemy.",
     [ab("on_survive_damage", [grant("random_enemy", "corrupted")])], "common", "skull")
unit("mourning_bride", "The Mourning Bride", 5, 4, 4, ["spirit", "gloom"],
     "Round End: If 3 or more allies have died this battle, revive your most recently dead ally.",
     [ab("round_end", [op("revive", count=1)], [cmp({"counter": "allies_died"}, ">=", 3)])], "epic", "moon")
unit("drowned_king", "The Drowned King", 7, 6, 6, ["fearsome", "spirit", "last_breath"],
     "When summoned: Revive your 2 most recently dead allies. Last Breath: Give all enemies Wither 1.",
     [ab("on_summon", [when(op("revive", count=2), cmp({"count": "dead_allies"}, ">=", 1))]),
      ab("on_death", [stacks("all_enemies", "wither", 1)])], "legendary", "crown")
spell("bitter_offering", "Bitter Offering", 1, "burst", "Kill an ally, then give the strongest enemy Wither 2.",
      [op("kill", target="chosen"), stacks("strongest_enemy", "wither", 2)], "common", "skull", "ally_unit")
spell("night_terrors", "Night Terrors", 2, "fast", "Stun an enemy. If it has 3 or less Power, Corrupt it too.",
      [op("stun", target="chosen"), when(grant("chosen", "corrupted"), cmp({"stat": "power", "of": "chosen"}, "<=", 3))],
      "common", "eye", "enemy_unit")
spell("black_bile", "Black Bile", 2, "fast", "Give an enemy Wither 2.", [stacks("chosen", "wither", 2)], "common", "spiral", "enemy_unit")
spell("rot_and_ruin", "Rot and Ruin", 4, "slow", "Give all enemies Wither 1 and Corrupt them.",
      [stacks("all_enemies", "wither", 1), grant("all_enemies", "corrupted")], "rare", "skull")
spell("bone_choir", "Bone Choir", 6, "slow", "Revive your 3 most recently dead allies.", [op("revive", count=3)], "epic", "skull")
landmark("charnel_pit", "Charnel Pit", 2, "When an ally dies, advance your landmarks 1. Countdown 4: Revive your 2 most recently dead allies.",
         [ab("ally_dies", [op("advance_countdown", target="all_ally_landmarks", amount=1)]),
          ab("on_countdown", [op("revive", count=2)])], "rare", "skull", countdown=4)
equipment("gravebinders_chain", "Gravebinder's Chain", 2, 1, 1, ["deathless"], "", [], "common", "skull")

# ======================================================================================================
# Saltspire: smugglers, raiders and the deep. Elusive raids on the Nexus, thieves who Pickpocket, Deep crews that
# Toss their own deck, and tides that wash enemies back to hand.
# ======================================================================================================
region("saltspire")
unit("gull_thief", "Gull Thief", 1, 1, 1, ["elusive", "pickpocket"], "", [], "common", "claw")
unit("pearl_diver", "Pearl Diver", 1, 1, 2, ["deep"], "When summoned: If your deck has 15 or fewer cards, draw 1.",
     [ab("on_summon", [when(draw(), DEEP)])], "common", "wave")
unit("bilge_rat", "Bilge Rat", 1, 2, 1, ["cant_block", "pickpocket"], "When I strike the enemy Nexus, Toss 1.",
     [ab("on_nexus_strike", [toss_safe(1)])], "common", "claw")
unit("brine_swimmer", "Brine Swimmer", 2, 2, 1, ["elusive"], "When I strike the enemy Nexus, draw 1.",
     [ab("on_nexus_strike", [draw()])], "rare", "wave")
unit("abyssal_diver", "Abyssal Diver", 2, 1, 2, ["deep"], "When summoned: Toss 2 (not below 8 cards in your deck).",
     [ab("on_summon", [toss_safe(2)])], "common", "wave")
unit("harbor_bruiser", "Harbor Bruiser", 2, 3, 3, ["lurk", "cant_block"], "When an ally strikes the enemy Nexus, grant me +1|+0.",
     [ab("ally_strikes_nexus", [perm("self", 1, 0)])], "common", "anvil")
unit("riptide_smuggler", "Riptide Smuggler", 3, 2, 3, ["elusive", "pickpocket"],
     "When I strike the enemy Nexus, reduce the cost of the costliest card in your hand by 1.",
     [ab("on_nexus_strike", [op("reduce_cost", cards="costliest_hand_card", amount=1)])], "rare", "wave")
unit("wavebreaker_corsair", "Wavebreaker Corsair", 4, 4, 4, ["lurk", "pickpocket"], "", [], "common", "blade")
unit("tidal_wrangler", "Tidal Wrangler", 4, 3, 3, [], "When summoned: Recall the weakest enemy.",
     [ab("on_summon", [op("recall", target="weakest_enemy")])], "rare", "wave")
unit("barnacle_brute", "Barnacle Brute", 4, 3, 5, ["tough", "deep"], "When I block: Toss 2 (not below 8 cards in your deck).",
     [ab("on_block", [toss_safe(2)])], "common", "wave")
unit("storm_corsair_captain", "Storm-Corsair Captain", 6, 5, 5, ["quick_attack", "elusive"],
     "When an ally strikes the enemy Nexus, grant it +1|+1. Twice each round.",
     [ab("ally_strikes_nexus", [perm("event_unit", 1, 1)], per_round=2)], "epic", "crown")
unit("trench_leviathan", "Trench Leviathan", 7, 6, 6, ["deep", "overwhelm"],
     "When summoned: Toss 4 (not below 8 cards in your deck). Then if your deck has 15 or fewer cards, deal 3 to all enemies.",
     [ab("on_summon", [toss_safe(4), when(dmg("all_enemies", 3), DEEP)])], "legendary", "maw")
spell("salvage_the_wreck", "Salvage the Wreck", 2, "burst", "Toss 2. Draw 1. If your deck has 15 or fewer cards, draw 2 instead.",
      [toss_safe(2), when(draw(1), cmp({"count": "deck"}, ">", 15)), when(draw(2), DEEP)], "common", "wave")
spell("harbor_fog", "Harbor Fog", 3, "fast", "Grant your allies Elusive this round.", [grant("all_allies", "elusive", "round")], "rare", "wave")
spell("wash_overboard", "Wash Overboard", 4, "fast", "Recall an enemy. Draw 1.", [op("recall", target="chosen"), draw()], "rare", "wave", "enemy_unit")
spell("raid_the_hold", "Raid the Hold", 3, "slow", "Steal the top 2 cards of the enemy deck into your hand.",
      [op("steal_card", **{"from": "deck", "amount": 2})], "epic", "crown")
spell("tidal_surge", "Tidal Surge", 5, "slow", "Deal 2 to all enemies. If your deck has 15 or fewer cards, deal 3 instead.",
      [when(dmg("all_enemies", 2), cmp({"count": "deck"}, ">", 15)), when(dmg("all_enemies", 3), DEEP)], "rare", "wave")
landmark("smugglers_cove", "Smugglers' Cove", 2, "When an ally strikes the enemy Nexus, draw 1. Once each round.",
         [ab("ally_strikes_nexus", [draw()], per_round=1)], "rare", "wave")
equipment("grappling_hook", "Grappling Hook", 2, 1, 0, ["elusive"], "", [], "common", "claw")

# ======================================================================================================
# Starweald: stars, mirrors and the monastery. Foresee and read the heavens, Fated allies blessed by your spells,
# mirrored copies, Barrier and SpellShield, and disciplined monks who strike twice.
# ======================================================================================================
region("starweald")
unit("star_touched_acolyte", "Star-Touched Acolyte", 1, 1, 1, ["fated", "attune"], "When summoned: Foresee 2.",
     [ab("on_summon", [op("foresee", amount=2)])], "common", "sun")
unit("ascetic_pilgrim", "Ascetic Pilgrim", 1, 1, 2, ["legacy", "fated"], "Round End: Grant me +0|+1.",
     [ab("round_end", [perm("self", 0, 1)])], "rare", "moon")
unit("mirror_sprite", "Mirror Sprite", 2, 2, 3, ["spellshield", "fated"], "When you cast a spell on me, grant me +1|+0.",
     [ab("spell_cast", [perm("self", 1, 0)], [{"type": "not", "condition": {"type": "event_is_other"}}])], "common", "mirror")
unit("dawnbell_disciple", "Dawnbell Disciple", 2, 2, 2, ["fated", "oathbound"], "First Light: Grant me Double Attack.",
     [ab("on_summon", [grant("self", "double_attack")], [cmp({"counter": "cards_played_round"}, "==", 1)])], "common", "sun")
unit("celestial_cartographer", "Celestial Cartographer", 3, 2, 4, ["barrier"], "When you Foresee, draw 1. Once each round.",
     [ab("foreseen", [draw()], per_round=1)], "rare", "eye")
unit("constellation_seer", "Constellation Seer", 3, 2, 4, ["attune"], "When summoned: Foresee 3, then draw 1.",
     [ab("on_summon", [op("foresee", amount=3), draw()])], "common", "eye")
unit("mirror_twin", "Mirror Twin", 3, 2, 3, ["elusive", "fated"], "When summoned: Create a Guiding Star in hand.",
     [ab("on_summon", [create("guiding_star")])], "rare", "mirror")
unit("mirrorblade_monk", "Mirrorblade Monk", 4, 3, 4, ["double_attack", "fated"], "When you cast a spell on me, grant me Barrier this round.",
     [ab("spell_cast", [grant("self", "barrier", "round")], [{"type": "not", "condition": {"type": "event_is_other"}}])], "common", "blade")
unit("astral_guardian", "Astral Guardian", 5, 4, 6, ["spellshield", "barrier"], "Round Start: Grant your weakest ally Barrier.",
     [ab("round_start", [grant("weakest_ally", "barrier", "round")])], "rare", "moon")
unit("starfall_herald", "Starfall Herald", 6, 5, 6, ["spirit"],
     "When summoned: Deal damage to the strongest enemy equal to the spells you have cast this battle, at most 5.",
     [ab("on_summon", [dmg("strongest_enemy", {"min": [5, {"counter": "spells_cast"}]})])], "epic", "sun")
unit("last_astrologer", "The Last Astrologer", 6, 4, 5, ["attune", "barrier"],
     "When summoned: Foresee 4, then draw 2. Reduce the cost of the spells in your hand by 1.",
     [ab("on_summon", [op("foresee", amount=4), draw(2), op("reduce_cost", cards="hand_spells", amount=1)])], "legendary", "eye")
spell("guiding_star", "Guiding Star", 1, "burst", "Grant an ally +1|+1 this round, then Foresee 2.",
      [temp("chosen", 1, 1), op("foresee", amount=2)], "common", "sun", "ally_unit")
spell("read_the_heavens", "Read the Heavens", 2, "burst", "Foresee 4, then draw 1.",
      [op("foresee", amount=4), draw()], "common", "eye")
spell("starlance", "Starlance", 2, "fast", "Deal 2 to an enemy. If you have Foreseen 3 or more times this battle, deal 4 instead.",
      [when(dmg("chosen", 2), cmp({"counter": "foresees"}, "<", 3)), when(dmg("chosen", 4), cmp({"counter": "foresees"}, ">=", 3))],
      "common", "sun", "enemy_unit")
spell("mirror_image", "Mirror Image", 3, "burst", "Create a copy of an ally in hand.", [op("create_copy", target="chosen")],
      "rare", "mirror", "ally_unit")
spell("starlit_veil", "Starlit Veil", 5, "fast", "Grant your allies Barrier this round.", [grant("all_allies", "barrier", "round")],
      "rare", "moon")
spell("meteor_shower", "Meteor Shower", 5, "slow", "Deal 1 to all enemies three times.",
      [op("repeat", times=3, effects=[dmg("all_enemies", 1)])], "epic", "sun")
landmark("mirror_pool", "The Mirror Pool", 2, "When you cast a spell, grant a random ally +1|+1. Once each round.",
         [ab("spell_cast", [perm("random_ally", 1, 1)], per_round=1)], "rare", "mirror")
equipment("starforged_circlet", "Starforged Circlet", 3, 1, 1, ["fated", "double_attack"], "", [], "common", "sun")

# ======================================================================================================
# Thornwild: hedge, hearth and the wild. Burrow swarms, beasts that Bloom, guardians who heal and Support, and
# villages built around their landmarks.
# ======================================================================================================
region("thornwild")
unit("bramble_shrew", "Bramble Shrew", 1, 1, 1, ["last_breath"], "Last Breath: Summon a Thistling.",
     [ab("on_death", [summon("thistling")])], "common", "claw")
unit("dew_sprite", "Dew Sprite", 1, 1, 2, ["spirit", "hallowed"], "When summoned: Heal your Nexus 2.",
     [ab("on_summon", [heal("own_nexus", 2)])], "common", "wave")
unit("mossback_toad", "Mossback Toad", 2, 1, 3, ["bloom", "regeneration"], "When I survive damage, give me Bloom 1.",
     [ab("on_survive_damage", [stacks("self", "bloom", 1)], per_round=1)], "common", "spiral", stacks={"bloom": 1})
unit("herbwife", "Herbwife", 2, 1, 3, ["support"], "Support: Grant the supported ally +0|+2 this round and heal your Nexus 1.",
     [ab("on_support", [temp("event_unit", 0, 2), heal("own_nexus", 1)])], "common", "lantern")
unit("hedgerow_archer", "Hedgerow Archer", 2, 2, 2, ["scout", "impact"], "When summoned: Deal 1 to the weakest enemy and grant it Vulnerable this round.",
     [ab("on_summon", [dmg("weakest_enemy", 1), grant("weakest_enemy", "vulnerable", "round")])], "common", "blade")
unit("briar_guardian", "Briar Guardian", 3, 2, 4, ["tough", "oathbound"], "When an ally blocks, grant it +0|+2 this round.",
     [ab("ally_blocks", [temp("event_unit", 0, 2)])], "common", "claw")
unit("root_warden", "Root Warden", 3, 2, 3, ["regeneration"], "Round Start: If you have a landmark, grant me +1|+1.",
     [ab("round_start", [perm("self", 1, 1)], [cmp({"count": "landmarks"}, ">=", 1)])], "common", "spiral")
unit("stonewright", "Stonewright", 3, 3, 3, [], "When summoned: Advance your landmarks 2.",
     [ab("on_summon", [op("advance_countdown", target="all_ally_landmarks", amount=2)])], "rare", "anvil")
unit("greatantler_stag", "Greatantler Stag", 4, 4, 4, ["bloom", "evolve"], "When I attack: Give my other allies Bloom 1.",
     [ab("on_attack", [stacks("other_allies", "bloom", 1)])], "rare", "horns", stacks={"bloom": 1})
unit("warren_matriarch", "Warren Matriarch", 4, 3, 4, ["muster"], "Round End: If you have 3 or fewer allies, summon a Thistling.",
     [ab("round_end", [summon("thistling")], [cmp(ALLIES, "<=", 3)])], "rare", "claw")
unit("glenwood_guardian", "Glenwood Guardian", 5, 3, 6, ["support", "regeneration"], "Support: Grant the supported ally +2|+2 this round.",
     [ab("on_support", [temp("event_unit", 2, 2)])], "rare", "horns")
unit("oakheart_ancient", "Oakheart Ancient", 6, 4, 5, ["bloom", "tough"], "When summoned: Give my other allies Bloom 1.",
     [ab("on_summon", [stacks("other_allies", "bloom", 1)])], "epic", "spiral", stacks={"bloom": 1})
unit("hearthgreen_elder", "Hearthgreen Elder", 7, 5, 6, ["regeneration"], "Round Start: Grant my other allies +1|+1.",
     [ab("round_start", [perm("other_allies", 1, 1)])], "legendary", "sun")
spell("overgrowth", "Overgrowth", 2, "burst", "Give an ally Bloom 2.", [stacks("chosen", "bloom", 2)], "rare", "spiral", "ally_unit")
spell("shared_supper", "Shared Supper", 2, "fast", "Heal your allies 2. If you have 4 or more allies, draw 1.",
      [heal("all_allies", 2), when(draw(), cmp(ALLIES, ">=", 4))], "common", "lantern")
spell("bramble_snare", "Bramble Snare", 2, "fast", "Grant an enemy -2|-0 and Vulnerable this round.",
      [temp("chosen", -2, 0), grant("chosen", "vulnerable", "round")], "common", "claw", "enemy_unit")
spell("raise_the_hall", "Raise the Hall", 2, "burst", "Advance your landmarks 1. Draw 1.",
      [op("advance_countdown", target="all_ally_landmarks", amount=1), draw()], "common", "anvil")
spell("wild_hunt", "The Wild Hunt", 5, "slow", "Give your allies Bloom 1 and grant them Overwhelm this round.",
      [stacks("all_allies", "bloom", 1), grant("all_allies", "overwhelm", "round")], "epic", "horns")
landmark("wildflower_meadow", "Wildflower Meadow", 3, "Round Start: Grant your weakest ally +1|+1.",
         [ab("round_start", [perm("weakest_ally", 1, 1)])], "rare", "sun")
equipment("antler_mask", "Carved Antler Mask", 3, 1, 1, ["bloom"], "", [], "rare", "horns")


# ---------- second wave: deeper keyword coverage in every region ----------
region("crimson_reach")
unit("bloodmad_thrall", "Blood-Mad Thrall", 2, 4, 2, ["cant_block", "fury"], "Round End: Deal 1 to me.",
     [ab("round_end", [dmg("self", 1)])], "common", "horns")
unit("grudgeholder", "Grudgeholder", 3, 3, 3, ["rivalry", "brash"], "When my Rival dies, draw 1.",
     [ab("on_rival_defeated", [draw()])], "rare", "eye")
unit("gorebull", "Gorebull", 5, 5, 5, ["brash", "overwhelm"], "When summoned: Deal 2 to me.",
     [ab("on_summon", [dmg("self", 2)])], "common", "horns")
spell("wound_for_wound", "Wound for Wound", 2, "fast", "Deal 2 to an ally, then deal 3 to the strongest enemy.",
      [dmg("chosen", 2), dmg("strongest_enemy", 3)], "common", "blade", "ally_unit")

region("iron_dominion")
unit("shield_brother", "Shield-Brother", 2, 1, 3, ["oathbound", "hallowed"], "When summoned: If you have a champion on the board, grant me +1|+1.",
     [ab("on_summon", [when(perm("self", 1, 1), {"type": "champion_on_board"})])], "common", "banner")
unit("line_captain", "Line Captain", 4, 3, 4, ["scout", "support"], "Support: Grant the supported ally Scout and +1|+0 this round.",
     [ab("on_support", [grant("event_unit", "scout", "round"), temp("event_unit", 1, 0)])], "rare", "crown")
spell("volunteers", "Volunteers", 1, "burst", "Summon a Legion Soldier. If you have a champion on the board, summon 2 instead.",
      [when(summon("legion_soldier"), {"type": "not", "condition": {"type": "champion_on_board"}}),
       when(summon("legion_soldier", 2), {"type": "champion_on_board"})], "common", "banner")

region("frostmere")
unit("rime_idol", "Rime Idol", 1, 0, 2, ["immobile"], "Round Start: Grant your strongest ally +0|+1.",
     [ab("round_start", [perm("strongest_ally", 0, 1)])], "common", "eye")
unit("blizzard_phantom", "Blizzard Phantom", 2, 3, 2, ["ephemeral"], "When summoned: Frostbite the strongest enemy.",
     [ab("on_summon", [op("frostbite", target="strongest_enemy")])], "common", "snowflake")
unit("shardhide_mammoth", "Shardhide Mammoth", 6, 2, 7, ["formidable", "overwhelm"], "When I survive damage, grant me +0|+1.",
     [ab("on_survive_damage", [perm("self", 0, 1)])], "rare", "horns")
spell("oath_of_the_pass", "Oath of the Pass", 2, "burst",
      "Grant an ally +0|+3. If it's your only ally, also grant it Formidable.",
      [perm("chosen", 0, 3), when(grant("chosen", "formidable"), cmp(ALLIES, "==", 1))], "rare", "banner", "ally_unit")

region("gearhaven")
unit("clockwork_footman", "Clockwork Footman", 1, 2, 1, ["cant_block", "evolve"],
     "When summoned: If you have cast a spell this battle, grant me +0|+2.",
     [ab("on_summon", [when(perm("self", 0, 2), cmp({"counter": "spells_cast"}, ">=", 1))])], "common", "gear")
unit("gyro_scout", "Gyro Scout", 2, 2, 2, ["scout", "augment"], "When I attack: Create a Spark in hand.",
     [ab("on_attack", [create("spark")])], "common", "gear")
unit("pressure_cannon", "Pressure Cannon", 3, 0, 4, ["immobile"], "Round End: Deal 2 to the enemy Nexus.",
     [ab("round_end", [dmg("enemy_nexus", 2)])], "rare", "gear")
spell("ward_matrix", "Ward Matrix", 2, "burst", "Grant your allies SpellShield this round.",
      [grant("all_allies", "spellshield", "round")], "rare", "eye")

region("cinderholt")
unit("ashen_votary", "Ashen Votary", 2, 2, 2, ["hallowed", "sunder"], "When an ally dies, give me Sunder 1.",
     [ab("ally_dies", [stacks("self", "sunder", 1)])], "common", "flame", stacks={"sunder": 1})
unit("cinderfist_raider", "Cinderfist Raider", 2, 3, 1, ["impact", "cant_block"], "When you discard a card, grant me +2|+0 this round.",
     [ab("card_discarded", [temp("self", 2, 0)])], "common", "flame")
unit("anvilback_guardian", "Anvilback Guardian", 4, 1, 5, ["formidable", "tough"], "When I'm equipped: Grant me +0|+2.",
     [ab("on_equip", [perm("self", 0, 2)])], "rare", "anvil")
spell("flare_up", "Flare Up", 2, "burst", "Give an ally Sunder 1 and Ember 2.",
      [stacks("chosen", "sunder", 1), stacks("chosen", "ember", 2)], "common", "flame", "ally_unit")

region("hollowfen")
unit("spectral_hound", "Spectral Hound", 1, 2, 1, ["ephemeral", "fearsome"], "When I strike the enemy Nexus, summon a Wisp.",
     [ab("on_nexus_strike", [summon("wisp")])], "common", "claw")
unit("rotfly_swarm", "Rotfly Swarm", 2, 1, 2, ["brood"], "Round End: Deal 1 to me.",
     [ab("round_end", [dmg("self", 1)])], "common", "maw", stacks={"brood": 2})
unit("mire_lurker", "Mire Lurker", 3, 2, 3, ["lurk", "fearsome"], "When I attack: Give the weakest enemy Wither 1.",
     [ab("on_attack", [stacks("weakest_enemy", "wither", 1)])], "common", "eye")
unit("wisp_caller", "Wisp-Caller", 3, 1, 3, ["spirit"], "Round Start: Summon a Wisp.",
     [ab("round_start", [summon("wisp")])], "rare", "lantern")

region("saltspire")
unit("deckhand_cutthroat", "Deckhand Cutthroat", 2, 2, 2, ["impact", "scout"], "When I strike the enemy Nexus, grant my other allies +1|+0 this round.",
     [ab("on_nexus_strike", [temp("other_allies", 1, 0)])], "common", "blade")
unit("masked_privateer", "Masked Privateer", 4, 3, 3, ["elusive", "pickpocket"], "When you steal a card, reduce its cost by 1.",
     [ab("you_steal", [op("reduce_cost", cards="newest_hand_card", amount=1)])], "rare", "crown")

region("starweald")
unit("night_owl", "Night Owl", 2, 2, 1, ["scout", "pickpocket"], "When I strike the enemy Nexus, Foresee 2.",
     [ab("on_nexus_strike", [op("foresee", amount=2)])], "common", "moon")
unit("cloudstep_monk", "Cloudstep Monk", 3, 2, 2, ["double_attack", "elusive"], "First Light: Grant me +1|+1.",
     [ab("on_summon", [perm("self", 1, 1)], [cmp({"counter": "cards_played_round"}, "==", 1)])], "rare", "blade")
spell("heavenly_judgment", "Heavenly Judgment", 4, "fast", "Grant an enemy Vulnerable this round, then deal 3 to it.",
      [grant("chosen", "vulnerable", "round"), dmg("chosen", 3)], "rare", "sun", "enemy_unit")

region("thornwild")
unit("thornback_boar", "Thornback Boar", 3, 3, 2, ["brash", "overwhelm"], "When I kill a unit, give me Bloom 1.",
     [ab("on_kill", [stacks("self", "bloom", 1)])], "common", "horns")
unit("gnarlwood_sentinel", "Gnarlwood Sentinel", 4, 1, 4, ["formidable", "bloom"], "", [], "rare", "spiral", stacks={"bloom": 1})
unit("old_scarecrow", "Old Scarecrow", 2, 0, 3, ["immobile"], "Round End: Grant your other allies +0|+1.",
     [ab("round_end", [perm("other_allies", 0, 1)])], "common", "eye")
spell("harvest_festival", "Harvest Festival", 5, "slow", "Summon 2 Thistlings, then grant your allies +1|+1 this round.",
      [summon("thistling", 2), temp("all_allies", 1, 1)], "common", "sun")

region("cinderholt")
unit("cinder_spirit", "Cinder Spirit", 1, 2, 1, ["ephemeral", "impact"], "When summoned: Give your strongest ally Ember 1.",
     [ab("on_summon", [stacks("strongest_ally", "ember", 1)])], "common", "flame")
region("thornwild")
unit("hedge_wisp", "Will-o'-the-Hedge", 1, 2, 1, ["ephemeral", "elusive"], "When I strike the enemy Nexus, summon a Thistling.",
     [ab("on_nexus_strike", [summon("thistling")])], "common", "lantern")
region("starweald")
unit("moonwell_statue", "Moonwell Statue", 1, 0, 3, ["immobile", "attune"], "When you cast a spell, heal your Nexus 1.",
     [ab("spell_cast", [heal("own_nexus", 1)])], "common", "moon")
region("iron_dominion")
unit("siege_ballista", "Siege Ballista", 2, 0, 4, ["immobile"], "When an ally attacks, deal 1 to the weakest enemy. Once each round.",
     [ab("ally_attacks", [dmg("weakest_enemy", 1)], per_round=1)], "rare", "anvil")


def all_cards():
    out = []
    for key in REGIONS:
        out.extend(CARDS[key])
    return out


def write():
    ids = set()
    for f in sorted(os.listdir(os.path.join(B, "cards"))) + ["../cards.json"]:
        path = os.path.join(B, "cards", f)
        if f.startswith("regional_") or not f.endswith(".json"):
            continue
        for c in json.load(open(path))["cards"]:
            ids.add(c["id"])
    for c in all_cards():
        assert c["id"] not in ids, "duplicate id " + c["id"]
        ids.add(c["id"])
    for key in REGIONS:
        path = os.path.join(B, "cards", "regional_%s.json" % key)
        with open(path, "w") as fh:
            json.dump({"schema_version": 1, "cards": CARDS[key]}, fh, indent=1, ensure_ascii=False)
            fh.write("\n")
    adv_path = os.path.join(B, "adventures.json")
    adv = json.load(open(adv_path))
    new_ids = [c["id"] for c in all_cards()]
    for a in adv["adventures"]:
        pool = a.setdefault("pools", {}).setdefault("cards", [])
        pool[:] = [cid for cid in pool if cid in ids]   # drop cards that were cut
        for cid in new_ids:
            if cid not in pool:
                pool.append(cid)
    with open(adv_path, "w") as fh:
        json.dump(adv, fh, indent=2, ensure_ascii=False)
        fh.write("\n")
    print("wrote %d cards in %d regions" % (len(new_ids), len(REGIONS)))


def clean(region_name):
    r = str(region_name).strip()
    return r[len("Placeholder:"):].strip() if r.startswith("Placeholder:") else r


def assign_regions():
    """Moves every base champion into its region (keeps the old homeland). Safe to run again."""
    region_of = {home: REGIONS[key][0] for key, homes in HOMELANDS.items() for home in homes}
    files = [os.path.join(B, "champions.json")]
    files += [os.path.join(B, "champions", f) for f in sorted(os.listdir(os.path.join(B, "champions"))) if f.endswith(".json")]
    for path in files:
        data = json.load(open(path))
        for ch in data["champions"]:
            home = clean(ch.get("homeland", ch.get("region", "")))
            if home not in region_of:
                print("no region for %s (%s)" % (ch["id"], home))
                continue
            ch["homeland"] = home
            ch["region"] = region_of[home]
        with open(path, "w") as fh:
            json.dump(data, fh, indent=2, ensure_ascii=False)
            fh.write("\n")


if __name__ == "__main__":
    write()
    assign_regions()
