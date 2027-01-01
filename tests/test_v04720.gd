extends RefCounted
## 0.47.20: speakers who lead no nation, the campaign's artifacts, and Reliquaries placed in the editor.

const V12 := preload("res://tests/test_v04712.gd")


func run() -> Array:
	var errs := []
	for id in ["necromancer_captive", "swampling_envoy", "admiral_acosta", "seraphinous"]:
		if not Scenario.speakers().any(func(x): return x[0] == id) or Scenario.leaders_of("realm").any(func(x): return x[0] == id) or Scenario.leaders_of("swamp").any(func(x): return x[0] == id):
			errs.append("%s isn't a speaker, or can be a nation's leader" % id)
		if Hud.leader_icon(id) == null:
			errs.append("%s has no portrait" % id)
	var sc: Dictionary = V12.new()._mission(2)
	sc.switches.quests = true
	sc.computers[0].race = "swamp"
	sc.computers[0].leader = ""
	var home: int = sc.player.start
	sc.preset.buildings.append_array([{"prov": home, "owner": 1, "type": "reliquary", "items": ["star"]},
		{"prov": int(sc.computers[0].start), "owner": 2, "type": "reliquary", "items": ["trmap"]}])
	sc.preset.techs[1] = ["w-bastard", "w-longsword", "a-chain1", "a-chain2", "a-chain3", "a-plate1", "a-plate2", "s-round"]
	Scenario.write("user://t20.json", Scenario.normalize(sc))
	var nz := Scenario.read("user://t20.json")
	var bad := Scenario.check(nz)
	if not bad.is_empty():
		errs.append("check: %s" % [bad])
	var g := Scenario.start(nz)
	g.started = true
	var ai: int = g.scn.slots[2]
	if Quests.items_of(g, ai) != ["trmap"] or Quests.items_of(g, 1) != ["star"]:
		errs.append("the Reliquaries hold %s and %s" % [Quests.items_of(g, 1), Quests.items_of(g, ai)])
	if not g.quest_pick.has("treasure"):
		errs.append("the map's quest isn't in the game")
	var T := {}
	for id in ["horse-training", "harvest", "w-pike"]:
		if g.TECH_BY_ID.has(id):
			T[id] = [g.tech_cost(g.TECH_BY_ID[id])]
	var rider := [g.stats_of("d-rider", 1).hp, g.leader_upkeep_cut({"d-rider": 4}, 1), g.mana_regen(1)]
	# dug up with a full bag and no room: an artifact is the nation's all the same, and lies in no Reliquary
	var u: Dictionary = g.mk_unit(g.next_id, g.WAYFINDER, "Scout", g.capital, 0)
	g.next_id += 1
	u.bag = ["star"]
	g.units.append(u)
	for id in ["locket", "council"]:
		g.digs[g.capital] = {"item": id, "shown": true, "star": false}
		Quests.dug_up(g, u, g.capital)
	Quests.drop(g, g.capital, ["darkorb"])
	Quests.open_chest(g, u, g.capital)
	if g.artifacts.get(1, []) != ["locket", "council", "darkorb"] or Quests.items_of(g, 1) != ["star"] or g.chests.has(g.capital):
		errs.append("artifacts %s, Reliquary %s, chests %s" % [g.artifacts, Quests.items_of(g, 1), g.chests])
	for id in T:
		T[id].append(g.tech_cost(g.TECH_BY_ID[id]))
	if T["horse-training"][1] != roundi(T["horse-training"][0] * 0.5) or T["w-pike"][1] != T["w-pike"][0]:
		errs.append("research costs %s" % T)
	var mag: Dictionary = g.TECHS.filter(func(x): return x.tree == "mag")[0]
	if not is_equal_approx(Quests.tech_mult(g, 1, mag), 0.75):
		errs.append("magic research isn't cheaper")
	var r2 := [g.stats_of("d-rider", 1).hp, g.leader_upkeep_cut({"d-rider": 4}, 1), g.mana_regen(1)]
	if not is_equal_approx(r2[0], rider[0] * 1.1) or r2[1] != rider[1] + 4 or r2[2] != rider[2] + 10:
		errs.append("riders' health, food, mana: %s, then %s" % [rider, r2])
	if not is_equal_approx(g.stats_of("d-rider", ai).hp, rider[0]) and g.leader_of(ai).id != "hisola":
		errs.append("the locket works for another nation")
	# the Army of the Dead
	var n := g.units.size()
	if not g.do("raise_dead", []) and g.units.size() == n:
		errs.append("no dead: %s" % g.raise_dead_why())
	var a: Dictionary = g.units[-1]
	var k := "dead-longsword-chain3"
	if a.troops != {k: 5} or a.prov != g.capital or g.unit_defs[k].name != "Undead Soldier" or not Art.is_ghoul(g, a, 1, k):
		errs.append("the dead: %s in %s" % [a.troops, a.prov])
	if g.retro_plan(a, "d-sword").n != 0:
		errs.append("the dead can be retrofitted")
	if g.raise_dead_why() == null:
		errs.append("no cooldown")
	g.cd["darkorb"] = g.t
	if g.raise_dead_why() != null:
		errs.append("not ready after the cooldown: %s" % g.raise_dead_why())
	var g2 := Game.load_text(g.save_text())
	if g2 == null or not g2.DSTATS.has(k) or not g2.has_art(1, "darkorb"):
		errs.append("lost in a save")
	# its button is on the capital's card
	var hud := Hud.new()
	hud.game = g
	hud.prov = g.capital
	hud.part = "settlement"
	var b: Array = hud.part_commands().filter(func(c): return c != null and c.id == "raise_dead")
	if b.size() != 1 or b[0].why != null or Hud.icon(b[0].icon_path) == null:
		errs.append("the capital's card: %s" % [b])
	hud.free()
	# the campaign's own map: nine pieces show the Orb's site, digging it up gives the artifact and ends the quest
	sc.preset.buildings = [{"prov": home, "owner": 1, "type": "reliquary", "items": ["lmap", "lmap", "lmap", "lmap", "lmap", "lmap", "lmap", "lmap"]}]
	var site := -1
	for i in sc.map.provinces.size() if sc.map.has("provinces") else 0:
		if i != home and i != int(sc.computers[0].start):
			site = i
	if site < 0:
		site = range(40).filter(func(x): return x != home and x != int(sc.computers[0].start))[0]
	sc.preset.digs = [{"prov": site, "item": "darkorb"}]
	sc.triggers = [{"id": "t1", "name": "", "mode": "and", "repeat": false, "causes": [{"kind": "time", "cmp": "at_least", "n": 1.0}], "effects": [{"kind": "artifact", "player": 1, "what": "council"}]}]
	Profiles.root = "user://t20/"
	Progress.write({"won": {"M3": {"ever": {"deal": ["1"]}}}})
	sc.player.artifacts = [{"id": "locket", "after": {"mission": "M3", "what": "deal", "answer": "1"}}]
	var nz2 := Scenario.normalize(sc.duplicate(true))
	if not Scenario.check(nz2).is_empty():
		errs.append("check 2: %s" % [Scenario.check(nz2)])
	var g3 := Scenario.start(nz2)
	g3.started = true
	if not g3.has_art(1, "locket") or g3.has_art(1, "council") or not g3.digs[site].get("hidden", false):
		errs.append("the start: artifacts %s, site %s" % [g3.artifacts, g3.digs.get(site)])
	for i in 60:
		g3.paused = false
		g3.step_fixed()
	if not g3.has_art(1, "council"):
		errs.append("the trigger gave no artifact")
	Quests.deposit(g3, 1, "lmap")
	if not g3.digs[site].get("shown", false) or g3.digs[site].get("hidden", false):
		errs.append("nine pieces don't show the site: %s, %s" % [g3.digs.get(site), Quests.log_of(g3, 1)])
	var w3: Dictionary = g3.units.filter(func(x): return x.kind == g3.WAYFINDER and x.owner == 1)[0] if g3.units.any(func(x): return x.kind == g3.WAYFINDER and x.owner == 1) else u
	Quests.dug_up(g3, w3, site)
	if not g3.has_art(1, "darkorb") or Quests.log_of(g3, 1).get("lostmap", {}).get("state") != "done" or not Quests.items_of(g3, 1).is_empty():
		errs.append("the Orb: %s, %s, %s" % [g3.artifacts, Quests.log_of(g3, 1), Quests.items_of(g3, 1)])
	Progress.write({"won": {"M3": {"ever": {"deal": ["2"]}}}})
	if Scenario.start(Scenario.normalize(sc.duplicate(true))).has_art(1, "locket"):
		errs.append("the locket comes without the hard mode")
	return errs
