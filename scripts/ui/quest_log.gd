class_name QuestLogWindow
extends Control
## The Quest Log (Godot only, docs/QUESTS_PLAN.md): every quest your nation has found, each with all its texts and
## how many of each relic you have. Open quests in gray, finished ones in green ("Complete"), lost ones in red
## ("Failed"). 0.41.0: laid out like Diplomacy: the list at the left of the screen, and clicking a quest opens its
## page to the right of it (its relics and texts). The relic icons (0.19.3): dim until found, a green check once it is
## in a Reliquary, a bag once a scouting unit carries it. The button under Diplomacy, or L. Views only.

const MUTED := Color("#6b6257")
const ACTIVE := Color("#6b6b70")
const DONE := Color("#2f8a3a")
const FAILED := Color("#b3261e")
const ORDER := {"active": 0, "done": 1, "failed": 2}

var game: Game
var hud
var win: Dictionary
var key := ""
var sel := ""   # 0.41.0: the quest whose page is open to the right ("" none)
var det: Dictionary


func setup(g: Game, h) -> void:
	game = g
	hud = h
	key = ""
	if not win.is_empty():
		hide()
		return
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	win = UiKit.window("Quest Log", 460, func(): hide())
	add_child(win.panel)
	det = UiKit.window("", 600, func():
		sel = ""
		key = "")
	add_child(det.panel)
	det.panel.hide()
	hide()


func toggle() -> void:
	if visible:
		hide()
	else:
		open()


func open() -> void:
	show()
	key = ""
	_refresh()
	_layout.call_deferred()


## 0.41.0: like Diplomacy: the list at the left of the screen, a quest's page to the right of it.
func _layout() -> void:
	if not is_inside_tree() or win.is_empty():
		return
	win.panel.reset_size()
	var vs := get_viewport_rect().size
	# 0.41.1: right under the Quest Log button, at the left; the quest's page beside it at the same height
	var top := 90.0
	var qb = hud.topbar.quest_btn if hud != null and hud.get("topbar") != null and is_instance_valid(hud.topbar.quest_btn) and hud.topbar.quest_btn.is_visible_in_tree() else null
	if qb != null:
		var r: Rect2 = qb.get_global_rect()
		win.panel.position = Vector2(r.position.x, minf(r.end.y + 8, maxf(top, vs.y - win.panel.size.y - 8)))
	else:
		win.panel.position = Vector2(16, clampf((vs.y - win.panel.size.y) / 2, top, maxf(top, vs.y - win.panel.size.y - 8)))
	if det.panel.visible:
		det.panel.reset_size()
		var x: float = win.panel.position.x + win.panel.size.x + 12
		det.panel.position = Vector2(minf(x, maxf(16, vs.x - det.panel.size.x - 16)), minf(win.panel.position.y, maxf(top, vs.y - det.panel.size.y - 8)))


func _process(_dt: float) -> void:
	if visible and game != null:
		_refresh()


## A relic's icon (null when it has none, as for Jailbreak's convicts). Marked "square" for the pop-ups' layout.
static func item_tex(id: String) -> Texture2D:
	var path := "res://assets/art/icons/common/item_%s.png" % Quests.icon_of(id)
	if not ResourceLoader.exists(path):
		return null
	var t: Texture2D = load(path)
	if t != null and not t.has_meta("square"):
		t.set_meta("square", true)
	return t


## A row of the quest's relic icons with their marks (see the class note).
func _icon_row(qid: String) -> Control:
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 6)
	row.add_theme_constant_override("v_separation", 6)
	for slot in Quests.icon_slots(game, game.ME, qid):
		var tex := item_tex(str(slot.item))
		var cell := Control.new()
		cell.custom_minimum_size = Vector2(44, 44)
		var nm := Quests.words(game, game.ME, Quests.item_name(str(slot.item))) if str(slot.item) != "_convict" else "A Convict"
		cell.tooltip_text = "%s: %s" % [nm, "in your Reliquary" if slot.got else "carried by one of your scouts, on its way to a Reliquary" if slot.carried else "not found yet"]
		cell.mouse_filter = Control.MOUSE_FILTER_PASS
		var got: bool = slot.got
		var carried: bool = slot.carried
		cell.draw.connect(func():
			var r := Rect2(Vector2.ZERO, cell.size)
			cell.draw_rect(r, Color("#efe3c4"))
			if tex != null:
				cell.draw_texture_rect(tex, r.grow(-3), false, Color.WHITE if got or carried else Color(1, 1, 1, 0.3))
			else:
				cell.draw_string(ThemeDB.fallback_font, Vector2(6, 30), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(UiKit.INK, 0.5 if not got else 1.0))
			cell.draw_rect(r, Color(UiKit.INK, 0.6), false, 1.5)
			if got:   # a green check over the icon
				var pts := PackedVector2Array([Vector2(10, 23), Vector2(19, 32), Vector2(35, 12)])
				cell.draw_polyline(pts, Color.WHITE, 7.0, true)
				cell.draw_polyline(pts, Color("#2f8a3a"), 4.0, true)
			elif carried:   # a little bag in the corner
				cell.draw_circle(Vector2(34, 34), 7.0, Color("#b07a2a"))
				cell.draw_arc(Vector2(34, 34), 7.0, 0, TAU, 16, UiKit.INK, 1.2, true)
				cell.draw_line(Vector2(31, 27), Vector2(37, 27), UiKit.INK, 1.5))
		row.add_child(cell)
	return row


## The quests in the order the log shows them: open ones first, then finished, then failed; oldest first in each.
static func entries(g: Game) -> Array:
	var L: Dictionary = g.quest_log
	var ids: Array = L.keys().filter(func(id): return not Quests.quiet(str(id)))
	ids.sort_custom(func(a, b):
		var sa: int = ORDER.get(L[a].state, 3)
		var sb: int = ORDER.get(L[b].state, 3)
		return sa < sb if sa != sb else float(L[a].t0) < float(L[b].t0))
	return ids


## Everything the log says about one quest (its texts in your race's words, and the relic counts).
static func body_text(g: Game, qid: String) -> String:
	var q: Dictionary = Quests.quest(qid)
	var st: Dictionary = g.quest_log[qid]
	var o: int = g.ME
	var parts := [str(q.text)]
	if q.has("part2") and int(st.get("part", 1)) == 2:
		var site := int(st.get("site", -1))
		parts.append(str(q.part2.text) + (("\nThe dig site is in %s." % g.prov_name(site)) if site >= 0 and st.state == "active" else ""))
	if st.state == "active":
		parts.append(Quests.goal_text(g, o, qid))
	elif st.state == "done":
		parts.append(str(q.done_text))
		parts.append(str(q.reward_text))
	else:
		parts.append("The %s finished it first." % g.player_info(int(st.get("by", 0))).name if st.get("by") != null else "Failed.")
	return Quests.words(g, o, "\n\n".join(parts))


## 0.19.7: the dig sites you have found (surveyed), in province order: [province, what, being dug].
func _sites() -> Array:
	var out := []
	for p in game.digs:
		if Quests.dig_seen(game, int(p)):
			var d: Dictionary = game.digs[p]
			out.append([int(p), "Fallen Star" if d.get("star", false) else "Quest dig site" if d.get("only") != null else "Dig site",
				game.units.any(func(v): return v.get("dig") != null and int(v.dig.prov) == int(p) and v.owner == Game.LOCAL)])
	out.sort_custom(func(a, b): return a[0] < b[0])
	return out


## One plain line a site, with a Go to button that looks at it (not folded, no texts).
func _site_rows(sites: Array) -> Control:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 3)
	var h := UiKit.ink(17)
	h.text = "Dig sites (%d)" % sites.size()
	v.add_child(h)
	for s in sites:
		var r := HBoxContainer.new()
		r.add_theme_constant_override("separation", 8)
		var l := UiKit.ink(15)
		l.text = "%s in %s%s" % [s[1], game.prov_name(s[0]), " · digging" if s[2] else ""]
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		r.add_child(l)
		var b := TopBar.paper_button("Go to", "", "Look at %s" % game.prov_name(s[0]), func(): hud.look_at_prov(s[0], false), 30.0)
		b.custom_minimum_size = Vector2(72, 30)
		b.add_theme_font_size_override("font_size", 14)
		r.add_child(b)
		v.add_child(r)
	return v


## 0.45.4: the scenario's own quests (main and side), as Player 1 sees them, by id.
func _scn_quests() -> Dictionary:
	var out := {}
	if not game.scn.is_empty():
		for q in Scenario.shown_quests(game):
			out["scn:" + str(q.id)] = q
	return out


func _refresh() -> void:
	var ids := entries(game)
	var sites := _sites()
	var SQ := _scn_quests()
	if sel != "" and not game.quest_log.has(sel) and not SQ.has(sel):
		sel = ""
	var k := str(ids) + sel + str(sites) + str(SQ) + str(ids.map(func(id): return [game.quest_log[id], Quests.icon_slots(game, game.ME, id)]))
	if k == key:
		return
	key = k
	UiKit.clear(win.body)
	if not sites.is_empty():
		win.body.add_child(_site_rows(sites))
	for kind in ["main", "side"]:   # (0.45.4: the scenario's main and side quests, above the relics' quests)
		var these := SQ.keys().filter(func(x): return SQ[x].kind == kind)
		if these.is_empty():
			continue
		var hd := UiKit.ink(17)
		hd.text = "Main quests" if kind == "main" else "Side quests"
		win.body.add_child(hd)
		var cv := VBoxContainer.new()
		cv.add_theme_constant_override("separation", 6)
		for x in these:
			cv.add_child(_scn_row(x, SQ[x]))
		win.body.add_child(cv)
	if ids.is_empty() and not SQ.is_empty():
		pass
	elif ids.is_empty():
		var l := UiKit.rich(16, 420)
		l.text = Quests.words(game, game.ME, "No quests yet. Your Wayfinders find relics by surveying and digging; picking one up starts its quest.")
		win.body.add_child(l)
	else:
		var scroll := ScrollContainer.new()
		scroll.custom_minimum_size = Vector2(430, mini(560, 16 + ids.size() * 56))
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		win.body.add_child(scroll)
		var col := VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.add_theme_constant_override("separation", 6)
		scroll.add_child(col)
		for qid in ids:
			col.add_child(_row(qid))
	_detail()
	_layout()


## 0.41.0: a quest's row in the list: arrow, title, how it stands, relics found; click it: its page opens to the right.
func _row(qid: String) -> Control:
	var st: Dictionary = game.quest_log[qid]
	var q: Dictionary = Quests.quest(qid)
	var on := sel == qid
	var colr: Color = DONE if st.state == "done" else FAILED if st.state == "failed" else ACTIVE
	var pc := PanelContainer.new()
	var bx := UiKit.box(Color("#fff1b8") if on else Color("#fbf6e8"), 6, 2 if on else 1, UiKit.INK if on else Color(UiKit.INK, 0.35))
	bx.set_content_margin_all(0)
	pc.add_theme_stylebox_override("panel", bx)
	var b := Button.new()
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, 48)
	b.pressed.connect(func():
		sel = "" if sel == qid else qid
		key = "")
	pc.add_child(b)
	var h := HBoxContainer.new()
	h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	h.offset_left = 10
	h.offset_right = -12
	h.add_theme_constant_override("separation", 8)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(h)
	var chev := UiKit.ink(18)
	chev.text = "◂" if on else "▸"
	chev.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(chev)
	var nm := UiKit.ink(17)
	nm.text = Quests.words(game, game.ME, str(q.title))
	nm.add_theme_color_override("font_color", colr)
	nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nm.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	nm.clip_text = true
	h.add_child(nm)
	var slots: Array = Quests.icon_slots(game, game.ME, qid)
	var mark := str(Quests.LOG_TEXT.get(st.state, ""))
	var right := UiKit.ink(14)
	right.text = mark if mark != "" else ("%d/%d" % [slots.filter(func(x): return x.got).size(), slots.size()]) if not slots.is_empty() else ""
	right.add_theme_color_override("font_color", colr)
	right.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(right)
	return pc


## 0.45.4: a scenario quest's row: its title in its state's color, and how it stands; click it for its page.
const SCN_STATE := {"active": "", "completed": "Complete", "failed": "Failed"}

func _scn_row(id: String, q: Dictionary) -> Control:
	var on := sel == id
	var colr: Color = DONE if q.status == "completed" else FAILED if q.status == "failed" else ACTIVE
	var pc := PanelContainer.new()
	var bx := UiKit.box(Color("#fff1b8") if on else Color("#fbf6e8"), 6, 2 if on else 1, UiKit.INK if on else Color(UiKit.INK, 0.35))
	bx.set_content_margin_all(0)
	pc.add_theme_stylebox_override("panel", bx)
	var b := Button.new()
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(430, 44)
	b.pressed.connect(func():
		sel = "" if sel == id else id
		key = "")
	pc.add_child(b)
	var h := HBoxContainer.new()
	h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	h.offset_left = 10
	h.offset_right = -12
	h.add_theme_constant_override("separation", 8)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(h)
	var chev := UiKit.ink(18)
	chev.text = "◂" if on else "▸"
	chev.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(chev)
	var nm := UiKit.ink(17)
	nm.text = str(q.title)
	nm.add_theme_color_override("font_color", colr)
	nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nm.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	nm.clip_text = true
	h.add_child(nm)
	var right := UiKit.ink(14)
	right.text = str(SCN_STATE.get(q.status, ""))
	right.add_theme_color_override("font_color", colr)
	right.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(right)
	return pc


## 0.41.0: the open quest's page: its relics (with their marks) and all its texts.
func _detail() -> void:
	if sel == "":
		det.panel.hide()
		return
	if sel.begins_with("scn:"):   # (0.45.4: a scenario quest: its title and text)
		var SQ := _scn_quests()
		var q0: Dictionary = SQ.get(sel, {})
		det.title.text = str(q0.get("title", "")) + (("   " + str(SCN_STATE.get(q0.get("status", ""), ""))) if SCN_STATE.get(q0.get("status", ""), "") != "" else "")
		UiKit.clear(det.body)
		var bt := UiKit.rich(15, 560)
		bt.text = ("Main quest" if q0.get("kind", "main") == "main" else "Side quest") + "\n\n" + str(q0.get("text", ""))
		det.body.add_child(bt)
		det.panel.show()
		_layout.call_deferred()
		return
	var st: Dictionary = game.quest_log[sel]
	var q: Dictionary = Quests.quest(sel)
	var colr: Color = DONE if st.state == "done" else FAILED if st.state == "failed" else ACTIVE
	var mark := str(Quests.LOG_TEXT.get(st.state, ""))
	det.title.text = Quests.words(game, game.ME, str(q.title)) + (("   " + mark) if mark != "" else "")
	det.title.add_theme_color_override("font_color", colr)
	UiKit.clear(det.body)
	var mv := VBoxContainer.new()
	mv.add_theme_constant_override("separation", 8)
	mv.add_child(_icon_row(sel))
	var body := UiKit.rich(15, 560)
	body.text = body_text(game, sel)
	body.add_theme_color_override("default_color", UiKit.INK if st.state == "active" else colr.darkened(0.2))
	mv.add_child(body)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(570, 0)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.add_child(mv)
	mv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	det.body.add_child(scroll)
	det.panel.show()
	scroll.custom_minimum_size.y = 200.0
	(func():   # (its text's height is known once laid out)
		if is_instance_valid(scroll) and is_instance_valid(mv):
			scroll.custom_minimum_size.y = minf(560, mv.get_combined_minimum_size().y + 4)
			_layout()).call_deferred()
