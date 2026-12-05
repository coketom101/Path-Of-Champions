extends RefCounted
# Music tracks and which one plays where. No UI and no audio playback (src/ui/music_player.gd plays them),
# so the rules are tested headless.
#
# Tracks are content (kind "music", content/base/music.json and pack music.json files). Each track has a file,
# credits (name, author, license, source_url), and where it can play:
#   "slots": pools the track joins (Vocab.MUSIC_SLOTS: menu, map, battle, boss, final_boss, victory, defeat, shop, healer)
#   "regions": adventure regions whose map plays it (matched to the adventure's "region", ignoring case)
#   "adventures": adventure ids whose map plays it
#   "region_slots": where a regional track plays in its region: "map" (the default) and/or "battle". A region's
#       battle tracks take every other normal battle there (bosses keep the boss pools); outside an adventure the
#       battle's region is the enemy champion's (main._battle_region), so Worlds Beyond sets get their own music.
#   "loop" (default true; stingers set false), "loop_offset" (seconds: an intro plays once, the loop restarts there),
#   "volume_db" (a per-track adjustment).
# Adventures choose their own music with "music": {"<slot>": track id or list, "region": "<region tag>"};
# an encounter or a map node can set "music" to a track id or a slot name ("boss").
# Base tracks live in res://assets/music (imported by Godot, so they are exported with the game);
# pack tracks are .ogg files in the pack folder (CardDB.music_files).
const Vocab = preload("res://src/content/vocabulary.gd")
const BASE_ROOT = "res://assets/music"
const ONE_SHOT = ["victory", "defeat"]

var db
var _cursor = {}   # pool key -> how many picks so far (pools rotate, so each visit plays the next track)

func _init(card_db):
	db = card_db

func has_music():
	return not db.music.is_empty()

func track(id) -> Dictionary:
	return db.music.get(id, {})

# Track ids in a slot's pool, in load order (base first, then packs).
func pool(slot) -> Array:
	var out = []
	for id in db.music:
		if db.music[id].get("slots", []).has(slot):
			out.append(id)
	return out

# Regional tracks for an adventure: the ones that name it, else the ones for its region tag. `use` is "map" or
# "battle" (a track's region_slots, default ["map"]).
func regional(adv, tag = "", use = "map") -> Array:
	var out = []
	var aid = adv.get("id", "")
	for id in db.music:
		if aid != "" and db.music[id].get("adventures", []).has(aid) and region_uses(id).has(use):
			out.append(id)
	if not out.is_empty():
		return out
	if tag == "":
		tag = str(adv.get("region", ""))
	tag = tag.strip_edges().to_lower()
	if tag == "":
		return out
	for id in db.music:
		if not region_uses(id).has(use):
			continue
		for r in db.music[id].get("regions", []):
			if str(r).strip_edges().to_lower() == tag:
				out.append(id)
				break
	return out

# Where a regional track plays in its region ("map", "battle").
func region_uses(id) -> Array:
	var uses = track(id).get("region_slots", ["map"])
	return uses if typeof(uses) == TYPE_ARRAY else ["map"]

# The next track of a list. Each call moves on, so call it once per visit.
func pick(ids, key) -> String:
	var known = ids.filter(func(id): return db.music.has(id))
	if known.is_empty():
		return ""
	var n = int(_cursor.get(key, 0))
	_cursor[key] = n + 1
	return known[n % known.size()]

# Which slot a map node's battle uses: a boss at the end of the map (or any boss in a Nightmare) is the final boss.
static func battle_slot(adv, node) -> String:
	if node == null or typeof(node) != TYPE_DICTIONARY:
		return "battle"
	if node.get("type", "") != "boss":
		return "battle"
	if adv.get("nightmare", false) or node.get("next", []).is_empty():
		return "final_boss"
	return "boss"

# The track for a moment of play. ctx: {"slot", "adventure" (dict), "node" (dict), "encounter" (dict),
# "region" (the battle's region when there is no adventure)}.
# Order: the node's or encounter's own music, then the adventure's choice for the slot, then the regional music
# (map: always; normal battles: every other one), then the slot's pool. Returns "" when nothing fits.
func track_for(ctx) -> String:
	var slot = str(ctx.get("slot", "menu"))
	for key in ["node", "encounter"]:
		var src = ctx.get(key)
		if typeof(src) == TYPE_DICTIONARY and src.has("music"):
			var m = str(src["music"])
			if db.music.has(m):
				return m
			if Vocab.MUSIC_SLOTS.has(m):
				slot = m
	var adv = ctx.get("adventure")
	if typeof(adv) != TYPE_DICTIONARY:
		adv = {}
	var am = adv.get("music", {})
	if typeof(am) != TYPE_DICTIONARY:
		am = {}
	var aid = str(adv.get("id", ""))
	if am.has(slot):
		var ids = am[slot] if typeof(am[slot]) == TYPE_ARRAY else [am[slot]]
		var hit = pick(ids, "adv|%s|%s" % [aid, slot])
		if hit != "":
			return hit
	if slot == "map" and not adv.is_empty():
		var hit = pick(regional(adv, str(am.get("region", ""))), "region|" + aid)
		if hit != "":
			return hit
	if slot == "battle":
		var tag = str(am.get("region", ""))
		if tag == "" and str(adv.get("region", "")) == "":
			tag = str(ctx.get("region", ""))
		var local = regional(adv, tag, "battle")
		if not local.is_empty():
			var key = "region_battle|%s|%s" % [aid, tag]
			var n = int(_cursor.get(key + "|turn", 0))
			_cursor[key + "|turn"] = n + 1
			if n % 2 == 0:
				var hit = pick(local, key)
				if hit != "":
					return hit
	return pick(pool(slot), slot)

func loops(id) -> bool:
	return bool(track(id).get("loop", true))

# Where a track's file is: a pack track's resolved file, else the base music folder.
func file_of(id) -> String:
	if db.music_files.has(id):
		return db.music_files[id]
	var f = str(track(id).get("file", ""))
	return "" if f == "" else "%s/%s" % [BASE_ROOT, f]

# The playable stream (Ogg Vorbis) with its loop settings, or null when the file can't be read.
func stream(id) -> Variant:
	var path = file_of(id)
	if path == "":
		return null
	var s = null
	if path.begins_with("res://") and ResourceLoader.exists(path):
		s = load(path)
	elif FileAccess.file_exists(path):
		s = AudioStreamOggVorbis.load_from_buffer(FileAccess.get_file_as_bytes(path))
	if s == null:
		return null
	if s is AudioStreamOggVorbis:
		s.loop = loops(id)
		s.loop_offset = float(track(id).get("loop_offset", 0.0))
	return s

# Credits lines for every loaded track: [{name, author, license, source_url, used_for}], one per source (a track
# split into intro and loop is one piece), in load order.
func credits() -> Array:
	var out = []
	var seen = {}
	for id in db.music:
		var t = db.music[id]
		var key = "%s|%s" % [t.get("source_url", ""), t.get("name", "")]
		if seen.has(key):
			continue
		seen[key] = true
		var uses = t.get("slots", []).duplicate()
		for r in t.get("regions", []):
			uses.append(str(r))
		out.append({"id": id, "name": t.get("name", id), "author": t.get("author", ""), "license": t.get("license", ""),
			"source_url": t.get("source_url", ""), "used_for": uses})
	return out
