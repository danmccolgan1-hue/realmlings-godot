extends Node2D
## The scenario editor (developers only: left out of the game's exports, export_presets.cfg exclude_filter).
## Open it with `godot --path . -- --editor`, or open scenes/editor.tscn in Godot and press F6.
##
## Steps 3 and 4 of the scenario plan (the project's scenario-editor-plan). Tabs:
##   Scenario  the island (seed, provinces, shape, peninsulas, coves, trees, lakes), id, title, kind, blurb, the
##             problems, Test Play (the game plays it; Return to main menu comes back here)
##   Map       tools: terrain (drag to paint), variant, border, name (and lock), unique places and their guards
##   Players   Player 1 (race, the leaders allowed, nation, start) and the computer nations (race, leader,
##             difficulty, nation, start)
##   Setup     for a chosen player: settlements, buildings, armies, workers, exploring, erasing; stock, research;
##             wars and alliances
##   Switches  quests, stars, relics, bandit waves, monsters, the boss, ruins, computer diplomacy
## The map is a paused preview game of the scenario, everything revealed: what a player sees at the start.
## Mouse: left click uses the tool (Select: just picks the province); wheel zooms; right or middle drag pans (arrows
## and WASD too). Ctrl+Z / Ctrl+Y: undo / redo. Ctrl+S: save. Esc: back to Select.

const UNDO_MAX := 40
const SCENE := "res://scenes/editor.tscn"
const TEST_PATH := "user://editor_test_play.json"
const KINDS := ["challenge", "campaign"]
const TERRAINS := ["grassland", "forest", "swamp", "desert"]
const BORDERS := [["open", "Open"], ["trees", "Trees"], ["mountains", "Mountains"], ["ruins", "Ruins"], ["palms", "Palms"]]
const UNIQUES := [["death", "Death Mountain"], ["oasis", "Desert Oasis"], ["heart", "Heart of the Forest"]]
const UQ_RING := {"death": ["", "mountains"], "oasis": ["desert", "palms"], "heart": ["forest", "trees"]}
const SWITCH_TEXT := {"quests": "Quests (the Reliquary, quest items)", "stars": "Falling stars", "relics": "Relics to dig up (Lost Armaments)",
	"bandit_waves": "Bandit waves", "monsters": "Monsters and Bandit Gangs at the start", "boss": "The boss",
	"ruins": "Ruins, set pieces and travelers", "ai_diplomacy": "Computer offers, requests and demands"}
const STAGE_TEXT := [[0, "Outpost"], [1, "Fort"]]

## (kept while Test Play runs the game scene, so the editor comes back as it was)
static var kept := {}

var save_dir := Scenario.DIR   # (tests point it elsewhere)
var play_scene := "res://scenes/main.tscn"   # (tests: "" plays nothing)

var sc := {}
var undo := []
var redo := []
var dirty := false
var preview: Game
var fitted := ""       # (the island the camera was fitted to: seed and size)

# the tool and its settings
var tool := "select"
var selected := -1
var painting := {}     # (provinces dragged over with the terrain brush, painted on release)
var t_terrain := "grassland"
var t_variant := "on"
var t_border := "trees"
var t_unique := "death"
var start_for := 1
var for_player := 1
var t_stage := 0
var t_building := "farm"
var t_design := "d-sword"
var t_count := 5
var t_caster_count := 1   # 0.47.10
var arm_race := "realm"   # 0.47.10: the Armory tab: whose soldiers, and the game's Armory window over a bare game with all gear open
var arm_games := {}
var arm_win: ArmoryWindow
var arm_hud: Hud
var t_civ := "mason"
var t_gang_design := "d-sword"   # 0.45.1: a Bandit Gang placed by hand: its soldiers, how many, what it drops
var t_gang_count := 4
var t_gang_drop := ""
var t_hold := ""                # 0.47.20: what a placed Reliquary holds
var t_reserve := 1               # 0.47.9: a plot kept for a trigger, or given back
var t_gang_undead := false   # 0.47.8: Ghouls; and the creatures
var t_mob := "ent"
var t_mob_count := 3
var t_dig := {"item": "", "gold": 0, "wood": 0, "food": 0, "tech": "", "shown": false}   # a dig site placed by hand
var research_win: Control = null   # the full-screen research picker
var panel_bg: PanelContainer = null   # 0.45.13: the editor's panel (Expand makes it fill the screen, larger)
var expanded := false
var expand_btn: Button = null
const EXPAND_SCALE := 1.3
var tab_boxes: Array[VBoxContainer] = []
var trig_win: Control = null       # 0.45.12: the Triggers window: a tab per trigger, its causes and effects side by side
var trig_tabs: TabContainer = null
var trig_sel := 0
var trig_force := -1   # (the tab to show after the next refill)
var r_mode := "shut"               # what a click there marks: "shut" (never) or "start" (researched at the start)
var r_btns := {}                   # tech id -> its button there
var r_say: Label = null             # (0.47.13: what was copied where)

var map: MapView
var overlay: Node2D
var cam: Camera2D
var ui: CanvasLayer
var panel: VBoxContainer
var tabs: TabContainer
var tab_players: VBoxContainer
var tab_setup: VBoxContainer
var tab_switches: VBoxContainer
var tab_quests: VBoxContainer
var tab_triggers: VBoxContainer
var tab_armory: VBoxContainer      # 0.47.10: the scenario's own soldiers
var tab_ai: VBoxContainer          # 0.47.9: the AI behaviors
var beh_open := 0                  # (the one laid open)
var beh_pick := {}                 # (the land being picked on the map for one: {"i", "key": want | avoid | guard})
var trig_compact := false          # 0.47.9: the Triggers window's Arrange mode: a line for each cause and effect, to drag
var list_win: Control = null       # 0.47.13: the Triggers List
var quick := {}                    # (the kinds in the "+ Add" lists: {"causes": [], "effects": []}, read from quick_path)
var gray_check: Texture2D = null
var listen: AudioStreamPlayer = null
var committing := false            # (0.47.14: a text box is giving its text: _typed)
var quick_path := "user://editor_lists.json"
var trig_scroll := {}              # (how far each trigger's causes and effects were scrolled: "id:causes" -> pixels)
var tab_scroll := {}               # (and the panel's tabs)
var trig_build := 0                # (which filling of the Triggers window is the newest)
var pick := {}           # (a trigger's Pick: the cause or effect waiting for a province click)
var tab_map: VBoxContainer
var status: Label
var hover: Label
var problems: Label
var sel_info: Label
var f_seed: LineEdit
var f_provs: SpinBox
var f_shape: OptionButton
var f_opt := {}          # pens, coves, trees, lakes -> SpinBox
var f_id: LineEdit
var f_title: LineEdit
var f_kind: OptionButton
var f_blurb: TextEdit
var f_order: SpinBox
var f_needs: LineEdit
var f_after: OptionButton   # 0.47.6: the mission and the choice in it that open this one
var after_list := []        # [[text, {mission, what, answer}]]: every campaign mission and answer there is
var f_open: OptionButton
var f_name: LineEdit
var tool_btns := {}      # tool -> Button (toggles in one group)
var group := ButtonGroup.new()
var dragging := false
var lefting := false
var rebuild_queued := false
var tab_shape: VBoxContainer
var shape_from := []      # (split: [province, point]; merge: [province])
var coast_pick := []      # 0.47.7: (the coast borders clicked for new land: [[u, v]])
var river_path := []      # (corners clicked for a new river)
var corner_drag := -1     # (the corner being moved)
var drag_to := Vector2.ZERO
const SHAPE_TOOLS := ["corner", "split", "merge", "sink", "lake", "raise", "raisealong", "grow", "shrink", "river", "unriver"]


func _ready() -> void:
	Settings.load_all()
	Settings.apply(get_tree())
	Fonts.apply()
	UiSkin.apply(ThemeDB.get_project_theme())
	RenderingServer.set_default_clear_color(Color("#2f6f8f"))
	map = MapView.new()
	map.no_clouds = true
	add_child(map)
	overlay = Node2D.new()
	overlay.z_index = 50
	overlay.draw.connect(_draw_overlay)
	add_child(overlay)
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
	for a in OS.get_cmdline_user_args():   # pictures: --editor --shot=<png> (--provs=N: that size of island; --tab=N)
		if a.begins_with("--provs="):
			f_provs.value = int(a.substr(8))
			make_island("harbor7")
		if a.begins_with("--tab="):
			tabs.current_tab = int(a.substr(6))
		if a.begins_with("--tool="):
			_set_tool(a.substr(7))
		if a.begins_with("--load="):   # (pictures: a scenario file to open)
			var got := Scenario.read(a.substr(7))
			if not got.is_empty():
				sc = got
				_refresh(false)
		if a == "--expand":   # (pictures: the panel expanded)
			_set_expanded.call_deferred(true)
		if a == "--triggers":   # (pictures: the Triggers window)
			_open_triggers.call_deferred(0)
		if a == "--research":   # (pictures: the research picker)
			_open_research.call_deferred()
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
	bg.custom_minimum_size = Vector2(430, get_viewport_rect().size.y - 16)
	ui.add_child(bg)
	panel_bg = bg
	panel = VBoxContainer.new()
	panel.add_theme_constant_override("separation", 6)
	bg.add_child(panel)
	_head(panel, "Scenario Editor", 24)
	var files := HBoxContainer.new()
	files.add_child(_button("New", func(): _new_scenario(true), "A new scenario (Undo brings this one back)"))
	files.add_child(_button("Save", _save, "Save to res://scenarios/<id>.json (Ctrl+S)"))
	files.add_child(_button("Undo", _undo, "Ctrl+Z"))
	files.add_child(_button("Redo", _redo, "Ctrl+Y"))
	files.add_child(_button("Test Play", _test_play, "Play this scenario in the game; Return to main menu comes back here"))
	panel.add_child(files)
	var more := HBoxContainer.new()
	more.add_child(_button("Briefing Editor", _open_briefing, "The mission briefing before this scenario (saves the scenario first)"))
	var fsp := Control.new()
	fsp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	more.add_child(fsp)
	expand_btn = _button("Expand", func(): _set_expanded(not expanded), "The panel fills the screen with larger text, easier to read (Shrink gives the map back)")
	more.add_child(expand_btn)
	panel.add_child(more)
	var op := HBoxContainer.new()
	f_open = OptionButton.new()
	f_open.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	op.add_child(f_open)
	op.add_child(_button("Open", _open, "Open the scenario chosen (Undo brings this one back)"))
	panel.add_child(op)
	_fill_open()
	tabs = TabContainer.new()
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tabs.custom_minimum_size = Vector2(414, 0)
	panel.add_child(tabs)
	_build_scenario_tab(_tab("Scenario"))
	tab_map = _tab("Map")
	_build_map_tab(tab_map)
	tab_shape = _tab("Shape")
	_build_shape_tab(tab_shape)
	tab_players = _tab("Players")
	tab_armory = _tab("Armory")
	tab_setup = _tab("Setup")
	tab_switches = _tab("Switches")
	tab_quests = _tab("Quests")
	tab_triggers = _tab("Triggers")
	tab_ai = _tab("AI")
	status = _label("", 15)
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status.custom_minimum_size = Vector2(360, 0)
	panel.add_child(status)
	hover = _label("", 18)
	hover.add_theme_color_override("font_outline_color", Color.BLACK)
	hover.add_theme_constant_override("outline_size", 5)
	hover.position = Vector2(450, 12)
	ui.add_child(hover)


## 0.45.13: Expand: the panel and its tabs fill the screen, a fifth larger; Shrink puts it back beside the map.
## Choosing a map tool shrinks it, since the map is needed then.
func _set_expanded(on: bool) -> void:
	expanded = on
	var vp := get_viewport_rect().size
	for v in tab_boxes:   # (a wide, readable column; the panel goes solid so the map doesn't show through)
		v.custom_minimum_size.x = 1100 if on else 390
	if on:
		var st := StyleBoxFlat.new()
		st.bg_color = Color(0.08, 0.1, 0.14, 0.985)
		st.set_content_margin_all(10)
		panel_bg.add_theme_stylebox_override("panel", st)
	else:
		panel_bg.remove_theme_stylebox_override("panel")
	if on:
		panel_bg.scale = Vector2(EXPAND_SCALE, EXPAND_SCALE)
		panel_bg.custom_minimum_size = Vector2((vp.x - 16) / EXPAND_SCALE, (vp.y - 16) / EXPAND_SCALE)
		tabs.custom_minimum_size.x = (vp.x - 60) / EXPAND_SCALE
	else:
		panel_bg.scale = Vector2.ONE
		panel_bg.custom_minimum_size = Vector2(430, vp.y - 16)
		tabs.custom_minimum_size.x = 414
	panel_bg.size = panel_bg.custom_minimum_size
	expand_btn.text = "Shrink" if on else "Expand"
	if trig_win != null:
		trig_win.visible = not on and tool != "pick"
	hover.visible = not on


## A tab: a page that scrolls, with a box to fill.
func _tab(title: String) -> VBoxContainer:
	var s := ScrollContainer.new()
	s.name = title
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	tabs.add_child(s)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	v.custom_minimum_size = Vector2(390, 0)
	s.add_child(v)
	tab_boxes.append(v)
	return v


func _build_scenario_tab(v: VBoxContainer) -> void:
	_head(v, "Island", 19)
	var sr := HBoxContainer.new()
	f_seed = LineEdit.new()
	f_seed.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	f_seed.placeholder_text = "seed"
	sr.add_child(f_seed)
	sr.add_child(_button("🎲", func(): f_seed.text = _random_seed(), "A random seed"))
	_row(v, "Seed", sr)
	f_provs = _spin(RealmGen.MIN_PROVS, RealmGen.MAX_PROVS, 199)
	_row(v, "Provinces", f_provs)
	f_shape = OptionButton.new()
	for s in StartScreen.SHAPES:
		f_shape.add_item(s[1])
		f_shape.set_item_tooltip(f_shape.item_count - 1, s[2])
	_row(v, "Shape", f_shape)
	for k in [["pens", "Peninsulas", 0, 5, 2], ["coves", "Coves", 0, 5, 2], ["trees", "Trees", 0, 5, 0], ["lakes", "Lakes (−1: auto)", -1, 5, -1]]:
		f_opt[k[0]] = _spin(k[2], k[3], k[4])
		_row(v, k[1], f_opt[k[0]])
	v.add_child(_button("Make this island", _generate, "A new island from these settings; the scenario's setup on the old one goes (Undo brings it back)"))
	_head(v, "Scenario", 19)
	f_id = _edit("id: the file's name", func(t): _set_meta("id", t.strip_edges()))
	_row(v, "Id", f_id)
	f_title = _edit("what players see", func(t): _set_meta("title", t))
	_row(v, "Title", f_title)
	f_kind = OptionButton.new()
	for k in KINDS:
		f_kind.add_item(k.capitalize())
	f_kind.item_selected.connect(func(i): _set_meta("kind", KINDS[i]))
	_row(v, "Kind", f_kind)
	f_order = _spin(0, 999, 0)
	f_order.tooltip_text = "Its place in the campaign or the challenges (smaller first). A campaign mission opens when the one before it is won."
	f_order.value_changed.connect(func(x): _set_meta("order", int(x)))
	_row(v, "Order", f_order)
	f_needs = _edit("ids, with commas", func(t): _set_meta("needs", Array(t.split(",", false)).map(func(x): return x.strip_edges()).filter(func(x): return x != "")))
	f_needs.tooltip_text = "Scenarios (by id) that must be won before this one opens"
	_row(v, "Needs won", f_needs)
	f_after = OptionButton.new()
	f_after.fit_to_longest_item = false
	f_after.clip_text = true
	f_after.tooltip_text = "A branch of the campaign: this mission opens only after that one is won, with that choice made in it. Missions behind the other answers stay hidden until they are won that way too."
	f_after.item_selected.connect(func(i): _set_meta("after", f_after.get_item_metadata(i)))
	_row(v, "Opens after", f_after)
	f_blurb = TextEdit.new()
	f_blurb.custom_minimum_size = Vector2(0, 80)
	f_blurb.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	f_blurb.placeholder_text = "A line or two for the scenario list"
	f_blurb.focus_exited.connect(func(): _set_meta("blurb", f_blurb.text))
	v.add_child(_label("Blurb", 15))
	v.add_child(f_blurb)
	_head(v, "Problems", 19)
	problems = _label("", 14)
	problems.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	problems.custom_minimum_size = Vector2(330, 0)
	v.add_child(problems)


func _build_map_tab(v: VBoxContainer) -> void:
	_head(v, "Tools", 19)
	v.add_child(_label("Pick a tool, then click provinces on the map. Esc: back to Select.", 14))
	_tool_row(v, "select", "Select", "Click a province to see it and name it")
	var tr := _tool_row(v, "terrain", "Terrain", "Click, or drag over provinces, to paint this terrain")
	tr.add_child(_options(TERRAINS.map(func(t): return [t, t.capitalize()]), t_terrain, func(k): t_terrain = k))
	var vr := _tool_row(v, "variant", "Variant", "The terrain's variant (Meadow, Fae Forest, Bog, Drylands) on, off, or as the island rolled it")
	vr.add_child(_options([["on", "On"], ["off", "Off"], ["rolled", "As rolled"]], t_variant, func(k): t_variant = k))
	var br := _tool_row(v, "border", "Border", "Click near a border to open it or close it with this barrier (rivers stay)")
	br.add_child(_options(BORDERS, t_border, func(k): t_border = k))
	var ur := _tool_row(v, "unique", "Unique place", "Put this place on the province clicked (its borders close round it); its guard is the province next to it that the one way in leads to")
	ur.add_child(_options(UNIQUES + [["guard", "Its guard (click a neighbour)"], ["remove", "Remove (click it)"]], t_unique, func(k): t_unique = k))
	_head(v, "Province", 19)
	sel_info = _label("None picked.", 15)
	sel_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sel_info.custom_minimum_size = Vector2(330, 0)
	v.add_child(sel_info)
	f_name = LineEdit.new()
	f_name.placeholder_text = "a name for it"
	f_name.text_submitted.connect(func(_t): _lock_name())
	_row(v, "Name", f_name)
	var nb := HBoxContainer.new()
	nb.add_child(_button("Lock this name", _lock_name, "The province always has this name (players can still rename it; Reset comes back to this)"))
	nb.add_child(_button("Unlock", _unlock_name, "Back to the name the island gave it"))
	v.add_child(nb)


func _build_shape_tab(v: VBoxContainer) -> void:
	_head(v, "Shapes", 19)
	v.add_child(_wrap("Change the island's shapes. An edit that would leave a shape crossing itself or another, or too small, isn't made. Province numbers can change: starts, settlements, triggers, names and unique places follow.", 14))
	_tool_row(v, "corner", "Move corner", "Drag a corner (where borders or the coast meet) to a new place")
	_tool_row(v, "split", "Split", "Click two points: the line through them cuts the province under the first in two")
	_tool_row(v, "merge", "Merge", "Click a province, then a neighbour: they become one (the first keeps its name and terrain)")
	_tool_row(v, "grow", "Bigger", "Click a province: 10% bigger (its neighbours give the ground)")
	_tool_row(v, "shrink", "Smaller", "Click a province: 10% smaller (its neighbours take the ground)")
	_head(v, "Land and water", 19)
	_tool_row(v, "sink", "Sink to sea", "Click a province on the coast: it goes under the sea")
	_tool_row(v, "lake", "Make a lake", "Click an inland province: it becomes a lake (or part of the lake next to it)")
	_tool_row(v, "raise", "Raise land", "Click the sea near the coast for a new province there, or a lake to make it land again")
	_tool_row(v, "raisealong", "Raise by coast", "Click every coast border the new province should touch (again to let one go), then Finish: it joins all the provinces behind them")
	var cr := HBoxContainer.new()
	cr.add_child(_button("Finish land", _finish_land, "New land against the coast borders clicked"))
	cr.add_child(_button("Clear", func(): coast_pick = []; overlay.queue_redraw(), "Pick the borders again"))
	v.add_child(cr)
	var ir := HBoxContainer.new()
	ir.add_child(_button("Island bigger", func(): _shape_edit(func(): return MapEdit.scale_island(sc, 1.1), "The island is 10% bigger."), "Everything 10% further apart"))
	ir.add_child(_button("Island smaller", func(): _shape_edit(func(): return MapEdit.scale_island(sc, 1.0 / 1.1), "The island is 10% smaller."), "Everything 10% closer together"))
	v.add_child(ir)
	_head(v, "Rivers", 19)
	_tool_row(v, "river", "Draw river", "Click corners along borders, starting on the coast at its mouth; then Finish")
	var rr := HBoxContainer.new()
	rr.add_child(_button("Finish river", _finish_river, "The river along the corners clicked"))
	rr.add_child(_button("Clear", func(): river_path = []; overlay.queue_redraw(), "Start the river again"))
	v.add_child(rr)
	_tool_row(v, "unriver", "Remove river", "Click near a river: it goes (its borders open)")
	_head(v, "Check", 19)
	v.add_child(_button("Check the shapes", _check_shapes, "Every shape and crossing, and provinces armies can't walk to"))


## A shape edit: f returns "" or why it was refused (MapEdit leaves sc as it was then); one Undo each.
func _shape_edit(f: Callable, done: String) -> bool:
	var before := sc.duplicate(true)
	var why: String = f.call()
	if why != "":
		_say("Not done: " + why + ".")
		overlay.queue_redraw()
		return false
	undo.append(before)
	if undo.size() > UNDO_MAX:
		undo.pop_front()
	redo.clear()
	dirty = true
	selected = -1
	fitted = "%s:%d" % [sc.map.get("seed", ""), sc.map.provinces.size()]   # (the camera stays put)
	_refresh(true)
	_say(done)
	return true


## A click with a shape tool at world point at (it needn't be on land).
func _shape_click(at: Vector2) -> void:
	var p := map.province_at(at)
	var reach := 40.0 / cam.zoom.x
	match tool:
		"corner":
			corner_drag = MapEdit.corner_near(sc.map, at, reach)
			drag_to = at
			if corner_drag < 0:
				_say("No corner there: click on one (where borders meet).")
		"split":
			if p < 0:
				return
			if shape_from.is_empty() or shape_from[0] != p:
				shape_from = [p, at]
				_say("Split %s: now click a second point; the line through both cuts it." % _pname(p))
			else:
				var a: Vector2 = shape_from[1]
				shape_from = []
				_shape_edit(func(): return MapEdit.split(sc, p, a, at), "Split in two: the new half is #%d." % sc.map.provinces.size())
		"merge":
			if p < 0:
				return
			if shape_from.is_empty():
				shape_from = [p]
				_say("Merge %s with: click a neighbour." % _pname(p))
			else:
				var a: int = shape_from[0]
				shape_from = []
				if a != p:
					_shape_edit(func(): return MapEdit.merge(sc, a, p), "Merged into #%d." % mini(a, p))
		"sink":
			if p >= 0:
				_shape_edit(func(): return MapEdit.sink(sc, p), "%s went under the sea." % _pname(p))
		"lake":
			if p >= 0:
				_shape_edit(func(): return MapEdit.sink(sc, p, true), "%s is a lake now." % _pname(p))
		"raise":
			_shape_edit(func(): return MapEdit.raise(sc, at), "New land: #%d." % sc.map.provinces.size())
		"raisealong":
			var c := MapEdit.coast_near(sc.map, at, maxf(reach, 150.0))
			if c.is_empty():
				_say("Click on a border between land and sea.")
			else:
				if coast_pick.has(c):
					coast_pick.erase(c)
				else:
					coast_pick.append(c)
				_say("New land along %d coast border%s. Finish when it's done." % [coast_pick.size(), "" if coast_pick.size() == 1 else "s"])
		"grow", "shrink":
			if p >= 0:
				var by := 1.1 if tool == "grow" else 1.0 / 1.1
				_shape_edit(func(): return MapEdit.scale_province(sc, p, by), "%s is %s." % [_pname(p), "bigger" if tool == "grow" else "smaller"])
		"river":
			var v := MapEdit.corner_near(sc.map, at, reach)
			if v < 0:
				_say("Click on a corner (where borders meet).")
			elif river_path.has(v):
				_say("That corner is on the river already.")
			else:
				river_path.append(v)
				_say("River: %d corner%s. Finish when it's done." % [river_path.size(), "" if river_path.size() == 1 else "s"])
		"unriver":
			_shape_edit(func(): return MapEdit.remove_river(sc, at), "The river went.")
	overlay.queue_redraw()


func _corner_done() -> void:
	if corner_drag < 0:
		return
	var v := corner_drag
	corner_drag = -1
	var to := drag_to
	_shape_edit(func(): return MapEdit.move_corner(sc, v, to), "Corner moved.")


func _finish_land() -> void:
	var segs := coast_pick.duplicate()
	if _shape_edit(func(): return MapEdit.raise_along(sc, segs), "New land: #%d." % sc.map.provinces.size()):
		coast_pick = []
		var P: Dictionary = sc.map.provinces.back()
		_say("New land: #%d, next to %s." % [sc.map.provinces.size() - 1, ", ".join(P.nbr.map(func(q): return _pname(int(q))))])


func _finish_river() -> void:
	if river_path.size() < 2:
		_say("Click two corners or more first, starting on the coast.")
		return
	var vs := river_path.duplicate()
	if _shape_edit(func(): return MapEdit.add_river(sc, vs), "A new river."):
		river_path = []


func _check_shapes() -> void:
	var why := MapEdit.problems(sc.map)
	var off := MapEdit.cut_off(sc.map)
	var lines := []
	if why.is_empty():
		lines.append("The shapes are fine.")
	else:
		lines.append("Shapes: " + "; ".join(why) + ".")
	if not off.is_empty():
		lines.append("Armies can't walk to %d province%s from #0: %s." % [off.size(), "" if off.size() == 1 else "s", ", ".join(off.slice(0, 12).map(func(p): return _pname(p)))])
	_say(" ".join(lines))


func _tool_row(v: VBoxContainer, id: String, text: String, tip: String) -> HBoxContainer:
	var h := HBoxContainer.new()
	var b := Button.new()
	b.text = text
	b.toggle_mode = true
	b.button_group = group
	b.tooltip_text = tip
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(120, 0)
	b.button_pressed = tool == id
	b.pressed.connect(func(): _set_tool(id))
	tool_btns[id] = b
	h.add_child(b)
	v.add_child(h)
	return h


func _set_tool(id: String, n := 0) -> void:
	tool = id
	if expanded and id != "select" and expand_btn != null:   # (a map tool needs the map)
		_set_expanded(false)
	if trig_win != null:   # (the Triggers window steps aside while a province is picked, and comes back after)
		trig_win.visible = id != "pick"
	shape_from = []
	corner_drag = -1
	if id != "river":
		river_path = []
	if id != "raisealong":
		coast_pick = []
	if id == "start":
		start_for = n
	if tool_btns.has(id) and is_instance_valid(tool_btns[id]):
		tool_btns[id].button_pressed = true
	_say({"select": "Select: click a province.", "terrain": "Terrain: click or drag over provinces.", "variant": "Variant: click provinces.",
		"border": "Border: click near a border.", "unique": "Unique place: click a province.", "start": "Click Player %d's start." % start_for,
		"settle": "Settlement: click a province (again to remove).", "building": "Building: click one of the player's provinces.",
		"army": "Army: click a province.", "caster": "Casters: click a province.", "civ": "Worker: click a province.", "explore": "Explore: click provinces (again to unexplore).",
		"erase": "Erase: click a province to take away everything set up there.", "pick": "Click the province for the trigger.",
		"corner": "Move corner: drag a corner.", "split": "Split: click two points across a province.", "merge": "Merge: click two neighbouring provinces.",
		"sink": "Sink: click a coastal province.", "lake": "Lake: click an inland province.", "raise": "Raise land: click the sea by the coast, or a lake.",
		"grow": "Bigger: click a province.", "shrink": "Smaller: click a province.", "raisealong": "Raise by coast: click each coast border the land should touch, then Finish land.", "river": "River: click corners from the coast inland, then Finish.",
		"unriver": "Remove river: click near one.", "reserve": "Reserve plot: click a province.", "behland": "Click provinces to add them (again to take them out). Esc when done."}.get(id, ""))
	overlay.queue_redraw()


func _options(items: Array, cur, f: Callable) -> OptionButton:
	var o := OptionButton.new()
	o.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	o.fit_to_longest_item = false
	o.clip_text = true
	for it in items:
		o.add_item(str(it[1]))
		o.set_item_metadata(o.item_count - 1, it[0])
		if str(it[0]) == str(cur):
			o.select(o.item_count - 1)
	o.item_selected.connect(func(i):
		if not _stale(o):
			f.call(o.get_item_metadata(i)))
	return o


## A check box with light text (the game's theme draws it in ink, for paper).
func _check(t: String, size: int) -> CheckBox:
	var cb := CheckBox.new()
	cb.text = t
	cb.add_theme_font_size_override("font_size", size)
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		cb.add_theme_color_override(k, Color("#faf1dc"))
	return cb


func _head(v: Control, t: String, size: int) -> void:
	var l := _label(t, size)
	l.add_theme_color_override("font_color", Color("#f6d97b"))
	v.add_child(l)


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
	b.pressed.connect(func():
		if not _stale(b):
			f.call())
	return b


## 0.47.14: whether c is on a page of the Triggers window that is about to be made again: a second quick click there would
## reach a row that is gone.
func _stale(c: Control) -> bool:
	if trig_win == null or not trig_win.is_ancestor_of(c):
		return false
	var page: Node = c
	while page.get_parent() != trig_win:
		page = page.get_parent()
	return rebuild_queued or int(page.get_meta("build", -1)) != trig_build


func _row(v: Control, t: String, c: Control) -> HBoxContainer:
	var h := HBoxContainer.new()
	var l := _label(t, 15)
	l.custom_minimum_size = Vector2(110, 0)
	h.add_child(l)
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(c)
	v.add_child(h)
	return h


func _spin(lo: int, hi: int, v: int) -> SpinBox:
	var s := SpinBox.new()
	s.min_value = lo
	s.max_value = hi
	s.step = 1
	s.value = v
	return s


func _edit(ph: String, f: Callable, text := "") -> LineEdit:
	var e := LineEdit.new()
	e.placeholder_text = ph
	e.text = text
	e.text_submitted.connect(func(t):
		if e.has_focus():
			e.release_focus()   # (its text counts then)
		else:
			f.call(t))
	e.focus_exited.connect(func(): _typed(func(): f.call(e.text)))
	return e


## 0.47.14: a text box that loses the focus gives its text to the scenario (f); the box clicked next keeps the focus.
func _typed(f: Callable) -> void:
	var was := committing
	committing = true
	f.call()
	committing = was


## Whether x is still the i-th of L: a row's text box can outlive its row by a moment (Undo, a row taken out).
func _there(L: Array, i: int, x) -> bool:
	return i < L.size() and is_same(L[i], x)


func _fill_open() -> void:
	_read_after()
	f_open.clear()
	for p in Scenario.list(save_dir):
		f_open.add_item(p.get_file().get_basename())
		f_open.set_item_metadata(f_open.item_count - 1, p)
	if f_open.item_count == 0:
		f_open.add_item("(no scenarios yet)")
		f_open.disabled = true
	else:
		f_open.disabled = false


## 0.47.6: "Opens after": the usual order, or one of the other campaign missions, by any win or by one answer.
func _fill_after() -> void:
	f_after.clear()
	f_after.add_item("The mission before it (as usual)")
	f_after.set_item_metadata(0, {})
	var cur: Dictionary = sc.get("after", {})
	var L := after_list.filter(func(x): return x[1].mission != sc.id)
	if not cur.is_empty() and not L.any(func(x): return x[1] == cur):
		L.append(["%s, choice %s, answer %s (not found)" % [cur.mission, cur.what, cur.answer], cur])
	for x in L:
		f_after.add_item(x[0])
		f_after.set_item_metadata(f_after.item_count - 1, x[1])
		if x[1] == cur:
			f_after.select(f_after.item_count - 1)


func _read_after() -> void:
	after_list = []
	for h in Progress.scenarios("campaign", save_dir):
		after_list.append(["%s: won, whatever was chosen" % h.title, {"mission": h.id, "what": "", "answer": "1"}])
		for a in h.asks:
			for x in a.answers:
				after_list.append(["%s: %s" % [h.title, x[1]], {"mission": h.id, "what": a.what, "answer": x[0]}])


func _say(t: String) -> void:
	if status:
		status.text = t


# --- Players tab ---

## The campaign's artifacts: [[id, name]].
func _arts() -> Array:
	return [Quests.LOCKET, Quests.ORB, Quests.COUNCIL].map(func(k): return [k, str(Game.ARTIFACTS[k].name)])


func _fill_players() -> void:
	UiKit.clear(tab_players)
	var v := tab_players
	_head(v, "Player 1 (you)", 19)
	var P: Dictionary = sc.player
	_row(v, "Race", _options(Scenario.RACES.map(func(r): return [r, Races.NAME.get(r, r.capitalize())]), P.race, func(r):
		_change(func():
			sc.player.race = r
			sc.player.leaders = []
			sc.player.nation.erase("emblem"))))
	_nation_rows(v, P.nation, P.race, func(f): _change(func(): f.call(sc.player.nation)))
	v.add_child(_label("Leaders the player may choose (none ticked: any):", 14))
	var grid := GridContainer.new()
	grid.columns = 2
	for L in Scenario.leaders_of(P.race):
		var cb := _check(L[1], 13)
		cb.button_pressed = P.leaders.has(L[0])
		cb.toggled.connect(func(on):
			_change(func():
				if on and not sc.player.leaders.has(L[0]):
					sc.player.leaders.append(L[0])
				elif not on:
					sc.player.leaders.erase(L[0])))
		grid.add_child(cb)
	v.add_child(grid)
	v.add_child(_start_row(1, P.start))
	# 0.47.20: the artifacts Player 1 starts with, always or only for an earlier mission won a certain way
	v.add_child(_label("Artifacts Player 1 starts with:", 14))
	var arts: Array = P.get("artifacts", [])
	for i in arts.size():
		var ar := HBoxContainer.new()
		ar.add_child(_options(_arts(), arts[i].id, func(k): _change(func(): sc.player.artifacts[i].id = k)))
		ar.add_child(_button("✗", func(): _change(func():
			sc.player.artifacts.remove_at(i)
			if sc.player.artifacts.is_empty():
				sc.player.erase("artifacts")), "Not at the start"))
		v.add_child(ar)
		var when := OptionButton.new()
		when.fit_to_longest_item = false
		when.clip_text = true
		when.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		when.tooltip_text = "Only when the player has ever won that mission, with that choice made in it"
		var L := [["Always", {}]] + after_list.map(func(x): return ["If won: " + str(x[0]), x[1]])
		var A: Dictionary = arts[i].after
		if not A.is_empty() and not L.any(func(x): return x[1] == A):
			L.append(["If won: %s%s (not found here)" % [A.mission, (", %s %s" % [A.what, A.answer]) if A.what != "" else ""], A])
		for x in L:
			when.add_item(str(x[0]))
			when.set_item_metadata(when.item_count - 1, x[1])
			if x[1] == A:
				when.select(when.item_count - 1)
		when.item_selected.connect(func(n): _change(func(): sc.player.artifacts[i].after = when.get_item_metadata(n).duplicate()))
		v.add_child(when)
	v.add_child(_button("+ Artifact", func(): _change(func():
		sc.player.artifacts = sc.player.get("artifacts", []) + [{"id": Quests.LOCKET, "after": {}}]), "One more artifact the player has from the first moment"))
	for i in sc.computers.size():
		var C: Dictionary = sc.computers[i]
		var n: int = i + 2
		_head(v, "Player %d (computer)" % n, 19)
		_row(v, "Race", _options(Scenario.RACES.map(func(r): return [r, Races.NAME.get(r, r.capitalize())]), C.race, func(r):
			_change(func():
				sc.computers[i].race = r
				sc.computers[i].leader = ""
				sc.computers[i].nation.erase("emblem"))))
		_row(v, "Leader", _options([["", "Random"]] + Scenario.leaders_of(C.race), C.leader, func(k): _change(func(): sc.computers[i].leader = k)))
		var rs := Ai.rule_sets()
		var ob := _options(rs.map(func(x): return [x[0], x[1]]), C.ai, func(k): _change(func(): sc.computers[i].ai = k))
		for j in rs.size():
			ob.set_item_tooltip(j, rs[j][2])
		ob.tooltip_text = "How this computer plays: its rule set (data/ai_rules.json)"
		_row(v, "Plays as", ob)
		var bh := _options([["", "None (only what is set here)"]] + sc.behaviors.map(func(b): return [b.id, _beh_name(b)]), C.get("behavior", ""), func(k): _change(func():
			if k == "":
				sc.computers[i].erase("behavior")
			else:
				sc.computers[i].behavior = k))
		bh.tooltip_text = "The AI behavior it starts with (the AI tab); a trigger can give it another"
		_row(v, "Behavior", bh)
		var dz := _options([[false, "Awake"], [true, "Dormant until a trigger wakes it"]], C.get("dormant", false), func(on): _change(func():
			if on:
				sc.computers[i].dormant = true
			else:
				sc.computers[i].erase("dormant")))
		dz.tooltip_text = "Dormant: no income, and it does nothing at all until a trigger with \"%s\" wakes it" % EFFECT_TEXT.state
		_row(v, "At the start", dz)
		var un := _check("Undead soldiers (Ghouls)", 14)
		un.button_pressed = bool(C.get("undead", false))
		un.tooltip_text = "Every soldier this nation has or trains is a Ghoul to look at (its Mages and workers are alive). They fight as strongly as living ones"
		un.toggled.connect(func(on): _change(func():
			if on:
				sc.computers[i].undead = true
			else:
				sc.computers[i].erase("undead")))
		v.add_child(un)
		_nation_rows(v, C.nation, C.race, func(f): _change(func(): f.call(sc.computers[i].nation)))
		var sr := _start_row(n, C.start)
		sr.add_child(_button("Remove", func(): _remove_computer(i), "Take this computer nation out (everything set up for it goes too)"))
		v.add_child(sr)
	if sc.computers.size() < GameData.c("AI_IDS").size():
		v.add_child(_button("Add a computer nation", func():
			_change(func(): sc.computers.append({"race": "realm", "start": -1, "leader": "", "ai": "moderate", "nation": {}})), "Another nation for the computer to play"))


func _nation_rows(v: VBoxContainer, N: Dictionary, rc: String, set: Callable) -> void:
	_row(v, "Nation", _edit("its name (empty: made up)", func(t):
		if str(N.get("name", "")) != t.strip_edges():
			set.call(func(n):
				if t.strip_edges() == "":
					n.erase("name")
				else:
					n.name = t.strip_edges()), str(N.get("name", ""))))
	var cols := OptionButton.new()
	var NC: Array = GameData.c("NATION_COLORS")
	cols.add_item("Any")
	for k in NC.size():
		var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
		img.fill(Color(NC[k][0]))
		cols.add_icon_item(ImageTexture.create_from_image(img), "Color %d" % (k + 1))
	cols.select(int(N.get("color", -1)) + 1)
	cols.item_selected.connect(func(i): set.call(func(n):
		if i == 0:
			n.erase("color")
		else:
			n.color = i - 1))
	_row(v, "Color", cols)
	var secs := OptionButton.new()   # 0.45.0: the flag's second color (its emblem), as on the New Game page
	var SEC := []
	for column in Races.EMBLEM_COLORS:
		SEC.append_array(column)
	secs.add_item("Any")
	for k in SEC.size():
		var img2 := Image.create(16, 16, false, Image.FORMAT_RGBA8)
		img2.fill(Color(SEC[k]))
		secs.add_icon_item(ImageTexture.create_from_image(img2), str(SEC[k]))
	secs.select(SEC.find(str(N.get("secondary", "")).to_lower()) + 1)
	secs.item_selected.connect(func(i): set.call(func(n):
		if i == 0:
			n.erase("secondary")
		else:
			n.secondary = SEC[i - 1]))
	_row(v, "Emblem color", secs)
	_row(v, "Flag", _options([["", "Any"]] + Races.EMBLEMS[rc].map(func(e): return [e, e.capitalize()]), str(N.get("emblem", "")), func(e): set.call(func(n):
		if e == "":
			n.erase("emblem")
		else:
			n.emblem = e)))
	_row(v, "Capital", _edit("its capital's name (empty: the province's)", func(t):
		if str(N.get("capital", "")) != t.strip_edges():
			set.call(func(n):
				if t.strip_edges() == "":
					n.erase("capital")
				else:
					n.capital = t.strip_edges()), str(N.get("capital", ""))))


func _start_row(n: int, at: int) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_child(_label("Start: " + (_pname(at) if at >= 0 else "not set"), 15))
	var b := _button("Set start…", func(): _set_tool("start", n), "Then click the province Player %d starts in" % n)
	h.add_child(b)
	return h


func _remove_computer(i: int) -> void:
	var n := i + 2
	_change(func():
		sc.computers.remove_at(i)
		var R: Dictionary = sc.preset
		var keep := func(o: int) -> bool: return o != n
		var shift := func(o: int) -> int: return o - 1 if o > n else o
		for k in ["settlements", "buildings", "units"]:
			R[k] = R[k].filter(func(x): return keep.call(x.owner))
			for x in R[k]:
				x.owner = shift.call(x.owner)
		for k in ["stock", "techs", "explored", "banned"]:
			var out := {}
			for o in R[k]:
				if keep.call(o):
					out[shift.call(o)] = R[k][o]
			R[k] = out
		for k in ["wars", "alliances"]:
			R[k] = R[k].filter(func(w): return keep.call(w[0]) and keep.call(w[1])).map(func(w): return [shift.call(w[0]), shift.call(w[1])])
		for B in sc.behaviors:   # (0.47.9)
			for k in ["stances", "attacks"]:
				var out2 := {}
				for o in B[k]:
					if keep.call(int(o)):
						out2[shift.call(int(o))] = B[k][o]
				B[k] = out2
			for o in B.attacks:
				B.attacks[o].third = -1 if int(B.attacks[o].third) == n else shift.call(int(B.attacks[o].third))
			B.help = B.help.filter(func(o): return keep.call(int(o))).map(func(o): return shift.call(int(o)))
		for T in sc.triggers:   # (0.47.6: the triggers' players move down with theirs; one that named this nation names no one: a problem to fix)
			for e in T.causes + T.effects:
				for k in ["player", "other", "third"]:
					if e.has(k):
						e[k] = -1 if int(e[k]) == n else shift.call(int(e[k]))
		for_player = mini(for_player, 1 + sc.computers.size()))


func _exit_tree() -> void:
	if arm_hud != null:
		arm_hud.free()


# --- Armory tab (0.47.10): the scenario's own soldiers, made in the game's Armory window ---

func _fill_armory() -> void:
	UiKit.clear(tab_armory)
	var v := tab_armory
	v.add_child(_wrap("Make soldiers of any tier here. They are then in the Setup tab's Army and Bandit Gang lists, and in the triggers' Spawn units.", 14))
	_row(v, "Race", _options([["realm", "Realmlings"], ["swamp", "Swamplings"], ["wood", "Woodlings"]], arm_race, func(r):
		arm_race = r
		if arm_win != null and arm_win.visible:
			arm_win.close()
		_queue_fill()))
	var h := HBoxContainer.new()
	h.add_child(_button("New infantry…", func(): _open_armory("", "inf"), "Weapons, shield and armor of every tier"))
	h.add_child(_button("New %s…" % {"swamp": "Ogre", "wood": "Champion"}.get(arm_race, "cavalry"), func(): _open_armory("", "cav"), "Weapons, armor and mount of every tier"))
	v.add_child(h)
	var mine: Array = sc.designs.filter(func(d): return d.race == arm_race)
	_head(v, "Made for this scenario", 17)
	if mine.is_empty():
		v.add_child(_label("None yet.", 14))
	var g := _arm_game(arm_race)
	for d in mine:
		var st := g.design_stats(d)
		var r := HBoxContainer.new()
		var ic := TextureRect.new()
		ic.texture = arm_hud.unit_icon(d.id)
		ic.custom_minimum_size = Vector2(38, 38)
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		r.add_child(ic)
		var l := _label("%s\nAttack %s, health %s, armor %d%%" % [d.name, UiKit.num(st.atk), UiKit.num(st.hp), roundi(st.red * 100)], 14)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.clip_text = true
		l.tooltip_text = st.blurb
		l.mouse_filter = Control.MOUSE_FILTER_PASS
		r.add_child(l)
		r.add_child(_button("Edit", func(): _open_armory(d.id), "Changes every one already placed too"))
		r.add_child(_button("Delete", func(): armory_delete(d.id)))
		v.add_child(r)


## A bare game of race rc with every gear open and the scenario's designs in its Armory.
func _arm_game(rc: String) -> Game:
	if not arm_games.has(rc):
		var n := Game.new()
		n.pick_race(rc, "")
		for tr in Game.TREE_KEYS:
			if not n.tech.has(tr):
				n.tech[tr] = {"done": [], "opts": [], "cur": null, "prog": 0}
		for t in n.TECH_BY_ID.values():
			if n.tech.has(t.get("tree")) and not n.tech[t.tree].done.has(t.id):
				n.tech[t.tree].done.append(t.id)
		for tb in ["WEAPONS", "ARMORS", "SHIELD_DEFS"]:
			for k in GameData.c(tb):
				var q = GameData.c(tb)[k].get("quest")
				if q != null and not n.quest_unlocks.has(str(q)):
					n.quest_unlocks.append(str(q))
		n.on_toast = func(t, _bad = false): _say(str(t))
		arm_games[rc] = n
	var g: Game = arm_games[rc]
	g.designs = g.designs.filter(func(d): return d.get("builtin", false))
	for d in sc.designs:
		if d.race == rc:
			var c: Dictionary = d.duplicate()
			g.designs.append(c)
			g.register_design(c)
	if arm_hud == null:
		arm_hud = Hud.new()   # (never shown: only for its portraits)
	arm_hud.game = g
	return g


func _open_armory(id := "", type := "inf") -> void:
	var g := _arm_game(arm_race)
	if arm_win == null:
		arm_win = ArmoryWindow.new()
		arm_win.editor = self
		ui.add_child(arm_win)
	arm_win.setup(g, arm_hud)
	arm_win.open()
	for b in arm_win.mode_btns:
		b.hide()
	if id != "":
		arm_win.edit(id)
	else:
		arm_win.new_design(type)


## The Armory window's Save: a design of the scenario's is changed in place, a starting one or a new one is added.
func armory_save(draft: Dictionary) -> String:
	var had: Array = sc.designs.filter(func(d): return d.id == str(draft.get("id", "")))
	var x := draft.duplicate()
	x.race = arm_race
	x.name = str(x.name).strip_edges().left(24)
	if x.name == "":
		x.name = "Design"
	if GameData.c("WEAPONS")[x.weapon].twoH:
		x.shield = null
		x.off = null
	if had.is_empty():
		var n := 1
		while sc.designs.any(func(d): return d.id == "dx-%s-%d" % [arm_race, n]):
			n += 1
		x.id = "dx-%s-%d" % [arm_race, n]
	if Scenario.soldiers_of(sc, arm_race).any(func(s): return s[1] == x.name and s[0] != x.id):   # (two of one name can't be told apart in the lists)
		x.name = _arm_game(arm_race).next_design_name(x.name)
	x = Scenario.design(x)
	_change(func():
		if had.is_empty():
			sc.designs.append(x)
		else:
			sc.designs[sc.designs.find(had[0])] = x)
	_arm_game(arm_race)
	_say("%s saved: place it from the Setup tab." % x.name)
	return x.id


func armory_delete(id: String) -> bool:
	var at := Scenario.design_used(sc, id)
	if at != "":
		_say("It is used by %s: take it away there first." % at)
		return false
	_change(func(): sc.designs = sc.designs.filter(func(d): return d.id != id))
	_arm_game(arm_race)
	return true


# --- Setup tab ---

func _fill_setup() -> void:
	UiKit.clear(tab_setup)
	var v := tab_setup
	var players: int = 1 + sc.computers.size()
	for_player = clampi(for_player, 1, players)
	var rc := _race(for_player)
	_row(v, "For player", _options(range(1, players + 1).map(func(n): return [n, _player_name(n)]), for_player, func(n):
		for_player = n
		_queue_fill()))
	_head(v, "Tools", 19)
	var st := _tool_row(v, "settle", "Settlement", "Click a province to give it to this player as an outpost or a fort (click again to take it away)")
	st.add_child(_options(STAGE_TEXT, t_stage, func(k): t_stage = k))
	var T := Scenario.tables_of(rc)
	var bl := _tool_row(v, "building", "Building", "Click one of this player's provinces to put this building on a plot")
	if not T.BUILD_DEFS.has(t_building) and not t_building in [Dungeons.DUNGEON, Quests.RELIQUARY]:
		t_building = "farm"
	bl.add_child(_options(_buildings(rc), t_building, func(k):
		t_building = k
		_queue_fill()))
	if t_building == Quests.RELIQUARY:   # 0.47.20: what lies in it
		var hold := [["", "Nothing in it"]]
		for id in Quests.data().ITEMS:
			if Quests.is_art(str(id)):   # (never kept in one)
				continue
			hold.append([str(id), "Holds: " + str(Quests.data().ITEMS[id].name)])
		var rh := HBoxContainer.new()
		rh.add_child(_label("     ", 14))
		rh.add_child(_options(hold, t_hold, func(k): t_hold = k))
		v.add_child(rh)
		v.add_child(_wrap("Click a province for a Reliquary with that in it; click again to put one more in (9 at most). With \"Nothing in it\", a click on one empties it.", 13))
	var designs := Scenario.soldiers_of(sc, rc)
	if not designs.any(func(d): return d[0] == t_design):
		t_design = designs[1][0]
	var ar := _tool_row(v, "army", "Army", "Click a province to put these soldiers there (they join the player's army already there). Make your own soldiers on the Armory tab")
	ar.add_child(_options(designs, t_design, func(k): t_design = k))
	var cnt := _spin(1, 99, t_count)
	cnt.custom_minimum_size = Vector2(70, 0)
	cnt.value_changed.connect(func(x): t_count = int(x))
	ar.add_child(cnt)
	var mg := _tool_row(v, "caster", Scenario.caster_of(rc)[1], "Click a province to put casters there (they join the player's army already there). They cast once the player has a School: give it under Research")
	var mgc := _spin(1, 99, t_caster_count)
	mgc.custom_minimum_size = Vector2(70, 0)
	mgc.value_changed.connect(func(x): t_caster_count = int(x))
	mg.add_child(mgc)
	var cr := _tool_row(v, "civ", "Worker", "Click a province to put a worker there")
	cr.add_child(_options([["mason", T.unit_defs["mason:A"].name], ["wayfinder", T.unit_defs[str(GameData.c("WAYFINDER"))].name]], t_civ, func(k): t_civ = k))
	_tool_row(v, "explore", "Explore", "Click provinces Player 1 knows from the start (again to forget them; only for Player 1)")
	_tool_row(v, "erase", "Erase", "Click a province to take away everything set up there, for every player")
	_head(v, "Stock", 19)
	var S: Dictionary = sc.preset.stock.get(for_player, {})
	var sr := HBoxContainer.new()
	for res in ["gold", "wood", "food"]:
		sr.add_child(_label(res.capitalize(), 14))
		var sp := _spin(-1, 99999, int(S.get(res, -1)))
		sp.tooltip_text = "-1: what a nation usually starts with"
		sp.custom_minimum_size = Vector2(70, 0)
		sp.value_changed.connect(func(x): _set_stock(res, int(x)))
		sr.add_child(sp)
	v.add_child(sr)
	_head(v, "Research", 19)   # 0.45.1: the full-screen picker
	var have_n: int = sc.preset.techs.get(for_player, []).size()
	var shut_n: int = sc.preset.get("banned", {}).get(for_player, []).size()
	v.add_child(_label("%s: %d researched at the start, %d shut away." % [_player_name(for_player), have_n, shut_n], 14))
	v.add_child(_button("Choose research…", func(): _open_research(), "Every technology on one screen: what this player starts with and what they can never take"))
	_head(v, "Plots for the triggers' buildings", 17)
	var rp := _tool_row(v, "reserve", "Reserve plot", "Click a province: one of its plots is kept for a trigger's building (again: one more). In the game it shows one plot fewer")
	rp.add_child(_options([[1, "Keep one more"], [-1, "Give one back"]], t_reserve, func(k): t_reserve = k))
	if not sc.preset.reserved.is_empty():
		v.add_child(_wrap("Reserved: " + ", ".join(sc.preset.reserved.keys().map(func(p): return "%s (%d)" % [_pname(p), sc.preset.reserved[p]])), 13))
	_head(v, "Bandits and dig sites (no player's)", 19)
	var all_designs := []
	for r2 in Scenario.RACES:
		for d2 in Scenario.soldiers_of(sc, r2):
			if not all_designs.any(func(x): return x[0] == d2[0]):
				all_designs.append(d2)
	var gr := _tool_row(v, "gang", "Bandit Gang", "Click a province to put a Bandit Gang there that stays put (again adds these soldiers to it)")
	gr.add_child(_options(all_designs, t_gang_design, func(k): t_gang_design = k))
	var gc := _spin(1, 99, t_gang_count)
	gc.custom_minimum_size = Vector2(70, 0)
	gc.value_changed.connect(func(x): t_gang_count = int(x))
	gr.add_child(gc)
	var gu := _check("Undead (Ghouls)", 13)   # (0.47.8)
	gu.button_pressed = t_gang_undead
	gu.tooltip_text = "The same soldiers risen from the dead: Ghouls to look at, and by name"
	gu.toggled.connect(func(on): t_gang_undead = on)
	var gur := HBoxContainer.new()
	gur.add_child(_label("     ", 14))
	gur.add_child(gu)
	v.add_child(gur)
	var mb := _tool_row(v, "mob", "Creatures", "Click a province to put these creatures there: hostile to everyone, they stay in it (again adds to them)")
	mb.add_child(_options(Scenario.MOBS, t_mob, func(k): t_mob = k))
	var mc := _spin(1, 99, t_mob_count)
	mc.custom_minimum_size = Vector2(70, 0)
	mc.value_changed.connect(func(x): t_mob_count = int(x))
	mb.add_child(mc)
	var items := [["", "Drops nothing"]]
	for id in Quests.data().ITEMS:
		if not Scenario.is_prize(str(id)) and not Quests.is_art(str(id)):
			items.append([str(id), "Drops: " + str(Quests.data().ITEMS[id].name)])
	var gd := HBoxContainer.new()
	gd.add_child(_label("     ", 14))
	gd.add_child(_label("Both carry:", 14))
	gd.add_child(_options(items, t_gang_drop, func(k): t_gang_drop = k))
	v.add_child(gd)
	var dr := _tool_row(v, "dig", "Dig site", "Click a province to bury this there (again to take it away). A quest's prize stays hidden until its quest shows it")
	var relics := [["", "No relic"]]
	for id in Quests.data().ITEMS:
		if Quests.is_art(str(id)) and not Scenario.is_prize(str(id)):   # (0.47.20: triggers give those)
			continue
		relics.append([str(id), str(Quests.data().ITEMS[id].name) + (" (a quest's prize: hidden)" if Scenario.is_prize(str(id)) else "")])
	dr.add_child(_options(relics, t_dig.item, func(k): t_dig.item = k))
	var dr2 := HBoxContainer.new()
	for res in ["gold", "wood", "food"]:
		dr2.add_child(_label(res.capitalize(), 14))
		var sp2 := _spin(0, 99999, int(t_dig[res]))
		sp2.custom_minimum_size = Vector2(70, 0)
		sp2.value_changed.connect(func(x): t_dig[res] = int(x))
		dr2.add_child(sp2)
	v.add_child(dr2)
	var dr3 := HBoxContainer.new()
	dr3.add_child(_options([["", "No research"]] + Scenario.techs_of(rc).map(func(t): return [t[0], "Research: " + str(t[1])]), t_dig.tech, func(k): t_dig.tech = k))
	var cs := _check("Seen from the start", 13)
	cs.button_pressed = t_dig.shown
	cs.tooltip_text = "Off: found by surveying, like any dig site"
	cs.toggled.connect(func(on): t_dig.shown = on)
	dr3.add_child(cs)
	v.add_child(dr3)
	var dp := _tool_row(v, "deposit", "Gold deposit", "Click a province to hide a Gold Deposit there (again to take it away): surveying finds it, and a Gold Mine can be built on it")
	var only := _check("No others at random", 13)
	only.button_pressed = sc.preset.get("deposits_only", false)
	only.tooltip_text = "On: only the deposits placed here exist. Off: the game also hides its own (1 in 20 provinces, 1 in 4 deserts)"
	only.toggled.connect(func(on): _change(func(): sc.preset.deposits_only = on, false))
	dp.add_child(only)
	var nd: int = sc.preset.get("digs", []).size()
	var ng: int = sc.preset.get("gangs", []).size()
	var ndp: int = sc.preset.get("deposits", []).size()
	v.add_child(_wrap("%d gang%s or creatures, %d dig site%s and %d Gold Deposit%s placed. Bandits that drop a quest's relic start that quest (the Quests switch must be on)." % [ng, "" if ng == 1 else "s", nd, "" if nd == 1 else "s", ndp, "" if ndp == 1 else "s"], 13))
	_head(v, "Wars and alliances at the start", 19)
	for a in range(1, players + 1):
		for b in range(a + 1, players + 1):
			var cur := "peace"
			if sc.preset.wars.any(func(w): return (w[0] == a and w[1] == b) or (w[0] == b and w[1] == a)):
				cur = "war"
			elif sc.preset.alliances.any(func(w): return (w[0] == a and w[1] == b) or (w[0] == b and w[1] == a)):
				cur = "alliance"
			_row(v, "%d and %d" % [a, b], _options([["peace", "At peace"], ["war", "At war"], ["alliance", "Allies"]], cur, func(k): _set_diplo(a, b, k)))


func _set_stock(res: String, x: int) -> void:
	_change(func():
		var S: Dictionary = sc.preset.stock.get(for_player, {})
		if x < 0:
			S.erase(res)
		else:
			S[res] = x
		if S.is_empty():
			sc.preset.stock.erase(for_player)
		else:
			sc.preset.stock[for_player] = S, false)


func _set_techs(il: ItemList) -> void:
	var ids := []
	for i in il.get_selected_items():
		ids.append(il.get_item_metadata(i))
	_change(func():
		if ids.is_empty():
			sc.preset.techs.erase(for_player)
		else:
			sc.preset.techs[for_player] = ids, true)


# --- the research picker (0.45.1): every technology of the player's race on one screen ---

const R_COLORS := {"start": Color("#3f8f4a"), "shut": Color("#9b2f2a"), "": Color("#2a3346")}

func _open_research() -> void:
	if research_win != null:
		research_win.queue_free()
	var rc := _race(for_player)
	var T := Scenario.tables_of(rc)
	var win := PanelContainer.new()
	win.set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.07, 0.08, 0.12, 0.97)
	bg.set_content_margin_all(16)
	win.add_theme_stylebox_override("panel", bg)
	ui.add_child(win)
	research_win = win
	r_btns = {}
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	win.add_child(col)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	col.add_child(top)
	var title := _label("Research for %s" % _player_name(for_player), 24)
	title.add_theme_color_override("font_color", Color("#f6d97b"))
	top.add_child(title)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(sp)
	top.add_child(_label("A click marks:", 16))
	var g2 := ButtonGroup.new()
	for m in [["shut", "Shut away (never)"], ["start", "Researched at the start"]]:
		var mb := Button.new()
		mb.text = m[1]
		mb.toggle_mode = true
		mb.button_group = g2
		mb.button_pressed = r_mode == m[0]
		mb.focus_mode = Control.FOCUS_NONE
		var mm: String = m[0]
		mb.pressed.connect(func(): r_mode = mm)
		top.add_child(mb)
	if not sc.computers.is_empty():   # (0.47.13)
		var others: Array = range(1, 2 + sc.computers.size()).filter(func(n): return n != for_player)
		var tip := "What they had set is replaced. Another race gets its own version of each technology (Axes for Swords, Dragonbone for Plate); what it has no version of is left out"
		top.add_child(_button("Copy to all nations", func(): _r_copy(others), tip))
		var one := _options([[0, "Copy to one nation…"]] + others.map(func(n): return [n, _player_name(n)]), 0, func(n):
			if n > 0:
				_r_copy([n]))
		one.item_selected.connect(func(_n): one.select(0))
		one.size_flags_horizontal = Control.SIZE_FILL
		one.custom_minimum_size.x = 210
		one.tooltip_text = tip
		top.add_child(one)
	top.add_child(_button("Clear everything", func(): _r_set(r_btns.keys(), ""), "Nothing at the start, nothing shut away"))
	top.add_child(_button("Done", func():
		research_win.queue_free()
		research_win = null
		_queue_fill(), "Back to the editor"))
	var key := HBoxContainer.new()
	key.add_theme_constant_override("separation", 14)
	for k2 in [["start", "researched at the start"], ["shut", "shut away: never offered (a school: its whole branch)"], ["", "as usual"]]:
		var sw := ColorRect.new()
		sw.color = R_COLORS[k2[0]]
		sw.custom_minimum_size = Vector2(18, 18)
		key.add_child(sw)
		key.add_child(_label(k2[1], 14))
	col.add_child(key)
	r_say = _label("", 14)
	r_say.add_theme_color_override("font_color", Color("#b8f0a0"))
	key.add_child(r_say)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(scroll)
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 14)
	scroll.add_child(cols)
	var gc := VBoxContainer.new()   # (0.47.13: whole groups at a click)
	gc.custom_minimum_size = Vector2(430, 0)
	gc.add_theme_constant_override("separation", 4)
	cols.add_child(gc)
	for hd in Scenario.tech_groups(rc):
		_head(gc, hd[0], 19)
		for g3 in hd[1]:
			var gr := HBoxContainer.new()
			var gl := _label("%s (%d)" % [g3[0], g3[1].size()], 14)
			gl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			gl.clip_text = true
			gl.mouse_filter = Control.MOUSE_FILTER_PASS
			gl.tooltip_text = "%s: %s" % [g3[0], ", ".join(g3[1].map(func(id): return str(T.TECH_BY_ID[id].name)))]
			gr.add_child(gl)
			for st in [["Shut", "shut", "Shut all of these away"], ["Start", "start", "All of these researched at the start"], ["Clear", "", "Back to as usual"]]:
				gr.add_child(_button(st[0], func(): _r_set(g3[1], st[1]), st[2]))
			gc.add_child(gr)
	var groups := [["Government", func(x): return x.tree == "gov"], ["Military", func(x): return x.tree == "mil"],
		["Magic (any school)", func(x): return x.tree == "mag" and not str(x.id).begins_with("school-") and (x.get("school") == null or x.get("school") == "*")]]
	var SC: Dictionary = GameData.c("SCHOOLS")
	for s in SC:
		if not Races.race_is(SC[s].get("race"), rc) or not T.TECH_BY_ID.has("school-" + s):
			continue
		var s2: String = s
		groups.append([str(SC[s].name), func(x): return x.tree == "mag" and (str(x.id) == "school-" + s2 or str(x.get("school", "")) == s2)])
	for gp in groups:
		var list: Array = T.TECHS.filter(func(x): return Races.race_is(x.get("race"), rc) and gp[1].call(x))
		if list.is_empty():
			continue
		list.sort_custom(func(a, b): return [str(a.id).begins_with("school-") == false, int(a.get("tier", 0)), str(a.name)] < [str(b.id).begins_with("school-") == false, int(b.get("tier", 0)), str(b.name)])
		var ids: Array = list.map(func(x): return str(x.id))
		var cv := VBoxContainer.new()
		cv.custom_minimum_size = Vector2(300, 0)
		cv.add_theme_constant_override("separation", 4)
		cols.add_child(cv)
		_head(cv, "%s (%d)" % [gp[0], list.size()], 19)
		var gb := HBoxContainer.new()
		gb.add_child(_button("Shut all", func(): _r_set(ids, "shut"), "Shut this whole group away"))
		gb.add_child(_button("All at start", func(): _r_set(ids, "start"), "The whole group researched at the start"))
		gb.add_child(_button("Clear", func(): _r_set(ids, ""), "Back to as usual"))
		cv.add_child(gb)
		for x in list:
			var b := Button.new()
			b.text = ("%s  · T%d" % [x.name, int(x.get("tier", 0))]) if not str(x.id).begins_with("school-") else str(x.name)
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT
			b.focus_mode = Control.FOCUS_NONE
			b.tooltip_text = str(x.get("blurb", x.get("desc", "")))
			b.clip_text = true
			var id: String = str(x.id)
			b.pressed.connect(func(): _r_set([id], "" if _r_state(id) == r_mode else r_mode))
			r_btns[id] = b
			cv.add_child(b)
	_r_paint()


## 0.47.13: this player's research settings given to players to, each in its own race's technologies; one change (one Undo).
func _r_copy(to: Array) -> void:
	var lost := 0
	var new := {}
	for n in to:
		var rc := _race(n)
		new[n] = {}
		for k in ["techs", "banned"]:
			var L := []
			for id in sc.preset.get(k, {}).get(for_player, []):
				var x := Scenario.tech_for(str(id), rc)
				if x == "":
					lost += 1
				elif not L.has(x):
					L.append(x)
			new[n][k] = L
	_change(func():
		for k in ["techs", "banned"]:
			if not sc.preset.has(k):
				sc.preset[k] = {}
			for n in to:
				if new[n][k].is_empty():
					sc.preset[k].erase(n)
				else:
					sc.preset[k][n] = new[n][k], false)
	if r_say != null and is_instance_valid(r_say):
		r_say.text = "Copied to %s%s." % [_player_name(to[0]) if to.size() == 1 else "%d nations" % to.size(), " (%d left out: their race has no such technology)" % lost if lost > 0 else ""]


func _r_state(id: String) -> String:
	if sc.preset.techs.get(for_player, []).has(id):
		return "start"
	if sc.preset.get("banned", {}).get(for_player, []).has(id):
		return "shut"
	return ""


## Marks techs ids st ("start", "shut" or "": as usual) for the player picked, one change (one Undo).
func _r_set(ids: Array, st: String) -> void:
	_change(func():
		if not sc.preset.has("banned"):
			sc.preset.banned = {}
		var A: Array = sc.preset.techs.get(for_player, [])
		var B: Array = sc.preset.banned.get(for_player, [])
		for id in ids:
			A.erase(id)
			B.erase(id)
			if st == "start":
				A.append(id)
			elif st == "shut":
				B.append(id)
		if A.is_empty():
			sc.preset.techs.erase(for_player)
		else:
			sc.preset.techs[for_player] = A
		if B.is_empty():
			sc.preset.banned.erase(for_player)
		else:
			sc.preset.banned[for_player] = B, false)
	_r_paint()


func _r_paint() -> void:
	for id in r_btns:
		var b: Button = r_btns[id]
		var st := _r_state(id)
		for k in ["normal", "hover", "pressed"]:
			var bx := StyleBoxFlat.new()
			bx.bg_color = R_COLORS[st].lightened(0.12 if k == "hover" else 0.0)
			bx.set_corner_radius_all(4)
			bx.set_content_margin_all(5)
			b.add_theme_stylebox_override(k, bx)
		for k in ["font_color", "font_hover_color", "font_pressed_color"]:
			b.add_theme_color_override(k, Color("#faf1dc"))


func _set_banned(il: ItemList) -> void:
	var ids := []
	for i in il.get_selected_items():
		ids.append(il.get_item_metadata(i))
	_change(func():
		if not sc.preset.has("banned"):
			sc.preset.banned = {}
		if ids.is_empty():
			sc.preset.banned.erase(for_player)
		else:
			sc.preset.banned[for_player] = ids, false)


func _set_diplo(a: int, b: int, k: String) -> void:
	_change(func():
		var other := func(w): return not ((w[0] == a and w[1] == b) or (w[0] == b and w[1] == a))
		sc.preset.wars = sc.preset.wars.filter(other)
		sc.preset.alliances = sc.preset.alliances.filter(other)
		if k == "war":
			sc.preset.wars.append([a, b])
		elif k == "alliance":
			sc.preset.alliances.append([a, b]))


# --- Switches tab ---

func _fill_switches() -> void:
	UiKit.clear(tab_switches)
	_head(tab_switches, "On in this scenario", 19)
	for k in Scenario.SWITCHES:
		var cb := _check(SWITCH_TEXT.get(k, k), 15)
		cb.button_pressed = sc.switches.get(k, true)
		cb.toggled.connect(func(on): _change(func(): sc.switches[k] = on))
		tab_switches.add_child(cb)
	_head(tab_switches, "Wars", 19)   # (0.47.12)
	var tr := _spin(0, 60, sc.truce)
	tr.tooltip_text = "How long a truce lasts after every war in this mission. 0: the usual %d minutes" % (GameData.c("WAR").truce / 60)
	tr.value_changed.connect(func(x): _change(func(): sc.truce = int(x), false))
	_row(tab_switches, "Truce minutes (0: usual)", tr)


func _queue_fill() -> void:
	if not rebuild_queued:
		rebuild_queued = true
		_fill_tabs.call_deferred()


func _fill_tabs() -> void:
	rebuild_queued = false
	var focus := get_viewport().gui_get_focus_owner()
	if focus is LineEdit and (tab_players.is_ancestor_of(focus) or tab_setup.is_ancestor_of(focus)):
		focus.release_focus()
	_note_tab_scroll()
	_fill_players()
	_fill_armory()
	_fill_setup()
	_fill_switches()
	_fill_quests()
	_fill_triggers()
	_fill_ai()
	_keep_tab_scroll()


## 0.47.9: a tab filled again stays where it was scrolled (its box keeps its old height until the new rows are laid out).
func _note_tab_scroll() -> void:
	for v in tab_boxes:
		var s: ScrollContainer = v.get_parent()
		if not tab_scroll.has(v):
			tab_scroll[v] = s.scroll_vertical
			v.custom_minimum_size.y = v.size.y


func _keep_tab_scroll() -> void:
	var was := tab_scroll.duplicate()
	await get_tree().process_frame
	await get_tree().process_frame
	for v in was:
		if is_instance_valid(v) and tab_scroll.has(v):
			v.custom_minimum_size.y = 0
			var s: ScrollContainer = v.get_parent()
			s.scroll_vertical = was[v]
			tab_scroll.erase(v)


# =================================================================================================================
# the scenario

## Every change goes through here: the scenario as it was goes on the undo stack; the preview is made again unless
## the change can't show on the map.
## (0.47.14: a text still being typed is taken first: after the change its row may be another's, or gone)
func _change(f: Callable, show := true) -> void:
	if not committing:
		_typed(_commit_text)
	undo.append(sc.duplicate(true))
	if undo.size() > UNDO_MAX:
		undo.pop_front()
	redo.clear()
	f.call()
	dirty = true
	_refresh(show)


func _undo() -> void:
	_typed(_commit_text)
	if undo.is_empty():
		_say("Nothing to undo.")
		return
	redo.append(sc)
	sc = undo.pop_back()
	dirty = true
	_refresh(true)


func _redo() -> void:
	_typed(_commit_text)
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
		_change(make)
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


## A new island from the panel's settings in place of the scenario's (its name and switches stay; the players keep
## their races and nations but not their starts). Returns whether one came out.
func make_island(seed: String) -> bool:
	var t0 := Time.get_ticks_msec()
	var fresh := Scenario.make(sc.id, seed, int(f_provs.value), _opts())
	if fresh.is_empty():
		_say("No island came out of seed \"%s\" with these settings: try another seed." % seed)
		return false
	_change(func():
		var keep := {"id": sc.id, "title": sc.title, "kind": sc.kind, "blurb": sc.blurb, "switches": sc.switches, "order": sc.order, "needs": sc.needs, "after": sc.after, "designs": sc.designs, "truce": sc.truce}
		var P: Dictionary = sc.player
		var C: Array = sc.computers
		sc = fresh
		sc.merge(keep, true)
		sc.player.race = P.race
		sc.player.leaders = P.leaders
		sc.player.nation = P.nation
		for c in C:
			c.start = -1
		sc.computers = C)
	selected = -1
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
	_change(func(): sc[k] = v, false)


func _random_seed() -> String:
	return ["ember", "oak", "river", "banner", "moss", "crown", "lantern", "stone", "harbor", "thistle", "kettle", "saffron"].pick_random() + str(randi_range(1, 999))


## The panel and the map show sc again (the preview is made again when show).
func _refresh(show: bool) -> void:
	f_id.text = sc.id
	f_title.text = sc.title
	f_kind.selected = maxi(0, KINDS.find(sc.kind))
	f_blurb.text = sc.blurb
	f_order.set_value_no_signal(sc.get("order", 0))
	f_needs.text = ", ".join(sc.get("needs", []))
	_fill_after()
	f_seed.text = str(sc.map.get("seed", f_seed.text))
	f_provs.set_value_no_signal(sc.map.provinces.size())
	var why := Scenario.check(sc)
	problems.text = "None: it can be played." if why.is_empty() else "• " + "\n• ".join(why)
	problems.add_theme_color_override("font_color", Color("#9be29b") if why.is_empty() else Color("#ffb4a8"))
	if show or preview == null:
		_show_preview()
	_queue_fill()
	_show_selected()
	overlay.queue_redraw()
	if is_inside_tree():
		get_window().title = "Realmlings Scenario Editor: %s%s" % [sc.id, " *" if dirty else ""]


## The paused, fully revealed game the scenario starts as (with no start for a player the game picks one).
func _show_preview() -> void:
	var quests := Game.QUESTS
	Game.QUESTS = false
	preview = Scenario.start(sc.duplicate(true))
	Game.QUESTS = quests
	preview.paused = true
	for u in preview.units:   # (0.47.10: a computer's new army grows in as it appears; on this standing map it stayed at nothing)
		u.erase("born")
	preview.reveal_all = true
	preview.compute_fog()
	Game.LOCAL = preview.view_seat
	Art.player_race = preview.race()
	map.set_game(preview)
	var key := "%s:%d" % [sc.map.get("seed", ""), sc.map.provinces.size()]
	if key != fitted:
		fitted = key
		var b := map.bounds()
		cam.position = b.get_center()
		var vp := get_viewport_rect().size
		var z := minf((vp.x - 450) / b.size.x, vp.y / b.size.y) * 0.9
		cam.zoom = Vector2(z, z)
		cam.offset = Vector2(-225 / z, 0)


# =================================================================================================================
# the tools

func _pname(p: int) -> String:
	if p < 0 or p >= sc.map.provinces.size():
		return "-"
	return "#%d %s" % [p, preview.prov_name(p) if preview != null else ""]


func _race(n: int) -> String:
	return sc.player.race if n <= 1 else sc.computers[n - 2].race


func _player_name(n: int) -> String:
	var N: Dictionary = sc.player.nation if n <= 1 else sc.computers[n - 2].nation
	return "Player %d%s (%s)" % [n, ": " + N.name if N.has("name") else "", Races.NAME.get(_race(n), _race(n))]


## Who holds province p at the start: the player whose start or preset settlement it is (0: no one).
func _holder(p: int) -> int:
	if sc.player.start == p:
		return 1
	for i in sc.computers.size():
		if sc.computers[i].start == p:
			return i + 2
	for st in sc.preset.settlements:
		if st.prov == p:
			return st.owner
	return 0


func _use_tool(p: int, at: Vector2) -> void:
	var P: Dictionary = sc.map.provinces[p]
	match tool:
		"select":
			pass
		"pick":
			if not pick.is_empty():
				var tgt: Dictionary = pick
				pick = {}
				_change(func(): _pick_target(tgt)[tgt.get("key", "prov")] = p, false)
				tabs.current_tab = tabs.get_tab_idx_from_control(tab_triggers.get_parent())
				trig_force = int(tgt.trig)
			_set_tool("select")
		"terrain":
			painting[p] = true
			overlay.queue_redraw()
		"variant":
			var v: String = Game.VARIANT_OF.get(P.terrain, "") if t_variant == "on" else ""
			_change(func():
				if t_variant == "rolled":
					sc.map.variants.erase(p)
				else:
					sc.map.variants[p] = v)
		"border":
			var e := _edge_near(p, at)
			if e < 0:
				_say("No border near there.")
				return
			var E: Dictionary = sc.map.edges[e]
			if E.style == "river":
				_say("Rivers stay as they are (shape editing comes later).")
				return
			_change(func():
				sc.map.edges[e].open = t_border == "open"
				sc.map.edges[e].style = null if t_border == "open" else t_border)
		"unique":
			_unique(p)
		"start":
			if P.get("lake", false):
				_say("Not in a lake.")
				return
			_change(func():
				if start_for == 1:
					sc.player.start = p
				elif start_for - 2 < sc.computers.size():
					sc.computers[start_for - 2].start = p)
			_set_tool("select")
		"settle":
			if sc.player.start == p or sc.computers.any(func(c): return c.start == p):
				_say("That's a player's start: their capital.")
				return
			_change(func():
				var had: Array = sc.preset.settlements.filter(func(s): return s.prov == p)
				if not had.is_empty():
					sc.preset.settlements = sc.preset.settlements.filter(func(s): return s.prov != p)
					sc.preset.buildings = sc.preset.buildings.filter(func(b): return b.prov != p)
				else:
					sc.preset.settlements.append({"prov": p, "owner": for_player, "stage": t_stage}))
		"building":
			var h := _holder(p)
			if h != for_player:
				_say("That isn't %s's province (give it a settlement first, or pick the player)." % _player_name(for_player))
				return
			if t_building == Quests.RELIQUARY:   # (0.47.20: one in a province: a second click fills it)
				var there: Array = sc.preset.buildings.filter(func(b): return b.prov == p and b.type == Quests.RELIQUARY)
				if not there.is_empty():
					var full: bool = there[0].get("items", []).size() >= Quests.slots()
					if t_hold != "" and full:
						_say("That Reliquary is full (%d)." % Quests.slots())
						return
					_change(func():
						if t_hold == "":
							there[0].erase("items")
						else:
							there[0].items = there[0].get("items", []) + [t_hold])
					_say("%s: the Reliquary holds %s." % [_pname(p), _held_text(there[0])])
					return
			var stage := 2 if _holder_is_start(p) else int(sc.preset.settlements.filter(func(s): return s.prov == p)[0].stage)
			var plots: int = GameData.c("PLOTS_BY_STAGE")[stage] - int(sc.preset.reserved.get(p, 0))
			if sc.preset.buildings.filter(func(b): return b.prov == p).size() >= plots:
				_say("No plot left there (%d for a %s)." % [plots, ["outpost", "fort", "capital"][stage]])
				return
			_change(func():
				var nb := {"prov": p, "owner": for_player, "type": t_building}
				if t_building == Quests.RELIQUARY and t_hold != "":
					nb.items = [t_hold]
				sc.preset.buildings.append(nb))
			if t_building == Quests.RELIQUARY:
				_say("%s: a Reliquary with %s." % [_pname(p), _held_text(sc.preset.buildings.back())])
		"army", "caster":
			var what: String = t_design if tool == "army" else Game.MAGE
			var many := t_count if tool == "army" else t_caster_count
			_change(func():
				for u in sc.preset.units:
					if u.prov == p and u.owner == for_player and u.has("troops"):
						u.troops[what] = int(u.troops.get(what, 0)) + many
						return
				sc.preset.units.append({"prov": p, "owner": for_player, "troops": {what: many}}))
		"civ":
			_change(func(): sc.preset.units.append({"prov": p, "owner": for_player, "kind": t_civ}))
		"explore":
			if for_player != 1:
				_say("Only Player 1's exploring is used.")
				return
			_change(func():
				var E: Array = sc.preset.explored.get(1, [])
				if E.has(p):
					E.erase(p)
				else:
					E.append(p)
				sc.preset.explored[1] = E)
		"reserve":
			if P.get("lake", false):
				_say("Not in a lake.")
				return
			var had := int(sc.preset.reserved.get(p, 0))
			var built: int = sc.preset.buildings.filter(func(b): return b.prov == p).size()
			var room: int = 6 if _holder_is_start(p) else 4 if sc.preset.settlements.any(func(s): return s.prov == p and int(s.stage) == 1) else 2
			if had + t_reserve < 0:
				_say("No plot is reserved there.")
				return
			if t_reserve > 0 and had + built >= room:
				_say("No plot left to keep there (%d in all)." % room)
				return
			_change(func():
				if had + t_reserve > 0:
					sc.preset.reserved[p] = had + t_reserve
				else:
					sc.preset.reserved.erase(p))
			_say("%s: %d plot%s kept for triggers, %d left for the player." % [_pname(p), had + t_reserve, "" if had + t_reserve == 1 else "s", room - had - t_reserve])
		"behland":
			if P.get("lake", false) or beh_pick.is_empty() or int(beh_pick.i) >= sc.behaviors.size():
				return
			var bi: int = beh_pick.i
			var bk: String = beh_pick.key
			if bk == "guard":
				_change(func(): sc.behaviors[bi].guard = p, false)
				_set_tool("select")
				return
			_change(func():
				var L: Array = sc.behaviors[bi][bk]
				if L.has(p):
					L.erase(p)
				else:
					L.append(p)
					sc.behaviors[bi]["avoid" if bk == "want" else "want"].erase(p), false)
		"gang", "mob":
			if P.get("lake", false):
				_say("Not in a lake.")
				return
			var mob := t_mob if tool == "mob" else ""   # (0.47.8: creatures: a gang of their own soldier)
			var kind := Scenario.mob_troop(mob) if mob != "" else t_gang_design
			var n := t_mob_count if mob != "" else t_gang_count
			var dead := mob == "" and t_gang_undead
			_change(func():
				if not sc.preset.has("gangs"):
					sc.preset.gangs = []
				for gg in sc.preset.gangs:
					if gg.prov == p and str(gg.get("monster", "")) == mob and bool(gg.get("undead", false)) == dead:
						gg.troops[kind] = int(gg.troops.get(kind, 0)) + n
						if t_gang_drop != "":
							gg.drop = t_gang_drop
						return
				sc.preset.gangs = sc.preset.gangs.filter(func(x): return x.prov != p)   # (one kind to a province: the new one)
				var made := {"prov": p, "troops": {kind: n}, "drop": t_gang_drop}
				if mob != "":
					made.monster = mob
				if dead:
					made.undead = true
				sc.preset.gangs.append(made))
		"dig":
			if P.get("lake", false):
				_say("Not in a lake.")
				return
			if t_dig.item == "" and t_dig.tech == "" and t_dig.gold + t_dig.wood + t_dig.food <= 0:
				if not sc.preset.get("digs", []).any(func(d): return d.prov == p):
					_say("Choose what is buried first: a relic, resources or research.")
					return
			_change(func():
				if not sc.preset.has("digs"):
					sc.preset.digs = []
				var had: bool = sc.preset.digs.any(func(d): return d.prov == p)
				sc.preset.digs = sc.preset.digs.filter(func(d): return d.prov != p)
				if not had:
					var D: Dictionary = t_dig.duplicate()
					D.prov = p
					sc.preset.digs.append(D))
		"deposit":
			if P.get("lake", false):
				_say("Not in a lake.")
				return
			_change(func():
				var D: Array = sc.preset.get("deposits", [])
				if D.has(p):
					D.erase(p)
				else:
					D.append(p)
				sc.preset.deposits = D)
		"erase":
			_change(func():
				var R: Dictionary = sc.preset
				R.gangs = R.get("gangs", []).filter(func(x): return x.prov != p)
				R.reserved.erase(p)
				R.deposits = R.get("deposits", []).filter(func(x): return x != p)
				R.digs = R.get("digs", []).filter(func(x): return x.prov != p)
				R.settlements = R.settlements.filter(func(s): return s.prov != p)
				R.buildings = R.buildings.filter(func(b): return b.prov != p)
				R.units = R.units.filter(func(u): return u.prov != p)
				for o in R.explored:
					R.explored[o].erase(p))


## What a placed Reliquary holds, in words.
func _held_text(b: Dictionary) -> String:
	var n := {}
	for id in b.get("items", []):
		n[id] = int(n.get(id, 0)) + 1
	return ", ".join(n.keys().map(func(id): return Quests.item_name(str(id)) + (" ×%d" % n[id] if n[id] > 1 else ""))) if not n.is_empty() else "nothing in it"


func _holder_is_start(p: int) -> bool:
	return sc.player.start == p or sc.computers.any(func(c): return c.start == p)


## The terrain brush: what was dragged over is painted (one change, so one Undo).
func _paint_done() -> void:
	if painting.is_empty():
		return
	var ps := painting.keys()
	painting = {}
	var land := ps.filter(func(p): return not sc.map.provinces[p].get("lake", false))
	if land.is_empty():
		overlay.queue_redraw()
		return
	_change(func():
		for p in land:
			sc.map.provinces[p].terrain = t_terrain
			sc.map.variants.erase(p))
	_say("Painted %d province%s %s." % [land.size(), "" if land.size() == 1 else "s", t_terrain])


## The border of province p nearest the point (-1: none near): a border between two provinces.
func _edge_near(p: int, at: Vector2) -> int:
	var V: Array = sc.map.vertices
	var best := -1
	var bd := INF
	for id in sc.map.provinces[p].edges:
		var E: Dictionary = sc.map.edges[id]
		if int(E.get("b", -1)) < 0 or int(E.get("a", -1)) < 0:
			continue
		var a := Vector2(V[E.v[0]][0], V[E.v[0]][1]) if V[E.v[0]] is Array else Vector2(V[E.v[0]].x, V[E.v[0]].y)
		var b := Vector2(V[E.v[1]][0], V[E.v[1]][1]) if V[E.v[1]] is Array else Vector2(V[E.v[1]].x, V[E.v[1]].y)
		var d := at.distance_to(Geometry2D.get_closest_point_to_segment(at, a, b))
		if d < bd:
			bd = d
			best = id
	return best


## The Unique tool on province p.
func _unique(p: int) -> void:
	var U: Dictionary = sc.map.unique
	var P: Dictionary = sc.map.provinces[p]
	if t_unique == "remove":
		var k0 := ""
		for k in UQ_RING:
			if int(U.get(k, -1)) == p:
				k0 = k
		if k0 == "":
			_say("No unique place there.")
			return
		_change(func():
			sc.map.unique[k0] = -1
			sc.map.unique[k0 + "Guard"] = -1)
		_say("%s taken away (its borders stay as they are)." % Game.UQ_NAME[k0])
		return
	if t_unique == "guard":
		var k1 := ""
		for k in UQ_RING:
			if int(U.get(k, -1)) >= 0 and sc.map.provinces[U[k]].nbr.has(p):
				k1 = k
		if k1 == "":
			_say("Click a province next to a unique place.")
			return
		_change(func(): _ring(k1, int(sc.map.unique[k1]), p))
		_say("%s's guard is %s." % [Game.UQ_NAME[k1], _pname(p)])
		return
	if P.get("lake", false) or _holder_is_start(p):
		_say("Not on a lake or a player's start.")
		return
	var nbrs: Array = P.nbr.filter(func(q): return not sc.map.provinces[q].get("lake", false))
	if nbrs.is_empty():
		_say("It needs a neighbour for its guard.")
		return
	_change(func():
		sc.map.unique[t_unique] = p
		var g: int = nbrs[0]
		for q in nbrs:   # (a neighbour it already opens onto, if there is one)
			for id in P.edges:
				var E: Dictionary = sc.map.edges[id]
				if (E.a == q or E.b == q) and E.open:
					g = q
		_ring(t_unique, p, g))
	_say("%s on %s; its guard is %s (Unique place: Its guard, to change it)." % [Game.UQ_NAME[t_unique], _pname(p), _pname(sc.map.unique[t_unique + "Guard"])])


## Close province p's borders round unique place k, but the way in from guard g (Death Mountain: no way in), and give
## it its terrain.
func _ring(k: String, p: int, g: int) -> void:
	sc.map.unique[k + "Guard"] = g
	var ter: String = UQ_RING[k][0]
	if ter != "":
		sc.map.provinces[p].terrain = ter
		sc.map.variants.erase(p)
	for id in sc.map.provinces[p].edges:
		var E: Dictionary = sc.map.edges[id]
		if int(E.get("b", -1)) < 0 or E.style == "river":
			continue
		var way_in: bool = k != "death" and (E.a == g or E.b == g)
		E.open = way_in
		E.style = null if way_in else UQ_RING[k][1]


func _show_selected() -> void:
	if sel_info == null:
		return
	if selected < 0 or selected >= sc.map.provinces.size():
		sel_info.text = "None picked."
		f_name.text = ""
		return
	var P: Dictionary = sc.map.provinces[selected]
	var v := preview.variant_of(selected) if preview != null else ""
	var h := _holder(selected)
	sel_info.text = "%s\n%s%s%s%s" % [_pname(selected), P.terrain.capitalize(), (", " + Game.VARIANT_NAME[v]) if v != "" else "",
		"  (locked name)" if sc.map.names.has(selected) else "", ("\n" + _player_name(h)) if h > 0 else ""]
	f_name.text = sc.map.names.get(selected, "")


func _lock_name() -> void:
	if selected < 0:
		_say("Pick a province first (Select, then click it).")
		return
	var t := f_name.text.strip_edges()
	if t == "":
		_unlock_name()
		return
	_change(func(): sc.map.names[selected] = t)


func _unlock_name() -> void:
	if selected < 0 or not sc.map.names.has(selected):
		return
	_change(func(): sc.map.names.erase(selected))


# --- what the map shows on top: the selected province, the brush, starts, the explored ---

## A province's outline as points to draw (its pts are [x, y] pairs, which PackedVector2Array(...) turns into zeros).
func _outline(P: Dictionary) -> PackedVector2Array:
	var out := PackedVector2Array()
	for q in P.pts:
		out.append(Vector2(q[0], q[1]))
	return out


func _draw_overlay() -> void:
	if preview == null:
		return
	var G: Dictionary = preview.G
	var font := ThemeDB.fallback_font
	for p in painting:
		overlay.draw_colored_polygon(_outline(G.provs[p]), Color(1, 1, 1, 0.35))
	if tool == "explore":
		for p in sc.preset.explored.get(1, []):
			overlay.draw_colored_polygon(_outline(G.provs[p]), Color(1, 0.9, 0.3, 0.3))
	if tool == "behland" and not beh_pick.is_empty() and int(beh_pick.i) < sc.behaviors.size():   # 0.47.9: the land a behavior wants (green), won't take (red)
		for x in [["want", Color(0.3, 1, 0.4, 0.4)], ["avoid", Color(1, 0.25, 0.2, 0.4)]]:
			for p in sc.behaviors[int(beh_pick.i)][x[0]]:
				if p >= 0 and p < G.provs.size():
					overlay.draw_colored_polygon(_outline(G.provs[p]), x[1])
	for p in sc.preset.get("reserved", {}):   # 0.47.9: plots kept for triggers: a blue square with how many
		if p >= 0 and p < G.provs.size():
			var c3: Vector2 = Vector2(G.provs[p].ic[0], G.provs[p].ic[1]) + Vector2(-30, 30) / cam.zoom.x
			var hs := 12.0 / cam.zoom.x
			overlay.draw_rect(Rect2(c3 - Vector2(hs, hs), Vector2(hs, hs) * 2), Color("#2b5fa8", 0.95))
			overlay.draw_string(font, c3 + Vector2(-hs, hs * 0.5), str(int(sc.preset.reserved[p])), HORIZONTAL_ALIGNMENT_CENTER, hs * 2, maxi(1, int(16.0 / cam.zoom.x)), Color.WHITE)
	var mk := 14.0 / cam.zoom.x   # 0.45.1: the dig sites (an X) and Bandit Gangs (a red ring, how many) placed by hand
	for d in sc.preset.get("digs", []):
		if d.prov >= 0 and d.prov < G.provs.size():
			var c: Vector2 = Vector2(G.provs[d.prov].ic[0], G.provs[d.prov].ic[1]) + Vector2(-60, 40)
			var col := Color("#c9a0ff") if Scenario.is_prize(str(d.item)) else Color("#ffe066")
			overlay.draw_line(c - Vector2(mk, mk), c + Vector2(mk, mk), Color(0, 0, 0, 0.8), mk * 0.6)
			overlay.draw_line(c - Vector2(mk, -mk), c + Vector2(mk, -mk), Color(0, 0, 0, 0.8), mk * 0.6)
			overlay.draw_line(c - Vector2(mk, mk), c + Vector2(mk, mk), col, mk * 0.35)
			overlay.draw_line(c - Vector2(mk, -mk), c + Vector2(mk, -mk), col, mk * 0.35)
	for dp in sc.preset.get("deposits", []):   # (0.45.2: Gold Deposits: a gold coin)
		if dp >= 0 and dp < G.provs.size():
			var c3: Vector2 = Vector2(G.provs[dp].ic[0], G.provs[dp].ic[1]) + Vector2(0, 70)
			overlay.draw_circle(c3, mk * 1.1, Color(0, 0, 0, 0.8))
			overlay.draw_circle(c3, mk * 0.9, Color("#f2c14e"))
			overlay.draw_string(font, c3 + Vector2(-mk * 0.5, mk * 0.4), "$", HORIZONTAL_ALIGNMENT_CENTER, mk, int(mk * 1.2), Color("#6b4a12"))
	for gg in sc.preset.get("gangs", []):
		if gg.prov >= 0 and gg.prov < G.provs.size():
			var c2: Vector2 = Vector2(G.provs[gg.prov].ic[0], G.provs[gg.prov].ic[1]) + Vector2(60, 40)
			var n := 0
			for k in gg.troops:
				n += int(gg.troops[k])
			overlay.draw_circle(c2, mk * 1.3, Color("#2f5a2a", 0.9) if gg.has("monster") or gg.has("undead") else Color("#7a1f1f", 0.85))
			overlay.draw_arc(c2, mk * 1.3, 0, TAU, 24, Color("#ff8c7a"), mk * 0.2)
			overlay.draw_string(font, c2 + Vector2(-mk * 0.8, mk * 0.45), str(n), HORIZONTAL_ALIGNMENT_CENTER, mk * 1.6, int(mk * 1.3), Color.WHITE)
			if str(gg.get("drop", "")) != "":
				overlay.draw_circle(c2 + Vector2(mk, -mk), mk * 0.45, Color("#ffe066"))
	if selected >= 0 and selected < G.provs.size():
		var pts := _outline(G.provs[selected])
		pts.append(pts[0])
		overlay.draw_polyline(pts, Color("#ffe066"), 6.0 / cam.zoom.x)
	var w: Dictionary = sc.map
	var dot := 7.0 / cam.zoom.x
	if tool in ["corner", "river"]:
		var used := {}
		for P in w.provinces:
			for v in P.verts:
				used[v] = true
		for v in used:
			overlay.draw_circle(MapEdit.vpos(w, v), dot, Color(1, 1, 1, 0.7))
	if corner_drag >= 0:
		for i in MapEdit.provinces_at(w, corner_drag):
			var line := PackedVector2Array()
			for v in w.provinces[i].verts:
				line.append(drag_to if v == corner_drag else MapEdit.vpos(w, v))
			line.append(line[0])
			overlay.draw_polyline(line, Color("#ffe066"), 4.0 / cam.zoom.x)
		overlay.draw_circle(drag_to, dot * 1.6, Color("#ffe066"))
	if tool == "raisealong":
		for P in w.provinces:
			for c in P.coast:
				if c[2] == 0:
					var on := coast_pick.has(MapEdit.coast_dir(P, c))
					overlay.draw_line(MapEdit.vpos(w, c[0]), MapEdit.vpos(w, c[1]), Color("#ffe066") if on else Color(1, 1, 1, 0.45), (12.0 if on else 4.0) / cam.zoom.x)
					overlay.draw_circle(MapEdit.vpos(w, c[0]), dot, Color(1, 1, 1, 0.7))
	if not river_path.is_empty():
		var rl := PackedVector2Array(river_path.map(func(v): return MapEdit.vpos(w, v)))
		if rl.size() > 1:
			overlay.draw_polyline(rl, Color("#5ab4ff"), 8.0 / cam.zoom.x)
		for q in rl:
			overlay.draw_circle(q, dot * 1.5, Color("#5ab4ff"))
	if tool == "split" and shape_from.size() == 2:
		overlay.draw_circle(shape_from[1], dot * 1.5, Color("#ff7b5a"))
		overlay.draw_line(shape_from[1], get_global_mouse_position(), Color("#ff7b5a"), 4.0 / cam.zoom.x)
	if tool == "merge" and shape_from.size() == 1 and shape_from[0] < G.provs.size():
		overlay.draw_colored_polygon(_outline(G.provs[shape_from[0]]), Color(1, 0.6, 0.3, 0.35))
	var starts := [[1, sc.player.start]]
	for i in sc.computers.size():
		starts.append([i + 2, sc.computers[i].start])
	for s in starts:
		if s[1] < 0 or s[1] >= G.provs.size():
			continue
		var c: Vector2 = Vector2(G.provs[s[1]].c[0], G.provs[s[1]].c[1]) if G.provs[s[1]].c is Array else G.provs[s[1]].c
		var r := 28.0 / cam.zoom.x
		overlay.draw_circle(c + Vector2(0, -60), r, Color("#1d3557"))
		overlay.draw_arc(c + Vector2(0, -60), r, 0, TAU, 24, Color.WHITE, 3.0 / cam.zoom.x)
		overlay.draw_string(font, c + Vector2(-r * 0.6, -60 + r * 0.4), "P%d" % s[0], HORIZONTAL_ALIGNMENT_LEFT, -1, int(26 / cam.zoom.x), Color.WHITE)


# =================================================================================================================
# files and Test Play

## 0.47.6: what is still being typed counts: the focused text box gives its text to the scenario before it is saved
## or played (the buttons and Ctrl+S don't take the focus from it, and the panel then showed the old text again).
func _commit_text() -> void:
	if not is_inside_tree():
		return
	var fo := get_viewport().gui_get_focus_owner()
	if fo != null and (fo is LineEdit or fo is TextEdit) and ui.is_ancestor_of(fo):
		if fo.get_parent() is SpinBox:
			fo.get_parent().apply()
		fo.release_focus()


func _save() -> void:
	_commit_text()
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
	_change(func(): sc = got)
	dirty = false
	selected = -1
	_refresh(false)
	_say("Opened %s." % path)


## 0.46.0: the Briefing Editor for this scenario (saved first, so it is in the list there).
const BRIEFING_SCENE := "res://scenes/briefing_editor.tscn"

func _open_briefing() -> void:
	_save()
	if dirty:
		return
	kept = {"sc": sc, "undo": undo, "redo": redo, "dirty": dirty}
	var be: GDScript = load("res://scripts/editor/briefing_editor.gd")
	be.open_id = sc.id
	be.from_editor = true
	if play_scene != "":
		get_tree().change_scene_to_file(BRIEFING_SCENE)


func _test_play() -> void:
	_commit_text()
	var why := Scenario.check(sc)
	if not why.is_empty():
		_say("Fix the problems first (the Scenario tab lists them).")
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
			_zoom(1.15)
		elif ev.button_index == MOUSE_BUTTON_WHEEL_DOWN and ev.pressed:
			_zoom(1.0 / 1.15)
		elif ev.button_index in [MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]:
			dragging = ev.pressed
		elif ev.button_index == MOUSE_BUTTON_LEFT:
			lefting = ev.pressed
			if ev.pressed:
				click(get_global_mouse_position())
			else:
				_paint_done()
				_corner_done()
	elif ev is InputEventMouseMotion:
		if dragging:
			cam.position -= ev.relative / cam.zoom.x
		var at := get_global_mouse_position()
		var p := map.province_at(at)
		if corner_drag >= 0:
			drag_to = at
		if corner_drag >= 0 or (tool == "split" and shape_from.size() == 2):
			overlay.queue_redraw()
		if lefting and tool == "terrain" and p >= 0 and not painting.has(p):
			painting[p] = true
			overlay.queue_redraw()
		if p >= 0 and preview != null:
			var P: Dictionary = sc.map.provinces[p]
			hover.text = "%s · %s%s" % [_pname(p), P.get("terrain", "?"), "  (locked name)" if sc.map.names.has(p) else ""]
		else:
			hover.text = ""
	elif ev is InputEventKey and ev.pressed and not ev.echo:
		if ev.keycode == KEY_ESCAPE:
			_set_tool("select")
		elif ev.keycode == KEY_ENTER and tool == "raisealong":
			_finish_land()
		elif ev.keycode == KEY_ENTER and tool == "river":
			_finish_river()
		elif ev.ctrl_pressed and ev.keycode == KEY_Z:
			_undo()
		elif ev.ctrl_pressed and ev.keycode == KEY_Y:
			_redo()
		elif ev.ctrl_pressed and ev.keycode == KEY_S:
			_save()


## A left click on the map at world point at: picks the province and uses the tool on it.
func click(at: Vector2) -> void:
	if tool in SHAPE_TOOLS:
		_shape_click(at)
		return
	var p := map.province_at(at)
	if p < 0:
		return
	selected = p
	_use_tool(p, at)
	_show_selected()
	overlay.queue_redraw()


func _zoom(by: float) -> void:
	var before := get_global_mouse_position()
	cam.zoom = (cam.zoom * by).clamp(Vector2(0.03, 0.03), Vector2(3, 3))
	cam.force_update_scroll()
	cam.position += before - get_global_mouse_position()
	overlay.queue_redraw()


func _process(dt: float) -> void:
	var pan := Vector2.ZERO
	var fo := get_viewport().gui_get_focus_owner()
	if not (fo is LineEdit or fo is TextEdit or fo is SpinBox):
		if Input.is_key_pressed(KEY_LEFT) or Input.is_key_pressed(KEY_A):
			pan.x -= 1
		if Input.is_key_pressed(KEY_RIGHT) or Input.is_key_pressed(KEY_D):
			pan.x += 1
		if Input.is_key_pressed(KEY_UP) or Input.is_key_pressed(KEY_W):
			pan.y -= 1
		if (Input.is_key_pressed(KEY_DOWN) or Input.is_key_pressed(KEY_S)) and not Input.is_key_pressed(KEY_CTRL):
			pan.y += 1
	if pan != Vector2.ZERO:
		cam.position += pan * 900.0 * dt / cam.zoom.x
		overlay.queue_redraw()


# =================================================================================================================
# Quests and Triggers (step 5; the rules: Scenario's triggers)

const CAUSE_TEXT := {"building": "Has buildings", "unit": "Has units", "resource": "Has resources", "tech": "Has researched",
	"provinces": "Has provinces", "explored": "Has explored", "alliance": "Is allied with", "war": "Is at war with",
	"item": "Has in the Reliquary (or has the artifact)", "carried": "Carries (a Wayfinder's pack)", "bandits": "Bandits left on the map", "bandits_killed": "Bandits destroyed in a province", "time": "Time has passed", "timer": "A timer reads",
	"choice": "The player chose", "holds": "Holds the province", "met": "Has met (a nation)", "power": "Has Army Power", "invaded": "Enemy soldiers are in the land of",
	"declared": "Declares war on (the moment it happens)", "flirt": "Flirts with a leader (the moment it happens)", "growl": "Growls at a leader (the moment it happens)",
	"developed": "Has developed a province", "occupies": "Occupies a province (or owns it)", "war_over": "A war of theirs ends (the moment it happens)", "raided": "A relic is raided from their Reliquary (the moment it happens)",
	"jailed": "Their leader is in the Dungeon", "prisoners": "Leaders in the Dungeon", "fired": "A trigger has fired"}
const EFFECT_TEXT := {"notify": "Message (pauses the game)", "victory": "Victory Card", "defeat": "Defeat Card", "quest": "Set a quest",
	"spawn_unit": "Spawn units", "spawn_building": "Spawn a building", "resource": "Give resources (less than 0 takes)",
	"tech": "Give research", "timer": "Start a timer (or stop one)", "wait": "Wait",
	"ask": "Message with a choice (pauses the game)", "state": "Put a nation to sleep, or wake it", "plays_as": "Change how a nation plays",
	"attack": "When a nation attacks", "demand": "What a nation demands at 100 warscore", "stance": "Set a nation's attitude (friend, neutral, enemy)",
	"ally": "Make an alliance now", "unally": "End an alliance now", "declare_war": "Declare war now", "peace": "Make peace now",
	"guard": "Set a nation's rally point", "help": "Send help when enemies enter a nation's land",
	"behavior": "Set a nation's AI behavior (from the AI tab)", "give_prov": "Give a province to a nation", "explore": "Explore a province",
	"meet": "Two nations meet", "lock": "Prohibit or allow a diplomatic action",
	"imprison": "Imprison a nation's leader", "free": "Free a nation's leader",
	"storm": "Storm: wipe out what a player has on a terrain", "sound": "Play a sound", "artifact": "Give an artifact",
	"mob": "Spawn a gang, Ghouls or creatures",
	"way": "Open a way: bridge, Underworld Passage or path through the woods"}
## 0.47.6: a line under the ones that need explaining.
const STEP_NOTE := {
	"free": "He leaves the Dungeon, and his cell is empty. His nation doesn't wake up or come back: use the other effects for that. Imprison puts him back, even when his nation is gone.",
	"storm": "Its provinces on that terrain become nobody's, with all that is built there, and its armies and workers there are gone, in anyone's land. Its capital and those in it are spared. Other nations lose nothing.",
	"artifact": "The nation has it for good, and the player sees it in a pop-up. To start a later mission with it, add it on that mission's Players tab.",
	"sound": "Your own: put an mp3, ogg or wav in the game's folder scenarios/sounds, then open the scenario again.",
	"fired": "True from the moment that trigger fires, and for the rest of the mission. Its effects may still be running if it has Waits.",
	"imprison": "The leader's portrait goes into Player 1's Dungeon (place one on the Setup tab: Building). The nation's wars end and it goes dormant, keeping the land it has left. A leader whose nation Player 1 or an ally annexes goes there by itself.",
	"occupies": "Its armies hold the province in a war, before any peace. For a nation's capital, pick the province it starts in.",
	"raided": "Someone who won a war against them takes it in the peace. Have a nation want this with its behavior: At 100 warscore.",
	"war_over": "However it ended: provinces taken, white peace, or a leader imprisoned.",
	"behavior": "It replaces everything the nation was told before: its attitudes, attacks, its rally point, whom it helps, and whether it is dormant.",
	"give_prov": "With its buildings, whoever holds it; an unclaimed one becomes an outpost. A capital can't be given.",
	"meet": "The same as finding them with a Wayfinder: they appear in Diplomacy. Then \"Has met\" comes true.",
	"lock": "It holds until a trigger allows it again. \"Ending their alliance\" and \"Making peace\" hold both ways, and a held alliance doesn't fall apart over a low opinion either. Triggers themselves can still do all of it.",
	"spawn_building": "It goes on a plot reserved there first (Setup tab: Reserve plot). With none reserved and every plot taken, nothing is built.",
	"mob": "They are hostile to everyone and stay in their province. \"Bandits left on the map\" and \"Bandits destroyed in a province\" see them: gangs and Ghouls as Bandit Gangs, creatures as Monsters.",
	"way": "Pick the two provinces on each side of a closed border: a river gets a bridge, mountains an Underworld Passage (Necromancy), trees a path through the woods (Herbomancy's Speak with the Forest). It is there at once (a Wait before it gives them time to build), and anyone may use it.",
	"ask": "The answer is remembered by the choice's name: \"The player chose\" checks it in this mission, and a later mission can open by it (its Scenario tab).",
	"flirt": "Leaders of the same race, a man and a woman. Set the trigger to Repeats to answer it every time.",
	"growl": "Only a Swampling player can growl. Set the trigger to Repeats to answer it every time.",
	"state": "Dormant: no income, no building, training, moving or diplomacy, even when attacked, until a trigger sets it Awake.",
	"attack": "Works for every difficulty. Never during a truce, against an ally, or while dormant. No shared border needed, but its armies need an open way there: closed borders stop them, and so does the land of a nation they are neither allied nor at war with. An Easy nation goes on the offensive only when it is much the stronger.",
	"stance": "Always friend: agrees to an alliance when asked, +100 opinion, and never attacks them, names them an enemy or joins a war against them. Two computer nations ally by themselves, again as soon as a truce is over.\nAlways neutral: no alliance, no attack, no joining wars against them; nothing changes its opinion.\nAlways enemy: proclaims them its enemy and never takes it back, −100 opinion, no alliance. When it attacks is its own judgment, or \"When a nation attacks\".",
	"demand": "Taken at 100 warscore without asking; nothing is demanded before that.",
	"declare_war": "At once: whatever the border, cost or truce; an alliance between them ends.",
	"help": "The armies stay under their own nation's control. They join the war, leave their rally point to fight the invaders, and go back after. The nations must be allied to enter each other's land.",
	"guard": "Its armies gather there while it is at peace. At war they leave it to fight. It must be the nation's own province: while it isn't, the rally point does nothing. No province: no rally point."}
const CAUSE_PARAMS := {"building": ["player", "cmp", "n", "what"], "unit": ["player", "cmp", "n", "what"], "resource": ["player", "cmp", "n", "what"],
	"tech": ["player", "what"], "provinces": ["player", "cmp", "n"], "explored": ["player", "prov"], "alliance": ["player", "other"],
	"war": ["player", "other"], "item": ["player", "what"], "carried": ["player", "what"], "bandits": ["what", "cmp", "n"], "bandits_killed": ["what", "prov", "cmp", "n"], "time": ["cmp", "n"], "timer": ["what", "cmp", "n"],
	"choice": ["what", "answer"], "holds": ["player", "prov"], "met": ["player", "other"], "power": ["player", "cmp", "n"], "invaded": ["player", "other"],
	"declared": ["player", "other"], "flirt": ["player", "other", "n"], "growl": ["player", "other", "mood", "n"],
	"developed": ["player", "prov", "cmp", "n"], "occupies": ["player", "prov"], "war_over": ["player", "other"], "raided": ["player", "other", "what"], "jailed": ["player"], "prisoners": ["cmp", "n"], "fired": ["what"]}
const EFFECT_PARAMS := {"notify": ["speaker", "title", "text"], "victory": [], "defeat": [], "quest": ["what", "status"],
	"spawn_unit": ["player", "prov", "what", "n"], "spawn_building": ["player", "prov", "what"], "resource": ["player", "what", "n"],
	"tech": ["player", "what"], "timer": ["what", "type", "n", "show"], "wait": ["n"],
	"ask": ["what", "speaker", "title", "text", "answers"], "state": ["player", "type"], "plays_as": ["player", "what"],
	"attack": ["player", "other", "type", "third", "n"], "demand": ["player", "type"], "stance": ["player", "other", "type"],
	"ally": ["player", "other"], "unally": ["player", "other"], "declare_war": ["player", "other", "type"], "peace": ["player", "other"],
	"guard": ["player", "prov"], "help": ["player", "other", "type"],
	"way": ["player", "type", "prov", "to"], "mob": ["what", "n", "prov", "item", "looks"],
	"behavior": ["player", "what"], "give_prov": ["player", "prov"], "explore": ["player", "prov"], "meet": ["player", "other"], "lock": ["player", "other", "what", "type"], "imprison": ["player"], "free": ["player"],
	"storm": ["player", "what", "type"], "sound": ["what"], "artifact": ["player", "what"]}
const ANYONE := {"met": "Anyone", "lock": "Everyone", "invaded": "Anyone", "declared": "Anyone", "war_over": "Anyone", "raided": "Anyone", "stance": "Everyone", "attack": "Everyone (only for Never)"}   # (these may name no nation in particular: 0)
const MODE_TEXT := [["and", "All of these (AND)"], ["or", "Any of these (OR)"], ["xor", "Exactly one (XOR)"], ["xand", "All or none (XAND)"], ["nand", "Not all of these (NAND)"]]
## 0.47.13: the word between two causes, by how they are combined.
const JOIN_TEXT := {"and": "AND", "or": "OR", "xor": "OR (only one of them)", "xand": "AND (all or none)", "nand": "AND (but not all)"}
## 0.47.13: what the two "+ Add" lists offer until other ones are ticked in the Triggers List: Daniel's missions' most used, then the likeliest.
const QUICK := {"causes": ["provinces", "choice", "timer", "jailed", "war", "occupies", "explored", "time", "fired", "bandits", "holds", "flirt", "declared", "met", "alliance"],
	"effects": ["notify", "quest", "wait", "behavior", "resource", "ask", "spawn_unit", "victory", "declare_war", "timer", "imprison", "explore", "meet", "ally", "defeat"]}
const CMP_TEXT := [["at_least", "at least"], ["at_most", "at most"], ["exactly", "exactly"]]


func _fill_quests() -> void:
	UiKit.clear(tab_quests)
	var v := tab_quests
	v.add_child(_wrap("Main quests are hidden, active or completed; side quests can also fail. Triggers change them (Set a quest).", 14))
	for i in sc.quests.size():
		var Q: Dictionary = sc.quests[i]
		_head(v, "%s quest %s" % ["Main" if Q.kind == "main" else "Side", Q.id], 17)
		_row(v, "Kind", _options([["main", "Main"], ["side", "Side"]], Q.kind, func(k): _quest_kind(i, k)))
		_row(v, "Title", _edit("what the player sees", func(t): if _there(sc.quests, i, Q) and t != Q.title: _change(func(): sc.quests[i].title = t, false), Q.title))
		var te := TextEdit.new()
		te.text = Q.text
		te.custom_minimum_size = Vector2(0, 60)
		te.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
		te.placeholder_text = "what to do"
		te.focus_exited.connect(func(): if _there(sc.quests, i, Q) and te.text != Q.text: _typed(func(): _change(func(): sc.quests[i].text = te.text, false)))
		v.add_child(te)
		var st: Array = Scenario.MAIN_STATUS if Q.kind == "main" else Scenario.SIDE_STATUS
		var r := _row(v, "At the start", _options(st.map(func(x): return [x, x.capitalize()]), Q.status, func(k): _change(func(): sc.quests[i].status = k, false)))
		r.add_child(_button("Remove", func(): _change(func(): sc.quests.remove_at(i), false), "Take this quest out"))
	var add := HBoxContainer.new()
	add.add_child(_button("Add a main quest", func(): _add_quest("main")))
	add.add_child(_button("Add a side quest", func(): _add_quest("side")))
	v.add_child(add)


func _quest_kind(i: int, k: String) -> void:
	_change(func():
		sc.quests[i].kind = k
		if k == "main" and sc.quests[i].status == "failed":
			sc.quests[i].status = "hidden", false)


func _add_quest(kind: String) -> void:
	var n := 1
	while sc.quests.any(func(q): return q.id == "q%d" % n):
		n += 1
	_change(func(): sc.quests.append({"id": "q%d" % n, "kind": kind, "title": "", "text": "", "status": "active" if kind == "main" else "hidden"}), false)


# --- AI tab (0.47.9): behaviors, each a whole way to play that a trigger (or the Players tab) gives a computer nation ---

func _beh_name(b: Dictionary) -> String:
	return str(b.name) if str(b.name) != "" else str(b.id)


func _fill_ai() -> void:
	UiKit.clear(tab_ai)
	var v := tab_ai
	v.add_child(_wrap("A behavior is a whole way to play. Give one to a computer nation at the start (Players tab), or later with the trigger effect \"%s\"." % EFFECT_TEXT.behavior, 14))
	for i in sc.behaviors.size():
		var B: Dictionary = sc.behaviors[i]
		var row := HBoxContainer.new()
		var hb := _button(("▼ " if i == beh_open else "▶ ") + _beh_name(B), func():
			beh_open = -1 if beh_open == i else i
			_queue_fill(), "Show or hide its settings")
		hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hb.alignment = HORIZONTAL_ALIGNMENT_LEFT
		row.add_child(hb)
		row.add_child(_button("Copy", func():
			beh_open = sc.behaviors.size()
			_change(func(): _new_behavior(sc.behaviors[i]), false), "Another one like it"))
		row.add_child(_button("Remove", func(): _change(func(): sc.behaviors.remove_at(i), false), "Take this behavior out"))
		v.add_child(row)
		if i == beh_open:
			_beh_rows(v, i)
		v.add_child(HSeparator.new())
	v.add_child(_button("Add a behavior", func():
		beh_open = sc.behaviors.size()
		_change(func(): _new_behavior({}), false)))


func _new_behavior(from: Dictionary) -> void:
	var n := 1
	while sc.behaviors.any(func(b): return b.id == "b%d" % n):
		n += 1
	var b: Dictionary = from.duplicate(true)
	b.id = "b%d" % n
	b.name = (_beh_name(from) + " (copy)") if not from.is_empty() else "Behavior %d" % n
	sc.behaviors.append(Scenario.behavior(b))


func _beh_rows(v: VBoxContainer, i: int) -> void:
	var B: Dictionary = sc.behaviors[i]
	var put := func(k: String, x) -> void:
		if _there(sc.behaviors, i, B) and B[k] != x:
			_change(func(): sc.behaviors[i][k] = x, false)
	_row(v, "Name", _edit("what you call it", func(t): put.call("name", t.strip_edges()), B.name))
	_row(v, "Plays as", _options([["", "As it is"]] + Ai.rule_sets().map(func(x): return [x[0], x[1]]), B.ai, func(x): put.call("ai", x)))
	_row(v, "It is", _options([[false, "Awake"], [true, "Dormant (does nothing)"]], B.dormant, func(x): put.call("dormant", x)))
	_head(v, "What it puts first", 16)
	for k in Scenario.PRIOS:
		var ob := _options(Scenario.LEVELS, B.prio[k[0]], func(x): _change(func(): sc.behaviors[i].prio[k[0]] = x, false))
		ob.tooltip_text = {"expand": "How fast and how far it claims new provinces (None: it stays as it is)", "economy": "Gold mines, markets, lumber mills and storage (it always feeds itself)",
			"army": "How large an army it keeps, and Barracks (None: it trains no soldiers)", "research": "Temples, forges and mage towers (None: it learns nothing)"}[k[0]]
		_row(v, k[1], ob)
	var mx := _spin(0, 199, B.max)
	mx.tooltip_text = "0: as many as its difficulty and Expansion say"
	mx.value_changed.connect(func(x): put.call("max", int(x)))
	_row(v, "Provinces at most", mx)
	_head(v, "Land", 16)
	for k in [["want", "Wants", "It claims these first, and strikes for them in a war"], ["avoid", "Won't take", "It never settles these"]]:
		v.add_child(_wrap("%s: %s" % [k[1], ", ".join(B[k[0]].map(func(p): return _pname(p))) if not B[k[0]].is_empty() else "nothing in particular" if k[0] == "want" else "none"], 13))
		var r := HBoxContainer.new()
		r.add_child(_button("Pick on the map…", func():
			beh_pick = {"i": i, "key": k[0]}
			_set_tool("behland"), k[2]))
		if not B[k[0]].is_empty():
			r.add_child(_button("Clear", func(): put.call(k[0], [])))
		v.add_child(r)
	var gr := HBoxContainer.new()
	gr.add_child(_label(_pname(B.guard) if B.guard >= 0 else "none", 14))
	gr.add_child(_button("Pick…", func():
		beh_pick = {"i": i, "key": "guard"}
		_set_tool("behland"), "Its armies gather there while it is at peace. At war it is ignored, and also while the nation doesn't hold the province"))
	if B.guard >= 0:
		gr.add_child(_button("None", func(): put.call("guard", -1)))
	_row(v, "Rally point", gr)
	_head(v, "Attitudes", 16)
	var all: Array = [[0, "Everyone else"]] + range(1, 2 + sc.computers.size()).map(func(n): return [n, _short_name(n)])
	for n in all:
		_row(v, n[1], _options(Scenario.STANCES, B.stances.get(n[0], "normal"), func(x): _change(func():
			if x == "normal":
				sc.behaviors[i].stances.erase(n[0])
			else:
				sc.behaviors[i].stances[n[0]] = x, false)))
	_head(v, "War", 16)
	var wa := _spin(0, 1000, B.war_at)
	wa.tooltip_text = "It declares war on a neighbor by its own judgment once its army is this many percent as strong as theirs: 100 is even, 200 twice as strong, 50 half as strong. 0: as its difficulty does (Easy never does)"
	wa.value_changed.connect(func(x): put.call("war_at", int(x)))
	_row(v, "War threshold %", wa)
	_row(v, "In a war", _options(Scenario.POSTURES, B.posture, func(x): put.call("posture", x)))
	var tg := _options(Scenario.TOGETHER, B.together, func(x): put.call("together", x))   # (0.47.18)
	tg.tooltip_text = "Attacks together with its allies: those with the same setting who are at war with the same enemy count their armies as one, gather near that enemy, and march when most have come and they are strong enough. One great army: all in the same province, step by step. Near each other: each in a province of its own around the others; they take weak provinces separately and all go in at once where the enemy stands"
	_row(v, "With its allies", tg)
	_row(v, "At 100 warscore", _options(Scenario.DEMANDS, B.demand, func(x): put.call("demand", x)))
	var pm := _spin(0, 100000, B.power_max)   # (0.47.15)
	pm.step = 100
	pm.tooltip_text = "It trains no more soldiers at this Army Power, at war too, and starts again when it falls below. What it has stays: soldiers from triggers and better gear can take it higher. 0: no limit"
	pm.value_changed.connect(func(x): put.call("power_max", int(x)))
	_row(v, "Army Power at most", pm)
	var mine: Array = sc.computers.filter(func(c): return str(c.get("behavior", "")) == B.id or B.id == "").map(func(c): return c.race)   # (0.47.17)
	var pf: Array = Scenario.PREFERS + sc.designs.filter(func(d): return mine.is_empty() or mine.has(d.race) or B.prefer == d.id).map(func(d): return [d.id, d.name])
	var po := _options(pf, B.prefer, func(x): put.call("prefer", x))
	po.tooltip_text = "About three in four of the soldiers it trains. Riders, Ogres and Champions need their research: it builds the Stable (or Ogre Cave) beside its Barracks itself"
	_row(v, "Trains mostly", po)
	var sf := _check("Never keeps its enemies' home country", 14)
	sf.tooltip_text = "In a peace it doesn't take swamp when it isn't a Swampling nation (nor the others' home terrain), unless it held that province before. It does occupy such provinces during the war, for the warscore"
	sf.button_pressed = B.stay_off
	sf.toggled.connect(func(on): put.call("stay_off", on))
	v.add_child(sf)
	var ls := _spin(0, 99, B.lose)   # (0.47.12)
	ls.tooltip_text = "Whoever beats it, it gives up at most this many provinces in one peace. Its capital only goes with its last ones. 0: no limit"
	ls.value_changed.connect(func(x): put.call("lose", int(x)))
	_row(v, "Loses at most", ls)
	if B.lose > 0:
		var lm := _spin(0, 99, B.lose_more)
		lm.tooltip_text = "The limit grows by this many each time it has lost land in a war. 0: always the same"
		lm.value_changed.connect(func(x): put.call("lose_more", int(x)))
		_row(v, "   more each time", lm)
	var so := _check("The wars it declares stay between the two", 14)
	so.tooltip_text = "The allies of the nation it attacks aren't drawn in"
	so.button_pressed = B.solo
	so.toggled.connect(func(on): put.call("solo", on))
	v.add_child(so)
	v.add_child(_label("When it attacks:", 14))
	for n in all:
		var A: Dictionary = B.attacks.get(n[0], {"type": "normal", "n": 120.0, "third": 0})
		_row(v, n[1] if n[0] != 0 else "Everyone", _options(Scenario.ATTACKS if n[0] != 0 else Scenario.ATTACKS.slice(0, 2), A.type, func(x): _change(func():
			if x == "normal":
				sc.behaviors[i].attacks.erase(n[0])
			else:
				var a2: Dictionary = A.duplicate()
				a2.type = x
				if x == "power" and A.type != "power":
					a2.n = 500.0
				elif x != "power" and A.type in ["power", "normal"]:
					a2.n = 120.0
				sc.behaviors[i].attacks[n[0]] = a2, false)))
		if A.type == "with":
			_row(v, "   after", _options([[0, "(pick one)"]] + all.slice(1).filter(func(y): return y[0] != n[0]), A.third, func(x): _change(func(): sc.behaviors[i].attacks[n[0]].third = x, false)))
		if not A.type in ["normal", "never"]:
			var ns := _spin(0, 99999, A.n)
			ns.value_changed.connect(func(x): if _there(sc.behaviors, i, B) and B.attacks.has(n[0]): _change(func(): sc.behaviors[i].attacks[n[0]].n = float(x), false))
			_row(v, "   Army Power" if A.type == "power" else "   seconds", ns)
	v.add_child(_label("Sends help when enemies enter the land of:", 14))
	for n in all.slice(1):
		var cb := _check(n[1], 14)
		cb.button_pressed = B.help.has(n[0])
		cb.toggled.connect(func(on): _change(func():
			if on:
				sc.behaviors[i].help.append(n[0])
			else:
				sc.behaviors[i].help.erase(n[0]), false))
		v.add_child(cb)
	v.add_child(_wrap("What is said about the nation that has this behavior itself is left out.", 12))


## 0.45.12: the Triggers tab: a short list (each trigger's name, causes and effects in a line) that opens the
## Triggers window, where each trigger has its own tab.
func _fill_triggers() -> void:
	UiKit.clear(tab_triggers)
	var v := tab_triggers
	v.add_child(_wrap("A trigger fires when its causes come true (a repeating one each time they come true again); its effects run in order, a Wait holding back the ones after it.", 14))
	v.add_child(_button("Open the Triggers window", func(): _open_triggers(trig_sel), "Every trigger in its own tab, easier to read"))
	for i in sc.triggers.size():
		var T: Dictionary = sc.triggers[i]
		var row := HBoxContainer.new()
		var hl := _label(_trig_title(i), 16)
		hl.add_theme_color_override("font_color", Color("#f6d97b"))
		hl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hl.clip_text = true
		row.add_child(hl)
		row.add_child(_button("Open", func(): _open_triggers(i), "Open this trigger in the Triggers window"))
		v.add_child(row)
		v.add_child(_wrap(_trig_summary(T), 13))
		v.add_child(HSeparator.new())
	v.add_child(_button("Add a trigger", func():
		_open_triggers(sc.triggers.size())
		trig_force = sc.triggers.size()
		_add_trigger()))
	if trig_win != null:
		_fill_trig_win()


func _trig_title(i: int) -> String:
	var T: Dictionary = sc.triggers[i]
	return "%s%s" % [T.id, (": " + str(T.name)) if str(T.name) != "" else ""]


## A trigger in a line: "When: ... Then: ..." (full: its causes with what they are set to).
func _trig_summary(T: Dictionary, full := false) -> String:
	var f: Array = T.effects.map(func(e): return EFFECT_TEXT.get(e.kind, e.kind))
	return "%s. When: %s.  Then: %s." % ["Repeats" if T.repeat else "Once", _logic_words(T, full) if not T.causes.is_empty() else "nothing yet", ", ".join(f) if not f.is_empty() else "nothing yet"]


## 0.47.13: T's causes as one line of logic: "A AND NOT (B OR C)".
func _logic_words(T: Dictionary, full: bool) -> String:
	var say := func(c: Dictionary) -> String:
		var w: String = _step_words(c, true) if full else "%s%s" % ["NOT " if c.get("not", false) else "", str(CAUSE_TEXT.get(c.kind, c.kind)).get_slice(" (", 0)]
		return w
	var join := func(mode: String, L: Array) -> String:
		if L.size() < 2 and mode != "nand":
			return "".join(L)
		match mode:
			"xor":
				return "exactly one of: " + ", ".join(L)
			"xand":
				return "all or none of: " + ", ".join(L)
			"nand":
				return "not all of: " + ", ".join(L)
		return (" OR " if mode == "or" else " AND ").join(L)
	var out: Array = _in_group(T, 0).map(func(j): return say.call(T.causes[j]))
	for G in T.get("groups", []):
		var js := _in_group(T, G.id)
		if not js.is_empty():
			out.append("%s(%s)" % ["NOT " if G.get("not", false) else "", join.call(G.mode, js.map(func(j): return say.call(T.causes[j])))])
	return join.call(T.mode, out)


## The places in T's list of the causes in group gid (0: those in none).
func _in_group(T: Dictionary, gid: int) -> Array:
	var ids: Array = T.get("groups", []).map(func(x): return int(x.id))
	return range(T.causes.size()).filter(func(j): return (int(T.causes[j].get("g", 0)) if ids.has(int(T.causes[j].get("g", 0))) else 0) == gid)


func _group_name(T: Dictionary, gid: int) -> String:
	for k in T.get("groups", []).size():
		if int(T.groups[k].id) == gid:
			return "Group %s" % char(65 + k % 26)
	return "No group"


## The When side: the causes in no group, then a box for each group, with AND or OR between them.
func _when_rows(v: VBoxContainer, i: int) -> void:
	var T: Dictionary = sc.triggers[i]
	var first := true
	for j in _in_group(T, 0):
		if not first:
			_joiner(v, T.mode)
		first = false
		if trig_compact:
			_step_line(v, i, "causes", j)
		else:
			_step_box(v, i, "causes", j)
	for k in T.get("groups", []).size():
		var G: Dictionary = T.groups[k]
		if not first:
			_joiner(v, T.mode)
		first = false
		var box := PanelContainer.new()
		var bs := StyleBoxFlat.new()
		bs.bg_color = Color(0.62, 0.82, 1.0, 0.07)
		bs.set_border_width_all(2)
		bs.border_color = Color("#e08a7a", 0.8) if G.get("not", false) else Color("#9fd0ff", 0.55)
		bs.set_corner_radius_all(6)
		bs.set_content_margin_all(10)
		box.add_theme_stylebox_override("panel", bs)
		v.add_child(box)
		var gv := VBoxContainer.new()
		gv.add_theme_constant_override("separation", 8)
		box.add_child(gv)
		var top := HBoxContainer.new()
		var gl := _label(_group_name(T, G.id), 17)
		gl.add_theme_color_override("font_color", Color("#9fd0ff"))
		top.add_child(gl)
		top.add_child(_not_box(bool(G.get("not", false)), func(on): _change(func(): sc.triggers[i].groups[k]["not"] = on, false), "Turn the whole group round: true when what it says is false"))
		top.add_child(_options(MODE_TEXT, G.mode, func(x): _change(func(): sc.triggers[i].groups[k].mode = x, false)))
		top.add_child(_button("Ungroup", func(): _change(func(): _drop_group(i, k, true), false), "Take the box away and keep its causes"))
		top.add_child(_button("✗", func(): _change(func(): _drop_group(i, k, false), false), "Take the group out with its causes"))
		gv.add_child(top)
		var js := _in_group(T, G.id)
		for n in js.size():
			if n > 0:
				_joiner(gv, G.mode)
			if trig_compact:
				_step_line(gv, i, "causes", js[n])
			else:
				_step_box(gv, i, "causes", js[n])
		if js.is_empty():
			gv.add_child(_wrap("Empty: it counts for nothing until it has a cause.", 13))
		if not trig_compact:
			gv.add_child(_add_list(i, "causes", G.id))


func _joiner(v: VBoxContainer, mode: String) -> void:
	var l := _label(JOIN_TEXT.get(mode, "AND"), 15)
	l.add_theme_color_override("font_color", Color("#f6d97b"))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(l)


func _not_box(on: bool, f: Callable, tip: String) -> CheckBox:
	var cb := _check("NOT", 14)
	cb.button_pressed = on
	cb.tooltip_text = tip
	if on:
		for k in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
			cb.add_theme_color_override(k, Color("#ff9d8a"))
	cb.custom_minimum_size.x = 66   # (the theme's box is wider than it says: NOT was cut to NO)
	cb.toggled.connect(func(on):
		if not _stale(cb):
			f.call(on))
	return cb


func _add_group(i: int) -> void:
	_change(func():
		var T: Dictionary = sc.triggers[i]
		if not T.has("groups"):
			T.groups = []
		T.groups.append({"id": T.groups.reduce(func(a, x): return maxi(a, int(x.id)), 0) + 1, "mode": "and", "not": false}), false)


func _drop_group(i: int, k: int, keep: bool) -> void:
	var T: Dictionary = sc.triggers[i]
	var gid: int = T.groups[k].id
	if keep:
		for c in T.causes:
			if int(c.get("g", 0)) == gid:
				c.erase("g")
	else:
		T.causes = T.causes.filter(func(c): return int(c.get("g", 0)) != gid)
	T.groups.remove_at(k)
	if T.groups.is_empty():
		T.erase("groups")


## A new trigger's id: one no trigger has, and none still names ("A trigger has fired").
func _free_tid() -> String:
	var n := 1
	while sc.triggers.any(func(t): return t.id == "t%d" % n or t.causes.any(func(c): return c.kind == "fired" and str(c.get("what", "")) == "t%d" % n)):
		n += 1
	return "t%d" % n


# --- 0.47.13: the "+ Add" lists and the Triggers List: every cause and effect, ticked: in the "+ Add" lists ---

## The kinds ticked, kept on this computer for every scenario (list: "causes" or "effects").
func _quick(list: String) -> Array:
	if quick.is_empty():
		var d = JSON.parse_string(FileAccess.get_file_as_string(quick_path)) if FileAccess.file_exists(quick_path) else null
		for l in QUICK:
			quick[l] = d[l].map(func(x): return str(x)) if d is Dictionary and d.get(l) is Array else QUICK[l].duplicate()
	return quick[list].filter(func(k): return _kinds(list).has(k))


func _set_quick(list: String, kind: String, on: bool) -> void:
	_quick(list)
	quick[list].erase(kind)
	if on:
		quick[list].append(kind)
	_save_quick()


func _save_quick() -> void:
	var f := FileAccess.open(quick_path, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(quick))


func _kinds(list: String) -> Array:
	return Scenario.CAUSES if list == "causes" else Scenario.EFFECTS


func _add_step(i: int, list: String, gid: int, kind: String) -> void:
	_change(func():
		var d := _new_step(kind, list == "causes")
		if gid > 0:
			d.g = gid
		if kind == "fired":   # (the trigger before this one, most likely)
			d.what = str(sc.triggers[i - 1 if i > 0 else 1].id) if sc.triggers.size() > 1 else ""
		sc.triggers[i][list].append(d), false)


func _add_list(i: int, list: String, gid := 0) -> OptionButton:
	var text: Dictionary = CAUSE_TEXT if list == "causes" else EFFECT_TEXT
	var ob := _options([["", "+ Add a cause…" if list == "causes" else "+ Add an effect…"]] + _quick(list).map(func(k): return [k, text[k]]) + [["*", "More… (the Triggers List)"]], "", func(k):
		if k == "*":
			_open_list(i, gid)
		elif k != "":
			_add_step(i, list, gid, k))
	ob.item_selected.connect(func(_n): ob.select(0))
	return ob


## The Triggers List: every cause and effect. Ticked, it is in the "+ Add" lists; Input puts it once in trigger i (its group gid).
func _open_list(i: int, gid := 0) -> void:
	_close_list()
	var win := PanelContainer.new()
	win.set_anchors_preset(Control.PRESET_FULL_RECT)
	win.offset_left = 440
	win.offset_top = 10
	win.offset_right = -10
	win.offset_bottom = -10
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.07, 0.08, 0.12, 1.0)
	bg.set_border_width_all(2)
	bg.border_color = Color("#9fd0ff", 0.6)
	bg.set_corner_radius_all(8)
	bg.set_content_margin_all(14)
	win.add_theme_stylebox_override("panel", bg)
	ui.add_child(win)
	list_win = win
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	win.add_child(col)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	col.add_child(top)
	var title := _label("Triggers List", 24)
	title.add_theme_color_override("font_color", Color("#f6d97b"))
	top.add_child(title)
	var find := LineEdit.new()
	find.placeholder_text = "search"
	find.custom_minimum_size.x = 260
	find.add_theme_color_override("font_placeholder_color", Color("#6b5a3c"))
	top.add_child(find)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(sp)
	top.add_child(_button("Back to the usual 15", func():
		quick = QUICK.duplicate(true)
		_save_quick()
		_open_list(i, gid), "Tick the 15 most used of each side, and nothing else"))
	top.add_child(_button("Done", func():
		_close_list()
		if trig_win != null:
			_fill_trig_win(), "Back to the trigger"))
	var to := "no trigger is open" if i >= sc.triggers.size() else _trig_title(i) + (", " + _group_name(sc.triggers[i], gid) if gid > 0 else "")
	col.add_child(_wrap("Ticked: it is in the \"+ Add\" lists (gray: the 15 most used, green: the ones you add). Input: put it once in the open trigger (%s)." % to, 14))
	var cols := HBoxContainer.new()
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_theme_constant_override("separation", 16)
	col.add_child(cols)
	var rows := []
	for list in ["causes", "effects"]:
		var scr := ScrollContainer.new()
		scr.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		scr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cols.add_child(scr)
		var v := VBoxContainer.new()
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		scr.add_child(v)
		var h := _label("When (causes)" if list == "causes" else "Then (effects)", 20)
		h.add_theme_color_override("font_color", Color("#9fd0ff") if list == "causes" else Color("#b8f0a0"))
		v.add_child(h)
		var text: Dictionary = CAUSE_TEXT if list == "causes" else EFFECT_TEXT
		var q := _quick(list)
		for k in q + _kinds(list).filter(func(x): return not q.has(x)):
			var row := HBoxContainer.new()
			var cb := _check(text[k], 15)
			cb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			cb.clip_text = true
			cb.tooltip_text = "%s\n%s" % [text[k], STEP_NOTE.get(k, "")]
			cb.button_pressed = q.has(k)
			if QUICK[list].has(k):   # (one of the usual 15: a gray check; the ones he adds are green)
				cb.add_theme_icon_override("checked", _gray_check(cb.get_theme_icon("checked", "CheckBox")))
			cb.toggled.connect(func(on): _set_quick(list, k, on))
			row.add_child(cb)
			var b := _button("Input", func():
				_close_list()
				_add_step(i, list, gid if list == "causes" else 0, k), "Put it once in the open trigger")
			b.disabled = i >= sc.triggers.size()
			row.add_child(b)
			row.set_meta("find", str(text[k]).to_lower())
			v.add_child(row)
			rows.append(row)
	find.text_changed.connect(func(t):
		for r in rows:
			r.visible = t.strip_edges() == "" or str(r.get_meta("find")).contains(t.strip_edges().to_lower()))


## The check box's checked picture with its green check in gray.
func _gray_check(tex: Texture2D) -> Texture2D:
	if gray_check == null and tex != null and tex.get_image() != null:
		var im := tex.get_image()
		if im.is_compressed():
			im.decompress()
		im.convert(Image.FORMAT_RGBA8)
		for y in im.get_height():
			for x in im.get_width():
				var c := im.get_pixel(x, y)
				if c.a > 0 and c.g > c.r * 1.15 and c.g > c.b * 1.15:
					var l := c.get_luminance() * 0.9
					im.set_pixel(x, y, Color(l, l, l, c.a))
		gray_check = ImageTexture.create_from_image(im)
	return gray_check if gray_check != null else tex


func _listen(id: String) -> void:
	if listen == null:
		listen = AudioStreamPlayer.new()
		add_child(listen)
	if listen.playing:
		listen.stop()
		return
	var S := Sound.mission_stream(id)
	if S[0] == null:
		_say("That sound isn't there.")
		return
	listen.stream = S[0]
	listen.volume_db = linear_to_db(S[1])
	listen.play()


func _close_list() -> void:
	if list_win != null:
		list_win.hide()
		list_win.queue_free()
		list_win = null


## The Triggers window: over the map beside the editor's panel, a tab for each trigger.
func _open_triggers(sel := 0) -> void:
	trig_force = maxi(0, sel)
	if expanded:
		_set_expanded(false)
	if trig_win == null:
		var win := PanelContainer.new()
		win.set_anchors_preset(Control.PRESET_FULL_RECT)
		win.offset_left = 440
		win.offset_top = 10
		win.offset_right = -10
		win.offset_bottom = -10
		var bg := StyleBoxFlat.new()
		bg.bg_color = Color(0.07, 0.08, 0.12, 0.97)
		bg.set_border_width_all(2)
		bg.border_color = Color("#f6d97b", 0.5)
		bg.set_corner_radius_all(8)
		bg.set_content_margin_all(14)
		win.add_theme_stylebox_override("panel", bg)
		ui.add_child(win)
		trig_win = win
	_fill_trig_win()


func _close_triggers() -> void:
	_close_list()
	if trig_win != null:
		trig_win.queue_free()
		trig_win = null
		trig_tabs = null


func _fill_trig_win() -> void:
	if trig_force >= 0:
		trig_sel = trig_force
		trig_force = -1
	elif trig_tabs != null and trig_tabs.get_tab_count() > 0 and trig_tabs.current_tab < sc.triggers.size():
		trig_sel = trig_tabs.current_tab
	_note_trig_scroll()
	var old := trig_win.get_children()
	trig_build += 1
	var me := trig_build
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	col.set_meta("build", me)
	trig_win.add_child(col)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	col.add_child(top)
	var title := _label("Triggers", 24)
	title.add_theme_color_override("font_color", Color("#f6d97b"))
	top.add_child(title)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(sp)
	var ar := _button("Done arranging" if trig_compact else "Arrange", func():
		trig_compact = not trig_compact
		trig_scroll.clear()
		_fill_trig_win(), "Show every cause and effect on one line, to drag into the order you want" if not trig_compact else "Back to all their settings")
	top.add_child(ar)
	if not sc.triggers.is_empty():
		top.add_child(_button("Triggers List", func(): _open_list(trig_sel), "Every cause and effect: which ones the \"+ Add\" lists offer, or put one in just this once"))
	top.add_child(_button("+ New trigger", func():
		trig_force = sc.triggers.size()
		_add_trigger(), "Add a trigger"))
	top.add_child(_button("Close", _close_triggers, "Back to the map"))
	if sc.triggers.is_empty():
		col.add_child(_wrap("No triggers yet: + New trigger makes one.", 16))
		trig_tabs = null
	else:
		trig_tabs = TabContainer.new()
		trig_tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
		trig_tabs.add_theme_font_size_override("font_size", 16)
		col.add_child(trig_tabs)
		for i in sc.triggers.size():
			trig_tabs.add_child(MarginContainer.new())   # (0.47.14: a tab's page is made when it is first looked at: many triggers were slow)
			trig_tabs.set_tab_title(i, _trig_title(i))
		trig_tabs.current_tab = clampi(trig_sel, 0, sc.triggers.size() - 1)
		_make_page(trig_tabs.current_tab)
		trig_tabs.tab_changed.connect(func(k):
			trig_sel = k
			_make_page(k)
			_set_trig_scroll())
	# (0.47.9: the new page takes over from the old one only once it is laid out and scrolled to the same place)
	if old.is_empty():
		_set_trig_scroll()
		return
	col.modulate.a = 0.0
	for c in old:
		c.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
	await get_tree().process_frame
	await get_tree().process_frame
	for c in old:
		if is_instance_valid(c):
			c.queue_free()
	if me == trig_build and is_instance_valid(col):
		_set_trig_scroll()
		col.modulate.a = 1.0


func _make_page(k: int) -> void:
	var at := trig_tabs.get_tab_control(k)
	if at != null and at.get_child_count() == 0 and k < sc.triggers.size():
		at.add_child(_trig_page(k))


## How far the causes and effects of the trigger that shows are scrolled, kept for when its page is made again.
func _note_trig_scroll() -> void:
	if trig_tabs == null or not is_instance_valid(trig_tabs) or trig_tabs.get_tab_count() == 0 or trig_tabs.get_parent().modulate.a < 1.0:
		return
	for s in trig_tabs.get_current_tab_control().find_children("*", "ScrollContainer", true, false):
		if s.has_meta("key"):
			trig_scroll[s.get_meta("key")] = s.scroll_vertical


func _set_trig_scroll() -> void:
	if trig_tabs == null or not is_instance_valid(trig_tabs) or trig_tabs.get_tab_count() == 0:
		return
	for s in trig_tabs.get_current_tab_control().find_children("*", "ScrollContainer", true, false):
		if s.has_meta("key") and trig_scroll.has(s.get_meta("key")):
			s.set_deferred("scroll_vertical", trig_scroll[s.get_meta("key")])


## 0.47.9, the Arrange mode: cause or effect j of trigger i on one line; dragged onto another of the same list it goes before or
## after it.
func _step_line(v: VBoxContainer, i: int, list: String, j: int) -> void:
	var row := PanelContainer.new()
	var bx := StyleBoxFlat.new()
	bx.bg_color = Color(1, 1, 1, 0.08)
	bx.set_corner_radius_all(4)
	bx.set_content_margin_all(6)
	row.add_theme_stylebox_override("panel", bx)
	row.mouse_default_cursor_shape = Control.CURSOR_DRAG
	var l := _label("≡  %s%s" % ["" if list == "causes" else "%d. " % (j + 1), _step_words(sc.triggers[i][list][j], list == "causes")], 15)
	l.clip_text = true
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(l)
	row.tooltip_text = _step_words(sc.triggers[i][list][j], list == "causes")
	row.set_meta("step", [i, list, j])
	row.set_drag_forwarding(
		func(_at):
			var pv := _label(l.text, 15)
			pv.add_theme_color_override("font_color", Color("#f6d97b"))
			row.set_drag_preview(pv)
			row.modulate.a = 0.4
			return {"step": [i, list, j]},
		func(at, d):
			var ok: bool = d is Dictionary and d.has("step") and d.step[0] == i and d.step[1] == list
			_mark_drop(row, (1 if at.y > row.size.y / 2 else -1) if ok else 0)
			return ok,
		func(at, d): _move_step(i, list, int(d.step[2]), j + (1 if at.y > row.size.y / 2 else 0), j))
	row.draw.connect(func():
		var m: int = row.get_meta("mark", 0)
		if m != 0:
			var y := -2.0 if m < 0 else row.size.y + 2.0
			row.draw_line(Vector2(0, y), Vector2(row.size.x, y), Color("#f6d97b"), 4.0))
	row.mouse_exited.connect(func(): _mark_drop(row, 0))
	v.add_child(row)


## The gold line that shows where a dragged step would land (at: -1 above row, 1 below, 0 none).
func _mark_drop(row: Control, at: int) -> void:
	for x in row.get_parent().get_children():
		if x.has_meta("step") and x.get_meta("mark", 0) != (at if x == row else 0):
			x.set_meta("mark", at if x == row else 0)
			x.queue_redraw()


## Cause or effect number from of a trigger's list goes to where number to stands now (the list's size: to its end).
## (on: the one it was dropped on; a cause joins that one's group)
func _move_step(i: int, list: String, from: int, to: int, on := -1) -> void:
	var gid: int = int(sc.triggers[i][list][on].get("g", 0)) if on >= 0 else int(sc.triggers[i][list][from].get("g", 0))
	if (to == from or to == from + 1) and gid == int(sc.triggers[i][list][from].get("g", 0)):
		_fill_trig_win()
		return
	_change(func():
		var L: Array = sc.triggers[i][list]
		var x = L[from]
		L.remove_at(from)
		x.erase("g")
		if gid > 0:
			x.g = gid
		L.insert(to - 1 if to > from else to, x), false)


func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAG_END and trig_win != null:
		for r in trig_win.find_children("*", "PanelContainer", true, false):
			if r.has_meta("step"):
				r.modulate.a = 1.0
				r.set_meta("mark", 0)
				r.queue_redraw()


## A cause or effect in one line: what it is, then what it is set to.
func _step_words(e: Dictionary, cause: bool) -> String:
	var out := []
	for k in (CAUSE_PARAMS if cause else EFFECT_PARAMS).get(e.kind, []):
		var x = e.get(k)
		match k:
			"player", "other", "third":
				if k == "third" and str(e.get("type", "")) != "with":
					continue
				var n := int(x) if x != null else 0
				out.append(str(ANYONE.get(e.kind, "no one")).to_lower() if n <= 0 else _short_name(n))
			"prov", "to":
				out.append(_pname(int(x)) if x != null and int(x) >= 0 else "no province")
			"n":
				if not (e.kind == "attack" and str(e.get("type", "")) in ["never", "normal"]) and not (e.kind == "timer" and str(e.get("type", "")) in ["stopwatch", "stop"]):
					out.append(str(snappedf(float(x), 0.01)).trim_suffix(".0"))
			"cmp", "speaker", "title", "answers":
				pass
			"answer":
				for a in Scenario.asks_of(sc):
					if a.what == str(e.get("what", "")):
						for w in a.answers:
							if w[0] == str(x):
								out.append("“%s”" % w[1])
			"text":
				var t := str(e.get("title", "")) if str(e.get("title", "")) != "" else str(x)
				if t != "":
					out.append("“%s”" % (t.left(60) + ("…" if t.length() > 60 else "")).replace("\n", " "))
			"what", "type", "mood":
				var nm := str(x)
				for w in (_whats(e.kind, int(e.get("player", 1)), cause) if k == "what" else _types(e.kind) if k == "type" else Scenario.MOODS):
					if str(w[0]) == str(x):
						nm = str(w[1])
				if nm != "":
					out.append(nm)
			_:
				if str(x) != "" and x != null:
					out.append(str(x))
	return ("NOT " if e.get("not", false) else "") + str((CAUSE_TEXT if cause else EFFECT_TEXT).get(e.kind, e.kind)).get_slice(" (", 0).get_slice(":", 0) + (": " + ", ".join(out) if not out.is_empty() else "")


func _short_name(n: int) -> String:
	var N: Dictionary = sc.player.nation if n <= 1 else sc.computers[n - 2].nation if n - 2 < sc.computers.size() else {}
	return str(N.name) if N.has("name") else "Player %d" % n


## One trigger's tab: its name and how it fires on top; its causes (When) and effects (Then) side by side below.
func _trig_page(i: int) -> Control:
	var T: Dictionary = sc.triggers[i]
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 10)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	head.add_child(_label("Name", 16))
	var nm := _edit("a note for you", func(t): if _there(sc.triggers, i, T) and t != T.name: _change(func(): sc.triggers[i].name = t, false), T.name)
	nm.custom_minimum_size.x = 280
	head.add_child(nm)
	head.add_child(_options([[false, "Once"], [true, "Repeats"]], T.repeat, func(k): _change(func(): sc.triggers[i].repeat = k, false)))
	if T.repeat:   # (0.47.12)
		head.add_child(_label("again every", 14))
		var ev := _spin(0, 9999, int(T.get("every", 0)))
		ev.tooltip_text = "Seconds: it fires again this often while its causes still hold. 0: only when they come true anew"
		ev.value_changed.connect(func(x): if _there(sc.triggers, i, T): _change(func():
			if x > 0:
				sc.triggers[i].every = float(x)
			else:
				sc.triggers[i].erase("every"), false))
		head.add_child(ev)
		head.add_child(_label("s", 14))
	head.add_child(_options(MODE_TEXT, T.mode, func(k): _change(func(): sc.triggers[i].mode = k, false)))
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(sp)
	head.add_child(_button("Copy", func():
		var c: Dictionary = sc.triggers[i].duplicate(true)
		c.id = _free_tid()
		trig_force = sc.triggers.size()
		_change(func(): sc.triggers.append(c), false), "Make a copy of this trigger in a new tab"))
	head.add_child(_button("Remove", func():
		trig_force = maxi(0, i - 1)
		_change(func(): sc.triggers.remove_at(i), false), "Take this trigger out"))
	page.add_child(head)
	page.add_child(_wrap(_trig_summary(T, true), 14))
	var cols := HBoxContainer.new()
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_theme_constant_override("separation", 16)
	page.add_child(cols)
	for side in [["causes", "When", true], ["effects", "Then", false]]:
		var box := PanelContainer.new()
		box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var bs := StyleBoxFlat.new()
		bs.bg_color = Color(1, 1, 1, 0.04)
		bs.set_corner_radius_all(6)
		bs.set_content_margin_all(10)
		box.add_theme_stylebox_override("panel", bs)
		cols.add_child(box)
		var sc2 := ScrollContainer.new()
		sc2.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		sc2.set_meta("key", "%s:%s" % [T.id, side[0]])
		box.add_child(sc2)
		var v := VBoxContainer.new()
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.add_theme_constant_override("separation", 8)
		sc2.add_child(v)
		var lh := _label(side[1] + ":", 20)
		lh.add_theme_color_override("font_color", Color("#9fd0ff") if side[2] else Color("#b8f0a0"))
		v.add_child(lh)
		var list: String = side[0]
		if side[2]:
			_when_rows(v, i)
			if trig_compact:
				continue
			v.add_child(HSeparator.new())
			v.add_child(_add_list(i, list))
			v.add_child(_button("+ Add a group", func(): _add_group(i), "A box of causes with its own AND, OR, XOR or NAND, that counts as one. The setting on top says how the boxes and the other causes are combined"))
			continue
		if trig_compact:
			for j in T[list].size():
				_step_line(v, i, list, j)
			if T[list].is_empty():
				v.add_child(_wrap("(none)", 14))
			continue
		for j in T[list].size():
			_step_box(v, i, list, j)
			v.add_child(HSeparator.new())
		v.add_child(_add_list(i, list))
	return page


func _add_trigger() -> void:
	var id := _free_tid()
	_change(func(): sc.triggers.append({"id": id, "name": "", "repeat": false, "mode": "and", "causes": [], "effects": []}), false)


func _new_step(kind: String, is_cause: bool) -> Dictionary:
	var d := {"kind": kind}
	if is_cause and kind == "bandits":   # (0.46.5: the usual ask: none left)
		d.cmp = "at_most"
		d.n = 0.0
	for k in (CAUSE_PARAMS if is_cause else EFFECT_PARAMS)[kind]:
		if d.has(k):
			continue
		match k:
			"player":
				d.player = 2 if (kind in ["jailed", "imprison", "free"] or not is_cause and (Scenario.ORDER_EFFECTS + Scenario.PAIR_EFFECTS).has(kind)) and sc.computers.size() > 0 else 1
			"other":
				d.other = 0 if ANYONE.has(kind) and is_cause else 1 if d.get("player", 1) != 1 else 2 if sc.computers.size() > 0 else 1
			"cmp":
				d.cmp = "at_least"
			"n":
				d.n = 3.0 if kind == "developed" else 0.0 if kind in ["flirt", "growl"] else 120.0 if kind == "attack" else 1.0
			"answer":
				d.answer = "1"
			"mood":
				d.mood = "any"
			"third":
				d.third = 0
			"answers":
				d.a = "Accept"
				d.b = "Refuse"
			"prov" when kind == "developed":
				d.prov = int(sc.player.get("start", -1))   # (the player's capital, most often)
			"prov", "to":
				d[k] = -1
			"what" when kind == "ask":
				var k2 := 1
				while Scenario.asks_of(sc).any(func(a): return a.what == "choice%d" % k2):
					k2 += 1
				d.what = "choice%d" % k2
			"what":
				d.what = _whats(kind, 1, is_cause)[0][0] if not _whats(kind, 1, is_cause).is_empty() else ""
			"status":
				d.status = "completed"
			"type":
				d.type = _types(kind)[0][0] if kind != "attack" else "period"
			"show":
				d.show = "hidden"
			"speaker":
				d.speaker = ""
			_:
				d[k] = ""
	return d


func _pick_target(tgt: Dictionary) -> Dictionary:
	return sc.triggers[tgt.trig][tgt.list][tgt.j]


## The kinds a "type" picks from, for this effect.
func _types(kind: String) -> Array:
	match kind:
		"state":
			return Scenario.STATES
		"attack":
			return Scenario.ATTACKS
		"demand":
			return Scenario.DEMANDS
		"stance":
			return Scenario.STANCES
		"lock":
			return [["prohibit", "Prohibit"], ["allow", "Allow again"]]
		"way":
			return [["open", "Open it"], ["close", "Close it again"]]
		"declare_war":
			return [["all", "Everyone: the other side's allies join"], ["alone", "Just the two of them"]]
		"storm":
			return [["all", "Land and units"], ["land", "Only the land"], ["units", "Only the units"]]
		"help":
			return [["on", "Send help from now on"], ["off", "Stop sending help"]]
	return [["countdown", "Countdown (from the seconds, down)"], ["stopwatch", "Stopwatch (from 0, up)"], ["stop", "Stop it (and hide it)"]]


## The buildings race rc can have, and a mission's Dungeon (0.47.12).
func _buildings(rc: String) -> Array:
	var T := Scenario.tables_of(rc)
	return T.BUILD_DEFS.keys().map(func(k): return [k, T.BUILD_DEFS[k].name]) + [[Quests.RELIQUARY, "Reliquary"], [Dungeons.DUNGEON, "Dungeon (for enemy leaders)"]]


## What a cause or effect of kind can name, for player n's race: [[id, text]] (a timer's name is typed instead).
func _whats(kind: String, n: int, is_cause: bool) -> Array:
	var rc := _race(clampi(n, 1, 1 + sc.computers.size()))
	match kind:
		"building", "spawn_building":
			return _buildings(rc)
		"unit", "spawn_unit":
			var T := Scenario.tables_of(rc)
			return Scenario.soldiers_of(sc, rc) + [Scenario.caster_of(rc), ["mason", T.unit_defs["mason:A"].name], ["wayfinder", T.unit_defs[str(GameData.c("WAYFINDER"))].name]]
		"resource":
			return Scenario.RES.map(func(r): return [r, r.capitalize()])
		"tech":
			return Scenario.techs_of(rc).map(func(t): return [t[0], t[1]])
		"raided":
			return [["", "Any relic"]] + Quests.c("ITEMS").keys().filter(func(k): return not Quests.is_art(k)).map(func(k): return [k, Quests.item_name(k)])
		"item", "carried":
			return Quests.c("ITEMS").keys().map(func(k): return [k, Quests.item_name(k) + (" (artifact)" if Quests.is_art(k) else "")])
		"bandits", "bandits_killed":
			return Scenario.BANDIT_KINDS
		"storm":
			return ["swamp", "grassland", "forest", "desert"].map(func(t): return [t, t.capitalize()])
		"artifact":
			return _arts()
		"sound":
			return Sound.mission_sounds()
		"fired":
			return sc.triggers.map(func(t): return [t.id, t.id + ((": " + str(t.name)) if str(t.name) != "" else "")])
		"choice":
			return Scenario.asks_of(sc).map(func(a): return [a.what, a.what + ((": " + a.title) if a.title != "" else "")])
		"mob":
			var L: Array = Scenario.MOBS.duplicate()
			for pre in [["gang", "Bandits"], ["ghoul", "Ghouls"]]:
				var seen := {}
				for r2 in Scenario.RACES:
					for d2 in Scenario.soldiers_of(sc, r2):
						if not seen.has(d2[0]):
							seen[d2[0]] = true
							L.append(["%s:%s" % [pre[0], d2[0]], "%s: %s" % [pre[1], d2[1]]])
			return L
		"behavior":
			return sc.behaviors.map(func(b): return [b.id, _beh_name(b)])
		"lock":
			return Scenario.ACTS
		"plays_as":
			return Ai.rule_sets().map(func(x): return [x[0], x[1]])
		"quest":
			return sc.quests.map(func(q): return [q.id, "%s: %s" % [q.id, q.title]])
	return []


## One cause or effect: its kind, the things it needs, and Remove (effects: Up too).
func _step_box(v: VBoxContainer, i: int, list: String, j: int) -> void:
	var e: Dictionary = sc.triggers[i][list][j]
	var cause := list == "causes"
	var box := VBoxContainer.new()
	var top := HBoxContainer.new()
	var kl := _label(("• " if cause else "%d. " % (j + 1)) + (CAUSE_TEXT if cause else EFFECT_TEXT).get(e.kind, e.kind), 15)
	kl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	kl.clip_text = true
	kl.tooltip_text = kl.text
	kl.mouse_filter = Control.MOUSE_FILTER_PASS
	top.add_child(kl)
	if cause:   # (0.47.13)
		top.add_child(_not_box(bool(e.get("not", false)), func(on): _change(func():
			if on:
				sc.triggers[i][list][j]["not"] = true
			else:
				sc.triggers[i][list][j].erase("not"), false), "Turn it round: true when this is false"))
	var mine: Array = _in_group(sc.triggers[i], sc.triggers[i].causes[j].get("g", 0)) if cause else range(sc.triggers[i][list].size())   # (it moves among those of its group)
	var at := mine.find(j)
	for mv in [[-1, "↑", "Earlier"], [1, "↓", "Later"]]:
		if at >= 0 and at + mv[0] >= 0 and at + mv[0] < mine.size():
			var j2: int = mine[at + mv[0]]
			top.add_child(_button(mv[1], func(): _change(func():
				var E: Array = sc.triggers[i][list]
				var x = E[j]
				E[j] = E[j2]
				E[j2] = x, false), mv[2]))
	top.add_child(_button("✗", func(): _change(func(): sc.triggers[i][list].remove_at(j), false), "Take it out"))
	box.add_child(top)
	var set := func(k: String, val) -> void:
		if i < sc.triggers.size() and _there(sc.triggers[i][list], j, e) and e.get(k) != val:
			_change(func(): sc.triggers[i][list][j][k] = val, false)
	var players: Array = range(1, 2 + sc.computers.size()).map(func(n): return [n, _player_name(n)])
	if e.kind in ["jailed", "imprison", "free"] or (not cause and Scenario.ORDER_EFFECTS.has(e.kind)):   # (0.47.6: only computer nations take orders)
		players = players.slice(1)
	var type := str(e.get("type", ""))
	for k in (CAUSE_PARAMS if cause else EFFECT_PARAMS).get(e.kind, []):
		match k:
			"item":
				var IT := [["", "Nothing"]]
				for id in Quests.data().ITEMS:
					if not Scenario.is_prize(str(id)) and not Quests.is_art(str(id)):
						IT.append([str(id), str(Quests.data().ITEMS[id].name)])
				_row(box, "Carries", _options(IT, str(e.get("item", "")), func(x): set.call("item", x)))
			"looks":   # (0.47.18)
				if str(e.get("what", "")).contains(":"):
					var lo := _options([[0, "Bandits"]] + range(1, 2 + sc.computers.size()).map(func(n): return [n, _player_name(n)]), int(e.get("looks", 0)), func(x): set.call("looks", x))
					lo.tooltip_text = "In that nation's colors, under its flag. They still belong to nobody: hostile to everyone, and they stay in their province"
					_row(box, "Looks like", lo)
			"answer":
				var AN := []
				for a in Scenario.asks_of(sc):
					if a.what == str(e.get("what", "")):
						AN = a.answers
				_row(box, "Answer", _options(AN, str(e.get("answer", "1")), func(x): set.call("answer", x)))
			"mood":
				_row(box, "How it went", _options(Scenario.MOODS, str(e.get("mood", "any")), func(x): set.call("mood", x)))
			"third":
				if type == "with":
					var TH: Array = [[0, "(pick one)"]] + range(1, 2 + sc.computers.size()).filter(func(n): return not n in [int(e.get("player", 1)), int(e.get("other", 0))]).map(func(n): return [n, _player_name(n)])
					_row(box, "After", _options(TH, int(e.get("third", 0)), func(x): set.call("third", x)))
			"show":   # (0.47.10)
				if type != "stop":
					var on: bool = str(e.get("show", "hidden")) == "shown"
					_row(box, "On screen", _button("Shown" if on else "Hidden", func(): set.call("show", "hidden" if on else "shown"),
						"Shown: the player sees it left of the game clock, gold on black. Hidden: only the triggers know it. Click to change"))
			"answers":
				for ai in Scenario.ANSWERS.size():
					var ak: String = Scenario.ANSWERS[ai]
					_row(box, "Answer %d" % (ai + 1), _edit("a button's words" if ai < 2 else "(only when you want more)", func(t): set.call(ak, t), str(e.get(ak, ""))))
					if str(e.get(ak, "")) != "":   # (0.47.11: its background)
						_row(box, "  its color", _options(Scenario.BTN_COLORS.map(func(c): return [c[0], c[1]]), str(e.get(ak + "_color", "")), func(x): set.call(ak + "_color", x)))
			"player":
				_row(box, "Whose land" if e.kind == "invaded" else "Nation" if not cause and players[0][0] != 1 else "Player", _options(players, int(e.get("player", 1)), func(x): set.call("player", x)))
			"other":
				var OT: Array = range(1, 2 + sc.computers.size()).map(func(n): return [n, _player_name(n)])
				if ANYONE.has(e.kind):
					OT.push_front([0, ANYONE[e.kind]])
				var ol: String = {"attack": "Attacks", "stance": "Toward", "declare_war": "On", "declared": "On", "help": "Helps", "invaded": "Whose soldiers", "flirt": "Leader of", "growl": "Leader of", "lock": "Toward"}.get(e.kind, "With")
				_row(box, ol, _options(OT, int(e.get("other", 2)), func(x): set.call("other", x)))
			"cmp":
				_row(box, "How many", _options(CMP_TEXT, e.get("cmp", "at_least"), func(x): set.call("cmp", x)))
			"n":
				if e.kind == "attack" and type in ["never", "normal"] or e.kind == "timer" and type in ["stopwatch", "stop"]:
					continue
				var sp := _spin(-99999 if e.kind == "resource" else 0, 3 if e.kind == "developed" else 99999, int(e.get("n", 0)))
				sp.value_changed.connect(func(x): set.call("n", float(x)))
				if e.kind in ["flirt", "growl"]:
					sp.tooltip_text = "0: every time. 1: only the first time, 2: only the second…"
				_row(box, "Seconds" if e.kind in ["time", "timer", "wait"] or (e.kind == "attack" and type != "power") else "Army Power" if e.kind in ["attack", "power"] else "Which time" if e.kind in ["flirt", "growl"] else "Level (3: full)" if e.kind == "developed" else "Number", sp)
			"what":
				if e.kind == "ask":
					_row(box, "Its name", _edit("a short name for this choice", func(t): set.call("what", t.strip_edges()), str(e.get("what", ""))))
				elif e.kind == "timer":
					_row(box, "Timer", _edit("its name", func(t): set.call("what", t.strip_edges()), str(e.get("what", ""))))
				else:
					var W := _whats(e.kind, int(e.get("player", 1)), cause)
					if W.is_empty() and e.kind == "behavior":
						box.add_child(_wrap("No behaviors yet: make one on the AI tab first.", 13))
						continue
					if W.is_empty() and e.kind == "choice":
						box.add_child(_wrap("No choices yet: add the effect \"%s\" to a trigger first." % EFFECT_TEXT.ask, 13))
						continue
					var wr := _row(box, "Terrain" if e.kind == "storm" else "Which", _options(W, str(e.get("what", "")), func(x): set.call("what", x)))
					if e.kind == "sound":   # (0.47.15)
						wr.add_child(_button("Listen", func(): _listen(str(e.get("what", ""))), "Play it here; again to stop"))
			"prov", "to":
				var pr := HBoxContainer.new()
				pr.add_child(_label(_pname(int(e.get(k, -1))) if int(e.get(k, -1)) >= 0 else "none" if e.kind == "guard" else "no province yet", 14))
				if e.kind == "guard" and int(e.get(k, -1)) >= 0:
					pr.add_child(_button("None", func(): set.call("prov", -1), "No rally point"))
				pr.add_child(_button("Pick…", func():
					pick = {"trig": i, "list": list, "j": j, "key": k}
					_set_tool("pick"), "Then click the province on the map"))
				_row(box, ("From" if k == "prov" else "To") if e.kind == "way" else "Province", pr)
			"status":
				var qk := "main"
				for q in sc.quests:
					if q.id == str(e.get("what", "")):
						qk = q.kind
				var st: Array = Scenario.MAIN_STATUS if qk == "main" else Scenario.SIDE_STATUS
				_row(box, "Status", _options(st.map(func(x): return [x, x.capitalize()]), str(e.get("status", "completed")), func(x): set.call("status", x)))
			"type":
				_row(box, {"lock": "Do", "stance": "Attitude", "state": "Now", "attack": "When", "demand": "Demands", "help": "Help", "declare_war": "Who fights", "storm": "Takes"}.get(e.kind, "Kind"), _options(_types(e.kind), str(e.get("type", _types(e.kind)[0][0])), func(x): set.call("type", x)))
			"speaker":
				var L := [["", "No one"]] + Scenario.speakers()
				_row(box, "Speaker", _options(L, str(e.get("speaker", "")), func(x): set.call("speaker", x)))
			"title":
				_row(box, "Title", _edit("the pop-up's title", func(t): set.call("title", t), str(e.get("title", ""))))
			"text":
				var te := TextEdit.new()
				te.text = str(e.get("text", ""))
				te.custom_minimum_size = Vector2(0, 70)
				te.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
				te.placeholder_text = "what they say ([[Reliquary]] links the Codex)"
				te.focus_exited.connect(func(): _typed(func(): set.call("text", te.text)))
				box.add_child(te)
				box.add_child(_wrap("[[Reliquary]] shows Reliquary as a gold link that opens the Codex there; [[Reliquary|a Reliquary]] shows other words. Letters right after the brackets are part of the link: [[Wayfinder]]s.", 12))
	if cause and not sc.triggers[i].get("groups", []).is_empty():   # (0.47.13)
		_row(box, "In", _options([[0, "No group"]] + sc.triggers[i].groups.map(func(G): return [G.id, _group_name(sc.triggers[i], G.id)]), int(e.get("g", 0)), func(x): _change(func():
			if x > 0:
				sc.triggers[i].causes[j].g = x
			else:
				sc.triggers[i].causes[j].erase("g"), false)))
	if cause and e.get("not", false) and Scenario.EVENTS.has(e.kind):
		var nw := _wrap("This is only true for a moment, so NOT makes it true nearly all the time.", 13)
		nw.add_theme_color_override("font_color", Color("#ff9d8a"))
		box.add_child(nw)
	if STEP_NOTE.has(e.kind):
		box.add_child(_wrap(STEP_NOTE[e.kind], 12))
	v.add_child(box)


func _wrap(t: String, size: int) -> Label:
	var l := _label(t, size)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(380, 0)
	return l
