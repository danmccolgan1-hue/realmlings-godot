extends Node2D
## Entry point. Milestone 1 so far: pick a seed and a Realmling leader, then play the Practice island.
## Space: pause / play. Left-click: select a unit or a province. Right-click: send the selected unit there.
## Command card keys: q w e r / a s d f / z x c v / u i o p. T: research (with no unit selected).
## F5: quick save, F9: quick load; an autosave every 5 minutes of play.
## Drag with the left mouse to box-select your units; drag with the middle mouse (or the arrow keys, or the mouse at the
## screen's edge) to pan,
## wheel to zoom, Home: back to the capital. G: the Armory. Shift queues orders; Ctrl+right-click opens the survey /
## build menu. M: music on or off.
## Esc: close a window, or open the menu.

const SEED_WORDS := ["ember", "oak", "river", "banner", "moss", "crown", "lantern", "stone", "harbor", "thistle", "kettle", "saffron"]

var map: MapView
var cam: Camera2D
var hud: Hud
var menu: StartScreen        # the title card and the New Game page
var shot_slots := []        # (pictures: --world=moderate,easy… sets the opponent slots)
## the menu's status line (0.35.2: read from the menu each time: its pages are made again when the profile
## changes, and a line kept from before was freed: "Invalid assignment ... previously freed" on Start Game)
var status: Label:
	get:
		return menu.status if menu != null else null
var thread: Thread
var game: Game
var dragging := false
var drag_moved := 0.0
var drag_btn := 0
var drag_from := Vector2.ZERO   # where a drag started (screen)
var box_on := false             # a left drag draws a selection box (web: game.js #box, finishBox)
var sound: Sound
var menu_settings: SettingsWindow
var patch_notes: PatchNotes
var recordings: RecordingsWindow
var replay: Replay
var replay_hud: ReplayHud
var lock: Lockstep              # a multiplayer game's lockstep (null in a single-player game)
var mp_panel: MpPanel
var server: MpServer            # --server: this copy is the dedicated server (no window, no player)
var loading: LoadingScreen      # 0.19.3: the screen while a game is being built


func _soak_menu(secs: float) -> void:
	for i in 5:
		await get_tree().process_frame
	if OS.get_cmdline_user_args().has("--rebuild"):   # (as after switching profile: the menu's pages made again)
		menu._rebuild_all()
		for i in 3:
			await get_tree().process_frame
	menu.start_game()
	while game == null or not game.started or (loading != null and loading.visible):
		await get_tree().process_frame
	game.paused = false
	var until := Time.get_ticks_msec() + int(secs * 1000.0)
	while Time.get_ticks_msec() < until:
		await get_tree().process_frame
	print("SOAK done at game time %.0f s" % game.t)
	get_tree().quit()


func _ready() -> void:
	if OS.get_cmdline_user_args().has("--server"):   # the dedicated server (docs/SERVER.md): no window, no player
		Engine.max_fps = 60   # (a window-less copy would otherwise spin as fast as it can)
		set_process(false)
		set_process_unhandled_input(false)
		server = MpServer.new()
		add_child(server)
		return
	if OS.get_cmdline_user_args().has("--briefing") and Scenario.test_play == "" and ResourceLoader.exists("res://scenes/briefing_editor.tscn"):
		get_tree().change_scene_to_file.call_deferred("res://scenes/briefing_editor.tscn")   # 0.46.0 (developers only): the Briefing Editor
		return
	if OS.get_cmdline_user_args().has("--editor") and Scenario.test_play == "" and ResourceLoader.exists(Scenario.EDITOR_SCENE):
		get_tree().change_scene_to_file.call_deferred(Scenario.EDITOR_SCENE)   # 0.23.0 (developers only): the scenario editor
		return
	Settings.load_all()
	Settings.apply(get_tree())
	# Alegreya and Cinzel Decorative, bundled; symbols they lack (✓ ✗ ✕ ▸ ▾ ⚒ ⚔ ✦ ☐ ✔ …) come from DejaVu Sans
	Fonts.apply()
	UiSkin.apply(ThemeDB.get_project_theme())   # 0.19.7: the pixel-art buttons, bars, tabs, inputs and tooltips
	UiSkin.set_cursors()
	get_tree().node_added.connect(UiKit.bold_tip)   # (0.47.3: a tooltip's name in bold)
	map = MapView.new()
	add_child(map)
	cam = Camera2D.new()
	add_child(cam)
	sound = Sound.new()
	sound.main = self
	add_child(sound)
	hud = Hud.new()
	hud.main = self
	hud.map = map
	hud.cam = cam
	add_child(hud)
	_build_menu()
	if Scenario.test_play != "":   # (0.23.0: the editor's Test Play)
		play_scenario.call_deferred(Scenario.test_play)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--seed="):
			menu.opts.seed = a.substr(7)
			menu.seed_map_edit.text = a.substr(7)
		elif a.begins_with("--leader="):
			menu.opts.leader = a.substr(9)
			var LL: Dictionary = GameData.c("LEADERS")
			if LL.has(menu.opts.leader):
				menu.opts.race = LL[menu.opts.leader].race
		elif a.begins_with("--victory="):   # pictures (0.29.0): a game with this victory condition (--vicend: its card at once)
			menu.opts.map.victory = a.substr(10)
		elif a.begins_with("--world="):   # a full map: --world=moderate,difficult,easy
			shot_slots = a.substr(8).split(",")
		elif a == "--mphost":   # pictures: a hosted multiplayer lobby
			menu.show_screen("multi")
			menu._mp_host("Daniel")
			if OS.get_cmdline_user_args().has("--mpnation"):
				menu.open_setup(true, "setup")
			if OS.get_cmdline_user_args().has("--mpmap"):
				menu.open_setup(true, "setup_map")
		elif a == "--mpplay":   # pictures: a two-player game over this computer's own network (the host's view)
			_mp_demo.call_deferred()
		elif a == "--mpwatch":   # pictures: watching a game another copy hosts on this computer (0.19.3)
			_watch_demo.call_deferred()
		elif a == "--loading":   # pictures: the loading screen while a new game is built
			_loading_demo.call_deferred()
		elif a == "--mpmenu":   # pictures: the Multiplayer menu
			menu.show_screen("multi")
		elif a == "--fps":   # measuring: start a game at once and log the frame rate (see _process)
			_start.call_deferred()
		elif a.begins_with("--soakmenu="):   # (0.35.2) checks: Start Game on the menu's custom game, then play unpaused this many real seconds
			_soak_menu.call_deferred(float(a.substr(11)))
		elif a == "--newgame":   # pictures: the New Game pages (--newgame --mapsettings: the second one)
			menu.open_setup(false, "setup_map" if OS.get_cmdline_user_args().has("--mapsettings") else "setup")
			for r in OS.get_cmdline_user_args():   # (--loadart=swamp: the loading screen with that race's art)
				if r.begins_with("--loadart="):
					show_loading.call_deferred(r.substr(10))
			for r in OS.get_cmdline_user_args():   # (--race=wood: that race's leaders)
				if r.begins_with("--race="):
					menu._pick_race(r.substr(7))
		elif a.begins_with("--scenario="):   # 0.22.0 (developers only): play a scenario file, e.g. --scenario=res://scenarios/x.json
			play_scenario.call_deferred(a.substr(11))
		elif a == "--profiles":   # pictures (0.21.0): the start screen's Profiles page (with --menu --shot=)
			menu.show_screen.call_deferred("profiles")
		elif a == "--newprofile":   # pictures (0.36.0): the New Profile window, as Single Player asks for it
			menu._new_profile.call_deferred("single", "Make a profile first: it keeps your settings, saved games and progress.")
		elif a == "--delprofile":   # pictures (0.36.0): the Delete Profile question
			(func(): menu.show_screen("profiles"); menu._prof_delete_ask(Profiles.current())).call_deferred()
		elif a == "--settings":   # pictures (0.28.2): the start screen's Settings (with --menu --shot=)
			menu_settings.open.call_deferred(null)
		elif a == "--single":   # pictures (0.28.1): the Single Player page (with --menu --shot=)
			menu.show_screen.call_deferred("single")
		elif a == "--campaign" or a == "--challenges":   # pictures (0.28.0): the Campaign or Challenges page (with --menu --shot=)
			menu.show_screen.call_deferred("campaign" if a == "--campaign" else "challenge")
		elif a == "--campaign=realm":   # pictures (0.47.0): the Realmling campaign's page
			menu.show_screen.call_deferred("camp_realm")
		elif a == "--tutorial":
			start_tutorial.call_deferred()
		elif a == "--record":   # record this game (for pictures of a replay), without changing the saved setting
			Settings.record_games = true
		elif a.begins_with("--replay=") and Array(OS.get_cmdline_user_args()).any(func(x): return x.begins_with("--shot=")):
			start_replay.call_deferred(a.substr(9))
		elif a.begins_with("--shot=") and (OS.get_cmdline_user_args().has("--menu") or OS.get_cmdline_user_args().has("--newgame") or OS.get_cmdline_user_args().has("--mphost") or OS.get_cmdline_user_args().has("--mpmenu")):
			_menu_shot.call_deferred(a.substr(7), false)
		elif a.begins_with("--shot=") and (OS.get_cmdline_user_args().has("--patch") or Array(OS.get_cmdline_user_args()).any(func(x): return x.begins_with("--replay="))):
			if OS.get_cmdline_user_args().has("--patch"):
				_menu_shot.call_deferred(a.substr(7))
		elif a.begins_with("--shot=") and not OS.get_cmdline_user_args().has("--tutorial") and not OS.get_cmdline_user_args().has("--mpplay") and not OS.get_cmdline_user_args().has("--mpwatch") and not OS.get_cmdline_user_args().has("--loading") and not Array(OS.get_cmdline_user_args()).any(func(x): return x.begins_with("--scenario=")):
			_start.call_deferred()


func _build_menu() -> void:
	var ui := CanvasLayer.new()
	add_child(ui)
	menu = StartScreen.new()
	menu.main = self
	ui.add_child(menu)
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_title("Realmlings %s" % ProjectSettings.get_setting("application/config/version"))
	menu_settings = SettingsWindow.new()
	ui.add_child(menu_settings)
	patch_notes = PatchNotes.new()
	ui.add_child(patch_notes)
	recordings = RecordingsWindow.new()
	ui.add_child(recordings)
	recordings.on_watch = start_replay
	menu_settings.on_recordings = recordings.open   # (0.28.2: Recorded games are in Settings)
	how_to = HowToWindow.new()
	ui.add_child(how_to)
	files = FileDialog.new()
	files.access = FileDialog.ACCESS_FILESYSTEM
	files.use_native_dialog = true
	files.filters = PackedStringArray(["*.realmsave ; Realmlings saved game", "*.json ; Saved game (JSON)"])
	files.file_selected.connect(_on_file)
	ui.add_child(files)
	replay_hud = ReplayHud.new()
	add_child(replay_hud)
	var top := CanvasLayer.new()   # (over everything else)
	top.layer = 100
	add_child(top)
	loading = LoadingScreen.new()
	top.add_child(loading)
	_menu_backdrop()


## 0.19.3: the game is being built: the loading screen, and no other menu.
func show_loading(race := "") -> void:
	if loading == null:
		return
	if not loading.visible:
		loading.open(race)
	menu.hide()


## The game is ready (or couldn't be built): the loading screen goes.
func hide_loading() -> void:
	if loading != null:
		loading.close()


## Is this copy watching a multiplayer game (0.19.3)?
func watching() -> bool:
	return lock != null and lock.observer


var how_to: HowToWindow
var files: FileDialog
var files_mode := ""        # "import" or "export"
var backdrop_t := 0.0


## The title card's island: a practice island for a fixed seed, all of it shown, the camera drifting over it.
## web: menu.js bootMenu, showAllLand, menuDrift
func _menu_backdrop() -> void:
	var w := RealmGen.scale_world(RealmGen.generate_practice("lantern"))
	map.game = null
	map.set_world(w)
	backdrop_t = 0.0
	_drift(0.0)
	var z := map.fit_zoom() * 2.6   # (close enough that the drifting clouds have faded)
	cam.zoom = Vector2(z, z)


func _drift(dt: float) -> void:
	backdrop_t += dt
	var b := map.bounds()
	cam.position = b.get_center() + Vector2(cos(backdrop_t * 0.05) * b.size.x * 0.22, sin(backdrop_t * 0.07) * b.size.y * 0.18)


## Start a game with the New Game page's choices. web: menu.js startGame
func start_from_menu(o: Dictionary) -> void:
	if thread and thread.is_alive():
		return
	var practice: bool = o.practice and shot_slots.is_empty()
	var slots := Array(shot_slots) if not shot_slots.is_empty() else ([] if practice else Array(o.slots))
	var leader: String = "" if o.leader == "random" else o.leader
	status.text = "Raising the island…" if practice else "Raising the world and its nations…"
	show_loading(str(o.get("race", "realm")))   # (Random was drawn already: its race)
	thread = Thread.new()
	thread.start(_gen.bind(o.seed, leader, slots, o.start, o.map, o.nation, practice, str(o.get("race", "realm")), Array(o.get("races", [])) if shot_slots.is_empty() else []))


func start_tutorial() -> void:
	_on_ready(Tutorial.start(), false)


## 0.22.0 (developers only, --scenario=): play a scenario file; what's wrong with it is printed instead.
func play_scenario(path: String, leader := "") -> void:
	var sc := Scenario.read(path)
	if sc.is_empty():
		push_error("Scenario: can't read " + path)
		status.text = "Can't read the scenario " + path
		return
	var errs := Scenario.check(sc)
	if not errs.is_empty():
		push_error("Scenario %s: %s" % [path, "; ".join(errs)])
		status.text = "The scenario can't be played: " + "; ".join(errs)
		return
	_on_ready(Scenario.start(sc, leader), false)
	_brief(sc, Scenario.test_play != "" and path == Scenario.test_play)


## 0.46.0: a scenario's mission briefing (scenarios/briefings/<id>.json), over the paused game until Start.
## (preloaded, not by class name: a freshly pulled copy whose editor hasn't rescanned its classes still runs)
const BriefingScript := preload("res://scripts/ui/briefing.gd")
const BriefingIntroScript := preload("res://scripts/ui/briefing_intro.gd")

func _brief(sc: Dictionary, test := false) -> void:
	var B: Dictionary = BriefingScript.read(str(sc.get("id", "")))
	if not BriefingScript.has_any(B) or game == null:
		return
	game.paused = true
	var layer := CanvasLayer.new()
	layer.layer = 120
	add_child(layer)
	var show_brief := func():
		var br = BriefingScript.new(B, sc, game, test)
		br.hud_ref = hud
		br.started.connect(func():
			game.paused = false
			layer.queue_free())
		br.exited.connect(func():   # (0.46.1: Exit: back to the main menu, the level never begun)
			layer.queue_free()
			to_main_menu(false))
		layer.add_child(br)
	if str(B.get("intro", "")) != "":   # (the map intro first, when there is one)
		var it = BriefingIntroScript.new(B)
		it.finished.connect(show_brief)
		layer.add_child(it)
	else:
		show_brief.call()


## Load a game from a file the player picks (web: save.js importSave, the menu's "Load a save file").
func import_save() -> void:
	files_mode = "import"
	files.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	files.title = "Load a saved game"
	files.popup_centered_ratio(0.6)


## Write the game to a file the player picks (web: save.js exportSave).
func export_save() -> void:
	if game == null:
		return
	files_mode = "export"
	files.file_mode = FileDialog.FILE_MODE_SAVE_FILE
	files.title = "Export this game"
	var nm := str(game.player_info(Game.LOCAL).name).to_lower()
	var safe := ""
	for ch in nm:
		safe += ch if (ch >= "a" and ch <= "z") or (ch >= "0" and ch <= "9") else "-"
	files.current_file = "realmlings-%s-%d.realmsave" % [safe, int(game.t)]
	files.popup_centered_ratio(0.6)


func _on_file(path: String) -> void:
	if files_mode == "export" and game != null:
		save_to(path)
	elif files_mode == "import":
		load_from(path)


## Leave the game for the start screen (from the in-game menu).
func to_main_menu(keep := true) -> void:   # (keep false: no autosave, as leaving a briefing before the level began)
	if Scenario.test_play != "":   # (0.23.0: the editor's Test Play: back to the editor)
		Scenario.test_play = ""
		get_tree().change_scene_to_file(Scenario.EDITOR_SCENE)
		return
	hide_loading()
	if lock != null:
		if game and not lock.observer:
			save_to(MP_SAVE, true)
		_end_mp()
	elif game and game.tutorial == null and keep:
		save_to(AUTOSAVE, true)
	save_recording()
	game = null
	hud.game = null
	hud.hide()
	map.game = null
	menu.show()
	menu.show_screen("main")
	_menu_backdrop()


## 0.47.3: the Victory card's Next Mission: out of the mission just won, into the next.
func next_mission(path: String) -> void:
	to_main_menu()
	play_scenario(path)


func _dark(txt: String) -> Label:
	var l := Label.new()
	l.text = txt
	l.add_theme_color_override("font_color", Color("#1d1a22"))
	l.add_theme_font_size_override("font_size", 22)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


func _start() -> void:
	for a in OS.get_cmdline_user_args():   # (pictures: --race=swamp starts as that race)
		if a.begins_with("--race="):
			menu._pick_race(a.substr(7))
	menu.start_game()


func _gen(seed: String, leader_id: String, slots := [], start := "center", opts := {}, nation := {}, practice := false, race := "realm", races := []) -> void:
	var hums := {}   # (pictures: a "human" slot in --world is a second player)
	for i in slots.size():
		if str(slots[i]) == "human":
			hums[i] = {"race": "wood", "nation": {"name": "Leafholt"}}
	var g := Game.new_practice(seed, leader_id, {}, nation, race) if practice else Game.new_world(seed, leader_id, slots, start, {}, opts, nation, race, races, hums)
	if Settings.record_games and not slots.is_empty():
		Recorder.start(g, "new game")
	call_deferred("_on_ready", g)


func _on_ready(g: Game, from_thread := true) -> void:
	if from_thread:
		thread.wait_to_finish()
	hide_loading()
	Game.LOCAL = 0 if watching() else g.view_seat   # (an observer has no units or land of their own)
	hud.observer = watching()
	if (lock == null or watching()) and mp_panel != null:
		mp_panel.hide()
	if watching():
		hud.watch_panel.setup(lock)
	game = g
	Art.player_race = g.race()
	menu.reset_start()
	next_autosave = (floor(g.t / AUTOSAVE_EVERY) + 1) * AUTOSAVE_EVERY
	menu.hide()
	map.set_game(g)
	hud.set_game(g)
	g.on_sfx = Sound.play
	var b := map.bounds()
	cam.position = b.get_center()
	var vp := get_viewport_rect().size
	var z := minf(vp.x / b.size.x, vp.y / b.size.y) * 0.8
	cam.zoom = Vector2(z, z)
	if g.capital >= 0 and not watching():   # the game opens on your capital (an observer: on the whole map)
		go_home()
	_maybe_screenshot()


# =================================================================================================================
# multiplayer (the lobby is on the start screen's Multiplayer page; New Game stays single-player)

var MP_SAVE: String:   # the last multiplayer game, kept by every player (0.21.0: in the profile's folder)
	get: return Profiles.path("mp_autosave.json")
var _mp_pending := {}
var drop_asking := false   # the host is being asked whether to wait for a player who dropped out


## The host starts the game from the lobby. o: the lobby's choices {seed, map, start, ais, diff, cont};
## seats: peer id -> {name, nation} in the lobby's order (the host first).
func start_mp_host(net: NetSession, o: Dictionary) -> void:
	if thread and thread.is_alive():
		return
	_mp_pending = {"net": net, "o": o}
	status.text = "Raising the world and its nations…"
	net.send_all({"t": "building"})   # (0.19.3: everyone's loading screen)
	show_loading(str(net.nation.get("race", "")))
	thread = Thread.new()
	thread.start(_mp_gen.bind(o, net.players.duplicate(true)))


func _mp_gen(o: Dictionary, players: Dictionary) -> void:
	var made: Array
	if o.get("save", "") != "":   # carry on a saved game, each player with the nation they picked from it
		var picks := {}
		for pid in players:
			picks[pid] = int(players[pid].get("pick", 0))
		made = MpSetup.load_game(host_save_text(str(o.save)), picks, players)   # (MpSetup leaves the observers out)
	else:
		made = MpSetup.new_game(o, players, 1)
	if not made.is_empty():
		made[0].debug_ok = bool(o.get("debug", false))   # (the lobby's Allows Debug)
	call_deferred("_mp_host_ready", made[0] if not made.is_empty() else null, made[1] if not made.is_empty() else {})


## The text of a saved multiplayer game this computer can host: LAST_MP (the last game played) or one in
## MpSetup.HOST_DIR (saved by the host from the in-game menu).
const LAST_MP := "@last"
func host_save_text(name: String) -> String:
	if name == LAST_MP:
		return FileAccess.get_file_as_string(MP_SAVE) if FileAccess.file_exists(MP_SAVE) else ""
	return MpSetup.read_save(MpSetup.host_dir(), name)


## The saved multiplayer games this computer can host, newest first ([{name, when, desc}], LAST_MP first).
func host_saves() -> Array:
	var out := MpSetup.list_saves(MpSetup.host_dir())
	if FileAccess.file_exists(MP_SAVE):
		out.push_front({"name": LAST_MP, "when": FileAccess.get_modified_time(MP_SAVE), "desc": "your last multiplayer game"})
	return out


## The in-game menu's Save in a multiplayer game: the host keeps it in MpSetup.HOST_DIR; on a server, the player
## hosting asks the server to keep it.
func save_mp() -> void:
	if lock == null or game == null:
		return
	if lock.is_host:
		var nm := MpSetup.write_save(MpSetup.host_dir(), game)
		hud.add_toast("Saved. Choose it under Load a saved game in the lobby to carry on." if nm != "" else "Couldn't save.", nm == "")
	elif lock.net != null and lock.net.is_leader():
		lock.net.send_to(1, {"t": "save_now"})
		hud.add_toast("Saving the game on the server…")


func _mp_host_ready(g: Game, seat_of: Dictionary) -> void:
	thread.wait_to_finish()
	if g == null:
		_mp_pending.net.leave()
		hide_loading()
		menu.show()
		menu.reset_start()
		menu.show_screen("main")
		status.text = "That saved game can't be read."
		return
	lock = Lockstep.new(_mp_pending.net, g, true, int(seat_of.get(1, Game.HOST)))   # (a saved game: the nation the host picked)
	_mp_wire()
	lock.begin(seat_of)
	_on_ready(g, false)


## A player's lobby heard the host's "start": load the game in the background, then play nation `m.seat`.
func start_mp_client(net: NetSession, m: Dictionary) -> void:
	if lock != null or (thread and thread.is_alive()):
		return
	lock = Lockstep.new(net, null, false, int(m.seat))   # (seat 0: an observer)
	_mp_wire()
	status.text = "Loading the host's island…"
	menu.show_screen("main")
	show_loading(str(net.nation.get("race", "")) if not net.watch else "")
	thread = Thread.new()
	thread.start(func():
		var g := Game.load_text(str(m.save))
		call_deferred("_mp_client_ready", g, int(m.s)))


func _mp_client_ready(g: Game, s: int) -> void:
	thread.wait_to_finish()
	if g == null or lock == null:
		_end_mp()
		hide_loading()
		menu.show()
		status.text = "The host's game could not be loaded."
		return
	lock.loaded(g, s)
	_on_ready(g, false)


func _mp_wire() -> void:
	if mp_panel == null:
		mp_panel = MpPanel.new()
		hud.add_child(mp_panel)
	mp_panel.setup(lock)
	lock.note.connect(func(t2): if hud.visible: hud.add_toast(t2))
	lock.game_replaced.connect(func(g):
		game = g
		map.set_game(g)
		hud.set_game(g))
	lock.resumed.connect(func():   # (0.19: everyone is back: the host's question goes away and the game goes on)
		if drop_asking and hud.dialog.visible:
			drop_asking = false
			hud.dialog.hide()
			hud.add_toast("Everyone is back: the game goes on."))
	lock.ask_drop.connect(func(o, nm):
		drop_asking = true
		hud.dialog.ask("%s has dropped out" % nm, "The game is paused. Wait for %s to come back (they join again with the same name and take their nation back), or hand their nation to the computer (Difficult)." % nm,
			[{"id": "wait", "label": "Wait", "why": null}, {"id": "ai", "label": "Hand to the computer", "why": null}],
			func(id):
				drop_asking = false
				if id == "ai" and lock != null:
					lock.hand_over(o)))
	if lock.net != null:
		lock.net.message.connect(_on_mp_message)
	lock.ended.connect(func(why):
		var watched := watching()
		to_main_menu()   # (it keeps the game in MP_SAVE)
		menu.show_screen("main")
		status.text = ("%s." if watched else "%s. The game is saved: the host can continue it from the Multiplayer page.") % why.strip_edges().trim_suffix("."))


## Messages from a dedicated server to the player hosting the game: a player dropped out (wait, or hand their
## nation to the computer?), that is settled, or a note.
func _on_mp_message(_from: int, m: Dictionary) -> void:
	if lock == null or lock.net == null or not hud.visible:
		return
	match str(m.get("t", "")):
		"ask_drop":
			var o := int(m.get("o", 0))
			var nm := str(m.get("nm", "A player"))
			var opts := [{"id": "wait", "label": "Wait", "why": null}]
			if m.get("can_ai", true):
				opts.append({"id": "ai", "label": "Hand to the computer", "why": null})
			drop_asking = true
			hud.dialog.ask("%s has dropped out" % nm, ("The game is paused. Wait for %s to come back (they join again with the same name and take their nation back)%s." % [nm, ", or hand their nation to the computer (Difficult)" if m.get("can_ai", true) else ". The first nation can't be handed to the computer; another player may also take it over by joining"]),
				opts, func(id):
					drop_asking = false
					if lock != null and lock.net != null:
						lock.net.send_to(1, {"t": "hand_over" if id == "ai" else "wait", "o": o}))
		"drop_done":
			if drop_asking and hud.dialog.visible:
				drop_asking = false
				hud.dialog.hide()
		"lnote":
			hud.add_toast(str(m.get("text", "")))


func _end_mp() -> void:
	if lock != null:
		lock.stop()
	lock = null
	if mp_panel != null:
		mp_panel.hide()
		mp_panel.lock = null
	Game.LOCAL = Game.HOST


var QUICKSAVE: String:   # (0.21.0: in the profile's folder)
	get: return Profiles.path("quicksave.json")
var AUTOSAVE: String:
	get: return Profiles.path("autosave.json")
const AUTOSAVE_EVERY := 300.0   # web: an autosave every 5 minutes of play
var next_autosave := AUTOSAVE_EVERY


func save_to(path: String, quiet := false) -> void:
	if game.tutorial != null:
		if not quiet:
			hud.add_toast("Saving is turned off in the tutorial.", true)
		return
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		hud.add_toast("Couldn't save: %s" % error_string(FileAccess.get_open_error()), true)
		return
	f.store_string(game.save_text())
	f.close()
	if not quiet:
		hud.add_toast("Saved.")


func load_from(path: String) -> void:
	if not FileAccess.file_exists(path):
		if hud.visible:
			hud.add_toast("No saved game yet.", true)
		else:
			status.text = "No saved game yet."
		return
	var txt := FileAccess.get_file_as_string(path)
	var why := Game.save_why(txt)
	var g := Game.load_text(txt) if why == "" else null
	if g == null:
		why = why if why != "" else "That save can't be read."
		if hud.visible:
			hud.add_toast(why, true)
		else:
			status.text = why
		return
	g.paused = true
	g.last = 0.0
	g.debug_ok = true   # (a multiplayer save carried on alone: debug is yours to use)
	map.selected_unit = null
	hud.select_unit(null)
	hud.select_province(-1)
	_on_ready(g, false)
	hud.add_toast("Loaded. The game is paused: press Space to go on.")


# --- watching a recording ---

## Raise the recorded map and start playing it back (from Recorded games).
func start_replay(path: String) -> void:
	if thread and thread.is_alive():
		return
	status.text = "Raising the recorded map…"
	thread = Thread.new()
	thread.start(func(): call_deferred("_on_replay", Replay.load_file(path)))


func _on_replay(r) -> void:
	thread.wait_to_finish()
	if r == null:
		status.text = "That recording can't be read."
		return
	status.text = ""
	replay = r
	menu.hide()
	map.selected_unit = null
	map.selected_prov = -1
	map.set_game(r.g)
	replay_hud.setup(r, self, map, cam)
	var b := map.bounds()
	cam.position = b.get_center()
	var z := map.fit_zoom()
	cam.zoom = Vector2(z, z)
	for a in OS.get_cmdline_user_args():   # a picture of the replay: --replay=<file> --at=<seconds> --shot=<png>
		if a.begins_with("--shot="):
			replay_hud.playing = false
			var at: float = r.t1 * 0.6
			for x in OS.get_cmdline_user_args():
				if x.begins_with("--at="):
					at = float(x.substr(5))
			r.seek(at)
			replay_hud.step(0.0)
			for x in OS.get_cmdline_user_args():
				if x.begins_with("--zoom="):
					cam.zoom = Vector2(float(x.substr(7)), float(x.substr(7)))
					for u in r.g.units:
						if u.owner == Game.LOCAL:
							cam.position = Vector2(u.x, u.y)
			for i in 4:
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(a.substr(7))
			get_tree().quit()


func exit_replay() -> void:
	replay = null
	replay_hud.hide()
	map.game = null
	menu.show()
	_menu_backdrop()


var _fps_t := 0.0
var _fps_n := 0
var _fps_ms := 0.0
var _upd_ms := 0.0   # (measuring: the game's own update, inside the process time)

func _process(delta: float) -> void:
	if game != null and OS.get_cmdline_user_args().has("--fps"):   # measuring: frames and their cost, every 4 s
		_fps_t += delta
		_fps_n += 1
		_fps_ms += Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
		if _fps_n == 1 and OS.get_environment("RL_HIDE") != "":   # (measuring: hide some of the map's layers)
			for nm in OS.get_environment("RL_HIDE").split(","):
				if map.layers != null and map.layers.layers.has(nm):
					map.layers.layers[nm].hide()
				if nm == "game":
					map.set_meta("no_game", true)
				if nm == "hud":
					hud.hide()
				if nm == "labels" or nm == "fog":
					for c in map.get_children() + map.layers.get_children():
						if c.name.to_lower().contains(nm) or c.get_class().to_lower().contains(nm) or str(c.get_script().resource_path if c.get_script() else "").contains(nm):
							c.hide()
				if nm == "chunks":
					for c in map.layers.layers.land.get_children() + map.layers.layers.still.get_children():
						c.hide()
		if _fps_t >= 4.0:
			var line := "FPS %.1f  process %.2f ms (game %.2f)  draw calls %d  objects %d  nodes %d" % [_fps_n / _fps_t, _fps_ms / _fps_n, _upd_ms / _fps_n,
				Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME),
				Performance.get_monitor(Performance.OBJECT_NODE_COUNT)]
			print(line)
			var f := FileAccess.open("user://fps.txt", FileAccess.READ_WRITE if FileAccess.file_exists("user://fps.txt") else FileAccess.WRITE)
			if f:
				f.seek_end()
				f.store_line(line)
			_fps_t = 0.0
			_fps_n = 0
			_fps_ms = 0.0
			_upd_ms = 0.0
	if replay != null:
		_camera(delta)
		replay_hud.step(delta)
		return
	if game == null and menu.visible:
		_drift(delta)
	if lock != null:
		if lock.net != null:
			lock.net.poll(delta)
		if lock != null:
			lock.process(delta)
	if game:
		_camera(delta)
		if lock == null and not filming:   # (a picture's film steps the game itself)
			var u0 := Time.get_ticks_usec()
			game.update(Time.get_ticks_msec() / 1000.0)
			_upd_ms += (Time.get_ticks_usec() - u0) / 1000.0
		if game.t >= next_autosave:
			next_autosave = (floor(game.t / AUTOSAVE_EVERY) + 1) * AUTOSAVE_EVERY
			if lock != null:
				if not lock.observer:
					save_to(MP_SAVE, true)   # (every player keeps the game, for when the host leaves)
			elif game.tutorial == null:
				save_to(AUTOSAVE, true)
				save_recording()
				hud.add_toast("Autosaved.")


## The game's recording, if it has one, goes to user://recordings/ (on every autosave, on leaving and on quitting).
func save_recording() -> void:
	if game == null or game.rec.is_empty() or game.rec.get("frames", []).is_empty():
		return
	DirAccess.make_dir_recursive_absolute(Recorder.dir())
	var f := FileAccess.open(Recorder.path_of(game), FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(Recorder.export(game)))
	f.close()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		save_recording()


## For checking the view without a person: godot --path . -- --shot=/tmp/a.png [--seed=ember] [--leader=finn]
## [--play=25] starts a game, lets it run that many game seconds, saves a picture and quits.
func _maybe_screenshot() -> void:
	if lock != null or OS.get_cmdline_user_args().has("--mpplay"):
		return
	var shot := ""
	var play := 0.0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot="):
			shot = a.substr(7)
		elif a.begins_with("--play="):
			play = float(a.substr(7))
		elif a.begins_with("--rounds="):
			ROUNDS_IN = int(a.substr(9))
	if shot == "":
		return
	map.selected_prov = game.capital
	hud.select_province(game.capital, "settlement" if OS.get_cmdline_user_args().has("--capital") else "")
	if not game.vic.is_empty() and game.vic.mode == "crowns" and OS.get_cmdline_user_args().has("--relic"):   # pictures (0.29.0): crowns in the Reliquary
		Victory.take_crowns(game, Game.HOST, game.ai_ids()[0])
		for e in game.extras_in(game.capital):
			if e.type == Quests.RELIQUARY:
				(func():
					hud.select_unit(null)
					map.selected_unit = null
					hud.select_province(game.capital, "%s@%d" % [e.type, e.slot])).call_deferred()
	if OS.get_cmdline_user_args().has("--barter") and game.seat_ids().size() > 1:   # pictures (0.30.0): the Barter screen
		var other: int = game.seat_ids()[1]
		game.seats[Game.HOST].met[other] = true
		game.seats[other].met[Game.HOST] = true
		var keep_dialog: Callable = game.on_dialog   # (no quest pop-ups for the picture's relics)
		game.on_dialog = Callable()
		if Quests.reliquaries(game, Game.HOST).is_empty():
			Scenario.place_building(game, Game.HOST, game.capital, Quests.RELIQUARY)
		for id in ["jmap", "cutlass", "coin", "peacock", "signet"]:
			if Quests.item(id) is Dictionary:
				Quests.deposit(game, Game.HOST, id)
		for id in ["rshard", "fskull", "torb"]:
			if Quests.item(id) is Dictionary:
				game.in_seat(other, func():
					if Quests.reliquaries(game, other).is_empty():
						Scenario.place_building(game, other, game.capital_of(other), Quests.RELIQUARY)
					Quests.deposit(game, other, id))
		game.on_dialog = keep_dialog
		if OS.get_cmdline_user_args().has("--barterin"):   # (an offer from them instead)
			game.seats[other].stock.gold = 500
			game.in_seat(other, func(): game.offer_barter(Game.HOST, {"gold": 300}, {"wood": 40}, {"gi": [Quests.items_of(game, other)[0]], "wi": [Quests.items_of(game, Game.HOST)[1]]}))
		else:
			hud.barter.open(other)
			hud.barter.draft.gi = [1]
			hud.barter.draft.wi = [0]
			hud.barter.draft.give.gold = 200
			hud.barter.draft.want.wood = 150
			hud.barter.key = ""
	if OS.get_cmdline_user_args().has("--joinwar") and game.ai_ids().size() >= 2:   # pictures (0.31.0): a war to join
		var ja: int = game.seat_ids()[1] if game.seat_ids().size() > 1 else game.ai_ids()[0]   # (a player ally keeps the alliance)
		var jb: int = game.ai_ids()[1]
		game.met[ja] = true
		game.met[jb] = true
		game.form_alliance(Game.HOST, ja, 0)
		game.new_war(ja, jb, null)
		if OS.get_cmdline_user_args().has("--dipl"):
			hud.diplomacy.open(ja)
	for a in OS.get_cmdline_user_args():   # pictures (0.32.0): the Codex, searching for a word (--codex=dragon)
		if a == "--codex" or a.begins_with("--codex="):
			hud.codex.open()
			hud.codex.search.text = a.substr(8) if a.begins_with("--codex=") else ""
			hud.codex._fill()
	var ve := ""
	for a in OS.get_cmdline_user_args():
		if a == "--vicend" or a.begins_with("--vicend="):
			ve = "win" if a == "--vicend" else a.substr(9)
	if ve != "" and not game.vic.is_empty():   # pictures (0.29.0): the end card (--vicend=lose: a computer wins)
		var who: int = Game.HOST if ve == "win" else game.ai_ids()[0]
		match str(game.vic.mode):
			"timed":
				Victory._end_timed(game, game.vic)
			"crowns":
				for o in game.ai_ids():
					if o != who and not game.vic.over:
						Victory.take_crowns(game, who, o)
				if not game.vic.over:
					Victory.take_crowns(game, who, Game.HOST)
			"boss":
				for b in game.vic.bosses:
					Victory.boss_slain(game, b, who)
			"treasure":
				Victory.treasure_found(game, who)
	if OS.get_cmdline_user_args().has("--houses"):   # pictures: three buildings at the capital, and their homes
		game.extras[game.capital] = game.extras_in(game.capital) + [{"type": "farm", "slot": 1, "born": game.t - 9}, {"type": "lumber", "slot": 3, "born": game.t - 9}, {"type": "granary", "slot": 5, "born": game.t - 9}]
		game.my_nation.secondary = "#f4d35e"
	if OS.get_cmdline_user_args().has("--farm"):   # pictures: a Farm selected, its crop on the card
		game.extras[game.capital] = game.extras_in(game.capital) + [{"type": "farm", "slot": 3}]
		game.compute_income()
		hud.select_province(game.capital, "farm@3")
	for a in OS.get_cmdline_user_args():   # pictures (2026-12-06): roads from the capital, of tier N (1 dirt, 2 gravel, 3 cobbles)
		if a.begins_with("--roads="):
			var tier := int(a.substr(8))
			for id in ["roads", "roads2", "roads3"].slice(0, tier):
				game.tech[game.TECH_BY_ID[id].tree].done.append(id)
			for n in game.open_nbr[game.capital]:
				game.roads[Game.link_key(game.capital, int(n.q))] = true
	var mason = null
	var wfu = null
	for u in game.units:
		if u.kind == Game.MASON and mason == null:
			mason = u
		elif u.kind == game.WAYFINDER and wfu == null:
			wfu = u
	var demo := OS.get_cmdline_user_args().has("--demo")
	var q1: int = game.open_nbr[game.capital][0].q
	var spells := OS.get_cmdline_user_args().has("--spells")
	var army = null
	for u in game.units:
		if u.kind == "army":
			army = u
	var battle := OS.get_cmdline_user_args().has("--battle")
	if play > 0 and OS.get_cmdline_user_args().has("--siege") and not game.nations.is_empty():
		# as in tests/fixtures/siege/siege.json: a walled capital next door, 20 Footmen battering their way in
		var foe: int = game.nations.keys()[0]
		var fc := game.capital_of(foe)
		var qs: Array = game.open_nbr[fc].map(func(n): return n.q).filter(func(p): return not game.buildings.has(p) and not game.unique_ban(p))
		game.ai_frozen = true
		game.nations[foe].tech.gov.done.append("walls")
		game.buildings[qs[0]] = {"stage": 0, "born": 0, "owner": Game.LOCAL}
		game.surveyed[qs[0]] = 0
		game.stock.gold += 500
		game.stock.food += 3000
		for o in game.nations:
			game.met[o] = true
		game.compute_income()
		game.compute_fog()
		game.update(1.0)
		game.do("declare_war", [Game.LOCAL, foe])
		army = game.new_army(qs[0], {"d-sword": 20})
		game.do("order", [army, fc])
		battle = true
	if play > 0 and battle and not OS.get_cmdline_user_args().has("--siege"):   # Cormac's Shield Footmen against a Bandit Gang next door, as in tests/fixtures/play/*_battle.json
		var gang := game.spawn_bandit(q1)
		gang.troops = {"d-sword": 5}
		if OS.get_cmdline_user_args().has("--wide"):   # 0.43.0 pictures: 12-wide lines and back rows, at the capital (its garrison too)
			army = game.new_army(game.capital, {"d-sword": 14, "d-rider": 4, "rng-realm": 6})
			if OS.get_cmdline_user_args().has("--fxrock"):   # (0.43.2 pictures: Rock Armor round the line)
				army.rock = {"hp": 400.0, "max": 400.0}
			gang.prov = game.capital
			gang.troops = {"d-sword": 30, "d-spear": 8, "rng-realm": 4}
			gang.prov = army.prov
			gang.x = army.x + 30
			gang.y = army.y
			gang.path = []
			gang.moving = false
		else:
			game.do("order", [army, q1])
	elif play > 0 and spells:   # Havva's Herbomancy, as in tests/fixtures/play/*_life.json
		game.do("grant_tech", ["school-life"])
		for id in ["harvest", "mending", "forest", "eyesforest"]:
			game.do("grant_tech", [id])
		game.do("order_build", [mason, game.capital, "farm"])
	elif play > 0 and demo:   # roads, walls and development: the scripted game of tests/fixtures/play/*_roads.json
		for k in Game.RES:
			game.stock[k] += 3000
		game.do("grant_tech", ["roads"])
		game.do("queue_survey", [wfu, q1])
		game.do("start_develop", [game.capital])
	elif play > 0 and game.tutorial == null:
		game.do("queue_survey", [wfu, game.open_nbr[game.capital][0].q])
		game.do("order_build", [mason, game.capital, "farm"])
	if play > 0:
		game.paused = false
		var real := 1.0
		var step := 0
		while game.t < play:
			real += 0.1
			if spells and step == 350:
				game.do("cast_spell", [army, "harvest"])
			if demo:
				if step == 400:
					game.do("order_build", [mason, q1, "outpost"])
				elif step == 900:
					game.start_link(mason, game.capital, "road")
				elif step == 1010:
					game.do("grant_tech", ["walls"])
				elif step == 1020:
					for u in game.units:
						if u.kind == "army":
							game.do("order", [u, q1])
			step += 1
			game.update(real)
			if OS.get_cmdline_user_args().has("--wide") and OS.get_cmdline_user_args().has("--inbattle") and game.battles.any(func(x): return x.prov == game.capital and int(x.get("rnd", 0)) >= ROUNDS_IN):
				break
		if OS.get_cmdline_user_args().has("--wide") and game.battles.any(func(x): return x.prov == game.capital):
			var bc2 := game.battle_center(game.capital)
			set_meta("wall_shot", Vector2(bc2[0], bc2[1] - 20))
		for a2 in OS.get_cmdline_user_args():   # 0.43.0 pictures: --battleclip=<dir> films the capital's battle on from here
			if a2.begins_with("--battleclip="):
				_battle_clip.call_deferred(a2.substr(13))
		game.paused = true
		game.last = 0.0
		game.update(Time.get_ticks_msec() / 1000.0)
	if OS.get_cmdline_user_args().has("--deposit"):   # pictures (0.35.0): the capital surveyed, with a hidden gold deposit
		game.yields[game.capital].deposit = true
		game.surveyed[game.capital] = game.t - 5.0
	if OS.get_cmdline_user_args().has("--reveal"):   # see the whole map (for pictures of the other nations)
		game.reveal_all = true
		game.compute_fog()
		for o in game.nations:
			game.met[o] = true
		map.layers.refresh()
	for a in OS.get_cmdline_user_args():   # pictures (2026-12-06): an army's card, its spell page, Eyes of the Forest
		if a.begins_with("--armycard"):
			army = game.new_army(game.capital, {"d-sword": 6, "d-spear": 3, game.MAGE: 1})
			army.moving = false
			hud.set_selection([army])
			hud.army_spells = a == "--armycard=spells"
			if a == "--armycard=eyes":
				for i in game.world.edges.size():
					var e: Dictionary = game.world.edges[i]
					if e.style == "trees" and (e.a == game.capital or e.b == game.capital):
						game.eyes.append({"owner": Game.LOCAL, "a": e.a, "b": e.b, "edge": i, "t0": game.t - 20, "until": game.t + 40})
						var other: int = e.b if e.a == game.capital else e.a
						game.explored[other] = true
						if hud.cam:
							var V: Array = game.world.vertices
							hud.cam.position = (Vector2(V[e.v[0]][0], V[e.v[0]][1]) + Vector2(V[e.v[1]][0], V[e.v[1]][1])) / 2
						break
	if OS.get_cmdline_user_args().has("--request") and not game.nations.is_empty():   # a computer nation's alliance offer
		var ids: Array = game.nations.keys()
		game.dip_request(ids[0], "alliance", {"vs": ids[-1]})
	if OS.get_cmdline_user_args().has("--dip"):   # the first nation's section open
		hud.diplomacy.open(game.nations.keys()[0] if not game.nations.is_empty() else 0)
	if OS.get_cmdline_user_args().has("--queue"):   # pictures: several units selected, queued orders, a move marker and a box
		var ws: Array = game.units.filter(func(v): return v.owner == Game.LOCAL and v.kind != "army")
		var nb: Array = game.open_nbr[game.capital].map(func(n): return n.q)
		for q in nb:
			game.explored[q] = true
		game.do("queue_survey_on", [ws.filter(func(v): return v.kind == game.WAYFINDER), nb[0], true])
		game.do("queue_survey_on", [ws.filter(func(v): return v.kind == game.WAYFINDER), nb[1], true])
		game.do("order_group", [ws.filter(func(v): return v.kind == Game.MASON), nb[2], false, null])
		game.do("order_group", [ws.filter(func(v): return v.kind == Game.MASON), nb[1], true, null])
		hud.set_selection(ws + game.units.filter(func(v): return v.kind == "army" and v.owner == Game.LOCAL))
		var c: Array = game.G.provs[nb[2]].ic
		mark_move(Vector2(c[0], c[1]))
		map.marks[-1].t0 += 0.25
		map.box = Rect2(Vector2(c[0] - 260, c[1] - 200), Vector2(220, 150))
		if OS.get_cmdline_user_args().has("--bmenu"):   # the Ctrl+right-click menu on the capital's neighbor
			game.stock.gold += 500
			game.stock.wood += 500
			game.do("grant_tech", ["roads"])
			hud.open_build_menu(nb[0], Vector2(1150, 260), false, Vector2(c[0], c[1]))
	if OS.get_cmdline_user_args().has("--fx"):   # pictures: a battle at the capital, a Mage casting, an Earthquake striking
		var gang := game.spawn_bandit(game.capital)
		gang.troops = {"d-sword": 6}
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--fxboss="):   # (0.42.1 pictures: a boss in the battle, drawn as itself)
				var bid := a.substr(9)
				gang.troops = {"b-" + bid: 1}
				gang.monster = "boss-" + bid
				gang.boss = bid
				for u in game.units:
					if u.kind == "army" and u.owner == Game.LOCAL:
						u.troops = {"d-sword": 300}
		if OS.get_cmdline_user_args().has("--fxmix"):   # (0.40.0 pictures: your race's cavalry in the battle too)
			var cav := {"swamp": "d-sw-ogre", "wood": "d-wd-champ"}.get(game.race(), "d-rider") as String
			for u in game.units:
				if u.kind == "army" and u.owner == Game.LOCAL:
					u.troops[cav] = 3
		if OS.get_cmdline_user_args().has("--fxranged"):   # (0.42.7 pictures: archers, crossbows and slingers shooting)
			gang.troops["rng-swamp"] = 3
			for u in game.units:
				if u.kind == "army" and u.owner == Game.LOCAL:
					u.troops["rng-" + game.race()] = 4
		gang.seen = true
		for i in 40:
			game.paused = false
			game.update(200.0 + i * 0.1)
		if OS.get_cmdline_user_args().has("--fxrock"):   # (0.42.7 pictures: Rock Armor round your army)
			for u in game.units:
				if u.kind == "army" and u.owner == Game.LOCAL:
					u.rock = {"hp": 60.0, "max": 100.0}
		var mg = game.new_army(game.open_nbr[game.capital][0].q, {game.MAGE: 1})
		game.explored[mg.prov] = true
		game.visible[mg.prov] = true
		mg.cast = {"spell": "harvest", "t0": game.t - 2, "dur": INF}
		game.add_spell_fx("quake", mg, mg.prov)
		game.spell_fx[-1].t0 = game.t - 1.0
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--fireshock="):   # (0.35.0: a Shockwave flying at the capital, this far through: 0 to 1)
				var cc: Array = game.G.provs[game.capital].ic
				game.spell_fx.append({"kind": "shock", "t0": game.t - float(a.substr(13)) * float(Game.SPELL_FX_TIME.shock), "prov": mg.prov,
					"to": game.capital, "from": [mg.x, mg.y - 40], "at": [cc[0] + 120, cc[1] + 60], "seed": 1.0, "o": Game.LOCAL})
		game.paused = true
		var c: Array = game.G.provs[game.capital].ic
		cam.position = Vector2(c[0] + 150, c[1] + 120)
	for a in OS.get_cmdline_user_args():   # 0.42.7 pictures: walls round the capital (--walls=stone: researched stone)
		if a == "--walls" or a.begins_with("--walls="):
			if a == "--walls=stone":
				game.grant_tech("walls2")
			for n in game.open_nbr[game.capital].duplicate():
				game.raise_wall(game.capital, n.q, Game.LOCAL, game.capital)
			var V: Array = game.world.vertices
			var mids := []
			for i in game.walls:
				var e: Dictionary = game.world.edges[i]
				game.explored[e.a] = true
				game.explored[e.b] = true
				mids.append(Vector2((V[e.v[0]][0] + V[e.v[1]][0]) / 2.0, (V[e.v[0]][1] + V[e.v[1]][1]) / 2.0))
			var wi := 0
			for a2 in OS.get_cmdline_user_args():
				if a2.begins_with("--wallat="):
					wi = int(a2.substr(9))
			if not mids.is_empty():
				set_meta("wall_shot", mids[wi % mids.size()])   # (the camera goes there after go_home below)
	if OS.get_cmdline_user_args().has("--dipltruce") and not game.nations.is_empty():   # 0.41.0 pictures: truce timers
		for o in game.nations:
			game.met[o] = true
		var o1: int = game.nations.keys()[0]
		game.truces[Game.pair_key(o1, Game.LOCAL)] = game.t + 200.0
		hud.diplomacy.open()
	if OS.get_cmdline_user_args().has("--selmage"):   # 0.41.0 pictures: a lone caster's card (mana key, spell costs)
		for id in game.TECH_BY_ID:
			var x: Dictionary = game.TECH_BY_ID[id]
			if str(x.get("tree", "")) == "mag" and int(x.get("tier", 1)) <= 1 and not x.get("rep", false):
				game.tech.mag.done.append(id)
		for v in game.units:
			if v.owner == Game.LOCAL and game.is_caster(v):
				v.mana = 60.0
				Settings.roster_tab = "armies"
				(func():
					map.selected_unit = v
					hud.select_unit(v)
					hud.army_spells = OS.get_cmdline_user_args().has("--spellpage")).call_deferred()
				for a in OS.get_cmdline_user_args():   # 0.42.9 pictures: --cdclip=<dir>: the cooldown sweeps, frame by frame
					if a.begins_with("--cdclip="):
						_cd_clip.call_deferred(v, a.substr(9))
				break
	if OS.get_cmdline_user_args().has("--gangs"):   # 0.42.0 pictures: a gang of each race next to the capital, and a sheltering pair
		var q0: int = game.capital
		for r in ["realm", "swamp", "wood"]:
			var gg := game.spawn_bandit(q0)
			gg.race = r
			gg.troops = {"d-sword": 3}
			gg.seen = true
			gg.seenAt = q0
		game.explored[q0] = true
		var c3: Array = game.G.provs[q0].ic
		cam.position = Vector2(c3[0], c3[1])
	if OS.get_cmdline_user_args().has("--questlog"):   # 0.41.0 pictures: the Quest Log, one quest open beside it
		game.quest_log["callum"] = {"state": "active", "t0": 1.0}
		game.quest_log["lionheart"] = {"state": "active", "t0": 2.0}
		game.quest_log["brune"] = {"state": "done", "t0": 0.5}
		hud.quests.sel = "callum"
		hud.quests.open()
	if OS.get_cmdline_user_args().has("--sites"):   # 0.40.0 pictures: buildings going up on their platforms, a tunnel
		var ms := game.units.filter(func(u): return u.kind == game.MASON and u.owner == Game.LOCAL)
		var free_slot := game.extras_in(game.capital).size()
		if not ms.is_empty():   # (a Farm half built where the Mason stands)
			ms[0].prov = game.capital
			ms[0].build = {"type": "farm", "slot": free_slot, "prov": game.capital, "t0": 199.0, "dur": 60.0}
		for i in game.world.edges.size():
			var e: Dictionary = game.world.edges[i]
			if (e.a == game.capital or e.b == game.capital) and not e.get("open", false):
				game.paths[i] = "tunnel"
				break
		game.t = 210.0
		game.paused = true
		var c2: Array = game.G.provs[game.capital].ic
		cam.position = Vector2(c2[0], c2[1] + 60)
	if OS.get_cmdline_user_args().has("--msgs"):   # pictures: the messages box with some messages in it
		for m in ["Survey of %s complete." % game.prov_name(game.capital), "Bo is building a Farm.", "The Farm in %s is complete." % game.prov_name(game.capital),
				"Pog: on the way.", "Not enough gold to train a Berserker.", "Berserker queued at the Barracks.", "Autosaved.", "Bo: on the way.", "Survey of the hills complete.", "A Lumber Mill is complete."]:
			game.toast(m, m.begins_with("Not"))
	if OS.get_cmdline_user_args().has("--meet") and not game.nations.is_empty():   # pictures: meeting a nation
		var o0: int = game.nations.keys()[0]
		game.met.erase(o0)
		game.meet_nation(o0)
	if OS.get_cmdline_user_args().has("--research"):
		var gov: Dictionary = game.tech.gov
		if gov.cur == null and not gov.opts.is_empty():
			game.do("pick_tech", [gov.opts[0]])
		hud.toggle_research()
	elif spells or battle:
		map.selected_unit = army
		hud.select_unit(army)
	elif not (OS.get_cmdline_user_args().has("--capital") or OS.get_cmdline_user_args().has("--barracks") or OS.get_cmdline_user_args().has("--farm") or OS.get_cmdline_user_args().has("--queue") or OS.get_cmdline_user_args().has("--fx")):
		map.selected_unit = mason
		hud.select_unit(mason)
	if OS.get_cmdline_user_args().has("--record"):
		save_recording()
	if OS.get_cmdline_user_args().has("--settings"):
		hud.settings.open(game)
	if OS.get_cmdline_user_args().has("--legendgear"):   # pictures (0.38.0): the quests' three armors unlocked
		for x in GameData.c("ARMORS").values():
			if x.get("quest") != null:
				if not game.quest_unlocks.has(str(x.quest)):
					game.quest_unlocks.append(str(x.quest))
	if OS.get_cmdline_user_args().has("--armory"):
		if OS.get_cmdline_user_args().has("--legendgear"):
			hud.armory.gear_tab = "Armor"
		hud.armory.open()
	if OS.get_cmdline_user_args().has("--armorlooks"):   # pictures (2026-12-04): the race's first design in its 3 armors, side by side
		var rc: String = game.race()
		var base: Dictionary = game.designs.filter(func(x): return x.race == rc and x.type == "inf")[0]
		var arms: Array = {"realm": ["leather1", "chain1", "plate1"], "swamp": ["stag1", "wyvern1", "dragon1"], "wood": ["spirit1", "mithril1", "ornate1"]}[rc]
		var spots: Array = [game.capital, game.capital, game.capital]
		for i in 3:
			var wpn: String = [base.weapon, {"realm": "warhammer", "swamp": "waraxe", "wood": "rapier"}[rc], {"realm": "longsword", "swamp": "battleaxe", "wood": "wrathspear"}[rc]][i]
			var d := game.add_design({"name": "Look %d" % i, "type": "inf", "weapon": wpn, "armor": arms[i], "race": rc, "two": false,
				"shield": "kite" if rc == "realm" and i > 0 else null, "off": "handaxe" if rc == "swamp" and i == 1 else null})
			game.new_army(spots[i], {d.id: 4})
	if OS.get_cmdline_user_args().has("--barracks"):   # pictures (0.36.0): a Barracks selected, its train buttons (with --armorlooks: more designs)
		if game.race() == "realm":
			var kn := game.add_design({"name": "Knight", "type": "cav", "weapon": "sword", "armor": "plate1", "race": "realm", "shield": "kite", "horse": "friesian"})
			game.new_army(game.capital, {kn.id: 2, "d-rider": 2, "d-sword": 3})
		game.extras[game.capital] = game.extras_in(game.capital) + [{"type": "barracks", "slot": 2}]
		if OS.get_cmdline_user_args().has("--bpages"):   # 0.41.2 pictures: two pages of designs, three in the queue
			for i in 9:
				game.add_design({"name": "Guard %d" % (i + 1), "type": "inf", "weapon": "sword", "armor": "chain1", "race": game.race()})
			game.stock = {"gold": 5000, "wood": 5000, "food": 5000}
			for i in 3:
				game.train("barracks", game.capital, game.trainable("barracks", game.capital)[0])
		hud.select_province(game.capital, "barracks@2")
	if OS.get_cmdline_user_args().has("--switches"):   # pictures (0.43.0): Charge!, Set Pikes and Ogre Crush! researched, one switched on
		for id in ["charge", "setpikes", "ogrecrush", "garrisons", "stable"]:
			if not game.tech.mil.done.has(id):
				game.tech.mil.done.append(id)
		for v in game.units:
			if v.kind == "army" and v.owner == Game.LOCAL:
				v.charge = true
				break
		game.gar_sync(game.capital)
	if OS.get_cmdline_user_args().has("--selarmy"):   # pictures (0.37.0): the player's first army selected (its command card)
		for v in game.units:
			if v.kind == "army" and v.owner == Game.LOCAL:
				map.selected_unit = v
				hud.select_unit(v)
				break
	if OS.get_cmdline_user_args().has("--orders"):
		hud.armory.open(1)
	if OS.get_cmdline_user_args().has("--school"):
		hud.school.open()
	if OS.get_cmdline_user_args().has("--country"):
		hud.country.open()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--quests=") and game.quests_on:   # pictures (Godot only): log | reliq | mason | masonadv | scout
			_quest_shot(a.substr(9))
		if a.begins_with("--v197="):   # pictures of 0.19.7: dipl | prov | dig
			_v197_shot(a.substr(7))
		if a.begins_with("--v197b="):   # pictures of 0.19.7 (late): pillage | menu
			_v197b_shot(a.substr(7))
	var b := map.bounds()
	go_home()   # the game opens on your capital, as the web game's home button frames it
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--zoom="):
			cam.zoom = Vector2(float(a.substr(7)), float(a.substr(7)))
	if OS.get_cmdline_user_args().has("--siege") and army != null:
		cam.position = Vector2(army.x, army.y)
	if has_meta("wall_shot"):
		cam.position = get_meta("wall_shot")
	for a in OS.get_cmdline_user_args():
		if a == "--death" and game.uq() != null and game.uq().death >= 0:   # pictures: Death Mountain
			var dp: int = game.uq().death
			game.explored[dp] = true
			cam.position = Vector2(game.G.provs[dp].ic[0], game.G.provs[dp].ic[1])
		if a.begins_with("--look="):   # the n-th computer nation's capital
			var ids: Array = game.nations.keys()
			var o: int = ids[mini(int(a.substr(7)), ids.size() - 1)]
			var c := game.capital_of(o)
			if c >= 0:
				cam.position = Vector2(game.G.provs[c].ic[0], game.G.provs[c].ic[1])
		if a.begins_with("--variant="):   # pictures: the first province of a terrain variant (drylands | meadow | fae | bog)
			var vp := game.variant.find(a.substr(10))
			if vp >= 0:
				cam.position = Vector2(game.G.provs[vp].ic[0], game.G.provs[vp].ic[1])
				hud.select_province(vp, "")
		if a.begins_with("--rtab="):   # pictures: the outliner's tab
			Settings.roster_tab = a.substr(7)
		if a.begins_with("--landmark="):   # pictures: death | oasis | heart | setpiece | ruins | travelers | lair
			var what := a.substr(11)
			var p := -1
			var U = game.uq()
			if what in ["death", "oasis", "heart"] and U != null:
				p = U[what]
			elif what == "setpiece" and not game.setpieces.is_empty():
				for q in game.setpieces:
					game.sp_found[q] = true
				p = game.setpieces.keys()[0]
			elif what == "ruins" and not game.finds.is_empty():
				p = game.finds.keys()[0]
			elif what == "travelers" and not game.travelers.is_empty():
				p = game.travelers[0].prov
			elif what == "boss" or what == "mob":   # (2026-12-06: a boss, or a monster that isn't one)
				for u in game.units:
					if u.get("monster") != null and (u.get("boss") != null) == (what == "boss"):
						u.seen = true
						p = u.prov
						cam.position = Vector2(u.x, u.y - 60)
						break
				if p >= 0:
					game.explored[p] = true
					game.visible[p] = true
					continue
			elif what == "lair":
				for u in game.units:
					if u.get("bandit", false):
						u.seen = true
						p = u.prov
			if p >= 0:
				cam.position = Vector2(game.G.provs[p].ic[0], game.G.provs[p].ic[1] - 80)
			if p >= 0 and OS.get_cmdline_user_args().has("--uqtown"):   # (2026-12-06: a fort and its buildings round the landmark)
				game.buildings[p] = {"stage": 1, "born": 0, "owner": Game.LOCAL}
				game.extras[p] = [{"type": "farm", "slot": 0, "born": -9}, {"type": "lumber", "slot": 1, "born": -9}, {"type": "barracks", "slot": 2, "born": -9}, {"type": "granary", "slot": 3, "born": -9}]
				map.layers.refresh()
	if OS.get_cmdline_user_args().has("--armycard=eyes") and not game.eyes.is_empty():   # (look at the eye)
		var ee: Dictionary = game.world.edges[int(game.eyes[0].edge)]
		var EV: Array = game.world.vertices
		cam.position = (Vector2(EV[ee.v[0]][0], EV[ee.v[0]][1]) + Vector2(EV[ee.v[1]][0], EV[ee.v[1]][1])) / 2
	if OS.get_cmdline_user_args().has("--armycard=spells"):   # (after --spells has selected its army again)
		hud.set_selection([army])
		hud.army_spells = true
	for a in OS.get_cmdline_user_args():   # pictures (0.20.0): the province search box with this text typed
		if a.begins_with("--search="):
			hud.minimap._toggle_search()
			hud.minimap.search_edit.text = a.substr(9)
			hud.minimap._search_changed(a.substr(9))
	for i in 3:
		await get_tree().process_frame
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--soak="):   # (0.35.2) checks: play unpaused for this many real seconds, then quit (errors show in the log)
			game.paused = false
			var until := Time.get_ticks_msec() + int(float(a.substr(7)) * 1000.0)
			while Time.get_ticks_msec() < until:
				await get_tree().process_frame
			print("SOAK done at game time %.0f s" % game.t)
			get_tree().quit()
			return
	if OS.get_cmdline_user_args().has("--fps"):   # how long frames take, playing at full speed, the whole map in view
		game.paused = false
		cam.zoom = Vector2(map.fit_zoom(), map.fit_zoom())
		cam.position = map.bounds().get_center()
		var t0 := Time.get_ticks_usec()
		var worst := 0.0
		var proc := 0.0
		for i in 240:
			var a0 := Time.get_ticks_usec()
			await get_tree().process_frame
			worst = maxf(worst, (Time.get_ticks_usec() - a0) / 1000.0)
			proc += Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
		print("FPS-CHECK avg frame %.1f ms, worst %.1f ms, process %.1f ms" % [(Time.get_ticks_usec() - t0) / 240000.0, worst, proc / 240.0])
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--hover="):   # hold the mouse over a spot until its tooltip shows
			var xy := a.substr(8).split(",")
			var at := Vector2(float(xy[0]), float(xy[1]))
			for i in 90:
				var mv := InputEventMouseMotion.new()
				mv.position = at + Vector2(i % 2, 0)
				mv.global_position = mv.position
				Input.parse_input_event(mv)
				await get_tree().process_frame
	if Array(OS.get_cmdline_user_args()).any(func(x): return x.begins_with("--cdclip=") or x.begins_with("--battleclip=")):
		return   # (the clip quits when it is done)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(shot)
	get_tree().quit()


## Pictures of the quests (--world=… --quests=log|reliq|mason|masonadv|scout): a Reliquary at the capital with relics
## in it, a dig site and a Fallen Star next door, a chest, two quests, and the window or card asked for.
func _quest_shot(what: String) -> void:
	var cap: int = game.capital
	var e := {"type": "reliquary", "slot": 3, "born": -10.0}
	game.extras[cap] = game.extras_in(cap).filter(func(x): return x.slot != 3) + [e]
	game.quest_pick = ["callum", "cutlass"]
	for id in ["callum", "callum", "jmap", "coin", "star"]:
		Quests.deposit(game, Game.LOCAL, id)
	var nb: Array = game.open_nbr[cap].map(func(n): return n.q)
	for q in nb:
		game.explored[q] = true
		game.visible[q] = true
	game.digs[nb[0]] = {"item": "brune", "shown": true, "star": false}
	game.digs[nb[1 % nb.size()]] = {"item": "star", "shown": true, "star": true}
	game.chests[cap] = ["signet"]
	var w = null
	for u in game.units:
		if u.owner == Game.LOCAL and u.kind == game.WAYFINDER:
			w = u
	hud.dialog_queue.clear()
	for i in 6:   # (the new-quest pop-ups: closed for the picture)
		if hud.dialog.visible:
			hud.dialog.pick("close")
	if what == "digfound" and w != null:   # (0.19.1) a survey uncovers a dig site: the banner
		var q2: int = nb[2 % nb.size()]
		game.digs[q2] = {"item": "callum", "shown": false, "star": false}
		w.prov = q2
		Quests.uncover(game, w)
	if what == "newquest" and w != null:   # (0.19.3) a relic picked up starts its quest: the pop-up shows it
		game.quest_pick.append("signet")
		Quests.give(game, Game.LOCAL, "signet", w, cap)
	if what == "log":
		if w != null:   # (0.19.3: a relic a Wayfinder carries, and its quest started)
			game.quest_pick.append("signet")
			w.bag = ["signet"]
			Quests.check(game, Game.LOCAL)
			for i in 6:
				if hud.dialog.visible:
					hud.dialog.pick("close")
			hud.dialog_queue.clear()
		hud.quests.open()
	elif what == "reliq":
		map.selected_unit = null
		hud.select_unit(null)
		hud.select_province(cap, "reliquary@3")
		map.selected_prov = cap
		map.selected_part = "reliquary@3"
	elif what == "scout" and w != null:
		game.digs[w.prov] = {"item": "darksoc", "shown": true, "star": false}
		w.bag = ["fbones"]
		game.start_dig(w)
		map.selected_unit = w
		hud.select_unit(w)
	elif what == "armory":   # every quest's gear unlocked
		game.quest_unlocks.append_array(["armor:beastleather", "armor:bone_regalia", "armor:siegebreaker", "weapon:cutlass", "weapon:freakaxe", "weapon:greedmaul", "shield:sham", "staff:triune"])
		hud.armory.open()
	elif what == "spells":   # a Mage with both spells, a Wall of Flame burning, a warped building
		game.quest_unlocks.append_array(["spell:flamewall", "spell:timewarp"])
		var c: Dictionary = game.new_army(cap, {game.MAGE: 1})
		c.mana = 300.0
		game.cast_flamewall(c, nb[0])
		game.cd.clear()
		var bar = null
		for ex in game.extras_in(cap):
			if Quests.WARP_TYPES.has(str(ex.type)):
				bar = ex
		if bar != null:
			game.cast_timewarp(c, int(bar.slot))
		game.cd.clear()
		c.mana = 300.0
		hud.dialog_queue.clear()
		if hud.dialog.visible:
			hud.dialog.pick("close")
		map.selected_unit = c
		hud.select_unit(c)
	elif what.begins_with("mason"):
		for u in game.units:
			if u.owner == Game.LOCAL and u.kind == Game.MASON:
				map.selected_unit = u
				hud.select_unit(u)
		hud.mason_adv = what == "masonadv"


## A picture of the start screen with the Patch Notes open (--patch), for checking the view.
# --mpplay: the host and a second player ("Ann", Swamplings) in this one process, over the real network
var _demo_net: NetSession
var _demo_lock: Lockstep

func _mp_demo() -> void:
	var h := NetSession.new("Daniel", menu._mp_nation())
	h.host(24607, false)
	_demo_net = NetSession.new("Ann", {"race": "swamp", "color": 1, "emblem": "skull", "secondary": "#f0c43c", "nation": "Bog Kings", "leader": "random"})
	_demo_net.join("127.0.0.1:24607")
	_demo_net.message.connect(func(_f, m):
		if m.get("t") == "start" and _demo_lock == null:
			_demo_lock = Lockstep.new(_demo_net, null, false, int(m.seat))
			_demo_lock.loaded(Game.load_text(str(m.save)), int(m.s)))
	for i in 300:
		h.poll(0.01)
		_demo_net.poll(0.01)
		if h.players.size() == 2 and _demo_net.joined:
			break
		OS.delay_msec(10)
	start_mp_host(h, {"seed": "ember-oak-12", "slots": ["moderate", "moderate", "moderate", "closed", "closed", "closed", "closed"], "races": ["random", "random", "swamp", "random", "random", "random", "random"], "start": "center", "map": {}})
	var shot := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot="):
			shot = a.substr(7)
	while lock == null or not lock.started or lock.step < 200:
		_demo_net.poll(0.016)
		if _demo_lock != null:
			_demo_lock.process(0.016)
		await get_tree().process_frame
	if OS.get_cmdline_user_args().has("--mpclient"):   # (2026-12-06, checking: the screen on the second player's copy;
		# the host counts how often it has to send that copy the game again)
		game = _demo_lock.game
		Game.LOCAL = _demo_lock.me
		map.set_game(game)
		hud.set_game(game)
		_demo_lock.game_replaced.connect(func(g2):
			game = g2
			map.set_game(g2)
			hud.set_game(g2))
		var frames := 0
		for u in game.units:
			if u.owner == _demo_lock.me:
				hud.set_selection([u])
				break
		while frames < 3000:
			_demo_net.poll(0.016)
			_demo_lock.process(0.016)
			frames += 1
			if frames % 500 == 0:
				print("MPCLIENT frame %d step %d resyncs %d (client counted %d)" % [frames, lock.step, lock.resyncs, _demo_lock.resyncs])
			await get_tree().process_frame
		get_tree().quit()
		return
	_demo_net.send_chat("Hello from the swamp!")
	if OS.get_cmdline_user_args().has("--dip"):   # pictures: Diplomacy with the other player, and her message
		for g in [game, _demo_lock.game]:
			g.seats[Game.HOST].met[_demo_lock.me] = true
			g.seats[_demo_lock.me].met[Game.HOST] = true
		_demo_lock.game.do("send_message", [Game.HOST, "Shall we share the river? I'll trade wood for gold."])
		_demo_lock.game.do("offer_barter", [Game.HOST, {"wood": 40}, {"gold": 30}])
		for i in 30:
			_demo_net.poll(0.016)
			_demo_lock.process(0.016)
			await get_tree().process_frame
		hud.diplomacy.open(_demo_lock.me)
	_demo_lock.game.do("set_paused", [true])
	for i in 60:
		_demo_net.poll(0.016)
		_demo_lock.process(0.016)
		await get_tree().process_frame
	if shot != "":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(shot)
		get_tree().quit()


## Pictures (0.19.3): this copy watches a game that a host session in the same program runs.
func _watch_demo() -> void:
	var h := NetSession.new("Daniel", {"race": "realm", "color": 0, "nation": "Daniel's Realm", "leader": "random"})
	h.host(24608, false)
	var ann := NetSession.new("Ann", {"race": "swamp", "color": 1, "emblem": "skull", "secondary": "#f0c43c", "nation": "Bog Kings", "leader": "random"})
	ann.join("127.0.0.1:24608")
	var ann_lock := []
	ann.message.connect(func(_f, m):
		if m.get("t") == "start" and ann_lock.is_empty():
			var lk := Lockstep.new(ann, null, false, int(m.seat))
			lk.loaded(Game.load_text(str(m.save)), int(m.s))
			ann_lock.append(lk))
	menu.show_screen("multi")
	menu._mp_join("Wes", "127.0.0.1:24608", true)
	for i in 400:
		h.poll(0.01)
		ann.poll(0.01)
		menu.net.poll(0.01)
		if h.players.size() == 3 and ann.joined and menu.net.joined:
			break
		OS.delay_msec(10)
	var made := MpSetup.new_game({"seed": "ember-oak-12", "slots": ["moderate", "moderate", "closed", "closed", "closed", "closed", "closed"], "races": [], "start": "center", "map": {}}, h.players, 1)
	var hl := Lockstep.new(h, made[0], true, Game.HOST)
	hl.begin(made[1])
	var shot := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot="):
			shot = a.substr(7)
	while lock == null or game == null or lock.step < 300:
		h.poll(0.016)
		hl.process(0.05)
		ann.poll(0.016)
		if not ann_lock.is_empty():
			ann_lock[0].process(0.05)
		await get_tree().process_frame
	for i in 30:
		h.poll(0.016)
		hl.process(0.016)
		await get_tree().process_frame
	if shot != "":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(shot)
		get_tree().quit()


## Pictures (0.19.3): the loading screen part way through building a new game.
func _loading_demo() -> void:
	start_from_menu(menu.opts)
	var shot := ""
	var at := 1.6
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot="):
			shot = a.substr(7)
		elif a.begins_with("--at="):
			at = float(a.substr(5))
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < at * 1000:
		await get_tree().process_frame
	if shot != "":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(shot)
		get_tree().quit()


func _menu_shot(path: String, notes := true) -> void:
	if notes:
		patch_notes.open()
	for i in 4:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
	get_tree().quit()


var zoom_to := 0.0


## The camera: a smooth zoom toward the target, arrows / WASD-free panning (the letter keys are the command card's),
## kept within reach of the island. web: page.html zoomAt / clampCam
func _camera(dt: float) -> void:
	if zoom_to > 0:
		var z := lerpf(cam.zoom.x, zoom_to, minf(1.0, dt * 12))
		var before := get_global_mouse_position()
		cam.zoom = Vector2(z, z)
		cam.position += before - get_global_mouse_position()
		if absf(z - zoom_to) < 0.0005:
			zoom_to = 0.0
	var pan := Vector2(Input.get_axis("ui_left", "ui_right"), Input.get_axis("ui_up", "ui_down"))
	if get_viewport().gui_get_focus_owner() is LineEdit or get_viewport().gui_get_focus_owner() is TextEdit:
		pan = Vector2.ZERO
	# the mouse at the edge of the screen scrolls the map (only while the game's window has the focus)
	if game != null and DisplayServer.window_is_focused() and not dragging:
		var mp := get_viewport().get_mouse_position()
		var vs := get_viewport().get_visible_rect().size
		if Rect2(Vector2.ZERO, vs).has_point(mp):
			const EDGE := 6.0
			if mp.x <= EDGE:
				pan.x = -1
			elif mp.x >= vs.x - EDGE:
				pan.x = 1
			if mp.y <= EDGE:
				pan.y = -1
			elif mp.y >= vs.y - EDGE:
				pan.y = 1
	if pan != Vector2.ZERO:
		cam.position += pan * 900.0 * dt / cam.zoom.x
	var b := map.bounds().grow(850)
	cam.position = cam.position.clamp(b.position, b.end)


## Back to your capital (Home, and the house button top right).
## Frame your capital's province at 62% of the screen. web: game.js home, fitView
const MAX_Z := 6.0   # web: game.js MAX_Z


func go_home() -> void:
	if game != null and watching():   # (an observer: the whole map)
		var bb := map.bounds()
		zoom_to = 0.0
		cam.position = bb.get_center()
		cam.zoom = Vector2.ONE * map.fit_zoom()
		return
	if game == null or game.capital < 0:
		return
	var r := Rect2(map.polys[game.capital][0], Vector2.ZERO)
	for v in map.polys[game.capital]:
		r = r.expand(v)
	var vs := get_viewport().get_visible_rect().size
	var z := clampf(minf(vs.x * 0.62 / r.size.x, vs.y * 0.62 / r.size.y), map.fit_zoom() * 0.6, MAX_Z)
	zoom_to = 0.0
	cam.zoom = Vector2(z, z)
	cam.position = r.get_center()


func zoom_by(f: float) -> void:
	var lo := map.fit_zoom() * 0.6
	zoom_to = clampf((zoom_to if zoom_to > 0 else cam.zoom.x) * f, lo, MAX_Z)


func _unhandled_input(ev: InputEvent) -> void:
	if replay != null and ev is InputEventKey and ev.pressed and not ev.echo:
		if ev.keycode == KEY_ESCAPE:
			exit_replay()
			get_viewport().set_input_as_handled()
			return
		if ev.keycode == KEY_SPACE:
			replay_hud.toggle_play()
			get_viewport().set_input_as_handled()
			return
	if watching() and game:   # 0.19.3: an observer looks: zoom, pan, the menu, full screen; nothing to select or order
		if ev is InputEventKey and ev.pressed and not ev.echo:
			if ev.keycode == KEY_ESCAPE:
				if hud.settings.win.panel.visible:
					hud.settings.close()
				elif hud.dialog.visible:
					hud.dialog.pick("close")
				else:
					hud.toggle_menu()
				get_viewport().set_input_as_handled()
			elif ev.keycode == KEY_F11:
				hud.toggle_fullscreen()
				get_viewport().set_input_as_handled()
			elif ev.keycode == KEY_HOME:
				go_home()
			return
		if ev is InputEventMouseButton:
			if ev.button_index == MOUSE_BUTTON_WHEEL_UP and ev.pressed:
				zoom_by(1.2)
			elif ev.button_index == MOUSE_BUTTON_WHEEL_DOWN and ev.pressed:
				zoom_by(1 / 1.2)
			elif ev.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_MIDDLE]:   # (a drag with either moves the map)
				dragging = ev.pressed
				drag_btn = ev.button_index
		elif ev is InputEventMouseMotion and dragging:
			cam.position -= ev.relative / cam.zoom
		return
	if ev is InputEventKey and ev.pressed and not ev.echo and game:
		if ev.keycode == KEY_ESCAPE:
			if hud.settings.win.panel.visible:
				hud.settings.close()
			elif hud.dialog.visible:
				hud.dialog.pick("close")
			elif hud.school.visible:
				hud.school.hide()
			elif hud.country.visible:
				hud.country.hide()
			elif hud.quests.visible:
				hud.quests.hide()
			elif hud.armory.visible:
				hud.armory.close()
			elif hud.diplomacy.win.panel.visible:
				hud.diplomacy.close()
			elif hud.aim != null:
				if hud.aim.spell == "rally":
					hud.add_toast("Rally point unchanged.")
				hud.aim = null
			else:
				hud.toggle_menu()
			get_viewport().set_input_as_handled()
			return
		if ev.keycode == KEY_Y and not ev.ctrl_pressed:
			hud.diplomacy.toggle()
			get_viewport().set_input_as_handled()
			return
		if ev.keycode == KEY_L and not ev.ctrl_pressed and game.quests_on:   # the Quest Log
			hud.quests.toggle()
			get_viewport().set_input_as_handled()
			return
		if ev.keycode == KEY_G and not ev.ctrl_pressed:
			hud.armory.toggle()
			get_viewport().set_input_as_handled()
			return
		if ev.keycode == KEY_HOME:
			go_home()
			return
		if ev.keycode == KEY_F11:
			hud.toggle_fullscreen()
			get_viewport().set_input_as_handled()
			return
		if ev.keycode == KEY_SPACE:
			game.do("set_paused", [not game.paused])
			get_viewport().set_input_as_handled()
			return
		if ev.keycode == KEY_F5 and lock == null:
			save_to(QUICKSAVE)
			return
		if ev.keycode == KEY_F9 and lock == null:
			load_from(QUICKSAVE)
			return
		if ev.keycode == KEY_T and hud.unit == null:
			hud.toggle_research()
			get_viewport().set_input_as_handled()
			return
		if hud.key(OS.get_keycode_string(ev.keycode).to_lower()):
			get_viewport().set_input_as_handled()
			return
	if ev is InputEventMouseButton:
		if ev.button_index == MOUSE_BUTTON_WHEEL_UP and ev.pressed:
			zoom_by(1.2)
		elif ev.button_index == MOUSE_BUTTON_WHEEL_DOWN and ev.pressed:
			zoom_by(1 / 1.2)
		elif ev.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_MIDDLE, MOUSE_BUTTON_RIGHT]:
			if ev.pressed:
				dragging = true
				drag_moved = 0.0
				drag_btn = ev.button_index
				drag_from = ev.position
				box_on = false
				if hud.pick.visible:
					hud.pick.hide()
			elif dragging and ev.button_index == drag_btn:
				dragging = false
				if box_on:
					_finish_box(ev.position, ev.shift_pressed)
				elif (drag_moved < 7.0 or ev.button_index == MOUSE_BUTTON_RIGHT) and game:   # (a right click is an order even if the mouse moved)
					var ctrl: bool = ev.ctrl_pressed or ev.meta_pressed
					if ev.button_index == MOUSE_BUTTON_RIGHT or (ev.button_index == MOUSE_BUTTON_LEFT and ctrl and not hud.selection.is_empty()):
						_right_click(ev.position, ev.shift_pressed, ctrl)
					elif ev.button_index == MOUSE_BUTTON_LEFT:
						_left_click(ev.shift_pressed)
				box_on = false
				map.box = Rect2()
	elif ev is InputEventMouseMotion and dragging:
		drag_moved += ev.relative.length()
		if drag_btn == MOUSE_BUTTON_LEFT and game != null and hud.aim == null:
			if drag_moved > 6.0:   # left drag draws a selection box
				box_on = true
				var a := _to_world(drag_from)
				var b := _to_world(ev.position)
				map.box = Rect2(a, Vector2.ZERO).expand(b)
		elif drag_btn == MOUSE_BUTTON_MIDDLE:   # (only the middle mouse drags the map; the right one gives orders)
			cam.position -= ev.relative / cam.zoom


func _to_world(s: Vector2) -> Vector2:
	return get_canvas_transform().affine_inverse() * s


# web: game.js finishBox: your units inside the box (Shift adds them to the selection)
func _finish_box(at: Vector2, shift: bool) -> void:
	var x0 := minf(drag_from.x, at.x) - 6
	var x1 := maxf(drag_from.x, at.x) + 6
	var y0 := minf(drag_from.y, at.y) - 6
	var y1 := maxf(drag_from.y, at.y) + 6
	var ct := get_canvas_transform()
	var hit := []
	for u in game.units:
		if u.owner != Game.LOCAL or u.get("exiting", false):
			continue
		var s: Vector2 = ct * Vector2(u.x, u.y - 8)
		if s.x >= x0 and s.x <= x1 and s.y >= y0 and s.y <= y1:
			hit.append(u)
	var list := hud.selection.duplicate() if shift else []
	for u in hit:
		if not list.any(func(v): return is_same(v, u)):
			list.append(u)
	hud.set_selection(list)
	if not list.is_empty():
		map.selected_prov = -1
		map.selected_part = ""
		hud.select_province(-1)


# web: game.js clickAt (a left click): the spell or Slippers aim, a unit (Shift adds or removes it), a building, the province
func _left_click(shift: bool) -> void:
	var at := get_global_mouse_position()
	if hud.aim == null and hud.diplomacy.map_click(map.province_at(at)):   # 2026-12-06: choosing provinces in a peace deal
		return
	if hud.aim != null and hud.aim.spell == "road":   # 0.19: picking a road's start and end
		hud.road_click(map.province_at(at))
		return
	if hud.aim != null and hud.aim.spell == "rally":   # web: v96.js clickAt while rallyAim is set
		var key: String = hud.aim.key
		hud.aim = null
		var rp := map.province_at(at)
		if rp < 0 or not game.explored.has(rp):
			hud.add_toast("Pick a province you have explored.", true)
			return
		Sound.play("ui_click")
		game.do("set_rally", [key, rp, roundf(at.x), roundf(at.y)])
		return
	if hud.aim != null:
		var tp := map.province_at(at)
		if tp >= 0:
			if hud.aim.spell == "fly":
				game.do("fly_army", [hud.aim.unit, tp])
			elif hud.aim.spell == "shock":
				game.do("start_spell2", [hud.aim.unit, "shock", tp])
			elif hud.aim.spell == "riptide":   # 0.42.0
				game.do("riptide", [hud.aim.unit, tp])
			elif hud.aim.spell == "flamewall":   # (quests: the Wall of Flame)
				game.do("cast_flamewall", [hud.aim.unit, tp])
			elif hud.aim.spell == "path":   # 2026-12-06: Open a path (web: features.js pathAim)
				hud.path_click(hud.aim.unit, tp)
			elif hud.aim.spell == "bridge":   # 2026-12-06: a Mason's bridge (web: v99.js)
				game.do("start_link", [hud.aim.unit, tp, "bridge"])
			else:
				game.do("cast_spell", [hud.aim.unit, hud.aim.spell, tp])
		hud.aim = null
		return
	var u = map.unit_at(at)
	if u != null and u.owner == Game.LOCAL:
		if shift:
			var list: Array = hud.selection.filter(func(v): return not is_same(v, u)) if hud.is_selected(u) else hud.selection + [u]
			hud.set_selection(list)
		else:
			hud.set_selection([u])
		map.selected_prov = u.prov
		map.selected_part = ""
		hud.select_province(u.prov)
		return
	var hit = map.part_at(at)
	hud.set_selection([u] if u != null else [])
	var p: int = u.prov if u != null else hit.prov if hit != null else map.province_at(at)
	if hit == null and p >= 0 and not game.explored.has(p):
		p = -1
	map.selected_prov = p
	map.selected_part = hit.part if hit != null else ""
	hud.select_province(p, map.selected_part)


# web: game.js clickAt (a right click): orders for the selected units; Ctrl (or Quick queue) opens the survey / build menu
func _right_click(screen: Vector2, shift: bool, ctrl: bool) -> void:
	if hud.aim != null:
		hud.add_toast("Rally point unchanged." if hud.aim.spell == "rally" else "Cancelled.")
		hud.aim = null
		return
	var at := _to_world(screen)
	var p := map.province_at(at)
	var sel: Array = hud.selection.filter(func(v): return v.owner == Game.LOCAL)
	if sel.is_empty() or p < 0:
		return
	var workers := func(v): return v.kind == Game.MASON or v.kind == game.WAYFINDER
	var quick: bool = not ctrl and Settings.view.get("quickQueue", false) and sel.all(workers)
	if (ctrl or quick) and sel.any(func(v): return workers.call(v) or game.is_caster(v)):
		hud.open_build_menu(p, screen, shift, at)
		return
	var mr = game.do("order_group", [sel, p, shift, [at.x, at.y]])
	var moved: Array = mr if mr is Array else sel   # (multiplayer: the order is on its way; assume they all go)
	if not moved.is_empty() or shift:
		mark_move(at)
	Sound.move(moved)


## The marker where you sent your units: a ring that shrinks and fades in a second. web: v78.js moveMarks
func mark_move(at: Vector2) -> void:
	map.marks.append({"x": at.x, "y": at.y, "t0": Time.get_ticks_msec() / 1000.0})
	if map.marks.size() > 8:
		map.marks.pop_front()


## Pictures of 0.19.7's interface: Diplomacy with nations not met yet (dipl), another nation's province with its race
## and flag (prov), a Wayfinder digging and the Quest Log's dig sites (dig).
func _v197_shot(what: String) -> void:
	var ids: Array = game.nations.keys()
	if what == "dipl" and not ids.is_empty():
		game.met[ids[0]] = true
		hud.diplomacy.open()
	elif what == "prov" and not ids.is_empty():
		var c := game.capital_of(ids[0])
		game.met[ids[0]] = true
		game.known[c] = true
		game.compute_fog()
		map.layers.refresh()
		hud.select_province(c, "")
		await get_tree().process_frame
		cam.position = Vector2(game.G.provs[c].ic[0], game.G.provs[c].ic[1])
	elif what == "dig":
		var w = game.units.filter(func(u): return u.kind == game.WAYFINDER)[0]
		game.digs[w.prov] = {"item": "star", "shown": true, "star": true}
		var q: int = game.open_nbr[game.capital][0].q
		game.digs[q] = {"item": "star", "shown": true, "star": true}
		game.surveyed[q] = 0
		Quests.start_dig(game, w)
		hud.select_unit(w)
		hud.quests.open()


## 0.19.7 pictures: an army pillaging the first computer nation's capital, with War Exhaustion in its war panel
## (pillage), or a Wayfinder's Ctrl-right-click menu with Dig in it (menu).
func _v197b_shot(what: String) -> void:
	var ids: Array = game.nations.keys()
	if what == "pillage" and not ids.is_empty():
		var foe: int = ids[0]
		var p := game.capital_of(foe)
		game.met[foe] = true
		var w := game.new_war(Game.HOST, foe, null)
		w.wex = {str(Game.HOST): 12}
		game.units = game.units.filter(func(u): return u.prov != p)
		if game.extras_in(p).is_empty():
			game.add_start_extra(p, "lumber")
		var a := game.new_army(p, {"d-sword": 6, "d-spear": 3})
		a.moving = false
		game.occ[p] = Game.HOST
		game.known[p] = true
		game.explored[p] = 0
		game.compute_fog()
		map.layers.refresh()
		game.start_pillage(a)
		a.pillage.t0 = game.t - 35
		hud.select_unit(a)
		await get_tree().process_frame
		cam.position = Vector2(a.x, a.y - 40)
	elif what == "menu":
		var u = game.units.filter(func(v): return v.kind == game.WAYFINDER)[0]
		hud.select_unit(u)
		var c: Array = game.G.provs[u.prov].ic
		hud.open_build_menu(u.prov, Vector2(1150, 260), false, Vector2(c[0], c[1]))


func _exit_tree() -> void:
	if thread and thread.is_started():
		thread.wait_to_finish()


var filming := false   # (pictures: a film steps the game itself, frame by frame)
var ROUNDS_IN := 4   # (pictures: --wide --inbattle stops this many rounds into the capital's battle; --rounds=n)


## Pictures (0.42.9): the caster's spells used one after another, their cooldown sweeps filmed: dir/f0000.png...
## (each sweep is sped up to 3 s; the card's bottom-right corner only).
func _cd_clip(v: Dictionary, dir: String) -> void:
	filming = true
	DirAccess.make_dir_recursive_absolute(dir)
	for i in 20:
		await get_tree().process_frame
	var keys := []
	for k in Game.SPELLS:
		if game.lvl(k):
			keys.append(k)
	const N := 150
	for f in N:
		for i in keys.size():
			var k: String = keys[i]
			var key: String = k + str(v.id) if Game.CD_PER_CASTER.has(k) else k
			var p := clampf((f - 12 - i * 14) / 90.0, -1.0, 1.0)
			if p >= 0.0 and p < 1.0:
				var tot := game.cd_total(k, v)
				game.cd[key] = game.t + (tot if tot > 0 else 60.0) * (1.0 - p)
			else:
				game.cd.erase(key)
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		var w := img.get_width()
		var h := img.get_height()
		img.get_region(Rect2i(w - 300, h - 330, 300, 330)).save_png("%s/f%04d.png" % [dir, f])
	get_tree().quit()


## Pictures (0.43.0): the battle at the capital, filmed at 24 frames a second until it ends (dir/f0000.png...).
func _battle_clip(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	for i in 10:
		await get_tree().process_frame
	filming = true
	game.paused = false
	get_viewport().warp_mouse(Vector2(200, 150))   # (no tooltip over the battle, no edge scrolling)
	var real := Time.get_ticks_msec() / 1000.0
	game.last = real
	var after := 0
	for f in 1500:
		real += 1.0 / 24.0
		game.update(real)
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		var w := img.get_width()
		var h := img.get_height()
		img.get_region(Rect2i(int(w / 2.0) - 480, int(h / 2.0) - 300, 960, 600)).save_png("%s/f%04d.png" % [dir, f])
		if not game.battles.any(func(x): return x.prov == game.capital):
			after += 1
			if after > 60:
				break
	get_tree().quit()

