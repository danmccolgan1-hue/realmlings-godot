class_name BriefingIntro
extends Control
## 0.46.0: the map intro before a briefing: a map picture (assets/art/briefings/<intro>) revealed slowly out of the
## dark, spreading from where the player is ("mark": [across, down], shares of the picture) with a soft ragged
## edge; then a glowing "you are here" marker; then on to the briefing. A click or a key skips ahead.

signal finished

const REVEAL_S := 6.0
const HOLD_S := 2.5

var data := {}
var t := 0.0
var pic: TextureRect
var mat: ShaderMaterial
var mark := Vector2(-1, -1)
var marker: Control
var _done := false

const SHADER := """
shader_type canvas_item;
uniform float progress = 0.0;
uniform vec2 center = vec2(0.5, 0.5);
uniform float aspect = 1.7778;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
void fragment() {
	vec4 c = texture(TEXTURE, UV);
	vec2 d = (UV - center) * vec2(aspect, 1.0);
	float n = noise(UV * 7.0) * 0.6 + noise(UV * 19.0) * 0.4;
	float r = length(d) / 1.9 + n * 0.28;
	float a = 1.0 - smoothstep(progress * 1.25 - 0.12, progress * 1.25, r);
	COLOR = vec4(c.rgb * mix(0.35, 1.0, a), c.a * a);
}
"""


func _init(briefing: Dictionary) -> void:
	data = briefing
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	process_mode = Node.PROCESS_MODE_ALWAYS
	var black := ColorRect.new()
	black.color = Color.BLACK
	black.set_anchors_preset(Control.PRESET_FULL_RECT)
	black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(black)
	pic = TextureRect.new()
	pic.set_anchors_preset(Control.PRESET_FULL_RECT)
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_SCALE
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var p := "res://assets/art/briefings/" + str(data.get("intro", ""))
	if ResourceLoader.exists(p):
		pic.texture = load(p)
	var sh := Shader.new()
	sh.code = SHADER
	mat = ShaderMaterial.new()
	mat.shader = sh
	if data.has("mark"):
		mark = Vector2(float(data.mark[0]), float(data.mark[1]))
	mat.set_shader_parameter("center", mark if mark.x >= 0 else Vector2(0.5, 0.5))
	pic.material = mat
	add_child(pic)
	marker = Control.new()
	marker.set_anchors_preset(Control.PRESET_FULL_RECT)
	marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	marker.draw.connect(_draw_marker)
	add_child(marker)


func _process(dt: float) -> void:
	if _done:
		return
	t += dt
	mat.set_shader_parameter("progress", clampf(t / REVEAL_S, 0, 1.2))
	mat.set_shader_parameter("aspect", size.x / maxf(1.0, size.y))
	marker.queue_redraw()
	if t >= REVEAL_S + HOLD_S or pic.texture == null:
		_finish()


## A pulsing ring and dot where the player is, once most of the map shows.
func _draw_marker() -> void:
	if mark.x < 0 or t < REVEAL_S * 0.55:
		return
	var at := Vector2(mark.x * size.x, mark.y * size.y)
	var k := clampf((t - REVEAL_S * 0.55) / 0.8, 0, 1)
	var pulse := fmod(t, 1.2) / 1.2
	marker.draw_circle(at, 9, Color(1, 0.85, 0.3, k))
	marker.draw_arc(at, 12 + pulse * 30, 0, TAU, 48, Color(1, 0.85, 0.3, k * (1 - pulse)), 3)
	marker.draw_arc(at, 14, 0, TAU, 32, Color(0, 0, 0, k * 0.8), 2)


func _finish() -> void:
	if _done:
		return
	_done = true
	finished.emit()
	queue_free()


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed:
		_skip()


func _input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed:
		_skip()
		get_viewport().set_input_as_handled()


## The first click shows the whole map at once; the next goes on.
func _skip() -> void:
	if t < REVEAL_S:
		t = REVEAL_S
	else:
		_finish()
