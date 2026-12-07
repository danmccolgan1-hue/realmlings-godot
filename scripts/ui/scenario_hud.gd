extends Control
class_name ScenarioHud
## 0.25.0: what a scenario game shows (Scenario's triggers and quests; the view only, it changes no rules but pausing
## the game, as the player can):
## - the objectives: Player 1's quests that aren't hidden, main ones first, on the left;
## - a trigger's notification: a pop-up with its speaker (a leader's portrait and name) and the quests, that pauses
##   the game until it is closed;
## - Victory or Defeat: a pop-up with the art (assets/art/ui/scenario_victory.png / scenario_defeat.png when they
##   are there; a placeholder until then), the game's stats, and Continue or End Game.

const ART := {"victory": "res://assets/art/ui/scenario_victory.png", "defeat": "res://assets/art/ui/scenario_defeat.png"}
const STATUS_TEXT := {"active": "", "completed": "✓ Done", "failed": "✗ Failed"}

var game: Game
var hud
var box: PanelContainer
var list: VBoxContainer
var end_panel: PanelContainer
var quest_key := ""
var pauses := 0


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
	visible = not g.scn.is_empty()
	if g.scn.is_empty():
		return
	g.on_scn = _on_event
	_fill_quests()
	if str(g.scn_run.get("result", "")) != "":   # (a loaded game that had ended: its pop-up again)
		_show_end(g.scn_run.result)


func _process(_dt: float) -> void:
	if visible and game != null and not game.scn_run.is_empty():
		_fill_quests()


## The objectives box (made again only when a quest's status changed).
func _fill_quests() -> void:
	var Q := Scenario.shown_quests(game)
	var key := str(Q.map(func(q): return [q.id, q.status]))
	if key == quest_key:
		return
	quest_key = key
	UiKit.clear(list)
	box.visible = not Q.is_empty()
	var kind := ""
	for q in Q:
		if q.kind != kind:
			kind = q.kind
			list.add_child(_label("Main quests" if kind == "main" else "Side quests", 15, Color("#7a4b14")))
		var done: bool = q.status != "active"
		var l := _label(("%s  %s" % [q.title, STATUS_TEXT.get(q.status, "")]).strip_edges(), 16, Color("#6b6355") if done else UiKit.INK)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size = Vector2(300, 0)
		l.tooltip_text = q.text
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
		"notify":
			_notify(ev)
		"end":
			_show_end(str(ev.result))


## A trigger's message: its speaker and the quests, the game paused until it is closed.
func _notify(ev: Dictionary) -> void:
	var pics := []
	var text := str(ev.text)
	var L = GameData.c("LEADERS").get(str(ev.speaker))
	if L != null:
		pics.append(Hud.leader_icon(str(ev.speaker)))
		text = "%s the %s:\n%s" % [L.name, L.title, text]
	var Q := Scenario.shown_quests(game).filter(func(q): return q.status == "active")
	if not Q.is_empty():
		text += "\n\n" + "\n".join(Q.map(func(q): return "• %s%s" % [q.title, (": " + q.text) if q.text != "" else ""]))
	pauses += 1
	game.paused = true
	var close := func(_id):
		pauses -= 1
		if pauses <= 0 and (end_panel == null or not end_panel.visible):
			pauses = 0
			game.paused = false
	var title := str(ev.title) if str(ev.title) != "" else str(game.scn.get("title", ""))
	var choices := [{"id": "ok", "label": "Continue", "why": null}]
	if hud.dialog.visible:
		hud.dialog_queue.append([title, text, choices, close, pics])
	else:
		hud.dialog.ask(title, text, choices, close, pics)


## Victory or Defeat: the art, the stats, Continue or End Game (the game waits, paused).
func _show_end(result: String) -> void:
	if end_panel:
		end_panel.queue_free()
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
		Progress.record_win(str(game.scn.get("id", "")), int(game.scn.get("version", 1)), game.t)
	var head := _label("Victory!" if win else "Defeat", 40, Color("#7a4b14") if win else Color("#7d2a22"))
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(head)
	v.add_child(_art(result))
	var sub := _label(str(game.scn.get("title", "")), 18, UiKit.INK)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(sub)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 24)
	var S: Dictionary = game.scn_run.stats
	var rows := [["Provinces", str(game.provs_of(Game.HOST).size())]]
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
		if not game.fallen:
			game.paused = false)
	bs.add_child(cont)
	var quit := Button.new()
	quit.text = "End Game"
	quit.pressed.connect(func():
		if hud.main:
			hud.main.to_main_menu())
	bs.add_child(quit)
	v.add_child(bs)
	end_panel.reset_size()
	var vp := get_viewport_rect().size
	end_panel.position = (vp - end_panel.get_combined_minimum_size()) / 2.0


## The Victory or Defeat picture: the artist's, or a placeholder.
func _art(result: String) -> Control:
	if ResourceLoader.exists(ART[result]):
		var tr := TextureRect.new()
		tr.texture = load(ART[result])
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.custom_minimum_size = Vector2(420, 200)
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
