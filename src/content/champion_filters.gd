extends RefCounted
# Search and filters for the champion roster (Champions screen): free-text search, region and playstyle.
# No UI here (tested in tests/suites/champion_search.gd); menu_screens._roster draws the controls.
#
# Playstyles: a champion entry may carry "playstyle" (one id or a list) to set its own. The base and bundled
# champions are listed in PLAYSTYLE_OF below; any other champion (a studio or pack champion without the field)
# gets one guessed from its champion card's keywords and text, so the filter never hides it completely.

const PLAYSTYLES = [
	["aggro", "Aggro", "Attacks early and often to race the enemy Nexus"],
	["control", "Control", "Freezes, stuns and removes enemies to slow them down"],
	["spells", "Spells", "Wins through casting and copying spells"],
	["swarm", "Swarm", "Fills the board with many allies"],
	["growth", "Growth", "One champion or unit grows huge"],
	["defence", "Defence", "Blocks, protects and heals"],
	["equipment", "Equipment", "Forges and equips gear"],
	["death", "Death and revival", "Gains from allies dying and brings them back"],
	["sacrifice", "Sacrifice", "Pays with your own allies or Nexus for power"],
	["engine", "Card engine", "Draws, creates, discards and builds landmarks"],
	["ramp", "Ramp", "Gains mana fast and plays big cards"],
	["alt_win", "Other ways to win", "Can win without bringing the Nexus to 0"],
]

const PLAYSTYLE_OF = {
	"base:champ_veyra": ["sacrifice", "growth"], "base:champ_orla": ["equipment"], "base:champ_kael": ["aggro", "growth"],
	"base:champ_ysolde": ["control"], "base:champ_tamsin": ["spells", "aggro"], "base:champ_corvin": ["death", "growth"],
	"base:champ_nerra": ["aggro"], "base:champ_kaito": ["growth", "defence"], "base:champ_varek": ["aggro", "growth"],
	"base:champ_gorm": ["swarm", "growth"], "base:champ_sorvane": ["swarm", "sacrifice"], "base:champ_specimen_v": ["growth", "death"],
	"base:champ_grask": ["sacrifice", "growth"], "base:champ_velzhar": ["control", "death"], "base:champ_hessa": ["equipment"],
	"base:champ_mirela": ["control", "engine"], "base:champ_lio": ["spells"], "base:champ_rhoswen": ["defence"],
	"base:champ_tova": ["swarm", "aggro"], "base:champ_skarn": ["engine"], "base:champ_oren": ["growth"],
	"base:champ_brisa": ["defence"], "base:champ_idris": ["alt_win", "control"], "base:champ_sefa": ["death"],
	"base:champ_hollis": ["engine"], "base:champ_vesna": ["engine"], "base:champ_caius": ["spells", "engine"],
	"base:champ_tibbet": ["swarm"], "base:champ_rosalind": ["swarm"], "base:champ_hesper": ["spells"],
	"base:champ_garrow": ["growth", "aggro"], "base:champ_ilse": ["engine", "growth"], "base:champ_kettu": ["ramp", "defence"],
	"base:champ_aldous": ["sacrifice", "engine"], "base:champ_mordaunt": ["control"], "base:champ_corra": ["engine"],
	"base:champ_liesl": ["engine"], "base:champ_maren": ["defence"], "base:champ_anselm": ["engine", "defence"],
	"base:champ_oswin": ["engine", "growth"],
	"astra_elight:champ_elight_aurelian": ["control", "defence"], "astra_rev:champ_rev_eternus": ["ramp", "alt_win"],
	"astra_torment:champ_torment_king": ["control"],
	"expansion1:champ_wynn": ["engine"], "expansion1:champ_twins": ["defence"], "expansion1:champ_orrin": ["engine"],
	"expansion1:champ_severine": ["growth", "sacrifice"], "expansion1:champ_nim": ["growth"], "expansion1:champ_sola": ["growth"],
	"expansion1:champ_dagny": ["aggro"], "expansion1:champ_quenna": ["control"], "expansion1:champ_juniper": ["engine"],
	"expansion1:champ_tansy": ["engine", "control"], "expansion1:champ_seren": ["aggro"], "expansion1:champ_brannoc": ["growth"],
	"expansion1:champ_oriel": ["control", "growth"], "expansion1:champ_dain": ["aggro"], "expansion1:champ_vessa": ["swarm"],
	"expansion1:champ_hallam": ["aggro", "swarm"], "expansion1:champ_ebba": ["swarm"],
}

# Words in a champion card's keywords or text that suggest a playstyle (for champions not listed above).
const GUESS_WORDS = {
	"control": ["frostbite", "stun", "freeze", "vulnerable", "silence"],
	"spells": ["spell"],
	"swarm": ["summon a", "allies", "rally"],
	"growth": ["grant me", "grows"],
	"defence": ["heal", "tough", "barrier", "block"],
	"equipment": ["forge", "equip"],
	"death": ["dies", "revive", "last breath"],
	"engine": ["draw", "create", "discard", "landmark"],
	"aggro": ["attack", "overwhelm", "quick attack", "elusive"],
}

static func label_of(style) -> String:
	for p in PLAYSTYLES:
		if p[0] == style:
			return p[1]
	return str(style)

# The champion's playstyles (ids from PLAYSTYLES).
static func playstyles(db, id) -> Array:
	var c = db.champions.get(id, {})
	var own = c.get("playstyle", null)
	if typeof(own) == TYPE_STRING and own != "":
		return [own]
	if typeof(own) == TYPE_ARRAY and not own.is_empty():
		return own.duplicate()
	if PLAYSTYLE_OF.has(id):
		return PLAYSTYLE_OF[id].duplicate()
	return guess(db, id)

static func guess(db, id) -> Array:
	var c = db.champions.get(id, {})
	var card = db.cards.get(c.get("card", ""), {})
	var text = (" ".join(PackedStringArray(card.get("keywords", []).map(func(k): return str(k).replace("_", " ")))) + " " +
		str(card.get("text", "")) + " " + str(c.get("description", ""))).to_lower()
	var out = []
	for style in GUESS_WORDS:
		for w in GUESS_WORDS[style]:
			if text.contains(w):
				out.append(style)
				break
	return out.slice(0, 2) if not out.is_empty() else ["growth"]

# Regions that champions in `ids` come from, sorted, each once.
static func regions(db, ids) -> Array:
	var out = []
	for id in ids:
		var r = str(db.champions.get(id, {}).get("region", ""))
		if r != "" and not out.has(r):
			out.append(r)
	out.sort()
	return out

# Playstyles used by champions in `ids`, in PLAYSTYLES order.
static func styles_in(db, ids) -> Array:
	var used = {}
	for id in ids:
		for s in playstyles(db, id):
			used[s] = true
	var out = []
	for p in PLAYSTYLES:
		if used.has(p[0]):
			out.append(p[0])
	return out

# Does a champion match a search? Matches its name, region, homeland, description, playstyle names and its
# champion card's name and text, case-insensitively; every word of the search must match somewhere.
static func matches_search(db, id, query) -> bool:
	var q = str(query).strip_edges().to_lower()
	if q == "":
		return true
	var c = db.champions.get(id, {})
	var card = db.cards.get(c.get("card", ""), {})
	var hay = [c.get("name", ""), c.get("region", ""), c.get("homeland", ""), c.get("description", ""),
		card.get("name", ""), card.get("text", "")]
	for s in playstyles(db, id):
		hay.append(label_of(s))
	var text = " ".join(PackedStringArray(hay.map(func(x): return str(x)))).to_lower()
	for word in q.split(" ", false):
		if not text.contains(word):
			return false
	return true

# The champions in `ids` (order kept) that match the search text, the region ("" = any) and the playstyle
# ("" = any).
static func filter(db, ids, query = "", region = "", style = "") -> Array:
	var out = []
	for id in ids:
		if not db.champions.has(id):
			continue
		if region != "" and str(db.champions[id].get("region", "")) != region:
			continue
		if style != "" and not playstyles(db, id).has(style):
			continue
		if not matches_search(db, id, query):
			continue
		out.append(id)
	return out
