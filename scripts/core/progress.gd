class_name Progress
extends RefCounted
## 0.28.0: the campaign and challenges won, per profile (Profiles: progress.json in the profile's folder).
## {"won": {scenario id: {"version": the scenario's version when won, "time": fastest win in seconds, "date": "...",
## "choices": {choice: answer} of the latest win, "ever": {choice: [every answer it was won with]} (0.47.6)}}}
## What opens a scenario (Progress.locked_why): a campaign mission needs the one before it (by order, then title) won,
## and any scenario needs those in its "needs" won. 0.47.6: a branch (Scenario's "after") instead needs its mission won
## with its answer, and the mission after the branches needs any one of them won to its end.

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
## choices: what the player chose in it (Scenario's choices): this win's decide the next mission; every answer it was
## ever won with ("ever": {choice: [answers]}) keeps the mission behind it open.
static func record_win(id: String, v: int, t: float, choices := {}) -> void:
	if id == "":
		return
	var d := read()
	var was: Dictionary = d.won.get(id, {})
	var best: float = minf(float(was.get("time", INF)), t)
	d.won[id] = {"version": v, "time": int(best), "date": Time.get_date_string_from_system()}
	var ever: Dictionary = was.get("ever", {}).duplicate(true)
	for k in choices:
		if not ever.has(k):
			ever[k] = []
		if not ever[k].has(str(choices[k])):
			ever[k].append(str(choices[k]))
	if not ever.is_empty():
		d.won[id].choices = choices.duplicate()
		d.won[id].ever = ever
	write(d)


## 0.47.20: whether a mission was ever won as A says ({"mission", "what": a choice or "" for any win, "answer"}).
static func won_with(A: Dictionary) -> bool:
	var W: Dictionary = read().won
	if not W.has(A.get("mission", "")):
		return false
	return str(A.get("what", "")) == "" or W[A.mission].get("ever", {}).get(A.what, []).has(str(A.get("answer", "")))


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
			var last: Dictionary = read().won.get(id, {}).get("choices", {})
			for x in own:   # (0.47.6: a branch the latest win here leads to)
				var A: Dictionary = x.after
				if A.get("mission", "") == id and (A.what == "" or str(last.get(A.what, "")) == A.answer):
					return x
			for i in range(own.find(h) + 1, own.size()):
				if own[i].after.is_empty():
					return own[i]
	return {}


## The missions of list all that a mission without a branch of its own (h) follows: the one before it, or, after
## branches, the last mission of each branch (any of them will do).
static func _before(h: Dictionary, all: Array) -> Array:
	var i := all.find(h) - 1
	if i < 0:
		return []
	if all[i].after.is_empty():
		return [all[i].id]
	var B := []
	while i >= 0 and not all[i].after.is_empty():
		B.append(all[i])
		i -= 1
	return B.filter(func(b): return not B.any(func(x): return x.after.mission == b.id)).map(func(b): return b.id)


## Why scenario h (from scenarios(), in list all) isn't open yet, or "" when it is.
static func locked_why(h: Dictionary, all: Array, prog := {}) -> String:
	var W: Dictionary = (prog if not prog.is_empty() else read()).won
	var titles := {}
	for x in all:
		titles[x.id] = x.title
	var need: Array = h.needs.duplicate()
	var A: Dictionary = h.get("after", {})
	if not A.is_empty():   # (0.47.6: a branch: only by winning that mission with that answer)
		if not W.has(A.mission):
			return "Win %s first" % titles.get(A.mission, A.mission)
		if A.what != "" and not W[A.mission].get("ever", {}).get(A.what, []).has(A.answer):
			return "Win %s with another choice first" % titles.get(A.mission, A.mission)
	elif h.kind == "campaign":
		var B := _before(h, all)
		if B.size() == 1:
			need.push_front(B[0])
		elif not B.is_empty() and not B.any(func(id): return W.has(id)):
			return "Win %s first" % " or ".join(B.map(func(id): return str(titles.get(id, id))))
	for id in need:
		if not W.has(id):
			return "Win %s first" % titles.get(id, id)
	return ""
