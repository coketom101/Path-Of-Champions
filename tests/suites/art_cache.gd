extends "res://tests/suite.gd"
# Card picture cache (CardWidget.card_texture): small copies for small cards, a size limit per tier,
# and a per-frame decoding budget on screen.
const CardWidget = preload("res://src/ui/card_widget.gd")

func _pics(n):
	var out = []
	for id in db.cards:
		var f = db.art_file(id)
		if f != "" and not out.has(f) and f.ends_with(".jpg"):
			out.append(f)
		if out.size() >= n:
			break
	return out

func test_small_cards_get_small_pictures():
	CardWidget.clear_art_cache()
	var f = _pics(1)[0]
	var small = CardWidget.card_texture(f, 140)
	var big = CardWidget.card_texture(f, 300)
	check(small != null and big != null, "both sizes load")
	check(small.get_width() == CardWidget.SMALL_ART_WIDTH, "small copy is %d wide" % small.get_width())
	check(big.get_width() > small.get_width(), "big preview keeps the full picture: %d" % big.get_width())
	var loads = CardWidget.art_loads
	check(CardWidget.card_texture(f, 120) == small and CardWidget.art_loads == loads, "cached: no second decode")
	CardWidget.clear_art_cache()
	completed = true

func test_cache_drops_least_recently_used():
	CardWidget.clear_art_cache()
	var keep = CardWidget.art_cache_limit
	CardWidget.art_cache_limit = {"thumb": 3, "small": 3, "full": 1}
	var pics = _pics(4)
	for f in pics.slice(0, 3):
		CardWidget.card_texture(f, 100)
	CardWidget.card_texture(pics[0], 100)   # used again: now the newest
	CardWidget.card_texture(pics[3], 100)   # pushes out the oldest, pics[1]
	var loads = CardWidget.art_loads
	CardWidget.card_texture(pics[0], 100)
	check(CardWidget.art_loads == loads, "recently used picture stayed")
	CardWidget.card_texture(pics[1], 100)
	check(CardWidget.art_loads == loads + 1, "oldest picture was dropped")
	CardWidget.art_cache_limit = keep
	CardWidget.clear_art_cache()
	completed = true

func test_decoding_budget_spreads_loads_over_frames():
	CardWidget.clear_art_cache()
	var keep = CardWidget.art_budget_usec
	CardWidget.art_budget_usec = 1
	CardWidget.async_art = false
	var pics = _pics(2)
	CardWidget._budget_frame = -1
	CardWidget.pending_art = false
	check(CardWidget.card_texture(pics[0], 100, true) != null, "first picture of the frame loads")
	CardWidget.pending_art = false
	check(CardWidget.card_texture(pics[1], 100, true) == null and CardWidget.pending_art, "the next waits for a later frame")
	CardWidget.pending_art = false
	check(CardWidget.card_texture(pics[1], 300, true) != null and not CardWidget.pending_art, "a big preview loads at once")
	check(CardWidget.card_texture(pics[1], 100, false) != null, "without a budget it loads now")
	CardWidget.art_budget_usec = keep
	CardWidget.async_art = true
	CardWidget.clear_art_cache()
	completed = true
