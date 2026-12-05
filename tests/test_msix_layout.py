"""Microsoft Store (MSIX) layout: tools/windows/msix/make_msix_layout.py (packing itself runs on Windows CI)."""
import importlib.util
import json
import pathlib
import xml.etree.ElementTree as ET

import pytest

ROOT = pathlib.Path(__file__).resolve().parent.parent
spec = importlib.util.spec_from_file_location("make_msix_layout", ROOT / "tools/windows/msix/make_msix_layout.py")
msix = importlib.util.module_from_spec(spec)
spec.loader.exec_module(msix)
NS = {"m": "http://schemas.microsoft.com/appx/manifest/foundation/windows10",
	"uap": "http://schemas.microsoft.com/appx/manifest/uap/windows10",
	"uap3": "http://schemas.microsoft.com/appx/manifest/uap/windows10/3",
	"desktop": "http://schemas.microsoft.com/appx/manifest/desktop/windows10"}


def test_versions_follow_store_rules():
	assert msix.msix_version("0.34") == "1.34.0.0"
	assert msix.msix_version("0.26.1") == "1.26.1.0"
	assert msix.msix_version("1.0") == "2.0.0.0"
	# Always higher than the last one, first part never 0, last part always 0.
	assert tuple(map(int, msix.msix_version("0.35").split("."))) > tuple(map(int, msix.msix_version("0.34.9").split(".")))
	for bad in ("", "x", "1.2.3.4", "0.70000"):
		with pytest.raises(ValueError):
			msix.msix_version(bad)
	assert msix.msix_version(msix.game_version()).endswith(".0")


def _game(tmp_path, name="game"):
	game = tmp_path / name
	(game / "art" / "cards").mkdir(parents=True)
	(game / "Realmsworn.exe").write_bytes(b"MZ")
	(game / "Realmsworn.console.exe").write_bytes(b"MZ")
	(game / "Realmsworn.pck").write_bytes(b"GDPC")
	(game / "art" / "cards" / "a.jpg").write_bytes(b"jpg")
	return game


def test_layout_with_test_identity(tmp_path):
	pytest.importorskip("PIL")
	from PIL import Image
	ident = tmp_path / "id.json"
	ident.write_text(json.dumps({"identity_name": "", "publisher": "", "publisher_display_name": "",
		"display_name": "Realmsworn", "description": "Cards & <dragons>"}))
	info = msix.make_layout(_game(tmp_path), tmp_path / "layout", ident, "0.34")
	assert info == {"version": "1.34.0.0", "executable": "Realmsworn.exe", "identity": "Realmsworn.Test",
		"publisher": "CN=RealmswornTest", "test": True}
	layout = tmp_path / "layout"
	assert (layout / "Realmsworn.pck").exists() and (layout / "art" / "cards" / "a.jpg").exists()
	root = ET.parse(layout / "AppxManifest.xml").getroot()
	identity = root.find("m:Identity", NS)
	assert identity.get("Version") == "1.34.0.0" and identity.get("ProcessorArchitecture") == "x64"
	app = root.find("m:Applications/m:Application", NS)
	assert app.get("Executable") == "Realmsworn.exe" and app.get("EntryPoint") == "Windows.FullTrustApplication"
	visual = app.find("uap:VisualElements", NS)
	assert visual.get("Description") == "Cards & <dragons>"
	alias = app.find("m:Extensions/uap3:Extension/uap3:AppExecutionAlias/desktop:ExecutionAlias", NS)
	assert alias.get("Alias") == "Realmsworn.exe"
	# Every logo the manifest names exists at its size.
	text = (layout / "AppxManifest.xml").read_text()
	for name, size in msix.LOGOS.items():
		assert "Assets\\%s.png" % name in text
		assert Image.open(layout / "Assets" / ("%s.png" % name)).size == size


def test_store_identity_used_when_filled(tmp_path):
	pytest.importorskip("PIL")
	ident = tmp_path / "id.json"
	ident.write_text(json.dumps({"identity_name": "12345Thomas.Realmsworn", "publisher": "CN=ABCD-1234",
		"publisher_display_name": "Thomas", "display_name": "Realmsworn"}))
	info = msix.make_layout(_game(tmp_path), tmp_path / "layout", ident, "0.35")
	assert info["identity"] == "12345Thomas.Realmsworn" and info["publisher"] == "CN=ABCD-1234" and not info["test"]
	assert msix.make_layout(_game(tmp_path, "g2"), tmp_path / "l2", ident, "0.35", test=True)["test"]
	ident.write_text(json.dumps({"identity_name": "a", "publisher": "ABCD", "publisher_display_name": "b"}))
	with pytest.raises(ValueError):
		msix.make_layout(_game(tmp_path, "g3"), tmp_path / "l3", ident, "0.35")


def test_checked_in_identity_file_is_valid():
	data = json.loads((ROOT / "tools/windows/msix/store_identity.json").read_text())
	for key in ("identity_name", "publisher", "publisher_display_name", "display_name"):
		assert key in data
	if data["publisher"]:
		assert data["publisher"].startswith("CN=")


def test_one_game_exe_required(tmp_path):
	game = _game(tmp_path)
	(game / "Other.exe").write_bytes(b"MZ")
	with pytest.raises(ValueError):
		msix.find_executable(game)
