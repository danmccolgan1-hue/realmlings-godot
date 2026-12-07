class_name Scenario
extends RefCounted
## 0.22.0: scenarios (the campaign and challenges, made with the editor; docs: the project's scenario-editor-plan).
## A scenario file is JSON: its settings are plain (readable in git), its map is SaveCodec-encoded (every number kept
## exactly). Player numbers: 1 is the human, 2... the computer nations in the order of "computers".
##
## {
##   "format": 1, "id": "first-steps", "version": 1, "title": "...", "blurb": "...", "kind": "challenge" | "campaign",
##   "map": <the world, as RealmGen makes it; "names": {prov: name} are its locked names; "unique": the places or -1>,
##   "switches": {"quests", "stars", "relics", "bandit_waves", "monsters", "boss", "ruins", "ai_diplomacy": bool},
##   "player": {"race": "realm", "leaders": ["havva", ...] (empty: any of the race's), "start": prov,
##              "nation": {"name", "color", "emblem", "secondary", "capital"}},
##   "computers": [{"race", "start", "leader", "ai": "easy" | "moderate" | "difficult" (stand-ins for the
##              computer rule sets of step 8), "nation": {...}}],
##   "preset": {"settlements": [{"prov", "owner", "stage"}], "buildings": [{"prov", "owner", "type"}],
##              "units": [{"prov", "owner", "troops": {kind: n}} | {"prov", "owner", "kind": "mason" | "wayfinder"}],
##              "stock": {player: {gold, wood, food}}, "techs": {player: [id]}, "explored": {player: [prov]},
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
	out.explored = _by_player(R.get("explored", {}), func(v): return v.map(func(x): return int(x)))
	out.wars = R.get("wars", []).map(func(w): return [int(w[0]), int(w[1])])
	out.alliances = R.get("alliances", []).map(func(w): return [int(w[0]), int(w[1])])
	d.preset = out
	d.triggers = d.get("triggers", [])
	d.quests = d.get("quests", [])
	var names := {}
	for k in d.map.get("names", {}):
		names[int(k)] = str(d.map.names[k])
	d.map.names = names
	var vars := {}
	for k in d.map.get("variants", {}):
		vars[int(k)] = str(d.map.variants[k])
	d.map.variants = vars
	return d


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
			out.append([k, "%s the %s" % [LD[k].name, LD[k].title]])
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
		if not GameData.c("DIFF_NAME").has(C.ai):
			errs.append("Player %d's computer %s isn't one" % [i + 2, C.ai])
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
	return errs


# --- playing one ---

## A new game of scenario sc, Player 1 led by leader ("" or not allowed: the first one allowed, else random).
static func start(sc: Dictionary, leader := "") -> Game:
	var P: Dictionary = sc.player
	if not P.leaders.is_empty() and not P.leaders.has(leader):
		leader = P.leaders[0]
	var slots: Array = sc.computers.map(func(c): return c.ai)
	var races: Array = sc.computers.map(func(c): return c.race)
	var g := Game.new_world(str(sc.map.seed), leader, slots, "coast", sc.map.duplicate(true), {}, P.nation, P.race, races, {}, false, sc)
	g.scn_map = sc.map.duplicate(true)
	var ids := {1: Game.HOST}
	for i in sc.computers.size():
		ids[i + 2] = int(GameData.c("AI_IDS")[i])
	g.scn = {"id": sc.id, "version": sc.version, "title": sc.title, "switches": sc.switches.duplicate(), "slots": ids}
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
		if not ok.call(b.owner, b.prov) or g.nation_of(b.prov) != ids[b.owner] or not g.BUILD_DEFS.has(b.type):
			continue
		var used := {}
		for x in g.extras.get(b.prov, []):
			used[int(x.slot)] = true
		var k := 0
		while used.has(k):
			k += 1
		if not g.extras.has(b.prov):
			g.extras[b.prov] = []
		g.extras[b.prov].append({"type": b.type, "slot": k, "born": -10})
	for u in R.units:
		if not ok.call(u.owner, u.prov):
			continue
		var o: int = ids[u.owner]
		if u.has("troops"):
			if o == Game.HOST:
				g.new_army(u.prov, u.troops.duplicate())
			else:
				g.ai_new_army(g.nations[o], u.prov, u.troops.duplicate())
		else:
			var kind: String = g.MASON if u.kind == "mason" else str(GameData.c("WAYFINDER"))
			var c := g.mk_unit(g.next_id, kind, g.unit_defs[kind].name if o == Game.HOST else "", u.prov, -1)
			g.next_id += 1
			c.owner = o
			c.slot = g.free_slot(u.prov, c)
			var xy: Array = g.slot_pos(u.prov, c.slot)
			c.x = xy[0]
			c.y = xy[1]
			g.units.append(c)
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
