"""Validate a content pack: schema plus cross references. Usage: python tools/validate_content.py [pack_dir]"""
import json, pathlib, sys
from jsonschema import Draft202012Validator

ROOT = pathlib.Path(__file__).resolve().parent.parent
SCHEMA = json.loads((ROOT / "content/schemas/cards.schema.json").read_text(encoding="utf-8"))
DECK_SIZE = 30
LANDMARK_OPS = {"advance_countdown", "destroy_landmark"}
LANDMARK_GROUPS = {"all_ally_landmarks", "all_enemy_landmarks"}
UNIT_GROUPS = {"all_allies", "all_enemies", "all_equipped_allies", "random_enemy", "event_unit", "own_nexus", "enemy_nexus"}
MAX_COPIES = 3
STARTER_MIN, STARTER_MAX = 10, 40
NODE_TYPES = {"encounter", "elite", "boss", "shop", "healer", "card", "power", "gold", "event"}
COMBAT_NODES = {"encounter", "elite", "boss"}

def load(pack, kind):
    return json.loads((pack / f"{kind}.json").read_text(encoding="utf-8"))

def validate(cards_doc, decks, powers, encounters, adventures=()):
    errors = [f"cards {list(e.path)}: {e.message}" for e in Draft202012Validator(SCHEMA).iter_errors(cards_doc)]
    if errors:
        return errors
    def sub(name, value, where):
        schema = {"$ref": f"#/$defs/{name}", "$defs": SCHEMA["$defs"]}
        errors.extend(f"{where}: {e.message}" for e in Draft202012Validator(schema).iter_errors(value))
    cards = {}
    for c in cards_doc["cards"]:
        if c["id"] in cards:
            errors.append(f"duplicate card {c['id']}")
        cards[c["id"]] = c
    def refs(effects, where, card_target):
        for e in effects:
            if "card" in e and (e["card"] not in cards or cards[e["card"]]["type"] != "unit" and e["op"] == "summon"):
                errors.append(f"{where}: bad card reference {e['card']}")
            target = e.get("target")
            on_landmark = e["op"] in LANDMARK_OPS
            if target == "chosen":
                if card_target is None:
                    errors.append(f"{where}: 'chosen' used without a card target")
                elif on_landmark == card_target.endswith("_unit"):
                    errors.append(f"{where}: {e['op']} cannot use a {card_target} target")
            elif on_landmark and target in UNIT_GROUPS:
                errors.append(f"{where}: {e['op']} cannot target {target}")
            elif not on_landmark and target in LANDMARK_GROUPS:
                errors.append(f"{where}: {e['op']} cannot target {target}")
    for c in cards.values():
        refs(c.get("effects", []), c["id"], c.get("target"))
        for a in c.get("abilities", []):
            refs(a["effects"], c["id"], None)
            if a["trigger"] == "on_countdown" and "countdown" not in c:
                errors.append(f"{c['id']}: on_countdown needs a countdown")
        if "level_up" in c and c["level_up"]["into"] not in cards:
            errors.append(f"{c['id']}: missing level-up card")
    power_ids = set()
    for p in powers:
        power_ids.add(p["id"])
        for a in p["abilities"]:
            sub("ability", a, p["id"])
            refs(a.get("effects", []), p["id"], None)
    deck_ids = set()
    for d in decks:
        deck_ids.add(d["id"])
        size = sum(d["cards"].values())
        if d.get("format") == "starter":
            if not STARTER_MIN <= size <= STARTER_MAX:
                errors.append(f"{d['id']}: starter deck must contain {STARTER_MIN}-{STARTER_MAX} cards")
        elif size != DECK_SIZE:
            errors.append(f"{d['id']}: deck must contain {DECK_SIZE} cards")
        if "champion" in d and d["champion"] not in d["cards"]:
            errors.append(f"{d['id']}: champion {d['champion']} is not in the deck")
        for cid, n in d["cards"].items():
            if cid not in cards or cards[cid].get("token"):
                errors.append(f"{d['id']}: unknown or token card {cid}")
            if not 1 <= n <= MAX_COPIES:
                errors.append(f"{d['id']}: bad copy count for {cid}")
    for enc in encounters:
        for side in ("player", "enemy"):
            s = enc[side]
            if s["deck"] not in deck_ids:
                errors.append(f"{enc['id']}: unknown deck {s['deck']}")
            errors.extend(f"{enc['id']}: unknown power {p}" for p in s.get("powers", []) if p not in power_ids)
    for adv in adventures:
        errors.extend(validate_adventure(adv, cards, deck_ids, power_ids))
    return errors

def validate_reward(r, where, cards, power_ids, pools):
    errs = []
    allowed = {"gold", "heal", "max_nexus", "cards", "powers", "choose", "count", "pool"}
    errs += [f"{where}: unknown reward field {k}" for k in r if k not in allowed]
    errs += [f"{where}: unknown card {c}" for c in r.get("cards", []) if c not in cards]
    errs += [f"{where}: unknown power {p}" for p in r.get("powers", []) if p not in power_ids]
    if r.get("choose", "") not in ("", "card", "power"):
        errs.append(f"{where}: choose must be card or power")
    if r.get("pool") and r["pool"] not in pools:
        errs.append(f"{where}: unknown pool {r['pool']}")
    return errs

def validate_adventure(adv, cards, deck_ids, power_ids):
    aid = adv.get("id", "?")
    errs = []
    for key in ("id", "name", "champions", "start", "nodes", "pools"):
        if key not in adv:
            errs.append(f"{aid}: missing {key}")
    if errs:
        return errs
    errs += [f"{aid}: unknown starting deck {d}" for d in adv["champions"] if d not in deck_ids]
    pools = adv["pools"]
    for name, ids in pools.items():
        for i in ids:
            if i not in cards and i not in power_ids:
                errs.append(f"{aid}: pool {name} has unknown id {i}")
            elif i in cards and cards[i].get("token"):
                errs.append(f"{aid}: pool {name} contains token {i}")
    nodes = {}
    for n in adv["nodes"]:
        if n["id"] in nodes:
            errs.append(f"{aid}: duplicate node {n['id']}")
        nodes[n["id"]] = n
    for n in adv["nodes"]:
        where = f"{aid}/{n['id']}"
        if n.get("type") not in NODE_TYPES:
            errs.append(f"{where}: unknown node type {n.get('type')}")
            continue
        errs += [f"{where}: links to unknown node {x}" for x in n.get("next", []) if x not in nodes]
        if "next" not in n:
            errs.append(f"{where}: missing next")
        if n["type"] in COMBAT_NODES:
            foe = n.get("enemy", {})
            if foe.get("deck") not in deck_ids and "cards" not in foe:
                errs.append(f"{where}: enemy needs a known deck or a card list")
            errs += [f"{where}: unknown card {c}" for c in foe.get("cards", []) if c not in cards]
            errs += [f"{where}: unknown power {p}" for p in foe.get("powers", []) if p not in power_ids]
        if "reward" in n:
            errs += validate_reward(n["reward"], where, cards, power_ids, pools)
        if n["type"] == "event":
            opts = n.get("event", {}).get("options", [])
            if not opts:
                errs.append(f"{where}: event needs options")
            for i, o in enumerate(opts):
                errs += validate_reward(o.get("reward", {}), f"{where} option {i}", cards, power_ids, pools)
                errs += [f"{where} option {i}: bad cost {k}" for k in o.get("cost", {}) if k not in ("gold", "nexus")]
    starts = adv["start"].get("nodes", [])
    if not starts:
        errs.append(f"{aid}: no start nodes")
    errs += [f"{aid}: unknown start node {s}" for s in starts if s not in nodes]
    # Every node must be reachable, every path must end, and there must be no cycles.
    seen, stack, state = set(), list(starts), {}
    def visit(nid):
        if state.get(nid) == 1:
            errs.append(f"{aid}: route loops back at {nid}")
            return
        if state.get(nid) == 2 or nid not in nodes:
            return
        state[nid] = 1
        for x in nodes[nid].get("next", []):
            visit(x)
        state[nid] = 2
        seen.add(nid)
    for s in starts:
        visit(s)
    errs += [f"{aid}: node {n} cannot be reached" for n in nodes if n not in seen]
    return errs

def validate_pack(pack):
    adventures = load(pack, "adventures")["adventures"] if (pack / "adventures.json").exists() else []
    return validate(load(pack, "cards"), *(load(pack, k)[k] for k in ("decks", "powers", "encounters")), adventures)

if __name__ == "__main__":
    found = validate_pack(pathlib.Path(sys.argv[1]) if len(sys.argv) > 1 else ROOT / "content/base")
    print("\n".join(found) or "Content OK")
    sys.exit(1 if found else 0)
