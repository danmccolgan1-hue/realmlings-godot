class_name Settings
extends RefCounted
## The player's settings, remembered between games (the web game keeps them in localStorage: realm-view, realm-record,
## the UI size). Not part of a saved game. 0.21.0: each profile has its own (Profiles: settings.json in its folder);
## the window's (UI size, full screen) and the bug-report token belong to the computer (user://machine.json).

static var PATH := ""                           # (the profile's settings.json; tests point it elsewhere)
static var MACHINE_PATH := "user://machine.json"
const MACHINE_KEYS := ["ui_scale", "fullscreen", "bug_token", "bug_repo"]

static var ui_scale := 1.0
static var calm_map := false        # web: v96.js Calm map (trees stand still; the web game also hides its villagers)
static var fullscreen := false
static var record_games := false    # web: v102.js Record games (off by default)
static var view := {"names": false, "realm": true, "res": true, "miniColor": false, "hideFull": false, "players": true, "quickQueue": false}   # web: v78.js VIEW (realm-view)
static var roster_tab := "units"     # web: game.js rosterTab (realm-roster-tab)
static var roster_folded := []       # web: v96.js RO_COL (realm-rocol)
static var music_on := true          # web: realmlings-music (sound comes later; remembered now)
static var music_vol := 0.35
static var sfx_on := true
static var sfx_vol := 0.7
static var bug_token := ""          # 0.19: a GitHub token that may write to bug_repo (bug reports go there)
static var bug_repo := "danmccolgan1-hue/realmlings-godot"
static var menu := {}                # the New Game page's last choices (web: realm-map, realm-slots, realm-nation, realm-leader…)
static var _loaded := false


static func profile_path() -> String:
	return PATH if PATH != "" else Profiles.path("settings.json")


static func load_all() -> void:
	if _loaded:
		return
	_loaded = true
	var d := {}
	var pp := profile_path()
	if FileAccess.file_exists(pp):
		var pd = JSON.parse_string(FileAccess.get_file_as_string(pp))
		if pd is Dictionary:
			d = pd
	if FileAccess.file_exists(MACHINE_PATH):   # (the computer's settings win over what an old settings.json kept)
		var md = JSON.parse_string(FileAccess.get_file_as_string(MACHINE_PATH))
		if md is Dictionary:
			for k in MACHINE_KEYS:
				if md.has(k):
					d[k] = md[k]
	ui_scale = clampf(float(d.get("ui_scale", 1.0)), 0.7, 1.6)
	calm_map = bool(d.get("calm_map", false))
	fullscreen = bool(d.get("fullscreen", false))
	record_games = bool(d.get("record_games", false))
	var v = d.get("view", {})
	if v is Dictionary:
		for k in view:
			if v.has(k):
				view[k] = bool(v[k])
	roster_tab = str(d.get("roster_tab", "units"))
	music_on = bool(d.get("music_on", true))
	music_vol = clampf(float(d.get("music_vol", 0.35)), 0, 1)
	sfx_on = bool(d.get("sfx_on", true))
	sfx_vol = clampf(float(d.get("sfx_vol", 0.7)), 0, 1)
	bug_token = str(d.get("bug_token", ""))
	bug_repo = str(d.get("bug_repo", bug_repo))
	var mn = d.get("menu", {})
	menu = mn if mn is Dictionary else {}
	var rf = d.get("roster_folded", [])
	roster_folded = rf if rf is Array else []


## The menu's music and sound switches by name ("music_on", "music_vol", "sfx_on", "sfx_vol").
static func audio(k: String):
	return {"music_on": music_on, "music_vol": music_vol, "sfx_on": sfx_on, "sfx_vol": sfx_vol}[k]


static func set_audio(k: String, v) -> void:
	match k:
		"music_on": music_on = v
		"music_vol": music_vol = v
		"sfx_on": sfx_on = v
		"sfx_vol": sfx_vol = v
	save_all()


static func save_all() -> void:
	var f := FileAccess.open(profile_path(), FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify({"calm_map": calm_map, "record_games": record_games, "view": view, "roster_tab": roster_tab, "roster_folded": roster_folded, "music_on": music_on, "music_vol": music_vol, "sfx_on": sfx_on, "sfx_vol": sfx_vol, "menu": menu}, " "))
		f.close()
	var m := FileAccess.open(MACHINE_PATH, FileAccess.WRITE)
	if m != null:
		m.store_string(JSON.stringify({"ui_scale": ui_scale, "fullscreen": fullscreen, "bug_token": bug_token, "bug_repo": bug_repo}, " "))
		m.close()


## 0.21.0: another profile is in use: back to the defaults, then its settings (the computer's stay).
static func reload_profile() -> void:
	calm_map = false
	record_games = false
	view = {"names": false, "realm": true, "res": true, "miniColor": false, "hideFull": false, "players": true, "quickQueue": false}
	roster_tab = "units"
	roster_folded = []
	music_on = true
	music_vol = 0.35
	sfx_on = true
	sfx_vol = 0.7
	menu = {}
	_loaded = false
	load_all()


## Put the window settings into effect (the UI size and full screen).
static func apply(tree: SceneTree) -> void:
	tree.root.content_scale_factor = ui_scale
	if DisplayServer.get_name() == "headless":
		return
	var want := DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
	if DisplayServer.window_get_mode() != want and not (want == DisplayServer.WINDOW_MODE_WINDOWED and DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_MAXIMIZED):
		DisplayServer.window_set_mode(want)
