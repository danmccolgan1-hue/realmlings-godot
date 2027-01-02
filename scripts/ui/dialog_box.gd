class_name DialogBox
extends Control
## A pop-up with a title, text and choice buttons (set pieces found, lost travelers, retrofit picks, inspecting an
## army). A choice that can't be taken is shown greyed, with its reason. web: the #spPop / #travPop / #findPop pop-ups.

var win: Dictionary
var text: RichTextLabel
var row: VBoxContainer
var pad: Control
const FACE := 240.0   # 0.47.11: a speaker's portrait is always this big (it used to grow and shrink with the words)
var pics: HBoxContainer
var side: TextureRect   # 0.45.5: a speaker's portrait, down the whole left side of the box
var on_pick: Callable
var must := false
var typing := 0.0     # 0.45.4: a speaker's words appear one at a time (characters shown so far, as a float)
var type_to := -1     # how many characters the words end at (-1: nothing typing)
var word_ends := []   # where each word ends, in visible characters
var _first_len := 0
var talk_pitch := 1.0   # 0.45.9: the speaker's tick (lower for a man, higher for a woman)
var _ticks := 0
const LETTER_S := 0.025   # 0.45.9: one letter every 0.025 s (0.45.8: 0.05)
signal speaking(on: bool)   # (for a portrait that talks while the words come; Daniel's art later)


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.35)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	win = UiKit.window("", 640, func(): pick("close"))
	win.title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART   # (0.47.11: a long title goes on to a second line, centered)
	win.title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pad = Control.new()   # (as wide as the ✕, so the middle is the window's)
	pad.custom_minimum_size = Vector2(32, 0)
	win.title.get_parent().add_child(pad)
	win.title.get_parent().move_child(pad, 0)
	add_child(win.panel)
	win.panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE)
	var split := HBoxContainer.new()
	split.add_theme_constant_override("separation", 16)
	win.body.add_child(split)
	side = TextureRect.new()
	side.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	side.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	side.custom_minimum_size = Vector2(FACE, FACE)
	side.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	Hud.frame_portrait(side)
	side.hide()
	split.add_child(side)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	split.add_child(col)
	pics = HBoxContainer.new()
	pics.alignment = BoxContainer.ALIGNMENT_CENTER
	pics.add_theme_constant_override("separation", 16)
	col.add_child(pics)
	text = UiKit.rich(19, 600)
	text.add_theme_stylebox_override("normal", UiKit.outline_room())   # (0.47.3: the words' black outline isn't cut off at the edges)
	text.meta_clicked.connect(CodexWindow.follow)   # (0.46.2: [[links]] to the Codex)
	col.add_child(text)
	row = VBoxContainer.new()   # the choices, one above the other, centered
	row.alignment = BoxContainer.ALIGNMENT_END   # (at the foot of the box, however short the words)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 10)
	col.add_child(row)
	hide()


## choices: [{id, label, why}]; `f(id)` is called with the pick ("close" when closed without one). A label's
## bracketed end ("Rob them (+120 gold)") goes on its own line, without the brackets. images: shown above the text.
func ask(title: String, body: String, choices: Array, f: Callable, images := [], speech := {}) -> void:
	win.title.text = title
	must = choices.any(func(c): return c.get("must", false))   # (0.47.6: a scenario's choice: no way out but an answer)
	win.title.get_parent().get_child(-1).visible = not must
	pad.visible = not must
	text.text = body
	type_to = -1
	text.visible_characters = -1
	if not speech.is_empty():   # 0.45.4: {"name", "words", "color", "rest"}: the speaker's words, bold in their color with a thin black outline, one word at a time
		var c0 := Color(speech.get("color", Color("#5aa0ff")))
		var col: String = c0.to_html(false)
		# (0.45.7: a dark nation color, black or near it, gets a light outline instead, so it can still be read)
		var ol := "#f3ead2" if c0.get_luminance() < 0.22 else "#000000"
		var head := "[outline_size=9][outline_color=%s][b][color=#%s]%s:[/color][/b][/outline_color][/outline_size]\n" % [ol, col, str(speech.get("name", ""))]
		var words := "[outline_size=9][outline_color=%s][b][color=#%s]%s[/color][/b][/outline_color][/outline_size]" % [ol, col, CodexWindow.link_bbcode(str(speech.words))]
		text.text = head + words + str(speech.get("rest", ""))
		var start := str(speech.get("name", "")).length() + 2
		word_ends = []
		var w := CodexWindow.link_plain(str(speech.words))   # (what shows: a link's label alone)
		var i := 0
		while i < w.length():
			while i < w.length() and w[i] != " " and w[i] != "\n":
				i += 1
			word_ends.append(start + i)
			while i < w.length() and (w[i] == " " or w[i] == "\n"):
				i += 1
		type_to = start + w.length()
		typing = 0.0
		_first_len = int(word_ends[0]) - start if not word_ends.is_empty() else 0
		talk_pitch = float(speech.get("pitch", 1.0))
		_ticks = 0
		text.visible_characters = start
		speaking.emit(true)
	on_pick = f
	UiKit.clear(pics)
	side.hide()
	text.custom_minimum_size.x = 600
	for tex in images:
		if tex is Texture2D and not speech.is_empty() and tex.has_meta("leader") and not side.visible:
			side.texture = tex   # (0.45.5: the speaker stands down the left side, the box's full height)
			if tex.has_meta("pixel"):
				Hud.pixel_rect(side)
			side.show()
			text.custom_minimum_size.x = 560
			continue
		if tex is Texture2D:
			var tr := TextureRect.new()
			tr.texture = tex
			tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			if tex.has_meta("pixel"):
				Hud.pixel_rect(tr)
			tr.custom_minimum_size = Vector2(80, 80) if tex.has_meta("square") else Vector2(66, 44) if pics.get_child_count() == 0 else Vector2(104, 104)   # (0.19: the flag at half size; 0.19.3: a relic's icon)
			tr.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			if tex.has_meta("big"):   # (0.47.23: the Defeat picture, as its card shows it)
				tr.custom_minimum_size = Vector2(420, 360)
				tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			if tex.has_meta("leader"):
				tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
				Hud.frame_portrait(tr)
			pics.add_child(tr)
	pics.visible = pics.get_child_count() > 0
	UiKit.clear(row)
	var rx := RegEx.create_from_string("^(.*?)\\s*\\((.*)\\)\\s*$")
	for c in choices:
		var label := str(c.label)
		var m := rx.search(label)
		if m != null and m.get_string(1) != "":
			label = "%s\n%s" % [m.get_string(1), m.get_string(2)]
		var b := UiKit.button(label, 18, pick.bind(c.id))
		b.custom_minimum_size = Vector2(340, 0)
		b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		b.disabled = c.get("why") != null
		if str(c.get("color", "")) != "":
			_paint(b, Color(str(c.color)))
		if c.get("why") != null:
			b.tooltip_text = str(c.why)
			b.text += "\n%s" % c.why
		row.add_child(b)
	win.title.custom_minimum_size.x = (FACE + 16 + 560 if side.visible else 600.0) - (0.0 if must else 72.0)
	show()
	UiKit.center.call_deferred(win.panel)


## 0.47.11: a choice's own background, framed like the other buttons.
static func _paint(b: Button, c: Color) -> void:
	for st in [["normal", c], ["hover", c.lightened(0.15)], ["pressed", c.darkened(0.2)], ["focus", c]]:
		var bx := UiKit.box(st[1], 0, 3, Color.BLACK)
		bx.set_content_margin_all(8)
		b.add_theme_stylebox_override(st[0], bx)
	var ink := Color("#1f1a14") if c.get_luminance() > 0.5 else Color("#fdf6e3")
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(k, ink)


func _process(dt: float) -> void:
	if type_to < 0 or not visible:
		return
	typing += dt / LETTER_S   # (in letters)
	var n := int(word_ends[0]) - _first_len + int(floor(typing)) + 1
	if n >= type_to:
		finish_typing()
		return
	if n > text.visible_characters:   # (a tick for every other new letter; spaces and marks are silent)
		var pt := text.get_parsed_text()
		var c := pt[n - 1] if n - 1 < pt.length() else " "
		if c.to_lower() != c.to_upper() or (c >= "0" and c <= "9"):
			_ticks += 1
			if _ticks % 3 == 1:   # (0.45.10: a mumbled syllable every third letter)
				Sound.play("talk_%d" % randi_range(1, 8), -1, 1.0, talk_pitch * randf_range(0.94, 1.06))
	text.visible_characters = n


func finish_typing() -> void:
	if type_to >= 0:
		text.visible_characters = -1
		type_to = -1
		speaking.emit(false)


func pick(id: String) -> void:
	if must and id == "close":
		finish_typing()
		return
	if type_to >= 0 and id != "close":   # (the first click finishes the words; the next one picks)
		finish_typing()
		return
	hide()
	var f := on_pick
	on_pick = Callable()
	if f.is_valid():
		f.call("leave" if id == "close" else id)
