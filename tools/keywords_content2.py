"""Keywords content batch 2: base cards and universal relics for the batch 2 keywords (see EFFECT_ENGINE.md
"Keywords batch 2"). Two or more units per keyword, a few spells that hand keywords out, and six relics.
Designed fresh: original names, numbers, text and looks; no card is a port of any existing game's card.
Everything goes in base (content/base/<kind>/keywords_content2.json) and every adventure's card and relic pools.
Kept as a reference; the JSON wins after tuning (delete the fragment files and re-run to rebuild)."""
import json
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from roster_batch5 import unit, spell, ab, perm, temp, art  # noqa: E402
from keywords_content1 import relic, stacks, create, write_fragment  # noqa: E402

B = "content/base/"
FRAGMENT = "keywords_content2.json"


def grant(target, kw, duration="permanent"):
    return {"op": "grant_keyword", "target": target, "keyword": kw, "duration": duration}


CARDS = [
    # Herald: tutors your champion when summoned
    art(unit("road_crier", "Road Crier", 2, 2, 1, "Herald.", kw=["herald"]), "banner", 40),
    art(unit("gate_trumpeter", "Gate Trumpeter", 4, 3, 3, "Herald. Warcry.", kw=["herald", "warcry"]), "banner", 45),
    art(spell("heralds_summons", "Herald's Summons", 3, "burst", "Draw a champion from your deck, then draw 1.",
              [{"op": "draw", "amount": 1, "champion": True}, {"op": "draw", "amount": 1}]), "banner", 50),
    # Echo of Legend: grows when your champion levels up
    art(unit("saga_singer", "Saga Singer", 2, 1, 3, "Echo of Legend.", kw=["echo_of_legend"]), "moon", 48),
    art(unit("chronicle_warden", "Chronicle Warden", 5, 4, 5, "Tough. Echo of Legend.", kw=["tough", "echo_of_legend"]), "eye", 52),
    # Mantle: takes up a fallen champion's keywords
    art(unit("heir_of_the_fallen", "Heir of the Fallen", 3, 2, 3, "Mantle.", kw=["mantle"]), "banner", 210),
    art(unit("last_standard", "Last Standard-Bearer", 5, 3, 5, "Challenger. Mantle.", kw=["challenger", "mantle"]), "banner", 215),
    # Warcry: pumps when a champion attacks
    art(unit("war_drummer", "War Drummer", 1, 1, 2, "Warcry.", kw=["warcry"]), "banner", 15),
    art(unit("howling_vanguard", "Howling Vanguard", 3, 3, 2, "Quick Attack. Warcry.", kw=["quick_attack", "warcry"]), "claw", 20),
    # Martyr: dies to make your champions bigger
    art(unit("votive_acolyte", "Votive Acolyte", 1, 1, 1, "Martyr.", kw=["martyr"]), "lantern", 35),
    art(unit("ashen_sworn", "Ashen Sworn", 3, 2, 3, "Challenger. Martyr.", kw=["challenger", "martyr"]), "lantern", 30),
    # Inspire: buffs your champions when summoned
    art(unit("hope_torchbearer", "Hope Torchbearer", 2, 2, 2, "Inspire.", kw=["inspire"]), "flame", 42),
    art(unit("rally_captain", "Rally Captain", 4, 3, 4, "Inspire. When summoned, grant your other allies +1|+0 this round.",
             kw=["inspire"], abilities=[ab("on_summon", [temp("other_allies", 1, 0)])]), "banner", 38),
    # Ascendant: scales with champion level-ups this battle
    art(unit("starlit_witness", "Starlit Witness", 3, 1, 2, "Ascendant.", kw=["ascendant"]), "sun", 230),
    art(unit("dawn_choir", "Dawn Choir", 6, 3, 5, "Spellshield. Ascendant.", kw=["spellshield", "ascendant"]), "sun", 50),
    # Afterimage: comes back once as an Ephemeral copy
    art(unit("mirror_dancer", "Mirror Dancer", 2, 2, 1, "Afterimage.", kw=["afterimage"]), "mirror", 260),
    art(unit("phantom_lancer", "Phantom Lancer", 4, 3, 3, "Quick Attack. Afterimage.", kw=["quick_attack", "afterimage"]), "blade", 250),
    art(spell("fading_double", "Fading Double", 3, "fast", "Grant an ally Afterimage and +1|+1.",
              [grant("chosen", "afterimage"), perm("chosen", 1, 1)], "ally_unit"), "mirror", 255),
    # Brimming: big hand, big power
    art(unit("pocket_sage", "Pocket Sage", 2, 1, 3, "Brimming.", kw=["brimming"]), "eye", 60),
    art(unit("bookwyrm", "Bookwyrm", 5, 2, 6, "Tough. Brimming. When summoned, draw 1.", kw=["tough", "brimming"],
             abilities=[ab("on_summon", [{"op": "draw", "amount": 1}])]), "maw", 65),
    # Undertow: blocks smaller attackers back into the hand
    art(unit("tide_warden", "Tide Warden", 3, 3, 4, "Undertow.", kw=["undertow"]), "wave", 195),
    art(unit("riptide_colossus", "Riptide Colossus", 7, 6, 7, "Undertow. Tough.", kw=["undertow", "tough"]), "wave", 200),
    # Grudge: grows as allies fall
    art(unit("grieving_blade", "Grieving Blade", 2, 1, 3, "Grudge.", kw=["grudge"]), "blade", 0),
    art(unit("vengeful_ironclad", "Vengeful Ironclad", 4, 2, 5, "Tough. Grudge.", kw=["tough", "grudge"]), "crown", 5),
    # Momentum: +1|+0 for good every attack
    art(unit("charging_boar", "Charging Boar", 2, 1, 3, "Momentum.", kw=["momentum"]), "horns", 28),
    art(unit("avalanche_rider", "Avalanche Rider", 5, 3, 5, "Overwhelm. Momentum.", kw=["overwhelm", "momentum"]), "horns", 190),
    # Thorns N (stacking)
    art(unit("bramble_hog", "Bramble Hog", 1, 0, 3, "Thorns 1.", kw=["thorns"]), "spiral", 95),
    art(unit("thornback_brute", "Thornback Brute", 4, 3, 5, "Thorns 2.", kw=["thorns"], stacks={"thorns": 2}), "spiral", 100),
    art(spell("briar_coat", "Briar Coat", 1, "burst", "Grant an ally Thorns 2.", [stacks("chosen", "thorns", 2)], "ally_unit"), "spiral", 105),
    # Scavenger: feeds on enemy deaths
    art(unit("carrion_crow", "Carrion Crow", 2, 1, 2, "Elusive. Scavenger.", kw=["elusive", "scavenger"]), "claw", 280),
    art(unit("bone_picker", "Bone Picker", 4, 3, 4, "Scavenger.", kw=["scavenger"]), "skull", 285),
    # Omen: Foresee 2 when summoned
    art(unit("smoke_reader", "Smoke Reader", 2, 2, 2, "Omen.", kw=["omen"]), "eye", 270),
    art(unit("star_chart_sibyl", "Star-Chart Sibyl", 4, 3, 4, "Omen. Spellbound.", kw=["omen", "spellbound"]), "eye", 240),
    # Spellbound: +1|+0 this round per spell you cast
    art(unit("runeblade_novice", "Runeblade Novice", 2, 2, 2, "Spellbound.", kw=["spellbound"]), "spiral", 220),
    art(unit("glyph_knight", "Glyph Knight", 4, 3, 4, "Spellbound. When summoned, create a Spark in hand.",
             kw=["spellbound"], abilities=[ab("on_summon", [create("base:spark")])]), "spiral", 225),
]

CHAMP_ATTACKS = [{"type": "event_unit_is_champion"}]
RELICS = [
    relic("relic_heralds_horn", "Herald's Horn", "common", "herald", "Game Start: Create a Road Crier in hand.",
          [ab("game_start", [create("base:road_crier")])]),
    relic("relic_saga_medallion", "Saga Medallion", "rare", "champion", "When your champion levels up, grant your other allies +1|+1.",
          [ab("champion_levels_up", [perm("other_allies", 1, 1)])]),
    relic("relic_briar_bracer", "Briar Bracer", "common", "thorns", "The first ally you summon each round gets Thorns 1.",
          [ab("ally_summoned", [stacks("event_unit", "thorns", 1)], restriction={"per_round": 1})]),
    relic("relic_grief_token", "Grief Token", "rare", "martyr",
          "The first time an ally dies each round, grant your champions +1|+1.",
          [ab("ally_dies", [perm("ally_champions", 1, 1)], restriction={"per_round": 1})]),
    relic("relic_omen_candle", "Omen Candle", "common", "omen", "Round Start: Foresee 1.",
          [ab("round_start", [{"op": "foresee", "amount": 1}])]),
    relic("relic_scavengers_sack", "Scavenger's Sack", "common", "scavenger",
          "The first time an enemy dies each round, grant your weakest ally +1|+1.",
          [ab("enemy_dies", [perm("weakest_ally", 1, 1)], restriction={"per_round": 1})]),
]

POOL_CARDS = [c["id"] for c in CARDS if not c.get("token")]


if __name__ == "__main__":
    import keywords_content1
    keywords_content1.FRAGMENT = FRAGMENT
    write_fragment(B, "cards", CARDS)
    write_fragment(B, "relics", RELICS)
    adv = json.load(open(B + "adventures.json"))
    for a in adv["adventures"]:
        pool = a["pools"]["cards"]
        for cid in POOL_CARDS:
            if cid not in pool:
                pool.append(cid)
        rpool = a["pools"].setdefault("relics", [])
        for r in RELICS:
            if r["id"] not in rpool:
                rpool.append(r["id"])
    json.dump(adv, open(B + "adventures.json", "w"), indent=2, ensure_ascii=False)
    open(B + "adventures.json", "a").write("\n")
