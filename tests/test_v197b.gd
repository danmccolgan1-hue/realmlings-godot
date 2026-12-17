extends RefCounted
## 0.19.7's rule changes: develop times by level, the Lumber Mill's price, food to train, Army Power as
## shown, Pillage, and War Exhaustion (from a computer nation's demand, a forced demand at 100 warscore, and between
## two players in two copies that stay alike).

func run() -> Array:
	var errs := []
	_costs(errs)
	_develop(errs)
	_power(errs)
	_pillage(errs)
	_war_exh_ai(errs)
	_war_exh_players(errs)
	return errs


func _world() -> Game:
	var g := Game.new_world("ember", "havva", ["easy", "easy"])
	g.ai_frozen = true
	g.paused = false
	g.units = g.units.filter(func(u): return not u.get("bandit", false))
	for o in g.nations:
		g.met[o] = true
	return g


func _costs(errs: Array) -> void:
	var g := _world()
	if g.BUILD_DEFS.lumber.cost != {"gold": 25, "wood": 75}:
		errs.append("costs: a Lumber Mill costs %s, not 75 wood and 25 gold" % str(g.BUILD_DEFS.lumber.cost))
	if g.unit_defs[Game.MASON].cost.get("food", 0) != 10:
		errs.append("costs: a Mason doesn't cost 10 food")
	for k in ["d-sword", "d-spear", "d-club", "rng-realm"]:
		if g.unit_defs[k].cost.get("food", 0) != 20:
			errs.append("costs: %s doesn't cost 20 food" % k)
	for k in ["d-rider", "d-sw-ogre", "d-wd-champ"]:
		if g.unit_defs[k].cost.get("food", 0) != 40:
			errs.append("costs: %s doesn't cost 40 food" % k)
	var d := g.add_design({"name": "Test Lancer", "type": "cav", "weapon": "spear", "armor": "leather1"})
	var di := g.add_design({"name": "Test Pike", "type": "inf", "weapon": "spear", "armor": "leather1"})
	if g.unit_defs[d.id].cost.get("food", 0) != 40 or g.unit_defs[di.id].cost.get("food", 0) != 20:
		errs.append("costs: new Armory designs don't cost 20 / 40 food")
	# training takes the food, and refuses without it
	var cap := g.capital_of(Game.HOST)
	g.stock = {"gold": 1000, "wood": 1000, "food": 5}
	if g.train("capital", cap, Game.MASON):
		errs.append("costs: a Mason trained without 10 food")
	g.stock.food = 100
	if not g.train("capital", cap, Game.MASON) or g.stock.food != 90:
		errs.append("costs: training a Mason didn't take 10 food (food %d)" % g.stock.food)


func _develop(errs: Array) -> void:
	var g := _world()
	if [g.dev_time(0), g.dev_time(1), g.dev_time(2)] != [60.0, 120.0, 180.0]:
		errs.append("develop: times are %s, not 60/120/180 s" % str([g.dev_time(0), g.dev_time(1), g.dev_time(2)]))
	var cap := g.capital_of(Game.HOST)
	for k in Game.RES:
		g.stock[k] = 5000
	for lv in 3:
		if not g.start_develop(cap):
			errs.append("develop: couldn't start level %d" % (lv + 1))
			return
		var need := int(g.dev_time(lv))
		for i in need - 1:
			g.step_develop(1.0)
		if g.dev_rec(cap).lv != lv:
			errs.append("develop: level %d came before %d s" % [lv + 1, need])
		g.step_develop(1.0)
		if g.dev_rec(cap).lv != lv + 1:
			errs.append("develop: level %d didn't come after %d s" % [lv + 1, need])


func _power(errs: Array) -> void:
	var g := _world()
	var foot := g.power_of([{"owner": Game.HOST, "kind": "army", "troops": {"d-sword": 1}}]) * 10
	if absf(foot - 65.0) > 0.01:
		errs.append("power: a Footman shows %.2f, not 65" % foot)
	var ten := g.power_of([{"owner": Game.HOST, "kind": "army", "troops": {"d-sword": 10}}]) * 10
	if absf(ten - 650.0) > 0.1:
		errs.append("power: ten Footmen show %.1f, not 650" % ten)
	var champ := g.power_of([{"owner": Game.HOST, "kind": "army", "troops": {"d-wd-champ": 1}}]) * 10
	if champ < 150 or champ > 300:
		errs.append("power: a Champion shows %.0f (expected about 230, was 840 the old way)" % champ)


## An army of the player's in the computer nation's capital, which it has occupied, with a building there.
func _pillage(errs: Array) -> void:
	var g := _world()
	var foe: int = g.nations.keys()[0]
	g.new_war(Game.HOST, foe, null)
	var p := g.capital_of(foe)
	g.units = g.units.filter(func(u): return u.prov != p)
	if g.extras_in(p).is_empty():
		g.add_start_extra(p, "lumber")
	var n0 := g.extras_in(p).size()
	var a := g.new_army(p, {"d-sword": 5})
	a.moving = false
	if g.pillage_why(a) != "Occupy the province first":
		errs.append("pillage: allowed before the province is occupied (%s)" % g.pillage_why(a))
	g.occ[p] = Game.HOST
	g.stock = {"gold": 0, "wood": 0, "food": 1000}
	if not g.apply({"player": Game.HOST, "type": "start_pillage", "args": g.pack_args([a])}):
		errs.append("pillage: couldn't start (%s)" % g.pillage_why(a))
		return
	var list: Array = g.extras_in(p).duplicate()
	g.t += 30
	g.step_pillage()
	if g.extras_in(p).size() != n0 or a.get("pillage") == null:
		errs.append("pillage: finished, or stopped, after 30 s")
	g.t += 31
	g.step_pillage()
	if g.extras_in(p).size() != n0 - 1:
		errs.append("pillage: no building was destroyed after a minute")
		return
	var gone = list.filter(func(e): return not g.extras_in(p).has(e))[0]
	var cost: Dictionary = g.BUILD_DEFS[gone.type].cost
	for k in cost:
		if g.stock.get(k, 0) != int(cost[k]) + (1000 if k == "food" else 0):
			errs.append("pillage: got %s, not the %s's price %s" % [str(g.stock), gone.type, str(cost)])
			break
	# moving stops it
	if g.extras_in(p).is_empty():
		g.add_start_extra(p, "farm")
	g.start_pillage(a)
	a.moving = true
	g.t += 61
	g.step_pillage()
	if a.get("pillage") != null or g.extras_in(p).size() != n0 - 1 + (1 if n0 == 1 else 0):
		errs.append("pillage: an army on the move kept pillaging")


func _war_exh_ai(errs: Array) -> void:
	var g := _world()
	var foe: int = g.nations.keys()[0]
	var w = g.new_war(foe, Game.HOST, null)
	w.base = 60.0 if w.a == foe else -60.0
	w.demandAt = 0.0
	g.check_ai_demands(g.t)
	if g.demand == null:
		errs.append("war exhaustion: no demand at 60 warscore")
		return
	# (a new nation has only its capital to give, so the demand is for gold: refusing that costs nothing)
	g.answer_demand(false)
	if g.has_war_exh(w, Game.HOST):
		errs.append("war exhaustion: refusing a demand for gold started it")
	var q := _spare_prov(g, Game.HOST)
	g.demand = {"kind": "provs", "provs": [q], "war": w.id, "from": foe}
	g.answer_demand(false)
	if not g.has_war_exh(w, Game.HOST):
		errs.append("war exhaustion: refusing the demand didn't start it")
		return
	# 0.38.0: each point costs a third of what the enemy occupies (an outpost 1, a fort 5, the capital 10) of each
	# resource; nothing occupied, nothing to pay
	g.income = {"gold": 0, "wood": 0, "food": 0}
	g.stock = {"gold": 1000, "wood": 1000, "food": 1000}
	g.step_war_exh()
	if g.war_exh(w, Game.HOST) != 1 or g.stock.gold != 1000:
		errs.append("war exhaustion: with nothing occupied, %d and %s (expected 1, nothing paid)" % [g.war_exh(w, Game.HOST), str(g.stock)])
	g.buildings[q].stage = 1   # a fort (5) and the capital (10) occupied: 15, so 5 of each a point
	g.occ[q] = foe
	g.occ[g.capital_of(Game.HOST)] = foe
	g.step_war_exh()
	if g.war_exh(w, Game.HOST) != 2 or g.stock.gold != 990 or g.stock.wood != 990 or g.stock.food != 990:
		errs.append("war exhaustion: after the second payday %d and %s (expected 2, 990 each)" % [g.war_exh(w, Game.HOST), str(g.stock)])
	for i in 20:
		g.step_war_exh()
	g.stock = {"gold": 1000, "wood": 1000, "food": 1000}
	g.step_war_exh()
	if g.war_exh(w, Game.HOST) != 10 or g.stock.gold != 950:
		errs.append("war exhaustion: not capped at 10 costing 50 each (%d, %s)" % [g.war_exh(w, Game.HOST), str(g.stock)])
	if g.has_war_exh(w, foe) or g.war_exh_cost() != 50:
		errs.append("war exhaustion: the cost shown is %d, or the computer nation has it too" % g.war_exh_cost())
	# saved and loaded
	var c := Game.load_text(g.save_text(), g.world)
	if c == null or c.war_exh(c.wars[0], Game.HOST) != 10:
		errs.append("war exhaustion: not kept in a save")
	# fought back to 0 warscore: it ends
	var w3: Dictionary = c.wars[0]
	c.occ.clear()
	w3.base = 0.0
	c.step_war_exh()
	if c.has_war_exh(w3, Game.HOST):
		errs.append("war exhaustion: still there at 0 warscore")
	# at 100 warscore the computer imposes its terms without asking
	w.base = 100.0 if w.a == foe else -100.0
	w.demandAt = 0.0
	g.check_ai_demands(g.t)
	if g.demand != null or g.wars.has(w):
		errs.append("war exhaustion: at 100 warscore the computer still asked (or the war went on)")


## A province next to o's capital given to o (a new nation holds only its capital).
func _spare_prov(g: Game, o: int) -> int:
	var cap := g.capital_of(o)
	for q in g.all_nbr[cap]:
		if not g.buildings.has(q) and g.G.provs[q].terrain != "water":
			g.buildings[q] = {"stage": 0, "born": 0, "owner": o}
			g.compute_income()
			return q
	return -1


## Two players: a demand for provinces is asked; refusing it doesn't start War Exhaustion (0.38.0); two copies stay alike.
func _war_exh_players(errs: Array) -> void:
	var humans := {0: {"nation": {"name": "Bog Kings"}, "race": "swamp"}}
	var a := Game.new_world("ember", "cormac", ["human", "moderate"], "center", {}, {}, {"name": "Hosts"}, "realm", [], humans)
	var b := Game.load_text(a.save_text(), a.world)
	var copies := [a, b]
	var ids := a.seat_ids()
	var H: int = Game.HOST
	var S: int = ids[1]
	for g in copies:
		g.paused = false
		g.ai_frozen = true
		for x in ids:
			for y in ids:
				if x != y:
					g.seats[x].met[y] = true
		g.new_war(H, S, null)
		var w0: Dictionary = g.war_between(H, S)
		w0.base = 60.0 if w0.a == H else -60.0
	var w: Dictionary = a.war_between(H, S)
	var q := _spare_prov(a, S)
	_spare_prov(b, S)
	var provs: Array = [q]
	for g in copies:
		g.apply({"player": H, "type": "make_peace", "args": g.pack_args([g.war_between(H, S), H, {"kind": "provs", "provs": provs}])})
	if not a.at_war(H, S):
		errs.append("players: a demand below 100 was imposed without asking")
		return
	var r = a.in_seat(S, func():
		for x in a.dipl_state().reqs:
			if x.kind == "h_demand":
				return x
		return null)
	if r == null:
		errs.append("players: the demand did not arrive")
		return
	for g in copies:
		g.apply({"player": S, "type": "answer_request", "args": [{"_r": r.id}, false]})
	if a.has_war_exh(w, S) or a.has_war_exh(w, H):   # (0.38.0: only a computer nation's demand starts it)
		errs.append("players: refusing another player's demand started War Exhaustion")
	for g in copies:
		g.in_seat(S, g.step_war_exh)
	if a.checksum() != b.checksum():
		errs.append("players: the two copies differ after a payday")
	# at 100 the winner takes them
	var n0 := a.provs_of(S).size()
	for g in copies:
		var w2: Dictionary = g.war_between(H, S)
		w2.base = 100.0 if w2.a == H else -100.0
		g.apply({"player": H, "type": "make_peace", "args": g.pack_args([w2, H, {"kind": "provs", "provs": provs}])})
	if a.at_war(H, S) or a.provs_of(S).size() >= n0:
		errs.append("players: at 100 warscore the demand was still asked")
	if a.checksum() != b.checksum():
		errs.append("players: the two copies differ")
