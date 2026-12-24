extends RefCounted
## 0.43.0 combat overhaul (Daniel's design): soldier-by-soldier battles 12 wide, blocks, parries, ripostes,
## Charge!, Set Pikes, Ogre Crush!, downed soldiers and recovery, retreats, camps (allies, a third nation waits),
## garrisons, the new prices and strengths, healing, bosses.


func run() -> Array:
	var errs := []
	var keep := Game.QUESTS
	Game.QUESTS = false
	_stats(errs)
	_techs(errs)
	_blows(errs)
	_battle(errs)
	_retreat(errs)
	_camps(errs)
	_garrisons(errs)
	_bosses(errs)
	_fog(errs)
	_flanking(errs)
	Game.QUESTS = keep
	return errs


func _pr(seed: int) -> Game:
	var g := Game.new_practice("ember", "finn")
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	g.battle_rand = func(): return rng.randf() * 0.999999
	g.started = true
	g.paused = false
	return g


func _free_prov(g: Game) -> int:
	for n in g.all_nbr[g.capital]:
		if not g.buildings.has(n):
			return n
	return -1


## Run until the battle in province p is over (or `limit` seconds).
var clock := 1.0

## One step of game time (0.1 s).
func _step(g: Game) -> void:
	clock += 0.1
	g.update(clock)


func _fight(g: Game, p: int, limit := 300.0) -> float:
	var t0 := g.t
	var seen := false
	var i := 0
	while g.t - t0 < limit and i < 20000:
		i += 1
		_step(g)
		if g.battles.any(func(x): return x.prov == p):
			seen = true
		elif seen:
			break
	return g.t - t0


func _stats(errs: Array) -> void:
	var g := _pr(1)
	var rider: Dictionary = g.design_stats({"type": "cav", "weapon": "spear", "armor": "leather1", "shield": null, "horse": "riding", "race": "realm"})
	var ogre: Dictionary = g.design_stats({"type": "cav", "weapon": "club", "armor": "stag1", "shield": null, "horse": "riding", "race": "swamp"})
	var champ: Dictionary = g.design_stats({"type": "cav", "weapon": "champsword", "armor": "ornate1", "race": "wood"})
	var foot: Dictionary = g.design_stats({"type": "inf", "weapon": "shortsword", "armor": "leather1", "shield": "round", "race": "realm"})
	var axe: Dictionary = g.design_stats({"type": "inf", "weapon": "handaxe", "armor": "stag1", "race": "swamp"})
	if absf(float(rider.str) - 1.3) > 0.001 or absf(float(ogre.str) - 1.5) > 0.001 or absf(float(champ.str) - 1.0) > 0.001:
		errs.append("strength: Riders %s, Ogres %s, Champions %s (want 1.3, 1.5, 1.0)" % [rider.get("str"), ogre.get("str"), champ.get("str")])
	if int(rider.cost.gold) != 180 or int(ogre.cost.gold) != 200 or int(Game.CHAMP.cost.gold) != 350:
		errs.append("prices: Rider %s, Ogre %s, Champion base %s gold (want 180, 200, 350)" % [rider.cost.gold, ogre.cost.gold, Game.CHAMP.cost.gold])
	var fr: Dictionary = g.design_stats({"type": "cav", "weapon": "spear", "armor": "leather1", "shield": null, "horse": "friesian", "race": "realm"})
	var pc: Dictionary = g.design_stats({"type": "cav", "weapon": "spear", "armor": "leather1", "shield": null, "horse": "percheron", "race": "realm"})
	if int(fr.cost.gold) != 255 or int(pc.cost.gold) != 280:
		errs.append("horses: Friesian Rider %s gold, Percheron %s (want 180+75, 180+100)" % [fr.cost.gold, pc.cost.gold])
	if absf(float(GameData.c("OGRES").arabian.speed) - 1.4) > 0.001:
		errs.append("Swampfeet Ogres: speed %s, want 1.4" % GameData.c("OGRES").arabian.speed)
	if absf(Duel.crit_of(foot) - 0.1) > 0.001 or absf(Duel.crit_of(axe) - 0.15) > 0.001:
		errs.append("critical blows: sword %s, axe %s (want 10%%, 15%%)" % [Duel.crit_of(foot), Duel.crit_of(axe)])
	if foot.get("shield") != "round" or int(foot.tier) != 1 or not g.design_stats({"type": "inf", "weapon": "dirk", "armor": "spirit1", "race": "wood"}).get("riposte", false):
		errs.append("shield, tier or riposte missing from the stats")


func _techs(errs: Array) -> void:
	var T: Dictionary = GameData.c("TECH_BY_ID")
	for k in ["garrisons", "charge", "setpikes", "ogrecrush"]:
		if not T.has(k):
			errs.append("tech %s missing" % k)
			continue
	if T.has("garrisons") and (T.garrisons.tree != "gov" or int(T.garrisons.tier) != 2 or int(T.garrisons.cost) != 200):
		errs.append("Enhanced Garrisons: %s" % T.garrisons)
	if T.has("charge") and (T.charge.tree != "mil" or int(T.charge.tier) != 1 or T.charge.req != "stable" or T.charge.race != "realm"):
		errs.append("Charge!: %s" % T.charge)
	if T.has("ogrecrush") and (T.ogrecrush.req != "stable" or T.ogrecrush.race != "swamp"):
		errs.append("Ogre Crush!: %s" % T.ogrecrush)
	if T.has("setpikes") and (T.setpikes.req != null or T.setpikes.race != null or int(T.setpikes.cost) != 200):
		errs.append("Set Pikes: %s" % T.setpikes)


## A blow's rules, one at a time (the random draws pinned).
func _blows(errs: Array) -> void:
	var g := _pr(2)
	var b := {"prov": _free_prov(g), "defender": -5, "t0": 0.0}
	var ctx := {"R": 1, "now": 0.0, "ter": "desert", "bog": false, "cache": {}, "dmg": [0.0, 0.0], "shamOff": [false, false]}
	var mk := func(st: Dictionary, o: int) -> Dictionary: return {"s": {"u": 1, "k": "x", "hp": 1000.0, "mx": 1000.0, "stun": 0}, "a": null, "st": st, "o": o}
	var sword := {"atk": 10.0, "str": 1.0, "fam": "sword", "tier": 1, "red": 0.0}
	var shield := {"atk": 10.0, "fam": "blunt", "red": 0.5, "shield": "tower", "crit": 0.0}
	var draws := [0.99]
	g.battle_rand = func(): return draws.pop_front() if not draws.is_empty() else 0.99
	var A: Dictionary = mk.call(sword, 1)
	var T: Dictionary = mk.call(shield, 2)
	var d: float = Duel.hit(g, b, A, T, 1.0, "melee", 0, ctx)
	var want := 10.0 * Duel.BLOW_K * (1 - 0.5 * Duel.ARMOR_X)
	if absf(d - want) > 0.001:
		errs.append("a plain blow: %s, want %s (armor ×0.9)" % [d, want])
	draws.clear()
	draws.append_array([0.99, 0.29])   # no crit; Tower Shield vs a Tier I weapon: 30%
	if Duel.hit(g, b, A, T, 1.0, "melee", 0, ctx) != 0.0:
		errs.append("a Tower Shield didn't block at 29% (30% against Tier I)")
	draws.clear()
	draws.append_array([0.99, 0.24])   # ranged: 25% whatever the tier
	if Duel.hit(g, b, A, T, 1.0, "ranged", 0, ctx) != 0.0:
		errs.append("a shield didn't block a ranged blow at 24%")
	draws.clear()
	draws.append_array([0.99, 0.0])   # magic: never blocked
	if Duel.hit(g, b, A, T, 1.0, "magic", 0, ctx) == 0.0:
		errs.append("a shield blocked a Mage's blow")
	draws.clear()
	draws.append_array([0.05])   # a critical blow doubles (crit 10%)
	var cs := sword.duplicate()
	cs.erase("crit")
	var C: Dictionary = mk.call(cs, 1)
	var P: Dictionary = mk.call({"atk": 10.0, "fam": "blunt", "red": 0.0}, 2)
	var dc: float = Duel.hit(g, b, C, P, 1.0, "melee", 0, ctx)
	if absf(dc - 20.0 * Duel.BLOW_K) > 0.001:
		errs.append("a critical blow: %s, want %s" % [dc, 20.0 * Duel.BLOW_K])
	draws.clear()
	draws.append_array([0.99, 0.1])   # a sword parries 20%: half the blow
	var S: Dictionary = mk.call({"atk": 10.0, "fam": "sword", "red": 0.0}, 2)
	var dp: float = Duel.hit(g, b, C, S, 1.0, "melee", 0, ctx)
	if absf(dp - 5.0 * Duel.BLOW_K) > 0.001:
		errs.append("a parry: %s, want %s" % [dp, 5.0 * Duel.BLOW_K])
	draws.clear()
	draws.append_array([0.99])
	var dch: float = Duel.hit(g, b, C, P, Duel.CHARGE_X, "melee", 0, ctx)
	if absf(dch - 30.0 * Duel.BLOW_K) > 0.001:
		errs.append("Charge!: %s, want ×3" % dch)


func _battle(errs: Array) -> void:
	var g := _pr(3)
	var q := _free_prov(g)
	g.units = g.units.filter(func(u): return u.kind != "army")
	var A := g.new_army(q, {"d-sword": 12})
	var B := g.new_army(q, {"d-sword": 12})
	B.owner = Game.RAIDERS
	B.bandit = true
	var dur := _fight(g, q)
	var na := g.troop_count(A) if not A.get("_gone", false) else 0
	var nb := g.troop_count(B) if not B.get("_gone", false) else 0
	if (na > 0) == (nb > 0):
		errs.append("12 v 12: both or neither side standing (%d, %d)" % [na, nb])
	if dur < 15 or dur > 90:
		errs.append("12 v 12 lasted %.0f s (about 30 expected)" % dur)
	if A.has("sol") and not A.get("_gone", false):
		errs.append("an army kept its battle soldiers after the battle")
	# a big battle: only 12 a side fight at once; the rest wait
	var g2 := _pr(4)
	var q2 := _free_prov(g2)
	g2.units = g2.units.filter(func(u): return u.kind != "army")
	var A2 := g2.new_army(q2, {"d-sword": 30, "rng-realm": 6})
	var B2 := g2.new_army(q2, {"d-sword": 30})
	B2.owner = Game.RAIDERS
	B2.bandit = true
	var front := -1
	var back := -1
	for i in 400:
		_step(g2)
		var bt = A2.get("battle")
		if bt != null and bt.get("ln") is Dictionary and int(bt.get("rnd", 0)) >= 2:
			var L: Dictionary = bt.ln[str(Game.HOST)]
			front = L.f.size()
			back = L.b.size()
			break
	if front != Duel.WIDE or back != 6:
		errs.append("lines: front %d (want 12), back row %d (want the 6 crossbowmen)" % [front, back])


func _retreat(errs: Array) -> void:
	var g := _pr(5)
	var q := _free_prov(g)
	g.units = g.units.filter(func(u): return u.kind != "army")
	var A := g.new_army(q, {"d-sword": 20})
	var B := g.new_army(q, {"d-sword": 20})
	B.owner = Game.RAIDERS
	B.bandit = true
	var down := 0
	for i in 2000:
		_step(g)
		var bt = A.get("battle")
		if bt != null and g.retreat_lock_left(A) <= 0:
			var d = bt.get("down", {}).get(str(A.id))
			if d is Dictionary and not d.is_empty():
				for k in d:
					down += int(d[k])
				break
	var before := g.troop_count(A)
	if A.get("battle") == null:
		errs.append("retreat: the battle never got going")
		return
	g.retreat(A)
	if g.troop_count(A) != before:
		errs.append("retreat: %d standing, %d after (a retreat saves everyone standing)" % [before, g.troop_count(A)])
	if down <= 0:
		errs.append("retreat: nobody was downed to leave behind")


func _camps(errs: Array) -> void:
	var g := Game.new_world("camps43", "finn", ["moderate", "moderate", "moderate"], "center", {}, {})
	var ns: Array = g.nations.keys()
	var H: int = Game.HOST
	for o in ns:
		g.met[o] = true
	g.new_war(H, ns[0], null)
	g.allies.append({"a": H, "b": ns[1], "vs": ns[0], "since": g.t})
	g.new_war(ns[1], ns[0], null)
	var cs := Duel.camps(g, [H, ns[0], ns[1]])
	if not g.allied(H, ns[1]):
		errs.append("the test's alliance didn't take")
	elif not (cs[0].has(H) and cs[0].has(ns[1]) and cs[1].has(ns[0])):
		errs.append("allies don't share a side: %s" % [cs])
	# a third nation at war with both waits
	var g3 := Game.new_world("camps43b", "finn", ["moderate", "moderate", "moderate"], "center", {}, {})
	var n3: Array = g3.nations.keys()
	for o in n3:
		g3.met[o] = true
	g3.new_war(H, n3[0], null)
	g3.new_war(H, n3[1], null)
	g3.new_war(n3[0], n3[1], null)
	var c3 := Duel.camps(g3, [H, n3[0], n3[1]])
	if c3[0] != [H] or c3[1] != [n3[0]] or c3[2] != [n3[1]]:
		errs.append("three nations at war: %s (want [H], [first foe], waiting [the other])" % [c3])


func _garrisons(errs: Array) -> void:
	var g := _pr(6)
	var cap: int = g.capital
	g.gar_sync(cap)
	if int(g.buildings[cap].gar) != 2 or g.gar_max(cap) != 2:
		errs.append("a capital's garrison: %s of %d (want 2)" % [g.buildings[cap].get("gar"), g.gar_max(cap)])
	g.tech.gov.done.append("garrisons")
	g.gar_sync(cap)
	if int(g.buildings[cap].gar) != 6:
		errs.append("Enhanced Garrisons: the capital holds %s (want 6)" % g.buildings[cap].gar)
	g.buildings[cap].gar = 3
	for i in Game.GAR_EVERY - 1:
		g.gar_payday()
	if int(g.buildings[cap].gar) != 3:
		errs.append("a garrison refilled before 6 paydays")
	g.gar_payday()
	if int(g.buildings[cap].gar) != 4:
		errs.append("a garrison didn't gain a soldier after 6 paydays (%s)" % g.buildings[cap].gar)
	g.occ[cap] = Game.RAIDERS
	g.gar_sync(cap)
	if int(g.buildings[cap].gar) != 0:
		errs.append("occupation didn't empty the garrison")
	for i in Game.GAR_EVERY + 1:
		g.gar_payday()
	if int(g.buildings[cap].gar) != 0:
		errs.append("an occupied garrison refilled")
	g.occ.erase(cap)
	var st := g.garrison_stats(Game.HOST)
	if st.get("hp") == null or float(st.atk) <= 0:
		errs.append("garrison soldiers have no stats")
	# a garrison fights in its province's battles, in front
	var g2 := _pr(7)
	var c2: int = g2.capital
	g2.units = g2.units.filter(func(u): return u.kind != "army")
	var A := g2.new_army(c2, {"d-sword": 3})
	var B := g2.new_army(c2, {"d-sword": 6})
	B.owner = Game.RAIDERS
	B.bandit = true
	var seen := false
	for i in 300:
		_step(g2)
		var bt = A.get("battle")
		if bt != null and int(bt.get("rnd", 0)) >= 1:
			var L: Dictionary = bt.ln.get(str(Game.HOST), {})
			seen = bt.get("gar") is Dictionary and not (L.get("f", []) as Array).is_empty()
			break
	if not seen:
		errs.append("the capital's garrison didn't join the battle there")


func _bosses(errs: Array) -> void:
	var D: Dictionary = _pr(9).DSTATS
	if int(D["b-bluedragon"].hp) != 3500 or int(D["b-golddragon"].hp) != 4000:
		errs.append("dragon health: Blue %s, Gold %s (want 3500, 4000)" % [D["b-bluedragon"].hp, D["b-golddragon"].hp])


## 0.43.3: where an army may go into unexplored land.
func _fog(errs: Array) -> void:
	var g := _pr(11)
	var mine := -1
	var far := -1
	for p in g.G.provs.size():
		if g.nation_of(p) != 0:
			continue
		var by_me: bool = g.all_nbr[p].any(func(n): return g.nation_of(n) == Game.HOST)
		if by_me and mine < 0:
			mine = p
		elif not by_me and far < 0 and not g.all_nbr[p].any(func(n): return g.nation_of(n) != 0):
			far = p
	if mine >= 0 and not g.army_may_explore(mine):
		errs.append("fog: an army may not enter unclaimed land next to its own")
	if far >= 0 and g.army_may_explore(far):
		errs.append("fog: an army may enter unclaimed land far from its nation and its foes")


## 0.43.5: Flanking (2 places to either side) and Enhanced Flanking (3).
func _flanking(errs: Array) -> void:
	var g := _pr(12)
	var T: Dictionary = GameData.c("TECH_BY_ID")
	if not T.has("flanking") or int(T.flanking.cost) != 100 or int(T.flanking.tier) != 1 or not T.has("flanking2") or T.flanking2.req != "flanking" or int(T.flanking2.cost) != 150 or int(T.flanking2.tier) != 2:
		errs.append("Flanking techs: %s / %s" % [T.get("flanking"), T.get("flanking2")])
	var mk := func(): return {"s": {"u": 1, "k": "x", "hp": 10.0, "mx": 10.0, "stun": 0}, "a": null, "st": {}, "o": 2}
	var F := {"front": [mk.call()], "boss": null}   # one enemy, alone in the middle of its line (column 5.5)
	if Duel.across(g, 3.5, F, 1) != null or Duel.across(g, 3.5, F, 2) == null or Duel.across(g, 2.5, F, 2) != null or Duel.across(g, 2.5, F, 3) == null:
		errs.append("flanking reach: 2 columns away needs Flanking, 3 Enhanced Flanking")
	if Duel.reach_of(g, Game.HOST) != 1:
		errs.append("reach without Flanking: %d" % Duel.reach_of(g, Game.HOST))
	g.tech.mil.done.append("flanking")
	var r2 := Duel.reach_of(g, Game.HOST)
	g.tech.mil.done.append("flanking2")
	if r2 != 2 or Duel.reach_of(g, Game.HOST) != 3:
		errs.append("reach: Flanking %d, Enhanced %d (want 2, 3)" % [r2, Duel.reach_of(g, Game.HOST)])
