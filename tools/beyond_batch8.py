"""Worlds Beyond, batch 8: three more champions for The Moonward Isles (toward ten, Thomas 2026-12-05).
All original characters; public-domain museum art only (tools/art/beyond_art.py). Builds on tools/beyond_batch1.py and
writes content/packs/beyond/<kind>/beyond_batch8.json. No engine changes.

  Sumi, the Ink Sage (Inked: grows each time you cast a spell; spells paint Ink Sketches).
  Daigo, the Thunder Drummer (Drumbeat: a stacking keyword spent on attack for +1|+1 each this round).
  Hisoka, the Kite Warden (Gust: when summoned, blow the weakest enemy back to its owner's hand)."""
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
FRAGMENT = "beyond_batch8.json"
temp, summon, create, keyword, champion, deck = b1.temp, b1.summon, b1.create, b1.keyword, b1.champion, b1.deck
has_kw, game_start_create, extra_items, at_least = b1.has_kw, b1.game_start_create, b1.extra_items, b1.at_least
ISLES = b1.ISLES

b1.PROFILE.update({
    "sumi": ("combo", ["spells", "swarm"], "intermediate"),
    "daigo": ("aggro", ["growth"], "beginner"),
    "hisoka": ("tempo", ["evasion", "removal"], "intermediate"),
})
HAS_ENEMY = {"type": "compare", "left": {"count": "enemies"}, "op": ">=", "right": 1}


# =====================================================================================================================
# Sumi, the Ink Sage (Inked)
# =====================================================================================================================
INKED = keyword("inked", "Inked", "When you cast a spell, I get +1|+0.",
                [ab("spell_cast", [perm("self", 1, 0), counter("ink_grown", 1)])])
SKETCH = "base:ink_sketch"
PAINT = summon(SKETCH)
CARDS.extend([
    art(unit("ink_sketch", "Ink Sketch", 1, 1, 1, "", kw=[INKED], token=True, collectible=False), "spiral", 0),
    art(unit("brush_apprentice", "Brush Apprentice", 1, 1, 2, "", kw=[INKED]), "spiral", 0),
    art(spell("flowing_stroke", "Flowing Stroke", 1, "burst", "Summon an Ink Sketch. Grant an ally +1|+0 this round.",
              [PAINT, temp("chosen", 1, 0)], "ally_unit"), "spiral", 0),
    art(spell("splash_of_ink", "Splash of Ink", 2, "fast", "Deal 2 to an enemy. Summon an Ink Sketch.",
              [dmg("chosen", 2), PAINT], "enemy_unit"), "spiral", 0),
    art(unit("scroll_painter", "Scroll Painter", 3, 2, 3, "When you cast a spell, summon an Ink Sketch (once a round).",
             kw=[INKED], abilities=[ab("spell_cast", [PAINT], restriction={"per_round": 1})]), "spiral", 0),
    art(unit("ink_tiger", "Ink Tiger", 4, 4, 4, "", kw=[INKED, "quick_attack"]), "maw", 0),
    art(landmark("inkstone_hermitage", "Inkstone Hermitage", 3, "Round Start: Create a Flowing Stroke in hand.",
                 [ab("round_start", [create("base:flowing_stroke")])]), "spiral", 0),
    art(spell("living_scroll", "Living Scroll", 5, "slow", "Summon two Ink Sketches. Grant your allies +1|+1.",
              [summon(SKETCH, 2), perm("all_allies", 1, 1)], champion_spell_of="base:sumi"), "spiral", 0),
])
b1.EXTRA_ITEMS["sumi"] = extra_items(("base:brush_apprentice", "Brush Apprentices"), ("base:flowing_stroke", "Flowing Strokes"),
                                     ("base:scroll_painter", "Scroll Painters"), ("base:ink_tiger", "Ink Tigers"))
SUMI_TEXT = "When you cast a spell, summon an Ink Sketch"
champion("sumi", "Sumi Kurogane", "The Ink Sage", ISLES, "Kasumi Hermitage",
         "Sumi grinds her ink before dawn and paints until the brush runs dry. Tigers, cranes and clouds step off the scroll "
         "while the ink is wet, and every new stroke she lays down makes the old ones bolder.",
         art(unit("sumi", "Sumi Kurogane", 3, 2, 4, SUMI_TEXT + " (once a round). Level up: Inked allies have grown 8 times.",
                  kw=[INKED], abilities=[ab("spell_cast", [PAINT], restriction={"per_round": 1})],
                  champion=True, level_up={"counter": "ink_grown", "at_least": 8, "into": "base:sumi_2"}), "spiral", 0),
         art(unit("sumi_2", "Sumi, Mistress of the Brush", 3, 4, 5, SUMI_TEXT + " (twice a round). Level up: Inked allies have "
                  "grown 20 times.", kw=[INKED], abilities=[ab("spell_cast", [PAINT], restriction={"per_round": 2})],
                  champion=True, token=True, level_up={"counter": "ink_grown", "at_least": 20, "into": "base:sumi_3"}), "spiral", 0),
         art(unit("sumi_3", "Sumi, the Living Scroll", 3, 6, 6, SUMI_TEXT + " (three times a round). Round Start: Create a "
                  "Flowing Stroke in hand.", kw=[INKED],
                  abilities=[ab("spell_cast", [PAINT], restriction={"per_round": 3}),
                             ab("round_start", [create("base:flowing_stroke")])],
                  champion=True, token=True), "spiral", 0),
         deck({"base:sumi": 2, "base:brush_apprentice": 3, "base:flowing_stroke": 3, "base:splash_of_ink": 3,
               "base:scroll_painter": 3, "base:ink_tiger": 2, "base:inkstone_hermitage": 1, "base:living_scroll": 1}, bolt=2),
         power("relic_ink_stone", "Grinding Stone", "Sumi only. Round Start: Create a Flowing Stroke in hand.",
               [ab("round_start", [create("base:flowing_stroke")])], rarity="epic"),
         [power("star_sumi_1", "First Stroke I", "Game Start: Create a Flowing Stroke in hand.", game_start_create("base:flowing_stroke")),
          power("star_sumi_2", "Wet Ink", "When you summon an Ink Sketch, grant it +1|+0.",
                [ab("ally_summoned", [perm("event_unit", 1, 0)], conditions=[has_kw(INKED)])]),
          power("star_sumi_3", "First Stroke III", "Game Start: Create a Flowing Stroke and a Splash of Ink in hand.",
                game_start_create("base:flowing_stroke", "base:splash_of_ink")),
          power("star_sumi_4", "Practised Hand", "Game Start: Inked allies have already grown 3 times.",
                [ab("game_start", [counter("ink_grown", 3)])]),
          power("star_sumi_5", "Bold Lines", "When you cast a spell, grant your strongest ally +1|+0.",
                [ab("spell_cast", [perm("strongest_ally", 1, 0)])]),
          power("star_sumi_6", "Masterwork", "Round Start: Summon an Ink Sketch.", [ab("round_start", [PAINT])])],
         "base:ink_tiger", ("base:item_padded_vest", "Padded Vest (+0|+3) on Sumi"), "base:living_scroll",
         ["base:brush_apprentice", "base:flowing_stroke"],
         ("base:splash_of_ink", "base:item_thrift_rune", "Your Splashes of Ink start with Thrift Rune (cost 1 less)"))

# =====================================================================================================================
# Daigo, the Thunder Drummer (Drumbeat)
# =====================================================================================================================
BEAT_OUT = [{"op": "spend_stacks", "target": "self", "keyword": "base:drumbeat", "effects": [
    {"op": "repeat", "times": {"spent": True}, "effects": [perm("self", 1, 0), temp("self", 0, 1), counter("beats_spent", 1)]}]}]
DRUMBEAT = keyword("drumbeat", "Drumbeat", "Stacking. When I attack or block, I spend every Drumbeat I hold: +1|+0 for good and +0|+1 this round for each.",
                   [ab("on_attack", BEAT_OUT), ab("on_block", BEAT_OUT)], stacking=True)
beat = lambda target, n: {"op": "add_stacks", "target": target, "keyword": DRUMBEAT, "amount": n}
CARDS.extend([
    art(unit("taiko_apprentice", "Taiko Apprentice", 1, 1, 2, "When summoned: Beat 2 on me (gain 2 Drumbeats).",
             abilities=[ab("on_summon", [beat("self", 2)])]), "blade", 15),
    art(unit("festival_dancer", "Festival Dancer", 2, 2, 2, "When summoned: Beat 1 on every ally.",
             abilities=[ab("on_summon", [beat("all_allies", 1)])]), "spiral", 15),
    art(spell("rolling_thunder", "Rolling Thunder", 2, "burst", "Beat 3 on an ally. Draw 1.", [beat("chosen", 3), draw(1)],
              "ally_unit"), "blade", 20),
    art(unit("oni_drummer", "Oni Drummer", 4, 4, 4, "When summoned: Beat 2 on me.", kw=["overwhelm"],
             abilities=[ab("on_summon", [beat("self", 2)])]), "maw", 10),
    art(landmark("thunder_gate", "Thunder Gate", 1, "Round Start: Beat 1 on your strongest ally.",
                 [ab("round_start", [beat("strongest_ally", 1)])]), "blade", 20),
    art(unit("war_drum_bearer", "War-Drum Bearer", 3, 3, 3, "When an ally attacks, grant me +1|+0 for good (once a round).", abilities=[ab("ally_attacks", [perm("self", 1, 0)], restriction={"per_round": 1})]), "blade", 15),
    art(spell("thunder_finale", "Thunder Finale", 5, "slow", "Beat 2 on every ally. Rally.", [beat("all_allies", 2), {"op": "rally"}],
              champion_spell_of="base:daigo"), "blade", 15),
])
b1.EXTRA_ITEMS["daigo"] = extra_items(("base:taiko_apprentice", "Taiko Apprentices"), ("base:rolling_thunder", "Rolling Thunders"),
                                      ("base:festival_dancer", "Festival Dancers"), ("base:oni_drummer", "Oni Drummers"))
champion("daigo", "Daigo Raikō", "The Thunder Drummer", ISLES, "Ikazuchi Shrine",
         "When Daigo plays the great drum on the shrine steps, the storm answers. Soldiers march to his rhythm, and when the "
         "last beat lands they hit like the thunder itself.",
         art(unit("daigo", "Daigo Raikō", 3, 3, 4, "Round Start: Beat 1 on every ally and 1 more on me. Level up: "
                  "your allies have spent 8 Drumbeats.", kw=[DRUMBEAT],
                  abilities=[ab("round_start", [beat("all_allies", 1), beat("self", 1)])],
                  champion=True, level_up={"counter": "beats_spent", "at_least": 8, "into": "base:daigo_2"}), "blade", 15),
         art(unit("daigo_2", "Daigo, Voice of the Storm", 3, 5, 5, "Round Start: Beat 2 on every ally. Level "
                  "up: your allies have spent 22 Drumbeats.", kw=[DRUMBEAT],
                  abilities=[ab("round_start", [beat("all_allies", 2)])],
                  champion=True, token=True, level_up={"counter": "beats_spent", "at_least": 22, "into": "base:daigo_3"}), "blade", 15),
         art(unit("daigo_3", "Daigo, the Thunder Itself", 3, 7, 6, "Round Start: Beat 2 on every ally and 2 more on me.", kw=[DRUMBEAT, "overwhelm"],
                  abilities=[ab("round_start", [beat("all_allies", 2), beat("self", 2)])],
                  champion=True, token=True), "blade", 15),
         deck({"base:daigo": 2, "base:taiko_apprentice": 3, "base:festival_dancer": 3, "base:rolling_thunder": 3,
               "base:war_drum_bearer": 3, "base:oni_drummer": 2, "base:thunder_gate": 1, "base:thunder_finale": 1}),
         power("relic_storm_drumstick", "Storm Drumstick", "Daigo only. When an ally attacks, Beat 1 on your weakest ally (once a round).",
               [ab("ally_attacks", [beat("weakest_ally", 1)], restriction={"per_round": 1})], rarity="epic"),
         [power("star_daigo_1", "First Beat I", "Game Start: Create a Taiko Apprentice in hand.", game_start_create("base:taiko_apprentice")),
          power("star_daigo_2", "Steady Rhythm", "When you summon an ally, Beat 1 on it.",
                [ab("ally_summoned", [beat("event_unit", 1)])]),
          power("star_daigo_3", "First Beat III", "Game Start: Create a Taiko Apprentice and a Rolling Thunder in hand.",
                game_start_create("base:taiko_apprentice", "base:rolling_thunder")),
          power("star_daigo_4", "Long Practice", "Game Start: Your allies have already spent 4 Drumbeats.",
                [ab("game_start", [counter("beats_spent", 4)])]),
          power("star_daigo_5", "Echo", "Round End: Beat 1 on your strongest ally.", [ab("round_end", [beat("strongest_ally", 1)])]),
          power("star_daigo_6", "Festival of Storms", "Round Start: Beat 1 on every ally.", [ab("round_start", [beat("all_allies", 1)])])],
         "base:oni_drummer", ("base:item_padded_vest", "Padded Vest (+0|+3) on Daigo"), "base:thunder_finale",
         ["base:taiko_apprentice", "base:rolling_thunder"],
         ("base:rolling_thunder", "base:item_thrift_rune", "Your Rolling Thunders start with Thrift Rune (cost 1 less)"))

# =====================================================================================================================
# Hisoka, the Kite Warden (Gust)
# =====================================================================================================================
def gust(target="weakest_enemy"):
    """Gust: return an enemy to its owner's hand (counter gusted)."""
    return [{"op": "recall", "target": target}, counter("gusted", 1)]


GUST = keyword("gust", "Gust", "When summoned: the weakest enemy is blown back to its owner's hand.",
               [ab("on_summon", gust(), conditions=[HAS_ENEMY])])
CARDS.extend([
    art(unit("paper_kite", "Paper Kite", 1, 1, 1, "", kw=["elusive"]), "spiral", 190),
    art(unit("kite_runner", "Kite Runner", 3, 2, 3, "", kw=[GUST]), "spiral", 195),
    art(spell("updraft", "Updraft", 3, "fast", "Gust an enemy: return it to its owner's hand. Draw 1.", gust("chosen") + [draw(1)], "enemy_unit"),
        "spiral", 200),
    art(unit("sky_dancer", "Sky Dancer", 3, 3, 3, "When summoned: If you've Gusted 2 or more enemies, draw 1.", kw=["elusive"],
             abilities=[ab("on_summon", [draw(1)], conditions=[at_least("gusted", 2)])]), "spiral", 190),
    art(unit("wind_monk", "Wind Monk", 5, 4, 4, "", kw=[GUST]), "spiral", 195),
    art(landmark("gale_shrine", "Gale Shrine", 4, "Round Start: Create an Updraft in hand.",
                 [ab("round_start", [create("base:updraft")])]), "spiral", 200),
    art(spell("great_typhoon", "Great Typhoon", 5, "slow", "Gust the strongest and the weakest enemy. Draw 1.",
              gust("strongest_enemy") + gust("weakest_enemy") + [draw(1)], champion_spell_of="base:hisoka"), "spiral", 195),
])
b1.EXTRA_ITEMS["hisoka"] = extra_items(("base:paper_kite", "Paper Kites"), ("base:updraft", "Updrafts"),
                                       ("base:sky_dancer", "Sky Dancers"), ("base:kite_runner", "Kite Runners"))
champion("hisoka", "Hisoka Tsumuji", "The Kite Warden", ISLES, "Tsumuji Cliffs",
         "On the windward cliffs Hisoka flies kites the size of houses. One tug of the line and the sea wind takes hold of "
         "whatever stands below, soldiers and siege towers alike, and sets them down somewhere far behind their own lines.",
         art(unit("hisoka", "Hisoka Tsumuji", 3, 3, 3, "Round Start: Grant your weakest ally +1|+0 this round. Level up: you've Gusted "
                  "5 enemies.", kw=["elusive", GUST],
                  abilities=[ab("round_start", [temp("weakest_ally", 1, 0)])],
                  champion=True, level_up={"counter": "gusted", "at_least": 5, "into": "base:hisoka_2"}), "spiral", 195),
         art(unit("hisoka_2", "Hisoka, Rider of the Gale", 3, 4, 4, "Round Start: Gust. "
                  "Level up: you've Gusted 9 enemies.", kw=["elusive", GUST],
                  abilities=[ab("round_start", gust(), conditions=[HAS_ENEMY])],
                  champion=True, token=True, level_up={"counter": "gusted", "at_least": 9, "into": "base:hisoka_3"}), "spiral", 195),
         art(unit("hisoka_3", "Hisoka, Master of the Sky Roads", 3, 6, 5, "Round Start: Gust and draw 1, then grant your allies "
                  "+1|+0 this round.", kw=["elusive", GUST],
                  abilities=[ab("round_start", gust() + [draw(1)], conditions=[HAS_ENEMY]),
                             ab("round_start", [temp("all_allies", 1, 0)])],
                  champion=True, token=True), "spiral", 195),
         deck({"base:hisoka": 2, "base:paper_kite": 3, "base:kite_runner": 3, "base:updraft": 3, "base:sky_dancer": 3,
               "base:wind_monk": 2, "base:gale_shrine": 1, "base:great_typhoon": 1}),
         power("relic_kite_line", "Silk Kite Line", "Hisoka only. Round Start: Grant your weakest ally Elusive this round.",
               [ab("round_start", [{"op": "grant_keyword", "target": "weakest_ally", "keyword": "elusive", "duration": "round"}])],
               rarity="epic"),
         [power("star_hisoka_1", "First Flight I", "Game Start: Create a Paper Kite in hand.", game_start_create("base:paper_kite")),
          power("star_hisoka_2", "Tailwind", "When you summon an Elusive ally, grant it +1|+0.",
                [ab("ally_summoned", [perm("event_unit", 1, 0)], conditions=[has_kw("elusive")])]),
          power("star_hisoka_3", "First Flight III", "Game Start: Create a Paper Kite and an Updraft in hand.",
                game_start_create("base:paper_kite", "base:updraft")),
          power("star_hisoka_4", "Known Winds", "Game Start: You've already Gusted 2 enemies.", [ab("game_start", [counter("gusted", 2)])]),
          power("star_hisoka_5", "Crosswind", "Round Start: Deal 1 to the weakest enemy.", [ab("round_start", [dmg("weakest_enemy", 1)])]),
          power("star_hisoka_6", "Gale Season", "Round Start: Gust (the weakest enemy returns to its owner's hand).",
                [ab("round_start", gust(), conditions=[HAS_ENEMY])])],
         "base:wind_monk", ("base:item_padded_vest", "Padded Vest (+0|+3) on Hisoka"), "base:great_typhoon",
         ["base:paper_kite", "base:updraft"],
         ("base:updraft", "base:item_thrift_rune", "Your Updrafts start with Thrift Rune (cost 1 less)"))

NEW_IDS = BATCH1_IDS | {x["id"] for x in CARDS + POWERS + RELICS + DECKS + CHAMPS + CONSTS + KEYWORDS}
b1.NEW_IDS = NEW_IDS
b1.FRAGMENT = FRAGMENT

if __name__ == "__main__":
    for kind, entries in [("cards", CARDS), ("powers", POWERS), ("relics", RELICS), ("decks", DECKS),
                          ("champions", CHAMPS), ("constellations", CONSTS), ("keywords", KEYWORDS)]:
        b1.write_fragment(kind, entries)
