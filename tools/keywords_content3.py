"""Keywords content batch 3: four Expansion 1 champions for the batch 1 keywords that had no champion yet, with their
supporting cards and relics. Designed fresh: original names, numbers, text and looks; no card is a port of any
existing game's card.
  Dain Corrowmark (Varrow Marches): the feud-hunter. Rivalry; Rival kills draw cards and level him.
  Vessa Hivecroft (Mirelight Fens): the hive mother. Brood; Broodlings hatch, grow and burn the enemy Nexus.
  Hallam Oakes (Oakhallow): the old oath-knight. Oathbound followers that grow, and Legacy that keeps the growth.
  Ebba Stonemarch (Greywall): the marshal. Muster and recruit units straight from the deck.
The champions go in the bundled Expansion 1 pack (content/packs/expansion1/<kind>/keywords_content3.json); the
supporting cards and universal relics go in base (content/base/<kind>/keywords_content3.json) and every adventure's
pools. Kept as a reference; the JSON wins after tuning (delete the fragment files and re-run to rebuild)."""
import json
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from roster_batch5 import unit, spell, ab, power, counter, perm, temp, art, dmg  # noqa: E402
import keywords_content1 as k1  # noqa: E402
from keywords_content1 import relic, stacks, create, draw, cmp  # noqa: E402

# keywords_content1 builds its own content when imported; start from empty lists and reuse its helpers.
for lst in (k1.CARDS, k1.POWERS, k1.RELICS, k1.DECKS, k1.CHAMPS, k1.CONSTS):
    lst.clear()
CARDS, POWERS, RELICS, DECKS, CHAMPS, CONSTS = k1.CARDS, k1.POWERS, k1.RELICS, k1.DECKS, k1.CHAMPS, k1.CONSTS
champion = k1.champion

B = "content/base/"
FRAGMENT = "keywords_content3.json"
PACK = "expansion1"
PACK_DIR = "content/packs/" + PACK + "/"


def grant(target, kw, duration="permanent", only=None):
    g = {"op": "grant_keyword", "target": target, "keyword": kw, "duration": duration}
    if only:
        g["with_keyword"] = only
    return g


def only(effect, kw):
    effect = dict(effect)
    effect["with_keyword"] = kw
    return effect


def recruit(max_cost, n=1):
    return {"op": "recruit", "count": n, "max_cost": max_cost}


def has_kw(kw):
    return [{"type": "event_unit_has_keyword", "keyword": kw}]


IS_BROODLING = [{"type": "event_card_is", "card": "base:broodling"}]
CHAMP_ATTACKS = [{"type": "event_unit_is_champion"}]

# ---------- Dain Corrowmark (Varrow Marches): Rivalry ----------
CARDS.extend([
    art(unit("bitter_contender", "Bitter Contender", 2, 2, 2, "Rivalry.", kw=["rivalry"]), "claw", 10),
    art(unit("feud_hound", "Feud Hound", 3, 2, 2, "Quick Attack. Rivalry.", kw=["quick_attack", "rivalry"]), "claw", 15),
    art(unit("sworn_challenger", "Sworn Challenger", 4, 3, 3, "Tough. Rivalry.", kw=["tough", "rivalry"]), "crown", 20),
    art(unit("arena_champion", "Arena Champion", 6, 5, 5, "Challenger. Rivalry. When summoned, grant your other allies with Rivalry +1|+1.",
             kw=["challenger", "rivalry"], abilities=[ab("on_summon", [only(perm("other_allies", 1, 1), "rivalry")])]), "crown", 25),
    art(spell("call_out", "Call Out", 1, "burst", "Grant an ally Rivalry and +1|+0 this round.",
              [grant("chosen", "rivalry"), temp("chosen", 1, 0)], "ally_unit"), "claw", 5),
    art(spell("blood_feud", "Blood Feud", 3, "fast", "Grant your allies with Rivalry +1|+1 this round.",
              [only(temp("all_allies", 1, 1), "rivalry")]), "claw", 0),
])
champion("dain", "Dain Corrowmark", "Feud-Hunter", "Varrow Marches",
         "The Corrowmarks and the Ashbys have hated each other for nine generations. Dain is the last Corrowmark, "
         "so he hates everyone on the Ashbys' behalf too, just to be fair.", {"adventures_won": 2},
         art(unit("dain", "Dain Corrowmark", 3, 2, 3,
                  "Rivalry. When my Rival dies, draw 1. Level up: 3 Rivals have been defeated.",
                  kw=["rivalry"], abilities=[ab("on_rival_defeated", [draw(1)])],
                  champion=True, level_up={"counter": "rivals_defeated", "at_least": 3, "into": "base:dain_2"}), "claw", 10),
         art(unit("dain_2", "Dain, the Unrivalled", 3, 4, 4,
                  "Challenger. Rivalry. When my Rival dies, draw 1 and grant your other allies +1|+0.",
                  kw=["challenger", "rivalry"], abilities=[ab("on_rival_defeated", [draw(1), perm("other_allies", 1, 0)])],
                  champion=True, token=True), "claw", 10),
         {"base:dain": 2, "base:bitter_contender": 3, "base:feud_hound": 3, "base:call_out": 3, "base:sworn_challenger": 3,
          "base:blood_feud": 2, "base:arena_champion": 2, "base:duelist": 2, "base:ash_guard": 2, "base:bolt": 2, "base:riposte": 1},
         relic("relic_feud_ledger", "Feud Ledger", "epic", "rivalry",
               "Dain only. When you summon an ally with Rivalry, grant it +1|+0.",
               [ab("ally_summoned", [perm("event_unit", 1, 0)], conditions=has_kw("rivalry"))]),
         [power("star_dain_1", "Old Grudges I", "Game Start: Create a Call Out in hand.", [ab("game_start", [create("base:call_out")])]),
          power("star_dain_3", "Old Grudges III", "Game Start: Create a Call Out in hand. When you summon an ally with Rivalry, grant it +1|+0.",
                [ab("game_start", [create("base:call_out")]),
                 ab("ally_summoned", [perm("event_unit", 1, 0)], conditions=has_kw("rivalry"))]),
          power("star_dain_6", "No Equal", "When you summon an ally with Rivalry, grant it +1|+1. Round Start: Grant your strongest ally Rivalry.",
                [ab("ally_summoned", [perm("event_unit", 1, 1)], conditions=has_kw("rivalry")),
                 ab("round_start", [grant("strongest_ally", "rivalry")])])],
         "base:blood_feud", ("base:item_swift_greaves", "Swift Greaves"), "base:arena_champion", "base:power_deep_roots",
         ["base:bitter_contender", "base:call_out"],
         ("base:sworn_challenger", "base:item_whetstone", "Your Sworn Challengers start with Whetstone"))

# ---------- Vessa Hivecroft (Mirelight Fens): Brood ----------
CARDS.extend([
    art(unit("burrow_tick", "Burrow Tick", 1, 1, 2, "Brood 1.", kw=["brood"]), "maw", 95),
    art(unit("brood_warden", "Brood Warden", 2, 1, 3, "Tough. When you summon a Broodling, grant it +1|+1.",
             abilities=[ab("ally_summoned", [perm("event_unit", 1, 1)], conditions=IS_BROODLING)], kw=["tough"]), "maw", 100),
    art(unit("skittering_matron", "Skittering Matron", 3, 3, 3, "Brood 2.", kw=["brood"], stacks={"brood": 2}), "maw", 105),
    art(unit("hive_tyrant", "Hive Tyrant", 5, 5, 5, "Overwhelm. Brood 3.", kw=["overwhelm", "brood"], stacks={"brood": 3}), "maw", 110),
    art(spell("lay_eggs", "Lay Eggs", 1, "burst", "Grant an ally Brood 2.", [stacks("chosen", "brood", 2)], "ally_unit"), "spiral", 95),
    art(spell("hatching_swarm", "Hatching Swarm", 2, "slow", "Summon 2 Broodlings. Grant your allies Brood 1.",
              [{"op": "summon", "card": "base:broodling", "count": 2}, stacks("all_allies", "brood", 1)]), "spiral", 100),
])
champion("vessa", "Vessa Hivecroft", "Hive Mother", "Mirelight Fens",
         "Vessa keeps bees, moths, beetles and several things nobody has a name for. "
         "She says they're all family. Her neighbours moved away; the family stayed.", {"adventures_won": 2},
         art(unit("vessa", "Vessa Hivecroft", 2, 2, 4,
                  "Brood 2. When summoned, summon a Broodling. Round Start: Grant your weakest ally Brood 1. Level up: 4 Broodlings have hatched.",
                  kw=["brood"], stacks={"brood": 2},
                  abilities=[ab("on_summon", [{"op": "summon", "card": "base:broodling"}]), ab("round_start", [stacks("weakest_ally", "brood", 1)])],
                  champion=True, level_up={"counter": "broodlings", "at_least": 4, "into": "base:vessa_2"}), "maw", 95),
         art(unit("vessa_2", "Vessa, Mother of Thousands", 3, 3, 4,
                  "Brood 3. Round Start: Grant your allies Brood 1. When a Broodling dies, deal 1 to the enemy Nexus.",
                  kw=["brood"], stacks={"brood": 3},
                  abilities=[ab("round_start", [stacks("all_allies", "brood", 1)]),
                             ab("ally_dies", [dmg("enemy_nexus", 1)], conditions=IS_BROODLING)],
                  champion=True, token=True), "maw", 95),
         {"base:vessa": 2, "base:burrow_tick": 3, "base:lay_eggs": 3, "base:brood_warden": 3, "base:hatching_swarm": 2,
          "base:skittering_matron": 3, "base:hive_tyrant": 2, "base:gluttonous_grub": 2, "base:marsh_imp": 2, "base:bone_wisp": 2,
          "base:shieldbearer": 1},
         relic("relic_amber_clutch", "Amber Clutch", "epic", "brood",
               "Vessa only. The first time an ally dies each round, summon a Broodling.",
               [ab("ally_dies", [{"op": "summon", "card": "base:broodling"}], restriction={"per_round": 1})]),
         [power("star_vessa_1", "Teeming I", "The first ally you summon each round gets Brood 1.",
                [ab("ally_summoned", [stacks("event_unit", "brood", 1)], restriction={"per_round": 1})]),
          power("star_vessa_3", "Teeming III", "The first ally you summon each round gets Brood 1. Game Start: Create a Lay Eggs in hand.",
                [ab("ally_summoned", [stacks("event_unit", "brood", 1)], restriction={"per_round": 1}),
                 ab("game_start", [create("base:lay_eggs")])]),
          power("star_vessa_6", "Endless Hive", "The first ally you summon each round gets Brood 1. Your Broodlings get +1|+1.",
                [ab("ally_summoned", [stacks("event_unit", "brood", 1)], restriction={"per_round": 1}),
                 ab("ally_summoned", [perm("event_unit", 1, 1)], conditions=IS_BROODLING)])],
         "base:hatching_swarm", ("base:item_ward_charm", "Ward Charm"), "base:hive_tyrant", "base:power_deep_roots",
         ["base:burrow_tick", "base:lay_eggs"],
         ("base:skittering_matron", "base:item_padded_vest", "Your Skittering Matrons start with Padded Vest"))

# ---------- Hallam Oakes (Oakhallow): Oathbound and Legacy ----------
CARDS.extend([
    art(unit("oathsworn_page", "Oathsworn Page", 1, 1, 2, "Oathbound. Legacy.", kw=["oathbound", "legacy"]), "banner", 120),
    art(unit("order_veteran", "Veteran of the Oak", 3, 3, 3, "Oathbound. Legacy.", kw=["oathbound", "legacy"]), "banner", 125),
    art(unit("knight_errant", "Knight-Errant", 5, 4, 5, "Challenger. Oathbound. Legacy.", kw=["challenger", "oathbound", "legacy"]), "crown", 130),
    art(spell("banner_of_oaths", "Banner of Oaths", 2, "burst", "Grant an ally Oathbound and Legacy.",
              [grant("chosen", "oathbound"), grant("chosen", "legacy")], "ally_unit"), "banner", 115),
    art(spell("oath_renewed", "Oath Renewed", 2, "fast", "Grant your allies with Legacy +1|+1.",
              [only(perm("all_allies", 1, 1), "legacy")]), "sun", 120),
])
champion("hallam", "Hallam Oakes", "Oak-Sworn", "Oakhallow",
         "Sir Hallam swore his oath to an order that disbanded forty years ago. Nobody told him, so he kept recruiting. "
         "The order now has more knights than it ever did.", {"adventures_won": 2},
         art(unit("hallam", "Hallam Oakes", 3, 3, 4,
                  "Legacy. When I attack, grant your allies with Oathbound +1|+1. Level up: I've attacked 2 times.",
                  kw=["legacy"], abilities=[ab("on_attack", [only(perm("other_allies", 1, 1), "oathbound"), counter("oaths")])],
                  champion=True, level_up={"counter": "oaths", "at_least": 2, "into": "base:hallam_2"}), "banner", 120),
         art(unit("hallam_2", "Hallam, the Oath Unbroken", 4, 4, 5,
                  "Tough. Legacy. When I attack, grant your allies with Oathbound +2|+1 and your allies with Legacy +0|+1.",
                  kw=["tough", "legacy"],
                  abilities=[ab("on_attack", [only(perm("other_allies", 2, 1), "oathbound"), only(perm("other_allies", 0, 1), "legacy")])],
                  champion=True, token=True), "banner", 120),
         {"base:hallam": 2, "base:oathsworn_page": 3, "base:order_veteran": 3, "base:banner_of_oaths": 2, "base:knight_errant": 2,
          "base:oath_renewed": 2, "base:blade_initiate": 3, "base:edge_warden": 3, "base:veil_squire": 2, "base:shieldbearer": 2,
          "base:bolt": 1},
         relic("relic_oakheart_signet", "Oakheart Signet", "epic", "oathbound",
               "Hallam only. When you summon an ally with Oathbound, grant it Legacy.",
               [ab("ally_summoned", [grant("event_unit", "legacy")], conditions=has_kw("oathbound"))]),
         [power("star_hallam_1", "Sworn Company I", "Game Start: Create a Banner of Oaths in hand.",
                [ab("game_start", [create("base:banner_of_oaths")])]),
          power("star_hallam_3", "Sworn Company III", "Game Start: Create a Banner of Oaths in hand. Round Start: Grant your weakest ally Oathbound.",
                [ab("game_start", [create("base:banner_of_oaths")]), ab("round_start", [grant("weakest_ally", "oathbound")])]),
          power("star_hallam_6", "The Order Endures", "When your champion attacks, grant your allies with Legacy +1|+0. Round Start: Grant your weakest ally Oathbound.",
                [ab("ally_attacks", [only(perm("all_allies", 1, 0), "legacy")], conditions=CHAMP_ATTACKS, restriction={"per_round": 1}),
                 ab("round_start", [grant("weakest_ally", "oathbound")])])],
         "base:oath_renewed", ("base:item_ward_charm", "Ward Charm"), "base:knight_errant", "base:power_deep_roots",
         ["base:oathsworn_page", "base:banner_of_oaths"],
         ("base:order_veteran", "base:item_padded_vest", "Your Veterans of the Oak start with Padded Vest"))

# ---------- Ebba Stonemarch (Greywall): Muster ----------
CARDS.extend([
    art(unit("raw_levy", "Raw Levy", 1, 1, 2, "Warcry.", kw=["warcry"]), "banner", 30),
    art(unit("drill_yard_sergeant", "Drill-Yard Sergeant", 2, 1, 2, "Muster.", kw=["muster"]), "banner", 35),
    art(unit("levy_captain", "Levy Captain", 3, 2, 2, "Muster. Warcry.", kw=["muster", "warcry"]), "banner", 40),
    art(unit("garrison_commander", "Garrison Commander", 6, 4, 5, "Tough. Muster.", kw=["tough", "muster"]), "crown", 40),
    art(spell("muster_horn", "Muster Horn", 2, "slow", "Recruit a unit that costs 2 or less.", [recruit(2)]), "banner", 45),
    art(spell("call_to_colours", "Call to Colours", 6, "slow", "Recruit 2 units that cost 3 or less.",
              [recruit(3, 2)]), "banner", 50),
])
champion("ebba", "Ebba Stonemarch", "Marshal of Greywall", "Greywall",
         "Ebba can raise a company from a market crowd in the time it takes to ring a bell. "
         "She has done it four times, and the market has never been the same.", {"adventures_won": 2},
         art(unit("ebba", "Ebba Stonemarch", 4, 3, 4,
                  "Round End: If you have 2 or fewer allies, recruit a unit that costs 2 or less. Level up: you've recruited 5 units.",
                  abilities=[ab("round_end", [recruit(2)], conditions=[cmp({"count": "allies"}, "<=", 2)])],
                  champion=True, level_up={"counter": "recruited", "at_least": 5, "into": "base:ebba_2"}), "banner", 40),
         art(unit("ebba_2", "Ebba, Lord Marshal", 4, 4, 5,
                  "Round Start: Recruit a unit that costs 2 or less. When I attack, grant your other allies +1|+0 this round.",
                  abilities=[ab("round_start", [recruit(2)]), ab("on_attack", [temp("other_allies", 1, 0)])],
                  champion=True, token=True), "banner", 40),
         {"base:ebba": 2, "base:raw_levy": 3, "base:drill_yard_sergeant": 3, "base:levy_captain": 3, "base:muster_horn": 2,
          "base:call_to_colours": 2, "base:garrison_commander": 2, "base:recruit": 3, "base:skirmisher": 2, "base:duelist": 2,
          "base:shieldbearer": 1},
         relic("relic_marshals_baton", "Marshal's Baton", "epic", "muster",
               "Ebba only. Round Start: If you have no allies, recruit a unit that costs 2 or less.",
               [ab("round_start", [recruit(2)], conditions=[cmp({"count": "allies"}, "==", 0)])]),
         [power("star_ebba_1", "Standing Levy I", "Game Start: Create a Raw Levy in hand.", [ab("game_start", [create("base:raw_levy")])]),
          power("star_ebba_3", "Standing Levy III", "Game Start: Create a Muster Horn in hand.", [ab("game_start", [create("base:muster_horn")])]),
          power("star_ebba_6", "Endless Ranks", "Game Start: Create a Muster Horn in hand. Round Start: Recruit a unit that costs 1.",
                [ab("game_start", [create("base:muster_horn")]), ab("round_start", [recruit(1)])])],
         "base:muster_horn", ("base:item_ward_charm", "Ward Charm"), "base:garrison_commander", "base:power_deep_roots",
         ["base:raw_levy", "base:drill_yard_sergeant"],
         ("base:levy_captain", "base:item_padded_vest", "Your Levy Captains start with Padded Vest"))

UNIVERSAL_RELICS = [
    relic("relic_duelists_tally", "Duelist's Tally", "rare", "rivalry", "Round Start: Grant your strongest ally Rivalry.",
          [ab("round_start", [grant("strongest_ally", "rivalry")])]),
    relic("relic_brood_jar", "Brood Jar", "common", "brood", "The first ally you summon each battle gets Brood 1.",
          [ab("ally_summoned", [stacks("event_unit", "brood", 1)], restriction={"per_game": 1})]),
    relic("relic_order_charter", "Order Charter", "common", "legacy", "The first ally you summon each battle gets Legacy.",
          [ab("ally_summoned", [grant("event_unit", "legacy")], restriction={"per_game": 1})]),
    relic("relic_recruiting_drum", "Recruiting Drum", "rare", "muster", "Round Start from round 3: Recruit a unit that costs 2 or less. Once per battle.",
          [ab("round_start", [recruit(2)], conditions=[{"type": "round_at_least", "value": 3}], restriction={"per_game": 1})]),
]
RELICS.extend(UNIVERSAL_RELICS)

CHAMP_CARD_IDS = {c["id"] for c in CARDS if c.get("champion")}
MOVED = CHAMP_CARD_IDS | {r["id"] for r in RELICS if r.get("champion")} | {p["id"] for p in POWERS} | \
    {d["id"] for d in DECKS} | {c["id"] for c in CHAMPS} | {c["id"] for c in CONSTS}
BASE_CARDS = [c for c in CARDS if c["id"] not in CHAMP_CARD_IDS]
PACK_CARDS = [c for c in CARDS if c["id"] in CHAMP_CARD_IDS]
NEW_POOL_CARDS = [c["id"] for c in BASE_CARDS if not c.get("token")]


def to_pack(entries):
    text = json.dumps(entries, ensure_ascii=False)
    for old in sorted(MOVED, key=len, reverse=True):
        text = text.replace('"%s"' % old, '"%s:%s"' % (PACK, old.split(":", 1)[1]))
    return json.loads(text)


def write_fragment(folder, kind, entries):
    os.makedirs(folder + kind, exist_ok=True)
    path = folder + kind + "/" + FRAGMENT
    open(path, "w").write(json.dumps({"schema_version": 1, kind: entries}, indent=2, ensure_ascii=False) + "\n")
    print(path, len(entries))


def count_broodlings():
    """The Broodling token counts each hatch (counter "broodlings", for Vessa's level-up)."""
    path = B + "cards/keywords_batch1.json"
    data = json.load(open(path))
    for c in data["cards"]:
        if c["id"] == "base:broodling" and not c.get("abilities"):
            c["abilities"] = [ab("on_summon", [counter("broodlings")])]
    open(path, "w").write(json.dumps(data, indent=2, ensure_ascii=False) + "\n")


if __name__ == "__main__":
    write_fragment(B, "cards", BASE_CARDS)
    write_fragment(B, "relics", UNIVERSAL_RELICS)
    write_fragment(PACK_DIR, "cards", to_pack(PACK_CARDS))
    write_fragment(PACK_DIR, "powers", to_pack(POWERS))
    write_fragment(PACK_DIR, "relics", to_pack([r for r in RELICS if r.get("champion")]))
    write_fragment(PACK_DIR, "decks", to_pack(DECKS))
    write_fragment(PACK_DIR, "champions", to_pack(CHAMPS))
    write_fragment(PACK_DIR, "constellations", to_pack(CONSTS))
    count_broodlings()
    adv = json.load(open(B + "adventures.json"))
    for a in adv["adventures"]:
        pool = a["pools"]["cards"]
        for cid in NEW_POOL_CARDS:
            if cid not in pool:
                pool.append(cid)
        rpool = a["pools"].setdefault("relics", [])
        for r in UNIVERSAL_RELICS:
            if r["id"] not in rpool:
                rpool.append(r["id"])
    open(B + "adventures.json", "w").write(json.dumps(adv, indent=2, ensure_ascii=False) + "\n")
