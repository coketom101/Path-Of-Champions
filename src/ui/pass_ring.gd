extends Button
# The round action button in the middle of the battle's right column: a ringed orb that shows the main
# action (Pass, End round, Attack, Block, Keep hand...). It glows when it is the player's move.
const UITheme = preload("res://src/ui/ui_theme.gd")

var caption = "PASS"
var active = true      # player's move
var urgent = false     # highlighted action (attack, confirm, continue)
var round_num = 1
var pulse = 0.0

func setup(text_value, is_active, is_urgent, round_value):
	caption = text_value
	active = is_active
	urgent = is_urgent
	round_num = round_value
	text = ""
	flat = true
	focus_mode = Control.FOCUS_NONE
	custom_minimum_size = Vector2(132, 132)
	tooltip_text = caption.capitalize()
	disabled = not is_active
	mouse_entered.connect(queue_redraw)
	mouse_exited.connect(queue_redraw)
	return self

func _process(delta):
	if active:
		pulse = fmod(pulse + delta, 2.0)
		queue_redraw()

func _draw():
	var c = size / 2
	var r = min(size.x, size.y) / 2 - 4
	var hot = is_hovered() and active
	var glow = UITheme.GOLD if urgent else Color("#5a8cff")
	var wave = 0.5 + 0.5 * sin(pulse * PI)
	for i in range(6):
		draw_circle(c, r + 8 - i * 2, Color(glow, (0.03 + i * 0.012) * (1.0 if active else 0.3) * (0.7 + 0.3 * wave)))
	draw_circle(c, r, Color("#060b22"))
	draw_arc(c, r, 0, TAU, 64, Color("#2a3770"), 2.0, true)
	draw_arc(c, r - 7, 0, TAU, 64, Color(glow, 0.25 if active else 0.1), 1.0, true)
	if active:
		var a0 = pulse * PI
		draw_arc(c, r - 3, a0, a0 + PI * 0.6, 24, Color(glow, 0.8), 2.0, true)
		draw_arc(c, r - 3, a0 + PI, a0 + PI * 1.6, 24, Color(glow, 0.8), 2.0, true)
	var inner = r * 0.62
	var core = Color("#0d1a4a") if not hot else Color("#16286a")
	if urgent and active:
		core = Color("#2a1f08") if not hot else Color("#3a2a0c")
	draw_circle(c, inner, core)
	draw_arc(c, inner, 0, TAU, 48, Color(glow, 0.9 if active else 0.3), 2.0, true)
	# Small up/down markers like a dial
	for d in [-1, 1]:
		var tip = c + Vector2(0, d * (inner + 10))
		var tri = PackedVector2Array([tip + Vector2(-5, -d * 4), tip + Vector2(5, -d * 4), tip + Vector2(0, d * 3)])
		draw_colored_polygon(tri, Color(UITheme.DIM, 0.6))
	var font = UITheme.display(800, 2)
	if font == null:
		font = get_theme_default_font()
	var fs = 15 if caption.length() <= 8 else 12
	var dims = font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
	var col = UITheme.GOLD_BRIGHT if (urgent and active) or hot else (Color.WHITE if active else UITheme.FAINT)
	draw_string(font, c + Vector2(-dims.x / 2, font.get_ascent(fs) * 0.38), caption, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
