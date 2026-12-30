class_name TestV04715
extends RefCounted
## 0.47.15: the mission effects Storm, Free a nation's leader and Play a sound.


func run() -> Array:
	var errs := []
	_storm(errs)
	_free(errs)
	_sound(errs)
	_power(errs)
	return errs


func _storm(errs: Array) -> void:
	for what in ["all", "land", "units"]:
		var g := Scenario.start(TestV04712.new()._mission(3))
		var o: int = g.scn.slots[2]
		for p in g.G.provs.size():
			if g.nation_of(p) == 0:
				Scenario._give_prov(g, Game.HOST, p)
		var ter: Array = g.G.provs.map(func(P): return str(P.terrain))
		var cap := g.capital_of(Game.HOST)
		var kind := ""
		for t in ["swamp", "forest", "grassland"]:   # (one the player has land of, away from the capital)
			if range(ter.size()).any(func(p): return ter[p] == t and p != cap and g.nation_of(p) == Game.HOST):
				kind = t
				break
		var mine := range(ter.size()).filter(func(p): return ter[p] == kind and p != cap and g.nation_of(p) == Game.HOST)
		var dry := g.provs_of(Game.HOST).size() - mine.size()
		var theirs := g.provs_of(o).size()
		g.units = []
		for p in [mine[0], cap]:
			Scenario.place_troops(g, Game.HOST, p, {"d-sword" if g.unit_defs.has("d-sword") else Scenario.soldiers_of(g.scn if g.scn.has("designs") else {}, "realm")[0][0]: 5})
		Scenario.place_worker(g, Game.HOST, mine[0], "mason")
		g.ai_new_army(g.nations[o], mine[0], {"d-sw-axe": 4})
		Scenario.place_building(g, Game.HOST, mine[0], "farm", true)
		Scenario.effect(g, {"kind": "storm", "player": 1, "what": kind, "type": what})
		var land := range(ter.size()).filter(func(p): return ter[p] == kind and p != cap and g.nation_of(p) == Game.HOST).size()
		var men := g.units.filter(func(u): return u.owner == Game.HOST).map(func(u): return int(u.prov))
		if land != (mine.size() if what == "units" else 0) or g.provs_of(Game.HOST).size() != dry + land or g.provs_of(o).size() != theirs:
			errs.append("storm %s: %d left of %d, theirs %d of %d" % [what, land, mine.size(), g.provs_of(o).size(), theirs])
		if men != ([mine[0], cap, mine[0]] if what == "land" else [cap]) or not g.units.any(func(u): return u.owner == o):
			errs.append("storm %s: the player's people stand in %s" % [what, men])
		if what != "units" and g.extras.has(mine[0]):
			errs.append("storm %s: the farm still stands" % what)
		g.started = true
		for i in 400:
			g.paused = false
			g.step_fixed()


func _free(errs: Array) -> void:
	var g := Scenario.start(TestV04712.new()._mission(3))
	var o: int = g.scn.slots[2]
	Scenario.effect(g, {"kind": "imprison", "player": 2})
	Scenario.effect(g, {"kind": "free", "player": 2})
	if Scenario.is_jailed(g, o) or not Scenario.asleep(g, o):
		errs.append("free: jailed %s, asleep %s" % [Scenario.is_jailed(g, o), Scenario.asleep(g, o)])
	g.kill_nation(o, Game.HOST)
	Scenario.effect(g, {"kind": "free", "player": 2})
	if Scenario.is_jailed(g, o):
		errs.append("free: a fallen nation's leader stays")
	Scenario.effect(g, {"kind": "imprison", "player": 2})
	if not Scenario.is_jailed(g, o) or g.scn_run.jail.size() != 1 or g.scn_run.jail[0].leader != "marl":
		errs.append("free: a fallen nation's leader can't be put back: %s" % [g.scn_run.jail])


func _sound(errs: Array) -> void:
	var g := Scenario.start(TestV04712.new()._mission(1))
	var got := []
	g.on_scn = func(ev): got.append(ev)
	Scenario.effect(g, {"kind": "sound", "what": "storm_howl"})
	if got != [{"kind": "sound", "what": "storm_howl"}]:
		errs.append("sound: %s" % [got])
	for x in Sound.mission_sounds():
		if Sound.mission_stream(x[0])[0] == null:
			errs.append("sound: %s has no file" % x[0])
	if Sound.mission_stream("own:nothing.mp3")[0] != null:
		errs.append("sound: one that isn't there")


func _power(errs: Array) -> void:   # (the same nation with and without a limit, 6 minutes on)
	var got := []
	for most in [0, 600]:
		var sc := TestV04712.new()._mission(8, {"behaviors": [{"id": "b1", "power_max": most, "prio": {"army": "high"}, "attacks": {"0": {"type": "never"}}}]})
		sc.computers[0].behavior = "b1"
		sc = Scenario.normalize(sc)
		var g := Scenario.start(sc)
		g.started = true
		var o: int = g.scn.slots[2]
		Scenario.place_building(g, o, sc.computers[0].start, "barracks", true)
		var top := 0
		while g.t < 360.0:
			g.paused = false
			g.nations[o].stock = {"gold": 500, "wood": 500, "food": 500}
			g.step_fixed()
			top = maxi(top, g.nation_shown_power(o))
		got.append(top)
	if got[0] < 1000 or got[1] > 720 or got[1] < 400:
		errs.append("power: at most %s" % [got])
