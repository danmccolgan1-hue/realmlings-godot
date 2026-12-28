extends RefCounted
## 0.47.9: plots reserved for the triggers' buildings; the trigger effects that give or explore a province, make nations
## meet, prohibit diplomacy and set an AI behavior; the behaviors themselves; the quests off a campaign mission's screen
## and its messages; and the editor: the AI tab, the Arrange mode, and windows that stay where they were scrolled.

const BASE := "user://test_v0479/"
var land := []


func run() -> Array:
	var errs := []
	var keep := Game.QUESTS
	Game.QUESTS = false
	_plots(errs)
	_provinces(errs)
	_meets(errs)
	_locks(errs)
	_behavior(errs)
	_plays(errs)
	_garrisons(errs)
	_format(errs)
	await _hud(errs)
	await _editor(errs)
	Game.QUESTS = keep
	return errs


func _sc(trigs := []) -> Dictionary:
	var sc := Scenario.make("v0479", "ember", 40)
	land = range(sc.map.provinces.size()).filter(func(i): return not sc.map.provinces[i].get("lake", false))
	sc.kind = "campaign"
	sc.player.start = land[0]
	sc.player.leaders = ["captain_martin"]
	sc.computers = [{"race": "realm", "start": land[land.size() / 2], "leader": "captain_anders", "ai": "moderate", "nation": {}},
		{"race": "realm", "start": land[land.size() - 1], "leader": "weylyn", "ai": "easy", "nation": {}}]
	for k in sc.switches:
		sc.switches[k] = false
	sc.triggers = trigs
	return Scenario.normalize(sc)


## The scenario as it comes back from its file.
func _filed(sc: Dictionary) -> Dictionary:
	DirAccess.make_dir_recursive_absolute(BASE)
	Scenario.write(BASE + "filed.json", sc)
	return Scenario.read(BASE + "filed.json")


func _t(id: String, causes: Array, effects: Array, repeat := false) -> Dictionary:
	return {"id": id, "name": id, "repeat": repeat, "mode": "and", "causes": causes, "effects": effects}


func _run(g: Game, sec: float) -> void:
	g.paused = false
	g.started = true
	for i in int(sec / Game.STEP):
		g.step_fixed()


func _free(g: Game, near := -1) -> int:
	for p in (g.all_nbr[near] if near >= 0 else land):
		if g.nation_of(p) == 0 and not g.G.provs[p].get("lake", false):
			return p
	return -1


func _plots(errs: Array) -> void:
	var sc := _sc()
	sc.preset.reserved = {land[0]: 1}
	sc = _filed(sc)
	var g := Scenario.start(sc)
	var cap: int = g.capital
	if g.plot_cap(cap) != 5:
		errs.append("plots: the capital shows %d, not 5" % g.plot_cap(cap))
	while g.free_plot(cap) >= 0:
		g.extras[cap] = g.extras_in(cap) + [{"type": "farm", "slot": g.free_plot(cap), "born": -10}]
	if g.extras_in(cap).size() != 5 or Scenario.place_building(g, 1, cap, "farm"):
		errs.append("plots: %d buildings fit beside the reserved plot" % g.extras_in(cap).size())
	Scenario.effect(g, {"kind": "spawn_building", "player": 1, "prov": cap, "what": "forge"})
	var slots := {}
	for x in g.extras_in(cap):
		slots[x.slot] = true
	if g.extras_in(cap).size() != 6 or slots.size() != 6 or g.extras_in(cap)[5].type != "forge" or g.plot_cap(cap) != 6 or g.reserved_plots(cap) != 0:
		errs.append("plots: the trigger's forge: %s" % [g.extras_in(cap)])
	Scenario.effect(g, {"kind": "spawn_building", "player": 1, "prov": cap, "what": "farm"})
	if g.extras_in(cap).size() != 6:
		errs.append("plots: a seventh building")
	# an outpost made a fort while its plots are kept, and a Mason at work on the last open one
	g = Scenario.start(sc)
	var p := _free(g)
	g.scn.reserved[p] = 2
	g.buildings[p] = {"stage": 1, "born": -10, "owner": 1}
	g.extras[p] = [{"type": "farm", "slot": 0, "born": -10}]
	for i in 2:
		Scenario.effect(g, {"kind": "spawn_building", "player": 1, "prov": p, "what": "farm"})
	if g.extras[p].map(func(x): return x.slot) != [0, 2, 3] or g.free_plot(p) != 1:
		errs.append("plots: a fort's: %s, free %d" % [g.extras[p], g.free_plot(p)])
	var s := Game.load_text(g.save_text())
	if s.plot_cap(cap) != 5:
		errs.append("plots: a save forgets the reserved ones")


func _provinces(errs: Array) -> void:
	var g := Scenario.start(_sc())
	var a: int = g.scn.slots[2]
	var p := _free(g, g.capital)
	Scenario.effect(g, {"kind": "give_prov", "player": 1, "prov": p})
	Scenario.place_building(g, 1, p, "farm")
	if g.nation_of(p) != 1 or not g.owned(p):
		errs.append("give: an unclaimed province: %d" % g.nation_of(p))
	Scenario.effect(g, {"kind": "give_prov", "player": 2, "prov": p})
	if g.nation_of(p) != a or g.extras_in(p).size() != 1:
		errs.append("give: to Anders: %d, %s" % [g.nation_of(p), g.extras_in(p)])
	Scenario.effect(g, {"kind": "give_prov", "player": 1, "prov": g.capital_of(a)})
	if g.capital_of(a) < 0 or g.nation_of(g.capital_of(a)) != a:
		errs.append("give: a capital changed hands")
	_run(g, 3)
	var far := -1
	for q in land:
		if not g.explored.has(q):
			far = q
	Scenario.effect(g, {"kind": "explore", "player": 1, "prov": far})
	if not g.explored.has(far) or not Scenario.cause(g, {"kind": "explored", "player": 1, "prov": far}):
		errs.append("explore: province %d stays dark" % far)


func _meets(errs: Array) -> void:
	var g := Scenario.start(_sc([_t("m", [{"kind": "met", "player": 1, "other": 2}], [{"kind": "resource", "player": 1, "what": "gold", "n": 500.0}]),
		_t("any", [{"kind": "met", "player": 1, "other": 0}], [{"kind": "resource", "player": 1, "what": "wood", "n": 500.0}])]))
	var a: int = g.scn.slots[2]
	var r: int = g.scn.slots[3]
	_run(g, 1)
	if g.met.has(a) or g.stock.gold > 400:
		errs.append("meet: met from the start")
	Scenario.effect(g, {"kind": "meet", "player": 1, "other": 2})
	Scenario.effect(g, {"kind": "meet", "player": 2, "other": 3})
	_run(g, 1)
	if not g.met.has(a) or not g.has_met(a, r) or g.stock.gold < 500 or g.stock.wood < 500:
		errs.append("meet: met %s, the computers %s, stock %s" % [g.met, g.has_met(a, r), g.stock])


func _locks(errs: Array) -> void:
	var g := Scenario.start(_sc())
	var a: int = g.scn.slots[2]
	var r: int = g.scn.slots[3]
	g.met[a] = true
	g.met[r] = true
	Scenario.effect(g, {"kind": "ally", "player": 2, "other": 1})
	Scenario.effect(g, {"kind": "lock", "player": 1, "other": 2, "what": "ally_end", "type": "prohibit"})
	g.do("dx_act", ["ally", a])
	if not g.allied(1, a):
		errs.append("lock: the alliance was ended all the same")
	g.allies[0].erase("scripted")
	g.add_mod(a, 1, "x", -900, 999.0)
	_run(g, 3)
	if not g.allied(1, a):
		errs.append("lock: it fell apart over a low opinion")
	if Scenario.lock_why(g, 1, a, "gift") != "" or Scenario.lock_why(g, 1, r, "ally_end") != "":
		errs.append("lock: it holds more than it should")
	Scenario.effect(g, {"kind": "lock", "player": 1, "other": 2, "what": "ally_end", "type": "allow"})
	g.do("dx_act", ["ally", a])
	if g.allied(1, a):
		errs.append("lock: still held after Allow")
	# everything, toward everyone
	Scenario.effect(g, {"kind": "lock", "player": 1, "other": 0, "what": "all", "type": "prohibit"})
	g.stock.gold = 900.0
	g.stock.wood = 900.0
	g.truces.clear()
	for act in ["gift", "spy", "proclaim", "declare", "ask", "grant", "trade", "ally", "flirt", "share"]:
		g.do("dx_act", [act, r])
	if g.stock.gold != 900.0 or g.at_war(1, r) or g.enemy_of(1) != 0 or not g.dipl_state().spies.is_empty():
		errs.append("lock: everything prohibited, yet gold %s, war %s, enemy %d" % [g.stock.gold, g.at_war(1, r), g.enemy_of(1)])
	Scenario.effect(g, {"kind": "declare_war", "player": 3, "other": 1})   # (triggers still may)
	var w = g.war_between(1, r)
	g.do("make_peace", [w, 1, {"kind": "white"}])
	if w == null or not g.at_war(1, r):
		errs.append("lock: war %s, peace made %s" % [w != null, not g.at_war(1, r)])
	Scenario.effect(g, {"kind": "lock", "player": 1, "other": 0, "what": "all", "type": "allow"})
	g.do("make_peace", [w, 1, {"kind": "white"}])
	if g.at_war(1, r):
		errs.append("lock: no peace after Allow")


func _behavior(errs: Array) -> void:
	var sc := _sc([_t("b", [{"kind": "time", "cmp": "at_least", "n": 1.0}], [{"kind": "behavior", "player": 2, "what": "b2"}])])
	sc.behaviors = [Scenario.behavior({"id": "b1", "name": "Quiet", "dormant": true, "stances": {1: "enemy"}, "guard": land[3]}),
		Scenario.behavior({"id": "b2", "name": "Friend", "ai": "difficult", "stances": {1: "always", 0: "neutral"}, "help": [1], "demand": "gold", "attacks": {3: {"type": "period", "n": 50.0}}})]
	sc.computers[0].behavior = "b1"
	sc = _filed(sc)
	if not Scenario.check(sc).is_empty():
		errs.append("behavior: %s" % [Scenario.check(sc)])
	var g := Scenario.start(sc)
	var a: int = g.scn.slots[2]
	var r: int = g.scn.slots[3]
	if not Scenario.asleep(g, a) or Scenario.stance(g, a, 1) != "enemy" or g.nations[a].orders.guard != land[3]:
		errs.append("behavior: it doesn't start with it: %s" % [g.nations[a].orders])
	_run(g, 2)
	var O: Dictionary = g.nations[a].orders
	if Scenario.asleep(g, a) or O.has("guard") or Scenario.stance(g, a, 1) != "always" or Scenario.stance(g, a, r) != "neutral" or g.nations[a].diff != "difficult" or O.demand != "gold" or not O.help.has(1) or O.attack[r].n != 50.0:
		errs.append("behavior: the trigger's didn't replace it: %s" % [O])
	if g.enemy_of(a) != 0:
		errs.append("behavior: still the old one's enemy")


## Behaviors played out: twenty minutes each, the same nation.
func _plays(errs: Array) -> void:
	var play := func(b: Dictionary, minutes := 20) -> Game:
		var sc := _sc()
		b.id = "b1"
		sc.behaviors = [Scenario.behavior(b)]
		sc.computers[0].behavior = "b1"
		var g := Scenario.start(Scenario.normalize(sc))
		_run(g, minutes * 60)
		return g
	var out := {}
	for k in [["none", {"prio": {"expand": "none", "army": "none", "research": "none"}}], ["usual", {}],
			["high", {"prio": {"expand": "high"}}], ["max", {"max": 3}]]:
		var g: Game = play.call(k[1])
		var a: int = g.scn.slots[2]
		var N: Dictionary = g.nations[a]
		out[k[0]] = {"provs": g.provs_of(a).size(), "soldiers": g.soldier_count(a), "techs": N.tech.gov.done.size() + N.tech.mil.done.size() + N.tech.mag.done.size()}
	print("    behaviors after 20 minutes: %s" % [out])
	if out.none.provs != 1 or out.none.techs > 0 or out.none.soldiers > 0:
		errs.append("plays: None at all still does things: %s" % [out.none])
	if out.high.provs < out.usual.provs or out.usual.provs <= 1 or out.max.provs != 3:
		errs.append("plays: expansion: %s" % [out])
	# an army that comes first: soldiers against provinces, after half an hour
	var ratio := []
	for k in ["normal", "high"]:
		var g3: Game = play.call({"prio": {"army": k}, "attacks": {0: {"type": "never"}}}, 30)
		var o3: int = g3.scn.slots[2]
		ratio.append(float(g3.soldier_count(o3)) / g3.provs_of(o3).size())
	print("    soldiers per province after 30 minutes, Normal and High: %s" % [ratio])
	if ratio[1] <= ratio[0]:
		errs.append("plays: a high army is no larger: %s" % [ratio])
	# land wanted and refused: the first provinces it takes
	var g0 := Scenario.start(_sc())
	var cap: int = g0.capital_of(g0.scn.slots[2])
	var near: Array = g0.all_nbr[cap].filter(func(q): return g0.nation_of(q) == 0 and not g0.G.provs[q].get("lake", false))
	var no: Array = near.slice(0, near.size() / 2)
	var yes: Array = [near.back()]
	var g: Game = play.call({"want": yes, "avoid": no}, 8)
	var got: Array = g.provs_of(g.scn.slots[2])
	if no.any(func(p): return got.has(p)) or not got.has(yes[0]):
		errs.append("plays: it wants %s and refuses %s, and took %s" % [yes, no, got])
	# the war threshold: an Easy nation goes to war once it is strong enough, and not before
	var sc := _sc()
	sc.computers[1].behavior = "b1"
	sc.behaviors = [Scenario.behavior({"id": "b1", "war_at": 150})]
	g = Scenario.start(Scenario.normalize(sc))
	var r: int = g.scn.slots[3]
	var a: int = g.scn.slots[2]
	Scenario.effect(g, {"kind": "state", "player": 2, "type": "dormant"})
	var border := _free(g, g.capital_of(r))
	g.buildings[border] = {"stage": 0, "born": -10, "owner": a}
	Scenario.place_troops(g, a, g.capital_of(a), {"d-sword": 20})
	_run(g, 40)
	var early := g.at_war(r, a)
	Scenario.place_troops(g, r, g.capital_of(r), {"d-sword": 50})
	for i in 9:   # (it first thinks of war after some 100 seconds; they are paid and fed meanwhile)
		for k in ["gold", "wood", "food"]:
			g.nations[r].stock[k] = 900.0
		_run(g, 10)
	if early or not g.at_war(r, a):
		errs.append("plays: war threshold: at war early %s, then %s (%s)" % [early, g.at_war(r, a), g.declare_why(r, a)])
	# defending only: its army never sets foot in the enemy's land
	Scenario._give_order(g, g.nations[r], {"kind": "guard", "prov": -1})
	g.nations[r].orders.ai.posture = "defend"
	var out_there := false
	for i in 24:
		_run(g, 5)
		out_there = out_there or g.units.any(func(u): return u.kind == "army" and u.owner == r and g.nation_of(u.prov) == a and not u.moving)
	if out_there:
		errs.append("plays: it defends only, and marched into the enemy's land")


## A computer at war counts a capital's garrison: a lone soldier isn't sent into it or through it, a big army is.
func _garrisons(errs: Array) -> void:
	for n in [1, 200]:
		var g := Scenario.start(_sc())
		var a: int = g.scn.slots[2]
		var b: int = g.scn.slots[3]
		g.units = g.units.filter(func(u): return u.kind != "army")
		g.declare_war(a, b, true)
		var cap: int = g.capital_of(b)
		g.gar_sync(cap)
		var gd := g.garrison_design(b)
		if GameData.c("ARMORS")[gd.armor].get("quest") != null or (gd.shield != null and GameData.c("SHIELD_DEFS")[gd.shield].get("quest") != null):
			errs.append("garrisons: quest gear nobody earned: %s" % gd)
		if Ai.gar_strength(g, cap, [b]) <= 0.0 or Ai.gar_strength(g, cap, []) != 0.0:
			errs.append("garrisons: strength %s" % Ai.gar_strength(g, cap, [b]))
		var from := -1
		for q in g.open_nbr[cap]:
			from = q.q
		if from < 0:
			errs.append("garrisons: no way into the capital")
			return
		Scenario.place_troops(g, a, from, {"d-sword": n})
		var N: Dictionary = g.nations[a]
		var u: Dictionary = Ai.armies(g, N)[0]
		var goal := Ai.war_goal0(g, N, u, [b], "moderate")
		var shy: bool = Ai.danger_for(g, N, g.raw_strength([u])).has(cap)
		if (goal == cap) != (n > 1) or shy != (n == 1):
			errs.append("garrisons: %d soldiers next to a held capital: goal %d (capital %d), avoided %s" % [n, goal, cap, shy])


func _format(errs: Array) -> void:
	for bad in [[{"kind": "behavior", "player": 2, "what": "zip"}, "no such AI behavior"], [{"kind": "give_prov", "player": 1, "prov": land[land.size() / 2]}, "capital"],
			[{"kind": "lock", "player": 1, "other": 1, "what": "all", "type": "prohibit"}, "other player"], [{"kind": "explore", "player": 1, "prov": -1}, "no province picked"]]:
		var why := Scenario.check(_sc([_t("b", [{"kind": "time", "n": 1.0}], [bad[0]])]))
		if not why.any(func(x): return x.contains(bad[1])):
			errs.append("check: %s passes: %s" % [bad[0], why])
	var sc := _sc([_t("b", [{"kind": "time", "n": 1.0}], [])])
	sc.preset.reserved = {2: 1, 7: 2}
	sc.behaviors = [Scenario.behavior({"id": "b1", "want": [2, 7], "avoid": [9], "guard": 5})]
	MapEdit.remap_provs(sc, func(p): return -1 if p == 2 else p - 1 if p > 2 else p)
	if sc.preset.reserved != {6: 2} or sc.behaviors[0].want != [6] or sc.behaviors[0].avoid != [8] or sc.behaviors[0].guard != 4:
		errs.append("format: provinces renumbered: %s, %s" % [sc.preset.reserved, sc.behaviors[0]])


func _hud(errs: Array) -> void:
	var tree: SceneTree = Engine.get_main_loop()
	var main: Node = load("res://scenes/main.tscn").instantiate()
	tree.root.add_child(main)
	await tree.process_frame
	DirAccess.make_dir_recursive_absolute(BASE)
	for kind in ["campaign", "challenge"]:
		var sc := _sc()
		sc.kind = kind
		sc.quests = [{"id": "q1", "kind": "main", "title": "Hold the line", "text": "Do it.", "status": "active"}]
		Scenario.write(BASE + "%s.json" % kind, sc)
		main.play_scenario(ProjectSettings.globalize_path(BASE + "%s.json" % kind))
		await tree.process_frame
		await tree.process_frame
		var sh = main.find_children("*", "ScenarioHud", true, false)[0]
		if sh.box.visible != (kind == "challenge"):
			errs.append("hud: a %s's quests on the screen: %s" % [kind, sh.box.visible])
		Scenario.effect(main.game, {"kind": "notify", "speaker": "captain_anders", "title": "T", "text": "Hello there."})
		await tree.process_frame
		main.hud.dialog.finish_typing()
		if not main.hud.dialog.visible or main.hud.dialog.text.get_parsed_text().contains("Hold the line"):
			errs.append("hud: the message shows the quests: %s" % main.hud.dialog.text.get_parsed_text())
		main.hud.dialog.pick("ok")
	main.queue_free()
	await tree.process_frame


func _editor(errs: Array) -> void:
	var tree: SceneTree = Engine.get_main_loop()
	var ed: Node = load("res://scenes/editor.tscn").instantiate()
	ed.save_dir = BASE + "ed/"
	ed.play_scene = ""
	tree.root.add_child(ed)
	var eff := []
	for i in 30:
		eff.append({"kind": "wait", "n": float(i)})
	ed.sc = _sc([_t("t1", [{"kind": "time", "cmp": "at_least", "n": 1.0}, {"kind": "holds", "player": 1, "prov": 3}], eff), _t("t2", [], [])])
	ed._refresh(true)
	ed._open_triggers(0)
	for i in 6:
		await tree.process_frame
	var scr := func(): return ed.trig_tabs.get_current_tab_control().find_children("*", "ScrollContainer", true, false).filter(func(s): return str(s.get_meta("key", "")).ends_with(":effects"))[0]
	var s: ScrollContainer = scr.call()
	s.scroll_vertical = 900
	await tree.process_frame
	var at: int = s.scroll_vertical
	if at < 500:
		errs.append("editor: the test's trigger is too short to scroll (%d)" % at)
	ed._change(func(): ed.sc.triggers[0].effects[20].n = 77.0, false)
	for i in 8:
		await tree.process_frame
	var s2: ScrollContainer = scr.call()
	if s2 == s or abs(s2.scroll_vertical - at) > 2 or ed.trig_win.get_child_count() != 1 or ed.trig_tabs.get_parent().modulate.a < 1.0:
		errs.append("editor: scrolled to %d, and %d after a change (%d pages)" % [at, s2.scroll_vertical, ed.trig_win.get_child_count()])
	# Arrange: a line each, moved by the same calls a drag makes
	ed.trig_compact = true
	ed._fill_trig_win()
	for i in 6:
		await tree.process_frame
	var rows: Array = ed.trig_win.find_children("*", "PanelContainer", true, false).filter(func(r): return r.has_meta("step") and r.get_meta("step")[1] == "effects")
	if rows.size() != 30:
		errs.append("arrange: %d lines for 30 effects" % rows.size())
	ed._move_step(0, "effects", 5, 2)
	if ed.sc.triggers[0].effects.slice(0, 7).map(func(e): return e.n) != [0.0, 1.0, 5.0, 2.0, 3.0, 4.0, 6.0]:
		errs.append("arrange: moved up: %s" % [ed.sc.triggers[0].effects.slice(0, 7).map(func(e): return e.n)])
	ed._move_step(0, "effects", 0, 30)
	if ed.sc.triggers[0].effects.back().n != 0.0 or ed.sc.triggers[0].effects.size() != 30:
		errs.append("arrange: moved to the end: %s" % [ed.sc.triggers[0].effects.back()])
	ed._move_step(0, "causes", 1, 0)
	if ed.sc.triggers[0].causes[0].kind != "holds":
		errs.append("arrange: the causes")
	for k in Scenario.CAUSES:
		if ed._step_words(ed._new_step(k, true), true) == "":
			errs.append("arrange: no words for %s" % k)
	for k in Scenario.EFFECTS:
		if ed._step_words(ed._new_step(k, false), false) == "":
			errs.append("arrange: no words for %s" % k)
	ed.trig_compact = false
	ed._close_triggers()
	# the AI tab, its land and the reserved plots
	ed._change(func(): ed._new_behavior({}), false)
	ed.beh_open = 0
	ed.sc.behaviors[0].attacks[1] = {"type": "with", "n": 60.0, "third": 3}
	ed._fill_tabs()
	ed.beh_pick = {"i": 0, "key": "want"}
	ed._set_tool("behland")
	ed._use_tool(land[4], Vector2.ZERO)
	ed.beh_pick = {"i": 0, "key": "avoid"}
	ed._use_tool(land[4], Vector2.ZERO)
	ed._use_tool(land[5], Vector2.ZERO)
	if ed.sc.behaviors[0].want != [] or ed.sc.behaviors[0].avoid != [land[4], land[5]]:
		errs.append("ai tab: wants %s, refuses %s" % [ed.sc.behaviors[0].want, ed.sc.behaviors[0].avoid])
	ed._set_tool("reserve")
	for i in 8:
		ed._use_tool(land[0], Vector2.ZERO)
	if ed.sc.preset.reserved != {land[0]: 6}:
		errs.append("reserve: %s" % [ed.sc.preset.reserved])
	ed._remove_computer(0)
	if ed.sc.behaviors[0].attacks[1].third != 2:
		errs.append("ai tab: a nation taken out isn't in its attacks: %s" % [ed.sc.behaviors[0].attacks])
	await tree.process_frame
	await tree.process_frame
	ed.queue_free()
