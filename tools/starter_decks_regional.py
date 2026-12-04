"""Reworks every base champion's starter deck around the regional cards (tools/regional_cards_batch1.py).

Each champion keeps its own cards at their current counts (level-up plans depend on them) and the deck keeps its
size; generic filler (Ashen Recruit, Shieldbearer, Cave Troll and the like) and off-theme cards are swapped for
cards of the champion's region that show off its playstyle.

    python tools/starter_decks_regional.py

Edits content/base/decks.json and the deck fragment files in place. Safe to run again: a swap whose card is no
longer in the deck is skipped. The JSON is the source of truth after tuning."""
import json
import os

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
B = os.path.join(ROOT, "content", "base")

# champion card -> [(card to take out, copies, regional card to put in), ...]
SWAPS = {
    # Crimson Reach
    "veyra": [("recruit", 3, "veincut_initiate"), ("shieldbearer", 3, "scabmail_knight"), ("troll", 2, "marrow_drinker"),
              ("scribe", 2, "lash_matron"), ("spark", 3, "open_vein"), ("brute", 1, "crimson_hemomancer")],
    "kael": [("recruit", 3, "pit_cur"), ("shieldbearer", 3, "bloodsworn_duelist"), ("troll", 2, "sandpit_veteran"),
             ("ward", 2, "red_oath"), ("brute", 2, "grudgeholder")],
    "grask": [("recruit", 2, "veincut_initiate"), ("skirmisher", 2, "bloodmad_thrall"), ("troll", 2, "scabmail_knight")],
    "aldous": [("tavern_brawler", 2, "gloomsworn_reaver"), ("brute", 1, "last_stand_berserker"), ("brute", 1, "bleed_them_dry")],
    # Iron Dominion
    "sorvane": [("recruit", 3, "sworn_second"), ("horror", 2, "shieldwall_recruit"), ("shieldbearer", 2, "volunteers"),
                ("warcry", 1, "iron_discipline"), ("warcry", 1, "legion_tribune")],
    "varek": [("duelist", 3, "pikeline_lancer"), ("skirmisher", 2, "gauntlet_thrown"), ("brute", 2, "duel_marshal"),
              ("recruit", 2, "honor_guard")],
    "tova": [("duelist", 3, "dominion_drummer"), ("skirmisher", 2, "shieldwall_recruit"), ("warcry", 2, "banner_captain"),
             ("shieldbearer", 1, "line_captain"), ("shieldbearer", 2, "hold_the_line")],
    # Frostmere
    "ysolde": [("shieldbearer", 3, "rimeling"), ("recruit", 1, "rime_idol")],
    "rhoswen": [("shieldbearer", 2, "hoarfrost_bulwark"), ("shieldbearer", 1, "cairn_keeper"), ("troll", 2, "hibernate"),
                ("ward", 3, "shield_of_rime")],
    "garrow": [("bolt", 2, "oath_of_the_pass"), ("ward", 2, "cairn_keeper"), ("unbroken_promise", 2, "hibernate")],
    "kettu": [("shieldbearer", 3, "rimeling"), ("troll", 3, "moraine_druid"), ("colossus", 1, "glacier_matriarch"),
              ("colossus", 1, "barrow_giant"), ("bolt", 2, "frozen_grasp")],
    # Gearhaven
    "tamsin": [("scribe", 2, "formula_student"), ("troll", 2, "brass_turret"), ("shieldbearer", 2, "chain_spark")],
    "specimen_v": [("smith", 2, "scrapheap_construct"), ("shieldbearer", 2, "vat_homunculus"), ("scribe", 2, "experimental_serum")],
    "skarn": [("shieldbearer", 3, "junkyard_tinkerer"), ("tavern_brawler", 2, "strip_for_parts"), ("tavern_brawler", 1, "brass_mite")],
    "liesl": [("shieldbearer", 2, "brass_mite"), ("spark", 2, "chain_spark")],
    "idris": [("shieldbearer", 3, "formula_student"), ("moth", 2, "lexicon_automaton"), ("moth", 1, "index_the_archive"),
              ("ward", 2, "tune_up")],
    # Cinderholt
    "orla": [("recruit", 3, "hammerhand_courier"), ("shieldbearer", 3, "kiln_guard"), ("troll", 2, "tempered_duelist"),
             ("brute", 1, "steelsworn_breaker"), ("spark", 1, "temper")],
    "hessa": [("shieldbearer", 3, "kiln_guard"), ("troll", 2, "anvilback_guardian")],
    "vesna": [("bolt", 2, "cinder_scholar")],
    "sefa": [("steppe_hound", 2, "lantern_warden"), ("scarred_veteran", 2, "kindle_the_vault")],
    # Hollowfen
    "corvin": [("horror", 2, "mire_lurker"), ("recruit", 2, "bog_lantern"), ("troll", 1, "barrow_wight")],
    "gorm": [("shieldbearer", 2, "wisp_caller"), ("troll", 2, "barrow_wight"), ("duelist", 3, "rot_hound"),
             ("skirmisher", 2, "witherroot_crawler")],
    "velzhar": [("duelist", 3, "blight_leech"), ("horror", 2, "gibbet_lantern"), ("shieldbearer", 2, "night_terrors")],
    "mordaunt": [("horror", 2, "gloomcaller"), ("horror", 1, "nightmare_foal"), ("troll", 2, "barrow_wight"),
                 ("duelist", 2, "spectral_hound"), ("shieldbearer", 2, "mire_lurker")],
    # Saltspire
    "nerra": [("skirmisher", 3, "gull_thief"), ("ranger", 2, "brine_swimmer"), ("recruit", 3, "deckhand_cutthroat"),
              ("troll", 1, "smugglers_cove")],
    "oswin": [("shieldbearer", 2, "abyssal_diver"), ("troll", 2, "barnacle_brute"), ("scribe", 2, "salvage_the_wreck")],
    "anselm": [("echo_novice", 2, "pearl_diver")],
    "corra": [("shieldbearer", 2, "brine_swimmer"), ("shieldbearer", 1, "raid_the_hold"), ("troll", 2, "barnacle_brute")],
    # Starweald
    "mirela": [("moth", 3, "star_touched_acolyte"), ("ward", 2, "read_the_heavens"), ("shieldbearer", 2, "celestial_cartographer"),
               ("duelist", 2, "constellation_seer"), ("spark", 1, "starlance")],
    "lio": [("shieldbearer", 2, "guiding_star")],
    "caius": [("gear_sprite", 3, "mirror_sprite"), ("study", 2, "read_the_heavens")],
    "ilse": [("skirmisher", 2, "dawnbell_disciple"), ("overclock", 2, "guiding_star"), ("scribe", 2, "constellation_seer"),
             ("recruit", 2, "star_touched_acolyte")],
    "kaito": [("skirmisher", 2, "dawnbell_disciple"), ("scribe", 2, "constellation_seer"), ("ward", 2, "guiding_star")],
    # Thornwild
    "oren": [("ranger", 3, "hedgerow_archer"), ("troll", 2, "greatantler_stag"), ("brute", 2, "thornback_boar"), ("ward", 2, "overgrowth")],
    "brisa": [("shieldbearer", 3, "briar_guardian"), ("ward", 2, "herbwife"), ("troll", 1, "glenwood_guardian")],
    "hollis": [("brute", 2, "stonewright"), ("ash_guard", 2, "root_warden")],
    "tibbet": [("recruit", 3, "bramble_shrew"), ("dominion_recruiter", 2, "warren_matriarch"), ("dominion_recruiter", 1, "shared_supper"),
               ("bone_wisp", 3, "hedge_wisp")],
    "maren": [("leech", 3, "dew_sprite"), ("troll", 2, "herbwife"), ("shieldbearer", 2, "shared_supper")],
}


def deck_files():
    files = [os.path.join(B, "decks.json")]
    files += [os.path.join(B, "decks", f) for f in sorted(os.listdir(os.path.join(B, "decks"))) if f.endswith(".json")]
    return files


def known_cards():
    ids = set()
    files = [os.path.join(B, "cards.json")] + [os.path.join(B, "cards", f) for f in os.listdir(os.path.join(B, "cards")) if f.endswith(".json")]
    for path in files:
        ids |= {c["id"] for c in json.load(open(path))["cards"]}
    return ids


def starter_ids():
    out = set()
    files = [os.path.join(B, "champions.json")] + [os.path.join(B, "champions", f) for f in os.listdir(os.path.join(B, "champions")) if f.endswith(".json")]
    for path in files:
        out |= {c["starter_deck"] for c in json.load(open(path))["champions"]}
    return out


def apply():
    ids = known_cards()
    starters = starter_ids()
    done = set()
    for path in deck_files():
        data = json.load(open(path))
        changed = False
        for d in data["decks"]:
            key = str(d.get("champion", "")).replace("base:", "")
            if key not in SWAPS or d["id"] not in starters:
                continue
            cards = d["cards"]
            size = sum(cards.values())
            for old, n, new in SWAPS[key]:
                old_id, new_id = "base:" + old, "base:" + new
                assert new_id in ids, "unknown card " + new_id
                if cards.get(old_id, 0) < n:
                    print("%s: skip %s -> %s (only %d left)" % (key, old, new, cards.get(old_id, 0)))
                    continue
                cards[old_id] -= n
                if cards[old_id] == 0:
                    del cards[old_id]
                cards[new_id] = cards.get(new_id, 0) + n
                changed = True
            assert sum(cards.values()) == size
            done.add(key)
        if changed:
            with open(path, "w") as fh:
                json.dump(data, fh, indent=2, ensure_ascii=False)
                fh.write("\n")
    missing = set(SWAPS) - done
    if missing:
        print("no deck found for", sorted(missing))


if __name__ == "__main__":
    apply()
