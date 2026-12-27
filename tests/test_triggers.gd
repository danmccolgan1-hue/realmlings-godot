extends RefCounted
## 0.25.0: a scenario's triggers, timers, quests and ending (Scenario.step and friends): every cause and how it
## compares, the four ways causes combine, once and repeating (again only after coming false), effects in order with
## waits, countdowns and stopwatches, quests, spawning, giving, Victory and Defeat (and a realm that falls), the
## stats, the pop-ups the view is sent, and a save made while a wait is running.

var land := []


func run() -> Array:
	var errs := []
	var keep := Game.QUESTS
	Game.QUESTS = false
	_causes(errs)
	_modes(errs)
	_running(errs)
	_ending(errs)
	_stats(errs)
	Game.QUESTS = keep
	return errs


func _sc() -> Dictionary:
	var sc := Scenario.make("trig", "ember", 30)
	land = range(sc.map.provinces.size()).filter(func(i): return not sc.map.provinces[i].get("lake", false))
	sc.player.start = land[0]
	sc.computers = [{"race": "swamp", "start": land[land.size() - 1], "leader": "", "ai": "easy", "nation": {}}]
	sc.switches.monsters = false
	sc.switches.ruins = false
	sc.switches.bandit_waves = false
	return sc


func _trig(id: String, causes: Array, effects: Array, mode := "and", repeat := false) -> Dictionary:
	return {"id": id, "name": id, "repeat": repeat, "mode": mode, "causes": causes, "effects": effects}


func _causes(errs: Array) -> void:
	var sc := _sc()
	sc.preset.stock = {1: {"gold": 500}}
	sc.preset.buildings = [{"prov": land[0], "owner": 1, "type": "farm"}]
	sc.preset.units = [{"prov": land[0], "owner": 1, "troops": {"d-sword": 4}}]
	sc.preset.techs = {1: ["roads"]}
	sc.preset.wars = [[1, 2]]
	var g := Scenario.start(sc)
	var c := func(kind: String, extra := {}) -> bool:
		var d := {"kind": kind, "player": 1}
		d.merge(extra, true)
		return Scenario.cause(g, d)
	var want := [
		["building at least 1 farm", c.call("building", {"what": "farm", "cmp": "at_least", "n": 1.0}), true],
		["building exactly 2 farms", c.call("building", {"what": "farm", "cmp": "exactly", "n": 2.0}), false],
		["units at least 4 Footmen", c.call("unit", {"what": "d-sword", "cmp": "at_least", "n": 4.0}), true],
		["units at most 3 Footmen", c.call("unit", {"what": "d-sword", "cmp": "at_most", "n": 3.0}), false],
		["a Mason", c.call("unit", {"what": "mason", "cmp": "at_least", "n": 1.0}), true],
		["gold exactly 500", c.call("resource", {"what": "gold", "cmp": "exactly", "n": 500.0}), true],
		["Roads researched", c.call("tech", {"what": "roads"}), true],
		["Walls researched", c.call("tech", {"what": "walls"}), false],
		["at least 1 province", c.call("provinces", {"cmp": "at_least", "n": 1.0}), true],
		["the capital explored", c.call("explored", {"prov": land[0]}), true],
		["the far end explored", c.call("explored", {"prov": land[land.size() - 1]}), false],
		["at war with Player 2", c.call("war", {"other": 2}), true],
		["allied with Player 2", c.call("alliance", {"other": 2}), false],
		["a relic", c.call("item", {"what": "callum"}), false],
		["no time yet", c.call("time", {"cmp": "at_least", "n": 10.0}), false],
		["no timer yet", c.call("timer", {"what": "x", "cmp": "at_least", "n": 0.0}), false],
		["Player 2's provinces", Scenario.cause(g, {"kind": "provinces", "player": 2, "cmp": "at_least", "n": 1.0}), true],
	]
	for w in want:
		if w[1] != w[2]:
			errs.append("cause: %s is %s" % [w[0], w[1]])
	_bandit_causes(errs)


## 0.46.5: bandits left, bandits destroyed in a province, and a relic in a Wayfinder's pack (not the Reliquary).
func _bandit_causes(errs: Array) -> void:
	var g := Scenario.start(_sc())
	for u in g.units.duplicate():
		if u.get("bandit", false):
			g.remove_army(u)
	var none := {"kind": "bandits", "what": "gangs", "cmp": "at_most", "n": 0.0}
	if not Scenario.cause(g, none):
		errs.append("bandits: none left should be true on a map with none")
	var p: int = land[2]
	var a := g.spawn_bandit(p)
	var m := g.spawn_monster(land[3], GameData.c("MONSTERS").keys()[0], 0)
	if Scenario.cause(g, none) or not Scenario.cause(g, {"kind": "bandits", "what": "any", "cmp": "exactly", "n": 2.0}) \
			or not Scenario.cause(g, {"kind": "bandits", "what": "monsters", "cmp": "exactly", "n": 1.0}):
		errs.append("bandits: a gang and a monster aren't counted right")
	var killed := {"kind": "bandits_killed", "what": "gangs", "prov": p, "cmp": "at_least", "n": 1.0}
	if Scenario.cause(g, killed):
		errs.append("bandits_killed: true before any died")
	a.troops = {}
	g.remove_army(a)
	if not Scenario.cause(g, killed) or Scenario.cause(g, {"kind": "bandits_killed", "what": "gangs", "prov": land[3], "cmp": "at_least", "n": 1.0}):
		errs.append("bandits_killed: the gang destroyed at %d isn't counted there (and only there)" % p)
	g.remove_army(m)   # (gone with troops left: not destroyed)
	if Scenario.cause(g, {"kind": "bandits_killed", "what": "monsters", "prov": land[3], "cmp": "at_least", "n": 1.0}):
		errs.append("bandits_killed: a monster that left was counted as destroyed")
	if not Scenario.cause(g, {"kind": "bandits", "what": "any", "cmp": "at_most", "n": 0.0}):
		errs.append("bandits: none left after both went")
	var wf = null
	for u in g.units:
		if u.owner == 1 and u.kind == str(GameData.c("WAYFINDER")):
			wf = u
	if wf == null:
		Scenario.place_worker(g, 1, land[0], "wayfinder")
		for u in g.units:
			if u.owner == 1 and u.kind == str(GameData.c("WAYFINDER")):
				wf = u
	if wf is Dictionary:
		Quests.bag(wf).append("callum")
		if not Scenario.cause(g, {"kind": "carried", "player": 1, "what": "callum"}):
			errs.append("carried: a relic in a Wayfinder's pack isn't seen")
		if Scenario.cause(g, {"kind": "item", "player": 1, "what": "callum"}):
			errs.append("item: a relic in a Wayfinder's pack counted as in the Reliquary")
	else:
		errs.append("carried: no Wayfinder to test with")


func _modes(errs: Array) -> void:
	var g := Scenario.start(_sc())
	var yes := {"kind": "time", "cmp": "at_least", "n": 0.0}
	var no := {"kind": "time", "cmp": "at_least", "n": 9999.0}
	var cases := [["and", [yes, yes], true], ["and", [yes, no], false], ["or", [no, yes], true], ["or", [no, no], false],
		["xor", [yes, no], true], ["xor", [yes, yes], false], ["xand", [yes, yes], true], ["xand", [no, no], true], ["xand", [yes, no], false]]
	for cs in cases:
		if Scenario.holds(g, _trig("m", cs[1], [], cs[0])) != cs[2]:
			errs.append("mode %s of %s isn't %s" % [cs[0], cs[1].map(func(x): return x.n == 0.0), cs[2]])


func _running(errs: Array) -> void:
	var sc := _sc()
	sc.quests = [{"id": "q1", "kind": "main", "title": "Main", "text": "", "status": "active"},
		{"id": "q2", "kind": "side", "title": "Side", "text": "", "status": "hidden"}]
	sc.preset.stock = {1: {"gold": 1000, "wood": 0, "food": 100}}
	sc.triggers = [
		# a countdown from 2 s starts at 0.5 s; at 0 it spawns soldiers and a farm and shows the side quest
		_trig("clock", [{"kind": "time", "cmp": "at_least", "n": 0.5}], [{"kind": "timer", "what": "c", "type": "countdown", "n": 2.0},
			{"kind": "timer", "what": "w", "type": "stopwatch"}]),
		_trig("spawn", [{"kind": "timer", "what": "c", "cmp": "at_most", "n": 0.0}], [{"kind": "spawn_unit", "player": 1, "prov": land[0], "what": "d-spear", "n": 6.0},
			{"kind": "spawn_building", "player": 1, "prov": land[1], "what": "farm"}, {"kind": "quest", "what": "q2", "status": "active"},
			{"kind": "tech", "player": 1, "what": "walls"}]),
		# repeating: each time gold comes up to 900 or more again, 400 is taken (1000 -> 600; +500 -> 1100 -> 700)
		_trig("tax", [{"kind": "resource", "player": 1, "what": "gold", "cmp": "at_least", "n": 900.0}], [{"kind": "resource", "player": 1, "what": "gold", "n": -400.0}], "and", true),
		_trig("refill", [{"kind": "timer", "what": "w", "cmp": "at_least", "n": 3.0}], [{"kind": "resource", "player": 1, "what": "gold", "n": 500.0}]),
		# a message, the quest done, a wait of 4 s, then Victory
		_trig("win", [{"kind": "time", "cmp": "at_least", "n": 6.0}], [{"kind": "notify", "player": 1, "speaker": "havva", "title": "Done", "text": "Well."},
			{"kind": "quest", "what": "q1", "status": "completed"}, {"kind": "wait", "n": 4.0}, {"kind": "victory"}]),
	]
	var why := Scenario.check(sc)
	if not why.is_empty():
		errs.append("running: problems %s" % [why])
		return
	Scenario.write("user://test_triggers.json", sc)
	var g := Scenario.start(Scenario.read("user://test_triggers.json"))
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_triggers.json"))
	var evs := []
	g.on_scn = func(ev): evs.append([g.t, ev])
	g.paused = false
	var gold := []
	while g.t < 7.0:
		g.step_fixed()
		gold.append(g.stock.gold)
	var R: Dictionary = g.scn_run
	if R.fired.get("tax", 0) != 2:
		errs.append("running: the repeating trigger fired %s times, not 2 (gold went %s)" % [R.fired.get("tax", 0), [gold[0], gold.max(), gold[gold.size() - 1]]])
	if not g.units.any(func(u): return u.kind == "army" and u.troops.get("d-spear", 0) == 6) or not g.extras.get(land[1], []).any(func(x): return x.type == "farm"):
		errs.append("running: the countdown's soldiers or farm aren't there")
	if R.quests.q2 != "active" or R.quests.q1 != "completed" or not g.has_tech("walls"):
		errs.append("running: quests %s, walls %s" % [R.quests, g.has_tech("walls")])
	if R.timers.c.v != 0.0 or absf(R.timers.w.v - (g.t - 0.5)) > 0.2:
		errs.append("running: timers %s at %s" % [R.timers, g.t])
	if Scenario.shown_quests(g).map(func(q): return q.id) != ["q1", "q2"]:
		errs.append("running: shown quests %s" % [Scenario.shown_quests(g)])
	if evs.size() != 1 or evs[0][1].kind != "notify" or evs[0][1].speaker != "havva" or absf(evs[0][0] - 6.0) > 0.2:
		errs.append("running: the message came as %s" % [evs])
	# a save while the wait runs: the Victory comes in the loaded game too, at the same time
	var h := Game.load_text(g.save_text())
	var hev := []
	h.on_scn = func(ev): hev.append([h.t, ev])
	h.paused = false
	while g.t < 11.0:
		g.step_fixed()
		h.step_fixed()
	if R.result != "victory" or h.scn_run.result != "victory" or h.checksum() != g.checksum():
		errs.append("running: the result is %s (loaded: %s)" % [R.result, h.scn_run.result])
	if evs.size() != 2 or evs[1][1].kind != "end" or absf(evs[1][0] - 10.0) > 0.2 or hev.size() != 1:
		errs.append("running: Victory came as %s / %s" % [evs, hev])


func _ending(errs: Array) -> void:
	var sc := _sc()
	sc.triggers = [_trig("lose", [{"kind": "time", "cmp": "at_least", "n": 1.0}], [{"kind": "defeat"}, {"kind": "victory"}])]
	var g := Scenario.start(sc)
	var evs := []
	g.on_scn = func(ev): evs.append(ev)
	g.paused = false
	while g.t < 2.0:
		g.step_fixed()
	if g.scn_run.result != "defeat" or evs.filter(func(e): return e.kind == "end").size() != 1:
		errs.append("ending: Defeat then Victory gave %s (%s)" % [g.scn_run.result, evs])
	# a realm that falls is a Defeat, with the scenario's pop-up, not the usual
	var f := Scenario.start(_sc())
	var fev := []
	var usual := []
	f.on_scn = func(ev): fev.append(ev)
	f.on_game_over = func(w): usual.append(w)
	f.game_over(0)
	if f.scn_run.result != "defeat" or fev.size() != 1 or not usual.is_empty():
		errs.append("ending: a fallen realm gave %s, %s, usual %s" % [f.scn_run.result, fev, usual])


func _stats(errs: Array) -> void:
	var sc := _sc()
	sc.preset.units = [{"prov": land[0], "owner": 1, "troops": {"d-sword": 20}}, {"prov": land[0], "owner": 2, "troops": {"d-sw-axe": 3}}]
	sc.preset.wars = [[1, 2]]
	var duel := Duel.ON
	Duel.ON = false   # (0.43.0: the 3 would walk away unharmed under the new rules; this counts the kills)
	var g := Scenario.start(sc)
	g.paused = false
	var st0: Dictionary = g.scn_run.stats.duplicate(true)
	if st0.wars != 1:
		errs.append("stats: %d wars at the start, not 1" % st0.wars)
	g.stock.gold += 50.0
	for i in 2400:
		g.step_fixed()
	Duel.ON = duel
	var S: Dictionary = g.scn_run.stats
	if S.kills < 3:
		errs.append("stats: %d enemies slain (20 Footmen against 3)" % S.kills)
	if S.gathered.gold < 50:
		errs.append("stats: %.0f gold gathered" % S.gathered.gold)
	if S.spent.food <= 0 and S.spent.gold <= 0 and S.spent.wood <= 0:
		errs.append("stats: nothing spent in 2 minutes")
