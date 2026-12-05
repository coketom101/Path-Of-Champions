"""Sets each bundled champion's playstyle category, themes and skill level (difficulty).

Thomas asked (2026-12-04) for champions sorted into playstyle categories and skill levels, stored in each
champion's data and editable in the champion editor. This script writes three fields into every champion
JSON file of base and the bundled packs (it only touches these fields and keeps the file's formatting):

  "playstyle":  one of aggro, midrange, control, combo, tempo, ramp   (src/content/champion_filters.gd CATEGORIES)
  "themes":     what the deck does, from champion_filters.gd THEMES (swarm, growth, equipment, ...)
  "difficulty": beginner, intermediate or expert

Champions not listed keep whatever they already have. New bundled champions: add them to the tables below
(or set the fields by hand / in the studio's champion editor) and run `python tools/champion_profiles.py`.
The JSON is the source of truth afterwards, so a later hand edit or studio edit is fine.
"""
import glob
import json
import os
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

PLAYSTYLE = {
    "aggro": ["expansion1:champ_kesh", "base:champ_kael", "base:champ_nerra", "base:champ_varek", "base:champ_grask", "base:champ_tova",
              "base:champ_sorvane", "base:champ_tamsin", "base:champ_garrow", "expansion1:champ_dagny",
              "expansion1:champ_seren", "expansion1:champ_dain", "expansion1:champ_hallam"],
    "midrange": ["base:champ_veyra", "base:champ_orla", "base:champ_hessa", "base:champ_corvin", "base:champ_gorm",
                 "base:champ_specimen_v", "base:champ_oren", "base:champ_kaito", "base:champ_rosalind",
                 "base:champ_tibbet", "base:champ_hollis", "expansion1:champ_ebba", "expansion1:champ_vessa",
                 "expansion1:champ_brannoc", "expansion1:champ_nim", "expansion1:champ_sola", "expansion1:champ_twins",
                 "expansion1:champ_gilda", "expansion1:champ_peregrine", "expansion1:champ_dorrit",
                 "expansion1:champ_corisande", "expansion1:champ_almer"],
    "control": ["expansion1:champ_wenna", "base:champ_ysolde", "base:champ_velzhar", "base:champ_mirela", "base:champ_mordaunt",
                "base:champ_rhoswen", "base:champ_brisa", "base:champ_maren", "astra_elight:champ_elight_aurelian",
                "astra_torment:champ_torment_king", "expansion1:champ_oriel"],
    "combo": ["expansion1:champ_tessaly", "base:champ_lio", "base:champ_caius", "base:champ_idris", "base:champ_hesper", "base:champ_vesna",
              "base:champ_skarn", "base:champ_liesl", "base:champ_corra", "base:champ_aldous", "base:champ_sefa",
              "expansion1:champ_wynn", "expansion1:champ_orrin", "expansion1:champ_severine"],
    "tempo": ["expansion1:champ_sabine", "expansion1:champ_agathe", "base:champ_anselm", "base:champ_ilse", "base:champ_oswin", "expansion1:champ_juniper",
              "expansion1:champ_tansy", "expansion1:champ_quenna"],
    "ramp": ["base:champ_kettu", "astra_rev:champ_rev_eternus"],
}

DIFFICULTY = {
    "beginner": ["base:champ_veyra", "base:champ_orla", "base:champ_kael", "base:champ_nerra", "base:champ_varek",
                 "base:champ_grask", "base:champ_tova", "base:champ_gorm", "base:champ_tamsin", "base:champ_rhoswen",
                 "base:champ_brisa", "base:champ_garrow", "base:champ_maren", "base:champ_kettu", "base:champ_hessa",
                 "base:champ_tibbet", "astra_elight:champ_elight_aurelian", "expansion1:champ_dagny",
                 "expansion1:champ_seren", "expansion1:champ_hallam", "expansion1:champ_ebba", "expansion1:champ_peregrine"],
    "expert": ["expansion1:champ_kesh", "base:champ_idris", "base:champ_rosalind", "base:champ_caius", "base:champ_lio", "base:champ_vesna",
               "base:champ_skarn", "base:champ_aldous", "base:champ_corra", "base:champ_liesl", "base:champ_oswin",
               "base:champ_anselm", "astra_rev:champ_rev_eternus", "expansion1:champ_wynn", "expansion1:champ_orrin",
               "expansion1:champ_severine", "expansion1:champ_nim", "expansion1:champ_sola", "expansion1:champ_tansy",
               "expansion1:champ_agathe", "expansion1:champ_wenna", "expansion1:champ_tessaly"],
    # everyone else listed in PLAYSTYLE is "intermediate"
}

THEMES = {
    "base:champ_veyra": ["sacrifice", "growth"], "base:champ_orla": ["equipment"], "base:champ_kael": ["growth"],
    "base:champ_ysolde": ["removal"], "base:champ_tamsin": ["spells"], "base:champ_corvin": ["death", "growth"],
    "base:champ_nerra": ["evasion"], "base:champ_kaito": ["growth", "defence"], "base:champ_varek": ["growth"],
    "base:champ_gorm": ["swarm", "growth"], "base:champ_sorvane": ["swarm", "sacrifice"],
    "base:champ_specimen_v": ["growth", "death"], "base:champ_grask": ["sacrifice", "growth"],
    "base:champ_velzhar": ["removal", "death"], "base:champ_hessa": ["equipment"],
    "base:champ_mirela": ["removal", "engine"], "base:champ_lio": ["spells"], "base:champ_rhoswen": ["defence"],
    "base:champ_tova": ["swarm"], "base:champ_skarn": ["engine"], "base:champ_oren": ["growth"],
    "base:champ_brisa": ["defence"], "base:champ_idris": ["alt_win", "removal"], "base:champ_sefa": ["death"],
    "base:champ_hollis": ["engine"], "base:champ_vesna": ["engine"], "base:champ_caius": ["spells", "engine"],
    "base:champ_tibbet": ["swarm"], "base:champ_rosalind": ["swarm"], "base:champ_hesper": ["spells"],
    "base:champ_garrow": ["growth"], "base:champ_ilse": ["engine", "growth"], "base:champ_kettu": ["defence"],
    "base:champ_aldous": ["sacrifice", "engine"], "base:champ_mordaunt": ["removal"], "base:champ_corra": ["engine"],
    "base:champ_liesl": ["engine"], "base:champ_maren": ["defence"], "base:champ_anselm": ["engine", "defence"],
    "base:champ_oswin": ["engine", "growth"],
    "astra_elight:champ_elight_aurelian": ["defence"], "astra_rev:champ_rev_eternus": ["alt_win"],
    "astra_torment:champ_torment_king": ["removal"],
    "expansion1:champ_wynn": ["engine"], "expansion1:champ_twins": ["defence"], "expansion1:champ_orrin": ["engine"],
    "expansion1:champ_severine": ["growth", "sacrifice"], "expansion1:champ_nim": ["growth"],
    "expansion1:champ_sola": ["growth"], "expansion1:champ_dagny": ["swarm"], "expansion1:champ_quenna": ["removal"],
    "expansion1:champ_juniper": ["engine"], "expansion1:champ_tansy": ["engine", "evasion"],
    "expansion1:champ_seren": ["evasion"], "expansion1:champ_brannoc": ["growth"],
    "expansion1:champ_oriel": ["removal", "growth"], "expansion1:champ_dain": ["removal"],
    "expansion1:champ_vessa": ["swarm"], "expansion1:champ_hallam": ["swarm"], "expansion1:champ_ebba": ["swarm"],
    "expansion1:champ_gilda": ["equipment", "growth"], "expansion1:champ_peregrine": ["growth", "engine"],
    "expansion1:champ_agathe": ["swarm", "engine"], "expansion1:champ_dorrit": ["growth", "removal"],
    "expansion1:champ_wenna": ["defence", "engine"], "expansion1:champ_corisande": ["removal", "engine"],
    "expansion1:champ_tessaly": ["spells", "engine"], "expansion1:champ_sabine": ["evasion", "defence"],
    "expansion1:champ_kesh": ["engine", "growth"], "expansion1:champ_almer": ["swarm", "engine"],
}


# Worlds Beyond pack (tools/beyond_batch1.py keeps the same table in PROFILE).
BEYOND = {
    "ixa": ("combo", ["engine"], "intermediate"), "quorra": ("control", ["removal"], "intermediate"),
    "nnel": ("midrange", ["growth"], "beginner"), "hayato": ("control", ["defence"], "intermediate"),
    "chiyo": ("aggro", ["death", "swarm"], "beginner"), "kuroha": ("tempo", ["evasion", "removal"], "expert"),
    "hoshi": ("midrange", ["removal", "engine"], "intermediate"), "haru": ("midrange", ["swarm", "growth"], "beginner"),
    "kaiden": ("midrange", ["growth", "spells"], "expert"),
    "seskra": ("control", ["removal", "swarm"], "intermediate"), "tomoe": ("aggro", ["removal", "growth"], "intermediate"),
    "rin": ("tempo", ["evasion", "growth"], "expert"),
    "silas": ("aggro", ["removal", "engine"], "intermediate"), "ada": ("midrange", ["removal", "growth"], "beginner"),
    "hettie": ("combo", ["spells", "growth"], "expert"),
    "morwen": ("midrange", ["removal", "swarm"], "intermediate"), "ottilie": ("control", ["death", "swarm"], "intermediate"),
    "pike": ("combo", ["death", "growth"], "expert"),
    "teremun": ("control", ["removal", "engine"], "intermediate"), "nefrekka": ("midrange", ["defence", "death"], "intermediate"),
    "takharu": ("tempo", ["swarm", "growth"], "beginner"),
    "velorrun": ("control", ["removal"], "intermediate"), "oxx": ("ramp", ["growth"], "expert"),
    "kessa": ("midrange", ["swarm", "growth"], "beginner"),
    "ulshen": ("tempo", ["engine", "removal"], "intermediate"), "vrell": ("midrange", ["swarm", "death"], "intermediate"),
    "aunee": ("midrange", ["growth", "defence"], "beginner"),
    "sumi": ("combo", ["spells", "swarm"], "intermediate"), "daigo": ("aggro", ["growth"], "beginner"),
    "hisoka": ("tempo", ["evasion", "removal"], "intermediate"),
    "tsubaki": ("control", ["removal"], "intermediate"), "hanae": ("control", ["defence", "growth"], "beginner"),
    "kenzo": ("midrange", ["growth"], "expert"),
    "koharu": ("tempo", ["growth"], "intermediate"), "takumi": ("midrange", ["equipment"], "intermediate"),
    "tokiko": ("midrange", ["death", "engine"], "expert"),
    "ayame": ("control", ["removal"], "intermediate"), "kyo": ("control", ["removal", "defence"], "beginner"),
    "reiko": ("midrange", ["swarm", "growth"], "beginner"),
    "ezra": ("control", ["removal"], "intermediate"), "grady": ("aggro", ["sacrifice", "removal"], "expert"),
    "jed": ("ramp", ["spells", "growth"], "beginner"), "mae": ("aggro", ["removal"], "beginner"),
    "wren": ("aggro", ["swarm"], "beginner"), "odessa": ("control", ["removal"], "intermediate"),
    "hosea": ("ramp", ["growth"], "intermediate"),
    "linnet": ("control", ["swarm"], "expert"), "thale": ("midrange", ["removal"], "intermediate"),
    "edmund": ("midrange", ["growth", "sacrifice"], "intermediate"),
    "aisling": ("aggro", ["death", "sacrifice"], "intermediate"), "lucan": ("control", ["removal", "defence"], "beginner"),
    "nell": ("tempo", ["growth", "removal"], "intermediate"), "grimwald": ("control", ["defence", "growth"], "beginner"),
    "mereku": ("midrange", ["death", "growth"], "intermediate"), "ashenti": ("control", ["removal"], "intermediate"),
    "nebkhet": ("midrange", ["defence", "growth"], "beginner"), "saphiri": ("combo", ["spells"], "expert"),
    "hekau": ("control", ["engine", "defence"], "expert"), "ourin": ("midrange", ["growth", "removal"], "intermediate"),
    "abaket": ("aggro", ["removal", "swarm"], "beginner"),
}
for _key, (_style, _themes, _level) in BEYOND.items():
    PLAYSTYLE[_style].append("beyond:champ_" + _key)
    THEMES["beyond:champ_" + _key] = _themes
    if _level != "intermediate":
        DIFFICULTY[_level].append("beyond:champ_" + _key)


# Astralab court champions (tools/astralab_court.py keeps the same values in its champion() calls).
COURT = {
    "astra_torment:champ_sorrowyn": ("control", ["removal", "engine"], "intermediate"),
    "astra_torment:champ_casimir": ("tempo", ["removal", "sacrifice"], "expert"),
    "astra_torment:champ_ysgarde": ("midrange", ["sacrifice", "defence"], "intermediate"),
    "astra_torment:champ_grizelda": ("control", ["engine", "removal"], "intermediate"),
    "astra_torment:champ_brask": ("control", ["removal"], "beginner"),
    "astra_elight:champ_celestine": ("midrange", ["growth", "engine"], "intermediate"),
    "astra_elight:champ_aldwin": ("aggro", ["defence", "growth"], "beginner"),
    "astra_elight:champ_mirabel": ("aggro", ["growth", "swarm"], "intermediate"),
    "astra_elight:champ_seraphine": ("control", ["defence", "removal"], "intermediate"),
    "astra_elight:champ_halvard": ("aggro", ["sacrifice", "growth"], "intermediate"),
    "astra_rev:champ_ilyth": ("ramp", ["growth"], "intermediate"),
    "astra_rev:champ_azrakel": ("control", ["removal"], "beginner"),
    "astra_rev:champ_vaeth": ("control", ["defence", "growth"], "intermediate"),
    "astra_rev:champ_thessilune": ("combo", ["removal", "growth"], "expert"),
    "astra_rev:champ_morvath": ("control", ["removal", "defence"], "expert"),
}
for _cid, (_style, _themes, _level) in COURT.items():
    PLAYSTYLE[_style].append(_cid)
    THEMES[_cid] = _themes
    if _level != "intermediate":
        DIFFICULTY[_level].append(_cid)


def profile_of(cid):
    style = next((s for s, ids in PLAYSTYLE.items() if cid in ids), None)
    if style is None:
        return None
    level = next((d for d, ids in DIFFICULTY.items() if cid in ids), "intermediate")
    return {"playstyle": style, "themes": THEMES.get(cid, []), "difficulty": level}


def champion_files():
    pats = ["content/base/champions.json", "content/base/champions/*.json",
            "content/packs/*/champions.json", "content/packs/*/champions/*.json"]
    out = []
    for p in pats:
        out += sorted(glob.glob(os.path.join(ROOT, p)))
    return out


def main(check=False):
    seen = set()
    changed = []
    for path in champion_files():
        with open(path, encoding="utf-8") as f:
            raw = f.read()
        data = json.loads(raw)
        dirty = False
        for c in data.get("champions", []):
            prof = profile_of(c["id"])
            if prof is None:
                continue
            seen.add(c["id"])
            for key, value in prof.items():
                if c.get(key) != value:
                    c[key] = value
                    dirty = True
        if dirty:
            changed.append(os.path.relpath(path, ROOT))
            if not check:
                with open(path, "w", encoding="utf-8") as f:
                    f.write(json.dumps(data, indent=2) + ("\n" if raw.endswith("\n") else ""))
    listed = {cid for ids in PLAYSTYLE.values() for cid in ids}
    missing = sorted(listed - seen)
    for cid in missing:
        print("listed but not found:", cid)
    print(("would change: " if check else "changed: ") + (", ".join(changed) if changed else "nothing"))
    return 1 if (check and changed) else 0


if __name__ == "__main__":
    sys.exit(main("--check" in sys.argv))
