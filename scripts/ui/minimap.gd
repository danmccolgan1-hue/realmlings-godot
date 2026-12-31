class_name Minimap
extends Control
## The whole island at a glance: explored land in its terrain colors, your provinces outlined in your color, your
## units as dots, raiders you can see in red, and the camera's view as a frame. Click or drag to look there.
## web: game.js #mini

const SIZE := Vector2(280, 210)
const FOG := Color("#2f3b55")

var game: Game
var map: MapView
var cam: Camera2D
var rect := Rect2()       # world bounds shown
var dragging := false


func setup(g: Game, m: MapView, c: Camera2D) -> void:
	game = g
	map = m
	cam = c
	custom_minimum_size = SIZE
	size = SIZE
	rect = map.bounds().grow(300)
	mouse_filter = Control.MOUSE_FILTER_STOP
	if togs == null:
		_build_toggles()


# --- the four toggles over the minimap: resources, province names, nation names, nation colors on the minimap.
# web: v78.js .mini-togs (TG_ICON, VIEW) ---

var togs: HBoxContainer
const TOGS := [["res", "Show or hide each province’s resources"], ["names", "Show each province’s name under its resources"],
	["realm", "Show nation names over their land"], ["miniColor", "Fill the minimap with each nation’s color"],
	["miniClaimed", "Hide the provinces no nation has claimed on the minimap"],
	["ownerShade", "Shade every province on the map in its owner’s color"],
	["search", "Find a province by typing its name (explored provinces only)"]]


func _build_toggles() -> void:
	togs = HBoxContainer.new()
	togs.add_theme_constant_override("separation", 6)
	togs.position = Vector2(-3, -44)
	add_child(togs)
	for t in TOGS:
		var b := Control.new()
		b.custom_minimum_size = Vector2(38, 38)
		b.tooltip_text = t[1]
		b.mouse_filter = Control.MOUSE_FILTER_STOP
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var key: String = t[0]
		b.draw.connect(_draw_toggle.bind(b, key))
		b.gui_input.connect(func(ev):
			if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
				if key == "search":   # 0.20.0: not a setting; opens or closes the search box
					_toggle_search()
					b.queue_redraw()
					b.accept_event()
					return
				Settings.view[key] = not Settings.view.get(key, false)
				Settings.save_all()
				b.queue_redraw()
				b.accept_event())
		togs.add_child(b)


func _draw_toggle(b: Control, key: String) -> void:
	var on: bool = (search_box != null and search_box.visible) if key == "search" else Settings.view.get(key, false)
	var r := Rect2(Vector2.ZERO, b.size)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("#ffc93c") if on else Color("#faf1dc")
	sb.border_color = UiKit.INK
	sb.set_border_width_all(1)
	sb.shadow_color = Color(0.08, 0.06, 0.1, 0.25)
	sb.shadow_size = 2
	b.draw_style_box(sb, r)
	var mod := Color.WHITE if on else Color(1, 1, 1, 0.35)
	var c := r.get_center()
	match key:
		"res":
			var sp = Art.get_sprite("icons", "common", "res_gold.png")
			if sp:
				b.draw_texture_rect(sp.tex, Rect2(c - Vector2(14, 14), Vector2(28, 28)), false, mod if on else Color(0.6, 0.6, 0.6, 0.35))
		"names":
			var hex := PackedVector2Array()
			for v in [[7, 3.5], [16.5, 2.8], [21.3, 10.2], [18.2, 19.4], [8.8, 21.2], [2.8, 13.6]]:
				hex.append(c + (Vector2(v[0], v[1]) - Vector2(12, 12)) * 1.2)
			b.draw_colored_polygon(hex, Color("#9bd95f") * mod if on else Color(0.62, 0.62, 0.62, 0.35))
			hex.append(hex[0])
			b.draw_polyline(hex, Color(UiKit.INK, mod.a), 2.0, true)
			b.draw_line(c + Vector2(-5, -1), c + Vector2(5.5, -1), Color(UiKit.INK, mod.a), 1.6)
			b.draw_line(c + Vector2(-5, 3), c + Vector2(2.5, 3), Color(UiKit.INK, mod.a), 1.6)
		"realm":
			var tex = Art.nation_flag(game, Game.LOCAL) if game else null
			if tex:
				b.draw_texture_rect(tex, Rect2(c - Vector2(14, 10), Vector2(28, 20)), false, mod if on else Color(0.6, 0.6, 0.6, 0.35))
		"miniColor":
			var q := Rect2(c - Vector2(11, 11), Vector2(22, 22))
			b.draw_rect(q, Color("#faf1dc"))
			# stripes from the left and bottom edges to the top and right ones: all inside the square
			for i in range(1, 8):
				var t0 := i * 5.5
				var a := q.position + (Vector2(0, t0) if t0 <= 22 else Vector2(t0 - 22, 22))
				var e := q.position + (Vector2(t0, 0) if t0 <= 22 else Vector2(22, t0 - 22))
				b.draw_line(a, e, Color("#c7362b", 1.0 if on else 0.35), 2.0)
			b.draw_rect(q, Color(UiKit.INK, mod.a), false, 2.0)
		"miniClaimed":   # a claimed province (a flag on it) beside an empty, dashed one
			var hx := func(o: Vector2) -> PackedVector2Array:
				var hh := PackedVector2Array()
				for k in 7:
					hh.append(o + Vector2(7.5, 0).rotated(TAU * k / 6.0 + PI / 6))
				return hh
			var h1: PackedVector2Array = hx.call(c + Vector2(-6, 2))
			b.draw_colored_polygon(h1, Color("#9bd95f") * mod if on else Color(0.62, 0.62, 0.62, 0.35))
			b.draw_polyline(h1, Color(UiKit.INK, mod.a), 1.6, true)
			b.draw_line(c + Vector2(-6, 2), c + Vector2(-6, -11), Color(UiKit.INK, mod.a), 1.6)
			b.draw_colored_polygon(PackedVector2Array([c + Vector2(-6, -11), c + Vector2(1, -8.5), c + Vector2(-6, -6)]), Color("#2f6fe0", mod.a))
			var h2: PackedVector2Array = hx.call(c + Vector2(7, 4))
			for k in 6:
				b.draw_line(h2[k], h2[k].lerp(h2[k + 1], 0.55), Color(UiKit.INK, mod.a * 0.8), 1.4)
		"ownerShade":   # 0.44.2: three provinces, each in a nation's color
			var hx2 := func(o: Vector2) -> PackedVector2Array:
				var hh := PackedVector2Array()
				for k in 7:
					hh.append(o + Vector2(7.0, 0).rotated(TAU * k / 6.0 + PI / 6))
				return hh
			for hk in [[Vector2(-6.5, -4), "#2f6fe0"], [Vector2(6.5, -4), "#c7362b"], [Vector2(0, 7), "#4fa83d"]]:
				var hp: PackedVector2Array = hx2.call(c + hk[0])
				b.draw_colored_polygon(hp, Color(hk[1]) if on else Color(0.62, 0.62, 0.62, 0.35))
				b.draw_polyline(hp, Color(UiKit.INK, mod.a), 1.4, true)
		"search":   # a magnifying glass
			var ink := Color(UiKit.INK, 1.0 if on else 0.45)
			b.draw_circle(c + Vector2(-3, -3), 8.0, Color("#bfe3f2", 1.0 if on else 0.4))
			b.draw_arc(c + Vector2(-3, -3), 8.0, 0, TAU, 24, ink, 2.4, true)
			b.draw_line(c + Vector2(3, 3), c + Vector2(10, 10), ink, 4.0, true)


# --- 0.20.0: find a province by its name. A box to the right of the toggles; the matches stand above it, best
# first. Only provinces you have explored are listed. Enter or a click looks at the province and selects it. ---

var search_box: Control
var search_edit: LineEdit
var search_list: VBoxContainer
var search_hits: Array = []


func _toggle_search() -> void:
	if search_box == null:
		_build_search()
	search_box.visible = not search_box.visible
	if search_box.visible:
		search_edit.text = ""
		_search_changed("")
		search_edit.grab_focus()
	else:
		search_edit.release_focus()
	if togs:
		for b in togs.get_children():
			b.queue_redraw()


func _build_search() -> void:
	search_box = Control.new()
	search_box.position = Vector2(togs.position.x + TOGS.size() * 44 + 6, -44)
	search_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	search_box.visible = false
	add_child(search_box)
	search_edit = LineEdit.new()
	search_edit.placeholder_text = "Province name…"
	search_edit.custom_minimum_size = Vector2(230, 38)
	search_edit.size = Vector2(230, 38)
	search_edit.add_theme_font_size_override("font_size", 18)
	search_box.add_child(search_edit)
	search_edit.text_changed.connect(_search_changed)
	search_edit.text_submitted.connect(func(_t):
		if not search_hits.is_empty():
			_search_go(search_hits[0]))
	search_edit.gui_input.connect(func(ev):
		if ev is InputEventKey and ev.pressed and ev.keycode == KEY_ESCAPE:
			_toggle_search()
			search_edit.accept_event())
	search_list = VBoxContainer.new()
	search_list.add_theme_constant_override("separation", 2)
	search_box.add_child(search_list)


func _search_changed(t: String) -> void:
	for ch in search_list.get_children():
		ch.queue_free()
	search_hits = []
	var q := t.strip_edges().to_lower()
	if q == "" or game == null:
		search_list.size = Vector2.ZERO
		return
	var starts: Array = []
	var inside: Array = []
	for p in game.explored:
		var n := game.prov_name(p)
		var ln := n.to_lower()
		if ln.begins_with(q):
			starts.append([n, p])
		elif ln.contains(q):
			inside.append([n, p])
	starts.sort()
	inside.sort()
	for h in (starts + inside).slice(0, 8):
		search_hits.append(h[1])
	if search_hits.is_empty():
		var l := Label.new()
		l.text = "No explored province by that name"
		l.add_theme_color_override("font_color", Color("#faf1dc"))
		l.add_theme_color_override("font_outline_color", UiKit.INK)
		l.add_theme_constant_override("outline_size", 4)
		search_list.add_child(l)
	for p in search_hits:
		var b := Button.new()
		var own := game.nation_of(p)
		b.text = game.prov_name(p) + ("  (" + game.player_info(own).name + ")" if own > 0 else "")
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(230, 30)
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(_search_go.bind(p))
		search_list.add_child(b)
	# the matches grow upward from the box
	search_list.reset_size()
	search_list.position = Vector2(0, -search_list.get_combined_minimum_size().y - 4)


func _search_go(p: int) -> void:
	var hud = get_parent()
	if hud and hud.has_method("look_at_prov"):
		hud.look_at_prov(p)
	_toggle_search()


func _to_mini(v: Vector2) -> Vector2:
	var k := minf(SIZE.x / rect.size.x, SIZE.y / rect.size.y)
	var off := (SIZE - rect.size * k) / 2
	return off + (v - rect.position) * k


func _to_world(p: Vector2) -> Vector2:
	var k := minf(SIZE.x / rect.size.x, SIZE.y / rect.size.y)
	var off := (SIZE - rect.size * k) / 2
	return rect.position + (p - off) / k


func _draw() -> void:
	if game == null:
		return
	# everything starts in the fog: no outline of the island, its coasts or its water until explored
	draw_rect(Rect2(Vector2.ZERO, SIZE), FOG)
	for i in map.polys.size():
		var known: bool = game.explored.has(i)
		if not known:
			continue
		if Settings.view.get("miniClaimed", false) and not game.buildings.has(i):   # only claimed provinces
			continue
		var pts := PackedVector2Array()
		for v in map.polys[i]:
			pts.append(_to_mini(v))
		var col := Color(MapLayers.ter_of(game.G, game, i)[0])
		if not game.visible.has(i):
			col = col.darkened(0.3)
		draw_colored_polygon(pts, col)
		if known and Settings.view.get("miniColor", false):   # each nation's land filled with its second color (0.17)
			var own := game.nation_of(i)
			if own > 0:
				draw_colored_polygon(pts, Color(game.secondary_of(own), 0.8))
	# one line around each nation's land, in its color: the borders between provinces of different owners and the
	# coasts of owned provinces (not every province's own outline)
	var V: Array = game.world.vertices
	for e in game.world.edges:
		var oa = game.buildings[e.a].owner if game.buildings.has(e.a) else 0
		var ob = game.buildings[e.b].owner if game.buildings.has(e.b) else 0
		if oa == ob:
			continue
		var a := _to_mini(Vector2(V[e.v[0]][0], V[e.v[0]][1]))
		var b := _to_mini(Vector2(V[e.v[1]][0], V[e.v[1]][1]))
		for o in [[oa, e.a], [ob, e.b]]:
			if o[0] and game.explored.has(o[1]):
				draw_line(a, b, Color(game.player_info(o[0]).color), 2.5, true)
	for p in game.buildings:
		if not game.explored.has(p):
			continue
		var c := Color(game.player_info(game.buildings[p].owner).color)
		for cs in game.world.provinces[p].coast:
			draw_line(_to_mini(Vector2(V[cs[0]][0], V[cs[0]][1])), _to_mini(Vector2(V[cs[1]][0], V[cs[1]][1])), c, 2.5, true)
	for u in game.units:
		if u.owner != Game.LOCAL and not game.visible.has(u.prov):
			continue
		# 0.47.17: each in its nation's color, rimmed in ink (yours in white); bandits and creatures bone
		var c := Color(game.player_info(Art.worn_by(u, u.owner)).color) if game.is_nation(Art.worn_by(u, u.owner)) else Color("#e9e2cf")
		var at := _to_mini(Vector2(u.x, u.y))
		var rr := 3.5 if u.kind == "army" else 2.5
		draw_circle(at, rr + 1.3, Color.WHITE if u.owner == Game.LOCAL else UiKit.INK)
		draw_circle(at, rr, c)
	_draw_pings()
	if cam:
		var vs := get_viewport().get_visible_rect().size / cam.zoom
		var a := _to_mini(cam.position - vs / 2)
		var b := _to_mini(cam.position + vs / 2)
		draw_rect(Rect2(a, b - a).intersection(Rect2(Vector2.ZERO, SIZE)), Color.WHITE, false, 2.0)
	# 2026-12-04: a frame that shows on the dark sea: ink, gold, ink (like the panels' pixel frames)
	draw_rect(Rect2(Vector2(1.5, 1.5), SIZE - Vector2(3, 3)), UiKit.INK, false, 3.0)
	draw_rect(Rect2(Vector2(4.5, 4.5), SIZE - Vector2(9, 9)), Color("#e8c547"), false, 3.0)
	draw_rect(Rect2(Vector2(7, 7), SIZE - Vector2(14, 14)), UiKit.INK, false, 2.0)


func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		dragging = ev.pressed
		if ev.pressed:
			cam.position = _to_world(ev.position)
		accept_event()
	elif ev is InputEventMouseMotion and dragging:
		cam.position = _to_world(ev.position)
		accept_event()


# --- 0.47.17: rings on the minimap where a battle is fought, a wall is torn down or a spell shakes the ground, as far as you
# can see it or it is yours ---
const PING := {"battle": ["#ff4b3a", 3.0], "wall": ["#ffb02e", 3.0], "spell": ["#c58bff", 0.0]}   # its color, and how often it comes again (0: once)
var pings := {}   # what it is of -> {"kind", "at", "t0", "next"}


## What there is to ping now: {key: [kind, where in the world]}.
func ping_sources() -> Dictionary:
	var out := {}
	for b in game.battles:
		if game.visible.has(b.prov) or b.get("start", {}).has(Game.LOCAL):
			var ic: Array = game.G.provs[b.prov].ic
			out["b%d" % b.prov] = ["battle", Vector2(ic[0], ic[1])]
	for a in game.units:
		if a.get("sieging") != null and a.get("battle") == null and game.walls.has(a.sieging) and game.troop_count(a) >= Game.SIEGE_MIN and (a.owner == Game.LOCAL or game.visible.has(a.prov)):
			var e: Dictionary = game.world.edges[int(a.sieging)]
			var V: Array = game.world.vertices
			out["w%d" % int(a.sieging)] = ["wall", (Vector2(V[e.v[0]][0], V[e.v[0]][1]) + Vector2(V[e.v[1]][0], V[e.v[1]][1])) / 2]
	for f in game.spell_fx:
		if f.kind in ["shock", "quake"] and (int(f.get("o", 0)) == Game.LOCAL or game.visible.has(f.prov) or game.visible.has(int(f.get("to", -1)))):
			out["s%s%.2f" % [f.prov, f.t0]] = ["spell", Vector2(f.at[0], f.at[1])]
	return out


func _step_pings() -> void:
	var now := Time.get_ticks_msec() / 1000.0
	var src := ping_sources()
	for k in src:
		if not pings.has(k):
			pings[k] = {"kind": src[k][0], "at": src[k][1], "t0": now}
		elif PING[src[k][0]][1] > 0 and now - pings[k].t0 >= PING[src[k][0]][1]:
			pings[k].t0 = now
	for k in pings.keys():
		if not src.has(k) and now - pings[k].t0 > 1.6:
			pings.erase(k)


func _draw_pings() -> void:
	var now := Time.get_ticks_msec() / 1000.0
	for k in pings:
		var P: Dictionary = pings[k]
		var at := _to_mini(P.at)
		var col := Color(PING[P.kind][0])
		for n in 2:   # two rings, one behind the other
			var f: float = (now - P.t0 - n * 0.35) / 1.2
			if f > 0.0 and f < 1.0:
				draw_arc(at, 3.0 + 17.0 * f, 0, TAU, 28, Color(UiKit.INK, (1.0 - f) * 0.8), 4.0, true)
				draw_arc(at, 3.0 + 17.0 * f, 0, TAU, 28, Color(col, 1.0 - f), 2.4, true)


func _process(_dt: float) -> void:
	if game:
		_step_pings()
		queue_redraw()
