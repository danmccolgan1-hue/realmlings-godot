class_name Progress
extends RefCounted
## 0.28.0: the campaign and challenges won, per profile (Profiles: progress.json in the profile's folder).
## {"won": {scenario id: {"version": the scenario's version when won, "time": fastest win in seconds, "date": "..."}}}
## What opens a scenario (Progress.locked_why): a campaign mission needs the one before it (by order, then title) won,
## and any scenario needs those in its "needs" won.

const FILE := "progress.json"


static func read() -> Dictionary:
	var p := Profiles.path(FILE)
	var d = JSON.parse_string(FileAccess.get_file_as_string(p)) if FileAccess.file_exists(p) else null
	if not (d is Dictionary):
		d = {}
	if not (d.get("won") is Dictionary):
		d.won = {}
	return d


static func write(d: Dictionary) -> void:
	DirAccess.make_dir_recursive_absolute(Profiles.path(""))
	var f := FileAccess.open(Profiles.path(FILE), FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(d, " "))
		f.close()


static func won(id: String) -> bool:
	return read().won.has(id)


## Scenario id was won (version v, in t seconds): kept with the fastest time.
static func record_win(id: String, v: int, t: float) -> void:
	if id == "":
		return
	var d := read()
	var was: Dictionary = d.won.get(id, {})
	var best: float = minf(float(was.get("time", INF)), t)
	d.won[id] = {"version": v, "time": int(best), "date": Time.get_date_string_from_system()}
	write(d)


## The game's scenarios of kind (campaign or challenge), in their order: [{path, id, title, blurb, order, needs,
## race, leaders}], without their maps (Scenario.header).
static func scenarios(kind: String, dir := Scenario.DIR) -> Array:
	var out := []
	for path in Scenario.list(dir):
		var h := Scenario.header(path)
		if not h.is_empty() and h.kind == kind:
			out.append(h)
	out.sort_custom(func(a, b): return a.order < b.order if a.order != b.order else a.title.naturalnocasecmp_to(b.title) < 0)
	return out


## 0.47.3: the campaign mission after mission id (its race's campaign, in order), as scenarios() lists it; {} when id
## isn't a campaign mission, or is the last.
static func next_mission(id: String, dir := Scenario.DIR) -> Dictionary:
	var all := scenarios("campaign", dir)
	for h in all:
		if h.id == id:
			var own := all.filter(func(x): return x.race == h.race)
			var i := own.find(h)
			return own[i + 1] if i + 1 < own.size() else {}
	return {}


## Why scenario h (from scenarios(), in list all) isn't open yet, or "" when it is.
static func locked_why(h: Dictionary, all: Array, prog := {}) -> String:
	var W: Dictionary = (prog if not prog.is_empty() else read()).won
	var titles := {}
	for x in all:
		titles[x.id] = x.title
	var need: Array = h.needs.duplicate()
	if h.kind == "campaign":
		var i := all.find(h)
		if i > 0:
			need.push_front(all[i - 1].id)
	for id in need:
		if not W.has(id):
			return "Win %s first" % titles.get(id, id)
	return ""
