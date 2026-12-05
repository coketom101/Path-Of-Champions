"""Validate a content pack: schema plus cross references. Usage: python tools/validate_content.py [pack_dir]"""
import json, pathlib, sys
from jsonschema import Draft202012Validator

ROOT = pathlib.Path(__file__).resolve().parent.parent
SCHEMA = json.loads((ROOT / "content/schemas/cards.schema.json").read_text(encoding="utf-8"))
DECK_SIZE = 30
LANDMARK_OPS = {"advance_countdown", "destroy_landmark"}
LANDMARK_GROUPS = {"all_ally_landmarks", "all_enemy_landmarks"}
UNIT_GROUPS = {"all_allies", "all_enemies", "all_equipped_allies", "random_enemy", "event_unit", "own_nexus", "enemy_nexus",
               "all_units", "other_allies", "random_ally", "strongest_ally", "weakest_ally", "strongest_enemy", "weakest_enemy",
               "strongest_other_ally", "weakest_other_ally"}
MAX_COPIES = 3
STARTER_MIN, STARTER_MAX = 10, 40
NODE_TYPES = {"encounter", "elite", "boss", "shop", "healer", "card", "power", "relic", "gold", "event", "item", "champion",
              "upgrade", "removal", "treasure", "trader"}
SECRET_KEYS = {"elites", "gold", "powers", "nexus", "visited", "flags", "hint", "wins", "flawless", "heat", "duo"}
STOP_TIERS = {"common", "rare", "epic"}
TRADER_SERVICES = {"reroll", "revive", "heal", "max_nexus", "power", "item", "sell_card", "cut_card", "copy_card",
                   "trade_power", "burden_ware"}
EVENT_REQUIRES = {"gold", "powers", "nexus", "region", "champion", "relic", "flag", "no_flag", "hint"}
RARITIES = {"common", "rare", "epic", "legendary"}
COMBAT_NODES = {"encounter", "elite", "boss"}

def content_files(pack, kind):
    """<kind>.json, then every <kind>/*.json fragment in name order (the game loads them the same way)."""
    main = pack / f"{kind}.json"
    return ([main] if main.exists() else []) + (sorted((pack / kind).glob("*.json")) if (pack / kind).is_dir() else [])

def load(pack, kind):
    files = content_files(pack, kind)
    if not files:
        raise FileNotFoundError(pack / f"{kind}.json")
    doc = json.loads(files[0].read_text(encoding="utf-8"))
    for f in files[1:]:
        doc[kind] = doc.get(kind, []) + json.loads(f.read_text(encoding="utf-8"))[kind]
    return doc

def validate(cards_doc, decks, powers, encounters, adventures=(), relics=(), champions=(), progression=(), constellations=(), economy=()):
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
            refs(e.get("effects", []), where, card_target)
            for option in e.get("options", []):
                refs(option, where, card_target)
            if "card" in e and (e["card"] not in cards or cards[e["card"]]["type"] != "unit" and e["op"] in ("summon", "transform")):
                errors.append(f"{where}: bad card reference {e['card']}")
            target = e.get("target")
            on_landmark = e["op"] in LANDMARK_OPS
            picks = card_target if isinstance(card_target, list) else ([] if card_target is None else [card_target])
            pick_at = {"chosen": [0], "chosen2": [1], "chosen3": [2], "all_chosen": list(range(max(2, len(picks))))}
            for key in ("target", "holder"):
                spec = e.get(key)
                if spec in pick_at and any(i >= len(picks) for i in pick_at[spec]):
                    errors.append(f"{where}: '{spec}' used without enough card targets")
            if target in pick_at:
                for i in pick_at[target]:
                    if i < len(picks) and on_landmark == picks[i].endswith("_unit"):
                        errors.append(f"{where}: {e['op']} cannot use a {picks[i]} target")
            elif on_landmark and target in UNIT_GROUPS:
                errors.append(f"{where}: {e['op']} cannot target {target}")
            elif not on_landmark and target in LANDMARK_GROUPS:
                errors.append(f"{where}: {e['op']} cannot target {target}")
    for c in cards.values():
        refs(c.get("effects", []), c["id"], c.get("targets") or c.get("target"))
        champ = c.get("champion_spell_of")
        if champ is not None and not cards.get(champ, {}).get("champion"):
            errors.append(f"{c['id']}: champion_spell_of must name a champion card")
        for a in c.get("abilities", []):
            refs(a["effects"], c["id"], None)
            if a["trigger"] == "on_countdown" and "countdown" not in c:
                errors.append(f"{c['id']}: on_countdown needs a countdown")
        if "level_up" in c and c["level_up"]["into"] not in cards:
            errors.append(f"{c['id']}: missing level-up card")
        if "level_paths" in c:
            if "level_up" in c:
                errors.append(f"{c['id']}: use level_up or level_paths, not both")
            seen = set()
            for path in c["level_paths"]:
                if path["id"] in seen:
                    errors.append(f"{c['id']}: level path {path['id']} is listed twice")
                seen.add(path["id"])
                if path["into"] not in cards:
                    errors.append(f"{c['id']}: missing level-up card {path['into']} (path {path['id']})")
    power_ids = set()
    for p in powers:
        if p["id"] in power_ids:
            errors.append(f"{p['id']}: duplicate power id")
        power_ids.add(p["id"])
        if not p.get("abilities") and not ("on_gain" in p or "after_win" in p):
            errors.append(f"{p['id']}: needs at least one ability (or on_gain / after_win)")
        for a in p.get("abilities", []):
            sub("ability", a, p["id"])
            refs(a.get("effects", []), p["id"], None)
    for p in powers:
        errors.extend(check_power_rules(p, power_ids))
    deck_ids = set()
    for d in decks:
        deck_ids.add(d["id"])
        size = sum(d["cards"].values())
        if d.get("format") in ("starter", "enemy"):   # "enemy": a foe's copy of a starting deck (tools/card_power_pass.py)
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
        if enc.get("first", 0) not in (0, 1, "random"):
            errors.append(f"{enc['id']}: first must be 0 (you), 1 (the enemy) or \"random\"")
        for side in ("player", "enemy"):
            s = enc[side]
            if s["deck"] not in deck_ids:
                errors.append(f"{enc['id']}: unknown deck {s['deck']}")
            errors.extend(f"{enc['id']}: unknown power {p}" for p in s.get("powers", []) if p not in power_ids)
            if not 0 <= int(s.get("gems", 0)) <= 10:
                errors.append(f"{enc['id']}: starting mana gems must be 0 to 10")
            for key in ("hand", "board"):
                for cid in s.get(key, []):
                    if cid not in cards:
                        errors.append(f"{enc['id']}: unknown card {cid} in starting {key}")
                    elif key == "board" and cards[cid]["type"] not in ("unit", "landmark"):
                        errors.append(f"{enc['id']}: {cid} cannot start on the board")
    relic_ids = set()
    champ_ids = {c["id"] for c in champions}
    for r in relics:
        if r["id"] in relic_ids or r["id"] in power_ids:
            errors.append(f"{r['id']}: duplicate relic or power id")
        relic_ids.add(r["id"])
        if r.get("rarity") not in RARITIES:
            errors.append(f"{r['id']}: unknown rarity {r.get('rarity')}")
        if "champion" in r and r["champion"] not in champ_ids:
            errors.append(f"{r['id']}: unknown champion {r['champion']}")
        for a in r["abilities"]:
            sub("ability", a, r["id"])
            refs(a.get("effects", []), r["id"], None)
    templates = {}
    for t in progression:
        templates[t["id"]] = t
        steps = t.get("xp_to_next", [])
        if len(steps) < int(t.get("max_level", 50)) - 1 or any(int(x) <= 0 for x in steps):
            errors.append(f"{t['id']}: xp_to_next needs a positive value for every level")
        for e in t.get("rewards", []):
            errors.extend(check_level_reward(e, t["id"], cards, power_ids, relic_ids))
    for c in champions:
        cid = c["id"]
        if c.get("card") not in cards or not cards[c["card"]].get("champion"):
            errors.append(f"{cid}: card must be a champion card")
        if c.get("starter_deck") not in deck_ids:
            errors.append(f"{cid}: unknown starter deck")
        if c.get("progression", "base:default_levels") not in templates:
            errors.append(f"{cid}: unknown progression template")
        if c.get("signature_relic") and c["signature_relic"] not in relic_ids:
            errors.append(f"{cid}: unknown signature relic")
        errors.extend(f"{cid}: unknown support card {x}" for x in c.get("support_cards", []) if x not in cards)
        if len(c.get("support_cards", [])) > 6:
            errors.append(f"{cid}: at most 6 support cards")
        for e in c.get("level_rewards", []):
            errors.extend(check_level_reward(e, cid, cards, power_ids, relic_ids))
        spell = c.get("champion_spell", "")
        if spell and (spell not in cards or cards[spell].get("type") != "spell"):
            errors.append(f"{cid}: champion spell must be a known spell card")
        for form in c.get("forms", []):
            if form not in cards or cards[form].get("type") != "unit":
                errors.append(f"{cid}: form {form} must be a known unit card")
        unknown = set(c.get("unlock", {})) - {"adventures_won", "champion_level"}
        errors.extend(f"{cid}: unknown unlock rule {k}" for k in unknown)
    for adv in adventures:
        errors.extend(validate_adventure(adv, cards, deck_ids, power_ids | relic_ids, champ_ids, {a["id"] for a in adventures}))
    for con in constellations:
        errors.extend(validate_constellation(con, cards, power_ids, relic_ids, champ_ids))
    for c in cards.values():
        for path in c.get("level_paths", []):
            need = path.get("requires_power", "")
            if need and need not in power_ids and need not in relic_ids:
                errors.append(f"{c['id']}: level path {path['id']} requires unknown power {need}")
    for eco in economy:
        tables = [("default", eco.get("default_rewards", {}))] + list(eco.get("adventure_rewards", {}).items())
        for adv_id, table in tables:
            if adv_id != "default" and adv_id not in {a["id"] for a in adventures}:
                errors.append(f"{eco['id']}: unknown adventure {adv_id}")
            for outcome_name, outcome in table.items():
                errors.extend(f"{eco['id']}/{adv_id}: unknown currency {k}" for k in outcome if k not in CURRENCIES and not (k == "relics" and outcome_name == "win"))
                errors.extend(f"{eco['id']}/{adv_id}: unknown relic {r}" for r in outcome.get("relics", []) if r not in relic_ids)
        errors.extend(f"{eco['id']}: unknown currency {k}" for k in eco.get("per_battle_win", {}) if k not in CURRENCIES)
    return errors

POWER_BONUS_KEYS = {"gold", "heal", "max_nexus", "rerolls", "revives"}
REQUIREMENT_KEYS = {"power", "any_power", "deck", "at_least", "powers_at_least"}

def check_power_rules(p, power_ids):
    """Adventure power rules: excludes, requires, weight, stack, synergy, on_gain, after_win (see adventure_run.gd)."""
    errs, where = [], p["id"]
    errs += [f"{where}: excludes unknown power {x}" for x in p.get("excludes", []) if x not in power_ids]
    if where in p.get("excludes", []):
        errs.append(f"{where}: excludes itself")
    for r in p.get("requires", []):
        if not isinstance(r, dict) or not r or set(r) - REQUIREMENT_KEYS:
            errs.append(f"{where}: bad requirement {r}")
            continue
        refs = ([r["power"]] if "power" in r else []) + list(r.get("any_power", []))
        errs += [f"{where}: requires unknown power {x}" for x in refs if x not in power_ids]
        if where in refs:
            errs.append(f"{where}: requires itself")
    for key in ("weight", "stack"):
        if key in p and not (isinstance(p[key], (int, float)) and p[key] >= 0):
            errs.append(f"{where}: {key} must be a number of 0 or more")
    if "synergy" in p and not isinstance(p["synergy"].get("deck"), str):
        errs.append(f"{where}: synergy needs a deck tag")
    for key in ("on_gain", "after_win"):
        for k, v in p.get(key, {}).items():
            if k not in POWER_BONUS_KEYS or not isinstance(v, int):
                errs.append(f"{where}: {key}.{k} must be one of {sorted(POWER_BONUS_KEYS)} with a whole number")
    return errs


LEVEL_REWARD_KEYS = {"max_nexus", "start_gold", "heal_bonus", "relic_slots", "revives", "rerolls", "powers", "cards", "relics", "items"}

def check_level_reward(e, where, cards, power_ids, relic_ids):
    errs = []
    if not 2 <= int(e.get("level", 0)) <= 50:
        errs.append(f"{where}: level reward needs a level from 2 to 50")
    r = e.get("reward", {})
    errs += [f"{where}: unknown level reward {k}" for k in r if k not in LEVEL_REWARD_KEYS]
    errs += [f"{where}: unknown card {x}" for x in r.get("cards", []) if x not in cards]
    errs += [f"{where}: unknown power {x}" for x in r.get("powers", []) if x not in power_ids]
    errs += [f"{where}: unknown relic {x}" for x in r.get("relics", []) if x not in relic_ids]
    return errs

CURRENCIES = {"fragments", "wild_fragments", "star_crystals", "nova_crystals", "gemstones", "stardust"}
NODE_KINDS = {"star", "bonus", "regional", "custom"}

def validate_constellation(con, cards, power_ids, relic_ids, champ_ids):
    cid = con.get("id", "?")
    errs = []
    if con.get("champion") not in champ_ids:
        errs.append(f"{cid}: unknown champion {con.get('champion')}")
    nodes = {}
    for n in con.get("nodes", []):
        if n["id"] in nodes:
            errs.append(f"{cid}: duplicate node {n['id']}")
        nodes[n["id"]] = n
    for n in nodes.values():
        where = f"{cid}/{n['id']}"
        if n.get("kind") not in NODE_KINDS:
            errs.append(f"{where}: unknown kind {n.get('kind')}")
        errs += [f"{where}: requires unknown node {r}" for r in n.get("requires", []) if r not in nodes]
        if n.get("replaces") and n["replaces"] not in nodes:
            errs.append(f"{where}: replaces unknown node {n['replaces']}")
        errs += [f"{where}: unknown currency {k}" for k in n.get("cost", {}) if k not in CURRENCIES]
        errs += [f"{where}: negative cost" for v in n.get("cost", {}).values() if int(v) < 0]
        errs += check_level_reward({"level": 2, "reward": n.get("effect", {})}, where, cards, power_ids, relic_ids)
    # Prerequisites must not loop.
    state = {}
    def visit(nid):
        if state.get(nid) == 1:
            errs.append(f"{cid}: prerequisite loop at {nid}")
            return
        if state.get(nid) == 2 or nid not in nodes:
            return
        state[nid] = 1
        for r in nodes[nid].get("requires", []):
            visit(r)
        state[nid] = 2
    for nid in nodes:
        visit(nid)
    return errs

def validate_reward(r, where, cards, power_ids, pools):
    errs = []
    allowed = {"gold", "heal", "max_nexus", "cards", "powers", "choose", "count", "pool", "copies", "min_rarity",
               "target", "support_items", "then", "versions"}
    errs += [f"{where}: unknown reward field {k}" for k in r if k not in allowed]
    if r.get("target", "") not in ("", "champion"):
        errs.append(f"{where}: target must be champion")
    if "versions" in r and r["versions"] not in (1, 2, 3):
        errs.append(f"{where}: versions must be 1 to 3")
    if "support_items" in r and r["support_items"] not in (0, 1, 2, 3):
        errs.append(f"{where}: support_items must be 0 to 3")
    if "then" in r:
        if not isinstance(r["then"], dict):
            errs.append(f"{where}: then must be a reward object")
        else:
            errs += validate_reward(r["then"], where + " then", cards, power_ids, pools)
    errs += [f"{where}: unknown card {c}" for c in r.get("cards", []) if c not in cards]
    errs += [f"{where}: unknown power {p}" for p in r.get("powers", []) if p not in power_ids]
    if r.get("choose", "") not in ("", "card", "power", "relic", "item", "champion", "upgrade"):
        errs.append(f"{where}: choose must be card, power, relic, item, champion or upgrade")
    if r.get("min_rarity", "common") not in ("common", "rare", "epic", "legendary"):
        errs.append(f"{where}: min_rarity must be common, rare, epic or legendary")
    if "copies" in r and r["copies"] not in (1, 2, 3):
        errs.append(f"{where}: copies must be 1 to 3")
    if r.get("pool") and r["pool"] not in pools:
        errs.append(f"{where}: unknown pool {r['pool']}")
    return errs

def validate_event_option(o, where, cards, deck_ids, power_ids, pools):
    """An event option and its wayfarer extras (src/adventure/wayfarers.gd): requires, outcomes, fight, flags."""
    errs = validate_reward(o.get("reward", {}), where, cards, power_ids, pools)
    errs += [f"{where}: bad cost {k}" for k in o.get("cost", {}) if k not in ("gold", "nexus")]
    errs += [f"{where}: unknown requirement {k}" for k in o.get("requires", {}) if k not in EVENT_REQUIRES]
    if not isinstance(o.get("flags", []), list):
        errs.append(f"{where}: flags must be a list")
    for j, oc in enumerate(o.get("outcomes", [])):
        errs += validate_reward(oc.get("reward", {}), f"{where} outcome {j}", cards, power_ids, pools)
        errs += [f"{where} outcome {j}: bad cost {k}" for k in oc.get("cost", {}) if k not in ("gold", "nexus")]
        if not isinstance(oc.get("weight", 1), int) or not 0 <= oc.get("weight", 1) <= 1000:
            errs.append(f"{where} outcome {j}: weight must be 0 to 1000")
    if "fight" in o:
        foe = o["fight"].get("enemy", {}) if isinstance(o["fight"], dict) else {}
        if foe.get("deck") not in deck_ids and "cards" not in foe:
            errs.append(f"{where}: the fight's enemy needs a known deck or a card list")
        errs += [f"{where}: unknown card {c}" for c in foe.get("cards", []) if c not in cards]
        errs += [f"{where}: unknown power {p}" for p in foe.get("powers", []) if p not in power_ids]
        errs += validate_reward(o["fight"].get("reward", {}), f"{where} fight", cards, power_ids, pools)
    return errs

def validate_services(services, where):
    errs = []
    if not isinstance(services, list) or not services:
        return [f"{where}: services must be a non-empty list"]
    for i, sv in enumerate(services):
        if sv.get("service") not in TRADER_SERVICES:
            errs.append(f"{where} service {i}: unknown service {sv.get('service')}")
        errs += [f"{where} service {i}: bad price {k}" for k in sv.get("price", {}) if k not in ("gold", "nexus")]
        if not 1 <= float(sv.get("growth", 1)) <= 5:
            errs.append(f"{where} service {i}: growth must be 1 to 5")
        if sv.get("min_rarity", "common") not in RARITIES:
            errs.append(f"{where} service {i}: bad min_rarity")
    return errs

def validate_stops(stops, cards, deck_ids, power_ids, items=()):
    """stops.json: the stop tier table, traders and library events."""
    errs, seen = [], set()
    for e in stops:
        sid = e.get("id", "?")
        if sid in seen:
            errs.append(f"duplicate stop {sid}")
        seen.add(sid)
        kind = e.get("kind")
        if kind == "tiers":
            for t, cfg in e.get("tiers", {}).items():
                if t not in STOP_TIERS:
                    errs.append(f"{sid}: unknown tier {t}")
                errs += [f"{sid} {t}: unknown field {k}" for k in cfg
                         if k not in ("weight", "extra_options", "bonus_gold", "heal_bonus", "price_mult", "min_rarity")]
            errs += [f"{sid}: unknown stop type {t}" for t in e.get("types", []) if t not in NODE_TYPES]
        elif kind == "trader":
            errs += validate_services(e.get("services"), sid)
            if any(s.get("service") == "burden_ware" for s in e.get("services", [])) and not any(i.get("archetype") == "burden" for i in items):
                errs.append(f"{sid}: burden wares need items with archetype burden")
        elif kind == "event":
            opts = e.get("event", {}).get("options", [])
            if not opts:
                errs.append(f"{sid}: event needs options")
            for i, o in enumerate(opts):
                if not o.get("label"):
                    errs.append(f"{sid} option {i}: needs a label")
                errs += validate_event_option(o, f"{sid} option {i}", cards, deck_ids, power_ids, {})
        else:
            errs.append(f"{sid}: kind must be tiers, trader or event")
    return errs

JOURNEY_REWARDS = set(CURRENCIES) | {"relic_rarity"}

def validate_journeys(journeys, adventures, champ_ids):
    """Champion journey templates (src/progression/journeys.gd)."""
    errs, adv = [], {a["id"]: a for a in adventures}
    defaults = [j for j in journeys if j.get("default")]
    if len(defaults) > 1:
        errs.append("journeys may have only one default template")
    for j in journeys:
        jid = j.get("id", "?")
        if j.get("champion") and j["champion"] not in champ_ids:
            errs.append(f"{jid}: unknown champion {j['champion']}")
        # A story journey tells the champion's own tale over the default legs: story [{name?, intro, outro}].
        story = j.get("story", [])
        if not isinstance(story, list) or not all(isinstance(p, dict) and isinstance(p.get("intro"), str) and p["intro"]
                                                   and isinstance(p.get("outro"), str) and p["outro"] for p in story):
            errs.append(f"{jid}: each story part needs intro and outro text")
        elif story and not j.get("champion"):
            errs.append(f"{jid}: a story belongs to a champion")
        legs = j.get("legs", [])
        if not legs and not story:
            errs.append(f"{jid}: needs legs or a story")
        for i, leg in enumerate(legs):
            w = f"{jid} leg {i + 1}"
            if not leg.get("name"):
                errs.append(f"{w}: needs a name")
            if leg.get("adventure") and leg["adventure"] not in adv:
                errs.append(f"{w}: unknown adventure {leg['adventure']}")
            if not 0 <= int(leg.get("stars", 0)) <= 6:
                errs.append(f"{w}: stars must be 0 to 6")
            if int(leg.get("min_difficulty", 1)) > int(leg.get("max_difficulty", 10)):
                errs.append(f"{w}: min_difficulty is above max_difficulty")
            for k, v in leg.get("reward", {}).items():
                if k not in JOURNEY_REWARDS:
                    errs.append(f"{w}: unknown reward {k}")
                elif k == "relic_rarity" and v not in RARITIES:
                    errs.append(f"{w}: relic_rarity must be a rarity")
                elif k != "relic_rarity" and (not isinstance(v, int) or not 0 <= v <= 100000):
                    errs.append(f"{w}: {k} must be 0 to 100000")
    return errs

def validate_relic_sets(sets, relic_ids, powers):
    """Relic sets (src/content/relic_sets.gd): 2 to 6 relics and bonuses {count, power}; bonus powers are set_bonus."""
    errs, by_id = [], {p["id"]: p for p in powers}
    for st in sets:
        sid = st.get("id", "?")
        errs += [f"{sid}: unknown field {k}" for k in st if k not in ("id", "name", "text", "relics", "bonuses")]
        relics = st.get("relics", [])
        if not st.get("name"):
            errs.append(f"{sid}: needs a name")
        if not 2 <= len(relics) <= 6 or len(set(relics)) != len(relics):
            errs.append(f"{sid}: needs 2 to 6 different relics")
        errs += [f"{sid}: unknown relic {r}" for r in relics if r not in relic_ids]
        if not st.get("bonuses"):
            errs.append(f"{sid}: needs bonuses")
        for b in st.get("bonuses", []):
            if not isinstance(b.get("count"), int) or not 2 <= b["count"] <= max(2, len(relics)):
                errs.append(f"{sid}: bonus count must be 2 to {len(relics)}")
            p = by_id.get(b.get("power"))
            if p is None:
                errs.append(f"{sid}: unknown bonus power {b.get('power')}")
            elif not p.get("set_bonus") or p.get("weight", 1) != 0:
                errs.append(f"{sid}: bonus power {p['id']} needs set_bonus true and weight 0")
    return errs

def validate_marks(marks, power_ids, champion_ids=None):
    """Champion Marks (src/progression/marks.gd): a power, a star requirement and a cost in currencies. A mark with
    "champion" belongs to that champion only (tools/champion_marks.py gives every champion its own)."""
    errs = []
    for m in marks:
        mid = m.get("id", "?")
        errs += [f"{mid}: unknown field {k}" for k in m if k not in ("id", "name", "power", "stars", "cost", "text", "champion")]
        if "champion" in m and champion_ids is not None and m["champion"] not in champion_ids:
            errs.append(f"{mid}: unknown champion {m['champion']}")
        if not m.get("name"):
            errs.append(f"{mid}: needs a name")
        if m.get("power") not in power_ids:
            errs.append(f"{mid}: unknown power {m.get('power')}")
        if not isinstance(m.get("stars", 3), int) or not 0 <= m.get("stars", 3) <= 6:
            errs.append(f"{mid}: stars must be 0 to 6")
        errs += _bundle_errs(f"{mid} cost", m.get("cost", {}))
    return errs

CURSE_FIELDS = {"id", "name", "text", "heat", "group", "mutators", "start", "run", "unlock"}
CURSE_MUTATORS = {"enemy_powers", "player_powers", "enemy_nexus", "ai_level"}
CURSE_START = {"nexus", "gold", "rerolls", "revives"}
CURSE_RUN = {"price_percent", "heal_percent", "reward_options"}
CURSE_PAY = {"reward_percent_per_heat", "max_reward_percent", "gold_per_win_per_heat", "partner_xp_percent"}

def validate_curses(curses, power_ids):
    """Curses (src/adventure/run_extras.gd): optional run mutators with heat that raises rewards."""
    errs, ids = [], set()
    for c in curses:
        cid = c.get("id", "?")
        if cid in ids:
            errs.append(f"duplicate curse {cid}")
        ids.add(cid)
        errs += [f"{cid}: unknown field {k}" for k in c if k not in CURSE_FIELDS]
        if not c.get("name") or not isinstance(c.get("text", ""), str) or not c.get("text"):
            errs.append(f"{cid}: needs a name and text")
        if not isinstance(c.get("heat"), int) or not 1 <= c["heat"] <= 5:
            errs.append(f"{cid}: heat must be 1 to 5")
        mut = c.get("mutators", {})
        errs += [f"{cid}: unknown mutator {k}" for k in mut if k not in CURSE_MUTATORS]
        for k in ("enemy_powers", "player_powers"):
            errs += [f"{cid}: unknown power {x}" for x in mut.get(k, []) if x not in power_ids]
        if mut.get("ai_level", "normal") not in ("easy", "normal", "hard"):
            errs.append(f"{cid}: ai_level must be easy, normal or hard")
        if not isinstance(mut.get("enemy_nexus", 0), int) or not -20 <= mut.get("enemy_nexus", 0) <= 50:
            errs.append(f"{cid}: enemy_nexus must be -20 to 50")
        for part, keys, lo, hi in (("start", CURSE_START, -999, 999), ("run", CURSE_RUN, -100, 500)):
            for k, v in c.get(part, {}).items():
                if k not in keys:
                    errs.append(f"{cid}: unknown {part} change {k}")
                elif not isinstance(v, int) or not lo <= v <= hi:
                    errs.append(f"{cid}: {part} {k} must be a whole number from {lo} to {hi}")
        un = c.get("unlock", {})
        errs += [f"{cid}: unlock only knows adventures_won" for k in un if k != "adventures_won"]
        if not any(c.get(k) for k in ("mutators", "start", "run")):
            errs.append(f"{cid}: a curse needs mutators, start or run changes")
    return errs

DUO_FIELDS = {"id", "name", "text", "champions", "match", "powers", "start", "priority"}

def validate_duos(duos, power_ids, champ_ids):
    """Duo bonuses (src/adventure/run_extras.gd): a named pair or a rule, with powers and start changes."""
    errs, ids = [], set()
    for d in duos:
        did = d.get("id", "?")
        if did in ids:
            errs.append(f"duplicate duo {did}")
        ids.add(did)
        errs += [f"{did}: unknown field {k}" for k in d if k not in DUO_FIELDS]
        if not d.get("name"):
            errs.append(f"{did}: needs a name")
        pair, match = d.get("champions"), d.get("match")
        if (pair is None) == (match is None):
            errs.append(f"{did}: needs either champions (a pair) or match (a rule)")
        if pair is not None:
            if not isinstance(pair, list) or len(pair) != 2 or pair[0] == pair[1]:
                errs.append(f"{did}: champions must be two different champions")
            else:
                errs += [f"{did}: unknown champion {x}" for x in pair if champ_ids and x not in champ_ids]
        if match is not None:
            ok = isinstance(match, dict) and len(match) == 1 and (
                match.get("same") in ("region", "playstyle") or match.get("any") is True or
                (isinstance(match.get("styles"), list) and len(match["styles"]) == 2 and all(isinstance(x, str) for x in match["styles"])))
            if not ok:
                errs.append(f"{did}: match must be {{same: region|playstyle}}, {{styles: [a, b]}} or {{any: true}}")
        errs += [f"{did}: unknown power {x}" for x in d.get("powers", []) if x not in power_ids]
        for k, v in d.get("start", {}).items():
            if k not in CURSE_START or not isinstance(v, int) or not -50 <= v <= 200:
                errs.append(f"{did}: start {k} must be nexus, gold, rerolls or revives, -50 to 200")
        if not isinstance(d.get("priority", 0), int) or not 0 <= d.get("priority", 0) <= 1000:
            errs.append(f"{did}: priority must be 0 to 1000")
    return errs

def validate_adventure(adv, cards, deck_ids, power_ids, champ_ids=frozenset(), adv_ids=frozenset()):
    aid = adv.get("id", "?")
    errs = []
    for key in ("id", "name", "champions", "start", "nodes", "pools"):
        if key not in adv:
            errs.append(f"{aid}: missing {key}")
    if errs:
        return errs
    errs += [f"{aid}: unlock needs unknown adventure {x}" for x in adv.get("unlock", {}).get("completed", []) if x not in adv_ids]
    errs += [f"{aid}: node_effect_pool has unknown power {p}" for p in adv.get("node_effect_pool", []) if p not in power_ids]
    if "node_effects" in adv and not isinstance(adv["node_effects"], bool):
        errs.append(f"{aid}: node_effects must be true or false")
    if "stop_tiers" in adv and not isinstance(adv["stop_tiers"], bool):
        errs.append(f"{aid}: stop_tiers must be true or false")
    for k, v in adv.get("enemy_scaling", {}).items():
        if k == "stats_from_powers":
            if not isinstance(v, dict):
                errs.append(f"{aid}: enemy_scaling stats_from_powers must be an object")
                continue
            for k2, v2 in v.items():
                if k2 not in ("start", "per", "max", "stats", "effects", "gems") or not isinstance(v2, (int, float)) or not 0 <= v2 <= 20:
                    errs.append(f"{aid}: enemy_scaling stats_from_powers {k2} must be start, per, max, stats, effects or gems, 0 to 20")
            continue
        if k not in ("per_power", "per_support", "per_item", "max") or not isinstance(v, (int, float)) or not 0 <= v <= 200:
            errs.append(f"{aid}: enemy_scaling {k} must be per_power, per_support, per_item or max, 0 to 200")
    mut = adv.get("mutators", {})
    for key in ("enemy_powers", "player_powers"):
        errs += [f"{aid}: mutator {key} has unknown power {p}" for p in mut.get(key, []) if p not in power_ids]
    errs += [f"{aid}: unknown champion {d}" for d in adv["champions"] if d not in champ_ids and d not in deck_ids]
    pools = adv["pools"]
    for name, ids in pools.items():
        if name == "items":
            continue   # checked by validate_item_refs
        if name == "champions":
            errs += [f"{aid}: champion pool has unknown champion {i}" for i in ids if i not in champ_ids]
            continue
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
            errs += [f"{where}: unknown card {c}" for c in foe.get("hand", []) + foe.get("board", []) if c not in cards]
            if foe.get("effect", "none") not in power_ids and foe.get("effect", "none") != "none":
                errs.append(f"{where}: unknown enemy effect {foe['effect']}")
        if "reward" in n:
            errs += validate_reward(n["reward"], where, cards, power_ids, pools)
        if "secret" in n:
            sc = n["secret"]
            if not isinstance(sc, dict) or not sc:
                errs.append(f"{where}: secret must be an object of conditions")
            else:
                errs += [f"{where}: unknown secret condition {k}" for k in sc if k not in SECRET_KEYS]
                errs += [f"{where}: secret needs unknown node {x}" for x in sc.get("visited", []) if x not in nodes]
        if n["type"] == "event":
            opts = n.get("event", {}).get("options", [])
            if not opts:
                errs.append(f"{where}: event needs options")
            for i, o in enumerate(opts):
                errs += validate_event_option(o, f"{where} option {i}", cards, deck_ids, power_ids, pools)
        if "tier" in n and n["tier"] not in STOP_TIERS:
            errs.append(f"{where}: tier must be common, rare or epic")
        if n["type"] == "trader" and "services" in n:
            errs += validate_services(n["services"], where)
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

ITEM_SLOTS = {"unit", "champion", "spell", "equipment", "landmark"}

def validate_items(items, cards, champ_ids):
    """Card items: schema, card references inside their effects, and fields that fit the slots they go on."""
    errs = []
    seen = set()
    schema = {"$ref": "#/$defs/item", "$defs": SCHEMA["$defs"]}
    for it in items:
        where = it.get("id", "?")
        errs += [f"{where}: {e.message}" for e in Draft202012Validator(schema).iter_errors(it)]
        if where in seen:
            errs.append(f"duplicate item {where}")
        seen.add(where)
        if "@" in where:
            errs.append(f"{where}: ids cannot contain @")
        def walk(effects):
            for e in effects:
                walk(e.get("effects", []))
                for option in e.get("options", []):
                    walk(option)
                if "card" in e and e["card"] not in cards:
                    errs.append(f"{where}: unknown card {e['card']}")
        walk(it.get("effects", []))
        for a in it.get("abilities", []):
            walk(a["effects"])
        slots = set(it.get("applies_to", []))
        if (it.get("effects") or it.get("cast_again")) and slots - {"spell"}:
            errs.append(f"{where}: spell effects only fit items that go on spells only")
        if it.get("abilities") and "spell" in slots:
            errs.append(f"{where}: abilities do not fit spells")
        if "countdown" in it and slots != {"landmark"}:
            errs.append(f"{where}: countdown changes fit landmark items only")
        if it.get("champion") and it["champion"] not in champ_ids:
            errs.append(f"{where}: unknown champion {it['champion']}")
    return errs

def validate_item_refs(item_ids, items_by_id, cards, champions, constellations, adventures, encounters):
    """Every {card, item} pair and item pool must name known content, and the item must fit the card."""
    errs = []
    slot = lambda c: "champion" if c.get("type") == "unit" and c.get("champion") else c.get("type")
    def pairs(lst, where):
        for p in lst:
            if p.get("card") not in cards:
                errs.append(f"{where}: unknown card {p.get('card')}")
            elif p.get("item") not in item_ids:
                errs.append(f"{where}: unknown item {p.get('item')}")
            elif slot(cards[p["card"]]) not in items_by_id[p["item"]]["applies_to"]:
                errs.append(f"{where}: {p['item']} cannot go on {p['card']}")
    for ch in champions:
        for e in ch.get("level_rewards", []):
            pairs(e.get("reward", {}).get("items", []), ch["id"])
    for con in constellations:
        for n in con.get("nodes", []):
            pairs(n.get("effect", {}).get("items", []), f"{con['id']}/{n['id']}")
    for enc in encounters:
        for side in ("player", "enemy"):
            pairs(enc[side].get("items", []), f"{enc['id']} {side}")
    for adv in adventures:
        errs += [f"{adv['id']}: item pool has unknown item {i}" for i in adv.get("pools", {}).get("items", []) if i not in item_ids]
        for n in adv["nodes"]:
            pairs(n.get("enemy", {}).get("items", []), f"{adv['id']}/{n['id']}")
    return errs

QUEST_PERIODS = {"daily", "weekly", "monthly", "achievement"}
GOAL_STATS = {"adventures_played", "adventures_won", "nightmares_won", "battles_won", "elites_won", "bosses_won", "gold_earned",
              "cards_added", "items_added", "powers_gained", "supports_recruited", "relics_found", "champion_levels", "modes_won",
              "cards_played", "spells_cast", "champion_levelups", "nexus_strikes", "units_destroyed", "blocks", "single_battles_won",
              "tournaments_won", "champion_level", "stars_unlocked", "champions_unlocked", "legend_level", "endless_floor", "regions_won"}
STATE_GOAL_STATS = {"champion_level", "stars_unlocked", "champions_unlocked", "legend_level", "endless_floor", "regions_won"}
QUEST_PICKS = {"champion", "region", "adventure"}
WEEKDAYS = {"mon", "tue", "wed", "thu", "fri", "sat", "sun"}
QUEST_FIELDS = {"id", "name", "text", "period", "stat", "target", "champion", "adventure", "region", "mode", "each_champion", "pick",
                "weight", "weekdays", "reward", "order"}

def validate_quests(quests, champ_ids, adv_ids, relic_ids, mode_ids=None):
    errs, seen = [], set()
    for q in quests:
        qid = q.get("id", "?")
        period = q.get("period")
        errs += [f"{qid}: unknown field {k}" for k in q if k not in QUEST_FIELDS]
        if q.get("stat") in STATE_GOAL_STATS and period != "achievement":
            errs.append(f"{qid}: {q['stat']} can only be counted by an achievement")
        if mode_ids is not None and q.get("mode") and q["mode"] not in mode_ids:
            errs.append(f"{qid}: unknown mode {q['mode']}")
        if (q.get("region") or q.get("mode")) and (q.get("champion") or q.get("adventure")):
            errs.append(f"{qid}: region and mode can't be combined with a champion or adventure")
        if q.get("each_champion") and (period != "achievement" or q.get("champion")):
            errs.append(f"{qid}: each_champion is for achievements without a champion")
        if "pick" in q and (q["pick"] not in QUEST_PICKS or period == "achievement" or q.get(q["pick"])):
            errs.append(f"{qid}: bad pick {q['pick']}")
        if "weight" in q and not (isinstance(q["weight"], int) and 1 <= q["weight"] <= 100):
            errs.append(f"{qid}: weight must be 1 to 100")
        if "weekdays" in q and (period != "daily" or not q["weekdays"] or any(d not in WEEKDAYS for d in q["weekdays"])):
            errs.append(f"{qid}: weekdays must be a daily quest's list of mon..sun")
        qid = q.get("id", "?")
        if qid in seen:
            errs.append(f"{qid}: duplicate id")
        seen.add(qid)
        if q.get("period") not in QUEST_PERIODS:
            errs.append(f"{qid}: unknown period {q.get('period')}")
        if q.get("stat") not in GOAL_STATS:
            errs.append(f"{qid}: unknown stat {q.get('stat')}")
        if not isinstance(q.get("target"), int) or not 1 <= q["target"] <= 100000:
            errs.append(f"{qid}: target must be 1 to 100000")
        if q.get("champion") and q["champion"] not in champ_ids:
            errs.append(f"{qid}: unknown champion {q['champion']}")
        if q.get("adventure") and q["adventure"] not in adv_ids:
            errs.append(f"{qid}: unknown adventure {q['adventure']}")
        for k, v in q.get("reward", {}).items():
            if k == "relics":
                errs += [f"{qid}: unknown relic {r}" for r in v if r not in relic_ids]
            elif k != "legend_xp" and k not in CURRENCIES:
                errs.append(f"{qid}: unknown reward {k}")
    return errs

def validate_legend(legend):
    errs = []
    for l in legend:
        steps = l.get("xp_to_next", [])
        if len(steps) < int(l.get("max_level", 50)) - 1 or any(int(x) <= 0 for x in steps):
            errs.append(f"{l.get('id')}: xp_to_next needs a positive value for every level")
        for e in l.get("rewards", []):
            errs += [f"{l.get('id')} level {e.get('level')}: unknown currency {k}" for k in e.get("reward", {}) if k not in CURRENCIES]
        sched = l.get("schedule", {})
        if not isinstance(sched.get("reset_hour", 0), int) or not 0 <= sched.get("reset_hour", 0) <= 23:
            errs.append(f"{l.get('id')}: schedule reset_hour must be 0 to 23")
        if sched.get("week_start", "mon") not in WEEKDAYS:
            errs.append(f"{l.get('id')}: schedule week_start must be mon..sun")
        for k in ("daily", "weekly", "monthly"):
            if not isinstance(sched.get(k, 1), int) or not 0 <= sched.get(k, 1) <= 10:
                errs.append(f"{l.get('id')}: schedule {k} must be 0 to 10 quests")
        errs += [f"{l.get('id')}: schedule rerolls for {k} must be 0 to 10" for k, v in sched.get("rerolls", {}).items()
                 if k not in ("daily", "weekly", "monthly") or not isinstance(v, int) or not 0 <= v <= 10]
        errs += [f"{l.get('id')}: unknown schedule field {k}" for k in sched
                 if k not in ("reset_hour", "week_start", "daily", "weekly", "monthly", "rerolls")]
    return errs

POWER_NUMBERS = ("unit_stats", "champion_stats", "effects", "power_effects", "nexus", "level_up_needed")

def validate_power_levels(levels, keyword_ids):
    """Power Fantasy levels (src/engine/power_fantasy.gd): multipliers 0.1-10 and an optional level-up payoff."""
    errs = []
    for lvl in levels:
        lid = lvl.get("id", "?")
        if not lvl.get("name"):
            errs.append(f"{lid}: needs a name")
        for side in ("player", "enemy"):
            block = lvl.get(side, {})
            if not isinstance(block, dict):
                errs.append(f"{lid}: {side} must be an object")
                continue
            for k, v in block.items():
                if k in POWER_NUMBERS:
                    if not isinstance(v, (int, float)) or not 0.1 <= v <= 10:
                        errs.append(f"{lid} {side}: {k} must be a number from 0.1 to 10")
                elif k == "level_up":
                    for kw in v.get("keywords", []):
                        if kw not in keyword_ids:
                            errs.append(f"{lid} {side}: unknown keyword {kw}")
                    for stat in ("power", "health"):
                        if not isinstance(v.get(stat, 0), int):
                            errs.append(f"{lid} {side}: level_up {stat} must be a whole number")
                else:
                    errs.append(f"{lid} {side}: unknown key {k}")
    return errs

MODE_KINDS = {"random", "daily", "weekly", "monthly", "boss_rush", "endless", "draft", "double", "nightmare_week", "trial", "world"}
MODE_START_KEYS = {"nexus", "gold", "revives", "rerolls", "powers"}
MODE_MUTATOR_KEYS = {"enemy_powers", "player_powers", "enemy_nexus", "enemy_items", "ai_level"}

def _mode_rules(mid, rules, power_ids):
    """The "mutators" and "start" of a mode or of one of its twists."""
    errs = []
    mut, start = rules.get("mutators", {}), rules.get("start", {})
    errs += [f"{mid}: unknown mutator {k}" for k in mut if k not in MODE_MUTATOR_KEYS]
    errs += [f"{mid}: unknown start key {k}" for k in start if k not in MODE_START_KEYS]
    for key in ("enemy_powers", "player_powers"):
        errs += [f"{mid}: unknown power {p}" for p in mut.get(key, []) if p not in power_ids]
    errs += [f"{mid}: unknown power {p}" for p in start.get("powers", []) if p not in power_ids]
    if mut.get("ai_level", "normal") not in ("easy", "normal", "hard"):
        errs.append(f"{mid}: ai_level must be easy, normal or hard")
    for k, v in start.items():
        if k != "powers" and not isinstance(v, int):
            errs.append(f"{mid}: start {k} must be a whole number")
    return errs

def _bundle_errs(where, bundle, relic_ids=None):
    if not isinstance(bundle, dict):
        return [f"{where}: must be an object of currencies"]
    errs = [f"{where}: unknown currency {k}" for k in bundle if k not in CURRENCIES and not (k == "relics" and relic_ids is not None)]
    errs += [f"{where}: {k} must be a whole number of 0 or more" for k, v in bundle.items() if k != "relics" and (not isinstance(v, int) or v < 0)]
    if relic_ids is not None:
        errs += [f"{where}: unknown relic {r}" for r in bundle.get("relics", []) if r not in relic_ids]
    return errs

def validate_world(m, adv_ids, relic_ids):
    """World adventures (kind "world", src/adventure/world.gd): chapters, checkpoints and rewards."""
    mid, errs = m.get("id", "?"), []
    chapters = m.get("chapters", [])
    if not isinstance(chapters, list) or not 2 <= len(chapters) <= 8:
        errs.append(f"{mid}: a world needs 2 to 8 chapters")
        chapters = []
    errs += [f"{mid}: unknown chapter adventure {a}" for a in chapters if adv_ids is not None and a not in adv_ids]
    if not 0 <= int(m.get("checkpoints", 1)) <= 10:
        errs.append(f"{mid}: checkpoints must be 0 to 10")
    if not 0 <= int(m.get("chapter_heal", 10)) <= 99:
        errs.append(f"{mid}: chapter_heal must be 0 to 99")
    cr = m.get("chapter_rewards", {})
    for i, b in enumerate(cr if isinstance(cr, list) else [cr]):
        errs += _bundle_errs(f"{mid} chapter reward {i + 1}", b)
    errs += _bundle_errs(f"{mid} win reward", m.get("rewards", {}).get("win", {}), relic_ids)
    return errs

def validate_modes(modes, power_ids, adv_ids=None, relic_ids=frozenset()):
    errs = []
    for m in modes:
        mid = m.get("id", "?")
        if m.get("kind") == "world":
            errs += validate_world(m, adv_ids, relic_ids)
        if m.get("kind") not in MODE_KINDS:
            errs.append(f"{mid}: unknown kind {m.get('kind')}")
        if not 1 <= int(m.get("difficulty", 2)) <= 5 or not 5 <= int(m.get("columns", 7)) <= 12:
            errs.append(f"{mid}: difficulty 1-5 and columns 5-12")
        if m.get("seed", "") not in ("", "day", "week", "month"):
            errs.append(f"{mid}: seed must be day, week or month")
        for key in ("enemy_power_pool", "player_power_pool"):
            errs += [f"{mid}: unknown power {p}" for p in m.get(key, []) if p not in power_ids]
        errs += _mode_rules(mid, m, power_ids)
        for i, t in enumerate(m.get("twists", [])):
            if not isinstance(t.get("name"), str) or not t["name"]:
                errs.append(f"{mid}: twist {i + 1} needs a name")
            if not t.get("mutators") and not t.get("start"):
                errs.append(f"{mid}: twist {i + 1} changes nothing")
            errs += _mode_rules(f"{mid} twist {i + 1}", t, power_ids)
        if not 0 <= int(m.get("twist_count", 0)) <= len(m.get("twists", [])):
            errs.append(f"{mid}: twist_count is more than the twists")
        if "level" in m and not 1 <= int(m["level"]) <= 50:
            errs.append(f"{mid}: level must be 1 to 50")
        if "stars" in m and not 0 <= int(m["stars"]) <= 6:
            errs.append(f"{mid}: stars must be 0 to 6")
        if not 0 <= int(m.get("champion_offers", 0)) <= 10:
            errs.append(f"{mid}: champion_offers must be 0 to 10")
    return errs

RARITIES = ("common", "rare", "epic", "legendary")

def validate_economy_extras(economy):
    """Economy "relic_upgrades", "duplicates" and "vault" (src/progression/relic_ranks.gd, progression.gd, vault.gd)."""
    errs = []
    for eco in economy:
        eid = eco.get("id", "?")
        fw = eco.get("first_win", {})
        errs += [f"{eid}: first_win unknown field {k}" for k in fw if k not in ("rewards", "per_difficulty")]
        for k in ("rewards", "per_difficulty"):
            errs += _bundle_errs(f"{eid} first_win {k}", fw.get(k, {}))
        fl = eco.get("flawless", {})
        if not isinstance(fl, dict):
            errs.append(f"{eid}: flawless must be an object")
        else:
            errs += [f"{eid}: flawless unknown field {k}" for k in fl if k != "gold"]
            g = fl.get("gold", 0)
            if not isinstance(g, int) or isinstance(g, bool) or not 0 <= g <= 1000:
                errs.append(f"{eid}: flawless gold must be 0 to 1000")
        if not isinstance(eco.get("revive_full_health", False), bool):
            errs.append(f"{eid}: revive_full_health must be true or false")
        if eco.get("item_scope", "card") not in ("card", "all_copies"):
            errs.append(f"{eid}: item_scope must be card or all_copies")
        cu = eco.get("curses", {})
        errs += [f"{eid}: curses unknown field {k}" for k in cu if k not in CURSE_PAY]
        errs += [f"{eid}: curses {k} must be 0 to 1000" for k, v in cu.items() if not isinstance(v, int) or not 0 <= v <= 1000]
        cb = eco.get("comeback", {})
        errs += [f"{eid}: comeback unknown field {k}" for k in cb if k not in ("max_wins", "count", "rarity", "rerolls")]
        if cb.get("rarity", "common") not in RARITIES:
            errs.append(f"{eid}: comeback rarity must be a rarity")
        ru = eco.get("relic_upgrades", {})
        if ru:
            if not 1 <= int(ru.get("max_rank", 3)) <= 5:
                errs.append(f"{eid}: relic_upgrades max_rank must be 1 to 5")
            scale = ru.get("scale", [1.0])
            if not isinstance(scale, list) or not scale or any(not isinstance(x, (int, float)) or not 1 <= x <= 5 for x in scale):
                errs.append(f"{eid}: relic_upgrades scale must be a list of numbers from 1 to 5")
            for rarity, costs in ru.get("costs", {}).items():
                if rarity not in RARITIES:
                    errs.append(f"{eid}: relic_upgrades unknown rarity {rarity}")
                for i, c in enumerate(costs if isinstance(costs, list) else [costs]):
                    errs += _bundle_errs(f"{eid} relic_upgrades {rarity} rank {i + 2}", c)
            for i, b in enumerate(ru.get("fallback", [])):
                errs += [f"{eid}: relic_upgrades fallback {i + 1} unknown field {k}" for k in b if k not in ("max_nexus", "gold")]
        du = eco.get("duplicates", {})
        if du:
            for rarity, b in du.get("relic", {}).items():
                if rarity not in RARITIES:
                    errs.append(f"{eid}: duplicates unknown rarity {rarity}")
                errs += _bundle_errs(f"{eid} duplicates {rarity}", b)
            if du.get("fragment_overflow", "wild_fragments") not in ("", *CURRENCIES):
                errs.append(f"{eid}: duplicates fragment_overflow must be a currency or empty")
        va = eco.get("vault", {})
        if va:
            errs += [f"{eid}: vault unknown point source {k}" for k in va.get("points", {}) if k not in VAULT_POINT_STATS]
            last = -1
            for i, t in enumerate(va.get("tiers", [])):
                if not isinstance(t.get("points"), int) or t["points"] <= last:
                    errs.append(f"{eid}: vault tier {i + 1} points must rise from tier to tier")
                last = t.get("points", last) if isinstance(t.get("points"), int) else last
                errs += _bundle_errs(f"{eid} vault tier {i + 1}", t.get("rewards", {}))
                rc = t.get("relic_choice")
                if rc is not None and (not 1 <= int(rc.get("count", 3)) <= 5 or rc.get("min_rarity", "common") not in RARITIES):
                    errs.append(f"{eid}: vault tier {i + 1} relic_choice needs count 1-5 and a rarity")
    return errs

VAULT_POINT_STATS = {"adventures_played", "adventures_won", "nightmares_won", "battles_won", "elites_won", "bosses_won", "gold_earned",
                     "cards_added", "items_added", "powers_gained", "supports_recruited", "relics_found", "champion_levels", "modes_won"}

MUSIC_SLOTS = {"menu", "map", "battle", "boss", "final_boss", "victory", "defeat", "shop", "healer"}
MUSIC_FIELDS = {"id", "name", "author", "license", "source_url", "file", "slots", "regions", "adventures", "region_slots", "loop", "loop_offset", "volume_db", "notes"}
MUSIC_LICENSES = {"CC0", "CC-BY 3.0", "CC-BY 4.0", "CC-BY-SA 3.0", "CC-BY-SA 4.0", "OGA-BY 3.0", "Own work"}

def validate_music(music, folder, adventures=(), encounters=()):
    """Music tracks (files under `folder`), and the music that adventures, map nodes and encounters pick."""
    errs, ids = [], set()
    for m in music:
        mid = m.get("id", "?")
        if mid in ids:
            errs.append(f"duplicate music {mid}")
        ids.add(mid)
        errs += [f"{mid}: unknown field {k}" for k in m if k not in MUSIC_FIELDS]
        for k in ("name", "author", "license", "file"):
            if not isinstance(m.get(k), str) or not m[k]:
                errs.append(f"{mid}: needs {k}")
        f = m.get("file", "")
        if isinstance(f, str) and (not f.endswith(".ogg") or ".." in f or f.startswith("/") or not (folder / f).is_file()):
            errs.append(f"{mid}: file {f} must be an .ogg in {folder}")
        if m.get("license") not in MUSIC_LICENSES:
            errs.append(f"{mid}: licence {m.get('license')} is not one of {sorted(MUSIC_LICENSES)}")
        if m.get("license", "CC0") != "CC0" and not m.get("source_url"):
            errs.append(f"{mid}: a licence that needs credit needs source_url")
        errs += [f"{mid}: unknown slot {s}" for s in m.get("slots", []) if s not in MUSIC_SLOTS]
        errs += [f"{mid}: unknown region slot {s} (map or battle)" for s in m.get("region_slots", []) if s not in ("map", "battle")]
        if not isinstance(m.get("loop", True), bool) or not 0 <= float(m.get("loop_offset", 0)) <= 3600:
            errs.append(f"{mid}: loop must be true/false and loop_offset 0-3600 seconds")
    ok = lambda v: isinstance(v, str) and (v in ids or v in MUSIC_SLOTS)
    for a in adventures:
        am = a.get("music", {})
        for slot, v in am.items():
            if slot == "region":
                continue
            if slot not in MUSIC_SLOTS:
                errs.append(f"{a['id']}: unknown music slot {slot}")
            errs += [f"{a['id']}: unknown music {x}" for x in (v if isinstance(v, list) else [v]) if not ok(x)]
        errs += [f"{a['id']} node {n.get('id')}: unknown music {n['music']}" for n in a.get("nodes", []) if "music" in n and not ok(n["music"])]
    errs += [f"{e['id']}: unknown music {e['music']}" for e in encounters if "music" in e and not ok(e["music"])]
    return errs

def validate_pack(pack):
    opt = lambda k: load(pack, k)[k] if content_files(pack, k) else []
    errors = validate(load(pack, "cards"), *(load(pack, k)[k] for k in ("decks", "powers", "encounters")),
                      opt("adventures"), opt("relics"), opt("champions"), opt("progression"), opt("constellations"), opt("economy"))
    cards = {c["id"]: c for c in load(pack, "cards")["cards"]}
    items = opt("items")
    errors += validate_items(items, cards, {c["id"] for c in opt("champions")})
    by_id = {i["id"]: i for i in items}
    errors += validate_quests(opt("quests"), {c["id"] for c in opt("champions")}, {a["id"] for a in opt("adventures")},
                              {r["id"] for r in opt("relics")}, {m["id"] for m in opt("modes")} if opt("modes") else None)
    errors += validate_legend(opt("legend"))
    music_folder = ROOT / "assets/music" if pack.resolve() == (ROOT / "content/base").resolve() else pack
    errors += validate_music(opt("music"), music_folder, opt("adventures"), load(pack, "encounters")["encounters"])
    errors += validate_power_levels(opt("power_levels"), {k["id"] for k in opt("keywords")})
    errors += validate_modes(opt("modes"), {p["id"] for p in load(pack, "powers")["powers"]} | {r["id"] for r in opt("relics")},
                             {a["id"] for a in opt("adventures")}, {r["id"] for r in opt("relics")})
    errors += validate_economy_extras(opt("economy"))
    errors += validate_journeys(opt("journeys"), opt("adventures"), {c["id"] for c in opt("champions")})
    errors += validate_marks(opt("marks"), {p["id"] for p in load(pack, "powers")["powers"]}, {c["id"] for c in opt("champions")})
    errors += validate_relic_sets(opt("relic_sets"), {r["id"] for r in opt("relics")}, load(pack, "powers")["powers"])
    errors += validate_curses(opt("curses"), {p["id"] for p in load(pack, "powers")["powers"]})
    errors += validate_duos(opt("duos"), {p["id"] for p in load(pack, "powers")["powers"]}, {c["id"] for c in opt("champions")})
    errors += validate_stops(opt("stops"), cards, {d["id"] for d in load(pack, "decks")["decks"]},
                             {p["id"] for p in load(pack, "powers")["powers"]} | {r["id"] for r in opt("relics")}, items)
    return errors + validate_item_refs(set(by_id), by_id, cards, opt("champions"), opt("constellations"), opt("adventures"),
                                       load(pack, "encounters")["encounters"])

def check_card_curve():
    """The card power curve (tools/card_curve.py) over base and every bundled pack: player cards at or above the
    floor, enemy-only cards under the ceiling."""
    sys.path.insert(0, str(ROOT / "tools"))
    import card_curve
    return ["card curve: " + line for line in card_curve.check()]

if __name__ == "__main__":
    found = validate_pack(pathlib.Path(sys.argv[1]) if len(sys.argv) > 1 else ROOT / "content/base")
    if len(sys.argv) <= 1:
        found += check_card_curve()
    print("\n".join(found) or "Content OK")
    sys.exit(1 if found else 0)
