"""Keyword spread 1: gives existing keyword-less base units a keyword that fits what they already do, so more of the
collection carries keywords (Thomas's target: 60-70% of collectible units). Stats stay the same unless noted.
Run once; it skips cards that already have the keyword. The JSON wins after tuning."""
import glob
import json

# id: (keyword, stacks or 0, why)
SPREAD = {
    "base:lab_drone": ("spellbound", 0, "a tinkerer's drone that sparks when spells fly"),
    "base:scribe": ("omen", 0, "reads ahead before it writes"),
    "base:watchful_sentry": ("thorns", 1, "a blocker that punishes attackers"),
    "base:greyhollow_sentinel": ("undertow", 0, "a blocker that sends small attackers home"),
    "base:lantern_keeper": ("grudge", 0, "already cares when allies die"),
    "base:ember_pilgrim": ("martyr", 0, "a pilgrim who gives their life for the hero"),
    "base:rubble_golem": ("thorns", 1, "a heap of jagged stone"),
    "base:dominion_recruiter": ("warcry", 0, "a drill shout when the champion charges"),
    "base:fen_revenant": ("mantle", 0, "a revenant that takes up the fallen's power"),
    "base:sky_monk": ("echo_of_legend", 0, "a monk who rises with the champion"),
    "base:apprentice_smith": ("momentum", 0, "a young smith who swings harder every time"),
    "base:omen_reader": ("omen", 0, "pays off its own Foresee"),
    "base:gluttonous_grub": ("brood", 1, "a grub that bursts into hatchlings"),
    "base:echo_duelist": ("oathbound", 0, "Seren's duelist follows the champion in"),
    "base:veil_squire": ("oathbound", 0, "a squire sworn to the champion"),
    "base:bellows_hand": ("ember", 1, "keeps a little fire for itself"),
    "base:hearth_guard": ("thorns", 1, "a guard in a spiked hearth-iron coat"),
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
