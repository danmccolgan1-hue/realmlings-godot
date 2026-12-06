class_name MapLandmarks
extends RefCounted
## The landmarks on the map: the three unique provinces (Death Mountain, the Desert Oasis, the Heart of the Forest),
## set pieces, ruins and treasure, dig sites and chests (quests), lost travelers, and the red glow round provinces
## where bandits or monsters have been seen. Only draws.
##
## 0.19.8: what stands still is drawn once. The landmarks are pictures (assets/art/landmarks/common/, baked from the
## drawing in the bake section below by tools/art/bake_code_art.gd); Death Mountain, shaped to its own province,
## and the lair glow are drawn into layers that keep the drawing (MapView's cached layers) and redraw only when one
## appears, changes or goes. Every frame only the small things that move are drawn: smoke, ripples, fireflies,
## glints, the travelers.

const OL := Color("#1d1a22")
const ART_SCALE := 4.0       # picture pixels per world unit (the two big ones: 3)
const CIV_TUNIC := ["#c8473d", "#3f72d9", "#4b9b4f", "#d9b45a", "#8a5aa8", "#e08a3c", "#6d8fa8", "#b3646f"]
const CIV_SKIN := ["#f2c9a0", "#e0ad82", "#c68a5e", "#9c6a45", "#f5d6b8"]

var view: Node2D
var ci: CanvasItem           # what is being drawn on: the map, or one of its kept layers
var game: Game
var pen: Pen
var _uq_box := {}
var _sp_spot := {}
var _folk := {}
var _dm := {}                # Death Mountain's shape, per province


func _init(v: Node2D) -> void:
	view = v
	ci = v
	pen = Pen.new(v)


## Draw on c from now on (a kept layer while it is redrawn; the map again after).
func target(c: CanvasItem) -> void:
	ci = c
	pen.ci = c


static func rgba(r: float, g: float, b: float, a: float) -> Color:
	return Color(r / 255.0, g / 255.0, b / 255.0, a)


func _cam_z() -> float:
	var cam := view.get_viewport().get_camera_2d() if view.is_inside_tree() else null
	return cam.zoom.x if cam else 1.0


func _on_screen(p: int, pad := 500.0) -> bool:
	var ic: Array = game.G.provs[p].ic
	var cam := view.get_viewport().get_camera_2d()
	if cam == null:
		return true
	var half := view.get_viewport_rect().size / cam.zoom / 2 + Vector2(pad, pad)
	return absf(ic[0] - cam.get_screen_center_position().x) < half.x and absf(ic[1] - cam.get_screen_center_position().y) < half.y


func _sprite(file: String, at: Vector2, flip := false, mul := 1.0) -> void:
	var sp = Art.get_sprite("landmarks", "common", file)
	if sp == null:
		return
	if flip:
		Art.draw_xf(ci, sp, at, Vector2(-mul, mul))
	else:
		Art.draw(ci, sp, at, mul)


## Where the Oasis or the Heart stands (its picture's anchor) and its size; as before 2026-12-06 without RULES19.
func _uq_at(p: int) -> Vector2:
	var c: Array = game.G.provs[p].ic
	var r = game.uq_rect(p) if Game.RULES19 else null
	if r == null:
		return Vector2(c[0], c[1] - (70.0 if game.uq_kind(p) == "oasis" else 60.0))
	return Vector2(c[0], c[1]) + r.anchor


func _uq_mul(p: int) -> float:
	var r = game.uq_rect(p) if Game.RULES19 else null
	return 1.0 if r == null else float(r.mul)


# --- what stands still: drawn once into a kept layer (web: game.js drawGame, the depth-sorted items) ---

## What the still layer shows, as a number: it is redrawn when this changes. Cheap enough for every frame.
func body_key(g: Game) -> int:
	game = g
	var k := []
	var U = game.uq()
	if U != null:
		k.append([game.explored.has(U.death), game.explored.has(U.oasis), game.explored.has(U.heart)])
	for p in game.setpieces:
		if game.explored.has(p) and game.sp_known(p):
			k.append(p)
	for p in game.finds:
		var f: Dictionary = game.finds[p]
		if game.explored.has(p) and (f.id == "ruins" or f.get("done", false)):
			k.append([p, f.get("done", false)])
	if game.quests_on:
		for p in game.digs:
			if Quests.dig_seen(game, p):
				k.append([p, game.digs[p].get("star", false)])
		for p in game.chests:
			if Quests.chest_seen(game, p):
				k.append([-p - 1, Quests.chest_spot(game, p)])
	return hash(k)


## The still landmarks, back to front: [x, y, Callable(ci)] each.
func body_items(g: Game) -> Array:
	game = g
	var items := []
	var U = game.uq()
	if U != null:
		# (Death Mountain itself: death_items, its own layer with the mountains round it)
		for kk in [["oasis", "oasis.png"], ["heart", "heart.png"]]:   # (2026-12-06: above the middle: Game.uq_rect)
			var up: int = int(U.get(kk[0], -1))
			if up >= 0 and game.explored.has(up):
				var at := _uq_at(up)
				items.append([at.x, at.y, _paint_on.bind(_sprite.bind(kk[1], at, false, _uq_mul(up)))])
	for p in game.setpieces:
		if game.explored.has(p) and game.sp_known(p):
			var c: Array = game.G.provs[p].ic
			var o: Array = sp_spot(p)
			items.append([c[0] + o[0], c[1] + o[1], _paint_on.bind(_sprite.bind("sp_%s.png" % game.setpieces[p], Vector2(c[0] + o[0], c[1] + o[1])))])
	for p in game.finds:
		var f: Dictionary = game.finds[p]
		if not (game.explored.has(p) and (f.id == "ruins" or f.get("done", false))):
			continue   # the ruins can be seen from afar; treasure only once found (web: v78.js findKnown)
		var c: Array = game.G.provs[p].ic
		var o: Array = find_spot(p)
		var file := "ruins.png" if f.id == "ruins" else "treasure.png"
		items.append([c[0] + o[0], c[1] + o[1], _paint_on.bind(_sprite.bind(file, Vector2(c[0] + o[0], c[1] + o[1])))])
	if game.quests_on:   # dig sites: a red X (uncovered by a survey), a silver X (a Fallen Star) (Godot only)
		for p in game.digs:
			if Quests.dig_seen(game, p):
				var c: Array = game.G.provs[p].ic
				var file := "dig_star.png" if game.digs[p].get("star", false) else "dig.png"
				items.append([c[0] + 44, c[1] + 20, _paint_on.bind(_sprite.bind(file, Vector2(c[0] + 44, c[1] + 20)))])
		for p in game.chests:   # relics left on the ground: a chest with a gold lock (Godot only)
			if Quests.chest_seen(game, p):
				var cs := Quests.chest_spot(game, p)   # (2026-12-06: where its carrier fell)
				items.append([cs.x, cs.y, _paint_on.bind(_sprite.bind("chest.png", cs))])
	items.sort_custom(func(a, b): return a[1] < b[1])
	return items


func _paint_on(c: CanvasItem, f: Callable) -> void:
	target(c)
	pen.xf = Transform2D.IDENTITY
	f.call()
	pen.xf = Transform2D.IDENTITY
	target(view)


# --- what moves: drawn every frame, over the still layer (only what is on the screen) ---

func draw_live(g: Game, t: float) -> void:
	game = g
	target(view)
	pen.xf = Transform2D.IDENTITY
	var U = game.uq()
	if U != null:
		if U.death >= 0 and game.explored.has(U.death) and _on_screen(U.death, 900):
			_death_live(U.death, t)
		if U.oasis >= 0 and game.explored.has(U.oasis) and _on_screen(U.oasis):
			var oa := _uq_at(U.oasis)
			var om := _uq_mul(U.oasis)
			var ow := oa + Vector2(20, 6) * om   # (the pool, from where the picture stands)
			for i in 4:   # ripples spreading on the water
				var ph := fposmod(t * 0.4 + i / 4.0, 1.0)
				if Art.fx(ci, "ripple", ow, int(ph * 4), (40 + ph * 120) * om, Color(1, 1, 1, 1 - ph)):
					continue
				pen.begin().ellipse(ow.x, ow.y, (20 + ph * 60) * om, (8 + ph * 22) * om, 0.3, 2.6).stroke(2.5, rgba(220, 245, 255, 0.8 * (1 - ph)))
		if U.heart >= 0 and game.explored.has(U.heart) and _on_screen(U.heart):
			var ha := _uq_at(U.heart)
			var hm := _uq_mul(U.heart)
			var hc := ha + Vector2(0, -60) * hm   # (the tree's crown, from where the picture stands)
			for i in 10:   # fireflies
				var a := t * 0.6 + i * 0.63
				var fp := hc + Vector2(cos(a) * (60 + i * 8), sin(a * 1.3) * 60) * hm
				if Art.fx(ci, "firefly", fp, int(t * 6 + i), 10):
					continue
				ci.draw_circle(fp, 3, rgba(230, 255, 150, 0.5 + 0.5 * sin(t * 4 + i)))
	for p in game.setpieces:
		if game.setpieces[p] == "rift" and game.explored.has(p) and game.sp_known(p) and _on_screen(p):
			var c: Array = game.G.provs[p].ic
			var o: Array = sp_spot(p)
			for kk in 4:   # stones floating round the closed rift
				var a := t * 0.8 + kk * PI / 2
				var sx: float = c[0] + o[0] + cos(a) * 26
				var sy: float = c[1] + o[1] - 34 + sin(a) * 9 - 4 * sin(t * 1.5 + kk)
				pen.begin().move(sx - 5, sy).line(sx, sy - 5).line(sx + 5, sy).line(sx, sy + 4).close().fink(Color("#8a8f9b"), 1.6)
	for p in game.finds:
		var f: Dictionary = game.finds[p]
		if not (game.explored.has(p) and (f.id == "ruins" or f.get("done", false))) or not _on_screen(p):
			continue
		var c: Array = game.G.provs[p].ic
		var o: Array = find_spot(p)
		var x: float = c[0] + o[0]
		var y: float = c[1] + o[1]
		if f.id == "ruins":
			if not f.get("done", false):   # a light in the doorway until the ruins are explored
				pen.begin().ellipse(x, y - 35, 6.25, 8.75).fill(rgba(255, 226, 122, 0.4 + 0.25 * sin(t * 2)))
		else:
			for kk in 3:   # the coins glint
				var ph := fposmod(t * 1.3 + kk * 0.37, 1.0)
				var sx: float = x + [-6, 8, 24][kk]
				var sy: float = y + [-28, -26, -4][kk]
				var sz := sin(ph * PI) * 5
				if sz >= 0.5:
					pen.begin().move(sx - sz, sy).line(sx + sz, sy).move(sx, sy - sz).line(sx, sy + sz).stroke(1.6, Color.WHITE)
	if game.quests_on:
		for p in game.digs:
			if game.digs[p].get("star", false) and Quests.dig_seen(game, p) and _on_screen(p):
				var c: Array = game.G.provs[p].ic
				var k := sin(fposmod(t * 0.9, 1.0) * PI) * 7   # a Fallen Star glints
				var x: float = c[0] + 44
				var y: float = c[1] + 6
				pen.begin().move(x - k, y).line(x + k, y).move(x, y - k).line(x, y + k).stroke(1.8, Color.WHITE)
		for p in game.chests:
			if Quests.chest_seen(game, p) and _on_screen(p):
				var ph := fposmod(t * 0.7, 1.0)
				if ph < 0.25:   # the gold lock glints now and then
					var cs := Quests.chest_spot(game, p)
					var sz := sin(ph / 0.25 * PI) * 5
					var x: float = cs.x + 5
					var y: float = cs.y - 24
					pen.begin().move(x - sz, y).line(x + sz, y).move(x, y - sz).line(x, y + sz).stroke(1.6, Color.WHITE)
	var trav := []
	for B in game.travelers:
		if game.visible.has(B.prov) and _on_screen(B.prov):
			trav.append(B)
	trav.sort_custom(func(a, b): return a.y < b.y)
	for B in trav:
		draw_travelers(B, t, B.tx != null)
	pen.xf = Transform2D.IDENTITY


## Over the units: the set pieces' little "+N" research tags, in a kept layer. web: content.js drawSetpieces
func tag_key(g: Game) -> int:
	game = g
	var k := []
	for p in game.setpieces:
		if game.explored.has(p) and game.sp_known(p):
			k.append([p, _tag_live(p), game.surveyed.has(p)])
	return hash(k)


func tag_items(g: Game) -> Array:
	game = g
	var items := []
	for p in game.setpieces:
		if game.explored.has(p) and game.sp_known(p):
			var P: Dictionary = game.G.provs[p]
			items.append([P.ic[0], P.ic[1] + 130, _paint_on.bind(_sp_tag.bind(p))])
	return items


func _tag_live(p: int) -> bool:
	return game.owned(p) and not game.occ.has(p) and game.setpiece_on(game.setpieces[p])


func _sp_tag(p: int) -> void:
	var k := maxf(1.0, 0.62 / _cam_z())
	var font := ThemeDB.fallback_font
	var D: Dictionary = game.SETPIECES[game.setpieces[p]]
	var P: Dictionary = game.G.provs[p]
	var live := _tag_live(p)
	var w := 52 * k
	var h := 26 * k
	var x: float = P.ic[0] - w / 2
	var y: float = P.ic[1] + (150 if game.surveyed.has(p) else 118)
	var a := 1.0 if live else 0.8
	var box := StyleBoxFlat.new()
	box.bg_color = Color(rgba(243, 228, 196, 0.96) if live else rgba(222, 224, 228, 0.94), (0.96 if live else 0.94) * a)
	box.set_corner_radius_all(int(h / 2))
	box.set_border_width_all(int(round(2.6 * k)))
	box.border_color = Color(OL, a)
	box.anti_aliasing = true
	ci.draw_style_box(box, Rect2(x, y, w, h))
	var tc: Color = {"gov": Color("#e8c547"), "mil": Color("#d8473a"), "mag": Color("#8a5aff")}.get(D.tree, Color("#aaa"))
	if not live:
		tc = Color("#9aa0aa")
	var pic := UiSkin.glyph(("rp_%s" if live else "rp_%s_off") % D.tree)   # 2026-12-06: the research bar's own banner
	if pic == null and not live:
		pic = UiSkin.glyph("rp_%s" % D.tree)
	if pic != null:
		var side := 22.0 * k
		ci.draw_texture_rect(pic, Rect2(x + 15.5 * k - side / 2, y + h / 2 - side / 2, side, side), false, Color.WHITE if live else Color(0.6, 0.6, 0.65, 0.8))
	else:
		ci.draw_circle(Vector2(x + 15.5 * k, y + h / 2), 7.5 * k, OL)
		ci.draw_circle(Vector2(x + 15.5 * k, y + h / 2), 5.8 * k, tc)
	ci.draw_string(font, Vector2(x + 27 * k, y + h / 2 + 5.5 * k), "+" + str(D.pts), HORIZONTAL_ALIGNMENT_LEFT, -1, int(15 * k), OL if live else Color("#6d7280"))


# --- lairs (web: v78.js drawLairGlow): a kept layer; the map pulses it by fading the whole layer ---

func lair_provs(g: Game) -> Array:
	var out := []
	for v in g.units:
		if v.get("bandit", false) and v.get("seen", false) and not out.has(v.prov) and g.explored.has(v.prov) and g.troop_count(v) > 0:
			out.append(v.prov)
	out.sort()
	return out


func lair_items(g: Game) -> Array:
	game = g
	var z := _cam_z()
	var items := []
	for p in lair_provs(g):
		var c: Array = g.G.provs[p].ic
		items.append([c[0], c[1], _paint_on.bind(_lair.bind(p, z))])
	return items


func _lair(p: int, z: float) -> void:
	var P: Dictionary = game.G.provs[p]
	var pts := PackedVector2Array()
	for q in (P.inner if not P.inner.is_empty() else P.pts):
		pts.append(Vector2(q[0], q[1]))
	pts.append(pts[0])
	ci.draw_polyline(pts, Color("#a0103a", 0.18), maxf(70, 30 / z), true)
	ci.draw_polyline(pts, Color("#a0103a", 0.35), maxf(30, 14 / z), true)
	Pen.stroke_line(ci, pts, OL, maxf(9, 5 / z))
	var sk = Art.get_sprite("marks", "common", "lair.png")   # 0.19.7: a red skull over the lair
	if sk != null:
		Art.draw(ci, sk, Vector2(P.ic[0], P.ic[1] - 90), maxf(1.6, 0.9 / z))


# --- the unique provinces (web: v95.js uqBox, drawDeathMountain, drawOasis, drawHeart) ---

func uq_box(p: int) -> Dictionary:
	if _uq_box.has(p) and _uq_box[p].seed == game.world.seed:
		return _uq_box[p]
	var P: Dictionary = game.G.provs[p]
	var src: Array = P.inner if not P.inner.is_empty() else P.pts
	var pts := []
	var x0 := INF
	var y0 := INF
	var x1 := -INF
	var y1 := -INF
	for q in src:
		pts.append(Vector2(q[0], q[1]))
		x0 = minf(x0, q[0]); y0 = minf(y0, q[1]); x1 = maxf(x1, q[0]); y1 = maxf(y1, q[1])
	_uq_box[p] = {"seed": game.world.seed, "x0": x0, "y0": y0, "x1": x1, "y1": y1, "pts": pts}
	return _uq_box[p]


## Death Mountain's shape, from its province (the massif sits on the province's own lower borders).
func _death_shape(p: int) -> Dictionary:
	if _dm.has(p) and _dm[p].seed == game.world.seed:
		return _dm[p]
	var B := uq_box(p)
	var w: float = B.x1 - B.x0
	var h: float = B.y1 - B.y0
	var H := maxf(w, h) * 0.85
	var pts: Array = B.pts
	var n := pts.size()
	var iL := 0
	var iR := 0
	for i in n:
		if pts[i].x < pts[iL].x: iL = i
		if pts[i].x > pts[iR].x: iR = i
	var chain := func(from: int, to: int, step: int) -> Array:
		var out := []
		var i := from
		while true:
			out.append(pts[i])
			if i == to:
				break
			i = (i + step + n) % n
		return out
	var a1: Array = chain.call(iR, iL, 1)
	var a2: Array = chain.call(iR, iL, -1)
	var avg := func(c: Array) -> float:
		var s := 0.0
		for q in c:
			s += q.y
		return s / c.size()
	var foot: Array = a1 if avg.call(a1) > avg.call(a2) else a2
	var by := -INF
	for q in foot:
		by = maxf(by, q.y)
	var D := {"seed": game.world.seed, "w": w, "H": H, "cx": (B.x0 + B.x1) / 2, "xL": pts[iL].x, "yL": pts[iL].y, "xR": pts[iR].x, "yR": pts[iR].y, "by": by}
	var prof := [[0.06, 0.18], [0.12, 0.26], [0.18, 0.48], [0.24, 0.66], [0.28, 0.62], [0.33, 0.7], [0.38, 0.6], [0.44, 0.82], [0.5, 1], [0.55, 0.9], [0.6, 0.84], [0.66, 0.68], [0.72, 0.76], [0.76, 0.72], [0.82, 0.52], [0.88, 0.36], [0.94, 0.2]]
	var outline := PackedVector2Array()
	for q in foot:
		outline.append(q)
	for fk in prof:
		outline.append(_dm_at(D, fk[0], fk[1]))
	D.outline = outline
	D.top = _dm_at(D, 0.5, 1)
	_dm[p] = D
	return D


func _dm_at(D: Dictionary, f: float, kk: float) -> Vector2:
	return Vector2(D.xL + (D.xR - D.xL) * f, D.yL + (D.yR - D.yL) * f - D.H * kk)


## The mountain itself, its strata and its lava (drawn once; the lava at its middle glow).
func _death_body(p: int) -> void:
	var D := _death_shape(p)
	if _death_px(D, uq_box(p)):
		return
	var outline: PackedVector2Array = D.outline
	var X := func(f: float) -> float: return D.xL + (D.xR - D.xL) * f
	var by: float = D.by
	var H: float = D.H
	var w: float = D.w
	pen.begin().poly(outline).fill(Color("#211d22")).stroke(8, OL)
	# lit faces on the left of each summit, deep shadow on the right
	for s in [[0.24, 0.66], [0.5, 1.0], [0.72, 0.76]]:
		var tp := _dm_at(D, s[0], s[1])
		pen.begin().move(tp.x, tp.y).line(X.call(s[0] - 0.24), by + 20).line(X.call(s[0] - 0.03), by + 20).close().fill_in(outline, rgba(150, 140, 165, 0.2))
		pen.begin().move(tp.x, tp.y).line(X.call(s[0] + 0.03), by + 20).line(X.call(s[0] + 0.26), by + 20).close().fill_in(outline, Color(0, 0, 0, 0.3))
		pen.begin().move(tp.x, tp.y).line(X.call(s[0] + 0.01), by + 20).stroke_in(outline, 2.5, Color(0, 0, 0, 0.5))
	# strata
	for kk in range(1, 7):
		var y := by - H * kk * 0.14
		pen.begin().move(D.xL - 20, y + sin(kk) * 10).quad(D.cx, y - 18, D.xR + 20, y + cos(kk) * 10, 16).stroke_in(outline, 3, rgba(90, 80, 100, 0.35))
	# glowing lava running down from the summit
	var top: Vector2 = D.top
	for dk in [[-0.06, 0], [0.04, 1], [0.12, 2], [-0.14, 3], [0.2, 4]]:
		var x: float = top.x + dk[0] * w * 0.1
		var y: float = top.y + H * (0.08 + dk[1] * 0.04)
		pen.begin().move(x, y)
		for s2 in 9:
			x += dk[0] * w * 0.1 + sin(s2 * 2.1 + dk[1]) * 12
			y += H * 0.11
			pen.line(x, y)
		pen.stroke_in(outline, 9, rgba(255, 80 + dk[1] * 18, 30, 0.65))
		pen.stroke_in(outline, 3, rgba(255, 225, 130, 0.85))


## 0.19.7: the pixel-art Death Mountain: the massif on the province's lower border, a side peak at each end (the right
## one mirrored), as wide as the province allows. False when there is no picture (the shapes above are drawn).
func _death_px(D: Dictionary, B: Dictionary) -> bool:
	var M = Art.get_sprite("landmarks", "common", "death_mountain.png")
	var S = Art.get_sprite("landmarks", "common", "death_peak.png")
	if M == null or S == null:
		return false
	# the massif fills the province: as wide as most of it, standing a little below its middle; side peaks behind it
	# at both ends and in front at the corners (the right ones mirrored)
	var pw: float = B.x1 - B.x0
	var ph: float = B.y1 - B.y0
	var mw: float = pw * 0.86
	var k := mw / float(M.tex.get_width())
	var base := Vector2((B.x0 + B.x1) / 2, B.y0 + ph * 0.8)
	ci.draw_set_transform(base, 0.0, Vector2(k, k))   # (2026-12-04: the massif alone, no smaller peaks)
	ci.draw_texture(M.tex, -Vector2(M.ax, M.ay))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)   # (the small volcanoes: _death_peaks, drawn round it in _death_scene)
	D.px_top = base + Vector2(0, -float(M.ay) * k * 0.78)
	return true


## 2026-12-04: Death Mountain with its small volcanoes and the mountains round it, in one layer, back to front:
## the northern border mountains, the volcanoes above the middle, Death Mountain, the volcanoes below the middle,
## the southern border mountains.
func death_items(g: Game) -> Array:
	game = g
	var U = game.uq()
	if U == null or U.death < 0:
		return []
	var c: Array = game.G.provs[U.death].ic
	return [[c[0], c[1], _paint_on.bind(_death_scene.bind(U.death))]]


func _death_scene(p: int) -> void:
	var B := uq_box(p)
	var mid: float = (B.y0 + B.y1) / 2
	var layers: MapLayers = view.get("layers")
	var mt: Array = layers.death_mtns.duplicate()
	mt.sort_custom(func(a, b): return a.y < b.y)
	var north := mt.filter(func(it): return it.y < mid)
	var south := mt.filter(func(it): return it.y >= mid)
	for it in north:
		layers._sprite(ci, it)
	if game.explored.has(p):
		var peaks := _death_peaks(p)
		for q in peaks:
			if q.y < mid:
				_death_peak(q)
		_death_body(p)
		for q in peaks:
			if q.y >= mid:
				_death_peak(q)
	for it in south:
		layers._sprite(ci, it)


## The small volcanoes filling the province round Death Mountain: {x, y, s (scale), flip}, back to front.
func _death_peaks(p: int) -> Array:
	var M = Art.get_sprite("landmarks", "common", "death_mountain.png")
	var S = Art.get_sprite("landmarks", "common", "death_peak.png")
	if M == null or S == null:
		return []
	var B := uq_box(p)
	var pw: float = B.x1 - B.x0
	var ph: float = B.y1 - B.y0
	var k := pw * 0.86 / float(M.tex.get_width())
	var P: Dictionary = game.G.provs[p]
	var poly := PackedVector2Array()
	for q in (P.inner if not P.inner.is_empty() else P.pts):
		poly.append(Vector2(q[0], q[1]))
	var out := []
	# 2026-12-04: a field of them filling the province: a staggered grid (parts of the box), a little jittered, sizes
	# varied, none over Death Mountain's crater and slopes, none on the border (its mountains would hide them)
	var row := 0
	var y := 0.14
	while y <= 1.25:
		var x := -0.48 + (0.06 if row % 2 == 1 else 0.0)
		while x <= 0.49:
			var h: int = absi(hash([p, row, int(x * 100)]))
			var jx: float = x + float(h % 7 - 3) * 0.008
			var jy: float = y + float(h / 7 % 7 - 3) * 0.008
			var core: bool = absf(jx) < 0.30 and jy > 0.28 and jy < 0.80   # (Death Mountain itself)
			var at := Vector2((B.x0 + B.x1) / 2 + pw * jx, B.y0 + ph * jy)
			if not core and Geometry2D.is_point_in_polygon(at, poly) and _inside_by(at, poly, 12.0):
				var size: float = 0.34 + float(h / 49 % 5) * 0.06
				out.append({"x": at.x, "y": at.y, "s": k * size * 1.9, "flip": h % 2 == 1})
			x += 0.12
		y += 0.095
		row += 1
	out.sort_custom(func(a, b): return a.y < b.y)
	return out


## Whether a point is at least `d` inside the polygon (not on its border).
static func _inside_by(at: Vector2, poly: PackedVector2Array, d: float) -> bool:
	for i in poly.size():
		var a := poly[i]
		var b := poly[(i + 1) % poly.size()]
		if Geometry2D.get_closest_point_to_segment(at, a, b).distance_to(at) < d:
			return false
	return true


func _death_peak(q: Dictionary) -> void:
	var S = Art.get_sprite("landmarks", "common", "death_peak.png")
	if S == null:
		return
	ci.draw_set_transform(Vector2(q.x, q.y), 0.0, Vector2(q.s * (-1.0 if q.flip else 1.0), q.s))
	ci.draw_texture(S.tex, -Vector2(S.ax, S.ay))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## The crater glows; ash and smoke rise (every frame).
func _death_live(p: int, t: float) -> void:
	var D := _death_shape(p)
	var top: Vector2 = D.top
	if D.has("px_top"):   # 0.19.7: the pixel-art crater; its smoke in pixel puffs
		top = D.px_top
		var glow2 := 0.55 + sin(t * 2) * 0.2
		pen.glow(top.x, top.y, 70, 50, rgba(255, 110, 40, 0.4 * glow2))
		for i in 6:
			var ph := fposmod(t * 0.12 + i / 6.0, 1.0)
			Art.fx(ci, "smoke", Vector2(top.x + sin(i * 1.7 + t * 0.5) * 20 + ph * 80, top.y - 20 - ph * D.H * 0.4), int(ph * 6), 50 + ph * 70, Color(0.55, 0.5, 0.58, 0.9 * (1 - ph * 0.6)))
		return
	var glow := 0.65 + sin(t * 2) * 0.2
	pen.begin().ellipse(top.x, top.y + 8, 22, 8).fill(rgba(255, 120, 40, glow))
	pen.glow(top.x, top.y, 90, 90, rgba(255, 110, 40, 0.45 * glow))
	for i in 7:
		var ph := fposmod(t * 0.12 + i / 7.0, 1.0)
		var x := top.x + sin(i * 1.7 + t * 0.5) * 24 + ph * 90
		var y: float = top.y - 24 - ph * D.H * 0.45
		ci.draw_circle(Vector2(x, y), 22 + ph * 60, rgba(42, 38, 46, 0.6 * (1 - ph)))


# --- set pieces (web: gpc.js spSpot, drawSetpieceArt) ---

func sp_spot(p: int) -> Array:
	if _sp_spot.has(p) and _sp_spot[p].seed == game.world.seed:
		return _sp_spot[p].at
	var P: Dictionary = game.G.provs[p]
	var c: Array = P.ic
	var r := Mulberry32.from_string(str(game.world.seed) + ":setpiece-spot:" + str(p))
	var plots := []
	for kk in GameData.c("BSLOTS").size():
		plots.append(game.bslot_of(p, kk))
	var SL: Array = GameData.c("SLOTS")
	var best = null
	var bs := -INF
	for tries in 120:
		var a := r.next() * PI * 2
		var rad := 150 + r.next() * 170
		var x := cos(a) * rad
		var y := sin(a) * rad * 0.8
		if not Geo.in_poly(c[0] + x, c[1] + y, P.inner):
			continue
		var edge := Geo.dist_to_edges(c[0] + x, c[1] + y, P.inner)
		if edge < 36:
			continue
		if pow(x / 165, 2) + pow(y / 105, 2) < 1:
			continue   # the settlement
		if absf(x) < 130 and y > 70 and y < 200:
			continue   # the resource and set piece badges
		var d_plot := INF
		for q in plots:
			d_plot = minf(d_plot, Vector2(q[0] - x, (q[1] - y) * 1.25).length())
		var d_slot := INF
		for q in SL:
			d_slot = minf(d_slot, Vector2(q[0] - x, q[1] - y).length())
		var sc := minf(d_plot, 140) + minf(d_slot, 80) * 0.5 + minf(edge, 80) * 0.3
		if sc > bs:
			bs = sc
			best = [roundf(x), roundf(y)]
		if d_plot > 110 and d_slot > 60 and edge > 60:
			break
	if best == null:
		best = [-130.0, -150.0]
	_sp_spot[p] = {"seed": game.world.seed, "at": best}
	return best


## The landmark's spot: the set piece spot, or its mirror image if a set piece already stands there. web: v78.js findSpot
func find_spot(p: int) -> Array:
	var s := sp_spot(p)
	return [-s[0], s[1]] if game.setpieces.has(p) and game.sp_known(p) else s


# --- lost travelers (web: v78.js drawTravelers): every frame (they walk); the cart is a picture, the folk are the
# townsfolk's pictures ---

func _folk_of(B: Dictionary) -> Array:
	var key := "%s:%d" % [game.world.seed, B.prov]
	if not _folk.has(key):
		var folk := []
		for i in int(B.n):
			var fr := Mulberry32.from_string(str(game.world.seed) + ":trav:" + str(B.prov) + ":" + str(i))
			var col: String = CIV_TUNIC[int(floor(fr.next() * CIV_TUNIC.size()))]
			var skin: String = CIV_SKIN[int(floor(fr.next() * CIV_SKIN.size()))]
			var hat := "hood" if fr.next() < 0.6 else "straw"
			var sack := fr.next() < 0.6
			folk.append({"col": col, "skin": skin, "hat": hat, "sack": sack, "ph": fr.next() * 6, "x": 0.0, "y": 0.0, "dir": 1, "moving": false})
		_folk[key] = folk
	return _folk[key]


func draw_travelers(B: Dictionary, t: float, walking: bool) -> void:
	var x: float = B.x
	var y: float = B.y
	var dir: int = B.get("dir", 1)
	_sprite("cart.png", Vector2(x + 26 * dir, y - 2), dir < 0)   # a handcart piled with bundles
	# when resting, a little campfire in their midst
	if not walking:
		var fx := x - 4
		var fy := y + 6
		var fl := 1 + sin(t * 9) * 0.15
		pen.begin().ellipse(fx, fy, 9, 3.5).fink(Color("#6d4426"), 1.6)
		pen.begin().move(fx - 5, fy).quad(fx - 4, fy - 10 * fl, fx, fy - 14 * fl).quad(fx + 4, fy - 10 * fl, fx + 5, fy).close().fink(Color("#ff9a3c"), 1.6)
		pen.begin().move(fx - 2, fy).quad(fx, fy - 8 * fl, fx + 2, fy).close().fill(Color("#ffe27a"))
	var folk := _folk_of(B)
	for i in folk.size():
		var f: Dictionary = folk[i]
		var a := 0.0 if walking else float(i) / folk.size() * PI * 2 + 0.6
		f.x = x - i * 9 * dir if walking else x - 4 + cos(a) * 18
		f.y = y + (i % 2) * 5 if walking else y + 6 + sin(a) * 9
		f.dir = dir if walking else (-1 if cos(a) > 0 else 1)
		f.moving = walking
	var order := folk.duplicate()
	order.sort_custom(func(p, q): return p.y < q.y)
	for f in order:
		MapTown.draw_folk(ci, "realm", Vector2(f.x, f.y), f.dir, 1.0, f.moving, t * 9 + f.ph,
			{"tunic": Color(f.col), "skin": Color(f.skin), "hat": f.hat, "sack": f.sack})
	# a small "?" over their heads until you deal with them
	var k := maxf(1.0, 0.62 / _cam_z())
	var q := Vector2(x - 4, y - 40 + sin(t * 3) * 2)
	ci.draw_circle(q, 8 * k + 1 * k, OL)
	ci.draw_circle(q, 8 * k - 1 * k, Color("#faf1dc"))
	ci.draw_string(ThemeDB.fallback_font, q + Vector2(-4 * k, 5 * k), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, int(13 * k), OL)


# --- the drawing the landmark pictures are baked from (tools/art/bake_code_art.gd); the game doesn't call it.
# Each is drawn at its own spot (0, 0); the parts that move are left out (draw_live draws them) ---

## The pictures to bake: [{cat, race, file, scale, rect (world units round the spot), paint: Callable(ci)}].
static func bake_jobs(out: Array) -> void:
	var J := func(file: String, scale: float, rect: Rect2, f: String, args := []) -> void:
		out.append({"cat": "landmarks", "race": "common", "file": file, "scale": scale, "rect": rect, "paint": _bake_paint.bind(f, args)})
	J.call("oasis.png", 3.0, Rect2(-260, -260, 520, 400), "_bake_oasis")
	J.call("heart.png", 3.0, Rect2(-260, -360, 520, 480), "_bake_heart")
	for id in ["battlesite", "library", "rift"]:
		J.call("sp_%s.png" % id, ART_SCALE, Rect2(-80, -100, 160, 130), "_bake_setpiece", [id, 0.0, 0.0])
	J.call("ruins.png", ART_SCALE, Rect2(-100, -130, 200, 160), "_bake_ruins", [0.0, 0.0])
	J.call("treasure.png", ART_SCALE, Rect2(-70, -70, 140, 100), "_bake_treasure", [0.0, 0.0])
	J.call("dig.png", ART_SCALE, Rect2(-50, -40, 100, 60), "_bake_dig", [0.0, 0.0, false])
	J.call("dig_star.png", ART_SCALE, Rect2(-50, -40, 100, 60), "_bake_dig", [0.0, 0.0, true])
	J.call("chest.png", ART_SCALE, Rect2(-50, -60, 100, 80), "_bake_chest", [0.0, 0.0])
	J.call("cart.png", ART_SCALE, Rect2(-40, -50, 100, 70), "_bake_cart")


static func _bake_paint(c: CanvasItem, f: String, args: Array) -> void:
	MapLandmarks.new(c).callv(f, args)


func _bake_oasis() -> void:
	var x := 0.0
	var y := 0.0
	# a ring of green, then the water
	pen.begin().ellipse(x, y, 150, 72).fill(Color("#7cc25a")).stroke(4, OL)
	pen.begin().ellipse(x, y + 2, 112, 50).fill(Color("#3fa8d8")).stroke(4, OL)
	pen.begin().ellipse(x - 20, y - 10, 60, 18).fill(Color(1, 1, 1, 0.18))
	# reeds and palms around the water
	for o in [[-118, 10], [-96, 34], [104, 30], [124, 4], [60, 52], [-40, 52]]:
		for kk in [-1, 0, 1]:
			pen.begin().move(x + o[0] + kk * 4, y + o[1]).quad(x + o[0] + kk * 7, y + o[1] - 14, x + o[0] + kk * 9 + sin(o[0]) * 2, y + o[1] - 22).stroke(2.4, Color("#3f8a3a"))
	for o in [[-140, -40, 1.5], [128, -36, 1.4], [-70, -62, 1.2], [80, -64, 1.3], [0, -72, 1.1]]:
		var sp = Art.get_sprite("map", "common", "palm%d_L.png" % (1 if o[0] > 0 else 0))
		if sp:
			Art.draw(ci, sp, Vector2(x + o[0], y + o[1]), o[2] / 2.0)


func _bake_heart() -> void:
	var x := 0.0
	var y := 0.0
	# mossy clearing with a glowing pool of light and a vast ancient tree
	pen.begin().ellipse(x, y + 40, 150, 56).fill(Color("#4f9a3f")).stroke(4, OL)
	var pulse := 0.5
	pen.glow(x, y + 40, 150, 56, rgba(220, 255, 170, pulse))
	# roots
	for s in [-1, 1]:
		for kk in [0, 1]:
			pen.begin().move(x + s * 20, y + 30).quad(x + s * (50 + kk * 20), y + 36 + kk * 6, x + s * (80 + kk * 30), y + 52 + kk * 8)
			pen.stroke(14 - kk * 4, OL).stroke(9 - kk * 4, Color("#7b5029"))
	# the trunk
	pen.begin().move(x - 34, y + 36).quad(x - 26, y - 60, x - 18, y - 150).line(x + 18, y - 150).quad(x + 26, y - 60, x + 34, y + 36).close()
	pen.fill(Color("#8a5a34")).stroke(5, OL)
	for dx in [-14, 0, 12]:
		pen.begin().move(x + dx, y + 30).quad(x + dx + 6, y - 50, x + dx - 2, y - 140).stroke(2.5, Color("#5e3b1e"))
	# a glowing heart-shaped knot
	var hx := x
	var hy := y - 40
	pen.begin().move(hx, hy + 12).bez(hx - 18, hy, hx - 12, hy - 16, hx, hy - 8).bez(hx + 12, hy - 16, hx + 18, hy, hx, hy + 12)
	pen.fill(rgba(190, 255, 140, 0.6 + pulse * 0.4)).stroke(2.5, OL)
	# the crown
	for cr in [[-80, -170, 50, "#2f7a35"], [80, -168, 52, "#2f7a35"], [-40, -220, 60, "#3f8a3a"], [40, -222, 58, "#3f8a3a"], [0, -190, 62, "#4f9a3f"], [0, -260, 46, "#5fae4a"]]:
		pen.begin().arc(x + cr[0], y + cr[1] + sin(cr[0]) * 2, cr[2]).fill(Color(cr[3])).stroke(4, OL)


func _bake_setpiece(id: String, x: float, y: float) -> void:
	pen.push().at(x, y)
	pen.begin().ellipse(0, 4, 46, 13).fill(Color(0, 0, 0, 0.25))
	if id == "battlesite":
		# a sandy barrow with old blades, a broken shield and bones
		pen.begin().ellipse(0, 0, 44, 15, PI, TAU).line(44, 0).ellipse(0, 0, 44, 8, 0, PI).close().fink(Color("#e2c487"))
		for b in [[-18, -0.25, 40], [6, 0.18, 46], [24, 0.4, 34]]:
			var hh: float = b[2]
			pen.push().at(b[0], -6).turn(b[1])
			pen.begin().move(-2.5, 0).line(-2.5, -hh).line(0, -hh - 6).line(2.5, -hh).line(2.5, 0).close().fink(Color("#a9a39a"), 2)
			pen.begin().move(-1, -4).line(-1, -hh + 4).stroke(1, rgba(140, 70, 30, 0.6))
			pen.begin().rect(-8, -hh * 0.2 - 3, 16, 4).fink(Color("#8a5f3a"), 1.8)
			pen.pop()
		pen.push().at(-34, -6).turn(-0.5)
		pen.begin().ellipse(0, 0, 11, 14).fink(Color("#9a4b3a"), 2.2)
		pen.begin().move(-2, -12).line(3, -2).line(-1, 6).stroke(2, Color("#e2c487"))
		pen.pop()
		pen.begin().arc(30, -4, 6.5).fink(Color("#f3ead6"), 2)
		pen.begin().arc(28, -5, 1.4).fill(OL)
		pen.begin().arc(32.5, -5, 1.4).fill(OL)
		pen.begin().move(-6, 2).line(10, 4).stroke(5, OL).stroke(3, Color("#f3ead6"))
	elif id == "library":
		# a crumbling stone library with a broken roof, columns and fallen scrolls
		pen.begin().move(-38, 0).line(-38, -44).line(-20, -44).line(-14, -52).line(-4, -46).line(8, -58).line(20, -48).line(38, -48).line(38, 0).close().fink(Color("#c9c2b4"))
		pen.begin().rect(-38, -12, 76, 12).fill(Color(0, 0, 0, 0.12))
		for cx in [-28, 28]:
			pen.begin().rect(cx - 4, -40, 8, 40).fink(Color("#e4ddcf"), 2)
		pen.begin().move(-11, 0).line(-11, -22).quad(0, -36, 11, -22).line(11, 0).close().fink(Color("#3a3240"), 2.2)
		for bk in [[-18, -30, "#c8473d"], [16, -32, "#3f72d9"]]:
			pen.begin().rect(bk[0] - 3, bk[1], 6, 10).fink(Color(bk[2]), 1.5)
		pen.begin().move(-36, -44).quad(-30, -30, -36, -18).stroke(3, Color("#5fae4a"))
		for sc in [[-22, 4, 0.3], [20, 5, -0.4], [32, 2, 0.9]]:
			pen.push().at(sc[0], sc[1]).turn(sc[2])
			pen.begin().rect(-7, -3, 14, 6).fink(Color("#f3ead6"), 1.6)
			pen.pop()
	else:
		# a closed rift: a dark seam in the air, ringed by floating stones, softly glowing
		var glow := 0.55
		pen.begin().ellipse(0, 0, 36, 11).fink(Color("#6b5b7a"), 2.2)
		pen.begin().move(-26, -1).line(-12, 2).line(0, -2).line(14, 3).line(28, 0).stroke(2, Color("#2a2230"))
		pen.glow(0, -34, 30, 38, rgba(230, 210, 255, glow))
		pen.begin().move(0, -66).quad(9, -48, 3, -34).quad(-6, -20, 0, -4).quad(-11, -20, -5, -34).quad(1, -48, 0, -66).close().fink(Color("#2b1d45"), 2.4)
		pen.begin().move(0, -60).quad(4, -46, 0, -34).stroke(1.6, rgba(200, 170, 255, glow))
	pen.pop()


func _bake_ruins(x: float, y: float) -> void:
	var ST := Color("#cfc8b6")
	var STD := Color("#a9a190")
	var MOSS := Color("#6aa84f")
	pen.push().at(x, y).grow(1.25)
	pen.begin().ellipse(0, 6, 58, 16).fill(Color(0, 0, 0, 0.25))
	# stepped platform
	for st in [[56, 7, 0], [48, 7, -7], [40, 6, -14]]:
		pen.begin().rect(-st[0], st[2] - st[1], st[0] * 2, st[1]).fink(STD if st[2] == 0 else ST, 2.2)
	# back wall with a doorway
	pen.begin().move(-30, -20).line(-30, -58).line(30, -58).line(30, -20).close().fink(STD, 2.2)
	pen.begin().move(-9, -20).line(-9, -40).quad(0, -50, 9, -40).line(9, -20).close().fink(Color("#2d2a26"), 2)
	# pediment, broken on the right
	pen.begin().move(-38, -58).line(-38, -64).line(0, -82).line(14, -75).line(18, -70).line(24, -66).line(38, -64).line(38, -58).close().fink(ST, 2.4)
	pen.begin().arc(-4, -67, 4).fink(STD, 1.6)
	# columns: two whole, one broken, one fallen
	for cl in [[-38, 34], [-22, 34], [22, 34]]:
		var cx: float = cl[0]
		var h: float = cl[1]
		pen.begin().rect(cx - 5, -20 - h, 10, h).fink(Color("#e4ddcf"), 2)
		pen.begin().rect(cx - 7, -24 - h, 14, 4).fink(ST, 1.8)
		for dx in [-2, 2]:
			pen.begin().move(cx + dx, -20).line(cx + dx, -20 - h + 2).stroke(1, Color(OL, 0.35))
	pen.begin().move(33, -20).line(33, -36).line(36, -40).line(39, -35).line(43, -38).line(43, -20).close().fink(Color("#e4ddcf"), 2)
	pen.push().at(44, 2).turn(-0.12)
	pen.begin().rect(-6, -5, 26, 9).fink(Color("#e4ddcf"), 2)
	pen.pop()
	# vines and moss
	for v in [[-36, -58, -34], [-20, -58, -40], [26, -66, -46]]:
		pen.begin().move(v[0], v[1]).quad(v[0] + 5, (v[1] + v[2]) / 2.0, v[0] - 1, v[2]).stroke(2.6, MOSS)
	for m in [[-48, -2, 6], [40, -6, 5], [-10, -60, 5], [18, -4, 4]]:
		pen.begin().ellipse(m[0], m[1], m[2] * 1.4, m[2] * 0.7).fink(MOSS, 1.4)
	# swamp water at the foot
	pen.begin().ellipse(-46, 8, 14, 4).fink(Color("#5b8f86"), 1.6)
	pen.pop()


func _bake_treasure(x: float, y: float) -> void:
	pen.push().at(x, y)
	pen.begin().ellipse(0, 4, 40, 11).fill(Color(0, 0, 0, 0.22))
	pen.begin().ellipse(0, 0, 38, 12, PI, TAU).line(38, 0).ellipse(0, 0, 38, 6, 0, PI).close().fink(Color("#e8cf95"), 2.4)
	# the open chest, half buried
	pen.begin().move(-18, -2).line(-18, -20).line(18, -20).line(18, -2).close().fink(Color("#8a5a34"), 2.4)
	pen.begin().move(-18, -20).line(-14, -40).quad(0, -46, 14, -40).line(18, -20).close().fink(Color("#6d4426"), 2.4)
	for bx in [-12, 12]:
		pen.begin().rect(bx - 2, -20, 4, 18).fink(Color("#f4c44f"), 1.4)
	# coins heaped in the chest and spilled on the sand, glinting
	for cc in [[-10, -21], [-3, -24], [5, -22], [12, -21], [0, -19], [22, 2], [27, -1], [-24, 3]]:
		pen.begin().ellipse(cc[0], cc[1], 4.2, 2.6).fink(Color("#ffd34d"), 1.3)
	pen.pop()


func _bake_dig(x: float, y: float, star: bool) -> void:
	pen.push().at(x, y)
	pen.begin().ellipse(0, 2, 26, 8).fill(Color(0.35, 0.22, 0.1, 0.35))   # turned earth
	var col := Color("#d8dde6") if star else Color("#d23b3b")
	for s in [-1, 1]:
		pen.begin().move(-16, -8 * s - 1).line(-11, -11 * s - 1).line(16, 8 * s - 1).line(11, 11 * s - 1).close().fink(col, 2.2)
	pen.pop()


func _bake_chest(x: float, y: float) -> void:
	pen.push().at(x, y)
	pen.begin().ellipse(0, 3, 30, 8).fill(Color(0, 0, 0, 0.25))
	# the box and its rounded lid, banded in iron
	pen.begin().move(-20, 0).line(-20, -20).line(20, -20).line(20, 0).close().fink(Color("#8a5a34"), 2.4)
	pen.begin().move(-20, -20).line(-20, -26).quad(0, -40, 20, -26).line(20, -20).close().fink(Color("#6d4426"), 2.4)
	for bx in [-13, 13]:
		pen.begin().move(bx - 2.5, 0).line(bx - 2.5, -20).line(bx - 2.5, -30.5 + absf(bx) * 0.2).line(bx + 2.5, -31 + absf(bx) * 0.2).line(bx + 2.5, -20).line(bx + 2.5, 0).close().fink(Color("#5a5f6b"), 1.4)
	# the gold lock, glinting now and then
	pen.begin().rect(-5, -24, 10, 10).fink(Color("#f4c44f"), 1.8)
	pen.begin().ellipse(0, -27, 3.5, 3.5, PI, TAU).stroke(1.8, Color("#1d1a22"))
	pen.begin().ellipse(0, -20, 1.4, 1.8).fill(Color("#1d1a22"))
	pen.pop()


func _bake_cart() -> void:
	# a handcart piled with bundles (the cart's own spot: 26 ahead of the band, 2 up), facing right
	pen.push().at(0, 0)
	pen.begin().move(-14, -8).line(34, -8).stroke(5, OL).stroke(2.4, Color("#8a5a34"))
	pen.begin().rect(-14, -20, 24, 12).fill(Color("#a0703f")).ink(2.2)
	for bd in [[-8, -24, 6, "#d9c39a"], [2, -25, 7, "#b5643c"], [-2, -31, 5, "#7a8fb5"]]:
		pen.begin().ellipse(bd[0], bd[1], bd[2], bd[2] * 0.8).fill(Color(bd[3])).ink(1.8)
	pen.begin().arc(-2, -3, 6).fill(Color("#6d4426")).ink(2)
	pen.pop()
