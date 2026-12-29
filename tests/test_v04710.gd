class_name TestV04710
extends RefCounted
## 0.47.10: Striders cross rivers, the Underworld Passage for 100 mana, a scenario's own soldiers (the editor's Armory
## tab) and casters, placed armies seen in the editor, monsters shown one figure each.


func run() -> Array:
	var errs := []
	_rivers(errs)
	_soldiers(errs)
	_monsters(errs)
	_timers(errs)
	await _editor(errs)
	return errs


static func _sc(rc := "realm") -> Dictionary:
	var sc := Scenario.make("t", "ember", 40)
	var land := range(sc.map.provinces.size()).filter(func(i): return not sc.map.provinces[i].get("lake", false))
	sc.player.start = land[0]
	sc.player.race = rc
	sc.computers = [{"race": "realm", "start": land[-1], "leader": "", "ai": "moderate", "nation": {}}]
	return Scenario.normalize(sc)


func _rivers(errs: Array) -> void:
	for rc in ["realm", "swamp", "wood"]:
		var g := Scenario.start(_sc(rc))
		var e: Dictionary = g.world.edges.filter(func(x): return x.b >= 0 and not x.open)[0]
		for s in ["river", "trees", "mountains"]:
			e.style = s
			var u: Dictionary = {"kind": g.WAYFINDER, "owner": Game.HOST, "prov": e.a}
			var over: bool = g.path_nbr(u, e.a).any(func(n): return n.q == e.b)
			if over != ((s == "river" and rc == "swamp") or (s == "trees" and rc == "wood")):
				errs.append("rivers: a %s scout over %s: %s" % [rc, s, over])
			u.kind = "army"
			u.troops = {}
			if g.path_nbr(u, e.a).any(func(n): return n.q == e.b):
				errs.append("rivers: an army crossed %s" % s)
		if g.paths_mana("tunnel") != 100 or g.paths_mana("tunnel", true) != 200 or g.paths_mana("forest") != 100:
			errs.append("passage: mana %s" % g.paths_mana("tunnel"))


func _soldiers(errs: Array) -> void:
	var sc := _sc()
	sc.designs = [{"id": "dx-realm-1", "name": "Knight", "race": "realm", "type": "cav", "weapon": "spear", "armor": "plate4", "shield": "round", "horse": "riding"}]
	sc.preset.units = [{"prov": sc.computers[0].start, "owner": 2, "troops": {"dx-realm-1": 5, Game.MAGE: 2, "dx-realm-9": 3}},
		{"prov": sc.player.start, "owner": 1, "troops": {"dx-realm-1": 4}}]
	sc.preset.techs = {2: ["school-death"]}
	Scenario.write("user://t04710.json", Scenario.normalize(sc))
	sc = Scenario.read("user://t04710.json")
	if Scenario.design_used(sc, "dx-realm-1") == "" or Scenario.design_used(sc, "dx-realm-9x") != "":
		errs.append("soldiers: design_used")
	var g := Scenario.start(sc)
	var o: int = g.scn.slots[2]
	var a: Dictionary = g.units.filter(func(u): return u.owner == o and u.kind == "army" and u.troops.has("dx-realm-1"))[0]
	if a.troops != {"dx-realm-1": 5, Game.MAGE: 2} or g.nations[o].school != "death" or g.mages_in(a) != 2:
		errs.append("soldiers: placed %s, school %s" % [a.troops, g.nations[o].school])
	if g.raw_strength([a]) <= g.raw_strength([{"kind": "army", "owner": o, "troops": {"d-rider": 5}}]):
		errs.append("soldiers: tier 4 no stronger than a Rider")
	if g.designs.any(func(d): return d.id.begins_with("dx-")):
		errs.append("soldiers: in the player's own Armory")
	var h = Game.from_save(SaveCodec.from_text(SaveCodec.to_text(g.to_save())))
	if h == null or not h.DSTATS.has("dx-realm-1") or h.design_by_id("dx-realm-1") == null:
		errs.append("soldiers: lost by a save")
	else:
		for i in 200:
			h.step_fixed()


func _timers(errs: Array) -> void:
	var sc := _sc()
	var tm := func(what, type, n, show): return {"kind": "timer", "what": what, "type": type, "n": n, "show": show}
	sc.triggers = [{"id": "a", "name": "", "repeat": false, "mode": "and", "causes": [{"kind": "time", "cmp": "at_least", "n": 0.0}],
		"effects": [tm.call("c", "countdown", 10.0, "shown"), tm.call("s", "stopwatch", 0.0, "shown"), tm.call("h", "stopwatch", 0.0, "hidden"),
			{"kind": "spawn_unit", "player": 2, "prov": sc.computers[0].start, "what": "rng-realm", "n": 4.0}]},
		{"id": "b", "name": "", "repeat": false, "mode": "and", "causes": [{"kind": "timer", "what": "h", "cmp": "at_least", "n": 12.0}], "effects": [tm.call("s", "stop", 0.0, "shown")]}]
	var g := Scenario.start(Scenario.normalize(sc))
	g.paused = false
	g.started = true
	var seen := []
	for i in 280:
		g.step_fixed()
		if i in [85, 225, 270]:
			seen.append(Scenario.shown_timers(g))
	if seen != [["0:06", "0:04"], ["0:11"], []] or not is_equal_approx(g.scn_run.timers.s.v, 12.0) and absf(g.scn_run.timers.s.v - 12.0) > 0.2:
		errs.append("timers: shown %s" % [seen])
	if not g.units.any(func(u): return u.kind == "army" and u.owner == g.scn.slots[2] and u.troops.get("rng-realm", 0) >= 4):
		errs.append("ranged: none placed")
	for rc in Scenario.RACES:
		if not Scenario.soldiers_of(sc, rc).any(func(x): return x[0] == "rng-" + rc and x[1] != ""):
			errs.append("ranged: %s %s" % [rc, Scenario.soldiers_of(sc, rc)])


func _monsters(errs: Array) -> void:
	for n in [1, 3, 10]:
		if MapView.pack_spots(n).size() != n:
			errs.append("monsters: %d spots for %d" % [MapView.pack_spots(n).size(), n])
	var g := Scenario.start(_sc())
	var p: int = g.capital
	g.units = g.units.filter(func(u): return u.kind != "army")
	Scenario.place_mob(g, p, "zombie", {}, 3)
	Scenario.place_troops(g, Game.HOST, p, {"d-sword": 6})
	g.paused = false
	g.started = true
	for i in 400:
		g.step_fixed()
		if not g.battles.is_empty() and g.battles[0].get("ln") is Dictionary:
			break
	if g.battles.is_empty():
		errs.append("monsters: no battle")
		return
	var fx := MapEffects.new(null)
	var figs: Array = fx._line_figs(g, g.battles[0], fx._sides(g, g.battles[0]), 0, 0, 0)
	if figs.filter(func(f): return f.k == "m-zombie").size() != 3:
		errs.append("monsters: figures %s" % [figs.map(func(f): return f.k)])


func _editor(errs: Array) -> void:
	var tree: SceneTree = Engine.get_main_loop()
	var ed = load("res://scenes/editor.tscn").instantiate()
	ed.save_dir = "user://test_ed/"
	ed.play_scene = ""
	tree.root.add_child(ed)
	ed.sc = _sc()
	ed._refresh(true)
	await tree.process_frame
	ed._open_armory("", "inf")
	ed.arm_win._pick("weapon", "longsword" if GameData.c("WEAPONS").has("longsword") else "spear")
	ed.arm_win._pick("armor", "plate4")
	if ed.arm_win.game.gear_why("armor", "plate4") != null or ed.arm_win.game.gear_why("shield", "sham") != null:
		errs.append("editor: gear still locked: %s" % ed.arm_win.game.gear_why("armor", "plate4"))
	ed.arm_win.draft.name = "Guard"
	ed.arm_win._save()
	if ed.sc.designs.size() != 1 or ed.sc.designs[0].armor != "plate4" or ed.sc.designs[0].name != "Guard":
		errs.append("editor: designs %s" % [ed.sc.designs])
	var id: String = ed.sc.designs[0].id if not ed.sc.designs.is_empty() else ""
	ed.arm_win._pick("armor", "chain3")
	ed.arm_win._save()
	if ed.sc.designs.size() != 1 or ed.sc.designs[0].armor != "chain3":
		errs.append("editor: a design saved again: %s" % [ed.sc.designs])
	ed.for_player = 2
	ed.t_design = id
	ed._set_tool("army")
	ed._use_tool(ed.sc.computers[0].start, Vector2.ZERO)
	ed.sc.preset.units = [{"prov": ed.sc.computers[0].start, "owner": 2, "troops": {id: 5}}]
	ed._refresh(true)
	if ed.armory_delete(id):
		errs.append("editor: deleted a design in use")
	if ed.preview.units.any(func(u): return u.kind == "army" and u.get("born") != null):
		errs.append("editor: a placed army still growing in")
	ed.arm_win.close()
	ed.queue_free()
	await tree.process_frame
