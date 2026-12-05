"""Region music batch 1 (2026-12-05): a map track and a battle track for each region.

Thomas asked for royalty-free music that fits each region: the nine base regions and the six Worlds Beyond sets.
Every track here is CC0 on OpenGameArt (licence checked on each page on 2026-12-05). Regions that already had a
track from the first music batch (Frostmere, Hollowfen, Saltspire, Iron Dominion, The Gilded Necropolis) keep it;
content/base/music.json names them with their region now.

The script downloads each piece from OpenGameArt, matches its loudness to the rest of the music (-16 LUFS, like the
first batch), encodes it as Ogg Vorbis quality 0 (stereo, 44.1 kHz; about 55 kbps, a little under the first batch's
quality 1 so the repository stays small) into assets/music/regions/, and writes content/base/music/regions.json.
Phones get smaller mono copies of all music when the APK is built (tools/android/stage_project.py).

Godot needs an .import file beside each new .ogg: run `godot --headless --path . --import` after this script.

Usage: python tools/music/region_music.py [--only <id>...] [--keep-downloads <dir>]
Needs ffmpeg (with libvorbis) and network access to opengameart.org.
"""
import json
import os
import shutil
import subprocess
import sys
import tempfile
import urllib.parse
import urllib.request
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
OUT_DIR = ROOT / "assets/music/regions"
FRAGMENT = ROOT / "content/base/music/regions.json"
FILES = "https://opengameart.org/sites/default/files/"

# id suffix, region, where it plays in that region (map = the adventure map, battle = that region's battles),
# title, composer, OpenGameArt page, downloaded file, member of a zip (when the download is a zip).
TRACKS = [
    # ---- base regions ----
    ("crimson_reach_map", "Crimson Reach", "map", "Gladiator's Lament - Epic Tragic Music", "Sorth",
     "gladiators-lament-epic-tragic-music", "gladiator_lament.mp3", None),
    ("crimson_reach_battle", "Crimson Reach", "battle", "Bloody Tribute", "Eldritch Grim",
     "bloody-tribute", "bloody_tribute.wav", None),
    ("iron_dominion_battle", "Iron Dominion", "battle", "Some Militaristic Tune", "Spring Spring",
     "some-militaristic-tune", "march2_0.ogg", None),
    ("gearhaven_map", "Gearhaven", "map", "Clocktower / Clockwise / Clockwork / Time Passing / Loop", "KiluaBoy",
     "clocktower-clockwise-clockwork-time-passing-loop", "WeHaveTimeO_0.ogg", None),
    ("gearhaven_battle", "Gearhaven", "battle", "Steampunk music", "bertsz",
     "steampunk-music", "allin.flac", None),
    ("cinderholt_map", "Cinderholt", "map", "Ambience of a Fallen Age (Entering the Volcano)", "Umplix",
     "ambience-of-a-fallen-age", "entering_the_volcano.wav", None),
    ("cinderholt_battle", "Cinderholt", "battle", "The Fire Dragon (loop)", "Umplix",
     "the-fire-dragon", "the_fire_dragon_loop.wav", None),
    ("hollowfen_map", "Hollowfen", "map", "Lanterns in the Hollowed Forest (loop)", "Tsorthan Grove",
     "lanterns-in-the-hollowed-forest", "lanterns_in_the_hollowed_forest_loop.flac", None),
    ("saltspire_map", "Saltspire", "map", "Merchants and Sea Salt", "NBJDLukasAbsolut",
     "merchants-and-sea-salt", "merchants_and_sea_salt.wav", None),
    ("starweald_map", "Starweald", "map", "Harmony in the Mists (loop)", "Tsorthan Grove",
     "harmony-in-the-mists", "harmony_in_the_mists_loop.flac", None),
    ("starweald_battle", "Starweald", "battle", "Fantasy Choir 2", "cesisco",
     "fantasy-choir-3-orchestral-pieces", "FantasyChoir24bit.zip", "Fantasy Choir 2.wav"),
    ("thornwild_map", "Thornwild", "map", "Beautiful Forest [Orchestra]", "nene",
     "beautiful-forest-orchestra", "beautiful_forest_16bit_44.1khz_1.ogg", None),
    ("thornwild_battle", "Thornwild", "battle", "Celtic Loop", "stereoscopic",
     "celtic-loop", "celtic_0.mp3", None),
    # ---- Worlds Beyond sets ----
    ("starfall_map", "The Starfall", "map", "Galactic Temple", "yd",
     "galactic-temple", "GalacticTemple.zip", "GalacticTemple.ogg"),
    ("starfall_battle", "The Starfall", "battle", "Hunter-class Lifeform", "vitalezzz",
     "hunter-class-lifeform", "hunter-class_lifeform_1.mp3", None),
    ("moonward_map", "The Moonward Isles", "map", "Orient Peace Valley", "Tozan",
     "orient-peace-valley", "orien1_0.ogg", None),
    ("moonward_battle", "The Moonward Isles", "battle", "Boss_Koto", "G_P",
     "bosskoto", "boss_koto.mp3", None),
    ("hikari_map", "Hikari Academy", "map", "School day (Sun)", "KiluaBoy",
     "school-day-rain-sun-loop", "SchoolDay_0.ogg", None),
    ("hikari_battle", "Hikari Academy", "battle", "Determination - Anime Style Music", "HydroGene",
     "determination-anime-style-music", "determination_1.mp3", None),
    ("ashfall_map", "The Ashfall Frontier", "map", "Wild West Music: Desert Theme", "Umplix",
     "wild-west-music", "desert_theme.zip", "Desert Theme/Desert Theme.wav"),
    ("ashfall_battle", "The Ashfall Frontier", "battle", "Wild West Music: The Cowboy's Theme", "Umplix",
     "wild-west-music", "cowboy_theme.zip", "Cowboy Theme/The Cowboy's Theme.wav"),
    ("gaslit_map", "The Gaslit Veil", "map", "Apparitions Ball", "Bobjt",
     "apparitions-ball", "apparitions_ball.ogg", None),
    ("gaslit_battle", "The Gaslit Veil", "battle", "Barely a Fleshwound (dark version)", "iamoneabe",
     "barely-a-fleshwound", "dark_fleshwound_2.mp3", None),
    ("necropolis_map", "The Gilded Necropolis", "map", "Desert Mystic 2", "PolygonDan",
     "desertmystic-dynastic-egyptian-theme-cc0", "Desert_Mystic By Polygondan.zip", "Desert Mystic2.mp3"),
    ("necropolis_battle", "The Gilded Necropolis", "battle", "Hidden Temple", "Eldritch Grim",
     "hidden-temple", "hidden_temple_0.wav", None),
]
QUALITY = "0"       # libvorbis -q:a (the first batch used 1)
LOUDNESS = "loudnorm=I=-16:TP=-1.5:LRA=11"


def entry(t):
    key, region, use, title, author, page, _file, _member = t
    return {"id": "base:music_" + key, "name": title, "author": author, "license": "CC0",
            "source_url": "https://opengameart.org/content/" + page, "file": "regions/%s.ogg" % key,
            "regions": [region], "region_slots": [use]}


def fetch(url, dest):
    req = urllib.request.Request(url, headers={"User-Agent": "Mozilla/5.0 (game music fetch)"})
    with urllib.request.urlopen(req, timeout=120) as r, open(dest, "wb") as fh:
        shutil.copyfileobj(r, fh)


def source_file(t, work):
    key, _region, _use, _title, _author, _page, file, member = t
    folder = work / key
    folder.mkdir(parents=True, exist_ok=True)
    dl = folder / file
    if not dl.exists():
        fetch(FILES + urllib.parse.quote(file), dl)
    if member is None:
        return dl
    out = folder / "x"
    with zipfile.ZipFile(dl) as z:
        names = [n for n in z.namelist() if n == member]
        if not names:
            raise SystemExit("%s: %s not in %s" % (key, member, file))
        # only the one member, written under our own folder (never trust paths inside the zip)
        target = out / Path(member).name
        out.mkdir(exist_ok=True)
        with z.open(names[0]) as src, open(target, "wb") as fh:
            shutil.copyfileobj(src, fh)
    return target


def encode(src, dest):
    dest.parent.mkdir(parents=True, exist_ok=True)
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", str(src), "-vn", "-af", LOUDNESS, "-ar", "44100", "-ac", "2",
                    "-c:a", "libvorbis", "-q:a", QUALITY, str(dest)], check=True)


def main(argv):
    only = set()
    keep = None
    i = 0
    while i < len(argv):
        if argv[i] == "--only":
            i += 1
            while i < len(argv) and not argv[i].startswith("--"):
                only.add(argv[i])
                i += 1
            continue
        if argv[i] == "--keep-downloads":
            keep = Path(argv[i + 1])
            i += 2
            continue
        raise SystemExit(__doc__)
    work = keep or Path(tempfile.mkdtemp(prefix="region_music_"))
    for t in TRACKS:
        if only and t[0] not in only:
            continue
        dest = OUT_DIR / ("%s.ogg" % t[0])
        encode(source_file(t, work), dest)
        print("%-24s %6.0f KB" % (t[0], dest.stat().st_size / 1024))
    FRAGMENT.parent.mkdir(parents=True, exist_ok=True)
    doc = {"schema_version": 1, "music": [entry(t) for t in TRACKS]}
    FRAGMENT.write_text(json.dumps(doc, indent=2, ensure_ascii=False) + "\n", encoding="utf-8", newline="\n")
    if keep is None:
        shutil.rmtree(work, ignore_errors=True)


if __name__ == "__main__":
    main(sys.argv[1:])
