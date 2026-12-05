"""Worlds Beyond keyword retrofit (Thomas, 2026-12-05: "does all these champions so far have new keywords").

Batches 1-6 gave some champions their mechanic only as card text (Tithe, Crush, Hunger, Seances, Spare Parts...).
This script turns each of those mechanics into a named pack keyword with a tooltip and prints it on the champion
(every form) and on the cards that use it. The keywords are markers (no abilities of their own): the cards keep
their abilities exactly as tuned, so balance and sims do not change.

It edits the JSON fragments in place and is idempotent. Re-run it after re-running any tools/beyond_batchN.py:
    python3 tools/beyond_keywords_retrofit.py
Writes content/packs/beyond/keywords/beyond_retrofit.json and adds keyword ids to cards in content/packs/beyond/cards/.
"""
import glob
import json
import os

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PACK = os.path.join(ROOT, "content", "packs", "beyond")

# keyword key -> (name, tooltip, cards that print it)
RETROFIT = {
    "signal": ("Signal",
               "Ixa's call to the sky: this card advances your landmarks' countdowns, and Ixa grows when they end.",
               ["ixa", "ixa_2", "ixa_3", "listening_drone", "tuning_shard", "starlight_relay", "call_from_above"]),
    "kindle": ("Kindle",
               "Gains Light for Kaiden. At 2 Light at Round Start, Kaiden spends it to become a giant for the round.",
               ["kaiden", "kaiden_2", "kaiden_3", "defence_force_cadet", "light_signal", "beam_of_dawn",
                "patrol_mech", "dawn_vanguard", "dawn_observatory", "transformation_device"]),
    "brew": ("Brew",
             "Create a random 1-cost Tonic in hand: Bitter (+1|+1), Sweet (heal 2 and 2), Fizzy (draw 1) "
             "or Smoky (Elusive and +1|+0 this round).",
             ["hettie", "hettie_2", "hettie_3", "travelling_barker", "patent_remedy", "medicine_wagon",
              "miracle_cure"]),
    "seance": ("Seance",
               "Hold a Seance: the last ally that died returns as an Ephemeral ghost. It stays in the grave, "
               "so it can come back again.",
               ["ottilie", "ottilie_2", "ottilie_3", "planchette", "ectoplasm", "spirit_cabinet", "grand_seance"]),
    "salvage": ("Salvage",
                "Deaths add Spare Parts. When enough pile up, Pike stitches them into a Patchwork Horror "
                "(3|3 Tough, bigger for every ally that died).",
                ["pike", "pike_2", "pike_3", "lab_assistant", "galvanic_battery", "patchwork_horror"]),
    "tithe": ("Tithe",
              "A random card in the enemy's hand costs 1 more. Teremun's court also shatters enemy mana gems "
              "(they always keep at least 1).",
              ["teremun", "teremun_2", "teremun_3", "tax_collector", "temple_scribe", "royal_decree",
               "counting_house", "the_great_levy", "seize_the_granary", "falcon_warden"]),
    "embalm": ("Embalm",
               "Grant Deathless: the first time this would die, it stays with 1 Health instead.",
               ["nefrekka", "nefrekka_2", "nefrekka_3", "shabti_servant", "linen_wrappings",
                "rite_of_the_open_mouth"]),
    "rebirth": ("Rebirth",
                "When a Sacred Scarab dies it digs back into your deck, and every Scarab reborn makes the "
                "next ones stronger.",
                ["takharu", "takharu_2", "takharu_3", "sacred_scarab", "beetle_priest", "dune_matron",
                 "sunrise_burrow", "dawn_of_wings", "the_great_swarm"]),
    "crush": ("Crush",
              "The target loses 1 Power for good. A unit Crushed to 0 Power collapses and dies.",
              ["velorrun", "velorrun_2", "velorrun_3", "graviton_sentry", "event_horizon", "tidal_lurker",
               "accretion_ring", "singularity"]),
    "hunger": ("Hunger",
               "Feeds on mana you leave unspent at Round End. Holding mana back is the meal.",
               ["oxx", "oxx_2", "oxx_3", "void_larva", "cosmic_grazer", "starving_maw", "dying_star"]),
    "clone": ("Clone",
              "Makes Ephemeral copies of followers: they fight this round, then fade (unless something "
              "takes their Ephemeral away).",
              ["kessa", "kessa_2", "kessa_3", "vat_tender", "gene_sculptor", "prime_specimen", "cloning_vats",
               "the_hundredfold"]),
}


def main():
    kw_file = os.path.join(PACK, "keywords", "beyond_retrofit.json")
    keywords = [{"id": "beyond:" + k, "name": n, "text": t, "abilities": []} for k, (n, t, _) in RETROFIT.items()]
    with open(kw_file, "w") as f:
        json.dump({"schema_version": 1, "keywords": keywords}, f, indent=2, ensure_ascii=False)
        f.write("\n")
    wanted = {}
    for k, (_, _, cards) in RETROFIT.items():
        for c in cards:
            wanted.setdefault("beyond:" + c, []).append("beyond:" + k)
    found = set()
    for path in sorted(glob.glob(os.path.join(PACK, "cards", "*.json"))):
        with open(path) as f:
            data = json.load(f)
        changed = False
        for card in data.get("cards", []):
            for kw in wanted.get(card["id"], []):
                found.add(card["id"])
                kws = card.setdefault("keywords", [])
                if kw not in kws:
                    kws.append(kw)
                    changed = True
        if changed:
            with open(path, "w") as f:
                json.dump(data, f, indent=2, ensure_ascii=False)
                f.write("\n")
            print("updated", os.path.relpath(path, ROOT))
    missing = sorted(set(wanted) - found)
    if missing:
        raise SystemExit("cards not found: %s" % ", ".join(missing))
    print("%d keywords on %d cards" % (len(keywords), len(found)))


if __name__ == "__main__":
    main()
