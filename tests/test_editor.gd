extends RefCounted
## 0.23.0: the scenario editor (scripts/editor/scenario_editor.gd; developers only, not in the game's exports). A new
## scenario, making an island of a chosen size, undo and redo, the scenario's name and kind, saving and opening, the
## problems list, Test Play's hand-over, and that the exports leave the editor out.

const DIR := "user://test_editor/"


func run() -> Array:
	var errs := []
	var root: Window = (Engine.get_main_loop() as SceneTree).root
	var ed = load("res://scenes/editor.tscn").instantiate()
	ed.save_dir = DIR
	ed.play_scene = ""
	root.add_child(ed)   # (_ready: a new scenario on a 199-province island)
	if ed.sc.is_empty() or ed.sc.map.provinces.size() != 199 or ed.undo.size() != 0:
		errs.append("new: %s" % [ed.sc.get("map", {}).get("provinces", []).size()])
	if not Scenario.check(ed.sc).any(func(e): return e.contains("Player 1 has no start")):
		errs.append("problems: a new scenario doesn't say Player 1 has no start")
	if ed.preview == null or ed.map.game != ed.preview or not ed.preview.paused or not ed.preview.reveal_all:
		errs.append("preview: the map doesn't show a paused, revealed preview")
	# an island of 30 provinces, then undo and redo
	ed.f_provs.value = 30
	if not ed.make_island("harbor7") or ed.sc.map.provinces.size() != 30 or ed.preview.G.provs.size() != 30:
		errs.append("island: not 30 provinces (%d)" % ed.sc.map.provinces.size())
	ed._set_meta("title", "Round trip")
	ed._set_meta("id", "round_trip")
	ed.f_kind.select(1)
	ed.f_kind.item_selected.emit(1)
	if ed.sc.title != "Round trip" or ed.sc.id != "round_trip" or ed.sc.kind != "campaign":
		errs.append("meta: %s %s %s" % [ed.sc.title, ed.sc.id, ed.sc.kind])
	ed._undo()
	ed._undo()
	ed._undo()
	if ed.sc.title == "Round trip" or ed.sc.map.provinces.size() != 30:
		errs.append("undo: title %s, %d provinces" % [ed.sc.title, ed.sc.map.provinces.size()])
	ed._undo()
	if ed.sc.map.provinces.size() != 199 or ed.preview.G.provs.size() != 199:
		errs.append("undo: the old island didn't come back (%d)" % ed.sc.map.provinces.size())
	for i in 4:
		ed._redo()
	if ed.sc.map.provinces.size() != 30 or ed.sc.title != "Round trip" or ed.sc.kind != "campaign":
		errs.append("redo: %d provinces, %s, %s" % [ed.sc.map.provinces.size(), ed.sc.title, ed.sc.kind])
	# save and open
	var land: Array = range(30).filter(func(i): return not ed.sc.map.provinces[i].get("lake", false))
	ed._change(func(): ed.sc.player.start = land[0])
	ed._save()
	if not FileAccess.file_exists(DIR + "round_trip.json") or ed.dirty:
		errs.append("save: no file, or still marked changed")
	ed.make_island("ember3")
	ed.f_open.select(0)
	ed._open()
	if ed.sc.id != "round_trip" or ed.sc.map.provinces.size() != 30 or ed.sc.player.start != land[0]:
		errs.append("open: %s, %d provinces" % [ed.sc.id, ed.sc.map.provinces.size()])
	if not Scenario.check(ed.sc).is_empty():
		errs.append("problems: %s" % [Scenario.check(ed.sc)])
	# Test Play hands the scenario to the game scene
	ed._test_play()
	if Scenario.test_play != ed.TEST_PATH or ed.kept.is_empty() or Scenario.read(ed.TEST_PATH).get("id") != "round_trip":
		errs.append("test play: nothing handed over")
	Scenario.test_play = ""
	ed.kept = {}
	_tools(ed, errs)
	ed.queue_free()
	for f in DirAccess.get_files_at(DIR):
		DirAccess.remove_absolute(DIR + f)
	DirAccess.remove_absolute(DIR)
	var ex := FileAccess.get_file_as_string("res://export_presets.cfg")
	if ex.count("scripts/editor/*") < 2 or ex.count("scenes/editor.tscn") < 2:
		errs.append("export: the editor isn't left out of every export")
	return errs


## Step 4: every tool, used the way a click on the map uses it.
func _tools(ed, errs: Array) -> void:
	ed.f_provs.value = 40
	ed.make_island("harbor7")
	var W: Dictionary = ed.sc.map
	var land: Array = range(W.provinces.size()).filter(func(i): return not W.provinces[i].get("lake", false))
	var at := func(p: int) -> Vector2:
		var c = ed.preview.G.provs[p].c
		return Vector2(c[0], c[1]) if c is Array else c
	var use := func(tool: String, p: int, n := 0) -> void:
		ed._set_tool(tool, n)
		ed.click(at.call(p))
	# players: two computer nations, and everyone's start
	ed.tabs.current_tab = ed.tabs.get_tab_idx_from_control(ed.tab_players.get_parent())
	ed._change(func(): ed.sc.computers.append({"race": "swamp", "start": -1, "leader": "", "ai": "moderate", "nation": {"name": "Bog Kings"}}))
	ed._change(func(): ed.sc.computers.append({"race": "wood", "start": -1, "leader": "", "ai": "easy", "nation": {}}))
	var a: int = land[0]
	var b: int = land[land.size() / 2]
	var c: int = land[land.size() - 1]
	use.call("start", a, 1)
	use.call("start", b, 2)
	use.call("start", c, 3)
	if ed.sc.player.start != a or ed.sc.computers[0].start != b or ed.sc.computers[1].start != c or ed.tool != "select":
		errs.append("tools: starts %s, tool %s" % [[ed.sc.player.start, ed.sc.computers[0].start, ed.sc.computers[1].start], ed.tool])
	if ed.preview.capital != a or ed.preview.nations.get(ed.preview.scn.slots[2], {}).get("capital") != b:
		errs.append("tools: the preview doesn't start the players where they were put")
	# terrain: a drag over three provinces is one change
	var n0: int = ed.undo.size()
	ed.t_terrain = "desert"
	ed._set_tool("terrain")
	for p in [land[1], land[2], land[3]]:
		ed.painting[p] = true
	ed._paint_done()
	if not [land[1], land[2], land[3]].all(func(p): return ed.sc.map.provinces[p].terrain == "desert") or ed.undo.size() != n0 + 1:
		errs.append("tools: terrain painting (%d undos)" % (ed.undo.size() - n0))
	if ed.preview.G.provs[land[1]].terrain != "desert":
		errs.append("tools: the preview doesn't show the painted terrain")
	# variant on, then the preview has it
	ed.t_variant = "on"
	use.call("variant", land[2])
	if ed.preview.variant_of(land[2]) != "drylands" or ed.preview.yields[land[2]].gold != Game.VARIANT_YIELD.drylands.gold:
		errs.append("tools: variant on gives %s" % ed.preview.variant_of(land[2]))
	ed.t_variant = "off"
	use.call("variant", land[2])
	if ed.preview.variant_of(land[2]) != "" or ed.preview.yields[land[2]].wood != 0:
		errs.append("tools: variant off gives %s" % ed.preview.variant_of(land[2]))
	# a border closed with mountains, at the middle of one of its sides
	var e := -1
	for id in W.provinces[a].edges:
		var E: Dictionary = ed.sc.map.edges[id]
		if E.b >= 0 and E.style != "river":
			e = id
	var V: Array = ed.sc.map.vertices
	var E0: Dictionary = ed.sc.map.edges[e]
	var va = V[E0.v[0]]
	var vb = V[E0.v[1]]
	var mid := (Vector2(va[0], va[1]) + Vector2(vb[0], vb[1])) / 2.0 if va is Array else (Vector2(va.x, va.y) + Vector2(vb.x, vb.y)) / 2.0
	ed.t_border = "mountains"
	ed._set_tool("border")
	ed._use_tool(a, mid.lerp(at.call(a), 0.1))
	if ed.sc.map.edges[e].open or ed.sc.map.edges[e].style != "mountains":
		errs.append("tools: the border clicked isn't mountains (%s)" % [ed.sc.map.edges[e]])
	# a locked name
	ed._set_tool("select")
	ed.click(at.call(land[4]))
	ed.f_name.text = "Lockwood"
	ed._lock_name()
	if ed.sc.map.names.get(land[4]) != "Lockwood" or ed.preview.prov_name(land[4]) != "Lockwood":
		errs.append("tools: the name isn't locked")
	# a unique place, then its guard moved
	var hp := -1
	for p in land:
		if p != a and p != b and p != c and W.provinces[p].nbr.filter(func(q): return not W.provinces[q].get("lake", false)).size() >= 2 and not W.provinces[p].nbr.has(a):
			hp = p
			break
	ed.t_unique = "heart"
	use.call("unique", hp)
	var U: Dictionary = ed.sc.map.unique
	if U.heart != hp or U.heartGuard < 0 or ed.sc.map.provinces[hp].terrain != "forest":
		errs.append("tools: the Heart isn't placed (%s)" % [U])
	var ways: Array = ed.sc.map.provinces[hp].edges.filter(func(id): return ed.sc.map.edges[id].open and ed.sc.map.edges[id].b >= 0)
	if ways.size() != 1:
		errs.append("tools: the Heart has %d ways in" % ways.size())
	var other: int = ed.sc.map.provinces[hp].nbr.filter(func(q): return q != U.heartGuard and not W.provinces[q].get("lake", false))[0]
	ed.t_unique = "guard"
	use.call("unique", other)
	if ed.sc.map.unique.heartGuard != other:
		errs.append("tools: the guard didn't move")
	if ed.preview.uq() == null or ed.preview.uq().heart != hp or ed.preview.variant_of(hp) != "fae":
		errs.append("tools: the preview has no Heart of the Forest")
	# setup: a fort with a farm, soldiers, a worker, exploring, stock, research, a war and an alliance
	ed.for_player = 1
	var f: int = -1
	for p in W.provinces[a].nbr:
		if not W.provinces[p].get("lake", false) and p != b and p != c and p != hp:
			f = p
			break
	ed.t_stage = 1
	use.call("settle", f)
	ed.t_building = "barracks"
	use.call("building", f)
	ed.t_building = "farm"
	use.call("building", a)
	ed.t_design = "d-spear"
	ed.t_count = 7
	use.call("army", a)
	use.call("army", a)
	ed.t_civ = "mason"
	use.call("civ", f)
	use.call("explore", c)
	ed.for_player = 2
	ed.t_building = "farm"
	use.call("building", a)   # (not Player 2's: refused)
	ed.for_player = 1
	ed._set_stock("gold", 777)
	ed._set_diplo(1, 3, "war")
	ed._set_diplo(2, 3, "alliance")
	ed._change(func(): ed.sc.preset.techs[1] = ["roads"])
	ed._change(func(): ed.sc.switches.monsters = false)
	var R: Dictionary = ed.sc.preset
	if R.settlements.size() != 1 or R.buildings.size() != 2 or R.units.filter(func(u): return u.has("troops")).size() != 1 \
			or R.units.filter(func(u): return u.has("troops"))[0].troops.get("d-spear") != 14 or R.units.size() != 2 or R.explored.get(1, []) != [c]:
		errs.append("tools: the setup is %s" % [R])
	var why := Scenario.check(ed.sc)
	if not why.is_empty():
		errs.append("tools: problems %s" % [why])
	var g: Game = ed.preview
	if g.nation_of(f) != Game.HOST or not g.extras.get(f, []).any(func(x): return x.type == "barracks") or g.stock.gold != 777 or not g.at_war(Game.HOST, g.scn.slots[3]) \
			or not g.allied(g.scn.slots[2], g.scn.slots[3]) or not g.has_tech("roads") or not g.explored.has(c):
		errs.append("tools: the preview doesn't have the setup")
	# erase takes it all back from that province; removing a computer takes its things too
	use.call("erase", f)
	if ed.sc.preset.settlements.size() != 0 or ed.sc.preset.units.size() != 1:
		errs.append("tools: erase left %s" % [ed.sc.preset])
	ed._remove_computer(0)
	if ed.sc.computers.size() != 1 or ed.sc.preset.alliances.size() != 0 or ed.sc.preset.wars != [[1, 2]]:
		errs.append("tools: removing Player 2 left %s %s" % [ed.sc.preset.wars, ed.sc.preset.alliances])
	# step 5: a quest and a trigger, its cause and effects, and a province picked on the map
	ed._add_quest("main")
	ed._add_trigger()
	ed._change(func(): ed.sc.triggers[0].causes.append(ed._new_step("time", true)), false)
	ed._change(func(): ed.sc.triggers[0].effects.append(ed._new_step("spawn_unit", false)), false)
	ed._change(func(): ed.sc.triggers[0].effects.append(ed._new_step("quest", false)), false)
	ed._fill_tabs()
	if Scenario.check(ed.sc).filter(func(x): return x.contains("no province picked")).size() != 1:
		errs.append("triggers: a spawn with no province isn't a problem (%s)" % [Scenario.check(ed.sc)])
	ed.pick = {"trig": 0, "list": "effects", "j": 0}
	use.call("pick", land[2])
	var sp: Dictionary = ed.sc.triggers[0].effects[0]
	if sp.prov != land[2] or ed.tool != "select" or sp.what != "d-spear" or ed.sc.triggers[0].effects[1].what != "q1":
		errs.append("triggers: the pick gave %s, the quest effect %s" % [sp, ed.sc.triggers[0].effects[1]])
	if not Scenario.check(ed.sc).is_empty():
		errs.append("triggers: problems %s" % [Scenario.check(ed.sc)])
	# every change undoes
	var before: int = ed.undo.size()
	for i in before:
		ed._undo()
	if ed.sc.computers.size() != 0 and ed.undo.size() != 0:
		errs.append("tools: undo didn't go all the way back")
