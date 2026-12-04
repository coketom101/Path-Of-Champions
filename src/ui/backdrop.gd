extends Control
# A painted background over the starfield (see src/content/backgrounds.gd for how a picture is chosen).
# The picture covers the window, is darkened and tinted towards the game's night-blue so text stays readable,
# and cross-fades when it changes. show_picture("") fades it out and leaves the starfield.
const ArtFolder = preload("res://src/content/art_folder.gd")

const SHADER = """
shader_type canvas_item;
uniform float dim = 0.5;
uniform float fade = 1.0;
uniform vec3 tint = vec3(0.05, 0.07, 0.16);
void fragment() {
	vec4 c = texture(TEXTURE, UV);
	float lum = dot(c.rgb, vec3(0.299, 0.587, 0.114));
	vec3 col = mix(c.rgb, vec3(lum), 0.25);                // a little less saturated, so paintings sit together
	col = mix(col, tint, 0.18) * (1.0 - dim);
	float vig = smoothstep(1.05, 0.3, length((UV - 0.5) * vec2(1.15, 1.0)));
	COLOR = vec4(col * mix(0.45, 1.0, vig), c.a * fade);
}
"""
# How dark each screen is (0 = as painted, 1 = black): menus show more of the picture than battles.
const DIM = {"menu": 0.32, "screen": 0.58, "map": 0.5, "battle": 0.66}
const FADE_TIME = 0.6

var current_path = ""
var mood = "screen"
var animate = true      # main turns this off when effects are off or outside the scene tree
var layers = []         # [front, back] TextureRects

func _init():
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	for i in 2:
		var t = TextureRect.new()
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		t.set_anchors_preset(Control.PRESET_FULL_RECT)
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		var sh = Shader.new()
		sh.code = SHADER
		var m = ShaderMaterial.new()
		m.shader = sh
		m.set_shader_parameter("fade", 0.0)
		t.material = m
		t.visible = false
		add_child(t)
		layers.append(t)

func set_mood(m):
	if not DIM.has(m):
		return
	mood = m
	for t in layers:
		t.material.set_shader_parameter("dim", DIM[m])

static func _texture(path) -> Variant:
	var img = ArtFolder.load_image(path)
	return null if img == null else ImageTexture.create_from_image(img)

# Shows the picture at `path` ("" for none). Returns true when the picture changed.
func show_picture(path) -> bool:
	path = str(path)
	if path == current_path:
		return false
	var tex = null
	if path != "":
		tex = _texture(path)
		if tex == null:
			path = ""
	if path == current_path:
		return false
	current_path = path
	var old = layers[0]
	var fresh = layers[1]
	layers = [fresh, old]
	move_child(fresh, get_child_count() - 1)
	fresh.texture = tex
	fresh.visible = tex != null
	fresh.material.set_shader_parameter("dim", DIM.get(mood, 0.5))
	var tween_ok = animate and is_inside_tree()
	if tween_ok:
		var tw = create_tween().set_parallel(true)
		if tex != null:
			fresh.material.set_shader_parameter("fade", 0.0)
			tw.tween_method(func(v): fresh.material.set_shader_parameter("fade", v), 0.0, 1.0, FADE_TIME)
		if old.visible:
			var from = float(old.material.get_shader_parameter("fade"))
			tw.tween_method(func(v): old.material.set_shader_parameter("fade", v), from, 0.0, FADE_TIME)
			tw.chain().tween_callback(func(): if layers[1] == old: old.visible = false)
	else:
		fresh.material.set_shader_parameter("fade", 1.0)
		old.material.set_shader_parameter("fade", 0.0)
		old.visible = false
		old.texture = null
	return true
