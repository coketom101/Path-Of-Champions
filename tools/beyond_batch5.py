"""Worlds Beyond, batch 5: a sixth themed set, The Gilded Necropolis (a desert kingdom of tombs, tithes and scarabs).
All original characters (no real gods or pharaohs); public-domain museum art only (tools/art/beyond_art.py). Builds on
tools/beyond_batch1.py and writes content/packs/beyond/<kind>/beyond_batch5.json. Engine: ops tax and shatter_gem,
trigger ally_refuses_death (Deathless).

  Vizier Teremun (Tithe: enemy cards cost more; shatters enemy mana gems). Thomas asked for a mana-tax champion.
  Queen Nefrekka (Embalm: grant allies Deathless; she grows when they refuse to die).
  Takharu, Scarab Warden (Scarabs that dig back into your deck when they die and return stronger)."""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import beyond_batch1 as b1  # noqa: E402
from roster_batch5 import unit, spell, ab, power, counter, perm, art  # noqa: E402
from roster_batch7 import landmark, grant, heal, draw, dmg  # noqa: E402

BATCH1_IDS = set(b1.NEW_IDS)
for lst in (b1.CARDS, b1.POWERS, b1.RELICS, b1.DECKS, b1.CHAMPS, b1.CONSTS, b1.KEYWORDS):
    del lst[:]
b1.EXTRA_ITEMS.clear()
CARDS, POWERS, RELICS, DECKS, CHAMPS, CONSTS, KEYWORDS = b1.CARDS, b1.POWERS, b1.RELICS, b1.DECKS, b1.CHAMPS, b1.CONSTS, b1.KEYWORDS
FRAGMENT = "beyond_batch5.json"
temp, summon, create, keyword, champion, deck = b1.temp, b1.summon, b1.create, b1.keyword, b1.champion, b1.deck
has_kw, game_start_create, extra_items, at_least = b1.has_kw, b1.game_start_create, b1.extra_items, b1.at_least
NECRO = "The Gilded Necropolis"

b1.PROFILE.update({
    "teremun": ("control", ["removal", "engine"], "intermediate"),
    "nefrekka": ("midrange", ["defence", "death"], "intermediate"),
    "takharu": ("tempo", ["swarm", "growth"], "beginner"),
})


def tithe(n=1, cards="random_hand_card"):
    """Tithe: enemy hand cards cost more (counter tithed counts the cards)."""
    return {"op": "tax", "cards": cards, "amount": n}


def shatter(n=1):
    return {"op": "shatter_gem", "amount": n}


# =====================================================================================================================
# Vizier Teremun, Keeper of the Tithe (Tithe, Shatter)
# =====================================================================================================================
TITHE_TEXT = "Tithe (a random card in the enemy's hand costs 1 more)"
CARDS.extend([
    art(unit("tax_collector", "Tax Collector", 2, 3, 3, "When summoned: " + TITHE_TEXT + ".",
             abilities=[ab("on_summon", [tithe()])]), "spiral", 40),
    art(unit("temple_scribe", "Temple Scribe", 1, 2, 2, "When summoned: If you've tithed 3 or more cards this game, draw 1.",
             abilities=[ab("on_summon", [draw(1)], conditions=[at_least("tithed", 3)])]), "spiral", 45),
    art(spell("royal_decree", "Royal Decree", 3, "slow", "Every card in the enemy's hand costs 1 more. Draw 1.",
              [tithe(1, "hand"), draw(1)]), "spiral", 40),
    art(spell("seize_the_granary", "Seize the Granary", 4, "slow", "Shatter an enemy mana gem (they keep at least 1). Draw 1.",
              [shatter(1), draw(1)]), "gear", 35),
    art(unit("falcon_warden", "Falcon Warden", 4, 4, 5, "When I strike the enemy Nexus, shatter an enemy mana gem (once a round).",
             kw=["overwhelm"], abilities=[ab("on_nexus_strike", [shatter(1)], restriction={"per_round": 1})]), "moon", 30),
    art(landmark("counting_house", "Counting House", 3, "Round Start: " + TITHE_TEXT + ".",
                 [ab("round_start", [tithe()])]), "gear", 40),
    art(spell("the_great_levy", "The Great Levy", 6, "slow", "Every card in the enemy's hand costs 1 more. Shatter an enemy mana gem. "
              "Draw 1.", [tithe(1, "hand"), shatter(1), draw(1)], champion_spell_of="base:teremun"), "spiral", 35),
])
b1.EXTRA_ITEMS["teremun"] = extra_items(("base:tax_collector", "Tax Collectors"), ("base:royal_decree", "Royal Decrees"),
                                        ("base:falcon_warden", "Falcon Wardens"), ("base:temple_scribe", "Temple Scribes"))
champion("teremun", "Vizier Teremun", "Keeper of the Tithe", NECRO, "The Hall of Ten Thousand Ledgers",
         "Teremun has served eleven kings, three of them alive. He has never once lifted a sword. He simply raises the price "
         "of everything his enemies want to do until they can no longer afford to do it, and then he takes their lamps.",
         art(unit("teremun", "Vizier Teremun", 3, 3, 4, "When summoned and at Round Start: " + TITHE_TEXT + ". Level up: you've "
                  "tithed 5 cards.", abilities=[ab("on_summon", [tithe()]), ab("round_start", [tithe()])],
                  champion=True, level_up={"counter": "tithed", "at_least": 5, "into": "base:teremun_2"}), "spiral", 40),
         art(unit("teremun_2", "Teremun, Voice of the Treasury", 3, 5, 5, "Round Start: Tithe twice. When I strike the enemy Nexus, "
                  "shatter an enemy mana gem (once a round). Level up: you've tithed 14 cards.",
                  abilities=[ab("round_start", [tithe(), tithe()]),
                             ab("on_nexus_strike", [shatter(1)], restriction={"per_round": 1})],
                  champion=True, token=True, level_up={"counter": "tithed", "at_least": 14, "into": "base:teremun_3"}), "spiral", 40),
         art(unit("teremun_3", "Teremun, Lord of All Debts", 3, 6, 6, "Round Start: Every card in the enemy's hand costs 1 more. When I "
                  "strike the enemy Nexus, shatter an enemy mana gem (once a round).",
                  abilities=[ab("round_start", [tithe(1, "hand")]),
                             ab("on_nexus_strike", [shatter(1)], restriction={"per_round": 1})],
                  champion=True, token=True), "spiral", 40),
         deck({"base:teremun": 2, "base:tax_collector": 3, "base:temple_scribe": 3, "base:royal_decree": 2, "base:seize_the_granary": 2,
               "base:falcon_warden": 2, "base:counting_house": 1, "base:the_great_levy": 1}, recruit=2),
         power("relic_ledger_of_debts", "Ledger of Debts", "Teremun only. Game Start: Every card in the enemy's hand costs 1 more.",
               [ab("game_start", [tithe(1, "hand")])], rarity="epic"),
         [power("star_teremun_1", "First Assessment I", "Game Start: Create a Tax Collector in hand.", game_start_create("base:tax_collector")),
          power("star_teremun_2", "Interest", "Round Start: " + TITHE_TEXT + ".", [ab("round_start", [tithe()])]),
          power("star_teremun_3", "First Assessment III", "Game Start: Create a Tax Collector and a Royal Decree in hand.",
                game_start_create("base:tax_collector", "base:royal_decree")),
          power("star_teremun_4", "Confiscation", "First Round Start: Shatter an enemy mana gem.", [ab("round_start", [shatter(1)],
                                                                                              restriction={"per_game": 1})]),
          power("star_teremun_5", "Royal Audit", "When you summon Teremun, every card in the enemy's hand costs 1 more.",
                [ab("ally_summoned", [tithe(1, "hand")], conditions=[{"type": "event_card_is_champion"}])]),
          power("star_teremun_6", "Debts Come Due", "Round End: Deal 1 to the enemy Nexus for every 5 cards you've tithed.",
                [ab("round_end", [dmg("enemy_nexus", {"div": [{"counter": "tithed"}, 5]})])])],
         "base:falcon_warden", ("base:item_padded_vest", "Padded Vest (+0|+3) on Teremun"), "base:the_great_levy",
         ["base:tax_collector", "base:royal_decree"],
         ("base:royal_decree", "base:item_thrift_rune", "Your Royal Decrees start with Thrift Rune (cost 1 less)"))

# =====================================================================================================================
# Queen Nefrekka, the Unburied (Embalm: Deathless allies)
# =====================================================================================================================
REFUSES = lambda effects, **kw: ab("ally_refuses_death", effects, **kw)
EMBALM_TEXT = "Embalm your strongest other ally (grant it Deathless: the first time it would die, it stays with 1 Health)"
CARDS.extend([
    art(unit("tomb_sphinx", "Tomb Sphinx", 2, 2, 2, "", kw=["deathless"]), "moon", 40),
    art(unit("shabti_servant", "Shabti Servant", 1, 1, 1, "When I die, grant the strongest ally Deathless.",
             abilities=[ab("on_death", [grant("strongest_ally", "deathless")])]), "spiral", 150),
    art(spell("linen_wrappings", "Linen Wrappings", 1, "burst", "Grant an ally Deathless.",
              [grant("chosen", "deathless")], "ally_unit"), "spiral", 45),
    art(unit("sarcophagus_bearer", "Sarcophagus Bearer", 4, 3, 4, "When an ally refuses to die, grant it +1|+1.", kw=["deathless"],
             abilities=[REFUSES([perm("event_unit", 1, 1)])]), "moon", 35),
    art(landmark("canopic_shrine", "Canopic Shrine", 2, "When an ally refuses to die, heal it 2 and draw 1 (once a round).",
                 [REFUSES([heal("event_unit", 2), draw(1)], restriction={"per_round": 1})]), "gear", 40),
    art(spell("rite_of_the_open_mouth", "Rite of the Open Mouth", 5, "slow", "Grant every ally Deathless and +1|+1.",
              [grant("all_allies", "deathless"), perm("all_allies", 1, 1)], champion_spell_of="base:nefrekka"), "spiral", 40),
])
b1.EXTRA_ITEMS["nefrekka"] = extra_items(("base:tomb_sphinx", "Tomb Sphinxes"), ("base:linen_wrappings", "Linen Wrappings"),
                                         ("base:sarcophagus_bearer", "Sarcophagus Bearers"), ("base:shabti_servant", "Shabti Servants"))
champion("nefrekka", "Queen Nefrekka", "The Unburied", NECRO, "The Valley of Painted Doors",
         "Nefrekka's priests wrapped her for eternity and sealed the door. She found eternity tedious and let herself out. "
         "Now she wraps her own soldiers, and none of them has to die more than once.",
         art(unit("nefrekka", "Queen Nefrekka", 4, 3, 4, "Round Start: " + EMBALM_TEXT + ". Level up: allies have refused to die 3 times.",
                  kw=["deathless"], abilities=[ab("round_start", [grant("strongest_other_ally", "deathless")])],
                  champion=True, level_up={"counter": "refused_death", "at_least": 3, "into": "base:nefrekka_2"}), "moon", 40),
         art(unit("nefrekka_2", "Nefrekka, Queen of the Wrapped", 4, 5, 6, "Round Start: Embalm your strongest and weakest other allies. When "
                  "an ally refuses to die, grant it +1|+1. Level up: allies have refused to die 7 times.", kw=["deathless"],
                  abilities=[ab("round_start", [grant("strongest_other_ally", "deathless"), grant("weakest_other_ally", "deathless")]),
                             REFUSES([perm("event_unit", 1, 1)])],
                  champion=True, token=True, level_up={"counter": "refused_death", "at_least": 7, "into": "base:nefrekka_3"}), "moon", 40),
         art(unit("nefrekka_3", "Nefrekka, the Undying Dynasty", 4, 7, 8, "Round Start: Embalm your strongest and weakest other allies. When "
                  "an ally refuses to die, grant it +2|+2 and deal 1 to the enemy Nexus.", kw=["deathless"],
                  abilities=[ab("round_start", [grant("strongest_other_ally", "deathless"), grant("weakest_other_ally", "deathless")]),
                             REFUSES([perm("event_unit", 2, 2), dmg("enemy_nexus", 1)])],
                  champion=True, token=True), "moon", 40),
         deck({"base:nefrekka": 2, "base:tomb_sphinx": 3, "base:shabti_servant": 3, "base:linen_wrappings": 3,
               "base:sarcophagus_bearer": 2, "base:canopic_shrine": 1, "base:rite_of_the_open_mouth": 1}),
         power("relic_scarab_of_the_heart", "Scarab of the Heart", "Nefrekka only. The first ally you summon each round gets Deathless.", [ab("ally_summoned", [grant("event_unit", "deathless")], restriction={"per_round": 1})], rarity="epic"),
         [power("star_nefrekka_1", "Burial Goods I", "Game Start: Create a Tomb Sphinx in hand.", game_start_create("base:tomb_sphinx")),
          power("star_nefrekka_2", "Sweet Myrrh", "When an ally refuses to die, heal your Nexus 1.", [REFUSES([heal("own_nexus", 1)])]),
          power("star_nefrekka_3", "Burial Goods III", "Game Start: Create a Tomb Sphinx and Linen Wrappings in hand.",
                game_start_create("base:tomb_sphinx", "base:linen_wrappings")),
          power("star_nefrekka_4", "Eternal Guard", "Round Start: Grant the weakest ally Deathless.",
                [ab("round_start", [grant("weakest_ally", "deathless")])]),
          power("star_nefrekka_5", "Spite of the Dead", "When an ally refuses to die, deal 1 to the weakest enemy.",
                [REFUSES([dmg("weakest_enemy", 1)])]),
          power("star_nefrekka_6", "Dynasty Without End", "When an ally refuses to die, grant it +1|+1.",
                [REFUSES([perm("event_unit", 1, 1)])])],
         "base:sarcophagus_bearer", ("base:item_padded_vest", "Padded Vest (+0|+3) on Nefrekka"), "base:rite_of_the_open_mouth",
         ["base:tomb_sphinx", "base:linen_wrappings"],
         ("base:linen_wrappings", "base:item_thrift_rune", "Your Linen Wrappings start with Thrift Rune (cost 1 less)"))

# =====================================================================================================================
# Takharu, Scarab Warden (Scarabs dig back into the deck and return stronger)
# =====================================================================================================================
SCARAB = "base:sacred_scarab"
IS_SCARAB = {"type": "event_card_is", "card": SCARAB}
REBORN = {"counter": "scarabs_reborn"}
CARDS.extend([
    art(unit("sacred_scarab", "Sacred Scarab", 1, 2, 1, "When summoned: I get +1|+0 for every 2 Scarabs reborn this game (up to +5). "
             "When I die, I dig back into your deck (a Scarab is reborn).",
             abilities=[ab("on_summon", [perm("self", {"min": [{"div": [REBORN, 2]}, 5]}, 0)]),
                        ab("on_death", [{"op": "shuffle_into_deck", "card": SCARAB}, counter("scarabs_reborn", 1)])]), "moon", 175),
    art(unit("beetle_priest", "Beetle Priest", 2, 2, 2, "When summoned: Summon a Sacred Scarab.",
             abilities=[ab("on_summon", [summon(SCARAB)])]), "spiral", 40),
    art(spell("dawn_of_wings", "Dawn of Wings", 2, "burst", "Summon two Sacred Scarabs.", [summon(SCARAB, 2)]), "moon", 170),
    art(unit("dune_matron", "Dune Matron", 4, 4, 4, "When a Sacred Scarab dies, grant me +1|+1 (once a round).",
             abilities=[ab("ally_dies", [perm("self", 1, 1)], conditions=[IS_SCARAB], restriction={"per_round": 1})]), "moon", 35),
    art(landmark("sunrise_burrow", "Sunrise Burrow", 2, "Round Start: Summon a Sacred Scarab.",
                 [ab("round_start", [summon(SCARAB)])]), "gear", 40),
    art(spell("the_great_swarm", "The Great Swarm", 5, "slow", "Summon four Sacred Scarabs. Grant your allies +1|+0.",
              [summon(SCARAB, 4), perm("all_allies", 1, 0)], champion_spell_of="base:takharu"), "moon", 170),
])
b1.EXTRA_ITEMS["takharu"] = extra_items(("base:beetle_priest", "Beetle Priests"), ("base:dawn_of_wings", "Dawns of Wings"),
                                        ("base:dune_matron", "Dune Matrons"), ("base:beetle_priest", "Beetle Priests"))
champion("takharu", "Takharu", "Scarab Warden", NECRO, "The Burrows Beneath the Sun Gate",
         "Every scarab in the Necropolis knows the way home, and home is Takharu. They go out at dawn, they come back at dusk, "
         "and if one of them falls along the way it simply digs down, comes up again somewhere else and keeps walking.",
         art(unit("takharu", "Takharu", 3, 3, 3, "Round Start: Summon a Sacred Scarab. Level up: 4 Scarabs have been reborn.",
                  abilities=[ab("round_start", [summon(SCARAB)])],
                  champion=True, level_up={"counter": "scarabs_reborn", "at_least": 4, "into": "base:takharu_2"}), "moon", 40),
         art(unit("takharu_2", "Takharu, Herald of the Dawn", 3, 4, 4, "Round Start: Summon two Sacred Scarabs. Level up: 10 Scarabs "
                  "have been reborn.", abilities=[ab("round_start", [summon(SCARAB, 2)])],
                  champion=True, token=True, level_up={"counter": "scarabs_reborn", "at_least": 10, "into": "base:takharu_3"}),
             "moon", 40),
         art(unit("takharu_3", "Takharu, the Sun Reborn", 3, 6, 6, "Round Start: Summon two Sacred Scarabs. When you summon a Sacred "
                  "Scarab, grant it +1|+1.", abilities=[ab("round_start", [summon(SCARAB, 2)]),
                                                         ab("ally_summoned", [perm("event_unit", 1, 1)], conditions=[IS_SCARAB])],
                  champion=True, token=True), "moon", 40),
         deck({"base:takharu": 2, "base:sacred_scarab": 3, "base:beetle_priest": 3, "base:dawn_of_wings": 3, "base:dune_matron": 2,
               "base:sunrise_burrow": 1, "base:the_great_swarm": 1}),
         power("relic_winged_scarab", "Winged Scarab", "Takharu only. When a Sacred Scarab dies, deal 1 to the enemy Nexus (once a round).",
               [ab("ally_dies", [dmg("enemy_nexus", 1)], conditions=[IS_SCARAB], restriction={"per_round": 1})], rarity="epic"),
         [power("star_takharu_1", "First Light I", "Game Start: Create a Beetle Priest in hand.", game_start_create("base:beetle_priest")),
          power("star_takharu_2", "Warm Sand", "When a Sacred Scarab dies, heal your Nexus 1.",
                [ab("ally_dies", [heal("own_nexus", 1)], conditions=[IS_SCARAB])]),
          power("star_takharu_3", "First Light III", "Game Start: Create a Beetle Priest and a Dawn of Wings in hand.",
                game_start_create("base:beetle_priest", "base:dawn_of_wings")),
          power("star_takharu_4", "Old Burrows", "Game Start: 2 Scarabs have been reborn.",
                [ab("game_start", [counter("scarabs_reborn", 2)])]),
          power("star_takharu_5", "Gilded Shells", "When you summon a Sacred Scarab, grant it +0|+1.",
                [ab("ally_summoned", [perm("event_unit", 0, 1)], conditions=[IS_SCARAB])]),
          power("star_takharu_6", "The Sun Always Rises", "Round Start: Summon a Sacred Scarab.", [ab("round_start", [summon(SCARAB)])])],
         "base:dune_matron", ("base:item_padded_vest", "Padded Vest (+0|+3) on Takharu"), "base:the_great_swarm",
         ["base:beetle_priest", "base:dawn_of_wings"],
         ("base:dawn_of_wings", "base:item_thrift_rune", "Your Dawns of Wings start with Thrift Rune (cost 1 less)"))

NEW_IDS = BATCH1_IDS | {x["id"] for x in CARDS + POWERS + RELICS + DECKS + CHAMPS + CONSTS + KEYWORDS}
b1.NEW_IDS = NEW_IDS
b1.FRAGMENT = FRAGMENT

if __name__ == "__main__":
    for kind, entries in [("cards", CARDS), ("powers", POWERS), ("relics", RELICS), ("decks", DECKS),
                          ("champions", CHAMPS), ("constellations", CONSTS), ("keywords", KEYWORDS)]:
        b1.write_fragment(kind, entries)
