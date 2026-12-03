extends Control
# Draws the route lines of an adventure map or constellation. Node buttons are added as children by the caller.
# lines: [from: Vector2, to: Vector2, color: Color, width: float]; wide lines glow, thin ones are dashed.
var lines = []

func _draw():
	for l in lines:
		if l[3] >= 2.5:
			draw_line(l[0], l[1], Color(l[2], 0.18), l[3] * 4, true)
			draw_line(l[0], l[1], l[2], l[3], true)
		else:
			draw_dashed_line(l[0], l[1], l[2], l[3], 7.0, true, true)
