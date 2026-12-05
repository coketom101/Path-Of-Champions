extends Control
# The line where the two attack lanes meet, across the middle of the battle table: a thin glowing rule that
# fades out at both ends, with the round number written just above its left end. Drawn only, no input.
const UITheme = preload("res://src/ui/ui_theme.gd")

var round_num = 1
var lit = false   # brighter while a fight is lined up in the lanes
var tint = Color("#c8d6ff")   # the board theme's line colour (Cosmetics)

func setup(round_value, fight_on):
	round_num = round_value
	lit = fight_on
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size.y = 2
	return self

func _draw():
	var y = size.y / 2
	var w = size.x
	var steps = 24
	for i in range(steps):
		var a = float(i) / steps
		var b = float(i + 1) / steps
		# strongest in the middle, fading to nothing at the ends
		var k = 1.0 - abs((a + b) - 1.0)
		var col = UITheme.GOLD_BRIGHT.lerp(tint, 0.45) if lit else tint
		draw_line(Vector2(w * a, y), Vector2(w * b, y), Color(col, (0.55 if lit else 0.35) * k), 1.5)
		draw_line(Vector2(w * a, y), Vector2(w * b, y), Color(col, 0.10 * k), 6.0)
	var font = UITheme.display(700, 4)
	if font == null:
		font = get_theme_default_font()
	draw_string(font, Vector2(10, y - 8), "ROUND %d" % round_num, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(UITheme.DIM, 0.85))
