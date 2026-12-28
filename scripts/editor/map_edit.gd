class_name MapEdit
extends RefCounted
## 0.26.0: the scenario editor's shape editing (step 7 of the scenario plan; developers only, not in the exports).
## The map is polygons on shared corners: each province's `verts` (corner indices, in order), `vertices` [[x, y]],
## lakes as polygons in the gaps (`lakes[].polys`), rivers as chains of corners. An edit changes only those;
## `rebuild` then makes everything that comes from them again: the borders (each keeps its open / barrier style,
## found by its two corners), the provinces' neighbours, borders and coast (lake shores marked), the rivers' borders,
## the junctions (decorations where barriers meet), the bounds.
## A new province goes at the end of the list (the others keep their numbers); taking one away renumbers everything in
## the scenario that names provinces (`remap_provs`). An edit that would make any shape cross itself or another, or fold
## over, or shrink to nothing, is refused (it returns why, and the scenario is as it was).

const MIN_AREA := 40000.0   # (a province smaller than this, about 200 x 200, can't hold plots)
const NEAR_CORNER := 60.0


static func ek(u: int, v: int) -> String:
	return "%d:%d" % [mini(u, v), maxi(u, v)]


static func vpos(w: Dictionary, v: int) -> Vector2:
	var p = w.vertices[v]
	return Vector2(p[0], p[1])


static func pts(w: Dictionary, verts: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for v in verts:
		out.append(vpos(w, v))
	return out


static func area(P: PackedVector2Array) -> float:
	var a := 0.0
	for i in P.size():
		var p := P[i]
		var q := P[(i + 1) % P.size()]
		a += p.x * q.y - q.x * p.y
	return a / 2.0


## Whether polygon P crosses itself.
static func self_crosses(P: PackedVector2Array) -> bool:
	var n := P.size()
	for i in n:
		for j in range(i + 1, n):
			if j == i + 1 or (i == 0 and j == n - 1):
				continue
			if Geometry2D.segment_intersects_segment(P[i], P[(i + 1) % n], P[j], P[(j + 1) % n]) != null:
				return true
	return false


# =================================================================================================================
# making it all again

## Everything that comes from the polygons, made again (after any edit). The rivers' borders stay rivers.
static func rebuild(w: Dictionary) -> void:
	var old := {}
	for e in w.edges:
		old[ek(e.v[0], e.v[1])] = e
	var river := {}
	for rv in w.rivers:
		for i in rv.verts.size() - 1:
			river[ek(rv.verts[i], rv.verts[i + 1])] = true
	var lake_seg := {}
	for L in w.lakes:
		for poly in L.polys:
			for i in poly.size():
				lake_seg[ek(poly[i], poly[(i + 1) % poly.size()])] = true
	var seg := {}   # key -> [province, ...]
	var order := []
	for i in w.provinces.size():
		var vs: Array = w.provinces[i].verts
		for k in vs.size():
			var key := ek(vs[k], vs[(k + 1) % vs.size()])
			if not seg.has(key):
				seg[key] = []
				order.append([key, vs[k], vs[(k + 1) % vs.size()]])
			seg[key].append(i)
	var edges := []
	var edge_of := {}
	for o in order:
		var ps: Array = seg[o[0]]
		if ps.size() < 2:
			continue
		var e := {"id": edges.size(), "a": ps[0], "b": ps[1], "v": [o[1], o[2]], "open": true, "style": null}
		if old.has(o[0]):
			e.open = old[o[0]].open
			e.style = old[o[0]].style
		if river.has(o[0]):
			e.open = false
			e.style = "river"
		elif e.style == "river":   # (no river runs here now)
			e.open = true
			e.style = null
		edge_of[o[0]] = e.id
		edges.append(e)
	w.edges = edges
	for i in w.provinces.size():
		var P: Dictionary = w.provinces[i]
		P.id = i + 1
		var vs: Array = P.verts
		var es := []
		var nb := []
		var coast := []
		for k in vs.size():
			var u: int = vs[k]
			var v: int = vs[(k + 1) % vs.size()]
			var key := ek(u, v)
			if edge_of.has(key):
				var e: Dictionary = edges[edge_of[key]]
				es.append(e.id)
				var q: int = int(e.b) if int(e.a) == i else int(e.a)
				if not nb.has(q):
					nb.append(q)
			else:
				coast.append([u, v, 1 if lake_seg.has(key) else 0])
		es.sort()
		nb.sort()
		P.edges = es
		P.nbr = nb
		P.adj = nb.duplicate()
		P.coast = coast
		P.site = WorldPrep.centroid(Array(pts(w, vs)).map(func(p): return [p.x, p.y]))
	# rivers: a mouth at the sea; dropped if a border along it has gone
	var rivers := []
	for rv in w.rivers:
		var ok: bool = rv.verts.size() >= 2
		for i in rv.verts.size() - 1:
			if not edge_of.has(ek(rv.verts[i], rv.verts[i + 1])):
				ok = false
		if ok:
			rivers.append(rv)
	w.rivers = rivers
	_junctions(w)
	_bounds(w)


## Where barriers meet, a decoration: a corner of three or more provinces, away from the coast (as the generator).
static func _junctions(w: Dictionary) -> void:
	var cells := {}
	for i in w.provinces.size():
		for v in w.provinces[i].verts:
			cells[v] = int(cells.get(v, 0)) + 1
	var coast := {}
	for P in w.provinces:
		for c in P.coast:
			coast[c[0]] = true
			coast[c[1]] = true
	var bars := {}
	for e in w.edges:
		if not e.open:
			for v in e.v:
				if not bars.has(v):
					bars[v] = []
				bars[v].append(str(e.style))
	var out := []
	var vs := cells.keys()
	vs.sort()
	for v in vs:
		if cells[v] < 3 or coast.has(v):
			continue
		var types: Array = bars.get(v, [])
		var kind := "rocks"
		if types.has("river"):
			kind = "river"
		elif not types.is_empty():
			var best := ""
			var n := 0
			for t in types:
				var c := types.count(t)
				if c > n:
					n = c
					best = t
			kind = best
		out.append({"v": v, "kind": kind})
	w.junctions = out


static func _bounds(w: Dictionary) -> void:
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for P in w.provinces:
		for v in P.verts:
			var p := vpos(w, v)
			lo = lo.min(p)
			hi = hi.max(p)
	w.W = maxf(float(w.W), hi.x + 1500.0)
	w.H = maxf(float(w.H), hi.y + 1500.0)


# =================================================================================================================
# checking

## What's wrong with the shapes (nothing: they're fine): crossing, folding, tiny provinces.
static func problems(w: Dictionary, only := []) -> Array:
	var errs := []
	var which: Array = only if not only.is_empty() else range(w.provinces.size())
	for i in which:
		var P := pts(w, w.provinces[i].verts)
		if P.size() < 3:
			errs.append("province %d has fewer than 3 corners" % i)
		elif self_crosses(P):
			errs.append("province %d crosses itself" % i)
		elif absf(area(P)) < MIN_AREA:
			errs.append("province %d is too small to hold anything" % i)
	if errs.is_empty():
		var c := _crossing(w, which)
		if c != "":
			errs.append(c)
	return errs


## Provinces no army can walk to from the first one (every way in is closed: a barrier, a river, the sea).
static func cut_off(w: Dictionary) -> Array:
	if w.provinces.is_empty():
		return []
	var ways := {}
	for e in w.edges:
		if e.open:
			ways.get_or_add(int(e.a), []).append(int(e.b))
			ways.get_or_add(int(e.b), []).append(int(e.a))
	var seen := {0: true}
	var todo := [0]
	while not todo.is_empty():
		var p: int = todo.pop_back()
		for q in ways.get(p, []):
			if not seen.has(q):
				seen[q] = true
				todo.append(q)
	return range(w.provinces.size()).filter(func(i): return not seen.has(i))


## Two borders or coasts that cross (only those of the provinces in which, against every other).
static func _crossing(w: Dictionary, which: Array) -> String:
	var all := []
	var seen := {}
	for i in w.provinces.size():
		var vs: Array = w.provinces[i].verts
		for k in vs.size():
			var key := ek(vs[k], vs[(k + 1) % vs.size()])
			if not seen.has(key):
				seen[key] = true
				all.append([vs[k], vs[(k + 1) % vs.size()], i])
	var mine := {}
	for i in which:
		mine[i] = true
	for a in all:
		if not mine.has(a[2]):
			continue
		var p1 := vpos(w, a[0])
		var p2 := vpos(w, a[1])
		for b in all:
			if b[0] == a[0] or b[0] == a[1] or b[1] == a[0] or b[1] == a[1]:
				continue
			if Geometry2D.segment_intersects_segment(p1, p2, vpos(w, b[0]), vpos(w, b[1])) != null:
				return "the shapes of provinces %d and %d cross" % [a[2], b[2]]
	return ""


## The orientation all the island's polygons share (the sign of their areas).
static func _turn(w: Dictionary) -> float:
	return signf(area(pts(w, w.provinces[0].verts)))


static func _flipped(w: Dictionary, which: Array) -> bool:
	var s := _turn(w)
	for i in which:
		if signf(area(pts(w, w.provinces[i].verts))) != s:
			return true
	return false


# =================================================================================================================
# the edits (each returns "" or why it was refused; sc is as it was when refused)

## Every province with corner v.
static func provinces_at(w: Dictionary, v: int) -> Array:
	return range(w.provinces.size()).filter(func(i): return w.provinces[i].verts.has(v))


## The corner nearest point at (-1: none within NEAR_CORNER / zoom).
static func corner_near(w: Dictionary, at: Vector2, reach: float) -> int:
	var best := -1
	var bd := reach
	var used := {}
	for P in w.provinces:
		for v in P.verts:
			used[v] = true
	for v in used:
		var d := at.distance_to(vpos(w, v))
		if d < bd:
			bd = d
			best = v
	return best


## Move corner v to point to (every province with it changes; refused if any shape would cross or fold).
static func move_corner(sc: Dictionary, v: int, to: Vector2) -> String:
	var w: Dictionary = sc.map
	var was = w.vertices[v].duplicate()
	var which := provinces_at(w, v)
	w.vertices[v] = [to.x, to.y]
	var why := problems(w, which)
	if why.is_empty() and _flipped(w, which):
		why = ["a province would turn inside out"]
	if not why.is_empty():
		w.vertices[v] = was
		return why[0]
	rebuild(w)
	return ""


## Province p bigger (by > 1) or smaller about its middle; its neighbours give or take the ground.
static func scale_province(sc: Dictionary, p: int, by: float) -> String:
	var w: Dictionary = sc.map
	var vs: Array = w.provinces[p].verts
	var c := Vector2(w.provinces[p].site[0], w.provinces[p].site[1])
	var was := {}
	var which := {}
	for v in vs:
		was[v] = w.vertices[v].duplicate()
		var q: Vector2 = c + (vpos(w, v) - c) * by
		w.vertices[v] = [q.x, q.y]
		for i in provinces_at(w, v):
			which[i] = true
	var why := problems(w, which.keys())
	if why.is_empty() and _flipped(w, which.keys()):
		why = ["a province would turn inside out"]
	if not why.is_empty():
		for v in was:
			w.vertices[v] = was[v]
		return why[0]
	rebuild(w)
	return ""


## The whole island bigger or smaller (about its middle).
static func scale_island(sc: Dictionary, by: float) -> String:
	var w: Dictionary = sc.map
	var c := Vector2(w.center[0], w.center[1])
	var used := {}
	for P in w.provinces:
		for v in P.verts:
			used[v] = true
	for L in w.lakes:
		for poly in L.polys:
			for v in poly:
				used[v] = true
	var was: Array = w.vertices.duplicate(true)
	for v in used:
		var q: Vector2 = c + (vpos(w, v) - c) * by
		w.vertices[v] = [q.x, q.y]
	var why := problems(w)
	if not why.is_empty():
		w.vertices = was
		return why[0]
	w.W = float(w.W) * maxf(by, 1.0)
	w.H = float(w.H) * maxf(by, 1.0)
	rebuild(w)
	return ""


## Split province p along the line through points a and b: a new province (the same terrain) takes one side of it;
## the line's ends become new corners on the borders it crosses (shared with the neighbours, lakes and rivers there).
static func split(sc: Dictionary, p: int, a: Vector2, b: Vector2) -> String:
	var w: Dictionary = sc.map
	var vs: Array = w.provinces[p].verts
	var dir := (b - a).normalized()
	if dir == Vector2.ZERO:
		return "the line has no length"
	var far := 100000.0
	var la := a - dir * far
	var lb := a + dir * far
	var hits := []   # [k (the side from vs[k] to vs[k+1]), point]
	for k in vs.size():
		var p1 := vpos(w, vs[k])
		var p2 := vpos(w, vs[(k + 1) % vs.size()])
		var x = Geometry2D.segment_intersects_segment(la, lb, p1, p2)
		if x != null and x.distance_to(p1) > 1.0 and x.distance_to(p2) > 1.0:
			hits.append([k, x])
	if hits.size() != 2:
		return "the line must cross the province from one side to another (it crosses %d sides)" % hits.size()
	var saved := sc.duplicate(true)
	var nv := []
	var sides := []
	for h in hits:
		sides.append([vs[h[0]], vs[(h[0] + 1) % vs.size()], h[1]])
	for h in sides:
		var u: int = h[0]
		var v: int = h[1]
		var id: int = w.vertices.size()
		w.vertices.append([h[2].x, h[2].y])
		nv.append(id)
		_insert_corner(w, u, v, id)
	vs = w.provinces[p].verts
	var i0: int = vs.find(nv[0])
	var i1: int = vs.find(nv[1])
	var one := []
	var two := []
	var k := i0
	while true:
		one.append(vs[k])
		if k == i1:
			break
		k = (k + 1) % vs.size()
	k = i1
	while true:
		two.append(vs[k])
		if k == i0:
			break
		k = (k + 1) % vs.size()
	var q: int = w.provinces.size()
	var NP: Dictionary = w.provinces[p].duplicate(true)
	w.provinces[p].verts = one
	NP.verts = two
	w.provinces.append(NP)
	var why := problems(w, [p, q])
	if not why.is_empty():
		restore(sc, saved)
		return why[0]
	rebuild(w)
	return ""


## Put the scenario back as it was, in place (whoever holds its map or its parts keeps seeing it).
static func restore(sc: Dictionary, saved: Dictionary) -> void:
	for k in saved:
		if sc.get(k) is Dictionary and saved[k] is Dictionary:
			sc[k].clear()
			sc[k].merge(saved[k], true)
		else:
			sc[k] = saved[k]


## Put new corner id on the side u-v everywhere: every province and lake polygon with that side, and a river along it.
static func _insert_corner(w: Dictionary, u: int, v: int, id: int) -> void:
	var polys := []
	for P in w.provinces:
		polys.append(P.verts)
	for L in w.lakes:
		for poly in L.polys:
			polys.append(poly)
	for poly in polys:
		for k in poly.size():
			var x: int = poly[k]
			var y: int = poly[(k + 1) % poly.size()]
			if (x == u and y == v) or (x == v and y == u):
				poly.insert(k + 1, id)
				break
	for rv in w.rivers:
		for k in rv.verts.size() - 1:
			if (rv.verts[k] == u and rv.verts[k + 1] == v) or (rv.verts[k] == v and rv.verts[k + 1] == u):
				rv.verts.insert(k + 1, id)
				break


## Merge province q into its neighbour p (p keeps its terrain and number; q's number goes, the ones after it move
## down by one).
static func merge(sc: Dictionary, p: int, q: int) -> String:
	var w: Dictionary = sc.map
	if p == q or not w.provinces[p].nbr.has(q):
		return "pick two provinces next to each other"
	var A: Array = w.provinces[p].verts
	var B: Array = w.provinces[q].verts
	var shared := A.filter(func(v): return B.has(v))
	if shared.size() != 2:
		return "they touch along more than one border: merge something else first"
	var saved := sc.duplicate(true)
	# walk A from one shared corner round to the other the long way, then B back
	var s0: int = shared[0]
	var s1: int = shared[1]
	var ia := A.find(s1)
	if A[(ia + 1) % A.size()] == s0:
		var t := s0
		s0 = s1
		s1 = t
	var out := []
	var k := A.find(s1)
	while true:
		out.append(A[k])
		if A[k] == s0:
			break
		k = (k + 1) % A.size()
	var j := (B.find(s0) + 1) % B.size()
	while B[j] != s1:
		out.append(B[j])
		j = (j + 1) % B.size()
	w.provinces[p].verts = out
	_drop_province(sc, q, p)
	_straighten(w, [s0, s1])
	var pp := p if p < q else p - 1
	var why := problems(w, [pp])
	if not why.is_empty():
		restore(sc, saved)
		return why[0]
	rebuild(w)
	return ""


## Corners left between only two sides of the same pair (or of one coast) are taken out: the border runs straight.
static func _straighten(w: Dictionary, vs: Array) -> void:
	for v in vs:
		var have := provinces_at(w, v)
		var lakes := 0
		for L in w.lakes:
			for poly in L.polys:
				if poly.has(v):
					lakes += 1
		var in_river: bool = w.rivers.any(func(rv): return rv.verts.has(v))
		if in_river or lakes > 0 or have.size() > 2:
			continue
		if have.size() == 2:
			var a: Array = w.provinces[have[0]].verts
			var b: Array = w.provinces[have[1]].verts
			# both their sides at v are between the two of them: v is in the middle of their border
			var an := [a[(a.find(v) + 1) % a.size()], a[(a.find(v) - 1 + a.size()) % a.size()]]
			if an.all(func(x): return b.has(x)) and a.size() > 3 and b.size() > 3:
				a.erase(v)
				b.erase(v)
		elif have.size() == 1:
			var c: Array = w.provinces[have[0]].verts
			if c.size() > 3:
				c.erase(v)


## Province q goes: everything that names provinces is renumbered (q's things go to province into, or go if -1).
static func _drop_province(sc: Dictionary, q: int, into: int) -> void:
	sc.map.provinces.remove_at(q)
	var f := func(x: int) -> int:
		if x == q:
			return (into if into < q else into - 1) if into >= 0 else -1
		return x - 1 if x > q else x
	remap_provs(sc, f)


## Renumber every province the scenario names by f (old -> new; -1: it's gone).
static func remap_provs(sc: Dictionary, f: Callable) -> void:
	var P: Dictionary = sc.player
	P.start = f.call(P.start) if P.start >= 0 else -1
	for C in sc.computers:
		C.start = f.call(C.start) if C.start >= 0 else -1
	var R: Dictionary = sc.preset
	for k in ["settlements", "buildings", "units"]:
		var keep := []
		for x in R[k]:
			x.prov = f.call(x.prov)
			if x.prov >= 0:
				keep.append(x)
		R[k] = keep
	for o in R.explored:
		R.explored[o] = R.explored[o].map(func(p): return f.call(p)).filter(func(p): return p >= 0)
	for k in ["gangs", "digs"]:   # (0.47.8: these stayed behind on the old numbers)
		var kept := []
		for x in R.get(k, []):
			x.prov = f.call(int(x.prov))
			if x.prov >= 0:
				kept.append(x)
		R[k] = kept
	R.deposits = R.get("deposits", []).map(func(p): return f.call(int(p))).filter(func(p): return p >= 0)
	var res := {}   # (0.47.9)
	for p in R.get("reserved", {}):
		if f.call(int(p)) >= 0:
			res[f.call(int(p))] = R.reserved[p]
	R.reserved = res
	for B in sc.get("behaviors", []):
		for k in ["want", "avoid"]:
			B[k] = B[k].map(func(p): return f.call(int(p))).filter(func(p): return p >= 0)
		B.guard = f.call(int(B.guard)) if int(B.guard) >= 0 else -1
	for T in sc.triggers:
		for e in T.causes + T.effects:
			for k in ["prov", "to"]:
				if e.has(k) and int(e[k]) >= 0:
					e[k] = f.call(int(e[k]))
	var w: Dictionary = sc.map
	for key in ["names", "variants"]:
		var out := {}
		for p in w[key]:
			var n: int = f.call(int(p))
			if n >= 0 and not out.has(n):
				out[n] = w[key][p]
		w[key] = out
	for k in ["death", "oasis", "heart"]:
		if int(w.unique.get(k, -1)) >= 0:
			var n: int = f.call(int(w.unique[k]))
			w.unique[k] = n
			w.unique[k + "Guard"] = f.call(int(w.unique[k + "Guard"])) if n >= 0 else -1
			if n < 0 or w.unique[k + "Guard"] < 0:
				w.unique[k] = -1
				w.unique[k + "Guard"] = -1


## Province p goes back to the sea (into a lake, if lake).
static func sink(sc: Dictionary, p: int, lake := false) -> String:
	var w: Dictionary = sc.map
	if w.provinces.size() <= RealmGen.MIN_PROVS:
		return "an island needs at least %d provinces" % RealmGen.MIN_PROVS
	var saved := sc.duplicate(true)
	if lake:
		var vs: Array = w.provinces[p].verts.duplicate()
		var joined := false
		for L in w.lakes:   # (next to a lake: part of it)
			for poly in L.polys:
				if vs.any(func(v): return poly.has(v)):
					L.polys.append(vs)
					L.cells = L.polys.size()
					joined = true
					break
			if joined:
				break
		if not joined:
			w.lakes.append({"cells": 1, "polys": [vs]})
		var inland := true
		for c in w.provinces[p].coast:
			if c[2] == 0:
				inland = false
		if not inland:
			restore(sc, saved)
			return "a lake can't be on the coast"
	_drop_province(sc, p, -1)
	rebuild(w)
	return ""


## New land: a province out from the coast side nearest point at (the same terrain as the province there), or a lake
## cell under at made into land.
static func raise(sc: Dictionary, at: Vector2) -> String:
	var w: Dictionary = sc.map
	for li in w.lakes.size():
		var L: Dictionary = w.lakes[li]
		for pi in L.polys.size():
			if Geometry2D.is_point_in_polygon(at, pts(w, L.polys[pi])):
				var vs: Array = L.polys[pi]
				L.polys.remove_at(pi)
				L.cells = L.polys.size()
				if L.polys.is_empty():
					w.lakes.remove_at(li)
				var near := -1
				for i in w.provinces.size():
					if vs.any(func(v): return w.provinces[i].verts.has(v)):
						near = i
						break
				w.provinces.append({"id": 0, "site": [0, 0], "verts": vs, "terrain": w.provinces[maxi(near, 0)].terrain, "adj": [], "nbr": [], "edges": [], "coast": []})
				if _turn(w) != signf(area(pts(w, vs))):
					vs.reverse()
				rebuild(w)
				return ""
	var best := []
	var bd := 900.0
	for i in w.provinces.size():
		for c in w.provinces[i].coast:
			if c[2] != 0:
				continue
			var d := at.distance_to(Geometry2D.get_closest_point_to_segment(at, vpos(w, c[0]), vpos(w, c[1])))
			if d < bd:
				bd = d
				best = [i, c[0], c[1]]
	if best.is_empty():
		return "click in the sea next to the coast, or in a lake"
	var i: int = best[0]
	var u: int = best[1]
	var v: int = best[2]
	var pu := vpos(w, u)
	var pv := vpos(w, v)
	var mid := (pu + pv) / 2.0
	var out := (mid - Vector2(w.provinces[i].site[0], w.provinces[i].site[1])).normalized()
	var depth := clampf(pu.distance_to(pv), 300.0, 700.0)
	var saved := sc.duplicate(true)
	var a: int = w.vertices.size()
	w.vertices.append([pu.x + out.x * depth, pu.y + out.y * depth])
	w.vertices.append([pv.x + out.x * depth, pv.y + out.y * depth])
	var vs := [v, u, a, a + 1]
	w.provinces.append({"id": 0, "site": [0, 0], "verts": vs, "terrain": w.provinces[i].terrain, "adj": [], "nbr": [], "edges": [], "coast": []})
	var q: int = w.provinces.size() - 1
	if _turn(w) != signf(area(pts(w, vs))):
		vs.reverse()
	var why := problems(w, [q])
	if not why.is_empty():
		restore(sc, saved)
		return why[0]
	rebuild(w)
	return ""


## Province P's coast border c the way its outline runs: [u, v] (the coast lists have them either way round).
static func coast_dir(P: Dictionary, c: Array) -> Array:
	var i: int = P.verts.find(int(c[0]))
	return [int(c[0]), int(c[1])] if i >= 0 and int(P.verts[(i + 1) % P.verts.size()]) == int(c[1]) else [int(c[1]), int(c[0])]


## The coast border nearest point at within reach: [u, v], as its province's outline runs ([]: none; lake shores don't count).
static func coast_near(w: Dictionary, at: Vector2, reach: float) -> Array:
	var best := []
	var bd := reach
	for P in w.provinces:
		for c in P.coast:
			if c[2] != 0:
				continue
			var d := at.distance_to(Geometry2D.get_closest_point_to_segment(at, vpos(w, c[0]), vpos(w, c[1])))
			if d < bd:
				bd = d
				best = coast_dir(P, c)
	return best


## 0.47.7: new land against several coast borders at once (segs: [[u, v]] from coast_near, in any order; they must follow
## one another along the coast). It reaches as far out as makes it nearest the island's usual province size; a bay may
## be filled straight across.
static func raise_along(sc: Dictionary, segs: Array) -> String:
	var w: Dictionary = sc.map
	if segs.is_empty():
		return "click the coast borders the new land should touch first"
	var next := {}
	var into := {}
	for s in segs:
		next[s[0]] = s[1]
		into[s[1]] = true
	var heads: Array = next.keys().filter(func(v): return not into.has(v))
	if heads.size() != 1 or next.size() != segs.size():
		return "those coast borders don't follow one another: click the ones between them too"
	var chain := [heads[0]]
	while next.has(chain.back()):
		chain.append(next[chain.back()])
	if chain.size() != segs.size() + 1:
		return "those coast borders don't follow one another: click the ones between them too"
	var turn := _turn(w)
	var out := Vector2.ZERO   # (toward the sea: square to the borders, the long ones counting more)
	for i in chain.size() - 1:
		var d := vpos(w, chain[i + 1]) - vpos(w, chain[i])
		out += Vector2(d.y, -d.x) * turn
	var chord := vpos(w, chain.back()) - vpos(w, chain[0])
	if out.length() < 1.0:
		out = Vector2(chord.y, -chord.x) * turn
	out = out.normalized()
	var usual := 0.0
	for P in w.provinces:
		usual += absf(area(pts(w, P.verts)))
	usual /= w.provinces.size()
	var land: Array = w.provinces.map(func(P): return Vector2(P.site[0], P.site[1]))
	var home := -1
	for i in w.provinces.size():
		if w.provinces[i].coast.any(func(c): return coast_dir(w.provinces[i], c) == [chain[0], chain[1]]):
			home = i
	var base := chain.duplicate()
	base.reverse()
	var saved := sc.duplicate(true)
	var best := []   # [how far from the usual size, the two outer corners]
	var why := "there is no room for it there"
	var norms := []   # (round a headland: every corner straight out from the coast, not all the same way)
	for i in chain.size():
		var d := Vector2.ZERO
		if i > 0:
			d += (vpos(w, chain[i]) - vpos(w, chain[i - 1])).normalized()
		if i < chain.size() - 1:
			d += (vpos(w, chain[i + 1]) - vpos(w, chain[i])).normalized()
		norms.append((Vector2(d.y, -d.x) * turn).normalized())
	var shapes := [[]]   # (the outer corners to try: none: a bay filled straight across)
	for depth in [700.0, 550.0, 420.0, 300.0, 200.0, 120.0]:
		shapes.append([vpos(w, chain[0]) + out * depth, vpos(w, chain.back()) + out * depth])
		shapes.append(range(chain.size()).map(func(i): return vpos(w, chain[i]) + norms[i] * depth))
		shapes.append([vpos(w, chain[0]) + (out + norms[0]).normalized() * depth, vpos(w, chain.back()) + (out + norms.back()).normalized() * depth])
		shapes.append([(vpos(w, chain[0]) + vpos(w, chain.back())) / 2.0 + out * depth])
	for outer in shapes:
		var P := PackedVector2Array(base.map(func(v): return vpos(w, v)) + outer)
		if P.size() < 3 or signf(area(P)) != turn or land.any(func(s): return Geometry2D.is_point_in_polygon(s, P)):
			continue
		var n: int = w.vertices.size()
		var vs := base.duplicate()
		for x in outer:
			vs.append(w.vertices.size())
			w.vertices.append([x.x, x.y])
		w.provinces.append({"id": 0, "site": [0, 0], "verts": vs, "terrain": w.provinces[home].terrain, "adj": [], "nbr": [], "edges": [], "coast": []})
		var bad := problems(w, [w.provinces.size() - 1])
		w.provinces.pop_back()
		w.vertices.resize(n)
		if not bad.is_empty():
			why = bad[0]
			continue
		var off := absf(absf(area(P)) - usual) + (usual if outer.size() == 1 else 0.0)   # (a point only when nothing else fits)
		if best.is_empty() or off < best[0]:
			best = [off, outer]
	if best.is_empty():
		restore(sc, saved)
		return why
	var vs := base.duplicate()
	for x in best[1]:
		vs.append(w.vertices.size())
		w.vertices.append([x.x, x.y])
	w.provinces.append({"id": 0, "site": [0, 0], "verts": vs, "terrain": w.provinces[home].terrain, "adj": [], "nbr": [], "edges": [], "coast": []})
	rebuild(w)
	return ""


# --- rivers ---

## A river along corners vs (its mouth, the first, on the sea; every step along a border between two provinces).
static func add_river(sc: Dictionary, vs: Array) -> String:
	var w: Dictionary = sc.map
	if vs.size() < 2:
		return "a river needs two corners or more"
	var on_coast := false
	for P in w.provinces:
		for c in P.coast:
			if c[2] == 0 and (c[0] == vs[0] or c[1] == vs[0]):
				on_coast = true
	if not on_coast:
		return "a river starts at the sea: its first corner must be on the coast"
	var have := {}
	for e in w.edges:
		have[ek(e.v[0], e.v[1])] = true
	for i in vs.size() - 1:
		if not have.has(ek(vs[i], vs[i + 1])):
			return "a river runs along borders between provinces: corners %d and %d aren't one" % [vs[i], vs[i + 1]]
	for R in w.rivers:
		var rv: Array = R.verts
		for j in rv.size() - 1:
			for i in vs.size() - 1:
				if ek(rv[j], rv[j + 1]) == ek(vs[i], vs[i + 1]):
					return "there's a river along there already"
	w.rivers.append({"verts": vs.duplicate(), "lake": null})
	rebuild(w)
	return ""


## The river with a border near point at goes (its borders open).
static func remove_river(sc: Dictionary, at: Vector2) -> String:
	var w: Dictionary = sc.map
	var best := -1
	var bd := 200.0
	for r in w.rivers.size():
		var vs: Array = w.rivers[r].verts
		for i in vs.size() - 1:
			var d := at.distance_to(Geometry2D.get_closest_point_to_segment(at, vpos(w, vs[i]), vpos(w, vs[i + 1])))
			if d < bd:
				bd = d
				best = r
	if best < 0:
		return "no river near there"
	w.rivers.remove_at(best)
	rebuild(w)
	return ""
