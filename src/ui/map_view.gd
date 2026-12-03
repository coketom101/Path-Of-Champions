extends Control
# Draws the route lines of an adventure map. Node buttons are added as children by the caller.
var lines = []  # [from: Vector2, to: Vector2, color: Color, width: float]

func _draw():
	for l in lines:
		draw_line(l[0], l[1], l[2], l[3], true)
