"""Validate a content pack: schema plus cross references. Usage: python tools/validate_content.py [pack_dir]"""
import json, pathlib, sys
from jsonschema import Draft202012Validator

ROOT = pathlib.Path(__file__).resolve().parent.parent
SCHEMA = json.loads((ROOT / "content/schemas/cards.schema.json").read_text(encoding="utf-8"))
DECK_SIZE = 30
MAX_COPIES = 3

def load(pack, kind):
    return json.loads((pack / f"{kind}.json").read_text(encoding="utf-8"))

def validate(cards_doc, decks, powers, encounters):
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
    def refs(effects, where, has_target):
        for e in effects:
            if "card" in e and (e["card"] not in cards or cards[e["card"]]["type"] != "unit" and e["op"] == "summon"):
                errors.append(f"{where}: bad card reference {e['card']}")
            if e.get("target") == "chosen" and not has_target:
                errors.append(f"{where}: 'chosen' used without a card target")
    for c in cards.values():
        refs(c.get("effects", []), c["id"], "target" in c)
        for a in c.get("abilities", []):
            refs(a["effects"], c["id"], False)
        if "level_up" in c and c["level_up"]["into"] not in cards:
            errors.append(f"{c['id']}: missing level-up card")
    power_ids = set()
    for p in powers:
        power_ids.add(p["id"])
        for a in p["abilities"]:
            sub("ability", a, p["id"])
            refs(a.get("effects", []), p["id"], False)
    deck_ids = set()
    for d in decks:
        deck_ids.add(d["id"])
        if sum(d["cards"].values()) != DECK_SIZE:
            errors.append(f"{d['id']}: deck must contain {DECK_SIZE} cards")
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
    return errors

def validate_pack(pack):
    return validate(load(pack, "cards"), *(load(pack, k)[k] for k in ("decks", "powers", "encounters")))

if __name__ == "__main__":
    found = validate_pack(pathlib.Path(sys.argv[1]) if len(sys.argv) > 1 else ROOT / "content/base")
    print("\n".join(found) or "Content OK")
    sys.exit(1 if found else 0)
