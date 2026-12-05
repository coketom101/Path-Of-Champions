"""Draws the Realmsworn logo (chosen by Thomas 2026-12-05: direction B, "Realm Card") and exports every size the
game and the Microsoft Store need. Everything is drawn here in SVG; the only outside piece is the Cinzel font
(SIL Open Font License, assets/fonts/Cinzel.ttf). No AI art, no stock art.

The emblem: a tilted gold-framed card over a second card, an R monogram under an arc of nine linked stars
(the nine realms as a constellation, a nod to the star powers). The wordmark: REALMSWORN in Cinzel Black
with a large R and N.

Rendering uses the Chromium that Playwright ships (tools/art/logo/render.js), then Pillow for the .ico.

Usage:
  python tools/art/logo/make_logo.py                 # game icons + menu wordmark (assets/)
  python tools/art/logo/make_logo.py --store <dir>   # also Microsoft Store artwork into <dir>
"""
import argparse
import json
import math
import os
import random
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
FONT = ROOT / "assets/fonts/Cinzel.ttf"
HERE = Path(__file__).resolve().parent
TAGLINE = "ROGUELIKE CARD ADVENTURES"

DEFS = """
<defs>
 <linearGradient id="gold" x1="0" y1="0" x2="0" y2="1">
  <stop offset="0" stop-color="#fff4cf"/><stop offset="0.38" stop-color="#f0c56a"/>
  <stop offset="0.62" stop-color="#b37a26"/><stop offset="1" stop-color="#f6d58a"/>
 </linearGradient>
 <linearGradient id="goldEdge" x1="0" y1="0" x2="1" y2="1">
  <stop offset="0" stop-color="#fff0bf"/><stop offset="0.3" stop-color="#e2b04f"/><stop offset="0.55" stop-color="#94601a"/>
  <stop offset="0.8" stop-color="#f3cf7e"/><stop offset="1" stop-color="#a26c20"/>
 </linearGradient>
 <linearGradient id="goldH" x1="0" y1="0" x2="1" y2="0">
  <stop offset="0" stop-color="#d9a44a" stop-opacity="0"/><stop offset="0.5" stop-color="#ffe9a8"/><stop offset="1" stop-color="#d9a44a" stop-opacity="0"/>
 </linearGradient>
 <radialGradient id="ember" cx="0.5" cy="0.62" r="0.75">
  <stop offset="0" stop-color="#6a2446"/><stop offset="0.45" stop-color="#2a1442"/><stop offset="1" stop-color="#0b0718"/>
 </radialGradient>
 <radialGradient id="backCard" cx="0.5" cy="0.4" r="0.8">
  <stop offset="0" stop-color="#26346e"/><stop offset="1" stop-color="#0b1030"/>
 </radialGradient>
 <radialGradient id="glow" cx="0.5" cy="0.5" r="0.5">
  <stop offset="0" stop-color="#fff6d8" stop-opacity="0.95"/><stop offset="0.25" stop-color="#ffd77a" stop-opacity="0.55"/>
  <stop offset="1" stop-color="#ffb640" stop-opacity="0"/>
 </radialGradient>
 <radialGradient id="halo" cx="0.5" cy="0.5" r="0.5">
  <stop offset="0" stop-color="#ffcf7a" stop-opacity="0.35"/><stop offset="1" stop-color="#ff9a5a" stop-opacity="0"/>
 </radialGradient>
 <radialGradient id="sky" cx="0.5" cy="0.38" r="0.8">
  <stop offset="0" stop-color="#3a1d52"/><stop offset="0.45" stop-color="#170f33"/><stop offset="1" stop-color="#05040d"/>
 </radialGradient>
 <radialGradient id="nebA" cx="0.5" cy="0.5" r="0.5">
  <stop offset="0" stop-color="#b0406e" stop-opacity="0.35"/><stop offset="1" stop-color="#b0406e" stop-opacity="0"/>
 </radialGradient>
 <radialGradient id="nebB" cx="0.5" cy="0.5" r="0.5">
  <stop offset="0" stop-color="#3f58c8" stop-opacity="0.35"/><stop offset="1" stop-color="#3f58c8" stop-opacity="0"/>
 </radialGradient>
 <filter id="shadow" x="-20%" y="-20%" width="140%" height="140%">
  <feDropShadow dx="0" dy="6" stdDeviation="7" flood-color="#000" flood-opacity="0.65"/>
 </filter>
</defs>
"""


def sparkle(cx, cy, r, w=0.2):
	"""Four-point star with curved sides."""
	k = r * w
	return ("M{cx:.1f},{t:.1f} Q{a:.1f},{b:.1f} {rr:.1f},{cy:.1f} Q{a:.1f},{d:.1f} {cx:.1f},{bt:.1f} "
		"Q{c:.1f},{d:.1f} {l:.1f},{cy:.1f} Q{c:.1f},{b:.1f} {cx:.1f},{t:.1f}Z").format(
		cx=cx, cy=cy, t=cy - r, bt=cy + r, rr=cx + r, l=cx - r, a=cx + k, c=cx - k, b=cy - k, d=cy + k)


def star(cx, cy, n, ro, ri, rot=-90):
	pts = []
	for i in range(n * 2):
		r = ro if i % 2 == 0 else ri
		a = math.radians(rot + i * 180.0 / n)
		pts.append("%.2f,%.2f" % (cx + r * math.cos(a), cy + r * math.sin(a)))
	return "M" + " L".join(pts) + "Z"


def dust(cx, cy, rx, ry, n, seed, col="#ffe6c4", big=2.0):
	rnd = random.Random(seed)
	out = []
	for _ in range(n):
		a = rnd.random() * math.tau
		d = math.sqrt(rnd.random())
		out.append('<circle cx="%.1f" cy="%.1f" r="%.2f" fill="%s" opacity="%.2f"/>' % (
			cx + d * rx * math.cos(a), cy + d * ry * math.sin(a), rnd.uniform(0.5, big), col, rnd.uniform(0.25, 0.9)))
	return "\n".join(out)


def emblem(small=False):
	"""The Realm Card on a 512 x 512 canvas. small=True is the simpler drawing for 16-48 px icons."""
	g = []
	tilt = 7
	if not small:
		g.append('<circle cx="256" cy="262" r="230" fill="url(#halo)"/>')
	g.append('<g filter="url(#shadow)">')
	# Back card (navy), tilted the other way.
	bw = 8 if small else 6
	g.append('<g transform="rotate(-10 256 270)"><rect x="134" y="88" width="248" height="350" rx="22" '
		'fill="url(#backCard)" stroke="url(#goldEdge)" stroke-width="%d"/></g>' % bw)
	# Front card.
	g.append('<g transform="rotate(%d 256 270)">' % tilt)
	g.append('<rect x="124" y="80" width="264" height="368" rx="26" fill="url(#goldEdge)" stroke="#2a1806" stroke-width="4"/>')
	g.append('<rect x="140" y="96" width="232" height="336" rx="17" fill="url(#ember)" stroke="#3a2208" stroke-width="2"/>')
	g.append('</g></g>')
	g.append('<g transform="rotate(%d 256 270)">' % tilt)
	if not small:
		g.append('<clipPath id="cardFace"><rect x="140" y="96" width="232" height="336" rx="17"/></clipPath>')
		g.append('<g clip-path="url(#cardFace)">%s</g>' % dust(256, 264, 130, 180, 80, 11))
		# Inner frame with corner diamonds.
		g.append('<rect x="152" y="108" width="208" height="312" rx="11" fill="none" stroke="#d8b061" '
			'stroke-opacity="0.55" stroke-width="2"/>')
		for (x, y) in ((152, 108), (360, 108), (152, 420), (360, 420)):
			g.append('<path d="%s" fill="url(#gold)" stroke="#2a1806" stroke-width="1.2"/>' % star(x, y, 4, 9, 3.5))
	# Arc of nine linked stars: the nine realms as a constellation.
	pts = []
	n = 9 if not small else 5
	for i in range(n):
		a = math.radians(200 + i * 140.0 / (n - 1))
		pts.append((256 + 92 * math.cos(a), 252 + 92 * math.sin(a)))
	if not small:
		d = "M" + " L".join("%.1f,%.1f" % p for p in pts)
		g.append('<path d="%s" fill="none" stroke="#f2cf80" stroke-opacity="0.55" stroke-width="1.6"/>' % d)
	mid = n // 2
	for i, (x, y) in enumerate(pts):
		if small:
			s = 22 if i == mid else 15
		else:
			s = 17 if i == mid else (9 if i in (0, n - 1) else (13 if abs(i - mid) == 1 else 11))
		g.append('<circle cx="%.1f" cy="%.1f" r="%.1f" fill="url(#glow)"/>' % (x, y, s * 1.9))
		g.append('<path d="%s" fill="url(#gold)" stroke="#5a3a0c" stroke-width="%s"/>' % (
			sparkle(x, y, s, 0.22), "1.2" if small else "0.8"))
	# The R monogram.
	size, y = (230, 372) if small else (196, 356)
	sw = 8 if small else 5
	g.append('<text x="256" y="%d" text-anchor="middle" font-family="Cinzel" font-weight="900" font-size="%d" '
		'fill="url(#gold)" stroke="#2a1806" stroke-width="%d" paint-order="stroke">R</text>' % (y, size, sw))
	if not small:
		g.append('<path d="M176,392 L336,392" stroke="url(#goldH)" stroke-width="3"/>')
		g.append('<circle cx="256" cy="392" r="16" fill="url(#glow)"/>')
		g.append('<path d="%s" fill="#ffe1a0" stroke="#2a1806" stroke-width="1.5"/>' % star(256, 392, 4, 12, 4.5))
	g.append('</g>')
	return "\n".join(g)


def emblem_mono():
	"""Shape-only emblem for Android's themed (monochrome) icon: Android tints it, so only alpha matters."""
	g = ['<g transform="rotate(7 256 270)">']
	g.append('<rect x="132" y="88" width="248" height="352" rx="24" fill="none" stroke="#fff" stroke-width="16"/>')
	for i in range(5):
		a = math.radians(200 + i * 35.0)
		g.append('<path d="%s" fill="#fff"/>' % sparkle(256 + 92 * math.cos(a), 252 + 92 * math.sin(a), 22 if i == 2 else 15, 0.22))
	g.append('<text x="256" y="372" text-anchor="middle" font-family="Cinzel" font-weight="900" font-size="230" fill="#fff">R</text>')
	g.append('</g>')
	return "\n".join(g)


def wordmark(cx, base_y, scale=1.0, tag=True, tag_col="#d9a7b8"):
	"""REALMSWORN with a large R and N; about 1470 x 300 units at scale 1."""
	g = ['<g transform="translate(%g,%g) scale(%g)">' % (cx, base_y, scale)]
	g.append('<text x="0" y="0" text-anchor="middle" font-family="Cinzel" font-weight="900" letter-spacing="6" '
		'fill="url(#gold)" stroke="#2a1806" stroke-width="7" paint-order="stroke" filter="url(#shadow)">'
		'<tspan font-size="230">R</tspan><tspan font-size="160">EALMSWOR</tspan><tspan font-size="230">N</tspan></text>')
	g.append('<path d="M-470,38 L470,38" stroke="url(#goldH)" stroke-width="3"/>')
	g.append('<path d="%s" fill="url(#gold)" stroke="#2a1806" stroke-width="1.5"/>' % sparkle(0, 38, 18, 0.22))
	if tag:
		g.append('<text x="0" y="104" text-anchor="middle" font-family="Cinzel" font-weight="700" font-size="40" '
			'letter-spacing="18" fill="%s">%s</text>' % (tag_col, TAGLINE))
	g.append('</g>')
	return "\n".join(g)


def sky(w, h, seed=5):
	"""Dark starry backdrop for Store artwork."""
	g = ['<rect width="%d" height="%d" fill="url(#sky)"/>' % (w, h)]
	g.append('<ellipse cx="%g" cy="%g" rx="%g" ry="%g" fill="url(#nebA)"/>' % (w * 0.3, h * 0.3, w * 0.55, h * 0.3))
	g.append('<ellipse cx="%g" cy="%g" rx="%g" ry="%g" fill="url(#nebB)"/>' % (w * 0.75, h * 0.62, w * 0.5, h * 0.32))
	g.append(dust(w / 2, h / 2, w * 0.75, h * 0.75, int(w * h / 5000), seed, "#e9e4ff", 2.4))
	# A faint far constellation in each upper corner.
	rnd = random.Random(seed + 1)
	for (ox, oy) in ((w * 0.12, h * 0.14), (w * 0.84, h * 0.2)):
		pts = [(ox + rnd.uniform(-w * 0.08, w * 0.08), oy + rnd.uniform(-h * 0.06, h * 0.06)) for _ in range(5)]
		pts.sort()
		g.append('<path d="M%s" fill="none" stroke="#cdb8ff" stroke-opacity="0.18" stroke-width="%g"/>' % (
			" L".join("%.1f,%.1f" % p for p in pts), max(1.0, w / 900)))
		for (x, y) in pts:
			g.append('<path d="%s" fill="#f3e6ff" opacity="0.55"/>' % sparkle(x, y, w / 160, 0.2))
	g.append('<rect width="%d" height="%d" fill="url(#vignette)"/>' % (w, h))
	return "\n".join(g)


VIGNETTE = ('<defs><radialGradient id="vignette" cx="0.5" cy="0.5" r="0.75"><stop offset="0.6" stop-color="#000" '
	'stop-opacity="0"/><stop offset="1" stop-color="#000" stop-opacity="0.6"/></radialGradient></defs>')


def svg(w, h, body, vw=None, vh=None, font_url=None):
	vw, vh = vw or w, vh or h
	font = font_url or FONT.as_uri()
	return ('<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="0 0 %d %d">'
		'<style>@font-face{font-family:"Cinzel";src:url("%s");font-weight:400 900;}</style>%s%s%s</svg>') % (
		w, h, vw, vh, font, DEFS, VIGNETTE, body)


def emblem_svg(px, small=False, pad=0.0, bg=None, mono=False):
	"""Emblem scaled into a px square; pad is the empty share of each side (for Android safe zones)."""
	inner = 512 * (1 + 2 * pad)
	off = 512 * pad
	body = ""
	if bg:
		body += '<rect x="%g" y="%g" width="%g" height="%g" fill="%s"/>' % (-off, -off, inner, inner, bg)
	body += emblem_mono() if mono else emblem(small)
	return svg(px, px, '<g transform="translate(%g,%g)">%s</g>' % (off, off, body), inner, inner)


def wordmark_svg(w=1560, h=300):
	return svg(w, h, wordmark(w / 2, 206, 1.0, tag=False))


def box_art_svg(px):
	body = sky(1080, 1080) + '<g transform="translate(233,40) scale(1.2)">%s</g>' % emblem() + wordmark(540, 875, 0.66)
	return svg(px, px, body, 1080, 1080)


def poster_svg(w):
	h = w * 3 // 2
	body = sky(720, 1080, 9) + '<g transform="translate(66,150) scale(1.15)">%s</g>' % emblem() + wordmark(360, 880, 0.45)
	return svg(w, h, body, 720, 1080)


def store_logo_svg(px):
	body = '<rect width="512" height="512" rx="0" fill="#0d0a1c"/>' + sky(512, 512, 3) + \
		'<g transform="translate(36,34) scale(0.86)">%s</g>' % emblem()
	return svg(px, px, body, 512, 512)


def render(jobs):
	"""jobs: list of (svg text, out png, transparent). One Chromium launch for all of them."""
	with tempfile.TemporaryDirectory() as tmp:
		listing = []
		for i, (text, out, transparent) in enumerate(jobs):
			p = Path(tmp) / ("job%03d.svg" % i)
			p.write_text(text, encoding="utf-8")
			Path(out).parent.mkdir(parents=True, exist_ok=True)
			listing.append({"svg": str(p), "png": str(Path(out).resolve()), "transparent": transparent})
		jl = Path(tmp) / "jobs.json"
		jl.write_text(json.dumps(listing))
		subprocess.run(["node", str(HERE / "render.js"), str(jl)], check=True)


def game_jobs(tmp):
	a = ROOT / "assets"
	jobs = [
		(emblem_svg(256), a / "icon.png", True),
		(emblem_svg(512), a / "logo/emblem_512.png", True),
		(emblem_svg(128, small=True), a / "logo/emblem_small_128.png", True),
		(wordmark_svg(), a / "logo/wordmark.png", True),
		# Android launcher: legacy icon, adaptive layers (foreground inside the 66% safe zone) and monochrome.
		(emblem_svg(192), a / "logo/android/main_192.png", True),
		(emblem_svg(432, pad=0.27), a / "logo/android/adaptive_fg_432.png", True),
		(svg(432, 432, sky(432, 432, 4)), a / "logo/android/adaptive_bg_432.png", False),
		(emblem_svg(432, pad=0.27, mono=True), a / "logo/android/adaptive_mono_432.png", True),
	]
	for s in (16, 24, 32, 48, 64, 128, 256):
		jobs.append((emblem_svg(s, small=s <= 48), Path(tmp) / ("ico_%d.png" % s), True))
	return jobs


def finish_game(tmp):
	from PIL import Image
	a = ROOT / "assets"
	sizes = (16, 24, 32, 48, 64, 128, 256)
	imgs = [Image.open(Path(tmp) / ("ico_%d.png" % s)).convert("RGBA") for s in sizes]
	imgs[-1].save(a / "icon.ico", format="ICO", sizes=[(s, s) for s in sizes], append_images=imgs[:-1])


def store_jobs(out):
	out = Path(out)
	return [
		(box_art_svg(1080), out / "box_art_1080x1080.png", False),
		(box_art_svg(2160), out / "box_art_2160x2160.png", False),
		(poster_svg(720), out / "poster_720x1080.png", False),
		(poster_svg(1440), out / "poster_1440x2160.png", False),
		(store_logo_svg(300), out / "store_logo_300x300.png", False),
		(emblem_svg(300), out / "store_logo_300x300_transparent.png", True),
		(emblem_svg(1024), out / "emblem_1024.png", True),
		(svg(3100, 600, wordmark(1550, 412, 2.0, tag=False), 3100, 600), out / "wordmark_3100x600.png", True),
		(svg(3100, 800, wordmark(1550, 412, 2.0, tag=True), 3100, 800), out / "wordmark_tagline_3100x800.png", True),
	]


def write_sources(out):
	"""Editable SVG sources that point at the font by relative path (tools/art/logo/source/*.svg; kept out of
	assets/ so Godot does not import them)."""
	out = Path(out)
	out.mkdir(parents=True, exist_ok=True)
	rel = "../../../../assets/fonts/Cinzel.ttf"
	(out / "emblem.svg").write_text(svg(512, 512, emblem(), font_url=rel), encoding="utf-8")
	(out / "wordmark.svg").write_text(svg(1560, 300, wordmark(780, 206, 1.0, tag=False), font_url=rel), encoding="utf-8")


def main():
	ap = argparse.ArgumentParser()
	ap.add_argument("--store", help="also write Microsoft Store artwork into this folder")
	ap.add_argument("--no-game", action="store_true", help="skip the game's icons")
	args = ap.parse_args()
	with tempfile.TemporaryDirectory() as tmp:
		jobs = [] if args.no_game else game_jobs(tmp)
		if args.store:
			jobs += store_jobs(args.store)
		render(jobs)
		if not args.no_game:
			finish_game(tmp)
			write_sources(HERE / "source")
	print("rendered %d pictures" % len(jobs))


if __name__ == "__main__":
	main()
