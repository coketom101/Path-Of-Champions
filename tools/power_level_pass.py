#!/usr/bin/env python3
"""Power level pass (2026-12-04): Thomas asked for a higher power level on the player's side, with enemies a
little easier. This script raises, on top of the star power rework (tools/star_powers_rework.py):

  1. Adventure powers and relics the player can get: every damage, heal, drain, Forge and stat buff number +1.
     Powers and relics that only enemies use (bosses, Nightmares, encounter and mode enemy lists) stay as they are.
  2. Card items: stat items get +1 on each stat they give, and item abilities' numbers +1, so Champion's Crest is
     +2|+2 and Tough, Whetstone +2|+0, Ember Heart deals 2.
  3. Champion cards: every champion card and every levelled form gets +1|+1.
  4. Support cards (each champion's support_cards): units +1|+1, spells, equipment and landmarks cost 1 less (not below 0).
  5. Level rewards: each champion's starting deck gets items as the champion levels (levels 3, 7, 11, 16 and 24),
     on its most-played units and spells.

Numbers in rules text are rewritten together with the data. An entry whose text can't be matched to its numbers
is left unchanged and listed, so text and rules never disagree. Enemy decks, enemy-only powers and Power Fantasy
enemy numbers are not touched. Idempotent: entries already done are listed in tools/power_level_pass_done.json.

Run: python tools/power_level_pass.py
"""
import glob
import json
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CONTENT = os.path.join(ROOT, "content")
# Entries already raised are listed here (the content schema allows no extra fields), so a re-run changes nothing.
DONE_FILE = os.path.join(ROOT, "tools", "power_level_pass_done.json")
DONE = set(json.load(open(DONE_FILE))) if os.path.exists(DONE_FILE) else set()
NEW_DONE = set()


def done(kind, id):
    return "%s|%s" % (kind, id) in DONE


def mark(kind, id):
    NEW_DONE.add("%s|%s" % (kind, id))
ROOTS = [os.path.join(CONTENT, "base")] + sorted(glob.glob(os.path.join(CONTENT, "packs", "*")))


def files(root, kind):
    main = os.path.join(root, kind + ".json")
    return ([main] if os.path.exists(main) else []) + sorted(glob.glob(os.path.join(root, kind, "*.json")))


def all_files(kind):
    out = []
    for r in ROOTS:
        out += files(r, kind)
    return out


def load(path):
    with open(path, encoding="utf-8") as f:
        return json.load(f)


def write(path, data, like=None):
    """Keep each file's own style (the Astralab packs are written with sorted keys and no final newline)."""
    with open(path, encoding="utf-8") as f:
        old = f.read()
    sort = old.rstrip("\n") == json.dumps(json.loads(old), indent=2, ensure_ascii=False, sort_keys=True)
    text = json.dumps(data, indent=2, ensure_ascii=False, sort_keys=sort)
    if old.endswith("\n"):
        text += "\n"
    with open(path, "w", encoding="utf-8") as f:
        f.write(text)


def entries(kind):
    for path in all_files(kind):
        data = load(path)
        yield path, data, data.get(kind, [])


# ---------- which powers and relics only enemies use ----------
def enemy_only_ids():
    """Ids listed under an "enemy..." key anywhere in encounters, adventures and modes, minus anything the player
    can be offered (reward pools, player start lists, player mutators)."""
    enemy, player = set(), set()
    id_re = re.compile(r'^(?:base|expansion1|astra_\w+):[a-z0-9_]+$')

    def walk(x, side):
        if isinstance(x, dict):
            for k, v in x.items():
                s = side
                if "enemy" in k:
                    s = "enemy"
                elif k in ("player", "player_powers", "start", "rewards", "reward", "pool", "pools", "powers_pool", "relic_pool", "relics_pool"):
                    s = "player" if side != "enemy" else side
                walk(v, s)
        elif isinstance(x, list):
            for v in x:
                walk(v, side)
        elif isinstance(x, str) and id_re.match(x):
            (enemy if side == "enemy" else player).add(x)

    for kind in ("encounters", "adventures", "modes"):
        for _, _, es in entries(kind):
            for e in es:
                walk(e, "player")
    return enemy - player


# ---------- numbers ----------
SCALED_OPS = {"damage": ["amount"], "heal": ["amount"], "drain": ["amount"], "forge": ["amount"], "buff": ["power", "health"]}
WORDS = {"damage": r"(?:[Dd]eal|[Dd]eals)", "heal": r"(?:[Hh]eal|[Hh]eals)", "drain": r"(?:[Dd]rain|[Dd]rains)", "forge": r"(?:[Ff]orge|[Ff]orges)"}


OWN_SIDE = {"own_nexus", "self", "all_allies", "other_allies", "weakest_ally", "strongest_ally", "random_ally",
            "ally_champions", "weakest_other_ally", "strongest_other_ally", "all_units"}


def bump_effects(effects, changes):
    """+1 on each plain positive number of the scaled ops (nested lists too). Records (op, old, new) in changes."""
    for e in effects:
        if not isinstance(e, dict):
            continue
        op = e.get("op")
        if op in SCALED_OPS:
            if op == "buff":
                p, h = e.get("power", 0), e.get("health", 0)
                if isinstance(p, int) and isinstance(h, int) and (p > 0 or h > 0) and p >= 0 and h >= 0:
                    np, nh = p + (1 if p > 0 else 0), h + (1 if h > 0 else 0)
                    changes.append(("buff", (p, h), (np, nh)))
                    e["power"], e["health"] = np, nh
            elif not (op == "damage" and e.get("target") in OWN_SIDE):   # never make a self-damage cost bigger
                a = e.get("amount")
                if isinstance(a, int) and a > 0:
                    changes.append((op, a, a + 1))
                    e["amount"] = a + 1
        for key in ("effects",):
            if isinstance(e.get(key), list):
                bump_effects(e[key], changes)
        if isinstance(e.get("options"), list):
            for opt in e["options"]:
                if isinstance(opt, list):
                    bump_effects(opt, changes)


def rewrite_text(text, changes):
    """Apply each change to the text, in order, each to the next matching phrase. None when a change can't be found."""
    pos = 0
    out = text
    for op, old, new in changes:
        if op == "buff":
            pat = re.compile(r"\+%d\|\+%d" % old)
            m = pat.search(out, pos)
            if not m:
                m = pat.search(out)
            if not m:
                return None
            rep = "+%d|+%d" % new
        else:
            pat = re.compile(r"(%s[^.;:]*?\b)%d\b" % (WORDS[op], old))
            m = pat.search(out, pos)
            if not m:
                m = pat.search(out)
            if not m:
                return None
            rep = m.group(1) + str(new)
        out = out[:m.start()] + rep + out[m.end():]
        pos = m.start() + len(rep)
    return out


def bump_entry(e):
    """Bumps an ability-carrying entry (power, relic or item). Returns True if it changed."""
    changes = []
    abilities = json.loads(json.dumps(e.get("abilities", [])))
    for a in abilities:
        bump_effects(a.get("effects", []), changes)
    extra = json.loads(json.dumps(e.get("effects", [])))  # spell items carry plain effects
    bump_effects(extra, changes)
    if not changes:
        return False
    text = rewrite_text(e.get("text", ""), changes)
    if text is None:
        SKIPPED.append(e["id"])
        return False
    if "abilities" in e:
        e["abilities"] = abilities
    if "effects" in e:
        e["effects"] = extra
    e["text"] = text
    return True


SKIPPED = []


def card_granted_powers():
    """Powers a card hands out with gain_power (champion mechanics such as Wynn's Table or Severine's Debts)."""
    out = set()
    for _, _, es in entries("cards"):
        for c in es:
            out.update(re.findall(r'"power_id": "([^"]+)"', json.dumps(c)))
    return out


def pass_powers_and_relics():
    enemy = enemy_only_ids() | card_granted_powers()
    n = {"powers": 0, "relics": 0}
    for kind in ("powers", "relics"):
        for path, data, es in entries(kind):
            changed = False
            for e in es:
                if e.get("kind") == "star_power" or e["id"] in enemy:
                    continue
                if any(t in e["id"] for t in (":boss_", ":nightmare_", ":mutator_", ":fx_")) or e["id"].endswith("_e"):
                    continue
                if "node_effect" in e:  # enemy node effects (adventure flow thread)
                    continue
                if done(kind, e["id"]):
                    continue
                if bump_entry(e):
                    mark(kind, e["id"])
                    n[kind] += 1
                    changed = True
            if changed:
                write(path, data, kind)
    return n


ITEM_TEXT = {}   # item name -> (old text, new text), to fix level reward texts that quote them


def fix_reward_texts():
    n = 0
    for path, data, es in entries("champions"):
        changed = False
        for ch in es:
            for r in ch.get("level_rewards", []):
                t = r.get("text", "")
                for name, (old, new) in ITEM_TEXT.items():
                    key = "%s (%s" % (name, old.rstrip("."))
                    if key in t:
                        t = t.replace(key, "%s (%s" % (name, new.rstrip(".")))
                if t != r.get("text", ""):
                    r["text"] = t
                    n += 1
                    changed = True
        if changed:
            write(path, data, "champions")
    return n


def pass_items():
    count = 0
    for path, data, es in entries("items"):
        changed = False
        for it in es:
            if done("items", it["id"]):
                continue
            did = False
            old_text = it.get("text", "")
            p, h = it.get("power", 0), it.get("health", 0)
            if (p > 0 or h > 0) and p >= 0 and h >= 0:
                np, nh = p + (1 if p > 0 else 0), h + (1 if h > 0 else 0)
                m = re.search(r"\+%d\|\+%d" % (p, h), it.get("text", ""))
                if not m:
                    SKIPPED.append(it["id"])
                    continue
                it["text"] = it["text"][:m.start()] + "+%d|+%d" % (np, nh) + it["text"][m.end():]
                if p:
                    it["power"] = np
                if h:
                    it["health"] = nh
                did = True
            if bump_entry(it):
                did = True
            if did:
                ITEM_TEXT[it["name"]] = (old_text, it["text"])
                mark("items", it["id"])
                count += 1
                changed = True
        if changed:
            write(path, data, "items")
    return count


# ---------- champions and their support cards ----------
def champion_card_ids(cards, champs):
    """Every champion card and every form it can level or transform into."""
    out = set()
    for ch in champs:
        todo = [ch["card"]]
        while todo:
            cid = todo.pop()
            if cid in out or cid not in cards:
                continue
            out.add(cid)
            c = cards[cid]
            lu = c.get("level_up")
            if isinstance(lu, dict) and lu.get("into"):
                todo.append(lu["into"])
            for p in c.get("level_paths", []) or []:
                todo.append(p.get("into"))
            for k in ("forms", "transforms"):
                for f in c.get(k, []) or []:
                    todo.append(f if isinstance(f, str) else f.get("card"))
    # Forms named like the champion card (Oren's masks, Rosalind's stances) are forms too.
    for ch in champs:
        stem = ch["card"]
        for cid, c in cards.items():
            if cid.startswith(stem + "_") and c.get("champion"):
                out.add(cid)
    return {c for c in out if cards.get(c, {}).get("champion")}


def pass_cards():
    champs = []
    for _, _, es in entries("champions"):
        champs += es
    cards = {}
    for _, _, es in entries("cards"):
        for c in es:
            cards[c["id"]] = c
    champ_cards = champion_card_ids(cards, champs)
    support = set()
    for ch in champs:
        support.update(ch.get("support_cards", []))
    support -= champ_cards
    n_champ = n_support = 0
    for path, data, es in entries("cards"):
        changed = False
        for c in es:
            if done("cards", c["id"]):
                continue
            if c["id"] in champ_cards and c.get("type") == "unit" and int(c.get("power", 0)) < 99 and int(c.get("health", 0)) < 99:
                c["power"] = int(c.get("power", 0)) + 1
                c["health"] = int(c.get("health", 0)) + 1
                n_champ += 1
            elif c["id"] in support:
                if c.get("type") == "unit" and int(c.get("power", 0)) < 99:
                    c["power"] = int(c.get("power", 0)) + 1
                    c["health"] = int(c.get("health", 0)) + 1
                elif int(c.get("cost", 0)) >= 1:
                    c["cost"] = int(c["cost"]) - 1
                else:
                    continue
                n_support += 1
            else:
                continue
            mark("cards", c["id"])
            changed = True
        if changed:
            write(path, data, "cards")
    return n_champ, n_support


# ---------- level rewards: items on starting-deck cards ----------
# level -> (card type wanted, item, item name, fallback unit item when the deck has no spell)
PLAN = [(3, "unit", "base:item_whetstone", "Whetstone"),
        (7, "spell", "base:item_thrift_rune", "Thrift Rune", ("base:item_padded_vest", "Padded Vest")),
        (11, "unit", "base:item_ward_charm", "Ward Charm"),
        (16, "spell", "base:item_insight_rune", "Insight Rune", ("base:item_blood_thorn", "Blood Thorn")),
        (24, "unit", "base:item_giants_pulse", "Giant's Pulse")]



def item_db():
    out = {}
    for _, _, es in entries("items"):
        for it in es:
            out[it["id"]] = it
    return out


def pass_level_rewards():
    items = item_db()
    cards = {}
    for _, _, es in entries("cards"):
        for c in es:
            cards[c["id"]] = c
    decks = {}
    for _, _, es in entries("decks"):
        for d in es:
            decks[d["id"]] = d
    added = 0
    for path, data, es in entries("champions"):
        changed = False
        for ch in es:
            rewards = ch.setdefault("level_rewards", [])
            if done("level_rewards", ch["id"]):
                continue
            deck = decks.get(ch.get("starter_deck"), {}).get("cards", {})
            # cards that already get an item at some level, with how many
            taken = {}
            for r in rewards:
                for it in r.get("reward", {}).get("items", []):
                    taken.setdefault(it["card"], set()).add(it["item"])
            ranked = sorted((cid for cid in deck if cid in cards and not cards[cid].get("champion")),
                            key=lambda cid: (-deck[cid], cards[cid].get("cost", 0), cid))
            units = [c for c in ranked if cards[c].get("type") == "unit"]
            spells = [c for c in ranked if cards[c].get("type") == "spell"]
            plan = []
            used = set(taken)
            for step in PLAN:
                lvl, want, item, name = step[:4]
                pool = spells if want == "spell" else units
                if want == "spell":
                    pool = [c for c in pool if item != "base:item_thrift_rune" or int(cards[c].get("cost", 0)) >= 1]
                    if not [c for c in pool if c not in used]:
                        want, (item, name) = "unit", step[4]
                        pool = units
                pick = next((c for c in pool if c not in used), None)
                if pick is None:
                    continue
                used.add(pick)
                plan.append((lvl, (pick, item, name)))
            for lvl, (cid, item, name) in plan:
                it = items[item]
                rewards.append({"level": lvl, "reward": {"items": [{"card": cid, "item": item}]},
                                "text": "Your %s cards start with %s (%s)" % (cards[cid]["name"], name, it.get("text", "").rstrip("."))})
                added += 1
            rewards.sort(key=lambda r: r["level"])
            mark("level_rewards", ch["id"])
            changed = True
        if changed:
            write(path, data, "champions")
    return added


if __name__ == "__main__":
    pr = pass_powers_and_relics()
    it = pass_items()
    fix_reward_texts()
    ch, sup = pass_cards()
    lv = pass_level_rewards()
    print("Power pass: %d adventure powers, %d relics, %d items, %d champion cards, %d support cards, %d level rewards."
          % (pr["powers"], pr["relics"], it, ch, sup, lv))
    with open(DONE_FILE, "w", encoding="utf-8") as f:
        json.dump(sorted(DONE | NEW_DONE), f, indent=0)
        f.write("\n")
    if SKIPPED:
        print("Left unchanged (text didn't match the numbers): %s" % ", ".join(sorted(set(SKIPPED))))
