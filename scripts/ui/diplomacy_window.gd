class_name DiplomacyWindow
extends Control
## Diplomacy (Y). 0.37.0: a directory (your flag, leader and how many wars you may fight, then a row for every nation
## you have met: flag, leader, name, opinion of you, how you stand); clicking a row opens that nation's panel to the
## right of it (the directory moves to the left of the screen). Before 0.37.0 (the web game's v105 screen): one large
## window with a collapsible section for every nation you have met. A section's summary shows its
## flag, leader, size, the agreements between you (as badges) and how you stand; opened, it shows the leader's card
## and what he likes, the facts you know, the war and its peace terms, and the diplomatic actions as picture buttons.
## Hover a nation for its opinion of you, part by part. web: v105.js dxPanelHTML / dxActions / dxFacts / dxLeaderCard /
## the opinion tooltip, v106.js (Proclaim Enemy, opinion of you), war.js (warscore and peace terms).
## Views only: every change goes through the game's own functions (dx_act, make_peace…).

const DIR_W := 560    # 0.37.0: the directory's width
const DET_W := 700    # and the nation panel's
const DIFF_NAME := {"easy": "Easy", "moderate": "Moderate", "difficult": "Difficult"}
const MUTED := Color("#6b6257")
const LINE := Color("#cdbf9e")
const UP := Color("#2c7a3a")
const DOWN := Color("#b2302a")

var game: Game
var hud
var win: Dictionary
var head_flag: TextureRect
var head_pt: TextureRect
var head_sub: Label
var scroll: ScrollContainer
var body: VBoxContainer
var key := ""
var tick := 0.0
var _truce_lbls := []   # 0.41.0: [label, nation]: the directory's truce timers, ticked without rebuilding it
var sel := 0            # 0.37.0: the nation whose panel is open to the right of the directory (0: none)
var det: Dictionary     # that panel (a UiKit.window)
var det_scroll: ScrollContainer
var det_body: VBoxContainer
var bribe_o := 0        # the nation whose bribe targets are shown (web: dxUI.bribe)
var drafts := {}        # multiplayer: what you are writing or offering, kept while the window redraws
var pick_war := -1      # 2026-12-06: the war whose provinces you are choosing (web: v96.js dipTerm 'provs', S.dipPick)
var picked := []        # the provinces chosen so far
var pick_min := false   # 2026-12-06: the window is tucked away while you click provinces on the map (Esc: back)
var pick_bar: PanelContainer


## A nation's summary row: a button whose tooltip is its opinion of you, part by part (web: the #dxTip tooltip).
class OpinionButton extends Button:
	var tip: Callable

	func _make_custom_tooltip(_t: String) -> Object:
		return tip.call()


func setup(g: Game, h) -> void:
	game = g
	hud = h
	sel = 0
	bribe_o = 0
	if win.is_empty():
		set_anchors_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		win = UiKit.window("Diplomacy", DIR_W, func(): close())
		add_child(win.panel)
		UiKit.draggable(win.panel, win.title, "diplomacy")   # 0.19
		var head: HBoxContainer = win.title.get_parent()
		head.add_theme_constant_override("separation", 8)
		head_flag = _texrect(42, 28)
		head.add_child(head_flag)
		head.move_child(head_flag, 0)
		head_pt = _portrait(null, 34)
		head.add_child(head_pt)
		head.move_child(head_pt, 1)
		win.title.size_flags_horizontal = 0
		head_sub = UiKit.ink(14)
		head_sub.add_theme_color_override("font_color", MUTED)
		head_sub.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		head_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		head_sub.custom_minimum_size = Vector2(DIR_W - 40, 0)
		win.body.add_child(head_sub)   # (0.37.0: its own line under the title, in the narrower directory)
		var gap := Control.new()
		gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		head.add_child(gap)
		head.move_child(gap, 3)
		scroll = ScrollContainer.new()
		scroll.custom_minimum_size = Vector2(DIR_W - 40, 600)
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		win.body.add_child(scroll)
		body = VBoxContainer.new()
		body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		body.add_theme_constant_override("separation", 6)
		scroll.add_child(body)
		# 0.37.0: the chosen nation's panel, to the right of the directory
		det = UiKit.window("", DET_W, func():
			sel = 0
			key = ""
			_refresh()
			_layout())
		add_child(det.panel)
		det_scroll = ScrollContainer.new()
		det_scroll.custom_minimum_size = Vector2(DET_W - 40, 600)
		det_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		det.body.add_child(det_scroll)
		det_body = VBoxContainer.new()
		det_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		det_scroll.add_child(det_body)
	win.panel.hide()
	det.panel.hide()
	key = ""


func toggle() -> void:
	if win.panel.visible:
		close()
	else:
		open()


## Open Diplomacy; with a nation, its section opens (web: openDip(o)).
func open(o := 0) -> void:
	if game == null or (game.nations.is_empty() and game.seats.size() < 2):
		if hud:
			hud.add_toast("There are no other nations on the Practice island.", true)
		return
	if o:
		sel = o
	key = ""
	if is_inside_tree():
		scroll.custom_minimum_size.y = minf(620, get_viewport_rect().size.y - 220)
		det_scroll.custom_minimum_size.y = minf(700, get_viewport_rect().size.y - 200)
	win.panel.show()
	_refresh()
	_layout.call_deferred()


func close() -> void:
	win.panel.hide()
	det.panel.hide()
	if pick_war >= 0 and not pick_min:
		_stop_pick()


func _process(dt: float) -> void:
	if game == null or win.is_empty() or not win.panel.visible:
		return
	tick += dt
	if tick < 0.5:
		return
	tick = 0.0
	_refresh()
	for tl in _truce_lbls:
		if is_instance_valid(tl[0]):
			_truce_text(tl[0], int(tl[1]))


## 0.41.0: a nation's truce with you in its directory row: "Truce 3:20" (nothing without one).
func _truce_text(l: Label, o: int) -> void:
	var left := game.truce_left(Game.LOCAL, o)
	l.text = ("Truce " + Game.fmt_time(left)) if left > 0 else ""
	l.visible = left > 0


func _state_key() -> String:
	var D := game.dipl_state()
	var parts := [game.fallen, game.wars.size(), game.allies.size(), D.news.size(), D.access.size(), D.trade.size(), D.crime.size(),
		D.spies.size(), D.mods.size(), int(game.stock.gold) / 100, D.intel.size(), sel, bribe_o, game.enemy_of(Game.LOCAL), pick_war, picked]
	for w in game.wars:
		parts.append([w.id, game.warscore(w, Game.LOCAL), game.exhaustion_of(w), int(game.t - w.since) / 30])
	parts.append(game.joinable_wars(Game.LOCAL))   # (0.31.0)
	for sp in D.spies.values():
		parts.append(int(sp.until - game.t) / 5)
	for o in game.seat_ids():
		if o != Game.LOCAL:
			parts.append([o, str(game.scn_run.get("locks", {})), game.alive_nation(o), game.knows(o), game.provs_of(o).size(), game.enemy_of(o), game.allied(Game.LOCAL, o), game.access_given(o, Game.LOCAL),
				game.access_given(Game.LOCAL, o), game.declare_why(Game.LOCAL, o), game.proclaim_why(Game.LOCAL, o), int(game.truce_left(Game.LOCAL, o)) / 30,
				["growl", "flirt", "gift", "ask", "share", "ally", "trade", "crime"].map(func(a): return game.player_act_why(a, o))])
	for o in game.ai_ids():
		parts.append([o, game.alive_nation(o), game.knows(o), game.opinion(o, Game.LOCAL), game.declare_why(Game.LOCAL, o), game.proclaim_why(Game.LOCAL, o),
			int(game.truce_left(Game.LOCAL, o)) / 30, game.provs_of(o).size(), game.enemy_of(o)])
	return str(parts)


func _refresh() -> void:
	var fo := get_viewport().gui_get_focus_owner() if is_inside_tree() else null
	if fo != null and (fo is LineEdit or fo is SpinBox or fo.get_parent() is SpinBox) and (body.is_ancestor_of(fo) or det_body.is_ancestor_of(fo)):
		return   # (not while you are typing)
	var k := _state_key()
	if k == key:
		return
	key = k
	var sv := scroll.scroll_vertical
	_header()
	UiKit.clear(body)
	_truce_lbls = []
	var players: Array = game.seat_ids().filter(func(o): return o != Game.LOCAL and game.knows(o))
	if game.seats.size() > 1:
		body.add_child(_proclamation())
	for o in players:
		body.add_child(_row(o, true))
	var met := game.ai_ids().filter(func(o): return game.knows(o))
	var unmet := game.ai_ids().filter(func(o): return game.alive_nation(o) and not game.knows(o)).size() + game.seat_ids().filter(func(o): return o != Game.LOCAL and game.alive_nation(o) and not game.knows(o)).size()
	if met.is_empty() and players.is_empty():
		body.add_child(_note("You haven't met anyone yet. Explore with your %ss to find the other nations." % game.unit_defs[game.WAYFINDER].name, 15))
	for o in met:
		body.add_child(_row(o, false))
	for i in unmet:   # (0.19.7: a shadowy row for each nation still out there)
		body.add_child(_unknown_row())
	_between()
	_news()
	scroll.set_deferred("scroll_vertical", sv)
	# 0.37.0: the chosen nation's panel
	if sel and not (game.alive_nation(sel) and game.knows(sel) and (players.has(sel) or met.has(sel))):
		sel = 0
	var dsv := det_scroll.scroll_vertical
	UiKit.clear(det_body)
	if sel:
		det_body.add_child(_detail_player(sel) if game.seats.has(sel) else _detail_ai(sel))
		det_scroll.set_deferred("scroll_vertical", dsv)
	var show_det: bool = sel != 0 and win.panel.visible
	if det.panel.visible != show_det:
		det.panel.visible = show_det
		_layout.call_deferred()
	if win.panel.visible:   # (a window that grew while its sections were laid out shrinks back to fit)
		_fit.call_deferred()


func _fit() -> void:
	var h0: float = win.panel.size.y
	var d0: float = det.panel.size.y
	win.panel.reset_size()
	det.panel.reset_size()
	if absf(win.panel.size.y - h0) > 1 or absf(det.panel.size.y - d0) > 1:
		_layout()
	if win.panel.size.y > get_viewport_rect().size.y:   # (once more after the labels have their widths)
		get_tree().process_frame.connect(_fit, CONNECT_ONE_SHOT)


## 0.37.0: alone, the directory sits in the middle; with a nation's panel open, the directory goes to the left of the
## screen, wholly in view, and the panel beside it on the right.
func _layout() -> void:
	if not is_inside_tree() or win.is_empty():
		return
	win.panel.reset_size()
	var vs := get_viewport_rect().size
	var top := 90.0
	if not det.panel.visible:   # 0.41.0: the directory stays at the left, open or not, so it doesn't jump
		win.panel.position = Vector2(16, clampf((vs.y - win.panel.size.y) / 2, top, maxf(top, vs.y - win.panel.size.y - 8)))
		return
	det.panel.reset_size()
	win.panel.position = Vector2(16, clampf((vs.y - win.panel.size.y) / 2, top, maxf(top, vs.y - win.panel.size.y - 8)))
	var x: float = win.panel.position.x + win.panel.size.x + 12
	det.panel.position = Vector2(minf(x, maxf(16, vs.x - det.panel.size.x - 16)), clampf((vs.y - det.panel.size.y) / 2, top, maxf(top, vs.y - det.panel.size.y - 8)))


# web: v105.js dxPanelHTML's header (+ v106.js your proclaimed enemy)
func _header() -> void:
	head_flag.texture = Art.nation_flag(game, Game.LOCAL)
	var me = game.leader_of(Game.LOCAL)
	head_pt.texture = Hud.leader_icon(me.id) if me != null else null
	head_pt.get_parent().visible = me != null
	var e = game.enemy_of(Game.LOCAL)
	head_sub.text = "%s%s · at war with %d nation%s%s · hover a nation to see its opinion of you" % [game.player_info(Game.LOCAL).name,
		(" · " + me.full) if me != null else "", game.enemies_of(Game.LOCAL).size(), "" if game.enemies_of(Game.LOCAL).size() == 1 else "s",
		(" · your proclaimed enemy: the " + game.player_info(e).name) if e != null and int(e) > 0 else ""]


# ------------------------------------------------------------------ a nation's section

## A nation you haven't met: a dark flag and a shadowy figure, no name (0.19.7).
func _unknown_row() -> PanelContainer:
	var pc := PanelContainer.new()
	var bx := UiKit.box(Color("#ece6d6"), 6, 1, LINE)
	bx.set_content_margin_all(0)
	pc.add_theme_stylebox_override("panel", bx)
	pc.custom_minimum_size = Vector2(0, 54)
	pc.tooltip_text = "A nation you haven't met yet. Explore with your %ss to find it." % game.unit_defs[game.WAYFINDER].name
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pc.add_child(h)
	var pad := Control.new()
	pad.custom_minimum_size = Vector2(20, 0)
	h.add_child(pad)
	var sil := Control.new()
	sil.custom_minimum_size = Vector2(80, 48)
	sil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sil.draw.connect(func():
		var dark := Color("#3a3640", 0.85)
		var y := sil.size.y / 2
		sil.draw_rect(Rect2(0, y - 12, 36, 24), dark)   # the flag
		sil.draw_string(get_theme_default_font(), Vector2(0, y + 6), "?", HORIZONTAL_ALIGNMENT_CENTER, 36, 18, Color("#d8d2c4"))
		sil.draw_circle(Vector2(61, y - 7), 8.0, dark)   # the figure: a head and shoulders
		var sh := PackedVector2Array()
		for i in 13:
			var a := PI + PI * i / 12.0
			sh.append(Vector2(61 + cos(a) * 15, y + 17 + sin(a) * 13))
		sil.draw_colored_polygon(sh, dark))
	h.add_child(sil)
	var nv := VBoxContainer.new()
	nv.add_theme_constant_override("separation", -2)
	nv.alignment = BoxContainer.ALIGNMENT_CENTER
	nv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(nv)
	var nm := UiKit.ink(17)
	nm.text = "Unknown nation"
	nm.add_theme_color_override("font_color", MUTED)
	nv.add_child(nm)
	var sm := UiKit.ink(13)
	sm.add_theme_color_override("font_color", MUTED)
	sm.text = "Not met yet"
	nv.add_child(sm)
	return pc


## 0.37.0: a nation's row in the directory: arrow, flag, leader, name, its opinion of you (a green or red number) and
## how you stand (an icon: allies, a proclaimed enemy, at war). Click it: its own panel opens to the right.
func _row(o: int, player: bool) -> PanelContainer:
	var alive: bool = game.alive_nation(o)
	var on: bool = sel == o and alive
	var rel := _relation(o)
	var bg: Color = {"war": Color("#f6ddd6"), "ally": Color("#e2f1da"), "truce": Color("#f3ecd6")}.get(rel.cls, Color("#fbf6e8"))
	if on:
		bg = Color("#fff1b8")
	var pc := PanelContainer.new()
	var bx := UiKit.box(bg, 6, 2 if on else 1, UiKit.INK if on else LINE)
	bx.set_content_margin_all(0)
	pc.add_theme_stylebox_override("panel", bx)
	if not alive:
		pc.modulate.a = 0.6
	var sum := OpinionButton.new()
	if not player:
		sum.tip = _opinion_tip.bind(o)
		sum.tooltip_text = "opinion" if alive else ""
	sum.custom_minimum_size = Vector2(0, 50)
	sum.flat = true
	sum.focus_mode = Control.FOCUS_NONE
	sum.pressed.connect(func():
		if not game.alive_nation(o):
			return
		sel = 0 if sel == o else o
		key = ""
		_refresh()
		_layout())
	pc.add_child(sum)
	var h := HBoxContainer.new()
	h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	h.offset_left = 10
	h.offset_right = -12
	h.add_theme_constant_override("separation", 8)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sum.add_child(h)
	var chev := UiKit.ink(18)
	chev.text = "◂" if on else "▸"
	chev.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(chev)
	var fl := _texrect(36, 24)
	fl.texture = Art.nation_flag(game, o)
	h.add_child(fl)
	var L = game.leader_of(o)
	var pt := _portrait(L, 34)
	if L == null:
		pt.modulate.a = 0.0   # (keeps the column lined up)
	h.add_child(pt)
	var nm := UiKit.ink(17)
	nm.text = game.player_info(o).name + ("" if alive else " (fallen)")
	nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nm.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	nm.clip_text = true
	h.add_child(nm)
	var trl := UiKit.ink(14)   # 0.41.0: the truce timer
	trl.add_theme_color_override("font_color", Color("#7a5a12"))
	trl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	trl.tooltip_text = "Time left on your truce: no war can be declared until it ends"
	trl.mouse_filter = Control.MOUSE_FILTER_PASS
	if alive:
		_truce_text(trl, o)
		_truce_lbls.append([trl, o])
	else:
		trl.visible = false
	h.add_child(trl)
	var opl := UiKit.ink(17)   # the opinion: no label, green above 0, red below
	opl.custom_minimum_size = Vector2(46, 0)
	opl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	opl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if not player and alive:
		var op := game.opinion(o, Game.LOCAL)
		opl.text = _sgn(op)
		opl.add_theme_color_override("font_color", UP if op > 0 else (DOWN if op < 0 else MUTED))
	h.add_child(opl)
	var ri := _texrect(28, 28)   # the relation: at war, a proclaimed enemy, allies (nothing at peace)
	if alive:
		var e_me = game.enemy_of(Game.LOCAL)
		var e_them = game.enemy_of(o)
		if rel.cls == "war":
			ri.texture = Hud.icon("icons/common/dx_war.png")
			ri.tooltip_text = rel.text
		elif (e_me != null and int(e_me) == o) or (e_them != null and int(e_them) == Game.LOCAL):
			ri.texture = Hud.icon("icons/common/dx_enemy.png")
			ri.tooltip_text = "You proclaimed them your enemy" if e_me != null and int(e_me) == o else "They proclaimed you their enemy"
		elif rel.cls == "ally":
			ri.texture = Hud.icon("icons/common/dx_ally.png")
			ri.tooltip_text = "Allies"
		ri.mouse_filter = Control.MOUSE_FILTER_PASS
	h.add_child(ri)
	for c in h.get_children():
		if c.mouse_filter != Control.MOUSE_FILTER_PASS:
			c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return pc


## 0.37.0: the panel to the right of the directory: the chosen nation's head (flag, leader, name, what you have
## agreed, how you stand), then everything the old open section held.
func _detail_head(o: int, line: String) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	var fl := _texrect(48, 32)
	fl.texture = Art.nation_flag(game, o)
	h.add_child(fl)
	var nv := VBoxContainer.new()
	nv.add_theme_constant_override("separation", -2)
	nv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(nv)
	var nm := UiKit.ink(20)
	nm.text = game.player_info(o).name
	Fonts.title(nm)
	nv.add_child(nm)
	var sm := UiKit.ink(13)
	sm.add_theme_color_override("font_color", MUTED)
	sm.text = line
	sm.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	nv.add_child(sm)
	for b in _badges(o):
		var ic := _texrect(26, 26)
		ic.texture = Hud.icon("icons/common/dx_%s.png" % b[0])
		ic.tooltip_text = b[1]
		ic.mouse_filter = Control.MOUSE_FILTER_PASS
		h.add_child(ic)
	h.add_child(_chip(_relation(o)))
	return h


func _detail_ai(o: int) -> VBoxContainer:
	var N: Dictionary = game.nations[o]
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	var L = game.leader_of(o)
	var np := game.provs_of(o).size()
	v.add_child(_detail_head(o, "%s%ss · %d province%s · %s" % [(L.full + " · ") if L != null else "", CountryWindow.RACE_WORD.get(N.get("race", "realm"), "Realmling"),
		np, "" if np == 1 else "s", DIFF_NAME.get(N.diff, str(N.diff))]))
	v.add_child(HSeparator.new())
	var det := HBoxContainer.new()
	det.add_theme_constant_override("separation", 14)
	v.add_child(det)
	var left := VBoxContainer.new()
	left.custom_minimum_size = Vector2(300, 0)
	left.add_theme_constant_override("separation", 6)
	det.add_child(left)
	if L != null:
		left.add_child(_leader_card(L))
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 6)
	det.add_child(right)
	right.add_child(_sec("What you know"))
	right.add_child(_facts(o))
	var w = game.war_between(Game.LOCAL, o)
	if w != null:
		v.add_child(_war_block(o, w))
	_ally_wars(v, o)
	_join_rows(v, o)
	v.add_child(_actions(o))
	return v


## 0.47.18: how exhausted your ally is in the wars where it only helps.
func _ally_wars(v: VBoxContainer, o: int) -> void:
	if not game.allied(Game.LOCAL, o):
		return
	for w in game.wars.filter(func(x): return x.get("proxy") == o):
		var foe := Game.foe_of(w, o)
		var lead := game.war_lead(o, foe)
		var e := game.exhaustion_of(w)
		v.add_child(_note("At war with the %s, helping %s" % [game.player_info(foe).name, "you" if lead == Game.LOCAL else "the " + str(game.player_info(lead).name)], 14))
		v.add_child(_bar(e / 100.0, DOWN, "Their exhaustion %d / 100 (at 100 they leave the war)" % e))


## 0.31.0: the wars you could join on nation o's side (your ally's, or against your proclaimed enemy).
func _join_rows(v: VBoxContainer, o: int) -> void:
	for J in game.joinable_wars(Game.LOCAL):
		if int(J.side) != o:
			continue
		var foe: int = J.foe
		var box := PanelContainer.new()
		var st := UiKit.box(Color("#fff2c9"), 6, 2, Color("#c98a12"))
		st.set_content_margin_all(8)
		box.add_theme_stylebox_override("panel", st)
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 10)
		box.add_child(hb)
		var tx := _ink(("Your ally is at war with the %s." if J.why == "ally" else "They are at war with your proclaimed enemy, the %s.") % game.player_info(foe).name, 15)
		tx.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		tx.custom_minimum_size = Vector2(240, 0)
		tx.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hb.add_child(tx)
		var b := _plain_btn("Join the war", func():
			game.do("join_war", [o, foe])
			key = "")
		b.tooltip_text = "Go to war with the %s on the side of the %s. It ends when their war ends." % [game.player_info(foe).name, game.player_info(o).name]
		hb.add_child(b)
		v.add_child(box)


# ------------------------------------------------------------------ multiplayer: another player's nation (step 11)

## Issue Proclamation: a message to every player you have met (100 gold).
func _proclamation() -> PanelContainer:
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", UiKit.box(Color("#fbf6e8"), 6, 1, LINE))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	pc.add_child(h)
	var ic := _texrect(28, 28)
	ic.texture = Hud.icon("icons/common/dx_enemy.png")
	h.add_child(ic)
	var e := _line("procl", "A proclamation to every player you have met (80 letters)")
	h.add_child(e)
	var why := game.proclamation_why()
	var b := _plain_btn("Issue Proclamation (%d gold)" % Game.PROCLAIM_COST.gold, func():
		game.do("issue_proclamation", [str(drafts.get("procl", ""))])
		drafts.erase("procl")
		key = "")
	b.disabled = why != ""
	b.tooltip_text = why if why != "" else "Every player you have met reads it in their flags"
	h.add_child(b)
	return pc


func _line(k: String, hint: String) -> LineEdit:
	var e := LineEdit.new()
	e.max_length = Game.MSG_LEN
	e.placeholder_text = hint
	e.text = str(drafts.get(k, ""))
	e.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	e.add_theme_font_size_override("font_size", 14)
	e.text_changed.connect(func(t2): drafts[k] = t2)
	return e


func _detail_player(o: int) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	var L = game.leader_of(o)
	var np := game.provs_of(o).size()
	v.add_child(_detail_head(o, "Player: %s · %s%ss · %d province%s" % [game.seat_names.get(o, "?"), (L.full + " · ") if L != null else "", CountryWindow.RACE_WORD.get(game.race(o), "Realmling"),
		np, "" if np == 1 else "s"]))
	v.add_child(HSeparator.new())
	if L != null:
		v.add_child(_leader_card(L))
	var e = game.enemy_of(o)
	var facts := []
	facts.append("Proclaimed enemy: %s" % (("you" if e == Game.LOCAL else "the " + game.player_info(e).name) if e != null and int(e) > 0 else "none"))
	var al := game.allies_of(o).filter(func(x): return x != Game.LOCAL)
	if not al.is_empty():
		facts.append("Allied with " + ", ".join(al.map(func(x): return game.player_info(x).name)))
	var wr := game.enemies_of(o).filter(func(x): return x != Game.LOCAL)
	if not wr.is_empty():
		facts.append("At war with " + ", ".join(wr.map(func(x): return game.player_info(x).name)))
	v.add_child(_note(" · ".join(facts), 14))
	var w = game.war_between(Game.LOCAL, o)
	if w != null:
		v.add_child(_war_block(o, w))
	_ally_wars(v, o)
	_join_rows(v, o)
	# the actions: no opinion between players, so each is your choice, or theirs to accept
	v.add_child(_sec("Actions"))
	var gd := GridContainer.new()
	gd.columns = 3
	gd.add_theme_constant_override("h_separation", 6)
	gd.add_theme_constant_override("v_separation", 6)
	v.add_child(gd)
	var D := game.dipl_state()
	var DL: Dictionary = Game.DIPL
	if game.enemy_of(Game.LOCAL) == o:
		gd.add_child(_act(o, "proclaim", "enemy", "Renounce enemy", "", "Lift your proclamation"))
	else:
		gd.add_child(_act(o, "proclaim", "enemy", "Proclaim Enemy", game.proclaim_why(Game.LOCAL, o), "Every player who has met you hears of it", true))
	if game.race() == "swamp":   # (Swamplings growl, the others flirt; once in 10 minutes)
		gd.add_child(_act(o, "growl", "growl", "Growl", game.player_act_why("growl", o), "They’ll hear it; players have no opinion to sway"))
	else:
		gd.add_child(_act(o, "flirt", "flirt", "Flirt", game.player_act_why("flirt", o), "They’ll know; players have no opinion to sway"))
	gd.add_child(_act(o, "gift", "gift", "Gift", game.player_act_why("gift", o), "%d gold, straight to their treasury" % DL.gift.gold))
	if game.access_given(Game.LOCAL, o):
		gd.add_child(_act(o, "grant", "revoke", "Revoke access", "", "Their armies may no longer march through your land"))
	else:
		gd.add_child(_act(o, "grant", "access", "Offer access", game.player_act_why("grant", o), "Their armies may march through your land"))
	if game.access_given(o, Game.LOCAL):
		gd.add_child(_act(o, "giveback", "revoke", "Give back access", "", "You may march through their land; give it back"))
	else:
		gd.add_child(_act(o, "ask", "access", "Ask for access", game.player_act_why("ask", o), "They choose: 30 s to answer"))
	gd.add_child(_act(o, "share", "contacts", "Request Share Contacts", game.player_act_why("share", o), "They choose: you would meet the nations they know"))
	if game.allied(Game.LOCAL, o):
		gd.add_child(_act(o, "ally", "ally", "End alliance", "", "%d-minute truce afterwards" % (int(game.W("allyTruce")) / 60)))
	else:
		gd.add_child(_act(o, "ally", "ally", "Alliance", game.player_act_why("ally", o), "Any race; they choose: 30 s to answer"))
	if not game.is_sw():
		if game.pair_has(D.trade, Game.LOCAL, o) != null:
			gd.add_child(_act(o, "trade", "trade", "End Trade Network", "", "Stop trading"))
		else:
			gd.add_child(_act(o, "trade", "trade", "Trade Network", game.player_act_why("trade", o), "A shared border: +10% Community / Trade Routes. They choose"))
	else:
		if game.pair_has(D.crime, Game.LOCAL, o) != null:
			gd.add_child(_act(o, "crime", "crime", "End Organized Crime", "", "Extra Thugs leave their dens 10 s later"))
		else:
			gd.add_child(_act(o, "crime", "crime", "Organized Crime", game.player_act_why("crime", o), "+1 Thug in every Thug Den. They choose"))
	if not game.at_war(Game.LOCAL, o) and not game.allied(Game.LOCAL, o):
		var dc: Dictionary = game.W("declareCost")
		gd.add_child(_act(o, "declare", "war", "Declare war", game.declare_why(Game.LOCAL, o), "−%s" % UiKit.cost_line(dc), true))
		_cobs(v, o)
	# Send Message
	v.add_child(_sec("Send a message (%d gold)" % Game.MSG_COST.gold))
	var mr := HBoxContainer.new()
	mr.add_theme_constant_override("separation", 8)
	mr.add_child(_line("msg:%d" % o, "Up to 80 letters, for their eyes only"))
	var mwhy := game.message_why(o)
	var mb := _plain_btn("Send", func():
		game.do("send_message", [o, str(drafts.get("msg:%d" % o, ""))])
		drafts.erase("msg:%d" % o)
		key = "")
	mb.disabled = mwhy != ""
	mb.tooltip_text = mwhy
	mr.add_child(mb)
	v.add_child(mr)
	# Barter (0.30.0: its own screen)
	v.add_child(_sec("Barter: they have 30 s to accept"))
	var bb := _plain_btn("Barter…", func(): hud.barter.open(o))
	bb.icon = Hud.icon("icons/common/res_gold.png")   # 0.37.0: coins
	bb.expand_icon = true
	bb.add_theme_constant_override("icon_max_width", 24)
	bb.tooltip_text = "Offer gold, wood, food, relics or a bordering province for theirs"
	bb.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	v.add_child(bb)
	return v


# web: war.js relation + v105.js dxRelation
func _relation(o: int) -> Dictionary:
	var w = game.war_between(Game.LOCAL, o)
	if w != null and w.get("proxy") != null:
		return {"cls": "war", "text": "Proxy war %d%%" % game.exhaustion_of(w), "col": DOWN}
	if w != null:
		var s := game.warscore(w, Game.LOCAL)
		return {"cls": "war", "text": "⚔ War %s" % _sgn(s), "col": DOWN}
	if game.allied(Game.LOCAL, o):
		return {"cls": "ally", "text": "Allied", "col": UP}
	var tl := game.truce_left(Game.LOCAL, o)
	if tl > 0:
		return {"cls": "truce", "text": "Truce " + Game.fmt_time(tl), "col": MUTED}
	return {"cls": "", "text": "Peace", "col": MUTED}


func _chip(rel: Dictionary) -> PanelContainer:
	var pc := PanelContainer.new()
	var bx := UiKit.box(Color.WHITE, 12, 2, rel.col)
	bx.content_margin_top = 2
	bx.content_margin_bottom = 2
	bx.content_margin_left = 10
	bx.content_margin_right = 10
	pc.add_theme_stylebox_override("panel", bx)
	pc.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var l := UiKit.ink(14)
	l.text = rel.text
	l.add_theme_color_override("font_color", rel.col)
	pc.add_child(l)
	return pc


# web: v105.js dxBadges
func _badges(o: int) -> Array:
	var D := game.dipl_state()
	var out := []
	if game.allied(Game.LOCAL, o):
		out.append(["ally", "Allies"])
	if game.access_given(Game.LOCAL, o):
		out.append(["access", "They may march through your land"])
	if game.access_given(o, Game.LOCAL):
		out.append(["access", "You may march through their land"])
	if game.pair_has(D.trade, Game.LOCAL, o) != null:
		out.append(["trade", "Trade Network"])
	if game.pair_has(D.crime, Game.LOCAL, o) != null:
		out.append(["crime", "Organized Crime Agreement"])
	if D.spies.has(o):
		out.append(["spy", "Spies at work: " + game.fmt_left(D.spies[o].until - game.t)])
	return out


# web: v105.js dxLeaderCard
func _leader_card(L: Dictionary) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	v.add_child(h)
	h.add_child(_portrait(L, 72))
	var nv := VBoxContainer.new()
	nv.add_theme_constant_override("separation", 0)
	nv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(nv)
	var n := UiKit.ink(16)
	n.text = L.full
	n.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	nv.add_child(n)
	var r := UiKit.ink(13)
	r.text = "%s · %s" % [CountryWindow.RACE_WORD.get(L.race, "Realmling"), "Woman" if L.get("sex") == "f" else "Man"]
	r.add_theme_color_override("font_color", MUTED)
	nv.add_child(r)
	var b := UiKit.ink(13)
	b.text = L.bonus
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	nv.add_child(b)
	v.add_child(_sec("%s likes nations with" % L.name))
	if StartScreen.leader_like_text(L).is_empty():   # (0.47.11: the campaign's leaders)
		var un := UiKit.ink(13)
		un.text = "Unknown"
		v.add_child(un)
	for lk in StartScreen.leader_like_text(L):
		var row := UiKit.rich(13, 290)
		row.text = "[color=#%s][b]%s[/b][/color] %s" % [(UP if str(lk[0]).begins_with("+") else DOWN).to_html(false), lk[0], lk[1]]
		v.add_child(row)
	return v


# web: v105.js dxFacts + v106.js (opinion of you, proclaimed enemy)
func _facts(o: int) -> GridContainer:
	var N: Dictionary = game.nations[o]
	var I: Dictionary = game.dipl_state().intel.get(o, {})
	var gd := GridContainer.new()
	gd.columns = 2
	gd.add_theme_constant_override("h_separation", 12)
	gd.add_theme_constant_override("v_separation", 1)
	var e = game.enemy_of(o)
	var op := game.opinion(o, Game.LOCAL)
	var rows := [["Opinion of you", _sgn(op), UP if op > 0 else (DOWN if op < 0 else UiKit.INK)],
		["Proclaimed enemy", ("You" if e == Game.LOCAL else game.player_info(e).name) if e != null and int(e) > 0 else "None", DOWN if e != null and int(e) > 0 else MUTED],
		["Provinces", str(game.provs_of(o).size()), UiKit.INK], ["Difficulty", DIFF_NAME.get(N.diff, str(N.diff)), UiKit.INK],
		["Military power", ("%d (spied %s ago)" % [int(I.power), game.fmt_left(game.t - I.powerT)]) if I.has("power") else "Hidden: send spies", UiKit.INK if I.has("power") else MUTED]]
	var al := game.allies_of(o).filter(func(x): return x != Game.LOCAL)
	if not al.is_empty():
		rows.append(["Allied with", ", ".join(al.map(func(x): return game.player_info(x).name)), UiKit.INK])
	var wr := game.enemies_of(o).filter(func(x): return x != Game.LOCAL)
	if not wr.is_empty():
		rows.append(["At war with", ", ".join(wr.map(func(x): return game.player_info(x).name)), UiKit.INK])
	for r in rows:
		var k := UiKit.ink(13)
		k.text = r[0]
		k.add_theme_color_override("font_color", MUTED)
		gd.add_child(k)
		var v := UiKit.ink(14)
		v.text = r[1]
		v.add_theme_color_override("font_color", r[2])
		v.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.custom_minimum_size = Vector2(160, 0)
		gd.add_child(v)
	return gd


# ------------------------------------------------------------------ the war and its peace terms

## 0.47.17: the allies that would join o's side, each with a box: fight them as a full enemy too (a co-belligerent).
var cobs := {}

func _joiners(o: int) -> Array:
	var me: int = Game.LOCAL
	return game.allies_of(o).filter(func(j): return j != me and not game.allied(me, j) and not game.at_war(me, j) and not Scenario.peaceful(game, j, me) and not Scenario.asleep(game, j))


func _cob_list(o: int) -> Array:
	return _joiners(o).filter(func(j): return cobs.get(o, {}).get(j, false))


func _cobs(v: VBoxContainer, o: int) -> void:
	for j in _joiners(o):
		var cb := CheckBox.new()
		cb.text = "Fight their ally, the %s, as a full enemy too" % game.player_info(j).name
		cb.button_pressed = cobs.get(o, {}).get(j, false)
		cb.focus_mode = Control.FOCUS_NONE
		for k in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
			cb.add_theme_color_override(k, UiKit.INK)
		cb.tooltip_text = UiKit.wrap("Ticked: you can occupy their provinces and take them in a peace of their own, and they can do the same to you. Not ticked: a Proxy War, where neither can. No further cost.")
		cb.toggled.connect(func(on):
			if not cobs.has(o):
				cobs[o] = {}
			cobs[o][j] = on)
		v.add_child(cb)


func _war_block(o: int, w: Dictionary) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	if w.get("proxy") != null:   # web: v105.js dxWarBlock (Proxy War)
		var e := game.exhaustion_of(w)
		var mine: bool = w.proxy == Game.LOCAL
		var P = game.parent_war(w)
		var def: int = int(P.b) if P != null else 0
		v.add_child(_sec("Proxy War"))
		v.add_child(_note(("You joined to defend your ally, the %s. You can't win this war, only help them win: your provinces can't be occupied, and your victories count for them." % (game.player_info(def).name if def else "")) if mine
			else "They joined to defend their ally%s. Their provinces can't be occupied; they leave the war at 100 exhaustion." % ((", the " + game.player_info(def).name) if def else ""), 14))
		v.add_child(_bar(e / 100.0, DOWN, "%s exhaustion %d / 100" % ["Your" if mine else "Their", e]))
		v.add_child(_note("+%d for every 1%% of the army's value lost; +%d if a third nation declares war on %s. At 100: white peace." % [Game.DIPL.exhPer, Game.DIPL.exhDeclare, "you" if mine else "them"], 12))
		var fb := _plain_btn("Make it a full war (−%s)" % UiKit.cost_line(game.W("declareCost")), func():   # (0.47.17)
			game.do("full_war", [o])
			key = "")
		fb.tooltip_text = UiKit.wrap("You can then occupy their provinces and take them in a peace of their own, whatever happens in the other war. They can do the same to you.")
		v.add_child(fb)
		return v
	var s := game.warscore(w, Game.LOCAL)
	v.add_child(_sec("War"))
	var why_w := "they attacked you" if w.a == o else "you declared"
	v.add_child(_note("At war for %s (%s). Warscore %s. %s" % [Game.fmt_time(game.t - w.since), why_w, _sgn(s), _score_hint(s)], 14))
	v.add_child(_ws_bar(s))
	var terms := HFlowContainer.new()
	terms.add_theme_constant_override("h_separation", 6)
	terms.add_theme_constant_override("v_separation", 6)
	v.add_child(terms)
	var picks := _province_pick(s, o)
	var opts := [["White peace", "white", []], ["Take gold", "gold", []]]
	if not picks.is_empty():
		var all: bool = picks.size() == game.provs_of(o).size()
		opts.append([("Annex them (%d provinces)" % picks.size()) if all else ("Take %d province%s" % [picks.size(), "s" if picks.size() > 1 else ""]), "provs", picks])
	else:
		opts.append(["Take provinces", "provs", []])
	opts.append(["Surrender", "surrender", []])
	if Victory.crowns_on(game):   # (0.29.0: Capture All Crowns)
		opts.append(["Take their crowns", "crowns", []])
	if game.quests_on:   # (quests: the ransom war's endings, Raid Reliquary, Free Prisoners)
		for qo in Dungeons.peace_options(game, w, Game.LOCAL):
			opts.append([qo[0], qo[1], []])
	if game.has_tech("advwar"):   # 0.42.0: Advanced Warfare's terms
		opts.append(["Take Treasury", "treasury", []])
		opts.append(["Disband Alliances", "isolate", []])
	for op in opts:
		var why := game.peace_check(w, op[1], op[2])
		var b := _plain_btn(op[0], func(): _peace(w, op[1], op[2]))
		if why != "":
			b.modulate.a = 0.55
		b.tooltip_text = UiKit.wrap(why if why != "" else _terms_tip(op[1], op[2]))
		terms.add_child(b)
	# 2026-12-06: choose the provinces yourself, on the map or from a list
	var choose := _plain_btn("Choose provinces…" if pick_war != int(w.id) else "Pick on the map…", func(): _minimize() if pick_war == int(w.id) else _start_pick(w, picks))
	if s < game.W("provs"):
		choose.modulate.a = 0.55
		choose.tooltip_text = "Needs +%d warscore" % game.W("provs")
	else:
		choose.tooltip_text = UiKit.wrap("Pick which of their provinces to demand: the window steps aside while you click them on the map (Esc brings it back, with the list). Up to %d now." % game.demand_max(s, Game.LOCAL, Game.foe_of(w, Game.LOCAL)))
	terms.add_child(choose)
	if pick_war == int(w.id):
		v.add_child(_pick_panel(w, o, s))
	return v


## Start choosing provinces in war w, from the ones the game would pick by itself.
func _start_pick(w: Dictionary, start: Array) -> void:
	if game.warscore(w, Game.LOCAL) < game.W("provs"):
		game.toast("Needs +%d warscore to take provinces." % game.W("provs"), true)
		return
	pick_war = int(w.id)
	picked = start.duplicate()
	_show_picks()
	key = ""
	_refresh()
	_minimize()


## While picking on the map: the window hides and a bar at the top says how many are picked (Esc: the window again).
func _minimize() -> void:
	pick_min = true
	win.panel.hide()
	det.panel.hide()
	_bar_refresh()


func _restore() -> void:
	pick_min = false
	if pick_bar != null:
		pick_bar.hide()
	key = ""
	open()


func _bar_refresh() -> void:
	if not pick_min:
		return
	var w = _pick_w()
	if w == null:
		_stop_pick()
		return
	if pick_bar == null:
		pick_bar = PanelContainer.new()
		pick_bar.add_theme_stylebox_override("panel", Roster._sb(Color("#f6f1e4"), 2, 8, 8))
		add_child(pick_bar)
	for c in pick_bar.get_children():
		c.queue_free()
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	pick_bar.add_child(h)
	var foe := Game.foe_of(w, Game.LOCAL)
	var dm := game.demand_max(game.warscore(w, Game.LOCAL), Game.LOCAL, Game.foe_of(w, Game.LOCAL))
	h.add_child(_note("Choose the %s’s provinces on the map: %d / %d picked. Esc: back to Diplomacy." % [game.player_info(foe).name, picked.size(), dm], 15))
	var why := game.peace_check(w, "provs", picked)
	var take := _plain_btn("Take these %d" % picked.size(), func():
		var list2 := picked.duplicate()
		if game.peace_check(w, "provs", list2) != "":
			game.toast(game.peace_check(w, "provs", list2), true)
			return
		_stop_pick()
		_peace(w, "provs", list2))
	if why != "":
		take.modulate.a = 0.55
		take.tooltip_text = UiKit.wrap(why)
	h.add_child(take)
	h.add_child(UiKit.back_arrow(_restore))
	pick_bar.show()
	pick_bar.reset_size()
	pick_bar.position = Vector2((get_viewport_rect().size.x - pick_bar.size.x) / 2, 96)


func _input(ev: InputEvent) -> void:
	if pick_min and ev is InputEventKey and ev.pressed and not ev.echo and ev.keycode == KEY_ESCAPE:
		_restore()
		get_viewport().set_input_as_handled()


func _stop_pick() -> void:
	pick_war = -1
	picked = []
	pick_min = false
	if pick_bar != null:
		pick_bar.hide()
	_show_picks()
	key = ""


func _show_picks() -> void:
	if hud != null and hud.map != null:
		hud.map.demand_provs = picked.duplicate()


## The war being chosen for, or null (it may have ended).
func _pick_w():
	for w in game.wars:
		if int(w.id) == pick_war:
			return w
	return null


## Their provinces you could demand now, by name (web: v102.js dipPickable): explored, not held by a third nation;
## the capital only at +100 (it goes with everything else).
func _pickable(w: Dictionary) -> Array:
	var foe := Game.foe_of(w, Game.LOCAL)
	var s := game.warscore(w, Game.LOCAL)
	var out: Array = game.provs_of(foe).filter(func(p): return game.scouted_by(Game.LOCAL, p) and game.takeable(p, Game.LOCAL) \
		and (game.buildings[p].stage != 2 or s >= game.W("total")))
	out.sort_custom(func(a, b): return game.prov_name(a).naturalnocasecmp_to(game.prov_name(b)) < 0)
	return out


## Add or remove province p (a map click, the list, a chip's ✕). Says why when it can't be added.
func toggle_pick(p: int) -> void:
	var w = _pick_w()
	if w == null:
		_stop_pick()
		return
	if picked.has(p):
		picked.erase(p)
	else:
		var foe := Game.foe_of(w, Game.LOCAL)
		var dm := game.demand_max(game.warscore(w, Game.LOCAL), Game.LOCAL, Game.foe_of(w, Game.LOCAL))
		var why := ""
		if game.nation_of(p) != foe:
			why = "%s isn’t theirs" % game.prov_name(p)
		elif not game.scouted_by(Game.LOCAL, p):
			why = "%s can’t be taken: explore it with a scout or an army first" % game.prov_name(p)
		elif game.buildings[p].stage == 2 and game.warscore(w, Game.LOCAL) < game.W("total"):
			why = "%s can’t be taken: their capital only goes with everything else, at +%d" % [game.prov_name(p), game.W("total")]
		elif not game.takeable(p, Game.LOCAL):
			why = "%s can’t be taken: another nation occupies it" % game.prov_name(p)
		elif picked.size() >= dm:
			why = "You can pick at most %d province%s now" % [dm, "" if dm == 1 else "s"]
		elif game.seize_why(Game.LOCAL, foe, picked + [p]) != "":
			why = "%s doesn’t connect to your capital through your land or the provinces picked so far" % game.prov_name(p)
		if why != "":
			game.toast(why + ".", true)
			return
		picked.append(p)
	Sound.play("ui_click")
	_show_picks()
	key = ""
	_refresh()
	_bar_refresh()


## A left click on the map while choosing: their province toggles. True when the click was used.
func map_click(p: int) -> bool:
	if pick_war < 0 or win.is_empty() or not (win.panel.visible or pick_min) or p < 0:
		return false
	var w = _pick_w()
	if w == null:
		_stop_pick()
		return false
	if game.nation_of(p) != Game.foe_of(w, Game.LOCAL):
		return false
	toggle_pick(p)
	return true


func _pick_panel(w: Dictionary, o: int, s: int) -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	var dm := game.demand_max(s, Game.LOCAL, Game.foe_of(w, Game.LOCAL))
	box.add_child(_note("Choose up to %d of the %s’s provinces: click them on the map (outlined in red), or pick them from the list. Each must join your capital through your land or the provinces already picked. Picked: %d / %d." % [dm, game.player_info(o).name, picked.size(), dm], 14))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	box.add_child(row)
	var list := OptionButton.new()
	list.add_theme_font_size_override("font_size", 14)
	list.custom_minimum_size = Vector2(300, 0)
	list.add_item("Add a province…", -1)
	for p in _pickable(w):
		if not picked.has(p):
			list.add_item(game.prov_name(p) + ("  (capital)" if game.buildings[p].stage == 2 else ""), p)
	list.select(0)
	list.item_selected.connect(func(i):
		var id := list.get_item_id(i)
		if id >= 0:
			toggle_pick(id))
	row.add_child(list)
	row.add_child(_plain_btn("All", func():
		picked = game.provs_of(Game.foe_of(w, Game.LOCAL)) if _can_annex(Game.foe_of(w, Game.LOCAL), s) else game.connected_pick(Game.LOCAL, Game.foe_of(w, Game.LOCAL), dm)
		_show_picks()
		key = ""
		_refresh()))
	row.add_child(_plain_btn("None", func():
		picked = []
		_show_picks()
		key = ""
		_refresh()))
	var chips := HFlowContainer.new()
	chips.add_theme_constant_override("h_separation", 6)
	chips.add_theme_constant_override("v_separation", 6)
	box.add_child(chips)
	var sorted := picked.duplicate()
	sorted.sort_custom(func(a, b): return game.prov_name(a).naturalnocasecmp_to(game.prov_name(b)) < 0)
	for p in sorted:
		var pp: int = p
		var chip := _plain_btn(game.prov_name(p) + "  ✕", func(): toggle_pick(pp))
		chip.tooltip_text = "Click to take it off the list"
		chips.add_child(chip)
	var why := game.peace_check(w, "provs", picked)
	if why != "":
		var wl := _note(why, 13)
		wl.add_theme_color_override("font_color", DOWN)
		box.add_child(wl)
	var go := HBoxContainer.new()
	go.add_theme_constant_override("separation", 6)
	box.add_child(go)
	var take := _plain_btn("Take these %d province%s" % [picked.size(), "" if picked.size() == 1 else "s"], func():
		var list2 := picked.duplicate()
		if game.peace_check(w, "provs", list2) != "":
			game.toast(game.peace_check(w, "provs", list2), true)
			return
		_stop_pick()
		_peace(w, "provs", list2))
	if why != "":
		take.modulate.a = 0.55
	take.tooltip_text = UiKit.wrap(why if why != "" else _terms_tip("provs", picked))
	go.add_child(take)
	go.add_child(_plain_btn("Cancel", func():
		_stop_pick()
		_refresh()))
	return box


# web: war.js wsBar: your share grows right of the middle, theirs left; marks at ±20 and ±50
func _ws_bar(s: int) -> Control:
	return ws_bar(s)


## (0.19.7: static, for the war panels under the Diplomacy button too)
static func ws_bar(s: int) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, 14)
	c.draw.connect(func():
		var W := c.size.x
		var H := c.size.y
		c.draw_rect(Rect2(0, 0, W, H), Color("#eef0f4"))
		if s > 0:
			c.draw_rect(Rect2(W / 2, 0, W * s / 200.0, H), Color("#5aa557"))
		elif s < 0:
			c.draw_rect(Rect2(W / 2 + W * s / 200.0, 0, -W * s / 200.0, H), Color("#d0574b"))
		for f in [0.25, 0.4, 0.6, 0.75]:
			c.draw_line(Vector2(W * f, 0), Vector2(W * f, H), Color(0, 0, 0, 0.25), 1.0)
		c.draw_line(Vector2(W * (s + 100) / 200.0, -2), Vector2(W * (s + 100) / 200.0, H + 2), UiKit.INK, 3.0)
		c.draw_rect(Rect2(0, 0, W, H), UiKit.INK, false, 1.5))
	return c


## A Proxy War's exhaustion, 0-100, as a plain bar (the war panels under the Diplomacy button).
static func exh_bar(e: int) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, 10)
	c.draw.connect(func():
		c.draw_rect(Rect2(Vector2.ZERO, c.size), Color("#eef0f4"))
		c.draw_rect(Rect2(0, 0, c.size.x * clampf(e / 100.0, 0, 1), c.size.y), Color("#d0574b"))
		c.draw_rect(Rect2(Vector2.ZERO, c.size), UiKit.INK, false, 1.5))
	return c


func _bar(f: float, col: Color, txt: String) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, 20)
	c.draw.connect(func():
		c.draw_rect(Rect2(Vector2.ZERO, c.size), Color("#eef0f4"))
		c.draw_rect(Rect2(0, 0, c.size.x * clampf(f, 0, 1), c.size.y), col)
		c.draw_rect(Rect2(Vector2.ZERO, c.size), UiKit.INK, false, 1.5)
		c.draw_string(get_theme_default_font(), Vector2(8, 15), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, UiKit.INK))
	return c


func _score_hint(s: int) -> String:
	if s >= game.W("total"):
		return "You can annex them."
	if s >= game.W("provs"):
		return "You can take provinces."
	if s >= game.W("gold"):
		return "You can take gold."
	if s < 0:
		return "You are losing."
	return ""


## The provinces this warscore can take: connected ones next to your land, or the whole nation at 100.
func _province_pick(s: int, foe: int) -> Array:
	if s < game.W("provs"):
		return []
	if _can_annex(foe, s):
		return game.provs_of(foe)
	return game.connected_pick(Game.LOCAL, foe, game.demand_max(s, Game.LOCAL, foe))


## Annexing takes every province: only when every one is yours to take and explored (2026-12-06: with some still
## unseen, you take the explored ones instead of nothing at all).
func _can_annex(foe: int, s: int) -> bool:
	return s >= game.W("total") and (Scenario.loss_cap(game, foe) < 0 or game.provs_of(foe).size() <= Scenario.loss_cap(game, foe)) and game.annexable(Game.LOCAL, foe) and game.provs_of(foe).all(func(p): return game.scouted_by(Game.LOCAL, p))


func _terms_tip(kind: String, provs: Array) -> String:
	match kind:
		"white":
			return "Peace with nothing given or taken, and a truce."
		"gold":
			return "They pay you up to %d gold, and a truce." % game.W("goldTerm")
		"provs":
			return "You take: " + ", ".join(provs.map(func(p): return game.prov_name(p)))
		"surrender":
			return "You give in: they take what their warscore allows."
		"crowns":
			return "You take every crown they hold (theirs and any they took), and a truce."
		"treasury":
			return "At 100 warscore: take all their gold, wood and food (what your storage can hold), and a truce."
		"isolate":
			return "At 100 warscore: every alliance they have ends, and they can make none until the truce is over."
		"raid" when Victory.treasure_on(game):
			return "At 100 warscore: take every Treasure Map Piece in their Reliquary, and peace."
	return Dungeons.peace_tip(kind)


func _peace(w: Dictionary, kind: String, provs: Array) -> void:
	var why := game.peace_check(w, kind, provs)
	if why != "":
		game.toast(why, true)
		return
	var terms := {"kind": kind}
	if kind == "provs":
		terms.provs = provs
	var foe := Game.foe_of(w, Game.LOCAL)
	game.do("make_peace", [w, foe if kind == "surrender" else Game.LOCAL, terms])
	key = ""


# ------------------------------------------------------------------ the diplomatic actions (web: v105.js dxActions, v106.js)

func _actions(o: int) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	v.add_child(_sec("Actions"))
	var D := game.dipl_state()
	var DL: Dictionary = Game.DIPL
	var gd := GridContainer.new()
	gd.columns = 3
	gd.add_theme_constant_override("h_separation", 6)
	gd.add_theme_constant_override("v_separation", 6)
	v.add_child(gd)
	var mine_en: bool = game.enemy_of(Game.LOCAL) == o
	if mine_en:
		gd.add_child(_act(o, "proclaim", "enemy", "Renounce enemy", "", "Lift your proclamation: their %d opinion goes away" % Game.DIPL_ENEMY))
	else:
		gd.add_child(_act(o, "proclaim", "enemy", "Proclaim Enemy", game.proclaim_why(Game.LOCAL, o), "%d opinion with them while it stands; +%d with nations who share the enemy. One at a time, one every 10 min" % [Game.DIPL_ENEMY, Game.DIPL_SHARED], true))
	if not game.is_sw(o):   # web: v106.js (no Flirt with Swamplings)
		gd.add_child(_act(o, "flirt", "flirt", "Flirt", game.flirt_why(o), "+%d opinion for %d min" % [DL.flirt.v, DL.flirt.dur / 60]))
	if game.is_sw():   # web: v105.js / v106.js Growl
		gd.add_child(_act(o, "growl", "growl", "Growl", game.growl_why(o), ("50%%: +%d or −%d opinion for %d min" % [DL.growl.v, DL.growl.v, DL.growl.dur / 60]) if game.is_sw(o) else ("They aren’t Swamplings: always −%d opinion for %d min" % [DL.growl.v, DL.growl.dur / 60])))
	gd.add_child(_act(o, "gift", "gift", "Gift", game.gift_why(o), "%d gold: +%d opinion for %d min" % [DL.gift.gold, DL.gift.v, DL.gift.dur / 60]))
	gd.add_child(_act(o, "bribe", "bribe", "Bribe", game.bribe_why(o), "%d gold: they attack a smaller nation" % DL.bribe.gold, false, bribe_o == o))
	if game.access_given(Game.LOCAL, o):
		gd.add_child(_act(o, "grant", "revoke", "Revoke access", "", "Their armies may no longer march through your land"))
	else:
		gd.add_child(_act(o, "grant", "access", "Offer access", game.grant_why(o), "Their armies may march through your land (they accept at %d or better)" % DL.offer))
	if game.access_given(o, Game.LOCAL):
		gd.add_child(_act(o, "giveback", "revoke", "Give back access", "", "You may march through their land; give it back"))
	else:
		gd.add_child(_act(o, "ask", "access", "Ask for access", game.ask_why(o), "Your armies march through their land"))
	gd.add_child(_act(o, "share", "contacts", "Request Share Contacts", game.share_why(o), "If they like you, you meet every nation they know"))
	if game.allied(Game.LOCAL, o):
		gd.add_child(_act(o, "ally", "ally", "End alliance", "", "%d-minute truce afterwards" % (int(game.W("allyTruce")) / 60)))
	else:
		gd.add_child(_act(o, "ally", "ally", "Alliance", game.ally_why(Game.LOCAL, o), "Needs +%d: vision, access, they defend each other" % DL.ally))
	if not game.is_sw():   # web: v105.js (Trade Networks for Realmlings and Woodlings)
		if game.pair_has(D.trade, Game.LOCAL, o) != null:
			gd.add_child(_act(o, "trade", "trade", "End Trade Network", "", "Stop trading"))
		else:
			gd.add_child(_act(o, "trade", "trade", "Trade Network", game.trade_why(Game.LOCAL, o), "Needs +%d and a shared border: +10%% Community / Trade Routes" % DL.trade))
	else:   # Organized Crime for Swamplings
		if game.pair_has(D.crime, Game.LOCAL, o) != null:
			gd.add_child(_act(o, "crime", "crime", "End Organized Crime", "", "Extra Thugs leave their dens 10 s later"))
		else:
			gd.add_child(_act(o, "crime", "crime", "Organized Crime", game.crime_why(Game.LOCAL, o), "Needs +%d: +1 Thug in every Thug Den, theirs and yours" % DL.crime))
	if D.spies.has(o):
		var sp: Dictionary = D.spies[o]
		var b := _act(o, "", "spy", "Spying…", "", "%s left" % game.fmt_left(sp.until - game.t))
		b.modulate.a = 0.8
		gd.add_child(b)
	else:
		gd.add_child(_act(o, "spy", "spy", "Spy", game.spy_why(o), "%d gold, %d min: maybe provinces or their army's power. 10%% caught" % [DL.spy.gold, DL.spy.dur / 60]))
	if not game.at_war(Game.LOCAL, o) and not game.allied(Game.LOCAL, o):
		var dc: Dictionary = game.W("declareCost")
		gd.add_child(_act(o, "declare", "war", "Declare war", game.declare_why(Game.LOCAL, o), "−%s. −200 opinion with them, for good" % UiKit.cost_line(dc), true))
		_cobs(v, o)
	if bribe_o == o:
		v.add_child(_sec("Bribe the %s (%d gold) to attack…" % [game.player_info(o).name, DL.bribe.gold]))
		var ts := game.bribe_targets(o)
		if ts.is_empty():
			v.add_child(_note("No smaller nation they can attack.", 13))
		for y in ts:
			var al := game.allies_of(y)
			var b := _plain_btn("%s  ·  %d provinces%s" % [game.player_info(y).name, game.provs_of(y).size(),
				(", allied with " + ", ".join(al.map(func(x): return "you" if x == Game.LOCAL else game.player_info(x).name))) if not al.is_empty() else ""], func():
				game.do("dx_act", ["bribe", o, y])
				bribe_o = 0
				key = "")
			b.icon = Art.nation_flag(game, y)
			b.expand_icon = false
			v.add_child(b)
	return v


# a diplomatic action: its picture, name, and why it can't be done or what it does (web: v105.js dxActBtn)
func _act(o: int, act: String, icon: String, name: String, why: String, ok: String, war := false, on := false) -> Button:
	if why == "":   # (0.47.9: what a mission's trigger prohibits)
		why = Scenario.lock_why(game, Game.LOCAL, o, Scenario.lock_of(game, Game.LOCAL, o, act))
	var b := Button.new()
	b.custom_minimum_size = Vector2(196, 58)
	b.focus_mode = Control.FOCUS_NONE
	b.tooltip_text = UiKit.wrap(why if why != "" else ok, 48)
	var bg := Color("#fff1b8") if on else (Color("#fbe3de") if war else Color.WHITE)
	for st in [["normal", bg], ["hover", bg.darkened(0.04)], ["pressed", bg.darkened(0.1)], ["focus", bg]]:
		var bx := UiKit.box(st[1], 5, 2 if on else 1, UiKit.INK if why == "" else LINE)
		bx.set_content_margin_all(4)
		b.add_theme_stylebox_override(st[0], bx)
	var h := HBoxContainer.new()
	h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	h.offset_left = 6
	h.offset_right = -6
	h.add_theme_constant_override("separation", 6)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(h)
	var ic := _texrect(32, 32)
	ic.texture = Hud.icon("icons/common/dx_%s.png" % icon)
	if why != "":
		ic.modulate.a = 0.45
	h.add_child(ic)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", -3)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(v)
	var n := UiKit.ink(15)
	n.text = name
	if why != "":
		n.add_theme_color_override("font_color", MUTED)
	v.add_child(n)
	var s := UiKit.ink(11)
	s.text = why if why != "" else ok
	s.add_theme_color_override("font_color", DOWN if why != "" else MUTED)
	s.clip_text = true
	s.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	s.custom_minimum_size = Vector2(140, 0)
	v.add_child(s)
	for c in [n, s]:
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if act != "":
		b.pressed.connect(func():
			if why != "":
				game.toast(why, true)
				return
			if act == "bribe":
				bribe_o = 0 if bribe_o == o else o
			elif act == "declare" and not _cob_list(o).is_empty():   # (0.47.17)
				game.do("declare_war_with", [o, _cob_list(o)])
				cobs.erase(o)
			else:
				game.do("dx_act", [act, o])
			key = "")
	return b


# ------------------------------------------------------------------ between other nations, news, the opinion tooltip

func _between() -> void:
	var D := game.dipl_state()
	var rows := []
	for w in game.wars:
		if w.get("parent") == null and w.a != Game.LOCAL and w.b != Game.LOCAL and (game.knows(w.a) or game.knows(w.b)):
			var kids := game.wars.filter(func(c): return c.get("parent") == w.id and c.get("proxy") != null and c.proxy != Game.LOCAL)
			rows.append([w.a, "⚔", w.b, _sgn(game.warscore(w, w.a)) + "".join(kids.map(func(c): return " · %s defends (exhaustion %d%%)" % [game.player_info(c.proxy).name, game.exhaustion_of(c)]))])
	for A in game.allies:
		if A.a != Game.LOCAL and A.b != Game.LOCAL and (game.knows(A.a) or game.knows(A.b)):
			rows.append([A.a, "allied with", A.b, ""])
	for k in ["trade", "crime"]:
		for P in D[k]:
			if P.a != Game.LOCAL and P.b != Game.LOCAL and (game.knows(P.a) or game.knows(P.b)):
				rows.append([P.a, "trades with" if k == "trade" else "deals with", P.b, ""])
	if rows.is_empty():
		return
	body.add_child(_sec("Between other nations"))
	for r in rows:
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 6)
		for part in [_dot(r[0]), _ink(game.player_info(r[0]).name, 14), _ink(r[1], 14, MUTED), _dot(r[2]), _ink(game.player_info(r[2]).name, 14), _ink(r[3], 14, MUTED)]:
			h.add_child(part)
		body.add_child(h)


# news of wars and peace between the nations you know (web: v105.js newsAdd, shown as flags there)
func _news() -> void:
	var D := game.dipl_state()
	if D.news.is_empty():
		return
	body.add_child(_sec("News"))
	for n in D.news:
		if n.has("text"):   # a message, proclamation or answer from another player
			body.add_child(_note("%s: %s" % [Game.fmt_time(n.t), n.text], 13))
			continue
		body.add_child(_note(("%s: the %s declared war on the %s" if n.kind == "war" else "%s: the %s and the %s made peace") % [Game.fmt_time(n.t), game.player_info(n.a).name, game.player_info(n.b).name], 13))


## 0.19: the opinion points beside the difficulty in a nation's title, e.g. " · Opinion +35"
func _opinion_word(o: int) -> String:
	var v := game.opinion(o, Game.LOCAL)
	return " · Opinion %s%d" % ["+" if v > 0 else "−" if v < 0 else "", absi(v)]


# web: v105.js the #dxTip tooltip
func _opinion_tip(o: int) -> Control:
	var parts := game.opinion_parts(o, Game.LOCAL)
	var tot := 0
	for p in parts:
		tot += int(p[1])
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	v.custom_minimum_size = Vector2(320, 0)
	var row := func(t: String, n, bold := false):
		var h := HBoxContainer.new()
		var l := UiKit.label(15 if bold else 14, Color("#faf1dc"), false)
		l.text = t
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(l)
		if n != null:
			var r := UiKit.label(15 if bold else 14, Color("#8fd18a") if n > 0 else (Color("#ff8f80") if n < 0 else Color("#faf1dc")), false)
			r.text = _sgn(n)
			h.add_child(r)
		v.add_child(h)
	row.call("The %s's opinion of you" % game.player_info(o).name, tot, true)
	if parts.is_empty():
		row.call("Nothing for or against you", null)
	for p in parts:
		row.call(str(p[0]), int(p[1]))
	var nt := UiKit.label(12, Color("#c9bfa8"), false)
	nt.text = "Alliance +%d · Trade / Crime +%d · Access above 0" % [Game.DIPL.ally, Game.DIPL.trade]
	v.add_child(nt)
	return v


# ------------------------------------------------------------------ small parts

static func _sgn(n) -> String:   # web: war.js sgn
	var r := roundi(float(n))
	return ("+" if r > 0 else ("−" if r < 0 else "")) + str(absi(r))


func _texrect(w: int, h: int) -> TextureRect:
	var t := TextureRect.new()
	t.custom_minimum_size = Vector2(w, h)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t


# a leader's portrait in an ink frame (web: .pt)
func _portrait(L, px: int) -> TextureRect:
	var t := _texrect(px, px)
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	Hud.pixel_rect(t)
	t.texture = Hud.leader_icon(L.id) if L != null else null
	Hud.frame_portrait(t)
	return t


func _dot(o: int) -> ColorRect:
	var c := ColorRect.new()
	c.color = Color(str(game.player_info(o).color))
	c.custom_minimum_size = Vector2(12, 12)
	c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return c


func _ink(t: String, size: int, col := UiKit.INK) -> Label:
	var l := UiKit.ink(size)
	l.text = t
	l.add_theme_color_override("font_color", col)
	return l


func _sec(t: String) -> Label:
	return _ink(t.to_upper(), 13, MUTED)


func _note(t: String, size: int) -> Label:
	var l := _ink(t, size, MUTED)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(300, 0)
	return l


func _plain_btn(t: String, f: Callable) -> Button:
	var b := UiKit.button(t, 15, f)
	b.focus_mode = Control.FOCUS_NONE
	for st in [["normal", Color.WHITE], ["hover", Color("#fff6d8")], ["pressed", Color("#efe6cf")], ["focus", Color.WHITE]]:
		var bx := UiKit.box(st[1], 4, 1, UiKit.INK)
		bx.content_margin_top = 4
		bx.content_margin_bottom = 4
		bx.content_margin_left = 10
		bx.content_margin_right = 10
		b.add_theme_stylebox_override(st[0], bx)
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(c, UiKit.INK)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	return b
