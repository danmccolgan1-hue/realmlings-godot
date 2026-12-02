class_name UiSkin
extends RefCounted
## The pixel-art interface (0.19.7): panels, buttons, bars, tabs, inputs, small symbols and cursors from
## assets/art/ui (manifest.json gives each picture's nine-slice margins). Views only. With `on` false, or a picture
## missing, everything falls back to the flat UiKit boxes drawn in code.

static var on := true
static var _man := {}
static var _tex := {}
static var _loaded := false


static func _load() -> void:
	if _loaded:
		return
	_loaded = true
	var f := FileAccess.open("res://assets/art/ui/manifest.json", FileAccess.READ)
	if f == null:
		on = false
		return
	var j = JSON.parse_string(f.get_as_text())
	_man = j.get("images", {}) if j is Dictionary else {}


## The picture `name` (no .png), or null.
static func tex(name: String) -> Texture2D:
	_load()
	if not on:
		return null
	if not _tex.has(name):
		var p := "res://assets/art/ui/%s.png" % name
		_tex[name] = load(p) if ResourceLoader.exists(p) else null
	return _tex[name]


static func has(name: String) -> bool:
	return tex(name) != null


## A nine-slice box of the picture `name`; pad_x / pad_y: room left around the content (-1: the margins).
## null when the picture is missing.
static func box(name: String, pad_x := -1, pad_y := -1) -> StyleBoxTexture:
	var t := tex(name)
	if t == null:
		return null
	var m: Array = _man.get(name + ".png", {}).get("margins", [0, 0, 0, 0])
	var b := StyleBoxTexture.new()
	b.texture = t
	b.texture_margin_left = m[0]
	b.texture_margin_top = m[1]
	b.texture_margin_right = m[2]
	b.texture_margin_bottom = m[3]
	b.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
	b.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
	b.content_margin_left = m[0] if pad_x < 0 else pad_x
	b.content_margin_right = m[2] if pad_x < 0 else pad_x
	b.content_margin_top = m[1] if pad_y < 0 else pad_y
	b.content_margin_bottom = m[3] if pad_y < 0 else pad_y
	return b


## A button's four looks: set `ui_btn` (parchment), `ui_btn_main` (gold), `ui_btn_dark` or `ui_btn_danger`.
static func button(b: Button, set := "ui_btn", pad_x := 14, pad_y := 6) -> bool:
	var n := box(set + "_normal", pad_x, pad_y)
	if n == null:
		return false
	b.add_theme_stylebox_override("normal", n)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	for st in ["hover", "pressed", "disabled"]:
		var s := box("%s_%s" % [set, st], pad_x, pad_y)
		b.add_theme_stylebox_override(st, s if s != null else n)
	b.add_theme_stylebox_override("hover_pressed", b.get_theme_stylebox("pressed"))
	return true


## The text colours that read on each button set.
static func button_ink(set: String) -> Color:
	return Color("#faf1dc") if set in ["ui_btn_dark", "ui_btn_danger"] else UiKit.INK


## The game-wide look of Godot's own controls: buttons, inputs, bars, sliders, scroll bars, tabs, check boxes,
## drop-downs, pop-up menus and tooltips (set on the project theme once, at start).
static func apply(th: Theme) -> void:
	_load()
	if th == null or not on:
		return
	var sb := func(type: String, item: String, name: String, px := -1, py := -1):
		var b := box(name, px, py)
		if b != null:
			th.set_stylebox(item, type, b)
	# buttons (the parchment set) and the drop-down's box
	for st in ["normal", "hover", "pressed", "disabled"]:
		sb.call("Button", st, "ui_btn_" + st, 14, 6)
		sb.call("OptionButton", st, "ui_dropdown" if st != "disabled" else "ui_btn_disabled", 10, 6)
	sb.call("Button", "hover_pressed", "ui_btn_pressed", 14, 6)
	th.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	th.set_stylebox("focus", "OptionButton", StyleBoxEmpty.new())
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		th.set_color(c, "Button", UiKit.INK)
		th.set_color(c, "OptionButton", UiKit.INK)
	th.set_color("font_disabled_color", "Button", Color(UiKit.INK, 0.45))
	# text fields
	sb.call("LineEdit", "normal", "ui_input", 8, 6)
	sb.call("LineEdit", "focus", "ui_input_focus", 8, 6)
	sb.call("LineEdit", "read_only", "ui_input", 8, 6)
	sb.call("TextEdit", "normal", "ui_input", 8, 6)
	sb.call("TextEdit", "focus", "ui_input_focus", 8, 6)
	th.set_color("font_color", "LineEdit", UiKit.INK)
	th.set_color("font_color", "TextEdit", UiKit.INK)
	# bars and sliders
	sb.call("ProgressBar", "background", "ui_bar_bg", 0, 0)
	sb.call("ProgressBar", "fill", "ui_bar_fill_gold", 0, 0)
	sb.call("HSlider", "slider", "ui_slider_track")   # (a texture box's height is its padding: keep the margins)
	if has("ui_slider_knob"):
		th.set_icon("grabber", "HSlider", tex("ui_slider_knob"))
		th.set_icon("grabber_highlight", "HSlider", tex("ui_slider_knob_hover") if has("ui_slider_knob_hover") else tex("ui_slider_knob"))
		th.set_stylebox("grabber_area", "HSlider", StyleBoxEmpty.new())
		th.set_stylebox("grabber_area_highlight", "HSlider", StyleBoxEmpty.new())
	# scroll bars
	for t in ["VScrollBar", "HScrollBar"]:
		sb.call(t, "scroll", "ui_scroll_track")
		sb.call(t, "grabber", "ui_scroll_grab")
		sb.call(t, "grabber_highlight", "ui_scroll_grab_hover")
		sb.call(t, "grabber_pressed", "ui_scroll_grab_hover")
	# tabs
	for t in ["TabBar", "TabContainer"]:
		sb.call(t, "tab_unselected", "ui_tab_normal", 12, 4)
		sb.call(t, "tab_hovered", "ui_tab_hover", 12, 4)
		sb.call(t, "tab_selected", "ui_tab_selected", 12, 4)
		th.set_color("font_selected_color", t, UiKit.INK)
		th.set_color("font_unselected_color", t, UiKit.INK)
		th.set_color("font_hovered_color", t, UiKit.INK)
	# check boxes, switches and radio choices
	var ic := func(type: String, item: String, name: String):
		if has(name):
			th.set_icon(item, type, tex(name))
	ic.call("CheckBox", "checked", "ui_check_on")
	ic.call("CheckBox", "unchecked", "ui_check_off")
	ic.call("CheckBox", "radio_checked", "ui_radio_on")
	ic.call("CheckBox", "radio_unchecked", "ui_radio_off")
	ic.call("CheckButton", "checked", "ui_toggle_on")
	ic.call("CheckButton", "unchecked", "ui_toggle_off")
	ic.call("SpinBox", "updown", "ui_spin_arrows")
	for t in ["CheckBox", "CheckButton"]:
		for st in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
			th.set_stylebox(st, t, StyleBoxEmpty.new())
		th.set_color("font_color", t, UiKit.INK)
		th.set_color("font_hover_color", t, UiKit.INK)
		th.set_color("font_pressed_color", t, UiKit.INK)
	# pop-up menus (the drop-downs' lists) and tooltips
	sb.call("PopupMenu", "panel", "ui_dropdown_menu", 8, 6)
	th.set_color("font_color", "PopupMenu", UiKit.INK)
	th.set_color("font_hover_color", "PopupMenu", UiKit.INK)
	sb.call("TooltipPanel", "panel", "ui_panel_tooltip", 12, 8)
	th.set_color("font_color", "TooltipLabel", Color("#faf1dc"))


# --- cursors ---

const CURSORS := {   # shape -> [picture, hotspot in its (2×) pixels]
	Input.CURSOR_ARROW: ["cursor_default", Vector2(10, 1)],
	Input.CURSOR_POINTING_HAND: ["cursor_default", Vector2(10, 1)],
	Input.CURSOR_MOVE: ["cursor_drag", Vector2(16, 16)],
	Input.CURSOR_DRAG: ["cursor_drag", Vector2(16, 16)],
	Input.CURSOR_CAN_DROP: ["cursor_drag", Vector2(16, 16)],
	Input.CURSOR_FORBIDDEN: ["cursor_no", Vector2(16, 16)],
}
## The map's own cursors, put on the arrow while they apply (hud._process): picture, hotspot
const MAP_CURSORS := {
	"move": ["cursor_move", Vector2(16, 16)],
	"cast": ["cursor_cast", Vector2(3, 3)],
	"attack": ["cursor_attack", Vector2(3, 3)],
	"build": ["cursor_build", Vector2(16, 16)],
}
static var _map_cursor := ""


static func set_cursors() -> void:
	for shape in CURSORS:
		var t := tex(CURSORS[shape][0])
		if t != null:
			Input.set_custom_mouse_cursor(t, shape, CURSORS[shape][1])


## Show one of the map's cursors on the arrow ("" puts the pointer back). Cheap to call every frame.
static func map_cursor(kind: String) -> void:
	if kind == _map_cursor or not on:
		return
	_map_cursor = kind
	var c = MAP_CURSORS.get(kind, CURSORS[Input.CURSOR_ARROW])
	var t := tex(c[0])
	if t != null:
		Input.set_custom_mouse_cursor(t, Input.CURSOR_ARROW, c[1])


# --- small symbols (glyph.gd) ---

const GLYPHS := {"fort": "glyph_fort", "prov": "glyph_prov", "mana": "glyph_mana", "play": "glyph_play",
	"pause": "glyph_pause", "full": "glyph_full", "plus": "glyph_plus", "minus": "glyph_minus", "home": "glyph_home",
	"gear": "glyph_gear", "close": "glyph_close", "cross": "glyph_close", "check": "glyph_check", "war": "glyph_war",
	"tri_r": "glyph_arrow_r", "tri_d": "glyph_arrow_d", "hammer": "glyph_hammer", "bug": "glyph_bug",
	"rp_gov": "glyph_rp_gov", "rp_mil": "glyph_rp_mil", "rp_mag": "glyph_rp_mag",
	"rp_gov_off": "glyph_rp_gov", "rp_mil_off": "glyph_rp_mil", "rp_mag_off": "glyph_rp_mag"}


## The picture for a Glyph kind, or null (then the glyph is drawn in code).
static func glyph(kind: String) -> Texture2D:
	return tex(GLYPHS[kind]) if GLYPHS.has(kind) else null
