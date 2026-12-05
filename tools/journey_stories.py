"""Writes the hand-written Journey stories (src/progression/journeys.gd) for every bundled champion.

Each champion gets a story journey: {"champion", "story": [{name, intro, outro}] x 4} that tells its own tale over the
default journey's legs (same adventures, stars and rewards). Text lives in tools/journey_stories_base.py and
tools/journey_stories_packs.py; this script writes the fragment files:

    content/base/journeys/stories.json
    content/packs/<pack>/journeys/stories.json   (expansion1, beyond, astra_*)

    python tools/journey_stories.py          # write
    python tools/journey_stories.py --check  # report champions without a story
"""
import glob
import json
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from journey_stories_base import STORIES as BASE  # noqa: E402
from journey_stories_packs import ASTRA, BEYOND, EXPANSION1  # noqa: E402

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))


def champion_ids(root):
    files = ([f"{root}/champions.json"] if os.path.exists(f"{root}/champions.json") else []) + sorted(glob.glob(f"{root}/champions/*.json"))
    out = []
    for f in files:
        out += [c["id"] for c in json.load(open(f, encoding="utf-8"))["champions"]]
    return out


def entries(prefix, table, champs):
    out = []
    for key, parts in table.items():
        cid = key if ":" in key else f"{prefix}:champ_{key}"
        if cid not in champs:
            raise SystemExit(f"unknown champion {cid}")
        if len(parts) != 4:
            raise SystemExit(f"{cid}: needs 4 story parts")
        short = cid.split(":")[1].replace("champ_", "")
        out.append({"id": f"{prefix}:journey_{short}", "name": "The Journey of " + short.replace("_", " ").title(),
                    "champion": cid, "story": [{"name": n, "intro": i, "outro": o} for n, i, o in parts]})
    return out


def packs():
    yield "base", "content/base", BASE
    yield "expansion1", "content/packs/expansion1", EXPANSION1
    yield "beyond", "content/packs/beyond", BEYOND
    for p in ("astra_elight", "astra_rev", "astra_torment"):
        yield p, f"content/packs/{p}", {k: v for k, v in ASTRA.items() if k.startswith(p + ":")}


def main():
    check = "--check" in sys.argv
    missing = []
    for prefix, folder, table in packs():
        root = os.path.join(ROOT, folder)
        champs = champion_ids(root)
        es = entries(prefix, table, champs)
        # the champion's own name for the journey title
        names = {}
        for f in ([f"{root}/champions.json"] if os.path.exists(f"{root}/champions.json") else []) + sorted(glob.glob(f"{root}/champions/*.json")):
            for c in json.load(open(f, encoding="utf-8"))["champions"]:
                names[c["id"]] = c["name"].split(",")[0]
        for e in es:
            e["name"] = "The Journey of " + names[e["champion"]]
        missing += [c for c in champs if c not in {e["champion"] for e in es}]
        if check:
            continue
        os.makedirs(os.path.join(root, "journeys"), exist_ok=True)
        with open(os.path.join(root, "journeys", "stories.json"), "w", encoding="utf-8") as f:
            json.dump({"schema_version": 1, "journeys": es}, f, indent=2, ensure_ascii=False)
            f.write("\n")
        print(folder, len(es), "stories")
    if missing:
        print("champions without a story:", ", ".join(missing))
        sys.exit(1 if check else 0)


if __name__ == "__main__":
    main()
