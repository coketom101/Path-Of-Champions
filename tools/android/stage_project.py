"""Makes the copy of the project that the Android export runs on (tools/android/build_apk.sh calls it).

art/ has a .gdignore so Godot never imports the 400+ pictures (the game reads them as plain files, see
src/content/art_folder.gd). A .gdignore'd folder is also left out of every export. Windows builds ship art/ beside
the .exe, but an APK has no such folder. So the Android build copies the project, takes the .gdignore off the copy's
art/ and gives each picture a "keep" .import file: Godot then packs the pictures into the APK as they are (stored,
not re-compressed, because they are already JPEG/PNG/WEBP) and the game finds them at res://art/... as usual.
The real project is never changed.

Usage: python tools/android/stage_project.py <stage dir> [project dir]
"""
import os
import shutil
import sys

SKIP_TOP = {".git", ".godot", "build", "tests", "tools", ".github", "__pycache__", ".pytest_cache"}
PICTURE_EXTS = {".png", ".jpg", ".jpeg", ".webp"}
KEEP_IMPORT = '[remap]\n\nimporter="keep"\n'


def stage(stage_dir, project_dir):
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
            for f in files:
                if os.path.splitext(f)[1].lower() in PICTURE_EXTS:
                    with open(os.path.join(folder, f + ".import"), "w", newline="\n") as out:
                        out.write(KEEP_IMPORT)
                    pictures += 1
    return pictures


if __name__ == "__main__":
    if len(sys.argv) < 2:
        sys.exit(__doc__)
    project = sys.argv[2] if len(sys.argv) > 2 else os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")
    n = stage(sys.argv[1], project)
    print("Staged the project in %s (%d pictures kept as plain files)" % (sys.argv[1], n))
