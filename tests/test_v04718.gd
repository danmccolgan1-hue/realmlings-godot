class_name TestV04718
extends RefCounted
## 0.47.18: a gang in a nation's colors with its slingers behind, a player's occupation for the ally it helps, and what a
## "never keeps" nation may occupy and take.


func run() -> Array:
	var errs := []
	for mode in ["", "stack", "near"]:
		_together(errs, mode)
	var sc3: Dictionary = TestV04712.new()._mission(3)
	var used: Array = [sc3.player.start] + sc3.computers.map(func(c): return c.start) + sc3.preset.settlements.map(func(x): return x.prov)
	var free: Array = range(sc3.map.provinces.size()).filter(func(i): return not sc3.map.provinces[i].get("lake", false) and not used.has(i))
	sc3.computers.append({"race": "realm", "start": free[free.size() / 3], "leader": "", "ai": "moderate", "nation": {}})
	var g := Scenario.start(Scenario.normalize(sc3))
	var me := Game.HOST
	var a: int = g.scn.slots[2]
	var b: int = g.scn.slots[3]
	# the gang: two effects, one band, the slingers in its back row
	var p: int = range(g.G.provs.size()).filter(func(q): return g.nation_of(q) == 0 and not g.G.provs[q].get("lake", false) and not g.units.any(func(u): return u.prov == q))[0]
	var n0 := g.units.size()
	Scenario.effect(g, {"kind": "mob", "what": "gang:d-sword", "n": 20.0, "prov": p, "item": "", "looks": 2})
	Scenario.effect(g, {"kind": "mob", "what": "gang:rng-swamp", "n": 8.0, "prov": p, "item": "", "looks": 2})
	var band: Dictionary = g.units[-1]
	if g.units.size() != n0 + 1 or g.troop_count(band) != 28 or int(band.get("looks", 0)) != a or band.owner != Game.RAIDERS or Art.worn_by(band, band.owner) != a:
		errs.append("gang: %d new armies, %s" % [g.units.size() - n0, band.troops])
	var lay = g.row_layout(band)
	if lay is Dictionary and int(lay.b.get("rng-swamp", 0)) != 8:
		errs.append("gang: its slingers stand %s" % [lay])
	Scenario.effect(g, {"kind": "mob", "what": "gang:d-sword", "n": 5.0, "prov": p, "item": ""})
	if g.units.size() != n0 + 2:
		errs.append("gang: bandits joined a band of another look")
	# a player who helps b against a occupies for b
	for o in [a, b]:
		g.nations[o].orders = {}
		g.met[o] = true
	g.wars = []
	g.units = g.units.filter(func(u): return u.owner != a and u.owner != Game.RAIDERS)
	var w := g.new_war(a, b, null)
	var h := g.new_war(a, me, w.id)
	h.joined = b
	var q: int = g.provs_of(a).filter(func(x): return x != g.capital_of(a) and g.occ.get(x) == null)[0] if g.provs_of(a).size() > 1 else g.capital_of(a)
	g.in_seat(me, func(): g.new_army(q, {"d-sword": 40}))
	var before := g.warscore(w, b)
	for i in 40000:
		g.t += 0.05
		g.step_war(g.t)
		if g.occ.has(q):
			break
	if g.occ.get(q) != b or g.warscore(w, b) <= before:
		errs.append("helper: %s occupies, warscore %d to %d" % [g.occ.get(q), before, g.warscore(w, b)])
	# peace: who came to help goes home, though the war it all began with goes on; a helper's victory is its friend's
	g.wars = []
	g.occ = {}
	var root := g.new_war(me, a, null)
	var main := g.new_war(me, b, root.id)
	var c: int = g.scn.slots[4] if g.scn.slots.has(4) else 0
	if c:
		var hw := g.new_war(b, c, root.id)
		hw.joined = me
		g.end_war(main)
		if g.at_war(b, c) or not g.at_war(me, a):
			errs.append("peace: the helper stays, or the first war ended too")
		g.wars = []
		root = g.new_war(me, a, null)
		hw = g.new_war(a, c, root.id)
		hw.joined = me
		g.war_wipe({"order": [a, c], "lost": {a: 30}}, {"owner": a, "wsSize": 30, "wsTotal": 30})
		if g.warscore(root, me) <= 0:
			errs.append("helper's victory: %d for me" % g.warscore(root, me))
	else:
		errs.append("no third nation to help")
	# research at a mission's start: three to choose from, none banned
	for i in 25:
		var sc = TestV04712.new()._mission(3)
		sc.preset.techs[1] = ["forge"]
		sc.preset.banned[1] = ["granary", "roads", "stable"]
		var g2 := Scenario.start(sc)
		if g2.tech.gov.opts.size() != 3 or g2.tech.gov.opts.any(func(id): return id in ["forge", "granary", "roads", "stable"]):
			errs.append("research: %s" % [g2.tech.gov.opts])
			break
	return errs


## Two allied nations with 20 soldiers each against a third one's 25: alone neither dares; together they win, in one province
## or side by side.
func _together(errs: Array, mode: String) -> void:
	var sc: Dictionary = TestV04712.new()._mission(3)
	var used: Array = [sc.player.start] + sc.computers.map(func(c): return c.start) + sc.preset.settlements.map(func(x): return x.prov)
	var free: Array = range(sc.map.provinces.size()).filter(func(i): return not sc.map.provinces[i].get("lake", false) and not used.has(i))
	sc.computers.append({"race": "realm", "start": free[free.size() / 3], "leader": "", "ai": "moderate", "nation": {}})
	sc.behaviors = [Scenario.behavior({"id": "b1", "name": "Together", "together": mode, "prio": {"expand": "none", "army": "none", "research": "none"}})]
	sc.computers[0].behavior = "b1"
	sc.computers[2].behavior = "b1"
	var g := Scenario.start(Scenario.normalize(sc))
	var me := Game.HOST
	var a: int = g.scn.slots[2]
	var c: int = g.scn.slots[4]
	g.started = true
	Scenario.effect(g, {"kind": "ally", "player": 2, "other": 4})
	for x in [[a, 20], [c, 20]]:
		Scenario.place_troops(g, x[0], g.capital_of(x[0]), {g.nations[x[0]].design.inf: x[1]})
	Scenario.place_troops(g, me, g.capital_of(me), {"d-sword": 25})
	g.new_war(a, me, null)
	g.new_war(c, me, null)
	var same := 0
	var apart := 0
	var marched := false
	var hit := false
	for i in 20 * 420:
		g.paused = false
		g.stock.food = 200.0
		for o in [a, c]:
			g.nations[o].stock.food = 200.0
		g.step_fixed()
		var P: Dictionary = g.scn_run.get("packs", {}).values()[0] if not g.scn_run.get("packs", {}).is_empty() else {}
		if not P.is_empty() and str(P.stage) == "march":
			marched = true
			var d: Array = P.dst.values()
			if d.size() > 1 and d[0] == d[1]:
				same += 1
			elif d.size() > 1:
				apart += 1
		if g.battles.any(func(b): return b.prov == g.capital_of(me)):
			hit = true
			break
	if marched != (mode != "") or (mode == "stack" and (apart > 0 or not hit)) or (mode == "near" and (apart == 0 or not hit)):
		errs.append("together '%s': marched %s, attacked %s, %d in one place, %d apart" % [mode, marched, hit, same, apart])
	if mode != "" and marched and JSON.stringify(Game.load_text(g.save_text()).scn_run.packs) != JSON.stringify(g.scn_run.packs):
		errs.append("together '%s': the plan is lost in a save" % mode)
