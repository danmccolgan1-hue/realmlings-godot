class_name BarterWindow
extends Control
## 0.30.0: the Barter screen, opened from Diplomacy's Barter button for another player. Two mirrored sides: Offer on
## the left (your leader, the relics in your Reliquaries as cards, gold / wood / food), Request on the right (theirs).
## Press a card to put that relic in the deal (a check mark); type the amounts; Send Offer sends it
## (Game.offer_barter: the other player has 30 s to accept). Prisoners, when either side holds any, are under the
## cards. Views only: the offer is an order.

const CARDS := 12   # relic cards per side (two rows of six)
const CELL := 62
const SIDES := [["give", "Offer"], ["want", "Request"]]

var game: Game
var hud
var win: Dictionary
var o := 0            # the other player
var draft := {}       # {give: {gold, wood, food}, want: {...}, gi: [card], wi: [card], gp: [prisoner id], wp: [...]}
var key := ""
var why_label: Label
var send_btn: Button


func setup(g: Game, h) -> void:
	game = g
	hud = h
	key = ""
	if not win.is_empty():
		hide()
		return
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	win = UiKit.window("Barter", 920, func(): hide())
	var coins := TextureRect.new()   # 0.37.0: the Barter screen's coins
	coins.texture = Hud.icon("icons/common/res_gold.png")
	coins.custom_minimum_size = Vector2(40, 40)
	coins.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	coins.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	coins.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	Hud.pixel_rect(coins)
	win.title.get_parent().add_child(coins)
	win.title.get_parent().move_child(coins, 0)
	add_child(win.panel)
	hide()


## Open the screen for a deal with player p (a fresh deal for a new partner; the same one again keeps the draft).
func open(p: int) -> void:
	if p != o or draft.is_empty():
		o = p
		draft = {"give": {"gold": 0, "wood": 0, "food": 0}, "want": {"gold": 0, "wood": 0, "food": 0}, "gi": [], "wi": [], "gp": [], "wp": [], "gv": -1, "wv": -1}
	key = ""
	show()
	_refresh()
	UiKit.center(win.panel)


func _process(_dt: float) -> void:
	if not visible or game == null:
		return
	if not game.seats.has(o) or not game.alive_nation(o):
		hide()
		return
	var k := _state_key()
	if k != key:
		_refresh()
	_update_why()


func _state_key() -> String:
	return str([o, Quests.items_of(game, Game.LOCAL), Quests.items_of(game, o), Dungeons.prisoners_of(game, Game.LOCAL).map(func(x): return x.id),
		Dungeons.prisoners_of(game, o).map(func(x): return x.id), draft.gi, draft.wi, draft.gp, draft.wp,
		game.barter_provs(Game.LOCAL, o), game.barter_provs(o, Game.LOCAL)])


func _refresh() -> void:
	key = _state_key()
	win.title.text = "Barter with the %s" % str(game.player_info(o).name)
	var body: VBoxContainer = win.body
	UiKit.clear(body)
	# the indicators: Offer over the left side, Request over the right
	var top := HBoxContainer.new()
	for s in SIDES:
		var l := UiKit.ink(24)
		l.text = s[1]
		Fonts.title(l)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top.add_child(l)
	body.add_child(top)
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 14)
	cols.add_child(_side(Game.LOCAL, "give"))
	cols.add_child(VSeparator.new())
	cols.add_child(_side(o, "want"))
	body.add_child(cols)
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 10)
	why_label = UiKit.ink(15)
	why_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	why_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	why_label.custom_minimum_size = Vector2(380, 0)   # (a wrapping label needs a width, or it stands tall)
	foot.add_child(why_label)
	var ex := UiKit.button("Exit", 18, func(): hide())
	UiKit.style_button(ex)
	ex.custom_minimum_size = Vector2(110, 40)
	foot.add_child(ex)
	send_btn = UiKit.button("Send Offer", 18, _send)
	UiKit.style_button(send_btn, true)
	send_btn.custom_minimum_size = Vector2(150, 40)
	foot.add_child(send_btn)
	body.add_child(foot)
	_update_why()
	win.panel.reset_size()   # (as small as what it holds)


## One side: whose (portrait and name), its relic cards, its prisoners, and its gold / wood / food boxes.
func _side(who: int, s: String) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	var pt := TextureRect.new()
	pt.custom_minimum_size = Vector2(44, 44)
	pt.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pt.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	Hud.pixel_rect(pt)
	var L = game.leader_of(who)
	pt.texture = Hud.leader_icon(L.id) if L != null else null
	Hud.frame_portrait(pt)
	head.add_child(pt)
	var nm := UiKit.ink(17)
	nm.text = ("You: the %s" if who == Game.LOCAL else "The %s") % str(game.player_info(who).name)
	nm.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(nm)
	v.add_child(head)
	# the relic cards: the relics in its Reliquaries, then empty boxes
	var items: Array = Quests.items_of(game, who) if game.quests_on else []
	var pick: Array = draft.gi if s == "give" else draft.wi
	var grid := GridContainer.new()
	grid.columns = 6
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	for i in CARDS:
		grid.add_child(_card(str(items[i]) if i < items.size() else "", pick, i))
	v.add_child(grid)
	if items.size() > CARDS:
		v.add_child(_note("(%d more relics, not shown)" % (items.size() - CARDS)))
	# prisoners (when there are any): one toggle each
	var pris: Array = Dungeons.prisoners_of(game, who) if game.quests_on else []
	if not pris.is_empty():
		var pr := HFlowContainer.new()
		pr.add_theme_constant_override("h_separation", 4)
		pr.add_child(_note("Prisoners:"))
		var pp: Array = draft.gp if s == "give" else draft.wp
		for x in pris:
			var id := int(x.id)
			var b := UiKit.button(("✓ " if pp.has(id) else "") + str(x.name), 14, func():
				if pp.has(id):
					pp.erase(id)
				else:
					pp.append(id)
				_refresh())
			UiKit.style_button(b)
			pr.add_child(b)
		v.add_child(pr)
	# 0.37.0: a province (one each way): the giver's provinces that border the other nation
	var pv := HBoxContainer.new()
	pv.add_theme_constant_override("separation", 8)
	var pl := _note("Province:")
	pl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pv.add_child(pl)
	var ob := OptionButton.new()
	ob.focus_mode = Control.FOCUS_NONE
	ob.add_theme_font_size_override("font_size", 15)
	ob.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var vk := "gv" if s == "give" else "wv"
	var cands: Array = game.barter_provs(Game.LOCAL, o) if s == "give" else game.barter_provs(o, Game.LOCAL)
	if not cands.has(int(draft[vk])):
		draft[vk] = -1
	ob.add_item("None", 0)
	for i in cands.size():
		ob.add_item(game.prov_name(int(cands[i])), i + 1)
		if int(cands[i]) == int(draft[vk]):
			ob.select(i + 1)
	ob.disabled = cands.is_empty()
	ob.tooltip_text = ("None of %s provinces borders %s (a capital or an occupied province can't be bartered)" % ["your" if s == "give" else "their", "them" if s == "give" else "you"]) if cands.is_empty() \
		else "One province %s: only one that borders %s, not a capital" % ["to give" if s == "give" else "to ask for", "their land" if s == "give" else "yours"]
	ob.item_selected.connect(func(i): draft[vk] = -1 if i <= 0 else int(cands[i - 1]))
	pv.add_child(ob)
	v.add_child(pv)
	# gold, wood and food
	var rr := HBoxContainer.new()
	rr.add_theme_constant_override("separation", 8)
	var have: Dictionary = game.stock_of(who)
	for k in Game.RES:
		var ic := TextureRect.new()
		ic.texture = Hud.icon("icons/common/res_%s.png" % k)
		ic.custom_minimum_size = Vector2(24, 24)
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		ic.tooltip_text = k.capitalize()
		rr.add_child(ic)
		var sp := SpinBox.new()
		sp.min_value = 0
		sp.max_value = 99999
		sp.step = 10
		sp.value = int(draft[s][k])
		sp.custom_minimum_size = Vector2(104, 0)
		sp.tooltip_text = "%s to %s (%s has %d)" % [k.capitalize(), "give" if s == "give" else "ask for", "you" if who == Game.LOCAL else "they", int(have.get(k, 0))]
		var kk: String = k
		sp.value_changed.connect(func(x): draft[s][kk] = int(x))
		rr.add_child(sp)
	v.add_child(rr)
	return v


## A relic card: its icon (empty: a plain box); pressed, it goes into the deal or comes out (a check mark).
func _card(id: String, pick: Array, i: int) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(CELL, CELL)
	b.focus_mode = Control.FOCUS_NONE
	var on := id != "" and pick.has(i)
	var st: StyleBox = UiSkin.box("ui_cmd_cell_active" if on else "ui_cmd_cell")
	if st == null:
		st = UiKit.box(Color("#f3d77a") if on else Color("#efe6cf"), 6, 2, UiKit.INK)
	for nm in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]:
		b.add_theme_stylebox_override(nm, st)
	if id == "":
		b.disabled = true
		b.modulate = Color(1, 1, 1, 0.55)
		return b
	var t := TextureRect.new()
	t.texture = QuestLogWindow.item_tex(id)
	t.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	t.offset_left = 8
	t.offset_top = 8
	t.offset_right = -8
	t.offset_bottom = -8
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	Hud.pixel_rect(t)
	b.add_child(t)
	if on:
		var ck := TextureRect.new()   # 0.37.2: the check glyph recolored green (glyph_check_green), to stand out from the card
		ck.texture = UiSkin.tex("glyph_check_green")
		if ck.texture == null:
			ck.texture = UiSkin.tex("glyph_check")
		ck.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ck.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		Hud.pixel_rect(ck)
		ck.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)   # (inside the card's top right corner,
		ck.offset_left = -28                                            # drawn over the cards beside it)
		ck.offset_right = -4
		ck.offset_top = 4
		ck.offset_bottom = 28
		ck.z_index = 1
		ck.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(ck)
	b.tooltip_text = Quests.item_name(id) + ("\n(in the deal: press to take it out)" if on else "\n(press to put it in the deal)")
	b.pressed.connect(func():
		if pick.has(i):
			pick.erase(i)
		else:
			pick.append(i)
		_refresh())
	return b


func _note(t: String) -> Label:
	var l := UiKit.ink(14)
	l.text = t
	l.add_theme_color_override("font_color", Color("#6b6257"))
	return l


## The deal's relics and prisoners as ids (Game.offer_barter's extra).
func _extra() -> Dictionary:
	if not game.quests_on:
		return {"gv": int(draft.get("gv", -1)), "wv": int(draft.get("wv", -1))}
	var mine: Array = Quests.items_of(game, Game.LOCAL)
	var theirs: Array = Quests.items_of(game, o)
	return {"gi": draft.gi.filter(func(i): return i < mine.size()).map(func(i): return mine[i]),
		"wi": draft.wi.filter(func(i): return i < theirs.size()).map(func(i): return theirs[i]),
		"gp": draft.gp.duplicate(), "wp": draft.wp.duplicate(), "gv": int(draft.get("gv", -1)), "wv": int(draft.get("wv", -1))}


func _why() -> String:
	var g2: Dictionary = draft.give.duplicate()
	var w2: Dictionary = draft.want.duplicate()
	var x2 := Quests.trade_clean(_extra())
	return game.in_seat(Game.LOCAL, func(): return game.barter_why(o, g2, w2, x2))


func _update_why() -> void:
	if why_label == null or send_btn == null:
		return
	var why := _why()
	why_label.text = why if why != "" else "They have 30 s to accept."
	send_btn.disabled = why != ""
	send_btn.tooltip_text = why


func _send() -> void:
	if _why() != "":
		return
	game.do("offer_barter", [o, draft.give.duplicate(), draft.want.duplicate(), _extra()])
	draft = {}
	hide()
