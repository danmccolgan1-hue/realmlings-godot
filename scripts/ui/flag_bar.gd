class_name FlagBar
extends HBoxContainer
## Notification flags: banners above the command card when something needs you (an idle research tree, Army
## Exhaustion, an open plot a free Mason could fill, something you can afford to upgrade, a quake, a truce running out,
## warscore at ±100, a war about to end in white peace, a spell ready, requests waiting, war news, being over the
## province limit). Left-click deals with it, right-click dismisses it until its reason goes away and comes back.
## web: flags.js with the v96, v98, v102, v105 and v106 wrappers of flagList and their click handlers.
## Views only: clicks go through the HUD and the Game's own actions.

const TRUCE_WARN := 30.0
const WAR_TIMER_SHOW := 30.0
const SPELL_FLAGS := [{"k": "graverob", "img": "sp_graverob", "school": "death", "mana": true},
	{"k": "trading", "img": "sp_trading", "school": "arcane", "mana": true}]   # (the Sacred Pyre's flag is the Swamplings')
const TREE_NAME := {"gov": "Government", "mil": "Military", "mag": "Magic"}
const TREE_IMG := {"gov": "government", "mil": "military", "mag": "magic"}

var game: Game
var hud
var ack := {}        # flag id -> true, or {instance key: true} for flags with several places (web: v102 flagAck)
var cycle := {}      # flag id -> index of the place the last click went to (web: v102 flagCycle)
var shown := []      # the flags on screen
var key := ""
var next_at := 0.0
var inst_cache := {}


func setup(g: Game, h) -> void:
	game = g
	hud = h
	ack.clear()
	cycle.clear()
	key = ""
	add_theme_constant_override("separation", 6)
	alignment = BoxContainer.ALIGNMENT_CENTER
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## The flags as the web game lists them, in its order. web: flagList and its wrappers
func flag_list() -> Array:
	var out := []
	var g := game
	# flags.js
	for tr in ["gov", "mil", "mag"]:
		var st: Dictionary = g.tech[tr]
		if st.tier and st.cur == null and not st.opts.is_empty():
			out.append({"id": "r-" + tr, "img": TREE_IMG[tr], "tip": "Research idle: pick a %s technology (left-click to open Research, right-click to dismiss)" % TREE_NAME[tr]})
	if g.exhaust > 0:
		out.append({"id": "exh", "img": "army_exhaustion", "warn": true, "n": g.exhaust, "tip": "Army Exhaustion %d/%d: you can’t feed your soldiers" % [g.exhaust, GameData.c("EXHAUST_MAX")]})
	if not _inst("plots").is_empty():
		out.append({"id": "plots", "img": "empty_plots", "tip": Races.an_fix("A %s is free and a building plot is open: left-click to go there, right-click to dismiss" % g.mason_word())})
	var ups := _inst("upg")
	if not ups.is_empty():
		out.append({"id": "upg", "img": "upgrade", "tip": "You can afford to upgrade %s in %s: left-click to go there, right-click to dismiss" % [_upg_what(ups[0]), g.prov_name(ups[0].p)]})
	for q in g.quakes:
		var nm: String = g.spell2_name(q.kind) if q.kind == "shock" else "Earthquake"
		out.append({"id": "quake:%d" % q.id, "img": "earthquake", "warn": true, "tip": "%s at %s: left-click to look, right-click to dismiss" % [nm, g.prov_name(q.from)], "label": "%s at %s" % [nm, g.prov_name(q.from)]})
	for o in g.nations:
		var left := g.truce_left(Game.LOCAL, o)
		if left > 0 and left <= TRUCE_WARN and g.alive_nation(o):
			out.append({"id": "truce:%d" % o, "img": "truce", "warn": true, "tip": "Your truce with the %s is ending soon: left-click to look at their land, right-click to dismiss" % g.player_info(o).name, "label": "Truce ending soon"})
	# v96: warscore at ±100, the white-peace timer
	for w in g.wars_of(Game.LOCAL):
		var o := Game.foe_of(w, Game.LOCAL)
		var s := g.warscore(w, Game.LOCAL)
		var left: float = Game.WAR_TIMER - (g.t - w.since)
		if absi(s) >= g.W("total"):
			out.append({"id": "peace100:%d" % w.id, "img": "peace", "n": ("+%d" if s > 0 else "−%d") % absi(s), "label": "Call for peace", "tip": ("Warscore +100 against the %s: call for peace and take what you want. Left-click to open Diplomacy" if s > 0 else "Warscore −100 against the %s: call for peace (surrender) before they take more. Left-click to open Diplomacy") % g.player_info(o).name})
		if left <= WAR_TIMER_SHOW and left > 0 and w.get("parent") == null and not Victory.crowns_on(g):   # (0.32.0: none in Capture All Crowns)
			out.append({"id": "wpt:%d" % w.id, "img": "wptimer", "warn": true, "n": ceili(left), "label": "White peace", "tip": "The war with the %s ends in white peace in %d s unless a peace deal is made. Left-click to open Diplomacy" % [g.player_info(o).name, ceili(left)]})
	# (0.44.15, Daniel: no "ready" flags for Grave Robbing, Interdimensional Trading or the Sacred Pyre: each caster
	# has his own cooldown now)
	# v102: right-clicked flags stay hidden until their reason goes away, or a new place for them turns up
	var ids := {}
	for f in out:
		ids[f.id] = true
	for id in ack.keys():
		if not ids.has(id) and id != "overlimit":   # (the province-limit flag comes later and keeps its own)
			ack.erase(id)
	out = out.filter(func(f):
		if not ack.has(f.id):
			return true
		var a = ack[f.id]
		if not (a is Dictionary):
			return false
		var cur := _inst(f.id).map(func(x): return x.key)
		if cur.any(func(k): return not a.has(k)):
			ack.erase(f.id)
			return true
		var still := {}
		for k in cur:
			still[k] = true
		ack[f.id] = still
		return false)
	# v105: requests waiting (all but the one on screen), news of other nations' wars
	if not g.dipl.is_empty():
		var D := g.dipl_state()
		var on_screen = null
		for r in D.reqs:
			if not r.min:
				on_screen = r
				break
		for r in D.reqs:
			if not is_same(r, on_screen):
				out.append({"id": "dxreq:%d" % r.id, "img": "dxreq", "warn": true, "label": Game.REQ_NAME[r.kind], "tip": "%s from the %s: left-click to answer (declined when the time runs out), right-click to decline" % [Game.REQ_NAME[r.kind], g.player_info(r.from).name]})
		var wars_n := []
		var peace_n := []
		for n in D.news:
			if n.has("text"):   # from another player (multiplayer): a message, a proclamation, an answer...
				var LB := {"msg": "Message", "procl": "Proclamation", "enemy": "Enemy", "growl": "Growl", "flirt": "Flirt", "gift": "Gift", "answer": "Answer", "access": "Access"}
				out.append({"id": "dxnews:%d" % n.id, "img": "dxwar" if n.kind == "enemy" else "dxreq" if n.kind in ["msg", "procl"] else "dxpeace",
					"label": LB.get(n.kind, "News"), "warn": n.kind == "enemy", "tip": "%s\nLeft-click to open Diplomacy, right-click to dismiss" % n.text})
				continue
			var war: bool = n.kind == "war"
			var bk: Array = (wars_n if war else peace_n)
			bk.append(n)
		# 0.40.1: one War flag and one Peace flag at most, for all the news of each (newest first in the tip);
		# dismissing it dismisses them all
		for war in [true, false]:
			var bk: Array = wars_n if war else peace_n
			if bk.is_empty():
				continue
			var lines := []
			for i in range(bk.size() - 1, -1, -1):
				var n: Dictionary = bk[i]
				lines.append(("The %s declared war on the %s." if war else "The %s and the %s made peace.") % [g.player_info(n.a).name, g.player_info(n.b).name])
			var nids: Array = bk.map(func(n): return str(n.id))
			var f := {"id": "dxnews:" + ",".join(nids), "img": "dxwar" if war else "dxpeace", "label": "War" if war else "Peace",
				"tip": "%s\nLeft-click for Diplomacy, right-click to dismiss" % "\n".join(lines.slice(0, 6) + ([("…and %d more" % (lines.size() - 6))] if lines.size() > 6 else []))}
			if bk.size() > 1:
				f.n = bk.size()
			out.append(f)
	# v106: over the province limit
	var over := g.over_limit()
	if over > 0 and not ack.has("overlimit"):
		var per: int = GameData.c("OVER_UPKEEP")
		out.append({"id": "overlimit", "img": "overlimit", "warn": true, "n": over, "label": "Over the limit",
			"tip": "Over your province limit: %d provinces, your forts hold %d. Each province over costs %d gold, %d wood and %d food upkeep (−%d of each now). Build or develop forts to hold more. Left-click for details, right-click to dismiss" % [g.provs_of(Game.LOCAL).size(), g.prov_limit(), per, per, per, over * per]})
	elif over <= 0:
		ack.erase("overlimit")
	# 2026-12-06: a Thug Den with room (web: v101.js flagList 'denroom')
	var rooms := den_rooms(g)
	if not rooms.is_empty():
		var free := 0
		for d in rooms:
			free += int(d.room)
		out.append({"id": "denroom", "img": "denroom", "label": "Thug Den has room",
			"tip": "%s room for %d more Thug%s. Left-click to select it, right-click to dismiss" % ["%d Thug Dens have" % rooms.size() if rooms.size() > 1 else "A Thug Den has", free, "s" if free > 1 else ""]})
	return out


## Your Thug Dens with room for another Thug, not occupied by an enemy: [{p, e}] (web: v101.js denRooms).
static func den_rooms(g: Game) -> Array:
	var out := []
	if not g.is_sw(Game.LOCAL):
		return out
	var ps: Array = g.extras.keys()
	ps.sort()
	for p in ps:
		if not g.buildings.has(p) or g.buildings[p].owner != Game.LOCAL or g.occ.has(p):
			continue
		var coming := 0   # (0.44.0: Thugs in training here fill the room first: no flag for room that is spoken for)
		for q in g.queues.get("market:%d" % p, []):
			if q.kind == Game.THUG:
				coming += 1
		for e in g.extras[p]:
			if e.type != "market":
				continue
			var room: int = g.den_cap(Game.LOCAL) - int(e.get("thugs", 0))
			var taken := mini(room, coming)
			coming -= taken
			if room - taken > 0:
				out.append({"p": p, "e": e, "room": room - taken})
	return out


func _upg_what(u: Dictionary) -> String:
	if u.part == "settlement":
		return "the outpost (to a Fort)"
	var e = _extra(u.p, u.part)
	var d: Dictionary = game.BUILD_DEFS[e.type]
	var lv: int = e.get("level", 1)
	return "the %s (to a %s)" % [d.levels[lv - 1], d.levels[lv]]


func _extra(p: int, part: String):
	var slot := int(part.split("@")[1])
	for e in game.extras_in(p):
		if e.slot == slot:
			return e
	return null


## The places a flag can take you, each with a key (web: v102 FLAG_INST, refreshed at most once a second)
func _inst(id: String, fresh := false) -> Array:
	if id != "plots" and id != "upg":
		return []
	var now := Time.get_ticks_msec() / 1000.0
	if not fresh and inst_cache.has(id) and now - inst_cache[id].t < 1.0:
		return inst_cache[id].list
	var list := []
	if id == "plots":
		for p in game.open_plots():
			list.append({"key": "%d@%d" % [p, game.free_plot(p)], "p": p})
	else:
		for u in game.all_upgradable():
			list.append({"key": "%d|%s" % [u.p, u.part], "p": u.p, "part": u.part})
	inst_cache[id] = {"t": now, "list": list}
	return list


func _process(_dt: float) -> void:
	if game == null or not is_visible_in_tree():
		return
	var now := Time.get_ticks_msec() / 1000.0
	if now < next_at:
		return
	next_at = now + 0.25
	var list := flag_list()
	var k := "|".join(list.map(func(f): return f.id + str(f.get("n", ""))))
	if k == key:
		return
	key = k
	shown = list
	for c in get_children():
		c.queue_free()
	for f in list:
		add_child(_flag_button(f))


## 0.47.23 (Daniel): a banner that flutters like the small flags on the map: the cloth's rows shift by whole pixels, more
## and more toward the hem, while its bar hangs still. Pure look.
class Cloth extends Control:
	const BAR := 0.19      # (the part at the top that hangs still)
	const SWAY := 2.6      # (how far the hem goes, in pixels)
	var texture: Texture2D = null
	var phase := 0.0
	var _step := -1

	func _process(_d: float) -> void:
		var s := int(Time.get_ticks_msec() / 60.0)   # (about 16 steps a second)
		if s != _step:
			_step = s
			queue_redraw()

	func _draw() -> void:
		if texture == null:
			return
		var ts := texture.get_size()
		var k := size.y / 80.0
		var t := _step * 0.06 * 1.25 + phase   # (0.47.23, Daniel: a quarter as fast as the flags on the map)
		var y := 0
		while y < 80:
			var dx := _dx(y, t)
			var e := y + 1
			while e < 80 and _dx(e, t) == dx:
				e += 1
			draw_texture_rect_region(texture, Rect2(dx * k, y * k, size.x, (e - y) * k), Rect2(0, y * ts.y / 80.0, ts.x, (e - y) * ts.y / 80.0))
			y = e

	func _dx(y: int, t: float) -> float:
		var f := (y / 80.0 - BAR) / (1.0 - BAR)
		return 0.0 if f <= 0.0 else roundf(sin(t - f * 5.0) * SWAY * sqrt(f))


func _flag_button(f: Dictionary) -> Control:
	# web: flags.js .nf: a 52 × 65 banner (0.47.21: Daniel's, 64 × 80 pixels shown one to one; 0.47.23: its cloth flutters),
	# a count in a sun-yellow disc, a label on paper under it, a soft glow (red for warnings)
	var b := Button.new()
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	b.tooltip_text = UiKit.wrap(f.tip)
	var W := 64.0
	var H := 80.0
	b.custom_minimum_size = Vector2(W + (34.0 if f.get("label") else 0.0), H + (26.0 if f.get("label") else 0.0))
	var sp = Art.get_sprite("flags", "common", "flag_%s.png" % f.img)
	var swing := Control.new()   # turns about the top of the pole
	swing.mouse_filter = Control.MOUSE_FILTER_IGNORE
	swing.size = Vector2(W, H)
	swing.position = Vector2((b.custom_minimum_size.x - W) / 2, 0)
	swing.pivot_offset = Vector2(W / 2, H * 0.08)
	b.add_child(swing)
	var glow := Cloth.new()   # the glow: the banner again, blurred by scale and tinted
	glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	glow.size = Vector2(W + 8, H + 8)
	glow.position = Vector2(-4, -4)
	glow.modulate = Color("#ff6b5b", 0.55) if f.get("warn") else Color("#ffc93c", 0.45)
	var pic := Cloth.new()
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pic.size = Vector2(W, H)
	pic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	glow.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if sp:
		pic.texture = sp.tex
		glow.texture = sp.tex
	pic.phase = float(absi(hash(str(f.id))) % 100) / 16.0   # (not all in step)
	glow.phase = pic.phase
	swing.add_child(glow)
	swing.add_child(pic)
	if f.has("n"):
		var badge := Label.new()
		badge.text = str(f.n)
		badge.add_theme_font_size_override("font_size", 14)
		badge.add_theme_color_override("font_color", UiKit.INK)
		badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var bs := StyleBoxFlat.new()
		bs.bg_color = Color("#ffc93c")
		bs.border_color = UiKit.INK
		bs.set_border_width_all(2)
		bs.set_corner_radius_all(12)
		bs.content_margin_left = 5
		bs.content_margin_right = 5
		badge.add_theme_stylebox_override("normal", bs)
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		badge.position = Vector2(W - 14, H - 34)
		swing.add_child(badge)
	if f.get("label"):
		var l := Label.new()
		l.text = f.label
		l.add_theme_font_size_override("font_size", 13)
		l.add_theme_color_override("font_color", UiKit.INK)
		l.add_theme_stylebox_override("normal", TopBar.paper(2, 1))
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size = Vector2(b.custom_minimum_size.x, 0)
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		l.position = Vector2(0, H + 2)
		b.add_child(l)
	var gt := glow.create_tween().set_loops()
	gt.tween_property(glow, "modulate:a", 0.0, 0.65 if f.get("warn") else 1.3)
	gt.tween_property(glow, "modulate:a", 0.55 if f.get("warn") else 0.45, 0.65 if f.get("warn") else 1.3)
	var id: String = f.id
	b.gui_input.connect(func(ev):
		if ev is InputEventMouseButton and ev.pressed:
			if ev.button_index == MOUSE_BUTTON_LEFT:
				click(id)
				b.accept_event()
			elif ev.button_index == MOUSE_BUTTON_RIGHT:
				dismiss(id)
				b.accept_event())
	return b


## Right-click: every flag of the same kind goes away until its reason does (web: flags.js / v102 / v105 contextmenu)
func dismiss(id: String) -> void:
	var type := id.split(":")[0]
	if id.begins_with("dxreq:"):
		for r in game.dipl_state().reqs:
			if "dxreq:%d" % r.id == id:
				game.do("answer_request", [r, false])
				break
	elif id.begins_with("dxnews:"):
		for nid in id.split(":")[1].split(","):   # (0.40.1: a flag can stand for several)
			game.do("dismiss_news", [int(nid)])
	elif id.begins_with("quake:"):
		game.do("dismiss_quake", [int(id.split(":")[1])])
	else:
		for f in shown + [{"id": id}]:
			if f.id.split(":")[0] != type:
				continue
			if f.id == "plots" or f.id == "upg":
				var keys := {}
				for x in _inst(f.id, true):
					keys[x.key] = true
				ack[f.id] = keys
			else:
				ack[f.id] = true
	key = ""
	next_at = 0.0


## Left-click (web: the flags' click handlers)
func click(id: String) -> void:
	var g := game
	key = ""
	next_at = 0.0
	if id.begins_with("r-"):
		if not hud.research.visible:
			hud.toggle_research()
	elif id == "exh":
		hud.add_toast("Army Exhaustion %d/%d: keep food income above zero so you can feed your army. At %d the whole army deserts." % [g.exhaust, GameData.c("EXHAUST_MAX"), GameData.c("EXHAUST_MAX")], true)
	elif id == "plots" or id == "upg":
		var list := _inst(id, true)
		if list.is_empty():
			return
		var i: int = (cycle.get(id, -1) + 1) % list.size()
		cycle[id] = i
		var it: Dictionary = list[i]
		hud.look_at_prov(it.p, true)
		if id == "upg":   # 0.19: each building in turn, selected, not just its province
			hud.select_province(it.p, str(it.part))
			if str(it.part) != "settlement" and hud.cam:
				var e = _extra(it.p, str(it.part))
				if e != null:
					var o: Array = g.bslot_of(it.p, e.slot)
					hud.cam.position += Vector2(o[0], o[1])
			hud.add_toast("%s%s in %s." % [("%d of %d: " % [i + 1, list.size()]) if list.size() > 1 else "", _upg_what(it).capitalize().substr(0, 1) + _upg_what(it).substr(1), g.prov_name(it.p)])
		elif list.size() > 1:
			hud.add_toast("%d of %d: click the flag again for the next one." % [i + 1, list.size()])
	elif id.begins_with("quake:"):
		for q in g.quakes:
			if "quake:%d" % q.id == id:
				hud.look_at_prov(q.from, false)
	elif id.begins_with("truce:"):
		hud.focus_nation(int(id.split(":")[1]))
	elif id.begins_with("peace100:") or id.begins_with("wpt:"):
		hud.diplomacy.open()
	elif id.begins_with("spell:"):
		var k := id.split(":")[1]
		for F in SPELL_FLAGS:
			if F.k == k:
				var c = g.ready_caster(k, F.mana)
				if c != null:
					hud.focus_unit(c)
	elif id.begins_with("dxreq:"):
		var D := g.dipl_state()
		var pick = null
		for r in D.reqs:
			if "dxreq:%d" % r.id == id:
				pick = r
		if pick == null:
			return
		g.do("show_request", [pick.id, true])
	elif id.begins_with("dxnews:"):
		for nid in id.split(":")[1].split(","):
			g.do("dismiss_news", [int(nid)])
		hud.diplomacy.open()
	elif id == "denroom":   # (web: v101.js: look at the first den with room and select it)
		var rooms := den_rooms(g)
		if rooms.is_empty():
			return
		var i: int = (cycle.get(id, -1) + 1) % rooms.size()
		cycle[id] = i
		var d: Dictionary = rooms[i]
		hud.set_selection([])
		hud.look_at_prov(d.p, true)
		hud.select_province(d.p, "market@%d" % int(d.e.slot))
	elif id == "overlimit":
		var n := g.over_limit()
		var per: int = GameData.c("OVER_UPKEEP")
		hud.add_toast("You hold %d provinces and your forts hold %d: %d over the limit, −%d gold, wood and food every 10 s. Build forts, research administration or develop your forts to hold more." % [g.provs_of(Game.LOCAL).size(), g.prov_limit(), n, n * per], true)
