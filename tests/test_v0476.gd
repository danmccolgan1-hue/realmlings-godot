extends RefCounted
## 0.47.6: a mission's choices, what its triggers tell the computer nations (dormant, when they attack, what they
## demand, whom they ally with, guard and help), the flirt and growl causes, branching campaign missions, links with
## letters after them, and the editor: a picked leader keeps his own start, and typed text is saved.

const BASE := "user://test_v0476/"
var land := []


func run() -> Array:
	var errs := []
	var keep := Game.QUESTS
	Game.QUESTS = false
	_leaders(errs)
	_dormant(errs)
	_choice(errs)
	_attacks(errs)
	_demands(errs)
	_stances(errs)
	_help(errs)
	_flirts(errs)
	_branches(errs)
	_ways(errs)
	_mobs(errs)
	_links(errs)
	_checks(errs)
	_editor(errs)
	Game.QUESTS = keep
	return errs


## Three nations: 1 the player, 2 "Anders", 3 "Renegades"; Realmlings all, nothing wild on the map.
func _sc(trigs := []) -> Dictionary:
	var sc := Scenario.make("v0476", "ember", 40)
	land = range(sc.map.provinces.size()).filter(func(i): return not sc.map.provinces[i].get("lake", false))
	sc.player.start = land[0]
	sc.player.leaders = ["captain_martin"]
	sc.computers = [{"race": "realm", "start": land[land.size() / 2], "leader": "captain_anders", "ai": "easy", "nation": {}},
		{"race": "realm", "start": land[land.size() - 1], "leader": "", "ai": "easy", "nation": {}}]
	for k in sc.switches:
		sc.switches[k] = false
	sc.triggers = trigs
	return Scenario.normalize(sc)


func _t(id: String, causes: Array, effects: Array, repeat := false) -> Dictionary:
	return {"id": id, "name": id, "repeat": repeat, "mode": "and", "causes": causes, "effects": effects}


func _now(g: Game, e: Dictionary) -> void:
	Scenario.effect(g, e)


func _run(g: Game, sec: float) -> void:
	g.paused = false
	g.started = true
	for i in int(sec / Game.STEP):
		g.step_fixed()


func _leaders(errs: Array) -> void:
	var seen := {}
	for i in 12:
		var g := Scenario.start(_sc())
		var a: int = g.scn.slots[2]
		if g.nations[a].leader != "captain_anders" or g.nations[g.scn.slots[3]].leader == "captain_anders":
			errs.append("leaders: %s and %s" % [g.nations[a].leader, g.nations[g.scn.slots[3]].leader])
		seen[str([g.extras_in(g.capital_of(a)).map(func(x): return x.type), g.nations[a].get("wantSchool")])] = true
	if seen.size() != 1:
		errs.append("Captain Anders' capital starts in %d different ways: %s" % [seen.size(), seen.keys()])


func _dormant(errs: Array) -> void:
	var sc := _sc([_t("wake", [{"kind": "time", "cmp": "at_least", "n": 60.0}], [{"kind": "state", "player": 3, "type": "awake"}])])
	sc.computers[1].dormant = true
	sc = Scenario.normalize(sc)
	var g := Scenario.start(sc)
	var r: int = g.scn.slots[3]
	var N: Dictionary = g.nations[r]
	var was: Dictionary = N.stock.duplicate()
	var at := g.units.filter(func(u): return u.owner == r).map(func(u): return [u.prov, u.moving])
	_run(g, 58)
	if N.stock != was or not N.queue.is_empty() or g.units.filter(func(u): return u.owner == r).map(func(u): return [u.prov, u.moving]) != at:
		errs.append("dormant: it did something (%s then %s)" % [was, N.stock])
	if g.ally_why(Game.HOST, r) == "":
		errs.append("dormant: it answers an alliance")
	_run(g, 40)
	if Scenario.asleep(g, r) or N.stock == was:
		errs.append("dormant: a trigger didn't wake it")


func _choice(errs: Array) -> void:
	var ask := {"kind": "ask", "what": "anders", "speaker": "captain_anders", "title": "An offer", "text": "Join me.", "a": "Accept Alliance", "b": "Reject Alliance"}
	var sc := _sc([_t("offer", [{"kind": "time", "cmp": "at_least", "n": 1.0}], [ask]),
		_t("yes", [{"kind": "choice", "what": "anders", "answer": "1"}], [{"kind": "ally", "player": 2, "other": 1}, {"kind": "resource", "player": 1, "what": "gold", "n": 777.0}]),
		_t("no", [{"kind": "choice", "what": "anders", "answer": "2"}], [{"kind": "declare_war", "player": 2, "other": 1}])])
	if not Scenario.check(sc).is_empty():
		errs.append("choice: %s" % [Scenario.check(sc)])
	for want in ["1", "2"]:
		var g := Scenario.start(sc)
		var got := []
		g.on_scn = func(ev): got.append(ev)
		_run(g, 2)
		if got.size() != 1 or got[0].answers != [["1", "Accept Alliance"], ["2", "Reject Alliance"]] or g.scn_run.asking.size() != 1:
			errs.append("choice: asked %s" % [got])
			return
		g.do("scenario_choice", ["anders", "7"])
		if not g.scn_run.choices.is_empty():
			errs.append("choice: an answer that isn't one was taken")
		var g2 := Game.load_text(g.save_text())   # (saved while the question stands)
		g2.do("scenario_choice", ["anders", want])
		_run(g2, 1)
		var a: int = g2.scn.slots[2]
		if g2.scn_run.asking.size() != 0 or g2.allied(a, Game.HOST) != (want == "1") or g2.at_war(a, Game.HOST) != (want == "2"):
			errs.append("choice %s: allied %s, at war %s" % [want, g2.allied(a, Game.HOST), g2.at_war(a, Game.HOST)])


func _attacks(errs: Array) -> void:
	# the story: the Renegades strike at a set power, Anders two minutes after them
	var g := Scenario.start(_sc())
	var a: int = g.scn.slots[2]
	var r: int = g.scn.slots[3]
	var goal := g.nation_shown_power(r) + 150.0   # (its random leader may start with soldiers)
	_now(g, {"kind": "attack", "player": 3, "other": 1, "type": "power", "n": goal})
	_now(g, {"kind": "attack", "player": 2, "other": 1, "type": "with", "third": 3, "n": 120.0})
	_run(g, 5)
	if g.at_war(r, 1) or g.declare_why(r, 1) != "Its orders forbid that war":
		errs.append("power: war before its time (%s)" % g.declare_why(r, 1))
	Scenario.place_troops(g, r, g.capital_of(r), {"d-sword": 40})
	if g.nation_shown_power(r) < goal:
		errs.append("power: 40 Footmen show only %d" % g.nation_shown_power(r))
	_run(g, 0.2)
	if not g.at_war(r, 1) or g.at_war(a, 1):
		errs.append("power: renegades at war %s, anders %s" % [g.at_war(r, 1), g.at_war(a, 1)])
	_run(g, 119)
	if g.at_war(a, 1):
		errs.append("with: Anders came early")
	_run(g, 2)
	if not g.at_war(a, 1):
		errs.append("with: Anders didn't follow")
	# periodically: the clock starts when the truce ends
	g = Scenario.start(_sc())
	a = g.scn.slots[2]
	r = g.scn.slots[3]
	_now(g, {"kind": "attack", "player": 2, "other": 1, "type": "period", "n": 30.0})
	_run(g, 31)
	if not g.at_war(a, 1):
		errs.append("period: no war after 30 s")
	else:
		_now(g, {"kind": "peace", "player": 2, "other": 1})
		var tr := g.truce_left(a, 1)
		if tr <= 0:
			errs.append("period: no truce after the peace")
		g.truces[Game.pair_key(a, 1)] = g.t + 20
		_run(g, 45)
		if g.at_war(a, 1):
			errs.append("period: war before 30 s after the truce")
		_run(g, 7)
		if not g.at_war(a, 1):
			errs.append("period: no second war")
	# after the player declares war on someone else
	_now(g, {"kind": "peace", "player": 2, "other": 1})
	g.truces.clear()
	_now(g, {"kind": "attack", "player": 2, "other": 1, "type": "target_war", "n": 9.0})
	_run(g, 20)
	if g.at_war(a, 1):
		errs.append("target_war: war with nothing declared")
	g.declare_war(1, r, true)
	_run(g, 8)
	var early := g.at_war(a, 1)
	_run(g, 2)
	if early or not g.at_war(a, 1):
		errs.append("target_war: early %s, then %s" % [early, g.at_war(a, 1)])
	# never
	_now(g, {"kind": "peace", "player": 2, "other": 1})
	g.truces.clear()
	_now(g, {"kind": "attack", "player": 2, "other": 0, "type": "never"})
	_run(g, 30)
	if g.at_war(a, 1) or not g.declare_why(a, r).contains("orders"):
		errs.append("never: %s" % g.declare_why(a, r))


func _demands(errs: Array) -> void:
	for how in ["gold", "land"]:
		var g := Scenario.start(_sc())
		var r: int = g.scn.slots[3]
		_now(g, {"kind": "demand", "player": 3, "type": how})
		var cap := g.capital_of(1)
		var extra := []
		for q in g.all_nbr[cap]:
			if g.nation_of(q) == 0 and not g.G.provs[q].get("lake", false) and extra.size() < 2:
				g.buildings[q] = {"stage": 0, "born": -10, "owner": 1}
				g.surveyed[q] = -10
				extra.append(q)
		var out: int = extra[0]
		for q in g.all_nbr[out]:   # (the Renegades hold a province next door, so there is land they can reach)
			if g.nation_of(q) == 0 and not g.G.provs[q].get("lake", false):
				g.buildings[q] = {"stage": 0, "born": -10, "owner": r}
				break
		g.stock.gold = 1000.0
		var n := g.provs_of(1).size()
		var w: Dictionary = g.declare_war(r, 1, true)
		w.demandAt = 0.0
		g.add_score(w, r, 60)
		g.check_ai_demands(g.t)
		if g.demand != null or not g.at_war(r, 1):
			errs.append("demand %s: asked at 60 warscore" % how)
		g.add_score(w, r, 200)
		w.demandAt = 0.0
		g.check_ai_demands(g.t)
		if g.at_war(r, 1):
			errs.append("demand %s: nothing taken at 100" % how)
		elif how == "gold" and (int(g.stock.gold) != 700 or g.provs_of(1).size() != n):
			errs.append("demand gold: %s gold and %d provinces left" % [g.stock.gold, g.provs_of(1).size()])
		elif how == "land" and (int(g.stock.gold) != 1000 or g.provs_of(1).size() >= n):
			errs.append("demand land: %s gold and %d of %d provinces left" % [g.stock.gold, g.provs_of(1).size(), n])
		if how == "gold":   # with Advanced Warfare: everything
			g.nations[r].tech.mil.done.append("advwar")
			if not g.tech_of(r, "advwar") or Scenario.money_terms(g, r).kind != "treasury":
				errs.append("demand gold: Advanced Warfare doesn't take the treasury")


func _stances(errs: Array) -> void:
	var g := Scenario.start(_sc())
	var a: int = g.scn.slots[2]
	var r: int = g.scn.slots[3]
	g.met[a] = true
	var op := g.opinion(a, 1)
	_now(g, {"kind": "stance", "player": 2, "other": 1, "type": "always"})
	if g.opinion(a, 1) != op + 100 or g.ally_why(1, a) != "" or g.declare_why(a, 1) != "They are friends" or g.proclaim_why(a, 1) != "They are friends":
		errs.append("always: opinion %d then %d, ally %s, war %s" % [op, g.opinion(a, 1), g.ally_why(1, a), g.declare_why(a, 1)])
	_now(g, {"kind": "stance", "player": 2, "other": 1, "type": "never"})
	g.add_mod(a, 1, "gift", 900, 999.0)
	if g.ally_why(1, a) != "They will not ally with you":
		errs.append("never: %s" % g.ally_why(1, a))
	# two computers told to: they ally, and again once a truce is over; a friend of the attacker's stays out of a war
	_now(g, {"kind": "stance", "player": 2, "other": 3, "type": "always"})
	_run(g, 7)
	if not g.allied(a, r):
		errs.append("always: two computers didn't ally (%s)" % g.ally_why(a, r))
	_now(g, {"kind": "unally", "player": 2, "other": 3})
	g.truces[Game.pair_key(a, r)] = g.t + 20
	_run(g, 12)
	if g.allied(a, r):
		errs.append("always: allied in a truce")
	_run(g, 16)
	if not g.allied(a, r):
		errs.append("always: not allied again after the truce")
	_now(g, {"kind": "stance", "player": 2, "other": 1, "type": "always"})
	g.declare_war(1, r, true)
	if g.at_war(1, a):
		errs.append("always: a friend joined a war against you")
	# always enemy, always neutral
	g = Scenario.start(_sc())
	a = g.scn.slots[2]
	r = g.scn.slots[3]
	g.met[a] = true
	_now(g, {"kind": "ally", "player": 2, "other": 1})
	op = g.opinion(a, 1)
	_now(g, {"kind": "stance", "player": 2, "other": 1, "type": "enemy"})
	if g.allied(a, 1) or g.enemy_of(a) != 1 or g.ally_why(1, a) == "" or g.opinion(a, 1) != op - 100:
		errs.append("enemy: allied %s, its enemy %d, opinion %d then %d" % [g.allied(a, 1), g.enemy_of(a), op, g.opinion(a, 1)])
	g.add_mod(a, 1, "gift", 900, 999.0)
	_run(g, 70)
	if g.enemy_of(a) != 1:
		errs.append("enemy: taken back after gifts")
	_now(g, {"kind": "stance", "player": 2, "other": 1, "type": "neutral"})
	g.truces.clear()
	if g.enemy_of(a) != 0 or g.opinion(a, 1) != 0 or g.ally_why(1, a) != "They will not ally with you" or g.declare_why(a, 1) != "They stay neutral" or g.proclaim_why(a, 1) != "They stay neutral":
		errs.append("neutral: enemy %d, opinion %d, ally %s, war %s" % [g.enemy_of(a), g.opinion(a, 1), g.ally_why(1, a), g.declare_why(a, 1)])
	_now(g, {"kind": "ally", "player": 2, "other": 3})
	g.declare_war(1, r, true)
	if g.at_war(1, a):
		errs.append("neutral: joined a war against you")
	# an alliance a trigger made doesn't end over a low opinion
	g = Scenario.start(_sc())
	a = g.scn.slots[2]
	_now(g, {"kind": "ally", "player": 2, "other": 1})
	g.add_mod(a, 1, "x", -900, 999.0)
	_run(g, 3)
	if not g.allied(a, 1):
		errs.append("ally: a scripted alliance ended over an opinion")
	# a computer never asks for an alliance in a scenario by itself
	g.scn.switches.ai_diplomacy = true
	if g.offer_alliance(a, 0):
		errs.append("a computer offered an alliance unscripted")


func _help(errs: Array) -> void:
	var g := Scenario.start(_sc())
	var a: int = g.scn.slots[2]
	var r: int = g.scn.slots[3]
	var cap := g.capital_of(1)
	var post := -1
	for q in g.all_nbr[cap]:
		if g.nation_of(q) == 0 and not g.G.provs[q].get("lake", false) and g.open_nbr[cap].any(func(x): return x.q == q):
			post = q
	g.buildings[post] = {"stage": 0, "born": -10, "owner": a}   # (0.47.11: a rally point counts only in its own land)
	_now(g, {"kind": "ally", "player": 2, "other": 1})
	_now(g, {"kind": "guard", "player": 2, "prov": post})
	_now(g, {"kind": "help", "player": 2, "other": 1, "type": "on"})
	Scenario.place_troops(g, a, g.capital_of(a), {"d-sword": 30})
	var mine := func(): return g.units.filter(func(u): return u.kind == "army" and u.owner == a and g.troop_count(u) >= 25)
	for i in 60:
		_run(g, 10)
		if mine.call().any(func(u): return u.prov == post and not u.moving):
			break
	if not mine.call().any(func(u): return u.prov == post):
		errs.append("guard: Anders' army is at %s, not %d" % [mine.call().map(func(u): return u.prov), post])
	# the player's own war: Anders isn't in it until the enemy is in the player's land
	g.declare_war(1, r, true)
	_run(g, 5)
	if g.at_war(a, r):
		errs.append("help: Anders joined before anyone came")
	Scenario.place_troops(g, r, cap, {"d-spear": 12})
	if not Scenario.cause(g, {"kind": "invaded", "player": 1, "other": 3}) or Scenario.cause(g, {"kind": "invaded", "player": 1, "other": 2}):
		errs.append("invaded: the Renegades in the capital aren't seen")
	var came := false
	for i in 40:
		_run(g, 5)
		came = came or mine.call().any(func(u): return u.prov == cap)
		if came:
			break
	if not g.at_war(a, r) or not came:
		errs.append("help: at war %s, came %s" % [g.at_war(a, r), came])
	if mine.call().any(func(u): return u.owner != a):
		errs.append("help: his army changed hands")
	_now(g, {"kind": "guard", "player": 2, "prov": -1})
	_now(g, {"kind": "help", "player": 2, "other": 1, "type": "off"})
	var C := Scenario.army_calls(g, g.nations[a])
	if not C.help.is_empty() or C.guard != -1:
		errs.append("help: orders taken back still stand: %s" % [C])


func _flirts(errs: Array) -> void:
	var say := func(tx): return [{"kind": "notify", "speaker": "", "title": "", "text": tx}]
	var sc := _sc([_t("each", [{"kind": "growl", "player": 1, "other": 3, "mood": "any", "n": 0.0}], say.call("each"), true),
		_t("second", [{"kind": "growl", "player": 1, "other": 3, "mood": "bad", "n": 2.0}], say.call("second")),
		_t("flirt", [{"kind": "flirt", "player": 1, "other": 2, "n": 0.0}], say.call("flirt"), true),
		_t("war", [{"kind": "declared", "player": 1, "other": 0}], say.call("war"))])
	var g := Scenario.start(sc)
	var got := []
	g.on_scn = func(ev): got.append(ev.text)
	g.race_of[1] = "swamp"
	var r: int = g.scn.slots[3]
	g.met[r] = true
	for i in 2:
		g.do("dx_act", ["growl", r])
		_run(g, 1)
		g.dipl_state().mods.clear()
	if got != ["each", "each", "second"]:
		errs.append("growls: %s" % [got])
	g.race_of[1] = "realm"
	got.clear()
	Scenario.happened(g, "flirt", 1, g.scn.slots[2], "good")
	_run(g, 1)
	g.declare_war(1, r, true)
	_run(g, 1)
	if got != ["flirt", "war"]:
		errs.append("flirt and war: %s" % [got])
	# a real flirt, with a leader of the other sex
	var lady := ""
	for L in g.LEADERS:
		if g.LEADERS[L].race == "realm" and g.LEADERS[L].get("sex") == "f":
			lady = L
	var a: int = g.scn.slots[2]
	g.nations[a].leader = lady
	got.clear()
	g.do("dx_act", ["flirt", a])
	_run(g, 1)
	if got != ["flirt"]:
		errs.append("flirting with %s: %s (%s)" % [lady, got, g.flirt_why(a)])


func _branches(errs: Array) -> void:
	DirAccess.make_dir_recursive_absolute(BASE + "scn/")
	var ask := {"kind": "ask", "what": "side", "title": "Whose side?", "a": "Join", "b": "Refuse"}
	for it in [["m1", 1, {}, [_t("t1", [{"kind": "time", "cmp": "at_least", "n": 1.0}], [ask])]], ["m2a", 2, {"mission": "m1", "what": "side", "answer": "1"}, []],
			["m2b", 2, {"mission": "m1", "what": "side", "answer": "2"}, []], ["m3", 3, {}, []]]:
		var sc := _sc(it[3])
		sc.id = it[0]
		sc.title = it[0]
		sc.kind = "campaign"
		sc.order = it[1]
		sc.after = it[2]
		Scenario.write(BASE + "scn/%s.json" % it[0], sc)
	var keep := Progress.read()
	var all := Progress.scenarios("campaign", BASE + "scn/")
	var open := func(): return all.filter(func(h): return Progress.locked_why(h, all) == "").map(func(h): return h.id)
	var nx := func(id): return Progress.next_mission(id, BASE + "scn/").get("id", "")
	Progress.write({"won": {}})
	var got := [open.call()]
	Progress.record_win("m1", 1, 100.0, {"side": "1"})
	got.append([open.call(), nx.call("m1")])
	Progress.record_win("m2a", 1, 100.0)
	got.append([open.call(), nx.call("m2a")])
	Progress.record_win("m1", 1, 100.0, {"side": "2"})
	got.append([open.call(), nx.call("m1"), nx.call("m2b")])
	Progress.record_win("m1", 1, 100.0, {"side": "1"})
	got.append([open.call(), nx.call("m1")])
	var want := [["m1"], [["m1", "m2a"], "m2a"], [["m1", "m2a", "m3"], "m3"], [["m1", "m2a", "m2b", "m3"], "m2b", "m3"], [["m1", "m2a", "m2b", "m3"], "m2a"]]
	if got != want:
		errs.append("branches: %s, not %s" % [got, want])
	if all[0].asks != [{"what": "side", "title": "Whose side?", "answers": [["1", "Join"], ["2", "Refuse"]]}]:
		errs.append("branches: the header's choices %s" % [all[0].asks])
	Progress.write(keep)


## 0.47.8: creatures and Ghouls, placed and spawned; each can be fought and beaten; sinking land renumbers them.
func _mobs(errs: Array) -> void:
	var sc := _sc([_t("m", [{"kind": "time", "cmp": "at_least", "n": 1.0}], [{"kind": "mob", "what": "zombie", "n": 5.0, "prov": -1, "item": ""},
		{"kind": "mob", "what": "ghoul:d-sword", "n": 3.0, "prov": -1, "item": "bmap"}, {"kind": "mob", "what": "gang:d-spear", "n": 2.0, "prov": -1, "item": ""}])])
	var free: Array = land.filter(func(p): return not [sc.player.start, sc.computers[0].start, sc.computers[1].start].has(p))
	for i in 3:
		sc.triggers[0].effects[i].prov = free[i]
	sc.preset.gangs = []
	for i in Scenario.MOBS.size():
		sc.preset.gangs.append({"prov": free[4 + i], "troops": {Scenario.mob_troop(Scenario.MOBS[i][0]): 2}, "drop": "", "monster": Scenario.MOBS[i][0]})
	sc.preset.gangs.append({"prov": free[12], "troops": {"d-sword": 4}, "drop": "", "undead": true})
	sc = Scenario.normalize(sc)
	if not Scenario.check(sc).is_empty():
		errs.append("mobs: %s" % [Scenario.check(sc)])
	var g := Scenario.start(sc)
	var at := func(p): return g.units.filter(func(u): return u.get("bandit", false) and u.prov == p)
	for i in Scenario.MOBS.size():
		var L: Array = at.call(free[4 + i])
		if L.size() != 1 or L[0].get("monster") != Scenario.MOBS[i][0] or g.troop_count(L[0]) != 2 or g.raw_strength(L) <= 0:
			errs.append("mobs: %s isn't there: %s" % [Scenario.MOBS[i][1], L.map(func(u): return [u.get("monster"), u.troops])])
	if at.call(free[12]).size() != 1 or not at.call(free[12])[0].get("undead", false):
		errs.append("mobs: no Ghouls placed")
	_run(g, 2)
	if at.call(free[0]).size() != 1 or at.call(free[0])[0].troops != {"m-zombie": 5} or not at.call(free[1])[0].get("undead", false) or at.call(free[1])[0].get("drop") != "bmap" or at.call(free[2])[0].troops != {"d-spear": 2}:
		errs.append("mobs: the trigger's aren't as set")
	for p in [free[0], free[1], free[4]]:   # beaten in battle
		Scenario.place_troops(g, 1, p, {"d-sword": 80})
	_run(g, 120)
	for p in [free[0], free[1], free[4]]:
		if not at.call(p).is_empty():
			errs.append("mobs: 80 Footmen didn't beat %s" % [at.call(p).map(func(u): return [u.name, u.troops])])
	if not Scenario.cause(g, {"kind": "bandits_killed", "what": "monsters", "prov": free[4], "cmp": "at_least", "n": 1.0}):
		errs.append("mobs: the Ents beaten aren't counted")
	var s2 := Game.load_text(g.save_text())
	if s2.units.filter(func(u): return u.get("undead", false)).size() != 1:
		errs.append("mobs: Ghouls lost in a save")
	sc.computers[1].undead = true
	sc = Scenario.normalize(sc)
	g = Game.load_text(Scenario.start(sc).save_text())
	var dead: int = g.scn.slots[3]
	var alive: int = g.scn.slots[2]
	if not Art.is_ghoul(g, {}, dead, "d-sword") or Art.is_ghoul(g, {}, dead, Game.MAGE) or Art.is_ghoul(g, {}, alive, "d-sword") or Art.is_ghoul(g, {}, 1, "d-sword"):
		errs.append("mobs: the undead nation's soldiers aren't Ghouls, or others are")
	sc.preset.digs = [{"prov": 5, "item": "", "gold": 5, "wood": 0, "food": 0, "tech": "", "shown": false}]
	sc.preset.deposits = [5, 2]
	sc.triggers[0].effects.append({"kind": "way", "player": 2, "type": "open", "prov": 3, "to": 5})
	var was: Array = sc.preset.gangs.map(func(x): return x.prov)
	MapEdit.remap_provs(sc, func(p): return -1 if p == 2 else p - 1 if p > 2 else p)
	if sc.preset.gangs.map(func(x): return x.prov) != was.filter(func(p): return p != 2).map(func(p): return p - 1 if p > 2 else p) or sc.preset.digs[0].prov != 4 or sc.preset.deposits != [4] or sc.triggers[0].effects[3].to != 4:
		errs.append("mobs: they don't follow the provinces' new numbers")


## 0.47.7: a way through a closed border: each kind opens, armies can go there, and it closes again.
func _ways(errs: Array) -> void:
	for style in ["river", "mountains", "trees"]:
		var sc := _sc()
		var n := -1
		for i in sc.map.edges.size():
			var E: Dictionary = sc.map.edges[i]
			if E.get("b") != null and int(E.b) >= 0 and int(E.a) >= 0 and E.open and land.has(int(E.a)) and land.has(int(E.b)):
				n = i
				break
		var e: Dictionary = sc.map.edges[n]
		e.open = false
		e.style = style
		var p := int(e.a)
		var q := int(e.b)
		var way := {"kind": "way", "player": 2, "type": "open", "prov": p, "to": q}
		sc.triggers = [_t("w", [{"kind": "holds", "player": 1, "prov": p}], [way])]
		if not Scenario.check(Scenario.normalize(sc)).is_empty():
			errs.append("way %s: %s" % [style, Scenario.check(sc)])
		var g := Scenario.start(Scenario.normalize(sc))
		if g.open_between(p, q):
			errs.append("way %s: open from the start" % style)
		_run(g, 1)
		if g.nation_of(p) != 1:
			if g.open_between(p, q):
				errs.append("way %s: opened before the player held the province" % style)
			g.buildings[p] = {"stage": 0, "born": -10, "owner": 1}
			_run(g, 1)
		if not g.open_between(p, q) or g.paths.values() != [Scenario.WAYS[style]]:
			errs.append("way %s: open %s, %s" % [style, g.open_between(p, q), g.paths])
		way.type = "close"
		_now(g, way)
		if g.open_between(p, q) or not g.paths.is_empty():
			errs.append("way %s: not closed again" % style)
	if not Scenario.check(_sc([_t("b", [{"kind": "time", "n": 1.0}], [{"kind": "way", "player": 2, "type": "open", "prov": -1, "to": -1}])])).any(func(x): return x.contains("between the two provinces")):
		errs.append("way: no provinces picked passes the check")


func _links(errs: Array) -> void:
	var s := "Two [[Wayfinder]]s, a [[Reliquary|vault]], the [[Wayfinder]]'s pack, [[Fort]]."
	var bb := CodexWindow.link_bbcode(s)
	if not bb.contains("[u]Wayfinders[/u]") or not bb.contains("[u]Wayfinder's[/u]") or not bb.contains("[u]vault[/u][/color][/url],") or not bb.contains("[u]Fort[/u][/color][/url]."):
		errs.append("links: %s" % bb)
	if CodexWindow.link_plain(s) != "Two Wayfinders, a vault, the Wayfinder's pack, Fort." or CodexWindow.link_targets(s) != ["Wayfinder", "Reliquary", "Wayfinder", "Fort"]:
		errs.append("links: plain %s" % CodexWindow.link_plain(s))
	var c := CodexWindow.new()
	c.entries = [{"low": "wayfinder"}, {"low": "ruins"}, {"low": "grove"}]
	if c.singular("Wayfinders") != "Wayfinder" or c.singular("Ruins") != "Ruins" or c.singular("Nothings") != "Nothings":
		errs.append("links: plurals %s" % [c.singular("Wayfinders")])
	c.free()


func _checks(errs: Array) -> void:
	for bad in [[{"kind": "state", "player": 1, "type": "dormant"}, "computer nation"], [{"kind": "attack", "player": 2, "other": 0, "type": "period", "n": 5.0}, "other player"],
			[{"kind": "attack", "player": 2, "other": 1, "type": "with", "third": 0, "n": 5.0}, "follow"], [{"kind": "ask", "what": "x", "a": "Yes"}, "two answers"],
			[{"kind": "ally", "player": 2, "other": 2}, "other player"]]:
		var why := Scenario.check(_sc([_t("b", [{"kind": "time", "n": 1.0}], [bad[0]])]))
		if not why.any(func(x): return x.contains(bad[1])):
			errs.append("check: %s passes: %s" % [bad[0], why])
	if not Scenario.check(_sc([_t("b", [{"kind": "choice", "what": "zip", "answer": "1"}], [{"kind": "victory"}])])).any(func(x): return x.contains("no such choice")):
		errs.append("check: a choice that isn't there passes")


func _editor(errs: Array) -> void:
	var tree: SceneTree = Engine.get_main_loop()
	var ed: Node = load("res://scenes/editor.tscn").instantiate()
	ed.save_dir = BASE + "ed/"
	ed.play_scene = ""
	tree.root.add_child(ed)
	ed.sc = _sc()
	ed.sc.id = "typed"
	ed._refresh(true)
	ed.f_title.grab_focus()
	ed.f_title.text = "A New Name"
	ed._save()
	if ed.f_title.text != "A New Name" or Scenario.read(BASE + "ed/typed.json").title != "A New Name":
		errs.append("editor: a title still being typed was lost: \"%s\"" % ed.f_title.text)
	# every cause and effect can be added and shows its fields
	ed._add_trigger()
	for k in Scenario.CAUSES:
		ed.sc.triggers[0].causes.append(ed._new_step(k, true))
	for k in Scenario.EFFECTS:
		ed.sc.triggers[0].effects.append(ed._new_step(k, false))
	for ty in Scenario.ATTACKS:
		var e: Dictionary = ed._new_step("attack", false)
		e.type = ty[0]
		ed.sc.triggers[0].effects.append(e)
	ed._open_triggers(0)
	var a: Dictionary = ed._new_step("ally", false)
	if a.player != 2 or a.other != 1:
		errs.append("editor: a new alliance is between %d and %d" % [a.player, a.other])
	ed._remove_computer(0)
	if ed.sc.triggers[0].effects.any(func(e): return e.get("other", 0) == 3 or e.get("player", 0) == 3):
		errs.append("editor: the triggers still name Player 3 after a nation was taken out")
	ed._fill_tabs()
	ed.queue_free()

