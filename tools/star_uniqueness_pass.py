"""Star uniqueness pass (2026-12-05): every champion's six stars feel distinct and powerful.

Thomas, playing Takumi Seno: his 6-star made yet another Training Frame, which his 1- and 3-stars and his own
levelled card already make, so his hand filled with copies of one card. He asked for every champion's stars to be
unique: no repeated "create card X" stars, no hand-clogging, and each star should feel powerful (big keywords, new
rules, silly interactions, playstyle shifts). tools/star_audit.py finds the problems; this script rewrites the
star powers it flags (and the dull ones it can't see) in place, by id, in whichever content file holds them, and
renames their constellation nodes to match.

Conventions kept from the base rework (tools/star_powers_rework.py):
  1-star  a head start (a card or a counter); the 3-star replaces it with a bigger head start.
  2-star  Game Start: gain 1 mana gem, plus a small themed perk.
  4-star  bends how the champion's mechanic works.
  5-star  a strong themed power (the champion draw lives here for base champions).
  6-star  the capstone: a rule change, a team-wide keyword, a win condition or something silly.

The JSON stays the source of truth: re-run this script after re-running any batch script that rewrites star powers
(tools/beyond_batchN.py, tools/expansion1_batchN.py, tools/star_powers_rework.py), then tools/beyond_keywords_retrofit.py.

    python tools/star_uniqueness_pass.py          # apply
    python tools/star_uniqueness_pass.py --check  # exit 1 if any listed power differs from this script
"""
import glob
import json
import os
import sys

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
CONTENT = os.path.join(ROOT, "content")


# ---------------------------------------------------------------------------------------------------- helpers
def ab(trigger, effects, conditions=None, per_round=None, per_game=None):
    a = {"trigger": trigger, "effects": effects}
    if conditions:
        a["conditions"] = conditions
    if per_round or per_game:
        a["restriction"] = {"per_round": per_round} if per_round else {"per_game": per_game}
    return a


def buff(target, p, h, duration="permanent"):
    return {"op": "buff", "target": target, "power": p, "health": h, "duration": duration}


def temp(target, p, h):
    return buff(target, p, h, "round")


def grant(target, kw, duration="permanent"):
    return {"op": "grant_keyword", "target": target, "keyword": kw, "duration": duration}


def dmg(target, n):
    return {"op": "damage", "target": target, "amount": n}


def heal(target, n):
    return {"op": "heal", "target": target, "amount": n}


def drain(target, n):
    return {"op": "drain", "target": target, "amount": n}


def draw(n=1, **extra):
    d = {"op": "draw", "amount": n}
    d.update(extra)
    return d


def gem(n=1):
    return {"op": "gain_gem", "amount": n}


def create(card, count=None):
    e = {"op": "create", "card": card}
    if count:
        e["count"] = count
    return e


def summon(card, count=None):
    e = {"op": "summon", "card": card}
    if count:
        e["count"] = count
    return e


def counter(name, n=1):
    return {"op": "add_counter", "counter": name, "amount": n}


def stacks(target, kw, n):
    return {"op": "add_stacks", "target": target, "keyword": kw, "amount": n}


def op(name, **params):
    e = {"op": name}
    e.update(params)
    return e


def when(effect, conditions):
    e = dict(effect)
    e["conditions"] = conditions
    return e


def cmp(left, o, right):
    return {"type": "compare", "left": left, "op": o, "right": right}


def at_least(name, n):
    return {"type": "counter_at_least", "counter": name, "value": n}


def card_is(card):
    return {"type": "event_card_is", "card": card}


def has_kw(kw):
    return {"type": "event_unit_has_keyword", "keyword": kw}


def not_(c):
    return {"type": "not", "condition": c}


def any_(*cs):
    return {"type": "any", "conditions": list(cs)}


def C(name):
    return {"counter": name}


def N(what):
    return {"count": what}


def gem_game_start(*more):
    """The 2-star convention: Game Start: gain 1 mana gem (and more)."""
    return ab("game_start", [gem(1)] + list(more))


# Each entry: power id -> (name, text, abilities). Node names follow ("6 Stars: <name>").
CHANGES = {}


def star(pid, name, text, abilities):
    assert pid not in CHANGES, pid
    CHANGES[pid] = (name, text, abilities)


# ====================================================================================== Hikari Academy: Takumi Seno
# Pilot (equipped: +1|+1 and draw 1), Training Frames, Assault Frames. His own cards already make a Training Frame
# when he's summoned and every Round Start once levelled, so no star makes another one.
star("beyond:star_takumi_2", "Spare Parts Bin", "Game Start: Gain 1 mana gem. When you equip an ally, heal your Nexus 1.",
     [gem_game_start(), ab("ally_equipped", [heal("own_nexus", 1)])])
star("beyond:star_takumi_4", "Pilot Licence", "When you summon an ally, grant it Pilot (when it's equipped, it gets +1|+1 "
     "and you draw 1).", [ab("ally_summoned", [grant("event_unit", "beyond:pilot")],
                              [not_(has_kw("beyond:pilot"))])])
star("beyond:star_takumi_6", "Full Squadron", "When you equip an ally, grant all your equipped allies +1|+1 and "
     "Overwhelm. The whole squadron grows with every frame.",
     [ab("ally_equipped", [buff("all_equipped_allies", 1, 1), grant("all_equipped_allies", "overwhelm")])])

# ------------------------------------------------------------------------------------- Haru Kazemiya (Bonded)
star("beyond:star_haru_2", "Lunch Together", "Game Start: Gain 1 mana gem. When you summon an ally with Bonded, heal "
     "your Nexus 1.", [gem_game_start(), ab("ally_summoned", [heal("own_nexus", 1)], [has_kw("beyond:bonded")])])
star("beyond:star_haru_4", "Transfer Day", "The first time you summon an ally each round, a Transfer Student joins it "
     "(summon one).", [ab("ally_summoned", [summon("beyond:transfer_student")],
                          [not_(card_is("beyond:transfer_student"))], per_round=1)])
star("beyond:star_haru_6", "Power of Friendship", "Round Start: Grant your champions +1|+1 this round for each other "
     "ally you have.", [ab("round_start", [temp("ally_champions", {"sub": [N("allies"), 1]}, {"sub": [N("allies"), 1]})],
                           [cmp(N("allies"), ">=", 2)])])

# ----------------------------------------------------------------------------------------- Hoshi Amane (Seal)
star("beyond:star_hoshi_4", "Study Hall", "When you summon an ally, grant it Seal (when it kills a unit, a copy of "
     "that unit goes to your hand).", [ab("ally_summoned", [grant("event_unit", "beyond:seal")],
                                          [not_(has_kw("beyond:seal"))])])
star("beyond:star_hoshi_6", "Grand Seal", "When an ally kills a follower, the sealed spirit fights for you: summon a "
     "copy of it (once a round).", [ab("ally_kills", [op("summon_copy")],
                                       [not_({"type": "event_card_is_champion"})], per_round=1)])
star("beyond:star_hoshi_2", "Bookmark", "Game Start: Gain 1 mana gem. When you create a card, heal your Nexus 1 (once "
     "a round).", [gem_game_start(), ab("card_created", [heal("own_nexus", 1)], per_round=1)])

# ------------------------------------------------------------------------------------- Kaiden Hoshiro (Light)
KAIDEN_GIANT = any_(*[{"type": "champion_on_board", "card": c} for c in
                      ("beyond:kaiden_giant", "beyond:kaiden_2_giant", "beyond:kaiden_3_giant")])
star("beyond:star_kaiden_2", "Inner Light", "Game Start: Gain 1 mana gem and 1 Light.", [gem_game_start(counter("light", 1))])
star("beyond:star_kaiden_6", "Ultra Formation", "Round Start: If Kaiden is a giant, the whole team powers up with him: "
     "grant your allies +2|+2 and Overwhelm this round.",
     [ab("round_start", [temp("all_allies", 2, 2), grant("all_allies", "overwhelm", "round")], [KAIDEN_GIANT])])

# -------------------------------------------------------------------------------------- Koharu Ibuki (Tempo)
star("beyond:star_koharu_2", "Team Spirit", "Game Start: Gain 1 mana gem. When you summon an ally with Tempo, grant it "
     "+0|+1.", [gem_game_start(), ab("ally_summoned", [buff("event_unit", 0, 1)], [has_kw("beyond:momentum")])])
star("beyond:star_koharu_4", "Give and Go", "The first card you play each round counts as two cards for Tempo.",
     [ab("card_played", [counter("cards_played_round", 1)], [cmp(C("cards_played_round"), "==", 1)])])
star("beyond:star_koharu_6", "Hat Trick", "When you play your third card in a round, grant your allies Quick Attack "
     "and +1|+0 this round. On your fifth, Rally.",
     [ab("card_played", [temp("all_allies", 1, 0), grant("all_allies", "quick_attack", "round")],
         [cmp(C("cards_played_round"), "==", 3)]),
      ab("card_played", [op("rally")], [cmp(C("cards_played_round"), "==", 5)])])

# -------------------------------------------------------------------------------------- Tokiko Minase (Rewind)
star("beyond:star_tokiko_2", "Remembered Steps", "Game Start: Gain 1 mana gem. When you summon a Rewind ally, grant it "
     "+0|+1.", [gem_game_start(), ab("ally_summoned", [buff("event_unit", 0, 1)], [has_kw("beyond:rewind")])])
star("beyond:star_tokiko_4", "Déjà Vu", "When a Rewind ally dies, the copy that returns to your hand gets +1|+1 and "
     "costs 1 less.", [ab("ally_dies", [op("buff_hand", cards="newest_hand_card", power=1, health=1),
                                       op("reduce_cost", cards="newest_hand_card", amount=1)], [has_kw("beyond:rewind")])])
star("beyond:star_tokiko_6", "Rewind the Day", "When your Nexus first falls to half health, turn back time: heal it to "
     "full and revive your 3 most recently dead allies.",
     [ab("nexus_half", [heal("own_nexus", 40), op("revive", count=3)])])

# ---------------------------------------------------------------------------------- Ayame Kurosawa (Detention)
star("beyond:star_ayame_2", "Order in the Halls", "Game Start: Gain 1 mana gem. Round Start: Heal your Nexus 1.",
     [gem_game_start(), ab("round_start", [heal("own_nexus", 1)])])
star("beyond:star_ayame_4", "Hall Pass Revoked", "Round Start: Give the strongest enemy Detention.",
     [ab("round_start", [grant("strongest_enemy", "beyond:detention")])])
star("beyond:star_ayame_6", "Expelled", "Round End: Deal 4 to each Stunned enemy. Detention hurts.",
     [ab("round_end", [dmg("stunned_enemies", 4)])])

# ------------------------------------------------------------------------------------------- Kyo Amane (Psi)
star("beyond:star_kyo_2", "Focus", "Game Start: Gain 1 mana gem. When you summon a Psi ally, grant it +0|+1.",
     [gem_game_start(), ab("ally_summoned", [buff("event_unit", 0, 1)], [has_kw("beyond:psi")])])
star("beyond:star_kyo_4", "Mind Lock", "When you summon a Psi ally, the strongest enemy can't block this round.",
     [ab("ally_summoned", [grant("strongest_enemy", "cant_block", "round")], [has_kw("beyond:psi")])])
star("beyond:star_kyo_6", "Hive Mind", "Psi reaches every mind: when you summon a Psi ally, all enemies get -2|-0 this "
     "round.", [ab("ally_summoned", [temp("all_enemies", -2, 0)], [has_kw("beyond:psi")])])

# -------------------------------------------------------------------------------------- Reiko Shirogane (Council)
star("beyond:star_reiko_2", "Minutes Taken", "Game Start: Gain 1 mana gem. When you summon a Council ally, heal your "
     "Nexus 1.", [gem_game_start(), ab("ally_summoned", [heal("own_nexus", 1)], [has_kw("beyond:council")])])
star("beyond:star_reiko_4", "Motion Seconded", "The first time you summon a Council ally each round, summon a Council "
     "Treasurer too.", [ab("ally_summoned", [summon("beyond:council_treasurer")],
                           [has_kw("beyond:council"), not_(card_is("beyond:council_treasurer"))], per_round=1)])
star("beyond:star_reiko_6", "Unanimous", "When you summon a Council ally, draw 1 (once a round). When your Council "
     "allies have grown 30 times in a battle, the motion passes: you win.",
     [ab("ally_summoned", [draw(1)], [has_kw("beyond:council")], per_round=1),
      ab("ally_summoned", [op("win_game", reason="a unanimous vote")], [at_least("votes", 30)]),
      ab("round_end", [op("win_game", reason="a unanimous vote")], [at_least("votes", 30)])])


# ------------------------------------------------------------------------------------------------- apply
def _files(kind):
    out = []
    for pack in [os.path.join(CONTENT, "base")] + sorted(glob.glob(os.path.join(CONTENT, "packs", "*"))):
        if os.path.exists(os.path.join(pack, kind + ".json")):
            out.append(os.path.join(pack, kind + ".json"))
        out += sorted(glob.glob(os.path.join(pack, kind, "*.json")))
    return out


def _write(path, data):
    with open(path, "w", encoding="utf-8") as f:
        json.dump(data, f, indent=2, ensure_ascii=False)
        f.write("\n")


def node_name(star_n, name):
    return "%d Star%s: %s" % (star_n, "" if star_n == 1 else "s", name)


def apply(check=False):
    found, differ = set(), []
    for path in _files("powers"):
        with open(path, encoding="utf-8") as f:
            data = json.load(f)
        changed = False
        for p in data.get("powers", []):
            if p["id"] in CHANGES:
                name, text, abilities = CHANGES[p["id"]]
                found.add(p["id"])
                if p.get("name") != name or p.get("text") != text or p.get("abilities") != abilities:
                    differ.append(p["id"])
                    p["name"], p["text"], p["abilities"] = name, text, abilities
                    changed = True
        if changed and not check:
            _write(path, data)
    for path in _files("constellations"):
        with open(path, encoding="utf-8") as f:
            data = json.load(f)
        changed = False
        for const in data.get("constellations", []):
            for n in const.get("nodes", []):
                pw = n.get("effect", {}).get("powers", [])
                if n.get("kind") == "star" and len(pw) == 1 and pw[0] in CHANGES:
                    want = node_name(n.get("star", 0), CHANGES[pw[0]][0])
                    if n.get("name") != want:
                        differ.append(const["id"] + "/" + n["id"])
                        n["name"] = want
                        changed = True
        if changed and not check:
            _write(path, data)
    missing = sorted(set(CHANGES) - found)
    if missing:
        print("Unknown star powers:", ", ".join(missing))
        return 1
    if check:
        if differ:
            print("Differ from tools/star_uniqueness_pass.py:", ", ".join(differ))
            return 1
        print("All %d star powers match." % len(CHANGES))
        return 0
    print("Rewrote %d of %d star powers and node names." % (len(differ), len(CHANGES)))
    return 0


if __name__ == "__main__":
    sys.exit(apply("--check" in sys.argv))
