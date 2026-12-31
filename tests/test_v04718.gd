class_name TestV04718
extends RefCounted
## 0.47.18: a gang in a nation's colors with its slingers behind, a player's occupation for the ally it helps, and what a
## "never keeps" nation may occupy and take.


func run() -> Array:
	var errs := []
	var g := Scenario.start(TestV04712.new()._mission(3))
	var me := Game.HOST
	var a: int = g.scn.slots[2]
	var b: int = g.scn.slots[3]
	# the gang: two effects, one band, the slingers in its back row
	var p: int = range(g.G.provs.size()).filter(func(q): return g.nation_of(q) == 0 and not g.G.provs[q].get("lake", false) and not g.units.any(func(u): return u.prov == q))[0]
	var n0 := g.units.size()
	Scenario.effect(g, {"kind": "mob", "what": "gang:d-sword", "n": 20.0, "prov": p, "item": "", "looks": 2})
	Scenario.effect(g, {"kind": "mob", "what": "gang:rng-swamp", "n": 8.0, "prov": p, "item": "", "looks": 2})
	var band: Dictionary = g.units[-1]
	if g.units.size() != n0 + 1 or g.troop_count(band) != 28 or int(band.get("looks", 0)) != a or band.owner != Game.RAIDERS or Art.worn_by(band, band.owner) != a:
		errs.append("gang: %d new armies, %s" % [g.units.size() - n0, band.troops])
	var lay = g.row_layout(band)
	if lay is Dictionary and int(lay.b.get("rng-swamp", 0)) != 8:
		errs.append("gang: its slingers stand %s" % [lay])
	Scenario.effect(g, {"kind": "mob", "what": "gang:d-sword", "n": 5.0, "prov": p, "item": ""})
	if g.units.size() != n0 + 2:
		errs.append("gang: bandits joined a band of another look")
	# a player who helps b against a occupies for b
	for o in [a, b]:
		g.nations[o].orders = {}
		g.met[o] = true
	g.wars = []
	g.units = g.units.filter(func(u): return u.owner != a and u.owner != Game.RAIDERS)
	var w := g.new_war(a, b, null)
	var h := g.new_war(a, me, w.id)
	h.joined = b
	var q: int = g.provs_of(a).filter(func(x): return x != g.capital_of(a) and g.occ.get(x) == null)[0] if g.provs_of(a).size() > 1 else g.capital_of(a)
	g.in_seat(me, func(): g.new_army(q, {"d-sword": 40}))
	var before := g.warscore(w, b)
	for i in 40000:
		g.t += 0.05
		g.step_war(g.t)
		if g.occ.has(q):
			break
	if g.occ.get(q) != b or g.warscore(w, b) <= before:
		errs.append("helper: %s occupies, warscore %d to %d" % [g.occ.get(q), before, g.warscore(w, b)])
	return errs
