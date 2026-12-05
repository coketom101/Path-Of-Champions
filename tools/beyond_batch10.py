"""Worlds Beyond, batch 10: three more champions for Hikari Academy (toward ten, Thomas 2026-12-05).
All original characters; public-domain museum art only (tools/art/beyond_art.py). Builds on tools/beyond_batch1.py and
writes content/packs/beyond/<kind>/beyond_batch10.json. No engine changes.

  Koharu Ibuki, the Ace Striker (Tempo: when summoned, +1|+1 for each other card you played this round).
  Takumi Seno, the Mecha Pilot (Pilot: when equipped, +1|+1 and draw 1; Mecha Frames are equipment).
  Tokiko Minase, the Time Leaper (Rewind: when a Rewind ally dies, a copy returns to your hand, eight times a game)."""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import beyond_batch1 as b1  # noqa: E402
from roster_batch5 import unit, spell, ab, power, counter, perm, art  # noqa: E402
from roster_batch7 import landmark, heal, draw, dmg  # noqa: E402
from roster_batch8 import equipment  # noqa: E402

BATCH1_IDS = set(b1.NEW_IDS)
for lst in (b1.CARDS, b1.POWERS, b1.RELICS, b1.DECKS, b1.CHAMPS, b1.CONSTS, b1.KEYWORDS):
    del lst[:]
b1.EXTRA_ITEMS.clear()
CARDS, POWERS, RELICS, DECKS, CHAMPS, CONSTS, KEYWORDS = b1.CARDS, b1.POWERS, b1.RELICS, b1.DECKS, b1.CHAMPS, b1.CONSTS, b1.KEYWORDS
FRAGMENT = "beyond_batch10.json"
temp, summon, create, keyword, champion, deck = b1.temp, b1.summon, b1.create, b1.keyword, b1.champion, b1.deck
has_kw, game_start_create, extra_items, at_least = b1.has_kw, b1.game_start_create, b1.extra_items, b1.at_least
ACADEMY = b1.ACADEMY

b1.PROFILE.update({
    "koharu": ("tempo", ["growth"], "intermediate"),
    "takumi": ("midrange", ["equipment"], "intermediate"),
    "tokiko": ("midrange", ["death", "engine"], "expert"),
})

# =====================================================================================================================
# Koharu Ibuki, the Ace Striker (Tempo; keyword id momentum, renamed so it does not clash with the base Momentum)
# =====================================================================================================================
OTHERS_PLAYED = {"max": [{"sub": [{"counter": "cards_played_round"}, 1]}, 0]}
MOMENTUM = keyword("momentum", "Tempo", "When summoned: I get +1|+1 for each other card you played this round.",
                   [ab("on_summon", [{"op": "buff", "target": "self", "power": OTHERS_PLAYED, "health": OTHERS_PLAYED, "duration": "permanent"},
                                     counter("momentum", OTHERS_PLAYED)])])
CARDS.extend([
    art(unit("first_year_runner", "First-Year Runner", 1, 2, 2, "", kw=[MOMENTUM]), "blade", 200),
    art(spell("quick_pass", "Quick Pass", 0, "burst", "Grant an ally +1|+0 this round. Draw 1.", [temp("chosen", 1, 0), draw(1)],
              "ally_unit"), "blade", 205),
    art(spell("warm_up", "Warm-Up", 1, "burst", "Grant an ally +1|+1. Refill 1 mana.",
              [perm("chosen", 1, 1), {"op": "refill_mana", "amount": 1}], "ally_unit"), "blade", 200),
    art(unit("track_captain", "Track Captain", 3, 3, 4, "", kw=[MOMENTUM, "quick_attack"]), "blade", 205),
    art(unit("star_forward", "Star Forward", 4, 4, 5, "", kw=[MOMENTUM, "overwhelm"]), "blade", 200),
    art(landmark("school_stadium", "School Stadium", 2, "Round Start: Create a Quick Pass in hand.",
                 [ab("round_start", [create("base:quick_pass")])]), "blade", 205),
    art(spell("final_whistle", "Final Whistle", 4, "slow", "Grant your allies +1|+1. Draw 2.",
              [perm("all_allies", 1, 1), draw(2)], champion_spell_of="base:koharu"), "blade", 200),
])
b1.EXTRA_ITEMS["koharu"] = extra_items(("base:first_year_runner", "First-Year Runners"), ("base:warm_up", "Warm-Ups"),
                                       ("base:track_captain", "Track Captains"), ("base:star_forward", "Star Forwards"))
champion("koharu", "Koharu Ibuki", "Ace Striker", ACADEMY, "Hikari Athletics Field",
         "Koharu is never the first to the ball, and never the last to score. She waits for her team to move it, pass by "
         "pass, and when she finally runs, nobody on the field can keep up.",
         art(unit("koharu", "Koharu Ibuki", 3, 3, 4, "Level up: you've built 4 Tempo.", kw=[MOMENTUM],
                  champion=True, level_up={"counter": "momentum", "at_least": 4, "into": "base:koharu_2"}), "blade", 200),
         art(unit("koharu_2", "Koharu, Captain of the Field", 3, 4, 5, "When you play a card, grant me +1|+0 this round "
                  "(three times a round). Level up: you've built 10 Tempo.", kw=[MOMENTUM],
                  abilities=[ab("card_played", [temp("self", 1, 0)], restriction={"per_round": 3})],
                  champion=True, token=True, level_up={"counter": "momentum", "at_least": 10, "into": "base:koharu_3"}), "blade", 200),
         art(unit("koharu_3", "Koharu, Unstoppable", 3, 6, 6, "When you play a card, grant me +1|+0 this round and your "
                  "other allies +1|+0 this round once.", kw=[MOMENTUM, "quick_attack"],
                  abilities=[ab("card_played", [temp("self", 1, 0)]),
                             ab("card_played", [temp("other_allies", 1, 0)], restriction={"per_round": 1})],
                  champion=True, token=True), "blade", 200),
         deck({"base:koharu": 2, "base:first_year_runner": 3, "base:quick_pass": 3, "base:warm_up": 3, "base:track_captain": 3,
               "base:star_forward": 2, "base:school_stadium": 1, "base:final_whistle": 1}),
         power("relic_lucky_wristband", "Lucky Wristband", "Koharu only. Round Start: Create a Quick Pass in hand.",
               [ab("round_start", [create("base:quick_pass")])], rarity="epic"),
         [power("star_koharu_1", "Kick-Off I", "Game Start: Create a Quick Pass in hand.", game_start_create("base:quick_pass")),
          power("star_koharu_2", "Team Spirit", "When you summon an ally, grant it +0|+1.", [ab("ally_summoned", [perm("event_unit", 0, 1)])]),
          power("star_koharu_3", "Kick-Off III", "Game Start: Create a Quick Pass and a Warm-Up in hand.",
                game_start_create("base:quick_pass", "base:warm_up")),
          power("star_koharu_4", "Season Record", "Game Start: You've already built 3 Tempo.", [ab("game_start", [counter("momentum", 3)])]),
          power("star_koharu_5", "Fast Break", "When you play your third card in a round, draw 1.",
                [ab("card_played", [draw(1)], conditions=[{"type": "compare", "left": {"counter": "cards_played_round"}, "op": "==", "right": 3}])]),
          power("star_koharu_6", "Golden Boot", "Round Start: Grant your strongest ally +1|+1.", [ab("round_start", [perm("strongest_ally", 1, 1)])])],
         "base:star_forward", ("base:item_padded_vest", "Padded Vest (+0|+3) on Koharu"), "base:final_whistle",
         ["base:first_year_runner", "base:quick_pass"],
         ("base:warm_up", "base:item_thrift_rune", "Your Warm-Ups start with Thrift Rune (cost 1 less)"))

# =====================================================================================================================
# Takumi Seno, the Mecha Pilot (Pilot, Mecha Frames)
# =====================================================================================================================
PILOT = keyword("pilot", "Pilot", "When equipped: I get +1|+1 and you draw 1.",
                [ab("on_equip", [perm("self", 1, 1), draw(1), counter("sorties", 1)])])
CARDS.extend([
    art(unit("cadet_pilot", "Cadet Pilot", 1, 1, 2, "", kw=[PILOT]), "gear", 215),
    art(equipment("training_frame", "Training Frame", 1, 1, 2, "", kw=["tough"]), "gear", 220),
    art(unit("hangar_mechanic", "Hangar Mechanic", 2, 2, 2, "When summoned: Create a Training Frame in hand.",
             abilities=[ab("on_summon", [create("base:training_frame")])]), "gear", 215),
    art(equipment("assault_frame", "Assault Frame", 3, 3, 2, "", kw=["overwhelm"]), "gear", 210),
    art(unit("ace_pilot", "Ace Pilot", 3, 3, 3, "", kw=[PILOT, "challenger"]), "gear", 215),
    art(landmark("mecha_hangar", "Mecha Hangar", 2, "Round Start: Create a Training Frame in hand.",
                 [ab("round_start", [create("base:training_frame")])]), "gear", 220),
    art(equipment("hikari_prime", "Hikari Prime", 5, 5, 5, "", kw=["overwhelm", "barrier"]), "gear", 210),
    art(spell("launch_sequence", "Launch Sequence", 4, "slow", "Create an Assault Frame in hand. It costs 2 less. Grant your "
              "allies +1|+1.", [create("base:assault_frame"), {"op": "reduce_cost", "cards": "newest_hand_card", "amount": 2},
                                perm("all_allies", 1, 1)], champion_spell_of="base:takumi"), "gear", 215),
])
b1.EXTRA_ITEMS["takumi"] = extra_items(("base:cadet_pilot", "Cadet Pilots"), ("base:training_frame", "Training Frames"),
                                       ("base:hangar_mechanic", "Hangar Mechanics"), ("base:ace_pilot", "Ace Pilots"))
champion("takumi", "Takumi Seno", "Mecha Pilot", ACADEMY, "Hikari Robotics Club",
         "The robotics club was supposed to build a lawnmower. Takumi built a forty-foot war machine instead, and then four "
         "more. The headmaster has stopped asking, because the school has never been safer.",
         art(unit("takumi", "Takumi Seno", 3, 2, 3, "When summoned: Create a Training Frame in hand. Level up: Pilots have "
                  "been equipped 3 times.", kw=[PILOT], abilities=[ab("on_summon", [create("base:training_frame")])],
                  champion=True, level_up={"counter": "sorties", "at_least": 3, "into": "base:takumi_2"}), "gear", 215),
         art(unit("takumi_2", "Takumi, Squadron Leader", 3, 4, 5, "Round Start: Create a Training Frame in hand. Level up: "
                  "Pilots have been equipped 7 times.", kw=[PILOT], abilities=[ab("round_start", [create("base:training_frame")])],
                  champion=True, token=True, level_up={"counter": "sorties", "at_least": 7, "into": "base:takumi_3"}), "gear", 215),
         art(unit("takumi_3", "Takumi, Pilot of Hikari Prime", 3, 6, 6, "Round Start: Create an Assault Frame in hand. It costs "
                  "2 less.", kw=[PILOT, "overwhelm"],
                  abilities=[ab("round_start", [create("base:assault_frame"),
                                                {"op": "reduce_cost", "cards": "newest_hand_card", "amount": 2}])],
                  champion=True, token=True), "gear", 215),
         deck({"base:takumi": 2, "base:cadet_pilot": 3, "base:training_frame": 3, "base:hangar_mechanic": 3, "base:ace_pilot": 3,
               "base:assault_frame": 2, "base:mecha_hangar": 1, "base:hikari_prime": 1, "base:launch_sequence": 1}),
         power("relic_club_wrench", "Club Wrench", "Takumi only. When you equip an ally, grant it +1|+0.",
               [ab("ally_equipped", [perm("event_unit", 1, 0)])], rarity="epic"),
         [power("star_takumi_1", "First Sortie I", "Game Start: Create a Training Frame in hand.", game_start_create("base:training_frame")),
          power("star_takumi_2", "Spare Parts Bin", "When you equip an ally, heal your Nexus 1.", [ab("ally_equipped", [heal("own_nexus", 1)])]),
          power("star_takumi_3", "First Sortie III", "Game Start: Create a Cadet Pilot and a Training Frame in hand.",
                game_start_create("base:cadet_pilot", "base:training_frame")),
          power("star_takumi_4", "Logged Hours", "Game Start: Pilots have already been equipped 1 time.", [ab("game_start", [counter("sorties", 1)])]),
          power("star_takumi_5", "Reinforced Plating", "When you equip an ally, grant it +0|+2.", [ab("ally_equipped", [perm("event_unit", 0, 2)])]),
          power("star_takumi_6", "Full Squadron", "Round Start: Create a Training Frame in hand.", [ab("round_start", [create("base:training_frame")])])],
         "base:ace_pilot", ("base:item_padded_vest", "Padded Vest (+0|+3) on Takumi"), "base:launch_sequence",
         ["base:cadet_pilot", "base:training_frame"],
         ("base:launch_sequence", "base:item_thrift_rune", "Your Launch Sequences start with Thrift Rune (cost 1 less)"))

# =====================================================================================================================
# Tokiko Minase, the Time Leaper (Rewind)
# =====================================================================================================================
REWIND = keyword("rewind", "Rewind", "When I die, a copy of me returns to your hand (eight Rewinds a game).", [])
BELOW_EIGHT = {"type": "not", "condition": at_least("rewinds", 8)}


def rewinder(id_, name, cost, p, h, kw=(), hue=260, text=""):
    return art(unit(id_, name, cost, p, h, text, kw=list(kw) + [REWIND],
                    abilities=[ab("on_death", [create("base:" + id_), counter("rewinds", 1)], conditions=[BELOW_EIGHT])]),
               "spiral", hue)


CARDS.extend([
    rewinder("deja_vu_girl", "Déjà-Vu Girl", 1, 2, 2),
    rewinder("clockwork_cat", "Clockwork Cat", 2, 2, 2, ["quick_attack"]),
    art(spell("hourglass_flip", "Hourglass Flip", 1, "burst", "Grant an ally +1|+1. Draw 1.", [perm("chosen", 1, 1), draw(1)], "ally_unit"),
        "spiral", 265),
    rewinder("loop_knight", "Loop Knight", 4, 4, 4, ["tough"]),
    art(unit("clock_tower_keeper", "Clock-Tower Keeper", 3, 3, 4, "When a Rewind ally dies, grant me +1|+1.",
             abilities=[ab("ally_dies", [perm("self", 1, 1)], conditions=[has_kw(REWIND)])]), "gear", 260),
    art(landmark("old_clock_tower", "Old Clock Tower", 2, "Round Start: Create an Hourglass Flip in hand. When a Rewind ally "
                 "dies, the newest card in your hand costs 1 less.",
                 [ab("round_start", [create("base:hourglass_flip")]), ab("ally_dies", [{"op": "reduce_cost", "cards": "newest_hand_card", "amount": 1}], conditions=[has_kw(REWIND)])]),
        "gear", 265),
    art(spell("one_more_time", "One More Time", 4, "slow", "Revive the last ally that died. Grant your allies +1|+1.",
              [{"op": "revive", "count": 1}, perm("all_allies", 1, 1)], champion_spell_of="base:tokiko"), "spiral", 260),
])
b1.EXTRA_ITEMS["tokiko"] = extra_items(("base:deja_vu_girl", "Déjà-Vu Girls"), ("base:hourglass_flip", "Hourglass Flips"),
                                       ("base:clockwork_cat", "Clockwork Cats"), ("base:loop_knight", "Loop Knights"))
TOKIKO_LEVEL = "Level up: you've Rewound %d times."
champion("tokiko", "Tokiko Minase", "Time Leaper", ACADEMY, "Hikari Clock Tower",
         "Tokiko has lived this Tuesday eleven times. She knows what the teacher will ask, where the ball will land and "
         "exactly how the fight on the roof will go. She keeps going back until it goes right.",
         art(unit("tokiko", "Tokiko Minase", 3, 3, 3, "When an ally Rewinds, grant your strongest ally +1|+1. " + TOKIKO_LEVEL % 3,
                  kw=[REWIND], abilities=[ab("on_death", [create("base:tokiko"), counter("rewinds", 1)], conditions=[BELOW_EIGHT]),
                                          ab("ally_dies", [perm("strongest_ally", 1, 1)], conditions=[has_kw(REWIND)])],
                  champion=True, level_up={"counter": "rewinds", "at_least": 3, "into": "base:tokiko_2"}), "spiral", 260),
         art(unit("tokiko_2", "Tokiko, Twice-Lived", 3, 4, 5, "When a Rewind ally dies, grant your allies +1|+0. " + TOKIKO_LEVEL % 6,
                  kw=[REWIND], abilities=[ab("on_death", [create("base:tokiko_2"), counter("rewinds", 1)], conditions=[BELOW_EIGHT]),
                                          ab("ally_dies", [perm("all_allies", 1, 0)], conditions=[has_kw(REWIND)])],
                  champion=True, token=True, level_up={"counter": "rewinds", "at_least": 6, "into": "base:tokiko_3"}), "spiral", 260),
         art(unit("tokiko_3", "Tokiko, Mistress of the Hour", 3, 6, 6, "When a Rewind ally dies, grant your allies +1|+1 and draw 1 "
                  "(once a round).", kw=[REWIND],
                  abilities=[ab("on_death", [create("base:tokiko_3"), counter("rewinds", 1)], conditions=[BELOW_EIGHT]),
                             ab("ally_dies", [perm("all_allies", 1, 1), draw(1)], conditions=[has_kw(REWIND)],
                                restriction={"per_round": 1})],
                  champion=True, token=True), "spiral", 260),
         deck({"base:tokiko": 2, "base:deja_vu_girl": 3, "base:clockwork_cat": 3, "base:hourglass_flip": 3,
               "base:clock_tower_keeper": 3, "base:loop_knight": 2, "base:old_clock_tower": 1, "base:one_more_time": 1}),
         power("relic_stopped_watch", "Stopped Pocket Watch", "Tokiko only. When a Rewind ally dies, heal your Nexus 1.",
               [ab("ally_dies", [heal("own_nexus", 1)], conditions=[has_kw(REWIND)])], rarity="epic"),
         [power("star_tokiko_1", "Again I", "Game Start: Create a Déjà-Vu Girl in hand.", game_start_create("base:deja_vu_girl")),
          power("star_tokiko_2", "Remembered Steps", "When you summon a Rewind ally, grant it +0|+1.",
                [ab("ally_summoned", [perm("event_unit", 0, 1)], conditions=[has_kw(REWIND)])]),
          power("star_tokiko_3", "Again III", "Game Start: Create a Déjà-Vu Girl and an Hourglass Flip in hand.",
                game_start_create("base:deja_vu_girl", "base:hourglass_flip")),
          power("star_tokiko_4", "Eleventh Tuesday", "Game Start: You've already Rewound 1 time.", [ab("game_start", [counter("rewinds", 1)])]),
          power("star_tokiko_5", "Hindsight", "When a Rewind ally dies, deal 1 to the weakest enemy.",
                [ab("ally_dies", [dmg("weakest_enemy", 1)], conditions=[has_kw(REWIND)])]),
          power("star_tokiko_6", "Endless Afternoon", "Round Start: Grant your allies +0|+1.",
                [ab("round_start", [perm("all_allies", 0, 1)])])],
         "base:loop_knight", ("base:item_padded_vest", "Padded Vest (+0|+3) on Tokiko"), "base:one_more_time",
         ["base:deja_vu_girl", "base:hourglass_flip"],
         ("base:hourglass_flip", "base:item_thrift_rune", "Your Hourglass Flips start with Thrift Rune (cost 1 less)"))

NEW_IDS = BATCH1_IDS | {x["id"] for x in CARDS + POWERS + RELICS + DECKS + CHAMPS + CONSTS + KEYWORDS}
b1.NEW_IDS = NEW_IDS
b1.FRAGMENT = FRAGMENT

if __name__ == "__main__":
    for kind, entries in [("cards", CARDS), ("powers", POWERS), ("relics", RELICS), ("decks", DECKS),
                          ("champions", CHAMPS), ("constellations", CONSTS), ("keywords", KEYWORDS)]:
        b1.write_fragment(kind, entries)
