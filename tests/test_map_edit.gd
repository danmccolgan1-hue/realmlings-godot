extends RefCounted
## 0.26.0: shape editing (MapEdit, the scenario editor's; developers only). Moving a corner, a province bigger and
## smaller, the island bigger, splitting, merging, sinking (to the sea and into a lake), raising land (from the sea
## and from a lake), rivers drawn and taken away; refused edits leave the scenario as it was; province numbers that
## change carry everything that names them; and after each edit the scenario still checks, starts and plays.

var land := []


func run() -> Array:
	var errs := []
	var keep := Game.QUESTS
	Game.QUESTS = false
	var sc := Scenario.make("shapes", "harbor7", 60)
	var w: Dictionary = sc.map
	land = range(w.provinces.size())
	sc.player.start = 0
	_plays(sc, "the island as made", errs)

	# a corner moved a little: every province with it changes; moved across another border: refused
	var v: int = -1
	for c in w.provinces[5].verts:
		if MapEdit.provinces_at(w, c).size() == 3:
			v = c
	var p0 := MapEdit.vpos(w, v)
	var c5 := Vector2(w.provinces[5].site[0], w.provinces[5].site[1])
	var why := MapEdit.move_corner(sc, v, p0.lerp(c5, 0.15))
	if why != "" or MapEdit.vpos(w, v).distance_to(p0.lerp(c5, 0.15)) > 0.01:
		errs.append("corner: a small move was refused (%s)" % why)
	var before: Dictionary = sc.duplicate(true)
	var far_side := Vector2(w.provinces[5].site[0], w.provinces[5].site[1]) * 2.0 - MapEdit.vpos(w, v) * 1.0
	why = MapEdit.move_corner(sc, v, far_side + (far_side - c5) * 3.0)
	if why == "" or sc.map.vertices != before.map.vertices:
		errs.append("corner: a move far across the province was taken (%s)" % why)
	_plays(sc, "a corner moved", errs)

	# a province bigger and smaller
	var a0: float = absf(MapEdit.area(MapEdit.pts(w, w.provinces[7].verts)))
	why = MapEdit.scale_province(sc, 7, 1.1)
	var a1: float = absf(MapEdit.area(MapEdit.pts(w, w.provinces[7].verts)))
	if why != "" or a1 <= a0 * 1.1:
		errs.append("scale: bigger gave %s (%.0f -> %.0f)" % [why, a0, a1])
	if MapEdit.scale_province(sc, 7, 0.01) == "":
		errs.append("scale: shrinking to nothing was taken")
	why = MapEdit.scale_island(sc, 1.2)
	if why != "":
		errs.append("scale: the island 20%% bigger was refused (%s)" % why)
	_plays(sc, "provinces and the island scaled", errs)

	# split: a new province at the end, the same terrain; the neighbours get the new corners
	var n0: int = w.provinces.size()
	var c := Vector2(w.provinces[10].site[0], w.provinces[10].site[1])
	var t10: String = w.provinces[10].terrain
	sc.map.names[10] = "Lockwood"
	sc.preset.settlements = [{"prov": 12, "owner": 1, "stage": 0}]
	why = MapEdit.split(sc, 10, c + Vector2(-50, -10), c + Vector2(50, 10))
	if why != "" or w.provinces.size() != n0 + 1 or w.provinces[n0].terrain != t10 or not w.provinces[10].nbr.has(n0):
		errs.append("split: %s, %d provinces" % [why, w.provinces.size()])
	if MapEdit.split(sc, 10, c, c) == "":
		errs.append("split: a line with no length was taken")
	_plays(sc, "a province split", errs)

	# merge: the province after it moves down by one, and so does everything naming it
	var q: int = w.provinces[10].nbr.filter(func(x): return x != n0 and x > 10)[0]
	var settle_at: int = sc.preset.settlements[0].prov
	var n1: int = w.provinces.size()
	why = MapEdit.merge(sc, 10, q)
	if why != "" or w.provinces.size() != n1 - 1:
		errs.append("merge: %s, %d provinces" % [why, w.provinces.size()])
	var want_settle: int = settle_at - 1 if settle_at > q else (10 if settle_at == q else settle_at)
	if sc.preset.settlements.size() != 1 or sc.preset.settlements[0].prov != want_settle or sc.map.names.get(10) != "Lockwood":
		errs.append("merge: the settlement is on %s (want %d), names %s" % [sc.preset.settlements, want_settle, sc.map.names])
	if MapEdit.merge(sc, 0, 0) == "":
		errs.append("merge: a province with itself was taken")
	_plays(sc, "two provinces merged", errs)

	# sink a coastal province; an inland one into a lake; raise land from the sea and from that lake
	var coastal := -1
	var inland := -1
	for i in w.provinces.size():
		if i == sc.player.start:
			continue
		var on_sea: bool = w.provinces[i].coast.any(func(x): return x[2] == 0)
		if on_sea and coastal < 0 and w.provinces[i].nbr.size() >= 2:
			coastal = i
	var n2: int = w.provinces.size()
	if MapEdit.sink(sc, coastal, true) == "":
		errs.append("sink: a lake on the coast was taken")
	why = MapEdit.sink(sc, coastal)
	if why != "" or w.provinces.size() != n2 - 1:
		errs.append("sink: %s" % why)
	for i in w.provinces.size():
		if i != sc.player.start and w.provinces[i].coast.is_empty() and inland < 0:
			inland = i
	var lake_polys: Array = w.provinces[inland].verts.duplicate()
	var cells0 := _lake_cells(w)
	why = MapEdit.sink(sc, inland, true)
	if why != "" or _lake_cells(w) != cells0 + 1 or not w.provinces.any(func(P): return P.coast.any(func(x): return x[2] == 1)):
		errs.append("lake: %s, %d lakes" % [why, w.lakes.size()])
	_plays(sc, "land sunk and a lake made", errs)
	var lc := Vector2.ZERO
	for vv in lake_polys:
		lc += MapEdit.vpos(w, vv)
	lc /= lake_polys.size()
	var n3: int = w.provinces.size()
	why = MapEdit.raise(sc, lc)
	if why != "" or w.provinces.size() != n3 + 1 or _lake_cells(w) != cells0:
		errs.append("raise: the lake back to land: %s, %d lake cells" % [why, _lake_cells(w)])
	var shore := -1
	for i in w.provinces.size():
		for x in w.provinces[i].coast:
			if x[2] == 0 and shore < 0:
				shore = i
	var seg: Array = w.provinces[shore].coast.filter(func(x): return x[2] == 0)[0]
	var mid := (MapEdit.vpos(w, seg[0]) + MapEdit.vpos(w, seg[1])) / 2.0
	var outward := (mid - Vector2(w.provinces[shore].site[0], w.provinces[shore].site[1])).normalized()
	var n4: int = w.provinces.size()
	why = MapEdit.raise(sc, mid + outward * 100.0)
	if why != "" and not why.contains("cross"):
		errs.append("raise: from the sea: %s" % why)
	elif why == "" and (w.provinces.size() != n4 + 1 or not w.provinces[n4].nbr.has(shore)):
		errs.append("raise: the new land isn't next to the coast it came out of")
	if MapEdit.raise(sc, Vector2(-99999, -99999)) == "":
		errs.append("raise: land far out at sea was taken")
	_plays(sc, "land raised", errs)
	_raise_along(errs)

	# a river from the coast inland along borders (not already a river); then taken away
	var sea := {}
	for P in w.provinces:
		for x in P.coast:
			if x[2] == 0:
				sea[x[0]] = true
				sea[x[1]] = true
	var rivered := {}
	for R in w.rivers:
		for j in R.verts.size() - 1:
			rivered[MapEdit.ek(R.verts[j], R.verts[j + 1])] = true
	var path := []
	for e in w.edges:
		if not e.open or rivered.has(MapEdit.ek(e.v[0], e.v[1])) or not path.is_empty():
			continue
		if sea.has(e.v[0]) and not sea.has(e.v[1]):
			path = [e.v[0], e.v[1]]
		elif sea.has(e.v[1]) and not sea.has(e.v[0]):
			path = [e.v[1], e.v[0]]
	var nr: int = w.rivers.size()
	if MapEdit.add_river(sc, [path[1], path[0]]) == "":
		errs.append("river: one starting inland was taken")
	why = MapEdit.add_river(sc, path)
	var re: Array = w.edges.filter(func(e): return MapEdit.ek(e.v[0], e.v[1]) == MapEdit.ek(path[0], path[1]))
	if why != "" or w.rivers.size() != nr + 1 or re.is_empty() or re[0].style != "river" or re[0].open:
		errs.append("river: %s, rivers %d -> %d, %s, path %s" % [why, nr, w.rivers.size(), re, path])
	if MapEdit.add_river(sc, path) == "":
		errs.append("river: the same river twice was taken")
	_plays(sc, "a river drawn", errs)
	why = MapEdit.remove_river(sc, (MapEdit.vpos(w, path[0]) + MapEdit.vpos(w, path[1])) / 2.0)
	re = w.edges.filter(func(e): return MapEdit.ek(e.v[0], e.v[1]) == MapEdit.ek(path[0], path[1]))
	if why != "" or re[0].style == "river" or not re[0].open:
		errs.append("river: taking it away: %s, %s" % [why, re])
	if not MapEdit.problems(w).is_empty():
		errs.append("shapes: %s" % [MapEdit.problems(w)])
	Game.QUESTS = keep
	_editor(errs)
	return errs


## The Shape tab: each tool used the way clicks on the map use it; one Undo each; a refused edit changes nothing.
func _editor(errs: Array) -> void:
	var root: Window = (Engine.get_main_loop() as SceneTree).root
	var ed = load("res://scenes/editor.tscn").instantiate()
	ed.play_scene = ""
	root.add_child(ed)
	ed.f_provs.value = 40
	ed.make_island("harbor7")
	var w: Dictionary = ed.sc.map
	var mid := func(p: int) -> Vector2:
		return Vector2(w.provinces[p].site[0], w.provinces[p].site[1])
	var n0: int = w.provinces.size()
	var u0: int = ed.undo.size()
	# split with two clicks, then undo it
	var p := 3
	ed._set_tool("split")
	ed.click(mid.call(p) + Vector2(-40, -5))
	ed.click(mid.call(p) + Vector2(40, 5))
	if ed.sc.map.provinces.size() != n0 + 1 or ed.undo.size() != u0 + 1 or ed.preview.G.provs.size() != n0 + 1:
		errs.append("editor: split gave %d provinces (preview %d), %d undos" % [ed.sc.map.provinces.size(), ed.preview.G.provs.size(), ed.undo.size()])
	ed._undo()
	if ed.sc.map.provinces.size() != n0:
		errs.append("editor: undo after a split left %d provinces" % ed.sc.map.provinces.size())
	# merge two neighbours
	w = ed.sc.map
	var q: int = w.provinces[p].nbr[0]
	ed._set_tool("merge")
	ed.click(mid.call(p))
	ed.click(mid.call(q))
	if ed.sc.map.provinces.size() != n0 - 1:
		errs.append("editor: merge gave %d provinces (%s)" % [ed.sc.map.provinces.size(), ed.status.text])
	ed._undo()
	# a corner dragged a little (press, move, release)
	w = ed.sc.map
	var v: int = w.provinces[p].verts[0]
	var from := MapEdit.vpos(w, v)
	ed._set_tool("corner")
	ed.click(from)
	ed.drag_to = from.lerp(mid.call(p), 0.1)
	ed._corner_done()
	if MapEdit.vpos(ed.sc.map, v).distance_to(from.lerp(mid.call(p), 0.1)) > 0.01:
		errs.append("editor: the corner didn't move (%s)" % ed.status.text)
	# refused: a corner dragged far through the island; nothing changes, no Undo
	var u1: int = ed.undo.size()
	var keep_v = ed.sc.map.vertices.duplicate(true)
	ed.click(MapEdit.vpos(ed.sc.map, v))
	ed.drag_to = mid.call(p) * 2.0 - MapEdit.vpos(ed.sc.map, v) + (mid.call(p) - MapEdit.vpos(ed.sc.map, v)) * 4.0
	ed._corner_done()
	if ed.undo.size() != u1 or ed.sc.map.vertices != keep_v or not ed.status.text.begins_with("Not done"):
		errs.append("editor: a bad corner move was taken (%s)" % ed.status.text)
	# bigger, the island smaller, raise land at a lake or the sea, the Check button
	ed._set_tool("grow")
	ed.click(mid.call(p))
	if ed.undo.size() != u1 + 1:
		errs.append("editor: Bigger did nothing (%s)" % ed.status.text)
	ed._shape_edit(func(): return MapEdit.scale_island(ed.sc, 1.0 / 1.1), "")
	ed._check_shapes()
	if not ed.status.text.begins_with("The shapes are fine"):
		errs.append("editor: Check says %s" % ed.status.text)
	# a river: corners clicked, then Finish
	w = ed.sc.map
	var sea := {}
	for P in w.provinces:
		for x in P.coast:
			if x[2] == 0:
				sea[x[0]] = true
	var path := []
	for e in w.edges:
		if path.is_empty() and e.open and sea.has(e.v[0]) and not sea.has(e.v[1]):
			path = [e.v[0], e.v[1]]
	var nr: int = w.rivers.size()
	ed._set_tool("river")
	for c in path:
		ed.click(MapEdit.vpos(w, c))
	ed._finish_river()
	if ed.sc.map.rivers.size() != nr + 1 or not ed.river_path.is_empty():
		errs.append("editor: no river (%s)" % ed.status.text)
	if not Scenario.check(ed.sc).all(func(x): return x.contains("no start")):
		errs.append("editor: problems %s" % [Scenario.check(ed.sc)])
	ed.queue_free()


func _lake_cells(w: Dictionary) -> int:
	var n := 0
	for L in w.lakes:
		n += L.polys.size()
	return n


## After an edit: the scenario checks, its file reads back, and it plays a little (and its shapes are fine).
func _plays(sc: Dictionary, what: String, errs: Array) -> void:
	var why := Scenario.check(sc) + MapEdit.problems(sc.map)
	if not why.is_empty():
		errs.append("%s: problems %s" % [what, why])
		return
	Scenario.write("user://test_map_edit.json", sc)
	var back := Scenario.read("user://test_map_edit.json")
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_map_edit.json"))
	var g := Scenario.start(back)
	if g.G.provs.size() != sc.map.provinces.size():
		errs.append("%s: the game has %d provinces, not %d" % [what, g.G.provs.size(), sc.map.provinces.size()])
		return
	g.paused = false
	for i in 300:
		g.step_fixed()
	var h := Game.load_text(g.save_text())
	if h.checksum() != g.checksum():
		errs.append("%s: a save doesn't load the same" % what)


## 0.47.7: new land against several coast borders at once touches every province behind them.
func _raise_along(errs: Array) -> void:
	var made := 0
	var tried := 0
	var whys := {}
	for seed in ["ember", "harbor7", "river559"]:
		var base := Scenario.make("along", seed, 40)
		base.player.start = 0
		var w: Dictionary = base.map
		var segs := {}   # corner -> [next corner, province]
		for i in w.provinces.size():
			for c in w.provinces[i].coast:
				if c[2] == 0:
					var cd := MapEdit.coast_dir(w.provinces[i], c)
					segs[cd[0]] = [cd[1], i]
		for u in segs.keys().slice(0, 24):
			for want in [2, 3]:   # (borders of this many provinces in a row)
				var pick := []
				var of := {}
				var v: int = u
				while segs.has(v) and (of.size() < want or of.has(segs[v][1])) and pick.size() < 12:
					if of.size() == want:
						break
					of[segs[v][1]] = true
					pick.append([v, segs[v][0]])
					v = segs[v][0]
				if of.size() < want:
					continue
				tried += 1
				var sc: Dictionary = base.duplicate(true)
				var n: int = sc.map.provinces.size()
				pick.reverse()   # (in any order)
				var why := MapEdit.raise_along(sc, pick)
				if why != "":
					whys[why.left(30)] = int(whys.get(why.left(30), 0)) + 1
					if sc.map.provinces.size() != n or sc.map.vertices.size() != w.vertices.size():
						errs.append("raise along: a refused one changed the map")
					continue
				made += 1
				var P: Dictionary = sc.map.provinces[n]
				if not of.keys().all(func(i): return P.nbr.any(func(q): return int(q) == i)):
					errs.append("raise along: %s doesn't border all of %s" % [P.nbr, of.keys()])
				if not MapEdit.problems(sc.map).is_empty():
					errs.append("raise along: %s" % [MapEdit.problems(sc.map)])
				if made == 1:
					_plays(sc, "land raised along the coast", errs)
	if made < tried * 0.6 or tried < 20:
		errs.append("raise along: only %d of %d places took it" % [made, tried])
	print("    raise along the coast: %d of %d places; refused: %s" % [made, tried, whys])
	var far := Scenario.make("far", "ember", 40)
	var cs: Array = []
	for P in far.map.provinces:
		for c in P.coast:
			if c[2] == 0:
				cs.append(MapEdit.coast_dir(P, c))
	if not MapEdit.raise_along(far, [cs[0], cs[cs.size() / 2]]).contains("follow one another"):
		errs.append("raise along: borders far apart were taken")
