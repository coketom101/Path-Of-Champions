extends RefCounted
# Deckbuilder rules (no UI, tested): which cards a deck may hold, adding and removing with the limits,
# the mana curve, and deck codes for sharing. Used by src/ui/deckbuilder_screen.gd.
# Limits follow the usual card-game shape: aim for 40 cards, up to 3 copies of a card, up to 6 champion cards.
# The content validator still accepts any deck of 10 to 60 cards, so a deck can be saved before it is finished.
const CardDB = preload("res://src/engine/card_db.gd")

const DECK_SIZE = 40
const MIN_CARDS = 10
const MAX_CARDS = 60
const MAX_COPIES = 3
const MAX_CHAMPIONS = 6
const CODE_PREFIX = "POCDECK1."
const MAX_CODE_LENGTH = 20000

var db
var deck = {"name": "New Deck", "cards": {}}

func _init(card_db, start = null):
	db = card_db
	if typeof(start) == TYPE_DICTIONARY:
		deck = start.duplicate(true)
		if typeof(deck.get("cards")) != TYPE_DICTIONARY:
			deck["cards"] = {}

# Cards a deck can hold: every loaded card except tokens (created cards and levelled champion forms).
func pool():
	var out = []
	for id in db.content_card_ids():
		if not db.cards[id].get("token", false):
			out.append(id)
	return out

func in_pool(id):
	return db.cards.has(id) and not str(id).contains(CardDB.ITEM_SEP) and not str(id).contains(CardDB.MOD_SEP) and not db.cards[id].get("token", false)

func copies(id):
	return int(deck["cards"].get(id, 0))

func size():
	var n = 0
	for id in deck["cards"]:
		n += int(deck["cards"][id])
	return n

func champion_count():
	var n = 0
	for id in deck["cards"]:
		if db.cards.get(id, {}).get("champion", false):
			n += int(deck["cards"][id])
	return n

# Why a card can't be added ("" when it can).
func why_not(id):
	if not in_pool(id):
		return "That card can't go in a deck."
	if copies(id) >= MAX_COPIES:
		return "Up to %d copies of a card." % MAX_COPIES
	if db.cards[id].get("champion", false) and champion_count() >= MAX_CHAMPIONS:
		return "Up to %d champion cards." % MAX_CHAMPIONS
	if size() >= MAX_CARDS:
		return "A deck holds at most %d cards." % MAX_CARDS
	return ""

func add(id):
	if why_not(id) != "":
		return false
	deck["cards"][id] = copies(id) + 1
	return true

func remove(id):
	if copies(id) <= 0:
		return false
	if copies(id) == 1:
		deck["cards"].erase(id)
	else:
		deck["cards"][id] = copies(id) - 1
	return true

# Cards in the deck as [{id, n}], cheapest first, then by name.
func rows():
	var out = []
	for id in deck["cards"]:
		out.append({"id": id, "n": int(deck["cards"][id])})
	out.sort_custom(func(a, b): return _key(a["id"]) < _key(b["id"]))
	return out

func _key(id):
	var c = db.cards.get(id, {})
	return "%d %03d %s" % [0 if c.get("champion", false) else 1, int(c.get("cost", 0)), str(c.get("name", id)).to_lower()]

# How many cards cost 0, 1, ... 6 and 7 or more.
func curve():
	var out = [0, 0, 0, 0, 0, 0, 0, 0]
	for id in deck["cards"]:
		out[min(7, int(db.cards.get(id, {}).get("cost", 0)))] += int(deck["cards"][id])
	return out

# The champion the deck is built around: the champion card with the most copies (ties: by name).
func main_champion():
	var best = ""
	for r in rows():
		if db.cards.get(r["id"], {}).get("champion", false) and (best == "" or r["n"] > copies(best)):
			best = r["id"]
	return best

# Things to fix before the deck is ready. A deck can be saved with only "soft" notes (not 40 cards yet).
func notes():
	var out = []
	var n = size()
	if n != DECK_SIZE:
		out.append("%d of %d cards." % [n, DECK_SIZE])
	if champion_count() == 0:
		out.append("No champion yet.")
	return out

func can_save():
	return str(deck.get("name", "")).strip_edges() != "" and size() >= MIN_CARDS and size() <= MAX_CARDS

# ---------- deck codes ----------
# A code is the prefix and the deck as base64 JSON: {"name": ..., "cards": {id: copies}}.
static func export_code(d):
	var data = {"name": str(d.get("name", "Deck")), "cards": d.get("cards", {})}
	return CODE_PREFIX + Marshalls.utf8_to_base64(JSON.stringify(data))

# Reads a code as untrusted text. Returns {"deck": {...}, "dropped": n} or {"error": text}.
# Unknown cards and cards that can't be in a deck are dropped; copies are clamped to the limits.
func import_code(text):
	var s = str(text).strip_edges()
	if s.length() > MAX_CODE_LENGTH:
		return {"error": "That code is too long."}
	if not s.begins_with(CODE_PREFIX):
		return {"error": "That isn't a deck code."}
	var body = s.substr(CODE_PREFIX.length())
	var b64 = RegEx.create_from_string("^[A-Za-z0-9+/]+={0,2}$")
	if body.length() % 4 != 0 or b64.search(body) == null:
		return {"error": "That deck code is damaged."}
	var raw = Marshalls.base64_to_utf8(body)
	var data = JSON.parse_string(raw) if raw != "" else null
	if typeof(data) != TYPE_DICTIONARY or typeof(data.get("cards")) != TYPE_DICTIONARY:
		return {"error": "That deck code is damaged."}
	var name = str(data.get("name", "Imported Deck")).strip_edges().left(60)
	var builder = load("res://src/content/deck_rules.gd").new(db, {"name": name if name != "" else "Imported Deck", "cards": {}})
	var dropped = 0
	for id in data["cards"]:
		var n = data["cards"][id]
		if typeof(id) != TYPE_STRING or not (typeof(n) == TYPE_INT or typeof(n) == TYPE_FLOAT):
			dropped += 1
			continue
		for i in range(clamp(int(n), 0, MAX_COPIES)):
			if not builder.add(id):
				dropped += 1
				break
	if builder.size() == 0:
		return {"error": "None of the cards in that code are loaded."}
	return {"deck": builder.deck, "dropped": dropped}
