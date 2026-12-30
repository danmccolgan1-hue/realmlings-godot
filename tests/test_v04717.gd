class_name TestV04717
extends RefCounted
## 0.47.17: Proxy War exhaustion, a full war with an ally who joined, land an ally occupies, missions without fort
## grudges or beasts' own drops, soldiers a behavior prefers, and staying out of the swamp.


func run() -> Array:
	var errs := []
	_war(errs)
	_mission(errs)
	_walls(errs)
	return errs


func _walls(errs: Array) -> void:
	var s := Sound.new()
	for i in Sound.WALL_TAKES:
		s.wall_buf.append(load("res://assets/audio/sfx/bat_wall_%d.mp3" % (i + 1)))
	if s.wall_buf.has(null):
		errs.append("walls: a take is missing")
	var at := []
	var heard := {}
	var was = null
	for i in 40000:   # (2000 s of two walls being torn down)
		var x = s.wall_take(i * 0.05)
		if x != null:
			at.append(i * 0.05)
			heard[x] = true
			if x == was:
				errs.append("walls: the same take twice running")
			was = x
	var gaps := range(1, at.size()).map(func(i): return at[i] - at[i - 1])
	if gaps.min() < 4.99 or gaps.max() > 10.06 or heard.size() < Sound.WALL_TAKES - 1:
		errs.append("walls: gaps %.2f to %.2f, %d takes heard" % [gaps.min(), gaps.max(), heard.size()])
	s.free()


func _war(errs: Array) -> void:
	var g := Scenario.start(TestV04712.new()._mission(3))
	var me := Game.HOST
	var a: int = g.scn.slots[2]
	var b: int = g.scn.slots[3]
	for o in [a, b]:
		g.nations[o].orders = {}
		g.met[o] = true
	g.wars = []
	var w := g.new_war(me, a, null)
	var pw := g.new_war(me, b, w.id)
	if not g.war_shield(b, me) or g.exhaustion_of(pw) != 0:
		errs.append("war: a joined ally isn't shielded, or tired at once")
	var k: String = g.nations[b].design.inf
	g.note_lost(b, k, 5)
	if g.exhaustion_of(pw) <= 0:
		errs.append("exhaustion: soldiers lost don't count")
	g.note_lost(b, k, 500)
	if g.exhaustion_of(pw) != 100:
		errs.append("exhaustion: %d after a massacre" % g.exhaustion_of(pw))
	for r in g.W("declareCost"):
		g.stock[r] = 0
	if g.full_war(b):
		errs.append("full war: free of charge")
	for r in g.W("declareCost"):
		g.stock[r] = 1000
	if not g.full_war(b) or g.war_shield(b, me) or pw.get("proxy") != null or pw.parent != null or g.stock.gold >= 1000:
		errs.append("full war: not one")
	pw.base = 100.0
	if g.warscore(pw, me) != 100 or g.demand_max(100, me, b) < 1:
		errs.append("full war: no land to demand")
	g.end_war(w)
	if not g.at_war(me, b):
		errs.append("full war: it ended with the other one")
	# an ally of mine who came to help occupies for me; what an ally holds by a war of its own is mine to take
	g.wars = []
	w = g.new_war(me, a, null)
	var hw := g.new_war(a, b, w.id)
	hw.joined = me
	if g.war_lead(b, a) != me:
		errs.append("helper: fights for %d" % g.war_lead(b, a))
	var p: int = g.provs_of(a)[0]
	g.occ[p] = b
	g.dipl_state()
	if g.takeable(p, me):
		errs.append("takeable: a stranger's occupation")
	g.form_alliance(me, b, me)
	if not g.takeable(p, me):
		errs.append("takeable: not what an ally occupies")


func _mission(errs: Array) -> void:
	var g := Scenario.start(TestV04712.new()._mission(3))
	var o: int = g.scn.slots[2]
	var N: Dictionary = g.nations[o]
	for x in g.opinion_parts(o, Game.HOST):
		if "on their border" in x[0]:
			errs.append("opinion: forts count in a mission")
	var beast = Scenario.place_mob(g, 0, "bogwalker", {}, 1)
	if beast == null or not beast.get("placed", false) or not beast.get("primal", false):
		errs.append("a placed beast isn't marked")
	var swamp := range(g.G.provs.size()).filter(func(p): return g.G.provs[p].terrain == "swamp" and g.nation_of(p) != o)
	N.race = "realm"
	N.orders = {"ai": {"stay_off": true}}
	if g.race(o) == "realm":
		if swamp.is_empty() or Scenario.may_take(g, o, swamp[0]):
			errs.append("stay off: the swamp is open")
		Scenario.note_held(g, o, swamp[0])
		if not Scenario.may_take(g, o, swamp[0]):
			errs.append("stay off: not even land it held")
	N.orders = {"ai": {"prefer": "cav"}}
	if Ai.favorite(g, N, false) != "" or Ai.favorite(g, N, true) != N.design.cav or not g.DSTATS[N.design.cav].get("cav", false):
		errs.append("prefers riders: %s, %s" % [Ai.favorite(g, N, false), Ai.favorite(g, N, true)])
