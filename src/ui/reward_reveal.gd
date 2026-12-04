extends RefCounted
# Reward reveal: the offered rewards arrive face down and flip over one after another; rare and better ones
# finish with a burst of light in their rarity colour. Played once per offer (the reward screen is rebuilt on
# every change, so adventure_screens remembers which offer it has shown). With reduced effects the faces fade in
# one by one; with effects off nothing is animated.
# plan() is pure data (tested); hold() lays a card back over each face at once so nothing shows early; play() runs
# the plan (call it only inside the scene tree).
const CardWidget = preload("res://src/ui/card_widget.gd")

const RARITY_COLORS = {"common": Color(0.85, 0.88, 0.95), "rare": Color(0.45, 0.70, 1.0), "epic": Color(0.80, 0.50, 1.0), "legendary": Color("#f3d48a")}
const START = 0.18     # seconds before the first card turns
const STEP = 0.22      # between cards
const FLIP = 0.15      # each half of the turn (back closing, face opening)

# One step per offered reward, in order: {"index", "at", "rarity", "flip", "burst"}.
static func plan(rarities, level):
	if level == "off":
		return []
	var out = []
	for i in range(rarities.size()):
		var r = rarities[i] if RARITY_COLORS.has(rarities[i]) else "common"
		out.append({"index": i, "at": START + i * STEP, "rarity": r, "flip": level == "full", "burst": level == "full" and r != "common"})
	return out

static func duration(steps):
	var end = 0.0
	for s in steps:
		end = max(end, float(s["at"]) + FLIP * 2 + (0.6 if s["burst"] else 0.0))
	return end

# Puts each card face down at once (a card back laid over the face), or hides it for a fade, so nothing shows early.
static func hold(widgets, steps):
	for s in steps:
		var w = widgets[s["index"]] if s["index"] < widgets.size() else null
		if not is_instance_valid(w):
			continue
		if not s["flip"]:
			w.modulate.a = 0.0
			continue
		var back = CardWidget.new()
		back.name = "RevealBack"
		back.setup({"back": true})
		back.mouse_filter = Control.MOUSE_FILTER_IGNORE
		back.size = w.size
		back.custom_minimum_size = w.size
		w.add_child(back)

# Turns the cards over: each one narrows to its edge showing the back, then opens again showing the face.
# sound: Callable(name) or an empty Callable.
static func play(widgets, steps, sound = Callable()):
	for s in steps:
		var w = widgets[s["index"]] if s["index"] < widgets.size() else null
		if not is_instance_valid(w):
			continue
		var at = float(s["at"])
		var t = w.create_tween()
		t.tween_interval(at)
		if not s["flip"]:
			t.tween_property(w, "modulate:a", 1.0, 0.25)
			continue
		var back = w.get_node_or_null("RevealBack")
		w.pivot_offset = w.size / 2
		t.tween_property(w, "scale:x", 0.0, FLIP).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		if back != null:
			t.tween_callback(back.queue_free)
		if sound.is_valid():
			t.tween_callback(sound.bind("draw"))
		t.tween_property(w, "scale:x", 1.0, FLIP).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		if s["burst"]:
			var b = Burst.new()
			b.color = RARITY_COLORS[s["rarity"]]
			b.big = s["rarity"] == "legendary"
			b.position = w.size / 2
			b.radius = w.size.x * 0.62
			b.modulate.a = 0.0
			w.add_child(b)
			if sound.is_valid() and s["rarity"] in ["epic", "legendary"]:
				t.tween_callback(sound.bind("reward"))
			t.tween_property(b, "modulate:a", 1.0, 0.05)
			t.tween_property(b, "t", 1.0, 0.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			t.tween_callback(b.queue_free)

# A ring of light that widens and fades, with short rays for the rarest rewards.
class Burst:
	extends Control
	var color = Color.WHITE
	var big = false
	var radius = 100.0
	var t = 0.0:
		set(v):
			t = v
			queue_redraw()

	func _init():
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw():
		var a = 1.0 - t
		var r = radius * (0.7 + 0.6 * t)
		for i in range(3):
			draw_arc(Vector2.ZERO, r + i * 6, 0, TAU, 64, Color(color, a * (0.55 - i * 0.15)), 6.0 - i * 2, true)
		draw_circle(Vector2.ZERO, r * 0.9, Color(color, a * 0.10))
		if big:
			for k in range(12):
				var d = Vector2.RIGHT.rotated(TAU * k / 12.0 + t * 0.4)
				draw_line(d * r * 0.95, d * r * (1.25 + 0.25 * t), Color(color, a * 0.7), 3.0, true)
