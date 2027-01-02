class_name Scenario
extends RefCounted
## 0.22.0: scenarios (the campaign and challenges, made with the editor; docs: the project's scenario-editor-plan).
## A scenario file is JSON: its settings are plain (readable in git), its map is SaveCodec-encoded (every number kept
## exactly). Player numbers: 1 is the human, 2... the computer nations in the order of "computers".
##
## {
##   "format": 1, "id": "first-steps", "version": 1, "title": "...", "blurb": "...", "kind": "challenge" | "campaign",
##   "order": its place in the campaign or the challenges (0.28.0), "needs": [ids won before it opens] (0.28.0),
##   "after": {"mission": id, "what": a choice's name, "answer": "1".."4"} (0.47.6: a branch: it opens by winning that
##              mission with that answer) or {},
##   "map": <the world, as RealmGen makes it; "names": {prov: name} are its locked names; "unique": the places or -1>,
##   "switches": {"quests", "stars", "relics", "bandit_waves", "monsters", "boss", "ruins", "ai_diplomacy": bool},
##   "player": {"race": "realm", "leaders": ["havva", ...] (empty: any of the race's), "start": prov,
##              "nation": {"name", "color", "emblem", "secondary", "capital"}},
##   "computers": [{"race", "start", "leader", "ai": a rule set id (data/ai_rules.json: easy, moderate, difficult and
##              the scenarios' own; Ai.rule_set), "nation": {...}, "dormant": true (0.47.6: until a trigger wakes it),
##              "undead": true (0.47.8: its soldiers are all Ghouls to look at)}],
##   "preset": {"settlements": [{"prov", "owner", "stage"}], "buildings": [{"prov", "owner", "type"}],
##              "designs" (beside "preset", 0.47.10): the scenario's own soldiers [{id "dx-realm-1", name, race, type, weapon, shield, off, armor, horse}],
##              "units": [{"prov", "owner", "troops": {kind: n}} | {"prov", "owner", "kind": "mason" | "wayfinder"}],
##              "stock": {player: {gold, wood, food}}, "techs": {player: [id]}, "explored": {player: [prov]},
##              "banned": {player: [id]} (0.45.0: research that player can never take, schools of magic too),
##              "gangs": [{"prov", "troops": {kind: n}, "drop": item id or "", "undead": true (0.47.8: Ghouls),
##              "monster": kind (0.47.8: creatures: MOBS; its troops are {its own soldier: n})}] (0.45.1: Bandit Gangs that stay put),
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
		"leaders": P.get("leaders", []).map(func(x): return str(x)), "after": _after(d.get("after")), "asks": asks_of(d)}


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
	d.after = _after(d.get("after"))
	var sw := {}
	for k in SWITCHES:
		sw[k] = bool(d.get("switches", {}).get(k, true))
	d.switches = sw
	var P: Dictionary = d.get("player", {})
	P.race = str(P.get("race", "realm"))
	P.leaders = P.get("leaders", []).map(func(x): return str(x))
	P.start = int(P.get("start", -1))
	P.nation = _nation(P.get("nation", {}))
	P.artifacts = P.get("artifacts", []).map(func(a): return {"id": str(a.id), "after": _after(a.get("after"))})   # (0.47.20)
	if P.artifacts.is_empty():
		P.erase("artifacts")
	d.player = P
	var C := []
	for c in d.get("computers", []):
		C.append({"race": str(c.get("race", "realm")), "start": int(c.get("start", -1)), "leader": str(c.get("leader", "")),
			"ai": str(c.get("ai", "moderate")), "nation": _nation(c.get("nation", {}))})
		if bool(c.get("dormant", false)):   # (0.47.6)
			C.back().dormant = true
		if bool(c.get("undead", false)):   # (0.47.8)
			C.back().undead = true
		if str(c.get("behavior", "")) != "":   # (0.47.9)
			C.back().behavior = str(c.behavior)
	d.computers = C
	var R: Dictionary = d.get("preset", {})
	var out := {}
	out.settlements = R.get("settlements", []).map(func(s): return {"prov": int(s.prov), "owner": int(s.owner), "stage": int(s.get("stage", 0))})
	out.buildings = R.get("buildings", []).map(func(b):
		var x := {"prov": int(b.prov), "owner": int(b.owner), "type": str(b.type)}
		if not b.get("items", []).is_empty():   # (0.47.20: what a Reliquary holds)
			x.items = b.items.map(func(i): return str(i))
		return x)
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
		if str(gg.get("monster", "")) != "":
			out.gangs.back().monster = str(gg.monster)
		if bool(gg.get("undead", false)):
			out.gangs.back().undead = true
	out.deposits = R.get("deposits", []).map(func(x): return int(x))
	out.deposits_only = bool(R.get("deposits_only", false))
	out.digs = R.get("digs", []).map(func(x): return {"prov": int(x.prov), "item": str(x.get("item", "")), "gold": int(x.get("gold", 0)),
		"wood": int(x.get("wood", 0)), "food": int(x.get("food", 0)), "tech": str(x.get("tech", "")), "shown": bool(x.get("shown", false))})
	out.reserved = {}   # (0.47.9: plots kept for the triggers' buildings: {prov: how many})
	for p in R.get("reserved", {}):
		if int(R.reserved[p]) > 0:
			out.reserved[int(p)] = int(R.reserved[p])
	out.explored = _by_player(R.get("explored", {}), func(v): return v.map(func(x): return int(x)))
	out.wars = R.get("wars", []).map(func(w): return [int(w[0]), int(w[1])])
	out.alliances = R.get("alliances", []).map(func(w): return [int(w[0]), int(w[1])])
	d.preset = out
	d.designs = d.get("designs", []).map(func(x): return design(x))   # (0.47.10)
	d.quests = d.get("quests", []).map(func(Q): return {"id": str(Q.get("id", "")), "kind": str(Q.get("kind", "main")),
		"title": str(Q.get("title", "")), "text": str(Q.get("text", "")), "status": str(Q.get("status", "hidden"))})
	d.behaviors = d.get("behaviors", []).map(behavior)
	d.truce = int(d.get("truce", 0))   # (0.47.12: how many minutes a truce lasts; 0: the usual)
	var T := []
	for t in d.get("triggers", []):
		T.append({"id": str(t.get("id", "")), "name": str(t.get("name", "")), "repeat": bool(t.get("repeat", false)),
			"mode": str(t.get("mode", "and")), "causes": t.get("causes", []).map(_step_norm), "effects": t.get("effects", []).map(_step_norm)})
		if float(t.get("every", 0)) > 0:   # (0.47.12: a repeating one, again after this many seconds while its causes still hold)
			T.back().every = float(t.every)
		if not t.get("groups", []).is_empty():   # (0.47.13)
			T.back().groups = t.groups.map(func(x): return {"id": int(x.get("id", 0)), "mode": str(x.get("mode", "and")), "not": bool(x.get("not", false))})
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
		if k in ["player", "other", "prov", "third", "to"]:
			out[k] = int(v)
		elif k == "n":
			out[k] = float(v)
		elif k == "not":   # (0.47.13: a cause turned round; g: the group it is in)
			if v:
				out[k] = true
		elif k == "g":
			if int(v) > 0:
				out[k] = int(v)
		else:
			out[k] = str(v)
	return out


## 0.47.6: a mission that only one answer opens: {"mission": id, "what": the choice's name, "answer": "1".."4"} ({}: none).
static func _after(a) -> Dictionary:
	if not (a is Dictionary) or str(a.get("mission", "")) == "":
		return {}
	return {"mission": str(a.mission), "what": str(a.get("what", "")), "answer": str(a.get("answer", "1"))}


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


## 0.47.10: a scenario's own soldier (the editor's Armory tab), as Game's designs are; its id is "dx-<race>-<n>".
static func design(x: Dictionary) -> Dictionary:
	var o := {"id": str(x.get("id", "")), "name": str(x.get("name", "Design")), "race": str(x.get("race", "realm")) if x.get("race") != null else "realm", "type": str(x.get("type", "inf")),
		"weapon": str(x.get("weapon", "spear")), "armor": str(x.get("armor", "leather1")), "builtin": false}
	for k in ["shield", "off", "horse"]:
		o[k] = str(x[k]) if x.get(k) != null and str(x[k]) != "" else null
	if o.type == "cav" and o.horse == null and o.race != "wood":
		o.horse = "riding"
	if bool(x.get("two", false)):
		o.two = true
	return o


## [id, name] of every soldier of race rc a scenario can place: the starting designs, its ranged soldier, then the scenario's own.
static func soldiers_of(sc: Dictionary, rc: String) -> Array:
	var R: Dictionary = GameData.c("RANGED")[rc]
	return designs_of(rc) + [[R.id, str(tables_of(rc).unit_defs[R.id].name)]] + sc.get("designs", []).filter(func(d): return d.race == rc).map(func(d): return [d.id, d.name])


## 0.47.10: [id, name] of race rc's caster (Mage, Warlock, Druid).
static func caster_of(rc: String) -> Array:
	return [Game.MAGE, str(tables_of(rc).unit_defs[Game.MAGE].name)]


## 0.47.10: the timers the player sees, as text: a countdown's seconds left (gone once it has run out), a stopwatch's so far.
static func shown_timers(g: Game) -> Array:
	var out := []
	var L: Dictionary = g.scn_run.get("timers", {})
	for id in L:
		var T: Dictionary = L[id]
		if T.get("show", false) and not (T.kind == "countdown" and float(T.v) <= 0.0):
			out.append(Game.fmt_time(float(T.v) if T.kind == "countdown" else floorf(float(T.v))))
	return out


## Where scenario sc uses its own soldier id ("": nowhere).
static func design_used(sc: Dictionary, id: String) -> String:
	if sc.preset.units.any(func(u): return u.get("troops", {}).has(id)):
		return "an army in Setup"
	if sc.preset.gangs.any(func(x): return x.troops.has(id)):
		return "a Bandit Gang in Setup"
	for T in sc.triggers:
		for e in T.causes + T.effects:
			if str(e.get("what", "")).get_slice(":", 1 if str(e.get("what", "")).contains(":") else 0) == id:
				return "the trigger %s" % (T.name if str(T.get("name", "")) != "" else T.id)
	return ""


## [id, name] of race rc's leaders.
static func leaders_of(rc: String) -> Array:
	var out := []
	var LD: Dictionary = GameData.c("LEADERS")
	for k in LD:
		if LD[k].race == rc and not LD[k].get("speaker", false):
			out.append([k, ("%s (campaign)" % LD[k].full) if LD[k].get("campaign", false) else "%s the %s" % [LD[k].name, LD[k].title]])
	return out


## 0.47.20: who can speak in a mission: the leaders, and those who lead no nation (LEADERS' "speaker").
static func speakers() -> Array:
	var out := []
	var LD: Dictionary = GameData.c("LEADERS")
	for k in LD:
		if LD[k].get("speaker", false):
			out.append([k, str(LD[k].full)])
	for rc in RACES:
		out += leaders_of(rc)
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


# --- 0.47.13: the research page's groups, and one nation's research copied to another race ---

const TECH_THEMES := [
	["Economy", ["market", "woodsurplus", "foodsurplus", "granary", "storehouse", "bank", "advfarms", "advmills", "advmines", "mushroom", "reffarms", "refmills",
		"refmines", "traderoutes", "sophfarms", "sophmills", "sophmines", "thugs2", "thugs3", "rep-storage", "rep-trade", "rep-lumber"]],
	["Expansion (Fort Charters, provinces)", ["forts", "forts2", "forts3", "effadmin", "rep-forts", "rep-admin"]],
	["Roads, bridges and builders", ["roads", "roads2", "roads3", "bridges", "autobuild", "rep-masons"]],
	["Scouting", ["autoscout", "stealth", "farsight", "scoutsight", "rep-wayfinders"]],
	["Walls and defenses", ["walls", "walls2", "arrowslits", "moat", "garrisons", "magicforts", "magictowers"]],
	["Forges and Advanced Warfare", ["forge", "battleforge", "warforge", "advwar"]],
	["", ["stable", "horse-breeding", "horse-training", "horde", "charge", "ogrecrush", "rep-horsespeed", "rep-cavhp"]],   # (Riders, Ogres, Champions)
	["Melee weapons and drills", ["w-pike", "w-polearm", "w-halberd", "w-bastard", "w-longsword", "w-greatsword", "w-mace", "w-morningstar", "w-warhammer",
		"w-bearded", "w-battleaxe", "w-waraxe", "w-gladius", "w-rapier", "w-estoc", "dualwield", "twohand", "setpikes", "flanking", "flanking2",
		"rep-sword", "rep-blunt", "rep-pole"]],
	["Ranged weapons", ["w-levercrossbow", "w-windlass", "w-braidedsling", "w-leathersling", "w-compositebow", "w-longbow"]],
	["Armor and shields", ["a-", "s-", "rep-armor", "rep-shield"]],   # (a name that ends in "-": all that begin so)
	["Casters, their towers and gear", ["magetower", "apprentice", "sanctum", "arcanum", "magicwell", "magicabund", "grandstave", "mythicstave", "crypticwand",
		"enigmaticwand", "skull-", "earthquake", "abandon", "rep-magecap", "rep-stave", "rep-wand", "rep-shockcast", "rep-quakecast"]],
	["Schools of magic", ["school-"]],
	["More research to choose from", ["retained", "retained2"]],
	["Repeatable research", ["rep-"]]]
const RIDERS := {"realm": "Riders and horses", "swamp": "Ogres", "wood": "Champions"}
## The same step of research under each race's own id.
const TECH_TWINS := [["w-bastard", "w-bearded", "w-gladius"], ["w-longsword", "w-battleaxe", "w-rapier"], ["w-greatsword", "w-waraxe", "w-estoc"],
	["a-leather2", "a-stag2", "a-spirit2"], ["a-leather3", "a-stag3", "a-spirit3"], ["a-leather4", "a-stag4", "a-spirit4"],
	["a-chain1", "a-wyvern1", "a-mithril1"], ["a-chain2", "a-wyvern2", "a-mithril2"], ["a-chain3", "a-wyvern3", "a-mithril3"], ["a-chain4", "a-wyvern4", "a-mithril4"],
	["a-plate1", "a-dragon1", "a-ornate1"], ["a-plate2", "a-dragon2", "a-ornate2"], ["a-plate3", "a-dragon3", "a-ornate3"], ["a-plate4", "a-dragon4", "a-ornate4"],
	["w-levercrossbow", "w-braidedsling", "w-compositebow"], ["w-windlass", "w-leathersling", "w-longbow"], ["charge", "ogrecrush"]]


## The groups of race rc's research, for the editor: [[heading, [[name, [tech ids]]...]]...]. A tier leaves out the repeatable ones.
static func tech_groups(rc: String) -> Array:
	var L: Array = tables_of(rc).TECHS.filter(func(t): return Races.race_is(t.get("race"), rc))
	var tiers := []
	for b in [["Government", func(t): return t.tree == "gov"], ["Military", func(t): return t.tree == "mil"],
			["Magic", func(t): return t.tree == "mag" and str(t.get("school", "*")) in ["*", "<null>"] and not str(t.id).begins_with("school-")],
			["School spells", func(t): return t.tree == "mag" and not str(t.get("school", "*")) in ["*", "<null>"]]]:
		for n in [1, 2, 3]:
			var ids: Array = L.filter(func(t): return b[1].call(t) and int(t.get("tier", 0)) == n and not str(t.id).begins_with("rep-")).map(func(t): return str(t.id))
			if not ids.is_empty():
				tiers.append(["%s Tier %d" % [b[0], n], ids])
	var themes := []
	for th in TECH_THEMES:
		var ids: Array = L.map(func(t): return str(t.id)).filter(func(id): return th[1].any(func(k): return id == k or (str(k).ends_with("-") and id.begins_with(k))))
		if not ids.is_empty():
			themes.append([th[0] if th[0] != "" else RIDERS[rc], ids])
	return [["By tier", tiers], ["By use", themes]]


## Tech id as race rc knows it: the same one, else its twin; "": it has none.
static func tech_for(id: String, rc: String) -> String:
	var T: Array = techs_of(rc).map(func(t): return str(t[0]))
	if T.has(id):
		return id
	for tw in TECH_TWINS:
		if tw.has(id):
			for x in tw:
				if T.has(x):
					return x
	return ""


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
	if sc.get("after", {}).get("mission", "") == sc.id:
		errs.append("it opens after itself")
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
		elif b.type == Quests.RELIQUARY and not sc.get("switches", {}).get("quests", true):
			errs.append("a Reliquary in province %d needs the Quests switch on (Switches tab)" % b.prov)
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
	var asks := asks_of(sc)
	var behs: Array = sc.get("behaviors", []).map(func(b): return b.id)
	for i in sc.computers.size():
		if str(sc.computers[i].get("behavior", "")) != "" and not behs.has(sc.computers[i].behavior):
			errs.append("Player %d: no such AI behavior (%s)" % [i + 2, sc.computers[i].behavior])
	for B in sc.get("behaviors", []):
		var bn := "Behavior \"%s\"" % (B.name if B.name != "" else B.id)
		for pn in B.attacks:
			if B.attacks[pn].type == "with" and (int(B.attacks[pn].third) < 1 or int(B.attacks[pn].third) > 1 + sc.computers.size() or int(B.attacks[pn].third) == pn):
				errs.append("%s: no nation picked to follow into war" % bn)
		if B.want.any(func(p): return B.avoid.has(p)):
			errs.append("%s: a province it wants is also one it won't expand to" % bn)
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
			elif not (c.kind in ["time", "timer", "bandits", "bandits_killed", "prisoners", "fired"]) and (int(c.get("player", 1)) < 1 or int(c.get("player", 1)) > players):
				errs.append("%s: there's no Player %d" % [nm, int(c.get("player", 1))])
			elif c.kind == "fired" and (str(c.get("what", "")) == T.id or not sc.triggers.any(func(x): return x.id == str(c.get("what", "")))):
				errs.append("%s: no other trigger picked for \"has fired\"" % nm)
			elif c.kind == "choice" and not asks.any(func(a): return a.what == str(c.get("what", "")) and a.answers.any(func(x): return x[0] == str(c.get("answer", "")))):
				errs.append("%s: no such choice or answer (%s)" % [nm, c.get("what", "")])
			elif c.kind in ["invaded", "declared", "met", "war_over", "raided"] and (int(c.get("other", 0)) < 0 or int(c.get("other", 0)) > players or int(c.get("other", 0)) == int(c.get("player", 1))):
				errs.append("%s: no other player for \"%s\"" % [nm, c.kind])
			elif c.kind in ["alliance", "war", "flirt", "growl"] and (int(c.get("other", 0)) < 1 or int(c.get("other", 0)) > players or int(c.get("other", 0)) == int(c.get("player", 1))):
				errs.append("%s: no other player for the %s" % [nm, c.kind])
			elif c.kind == "jailed" and int(c.get("player", 1)) < 2:
				errs.append("%s: only a computer nation's leader can be a prisoner" % nm)
			elif c.kind in ["explored", "bandits_killed", "holds", "developed", "occupies"] and (int(c.get("prov", -1)) < 0 or int(c.get("prov", -1)) >= n):
				errs.append("%s: no province picked" % nm)
		for e in T.effects:
			if not EFFECTS.has(e.kind):
				errs.append("%s: no such effect %s" % [nm, e.kind])
			elif e.kind in ["spawn_unit", "spawn_building", "resource", "tech", "notify", "give_prov", "explore", "lock", "storm"] and (int(e.get("player", 1)) < 1 or int(e.get("player", 1)) > players):
				errs.append("%s: there's no Player %d" % [nm, int(e.get("player", 1))])
			elif (ORDER_EFFECTS.has(e.kind) or e.kind in ["imprison", "free"]) and (int(e.get("player", 1)) < 2 or int(e.get("player", 1)) > players):
				errs.append("%s: only a computer nation takes that order (%s)" % [nm, e.kind])
			elif e.kind in PAIR_EFFECTS and not (e.kind == "attack" and int(e.get("other", 0)) == 0 and str(e.get("type", "")) in ["never", "normal"]) \
					and (int(e.get("player", 1)) < 1 or int(e.get("player", 1)) > players or int(e.get("other", 0)) < 1 or int(e.get("other", 0)) > players or int(e.get("other", 0)) == int(e.get("player", 1))):
				errs.append("%s: no other player picked (%s)" % [nm, e.kind])
			elif e.kind == "attack" and str(e.get("type", "")) == "with" and (int(e.get("third", 0)) < 1 or int(e.get("third", 0)) > players or int(e.get("third", 0)) in [int(e.get("player", 1)), int(e.get("other", 0))]):
				errs.append("%s: no nation picked to follow into war" % nm)
			elif e.kind == "stance" and (int(e.get("other", 0)) < 0 or int(e.get("other", 0)) > players or int(e.get("other", 0)) == int(e.get("player", 1))):
				errs.append("%s: no other player for the alliance answers" % nm)
			elif e.kind == "behavior" and not behs.has(str(e.get("what", ""))):
				errs.append("%s: no such AI behavior (make one on the AI tab)" % nm)
			elif e.kind == "give_prov" and ([sc.player.start] + sc.computers.map(func(c): return c.start)).has(int(e.get("prov", -1))):
				errs.append("%s: a capital can't change hands this way" % nm)
			elif e.kind == "lock" and (int(e.get("other", 0)) < 0 or int(e.get("other", 0)) > players or int(e.get("other", 0)) == int(e.get("player", 1))):
				errs.append("%s: no other player picked (%s)" % [nm, e.kind])
			elif e.kind == "way" and way_edge(w.edges, int(e.get("prov", -1)), int(e.get("to", -1))) < 0:
				errs.append("%s: no river, mountains or trees between the two provinces for a way to go through" % nm)
			elif e.kind == "ask" and (str(e.get("what", "")) == "" or answers_of(e).size() < 2):
				errs.append("%s: a choice needs a name and at least two answers" % nm)
			elif e.kind in ["spawn_unit", "spawn_building", "mob", "give_prov", "explore"] and (int(e.get("prov", -1)) < 0 or int(e.get("prov", -1)) >= n):
				errs.append("%s: no province picked" % nm)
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
		"triggers": sc.triggers.duplicate(true), "quests": sc.quests.duplicate(true), "banned": {}, "kind": sc.kind,
		"behaviors": sc.behaviors.duplicate(true), "reserved": sc.preset.reserved.duplicate(), "designs": sc.designs.duplicate(true),
		"truce": sc.truce * 60, "dungeon": uses_dungeon(sc)}
	Dungeons.mission_table(g)
	for x in g.scn.designs:   # (0.47.10: the scenario's own soldiers)
		g.register_design(x)
	for pl in sc.preset.get("banned", {}):   # (0.45.0: by the game's own player ids)
		if ids.has(pl):
			g.scn.banned[ids[pl]] = sc.preset.banned[pl].duplicate()
	g.scn_run = new_run(sc)
	_set_up(g, sc, ids)
	g.prov_names = []   # (made again with the locked names)
	# 0.47.18: the research on offer was drawn before the bans and the starting research were known: what can't be had is taken
	# off, and the free places filled
	g.in_seat(Game.HOST, func():
		for tr in g.tech:
			var can: Array = g.avail_techs(tr).map(func(x): return x.id)
			g.tech[tr].opts = g.tech[tr].opts.filter(func(id): return can.has(id))
			g.top_up_options(tr))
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
			if place_building(g, ids[b.owner], b.prov, b.type) and b.type == Quests.RELIQUARY and not b.get("items", []).is_empty():
				Quests.reliquary_at(g, b.prov)["items"] = b.items.filter(func(i): return Quests.item(str(i)) != null and not Quests.is_art(str(i))).slice(0, Quests.slots())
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
			if str(id).begins_with("school-") and g.nations.has(ids[pl]):   # (0.47.10: a computer's placed casters know their school)
				g.nations[ids[pl]].school = str(id).substr(7)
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
			var n := 0
			for k in gg.troops:
				n += int(gg.troops[k])
			place_mob(g, gg.prov, str(gg.get("monster", "")), gg.troops, n, gg.drop, bool(gg.get("undead", false)))
			if gg.drop != "":
				used[gg.drop] = true
	for b in R.buildings:   # (0.47.20: and in the Reliquaries)
		for id in b.get("items", []):
			used[str(id)] = true
	for T in sc.triggers:   # (0.47.8: and those of the gangs and creatures still to come)
		for e in T.effects:
			if e.kind == "mob" and str(e.get("item", "")) != "":
				used[str(e.item)] = true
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
	for i in sc.computers.size():   # (0.47.6: who starts dormant; 0.47.8: whose soldiers are undead)
		if bool(sc.computers[i].get("undead", false)) and g.nations.has(ids[i + 2]):
			g.nations[ids[i + 2]].undead = true
		if not g.nations.has(ids[i + 2]):
			continue
		if str(sc.computers[i].get("behavior", "")) != "":   # (0.47.9)
			_give_order(g, g.nations[ids[i + 2]], {"kind": "behavior", "what": sc.computers[i].behavior})
		if bool(sc.computers[i].get("dormant", false)):
			_give_order(g, g.nations[ids[i + 2]], {"kind": "state", "type": "dormant"})
	for A in sc.player.get("artifacts", []):   # 0.47.20: what Player 1 starts with, for good or for how an earlier mission was won
		if Quests.is_art(A.id) and not g.has_art(Game.HOST, A.id) and (A.after.is_empty() or Progress.won_with(A.after)):
			g.artifacts[Game.HOST] = g.artifacts.get(Game.HOST, []) + [A.id]
	g.scn_run.events = []   # (the wars it starts with weren't declared)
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

## 0.47.8: the creatures a scenario can place: [[kind, name]].
const MOBS := [["ent", "Walking Ents"], ["zombie", "Roaming Zombies"], ["jackal", "Jackal-men"], ["knuckledragger", "Plains Knuckledragger"],
	["ursacub", "Cub of Ursa"], ["dunestalker", "Dunestalker"], ["bogwalker", "Bogwalker"]]


## The soldier kind creatures of kind monster are.
static func mob_troop(monster: String) -> String:
	if Quests.BEASTS.has(monster):
		return str(Quests.BEASTS[monster].troop)
	return str(GameData.c("MONSTERS").get(monster, {}).get("troop", ""))


## A gang of troops, or n creatures of kind monster, in province p, hostile to everyone and staying put; drop: the relic
## they carry (""); undead: its soldiers are Ghouls.
static func place_mob(g: Game, p: int, monster: String, troops: Dictionary, n: int, drop := "", undead := false, looks := 0):
	if p < 0 or p >= g.G.provs.size() or g.G.provs[p].get("lake", false):
		return null
	var a: Dictionary
	if monster != "":
		if Quests.BEASTS.has(monster):
			Quests.install_beasts()
		if not GameData.c("MONSTERS").has(monster):
			return null
		a = g.spawn_monster(p, monster, maxi(1, n))
		a.placed = true   # (0.47.17: it drops what the scenario gives it, nothing of its kind's own)
		if Quests.BEASTS.has(monster):
			a.primal = true
	else:
		# 0.47.18: soldiers of the same band who come to a province where it already stands join it: one gang, its slingers behind
		for u in g.units:
			if u.get("bandit", false) and u.get("placed", false) and u.get("monster") == null and u.prov == p and u.get("battle") == null and g.troop_count(u) > 0 \
					and bool(u.get("undead", false)) == undead and int(u.get("looks", 0)) == looks and (drop == "" or str(u.get("drop", "")) == ""):
				for k in troops:
					u.troops[k] = int(u.troops.get(k, 0)) + int(troops[k])
				if drop != "":
					u.drop = drop
				return u
		a = g.spawn_bandit(p)
		a.troops = troops.duplicate()
		if looks and g.is_nation(looks):   # (in a nation's colors; still nobody's)
			a.looks = looks
		a.placed = true   # (drawn as the soldiers chosen, not as a gang of a random race)
		if undead:
			a.undead = true
			var names: Array = GameData.c("MONSTERS").zombie.names
			a.name = "%s %s" % [g.prov_name(p), names[int(a.id) % names.size()]]
	if drop != "":
		a.drop = drop
	return a


## Soldiers troops ({design: n}) for nation o in province p (a new army).
static func place_troops(g: Game, o: int, p: int, troops: Dictionary) -> void:
	for k in troops:
		if not g.DSTATS.has(k):   # (0.47.10: a soldier the scenario no longer has)
			troops = troops.duplicate()
			troops.erase(k)
			place_troops(g, o, p, troops)
			return
	if troops.is_empty():
		return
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
## reserved (0.47.9: a trigger's building): it goes on a plot reserved there, when there is one.
static func place_building(g: Game, o: int, p: int, type: String, reserved := false) -> bool:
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
	var kept := g.reserved_plots(p)
	var plots: int = GameData.c("PLOTS_BY_STAGE")[mini(int(g.buildings[p].get("stage", 0)), 2)] - (0 if reserved else kept)
	var k := 0
	if reserved and kept > 0 and not used.has(g.plot_cap(p)):   # (the first plot past those anyone may use: no Mason can be at it)
		k = g.plot_cap(p)
		g.scn.reserved[p] = kept - 1
	else:
		if used.size() >= plots:
			return false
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
# 0.47.6, causes: choice (what: an ask's name, answer: "1".."4"), met (other), power (its shown Army Power, n), invaded
#   (an army at war with it, of other or anyone's (0), is in its land); and the moments declared (war, on other or
#   anyone (0)), flirt and growl (at other's leader; n: only the n-th time, 0: every time; growl's mood: any, good, bad).
# 0.47.6, effects: ask (what: the choice's name, speaker, title, text, a, b, c, d: the answers), and a computer nation's
#   orders, kept in N.orders: state (type: dormant | awake), plays_as (what: a rule set), attack (other, type: ATTACKS, n,
#   third), demand (type: DEMANDS, at 100 warscore), stance (other or everyone (0), type: STANCES), guard (prov, -1: no
#   longer), help (other, type: on | off); ally, unally, declare_war, peace (other): at once.
# 0.47.7: cause holds (prov: the nation owns that province); effect way (player: whose doing, prov, to, type: open |
#   close): a bridge over the river, an Underground Passage through the mountains or a path through the trees between them.
# 0.47.8: effect mob (prov, what: a MOBS kind, "gang:<design>" or "ghoul:<design>", n, item: the relic they carry or "").
# 0.47.12, causes: occupies (prov: its armies hold it, or it owns it), war_over (other or anyone (0): the moment), jailed (its
#   leader is in Player 1's Dungeon), prisoners (n); effect imprison (a computer nation); declare_war's type: all | alone.
# 0.47.13: a trigger's "groups": [{"id", "mode", "not"}]: causes with "g": id count together as one; "not" turns a cause or a
#   group round; mode nand: not all of them. Cause fired (what: a trigger's id): it has fired.
# 0.47.15, effects: free (a computer nation: its leader leaves the Dungeon), storm (player, what: a terrain, type: all | land |
#   units), sound (what: Sound.mission_sounds).
# 0.47.22, cause raided (player: who lost it, other or anyone (0), what: a relic or "" for any): the moment a peace takes it.
# 0.47.20, effect artifact (player, what: Quests.is_art): theirs for good.
# 0.47.9, effects: behavior (a computer nation; what: a behavior's id: it replaces all its orders), give_prov (player: the new
#   owner, prov; never a capital), explore (player, prov), meet (player, other), lock (player, other or everyone (0), what: ACTS,
#   type: prohibit | allow). Behaviors: {"id", "name", "ai": rule set or "", "dormant", "prio": {PRIOS: LEVELS}, "max": provinces
#   (0: by its difficulty), "want": [prov], "avoid": [prov], "guard": prov or -1, "stances": {player or 0: STANCES}, "attacks":
#   {player: {"type", "n", "third"}}, "war_at": percent of their power it goes to war at (0: by its difficulty), "posture",
#   "demand", "help": [player]}. spawn_building uses the province's reserved plots first (preset.reserved {prov: n}).
# A trigger fires when its causes come true (a repeating one again each time they come true after being false); its
# effects run in order, a wait holding the rest back (game time: paused, it waits too).
# Every check is a rule (the same in every copy of the game); the pop-ups are the view's (on_scn).

const CAUSES := ["building", "unit", "resource", "tech", "provinces", "explored", "alliance", "war", "item", "carried", "bandits", "bandits_killed", "time", "timer",
	"choice", "holds", "met", "power", "invaded", "declared", "flirt", "growl", "developed", "occupies", "war_over", "jailed", "prisoners", "fired", "raided"]

## 0.46.5: which bandits the "bandits" and "bandits_killed" causes count: the gangs, the monsters, or both.
const BANDIT_KINDS := [["gangs", "Bandit Gangs"], ["monsters", "Monsters"], ["any", "Gangs and monsters"]]
const EFFECTS := ["notify", "victory", "defeat", "quest", "spawn_unit", "spawn_building", "resource", "tech", "timer", "wait",
	"ask", "state", "plays_as", "attack", "demand", "stance", "ally", "unally", "declare_war", "peace", "guard", "help", "way", "mob",
	"behavior", "give_prov", "explore", "meet", "lock", "imprison", "free", "storm", "sound", "artifact"]
## 0.47.9: what an AI behavior (sc.behaviors) can say, besides what the effects above do: [[id, what the editor shows]].
const LEVELS := [["none", "None at all"], ["low", "Low"], ["normal", "Normal"], ["high", "High"]]
const PRIOS := [["expand", "Expansion"], ["economy", "Economy"], ["army", "Army"], ["research", "Research"]]
const POSTURES := [["normal", "By its difficulty"], ["defend", "Defends its own land only"], ["attack", "Goes on the attack"],
	["counter", "Defends, and strikes back when stronger"]]   # (0.47.17: against each enemy whose Army Power is well below its own)
## 0.47.17: which soldiers a computer nation mostly trains; or one of the scenario's own (its id).
const TOGETHER := [["", "Each nation on its own"], ["stack", "As one great army"], ["near", "Near each other, converging to attack"]]   # (0.47.18)
const PREFERS := [["", "A usual mix"], ["cav", "Riders, Ogres or Champions"], ["inf", "Foot soldiers"], ["rng", "Ranged soldiers"]]
## 0.47.9: the diplomatic actions a trigger can prohibit (Scenario.lock_why).
const ACTS := [["ally_end", "Ending their alliance"], ["ally", "Making an alliance"], ["declare", "Declaring war"], ["join", "Joining a war against them"],
	["peace", "Making peace"], ["proclaim", "Proclaiming or renouncing an enemy"], ["gift", "Gifts"], ["flirt", "Flirting"], ["growl", "Growling"], ["bribe", "Bribes"],
	["access", "Military access"], ["share", "Sharing contacts"], ["trade", "Trade Networks"], ["crime", "Organized Crime"], ["spy", "Spying"], ["all", "Every diplomatic action"]]
## 0.47.6: what the effects that steer a computer nation can say: [[id, what the editor shows]].
const STATES := [["dormant", "Dormant (no income, does nothing)"], ["awake", "Awake"]]
const ATTACKS := [["normal", "By its own judgment"], ["never", "Never"], ["period", "Periodically: this many seconds after a truce ends"],
	["power", "When its total Army Power reaches a number"], ["target_war", "This many seconds after they declare war on someone else"],
	["with", "This many seconds after another nation is at war with them"]]
const DEMANDS := [["normal", "By its own judgment"], ["land", "Land"], ["gold", "Money (300 gold; with Advanced Warfare the whole treasury)"],
	["relics", "Relics from their Reliquaries (land, if they have none)"]]   # (0.47.22)
const STANCES := [["normal", "By its own opinion"], ["always", "Always friend"], ["neutral", "Always neutral"], ["enemy", "Always enemy"],
	["never", "By its opinion, but never allies"]]
const MOODS := [["any", "However it went"], ["good", "They liked it"], ["bad", "They took it badly"]]
const ORDER_EFFECTS := ["behavior", "state", "plays_as", "attack", "demand", "stance", "guard", "help"]   # (a computer nation's only)
const PAIR_EFFECTS := ["meet", "ally", "unally", "declare_war", "peace", "attack", "help"]   # (toward another nation)
## 0.47.7: what a way through each kind of closed border is (Game.paths).
const WAYS := {"river": "bridge", "mountains": "tunnel", "ruins": "tunnel", "trees": "forest", "palms": "forest"}
const EVENTS := ["declared", "flirt", "growl", "war_over", "raided"]   # (causes that are true for the moment it happens)
const ANSWERS := ["a", "b", "c", "d"]
## 0.47.11: the backgrounds a choice's buttons can have (the effect's "a_color" and so on): [id, name, color]
const BTN_COLORS := [["", "Parchment (usual)", ""], ["red", "Red", "#a8322b"], ["orange", "Orange", "#c8691f"], ["gold", "Gold", "#e0b23a"], ["green", "Green", "#3f7d3a"],
	["teal", "Teal", "#2b7f82"], ["blue", "Blue", "#2f5fa8"], ["purple", "Purple", "#6d438f"], ["gray", "Gray", "#6f6f73"], ["black", "Black", "#26242a"], ["white", "White", "#f2efe6"]]
const FRIEND_OP := 100   # (an "always enemy" counts as much against)
const MODES := ["and", "or", "xor", "xand", "nand"]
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
			"kills": 0, "deaths": 0, "wars": 0}, "prev": {},
		"choices": {}, "asking": [], "events": [], "now": [], "counts": {}}


## Every game step of a scenario game that isn't paused (Game.step).
static func step(g: Game) -> void:
	var run: Dictionary = g.scn_run
	if run.is_empty():
		return
	# (0.47.16: by the game clock: alone, the game steps once a picture, not every STEP, and timers ran about 3 times too fast)
	var dt := maxf(0.0, g.t - float(run.get("at", g.t)))
	run.at = g.t
	for id in run.timers:
		var T: Dictionary = run.timers[id]
		if T.on:
			T.v = maxf(0.0, T.v - dt) if T.kind == "countdown" else T.v + dt
	_stock_stats(g, run)
	run.now = run.get("events", [])   # (0.47.6: what happened since the last step: the "declared", "flirt" and "growl" causes)
	run.events = []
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
			if T.has("every"):
				if not run.has("again"):
					run.again = {}
				run.again[tid] = g.t + float(T.every)
		elif now and T.get("repeat", false) and T.has("every") and g.t >= float(run.get("again", {}).get(tid, INF)):   # (0.47.12)
			run.fired[tid] = int(run.fired.get(tid, 0)) + 1
			run.seqs.append({"trig": i, "i": 0, "at": g.t})
			run.again[tid] = g.t + float(T.every)
	run.now = []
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
	_step_attacks(g)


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
	# (0.47.13: each group counts as one, by its own mode; "not" turns a cause or a group round)
	var by := {0: []}
	for x in T.get("groups", []):
		by[int(x.id)] = []
	for c in C:
		by[int(c.get("g", 0)) if by.has(int(c.get("g", 0))) else 0].append(cause(g, c) != bool(c.get("not", false)))
	var all: Array = by[0]
	for x in T.get("groups", []):
		if not by[int(x.id)].is_empty():
			all.append(_joined(str(x.mode), by[int(x.id)]) != bool(x.get("not", false)))
	return _joined(str(T.get("mode", "and")), all)


## Whether the true and false of L together make true, by mode.
static func _joined(mode: String, L: Array) -> bool:
	var n := L.count(true)
	match mode:
		"or":
			return n > 0
		"xor":
			return n == 1
		"xand":
			return n == 0 or n == L.size()
		"nand":
			return n < L.size()
	return n == L.size()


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
			return Quests.count(g, o, what) > 0 or g.has_art(o, what)   # (0.47.20: or it is an artifact of theirs)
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
		"choice":
			return str(g.scn_run.get("choices", {}).get(what, "")) == str(c.get("answer", "1"))
		"holds":
			return o != 0 and g.nation_of(int(c.get("prov", -1))) == o
		"developed":   # 0.47.12: o holds province prov, developed to level n (0 to 3: full)
			var p := int(c.get("prov", -1))
			var r = g.dev_rec(p)
			return o != 0 and g.nation_of(p) == o and _cmp(c, int(r.lv) if r != null else 0)
		"occupies":   # 0.47.12: o's armies hold province prov in a war (or it is o's own)
			var p := int(c.get("prov", -1))
			return o != 0 and g.buildings.has(p) and (g.nation_of(p) == o or int(g.occ.get(p, 0)) == o)
		"war_over":   # 0.47.12: a war between o and the other (0: anyone) ended just now
			var on := nation(g, c.get("other", 0))
			return o != 0 and g.scn_run.get("now", []).any(func(e): return (e.kind == "war_over" and ((int(e.by) == o and (on == 0 or int(e.on) == on))
				or (int(e.on) == o and (on == 0 or int(e.by) == on)))))
		"raided":   # 0.47.22: the other (0: anyone) took a relic (what; "": any) from o's Reliquaries just now
			var on := nation(g, c.get("other", 0))
			return o != 0 and g.scn_run.get("now", []).any(func(e): return e.kind == "raided" and int(e.by) == o and (on == 0 or int(e.on) == on) and (what == "" or str(e.mood) == what))
		"jailed":   # 0.47.12: o's leader is in Player 1's Dungeon
			return o != 0 and is_jailed(g, o)
		"fired":   # 0.47.13: that trigger has fired (once is enough)
			return g.scn_run.fired.has(what)
		"prisoners":
			return _cmp(c, g.scn_run.get("jail", []).size())
		"met":
			if int(c.get("other", 0)) == 0:   # (0.47.9: anyone at all)
				return o != 0 and g.live_nations().any(func(x): return x != o and g.has_met(o, x))
			return o != 0 and g.has_met(o, nation(g, c.get("other", 0)))
		"power":
			return _cmp(c, g.nation_shown_power(o))
		"invaded":
			var by := nation(g, c.get("other", 0))
			return g.units.any(func(u): return (u.kind == "army" and g.nation_of(u.prov) == o and (by == 0 or u.owner == by)
				and g.at_war(u.owner, o) and not u.get("retreating", false) and not u.get("_gone", false)))
		"declared", "flirt", "growl":
			var on := nation(g, c.get("other", 0))
			var nth := int(c.get("n", 0))
			var mood := str(c.get("mood", "any"))
			return g.scn_run.get("now", []).any(func(e): return (e.kind == c.kind and int(e.by) == o and (on == 0 or int(e.on) == on)
				and (c.kind == "declared" or nth <= 0 or int(e.n) == nth) and (c.kind != "growl" or mood == "any" or mood == "" or mood == str(e.mood))))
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
				place_building(g, o, int(e.get("prov", -1)), what, true)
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
			if kind == "stop":   # (0.47.10: it stands still, off the screen; the causes still read it)
				if run.timers.has(what):
					run.timers[what].on = false
					run.timers[what].show = false
				return
			run.timers[what] = {"kind": kind, "v": float(e.get("n", 0)) if kind == "countdown" else 0.0, "on": true, "show": str(e.get("show", "hidden")) == "shown"}
		"ask":
			var ans := answers_of(e)
			if ans.is_empty():
				return
			var ev := {"kind": "ask", "what": what, "speaker": str(e.get("speaker", "")), "title": str(e.get("title", "")),
				"text": str(e.get("text", "")), "answers": ans, "colors": ans.map(func(a): return btn_color(str(e.get(ANSWERS[int(a[0]) - 1] + "_color", ""))))}
			run.asking = run.get("asking", []).filter(func(x): return x.what != what) + [ev]   # (kept till it's answered: a loaded game asks again)
			_event(g, ev)
		"declare_war":
			_pair_now(g, "declare_war", o, nation(g, e.get("other", 0)), str(e.get("type", "all")) == "alone")
		"ally", "unally", "peace":
			_pair_now(g, str(e.kind), o, nation(g, e.get("other", 0)))
		"imprison":
			imprison(g, o)
		"free":
			free_leader(g, o)
		"storm":
			storm(g, o, what, str(e.get("type", "all")))
		"artifact":
			if g.is_nation(o) and Quests.is_art(str(e.get("what", ""))):
				Quests.deposit(g, o, str(e.what))
		"sound":
			_event(g, {"kind": "sound", "what": what})
		"give_prov":
			_give_prov(g, o, int(e.get("prov", -1)))
		"explore":
			var ep := int(e.get("prov", -1))
			if ep >= 0 and ep < g.G.provs.size():
				if o == Game.HOST:
					g.in_seat(o, func():
						g.known[ep] = true
						g.compute_fog())
				elif g.nations.has(o):
					g.nations[o].surveyed[ep] = true
		"meet":
			_meet(g, o, nation(g, e.get("other", 0)))
		"lock":
			_lock(g, o, nation(g, e.get("other", 0)), what, str(e.get("type", "prohibit")) == "prohibit")
		"mob":
			var sp := what.split(":")
			var id := str(e.get("item", ""))
			if sp.size() == 2 and not g.unit_defs.has(sp[1]):
				return
			place_mob(g, int(e.get("prov", -1)), what if sp.size() == 1 else "", {} if sp.size() == 1 else {sp[1]: maxi(1, int(e.get("n", 1)))},
				int(e.get("n", 1)), id, sp[0] == "ghoul", nation(g, e.get("looks", 0)) if int(e.get("looks", 0)) > 0 else 0)
		"way":
			_way(g, o, int(e.get("prov", -1)), int(e.get("to", -1)), str(e.get("type", "open")) == "close")
		_:
			if ORDER_EFFECTS.has(str(e.kind)) and g.nations.has(o):
				_give_order(g, g.nations[o], e)


# ---------------------------------------------------------------------------------------------------------------------
# 0.47.6: choices, and what a scenario tells its computer nations (N.orders, saved with the nation)

## Province p becomes nation o's: an empty one its outpost, another's as if won in a peace (its buildings stay). A capital
## can't be given away.
static func _give_prov(g: Game, o: int, p: int) -> void:
	if o == 0 or not g.alive_nation(o) or p < 0 or p >= g.G.provs.size() or g.G.provs[p].get("lake", false) or g.nation_of(p) == o:
		return
	var from := g.nation_of(p)
	if from != 0 and g.capital_of(from) == p:
		return
	if g.buildings.has(p):
		g.transfer_prov(p, o)
	else:
		g.buildings[p] = {"stage": 0, "born": -10, "owner": o}
		if o == Game.HOST:
			g.surveyed[p] = -10
			g.known[p] = true
		elif g.nations.has(o):
			g.nations[o].surveyed[p] = true
	g.evict_armies()
	g.compute_income()
	g.compute_fog()
	if o == Game.HOST:
		g.toast("%s is yours now." % g.prov_name(p))
	elif from == Game.HOST:
		g.toast("%s now belongs to the %s." % [g.prov_name(p), g.player_info(o).name], true)


## Nations a and b meet, as if a Wayfinder had found them.
static func _meet(g: Game, a: int, b: int) -> void:
	if a == 0 or b == 0 or a == b or not g.alive_nation(a) or not g.alive_nation(b) or g.has_met(a, b):
		return
	if a != Game.HOST and b != Game.HOST:
		g.ai_met[Game.pair_key(a, b)] = true
		return
	var x := b if a == Game.HOST else a
	g.in_seat(Game.HOST, func(): g.meet_nation(x))


## Nation a may no longer (or again) do act toward b, or toward anyone (b 0).
static func _lock(g: Game, a: int, b: int, act: String, on: bool) -> void:
	if a == 0:
		return
	if not g.scn_run.has("locks"):
		g.scn_run.locks = {}
	var L: Dictionary = g.scn_run.locks
	var k := "%d>%d" % [a, b]
	if on:
		if not L.has(k):
			L[k] = {}
		L[k][act] = true
	elif act == "all":   # (everything allowed again: with everyone means with each of them too)
		for x in L.keys():
			if x == k or (b == 0 and str(x).begins_with("%d>" % a)):
				L.erase(x)
	elif L.has(k):
		L[k].erase(act)


## Why nation a may not do act (ACTS) toward b in this mission ("" when it may). Ending an alliance and making peace are both
## sides' doing: a lock on either holds.
static func lock_why(g: Game, a: int, b: int, act: String) -> String:
	var L: Dictionary = g.scn_run.get("locks", {})
	if L.is_empty():
		return ""
	var keys := ["%d>%d" % [a, b], "%d>0" % a]
	if act in ["ally_end", "peace"]:
		keys += ["%d>%d" % [b, a], "%d>0" % b]
	for k in keys:
		if L.has(k) and (L[k].has(act) or L[k].has("all")):
			return "Not possible right now"
	return ""


## The lock (ACTS) that a button of the Diplomacy window, or dx_act's act, comes under.
static func lock_of(g: Game, a: int, b: int, act: String) -> String:
	if act == "ally":
		return "ally_end" if g.allied(a, b) else "ally"
	return "access" if act in ["grant", "ask", "giveback"] else act


## 0.47.9: what nation N's behavior says of its priority k (PRIOS): LEVELS, "normal" when nothing.
static func prio(N: Dictionary, k: String) -> String:
	return str(N.get("orders", {}).get("ai", {}).get("prio", {}).get(k, "normal"))


## What nation N's behavior says about k ("want", "avoid", "max", "war_at", "posture"), or dflt.
static func ai_say(N: Dictionary, k: String, dflt):
	return N.get("orders", {}).get("ai", {}).get(k, dflt)


## Nation N takes up behavior B: it replaces every order it had.
static func apply_behavior(g: Game, N: Dictionary, B: Dictionary) -> void:
	var told := told_enemy(g, N.id)
	N.orders = {"ai": {"id": B.id, "prio": B.prio.duplicate(), "max": B.max, "want": B.want.duplicate(), "avoid": B.avoid.duplicate(), "war_at": B.war_at, "posture": B.posture,
		"solo": B.solo, "lose": B.lose, "lose_more": B.lose_more, "power_max": B.power_max, "prefer": B.prefer, "stay_off": B.stay_off, "together": B.together}}
	N.warPlan = null
	if B.ai != "":
		_give_order(g, N, {"kind": "plays_as", "what": B.ai})
	if B.dormant:
		_give_order(g, N, {"kind": "state", "type": "dormant"})
	for n in B.stances:
		if nation(g, n) != N.id and (n == 0 or nation(g, n) != 0):
			_give_order(g, N, {"kind": "stance", "other": n, "type": B.stances[n]})
	if told != 0 and told_enemy(g, N.id) != told and g.enemy_of(N.id) == told:
		g.renounce_enemy(N.id)   # (the enemy the old behavior told it to have)
	for n in B.attacks:
		if nation(g, n) != N.id and (n == 0 or nation(g, n) != 0):
			_give_order(g, N, {"kind": "attack", "other": n, "type": B.attacks[n].type, "n": B.attacks[n].n, "third": B.attacks[n].third})
	_give_order(g, N, {"kind": "demand", "type": B.demand})
	_give_order(g, N, {"kind": "guard", "prov": B.guard})
	for n in B.help:
		if nation(g, n) != N.id:
			_give_order(g, N, {"kind": "help", "other": n, "type": "on"})


## A behavior with everything in it (the editor's "new" one is {} with an id).
static func behavior(b: Dictionary) -> Dictionary:
	var out := {"id": str(b.get("id", "")), "name": str(b.get("name", "")), "ai": str(b.get("ai", "")), "dormant": bool(b.get("dormant", false)), "prio": {},
		"max": int(b.get("max", 0)), "want": b.get("want", []).map(func(p): return int(p)), "avoid": b.get("avoid", []).map(func(p): return int(p)),
		"guard": int(b.get("guard", -1)), "stances": {}, "attacks": {}, "war_at": int(b.get("war_at", 0)), "posture": str(b.get("posture", "normal")),
		"demand": str(b.get("demand", "normal")), "help": b.get("help", []).map(func(n): return int(n)),
		"solo": bool(b.get("solo", false)), "lose": int(b.get("lose", 0)), "lose_more": int(b.get("lose_more", 0)),
		"together": str(b.get("together", "")),   # (0.47.18: how it fights beside allies told the same: TOGETHER)
		"prefer": str(b.get("prefer", "")), "stay_off": bool(b.get("stay_off", false)),   # (0.47.17)
		"power_max": int(b.get("power_max", 0))}   # (0.47.15: trains no more soldiers at this Army Power; 0: no limit)
	for k in PRIOS:
		out.prio[k[0]] = str(b.get("prio", {}).get(k[0], "normal"))
	for n in b.get("stances", {}):
		out.stances[int(n)] = str(b.stances[n])
	for n in b.get("attacks", {}):
		var x: Dictionary = b.attacks[n]
		out.attacks[int(n)] = {"type": str(x.get("type", "never")), "n": float(x.get("n", 0)), "third": int(x.get("third", 0))}
	return out


## The border between provinces p and q in the edges E: its index (-1: none that a way can go through).
static func way_edge(E: Array, p: int, q: int) -> int:
	for i in E.size():
		if WAYS.has(str(E[i].get("style", ""))) and [int(E[i].a), int(E[i].b)] in [[p, q], [q, p]]:
			return i
	return -1


## A way through the closed border between p and q, opened (or closed again) by nation o.
static func _way(g: Game, o: int, p: int, q: int, close: bool) -> void:
	var i := way_edge(g.world.edges, p, q)
	if i < 0 or bool(g.world.edges[i].open) == not close or (close and not g.paths.has(i)):
		return
	var kind: String = WAYS[g.world.edges[i].style]
	if close:
		g.close_edge(i)
	else:
		g.open_edge(i, kind)
	g.walls_ver += 1   # (routes are worked out again)
	if o != 0:
		g.in_seat(Game.HOST, func(): g.sfx({"bridge": "bld_done", "tunnel": "mg_death", "forest": "mg_life"}[kind], p))   # (the spells' own sounds)
	if g.explored.has(p) or g.explored.has(q):
		var what: String = {"bridge": "a bridge", "tunnel": "an Underworld Passage", "forest": "a path through the trees"}[kind]
		g.toast("The %s %s %s between %s and %s." % [g.player_info(o).name if o != 0 else "land", "closed" if close else "built" if kind == "bridge" else "opened", what, g.prov_name(p), g.prov_name(q)], o != Game.HOST)


## An ask's answers that aren't empty: [[number, label]].
static func answers_of(e: Dictionary) -> Array:
	var out := []
	for i in ANSWERS.size():
		var l := str(e.get(ANSWERS[i], "")).strip_edges()
		if l != "":
			out.append([str(i + 1), l])
	return out


static func btn_color(id: String) -> String:
	for c in BTN_COLORS:
		if c[0] == id:
			return c[2]
	return ""


## Every choice scenario sc's triggers offer: [{what, title, answers}] (each name once).
static func asks_of(sc: Dictionary) -> Array:
	var out := []
	for T in sc.get("triggers", []):
		for e in T.get("effects", []):
			var w := str(e.get("what", ""))
			if str(e.get("kind", "")) == "ask" and w != "" and not out.any(func(x): return x.what == w):
				out.append({"what": w, "title": str(e.get("title", "")), "answers": answers_of(e)})
	return out


## Player 1 answers the choice called what (Game.scenario_choice: an order, so every copy of the game has it).
static func choose(g: Game, what: String, answer: String) -> void:
	var run: Dictionary = g.scn_run
	if run.is_empty():
		return
	for ev in run.get("asking", []):
		if ev.what == what and ev.answers.any(func(a): return a[0] == answer):
			run.asking = run.asking.filter(func(x): return x.what != what)
			if not run.has("choices"):
				run.choices = {}
			run.choices[what] = answer
			return


## Something the moment-causes watch for: by did it to on (mood: how a growl was taken).
static func happened(g: Game, kind: String, by: int, on: int, mood := "") -> void:
	var run: Dictionary = g.scn_run
	if run.is_empty():
		return
	if not run.has("events"):   # (a game saved before 0.47.6)
		run.events = []
	if not run.has("counts"):
		run.counts = {}
	var k := "%s:%d>%d" % [kind, by, on]
	run.counts[k] = int(run.counts.get(k, 0)) + 1
	run.events.append({"kind": kind, "by": by, "on": on, "mood": mood, "n": run.counts[k]})


static func orders_of(g: Game, o: int) -> Dictionary:
	return g.nations[o].get("orders", {}) if g.nations.has(o) else {}


## Whether nation o is dormant: no income, and it does nothing until a trigger wakes it.
static func asleep(g: Game, o: int) -> bool:
	return bool(orders_of(g, o).get("dormant", false))


## How nation a stands toward b: "always" (a friend: allies when asked), "neutral" (no ally, no enemy: its opinion stays
## 0), "enemy" (proclaims them its enemy, never allies), "never" (never allies) or "" (its own judgment; a player's always is).
static func stance(g: Game, a: int, b: int) -> String:
	var A: Dictionary = orders_of(g, a).get("ally", {})
	return str(A.get(b, A.get(0, "")))


## Whether nation a never attacks b, joins a war against it or names it an enemy, of its own accord.
static func peaceful(g: Game, a: int, b: int) -> bool:
	return stance(g, a, b) in ["always", "neutral"]


## Whether nation a refuses every alliance with b.
static func no_ally(g: Game, a: int, b: int) -> bool:
	return stance(g, a, b) in ["never", "neutral", "enemy"]


## The nation o is told to always hold as its enemy (0: none it has met; the one it proclaims now first).
static func told_enemy(g: Game, o: int) -> int:
	var L: Dictionary = orders_of(g, o).get("ally", {})
	var cur := g.enemy_of(o)
	if cur != 0 and L.get(cur, "") == "enemy":
		return cur
	for x in L:
		if x != 0 and L[x] == "enemy" and g.alive_nation(x) and g.has_met(o, x):
			return x
	return 0


## What nation o takes at 100 warscore: "land", "gold" or "" (its own judgment).
static func demand_of(g: Game, o: int) -> String:
	return str(orders_of(g, o).get("demand", ""))


## Why nation att's orders keep it from declaring war on def of its own accord ("" when they don't).
static func war_why(g: Game, att: int, def: int) -> String:
	var O := orders_of(g, att)
	if O.is_empty():
		return ""
	if O.get("dormant", false):
		return "It is dormant"
	if peaceful(g, att, def):
		return "They are friends" if stance(g, att, def) == "always" else "They stay neutral"
	var A: Dictionary = O.get("attack", {})
	return "Its orders forbid that war" if A.has(def) or A.has(0) else ""


## The terms nation o imposes at 100 warscore under its orders: money, or the whole treasury with Advanced Warfare.
static func money_terms(g: Game, o: int) -> Dictionary:
	return {"kind": "treasury"} if g.tech_of(o, "advwar") else {"kind": "gold"}


static func _give_order(g: Game, N: Dictionary, e: Dictionary) -> void:
	if not N.has("orders"):
		N.orders = {}
	var O: Dictionary = N.orders
	var type := str(e.get("type", ""))
	var other := nation(g, e.get("other", 0))
	match str(e.kind):
		"behavior":
			for B in g.scn.get("behaviors", []):
				if B.id == str(e.get("what", "")):
					apply_behavior(g, N, B)
		"state":
			O.dormant = type == "dormant"
		"plays_as":
			var R := Ai.rule_set(str(e.get("what", "")))
			if not R.is_empty():
				N.rules = R
				N.diff = R.base
		"attack":
			if not O.has("attack"):
				O.attack = {}
			O.attack.erase(other)
			N.warPlan = null
			if type != "normal" and type != "":
				O.attack[other] = {"type": type, "n": float(e.get("n", 0)), "third": nation(g, e.get("third", 0)), "since": g.t, "used": []}
		"demand":
			O.demand = "" if type == "normal" else type
		"stance":
			if not O.has("ally"):
				O.ally = {}
			O.ally.erase(other)
			if type in ["always", "never", "neutral", "enemy"]:
				O.ally[other] = type
			if type in ["neutral", "enemy"]:   # (an alliance they have ends)
				for x in ([other] if other != 0 else g.allies_of(N.id)):
					_pair_now(g, "unally", N.id, x)
			if type == "enemy" and other != 0:
				N.rival = other
				N.rivalSince = g.t
				Ai.keep_enemy(g, N)
			if type in ["always", "neutral"]:   # (a friend is no enemy or rival)
				var en := g.enemy_of(N.id)
				if en != 0 and (other == 0 or en == other):
					g.renounce_enemy(N.id)
				if N.get("rival") != null and (other == 0 or N.rival == other):
					N.rival = null
				N.warPlan = null
		"guard":
			var p := int(e.get("prov", -1))
			if p >= 0 and p < g.G.provs.size():
				O.guard = p
			else:
				O.erase("guard")
		"help":
			if not O.has("help"):
				O.help = {}
			if type == "off":
				O.help.erase(other)
			elif other != 0:
				O.help[other] = true


## An alliance made or ended, a war declared or ended, right now: the scenario's word goes over cost, border and truce.
static func _pair_now(g: Game, kind: String, a: int, b: int, alone := false) -> void:
	if a == 0 or b == 0 or a == b or not g.alive_nation(a) or not g.alive_nation(b):
		return
	var w = g.war_between(a, b)
	match kind:
		"ally":
			if g.allied(a, b):
				return
			if w != null:
				g.end_war(w)
			g.truces.erase(Game.pair_key(a, b))
			for xy in [[a, b], [b, a]]:
				if g.enemy_of(xy[0]) == xy[1]:
					g.renounce_enemy(xy[0])
			g.form_alliance(a, b, 0)
			for A in g.allies:
				if (A.a == a and A.b == b) or (A.a == b and A.b == a):
					A.scripted = true   # (it doesn't end over a low opinion)
		"unally":
			for A in g.allies.duplicate():
				if (A.a == a and A.b == b) or (A.a == b and A.b == a):
					g.end_alliance(A, "it was broken off")
		"declare_war":
			if w == null:
				_pair_now(g, "unally", a, b)
				g.truces.erase(Game.pair_key(a, b))
				var nw = g.declare_war(a, b, true, alone)
				if nw != null:
					nw.scripted = true
		"peace":
			if w != null:
				g.make_peace(w, w.a, {"kind": "white", "agreed": true})


## The computer nations' scripted attacks ("attack" orders), every step: no cost and no border needed, but never in a
## truce, against an ally or a friend, or while dormant.
static func _step_attacks(g: Game) -> void:
	for id in g.nations:
		var O: Dictionary = g.nations[id].get("orders", {})
		if not O.has("attack") or not g.nations[id].alive:
			continue
		for target in O.attack:
			var A: Dictionary = O.attack[target]
			if A.type == "never" or not g.alive_nation(target):
				continue
			if O.get("dormant", false) or g.at_war(id, target) or g.allied(id, target) or g.truce_left(id, target) > 0 or g.war_lock_left(id) > 0:
				A.since = g.t   # (the period starts when the last of these ends)
				continue
			if peaceful(g, id, target):
				continue
			var go := false
			match str(A.type):
				"period":
					go = g.t - float(A.since) >= A.n
				"power":
					go = g.nation_shown_power(id) >= A.n
				"target_war":
					for w in g.wars:
						if w.a == target and w.get("parent") == null and w.b != id and g.t - float(w.since) >= A.n and not A.used.has(w.id):
							A.used.append(w.id)
							go = true
				"with":
					var w = g.war_between(int(A.third), target)
					if w != null and g.t - float(w.since) >= A.n and not A.used.has(w.id):
						A.used.append(w.id)
						go = true
			if go:
				var nw = g.declare_war(id, target, true)
				if nw != null:
					nw.scripted = true   # (time to march: it doesn't end for want of fighting)
				A.since = g.t


# ---------------------------------------------------------------------------------------------------------------------
# 0.47.12: what a nation can lose in a war, and the mission's Dungeon: leaders taken prisoner (scn_run.jail)

## The most provinces nation o can lose in one peace, by its behavior ("lose", and "lose_more" for every war it has lost land
## in before); -1: no limit.
static func loss_cap(g: Game, o: int) -> int:
	if not g.nations.has(o):
		return -1
	var n := int(ai_say(g.nations[o], "lose", 0))
	return -1 if n <= 0 else n + int(ai_say(g.nations[o], "lose_more", 0)) * int(g.scn_run.get("losses", {}).get(str(o), 0))


## 0.47.17: whether nation o takes province p in a peace: not, by its behavior ("stay_off"), another race's home country (a
## Swampling's swamp) that it never held itself. (0.47.18: it does occupy it in the war, for the warscore.)
static func may_take(g: Game, o: int, p: int) -> bool:
	if not g.nations.has(o) or not bool(ai_say(g.nations[o], "stay_off", false)):
		return true
	var rc := g.race(o)
	var ter := str(g.G.provs[p].terrain)
	if ter == Races.HOME[rc] or not Races.HOME.values().has(ter) or g.nation_of(p) == o:
		return true
	if ter == Races.HOME["wood"] and g.race(g.nation_of(p)) != "wood":   # (a forest is nobody's in a war without Woodlings)
		return true
	return g.scn_run.get("held", {}).get(str(o), []).any(func(q): return int(q) == p)


static func note_held(g: Game, o: int, p: int) -> void:
	if not g.scn_run.has("held"):
		g.scn_run.held = {}
	var L: Array = g.scn_run.held.get(str(o), [])
	if not L.has(p):
		L.append(p)
	g.scn_run.held[str(o)] = L


static func lost_land(g: Game, o: int) -> void:
	if g.scn_run.is_empty():
		return
	if not g.scn_run.has("losses"):
		g.scn_run.losses = {}
	g.scn_run.losses[str(o)] = int(g.scn_run.losses.get(str(o), 0)) + 1


## Whether the wars nation o declares stay between the two (the other side's allies aren't drawn in).
static func solo(g: Game, o: int) -> bool:
	return g.nations.has(o) and bool(ai_say(g.nations[o], "solo", false))


## Whether scenario sc has a Dungeon for leaders: one placed, or anything about them in its triggers.
static func uses_dungeon(sc: Dictionary) -> bool:
	return (sc.preset.get("buildings", []).any(func(b): return b.type == Dungeons.DUNGEON)
		or sc.triggers.any(func(T): return (T.effects.any(func(e): return e.kind in ["imprison", "free"] or (e.kind == "spawn_building" and str(e.get("what", "")) == Dungeons.DUNGEON))
			or T.causes.any(func(c): return c.kind in ["jailed", "prisoners"]))))


static func is_jailed(g: Game, o: int) -> bool:
	return g.scn_run.get("jail", []).any(func(x): return int(x.o) == o)


## Nation o's leader goes to Player 1's Dungeon: its wars end, and it goes dormant with the land it has left.
static func imprison(g: Game, o: int) -> void:
	if not g.nations.has(o) or is_jailed(g, o):
		return
	_lock_up(g, o)
	if not g.nations[o].alive:   # (0.47.15: a leader who escaped, his nation long gone)
		return
	for w in g.wars_of(o):
		if g.wars.has(w):
			g.end_war(w)
	g.evict_armies()
	_give_order(g, g.nations[o], {"kind": "state", "type": "dormant"})
	g.compute_income()
	g.compute_fog()


## 0.47.15: nation o's leader is out of the Dungeon: his cell is empty. His nation stays as it is (asleep, or gone).
static func free_leader(g: Game, o: int) -> void:
	if not is_jailed(g, o):
		return
	var nm: String = str(g.scn_run.jail.filter(func(x): return int(x.o) == o)[0].name)
	g.scn_run.jail = g.scn_run.jail.filter(func(x): return int(x.o) != o)
	g.toast("%s has escaped from your Dungeon!" % nm, true)


## 0.47.15: a storm over every province of a terrain: what nation o has there is gone (what: "all", "land" or "units"): its
## outposts and forts with their buildings (the land is nobody's again; relics lie there in a chest), and its armies and workers,
## whoever's land they stand in. Its capital, and those in it, are spared.
static func storm(g: Game, o: int, terrain: String, what: String) -> void:
	if o == 0:
		return
	var cap := g.capital_of(o)
	var hit := range(g.G.provs.size()).filter(func(p): return p != cap and str(g.G.provs[p].terrain) == terrain and not g.G.provs[p].get("lake", false))
	var land := 0
	var men := 0
	if what != "land":
		for u in g.units.duplicate():
			if u.owner == o and hit.has(int(u.prov)):
				men += g.troop_count(u) if u.kind == "army" else 1
				Quests.unit_lost(g, u)
				if u.build != null:
					if g.seats.has(o):
						g.in_seat(o, func(): g.cancel_build(u))
					else:
						g.cancel_build(u)
				u._gone = true
				g.units = g.units.filter(func(v): return not is_same(v, u))
		men += g.sheltered.filter(func(v): return v.owner == o and hit.has(int(v.shelter))).size()
		g.sheltered = g.sheltered.filter(func(v): return v.owner != o or not hit.has(int(v.shelter)))
	if what != "units":
		for p in hit:
			if g.nation_of(p) == o:
				land += 1
				g.stop_training_at(p, o)
				g.transfer_prov(p, 0)   # (its sites, upgrades and shelter end as when it changes hands)
				Quests.extras_lost(g, p, g.extras_in(p))
				g.buildings.erase(p)
				g.extras.erase(p)
		if g.seats.has(o):
			g.in_seat(o, func(): g.clamp_stock())
	if o == Game.HOST:
		var lost := []
		if land > 0:
			lost.append("%d province%s" % [land, "" if land == 1 else "s"])
		if men > 0:
			lost.append("%d of your people" % men)
		if not lost.is_empty():
			g.toast("The storm took %s." % " and ".join(lost), true)
	g.compute_income()
	g.compute_fog()


static func _lock_up(g: Game, o: int) -> void:
	var run: Dictionary = g.scn_run
	if not run.has("jail"):
		run.jail = []
	var L = g.leader_of(o)
	run.jail.append({"o": o, "leader": str(L.id) if L != null else "", "name": str(L.name) if L != null else g.player_info(o).name})
	g.toast("%s is locked in your Dungeon." % run.jail.back().name)
	for x in run.get("captives", {}).keys():   # (the leaders this one had taken come along)
		if int(run.captives[x]) == o:
			run.captives.erase(x)
			_lock_up(g, int(x))


## Nation o was annexed by nation by: in a mission with a Dungeon its leader is Player 1's prisoner when Player 1 or an ally
## did it; anyone else keeps them, until that nation's own leader falls.
static func leader_fell(g: Game, o: int, by: int) -> void:
	if g.scn_run.is_empty() or not g.scn.get("dungeon", false) or is_jailed(g, o):
		return
	if by == 0 or by == Game.HOST or g.allied(by, Game.HOST):
		_lock_up(g, o)
		return
	if not g.scn_run.has("captives"):
		g.scn_run.captives = {}
	for x in g.scn_run.captives:
		if int(g.scn_run.captives[x]) == o:
			g.scn_run.captives[x] = by
	g.scn_run.captives[str(o)] = by


## Where nation N's armies are wanted by its orders: help first, then its rally point. {"help": {prov: [the
## invaders' armies there]}, "guard": prov or -1}. A helper joins the war against whoever invades the nation it helps.
static func army_calls(g: Game, N: Dictionary) -> Dictionary:
	var O: Dictionary = N.get("orders", {})
	var out := {"help": {}, "guard": -1}
	for h in O.get("help", {}):
		if not g.alive_nation(h) or g.at_war(N.id, h):
			continue
		for u in g.units.duplicate():
			if u.kind != "army" or u.owner == N.id or g.nation_of(u.prov) != h or u.get("retreating", false) or g.troop_count(u) == 0 or not g.at_war(u.owner, h):
				continue
			if not g.at_war(N.id, u.owner):
				if g.allied(N.id, u.owner) or g.truce_left(N.id, u.owner) > 0 or g.war_lock_left(N.id) > 0:
					continue
				g.help_war(N.id, h, u.owner)
			if not out.help.has(u.prov):
				out.help[u.prov] = []
			out.help[u.prov].append(u)
	var p := int(O.get("guard", -1))
	if p >= 0 and g.nation_of(p) == N.id and g.enemies_of(N.id).is_empty():
		out.guard = p   # (0.47.11: a rally point: only at peace, and only while the nation holds it)
	return out


## Where army a goes under those calls (-1: nowhere in particular): the nearest invaded province that all its nation's
## armies with the defenders there stand a chance in, else the rally point.
static func army_call(g: Game, N: Dictionary, a: Dictionary, C: Dictionary, all: float) -> int:
	if not C.help.is_empty():
		var hops: Array = g.hops_list(a.prov, g.all_nbr)
		var best := -1
		for p in C.help:
			var foes: float = g.raw_strength(C.help[p])
			var owner := g.nation_of(p)
			var ours: float = all + g.raw_strength(g.units.filter(func(u): return u.kind == "army" and u.owner == owner and u.prov == p))
			if ours >= foes * 0.5 and (best < 0 or hops[p] < hops[best] or (hops[p] == hops[best] and p < best)):
				best = p
		if best >= 0:
			return best
	return int(C.guard)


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
