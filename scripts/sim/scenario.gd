class_name Scenario
extends RefCounted
## 0.22.0: scenarios (the campaign and challenges, made with the editor; docs: the project's scenario-editor-plan).
## A scenario file is JSON: its settings are plain (readable in git), its map is SaveCodec-encoded (every number kept
## exactly). Player numbers: 1 is the human, 2... the computer nations in the order of "computers".
##
## {
##   "format": 1, "id": "first-steps", "version": 1, "title": "...", "blurb": "...", "kind": "challenge" | "campaign",
##   "order": its place in the campaign or the challenges (0.28.0), "needs": [ids won before it opens] (0.28.0),
##   "map": <the world, as RealmGen makes it; "names": {prov: name} are its locked names; "unique": the places or -1>,
##   "switches": {"quests", "stars", "relics", "bandit_waves", "monsters", "boss", "ruins", "ai_diplomacy": bool},
##   "player": {"race": "realm", "leaders": ["havva", ...] (empty: any of the race's), "start": prov,
##              "nation": {"name", "color", "emblem", "secondary", "capital"}},
##   "computers": [{"race", "start", "leader", "ai": a rule set id (data/ai_rules.json: easy, moderate, difficult and
##              the scenarios' own; Ai.rule_set), "nation": {...}}],
##   "preset": {"settlements": [{"prov", "owner", "stage"}], "buildings": [{"prov", "owner", "type"}],
##              "units": [{"prov", "owner", "troops": {kind: n}} | {"prov", "owner", "kind": "mason" | "wayfinder"}],
##              "stock": {player: {gold, wood, food}}, "techs": {player: [id]}, "explored": {player: [prov]},
##              "banned": {player: [id]} (0.45.0: research that player can never take, schools of magic too),
##              "gangs": [{"prov", "troops": {kind: n}, "drop": item id or ""}] (0.45.1: Bandit Gangs that stay put),
##              "digs": [{"prov", "item": relic id or "", "gold", "wood", "food", "tech": id or "", "shown": bool}]
##              (0.45.1: dig sites; a quest's prize site stays hidden until its quest shows it),
##              "deposits": [prov] (0.45.2: Hidden Gold Deposits), "deposits_only": bool (no others at random),
##              "wars": [[a, b]], "alliances": [[a, b]]},
##   "triggers": [], "quests": []   (step 5)
## }

const FORMAT := 1
const DIR := "res://scenarios/"
const EXT := ".json"
const SWITCHES := ["quests", "stars", "relics", "bandit_waves", "monsters", "boss", "ruins", "ai_diplomacy"]
const RACES := ["realm", "swamp", "wood"]
const STAGES := [0, 1]   # (an outpost or a fort; a capital is the start)
const EDITOR_SCENE := "res://scenes/editor.tscn"   # (developers only: not in the game's exports)

## The editor's Test Play: the main scene plays this scenario file, and Return to main menu goes back to the editor.
static var test_play := ""


# --- files ---

## Every scenario file in the game (res://scenarios/), by path.
static func list(dir := DIR) -> Array:
	var out := []
	if not DirAccess.dir_exists_absolute(dir):
		return out
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(EXT):
			out.append(dir + f)
	out.sort()
	return out


## A scenario from its file ({} when it can't be read). Older formats are brought up to date.
static func read(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var d = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not (d is Dictionary) or not d.has("map"):
		return {}
	d.map = SaveCodec.decode(d.map)
	return normalize(upgrade(d))


## A scenario's file without its map (for the Campaign and Challenges menus): {path, id, version, title, blurb, kind,
## order, needs, race, leaders} ({} when it can't be read).
static func header(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var d = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not (d is Dictionary) or not d.has("map"):
		return {}
	var P: Dictionary = d.get("player", {})
	return {"path": path, "id": str(d.get("id", "")), "version": int(d.get("version", 1)), "title": str(d.get("title", d.get("id", ""))),
		"blurb": str(d.get("blurb", "")), "kind": str(d.get("kind", "challenge")), "order": int(d.get("order", 0)),
		"needs": d.get("needs", []).map(func(x): return str(x)), "race": str(P.get("race", "realm")),
		"leaders": P.get("leaders", []).map(func(x): return str(x))}


static func write(path: String, sc: Dictionary) -> void:
	var d := sc.duplicate(true)
	d.map = SaveCodec.encode(sc.map)
	d.format = FORMAT
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(JSON.stringify(d, " ", false))
	f.close()


## Bring an older scenario's settings up to this FORMAT (none yet: format 1 is the first).
static func upgrade(d: Dictionary) -> Dictionary:
	return d


## JSON keeps every number as a decimal and every key as text: the settings' whole numbers back to ints, and
## anything missing filled in.
static func normalize(d: Dictionary) -> Dictionary:
	d.id = str(d.get("id", ""))
	d.version = int(d.get("version", 1))
	d.title = str(d.get("title", d.id))
	d.blurb = str(d.get("blurb", ""))
	d.kind = str(d.get("kind", "challenge"))
	d.order = int(d.get("order", 0))
	d.needs = d.get("needs", []).map(func(x): return str(x))
	var sw := {}
	for k in SWITCHES:
		sw[k] = bool(d.get("switches", {}).get(k, true))
	d.switches = sw
	var P: Dictionary = d.get("player", {})
	P.race = str(P.get("race", "realm"))
	P.leaders = P.get("leaders", []).map(func(x): return str(x))
	P.start = int(P.get("start", -1))
	P.nation = _nation(P.get("nation", {}))
	d.player = P
	var C := []
	for c in d.get("computers", []):
		C.append({"race": str(c.get("race", "realm")), "start": int(c.get("start", -1)), "leader": str(c.get("leader", "")),
			"ai": str(c.get("ai", "moderate")), "nation": _nation(c.get("nation", {}))})
	d.computers = C
	var R: Dictionary = d.get("preset", {})
	var out := {}
	out.settlements = R.get("settlements", []).map(func(s): return {"prov": int(s.prov), "owner": int(s.owner), "stage": int(s.get("stage", 0))})
	out.buildings = R.get("buildings", []).map(func(b): return {"prov": int(b.prov), "owner": int(b.owner), "type": str(b.type)})
	out.units = []
	for u in R.get("units", []):
		var x := {"prov": int(u.prov), "owner": int(u.owner)}
		if u.has("troops"):
			var tr := {}
			for k in u.troops:
				tr[str(k)] = int(u.troops[k])
			x.troops = tr
		else:
			x.kind = str(u.get("kind", "mason"))
		out.units.append(x)
	out.stock = _by_player(R.get("stock", {}), func(v):
		var s := {}
		for k in v:
			s[str(k)] = int(v[k])
		return s)
	out.techs = _by_player(R.get("techs", {}), func(v): return v.map(func(x): return str(x)))
	out.banned = _by_player(R.get("banned", {}), func(v): return v.map(func(x): return str(x)))
	out.gangs = []
	for gg in R.get("gangs", []):
		var tr := {}
		for k in gg.get("troops", {}):
			tr[str(k)] = int(gg.troops[k])
		out.gangs.append({"prov": int(gg.prov), "troops": tr, "drop": str(gg.get("drop", ""))})
	out.deposits = R.get("deposits", []).map(func(x): return int(x))
	out.deposits_only = bool(R.get("deposits_only", false))
	out.digs = R.get("digs", []).map(func(x): return {"prov": int(x.prov), "item": str(x.get("item", "")), "gold": int(x.get("gold", 0)),
		"wood": int(x.get("wood", 0)), "food": int(x.get("food", 0)), "tech": str(x.get("tech", "")), "shown": bool(x.get("shown", false))})
	out.explored = _by_player(R.get("explored", {}), func(v): return v.map(func(x): return int(x)))
	out.wars = R.get("wars", []).map(func(w): return [int(w[0]), int(w[1])])
	out.alliances = R.get("alliances", []).map(func(w): return [int(w[0]), int(w[1])])
	d.preset = out
	d.quests = d.get("quests", []).map(func(Q): return {"id": str(Q.get("id", "")), "kind": str(Q.get("kind", "main")),
		"title": str(Q.get("title", "")), "text": str(Q.get("text", "")), "status": str(Q.get("status", "hidden"))})
	var T := []
	for t in d.get("triggers", []):
		T.append({"id": str(t.get("id", "")), "name": str(t.get("name", "")), "repeat": bool(t.get("repeat", false)),
			"mode": str(t.get("mode", "and")), "causes": t.get("causes", []).map(_step_norm), "effects": t.get("effects", []).map(_step_norm)})
	d.triggers = T
	var names := {}
	for k in d.map.get("names", {}):
		names[int(k)] = str(d.map.names[k])
	d.map.names = names
	var vars := {}
	for k in d.map.get("variants", {}):
		vars[int(k)] = str(d.map.variants[k])
	d.map.variants = vars
	return d


## A cause or an effect with its numbers back to numbers.
static func _step_norm(c: Dictionary) -> Dictionary:
	var out := {}
	for k in c:
		var v = c[k]
		if k in ["player", "other", "prov"]:
			out[k] = int(v)
		elif k == "n":
			out[k] = float(v)
		else:
			out[k] = str(v)
	return out


static func _nation(n) -> Dictionary:
	var out := {}
	if not (n is Dictionary):
		return out
	for k in ["name", "emblem", "secondary", "capital"]:
		if n.has(k):
			out[k] = str(n[k])
	if n.has("color"):
		out.color = int(n.color)
	return out


static func _by_player(d, f: Callable) -> Dictionary:
	var out := {}
	if d is Dictionary:
		for k in d:
			out[int(k)] = f.call(d[k])
	return out


# --- what a race has (for the editor's lists) ---

## [id, name] of race rc's four starting soldier designs.
static func designs_of(rc: String) -> Array:
	if rc == "realm":
		return [["d-spear", "Spearman"], ["d-sword", "Footman"], ["d-club", "Clubman"], ["d-rider", "Rider"]]
	return Races.BUILTIN.get(rc, []).map(func(d): return [d[0], d[1]])


## [id, name] of race rc's leaders.
static func leaders_of(rc: String) -> Array:
	var out := []
	var LD: Dictionary = GameData.c("LEADERS")
	for k in LD:
		if LD[k].race == rc:
			out.append([k, ("%s (campaign)" % LD[k].full) if LD[k].get("campaign", false) else "%s the %s" % [LD[k].name, LD[k].title]])
	return out


static var _race_tables := {}

## A bare game with race rc's tables (names of buildings, units and research as that race has them).
static func tables_of(rc: String) -> Game:
	if not _race_tables.has(rc):
		var g := Game.new()
		g.pick_race(rc, "")
		_race_tables[rc] = g
	return _race_tables[rc]


## [id, name, tree] of the research race rc can have.
static func techs_of(rc: String) -> Array:
	return tables_of(rc).TECHS.filter(func(t): return Races.race_is(t.get("race"), rc)).map(func(t): return [t.id, t.name, t.tree])


# --- making one ---

## A new, empty scenario: an island of provs provinces from seed (opts: the Map Settings' shape, pens, coves,
## trees, lakes), no unique places, the human alone and nothing set up.
static func make(id: String, seed: String, provs := 199, opts := {}) -> Dictionary:
	var o := opts.duplicate()
	o.provs = provs
	var w := RealmGen.scale_world(RealmGen.generate_world(seed, o, false))
	if w.is_empty():
		return {}
	w.unique = {"death": -1, "deathGuard": -1, "oasis": -1, "oasisGuard": -1, "heart": -1, "heartGuard": -1}
	w.names = {}
	w.variants = {}
	return normalize({"format": FORMAT, "id": id, "version": 1, "title": id, "map": w})


# --- checking ---

## What's wrong with a scenario (nothing: it can be played).
static func check(sc: Dictionary) -> Array:
	var errs := []
	var w = sc.get("map")
	if not (w is Dictionary) or not w.has("provinces"):
		return ["it has no map"]
	var n: int = w.provinces.size()
	if n < RealmGen.MIN_PROVS or n > RealmGen.MAX_PROVS + 1:
		errs.append("its map has %d provinces (%d to %d)" % [n, RealmGen.MIN_PROVS, RealmGen.MAX_PROVS])
	if sc.id == "" or sc.id.validate_filename() != sc.id:
		errs.append("its id \"%s\" isn't a plain name" % sc.id)
	if sc.get("needs", []).has(sc.id):
		errs.append("it needs itself won before it opens")
	var P: Dictionary = sc.player
	if not RACES.has(P.race):
		errs.append("Player 1's race %s isn't one" % P.race)
	var starts := {}
	var players: int = 1 + sc.computers.size()
	var all := [[1, P]]
	for i in sc.computers.size():
		all.append([i + 2, sc.computers[i]])
	for pc in all:
		var s: int = pc[1].start
		if s < 0 or s >= n:
			errs.append("Player %d has no start" % pc[0])
		elif w.provinces[s].get("lake", false):
			errs.append("Player %d starts in a lake" % pc[0])
		elif starts.has(s):
			errs.append("Players %d and %d start in the same province" % [starts[s], pc[0]])
		else:
			starts[s] = pc[0]
	for i in sc.computers.size():
		var C: Dictionary = sc.computers[i]
		if not RACES.has(C.race):
			errs.append("Player %d's race %s isn't one" % [i + 2, C.race])
		if Ai.rule_set(C.ai).is_empty():
			errs.append("Player %d's computer rule set %s isn't one" % [i + 2, C.ai])
	if sc.computers.size() > GameData.c("AI_IDS").size():
		errs.append("%d computer nations (at most %d)" % [sc.computers.size(), GameData.c("AI_IDS").size()])
	var LD: Dictionary = GameData.c("LEADERS")
	for L in P.leaders:
		if not LD.has(L) or LD[L].race != P.race:
			errs.append("leader %s isn't one of Player 1's race" % L)
	for i in sc.computers.size():
		var L: String = sc.computers[i].leader
		if L != "" and (not LD.has(L) or LD[L].race != sc.computers[i].race):
			errs.append("Player %d's leader %s isn't one of its race" % [i + 2, L])
	var U: Dictionary = w.get("unique", {})
	var at := {}
	for k in ["death", "oasis", "heart"]:
		var p := int(U.get(k, -1))
		var gp := int(U.get(k + "Guard", -1))
		if p < 0:
			continue
		if p >= n or at.has(p):
			errs.append("%s is on province %d, which is taken or not on the map" % [Game.UQ_NAME[k], p])
		elif gp < 0 or not w.provinces[p].nbr.has(gp):
			errs.append("%s has no guard next to it" % Game.UQ_NAME[k])
		elif starts.has(p):
			errs.append("Player %d starts on %s" % [starts[p], Game.UQ_NAME[k]])
		at[p] = true
	var R: Dictionary = sc.preset
	var held := {}
	for s in starts:
		held[s] = starts[s]
	for st in R.settlements:
		if st.prov < 0 or st.prov >= n or held.has(st.prov):
			errs.append("a settlement in province %d, which is taken or not on the map" % st.prov)
		elif st.owner < 1 or st.owner > players or not STAGES.has(st.stage):
			errs.append("the settlement in province %d has owner %d, stage %d" % [st.prov, st.owner, st.stage])
		else:
			held[st.prov] = st.owner
	for b in R.buildings:
		if held.get(b.prov, -1) != b.owner:
			errs.append("a %s in province %d, which isn't Player %d's" % [b.type, b.prov, b.owner])
	for u in R.units:
		if u.prov < 0 or u.prov >= n or u.owner < 1 or u.owner > players:
			errs.append("units for Player %d in province %d" % [u.owner, u.prov])
	for pr in R.wars + R.alliances:
		if pr[0] == pr[1] or pr[0] < 1 or pr[1] < 1 or pr[0] > players or pr[1] > players:
			errs.append("players %d and %d can't be at war or allied" % pr)
	var qids := {}
	for Q in sc.get("quests", []):
		if Q.id == "" or qids.has(Q.id):
			errs.append("a quest has no id, or the same id as another (%s)" % Q.id)
		qids[Q.id] = true
		var ok_st: Array = MAIN_STATUS if Q.kind == "main" else SIDE_STATUS
		if not ok_st.has(Q.status):
			errs.append("quest %s starts %s" % [Q.id, Q.status])
	var tids := {}
	for T in sc.get("triggers", []):
		var nm := "trigger \"%s\"" % (T.name if T.name != "" else T.id)
		if T.id == "" or tids.has(T.id):
			errs.append("%s has no id, or the same id as another" % nm)
		tids[T.id] = true
		if T.causes.is_empty():
			errs.append("%s has no causes" % nm)
		for c in T.causes:
			if not CAUSES.has(c.kind):
				errs.append("%s: no such cause %s" % [nm, c.kind])
			elif not (c.kind in ["time", "timer", "bandits", "bandits_killed"]) and (int(c.get("player", 1)) < 1 or int(c.get("player", 1)) > players):
				errs.append("%s: there's no Player %d" % [nm, int(c.get("player", 1))])
			elif c.kind in ["alliance", "war"] and (int(c.get("other", 0)) < 1 or int(c.get("other", 0)) > players or int(c.get("other", 0)) == int(c.get("player", 1))):
				errs.append("%s: no other player for the %s" % [nm, c.kind])
			elif c.kind in ["explored", "bandits_killed"] and (int(c.get("prov", -1)) < 0 or int(c.get("prov", -1)) >= n):
				errs.append("%s: no province picked" % nm)
		for e in T.effects:
			if not EFFECTS.has(e.kind):
				errs.append("%s: no such effect %s" % [nm, e.kind])
			elif e.kind in ["spawn_unit", "spawn_building", "resource", "tech", "notify"] and (int(e.get("player", 1)) < 1 or int(e.get("player", 1)) > players):
				errs.append("%s: there's no Player %d" % [nm, int(e.get("player", 1))])
			elif e.kind in ["spawn_unit", "spawn_building"] and (int(e.get("prov", -1)) < 0 or int(e.get("prov", -1)) >= n):
				errs.append("%s: no province picked to spawn in" % nm)
			elif e.kind == "quest" and not qids.has(str(e.get("what", ""))):
				errs.append("%s: no quest %s" % [nm, e.get("what", "")])
			elif e.kind == "timer" and str(e.get("what", "")) == "":
				errs.append("%s: a timer with no name" % nm)
	return errs


# --- playing one ---

## A new game of scenario sc, Player 1 led by leader ("" or not allowed: the first one allowed, else random).
static func start(sc: Dictionary, leader := "") -> Game:
	var P: Dictionary = sc.player
	if not P.leaders.is_empty() and not P.leaders.has(leader):
		leader = P.leaders[0]
	var slots: Array = sc.computers.map(func(c): return Ai.rule_set(c.ai).get("base", "moderate"))   # (0.27.0: the rule set's difficulty)
	var races: Array = sc.computers.map(func(c): return c.race)
	var g := Game.new_world(str(sc.map.seed), leader, slots, "coast", sc.map.duplicate(true), {}, P.nation, P.race, races, {}, false, sc)
	g.scn_map = sc.map.duplicate(true)
	var ids := {1: Game.HOST}
	for i in sc.computers.size():
		ids[i + 2] = int(GameData.c("AI_IDS")[i])
	g.scn = {"id": sc.id, "version": sc.version, "title": sc.title, "switches": sc.switches.duplicate(), "slots": ids,
		"triggers": sc.triggers.duplicate(true), "quests": sc.quests.duplicate(true), "banned": {}}
	for pl in sc.preset.get("banned", {}):   # (0.45.0: by the game's own player ids)
		if ids.has(pl):
			g.scn.banned[ids[pl]] = sc.preset.banned[pl].duplicate()
	g.scn_run = new_run(sc)
	_set_up(g, sc, ids)
	g.prov_names = []   # (made again with the locked names)
	g.compute_income()
	g.compute_fog()
	return g


static func _set_up(g: Game, sc: Dictionary, ids: Dictionary) -> void:
	var NC: Array = GameData.c("NATION_COLORS")
	for i in sc.computers.size():   # the computer nations' names, flags and leaders
		var C: Dictionary = sc.computers[i]
		var id: int = ids[i + 2]
		if not g.nations.has(id):
			continue
		var N: Dictionary = g.nations[id]
		var nn: Dictionary = C.nation
		if nn.has("name"):
			N.name = nn.name
			g.players[str(id)].name = nn.name
		if nn.has("color") and nn.color >= 0 and nn.color < NC.size():
			g.players[str(id)].color = NC[nn.color][0]
			g.players[str(id)].light = NC[nn.color][1]
		for k in ["emblem", "secondary"]:
			if nn.has(k):
				N[k] = nn[k]
		if C.leader != "" and g.LEADERS.has(C.leader):
			N.leader = C.leader
	var R: Dictionary = sc.preset
	var ok := func(o: int, p: int) -> bool:   # (the editor's preview starts scenarios that still have problems)
		return ids.has(o) and (ids[o] == Game.HOST or g.nations.has(ids[o])) and p >= 0 and p < g.G.provs.size()
	for st in R.settlements:
		if not ok.call(st.owner, st.prov) or g.capital_of(ids[st.owner]) == st.prov or g.buildings.has(st.prov) and int(g.buildings[st.prov].get("stage", 0)) >= 2:
			continue
		g.buildings[st.prov] = {"stage": st.stage, "born": -10, "owner": ids[st.owner]}
		if ids[st.owner] == Game.HOST:
			g.surveyed[st.prov] = -10
	for b in R.buildings:
		if ok.call(b.owner, b.prov):
			place_building(g, ids[b.owner], b.prov, b.type)
	for u in R.units:
		if not ok.call(u.owner, u.prov):
			continue
		if u.has("troops"):
			place_troops(g, ids[u.owner], u.prov, u.troops)
		else:
			place_worker(g, ids[u.owner], u.prov, u.kind)
	for pl in R.stock:
		if not ok.call(pl, 0):
			continue
		var st: Dictionary = g.stock if ids[pl] == Game.HOST else g.nations[ids[pl]].stock
		for k in R.stock[pl]:
			st[k] = float(R.stock[pl][k])
	for pl in R.techs:
		if not ok.call(pl, 0):
			continue
		for id in R.techs[pl]:
			g.add_start_tech(id, ids[pl])
	for pl in R.explored:
		if ids[pl] == Game.HOST:
			for p in R.explored[pl]:
				g.known[p] = true   # (explored is made from known and the Wayfinders' visits: compute_fog)
	for pr in R.alliances:
		if ok.call(pr[0], 0) and ok.call(pr[1], 0) and pr[0] != pr[1]:
			g.form_alliance(ids[pr[0]], ids[pr[1]], 0)
	for pr in R.wars:
		if ok.call(pr[0], 0) and ok.call(pr[1], 0) and pr[0] != pr[1]:
			g.new_war(ids[pr[0]], ids[pr[1]], null)
	if R.get("deposits_only", false):   # (0.45.2: Hidden Gold Deposits as placed: none of the game's own)
		g.scn.deposits_only = true
		for y in g.yields:
			y.deposit = false
	for p in R.get("deposits", []):
		if p >= 0 and p < g.yields.size():
			g.yields[p].deposit = true
	var used := {}   # (0.45.1: the relics the gangs and dig sites hold: their campaign quests join the game)
	for gg in R.get("gangs", []):
		if gg.prov >= 0 and gg.prov < g.G.provs.size() and not gg.troops.is_empty():
			var a := g.spawn_bandit(gg.prov)
			a.troops = gg.troops.duplicate()
			a.placed = true   # (drawn as the soldiers chosen, not as a gang of a random race)
			if gg.drop != "":
				a.drop = gg.drop
				used[gg.drop] = true
	for dg in R.get("digs", []):
		if dg.prov < 0 or dg.prov >= g.G.provs.size():
			continue
		var D := {"item": dg.item, "shown": dg.shown, "star": false}
		var rw := {}
		for k in ["gold", "wood", "food"]:
			if int(dg.get(k, 0)) > 0:
				rw[k] = int(dg[k])
		if dg.tech != "":
			rw.tech = dg.tech
		if not rw.is_empty():
			D.reward = rw
		if dg.item != "":
			used[dg.item] = true
			if is_prize(dg.item):
				D.hidden = true
				D.shown = false
		g.digs[dg.prov] = D
	for id in used:
		var it = Quests.item(id)
		if it != null and Quests.quest(str(it.quest)) != null and not g.quest_pick.has(str(it.quest)):
			g.quest_pick.append(str(it.quest))


## 0.45.1: whether relic id is a quest's prize (its part 2's dig site): such a site stays hidden until the quest shows it.
static func is_prize(id: String) -> bool:
	for k in Quests.data().QUESTS:
		if str(Quests.data().QUESTS[k].get("part2", {}).get("site", "")) == id:
			return true
	return false


# --- putting things on the map (the setup, and the triggers' Spawn effects) ---

## Soldiers troops ({design: n}) for nation o in province p (a new army).
static func place_troops(g: Game, o: int, p: int, troops: Dictionary) -> void:
	if o == Game.HOST:
		g.in_seat(Game.HOST, func(): g.new_army(p, troops.duplicate()))
	elif g.nations.has(o):
		g.ai_new_army(g.nations[o], p, troops.duplicate())


## A worker ("mason" or "wayfinder") for nation o in province p.
static func place_worker(g: Game, o: int, p: int, what: String) -> void:
	var kind: String = g.MASON if what == "mason" else str(GameData.c("WAYFINDER"))
	var c := g.mk_unit(g.next_id, kind, g.unit_defs[kind].name if o == Game.HOST else "", p, -1)
	g.next_id += 1
	c.owner = o
	c.slot = g.free_slot(p, c)
	var xy: Array = g.slot_pos(p, c.slot)
	c.x = xy[0]
	c.y = xy[1]
	g.units.append(c)


## A finished building of type on a free plot of nation o's province p; an empty province becomes o's outpost
## first. Returns whether it was built (no: someone else's province, no plot left, or no such building).
static func place_building(g: Game, o: int, p: int, type: String) -> bool:
	if not g.BUILD_DEFS.has(type) or p < 0 or p >= g.G.provs.size() or g.G.provs[p].get("lake", false):
		return false
	if not g.buildings.has(p):
		g.buildings[p] = {"stage": 0, "born": -10, "owner": o}
		if o == Game.HOST:
			g.surveyed[p] = -10
	if g.nation_of(p) != o:
		return false
	var used := {}
	for x in g.extras.get(p, []):
		used[int(x.slot)] = true
	var plots: int = GameData.c("PLOTS_BY_STAGE")[mini(int(g.buildings[p].get("stage", 0)), 2)]
	if used.size() >= plots:
		return false
	var k := 0
	while used.has(k):
		k += 1
	if not g.extras.has(p):
		g.extras[p] = []
	g.extras[p].append({"type": type, "slot": k, "born": -10})
	return true


# =================================================================================================================
# Triggers, timers and quests (step 5). In the scenario:
#   "quests": [{"id", "kind": "main" | "side", "title", "text", "status": "hidden" | "active" | ("failed") | "completed"}]
#   "triggers": [{"id", "name", "repeat": bool, "mode": "and" | "or" | "xor" | "xand", "causes": [...], "effects": [...]}]
# A cause: {"kind", "player", "cmp": "at_least" | "at_most" | "exactly", "n", "what", "other", "prov"}:
#   building (what: a building type), unit (what: a design, or mason / wayfinder), resource (what: gold / wood /
#   food), tech (what), provinces, explored (prov), alliance (other), war (other: at war now), item (what: in the
#   Reliquary), time (n seconds since the start), timer (what: its name; n seconds on it).
# An effect: {"kind", "player", ...}: notify (speaker: a leader, title, text; Player 1 only), victory, defeat,
#   quest (what: its id, status), spawn_unit (prov, what, n), spawn_building (prov, what), resource (what, n: less
#   than 0 takes), tech (what), timer (what: its name, type: countdown | stopwatch, n: a countdown's seconds), wait (n).
# A trigger fires when its causes come true (a repeating one again each time they come true after being false); its
# effects run in order, a wait holding the rest back (game time: paused, it waits too).
# Every check is a rule (the same in every copy of the game); the pop-ups are the view's (on_scn).

const CAUSES := ["building", "unit", "resource", "tech", "provinces", "explored", "alliance", "war", "item", "carried", "bandits", "bandits_killed", "time", "timer"]
## 0.46.5: which bandits the "bandits" and "bandits_killed" causes count: the gangs, the monsters, or both.
const BANDIT_KINDS := [["gangs", "Bandit Gangs"], ["monsters", "Monsters"], ["any", "Gangs and monsters"]]
const EFFECTS := ["notify", "victory", "defeat", "quest", "spawn_unit", "spawn_building", "resource", "tech", "timer", "wait"]
const MODES := ["and", "or", "xor", "xand"]
const CMPS := ["at_least", "at_most", "exactly"]
const MAIN_STATUS := ["hidden", "active", "completed"]
const SIDE_STATUS := ["hidden", "active", "failed", "completed"]
const RES := ["gold", "wood", "food"]


## A game's running scenario state (g.scn_run, saved).
static func new_run(sc: Dictionary) -> Dictionary:
	var q := {}
	for Q in sc.get("quests", []):
		q[str(Q.id)] = str(Q.get("status", "hidden"))
	return {"fired": {}, "was": {}, "timers": {}, "quests": q, "seqs": [], "result": "", "qrev": 0,
		"stats": {"gathered": {"gold": 0.0, "wood": 0.0, "food": 0.0}, "spent": {"gold": 0.0, "wood": 0.0, "food": 0.0},
			"kills": 0, "deaths": 0, "wars": 0}, "prev": {}}


## Every game step of a scenario game that isn't paused (Game.step).
static func step(g: Game) -> void:
	var run: Dictionary = g.scn_run
	if run.is_empty():
		return
	for id in run.timers:
		var T: Dictionary = run.timers[id]
		if T.on:
			T.v = maxf(0.0, T.v - Game.STEP) if T.kind == "countdown" else T.v + Game.STEP
	_stock_stats(g, run)
	var trigs: Array = g.scn.get("triggers", [])
	for i in trigs.size():
		var T: Dictionary = trigs[i]
		var tid := str(T.get("id", i))
		if run.fired.has(tid) and not T.get("repeat", false):
			continue
		var now := holds(g, T)
		var was: bool = run.was.get(tid, false)
		run.was[tid] = now
		if now and not was:
			run.fired[tid] = int(run.fired.get(tid, 0)) + 1
			run.seqs.append({"trig": i, "i": 0, "at": g.t})
	var keep := []
	for S in run.seqs:
		var E: Array = trigs[S.trig].get("effects", [])
		while S.i < E.size() and g.t >= S.at:
			var e: Dictionary = E[S.i]
			S.i += 1
			if e.kind == "wait":
				S.at = g.t + float(e.get("n", 0))
			else:
				effect(g, e)
		if S.i < E.size():
			keep.append(S)
	run.seqs = keep


## 0.47.0: whether the player has won: a Victory Card was given, or a trigger with one has fired and is only waiting to
## show it (its waits; a Defeat Card before it doesn't count).
static func victory_sure(g: Game) -> bool:
	var run: Dictionary = g.scn_run
	if run.is_empty():
		return false
	if str(run.get("result", "")) != "":
		return run.result == "victory"
	for S in run.seqs:
		var E: Array = g.scn.triggers[S.trig].get("effects", [])
		for i in range(int(S.i), E.size()):
			if E[i].kind == "victory":
				return true
			if E[i].kind == "defeat":
				break
	return false


## Whether trigger T's causes hold, combined as its mode says.
static func holds(g: Game, T: Dictionary) -> bool:
	var C: Array = T.get("causes", [])
	if C.is_empty():
		return false
	var n := 0
	for c in C:
		if cause(g, c):
			n += 1
	match str(T.get("mode", "and")):
		"or":
			return n > 0
		"xor":
			return n == 1
		"xand":
			return n == 0 or n == C.size()
	return n == C.size()


static func _cmp(c: Dictionary, x: float) -> bool:
	var n := float(c.get("n", 0))
	match str(c.get("cmp", "at_least")):
		"at_most":
			return x <= n
		"exactly":
			return is_equal_approx(x, n)
	return x >= n


## The nation of player number n (0: none).
static func nation(g: Game, n) -> int:
	return int(g.scn.get("slots", {}).get(int(n), 0))


static func cause(g: Game, c: Dictionary) -> bool:
	var o := nation(g, c.get("player", 1))
	var what := str(c.get("what", ""))
	match str(c.kind):
		"time":
			return _cmp(c, g.t)
		"timer":
			var T = g.scn_run.timers.get(what)
			return T != null and _cmp(c, float(T.v))
		"building":
			var k := 0
			for p in g.provs_of(o):
				for x in g.extras.get(p, []):
					if x.type == what:
						k += 1
			return _cmp(c, k)
		"unit":
			var k := 0
			for u in g.units:
				if u.owner != o or u.get("_gone", false):
					continue
				if u.kind == "army":
					k += int(u.troops.get(what, 0))
				elif (what == "mason" and u.kind == g.MASON) or (what == "wayfinder" and u.kind == str(GameData.c("WAYFINDER"))):
					k += 1
			return _cmp(c, k)
		"resource":
			var st: Dictionary = _stock(g, o)
			return _cmp(c, float(st.get(what, 0)))
		"tech":
			return _has_tech(g, o, what)
		"provinces":
			return _cmp(c, g.provs_of(o).size())
		"explored":
			var p := int(c.get("prov", -1))
			if o == Game.HOST:
				return g.seats[Game.HOST].explored.has(p) if g.seats.has(Game.HOST) else g.explored.has(p)
			return g.nation_of(p) == o or g.nations.get(o, {}).get("surveyed", {}).has(p)
		"alliance":
			return g.allied(o, nation(g, c.get("other", 0)))
		"war":
			return g.at_war(o, nation(g, c.get("other", 0)))
		"item":   # (in a Reliquary: a relic a scouting unit carries doesn't count; "carried" is that)
			return Quests.count(g, o, what) > 0
		"carried":   # 0.46.5: carried by one of the nation's scouting units (a Wayfinder's pack)
			return Quests.carried(g, o, what) > 0
		"bandits":   # 0.46.5: how many bandit gangs / monsters are on the map now
			var k := 0
			for u in g.units:
				if u.get("bandit", false) and not u.get("_gone", false) and _bandit_is(u, what):
					k += 1
			return _cmp(c, k)
		"bandits_killed":   # 0.46.5: how many have been destroyed in province prov, by anyone
			var K: Dictionary = g.scn_run.get("stats", {}).get("bandit_kills", {}).get(str(int(c.get("prov", -1))), {})
			var k := int(K.get("gangs", 0)) + int(K.get("monsters", 0)) if what == "any" else int(K.get(what if what != "" else "gangs", 0))
			return _cmp(c, k)
	return false


static func _bandit_is(u: Dictionary, what: String) -> bool:
	var mon := str(u.get("monster", "")) != ""
	return what == "any" or (what == "monsters" and mon) or ((what == "gangs" or what == "") and not mon)


## 0.46.5: a bandit gang or monster destroyed (Game.remove_army, its troops gone): counted for "bandits_killed".
static func bandit_died(g: Game, a: Dictionary) -> void:
	if g.scn_run.is_empty():
		return
	var st: Dictionary = g.scn_run.stats
	if not st.has("bandit_kills"):
		st.bandit_kills = {}
	var key := str(int(a.prov))
	if not st.bandit_kills.has(key):
		st.bandit_kills[key] = {"gangs": 0, "monsters": 0}
	var kind := "monsters" if str(a.get("monster", "")) != "" else "gangs"
	st.bandit_kills[key][kind] = int(st.bandit_kills[key].get(kind, 0)) + 1


static func _stock(g: Game, o: int) -> Dictionary:
	if o == Game.HOST:
		return g.seats[Game.HOST].stock if g.seats.has(Game.HOST) else g.stock
	return g.nations.get(o, {}).get("stock", {})


static func _has_tech(g: Game, o: int, id: String) -> bool:
	var x = g.TECH_BY_ID.get(id)
	if x == null:
		return false
	if o == Game.HOST:
		var tech: Dictionary = g.seats[Game.HOST].tech if g.seats.has(Game.HOST) else g.tech
		return tech[x.tree].done.has(id)
	return g.nations.has(o) and g.nations[o].tech[x.tree].done.has(id)


static func effect(g: Game, e: Dictionary) -> void:
	var run: Dictionary = g.scn_run
	var o := nation(g, e.get("player", 1))
	var what := str(e.get("what", ""))
	match str(e.kind):
		"notify":
			if o == Game.HOST:
				_event(g, {"kind": "notify", "speaker": str(e.get("speaker", "")), "title": str(e.get("title", "")), "text": str(e.get("text", ""))})
		"victory", "defeat":
			end(g, str(e.kind))
		"quest":
			if run.quests.has(what):
				run.quests[what] = str(e.get("status", "active"))
				run.qrev = int(run.qrev) + 1
		"spawn_unit":
			var p := int(e.get("prov", -1))
			var n := maxi(1, int(e.get("n", 1)))
			if o == 0 or p < 0 or p >= g.G.provs.size():
				return
			if what == "mason" or what == "wayfinder":
				for i in n:
					place_worker(g, o, p, what)
			else:
				place_troops(g, o, p, {what: n})
		"spawn_building":
			if o != 0:
				place_building(g, o, int(e.get("prov", -1)), what)
		"resource":
			var st: Dictionary = _stock(g, o)
			if st.has(what):
				st[what] = maxf(0.0, float(st[what]) + float(e.get("n", 0)))
				if o == Game.HOST:
					run.prev[what] = st[what]   # (given or taken by the scenario: not gathered or spent)
		"tech":
			if o != 0:
				g.add_start_tech(what, o)
		"timer":
			var kind := str(e.get("type", "countdown"))
			run.timers[what] = {"kind": kind, "v": float(e.get("n", 0)) if kind == "countdown" else 0.0, "on": true}


## The scenario ends for Player 1 (the first ending stands).
static func end(g: Game, result: String) -> void:
	if g.scn_run.is_empty() or g.scn_run.result != "":
		return
	g.scn_run.result = result
	_event(g, {"kind": "end", "result": result})


static func _event(g: Game, ev: Dictionary) -> void:
	if g.on_scn.is_valid() and g.view_seat == Game.HOST:
		g.on_scn.call(ev)


## Player 1's stock went up (gathered) or down (spent) since the last step.
static func _stock_stats(g: Game, run: Dictionary) -> void:
	var st: Dictionary = _stock(g, Game.HOST)
	for k in RES:
		var v := float(st.get(k, 0))
		if run.prev.has(k):
			var d := v - float(run.prev[k])
			if d > 0:
				run.stats.gathered[k] += d
			elif d < 0:
				run.stats.spent[k] -= d
		run.prev[k] = v


## A soldier of nation fell (battle or spell): a death for Player 1, or a kill when Player 1 was fighting it.
static func soldier_fell(g: Game, owner: int, b) -> void:
	if g.scn_run.is_empty():
		return
	if owner == Game.HOST:
		g.scn_run.stats.deaths += 1
	elif b is Dictionary and g.units.any(func(a): return a.owner == Game.HOST and a.kind == "army" and is_same(a.get("battle"), b)):
		g.scn_run.stats.kills += 1


## Player 1's quests to show: [{id, kind, title, text, status}] but the hidden ones, main quests first.
static func shown_quests(g: Game) -> Array:
	var out := []
	for kind in ["main", "side"]:
		for Q in g.scn.get("quests", []):
			var st := str(g.scn_run.get("quests", {}).get(str(Q.id), "hidden"))
			if str(Q.get("kind", "main")) == kind and st != "hidden":
				out.append({"id": Q.id, "kind": kind, "title": Q.get("title", ""), "text": Q.get("text", ""), "status": st})
	return out
