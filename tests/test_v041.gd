extends RefCounted
## 0.41.0 (Daniel's UI list of 2026-12-17): command cards (the Army Manager and Tear down on a Barracks, a Forge's
## upgrade on R, a Thug Den's places on the second row, a caster's mana key and spells' mana costs), the Quest Log's
## list and page.


func run() -> Array:
	var errs := []
	var g := Game.new_practice("ember", "havva")
	var hud := Hud.new()
	hud.game = g
	# --- a Barracks: Army Manager on cell 11, Tear down on cell 15
	g.extras[g.capital] = g.extras_in(g.capital) + [{"type": "barracks", "slot": 4, "born": 0}]
	hud.prov = g.capital
	hud.part = "barracks@4"
	var c := hud.part_commands()
	if c[11] == null or c[11].id != "armymgr" or c[15] == null or c[15].id != "destroy":
		errs.append("Barracks card: cell 11 %s, cell 15 %s" % [c[11].get("id") if c[11] else null, c[15].get("id") if c[15] else null])
	# --- 0.41.2: pages of designs (Previous on I, Next on O), the unit in training on U with "+N" waiting
	for i in 12:
		g.add_design({"name": "Guard %d" % i, "type": "inf", "weapon": "sword", "armor": "chain1", "race": g.race()})
	g.stock = {"gold": 9000, "wood": 9000, "food": 9000}
	for i in 3:
		g.train("barracks", g.capital, g.trainable("barracks", g.capital)[0])
	c = hud.part_commands()
	if c[13] == null or c[13].id != "tpage:-1" or c[13].why == null or c[14] == null or c[14].id != "tpage:1" or c[14].why != null:
		errs.append("Barracks pages: Previous/Next not on I/O as expected")
	if c[12] == null or int(c[12].get("plus", 0)) != 2:
		errs.append("Barracks queue: want the unit in training with +2, got %s" % [c[12].get("plus") if c[12] else null])
	var first: String = c[1].id
	hud.train_page["barracks:%d" % g.capital] = 1
	c = hud.part_commands()
	if c[1] == null or c[1].id == first or c[13].why != null:
		errs.append("Barracks pages: the second page doesn't show other designs")
	# --- a Forge: its upgrade on R (cell 3)
	g.extras[g.capital] = g.extras_in(g.capital) + [{"type": "forge", "slot": 5, "born": 0}]
	hud.part = "forge@5"
	c = hud.part_commands()
	if c[0] != null or c[3] == null:
		errs.append("Forge card: the upgrade isn't on R (cell 0 %s, cell 3 %s)" % [c[0] != null, c[3] != null])
	# --- a caster: the mana key, and every spell with its mana cost
	var cast = null
	for v in g.units:
		if v.owner == Game.LOCAL and g.is_caster(v):
			cast = v
	if cast != null:
		cast.mana = 40.0
		hud.selection = [cast]
		hud.army_spells = true
		c = hud.commands_of(cast)
		var key := c.filter(func(x): return x != null and str(x.get("label", "")).begins_with("Mana\n"))
		if key.is_empty() or not str(key[0].label).contains("40/"):
			errs.append("no mana key on the caster's card")
		for x in c:
			if x != null and (str(x.id).begins_with("spell") or str(x.id).begins_with("qspell")) and x.get("mana") == null:
				errs.append("%s has no mana cost in its corner" % x.id)
		var shock = c[7]
		if shock == null or str(shock.get("mana")) != str(int(g.mc(Game.SPELL2_MANA.shock))):
			errs.append("Shockwave's mana cost: %s" % [shock.get("mana") if shock else null])
	hud.free()
	# --- the Quest Log: a row per quest; clicking one opens its page
	var ql := QuestLogWindow.new()
	g.quest_log["callum"] = {"state": "active", "t0": 1.0}
	ql.setup(g, null)
	ql.sel = "callum"
	ql.show()
	ql._refresh()
	if not ql.det.panel.visible or not str(ql.det.title.text).contains("Callum"):
		errs.append("Quest Log: the open quest's page isn't shown (%s)" % ql.det.title.text)
	ql.free()
	return errs
