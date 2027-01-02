class_name Briefing
extends Control
## 0.46.0: a mission briefing before a scenario starts, in the style of StarCraft's: a background picture, the
## player's leader on the left, whoever speaks to them on the right (only the one speaking now), their words typed
## one letter at a time in the middle (bold, in the speaker's color, with the mumbled talking sound), the mission's
## objectives in the lower left, Exit, Replay and Start in the lower right. Each line waits for a key or a click.
##
## The briefing for scenario <id> is res://scenarios/briefings/<id>.json (the Briefing Editor writes it):
##   {"id": <scenario id>, "title": "" (the scenario's own when empty), "bg": "<file in assets/art/briefings/>",
##    "intro": "<file there>" (the map intro shown first: BriefingIntro), "mark": [across, down] (where the player is on it),
##    "objectives": "<text>" (the scenario's main quests when empty),
##    "lines": [{"speaker": <leader id or "" for a narrator>, "text": "<what they say>"}]}
##
## Art Daniel can drop in (each is used when its file is there, else a drawn stand-in):
##   assets/art/briefings/<name>.png         a background, 1920 x 1080
##   assets/art/ui/briefing_start.png        the Start button (about 300 x 90); _hover.png and _pressed.png too
##   assets/art/ui/briefing_replay.png       the Replay button (about 220 x 70); _hover.png and _pressed.png too
##   assets/art/ui/briefing_exit.png         the Exit button (about 220 x 70); _hover.png and _pressed.png too
##   assets/art/ui/briefing_frame.png        the frame round each portrait (its corners kept, its sides repeated)

const DIR := "res://scenarios/briefings/"
const BG_DIR := "res://assets/art/briefings/"
const UI_DIR := "res://assets/art/ui/"
const LETTER_S := 0.025      # (a letter every 0.025 s, as the in-game dialog)
const HOLD_S := 1.5          # (unused since 0.46.3: the next line waits for a key or a click)
const SHOW_BG := 2.0         # 0.47.22 (Daniel): first the picture alone,
const SHOW_NAME := 2.0       # then the level's name in the middle of the screen (or until a key),
const NAME_UP := 0.5         # which then goes up to its place, and the briefing begins
const NAME_BIG := 1.7        # (its size in the middle)
const END_TEXT := "End of Briefing"
const DIM := Color(0.42, 0.42, 0.48)

signal started               # Start pressed (or Skip): the level begins
signal exited                # Exit pressed: back to the main menu

var game = null              # the game being briefed (null in the editor's preview)
var data := {}               # the briefing
var sc := {}                 # its scenario
var line_i := -1
var typing := 0.0
var shown := 0               # letters of the current line shown
var hold := 0.0
var done := false
var _ticks := 0
var talk_pitch := 1.0
var speaker_id := ""
var prompt: Label

var bg_rect: TextureRect
var bg_drawn: Control
var left_pic: TextureRect
var right_pic: TextureRect
var left_name: Label
var right_name: Label
var left_box: Control
var right_box: Control
var talk: RichTextLabel
var obj_text: RichTextLabel
var title_l: Label
var start_btn: BaseButton
var replay_btn: BaseButton
var exit_btn: BaseButton
var skip_btn: Button


## The briefing file of scenario id ({} when it has none).
static func read(id: String) -> Dictionary:
	var p := DIR + id + ".json"
	if id == "" or not FileAccess.file_exists(p):
		return {}
	var d = JSON.parse_string(FileAccess.get_file_as_string(p))
	if not (d is Dictionary):
		return {}
	if not d.has("lines"):
		d.lines = []
	return d


static func write(d: Dictionary) -> bool:
	DirAccess.make_dir_recursive_absolute(DIR)
	var f := FileAccess.open(DIR + str(d.id) + ".json", FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(d, "\t"))
	return true


## The backgrounds there are (file names in assets/art/briefings/).
static func backgrounds() -> Array:
	var out := []
	if DirAccess.dir_exists_absolute(BG_DIR):
		for f in DirAccess.get_files_at(BG_DIR):
			if f.ends_with(".png") or f.ends_with(".jpg"):
				out.append(f)
	out.sort()
	return out


## Whether a briefing has anything to show.
static func has_any(d: Dictionary) -> bool:
	return not d.is_empty() and (not d.get("lines", []).is_empty() or str(d.get("objectives", "")) != "" or str(d.get("intro", "")) != "")


## The player's leader in this briefing: the game's, else the scenario's.
func player_leader() -> String:
	if game != null and str(game.leader) != "":
		return str(game.leader)
	return lead_of(sc)


## (0.46.3) The scenario's player leader as the briefing shows it: the first of the leaders the player may choose.
static func lead_of(s: Dictionary) -> String:
	var P: Dictionary = s.get("player", {})
	if str(P.get("leader", "")) != "":
		return str(P.leader)
	var ls: Array = P.get("leaders", [])
	return str(ls[0]) if not ls.is_empty() else ""


func _init(briefing: Dictionary, scenario: Dictionary, g = null, can_skip := false) -> void:
	data = briefing
	sc = scenario
	game = g
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build(can_skip)


## 0.47.22: the opening: "picture", "name", "up", then "" (the briefing itself).
var opening := ""
var open_t := 0.0
var _screen: Array = []      # everything but the picture, the name and Skip: hidden until the opening is over


func _begin_opening() -> void:
	_screen = get_children().filter(func(c): return c is Control and not c in [bg_drawn, bg_rect, title_l, skip_btn])
	for c in _screen:
		c.hide()
	title_l.hide()
	opening = "picture"
	open_t = 0.0


func _step_opening(dt: float) -> void:
	open_t += dt
	if opening == "picture" and open_t >= SHOW_BG:
		opening = "name"
		open_t = 0.0
		title_l.show()
	elif opening == "name" and open_t >= SHOW_NAME:
		opening = "up"
		open_t = 0.0
	elif opening == "up" and open_t >= NAME_UP:
		end_opening()
		return
	# the name between the middle of the screen (0) and its place (1)
	var k := smoothstep(0.0, 1.0, open_t / NAME_UP) if opening == "up" else 0.0
	title_l.pivot_offset = title_l.size / 2
	title_l.scale = Vector2.ONE * lerpf(NAME_BIG, 1.0, k)
	var down := (0.5 - (title_l.anchor_top + title_l.anchor_bottom) / 2) * size.y * (1.0 - k)
	title_l.offset_top = down
	title_l.offset_bottom = down


func end_opening() -> void:
	opening = ""
	title_l.show()
	title_l.scale = Vector2.ONE
	title_l.offset_top = 0
	title_l.offset_bottom = 0
	for c in _screen:
		c.show()
	replay()


func _ready() -> void:
	Sound.music_override = "briefing"   # (its own music: assets/audio/music/briefing.ogg, "Council of War")
	_begin_opening()


func _exit_tree() -> void:
	Sound.music_override = ""


func _build(can_skip: bool) -> void:
	# the background: Daniel's picture, else a dark map-table with a faint grid
	bg_drawn = Control.new()
	bg_drawn.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg_drawn.draw.connect(_draw_stand_in.bind(bg_drawn))
	add_child(bg_drawn)
	bg_rect = TextureRect.new()
	bg_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	var bp := BG_DIR + str(data.get("bg", ""))
	if str(data.get("bg", "")) == "":   # (0.47.21: none chosen: the picture named after the mission, realm_1.png for Realm_1)
		bp = BG_DIR + str(data.get("id", sc.get("id", ""))).to_lower() + ".png"
	if ResourceLoader.exists(bp):
		bg_rect.texture = load(bp)
		bg_drawn.hide()
	add_child(bg_rect)
	# the title
	title_l = Label.new()
	title_l.text = str(data.get("title", "")) if str(data.get("title", "")) != "" else str(sc.get("title", ""))
	title_l.add_theme_font_size_override("font_size", 40)
	title_l.add_theme_color_override("font_color", Color("#f6d97b"))
	title_l.add_theme_color_override("font_outline_color", Color.BLACK)
	title_l.add_theme_constant_override("outline_size", 10)
	Fonts.title(title_l)
	title_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_place(title_l, 0.0, 0.03, 1.0, 0.11)
	add_child(title_l)
	# the two portraits
	var L := _portrait(0.03, 0.14, 0.24, 0.63)
	left_box = L[0]
	left_pic = L[1]
	left_name = L[2]
	var R := _portrait(0.76, 0.14, 0.97, 0.63)
	right_box = R[0]
	right_pic = R[1]
	right_name = R[2]
	# the words, in the middle
	var mid := _panel(0.26, 0.14, 0.74, 0.63, 0.72)
	var mv := VBoxContainer.new()
	mv.add_theme_constant_override("separation", 14)
	mid.add_child(mv)
	talk = RichTextLabel.new()
	talk.bbcode_enabled = true
	talk.add_theme_stylebox_override("normal", UiKit.outline_room())
	talk.size_flags_vertical = Control.SIZE_EXPAND_FILL
	talk.scroll_active = false
	talk.add_theme_font_size_override("bold_font_size", 28)
	talk.add_theme_font_size_override("normal_font_size", 26)
	talk.mouse_filter = Control.MOUSE_FILTER_PASS
	talk.meta_clicked.connect(_link)
	mv.add_child(talk)
	prompt = Label.new()
	prompt.add_theme_font_size_override("font_size", 18)
	prompt.add_theme_color_override("font_color", Color("#f6d97b"))
	prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	prompt.modulate.a = 0.0
	prompt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mv.add_child(prompt)
	mid.gui_input.connect(func(e):
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			if _link_click:   # (a click on a link opens the Codex, it doesn't hurry the words)
				_link_click = false
				return
			skip_ahead.call_deferred())
	# the objectives, lower left
	var ob := _panel(0.03, 0.67, 0.275, 0.96, 0.78)   # (0.47.21: half as wide as before)
	var ov := VBoxContainer.new()
	ov.add_theme_constant_override("separation", 8)
	ob.add_child(ov)
	var oh := Label.new()
	oh.text = "Objectives"
	oh.add_theme_font_size_override("font_size", 28)
	oh.add_theme_color_override("font_color", Color("#f6d97b"))
	oh.add_theme_color_override("font_outline_color", Color.BLACK)
	oh.add_theme_constant_override("outline_size", 10)
	Fonts.title(oh)
	ov.add_child(oh)
	obj_text = RichTextLabel.new()
	obj_text.bbcode_enabled = true
	obj_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	obj_text.add_theme_font_size_override("normal_font_size", 22)
	obj_text.add_theme_color_override("default_color", Color("#fff6de"))
	obj_text.add_theme_color_override("font_outline_color", Color.BLACK)
	obj_text.add_theme_constant_override("outline_size", 9)
	obj_text.add_theme_stylebox_override("normal", UiKit.outline_room())
	obj_text.text = CodexWindow.link_bbcode(_objectives())
	obj_text.meta_clicked.connect(_link)
	ov.add_child(obj_text)
	# Replay and Start, lower right
	exit_btn = _art_button("briefing_exit", "Exit", Vector2(220, 70), 24)
	_place(exit_btn, 0.54, 0.865, 0.655, 0.94)
	exit_btn.pressed.connect(_exit)
	exit_btn.tooltip_text = "Back to the main menu"
	add_child(exit_btn)
	replay_btn = _art_button("briefing_replay", "Replay", Vector2(220, 70), 24)
	_place(replay_btn, 0.665, 0.865, 0.78, 0.94)
	replay_btn.pressed.connect(replay)
	add_child(replay_btn)
	start_btn = _art_button("briefing_start", "Start", Vector2(300, 90), 34)
	_place(start_btn, 0.79, 0.85, 0.97, 0.955)
	start_btn.pressed.connect(_start)
	add_child(start_btn)
	if can_skip:   # (the editor's Test Play)
		skip_btn = Button.new()
		skip_btn.text = "Skip"
		skip_btn.focus_mode = Control.FOCUS_NONE
		skip_btn.tooltip_text = "Straight to the level (Test Play)"
		_place(skip_btn, 0.90, 0.02, 0.97, 0.07)
		skip_btn.pressed.connect(_start)
		add_child(skip_btn)


func _place(c: Control, l: float, t: float, r: float, b: float) -> void:
	c.anchor_left = l
	c.anchor_top = t
	c.anchor_right = r
	c.anchor_bottom = b
	c.offset_left = 0
	c.offset_top = 0
	c.offset_right = 0
	c.offset_bottom = 0


## A dark see-through box over the background.
func _panel(l: float, t: float, r: float, b: float, alpha: float) -> PanelContainer:
	var p := PanelContainer.new()
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.04, 0.05, 0.08, alpha)
	st.set_border_width_all(2)
	st.border_color = Color("#f6d97b", 0.45)
	st.set_corner_radius_all(6)
	st.set_content_margin_all(22)
	p.add_theme_stylebox_override("panel", st)
	_place(p, l, t, r, b)
	add_child(p)
	return p


## 0.47.21: no box behind it (Daniel): only its margins stay.
func _bare(p: PanelContainer, margin: int) -> void:
	p.add_theme_stylebox_override("panel", UiKit.outline_room(margin))


## A portrait's frame, picture and name: [box, picture, name].
func _portrait(l: float, t: float, r: float, b: float) -> Array:
	var box := _panel(l, t, r, b, 0.6)
	_bare(box, 10)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	box.add_child(v)
	var stack := Control.new()
	stack.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stack.clip_contents = true
	v.add_child(stack)
	var pic := TextureRect.new()
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	stack.add_child(pic)
	# 0.47.21: Daniel's carved frame round the square portrait, both in the same size of pixel: a 96 x 96 portrait, the
	# frame 130 x 130 with its corners kept and its sides repeated (its wood covers 4 pixels of the portrait's edge)
	var fr := NinePatchRect.new()
	if ResourceLoader.exists(UI_DIR + "briefing_frame.png"):
		fr.texture = load(UI_DIR + "briefing_frame.png")
	fr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	fr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fr.patch_margin_left = 24
	fr.patch_margin_top = 24
	fr.patch_margin_right = 24
	fr.patch_margin_bottom = 24
	fr.axis_stretch_horizontal = NinePatchRect.AXIS_STRETCH_MODE_TILE_FIT
	fr.axis_stretch_vertical = NinePatchRect.AXIS_STRETCH_MODE_TILE_FIT
	stack.add_child(fr)
	stack.resized.connect(func():
		var k := minf(stack.size.x, stack.size.y) / 130.0
		var o := (stack.size - Vector2(130, 130) * k) / 2
		fr.size = Vector2(130, 130)
		fr.scale = Vector2(k, k)
		fr.position = o
		pic.position = o + Vector2(16, 16) * k
		pic.size = Vector2(96, 96) * k)
	var nm := Label.new()
	nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nm.add_theme_font_override("font", Fonts.bold)
	nm.add_theme_font_size_override("font_size", 34)
	nm.add_theme_color_override("font_outline_color", Color.BLACK)
	nm.add_theme_constant_override("outline_size", 12)
	nm.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(nm)
	return [box, pic, nm]


## Daniel's button picture when there is one, else a drawn gold button with the word on it.
func _art_button(art: String, word: String, sz: Vector2, font: int) -> BaseButton:
	if ResourceLoader.exists(UI_DIR + art + ".png"):
		var tb := TextureButton.new()
		tb.texture_normal = load(UI_DIR + art + ".png")
		if ResourceLoader.exists(UI_DIR + art + "_hover.png"):
			tb.texture_hover = load(UI_DIR + art + "_hover.png")
		if ResourceLoader.exists(UI_DIR + art + "_pressed.png"):
			tb.texture_pressed = load(UI_DIR + art + "_pressed.png")
		tb.ignore_texture_size = true
		tb.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
		tb.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		tb.focus_mode = Control.FOCUS_NONE
		tb.custom_minimum_size = sz
		var w := Label.new()   # (0.47.21: the picture is blank: the word goes on it in the game's own letters)
		w.text = word
		w.set_anchors_preset(Control.PRESET_FULL_RECT)
		w.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		w.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		w.mouse_filter = Control.MOUSE_FILTER_IGNORE
		w.add_theme_font_size_override("font_size", font)
		w.add_theme_color_override("font_color", Color("#f6d97b"))
		w.add_theme_color_override("font_outline_color", Color("#1d0f08"))
		w.add_theme_constant_override("outline_size", 8)
		Fonts.title(w)
		tb.add_child(w)
		return tb
	var b := Button.new()
	b.text = word
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = sz
	b.add_theme_font_size_override("font_size", font)
	for k in [["normal", Color("#3a2a12"), Color("#c9a24a")], ["hover", Color("#4a3616"), Color("#f6d97b")], ["pressed", Color("#22180a"), Color("#f6d97b")]]:
		var st := StyleBoxFlat.new()
		st.bg_color = k[1]
		st.set_border_width_all(3)
		st.border_color = k[2]
		st.set_corner_radius_all(6)
		b.add_theme_stylebox_override(k[0], st)
	b.add_theme_color_override("font_color", Color("#f6d97b"))
	b.add_theme_color_override("font_hover_color", Color("#fff1b8"))
	Fonts.title(b)
	return b


## The stand-in background: a dark war table with a faint grid and a soft light in the middle.
func _draw_stand_in(c: Control) -> void:
	var sz := c.size
	c.draw_rect(Rect2(Vector2.ZERO, sz), Color("#0d1118"))
	var step := 48.0
	var x := 0.0
	while x < sz.x:
		c.draw_line(Vector2(x, 0), Vector2(x, sz.y), Color(0.35, 0.55, 0.75, 0.07), 1)
		x += step
	var y := 0.0
	while y < sz.y:
		c.draw_line(Vector2(0, y), Vector2(sz.x, y), Color(0.35, 0.55, 0.75, 0.07), 1)
		y += step
	for i in 8:
		c.draw_circle(sz * 0.5, sz.y * (0.55 - i * 0.06), Color(0.3, 0.42, 0.6, 0.025))


## The objectives: the briefing's own text, else the scenario's main quests.
func _objectives() -> String:
	var t := str(data.get("objectives", "")).strip_edges()
	if t != "":
		return t
	var qs: Array = sc.get("quests", []).filter(func(q): return str(q.get("kind", "main")) == "main")
	if qs.is_empty():
		return "Win the day."
	return "\n".join(qs.map(func(q): return "• " + str(q.get("title", ""))))


## A leader's name as the briefing shows it ("Ensign Martin", "Cerathon the Tyrant").
static func leader_name(id: String) -> String:
	var L = GameData.c("LEADERS").get(id)
	if L == null:
		return ""
	return str(L.get("full", "")) if L.get("campaign", false) and str(L.get("full", "")) != "" else "%s the %s" % [L.name, L.title]


func _color_of(id: String) -> Color:
	var L = GameData.c("LEADERS").get(id)
	if L == null:
		return Color("#efe6cf")
	return ScenarioHud.say_color(game, id, L)


## From the first line again.
func replay() -> void:
	done = false
	line_i = -1
	# the player's leader stands on the left all through
	var me := player_leader()
	left_pic.texture = Hud.leader_icon(me)
	left_name.text = leader_name(me)
	left_name.add_theme_color_override("font_color", _color_of(me))
	_next_line()


func _next_line() -> void:
	line_i += 1
	var lines: Array = data.get("lines", [])
	if line_i >= lines.size():   # (0.47.22: the end card stays up until Start, Replay or Exit)
		done = true
		_end_card()
		return
	var ln: Dictionary = lines[line_i]
	var id := str(ln.get("speaker", ""))
	_show_speaking(id)
	var col := _color_of(id)
	var ch := col.to_html(false)
	var ol := "#f3ead2" if col.get_luminance() < 0.22 else "#000000"
	talk.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	talk.text = "[outline_size=9][outline_color=%s][b][color=#%s]%s[/color][/b][/outline_color][/outline_size]" % [ol, ch, CodexWindow.link_bbcode(str(ln.get("text", "")))]
	talk.visible_characters = 0
	typing = 0.0
	shown = 0
	hold = 0.0
	_ticks = 0
	speaker_id = id
	prompt.modulate.a = 0.0
	var L = GameData.c("LEADERS").get(id)
	talk_pitch = 1.12 if L != null and str(L.get("sex", "m")) == "f" else 0.92


## 0.47.22: the last card of every briefing: "End of Briefing" in the middle of the box.
func _end_card() -> void:
	_show_speaking("")
	speaker_id = ""
	talk.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	talk.text = "[center][outline_size=9][outline_color=#000000][b][color=#f6d97b]%s[/color][/b][/outline_color][/outline_size][/center]" % END_TEXT
	talk.visible_characters = -1
	hold = 0.0


## A dialog (0.47.21): the player's leader on the left, the other one on the right, the one speaking lit and the other
## dimmed, frame and all. The right side keeps whoever spoke there last (before that, whoever will speak first).
## A narrator speaks: no portraits at all.
func _show_speaking(id: String) -> void:
	var mine := id == player_leader() and id != ""
	left_box.visible = id != ""
	right_box.visible = id != ""
	var other := id if not mine else _other()
	right_pic.texture = Hud.leader_icon(other) if other != "" else null
	right_name.text = leader_name(other) if other != "" else ""
	right_name.add_theme_color_override("font_color", _color_of(other))
	_light(left_pic, left_name, mine)
	_light(right_pic, right_name, id != "" and not mine)


## Who stands on the right while the player's leader speaks: the last other speaker, else the next one ("" for none).
func _other() -> String:
	var me := player_leader()
	var lines: Array = data.get("lines", [])
	for i in range(line_i, -1, -1) + range(line_i + 1, lines.size()):
		var id := str(lines[i].get("speaker", ""))
		if id != "" and id != me:
			return id
	return ""


func _light(pic: TextureRect, nm: Label, on: bool) -> void:
	pic.get_parent().modulate = Color.WHITE if on else DIM   # (the picture and its frame)
	nm.modulate = Color.WHITE if on else Color(0.72, 0.72, 0.76)


func _process(dt: float) -> void:
	if opening != "":
		_step_opening(dt)
		return
	if line_i < 0:
		return
	if done:
		hold += dt
		prompt.text = "Press Start when you're ready"
		prompt.modulate.a = 0.55 + 0.45 * sin(hold * 3.0) if hold > 0.4 else 0.0
		return
	var total := talk.get_total_character_count()
	if shown < total:
		typing += dt / LETTER_S
		var n := mini(total, int(floor(typing)) + 1)
		if n > shown:
			var pt := talk.get_parsed_text()
			for k in range(shown, n if speaker_id != "" else shown):   # (a narrator speaks with no sound)
				var c := pt[k] if k < pt.length() else " "
				if c.to_lower() != c.to_upper() or (c >= "0" and c <= "9"):
					_ticks += 1
					if _ticks % 3 == 1:
						Sound.play("talk_%d" % randi_range(1, 8), -1, 1.0, talk_pitch * randf_range(0.94, 1.06))
			shown = n
			talk.visible_characters = n
		return
	# (0.46.3: the line stays up for reading; any key or a click brings the next)
	hold += dt
	prompt.text = "Press any key to continue"
	prompt.modulate.a = 0.55 + 0.45 * sin(hold * 3.0) if hold > 0.4 else 0.0


## 0.46.2: a [[link]] clicked: the Codex at that entry, over the briefing (its own Codex, as the game's sits
## beneath). In the editor's preview there is no game to build the Codex from, so the name shows instead.
var codex: CodexWindow = null
var hud_ref = null   # (the game's HUD, for the Codex's unit pictures)
var _link_click := false

func _link(meta) -> void:
	_link_click = true
	var m := str(meta)
	if not m.begins_with("codex:"):
		return
	if game == null:
		prompt.text = "(the Codex would open at: %s)" % m.substr(6)
		prompt.modulate.a = 1.0
		return
	if codex == null:
		codex = CodexWindow.new()
		add_child(codex)
		codex.setup(game, hud_ref)
	codex.open_to(m.substr(6))


## A click on the words: the rest of the line at once; once it is all shown, the next line.
func skip_ahead() -> void:
	if opening != "":   # (a key sends the level's name up at once; the picture has its two seconds)
		if opening == "name":
			open_t = SHOW_NAME
		return
	if done:
		return
	if shown < talk.get_total_character_count():
		shown = talk.get_total_character_count()
		talk.visible_characters = -1
	else:
		_next_line()


func _gui_input(e: InputEvent) -> void:   # (a click anywhere on the screen moves on too)
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		skip_ahead()


func _exit() -> void:
	set_process(false)
	exited.emit()
	queue_free()


func _start() -> void:
	set_process(false)
	started.emit()
	queue_free()


func _input(e: InputEvent) -> void:   # (the game behind waits: no keys reach it)
	if e is InputEventKey and e.pressed:
		if codex != null and codex.visible:   # (the Codex open over the briefing has the keys)
			if e.keycode == KEY_ESCAPE:
				codex.hide()
				get_viewport().set_input_as_handled()
			return
		if e.keycode == KEY_ESCAPE:
			_exit()
		elif not e.echo:   # (0.46.3: any key: the rest of the line, then the next line)
			skip_ahead()
		get_viewport().set_input_as_handled()
