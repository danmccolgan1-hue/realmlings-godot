extends RefCounted
## 0.28.0: the Campaign and Challenges menus and what's won (Progress, per profile). The scenarios in their order; a
## campaign mission opens when the one before it is won, any scenario when its "needs" are won; wins keep the fastest
## time; each profile has its own; the scenario's order and needs survive the file; the race and campaign pages.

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
	# 0.47.0: the race pages: a button per open mission with only its name, the locked ones not shown
	var s := StartScreen.new()
	s.scn_dir = BASE + "scn/"
	var other := base.duplicate(true)   # (another race's campaign mission doesn't show or lock anything here)
	other.id = "w0"
	other.kind = "campaign"
	other.order = 0
	other.title = "Elsewhere"
	other.player.race = "wood" if base.player.race != "wood" else "swamp"
	Scenario.write(BASE + "scn/w0.json", other)
	var rc: String = "realm"
	if base.player.race != rc:
		errs.append("the trial scenario isn't a Realmling one")
	for n in ["campaign", "camp_realm"]:
		s.screens[n] = VBoxContainer.new()
	s._build_campaigns()
	s._build_campaign(rc)
	var races := _buttons(s.screens.campaign).filter(func(b): return b.text != "")
	if races.map(func(b): return b.text) != ["Realmling Campaign: Flight from Aeternus", "Swampling Campaign: The Blackmurk Consolidation", "Woodling Campaign: Our Lady of Victory"] or races.map(func(b): return b.disabled) != [false, true, true]:
		errs.append("race page: %s" % [races.map(func(b): return [b.text, b.disabled])])
	var names := func() -> Array:
		s._fill_campaign(rc)
		return s.scn_lists[rc].get_children().map(func(b): return b.text + (" (off)" if b.disabled else ""))
	var got: Array = names.call()
	if got != ["The Landing", "Two Rivers", "Winter"]:
		errs.append("campaign page, two won: %s" % [got])
	# another profile has won nothing
	Profiles._cur = "Two"
	if Progress.won("c1") or why.call(camp[1], camp) == "":
		errs.append("profiles: the second profile shares the first one's wins")
	got = names.call()
	if got != ["The Landing"]:
		errs.append("campaign page, none won: %s" % [got])
	# 0.47.3: choosing the campaign with its first mission not won plays that mission
	var stub := PlayStub.new()
	s.main = stub
	s._open_campaign(rc)
	if stub.played != [BASE + "scn/c1.json"]:
		errs.append("choosing the campaign: played %s" % [stub.played])
	var nx := Progress.next_mission("c1", BASE + "scn/")
	if nx.get("id", "") != "c2" or not Progress.next_mission("c3", BASE + "scn/").is_empty() or not Progress.next_mission("x1", BASE + "scn/").is_empty():
		errs.append("the mission after c1: %s" % [nx])
	# winning: kept as soon as the trigger with the Victory Card fires, before its wait is over
	var m := base.duplicate(true)
	m.id = "c1"
	m.quests = []
	m.triggers = [{"id": "t1", "name": "", "repeat": false, "mode": "and", "causes": [{"kind": "time", "cmp": "at_least", "n": 1.0}],
		"effects": [{"kind": "wait", "n": 5.0}, {"kind": "victory"}]}]
	var g := Scenario.start(m)
	var hud := ScenarioHud.new()
	hud.game = g
	hud.quest_key = "[]"
	hud._process(0.0)
	if Scenario.victory_sure(g) or Progress.won("c1"):
		errs.append("won before the trigger fired")
	g.t = 2.0
	Scenario.step(g)
	hud._process(0.0)
	if g.scn_run.result != "" or not Scenario.victory_sure(g) or not Progress.won("c1"):
		errs.append("the win isn't kept when its trigger fires (result \"%s\")" % g.scn_run.result)
	got = names.call()
	if got != ["The Landing", "Two Rivers"]:
		errs.append("campaign page, the first won: %s" % [got])
	g.scn.triggers[0].effects = [{"kind": "wait", "n": 5.0}, {"kind": "defeat"}, {"kind": "victory"}]
	if Scenario.victory_sure(g):
		errs.append("a Defeat Card before the Victory Card counts as a win")
	hud.free()
	for n in s.screens:
		s.screens[n].free()
	s.free()
	Profiles.root = keep[0]
	Profiles.current_path = keep[1]
	Profiles._cur = keep[2]
	_rm(BASE)
	return errs


class PlayStub:
	var played := []
	func play_scenario(p: String, _l := "") -> void:
		played.append(p)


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
