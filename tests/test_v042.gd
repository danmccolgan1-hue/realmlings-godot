extends RefCounted
## 0.42.0 (Daniel's features of 2026-12-17): no war limit, Advanced Warfare (any border, Take Treasury, Disband
## Alliances, every relic raided), developed provinces and research cost, Purchase Wood / Food Surplus and the raids,
## Take Shelter! / All Clear!, recurring orders and orders that join an army, Riptide, gangs of every race.


func run() -> Array:
	var errs := []
	var keep := Game.QUESTS
	Game.QUESTS = false
	var g := Game.new_world("feat42", "havva", ["moderate", "moderate", "moderate"], "center", {}, {})
	var H: int = Game.HOST
	g.stock = {"gold": 1500, "wood": 1000, "food": 1000}
	var ns: Array = g.nations.keys()
	for o in ns:
		g.met[o] = true
	# --- no limit on wars; Advanced Warfare: any border
	if g.cap_break([[H, ns[0]], [H, ns[1]], [H, ns[2]]]):
		errs.append("the war limit is still there")
	var far := -1
	for o in ns:
		if not g.nations_border(H, o):
			far = o
	if far >= 0:
		if not str(g.declare_why(H, far)).contains("borders"):
			errs.append("a far nation can be declared on without Advanced Warfare: %s" % g.declare_why(H, far))
		g.tech.mil.done.append("advwar")
		if str(g.declare_why(H, far)).contains("borders"):
			errs.append("Advanced Warfare doesn't lift the border rule")
	else:
		g.tech.mil.done.append("advwar")
	# --- Take Treasury and Disband Alliances, at 100 warscore
	var foe: int = ns[0]
	var w = g.declare_war(H, foe)
	if w == null:
		w = g.war_between(H, foe)
	if w != null:
		if g.peace_check(w, "treasury") == "":
			errs.append("Take Treasury allowed below 100 warscore")
		g.add_score(w, H, 200.0)
		if g.warscore(w, H) >= g.W("total"):
			var fs: Dictionary = g.stock_of(foe)
			fs.gold = 400
			var g0: int = g.stock.gold
			g.make_peace(w, H, {"kind": "treasury"})
			if int(g.stock_of(foe).gold) != 0 or g.stock.gold <= g0:
				errs.append("Take Treasury: they keep %d gold, you have %d (had %d)" % [g.stock_of(foe).gold, g.stock.gold, g0])
	var b: int = ns[1]
	var c: int = ns[2]
	g.allies.append({"a": b, "b": c, "vs": H, "since": g.t})
	var w2 = g.declare_war(H, b)
	if w2 == null:
		w2 = g.war_between(H, b)
	if w2 != null:
		g.add_score(w2, H, 200.0)
		g.make_peace(w2, H, {"kind": "isolate"})
		if g.allied(b, c) or g.isolated_left(b) <= 0:
			errs.append("Disband Alliances: still allied %s, isolated %s" % [g.allied(b, c), g.isolated_left(b)])
		g.form_alliance(b, c, H)
		if g.allied(b, c):
			errs.append("an isolated nation made an alliance")
	# --- a fully developed province takes one off the research count
	var x: Dictionary = g.TECH_BY_ID["forts2"] if g.TECH_BY_ID.has("forts2") else g.TECHS[5]
	var mine := g.provs_of(H)
	var extra := []
	for p in g.G.provs.size():
		if mine.size() + extra.size() >= 11:
			break
		if not g.buildings.has(p) and not g.G.provs[p].get("lake", false):
			g.buildings[p] = {"stage": 0, "born": 0, "owner": H}
			extra.append(p)
	var c11 := g.tech_cost(x)
	g.devel[extra[0]] = {"lv": GameData.c("DEV").max, "add": {}, "luck": {}, "deep": false, "owner": H, "job": null}
	var c10 := g.tech_cost(x)
	if c10 >= c11:
		errs.append("research cost with a fully developed province: %d (was %d)" % [c10, c11])
	for p in extra:
		g.buildings.erase(p)
	g.devel.erase(extra[0])
	# --- Purchase Wood Surplus (shared wait with food)
	g.extras[g.capital] = g.extras_in(g.capital) + [{"type": "market", "slot": 5, "born": 0}]
	if g.surplus_why(g.capital, 5, "wood") == null:
		errs.append("Purchase Wood Surplus without the research")
	g.tech.gov.done.append("woodsurplus")
	g.tech.gov.done.append("foodsurplus")
	var gold0: int = g.stock.gold
	var wood0: int = g.stock.wood
	g.buy_surplus(g.capital, 5, "wood")
	if g.stock.gold != gold0 - 300 or g.stock.wood != wood0 + 100:
		errs.append("Wood Surplus: gold %d → %d, wood %d → %d" % [gold0, g.stock.gold, wood0, g.stock.wood])
	if g.surplus_why(g.capital, 5, "food") == null:
		errs.append("Food Surplus doesn't share the wait")
	# --- Take Shelter! / All Clear! / killed when occupied
	var cap: int = g.capital
	var wf = null
	for u in g.units:
		if u.kind == g.WAYFINDER and u.owner == H:
			wf = u
	wf.prov = cap
	wf.moving = false
	if g.shelter_why(wf) != null:
		errs.append("can't shelter in the capital: %s" % g.shelter_why(wf))
	g.take_shelter([wf])
	if g.units.has(wf) or g.sheltered_at(cap).size() != 1:
		errs.append("Take Shelter: still on the map")
	g.all_clear(cap)
	if not g.units.has(wf) or not g.sheltered.is_empty():
		errs.append("All Clear: not out")
	g.take_shelter([wf])
	g.kill_sheltered(cap)
	if g.units.has(wf) or not g.sheltered.is_empty():
		errs.append("occupation didn't kill the sheltering Wayfinder")
	# --- Riptide: a lone Grand Elemental breaks a wall and is gone
	var foe2: int = ns[0]
	if not g.at_war(H, foe2):
		g.truces.erase(Game.pair_key(H, foe2))
		g.declare_war(H, foe2)
	var q := -1
	var ei := -1
	for i in g.world.edges.size():
		var e: Dictionary = g.world.edges[i]
		if g.nation_of(e.a) == foe2 and not g.buildings.has(e.b) and not g.G.provs[e.b].get("lake", false):
			q = e.a
			ei = i
			break
	if q >= 0 and g.at_war(H, foe2):
		var e: Dictionary = g.world.edges[ei]
		g.walls[ei] = true
		e.open = false
		g.walls_ver += 1
		var el := g.new_army(e.b, {Game.GELEM_ID: 1})
		el.owner = H
		el.moving = false
		g.gelems.append({"owner": H, "until": g.t + 120.0})
		if g.riptide_why(el, q) != null:
			errs.append("Riptide: %s" % g.riptide_why(el, q))
		else:
			g.riptide(el, q)
			if g.walls.has(ei) or g.units.has(el):
				errs.append("Riptide: the wall stands (%s) or the elemental remains (%s)" % [g.walls.has(ei), g.units.has(el)])
	# --- gangs of every race
	var seen := {}
	for i in 30:
		var gang := g.spawn_bandit(cap)
		seen[str(gang.race)] = true
		g.units.erase(gang)
	if seen.size() != 3:
		errs.append("gangs' races: %s" % [seen.keys()])
	Game.QUESTS = keep
	errs.append_array(_orders())
	errs.append_array(_standoff())
	errs.append_array(_boss_figures(g))
	errs.append_array(_roll_and_retrofit())
	return errs


## 0.42.2: rolls stay below 1 (randf() could give exactly 1.0 and index past a list's end); a Difficult nation
## retrofits an army waiting at its Barracks to a stronger design of the same family, refunded if the army moves.
func _roll_and_retrofit() -> Array:
	var errs := []
	var g := Game.new_world("retro422", "havva", ["difficult", "easy"], "center", {}, {})
	for i in 2000:
		if g.roll() >= 1.0:
			errs.append("roll() reached 1")
			break
	if g.roll() > 0.99999995 or minf(1.0, 0.99999994) >= 1.0:
		errs.append("roll() isn't clamped below 1")
	var o: int = -1
	for k in g.nations:
		if g.nations[k].diff == "difficult":
			o = k
	var N: Dictionary = g.nations[o]
	var cap: int = g.cap_of(o)
	if not g.extras_in(cap).any(func(e): return e.type == "barracks"):
		g.add_start_extra(cap, "barracks")
	var base: String = "d-sword"
	var better := base + "-t422"
	g.DSTATS[better] = g.DSTATS[base].duplicate(true)
	g.DSTATS[better].atk = float(g.DSTATS[base].atk) + 5.0
	g.unit_defs[better] = g.unit_defs[base].duplicate(true)
	g.unit_defs[better].cost.gold = float(g.unit_defs[base].cost.get("gold", 0)) + 10.0
	var keep_inf: String = N.design.inf
	N.design.inf = better
	for a in g.units.duplicate():
		if a.kind == "army" and a.owner == o:
			g.units.erase(a)
	var a := g.new_army(cap, {base: 10})
	a.owner = o
	N.stock.gold = 2000
	Ai.retrofit(g, N)
	if a.get("aiRetro") == null:
		errs.append("a Difficult nation didn't start a retrofit at its Barracks")
		N.design.inf = keep_inf
		return errs
	if int(N.stock.gold) != 1900:
		errs.append("retrofit cost: stock %s, want 1900" % N.stock.gold)
	g.t = a.aiRetro.done
	Ai.retrofit(g, N)
	if a.troops.get(better, 0) != 10 or a.troops.has(base):
		errs.append("retrofit didn't finish: %s" % [a.troops])
	a.troops = {base: 10}
	Ai.retrofit(g, N)
	a.moving = true
	Ai.retrofit(g, N)
	if a.get("aiRetro") != null or int(N.stock.gold) != 1900 or a.troops.get(base, 0) != 10:
		errs.append("moving didn't cancel and refund: %s, stock %s" % [a.get("aiRetro"), N.stock.gold])
	a.moving = false
	N.stock.gold = 300
	Ai.retrofit(g, N)
	if a.get("aiRetro") != null:
		errs.append("retrofit spent below the gold reserve")
	N.diff = "moderate"
	N.stock.gold = 2000
	Ai.retrofit(g, N)
	if a.get("aiRetro") != null:
		errs.append("a Moderate nation retrofits")
	N.design.inf = keep_inf
	return errs


## Recurring orders and orders that join an army.
## 0.42.1: a boss in a battle gets no soldier figure (it fell back to a Realmling's beside the Scarab Army).
func _boss_figures(g: Game) -> Array:
	var errs := []
	var a := g.spawn_monster(g.capital, "boss-scarabs", 1)
	a.boss = "scarabs"
	if not MapEffects.fighters([a]).is_empty() or not MapEffects.battle_figures(MapEffects.fighters([a])).is_empty():
		errs.append("a boss still gets a battle figure")
	if Art.is_design(g, "b-scarabs"):
		errs.append("a boss counts as an Armory design (drawn as a soldier)")
	var gang := g.spawn_bandit(g.capital)
	if MapEffects.battle_figures(MapEffects.fighters([gang])).is_empty():
		errs.append("a gang lost its battle figures")
	return errs


func _orders() -> Array:
	var errs := []
	var g := Game.new_practice("ember", "cormac")
	g.stock = {"gold": 9000, "wood": 9000, "food": 9000}
	g.income.food = 50
	var k: String = g.to_kinds()[0]
	var target = null
	for a in g.units:
		if a.kind == "army" and a.owner == Game.LOCAL:
			target = a
	if target == null:
		errs.append("orders: no army to join")
		return errs
	if g.to_army(int(target.id)) == null:
		errs.append("orders: the army can't be reached")
	var n0: int = g.troop_count(target)
	var id := g.purchase_order({k: 2}, g.capital, int(target.id), true)
	if id < 0:
		errs.append("orders: couldn't place an order joining an army")
		return errs
	g.paused = false
	var real := 1.0
	while g.t < 400 and g.troop_count(target) < n0 + 2:
		real += 0.25
		g.update(real)
	if g.troop_count(target) < n0 + 2:
		errs.append("orders: the soldiers didn't join the army (%d, want %d)" % [g.troop_count(target), n0 + 2])
	var t1 := g.t
	while g.t < t1 + 30 and not g.train_orders[0].done:
		real += 0.25
		g.update(real)
	g.stock = {"gold": 9000, "wood": 9000, "food": 9000}
	g.income.food = 0
	g.step_recur()
	if g.train_orders.size() != 1:
		errs.append("orders: placed again without a food surplus")
	g.income.food = 50
	g.step_recur()
	if g.train_orders.size() < 2 or not g.train_orders[-1].get("recur", false):
		errs.append("orders: the recurring order wasn't placed again (%d orders)" % g.train_orders.size())
	return errs


## A siege from more than 150 from the outpost, fort or capital takes twice as long.
func _standoff() -> Array:
	var errs := []
	var got := []
	for dist in [60.0, 260.0]:
		var g := Game.new_world("siege42", "havva", ["moderate"], "center", {}, {})
		var foe: int = g.nations.keys()[0]
		var p: int = g.provs_of(foe)[0]
		g.truces.clear()
		g.tech.mil.done.append("advwar")
		g.stock = {"gold": 5000, "wood": 5000, "food": 5000}
		g.declare_war(Game.HOST, foe)
		if not g.at_war(Game.HOST, foe):
			return ["standoff: no war (%s)" % g.declare_why(Game.HOST, foe)]
		for v in g.units:   # (only our army there)
			if v.prov == p and v.owner == foe:
				v.prov = g.nations[foe].capital if g.nations[foe].capital != p else -1
		var a := g.new_army(p, {"d-sword": 5})
		var ic: Array = g.G.provs[p].ic
		a.x = float(ic[0]) + dist
		a.y = float(ic[1])
		a.moving = false
		g.war_last_t = g.t
		for i in 10:
			g.step_war(g.t + 0.5 * (i + 1))
		got.append(float(g.occ_prog.get(p, {}).get("f", 0.0)))
	if got[0] <= 0 or absf(got[1] * 2.0 - got[0]) > got[0] * 0.05:
		errs.append("standoff siege: near %.4f, far %.4f (want half)" % got)
	return errs
