"""Roster batch 7 source: the first three champions from the design pipeline (docs/designs/champion_designs_pipeline1.md),
designed fresh (original names, numbers, text and looks; no card is a port of any existing game's card):
  Garrow Thane (Cairnreach): the lone champion. Grows while he is your only ally; the deck is spells around him.
  Ilse Morrowlark (Lark's Rest): First Light. Bonuses for the first card you play each round.
  Old Kettu (Barrowback Steppe): ramp. Extra mana gems early, giants later.
Writes its own fragment files (content/base/<kind>/roster_batch7.json) and adds the champions and cards to every
adventure. Kept as a reference; the JSON wins after tuning (delete the fragment files and re-run to rebuild)."""
import json
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from roster_batch5 import unit, spell, ab, power, counter, perm, temp, art  # noqa: E402

B = "content/base/"
FRAGMENT = "roster_batch7.json"

CARDS, POWERS, RELICS, DECKS, CHAMPS, CONSTS = [], [], [], [], [], []


def landmark(id, name, cost, text, abilities, countdown=None, **extra):
    c = {"id": "base:" + id, "name": name, "type": "landmark", "cost": cost, "text": text, "abilities": abilities}
    if countdown:
        c["countdown"] = countdown
    c.update(extra)
    return c


def item(card, item_id):
    return {"card": card, "item": item_id}


def champion(key, name, title2, region, desc, unlock, card1, card2, starter, relic, stars, level5_card, star4_item,
             star5_card, bonus, support, level20):
    """Same package as batches 5 and 6, plus the design pipeline's star 4 (an item on the champion card) and a
    level 20 reward (an item on one of the champion's unique cards)."""
    cid = "base:champ_" + key
    CARDS.extend([card1, card2])
    assert 10 <= sum(starter.values()) <= 40, (key, sum(starter.values()))
    DECKS.append({"id": "base:starter_" + key, "name": "%s (starter)" % title2, "champion": card1["id"], "format": "starter", "cards": starter})
    relic["champion"] = cid
    RELICS.append(relic)
    for s in stars:
        s["kind"] = "star_power"
        s["champion"] = cid
        POWERS.append(s)
    name_of = lambda cid_: next(c["name"] for c in CARDS if c["id"] == cid_)
    l20_card, l20_item, l20_text = level20
    CHAMPS.append({"id": cid, "name": name, "card": card1["id"], "region": region, "description": desc,
                   "starter_deck": "base:starter_" + key, "progression": "base:default_levels",
                   "signature_relic": relic["id"], "unlock": unlock, "support_cards": support,
                   "level_rewards": [
                       {"level": 5, "reward": {"cards": [level5_card]}, "text": "Add a %s to the starting deck" % name_of(level5_card)},
                       {"level": 9, "reward": {"relics": [relic["id"]]}, "text": "Unlock the %s relic" % relic["name"]},
                       {"level": 13, "reward": {"items": [item(card1["id"], "base:item_champions_crest")]},
                        "text": "Your champion cards start with Champion's Crest (+1|+1 and Tough)"},
                       {"level": 20, "reward": {"items": [item(l20_card, l20_item)]}, "text": l20_text}]})
    s1, s3, s6 = stars
    item_id, item_text = star4_item
    nodes = [
        {"id": "s1", "name": "1 Star: " + s1["name"], "kind": "star", "star": 1, "x": 0, "y": 1, "requires": [], "cost": {"fragments": 10}, "effect": {"powers": [s1["id"]]}},
        {"id": "s2", "name": "2 Stars", "kind": "star", "star": 2, "x": 1, "y": 1, "requires": ["s1"], "cost": {"fragments": 25}, "effect": {"max_nexus": 2}},
        {"id": "s3", "name": "3 Stars: " + s3["name"], "kind": "star", "star": 3, "x": 2, "y": 1, "requires": ["s2"], "cost": {"fragments": 50, "star_crystals": 1}, "effect": {"powers": [s3["id"]]}, "replaces": "s1"},
        {"id": "s4", "name": "4 Stars: " + item_text, "kind": "star", "star": 4, "x": 3, "y": 1, "requires": ["s3"], "cost": {"fragments": 80, "star_crystals": 2}, "effect": {"items": [item(card1["id"], item_id)]}},
        {"id": "s5", "name": "5 Stars", "kind": "star", "star": 5, "x": 4, "y": 1, "requires": ["s4"], "cost": {"fragments": 120, "star_crystals": 3}, "effect": {"cards": [star5_card]}},
        {"id": "s6", "name": "6 Stars: " + s6["name"], "kind": "star", "star": 6, "x": 5, "y": 1, "requires": ["s5"], "cost": {"fragments": 200, "nova_crystals": 1}, "effect": {"powers": [s6["id"]]}},
        {"id": "b_blessing", "name": "Blessing Star", "kind": "bonus", "x": 1, "y": 0, "requires": ["s2"], "cost": {"gemstones": 40}, "effect": {"max_nexus": 2}},
        {"id": "b_bounty", "name": "Bounty Star", "kind": "bonus", "x": 2, "y": 2, "requires": ["s3"], "cost": {"gemstones": 60}, "effect": {"start_gold": 15}},
        {"id": "b_discovery", "name": "Discovery Star", "kind": "bonus", "x": 3, "y": 0, "requires": ["s4"], "cost": {"gemstones": 80}, "effect": {"heal_bonus": 2}},
        {"id": "b_wonder", "name": "Wonder Star", "kind": "bonus", "x": 4, "y": 2, "requires": ["s5"], "cost": {"gemstones": 100}, "effect": {"powers": [bonus]}},
        {"id": "b_legends", "name": "Legend Star", "kind": "bonus", "x": 5, "y": 0, "requires": ["s6"], "cost": {"gemstones": 150}, "effect": {"max_nexus": 3}},
    ]
    CONSTS.append({"id": "base:const_" + key, "name": title2 + " Path", "champion": cid, "default": True, "nodes": nodes})


def cmp(left, op, right):
    return {"type": "compare", "left": left, "op": op, "right": right}


def grant(target, kw, duration="permanent"):
    return {"op": "grant_keyword", "target": target, "keyword": kw, "duration": duration}


def dmg(target, n):
    return {"op": "damage", "target": target, "amount": n}


def heal(target, n):
    return {"op": "heal", "target": target, "amount": n}


def draw(n=1, card=None):
    d = {"op": "draw", "amount": n}
    if card:
        d["card"] = card
    return d


def when(effect, conditions):
    e = dict(effect)
    e["conditions"] = conditions
    return e


# ---------- Garrow Thane (Cairnreach): the lone champion ----------
VIGIL = "vigil"
ALONE = [cmp({"count": "allies"}, "==", 1)]
NOT_ALONE = [cmp({"count": "allies"}, "!=", 1)]
DRAW_GARROW = draw(1, "base:garrow")

CARDS.extend([
    art(spell("summit_horn", "Summit Horn", 1, "burst", "Draw a Garrow Thane from your deck.", [DRAW_GARROW]), "horns", 30),
    art(spell("cairn_oath", "Cairn Oath", 2, "burst", "Grant an ally +2|+2 this round. If it's your only ally, grant it permanently instead.",
              [when(temp("chosen", 2, 2), NOT_ALONE), when(perm("chosen", 2, 2), ALONE)], "ally_unit"), "banner", 35),
    art(spell("sentinels_ward", "Sentinel's Ward", 3, "fast", "Grant an ally Barrier and SpellShield this round.",
              [grant("chosen", "barrier", "round"), grant("chosen", "spellshield", "round")], "ally_unit"), "mirror", 45),
    art(spell("pass_collapse", "Pass Collapse", 4, "slow", "Deal 2 to all enemies. If you have 1 or fewer allies, deal 3 instead.",
              [when(dmg("all_enemies", 2), [cmp({"count": "allies"}, ">", 1)]),
               when(dmg("all_enemies", 3), [cmp({"count": "allies"}, "<=", 1)])]), "claw", 25),
    art(unit("cairn_echo", "Cairn Echo", 1, 2, 2, "Ephemeral. One of the old watch, back for one more night.", kw=["ephemeral"]), "horns", 210),
    art(spell("roll_call", "Roll Call", 2, "slow", "Summon 2 Cairn Echoes.", [{"op": "summon", "card": "base:cairn_echo", "count": 2}]), "banner", 215),
    art(landmark("watchfire_cairn", "Watchfire Cairn", 2, "Round Start: If you have exactly 1 ally, grant it +1|+0 and heal it 2.",
                 [ab("round_start", [perm("strongest_ally", 1, 0), heal("strongest_ally", 2)], conditions=ALONE)]), "flame", 30),
])
champion("garrow", "Garrow Thane", "Last Sentinel", "Cairnreach",
         "The watch order of Cairnreach pass numbered three hundred. Garrow built the other two hundred and ninety-nine cairns himself, "
         "and he still answers the evening roll call for everyone.", {"adventures_won": 1},
         art(unit("garrow", "Garrow Thane", 3, 3, 5,
                  "Round Start: If I'm your only ally, grant me +1|+1 and add 1 Vigil. When I block while I'm your only ally, "
                  "grant me +2|+0 this round and add 1 Vigil. Level up: 3 Vigil.",
                  abilities=[ab("round_start", [perm("self", 1, 1), counter(VIGIL)], conditions=ALONE),
                             ab("on_block", [temp("self", 2, 0), counter(VIGIL)], conditions=ALONE)],
                  champion=True, level_up={"counter": VIGIL, "at_least": 3, "into": "base:garrow_2"}), "banner", 30),
         art(unit("garrow_2", "Garrow, the Pass Unbroken", 3, 6, 8,
                  "Round Start: If I'm your only ally, grant me +2|+0 and Barrier this round. When I attack while I'm your only ally, draw 1. "
                  "When I block while I'm your only ally, grant me +2|+0 this round.",
                  kw=["tough", "overwhelm"],
                  abilities=[ab("round_start", [temp("self", 2, 0), grant("self", "barrier", "round")], conditions=ALONE),
                             ab("on_attack", [draw(1)], conditions=ALONE),
                             ab("on_block", [temp("self", 2, 0)], conditions=ALONE)],
                  champion=True, token=True), "banner", 30),
         {"base:garrow": 3, "base:summit_horn": 3, "base:cairn_oath": 3, "base:sentinels_ward": 2, "base:pass_collapse": 3,
          "base:watchfire_cairn": 1, "base:cairn_echo": 3, "base:roll_call": 3, "base:bolt": 3, "base:ward": 2,
          "base:unbroken_promise": 2, "base:stand_together": 2},
         power("relic_cairnstone_shard", "Cairnstone Shard",
               "Garrow only. Game Start: Draw a Garrow Thane from your deck. Round Start: If you have exactly 1 ally, grant it SpellShield this round.",
               [ab("game_start", [DRAW_GARROW]),
                ab("round_start", [grant("strongest_ally", "spellshield", "round")], conditions=ALONE)], rarity="epic"),
         [power("star_garrow_1", "Lone Vigil I", "Game Start: Draw a Garrow Thane from your deck.", [ab("game_start", [DRAW_GARROW])]),
          power("star_garrow_3", "Lone Vigil III",
                "Game Start: Draw a Garrow Thane from your deck. Round Start: If you have exactly 1 ally, grant it +1|+1.",
                [ab("game_start", [DRAW_GARROW]), ab("round_start", [perm("strongest_ally", 1, 1)], conditions=ALONE)]),
          power("star_garrow_6", "The Pass Holds",
                "Round End: If you have exactly 1 ally, heal it fully, grant it +1|+1 and heal your Nexus 2.",
                [ab("round_end", [heal("strongest_ally", 99), perm("strongest_ally", 1, 1), heal("own_nexus", 2)], conditions=ALONE)])],
         "base:sentinels_ward", ("base:item_ward_charm", "Ward Charm"), "base:cairn_oath", "base:power_war_banner",
         ["base:watchfire_cairn", "base:cairn_oath"],
         ("base:cairn_oath", "base:item_thrift_rune", "Your Cairn Oaths start with Thrift Rune (costs 1 less)"))

# ---------- Ilse Morrowlark (Lark's Rest): First Light, the first card you play each round ----------
DAWNS = "dawns"
FIRST = [cmp({"counter": "cards_played_round"}, "==", 1)]
NOT_FIRST = [cmp({"counter": "cards_played_round"}, "!=", 1)]

CARDS.extend([
    art(unit("matins_novice", "Matins Novice", 1, 1, 2, "First Light: Grant me +1|+1.",
             abilities=[ab("on_summon", [perm("self", 1, 1)], conditions=FIRST)]), "sun", 45),
    art(spell("sunrise_charge", "Sunrise Charge", 2, "fast", "Deal 2 to an enemy. First Light: Deal 4 instead.",
              [when(dmg("chosen", 2), NOT_FIRST), when(dmg("chosen", 4), FIRST)], "enemy_unit"), "sun", 35),
    art(unit("bellrope_acolyte", "Bellrope Acolyte", 3, 3, 3, "First Light: Draw 1.",
             abilities=[ab("on_summon", [draw(1)], conditions=FIRST)]), "banner", 50),
    art(spell("long_shadow", "Long Shadow", 3, "slow", "Grant all allies +1|+0 this round. First Light: +2|+1 instead.",
              [when(temp("all_allies", 1, 0), NOT_FIRST), when(temp("all_allies", 2, 1), FIRST)]), "moon", 260),
    art(unit("sunrise_vigil", "Sunrise Vigil", 5, 4, 5, "First Light: Summon a Matins Novice.",
             abilities=[ab("on_summon", [{"op": "summon", "card": "base:matins_novice"}], conditions=FIRST)]), "sun", 40),
])
champion("ilse", "Ilse Morrowlark", "First Light", "Lark's Rest",
         "The bell-ringers of Lark's Rest strike one note at sunrise and believe the first thing done each day decides the rest of it. "
         "Ilse is the youngest ringer the monastery has ever had, and she has never once rung late.", {},
         art(unit("ilse", "Ilse Morrowlark", 2, 2, 3,
                  "When you play your first card each round, grant me +1|+0 this round and add 1 Dawn. Level up: 4 Dawns.",
                  abilities=[ab("card_played", [temp("self", 1, 0), counter(DAWNS)], conditions=FIRST)],
                  champion=True, level_up={"counter": DAWNS, "at_least": 4, "into": "base:ilse_2"}), "sun", 45),
         art(unit("ilse_2", "Ilse, Morning Bell", 2, 4, 5,
                  "When you play your first card each round, grant all allies +1|+0 this round and draw 1.",
                  abilities=[ab("card_played", [temp("all_allies", 1, 0), draw(1)], conditions=FIRST)],
                  champion=True, token=True), "sun", 45),
         {"base:ilse": 2, "base:matins_novice": 3, "base:sunrise_charge": 3, "base:bellrope_acolyte": 3, "base:long_shadow": 2,
          "base:sunrise_vigil": 2, "base:skirmisher": 2, "base:duelist": 2, "base:overclock": 2, "base:forward_march": 2,
          "base:scribe": 2, "base:recruit": 2},
         power("relic_bronze_matin_bell", "Bronze Matin Bell",
               "Ilse only. When you play your first card each round, heal your Nexus 1 and gain 1 spell mana.",
               [ab("card_played", [heal("own_nexus", 1), {"op": "gain_spell_mana", "amount": 1}], conditions=FIRST)], rarity="epic"),
         [power("star_ilse_1", "Morning Bell I", "Game Start: Add 1 Dawn.", [ab("game_start", [counter(DAWNS)])]),
          power("star_ilse_3", "Morning Bell III",
                "Game Start: Add 1 Dawn. Round Start: Reduce the cost of the costliest card in your hand by 1.",
                [ab("game_start", [counter(DAWNS)]),
                 ab("round_start", [{"op": "reduce_cost", "cards": "costliest_hand_card", "amount": 1}])]),
          power("star_ilse_6", "Daylong",
                "When you play your first card each round: if it's a unit, grant it +2|+2; if it's a spell, draw 1.",
                [ab("card_played", [perm("event_unit", 2, 2)], conditions=FIRST + [{"type": "event_card_type", "card_type": "unit"}]),
                 ab("card_played", [draw(1)], conditions=FIRST + [{"type": "event_card_type", "card_type": "spell"}])])],
         "base:matins_novice", ("base:item_swift_greaves", "Swift Greaves"), "base:bellrope_acolyte", "base:power_ember",
         ["base:matins_novice", "base:bellrope_acolyte"],
         ("base:sunrise_charge", "base:item_spark_rune", "Your Sunrise Charges start with Spark Rune (also deal 1 to the enemy Nexus)"))

# ---------- Old Kettu (Barrowback Steppe): ramp into giants ----------
HIGH_GROUND = "high_ground"
GEMS_8 = [cmp({"count": "gems"}, ">=", 8)]
GEM = {"op": "gain_gem", "amount": 1}

CARDS.extend([
    art(unit("shellback_hermit", "Shellback Hermit", 3, 1, 4, "When summoned: Gain 1 mana gem.",
             abilities=[ab("on_summon", [GEM])]), "horns", 95),
    art(spell("deep_rains", "Deep Rains", 3, "slow", "Gain 1 mana gem. Draw 1.", [GEM, draw(1)]), "wave", 110),
    art(landmark("stonebloom", "Stonebloom", 3, "Countdown 3: Gain 1 mana gem and refill 3 mana.",
                 [ab("on_countdown", [GEM, {"op": "refill_mana", "amount": 3}])], countdown=3), "sun", 90),
    art(unit("barrowback_titan", "Barrowback Titan", 9, 9, 9, "When summoned: Deal 2 to all enemies.", kw=["titanic", "overwhelm"],
             abilities=[ab("on_summon", [dmg("all_enemies", 2)])]), "horns", 80),
    art(spell("quake_stride", "Quake Stride", 6, "slow",
              "Deal damage to all enemies equal to half your strongest ally's Power (at least 1).",
              [dmg("all_enemies", {"max": [1, {"div": [{"stat": "power", "of": "strongest_ally"}, 2]}]})]), "claw", 70),
])
champion("kettu", "Old Kettu", "Walking Hill", "Barrowback Steppe",
         "A tortoise the size of a hill, with a village of hermits living on its shell. It sleeps for years at a time; "
         "when it wakes and walks, the maps have to be redrawn.", {"adventures_won": 3},
         art(unit("kettu", "Old Kettu", 4, 3, 6,
                  "When summoned: Gain 1 mana gem. Level up: a round starts while I'm on the board and you have 8 or more mana gems.",
                  kw=["tough"],
                  abilities=[ab("on_summon", [GEM]), ab("round_start", [counter(HIGH_GROUND)], conditions=GEMS_8)],
                  champion=True, level_up={"counter": HIGH_GROUND, "at_least": 1, "into": "base:kettu_2"}), "horns", 85),
         art(unit("kettu_2", "Old Kettu, Mountain Awake", 4, 8, 8,
                  "Round Start: Reduce the cost of the costliest card in your hand by 1.",
                  kw=["titanic", "overwhelm"],
                  abilities=[ab("round_start", [{"op": "reduce_cost", "cards": "costliest_hand_card", "amount": 1}])],
                  champion=True, token=True), "horns", 85),
         {"base:kettu": 2, "base:shellback_hermit": 3, "base:deep_rains": 3, "base:stonebloom": 2, "base:barrowback_titan": 2,
          "base:quake_stride": 1, "base:colossus": 2, "base:reedback_colossus": 1, "base:shieldbearer": 3, "base:troll": 3,
          "base:oathstone_golem": 3, "base:bolt": 2},
         power("relic_moss_grown_bell", "Moss-Grown Bell",
               "Kettu only. Game Start: Gain 1 mana gem. Round Start: If you have 8 or more mana gems, heal your Nexus 2.",
               [ab("game_start", [GEM]), ab("round_start", [heal("own_nexus", 2)], conditions=GEMS_8)], rarity="epic"),
         [power("star_kettu_1", "Rooted I", "Game Start: Gain 1 mana gem.", [ab("game_start", [GEM])]),
          power("star_kettu_3", "Rooted III", "Game Start: Gain 1 mana gem and draw 1.", [ab("game_start", [GEM, draw(1)])]),
          power("star_kettu_6", "The Land Moves",
                "Round Start: If you have 10 mana gems, grant your strongest ally +3|+3 and Overwhelm.",
                [ab("round_start", [perm("strongest_ally", 3, 3), grant("strongest_ally", "overwhelm")],
                    conditions=[cmp({"count": "gems"}, ">=", 10)])])],
         "base:deep_rains", ("base:item_padded_vest", "Padded Vest"), "base:barrowback_titan", "base:power_deep_roots",
         ["base:shellback_hermit", "base:deep_rains"],
         ("base:barrowback_titan", "base:item_lean_build", "Your Barrowback Titans start with Lean Build (costs 1 less)"))

NEW_POOL_CARDS = [c["id"] for c in CARDS if not c.get("token") and not c.get("champion")]


# ---------- write ----------
def write_fragment(kind, entries):
    os.makedirs(B + kind, exist_ok=True)
    path = B + kind + "/" + FRAGMENT
    json.dump({"schema_version": 1, kind: entries}, open(path, "w"), indent=2, ensure_ascii=False)
    open(path, "a").write("\n")
    print(path, len(entries))


if __name__ == "__main__":
    write_fragment("cards", CARDS)
    write_fragment("powers", POWERS)
    write_fragment("relics", RELICS)
    write_fragment("decks", DECKS)
    write_fragment("champions", CHAMPS)
    write_fragment("constellations", CONSTS)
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
