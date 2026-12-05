#!/usr/bin/env python3
"""Turns a built Windows game folder into an MSIX layout folder for the Microsoft Store.

    python tools/windows/msix/make_msix_layout.py <game folder> <layout folder> [--identity store_identity.json]
                                                   [--version 0.34] [--test]

Copies the game folder (the .exe, .pck and art/), writes AppxManifest.xml from AppxManifest.template.xml and the
tile logos (Assets/*.png, made from assets/icon.png). makeappx (Windows SDK) then packs the layout:
    makeappx pack /d <layout folder> /p Realmsworn.msix /o
tools/windows/msix/build_msix.ps1 does both on Windows.

Version: the Store wants four numbers, the first not 0 and the last 0, so game version a.b[.c] becomes
(a+1).b.c.0 (0.34 -> 1.34.0.0, 0.26.1 -> 1.26.1.0, 1.0 -> 2.0.0.0). It only ever goes up.
Identity: store_identity.json holds the values Partner Center shows under Product identity. While they are empty (or
with --test) the package gets the test identity Realmsworn.Test / CN=RealmswornTest, fine for an install check but
refused by the Store.
"""
import argparse
import json
import re
import shutil
import sys
from pathlib import Path
from xml.sax.saxutils import escape

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent.parent.parent
TEST_IDENTITY = {"identity_name": "Realmsworn.Test", "publisher": "CN=RealmswornTest",
	"publisher_display_name": "Realmsworn (test build)"}
# name: (width, height); the Store requires these three plus the wide tile we use for the start menu.
LOGOS = {"StoreLogo": (50, 50), "Square44x44Logo": (44, 44), "Square150x150Logo": (150, 150),
	"Wide310x150Logo": (310, 150)}


def msix_version(version):
	parts = [int(p) for p in str(version).strip().split(".")]
	if not parts or len(parts) > 3 or any(p < 0 for p in parts):
		raise ValueError("game version must be a.b or a.b.c, got %r" % version)
	parts += [0] * (3 - len(parts))
	parts[0] += 1
	if any(p > 65535 for p in parts):
		raise ValueError("version part over 65535: %r" % version)
	return "%d.%d.%d.0" % tuple(parts)


def game_version(root=ROOT):
	text = (Path(root) / "src/ui/main.gd").read_text(encoding="utf-8")
	m = re.search(r'^const VERSION = "([^"]+)"', text, re.M)
	if not m:
		raise ValueError("no VERSION in src/ui/main.gd")
	return m.group(1)


def find_executable(game_dir):
	exes = sorted(p.name for p in Path(game_dir).glob("*.exe") if not p.name.lower().endswith(".console.exe"))
	if len(exes) != 1:
		raise ValueError("expected one game .exe in %s, found %s" % (game_dir, exes))
	return exes[0]


def load_identity(path, test=False):
	data = json.loads(Path(path).read_text(encoding="utf-8"))
	ident = {k: str(data.get(k, "")).strip() for k in ("identity_name", "publisher", "publisher_display_name")}
	is_test = test or not all(ident.values())
	if is_test:
		ident = dict(TEST_IDENTITY)
	elif not ident["publisher"].startswith("CN="):
		raise ValueError("publisher must be the full 'CN=...' value from Partner Center")
	ident["display_name"] = str(data.get("display_name", "Realmsworn")).strip() or "Realmsworn"
	ident["description"] = str(data.get("description", "")).strip() or ident["display_name"]
	ident["background_color"] = str(data.get("background_color", "transparent")).strip() or "transparent"
	ident["test"] = is_test
	return ident


def manifest_text(ident, version, executable):
	alias = Path(executable).stem + ".exe"
	values = {"IDENTITY_NAME": ident["identity_name"], "PUBLISHER": ident["publisher"],
		"PUBLISHER_DISPLAY_NAME": ident["publisher_display_name"], "DISPLAY_NAME": ident["display_name"],
		"DESCRIPTION": ident["description"], "BACKGROUND": ident["background_color"], "VERSION": version,
		"EXECUTABLE": executable, "ALIAS": alias}
	text = (HERE / "AppxManifest.template.xml").read_text(encoding="utf-8")
	for key, value in values.items():
		text = text.replace("@%s@" % key, escape(value, {'"': "&quot;"}))
	left = re.findall(r"@[A-Z_]+@", text)
	if left:
		raise ValueError("unfilled manifest fields: %s" % left)
	return text


def write_logos(assets_dir, icon=ROOT / "assets/logo/emblem_512.png", small_icon=ROOT / "assets/logo/emblem_small_128.png"):
	"""Tile logos from the Realmsworn emblem (tools/art/logo/make_logo.py); the small tiles use its simpler drawing."""
	from PIL import Image
	assets_dir.mkdir(parents=True, exist_ok=True)
	if not Path(icon).is_file():
		icon = ROOT / "assets/icon.png"
	src = Image.open(icon).convert("RGBA")
	small = Image.open(small_icon).convert("RGBA") if Path(small_icon).is_file() else src
	for name, (w, h) in LOGOS.items():
		side = min(w, h)
		# Square tiles get a little margin (Windows draws them on a plate); the wide tile centres the icon.
		inner = side if name in ("StoreLogo", "Square44x44Logo") else int(side * 0.8)
		img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
		art = (small if inner <= 64 else src).resize((inner, inner), Image.LANCZOS)
		img.paste(art, ((w - inner) // 2, (h - inner) // 2), art)
		img.save(assets_dir / ("%s.png" % name))


def make_layout(game_dir, layout_dir, identity_path, version=None, test=False):
	game_dir, layout_dir = Path(game_dir), Path(layout_dir)
	if not game_dir.is_dir():
		raise ValueError("no game folder %s" % game_dir)
	executable = find_executable(game_dir)
	ident = load_identity(identity_path, test)
	ver = msix_version(version or game_version())
	if layout_dir.exists():
		shutil.rmtree(layout_dir)
	shutil.copytree(game_dir, layout_dir)
	(layout_dir / "AppxManifest.xml").write_text(manifest_text(ident, ver, executable), encoding="utf-8")
	write_logos(layout_dir / "Assets")
	return {"version": ver, "executable": executable, "identity": ident["identity_name"],
		"publisher": ident["publisher"], "test": ident["test"]}


def main(argv=None):
	ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
	ap.add_argument("game_dir")
	ap.add_argument("layout_dir")
	ap.add_argument("--identity", default=str(HERE / "store_identity.json"))
	ap.add_argument("--version", default=None, help="game version (default: VERSION in src/ui/main.gd)")
	ap.add_argument("--test", action="store_true", help="use the test identity even if the Store one is filled")
	args = ap.parse_args(argv)
	info = make_layout(args.game_dir, args.layout_dir, args.identity, args.version, args.test)
	print(json.dumps(info))
	if info["test"]:
		print("Test identity: install check only, the Store will refuse this package", file=sys.stderr)
	return 0


if __name__ == "__main__":
	sys.exit(main())
