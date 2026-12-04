"""Keyword spread 1: gives a few existing keyword-less units the keyword their champion's deck wants (Brood for Vessa,
Oathbound for Hallam and Seren, Ember for Brannoc). The regional cards already brought coverage past Thomas's 60-70%
target, so the wider spread was dropped. Stats stay the same.
Run once; it skips cards that already have the keyword. The JSON wins after tuning."""
import glob
import json

# id: (keyword, stacks or 0, why)
SPREAD = {
    "base:gluttonous_grub": ("brood", 1, "a grub that bursts into hatchlings"),
    "base:echo_duelist": ("oathbound", 0, "Seren's duelist follows the champion in"),
    "base:veil_squire": ("oathbound", 0, "a squire sworn to the champion"),
    "base:bellows_hand": ("ember", 1, "keeps a little fire for itself"),
}


def keyword_names():
    return {k["id"]: k["name"] for k in json.load(open("content/base/keywords.json"))["keywords"]}


def apply():
    names = keyword_names()
    done = []
    files = ["content/base/cards.json"] + sorted(glob.glob("content/base/cards/*.json"))
    for f in files:
        raw = open(f).read()
        data = json.loads(raw)
        changed = False
        for c in data["cards"]:
            if c["id"] not in SPREAD:
                continue
            kw, n, _ = SPREAD[c["id"]]
            if kw in c.get("keywords", []):
                continue
            c.setdefault("keywords", []).append(kw)
            label = names[kw] + (" %d" % n if n else "")
            if n:
                c.setdefault("stacks", {})[kw] = n
            text = c.get("text", "")
            c["text"] = label + "." + (" " + text if text else "")
            changed = True
            done.append(c["id"])
        if changed:
            open(f, "w").write(json.dumps(data, indent=2, ensure_ascii=False) + "\n")
    return done


if __name__ == "__main__":
    out = apply()
    print("%d cards got a keyword" % len(out))
    missing = set(SPREAD) - set(out)
    if missing:
        print("not changed:", sorted(missing))
