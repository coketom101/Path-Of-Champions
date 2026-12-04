"""Expansion 1, batch 2 (content pack "expansion1"): three champions from docs/designs/champion_designs_pipeline2.md, designed
fresh (original names, numbers, text and looks; no card is a port of any existing game's card):
  Severine Marrow (Tithemarket): Pacts give a strong effect now and a Debt power that hurts until you repay it.
  Nim, the Unfinished (Potter's Deep): learns the keywords of enemies that die near it, for the whole adventure.
  Sola Brindlethorn (Graftholm): Graft one ally into another (op graft), keeping both units' stats and keywords.
Writes its own fragment files content/packs/expansion1/<kind>/expansion1_batch2.json (ids "expansion1:"; base cards keep "base:").
The JSON is the source of truth after tuning."""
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
FRAGMENT = "expansion1_batch2.json"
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


# ---------- Severine Marrow (Tithemarket): borrow power now, pay it back later ----------
DEBTS = ["blood", "hunger", "stone"]
OWED = {"add": [c("owes_" + x) for x in DEBTS]}
SEV2_ON = {"type": "champion_on_board", "card": "base:severine_2"}
PAY2 = dmg("own_nexus", {"min": [1, {"sub": [{"nexus": "own"}, 1]}]})
DRAWBACK = {"blood": [PAY2], "hunger": [{"op": "discard", "amount": 1, "pick": "cheapest"}], "stone": [dmg("weakest_ally", 1)]}


def owes(x):
    return cmp(c("owes_" + x), ">=", 1)


def repay(x):
    """Removes the Debt, keeps an Oath (Severine's level-up) and, with levelled Severine out, heals 3."""
    return [{"op": "lose_power", "power_id": "base:debt_" + x}, counter("oaths_kept"), when(heal("own_nexus", 3), [SEV2_ON]),
            reset("owes_" + x)]


def take(x):
    """Take a Debt. Debts are unique: one you already owe charges its drawback once, now, instead."""
    free = [cmp(c("owes_" + x), "<=", 0)]
    return ([counter("debts_taken")] + [when(e, [owes(x)]) for e in DRAWBACK[x]] +
            [when({"op": "gain_power", "power_id": "base:debt_" + x, "unique": True}, free), when(counter("owes_" + x), free)])


token_power("debt_blood", "Debt of Blood", "Round Start: Pay 1 from your Nexus (never below 1). Repaid when an ally kills a unit.",
            [ab("round_start", [PAY2], conditions=[owes("blood")]), ab("ally_kills", repay("blood"), conditions=[owes("blood")])])
token_power("debt_hunger", "Debt of Hunger", "Round Start: Discard your cheapest card. Repaid when you play your 3rd card in a round.",
            [ab("round_start", DRAWBACK["hunger"], conditions=[owes("hunger")]),
             ab("card_played", repay("hunger"), conditions=[owes("hunger"), cmp(c("cards_played_round"), ">=", 3)])])
token_power("debt_stone", "Debt of Stone", "Round End: Deal 1 to your weakest ally. Repaid when an ally blocks.",
            [ab("round_end", DRAWBACK["stone"], conditions=[owes("stone")]), ab("ally_blocks", repay("stone"), conditions=[owes("stone")])])
SETTLE = []
for x in DEBTS:
    SETTLE += [when(e, [owes(x)]) for e in repay(x)]
PACTS = ["base:pact_of_blades", "base:pact_of_plenty", "base:pact_of_stone"]
FREE_PACT = {"op": "choose_random", "options": [[create(p), {"op": "reduce_cost", "cards": "newest_hand_card", "amount": 3}] for p in PACTS]}
CARDS.extend([
    art(spell("pact_of_blades", "Pact of Blades", 1, "burst", "Grant an ally +3|+3. Take the Debt of Blood (Round Start: pay 1 from your "
              "Nexus; repaid when an ally kills).", [perm("chosen", 3, 3)] + take("blood"), "ally_unit"), "blade", 0),
    art(spell("pact_of_plenty", "Pact of Plenty", 2, "burst", "Draw 3. Take the Debt of Hunger (Round Start: discard your cheapest card; "
              "repaid when you play 3 cards in a round).", [draw(3)] + take("hunger")), "crown", 40),
    art(spell("pact_of_stone", "Pact of Stone", 2, "burst", "Grant all allies +0|+3. Take the Debt of Stone (Round End: deal 1 to your "
              "weakest ally; repaid when an ally blocks).", [perm("all_allies", 0, 3)] + take("stone")), "anvil", 20),
    art(unit("tithemarket_bailiff", "Tithemarket Bailiff", 3, 3, 4, "When summoned: If you owe a Debt, grant me +2|+2.",
             abilities=[ab("on_summon", [perm("self", 2, 2)], conditions=[cmp(OWED, ">=", 1)])]), "eye", 10),
    art(spell("settle_accounts", "Settle Accounts", 1, "burst", "Repay all your Debts (each one keeps an Oath). Draw 1.", SETTLE + [draw(1)]),
        "crown", 50),
])
champion("severine", "Severine Marrow", "Oath-Broker", "Tithemarket",
         "Severine brokers bargains between people and things that should not be bargained with. She always reads the small print aloud. "
         "Somehow nobody ever listens.", {"adventures_won": 3},
         art(unit("severine", "Severine Marrow", 3, 2, 5,
                  "Round Start: Grant me +2|+0 this round for each Debt you owe. Level up: keep 2 Oaths (repay 2 Debts).",
                  abilities=[ab("round_start", [temp("self", {"mul": [2, OWED]}, 0)], conditions=[cmp(OWED, ">=", 1)])],
                  champion=True, level_up={"counter": "oaths_kept", "at_least": 2, "into": "base:severine_2"}), "crown", 0),
         art(unit("severine_2", "Severine, Holder of Every Note", 3, 4, 7,
                  "Round Start: Grant me +2|+1 this round for each Debt you owe. If you owe none, create a random Pact in hand; it costs 3 "
                  "less. When you repay a Debt, heal your Nexus 3.",
                  abilities=[ab("round_start", [temp("self", {"mul": [2, OWED]}, OWED)], conditions=[cmp(OWED, ">=", 1)]),
                             ab("round_start", [FREE_PACT], conditions=[cmp(OWED, "<=", 0)])],
                  champion=True, token=True), "crown", 0),
         {"base:severine": 2, "base:pact_of_blades": 3, "base:pact_of_plenty": 2, "base:pact_of_stone": 2, "base:tithemarket_bailiff": 3,
          "base:settle_accounts": 2, "base:duelist": 3, "base:ash_guard": 2, "base:skirmisher": 2, "base:shieldbearer": 2,
          "base:greyhollow_sentinel": 2, "base:bolt": 2},
         power("relic_wax_sealed_contract", "Wax-Sealed Contract", "Severine only. Game Start: Take the Debt of Blood. Grant the champions "
               "in your hand +2|+2.", [ab("game_start", take("blood") + [{"op": "buff_hand", "cards": "hand_champions", "power": 2, "health": 2}])],
               rarity="epic"),
         [power("star_severine_1", "Fine Print I", "Game Start: Create a Pact of Blades in hand.", [ab("game_start", [create(PACTS[0])])]),
          power("star_severine_3", "Fine Print III", "Game Start: Create a random Pact in hand. Round Start: If you owe 2 or more Debts, "
                "gain 1 spell mana.", [ab("game_start", [{"op": "choose_random", "options": [[create(p)] for p in PACTS]}]),
                                       ab("round_start", [{"op": "gain_spell_mana", "amount": 1}], conditions=[cmp(OWED, ">=", 2)])]),
          power("star_severine_6", "Compound Interest", "Round End: Deal 2 to the enemy Nexus for each Debt you owe.",
                [ab("round_end", [dmg("enemy_nexus", {"mul": [2, OWED]})], conditions=[cmp(OWED, ">=", 1)])])],
         "base:tithemarket_bailiff", ("base:item_duelists_ribbon", "Duelist's Ribbon"), "base:settle_accounts", "base:power_mana_well",
         ["base:tithemarket_bailiff", "base:pact_of_blades"],
         ("base:pact_of_plenty", "base:item_thrift_rune", "Your Pacts of Plenty start with Thrift Rune (cost 1)"))

# ---------- Nim, the Unfinished (Potter's Deep): learns for the whole adventure ----------
LEARNABLE = ["barrier", "elusive", "overwhelm", "quick_attack", "lifesteal", "tough", "regeneration", "spellshield", "fearsome", "challenger"]


def learned(k):
    return {"counter": "learned_" + k, "scope": "adventure"}


LEARNED = {"add": [learned(k) for k in LEARNABLE]}


def learn(k):
    """Learn a keyword for the rest of the adventure (and count a lesson this battle) unless Nim knows it already."""
    new = [cmp(learned(k), "<=", 0)]
    return [when(counter("lessons"), new), when({"op": "add_counter", "counter": "learned_" + k, "amount": 1, "scope": "adventure"}, new)]


LEARN = [ab(trigger, learn(k), conditions=[{"type": "event_unit_has_keyword", "keyword": k}, cmp(learned(k), "<=", 0)])
         for trigger in ["enemy_dies", "ally_dies"] for k in LEARNABLE]
KNOW = [ab("on_summon", [grant("self", k)], conditions=[cmp(learned(k), ">=", 1)]) for k in LEARNABLE]
# The level-up reads a battle counter, so a summoned Nim copies the adventure total into it first.
SYNC = ab("on_summon", [counter("lessons", {"sub": [LEARNED, c("lessons")]})])
BEYOND_3 = {"max": [0, {"sub": [LEARNED, 2]}]}
SHARE = {"op": "choose_random", "only_valid": True,
         "options": [[when(grant("other_allies", k, "round"), [cmp(learned(k), ">=", 1)])] for k in LEARNABLE]}
NIM_TEXT = "When any other unit with a keyword I don't know dies, I learn it for this adventure. When summoned: I have every keyword I've learned."
CARDS.extend([
    art(spell("kiln_lesson", "Kiln Lesson", 2, "slow", "Kill an enemy with 3 or less Power.",
              [{"op": "kill", "target": "chosen", "conditions": [cmp({"stat": "power", "of": "chosen"}, "<=", 3)]}], "enemy_unit"), "flame", 25),
    art(unit("clay_apprentice", "Clay Apprentice", 1, 1, 2, "When summoned: Grant me Barrier, Elusive or Quick Attack at random.",
             abilities=[ab("on_summon", [{"op": "choose_random", "options": [[grant("self", k)] for k in ["barrier", "elusive", "quick_attack"]]}])]),
        "helix", 30),
    art(unit("unfired_golem", "Unfired Golem", 4, 3, 5, "When summoned: Grant me every keyword Nim has learned this adventure.",
             abilities=KNOW), "anvil", 25),
    art(spell("mirror_glaze", "Mirror Glaze", 2, "burst", "Grant an ally +1|+1 and Tough, Lifesteal or Overwhelm at random this round.",
              [temp("chosen", 1, 1), {"op": "choose_random", "options": [[grant("chosen", k, "round")] for k in ["tough", "lifesteal", "overwhelm"]]}],
              "ally_unit"), "mirror", 35),
    art(spell("sculptors_patience", "Sculptor's Patience", 2, "slow", "Grant your champions +1|+1, plus +1|+1 for each keyword Nim has "
              "learned this adventure (at most +5|+5).",
              [perm("ally_champions", {"min": [5, {"add": [1, LEARNED]}]}, {"min": [5, {"add": [1, LEARNED]}]})]), "helix", 20),
])
CARDS.append(art(unit("nim_3", "Nim, Finished Thought", 2, 6, 7, NIM_TEXT + " Round Start: Your other allies have one of my learned keywords "
                  "(at random) this round.",
                  abilities=[SYNC] + KNOW + LEARN + [ab("round_start", [SHARE])], champion=True, token=True), "helix", 25))
champion("nim", "Nim", "the Unfinished", "Potter's Deep",
         "Nim is a clay figure its maker never finished. It has no face of its own, so it borrows from everything it sees. Each time it "
         "comes home from a fight, it has learned something new.", {"adventures_won": 1},
         art(unit("nim", "Nim", 2, 2, 3, NIM_TEXT + " Level up: 2 lessons.", abilities=[SYNC] + KNOW + LEARN,
                  champion=True, level_up={"counter": "lessons", "at_least": 2, "into": "base:nim_2"}), "helix", 25),
         art(unit("nim_2", "Nim, Half-Formed", 2, 5, 5, NIM_TEXT + " Round Start: Grant me +1|+1 this round for each lesson beyond 2. "
                  "Level up: 5 lessons.",
                  abilities=[SYNC] + KNOW + LEARN + [ab("round_start", [temp("self", BEYOND_3, BEYOND_3)])],
                  champion=True, token=True, level_up={"counter": "lessons", "at_least": 5, "into": "base:nim_3"}), "helix", 25),
         {"base:nim": 2, "base:kiln_lesson": 3, "base:clay_apprentice": 3, "base:unfired_golem": 2, "base:mirror_glaze": 2,
          "base:sculptors_patience": 2, "base:bolt": 2, "base:duelist": 3, "base:shieldbearer": 2, "base:troll": 2,
          "base:greyhollow_sentinel": 2, "base:ash_guard": 2},
         power("relic_makers_thumbprint", "Maker's Thumbprint", "Nim only. Game Start: Nim learns a random keyword from the ten it can "
               "learn (it may know it already).", [ab("game_start", [{"op": "choose_random", "options": [learn(k) for k in LEARNABLE]}])],
               rarity="epic"),
         [power("star_nim_1", "First Lesson I", "Game Start: If Nim has learned nothing this adventure, it learns Tough.",
                [ab("game_start", learn("tough"), conditions=[cmp(LEARNED, "<=", 0)])]),
          power("star_nim_3", "First Lesson III", "Game Start: Nim learns Tough and Quick Attack (if it doesn't know them yet).",
                [ab("game_start", learn("tough") + learn("quick_attack"))]),
          power("star_nim_6", "Graduate", "Round Start: If Nim has learned 6 or more keywords this adventure, grant all allies +1|+1.",
                [ab("round_start", [perm("all_allies", 1, 1)], conditions=[cmp(LEARNED, ">=", 6)])])],
         "base:clay_apprentice", ("base:item_padded_vest", "Padded Vest"), "base:unfired_golem", "base:power_quick_study",
         ["base:clay_apprentice", "base:kiln_lesson"],
         ("base:kiln_lesson", "base:item_insight_rune", "Your Kiln Lessons start with Insight Rune (also draw 1)"))

# ---------- Sola Brindlethorn (Graftholm): fuse two allies into one ----------
def graft(target, into):
    return {"op": "graft", "target": target, "into": into}


IS_ME = {"type": "not", "condition": {"type": "event_is_other"}}
GRAFT_BONUS = ab("ally_grafted", [perm("event_unit", 1, 1)])
CARDS.extend([
    art(spell("grafting_knife", "Grafting Knife", 1, "burst", "Graft an ally into your strongest other ally (it keeps the ally's Power, "
              "Health and keywords).", [graft("chosen", "strongest_other_ally")], "ally_unit"), "blade", 100),
    art(unit("budding_sapling", "Budding Sapling", 1, 1, 1, "When summoned: Grant me Elusive, Quick Attack or Lifesteal at random.",
             abilities=[ab("on_summon", [{"op": "choose_random", "options": [[grant("self", k)] for k in ["elusive", "quick_attack", "lifesteal"]]}])]),
        "helix", 110),
    art(unit("rootstock_guard", "Rootstock Guard", 2, 1, 4, "When an ally is grafted into me, grant me +0|+2.", kw=["tough"],
             abilities=[ab("ally_grafted", [perm("self", 0, 2)], conditions=[IS_ME])]), "banner", 95),
    art(unit("orchard_hound", "Orchard Hound", 2, 2, 2, "When summoned: If you have Grafted this battle, grant me +1|+1.", kw=["overwhelm"],
             abilities=[ab("on_summon", [perm("self", 1, 1)], conditions=[cmp(c("grafts"), ">=", 1)])]), "claw", 90),
    art(unit("hundred_branch_tree", "Hundred-Branch Tree", 6, 3, 8, "When summoned: Graft your 2 weakest other allies into me.",
             kw=["regeneration"], abilities=[ab("on_summon", [graft("weakest_other_ally", "self"), graft("weakest_other_ally", "self")])]),
        "helix", 105),
])
champion("sola", "Sola Brindlethorn", "Graftwarden", "Graftholm",
         "Sola is the orchard-knight of Graftholm. She grafts living things the way her grandmother grafted apple trees: cut clean, bind "
         "tight, and wait. Her proudest tree bears six kinds of fruit. Her proudest soldier used to be two.", {"adventures_won": 3},
         art(unit("sola", "Sola Brindlethorn", 3, 2, 3, "When summoned: Graft your weakest other ally into me. When you Graft, grant the "
                  "receiver +1|+1. Level up: 3 Grafts.",
                  abilities=[ab("on_summon", [graft("weakest_other_ally", "self")]), GRAFT_BONUS],
                  champion=True, level_up={"counter": "grafts", "at_least": 3, "into": "base:sola_2"}), "helix", 100),
         art(unit("sola_2", "Sola, Six-Fruit Warden", 3, 4, 5, "Round Start: Graft your weakest other ally into your strongest other ally. "
                  "When you Graft, grant the receiver +1|+1 and draw 1 (once a round).",
                  abilities=[ab("round_start", [graft("weakest_other_ally", "strongest_other_ally")]), GRAFT_BONUS,
                             ab("ally_grafted", [draw(1)], restriction={"per_round": 1})],
                  champion=True, token=True), "helix", 100),
         {"base:sola": 2, "base:grafting_knife": 3, "base:budding_sapling": 3, "base:rootstock_guard": 3, "base:orchard_hound": 3,
          "base:hundred_branch_tree": 2, "base:recruit": 2, "base:moth": 2, "base:steppe_hound": 2, "base:leech": 2, "base:skirmisher": 3},
         power("relic_waxed_grafting_twine", "Waxed Grafting Twine", "Sola only. Game Start: Count 1 Graft and create a Grafting Knife in hand.",
               [ab("game_start", [counter("grafts"), create("base:grafting_knife")])], rarity="epic"),
         [power("star_sola_1", "Clean Cut I", "Game Start: Create a Grafting Knife in hand.", [ab("game_start", [create("base:grafting_knife")])]),
          power("star_sola_3", "Clean Cut III", "Game Start: Create a Grafting Knife in hand and summon a Budding Sapling.",
                [ab("game_start", [create("base:grafting_knife"), {"op": "summon", "card": "base:budding_sapling"}])]),
          power("star_sola_6", "Six Fruits", "Round End: Grant your strongest ally +2|+2 and Regeneration.",
                [ab("round_end", [perm("strongest_ally", 2, 2), grant("strongest_ally", "regeneration")])])],
         "base:budding_sapling", ("base:item_ram_plating", "Ram Plating"), "base:hundred_branch_tree", "base:power_thick_hide",
         ["base:budding_sapling", "base:grafting_knife"],
         ("base:grafting_knife", "base:item_insight_rune", "Your Grafting Knives start with Insight Rune (also draw 1)"))

# The nine broad regions (tools/regional_cards_batch1.py); the champion's own land stays as its homeland.
REGION_OF = {"severine": "Hollowfen", "nim": "Cinderholt", "sola": "Thornwild"}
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
