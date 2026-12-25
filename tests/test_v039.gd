extends RefCounted
## 0.39.0 (Daniel's bug list of 2026-12-16): Crushing Blows through the order door, Wayfinders and bosses, capitals
## on their race's home terrain, the Underground Passage from occupied or unclaimed land, Ogre Caves in Army Training
## Orders, a Swampling's wall growing spiked, and an occupied province's training cancelled.


func run() -> Array:
	var errs := []
	var keep := Game.QUESTS
	Game.QUESTS = false
	var g := Game.new_world("bugs39", "havva", ["moderate", "moderate", "moderate"], "center", {}, {})
	var H: int = Game.HOST
	# --- a Wayfinder: a boss's province kills him; a bandit gang lets him escape
	var wf = null
	for u in g.units:
		if u.kind == g.WAYFINDER and u.owner == H:
			wf = u
	var gang := g.spawn_bandit(g.open_nbr[g.capital][0].q)
	wf.prov = gang.prov
	wf.x = gang.x + 20
	wf.y = gang.y
	wf.fleeing = true
	g.step_scouts(g.t)
	if not g.units.has(wf):
		errs.append("a Wayfinder escaping a bandit gang was killed")
	var boss := g.spawn_bandit(g.open_nbr[g.capital][1].q)
	boss.boss = "reddragon"
	wf.prov = boss.prov
	wf.x = boss.x + 20
	wf.y = boss.y
	g.step_scouts(g.t)
	if not g.units.has(wf):   # (0.44.18, Daniel: yours explore a boss's province and run back: they get away now)
		errs.append("a Wayfinder of yours running from a boss was killed")
	g.units.erase(gang)
	g.units.erase(boss)
	# --- capitals: a computer's capital on foreign ground turns it and its 3 nearest provinces to its home terrain
	var far := -1
	for p in g.G.provs.size():
		if not g.buildings.has(p) and g.G.provs[p].terrain == "desert" and not g.unique_ban(p):
			far = p
			break
	if far >= 0:
		g.home_ground(far, "wood")
		var hops := g.hops_list(far, g.all_nbr)
		var forest := 0
		for q in g.G.provs.size():
			if q != far and hops[q] <= 2 and g.G.provs[q].terrain == "forest" and g.world.provinces[q].terrain == "forest":
				forest += 1
		if g.G.provs[far].terrain != "forest" or g.world.provinces[far].terrain != "forest" or forest < 3:
			errs.append("home_ground: capital %s, %d forests near it (want forest and at least 3)" % [g.G.provs[far].terrain, forest])
	for o in g.nations:
		if g.G.provs[g.nations[o].capital].terrain != Races.HOME[g.race_of[o]]:
			errs.append("nation %d (%s) has its capital on %s" % [o, g.race_of[o], g.G.provs[g.nations[o].capital].terrain])
	# --- the Underground Passage from occupied and unclaimed provinces
	var mg := g.new_army(g.capital, {g.MAGE: 1})
	var free_p := -1
	for p in g.G.provs.size():
		if not g.buildings.has(p):
			free_p = p
			break
	mg.prov = free_p
	var w = g.path_why(mg, g.all_nbr[free_p][0], "tunnel", false)
	if w != null and str(w).begins_with("Only from"):
		errs.append("the passage from unclaimed land: %s" % w)
	# --- an occupied province: its training stops (refunded) and nothing new starts
	g.stock = {"gold": 1000, "wood": 1000, "food": 1000}
	var q0: int = g.open_nbr[g.capital][0].q
	g.buildings[q0] = {"stage": 1, "born": 0, "owner": H}
	g.extras[q0] = [{"type": "barracks", "slot": 0, "born": 0}]
	var k: String = g.trainable("barracks", q0)[0]
	if not g.train("barracks", q0, k):
		errs.append("couldn't train at a free Barracks")
	var paid: int = g.stock.gold
	var foe: int = g.nations.keys()[0]
	g.occ[q0] = foe
	g.stop_training_at(q0, H)
	if not g.queues.get("barracks:%d" % q0, []).is_empty() or g.stock.gold <= paid:
		errs.append("occupied: training still queued or not refunded (%s, gold %d)" % [g.queues.get("barracks:%d" % q0, []), g.stock.gold])
	if g.train("barracks", q0, k) or g.train_why("barracks", q0, k) == null:
		errs.append("occupied: new training started")
	Game.QUESTS = keep
	# --- Swamplings: Ogre Caves train for orders; their walls grow spiked
	var s := Game.new_world("bugs39s", "aarg", ["moderate"], "center", {}, {})
	var sc: int = s.capital
	s.extras[sc] = s.extras.get(sc, []) + [{"type": "stable", "slot": 5, "born": 0}]
	if not s.to_buildings().any(func(b): return str(b.key).begins_with("stable:")):
		errs.append("Army Training Orders don't use the Ogre Cave")
	if not s.to_kinds().any(func(x): return s.DSTATS.has(x) and s.DSTATS[x].get("cav", false)):
		errs.append("Army Training Orders offer no Ogres")
	s.tech.gov.done.append("walls2")
	if s.wall_look() != "spiky" or s.wall_word() != "Spiked wall":
		errs.append("a Swampling wall: %s / %s" % [s.wall_look(), s.wall_word()])
	return errs
