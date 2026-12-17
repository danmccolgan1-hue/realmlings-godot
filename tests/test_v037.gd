extends RefCounted
## 0.37.0: Crushing Blows (an army switch, not a design's grip), Woodlings starting with Ornate I, the Marketplace on
## offer from the start, no ally limit with human players, the Magical Barriers against teleporting, Interdimensional
## Trading keeping its name, and the barter's province rules.


func run() -> Array:
	var errs := []
	var keep := Game.QUESTS
	Game.QUESTS = false
	# --- a Woodling game led by Paladomis
	var g := Game.new_world("crush37", "paladomis", ["moderate", "moderate", "moderate"], "coast", {}, {})
	var H: int = Game.HOST
	if not g.has_tech("a-ornate1") or g.has_tech("a-ornate2"):
		errs.append("Woodlings: Ornate I %s, Ornate II %s at the start" % [g.has_tech("a-ornate1"), g.has_tech("a-ornate2")])
	var arms: Array = g.units.filter(func(v): return v.kind == "army" and v.owner == H)
	if arms.is_empty() or not arms[0].get("crush", false):
		errs.append("Paladomis: the start army doesn't use Crushing Blows")
	else:
		var a: Dictionary = arms[0]
		var k: String = a.troops.keys()[0]
		var st := g.stats_of(k, H)
		if st.get("two", false):
			errs.append("Paladomis: the start design still carries the old grip")
		if not g.crushing(a, st):
			errs.append("Paladomis: his Protectors don't land Crushing Blows")
		g.do("set_crush", [[a], false])   # (0.39.0: through the order door, as the button does)
		if a.get("crush", false) or g.crushing(a, st):
			errs.append("Crushing Blows didn't switch off")
		g.do("set_crush", [[a], true])
		if not a.get("crush", false):
			errs.append("Crushing Blows didn't switch on")
		var champ := {"race": "wood", "champ": true, "cav": true}
		var b := {"kind": "army", "owner": H, "crush": true, "troops": {}}
		g.tech.mil.done.erase("twohand")
		if g.crushing(b, st) or not g.crushing(b, champ):
			errs.append("without the research: Protectors %s, Champions %s (want false, true)" % [g.crushing(b, st), g.crushing(b, champ)])
		if g.crushing({"kind": "army", "owner": H, "troops": {}}, champ):
			errs.append("Champions crush with the switch off")
		var ranged := {"race": "wood", "ranged": true}
		if g.crushing(b, ranged):
			errs.append("ranged soldiers land Crushing Blows")
	if str(g.TECH_BY_ID.twohand.name) != "Crushing Blows":
		errs.append("the tech's name: %s" % g.TECH_BY_ID.twohand.name)
	# a Realmling army can't switch to it
	var g2 := Game.new_world("crush37b", "havva", ["moderate", "moderate", "moderate"], "coast", {}, {})
	var ra: Array = g2.units.filter(func(v): return v.kind == "army" and v.owner == H)
	if not ra.is_empty():
		g2.set_crush([ra[0]], true)
		if ra[0].get("crush", false):
			errs.append("a Realmling army switched to Crushing Blows")
	# --- the Marketplace on offer until researched
	for i in 6:
		g2.draw_options("gov")
		if not g2.tech.gov.opts.has("market"):
			errs.append("draw %d: no Marketplace on offer (%s)" % [i, g2.tech.gov.opts])
			break
	# --- Interdimensional Trading keeps its name
	if g2.spell_name("trading") != str(g2.TECH_BY_ID.trading.name) or g2.spell_icon_tech("trading") != "trading":
		errs.append("Interdimensional Trading: %s / %s" % [g2.spell_name("trading"), g2.spell_icon_tech("trading")])
	# --- allies: a computer nation with an ally can still ally with you
	var ids: Array = g2.ai_ids()
	var A: int = ids[0]
	var B: int = ids[1]
	g2.met[A] = true
	g2.met[B] = true
	g2.form_alliance(A, B, 0)
	if g2.ally_why(H, A) == "They already have an ally":
		errs.append("a computer's ally still blocks an alliance with you")
	g2.form_alliance(H, A, 0)
	if g2.ally_why(H, B) == "They already have an ally":
		errs.append("your ally blocks a second one")
	if g2.ally_why(A, ids[2]) != "They already have an ally" and g2.ally_why(A, ids[2]) == "":
		errs.append("between computers: a second ally was allowed")
	# --- the Magical Barriers
	var cap := g2.capital_of(B)
	if cap >= 0:
		if g2.barrier_why(cap, H) != "":
			errs.append("a barrier without the research: %s" % g2.barrier_why(cap, H))
		g2.nations[B].tech.gov.done.append("magicforts")
		if g2.barrier_why(cap, H) == "":
			errs.append("Magical Fort Barriers: no barrier on the capital")
		g2.occ[cap] = H
		if g2.barrier_why(cap, H) != "":
			errs.append("an occupied province keeps its barrier")
		g2.occ.erase(cap)
		if g2.barrier_why(cap, B) != "":
			errs.append("a nation is barred from its own fort")
		# barter: a capital can't be bartered
		if g2.barter_prov_why(cap, B, H) == "":
			errs.append("a capital could be bartered")
	if not g2.TECH_BY_ID.has("magicforts") or not g2.TECH_BY_ID.has("magictowers") or int(g2.TECH_BY_ID.magicforts.cost) != 400:
		errs.append("the barrier techs are missing")
	var x := Quests.trade_clean({"gv": 5})
	if int(x.gv) != 5 or int(x.wv) != -1 or not Quests.trade_any(x):
		errs.append("trade_clean / trade_any with a province: %s" % [x])
	# 0.37.1: the builder's word by race
	for pair in [[g, "Architect"], [g2, "Mason"]]:
		if pair[0].mason_word() != pair[1]:
			errs.append("mason_word: %s, want %s" % [pair[0].mason_word(), pair[1]])
	var g3 := Game.new_world("mw37", "aarg", ["moderate"], "coast", {}, {})
	if g3.mason_word() != "Wright":
		errs.append("mason_word (Swamplings): %s" % g3.mason_word())
	# 0.38.3: Farms for the leaders whose start went hungry; starting buildings cost no upkeep
	for pair in [["paladomis", 2], ["cormac", 2], ["marl", 1], ["zariel", 1], ["alathandrious", 1]]:
		var gl := Game.new_world("farm38", pair[0], ["moderate"], "coast", {}, {})
		var farms: int = gl.extras_in(gl.capital).filter(func(e): return e.type == "farm").size()
		if farms != pair[1] or gl.income.food <= 0:
			errs.append("%s: %d farms, food %+d a payday (want %d farms and more than 0)" % [pair[0], farms, gl.income.food, pair[1]])
		if gl.extras_in(gl.capital).any(func(e): return not e.has("freeFor")):
			errs.append("%s: a starting building still costs upkeep" % pair[0])
	Game.QUESTS = keep
	return errs
