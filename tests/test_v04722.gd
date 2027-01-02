extends RefCounted
## 0.47.22: garrisons under siege, relics taken in a war (demand, raid, cause), the quiet Dark Map, a briefing's opening.

const V19 := preload("res://tests/test_v04719.gd")


func run() -> Array:
	var errs := []
	var w: Array = V19.new()._world(["difficult", "moderate"])
	var g: Game = w[0]
	var L: Array = w[1]
	g.units = g.units.filter(func(u): return u.kind != "army")
	var cap: int = g.capital_of(Game.HOST)
	# a garrison gains nobody while an enemy army stands there
	g.gar_sync(cap)
	g.buildings[cap].gar = 0
	g.new_war(L[0], Game.HOST, null)
	var a: Dictionary = V19.new()._army(g, L[0], 20)
	a.prov = cap
	for i in Game.GAR_EVERY + 2:
		g.gar_payday()
	if int(g.buildings[cap].gar) != 0 or g.gar_refill(cap) != [0.0, 0.0]:
		errs.append("a besieged garrison grew to %d" % g.buildings[cap].gar)
	a.prov = g.capital_of(L[0])
	for i in Game.GAR_EVERY + 2:
		g.gar_payday()
	if int(g.buildings[cap].gar) < 1:
		errs.append("the garrison doesn't refill after the siege")
	# at 100 warscore it takes relics, a map piece always among them, and the cause sees it
	g.quests_on = true
	g.extras[cap] = [{"type": "reliquary", "slot": 0, "born": -10.0, "items": ["star", "star", "star", "star", "star", "star", "star", "lmap"]}]
	g.nations[L[0]].orders = {"demand": "relics"}
	var W = g.war_between(L[0], Game.HOST)
	g.add_score(W, L[0], 200)
	W.demandAt = 0.0
	g.scn_run.events = []
	g.check_ai_demands(g.t + 1)
	if Quests.items_of(g, Game.HOST).has("lmap") or g.at_war(L[0], Game.HOST) or not g.owned(cap):
		errs.append("the raid left %s, at war %s" % [Quests.items_of(g, Game.HOST), g.at_war(L[0], Game.HOST)])
	g.scn_run.now = g.scn_run.events
	for c in [["lmap", 0, true], ["", 2, true], ["lmap", 3, false], ["trmap", 0, false]]:
		if Scenario.cause(g, {"kind": "raided", "player": 1, "other": c[1], "what": c[0]}) != c[2]:
			errs.append("the cause raided %s by %d isn't %s (%s)" % [c[0], c[1], c[2], g.scn_run.now])
	# the briefing opens with its picture, then the name, then itself
	var root := (Engine.get_main_loop() as SceneTree).root
	var br := Briefing.new({"id": "x", "title": "A Level", "lines": []}, {}, null, false)
	root.add_child(br)
	var seen := []
	for dt in [1.9, 0.2, 1.0]:
		br._process(dt)
		seen.append([br.opening, br.title_l.visible, br.talk.is_visible_in_tree()])
	br.skip_ahead()
	br._process(0.01)
	br._process(0.6)
	if seen != [["picture", false, false], ["name", true, false], ["name", true, false]] or br.opening != "" or not br.talk.is_visible_in_tree() or not br.talk.get_parsed_text().contains("End of Briefing") or br.title_l.scale != Vector2.ONE:
		errs.append("the briefing's opening: %s, then %s" % [seen, br.opening])
	br.free()
	return errs
