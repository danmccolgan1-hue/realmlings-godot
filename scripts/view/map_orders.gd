class_name MapOrders
extends RefCounted
## What your orders look like on the map: the provinces your selected units stand in, a survey tracing its loop with
## stakes, the numbered markers of queued surveys and moves, the rally point of the selected building, the marker
## where you just sent units, the selection box, and the eye over a detected Wayfinder. Draws only.
## web: v78.js drawSelProvs / drawMoveMarks, game.js drawSurvey / drawSurveyQueue / #box, v96.js drawRally,
## v102.js drawScoutMarks

const OL := Color("#1d1a22")
const UKK := 1.5

var v: MapView


func _init(view: MapView) -> void:
	v = view


func _z() -> float:
	var c := v.get_viewport().get_camera_2d()
	return c.zoom.x if c else 1.0


func _font() -> Font:
	return v.font if v.font else ThemeDB.fallback_font


# web: v78.js drawSelProvs: the provinces your selected units stand in glow softly
func draw_sel_provs(g: Game, t: float) -> void:
	var ps := {}
	for u in v.selection:
		if u.owner == Game.LOCAL and g.explored.has(u.prov):
			ps[u.prov] = true
	if ps.is_empty():
		return
	var a := 0.5 + sin(t * 2.4) * 0.12
	var z := _z()
	for p in ps:
		var pts := PackedVector2Array()
		for q in g.G.provs[p].inner:
			pts.append(Vector2(q[0], q[1]))
		if pts.size() < 3:
			continue
		Pen.fill_poly(v, pts, Color("#fff6c8", 0.09))
		pts.append(pts[0])
		Pen.stroke_line(v, pts, Color("#ffe27a", a * 0.5), maxf(16, 10 / z))
		Pen.stroke_line(v, pts, Color("#fff1b0", a), maxf(4, 2.4 / z))
		# (0.17) and the marching outline of a selected province, so it stands out at any zoom
		Pen.stroke_line(v, pts, OL, maxf(7, 4 / z))
		v._dashes(pts, maxf(4, 2.4 / z), Color("#ffc93c"), 16.0, 10.0, t * 20.0)


# web: game.js drawSurvey: the surveyed stretch of the loop traced behind the Wayfinder, stakes at its corners
func draw_survey(g: Game, site: Dictionary, t: float) -> void:
	if not site.has("loop"):
		return
	var f := minf(1.0, (t - site.t0) / site.dur)
	var done: float = f * float(site.total) - float(site.lead)   # (how far along the loop the Wayfinder has come)
	var z := _z()
	if done > 0:
		var pts := PackedVector2Array([Vector2(site.loop[0][0], site.loop[0][1])])
		var left := done
		for i in site.seg.size():
			if left <= 0:
				break
			var a: Array = site.loop[i]
			var b: Array = site.loop[i + 1]
			var k := minf(1.0, left / site.seg[i])
			pts.append(Vector2(a[0] + (b[0] - a[0]) * k, a[1] + (b[1] - a[1]) * k))
			left -= site.seg[i]
		Pen.stroke_line(v, pts, OL, maxf(7, 4 / z))
		Pen.stroke_line(v, pts, Color("#8fe3ff"), maxf(4, 2.4 / z))
		v._dashes(pts, 2.0, Color.WHITE, 2.0, 10.0, 0.0)
	var acc := 0.0
	for i in site.loop.size() - 1:
		if acc > done:
			break
		var x: float = site.loop[i][0]
		var y: float = site.loop[i][1]
		_mark("survey_stake", Vector2(x, y + 2))
		acc += site.seg[i]


# web: game.js drawSurveyQueue: each queued order gets a numbered marker (survey flags; white chevrons for moves)
func draw_survey_queue(g: Game, t: float) -> void:
	var k := maxf(1.0, 0.62 / _z())
	for u in g.units:
		if u.owner != Game.LOCAL:
			continue
		var list: Array = ([u.pendingSurvey] if u.pendingSurvey >= 0 else []) + u.surveyQueue
		for i in list.size():
			var e = list[i]
			var p: int = e if e is int else int(e.move)
			if p < 0 or p >= g.G.provs.size():
				continue
			var o := float(u.id % 5 - 2) * 9
			var x: float = g.G.provs[p].ic[0] + o
			var y: float = g.G.provs[p].ic[1] + 40 + o * 0.5
			var bob := sin(t * 3 + i) * 2
			if not (e is int):
				v._ellipse(Vector2(x, y), 13 * k, 5.5 * k, OL, 3 * k)
				v._ellipse(Vector2(x, y), 13 * k, 5.5 * k, Color.WHITE, 1.6 * k)
				var ch := PackedVector2Array([Vector2(x - 6 * k, y - 22 * k + bob), Vector2(x, y - 12 * k + bob), Vector2(x + 6 * k, y - 22 * k + bob)])
				v.draw_polyline(ch, OL, 6 * k, true)
				v.draw_polyline(ch, Color.WHITE, 3 * k, true)
				_num(Vector2(x + 15 * k, y - 22 * k), k, i + 1)
				continue
			_mark("order_flag", Vector2(x, y), k)   # (0.47.21: Daniel's flag; the order's number on its plate)
			var fs := int(13 * k)
			var n := str(i + 1)
			v.draw_string(_font(), Vector2(x + 3 * k - _font().get_string_size(n, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x / 2, y - 25 * k + fs * 0.36), n, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, OL)


func _num(c: Vector2, k: float, n: int) -> void:
	v.draw_circle(c, 9 * k, Color.WHITE)
	v.draw_arc(c, 9 * k, 0, TAU, 20, OL, 2.2 * k, true)
	var fs := int(12 * k)
	var s := str(n)
	var w := _font().get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	v.draw_string(_font(), c + Vector2(-w / 2, fs * 0.36), s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, OL)


# web: v96.js drawRally: the selected training building's rally point, a dashed line to it and a flag
func draw_rally(g: Game, key: String, t: float) -> void:
	var rp = g.rally.get(key)
	if rp == null:
		return
	var sp := g.src_spot(key)
	var K := UKK * 1.3
	v._dashes(PackedVector2Array([Vector2(sp.x, sp.y), Vector2(rp.x, rp.y)]), 3.0, Color(1, 1, 1, 0.7), 10.0, 10.0, 0.0)
	v._filled_ellipse(Vector2(rp.x, rp.y), 12 * K, 5 * K, Color(0, 0, 0, 0.25))
	v._army_flag({"owner": Game.LOCAL}, rp.x, rp.y, rp.y - 26 * K, t, K)


# web: v78.js drawMoveMarks: one quick swell, then a fade to nothing at 4 s (0.47.22: Daniel; it was 1 s)
const MARK_S := 4.0

func draw_move_marks() -> void:
	var now := Time.get_ticks_msec() / 1000.0
	var keep := []
	for m in v.marks:
		var a: float = now - m.t0
		if a >= MARK_S:
			continue
		keep.append(m)
		var sw := 0.6 + (a / 0.18) * 0.6 if a < 0.18 else (1.2 - ((a - 0.18) / 0.12) * 0.2 if a < 0.3 else 1.0)
		var alpha := 1.0 if a < 0.3 else 1.0 - (a - 0.3) / (MARK_S - 0.3)
		var r := 16 * UKK * sw
		var c := Vector2(m.x, m.y)
		if a < 0.45:
			v._ellipse(c, r * (1 + a * 2.2), r * (1 + a * 2.2) * 0.62, Color(1, 0.84, 0.35, 0.8 * (1 - a / 0.45) * alpha), 3.0)
		_mark("move_mark", c, 1.15 * sw, maxf(0, alpha))
	v.marks = keep


# the selection box while you drag (web: #box)
func draw_box() -> void:
	if v.box.size == Vector2.ZERO:
		return
	var z := _z()
	v.draw_rect(v.box, Color(1, 0.95, 0.7, 0.12))
	v.draw_rect(v.box, Color("#ffe27a"), false, 2.0 / z)


# web: v102.js drawScoutMarks: an eye over a Wayfinder the enemy has detected
func draw_scout_marks(g: Game, t: float) -> void:
	for u in g.units:
		if u.kind != g.WAYFINDER or not u.get("detected", false):
			continue
		if u.owner != Game.LOCAL and not g.visible.has(u.prov):
			continue
		_mark("spotted", Vector2(u.x, u.y - 58 * UKK + sin(t * 4.0) * 1.5))


## One of Daniel's map signs (0.47.21), its anchor on `at`.
func _mark(name: String, at: Vector2, k := 1.0, alpha := 1.0) -> void:
	var sp = Art.get_sprite("marks", "common", name + ".png")
	if sp != null:
		Art.draw(v, sp, at, k, alpha)
