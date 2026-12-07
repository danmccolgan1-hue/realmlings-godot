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
	ed.queue_free()
	for f in DirAccess.get_files_at(DIR):
		DirAccess.remove_absolute(DIR + f)
	DirAccess.remove_absolute(DIR)
	var ex := FileAccess.get_file_as_string("res://export_presets.cfg")
	if ex.count("scripts/editor/*") < 2 or ex.count("scenes/editor.tscn") < 2:
		errs.append("export: the editor isn't left out of every export")
	return errs
