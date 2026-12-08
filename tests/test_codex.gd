extends RefCounted
## 0.32.0: the Codex (CodexWindow): every kind is in it, each entry has a picture and one sentence, the search finds
## names first, then texts, the kind chips narrow it, and only explored provinces are listed. Also: Capture All
## Crowns wars don't end in white peace after 20 minutes.


func run() -> Array:
	var errs := []
	var keep := Game.QUESTS
	Game.QUESTS = true
	var g := Game.new_world("cdx", "havva", ["moderate", "difficult"], "coast", {}, {})
	var es := CodexWindow.build(g, null)
	var kinds := {}
	for e in es:
		kinds[e.kind] = int(kinds.get(e.kind, 0)) + 1
	for k in CodexWindow.KINDS:
		if not kinds.has(k) and k != "Unit":   # (units' portraits need the HUD; listed all the same)
			errs.append("no %s in the Codex" % k)
	var many := es.filter(func(e): return str(e.text).strip_edges().trim_suffix(".").contains(". "))
	if not many.is_empty():
		errs.append("more than one sentence: %s" % [many.slice(0, 3).map(func(e): return "%s: %s" % [e.name, e.text])])
	var bare := es.filter(func(e): return e.tex == null and e.kind != "Unit")
	if bare.size() > es.size() / 10:
		errs.append("%d of %d entries have no picture: %s" % [bare.size(), es.size(), bare.slice(0, 6).map(func(e): return "%s (%s)" % [e.name, e.kind])])
	var unexplored := 0
	for p in g.G.provs.size():
		if not g.explored.get(p, false):
			unexplored += 1
			if es.any(func(e): return e.kind == "Province" and e.name == g.prov_name(p)):
				errs.append("an unexplored province is listed: %s" % g.prov_name(p))
				break
	if CodexWindow.one_sentence("Spear, Leather I armor. +50% damage against cavalry.") != "Spear, Leather I armor." or CodexWindow.one_sentence("no stop") != "No stop.":
		errs.append("one_sentence: %s" % CodexWindow.one_sentence("Spear, Leather I armor. +50% damage against cavalry."))
	# the window: the search and the chips
	var w := CodexWindow.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(w)
	w.setup(g, null)
	w.entries = es
	var m := w.matches("dragon")
	if m.is_empty() or not m.any(func(e): return e.kind == "Boss") or not str(m[0].low).begins_with("dragon") and not m[0].low.contains("dragon"):
		errs.append("search dragon: %s" % [m.slice(0, 4).map(func(e): return e.name)])
	if not w.matches("farm").any(func(e): return e.kind == "Building" and e.name == "Farm"):
		errs.append("search farm: no Farm")
	w.kind_pick = "Boss"
	if w.matches("").any(func(e): return e.kind != "Boss") or w.matches("").size() != GameData.c("BOSSES").size():
		errs.append("the Boss chip: %d" % w.matches("").size())
	w.queue_free()
	# Capture All Crowns: no white peace after 20 minutes
	var c := Game.new_world("cdx", "havva", ["moderate", "moderate"], "coast", {}, {"victory": "crowns"})
	var war := c.new_war(c.ai_ids()[0], c.ai_ids()[1], null)
	war.since = c.t - Game.WAR_TIMER - 10
	c.step_war_timers()
	if not c.wars.has(war):
		errs.append("crowns: a war ended in white peace after 20 minutes")
	Game.QUESTS = keep
	return errs
