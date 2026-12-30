class_name MapView
extends Node2D
## The map: MapLayers draws the land, sea, nation borders and fog below; this node draws the game on top
## (roads, walls, the selection, settlements, buildings and units with the exported art). Only draws; never changes
## the game.

const TER_BASE := {"grassland": Color("#9bd95f"), "forest": Color("#4ba557"), "desert": Color("#f4cd72"), "swamp": Color("#7b9c86")}
const SEA := Color("#2b7fc4")
const SAND := Color("#f2dfa2")
const OL := Color("#1d1a22")
const STYLE_COL := {"mountains": Color("#7d7a86"), "trees": Color("#2b6b35"), "ruins": Color("#9a7b5a"), "river": Color("#55a6dc"), "wall": Color("#8a5a34")}
const ROAD_COL := Color("#c9a46a")
var demand_provs := []   # 2026-12-06: provinces being chosen in a peace deal (the Diplomacy window sets them)
const STAGE_ART := ["outpost", "fort", "capital"]

var world: Dictionary
var game: Game
var polys := []        # PackedVector2Array per province
var font: Font
var selected_part := ""   # "settlement" or "<type>@<slot>" when a building is selected
var selected_prov := -1
var selected_unit = null    # the command card's unit (a unit Dictionary of the game)
var selection := []         # every selected unit (box select, Shift-click)
var box := Rect2()          # the selection box being dragged (world)
var marks := []             # where you just sent units: [{x, y, t0}]
var orders: MapOrders
var effects: MapEffects
var layers: MapLayers
var _edge_mid := {}       # "a_b" (both ways) -> the middle of that border, where a road crosses it
const FOG_UNEXPLORED := Color("#10182e", 0.86)
const FOG_DIM := Color("#10182e", 0.28)


# what the road and wall helpers draw on: the map itself, or one of its kept layers while it is redrawn (0.19.8)
var _c: CanvasItem = null


var no_clouds := false   # (0.23.0: the scenario editor draws no drifting clouds)

func _init() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS   # (2026-12-04: the units' full-size art shrinks smoothly, without shimmer)
	_c = self


func set_world(w: Dictionary) -> void:
	_edge_mid.clear()
	for e in w.edges:
		var m := (_v(w.vertices, e.v[0]) + _v(w.vertices, e.v[1])) / 2
		_edge_mid["%d_%d" % [e.a, e.b]] = m
		_edge_mid["%d_%d" % [e.b, e.a]] = m
	world = w
	polys.clear()
	var V: Array = w.vertices
	for p in w.provinces:
		var pts := PackedVector2Array()
		for vi in p.verts:
			pts.append(Vector2(V[vi][0], V[vi][1]))
		polys.append(pts)
	font = ThemeDB.fallback_font
	if layers == null:
		layers = MapLayers.new()
		layers.z_as_relative = true
		add_child(layers)
	layers.setup(self, w, game.G if game else WorldPrep.prep(w))
	queue_redraw()


## The zoom that fits the whole island on screen.
func fit_zoom() -> float:
	var b := bounds()
	var vs := get_viewport_rect().size
	return minf(vs.x / b.size.x, vs.y / b.size.y) * 0.9


func set_game(g: Game) -> void:
	game = g
	set_world(g.world)


func bounds() -> Rect2:
	var r := Rect2(polys[0][0], Vector2.ZERO)
	for pts in polys:
		for v in pts:
			r = r.expand(v)
	return r


## The province under a world position, or -1.
func province_at(at: Vector2) -> int:
	for i in polys.size():
		if Geometry2D.is_point_in_polygon(at, polys[i]):
			return i
	return -1


func _process(_delta: float) -> void:
	if game:
		queue_redraw()
		layers.refresh()
		if not is_same(kept_game, game):
			_setup_kept()
		for k in kept.values():
			k.refresh()
		kept.lairs.modulate.a = 0.6 + sin(game.t * 3) * 0.25   # (the lairs' glow pulses without being redrawn)


func _draw() -> void:
	if world.is_empty():
		return
	var V: Array = world.vertices
	if game:
		# (paved roads and finished walls are in kept layers: _setup_kept)
		# 0.19: a road a Mason of yours is going to pave, faint, border by border
		for u in game.units:
			var plan = u.get("roadPlan")
			if plan == null or u.owner != Game.LOCAL:
				continue
			for i in plan.size() - 1:
				var k2 := Game.link_key(plan[i], plan[i + 1])
				if game.roads.has(k2):
					continue
				var L: Array = game.road_line(k2)
				draw_polyline(PackedVector2Array([L[0], L[1], L[2]]), Color(ROAD_COL, 0.35), 20.0, true)
		# roads and walls being built grow from the Mason's side (web: govtech.js drawLinks)
		for u in game.units:
			var bu = u.get("build")
			if bu == null or not (bu.type in ["road", "wall", "rewall"]) or not (game.explored.has(bu.prov) or game.explored.has(bu.to)):
				continue
			var f := clampf((game.t - bu.t0) / bu.dur, 0.0, 1.0)
			if bu.type == "road":
				var a2: Array = game.G.provs[bu.prov].ic
				var b2: Array = game.G.provs[bu.to].ic
				var m2: Vector2 = _edge_mid.get("%d_%d" % [bu.prov, bu.to], (Vector2(a2[0], a2[1]) + Vector2(b2[0], b2[1])) / 2)
				_stroke_road(PackedVector2Array([Vector2(a2[0], a2[1]), m2, Vector2(b2[0], b2[1])]), f)
			else:
				for e in world.edges:
					if (e.a == bu.prov and e.b == bu.to) or (e.b == bu.prov and e.a == bu.to):
						var wk: String = game.wall_look(int(u.owner))   # (0.39.0: a Swampling's wall grows spiked, not stone)
						_wall_edge(_v(V, e.v[0]), _v(V, e.v[1]), f, wk != "wood", wk, false, game.race(int(u.owner)))
						break
	if selected_prov >= 0 and selected_part == "":
		# the selected province: a marching dashed outline (web: game.js drawGame, S.selProv without a part)
		var P: Dictionary = game.G.provs[selected_prov] if game else {}
		var outline := PackedVector2Array()
		for q in (P.inner if game and not P.inner.is_empty() else polys[selected_prov]):
			outline.append(Vector2(q[0], q[1]))
		outline.append(outline[0])
		var z := get_viewport().get_camera_2d().zoom.x if get_viewport().get_camera_2d() else 1.0
		Pen.stroke_line(self, outline, OL, maxf(7, 4 / z))
		_dashes(outline, maxf(4, 2.4 / z), Color("#ffc93c"), 16.0, 10.0, (game.t if game else 0.0) * 20.0)
	if game:
		for dp in demand_provs:   # 2026-12-06: the provinces chosen in a peace deal, outlined in red (web: war.js outline)
			if dp >= 0 and dp < polys.size():
				var dl := PackedVector2Array()
				for q in polys[dp]:
					dl.append(Vector2(q[0], q[1]))
				dl.append(dl[0])
				var dz := get_viewport().get_camera_2d().zoom.x if get_viewport().get_camera_2d() else 1.0
				Pen.stroke_line(self, dl, OL, maxf(7, 4 / dz))
				_dashes(dl, maxf(4, 2.4 / dz), Color("#ff6b6b"), 16.0, 10.0, 0.0)
		if orders == null:
			orders = MapOrders.new(self)
		orders.draw_sel_provs(game, game.t)
		if selected_prov >= 0 and selected_part != "":
			_part_ring()   # (2026-12-04: drawn before the buildings, so it lies on the ground behind them)
		if not has_meta("no_game"):
			_draw_game()


const HOSTILE := Color("#d8473a")


## The part of the world on the screen, grown by pad.
func view_rect(pad: float) -> Rect2:
	var c := get_viewport().get_camera_2d()
	if c == null:
		return Rect2(-1e9, -1e9, 2e9, 2e9)
	var half := get_viewport_rect().size / c.zoom / 2
	return Rect2(c.get_screen_center_position() - half, half * 2).grow(pad)


## A dashed line along a polyline; the dashes march by `offset`. (web: setLineDash, lineDashOffset)
func _dashes(pts: PackedVector2Array, w: float, col: Color, on: float, off: float, offset: float) -> void:
	var period := on + off
	var pos := fposmod(-offset, period)   # distance along the line where the pattern starts
	var acc := 0.0
	for i in pts.size() - 1:
		var a := pts[i]
		var b := pts[i + 1]
		var L := a.distance_to(b)
		var s := 0.0
		while s < L:
			var ph := fposmod(acc + s + pos, period)
			var step := minf(L - s, (on - ph) if ph < on else (period - ph))
			if ph < on:
				draw_line(a.lerp(b, s / L), a.lerp(b, (s + step) / L), col, w, true)
			s += maxf(step, 0.01)
		acc += L


## The selected building: a pulsing ring round it. web: game.js drawGame (S.selPart)
func _part_ring() -> void:
	var P: Dictionary = game.G.provs[selected_prov]
	var pulse := 1 + sin(game.t * 4) * 0.03
	var x: float = P.ic[0]
	var y: float = P.ic[1]
	var rx := 42.0
	var ry := 22.0
	if selected_part == "settlement":
		var st: int = game.buildings[selected_prov].stage if game.buildings.has(selected_prov) else 0
		rx = 108.0 if st == 2 else 52.0
		ry = 56.0 if st == 2 else 28.0
	else:
		var slot := int(selected_part.split("@")[1])
		for e in game.extras_in(selected_prov):
			if e.slot == slot:
				var o: Array = game.bslot_of(selected_prov, slot)
				x += o[0]
				y += o[1]
	var ring := PackedVector2Array()
	for i in 49:
		var a := TAU * i / 48
		ring.append(Vector2(x + cos(a) * rx * pulse, y + 2 + sin(a) * ry * pulse))
	draw_polyline(ring, OL, 7.0, true)
	draw_polyline(ring, Color("#ffc93c"), 4.0, true)


## The building under a map point: {prov, part} ("settlement" or "<type>@<slot>"), or null.
## web: game.js partAt, buildingAt
func part_at(at: Vector2):
	if game == null:
		return null
	for p in game.extras:
		if not game.visible.has(p):
			continue
		for e in game.extras[p]:
			var c: Array = game.G.provs[p].ic
			var o: Array = game.bslot_of(p, e.slot)
			var x: float = c[0] + o[0]
			var y: float = c[1] + o[1]
			if absf(at.x - x) < 36 and at.y > y - 44 and at.y < y + 20:
				return {"prov": p, "part": "%s@%d" % [e.type, e.slot]}
	for p in game.buildings:
		var b: Dictionary = game.buildings[p]
		if b.owner != Game.LOCAL:
			continue
		var c: Array = game.G.provs[p].ic
		var r := 70.0 if b.stage == 2 else 40.0
		if absf(at.x - c[0]) < r * 1.4 and at.y > c[1] - r * 1.5 and at.y < c[1] + r * 0.75:
			return {"prov": p, "part": "settlement"}
	return null


# --- roads, walls and gates (web: govtech.js strokeRoad, strokePalisade, strokeWall, drawGate) ---

## A road from one province's center over the border's middle to the other's; `f` < 1 while it is being built.
## A road along pts (3 points), drawn to fraction f. tier 1-3: the dirt, gravel or cobbles picture laid along the road
## (2026-12-06: by the road research of the nations at its ends; 0: the plain color). The pictures repeat, so the
## layer drawing them must have texture_repeat on (the roads' kept layer does).
const ROAD_TEX := {1: "road.png", 2: "road_gravel.png", 3: "road_paved.png"}
const ROAD_W := 20.0
const ROAD_TEXEL := 0.6667   # world units a texture pixel, like the ground

func _stroke_road(pts: PackedVector2Array, f: float, tier := 0) -> void:
	var line := PackedVector2Array([pts[0]])
	if f >= 1.0:
		line = pts
	else:
		var L0 := pts[0].distance_to(pts[1])
		var L1 := pts[1].distance_to(pts[2])
		var left := (L0 + L1) * f
		line.append(pts[0].lerp(pts[1], minf(1.0, left / maxf(L0, 0.01))))
		if left > L0:
			line.append(pts[1].lerp(pts[2], minf(1.0, (left - L0) / maxf(L1, 0.01))))
	if line.size() < 2:
		return
	_c.draw_polyline(line, OL, ROAD_W + 6.0, true)
	var sp = Art.get_sprite("ground", "common", ROAD_TEX[tier]) if ROAD_TEX.has(tier) else null
	if sp == null:
		_c.draw_polyline(line, ROAD_COL, ROAD_W, true)
		return
	var T: Texture2D = sp.tex
	var tu := T.get_width() * ROAD_TEXEL    # world units along the road for one repeat of the picture
	var tv := T.get_height() * ROAD_TEXEL   # and across it
	var white := PackedColorArray([Color.WHITE])
	var h := ROAD_W / 2
	var run := 0.0
	for q0 in line:   # round joints and ends first, in the picture's own direction (their seams sit under the strips)
		var disc := MapLayers.ellipse(q0, h, h, 0.0, 12)
		var uv2 := PackedVector2Array()
		for q in disc:
			uv2.append(Vector2(q.x / tu, q.y / tv))
		_c.draw_polygon(disc, white, uv2, T)
	for i in line.size() - 1:
		var p0: Vector2 = line[i]
		var p1: Vector2 = line[i + 1]
		var seg := p0.distance_to(p1)
		if seg < 0.01:
			continue
		var nrm := (p1 - p0).normalized().orthogonal() * h
		var quad := PackedVector2Array([p0 + nrm, p1 + nrm, p1 - nrm, p0 - nrm])
		var u0 := run / tu
		var u1 := (run + seg) / tu
		var v1 := ROAD_W / tv   # (the ruts run along the road)
		_c.draw_polygon(quad, white, PackedVector2Array([Vector2(u0, 0), Vector2(u1, 0), Vector2(u1, v1), Vector2(u0, v1)]), T)
		run += seg


## A road's tier as it is drawn: the best road research among the nations holding its two ends (1 with none).
func _road_tier(k: String) -> int:
	var best := 1
	for p in k.split("_"):
		var o := game.nation_of(int(p))
		if o:
			best = maxi(best, 3 if game.tech_of(o, "roads3") else 2 if game.tech_of(o, "roads2") else 1)
	return best


func _wall_edge(a: Vector2, b: Vector2, f: float, stone: bool, kind := "", cracked := false, race := "") -> void:
	if _px_wall(a, b, f, kind if kind != "" else ("stone" if stone else "wood"), cracked, race):
		return
	if stone:
		_stroke_wall(a, b, f)
	else:
		_stroke_palisade(a, b, f)


## 0.19.7: a wall of pixel-art pieces stepped along the border, back to front: the straight-on pieces along a level
## border, the slanted ones (mirrored for the other slant) along a sloping one; round towers at a stone wall's ends;
## cracked stone and rubble once it is below half health. False when there are no pieces (the shapes are drawn).
## 0.42.7: the holder's race's own pieces when Daniel drew them (walls/wood: Woodling palisade and stone, walls/swamp:
## Swampling palisade and spiked), else the common ones.
func _px_wall(a: Vector2, b: Vector2, f: float, kind: String, cracked: bool, race := "") -> bool:
	var base: String = {"stone": "stone", "spiky": "spiked", "wood": "pal"}.get(kind, "pal")
	var ex := a.lerp(b, f)
	var d := ex - a
	var level := absf(d.y) < absf(d.x) * 0.4
	var flat := level
	var own := race != "" and race != "realm" and Art.get_sprite("walls", race, base + "_front.png") != null
	if kind == "stone" and level and not own:   # (2026-12-04: stone walls are the blocky slanted pieces everywhere, lapping over each other on the level borders)
		level = false
	var piece = Art.get_sprite("walls", race if own else "common", base + ("_front" if level else "_diag") + ".png")
	if piece == null:
		return false
	var flip := (not level) and ((d.x > 0) == (d.y > 0))   # the slanted pieces rise to the right
	var len := d.length()
	var step := (7.0 if own else (10.0 if flat else 15.0)) if kind == "stone" else 12.0   # (0.42.7: the Woodling stone pieces are narrower)
	var n := maxi(1, int(len / step))
	var at := []
	for k in n + 1:
		at.append(a + d * (float(k) / n))
	at.sort_custom(func(p, q): return p.y < q.y)
	var crk = Art.get_sprite("walls", "common", "stone_cracked.png")
	var rub = Art.get_sprite("walls", "common", "rubble.png")
	for k in at.size():
		var x: Vector2 = at[k]
		var sp = piece
		if cracked and (int(x.x * 0.13 + x.y * 0.07) % 3) == 0:
			sp = crk if kind == "stone" and level and crk != null else rub
		var s: float = 1.0 / float(sp.scale)
		_c.draw_set_transform(x, 0.0, Vector2(-s if flip else s, s))
		_c.draw_texture(sp.tex, -Vector2(sp.ax, sp.ay))
	_c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if kind == "stone":   # (0.42.8: the Woodlings' own, the Realmling tower in their stone's colours)
		var tw = Art.get_sprite("walls", race if own and Art.get_sprite("walls", race, "tower.png") != null else "common", "tower.png")
		for x in ([a, b] if f >= 1.0 else [a]):
			Art.draw(_c, tw, x + Vector2(0, 6))
	return true


## 0.19.7: the pixel-art gatehouse (stone) or gate (wood), its pennants in the holder's color. False: no pictures.
func _px_gate(a: Vector2, b: Vector2, col: Color, kind: String, race := "") -> bool:
	var d := b - a
	var level := absf(d.y) < absf(d.x) * 0.4
	var name := ("gate_stone_front" if level else "gate_stone_diag") if kind == "stone" else "gate_wood"
	var folder := race if race != "" and race != "realm" and Art.get_sprite("walls", race, name + ".png") != null else "common"   # (0.42.7: the Woodlings' arch)
	var sp = Art.get_sprite("walls", folder, name + ".png")
	if sp == null:
		return false
	var flip := (not level or kind != "stone") and ((d.x > 0) == (d.y > 0))
	var s: float = 1.0 / float(sp.scale)
	var m := (a + b) / 2 + Vector2(0, 8)
	_c.draw_set_transform(m, 0.0, Vector2(-s if flip else s, s))
	_c.draw_texture(sp.tex, -Vector2(sp.ax, sp.ay))
	var fl = Art.get_sprite("walls", folder, name + "_flag.png")
	if fl != null:
		_c.draw_texture(fl.tex, -Vector2(fl.ax, fl.ay), col)
	_c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	return true


## Sharpened stakes standing along the border (web: strokePalisade)
func _stroke_palisade(a: Vector2, b: Vector2, f: float) -> void:
	var ex := a.lerp(b, f)
	var u := (b - a).normalized()
	var len := a.distance_to(ex)
	_c.draw_line(a + Vector2(0, -6), ex + Vector2(0, -6), OL, 6.0, true)
	_c.draw_line(a + Vector2(0, -6), ex + Vector2(0, -6), Color("#8a5f3a"), 3.0, true)
	var d := 4.0
	while d < len:
		var x := a + u * d
		var h := 20.0 + (int(d / 9) % 3) * 2
		var stake := PackedVector2Array([x + Vector2(-4, 3), x + Vector2(-4, -h), x + Vector2(0, -h - 6), x + Vector2(4, -h), x + Vector2(4, 3)])
		_c.draw_colored_polygon(stake, Color("#b07a45"))
		var ol := stake.duplicate()
		ol.append(stake[0])
		_c.draw_polyline(ol, OL, 2.0, true)
		_c.draw_rect(Rect2(x + Vector2(-3, -h + 1), Vector2(1.6, h)), Color(1, 1, 1, 0.25))
		d += 9.0


## A stone wall with merlons and round towers at its ends (web: strokeWall)
func _stroke_wall(a: Vector2, b: Vector2, f: float) -> void:
	var ex := a.lerp(b, f)
	var u := (b - a).normalized()
	var len := a.distance_to(ex)
	_c.draw_line(a + Vector2(0, 8), ex + Vector2(0, 8), OL, 22.0, true)
	_c.draw_line(a + Vector2(0, 8), ex + Vector2(0, 8), Color("#8f877a"), 16.0, true)
	_c.draw_line(a, ex, OL, 22.0, true)
	_c.draw_line(a, ex, Color("#cfc8ba"), 16.0, true)
	var d := 10.0
	while d < len - 6:
		var x := a + u * d
		_c.draw_rect(Rect2(x + Vector2(-5, -13), Vector2(10, 9)), Color("#e2dccf"))
		_c.draw_rect(Rect2(x + Vector2(-5, -13), Vector2(10, 9)), OL, false, 2.4)
		d += 20.0
	for x in ([a, b] if f >= 1.0 else [a]):
		_filled_ellipse(x + Vector2(0, -4), 13, 11, Color("#d8d2c4"))
		_ellipse(x + Vector2(0, -4), 13, 11, OL, 3.0)
		_filled_ellipse(x + Vector2(0, -9), 9, 5, Color("#ece6da"))
		_ellipse(x + Vector2(0, -9), 9, 5, OL, 2.0)


func _filled_ellipse(c: Vector2, rx: float, ry: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for k in 24:
		var t := TAU * k / 24.0
		pts.append(c + Vector2(cos(t) * rx, sin(t) * ry))
	_c.draw_colored_polygon(pts, col)


## The gatehouse in the middle of a wall: two towers with pennants in the gate holder's color, an arched door
## (web: drawGate)
func _gate(a: Vector2, b: Vector2, col: Color) -> void:
	var m := (a + b) / 2
	var u := (b - a).normalized()
	for sg in [-1.0, 1.0]:
		var x: Vector2 = m + u * 16.0 * sg
		_c.draw_rect(Rect2(x + Vector2(-7, -30), Vector2(14, 32)), Color("#d8d2c4"))
		_c.draw_rect(Rect2(x + Vector2(-7, -30), Vector2(14, 32)), OL, false, 2.6)
		var roof := PackedVector2Array([x + Vector2(-9, -30), x + Vector2(0, -40), x + Vector2(9, -30)])
		_c.draw_colored_polygon(roof, col)
		roof.append(roof[0])
		_c.draw_polyline(roof, OL, 2.6, true)
	var door := PackedVector2Array([m + Vector2(-9, 2), m + Vector2(-9, -14)])
	for k in 9:   # the arch
		var t := k / 8.0
		var p0 := m + Vector2(-9, -14)
		var p1 := m + Vector2(0, -24)
		var p2 := m + Vector2(9, -14)
		door.append(p0.lerp(p1, t).lerp(p1.lerp(p2, t), t))
	door.append(m + Vector2(9, 2))
	_c.draw_colored_polygon(door, Color("#7b5029"))
	var ol := door.duplicate()
	ol.append(door[0])
	_c.draw_polyline(ol, OL, 2.4, true)
	_c.draw_line(m + Vector2(0, 2), m + Vector2(0, -18), Color(0, 0, 0, 0.3), 1.4)


var landmarks: MapLandmarks
var labels: MapLabels


# --- kept layers (0.19.8): what stands still on the map is drawn once and kept, and drawn again only when it
# changes (a road paved, a wall built, hit or taken, a landmark found, a name or plaque changed, the zoom moved a
# step). Each layer asks a cheap key every frame; see MapLayers.Kept ---

var kept := {}       # name -> MapLayers.Kept
var kept_game = null

func _setup_kept() -> void:
	for k in kept.values():
		k.queue_free()
	kept.clear()
	kept_game = game
	if landmarks == null:
		landmarks = MapLandmarks.new(self)
	if labels == null:
		labels = MapLabels.new(self)
	_kept("death", -15, func(): return landmarks.body_key(game), func(): return landmarks.death_items(game))   # (Death Mountain, its volcanoes and the mountains round it)
	_kept("roads", -11, _roads_key, _road_items)
	kept.roads.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED   # (0.19.7: the cobbles tile along the roads)
	kept.roads.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_kept("walls", -10, _walls_key, _wall_items)
	_kept("lairs", -9, func(): return hash([landmarks.lair_provs(game), labels.zoom_step()]), func(): return landmarks.lair_items(game))
	_kept("landmarks", -8, func(): return landmarks.body_key(game), func(): return landmarks.body_items(game))
	_kept("plaques", 1, func(): return labels.plaques_key(game, game.t), func(): return labels.plaques_items(game, game.t))
	_kept("names", 2, func(): return labels.names_key(game), func(): return labels.names_items(game))
	_kept("tags", 3, func(): return hash([landmarks.tag_key(game), labels.zoom_step()]), func(): return landmarks.tag_items(game))


func _kept(name: String, z: int, key: Callable, items: Callable) -> void:
	var K := MapLayers.Kept.new()
	K.name = "kept_" + name
	K.z_index = z
	K.key = key
	K.items = items
	add_child(K)
	kept[name] = K


func _on(ci: CanvasItem, f: Callable) -> void:
	_c = ci
	f.call()
	_c = self


func _roads_key() -> int:
	var k := []
	for r in game.roads:
		k.append([r, _road_tier(r)])
	return hash(k)


func _road_items() -> Array:
	var items := []
	for k in game.roads:
		var ab: PackedStringArray = k.split("_")
		var a: Array = game.G.provs[int(ab[0])].ic
		var b: Array = game.G.provs[int(ab[1])].ic
		var m: Vector2 = _edge_mid.get(k, Vector2.ZERO)
		var pts := PackedVector2Array([Vector2(a[0], a[1]), m, Vector2(b[0], b[1])])
		items.append([m.x, m.y, _on.bind(_stroke_road.bind(pts, 1.0, _road_tier(k)))])
	return items


## What the walls look like: drawn again when one is built or comes down, is hit, cracks, changes hands, comes
## into view, or its kind changes (Spiked Walls). Cheap: the game's own wall tables are hashed whole; only the
## damaged walls are looked at one by one (is their health bar in sight?), and the walls' kinds twice a second.
var _wall_kinds := 0

func _walls_key() -> int:
	if Engine.get_process_frames() % 30 == 0 or _wall_kinds == 0:
		var kinds := []
		for i in game.walls:
			kinds.append(game.wall_type(i))
		_wall_kinds = hash(kinds) + 1
	var k := [game.walls_ver, hash(game.wall_hp), hash(game.wall_crack), hash(game.gate_own), hash(game.occ),
		layers.owners_key, game.explored.size(), _wall_kinds]
	for i in game.wall_hp:   # (damaged: below the full health it was last measured against)
		if game.walls.has(i) and game.wall_max.has(i) and float(game.wall_hp[i]) < float(game.wall_max[i]) - 0.01:
			var e: Dictionary = world.edges[i]
			k.append([i, game.visible.has(e.a) or game.visible.has(e.b)])
	return hash(k)


## A wall's health and its kind's full health, as the game's wall_life works them out, but only read
## (wall_life also writes them into the game, which a view must never do).
func _wall_hp_shown(i: int) -> Vector2:
	var mx: float = Game.WALL_MAX[game.wall_type(i)]
	var was = game.wall_max.get(i)
	var hp = game.wall_hp.get(i)
	if hp == null or was == null:
		hp = mx if hp == null or hp > mx else hp
	elif was != mx:
		hp = hp * mx / was
	return Vector2(hp, mx)


func _wall_items() -> Array:
	var items := []
	var V: Array = world.vertices
	for i in game.walls:
		var e: Dictionary = world.edges[i]
		if not game.explored.has(e.a) and not game.explored.has(e.b):
			continue
		var m := (_v(V, e.v[0]) + _v(V, e.v[1])) / 2
		items.append([m.x, m.y, _on.bind(_wall.bind(i))])
	return items


## A finished wall: the wall, its cracks below half health, its gate in its holder's color, and a health bar over it
## when it is damaged and in sight (web: govtech.js drawLinks, drawWallLife)
func _wall(i: int) -> void:
	var V: Array = world.vertices
	var e: Dictionary = world.edges[i]
	var a := _v(V, e.v[0])
	var b := _v(V, e.v[1])
	var wk := game.wall_type(i)
	var wo = game.wall_owner(i)
	_wall_edge(a, b, 1.0, wk == "stone", wk, game.wall_crack.get(i, false), game.race(int(wo)) if wo != null and int(wo) > 0 else "")
	if game.wall_crack.get(i, false) and Art.get_sprite("walls", "common", "rubble.png") == null:   # cracked below half health
		var n := maxi(3, int(a.distance_to(b) / 45))
		for k in n:
			var c := a.lerp(b, (k + 0.5) / n)
			_c.draw_polyline(PackedVector2Array([c + Vector2(-4, -24), c + Vector2(5, -12), c + Vector2(-5, -2), c + Vector2(7, 10)]), Color("#2b2620"), 4.0)
	var ctl: int = game.gate_ctl(game.link_key(e.a, e.b))
	var gcol := Color(game.player_info(ctl).color) if ctl else Color("#3f72d9")
	if not _px_gate(a, b, gcol, wk, game.race(int(wo)) if wo != null and int(wo) > 0 else ""):
		_gate(a, b, gcol)
	if ctl:   # 0.47.17: whose gate it is: a strip in the nation's two colors under it
		var gm := (a + b) / 2 + Vector2(0, 14)
		_c.draw_rect(Rect2(gm - Vector2(31, 2), Vector2(62, 15)), Color("#1d1a22"))
		_c.draw_rect(Rect2(gm - Vector2(29, 0), Vector2(58, 11)), gcol)
		_c.draw_rect(Rect2(gm + Vector2(-29, 8), Vector2(58, 3)), Color(game.secondary_of(ctl)))
	if game.wall_hp.has(i) and (game.visible.has(e.a) or game.visible.has(e.b)):
		var w := _wall_hp_shown(i)
		if w.x < w.y - 0.01:
			var m := (a + b) / 2 + Vector2(0, -120)
			_c.draw_rect(Rect2(m - Vector2(32, 2), Vector2(64, 13)), Color("#1d1a22"))
			_c.draw_rect(Rect2(m - Vector2(30, 0), Vector2(60, 9)), Color("#5a3d2a"))
			_c.draw_rect(Rect2(m - Vector2(30, 0), Vector2(60 * maxf(0, w.x / w.y), 9)), Color("#e8c33a") if w.x / w.y > 0.5 else Color("#e0503a"))


## A spring that pops a new unit into place: 0 → overshoot → 1 in about a second. web: drawUnitBody / drawArmy
static func _pop(age: float) -> float:
	if age < 0.0:   # (not yet born: the spring would grow without bound)
		return 0.01
	return maxf(0.01, 1 - exp(-age * 7) * cos(age * 15))


func _is_sel(u) -> bool:
	return is_same(u, selected_unit) or selection.any(func(x): return is_same(x, u))


func _draw_game() -> void:
	if landmarks == null:
		landmarks = MapLandmarks.new(self)
	landmarks.draw_live(game, game.t)   # (what stands still is in the kept layers)
	if effects == null:
		effects = MapEffects.new(self)
	effects.draw_under(game, game.t)
	var vr := view_rect(260)   # 0.18: only what's on the screen is drawn (this is redrawn every frame)
	# 2026-12-04: the plot buildings (and those going up) first, so the settlement stands in front of them
	for p in game.extras:
		if not game.explored.has(p):
			continue
		var ic: Array = game.G.provs[p].ic
		if not vr.has_point(Vector2(ic[0], ic[1])):
			continue
		for e in game.extras[p]:
			_building(e.type, e.slot, p, ic, 1.0, e.get("level", 1))
		_retro_bar(p, ic)
	for u in game.units:
		if u.build != null and game.BUILD_DEFS.has(u.build.type) and u.build.get("slot") != null and (u.owner == Game.LOCAL or game.explored.has(u.build.prov)):
			var icb: Array = game.G.provs[u.build.prov].ic
			if vr.has_point(Vector2(icb[0], icb[1])):
				_building(u.build.type, u.build.slot, u.build.prov, icb, (game.t - u.build.t0) / u.build.dur, 1)
	for p in game.buildings:
		if not game.explored.has(p):
			continue   # other nations' settlements stay hidden under the fog
		var b: Dictionary = game.buildings[p]
		var P: Dictionary = game.G.provs[p]
		var at := Vector2(P.ic[0], P.ic[1])
		if not vr.has_point(at):
			continue
		var src: String = str(b.get("ccRace")) if b.get("cc", false) and b.get("ccRace") != null else game.race(b.owner)
		var sname := "%s_%s_v%d" % [STAGE_ART[b.stage], P.terrain, p % 10]
		# 0.19.7: the pixel art has one picture per stage and race, on every terrain
		var sp = Art.race_sprite("settlements", src, STAGE_ART[b.stage] + ".png")
		if sp == null:
			sp = Art.race_sprite("settlements", src, sname + ".png")
		# smoke and flags: the still part, then this moment's frame of the part that moves (tools/export_art.js setanim)
		var base = Art.get_sprite("settlements", src, sname + "_base.png") if sp == null else null
		if base == null and sp == null and src != "realm":
			src = "realm"
			base = Art.get_sprite("settlements", src, sname + "_base.png")
		if base != null:
			var fr := 0 if Settings.calm_map else int(fposmod(Time.get_ticks_msec() / 1000.0 + p * 0.37, BLD_LOOP) / BLD_LOOP * SET_FRAMES)
			var an = Art.get_sprite("settlements", src, "%s_a%02d.png" % [sname, fr])
			if an != null:
				Art.draw(self, base, at)
				Art.draw(self, an, at)
				sp = null
		if sp:
			Art.draw(self, sp, at)
		elif base == null:
			draw_circle(at, 60.0, OL)
		if game.upgrades.has(p):
			var f: float = (game.t - game.upgrades[p].t0) / GameData.c("FORT_UPGRADE").time
			_bar(at + Vector2(0, -150), f, Color("#e8c547"))
	# the village: houses round the buildings and developed settlements, and its townsfolk (web: content.js townItems)
	if town == null:
		town = MapTown.new(self)
	if not is_same(town_game, game):
		town.reset()
		town_game = game
		town.civ_z = _civ_zoom()
	town.sync(game)
	var civs_shown: bool = get_viewport().get_canvas_transform().get_scale().x >= town.civ_z and not Settings.calm_map
	town.step(game, civs_shown)
	town.draw_houses(game, vr)
	if civs_shown:
		town.draw_civs(game, Time.get_ticks_msec() / 1000.0, vr)
	# battles: the melee in the middle of the province (web: game.js drawBattle)
	for b in game.battles:
		if game.visible.has(b.prov):
			effects.draw_battle(game, b, game.t)
	# surveys trace their loop under the units (web: game.js drawSurvey)
	for u in game.units:
		if u.survey != null and (u.owner == Game.LOCAL or game.visible.has(u.prov)):
			orders.draw_survey(game, u.survey, game.t)
	# units, back to front
	var us: Array = game.units.duplicate()
	us.sort_custom(func(a, b): return a.y < b.y)
	for u in us:
		if u.owner != Game.LOCAL and not game.visible.has(u.prov) and not (u.get("bandit", false) and int(u.get("seenAt", -1)) == u.prov and game.explored.has(u.prov) and not u.moving):
			continue   # raiders under the fog stay hidden (0.19.7: a gang you ran into stays in view while it stays put)
		if not vr.has_point(Vector2(u.x, u.y)) and (u.build == null or not vr.has_point(Vector2(game.G.provs[u.build.prov].ic[0], game.G.provs[u.build.prov].ic[1]))):
			continue
		if u.build != null and game.BUILD_DEFS.has(u.build.type) and u.build.get("slot") != null:   # (roads and walls have no plot)
			pass   # (drawn with the plot buildings, behind the settlement)
		elif u.build != null and u.build.type == "outpost":   # 0.47.6: the same roped-off building site as any building
			var ic2: Array = game.G.provs[u.build.prov].ic
			_site(Vector2(ic2[0], ic2[1]), clampf((game.t - u.build.t0) / u.build.dur, 0.0, 1.0), game.race(u.owner))
		if u.kind == "army" and not u.get("monster"):
			_army(u)
			continue
		if u.kind == "army" and u.get("boss") == null and u.get("battle") != null and u.battle.get("ln") is Dictionary and not u.get("retreating", false):
			continue   # (0.47.10: monsters stand in the melee, each its own figure)
		var kind: String = u.kind
		var n := 0
		if kind == "army":
			for k in u.troops:
				if u.troops[k] > 0:
					if n == 0:
						kind = k
					n += u.troops[k]
		var at := Vector2(u.x, u.y - u.get("flyH", 0.0))   # Winged Slippers lift a flying army
		if u.get("flyH", 0.0) > 0:
			draw_circle(Vector2(u.x, u.y + 4), 30.0, Color(0, 0, 0, 0.22))
		# rings at the feet: yours a thin pulsing one in your color, others' in theirs (bandits and monsters red),
		# the selected one glowing (web: game.js drawUnitBody, ownRing; v78.js selRing)
		var t2: float = game.t
		var big := u.get("monster") != null
		var pack := pack_spots(mini(n, 10)) if big and u.get("boss") == null else [Vector2.ZERO]   # (0.47.10: a figure for each monster, up to 10)
		var rrx := (30.0 if big else 16.0) * UK_K
		var rry := (12.0 if big else 6.5) * UK_K
		if pack.size() > 1:
			rrx += pack.map(func(q): return absf(q.x)).max()
			rry += pack.map(func(q): return absf(q.y)).max()
		if u.owner == Game.LOCAL and not _is_sel(u) and not u.get("exiting", false):
			var pulse := 1.0 + sin(t2 * 4 + float(u.id)) * 0.07
			_ellipse(Vector2(u.x, u.y + 1), rrx * pulse, rry * pulse, OL, 3.0)
			_ellipse(Vector2(u.x, u.y + 1), rrx * pulse, rry * pulse, Color(game.player_info(Game.LOCAL).color), 1.6)
		if u.owner != Game.LOCAL:
			var hostile: bool = game.hostile(Game.LOCAL, u.owner)
			var ring: Color = HOSTILE if hostile else Color(game.player_info(u.owner).color)
			_ellipse(Vector2(u.x, u.y + 1), rrx, rry, OL, 4.0)
			_ellipse(Vector2(u.x, u.y + 1), rrx, rry, ring, 2.2)
		if _is_sel(u) and u.get("battle") == null:
			_sel_ring(Vector2(u.x, u.y + 1), rrx + 1 * UK_K, rry + 0.5 * UK_K, t2)
		# workers hop as they walk, and bob as they build or survey
		var working: bool = u.build != null or u.survey != null or u.get("dig") != null
		var walking2: bool = u.moving or u.survey != null
		var ttu: float = t2 * 2.4 if walking2 else t2 * 3.0 if working else t2
		var urc: String = game.race(u.owner)
		# Units v2: a unit with a sprite sheet walks, glides, hammers or casts from it (no hop: the frames move)
		var anim = Art.unit_anim(game, urc, kind) if u.get("monster") == null else null
		if anim != null:
			if anim.glide:   # (the Grand Elemental glides a little above the ground; 2026-12-04: no bobbing)
				at.y -= 2.0
		elif u.get("monster") == null:
			at.y += -absf(sin(t2 * 9)) * 3.0 if walking2 else -absf(sin(t2 * 8)) * 2.0 if working else 0.0
			at.y -= sin((ttu + u.id) * 3.2) * 1.3 * 0.75   # breathing; faster on the move (web: iso.js humanoid bob)
		# a new unit pops up (web: drawUnitBody born); a sneaking Wayfinder is faint; one marching home is faded
		var usc := _pop(game.t - u.born) if u.get("born") != null and game.t - u.born < 1.2 else 1.0
		var ua := 0.55 if u.get("exiting", false) else (0.45 + sin(t2 * 3) * 0.08) if u.get("stealth", false) else 1.0
		if anim != null:
			var work := "hammer" if u.build != null else "cast" if kind == game.MAGE and u.get("cast") != null else ""
			var top_a := Art.draw_unit(self, Art.armored(anim, Art.armor_look(game, kind)), at, _view_th(u, walking2 or working or u.get("cast") != null), walking2, work, t2, float(u.id) * 3.0, usc, ua, Art.in_colors(game, Art.unit_gear(game, kind, anim), int(u.owner)))
			if u.kind == game.MAGE:   # v99: the Mage's mana, just over his hat
				_mana_bar(u, u.x, u.y - top_a - 3.2 * sqrt(UK_K) - 7, 18 * UK_K, UK_K)
				_cast_bar(u, u.x, u.y - top_a - 3.2 * sqrt(UK_K) * 2 - 12, 18 * UK_K, UK_K)
		var sp = null if anim != null else _run_sprite(urc, kind, _dir(u.th), t2 * 2.4 + u.id) if walking2 else null
		if anim == null and sp == null and kind == game.MAGE and u.get("cast") != null:   # web: v78.js castUnitId (staff overhead, the school's lightning)
			sp = Art.get_sprite("units", urc, "mage_a_cast_%s_%s.png" % [_school_of(u.owner), _dir(u.th)])
		if anim == null and sp == null:
			sp = Art.race_sprite("units", urc, Art.unit_file(kind, _dir(u.th)))
		if sp == null and u.get("monster") != null:
			# monsters are drawn facing left or right only (web: art.js monster sprites)
			var side := "d2" if cos(u.th) >= 0 else "d6"
			sp = Art.get_sprite("units", "common", Art.unit_file("monster-" + kind, side))
		if anim == null and sp == null and Art.is_design(game, kind):
			sp = Art.race_sprite("units", urc, Art.unit_file(Art.design_art(game, kind), _dir(u.th)))   # Armory designs without art yet
		if anim != null:
			pass   # (drawn above from its sheet)
		elif sp and u.get("monster") != null:
			# 0.19: monsters have one picture a side, so they move by themselves: a beast on the march heaves and sways
			# (a dragon beats its wings and rises), and breathes when it stands
			var mv: bool = walking2 or u.get("patrolling", false)
			var ph: float = t2 + float(u.id) * 0.7
			var fly: bool = str(kind).contains("dragon") or str(kind).contains("inferno")
			# (2026-12-06: bosses bounce less, the walking ones least: General Sherman is a tree)
			var calm: float = (0.25 if not fly else 0.5) if u.get("boss") != null else 1.0
			var bob := (absf(sin(ph * (5.0 if fly else 7.0))) * (14.0 if fly else 5.0) * calm) if mv else sin(ph * 2.0) * 1.5 * calm
			var sq := sin(ph * (10.0 if fly else 14.0)) * (0.06 if mv else 0.02) * calm
			if fly and mv:
				_ellipse(Vector2(u.x, u.y + 2), 26.0 * (1.0 - bob / 40.0), 9.0 * (1.0 - bob / 40.0), Color(0, 0, 0, 0.18), 6.0)
			if pack.size() > 1:
				for i in pack.size():   # (each a little out of step with the next)
					var ph2 := ph + i * 1.3
					var bob2 := absf(sin(ph2 * 7.0)) * 5.0 if mv else sin(ph2 * 2.0) * 1.5
					var sq2 := sin(ph2 * 14.0) * (0.06 if mv else 0.02)
					Art.draw_xf(self, sp, at + pack[i] - Vector2(0, bob2), Vector2(usc * (1.0 - sq2 * 0.5), usc * (1.0 + sq2)), sin(ph2 * 3.5) * (0.07 if mv else 0.015), ua)
			else:
				Art.draw_xf(self, sp, at - Vector2(0, bob), Vector2(usc * (1.0 - sq * 0.5), usc * (1.0 + sq)), sin(ph * 3.5) * (0.07 if mv else 0.015) * calm, ua)
			if game.troop_count(u) > 0:   # 2026-12-06: a monster's health over its head
				var mtop: float = float(sp.ay) / float(sp.scale) * usc + (bob if pack.size() <= 1 else -pack[0].y)
				_army_health(u, u.x, u.y - mtop - 10 * UK_K, 46 * UK_K, UK_K)
		elif sp:
			Art.draw(self, sp, at, usc, ua)
			if u.kind == game.MAGE:   # v99: the Mage's mana, just over his hat
				var top: float = sp.ay / sp.scale
				_mana_bar(u, u.x, u.y - top - 3.2 * sqrt(UK_K) - 7, 18 * UK_K, UK_K)
				_cast_bar(u, u.x, u.y - top - 3.2 * sqrt(UK_K) * 2 - 12, 18 * UK_K, UK_K)
		else:
			draw_circle(at, 18.0, OL)
		if n > 0 and u.get("monster") == null:   # (a boss is one creature: no number on it)
			_badge(at + Vector2(26, -70), str(n))
		if u.kind == "army" and u.get("monster") != null and game.troop_count(u) > 0:   # 0.19: monsters show their power too
			if u.get("boss") != null:   # 2026-12-06: a boss shows the lairs' red skull instead
				var sk = Art.get_sprite("marks", "common", "lair.png")
				if sk != null:
					Art.draw(self, sk, Vector2(u.x, u.y + rry + 16 * UK_K), 1.4)
				else:
					_army_power(u, Vector2(u.x, u.y + rry + 6 * UK_K))
			else:
				_army_power(u, Vector2(u.x, u.y + rry + 6 * UK_K))
		if u.survey != null:
			_bar(at + Vector2(0, -60), minf(1.0, (game.t - u.survey.t0) / u.survey.dur), Color("#7fc8f0"))
		elif u.get("dig") != null:   # 0.19.7: each dig cycle's progress, to the next roll (every payday)
			_bar(at + Vector2(0, -60), clampf(1.0 - (game.next_tick - game.t) / game.TICK, 0.0, 1.0), Color("#c08a4a"))
		# (0.19: no bar over a building Mason: it hangs over what he builds instead)
		if u.get("fleeing", false) or u.get("doomAt", 0.0):   # running for it (web: content.js drawFleeMark)
			var fp := Vector2(u.x + 12, u.y - 36 + sin(t2 * 10) * 1.5)
			draw_circle(fp, 8, Color("#ff6b5a"))
			draw_arc(fp, 8, 0, TAU, 20, OL, 2.2, true)
			draw_string(font if font else ThemeDB.fallback_font, fp + Vector2(-2, 5), "!", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color.WHITE)
		elif u.scouting != null:   # exploring: a "?" bubble (web: drawUnitBody)
			var bp := Vector2(u.x + 13 * UK_K, u.y - 34 * UK_K + sin(t2 * 4) * 1.5)
			var tail := PackedVector2Array([bp + Vector2(-4, 6), bp + Vector2(-8, 12), bp + Vector2(0, 7.5)])
			draw_colored_polygon(tail, Color.WHITE)
			draw_circle(bp, 8, Color.WHITE)
			draw_arc(bp, 8, 0, TAU, 20, OL, 2.2, true)
			draw_polyline(tail, OL, 2.2, true)
			draw_string(font if font else ThemeDB.fallback_font, bp + Vector2(-3.5, 4.5), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, OL)
		if u.get("dig") != null:   # quests: clods of earth fly from the hole (Godot only)
			for k in 3:
				var ph := fposmod(t2 * 1.6 + k / 3.0, 1.0)
				var dx := (10 + k * 5) * UK_K * (1 if k % 2 == 0 else -1)
				draw_circle(Vector2(u.x + dx * ph, u.y - 4 * UK_K - sin(ph * PI) * 22 * UK_K), 2.6 * UK_K, Color("#7a5232", 1 - ph * 0.6))
		elif working and sin(t2 * 8) > 0.6:   # sparks from the work (web: drawUnitBody)
			for k in 3:
				draw_circle(Vector2(u.x + (12 + k * 3) * UK_K, u.y - (18 + k * 4) * UK_K), 1.8 * UK_K, Color("#fff3a6"))
		if u.get("sieging") != null:   # battering a wall
			_badge(at + Vector2(-30, -70), "⚒")
	if selected_prov >= 0 and selected_part != "":
		if selection.is_empty() and game.owned(selected_prov):   # the selected training building's rally point
			var src := "capital" if selected_part == "settlement" and game.buildings[selected_prov].stage == 2 else selected_part.split("@")[0]
			if src in ["capital", "barracks", "magetower"] or (game.is_sw() and src in ["market", "stable"]):   # (Thug Den, Ogre Cave)
				orders.draw_rally(game, "%s:%d" % [src, selected_prov], game.t)
	effects.draw_over(game, game.t)
	orders.draw_survey_queue(game, game.t)
	orders.draw_scout_marks(game, game.t)
	orders.draw_move_marks()
	orders.draw_box()


# --- armies (web: game.js drawArmy, v78.js armyFigures / drawArmyFlag / drawArmyHealth / drawArmyPower) ---

const UK_K := 1.5   # the web game's unit scale on the map (UKK)


## Up to 10 figures standing for the army's soldiers, shared out between its kinds: infantry in front, then Mages,
## then cavalry. web: v78.js armyFigures
func army_figures(u: Dictionary) -> Array:
	var ks: Array = u.troops.keys().filter(func(k): return u.troops[k] > 0)
	if ks.is_empty():
		return []
	var total := 0
	for k in ks:
		total += u.troops[k]
	var shown := mini(10, total)
	var want := []
	for k in ks:
		var x: float = float(shown) * u.troops[k] / total
		want.append({"k": k, "n": maxi(1, int(floor(x))), "r": fmod(x, 1.0)})
	var sum := 0
	for w in want:
		sum += w.n
	want = JS.stable_sort(want, func(a, b): return b.r - a.r)
	var i := 0
	var guard := 0
	while sum < shown and guard < 100:
		guard += 1
		if want[i].n < u.troops[want[i].k]:
			want[i].n += 1
			sum += 1
		elif want.all(func(w): return w.n >= u.troops[w.k]):
			break
		i = (i + 1) % want.size()
	while sum > shown:
		var big = JS.stable_sort(want.duplicate(), func(a, b): return b.n - a.n)[0]
		if big.n <= 1:
			break
		big.n -= 1
		sum -= 1
	var rank := func(k): return 2 if _is_cav(k) else 1 if k == Game.MAGE else 0
	want = JS.stable_sort(want, func(a, b): return (rank.call(a.k) - rank.call(b.k)) if rank.call(a.k) != rank.call(b.k) else b.n - a.n)
	var out := []
	for w in want:
		for j in w.n:
			out.append(w.k)
	return out


## 0.47.10: where n monsters of a group stand round its spot, back to front (one stands on it).
static func pack_spots(n: int) -> Array:
	if n <= 1:
		return [Vector2.ZERO]
	var per := n if n <= 3 else 4 if n <= 8 else 5
	var rows := ceili(float(n) / per)
	var out := []
	for r in rows:
		var in_row := mini(per, n - r * per)
		for c in in_row:
			out.append(Vector2((c - (in_row - 1) / 2.0 + (0.35 if r % 2 else 0.0)) * 26.0 * UK_K, (r - (rows - 1) / 2.0) * 15.0 * UK_K))
	return out


func _is_cav(k: String) -> bool:
	return game.DSTATS.has(k) and game.DSTATS[k].get("cav", false)


## How big a soldier stands in an army: cavalry a little smaller (0.85), so a squad fits, except the Realmlings'
## Riders since 0.36.0 (Daniel drew them bigger on purpose, to stand out on the map).
func _army_mul(k: String) -> float:
	if not _is_cav(k):
		return 1.0
	return 1.0 if str(game.DSTATS[k].get("race", "realm")) == "realm" else 0.85


func _ellipse(c: Vector2, rx: float, ry: float, col: Color, w: float) -> void:
	var pts := PackedVector2Array()
	for k in 41:
		var a := TAU * k / 40.0
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	_c.draw_polyline(pts, col, w, true)


## 2026-12-06: where the Mage stands in army u's formation (the same layout as _army), or the army's spot.
func mage_spot(u: Dictionary) -> Vector2:
	var at := Vector2(u.x, u.y - u.get("flyH", 0.0))
	if u.kind != "army":
		return Vector2(u.x, u.y)
	var figs := army_figures(u)
	var n := figs.size()
	var i := figs.find(game.MAGE)
	if n == 0 or i < 0:
		return at
	var K := UK_K
	var per := n if n <= 3 else 4 if n <= 8 else 5
	var rows := ceili(float(n) / per)
	var gx := 15.0 * K
	var gy := 10.0 * K
	var r := i / per
	var c := i % per
	var in_row := mini(per, n - r * per)
	return Vector2(at.x + (c - (in_row - 1) / 2.0) * gx + (gx * 0.35 if r % 2 else 0.0), at.y + (rows - 1 - r) * gy - (rows - 1) * gy / 2 + 4 * K)


func _army(u: Dictionary) -> void:
	var K := UK_K
	var t: float = Time.get_ticks_msec() / 1000.0
	if u.get("battle") != null and not u.get("retreating", false):   # in battle: drawn in the melee (web: drawArmy)
		return   # (2026-12-04: no selection ring over the melee)
	var figs := army_figures(u)
	var n := figs.size()
	if n == 0:
		return
	var per := n if n <= 3 else 4 if n <= 8 else 5
	var rows := ceili(float(n) / per)
	var gx := 15.0 * K
	var gy := 10.0 * K
	var half_w := maxf(18.0 * K, (per - 1) * gx / 2 + 14.0 * K)
	var rx := half_w + 8.0 * K
	var ry := maxf(11.0 * K, rx * 0.4)
	var lift: float = u.get("flyH", 0.0)
	var base := Vector2(u.x, u.y - lift)
	if lift > 0:
		draw_circle(Vector2(u.x, u.y + 4), 30.0, Color(0, 0, 0, 0.22))
	var ring_y := base.y + 2
	if u.owner != Game.LOCAL:   # other nations, bandits and monsters: a ring in their color
		_ellipse(Vector2(base.x, ring_y), rx, ry, OL, 5.0)
		_ellipse(Vector2(base.x, ring_y), rx, ry, Color(game.player_info(u.owner).color), 3.0)
	elif not _is_sel(u):   # yours: a thin pulsing ring in your color (web: ownRing)
		var pulse := 1.0 + sin(t * 4 + float(u.id)) * 0.07
		_ellipse(Vector2(base.x, base.y + 1), rx * pulse, ry * pulse, OL, 3.0)
		_ellipse(Vector2(base.x, base.y + 1), rx * pulse, ry * pulse, Color(game.player_info(Game.LOCAL).color), 1.6)
	if _is_sel(u):   # (2026-12-04: a thin gold ring like a selected building's, just round the figures)
		_sel_ring(Vector2(base.x, base.y + 2), rx - 4 * K, ry - 2 * K, t)
	var walking: bool = u.moving or u.get("patrolling", false) or u.get("engage", false)
	var hop := -absf(sin(t * 9)) * 3.0 if walking else 0.0
	var tt := t * 2.4 if walking else t
	# a new army pops up; one that just grew swells a little (web: drawArmy born / grew)
	var sc := 1.0
	var born: float = game.t - u.born if u.get("born") != null else 9.0
	var grow: float = game.t - u.grew if u.get("grew") != null else 9.0
	if born < 1.2:
		sc = _pop(born)
	elif grow < 0.6:
		sc = 1 + sin(grow / 0.6 * PI) * 0.15
	var spots := []
	for i in n:
		var r := i / per
		var c := i % per
		var in_row := mini(per, n - r * per)
		spots.append({"k": figs[i], "i": i, "x": base.x + (c - (in_row - 1) / 2.0) * gx + (gx * 0.35 if r % 2 else 0.0), "y": base.y + (rows - 1 - r) * gy - (rows - 1) * gy / 2 + 4 * K})
	spots.sort_custom(func(a, b): return a.y < b.y)
	var army_th := _view_th(u, walking or u.get("cast") != null)
	for sp_ in spots:
		# Units v2: figures with a sprite sheet walk from it (no hop), each a little out of step with the next
		var bl := Art.bandit_look(u, game.race(u.owner), str(sp_.k))   # (0.42.0: gangs of every race)
		var dk: String = bl[1]
		var anim = Art.unit_anim(game, str(bl[0]), dk) if not dk.begins_with("m-") else null
		if anim != null:
			var casting: bool = sp_.k == game.MAGE and u.get("cast") != null
			var bob_a := -2.0 if anim.glide else 0.0   # (2026-12-04: no bobbing)
			var hit_off := _siege_lunge(u, Vector2(sp_.x, sp_.y), t, sp_.i, K)   # (0.44.0: swinging at the wall)
			var gear := Art.in_colors(game, Art.unit_gear(game, str(bl[2]), anim), int(u.owner))
			if Art.is_ghoul(game, u, int(u.owner), str(sp_.k)):   # (0.47.8: Ghouls: the risen dead's skin)
				gear.mod = Art.GHOUL
				gear.risen = true
			Art.draw_unit(self, Art.armored(anim, Art.armor_look(game, dk)), Vector2(sp_.x, sp_.y + bob_a) + hit_off, army_th, walking,
				"cast" if casting else "", t, float(u.id) * 3.0 + sp_.i * 2.3, _army_mul(dk) * sc, 0.55 if u.get("exiting", false) else 1.0, gear)
			continue
		var sp = _run_sprite(game.race(u.owner), Art.design_art(game, sp_.k), _dir(u.th), tt + u.id + sp_.i * 0.3) if walking else null
		if sp == null and sp_.k == game.MAGE and u.get("cast") != null:
			sp = Art.get_sprite("units", game.race(u.owner), "mage_a_cast_%s_%s.png" % [_school_of(u.owner), _dir(u.th)])
		if sp == null:
			sp = Art.race_sprite("units", game.race(u.owner), Art.unit_file(sp_.k, _dir(u.th)))
		if sp == null and Art.is_design(game, str(sp_.k)):
			sp = Art.race_sprite("units", game.race(u.owner), Art.unit_file(Art.design_art(game, sp_.k), _dir(u.th)))
		if sp == null and str(sp_.k).begins_with("m-"):   # (a monster in an army: its own picture)
			sp = Art.get_sprite("units", "common", Art.unit_file("monster-" + str(sp_.k), "d2" if cos(u.th) >= 0 else "d6"))
		sp = Art.armored(sp, Art.armor_look(game, str(sp_.k)))   # 0.19: chain and plate look like it
		if sp:
			var bob := -sin((tt + u.id + sp_.i * 0.7) * 3.2) * 1.3 * K * 0.5   # each soldier breathes (web: iso.js humanoid bob)
			Art.draw(self, sp, Vector2(sp_.x, sp_.y + hop + bob), _army_mul(str(sp_.k)) * sc, 0.55 if u.get("exiting", false) else 1.0)
		else:
			draw_circle(Vector2(sp_.x, sp_.y), 8.0, OL)
	var top := base.y - (rows - 1) * gy / 2 + 4 * K - (38.0 if figs.any(func(k): return _is_cav(k)) else 33.0) * K
	_army_flag(u, base.x + half_w + 4 * K, base.y + (rows - 1) * gy / 2 + 2, top - 2 * K, t, K)
	_army_health(u, base.x, top - 5 * K, minf(56 * K, half_w * 1.6), K)
	var bar_y := top - 5 * K - 3.2 * sqrt(K) - 4.5
	var bar_step := 3.2 * sqrt(K) + 5.0
	if game.mages_in(u) > 0:   # v99: an army with Mages shows their mana over its health
		_mana_bar(u, base.x, bar_y, minf(56 * K, half_w * 1.6), K)
		bar_y -= bar_step
	if int(u.troops.get(Game.GELEM_ID, 0)) > 0:   # 0.42.0: a Grand Elemental's time left, draining over its 2 minutes
		_mana_bar(u, base.x, bar_y, minf(56 * K, half_w * 1.6), K, game.gelem_left(int(u.owner)) / float(Game.GELEM.life), Color("#56d6e8"))
		bar_y -= bar_step
	if game.mages_in(u) > 0:
		_cast_bar(u, base.x, bar_y - 1.0, minf(56 * K, half_w * 1.6), K)
		if u.get("cast") != null:
			bar_y -= bar_step
	# 0.47.11: what the army is busy with, over its bars: the white flag of a retreat, the wrench and sword of a retrofit
	var sign := "retreat" if u.get("retreating", false) or u.get("retreatHome", false) else "retrofit" if u.get("retro") != null else ""
	if sign != "":
		var tx = Hud.icon("icons/common/cmd_%s.png" % sign)
		if tx != null:
			var w := 21.0 * K
			draw_texture_rect(tx, Rect2(base.x - w / 2, bar_y - w - 2 * K + sin(t * 3.0) * 1.5 * K, w, w), false)
	_army_power(u, Vector2(base.x, base.y + ry + 6 * K))
	if u.survey != null:
		_bar(base + Vector2(0, -60), minf(1.0, (game.t - u.survey.t0) / u.survey.dur), Color("#7fc8f0"))
	if u.get("sieging") != null:
		_badge(Vector2(base.x - half_w - 14, top), "⚒")
		_siege_fx(u, base, K, t)
	if u.get("pillage") != null:   # 0.19.7: pillaging: torches wave, embers and smoke rise, loot flies (like digging)
		_pillage_fx(u, base, half_w, top, t, K)


## 0.44.0: a soldier of an army at a wall lunges at it, each a little out of step with the next.
func _siege_lunge(u: Dictionary, at: Vector2, t: float, i: int, K: float) -> Vector2:
	if u.get("sieging") == null or int(u.sieging) < 0 or int(u.sieging) >= game.world.edges.size():
		return Vector2.ZERO
	var V: Array = game.world.vertices
	var e: Dictionary = game.world.edges[int(u.sieging)]
	var spot := Geometry2D.get_closest_point_to_segment(at, Vector2(V[e.v[0]][0], V[e.v[0]][1]), Vector2(V[e.v[1]][0], V[e.v[1]][1]))
	var swing := pow(maxf(0, sin(t * 3.3 + i * 1.7 + float(u.id))), 6)
	return (spot - at).normalized() * swing * 6 * K


## 0.44.0: an army battering a wall: blows land on the wall in time with the sound, sparks and chips fly.
func _siege_fx(u: Dictionary, base: Vector2, K: float, t: float) -> void:
	var i := int(u.sieging)
	if i < 0 or i >= game.world.edges.size():
		return
	var V: Array = game.world.vertices
	var e: Dictionary = game.world.edges[i]
	var a := Vector2(V[e.v[0]][0], V[e.v[0]][1])
	var b := Vector2(V[e.v[1]][0], V[e.v[1]][1])
	var spot := Geometry2D.get_closest_point_to_segment(base, a, b)
	var dir := (spot - base).normalized()
	for k in 3:   # three blows, out of step, along the wall near the army
		var ph := fposmod(t * 1.1 + k / 3.0 + float(u.id) * 0.21, 1.0)
		var along := (b - a).normalized() * (k - 1) * 22 * K
		var at := spot + along - dir * 6 * K
		if ph < 0.35:
			var f := int(ph / 0.35 * 6)
			if not Art.fx(self, "hit", at, f, 26 * K, Color(1, 1, 1, 1.0 - ph * 2), dir.x < 0):
				draw_circle(at, (6 - ph * 10) * K, Color("#fff3a6", 1.0 - ph * 2))
			for c in 3:   # chips of the wall
				var ang := dir.angle() + PI + (c - 1) * 0.7
				var d := ph / 0.35 * 18 * K
				draw_circle(at + Vector2.from_angle(ang) * d - Vector2(0, sin(ph / 0.35 * PI) * 8 * K), 1.8 * K, Color("#8a7a66", 1.0 - ph * 2.4))
		elif ph < 0.5 and Art.fx_info("slash") != null:
			Art.fx(self, "slash", at - dir * 10 * K, int((ph - 0.35) / 0.15 * 4), 30 * K, Color(1, 1, 1, 0.8), dir.x < 0, dir.angle())


## A pillaging army (0.19.7): embers and smoke rise around it, a sack or plank flies now and then, and a bar fills
## over the minute it takes.
func _pillage_fx(u: Dictionary, base: Vector2, half_w: float, top: float, t: float, K: float) -> void:
	for k in 4:   # embers
		var ph := fposmod(t * 0.9 + k / 4.0 + float(u.id) * 0.13, 1.0)
		var dx := (k - 1.5) * half_w * 0.5 + sin(t * 3 + k) * 4 * K
		var col := Color("#ffb03a").lerp(Color("#e0533f"), ph)
		col.a = 1.0 - ph
		if not Art.fx(self, "fire", Vector2(base.x + dx, base.y - 10 * K - ph * 30 * K), int(t * 10) + k, (12 - ph * 6) * K, Color(1, 1, 1, 1.0 - ph)):
			draw_circle(Vector2(base.x + dx, base.y - 6 * K - ph * 46 * K), (2.4 - ph * 1.2) * K, col)
	for k in 2:   # smoke
		var ph := fposmod(t * 0.5 + k * 0.5, 1.0)
		if Art.fx(self, "smoke", Vector2(base.x + (k * 2 - 1) * half_w * 0.35 + ph * 8 * K, top - ph * 26 * K), int(ph * 6), (18 + ph * 10) * K, Color(1, 1, 1, 0.85)):
			continue
		draw_circle(Vector2(base.x + (k * 2 - 1) * half_w * 0.35 + ph * 8 * K, top - ph * 26 * K), (6 + ph * 10) * K, Color(0.35, 0.33, 0.32, 0.35 * (1 - ph)))
	for k in 2:   # loot thrown about (like the digger's clods)
		var ph := fposmod(t * 1.3 + k / 2.0, 1.0)
		var dx := (14 + k * 6) * K * (1 if k % 2 == 0 else -1)
		var at := Vector2(base.x + dx * ph, base.y - 4 * K - sin(ph * PI) * 26 * K)
		draw_rect(Rect2(at - Vector2(2.5, 2) * K, Vector2(5, 4) * K), Color("#8a5a2b", 1 - ph * 0.6))
	var f := clampf((game.t - float(u.pillage.t0)) / Game.PILLAGE_TIME, 0.0, 1.0)
	_bar(Vector2(base.x, top - 26 * K), f, Color("#e0733f"))


## 2026-12-04: a unit left idle for 5 s looks round: every 10 s it turns to another of the 4 diagonals, picked from
## its id and the time (view only: the rules' facing u.th is untouched). Moving, working or fighting ends it.
var _idle_since := {}
func _view_th(u: Dictionary, busy: bool) -> float:
	var id := int(u.id)
	if busy or u.get("battle") != null:
		_idle_since.erase(id)
		return u.th
	if not _idle_since.has(id):
		_idle_since[id] = game.t
	var idle: float = game.t - _idle_since[id]
	if idle < 5.0:
		return u.th
	var step := int((idle - 5.0) / 10.0)
	var h := absi(hash([id, step])) % 4
	return [PI / 4, -PI / 4, 3 * PI / 4, -3 * PI / 4][h]   # (down-right, down-left, up-right, up-left)


## The selection ring: one thin gold oval, the same for units, armies and buildings (2026-12-04: the pixel ring
## and the glow are gone). web: v78.js selRing
func _sel_ring(c: Vector2, rx: float, ry: float, t: float) -> void:
	var pulse := 1 + sin(t * 4) * 0.03
	_ellipse(c, rx * pulse, ry * pulse, OL, 6.0)
	_ellipse(c, rx * pulse, ry * pulse, Color("#ffc93c"), 3.5)


## A caster's mana as a thin blue bar. web: v98.js manaBar
## 2026-12-06: a casting Mage's progress, a bar like his mana bar (just over it) in his school's color; nothing when
## he isn't casting something that finishes (Harvest and the Forest Spirit go on until stopped).
func _cast_bar(c: Dictionary, x: float, y: float, w: float, K: float) -> void:
	var f := -1.0
	if c.get("cast") != null and is_finite(float(c.cast.dur)) and float(c.cast.dur) > 0:
		f = (game.t - float(c.cast.t0)) / float(c.cast.dur)
	elif c.get("quake"):
		f = (game.t - float(c.quake.t0)) / maxf(0.01, float(c.quake.T))
	if f < 0:
		return
	f = clampf(f, 0.0, 1.0)
	var sc = game.current_school() if c.owner == Game.LOCAL else (game.nations[c.owner].get("school") if game.nations.has(c.owner) else null)
	var S: Dictionary = GameData.c("SCHOOLS")
	var col: Color = Color(S[sc].color) if sc != null and S.has(sc) else Color("#b06cff")
	var h := 3.2 * sqrt(K)
	var outer := StyleBoxFlat.new()
	outer.bg_color = OL
	outer.set_corner_radius_all(int((h + 3) / 2))
	draw_style_box(outer, Rect2(x - w / 2 - 1.5, y - 1.5, w + 3, h + 3))
	var inner := StyleBoxFlat.new()
	inner.bg_color = Color("#2a2433")
	inner.set_corner_radius_all(int(h / 2))
	draw_style_box(inner, Rect2(x - w / 2, y, w, h))
	if f > 0:
		var fill := StyleBoxFlat.new()
		fill.bg_color = col
		fill.set_corner_radius_all(int(h / 2))
		draw_style_box(fill, Rect2(x - w / 2, y, maxf(h, w * f), h))


func _mana_bar(c: Dictionary, x: float, y: float, w: float, K: float, f_over = null, col := Color("#3f7fe8")) -> void:
	var h := 3.2 * sqrt(K)
	var f := clampf(Game.mana_of(c) / maxf(1.0, game.mana_cap(c.owner)), 0, 1) if f_over == null else clampf(float(f_over), 0, 1)
	var outer := StyleBoxFlat.new()
	outer.bg_color = OL
	outer.set_corner_radius_all(int((h + 3) / 2))
	draw_style_box(outer, Rect2(x - w / 2 - 1.5, y - 1.5, w + 3, h + 3))
	var inner := StyleBoxFlat.new()
	inner.bg_color = Color("#26324a")
	inner.set_corner_radius_all(int(h / 2))
	draw_style_box(inner, Rect2(x - w / 2, y, w, h))
	if f > 0:
		var fill := StyleBoxFlat.new()
		fill.bg_color = col
		fill.set_corner_radius_all(int(h / 2))
		draw_style_box(fill, Rect2(x - w / 2, y, maxf(h, w * f), h))
		draw_rect(Rect2(x - w / 2 + h / 2, y + 0.5, maxf(0, w * f - h), h * 0.3), Color(1, 1, 1, 0.35))


## The nation's flag on the army's banner pole, waving (web: v78.js drawArmyFlag)
func _army_flag(u: Dictionary, px: float, y_foot: float, y_top: float, t: float, K: float) -> void:
	var fw := 19.0 * K
	var fh := 13.5 * K
	var top := y_top - fh
	draw_line(Vector2(px, y_foot), Vector2(px, top - 3 * K), OL, 4.5)
	draw_line(Vector2(px, y_foot), Vector2(px, top - 3 * K), Color("#c99a2c"), 2.2)
	draw_circle(Vector2(px, top - 4 * K), 2.6 * K + 1.5, OL)
	draw_circle(Vector2(px, top - 4 * K), 2.6 * K, Color("#f4c44f"))
	var tex = nation_flag(u.owner)
	if tex == null:
		draw_rect(Rect2(px + 1, top, fw, fh), Color(game.player_info(u.owner).color))
		return
	var N := 8
	var tw: float = tex.get_width()
	var th: float = tex.get_height()
	for i in N:
		var f := float(i) / N
		var dy := sin(t * 5 - i * 0.7) * 1.8 * K * f
		draw_texture_rect_region(tex, Rect2(px + 1 + f * fw, top + dy, fw / N + 0.6, fh), Rect2(i * tw / N, 0, tw / N + 1, th))


func nation_flag(o: int):
	return Art.nation_flag(game, o)


## A thin health bar over the army (web: v78.js drawArmyHealth)
func _army_health(u: Dictionary, x: float, y: float, w: float, K: float) -> void:
	var full := 0.0
	for k in u.troops:
		if u.troops[k] > 0:
			full += u.troops[k] * game.hp_of(u, k)
	var cur := maxf(0.0, full - u.get("wounds", 0.0))
	if u.get("sol") is Array:   # (0.44.0: in battle each soldier carries his own wounds)
		cur = 0.0
		for s2 in u.sol:
			cur += maxf(0.0, float(s2.hp))
	var f := clampf(cur / maxf(full, 1.0), 0.0, 1.0)
	var h := 4.2 * sqrt(K)
	draw_rect(Rect2(x - w / 2 - 1.5, y - 1.5, w + 3, h + 3), OL)
	draw_rect(Rect2(x - w / 2, y, w, h), Color("#5a2a26"))
	draw_rect(Rect2(x - w / 2, y, w * f, h), Color("#5cc95c") if f > 0.5 else Color("#e8c547") if f > 0.25 else Color("#e0533f"))


## The army's power under it, in a pill (web: v78.js drawArmyPower, gpc.js powerOf, v96.js fmtPow)
func _army_power(u: Dictionary, at: Vector2) -> void:
	var p := int(round(game.power_of([u]) * 10))
	var txt := "⚔ " + (str(p) if p < 2000 else (str(snappedf(p / 1000.0, 0.1)) if p < 10000 else str(int(round(p / 1000.0)))) + "k")
	var k := maxf(1.0, 0.62 / maxf(0.05, get_viewport_transform().get_scale().x))
	var fs := int(9.5 * k * 1.6)
	var w := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 10 * k
	var h := 13.0 * k * 1.6
	var r := Rect2(at.x - w / 2, at.y - h / 2, w, h)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color("#f3e4c4", 0.92) if u.owner == Game.LOCAL else Color("#fae0dc", 0.92)
	bg.border_color = OL
	bg.set_border_width_all(maxi(1, int(2 * k)))
	bg.set_corner_radius_all(int(h / 2))
	draw_style_box(bg, r)
	draw_string(font, Vector2(r.position.x, at.y + fs * 0.36), txt, HORIZONTAL_ALIGNMENT_CENTER, w, fs, OL)


## The roped-off building site of race brc with its progress bar (whether it has the art).
func _site(at: Vector2, f: float, brc: String) -> bool:
	var site = Art.race_sprite("buildings", brc, "site.png")
	if site != null:
		Art.draw(self, site, at)
		_bar(at + Vector2(0, -38), f, Color("#e8c547"))
	return site != null


## A building on its plot; `f` < 1 while it is being built (the art rises in quarters).
func _building(type: String, slot: int, p: int, ic: Array, f: float, level: int) -> void:
	var o: Array = game.bslot_of(p, slot)
	var at := Vector2(ic[0] + o[0], ic[1] + o[1])
	var brc: String = game.race(game.nation_of(p)) if game.nation_of(p) >= 0 else "realm"
	if type == "pyre":
		brc = "swamp"
	var base := _building_art(type, level, brc)
	var file := base + ".png"
	if f < 1.0:
		file = base + "_rise%d.png" % (25 if f < 0.375 else 50 if f < 0.625 else 75)
		if level <= 1 and _site(at, f, brc):   # (2026-12-03: a roped-off building site while it goes up)
			return
	var sp = null
	if f >= 1.0 and not Settings.calm_map:   # finished: its animation (smoke, flags, wheels, crystals), when it has one
		var fr := int(fposmod(Time.get_ticks_msec() / 1000.0 + p * 0.37, BLD_LOOP) / BLD_LOOP * BLD_FRAMES)
		sp = Art.get_sprite("buildings", brc, "%s_a%02d.png" % [base, fr])
	if sp == null:
		sp = Art.get_sprite("buildings", brc, file)
	if sp == null:
		sp = Art.get_sprite("buildings", "realm", file)
	if sp:
		Art.draw(self, sp, at)
	else:
		draw_rect(Rect2(at - Vector2(30, 30), Vector2(60, 40)), OL)
	if f < 1.0:
		_bar(at + Vector2(0, -70), f, Color("#e8c547"))


# the building animations exported from the web art (tools/export_art.js bldanim): 32 frames over two puffs of smoke
const BLD_FRAMES := 32
const SET_FRAMES := 8
const BLD_LOOP := 2.0 / 0.35
static var _art_names := {}
func _building_art(type: String, level: int, rc := "realm") -> String:
	if game.BUILD_DEFS.has(type) and game.BUILD_DEFS[type].get("levels") is Array:
		return "%s_lv%d" % [type, level]
	var key := rc + type
	if not _art_names.has(key):
		_art_names[key] = type + "_v0"
		for v in ["_v0", "_v1", "_v2", "_v3"]:
			if Art.get_sprite("buildings", rc, type + v + ".png") != null or Art.get_sprite("buildings", rc, type + v + "_a00.png") != null:
				_art_names[key] = type + v
				break
	return _art_names[key]


## A running frame for the figures that run on all fours (the Swampstrider) or gallop (Ogres), else null.
## web: iso.js POSE.running, gait sin(t * 7): 8 frames over one stride (tools/export_art.js unitrun)
const RUN_STRIDE := 2 * PI / 7
func _run_sprite(rc: String, kind: String, dir: String, tt: float):
	if rc != "swamp" or not (kind == "pioneer:B" or kind == "d-sw-ogre"):
		return null
	var f := int(fposmod(tt, RUN_STRIDE) / RUN_STRIDE * 8) % 8
	return Art.get_sprite("units", rc, "%s_run_%s_f%d.png" % [kind.replace(":", "_").replace("-", "_").to_lower(), dir, f])


# web: v78.js schoolOf: the caster's school (arcane when there is none)
func _school_of(o: int) -> String:
	var sc = game.current_school() if o == Game.LOCAL else (game.nations[o].get("school") if game.nations.has(o) else null)
	return str(sc) if sc != null else "arcane"


var town: MapTown
var town_game = null


# web: content.js setupContent civZ: townsfolk show from halfway between the zoom of the capital and its neighbours
# and half of it
func _civ_zoom() -> float:
	var cap: int = game.capital
	if cap < 0:
		return 0.0
	var r := Rect2(Vector2(game.G.provs[cap].ic[0], game.G.provs[cap].ic[1]), Vector2.ZERO)
	for q in game.all_nbr[cap]:
		r = r.expand(Vector2(game.G.provs[q].ic[0], game.G.provs[q].ic[1]))
	var vp := get_viewport_rect().size if is_inside_tree() else Vector2(1600, 900)
	var z := minf(vp.x / maxf(1.0, r.size.x + 400), vp.y / maxf(1.0, r.size.y + 400)) * 0.95
	return (z + z / 2) / 2


## Art direction from a facing angle (web th: 0 = toward the camera, then clockwise in eighths).
static func _dir(th: float) -> String:
	var k := int(round(th / (PI / 4)))
	return "d%d" % (((-k) % 8 + 8) % 8)


## 0.19.7: an army retrofitting at this province's Barracks (or Ogre Cave): a bar over the building as it goes.
func _retro_bar(p: int, ic: Array) -> void:
	var Q: Array = game.queues.get("barracks:%d" % p, [])
	if Q.is_empty() or not Q[0].get("retro", false) or Q[0].get("t0") == null:
		return
	var at_e = null
	for e in game.extras[p]:
		if e.type == "barracks" or (at_e == null and e.type == "stable"):
			at_e = e
	if at_e == null:
		return
	var o: Array = game.bslot_of(p, at_e.slot)
	_bar(Vector2(ic[0] + o[0], ic[1] + o[1]) + Vector2(0, -70), (game.t - float(Q[0].t0)) / maxf(0.01, float(Q[0].dur)), Color("#7fb0ff"))


func _bar(at: Vector2, f: float, col: Color) -> void:
	var w := 90.0
	draw_rect(Rect2(at - Vector2(w / 2 + 3, 3), Vector2(w + 6, 16)), OL)
	draw_rect(Rect2(at - Vector2(w / 2, 0), Vector2(w * clampf(f, 0, 1), 10)), col)


## The unit drawn nearest a world position (within reach), or null.
func unit_at(at: Vector2):
	var best = null
	var bd := 60.0
	for u in game.units:
		var d := at.distance_to(Vector2(u.x, u.y - 20))
		if d < bd:
			bd = d
			best = u
	return best


func _badge(at: Vector2, txt: String) -> void:
	draw_circle(at, 22.0, OL)
	draw_circle(at, 18.0, Color("#faf1dc"))
	draw_string(font, at + Vector2(-20, 9), txt, HORIZONTAL_ALIGNMENT_CENTER, 40, 26, OL)


static func _v(V: Array, i: int) -> Vector2:
	return Vector2(V[i][0], V[i][1])
