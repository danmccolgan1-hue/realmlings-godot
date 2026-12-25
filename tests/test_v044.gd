extends RefCounted
## 0.44.18 (Daniel): a Wayfinder may be sent into a province with bandits or a boss: he explores it and runs back.


func run() -> Array:
	var errs := []
	var keep := Game.QUESTS
	Game.QUESTS = false
	for ld in ["finn", "taal", "cerathon"]:   # (a Wayfinder, a Strider, a Scout)
		for kind in ["bandits", "boss"]:
			_scout(errs, kind, ld)
	Game.QUESTS = keep
	return errs


var clock := 1.0


func _scout(errs: Array, kind: String, ld: String) -> void:
	var g := Game.new_practice("ember", ld)
	kind = "%s (%s)" % [kind, g.race()]
	g.started = true
	g.paused = false
	var w = null
	for u in g.units:
		if u.owner == Game.LOCAL and u.kind == g.WAYFINDER:
			w = u
	if w == null:
		errs.append("%s: no Wayfinder to test with" % kind)
		return
	var q := -1
	for n in g.all_nbr[w.prov]:
		if not g.buildings.has(n) and g.open_nbr[w.prov].any(func(e): return e.q == n):
			q = n
			break
	var foe := g.new_army(q, {"d-sword": 10})
	foe.owner = Game.RAIDERS
	foe.bandit = true
	foe.seen = true
	if kind.begins_with("boss"):
		foe.boss = "test"
		foe.name = "a test monster"
	g.wf.erase(q)
	g.known.erase(q)
	g.compute_fog()
	var home: int = w.prov
	if not g.do("order", [w, q]):
		errs.append("%s: a Wayfinder can't be sent into a province with %s (%s)" % [kind, kind, g.wayfinder_no_route(w, q)])
		return
	for i in 600:
		clock += 0.1
		g.update(clock)
	if not g.explored.has(q):
		errs.append("%s: the province wasn't explored" % kind)
	if not g.units.has(w):
		errs.append("%s: the Wayfinder died" % kind)
	elif w.prov == q:
		errs.append("%s: the Wayfinder stayed in the province" % kind)
	elif w.prov != home:
		errs.append("%s: the Wayfinder ran to %d, not back home %d" % [kind, w.prov, home])
