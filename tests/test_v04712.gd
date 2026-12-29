class_name TestV04712
extends RefCounted
## 0.47.12: what missions gained for leaders taken prisoner: the mission's Dungeon, a limit on the land a nation loses in one
## war, wars that stay between two, truce length, triggers that ask again.


func run() -> Array:
	var errs := []
	_losses(errs)
	_jail(errs)
	_annex(errs)
	_again(errs)
	_solo(errs)
	return errs


## A mission with computer nations 2 and 3 (Swamplings), 2's land grown to n provinces, everything explored.
func _mission(n: int, more := {}) -> Dictionary:
	var sc := TestV04710._sc()
	var land := range(sc.map.provinces.size()).filter(func(i): return not sc.map.provinces[i].get("lake", false))
	sc.computers = [{"race": "swamp", "start": land[-1], "leader": "marl", "ai": "moderate", "nation": {}}, {"race": "swamp", "start": land[land.size() / 2], "leader": "roxx", "ai": "moderate", "nation": {}}]
	var own := [land[-1]]
	for i in own.size() + 200:
		if own.size() >= n or i >= own.size():
			break
		for q in sc.map.provinces[own[i]].nbr:
			if own.size() < n and not own.has(q) and not q in [sc.player.start, land[land.size() / 2]] and not sc.map.provinces[q].get("lake", false):
				own.append(q)
	sc.preset = {"settlements": own.slice(1).map(func(p): return {"prov": p, "owner": 2, "stage": 0}), "buildings": [{"prov": sc.player.start, "owner": 1, "type": "dungeon"}]}
	sc.merge(more, true)
	return Scenario.normalize(sc)


func _losses(errs: Array) -> void:
	var sc := _mission(8, {"truce": 10, "behaviors": [{"id": "b1", "lose": 1, "lose_more": 1}]})
	sc.computers[0].behavior = "b1"
	var g := Scenario.start(sc)
	var o: int = g.scn.slots[2]
	var by: int = g.scn.slots[3]
	if g.demand_max(100, by) <= 3 or g.demand_max(100, by, o) != 1:
		errs.append("losses: at most %s, want 1" % g.demand_max(100, by, o))
	var left := [g.provs_of(o).size()]
	while g.nations[o].alive and left.size() < 9:
		g.truces.clear()
		var w = g.declare_war(by, o, true)
		if w == null:
			errs.append("losses: no war")
			return
		var want: int = g.demand_max(100, by, o)
		var ps: Array = g.provs_of(o) if g.provs_of(o).size() <= want else g.provs_of(o).filter(func(p): return p != g.capital_of(o)).slice(0, want)
		g.make_peace(w, by, {"kind": "provs", "provs": ps})
		left.append(g.provs_of(o).size())
	if left != [8, 7, 5, 2, 0]:
		errs.append("losses: %s left after each war" % [left])
	var h := Scenario.start(sc)
	var w2 = h.declare_war(by, o, true)
	h.end_war(w2)
	if absf(h.truce_left(by, o) - 600.0) > 0.1:
		errs.append("truce: %s s, want 600" % h.truce_left(by, o))


func _jail(errs: Array) -> void:
	var sc := _mission(3)
	var cap: int = sc.computers[0].start
	sc.triggers = [{"id": "a", "causes": [{"kind": "war", "player": 1, "other": 2}, {"kind": "occupies", "player": 1, "prov": cap}], "effects": [{"kind": "imprison", "player": 2}]},
		{"id": "b", "causes": [{"kind": "war_over", "player": 2, "other": 1}, {"kind": "jailed", "player": 2}, {"kind": "prisoners", "cmp": "exactly", "n": 1.0}], "effects": [{"kind": "victory"}]}]
	sc = Scenario.normalize(sc)
	if not Scenario.check(sc).is_empty():
		errs.append("jail: %s" % [Scenario.check(sc)])
	var g := Scenario.start(sc)
	var o: int = g.scn.slots[2]
	if not Dungeons.dungeons(g, Game.HOST).size() == 1 or g.BUILD_ORDER.has("dungeon"):
		errs.append("jail: no Dungeon, or one the player may build")
	var slot: int = Dungeons.dungeons(g, Game.HOST)[0].e.slot
	g.destroy_extra(g.capital, slot)
	if Dungeons.dungeons(g, Game.HOST).is_empty():
		errs.append("jail: the Dungeon was torn down")
	g.declare_war(Game.HOST, o, true)
	Scenario.step(g)
	if Scenario.is_jailed(g, o):
		errs.append("jail: before the capital was taken")
	g.occ[cap] = Game.HOST
	for i in 3:
		Scenario.step(g)
	if not Scenario.is_jailed(g, o) or not Scenario.asleep(g, o) or g.at_war(Game.HOST, o) or g.provs_of(o).size() != 3 or g.scn_run.jail[0].leader != "marl":
		errs.append("jail: %s, asleep %s, war %s" % [g.scn_run.get("jail"), Scenario.asleep(g, o), g.at_war(Game.HOST, o)])
	if g.scn_run.result != "victory":
		errs.append("jail: the war's end and the prisoner weren't seen")
	var s: Game = Game.from_save(JSON.parse_string(JSON.stringify(g.to_save())))
	if not Scenario.is_jailed(s, o) or not s.BUILD_DEFS.has("dungeon"):
		errs.append("jail: not kept in a save")
	g.truces.clear()
	if g.declare_war(Game.HOST, o, true) == null:
		errs.append("jail: no second war for its land")
	else:
		g.make_peace(g.war_between(Game.HOST, o), Game.HOST, {"kind": "provs", "provs": g.provs_of(o)})
		if g.nations[o].alive or g.scn_run.jail.size() != 1:
			errs.append("jail: annexed after: %s" % [g.scn_run.jail])


func _annex(errs: Array) -> void:
	var g := Scenario.start(_mission(3))
	var a: int = g.scn.slots[2]
	var b: int = g.scn.slots[3]
	g.kill_nation(a, b)   # (Roxx keeps Marl till he falls himself)
	if Scenario.is_jailed(g, a):
		errs.append("annex: jailed by another nation's war")
	g.kill_nation(b, Game.HOST)
	if not Scenario.is_jailed(g, a) or not Scenario.is_jailed(g, b) or g.scn_run.jail.size() != 2:
		errs.append("annex: %s" % [g.scn_run.get("jail")])


func _again(errs: Array) -> void:
	for every in [0, 5]:
		var sc := _mission(1)
		sc.triggers = [{"id": "a", "repeat": true, "every": every, "causes": [{"kind": "time", "cmp": "at_least", "n": 1.0}], "effects": [{"kind": "resource", "player": 1, "what": "gold", "n": 0.0}]}]
		var g := Scenario.start(Scenario.normalize(sc))
		while g.t < 12.0:
			g.t += Game.STEP
			Scenario.step(g)
		var n := int(g.scn_run.fired.get("a", 0))
		if n != (3 if every else 1):
			errs.append("again: every %d fired %d times" % [every, n])


func _solo(errs: Array) -> void:
	for alone in [true, false]:
		var sc := _mission(1, {"behaviors": [{"id": "b1", "solo": alone}]})
		sc.computers[0].behavior = "b1"
		var g := Scenario.start(sc)
		var a: int = g.scn.slots[2]
		var b: int = g.scn.slots[3]
		g.form_alliance(b, Game.HOST, 0)
		g.declare_war(a, b, true)
		if g.at_war(a, Game.HOST) == alone:
			errs.append("solo %s: the ally at war %s" % [alone, g.at_war(a, Game.HOST)])
		var h := Scenario.start(_mission(1))
		h.form_alliance(b, Game.HOST, 0)
		Scenario.effect(h, {"kind": "declare_war", "player": 2, "other": 3, "type": "alone" if alone else "all"})
		if h.at_war(a, Game.HOST) == alone:
			errs.append("declare alone %s: the ally at war" % alone)
