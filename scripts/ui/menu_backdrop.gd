class_name MenuBackdrop
extends Control
## 0.33.0: the main menu's picture: the four Realmlings at their campfire under Death Mountain (assets/art/menu/).
## The picture is 1280×720 pixel art, filling the screen (cut at the edges when the screen is a different shape).
## Over it: the fire and its light on the characters (12 frames at 12 a second, menu_fire.png, 4×3), and the eyes
## in the woods, each pair blinking now and then on its own (menu_eyes_shut.png: the same woods with them shut).

const DIR := "res://assets/art/menu/"
const ART := Vector2(1280, 720)
const FIRE_AT := Vector2(520, 180)   # where the fire frames go on the picture
const FIRE_SIZE := Vector2(712, 540)
const FIRE_FPS := 12.0
const SHUT_AT := Vector2(20, 160)    # where menu_eyes_shut.png goes on the picture
## each pair of eyes: x, y, w, h on the picture
const EYES := [Rect2(259, 171, 31, 18), Rect2(168, 243, 32, 18), Rect2(229, 304, 30, 17), Rect2(306, 343, 29, 17),
	Rect2(57, 536, 43, 22), Rect2(151, 552, 37, 21), Rect2(109, 567, 27, 19), Rect2(201, 589, 35, 19), Rect2(33, 560, 30, 25)]
const BLINK := [0.5, 1.0, 1.0, 0.5]   # a blink, a twelfth of a second each: half shut, shut, shut, half shut
const WAIT := Vector2(2.5, 9.0)       # seconds between one pair's blinks
const LAVA_AT := Vector2(840, 130)    # 0.37.0: where menu_lava_glow.png (the volcano's lava, blurred) goes on the picture

var bg: Texture2D
var fire: Texture2D
var shut: Texture2D
var t := 0.0
var lava: Control   # 0.37.0: the lava's glow, added on top (a pulse, and a flicker now and then)
var next_blink := []   # each pair's time of its next blink


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func _ready() -> void:
	bg = _tex("menu_bg.png")
	fire = _tex("menu_fire.png")
	shut = _tex("menu_eyes_shut.png")
	var lt := _tex("menu_lava_glow.png")
	if lt:
		lava = Control.new()
		lava.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		lava.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var mat := CanvasItemMaterial.new()
		mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		lava.material = mat
		lava.draw.connect(func():
			var f := fit()
			var s: float = f[0]
			var a := 0.55 + 0.25 * sin(t * 1.3) + 0.1 * sin(t * 4.7 + 1.0)   # (a slow breath, a quicker shimmer)
			lava.draw_texture_rect(lt, Rect2(f[1] + LAVA_AT * s, lt.get_size() * s), false, Color(1, 1, 1, clampf(a, 0.2, 1.0))))
		add_child(lava)
	for i in EYES.size():
		next_blink.append(randf_range(0.5, WAIT.y))   # (a view's own dice: nothing in the game depends on it)


static func _tex(f: String) -> Texture2D:
	return load(DIR + f) if ResourceLoader.exists(DIR + f) else null


## How shut a pair of eyes is now: 0 open, 0.5 half, 1 shut.
func shut_amount(i: int) -> float:
	var k := int(floorf((t - float(next_blink[i])) * FIRE_FPS))
	return BLINK[k] if k >= 0 and k < BLINK.size() else 0.0


func _process(dt: float) -> void:
	if not is_visible_in_tree():
		return
	t += dt
	for i in EYES.size():
		if t - float(next_blink[i]) > BLINK.size() / FIRE_FPS:
			next_blink[i] = t + randf_range(WAIT.x, WAIT.y)
	queue_redraw()
	if lava:
		lava.queue_redraw()


## The picture's scale and where its top left corner is on the screen: it covers the screen, centred.
func fit() -> Array:
	var s := maxf(size.x / ART.x, size.y / ART.y)
	return [s, (size - ART * s) / 2.0]


func _draw() -> void:
	if bg == null:
		draw_rect(Rect2(Vector2.ZERO, size), Color("#0d0f1e"))
		return
	var f := fit()
	var s: float = f[0]
	var o: Vector2 = f[1]
	draw_texture_rect(bg, Rect2(o, ART * s), false)
	if fire:
		var n := int(t * FIRE_FPS) % 12
		var src := Rect2(Vector2(n % 4, floori(n / 4.0)) * FIRE_SIZE, FIRE_SIZE)
		draw_texture_rect_region(fire, Rect2(o + FIRE_AT * s, FIRE_SIZE * s), src)
	if shut:
		for i in EYES.size():
			var a := shut_amount(i)
			if a <= 0.0:
				continue
			var r: Rect2 = EYES[i]
			r.size.y = roundf(r.size.y * a)   # (half shut: the lids are halfway down)
			draw_texture_rect_region(shut, Rect2(o + r.position * s, r.size * s), Rect2(r.position - SHUT_AT, r.size))
