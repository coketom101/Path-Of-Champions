"""Star power audit: finds champions whose six main stars repeat themselves.

Thomas (2026-12-05, playing Takumi Seno): his 6-star only made another Training Frame, which his 1- and 3-stars (and
his own levelled card) already make, so his hand filled with copies of one card. Every star should feel unique and
powerful. This tool reads every pack's constellations and star powers and reports, per champion:

  ERRORS (CI fails, tests/test_star_audit.py):
    same_card    two stars create the same card in hand (a 3-star that replaces the 1-star is the one exception:
                 the 1-star goes away when the 3-star is taken)
    hand_clog    a star creates a card in hand every round that the champion's own cards already create
    padding      a 4-star or 6-star that only pre-counts a counter at Game Start ("you've already done X once")
    weak_capstone a 6-star that is one small tick (+1|+1 to one unit, deal 1, heal 1, one token, one card...)
  WARNINGS (listed, not fatal):
    same_summon  two stars summon the same token (fine for swarm champions whose plan is that token)
    same_effect  two stars share a trigger and an effect kind with nothing else in them (often a bigger number of
                 the same thing)

Rules for new champions (also in CLAUDE.md): no two stars hand you the same card; never give a card every round that
the champion already makes; 4-stars change how a mechanic works; the 6-star is a capstone (big keywords, new rules,
win conditions, silly interactions), not a stat tick.

    python tools/star_audit.py            # report every champion, exit 1 on errors
    python tools/star_audit.py --champion takumi
    python tools/star_audit.py --warnings # also list warnings
"""
import glob
import json
import os
import sys

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
CONTENT = os.path.join(ROOT, "content")

# Deliberate exceptions: (champion id, rule) -> reason.
ALLOW = {
}

SMALL_OPS = {"buff", "damage", "heal", "drain", "create", "summon", "grant_keyword", "draw", "foresee",
             "advance_countdown", "reduce_cost", "add_stacks", "frostbite", "gain_spell_mana", "refill_mana"}
SINGLE_TARGETS = {"strongest_ally", "weakest_ally", "strongest_enemy", "weakest_enemy", "random_ally", "random_enemy",
                  "event_unit", "self", "own_nexus", "enemy_nexus", "summoned", "strongest_other_ally",
                  "weakest_other_ally", None}


def _files(pack, kind):
    out = []
    if os.path.exists(os.path.join(pack, kind + ".json")):
        out.append(os.path.join(pack, kind + ".json"))
    out += sorted(glob.glob(os.path.join(pack, kind, "*.json")))
    return out


def load(kind, content=CONTENT):
    out = {}
    packs = [os.path.join(content, "base")] + sorted(glob.glob(os.path.join(content, "packs", "*")))
    for pack in packs:
        for f in _files(pack, kind):
            with open(f, encoding="utf-8") as fh:
                for e in json.load(fh).get(kind, []):
                    out[e["id"]] = e
    return out


def effects_of(effects):
    """Every effect in a list, nested ones (sequence, repeat, choose_random, gambit, duel...) included."""
    for e in effects or []:
        if not isinstance(e, dict):
            continue
        yield e
        for key in ("effects", "pay", "on_win"):
            if isinstance(e.get(key), list):
                yield from effects_of(e[key])
        for opt in e.get("options", []) or []:
            if isinstance(opt, list):
                yield from effects_of(opt)
            elif isinstance(opt, dict):
                yield from effects_of(opt.get("effects", [opt]))


def _num(v):
    return v if isinstance(v, (int, float)) else 99


def is_small(power):
    """One ability with one modest effect on (at most) one thing."""
    abilities = power.get("abilities", [])
    if len(abilities) != 1:
        return False
    effs = list(effects_of(abilities[0].get("effects", [])))
    if len(effs) != 1:
        return False
    e = effs[0]
    op = e.get("op")
    if op not in SMALL_OPS or e.get("target") not in SINGLE_TARGETS:
        return False
    broad = abilities[0].get("trigger", "").startswith("ally_") and e.get("target") == "event_unit"
    if op == "grant_keyword" and broad:
        return False      # "When you summon an ally, grant it X" gives the whole team X
    if op == "buff":
        return _num(e.get("power", 0)) + _num(e.get("health", 0)) <= 3
    if op in ("damage", "heal", "drain", "draw", "foresee", "advance_countdown", "add_stacks", "reduce_cost",
              "gain_spell_mana", "refill_mana"):
        return _num(e.get("amount", 1)) <= 2
    if op in ("create", "summon"):
        return _num(e.get("count", 1)) <= 1
    return True


def is_padding(power):
    """Game Start: "you've already done X N times" (a head start on a counter), nothing else. Counters used as rule
    flags by the engine (Peregrine's Talisman rules...) say what they do instead of "already"."""
    abilities = power.get("abilities", [])
    if not abilities or "already" not in power.get("text", "").lower():
        return False
    for a in abilities:
        if a.get("trigger") != "game_start":
            return False
        for e in effects_of(a.get("effects", [])):
            if e.get("op") != "add_counter":
                return False
    return True


def form_ids(cards, base_card):
    return [c for c in cards if c == base_card or c.startswith(base_card + "_")]


def audit(content=CONTENT, only=None):
    powers, consts, champs, cards = load("powers", content), load("constellations", content), load("champions", content), \
        load("cards", content)
    report = {}
    for const in consts.values():
        if const.get("default") is False:
            continue
        champ = const.get("champion", "")
        if only and only not in champ:
            continue
        stars = {}
        for n in const.get("nodes", []):
            if n.get("kind") == "star":
                stars[n["id"]] = n
        replaces = {(n["id"], n["replaces"]) for n in stars.values() if n.get("replaces")}
        replaces |= {(b, a) for a, b in replaces}
        info = []      # (node id, star, power)
        for nid, n in stars.items():
            for pid in n.get("effect", {}).get("powers", []):
                if pid in powers:
                    info.append((nid, n.get("star", 0), powers[pid]))
        errors, warnings = [], []
        # Cards the champion's own forms create.
        base_card = champs.get(champ, {}).get("card", "")
        own_creates = set()
        for fid in form_ids(cards, base_card) if base_card else []:
            for a in cards[fid].get("abilities", []):
                for e in effects_of(a.get("effects", [])):
                    if e.get("op") == "create":
                        own_creates.add(e.get("card"))
        made = {}        # card -> [(node, star, op)]
        sigs = {}        # (trigger, op) -> [(node, star)]
        for nid, star, pw in info:
            for a in pw.get("abilities", []):
                effs = list(effects_of(a.get("effects", [])))
                for e in effs:
                    op = e.get("op")
                    if op in ("create", "summon") and e.get("card"):
                        made.setdefault((op, e["card"]), []).append((nid, star))
                        if op == "create" and a.get("trigger") in ("round_start", "round_end") and e["card"] in own_creates:
                            errors.append(("hand_clog", "%d-star %s creates %s every round, which %s already makes" % (
                                star, pw["id"], e["card"], base_card)))
                if len(effs) == 1:
                    sigs.setdefault((a.get("trigger"), effs[0].get("op"), effs[0].get("target")), []).append((nid, star))
            if star in (4, 6) and is_padding(pw):
                errors.append(("padding", "%d-star %s only pre-counts a counter at Game Start" % (star, pw["id"])))
            if star == 6 and is_small(pw):
                errors.append(("weak_capstone", "6-star %s is one small effect: %s" % (pw["id"], pw.get("text", ""))))
        for (op, card), where in made.items():
            nodes = sorted(set(where))
            pairs = [(a, b) for i, a in enumerate(nodes) for b in nodes[i + 1:] if (a[0], b[0]) not in replaces and a[0] != b[0]]
            if pairs:
                stars_txt = ", ".join("%d-star" % s for s in sorted({x[1] for p in pairs for x in p}))
                if op == "create":
                    errors.append(("same_card", "%s all create %s in hand" % (stars_txt, card)))
                else:
                    warnings.append(("same_summon", "%s all summon %s" % (stars_txt, card)))
        for (trig, op, tgt), where in sigs.items():
            nodes = sorted(set(where))
            pairs = [(a, b) for i, a in enumerate(nodes) for b in nodes[i + 1:] if (a[0], b[0]) not in replaces and a[0] != b[0]]
            if pairs and op not in ("gain_gem",):
                warnings.append(("same_effect", "%s: %s %s on %s" % (
                    ", ".join("%d-star" % s for s in sorted({x[1] for p in pairs for x in p})), trig, op, tgt)))
        errors = [e for e in errors if (champ, e[0]) not in ALLOW]
        if errors or warnings:
            report[champ] = {"errors": errors, "warnings": warnings}
    return report


def main(argv):
    only = None
    if "--champion" in argv:
        only = argv[argv.index("--champion") + 1]
    show_warnings = "--warnings" in argv
    report = audit(only=only)
    n_err = 0
    for champ in sorted(report):
        r = report[champ]
        if not r["errors"] and not show_warnings:
            continue
        print(champ)
        for kind, text in r["errors"]:
            n_err += 1
            print("  ERROR %-13s %s" % (kind, text))
        if show_warnings:
            for kind, text in r["warnings"]:
                print("  warn  %-13s %s" % (kind, text))
    print("%d star power errors in %d champions" % (n_err, sum(1 for r in report.values() if r["errors"])))
    return 1 if n_err else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
