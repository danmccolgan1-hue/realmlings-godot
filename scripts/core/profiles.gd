class_name Profiles
extends RefCounted
## 0.21.0: player profiles. Each profile has its own folder, user://profiles/<name>/, with its settings
## (settings.json, which also keeps the New Game page's choices and the per-race memory), saved games, the last
## multiplayer game, the host's multiplayer saves, recordings and (later) campaign progress. Which profile is in use
## is kept for the whole computer in user://profile.json, with the window settings (Settings.MACHINE_PATH).
## On the first launch with profiles, the files from before move into a profile called "Default".
## Not used by the dedicated server (its saves stay in user://server_saves).

const ROOT := "user://profiles/"
const CURRENT := "user://profile.json"
const DEFAULT := "Default"
const MAX_NAME := 24
## What moved into the first profile (files and folders that were straight in user:// before 0.21.0)
const MOVED := ["settings.json", "quicksave.json", "autosave.json", "mp_autosave.json", "recordings", "mp_saves"]

static var root := ROOT          # (tests point these elsewhere)
static var current_path := CURRENT
static var legacy := "user://"   # (where the files from before profiles are)
static var _cur := ""


## The profile in use (made, and the old files moved into it, on first use).
static func current() -> String:
	if _cur == "":
		_cur = _read_current()
		if _cur == "" or not exists(_cur):
			setup()
	return _cur


## A path inside the current profile's folder ("autosave.json", "recordings/").
static func path(rel: String) -> String:
	return dir_of(current()) + rel


static func dir_of(name: String) -> String:
	return root + name.validate_filename() + "/"


static func exists(name: String) -> bool:
	return name != "" and DirAccess.dir_exists_absolute(dir_of(name))


## Every profile, by name (alphabetical).
static func list() -> Array:
	var out := []
	if DirAccess.dir_exists_absolute(root):
		for d in DirAccess.get_directories_at(root):
			out.append(_name_in(d))
	out.sort_custom(func(a, b): return a.naturalnocasecmp_to(b) < 0)
	return out


## Why name can't be a new profile's name, or "" when it can.
static func name_why(name: String, except := "") -> String:
	var n := name.strip_edges()
	if n == "":
		return "Type a name"
	if n.length() > MAX_NAME:
		return "At most %d letters" % MAX_NAME
	if n.validate_filename() != n:
		return "Letters, digits and spaces only"
	for p in list():
		if p.to_lower() == n.to_lower() and p != except:
			return "There is already a profile called %s" % p
	return ""


## Make a new, empty profile (it isn't switched to). Returns "" or why not.
static func create(name: String) -> String:
	var n := name.strip_edges()
	var why := name_why(n)
	if why != "":
		return why
	DirAccess.make_dir_recursive_absolute(dir_of(n))
	_write_name(n)
	return ""


## Rename a profile (its folder moves). Returns "" or why not.
static func rename(old: String, name: String) -> String:
	var n := name.strip_edges()
	if not exists(old):
		return "No profile called %s" % old
	if n == old:
		return ""
	var why := name_why(n, old)
	if why != "":
		return why
	var err: int
	if old.to_lower() == n.to_lower():   # (only the case changes: some file systems need a step in between)
		var tmp := root + "_renaming_" + str(Time.get_ticks_usec())
		err = DirAccess.rename_absolute(dir_of(old).trim_suffix("/"), tmp)
		if err == OK:
			err = DirAccess.rename_absolute(tmp, dir_of(n).trim_suffix("/"))
	else:
		err = DirAccess.rename_absolute(dir_of(old).trim_suffix("/"), dir_of(n).trim_suffix("/"))
	if err != OK:
		return "The profile couldn't be renamed (error %d)" % err
	_write_name(n)
	if _cur == old:
		_cur = n
		_write_current(n)
	return ""


## Delete a profile and everything in it (not the one in use, and never the last one). Returns "" or why not.
static func delete(name: String) -> String:
	if not exists(name):
		return "No profile called %s" % name
	if name == current():
		return "Switch to another profile first"
	if list().size() <= 1:
		return "The last profile can't be deleted"
	_remove_tree(dir_of(name).trim_suffix("/"))
	return ""


## Use another profile: its settings are loaded (Settings.reload_profile). Returns "" or why not.
static func switch(name: String) -> String:
	if not exists(name):
		return "No profile called %s" % name
	_cur = name
	_write_current(name)
	Settings.reload_profile()
	return ""


## First use: make the Default profile and move the files from before profiles into it.
static func setup() -> void:
	var have := list()
	if not have.is_empty():
		_cur = have[0]
		_write_current(_cur)
		return
	_cur = DEFAULT
	DirAccess.make_dir_recursive_absolute(dir_of(DEFAULT))
	_write_name(DEFAULT)
	for f in MOVED:
		var from: String = legacy + f
		if FileAccess.file_exists(from) or DirAccess.dir_exists_absolute(from):
			DirAccess.rename_absolute(from, dir_of(DEFAULT) + f)
	_write_current(DEFAULT)


# --- the files ---

static func _read_current() -> String:
	if not FileAccess.file_exists(current_path):
		return ""
	var d = JSON.parse_string(FileAccess.get_file_as_string(current_path))
	return str(d.get("current", "")) if d is Dictionary else ""


static func _write_current(name: String) -> void:
	var f := FileAccess.open(current_path, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify({"current": name}))
		f.close()


## A profile keeps its own name (folder names lose characters a file system won't take).
static func _write_name(name: String) -> void:
	var f := FileAccess.open(dir_of(name) + "profile.json", FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify({"name": name}))
		f.close()


static func _name_in(folder: String) -> String:
	var p := root + folder + "/profile.json"
	if FileAccess.file_exists(p):
		var d = JSON.parse_string(FileAccess.get_file_as_string(p))
		if d is Dictionary and str(d.get("name", "")) != "":
			return str(d.name)
	return folder


static func _remove_tree(path: String) -> void:
	for f in DirAccess.get_files_at(path):
		DirAccess.remove_absolute(path + "/" + f)
	for d in DirAccess.get_directories_at(path):
		_remove_tree(path + "/" + d)
	DirAccess.remove_absolute(path)
