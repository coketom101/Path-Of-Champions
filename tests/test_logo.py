"""The logo drawing (tools/art/logo/make_logo.py) makes well-formed SVG and the files the game ships exist."""
import importlib.util
import xml.etree.ElementTree as ET
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def _logo():
	spec = importlib.util.spec_from_file_location("make_logo", ROOT / "tools/art/logo/make_logo.py")
	mod = importlib.util.module_from_spec(spec)
	spec.loader.exec_module(mod)
	return mod


def test_svgs_parse():
	m = _logo()
	for text in (m.emblem_svg(256), m.emblem_svg(32, small=True), m.emblem_svg(432, pad=0.27, mono=True),
			m.wordmark_svg(), m.box_art_svg(1080), m.poster_svg(720), m.store_logo_svg(300)):
		root = ET.fromstring(text)
		assert root.tag.endswith("svg")


def test_game_files_exist():
	from PIL import Image
	sizes = {"assets/icon.png": (256, 256), "assets/logo/emblem_512.png": (512, 512),
		"assets/logo/android/main_192.png": (192, 192), "assets/logo/android/adaptive_fg_432.png": (432, 432)}
	for path, size in sizes.items():
		assert Image.open(ROOT / path).size == size, path
	for src in ("emblem.svg", "wordmark.svg"):
		assert (ROOT / "tools/art/logo/source" / src).is_file()
