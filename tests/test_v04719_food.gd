extends RefCounted
## 0.47.19: computers train only what they can feed, and allied computers go to war together.

const V19 := preload("res://tests/test_v04719.gd")


func run() -> Array:
	var errs := []
	# --- food
	var w := V19.new()._world(["difficult", "difficult", "difficult"])
	var g: Game = w[0]
	var L: Array = w[1]
	var N: Dictionary = g.nations[L[0]]
	var k: String = N.design.inf
	var up := Ai.food_of(g, k)
	N.queue.clear()
	# so many soldiers that one more would lose about 28 a payday: 60 times that in food feeds them for ten minutes
	g.units = g.units.filter(func(u): return u.kind != "army")
	var base := int(Ai.income(g, N).food)
	Scenario.place_troops(g, L[0], g.capital_of(L[0]), {k: 1})
	var n := 1
	while int(Ai.income(g, N).food) - up > -28:
		n += 1
		g.units[-1].troops[k] = n
	var left := int(Ai.income(g, N).food) - up
	N.stock.food = -left * 60
	if not Ai.can_feed(g, N, k, true) or Ai.can_feed(g, N, k, false):
		errs.append("%d food at %d a payday: war %s, peace %s" % [N.stock.food, left, Ai.can_feed(g, N, k, true), Ai.can_feed(g, N, k, false)])
	N.stock.food -= 10
	if Ai.can_feed(g, N, k, true):
		errs.append("it trains at war with food for less than ten minutes")
	N.stock.food += 10
	N.queue.append({"kind": k, "prov": 0, "t0": 0.0})
	if Ai.can_feed(g, N, k, true):
		errs.append("the soldier in training isn't counted")
	N.queue.clear()
	# at peace: some food left over, whatever is stored
	N.stock.food = 5000
	g.units[-1].troops[k] = 1
	n = 1
	while Ai.can_feed(g, N, k, false) and n < 99:
		n += 1
		g.units[-1].troops[k] = n
	if int(Ai.income(g, N).food) < Ai.PEACE_FOOD:
		errs.append("at peace it trained down to %d food a payday (from %d)" % [Ai.income(g, N).food, base])
	# --- together
	w = V19.new()._world(["difficult", "difficult", "difficult"])
	g = w[0]; L = w[1]
	g.units = g.units.filter(func(u): return u.kind != "army")
	for x in [[0, 12], [1, 12], [2, 18]]:
		V19.new()._army(g, L[x[0]], x[1])
	# the first borders the third; the second doesn't
	var q: int = g.all_nbr[g.capital_of(L[2])].filter(func(p): return g.nation_of(p) == 0)[0]
	g.buildings[q] = {"stage": 0, "born": -10.0, "owner": L[0]}
	N = g.nations[L[0]]
	N.stock.gold = 2000
	N.erase("rival")
	N.stance = "normal"
	g.nations[L[1]].stance = "normal"
	N.aggro = true
	g.met[L[0]] = true
	var foe: int = L[2]
	if Ai.joint_power(g, N, foe) >= Ai.def_power(g, foe):
		errs.append("alone it is already strong enough: the test is wrong")
	V19.new()._ally(g, [L[0], L[1]])
	if Ai.war_partners(g, N, foe) != [L[1]] or Ai.joint_power(g, N, foe) < Ai.def_power(g, foe):
		errs.append("partners %s, %s against %s" % [Ai.war_partners(g, N, foe), Ai.joint_power(g, N, foe), Ai.def_power(g, foe)])
	Ai.consider_war(g, N, {})
	if N.get("warPlan") == null or int(N.warPlan.target) != foe:
		errs.append("no war plan: %s (%s)" % [N.get("warPlan"), g.declare_why(L[0], foe)])
	g.t += 60.0
	Ai.consider_war(g, N, {})
	if not g.at_war(L[0], foe) or not g.at_war(L[1], foe):
		errs.append("together: %s %s" % [g.at_war(L[0], foe), g.at_war(L[1], foe)])
	# a partner at war elsewhere, or with a truce, isn't counted
	g.wars.clear()
	g.new_war(L[1], Game.HOST, null)
	if not Ai.war_partners(g, N, foe).is_empty():
		errs.append("a partner already at war is counted")
	return errs
