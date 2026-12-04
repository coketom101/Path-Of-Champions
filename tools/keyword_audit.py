"""Keyword audit: how many keywords the base game has and how widely cards use them, against the target
Thomas set (2026-12-04): 60-75 keywords in total, 60-70% of collectible units with at least one keyword
(most with 1-2, only champions or rares with 3), and each archetype or stacking keyword on 8-15 cards.

Run: python tools/keyword_audit.py [--pack content/base]   (prints a report; never changes files)
"""
import argparse
import collections
import glob
import json
import os

TARGET_KEYWORDS = (60, 75)
TARGET_COVERAGE = (60, 70)


def load(pack, kind):
    files = [os.path.join(pack, kind + ".json")] + sorted(glob.glob(os.path.join(pack, kind, "*.json")))
    out = []
    for f in files:
        if os.path.exists(f):
            out += json.load(open(f, encoding="utf-8"))[kind]
    return out


def walk(node, found):
    """Counts keywords that effects grant (grant_keyword, add_stacks) or read, anywhere inside an entry."""
    if isinstance(node, dict):
        if node.get("op") in ("grant_keyword", "add_stacks", "spend_stacks") and "keyword" in node:
            found[node["keyword"]] += 1
        for v in node.values():
            walk(v, found)
    elif isinstance(node, list):
        for v in node:
            walk(v, found)


def audit(pack):
    keywords = load(pack, "keywords")
    cards = load(pack, "cards")
    relics = load(pack, "relics")
    items = load(pack, "items")
    units = [c for c in cards if c["type"] == "unit" and not c.get("token") and not c.get("enemy_only")]
    printed = collections.Counter()
    for c in cards:
        for kw in set(c.get("keywords", [])) | set(c.get("stacks", {})):
            printed[kw] += 1
    for it in items:
        for kw in it.get("keywords", []):
            printed[kw] += 1
    granted = collections.Counter()
    walk(cards, granted)
    walk(relics, granted)
    walk(load(pack, "powers"), granted)
    with_kw = [c for c in units if c.get("keywords") or c.get("stacks")]
    dist = collections.Counter(len(set(c.get("keywords", [])) | set(c.get("stacks", {}))) for c in units)
    lines = []
    n = len(keywords)
    lines.append("Keywords: %d (target %d-%d)" % (n, *TARGET_KEYWORDS))
    lines.append("  stacking: %d, harmful: %d, with data abilities: %d" % (
        sum(1 for k in keywords if k.get("stacking")), sum(1 for k in keywords if k.get("harmful")),
        sum(1 for k in keywords if k.get("abilities"))))
    pct = 100.0 * len(with_kw) / max(1, len(units))
    lines.append("Collectible units with a keyword: %d of %d (%.0f%%, target %d-%d%%)" % (len(with_kw), len(units), pct, *TARGET_COVERAGE))
    lines.append("  keywords per unit: " + ", ".join("%d: %d" % kv for kv in sorted(dist.items())))
    lines.append("")
    lines.append("%-16s %8s %8s" % ("keyword", "printed", "granted"))
    for k in sorted(keywords, key=lambda k: (printed[k["id"]] + granted[k["id"]], k["id"])):
        flag = "  <- unused" if printed[k["id"]] + granted[k["id"]] == 0 else ("  <- thin" if printed[k["id"]] + granted[k["id"]] < 3 else "")
        lines.append("%-16s %8d %8d%s" % (k["id"], printed[k["id"]], granted[k["id"]], flag))
    return "\n".join(lines)


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("--pack", default="content/base")
    print(audit(ap.parse_args().pack))
