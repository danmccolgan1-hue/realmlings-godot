extends RefCounted
## 2026-12-06's list: a requirement in another research tree (Horse Breeding needs Building: Stable), the Fort and
## Expand Administration caps (RULES19), row orders, splitting off one kind, bridges across rivers, and the army
## card's spell page; and the second list: wave gangs' size and armor, Sneak, a Lost Armament's leftover map pieces,
## sight of occupied provinces, armies walking round monsters.

func run() -> Array:
	var errs := []
	var keep := Game.RULES19
	_cross_tree(errs)
	Game.RULES19 = true
	_caps(errs)
	Game.RULES19 = false
	_caps_off(errs)
	_rows(errs)
	_split_kind(errs)
	_bridge(errs)
	Game.RULES19 = true
	_bandit_waves(errs)
	_stealth(errs)
	_pieces(errs)
	_occupied_sight(errs)
	_mobs(errs)
	Game.RULES19 = keep
	return errs


func _world() -> Game:
	var g := Game.new_world("ember", "havva", ["easy", "easy"])
	g.ai_frozen = true
	g.paused = false
	g.units = g.units.filter(func(u): return not u.get("bandit", false))
	return g


func _cross_tree(errs: Array) -> void:
	var g := _world()
	var hb: Dictionary = g.TECH_BY_ID["horse-breeding"]
	if g.req_met(hb, g.tech.mil):
		errs.append("cross tree: Horse Breeding offered without Building: Stable")
	g.tech.gov.done.append("stable")
	if not g.req_met(hb, g.tech.mil):
		errs.append("cross tree: Building: Stable (Government) doesn't open Horse Breeding (Military)")


func _caps(errs: Array) -> void:
	var g := _world()
	for id in ["forts", "forts2", "forts3"]:
		g.tech.gov.done.append(id)
	g.rep["rep-forts"] = 1
	if g.fort_limit() != 9 or Game.rep_closed("rep-forts", 1, g.fort_limit()):
		errs.append("caps: one Garrison Charter: limit %d, closed %s" % [g.fort_limit(), Game.rep_closed("rep-forts", 1, g.fort_limit())])
	g.rep["rep-forts"] = 2
	if g.fort_limit() != 11 or not Game.rep_closed("rep-forts", 2, g.fort_limit()):
		errs.append("caps: two Garrison Charters should reach 11 Forts and close it (limit %d)" % g.fort_limit())
	g.rep["rep-forts"] = 5
	if g.fort_limit() != 11:
		errs.append("caps: more than 11 Forts (%d)" % g.fort_limit())
	if g.avail_techs("gov").any(func(x): return x.id == "rep-forts"):
		errs.append("caps: Garrison Charters still offered at 11 Forts")
	if Game.rep_closed("rep-admin", 7, 11) or not Game.rep_closed("rep-admin", 8, 11):
		errs.append("caps: Expand Administration should stop at 8")
	if Game.admin_lv(10) != 8:
		errs.append("caps: Expand Administration counts past 8")


func _caps_off(errs: Array) -> void:
	var g := _world()
	for id in ["forts", "forts2", "forts3"]:
		g.tech.gov.done.append(id)
	g.rep["rep-forts"] = 5
	if g.fort_limit() != 17:
		errs.append("caps: the web game's rules capped the Forts too (%d)" % g.fort_limit())


func _rows(errs: Array) -> void:
	var g := _world()
	var cap := g.capital_of(Game.HOST)
	var a := g.new_army(cap, {"d-sword": 6, "d-spear": 2, "d-club": 2})
	var lay: Dictionary = g.row_layout(a)
	if lay.f.get("d-sword", 0) != 5:
		errs.append("rows: with no orders the first kind to join fills the front (%s)" % str(lay))
	if not g.row_movable(a).has("d-spear") or g.row_movable(a).has("d-sword"):
		errs.append("rows: movable kinds %s (not the majority)" % str(g.row_movable(a)))
	g.set_row_order(a, "d-spear", "front")
	lay = g.row_layout(a)
	if lay.f.get("d-spear", 0) != 2 or lay.f.get("d-sword", 0) != 3:
		errs.append("rows: Spearmen ordered to the front aren't there (%s)" % str(lay))
	g.set_row_order(a, "d-spear", "front")   # (the same order again clears it)
	if a.get("rowOrd", {}).has("d-spear"):
		errs.append("rows: the same order twice didn't clear it")
	g.set_row_order(a, "d-sword", "back")    # (the majority can't be moved)
	if a.get("rowOrd", {}).has("d-sword"):
		errs.append("rows: the majority kind took an order")
	var before := str(a)
	g.row_preview(a)
	if str(a) != before:
		errs.append("rows: the interface's preview changed the army")


func _split_kind(errs: Array) -> void:
	var g := _world()
	var cap := g.capital_of(Game.HOST)
	var a := g.new_army(cap, {"d-sword": 4, "d-spear": 3})
	a.moving = false
	var b = g.split_kind(a, "d-spear")
	if b == null or b.troops != {"d-spear": 3} or a.troops != {"d-sword": 4}:
		errs.append("split kind: %s / %s" % [str(a.troops), str(b.troops) if b != null else "none"])
	if g.split_kind(a, "d-sword") != null or a.troops != {"d-sword": 4}:
		errs.append("split kind: splitting off everyone emptied the army")


func _bridge(errs: Array) -> void:
	var g := _world()
	var ri := -1
	for i in g.world.edges.size():
		var e: Dictionary = g.world.edges[i]
		if e.style == "river" and not e.open:
			ri = i
			break
	if ri < 0:
		errs.append("bridge: no river on the test map")
		return
	var e: Dictionary = g.world.edges[ri]
	var p: int = e.a
	var q: int = e.b
	g.buildings[p] = {"stage": 0, "born": 0, "owner": Game.HOST}
	g.explored[q] = true
	var m := g.mk_unit(g.next_id, Game.MASON, "Mason", p, 0)
	g.next_id += 1
	m.owner = Game.HOST
	g.units.append(m)
	if g.bridge_why(m, q) != "Research Bridge Building first":
		errs.append("bridge: built without the research (%s)" % str(g.bridge_why(m, q)))
	g.tech.gov.done.append("bridges")
	g.stock = {"gold": 1000, "wood": 1000, "food": 1000}
	if g.bridge_why(m, q) != null:
		errs.append("bridge: refused: %s" % str(g.bridge_why(m, q)))
		return
	if not g.start_link(m, q, "bridge") or g.stock.gold != 850 or g.stock.wood != 800:
		errs.append("bridge: didn't start or charge 150 gold and 200 wood (%s)" % str(g.stock))
	if g.open_nbr[p].any(func(n): return n.q == q):
		errs.append("bridge: the river opened before the bridge was built")
	m.build.t0 = g.t - Game.BRIDGE_TIME - 1
	g.finish_build(m)
	if not e.open or g.paths.get(ri) != "bridge" or not g.open_nbr[p].any(func(n): return n.q == q):
		errs.append("bridge: the river didn't open (open %s, path %s)" % [e.open, g.paths.get(ri)])
	if g.link_why("wall", m, q) != "There is a bridge here":
		errs.append("bridge: a wall may be built on it (%s)" % str(g.link_why("wall", m, q)))


func _bandit_waves(errs: Array) -> void:
	var g := _world()
	g.step_bandit_waves(1800.0)
	var w := g.units.filter(func(u): return u.get("wave") != null)
	if w.size() != 1 or w[0].troops != {"dbandit1": 4}:
		errs.append("waves: the first gang should be 4 Footmen in Chain I (%s)" % (str(w[0].troops) if not w.is_empty() else "none"))
	elif str(g.DSTATS.dbandit1.get("look", 0)) != "1":
		errs.append("waves: the first gang isn't in chain")
	g.bandit_next = 3600.0
	g.step_bandit_waves(3600.0)
	g.bandit_next = 9000.0
	g.step_bandit_waves(9000.0)
	w = g.units.filter(func(u): return u.get("wave") != null)
	if w.size() != 3 or w[1].troops != {"dbandit2": 6} or w[2].troops != {"dbandit2": 6}:
		errs.append("waves: from 60 minutes 6 Footmen in Plate I, and no bigger (%s)" % str(w.map(func(u): return u.troops)))


func _stealth(errs: Array) -> void:
	var g := _world()
	var wf: Array = g.units.filter(func(u): return u.kind == g.WAYFINDER and u.owner == Game.HOST)
	g.set_stealth(wf, true)
	if wf.any(func(u): return u.get("stealth", false)):
		errs.append("stealth: sneaking without Wayfinder Stealth")
	g.tech.gov.done.append("stealth")
	g.set_stealth(wf, true)
	if not wf.all(func(u): return u.get("stealth", false)):
		errs.append("stealth: Sneak didn't switch on")
	g.set_stealth(wf, false)
	if wf.any(func(u): return u.get("stealth", false)):
		errs.append("stealth: Sneak didn't switch off")


func _pieces(errs: Array) -> void:
	var g := _world()
	g.digs[3] = {"item": "jmap", "shown": true, "star": false}
	g.digs[4] = {"item": "rmap", "shown": true, "star": false}
	g.chests[5] = ["jmap", "coin"]
	var wf: Dictionary = g.units.filter(func(u): return u.kind == g.WAYFINDER)[0]
	wf.bag = ["jmap"]
	Quests.clear_pieces(g, "cutlass")
	if g.digs.has(3) or not g.digs.has(4) or g.chests.get(5) != ["coin"] or wf.bag != []:
		errs.append("pieces: Jagkara's map pieces still about after the Cutlass was dug up (digs %s, chests %s, bag %s)" % [g.digs.keys(), g.chests, wf.bag])


func _occupied_sight(errs: Array) -> void:
	var g := _world()
	var foe: int = g.nations.keys()[0]
	var fc := g.capital_of(foe)
	g.compute_fog()
	if g.visible.has(fc):
		errs.append("sight: the foe's capital is in sight from the start (test map)")
		return
	g.occ[fc] = Game.HOST
	g.compute_fog()
	if not g.visible.has(fc):
		errs.append("sight: an occupied province isn't in sight")


func _mobs(errs: Array) -> void:
	var g := _world()
	var cap := g.capital_of(Game.HOST)
	var q: int = g.open_nbr[cap][0].q
	var gang := g.spawn_bandit(q)
	gang.seen = true
	if not g.mob_provs(Game.HOST).has(q):
		errs.append("mobs: a seen Bandit Gang's province isn't avoided")
	var a := g.new_army(cap, {"d-sword": 5})
	a.moving = false
	a.path = []
	if not g.order(a, q):
		errs.append("mobs: an army can't be sent into a gang's province itself")
