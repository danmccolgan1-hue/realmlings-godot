class_name MapEffects
extends RefCounted
## Battle and spell effects on the map. Draws only.
## - Battles: the melee in the middle of the province, each side's soldiers swinging at the other with slash arcs,
##   dust, crossed swords over it, and the strength bar under it; the blows (−n) and falling soldiers; arrows from
##   forts with Arrowslits. web: game.js drawBattle / drawBattleBar / drawBattleFx, govtech.js drawArrows
## - Magic: forest paths and tunnels, the stasis trap, the casting circle under a casting Mage (with its progress),
##   Shockwave and Earthquake casting rings, the moment they strike, stasis bubbles and Mending's pluses.
##   web: magic.js drawMagic, gpc.js drawQuakes / drawSpellFx / dustPuff

const PixBars := preload("res://scripts/view/pix_bars.gd")   # (0.47.21)
const OL := Color("#1d1a22")
const UKK := 1.5
const UK := 1.0
const SHOCK_K := 304.0 / 256.0   # 0.39.0: the Shockwave strip's frames are 304 wide now (each ring whole and centered), not 256
const SCHOOL_COL := {"life": Color("#3fa34d"), "death": Color("#6b3fa0"), "arcane": Color("#3a6fd8"), "pyro": Color("#e8552a"), "elemental": Color("#2a9fd6")}

var v: MapView
var shown_f := {}   # battle province -> how full its strength bar is drawn (0.19.6: kept here, not in the battle)
var _hatch := {}     # province -> its hatching lines (0.19.7: occupied provinces), worked out once per map
var _hatch_world = null


func _init(view: MapView) -> void:
	v = view


func _z() -> float:
	var c := v.get_viewport().get_camera_2d()
	return c.zoom.x if c else 1.0


func _font() -> Font:
	return v.font if v.font else ThemeDB.fallback_font


func _school_col(g: Game, o: int) -> Color:
	var sc = g.current_school() if o == Game.LOCAL else (g.nations[o].get("school") if g.nations.has(o) else null)
	if sc == null:
		sc = "arcane"
	var S: Dictionary = GameData.c("SCHOOLS")
	return Color(S[sc].color) if S.has(sc) else SCHOOL_COL.get(sc, Color("#3a6fd8"))


func _oval(c: Vector2, rx: float, ry: float, col: Color, w: float, a0 := 0.0, a1 := TAU, n := 40) -> void:
	var pts := PackedVector2Array()
	for k in n + 1:
		var a := a0 + (a1 - a0) * k / n
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	v.draw_polyline(pts, col, w, true)


func _disc(c: Vector2, rx: float, ry: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for k in 32:
		var a := TAU * k / 32
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	v.draw_colored_polygon(pts, col)


# a soft radial glow: rings of falling alpha (stands in for the canvas's radial gradients)
func _glow(c: Vector2, r: float, ry_k: float, cols: Array, alpha: float) -> void:
	var n := 10
	for i in n:
		var f := 1.0 - float(i) / n
		var col: Color = cols[0].lerp(cols[1], 1 - f) if cols.size() == 2 else cols[0]
		col.a *= alpha * (1.0 / n) * 2.2
		_disc(c, r * f, r * f * ry_k, col)


# --- under the units ------------------------------------------------------------------------------------------

func draw_under(g: Game, t: float) -> void:
	_race_magic_under(g, t)
	_occupied(g)
	var V: Array = g.world.vertices
	# forest paths and tunnels (web: magic.js drawMagic)
	for i in g.paths:
		var e: Dictionary = g.world.edges[int(i)]
		if not g.explored.has(e.a) and not g.explored.has(e.b):
			continue
		var a := Vector2(V[e.v[0]][0], V[e.v[0]][1])
		var b := Vector2(V[e.v[1]][0], V[e.v[1]][1])
		var m := (a + b) / 2
		var ang := (b - a).angle()
		if g.paths[i] == "bridge":   # 2026-12-06: a wooden bridge across the river (0.47.21: Daniel's pictures)
			_bridge_art(m, ang, 1.0)
		else:   # 0.47.21: the forest path's leafy opening; the Underground Passage's mouth in the rock
			# 0.47.21: turned to the way you cross (of Daniel's directions the nearest whose mouth shows), the path in the
			# colors of the trees it opens
			var way := Vector2.from_angle(ang + PI / 2)
			if way.y < 0:
				way = -way
			var off := rad_to_deg(atan2(way.x, way.y))   # (0: straight down the screen; above 0: to the right)
			var turn := "front" if absf(off) < 22.5 else "side" if absf(off) > 67.5 else "right" if off > 0 else "left"
			var kind := "passage"
			if g.paths[i] == "forest":
				var wet: bool = g.world.provinces[e.a].terrain == "swamp" or g.world.provinces[e.b].terrain == "swamp"
				var bog := wet and ("bog" in [str(g.variant_of(e.a)), str(g.variant_of(e.b))])
				kind = "forest_palms" if str(e.get("style", "")) == "palms" else "forest_mangrove" if bog else "forest_swamp" if wet else "forest_wood"
			var ps = Art.get_sprite("marks", "common", "%s_%s.png" % [kind, turn])
			if ps != null:
				_disc(m + Vector2(0, 24), float(ps.ax) / float(ps.scale) * 0.9, 7, Color(0, 0, 0, 0.2))
				Art.draw(v, ps, m + Vector2(0, 29))
	for u in g.units:   # bridges being built: the planks go down one by one (web: v99.js drawMagic)
		var bu = u.get("build")
		if bu == null or bu.type != "bridge" or not (g.explored.has(int(bu.prov)) or g.explored.has(int(bu.to))):
			continue
		var ri := g.river_edge(int(bu.prov), int(bu.to))
		if ri < 0:
			continue
		var re: Dictionary = g.world.edges[ri]
		var ra := Vector2(V[re.v[0]][0], V[re.v[0]][1])
		var rb := Vector2(V[re.v[1]][0], V[re.v[1]][1])
		_bridge_art((ra + rb) / 2, (rb - ra).angle(), clampf((g.t - float(bu.t0)) / float(bu.dur), 0.0, 1.0))
	# the stasis trap (web: S.trap)
	if g.trap != null and g.visible.has(g.trap.prov):
		var c: Array = g.G.provs[g.trap.prov].ic
		var at := Vector2(c[0] + 60, c[1] + 120)
		v._dashes(_oval_pts(at, 26, 13, t * 0.5), 4.0, Color(0.31, 0.67, 1, 0.8), 8.0, 6.0, 0.0)
		for k in 6:
			var q := k * PI / 3 + t * 0.5
			v.draw_circle(at + Vector2(cos(q) * 26, sin(q) * 13), 3.5, Color("#bfe3ff"))
	for u in g.units:
		if u.get("cast") != null and (u.owner == Game.LOCAL or g.visible.has(u.prov)):
			_cast_circle(g, u, t)
		if u.get("quake") and (u.owner == Game.LOCAL or g.visible.has(u.prov)):
			_quake_ring(g, u, t)


func _oval_pts(c: Vector2, rx: float, ry: float, rot := 0.0) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for k in 41:
		var a := TAU * k / 40 + rot
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	return pts


# web: magic.js drawMagic (GC08): a bright casting circle on the ground, two rings of runes turning opposite ways,
# motes rising, and the cast's progress over the caster
func _cast_circle(g: Game, u: Dictionary, t: float) -> void:
	var K := UKK
	var long: bool = not is_finite(u.cast.dur) or u.cast.dur >= 30
	var col := _school_col(g, u.owner)
	var r := 26.0 * K * (1.25 if long else 1.0)   # (2026-12-06: round the Mage himself, in an army too)
	var pulse := 1 + sin(t * 3) * 0.05
	var ms: Vector2 = v.mage_spot(u)
	var c := Vector2(ms.x, ms.y + 2)
	var sy := 0.42
	if Art.fx(v, "cast_circle", c, int(t * 6), r * 2.4 * pulse, col.lightened(0.25)):   # 0.19.7: pixel art
		_glow(c, r * 1.25, sy, [col, Color(1, 1, 1, 0)], 0.3)
		for k in 3:
			var f2 := fposmod(t * 0.6 + k / 3.0, 1.0)
			Art.fx(v, "glint", Vector2(c.x + cos(k * 2.1 + t) * r * 0.7, c.y - f2 * 40 * K), int(t * 8) + k, 9 * K, Color(col.lightened(0.4), 1 - f2))
		return
	_glow(c, r * 1.25, sy, [col, Color(1, 1, 1, 0)], 0.42 + sin(t * 4) * 0.08)
	_oval(c, r * pulse, r * pulse * sy, OL, 9)
	_oval(c, r * pulse, r * pulse * sy, col, 5)
	_oval(c, r * pulse, r * pulse * sy, Color(1, 1, 1, 0.8), 1.6)
	var ring := PackedVector2Array()
	for k in 49:
		var a := TAU * k / 48 + t * 1.2
		ring.append(c + Vector2(cos(a) * r * 0.72, sin(a) * r * 0.72 * sy))
	v._dashes(ring, 3.0, col, 10.0, 7.0, 0.0)
	for k in 6:
		var q := k * PI / 3 + t * 1.2
		var p := c + Vector2(cos(q) * r * 0.86, sin(q) * r * 0.86 * sy)
		v.draw_line(p + Vector2(-4, -2), p + Vector2(4, 2), Color.WHITE, 2.4, true)
		v.draw_line(p + Vector2(4, -2), p + Vector2(-4, 2), Color.WHITE, 2.4, true)
		v.draw_line(p + Vector2(0, -2.5), p + Vector2(0, 2.5), Color.WHITE, 2.4, true)
	var tri := PackedVector2Array()
	for k in 4:
		var q := k * TAU / 3 - t * 0.8
		tri.append(c + Vector2(cos(q) * r * 0.72, sin(q) * r * 0.72 * sy))
	v.draw_polyline(tri, Color(col, 0.8), 2.0, true)
	for k in 6:   # motes rising from the circle
		var f := fposmod(t * 0.6 + k / 6.0, 1.0)
		var q := k * 1.7 + t * 0.4
		v.draw_circle(Vector2(c.x + cos(q) * r * 0.8, c.y + sin(q) * r * 0.32 - f * 46 * K), 2.6 * K, Color(col, 0.85 * (1 - f)))


func _progress_dot(at: Vector2, f: float, col: Color) -> void:
	var K := UKK
	v.draw_circle(at, 10 * K, Color(0.98, 0.945, 0.86, 0.95))
	v.draw_arc(at, 10 * K, -PI / 2, -PI / 2 + f * TAU, 24, col, 4.5 * K, true)
	v.draw_arc(at, 10 * K, 0, TAU, 24, OL, 1.8, true)


# web: gpc.js drawQuakes: a dashed ring that shakes while a Shockwave or Earthquake is cast; Shockwave ripples outward
func _quake_ring(g: Game, u: Dictionary, t: float) -> void:
	var K := UKK
	var T: float = u.quake.get("T", 30.0)
	var col := Color("#8a6a3a") if u.quake.kind == "quake" else Color("#6f8fc9")
	var r := (40.0 if u.kind == "army" else 26.0) * K
	var f := minf(1.0, (g.t - u.quake.t0) / T)
	var shake := sin(t * 40) * 1.5
	var c := Vector2(u.x + shake, u.y)
	var pts := _oval_pts(c, r, r * 0.45)
	v._dashes(pts, 6.0, OL, 6.0, 6.0, 0.0)
	v._dashes(pts, 4.0, col, 6.0, 6.0, 0.0)
	if u.quake.kind == "shock" and Art.fx_info("shockwave") != null:
		for k in 2:
			var w := fposmod(t * 0.8 + k * 0.5, 1.0)
			Art.fx(v, "shockwave", c, int(w * 6), r * 3.0 * SHOCK_K, Color(1, 1, 1, 1 - w * 0.5))
	elif u.quake.kind == "shock":
		for k in 2:
			var w := fposmod(t * 0.8 + k * 0.5, 1.0)
			_oval(c, r * (1 + w * 1.6), r * (1 + w * 1.6) * 0.45, Color(col, 1 - w), 3.0)
	if u.quake.kind == "quake" and sin(t * 1.7 + u.id) > 0.92:
		_dust(Vector2(u.x + sin(t * 13) * 30 * K, u.y + 6 * K), 14 * K, 0.5)
	# (2026-12-06: its progress is a bar over the caster, MapView._cast_bar)


# web: gpc.js dustPuff
func _dust(at: Vector2, r: float, a: float) -> void:
	if Art.fx(v, "dust", at + Vector2(0, -r * 0.4), 2 + int(at.x * 0.37 + at.y) % 2, r * 3.2, Color(1, 1, 1, a)):   # 0.19.7: pixel art
		return
	for k in 4:
		_disc(at + Vector2((k - 1.5) * r * 0.7, -(k % 2) * r * 0.4), r * (0.7 + (k % 3) * 0.2), r * 0.5, Color(Color("#c8b28a") if k % 2 else Color("#b39a70"), a))


# --- battles -----------------------------------------------------------------------------------------------------

# web: game.js battleFigures: up to 6 soldiers standing for a side, shared out by kind
## The armies whose soldiers get battle figures: a boss fights as itself, in its own picture (0.42.1).
static func fighters(armies: Array) -> Array:
	return armies.filter(func(a): return a.get("boss") == null)


static func battle_figures(armies: Array) -> Array:
	var kinds := {}
	var total := 0
	for a in armies:
		for k in a.troops:
			kinds[k] = kinds.get(k, 0) + a.troops[k]
			total += a.troops[k]
	var shown := mini(6, total)
	var ks := kinds.keys()
	ks.sort_custom(func(x, y): return kinds[x] > kinds[y])
	var out := []
	for k in ks:
		var n := maxi(1, roundi(float(shown) * kinds[k] / maxf(1, total)))
		for i in n:
			if out.size() < shown:
				out.append(k)
	return out


func _sides(g: Game, b: Dictionary) -> Dictionary:
	var sides := {}
	for a in g.units:
		if a.kind == "army" and is_same(a.get("battle"), b) and not a.get("retreating", false):
			if not sides.has(a.owner):
				sides[a.owner] = []
			sides[a.owner].append(a)
	return sides


# web: game.js drawBattle: the melee
func draw_battle(g: Game, b: Dictionary, t: float) -> void:
	var bc := g.battle_center(b.prov)
	var cx: float = bc[0]
	var cy: float = bc[1]
	var sides := _sides(g, b)
	var order: Array = (b.get("order") if b.get("order") != null else sides.keys()).filter(func(o): return sides.has(o))
	for k in 5:   # dust in the middle of the melee
		var f := fposmod(t * 0.7 + k / 5.0, 1.0)
		if not Art.fx(v, "dust", Vector2(cx + sin(k * 2.3 + t) * 22, cy - 4 - f * 18), int(f * 6), 34 + f * 14, Color(1, 1, 1, 0.8)):
			v.draw_circle(Vector2(cx + sin(k * 2.3 + t) * 22, cy - 4 - f * 18), 8 + f * 12, Color("#e9dcc0", 0.35 * (1 - f)))
	var all := []
	if Duel.ON:   # 0.43.0: the battle's own lines, 12 wide, and the back rows (none yet: nothing, 0.43.2)
		all = _line_figs(g, b, sides, cx, cy, t) if b.get("ln") is Dictionary else []
		order = []
	for i in order.size():
		var o: int = order[i]
		var dir := -1 if i == 0 else 1
		# 0.42.1: a boss fights as itself (its own big picture on the map), so it gets no battle figure: it has no
		# soldier art, and the figure fell back to a Realmling's (Daniel saw one fighting beside the Scarab Army)
		var figs := battle_figures(fighters(sides[o]))
		for j in figs.size():
			var row := j % 3
			var col := j / 3
			var bx := cx + dir * (30 + col * 24 + (8 if row == 1 else 0)) * sqrt(UKK)
			var by := cy - 14 + row * 15 * sqrt(UKK)
			var ph := j * 1.37 + o * 2.1
			var swing := pow(maxf(0, sin(t * 3.2 + ph)), 6)
			var hit_age: float = g.t - b.get("hits", {}).get(o, -9.0)
			var shake := sin(hit_age * 80) * 2.5 if hit_age < 0.25 else 0.0
			all.append({"k": figs[j], "o": o, "dir": dir, "x": bx - dir * swing * 20 + shake, "y": by, "swing": swing, "u": sides[o][0] if not sides[o].is_empty() else {}, "ph": ph, "row": row})
	all.sort_custom(func(p, q): return p.y < q.y)
	for f in all:
		if f.get("blk", false):   # (0.43.0: a shield block's flash)
			_glow(Vector2(f.x - f.dir * 8, f.y - 14), 7, 1.0, [Color(1, 1, 0.85), Color(1, 1, 0.85, 0)], 0.8)
		_disc(Vector2(f.x, f.y + 2), 12, 4.5, Color(Color(str(g.player_info(Art.worn_by(f.u, int(f.o))).color)), 0.28))
		var frc := g.race(int(f.o)) if g.is_nation(int(f.o)) else "realm"   # (0.19.7: each side in its own race's art)
		var bl := Art.bandit_look(f.u, frc, str(f.k))   # (0.42.0: gangs of every race)
		frc = bl[0]
		var fk: String = bl[1]
		# 0.39.0: soldiers fight in their hand-drawn walk art (standing, with a small lunge on each blow), as armies
		# march in it; the old single pictures only for what has no walk art (monsters, mages and the like)
		var anim = Art.unit_anim(g, frc, fk) if not fk.begins_with("m-") and not fk.begins_with("b-") else null
		var gear: Dictionary = Art.in_colors(g, Art.unit_gear(g, str(f.gk) if str(f.get("gk", "")) != "" else str(bl[2]), anim), Art.worn_by(f.u, int(f.o))) if anim != null else {}
		if f.get("risen", false):   # (0.44.0: the risen dead; 0.44.2: green / blackish-brown skin where there's a sheet for it)
			gear.mod = Art.GHOUL
			gear.risen = true
		if anim != null and gear.get("walk") != null:
			var lunge := maxf(0.0, (f.swing - 0.55) / 0.45) * 5.0
			Art.draw_unit(v, Art.armored(anim, Art.armor_look(g, fk)), Vector2(f.x - f.dir * lunge, f.y), PI / 2 if f.dir < 0 else -PI / 2,
				false, "", t, 0.0, v._army_mul(fk), 1.0, gear)
		else:
			_battle_old_fig(g, f, frc)
		if f.swing > 0.55:   # a slash arc in front of the attacker
			var s := Vector2(f.x - f.dir * 14, f.y - 16)
			if Art.fx(v, "slash", s, int((f.swing - 0.55) / 0.45 * 3.99), 26, Color.WHITE, f.dir > 0):
				continue
			var a0 := -1.2 if f.dir < 0 else PI + 1.2
			var a1 := 1.2 if f.dir < 0 else PI - 1.2
			v.draw_arc(s, 11, a0, a1, 12, Color(1, 1, 1, (f.swing - 0.55) * 2), 3.2, true)
	for f in all:   # 0.43.0: each soldier's health, over his head
		if f.has("hp"):
			_hp_bar(Vector2(f.x, f.y - _fig_top(str(f.k))), float(f.hp))
			var above := Vector2(f.x, f.y - _fig_top(str(f.k)) - 8)
			if f.get("stun", false):   # 0.47.21: stars over a stunned soldier, swinging round
				var st = Art.get_sprite("marks", "common", "stun.png")
				if st != null:
					Art.draw_xf(v, st, above + Vector2(0, sin(t * 6.0) * 1.0), Vector2(0.75 * (1.0 if int(t * 5.0) % 2 == 0 else -1.0), 0.75))
			if f.get("pop") is Array:   # 0.47.21: a block, a parry, a riposte or a hard blow pops up and fades
				var pa: float = float(f.pop[1]) / POP_T
				var ps = Art.get_sprite("marks", "common", "pop_%s.png" % str(f.pop[0]))
				if ps != null:
					Art.draw(v, ps, above - Vector2(0, 4 + 10 * pa), 0.95 * minf(1.0, 0.5 + pa * 4.0), clampf((1.0 - pa) * 2.0, 0.0, 1.0))
	for f in all:   # 0.43.3: Rock Armor: stones circle every soldier of the army while it holds
		var rk = f.u.get("rock") if f.u is Dictionary else null
		if f.has("hp") and rk is Dictionary and float(rk.hp) > 0:
			for k in 3:
				var q: float = t * 1.6 + k * TAU / 3 + float(f.ph)
				var depth := sin(q)
				var at := Vector2(f.x + cos(q) * 11, f.y - 12 + sin(q) * 5)
				var sh := 0.72 + 0.28 * (depth + 1) / 2
				if not Art.fx(v, "rock_armor", at, (k + int(f.ph * 3)) % 6, 8.0 * (0.85 + 0.15 * depth), Color(sh, sh, sh, 1)):
					v.draw_circle(at, 2.5, Color("#a8a29a"))
	_missiles(g, all, cx, cy, t)
	var bo: Array = (b.get("order") if b.get("order") != null else sides.keys()).filter(func(o): return sides.has(o))
	for o in bo:   # 0.42.7: placeholder boss attacks, until Daniel draws them
		for a in sides[o]:
			if a.get("boss") != null:
				_boss_attack(a, Vector2(cx, cy), t, -1 if _camp_dir(b, int(o), bo) < 0 else 1)
	_battle_marks(cx, cy, t)
	_side_marks(g, b, cx, cy)


const POP_T := 0.6   # seconds a fight sign hangs over a soldier

## The newest thing worth a sign that happened to a soldier in the fight: [which, its age], or null.
static func _pop_of(g: Game, sd: Dictionary):
	var best = null
	for k in [["blk", "block"], ["par", "parry"], ["rip", "riposte"], ["crt", "crit"]]:
		var age: float = g.t - float(sd.get(k[0], -9.0))
		if age >= 0.0 and age < POP_T and (best == null or age < float(best[1])):
			best = [k[1], age]
	return best


## How high over its feet a battle figure's health bar hangs (a monster: over its own picture).
func _fig_top(k: String) -> float:
	var sp = Art.get_sprite("units", "common", Art.unit_file("monster-" + k, "d2")) if k.begins_with("m-") else null
	return float(sp.ay) / float(sp.scale) + 4.0 if sp != null else 33.0


## A soldier's health bar: green, yellow below half, red below a quarter, on a dark strip.
func _hp_bar(at: Vector2, f: float) -> void:
	var w := 12.0
	var h := 2.2
	var r := Rect2(at - Vector2(w / 2, h / 2), Vector2(w, h))
	v.draw_rect(r.grow(0.6), Color(0.08, 0.06, 0.08, 0.85))
	var col := Color("#5fd35a") if f > 0.5 else Color("#f2c53d") if f > 0.25 else Color("#e5493a")
	if f > 0:
		v.draw_rect(Rect2(r.position, Vector2(w * f, h)), col)


## Which side a nation stands on in battle b: -1 left, 1 right.
static func _camp_dir(b: Dictionary, o: int, order: Array) -> int:
	var c = b.get("campOf", {}).get(str(o)) if b.get("campOf") is Dictionary else null
	if c != null:
		return -1 if int(c) == 0 else 1
	return -1 if order.find(o) == 0 else 1


const LINE_GAP := 12.0   # between soldiers along a line (×√UKK)

## 0.43.0: the figures of battle b's lines as they stand: each camp's front line (up to 12, facing the foe) and its
## back row of shooters behind it; the reserves wait out of sight.
func _line_figs(g: Game, b: Dictionary, sides: Dictionary, cx: float, cy: float, t: float) -> Array:
	var who := {}   # soldier id -> [soldier, army or the garrison's owner]
	for o in sides:
		for a in sides[o]:
			if a.get("sol") is Array and a.get("boss") == null:   # (a boss fights as itself, its own picture; 0.47.10: every monster has its figure)
				for s2 in a.sol:
					who[int(s2.u)] = [s2, a]
	var gr = b.get("gar")
	if gr is Dictionary:
		for s2 in gr.sol:
			who[int(s2.u)] = [s2, int(gr.owner)]
	var out := []
	var j := 0
	for key in b.ln:
		var L: Dictionary = b.ln[key]
		var o0 := int(key) if str(key).is_valid_int() else -1
		var dir := _camp_dir(b, o0, b.get("order", []))
		for row in 2:
			var ids: Array = L.f if row == 0 else L.b
			var n := ids.size()
			for i in n:
				var w = who.get(int(ids[i]))
				if w == null:
					continue
				var sd: Dictionary = w[0]
				var a = w[1]
				var o: int = int(a.owner) if a is Dictionary else int(a)
				var k: String = str(sd.k) if sd.k != "gar" else g.garrison_art(o)
				var beast := k.begins_with("m-")   # (0.47.10: monsters are bigger: a short line stands wider apart)
				var yy := cy + 2 + (Duel.col(i, n) - 5.5) * (clampf(132.0 / n, LINE_GAP, 34.0) if beast else LINE_GAP)
				var xx := cx + dir * (18 + row * 30 + (30 if beast and n > 4 and i % 2 else 0)) * sqrt(UKK)   # (a long line of monsters stands in zigzag)
				var ph := j * 1.37 + o * 2.1
				j += 1
				var age: float = g.t - float(sd.get("at", -9.0))   # (0.44.0: a lunge only when he really strikes)
				var swing := sin(PI * age / 0.45) if age >= 0 and age < 0.45 else 0.0
				var hit_age: float = g.t - float(b.get("hits", {}).get(o, -9.0))
				var shake := sin(hit_age * 80) * 2.5 if hit_age < 0.25 else 0.0
				out.append({"risen": sd.get("risen", false) or Art.is_ghoul(g, a if a is Dictionary else {}, int(o), str(sd.k)), "k": k, "gk": ("gar:%d" % o) if sd.k == "gar" else "", "o": o, "dir": dir, "x": xx - dir * swing * 10 + shake, "y": yy, "swing": swing, "u": a if a is Dictionary else {},
					"ph": ph, "row": row, "blk": g.t - float(sd.get("blk", -9.0)) < 0.3, "stun": int(sd.get("stun", 0)) > 0, "pop": _pop_of(g, sd),
					"hp": clampf(float(sd.hp) / maxf(1.0, float(sd.mx)), 0.0, 1.0)})
	return out


## A garrison's share of a side's strength (0.43.0).
static func _gar_strength(g: Game, b: Dictionary, _camp: Array, o) -> float:
	var gr = b.get("gar")
	if not (gr is Dictionary) or int(gr.owner) != int(o):
		return 0.0
	var st := g.garrison_stats(int(gr.owner))
	return (gr.sol as Array).size() * float(st.atk) * float(st.hp) / 30.0 / (1 - float(st.get("red", 0.0)))


## 0.43.0: a shield over the defenders' side and a sword over the attackers'.
func _side_marks(g: Game, b: Dictionary, cx: float, cy: float) -> void:
	var dfd = b.get("defender")
	if dfd == null or not g.is_nation(int(dfd)):
		return
	var ddir := _camp_dir(b, int(dfd), b.get("order", []))
	for side in [-1, 1]:
		var sp = Art.get_sprite("marks", "common", "side_defend.png" if side == ddir else "side_attack.png")   # (gold: Daniel)
		if sp != null:
			Art.draw(v, sp, Vector2(cx + side * 40 * sqrt(UKK), cy - 98))


## 0.42.7: Daniel's arrows (Woodling archers), bolts (Realmling crossbows) and sling stones (Swampling slingers) fly
## in an arc from each ranged battle figure to the enemy's line, one shot every 1.6 s each.
const MISSILE_OF := {"wood": 0, "realm": 1, "swamp": 2}

func _missiles(g: Game, all: Array, cx: float, cy: float, t: float) -> void:
	if Art.fx_info("missiles") == null:
		return
	for f in all:
		var st: Dictionary = g.DSTATS.get(str(f.k), {})
		if not st.get("ranged", false):
			continue
		var k := fposmod(t / 1.6 + f.ph * 0.37, 1.0) / 0.55   # (in the air for 55% of each cycle)
		if k > 1.0:
			continue
		var from := Vector2(f.x - f.dir * 6, f.y - 22)
		var to := Vector2(cx - f.dir * (34 + f.row * 9) * sqrt(UKK), f.y - 14)
		var hgt := 30.0 + absf(to.x - from.x) * 0.25
		var p := from.lerp(to, k) + Vector2(0, -sin(k * PI) * hgt)
		var p2 := from.lerp(to, maxf(0, k - 0.05)) + Vector2(0, -sin(maxf(0, k - 0.05) * PI) * hgt)
		var fr: int = MISSILE_OF.get(str(st.get("race", "realm")), 1)
		# (at the soldiers' own pixel size: the strip's scale, 2.7 image pixels a world unit, is theirs)
		Art.fx(v, "missiles", p, fr, 0.0, Color.WHITE, false, 0.0 if fr == 2 else (p - p2).angle())


## 0.42.7: a boss's attack, a stand-in until Daniel's art: every 2.2 s, from the boss to the middle of the melee.
## Dragons breathe (fire, frost or gold), the Walking Inferno hurls a fireball, the Skeleton King casts dark bolts, the
## Scarab Army sends a swarm, General Sherman stomps (a shockwave), Ursa Major and the Winged Serpent slash.
func _boss_attack(a: Dictionary, at: Vector2, t: float, dir: int) -> void:
	var id := str(a.boss)
	var k := fposmod(t / 2.2 + float(a.id) * 0.31, 1.0)
	var to := at + Vector2(-dir * 44 * sqrt(UKK), -14)   # (the soldiers' side of the melee)
	var face := signf(to.x - a.x) if absf(to.x - a.x) > 4 else -1.0
	var from := Vector2(a.x + face * (96 if id.contains("dragon") else 24), a.y - (86 if id.contains("dragon") else 50))   # (a dragon: its mouth)
	if id.contains("dragon"):
		if k > 0.5:
			return
		var col: Color = {"bluedragon": Color("#9fdcff"), "golddragon": Color("#ffd75a")}.get(id, Color("#ff8a3c"))
		for i in 7:
			var q := clampf(k * 2.0 * 1.4 - i * 0.12, 0, 1)
			if q <= 0 or q >= 1:
				continue
			var p := from.lerp(to, q) + Vector2(sin(t * 20 + i) * 4, cos(t * 17 + i) * 3)
			if not Art.fx(v, "fire", p, int(t * 12 + i), 26 + q * 40, Color(col, 1 - q * 0.5)):
				_glow(p, 10 + q * 16, 1.0, [col, Color(col, 0)], 1 - q)
	elif id == "inferno":
		if not _fireshock(from, to, k):
			_glow(from.lerp(to, k), 24, 1.0, [Color("#ffd34d"), Color(0.78, 0.16, 0.08, 0)], 1 - k)
	elif id == "skeletonking":
		if k > 0.45:
			return
		for i in 3:
			var p := from.lerp(to + Vector2((i - 1) * 18, 0), k / 0.45)
			if not Art.fx(v, "magic", p, int(t * 12 + i), 22, Color("#b48cff")):
				_glow(p, 12, 1.0, [Color("#b48cff"), Color(0.4, 0.2, 0.7, 0)], 1.0)
	elif id == "scarabs":
		for i in 14:
			var q := clampf(k * 1.6 - i * 0.03, 0, 1)
			if q <= 0 or q >= 1:
				continue
			var p := from.lerp(to, q) + Vector2(sin(i * 2.7 + t * 9) * 14, cos(i * 1.9 + t * 7) * 8)
			_disc(p, 3, 2, Color("#2a2418"))
	elif id == "sherman":
		if k < 0.5:
			var f := k / 0.5
			if not Art.fx(v, "shockwave", to + Vector2(0, 20), int(f * 5.99), 200 * (0.4 + f), Color(1, 1, 1, 1 - f)):
				_oval(to + Vector2(0, 14), 30 + f * 80, (30 + f * 80) * 0.35, Color(0.9, 0.85, 0.7, 1 - f), 4.0)
	else:   # ursa, serpent: three slashes on the line
		if k > 0.3:
			return
		for i in 3:
			Art.fx(v, "slash", to + Vector2((i - 1) * 22, (i % 2) * 8 - 10), int(k / 0.3 * 3.99), 56, Color("#d8ffb0") if id == "serpent" else Color.WHITE, i % 2 == 0)


## A battle figure in the old single pictures (before 0.39.0, every figure).
func _battle_old_fig(g: Game, f: Dictionary, frc: String) -> void:
	var sp = Art.race_sprite("units", frc, Art.unit_file(f.k, "d6" if f.dir < 0 else "d2"))
	if sp == null and (str(f.k).begins_with("m-") or str(f.k).begins_with("b-")):   # (monsters and bosses: their own pictures, never a soldier's)
		sp = Art.get_sprite("units", "common", Art.unit_file("monster-" + str(f.k), "d6" if f.dir < 0 else "d2"))
	if sp == null and not str(f.k).begins_with("b-"):
		sp = Art.race_sprite("units", frc, Art.unit_file(Art.design_art(g, f.k), "d6" if f.dir < 0 else "d2"))
	if sp == null and str(f.k).begins_with("m-"):
		sp = Art.get_sprite("units", "common", Art.unit_file("monster-" + str(f.k), "d6" if f.dir < 0 else "d2"))
	sp = Art.armored(sp, Art.armor_look(g, str(f.k)))   # 0.19: chain and plate look like it
	if sp:
		Art.draw(v, sp, Vector2(f.x, f.y), 0.8 if v._is_cav(f.k) else 1.0)


## The crossed swords over the melee.
func _battle_marks(cx: float, cy: float, t: float) -> void:
	var at := Vector2(cx, cy - 70 + sin(t * 3) * 3)
	var bm = Art.get_sprite("marks", "common", "battle.png")
	if bm != null:   # 0.19.7: pixel art
		Art.draw(v, bm, at)
		return
	for s2 in [-1, 1]:
		var xf := Transform2D(s2 * 0.75, at)
		var blade := xf * PackedVector2Array([Vector2(-2.5, -16), Vector2(2.5, -16), Vector2(2.5, 10), Vector2(-2.5, 10)])
		v.draw_colored_polygon(blade, Color("#eef2f7"))
		blade.append(blade[0])
		v.draw_polyline(blade, OL, 2.2, true)
		var guard := xf * PackedVector2Array([Vector2(-7, 6), Vector2(7, 6), Vector2(7, 10), Vector2(-7, 10)])
		v.draw_colored_polygon(guard, Color("#f4c44f"))
		guard.append(guard[0])
		v.draw_polyline(guard, OL, 2.2, true)


# web: game.js drawBattleBar: each side's strength, its soldiers' count and the terrain's effect
func draw_battle_bar(g: Game, b: Dictionary) -> void:
	var sides := _sides(g, b)
	var order: Array = (b.get("order") if b.get("order") != null else []).filter(func(o): return sides.has(o))
	var gr = b.get("gar")
	if gr is Dictionary and not sides.has(int(gr.owner)) and not (gr.sol as Array).is_empty():   # (0.43.0: a garrison fights alone)
		sides[int(gr.owner)] = []
		if not order.has(int(gr.owner)):
			order.append(int(gr.owner))
	var camp_a := []   # 0.43.0: each side is a camp (allies together)
	var camp_b := []
	for o in order:
		if _camp_dir(b, int(o), order) < 0:
			camp_a += sides[o]
		else:
			camp_b += sides[o]
	var left_o = null
	var right_o = null
	for o in order:
		if _camp_dir(b, int(o), order) < 0 and left_o == null:
			left_o = o
		elif _camp_dir(b, int(o), order) > 0 and right_o == null:
			right_o = o
	if left_o == null or right_o == null:
		return
	order = [left_o, right_o]
	var P: Dictionary = g.G.provs[b.prov]
	var max_y := -INF
	for q in P.inner:
		max_y = maxf(max_y, q[1])
	var k := maxf(1.0, 0.62 / _z())
	var w := 230 * k
	var h := 20 * k
	var x: float = P.ic[0] - w / 2
	var y := maxf(g.battle_center(b.prov)[1] + 34, max_y - 40 - h)
	var sA := g.raw_strength(camp_a) + _gar_strength(g, b, camp_a, order[0])
	var sB := g.raw_strength(camp_b) + _gar_strength(g, b, camp_b, order[1])
	var f := sA / maxf(1, sA + sB)
	# (0.19.6: the bar's eased value lives in the view: kept on the battle it changed the game's state on a player's
	# screen only, so in multiplayer every copy that drew a battle fell out of step and was sent the game again)
	var bp: int = b.prov
	shown_f[bp] = f if not shown_f.has(bp) else float(shown_f[bp]) + (f - float(shown_f[bp])) * 0.15
	var sf: float = shown_f[bp]
	PixBars.draw(v, "bar_battle", Vector2(x + w / 2, y + h / 2), w, h / 19.0,   # (0.47.21: Daniel's gold and steel frame)
		[[0.0, sf, Color(str(g.player_info(order[0]).color))], [sf, 1.0, Color(str(g.player_info(order[1]).color))]])
	v.draw_rect(Rect2(x + w * sf - 2.5 * k, y, 5 * k, h), OL)
	v.draw_rect(Rect2(x + w * sf - 1.2 * k, y, 2.4 * k, h), Color("#fff3d6"))
	var nA := 0
	var nB := 0
	for a in camp_a:
		nA += g.troop_count(a)
	for a in camp_b:
		nB += g.troop_count(a)
	if gr is Dictionary:
		if int(gr.owner) == int(order[0]):
			nA += (gr.sol as Array).size()
		elif int(gr.owner) == int(order[1]):
			nB += (gr.sol as Array).size()
	var fs := int(14 * k)
	var fnt := _font()
	_outlined("⚔ %d" % nA, Vector2(x + 8 * k, y + h / 2 + fs * 0.36), fs, Color.WHITE, OL)
	var tb := "%d ⚔" % nB
	_outlined(tb, Vector2(x + w - 8 * k - fnt.get_string_size(tb, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x, y + h / 2 + fs * 0.36), fs, Color.WHITE, OL)
	var note: String = g.TERRAIN_MOD.get(g.world.provinces[b.prov].terrain, "")
	var fs2 := int(11 * k)
	_outlined(note, Vector2(P.ic[0] - fnt.get_string_size(note, HORIZONTAL_ALIGNMENT_LEFT, -1, fs2).x / 2, y + h + 19 * k + fs2 * 0.36), fs2, OL, Color.WHITE)


# --- occupation (0.19.7; web: war.js drawWar) ------------------------------------------------------------------
## An occupied province is hatched in its occupier's color.
func _occupied(g: Game) -> void:
	if not is_same(_hatch_world, g.world):
		_hatch = {}
		_hatch_world = g.world
	for p in g.occ:
		if not g.explored.has(p):
			continue
		var col := Color(str(g.player_info(int(g.occ[p])).color))
		var P: Dictionary = g.G.provs[p]
		var poly := PackedVector2Array()
		for q in P.pts:
			poly.append(Vector2(q[0], q[1]))
		v.draw_colored_polygon(poly, Color(col, 0.16))
		if not _hatch.has(p):
			_hatch[p] = _hatch_lines(poly)
		var hx = Art.get_sprite("marks", "common", "hatch.png")
		if hx != null:   # 0.19.7: the painted stripes, tiled across the province (cut to it once, kept)
			var T: Texture2D = hx.tex
			if not _hatch.has(-1 - p):
				_hatch[-1 - p] = _hatch_tiles(poly, T.get_width() * 2.0)
			for piece in _hatch[-1 - p]:
				v.draw_polygon(piece[0], PackedColorArray([Color(col, 0.55)]), piece[1], T)
			continue
		var k := maxf(1.0, 0.6 / _z())
		for seg in _hatch[p]:
			v.draw_line(seg[0], seg[1], Color(col, 0.45), 5.0 * k)


## The province cut into texture-sized squares, each with its texture coordinates (0..1 inside its square).
static func _hatch_tiles(poly: PackedVector2Array, size: float) -> Array:
	var r := Rect2(poly[0], Vector2.ZERO)
	for q in poly:
		r = r.expand(q)
	var out := []
	var y := floorf(r.position.y / size) * size
	while y < r.end.y:
		var x := floorf(r.position.x / size) * size
		while x < r.end.x:
			var sq := PackedVector2Array([Vector2(x, y), Vector2(x + size, y), Vector2(x + size, y + size), Vector2(x, y + size)])
			for piece in Geometry2D.intersect_polygons(sq, poly):
				var uv := PackedVector2Array()
				for q in piece:
					uv.append((q - Vector2(x, y)) / size)
				out.append([piece, uv])
			x += size
		y += size
	return out


## Diagonal lines 26 apart across the province, cut to its outline.
static func _hatch_lines(poly: PackedVector2Array) -> Array:
	var r := Rect2(poly[0], Vector2.ZERO)
	for q in poly:
		r = r.expand(q)
	var out := []
	var gap := 26.0
	var d := -r.size.y
	while d < r.size.x:
		var a := Vector2(r.position.x + d, r.end.y)
		var b := a + Vector2(r.size.y, -r.size.y)
		for piece in Geometry2D.intersect_polyline_with_polygon(PackedVector2Array([a, b]), poly):
			if piece.size() >= 2:
				out.append([piece[0], piece[piece.size() - 1]])
		d += gap
	return out


## A province being occupied (or liberated) shows how far along it is: a bar in the taker's color under its center.
func _occ_bars(g: Game) -> void:
	var k := maxf(1.0, 0.62 / _z())
	var fnt := _font()
	for p in g.occ_prog:
		if not g.visible.has(p) or not g.buildings.has(p):
			continue
		var pr: Dictionary = g.occ_prog[p]
		var c: Array = g.G.provs[p].ic
		var w := 150 * k
		var h := 16 * k
		var x: float = c[0] - w / 2
		var y: float = c[1] + 150 + 40 * k
		PixBars.draw(v, "bar_large", Vector2(c[0], y + h / 2), w, h / 12.0, [[0.0, float(pr.f), Color(str(g.player_info(int(pr.by)).color))]])
		var label := "Liberating" if int(pr.by) == int(g.buildings[p].owner) else "Occupying"
		var fs := int(20 * k)
		_outlined(label, Vector2(c[0] - fnt.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x / 2, y - 18 * k), fs, Color.WHITE, OL)


func _outlined(s: String, at: Vector2, fs: int, col: Color, ol: Color) -> void:
	v.draw_string_outline(_font(), at, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, maxi(2, int(fs * 0.25)), ol)
	v.draw_string(_font(), at, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)


# --- over everything ----------------------------------------------------------------------------------------------

func draw_over(g: Game, t: float) -> void:
	_falling_stars(g)
	_flame_walls(g, t)
	for b in g.battles:
		if g.visible.has(b.prov):
			draw_battle_bar(g, b)
	_occ_bars(g)
	_battle_fx(g, t)
	_spell_fx(g, t)
	_arrows(g, t)
	_race_magic_over(g, t)
	for u in g.units:
		if not g.visible.has(u.prov) and u.owner != Game.LOCAL:
			continue
		if u.get("stasisUntil", 0.0) > g.t and Art.fx(v, "stasis", Vector2(u.x, u.y - 16), int(t * 5), 64):
			pass
		elif u.get("stasisUntil", 0.0) > g.t:   # held by a stasis trap
			_disc(Vector2(u.x, u.y - 14), 30, 26, Color(0.56, 0.82, 1, 0.35))
			_oval(Vector2(u.x, u.y - 14), 30, 26, Color("#4fa6e8"), 2.0)
		if u.get("heal") != null or (u.has("healFx") and g.t - u.healFx < 1.5):   # Mending's green pluses
			for k in 4:
				var f := fposmod(t * 0.8 + k / 4.0, 1.0)
				if Art.fx(v, "mend", Vector2(u.x - 14 + k * 9, u.y - 24 - f * 24), int(f * 4), 12, Color(1, 1, 1, 1 - f)):
					continue
				v.draw_string(_font(), Vector2(u.x - 14 + k * 9, u.y - 20 - f * 24), "+", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.43, 0.86, 0.47, 1 - f))


## Quests (Godot only): a Wall of Flame burns along its border; Time Warp's building turns inside a blue ring.
func _flame_walls(g: Game, t: float) -> void:
	for i in g.flame_walls:
		var e: Dictionary = g.world.edges[int(i)]
		if not (g.visible.has(e.a) or g.visible.has(e.b)):
			continue
		var a: Array = g.world.vertices[e.v[0]]
		var b: Array = g.world.vertices[e.v[1]]
		var pa := Vector2(a[0], a[1])
		var pb := Vector2(b[0], b[1])
		var n := maxi(4, int(pa.distance_to(pb) / 22.0))
		var left: float = float(g.flame_walls[i].until) - g.t
		var fade := clampf(left / 5.0, 0.3, 1.0)
		for k in n + 1:
			var at := pa.lerp(pb, float(k) / n)
			var h := (26.0 + 10.0 * sin(t * 9.0 + k * 1.7)) * fade
			if Art.fx(v, "flame_wall", at + Vector2(0, -h * 0.45), int(t * 10) + k * 2, 34 * fade):
				continue
			_flame(at, 11.0, h, Color(0.93, 0.33, 0.12, 0.9))
	var tw = g.time_warp
	var e2 = Quests.warped(g, g.ME) if g.quests_on else null
	if e2 != null and g.visible.has(int(tw.p)):
		var o: Array = g.bslot_of(int(tw.p), int(tw.slot))
		var c: Array = g.G.provs[int(tw.p)].ic
		var at2 := Vector2(c[0] + o[0], c[1] + o[1] - 30)
		if Art.fx(v, "time_warp", at2 + Vector2(0, 14), int(t * 8), 120):
			return
		_oval(at2, 46, 20, Color(0.45, 0.7, 1.0, 0.85), 3.0, t * 2.0, t * 2.0 + PI * 1.4)
		_oval(at2, 46, 20, Color(0.75, 0.88, 1.0, 0.6), 2.0, t * 2.0 + PI, t * 2.0 + PI * 2.2)


## Quests (Godot only): a Fallen Star streaks down onto its province, then flashes where it lands.
func _falling_stars(g: Game) -> void:
	for f in g.star_fx:
		if not g.explored.has(f.prov) and not g.reveal_all:
			continue
		var dt: float = g.t - f.t0
		var c: Array = g.G.provs[f.prov].ic
		var land := Vector2(c[0] + 44, c[1] + 12)
		var fall := 1.4
		if dt < fall:
			var k := dt / fall
			var from := land + Vector2(-900, -1100)
			var head := from.lerp(land, k * k)
			if Art.fx(v, "falling_star", head + Vector2(16, -24), int(k * 3.99), 120):
				continue
			for i in 10:   # the trail, fading behind the head
				var q := maxf(0.0, k - i * 0.035)
				var p := from.lerp(land, q * q)
				v.draw_circle(p, 9.0 - i * 0.8, Color(0.92, 0.94, 1.0, 0.75 - i * 0.07))
			v.draw_circle(head, 11, Color.WHITE)
		elif dt < Quests.STAR_FX_TIME:
			var k2 := (dt - fall) / (Quests.STAR_FX_TIME - fall)
			if Art.fx(v, "explosion", land + Vector2(0, -30), Art.fx_frame("explosion", dt - fall, 0.9), 150, Color(1, 1, 1, minf(1.0, (1 - k2) * 3))):
				continue
			_glow(land, 30 + k2 * 90, 0.5, [Color(1, 1, 1, 0.9), Color(0.75, 0.85, 1, 0.4)], 1.0 - k2)


# web: game.js drawBattleFx: −n over a side as blows land; a soldier topples over and fades, with a puff and stars
func _battle_fx(g: Game, t: float) -> void:
	for f in g.fx:
		if f.kind == "arrow" or not g.visible.has(f.prov):
			continue
		var dt: float = g.t - f.t0
		if dt < 0 or dt >= 1.4:
			continue
		var b = null
		for x in g.battles:
			if x.prov == f.prov:
				b = x
		var bc := g.battle_center(f.prov)
		var c := Vector2(bc[0], bc[1] - 34)
		var order: Array = b.order if b != null and b.get("order") != null else [Game.LOCAL]
		var dir := -1 if order.find(f.owner) == 0 else 1
		if f.kind == "num":
			var a := maxf(0, 1 - dt / 1.2)
			var s := "−%d" % f.n
			var fs := 18
			var w := _font().get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			if dt < 0.3:
				Art.fx(v, "hit", Vector2(c.x + dir * 40, c.y + 14), Art.fx_frame("hit", dt, 0.3), 22)
			_outlined(s, Vector2(c.x + dir * 50 - w / 2, c.y - 10 - dt * 36 + fs * 0.36), fs, Color(1, 0.7, 0.7, a), Color(OL, a))
		else:
			var x: float = c.x + dir * (36 + f.r * 30)
			var y: float = c.y + 22 + f.r * 26
			var a := maxf(0, 1 - dt / 1.4)
			var frc := g.race(Art.worn_by(f, int(f.owner))) if g.is_nation(Art.worn_by(f, int(f.owner))) else "realm"
			var fk := str(f.unit)
			# 0.42.7 (Daniel: the fallen keep their nation's colours): a soldier falls in his walk art and colours, as he
			# fought, tipping over; the old single pictures only for what has no walk art
			var fanim = Art.unit_anim(g, frc, fk) if not fk.begins_with("m-") and not fk.begins_with("b-") else null
			var fgear: Dictionary = Art.in_colors(g, Art.unit_gear(g, fk, fanim), Art.worn_by(f, int(f.owner))) if fanim != null else {}
			if fanim != null and fgear.get("walk") != null:
				Art.draw_unit(v, Art.armored(fanim, Art.armor_look(g, fk)), Vector2(x, y), PI / 2 if dir < 0 else -PI / 2, false, "", t, 0.0,
					v._army_mul(fk), a, fgear, -dir * minf(1.4, dt * 4))
				if Art.fx(v, "dust", Vector2(x, y - 6), Art.fx_frame("dust", dt, 1.0), 26 + dt * 10, Color(1, 1, 1, a)):
					Art.fx(v, "hit", Vector2(x, y - 26), int(t * 10), 14, Color(1, 1, 1, a))
				continue
			var sp = Art.race_sprite("units", frc, Art.unit_file(str(f.unit), "d6" if dir < 0 else "d2"))
			if sp == null:
				sp = Art.race_sprite("units", frc, Art.unit_file(Art.design_art(g, str(f.unit)), "d6" if dir < 0 else "d2"))
			if sp:
				var rot := -dir * minf(1.4, dt * 4)
				var tex: Texture2D = sp.tex
				var s: float = (0.8 if v._is_cav(str(f.unit)) else 1.0) / sp.scale
				v.draw_set_transform(Vector2(x, y), rot, Vector2(s, s))
				v.draw_texture(tex, -Vector2(sp.ax, sp.ay), Color(1, 1, 1, a))
				v.draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
			if Art.fx(v, "dust", Vector2(x, y - 6), Art.fx_frame("dust", dt, 1.0), 26 + dt * 10, Color(1, 1, 1, a)):
				Art.fx(v, "hit", Vector2(x, y - 26), int(t * 10), 14, Color(1, 1, 1, a))
				continue
			v.draw_circle(Vector2(x, y - 4), 4 + dt * 9, Color(0.93, 0.94, 0.96, a * 0.45))
			for i in 3:
				var q := t * 6 + i * 2.1
				v.draw_circle(Vector2(x + cos(q) * 10, y - 26 + sin(q) * 3), 2, Color(1, 0.95, 0.65, a))


# web: govtech.js drawArrows: arrows arc from the fort's top to the invaders
func _arrows(g: Game, _t: float) -> void:
	for f in g.fx:
		if f.kind != "arrow" or not g.visible.has(f.prov):
			continue
		var k: float = (g.t - f.t0) / 0.45
		if k < 0 or k > 1:
			continue
		var p := Vector2(f.x0 + (f.x1 - f.x0) * k, f.y0 + (f.y1 - f.y0) * k - sin(k * PI) * 40)
		var k2 := maxf(0, k - 0.06)
		var p2 := Vector2(f.x0 + (f.x1 - f.x0) * k2, f.y0 + (f.y1 - f.y0) * k2 - sin(k2 * PI) * 40)
		if Art.fx(v, "projectiles", p, 0, 16, Color.WHITE, false, (p - p2).angle()):
			continue
		v.draw_line(p2, p, OL, 4.0, true)
		v.draw_line(p2, p, Color("#e8d6a8"), 2.0, true)


# web: gpc.js drawSpellFx: rings of force roll to the wall, which cracks with a flash (Shockwave); cracks race out
# from the middle of the province, dust rises, the ground heaves (Earthquake)
## 0.35.0: the Swamplings' Fireshock (Daniel's strip, fx/common/fireshock.png: six frames of a fireball growing, a
## burst, three of smoke): the fireball flies from the Warlock in an arc and grows, bursts on the target, and the smoke
## drifts off. k: 0 to 1 over the spell's time. False when there is no strip (the Shockwave's rings are drawn).
func _fireshock(from: Vector2, to: Vector2, k: float) -> bool:
	if Art.fx_info("fireshock") == null:
		return false
	var fly := 0.55
	if k < fly:
		var f := k / fly
		var at := from.lerp(to + Vector2(0, -30), f) + Vector2(0, -sin(f * PI) * 70.0)
		Art.fx(v, "fireshock", at, int(f * 5.99), 70.0 + f * 60.0, Color.WHITE, to.x < from.x)
	else:
		var f := (k - fly) / (1.0 - fly)
		var fr := 6 + mini(3, int(f * 4.0))
		Art.fx(v, "fireshock", to + Vector2(0, -40 - f * 30), fr, 200.0 if fr == 6 else 160.0, Color(1, 1, 1, 1.0 - maxf(0.0, f - 0.6) / 0.4))
	return true


func _spell_fx(g: Game, _t: float) -> void:
	for F in g.spell_fx:
		var T: float = Game.SPELL_FX_TIME.get(F.kind, 2.0)
		var e: float = g.t - F.t0
		if e < 0 or e >= T:
			continue
		if not (g.visible.has(F.prov) or (F.get("to") != null and g.visible.has(int(F.to)))):
			continue
		if F.kind == "shock" and F.get("at") != null:
			var x0: float = F.from[0]
			var y0: float = F.from[1]
			var x1: float = F.at[0]
			var y1: float = F.at[1]
			var k := e / T
			if g.race(int(F.get("o", -1))) == "swamp" and _fireshock(Vector2(x0, y0), Vector2(x1, y1), k):
				continue
			for i in 4:
				var kk := k * 1.6 - i * 0.18
				if kk < 0 or kk > 1:
					continue
				var c := Vector2(x0 + (x1 - x0) * kk, y0 + 30 + (y1 - y0 - 30) * kk)
				var rr := 55 + kk * 80
				if Art.fx(v, "shockwave", c, int(kk * 5.99), rr * 2.2 * SHOCK_K, Color(1, 1, 1, 1 - kk * 0.6)):
					continue
				_oval(c, rr, rr * 0.45, Color(OL, (1 - kk) * 0.9), 11)
				_oval(c, rr, rr * 0.45, Color(0.62, 0.77, 1, (1 - kk) * 0.9), 6)
			if k > 0.55:
				var f := (k - 0.55) / 0.45
				var R := 60 + f * 170
				if not Art.fx(v, "magic", Vector2(x1, y1 - 30), Art.fx_frame("magic", f, 1.0), 120 + f * 60, Color(0.75, 0.85, 1, 1 - f * 0.6)):
					_glow(Vector2(x1, y1 - 16), R, 1.0, [Color.WHITE, Color(0.44, 0.56, 0.79, 0)], 1 - f)
				for i in 6:
					var a: float = F.seed + i * 1.05
					v.draw_polyline(PackedVector2Array([Vector2(x1, y1 - 10), Vector2(x1 + cos(a) * 60 * (0.5 + f), y1 - 10 + sin(a) * 34 * (0.5 + f)),
						Vector2(x1 + cos(a + 0.3) * 110 * (0.5 + f), y1 - 10 + sin(a + 0.3) * 60 * (0.5 + f))]), Color(OL, 1 - f), 5.0, true)
		elif F.kind == "quake":
			var P: Dictionary = g.G.provs[F.prov]
			var cx: float = P.ic[0]
			var cy: float = P.ic[1]
			var k := e / T
			var grow := minf(1.0, e / 0.8)
			var fade := 1 - (k - 0.6) / 0.4 if k > 0.6 else 1.0
			var jig := sin(e * 60) * 4 * (1 - k)
			if Art.fx(v, "quake_crack", Vector2(cx + jig, cy), 0, 330 * grow, Color(1, 1, 1, fade)):
				for i in 10:
					var a2: float = F.seed + i * 0.63
					var d2 := (40 + (i % 4) * 30) * grow
					_dust(Vector2(cx + jig + cos(a2) * d2 * 1.4, cy + sin(a2) * d2 * 0.6 - k * 30), 16 + (i % 3) * 6, 0.75 * fade)
				continue
			for i in 7:
				var a: float = F.seed + i * 0.9
				var x := cx + jig
				var y := cy
				var L := (110 + (i % 3) * 50) * grow
				var pts := PackedVector2Array([Vector2(x, y)])
				for s in 6:
					a += sin(F.seed * 3 + i * 7 + s * 5) * 0.5
					x += cos(a) * L / 6
					y += sin(a) * L / 6 * 0.55
					pts.append(Vector2(x, y))
				v.draw_polyline(pts, Color(OL, fade), 9.0, true)
				v.draw_polyline(pts, Color(Color("#5a3a1e"), fade), 4.0, true)
			for i in 10:
				var a: float = F.seed + i * 0.63
				var d := (40 + (i % 4) * 30) * grow
				_dust(Vector2(cx + jig + cos(a) * d * 1.4, cy + sin(a) * d * 0.6 - k * 30), 16 + (i % 3) * 6, 0.75 * fade)


# --- the Swamplings' and Woodlings' magic (web: swamp.js drawPyromancy, v98.js Sacred Pyre, wood.js drawElemental) ---

func _flame(base: Vector2, w: float, h: float, col: Color, inner := Color("#ffe27a")) -> void:
	if Art.fx(v, "fire", base + Vector2(0, -h * 0.5), int(Time.get_ticks_msec() / 100.0 + base.x), maxf(w * 2.2, h * 1.15)):   # 0.19.7
		return
	var pts := PackedVector2Array([base + Vector2(-w, 0), base + Vector2(-w * 0.5, -h * 0.8), base + Vector2(0, -h * 0.58),
		base + Vector2(w * 0.42, -h), base + Vector2(w, 0)])
	v.draw_colored_polygon(pts, col)
	pts.append(pts[0])
	v.draw_polyline(pts, OL, 2.4, true)
	v.draw_colored_polygon(PackedVector2Array([base + Vector2(-w * 0.5, 0), base + Vector2(0, -h * 0.65), base + Vector2(w * 0.5, 0)]), inner)


func _bonfire(at: Vector2, t: float, k: float, left: float, mine: bool) -> void:
	for ab in [[-14, -4], [14, -4], [-10, 4], [10, 4]]:   # the stacked logs
		var a := at + Vector2(ab[0], ab[1]) * k
		var b := at + Vector2(-ab[0] * 0.2, ab[1] - 22) * k
		v.draw_line(a, b, OL, 6 * k)
		v.draw_line(a, b, Color("#8a5a34"), 3.4 * k)
	_glow(at + Vector2(0, -26 * k), 60 * k, 1.0, [Color(1, 0.59, 0.24, 0.55)], 1.0)
	var fl := 1 + sin(t * 11) * 0.12
	_flame(at + Vector2(0, -18 * k), 12 * k, 34 * fl * k, Color("#ff7a2c"))
	if mine and left >= 0:
		_oval(at + Vector2(0, -66 * k), 9, 9, Color("#ff7a2c"), 4.0, -PI / 2, -PI / 2 + left * TAU)


func _race_magic_under(g: Game, t: float) -> void:
	for T in g.ftraps:   # your fire traps: the province border smoulders, a ring of embers on the ground
		if T.owner != Game.LOCAL or not g.explored.has(T.prov):
			continue
		var P: Dictionary = g.G.provs[T.prov]
		var a := 0.45 + sin(t * 2.5) * 0.2
		var poly: Array = P.inner if P.get("inner") is Array and not P.inner.is_empty() else []
		if not poly.is_empty():
			var pts := PackedVector2Array()
			for q in poly:
				pts.append(Vector2(q[0], q[1]))
			pts.append(pts[0])
			var dash := 30.0
			var off := fposmod(t * 14, dash)
			for i in pts.size() - 1:   # dashed, creeping along
				var A: Vector2 = pts[i]
				var B: Vector2 = pts[i + 1]
				var L := A.distance_to(B)
				var d := -off
				while d < L:
					var s0 := maxf(0, d)
					var s1 := minf(L, d + 18)
					if s1 > s0:
						v.draw_line(A.lerp(B, s0 / L), A.lerp(B, s1 / L), Color(1, 0.43, 0.16, a), 5.0)
					d += dash
		var c: Vector2 = Vector2(P.ic[0] - 60, P.ic[1] + 120)
		_oval(c, 24, 12, Color(1, 0.43, 0.16, 0.55 + sin(t * 3) * 0.25), 4.0, t * 0.4, t * 0.4 + TAU * 0.8)
		for k in 3:
			var q := k * 2.09 + t * 0.4
			v.draw_line(c + Vector2(cos(q) * 10, sin(q) * 5), c + Vector2(cos(q) * 22, sin(q) * 11), Color("#ffb347"), 3.0)
	for r in g.eyes:   # 2026-12-06: Eyes of the Forest on the tree border, with a ring for the time left (web: v98.js drawMagic)
		if int(r.owner) != Game.LOCAL or not (g.explored.has(int(r.a)) or g.explored.has(int(r.b))) or int(r.edge) < 0 or float(r.until) <= g.t:
			continue
		var ee: Dictionary = g.world.edges[int(r.edge)]
		var EV: Array = g.world.vertices
		var em := (Vector2(EV[ee.v[0]][0], EV[ee.v[0]][1]) + Vector2(EV[ee.v[1]][0], EV[ee.v[1]][1])) / 2 - Vector2(0, 26)
		var left := clampf((float(r.until) - g.t) / Game.SEE_TIME, 0.0, 1.0)
		var es = Art.get_sprite("marks", "common", "eyes_forest.png")
		if es != null:
			Art.draw(v, es, em, 1.0, 0.8 + sin(t * 3) * 0.2)
		else:
			_oval(em, 16, 10, Color.WHITE, 3.0)
		v.draw_arc(em, 26, -PI / 2, -PI / 2 + left * TAU, 32, OL, 5.0, true)
		v.draw_arc(em, 26, -PI / 2, -PI / 2 + left * TAU, 32, Color("#3f9b4b"), 3.0, true)
	for h in g.haunts:   # 0.44.2: a haunted province: the Haunt icon floats over it, a ring for the minute left
		if int(h.get("owner", Game.LOCAL)) != Game.LOCAL or float(h.until) <= g.t:
			continue
		var hc: Array = g.G.provs[int(h.prov)].ic
		var hm := Vector2(hc[0] + 80, hc[1] - 90 + sin(t * 2.2) * 6)
		var hleft := clampf((float(h.until) - g.t) / Game.SEE_TIME, 0.0, 1.0)
		var hs = Art.get_sprite("icons", g.race(Game.LOCAL), "tech_haunt.png")
		if hs == null:
			hs = Art.get_sprite("icons", "realm", "tech_haunt.png")
		v.draw_circle(hm, 30, Color(0.12, 0.1, 0.16, 0.55))
		if hs != null:
			v.draw_texture_rect(hs.tex, Rect2(hm - Vector2(24, 24), Vector2(48, 48)), false, Color(1, 1, 1, 0.8 + sin(t * 3) * 0.2))
		v.draw_arc(hm, 31, -PI / 2, -PI / 2 + hleft * TAU, 32, OL, 5.0, true)
		v.draw_arc(hm, 31, -PI / 2, -PI / 2 + hleft * TAU, 32, Color("#a98be0"), 3.0, true)
	for r in g.wrocks:   # Whispering Rocks on the mountain border
		if r.until <= g.t or not (g.visible.has(r.a) or g.visible.has(r.b)) or r.edge < 0:
			continue
		var e: Dictionary = g.world.edges[r.edge]
		var V: Array = g.world.vertices
		var m := (Vector2(V[e.v[0]][0], V[e.v[0]][1]) + Vector2(V[e.v[1]][0], V[e.v[1]][1])) / 2
		for k in 3:
			var x := m + Vector2((k - 1) * 22, -4 + absi(k - 1) * 6)
			var h: float = 30.0 - abs(k - 1) * 8
			v.draw_colored_polygon(PackedVector2Array([x + Vector2(-9, 0), x + Vector2(-6, -h), x + Vector2(0, -h - 6), x + Vector2(6, -h), x + Vector2(9, 0)]), Color("#a8a29a"))
			v.draw_polyline(PackedVector2Array([x + Vector2(-9, 0), x + Vector2(-6, -h), x + Vector2(0, -h - 6), x + Vector2(6, -h), x + Vector2(9, 0)]), OL, 2.0)
		for rr in [12.0, 20.0]:   # their whisper
			var f := fposmod(t * 0.7 + rr / 40, 1.0)
			_oval(m + Vector2(0, -40), rr + f * 10, (rr + f * 10) * 0.5, Color(0.25, 0.56, 0.66, 1 - f), 2.0, PI * 1.15, PI * 1.85)
	for u in g.units:   # Path of Fire: flames licking at a running army's heels
		if u.get("pathFire") == null or u.pathFire.until <= g.t or not g.visible.has(u.prov):
			continue
		for k in 5:
			var f := fposmod(t * 1.8 + k / 5.0, 1.0)
			var col := Color("#ff7a2c") if k % 2 else Color("#ffd34d")
			col.a = 0.85 * (1 - f)
			if Art.fx(v, "fire", Vector2(u.x + (k - 2) * 9 * UKK, u.y - f * 26 * UKK), int(f * 6) + k, 14 * UKK * (1 - f * 0.4), Color(1, 1, 1, 1 - f)):
				continue
			_disc(Vector2(u.x + (k - 2) * 9 * UKK, u.y + 4 * UKK - f * 26 * UKK), 4 * UKK * (1 - f * 0.5), 7 * UKK * (1 - f * 0.5), col)


func _race_magic_over(g: Game, t: float) -> void:
	_highwaymen(g, t)
	# 2026-12-06: the pyres are drawn over the buildings and units, so a building can't hide them
	for P in g.spyres:   # Scouting Pyres
		if g.visible.has(P.prov):
			var c: Array = g.G.provs[P.prov].ic
			_bonfire(Vector2(c[0] + 70, c[1] + 60), t, 1.0, maxf(0, (P.until - g.t) / Game.SPYRE.dur), P.owner == Game.LOCAL)
	for P in g.sacreds:   # Sacred Pyres: a bigger fire on a ring of stones
		if g.visible.has(P.prov) and P.until > g.t:
			var c: Array = g.G.provs[P.prov].ic
			var at := Vector2(c[0] + 34 * UKK, c[1] + 20 * UKK)
			var psp = Art.race_sprite("buildings", "swamp", "pyre_lv2.png")   # (0.44.0: Daniel's Grand Pyre art, burning)
			if psp != null:
				Art.draw(v, psp, at, 0.8)
				var fl := 1 + sin(t * 11) * 0.12
				_glow(at + Vector2(0, -60), 46, 1.0, [Color(1, 0.59, 0.24, 0.35 * fl)], 1.0)
				if P.owner == Game.LOCAL:
					_oval(at + Vector2(0, -98), 9, 9, Color("#ff7a2c"), 4.0, -PI / 2, -PI / 2 + maxf(0, (P.until - g.t) / Game.SACRED.dur) * TAU)
			else:
				for k in 7:
					var q := TAU * k / 7
					_disc(at + Vector2(cos(q) * 22, sin(q) * 9 - 4), 6, 4, Color("#9c968c"))
					_oval(at + Vector2(cos(q) * 22, sin(q) * 9 - 4), 6, 4, OL, 1.5)
				_bonfire(at, t, 1.25, maxf(0, (P.until - g.t) / Game.SACRED.dur), P.owner == Game.LOCAL)
	for b in g.trap_booms:   # a fire trap goes off
		if not g.visible.has(b.prov):
			continue
		var f: float = (g.t - b.t0) / 2.0
		if f >= 1:
			continue
		if not Art.fx(v, "explosion", Vector2(b.x, b.y - 30), Art.fx_frame("explosion", f, 0.8), 130, Color(1, 1, 1, minf(1.0, (1 - f) * 2.5))):
			_glow(Vector2(b.x, b.y - 20), 90 * (0.4 + f), 1.0, [Color("#fff3a6"), Color(0.78, 0.16, 0.08, 0)], 1 - f)
	for f0 in g.portal_fx:   # Town Portal (a blue ring) and the Grand Elemental's splash (water)
		if not g.visible.has(f0.prov):
			continue
		var f: float = (g.t - f0.t0) / 1.5
		if f >= 1:
			continue
		if f0.get("water", false) and Art.fx_info("riptide") != null:   # (0.42.7: Daniel's crash of the wave on the wall)
			var age: float = g.t - f0.t0
			Art.fx(v, "riptide", Vector2(f0.x, f0.y - 62), Art.fx_frame("riptide", age, 1.1), 150, Color(1, 1, 1, clampf((1.5 - age) / 0.4, 0, 1)))
			continue
		var col := Color("#7fc8ee") if f0.get("water", false) else Color("#6fd3ea")
		col.a = 1 - f
		_oval(Vector2(f0.x, f0.y), 20 + f * 50, (20 + f * 50) * 0.4, col, 4.0)
		_glow(Vector2(f0.x, f0.y - 20), 40 + f * 30, 1.4, [Color(0.92, 1, 1, 0.6)], 1 - f)
		if f0.get("water", false):
			for k in 6:
				var q := k * 1.05
				_disc(Vector2(f0.x + cos(q) * (14 + f * 40), f0.y - 10 - sin(f * PI) * 30 + sin(q) * 6), 3, 3, Color(0.75, 0.91, 1, 1 - f))
	for u in g.units:
		if u.kind != "army" or not (u.owner == Game.LOCAL or g.visible.has(u.prov)):
			continue
		# Fiery Weapons: the blows land double, flames burst along the weapons and "×2" rises
		if u.get("fieryHit") != null and g.t - u.fieryHit <= 1:
			var f: float = g.t - u.fieryHit
			var K := UKK * 1.6
			var c := Vector2(u.x, u.y - 20 * K)
			_glow(c, 70 * K * (0.6 + f), 0.6, [Color(1, 0.94, 0.59, 0.9), Color(0.78, 0.16, 0.08, 0)], 1 - f)
			for k in 7:
				var a: float = k * 0.9 + u.id
				var fl := (1 - f) * (9 + (k % 3) * 3) * K
				_flame(c + Vector2(cos(a) * 34 * K, sin(a) * 14 * K - f * 26 * K), fl * 0.5, fl * 2, Color("#ff7a2c") if k % 2 else Color("#ffd34d"), Color(1, 1, 1, 0))
			var p := c + Vector2(-18, -50 * K - f * 30 * K)
			v.draw_string_outline(_font(), p, "×2", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, 6, OL)
			v.draw_string(_font(), p, "×2", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color("#ffd34d"))
		# Rock Armor: plates of stone circle the army while the shield holds; a stone bar shows what is left
		var rk = u.get("rock")
		var ring := _army_ring(u) if rk != null or u.get("rockBroke") != null else Vector2.ZERO
		var ac := Vector2(u.x, u.y)
		var ub = u.get("battle")
		if Duel.ON and ub is Dictionary and ub.get("ln") is Dictionary and (rk != null or u.get("rockBroke") != null):   # (0.43.2: round its line in battle)
			var bc := g.battle_center(int(ub.prov))
			var dir := _camp_dir(ub, int(u.owner), ub.get("order", []))
			ac = Vector2(bc[0] + dir * 33 * sqrt(UKK), bc[1] + 16)
			ring = Vector2(44, 80)
		if rk != null and rk.hp > 0 and Art.fx_info("rock_armor") != null:   # (0.42.7: Daniel's rocks, round the whole army)
			var nr := 0 if ac != Vector2(u.x, u.y) else 8   # (0.43.3: in battle each soldier carries his own)
			for k in nr:
				var q := t * 0.8 + k * TAU / nr
				var depth := sin(q)   # (-1 behind the army, 1 in front)
				var x := Vector2(ac.x + cos(q) * ring.x, ac.y - 14 + sin(q) * ring.y - 6 * sin(t * 2.0 + k))
				Art.fx(v, "rock_armor", x, (k + u.id) % 6, 12.0 * (0.85 + 0.15 * depth), Color(0.72 + 0.28 * (depth + 1) / 2, 0.72 + 0.28 * (depth + 1) / 2, 0.72 + 0.28 * (depth + 1) / 2, 1))
			PixBars.draw(v, "bar_small", Vector2(ac.x, ac.y + ring.y + 10), 44.0, 0.85, [[0.0, float(rk.hp) / float(rk.max), Color("#a8a29a")]])
		elif rk != null and rk.hp > 0:
			for k in 6:
				var q := t * 0.8 + k * TAU / 6
				var x := Vector2(ac.x + cos(q) * 34, ac.y - 16 + sin(q) * 12)
				v.draw_colored_polygon(PackedVector2Array([x + Vector2(-6, 4), x + Vector2(-4, -5), x + Vector2(4, -6), x + Vector2(7, 2), x + Vector2(2, 6)]), Color("#a8a29a"))
			var w := 44.0
			var bar := Rect2(ac.x - w / 2, ac.y + 14, w, 5)
			v.draw_rect(bar, OL)
			v.draw_rect(Rect2(bar.position + Vector2(1, 1), Vector2((w - 2) * clampf(rk.hp / rk.max, 0, 1), 3)), Color("#a8a29a"))
		elif u.get("rockBroke") != null and g.t - u.rockBroke < 1.0 and Art.fx_info("rock_armor") != null:   # (the rocks fly apart)
			var f: float = g.t - u.rockBroke
			for k in 8:
				var q := k * TAU / 8
				Art.fx(v, "rock_armor", Vector2(ac.x + cos(q) * (ring.x + f * 40), ac.y - 14 + sin(q) * ring.y - sin(f * PI) * 26 + f * f * 30), (k + u.id) % 6, 12.0, Color(1, 1, 1, 1 - f), false, f * 4.0 * (1 if k % 2 else -1))
		elif u.get("rockBroke") != null and g.t - u.rockBroke < 1.0:
			var f: float = g.t - u.rockBroke
			for k in 6:
				var q := k * TAU / 6
				_disc(Vector2(ac.x + cos(q) * (34 + f * 30), ac.y - 16 + sin(q) * 12 + f * 20), 4, 3, Color(0.66, 0.64, 0.6, 1 - f))


## 0.42.7: the half-widths of the ring round army u's figures (the same layout as MapView._army), with room for the
## Rock Armor's stones outside them.
func _army_ring(u: Dictionary) -> Vector2:
	var K := UKK
	var n: int = maxi(1, v.army_figures(u).size()) if v != null else 1
	var per := n if n <= 3 else 4 if n <= 8 else 5
	var half_w := maxf(18.0 * K, (per - 1) * 15.0 * K / 2 + 14.0 * K)
	var rx := half_w + 8.0 * K
	return Vector2(rx + 10.0, maxf(11.0 * K, rx * 0.4) + 6.0)


## 2026-12-06: Highwaymen (web: v101.js / v102.js): over each of your Thug Dens that borders another nation, the
## extra gold its Thugs bring in, a golden number beside a coin.
func _highwaymen(g: Game, t: float) -> void:
	if not g.is_sw(Game.LOCAL) or not g.tech_of(Game.LOCAL, "traderoutes"):
		return
	for p in g.extras:
		if not g.visible.has(p) or not g.buildings.has(p) or g.buildings[p].owner != Game.LOCAL or not g.den_borders(p, Game.LOCAL):
			continue
		for e in g.extras[p]:
			if e.type != "market" or int(e.get("thugs", 0)) <= 0:
				continue
			var c: Array = g.G.provs[p].ic
			var o: Array = g.bslot_of(p, int(e.slot))
			_coin_label(Vector2(c[0] + o[0], c[1] + o[1] - 74 + sin(t * 2.2 + p) * 3), int(e.thugs))


## A small golden number with a coin of the same size beside it, centred on at (web: v102.js coinLabel).
func _coin_label(at: Vector2, n: int) -> void:
	var txt := str(n)
	var fs := 22
	var fnt := _font()
	var tw := fnt.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var r := 10.0
	var gap := 4.0
	var x0 := at.x - (tw + gap + r * 2) / 2
	var base := Vector2(x0, at.y + fs * 0.35)
	v.draw_string_outline(fnt, base, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 5, OL)
	v.draw_string(fnt, base, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color("#ffd34f"))
	var cc := Vector2(x0 + tw + gap + r, at.y)
	v.draw_circle(cc, r, Color("#f4c44f"))
	v.draw_arc(cc, r, 0, TAU, 24, OL, 2.6, true)
	v.draw_arc(cc, r - 4, 0, TAU, 20, Color("#c99a2c"), 1.6, true)


## A wooden bridge across a river border at m, the border running at angle ang, built to fraction f (0.47.21: Daniel's
## pictures: the one of his four views nearest to the way you cross, mirrored when it leans the other way; its planks
## show bit by bit while it is being built).
func _bridge_art(m: Vector2, ang: float, f: float) -> void:
	var way := Vector2.from_angle(ang + PI / 2)
	if way.x < 0:
		way = -way
	var deg := rad_to_deg(absf(atan2(way.y, way.x)))
	var nm := "bridge_side" if deg < 10 else "bridge_diag" if deg < 29 else "bridge_steep" if deg < 62 else "bridge_up"
	var sp = Art.get_sprite("marks", "common", nm + ".png")
	if sp == null or f <= 0:
		return
	var w: float = sp.tex.get_width()
	var h: float = sp.tex.get_height()
	var up := nm == "bridge_up"
	var src := Rect2(0, h * (1 - f), w, h * f) if up else Rect2(0, 0, w * f, h)
	var s: float = 1.0 / float(sp.scale)
	v.draw_set_transform(m, 0, Vector2(-s if way.y > 0 and not up and deg >= 10 else s, s))   # (drawn rising to the right)
	v.draw_texture_rect_region(sp.tex, Rect2(src.position - Vector2(w, h) / 2, src.size), src)
	v.draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
