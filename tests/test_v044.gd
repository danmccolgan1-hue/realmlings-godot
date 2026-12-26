extends RefCounted
## 0.44.18 (Daniel): a Wayfinder may be sent into a province with bandits or a boss: he explores it and runs back.
## 0.45.0: a scenario's research a player can never take; the campaign leaders.


func run() -> Array:
	var errs := []
	var keep := Game.QUESTS
	Game.QUESTS = false
	for ld in ["finn", "taal", "cerathon"]:   # (a Wayfinder, a Strider, a Scout)
		for kind in ["bandits", "boss"]:
			_scout(errs, kind, ld)
	_banned(errs)
	_campaign_leaders(errs)
	_bandit_map(errs)
	Game.QUESTS = keep
	return errs


func _banned(errs: Array) -> void:
	var sc := Scenario.make("t-banned", "banned", 40)
	sc.player.start = 5
	sc.preset.banned = {1: ["school-death", "forge"]}
	var g := Scenario.start(sc, "cormac")
	if g.tech_for(g.TECH_BY_ID["school-death"]) or g.tech_for(g.TECH_BY_ID["forge"]):
		errs.append("banned: a shut technology is still open to the player")
	if not g.tech_for(g.TECH_BY_ID["school-life"]):
		errs.append("banned: a school that wasn't shut is closed")
	if g.pick_school("death"):
		errs.append("banned: the player could pick Necromancy")
	g.tech.gov.done.clear()
	for tr in ["gov", "mil"]:
		for i in 30:
			g.draw_options(tr)
			if g.tech[tr].opts.has("forge"):
				errs.append("banned: the Forge was offered")
				break


func _campaign_leaders(errs: Array) -> void:
	var LD: Dictionary = GameData.c("LEADERS")
	for id in ["ensign_martin", "captain_martin", "captain_anders"]:
		if not LD.has(id) or LD[id].race != "realm" or not LD[id].get("campaign", false):
			errs.append("campaign leader %s missing" % id)
	var g := Game.new_world("camp", "random", ["moderate"], "coast", {}, {})
	for i in 40:
		g.assign_leader0("random")
		if LD[g.leader].get("campaign", false):
			errs.append("a random leader was a campaign one (%s)" % g.leader)
			break
	var sc := Scenario.make("t-camp", "camp", 40)
	sc.player.start = 5
	sc.player.leaders = ["captain_anders"]
	var h := Scenario.start(sc, "captain_anders")
	if h.leader != "captain_anders":
		errs.append("the scenario's campaign leader wasn't used (%s)" % h.leader)
	var mine := h.units.filter(func(u): return u.owner == Game.HOST)
	if not mine.is_empty():
		errs.append("a campaign leader started with units: %s" % [mine.map(func(u): return u.kind)])
	if not h.buildings.has(h.capital):
		errs.append("a campaign leader started without a capital")


var clock := 1.0


func _scout(errs: Array, kind: String, ld: String) -> void:
	var g := Game.new_practice("ember", ld)
	kind = "%s (%s)" % [kind, g.race()]
	g.started = true
	g.paused = false
	var w = null
	for u in g.units:
		if u.owner == Game.LOCAL and u.kind == g.WAYFINDER:
			w = u
	if w == null:
		errs.append("%s: no Wayfinder to test with" % kind)
		return
	var q := -1
	for n in g.all_nbr[w.prov]:
		if not g.buildings.has(n) and g.open_nbr[w.prov].any(func(e): return e.q == n):
			q = n
			break
	var foe := g.new_army(q, {"d-sword": 10})
	foe.owner = Game.RAIDERS
	foe.bandit = true
	foe.seen = true
	if kind.begins_with("boss"):
		foe.boss = "test"
		foe.name = "a test monster"
	g.wf.erase(q)
	g.known.erase(q)
	g.compute_fog()
	var home: int = w.prov
	if not g.do("order", [w, q]):
		errs.append("%s: a Wayfinder can't be sent into a province with %s (%s)" % [kind, kind, g.wayfinder_no_route(w, q)])
		return
	for i in 600:
		clock += 0.1
		g.update(clock)
	if not g.explored.has(q):
		errs.append("%s: the province wasn't explored" % kind)
	if not g.units.has(w):
		errs.append("%s: the Wayfinder died" % kind)
	elif w.prov == q:
		errs.append("%s: the Wayfinder stayed in the province" % kind)
	elif w.prov != home:
		errs.append("%s: the Wayfinder ran to %d, not back home %d" % [kind, w.prov, home])



## 0.45.1: Bandit Gangs placed by hand (they drop the Bandits' Map), a hidden prize site, a dig of gold.
func _bandit_map(errs: Array) -> void:
	var sc := Scenario.make("t-map", "bmap", 40)
	sc.player.start = 5
	var far := -1
	for p in range(sc.map.provinces.size() - 1, 0, -1):
		if not sc.map.provinces[p].get("lake", false) and p != 5:
			far = p
			break
	sc.preset.gangs = [{"prov": far, "troops": {"d-sword": 6}, "drop": "bmap"}]
	sc.preset.digs = [{"prov": far - 1, "item": "bmap_hoard", "gold": 0, "wood": 0, "food": 0, "tech": "", "shown": false},
		{"prov": far - 2, "item": "", "gold": 300, "wood": 0, "food": 0, "tech": "", "shown": true}]
	sc.preset.deposits = [far - 3]
	sc.preset.deposits_only = true
	var keep := Game.QUESTS
	Game.QUESTS = true
	var g := Scenario.start(Scenario.normalize(sc), "cormac")
	var deps := []
	for p in g.yields.size():
		if g.yields[p].deposit:
			deps.append(p)
	if deps != [far - 3]:
		errs.append("gold deposits: %s, want only %d" % [deps, far - 3])
	Game.QUESTS = keep
	var gangs := g.units.filter(func(u): return u.get("bandit", false) and u.prov == far and u.get("monster") == null)
	if gangs.is_empty() or int(gangs[0].troops.get("d-sword", 0)) != 6 or str(gangs[0].get("drop", "")) != "bmap":
		errs.append("bandit map: the gang wasn't placed as set (%s)" % [gangs])
	if not g.quest_pick.has("banditmap"):
		errs.append("bandit map: the quest didn't join the game")
	if not g.digs.has(far - 1) or not g.digs[far - 1].get("hidden", false):
		errs.append("bandit map: the hoard's site isn't hidden")
	elif g.in_seat(Game.HOST, func(): return Quests.dig_seen(g, far - 1)):
		errs.append("bandit map: the hidden site can be seen")
	if gangs.size() > 0:
		var win = g.in_seat(Game.HOST, func(): return g.new_army(far, {"d-sword": 5}))
		Quests.gang_dropped(g, gangs[0], {"start": {Game.HOST: 1}, "prov": far})
		if Quests.carried(g, Game.HOST, "bmap") + Quests.count(g, Game.HOST, "bmap") == 0:
			errs.append("bandit map: the army that beat the gang isn't carrying its piece")
		elif not (win.get("bag", []) as Array).has("bmap"):
			errs.append("bandit map: the piece isn't in the winning army's bag")
	Quests.acquire(g, Game.HOST, "banditmap")
	Quests.advance(g, Game.HOST, "banditmap")
	if g.digs.get(far - 1, {}).get("hidden", true):
		errs.append("bandit map: the whole map didn't show the hoard's site")
	var gold0: float = g.stock.gold
	Quests.complete(g, Game.HOST, "banditmap")
	if int(g.stock.gold - gold0) != 1000:
		errs.append("bandit map: the hoard gave %d gold, not 1000" % int(g.stock.gold - gold0))
	var w = null
	for u in g.units:
		if u.owner == Game.HOST and u.kind == g.WAYFINDER:
			w = u
	if w != null:
		var g1: float = g.stock.gold
		Quests.dug_up(g, w, far - 2)
		if int(g.stock.gold - g1) != 300 or g.digs.has(far - 2):
			errs.append("dig of gold: gave %d (want 300)" % int(g.stock.gold - g1))
