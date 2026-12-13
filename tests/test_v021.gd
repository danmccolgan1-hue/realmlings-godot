extends RefCounted
## 0.21.0: profiles (each with its own settings and saves; 0.36.0: no Default, the old files wait for the first profile), the New Game page's
## per-race memory, the capital's name (a rule: every copy names it, saves keep it), and computer Wayfinders that keep
## away from monsters, gangs and where one of theirs was killed.

func run() -> Array:
	var errs := []
	_profiles(errs)
	_race_memory(errs)
	_capital(errs)
	_scouts(errs)
	return errs


func _profiles(errs: Array) -> void:
	var keep_staging := Profiles.staging
	var keep := [Profiles.root, Profiles.current_path, Profiles.legacy, Profiles._cur, Settings.PATH, Settings.MACHINE_PATH, Settings.calm_map, Settings.ui_scale, Settings.menu.duplicate(true)]
	var base := "user://test_v021/"
	_rm(base)
	DirAccess.make_dir_recursive_absolute(base + "old/recordings")
	Profiles.root = base + "profiles/"
	Profiles.current_path = base + "profile.json"
	Profiles.legacy = base + "old/"
	Profiles.staging = base + "new/"
	Profiles._cur = ""
	Settings.PATH = ""
	Settings.MACHINE_PATH = base + "machine.json"
	_write(base + "old/autosave.json", "{\"save\": 1}")
	_write(base + "old/settings.json", JSON.stringify({"calm_map": true, "ui_scale": 1.2}))
	_write(base + "old/recordings/r1.json", "{}")
	# first use (0.36.0): no profile; the old files wait for the first profile made, which takes them
	if Profiles.has() or Profiles.current() != "":
		errs.append("profiles: there is a profile before one was made (%s)" % Profiles.current())
	for f in ["autosave.json", "settings.json", "recordings/r1.json"]:
		if not FileAccess.file_exists(Profiles.path(f)):
			errs.append("profiles: %s isn't waiting for the first profile" % f)
	if FileAccess.file_exists(base + "old/autosave.json"):
		errs.append("profiles: the old autosave is still where it was")
	Settings.reload_profile()
	if not Settings.calm_map:
		errs.append("profiles: the waiting settings aren't read")
	# names
	if Profiles.create("") == "" or Profiles.create("a/b") == "":
		errs.append("profiles: an empty or bad name was taken")
	if Profiles.create("Old", true) != "" or Profiles.switch("Old") != "":
		errs.append("profiles: the first profile couldn't be made")
	for f in ["autosave.json", "settings.json", "recordings/r1.json"]:
		if not FileAccess.file_exists(Profiles.dir_of("Old") + f):
			errs.append("profiles: %s didn't move into the first profile" % f)
	if DirAccess.dir_exists_absolute(Profiles.staging):
		errs.append("profiles: the waiting folder is still there")
	if not Settings.calm_map:
		errs.append("profiles: the first profile doesn't have the waiting settings")
	if Profiles.create("old") == "":
		errs.append("profiles: a taken name was taken")
	if Profiles.create("Dan") != "":
		errs.append("profiles: Dan couldn't be made")
	if Profiles.list() != ["Dan", "Old"]:
		errs.append("profiles: the list is %s" % [Profiles.list()])
	# each its own settings; the computer's are shared
	Settings.ui_scale = 1.4
	Settings.save_all()
	Profiles.switch("Dan")
	if Profiles.current() != "Dan" or Settings.calm_map:
		errs.append("profiles: Dan has Old's settings (calm %s)" % Settings.calm_map)
	if not is_equal_approx(Settings.ui_scale, 1.4):
		errs.append("profiles: the UI size isn't the computer's (%s)" % Settings.ui_scale)
	Settings.menu = {"race": "wood"}
	Settings.save_all()
	if Profiles.rename("Dan", "Daniel") != "" or Profiles.current() != "Daniel" or not Profiles.exists("Daniel") or Profiles.exists("Dan"):
		errs.append("profiles: renaming the profile in use failed (%s, %s)" % [Profiles.current(), Profiles.list()])
	Profiles.switch("Old")
	if Settings.menu.get("race") == "wood" or not Settings.calm_map:
		errs.append("profiles: switching back didn't bring back Old's settings")
	Profiles._cur = ""   # (as after a restart: the one in use is remembered)
	if Profiles.current() != "Old":
		errs.append("profiles: the profile in use wasn't remembered (%s)" % Profiles.current())
	# 0.36.0: the one in use can be deleted: another is used, or none
	if Profiles.delete("Old") != "" or Profiles.exists("Old") or Profiles.current() != "Daniel":
		errs.append("profiles: deleting the one in use didn't move to the other (%s)" % Profiles.current())
	if Profiles.delete("Daniel") != "" or Profiles.has() or not Profiles.list().is_empty():
		errs.append("profiles: deleting the last one didn't leave none (%s)" % [Profiles.list()])
	if Settings.menu.get("race") == "wood":
		errs.append("profiles: with no profile left, a deleted profile's settings stayed")
	_rm(base)
	Profiles.root = keep[0]
	Profiles.current_path = keep[1]
	Profiles.legacy = keep[2]
	Profiles.staging = keep_staging
	Profiles._cur = keep[3]
	Settings.PATH = keep[4]
	Settings.MACHINE_PATH = keep[5]
	Settings.calm_map = keep[6]
	Settings.ui_scale = keep[7]
	Settings.menu = keep[8]


func _race_memory(errs: Array) -> void:
	var s := StartScreen.new()
	s.opts = {"race": "realm", "leader": "havva", "nation": {"name": "Kingdom of Aldermoor", "color": 2, "emblem": "crown", "secondary": "#faf1dc", "capital": "Highcrest"}, "by_race": {}}
	s._remember_race("realm")
	s._recall_race("swamp")   # (never played: a name of its own, a random leader, no capital)
	if s.opts.nation.name == "Kingdom of Aldermoor" or s.opts.leader != "random" or s.opts.nation.capital != "":
		errs.append("race memory: a new race kept the old race's choices (%s)" % [s.opts])
	s.opts.nation.name = "Bog Kings"
	s.opts.nation.color = 4
	s.opts.nation.capital = "Mirehold"
	s.opts.leader = "taal"
	s._remember_race("swamp")
	s._recall_race("realm")
	if s.opts.nation.name != "Kingdom of Aldermoor" or s.opts.leader != "havva" or int(s.opts.nation.color) != 2 or s.opts.nation.capital != "Highcrest":
		errs.append("race memory: Realmlings didn't come back (%s)" % [s.opts])
	s._recall_race("swamp")
	if s.opts.nation.name != "Bog Kings" or s.opts.leader != "taal" or int(s.opts.nation.color) != 4 or s.opts.nation.capital != "Mirehold":
		errs.append("race memory: Swamplings didn't come back (%s)" % [s.opts])
	s.free()


func _capital(errs: Array) -> void:
	var g := Game.new_world("ember", "havva", ["easy"], "center", {}, {}, {"name": "Aldermoor", "capital": "Highcrest"}, "realm")
	if g.prov_name(g.capital) != "Highcrest":
		errs.append("capital: named %s, not Highcrest" % g.prov_name(g.capital))
	var h := Game.load_text(g.save_text(), g.world)
	if h.prov_name(h.capital) != "Highcrest":
		errs.append("capital: a loaded game calls it %s" % h.prov_name(h.capital))
	var plain := Game.new_world("ember", "havva", ["easy"], "center", {}, {}, {"name": "Aldermoor"}, "realm")
	if plain.prov_rename.has(plain.capital):
		errs.append("capital: renamed with no name given")
	# multiplayer: another player's capital, in every copy
	var m := Game.new_world("ember", "cormac", ["human", "easy"], "center", {}, {}, {"name": "Hosts", "capital": "Hostburg"}, "realm", [],
		{0: {"nation": {"name": "Ann's Bog", "capital": "Mirehold"}, "race": "swamp"}})
	var o: int = m.seat_ids()[1]
	if m.prov_name(m.seats[o].capital) != "Mirehold" or m.prov_name(m.capital_of(Game.HOST)) != "Hostburg":
		errs.append("capital: the players' capitals are %s and %s" % [m.prov_name(m.capital_of(Game.HOST)), m.prov_name(m.seats[o].capital)])


func _scouts(errs: Array) -> void:
	var g := Game.new_world("ember", "cormac", ["moderate"], "center")
	g.ai_frozen = true
	var o: int = g.nations.keys()[0]
	var N: Dictionary = g.nations[o]
	var u = null
	for v in g.units:
		if v.owner == o and v.kind == g.WAYFINDER:
			u = v
	if u == null:
		errs.append("scouts: no computer Wayfinder")
		return
	# a gang two provinces off: the province is danger, and the way round it is taken when there is one
	var cap: int = g.capital_of(o)
	var far := -1
	var mid := -1
	for q in g.open_nbr[cap]:
		for r in g.open_nbr[q.q]:
			if r.q != cap and not g.open_nbr[cap].any(func(x): return x.q == r.q):
				var others: Array = g.open_nbr[cap].filter(func(x): return x.q != q.q and g.open_nbr[x.q].any(func(y): return y.q == r.q))
				if not others.is_empty():
					far = r.q
					mid = q.q
					break
		if far >= 0:
			break
	if far < 0:
		errs.append("scouts: no province with two ways to it near the capital (map changed?)")
		return
	var gang := g.spawn_bandit(mid)
	gang.troops = {"d-sword": 3}
	var D := Ai.scout_danger(g, N)
	if not D.has(mid):
		errs.append("scouts: a gang's province isn't danger")
	u.prov = cap
	u.path = []
	u.moving = false
	var xy: Array = g.slot_pos(cap, 5)
	u.x = xy[0]
	u.y = xy[1]
	if not g.order(u, far, true):
		errs.append("scouts: couldn't be sent round the gang")
	elif u.path.any(func(wp): return int(wp.get("enter", -1)) == mid):
		errs.append("scouts: walked through the gang's province (path %s)" % [u.path.map(func(wp): return wp.get("enter"))])
	# a loss: kept away from there for a while
	g.civ_killed(u, gang, g.t, false)
	if not N.get("wfLost", {}).has(u.prov) or not Ai.scout_danger(g, N).has(u.prov):
		errs.append("scouts: a Wayfinder's death isn't remembered")
	g.t += Ai.WF_LOST_FOR + 1.0
	gang.troops = {}
	if Ai.scout_danger(g, N).has(cap):
		errs.append("scouts: a death is remembered for good")


static func _write(path: String, text: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(text)
	f.close()


static func _rm(path: String) -> void:
	if not DirAccess.dir_exists_absolute(path):
		return
	for f in DirAccess.get_files_at(path):
		DirAccess.remove_absolute(path + "/" + f)
	for d in DirAccess.get_directories_at(path):
		_rm(path + "/" + d)
	DirAccess.remove_absolute(path)
