"""Android build: the staging step (tools/android/stage_project.py) and the export settings it relies on."""
import configparser
import os
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, "tools", "android"))
import stage_project  # noqa: E402


def _write(path, text="x"):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w") as f:
        f.write(text)


def test_stage_imports_pictures_as_textures(tmp_path):
    # 0.31 packed the pictures as plain "keep" files and phones showed no art; they are textures now.
    proj = tmp_path / "proj"
    _write(str(proj / "project.godot"), "config_version=5\n")
    _write(str(proj / "art" / ".gdignore"), "")
    _write(str(proj / "art" / "README.txt"))
    _write(str(proj / "art" / "cards" / "base--a.jpg"))
    _write(str(proj / "art" / "relics" / "base--b.PNG"))
    _write(str(proj / "content" / "base" / "cards.json"), "{}")
    _write(str(proj / "tests" / "run_tests.gd"))
    _write(str(proj / "tools" / "x.py"))
    _write(str(proj / ".godot" / "cache"))
    stage = tmp_path / "stage"
    _write(str(stage / "old_file"))   # a stale stage is replaced
    n = stage_project.stage(str(stage), str(proj))
    assert n == 2
    assert not (stage / "art" / ".gdignore").exists()
    assert (proj / "art" / ".gdignore").exists(), "the real project is never changed"
    imp = (stage / "art" / "cards" / "base--a.jpg.import").read_text()
    assert 'importer="texture"' in imp and "keep" not in imp
    assert "compress/mode=1" in imp, "painted art is lossy-compressed"
    assert "mipmaps/generate=false" in imp
    assert (stage / "art" / "relics" / "base--b.PNG.import").exists()
    assert not (stage / "art" / "README.txt.import").exists()
    assert (stage / "content" / "base" / "cards.json").exists()
    for gone in ["tests", "tools", ".godot", "old_file"]:
        assert not (stage / gone).exists(), gone



def test_stage_shrinks_pictures_for_phones(tmp_path):
    from PIL import Image
    proj = tmp_path / "proj"
    _write(str(proj / "project.godot"), "config_version=5\n")
    _write(str(proj / "art" / ".gdignore"), "")
    os.makedirs(str(proj / "art" / "cards"))
    os.makedirs(str(proj / "art" / "keywords"))
    Image.new("RGB", (704, 905), (120, 40, 30)).save(str(proj / "art" / "cards" / "base--a.jpg"), quality=95)
    Image.new("RGBA", (128, 128), (0, 0, 0, 0)).save(str(proj / "art" / "keywords" / "base--k.png"))
    _write(str(proj / "art" / "cards" / "base--broken.jpg"), "not a picture")
    imp = proj / "content" / "packs" / "p" / "images" / "x.webp.import"
    _write(str(imp), '[remap]\nimporter="texture"\n[params]\ncompress/mode=0\nprocess/size_limit=0\n')
    stage = tmp_path / "stage"
    n = stage_project.stage(str(stage), str(proj), shrink=True)
    assert n == 3
    small = stage / "art" / "cards" / "base--a.png"
    assert small.exists() and not (stage / "art" / "cards" / "base--a.jpg").exists()
    assert Image.open(str(small)).size == (240, 309)
    assert (stage / "art" / "cards" / "base--a.png.import").exists()
    assert (stage / "art" / "keywords" / "base--k.png").exists(), "keyword icons are already small"
    icon = (stage / "art" / "keywords" / "base--k.png.import").read_text()
    assert "compress/mode=0" in icon, "keyword icons stay lossless"
    assert (stage / "art" / "cards" / "base--broken.jpg").exists(), "unreadable files are left alone"
    text = (stage / "content" / "packs" / "p" / "images" / "x.webp.import").read_text()
    assert "compress/mode=1" in text and "process/size_limit=640" in text
    assert (proj / "art" / "cards" / "base--a.jpg").exists(), "the real project is never changed"

def _presets():
    cfg = configparser.ConfigParser(strict=False, interpolation=None)
    cfg.read(os.path.join(ROOT, "export_presets.cfg"))
    for section in cfg.sections():
        if cfg.get(section, "platform", fallback="").strip('"') == "Android":
            return cfg, section
    return cfg, None


def test_android_preset():
    cfg, section = _presets()
    assert section is not None, "export_presets.cfg has an Android preset"
    assert cfg.get(section, "name").strip('"') == "Android"
    assert "*.json" in cfg.get(section, "include_filter"), "raw JSON content must be exported"
    excluded = cfg.get(section, "exclude_filter")
    assert "tests/*" in excluded and "tools/*" in excluded
    options = cfg[section + ".options"]
    assert options.get("architectures/arm64-v8a") == "true"
    assert options.get("gradle_build/use_gradle_build") == "false"
    assert options.get("permissions/internet", "false") == "false", "the game is offline"


def test_project_settings_for_android():
    text = open(os.path.join(ROOT, "project.godot")).read()
    assert "textures/vram_compression/import_etc2_astc=true" in text, "Android export needs ETC2/ASTC"
    assert "config/quit_on_go_back=false" in text, "the back gesture goes to TouchInput, not quit"
    assert "window/handheld/orientation=4" in text, "landscape on phones and tablets"


def test_build_script_is_executable_shell():
    path = os.path.join(ROOT, "tools", "android", "build_apk.sh")
    assert os.access(path, os.X_OK)
    assert subprocess.run(["bash", "-n", path]).returncode == 0

def test_phone_music_is_mono_and_smaller(tmp_path):
    """stage_project.shrink_music re-encodes assets/music for phones (mono, PHONE_MUSIC_KBPS)."""
    import shutil, subprocess
    if shutil.which("ffmpeg") is None:
        import pytest
        pytest.skip("ffmpeg is not installed")
    src = os.path.join(ROOT, "assets", "music", "core", "battle_normal_a.ogg")
    music = tmp_path / "assets" / "music" / "core"
    music.mkdir(parents=True)
    shutil.copy(src, str(music / "battle_normal_a.ogg"))
    n, before, after = stage_project.shrink_music(str(tmp_path))
    assert n == 1 and after < before * 0.6, (before, after)
    out = subprocess.run(["ffprobe", "-v", "error", "-show_entries", "stream=channels,codec_name", "-of", "csv=p=0",
                          str(music / "battle_normal_a.ogg")], capture_output=True, text=True).stdout.strip()
    assert out == "vorbis,1", out
    assert not list(music.glob("*.phone.ogg"))
