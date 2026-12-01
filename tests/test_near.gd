extends RefCounted
## 0.19.7 battles by distance (Game.RULES19, turned on here): armies fight within 120 (a boss 240), across a border
## without a wall, in the standing army's province; monsters chase inside their own province only; a Wayfinder or
## Mason within reach of an enemy is killed; an army sent into a province with an enemy marches at it; retreating
## armies aren't caught; friends join within reach. Two copies of a computer war stay alike.

var errs := []

func run() -> Array:
	errs = []
	var keep := Game.RULES19
	Game.RULES19 = true
	_border()
	_range_and_join()
	_wall()
	_monsters()
	_civilians()
	_engage()
	_two_copies()
	Game.RULES19 = keep
	return errs


func _world() -> Game:
	var g := Game.new_world("ember", "havva", ["easy", "easy"])
	g.ai_frozen = true
	g.paused = false
	g.battle_rand = func(): return 0.5
	g.units = g.units.filter(func(u): return u.kind != "army")   # (no gangs, no starting armies)
	g.travelers.clear()
	for o in g.nations:
		g.met[o] = true
	return g


func _foe(g: Game) -> int:
	var foe: int = g.nations.keys().filter(func(o): return o != Game.HOST)[0]
	if not g.at_war(Game.HOST, foe):
		g.new_war(Game.HOST, foe, null)
	return foe


func _army(g: Game, owner: int, p: int, xy: Array, n := 5) -> Dictionary:
	var a := g.new_army(p, {"d-sword": n})
	a.owner = owner
	a.x = xy[0]
	a.y = xy[1]
	a.moving = false
	a.arrived = 0.0
	return a


## Two neighbouring land provinces without settlements and a point inside each, `gap` apart across their border.
func _pair(g: Game, gap: float) -> Dictionary:
	for p in g.G.provs.size():
		if g.G.provs[p].terrain == "water" or g.buildings.has(p) or not g.G.provs[p].has("inner"):
			continue
		for q in g.all_nbr[p]:
			if q < p or g.G.provs[q].terrain == "water" or g.buildings.has(q) or not g.G.provs[q].has("inner"):
				continue
			var cp: Array = g.G.provs[p].ic
			var cq: Array = g.G.provs[q].ic
			var m := (Vector2(cp[0], cp[1]) + Vector2(cq[0], cq[1])) / 2
			var dir := (Vector2(cq[0], cq[1]) - Vector2(cp[0], cp[1])).normalized()
			var a := Geo.clamp_into(g.G.provs[p], m.x - dir.x * gap / 2, m.y - dir.y * gap / 2)
			var b := Geo.clamp_into(g.G.provs[q], m.x + dir.x * gap / 2, m.y + dir.y * gap / 2)
			var d := Vector2(a[0], a[1]).distance_to(Vector2(b[0], b[1]))
			if absf(d - gap) < 15 and Geo.in_poly(a[0], a[1], g.G.provs[p].inner) and Geo.in_poly(b[0], b[1], g.G.provs[q].inner):
				return {"p": p, "q": q, "a": a, "b": b}
	return {}


func _border() -> void:
	var g := _world()
	var foe := _foe(g)
	var P := _pair(g, 100)
	if P.is_empty():
		errs.append("border: no pair of provinces found")
		return
	var a := _army(g, Game.HOST, P.p, P.a)
	var b := _army(g, foe, P.q, P.b)
	b.moving = true   # on the march: the battle is in the standing army's province
	b.path = [{"x": P.b[0] + 50, "y": P.b[1]}]
	g.step_battles(g.t)
	if a.get("battle") == null or b.get("battle") == null:
		errs.append("border: armies 100 apart across a border didn't fight")
		return
	if a.battle.prov != P.p or b.prov != P.p:
		errs.append("border: the battle is in %d (the moving army in %d), not the standing army's %d" % [a.battle.prov, b.prov, P.p])
	if b.moving or not b.path.is_empty():
		errs.append("border: the caught army kept marching")
	# the other way round
	var g2 := _world()
	var foe2 := _foe(g2)
	var a2 := _army(g2, Game.HOST, P.p, P.a)
	var b2 := _army(g2, foe2, P.q, P.b)
	a2.moving = true
	g2.step_battles(g2.t)
	if a2.get("battle") == null or a2.battle.prov != P.q:
		errs.append("border: with the other army standing, the battle isn't in its province")
	# retreating armies aren't caught
	var g3 := _world()
	var foe3 := _foe(g3)
	var a3 := _army(g3, Game.HOST, P.p, P.a)
	a3.retreating = true
	_army(g3, foe3, P.q, P.b)
	g3.step_battles(g3.t)
	if a3.get("battle") != null:
		errs.append("border: a retreating army was caught")


func _range_and_join() -> void:
	var g := _world()
	var foe := _foe(g)
	var P := _pair(g, 100)
	var c: Array = g.G.provs[P.p].ic
	var a := _army(g, Game.HOST, P.p, [c[0] - 100, c[1]])
	var b := _army(g, foe, P.p, [c[0] + 100, c[1]])
	g.step_battles(g.t)
	if a.get("battle") != null:
		errs.append("range: armies 200 apart in one province fought")
	b.x = c[0] + 15
	g.step_battles(g.t)
	if a.get("battle") == null:
		errs.append("range: armies 115 apart didn't fight")
		return
	var far := _army(g, Game.HOST, P.p, [c[0] - 100 - 260, c[1]])
	var near := _army(g, Game.HOST, P.p, [c[0] - 100 - 60, c[1] + 40])
	g.step_battles(g.t)
	if near.get("battle") == null:
		errs.append("join: a friend 70 from the fight didn't join")
	if far.get("battle") != null:
		errs.append("join: a friend 260 from the fight joined")


func _wall() -> void:
	var g := _world()
	var foe := _foe(g)
	var P := _pair(g, 100)
	var i := -1
	for k in g.world.edges.size():
		var e: Dictionary = g.world.edges[k]
		if (e.a == P.p and e.b == P.q) or (e.a == P.q and e.b == P.p):
			i = k
	if i < 0:
		errs.append("wall: no edge between the provinces")
		return
	g.walls[i] = true
	g.walls_ver += 1
	var a := _army(g, Game.HOST, P.p, P.a)
	_army(g, foe, P.q, P.b)
	g.step_battles(g.t)
	if a.get("battle") != null:
		errs.append("wall: armies fought through a standing wall")
	g.walls.erase(i)
	g.walls_ver += 1
	g.step_battles(g.t)
	if a.get("battle") == null:
		errs.append("wall: armies didn't fight once the wall was down")


func _monsters() -> void:
	var g := _world()
	var P := _pair(g, 100)
	var c: Array = g.G.provs[P.p].ic
	var m := g.spawn_monster(P.p, GameData.c("MONSTERS").keys()[0], 3)
	m.x = c[0]
	m.y = c[1]
	var a := _army(g, Game.HOST, P.p, Geo.clamp_into(g.G.provs[P.p], c[0] + 220, c[1]))
	var d0 := JS.hypot(a.x - m.x, a.y - m.y)
	if d0 <= 120:
		errs.append("monsters: test setup too close (%d)" % d0)
	for i in 60:
		g.t += 0.05
		g.step_patrols(g.t, 0.05)
		g.step_battles(g.t)
		if m.get("battle") != null:
			break
	if m.get("battle") == null:
		errs.append("monsters: a monster didn't chase down an army %d away in its province" % d0)
	if m.prov != P.p:
		errs.append("monsters: the monster left its province")
	# across the border: no fight, no chase
	var g2 := _world()
	var m2 := g2.spawn_monster(P.p, GameData.c("MONSTERS").keys()[0], 3)
	m2.x = P.a[0]
	m2.y = P.a[1]
	var a2 := _army(g2, Game.HOST, P.q, P.b)
	for i in 20:
		g2.t += 0.05
		g2.step_patrols(g2.t, 0.05)
		g2.step_battles(g2.t)
	if m2.get("battle") != null or a2.get("battle") != null or m2.get("chasing", false):
		errs.append("monsters: a monster fought or chased an army in the next province")
	# a boss reaches 240
	if g2.reach_of({"boss": "x"}, a2) != 240.0 or g2.reach_of(m2, a2) != 120.0:
		errs.append("monsters: reach isn't 240 for a boss and 120 otherwise")


func _civilians() -> void:
	var g := _world()
	var foe := _foe(g)
	var P := _pair(g, 100)
	var w = g.units.filter(func(u): return u.kind == g.WAYFINDER and u.owner == Game.HOST)[0]
	_army(g, foe, P.q, P.b)
	w.prov = P.p
	w.x = P.a[0]
	w.y = P.a[1]
	w.moving = false
	g.step_scouts(g.t)
	if g.units.has(w):
		errs.append("civilians: a Wayfinder 100 from an enemy army lived")
	var g2 := _world()
	var foe2 := _foe(g2)
	var P2 := _pair(g2, 200)
	if P2.is_empty():
		return
	var w2 = g2.units.filter(func(u): return u.kind == g2.WAYFINDER and u.owner == Game.HOST)[0]
	_army(g2, foe2, P2.q, P2.b)
	w2.prov = P2.p
	w2.x = P2.a[0]
	w2.y = P2.a[1]
	w2.moving = false
	g2.step_scouts(g2.t)
	if not g2.units.has(w2):
		errs.append("civilians: a Wayfinder 200 away across a border was killed")
	# a monster chases a Mason in its province and kills him
	var g3 := _world()
	var c: Array = g3.G.provs[P.p].ic
	var m := g3.spawn_monster(P.p, GameData.c("MONSTERS").keys()[0], 3)
	m.x = c[0]
	m.y = c[1]
	var ms = g3.units.filter(func(u): return u.kind == Game.MASON and u.owner == Game.HOST)[0]
	ms.prov = P.p
	var at := Geo.clamp_into(g3.G.provs[P.p], c[0] + 200, c[1])
	ms.x = at[0]
	ms.y = at[1]
	ms.moving = false
	ms.path = []
	for i in 60:
		g3.t += 0.05
		g3.step_patrols(g3.t, 0.05)
		g3.step_scouts(g3.t)
		if not g3.units.has(ms):
			break
	if g3.units.has(ms):
		errs.append("civilians: a monster didn't catch a Mason in its province")


## An army ordered into a province where an enemy stands far off marches at it and fights.
func _engage() -> void:
	var g := _world()
	var foe := _foe(g)
	var P := _pair(g, 100)
	var cq: Array = g.G.provs[P.q].ic
	var cp: Array = g.G.provs[P.p].ic
	var b := _army(g, foe, P.q, Geo.clamp_into(g.G.provs[P.q], cq[0] + (cq[0] - cp[0]) * 0.4, cq[1] + (cq[1] - cp[1]) * 0.4))
	var a := _army(g, Game.HOST, P.p, cp)
	g.known[P.q] = true
	g.explored[P.q] = 0
	g.wf[P.q] = true
	if not g.order(a, P.q, true):
		errs.append("engage: couldn't order the army there")
		return
	for i in 600:
		g.update(1.0 + i * 0.05)
		if a.get("battle") != null:
			break
	if a.get("battle") == null:
		errs.append("engage: an army sent to a province with an enemy never fought it (%d apart)" % JS.hypot(a.x - b.x, a.y - b.y))


## Two copies of a game with two computer nations at war, loaded from one save (as every player's is in
## multiplayer), played for three minutes, stay alike, and battles happen.
func _two_copies() -> void:
	var mk := func() -> Game:
		var g := Game.new_world("ember", "havva", ["moderate", "moderate", "moderate"])
		g.paused = false
		for o in g.nations:
			g.met[o] = true
		var ids: Array = g.nations.keys().filter(func(o): return o != Game.HOST)
		g.new_war(ids[0], ids[1], null)
		return g
	var g0: Game = mk.call()
	var text := g0.save_text()
	var a := Game.load_text(text)
	var b := Game.load_text(text)
	a.paused = false
	b.paused = false
	var fought := 0
	for i in 3600:
		a.update(1.0 + i * 0.05)
		b.update(1.0 + i * 0.05)
		if i % 20 == 0:
			fought = maxi(fought, a.battles.size())
		if i % 600 == 599 and a.checksum() != b.checksum():
			errs.append("two copies: they differ after %d s" % ((i + 1) / 20))
			return
	if fought == 0:
		errs.append("two copies: no battle in three minutes of war")
