"""Roster batch 8 source: four more champions from the design pipeline (docs/designs/champion_designs_pipeline1.md),
designed fresh (original names, numbers, text and looks; no card is a port of any existing game's card):
  Aldous Graymourn (Duskmarrow): pay with your own Nexus. Toll cards cost Nexus health; Gloom and Lifesteal pay you back.
  Mordaunt Vale (Bleakfold): stun the best blocker, then attack with Fearsome units.
  Corra Tallowmere (Magpie Row): keep a big hand; she and her cards scale with it.
  Liesl Vantorre (Loomhaven): create and Conjure cards; Augment units grow with every one.
Writes its own fragment files (content/base/<kind>/roster_batch8.json) and adds the champions and cards to every
adventure. Kept as a reference; the JSON wins after tuning (delete the fragment files and re-run to rebuild)."""
import json
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from roster_batch5 import unit, spell, ab, power, counter, perm, temp, art  # noqa: E402
import roster_batch7 as b7  # noqa: E402
from roster_batch7 import cmp, grant, dmg, heal, draw, when  # noqa: E402

FRAGMENT = "roster_batch8.json"
# Reuse batch 7's champion() helper with this batch's own lists.
CARDS, POWERS, RELICS, DECKS, CHAMPS, CONSTS = [], [], [], [], [], []
b7.CARDS, b7.POWERS, b7.RELICS, b7.DECKS, b7.CHAMPS, b7.CONSTS = CARDS, POWERS, RELICS, DECKS, CHAMPS, CONSTS
champion = b7.champion


def equipment(id, name, cost, p, h, text="", kw=(), abilities=(), **extra):
    c = {"id": "base:" + id, "name": name, "type": "equipment", "cost": cost, "power": p, "health": h,
         "keywords": list(kw), "abilities": list(abilities)}
    if text:
        c["text"] = text
    c.update(extra)
    return c


# ---------- Aldous Graymourn (Duskmarrow): pay with your own Nexus ----------
TOLL = "toll"
LOW = [cmp({"nexus": "own"}, "<=", 10)]


def pay(n):
    """Pay n from your own Nexus, never below 1, and count what was paid as Toll (counted first, then paid)."""
    amount = {"min": [n, {"sub": [{"nexus": "own"}, 1]}]}
    return [{"op": "add_counter", "counter": TOLL, "amount": amount}, {"op": "damage", "target": "own_nexus", "amount": amount}]


CARDS.extend([
    art(spell("ferry_fare", "Ferry Fare", 0, "burst", "Pay 2 from your Nexus. Draw 1.", pay(2) + [draw(1)]), "moon", 20),
    art(unit("greyward_pilgrim", "Greyward Pilgrim", 2, 2, 2, "When summoned: Pay 1 from your Nexus.", kw=["gloom"],
             abilities=[ab("on_summon", pay(1))]), "lantern", 10),
    art(unit("duskmarrow_collector", "Duskmarrow Collector", 4, 4, 4,
             "When summoned: If your Nexus has 10 or less, grant me +2|+2 and Lifesteal.",
             abilities=[ab("on_summon", [perm("self", 2, 2), grant("self", "lifesteal")], conditions=LOW)]), "skull", 25),
    art(spell("ledger_of_years", "Ledger of Years", 3, "slow", "Deal damage to an enemy equal to the Toll you have paid, at most 6.",
              [dmg("chosen", {"min": [6, {"counter": TOLL}]})], "enemy_unit"), "spiral", 30),
    art(spell("last_coin", "Last Coin", 2, "fast",
              "Grant an ally +3|+0 this round. If your Nexus has 10 or less, it also gets Lifesteal this round.",
              [temp("chosen", 3, 0), when(grant("chosen", "lifesteal", "round"), LOW)], "ally_unit"), "crown", 40),
])
champion("aldous", "Aldous Graymourn", "Toll-Keeper", "Duskmarrow",
         "Travellers crossing the ash river pay Aldous in years rather than coins. For a century he has quietly paid every traveller's "
         "toll himself, which is why he is grey to the bone. He knows exactly how much he has left.", {"adventures_won": 2},
         art(unit("aldous", "Aldous Graymourn", 3, 3, 3,
                  "When summoned: Pay 2 from your Nexus and draw 1. Level up: you have paid 8 Toll.", kw=["gloom"],
                  abilities=[ab("on_summon", pay(2) + [draw(1)])],
                  champion=True, level_up={"counter": TOLL, "at_least": 8, "into": "base:aldous_2"}), "lantern", 20),
         art(unit("aldous_2", "Aldous, Debt Unpaid", 3, 6, 5,
                  "Round Start: Grant your allies Gloom. When an ally with Gloom strikes the enemy Nexus, drain 1 from it.",
                  kw=["gloom", "lifesteal"],
                  abilities=[ab("round_start", [grant("all_allies", "gloom")]),
                             ab("ally_strikes_nexus", [{"op": "drain", "target": "enemy_nexus", "amount": 1}],
                                conditions=[{"type": "event_unit_has_keyword", "keyword": "gloom"}])],
                  champion=True, token=True), "lantern", 20),
         {"base:aldous": 2, "base:ferry_fare": 3, "base:greyward_pilgrim": 3, "base:duskmarrow_collector": 2, "base:ledger_of_years": 2,
          "base:last_coin": 3, "base:mourning_knight": 3, "base:leech": 2, "base:tavern_brawler": 2, "base:steppe_hound": 2, "base:brute": 2},
         power("relic_bridge_keepers_ledger", "Bridge-Keeper's Ledger",
               "Aldous only. Game Start: Pay 3 from your Nexus, add 3 Toll and draw 1.",
               [ab("game_start", pay(3) + [draw(1)])], rarity="epic"),
         [power("star_aldous_1", "Old Debts I", "Game Start: Add 2 Toll.", [ab("game_start", [counter(TOLL, 2)])]),
          power("star_aldous_3", "Old Debts III", "Game Start: Add 3 Toll. Round Start: If your Nexus has 10 or less, draw 1.",
                [ab("game_start", [counter(TOLL, 3)]), ab("round_start", [draw(1)], conditions=LOW)]),
          power("star_aldous_6", "Paid in Full",
                "The first time your Nexus drops to half: Heal it 6 and grant all allies +2|+2.",
                [ab("nexus_half", [heal("own_nexus", 6), perm("all_allies", 2, 2)])])],
         "base:duskmarrow_collector", ("base:item_blood_thorn", "Blood Thorn"), "base:ledger_of_years", "base:power_kindling",
         ["base:greyward_pilgrim", "base:last_coin"],
         ("base:greyward_pilgrim", "base:item_whetstone", "Your Greyward Pilgrims start with Whetstone (+1|+0)"))

# ---------- Mordaunt Vale (Bleakfold): stun the blocker, attack with Fearsome ----------
DREAD = "dread"
FEARSOME_STRIKE = [{"type": "event_unit_has_keyword", "keyword": "fearsome"}]
STUN = lambda target: {"op": "stun", "target": target}

CARDS.extend([
    art(unit("fog_lamb", "Fog Lamb", 2, 2, 2, "When summoned: Stun the weakest enemy.", kw=["fearsome"],
             abilities=[ab("on_summon", [STUN("weakest_enemy")])]), "skull", 270),
    art(spell("fog_lullaby", "Fog Lullaby", 1, "fast", "Stun an enemy. Add 1 Dread.", [STUN("chosen"), counter(DREAD)], "enemy_unit"), "moon", 280),
    art(unit("moor_hound", "Moor Hound", 3, 3, 3, "When I strike the enemy Nexus, create a Fog Lullaby in hand.",
             kw=["fearsome", "quick_attack"], abilities=[ab("on_nexus_strike", [{"op": "create", "card": "base:fog_lullaby"}])]), "claw", 265),
    art(equipment("shepherds_crook", "Shepherd's Crook", 2, 1, 1, "Fearsome. When equipped: Stun the weakest enemy.", kw=["fearsome"],
                  abilities=[ab("on_equip", [STUN("weakest_enemy")])]), "moon", 275),
    art(spell("herd_the_nightmares", "Herd the Nightmares", 4, "slow", "Stun the strongest enemy. Grant your allies Fearsome this round.",
              [STUN("strongest_enemy"), grant("all_allies", "fearsome", "round")]), "eye", 285),
])
champion("mordaunt", "Mordaunt Vale", "Dread Shepherd", "Bleakfold",
         "Some shepherds herd sheep. Mordaunt herds nightmares, walking them across the moor every night so they do not wander into "
         "the towns. The towns are grateful, and none of them will let him in.", {"adventures_won": 2},
         art(unit("mordaunt", "Mordaunt Vale", 4, 4, 5,
                  "When summoned: Stun the strongest enemy and add 1 Dread. When an ally with Fearsome strikes the enemy Nexus, add 1 Dread. "
                  "Level up: 3 Dread.", kw=["fearsome"],
                  abilities=[ab("on_summon", [STUN("strongest_enemy"), counter(DREAD)]),
                             ab("ally_strikes_nexus", [counter(DREAD)], conditions=FEARSOME_STRIKE)],
                  champion=True, level_up={"counter": DREAD, "at_least": 3, "into": "base:mordaunt_2"}), "skull", 275),
         art(unit("mordaunt_2", "Mordaunt, the Long Night", 4, 6, 7,
                  "When I attack: Stun the strongest enemy. When an ally with Fearsome strikes the enemy Nexus, deal 1 more to it.",
                  kw=["fearsome"],
                  abilities=[ab("on_attack", [STUN("strongest_enemy")]),
                             ab("ally_strikes_nexus", [dmg("enemy_nexus", 1)], conditions=FEARSOME_STRIKE)],
                  champion=True, token=True), "skull", 275),
         {"base:mordaunt": 2, "base:fog_lamb": 3, "base:moor_hound": 3, "base:shepherds_crook": 2, "base:fog_lullaby": 3,
          "base:herd_the_nightmares": 2, "base:horror": 3, "base:troll": 3, "base:chill": 2, "base:duelist": 2, "base:shieldbearer": 2},
         power("relic_shepherds_bell", "Shepherd's Bell",
               "Mordaunt only. Round Start: If Mordaunt Vale is on the board, stun the weakest enemy.",
               [ab("round_start", [STUN("weakest_enemy")],
                   conditions=[{"type": "any", "conditions": [{"type": "champion_on_board", "card": "base:mordaunt"},
                                                              {"type": "champion_on_board", "card": "base:mordaunt_2"}]}])], rarity="epic"),
         [power("star_mordaunt_1", "Long Night I", "Game Start: Create a Fog Lullaby in hand.",
                [ab("game_start", [{"op": "create", "card": "base:fog_lullaby"}])]),
          power("star_mordaunt_3", "Long Night III", "Game Start: Create a Fog Lullaby in hand. Round Start: Grant your weakest ally Fearsome.",
                [ab("game_start", [{"op": "create", "card": "base:fog_lullaby"}]), ab("round_start", [grant("weakest_ally", "fearsome")])]),
          power("star_mordaunt_6", "Nothing Sleeps", "When an ally with Fearsome strikes the enemy Nexus, draw 1. Twice each round.",
                [ab("ally_strikes_nexus", [draw(1)], conditions=FEARSOME_STRIKE, restriction={"per_round": 2})])],
         "base:fog_lullaby", ("base:item_duelists_ribbon", "Duelist's Ribbon"), "base:herd_the_nightmares", "base:power_kindling",
         ["base:moor_hound", "base:fog_lullaby"],
         ("base:fog_lamb", "base:item_whetstone", "Your Fog Lambs start with Whetstone (+1|+0)"))

# ---------- Corra Tallowmere (Magpie Row): a full hand is power ----------
HOARD = "hoard"
HAND = {"count": "hand"}
HAND_6 = [cmp(HAND, ">=", 5)]
HAND_LOW = [cmp(HAND, "<", 5)]

CARDS.extend([
    art(spell("pawn_ticket", "Pawn Ticket", 1, "burst", "Draw 1. Then if you have 5 or more cards in hand, add 1 Hoard.",
              [draw(1), when(counter(HOARD), HAND_6)]), "crown", 50),
    art(unit("keepsake_peddler", "Keepsake Peddler", 2, 2, 3, "Round Start: If you have 5 or more cards in hand, grant me +1|+1.",
             abilities=[ab("round_start", [perm("self", 1, 1)], conditions=HAND_6)]), "lantern", 55),
    art(unit("heap_of_heirlooms", "Heap of Heirlooms", 4, 0, 6, "Round Start: My Power becomes the number of cards in your hand.",
             abilities=[ab("round_start", [{"op": "set_stats", "target": "self", "power": HAND}])]), "crown", 45),
    art(spell("rainy_day_fund", "Rainy-Day Fund", 2, "slow", "Draw 2. Reduce the cost of the costliest card in your hand by 1.",
              [draw(2), {"op": "reduce_cost", "cards": "costliest_hand_card", "amount": 1}]), "crown", 60),
    art(unit("magpie_fence", "Magpie Fence", 3, 3, 3, "When summoned: Draw 1. Then if you have 5 or more cards in hand, grant me +2|+2.",
             abilities=[ab("on_summon", [draw(1), when(perm("self", 2, 2), HAND_6)])]), "claw", 40),
    art(spell("interest_due", "Interest Due", 3, "fast", "Deal damage to an enemy equal to half the cards in your hand (at least 1).",
              [dmg("chosen", {"max": [1, {"div": [HAND, 2]}]})], "enemy_unit"), "eye", 50),
])
champion("corra", "Corra Tallowmere", "Hoard-Keeper", "Magpie Row",
         "Corra runs a pawnshop that never sells anything. Every keepsake on her shelves is a favour owed, and she can name who "
         "still owes her for each one.", {"adventures_won": 1},
         art(unit("corra", "Corra Tallowmere", 3, 3, 4,
                  "Round Start: Grant me +1|+1 this round for every 2 cards in your hand. Round End: If you have 5 or more cards in hand, "
                  "add 1 Hoard; otherwise draw 1. Level up: 3 Hoard.",
                  abilities=[ab("round_start", [temp("self", {"div": [HAND, 2]}, {"div": [HAND, 2]})]),
                             ab("round_end", [counter(HOARD)], conditions=HAND_6),
                             ab("round_end", [draw(1)], conditions=HAND_LOW)],
                  champion=True, level_up={"counter": HOARD, "at_least": 3, "into": "base:corra_2"}), "crown", 50),
         art(unit("corra_2", "Corra, Keeper of Debts", 3, 5, 7,
                  "Round Start: Grant me +1|+0 this round for each card in your hand (up to +6). When I strike the enemy Nexus, draw 1.",
                  abilities=[ab("round_start", [temp("self", {"min": [HAND, 6]}, 0)]),
                             ab("on_nexus_strike", [draw(1)])],
                  champion=True, token=True), "crown", 50),
         {"base:corra": 2, "base:pawn_ticket": 3, "base:keepsake_peddler": 3, "base:heap_of_heirlooms": 2, "base:rainy_day_fund": 3,
          "base:interest_due": 2, "base:scribe": 3, "base:magpie_fence": 3, "base:shieldbearer": 3, "base:troll": 3, "base:oathstone_golem": 2},
         power("relic_pawnbrokers_scale", "Pawnbroker's Scale", "Corra only. Game Start: Draw 1 and add 1 Hoard.",
               [ab("game_start", [draw(1), counter(HOARD)])], rarity="epic"),
         [power("star_corra_1", "Squirrelled Away I", "Game Start: Draw 1.", [ab("game_start", [draw(1)])]),
          power("star_corra_3", "Squirrelled Away III",
                "Game Start: Draw 1. Round End: If you have 5 or more cards in hand, heal your Nexus 2.",
                [ab("game_start", [draw(1)]), ab("round_end", [heal("own_nexus", 2)], conditions=HAND_6)]),
          power("star_corra_6", "Nothing Is Wasted",
                "Round Start: If you have 8 or more cards in hand, reduce the cost of the costliest card in your hand by 2.",
                [ab("round_start", [{"op": "reduce_cost", "cards": "costliest_hand_card", "amount": 2}], conditions=[cmp(HAND, ">=", 8)])])],
         "base:rainy_day_fund", ("base:item_heros_mantle", "Hero's Mantle"), "base:heap_of_heirlooms", "base:power_quick_study",
         ["base:keepsake_peddler", "base:pawn_ticket"],
         ("base:keepsake_peddler", "base:item_padded_vest", "Your Keepsake Peddlers start with Padded Vest (+0|+2)"))

# ---------- Liesl Vantorre (Loomhaven): create cards, Augment grows ----------
CARDS.extend([
    art(spell("loose_thread", "Loose Thread", 0, "burst", "Create a Spark in hand.", [{"op": "create", "card": "base:spark"}]), "spiral", 300),
    art(unit("pattern_apprentice", "Pattern Apprentice", 2, 2, 2, "Augment. Round End: Create a Loose Thread in hand.", kw=["augment"],
             abilities=[ab("round_end", [{"op": "create", "card": "base:loose_thread"}])]), "spiral", 310),
    art(spell("dream_weft", "Dream Weft", 2, "slow", "Conjure a unit that costs 4 or less. It costs 1 less.",
              [{"op": "conjure", "card_type": "unit", "max_cost": 4}, {"op": "reduce_cost", "cards": "newest_hand_card", "amount": 1}]), "mirror", 305),
    art(unit("tapestry_golem", "Tapestry Golem", 4, 3, 4, "Augment. When summoned: Create a Loose Thread in hand.", kw=["augment"],
             abilities=[ab("on_summon", [{"op": "create", "card": "base:loose_thread"}])]), "spiral", 295),
    art(spell("fray_the_edges", "Fray the Edges", 3, "fast",
              "Deal damage to an enemy equal to the cards you have created this battle, at most 5.",
              [dmg("chosen", {"min": [5, {"counter": "cards_created"}]})], "enemy_unit"), "spiral", 320),
])
champion("liesl", "Liesl Vantorre", "Dreamloom", "Loomhaven",
         "Liesl's loom weaves things that were not there the day before. By morning her tapestries have usually walked off the frame, "
         "and the town has stopped asking where the new neighbours came from.", {},
         art(unit("liesl", "Liesl Vantorre", 2, 1, 3,
                  "Augment. When summoned: Conjure a spell that costs 2 or less. Level up: you have created 7 cards.", kw=["augment"],
                  abilities=[ab("on_summon", [{"op": "conjure", "card_type": "spell", "max_cost": 2}])],
                  champion=True, level_up={"counter": "cards_created", "at_least": 7, "into": "base:liesl_2"}), "spiral", 305),
         art(unit("liesl_2", "Liesl, Weaver of Mornings", 2, 3, 5,
                  "Augment. When you create a card, reduce its cost by 1 (twice each round). Round Start: Conjure a unit that costs 3 or less.",
                  kw=["augment"],
                  abilities=[ab("card_created", [{"op": "reduce_cost", "cards": "newest_hand_card", "amount": 1}], restriction={"per_round": 2}),
                             ab("round_start", [{"op": "conjure", "card_type": "unit", "max_cost": 3}])],
                  champion=True, token=True), "spiral", 305),
         {"base:liesl": 2, "base:loose_thread": 3, "base:pattern_apprentice": 3, "base:dream_weft": 3, "base:tapestry_golem": 2,
          "base:fray_the_edges": 2, "base:echo_novice": 3, "base:tinker_apprentice": 3, "base:wild_conjuring": 2, "base:spark": 2,
          "base:shieldbearer": 2},
         power("relic_silver_shuttle", "Silver Shuttle", "Liesl only. Game Start: Create a Dream Weft in hand.",
               [ab("game_start", [{"op": "create", "card": "base:dream_weft"}])], rarity="epic"),
         [power("star_liesl_1", "Night Weaving I", "Game Start: Create a Loose Thread in hand.",
                [ab("game_start", [{"op": "create", "card": "base:loose_thread"}])]),
          power("star_liesl_3", "Night Weaving III",
                "Game Start: Conjure a spell that costs 2 or less. The first time you create a card each round, grant your strongest ally +1|+0.",
                [ab("game_start", [{"op": "conjure", "card_type": "spell", "max_cost": 2}]),
                 ab("card_created", [perm("strongest_ally", 1, 0)], restriction={"per_round": 1})]),
          power("star_liesl_6", "Waking Dream",
                "Round End: Create a random one of Loose Thread, Dream Weft or Tapestry Golem in hand.",
                [ab("round_end", [{"op": "choose_random", "options": [
                    [{"op": "create", "card": "base:loose_thread"}], [{"op": "create", "card": "base:dream_weft"}],
                    [{"op": "create", "card": "base:tapestry_golem"}]]}])])],
         "base:pattern_apprentice", ("base:item_gale_boots", "Gale Boots"), "base:dream_weft", "base:power_ember",
         ["base:pattern_apprentice", "base:loose_thread"],
         ("base:dream_weft", "base:item_insight_rune", "Your Dream Wefts start with Insight Rune (also draw 1)"))

NEW_POOL_CARDS = [c["id"] for c in CARDS if not c.get("token") and not c.get("champion")]


def write_fragment(kind, entries):
    os.makedirs(b7.B + kind, exist_ok=True)
    path = b7.B + kind + "/" + FRAGMENT
    json.dump({"schema_version": 1, kind: entries}, open(path, "w"), indent=2, ensure_ascii=False)
    open(path, "a").write("\n")
    print(path, len(entries))


if __name__ == "__main__":
    for kind, entries in [("cards", CARDS), ("powers", POWERS), ("relics", RELICS), ("decks", DECKS), ("champions", CHAMPS),
                          ("constellations", CONSTS)]:
        write_fragment(kind, entries)
    B = b7.B
    adv = json.load(open(B + "adventures.json"))
    for a in adv["adventures"]:
        for c in CHAMPS:
            if c["id"] not in a["champions"]:
                a["champions"].append(c["id"])
        pool = a["pools"]["cards"]
        for cid in NEW_POOL_CARDS:
            if cid not in pool:
                pool.append(cid)
    json.dump(adv, open(B + "adventures.json", "w"), indent=2, ensure_ascii=False)
    open(B + "adventures.json", "a").write("\n")
