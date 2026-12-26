class_name MapLayers
extends Node2D
## The map below the game, in the web game's order (page.html frame / renderCache as assembled):
## sea and waves · shallows and surf · the island's ink edge · blended terrain · border lines · beaches · lakes ·
## province details · stepping stones · nation borders · border bands · rivers · swaying trees · fog;
## and above the game, the drifting clouds. Only draws; never changes the game.

const OL := Color("#1d1a22")
const SEA := Color("#2b7fc4")
const SHALLOW := Color("#55a6dc")
const FOAM := Color("#d8f1ff")
const SAND := Color("#f2dfa2")
const TER := {"grassland": ["#9bd95f", "#76b744"], "forest": ["#4ba557", "#378243"], "desert": ["#f4cd72", "#d9a94c"], "swamp": ["#7b9c86", "#5d7d69"]}
const DEATH_GROUND := ["#3a3a3e", "#26262a"]
## 0.18 terrain variants: golden Drylands, a brighter Meadow, a darker Fae Forest, a paler Bog
const TER_VARIANT := {"drylands": ["#ecc95e", "#d4aa3e"], "meadow": ["#a6df68", "#7fbf4a"], "fae": ["#327d42", "#245f33"], "bog": ["#a3baa8", "#86a08e"]}


## A province's ground colors (its terrain's, or its variant's).
static func ter_of(G: Dictionary, g, i: int) -> Array:
	if g != null and g.uq() != null and int(g.uq().death) == i:   # (2026-12-04: Death Mountain's ash, drawn as darkened sand)
		return DEATH_GROUND
	var v: String = g.variant_of(i) if g != null else ""
	return TER_VARIANT[v] if v != "" else TER[G.provs[i].terrain]
const PADT := 260.0
const BLEND := 70.0
const FOG_COL := Color("#2f3b55")
const FOG_MS := 0.08      # fog mask texels per world unit

## One drawing pass: calls `paint(self)` in _draw. An `animated` one is redrawn 20 times a second while the game runs
## (its waves and swaying trees move with the map's clock, which stops while the game is paused), and whenever the
## camera moves.
class Layer extends Node2D:
	const ANIM_STEP := 0.05
	var paint: Callable
	var animated := false
	var host: MapLayers
	var _drawn_at := -1.0
	var _cam := Transform2D()
	func _draw() -> void:
		if paint.is_valid():
			paint.call(self)
	func _process(_dt: float) -> void:
		if not animated or not is_visible_in_tree():
			return
		var ct := get_canvas_transform()
		var clk: float = host.clock if host != null else 0.0
		if ct != _cam or absf(clk - _drawn_at) >= ANIM_STEP:
			_cam = ct
			_drawn_at = clk
			queue_redraw()

## 0.19.8: a picture drawn once and kept. Every frame `key` (kept cheap) is asked what the picture shows; only when
## that changes are its items ([x, y, Callable(ci)], back to front) asked for and drawn again. The items are shared
## out into chunks by their spot, so the renderer skips the chunks off the screen.
class Kept extends Node2D:
	var key: Callable                # () -> int
	var items: Callable              # () -> Array of [x, y, Callable(ci)]
	var _last = null
	var _chunks := {}
	var redraws := 0                 # (tests count them)

	func refresh() -> void:
		var k = key.call()
		if k == _last:
			return
		_last = k
		redraws += 1
		var groups := {}
		for it in items.call():
			var c := Vector2i(floori(it[0] / CHUNK), floori(it[1] / CHUNK))
			if not groups.has(c):
				groups[c] = []
			groups[c].append(it)
		for c in _chunks.keys():
			if not groups.has(c):
				_chunks[c].queue_free()
				_chunks.erase(c)
		for c in groups:
			var L: Layer = _chunks.get(c)
			if L == null:
				L = Layer.new()
				L.name = "%d_%d" % [c.x, c.y]
				L.texture_repeat = texture_repeat   # (2026-12-06: the roads' pictures repeat along them)
				add_child(L)
				_chunks[c] = L
			var list: Array = groups[c]
			L.paint = func(ci: CanvasItem):
				for it in list:
					it[2].call(ci)
			L.queue_redraw()

	## Drawn again at the next refresh, whatever the key says.
	func invalidate() -> void:
		_last = null


var view: MapView
var w: Dictionary
var G: Dictionary
var D: Dictionary
var polys := []                 # PackedVector2Array per province
var island := []                # outer outlines of the merged land
var surf := []                  # [radius, [PackedVector2Array]] grown island outlines
var coast_segs := []            # [[a, b]] vertex pairs
var terrain_tex: Texture2D
var terrain_at := Rect2()
var river_dry := []   # per river: [first land point, last land point, ends in a lake]
var river_lines := []
var layers := {}
var fog_vp: SubViewport
var fog_sprite: Sprite2D
var fog_key := ""
var terr_key := ""
var river_zk := -999   # (0.19.7: the rivers redraw only when the zoom changes a step: their outline follows it)
var t0 := 0.0


func setup(v: MapView, world: Dictionary, prep: Dictionary) -> void:
	view = v
	w = world
	G = prep
	for c in get_children():
		c.queue_free()
	layers.clear()
	var reopen := []   # (0.44.0: a forest path or tunnel opened before a saved game was loaded keeps its trees or rocks)
	if view.game != null:
		for i in view.game.paths:
			var ei := int(str(i))
			if ei < w.edges.size() and w.edges[ei].open and str(view.game.paths[i]) != "bridge":
				w.edges[ei].open = false
				reopen.append(ei)
	D = MapDecor.build(w, G)
	for i in reopen:
		w.edges[i].open = true
	if view.game != null and not view.game.variant.is_empty():
		MapDecor.add_variants(D, w, G, view.game.variant, view.game.uq_skip())
	var V: Array = w.vertices
	polys.clear()
	coast_segs.clear()
	for p in G.provs:
		var pts := PackedVector2Array()
		for q in p.pts:
			pts.append(Vector2(q[0], q[1]))
		polys.append(pts)
	for p in w.provinces:
		for c in p.coast:
			coast_segs.append(c)
	_build_island()
	river_lines = w.get("rivers", []).map(func(rv): return MapDecor.river_points(w, rv))
	river_dry = []   # (0.44.0: where each river is on land: its ink edge stops at the coast and the lake shore)
	var rvs: Array = w.get("rivers", [])
	for i in rvs.size():
		var pts: PackedVector2Array = river_lines[i]
		var VV: Array = w.vertices
		var a0 := Vector2(VV[rvs[i].verts[0]][0], VV[rvs[i].verts[0]][1])
		var a1 := Vector2(VV[rvs[i].verts[rvs[i].verts.size() - 1]][0], VV[rvs[i].verts[rvs[i].verts.size() - 1]][1])
		var i0 := 0
		var i1 := pts.size() - 1
		var d0 := INF
		var d1 := INF
		for j in pts.size():
			if pts[j].distance_to(a0) < d0:
				d0 = pts[j].distance_to(a0)
				i0 = j
			if pts[j].distance_to(a1) < d1:
				d1 = pts[j].distance_to(a1)
				i1 = j
		river_dry.append([i0, i1 if rvs[i].get("lake") != null else pts.size() - 1, rvs[i].get("lake") != null])
	t0 = Time.get_ticks_msec() / 1000.0
	_add("sea", -20, _paint_sea, true)
	_add("shore", -19, _paint_shore, true)
	_add("land", -18, _paint_land)
	_add("landedge", -18, _paint_landedge)
	_add("beach", -18, _paint_beach)
	_add("lakes", -18, _paint_lakes)
	_add("territory", -17, _paint_territory)
	_add("still", -16, _paint_still)
	_add("rivers", -15, _paint_rivers)   # (0.19.7: still, no highlights to move)
	_add("sway", -14, _paint_sway)
	_chunk_items()
	_build_fog()
	_add("dim", -12, _paint_dim)
	_add("clouds", 5, _paint_clouds, true)
	_pixel_ground()
	_bake_terrain()


func _add(name: String, z: int, paint: Callable, animated := false) -> Layer:
	var L := Layer.new()
	L.name = name
	L.z_index = z
	L.paint = paint
	L.animated = animated
	L.host = self
	add_child(L)
	layers[name] = L
	return L


## The map's animation clock: seconds the game has been running (it stops while the game is paused).
var clock := 0.0

func _process(dt: float) -> void:
	if view == null or view.game == null or not view.game.paused:
		clock += dt
	if sway_mat != null:
		sway_mat.set_shader_parameter("t", clock)
		sway_mat.set_shader_parameter("amp", 0.0 if Settings.calm_map else 0.07)   # Settings: Calm map


func now() -> float:
	return clock


func cam_zoom() -> float:
	var c := get_viewport().get_camera_2d() if is_inside_tree() else null
	return c.zoom.x if c else 0.1


func view_rect(pad: float) -> Rect2:
	var c := get_viewport().get_camera_2d() if is_inside_tree() else null
	if c == null:
		return Rect2(-1e9, -1e9, 2e9, 2e9)
	var size := get_viewport_rect().size / c.zoom
	return Rect2(c.get_screen_center_position() - size / 2, size).grow(pad)


# --- shapes -----------------------------------------------------------------------------------------------------

func _build_island() -> void:
	# the land's outlines are its coasts joined up (lake shores are separate)
	var V: Array = w.vertices
	var segs := coast_segs.map(func(c): return [_v(V, c[0]), _v(V, c[1])])
	island = chains(segs).map(func(ln: PackedVector2Array):
		var q := ln.slice(0, ln.size() - 1) if ln.size() > 2 and ln[0].distance_to(ln[ln.size() - 1]) < 0.01 else ln
		if Geometry2D.is_polygon_clockwise(q):
			q.reverse()
		return q)
	surf.clear()
	for r in [65.0, 33.0, 15.5, 16.75, 18.0, 19.25, 20.5]:
		var grown := []
		for poly in island:
			for q in Geometry2D.offset_polygon(poly, r, Geometry2D.JOIN_ROUND):
				if not Geometry2D.is_polygon_clockwise(q):
					grown.append(q)
		surf.append([r, grown])


static func ellipse(c: Vector2, rx: float, ry: float, a: float, n := 28) -> PackedVector2Array:
	var out := PackedVector2Array()
	var ca := cos(a)
	var sa := sin(a)
	for i in n:
		var u := TAU * i / n
		var x := cos(u) * rx
		var y := sin(u) * ry
		out.append(c + Vector2(x * ca - y * sa, x * sa + y * ca))
	return out


static func closed(p: PackedVector2Array) -> PackedVector2Array:
	var q := p.duplicate()
	q.append(p[0])
	return q


func fill(ci: CanvasItem, poly: PackedVector2Array, col: Color) -> void:
	if poly.size() < 3:
		return
	var tri := Geometry2D.triangulate_polygon(poly)
	if tri.is_empty():
		return
	var cols := PackedColorArray()
	cols.resize(poly.size())
	cols.fill(col)
	RenderingServer.canvas_item_add_triangle_array(ci.get_canvas_item(), tri, poly, cols)


# --- terrain: drawn once into an offscreen image, then blurred (web: assemble_game.py "terrain painted once") ---

func _bake_terrain() -> void:
	var b: Array = D.bounds
	var TS := minf(0.5, 2600.0 / maxf(b[2] - b[0], b[3] - b[1]))
	var tw := int(ceil((b[2] - b[0] + PADT * 2) * TS))
	var th := int(ceil((b[3] - b[1] + PADT * 2) * TS))
	var origin := Vector2(b[0] - PADT, b[1] - PADT)
	terrain_at = Rect2(origin, Vector2(tw / TS, th / TS))
	var vp := SubViewport.new()
	vp.size = Vector2i(tw, th)
	vp.transparent_bg = true
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	vp.disable_3d = true
	var L := Layer.new()
	L.paint = func(ci: CanvasItem):
		for i in polys.size():
			var col := Color(ter_of(G, view.game, i)[0])
			for q in Geometry2D.offset_polygon(polys[i], PADT, Geometry2D.JOIN_ROUND):
				fill(ci, _scaled(q, origin, TS), col)
		for i in polys.size():
			var T: Array = ter_of(G, view.game, i)
			fill(ci, _scaled(polys[i], origin, TS), Color(T[0]))
			var sh := Color(T[1], 0.35)
			for e in D.shade[i]:
				for q in Geometry2D.intersect_polygons(ellipse(Vector2(e.x, e.y), e.rx, e.ry, e.a), polys[i]):
					fill(ci, _scaled(q, origin, TS), sh)
	vp.add_child(L)
	add_child(vp)
	await RenderingServer.frame_post_draw
	if not is_instance_valid(vp):
		return
	var img := vp.get_texture().get_image()
	vp.queue_free()
	# blur: shrink so one texel spans about the blend distance, then grow back smoothly
	var sigma := BLEND * TS
	var small := Vector2i(maxi(2, int(tw / maxf(1.0, sigma * 0.75))), maxi(2, int(th / maxf(1.0, sigma * 0.75))))
	img.resize(small.x, small.y, Image.INTERPOLATE_LANCZOS)
	img.resize(small.x * 8, small.y * 8, Image.INTERPOLATE_CUBIC)
	terrain_tex = ImageTexture.create_from_image(img)
	if layers.land.material is ShaderMaterial:
		layers.land.material.set_shader_parameter("at", Vector4(terrain_at.position.x, terrain_at.position.y, terrain_at.size.x, terrain_at.size.y))
	layers.land.queue_redraw()


# the offscreen pass draws in image pixels (no transform on the triangle arrays)
static func _scaled(q: PackedVector2Array, origin: Vector2, s: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for v in q:
		out.append((v - origin) * s)
	return out


# --- layers ---------------------------------------------------------------------------------------------------

func _paint_sea(ci: CanvasItem) -> void:
	var b: Array = D.bounds
	ci.draw_rect(Rect2(b[0] - 6000, b[1] - 6000, b[2] - b[0] + 12000, b[3] - b[1] + 12000), SEA)
	var t := now()
	var vr := view_rect(60)
	var lw := maxf(3.0, 1.4 / cam_zoom())
	for wv in D.waves:
		if not vr.has_point(Vector2(wv.x, wv.y)):
			continue
		var bob := sin(t * 1.4 + wv.ph) * 5
		var col := Color(220 / 255.0, 242 / 255.0, 1.0, 0.35 + 0.25 * sin(t * 0.9 + wv.ph * 2))
		var r: float = 5 * wv.s
		ci.draw_arc(Vector2(wv.x - r, wv.y + bob), r, PI * 1.15, PI * 1.85, 6, col, lw)
		ci.draw_arc(Vector2(wv.x + r, wv.y + bob), r, PI * 1.15, PI * 1.85, 6, col, lw)


func _paint_shore(ci: CanvasItem) -> void:
	for q in surf[0][1]:
		fill(ci, q, Color(85 / 255.0, 166 / 255.0, 220 / 255.0, 0.55))
	for q in surf[1][1]:
		fill(ci, q, SHALLOW)
	# the surf breathes: 36 ± 5 wide
	var k := clampi(int(round((sin(now() * 1.8) + 1) * 2)), 0, 4)
	for q in surf[2 + k][1]:
		fill(ci, q, FOAM)
	for poly in island:
		ci.draw_polyline(closed(poly), OL, 8.0, true)


func _paint_land(ci: CanvasItem) -> void:
	for i in polys.size():
		var pts: PackedVector2Array = polys[i]
		if terrain_tex:
			var uv := PackedVector2Array()
			for v in pts:
				uv.append((v - terrain_at.position) / terrain_at.size)
			ci.draw_polygon(pts, PackedColorArray([Color.WHITE]), uv, terrain_tex)
		else:
			fill(ci, pts, Color(ter_of(G, view.game, i)[0]))


## The province borders and the beaches, over the land (0.19.7: their own layer, so the land's texture shader
## leaves them alone).
func _paint_landedge(ci: CanvasItem) -> void:
	var V: Array = w.vertices
	# (0.17: the province borders in one call, and the beach as one mesh of round-ended strokes, instead of a call each)
	var el := PackedVector2Array()
	for e in w.edges:
		el.append(_v(V, e.v[0]))
		el.append(_v(V, e.v[1]))
	ci.draw_multiline(el, Color(OL, 0.5), 1.6, true)


## The beaches (0.19.7: their own layer, painted in the beach texture).
func _paint_beach(ci: CanvasItem) -> void:
	var V: Array = w.vertices
	var beach := []
	for c in coast_segs:
		beach.append([_v(V, c[0]), _v(V, c[1])])
	_round_strokes(ci, beach, 24.0, SAND)
	# (the land's thousands of little pictures and its stepping stones are drawn by the chunks: see _chunk_items)


func _crossing(ci: CanvasItem, c: Dictionary) -> void:
	var k := int(round(fposmod(float(c.ang), PI) / (PI / 8))) % 8
	if atlas_at.has("crossing%d.png" % k):   # 0.18: a picture from the atlas (batches with the land's other pictures)
		_sprite(ci, {"x": c.x, "y": c.y, "s": "crossing%d" % k})
		return
	ci.draw_set_transform(Vector2(c.x, c.y), c.ang, Vector2.ONE)
	fill(ci, ellipse(Vector2.ZERO, 10, 15, 0, 16), Color("#d9b77a"))
	ci.draw_polyline(closed(ellipse(Vector2.ZERO, 10, 15, 0, 16)), OL, 1.6, true)
	for dy in [-6.0, 6.0]:
		var e := ellipse(Vector2(dy * 0.3, dy), 3.6, 2.6, 0, 10)
		fill(ci, e, Color("#b08a55"))
		ci.draw_polyline(closed(e), OL, 1.1, true)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Many thick strokes with round ends as one triangle mesh: one draw call however many there are.
static func _round_strokes(ci: CanvasItem, segs: Array, width: float, col: Color) -> void:
	var pts := PackedVector2Array()
	var idx := PackedInt32Array()
	var r := width / 2
	const N := 10
	var caps := {}
	for sg in segs:
		var a: Vector2 = sg[0]
		var b: Vector2 = sg[1]
		var d := b - a
		if d.length() < 0.001:
			continue
		var n := Vector2(-d.y, d.x).normalized() * r
		var i0 := pts.size()
		pts.append_array([a + n, b + n, b - n, a - n])
		idx.append_array([i0, i0 + 1, i0 + 2, i0, i0 + 2, i0 + 3])
		caps[a] = true
		caps[b] = true
	for c in caps:
		var i0 := pts.size()
		pts.append(c)
		for k in N:
			pts.append(c + Vector2(r, 0).rotated(TAU * k / N))
		for k in N:
			idx.append_array([i0, i0 + 1 + k, i0 + 1 + (k + 1) % N])
	if pts.is_empty():
		return
	var cols := PackedColorArray()
	cols.resize(pts.size())
	cols.fill(col)
	RenderingServer.canvas_item_add_triangle_array(ci.get_canvas_item(), idx, pts, cols)


## 0.19.7: the ground textures (assets/art/ground/common/), when there are some: the land in its terrains', the sea,
## shallows, lakes and rivers in water.
func _pixel_ground() -> void:
	var tx := {}
	for n in ["grassland", "forest", "desert", "swamp", "sea", "shallows", "river", "beach"]:
		var sp = Art.get_sprite("ground", "common", n + ".png")
		if sp == null:
			return
		tx[n] = sp.tex
	var m := ShaderMaterial.new()
	m.shader = preload("res://scripts/view/land.gdshader")
	var i := 0
	for n in ["grassland", "forest", "desert", "swamp"]:
		m.set_shader_parameter("t%d" % i, tx[n])
		m.set_shader_parameter("c%d" % i, Color(TER[n][0]))
		i += 1
	m.set_shader_parameter("cdeath", Color(DEATH_GROUND[0]))
	layers.land.material = m
	for pair in [["sea", "sea", SEA], ["shore", "shallows", SHALLOW], ["lakes", "shallows", Color("#6cbbe8")], ["rivers", "river", Color("#45a8e4")], ["beach", "beach", SAND]]:
		var wm := ShaderMaterial.new()
		wm.shader = preload("res://scripts/view/tiled.gdshader")
		wm.set_shader_parameter("tile", tx[pair[1]])
		wm.set_shader_parameter("base", pair[2])
		layers[pair[0]].material = wm


## Polygons that touch, merged into their outlines (a lake's cells into one lake).
static func merge_cells(cells: Array) -> Array:
	var out: Array = cells.duplicate()
	var changed := true
	while changed:
		changed = false
		for i in out.size():
			for j in range(i + 1, out.size()):
				var m := Geometry2D.merge_polygons(Geometry2D.offset_polygon(out[i], 0.5)[0], Geometry2D.offset_polygon(out[j], 0.5)[0])
				if m.size() == 1:
					out[i] = m[0]
					out.remove_at(j)
					changed = true
					break
			if changed:
				break
	return out


func _paint_lakes(ci: CanvasItem) -> void:
	var V: Array = w.vertices
	for l in w.get("lakes", []):
		var cells := []
		for poly in l.polys:
			var pts0 := PackedVector2Array()
			for v in poly:
				pts0.append(_v(V, v))
			cells.append(pts0)
		for pts in merge_cells(cells):   # (0.44.0: one water, no ink line between a lake's cells)
			# a pale rim inside, a band of foam at the shore, deep water in the middle, an ink edge
			fill(ci, pts, FOAM)
			for q in Geometry2D.offset_polygon(pts, -7.0, Geometry2D.JOIN_ROUND):
				fill(ci, q, Color("#6cbbe8"))
			for q in Geometry2D.offset_polygon(pts, -20.0, Geometry2D.JOIN_ROUND):
				fill(ci, q, Color("#3d97d4"))
			ci.draw_polyline(closed(pts), OL, 4.0, true)
	for m in D.lake_marks:
		var col := Color(220 / 255.0, 242 / 255.0, 1.0, 0.7)
		ci.draw_arc(Vector2(m.x - 6, m.y), 6, PI * 1.15, PI * 1.85, 6, col, 2.5)
		ci.draw_arc(Vector2(m.x + 6, m.y), 6, PI * 1.15, PI * 1.85, 6, col, 2.5)


func _paint_still(_ci: CanvasItem) -> void:
	pass   # (drawn by the chunks: see _chunk_items)


## The land's little pictures (rocks, grass, flowers...) and the still trees, split into square chunks of the map, each
## its own canvas item: the renderer skips the chunks off the screen, which saves most of the drawing (0.17: the map
## drew all of them every frame, over 10,000 draw calls on a full island).
const CHUNK := 1024.0
var death_mtns := []   # (2026-12-04: the mountains round Death Mountain, drawn by MapLandmarks with the volcanoes)

func _chunk_items() -> void:
	_build_atlas()
	var land_items: Array = D.items.reduce(func(acc, items): return acc + items, [])
	for c in D.crossings:   # (stepping stones after the land's pictures, as before)
		land_items.append({"x": c.x, "y": c.y, "crossing": c})
	var still: Array = D.still
	var sway: Array = D.sway
	var g = view.game if view != null else null
	if g != null and g.uq() != null and int(g.uq().death) >= 0:   # 2026-12-04: nothing grows or lies on Death Mountain
		var P: Dictionary = G.provs[int(g.uq().death)]
		var poly := PackedVector2Array()
		for q in (P.inner if not P.inner.is_empty() else P.pts):
			poly.append(Vector2(q[0], q[1]))
		var off := func(it) -> bool: return not Geometry2D.is_point_in_polygon(Vector2(it.x, it.y), poly)
		land_items = land_items.filter(func(it): return it.has("crossing") or off.call(it))
		still = still.filter(func(it): return str(it.get("s", "")).begins_with("mtn") or off.call(it))
		sway = sway.filter(off)
		# its border mountains are drawn with the volcanoes (MapLandmarks.death_items), so they can stand in front of
		# the lower ones and behind the upper ones
		var box := Rect2(poly[0], Vector2.ZERO)
		for v in poly:
			box = box.expand(v)
		box = box.grow(70)
		death_mtns = still.filter(func(it): return str(it.get("s", "")).begins_with("mtn") and box.has_point(Vector2(it.x, it.y)))
		still = still.filter(func(it): return not death_mtns.has(it))
	for pair in [["land", land_items], ["still", still], ["sway", sway]]:
		var host: Layer = layers[pair[0]]
		var groups := {}
		for it in pair[1]:
			var k := Vector2i(floori(it.x / CHUNK), floori(it.y / CHUNK))
			if not groups.has(k):
				groups[k] = []
			groups[k].append(it)
		var swaying: bool = pair[0] == "sway"
		for k in groups:
			var L := Layer.new()
			L.name = "%s_%d_%d" % [pair[0], k.x, k.y]
			L.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			if swaying:
				L.material = sway_mat
			var list: Array = groups[k]
			L.paint = func(ci: CanvasItem):
				for it in list:
					if it.has("crossing"):
						_crossing(ci, it.crossing)
					elif swaying:
						_sway_sprite(ci, it)
					else:
						_sprite(ci, it)
			host.add_child(L)


# --- the map's little pictures share one texture (an atlas), so the renderer draws a whole chunk of them at once
# (0.18: each picture was its own texture and its own draw call) ---

static var atlas: ImageTexture
static var atlas_at := {}      # file -> Rect2 (pixels in the atlas)
static var sway_mat: ShaderMaterial
const ATLAS_W := 4096
const ATLAS_PAD := 8

## The swaying trees and grass bend in a shader (each one's phase, anchor and scale ride in its color), so their
## chunks are drawn once and never redrawn (0.18: the whole layer was redrawn 20 times a second).
const SWAY_SHADER := """
shader_type canvas_item;
uniform float t = 0.0;
uniform float amp = 0.07;
uniform float atlas_h = 4096.0;
void vertex() {
	float lever = (COLOR.g - UV.y) * atlas_h / max(COLOR.b * 8.0, 0.001);   // world units above the anchor
	VERTEX.x += sin(t * 1.7 + COLOR.r * 6.2832) * amp * lever;
}
void fragment() {
	COLOR = texture(TEXTURE, UV);
}
"""


static func _build_atlas() -> void:
	if atlas != null:
		return
	var dir := "res://assets/art/map/common/"
	var man: Dictionary = (JSON.parse_string(FileAccess.get_file_as_string(dir + "manifest.json")) as Dictionary).get("images", {})
	var imgs := []
	for f in man:
		var sp = Art.get_sprite("map", "common", f)
		if sp == null:
			continue
		var im: Image = sp.tex.get_image()
		if im == null:
			continue
		if im.is_compressed():
			im.decompress()
		im.convert(Image.FORMAT_RGBA8)
		imgs.append([f, im])
	imgs.sort_custom(func(a, b): return a[1].get_height() > b[1].get_height())
	var x := 0
	var y := 0
	var row_h := 0
	var spots := {}
	for e in imgs:
		var im: Image = e[1]
		if x + im.get_width() + ATLAS_PAD > ATLAS_W:
			x = 0
			y += row_h + ATLAS_PAD
			row_h = 0
		spots[e[0]] = Vector2i(x, y)
		x += im.get_width() + ATLAS_PAD
		row_h = maxi(row_h, im.get_height())
	var h := 1
	while h < y + row_h:
		h *= 2
	var big := Image.create(ATLAS_W, h, false, Image.FORMAT_RGBA8)
	for e in imgs:
		var im: Image = e[1]
		big.blit_rect(im, Rect2i(Vector2i.ZERO, im.get_size()), spots[e[0]])
		atlas_at[e[0]] = Rect2(Vector2(spots[e[0]]), Vector2(im.get_size()))
	big.generate_mipmaps()
	atlas = ImageTexture.create_from_image(big)
	var sh := Shader.new()
	sh.code = SWAY_SHADER
	sway_mat = ShaderMaterial.new()
	sway_mat.shader = sh
	sway_mat.set_shader_parameter("atlas_h", float(h))


func _sprite(ci: CanvasItem, it: Dictionary, rot := 0.0) -> void:
	var sp = Art.get_sprite("map", "common", it.s + ".png")
	if sp == null:
		return
	var s: float = 1.0 / sp.scale
	var at := Vector2(it.x, it.y)
	var reg = atlas_at.get(it.s + ".png") if rot == 0.0 else null
	if reg != null:   # (no transform: consecutive pictures batch into one draw)
		ci.draw_texture_rect_region(atlas, Rect2(at - Vector2(sp.ax, sp.ay) * s, reg.size * s), reg, it.get("m", Color.WHITE))
		return
	if rot == 0.0:
		ci.draw_set_transform(at - Vector2(sp.ax, sp.ay) * s, 0.0, Vector2(s, s))
	else:
		ci.draw_set_transform(at + (-Vector2(sp.ax, sp.ay) * s).rotated(rot), rot, Vector2(s, s))
	ci.draw_texture(sp.tex, Vector2.ZERO, it.get("m", Color.WHITE))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## A swaying picture: its phase, its anchor's height in the atlas and its scale go to the sway shader in its color.
func _sway_sprite(ci: CanvasItem, it: Dictionary) -> void:
	var sp = Art.get_sprite("map", "common", it.s + ".png")
	var reg = atlas_at.get(it.s + ".png")
	if sp == null or reg == null:
		return
	var s: float = 1.0 / sp.scale
	var at := Vector2(it.x, it.y)
	var code := Color(fposmod(float(it.ph), 6.2832) / 6.2832, (reg.position.y + sp.ay) / atlas.get_height(), sp.scale / 8.0, 1.0)
	ci.draw_texture_rect_region(atlas, Rect2(at - Vector2(sp.ax, sp.ay) * s, reg.size * s), reg, code)


func _paint_rivers(ci: CanvasItem) -> void:
	if river_lines.is_empty():
		return
	var ow := maxf(24.0, 18 + 3 / cam_zoom())
	for i in river_lines.size():   # (0.44.0: the ink edge only on land; the water flows on into the sea and the lakes)
		var pts: PackedVector2Array = river_lines[i]
		var dr: Array = river_dry[i] if i < river_dry.size() else [0, pts.size() - 1, false]
		var land := pts.slice(int(dr[0]), int(dr[1]) + 1)
		if land.size() >= 2:
			ci.draw_polyline(land, OL, ow, true)
		if not dr[2]:   # (its source, inland)
			ci.draw_circle(pts[pts.size() - 1], ow / 2, OL)
	for pts in river_lines:
		ci.draw_polyline(pts, Color("#45a8e4"), 17.0, true)
		ci.draw_circle(pts[0], 8.5, Color("#45a8e4"))
		ci.draw_circle(pts[pts.size() - 1], 8.5, Color("#45a8e4"))
	# (0.19.7: the flowing highlights are gone for now; the rivers will be redrawn later)


func _paint_sway(_ci: CanvasItem) -> void:
	pass   # (drawn by the chunks with the sway shader: see _chunk_items)


# --- nation borders (web: game.js buildTerritory / drawTerritory) ---------------------------------------------

func _paint_territory(ci: CanvasItem) -> void:
	for c in ci.get_children():
		c.queue_free()
	if view.game == null:
		return
	var g: Game = view.game
	var V: Array = w.vertices
	var by_owner := {}
	for p in g.buildings:
		var o: int = g.buildings[p].owner
		if not by_owner.has(o):
			by_owner[o] = {"area": [], "segs": []}
		by_owner[o].area.append(polys[p])
	for e in w.edges:
		var oa = g.buildings[e.a].owner if g.buildings.has(e.a) else null
		var ob = g.buildings[e.b].owner if g.buildings.has(e.b) else null
		if oa == ob:
			continue
		for o in [oa, ob]:
			if o != null:
				by_owner[o].segs.append([_v(V, e.v[0]), _v(V, e.v[1])])
	for p in g.buildings:
		for c in w.provinces[p].coast:
			by_owner[g.buildings[p].owner].segs.append([_v(V, c[0]), _v(V, c[1])])
	var px := 1.0 / cam_zoom()
	for o in by_owner:
		var T: Dictionary = by_owner[o]
		var col := Color(g.player_info(o).color)   # (the nations' own colors: ids past 6 aren't in PLAYERS)
		var light := Color(g.player_info(o).light)
		var lines := chains(T.segs)
		# the province shapes clip the bands to the inside of the border
		var mask := Layer.new()
		mask.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
		mask.paint = func(m: CanvasItem):
			for q in T.area:
				fill(m, q, Color.WHITE)
		var S := Layer.new()
		S.paint = func(s: CanvasItem):
			var shade := 0.42 if Settings.view.get("ownerShade", false) else 0.05   # (0.44.2: the owners' colors over their land)
			for q in T.area:
				fill(s, q, Color(col, shade))
			for wa in [[maxf(182, 48 * px), 0.08], [maxf(117, 25 * px), 0.11], [64.0, 0.28], [maxf(18, 9 * px), 1.0]]:
				for ln in lines:
					s.draw_polyline(ln, Color(col, wa[1]), wa[0], true)
			for ln in lines:
				s.draw_polyline(ln, Color(light, 0.9), maxf(4, 2 * px), true)
		mask.add_child(S)
		ci.add_child(mask)
		var E := Layer.new()
		E.paint = func(s: CanvasItem):
			for ln in lines:
				s.draw_polyline(ln, OL, maxf(3.5, 2 * px), true)
		ci.add_child(E)


## Segments joined into continuous lines (web: game.js coastChains)
static func chains(segs: Array) -> Array:
	var at := {}
	var key := func(v: Vector2) -> Vector2i: return Vector2i(roundi(v.x * 16), roundi(v.y * 16))
	for i in segs.size():
		for v in segs[i]:
			var k: Vector2i = key.call(v)
			if not at.has(k):
				at[k] = []
			at[k].append(i)
	var used := []
	used.resize(segs.size())
	used.fill(false)
	var out := []
	for i0 in segs.size():
		if used[i0]:
			continue
		used[i0] = true
		var a: Vector2 = segs[i0][0]
		var b: Vector2 = segs[i0][1]
		var line := PackedVector2Array([a, b])
		# grow forward, then backward
		for dir in 2:
			var v: Vector2 = line[line.size() - 1] if dir == 0 else line[0]
			while true:
				var nxt := -1
				for j in at[key.call(v)]:
					if not used[j]:
						nxt = j
						break
				if nxt < 0:
					break
				used[nxt] = true
				var s2: Array = segs[nxt]
				var wv: Vector2 = s2[1] if key.call(s2[0]) == key.call(v) else s2[0]
				if dir == 0:
					line.append(wv)
				else:
					line.insert(0, wv)
				v = wv
		out.append(line)
	return out


# --- fog (web: game.js renderFog): dark over the unknown, with clouds; explored land and a band of sea along its
# coasts cut out; explored land nobody can see right now dimmed --------------------------------------------------

func _build_fog() -> void:
	var b: Array = D.bounds
	var origin := Vector2(b[0] - 6000, b[1] - 6000)
	var size := Vector2(b[2] - b[0] + 12000, b[3] - b[1] + 12000)
	fog_vp = SubViewport.new()
	fog_vp.size = Vector2i(ceili(size.x * FOG_MS), ceili(size.y * FOG_MS))
	fog_vp.transparent_bg = false
	fog_vp.disable_3d = true
	fog_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	var L := Layer.new()
	L.paint = func(ci: CanvasItem):
		ci.draw_rect(Rect2(Vector2.ZERO, Vector2(fog_vp.size)), Color.BLACK)
		if view.game == null or view.game.reveal_all:   # (Settings → Debug → Reveal, and replays: no fog at all)
			ci.draw_rect(Rect2(Vector2.ZERO, Vector2(fog_vp.size)), Color.WHITE)
			return
		var V: Array = w.vertices
		var segs := []
		for i in view.game.explored:
			for q in Geometry2D.offset_polygon(polys[i], 12.0, Geometry2D.JOIN_ROUND):
				fill(ci, _scaled(q, origin, FOG_MS), Color.WHITE)
			for c in w.provinces[i].coast:
				segs.append([_v(V, c[0]), _v(V, c[1])])
		for ln in chains(segs):
			ci.draw_polyline(_scaled(ln, origin, FOG_MS), Color.WHITE, 280 * FOG_MS)
	fog_vp.add_child(L)
	add_child(fog_vp)
	fog_sprite = Sprite2D.new()
	fog_sprite.centered = false
	fog_sprite.position = origin
	fog_sprite.scale = Vector2.ONE / FOG_MS
	fog_sprite.texture = fog_vp.get_texture()
	fog_sprite.z_index = -13
	fog_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://scripts/view/fog.gdshader")
	mat.set_shader_parameter("origin", origin)
	mat.set_shader_parameter("ms", FOG_MS)
	var cb = Art.get_sprite("fog", "common", "cloud_big.png")   # 0.19.7: pixel-art clouds, when there are some
	var cs = Art.get_sprite("fog", "common", "cloud_small.png")
	if cb != null and cs != null:
		mat.set_shader_parameter("cloud_big", cb.tex)
		mat.set_shader_parameter("cloud_small", cs.tex)
		mat.set_shader_parameter("has_clouds", true)
	fog_sprite.material = mat
	add_child(fog_sprite)


func _paint_dim(ci: CanvasItem) -> void:
	if view.game == null:
		return
	for i in view.game.explored:
		if not view.game.visible.has(i):
			fill(ci, polys[i], Color(16 / 255.0, 24 / 255.0, 46 / 255.0, 0.38))
			ci.draw_polyline(closed(polys[i]), Color(16 / 255.0, 24 / 255.0, 46 / 255.0, 0.35), maxf(3, 2 / cam_zoom()), true)


var owners_key := ""     # who holds each settlement, worked out once a frame (the map's kept layers use it too)

## Called every frame by the map: redraws what depends on the game when it changed.
func refresh() -> void:
	var g: Game = view.game
	if g == null:
		return
	var fk := "%s|%s|%s" % [g.explored.keys(), g.visible.keys(), g.reveal_all]
	if fk != fog_key:
		fog_key = fk
		fog_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
		for c in fog_vp.get_children():
			c.queue_redraw()
		layers.dim.queue_redraw()
	var parts := []
	for p in g.buildings:
		parts.append("%d:%d" % [p, g.buildings[p].owner])
	owners_key = ",".join(parts)
	var tk := "%s|%d|%s" % [owners_key, int(log(cam_zoom()) * 4), Settings.view.get("ownerShade", false)]
	if tk != terr_key:
		terr_key = tk
		layers.territory.queue_redraw()
	var zk := int(log(cam_zoom()) * 4)
	if zk != river_zk:
		river_zk = zk
		layers.rivers.queue_redraw()


# --- clouds (web: page.html frame) ------------------------------------------------------------------------------

func _paint_clouds(ci: CanvasItem) -> void:
	if view.no_clouds:   # (0.23.0: the scenario editor)
		return
	var fit := view.fit_zoom()
	# (0.45.4: on a smaller map, the clouds come at the zoom they would on a full 199-province one, not at its own
	# "whole map" zoom, which is much closer in)
	var n: int = maxi(1, view.world.get("provinces", []).size())
	if n < 199:
		fit *= sqrt(float(n) / 199.0)
	var ca := clampf(0.8 - (cam_zoom() / fit - 1) * 0.45, 0, 0.8)
	if ca <= 0.02:
		return
	var b: Array = D.bounds
	var span: float = b[2] - b[0] + 2400
	var t := now()
	for cl in D.clouds:
		var x: float = b[0] - 1200 + fposmod(cl.x - b[0] + 1200 + t * cl.v * 5, span)
		var y: float = cl.y
		var s: float = cl.s * 5.6
		fill(ci, ellipse(Vector2(x + 14 * s, y + 52 * s), 38 * s, 11 * s, 0), Color(Color("#0d3050"), ca * 0.18))
		var puffs := [[0, 0, 22], [-24, 6, 15], [24, 6, 16], [-10, -10, 15], [12, -12, 17]]
		for pf in puffs:
			ci.draw_circle(Vector2(x + pf[0] * s, y + pf[1] * s), pf[2] * s + 2.5 * s, Color(OL, ca))
		for pf in puffs:
			ci.draw_circle(Vector2(x + pf[0] * s, y + pf[1] * s), pf[2] * s - 2.5 * s, Color(1, 1, 1, ca))


static func _v(V: Array, i: int) -> Vector2:
	return Vector2(V[i][0], V[i][1])
