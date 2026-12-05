#!/usr/bin/env python3
"""Exports the Astralab court champions (tools/astralab_court.py) back to astralab.win as updated .astrapack files.

Thomas asked (2026-12-05) for the 15 new champions "for astralab import" as well as in Realmsworn. Each of his three
packs gets a new version that keeps every original card exactly as he made it and adds the five new champions of that
pack: their three forms, champion spell, cards, tokens, keywords and pictures (webp, from art/cards).

Astralab has its own rules vocabulary (validated by astralab.win with zod), so every ability is translated:
  our trigger -> its trigger, our target -> its ref, our op -> its op, our condition -> its condition.
Our level-up counters become Astralab journal counts (or counters on the champion). A few of our engine words have no
Astralab twin; those cards get an Astralab-only rewrite (ASTRA_OVERRIDES) and their text says what Astralab does. Star
powers, relics and constellations have no Astralab equivalent and are not exported. Anything that can't be translated
stops the export (no silently dropped rules); the notes are written to <out>/export_report.txt.

Run:  python tools/export_astralab.py <folder with Thomas's original .astrapack files> <out folder>
      (the originals: reign_of_torment_v4, order_of_the_eternal_light_v2, the_final_revelation_v3_artwork)
"""
import copy
import io
import json
import os
import sys
import zipfile

from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

# Our pack -> Thomas's pack file, his card id prefix, the regions his cards use, the new version.
PACKS = {
    "astra_torment": {"file": "reign_of_torment_v4.astrapack", "prefix": "torment_", "regions": ["Noxus", "Shadow Isles"],
                      "version": "5", "out": "reign_of_torment_v5.astrapack"},
    "astra_elight": {"file": "order_of_the_eternal_light_v2.astrapack", "prefix": "elight_", "regions": ["Demacia", "Targon"],
                     "version": "3", "out": "order_of_the_eternal_light_v3.astrapack"},
    "astra_rev": {"file": "the_final_revelation_v3_artwork.astrapack", "prefix": "rev_", "regions": ["Targon", "Shurima"],
                  "version": "4", "out": "the_final_revelation_v4.astrapack"},
}
# Base keywords that exist in Astralab under the same id (Astralab shows its own names for them).
BUILTIN_KEYWORDS = {"tough", "lifesteal", "spellshield", "overwhelm", "fearsome", "challenger", "elusive", "barrier",
                    "quick_attack", "regeneration", "ephemeral", "stun", "vulnerable", "frostbite", "double_attack"}
KEYWORD_RENAME = {"immobile": "immovable"}

ALL_KINDS = ["unit", "spell", "landmark", "equipment"]


class Untranslatable(Exception):
    pass


def unit_filter(side, where=None, exclude_self=False, kinds=None):
    f = {"side": side, "kinds": kinds or ["unit"]}
    if exclude_self:
        f["excludeSelf"] = True
    if where:
        f["where"] = where
    return f


FOLLOWER = {"kind": "follower"}


class Exporter:
    def __init__(self, pack_id, cards, keywords):
        self.pid = pack_id
        self.pre = PACKS[pack_id]["prefix"]
        self.cards = cards          # our id -> card
        self.keywords = keywords    # our id -> keyword
        self.notes = []

    # ---------- ids ----------
    def cid(self, our_id):
        """Our card id -> Astralab card id (Thomas's originals keep theirs)."""
        local = our_id.split(":", 1)[1]
        if our_id not in self.cards:   # one of Thomas's cards, imported with its own id
            return local
        return self.pre + local

    def kid(self, our_id):
        if ":" not in our_id:
            if our_id in BUILTIN_KEYWORDS:
                return our_id
            if our_id in KEYWORD_RENAME:
                return KEYWORD_RENAME[our_id]
            raise Untranslatable("keyword " + our_id)
        local = our_id.split(":", 1)[1]
        if our_id in self.keywords:
            return self.pre + local
        return local   # one of Thomas's keywords

    # ---------- refs ----------
    def ref(self, target, eff=None):
        eff = eff or {}
        where = []
        if eff.get("without_keyword"):
            w = dict(self.keyword_where(eff["without_keyword"]))
            w["negate"] = True
            where.append(w)
        if eff.get("with_keyword"):
            where.append(self.keyword_where(eff["with_keyword"]))
        pick = lambda side, order, extra=None, excl=False: {
            "ref": "pick", "filter": unit_filter(side, (extra or []) + where, excl), "by": "attack", "order": order}
        table = {
            "enemy_nexus": lambda: {"ref": "nexus", "side": "enemy"},
            "own_nexus": lambda: {"ref": "nexus", "side": "ally"},
            "self": lambda: {"ref": "self"},
            "event_unit": lambda: {"ref": "eventSubject"},
            "chosen": lambda: {"ref": "target", "index": 0},
            "all_allies": lambda: {"ref": "all", "filter": unit_filter("ally", where)},
            "other_allies": lambda: {"ref": "all", "filter": unit_filter("ally", where, True)},
            "all_enemies": lambda: {"ref": "all", "filter": unit_filter("enemy", where)},
            "all_units": lambda: {"ref": "all", "filter": unit_filter("any", where)},
            "random_enemy": lambda: {"ref": "random", "filter": unit_filter("enemy", where)},
            "strongest_enemy": lambda: pick("enemy", "highest"),
            "weakest_enemy": lambda: pick("enemy", "lowest"),
            "strongest_ally": lambda: pick("ally", "highest"),
            "weakest_ally": lambda: pick("ally", "lowest"),
            "weakest_other_ally": lambda: pick("ally", "lowest", excl=True),
            "strongest_enemy_follower": lambda: pick("enemy", "highest", [FOLLOWER]),
            "weakest_enemy_follower": lambda: pick("enemy", "lowest", [FOLLOWER]),
            "stunned_enemies": lambda: {"ref": "all", "filter": unit_filter("enemy", [{"kind": "hasKeyword", "keyword": "stun"}] + where)},
        }
        if target not in table:
            raise Untranslatable("target " + target)
        return table[target]()

    def hand_ref(self, cards):
        if cards == "costliest_hand_unit":
            return {"ref": "pick", "filter": unit_filter("ally", [{"kind": "type", "types": ["unit"]}], kinds=["handCard"]),
                    "by": "cost", "order": "highest"}
        if cards == "hand_units":
            return {"ref": "all", "filter": unit_filter("ally", [{"kind": "type", "types": ["unit"]}], kinds=["handCard"])}
        if cards == "hand":
            return {"ref": "all", "filter": unit_filter("ally", kinds=["handCard"])}
        if cards == "newest_hand_card":
            return {"ref": "created"}   # always right after a create in our cards
        raise Untranslatable("hand cards " + cards)

    # ---------- values ----------
    def value(self, v):
        if isinstance(v, (int, float)):
            return int(v)
        if v.get("round"):
            return {"kind": "roundNumber"}
        if "stat" in v:
            return {"kind": "stat", "of": self.ref(v["of"]), "stat": {"power": "attack", "health": "health"}[v["stat"]]}
        if "div" in v:
            a, b = v["div"]
            return {"kind": "scale", "of": self.value(a), "divide": int(b), "round": "down"}
        if "count" in v:
            what = v["count"]
            if what == "hand":
                return {"kind": "count", "filter": unit_filter("ally", kinds=["handCard"])}
            if what == "enemies":
                return {"kind": "count", "filter": unit_filter("enemy")}
            if what == "enemy_hand":
                return {"kind": "count", "filter": unit_filter("enemy", kinds=["handCard"])}
        if "add" in v and len(v["add"]) == 2 and v["add"][1] == {"counter": "nexus_hits_round"}:
            return {"kind": "sum", "values": [self.value(v["add"][0]),
                                              {"kind": "journalCount", "entry": "nexusDamaged", "side": "ally", "period": "thisRound"}]}
        raise Untranslatable("value " + json.dumps(v))

    # ---------- conditions (ability level) ----------
    def condition(self, c):
        t = c["type"]
        if t == "compare":
            left, right = c["left"], c["right"]
            if left == {"count": "attack_token"}:
                return {"kind": "attackToken"} if (c["op"], right) == (">=", 1) else {"kind": "attackToken", "negate": True}
            if left == {"mul": [{"nexus": "own"}, 2]} and right == {"nexus_max": "own"}:
                return {"kind": "compare", "left": {"kind": "scale", "of": {"kind": "nexusHealth", "side": "ally"}, "multiply": 2},
                        "op": c["op"], "right": {"kind": "startingNexusHealth"}}
            if left == {"mod": [{"round": True}, 2]} and right == 0 and c["op"] == "==":
                # even round: floor(round / 2) == ceil(round / 2)
                return {"kind": "compare", "left": {"kind": "scale", "of": {"kind": "roundNumber"}, "divide": 2, "round": "down"},
                        "op": "==", "right": {"kind": "scale", "of": {"kind": "roundNumber"}, "divide": 2, "round": "up"}}
            return {"kind": "compare", "left": self.value(left), "op": c["op"], "right": self.value(right)}
        if t == "round_at_least":
            return {"kind": "compare", "left": {"kind": "roundNumber"}, "op": ">=", "right": int(c["value"])}
        if t == "event_unit_has_keyword":
            return {"kind": "matches", "of": {"ref": "eventSubject"}, "where": [self.keyword_where(c["keyword"])]}
        if t == "event_unit_is_ally":
            return {"kind": "matches", "of": {"ref": "eventSubject"}, "where": [{"kind": "side", "side": "ally"}]}
        if t == "not":
            inner = self.condition(c["condition"])
            if inner["kind"] == "matches" and len(inner["where"]) == 1:
                w = dict(inner["where"][0])
                if w["kind"] == "side":
                    w["side"] = "enemy"
                else:
                    w["negate"] = not w.get("negate", False)
                return {"kind": "matches", "of": inner["of"], "where": [w]}
            if inner["kind"] == "compare":
                flip = {"<=": ">", "<": ">=", ">=": "<", ">": "<=", "==": "!=", "!=": "=="}
                return dict(inner, op=flip[inner["op"]])
        raise Untranslatable("condition " + json.dumps(c))

    def keyword_where(self, kw):
        if kw == "astra_torment:puppet":
            return {"kind": "taken"}
        return {"kind": "hasKeyword", "keyword": self.kid(kw)}

    # ---------- effects ----------
    def effects(self, effs, ctx=None):
        out = []
        for e in effs:
            out += self.effect(e, ctx or {})
        return out

    def effect(self, e, ctx):
        op = e["op"]
        res = None
        if op == "add_counter":
            return []   # level-up counters are journal counts in Astralab (see LEVEL_UPS)
        if op == "damage":
            res = {"op": "dealDamage", "amount": self.value(e["amount"]), "to": self.ref(e["target"], e)}
        elif op == "heal":
            res = {"op": "heal", "amount": self.value(e["amount"]), "to": self.ref(e["target"], e)}
        elif op == "drain":
            res = {"op": "drain", "amount": self.value(e["amount"]), "to": self.ref(e["target"], e)}
        elif op == "buff":
            res = {"op": "buffStats", "attack": self.value(e.get("power", 0)), "health": self.value(e.get("health", 0)),
                   "to": self.ref(e["target"], e), "duration": "thisRound" if e.get("duration") == "round" else "permanent"}
        elif op == "buff_hand":
            res = {"op": "grow", "attack": self.value(e.get("power", 0)), "health": self.value(e.get("health", 0)),
                   "to": self.hand_ref(e["cards"])}
        elif op == "draw":
            res = {"op": "drawCards", "count": self.value(e.get("amount", 1))}
            if e.get("side") == "enemy":
                res["player"] = "enemy"
        elif op == "grant_keyword":
            if e["keyword"] == "astra_rev:upturned":
                return []   # Astralab: the swap itself lasts until Round End (see invert())
            res = {"op": "grantKeyword", "keyword": self.kid(e["keyword"]), "to": self.ref(e["target"], e),
                   "duration": "thisRound" if e.get("duration") == "round" else "permanent"}
        elif op == "stun":
            res = {"op": "grantKeyword", "keyword": "stun", "to": self.ref(e["target"], e), "duration": "thisRound"}
        elif op == "discard" and e.get("side") == "enemy":
            res = {"op": "discard", "to": {"ref": "random", "filter": unit_filter("enemy", kinds=["handCard"]),
                                           "count": int(e.get("amount", 1))}}
        elif op == "discard" and e.get("amount") == {"count": "hand"}:
            res = {"op": "discard", "to": {"ref": "all", "filter": unit_filter("ally", kinds=["handCard"])}}
        elif op == "steal_unit" and e.get("until") == "round_end":
            res = {"op": "attract", "to": self.ref(e["target"], e)}
        elif op == "shuffle_into_deck" and e.get("side") == "enemy":
            res = {"op": "plant", "card": self.cid(e["card"]), "count": self.value(e.get("count", 1)), "player": "enemy"}
            if e.get("within"):
                res["within"] = {"end": "top", "count": int(e["within"])}
        elif op == "swap_stats":
            return self.invert(self.ref(e["target"], e), ctx)
        elif op == "execute":
            kill = {"op": "destroy", "to": {"ref": "all", "filter": unit_filter(
                "enemy", [{"kind": "stat", "stat": "health", "op": "<=", "value": int(e["amount"])}])}}
            out = [kill]
            for pk in e.get("per_kill", []):
                follow = self.effect(pk, ctx)
                for f in follow:
                    for key in ("amount", "attack"):
                        if f.get(key) == 1:
                            f[key] = {"kind": "refCount", "of": {"ref": "affected", "effect": 0}}
                out += follow
            return out
        elif op == "reduce_cost":
            res = {"op": "changeCost", "to": self.hand_ref(e["cards"]), "delta": -int(e["amount"]), "duration": "permanent"}
        elif op == "transform":
            res = {"op": "transform", "to": self.ref(e["target"], e), "into": self.cid(e["card"])}
        elif op == "rally":
            res = {"op": "gainAttackToken"}
        elif op == "create":
            res = {"op": "createCard", "card": self.cid(e["card"]), "to": "hand"}
        elif op == "kill":
            res = {"op": "destroy", "to": self.ref(e["target"], e)}
        if res is None:
            raise Untranslatable("effect " + json.dumps(e))
        if e.get("conditions"):
            conds = [self.condition(c) for c in e["conditions"]]
            res["if"] = conds[0] if len(conds) == 1 else {"kind": "all", "of": conds}
        return [res]

    def invert(self, to, ctx):
        """Swap Power and Health. Astralab sets each unit's stats from its own (targetStat); ours folds buffs in the
        same way. Units with Invert swap back at Round End and grow +1|+1 (our Upturned keyword)."""
        swap = {"op": "setStats", "to": to, "attack": {"kind": "targetStat", "stat": "health"},
                "health": {"kind": "targetStat", "stat": "attack"}}
        if ctx.get("until_round_end"):
            swap["duration"] = "thisRound"
            return [swap, {"op": "delayed", "at": "roundEnd", "effects": [
                {"op": "buffStats", "attack": 1, "health": 1, "to": to, "duration": "permanent"}]}]
        return [swap]

    # ---------- abilities ----------
    TRIGGERS = {
        "round_start": {"on": "roundStart"}, "round_end": {"on": "roundEnd"}, "on_summon": {"on": "summon"},
        "on_attack": {"on": "attack"}, "on_death": {"on": "destroyed"},
        "ally_attacks": {"on": "attack", "subject": unit_filter("ally")},
        "ally_dies": {"on": "destroyed", "subject": unit_filter("ally")},
        "enemy_dies": {"on": "destroyed", "subject": unit_filter("enemy")},
        "ally_summoned": {"on": "summon", "subject": unit_filter("ally")},
        "enemy_discards": {"on": "discard", "subject": unit_filter("enemy", kinds=ALL_KINDS)},
        "hex_bursts": {"on": "trappedDrawn", "side": "enemy"},
        "nexus_damaged": {"on": "nexusDamaged", "side": "ally"},
        "nexus_overheals": {"on": "nexusOverhealed", "side": "ally"},
        "on_barrier_break": {"on": "damageNegated", "keyword": "barrier"},
        "ally_barrier_breaks": {"on": "damageNegated", "keyword": "barrier", "subject": unit_filter("ally")},
    }

    RADIANCE_LEFT = {"sub": [{"counter": "nexus_overhealed"}, {"counter": "radiance_spent"}]}

    def radiance(self, a):
        """Our Radiance counts total overheal minus what bursts spent; Astralab keeps a Radiance counter on the unit."""
        at = int(a["conditions"][0]["right"])
        dmg = next(e["amount"] for e in a["effects"] if e["op"] == "damage")
        full = {"kind": "compare", "left": {"kind": "counter", "of": {"ref": "self"}, "counter": "radiance"}, "op": ">=", "right": at}
        return {"kind": "triggered", "trigger": {"on": "nexusOverhealed", "side": "ally"}, "effects": [
            {"op": "addCounter", "to": {"ref": "self"}, "counter": "radiance", "amount": {"kind": "eventAmount"}},
            {"op": "dealDamage", "amount": int(dmg), "to": {"ref": "all", "filter": unit_filter("enemy")}, "if": full},
            {"op": "addCounter", "to": {"ref": "self"}, "counter": "radiance", "amount": -at, "if": full}]}

    def ability(self, a, ctx=None):
        trig = a["trigger"]
        if trig == "nexus_overheals" and a.get("conditions") and a["conditions"][0].get("left") == self.RADIANCE_LEFT:
            return self.radiance(a)
        if trig not in self.TRIGGERS:
            raise Untranslatable("trigger " + trig)
        trigger = copy.deepcopy(self.TRIGGERS[trig])
        conds = []
        for c in a.get("conditions", []):
            if c["type"] == "event_is_other" and "subject" in trigger:
                trigger["subject"]["excludeSelf"] = True
                continue
            conds.append(self.condition(c))
        out = {"kind": "triggered", "trigger": trigger}
        restriction = a.get("restriction", {})
        if restriction.get("per_round") == 1:
            out["oncePerRound"] = True
        elif restriction.get("per_round"):
            # "N times a round": the journal already holds this event when the ability checks it
            entry = {"nexus_damaged": ("nexusDamaged", "ally"), "enemy_discards": ("discarded", "enemy")}.get(trig)
            if entry is None:
                raise Untranslatable("restriction on " + trig)
            conds.append({"kind": "compare", "left": {"kind": "journalCount", "entry": entry[0], "side": entry[1],
                                                       "period": "thisRound"}, "op": "<=", "right": int(restriction["per_round"])})
        if conds:
            out["conditions"] = conds
        effs = self.effects(a["effects"], ctx)
        if not effs:
            return None
        out["effects"] = effs
        return out

    def abilities(self, items, ctx=None):
        return [x for x in (self.ability(a, ctx) for a in items) if x is not None]


# ---------- level-ups: our counters -> Astralab journal counts ----------
def jc(entry, side, n, **more):
    left = {"kind": "journalCount", "entry": entry, "side": side}
    left.update(more)
    return {"kind": "compare", "left": left, "op": ">=", "right": n}


def own_counter(name, n):
    return {"kind": "compare", "left": {"kind": "counter", "of": {"ref": "self"}, "counter": name}, "op": ">=", "right": n}


def played_any(cards, keyword, n):
    return jc("played", "ally", n, where=[{"kind": "anyOf", "of": [{"kind": "hasKeyword", "keyword": keyword},
                                                                   {"kind": "card", "cards": cards}]}])


LEVEL_UPS = {   # champion key -> ((condition 1, text 1), (condition 2, text 2)); filled in by level_ups(ex)
}


def level_ups(ex, key):
    p = ex.pre
    table = {
        "sorrowyn": ((jc("discarded", "enemy", 4), "Your opponent has discarded 4 cards."),
                     (jc("discarded", "enemy", 12), "Your opponent has discarded 12 cards.")),
        "casimir": ((jc("struck", "ally", 3, taken=True), "Units you've taken have struck 3 times."),
                    (jc("struck", "ally", 8, taken=True), "Units you've taken have struck 8 times.")),
        "ysgarde": ((jc("nexusDamaged", "ally", 6), "Your Nexus has been damaged 6 times."),
                    (jc("nexusDamaged", "ally", 15), "Your Nexus has been damaged 15 times.")),
        "grizelda": ((jc("trappedDrawn", "enemy", 3), "Your opponent has drawn 3 Hexes."),
                     (jc("trappedDrawn", "enemy", 9), "Your opponent has drawn 9 Hexes.")),
        "brask": ((jc("slain", "ally", 4), "You've slain 4 enemy units."),
                  (jc("slain", "ally", 10), "You've slain 10 enemy units.")),
        "celestine": ((jc("summoned", "ally", 4, where=[{"kind": "hasKeyword", "keyword": p + "anoint"}]),
                       "You've summoned 4 units with Anoint."),
                      (jc("summoned", "ally", 9, where=[{"kind": "hasKeyword", "keyword": p + "anoint"}]),
                       "You've summoned 9 units with Anoint.")),
        "aldwin": ((jc("survivedDamage", "ally", 5), "Your allies have survived damage 5 times."),
                   (jc("survivedDamage", "ally", 12), "Your allies have survived damage 12 times.")),
        "mirabel": ((own_counter("vow", 3), "I've kept my Vow 3 times."),
                    (own_counter("vow", 8), "I've kept my Vow 8 times.")),
        "seraphine": ((jc("nexusHealed", "ally", 6), "You've healed your Nexus 6 times."),
                      (jc("nexusHealed", "ally", 15), "You've healed your Nexus 15 times.")),
        "halvard": ((jc("attacked", "ally", 5, where=[{"kind": "hasKeyword", "keyword": p + "valor"}]),
                     "Allies with Valor have attacked 5 times."),
                    (jc("attacked", "ally", 12, where=[{"kind": "hasKeyword", "keyword": p + "valor"}]),
                     "Allies with Valor have attacked 12 times.")),
        "ilyth": ((jc("grown", "ally", 8), "Your cards have grown 8 times."),
                  (jc("grown", "ally", 20), "Your cards have grown 20 times.")),
        "azrakel": ((played_any([p + "grey_rain", p + "last_judgement"], p + "petrify", 4),
                     "You've played 4 cards that make Ash Statues."),
                    (played_any([p + "grey_rain", p + "last_judgement"], p + "petrify", 9),
                     "You've played 9 cards that make Ash Statues.")),
        "vaeth": (({"kind": "compare", "left": {"kind": "roundNumber"}, "op": ">=", "right": 6}, "It's round 6 or later."),
                  ({"kind": "compare", "left": {"kind": "roundNumber"}, "op": ">=", "right": 9}, "It's round 9 or later.")),
        "thessilune": ((played_any([p + "topple", p + "turnabout", p + "turn_the_sky"], p + "invert", 4),
                        "You've played 4 cards that swap Power and Health."),
                       (played_any([p + "topple", p + "turnabout", p + "turn_the_sky"], p + "invert", 10),
                        "You've played 10 cards that swap Power and Health.")),
        "morvath": ((jc("destroyed", "any", 6, where=[{"kind": "hasKeyword", "keyword": p + "endure", "negate": True}]),
                     "6 units without Endure have died."),
                    (jc("destroyed", "any", 15, where=[{"kind": "hasKeyword", "keyword": p + "endure", "negate": True}]),
                     "15 units without Endure have died.")),
    }
    return table[key]


# Cards whose Realmsworn rules use words Astralab doesn't have: Astralab-only text and abilities.
def overrides(ex):
    p = ex.pre
    def casimir_3(c):
        """Astralab has no 'when you take a unit' trigger: the +2|+0 rides on the Round Start take itself."""
        out = ex.abilities([a for a in c["abilities"] if a["trigger"] != "you_steal"])
        for a in out:
            for i, e in enumerate(list(a["effects"])):
                if e["op"] == "attract":
                    a["effects"].append({"op": "buffStats", "attack": 2, "health": 0, "to": {"ref": "affected", "effect": i},
                                         "duration": "thisRound"})
        return out, None

    swap_cards = [p + "topple", p + "turnabout", p + "turn_the_sky"]

    def thessilune_form(c, dmg):
        """Astralab has no 'stats swapped' trigger: playing one of the swap cards deals the damage instead."""
        out = ex.abilities([a for a in c["abilities"] if a["trigger"] != "you_invert"])
        out.append({"kind": "triggered",
                    "trigger": {"on": "play", "subject": unit_filter("ally", where=[{"kind": "card", "cards": swap_cards}],
                                                                     kinds=ALL_KINDS)},
                    "effects": [{"op": "dealDamage", "amount": dmg, "to": {"ref": "random", "filter": unit_filter("enemy")}}]})
        text = c["text"].replace("When you swap an enemy's Power and Health, deal %d to it." % dmg,
                                 "When you play Topple, Turnabout or Turn the Sky, deal %d to a random enemy." % dmg)
        return out, text

    vow_count = {"op": "addCounter", "to": {"ref": "self"}, "counter": "vow", "amount": 1}
    return {
        "keyword:radiance": {"description": "When you heal your Nexus past full, I store that much Radiance. At 5 I burst: "
                                            "deal 2 to all enemies."},
        "keyword:vow": {"abilities": [{"kind": "triggered", "trigger": {"on": "roundStart"},
                                       "conditions": [ex.condition({"type": "compare", "left": {"count": "hand"}, "op": "<=", "right": 2})],
                                       "effects": [{"op": "buffStats", "attack": 1, "health": 1, "to": {"ref": "self"},
                                                    "duration": "permanent"}, vow_count]}]},
        "keyword:gestate": {"abilities": [{"kind": "triggered", "trigger": {"on": "roundStart"}, "zone": "hand",
                                           "effects": [{"op": "grow", "attack": 1, "health": 1, "to": {"ref": "self"}}]}]},
        "keyword:hexcraft": {"description": "When summoned: Plant 2 Hexes among the top 6 cards of your opponent's deck. When "
                                            "they draw a card holding a Hex, it deals 2 to their Nexus and 1 to a random unit of theirs."},
        "card:hex": {"type": "trap", "text": "Deal 2 to your Nexus and 1 to a random unit of yours.",
                     "resolve": {"effects": [{"op": "dealDamage", "amount": 2, "to": {"ref": "nexus", "side": "ally"}},
                                             {"op": "dealDamage", "amount": 1, "to": {"ref": "random", "filter": unit_filter("ally")}}]}},
        "card:seraphine_2": {"text": "Round Start: Heal your Nexus 2. When you heal your Nexus past full, I store that much "
                                     "Radiance; at 4 I burst: deal 2 to all enemies."},
        "card:seraphine_3": {"text": "Round Start: Heal your Nexus 2. When you heal your Nexus past full, I store that much "
                                     "Radiance; at 4 I burst: deal 3 to all enemies."},
        "keyword:invert": {"abilities": [{"kind": "triggered", "trigger": {"on": "roundStart"}, "conditions": [{"kind": "attackToken"}],
                                          "effects": ex.invert({"ref": "self"}, {"until_round_end": True})}],
                           "description": "Round Start: If you have the attack token, swap my Power and Health until Round End. "
                                          "Then I get +1|+1."},
        "card:casimir_3": casimir_3,
        "card:thessilune_2": lambda c: thessilune_form(c, 1),
        "card:thessilune_3": lambda c: thessilune_form(c, 2),
        "keyword:upturned": None,   # not needed in Astralab: the swap lasts until Round End by itself
        "keyword:puppet": None,     # Astralab marks borrowed units itself ("taken")
    }


# ---------- building one pack ----------
def load_ours(pid):
    d = os.path.join(ROOT, "content", "packs", pid)
    cards = {c["id"]: c for c in json.load(open(os.path.join(d, "cards", "court.json")))["cards"]}
    keywords = {k["id"]: k for k in json.load(open(os.path.join(d, "keywords", "court.json")))["keywords"]}
    champs = json.load(open(os.path.join(d, "champions", "court.json")))["champions"]
    decks = {x["id"]: x for x in json.load(open(os.path.join(d, "decks", "court.json")))["decks"]}
    return cards, keywords, champs, decks


def picture(pid, our_id, width=704):
    path = os.path.join(ROOT, "art", "cards", our_id.replace(":", "--") + ".jpg")
    im = Image.open(path).convert("RGB")
    if im.width > width:
        im = im.resize((width, round(im.height * width / im.width)), Image.LANCZOS)
    buf = io.BytesIO()
    im.save(buf, "WEBP", quality=80, method=6)
    return buf.getvalue()


def export_card(ex, ov, cid, c, cards, champs, forms, spell_of, regions, set_name, images, pid):
    local = cid.split(":", 1)[1]
    o = ov.get("card:" + local, {})
    aid = ex.cid(cid)
    card = {"id": aid, "name": c["name"], "type": c["type"], "cost": int(c["cost"]), "regions": regions, "subtypes": [],
            "collectible": not c.get("token", False), "set": set_name,
            "keywords": [ex.kid(k) for k in c.get("keywords", []) if ov.get("keyword:" + k.split(":")[-1], {}) is not None]}
    if not c.get("token"):
        card["rarity"] = "champion" if c.get("champion") else "rare"
    text = c.get("text", "")
    if c["type"] == "unit":
        card["attack"], card["health"] = int(c["power"]), int(c["health"])
    if c["type"] == "landmark":
        card["countdown"] = None
    if c["type"] == "spell" and not c.get("hex"):
        card["speed"] = c.get("speed", "slow")
        resolve = {"effects": ex.effects(c.get("effects", []))}
        tgt = c.get("target")
        if tgt:
            side = {"enemy_unit": "enemy", "ally_unit": "ally", "any_unit": "any"}[tgt]
            resolve["targets"] = [{"filter": unit_filter(side)}]
        card["resolve"] = resolve
    elif c.get("abilities"):
        if callable(o):
            card["abilities"], text_fix = o(c)
            o = {"text": text_fix} if text_fix else {}
        else:
            card["abilities"] = ex.abilities(c["abilities"])
    if cid in forms:
        key, n = forms[cid]
        ups = level_ups(ex, key)
        base_card = [ch for ch in champs if ch["card"].split(":", 1)[1] == key][0]["card"]
        card["champion"] = {"spell": ex.cid(spell_of[base_card])}
        if n < 3:
            cond, ltext = ups[n - 1]
            card["champion"]["levelUp"] = {"conditions": [cond], "into": ex.cid("%s_%d" % (base_card, n + 1)), "text": ltext}
        # our text ends with "Level up: ..."; Astralab shows the level-up from its own field
        text = text.split("Level up:")[0].strip()
        if n < 3:
            text = (text + " Level up: " + ltext).strip()
    if isinstance(o, dict):
        for k2, v in o.items():
            card[k2] = v
        if "text" in o:
            text = o["text"] if cid not in forms else o["text"]
    if card["type"] == "trap":
        card.pop("rarity", None)
        card["cost"] = None
        card["collectible"] = False
    card["text"] = text
    card["art"] = {"image": "lorpro-image:" + aid, "x": 0, "y": 0, "zoom": 1}
    if card["type"] == "unit":
        card["art"]["board"] = {"x": 0, "y": 0, "zoom": 1}
    images["images/" + aid] = picture(pid, cid)
    return card


def export_pack(pid, src_dir, out_dir, report):
    info = PACKS[pid]
    with zipfile.ZipFile(os.path.join(src_dir, info["file"])) as z:
        files = {n: z.read(n) for n in z.namelist()}
    meta = json.loads(files["pack.json"])
    content = json.loads(files["content.json"])
    set_name = next(i["id"] for i in content["items"] if i["kind"] == "set")
    cards, keywords, champs, decks = load_ours(pid)
    ex = Exporter(pid, cards, keywords)
    ov = overrides(ex)
    regions = info["regions"]
    new_items, new_cards, images = [], [], {}

    for kid, k in keywords.items():
        local = kid.split(":", 1)[1]
        o = ov.get("keyword:" + local, {})
        if o is None:
            continue
        abil = o.get("abilities") if "abilities" in o else ex.abilities(k["abilities"])
        new_items.append({"kind": "keyword", "id": ex.kid(kid), "name": k["name"],
                          "description": o.get("description", k["text"]), "abilities": abil})

    spell_of = {c["champion_spell_of"]: cid for cid, c in cards.items() if c.get("champion_spell_of")}
    forms = {}
    for ch in champs:
        key = ch["card"].split(":", 1)[1]
        forms[ch["card"]] = (key, 1)
        forms["%s_2" % ch["card"]] = (key, 2)
        forms["%s_3" % ch["card"]] = (key, 3)

    problems = []
    for cid, c in cards.items():
        try:
            new_cards.append(export_card(ex, ov, cid, c, cards, champs, forms, spell_of, regions, set_name, images, pid))
        except Untranslatable as err:
            problems.append("%s: %s" % (cid, err))
    if problems:
        raise Untranslatable("\n".join(problems))


    taken = {c["id"] for c in content["cards"]}
    clash = [c["id"] for c in new_cards if c["id"] in taken]
    assert not clash, clash
    content["cards"] += new_cards
    content["items"] += new_items
    # ready-made decks: they show up in Astralab's deckbuilder and Simulation lists
    content["decks"] = [d for d in content.get("decks", []) if not d.get("id", "").startswith(info["prefix"] + "court_")]
    for ch in champs:
        deck = decks[ch["starter_deck"]]
        key = ch["card"].split(":", 1)[1]
        content["decks"].append({"id": info["prefix"] + "court_" + key, "name": cards[ch["card"]]["name"],
                                 "cards": {ex.cid(cid): int(n) for cid, n in deck["cards"].items()}, "format": "standard"})
    meta["version"] = info["version"]
    meta["description"] = (meta.get("description", "") + " V%s adds five new champions with their own decks: %s." % (
        info["version"], ", ".join(cards[ch["card"]]["name"] for ch in champs))).strip()
    meta["credits"] = (meta.get("credits", "") + " New champions (V%s): original designs and AI-generated artwork." % info["version"]).strip()

    os.makedirs(out_dir, exist_ok=True)
    out = os.path.join(out_dir, info["out"])
    with zipfile.ZipFile(out, "w", zipfile.ZIP_DEFLATED) as z:
        z.writestr("pack.json", json.dumps(meta, indent=2, ensure_ascii=False))
        z.writestr("content.json", json.dumps(content, indent=2, ensure_ascii=False))
        for name, data in files.items():
            if name.startswith("images/"):
                z.writestr(name, data)
        for name, data in images.items():
            z.writestr(name, data)

    # deck lists (Astralab decks are built in its deckbuilder; these are the lists to build)
    orig_names = {c["id"]: c["name"] for c in content["cards"]}
    lines = []
    for ch in champs:
        deck = decks[ch["starter_deck"]]
        lines.append("%s - %s (40 cards)" % (cards[ch["card"]]["name"], meta["name"]))
        for card_id, n in deck["cards"].items():
            name = cards[card_id]["name"] if card_id in cards else orig_names.get(ex.cid(card_id), card_id)
            lines.append("  %dx %s [%s]" % (n, name, ex.cid(card_id)))
        lines.append("")
    deck_file = os.path.join(out_dir, info["out"].replace(".astrapack", "_decks.txt"))
    open(deck_file, "w", encoding="utf-8").write("\n".join(lines))
    report.append("%s: %d new cards, %d keywords -> %s" % (meta["name"], len(new_cards), len(new_items), out))
    return out


def main():
    if len(sys.argv) < 3:
        print(__doc__)
        sys.exit(1)
    src, out = sys.argv[1], sys.argv[2]
    report = []
    failed = []
    for pid in PACKS:
        try:
            export_pack(pid, src, out, report)
        except Untranslatable as err:
            failed.append(str(err))
    if failed:
        print("Untranslatable:\n" + "\n".join(failed))
        sys.exit(2)
    open(os.path.join(out, "export_report.txt"), "w").write("\n".join(report) + "\n")
    print("\n".join(report))


if __name__ == "__main__":
    main()
