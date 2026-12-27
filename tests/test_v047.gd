extends RefCounted
## 0.47.3: what a beaten gang carried drops in a chest that only a scouting unit picks up (a Reliquary with room takes
## it at once); relics moved about in a Reliquary, and sent from one Reliquary to another (10 s, then 60 s).


func run() -> Array:
	var errs := []
	var keep := Game.QUESTS
	Game.QUESTS = true
	_drops(errs)
	_slots(errs)
	_card(errs)
	_tips(errs)
	for rc in Scenario.RACES:   # 0.47.5: each race's victory theme
		if not Sound.SFX_FILES.has("victory_" + rc) or not ResourceLoader.exists("res://assets/audio/sfx/victory_%s.mp3" % rc):
			errs.append("no victory theme for %s" % rc)
	Game.QUESTS = keep
	return errs


func _game() -> Array:
	var sc := Scenario.make("t-47", "bmap", 40)
	sc.player.start = 5
	var far := -1
	for p in range(sc.map.provinces.size() - 1, 0, -1):
		if not sc.map.provinces[p].get("lake", false) and p != 5:
			far = p
			break
	for k in ["bandit_waves", "monsters", "boss", "ruins"]:   # (nothing else about to kill the Wayfinder)
		sc.switches[k] = false
	sc.preset.gangs = [{"prov": far, "troops": {"d-sword": 1}, "drop": "bmap"}]
	var g := Scenario.start(Scenario.normalize(sc), "cormac")
	g.started = true
	g.paused = false
	return [g, far]


func _drops(errs: Array) -> void:
	# a real battle, no Reliquary: a chest, the quest not started, and no Reliquary built later pulls it in
	var x := _game()
	var g: Game = x[0]
	var far: int = x[1]
	var gang = g.units.filter(func(u): return str(u.get("drop", "")) == "bmap")[0]
	var army = g.in_seat(Game.HOST, func(): return g.new_army(far, {"d-sword": 30}))
	var n := 0
	while g.units.any(func(u): return is_same(u, gang)) and n < 20 * 300:
		g.step_fixed()
		n += 1
	if g.units.any(func(u): return is_same(u, gang)):
		errs.append("drop: the battle never ended")
		return
	if g.chests.get(far, []) != ["bmap"] or not Quests.bag_of(army).is_empty() or Quests.carried(g, Game.HOST, "bmap") > 0:
		errs.append("drop: chests %s, army bag %s" % [g.chests, Quests.bag_of(army)])
	if Quests.log_of(g, Game.HOST).has("banditmap"):
		errs.append("drop: the quest started before anyone picked the piece up")
	Scenario.place_building(g, Game.HOST, 5, Quests.RELIQUARY)
	for i in 20 * 25:
		g.step_fixed()
	if g.chests.get(far, []) != ["bmap"] or Quests.count(g, Game.HOST, "bmap") > 0:
		errs.append("drop: the chest emptied itself into a new Reliquary")
	# a Wayfinder sent there takes it
	var w = null
	Scenario.place_worker(g, Game.HOST, far, "wayfinder")
	w = g.units[-1]
	for i in 40:
		g.step_fixed()
	if g.chests.has(far) or Quests.count(g, Game.HOST, "bmap") != 1 or not Quests.log_of(g, Game.HOST).has("banditmap"):
		errs.append("drop: the Wayfinder (%s) didn't pick the piece up from where he stands in the province (%s)" % [w.name, g.chests])
	# with a Reliquary with room: straight in
	var y := _game()
	var h: Game = y[0]
	Scenario.place_building(h, Game.HOST, 5, Quests.RELIQUARY)
	var gang2 = h.units.filter(func(u): return str(u.get("drop", "")) == "bmap")[0]
	Quests.gang_dropped(h, gang2, {"start": {Game.HOST: 1}, "prov": y[1]})
	if Quests.count(h, Game.HOST, "bmap") != 1 or not h.chests.is_empty():
		errs.append("drop: with a Reliquary: %d in it, chests %s" % [Quests.count(h, Game.HOST, "bmap"), h.chests])
	# killed with no battle: still a chest
	var z := _game()
	var k: Game = z[0]
	var gang3 = k.units.filter(func(u): return str(u.get("drop", "")) == "bmap")[0]
	gang3.troops = {}
	k.remove_army(gang3)
	if k.chests.get(z[1], []) != ["bmap"]:
		errs.append("drop: a gang killed outside a battle left %s" % [k.chests])


func _two() -> Array:
	var g: Game = _game()[0]
	var q: int = g.open_nbr[5][0].q
	for p in [5, q]:
		Scenario.place_building(g, Game.HOST, p, Quests.RELIQUARY)
	var e = Quests.reliquary_at(g, 5)
	e.items = ["callum", "coin", "coin"]
	return [g, q, e]


func _slots(errs: Array) -> void:
	var x := _two()
	var g: Game = x[0]
	var q: int = x[1]
	var e: Dictionary = x[2]
	var E := ["callum", "coin", "coin", "", "", "", "", "", ""]
	if Quests.layout(e) != E:
		errs.append("slots at first: %s" % [Quests.layout(e)])
	g.do("move_relic", [5, 0, 7])   # to an empty slot, then a swap
	g.do("move_relic", [5, 1, 7])
	if Quests.layout(e) != ["", "callum", "coin", "", "", "", "", "coin", ""]:
		errs.append("slots after moving: %s" % [Quests.layout(e)])
	if g.do("move_relic", [5, 0, 3]) or g.do("move_relic", [5, 1, 9]) or g.do("move_relic", [q + 1, 0, 1]):
		errs.append("slots: an empty slot, a slot past the end or someone else's Reliquary was moved")
	Quests.take(g, Game.HOST, "coin", 1)
	Quests.deposit(g, Game.HOST, "signet")
	var L := Quests.layout(e)
	if L[1] != "callum" or L.count("coin") != 1 or L.count("signet") != 1 or L.count("") != 6:
		errs.append("slots after a relic went and one came: %s" % [L])
	# sending
	if Quests.send_targets(g, Game.HOST, 5) != [{"p": q, "free": 9}]:
		errs.append("send: targets %s" % [Quests.send_targets(g, Game.HOST, 5)])
	if not g.do("send_relic", [5, 1, q]):
		errs.append("send: refused (%s)" % Quests.send_why(g, Game.HOST, 5))
	if g.do("send_relic", [5, L.find("coin"), q]):
		errs.append("send: two at once")
	g.do("move_relic", [5, 1, 4])   # (moved while it is on its way)
	for i in 20 * 9:
		g.step_fixed()
	if Quests.items_in(Quests.reliquary_at(g, q)) != []:
		errs.append("send: arrived before 10 s")
	var back := Game.from_save(SaveCodec.from_text(SaveCodec.to_text(g.to_save())))   # (saved half way)
	for h in [g, back]:
		for i in 20 * 2:
			h.step_fixed()
		var e2 = Quests.reliquary_at(h, 5)
		if Quests.items_in(Quests.reliquary_at(h, q)) != ["callum"] or Quests.items_in(e2).has("callum") or Quests.layout(e2)[4] != "":
			errs.append("send: %s -> %s" % [e2, Quests.reliquary_at(h, q)])
		if h.do("send_relic", [5, Quests.layout(e2).find("coin"), q]) or Quests.send_wait(h, 5) < 55:
			errs.append("send: no wait after sending (%.1f)" % Quests.send_wait(h, 5))
	if Quests.send_why(g, Game.HOST, q) != "":
		errs.append("send: the other Reliquary has to wait too")
	for i in 20 * 60:
		g.step_fixed()
	Quests.reliquary_at(g, q).items = ["coin", "coin", "coin", "coin", "coin", "coin", "coin", "coin", "coin"]
	if not Quests.send_targets(g, Game.HOST, 5).is_empty() or g.do("send_relic", [5, Quests.layout(e).find("coin"), q]):
		errs.append("send: a full Reliquary is offered")
	# lost on the way: the target torn down
	Quests.reliquary_at(g, q).items = []
	var had := Quests.items_in(e).size()
	if not g.do("send_relic", [5, Quests.layout(e).find("coin"), q]):
		errs.append("send: refused after the minute (%s)" % Quests.send_why(g, Game.HOST, 5))
	g.extras[q] = []
	g.step_fixed()
	if not g.relic_sends.is_empty() or Quests.items_in(e).size() != had:
		errs.append("send: the target gone: %s, %d relics" % [g.relic_sends, Quests.items_in(e).size()])


func _card(errs: Array) -> void:
	var c := CommandCard.new()
	c.size = c.custom_minimum_size
	var got := []
	c.on_drop = func(a, b): got.append([a, b])
	c.on_alt = func(i): got.append(i)
	c.on_press = func(i): got.append("press %d" % i)
	var cells := []
	cells.resize(16)
	cells[0] = {"id": "slot", "slot": true, "label": "Relic", "why": null, "drag": true, "drop": true}
	cells[5] = {"id": "slot", "slot": true, "label": "", "why": null, "drop": true}
	cells[15] = {"id": "destroy", "label": "x", "why": null}
	c.set_cells(cells, [])
	for to in [5, 15, 0]:
		_mouse(c, 0, true, MOUSE_BUTTON_LEFT)
		var m := InputEventMouseMotion.new()
		m.position = c._cell_rect(to).get_center()
		m.button_mask = MOUSE_BUTTON_MASK_LEFT
		c._gui_input(m)
		_mouse(c, to, false, MOUSE_BUTTON_LEFT)
	_mouse(c, 0, true, MOUSE_BUTTON_RIGHT)
	_mouse(c, 5, true, MOUSE_BUTTON_RIGHT)
	if got != [[0, 5], "press 0", 0] or c.drag != -1:
		errs.append("card: %s, dragging %d" % [got, c.drag])
	c.free()


func _mouse(c: CommandCard, i: int, down: bool, b: int) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = b
	e.pressed = down
	e.position = c._cell_rect(i).get_center()
	c._gui_input(e)


## The bold part of a tooltip: the thing's name, never a cut-off piece of an explanation.
func _tips(errs: Array) -> void:
	for x in [["Mana: every Magic User regains 5 mana", "Mana"], ["Great Swords\nTwo hands, more damage.", "Great Swords"], ["Sunspire · Grassland fort · 3 of 5", "Sunspire"], ["Back", ""],
			["Close province menu", ""], ["Can enter unexplored land. Right-click: move.", ""], [UiKit.wrap("Pick which of their provinces to demand while the window steps aside for you", 48), ""],
			["Re-equip every cavalry soldier standing in your own provinces: you pay", ""]]:
		var got: String = x[0].substr(0, UiKit.tip_name(x[0]))
		if got != x[1]:
			errs.append("tooltip \"%s\": bold \"%s\", want \"%s\"" % [x[0], got, x[1]])
