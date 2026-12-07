extends RefCounted
## 0.28.0: the Campaign and Challenges menus and what's won (Progress, per profile). The scenarios in their order; a
## campaign mission opens when the one before it is won, any scenario when its "needs" are won; wins keep the fastest
## time; each profile has its own; the scenario's order and needs survive the file; the menu's cards.

const BASE := "user://test_campaign/"


func run() -> Array:
	var errs := []
	var keep := [Profiles.root, Profiles.current_path, Profiles._cur]
	_rm(BASE)
	DirAccess.make_dir_recursive_absolute(BASE + "scn")
	Profiles.root = BASE + "profiles/"
	Profiles.current_path = BASE + "profile.json"
	Profiles._cur = ""
	Profiles.create("One")
	Profiles.create("Two")
	Profiles._cur = "One"
	var base := Scenario.read("res://tests/fixtures/scenarios/trial.json")
	var items := [["c2", "campaign", 2, "Two Rivers", []], ["c1", "campaign", 1, "The Landing", []], ["c3", "campaign", 3, "Winter", []],
		["x1", "challenge", 0, "Rush", ["c2"]], ["x2", "challenge", 0, "Arena", []]]
	for it in items:
		var sc := base.duplicate(true)
		sc.id = it[0]
		sc.kind = it[1]
		sc.order = it[2]
		sc.title = it[3]
		sc.needs = it[4]
		Scenario.write(BASE + "scn/%s.json" % it[0], sc)
	# the file keeps order and needs; the check refuses a scenario that needs itself
	var back := Scenario.read(BASE + "scn/x1.json")
	if back.order != 0 or back.needs != ["c2"] or back.kind != "challenge":
		errs.append("file: order %s, needs %s" % [back.order, back.needs])
	back.needs = ["x1"]
	if not Scenario.check(back).any(func(e): return e.contains("needs itself")):
		errs.append("check: needing itself isn't a problem")
	var camp := Progress.scenarios("campaign", BASE + "scn/")
	var chal := Progress.scenarios("challenge", BASE + "scn/")
	if camp.map(func(h): return h.id) != ["c1", "c2", "c3"] or chal.map(func(h): return h.id) != ["x2", "x1"]:
		errs.append("lists: %s / %s" % [camp.map(func(h): return h.id), chal.map(func(h): return h.id)])
	if camp[0].race != base.player.race or camp[0].title != "The Landing" or camp[0].path != BASE + "scn/c1.json":
		errs.append("header: %s" % [camp[0]])
	# what's open
	var why := func(h, all): return Progress.locked_why(h, all)
	if why.call(camp[0], camp) != "" or why.call(camp[1], camp) != "Win The Landing first" or why.call(chal[0], chal) != "" or why.call(chal[1], chal) == "":
		errs.append("locks at the start: %s" % [[why.call(camp[0], camp), why.call(camp[1], camp), why.call(chal[0], chal), why.call(chal[1], chal)]])
	Progress.record_win("c1", 1, 800.4)
	Progress.record_win("c1", 1, 700.0)
	Progress.record_win("c1", 1, 750.0)
	if not Progress.won("c1") or int(Progress.read().won.c1.time) != 700:
		errs.append("wins: %s" % [Progress.read()])
	if why.call(camp[1], camp) != "" or why.call(camp[2], camp) == "":
		errs.append("locks after winning c1: %s %s" % [why.call(camp[1], camp), why.call(camp[2], camp)])
	Progress.record_win("c2", 1, 900.0)
	if why.call(chal[1], chal) != "":
		errs.append("a challenge that needs c2 is still locked")
	# the menu's cards: one each, Play on the open ones only
	var s := StartScreen.new()
	s.scn_dir = BASE + "scn/"
	s.screens = {"campaign": VBoxContainer.new()}
	s._build_scenarios("campaign")
	s._fill_scenarios("campaign")
	var cards: Array = s.scn_lists.campaign.get_children()
	var plays := []
	for c in cards:
		plays.append(_buttons(c).filter(func(b): return b.text.begins_with("Play")).size())
	if cards.size() != 3 or plays != [1, 1, 1]:
		errs.append("menu: %d cards, Play buttons %s" % [cards.size(), plays])
	Progress.record_win("c3", 1, 60.0)
	# another profile has won nothing
	Profiles._cur = "Two"
	if Progress.won("c1") or why.call(camp[1], camp) == "":
		errs.append("profiles: the second profile shares the first one's wins")
	s._fill_scenarios("campaign")
	plays = []
	for c in s.scn_lists.campaign.get_children():
		if not c.is_queued_for_deletion():
			plays.append(_buttons(c).filter(func(b): return b.text.begins_with("Play")).size())
	if plays != [1, 0, 0]:
		errs.append("menu (second profile): Play buttons %s" % [plays])
	s.screens.campaign.free()
	s.free()
	Profiles.root = keep[0]
	Profiles.current_path = keep[1]
	Profiles._cur = keep[2]
	_rm(BASE)
	return errs


func _buttons(n: Node) -> Array:
	var out := []
	for c in n.get_children():
		if c is Button:
			out.append(c)
		out.append_array(_buttons(c))
	return out


func _rm(dir: String) -> void:
	if not DirAccess.dir_exists_absolute(dir):
		return
	for f in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir + f)
	for d in DirAccess.get_directories_at(dir):
		_rm(dir + d + "/")
	DirAccess.remove_absolute(dir)
