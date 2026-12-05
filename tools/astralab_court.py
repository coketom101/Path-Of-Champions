"""Fifteen new champions for Thomas's three Astralab packs, five per pack (Thomas, 2026-12-05: "5 more champions for each
of the regions for astralab import", the regions being Reign of Torment, Order of the Eternal Light and The Final
Revelation; each with a unique playstyle and "really fun to play"). Design doc: https://claude.ai/artifact/Y9kZBUJRpdzChp4thCyPb8 (summary in docs/designs/astralab_court.md).

All original characters, names, text and art. This script is the single source: it writes the Realmsworn content as
fragment files in the three bundled packs (content/packs/astra_<pack>/<kind>/court.json), and
tools/export_astralab.py turns the same cards into updated .astrapack files for astralab.win.

The new decks use the packs' original cards too (Torment Acolyte, Divine Blessing, Ancient Prayer...), so the
champions belong to their pack in both games.

Run:  python tools/astralab_court.py            (rewrites the court.json fragments; idempotent)
"""
import json
import os
import re
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from roster_batch5 import unit, spell, ab, power, counter, perm, art  # noqa: E402
from roster_batch7 import landmark, grant, heal, draw, dmg  # noqa: E402

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
FRAGMENT = "court.json"
KINDS = ["keywords", "cards", "powers", "relics", "decks", "champions", "constellations"]

# Every entry is written with a "base:" id first and moved to its pack by to_pack (same pattern as the Worlds Beyond
# batches). Each pack collects its own lists.
PACKS = {}


class Pack:
    def __init__(self, pid, region, set_name):
        self.pid, self.region, self.set_name = pid, region, set_name
        self.lists = {k: [] for k in KINDS}
        self.profile = {}
        PACKS[pid] = self


def temp(target, p, h):
    return {"op": "buff", "target": target, "power": p, "health": h, "duration": "round"}


def summon(card, n=1):
    e = {"op": "summon", "card": card}
    if n != 1:
        e["count"] = n
    return e


def create(card):
    return {"op": "create", "card": card}


def stun(target):
    return {"op": "stun", "target": target}


def capture(target, holder=None):
    e = {"op": "capture", "target": target}
    if holder:
        e["holder"] = holder
    return e


def revive(n=1, ephemeral=False):
    e = {"op": "revive", "count": n}
    if ephemeral:
        e["ephemeral"] = True
    return e


def kill(target):
    return {"op": "kill", "target": target}


def keyword(pack, key, name, text, abilities, **extra):
    k = {"id": "base:" + key, "name": name, "text": text, "abilities": abilities}
    k.update(extra)
    pack.lists["keywords"].append(k)
    return "base:" + key


def game_start_create(*cards):
    return [ab("game_start", [create(c) for c in cards])]


def summoned(effects, **kw):
    return ab("ally_summoned", effects, **kw)


def extra_items(a, b, c, d):
    """Starting-deck items from champion levels 3, 7, 11 and 24 (the power pass's pattern)."""
    return [(a[0], "base:item_padded_vest", "Your %s start with Padded Vest (+0|+3)" % a[1]),
            (b[0], "base:item_thrift_rune", "Your %s start with Thrift Rune (cost 1 less)" % b[1]),
            (c[0], "base:item_ward_charm", "Your %s start with Ward Charm (Barrier)" % c[1]),
            (d[0], "base:item_giants_pulse", "Your %s start with Giant's Pulse (+3|+3 and Regeneration)" % d[1])]


def champion(pack, key, name, title2, homeland, desc, forms, cards, starter, relic, stars, level5_card, star4_item,
             star5_card, support, level20, items, profile):
    """A champion with its three forms, own cards, a 40-card starter deck (own cards + the pack's originals), a
    signature relic, six star powers (the 3-star upgrades and replaces the 1-star) and the usual level rewards."""
    L = pack.lists
    cid = "base:champ_" + key
    card1 = forms[0]
    L["cards"].extend(forms)
    L["cards"].extend(cards)
    assert sum(starter.values()) == 40, (key, sum(starter.values()))
    L["decks"].append({"id": "base:starter_" + key, "name": "%s (starter)" % title2, "champion": card1["id"],
                       "format": "starter", "cards": starter})
    relic["champion"] = cid
    L["relics"].append(relic)
    for s in stars:
        s["kind"] = "star_power"
        s["champion"] = cid
        L["powers"].append(s)
    known = {c["id"]: c["name"] for c in L["cards"]}
    l20_card, l20_item, l20_text = level20
    ex = items
    pack.profile[key] = profile
    L["champions"].append({
        "id": cid, "name": name, "card": card1["id"], "region": pack.region, "homeland": homeland, "description": desc,
        "playstyle": profile[0], "themes": profile[1], "difficulty": profile[2],
        "starter_deck": "base:starter_" + key, "progression": "base:default_levels",
        "signature_relic": relic["id"], "unlock": {"adventures_won": 2}, "support_cards": support,
        "level_rewards": [
            {"level": 3, "reward": {"items": [{"card": ex[0][0], "item": ex[0][1]}]}, "text": ex[0][2]},
            {"level": 5, "reward": {"cards": [level5_card]}, "text": "Add a %s to the starting deck" % known[level5_card]},
            {"level": 7, "reward": {"items": [{"card": ex[1][0], "item": ex[1][1]}]}, "text": ex[1][2]},
            {"level": 9, "reward": {"relics": [relic["id"]]}, "text": "Unlock the %s relic" % relic["name"]},
            {"level": 11, "reward": {"items": [{"card": ex[2][0], "item": ex[2][1]}]}, "text": ex[2][2]},
            {"level": 13, "reward": {"items": [{"card": card1["id"], "item": "base:item_champions_crest"}]},
             "text": "Your champion cards start with Champion's Crest (+1|+1 and Tough)"},
            {"level": 20, "reward": {"items": [{"card": l20_card, "item": l20_item}]}, "text": l20_text},
            {"level": 24, "reward": {"items": [{"card": ex[3][0], "item": ex[3][1]}]}, "text": ex[3][2]}]})
    s1, s2, s3, s4, s5, s6 = stars
    item_id, _ = star4_item
    star = lambda i, s, x, req, cost, effect, **more: dict(
        {"id": "s%d" % i, "name": "%d Star%s: %s" % (i, "" if i == 1 else "s", s["name"]), "kind": "star", "star": i,
         "x": x, "y": 1, "requires": req, "cost": cost, "effect": effect}, **more)
    nodes = [
        star(1, s1, 0, [], {"fragments": 10}, {"powers": [s1["id"]]}),
        star(2, s2, 1, ["s1"], {"fragments": 25}, {"max_nexus": 2, "powers": [s2["id"]]}),
        star(3, s3, 2, ["s2"], {"fragments": 50, "star_crystals": 1}, {"powers": [s3["id"]]}, replaces="s1"),
        star(4, s4, 3, ["s3"], {"fragments": 80, "star_crystals": 2},
             {"items": [{"card": card1["id"], "item": item_id}], "powers": [s4["id"]]}),
        star(5, s5, 4, ["s4"], {"fragments": 120, "star_crystals": 3}, {"cards": [star5_card], "powers": [s5["id"]]}),
        star(6, s6, 5, ["s5"], {"fragments": 200, "nova_crystals": 1}, {"powers": [s6["id"]]}),
        {"id": "b_blessing", "name": "Blessing Star", "kind": "bonus", "x": 1, "y": 0, "requires": ["s2"], "cost": {"gemstones": 40}, "effect": {"max_nexus": 2}},
        {"id": "b_bounty", "name": "Bounty Star", "kind": "bonus", "x": 2, "y": 2, "requires": ["s3"], "cost": {"gemstones": 60}, "effect": {"start_gold": 15}},
        {"id": "b_discovery", "name": "Discovery Star", "kind": "bonus", "x": 3, "y": 0, "requires": ["s4"], "cost": {"gemstones": 80}, "effect": {"heal_bonus": 2}},
        {"id": "b_wonder", "name": "Wonder Star", "kind": "bonus", "x": 4, "y": 2, "requires": ["s5"], "cost": {"gemstones": 100},
         "effect": {"powers": ["base:power_war_banner"]}},
        {"id": "b_legends", "name": "Legend Star", "kind": "bonus", "x": 5, "y": 0, "requires": ["s6"], "cost": {"gemstones": 150}, "effect": {"max_nexus": 3}},
    ]
    L["constellations"].append({"id": "base:const_" + key, "name": title2 + " Path", "champion": cid, "default": True, "nodes": nodes})


def forms(key, names, cost, stats, kws, texts, abilities, level_ups, motif, hue, spell_id):
    """The three champion forms: key, key_2, key_3. level_ups = [(counter, n1), (counter, n2)]."""
    out = []
    for i in range(3):
        cid = key if i == 0 else "%s_%d" % (key, i + 1)
        extra = {"champion": True}
        if i > 0:
            extra["token"] = True
        if i < 2:
            counter_name, need = level_ups[i]
            extra["level_up"] = {"counter": counter_name, "at_least": need, "into": "base:%s_%d" % (key, i + 2)}
        c = unit(cid, names[i], cost, stats[i][0], stats[i][1], texts[i], kw=kws[i], abilities=abilities[i], **extra)
        out.append(art(c, motif, hue))
    return out


def cmp(left, op, right):
    return {"type": "compare", "left": left, "op": op, "right": right}


def when(effect, conditions):
    e = dict(effect)
    e["conditions"] = conditions
    return e


def has_kw(kw):
    return {"type": "event_unit_has_keyword", "keyword": kw}


def not_(cond):
    return {"type": "not", "condition": cond}


def round_div(n):
    return {"div": [{"round": True}, n]}


HAND_LOW = [cmp({"count": "hand"}, "<=", 2)]
HAND_EMPTY = [cmp({"count": "hand"}, "<=", 0)]
NEXUS_LOW = [cmp({"mul": [{"nexus": "own"}, 2]}, "<=", {"nexus_max": "own"})]
HAS_FOLLOWER = [cmp({"count": "enemies"}, ">=", 1)]
ROUND_EVEN = [cmp({"mod": [{"round": True}, 2]}, "==", 0)]


def enemy_discard(n=1):
    return {"op": "discard", "side": "enemy", "amount": n, "pick": "random"}


def borrow(target):
    return {"op": "steal_unit", "target": target, "until": "round_end", "mark": "base:puppet"}


def plant(card, n, within=6):
    """Hexes go among the top cards of the enemy deck, so they go off within a few rounds."""
    return {"op": "shuffle_into_deck", "side": "enemy", "card": card, "count": n, "within": within}


def execute(n, per_kill=None):
    e = {"op": "execute", "amount": n}
    if per_kill:
        e["per_kill"] = per_kill
    return e


def invert(target):
    return {"op": "swap_stats", "target": target}


def grow_hand(cards, p, h):
    return {"op": "buff_hand", "cards": cards, "power": p, "health": h}


def drain(target, n):
    return {"op": "drain", "target": target, "amount": n}


def gkw(target, kw, duration="permanent"):
    return {"op": "grant_keyword", "target": target, "keyword": kw, "duration": duration}


def transform(target, card):
    return {"op": "transform", "target": target, "card": card}


def enemy_draws(n=1):
    return {"op": "draw", "side": "enemy", "amount": n}


def rally():
    return {"op": "rally"}


# ---------- Star powers: six different ideas per champion (Thomas, 2026-12-05: no star may repeat another star's
# effect or clog the hand with the same card; 4- and 6-stars are big; the 6-star changes how the champion plays). ----------
IS_CHAMP = [{"type": "event_unit_is_champion"}]
ONCE = {"per_round": 1}


def champ_gets(kw):
    """When you summon a champion, grant it a keyword."""
    return [summoned([gkw("event_unit", kw)], conditions=IS_CHAMP)]


def court_stars(key):
    """The six star powers of a court champion, as (name, text, abilities)."""
    k = globals()
    S = {
        "sorrowyn": lambda: [
            ("Veiled Grief", "When you summon a champion, grant it Elusive.", champ_gets("elusive")),
            ("Taste of Ash", "When your opponent discards, deal 1 to the enemy Nexus (3 times a round).",
             [ab("enemy_discards", [dmg("enemy_nexus", 1)], restriction={"per_round": 3})]),
            ("Nothing to Hold", "When your opponent discards, grant your strongest ally +1|+0.",
             [ab("enemy_discards", [perm("strongest_ally", 1, 0)])]),
            ("Empty Chairs", "Round Start: If your opponent has 1 or fewer cards in hand, Rally.",
             [ab("round_start", [rally()], conditions=[cmp({"count": "enemy_hand"}, "<=", 1)])]),
            ("Weight of Sorrow", "When your opponent discards, the cards in their hand cost 1 more (once a round).",
             [ab("enemy_discards", [{"op": "tax", "cards": "hand", "amount": 1}], restriction=ONCE)]),
            ("Endless Mourning", "Round Start: Your opponent discards a random card. If their hand is then empty, deal 3 to "
             "the enemy Nexus.",
             [ab("round_start", [enemy_discard(1), when(dmg("enemy_nexus", 3), [cmp({"count": "enemy_hand"}, "<=", 0)])])]),
        ],
        "casimir": lambda: [
            ("Opening Act", "Game Start: Create a Marionette in hand.", game_start_create("base:marionette")),
            ("Strings Attached", "When you take an enemy unit, grant it Challenger this round.",
             [ab("you_steal", [gkw("event_unit", "challenger", "round")])]),
            ("Applause", "When you take an enemy unit, grant your allies +1|+0 this round (once a round).",
             [ab("you_steal", [temp("all_allies", 1, 0)], restriction=ONCE)]),
            ("Encore", "When a Puppet dies on your side, deal 2 to the enemy Nexus and draw 1 (once a round).",
             [ab("ally_dies", [dmg("enemy_nexus", 2), draw(1)], conditions=k["PUPPET_DIES"], restriction=ONCE)]),
            ("Curtain Rises", "When you summon a champion, take the strongest enemy follower until Round End.",
             [summoned([borrow("strongest_enemy_follower")], conditions=IS_CHAMP)]),
            ("Grand Production", "Round Start: Take the strongest enemy follower until Round End. The whole show is yours.",
             [ab("round_start", [borrow("strongest_enemy_follower")], conditions=HAS_FOLLOWER)]),
        ],
        "ysgarde": lambda: [
            ("Iron Crown", "When you summon a champion, grant it Lifesteal.", champ_gets("lifesteal")),
            ("Grievance Ledger", "When your Nexus takes damage, draw 1 (once a round).",
             [ab("nexus_damaged", [draw(1)], restriction=ONCE)]),
            ("Thorned Walls", "When your Nexus takes damage, grant your weakest ally +1|+1 (once a round).",
             [ab("nexus_damaged", [perm("weakest_ally", 1, 1)], restriction=ONCE)]),
            ("Old Wounds", "Round Start: Deal 1 to your Nexus and grant your strongest ally +2|+1.",
             [ab("round_start", [dmg("own_nexus", 1), perm("strongest_ally", 2, 1)])]),
            ("Answer in Kind", "When your Nexus takes damage, deal 1 to the strongest enemy (once a round).",
             [ab("nexus_damaged", [dmg("strongest_enemy", 1)], restriction=ONCE)]),
            ("Mirror of Hate", "When your Nexus takes damage, deal the same amount to the enemy Nexus (twice a round).",
             [ab("nexus_damaged", [dmg("enemy_nexus", {"event_amount": True})], restriction={"per_round": 2})]),
        ],
        "grizelda": lambda: [
            ("Black Cat", "Game Start: Plant 2 Hexes in your opponent's deck.", [ab("game_start", [plant(k["HEX"], 2)])]),
            ("Familiar's Gift", "When a Hex goes off, grant your weakest ally +1|+1.",
             [ab("hex_bursts", [perm("weakest_ally", 1, 1)])]),
            ("Evil Eye", "When a Hex goes off, Stun the strongest enemy (once a round).",
             [ab("hex_bursts", [stun("strongest_enemy")], restriction=ONCE)]),
            ("Bubbling Cauldron", "Round Start: Plant a Hex among the top 3 cards of your opponent's deck.",
             [ab("round_start", [plant(k["HEX"], 1, within=3)])]),
            ("Hexed Doll", "When a Hex goes off, deal 1 more to the enemy Nexus.", [ab("hex_bursts", [dmg("enemy_nexus", 1)])]),
            ("Witching Hour", "When a Hex goes off, deal 1 to all enemies (twice a round).",
             [ab("hex_bursts", [dmg("all_enemies", 1)], restriction={"per_round": 2})]),
        ],
        "brask": lambda: [
            ("Waiting Guard", "Game Start: Summon a Headsman's Guard.", [ab("game_start", [summon("base:headsmans_guard")])]),
            ("Grim Tally", "When an enemy dies, grant your champions +1|+0 (twice a round).",
             [ab("enemy_dies", [perm("ally_champions", 1, 0)], restriction={"per_round": 2})]),
            ("Gallows Hum", "When an enemy dies, deal 1 to the enemy Nexus (3 times a round).",
             [ab("enemy_dies", [dmg("enemy_nexus", 1)], restriction={"per_round": 3})]),
            ("Chopping Block", "Round Start: Deal 2 to the weakest enemy and 1 to the strongest enemy. Grant your champions "
             "+2|+0 this round.",
             [ab("round_start", [dmg("weakest_enemy", 2), dmg("strongest_enemy", 1), temp("ally_champions", 2, 0)])]),
            ("Dreaded Name", "When you summon a champion, Stun the strongest enemy.",
             [summoned([stun("strongest_enemy")], conditions=IS_CHAMP)]),
            ("Final Sentence", "Round End: Kill each enemy with 2 Health or less. Each one killed deals 1 to the enemy Nexus.",
             [ab("round_end", [execute(2, per_kill=[dmg("enemy_nexus", 1)])])]),
        ],
        "celestine": lambda: [
            ("First Blessing", "Game Start: Create a Holy Oil in hand.", game_start_create("base:holy_oil")),
            ("Patient Faith", "Round Start: Grant the costliest unit in your hand +1|+1.", [ab("round_start", k["ANOINT_FX"])]),
            ("Consecrated", "When you summon a unit that costs 5 or more, grant it Barrier.",
             [summoned([gkw("event_unit", "barrier")], conditions=[cmp({"stat": "cost", "of": "event_unit"}, ">=", 5)])]),
            ("Reliquary", "Round Start: The costliest unit in your hand costs 1 less.",
             [ab("round_start", [{"op": "reduce_cost", "cards": "costliest_hand_unit", "amount": 1}])]),
            ("Oil Lamp", "When you summon an ally with Anoint, draw 1 (once a round).",
             [summoned([draw(1)], conditions=[has_kw(k["ANOINT"])], restriction=ONCE)]),
            ("Crowned in Light", "When you summon a unit that costs 6 or more, grant it Overwhelm and your other allies +1|+1.",
             [summoned([gkw("event_unit", "overwhelm"), perm("other_allies", 1, 1)],
                       conditions=[cmp({"stat": "cost", "of": "event_unit"}, ">=", 6)])]),
        ],
        "aldwin": lambda: [
            ("Shining Plate", "When you summon a champion, grant it Challenger.", champ_gets("challenger")),
            ("Tempered Shields", "When an ally's Barrier breaks, grant it +1|+0.",
             [ab("ally_barrier_breaks", [perm("event_unit", 1, 0)])]),
            ("Shield Brothers", "When an ally's Barrier breaks, draw 1 (once a round).",
             [ab("ally_barrier_breaks", [draw(1)], restriction=ONCE)]),
            ("Bright Shields", "Round Start: Grant your strongest ally Barrier.", [ab("round_start", [gkw("strongest_ally", "barrier")])]),
            ("Holy Bulwark", "When you summon an ally with Aegis, grant it +1|+2.",
             [summoned([perm("event_unit", 1, 2)], conditions=[has_kw(k["AEGIS"])])]),
            ("Shatterlight", "When an ally's Barrier breaks, deal 1 to all enemies (twice a round).",
             [ab("ally_barrier_breaks", [dmg("all_enemies", 1)], restriction={"per_round": 2})]),
        ],
        "mirabel": lambda: [
            ("Light Pack", "When you summon a champion, grant it Quick Attack.", champ_gets("quick_attack")),
            ("Nothing Held Back", "When you play your last card in hand, draw 1 (once a round).",
             [ab("card_played", [draw(1)], conditions=HAND_EMPTY, restriction=ONCE)]),
            ("Light Feet", "Round Start: If your hand has 2 or fewer cards, grant your strongest ally +1|+1.",
             [ab("round_start", [perm("strongest_ally", 1, 1)], conditions=HAND_LOW)]),
            ("Full Heart", "Round End: If your hand is empty, grant your allies +1|+1.",
             [ab("round_end", [perm("all_allies", 1, 1)], conditions=HAND_EMPTY)]),
            ("Holy Poverty", "When you summon an ally with Vow, grant it Lifesteal.",
             [summoned([gkw("event_unit", "lifesteal")], conditions=[has_kw(k["VOW"])])]),
            ("Pilgrim's March", "When you play your last card in hand, Rally (once a round).",
             [ab("card_played", [rally()], conditions=HAND_EMPTY, restriction=ONCE)]),
        ],
        "seraphine": lambda: [
            ("Halo", "When you summon a champion, grant it Spellshield.", champ_gets("spellshield")),
            ("Warm Light", "Round Start: Heal your Nexus 1.", [ab("round_start", [heal("own_nexus", 1)])]),
            ("Spilled Grace", "When you heal your Nexus past full, grant your allies +1|+0 this round (once a round).",
             [ab("nexus_overheals", [temp("all_allies", 1, 0)], restriction=ONCE)]),
            ("Burning Halo", "When you heal your Nexus past full, deal 2 to the enemy Nexus (once a round).",
             [ab("nexus_overheals", [dmg("enemy_nexus", 2)], restriction=ONCE)]),
            ("Grace Received", "When you summon an ally with Radiance, heal your Nexus 3.",
             [summoned([heal("own_nexus", 3)], conditions=[has_kw(k["RADIANCE"])])]),
            ("Dawnbreak", "Round Start: If your Nexus is at full health, grant your allies +1|+1.",
             [ab("round_start", [perm("all_allies", 1, 1)], conditions=[cmp({"nexus": "own"}, ">=", {"nexus_max": "own"})])]),
        ],
        "halvard": lambda: [
            ("Scarred Banner", "When you summon a champion, grant it Fury.", champ_gets("fury")),
            ("Second Wind", "The first time your Nexus falls to half health, draw 2.", [ab("nexus_half", [draw(2)])]),
            ("Stand Together", "Round Start: If your Nexus is at half health or less, grant your allies +1|+0 this round.",
             [ab("round_start", [temp("all_allies", 1, 0)], conditions=NEXUS_LOW)]),
            ("Banner Held High", "When an ally with Valor attacks, grant it Quick Attack this round.",
             [ab("ally_attacks", [gkw("event_unit", "quick_attack", "round")], conditions=[has_kw(k["VALOR"])])]),
            ("Undying Charge", "When an ally with Valor dies, deal 2 to the enemy Nexus.",
             [ab("ally_dies", [dmg("enemy_nexus", 2)], conditions=[has_kw(k["VALOR"])])]),
            ("No Retreat", "Round Start: If your Nexus is at half health or less, Rally.",
             [ab("round_start", [rally()], conditions=NEXUS_LOW)]),
        ],
        "ilyth": lambda: [
            ("First Seed", "Game Start: Create a Star-Seed in hand.", game_start_create("base:star_seed")),
            ("Born Hungry", "When you summon an ally with Gestate, grant it Overwhelm.",
             [summoned([gkw("event_unit", "overwhelm")], conditions=[has_kw(k["GESTATE"])])]),
            ("Brood Mother", "When you summon an ally with 5 or more Power, draw 1 (once a round).",
             [summoned([draw(1)], conditions=[cmp({"stat": "power", "of": "event_unit"}, ">=", 5)], restriction=ONCE)]),
            ("Starlight Feeding", "When you summon a champion, grant the units in your hand +2|+2.",
             [summoned([grow_hand("hand_units", 2, 2)], conditions=IS_CHAMP)]),
            ("Birth Cry", "When you summon an ally with Gestate, deal 1 to the strongest enemy.",
             [summoned([dmg("strongest_enemy", 1)], conditions=[has_kw(k["GESTATE"])])]),
            ("Cosmic Womb", "Round Start: Grant the units in your hand +1|+1. Everything you hold keeps growing.",
             [ab("round_start", [grow_hand("hand_units", 1, 1)])]),
        ],
        "azrakel": lambda: [
            ("Gaze of Ash", "When you summon a champion, grant it Fearsome.", champ_gets("fearsome")),
            ("Ash on the Wind", "When an enemy dies, heal your Nexus 1.", [ab("enemy_dies", [heal("own_nexus", 1)])]),
            ("Stone Skin", "When you summon an ally with Petrify, grant it Tough.",
             [summoned([gkw("event_unit", "tough")], conditions=[has_kw(k["PETRIFY"])])]),
            ("Grey Rain", "Round Start: On even rounds, deal 1 to all enemies.",
             [ab("round_start", [dmg("all_enemies", 1)], conditions=ROUND_EVEN)]),
            ("Petrified Watch", "When you summon an ally with Petrify, Stun the strongest enemy (once a round).",
             [summoned([stun("strongest_enemy")], conditions=[has_kw(k["PETRIFY"])], restriction=ONCE)]),
            ("Stone Gallery", "When you summon a champion, turn the strongest enemy follower into an Ash Statue.",
             [summoned([transform("strongest_enemy_follower", k["STATUE"]), counter("petrified", 1)],
                       conditions=IS_CHAMP + HAS_FOLLOWER)]),
        ],
        "vaeth": lambda: [
            ("First Watch", "Game Start: Summon an Hourwatch Sentinel.", [ab("game_start", [summon("base:hourwatch_sentinel")])]),
            ("Slow Sand", "Round Start: From round 4, heal your Nexus 1.",
             [ab("round_start", [heal("own_nexus", 1)], conditions=[{"type": "round_at_least", "value": 4}])]),
            ("Frozen Clock", "Round Start: Until round 4, Stun the strongest enemy. Time stands still while you wait.",
             [ab("round_start", [stun("strongest_enemy")], conditions=[cmp({"round": True}, "<=", 4)])]),
            ("Late Hour", "Round Start: From round 5, grant your allies +1|+1.",
             [ab("round_start", [perm("all_allies", 1, 1)], conditions=[{"type": "round_at_least", "value": 5}])]),
            ("Dread Clockwork", "When you summon an ally with Doom, grant it +0|+2.",
             [summoned([perm("event_unit", 0, 2)], conditions=[has_kw(k["DOOM"])])]),
            ("The Final Hour", "Round Start: From round 7, deal 4 to the enemy Nexus. The end is no longer coming. It is here.",
             [ab("round_start", [dmg("enemy_nexus", 4)], conditions=[{"type": "round_at_least", "value": 7}])]),
        ],
        "thessilune": lambda: [
            ("First Fall", "Game Start: Create a Turn the Sky in hand.", game_start_create("base:turn_the_sky")),
            ("Soft Landing", "When you swap an ally's Power and Health, grant it +1|+1.",
             [ab("you_invert", [perm("event_unit", 1, 1)], conditions=[{"type": "event_unit_is_ally"}])]),
            ("Hard Landing", "When you swap an enemy's Power and Health, deal 1 to it.",
             [ab("you_invert", [dmg("event_unit", 1)], conditions=k["NOT_ALLY"])]),
            ("Falling Stars", "When you swap an enemy's Power and Health, Stun it (twice a round).",
             [ab("you_invert", [stun("event_unit")], conditions=k["NOT_ALLY"], restriction={"per_round": 2})]),
            ("Mirror Sight", "When you swap a unit's Power and Health, draw 1 (once a round).",
             [ab("you_invert", [draw(1)], restriction=ONCE)]),
            ("World Upturned", "Round Start: Swap the Power and Health of every enemy. Their world turns over every round.",
             [ab("round_start", [invert("all_enemies")], conditions=HAS_FOLLOWER)]),
        ],
        "morvath": lambda: [
            ("Still Sentry", "Game Start: Summon a Stillness Warden.", [ab("game_start", [summon("base:stillness_warden")])]),
            ("Dust to Dust", "When an enemy dies, draw 1 (once a round).", [ab("enemy_dies", [draw(1)], restriction=ONCE)]),
            ("Slow Collapse", "Round End: The strongest enemy gets -2|-0.", [ab("round_end", [perm("strongest_enemy", -2, 0)])]),
            ("Event Horizon", "Round End: Deal 2 to the enemy Nexus, or 4 if your opponent has no units.",
             [ab("round_end", [when(dmg("enemy_nexus", 2), HAS_FOLLOWER),
                               when(dmg("enemy_nexus", 4), [cmp({"count": "enemies"}, "<=", 0)])])]),
            ("Unfading", "When you summon an ally with Endure, grant it +1|+1.",
             [summoned([perm("event_unit", 1, 1)], conditions=[has_kw(k["ENDURE"])])]),
            ("The Long Cold", "Round End: Every enemy without Endure gets -1|-1 (on top of Entropy).",
             [ab("round_end", [dict(k["ENTROPY"], target="all_enemies")])]),
        ],
    }[key]()
    # The roster's usual chassis on top (tools/star_powers_rework.py): the 2-star brings a mana gem, the 5-star makes
    # the champion cheaper (the champion draw itself is a level 15 reward since PR 106). Without them the court fell
    # far behind the roster at max stars (Nightmare sims, 2026-12-05).
    # The 3-star replaces the 1-star (the roster rule, tests/suites/star_rework.gd): it keeps the 1-star's effect and
    # adds its own, so nothing is lost and nothing stacks twice.
    n1, t1, a1 = S[0]
    n3, t3, a3 = S[2]
    S[0] = (n1 + " I", t1, a1)
    S[2] = (n1 + " III", t1 + " " + t3, a1 + a3)
    n2, t2, a2 = S[1]
    S[1] = (n2, "Game Start: Gain 1 mana gem. " + t2, [ab("game_start", [{"op": "gain_gem", "amount": 1}])] + a2)
    n5, t5, a5 = S[4]
    me = "base:" + key
    S[4] = (n5, "Game Start: %s costs 1 less this battle. %s" % (CHAMP_NAMES[key], t5),
            [ab("game_start", [{"op": "reduce_cost", "cards": "hand", "card": me, "deck": True, "amount": 1}])] + a5)
    return [power("star_%s_%d" % (key, i + 1), n, t, a) for i, (n, t, a) in enumerate(S)]


CHAMP_NAMES = {'sorrowyn': 'Lady Sorrowyn', 'casimir': 'Casimir', 'ysgarde': 'Ysgarde', 'grizelda': 'Grizelda', 'brask': 'Brask', 'celestine': 'Mother Celestine', 'aldwin': 'Ser Aldwin', 'mirabel': 'Sister Mirabel', 'seraphine': 'Seraphine', 'halvard': 'Halvard', 'ilyth': 'Ilyth', 'azrakel': 'Azrakel', 'vaeth': 'Vaeth', 'thessilune': 'Thessilune', 'morvath': 'Morvath'}


# =====================================================================================================================
# REIGN OF TORMENT: the tyrant's court. Malachar punishes cards played; these five punish in other ways.
# =====================================================================================================================
T = Pack("astra_torment", "Reign of Torment", "Reign of Torment")
TORMENT = "astra_torment:torment_keyword"
ACOLYTE, WARDEN, COLLECTOR, INQUISITOR = ("astra_torment:torment_acolyte", "astra_torment:torment_warden",
                                         "astra_torment:torment_collector", "astra_torment:torment_inquisitor")
HARVESTER, PUNISHER, COLOSSUS = "astra_torment:torment_harvester", "astra_torment:torment_punisher", "astra_torment:torment_colossus"
DECISION, TOLL, CHAINS, SILENCE = ("astra_torment:torment_decision", "astra_torment:torment_toll",
                                   "astra_torment:torment_chains", "astra_torment:torment_silence")
RETRIBUTION, TEMPLE, THRONE = "astra_torment:torment_retribution", "astra_torment:torment_temple", "astra_torment:torment_throne"

# ---------- Lady Sorrowyn, the Despair-Bringer: the enemy hand ----------
DESPAIR = keyword(T, "despair", "Despair", "When summoned: Your opponent discards a random card.",
                  [ab("on_summon", [enemy_discard(1)])])
SORROWYN_CARDS = [
    art(unit("mourning_maid", "Mourning Maid", 1, 2, 2, "", kw=[DESPAIR]), "eye", 280),
    art(unit("tear_collector", "Tear Collector", 2, 2, 4, "When your opponent discards, grant me +1|+1.",
             abilities=[ab("enemy_discards", [perm("self", 1, 1)])]), "eye", 285),
    art(unit("veiled_weeper", "Veiled Weeper", 3, 3, 4, "", kw=[DESPAIR, "elusive"]), "eye", 275),
    art(unit("grief_hound", "Grief Hound", 4, 4, 5, "When your opponent discards, deal 1 to a random enemy.", kw=["fearsome"],
             abilities=[ab("enemy_discards", [dmg("random_enemy", 1)])]), "maw", 280),
    art(spell("sorrows_grasp", "Sorrow's Grasp", 2, "fast", "Deal 3 to an enemy unit. Your opponent discards a random card.",
              [dmg("chosen", 3), enemy_discard(1)], "enemy_unit"), "eye", 285),
    art(spell("empty_hands", "Empty Hands", 4, "slow", "Your opponent discards 2 random cards. Draw 1.",
              [enemy_discard(2), draw(1)]), "eye", 280),
    art(landmark("hall_of_lament", "Hall of Lament", 3, "Round Start: Your opponent draws 1, then discards a random card.",
                 [ab("round_start", [enemy_draws(1), enemy_discard(1)])]), "eye", 275),
    art(spell("weep", "Weep", 3, "fast", "Your opponent draws 1, then discards 2 random cards.",
              [enemy_draws(1), enemy_discard(2)], champion_spell_of="base:sorrowyn"), "eye", 285),
]
champion(T, "sorrowyn", "Lady Sorrowyn", "the Despair-Bringer", "The Hall of Lament",
         "Lady Sorrowyn keeps the court's sorrows in glass vials along the walls of her hall. She never raises her "
         "voice. She only looks at her enemies until they let go of whatever they were holding, and then she keeps "
         "that too.",
         forms("sorrowyn", ["Lady Sorrowyn", "Lady Sorrowyn, Mistress of Despair", "Lady Sorrowyn, Queen of Ashen Tears"], 4,
               [(4, 5), (5, 7), (6, 8)],
               [[DESPAIR], [DESPAIR], [DESPAIR, "fearsome"]],
               ["Level up: your opponent has discarded 4 cards.",
                "Round Start: Your opponent discards a random card. When they discard, drain 1 from their Nexus. "
                "Level up: your opponent has discarded 12 cards.",
                "Round Start: Your opponent discards a random card. When they discard, drain 1 from their Nexus and grant me "
                "+1|+0."],
               [[], [ab("round_start", [enemy_discard(1)]), ab("enemy_discards", [drain("enemy_nexus", 1)])],
                [ab("round_start", [enemy_discard(1)]), ab("enemy_discards", [drain("enemy_nexus", 1), perm("self", 1, 0)])]],
               [("enemy_discards", 4), ("enemy_discards", 12)], "eye", 280, "weep"),
         SORROWYN_CARDS,
         {"base:sorrowyn": 3, "base:mourning_maid": 3, "base:tear_collector": 3, "base:veiled_weeper": 3, "base:grief_hound": 2,
          "base:sorrows_grasp": 3, "base:empty_hands": 2, "base:hall_of_lament": 2, "base:weep": 1,
          ACOLYTE: 3, WARDEN: 3, COLLECTOR: 3, TOLL: 3, CHAINS: 3, THRONE: 1, PUNISHER: 2},
         power("relic_vial_of_tears", "Vial of Tears", "Sorrowyn only. Game Start: Your opponent discards a random card.",
               [ab("game_start", [enemy_discard(1)])], rarity="epic"),
         court_stars("sorrowyn"),
         "base:grief_hound", ("base:item_padded_vest", "Padded Vest (+0|+3) on Sorrowyn"), "base:weep",
         ["base:mourning_maid", "base:sorrows_grasp"],
         ("base:sorrows_grasp", "base:item_thrift_rune", "Your Sorrow's Grasps start with Thrift Rune (cost 1 less)"),
         extra_items(("base:mourning_maid", "Mourning Maids"), ("base:empty_hands", "Empty Hands"),
                     ("base:tear_collector", "Tear Collectors"), ("base:veiled_weeper", "Veiled Weepers")),
         ("control", ["removal", "engine"], "intermediate"))

# ---------- Casimir, the Puppeteer: borrowed enemies ----------
PUPPET = keyword(T, "puppet", "Puppet", "Borrowed from the enemy. It goes home at Round End.", [])
STRINGS = keyword(T, "strings", "Strings", "When summoned: Take the weakest enemy follower until Round End. It fights for you.",
                  [ab("on_summon", [borrow("weakest_enemy_follower")])])
PUPPET_DIES = [has_kw(PUPPET)]
CASIMIR_CARDS = [
    art(unit("marionette", "Marionette", 1, 1, 2, "", kw=[STRINGS]), "spiral", 300),
    art(unit("hollow_jester", "Hollow Jester", 2, 2, 3, "When an ally dies, grant me +1|+1.",
             abilities=[ab("ally_dies", [perm("self", 1, 1)])]), "spiral", 305),
    art(unit("crowd_pleaser", "Crowd-Pleaser", 3, 2, 4, "When a Puppet attacks for you, grant it +2|+0 this round.",
             abilities=[ab("ally_attacks", [temp("event_unit", 2, 0)], conditions=[has_kw(PUPPET)])]), "spiral", 295),
    art(spell("sever", "Sever the Strings", 2, "fast", "Deal damage equal to an ally's Power to the enemy Nexus, then kill it. "
              "Draw 1.", [{"op": "damage", "target": "enemy_nexus", "amount": {"stat": "power", "of": "chosen"}}, kill("chosen"), draw(1)],
              "ally_unit"), "blade", 300),
    art(landmark("velvet_curtain", "Velvet Curtain", 4, "Round Start: Take the weakest enemy follower until Round End. Round End: "
                 "Before your Puppets go home, deal 2 to each of them.",
                 [ab("round_start", [borrow("weakest_enemy_follower")]),
                  ab("round_end", [{"op": "damage", "target": "all_allies", "amount": 2, "with_keyword": PUPPET}])]), "spiral", 305),
    art(unit("ringmaster_of_chains", "Ringmaster of Chains", 4, 4, 4, "", kw=[STRINGS, "challenger"]), "spiral", 295),
    art(spell("curtain_call", "Curtain Call", 6, "slow", "Take the strongest and the weakest enemy followers until Round End. Rally.",
              [borrow("strongest_enemy_follower"), borrow("weakest_enemy_follower"), rally()]), "spiral", 300),
    art(spell("dance_puppet", "Dance, Puppet", 2, "fast", "Take an enemy unit until Round End and grant it +1|+0 this round.",
              [borrow("chosen"), temp("chosen", 1, 0)], "enemy_unit", champion_spell_of="base:casimir"), "spiral", 300),
]
champion(T, "casimir", "Casimir", "the Puppeteer", "The Theatre of Strings",
         "Casimir's theatre has played the same show for three hundred years, and the cast is always new. He only "
         "borrows his actors, he says. They are always returned. Mostly in one piece.",
         forms("casimir", ["Casimir", "Casimir, Master of Strings", "Casimir, the Grand Marionettist"], 4,
               [(4, 5), (5, 6), (6, 7)],
               [[STRINGS], [STRINGS], [STRINGS, "elusive"]],
               ["Level up: you have taken 4 enemy units.",
                "Round Start: Take the strongest enemy follower until Round End. When a Puppet dies on your side, draw 1. "
                "Level up: you have taken 10 enemy units.",
                "Round Start: Take the strongest enemy follower until Round End. When you take an enemy unit, grant it +2|+0 "
                "this round. When a Puppet dies on your side, draw 1 and deal 1 to the enemy Nexus."],
               [[], [ab("round_start", [borrow("strongest_enemy_follower")]), ab("ally_dies", [draw(1)], conditions=PUPPET_DIES)],
                [ab("round_start", [borrow("strongest_enemy_follower")]), ab("you_steal", [temp("event_unit", 2, 0)]),
                 ab("ally_dies", [draw(1), dmg("enemy_nexus", 1)], conditions=PUPPET_DIES)]],
               [("units_borrowed", 4), ("units_borrowed", 10)], "spiral", 300, "dance_puppet"),
         CASIMIR_CARDS,
         {"base:casimir": 3, "base:marionette": 3, "base:hollow_jester": 3, "base:crowd_pleaser": 3, "base:sever": 3,
          "base:velvet_curtain": 2, "base:ringmaster_of_chains": 2, "base:curtain_call": 1, "base:dance_puppet": 1,
          ACOLYTE: 3, WARDEN: 3, INQUISITOR: 3, CHAINS: 3, HARVESTER: 2, PUNISHER: 2, TOLL: 3},
         power("relic_gilded_crossbar", "Gilded Crossbar", "Casimir only. Game Start: You have already taken 2 enemy units.",
               [ab("game_start", [counter("units_borrowed", 2)])], rarity="epic"),
         court_stars("casimir"),
         "base:ringmaster_of_chains", ("base:item_padded_vest", "Padded Vest (+0|+3) on Casimir"), "base:curtain_call",
         ["base:marionette", "base:sever"],
         ("base:sever", "base:item_thrift_rune", "Your Sever the Strings start with Thrift Rune (cost 1 less)"),
         extra_items(("base:marionette", "Marionettes"), ("base:dance_puppet", "Dance, Puppets"),
                     ("base:hollow_jester", "Hollow Jesters"), ("base:crowd_pleaser", "Crowd-Pleasers")),
         ("tempo", ["removal", "sacrifice"], "expert"))

# ---------- Ysgarde, the Spiteful Crown: every hit on your Nexus hurts them back ----------
SPITE = keyword(T, "spite", "Spite", "When your Nexus takes damage, deal 1 to the enemy Nexus (3 times a round).",
                [ab("nexus_damaged", [dmg("enemy_nexus", 1)], restriction={"per_round": 3})])
YSGARDE_CARDS = [
    art(unit("spiteful_page", "Spiteful Page", 1, 1, 3, "", kw=[SPITE]), "crown", 345),
    art(unit("bitter_courtier", "Bitter Courtier", 2, 2, 3, "When your Nexus takes damage, grant me +1|+0 (twice a round).",
             abilities=[ab("nexus_damaged", [perm("self", 1, 0)], restriction={"per_round": 2})]), "crown", 350),
    art(unit("thorn_crowned_guard", "Thorn-Crowned Guard", 3, 2, 5, "", kw=[SPITE, "tough"]), "crown", 340),
    art(unit("vengeful_knight", "Vengeful Knight", 4, 4, 5, "", kw=[SPITE, "quick_attack"]), "blade", 345),
    art(spell("open_the_gates", "Open the Gates", 1, "burst", "Deal 2 to your Nexus. Draw 2.",
              [dmg("own_nexus", 2), draw(2)]), "crown", 350),
    art(spell("blood_price", "Blood Price", 3, "fast", "Deal 1 to your Nexus. Deal 4 to an enemy unit.",
              [dmg("own_nexus", 1), dmg("chosen", 4)], "enemy_unit"), "blade", 345),
    art(landmark("hall_of_grievances", "Hall of Grievances", 2, "Round Start: Deal 1 to your Nexus and grant your allies "
                 "+1|+0 this round.", [ab("round_start", [dmg("own_nexus", 1), temp("all_allies", 1, 0)])]), "crown", 340),
    art(spell("grudge", "Grudge", 2, "fast", "Deal damage to an enemy unit equal to 2 plus the times your Nexus was hit this round.",
              [{"op": "damage", "target": "chosen", "amount": {"add": [2, {"counter": "nexus_hits_round"}]}}], "enemy_unit",
              champion_spell_of="base:ysgarde"), "crown", 345),
]
YS_HIT = [temp("all_allies", 1, 0), dmg("strongest_enemy", 1)]
champion(T, "ysgarde", "Ysgarde", "the Spiteful Crown", "The Hall of Grievances",
         "Queen Ysgarde remembers every slight. She keeps a ledger of them, written in the blood of whoever made the "
         "mistake of striking first. Attack her and she smiles: now she may answer.",
         forms("ysgarde", ["Ysgarde", "Ysgarde, Crown of Grudges", "Ysgarde, the Unforgiving"], 4,
               [(3, 6), (5, 7), (6, 8)],
               [[SPITE, "tough"], [SPITE, "tough"], [SPITE, "tough", "lifesteal"]],
               ["Level up: your Nexus has been hit 6 times.",
                "When your Nexus takes damage, grant your allies +1|+0 this round and deal 1 to the strongest enemy (3 times a "
                "round). Level up: your Nexus has been hit 15 times.",
                "When your Nexus takes damage, grant your allies +1|+0 this round and deal 2 to the strongest enemy (3 times a "
                "round)."],
               [[], [ab("nexus_damaged", YS_HIT, restriction={"per_round": 3})],
                [ab("nexus_damaged", [temp("all_allies", 1, 0), dmg("strongest_enemy", 2)], restriction={"per_round": 3})]],
               [("nexus_hits", 6), ("nexus_hits", 15)], "crown", 345, "grudge"),
         YSGARDE_CARDS,
         {"base:ysgarde": 3, "base:spiteful_page": 3, "base:bitter_courtier": 3, "base:thorn_crowned_guard": 3,
          "base:vengeful_knight": 2, "base:open_the_gates": 3, "base:blood_price": 3, "base:hall_of_grievances": 2, "base:grudge": 1,
          ACOLYTE: 3, WARDEN: 3, HARVESTER: 3, CHAINS: 3, COLOSSUS: 2, TOLL: 3},
         power("relic_ledger_of_slights", "Ledger of Slights", "Ysgarde only. Game Start: Your Nexus has already been hit 3 times.",
               [ab("game_start", [counter("nexus_hits", 3)])], rarity="epic"),
         court_stars("ysgarde"),
         "base:vengeful_knight", ("base:item_padded_vest", "Padded Vest (+0|+3) on Ysgarde"), "base:grudge",
         ["base:spiteful_page", "base:open_the_gates"],
         ("base:blood_price", "base:item_thrift_rune", "Your Blood Prices start with Thrift Rune (cost 1 less)"),
         extra_items(("base:spiteful_page", "Spiteful Pages"), ("base:open_the_gates", "Open the Gates"),
                     ("base:thorn_crowned_guard", "Thorn-Crowned Guards"), ("base:bitter_courtier", "Bitter Courtiers")),
         ("midrange", ["sacrifice", "defence"], "intermediate"))

# ---------- Grizelda, the Hexwife: a cursed deck ----------
HEX = "base:hex"
T.lists["cards"].append(art(spell("hex", "Hex", 0, "burst", "Planted in your opponent's deck. When they draw it, it deals 2 "
                                  "to their Nexus and 1 to a random unit of theirs, and they draw another card.",
                                  [dmg("enemy_nexus", 2), dmg("random_enemy", 1)], hex=True, token=True),
                            "skull", 110))
HEXCRAFT = keyword(T, "hexcraft", "Hex", "When summoned: Plant 2 Hexes among the top 6 cards of your opponent's deck. A Hex deals 2 "
                   "to their Nexus and 1 to a random unit of theirs when they draw it.", [ab("on_summon", [plant(HEX, 2)])])
GRIZELDA_CARDS = [
    art(unit("cauldron_imp", "Cauldron Imp", 1, 1, 2, "", kw=[HEXCRAFT]), "skull", 105),
    art(unit("hags_familiar", "Hag's Familiar", 2, 2, 3, "When a Hex goes off, grant me +1|+1.",
             abilities=[ab("hex_bursts", [perm("self", 1, 1)])]), "claw", 110),
    art(spell("witch_light", "Witch-Light", 2, "fast", "Plant 2 Hexes in your opponent's deck. Your opponent draws 1.",
              [plant(HEX, 2), enemy_draws(1)]), "lantern", 115),
    art(unit("crow_of_omens", "Crow of Omens", 3, 3, 3, "", kw=[HEXCRAFT, "elusive"]), "claw", 105),
    art(spell("evil_eye", "Evil Eye", 2, "fast", "Stun an enemy unit. Plant a Hex in your opponent's deck.",
              [stun("chosen"), plant(HEX, 1)], "enemy_unit"), "eye", 110),
    art(landmark("crones_hut", "Crone's Hut", 3, "Round Start: Plant a Hex in your opponent's deck. Your opponent draws 1.",
                 [ab("round_start", [plant(HEX, 1), enemy_draws(1)])]), "skull", 115),
    art(unit("coven_matron", "Coven Matron", 5, 5, 6, "When a Hex goes off, deal 1 to the enemy Nexus.", kw=[HEXCRAFT],
             abilities=[ab("hex_bursts", [dmg("enemy_nexus", 1)])]), "skull", 105),
    art(spell("brew_of_ill_luck", "Brew of Ill Luck", 3, "slow", "Plant 4 Hexes in your opponent's deck. Your opponent draws 1.",
              [plant(HEX, 4), enemy_draws(1)], champion_spell_of="base:grizelda"), "skull", 110),
]
champion(T, "grizelda", "Grizelda", "the Hexwife", "The Bog of Black Candles",
         "Grizelda lives where the tyrant's road sinks into the bog, and every lord of the court has paid her for a "
         "curse at least once. Her hexes are patient. They wait in the cards you have not drawn yet.",
         forms("grizelda", ["Grizelda", "Grizelda, Mother of Curses", "Grizelda, the Black Crone"], 4,
               [(4, 5), (5, 7), (6, 8)],
               [[HEXCRAFT], [HEXCRAFT], [HEXCRAFT, "spellshield"]],
               ["Level up: your Hexes have gone off 3 times.",
                "Round Start: Plant 2 Hexes. When a Hex goes off, Stun a random enemy. Level up: your Hexes have gone off "
                "9 times.",
                "Round Start: Plant 3 Hexes. When a Hex goes off, Stun a random enemy, then deal 1 to each Stunned enemy."],
               [[], [ab("round_start", [plant(HEX, 2)]), ab("hex_bursts", [stun("random_enemy")])],
                [ab("round_start", [plant(HEX, 3)]), ab("hex_bursts", [stun("random_enemy"), dmg("stunned_enemies", 1)])]],
               [("hexes_burst", 3), ("hexes_burst", 9)], "skull", 110, "brew_of_ill_luck"),
         GRIZELDA_CARDS,
         {"base:grizelda": 3, "base:cauldron_imp": 3, "base:hags_familiar": 3, "base:witch_light": 3, "base:crow_of_omens": 3,
          "base:evil_eye": 3, "base:crones_hut": 2, "base:coven_matron": 2, "base:brew_of_ill_luck": 1,
          ACOLYTE: 3, COLLECTOR: 3, TOLL: 3, DECISION: 3, TEMPLE: 2, WARDEN: 3},
         power("relic_black_candle", "Black Candle", "Grizelda only. Game Start: Plant 3 Hexes in your opponent's deck.",
               [ab("game_start", [plant(HEX, 3)])], rarity="epic"),
         court_stars("grizelda"),
         "base:coven_matron", ("base:item_padded_vest", "Padded Vest (+0|+3) on Grizelda"), "base:brew_of_ill_luck",
         ["base:cauldron_imp", "base:witch_light"],
         ("base:witch_light", "base:item_thrift_rune", "Your Witch-Lights start with Thrift Rune (cost 1 less)"),
         extra_items(("base:cauldron_imp", "Cauldron Imps"), ("base:evil_eye", "Evil Eyes"),
                     ("base:hags_familiar", "Hag's Familiars"), ("base:crow_of_omens", "Crows of Omens")),
         ("control", ["engine", "removal"], "intermediate"))

# ---------- Brask, the Headsman: execution ----------
EXECUTE = keyword(T, "execute", "Execute", "Round End: Kill each enemy with 1 Health or less.", [ab("round_end", [execute(1)])])
BRASK_CARDS = [
    art(unit("axe_apprentice", "Axe Apprentice", 1, 2, 2, "When summoned: Deal 1 to the weakest enemy.",
             abilities=[ab("on_summon", [dmg("weakest_enemy", 1)])]), "blade", 20),
    art(unit("cell_torturer", "Cell Torturer", 2, 2, 4, "Round Start: Deal 1 to the weakest enemy.",
             abilities=[ab("round_start", [dmg("weakest_enemy", 1)])]), "blade", 15),
    art(spell("notched_axe", "Notched Axe", 1, "burst", "Deal 1 to an enemy unit, 1 to the weakest enemy and 1 to the enemy Nexus.",
              [dmg("chosen", 1), dmg("weakest_enemy", 1), dmg("enemy_nexus", 1)], "enemy_unit"), "blade", 20),
    art(spell("death_sentence", "Death Sentence", 3, "fast", "Deal 2 to an enemy unit. Kill each enemy with 1 Health or less.",
              [dmg("chosen", 2), execute(1)], "enemy_unit"), "skull", 15),
    art(unit("headsmans_guard", "Headsman's Guard", 3, 3, 4, "", kw=[EXECUTE]), "blade", 20),
    art(unit("hooded_brute", "Hooded Brute", 5, 5, 5, "", kw=[EXECUTE, "overwhelm"]), "blade", 15),
    art(landmark("the_scaffold", "The Scaffold", 2, "Round Start: Deal 1 to the strongest enemy and 1 to the enemy Nexus.",
                 [ab("round_start", [dmg("strongest_enemy", 1), dmg("enemy_nexus", 1)])]), "skull", 20),
    art(spell("the_block", "The Block", 4, "slow", "Deal 1 to all enemy units, then kill each enemy with 1 Health or less.",
              [dmg("all_enemies", 1), execute(1)], champion_spell_of="base:brask"), "skull", 15),
]
champion(T, "brask", "Brask", "the Headsman", "The Tyrant's Scaffold",
         "Brask has never once swung his axe in anger. He waits until the end of the day, when the wounded are tired "
         "and the sentence is read, and then he does his work. He is very good at his work.",
         forms("brask", ["Brask", "Brask, the High Executioner", "Brask, Lord of the Block"], 5,
               [(5, 6), (6, 7), (7, 8)],
               [[EXECUTE], ["fearsome"], ["fearsome", "overwhelm"]],
               ["Level up: you have executed 3 enemies.",
                "Round End: Kill each enemy with 2 Health or less, and drain 1 from the enemy Nexus for each. Level up: you have "
                "executed 9 enemies.",
                "Round End: Kill each enemy with 3 Health or less, and drain 1 from the enemy Nexus and grant me +1|+0 for each."],
               [[], [ab("round_end", [execute(2, [drain("enemy_nexus", 1)])])],
                [ab("round_end", [execute(3, [drain("enemy_nexus", 1), perm("self", 1, 0)])])]],
               [("executions", 3), ("executions", 9)], "blade", 15, "the_block"),
         BRASK_CARDS,
         {"base:brask": 3, "base:axe_apprentice": 3, "base:cell_torturer": 3, "base:notched_axe": 3, "base:death_sentence": 3,
          "base:headsmans_guard": 3, "base:hooded_brute": 2, "base:the_scaffold": 2, "base:the_block": 1,
          WARDEN: 3, INQUISITOR: 3, CHAINS: 3, PUNISHER: 2, RETRIBUTION: 2, ACOLYTE: 3, TOLL: 1},
         power("relic_executioners_hood", "Executioner's Hood", "Brask only. Game Start: You have already executed 2 enemies.",
               [ab("game_start", [counter("executions", 2)])], rarity="epic"),
         court_stars("brask"),
         "base:hooded_brute", ("base:item_padded_vest", "Padded Vest (+0|+3) on Brask"), "base:the_block",
         ["base:axe_apprentice", "base:notched_axe"],
         ("base:death_sentence", "base:item_thrift_rune", "Your Death Sentences start with Thrift Rune (cost 1 less)"),
         extra_items(("base:axe_apprentice", "Axe Apprentices"), ("base:notched_axe", "Notched Axes"),
                     ("base:cell_torturer", "Cell Torturers"), ("base:headsmans_guard", "Headsman's Guards")),
         ("control", ["removal"], "beginner"))


# =====================================================================================================================
# ORDER OF THE ETERNAL LIGHT: the order's saints. Aurelian heals and judges; these anoint, shield, renounce, overflow
# and stand last.
# =====================================================================================================================
E = Pack("astra_elight", "Order of the Eternal Light", "Order of the Eternal Light")
L_ = lambda name: "astra_elight:elight_" + name
ARBITER, L_BLADE, L_BLESSING, L_FINAL, L_HERALD = L_("arbiter"), L_("blade"), L_("divine_blessing"), L_("final"), L_("herald")
INITIATE, L_INQUISITOR, L_LIGHT, L_MARK, ORACLE = L_("initiate"), L_("inquisitor"), L_("light"), L_("mark"), L_("oracle")
L_PROTECTION, L_RETRIBUTION, L_SACRIFICE, L_SHIELD, CATHEDRAL = (L_("protection"), L_("retribution"), L_("sacrifice"),
                                                                 L_("shield"), L_("cathedral"))

# ---------- Mother Celestine, the Anointer: a blessed hand ----------
ANOINT_FX = [grow_hand("costliest_hand_unit", 1, 1), counter("anoints", 1)]
ANOINT = keyword(E, "anoint", "Anoint", "When summoned: Grant the costliest unit in your hand +1|+1.", [ab("on_summon", ANOINT_FX)])
CELESTINE_CARDS = [
    art(unit("acolyte_of_oils", "Acolyte of Oils", 1, 1, 2, "", kw=[ANOINT]), "sun", 45),
    art(unit("chrism_bearer", "Chrism Bearer", 2, 2, 3, "", kw=[ANOINT]), "sun", 50),
    art(unit("templar_of_the_vigil", "Templar of the Vigil", 4, 3, 5, "Round Start: Grant the units in your hand +0|+1.",
             abilities=[ab("round_start", [grow_hand("hand_units", 0, 1)])]), "sun", 40),
    art(unit("elder_of_the_order", "Elder of the Order", 5, 4, 5, "", kw=[ANOINT, "tough"]), "sun", 45),
    art(unit("chrism_giant", "Chrism Giant", 6, 6, 7, "", kw=["tough"]), "sun", 50),
    art(spell("pour_the_oil", "Pour the Oil", 3, "slow", "Grant the units in your hand +1|+1. Draw 1.",
              [grow_hand("hand_units", 1, 1), counter("anoints", 1), draw(1)]), "sun", 40),
    art(landmark("grand_reliquary", "Grand Reliquary", 3, "Round Start: Grant the costliest unit in your hand +1|+1.",
                 [ab("round_start", ANOINT_FX)]), "sun", 45),
    art(spell("holy_oil", "Holy Oil", 2, "burst", "Grant the costliest unit in your hand +2|+2. Draw 1.",
              [grow_hand("costliest_hand_unit", 2, 2), counter("anoints", 2), draw(1)], champion_spell_of="base:celestine"),
        "sun", 50),
]
champion(E, "celestine", "Mother Celestine", "the Anointer", "The Chapel of Holy Oils",
         "Mother Celestine anoints every knight of the order before their first battle, and she has never once hurried. "
         "A knight who waits for her blessing walks out of the chapel a little taller than they walked in.",
         forms("celestine", ["Mother Celestine", "Mother Celestine, Voice of the Chrism", "Mother Celestine, the Living Altar"], 3,
               [(2, 4), (4, 5), (5, 6)],
               [[ANOINT], [ANOINT], [ANOINT, "lifesteal"]],
               ["Level up: you have Anointed 6 times.",
                "Round Start: Grant the units in your hand +1|+1. Level up: you have Anointed 14 times.",
                "Round Start: Grant the units in your hand +1|+1, and the costliest one costs 1 less."],
               [[], [ab("round_start", [grow_hand("hand_units", 1, 1), counter("anoints", 1)])],
                [ab("round_start", [grow_hand("hand_units", 1, 1), counter("anoints", 1),
                                    {"op": "reduce_cost", "cards": "costliest_hand_unit", "amount": 1}])]],
               [("anoints", 6), ("anoints", 14)], "sun", 45, "holy_oil"),
         CELESTINE_CARDS,
         {"base:celestine": 3, "base:acolyte_of_oils": 3, "base:chrism_bearer": 3, "base:templar_of_the_vigil": 2,
          "base:elder_of_the_order": 3, "base:chrism_giant": 3, "base:pour_the_oil": 2, "base:grand_reliquary": 2, "base:holy_oil": 1,
          INITIATE: 3, L_SHIELD: 3, ORACLE: 3, L_BLESSING: 3, L_LIGHT: 2, L_HERALD: 2, ARBITER: 2},
         power("relic_ampulla", "Golden Ampulla", "Celestine only. Game Start: Grant the units in your hand +1|+1.",
               [ab("game_start", [grow_hand("hand_units", 1, 1), counter("anoints", 1)])], rarity="epic"),
         court_stars("celestine"),
         "base:elder_of_the_order", ("base:item_padded_vest", "Padded Vest (+0|+3) on Celestine"), "base:pour_the_oil",
         ["base:acolyte_of_oils", "base:holy_oil"],
         ("base:holy_oil", "base:item_thrift_rune", "Your Holy Oils start with Thrift Rune (cost 1 less)"),
         extra_items(("base:acolyte_of_oils", "Acolytes of Oils"), ("base:pour_the_oil", "Pour the Oils"),
                     ("base:chrism_bearer", "Chrism Bearers"), ("base:chrism_giant", "Chrism Giants")),
         ("midrange", ["growth", "engine"], "intermediate"))

# ---------- Ser Aldwin of the Aegis: shields that strike back ----------
AEGIS_FX = [dmg("enemy_nexus", 2), perm("self", 1, 1)]
AEGIS = keyword(E, "aegis", "Aegis", "When my Barrier breaks, deal 2 to the enemy Nexus and grant me +1|+1.",
                [ab("on_barrier_break", AEGIS_FX)])
ALLIES_AEGIS = ab("ally_barrier_breaks", [dmg("enemy_nexus", 2), perm("event_unit", 1, 1)], conditions=[not_(has_kw(AEGIS))])
ALDWIN_CARDS = [
    art(unit("shieldbearer_squire", "Shieldbearer Squire", 1, 2, 2, "", kw=[AEGIS, "barrier"]), "banner", 210),
    art(unit("aegis_adept", "Aegis Adept", 2, 2, 3, "When summoned: Grant your weakest other ally Barrier.",
             abilities=[ab("on_summon", [gkw("weakest_other_ally", "barrier")])]), "banner", 215),
    art(unit("bulwark_knight", "Bulwark Knight", 3, 2, 5, "", kw=[AEGIS, "barrier", "tough"]), "banner", 205),
    art(spell("holy_ward", "Holy Ward", 1, "burst", "Grant an ally Barrier this round. Draw 1.",
              [gkw("chosen", "barrier"), draw(1)], "ally_unit"), "banner", 210),
    art(spell("shield_wall", "Shield Wall", 3, "fast", "Grant your allies +0|+2 this round and your two weakest allies Barrier.",
              [temp("all_allies", 0, 2), gkw("weakest_ally", "barrier"), gkw("weakest_other_ally", "barrier")]), "banner", 215),
    art(landmark("aegis_rampart", "Aegis Rampart", 3, "Round Start: Grant your strongest ally Barrier.",
                 [ab("round_start", [gkw("strongest_ally", "barrier")])]), "banner", 205),
    art(unit("paladin_of_the_aegis", "Paladin of the Aegis", 5, 4, 6, "Round Start: Grant me Barrier.", kw=[AEGIS, "challenger"],
             abilities=[ab("round_start", [gkw("self", "barrier")])]), "banner", 210),
    art(spell("raise_the_shield", "Raise the Shield", 4, "fast", "Grant your allies Barrier this round.",
              [gkw("all_allies", "barrier")], champion_spell_of="base:aldwin"), "banner", 215),
]
champion(E, "aldwin", "Ser Aldwin", "of the Aegis", "The Shield Hall of the Order",
         "Ser Aldwin carries the oldest shield of the order, and the order says it has never broken. That is not true. "
         "It breaks all the time. It is just that every time it does, whoever broke it regrets it.",
         forms("aldwin", ["Ser Aldwin", "Ser Aldwin, Shield of the Order", "Ser Aldwin, the Unbroken Wall"], 4,
               [(4, 5), (5, 6), (6, 8)],
               [[AEGIS, "barrier"], [AEGIS], [AEGIS, "tough"]],
               ["Level up: Barriers have broken 4 times.",
                "Your allies have Aegis. Round Start: Grant your weakest ally Barrier. Level up: Barriers have broken 10 times.",
                "Your allies have Aegis. Round Start: Grant me and your weakest ally Barrier."],
               [[], [ALLIES_AEGIS, ab("round_start", [gkw("weakest_ally", "barrier")])],
                [ALLIES_AEGIS, ab("round_start", [gkw("self", "barrier"), gkw("weakest_ally", "barrier")])]],
               [("barriers_broken", 4), ("barriers_broken", 10)], "banner", 210, "raise_the_shield"),
         ALDWIN_CARDS,
         {"base:aldwin": 3, "base:shieldbearer_squire": 3, "base:aegis_adept": 3, "base:bulwark_knight": 3, "base:holy_ward": 3,
          "base:shield_wall": 2, "base:aegis_rampart": 2, "base:paladin_of_the_aegis": 2, "base:raise_the_shield": 1,
          L_SHIELD: 3, INITIATE: 3, L_INQUISITOR: 3, L_BLESSING: 3, L_MARK: 3, L_BLADE: 1, L_PROTECTION: 2},
         power("relic_first_shield", "The First Shield", "Aldwin only. Round Start: Grant your weakest ally Barrier.",
               [ab("round_start", [gkw("weakest_ally", "barrier")])], rarity="epic"),
         court_stars("aldwin"),
         "base:paladin_of_the_aegis", ("base:item_padded_vest", "Padded Vest (+0|+3) on Aldwin"), "base:raise_the_shield",
         ["base:shieldbearer_squire", "base:holy_ward"],
         ("base:shield_wall", "base:item_thrift_rune", "Your Shield Walls start with Thrift Rune (cost 1 less)"),
         extra_items(("base:shieldbearer_squire", "Shieldbearer Squires"), ("base:holy_ward", "Holy Wards"),
                     ("base:aegis_adept", "Aegis Adepts"), ("base:bulwark_knight", "Bulwark Knights")),
         ("aggro", ["defence", "growth"], "beginner"))

# ---------- Sister Mirabel, the Barefoot Saint: an empty hand ----------
VOW = keyword(E, "vow", "Vow", "Round Start: If your hand has 2 or fewer cards, grant me +1|+1.",
              [ab("round_start", [perm("self", 1, 1), counter("vows_kept", 1)], conditions=HAND_LOW)])
MIRA_FX = [temp("all_allies", 1, 1), {"op": "reduce_cost", "cards": "hand", "amount": 1}]
MIRABEL_CARDS = [
    art(unit("barefoot_novice", "Barefoot Novice", 1, 2, 2, "", kw=[VOW]), "lantern", 35),
    art(unit("beggar_pilgrim", "Beggar Pilgrim", 2, 2, 3, "When summoned: If your hand is empty, draw 1.",
             abilities=[ab("on_summon", [draw(1)], conditions=HAND_EMPTY)]), "lantern", 40),
    art(unit("almoner", "Almoner", 3, 3, 4, "", kw=[VOW, "lifesteal"]), "lantern", 30),
    art(spell("last_coin", "Last Coin", 0, "burst", "Grant an ally +1|+1. If your hand is empty, draw 1.",
              [perm("chosen", 1, 1), when(draw(1), HAND_EMPTY)], "ally_unit"), "lantern", 35),
    art(landmark("hospice_of_mercy", "Hospice of Mercy", 2, "Round Start: If your hand has 2 or fewer cards, heal your Nexus "
                 "2, heal your allies 1 and grant your strongest ally +1|+0.",
                 [ab("round_start", [heal("own_nexus", 2), heal("all_allies", 1), perm("strongest_ally", 1, 0)], conditions=HAND_LOW)]),
        "lantern", 40),
    art(unit("mendicant_knight", "Mendicant Knight", 4, 4, 5, "", kw=[VOW, "challenger"]), "lantern", 30),
    art(spell("saints_march", "Saint's March", 4, "slow", "Grant your allies +1|+1. If your hand is empty, Rally.",
              [perm("all_allies", 1, 1), when(rally(), HAND_EMPTY)]), "banner", 35),
    art(spell("alms", "Alms", 2, "burst", "Discard your hand. Draw 2 and heal your Nexus 3.",
              [{"op": "discard", "amount": {"count": "hand"}, "pick": "random"}, draw(2), heal("own_nexus", 3)],
              champion_spell_of="base:mirabel"), "lantern", 40),
]
champion(E, "mirabel", "Sister Mirabel", "the Barefoot Saint", "The Road of Alms",
         "Sister Mirabel gave away her shoes, her cloak and her bread on the road, and then she gave away the road. The "
         "order calls her a saint. She calls herself light: there is nothing left to weigh her down.",
         forms("mirabel", ["Sister Mirabel", "Sister Mirabel, Who Gave Everything", "Sister Mirabel, Saint of Empty Hands"], 3,
               [(3, 5), (4, 6), (5, 7)],
               [[VOW], [VOW], [VOW, "quick_attack"]],
               ["Level up: you have kept your Vow 4 times.",
                "Round Start: If your hand has 2 or fewer cards, grant your allies +1|+1 this round and your hand costs 1 less. "
                "Level up: you have kept your Vow 12 times.",
                "Round Start: If your hand has 2 or fewer cards, grant your allies +1|+1 this round, your hand costs 1 less "
                "and draw 1."],
               [[], [ab("round_start", MIRA_FX, conditions=HAND_LOW)],
                [ab("round_start", MIRA_FX + [draw(1)], conditions=HAND_LOW)]],
               [("vows_kept", 4), ("vows_kept", 12)], "lantern", 35, "alms"),
         MIRABEL_CARDS,
         {"base:mirabel": 3, "base:barefoot_novice": 3, "base:beggar_pilgrim": 3, "base:almoner": 3, "base:last_coin": 3,
          "base:hospice_of_mercy": 2, "base:mendicant_knight": 3, "base:saints_march": 2, "base:alms": 1,
          INITIATE: 3, L_SHIELD: 3, L_INQUISITOR: 3, L_MARK: 3, L_BLESSING: 3, L_BLADE: 2},
         power("relic_wooden_bowl", "Wooden Bowl", "Mirabel only. Game Start: You have already kept your Vow 2 times.",
               [ab("game_start", [counter("vows_kept", 2)])], rarity="epic"),
         court_stars("mirabel"),
         "base:mendicant_knight", ("base:item_padded_vest", "Padded Vest (+0|+3) on Mirabel"), "base:saints_march",
         ["base:barefoot_novice", "base:last_coin"],
         ("base:saints_march", "base:item_thrift_rune", "Your Saint's Marches start with Thrift Rune (cost 1 less)"),
         extra_items(("base:barefoot_novice", "Barefoot Novices"), ("base:alms", "Alms"),
                     ("base:beggar_pilgrim", "Beggar Pilgrims"), ("base:almoner", "Almoners")),
         ("aggro", ["growth", "swarm"], "intermediate"))

# ---------- Seraphine, Dawn of Mercy: healing past full ----------
STORED = {"sub": [{"counter": "nexus_overhealed"}, {"counter": "radiance_spent"}]}


def radiance_burst(at, n):
    return ab("nexus_overheals", [counter("radiance_spent", at), dmg("all_enemies", n), counter("radiance_bursts", 1)],
              conditions=[cmp(STORED, ">=", at)])


RADIANCE = keyword(E, "radiance", "Radiance", "Healing your Nexus past full stores Radiance. At 5 Radiance it bursts: deal 2 to "
                   "all enemies.", [radiance_burst(5, 2)])
SERAPHINE_CARDS = [
    art(unit("lamp_bearer", "Lamp-Bearer", 1, 1, 3, "When summoned: Heal your Nexus 2.",
             abilities=[ab("on_summon", [heal("own_nexus", 2)])]), "sun", 55),
    art(unit("font_keeper", "Keeper of the Font", 2, 2, 3, "", kw=[RADIANCE, "lifesteal"]), "sun", 60),
    art(unit("dawn_chorister", "Dawn Chorister", 3, 2, 5, "Round Start: Heal your Nexus 2.",
             abilities=[ab("round_start", [heal("own_nexus", 2)])]), "sun", 50),
    art(spell("mercy", "Mercy", 1, "burst", "Heal your Nexus 3. Draw 1.", [heal("own_nexus", 3), draw(1)]), "sun", 55),
    art(spell("sunburst", "Sunburst", 3, "fast", "Deal 1 to all enemies. Heal your allies 1 and your Nexus 1 for each enemy.",
              [heal("own_nexus", {"count": "enemies"}), heal("all_allies", 1), dmg("all_enemies", 1)]), "sun", 60),
    art(landmark("overflowing_chalice", "Overflowing Chalice", 3, "Round Start: Heal your Nexus 2 and your allies 1.",
                 [ab("round_start", [heal("own_nexus", 2), heal("all_allies", 1)])]), "sun", 50),
    art(unit("choir_angel", "Choir Angel", 5, 4, 6, "", kw=[RADIANCE, "lifesteal", "spellshield"]), "sun", 55),
    art(spell("overflow", "Overflow", 2, "fast", "Heal your Nexus 5. Draw 1.", [heal("own_nexus", 5), draw(1)],
              champion_spell_of="base:seraphine"), "sun", 60),
]
champion(E, "seraphine", "Seraphine", "Dawn of Mercy", "The Well of Morning",
         "Seraphine was the first light the order ever saw, and she has never learned to give only as much as is needed. "
         "Her mercy fills every cup to the brim, and whatever spills over burns like the dawn.",
         forms("seraphine", ["Seraphine", "Seraphine, Morning Star", "Seraphine, Noon Eternal"], 4,
               [(3, 5), (5, 6), (6, 7)],
               [[RADIANCE], ["lifesteal"], ["lifesteal", "spellshield"]],
               ["Level up: your Radiance has burst once.",
                "Round Start: Heal your Nexus 2. My Radiance bursts at 4 (deal 2 to all enemies). Level up: your Radiance has "
                "burst 3 times.",
                "Round Start: Heal your Nexus 2. My Radiance bursts at 4: deal 3 to all enemies."],
               [[], [ab("round_start", [heal("own_nexus", 2)]), radiance_burst(4, 2)],
                [ab("round_start", [heal("own_nexus", 2)]), radiance_burst(4, 3)]],
               [("radiance_bursts", 1), ("radiance_bursts", 3)], "sun", 55, "overflow"),
         SERAPHINE_CARDS,
         {"base:seraphine": 3, "base:lamp_bearer": 3, "base:font_keeper": 3, "base:dawn_chorister": 3, "base:mercy": 3,
          "base:sunburst": 2, "base:overflowing_chalice": 2, "base:choir_angel": 2, "base:overflow": 1,
          INITIATE: 3, L_LIGHT: 3, L_SHIELD: 3, L_HERALD: 3, L_FINAL: 1, L_RETRIBUTION: 3, ORACLE: 2},
         power("relic_brimming_cup", "Brimming Cup", "Seraphine only. Game Start: Store 3 Radiance.",
               [ab("game_start", [counter("nexus_overhealed", 3)])], rarity="epic"),
         court_stars("seraphine"),
         "base:choir_angel", ("base:item_padded_vest", "Padded Vest (+0|+3) on Seraphine"), "base:overflow",
         ["base:lamp_bearer", "base:mercy"],
         ("base:sunburst", "base:item_thrift_rune", "Your Sunbursts start with Thrift Rune (cost 1 less)"),
         extra_items(("base:lamp_bearer", "Lamp-Bearers"), ("base:mercy", "Mercies"),
                     ("base:font_keeper", "Keepers of the Font"), ("base:dawn_chorister", "Dawn Choristers")),
         ("control", ["defence", "removal"], "intermediate"))

# ---------- Halvard, the Last Banner: the last stand ----------
VALOR = keyword(E, "valor", "Valor", "When I attack, grant me +1|+1 this round, or +2|+2 if your Nexus is at half health or less.",
                [ab("on_attack", [temp("self", 1, 1)], conditions=[not_(NEXUS_LOW[0])]),
                 ab("on_attack", [temp("self", 2, 2), counter("valor", 1)], conditions=NEXUS_LOW)])
HALVARD_CARDS = [
    art(unit("banner_page", "Banner Page", 1, 2, 2, "", kw=[VALOR]), "banner", 20),
    art(unit("oathsworn_militia", "Oathsworn Militia", 2, 2, 3, "", kw=[VALOR]), "banner", 25),
    art(spell("blood_oath", "Blood Oath", 1, "burst", "Deal 3 to your Nexus. Draw 2.", [dmg("own_nexus", 3), draw(2)]), "banner", 15),
    art(landmark("grim_standard", "Grim Standard", 2, "Round Start: If your Nexus is at half health or less, grant your allies "
                 "+1|+1 this round.", [ab("round_start", [temp("all_allies", 1, 1)], conditions=NEXUS_LOW)]), "banner", 20),
    art(spell("last_stand", "Last Stand", 3, "fast", "Grant an ally +3|+3 this round. If your Nexus is at half health or less, "
              "also grant it Barrier.", [temp("chosen", 3, 3), when(gkw("chosen", "barrier"), NEXUS_LOW)], "ally_unit"),
        "banner", 25),
    art(unit("siege_veteran", "Veteran of the Siege", 4, 4, 5, "", kw=[VALOR, "tough"]), "banner", 15),
    art(unit("unbroken_line", "The Unbroken Line", 5, 4, 6, "", kw=[VALOR, "challenger"]), "banner", 20),
    art(spell("rally_to_the_banner", "Rally to the Banner", 2, "fast", "Heal your Nexus 3. If your Nexus is at half health or "
              "less, Rally.", [when(rally(), NEXUS_LOW), heal("own_nexus", 3)], champion_spell_of="base:halvard"), "banner", 25),
]
LOW_ATTACK = lambda p, h: ab("ally_attacks", [temp("event_unit", p, h), gkw("event_unit", "lifesteal", "round")],
                             conditions=NEXUS_LOW + [{"type": "event_is_other"}])
champion(E, "halvard", "Halvard", "the Last Banner", "The Broken Wall",
         "When the wall fell, Halvard was the only one left standing on it, holding the order's banner in one hand and "
         "his own blood in the other. He held both until morning. The order has never asked how.",
         forms("halvard", ["Halvard", "Halvard, Banner Unbowed", "Halvard, the Last Light"], 4,
               [(5, 5), (6, 6), (7, 7)],
               [[VALOR], [VALOR, "lifesteal"], [VALOR, "lifesteal", "overwhelm"]],
               ["Level up: you have attacked 3 times with your Nexus at half health or less.",
                "When another ally attacks while your Nexus is at half health or less, grant it +1|+0 and Lifesteal this round. "
                "Level up: you have attacked 8 times with your Nexus at half health or less.",
                "When another ally attacks while your Nexus is at half health or less, grant it +2|+1 and Lifesteal this round."],
               [[], [LOW_ATTACK(1, 0)], [LOW_ATTACK(2, 1)]],
               [("valor", 3), ("valor", 8)], "banner", 20, "rally_to_the_banner"),
         HALVARD_CARDS,
         {"base:halvard": 3, "base:banner_page": 3, "base:oathsworn_militia": 3, "base:blood_oath": 3, "base:grim_standard": 2,
          "base:last_stand": 3, "base:siege_veteran": 3, "base:unbroken_line": 2, "base:rally_to_the_banner": 1,
          INITIATE: 2, L_SHIELD: 3, L_INQUISITOR: 3, L_BLADE: 3, L_HERALD: 3, L_MARK: 3},
         power("relic_torn_banner", "Torn Banner", "Halvard only. Game Start: You have already attacked 2 times with your Nexus at "
               "half health or less.", [ab("game_start", [counter("valor", 2)])], rarity="epic"),
         court_stars("halvard"),
         "base:siege_veteran", ("base:item_padded_vest", "Padded Vest (+0|+3) on Halvard"), "base:rally_to_the_banner",
         ["base:banner_page", "base:last_stand"],
         ("base:last_stand", "base:item_thrift_rune", "Your Last Stands start with Thrift Rune (cost 1 less)"),
         extra_items(("base:banner_page", "Banner Pages"), ("base:blood_oath", "Blood Oaths"),
                     ("base:oathsworn_militia", "Oathsworn Militia"), ("base:siege_veteran", "Veterans of the Siege")),
         ("aggro", ["sacrifice", "growth"], "intermediate"))


# =====================================================================================================================
# THE FINAL REVELATION: the heralds of the end. Eternus waits for his seal to break; these grow worlds in the hand,
# turn enemies to ash, wait out the clock, turn the world upside down and unmake everything.
# =====================================================================================================================
R = Pack("astra_rev", "The Final Revelation", "The Final Revelation")
R_ = lambda name: "astra_rev:rev_" + name
DISCIPLE, GUARDIAN, KEEPER, SACRIFICIAL, CRUSADER = R_("disciple"), R_("guardian"), R_("keeper"), R_("sacrificial"), R_("crusader")
PRAYER, R_PROTECTION, SCRIPTURES, INTERVENTION, CATACLYSM = (R_("prayer"), R_("protection"), R_("scriptures"),
                                                            R_("intervention"), R_("cataclysm"))
R_TIME, ARCHITECT = R_("time"), R_("architect")

# ---------- Ilyth, the Star-Mother: units that grow in hand ----------
GESTATE = keyword(R, "gestate", "Gestate", "Round Start: While I'm in your hand, I get +1|+1.", [],
                  hand_growth={"power": 1, "health": 1, "counter": "gestated"})
R.lists["cards"].append(art(unit("star_seed", "Star-Seed", 1, 1, 1, "", kw=[GESTATE], token=True), "helix", 270))
ILYTH_CARDS = [
    art(unit("nebula_larva", "Nebula Larva", 1, 1, 2, "", kw=[GESTATE]), "helix", 265),
    art(unit("comet_hatchling", "Comet Hatchling", 2, 2, 3, "", kw=[GESTATE]), "helix", 275),
    art(unit("void_shepherd", "Void Shepherd", 3, 2, 4, "When summoned: Create a Star-Seed in hand.",
             abilities=[ab("on_summon", [create("base:star_seed")])]), "helix", 270),
    art(spell("hatch", "Hatch", 1, "burst", "The costliest unit in your hand costs 2 less. Draw 1.",
              [{"op": "reduce_cost", "cards": "costliest_hand_unit", "amount": 2}, draw(1)]), "helix", 265),
    art(landmark("cradle_of_stars", "Cradle of Stars", 2, "Round Start: Create a Star-Seed in hand.",
                 [ab("round_start", [create("base:star_seed")])]), "helix", 275),
    art(unit("moon_leviathan", "Moon Leviathan", 6, 5, 6, "", kw=[GESTATE, "overwhelm"]), "helix", 270),
    art(spell("star_seed_spell", "Star-Seed", 2, "burst", "Create a Star-Seed in hand that has already grown twice (+2|+2).",
              [create("base:star_seed"), grow_hand("newest_hand_card", 2, 2), counter("gestated", 2)],
              champion_spell_of="base:ilyth"), "helix", 265),
]
champion(R, "ilyth", "Ilyth", "the Star-Mother", "The Nursery of Worlds",
         "Ilyth carries the next world inside her, and the one after that. Every star she hatches was once something "
         "small she was willing to wait for. She is very, very patient, and so are her children.",
         forms("ilyth", ["Ilyth", "Ilyth, Womb of Stars", "Ilyth, Mother of Worlds"], 4,
               [(3, 4), (5, 5), (6, 6)],
               [[GESTATE], [GESTATE], [GESTATE, "spellshield"]],
               ["Level up: your Gestate units have grown 8 times.",
                "Round Start: Grant the units in your hand +1|+0. Level up: your Gestate units have grown 20 times.",
                "Round Start: Grant the units in your hand +1|+1, and the costliest one costs 1 less."],
               [[], [ab("round_start", [grow_hand("hand_units", 1, 0), counter("gestated", 1)])],
                [ab("round_start", [grow_hand("hand_units", 1, 1), counter("gestated", 1),
                                    {"op": "reduce_cost", "cards": "costliest_hand_unit", "amount": 1}])]],
               [("gestated", 8), ("gestated", 20)], "helix", 270, "star_seed_spell"),
         ILYTH_CARDS,
         {"base:ilyth": 3, "base:nebula_larva": 3, "base:comet_hatchling": 3, "base:void_shepherd": 3, "base:hatch": 3,
          "base:cradle_of_stars": 2, "base:moon_leviathan": 3, "base:star_seed_spell": 1,
          DISCIPLE: 3, GUARDIAN: 3, KEEPER: 3, R_PROTECTION: 2, SCRIPTURES: 3, INTERVENTION: 3, CATACLYSM: 2},
         power("relic_cosmic_egg", "Cosmic Egg", "Ilyth only. Game Start: Create a Star-Seed in hand that has already grown twice.",
               [ab("game_start", [create("base:star_seed"), grow_hand("newest_hand_card", 2, 2)])], rarity="epic"),
         court_stars("ilyth"),
         "base:moon_leviathan", ("base:item_padded_vest", "Padded Vest (+0|+3) on Ilyth"), "base:star_seed_spell",
         ["base:nebula_larva", "base:hatch"],
         ("base:hatch", "base:item_thrift_rune", "Your Hatches start with Thrift Rune (cost 1 less)"),
         extra_items(("base:nebula_larva", "Nebula Larvae"), ("base:hatch", "Hatches"),
                     ("base:comet_hatchling", "Comet Hatchlings"), ("base:void_shepherd", "Void Shepherds")),
         ("ramp", ["growth"], "intermediate"))

# ---------- Azrakel, the Ashen Judge: turn to ash ----------
STATUE = "base:ash_statue"
R.lists["cards"].append(art(unit("ash_statue", "Ash Statue", 0, 0, 3, "Immobile. When I die, deal 2 to my Nexus.", kw=["immobile"],
                                 abilities=[ab("on_death", [dmg("own_nexus", 2)])], token=True), "skull", 30))
PETRIFY_FX = [transform("weakest_enemy_follower", STATUE), counter("petrified", 1)]
PETRIFY = keyword(R, "petrify", "Petrify", "When summoned: Turn the weakest enemy follower into an Ash Statue (0|3, Immobile; "
                  "when it dies, its owner's Nexus takes 2).", [ab("on_summon", PETRIFY_FX, conditions=HAS_FOLLOWER)])
AZRAKEL_CARDS = [
    art(unit("cinder_herald", "Cinder Herald", 1, 1, 2, "When summoned: Deal 1 to the weakest enemy.",
             abilities=[ab("on_summon", [dmg("weakest_enemy", 1)])]), "flame", 30),
    art(unit("urn_bearer", "Urn-Bearer", 2, 2, 3, "When an enemy dies, grant me +1|+0.",
             abilities=[ab("enemy_dies", [perm("self", 1, 0)])]), "skull", 25),
    art(unit("ash_warden", "Ash Warden", 3, 2, 3, "", kw=[PETRIFY]), "skull", 35),
    art(spell("stone_gaze", "Stone Gaze", 2, "fast", "Stun an enemy unit. Draw 1.", [stun("chosen"), draw(1)], "enemy_unit"), "eye", 30),
    art(spell("grey_rain", "Grey Rain", 5, "slow", "Deal 1 to all enemies. Turn the weakest enemy follower into an Ash Statue.",
              [dmg("all_enemies", 1)] + PETRIFY_FX), "flame", 25),
    art(landmark("hall_of_ash", "Hall of Ash", 2, "Round Start: Deal 1 to the weakest enemy and 1 to the enemy Nexus.",
                 [ab("round_start", [dmg("weakest_enemy", 1), dmg("enemy_nexus", 1)])]), "skull", 35),
    art(unit("pillar_colossus", "Pillar Colossus", 6, 5, 7, "", kw=[PETRIFY, "tough"]), "skull", 30),
    art(spell("last_judgement", "Last Judgement", 5, "slow", "Turn the strongest enemy follower into an Ash Statue.",
              [transform("strongest_enemy_follower", STATUE), counter("petrified", 1)], champion_spell_of="base:azrakel"),
        "flame", 25),
]
AZ_ROUND = ab("round_start", PETRIFY_FX, conditions=HAS_FOLLOWER)
champion(R, "azrakel", "Azrakel", "the Ashen Judge", "The Court of Cinders",
         "At the end of all things, someone must read the verdict. Azrakel has been rehearsing it for an age. Those he "
         "judges do not die. They simply stop, grey and silent, waiting for the wind to take them.",
         forms("azrakel", ["Azrakel", "Azrakel, Judge of Ages", "Azrakel, the Final Verdict"], 5,
               [(4, 5), (6, 6), (7, 7)],
               [[PETRIFY], [PETRIFY], [PETRIFY, "spellshield"]],
               ["Level up: you have made 4 Ash Statues.",
                "Round Start: Turn the weakest enemy follower into an Ash Statue. Level up: you have made 9 Ash Statues.",
                "Round Start: Turn the weakest enemy follower into an Ash Statue. When an enemy dies, deal 1 to the enemy Nexus."],
               [[], [AZ_ROUND], [AZ_ROUND, ab("enemy_dies", [dmg("enemy_nexus", 1)])]],
               [("petrified", 4), ("petrified", 9)], "skull", 30, "last_judgement"),
         AZRAKEL_CARDS,
         {"base:azrakel": 3, "base:cinder_herald": 3, "base:urn_bearer": 3, "base:ash_warden": 3, "base:stone_gaze": 3,
          "base:grey_rain": 2, "base:hall_of_ash": 2, "base:pillar_colossus": 2, "base:last_judgement": 1,
          DISCIPLE: 3, GUARDIAN: 3, KEEPER: 3, INTERVENTION: 3, SACRIFICIAL: 3, CRUSADER: 3},
         power("relic_cinder_gavel", "Cinder Gavel", "Azrakel only. Game Start: You have already made 2 Ash Statues.",
               [ab("game_start", [counter("petrified", 2)])], rarity="epic"),
         court_stars("azrakel"),
         "base:pillar_colossus", ("base:item_padded_vest", "Padded Vest (+0|+3) on Azrakel"), "base:grey_rain",
         ["base:cinder_herald", "base:stone_gaze"],
         ("base:stone_gaze", "base:item_thrift_rune", "Your Stone Gazes start with Thrift Rune (cost 1 less)"),
         extra_items(("base:cinder_herald", "Cinder Heralds"), ("base:stone_gaze", "Stone Gazes"),
                     ("base:urn_bearer", "Urn-Bearers"), ("base:ash_warden", "Ash Wardens")),
         ("control", ["removal"], "beginner"))

# ---------- Vaeth, Oracle of the Last Hour: the clock is on her side ----------
DOOM = keyword(R, "doom", "Doom", "When summoned, I get +1|+0 for every 2 rounds that have passed. Round Start: On even rounds, "
               "I get +1|+0.", [ab("on_summon", [perm("self", round_div(2), 0)]),
                                ab("round_start", [perm("self", 1, 0)], conditions=ROUND_EVEN)])
HOUR = ab("round_start", [counter("doom_hour", 1)], conditions=[{"type": "round_at_least", "value": 6}])
LATE = [{"type": "round_at_least", "value": 5}]
VAETH_CARDS = [
    art(unit("sand_seer", "Sand Seer", 1, 1, 3, "When summoned: If it is round 5 or later, draw 1.",
             abilities=[ab("on_summon", [draw(1)], conditions=LATE)]), "moon", 225),
    art(unit("hourwatch_sentinel", "Hourwatch Sentinel", 2, 1, 4, "", kw=[DOOM]), "moon", 220),
    art(spell("long_night", "The Long Night", 2, "fast", "Stun an enemy unit. If it is round 5 or later, draw 1.",
              [stun("chosen"), when(draw(1), LATE)], "enemy_unit"), "moon", 230),
    art(unit("patient_doomsayer", "Patient Doomsayer", 4, 2, 6, "", kw=[DOOM, "tough"]), "moon", 225),
    art(landmark("dusk_bell", "Dusk Bell", 2, "Round Start: Heal your Nexus 1. From round 6, also deal 1 to all enemies.",
                 [ab("round_start", [heal("own_nexus", 1)]),
                  ab("round_start", [dmg("all_enemies", 1)], conditions=[{"type": "round_at_least", "value": 6}])]), "moon", 220),
    art(unit("endtimes_titan", "Endtimes Titan", 7, 4, 8, "", kw=[DOOM, "overwhelm"]), "moon", 230),
    art(spell("final_toll", "The Final Toll", 7, "slow", "Deal damage equal to the round number to the enemy Nexus.",
              [dmg("enemy_nexus", {"round": True})]), "moon", 225),
    art(spell("hour_is_late", "The Hour Is Late", 3, "fast", "Deal damage equal to the round number to an enemy unit.",
              [dmg("chosen", {"round": True})], "enemy_unit", champion_spell_of="base:vaeth"), "moon", 220),
]
champion(R, "vaeth", "Vaeth", "Oracle of the Last Hour", "The Clock at the End of the World",
         "Vaeth has already seen how every battle ends, and she is in no hurry to get there. She only has to wait. Every "
         "hour that passes is one hour closer to the last one, and the last hour belongs to her.",
         forms("vaeth", ["Vaeth", "Vaeth, Herald of the Hour", "Vaeth, the Last Hour"], 3,
               [(2, 5), (3, 6), (4, 7)],
               [[DOOM], [DOOM], [DOOM, "spellshield"]],
               ["Level up: start round 6 or later with me on the board.",
                "Round Start: Deal damage equal to a third of the round number to the enemy Nexus. Level up: start 4 rounds "
                "from round 6 on with me on the board.",
                "Round Start: Deal damage equal to half the round number to the enemy Nexus and 1 to all enemies."],
               [[HOUR], [HOUR, ab("round_start", [dmg("enemy_nexus", round_div(3))])],
                [HOUR, ab("round_start", [dmg("enemy_nexus", round_div(2)), dmg("all_enemies", 1)])]],
               [("doom_hour", 1), ("doom_hour", 4)], "moon", 225, "hour_is_late"),
         VAETH_CARDS,
         {"base:vaeth": 3, "base:sand_seer": 3, "base:hourwatch_sentinel": 3, "base:long_night": 3, "base:patient_doomsayer": 3,
          "base:dusk_bell": 2, "base:endtimes_titan": 2, "base:final_toll": 1, "base:hour_is_late": 1,
          GUARDIAN: 3, KEEPER: 3, R_PROTECTION: 3, INTERVENTION: 3, SACRIFICIAL: 3, PRAYER: 2, CATACLYSM: 2},
         power("relic_cracked_hourglass", "Cracked Hourglass", "Vaeth only. Round Start: From round 4, grant your allies with "
               "Doom +1|+0.", [ab("round_start", [dict(perm("all_allies", 1, 0), with_keyword=DOOM)],
                                  conditions=[{"type": "round_at_least", "value": 4}])], rarity="epic"),
         court_stars("vaeth"),
         "base:patient_doomsayer", ("base:item_padded_vest", "Padded Vest (+0|+3) on Vaeth"), "base:final_toll",
         ["base:sand_seer", "base:long_night"],
         ("base:long_night", "base:item_thrift_rune", "Your Long Nights start with Thrift Rune (cost 1 less)"),
         extra_items(("base:sand_seer", "Sand Seers"), ("base:long_night", "Long Nights"),
                     ("base:hourwatch_sentinel", "Hourwatch Sentinels"), ("base:patient_doomsayer", "Patient Doomsayers")),
         ("control", ["defence", "growth"], "intermediate"))

# ---------- Thessilune, the Inverted Star: upside down ----------
UPTURNED = keyword(R, "upturned", "Upturned", "My Power and Health are swapped. Round End: Swap them back and grant me +1|+1.",
                   [ab("round_end", [invert("self"), perm("self", 1, 1)])])
MY_ATTACK = [cmp({"count": "attack_token"}, ">=", 1)]
INVERT = keyword(R, "invert", "Invert", "Round Start: If you have the attack token, swap my Power and Health until Round End.",
                 [ab("round_start", [invert("self"), gkw("self", UPTURNED, "round")], conditions=MY_ATTACK)])
ALLY_INVERT = ab("round_start", [dict(invert("other_allies"), without_keyword=INVERT),
                                 dict(gkw("other_allies", UPTURNED, "round"), without_keyword=INVERT)], conditions=MY_ATTACK)
NOT_ALLY = [not_({"type": "event_unit_is_ally"})]
THESS_CARDS = [
    art(unit("upturned_wisp", "Upturned Wisp", 1, 1, 4, "", kw=[INVERT]), "mirror", 190),
    art(unit("upside_sentinel", "Upside Sentinel", 2, 1, 6, "When summoned: Deal 1 to the strongest enemy.", abilities=[ab("on_summon", [dmg("strongest_enemy", 1)])]), "mirror", 195),
    art(unit("mirror_knight", "Mirror Knight", 3, 2, 6, "", kw=[INVERT]), "mirror", 185),
    art(spell("topple", "Topple", 2, "fast", "Swap an enemy unit's Power and Health, then deal 1 to it.",
              [invert("chosen"), dmg("chosen", 1)], "enemy_unit"), "mirror", 190),
    art(unit("sky_anchor", "Sky Anchor", 5, 2, 9, "", kw=["tough"]), "mirror", 195),
    art(landmark("mirror_pool", "Mirror Pool", 3, "Round Start: Grant your weakest ally +0|+2.",
                 [ab("round_start", [perm("weakest_ally", 0, 2)])]), "mirror", 185),
    art(spell("turnabout", "Turnabout", 4, "slow", "Swap the Power and Health of every unit.", [invert("all_units")]), "mirror", 190),
    art(spell("turn_the_sky", "Turn the Sky", 1, "burst", "Swap a unit's Power and Health. Draw 1.",
              [invert("chosen"), draw(1)], "any_unit", champion_spell_of="base:thessilune"), "mirror", 195),
]
champion(R, "thessilune", "Thessilune", "the Inverted Star", "The Sky Below",
         "Thessilune fell upward. Where she shines, rivers run up the mountains and the strong find their strength has "
         "turned to bone-deep stillness, while the meek wake up with hammers in their hands.",
         forms("thessilune", ["Thessilune", "Thessilune, Mirror of Heaven", "Thessilune, the Sky Below"], 3,
               [(2, 7), (3, 8), (4, 9)],
               [[INVERT], [INVERT], [INVERT, "spellshield"]],
               ["Level up: you have swapped Power and Health 6 times.",
                "Your other allies have Invert. Round Start: Grant your weakest ally +0|+2. When you swap an enemy's Power and "
                "Health, deal 1 to it. Level up: you have swapped 16 times.",
                "Your other allies have Invert. Round Start: Grant your weakest ally +1|+2. When you swap an enemy's Power and "
                "Health, deal 2 to it."],
               [[], [ALLY_INVERT, ab("round_start", [perm("weakest_ally", 0, 2)]),
                     ab("you_invert", [dmg("event_unit", 1)], conditions=NOT_ALLY)],
                [ALLY_INVERT, ab("round_start", [perm("weakest_ally", 1, 2)]),
                 ab("you_invert", [dmg("event_unit", 2)], conditions=NOT_ALLY)]],
               [("inverts", 6), ("inverts", 16)], "mirror", 190, "turn_the_sky"),
         THESS_CARDS,
         {"base:thessilune": 3, "base:upturned_wisp": 3, "base:upside_sentinel": 3, "base:mirror_knight": 3, "base:topple": 3,
          "base:sky_anchor": 2, "base:mirror_pool": 2, "base:turnabout": 1, "base:turn_the_sky": 1,
          DISCIPLE: 3, GUARDIAN: 3, KEEPER: 3, SACRIFICIAL: 3, R_PROTECTION: 2, SCRIPTURES: 3, PRAYER: 2},
         power("relic_upturned_prism", "Upturned Prism", "Thessilune only. Game Start: You have already swapped 2 times.",
               [ab("game_start", [counter("inverts", 2)])], rarity="epic"),
         court_stars("thessilune"),
         "base:mirror_knight", ("base:item_padded_vest", "Padded Vest (+0|+3) on Thessilune"), "base:turnabout",
         ["base:upturned_wisp", "base:topple"],
         ("base:topple", "base:item_thrift_rune", "Your Topples start with Thrift Rune (cost 1 less)"),
         extra_items(("base:upturned_wisp", "Upturned Wisps"), ("base:topple", "Topples"),
                     ("base:upside_sentinel", "Upside Sentinels"), ("base:sky_anchor", "Sky Anchors")),
         ("combo", ["removal", "growth"], "expert"))

# ---------- Morvath, the Unmaking: entropy ----------
ENDURE = keyword(R, "endure", "Endure", "I'm untouched by Entropy.", [])
ENTROPY = {"op": "buff", "target": "all_units", "power": -1, "health": -1, "duration": "permanent", "without_keyword": ENDURE,
           "count_as": "entropy"}
MORVATH_CARDS = [
    art(unit("eternal_ember", "Eternal Ember", 1, 1, 2, "", kw=[ENDURE]), "spiral", 255),
    art(unit("void_monk", "Void Monk", 2, 2, 4, "", kw=[ENDURE]), "spiral", 260),
    art(unit("stillness_warden", "Stillness Warden", 3, 2, 5, "", kw=[ENDURE, "tough"]), "spiral", 250),
    art(unit("ageless_watcher", "Ageless Watcher", 4, 3, 6, "Round End: Heal your Nexus 1.", kw=[ENDURE],
             abilities=[ab("round_end", [heal("own_nexus", 1)])]), "spiral", 255),
    art(spell("entropic_wave", "Entropic Wave", 2, "fast", "Deal 1 to all units without Endure. Draw 1.",
              [{"op": "damage", "target": "all_units", "amount": 1, "without_keyword": ENDURE}, draw(1)]), "spiral", 260),
    art(landmark("monolith_of_nothing", "Monolith of Nothing", 4, "Round End: Every unit without Endure gets -1|-1.",
                 [ab("round_end", [ENTROPY])]), "spiral", 250),
    art(unit("the_last_star", "The Last Star", 6, 5, 7, "", kw=[ENDURE, "overwhelm"]), "spiral", 255),
    art(spell("heat_death", "Heat Death", 3, "slow", "Every unit without Endure gets -1|-1.", [ENTROPY],
              champion_spell_of="base:morvath"), "spiral", 260),
]
champion(R, "morvath", "Morvath", "the Unmaking", "The Place Where Things End",
         "Morvath is not cruel. She is what happens after cruelty, after kindness, after everything. Stone crumbles near "
         "her and stars go cold. Only the things that have learned to endure are still there when she has passed.",
         forms("morvath", ["Morvath", "Morvath, Heat Death", "Morvath, the Last Silence"], 5,
               [(4, 6), (6, 7), (7, 8)],
               [[ENDURE], [ENDURE], [ENDURE, "spellshield"]],
               ["Entropy: Round End: every unit without Endure gets -1|-1. Level up: Entropy has worn down 10 units.",
                "Entropy: Round End: every unit without Endure gets -1|-1, then deal 1 to the enemy Nexus for each enemy. "
                "Level up: Entropy has worn down 25 units.",
                "Entropy: Round End: every unit without Endure gets -1|-1, then deal 1 to the enemy Nexus for each enemy and "
                "grant your Endure allies +1|+1."],
               [[ab("round_end", [ENTROPY])],
                [ab("round_end", [ENTROPY, dmg("enemy_nexus", {"count": "enemies"})])],
                [ab("round_end", [ENTROPY, dmg("enemy_nexus", {"count": "enemies"}),
                                  dict(perm("all_allies", 1, 1), with_keyword=ENDURE)])]],
               [("entropy", 10), ("entropy", 25)], "spiral", 255, "heat_death"),
         MORVATH_CARDS,
         {"base:morvath": 3, "base:eternal_ember": 3, "base:void_monk": 3, "base:stillness_warden": 3, "base:ageless_watcher": 3,
          "base:entropic_wave": 3, "base:monolith_of_nothing": 2, "base:the_last_star": 2, "base:heat_death": 1,
          PRAYER: 3, SCRIPTURES: 3, INTERVENTION: 3, CATACLYSM: 2, R_TIME: 2, R_PROTECTION: 2, GUARDIAN: 2},
         power("relic_cold_star", "Cold Star", "Morvath only. Game Start: Entropy has already worn down 4 units.",
               [ab("game_start", [counter("entropy", 4)])], rarity="epic"),
         court_stars("morvath"),
         "base:ageless_watcher", ("base:item_padded_vest", "Padded Vest (+0|+3) on Morvath"), "base:heat_death",
         ["base:eternal_ember", "base:entropic_wave"],
         ("base:entropic_wave", "base:item_thrift_rune", "Your Entropic Waves start with Thrift Rune (cost 1 less)"),
         extra_items(("base:eternal_ember", "Eternal Embers"), ("base:entropic_wave", "Entropic Waves"),
                     ("base:void_monk", "Void Monks"), ("base:stillness_warden", "Stillness Wardens")),
         ("control", ["removal", "defence"], "expert"))


# =====================================================================================================================
# Output
# =====================================================================================================================
def new_ids(pack):
    return {x["id"] for k in KINDS for x in pack.lists[k]}


def to_pack(pack, entries):
    ids = new_ids(pack)
    text = json.dumps(entries)
    text = re.sub(r'"base:([a-z0-9_]+)"', lambda m: '"%s:%s"' % (pack.pid, m.group(1)) if "base:" + m.group(1) in ids else m.group(0), text)
    return json.loads(text)


def write(pack):
    base = os.path.join(ROOT, "content", "packs", pack.pid)
    for kind in KINDS:
        os.makedirs(os.path.join(base, kind), exist_ok=True)
        path = os.path.join(base, kind, FRAGMENT)
        with open(path, "w") as f:
            json.dump({"schema_version": 1, kind: to_pack(pack, pack.lists[kind])}, f, indent=2, ensure_ascii=False)
            f.write("\n")
        print(os.path.relpath(path, ROOT), len(pack.lists[kind]))


def court_champions():
    """{pack id: [champion ids]} of the court champions (for the exporter and tests)."""
    return {p.pid: [to_pack(p, [c["id"]])[0] for c in p.lists["champions"]] for p in PACKS.values()}


if __name__ == "__main__":
    for p in PACKS.values():
        write(p)
