#!/usr/bin/env python3
"""Card power curve (2026-12-05): one yardstick for every card, so player cards stay consistently strong and
enemy-only cards stay a little weaker. Thomas asked for player cards that feel "high and strong" (power fantasy)
and for enemy cards to be weaker; the champion-building threads use this check to keep new cards consistent.

How it works
  * Every card gets a score in "stat points" (1 point = one point of Power or Health on a unit). A unit scores its
    Power + Health, plus a value for each keyword and each ability (effect value x trigger x conditions).
    Spells, landmarks and equipment score their effects the same way. The weights are rough on purpose: they
    find outliers, they do not replace sims.
  * The curve says how many points a card of each cost and type should be worth (CURVE below, fitted to the
    median player card on 2026-12-05 and then raised for the power fantasy). ratio = score / curve(cost).
  * Who can use a card decides the band it must sit in:
      player    a card the player can get (champion decks, support cards, reward pools, level rewards, and the
                cards those create). Must reach PLAYER_FLOOR x curve.
      enemy     a card that only enemies use (enemy decks and enemy lists, never offered to the player). Must stay
                under ENEMY_CEILING x curve.
    Champion cards, levelled forms and tokens are scored and listed but not held to the floor (their value lives in
    level-ups and in the cards that make them; balance them with sims). A card whose rules the scorer can't read
    well (an op it has no weight for) is "unrated" and listed for a human look instead of failing.

Use
  python tools/card_curve.py                 report: every flagged card, worst first, plus the per-cost medians
  python tools/card_curve.py --check         exit 1 if a rated player card is under the floor or an enemy-only
                                             card is over the ceiling (validate_content.py runs this check)
  python tools/card_curve.py --card <id>     the score breakdown of one card
  python tools/card_curve.py --csv out.csv   every card with its score, curve, ratio, side and notes

New cards: keep player cards at ratio >= PLAYER_FLOOR (aim for about 1.0-1.3); enemy-only cards at or below
ENEMY_CEILING. If a card is meant to be weak but pays off elsewhere (a combo piece), give it a short "why" in
ALLOW below with the card id.
"""
import argparse
import csv
import glob
import json
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CONTENT = os.path.join(ROOT, "content")

# ---------------------------------------------------------------- the curve
# Expected points for a card of cost c: base + per_mana * c (cost 0 counts as 0.5).
CURVE = {
    "unit": (3.0, 1.9),
    "spell": (2.0, 1.1),
    "landmark": (1.5, 1.3),
    "equipment": (2.0, 1.2),
}
PLAYER_FLOOR = 0.8      # a player card under 80% of the curve is too weak for the power fantasy
ENEMY_CEILING = 1.15    # an enemy-only card over 115% of the curve out-curves what the player gets
# Enemy decks (decks named under an "enemy" key, and lists written in place: "enemy": {"cards": [...]}) mostly use
# player cards, so they are held as a whole: the average ratio of their non-champion cards must stay at or under
# ENEMY_DECK_MAX. That is 0.95 x the average champion starting deck when the line was set (1.10 on 2026-12-05), so
# enemies stay a little weaker than you. It is a fixed number so that adding a champion never moves the line.
ENEMY_DECK_MAX = 1.045

# Cards allowed outside their band, with the reason (keep this short and honest).
ALLOW = {
    # The engine's own test cards: hundreds of rules tests rely on their printed numbers, so they stay at the
    # plain baseline (the power fantasy comes from the cards around them, items and star powers).
    "base:recruit": "engine test card (2|1 baseline used by hundreds of rules tests)",
    "base:spark": "engine test card (Deal 1, used by the rules tests)",
    "base:bolt": "engine test card (Deal 3, used by the rules tests)",
    "base:iron_edge": "engine test card (the plain +2|+0 equipment of the rules tests)",
    "base:pyre": "engine test card for Countdown (enemy-only; the Iron Warden's deck)",
    "base:hammerfall": "deals your strongest ally's Power, usually 4-6; the scorer can only guess 3",
    "base:feed_the_flame": "a 0-mana mana cheat for big turns; the refill is worth more than the scorer counts",
    "base:loose_thread": "a free card that turns into a Spark: a cycling piece for spell-count decks",
    "base:waymarker_stone": "a 1-mana landmark for landmark-count decks that draws next round",
    "expansion1:ash_seal": "Orrin's sigil starter: the value is the Wet Ink sigil mark",
    "expansion1:wet_ink": "Orrin's sigil token: marks a sigil toward his payoffs",
    "expansion1:loaded_bone": "Wynn's Fortune token: one point toward her 21",
    "beyond:galvanic_battery": "a Spare Parts engine: every ally death feeds the champion's resource (1 mana)",
    "astra_rev:final_toll": "deals the round number to the enemy Nexus: 7-10 when it is cast; the scorer guesses 3",
    "astra_rev:turnabout": "swaps Power and Health on every unit: a board-wide swing the scorer cannot rate",
    "astra_rev:hour_is_late": "Vaeth's spell deals the round number to a unit, usually 4-8; the scorer guesses 3",
}

# ---------------------------------------------------------------- weights
KEYWORDS = {
    "tough": 1.5, "challenger": 1.5, "overwhelm": 1.0, "elusive": 2.5, "quick_attack": 1.5, "fearsome": 1.5,
    "lifesteal": 1.5, "regeneration": 2.0, "barrier": 1.5, "spellshield": 2.0, "double_attack": 3.0,
    "deathless": 3.0, "scout": 1.0, "fury": 1.5, "lurk": 1.0, "deep": 1.0, "attune": 1.0, "augment": 1.0,
    "evolve": 1.5, "formidable": 1.0, "impact": 1.0, "fated": 1.0, "hallowed": 1.0, "spirit": 1.0,
    "gloom": 1.0, "brash": 1.0, "titanic": 2.0, "support": 0.5, "ascendant": 2.0, "corrupted": -1.5,
    "rivalry": 1.5, "legacy": 1.0, "oathbound": 1.5, "pickpocket": 1.5, "muster": 3.0, "herald": 3.0,
    "echo_of_legend": 1.5, "mantle": 1.5, "warcry": 1.5, "afterimage": 2.5, "brimming": 1.0, "undertow": 1.5,
    "grudge": 1.0, "momentum": 1.5, "martyr": 2.0, "scavenger": 1.5, "omen": 1.2, "spellbound": 1.0,
    "inspire": 2.0, "reflect": 2.0, "infest": 2.0, "bounty": 1.0, "masquerade": 3.0, "hushed": 0.0, "clamour": 0.0, "fickle": -1.0,
    # markers or drawbacks
    "last_breath": 0.0, "ephemeral": -2.0, "cant_block": -1.0, "vulnerable": -1.0, "immobile": -1.5,
}
# Stacking keywords: value of one stack (add_stacks and printed stacks).
STACKS = {"bloom": 2.0, "wither": 2.0, "ember": 0.8, "brood": 1.5, "sunder": 0.8, "thorns": 0.8, "rounds": 1.0,
          "infest": 1.5}
STACK_DEFAULT = 1.0
KEYWORD_DEFAULT = 1.0

# How often a trigger fires over a typical battle (on_summon = once).
TRIGGERS = {
    "on_summon": 1.0, "on_play": 1.0, "on_support": 1.2, "round_start": 1.8, "round_end": 1.6,
    "on_attack": 1.4, "on_block": 1.0, "on_strike": 1.2, "on_nexus_strike": 1.0, "on_kill": 0.8,
    "on_death": 0.8, "on_survive_damage": 0.8, "on_equip": 1.0, "on_countdown": 1.0,
    "ally_dies": 1.2, "enemy_dies": 1.2, "spell_cast": 1.3, "card_played": 1.5, "ally_summoned": 1.3,
    "ally_strikes_nexus": 1.5, "ally_attacks": 1.4, "ally_blocks": 1.2,
}
TRIGGER_DEFAULT = 1.0
CONDITION_FACTOR = 0.75
ROUND_BUFF = 0.6             # a "this round" stat buff (a combat trick) against a permanent one
TRICK = 1.6                  # a granted keyword (spell or ability) counts more than a printed one: it comes when needed
COUNTER = 1.2                # per point of a champion resource (Light, Charge, Fortune...) when that is all the card does
RECURRING_LANDMARK = 1.5
DAMAGE = 1.2                 # per point of damage to a unit (removal is worth more than a stat point)     # a landmark's Round Start/End trigger keeps firing: landmarks rarely die      # each ability with conditions
RESTRICTION_FACTOR = {"per_round": 0.85, "per_game": 0.6}

# Target size multipliers (how many bodies an effect usually reaches).
MANY = {"all_allies": 2.5, "other_allies": 2.0, "all_enemies": 2.5, "ally_champions": 1.0,
        "all_equipped_allies": 1.5, "all_ally_landmarks": 1.0, "all_chosen": 2.0, "frostbitten_enemies": 1.5,
        "all_units": 0.5}
OWN = {"self", "own_nexus", "chosen_ally", "all_allies", "other_allies", "weakest_ally", "strongest_ally", "random_ally",
       "ally_champions", "weakest_other_ally", "strongest_other_ally", "all_equipped_allies", "event_unit"}

# Flat values for ops (per use; *amt = per point of amount).
FLAT = {
    "frostbite": 2.5, "stun": 3.0, "silence": 3.0, "recall": 3.0, "kill": 6.0, "capture": 5.0,
    "steal_unit": 8.0, "rally": 3.0, "gain_gem": 3.0, "conjure": 2.5, "copy_spell": 3.0, "copy_to_hand": 2.5,
    "create_copy": 4.0, "destroy_landmark": 3.0, "cleanse": 1.0, "duel": 3.0, "graft": 3.0,
    "outfit": 2.0, "talisman": 2.0, "reflect": 3.0, "knot": 2.0, "masquerade": 2.0, "gambit": 2.0,
    "transform": 3.0, "win_game": 3.0, "gain_power": 3.0, "shuffle_into_deck": 1.0, "set_stats": 3.0,
     "din": 0.5, "lose_power": 0.0, "discard": 0.0,
}
PER_AMOUNT = {
    "draw": 2.0, "recruit": 4.5, "refill_mana": 1.0, "gain_spell_mana": 1.0, "reduce_cost": 1.0, "foresee": 0.6,
    "advance_countdown": 1.0, "mill": 1.0, "steal_card": 2.0, "toss": 0.2, "gain_gold": 0.5, "hone": 1.5,
    "forge": 1.5, "volley": 1.5,
}
HARMFUL = {"damage", "kill", "stun", "frostbite", "silence", "capture", "toss"}
UNRATED_OPS = {"win_game", "gain_power", "gambit", "masquerade", "knot", "din", "set_stats", "talisman", "outfit"}

# ---------------------------------------------------------------- content
ID_RE = re.compile(r'"((?:base|expansion1|beyond|custom|astra_\w+):[A-Za-z0-9_\-]+)"')


def files(root, kind):
    main = os.path.join(root, kind + ".json")
    return ([main] if os.path.exists(main) else []) + sorted(glob.glob(os.path.join(root, kind, "*.json")))


def roots():
    return [os.path.join(CONTENT, "base")] + sorted(glob.glob(os.path.join(CONTENT, "packs", "*")))


def entries(kind):
    for r in roots():
        for path in files(r, kind):
            with open(path, encoding="utf-8") as f:
                for e in json.load(f).get(kind, []):
                    yield path, e


class Db:
    def __init__(self):
        self.cards, self.where = {}, {}
        for path, c in entries("cards"):
            self.cards[c["id"]] = c
            self.where[c["id"]] = os.path.relpath(path, ROOT)
        self.decks = {d["id"]: d for _, d in entries("decks")}
        self.champions = {c["id"]: c for _, c in entries("champions")}
        self.keywords = {k["id"]: k for _, k in entries("keywords")}
        self._sides()

    def refs(self, x):
        return {r for r in ID_RE.findall(json.dumps(x)) if r in self.cards}

    def _close(self, start):
        seen, todo = set(start), list(start)
        while todo:
            for r in self.refs(self.cards.get(todo.pop(), {})):
                if r not in seen:
                    seen.add(r)
                    todo.append(r)
        return seen

    def _sides(self):
        player, enemy, enemy_decks = set(), set(), set()
        self.champion_cards = set()
        for ch in self.champions.values():
            player.add(ch.get("card", ""))
            self.champion_cards.add(ch.get("card", ""))
            for k in ("starter_deck", "deck"):
                if ch.get(k) in self.decks:
                    player |= set(self.decks[ch[k]]["cards"])
            player |= set(ch.get("support_cards", []))
            player |= self.refs(ch.get("level_rewards", []))

        def walk(x, side):
            if isinstance(x, dict):
                for k, v in x.items():
                    walk(v, "enemy" if "enemy" in k else side)
            elif isinstance(x, list):
                for v in x:
                    walk(v, side)
            elif isinstance(x, str):
                if x in self.decks and side == "enemy":
                    enemy_decks.add(x)
                elif x in self.cards:
                    (enemy if side == "enemy" else player).add(x)

        for kind in ("adventures", "encounters", "modes", "stops", "journeys"):
            for _, e in entries(kind):
                walk(e, "player")
        for d in enemy_decks:
            enemy |= set(self.decks[d]["cards"])
        self.player = self._close(player & set(self.cards))
        self.enemy = self._close(enemy & set(self.cards))
        # levelled forms: reached only through a level-up/transform of a champion
        self.forms = set()
        for c in self.cards.values():
            for key in ("level_up",):
                if isinstance(c.get(key), dict):
                    self.forms |= self.refs(c[key])
            for p in c.get("level_paths", []) or []:
                self.forms |= self.refs(p)
        self.forms -= self.champion_cards

    def side(self, cid):
        if cid in self.player:
            return "player"
        if cid in self.enemy:
            return "enemy"
        return "unused"


# ---------------------------------------------------------------- scoring
class Scorer:
    def __init__(self, db):
        self.db = db
        self.cache = {}
        self.ally_chosen = False   # the card being scored targets one of your own units

    def amount(self, v, notes):
        if isinstance(v, (int, float)):
            return float(v)
        notes.add("scaling amount")
        return 3.0

    def target_mult(self, t):
        return MANY.get(t, 1.0)

    def effect(self, e, notes, depth, alone=False):
        if not isinstance(e, dict):
            return 0.0
        op = e.get("op")
        t = e.get("target", "")
        if t == "chosen" and self.ally_chosen:
            t = "chosen_ally"
        if t in OWN | {"chosen_ally"} and op in HARMFUL:
            return 0.0           # killing, stunning or hurting your own unit is a cost the rest of the card pays for
        if t == "all_units" and e.get("without_keyword"):
            t = "all_enemies"    # Entropy: the deck's own units carry the keyword that spares them
        dur = 0.5 if e.get("duration") == "round" else 1.0
        cond = CONDITION_FACTOR if e.get("conditions") else 1.0
        if op in UNRATED_OPS:
            notes.add("unrated op " + op)
        if op == "damage":
            a = self.amount(e.get("amount", 0), notes)
            if t in OWN:
                return 0.0           # self-damage is a cost the card's other text pays for
            if t == "enemy_nexus":
                return 0.7 * a * cond
            return DAMAGE * a * self.target_mult(t) * cond
        if op == "drain":
            return 1.4 * self.amount(e.get("amount", 0), notes) * cond
        if op == "heal":
            return 0.4 * self.amount(e.get("amount", 0), notes) * self.target_mult(t) * cond
        if op in ("buff", "buff_hand"):
            p = self.amount(e.get("power", 0), notes)
            h = self.amount(e.get("health", 0), notes)
            if p < 0 or h < 0:       # a debuff on enemies
                return (abs(min(p, 0)) + abs(min(h, 0))) * self.target_mult(t) * (0.8 if dur < 1 else 1.2) * cond
            mult = 2.0 if op == "buff_hand" else self.target_mult(t)
            return (p + h) * mult * (ROUND_BUFF if dur < 1 else 1.0) * cond
        if op == "grant_keyword":
            k = e.get("keyword", "").split(":")[-1]
            kv = abs(KEYWORDS.get(k, KEYWORD_DEFAULT)) or 0.5
            return max(kv, 1.0) * TRICK * self.target_mult(t) * cond
        if op in ("summon", "create"):
            if e.get("side") in ("enemy", "fewer"):
                notes.add("unrated op summon for the enemy")
            sub = self.db.cards.get(e.get("card", ""))
            n = self.amount(e.get("count", 1), notes)
            if sub is None or depth > 2:
                return 2.5 * n * cond
            v = self.score(sub, depth + 1)[0]
            if op == "create":       # a card in hand still costs mana to play
                v = max(1.5, 0.45 * v)
            return v * n * cond
        if op == "revive":
            return 4.0 * self.amount(e.get("count", 1), notes) * cond
        if op == "repeat":
            inner = sum(self.effect(x, notes, depth) for x in e.get("effects", []))
            return inner * self.amount(e.get("times", 1), notes) * cond
        if op == "spend_stacks":
            return self.effects(e.get("effects", []), notes, depth) * cond
        if op == "sequence":
            return 0.8 * sum(self.effect(x, notes, depth) for x in e.get("effects", [])) * cond
        if op == "choose_random":
            opts = [self.effects(o, notes, depth) for o in e.get("options", []) if isinstance(o, list)]
            return (sum(opts) / len(opts) if opts else 0.0) * cond
        if op == "add_stacks":
            k = e.get("keyword", "").split(":")[-1]
            return STACKS.get(k, STACK_DEFAULT) * self.amount(e.get("amount", 1), notes) * self.target_mult(t) * cond
        if op == "add_counter":
            notes.add("counter")
            a = self.amount(e.get("amount", 1), notes)
            return (COUNTER if alone else 0.3) * max(a, 0) * cond
        # Astralab court words (tools/astralab_court.py).
        if op == "discard":
            return 1.8 * self.amount(e.get("amount", 1), notes) * cond if e.get("side") == "enemy" else 0.0
        if op == "shuffle_into_deck" and e.get("side") == "enemy":
            return 1.2 * self.amount(e.get("count", 1), notes) * cond     # a Hex: 2 to their Nexus, some time later
        if op == "steal_unit" and e.get("until"):
            return 3.0 * cond                                              # borrowed for one round
        if op == "execute":
            return (3.0 + 0.5 * self.effects(e.get("per_kill", []), notes, depth)) * cond
        if op == "swap_stats":
            return 2.5 * (self.target_mult(t) if t in MANY else 1.0) * cond
        if op == "transform" and t in ("weakest_enemy_follower", "strongest_enemy_follower"):
            return (4.0 if t.startswith("weakest") else 6.0) * cond       # Petrify: the enemy unit becomes a 0|3 statue
        if op in PER_AMOUNT:
            a = self.amount(e.get("amount", e.get("count", 1)), notes)
            if op == "volley":
                a = self.amount(e.get("count", 1), notes) * self.amount(e.get("power", 1), notes)
            if op == "mill" and e.get("side") != "enemy":
                return 0.0
            return PER_AMOUNT[op] * a * self.target_mult(t) * cond
        if op in FLAT:
            return FLAT[op] * (self.target_mult(t) if t in MANY else 1.0) * cond
        notes.add("unknown op " + str(op))
        return 1.5

    def effects(self, effects, notes, depth):
        """Value of an effect list. A list that only adds counters is a champion resource card (Light, Fortune...)."""
        effects = [e for e in effects if isinstance(e, dict)]
        alone = bool(effects) and all(e.get("op") == "add_counter" for e in effects)
        return sum(self.effect(e, notes, depth, alone) for e in effects)

    def ability(self, a, notes, depth, landmark=False):
        v = self.effects(a.get("effects", []), notes, depth)
        v *= TRIGGERS.get(a.get("trigger"), TRIGGER_DEFAULT)
        if landmark and a.get("trigger") in ("round_start", "round_end"):
            v *= RECURRING_LANDMARK
        if a.get("conditions"):
            v *= CONDITION_FACTOR
        for k, f in RESTRICTION_FACTOR.items():
            if k in (a.get("restriction") or {}):
                v *= f
        return v

    def keyword(self, k, c, notes, depth):
        short = k.split(":")[-1]
        if short in ("immobile", "cant_block") and c.get("power", 0) <= 0:
            return 0.0        # a unit with no Power loses nothing by not attacking
        if short in STACKS or self.db.keywords.get(k, {}).get("stacking"):
            n = (c.get("stacks") or {}).get(k, 1) if isinstance(c.get("stacks"), dict) else 1
            return STACKS.get(short, STACK_DEFAULT) * max(n, 1)
        if short in KEYWORDS:
            return KEYWORDS[short]
        kd = self.db.keywords.get(k)
        if kd and kd.get("abilities") and depth < 2:
            return max(0.5, sum(self.ability(a, notes, depth + 1) for a in kd["abilities"]))
        return KEYWORD_DEFAULT

    def score(self, c, depth=0):
        """(points, notes). Notes name the parts the scorer guessed at."""
        key = (c["id"], depth > 0)
        if key in self.cache:
            return self.cache[key]
        self.cache[key] = (0.0, set())   # recursion guard
        outer = self.ally_chosen
        self.ally_chosen = c.get("target") in ("ally_unit",)
        try:
            v, notes = self._score(c, depth)
        finally:
            self.ally_chosen = outer
        self.cache[key] = (v, notes)
        return v, notes

    def _score(self, c, depth):
        notes = set()
        v = 0.0
        if c.get("type") in ("unit", "equipment"):
            v += max(c.get("power", 0), 0) + max(c.get("health", 0), 0)
            if c.get("type") == "unit" and c.get("power", 0) == 0:
                v += 0.5
        for k in c.get("keywords", []):
            v += self.keyword(k, c, notes, depth)
        for a in c.get("abilities", []):
            v += self.ability(a, notes, depth, c.get("type") == "landmark")
        if c.get("type") != "unit":
            v += self.effects(c.get("effects", []), notes, depth)
            if c.get("type") == "spell" and c.get("speed") == "burst":
                v *= 1.1
        if c.get("type") == "landmark" and isinstance(c.get("countdown"), int) and c["countdown"] > 0:
            v *= 1.0 / (1.0 + 0.2 * c["countdown"])    # a countdown pays out later
        if c.get("level_up") or c.get("level_paths"):
            notes.add("levels up")
        return v, notes


def curve(c):
    base, per = CURVE.get(c.get("type"), CURVE["spell"])
    cost = c.get("cost", 0)
    return base + per * (cost if cost > 0 else 0.5)


def rows(db=None):
    db = db or Db()
    sc = Scorer(db)
    out = []
    for cid, c in db.cards.items():
        s, notes = sc.score(c)
        cv = curve(c)
        if cid in db.champion_cards:
            kind = "champion"
        elif cid in db.forms:
            kind = "form"
        elif c.get("token"):
            kind = "token"
        else:
            kind = "card"
        unrated = any(n.startswith(("unrated", "unknown")) for n in notes)
        side = db.side(cid)
        flag = ""
        if kind == "card" and not unrated and cid not in ALLOW:
            if side == "player" and s < PLAYER_FLOOR * cv:
                flag = "weak"
            elif side == "enemy" and s > ENEMY_CEILING * cv:
                flag = "enemy_strong"
        out.append({"id": cid, "name": c.get("name", ""), "type": c.get("type"), "cost": c.get("cost", 0),
                    "score": round(s, 2), "curve": round(cv, 2), "ratio": round(s / cv, 2) if cv else 0,
                    "side": side, "kind": kind, "flag": flag, "unrated": unrated,
                    "notes": "; ".join(sorted(notes)), "file": db.where[cid]})
    return out


def card_ratio(db, scorer, cid):
    c = db.cards[cid]
    return scorer.score(c)[0] / curve(c)


def deck_ratio(db, scorer, ids):
    """Average ratio of a list of card ids (copies count; champion cards and unknown ids left out)."""
    vals = [card_ratio(db, scorer, cid) for cid in ids if cid in db.cards and cid not in db.champion_cards]
    return sum(vals) / len(vals) if vals else 0.0


def starter_mean(db, scorer):
    vals = []
    for ch in db.champions.values():
        deck = db.decks.get(ch.get("starter_deck", ""))
        if deck:
            vals.append(deck_ratio(db, scorer, [cid for cid, n in deck["cards"].items() for _ in range(n)]))
    return sum(vals) / len(vals) if vals else 1.0


def enemy_lists(visit):
    """Calls visit(where, list) for every inline enemy card list; the visitor may change the list in place.
    Returns the paths of files whose lists changed (visit returned True)."""
    changed = []
    for kind in ("adventures", "encounters", "modes", "stops"):
        for r in roots():
            for path in files(r, kind):
                with open(path, encoding="utf-8") as f:
                    data = json.load(f)
                hit = [False]

                def walk(x, side, where):
                    if isinstance(x, dict):
                        here = where + "/" + str(x["id"]) if isinstance(x.get("id"), str) else where
                        for k, v in x.items():
                            s = "enemy" if "enemy" in k else side
                            if s == "enemy" and k == "cards" and isinstance(v, list) and v and isinstance(v[0], str):
                                if visit(here, v):
                                    hit[0] = True
                            else:
                                walk(v, s, here)
                    elif isinstance(x, list):
                        for v in x:
                            walk(v, side, where)

                walk(data, "player", os.path.relpath(path, ROOT))
                if hit[0]:
                    changed.append((path, data))
    return changed


def enemy_deck_refs(visit):
    """Calls visit(where, holder) for every dict that names a deck under an "enemy" key ({"deck": id, ...});
    the visitor may change holder["deck"]. Returns (path, data) of files whose references changed."""
    changed = []
    for kind in ("adventures", "encounters", "modes", "stops"):
        for r in roots():
            for path in files(r, kind):
                with open(path, encoding="utf-8") as f:
                    data = json.load(f)
                hit = [False]

                def walk(x, side, where):
                    if isinstance(x, dict):
                        here = where + "/" + str(x["id"]) if isinstance(x.get("id"), str) else where
                        if side == "enemy" and isinstance(x.get("deck"), str):
                            if visit(here, x):
                                hit[0] = True
                        for k, v in x.items():
                            walk(v, "enemy" if "enemy" in k else side, here)
                    elif isinstance(x, list):
                        for v in x:
                            walk(v, side, where)

                walk(data, "player", os.path.relpath(path, ROOT))
                if hit[0]:
                    changed.append((path, data))
    return changed


def deck_problems(db=None):
    db = db or Db()
    sc = Scorer(db)
    limit = ENEMY_DECK_MAX
    out = []

    def visit(where, ids):
        r = deck_ratio(db, sc, ids)
        if r > limit + 1e-9:
            out.append("%s: enemy deck list averages %.3f of the curve, over %.3f. Swap a strong card for a weaker "
                       "one (python tools/card_power_pass.py does it)." % (where, r, limit))
        return False

    enemy_lists(visit)
    seen = set()

    def visit_deck(where, holder):
        d = db.decks.get(holder["deck"])
        if d and holder["deck"] not in seen:
            seen.add(holder["deck"])
            r = deck_ratio(db, sc, [cid for cid, n in d["cards"].items() for _ in range(n)])
            if r > limit + 1e-9:
                out.append("%s: enemy deck %s averages %.3f of the curve, over %.3f. Give the enemy a weaker copy "
                           "(python tools/card_power_pass.py makes one)." % (where, holder["deck"], r, limit))
        return False

    enemy_deck_refs(visit_deck)
    return out


def check(quiet=False):
    """Problems as text lines (empty = all cards inside their band)."""
    bad = [r for r in rows() if r["flag"]]
    lines = []
    for r in sorted(bad, key=lambda r: r["ratio"]):
        if r["flag"] == "weak":
            lines.append("%s (%s, %d mana %s) is under the player power curve: ratio %.2f < %.2f. Raise its stats or "
                         "effects, lower its cost, or explain it in tools/card_curve.py ALLOW."
                         % (r["id"], r["name"], r["cost"], r["type"], r["ratio"], PLAYER_FLOOR))
        else:
            lines.append("%s (%s, %d mana %s) is enemy-only but over the curve: ratio %.2f > %.2f. Enemy cards stay "
                         "a little weaker than the player's." % (r["id"], r["name"], r["cost"], r["type"], r["ratio"],
                                                                 ENEMY_CEILING))
    return lines + deck_problems()


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--check", action="store_true")
    ap.add_argument("--card")
    ap.add_argument("--csv")
    ap.add_argument("--all", action="store_true", help="list every card, not only flagged ones")
    args = ap.parse_args()
    if args.check:
        lines = check()
        for l in lines:
            print(l)
        print("card curve: %d problem(s)" % len(lines))
        sys.exit(1 if lines else 0)
    rs = rows()
    if args.card:
        for r in rs:
            if r["id"] == args.card:
                print(json.dumps(r, indent=2))
        return
    if args.csv:
        with open(args.csv, "w", newline="", encoding="utf-8") as f:
            w = csv.DictWriter(f, fieldnames=list(rs[0].keys()))
            w.writeheader()
            w.writerows(sorted(rs, key=lambda r: (r["side"], r["kind"], r["ratio"])))
    import statistics
    for side in ("player", "enemy"):
        for t in ("unit", "spell", "landmark", "equipment"):
            sel = [r for r in rs if r["side"] == side and r["type"] == t and r["kind"] == "card" and not r["unrated"]]
            if sel:
                print("%-6s %-9s n=%3d median ratio %.2f" % (side, t, len(sel), statistics.median(r["ratio"] for r in sel)))
    db = Db()
    print("champion starting decks average %.3f of the curve; enemy deck lists must stay at or under %.3f"
          % (starter_mean(db, Scorer(db)), ENEMY_DECK_MAX))
    shown = [r for r in rs if args.all or r["flag"]]
    try:
        sys.stdout.reconfigure(errors="replace")
    except Exception:
        pass
    for r in sorted(shown, key=lambda r: r["ratio"]):
        print("%-13s %-6s %-9s %2d  %5.1f / %5.1f = %.2f  %-40s %s" % (r["flag"] or r["kind"], r["side"], r["type"],
              r["cost"], r["score"], r["curve"], r["ratio"], r["id"], r["notes"]))
    print("flagged: %d weak player cards, %d strong enemy-only cards" % (
        sum(r["flag"] == "weak" for r in rs), sum(r["flag"] == "enemy_strong" for r in rs)))


if __name__ == "__main__":
    main()
