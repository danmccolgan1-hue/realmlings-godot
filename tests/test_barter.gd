extends RefCounted
## 0.30.0: the Barter screen (BarterWindow, from Diplomacy): Offer and Request sides with each player's relics as
## cards (twelve each), gold / wood / food, why an offer can't go yet, Send Offer sending the order (the other player
## gets the request with the picked relics), Exit; and the incoming offer's relics shown as icons.

const HUMANS := {0: {"nation": {"name": "Bog Kings"}, "race": "swamp"}, 1: {"nation": {"name": "Leafholt"}, "race": "wood"}}


func run() -> Array:
	var errs := []
	var keep := Game.QUESTS
	Game.QUESTS = true
	var g := Game.new_world("ember", "cormac", ["human", "moderate"], "center", {}, {}, {"name": "Hosts"}, "realm", [], HUMANS.duplicate(true))
	g.paused = false
	var H: int = Game.HOST
	var S: int = g.seat_ids()[1]
	g.seats[H].met[S] = true
	g.seats[S].met[H] = true
	g.seats[H].stock = {"gold": 1000, "wood": 500, "food": 500}
	for o in [H, S]:
		g.in_seat(o, func():
			if Quests.reliquaries(g, o).is_empty():
				Scenario.place_building(g, o, g.capital_of(o), Quests.RELIQUARY))
	for id in ["cutlass", "coin"]:
		Quests.deposit(g, H, id)
	g.in_seat(S, func(): Quests.deposit(g, S, "signet"))
	var w := BarterWindow.new()
	var root: Window = (Engine.get_main_loop() as SceneTree).root
	root.add_child(w)
	Game.LOCAL = H
	w.setup(g, null)
	w.open(S)
	var cards := _cards(w)
	if cards.size() != 24 or cards.filter(func(b): return not b.disabled).size() != 3:
		errs.append("cards: %d, %d with relics" % [cards.size(), cards.filter(func(b): return not b.disabled).size()])
	if not _texts(w.win.body).has("Offer") or not _texts(w.win.body).has("Request"):
		errs.append("no Offer / Request indicators")
	if not w.send_btn.disabled or not w.why_label.text.contains("Offer or ask"):
		errs.append("an empty deal can be sent (%s)" % w.why_label.text)
	# pick my coin (card 2) and their signet (card 1 on the right: the 13th), ask 50 wood, give 100 gold
	_cards(w)[1].pressed.emit()
	_cards(w)[12].pressed.emit()
	w.draft.give.gold = 100
	w.draft.want.wood = 50
	w._update_why()
	var x := w._extra()
	if x.gi != ["coin"] or x.wi != ["signet"] or w.send_btn.disabled:
		errs.append("the deal %s, send %s (%s)" % [x, not w.send_btn.disabled, w.why_label.text])
	w.draft.give.gold = 5000
	w._update_why()
	if not w.send_btn.disabled or not w.why_label.text.contains("don"):
		errs.append("an offer you can't pay can be sent (%s)" % w.why_label.text)
	w.draft.give.gold = 100
	w._send()
	var req = g.in_seat(S, func(): return g.dipl_state().reqs.filter(func(r): return r.kind == "barter"))
	if w.visible or req.is_empty() or req[0].data.x.gi != ["coin"] or req[0].data.give.gold != 100 or req[0].data.want.wood != 50:
		errs.append("send: visible %s, request %s" % [w.visible, req])
	else:
		var rb := RequestBox.new()
		rb.game = g
		var tx: String = rb._barter_text(req[0])
		if not tx.contains("item_coin.png") or not tx.contains("item_signet.png") or not tx.contains("res_gold.png"):
			errs.append("the incoming offer's icons: %s" % tx)
		rb.free()
	w.queue_free()
	Game.QUESTS = keep
	return errs


func _cards(w: BarterWindow) -> Array:
	var out := []
	_walk(w.win.body, func(n): if n is Button and n.custom_minimum_size == Vector2(BarterWindow.CELL, BarterWindow.CELL): out.append(n))
	return out


func _texts(n: Node) -> Array:
	var out := []
	_walk(n, func(c): if c is Label: out.append(c.text))
	return out


func _walk(n: Node, f: Callable) -> void:
	for c in n.get_children():
		if c.is_queued_for_deletion():
			continue
		f.call(c)
		_walk(c, f)
