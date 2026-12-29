class_name TestV04711
extends RefCounted
## 0.47.11: the rally point (peace only, own land only), no school prompt or buildings a scenario shut away, colored
## choices, the Armory in the Codex, long pop-up titles, the speaker's portrait always one size.


func run() -> Array:
	var errs := []
	_rally(errs)
	_shut(errs)
	_developed(errs)
	await _dialog(errs)
	return errs


func _rally(errs: Array) -> void:
	var sc := TestV04710._sc()
	var g := Scenario.start(sc)
	var o: int = g.scn.slots[2]
	var N: Dictionary = g.nations[o]
	var cap: int = g.capital_of(o)
	Scenario._give_order(g, N, {"kind": "guard", "prov": cap})
	if Scenario.army_calls(g, N).guard != cap:
		errs.append("rally: not kept at peace")
	g.declare_war(o, Game.HOST, true)
	if Scenario.army_calls(g, N).guard != -1:
		errs.append("rally: kept at war")
	var h := Scenario.start(sc)
	Scenario._give_order(h, h.nations[o], {"kind": "guard", "prov": h.capital})
	if Scenario.army_calls(h, h.nations[o]).guard != -1:
		errs.append("rally: in land it doesn't hold")


func _shut(errs: Array) -> void:
	for shut in [true, false]:
		var sc := TestV04710._sc()
		sc.player.leaders = ["captain_martin"]   # (some leaders start with a Forge)
		if shut:
			sc.preset.banned = {1: ["school-life", "school-death", "school-arcane", "forge", "magetower"]}
		var g := Scenario.start(sc)
		if g.school_open() == shut or g.build_offered("forge") == shut or g.build_offered("magetower") == shut or not g.build_offered("farm"):
			errs.append("shut %s: school %s, forge %s" % [shut, g.school_open(), g.build_offered("forge")])
		g.add_start_extra(g.capital, "magetower")
		g.tech_payday()
		if g.school_popup == shut:
			errs.append("shut %s: the school prompt %s" % [shut, g.school_popup])
		g.add_start_tech("forge", Game.HOST)
		if not g.build_offered("forge"):
			errs.append("a Forge a trigger gave isn't offered")
	var g2 := Scenario.start(TestV04710._sc())
	if not CodexWindow.build(g2, null).any(func(e): return e.name == "Armory" and e.tex != null):
		errs.append("codex: no Armory")


## 0.47.12: the cause "developed": only once the last level is done, and only while the player holds the province.
func _developed(errs: Array) -> void:
	var sc := TestV04710._sc()
	var full := {"kind": "developed", "player": 1, "prov": int(sc.player.start), "cmp": "at_least", "n": 3.0}
	sc.triggers = [{"id": "a", "name": "", "repeat": false, "mode": "and", "causes": [full], "effects": [{"kind": "victory"}]}]
	sc = Scenario.normalize(sc)
	if not Scenario.check(sc).filter(func(x): return str(x).contains("province") or str(x).contains("cause")).is_empty():
		errs.append("developed: check %s" % [Scenario.check(sc)])
	var g := Scenario.start(sc)
	for lv in 3:
		if Scenario.cause(g, full):
			errs.append("developed: true at level %d" % lv)
		for k in g.stock:
			g.stock[k] = 5000
		if not g.start_develop(g.capital):
			errs.append("developed: level %d didn't start: %s" % [lv + 1, g.dev_why(g.capital)])
		for i in 200:
			g.step_develop(1.0)
	if not Scenario.cause(g, full):
		errs.append("developed: not true at level %s" % [g.dev_rec(g.capital)])
	if Scenario.cause(g, {"kind": "developed", "player": 2, "prov": g.capital, "cmp": "at_least", "n": 3.0}):
		errs.append("developed: true for another nation")


func _dialog(errs: Array) -> void:
	var tree: SceneTree = Engine.get_main_loop()
	var d := DialogBox.new()
	tree.root.add_child(d)
	await tree.process_frame
	d.ask("Quest Complete: Rebuilding the Library: Lord Callum's Lawbook", "Short.", [{"id": "ok", "label": "Splendid"}], func(_i): pass)
	for i in 3:
		await tree.process_frame
	if d.win.panel.size.x > 700 or d.win.title.get_line_count() < 2:
		errs.append("dialog: %s wide, %d title lines" % [d.win.panel.size, d.win.title.get_line_count()])
	var sizes := []
	for words in ["Hi.", "A long tale. ".repeat(60)]:
		var tex := PlaceholderTexture2D.new()
		tex.set_meta("leader", true)
		d.ask("T", words, [{"id": "1", "label": "A", "must": true, "color": Scenario.btn_color("red")}], func(_i): pass, [tex], {"name": "N", "words": words})
		for i in 3:
			await tree.process_frame
		sizes.append([d.side.size, d.win.panel.size.x])
	if sizes[0] != sizes[1] or sizes[0][0] != Vector2(240, 240):
		errs.append("dialog: portraits %s" % [sizes])
	d.queue_free()
	var ev := []
	var g := Scenario.start(TestV04710._sc())
	g.on_scn = func(e): ev.append(e)
	Scenario.effect(g, {"kind": "ask", "what": "c", "a": "Yes", "b": "No", "b_color": "red"})
	if ev.is_empty() or ev[0].colors != ["", "#a8322b"]:
		errs.append("choice colors: %s" % [ev])
