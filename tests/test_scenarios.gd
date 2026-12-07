extends RefCounted
## 0.22.0 scenarios (Scenario). Every scenario in res://scenarios/ (and the one in tests/fixtures/scenarios/): it
## reads, has nothing wrong with it, plays for a minute, and a save of it loads into the same game. Then a made-up
## one: the island's size, no unique places, what check() catches, the setup (starts, names, nations, settlements,
## buildings, units, stock, research, exploring, wars, alliances), the switches, and saves that carry the map.

const FIXTURE := "res://tests/fixtures/scenarios/"


func run() -> Array:
	var errs := []
	var keep := Game.QUESTS
	Game.QUESTS = false
	for path in Scenario.list() + Scenario.list(FIXTURE):
		_every(path, errs)
	_made(errs)
	_switches(errs)
	if not FileAccess.get_file_as_string("res://export_presets.cfg").contains("scenarios/*.json"):
		errs.append("export: the scenarios aren't packed into the game (export_presets.cfg include_filter)")
	Game.QUESTS = keep
	return errs


func _every(path: String, errs: Array) -> void:
	var sc := Scenario.read(path)
	if sc.is_empty():
		errs.append("%s: can't be read" % path)
		return
	if sc.id + Scenario.EXT != path.get_file():
		errs.append("%s: its id is %s" % [path, sc.id])
	var why := Scenario.check(sc)
	if not why.is_empty():
		errs.append("%s: %s" % [path, "; ".join(why)])
		return
	var g := Scenario.start(sc)
	g.paused = false
	for i in 1200:
		g.step_fixed()
	var h := Game.load_text(g.save_text())
	if h == null or h.checksum() != g.checksum():
		errs.append("%s: a save doesn't load into the same game" % path)


func _setup() -> Dictionary:
	var sc := Scenario.make("made", "ember", 40)
	var n: int = sc.map.provinces.size()
	var land := range(n).filter(func(i): return not sc.map.provinces[i].get("lake", false))
	sc.land = land
	sc.player.start = land[0]
	sc.player.nation = {"name": "Aldermoor", "capital": "Highcrest"}
	sc.player.leaders = ["havva", "alma"]
	sc.computers = [{"race": "swamp", "start": land[land.size() / 2], "leader": "taal", "ai": "moderate", "nation": {"name": "Bog Kings", "color": 3, "emblem": "skull"}},
		{"race": "wood", "start": land[land.size() - 1], "leader": "", "ai": "easy", "nation": {}}]
	sc.map.names = {land[1]: "Lockwood"}
	return sc


func _made(errs: Array) -> void:
	var sc := _setup()
	var land: Array = sc.land
	if sc.map.provinces.size() != 40:
		errs.append("make: %d provinces, not 40" % sc.map.provinces.size())
	if sc.map.unique.values().any(func(v): return v >= 0):
		errs.append("make: a new scenario has unique places")
	# what check() catches
	var bad := sc.duplicate(true)
	bad.computers[1].start = land[0]
	bad.player.leaders = ["taal"]
	bad.computers[0].race = "elf"
	bad.computers[1].ai = "hard"
	bad.preset.buildings = [{"prov": land[2], "owner": 1, "type": "farm"}]
	var why := Scenario.check(bad)
	for want in ["start in the same province", "isn't one of Player 1's race", "race elf", "isn't Player 1's", "rule set hard"]:
		if not why.any(func(e): return e.contains(want)):
			errs.append("check: \"%s\" wasn't caught (%s)" % [want, why])
	var none := sc.duplicate(true)
	none.player.start = -1
	if not Scenario.check(none).any(func(e): return e.contains("Player 1 has no start")):
		errs.append("check: a missing start wasn't caught")
	# the setup
	sc.preset.settlements = [{"prov": land[1], "owner": 1, "stage": 1}, {"prov": land[3], "owner": 2, "stage": 0}]
	sc.preset.buildings = [{"prov": land[1], "owner": 1, "type": "farm"}, {"prov": land[0], "owner": 1, "type": "barracks"}]
	sc.preset.units = [{"prov": land[0], "owner": 1, "troops": {"d-sword": 6}}, {"prov": land[1], "owner": 1, "kind": "mason"},
		{"prov": land[3], "owner": 2, "troops": {"d-sw-axe": 4}}]
	sc.preset.stock = {1: {"gold": 999, "wood": 5}, 2: {"food": 777}}
	sc.preset.techs = {1: ["roads"]}
	sc.preset.explored = {1: [land[land.size() - 1]]}
	sc.preset.wars = [[1, 3]]
	sc.preset.alliances = [[2, 3]]
	why = Scenario.check(sc)
	if not why.is_empty():
		errs.append("check: a good scenario has problems: %s" % [why])
		return
	Scenario.write("user://test_scenario.json", sc)
	var back := Scenario.read("user://test_scenario.json")
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_scenario.json"))
	if back.is_empty() or back.map.provinces.size() != 40 or back.preset.stock.get(1, {}).get("gold") != 999 or back.map.names.get(land[1]) != "Lockwood":
		errs.append("file: a scenario doesn't come back as written")
		return
	var g := Scenario.start(back, "alma")
	var ids: Dictionary = g.scn.slots
	if g.world.mode != "scenario" or g.scn.id != "made" or ids.size() != 3:
		errs.append("start: not a scenario game (%s, %s)" % [g.world.mode, g.scn])
	if g.leader != "alma" or Scenario.start(back, "taal").leader != "havva":
		errs.append("start: the leaders allowed aren't kept to (%s)" % g.leader)
	if g.capital != land[0] or g.prov_name(g.capital) != "Highcrest" or g.prov_name(land[1]) != "Lockwood":
		errs.append("start: capital %d %s, locked %s" % [g.capital, g.prov_name(g.capital), g.prov_name(land[1])])
	var N2: Dictionary = g.nations.get(ids[2], {})
	var N3: Dictionary = g.nations.get(ids[3], {})
	if N2.get("capital") != land[land.size() / 2] or N2.get("name") != "Bog Kings" or N2.get("leader") != "taal" or N2.get("emblem") != "skull" or g.race_of.get(ids[2]) != "swamp":
		errs.append("start: Player 2 is %s" % [[N2.get("capital"), N2.get("name"), N2.get("leader"), N2.get("emblem"), g.race_of.get(ids[2])]])
	if N3.get("capital") != land[land.size() - 1] or g.race_of.get(ids[3]) != "wood":
		errs.append("start: Player 3 is %s" % [[N3.get("capital"), g.race_of.get(ids[3])]])
	if g.nation_of(land[1]) != Game.HOST or g.buildings[land[1]].stage != 1 or g.nation_of(land[3]) != ids[2]:
		errs.append("start: the settlements aren't there")
	if not g.extras.get(land[1], []).any(func(x): return x.type == "farm") or not g.extras.get(land[0], []).any(func(x): return x.type == "barracks"):
		errs.append("start: the buildings aren't there")
	if not g.units.any(func(u): return u.owner == Game.HOST and u.kind == "army" and u.troops.get("d-sword", 0) == 6) \
			or not g.units.any(func(u): return u.owner == Game.HOST and u.kind == g.MASON and u.prov == land[1]) \
			or not g.units.any(func(u): return u.owner == ids[2] and u.kind == "army" and u.troops.get("d-sw-axe", 0) == 4):
		errs.append("start: the units aren't there")
	if g.stock.gold != 999 or g.stock.wood != 5 or N2.stock.food != 777:
		errs.append("start: the stock is %s and %s" % [g.stock, N2.stock])
	if not g.has_tech("roads"):
		errs.append("start: Player 1 doesn't know Roads")
	if not g.explored.has(land[land.size() - 1]):
		errs.append("start: the province given isn't explored")
	if not g.at_war(Game.HOST, ids[3]) or not g.allied(ids[2], ids[3]):
		errs.append("start: the war or the alliance isn't on")
	# the save carries the map: it loads with no seed to make it from
	g.paused = false
	for i in 600:
		g.step_fixed()
	var d = SaveCodec.from_text(g.save_text())
	if not (d is Dictionary) or not d.has("map") or d.map.provinces.size() != 40:
		errs.append("save: the map isn't in it")
		return
	var h := Game.from_save(d)
	if h.checksum() != g.checksum() or h.prov_name(land[1]) != "Lockwood" or h.scn.get("id") != "made":
		errs.append("save: it doesn't load into the same game")
	for i in 600:
		g.step_fixed()
		h.step_fixed()
	if h.checksum() != g.checksum():
		errs.append("save: the loaded game goes another way")


func _switches(errs: Array) -> void:
	var sc := _setup()
	var on := Scenario.start(sc)
	if on.units.all(func(u): return not u.get("bandit", false)) and on.units.all(func(u): return u.get("boss") == null):
		errs.append("switches: with every switch on there are no gangs, monsters or bosses (a 40-province island?)")
	for k in Scenario.SWITCHES:
		sc.switches[k] = false
	var g := Scenario.start(sc)
	if g.units.any(func(u): return u.get("bandit", false) or u.get("boss") != null or u.get("monster") != null):
		errs.append("switches: monsters, gangs or bosses with them off")
	if not g.setpieces.is_empty() or not g.travelers.is_empty() or g.quests_on:
		errs.append("switches: ruins, travelers or quests with them off")
	if g.dip_request(g.scn.slots[2], "alliance", {"vs": 0}) != null:
		errs.append("switches: a computer nation made a request with computer diplomacy off")
	sc.switches.quests = true
	var q := Scenario.start(sc)
	if not q.quests_on or q.star_next >= 0 or not q.digs.is_empty():
		errs.append("switches: quests on but stars and relics off: %s, star %s, %d digs" % [q.quests_on, q.star_next, q.digs.size()])
