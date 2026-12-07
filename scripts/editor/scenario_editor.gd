extends Node2D
## 0.23.0: the scenario editor (developers only: left out of the game's exports, export_presets.cfg exclude_filter).
## Open it with `godot --path . -- --editor`, or open scenes/editor.tscn in Godot and press F6.
##
## Step 3 of the scenario plan (the project's scenario-editor-plan): make an island (seed, provinces, shape,
## peninsulas, coves, trees, lakes), name the scenario, open and save res://scenarios/<id>.json, undo and redo, and
## Test Play (the game plays it; Return to main menu comes back here). The map is a paused preview game of the
## scenario, everything revealed: what a player will see at the start. Painting and setup tools come in step 4.
##
## Mouse: wheel zooms, right or middle drag pans (arrows and WASD too). Ctrl+Z / Ctrl+Y: undo / redo. Ctrl+S: save.

const UNDO_MAX := 40
const SCENE := "res://scenes/editor.tscn"
const TEST_PATH := "user://editor_test_play.json"
const KINDS := ["challenge", "campaign"]

## (kept while Test Play runs the game scene, so the editor comes back as it was)
static var kept := {}

var save_dir := Scenario.DIR   # (tests point it elsewhere)
var play_scene := "res://scenes/main.tscn"   # (tests: "" plays nothing)

var sc := {}
var undo := []
var redo := []
var dirty := false
var map_rev := 0       # (the map changed: the preview is made again)
var shown_rev := -1
var preview: Game

var map: MapView
var cam: Camera2D
var ui: CanvasLayer
var panel: VBoxContainer
var status: Label
var hover: Label
var problems: Label
var f_seed: LineEdit
var f_provs: SpinBox
var f_shape: OptionButton
var f_opt := {}          # pens, coves, trees, lakes -> SpinBox
var f_id: LineEdit
var f_title: LineEdit
var f_kind: OptionButton
var f_blurb: TextEdit
var f_open: OptionButton
var dragging := false


func _ready() -> void:
	Settings.load_all()
	Settings.apply(get_tree())
	Fonts.apply()
	UiSkin.apply(ThemeDB.get_project_theme())
	RenderingServer.set_default_clear_color(Color("#2f6f8f"))
	map = MapView.new()
	map.no_clouds = true
	add_child(map)
	cam = Camera2D.new()
	add_child(cam)
	cam.make_current()
	_build_ui()
	if not kept.is_empty():   # back from Test Play
		sc = kept.sc
		undo = kept.undo
		redo = kept.redo
		dirty = kept.dirty
		kept = {}
		_refresh(true)
		_say("Back from Test Play.")
	else:
		_new_scenario(false)
	for a in OS.get_cmdline_user_args():   # pictures: --editor --shot=<png> (--provs=N: that size of island)
		if a.begins_with("--provs="):
			f_provs.value = int(a.substr(8))
			f_seed.text = "harbor7"
			make_island(f_seed.text)
		if a.begins_with("--shot="):
			_shot.call_deferred(a.substr(7))


func _shot(path: String) -> void:
	for i in 12:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(path)
	get_tree().quit()


# =================================================================================================================
# the panel

func _build_ui() -> void:
	ui = CanvasLayer.new()
	add_child(ui)
	var bg := PanelContainer.new()
	bg.position = Vector2(8, 8)
	bg.custom_minimum_size = Vector2(340, 0)
	ui.add_child(bg)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(340, get_viewport_rect().size.y - 16)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	bg.add_child(scroll)
	panel = VBoxContainer.new()
	panel.add_theme_constant_override("separation", 6)
	panel.custom_minimum_size = Vector2(320, 0)
	scroll.add_child(panel)
	_head("Scenario Editor", 24)

	var files := HBoxContainer.new()
	files.add_child(_button("New", func(): _new_scenario(true), "A new scenario (Undo brings this one back)"))
	files.add_child(_button("Save", _save, "Save to res://scenarios/<id>.json (Ctrl+S)"))
	files.add_child(_button("Undo", _undo, "Ctrl+Z"))
	files.add_child(_button("Redo", _redo, "Ctrl+Y"))
	panel.add_child(files)
	var op := HBoxContainer.new()
	f_open = OptionButton.new()
	f_open.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	op.add_child(f_open)
	op.add_child(_button("Open", _open, "Open the scenario chosen (Undo brings this one back)"))
	panel.add_child(op)
	_fill_open()

	_head("Island", 19)
	var sr := HBoxContainer.new()
	f_seed = LineEdit.new()
	f_seed.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	f_seed.placeholder_text = "seed"
	sr.add_child(f_seed)
	sr.add_child(_button("🎲", func(): f_seed.text = _random_seed(), "A random seed"))
	_row("Seed", sr)
	f_provs = _spin(RealmGen.MIN_PROVS, RealmGen.MAX_PROVS, 199)
	_row("Provinces", f_provs)
	f_shape = OptionButton.new()
	for s in StartScreen.SHAPES:
		f_shape.add_item(s[1])
		f_shape.set_item_tooltip(f_shape.item_count - 1, s[2])
	_row("Shape", f_shape)
	for k in [["pens", "Peninsulas", 0, 5, 2], ["coves", "Coves", 0, 5, 2], ["trees", "Trees", 0, 5, 0], ["lakes", "Lakes (−1: auto)", -1, 5, -1]]:
		f_opt[k[0]] = _spin(k[2], k[3], k[4])
		_row(k[1], f_opt[k[0]])
	panel.add_child(_button("Make this island", _generate, "A new island from these settings; the scenario's setup on the old one goes (Undo brings it back)"))

	_head("Scenario", 19)
	f_id = _edit("id: the file's name", func(t): _set_meta("id", t.strip_edges()))
	_row("Id", f_id)
	f_title = _edit("what players see", func(t): _set_meta("title", t))
	_row("Title", f_title)
	f_kind = OptionButton.new()
	for k in KINDS:
		f_kind.add_item(k.capitalize())
	f_kind.item_selected.connect(func(i): _set_meta("kind", KINDS[i]))
	_row("Kind", f_kind)
	f_blurb = TextEdit.new()
	f_blurb.custom_minimum_size = Vector2(0, 80)
	f_blurb.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	f_blurb.placeholder_text = "A line or two for the scenario list"
	f_blurb.focus_exited.connect(func(): _set_meta("blurb", f_blurb.text))
	panel.add_child(_label("Blurb", 15))
	panel.add_child(f_blurb)

	_head("Problems", 19)
	problems = _label("", 14)
	problems.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	problems.custom_minimum_size = Vector2(320, 0)
	panel.add_child(problems)
	panel.add_child(_button("Test Play", _test_play, "Play this scenario in the game (saved to a test file first); Return to main menu comes back here"))
	status = _label("", 15)
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status.custom_minimum_size = Vector2(320, 0)
	panel.add_child(status)

	hover = _label("", 18)
	hover.add_theme_color_override("font_outline_color", Color.BLACK)
	hover.add_theme_constant_override("outline_size", 5)
	hover.position = Vector2(360, 12)
	ui.add_child(hover)


func _head(t: String, size: int) -> void:
	var l := _label(t, size)
	l.add_theme_color_override("font_color", Color("#f6d97b"))
	panel.add_child(l)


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


func _row(t: String, c: Control) -> void:
	var h := HBoxContainer.new()
	var l := _label(t, 15)
	l.custom_minimum_size = Vector2(120, 0)
	h.add_child(l)
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(c)
	panel.add_child(h)


func _spin(lo: int, hi: int, v: int) -> SpinBox:
	var s := SpinBox.new()
	s.min_value = lo
	s.max_value = hi
	s.step = 1
	s.value = v
	return s


func _edit(ph: String, f: Callable) -> LineEdit:
	var e := LineEdit.new()
	e.placeholder_text = ph
	e.text_submitted.connect(func(t): f.call(t))
	e.focus_exited.connect(func(): f.call(e.text))
	return e


func _fill_open() -> void:
	f_open.clear()
	for p in Scenario.list(save_dir):
		f_open.add_item(p.get_file().get_basename())
		f_open.set_item_metadata(f_open.item_count - 1, p)
	if f_open.item_count == 0:
		f_open.add_item("(no scenarios yet)")
		f_open.disabled = true
	else:
		f_open.disabled = false


func _say(t: String) -> void:
	status.text = t


# =================================================================================================================
# the scenario

## Every change goes through here: the scenario as it was goes on the undo stack.
func _change(f: Callable, map_changed := false) -> void:
	undo.append(sc.duplicate(true))
	if undo.size() > UNDO_MAX:
		undo.pop_front()
	redo.clear()
	f.call()
	dirty = true
	_refresh(map_changed)


func _undo() -> void:
	if undo.is_empty():
		_say("Nothing to undo.")
		return
	redo.append(sc)
	sc = undo.pop_back()
	dirty = true
	_refresh(true)


func _redo() -> void:
	if redo.is_empty():
		_say("Nothing to redo.")
		return
	undo.append(sc)
	sc = redo.pop_back()
	dirty = true
	_refresh(true)


func _new_scenario(keep_old: bool) -> void:
	var seed := _random_seed()
	f_seed.text = seed
	var make := func():
		sc = Scenario.make("new_scenario", seed, int(f_provs.value), _opts())
		sc.title = "New scenario"
	if keep_old:
		_change(make, true)
	else:
		make.call()
		_refresh(true)
	dirty = false
	_say("A new scenario on island \"%s\"." % seed)


func _generate() -> void:
	var seed := f_seed.text.strip_edges()
	if seed == "":
		seed = _random_seed()
		f_seed.text = seed
	_say("Making the island…")
	await get_tree().process_frame
	make_island(seed)


## A new island from the panel's settings in place of the scenario's (its name and switches stay). Returns whether
## one came out.
func make_island(seed: String) -> bool:
	var t0 := Time.get_ticks_msec()
	var fresh := Scenario.make(sc.id, seed, int(f_provs.value), _opts())
	if fresh.is_empty():
		_say("No island came out of seed \"%s\" with these settings: try another seed." % seed)
		return false
	_change(func():
		var keep := {"id": sc.id, "title": sc.title, "kind": sc.kind, "blurb": sc.blurb, "switches": sc.switches}
		sc = fresh
		sc.merge(keep, true), true)
	_say("Island \"%s\": %d provinces (%.1f s). The setup on the old island is gone (Undo brings it back)." % [seed, sc.map.provinces.size(), (Time.get_ticks_msec() - t0) / 1000.0])
	return true


func _opts() -> Dictionary:
	var o := {"shape": StartScreen.SHAPES[f_shape.selected][0]}
	for k in f_opt:
		o[k] = int(f_opt[k].value)
	return o


func _set_meta(k: String, v) -> void:
	if sc.get(k) == v:
		return
	_change(func(): sc[k] = v)


func _random_seed() -> String:
	return ["ember", "oak", "river", "banner", "moss", "crown", "lantern", "stone", "harbor", "thistle", "kettle", "saffron"].pick_random() + str(randi_range(1, 999))


## The panel and the map show sc again (the preview is made again when the map may have changed).
func _refresh(map_changed: bool) -> void:
	if map_changed:
		map_rev += 1
	f_id.text = sc.id
	f_title.text = sc.title
	f_kind.selected = maxi(0, KINDS.find(sc.kind))
	f_blurb.text = sc.blurb
	f_seed.text = str(sc.map.get("seed", f_seed.text))
	f_provs.set_value_no_signal(sc.map.provinces.size())
	var why := Scenario.check(sc)
	problems.text = "None: it can be played." if why.is_empty() else "• " + "\n• ".join(why)
	problems.add_theme_color_override("font_color", Color("#9be29b") if why.is_empty() else Color("#ffb4a8"))
	if shown_rev != map_rev:
		shown_rev = map_rev
		_show_preview()
	get_window().title = "Realmlings Scenario Editor: %s%s" % [sc.id, " *" if dirty else ""]


## The paused, fully revealed game the scenario starts as (with no start for Player 1 the game picks one, and the
## status says so).
func _show_preview() -> void:
	var s2: Dictionary = sc.duplicate(true)
	var quests := Game.QUESTS
	Game.QUESTS = false
	preview = Scenario.start(s2)
	Game.QUESTS = quests
	preview.paused = true
	preview.reveal_all = true
	preview.compute_fog()
	Game.LOCAL = preview.view_seat
	Art.player_race = preview.race()
	map.set_game(preview)
	var b := map.bounds()
	cam.position = b.get_center()
	var vp := get_viewport_rect().size
	var z := minf((vp.x - 360) / b.size.x, vp.y / b.size.y) * 0.9
	cam.zoom = Vector2(z, z)
	cam.offset = Vector2(-180 / z, 0)


# =================================================================================================================
# files and Test Play

func _save() -> void:
	var why: String = "" if sc.id != "" and sc.id.validate_filename() == sc.id else "Give the scenario an id first (letters, digits, - and _)."
	if why != "":
		_say(why)
		return
	var path: String = save_dir + sc.id + Scenario.EXT
	DirAccess.make_dir_recursive_absolute(save_dir)
	Scenario.write(path, sc)
	dirty = false
	_fill_open()
	var n := Scenario.check(sc).size()
	_say("Saved %s.%s" % [path, "" if n == 0 else " It has %d problem%s to fix before it can be played." % [n, "" if n == 1 else "s"]])
	_refresh(false)


func _open() -> void:
	if f_open.disabled or f_open.selected < 0:
		return
	var path: String = f_open.get_item_metadata(f_open.selected)
	var got := Scenario.read(path)
	if got.is_empty():
		_say("Couldn't read %s." % path)
		return
	_change(func(): sc = got, true)
	dirty = false
	_refresh(false)
	_say("Opened %s." % path)


func _test_play() -> void:
	var why := Scenario.check(sc)
	if not why.is_empty():
		_say("Fix the problems first.")
		return
	Scenario.write(TEST_PATH, sc)
	kept = {"sc": sc, "undo": undo, "redo": redo, "dirty": dirty}
	Scenario.test_play = TEST_PATH
	if play_scene != "":
		get_tree().change_scene_to_file(play_scene)


# =================================================================================================================
# the camera and the mouse

func _unhandled_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton:
		if ev.button_index == MOUSE_BUTTON_WHEEL_UP and ev.pressed:
			_zoom(1.15, ev.position)
		elif ev.button_index == MOUSE_BUTTON_WHEEL_DOWN and ev.pressed:
			_zoom(1.0 / 1.15, ev.position)
		elif ev.button_index in [MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]:
			dragging = ev.pressed
	elif ev is InputEventMouseMotion:
		if dragging:
			cam.position -= ev.relative / cam.zoom.x
		var p := map.province_at(get_global_mouse_position())
		if p >= 0 and preview != null:
			var P: Dictionary = sc.map.provinces[p]
			hover.text = "#%d %s · %s%s" % [p, preview.prov_name(p), P.get("terrain", "?"), "  (locked name)" if sc.map.names.has(p) else ""]
		else:
			hover.text = ""
	elif ev is InputEventKey and ev.pressed and not ev.echo and ev.ctrl_pressed:
		if ev.keycode == KEY_Z:
			_undo()
		elif ev.keycode == KEY_Y:
			_redo()
		elif ev.keycode == KEY_S:
			_save()


func _zoom(by: float, at: Vector2) -> void:
	var before := get_global_mouse_position()
	cam.zoom = (cam.zoom * by).clamp(Vector2(0.03, 0.03), Vector2(3, 3))
	cam.force_update_scroll()
	cam.position += before - get_global_mouse_position()


func _process(dt: float) -> void:
	var pan := Vector2.ZERO
	if not (get_viewport().gui_get_focus_owner() is LineEdit or get_viewport().gui_get_focus_owner() is TextEdit or get_viewport().gui_get_focus_owner() is SpinBox):
		if Input.is_key_pressed(KEY_LEFT) or Input.is_key_pressed(KEY_A):
			pan.x -= 1
		if Input.is_key_pressed(KEY_RIGHT) or Input.is_key_pressed(KEY_D):
			pan.x += 1
		if Input.is_key_pressed(KEY_UP) or Input.is_key_pressed(KEY_W):
			pan.y -= 1
		if Input.is_key_pressed(KEY_DOWN) or Input.is_key_pressed(KEY_S) and not Input.is_key_pressed(KEY_CTRL):
			pan.y += 1
	cam.position += pan * 900.0 * dt / cam.zoom.x
