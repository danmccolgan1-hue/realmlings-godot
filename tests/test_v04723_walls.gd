extends RefCounted
## 0.47.23: a wall goes by who holds land beside it: nobody, and it is neutral and lets everyone through; one nation, and
## it is that nation's (a storm can empty both sides).

const V19 := preload("res://tests/test_v04719.gd")


func run() -> Array:
	var errs := []
	var w := V19.new()._world(["difficult", "difficult", "difficult"])
	var g: Game = w[0]
	var o: int = w[1][0]
	var x: int = w[1][1]
	var p := -1
	var q := -1
	for a in g.G.provs.size():
		for n in g.open_nbr[a]:
			if p < 0 and not g.buildings.has(a) and not g.buildings.has(int(n.q)):
				p = a
				q = int(n.q)
	if p < 0:
		return ["no empty land for the test"]
	Scenario.effect(g, {"kind": "give_prov", "player": 2, "prov": p})
	if not g.raise_wall(p, q, o, p):
		return ["the wall wasn't raised"]
	var k := Game.link_key(p, q)
	if g.gate_ctl(k) != o or g.gate_lets(g.gate_ctl(k), x):
		errs.append("a wall with one owner: gate %d, not %d" % [g.gate_ctl(k), o])
	g.buildings.erase(p)
	if g.gate_ctl(k) != 0 or not g.gate_lets(g.gate_ctl(k), x) or not g.gate_lets(g.gate_ctl(k), o):
		errs.append("no owner: the wall isn't neutral (gate %d)" % g.gate_ctl(k))
	Scenario.effect(g, {"kind": "give_prov", "player": 3, "prov": q})
	if g.gate_ctl(k) != x or g.gate_lets(g.gate_ctl(k), o):
		errs.append("the other side's owner doesn't hold the gate (%d, not %d)" % [g.gate_ctl(k), x])
	Scenario.effect(g, {"kind": "give_prov", "player": 2, "prov": p})
	if g.gate_ctl(k) != o:
		errs.append("both sides held: the gate isn't its home's (%d)" % g.gate_ctl(k))
	return errs
