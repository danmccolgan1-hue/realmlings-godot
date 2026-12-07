extends RefCounted
## 0.27.0: computer rule sets (data/ai_rules.json; Ai.rule_set): a scenario computer plays by the set it was given.
## Its difficulty values (base, diff), who it may declare war on (war, war_after), its rival (rival), how many soldiers
## it keeps (army); a save keeps the set; the scenario check refuses a set that isn't there; the editor's list leaves
## the tests' own sets (ids starting with _) out.


func run() -> Array:
	var errs := []
	var keep := Game.QUESTS
	Game.QUESTS = false
	var all: Dictionary = GameData.c("AI_RULES")
	all["_calm"] = {"name": "Calm", "base": "difficult", "war": "never", "diff": {"maxProvs": 3, "think": 2.5}}
	all["_hunter"] = {"name": "Hunter", "base": "moderate", "war": "player", "war_after": 100, "rival": "player", "army": 2.0}
	for id in ["easy", "moderate", "difficult"]:
		var R := Ai.rule_set(id)
		if R.base != id or R.D != GameData.c("AI_DIFF")[id]:
			errs.append("plain set %s: %s" % [id, R])
	if Ai.rule_sets().any(func(x): return str(x[0]).begins_with("_")) or Ai.rule_sets().size() < 3:
		errs.append("the editor's list: %s" % [Ai.rule_sets()])

	var sc := Scenario.make("rules", "harbor7", 60)
	var land: Array = range(sc.map.provinces.size())
	sc.player.start = land[0]
	sc.computers = [{"race": "swamp", "start": land[20], "leader": "", "ai": "_calm", "nation": {}},
		{"race": "wood", "start": land[40], "leader": "", "ai": "_hunter", "nation": {}}]
	var bad: Dictionary = sc.duplicate(true)
	bad.computers[0].ai = "nobody"
	if not Scenario.check(bad).any(func(e): return e.contains("nobody")):
		errs.append("check: an unknown rule set isn't a problem")
	if not Scenario.check(sc).is_empty():
		errs.append("check: %s" % [Scenario.check(sc)])
	var g := Scenario.start(sc)
	var calm: int = g.scn.slots[2]
	var hunter: int = g.scn.slots[3]
	var C: Dictionary = g.nations[calm]
	var H: Dictionary = g.nations[hunter]
	if C.get("rules", {}).get("id") != "_calm" or C.diff != "difficult" or H.diff != "moderate":
		errs.append("nations: rules %s, difficulties %s %s" % [C.get("rules", {}).get("id"), C.diff, H.diff])
	if Ai.D(C).maxProvs != 3 or Ai.D(C).think != 2.5 or Ai.D(C).wf != GameData.c("AI_DIFF").difficult.wf or Ai.D(H) != GameData.c("AI_DIFF").moderate:
		errs.append("difficulty values: %s / %s" % [Ai.D(C), Ai.D(H)])
	# who may declare war on whom
	if not g.declare_why(calm, Game.HOST).contains("Its orders") or not g.declare_why(calm, hunter).contains("Its orders"):
		errs.append("war: the calm one may declare war (%s / %s)" % [g.declare_why(calm, Game.HOST), g.declare_why(calm, hunter)])
	if not g.declare_why(hunter, calm).contains("Its orders"):
		errs.append("war: the hunter may declare war on a computer (%s)" % g.declare_why(hunter, calm))
	if not Ai.war_why(g, H, Game.HOST).contains("until"):
		errs.append("war: the hunter may declare war on the player before 100 s (%s)" % Ai.war_why(g, H, Game.HOST))
	var t0: float = g.t
	g.t = 150.0
	if Ai.war_why(g, H, Game.HOST) != "":
		errs.append("war: the hunter may not declare war on the player after 100 s (%s)" % Ai.war_why(g, H, Game.HOST))
	if g.declare_why(Game.HOST, calm).contains("Its orders"):
		errs.append("war: the player's own wars are held by a computer's orders (%s)" % g.declare_why(Game.HOST, calm))
	g.t = t0
	# its rival, and the soldiers it keeps
	H.v104at = 0.0
	Ai.v104_think(g, H)
	if H.get("rival") != Game.HOST:
		errs.append("rival: %s, not the player" % H.get("rival"))
	var with_rules: int = Ai.plan(g, H).army
	H.rules.army = 1.0
	var without: int = Ai.plan(g, H).army
	H.rules.army = 2.0
	if with_rules != without * 2:
		errs.append("army: %d with the set, %d without" % [with_rules, without])
	# a save keeps the sets; it plays on
	g.paused = false
	for i in 200:
		g.step_fixed()
	var h := Game.load_text(g.save_text())
	if h.nations[calm].get("rules", {}).get("id") != "_calm" or Ai.D(h.nations[calm]).maxProvs != 3 or h.checksum() != g.checksum():
		errs.append("save: the rule set didn't come back")
	all.erase("_calm")
	all.erase("_hunter")
	Game.QUESTS = keep
	return errs
