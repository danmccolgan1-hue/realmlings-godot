extends RefCounted
## 0.40.0 (Daniel's quick fixes of 2026-12-16): crop names and Orchards, "an Architect", a monster scaring a
## Wayfinder off, gangs seen where you have explored, walls repaired, passages from anywhere, one development at a
## time, tearing down a Barracks, truce gates, Treasure Hunt pieces with the bosses and its leader line, Conquered
## Capitals and the fort limit, new caster gear put on, occupation times, a siege that pauses.


func run() -> Array:
	var errs := []
	# --- words
	if Ai.crop_name("staple", "wood") != "Apples" or Ai.crop_name("fiber", "swamp") != "Fungal Threads" or Ai.crop_name("cash") != "Wheat":
		errs.append("crop names: %s %s %s" % [Ai.crop_name("staple", "wood"), Ai.crop_name("fiber", "swamp"), Ai.crop_name("cash")])
	if str(Races.words("A Mason is building a Farm.", "wood")) != "An Architect is building an Orchard.":
		errs.append("woodling words: " + str(Races.words("A Mason is building a Farm.", "wood")))
	if str(Races.words("A Mage Tower", "wood")) != "A Grove":
		errs.append("an_fix touched a word that doesn't start with a vowel: " + str(Races.words("A Mage Tower", "wood")))
	var keep := Game.QUESTS
	Game.QUESTS = false
	var g := Game.new_world("qf40", "havva", ["moderate", "moderate"], "center", {}, {})
	var H: int = Game.HOST
	# --- a gang that turns up where you have explored is seen at once; elsewhere not
	var p_known: int = g.open_nbr[g.capital][0].q
	g.explored[p_known] = true
	var gang := g.spawn_bandit(p_known)
	if not gang.get("seen", false) or int(gang.get("seenAt", -1)) != p_known:
		errs.append("a gang in explored land isn't seen")
	var far := -1
	for p in g.G.provs.size():
		if not g.explored.has(p) and not g.buildings.has(p):
			far = p
			break
	var hidden := g.spawn_bandit(far)
	if hidden.get("seen", false):
		errs.append("a gang in unexplored land is seen")
	g.units.erase(gang)
	g.units.erase(hidden)
	# --- a monster scares a Wayfinder off: the message names it
	var msgs := []
	g.on_toast = func(m, _w): msgs.append(m)
	var mon := g.spawn_monster(far, "bogwalker", 1)
	var wf = null
	for u in g.units:
		if u.kind == g.WAYFINDER and u.owner == H:
			wf = u
	wf.lastProv = g.capital
	wf.prov = far
	g.bandit_flee(wf)
	if not msgs.any(func(m): return str(m).contains("ran into a Bogwalker")):
		errs.append("flee message: %s" % [msgs])
	g.units.erase(mon)
	# --- one province develops at a time
	g.stock = {"gold": 5000, "wood": 5000, "food": 5000}
	var p2 := -1
	for x in g.open_nbr[g.capital]:
		if not g.buildings.has(x.q):
			p2 = x.q
			break
	g.buildings[p2] = {"stage": 0, "born": 0, "owner": H}
	if not g.start_develop(g.capital):
		errs.append("couldn't develop the capital")
	if g.dev_why(p2) == null or not str(g.dev_why(p2)).contains("one province at a time"):
		errs.append("a second development: %s" % [g.dev_why(p2)])
	# --- tearing down the last Barracks pays back its training
	g.extras[p2] = [{"type": "barracks", "slot": 0, "born": 0}]
	var k: String = g.trainable("barracks", p2)[0]
	var before: int = g.stock.gold
	g.train("barracks", p2, k)
	g.destroy_extra(p2, 0)
	if not g.queues.get("barracks:%d" % p2, []).is_empty() or g.stock.gold != before:
		errs.append("Barracks torn down: queue %s, gold %d (was %d)" % [g.queues.get("barracks:%d" % p2, []), g.stock.gold, before])
	# --- the Underground Passage from someone else's province
	var foe: int = g.nations.keys()[0]
	var fp: int = g.nations[foe].capital
	var mg := g.new_army(g.capital, {g.MAGE: 1})
	mg.prov = fp
	for q in g.all_nbr[fp]:
		var w = g.path_why(mg, q, "tunnel", false)
		if w != null and str(w).begins_with("Only from"):
			errs.append("the passage from a foreign province: %s" % w)
	g.units.erase(mg)
	# --- gates open under a truce
	if g.gate_lets(foe, H):
		errs.append("a gate opens for a nation without a truce")
	g.truces[Game.pair_key(foe, H)] = g.t + 100.0
	if not g.gate_lets(foe, H) or not g.gate_lets(0, H):   # (0.47.23: a neutral gate lets everyone through)
		errs.append("truce gates")
	# --- a Conquered Capital adds a fort
	var lim := g.fort_limit()
	g.buildings[p2] = {"stage": 1, "born": 0, "owner": H, "cc": true, "ccOf": foe}
	if g.fort_limit() != lim + 1:
		errs.append("fort limit with a Conquered Capital: %d (was %d)" % [g.fort_limit(), lim])
	# --- occupation takes longer at forts and capitals
	var o0 := g.occ_time_for(6, 0)
	if absf(g.occ_time_for(6, 1) - o0 * 1.3) > 0.01 or absf(g.occ_time_for(6, 2) - o0 * 3.0) > 0.01:
		errs.append("occupation times: %s %s %s" % [o0, g.occ_time_for(6, 1), g.occ_time_for(6, 2)])
	# --- new caster gear
	g.mage_gear = {"weapon": "stave", "shield": null}
	g.tech[g.TECH_BY_ID["grandstave"].tree].done.append("grandstave")
	g.auto_mage_gear("grandstave")
	if g.mage_gear.weapon != "grandstave":
		errs.append("a new staff wasn't put on: %s" % [g.mage_gear])
	g.mage_gear = {"weapon": "wand", "shield": null}
	g.auto_mage_gear("grandstave")
	if g.mage_gear.weapon != "wand":
		errs.append("a staff replaced a wand: %s" % [g.mage_gear])
	g.tech[g.TECH_BY_ID["s-kite"].tree].done.append("s-kite")
	g.auto_mage_gear("s-kite")
	if g.mage_gear.get("shield") != "kite":
		errs.append("a new shield wasn't put on: %s" % [g.mage_gear])
	# --- walls: a damaged wall is repaired by Rebuild walls
	var e_i := -1
	for i in g.world.edges.size():
		var e: Dictionary = g.world.edges[i]
		if (e.a == g.capital or e.b == g.capital) and not e.get("open", false):
			e_i = i
			break
	if e_i >= 0:
		g.walls[e_i] = true
		g.walls_ver += 1
		g.wall_hp[e_i] = 10.0
		g.wall_max[e_i] = Game.WALL_MAX[g.wall_type(e_i)]
		if g.repairs_at(g.capital).is_empty():
			errs.append("a damaged wall isn't offered for repair")
		else:
			g.wars = []
			g.rebuild_walls(g.capital)
			g.step_rewalls(g.t + Game.REWALL_TIME + 1)
			if float(g.wall_hp[e_i]) < float(Game.WALL_MAX[g.wall_type(e_i)]):
				errs.append("wall not repaired: %s" % g.wall_hp[e_i])
	Game.QUESTS = keep
	# --- Treasure Hunt: map pieces with the bosses; the leading count on a line of its own
	var th := Game.new_world("qf40t", "havva", ["moderate", "moderate"], "center", {}, {"victory": "treasure"})
	if th.quests_on:
		var at_boss := 0
		for v in th.units:
			if v.get("boss") != null and th.digs.has(int(v.prov)) and str(th.digs[int(v.prov)].item) == "trmap":
				at_boss += 1
		var bosses: int = th.units.filter(func(v): return v.get("boss") != null).size()
		if at_boss != mini(3, bosses):
			errs.append("map pieces with the bosses: %d of %d" % [at_boss, bosses])
		var pieces := th.digs.values().filter(func(d): return str(d.item) == "trmap").size()
		if pieces != 17:
			errs.append("map pieces buried: %d" % pieces)
		if not Victory.status_text(th, Game.HOST).contains("\nLeading Nation: "):
			errs.append("treasure status: " + Victory.status_text(th, Game.HOST))
	return errs
