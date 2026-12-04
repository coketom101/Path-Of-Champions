"""Expansion 1, batch 1 (content pack "expansion1"): three champions from docs/designs/champion_designs_pipeline2.md, designed
fresh (original names, numbers, text and looks; no card is a port of any existing game's card):
  Wynn Ashgrave (Knucklebone Crossing): push your luck to exactly 21 Fortune at Round End.
  Corwen and Ilka Brightwater (Twinholt): two champions in one deck; each levels from the deeds the other inspires.
  Orrin Sevenfold (Inkspire): mark seven different sigils twice each, then win when the Door opens.
The base game holds 40 champions; these live in the bundled pack content/packs/expansion1 (ids "expansion1:"), so they can be
switched off on the Packs screen. Base cards keep their "base:" ids. Writes its own fragment files
content/packs/expansion1/<kind>/expansion1_batch1.json. The JSON is the source of truth after tuning."""
import json
import os
import re
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from roster_batch5 import unit, spell, ab, power, counter, perm, temp, art  # noqa: E402
import roster_batch7 as b7  # noqa: E402
from roster_batch7 import cmp, grant, dmg, heal, draw, when, item  # noqa: E402

PACK = "expansion1"
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "content", "packs", PACK)
FRAGMENT = "expansion1_batch1.json"
CARDS, POWERS, RELICS, DECKS, CHAMPS, CONSTS = [], [], [], [], [], []
b7.CARDS, b7.POWERS, b7.RELICS, b7.DECKS, b7.CHAMPS, b7.CONSTS = CARDS, POWERS, RELICS, DECKS, CHAMPS, CONSTS
champion = b7.champion


def c(name):
    return {"counter": name}


def reset(name):
    return counter(name, {"sub": [0, c(name)]})


def token_power(id, name, text, abilities):
    p = power(id, name, text, abilities)
    p["token"] = True
    POWERS.append(p)
    return p


# ---------- Wynn Ashgrave (Knucklebone Crossing): hit exactly 21 ----------
FORTUNE, JACKPOTS = "fortune", "jackpots"
IS_UNIT = {"type": "event_card_type", "card_type": "unit"}
WYNN_2_ON = {"type": "champion_on_board", "card": "base:wynn_2"}
token_power("power_the_table", "The Table",
            "Round End: exactly 21 Fortune is a Jackpot (deal 5 to the enemy Nexus, draw 2, allies get +1|+1, or +3|+3 with levelled Wynn). "
            "Over 21 is a Bust (pay 2 from your Nexus). Either way Fortune goes back to 0. Levelled Wynn on the board after 4 Jackpots: "
            "you win.",
            [ab("round_end", [dmg("enemy_nexus", 5), draw(2), counter(JACKPOTS), perm("all_allies", 1, 1), when(perm("all_allies", 2, 2), [WYNN_2_ON]),
                              reset(FORTUNE)], conditions=[cmp(c(FORTUNE), "==", 21)]),
             ab("round_end", [dmg("own_nexus", {"min": [2, {"sub": [{"nexus": "own"}, 1]}]}), reset(FORTUNE)],
                conditions=[cmp(c(FORTUNE), ">", 21)]),
             ab("round_end", [{"op": "win_game", "reason": "the house pays out"}],
                conditions=[cmp(c(JACKPOTS), ">=", 4), WYNN_2_ON])])
ROLL = counter(FORTUNE, {"random": [1, 3]})
# Wynn's own last throw resolves before the Table (units before powers): 17 to 20 becomes 21 on a coin flip.
LAST_THROW = ab("round_end", [counter(FORTUNE, {"sub": [21, c(FORTUNE)]})],
                conditions=[cmp(c(FORTUNE), ">=", 17), cmp(c(FORTUNE), "<=", 20), {"type": "chance", "percent": 50}])
CARDS.extend([
    art(spell("loaded_bone", "Loaded Bone", 0, "burst", "Add 1 Fortune.", [counter(FORTUNE)]), "skull", 40),
    art(spell("double_or_nothing", "Double or Nothing", 1, "burst", "If your Fortune is 10 or less, double it. Otherwise draw 1.",
              [when(counter(FORTUNE, c(FORTUNE)), [cmp(c(FORTUNE), "<=", 10)]), when(draw(1), [cmp(c(FORTUNE), ">", 20)])]), "spiral", 45),
    art(spell("fold", "Fold", 1, "burst", "If your Fortune is over 21, set it to 0. Draw 1.", [when(reset(FORTUNE), [cmp(c(FORTUNE), ">", 21)]), draw(1)]),
        "skull", 30),
    art(unit("bonecaster_apprentice", "Bonecaster Apprentice", 2, 2, 3, "When summoned: Add 1 to 6 Fortune at random.",
             abilities=[ab("on_summon", [counter(FORTUNE, {"random": [1, 6]})])]), "eye", 35),
    art(unit("high_roller", "High Roller", 4, 4, 5, "When summoned: If your Fortune is 15 or more, grant me +3|+0 and Overwhelm.",
             abilities=[ab("on_summon", [perm("self", 3, 0), grant("self", "overwhelm")], conditions=[cmp(c(FORTUNE), ">=", 15)])]),
        "crown", 45),
])
champion("wynn", "Wynn Ashgrave", "Bone-Caster", "Knucklebone Crossing",
         "Wynn reads the future in thrown knucklebones and has never been wrong about the odds. She has only ever been wrong about what "
         "she was willing to bet.", {"adventures_won": 2},
         art(unit("wynn", "Wynn Ashgrave", 2, 3, 3,
                  "When summoned: Open the Table. When you play a card, add 1 to 3 Fortune at random. Round End: at 17 to 20 Fortune, flip a coin; "
                  "on heads it becomes 21. Level up: a Jackpot.",
                  abilities=[ab("on_summon", [{"op": "gain_power", "power_id": "base:power_the_table", "unique": True}]),
                             ab("card_played", [ROLL]), LAST_THROW],
                  champion=True, level_up={"counter": JACKPOTS, "at_least": 1, "into": "base:wynn_2"}), "skull", 40),
         art(unit("wynn_2", "Wynn, the House Always Wins", 2, 5, 5,
                  "When you play a card, add 1 to 3 Fortune at random. Round End: at 17 to 20 Fortune, flip a coin; on heads it becomes 21. "
                  "Jackpots grant your allies +3|+3 instead of +1|+1. "
                  "With 4 Jackpots, you win at Round End.",
                  abilities=[ab("on_summon", [{"op": "gain_power", "power_id": "base:power_the_table", "unique": True}]),
                             ab("card_played", [ROLL]), LAST_THROW],
                  champion=True, token=True), "skull", 40),
         {"base:wynn": 2, "base:loaded_bone": 3, "base:double_or_nothing": 2, "base:fold": 2, "base:bonecaster_apprentice": 3,
          "base:high_roller": 2, "base:recruit": 2, "base:duelist": 2, "base:troll": 2, "base:shieldbearer": 3, "base:bolt": 2, "base:scribe": 2},
         power("relic_lucky_knucklebone", "Lucky Knucklebone", "Wynn only. Round Start: If your Fortune is 18 or more, set it to 20.",
               [ab("round_start", [counter(FORTUNE, {"sub": [20, c(FORTUNE)]})],
                   conditions=[cmp(c(FORTUNE), ">=", 18), cmp(c(FORTUNE), "<=", 21)])], rarity="epic"),
         [power("star_wynn_1", "Lucky Start I", "Game Start: Add 5 Fortune.", [ab("game_start", [counter(FORTUNE, 5)])]),
          power("star_wynn_3", "Lucky Start III", "Game Start: Add 5 Fortune and create a Loaded Bone in hand.",
                [ab("game_start", [counter(FORTUNE, 5), {"op": "create", "card": "base:loaded_bone"}])]),
          power("star_wynn_6", "Close Enough", "Round End: If your Fortune is 19 or 20, deal 3 to the enemy Nexus and set Fortune to 0.",
                [ab("round_end", [dmg("enemy_nexus", 3), reset(FORTUNE)], conditions=[cmp(c(FORTUNE), ">=", 19), cmp(c(FORTUNE), "<=", 20)])])],
         "base:bonecaster_apprentice", ("base:item_swift_greaves", "Swift Greaves"), "base:double_or_nothing", "base:power_quick_study",
         ["base:bonecaster_apprentice", "base:loaded_bone"],
         ("base:fold", "base:item_thrift_rune", "Your Folds start with Thrift Rune (cost 0)"))

# ---------- Corwen and Ilka Brightwater (Twinholt): two halves of one crown ----------
GUARD, HUNT = "guard", "hunt"
ILKA_ON = {"type": "any", "conditions": [{"type": "champion_on_board", "card": "base:ilka"},
                                         {"type": "champion_on_board", "card": "base:ilka_2"}]}
CORWEN_ON = {"type": "any", "conditions": [{"type": "champion_on_board", "card": "base:corwen"},
                                           {"type": "champion_on_board", "card": "base:corwen_2"}]}
BOTH_LEVELLED = [{"type": "champion_on_board", "card": "base:corwen_2"}, {"type": "champion_on_board", "card": "base:ilka_2"}]
TOGETHER = ab("round_start", [temp("ally_champions", 2, 2)], conditions=BOTH_LEVELLED)
ilka = art(unit("ilka", "Ilka Brightwater", 3, 3, 2, "When an ally strikes the enemy Nexus, add 1 Hunt. Level up: 4 Guard.",
                kw=["quick_attack"], abilities=[ab("ally_strikes_nexus", [counter(HUNT)])],
                champion=True, level_up={"counter": GUARD, "at_least": 4, "into": "base:ilka_2"}), "claw", 215)
ilka_2 = art(unit("ilka_2", "Ilka, Rider of the Gate", 3, 5, 3,
                  "When an ally strikes the enemy Nexus, add 1 Hunt and deal 1 more to it. When I strike the enemy Nexus, grant your champions "
                  "+1|+1. Round Start: if both twins are levelled, they get +2|+2 this round.", kw=["quick_attack", "elusive"],
                  abilities=[ab("ally_strikes_nexus", [counter(HUNT), dmg("enemy_nexus", 1)]),
                             ab("on_nexus_strike", [perm("ally_champions", 1, 1)]), TOGETHER],
                  champion=True, token=True), "claw", 215)
CARDS.extend([ilka, ilka_2])
CARDS.extend([
    art(spell("call_of_the_twins", "Call of the Twins", 3, "slow", "Draw Corwen and Ilka from your deck.",
              [draw(1, "base:corwen"), draw(1, "base:ilka")]), "crown", 210),
    art(spell("half_crown_vow", "Half-Crown Vow", 2, "burst", "Grant an ally +1|+3 this round. If both twins are on the board, draw 1.",
              [temp("chosen", 1, 3), when(draw(1), [ILKA_ON, CORWEN_ON])], "ally_unit"), "crown", 200),
    art(spell("twin_arrows", "Twin Arrows", 2, "fast", "Deal 2 to an enemy. If Ilka is on the board, deal 3 instead.",
              [when(dmg("chosen", 2), [{"type": "not", "condition": ILKA_ON}]), when(dmg("chosen", 3), [ILKA_ON])], "enemy_unit"), "blade", 215),
    art(unit("twinholt_shieldmaiden", "Twinholt Shieldmaiden", 2, 1, 4, "When I block, add 1 Guard.", kw=["tough"],
             abilities=[ab("on_block", [counter(GUARD)])]), "banner", 205),
    art(unit("hunt_sworn_ranger", "Hunt-Sworn Ranger", 3, 3, 2, "", kw=["elusive"]), "claw", 220),
])
champion("twins", "Corwen and Ilka", "Split Crown", "Twinholt",
         "The crown of Twinholt could only go to one of the twins, so their mother broke it in half. Corwen wears the half that guards the "
         "gate. Ilka wears the half that rides out from it. Neither has ever needed the whole thing.", {"adventures_won": 3},
         art(unit("corwen", "Corwen Brightwater", 4, 2, 6, "When an ally blocks, grant it +0|+2 this round and add 1 Guard. Level up: 4 Hunt.",
                  kw=["tough"], abilities=[ab("ally_blocks", [temp("event_unit", 0, 2), counter(GUARD)])],
                  champion=True, level_up={"counter": HUNT, "at_least": 4, "into": "base:corwen_2"}), "banner", 210),
         art(unit("corwen_2", "Corwen, Warden of the Gate", 4, 4, 8,
                  "When an ally blocks, grant it +1|+2 this round and add 1 Guard. When Ilka is summoned, give her Barrier this round. "
                  "Round Start: if both twins are levelled, they get +2|+2 this round.", kw=["tough"],
                  abilities=[ab("ally_blocks", [temp("event_unit", 1, 2), counter(GUARD)]),
                             ab("ally_summoned", [grant("event_unit", "barrier", "round")],
                                conditions=[{"type": "any", "conditions": [{"type": "event_card_is", "card": "base:ilka"},
                                                                          {"type": "event_card_is", "card": "base:ilka_2"}]}]),
                             TOGETHER],
                  champion=True, token=True), "banner", 210),
         {"base:corwen": 2, "base:ilka": 2, "base:call_of_the_twins": 2, "base:half_crown_vow": 3, "base:twin_arrows": 3,
          "base:twinholt_shieldmaiden": 3, "base:hunt_sworn_ranger": 3, "base:shieldbearer": 2, "base:moth": 2, "base:reef_runner": 2,
          "base:greyhollow_sentinel": 2, "base:ward": 2},
         power("relic_broken_circlet", "Broken Circlet", "The twins only. Game Start: Add 1 Guard and 1 Hunt.",
               [ab("game_start", [counter(GUARD), counter(HUNT)])], rarity="epic"),
         [power("star_twins_1", "Bond I", "Game Start: Draw Ilka from your deck.", [ab("game_start", [draw(1, "base:ilka")])]),
          power("star_twins_3", "Bond III", "Game Start: Draw Corwen and Ilka from your deck.",
                [ab("game_start", [draw(1, "base:corwen"), draw(1, "base:ilka")])]),
          power("star_twins_6", "One Crown", "Round Start: If both twins are on the board, grant them +2|+2.",
                [ab("round_start", [perm("ally_champions", 2, 2)], conditions=[ILKA_ON, CORWEN_ON])])],
         "base:twinholt_shieldmaiden", ("base:item_padded_vest", "Padded Vest on Corwen, Gale Boots on Ilka"), "base:half_crown_vow",
         "base:power_war_banner", ["base:twinholt_shieldmaiden", "base:half_crown_vow"],
         ("base:twin_arrows", "base:item_spark_rune", "Your Twin Arrows start with Spark Rune (also deal 1 to the enemy Nexus)"))
# Both twins get the star 4 item and the level 13 Crest.
CONSTS[-1]["nodes"][3]["effect"]["items"].append(item("base:ilka", "base:item_gale_boots"))
CHAMPS[-1]["level_rewards"][2]["reward"]["items"].append(item("base:ilka", "base:item_champions_crest"))
CHAMPS[-1]["level_rewards"][2]["text"] = "Corwen and Ilka start with Champion's Crest (+1|+1 and Tough)"

# ---------- Orrin Sevenfold (Inkspire): seven sigils, one door ----------
MARKS = "marks"
SIGILS = [("blood", "ally_kills", []), ("ward", "ally_blocks", []), ("ember", "spell_cast", []), ("tide", "you_heal", []),
          ("crown", "card_played", [{"type": "event_unit_is_champion"}]), ("star", "ally_strikes_nexus", []), ("ash", "ally_dies", [])]


def mark(sigil):
    return [when(counter(MARKS), [cmp(c("sigil_" + sigil), "<=", 1)]), when(counter("sigil_" + sigil), [cmp(c("sigil_" + sigil), "<=", 1)])]


token_power("power_the_door", "The Unfinished Door",
            "Seven sigils, each marked twice: Blood (an ally kills), Ward (an ally blocks), Ember (you cast a spell), Tide (you heal), "
            "Crown (you play a champion), Star (an ally strikes the enemy Nexus) and Ash (an ally dies).",
            [ab(trigger, [counter(MARKS), counter("sigil_" + s)], conditions=[cmp(c("sigil_" + s), "<=", 1)] + extra)
             for s, trigger, extra in SIGILS])
WET_INK = {"op": "choose_random", "options": [mark(s) for s, _, _ in SIGILS]}
CARDS.extend([
    art(spell("wet_ink", "Wet Ink", 0, "burst", "Mark a random sigil (nothing if it is already full).", [WET_INK]), "spiral", 210),
    art(unit("inkblade_duelist", "Inkblade Duelist", 2, 3, 2, "", kw=["challenger"]), "blade", 220),
    art(spell("salve_seal", "Salve Seal", 2, "burst", "Heal an ally 2 and your Nexus 2.", [heal("chosen", 2), heal("own_nexus", 2)], "ally_unit"),
        "lantern", 180),
    art(unit("ink_shade", "Ink Shade", 1, 1, 1, "", kw=["ephemeral"], token=True), "skull", 210),
    art(spell("ash_seal", "Ash Seal", 1, "burst", "Summon an Ink Shade (1|1 Ephemeral). Create a Wet Ink in hand.",
              [{"op": "summon", "card": "base:ink_shade"}, {"op": "create", "card": "base:wet_ink"}]), "skull", 210),
    art(unit("doorframe_golem", "Doorframe Golem", 5, 4, 6, "When summoned: If 6 or more marks are set, grant me +3|+3 and Barrier.",
             kw=["tough"], abilities=[ab("on_summon", [perm("self", 3, 3), grant("self", "barrier")], conditions=[cmp(c(MARKS), ">=", 6)])]),
        "anvil", 215),
])
OPEN_DOOR = {"op": "gain_power", "power_id": "base:power_the_door", "unique": True}
champion("orrin", "Orrin Sevenfold", "Sigil-Scribe", "Inkspire",
         "Orrin is copying a door into the world, one sigil at a time. Each sigil can only be set by a different kind of deed. Nobody knows "
         "what is on the other side. Orrin says that is the point of doors.", {"adventures_won": 4},
         art(unit("orrin", "Orrin Sevenfold", 4, 4, 6, "When summoned: Begin the Door. Level up: 7 marks.",
                  abilities=[ab("on_summon", [OPEN_DOOR])],
                  champion=True, level_up={"counter": MARKS, "at_least": 7, "into": "base:orrin_2"}), "spiral", 210),
         art(unit("orrin_2", "Orrin, the Door Ajar", 4, 6, 8,
                  "Round Start: If 12 or more marks are set, grant me Barrier this round. Round End: If all 14 marks are set, you win.",
                  abilities=[ab("on_summon", [OPEN_DOOR]),
                             ab("round_start", [grant("self", "barrier", "round")], conditions=[cmp(c(MARKS), ">=", 12)]),
                             ab("round_end", [{"op": "win_game", "reason": "the door opens"}], conditions=[cmp(c(MARKS), ">=", 14)])],
                  champion=True, token=True), "spiral", 210),
         {"base:orrin": 2, "base:wet_ink": 3, "base:inkblade_duelist": 3, "base:salve_seal": 3, "base:ash_seal": 2, "base:doorframe_golem": 2,
          "base:shieldbearer": 3, "base:troll": 2, "base:bolt": 2, "base:scribe": 2, "base:greyhollow_sentinel": 2, "base:spark": 2},
         power("relic_gilded_stylus", "Gilded Stylus", "Orrin only. Game Start: Create a Wet Ink in hand. Round Start: If 7 or more marks are "
               "set, draw 1 (once).",
               [ab("game_start", [{"op": "create", "card": "base:wet_ink"}]),
                ab("round_start", [draw(1)], conditions=[cmp(c(MARKS), ">=", 7)], restriction={"per_game": 1})], rarity="epic"),
         [power("star_orrin_1", "First Strokes I", "Game Start: Begin the Door.", [ab("game_start", [OPEN_DOOR])]),
          power("star_orrin_3", "First Strokes III", "Game Start: Begin the Door and mark a random sigil.",
                [ab("game_start", [OPEN_DOOR, WET_INK])]),
          power("star_orrin_6", "The Door Opens", "Round Start: If 12 or more marks are set, grant your champions Barrier this round.",
                [ab("round_start", [grant("ally_champions", "barrier", "round")], conditions=[cmp(c(MARKS), ">=", 12)])])],
         "base:salve_seal", ("base:item_spellward_charm", "Spellward Charm"), "base:wet_ink", "base:power_quick_study",
         ["base:inkblade_duelist", "base:wet_ink"],
         ("base:wet_ink", "base:item_insight_rune", "Your Wet Inks start with Insight Rune (also draw 1)"))

# The nine broad regions (tools/regional_cards_batch1.py); the champion's own land stays as its homeland.
REGION_OF = {"wynn": "Crimson Reach", "twins": "Iron Dominion", "orrin": "Starweald"}
for ch in CHAMPS:
    ch["homeland"] = ch["region"]
    ch["region"] = REGION_OF[ch["id"].split("champ_")[1]]

# Everything this batch made moves to the pack's own ids; base cards and items keep theirs.
NEW_IDS = {x["id"] for x in CARDS + POWERS + RELICS + DECKS + CHAMPS + CONSTS}


def to_pack(entries):
    text = json.dumps(entries)
    text = re.sub(r'"base:([a-z0-9_]+)"', lambda m: '"%s:%s"' % (PACK, m.group(1)) if "base:" + m.group(1) in NEW_IDS else m.group(0), text)
    return json.loads(text)


def write_fragment(kind, entries):
    os.makedirs(os.path.join(OUT, kind), exist_ok=True)
    path = os.path.join(OUT, kind, FRAGMENT)
    json.dump({"schema_version": 1, kind: to_pack(entries)}, open(path, "w"), indent=2, ensure_ascii=False)
    open(path, "a").write("\n")
    print(path, len(entries))


if __name__ == "__main__":
    for kind, entries in [("cards", CARDS), ("powers", POWERS), ("relics", RELICS), ("decks", DECKS), ("champions", CHAMPS),
                          ("constellations", CONSTS)]:
        write_fragment(kind, entries)
