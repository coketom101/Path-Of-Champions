"""Makes the copy of the project that the Android export runs on (tools/android/build_apk.sh calls it).

art/ has a .gdignore so Godot never imports the 400+ pictures (the game reads them as plain files, see
src/content/art_folder.gd). A .gdignore'd folder is also left out of every export. Windows builds ship art/ beside
the .exe, but an APK has no such folder. So the Android build copies the project, takes the .gdignore off the copy's
art/ and gives each picture a texture .import file: Godot imports the pictures as compressed textures (lossy WebP
inside, like the pack pictures) and the game loads them through ResourceLoader at res://art/... (ArtFolder.is_imported).
0.31 packed them as plain "keep" files instead, and phones showed no art at all (2026-12-04), so the APK now uses
the same import path as every other texture in the game. The real project is never changed.

Phones get smaller pictures (shrink=True, the default from the command line): art pictures are scaled down to
MOBILE_WIDTH for their kind and saved as WebP (needs Pillow), and pack images imported by Godot are switched to
lossy compression with a size limit. This took the APK from about 213 MB to well under 100 MB.

Music (2026-12-05, region music batch): phones also get smaller music. Every .ogg under assets/music is re-encoded
as mono Ogg Vorbis at PHONE_MUSIC_KBPS (needs ffmpeg with libvorbis; the build stops without it, because the full
music would push the APK past 100 MB). PHONE_MUSIC=keep in the environment skips it.

Usage: python tools/android/stage_project.py <stage dir> [project dir]
"""
import os
import shutil
import sys

SKIP_TOP = {".git", ".godot", "build", "tests", "tools", ".github", "__pycache__", ".pytest_cache"}
PICTURE_EXTS = {".png", ".jpg", ".jpeg", ".webp"}
# Pictures become textures: lossy (WebP inside) for the painted art, lossless for the small keyword icons.
TEXTURE_IMPORT = ('[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\n\n[params]\n\n'
                  'compress/mode=%d\ncompress/lossy_quality=%s\nmipmaps/generate=false\nprocess/fix_alpha_border=true\n'
                  'detect_3d/compress_to=0\n')
LOSSLESS_KINDS = {"keywords"}
# Widest picture each art kind needs on a phone. Hand and board cards show card art well under 256 px wide on a phone
# (big previews are a little softer). 0.34: 1494 card pictures at 352 px made a 108 MiB APK; 256 px and quality 0.65
# keep it well under 100 MB. 0.35: the themed AI art (more detail than the museum pictures, plus 360 star power icons)
# brought it back to 98 MB, so cards went to 240 px (the width of a full-art lane card), powers to 176, relics to 256.
MOBILE_WIDTH = {"cards": 240, "relics": 256, "powers": 176, "items": 288, "adventures": 960, "backgrounds": 1280}
WEBP_QUALITY = 65          # Godot's lossy import quality is WEBP_QUALITY / 100
PACK_IMAGE_LIMIT = 640


def import_text(kind):
    lossless = kind in LOSSLESS_KINDS
    return TEXTURE_IMPORT % (0 if lossless else 1, "0.7" if lossless else str(WEBP_QUALITY / 100))


def shrink_picture(path, width):
    """Rewrites a picture as a PNG no wider than `width` (Godot's import then compresses it once, so it is not
    made lossy twice); returns the new path (the old file is removed), or the old path when it cannot be read."""
    from PIL import Image
    try:
        img = Image.open(path)
        img.load()
    except Exception:
        return path
    if img.mode not in ("RGB", "RGBA"):
        img = img.convert("RGBA" if "A" in img.getbands() else "RGB")
    if img.width > width:
        img = img.resize((width, max(1, round(img.height * width / img.width))), Image.LANCZOS)
    out = os.path.splitext(path)[0] + ".png"
    img.save(out, "PNG", compress_level=1)
    if out != path:
        os.remove(path)
    return out


def shrink_pack_imports(stage_dir):
    """Pack images are Godot imports (lossless by default): make them lossy WebP with a size limit."""
    count = 0
    packs = os.path.join(stage_dir, "content", "packs")
    for folder, _dirs, files in os.walk(packs):
        for f in files:
            if not f.endswith(".import"):
                continue
            p = os.path.join(folder, f)
            with open(p) as fh:
                text = fh.read()
            if 'importer="texture"' not in text:
                continue
            text = text.replace("compress/mode=0", "compress/mode=1").replace("process/size_limit=0", "process/size_limit=%d" % PACK_IMAGE_LIMIT)
            with open(p, "w", newline="\n") as fh:
                fh.write(text)
            count += 1
    return count

# Mono 32 kbps Vorbis: about 4 kB a second, against about 8 kB for the stereo quality 0-1 files in the repository.
PHONE_MUSIC_KBPS = 32


def shrink_music(stage_dir):
    """Re-encodes every .ogg under assets/music as mono PHONE_MUSIC_KBPS Vorbis (same names, so the .import files
    and music.json still match). Returns (files, bytes before, bytes after)."""
    music = os.path.join(stage_dir, "assets", "music")
    if os.environ.get("PHONE_MUSIC", "") == "keep" or not os.path.isdir(music):
        return 0, 0, 0
    ffmpeg = shutil.which("ffmpeg")
    if ffmpeg is None:
        sys.exit("stage_project.py: ffmpeg is needed to make the phone copies of the music "
                 "(install it, or set PHONE_MUSIC=keep for a bigger APK)")
    import subprocess
    count, before, after = 0, 0, 0
    for folder, _dirs, files in os.walk(music):
        for f in sorted(files):
            if not f.endswith(".ogg"):
                continue
            path = os.path.join(folder, f)
            tmp = path + ".phone.ogg"
            subprocess.run([ffmpeg, "-v", "error", "-y", "-i", path, "-vn", "-ac", "1", "-ar", "44100",
                            "-c:a", "libvorbis", "-b:a", "%dk" % PHONE_MUSIC_KBPS, tmp], check=True)
            before += os.path.getsize(path)
            after += os.path.getsize(tmp)
            os.replace(tmp, path)
            count += 1
    return count, before, after


def stage(stage_dir, project_dir, shrink=False):
    project_dir = os.path.abspath(project_dir)
    stage_dir = os.path.abspath(stage_dir)
    if os.path.exists(stage_dir):
        shutil.rmtree(stage_dir)
    os.makedirs(stage_dir)
    for name in sorted(os.listdir(project_dir)):
        if name in SKIP_TOP:
            continue
        src = os.path.join(project_dir, name)
        dst = os.path.join(stage_dir, name)
        if os.path.isdir(src):
            shutil.copytree(src, dst, ignore=shutil.ignore_patterns("__pycache__"))
        else:
            shutil.copy2(src, dst)
    art = os.path.join(stage_dir, "art")
    pictures = 0
    if os.path.isdir(art):
        gdignore = os.path.join(art, ".gdignore")
        if os.path.exists(gdignore):
            os.remove(gdignore)
        for folder, _dirs, files in os.walk(art):
            kind = os.path.basename(folder)
            for f in sorted(files):
                if shrink and kind in MOBILE_WIDTH and os.path.splitext(f)[1].lower() in PICTURE_EXTS:
                    f = os.path.basename(shrink_picture(os.path.join(folder, f), MOBILE_WIDTH[kind]))
                if os.path.splitext(f)[1].lower() in PICTURE_EXTS:
                    with open(os.path.join(folder, f + ".import"), "w", newline="\n") as out:
                        out.write(import_text(kind))
                    pictures += 1
    if shrink:
        shrink_pack_imports(stage_dir)
        n, before, after = shrink_music(stage_dir)
        if n:
            print("Phone music: %d tracks, %.1f MB -> %.1f MB" % (n, before / 1e6, after / 1e6))
    return pictures


if __name__ == "__main__":
    if len(sys.argv) < 2:
        sys.exit(__doc__)
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    project = args[1] if len(args) > 1 else os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")
    n = stage(args[0], project, shrink="--full-art" not in sys.argv)
    print("Staged the project in %s (%d pictures imported as textures)" % (sys.argv[1], n))
