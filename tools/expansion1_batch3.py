"""Expansion 1, batch 3 (content pack "expansion1"): three new original champions, designed fresh for archetypes the roster
did not have yet (no card is a port of any existing game's card):
  Dagny Hornblow (Shattered Steppe): attack twice in a round (Rally); counters attacks / attacks_round.
  Quenna Halloway (Ketchwater): Mark enemies (Vulnerable); a marked enemy's death pays a Bounty in adventure gold (op gain_gold).
  Juniper Quickwick (Scraphollow): play three or more cards in a round.
Writes its own fragment files content/packs/expansion1/<kind>/expansion1_batch3.json. The JSON is the source of truth after tuning."""
import json
import os
import re
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from roster_batch5 import unit, spell, ab, power, counter, perm, temp, art  # noqa: E402
import roster_batch7 as b7  # noqa: E402
from roster_batch7 import cmp, grant, dmg, heal, draw, when  # noqa: E402

PACK = "expansion1"
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "content", "packs", PACK)
FRAGMENT = "expansion1_batch3.json"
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


def create(card):
    return {"op": "create", "card": card}


# ---------- Dagny Hornblow (Shattered Steppe): the second charge ----------
SECOND = cmp(c("attacks_round"), ">=", 2)
CARDS.extend([
    art(unit("horn_bearer", "Horn-Bearer", 1, 1, 1, "Last Breath: Rally.", abilities=[ab("on_death", [{"op": "rally"}])]), "banner", 15),
    art(unit("steppe_outrider", "Steppe Outrider", 2, 2, 2, "", kw=["scout"]), "claw", 25),
    art(unit("second_wave_lancer", "Second-Wave Lancer", 3, 3, 4, "When I attack, if you have already attacked this round, grant me +2|+1 "
             "and Overwhelm this round.",
             abilities=[ab("on_attack", [temp("self", 2, 1), grant("self", "overwhelm", "round")], conditions=[SECOND])]), "blade", 20),
    art(spell("call_the_riders", "Call the Riders", 3, "slow", "Summon two Horn-Bearers.",
              [{"op": "summon", "card": "base:horn_bearer", "count": 2}]), "banner", 15),
    art(spell("sound_the_horn", "Sound the Horn", 5, "slow", "Grant your allies +1|+1 this round. Rally.",
              [temp("all_allies", 1, 1), {"op": "rally"}]), "banner", 30),
])
champion("dagny", "Dagny Hornblow", "Twice-Charging Horn", "Shattered Steppe",
         "Dagny's riders have a saying: the first charge is for the enemy, the second is for the songs. She has never let a song go unwritten.",
         {"adventures_won": 2},
         art(unit("dagny", "Dagny Hornblow", 3, 3, 4, "When I attack, grant your allies +1|+0 this round and add 1 Gallop. Level up: 2 Gallops.",
                  abilities=[ab("on_attack", [temp("all_allies", 1, 0), counter("gallops")])],
                  champion=True, level_up={"counter": "gallops", "at_least": 2, "into": "base:dagny_2"}), "banner", 25),
         art(unit("dagny_2", "Dagny, Thunder of the Steppe", 3, 5, 5, "When I attack, grant your allies +1|+0 this round. The first time I "
                  "attack each round, Rally.",
                  abilities=[ab("on_attack", [temp("all_allies", 1, 0)]), ab("on_attack", [{"op": "rally"}], restriction={"per_round": 1})],
                  champion=True, token=True), "banner", 25),
         {"base:dagny": 2, "base:horn_bearer": 3, "base:steppe_outrider": 3, "base:second_wave_lancer": 3, "base:call_the_riders": 2,
          "base:sound_the_horn": 2, "base:duelist": 3, "base:troll": 2, "base:recruit": 2, "base:skirmisher": 3, "base:bolt": 2},
         power("relic_cracked_war_horn", "Cracked War Horn", "Dagny only. Game Start: Summon a Horn-Bearer. The first time an ally attacks "
               "in your second attack of a round, draw 1.",
               [ab("game_start", [{"op": "summon", "card": "base:horn_bearer"}]),
                ab("ally_attacks", [draw(1)], conditions=[SECOND], restriction={"per_round": 1})], rarity="epic"),
         [power("star_dagny_1", "Hoofbeats I", "Game Start: Summon a Horn-Bearer.", [ab("game_start", [{"op": "summon", "card": "base:horn_bearer"}])]),
          power("star_dagny_3", "Hoofbeats III", "Game Start: Summon a Horn-Bearer and a Steppe Outrider.",
                [ab("game_start", [{"op": "summon", "card": "base:horn_bearer"}, {"op": "summon", "card": "base:steppe_outrider"}])]),
          power("star_dagny_6", "Endless Charge", "When an ally attacks in your second attack of a round, grant it +1|+1.",
                [ab("ally_attacks", [perm("event_unit", 1, 1)], conditions=[SECOND])])],
         "base:second_wave_lancer", ("base:item_swift_greaves", "Swift Greaves"), "base:sound_the_horn", "base:power_war_banner",
         ["base:horn_bearer", "base:steppe_outrider"],
         ("base:sound_the_horn", "base:item_thrift_rune", "Your Sound the Horns start with Thrift Rune (cost 1 less)"))

# ---------- Quenna Halloway (Ketchwater): bounties ----------
MARKED = {"type": "event_unit_has_keyword", "keyword": "vulnerable"}
QUENNA_ON = {"type": "any", "conditions": [{"type": "champion_on_board", "card": "base:quenna"},
                                           {"type": "champion_on_board", "card": "base:quenna_2"}]}


def mark(target):
    return grant(target, "vulnerable")


def gold(n):
    return {"op": "gain_gold", "amount": n}


BOUNTY = [gold(2), counter("bounties")]
CARDS.extend([
    art(spell("wanted_poster", "Wanted Poster", 1, "burst", "Mark an enemy (Vulnerable). Draw 1.", [mark("chosen"), draw(1)], "enemy_unit"),
        "eye", 35),
    art(unit("tracker_hound", "Tracker Hound", 2, 2, 2, "When summoned: Mark the weakest enemy (Vulnerable).",
             abilities=[ab("on_summon", [mark("weakest_enemy")])]), "claw", 30),
    art(spell("snare_line", "Snare Line", 2, "fast", "Stun an enemy and Mark it (Vulnerable).",
              [{"op": "stun", "target": "chosen"}, mark("chosen")], "enemy_unit"), "eye", 40),
    art(spell("dead_or_alive", "Dead or Alive", 3, "slow", "Deal 4 to an enemy and Mark it (Vulnerable).",
              [dmg("chosen", 4), mark("chosen")], "enemy_unit"), "blade", 35),
    art(unit("bounty_collector", "Bounty Collector", 4, 4, 5, "When a marked (Vulnerable) enemy dies, grant me +1|+1.",
             abilities=[ab("enemy_dies", [perm("self", 1, 1)], conditions=[MARKED])]), "crown", 40),
])
champion("quenna", "Quenna Halloway", "Bounty Writ", "Ketchwater",
         "Quenna reads every wanted poster in the harbour twice: once for the reward, once for the spelling. She has never brought anyone "
         "in under the wrong name.", {"adventures_won": 2},
         art(unit("quenna", "Quenna Halloway", 3, 3, 4, "When summoned and at Round Start: Mark the strongest enemy (Vulnerable). When a "
                  "marked enemy dies, collect a Bounty: 2 adventure gold (paid if you win). Level up: 2 Bounties.",
                  abilities=[ab("on_summon", [mark("strongest_enemy")]), ab("round_start", [mark("strongest_enemy")]),
                             ab("enemy_dies", BOUNTY, conditions=[MARKED])],
                  champion=True, level_up={"counter": "bounties", "at_least": 2, "into": "base:quenna_2"}), "eye", 35),
         art(unit("quenna_2", "Quenna, Every Name Collected", 3, 5, 5, "Round Start: Mark the strongest enemy. When a marked enemy dies, "
                  "collect a Bounty (2 adventure gold), draw 1 and grant me +1|+1.",
                  abilities=[ab("round_start", [mark("strongest_enemy")]), ab("enemy_dies", BOUNTY + [draw(1), perm("self", 1, 1)], conditions=[MARKED])],
                  champion=True, token=True), "eye", 35),
         {"base:quenna": 2, "base:wanted_poster": 3, "base:tracker_hound": 3, "base:snare_line": 2, "base:dead_or_alive": 2,
          "base:bounty_collector": 2, "base:duelist": 3, "base:troll": 2, "base:shieldbearer": 2, "base:recruit": 2,
          "base:greyhollow_sentinel": 2, "base:bolt": 2},
         power("relic_brass_bounty_ledger", "Brass Bounty Ledger", "Quenna only. While Quenna is on the board, Bounties pay 2 more gold and "
               "heal your Nexus 1.", [ab("enemy_dies", [gold(2), heal("own_nexus", 1)], conditions=[MARKED, QUENNA_ON])], rarity="epic"),
         [power("star_quenna_1", "Price on Their Head I", "When a marked enemy dies, gain 1 adventure gold.",
                [ab("enemy_dies", [gold(1)], conditions=[MARKED])]),
          power("star_quenna_3", "Price on Their Head III", "When a marked enemy dies, gain 1 adventure gold and draw 1 (once a round).",
                [ab("enemy_dies", [gold(1)], conditions=[MARKED]), ab("enemy_dies", [draw(1)], conditions=[MARKED], restriction={"per_round": 1})]),
          power("star_quenna_6", "Open Season", "Round Start: Mark the strongest and the weakest enemy.",
                [ab("round_start", [mark("strongest_enemy"), mark("weakest_enemy")])])],
         "base:tracker_hound", ("base:item_duelists_ribbon", "Duelist's Ribbon"), "base:wanted_poster", "base:power_quick_study",
         ["base:tracker_hound", "base:wanted_poster"],
         ("base:wanted_poster", "base:item_insight_rune", "Your Wanted Posters start with Insight Rune (also draw 1)"))

# ---------- Juniper Quickwick (Scraphollow): three cards a round ----------
THIRD = cmp(c("cards_played_round"), ">=", 3)
FOURTH_ON = cmp(c("cards_played_round"), ">=", 4)
CARDS.extend([
    art(spell("spare_cog", "Spare Cog", 0, "burst", "Grant an ally +1|+1 this round.", [temp("chosen", 1, 1)], "ally_unit"), "anvil", 45),
    art(spell("clockspring", "Clockspring", 1, "burst", "Refill 2 mana.", [{"op": "refill_mana", "amount": 2}]), "spiral", 50),
    art(unit("wind_up_sparrow", "Wind-Up Sparrow", 1, 1, 2, "When summoned: If this is your 3rd or later card this round, grant me +2|+2.",
             abilities=[ab("on_summon", [perm("self", 2, 2)], conditions=[THIRD])]), "spiral", 45),
    art(unit("gearwork_tinkerer", "Gearwork Tinkerer", 2, 2, 2, "When summoned: Create a Spare Cog in hand.",
             abilities=[ab("on_summon", [create("base:spare_cog")])]), "anvil", 40),
    art(spell("overclock", "Overclock", 3, "slow", "Draw 2. They cost 1 less.",
              [draw(1), {"op": "reduce_cost", "cards": "newest_hand_card", "amount": 1},
               draw(1), {"op": "reduce_cost", "cards": "newest_hand_card", "amount": 1}]), "spiral", 55),
])
champion("juniper", "Juniper Quickwick", "Springwound Tinker", "Scraphollow",
         "Juniper builds clockwork faster than she can name it, which is why half of Scraphollow's machines are called 'that one'. "
         "She works best with both hands, a mouthful of screws and no time at all.", {"adventures_won": 2},
         art(unit("juniper", "Juniper Quickwick", 2, 2, 3, "When you play your 3rd card in a round: grant me +2|+1, draw 1 and add 1 Flurry "
                  "(once a round). Level up: 3 Flurries.",
                  abilities=[ab("card_played", [perm("self", 2, 1), draw(1), counter("flurries")], conditions=[THIRD], restriction={"per_round": 1})],
                  champion=True, level_up={"counter": "flurries", "at_least": 3, "into": "base:juniper_2"}), "spiral", 45),
         art(unit("juniper_2", "Juniper, the Mainspring", 2, 5, 4, "When you play your 3rd card in a round: draw 1 and deal 2 to the enemy "
                  "Nexus (once a round). Each card you play after that this round deals 1 to a random enemy.",
                  abilities=[ab("card_played", [draw(1), dmg("enemy_nexus", 2)], conditions=[THIRD], restriction={"per_round": 1}),
                             ab("card_played", [dmg("random_enemy", 1)], conditions=[FOURTH_ON])],
                  champion=True, token=True), "spiral", 45),
         {"base:juniper": 2, "base:spare_cog": 3, "base:clockspring": 2, "base:wind_up_sparrow": 3, "base:gearwork_tinkerer": 3,
          "base:overclock": 2, "base:spark": 3, "base:recruit": 3, "base:duelist": 2, "base:scribe": 2, "base:troll": 2},
         power("relic_pocket_mainspring", "Pocket Mainspring", "Juniper only. Round Start: Create a Spare Cog in hand.",
               [ab("round_start", [create("base:spare_cog")])], rarity="epic"),
         [power("star_juniper_1", "Wound Tight I", "Game Start: Create a Spare Cog in hand.", [ab("game_start", [create("base:spare_cog")])]),
          power("star_juniper_3", "Wound Tight III", "Game Start: Create a Spare Cog and a Clockspring in hand.",
                [ab("game_start", [create("base:spare_cog"), create("base:clockspring")])]),
          power("star_juniper_6", "Perpetual Motion", "When you play your 4th card in a round, refill 2 mana (once a round).",
                [ab("card_played", [{"op": "refill_mana", "amount": 2}], conditions=[FOURTH_ON], restriction={"per_round": 1})])],
         "base:wind_up_sparrow", ("base:item_gale_boots", "Gale Boots"), "base:overclock", "base:power_mana_well",
         ["base:gearwork_tinkerer", "base:spare_cog"],
         ("base:overclock", "base:item_thrift_rune", "Your Overclocks start with Thrift Rune (cost 1 less)"))

# The nine broad regions (tools/regional_cards_batch1.py); the champion's own land stays as its homeland.
REGION_OF = {"dagny": "Crimson Reach", "quenna": "Saltspire", "juniper": "Gearhaven"}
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
