"""Makes the copy of the project that the Android export runs on (tools/android/build_apk.sh calls it).

art/ has a .gdignore so Godot never imports the 400+ pictures (the game reads them as plain files, see
src/content/art_folder.gd). A .gdignore'd folder is also left out of every export. Windows builds ship art/ beside
the .exe, but an APK has no such folder. So the Android build copies the project, takes the .gdignore off the copy's
art/ and gives each picture a "keep" .import file: Godot then packs the pictures into the APK as they are (stored,
not re-compressed, because they are already JPEG/PNG/WEBP) and the game finds them at res://art/... as usual.
The real project is never changed.

Phones get smaller pictures (shrink=True, the default from the command line): art pictures are scaled down to
MOBILE_WIDTH for their kind and saved as WebP (needs Pillow), and pack images imported by Godot are switched to
lossy compression with a size limit. This took the APK from about 213 MB to well under 100 MB.

Usage: python tools/android/stage_project.py <stage dir> [project dir]
"""
import os
import shutil
import sys

SKIP_TOP = {".git", ".godot", "build", "tests", "tools", ".github", "__pycache__", ".pytest_cache"}
PICTURE_EXTS = {".png", ".jpg", ".jpeg", ".webp"}
KEEP_IMPORT = '[remap]\n\nimporter="keep"\n'
# Widest picture each art kind needs on a phone (cards are drawn at most about 300 px wide on a 1280x800 canvas).
MOBILE_WIDTH = {"cards": 448, "relics": 320, "powers": 320, "items": 320, "adventures": 960, "backgrounds": 1280}
WEBP_QUALITY = 74
PACK_IMAGE_LIMIT = 640


def shrink_picture(path, width):
    """Rewrites a picture as a WebP no wider than `width`; returns the new path (the old file is removed),
    or the old path when it cannot be read."""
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
    out = os.path.splitext(path)[0] + ".webp"
    img.save(out, "WEBP", quality=WEBP_QUALITY, method=6)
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
                        out.write(KEEP_IMPORT)
                    pictures += 1
    if shrink:
        shrink_pack_imports(stage_dir)
    return pictures


if __name__ == "__main__":
    if len(sys.argv) < 2:
        sys.exit(__doc__)
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    project = args[1] if len(args) > 1 else os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")
    n = stage(args[0], project, shrink="--full-art" not in sys.argv)
    print("Staged the project in %s (%d pictures kept as plain files)" % (sys.argv[1], n))
