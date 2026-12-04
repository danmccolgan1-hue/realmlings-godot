class_name MapTown
extends RefCounted
## The houses that grow around a province's buildings and developed settlements, and the townsfolk who walk between
## them (web: content.js syncTowns / housePlace / stepTowns / drawHouse / drawCiv, v106.js devHousePlace). Only
## looks; the rules never read it. Seeded from the map, so the same island has the same village.

const OL := Color("#1d1a22")
const HOUSE_LOOKS := 6
const CIV_SPEED := 24.0
const CK := 1.0   # townsfolk are drawn at their own size in world units (web: drawCiv), smaller than soldiers
const CIV_TUNIC := ["#c8473d", "#3f72d9", "#4b9b4f", "#d9b45a", "#8a5aa8", "#e08a3c", "#6d8fa8", "#b3646f"]
const CIV_SKIN := ["#f2c9a0", "#e0ad82", "#c68a5e", "#9c6a45", "#f5d6b8"]
const SW_CIV := ["#3f6b35", "#5f9a3e", "#93c463", "#3f8a80", "#8a6a44"]
const WD_CIV_TUNIC := ["#c8c6c0", "#6f7f4a", "#3f8f86", "#8a63b8", "#d9cfa8", "#4f6f3c", "#a07ab8"]
const WD_CIV_HAIR := ["#e6e2ef", "#2d2838", "#8a4a3a", "#cfd8e8", "#4a3560", "#d9b85a"]
const WD_SKIN := ["#b9c98a", "#9fb07a", "#a08ab8", "#8a76a8", "#c4b89a"]

var v: Node2D
var houses := {}     # "<prov>@<slot>" or "<prov>@d<level>" -> [{x, y, v, born, prov, n}]
var civs := []
var sig := ""
var dsig := ""
var bsig := ""   # 0.19: the outposts and forts, as last given their hamlets
var last_t := -1.0
var civ_z := 0.0
var seed := ""
var _obs := {}       # 2026-12-04: prov -> the buildings' footprints there [[cx, cy, rx, ry]], for the townsfolk to walk round
var _obs_t := -99.0


func _init(view: Node2D) -> void:
	v = view


func reset() -> void:
	houses.clear()
	civs.clear()
	sig = ""
	dsig = ""
	bsig = ""
	last_t = -1.0
	civ_z = 0.0


# --- geometry (web: inPoly / distToEdges on the province's inner polygon) ---
static func _pts(P: Dictionary) -> Array:
	var poly = P.get("inner", [])
	return poly if poly is Array and not poly.is_empty() else P.get("pts", [])


static func in_poly(x: float, y: float, poly: Array) -> bool:
	var inside := false
	var j := poly.size() - 1
	for i in poly.size():
		var a = poly[i]
		var b = poly[j]
		if ((a[1] > y) != (b[1] > y)) and x < (b[0] - a[0]) * (y - a[1]) / (b[1] - a[1]) + a[0]:
			inside = not inside
		j = i
	return inside


static func dist_to_edges(x: float, y: float, poly: Array) -> float:
	var best := INF
	for i in poly.size():
		var a := Vector2(poly[i][0], poly[i][1])
		var b := Vector2(poly[(i + 1) % poly.size()][0], poly[(i + 1) % poly.size()][1])
		best = minf(best, Geometry2D.get_closest_point_to_segment(Vector2(x, y), a, b).distance_to(Vector2(x, y)))
	return best


func _ok_spot(g: Game, p: int, x: float, y: float, taken: Array, out: Array, edge: float, plot_gap: float, gap: float) -> bool:
	var P: Dictionary = g.G.provs[p]
	var c: Array = P.ic
	var poly := _pts(P)
	if not in_poly(c[0] + x, c[1] + y, poly) or dist_to_edges(c[0] + x, c[1] + y, poly) < edge:
		return false
	if pow(x / 150.0, 2) + pow(y / 92.0, 2) < 1:   # the settlement
		return false
	for k in GameData.c("BSLOTS").size():
		var q: Array = g.bslot_of(p, k)
		if Vector2(q[0] - x, (q[1] - y) * 1.25).length() < plot_gap:
			return false
	for s in GameData.c("SLOTS"):
		if Vector2(s[0] - x, s[1] - y).length() < 34:
			return false
	if absf(x) < 120 and y > 80 and y < 185:   # the resource and set piece badges
		return false
	for h in taken + out:
		if Vector2(h.x - x, (h.y - y) * 1.3).length() < gap:
			return false
	return true


func _place(g: Game, p: int, slot: int, n: int, taken: Array) -> Array:
	var b: Array = g.bslot_of(p, slot)
	var r := Mulberry32.from_string(seed + ":houses:%d:%d" % [p, slot])
	var out := []
	for i in n:
		for tries in 60:
			var a := r.next() * TAU
			var rad := 52 + r.next() * 38
			var x: float = b[0] + cos(a) * rad
			var y: float = b[1] + sin(a) * rad * 0.75
			if _ok_spot(g, p, x, y, taken, out, 30, 60, 32):
				out.append({"x": roundf(x), "y": roundf(y), "v": int(floor(r.next() * HOUSE_LOOKS))})
				break
	# 0.19: a smaller province often had no room by those rules, and its buildings stood alone: try again closer in
	var more := n - out.size()
	for i in more:
		for tries in 80:
			var a := r.next() * TAU
			var rad := 40 + r.next() * 80
			var x: float = b[0] + cos(a) * rad
			var y: float = b[1] + sin(a) * rad * 0.75
			if _ok_spot(g, p, x, y, taken, out, 18, 40, 28):
				out.append({"x": roundf(x), "y": roundf(y), "v": int(floor(r.next() * HOUSE_LOOKS))})
				break
	return out


func _place_dev(g: Game, p: int, L: int, n: int, taken: Array) -> Array:
	var r := Mulberry32.from_string(seed + ":devhouses:%d:%d" % [p, L])
	var out := []
	for i in n:
		for tries in 120:
			var a := r.next() * TAU
			var rad := 150 + r.next() * 120 + tries
			var x := cos(a) * rad
			var y := sin(a) * rad * 0.75
			if _ok_spot(g, p, x, y, taken, out, 26, 58, 30):
				out.append({"x": roundf(x), "y": roundf(y), "v": int(floor(r.next() * HOUSE_LOOKS))})
				break
	return out


func _add_civs(g: Game, key: String, p: int, hs: Array, r: Mulberry32, per: int) -> void:
	var c: Array = g.G.provs[p].ic
	for h in hs:
		for j in per:
			civs.append({"key": key, "prov": p, "home": h, "x": c[0] + h.x, "y": c[1] + h.y + 6, "tx": null, "ty": null, "wait": 1 + r.next() * 4,
				"ph": r.next() * 6, "col": Color(CIV_TUNIC[int(r.next() * CIV_TUNIC.size())]), "skin": Color(CIV_SKIN[int(r.next() * CIV_SKIN.size())]),
				"hat": ("straw" if r.next() < 0.5 else "hood") if r.next() < 0.45 else "", "sack": r.next() < 0.3, "born": h.born, "dir": 1})


func _taken(p: int, key: String) -> Array:
	var out := []
	for k in houses:
		if int(k.split("@")[0]) == p and k != key:
			out += houses[k]
	return out


## web: content.js syncTowns + v106.js (three houses for every development level)
func sync(g: Game) -> void:
	seed = str(g.world.seed)
	var parts := []
	for p in g.extras:
		parts.append(str(p) + ":" + ",".join(g.extras[p].map(func(e): return e.type + str(e.slot))))
	var s := "|".join(parts)
	if s != sig:
		sig = s
		var live := {}
		for p in g.extras:
			for e in g.extras[p]:
				var key := "%d@%d" % [p, e.slot]
				live[key] = true
				if houses.has(key) and not houses[key].is_empty() and str(houses[key][0].get("type", "")) == e.type:
					continue
				var r := Mulberry32.from_string(seed + ":housecount:" + key)
				var hs := _place(g, p, e.slot, 2 + (1 if r.next() < 0.5 else 0), _taken(p, key))
				var ord := _taken(p, key).size()
				for h in hs:
					h.born = e.get("born", g.t)
					h.prov = p
					h.n = ord
					h.type = e.type
					ord += 1
				houses[key] = hs
				civs = civs.filter(func(cv): return cv.key != key)
				_add_civs(g, key, p, hs, r, 2)
		for k in houses.keys():
			if not k.contains("@d") and not k.contains("@s") and not live.has(k):
				houses.erase(k)
				civs = civs.filter(func(cv): return cv.key != k)
	var dparts := []
	for p in g.devel:
		dparts.append("%s:%d" % [p, int(g.devel[p].get("lv", 0))])
	var ds := ",".join(dparts) + "|" + str(houses.size())
	if ds != dsig:
		dsig = ds
		for k in houses.keys():
			if k.contains("@d"):
				var p := int(k.split("@")[0])
				var lv := int(k.split("@d")[1])
				if int(g.devel.get(p, {}).get("lv", 0)) < lv:
					houses.erase(k)
					civs = civs.filter(func(cv): return cv.key != k)
		for p in g.devel:
			for L in range(1, int(g.devel[p].get("lv", 0)) + 1):
				var key := "%d@d%d" % [p, L]
				if houses.has(key):
					continue
				var tk := _taken(int(p), key)
				var hs := _place_dev(g, int(p), L, int(GameData.c("DEV").houses), tk)
				var ord := tk.size()
				for h in hs:
					h.born = g.t
					h.prov = int(p)
					h.n = ord
					h.type = "dev"
					ord += 1
				houses[key] = hs
				_add_civs(g, key, int(p), hs, Mulberry32.from_string(seed + ":devciv:" + key), 1)
		dsig = ",".join(dparts) + "|" + str(houses.size())
	# 0.19: every outpost and fort has a hamlet of its own (2 houses, a fort 3), not only the capital's buildings
	var bparts := []
	for p in g.buildings:
		bparts.append("%s:%d" % [p, int(g.buildings[p].stage)])
	var bs := ",".join(bparts)
	if bs != bsig:
		bsig = bs
		var blive := {}
		for p in g.buildings:
			var B: Dictionary = g.buildings[p]
			if int(B.stage) >= 2:
				continue
			var key := "%d@s%d" % [p, int(B.stage)]
			blive[key] = true
			if houses.has(key):
				continue
			var tk := _taken(int(p), key)
			var hs := _place_dev(g, int(p), 100 + int(B.stage), 2 + int(B.stage), tk)
			var ord := tk.size()
			for h in hs:
				h.born = float(B.get("born", g.t)) + 1.0
				h.prov = int(p)
				h.n = ord
				h.type = "hamlet"
				ord += 1
			houses[key] = hs
			_add_civs(g, key, int(p), hs, Mulberry32.from_string(seed + ":hamletciv:" + key), 1)
		for k in houses.keys():
			if k.contains("@s") and not blive.has(k):
				houses.erase(k)
				civs = civs.filter(func(cv): return cv.key != k)


## The provinces where townsfolk hide: occupied, a battle, or an army hostile to the province's owner standing there.
static func danger_provs(g: Game) -> Dictionary:
	var out := {}
	for p in g.occ:
		out[p] = true
	for b in g.battles:
		out[b.prov] = true
	for u in g.units:
		if u.kind != "army" or out.has(u.prov):
			continue
		var o := g.nation_of(u.prov)
		if o > 0 and g.troop_count(u) > 0 and g.hostile(u.owner, o):
			out[u.prov] = true
	return out


func _target(g: Game, cv: Dictionary) -> void:
	var p: int = cv.prov
	var c: Array = g.G.provs[p].ic
	var r := randf()
	var x: float
	var y: float
	var ex := g.extras_in(p)
	if r < 0.35:
		var hs := _taken(p, "")
		var h: Dictionary = hs[randi() % hs.size()] if not hs.is_empty() else cv.home
		x = c[0] + h.x
		y = c[1] + h.y + 8
	elif r < 0.7 and not ex.is_empty():
		var e: Dictionary = ex[randi() % ex.size()]
		var o: Array = g.bslot_of(p, e.slot)
		x = c[0] + o[0] + (randf() - 0.5) * 30
		y = c[1] + o[1] + 14
	else:
		var st: int = g.buildings[p].stage if g.buildings.has(p) else 0
		var rx := 80.0 if st == 2 else 40.0
		x = c[0] + (randf() - 0.5) * rx * 2
		y = c[1] + (64 if st == 2 else 36) + randf() * 14
	var poly := _pts(g.G.provs[p])
	var k := 0
	while not in_poly(x, y, poly) and k < 10:   # web: clampInto
		x = lerpf(x, c[0], 0.3)
		y = lerpf(y, c[1], 0.3)
		k += 1
	for o in _obstacles(g, p):   # (2026-12-04: never an errand inside a building: to its front instead)
		if _in_ell(x, y, o):
			y = o[1] + o[3] + 4
	cv.tx = x
	cv.ty = y
	cv.erase("wx")
	cv.nd = 0


## The footprints of the buildings in a province (the settlement's and each plot's), as ellipses on the ground.
func _obstacles(g: Game, p: int) -> Array:
	if g.t - _obs_t > 3.0 or g.t < _obs_t:
		_obs.clear()
		_obs_t = g.t
	if _obs.has(p):
		return _obs[p]
	var c: Array = g.G.provs[p].ic
	var out := []
	if g.buildings.has(p):
		var st: int = g.buildings[p].stage
		out.append([c[0], c[1] - (14.0 if st == 2 else 6.0), 104.0 if st == 2 else 50.0, 50.0 if st == 2 else 26.0])
	for e in g.extras_in(p):
		var o: Array = g.bslot_of(p, e.slot)
		out.append([c[0] + o[0], c[1] + o[1] - 4.0, 34.0, 18.0])
	_obs[p] = out
	return out


static func _in_ell(x: float, y: float, o: Array) -> bool:
	var dx: float = (x - o[0]) / o[2]
	var dy: float = (y - o[1]) / o[3]
	return dx * dx + dy * dy < 1.0


## Whether the walk a→b crosses the ellipse o.
static func _crosses(ax: float, ay: float, bx: float, by: float, o: Array) -> bool:
	var a := Vector2((ax - o[0]) / o[2], (ay - o[1]) / o[3])
	var b := Vector2((bx - o[0]) / o[2], (by - o[1]) / o[3])
	var ab := b - a
	var tt := clampf(-a.dot(ab) / maxf(ab.length_squared(), 1e-6), 0.0, 1.0)
	return (a + ab * tt).length() < 1.0


## A corner to walk by so the walk to (tx, ty) goes round the first building in its way, or null.
func _detour(g: Game, cv: Dictionary, tx: float, ty: float):
	for o in _obstacles(g, cv.prov):
		if _in_ell(cv.x, cv.y, o) or not _crosses(cv.x, cv.y, tx, ty, o):
			continue
		var best = null
		var bl := INF
		for w in [Vector2(o[0] - o[2] - 6, o[1] + o[3] * 0.4), Vector2(o[0] + o[2] + 6, o[1] + o[3] * 0.4), Vector2(o[0], o[1] + o[3] + 6)]:
			if _crosses(cv.x, cv.y, w.x, w.y, o) or _crosses(w.x, w.y, tx, ty, o):
				continue
			var l: float = Vector2(cv.x, cv.y).distance_to(w) + w.distance_to(Vector2(tx, ty))
			if l < bl:
				bl = l
				best = w
		if best == null:   # (round the front corner, then on)
			best = Vector2(o[0] + (o[2] + 6) * (1 if tx > o[0] else -1), o[1] + o[3] + 6)
		return best
	return null


## Townsfolk go about their errands; when danger comes they run indoors (web: content.js stepTowns)
func step(g: Game, shown: bool) -> void:
	var dt := 0.0 if last_t < 0 else clampf(g.t - last_t, 0.0, 0.5)
	last_t = g.t
	if dt <= 0:
		return
	# 0.19.7: where danger is, worked out once a frame (it was asked for every townsperson, each time going through
	# every battle and every unit: late in a game, most of the frame)
	var danger := danger_provs(g)
	for cv in civs:
		if g.t < cv.born:
			continue
		var c: Array = g.G.provs[cv.prov].ic
		if danger.has(cv.prov):
			if cv.get("inside", false):
				continue
			var hx: float = c[0] + cv.home.x
			var hy: float = c[1] + cv.home.y + 6
			if not shown or not g.visible.has(cv.prov):
				cv.inside = true
				cv.x = hx
				cv.y = hy
				continue
			var d := Vector2(hx - cv.x, hy - cv.y)
			var stp := CIV_SPEED * 3 * dt
			if d.length() <= stp:
				cv.x = hx
				cv.y = hy
				cv.inside = true
				cv.moving = false
				cv.tx = null
			else:
				cv.x += d.x / d.length() * stp
				cv.y += d.y / d.length() * stp
				cv.moving = true
				cv.running = true
				cv.dir = -1 if d.x < 0 else 1
			continue
		if cv.get("inside", false):
			cv.inside = false
			cv.running = false
			cv.tx = null
			cv.wait = 0.4 + randf() * 3
		cv.running = false
		if not shown or not g.visible.has(cv.prov):
			continue
		if cv.wait > 0:
			cv.wait -= dt
			cv.moving = false
			if cv.wait <= 0:
				_target(g, cv)
			continue
		if cv.tx == null:
			_target(g, cv)
		if not cv.has("wx"):   # (2026-12-04: round the buildings, not over them; at most 4 corners an errand)
			var w = _detour(g, cv, cv.tx, cv.ty) if cv.get("nd", 0) < 4 else null
			cv.nd = cv.get("nd", 0) + (1 if w != null else 0)
			cv.wx = w.x if w != null else null
			cv.wy = w.y if w != null else null
		var gx: float = cv.wx if cv.wx != null else cv.tx
		var gy: float = cv.wy if cv.wx != null else cv.ty
		var d := Vector2(gx - cv.x, gy - cv.y)
		var stp := CIV_SPEED * dt
		if d.length() <= stp and cv.wx != null:   # (at the corner: on to the errand, round the next building if any)
			cv.x = gx
			cv.y = gy
			cv.erase("wx")
		elif d.length() <= stp:
			cv.x = cv.tx
			cv.y = cv.ty
			cv.tx = null
			cv.erase("wx")
			cv.wait = 1.5 + randf() * 4.5
			cv.moving = false
		else:
			cv.x += d.x / d.length() * stp
			cv.y += d.y / d.length() * stp
			cv.moving = true
			cv.dir = -1 if d.x < 0 else 1


## A house popping up a moment after it is born (web: content.js drawHouse). Not yet born: not drawn (the formula
## grows without bound for a negative age, which drew an outpost's hamlet huge for its first second).
static func _pop(a: float) -> float:
	if a < 0.0:
		return 0.0
	return maxf(0.01, 1 - exp(-a * 7) * cos(a * 15)) if a < 1.2 else 1.0


func draw_houses(g: Game, vr := Rect2(-1e9, -1e9, 2e9, 2e9)) -> void:
	for key in houses:
		for h in houses[key]:
			var p: int = h.prov
			if not g.visible.has(p):
				continue
			var c: Array = g.G.provs[p].ic
			if not vr.has_point(Vector2(c[0] + h.x, c[1] + h.y)):
				continue
			var b = g.buildings.get(p)
			var rc: String = g.race(b.owner) if b != null else "realm"
			# two houses in three wear their owner's color on the roof (web: content.js drawHouse); a Woodling home's
			# third wears the nation's accent color on its leaves instead (0.19.1: so the tree houses stand out from trees)
			var roof := ""
			if b != null and int(h.n) % 3 != 2:
				roof = "_r" + str(g.player_info(b.owner).color).trim_prefix("#").to_lower()
			elif b != null and rc == "wood":
				roof = "_a" + g.secondary_of(b.owner).to_html(false).to_lower()
			var sp = Art.race_sprite("houses", rc, "house_v%d%s.png" % [h.v, roof])
			if sp == null and roof.begins_with("_a"):   # (an accent color outside the palette: the main color)
				sp = Art.race_sprite("houses", rc, "house_v%d_r%s.png" % [h.v, str(g.player_info(b.owner).color).trim_prefix("#").to_lower()])
			if sp == null:
				sp = Art.race_sprite("houses", rc, "house_v%d.png" % h.v)
			var k := _pop(g.t - h.born)
			if sp != null and k > 0.0:
				Art.draw(v, sp, Vector2(c[0] + h.x, c[1] + h.y), k)


func draw_civs(g: Game, t: float, vr := Rect2(-1e9, -1e9, 2e9, 2e9)) -> void:
	if not folk_ready():
		return
	for cv in civs:
		if cv.get("inside", false) or not g.visible.has(cv.prov) or g.t < cv.born:
			continue
		if cv.has("x") and not vr.has_point(Vector2(cv.x, cv.y)):
			continue
		_civ(g, cv, t)


## One townsperson, from the baked pictures (0.19.8: they were drawn shape by shape, a dozen shapes each).
## web: content.js drawCiv
func _civ(g: Game, cv: Dictionary, t: float) -> void:
	var age: float = g.t - cv.born
	var s := maxf(0.01, 1 - exp(-age * 8) * cos(age * 14)) if age < 0.8 else 1.0
	var ph: float = t * (18 if cv.get("running", false) else 9) + cv.ph
	var rc: String = g.race(g.nation_of(cv.prov)) if g.nation_of(cv.prov) >= 0 else "realm"
	var k := int(floor(cv.ph * 7))
	var look := {}
	if rc == "wood":
		look = {"skin": Color(WD_SKIN[k % WD_SKIN.size()]), "tunic": Color(WD_CIV_TUNIC[int(floor(cv.ph * 11)) % WD_CIV_TUNIC.size()]),
			"hair": Color(WD_CIV_HAIR[int(floor(cv.ph * 13)) % WD_CIV_HAIR.size()])}
	elif rc == "swamp":
		var swc := Color(SW_CIV[k % SW_CIV.size()])
		look = {"skin": swc, "tunic": swc.darkened(0.28), "sack": cv.get("sack", false)}
	else:
		look = {"skin": cv.skin, "tunic": cv.col, "hat": cv.hat, "sack": cv.get("sack", false)}
	draw_folk(v, rc, Vector2(cv.x, cv.y), int(cv.get("dir", 1)), s, cv.get("moving", false), ph, look)


# --- townsfolk pictures (0.19.8) -----------------------------------------------------------------------------------
# tools/art/bake_code_art.gd draws each part of a townsperson once (bake_folk_part, below) into
# assets/art/townsfolk/<race>/: the legs in 8 walking frames and standing, then the body parts, the colored ones in
# white so the game tints them (a tunic in any color is one picture). At load they go into one texture, so the
# renderer draws every townsperson on the screen in one go. Travelers use them too.

const FOLK_SCALE := 4.0      # picture pixels per world unit
const FOLK_FRAMES := 8       # walking frames
const FOLK_PARTS := {
	"realm": ["tunic", "sack", "head", "hat_straw", "hat_hood"],
	"swamp": ["tunic", "sack", "head", "eye"],
	"wood": ["hair", "tunic", "head", "eye"],
}
static var folk_atlas: ImageTexture
static var folk_at := {}     # "race/file" -> {r: Rect2 (atlas pixels), ax, ay}


## The legs' frame and how far the body bobs (world units) at walking phase ph; frame -1 is standing.
static func folk_frame(moving: bool, ph: float) -> Array:
	if not moving:
		return [-1, 0.0]
	var f := int(fposmod(ph, TAU) / TAU * FOLK_FRAMES) % FOLK_FRAMES
	return [f, -absf(sin(f * TAU / FOLK_FRAMES)) * 1.1]


## Draws one townsperson of race rc standing at `at`, facing dir (1 right, -1 left), at size s. look: skin, tunic,
## hair (Woodlings), hat ("", "straw", "hood"; Realmlings), sack.
static func draw_folk(ci: CanvasItem, rc: String, at: Vector2, dir: int, s: float, moving: bool, ph: float, look: Dictionary) -> void:
	if _draw_px_folk(ci, rc, at, dir, s, moving, ph, look):
		return
	if not folk_ready():
		return
	var fb := folk_frame(moving, ph)
	var sy := 1.22 if rc == "wood" else 1.0
	var bob: float = fb[1] * sy * s
	var sx := -1.0 if dir < 0 else 1.0
	_folk_part(ci, rc, "legs_stand" if fb[0] < 0 else "legs_f%d" % fb[0], at, sx, s, 0.0, Color.WHITE)
	if rc == "wood":
		_folk_part(ci, rc, "hair", at, sx, s, bob, look.hair)
		_folk_part(ci, rc, "tunic", at, sx, s, bob, look.tunic)
		_folk_part(ci, rc, "head", at, sx, s, bob, look.skin)
		_folk_part(ci, rc, "eye", at, sx, s, bob, Color.WHITE)
		return
	_folk_part(ci, rc, "tunic", at, sx, s, bob, look.tunic)
	if look.get("sack", false):
		_folk_part(ci, rc, "sack", at, sx, s, bob, Color.WHITE)
	_folk_part(ci, rc, "head", at, sx, s, bob, look.skin)
	if rc == "swamp":
		_folk_part(ci, rc, "eye", at, sx, s, bob, Color.WHITE)
	elif look.get("hat", "") == "straw":
		_folk_part(ci, rc, "hat_straw", at, sx, s, bob, Color.WHITE)
	elif look.get("hat", "") == "hood":
		_folk_part(ci, rc, "hat_hood", at, sx, s, bob, look.tunic)


## Pixel-art townsfolk (0.19.7): assets/art/townsfolk/<race>/px_sheet.png holds the walking frames (columns) of
## each color variant (rows: skin tone x clothes, tools/art/folk_sheets.py). A townsperson keeps one variant, picked
## from the colors he was given. False when the race has no sheet (then the older parts are drawn).
static var _px_folk := {}
static func _draw_px_folk(ci: CanvasItem, rc: String, at: Vector2, dir: int, s: float, moving: bool, ph: float, look: Dictionary) -> bool:
	if not _px_folk.has(rc):
		_px_folk[rc] = Art.get_sprite("townsfolk", rc, "px_sheet.png")
		if _px_folk[rc] != null:
			var m: Dictionary = (JSON.parse_string(FileAccess.get_file_as_string("res://assets/art/townsfolk/%s/manifest.json" % rc)) as Dictionary).images["px_sheet.png"]
			_px_folk[rc].merge(m)
	var sp = _px_folk[rc]
	if sp == null:
		return false
	var nf := int(sp.frames)
	var f := int(fposmod(ph, TAU) / TAU * nf) % nf if moving else 0
	var vi := absi(hash(str(look.get("skin", "")) + str(look.get("tunic", "")) + str(look.get("hair", "")) + str(look.get("hat", "")))) % int(sp.variants)
	var k: float = s / float(sp.scale)
	var fw: float = sp.fw
	var fh: float = sp.fh
	var sx := -1.0 if dir < 0 else 1.0
	ci.draw_set_transform(at, 0.0, Vector2(sx * k, k))
	ci.draw_texture_rect_region(sp.tex, Rect2(-float(sp.ax), -float(sp.ay), fw, fh), Rect2(f * fw, vi * fh, fw, fh))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	return true


static func _folk_part(ci: CanvasItem, rc: String, file: String, at: Vector2, sx: float, s: float, dy: float, col: Color) -> void:
	var e = folk_at.get(rc + "/" + file + ("<" if sx < 0 else ""))   # (walking left: the mirrored copy)
	if e == null:
		return
	var k := s / FOLK_SCALE
	var r: Rect2 = e.r
	ci.draw_texture_rect_region(folk_atlas, Rect2(at.x - e.ax * k, at.y - e.ay * k + dy, r.size.x * k, r.size.y * k), r, col)


## Puts every townsfolk picture into one texture, once. False when the pictures are missing.
static func folk_ready() -> bool:
	if folk_atlas != null:
		return true
	if folk_at.has("_missing"):
		return false
	var imgs := []
	for rc in FOLK_PARTS:
		var files: Array = ["legs_stand"] + range(FOLK_FRAMES).map(func(i): return "legs_f%d" % i) + FOLK_PARTS[rc]
		for f in files:
			var sp = Art.get_sprite("townsfolk", rc, f + ".png")
			if sp == null:
				continue
			var im: Image = sp.tex.get_image()
			if im == null:
				continue
			if im.is_compressed():
				im.decompress()
			im.convert(Image.FORMAT_RGBA8)
			imgs.append([rc + "/" + f, im, sp.ax, sp.ay])
			var mir := im.duplicate()   # facing left
			mir.flip_x()
			imgs.append([rc + "/" + f + "<", mir, im.get_width() - sp.ax, sp.ay])
	if imgs.is_empty():
		folk_at["_missing"] = true
		return false
	const W := 1024
	const PAD := 4
	var x := 0
	var y := 0
	var row_h := 0
	var spots := {}
	for e in imgs:
		var im: Image = e[1]
		if x + im.get_width() + PAD > W:
			x = 0
			y += row_h + PAD
			row_h = 0
		spots[e[0]] = Vector2i(x, y)
		x += im.get_width() + PAD
		row_h = maxi(row_h, im.get_height())
	var h := 1
	while h < y + row_h:
		h *= 2
	var big := Image.create(W, h, false, Image.FORMAT_RGBA8)
	for e in imgs:
		var im: Image = e[1]
		big.blit_rect(im, Rect2i(Vector2i.ZERO, im.get_size()), spots[e[0]])
		folk_at[e[0]] = {"r": Rect2(Vector2(spots[e[0]]), Vector2(im.get_size())), "ax": e[2], "ay": e[3]}
	big.generate_mipmaps()
	folk_atlas = ImageTexture.create_from_image(big)
	return true


# --- the drawing the townsfolk pictures are baked from (tools/art/bake_code_art.gd); the game doesn't call it ---

## The pictures to bake: [{cat, race, file, scale, rect (world units round the feet), paint: Callable(ci)}].
static func bake_jobs(out: Array) -> void:
	for rc in FOLK_PARTS:
		var parts: Array = ["legs_stand"] + range(FOLK_FRAMES).map(func(i): return "legs_f%d" % i) + FOLK_PARTS[rc]
		for part in parts:
			out.append({"cat": "townsfolk", "race": rc, "file": part + ".png", "scale": FOLK_SCALE,
				"rect": Rect2(-12, -26, 24, 30), "paint": bake_folk_part.bind(rc, part)})


## One part of a townsperson of race rc, at the feet (0, 0), facing right, at walking phase 0 of its frame. The parts
## the game tints are white. (This was content.js drawCiv, drawn every frame until 0.19.8.)
static func bake_folk_part(ci: CanvasItem, rc: String, part: String) -> void:
	var sx := 0.88 if rc == "wood" else 1.0
	var sy := 1.22 if rc == "wood" else 1.0
	var P := func(x: float, y: float) -> Vector2: return Vector2(x * sx, y * sy) * CK
	var W := Color.WHITE
	if part.begins_with("legs_"):
		var sw := 0.0
		var bob := 0.0
		if part != "legs_stand":
			var ph := int(part.trim_prefix("legs_f")) * TAU / FOLK_FRAMES
			sw = sin(ph) * 2.2
			bob = -absf(sin(ph)) * 1.1
		_bake_ell(ci, Vector2(0, 0.6), 4.6, 1.8, Color(0.11, 0.1, 0.13, 0.22), false)
		for lx in [[-1.4, sw], [1.4, -sw]]:
			ci.draw_line(P.call(lx[0], -4.6 + bob), P.call(lx[0] + lx[1], 0), OL, 2.8)
			ci.draw_line(P.call(lx[0], -4.6 + bob), P.call(lx[0] + lx[1], 0), Color("#5b4a3a"), 1.4)
		return
	if rc == "wood":
		match part:
			"hair": _bake_ell(ci, P.call(0, -11), 3.8 * CK * sx, 3.6 * CK * sy, W)
			"tunic": _bake_ell(ci, P.call(0, -7.4), 3 * CK * sx, 4.2 * CK * sy, W)
			"head":
				for e in [-1, 1]:
					ci.draw_colored_polygon(PackedVector2Array([P.call(e * 1.8, -12.6), P.call(e * 4.4, -17.4), P.call(e * 2.2, -14.6)]), W)
				_bake_ell(ci, P.call(0, -13.6), 2.4 * CK * sx, 3 * CK * sy, W)
			"eye": ci.draw_rect(Rect2(P.call(0.5, -13.8), Vector2(CK, 0.9 * CK)), Color("#b26cff"))
		return
	var off := Vector2(0.8, 1.2) if rc == "swamp" else Vector2.ZERO   # a Swampling stoops a little
	match part:
		"tunic": _bake_ell(ci, P.call(off.x, -7.6 + off.y), 3.5 * CK, 4.2 * CK, W)
		"sack": _bake_ell(ci, P.call(3.6 + off.x, -6.4 + off.y), 2.2 * CK, 2.2 * CK, Color("#c99560"))
		"head":
			if rc == "swamp":
				for e in [-1, 1]:
					ci.draw_colored_polygon(PackedVector2Array([P.call(e * 1.6 + off.x, -14 + off.y), P.call(e * 5 + off.x, -15.6 + off.y), P.call(e * 1.8 + off.x, -12.4 + off.y)]), W)
			_bake_ell(ci, P.call(off.x, -13.4 + off.y), 2.6 * CK, 2.6 * CK, W)
		"eye": ci.draw_rect(Rect2(P.call(0.6 + off.x, -14.2 + off.y), Vector2(CK, CK)), Color("#ff3b2f"))
		"hat_straw": _bake_ell(ci, P.call(0, -15), 4.2 * CK, 1.3 * CK, Color("#e8cf7a"))
		"hat_hood": _bake_ell(ci, P.call(0, -14.4), 3 * CK, 1.6 * CK, W)


# a filled oval, with the ink outline unless `ink` is false
static func _bake_ell(ci: CanvasItem, c: Vector2, rx: float, ry: float, col: Color, ink := true) -> void:
	var pts := PackedVector2Array()
	for i in 18:
		var a := TAU * i / 18
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	ci.draw_colored_polygon(pts, col)
	if ink:
		pts.append(pts[0])
		ci.draw_polyline(pts, OL, 1.3)
