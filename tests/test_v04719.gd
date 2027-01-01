extends RefCounted
## 0.47.19: the parts the computer's armies play in a war (WarRoles): who gets which, for how long, and that each is played.

const V12 := preload("res://tests/test_v04712.gd")

var errs := []


func run() -> Array:
	_parts()
	_lasting()
	_cutting()
	_roaming()
	return errs


## A realm with computer nations of these difficulties; the player's own first capital far from it all.
func _world(diffs: Array) -> Array:
	var sc: Dictionary = V12.new()._mission(3)
	var used: Array = [sc.player.start] + sc.computers.map(func(c): return c.start) + sc.preset.settlements.map(func(x): return x.prov)
	var free: Array = range(sc.map.provinces.size()).filter(func(i): return not sc.map.provinces[i].get("lake", false) and not used.has(i))
	while sc.computers.size() < diffs.size():
		sc.computers.append({"race": "realm", "start": free.pop_at(free.size() * 2 / 3), "leader": "", "ai": "moderate", "nation": {}})
	for i in diffs.size():
		sc.computers[i].ai = diffs[i]
		sc.computers[i].erase("behavior")
	var g := Scenario.start(Scenario.normalize(sc))
	g.started = true
	return [g, range(diffs.size()).map(func(i): return int(g.scn.slots[i + 2]))]


func _army(g: Game, o: int, n: int) -> Dictionary:
	Scenario.place_troops(g, o, g.capital_of(o), {g.nations[o].design.inf if g.nations.has(o) else "d-sword": n})
	return g.units[-1]


func _ally(g: Game, L: Array) -> void:
	for i in L.size():
		for j in range(i + 1, L.size()):
			g.allies.append({"a": L[i], "b": L[j], "t": g.t, "scripted": true})


func _roles(g: Game, L: Array) -> Array:
	g.t += 2.0
	for o in L:
		if g.nations.has(o):
			WarRoles.update(g, g.nations[o], g.enemies_of(o))
	return L.filter(func(o): return g.nations.has(o)).map(func(o): return WarRoles._by_strength(g, WarRoles.men(g, [o])).map(func(u): return u.get("warRole", "")))


func _is(what: String, got, want) -> void:
	if str(got) != str(want):
		errs.append("%s: %s, not %s" % [what, got, want])


func _strip(g: Game) -> void:
	g.units = g.units.filter(func(u): return u.kind != "army")


func _parts() -> void:
	# two Difficult and two Moderate, the Moderate ones weaker: a hunter, a pincer, two raiders
	var w := _world(["difficult", "difficult", "moderate", "easy"])
	var g: Game = w[0]
	var L: Array = w[1]
	_strip(g)
	_ally(g, L)
	for x in [[0, 30], [1, 24], [2, 12], [3, 10]]:
		_army(g, L[x[0]], x[1])
	_army(g, Game.HOST, 20)
	for o in L:
		g.new_war(o, Game.HOST, null)
	_is("four allies", _roles(g, L), [["hunter"], ["pincer"], ["raider"], ["raider"]])
	# Moderate and Easy alone
	w = _world(["moderate", "easy"])
	g = w[0]; L = w[1]
	_strip(g)
	_ally(g, L)
	_army(g, L[0], 12)
	_army(g, L[1], 30)
	_army(g, Game.HOST, 80)
	for o in L:
		g.new_war(o, Game.HOST, null)
	_is("moderate and easy, outnumbered", _roles(g, L), [["raider"], ["hunter"]])
	# Difficult and outnumbered
	w = _world(["difficult", "difficult"])
	g = w[0]; L = w[1]
	_strip(g)
	_ally(g, L)
	_army(g, L[0], 12)
	_army(g, L[1], 12)
	_army(g, Game.HOST, 60)
	for o in L:
		g.new_war(o, Game.HOST, null)
	_is("difficult, outnumbered", _roles(g, L), [["group"], ["group"]])
	# beside a human player
	w = _world(["difficult", "difficult", "difficult"])
	g = w[0]; L = w[1]
	_strip(g)
	_ally(g, [Game.HOST, L[0], L[1]])
	_army(g, Game.HOST, 40)
	_army(g, L[0], 12)
	_army(g, L[1], 20)
	_army(g, L[2], 10)
	for o in [Game.HOST, L[0], L[1]]:
		g.new_war(o, L[2], null)
	_is("beside a human", _roles(g, [L[0], L[1]]), [["raider"], ["shadow"]])


## A second war changes nothing; two sides that become one keep one hunter; peace ends it; a save keeps it.
func _lasting() -> void:
	var w := _world(["difficult", "difficult", "difficult"])
	var g: Game = w[0]
	var L: Array = w[1]
	_strip(g)
	for x in [[0, 30], [1, 20], [2, 10]]:
		_army(g, L[x[0]], x[1])
	g.new_war(L[0], L[2], null)
	_is("first war", _roles(g, [L[0]]), [["hunter"]])
	_army(g, Game.HOST, 90)
	g.new_war(Game.HOST, L[0], null)
	_is("a second, against a stronger one", _roles(g, [L[0]]), [["hunter"]])
	g.new_war(L[1], L[2], null)
	_is("another's own war", _roles(g, [L[1]]), [["hunter"]])
	_ally(g, [L[0], L[1]])
	var r := _roles(g, [L[1], L[0]])
	if r[1] != ["hunter"] or r[0] == ["hunter"]:
		errs.append("two hunters on one side: %s" % [r])
	var g2 := Game.load_text(g.save_text())
	_is("saved", WarRoles._by_strength(g2, WarRoles.men(g2, [L[0]])).map(func(u): return u.get("warRole", "")), ["hunter"])
	g.wars.clear()
	_is("peace", _roles(g, [L[0]]), [[""]])


## A cutter stays off while nobody fights, and takes a way out when the prey is in battle.
func _cutting() -> void:
	var w := _world(["difficult", "difficult"])
	var g: Game = w[0]
	var L: Array = w[1]
	_strip(g)
	_ally(g, L)
	_army(g, L[0], 40)
	var c := _army(g, L[1], 6)
	var t := _army(g, Game.HOST, 20)
	for o in L:
		g.new_war(o, Game.HOST, null)
	_roles(g, L)
	c.warRole = "cutter"
	var d := g.hops_list(int(t.prov))
	var N: Dictionary = g.nations[L[1]]
	var p := WarRoles.goal(g, N, c, g.enemies_of(L[1]))
	if p < 0 or d[p] < 2:
		errs.append("a cutter goes to %d, %s from its prey, with no battle on" % [p, d[p]])
	t.battle = {"prov": t.prov}
	p = WarRoles.goal(g, N, c, g.enemies_of(L[1]))
	if p < 0 or d[p] != 1:
		errs.append("a cutter goes to %d, %s from its prey in battle" % [p, d[p]])


## A wanderer keeps walking: the enemy's provinces if it roams out, its own side's if it roams at home.
func _roaming() -> void:
	for roam in ["out", "home"]:
		var w := _world(["difficult", "difficult"])
		var g: Game = w[0]
		var L: Array = w[1]
		_strip(g)
		_ally(g, L)
		for o in [L[0], Game.HOST]:   # (some land to walk about in)
			for p in g.open_nbr[g.capital_of(o)].map(func(n): return int(n.q)):
				if g.nation_of(p) == 0:
					g.buildings[p] = {"stage": 0, "born": -10.0, "owner": o}
		_army(g, L[1], 30)
		var a := _army(g, L[0], 15)
		for o in L:
			g.new_war(o, Game.HOST, null)
		_roles(g, L)
		a.warRole = "wanderer"
		a.roam = roam
		var been := {}
		for i in 12:
			var p := WarRoles.goal(g, g.nations[L[0]], a, [Game.HOST])
			been[p] = true
			if (g.nation_of(p) == Game.HOST) != (roam == "out"):
				errs.append("a wanderer (%s) goes to %d, the land of %d" % [roam, p, g.nation_of(p)])
				break
			a.prov = p
		if been.size() < 2:   # (the small test land)
			errs.append("a wanderer (%s) only went to %s" % [roam, been.keys()])
