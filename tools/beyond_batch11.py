"""Worlds Beyond, batch 11: the last three champions for Hikari Academy (ten in all, Thomas 2026-12-05).
All original characters; public-domain museum art only (tools/art/beyond_art.py). Builds on tools/beyond_batch1.py and
writes content/packs/beyond/<kind>/beyond_batch11.json. No engine changes.

  Ayame Kurosawa, Head of Discipline (Detention: a harmful keyword; at Round Start the unit is Stunned and loses it).
  Kyo Amane, the Quiet Psychic (Psi: when summoned, the strongest enemy gets -2|-0 this round).
  Reiko Shirogane, Student Council President (Council: when you summon another Council ally, I get +1|+1)."""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import beyond_batch1 as b1  # noqa: E402
from roster_batch5 import unit, spell, ab, power, counter, perm, art  # noqa: E402
from roster_batch7 import landmark, heal, draw, dmg  # noqa: E402

BATCH1_IDS = set(b1.NEW_IDS)
for lst in (b1.CARDS, b1.POWERS, b1.RELICS, b1.DECKS, b1.CHAMPS, b1.CONSTS, b1.KEYWORDS):
    del lst[:]
b1.EXTRA_ITEMS.clear()
CARDS, POWERS, RELICS, DECKS, CHAMPS, CONSTS, KEYWORDS = b1.CARDS, b1.POWERS, b1.RELICS, b1.DECKS, b1.CHAMPS, b1.CONSTS, b1.KEYWORDS
FRAGMENT = "beyond_batch11.json"
temp, summon, create, keyword, champion, deck = b1.temp, b1.summon, b1.create, b1.keyword, b1.champion, b1.deck
has_kw, game_start_create, extra_items = b1.has_kw, b1.game_start_create, b1.extra_items
ACADEMY = b1.ACADEMY

b1.PROFILE.update({
    "ayame": ("control", ["removal"], "intermediate"),
    "kyo": ("control", ["removal", "defence"], "beginner"),
    "reiko": ("midrange", ["swarm", "growth"], "beginner"),
})

# =====================================================================================================================
# Ayame Kurosawa, Head of Discipline (Detention)
# =====================================================================================================================
DETENTION = keyword("detention", "Detention", "Round Start: I'm Stunned, then I lose Detention.",
                    [ab("round_start", [{"op": "stun", "target": "self"},
                                        {"op": "remove_keyword", "target": "self", "keyword": "base:detention"},
                                        {"op": "add_counter", "counter": "detained", "amount": 1, "side": "enemy"}])],
                    harmful=True)


def detain(target):
    return [{"op": "grant_keyword", "target": target, "keyword": DETENTION}, counter("detentions", 1)]


CARDS.extend([
    art(unit("hall_monitor", "Hall Monitor", 2, 2, 3, "When summoned: Give the weakest enemy Detention.",
             abilities=[ab("on_summon", detain("weakest_enemy"))]), "blade", 0),
    art(spell("late_slip", "Late Slip", 1, "burst", "Give an enemy Detention. Draw 1.", detain("chosen") + [draw(1)],
              "enemy_unit"), "blade", 5),
    art(unit("strict_prefect", "Strict Prefect", 3, 3, 4, "", kw=["challenger"]), "blade", 0),
    art(spell("stern_lecture", "Stern Lecture", 3, "slow", "Stun an enemy. Draw 1.",
              [{"op": "stun", "target": "chosen"}, draw(1)], "enemy_unit"), "blade", 5),
    art(unit("committee_enforcer", "Committee Enforcer", 4, 4, 5, "When summoned: Give the strongest enemy Detention.",
             kw=["tough"], abilities=[ab("on_summon", detain("strongest_enemy"))]), "blade", 0),
    art(landmark("disciplinary_office", "Disciplinary Office", 3, "Round Start: Give the weakest enemy Detention.",
                 [ab("round_start", detain("weakest_enemy"))]), "blade", 5),
    art(spell("school_lockdown", "School Lockdown", 5, "slow", "Give all enemies Detention. Draw 1.",
              detain("all_enemies") + [draw(1)], champion_spell_of="base:ayame"), "blade", 0),
])
b1.EXTRA_ITEMS["ayame"] = extra_items(("base:hall_monitor", "Hall Monitors"), ("base:late_slip", "Late Slips"),
                                      ("base:strict_prefect", "Strict Prefects"), ("base:committee_enforcer", "Committee Enforcers"))
champion("ayame", "Ayame Kurosawa", "Head of Discipline", ACADEMY, "Hikari Disciplinary Committee",
         "Ayame has never raised her voice. She doesn't need to. When she writes a name in the little black book, that "
         "student spends tomorrow in a quiet room, thinking about what they did.",
         art(unit("ayame", "Ayame Kurosawa", 3, 3, 3, "When summoned: Give the strongest enemy Detention. Level up: you've "
                  "given 3 Detentions.", abilities=[ab("on_summon", detain("strongest_enemy"))],
                  champion=True, level_up={"counter": "detentions", "at_least": 3, "into": "base:ayame_2"}), "blade", 0),
         art(unit("ayame_2", "Ayame, Keeper of the Black Book", 3, 4, 4, "When I attack, give the strongest enemy Detention. "
                  "Level up: you've given 7 Detentions.", abilities=[ab("on_attack", detain("strongest_enemy"))],
                  champion=True, token=True, level_up={"counter": "detentions", "at_least": 7, "into": "base:ayame_3"}), "blade", 0),
         art(unit("ayame_3", "Ayame, Iron Rule", 3, 6, 5, "When I attack, give the strongest enemy Detention and grant your "
                  "allies +1|+0 this round.", kw=["challenger"],
                  abilities=[ab("on_attack", detain("strongest_enemy") + [temp("all_allies", 1, 0)])],
                  champion=True, token=True), "blade", 0),
         deck({"base:ayame": 2, "base:hall_monitor": 3, "base:late_slip": 3, "base:strict_prefect": 3, "base:stern_lecture": 3,
               "base:committee_enforcer": 2, "base:disciplinary_office": 1, "base:school_lockdown": 1}),
         power("relic_black_book", "Little Black Book", "Ayame only. Round Start: Give the weakest enemy Detention.",
               [ab("round_start", detain("weakest_enemy"))], rarity="epic"),
         [power("star_ayame_1", "Tardy Notice I", "Game Start: Create a Late Slip in hand.", game_start_create("base:late_slip")),
          power("star_ayame_2", "Order in the Halls", "Round Start: Heal your Nexus 1.", [ab("round_start", [heal("own_nexus", 1)])]),
          power("star_ayame_3", "Tardy Notice III", "Game Start: Create a Late Slip and a Hall Monitor in hand.",
                game_start_create("base:late_slip", "base:hall_monitor")),
          power("star_ayame_4", "Permanent Record", "Game Start: You've already given 1 Detention.",
                [ab("game_start", [counter("detentions", 1)])]),
          power("star_ayame_5", "Zero Tolerance", "Round Start: The strongest enemy gets -1|-0 this round.",
                [ab("round_start", [temp("strongest_enemy", -1, 0)])]),
          power("star_ayame_6", "Head of Discipline", "Round Start: Grant your allies +1|+0 this round.",
                [ab("round_start", [temp("all_allies", 1, 0)])])],
         "base:committee_enforcer", ("base:item_padded_vest", "Padded Vest (+0|+3) on Ayame"), "base:school_lockdown",
         ["base:hall_monitor", "base:late_slip"],
         ("base:late_slip", "base:item_thrift_rune", "Your Late Slips start with Thrift Rune (cost 1 less)"))

# =====================================================================================================================
# Kyo Amane, the Quiet Psychic (Psi)
# =====================================================================================================================
PSI = keyword("psi", "Psi", "When summoned: The strongest enemy gets -2|-0 this round.",
              [ab("on_summon", [temp("strongest_enemy", -2, 0), counter("psi", 1)])])
CARDS.extend([
    art(unit("psychic_novice", "Psychic Novice", 1, 1, 2, "", kw=[PSI]), "spiral", 290),
    art(unit("spoon_bender", "Spoon Bender", 2, 2, 3, "", kw=[PSI]), "spiral", 295),
    art(spell("mind_over_matter", "Mind over Matter", 2, "burst", "An enemy gets -3|-0 this round. Draw 1.",
              [temp("chosen", -3, 0), draw(1)], "enemy_unit"), "spiral", 290),
    art(unit("mind_reader", "Mind Reader", 3, 3, 4, "", kw=[PSI, "elusive"]), "spiral", 295),
    art(unit("telekinetic_senior", "Telekinetic Senior", 5, 5, 6, "", kw=[PSI, "overwhelm"]), "spiral", 290),
    art(landmark("psychic_research_club", "Psychic Research Club", 1, "Round Start: The strongest enemy gets -1|-0 this "
                 "round. Heal your Nexus 1.", [ab("round_start", [temp("strongest_enemy", -1, 0), heal("own_nexus", 1)])]),
        "spiral", 295),
    art(spell("psychic_storm", "Psychic Storm", 5, "slow", "All enemies get -2|-0 this round. Stun the strongest enemy. Draw 1.",
              [temp("all_enemies", -2, 0), {"op": "stun", "target": "strongest_enemy"}, draw(1)],
              champion_spell_of="base:kyo"), "spiral", 290),
])
b1.EXTRA_ITEMS["kyo"] = extra_items(("base:psychic_novice", "Psychic Novices"), ("base:mind_over_matter", "Minds over Matter"),
                                    ("base:spoon_bender", "Spoon Benders"), ("base:mind_reader", "Mind Readers"))
PSI_ALLY = lambda effects, **kw: ab("ally_summoned", effects, conditions=[has_kw(PSI)], **kw)
champion("kyo", "Kyo Amane", "Quiet Psychic", ACADEMY, "Hikari Occult Research Club",
         "Kyo sits at the back of the class and hears everything, including the things nobody says out loud. He keeps "
         "most of it to himself. The rest he uses to make sure the bullies' punches never quite land.",
         art(unit("kyo", "Kyo Amane", 3, 2, 4, "Level up: you've used Psi 4 times.", kw=[PSI],
                  champion=True, level_up={"counter": "psi", "at_least": 4, "into": "base:kyo_2"}), "spiral", 290),
         art(unit("kyo_2", "Kyo, the Open Mind", 3, 4, 5, "When you summon a Psi ally, deal 1 to the strongest enemy. Level "
                  "up: you've used Psi 9 times.", kw=[PSI], abilities=[PSI_ALLY([dmg("strongest_enemy", 1)])],
                  champion=True, token=True, level_up={"counter": "psi", "at_least": 9, "into": "base:kyo_3"}), "spiral", 290),
         art(unit("kyo_3", "Kyo, Mind Unbound", 3, 5, 6, "When you summon a Psi ally, deal 2 to the strongest enemy. Round "
                  "Start: The strongest enemy gets -2|-0 this round.", kw=[PSI],
                  abilities=[PSI_ALLY([dmg("strongest_enemy", 2)]), ab("round_start", [temp("strongest_enemy", -2, 0)])],
                  champion=True, token=True), "spiral", 290),
         deck({"base:kyo": 2, "base:psychic_novice": 3, "base:spoon_bender": 3, "base:mind_over_matter": 3, "base:mind_reader": 3,
               "base:telekinetic_senior": 2, "base:psychic_research_club": 1, "base:psychic_storm": 1}),
         power("relic_bent_spoon", "Bent Spoon", "Kyo only. When you summon a Psi ally, grant it +1|+0.",
               [PSI_ALLY([perm("event_unit", 1, 0)])], rarity="epic"),
         [power("star_kyo_1", "Sixth Sense I", "Game Start: Create a Psychic Novice in hand.", game_start_create("base:psychic_novice")),
          power("star_kyo_2", "Focus", "When you summon a Psi ally, grant it +0|+1.", [PSI_ALLY([perm("event_unit", 0, 1)])]),
          power("star_kyo_3", "Sixth Sense III", "Game Start: Create a Psychic Novice and a Mind over Matter in hand.",
                game_start_create("base:psychic_novice", "base:mind_over_matter")),
          power("star_kyo_4", "Practised Mind", "Game Start: You've already used Psi 1 time.", [ab("game_start", [counter("psi", 1)])]),
          power("star_kyo_5", "Migraine", "Round Start: Deal 1 to the strongest enemy.", [ab("round_start", [dmg("strongest_enemy", 1)])]),
          power("star_kyo_6", "Mind Palace", "Round Start: Create a Mind over Matter in hand.",
                [ab("round_start", [create("base:mind_over_matter")])])],
         "base:telekinetic_senior", ("base:item_padded_vest", "Padded Vest (+0|+3) on Kyo"), "base:psychic_storm",
         ["base:psychic_novice", "base:mind_over_matter"],
         ("base:mind_over_matter", "base:item_thrift_rune", "Your Minds over Matter start with Thrift Rune (cost 1 less)"))

# =====================================================================================================================
# Reiko Shirogane, Student Council President (Council)
# =====================================================================================================================
COUNCIL_ID = "base:council"
COUNCIL_ALLY = lambda effects, **kw: ab("ally_summoned", effects, conditions=[has_kw(COUNCIL_ID)], **kw)
OTHER_COUNCIL = lambda effects: ab("ally_summoned", effects, conditions=[has_kw(COUNCIL_ID), {"type": "event_is_other"}])
COUNCIL = keyword("council", "Council", "When you summon another Council ally, I get +1|+1.",
                  [OTHER_COUNCIL([perm("self", 1, 1), counter("votes", 1)])])
CARDS.extend([
    art(unit("council_treasurer", "Council Treasurer", 1, 1, 2, "", kw=[COUNCIL]), "crown", 45),
    art(unit("council_secretary", "Council Secretary", 2, 3, 3, "", kw=[COUNCIL]), "crown", 50),
    art(spell("motion_carried", "Motion Carried", 2, "burst", "Grant your allies +1|+0 this round. Draw 1.",
              [temp("all_allies", 1, 0), draw(1)]), "crown", 45),
    art(unit("council_vice_president", "Council Vice-President", 3, 4, 4, "", kw=[COUNCIL, "tough"]), "crown", 50),
    art(unit("council_auditor", "Council Auditor", 4, 4, 5, "When summoned: Draw 1.", kw=[COUNCIL],
             abilities=[ab("on_summon", [draw(1)])]), "crown", 45),
    art(landmark("council_room", "Council Room", 2, "Round Start: Create a Council Treasurer in hand.",
                 [ab("round_start", [create("base:council_treasurer")])]), "crown", 50),
    art(spell("unanimous_vote", "Unanimous Vote", 4, "slow", "Summon a Council Treasurer and a Council Secretary. Grant "
              "your allies +1|+1.", [summon("base:council_treasurer"), summon("base:council_secretary"), perm("all_allies", 1, 1)],
              champion_spell_of="base:reiko"), "crown", 45),
])
b1.EXTRA_ITEMS["reiko"] = extra_items(("base:council_treasurer", "Council Treasurers"), ("base:motion_carried", "Motions Carried"),
                                      ("base:council_secretary", "Council Secretaries"),
                                      ("base:council_vice_president", "Council Vice-Presidents"))
champion("reiko", "Reiko Shirogane", "Student Council President", ACADEMY, "Hikari Student Council",
         "Reiko won the election with every single vote, including her rival's. She runs the council like a clock and "
         "the school like a kingdom, and every member she appoints gets a little more dangerous.",
         art(unit("reiko", "Reiko Shirogane", 3, 3, 4, "Level up: your Council allies have grown 5 times.", kw=[COUNCIL],
                  champion=True, level_up={"counter": "votes", "at_least": 5, "into": "base:reiko_2"}), "crown", 45),
         art(unit("reiko_2", "Reiko, Chair of the Council", 3, 4, 5, "Round Start: Create a Council Treasurer in hand. Level "
                  "up: your Council allies have grown 12 times.", kw=[COUNCIL],
                  abilities=[ab("round_start", [create("base:council_treasurer")])],
                  champion=True, token=True, level_up={"counter": "votes", "at_least": 12, "into": "base:reiko_3"}), "crown", 45),
         art(unit("reiko_3", "Reiko, Queen of Hikari", 3, 6, 6, "Round Start: Create a Council Treasurer in hand. When you "
                  "summon another Council ally, grant your other allies +1|+0.", kw=[COUNCIL],
                  abilities=[ab("round_start", [create("base:council_treasurer")]), OTHER_COUNCIL([perm("other_allies", 1, 0)])],
                  champion=True, token=True), "crown", 45),
         deck({"base:reiko": 2, "base:council_treasurer": 3, "base:council_secretary": 3, "base:motion_carried": 3,
               "base:council_vice_president": 3, "base:council_auditor": 2, "base:council_room": 1, "base:unanimous_vote": 1}),
         power("relic_council_gavel", "Council Gavel", "Reiko only. When you summon a Council ally, grant it +1|+0.",
               [COUNCIL_ALLY([perm("event_unit", 1, 0)])], rarity="epic"),
         [power("star_reiko_1", "Appointment I", "Game Start: Create a Council Treasurer in hand.",
                game_start_create("base:council_treasurer")),
          power("star_reiko_2", "Minutes Taken", "When you summon a Council ally, heal your Nexus 1.",
                [COUNCIL_ALLY([heal("own_nexus", 1)])]),
          power("star_reiko_3", "Appointment III", "Game Start: Create a Council Treasurer and a Council Secretary in hand.",
                game_start_create("base:council_treasurer", "base:council_secretary")),
          power("star_reiko_4", "Landslide", "Game Start: Your Council allies have already grown 2 times.",
                [ab("game_start", [counter("votes", 2)])]),
          power("star_reiko_5", "Quorum", "When you summon a Council ally, grant it +0|+1.", [COUNCIL_ALLY([perm("event_unit", 0, 1)])]),
          power("star_reiko_6", "Executive Order", "Round Start: Grant your strongest ally +2|+2.",
                [ab("round_start", [perm("strongest_ally", 2, 2)])])],
         "base:council_auditor", ("base:item_padded_vest", "Padded Vest (+0|+3) on Reiko"), "base:unanimous_vote",
         ["base:council_treasurer", "base:motion_carried"],
         ("base:motion_carried", "base:item_thrift_rune", "Your Motions Carried start with Thrift Rune (cost 1 less)"))

NEW_IDS = BATCH1_IDS | {x["id"] for x in CARDS + POWERS + RELICS + DECKS + CHAMPS + CONSTS + KEYWORDS}
b1.NEW_IDS = NEW_IDS
b1.FRAGMENT = FRAGMENT

if __name__ == "__main__":
    for kind, entries in [("cards", CARDS), ("powers", POWERS), ("relics", RELICS), ("decks", DECKS),
                          ("champions", CHAMPS), ("constellations", CONSTS), ("keywords", KEYWORDS)]:
        b1.write_fragment(kind, entries)
