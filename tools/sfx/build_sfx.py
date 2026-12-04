"""Builds assets/sfx from free CC0 sound packs on OpenGameArt (every licence checked on its page, 2026-12-04).

Usage: python tools/sfx/build_sfx.py <downloads dir>
The downloads dir holds each pack unzipped under the folder name given in PACKS (fetch the zip from its page).
Each chosen sound is made mono 44.1 kHz, its leading silence trimmed, cut to a maximum length with a short fade,
levelled (mean about -20 dB, peak at most -1 dB) and saved as Ogg Vorbis. sfx.json maps game sounds to files
(rotated for variety) and carries the credits. Sounds without files keep the game's generated clip."""
import json, pathlib, re, subprocess, sys

ROOT = pathlib.Path(__file__).resolve().parents[2]
OUT = ROOT / "assets/sfx"

PACKS = {  # folder: (title, author, page)
    "kenney_casino-audio": ("54 Casino sound effects (cards, dice, chips)", "Kenney", "https://opengameart.org/content/54-casino-sound-effects-cards-dice-chips"),
    "kenney_interfaceSounds": ("Interface Sounds", "Kenney", "https://opengameart.org/content/interface-sounds"),
    "RPGsounds_Kenney": ("50 RPG sound effects", "Kenney", "https://opengameart.org/content/50-rpg-sound-effects"),
    "80-CC0-RPG-SFX_0": ("80 CC0 RPG SFX", "rubberduck", "https://opengameart.org/content/80-cc0-rpg-sfx"),
    "jagged": ("Magic Spell SFX", "JaggedStone", "https://opengameart.org/content/magic-spell-sfx"),
    "sword_-_starninjas_1": ("20 Sword Sound Effects (Attacks and Clashes)", "StarNinjas", "https://opengameart.org/content/20-sword-sound-effects-attacks-and-clashes"),
    "impact_-_starninjas": ("10 Impact/Shield Blocks", "StarNinjas", "https://opengameart.org/content/10-impactshield-blocks"),
    "150gameeffectsounds": ("150 Combat Sound Effects (collection; these files are from Kenney's Impact Sounds and Sci-fi Sounds and lentikula's Healing Spell Impacts)", "untamedpixels (collection), Kenney, lentikula", "https://opengameart.org/content/150-combat-sound-effects"),
}

# game sound: [(pack folder, file name pattern), ...], max seconds
SOUNDS = {
    "click": ([("kenney_interfaceSounds", "click_001.ogg"), ("kenney_interfaceSounds", "click_003.ogg")], 0.3),
    "draw": ([("kenney_casino-audio", "card-slide-1.ogg"), ("kenney_casino-audio", "card-slide-2.ogg"), ("kenney_casino-audio", "card-slide-3.ogg")], 0.7),
    "play": ([("RPGsounds_Kenney", "drawKnife1.ogg"), ("RPGsounds_Kenney", "drawKnife2.ogg")], 0.6),
    "summon": ([("kenney_casino-audio", "card-place-1.ogg"), ("kenney_casino-audio", "card-place-2.ogg"), ("kenney_casino-audio", "card-place-4.ogg")], 0.7),
    "spell_burst": ([("80-CC0-RPG-SFX_0", "spell_01.ogg"), ("80-CC0-RPG-SFX_0", "spell_02.ogg")], 0.8),
    "spell_fast": ([("jagged", "magical_1_0.ogg"), ("jagged", "magical_3.ogg"), ("jagged", "magical_5.ogg")], 1.6),
    "spell_slow": ([("jagged", "magical_4.ogg"), ("jagged", "magical_7_0.ogg")], 2.2),
    "attack": ([("sword_-_starninjas_1", "sword.1.ogg"), ("sword_-_starninjas_1", "sword.2.ogg"), ("sword_-_starninjas_1", "sword.3.ogg")], 0.8),
    "block": ([("impact_-_starninjas", "impact.1.ogg"), ("impact_-_starninjas", "impact.2.ogg"), ("impact_-_starninjas", "impact.3.ogg")], 0.8),
    "hit": ([("150gameeffectsounds", "impact_punch_medium_000_*.wav"), ("150gameeffectsounds", "impact_punch_medium_001_*.wav"), ("150gameeffectsounds", "impact_punch_medium_002_*.wav")], 0.5),
    "nexus": ([("150gameeffectsounds", "low_frequency_explosion_001_*.wav"), ("150gameeffectsounds", "low_frequency_explosion_000_*.wav")], 1.3),
    "death": ([("80-CC0-RPG-SFX_0", "creature_die_01.ogg"), ("150gameeffectsounds", "explosion_crunch_000_*.wav")], 1.0),
    "level_up": ([("150gameeffectsounds", "Healing Spell Impact 10_s08.wav"), ("150gameeffectsounds", "Healing Spell Impact 5_s08.wav")], 2.2),
    "reward": ([("80-CC0-RPG-SFX_0", "item_gem_01.ogg"), ("80-CC0-RPG-SFX_0", "item_gem_03.ogg")], 0.6),
    "buy": ([("80-CC0-RPG-SFX_0", "item_coins_01.ogg"), ("RPGsounds_Kenney", "handleCoins.ogg")], 0.9),
    "map_move": ([("RPGsounds_Kenney", "footstep00.ogg+footstep01.ogg"), ("RPGsounds_Kenney", "footstep02.ogg+footstep03.ogg")], 0.8),
}
# Sounds that reuse another's files.
ALIASES = {"spell": "spell_fast", "heal": "level_up"}

def find(dl, pack, pattern):
    hits = sorted(p for p in (dl / pack).rglob(pattern) if "__MACOSX" not in p.parts)
    if not hits:
        sys.exit(f"missing {pack}/{pattern}")
    return hits[0]

def volume(path):
    out = subprocess.run(["ffmpeg", "-hide_banner", "-i", str(path), "-af", "volumedetect", "-f", "null", "-"], capture_output=True, text=True).stderr
    return float(re.search(r"mean_volume: ([-\d.]+)", out)[1]), float(re.search(r"max_volume: ([-\d.]+)", out)[1])

def build(dl):
    OUT.mkdir(parents=True, exist_ok=True)
    tmp = OUT / "_tmp.wav"
    table, used = {}, {}
    for name, (sources, max_s) in SOUNDS.items():
        table[name] = []
        for i, (pack, pattern) in enumerate(sources, 1):
            parts = [find(dl, pack, p) for p in pattern.split("+")]
            ins = sum((["-i", str(p)] for p in parts), [])
            # footstep pairs: the second step 0.3 s after the first
            mix = "[0:a]aresample=44100,pan=mono|c0=0.5*c0+0.5*c1[a]" if len(parts) == 1 else \
                "[0:a]aresample=44100,pan=mono|c0=c0[s0];[1:a]aresample=44100,pan=mono|c0=c0,adelay=300[s1];[s0][s1]amix=inputs=2:normalize=0[a]"
            if len(parts) == 1 and subprocess.run(["ffprobe", "-v", "error", "-select_streams", "a", "-show_entries", "stream=channels", "-of", "csv=p=0", str(parts[0])], capture_output=True, text=True).stdout.strip() == "1":
                mix = "[0:a]aresample=44100[a]"
            chain = f"{mix};[a]silenceremove=start_periods=1:start_threshold=-50dB,atrim=0:{max_s},afade=t=out:st={max(0.0, max_s - 0.15)}:d=0.15[o]"
            subprocess.run(["ffmpeg", "-loglevel", "error", "-y", *ins, "-filter_complex", chain, "-map", "[o]", str(tmp)], check=True)
            mean, peak = volume(tmp)
            gain = min(-20.0 - mean, -1.0 - peak)
            target = OUT / f"{name}_{i}.ogg"
            subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-i", str(tmp), "-af", f"volume={gain:.2f}dB", "-map_metadata", "-1",
                            "-ac", "1", "-c:a", "libvorbis", "-q:a", "3", str(target)], check=True)
            table[name].append(target.name)
            used.setdefault(pack, []).append(name)
    tmp.unlink()
    for alias, of in ALIASES.items():
        table[alias] = list(table[of])
    credits = [{"title": PACKS[p][0], "author": PACKS[p][1], "license": "CC0", "source_url": PACKS[p][2],
                "used_for": sorted(set(n.replace("_", " ") for n in used[p]))} for p in PACKS if p in used]
    doc = {"version": 1, "note": "Made by tools/sfx/build_sfx.py. Each sound plays its files in turn.", "sounds": table, "credits": credits}
    (OUT / "sfx.json").write_text(json.dumps(doc, indent=2) + "\n", encoding="utf-8")
    print(f"{sum(len(v) for k, v in table.items() if k not in ALIASES)} files for {len(table)} sounds")

if __name__ == "__main__":
    build(pathlib.Path(sys.argv[1]))
