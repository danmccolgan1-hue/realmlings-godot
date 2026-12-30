class_name TestV04713
extends RefCounted
## 0.47.13: groups of causes, NOT, "a trigger has fired", the Triggers List and the research page's groups and copies.


func run() -> Array:
	var errs := []
	_logic(errs)
	_fired(errs)
	_research(errs)
	await _editor(errs)
	await _typing(errs)
	return errs


func _t(on: bool, more := {}) -> Dictionary:   # a cause that is on, or off
	var c := {"kind": "time", "cmp": "at_least" if on else "at_most", "n": 1.0 if on else 0.0}
	c.merge(more)
	return c


func _logic(errs: Array) -> void:
	var sc := TestV04710._sc()
	var g := Scenario.start(Scenario.normalize(sc))
	g.t = 5.0
	var ask := func(mode, causes, groups): return Scenario.holds(g, Scenario.normalize(_with(sc, {"id": "a", "mode": mode, "causes": causes, "groups": groups})).triggers[0])
	for bits in 16:   # (X AND Y) AND NOT (Z OR W); and (X AND Y) OR (Z AND W)
		var b := [bits & 1 > 0, bits & 2 > 0, bits & 4 > 0, bits & 8 > 0]
		var got = ask.call("and", [_t(b[0]), _t(b[1]), _t(b[2], {"g": 1}), _t(b[3], {"g": 1})], [{"id": 1, "mode": "or", "not": true}])
		if got != (b[0] and b[1] and not (b[2] or b[3])):
			errs.append("logic: X Y and not (Z or W) for %s: %s" % [b, got])
		got = ask.call("or", [_t(b[0], {"g": 1}), _t(b[1], {"g": 1}), _t(b[2], {"g": 2}), _t(b[3], {"g": 2})], [{"id": 1, "mode": "and"}, {"id": 2, "mode": "and"}, {"id": 3, "mode": "and"}])
		if got != ((b[0] and b[1]) or (b[2] and b[3])):
			errs.append("logic: two groups for %s: %s" % [b, got])
		got = ask.call("nand", [_t(b[0]), _t(b[1], {"not": true})], [])
		if got != not (b[0] and not b[1]):
			errs.append("logic: nand for %s: %s" % [b, got])


func _with(sc: Dictionary, T: Dictionary) -> Dictionary:
	var d := sc.duplicate(true)
	d.triggers = [JSON.parse_string(JSON.stringify(T))]
	return d


func _fired(errs: Array) -> void:
	var sc := TestV04710._sc()
	sc.triggers = [{"id": "a", "causes": [_t(true)], "effects": [{"kind": "wait", "n": 1.0}]}, {"id": "b", "causes": [{"kind": "fired", "what": "a"}], "effects": [{"kind": "wait", "n": 1.0}]},
		{"id": "c", "causes": [{"kind": "fired", "what": "a", "not": true}], "effects": [{"kind": "wait", "n": 1.0}]}]
	sc = Scenario.normalize(sc)
	if Scenario.check(sc).any(func(x): return str(x).contains("trigger")):
		errs.append("fired: %s" % [Scenario.check(sc)])
	var g := Scenario.start(sc)
	Scenario.step(g)
	if g.scn_run.fired.has("b") or not g.scn_run.fired.has("c"):
		errs.append("fired: before: %s" % [g.scn_run.fired])
	g.t = 5.0
	Scenario.step(g)
	Scenario.step(g)
	if not g.scn_run.fired.has("b"):
		errs.append("fired: after: %s" % [g.scn_run.fired])
	sc.triggers[1].causes[0].what = "b"
	if not Scenario.check(sc).any(func(x): return str(x).contains("has fired")):
		errs.append("fired: itself is let through")


func _research(errs: Array) -> void:
	for rc in Scenario.RACES:
		var G := Scenario.tech_groups(rc)
		var used := {}
		for x in G[1][1]:
			for id in x[1]:
				used[id] = true
		var tiers := {}
		for x in G[0][1]:
			for id in x[1]:
				if tiers.has(id):
					errs.append("research %s: %s in two tiers" % [rc, id])
				tiers[id] = true
		for t in Scenario.tables_of(rc).TECHS:
			if not Races.race_is(t.get("race"), rc):
				continue
			var id := str(t.id)
			var spell: bool = t.tree == "mag" and t.get("school") != null and t.get("school") != "*"
			if not used.has(id) and not spell:
				errs.append("research %s: %s is in no group" % [rc, id])
			if not tiers.has(id) and not id.begins_with("rep-") and not id.begins_with("school-"):
				errs.append("research %s: %s is in no tier" % [rc, id])
	if Scenario.tech_for("w-longsword", "swamp") != "w-battleaxe" or Scenario.tech_for("a-ornate3", "realm") != "a-plate3" or Scenario.tech_for("forts", "wood") != "forts" or Scenario.tech_for("thugs2", "realm") != "":
		errs.append("research: twins")


func _editor(errs: Array) -> void:
	var tree: SceneTree = Engine.get_main_loop()
	var ed = load("res://scenes/editor.tscn").instantiate()
	ed.play_scene = ""
	ed.quick_path = "user://test_lists.json"
	if FileAccess.file_exists(ed.quick_path):
		DirAccess.remove_absolute(ed.quick_path)
	tree.root.add_child(ed)
	var sc := TestV04710._sc()
	sc.computers = [{"race": "swamp", "start": 5, "leader": "marl"}, {"race": "wood", "start": 9, "leader": ""}]
	ed.sc = Scenario.normalize(sc)
	ed._refresh(true)
	ed._open_triggers(0)
	ed._add_trigger()
	for l in ed.QUICK:
		if ed._quick(l).size() != 15:
			errs.append("editor: %d in the %s list" % [ed._quick(l).size(), l])
	ed._set_quick("causes", "power", true)
	ed.quick = {}
	if not ed._quick("causes").has("power"):
		errs.append("editor: the tick isn't kept")
	ed._add_group(0)
	ed._open_list(0, 1)
	var bs: Array = ed.list_win.find_children("*", "Button", true, false).filter(func(b): return b.text == "Input")
	if bs.size() != Scenario.CAUSES.size() + Scenario.EFFECTS.size():
		errs.append("editor: %d Input buttons" % bs.size())
	bs[0].pressed.emit()
	ed._add_step(0, "causes", 0, "power")
	ed._add_step(0, "causes", 1, "war")
	ed.sc.triggers[0].groups[0]["not"] = true
	ed.sc.triggers[0].groups[0].mode = "or"
	if ed.list_win != null or ed.sc.triggers[0].causes.map(func(c): return int(c.get("g", 0))) != [1, 0, 1]:
		errs.append("editor: Input: %s" % [ed.sc.triggers[0].causes])
	if ed._logic_words(ed.sc.triggers[0], false) != "Has Army Power AND NOT (Has provinces OR Is at war with)":
		errs.append("editor: says %s" % ed._logic_words(ed.sc.triggers[0], false))
	for c in [false, true]:
		ed.trig_compact = c
		ed._fill_trig_win()
		await tree.process_frame
	ed._move_step(0, "causes", 1, 3, 2)
	if ed.sc.triggers[0].causes.map(func(c): return int(c.get("g", 0))) != [1, 1, 1]:
		errs.append("editor: dragged into the group: %s" % [ed.sc.triggers[0].causes])
	ed._drop_group(0, 0, true)
	if ed.sc.triggers[0].has("groups") or ed.sc.triggers[0].causes.size() != 3 or ed.sc.triggers[0].causes.any(func(c): return c.has("g")):
		errs.append("editor: ungroup")
	ed.for_player = 1
	ed._open_research()
	ed._r_set(["w-bastard", "granary", "forts"], "shut")
	ed._r_set(["walls"], "start")
	ed._r_copy([2, 3])
	if not ed.sc.preset.banned.get(2, []).has("w-bearded") or not ed.sc.preset.banned.get(3, []).has("w-gladius") or ed.sc.preset.techs.get(3) != ["walls"]:
		errs.append("editor: copied %s %s" % [ed.sc.preset.banned, ed.sc.preset.techs])
	ed.queue_free()
	await tree.process_frame


## 0.47.14: an effect taken out while the text of another is being typed: the text stays with its own effect.
func _typing(errs: Array) -> void:
	var tree: SceneTree = Engine.get_main_loop()
	var ed = load("res://scenes/editor.tscn").instantiate()
	ed.play_scene = ""
	ed.quick_path = "user://test_lists.json"
	tree.root.add_child(ed)
	var sc := TestV04710._sc()
	sc.triggers = [{"id": "a", "causes": [_t(true)], "effects": [{"kind": "wait", "n": 1.0}, {"kind": "wait", "n": 2.0}, {"kind": "notify", "speaker": "", "title": "", "text": ""}]}]
	ed.sc = Scenario.normalize(sc)
	ed._refresh(true)
	ed._open_triggers(0)
	for i in 4:
		await tree.process_frame
	for k in 2:
		var pg: Control = ed.trig_tabs.get_current_tab_control()
		var f: LineEdit = pg.find_children("*", "LineEdit", true, false).filter(func(x): return x.placeholder_text == "the pop-up's title")[0]
		f.grab_focus()
		f.text = "typed %d" % k
		pg.find_children("*", "Button", true, false).filter(func(b): return b.text == "✗")[1].pressed.emit()   # (the first effect's)
		for i in 6:
			await tree.process_frame
		var E: Array = ed.sc.triggers[0].effects
		if E.size() != 2 - k or E[-1].title != "typed %d" % k or E[0].has("title") != (k == 1):
			errs.append("typing: %s" % [E])
	ed.queue_free()
	await tree.process_frame
