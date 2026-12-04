"""Adventures batch 3 (Thomas, 2026-12-04): nine new adventures from one star to Nightmare, with new enemy
encounters, boss and elite powers and a second set of enemy node effects. Everything is original.

Writes (each its own fragment file, so other threads' files stay untouched):
  content/base/adventures/adventures_batch3.json   nine adventures (standard structure: boon0, one battle, ally0,
                                                   mid-boss with a champion item and a power, champion item stop)
  content/base/powers/encounters_batch3.json       boss and elite powers (enemy-only, never offered to players)
  content/base/powers/node_effects2.json           11 more enemy node effects (rolled on every adventure's stops)
  art/adventures/base--adv_<id>.jpg                adventure tile pictures cut from the painted region backgrounds
                                                   (art/backgrounds, our own pictures; no new art was generated)
and adds the adventures' completion rewards to content/base/economy.json.

Enemy decks are themed on the nine regions' general cards. Enemies are a little softer than the older adventures
of the same star rating (the player should feel powerful); the two Nightmares use the Nightmare mutators and
enemy_scaling.stats_from_powers like the older Nightmares.
The JSON is the source of truth after tuning; re-running this script rewrites the three fragment files.
Run: python tools/adventures_batch3.py
"""
import copy
import glob
import json
import os

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
BASE = os.path.join(ROOT, "content", "base")


def load_all(kind):
    out = {}
    for f in [os.path.join(BASE, kind + ".json")] + sorted(glob.glob(os.path.join(BASE, kind, "*.json"))):
        with open(f, encoding="utf-8") as fh:
            for e in json.load(fh)[kind]:
                out[e["id"]] = e
    return out


CARDS = load_all("cards")
DECKS = load_all("decks")


def b(i):
    return i if ":" in i else "base:" + i


def deck(*pairs):
    """("card", copies), ... -> a card list. Every id must exist."""
    out = []
    for cid, n in pairs:
        cid = b(cid)
        assert cid in CARDS, "unknown card " + cid
        assert not CARDS[cid].get("champion"), "champion in an enemy list: " + cid
        out += [cid] * n
    assert 20 <= len(out) <= 30, (pairs, len(out))
    return out


# ---------------------------------------------------------------- enemy powers
def ab(trigger, effects, conditions=None, restriction=None):
    a = {"trigger": trigger, "effects": effects}
    if conditions:
        a["conditions"] = conditions
    if restriction:
        a["restriction"] = restriction
    return a


def perm(target, p, h):
    return {"op": "buff", "target": target, "power": p, "health": h, "duration": "permanent"}


def rnd(target, p, h):
    return {"op": "buff", "target": target, "power": p, "health": h, "duration": "round"}


def kw(target, keyword, duration="permanent"):
    return {"op": "grant_keyword", "target": target, "keyword": keyword, "duration": duration}


def from_round(n):
    return [{"type": "round_at_least", "value": n}]


def power(pid, name, text, abilities, rarity="epic"):
    return {"id": "base:" + pid, "name": name, "rarity": rarity, "text": text, "abilities": abilities}


BOSS_POWERS = [
    # one star
    power("boss_bramble_warden", "Warden of Briars",
          "Boss power. Round Start: Grant your weakest ally +0|+2. At half Nexus health: Summon two Bramble Shrews and heal your Nexus 3.",
          [ab("round_start", [perm("weakest_ally", 0, 2)]),
           ab("nexus_half", [{"op": "summon", "card": "base:bramble_shrew", "count": 2}, {"op": "heal", "target": "own_nexus", "amount": 3}])]),
    # two stars
    power("boss_drowned_bell", "Toll of the Deep",
          "Boss power. Round Start from round 3: Grant your weakest ally +1|+1. At half Nexus health: Summon a Barnacle Brute and draw 1.",
          [ab("round_start", [perm("weakest_ally", 1, 1)], conditions=from_round(3)),
           ab("nexus_half", [{"op": "summon", "card": "base:barnacle_brute"}, {"op": "draw", "amount": 1}])]),
    power("boss_storm_lantern", "Caught Lightning",
          "Boss power. Round Start: Deal 1 to the weakest enemy. At half Nexus health: Stun the strongest enemy and gain 2 spell mana.",
          [ab("round_start", [{"op": "damage", "target": "weakest_enemy", "amount": 1}]),
           ab("nexus_half", [{"op": "stun", "target": "strongest_enemy"}, {"op": "gain_spell_mana", "amount": 2}])]),
    # three stars
    power("boss_moor_shepherd", "Herd of Nightmares",
          "Boss power. Round Start from round 2: Summon a Spectral Hound. At half Nexus health: Grant all allies Fearsome and +1|+0.",
          [ab("round_start", [{"op": "summon", "card": "base:spectral_hound"}], conditions=from_round(2)),
           ab("nexus_half", [kw("all_allies", "fearsome"), perm("all_allies", 1, 0)])]),
    # four stars
    power("boss_star_reader", "Read in the Stars",
          "Boss power. Round Start from round 3: Grant your strongest ally Barrier this round. At half Nexus health: Summon a Celestial Cartographer and grant all allies SpellShield this round.",
          [ab("round_start", [kw("strongest_ally", "barrier", "round")], conditions=from_round(3)),
           ab("nexus_half", [{"op": "summon", "card": "base:celestial_cartographer"}, kw("all_allies", "spellshield", "round")])]),
    power("boss_glass_adept", "Prism Guard",
          "Miniboss power. The first ally summoned each round gets SpellShield.",
          [ab("ally_summoned", [kw("event_unit", "spellshield")], restriction={"per_round": 1})], "rare"),
    # five stars
    power("boss_iron_chancellor", "Chancellor's Levy",
          "Boss power. Round Start from round 3: Summon a Shieldwall Recruit. At half Nexus health: Rally and grant all allies +1|+1.",
          [ab("round_start", [{"op": "summon", "card": "base:shieldwall_recruit"}], conditions=from_round(3)),
           ab("nexus_half", [{"op": "rally"}, perm("all_allies", 1, 1)])]),
    power("boss_legion_prefect", "Muster Call",
          "Miniboss power. Round Start from round 4: Grant your weakest ally +1|+1.",
          [ab("round_start", [perm("weakest_ally", 1, 1)], conditions=from_round(4))], "rare"),
    # six stars
    power("boss_forge_sovereign", "Sovereign's Anvil",
          "Boss power. Round Start from round 3: Grant your equipped allies +1|+1. At half Nexus health: Summon a Slag Colossus and heal your Nexus 4.",
          [ab("round_start", [perm("all_equipped_allies", 1, 1)], conditions=from_round(3)),
           ab("nexus_half", [{"op": "summon", "card": "base:slag_colossus"}, {"op": "heal", "target": "own_nexus", "amount": 4}])], "legendary"),
    power("boss_unquenched", "The Flame That Stays",
          "Boss power. Round Start from round 3: Revive your most recently dead ally. At half Nexus health: Grant all allies Hallowed and heal your Nexus 5.",
          [ab("round_start", [{"op": "revive", "count": 1}], conditions=from_round(3)),
           ab("nexus_half", [kw("all_allies", "hallowed"), {"op": "heal", "target": "own_nexus", "amount": 5}])], "legendary"),
    # seven stars
    power("boss_ash_ferryman", "Ferryman's Fee",
          "Miniboss power. Round Start from round 2: Deal 1 to the enemy Nexus and heal your Nexus 1.",
          [ab("round_start", [{"op": "damage", "target": "enemy_nexus", "amount": 1}, {"op": "heal", "target": "own_nexus", "amount": 1}],
              conditions=from_round(2))], "rare"),
    power("boss_crimson_champion", "Roar of the Pit",
          "Boss power. When an ally strikes the enemy Nexus, grant it +1|+0. At half Nexus health: Grant all allies +1|+1 and Lifesteal this round.",
          [ab("ally_strikes_nexus", [perm("event_unit", 1, 0)]),
           ab("nexus_half", [perm("all_allies", 1, 1), kw("all_allies", "lifesteal", "round")])], "legendary"),
    # Nightmare: the Ninefold Gauntlet. The herald takes a new power at rounds 3, 6 and 9.
    power("boss_ninefold_herald", "Nine Masks",
          "Boss power. Round 3: gain Thick Hide. Round 6: gain Muster Call. Round 9: gain Roar of the Pit. At half Nexus health: Summon a Glacier Matriarch.",
          [ab("round_start", [{"op": "gain_power", "power_id": "base:power_thick_hide", "unique": True}], conditions=from_round(3), restriction={"per_game": 1}),
           ab("round_start", [{"op": "gain_power", "power_id": "base:boss_legion_prefect", "unique": True}], conditions=from_round(6), restriction={"per_game": 1}),
           ab("round_start", [{"op": "gain_power", "power_id": "base:boss_crimson_champion", "unique": True}], conditions=from_round(9), restriction={"per_game": 1}),
           ab("nexus_half", [{"op": "summon", "card": "base:glacier_matriarch"}])], "legendary"),
    power("boss_pass_warden", "Hold the Pass",
          "Miniboss power. The first time an ally blocks each round, it gets +0|+3 this round.",
          [ab("ally_blocks", [rnd("event_unit", 0, 3)], restriction={"per_round": 1})], "rare"),
    power("boss_loom_mother", "Woven Twice",
          "Miniboss power. Round Start from round 4: Summon a Gear Sprite.",
          [ab("round_start", [{"op": "summon", "card": "base:gear_sprite"}], conditions=from_round(4))], "rare"),
]

ELITE_POWERS = [
    power("elite_shield_wall", "Shield Wall", "Elite power. Round Start: Grant your weakest ally +0|+2 this round.",
          [ab("round_start", [rnd("weakest_ally", 0, 2)])], "rare"),
    power("elite_bloodthirst", "Bloodthirst", "Elite power. When an ally strikes the enemy Nexus, grant it +1|+0.",
          [ab("ally_strikes_nexus", [perm("event_unit", 1, 0)])], "rare"),
    power("elite_undertow", "Undertow", "Elite power. Round Start from round 3: Grant a random ally Elusive this round.",
          [ab("round_start", [kw("random_ally", "elusive", "round")], conditions=from_round(3))], "rare"),
    power("elite_ember_heart", "Ember Heart", "Elite power. The first time an ally dies each round, deal 1 to the enemy Nexus.",
          [ab("ally_dies", [{"op": "damage", "target": "enemy_nexus", "amount": 1}], restriction={"per_round": 1})], "rare"),
    power("elite_star_ward", "Star Ward", "Elite power. The first ally summoned each round gets SpellShield.",
          [ab("ally_summoned", [kw("event_unit", "spellshield")], restriction={"per_round": 1})], "rare"),
    power("elite_deep_roots", "Deep Roots", "Elite power. The first ally summoned each round gets Regeneration.",
          [ab("ally_summoned", [kw("event_unit", "regeneration")], restriction={"per_round": 1})], "rare"),
]


def fx(pid, name, text, abilities, nodes=("encounter", "elite", "boss"), rarity="common", weight=2):
    p = power(pid, name, "Enemy effect. " + text, abilities, rarity)
    p["weight"] = 0
    p["node_effect"] = {"nodes": list(nodes), "weight": weight}
    return p


NODE_EFFECTS = [
    fx("fx_mustered_ranks", "Mustered Ranks", "Round Start on round 3: the enemy summons a Shieldwall Recruit.",
       [ab("round_start", [{"op": "summon", "card": "base:shieldwall_recruit"}], conditions=from_round(3), restriction={"per_game": 1})]),
    fx("fx_spell_ward", "Spell Ward", "The first ally the enemy summons this battle gets SpellShield.",
       [ab("ally_summoned", [kw("event_unit", "spellshield")], restriction={"per_game": 1})]),
    fx("fx_bloodied_banner", "Bloodied Banner", "The first time an enemy ally dies each round, its strongest ally gets +1|+0.",
       [ab("ally_dies", [perm("strongest_ally", 1, 0)], restriction={"per_round": 1})]),
    fx("fx_quick_reflexes", "Quick Reflexes", "The first time an enemy ally blocks each round, it gets Quick Attack this round.",
       [ab("ally_blocks", [kw("event_unit", "quick_attack", "round")], restriction={"per_round": 1})]),
    fx("fx_starlit_insight", "Starlit Insight", "Round Start on round 5: the enemy draws 1 and gains 1 spell mana.",
       [ab("round_start", [{"op": "draw", "amount": 1}, {"op": "gain_spell_mana", "amount": 1}], conditions=from_round(5),
           restriction={"per_game": 1})]),
    fx("fx_deep_roots", "Deep Roots", "The first two allies the enemy summons this battle get Regeneration.",
       [ab("ally_summoned", [kw("event_unit", "regeneration")], restriction={"per_game": 2})]),
    fx("fx_war_chant", "War Chant", "The first time the enemy casts a spell each round, its weakest ally gets +1|+0.",
       [ab("spell_cast", [perm("weakest_ally", 1, 0)], restriction={"per_round": 1})]),
    fx("fx_plunderers", "Plunderers", "The first time each round an enemy ally strikes your Nexus, the enemy draws 1.",
       [ab("ally_strikes_nexus", [{"op": "draw", "amount": 1}], restriction={"per_round": 1})]),
    fx("fx_frost_ward", "Frost Ward", "The first time the enemy Nexus falls to half health, Frostbite your strongest unit.",
       [ab("nexus_half", [{"op": "frostbite", "target": "strongest_enemy"}])], nodes=("elite", "boss"), rarity="rare"),
    fx("fx_vengeful_spirits", "Vengeful Spirits", "From round 4, the first time an enemy ally dies each round, deal 1 to your Nexus.",
       [ab("ally_dies", [{"op": "damage", "target": "enemy_nexus", "amount": 1}], conditions=from_round(4), restriction={"per_round": 1})],
       nodes=("elite", "boss"), rarity="rare"),
    fx("fx_iron_tide", "Iron Tide", "Round Start on round 6: grant all enemy allies +1|+1.",
       [ab("round_start", [perm("all_allies", 1, 1)], conditions=from_round(6), restriction={"per_game": 1})],
       nodes=("elite", "boss"), rarity="rare"),
]

# ---------------------------------------------------------------- enemy decks (themed on the regions)
D = {
    # Thornwild
    "hedge_pixies": deck(("hedge_wisp", 3), ("dew_sprite", 3), ("bramble_shrew", 3), ("hedgerow_archer", 3), ("mossback_toad", 3),
                         ("overgrowth", 2), ("bramble_snare", 2), ("root_warden", 2), ("herbwife", 2)),
    "burrow_squabble": deck(("warren_matriarch", 2), ("bramble_shrew", 3), ("stonewright", 3), ("old_scarecrow", 2), ("briar_guardian", 3),
                            ("shared_supper", 2), ("raise_the_hall", 2), ("herbwife", 3), ("thornback_boar", 3)),
    "moss_trolls": deck(("troll", 3), ("mossback_toad", 3), ("root_warden", 3), ("hearthgreen_elder", 1), ("harvest_festival", 2),
                        ("glenwood_guardian", 2), ("overgrowth", 3), ("stonewright", 3), ("dew_sprite", 3)),
    "antler_guard": deck(("greatantler_stag", 3), ("gnarlwood_sentinel", 2), ("oakheart_ancient", 2), ("antler_mask", 2), ("glenwood_guardian", 2),
                         ("root_warden", 3), ("mossback_toad", 3), ("wildflower_meadow", 2), ("wild_hunt", 2), ("briar_guardian", 3)),
    # Saltspire
    "dockside_pickpockets": deck(("gull_thief", 3), ("bilge_rat", 3), ("brine_swimmer", 3), ("deckhand_cutthroat", 3), ("riptide_smuggler", 3),
                                 ("salvage_the_wreck", 2), ("raid_the_hold", 2), ("grappling_hook", 2), ("harbor_bruiser", 2)),
    "gull_thieves": deck(("pearl_diver", 3), ("abyssal_diver", 3), ("gull_thief", 2), ("harbor_bruiser", 3), ("salvage_the_wreck", 2),
                         ("wash_overboard", 2), ("brine_swimmer", 2), ("tidal_wrangler", 3), ("barnacle_brute", 2), ("bilge_rat", 2)),
    "smugglers_cove": deck(("smugglers_cove", 2), ("harbor_bruiser", 3), ("wavebreaker_corsair", 2), ("riptide_smuggler", 3), ("masked_privateer", 2),
                           ("raid_the_hold", 3), ("bilge_rat", 3), ("deckhand_cutthroat", 3), ("salvage_the_wreck", 2)),
    "fog_raiders": deck(("storm_corsair_captain", 1), ("masked_privateer", 2), ("brine_swimmer", 2), ("harbor_fog", 2), ("grappling_hook", 2),
                        ("riptide_smuggler", 3), ("tidal_surge", 2), ("harbor_bruiser", 3), ("deckhand_cutthroat", 3), ("wash_overboard", 2), ("bilge_rat", 2)),
    "deep_divers": deck(("pearl_diver", 3), ("abyssal_diver", 3), ("barnacle_brute", 3), ("trench_leviathan", 1), ("tidal_wrangler", 3),
                        ("salvage_the_wreck", 3), ("wash_overboard", 2), ("harbor_bruiser", 3), ("tidal_surge", 2)),
    "corsair_deck": deck(("storm_corsair_captain", 2), ("wavebreaker_corsair", 3), ("deckhand_cutthroat", 3), ("harbor_bruiser", 3), ("raid_the_hold", 2),
                         ("tidal_surge", 2), ("bilge_rat", 3), ("broadside", 2), ("reef_runner", 3)),
    # Hollowfen
    "bog_lights": deck(("bog_lantern", 3), ("wisp_caller", 3), ("fen_haunt", 3), ("gibbet_lantern", 2), ("bitter_offering", 2),
                       ("night_terrors", 2), ("mourning_bride", 2), ("spectral_hound", 3), ("witherroot_crawler", 3)),
    "rot_hounds": deck(("rot_hound", 3), ("spectral_hound", 3), ("nightmare_foal", 3), ("gloomcaller", 3), ("black_bile", 2),
                       ("rot_and_ruin", 2), ("mire_lurker", 3), ("barrow_wight", 2), ("bitter_offering", 2)),
    "charnel_diggers": deck(("charnel_pit", 2), ("marrow_witch", 3), ("barrow_wight", 3), ("gravebinders_chain", 2), ("swamp_broodmother", 2),
                            ("rotfly_swarm", 3), ("bone_choir", 1), ("mire_gaoler", 2), ("rot_hound", 3), ("black_bile", 2)),
    "drowned_court": deck(("drowned_king", 1), ("mourning_bride", 3), ("fen_haunt", 3), ("lantern_binding", 2), ("mire_gaoler", 2),
                          ("blight_leech", 3), ("wisp_caller", 3), ("gibbet_lantern", 2), ("night_terrors", 2), ("bog_lantern", 3)),
    "marsh_brood": deck(("swamp_broodmother", 3), ("rotfly_swarm", 3), ("blight_leech", 3), ("witherroot_crawler", 3), ("marrow_witch", 3),
                        ("rot_and_ruin", 2), ("gloomcaller", 3), ("black_bile", 3)),
    # Starweald
    "star_pilgrims": deck(("star_touched_acolyte", 3), ("ascetic_pilgrim", 3), ("dawnbell_disciple", 3), ("guiding_star", 2), ("read_the_heavens", 2),
                          ("mirror_sprite", 3), ("constellation_seer", 3), ("starlance", 2), ("moonwell_statue", 2)),
    "mirror_hall": deck(("mirror_pool", 2), ("mirror_sprite", 3), ("mirror_twin", 3), ("mirror_image", 2), ("mirrorblade_monk", 3),
                        ("cloudstep_monk", 3), ("starlance", 3), ("celestial_cartographer", 2), ("night_owl", 2)),
    "sky_monks": deck(("sky_monk", 3), ("palm_strike", 3), ("cloudstep_monk", 3), ("mirrorblade_monk", 2), ("starforged_circlet", 2),
                      ("ascetic_pilgrim", 3), ("guiding_star", 2), ("dawnbell_disciple", 3), ("heavenly_judgment", 2)),
    "astral_guard": deck(("astral_guardian", 2), ("last_astrologer", 2), ("celestial_cartographer", 3), ("starlit_veil", 2), ("heavenly_judgment", 2),
                         ("mirror_sprite", 3), ("constellation_seer", 3), ("moonwell_statue", 3), ("meteor_shower", 1), ("starfall_herald", 1), ("starlance", 2)),
    "falling_stars": deck(("meteor_shower", 2), ("starfall_herald", 2), ("constellation_seer", 3), ("read_the_heavens", 3), ("star_touched_acolyte", 3),
                          ("starlance", 3), ("mirror_image", 2), ("celestial_cartographer", 3), ("last_astrologer", 2)),
    # Iron Dominion
    "vanguard": deck(("shieldwall_recruit", 3), ("sworn_second", 3), ("pikeline_lancer", 3), ("honor_guard", 3), ("volunteers", 2),
                     ("gauntlet_thrown", 2), ("duel_marshal", 3), ("dominion_drummer", 2), ("veterans_honor", 2)),
    "siege_line": deck(("siege_ballista", 3), ("drill_yard", 2), ("shield_brother", 3), ("hold_the_line", 3), ("legion_standard", 2),
                       ("banner_captain", 3), ("legion_quartermaster", 3), ("oathkeeper_knight", 2), ("iron_discipline", 2)),
    "legion_cohort": deck(("dominion_centurion", 3), ("line_captain", 2), ("legion_tribune", 2), ("sound_the_charge", 2), ("banner_captain", 3),
                          ("dominion_drummer", 3), ("honor_guard", 3), ("shieldwall_recruit", 3), ("grand_marshal", 1), ("veterans_honor", 2)),
    "duel_ring": deck(("duel_marshal", 3), ("twin_blade_adept", 3), ("legion_standard", 3), ("gauntlet_thrown", 3), ("duelist", 3),
                      ("pikeline_lancer", 3), ("iron_discipline", 2), ("oathkeeper_knight", 2), ("grand_marshal", 1)),
    "oath_wardens": deck(("oathkeeper_knight", 3), ("shield_brother", 3), ("honor_guard", 3), ("sworn_second", 3), ("legion_tribune", 2),
                         ("hold_the_line", 3), ("legion_quartermaster", 3), ("drill_yard", 2), ("veterans_honor", 2)),
    # Cinderholt
    "kiln_hands": deck(("spark_whelp", 3), ("kiln_guard", 3), ("hammerhand_courier", 3), ("cinder_spirit", 3), ("temper", 2),
                       ("flare_up", 3), ("molten_charger", 3), ("cinder_scholar", 3)),
    "ember_raiders": deck(("cinderfist_raider", 3), ("spark_whelp", 3), ("cinder_spirit", 3), ("emberbrand", 2), ("forked_ember", 3),
                          ("hammerhand_courier", 3), ("molten_charger", 3), ("molten_spill", 2), ("ashen_votary", 2)),
    "anvil_line": deck(("anvilback_guardian", 3), ("kilnmother", 3), ("slag_colossus", 2), ("furnace_golem", 2), ("undying_forge", 2),
                       ("masterwork", 2), ("kiln_guard", 3), ("steelsworn_breaker", 2), ("bank_the_coals", 2), ("temper", 2)),
    "lantern_keepers": deck(("lantern_warden", 3), ("ashen_votary", 3), ("eternal_flamekeeper", 1), ("kindle_the_vault", 2), ("bank_the_coals", 3),
                            ("kiln_guard", 3), ("cinder_scholar", 3), ("tempered_duelist", 2), ("spark_whelp", 3)),
    "forge_titans": deck(("slag_colossus", 2), ("steelsworn_breaker", 3), ("furnace_golem", 3), ("hammerfall", 2), ("masterwork", 2),
                         ("emberbrand", 3), ("tempered_duelist", 3), ("anvilback_guardian", 3), ("molten_spill", 2)),
    # Crimson Reach
    "pit_curs": deck(("pit_cur", 3), ("veincut_initiate", 3), ("bloodmad_thrall", 3), ("open_vein", 3), ("bloodsworn_duelist", 3),
                     ("red_oath", 2), ("thorned_gauntlet", 2), ("lash_matron", 2), ("crimson_frenzy", 2)),
    "blood_sworn": deck(("blood_pledge_squire", 3), ("scabmail_knight", 3), ("marrow_drinker", 3), ("crimson_hemomancer", 3), ("wound_for_wound", 2),
                        ("blood_price", 2), ("bleeding_ring", 2), ("last_stand_berserker", 2), ("veincut_initiate", 3)),
    "grudge_match": deck(("grudgeholder", 3), ("sandpit_veteran", 3), ("bloodsworn_duelist", 3), ("lash_matron", 3), ("gorebull", 2),
                         ("red_tide_warlord", 1), ("crimson_frenzy", 2), ("bleed_them_dry", 2), ("thorned_gauntlet", 2), ("pit_cur", 2)),
    "gloom_reavers": deck(("gloomsworn_reaver", 3), ("last_stand_berserker", 2), ("blood_pledge_squire", 3), ("marrow_drinker", 3), ("bleed_them_dry", 3),
                          ("open_vein", 3), ("bloodmad_thrall", 3), ("red_oath", 3)),
    "red_tide": deck(("red_tide_warlord", 2), ("scarlet_paragon", 1), ("gorebull", 3), ("crimson_hemomancer", 3), ("sandpit_veteran", 3),
                     ("crimson_frenzy", 2), ("blood_price", 2), ("scabmail_knight", 3), ("marrow_drinker", 3), ("wound_for_wound", 2)),
    # Frostmere and Gearhaven (the Nightmare gauntlet)
    "frost_wardens": deck(("rimeling", 3), ("rime_idol", 2), ("frostfang_wolf", 3), ("rime_stalker", 3), ("cairn_keeper", 3),
                          ("frozen_grasp", 2), ("threefold_chill", 2), ("hoarfrost_bulwark", 3), ("avalanche_ram", 2)),
    "gear_lab": deck(("brass_mite", 3), ("clockwork_footman", 3), ("formula_student", 3), ("vat_homunculus", 3), ("gyro_scout", 3),
                     ("chain_spark", 2), ("experimental_serum", 2), ("scrapheap_construct", 2), ("piston_brawler", 2), ("prototype_seven", 1)),
}


# ---------------------------------------------------------------- map pieces
def foe(cards=None, deck_id=None, nexus=8, personality="midrange", powers=(), **extra):
    e = {"nexus": nexus, "powers": [b(p) for p in powers], "personality": personality}
    if cards is not None:
        e["cards"] = list(D[cards])
    else:
        assert b(deck_id) in DECKS, deck_id
        e["deck"] = b(deck_id)
    for k, v in extra.items():
        if k in ("board", "hand"):
            v = [b(x) for x in v]
            for x in v:
                assert x in CARDS, x
        if k == "effect" and v != "none":
            v = b(v)
        e[k] = v
    return e


def node(nid, ntype, name, x, y, nxt, **kw_):
    n = {"id": nid, "type": ntype, "name": name, "x": x, "y": y, "next": list(nxt)}
    n.update(kw_)
    return n


def boon(nxt, y=1):
    return node("boon0", "power", "Starting Boon", 0, y, nxt,
                description="Every journey starts with a gift: choose one of three powers.", reward={"choose": "power"})


def ally(nxt, y=1):
    return node("ally0", "champion", "Sworn Ally", 2, y, nxt,
                description="A champion joins you after your first battle. Their two support cards arrive with an item each.",
                reward={"choose": "champion", "support_items": 1})


def champ_items(nid, name, x, y, nxt, text="A smith who only works on champions: choose an item for one of your champion cards."):
    return node(nid, "item", name, x, y, nxt, description=text, reward={"choose": "item", "target": "champion"})


def midboss(nid, name, x, y, nxt, enemy, text, gold=25):
    return node(nid, "boss", name, x, y, nxt, description=text, enemy=enemy,
                reward={"gold": gold, "choose": "item", "target": "champion", "then": {"choose": "power"}})


def battle(nid, ntype, name, x, y, nxt, enemy, reward, text=""):
    n = node(nid, ntype, name, x, y, nxt, enemy=enemy, reward=reward)
    if text:
        n["description"] = text
    return n


def event(nid, name, x, y, nxt, ev):
    return node(nid, "event", name, x, y, nxt, event=ev)


def ev(text, *options):
    return {"text": text, "options": list(options)}


def opt(label, reward, cost=None):
    o = {"label": label, "reward": reward}
    if cost:
        o["cost"] = cost
    return o


EVENTS = {
    "mushroom_ring": ev("A ring of glowing mushrooms hums under the hedge.",
                        opt("Dance in the ring (lose 2 Nexus health, choose a power)", {"choose": "power"}, {"nexus": 2}),
                        opt("Pick the mushrooms (heal 5)", {"heal": 5}),
                        opt("Walk around it (gain 10 gold)", {"gold": 10})),
    "bottle": ev("A corked bottle bobs against the pier, a map rolled up inside.",
                 opt("Follow the map (pay 15 gold, choose a rare or better power)", {"choose": "power", "min_rarity": "rare"}, {"gold": 15}),
                 opt("Sell the bottle (gain 20 gold)", {"gold": 20}),
                 opt("Keep the cork for luck (+3 max Nexus health)", {"max_nexus": 3})),
    "lanterns": ev("Pale lanterns drift across the bog, calling your name softly.",
                   opt("Follow the lanterns (lose 4 Nexus health, choose a relic)", {"choose": "relic"}, {"nexus": 4}),
                   opt("Light a lantern of your own (pay 20 gold, heal 8)", {"heal": 8}, {"gold": 20}),
                   opt("Look away (gain 10 gold)", {"gold": 10})),
    "orrery": ev("A broken star-orrery still turns in the ruined tower.",
                 opt("Set the rings in order (lose 2 Nexus health, choose an item for a champion)", {"choose": "item", "target": "champion"}, {"nexus": 2}),
                 opt("Read the stars (choose a card)", {"choose": "card"}),
                 opt("Take the brass rings (gain 25 gold)", {"gold": 25})),
    "recruiter": ev("A Dominion recruiter offers a fat purse for your signature.",
                    opt("Sign the contract (lose 3 Nexus health, gain 40 gold)", {"gold": 40}, {"nexus": 3}),
                    opt("Buy a veteran's kit (pay 25 gold, choose an item)", {"choose": "item"}, {"gold": 25}),
                    opt("Tear up the contract (heal 4)", {"heal": 4})),
    "forge": ev("An abandoned forge still glows, and the anvil is warm to the touch.",
                opt("Temper your champion (lose 3 Nexus health, choose an item for a champion)", {"choose": "item", "target": "champion"}, {"nexus": 3}),
                opt("Sell the scrap (gain 20 gold)", {"gold": 20}),
                opt("Warm yourself (heal 6)", {"heal": 6})),
    "pit_wager": ev("The pit boss offers you a wager on your own next fight.",
                    opt("Bet your blood (lose 5 Nexus health, choose an epic or better power)", {"choose": "power", "min_rarity": "epic"}, {"nexus": 5}),
                    opt("Buy the crowd a round (pay 20 gold, +4 max Nexus health)", {"max_nexus": 4}, {"gold": 20}),
                    opt("Walk out (heal 3)", {"heal": 3})),
    "shrine": ev("A cracked shrine hums with old power.",
                 opt("Bleed on the altar (lose 3 Nexus health, choose a power)", {"choose": "power"}, {"nexus": 3}),
                 opt("Leave an offering (pay 20 gold, heal 6)", {"heal": 6}, {"gold": 20}),
                 opt("Search the ruins (gain 15 gold)", {"gold": 15})),
    "crossroads": ev("Nine banners hang at a crossroads, each torn by a different blade.",
                     opt("Take the gold-thread banner (lose 4 Nexus health, choose a relic)", {"choose": "relic"}, {"nexus": 4}),
                     opt("Take the plain banner (+3 max Nexus health)", {"max_nexus": 3}),
                     opt("Burn them all (gain 20 gold)", {"gold": 20})),
}


def card_reward(gold):
    return {"gold": gold, "choose": "card"}


def item_reward(gold):
    return {"gold": gold, "choose": "item"}


def power_reward(gold):
    return {"gold": gold, "choose": "power"}


def relic_reward(gold, min_rarity=""):
    r = {"gold": gold, "choose": "relic"}
    if min_rarity:
        r["min_rarity"] = min_rarity
    return r


# ---------------------------------------------------------------- the adventures
def thornwild():
    """One star: a short, gentle walk for new players."""
    e, el, mid, boss = 6, 7, 7, 11
    return {
        "id": "base:adv_thornwild_ramble", "name": "Thornwild Ramble", "difficulty": 1, "region": "Thornwild",
        "description": "A gentle walk through the hedges to the Bramble Warden's glade. A short road for new travellers.",
        "xp": {"per_win": 40, "completion": 300}, "art": {"motif": "spiral", "hue": 100}, "healer_amount": 10,
        "nodes": [
            boon(["a1"]),
            battle("a1", "encounter", "Hedge Pixies", 1, 1, ["ally0"], foe("hedge_pixies", nexus=e, personality="aggressive"), card_reward(10)),
            ally(["b1", "b2"]),
            champ_items("b1", "Hedge Tinker", 3, 0, ["c1"]),
            event("b2", "Mushroom Ring", 3, 2, ["c1", "c2"], EVENTS["mushroom_ring"]),
            battle("c1", "encounter", "Burrow Squabble", 4, 0, ["mid1"], foe("burrow_squabble", nexus=e), card_reward(15)),
            battle("c2", "encounter", "Moss Trolls", 4, 2, ["mid1"], foe("moss_trolls", nexus=e, personality="defensive"), item_reward(15)),
            midboss("mid1", "The Hedge Witch", 5, 1, ["d1", "d2"], foe(deck_id="starter_maren", nexus=mid, personality="defensive"),
                    "Mid-boss: the witch of the hedges brews for her glade. Beat her for a champion item and a power."),
            node("d1", "shop", "Market Cart", 6, 0, ["e1"], shop={"cards": 4, "powers": 1}),
            battle("d2", "elite", "Antler Guard", 6, 2, ["e1"], foe("antler_guard", nexus=el, powers=["elite_deep_roots"]), power_reward(20)),
            node("e1", "healer", "Spring Meadow", 7, 1, ["f1"], heal=10),
            battle("f1", "boss", "The Bramble Warden", 8, 1, [], foe(deck_id="starter_brisa", nexus=boss, personality="boss",
                                                                     powers=["boss_bramble_warden"]),
                   relic_reward(40), "Boss: shields her weakest friend every round. At half health the shrews come to help."),
        ],
    }


def saltspire():
    """Two stars: smugglers, divers and a secret storm keeper."""
    e, el, mid, boss = 6, 7, 8, 11
    return {
        "id": "base:adv_saltspire_shallows", "name": "Saltspire Shallows", "difficulty": 2, "region": "Saltspire",
        "description": "Chase the smugglers through the harbour to the drowned bell tower. Pickpockets, divers and a hidden storm.",
        "xp": {"per_win": 50, "completion": 400}, "art": {"motif": "wave", "hue": 195},
        "nodes": [
            boon(["a1", "a2"]),
            battle("a1", "encounter", "Dockside Pickpockets", 1, 0, ["ally0"], foe("dockside_pickpockets", nexus=e, personality="aggressive"), card_reward(10)),
            battle("a2", "encounter", "Gull Thieves", 1, 2, ["ally0"], foe("gull_thieves", nexus=e), card_reward(10)),
            ally(["b1", "b2"]),
            champ_items("b1", "Shipwright's Yard", 3, 0, ["c1", "c2"], "A shipwright who fits champions like ships: choose an item for one of your champion cards."),
            event("b2", "Message in a Bottle", 3, 2, ["c2"], EVENTS["bottle"]),
            battle("c1", "encounter", "Smugglers' Cove", 4, 0, ["d1"], foe("smugglers_cove", nexus=e, board=["smugglers_cove"]), card_reward(15),
                   "The smugglers start with their cove already built."),
            battle("c2", "elite", "Fog Raiders", 4, 2, ["d1"], foe("fog_raiders", nexus=el, personality="aggressive"), power_reward(25)),
            node("d1", "shop", "Pearl Market", 5, 1, ["mid1"], shop={"cards": 3, "powers": 1}),
            midboss("mid1", "The Harbourmaster", 6, 1, ["e1", "e2", "e3"], foe(deck_id="starter_anselm", nexus=mid),
                    "Mid-boss: nobody leaves the harbour without his signature. Beat him for a champion item and a power."),
            node("e1", "healer", "Lighthouse Rest", 7, 0, ["f1", "f2"], heal=8),
            battle("e2", "encounter", "Deep Divers", 7, 1, ["f1", "f2"], foe("deep_divers", nexus=e, personality="defensive"), item_reward(20)),
            node("e3", "treasure", "Wreck Hoard", 7, 2, ["f2"]),
            battle("f1", "elite", "Corsair Deck", 8, 0, ["g1"], foe("corsair_deck", nexus=el, personality="aggressive", powers=["elite_bloodthirst"]), relic_reward(30)),
            battle("f2", "encounter", "Tide Wardens", 8, 2, ["g1"], foe("gull_thieves", nexus=e, personality="control"), card_reward(20)),
            node("g1", "healer", "Bell Tower Stair", 9, 1, ["h1", "s1"], heal=10),
            battle("h1", "boss", "The Drowned Bell", 10, 1, [], foe(deck_id="starter_oswin", nexus=boss, personality="boss", powers=["boss_drowned_bell"]),
                   relic_reward(50), "Boss: from round 3 the bell lifts his weakest sailor each round. At half health a Barnacle Brute climbs out of the tide."),
            node("s1", "boss", "The Storm Lantern", 10, 2, [], secret={"elites": 2},
                 enemy=foe(deck_id="starter_hesper", nexus=boss + 3, personality="aggressive", powers=["boss_storm_lantern"]),
                 reward=relic_reward(80, "epic"),
                 description="Secret boss: only travellers who beat both elites see the lighthouse burn. Lightning strikes every round."),
        ],
    }


def hollowfen(nightmare=False):
    """Three stars (and its Nightmare at seven): lanterns, hounds and the moor shepherd."""
    e, el, mid, boss = 7, 8, 9, 14
    adv = {
        "id": "base:adv_hollowfen_vigil", "name": "Hollowfen Vigil", "difficulty": 3, "region": "Hollowfen",
        "description": "Keep watch across the haunted fen until the Moor Shepherd drives his nightmares out of the mist.",
        "xp": {"per_win": 60, "completion": 500}, "art": {"motif": "lantern", "hue": 150}, "unlock": {"adventures_won": 1},
        "nodes": [
            boon(["a1"]),
            battle("a1", "encounter", "Bog Lights", 1, 1, ["ally0"], foe("bog_lights", nexus=e), card_reward(12)),
            ally(["b1", "b2"]),
            battle("b1", "encounter", "Rot Hounds", 3, 0, ["c1"], foe("rot_hounds", nexus=e, personality="aggressive"), card_reward(15)),
            event("b2", "Lantern Procession", 3, 2, ["c1", "c2"], EVENTS["lanterns"]),
            champ_items("c1", "Gravedigger's Hut", 4, 0, ["d1"], "The gravedigger sells what the dead left behind: choose an item for one of your champion cards."),
            battle("c2", "elite", "Charnel Diggers", 4, 2, ["d1"], foe("charnel_diggers", nexus=el, board=["charnel_pit"], powers=["elite_ember_heart"]),
                   power_reward(25), "The diggers start with their pit already open."),
            midboss("d1", "The Lantern Widow", 5, 1, ["e1", "e2"], foe(deck_id="starter_rosalind", nexus=mid, personality="control"),
                    "Mid-boss: she sings for the living and the dead alike. Beat her for a champion item and a power."),
            node("e1", "shop", "Peddler's Punt", 6, 0, ["f1", "f2"], shop={"cards": 3, "powers": 1}),
            battle("e2", "encounter", "Marsh Brood", 6, 2, ["f2"], foe("marsh_brood", nexus=e), item_reward(20)),
            node("f1", "healer", "Hermit's Fire", 7, 0, ["g1"], heal=8),
            battle("f2", "elite", "The Drowned Court", 7, 2, ["g1"], foe("drowned_court", nexus=el, personality="control", powers=["power_thick_hide"]), relic_reward(30)),
            node("g1", "removal", "Bog Burial", 8, 1, ["h1"], description="Sink the cards you no longer want into the bog."),
            battle("h1", "boss", "The Moor Shepherd", 9, 1, [], foe(deck_id="starter_mordaunt", nexus=boss, personality="boss", powers=["boss_moor_shepherd"]),
                   relic_reward(60), "Boss: a Spectral Hound joins his herd every round. At half health every nightmare turns Fearsome."),
        ],
    }
    if nightmare:
        adv = copy.deepcopy(adv)
        adv.update({
            "id": "base:adv_nightmare_hollowfen", "name": "Nightmare: Hollowfen Vigil", "difficulty": 7, "nightmare": True,
            "description": "The fen never sleeps now. Every enemy is stronger, and the shepherd's herd is endless.",
            "xp": {"per_win": 100, "completion": 950}, "art": {"motif": "skull", "hue": 150},
            "unlock": {"completed": ["base:adv_hollowfen_vigil"], "adventures_won": 3},
            "mutators": {"enemy_powers": ["base:nightmare_vigor", "base:nightmare_dread"], "enemy_nexus": 4},
            "enemy_scaling": NIGHTMARE_SCALING,
        })
        for n in adv["nodes"]:
            if n["id"] == "h1":
                n["enemy"]["gems"] = 3
                n["enemy"]["powers"].append("base:power_thick_hide")
                n["description"] = "Boss: starts with 3 mana gems and a thick hide. A Spectral Hound joins his herd every round; at half health every nightmare turns Fearsome."
            if n["id"] == "f2":
                n["enemy"]["powers"] = ["base:power_thick_hide", "base:elite_shield_wall"]
    return adv


def starweald():
    """Four stars: pilgrims, mirrors and a reader of the stars."""
    e, el, mid, boss = 8, 9, 10, 16
    return {
        "id": "base:adv_starweald_observatory", "name": "Starweald Observatory", "difficulty": 4, "region": "Starweald",
        "description": "Climb the mirrored towers to the observatory where the Star Reader sees every move before you make it.",
        "xp": {"per_win": 70, "completion": 600}, "art": {"motif": "moon", "hue": 235}, "unlock": {"adventures_won": 2},
        "nodes": [
            boon(["a1", "a2"]),
            battle("a1", "encounter", "Star Pilgrims", 1, 0, ["ally0"], foe("star_pilgrims", nexus=e), card_reward(12)),
            battle("a2", "encounter", "Sky Monks", 1, 2, ["ally0"], foe("sky_monks", nexus=e, personality="aggressive"), card_reward(12)),
            ally(["b1"]),
            event("b1", "Broken Orrery", 3, 1, ["c1", "c2"], EVENTS["orrery"]),
            battle("c1", "encounter", "Hall of Mirrors", 4, 0, ["mid1"], foe("mirror_hall", nexus=e, board=["mirror_pool"]), item_reward(15),
                   "The hall's mirror pool is already full."),
            champ_items("c2", "Lens Grinder", 4, 2, ["mid1"], "A lens grinder who polishes champions' gear: choose an item for one of your champion cards."),
            midboss("mid1", "The Glass Adept", 5, 1, ["d1", "d2"], foe(deck_id="starter_caius", nexus=mid, personality="combo", powers=["boss_glass_adept"]),
                    "Mid-boss: his first ally each round is shielded by glass. Beat him for a champion item and a power."),
            node("d1", "shop", "Astrolabe Stall", 6, 0, ["e1", "e2"], shop={"cards": 4, "powers": 1}),
            battle("d2", "elite", "Astral Guard", 6, 2, ["e2"], foe("astral_guard", nexus=el, personality="defensive", powers=["elite_star_ward"]), power_reward(30)),
            node("e1", "healer", "Moonwell", 7, 0, ["f1"], heal=10),
            battle("e2", "encounter", "Star Pilgrims' Return", 7, 2, ["f1"], foe("star_pilgrims", nexus=e + 1, personality="control"), card_reward(20)),
            battle("f1", "elite", "Falling Stars", 8, 1, ["g1"], foe("falling_stars", nexus=el, personality="control", gems=3), relic_reward(35),
                   "The astrologers start with 3 mana gems."),
            node("g1", "healer", "Observatory Steps", 9, 1, ["h1"], heal=12),
            battle("h1", "boss", "The Star Reader", 10, 1, [], foe(deck_id="starter_ilse", nexus=boss, personality="boss", powers=["boss_star_reader"]),
                   relic_reward(70), "Boss: from round 3 her strongest ally is shielded by Barrier. At half health a cartographer arrives and her allies gain SpellShield."),
        ],
    }


def iron_march():
    """Five stars: a war march with two mid-bosses."""
    e, el, mid, boss = 9, 10, 11, 18
    return {
        "id": "base:adv_iron_march", "name": "The Iron March", "difficulty": 5, "region": "Iron Dominion",
        "description": "Break the Dominion's march on the border forts. Two war leaders and the Iron Chancellor stand in the way.",
        "xp": {"per_win": 80, "completion": 700}, "art": {"motif": "banner", "hue": 40}, "unlock": {"adventures_won": 3},
        "nodes": [
            boon(["a1"]),
            battle("a1", "encounter", "Vanguard", 1, 1, ["ally0"], foe("vanguard", nexus=e, personality="aggressive"), card_reward(12)),
            ally(["b1", "b2"]),
            battle("b1", "encounter", "Siege Line", 3, 0, ["c1"], foe("siege_line", nexus=e, personality="defensive", board=["siege_ballista"]), card_reward(15),
                   "A ballista is already in place."),
            event("b2", "Recruiter's Tent", 3, 2, ["c1"], EVENTS["recruiter"]),
            midboss("c1", "The Legion Prefect", 4, 1, ["d1", "d2"], foe(deck_id="starter_sorvane", nexus=mid - 1, powers=["boss_legion_prefect"]),
                    "Mid-boss: from round 4 her legion grows tougher every round. Beat her for a champion item and a power.", gold=30),
            node("d1", "shop", "Sutler's Wagon", 5, 0, ["e1", "e2"], shop={"cards": 4, "powers": 1}),
            champ_items("d2", "Camp Armourer", 5, 2, ["e1", "e2"]),
            battle("e1", "elite", "Legion Cohort", 6, 0, ["f1"], foe("legion_cohort", nexus=el, powers=["elite_shield_wall"]), power_reward(30)),
            battle("e2", "encounter", "Duel Ring", 6, 2, ["f1"], foe("duel_ring", nexus=e, personality="aggressive"), item_reward(20)),
            node("f1", "healer", "Field Surgeon", 7, 1, ["g1"], heal=12),
            midboss("g1", "The Oath Marshal", 8, 1, ["h1", "h2"], foe(deck_id="starter_varek", nexus=mid + 1, personality="aggressive", powers=["boss_gatekeeper"]),
                    "Mid-boss: a duelist who wears down your Nexus every round. Beat him for a champion item and a power.", gold=40),
            node("h1", "upgrade", "Quartermaster", 9, 0, ["i1"], description="Upgrade a card in your deck."),
            battle("h2", "elite", "Oath Wardens", 9, 2, ["i1"], foe("oath_wardens", nexus=el, personality="defensive", powers=["power_thick_hide"]), relic_reward(35)),
            node("i1", "shop", "Fort Store", 10, 1, ["j1"], shop={"cards": 3, "powers": 2}),
            node("j1", "healer", "Last Watchfire", 11, 1, ["k1"], heal=15),
            battle("k1", "boss", "The Iron Chancellor", 12, 1, [], foe(deck_id="starter_tova", nexus=boss - 2, personality="boss", powers=["boss_iron_chancellor"]),
                   relic_reward(90), "Final boss: from round 3 a recruit joins the line every round. At half health she rallies the whole army for a second charge."),
        ],
    }


def deep_forge():
    """Six stars: furnaces, titans and a secret flame."""
    e, el, mid, boss = 9, 11, 12, 19
    return {
        "id": "base:adv_deep_forge", "name": "The Deep Forge", "difficulty": 6, "region": "Cinderholt",
        "description": "Descend into Cinderholt's oldest forge, where the Forge Sovereign arms every soldier she meets.",
        "xp": {"per_win": 90, "completion": 800}, "art": {"motif": "anvil", "hue": 25}, "unlock": {"adventures_won": 4},
        "nodes": [
            boon(["a1", "a2"]),
            battle("a1", "encounter", "Kiln Hands", 1, 0, ["ally0"], foe("kiln_hands", nexus=e), card_reward(12)),
            battle("a2", "encounter", "Ember Raiders", 1, 2, ["ally0"], foe("ember_raiders", nexus=e, personality="aggressive"), card_reward(12)),
            ally(["b1", "b2"]),
            event("b1", "Cold Anvil", 3, 0, ["c1"], EVENTS["forge"]),
            battle("b2", "encounter", "Lantern Keepers", 3, 2, ["c1", "c2"], foe("lantern_keepers", nexus=e, personality="defensive"), item_reward(15)),
            champ_items("c1", "Master Smith", 4, 0, ["mid1"]),
            battle("c2", "elite", "Anvil Line", 4, 2, ["mid1"], foe("anvil_line", nexus=el, personality="defensive", board=["undying_forge"], powers=["elite_shield_wall"]),
                   power_reward(30), "Their forge already burns."),
            midboss("mid1", "The Kiln Scholar", 5, 1, ["d1", "d2", "d3"], foe(deck_id="starter_vesna", nexus=mid, personality="combo", powers=["boss_gatekeeper"]),
                    "Mid-boss: she studies what burns, and burns your Nexus every round. Beat her for a champion item and a power.", gold=35),
            node("d1", "shop", "Slag Market", 6, 0, ["e1"], shop={"cards": 4, "powers": 1}),
            battle("d2", "encounter", "Ember Raiders' Return", 6, 1, ["e1", "e2"], foe("ember_raiders", nexus=e + 1, personality="aggressive", gems=2), card_reward(20)),
            node("d3", "relic", "Molten Reliquary", 6, 2, ["e2"]),
            node("e1", "healer", "Cooling Pools", 7, 0, ["f1"], heal=12),
            battle("e2", "elite", "Forge Titans", 7, 2, ["f1"], foe("forge_titans", nexus=el, powers=["elite_ember_heart"]), relic_reward(40)),
            node("f1", "healer", "Furnace Gate", 8, 1, ["g1", "s1"], heal=12),
            battle("g1", "boss", "The Forge Sovereign", 9, 1, [], foe(deck_id="starter_hessa", nexus=boss, personality="equipment", powers=["boss_forge_sovereign"], gems=2),
                   relic_reward(100), "Boss: from round 3 every equipped ally grows each round. At half health a Slag Colossus walks out of the furnace."),
            node("s1", "boss", "The Unquenched Flame", 9, 2, [], secret={"elites": 2},
                 enemy=foe(deck_id="starter_sefa", nexus=boss + 3, personality="boss", powers=["boss_unquenched"], gems=3),
                 reward=relic_reward(130, "epic"),
                 description="Secret boss: only travellers who beat both elites reach the flame that never goes out. She calls her fallen back every round."),
        ],
    }


def blood_pits():
    """Seven stars: the bloodiest arena in the Crimson Reach."""
    e, el, mid, boss = 10, 11, 12, 20
    return {
        "id": "base:adv_blood_pits", "name": "The Blood Pits", "difficulty": 7, "region": "Crimson Reach",
        "description": "Fight your way up the arena ladder of the Crimson Reach. Two pit lords, then the Crimson Champion.",
        "xp": {"per_win": 100, "completion": 900}, "art": {"motif": "claw", "hue": 0}, "unlock": {"adventures_won": 5},
        "nodes": [
            boon(["a1"]),
            battle("a1", "encounter", "Pit Curs", 1, 1, ["ally0"], foe("pit_curs", nexus=e, personality="aggressive"), card_reward(15)),
            ally(["b1", "b2"]),
            battle("b1", "encounter", "Blood-Sworn", 3, 0, ["c1"], foe("blood_sworn", nexus=e), card_reward(15)),
            event("b2", "The Pit Boss's Wager", 3, 2, ["c1"], EVENTS["pit_wager"]),
            midboss("c1", "The Pit Matron", 4, 1, ["d1", "d2"], foe(deck_id="starter_veyra", nexus=mid, personality="aggressive"),
                    "Mid-boss: she bleeds her own fighters to make them stronger. Beat her for a champion item and a power.", gold=35),
            champ_items("d1", "Arena Armoury", 5, 0, ["e1", "e2"]),
            battle("d2", "elite", "Grudge Match", 5, 2, ["e2"], foe("grudge_match", nexus=el, personality="aggressive", powers=["elite_bloodthirst"]), power_reward(35)),
            node("e1", "shop", "Bookmaker's Booth", 6, 0, ["f1"], shop={"cards": 4, "powers": 2}),
            battle("e2", "encounter", "Gloom Reavers", 6, 2, ["f1"], foe("gloom_reavers", nexus=e), item_reward(25)),
            node("f1", "healer", "Pit Surgeon", 7, 1, ["g1"], heal=12),
            midboss("g1", "The Ash Ferryman", 8, 1, ["h1", "h2"], foe(deck_id="starter_aldous", nexus=mid + 1, personality="control", powers=["boss_ash_ferryman"]),
                    "Mid-boss: every round he takes his fee from your Nexus. Beat him for a champion item and a power.", gold=45),
            battle("h1", "elite", "The Red Tide", 9, 0, ["i1"], foe("red_tide", nexus=el + 1, powers=["power_thick_hide"]), relic_reward(45)),
            node("h2", "treasure", "Champion's Purse", 9, 2, ["i1"]),
            node("i1", "healer", "Last Bandage", 10, 1, ["j1"], heal=15),
            battle("j1", "boss", "The Crimson Champion", 11, 1, [], foe(deck_id="starter_kael", nexus=boss, personality="boss", powers=["boss_crimson_champion"], gems=4),
                   relic_reward(110), "Final boss: every unit that hits your Nexus grows. At half health the whole pit drinks deep."),
        ],
    }


def gauntlet():
    """Nightmare, nine stars: one fight from every region."""
    e, el, mid, boss = 10, 11, 12, 20
    return {
        "id": "base:adv_nightmare_gauntlet", "name": "Nightmare: The Ninefold Gauntlet", "difficulty": 9, "nightmare": True,
        "region": "Starweald",
        "description": "Nine regions, nine banners, one road. Every enemy is stronger, and the Masked Herald learns a new trick every three rounds.",
        "xp": {"per_win": 120, "completion": 1250}, "art": {"motif": "crown", "hue": 280},
        "unlock": {"completed": ["base:adv_blood_pits"], "adventures_won": 5},
        "mutators": {"enemy_powers": ["base:nightmare_vigor", "base:nightmare_dread"], "enemy_nexus": 4,
                     "enemy_items": [{"card": "base:shieldwall_recruit", "item": "base:item_whetstone"}]},
        "enemy_scaling": NIGHTMARE_SCALING,
        "nodes": [
            boon(["a1", "a2"]),
            battle("a1", "encounter", "Thornwild Banner", 1, 0, ["ally0"], foe("antler_guard", nexus=e), card_reward(15)),
            battle("a2", "encounter", "Saltspire Banner", 1, 2, ["ally0"], foe("corsair_deck", nexus=e, personality="aggressive"), card_reward(15)),
            ally(["b1", "b2"]),
            battle("b1", "encounter", "Frostmere Banner", 3, 0, ["c1"], foe("frost_wardens", nexus=e, personality="defensive"), card_reward(15)),
            champ_items("b2", "Banner-Smith", 3, 2, ["c1"]),
            midboss("c1", "The Pass Warden", 4, 1, ["d1", "d2"], foe(deck_id="starter_garrow", nexus=mid, personality="defensive", powers=["boss_pass_warden"]),
                    "Mid-boss: the last guard of the high pass. Beat him for a champion item and a power.", gold=35),
            battle("d1", "encounter", "Gearhaven Banner", 5, 0, ["e1"], foe("gear_lab", nexus=e), item_reward(20)),
            battle("d2", "elite", "Hollowfen Banner", 5, 2, ["e1", "e2"], foe("drowned_court", nexus=el, personality="control", powers=["elite_ember_heart"]), power_reward(35)),
            node("e1", "shop", "Crossroads Fair", 6, 0, ["f1"], shop={"cards": 4, "powers": 2}),
            event("e2", "Nine Banners", 6, 2, ["f1"], EVENTS["crossroads"]),
            midboss("f1", "The Loom Mother", 7, 1, ["g1", "g2"], foe(deck_id="starter_liesl", nexus=mid + 1, personality="combo", powers=["boss_loom_mother"]),
                    "Mid-boss: her loom weaves new soldiers from round 4. Beat her for a champion item and a power.", gold=45),
            battle("g1", "elite", "Iron Dominion Banner", 8, 0, ["h1"], foe("legion_cohort", nexus=el, powers=["elite_shield_wall"]), relic_reward(45)),
            battle("g2", "encounter", "Cinderholt Banner", 8, 2, ["h1"], foe("forge_titans", nexus=e + 1), card_reward(25)),
            node("h1", "healer", "Herald's Well", 9, 1, ["i1", "i2"], heal=15),
            battle("i1", "elite", "Crimson Reach Banner", 10, 0, ["j1"], foe("red_tide", nexus=el + 1, powers=["elite_bloodthirst"]), relic_reward(50)),
            node("i2", "healer", "Quiet Chapel", 10, 2, ["j1"], heal=10),
            battle("j1", "boss", "The Masked Herald", 11, 1, [], foe(deck_id="starter_oren", nexus=boss, personality="boss", powers=["boss_ninefold_herald"], gems=4),
                   relic_reward(150, "epic"), "Final boss: takes a new power at rounds 3, 6 and 9. At half health a Glacier Matriarch answers his call."),
        ],
    }


NIGHTMARE_SCALING = {"stats_from_powers": {"start": 3.5, "per": 4, "max": 1.1, "stats": 0.9, "effects": 0.45, "gems": 2}}

# Painted region background used for each adventure's tile picture, and the crop (left, top as fractions of the
# free space) and grading that make the tile its own.
TILES = {
    "base:adv_thornwild_ramble": ("thornwild", (0.2, 0.3), {}),
    "base:adv_saltspire_shallows": ("saltspire", (0.75, 0.4), {}),
    "base:adv_hollowfen_vigil": ("hollowfen", (0.3, 0.5), {}),
    "base:adv_nightmare_hollowfen": ("hollowfen", (0.85, 0.2), {"nightmare": True}),
    "base:adv_starweald_observatory": ("starweald", (0.5, 0.2), {}),
    "base:adv_iron_march": ("iron_dominion", (0.35, 0.45), {}),
    "base:adv_deep_forge": ("cinderholt", (0.6, 0.6), {}),
    "base:adv_blood_pits": ("crimson_reach", (0.25, 0.5), {}),
    "base:adv_nightmare_gauntlet": ("nightmare", (0.55, 0.35), {"nightmare": True}),
}


def make_tiles():
    from PIL import Image, ImageEnhance
    out_dir = os.path.join(ROOT, "art", "adventures")
    for adv_id, (bg, (fx_, fy), opts) in TILES.items():
        src = Image.open(os.path.join(ROOT, "art", "backgrounds", bg + ".jpg")).convert("RGB")
        w, h = src.size
        cw, ch = int(h * 0.82 * 1152 / 896), int(h * 0.82)   # same shape as the other adventure tiles
        left, top = int((w - cw) * fx_), int((h - ch) * fy)
        img = src.crop((left, top, left + cw, top + ch)).resize((1152, 896), Image.LANCZOS)
        if opts.get("nightmare"):
            img = ImageEnhance.Color(img).enhance(0.55)
            red = Image.new("RGB", img.size, (120, 10, 30))
            img = Image.blend(img, red, 0.22)
            img = ImageEnhance.Contrast(img).enhance(1.15)
        img.save(os.path.join(out_dir, adv_id.replace(":", "--") + ".jpg"), quality=82, optimize=True)


def finish(adv, template):
    """Fill the fields every base adventure shares from an existing one (champions, pools, prices, weights)."""
    out = {}
    for k in ("id", "name", "difficulty", "region", "description", "nightmare"):
        if k in adv:
            out[k] = adv[k]
    out["any_champion"] = True
    out["champions"] = list(template["champions"])
    out["start"] = {"nexus": 20, "gold": 0, "nodes": ["boon0"]}
    out["healer_amount"] = adv.get("healer_amount", template["healer_amount"])
    out["prices"] = dict(template["prices"])
    out["power_weights"] = dict(template["power_weights"])
    out["pools"] = copy.deepcopy(template["pools"])
    for k in ("unlock", "mutators", "enemy_scaling", "xp", "art", "nodes"):
        if k in adv:
            out[k] = adv[k]
    return out


ECONOMY = {   # completion rewards, between the older adventures of the same star rating
    "base:adv_thornwild_ramble": {"win": {"fragments": 20, "gemstones": 30, "stardust": 50, "star_crystals": 1}, "loss": {"fragments": 3, "gemstones": 6}},
    "base:adv_saltspire_shallows": {"win": {"fragments": 22, "gemstones": 36, "stardust": 60}, "loss": {"fragments": 3, "gemstones": 7}},
    "base:adv_hollowfen_vigil": {"win": {"fragments": 25, "gemstones": 45, "stardust": 75, "star_crystals": 1}, "loss": {"fragments": 3, "gemstones": 9}},
    "base:adv_starweald_observatory": {"win": {"fragments": 30, "gemstones": 60, "stardust": 100, "star_crystals": 1}, "loss": {"fragments": 4, "gemstones": 12}},
    "base:adv_iron_march": {"win": {"fragments": 35, "gemstones": 75, "stardust": 125, "star_crystals": 1}, "loss": {"fragments": 5, "gemstones": 15}},
    "base:adv_deep_forge": {"win": {"fragments": 40, "gemstones": 90, "stardust": 150, "star_crystals": 1}, "loss": {"fragments": 6, "gemstones": 18}},
    "base:adv_blood_pits": {"win": {"fragments": 45, "gemstones": 105, "stardust": 175, "star_crystals": 2}, "loss": {"fragments": 7, "gemstones": 21}},
    "base:adv_nightmare_hollowfen": {"win": {"fragments": 48, "gemstones": 110, "stardust": 190, "star_crystals": 2, "nova_crystals": 1}, "loss": {"fragments": 8, "gemstones": 22}},
    "base:adv_nightmare_gauntlet": {"win": {"fragments": 55, "gemstones": 135, "stardust": 225, "star_crystals": 2, "nova_crystals": 1}, "loss": {"fragments": 9, "gemstones": 27}},
}


def write(path, kind, entries):
    with open(path, "w", encoding="utf-8") as fh:
        json.dump({"schema_version": 1, kind: entries}, fh, indent=2, ensure_ascii=False)
        fh.write("\n")


def main():
    with open(os.path.join(BASE, "adventures.json"), encoding="utf-8") as fh:
        template = {a["id"]: a for a in json.load(fh)["adventures"]}["base:adv_frostmere"]
    advs = [finish(a, template) for a in (thornwild(), saltspire(), hollowfen(), starweald(), iron_march(), deep_forge(),
                                          blood_pits(), hollowfen(nightmare=True), gauntlet())]
    os.makedirs(os.path.join(BASE, "adventures"), exist_ok=True)
    write(os.path.join(BASE, "adventures", "adventures_batch3.json"), "adventures", advs)
    write(os.path.join(BASE, "powers", "encounters_batch3.json"), "powers", BOSS_POWERS + ELITE_POWERS)
    write(os.path.join(BASE, "powers", "node_effects2.json"), "powers", NODE_EFFECTS)
    eco_path = os.path.join(BASE, "economy.json")
    with open(eco_path, encoding="utf-8") as fh:
        text = fh.read()
    eco = json.loads(text)
    for e in eco["economy"]:
        if "adventure_rewards" in e:
            for k, v in ECONOMY.items():
                e["adventure_rewards"].setdefault(k, v)
    with open(eco_path, "w", encoding="utf-8") as fh:
        json.dump(eco, fh, indent=2, ensure_ascii=False)
        fh.write("\n")
    make_tiles()
    print("adventures:", len(advs), "boss/elite powers:", len(BOSS_POWERS) + len(ELITE_POWERS), "node effects:", len(NODE_EFFECTS))


if __name__ == "__main__":
    main()
