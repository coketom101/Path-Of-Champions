#!/usr/bin/env python3
"""Card power pass (2026-12-05): lifts every player card that sits under the power curve (tools/card_curve.py) and
trims enemy-only cards that sit over it. Thomas asked for player cards that are consistently "high and strong", and
for enemy cards to be a little weaker.

Player cards under PLAYER_FLOOR x curve are raised until they reach TARGET x curve:
  units and equipment   +1 Health / +1 Power in turn (the lower one first), at most +3 stats; then cost -1
  spells and landmarks  their numbers +1 (damage, heal, drain, Forge, stat buffs, debuffs, stacks, Foresee; text
                        rewritten with them); a countdown landmark counts down 1 faster; then cost -1; then
                        numbers +1 and cost -1 once more while still under the floor
A card whose text can't be matched to its numbers gets the cost cut instead, so text and rules never disagree.
Enemy-only cards over ENEMY_CEILING x curve lose numbers or gain cost the same way, down to the ceiling.
Enemy deck lists written into adventures/encounters/modes/stops that average over ENEMY_DECK_MAX (0.95 x the champions'
starting decks when it was set) swap copies of their strongest cards for more copies of their weakest ones (re-run this script
after tools/adventures_batch3.py rewrites its enemy decks).
Champion cards, levelled forms and tokens are not touched (balance them with sims).

Idempotent: changed cards are listed in tools/card_power_pass_done.json. After an Astralab re-import run
tools/balance_astralab.py, tools/power_level_pass.py, then this script (drop the astra_* lines of both done lists).

Run: python tools/card_power_pass.py [--dry]
"""
import json
import os
import re
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import card_curve as cc                      # noqa: E402

ROOT = cc.ROOT
TARGET = 0.88          # where a lifted card lands (a little above the floor, so small re-weights don't flag it again)
MAX_STATS = 3
DONE_FILE = os.path.join(ROOT, "tools", "card_power_pass_done.json")
DONE = set(json.load(open(DONE_FILE))) if os.path.exists(DONE_FILE) else set()

WORDS = {"damage": r"(?:[Dd]eal|[Dd]eals)", "heal": r"(?:[Hh]eal|[Hh]eals)", "drain": r"(?:[Dd]rain|[Dd]rains)",
         "forge": r"(?:[Ff]orge|[Ff]orges)"}
OWN_SIDE = cc.OWN


def write_json(path, data):
    """Keeps each file's own style: indent width, sorted keys (the Astralab packs) and the final newline."""
    with open(path, encoding="utf-8") as f:
        old = f.read()
    m = re.search(r"\n( +)\S", old)
    indent = len(m.group(1)) if m else 2
    sort = old.rstrip("\n") == json.dumps(json.loads(old), indent=indent, ensure_ascii=False, sort_keys=True)
    text = json.dumps(data, indent=indent, ensure_ascii=False, sort_keys=sort)
    if old.endswith("\n"):
        text += "\n"
    with open(path, "w", encoding="utf-8") as f:
        f.write(text)


def numeric_slots(effects, out):
    """(effect dict, field, kind) for every number the pass may raise, in text order."""
    for e in effects:
        if not isinstance(e, dict):
            continue
        op = e.get("op")
        if op in WORDS and isinstance(e.get("amount"), int) and e["amount"] > 0:
            if not (op == "damage" and e.get("target") in OWN_SIDE):
                out.append((e, op))
        elif op in ("add_stacks", "foresee") and isinstance(e.get("amount"), int) and e["amount"] > 0:
            out.append((e, op))
        elif op in ("buff", "buff_hand") and isinstance(e.get("power", 0), int) and isinstance(e.get("health", 0), int):
            p, h = e.get("power", 0), e.get("health", 0)
            if (p > 0 or h > 0) and p >= 0 and h >= 0 and e.get("target") not in ("all_enemies",):
                out.append((e, "buff"))
            elif (p < 0 or h < 0) and p <= 0 and h <= 0:
                out.append((e, "debuff"))
        for key in ("effects",):
            if isinstance(e.get(key), list):
                numeric_slots(e[key], out)
        if isinstance(e.get("options"), list):
            for o in e["options"]:
                if isinstance(o, list):
                    numeric_slots(o, out)
    return out


def stat_text(p, h, sign):
    def one(n):
        return ("+%d" % n) if sign > 0 else ("-%d" % abs(n))
    return "%s|%s" % (one(p), one(h))


def bump_once(card, step):
    """Raises (step=+1) or lowers (step=-1) every number of the card once, text included. False if nothing to do
    or the text doesn't match."""
    work = json.loads(json.dumps(card))
    slots = []
    for a in work.get("abilities", []):
        numeric_slots(a.get("effects", []), slots)
    numeric_slots(work.get("effects", []), slots)
    if work.get("target") == "ally_unit":    # damage to your own chosen ally is a cost: never raise it
        slots = [(e, k) for e, k in slots if not (k == "damage" and e.get("target") == "chosen")]
    if not slots:
        return False
    text = work.get("text", "")
    pos = 0
    for e, kind in slots:
        if kind in ("buff", "debuff"):
            p, h = e.get("power", 0), e.get("health", 0)
            sign = 1 if kind == "buff" else -1
            old = stat_text(abs(p), abs(h), sign)
            if kind == "buff":
                np = p + step if p > 0 else p
                nh = h + step if h > 0 else h
            else:
                np = p - step if p < 0 else p
                nh = h - step if h < 0 else h
            if (kind == "buff" and (np < 0 or nh < 0)) or (kind == "debuff" and (np > 0 or nh > 0)):
                return False
            new = stat_text(abs(np), abs(nh), sign)
            pat = re.compile(re.escape(old))
            m = pat.search(text, pos)
            if not m:
                return False
            text = text[:m.start()] + new + text[m.end():]
            pos = m.start() + len(new)
            e["power"], e["health"] = np, nh
        else:
            a = e["amount"]
            na = a + step
            if na <= 0:
                return False
            if kind in WORDS:
                pat = re.compile(r"(%s[^.;:]*?\b)%d\b" % (WORDS[kind], a))
            else:
                word = "Foresee" if kind == "foresee" else e.get("keyword", "").split(":")[-1].replace("_", " ").title()
                pat = re.compile(r"(\b%s )%d\b|(?<=\b)%d(?= %s\b)" % (re.escape(word), a, a, re.escape(word)))
            m = pat.search(text, pos)
            if not m and pos > 0:       # "Deal 2 to an enemy and 1 to the enemy Nexus": the verb is shared
                pat = re.compile(r"()\b%d\b" % a)
                m = pat.search(text, pos)
            if not m:
                return False
            rep = (m.group(1) or "") + str(na)
            text = text[:m.start()] + rep + text[m.end():]
            pos = m.start() + len(rep)
            e["amount"] = na
    if not same_shape(card.get("text", ""), text, step):
        return False
    work["text"] = text
    card.clear()
    card.update(work)
    return True


def same_shape(old, new, step):
    """The rewritten text differs from the old one only in numbers, each moved by exactly `step` (away from zero)."""
    a, b = re.split(r"\d+", old), re.split(r"\d+", new)
    if a != b:
        return False
    na, nb = [int(x) for x in re.findall(r"\d+", old)], [int(x) for x in re.findall(r"\d+", new)]
    return all(y == x or y == x + step for x, y in zip(na, nb)) and na != nb


def countdown_once(card, step):
    cd = card.get("countdown")
    if not isinstance(cd, int) or cd + step < 1:
        return False
    text = card.get("text", "")
    pat = re.compile(r"\b[Cc]ountdown %d\b" % cd)
    if text and not pat.search(text):
        return False
    card["countdown"] = cd + step
    card["text"] = pat.sub(lambda m: m.group(0)[:-len(str(cd))] + str(cd + step), text, count=1)
    return True


def cost_once(card, step):
    if card.get("cost", 0) + step < 0:
        return False
    card["cost"] = card.get("cost", 0) + step
    return True


def ratio(scorer, card):
    scorer.cache.clear()
    return scorer.score(card)[0] / cc.curve(card)


def lift(scorer, card):
    """Raises a weak player card to TARGET in the smallest steps. Returns a list of change words."""
    steps = []
    if card["type"] in ("unit", "equipment"):
        added = 0
        while ratio(scorer, card) < TARGET and added < MAX_STATS:
            # the lower stat first (Health on ties: sturdier cards keep the player's board alive)
            if card["type"] == "equipment":
                stat = "power" if card.get("health", 0) == 0 or card.get("power", 0) >= card.get("health", 0) else "health"
                stat = "power" if card.get("power", 0) > 0 and card.get("health", 0) == 0 else stat
                if card.get("power", 0) == 0 and card.get("health", 0) > 0:
                    stat = "health"
            elif "formidable" in card.get("keywords", []):
                stat = "health"        # Formidable strikes with its Health
            else:
                stat = "power" if card.get("power", 0) < card.get("health", 0) else "health"
            card[stat] = card.get(stat, 0) + 1
            steps.append("+1 " + stat.title())
            added += 1
        if ratio(scorer, card) < cc.PLAYER_FLOOR and cost_once(card, -1):
            steps.append("cost -1")
        return steps
    # spells and landmarks: (move, apply while under) in order
    plan = [("numbers +1", TARGET), ("countdown -1", TARGET), ("cost -1", cc.PLAYER_FLOOR),
            ("numbers +1", cc.PLAYER_FLOOR), ("cost -1", cc.PLAYER_FLOOR)]
    for move, under in plan:
        if ratio(scorer, card) >= under:
            continue
        if move == "numbers +1":
            ok = bump_once(card, +1)
        elif move == "countdown -1":
            ok = countdown_once(card, -1)
        else:
            ok = cost_once(card, -1)
        if ok:
            steps.append(move)
    return steps


def trim(scorer, card):
    steps = []
    for _ in range(3):
        if ratio(scorer, card) <= cc.ENEMY_CEILING:
            break
        if card["type"] == "landmark" and "countdown +1" not in steps and countdown_once(card, +1):
            steps.append("countdown +1")
        elif bump_once(card, -1):
            steps.append("numbers -1")
        elif card["type"] == "unit" and card.get("health", 0) > 1:
            card["health"] -= 1
            steps.append("-1 Health")
        else:
            card["cost"] = card.get("cost", 0) + 1
            steps.append("cost +1")
    return steps


def merge_steps(steps):
    out = []
    for s in steps:
        if out and out[-1][0] == s:
            out[-1][1] += 1
        else:
            out.append([s, 1])
    return ", ".join(s if n == 1 else "%s x%d" % (s, n) for s, n in out)


def manual(card):
    """Hand-made changes the rules above can't make. Returns the change words."""
    cid = card["id"]
    if cid == "base:hammerfall" and card["cost"] == 5:      # damage scales with your strongest ally (ALLOW)
        card["cost"] = 4
        return ["cost -1"]
    if cid == "expansion1:bowline_drill" and card["knotted"][0]["power"] == 2:   # keep Knotted above the plain version
        card["knotted"][0]["power"] = card["knotted"][0]["health"] = 3
        card["text"] = card["text"].replace("Knotted: +2|+2", "Knotted: +3|+3")
        return ["Knotted +1|+1"]
    return []


MANUAL = {"base:hammerfall", "expansion1:bowline_drill"}


def trim_enemy_lists(dry):
    """Every inline enemy deck list over ENEMY_DECK_MAX swaps copies of its
    strongest cards (by curve ratio) for more copies of its weakest ones until it is under the line. The list keeps
    its size, its theme and its cards; at most 3 copies of a card."""
    db = cc.Db()
    sc = cc.Scorer(db)
    limit = cc.ENEMY_DECK_MAX
    log = []

    pool = sorted(cid for cid in db.player if cid in db.cards and cid not in db.champion_cards and cid not in db.forms
                  and not db.cards[cid].get("token") and not db.cards[cid].get("champion_spell_of"))

    def outside_pick(strong, ids, where):
        """A plain card of the same type, region and cost (±1) from the player's cards, near ratio 0.9. Base content
        only takes base cards; a pack takes base cards and its own."""
        sc_ = db.cards[strong]
        m = re.match(r"content/packs/([^/]+)/", where)
        packs = ("base:",) + ((m.group(1) + ":",) if m else ())
        def fits(same_region):
            return [cid for cid in pool if cid not in ids and cid.startswith(packs) and db.cards[cid]["type"] == sc_["type"]
                    and (db.cards[cid].get("region") == sc_.get("region") or not same_region)
                    and abs(db.cards[cid]["cost"] - sc_["cost"]) <= 1
                    and not db.cards[cid].get("champion") and 0.8 <= cc.card_ratio(db, sc, cid) <= 1.0]
        fits = fits(True) or fits(False)
        if not fits:
            return None
        return min(fits, key=lambda cid: (abs(cc.card_ratio(db, sc, cid) - 0.9), cid))

    def visit(where, ids):
        swaps = 0
        while cc.deck_ratio(db, sc, ids) > limit and swaps < len(ids):
            rated = sorted({cid for cid in ids if cid in db.cards and cid not in db.champion_cards},
                           key=lambda cid: cc.card_ratio(db, sc, cid))
            strong = rated[-1]
            weak = [cid for cid in rated if ids.count(cid) < 3 and cid != strong
                    and abs(db.cards[cid]["cost"] - db.cards[strong]["cost"]) <= 1] or \
                   [cid for cid in rated if ids.count(cid) < 3 and cid != strong]
            if not weak or cc.card_ratio(db, sc, weak[0]) >= cc.card_ratio(db, sc, strong):
                weak = outside_pick(strong, ids, where)
                if weak is None:
                    break
            else:
                weak = weak[0]
            last_strong = len(ids) - 1 - ids[::-1].index(strong)
            del ids[last_strong]
            if weak in ids:
                last_weak = len(ids) - 1 - ids[::-1].index(weak)
                ids.insert(last_weak + 1, weak)
            else:
                ids.insert(last_strong, weak)
            swaps += 1
            log.append("%s: %s -> %s" % (where, strong, weak))
        return swaps > 0

    changed = cc.enemy_lists(visit)
    if not dry:
        for path, data in changed:
            write_json(path, data)
    print("\n".join(log))
    print("%d enemy deck swaps in %d files" % (len(log), len(changed)))

    # Decks named under "enemy" keys. A deck only enemies use is trimmed in place; a deck the player also uses (a
    # champion's starting deck) gets a foe's copy, "<pack>:foe_<name>", with format "enemy", in
    # content/<pack>/decks/enemy_decks.json, and the enemy references move to it. Foe copies are rebuilt from their
    # source deck on every run, so they follow later changes to it.
    starters = {ch.get("starter_deck") for ch in db.champions.values()}
    player_decks = set(starters)

    def walk_player(x, side):
        if isinstance(x, dict):
            for k, v in x.items():
                s = "enemy" if "enemy" in k else side
                if s == "player" and isinstance(v, str) and v in db.decks:
                    player_decks.add(v)
                walk_player(v, s)
        elif isinstance(x, list):
            for v in x:
                walk_player(v, side)

    for kind in ("adventures", "encounters", "modes", "stops", "journeys", "tutorials"):
        for _, e in cc.entries(kind):
            walk_player(e, "player")

    def source_of(deck_id):
        pack, name = deck_id.split(":", 1)
        return pack + ":" + name[4:] if name.startswith("foe_") else deck_id

    def ratio_of(deck):
        return cc.deck_ratio(db, sc, [cid for cid, n in deck["cards"].items() for _ in range(n)])

    foes = {}          # foe id -> deck
    trimmed = {}       # enemy-only deck id -> deck
    dlog = []

    def visit_deck(where, holder):
        src = source_of(holder["deck"])
        deck = db.decks.get(src)
        if deck is None:
            return False
        if ratio_of(deck) <= limit:
            if holder["deck"] != src:       # the source is under the line again: play it as it is
                holder["deck"] = src
                return True
            return False
        if src not in player_decks and holder["deck"] == src:
            if src not in trimmed:
                ids = [cid for cid, n in deck["cards"].items() for _ in range(n)]
                visit(src, ids)
                trimmed[src] = dict(deck, cards=to_counts(ids))
            return False
        pack, name = src.split(":", 1)
        foe_id = pack + ":foe_" + name
        if foe_id not in foes:
            ids = [cid for cid, n in deck["cards"].items() for _ in range(n)]
            visit(foe_id, ids)
            foe = {"id": foe_id, "name": deck.get("name", name).replace(" (starter)", "") + " (enemy)", "format": "enemy",
                   "cards": to_counts(ids)}
            if deck.get("champion"):
                foe = {"id": foe_id, "name": foe["name"], "champion": deck["champion"], "format": "enemy",
                       "cards": foe["cards"]}
            foes[foe_id] = foe
            dlog.append("%s -> %s: %.3f -> %.3f" % (src, foe_id, ratio_of(deck), ratio_of(foe)))
        if holder["deck"] != foe_id:
            holder["deck"] = foe_id
            return True
        return False

    changed = cc.enemy_deck_refs(visit_deck)
    print("\n".join(dlog))
    print("%d foe deck copies, %d enemy-only decks trimmed, %d files repointed" % (len(foes), len(trimmed), len(changed)))
    if dry:
        return
    for path, data in changed:
        write_json(path, data)
    by_pack = {}
    for foe_id, foe in sorted(foes.items()):
        by_pack.setdefault(foe_id.split(":")[0], []).append(foe)
    for pack, decks in by_pack.items():
        root = os.path.join(ROOT, "content", "base" if pack == "base" else os.path.join("packs", pack))
        path = os.path.join(root, "decks", "enemy_decks.json")
        os.makedirs(os.path.dirname(path), exist_ok=True)
        with open(path, "w", encoding="utf-8") as f:
            json.dump({"schema_version": 1, "decks": decks}, f, indent=2, ensure_ascii=False)
            f.write("\n")
    for src, deck in trimmed.items():
        for path in cc.files(os.path.join(ROOT, "content", "base"), "decks") + [
                p for r in cc.roots()[1:] for p in cc.files(r, "decks")]:
            with open(path, encoding="utf-8") as f:
                data = json.load(f)
            hit = False
            for d in data["decks"]:
                if d["id"] == src:
                    d["cards"] = deck["cards"]
                    hit = True
            if hit:
                write_json(path, data)


def to_counts(ids):
    out = {}
    for cid in ids:
        out[cid] = out.get(cid, 0) + 1
    return out


def main():
    dry = "--dry" in sys.argv
    db = cc.Db()
    scorer = cc.Scorer(db)
    flagged = {r["id"]: r for r in cc.rows(db) if r["flag"]}
    by_file = {}
    for cid, r in flagged.items():
        by_file.setdefault(os.path.join(ROOT, r["file"]), []).append(cid)
    for cid in MANUAL:
        by_file.setdefault(os.path.join(ROOT, db.where[cid]), []).append(cid)
    log, left = [], []
    for path, ids in sorted(by_file.items()):
        with open(path, encoding="utf-8") as f:
            data = json.load(f)
        changed = False
        for card in data["cards"]:
            cid = card["id"]
            if (cid not in ids and cid not in MANUAL) or cid in DONE:
                continue
            before = (card.get("cost"), round(ratio(scorer, card), 2))
            work = json.loads(json.dumps(card))
            if cid in flagged:
                steps = lift(scorer, work) if flagged[cid]["flag"] == "weak" else trim(scorer, work)
            else:
                steps = []
            steps += manual(work)
            if not steps:
                left.append(cid)
                continue
            db.cards[cid] = work
            after = round(ratio(scorer, work), 2)
            card.clear()
            card.update(work)
            DONE.add(cid)
            changed = True
            log.append("%-40s %-9s %.2f -> %.2f  %s" % (cid, card["type"], before[1], after, merge_steps(steps)))
            if cid in flagged and after < cc.PLAYER_FLOOR and flagged[cid]["flag"] == "weak":
                left.append(cid)
        if changed and not dry:
            write_json(path, data)
    print("\n".join(log))
    print("%d cards changed" % len(log))
    if left:
        print("Still outside the band (look at these by hand): " + ", ".join(sorted(set(left))))
    trim_enemy_lists(dry)
    if not dry:
        with open(DONE_FILE, "w", encoding="utf-8") as f:
            json.dump(sorted(DONE), f, indent=0)
            f.write("\n")


if __name__ == "__main__":
    main()
