extends Control
class_name ScenarioHud
## 0.25.0: what a scenario game shows (Scenario's triggers and quests; the view only, it changes no rules but pausing
## the game, as the player can):
## - the objectives: Player 1's quests that aren't hidden, main ones first, on the left (not in a campaign mission);
## - a trigger's notification: a pop-up with its speaker (a leader's portrait and name), that pauses
##   the game until it is closed;
## - Victory or Defeat: a pop-up with the art (assets/art/ui/scenario_victory.png / scenario_defeat.png when they
##   are there; a placeholder until then), the game's stats, and Continue or End Game.

const ART := {"victory": "res://assets/art/ui/scenario_victory.png", "defeat": "res://assets/art/ui/defeat.png"}
const STATUS_TEXT := {"active": "", "completed": "✓ Done", "failed": "✗ Failed"}

var game: Game
var hud
var box: PanelContainer
var list: VBoxContainer
var end_panel: PanelContainer
var quest_key := ""
var pauses := 0
var vic_label: Label      # 0.29.0: a victory condition's line (Victory.status_text), in the objectives box
var vic_shown := false    # 0.29.0: this seat's end card came up
var scn_dir := Scenario.DIR   # (tests point it elsewhere)
var win_kept := false     # 0.47.0: this game's win is in the profile


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	box = PanelContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.position = Vector2(12, 190)   # (on the left, under the two buttons: the roster has the top right)
	box.custom_minimum_size = Vector2(320, 0)
	var st := TopBar.paper(6, 2)
	box.add_theme_stylebox_override("panel", st)
	add_child(box)
	list = VBoxContainer.new()
	list.add_theme_constant_override("separation", 4)
	box.add_child(list)
	hide()


func setup(g: Game, h) -> void:
	game = g
	hud = h
	pauses = 0
	quest_key = ""
	if end_panel:
		end_panel.queue_free()
		end_panel = null
	vic_shown = false
	win_kept = false
	visible = not g.scn.is_empty() or not g.vic.is_empty()
	if vic_label:
		vic_label.queue_free()
		vic_label = null
	if not g.vic.is_empty():   # (0.29.0: a victory condition: its line in the box; its card in _process)
		UiKit.clear(list)
		vic_label = _label("", 17, UiKit.INK)
		list.add_child(vic_label)
		box.visible = true
	if g.scn.is_empty():
		return
	g.on_scn = _on_event
	_fill_quests()
	if str(g.scn_run.get("result", "")) != "":   # (a loaded game that had ended: its pop-up again)
		_show_end(g.scn_run.result)
	for ev in g.scn_run.get("asking", []):   # (0.47.6: a choice still waiting for its answer when the game was saved)
		_on_event.call_deferred(ev)


func _process(_dt: float) -> void:
	if visible and hud != null and hud.topbar != null and hud.topbar.left_col != null:   # (0.29.0: under the top-left buttons, however many)
		var lc: VBoxContainer = hud.topbar.left_col
		box.position.y = maxf(190.0, lc.position.y + lc.size.y + 10)
	if game != null and not win_kept and Scenario.test_play == "" and Scenario.victory_sure(game):
		win_kept = true   # (0.47.0: kept as soon as the victory trigger fires, so leaving before the card still opens the next mission)
		Progress.record_win(str(game.scn.get("id", "")), int(game.scn.get("version", 1)), game.t, game.scn_run.get("choices", {}))
	if visible and game != null and not game.scn_run.is_empty():
		_fill_quests()
	if visible and game != null and not game.vic.is_empty():
		var me: int = game.view_seat
		if vic_label:
			vic_label.text = Victory.status_text(game, me)
		if not vic_shown and game.vic.results.has(me):
			vic_shown = true
			_show_vic(me)


## 0.29.0: a victory condition's card for player me: Victory, Defeat or (Timed Game) their place, with the ranking.
func _show_vic(me: int) -> void:
	var V: Dictionary = game.vic
	var res: String = V.results[me]
	var head := "Victory!" if res == "victory" else "Defeat" if res == "defeat" else ""
	var rows := []
	if res == "rank":
		for r in V.ranks:
			if r[0] == me:
				head = "%s place" % Victory.ordinal(r[2])
				res = "victory" if r[2] == 1 else "defeat"
		for r in V.ranks:
			rows.append([Victory.ordinal(r[2]), str(game.player_info(r[0]).name) + ("  (you)" if r[0] == me else ""), "%d province%s" % [r[1], "" if r[1] == 1 else "s"]])
	var sub := "%s · %s" % [Victory.mode_name(V.mode), V.why]
	if str(V.mode) == "boss" and V.get("boss_kills", {}).size() > 0:   # 0.40.0: each boss and who slew it, a line each
		sub = "%s · All the bosses are slain." % Victory.mode_name(V.mode)
		var by := {}
		for b in V.bosses:
			if V.boss_kills.has(b):
				var o := int(V.boss_kills[b])
				by[o] = true
				rows.append([str(GameData.c("BOSSES")[b].name) + ":", str(game.player_info(o).name) + ("  (you)" if o == me else ""), ""])
		if res == "victory" and by.size() == 1 and by.has(me) and V.boss_kills.size() == V.bosses.size():
			head = "Ultimate Victory!"   # (one nation slew every boss)
	_show_end(res, head, sub, V.stats.get(me, Victory.new_stats()), rows, game.provs_of(me).size())


## The objectives box (made again only when a quest's status changed).
func _fill_quests() -> void:
	var Q := Scenario.shown_quests(game)
	var key := str(Q.map(func(q): return [q.id, q.status]))
	if key == quest_key:
		return
	quest_key = key
	UiKit.clear(list)
	box.visible = not Q.is_empty()
	if str(game.scn.get("kind", "")) == "campaign":   # (0.47.9: a campaign mission's quests are in the Quest Log only)
		box.visible = false
		return
	var kind := ""
	for q in Q:
		if q.kind != kind:
			kind = q.kind
			list.add_child(_label("Main quests" if kind == "main" else "Side quests", 15, Color("#7a4b14")))
		var done: bool = q.status != "active"
		var l := _label(("%s  %s" % [CodexWindow.link_plain(q.title), STATUS_TEXT.get(q.status, "")]).strip_edges(), 16, Color("#6b6355") if done else UiKit.INK)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size = Vector2(300, 0)
		l.tooltip_text = CodexWindow.link_plain(q.text)
		l.mouse_filter = Control.MOUSE_FILTER_PASS
		list.add_child(l)


func _label(t: String, size: int, col: Color) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	return l


func _on_event(ev: Dictionary) -> void:
	match str(ev.kind):
		"notify", "ask":
			_notify(ev)
		"sound":   # (0.47.15)
			Sound.play_mission(str(ev.what))
		"end":
			_show_end(str(ev.result))


## 0.45.4: the color a speaker's words come in, by race (a leader's own "say" color comes first).
const SAY_COLOR := {"realm": "#5aa0ff", "swamp": "#8fd16a", "wood": "#c79bf2"}

## 0.45.7: a speaker talks in the color of the nation they lead in this game; a leader who leads none uses their
## own "say" color, else their race's.
func _say_color(id: String, L: Dictionary) -> Color:
	return say_color(game, id, L)


## (static, for the mission briefing too; g may be null: then the leader's own color, else their race's)
static func say_color(g, id: String, L: Dictionary) -> Color:
	var who := []
	if g != null:
		if g.leader == id:
			who.append(g.ME)
		for o in g.nations:
			if str(g.nations[o].get("leader", "")) == id:
				who.append(o)
		for o in g.seat_ids():
			if o != g.ME and g.in_seat(o, func(): return g.leader) == id:
				who.append(o)
	if not who.is_empty():
		var pi = g.player_info(who[0])
		if pi != null and str(pi.get("color", "")) != "":
			return Color(str(pi.color))
	return Color(str(L.get("say", SAY_COLOR.get(str(L.get("race", "realm")), "#5aa0ff"))))


## A trigger's message with its speaker, the game paused until it is closed (0.47.9: without the quests under it).
func _notify(ev: Dictionary) -> void:
	var pics := []
	var text := str(ev.text)
	var speech := {}
	var L = GameData.c("LEADERS").get(str(ev.speaker))
	if L != null:
		pics.append(Hud.leader_icon(str(ev.speaker)))
		# (0.45.4: the speaker's words come one at a time, bold in the speaker's color with a thin black outline)
		speech = {"name": str(L.full) if L.get("campaign", false) else "%s the %s" % [L.name, L.title], "words": text,
			"color": _say_color(str(ev.speaker), L), "pitch": 0.92 if str(L.get("sex", "m")) == "m" else 1.12}
	var g := game
	var ask: bool = str(ev.kind) == "ask"   # (0.47.6: a choice: its answers in place of Continue)
	if speech.is_empty():   # (0.47.6: links work without a speaker too)
		text = CodexWindow.link_bbcode(text)
	pauses += 1
	game.paused = true
	var close := func(id):
		if game != g:
			return
		pauses -= 1
		if ask and not ev.answers.any(func(a): return a[0] == id):   # (closed without an answer: it asks again)
			if g.scn_run.get("asking", []).any(func(x): return x.what == ev.what):
				_notify.call_deferred(ev)
			return
		if ask:
			g.do("scenario_choice", [str(ev.what), id])
		if pauses <= 0 and (end_panel == null or not end_panel.visible):
			pauses = 0
			game.paused = false
	var title := str(ev.title) if str(ev.title) != "" else str(game.scn.get("title", ""))
	var choices := [{"id": "ok", "label": "Continue", "why": null}]
	if ask:
		choices = ev.answers.map(func(a): return {"id": a[0], "label": a[1], "why": null, "must": true})
		for i in mini(choices.size(), ev.get("colors", []).size()):   # (0.47.11)
			choices[i].color = str(ev.colors[i])
	if hud.dialog.visible:
		hud.dialog_queue.append([title, text, choices, close, pics, speech])
	else:
		hud.dialog.ask(title, text, choices, close, pics, speech)


## Victory or Defeat: the art, the stats, Continue or End Game (the game waits, paused).
func _show_end(result: String, title := "", sub_text := "", stats := {}, ranking := [], provs := -1) -> void:
	if end_panel:
		end_panel.queue_free()
	var solo: bool = game.seats.size() <= 1 and not game.mp_game   # (0.29.0: a multiplayer game isn't paused for one player's card)
	if solo:
		game.paused = true
	end_panel = PanelContainer.new()
	end_panel.add_theme_stylebox_override("panel", TopBar.paper(16, 3))
	end_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(end_panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	end_panel.add_child(v)
	var win := result == "victory"
	if win and Scenario.test_play == "":   # (0.28.0: the profile remembers it; not the editor's Test Play)
		Progress.record_win(str(game.scn.get("id", "")), int(game.scn.get("version", 1)), game.t, game.scn_run.get("choices", {}))
	if win:   # (0.47.5: every Victory card, a mission's or a custom game's, with the theme of the race on its picture)
		Sound.play("victory_" + str(game.race(Game.LOCAL)))
	var head := _label(title if title != "" else ("Victory!" if win else "Defeat"), 40, Color("#7a4b14") if win else Color("#7d2a22"))
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(head)
	v.add_child(_art(result))
	var sub := _label(sub_text if sub_text != "" else str(game.scn.get("title", "")), 18, UiKit.INK)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub.custom_minimum_size = Vector2(420, 0)
	v.add_child(sub)
	if not ranking.is_empty():   # (0.29.0: a Timed Game's places)
		var rk := GridContainer.new()
		rk.columns = 3
		rk.add_theme_constant_override("h_separation", 20)
		for r in ranking:
			for j in 3:
				var c := _label(r[j], 17, UiKit.INK)
				if j == 2:
					c.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
				rk.add_child(c)
		var rc := CenterContainer.new()
		rc.add_child(rk)
		v.add_child(rc)
		v.add_child(HSeparator.new())
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 24)
	var S: Dictionary = stats if not stats.is_empty() else game.scn_run.stats
	var rows := [["Provinces", str(provs if provs >= 0 else game.provs_of(Game.HOST).size())]]
	for k in Scenario.RES:
		rows.append(["%s gathered" % k.capitalize(), str(int(S.gathered[k]))])
	for k in Scenario.RES:
		rows.append(["%s spent" % k.capitalize(), str(int(S.spent[k]))])
	rows.append(["Soldiers lost", str(int(S.deaths))])
	rows.append(["Enemies slain", str(int(S.kills))])
	rows.append(["Wars", str(int(S.wars))])
	rows.append(["Time", "%d:%02d" % [int(game.t) / 60, int(game.t) % 60]])
	for r in rows:
		grid.add_child(_label(r[0], 17, UiKit.INK))
		var x := _label(r[1], 17, UiKit.INK)
		x.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		grid.add_child(x)
	var gc := CenterContainer.new()
	gc.add_child(grid)
	v.add_child(gc)
	var bs := HBoxContainer.new()
	bs.alignment = BoxContainer.ALIGNMENT_CENTER
	bs.add_theme_constant_override("separation", 16)
	var cont := Button.new()
	cont.text = "Continue"
	cont.tooltip_text = "Keep playing this map"
	cont.pressed.connect(func():
		end_panel.hide()
		if solo and not game.fallen:
			game.paused = false)
	bs.add_child(cont)
	var quit := Button.new()
	# 0.47.3: a campaign mission won: on to the next one, when there is one (Test Play goes back to the editor instead)
	var next: Dictionary = Progress.next_mission(str(game.scn.get("id", "")), scn_dir) if win and not game.scn.is_empty() and Scenario.test_play == "" else {}
	quit.text = "End Game" if next.is_empty() else "Next Mission"
	quit.pressed.connect(func():
		if hud.main and next.is_empty():
			hud.main.to_main_menu()
		elif hud.main:
			hud.main.next_mission.call_deferred(str(next.path)))
	bs.add_child(quit)
	v.add_child(bs)
	end_panel.reset_size()
	var vp := get_viewport_rect().size
	end_panel.position = (vp - end_panel.get_combined_minimum_size()) / 2.0


## The Victory or Defeat picture: the artist's, or a placeholder.
func _art(result: String) -> Control:
	var path: String = ART[result]
	var race := str(game.race(Game.LOCAL)) if game != null and game.has_method("race") else ""
	if result == "victory" and ResourceLoader.exists("res://assets/art/ui/victory_%s.png" % race):   # (0.42.7: Daniel's art, by race)
		path = "res://assets/art/ui/victory_%s.png" % race
	if ResourceLoader.exists(path):
		var tr := TextureRect.new()
		tr.texture = load(path)
		tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.custom_minimum_size = Vector2(420, 360 if path.contains("victory_") or path.ends_with("defeat.png") else 200)
		return tr
	var c := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("#e9c46a") if result == "victory" else Color("#6d597a")
	c.add_theme_stylebox_override("panel", sb)
	c.custom_minimum_size = Vector2(420, 160)
	var cc := CenterContainer.new()
	c.add_child(cc)
	cc.add_child(_label("(%s art goes here)" % result.capitalize(), 16, Color(0, 0, 0, 0.55)))
	return c
