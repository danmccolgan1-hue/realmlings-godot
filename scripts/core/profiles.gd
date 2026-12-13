class_name Profiles
extends RefCounted
## 0.21.0: player profiles. Each profile has its own folder, user://profiles/<name>/, with its settings
## (settings.json, which also keeps the New Game page's choices and the per-race memory), saved games, the last
## multiplayer game, the host's multiplayer saves, recordings and (later) campaign progress. Which profile is in use
## is kept for the whole computer in user://profile.json, with the window settings (Settings.MACHINE_PATH).
## 0.36.0: there is no Default profile any more. Until the player makes a profile, the settings changed on the main
## menu (and the files from before profiles, on the first launch) wait in user://profile_new/; the first profile
## made takes them (create with adopt). Starting Single Player or Multiplayer asks for a profile first.
## Not used by the dedicated server (its saves stay in user://server_saves).

const ROOT := "user://profiles/"
const CURRENT := "user://profile.json"
const STAGING := "user://profile_new/"   # (0.36.0: what waits for the first profile)
const MAX_NAME := 24
## What moved into the first profile (files and folders that were straight in user:// before 0.21.0)
const MOVED := ["settings.json", "quicksave.json", "autosave.json", "mp_autosave.json", "recordings", "mp_saves"]

static var root := ROOT          # (tests point these elsewhere)
static var current_path := CURRENT
static var legacy := "user://"   # (where the files from before profiles are)
static var staging := STAGING
static var _cur := ""   # ("": not looked up yet, or no profile: then looked up again, cheaply, each time)


## The profile in use, or "" when there is none yet.
static func current() -> String:
	if _cur == "":
		_cur = _read_current()
		if _cur == "" or not exists(_cur):
			setup()
	return _cur


## Whether there is a profile in use (0.36.0: Single Player and Multiplayer ask for one first).
static func has() -> bool:
	return current() != ""


## A path inside the current profile's folder ("autosave.json", "recordings/"); with no profile yet, in the folder
## that waits for the first one.
static func path(rel: String) -> String:
	return (dir_of(current()) if has() else staging) + rel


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


## Make a new, empty profile (it isn't switched to). Returns "" or why not. adopt (0.36.0): when there is no profile
## yet, it takes what waited for it (the settings changed on the main menu, the files from before profiles).
static func create(name: String, adopt := false) -> String:
	var n := name.strip_edges()
	var why := name_why(n)
	if why != "":
		return why
	var adopting := adopt and not has()   # (asked before the folder is made: it would count as a profile)
	DirAccess.make_dir_recursive_absolute(dir_of(n))
	_write_name(n)
	if adopting and DirAccess.dir_exists_absolute(staging):
		for f in DirAccess.get_files_at(staging):
			DirAccess.rename_absolute(staging + f, dir_of(n) + f)
		for d in DirAccess.get_directories_at(staging):
			DirAccess.rename_absolute(staging + d, dir_of(n) + d)
		_remove_tree(staging.trim_suffix("/"))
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


## Delete a profile and everything in it. Returns "" or why not. (0.36.0: the one in use too: then another is used,
## or none, and the settings go back to how they start.)
static func delete(name: String) -> String:
	if not exists(name):
		return "No profile called %s" % name
	var was_current := name == current()
	_remove_tree(dir_of(name).trim_suffix("/"))
	if was_current:
		var rest := list()
		_cur = rest[0] if not rest.is_empty() else ""
		_write_current(_cur)
		Settings.reload_profile()
	return ""


## Use another profile: its settings are loaded (Settings.reload_profile). Returns "" or why not.
static func switch(name: String) -> String:
	if not exists(name):
		return "No profile called %s" % name
	_cur = name
	_write_current(name)
	Settings.reload_profile()
	return ""


## No profile recorded as in use: the first there is, else none (0.36.0: the files from before profiles wait in
## staging for the first profile made).
static func setup() -> void:
	var have := list()
	if not have.is_empty():
		_cur = have[0]
		_write_current(_cur)
		return
	_cur = ""
	for f in MOVED:
		var from: String = legacy + f
		if FileAccess.file_exists(from) or DirAccess.dir_exists_absolute(from):
			DirAccess.make_dir_recursive_absolute(staging)
			DirAccess.rename_absolute(from, staging + f)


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
