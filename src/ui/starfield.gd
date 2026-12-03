extends Control
# Background: night-sky gradient, a faint nebula and fixed-seed stars (no image assets needed).
const UITheme = preload("res://src/ui/ui_theme.gd")

func _ready():
	resized.connect(queue_redraw)

func _draw():
	var bands = 24
	for i in range(bands):
		var c = UITheme.SKY_TOP.lerp(UITheme.SKY_BOTTOM, float(i) / bands)
		draw_rect(Rect2(0, size.y * i / bands, size.x, size.y / bands + 1), c)
	for i in range(6):
		draw_circle(Vector2(size.x * 0.72, size.y * 0.32), 260.0 - i * 40, Color(0.35, 0.18, 0.55, 0.035))
		draw_circle(Vector2(size.x * 0.18, size.y * 0.8), 200.0 - i * 30, Color(0.15, 0.25, 0.55, 0.03))
	var state = 1234567
	for i in range(220):
		state = (state * 1103515245 + 12345) & 0x7fffffff
		var x = float(state % 10000) / 10000.0 * size.x
		state = (state * 1103515245 + 12345) & 0x7fffffff
		var y = float(state % 10000) / 10000.0 * size.y
		var bright = 0.35 + float(state % 60) / 100.0
		var r = 1.6 if state % 17 == 0 else 0.9
		var tint = UITheme.GOLD if state % 23 == 0 else Color(0.85, 0.88, 1.0)
		draw_circle(Vector2(x, y), r, Color(tint, bright))
