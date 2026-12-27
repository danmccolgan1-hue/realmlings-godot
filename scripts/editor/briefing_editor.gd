class_name BriefingEditor
extends Control
## 0.46.0 (developers only, like the scenario editor; not in the game's exports): the Briefing Editor. A scenario's
## mission briefing: its background, the map intro picture, what each leader says in turn, and the objectives.
## Saves res://scenarios/briefings/<scenario id>.json (Briefing reads it when the scenario starts).
## Open: `godot --path . -- --briefing` or the scenario editor's Briefing button.

## (the scenario to open first: the scenario editor sets it)
static var open_id := ""
static var from_editor := false

var ids := []            # every scenario's id, as in the list
var scen := {}           # id -> the scenario
var cur := ""            # the scenario being briefed
var data := {}           # its briefing
var dirty := false
var body: VBoxContainer
var pick: OptionButton
var status: Label
var preview: Control = null


func _ready() -> void:
	Settings.load_all()
	if Sound.inst == null:   # (0.46.3: the talking sound and music in Preview)
		add_child(Sound.new())
	Fonts.apply()
	UiSkin.apply(ThemeDB.get_project_theme())
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Color("#141821")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var m := MarginContainer.new()
	m.set_anchors_preset(Control.PRESET_FULL_RECT)
	for k in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + k, 18)
	add_child(m)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	m.add_child(col)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	col.add_child(top)
	var t := _label("Briefing Editor", 28)
	t.add_theme_color_override("font_color", Color("#f6d97b"))
	Fonts.title(t)
	top.add_child(t)
	top.add_child(_label("   Scenario:", 18))
	pick = OptionButton.new()
	pick.custom_minimum_size.x = 360
	pick.item_selected.connect(func(i): _load(ids[i]))
	top.add_child(pick)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(sp)
	top.add_child(_button("Preview", _preview, "Play the briefing as the player will see it"))
	top.add_child(_button("Save", _save, "Save to scenarios/briefings/<id>.json (Ctrl+S)"))
	if from_editor:
		top.add_child(_button("Back to the Scenario Editor", _back, "Back to the level editor"))
	status = _label("", 16)
	col.add_child(status)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(scroll)
	body = VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 10)
	scroll.add_child(body)
	for p in Scenario.list():
		var s := Scenario.read(p)
		if not s.is_empty():
			ids.append(str(s.id))
			scen[str(s.id)] = s
			pick.add_item("%s  (%s)" % [str(s.get("title", s.id)), s.id])
	if ids.is_empty():
		body.add_child(_label("No scenarios yet: make one in the Scenario Editor first, and save it.", 20))
		return
	var first := ids.find(open_id)
	pick.select(maxi(0, first))
	_load(ids[maxi(0, first)])
	for a in OS.get_cmdline_user_args():   # (pictures: --briefing --preview --shot=<png>)
		if a == "--preview":
			_preview.call_deferred()
		if a.begins_with("--shot="):
			_shot(a.substr(7))


func _shot(path: String) -> void:
	for i in 90:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(path)
	get_tree().quit()


func _load(id: String) -> void:
	if dirty and cur != "" and cur != id:
		_save()
	cur = id
	data = Briefing.read(id)
	if data.is_empty():
		data = {"id": id, "title": "", "bg": "", "intro": "", "objectives": "", "lines": []}
	data.id = id
	dirty = false
	_fill()
	_say("Briefing for %s%s." % [id, "" if FileAccess.file_exists(Briefing.DIR + id + ".json") else " (new: nothing saved yet)"])


func _change(f: Callable, refill := true) -> void:
	f.call()
	dirty = true
	if refill:
		_fill.call_deferred()


func _fill() -> void:
	UiKit.clear(body)
	var S: Dictionary = scen.get(cur, {})
	_head("The screen")
	_row("Title", _edit("the scenario's own (%s)" % str(S.get("title", "")), str(data.get("title", "")), func(x): _change(func(): data.title = x, false)))
	var bgs := [["", "(none yet: a dark war table stands in)"]] + Briefing.backgrounds().map(func(f): return [f, f])
	_row("Background", _options(bgs, str(data.get("bg", "")), func(x): _change(func(): data.bg = x, false)))
	_note("Backgrounds are pictures in assets/art/briefings/ (1920 x 1080). Drop one in and it shows up here.")
	var intros := [["", "(none: straight to the briefing)"]] + Briefing.backgrounds().map(func(f): return [f, f])
	_row("Map intro", _options(intros, str(data.get("intro", "")), func(x): _change(func(): data.intro = x, false)))
	_note("A map picture shown first, slowly revealed from the dark, before the briefing (a click or a key skips it). Also from assets/art/briefings/.")
	var mk := HBoxContainer.new()
	mk.add_theme_constant_override("separation", 8)
	var mk0: Array = data.get("mark", [0.5, 0.5])
	var mx := _spin(0, 100, int(round(float(mk0[0]) * 100)))
	var my := _spin(0, 100, int(round(float(mk0[1]) * 100)))
	mx.prefix = "across %"
	my.prefix = "down %"
	mx.custom_minimum_size.x = 170
	my.custom_minimum_size.x = 170
	var mark_set := func(_v):
		_change(func(): data.mark = [mx.value / 100.0, my.value / 100.0], false)
	mx.value_changed.connect(mark_set)
	my.value_changed.connect(mark_set)
	mk.add_child(mx)
	mk.add_child(my)
	mk.add_child(_button("No marker", func(): _change(func(): data.erase("mark")), "No 'you are here' marker on the map intro"))
	_row("You are here", mk)
	_note("Where the player's marker glows on the map intro, as a share of the picture's width and height.")
	_head("Objectives (lower left)")
	var ob := TextEdit.new()
	ob.text = str(data.get("objectives", ""))
	ob.placeholder_text = "Empty: the scenario's main quests are listed."
	ob.custom_minimum_size = Vector2(0, 110)
	ob.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	ob.text_changed.connect(func(): _change(func(): data.objectives = ob.text, false))
	body.add_child(ob)
	var qs: Array = S.get("quests", []).filter(func(q): return str(q.get("kind", "main")) == "main")
	if not qs.is_empty():
		body.add_child(_button("Fill in from the scenario's main quests", func(): _change(func():
			data.objectives = "\n".join(qs.map(func(q): return "• " + str(q.get("title", ""))))), "Write them in, to change as you like"))
	_head("What is said, in turn")
	var me := Briefing.lead_of(S)
	_note("The player's leader (%s) stands on the left all through; whoever else speaks shows on the right, only while they speak. Each line types out a letter every 0.025 s, then the next speaker starts after a short pause. Write [[Reliquary]] to make a gold link that opens the Codex at Reliquary, or [[Reliquary|a Reliquary]] to show other words." % (Briefing.leader_name(me) if me != "" else "none chosen: tick one in the Scenario Editor's Players tab; the first ticked is used"))
	var who := [["", "Narrator (no portrait)"]]
	for rc in Scenario.RACES:
		who += Scenario.leaders_of(rc)
	var lines: Array = data.lines
	for j in lines.size():
		var ln: Dictionary = lines[j]
		var box := PanelContainer.new()
		var st := StyleBoxFlat.new()
		st.bg_color = Color(1, 1, 1, 0.05)
		st.set_corner_radius_all(6)
		st.set_content_margin_all(10)
		box.add_theme_stylebox_override("panel", st)
		body.add_child(box)
		var v := VBoxContainer.new()
		box.add_child(v)
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 8)
		v.add_child(h)
		var side := "left" if str(ln.get("speaker", "")) == me and me != "" else "right" if str(ln.get("speaker", "")) != "" else "middle"
		h.add_child(_label("%d." % (j + 1), 20))
		var o := _options(who, str(ln.get("speaker", "")), func(x): _change(func(): lines[j].speaker = x))
		o.custom_minimum_size.x = 380
		o.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		h.add_child(o)
		h.add_child(_label("(on the %s)" % side if side != "middle" else "(no portrait)", 15))
		var sp := Control.new()
		sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(sp)
		if j > 0:
			h.add_child(_button("↑", func(): _change(func():
				var x = lines[j]
				lines[j] = lines[j - 1]
				lines[j - 1] = x), "Earlier"))
		if j < lines.size() - 1:
			h.add_child(_button("↓", func(): _change(func():
				var x = lines[j]
				lines[j] = lines[j + 1]
				lines[j + 1] = x), "Later"))
		h.add_child(_button("✗", func(): _change(func(): lines.remove_at(j)), "Take this line out"))
		var te := TextEdit.new()
		te.text = str(ln.get("text", ""))
		te.placeholder_text = "what they say"
		te.custom_minimum_size = Vector2(0, 80)
		te.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
		te.text_changed.connect(func(): _change(func(): lines[j].text = te.text, false))
		v.add_child(te)
	var add := HBoxContainer.new()
	add.add_theme_constant_override("separation", 8)
	add.add_child(_button("+ A line for the player's leader", func(): _change(func(): lines.append({"speaker": me, "text": ""})), "Your leader speaks (left)"))
	var last_other := ""
	for ln in lines:
		if str(ln.get("speaker", "")) != me and str(ln.get("speaker", "")) != "":
			last_other = str(ln.speaker)
	add.add_child(_button("+ A reply", func(): _change(func(): lines.append({"speaker": last_other, "text": ""})), "Someone answers (right); pick who"))
	add.add_child(_button("+ Narrator", func(): _change(func(): lines.append({"speaker": "", "text": ""})), "Words with no portrait"))
	body.add_child(add)


func _save() -> void:
	if cur == "":
		return
	if Briefing.write(data):
		dirty = false
		_say("Saved scenarios/briefings/%s.json." % cur)
	else:
		_say("Couldn't save the briefing.")


func _preview() -> void:
	if preview != null:
		return
	var layer := CanvasLayer.new()
	layer.layer = 50
	add_child(layer)
	var S: Dictionary = scen.get(cur, {})
	var show_brief := func():
		var b := Briefing.new(data, S, null, false)
		b.started.connect(func():
			layer.queue_free()
			preview = null)
		b.exited.connect(func():
			layer.queue_free()
			preview = null)
		layer.add_child(b)
		preview = b
	if str(data.get("intro", "")) != "":
		var it := BriefingIntro.new(data)
		it.finished.connect(show_brief)
		layer.add_child(it)
		preview = it
	else:
		show_brief.call()


func _back() -> void:
	if dirty:
		_save()
	from_editor = false
	get_tree().change_scene_to_file(Scenario.EDITOR_SCENE)


func _unhandled_key_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and e.ctrl_pressed and e.keycode == KEY_S:
		_save()


func _say(t: String) -> void:
	status.text = t


# --- little builders ---

func _head(t: String) -> void:
	var l := _label(t, 22)
	l.add_theme_color_override("font_color", Color("#f6d97b"))
	body.add_child(HSeparator.new())
	body.add_child(l)


func _note(t: String) -> void:
	var l := _label(t, 15)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_color_override("font_color", Color("#c9c2ae"))
	body.add_child(l)


func _row(t: String, c: Control) -> void:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	var l := _label(t, 18)
	l.custom_minimum_size.x = 160
	h.add_child(l)
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(c)
	body.add_child(h)


func _label(t: String, size := 16) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", size)
	return l


func _button(t: String, f: Callable, tip := "") -> Button:
	var b := Button.new()
	b.text = t
	b.tooltip_text = tip
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(f)
	return b


func _edit(ph: String, text: String, f: Callable) -> LineEdit:
	var e := LineEdit.new()
	e.placeholder_text = ph
	e.text = text
	e.text_changed.connect(func(t): f.call(t))
	return e


func _spin(lo: int, hi: int, v: int) -> SpinBox:
	var s := SpinBox.new()
	s.min_value = lo
	s.max_value = hi
	s.value = maxi(lo, v)
	return s


func _options(items: Array, cur_v, f: Callable) -> OptionButton:
	var o := OptionButton.new()
	o.fit_to_longest_item = false
	o.clip_text = true
	for it in items:
		o.add_item(str(it[1]))
		o.set_item_metadata(o.item_count - 1, it[0])
		if str(it[0]) == str(cur_v):
			o.select(o.item_count - 1)
	o.item_selected.connect(func(i): f.call(o.get_item_metadata(i)))
	return o
