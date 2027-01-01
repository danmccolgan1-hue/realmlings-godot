class_name Duel
extends RefCounted
## 0.43.0 combat overhaul (Daniel's design, claude/combat-overhaul-sims-0430.md): battles fought soldier by soldier.
## Each side stands in a line 12 wide, centred; every soldier in it strikes the enemy across from him, else one on a
## diagonal. Archers, crossbowmen, slingers and Mages stand in a back row (12 wide) and shoot a random enemy in the
## front line; melee soldiers in the back deal nothing; everyone else waits in reserve and steps into the line when
## a gap opens (when no one is left to step in, the line closes up). Allies share one line; a third nation at war
## with both waits for the battle to end and then fights the victor.
## Blows: attack × Strength, critical blows (10%, axes 15%) land twice as hard, armor stops 90% of what it used to;
## swords parry (20%: half the blow), shields block by the attacker's weapon tier, thrusting swords with Crushing
## Blows riposte. Army switches: Charge! (Riders, ×3 on the first round and every 10th), Set Pikes (spears counter a
## charge ×3), Ogre Crush! (every 5th round an Ogre hits three, 75% each). Bosses fight by their own patterns.
## Fallen soldiers are downed: after a victory about half get up again; a wiped army loses them, a retreat leaves
## them behind. Forts and capitals have garrisons that file into the line first.
## Battle state (all plain data, saved with the game): a.sol (each soldier {u, k, hp, mx, stun}), b.ln (each camp's
## lines, soldiers by id), b.down (downed soldiers by army id), b.gar (a garrison fighting here), b.rnd (round).

static var ON := true   # (tests of the web game's old battles switch it off)
const WIDE := 12
static var BLOW_K := 0.16
const ARMOR_X := 0.9
const CRIT := 0.1
const CRIT_AXE := 0.15
const PARRY := 0.2
const BLOCK := {"round": [0.10, 0.05, 0.03, 0.01], "kite": [0.20, 0.10, 0.05, 0.03], "tower": [0.30, 0.20, 0.10, 0.05], "sham": [0.35, 0.25, 0.15, 0.10]}
const BLOCK_RNG := 0.25
const BLOCK_BOSS := 0.01
const RIPOSTE := 0.05
const RIPOSTE_X := 2.5
const CHARGE_X := 3.0
const CHARGE_EVERY := 10
const PIKE_X := 3.0
const OCRUSH_X := 0.75
const OCRUSH_EVERY := 5
const RNG_FRONT_X := 0.5
const RECOVER := 0.5
const STRENGTH := {"rider": 1.3, "ogre": 1.5, "champ": 1.0}
const BLEED_P := 0.2
const BREATH := {"reddragon": 75.0, "bluedragon": 100.0, "golddragon": 150.0}


## 0.43.0's data changes, undone for the old rules (the web game's traces): Blue and Gold Dragon health.
const BOSS_HP_NEW := {"b-bluedragon": 3500, "b-golddragon": 4000}

static func use_rules(new_rules: bool) -> void:
	ON = new_rules


## A new game's stats under the new rules (Game.init).
static func adjust_stats(D: Dictionary) -> void:
	if not ON:
		return
	for k in BOSS_HP_NEW:
		if D.has(k):
			D[k] = D[k].duplicate()
			D[k].hp = BOSS_HP_NEW[k]


## A soldier's chance of a critical blow: 10% (axes 15%), plus a leader's bonus (Marl). The stats keep the web
## game's numbers (axes 10%, others none) for the old rules.
static func crit_of(st: Dictionary) -> float:
	var axe: bool = st.get("fam") == "axe"
	var extra: float = float(st.get("crit", 0.0)) - (0.1 if axe else 0.0)
	return (CRIT_AXE if axe else CRIT) + maxf(0.0, extra)


# --- who fights whom ---------------------------------------------------------------------------------------------

## The owners in battle b (its armies, and a garrison still standing), lowest id first.
static func owners_in(g: Game, b: Dictionary) -> Array:
	var os := []
	for a in g.units:
		if a.kind == "army" and is_same(a.get("battle"), b) and not a.get("retreating", false) and g.troop_count(a) > 0 and not os.has(int(a.owner)):
			os.append(int(a.owner))
	var gr = b.get("gar")
	if gr is Dictionary and not (gr.sol as Array).is_empty() and not os.has(int(gr.owner)):
		os.append(int(gr.owner))
	os.sort()
	return os


## The two camps fighting now, [[owners], [owners]], and those who wait: [camp0, camp1, waiting]. Camp 0: the lowest
## owner and everyone not hostile to it; camp 1: the first owner hostile to it and its friends.
static func camps(g: Game, owners: Array) -> Array:
	if owners.is_empty():
		return [[], [], []]
	var o0: int = owners[0]
	var c0 := []
	for o in owners:
		if o == o0 or not g.hostile(o, o0):
			c0.append(o)
	var foe := -1
	for o in owners:
		if not c0.has(o) and c0.any(func(x): return g.hostile(x, o)):
			foe = o
			break
	var c1 := []
	var wait := []
	for o in owners:
		if c0.has(o):
			continue
		if foe >= 0 and (o == foe or not g.hostile(o, foe)):
			c1.append(o)
		else:
			wait.append(o)
	return [c0, c1, wait]


# --- soldiers ----------------------------------------------------------------------------------------------------

static func _uid(b: Dictionary) -> int:
	b.uid = int(b.get("uid", 0)) + 1
	return int(b.uid)


## The soldiers of army a, made from its troops when it enters (its wounds spread over them) and kept in step with
## its troops (a soldier added or taken away outside the battle: a Mage joining, a retrofit).
static func sync(g: Game, b: Dictionary, a: Dictionary) -> Array:
	var key := "%d:%s" % [int(b.prov), str(b.t0)]
	if a.get("sol") is Array and a.get("solFor") != key:   # (left over from a battle it left some other way)
		leave(a)
	a.solFor = key
	if not (a.get("sol") is Array):
		a.sol = []
		var n := g.troop_count(a)
		var w: float = a.get("wounds", 0.0)
		var ks: Array = a.troops.keys()
		ks.sort()
		for k in ks:
			for i in int(a.troops[k]):
				var mx := soldier_hp(g, k, int(a.owner))
				var hp := maxf(1.0, mx - w / maxf(1, n))
				a.sol.append({"u": _uid(b), "k": k, "hp": hp, "mx": mx, "stun": 0})
		a.wounds = 0.0
	var have := {}
	for s in a.sol:
		have[s.k] = have.get(s.k, 0) + 1
	for k in a.troops:
		for i in maxi(0, int(a.troops[k]) - int(have.get(k, 0))):
			var mx := soldier_hp(g, k, int(a.owner))
			a.sol.append({"u": _uid(b), "k": k, "hp": mx, "mx": mx, "stun": 0})
	for k in have:
		var extra: int = int(have[k]) - int(a.troops.get(k, 0))
		while extra > 0:
			for i in range(a.sol.size() - 1, -1, -1):
				if a.sol[i].k == k:
					a.sol.remove_at(i)
					break
			extra -= 1
	return a.sol


static func soldier_hp(g: Game, k: String, o: int) -> float:
	return float(g.stats_of(k, o).hp)


## Army a leaves its battle: its soldiers' wounds go back into the army's wounds.
static func leave(a: Dictionary) -> void:
	if not (a.get("sol") is Array):
		return
	var w := 0.0
	for s in a.sol:
		w += maxf(0.0, float(s.mx) - float(s.hp))
	a.wounds = w
	a.erase("sol")
	a.erase("solFor")


# --- garrisons ---------------------------------------------------------------------------------------------------

## The garrison of the fort or capital in province p joins battle b on its owner's side (once).
static func garrison_in(g: Game, b: Dictionary) -> void:
	if b.has("gar") or not g.buildings.has(b.prov):
		return
	var B: Dictionary = g.buildings[b.prov]
	g.gar_sync(b.prov)
	var n: int = int(B.get("gar", 0))
	if n <= 0 or g.occ.has(b.prov) or not g.is_nation(int(B.owner)):
		return
	var X := int(B.owner)
	var os := owners_in(g, b)
	if not os.has(X) and not os.any(func(o): return g.is_nation(int(o)) and g.at_war(int(o), X)):
		return   # (a battle between others: the garrison stays inside)
	var gr := {"owner": int(B.owner), "prov": int(b.prov), "sol": []}
	var mx := float(g.garrison_stats(int(B.owner)).hp)
	for i in n:
		gr.sol.append({"u": _uid(b), "k": "gar", "hp": mx, "mx": mx, "stun": 0})
	b.gar = gr


static func stats(g: Game, k: String, o: int, cache: Dictionary) -> Dictionary:
	var key := "%d|%s" % [o, k]
	if cache.has(key):
		return cache[key]
	var st: Dictionary = g.garrison_stats(o) if k == "gar" else g.stats_of(k, o)
	cache[key] = st
	return st


# --- a round -----------------------------------------------------------------------------------------------------

## Battle b fights (every ROUND seconds). Called from Game.fight_battles.
static func step(g: Game, b: Dictionary, now: float) -> void:
	garrison_in(g, b)
	var owners := owners_in(g, b)
	var cs := camps(g, owners)
	var c0: Array = cs[0]
	var c1: Array = cs[1]
	var sides := {}
	for a in g.units:
		if a.kind == "army" and is_same(a.get("battle"), b) and not a.get("retreating", false) and g.troop_count(a) > 0:
			if not sides.has(a.owner):
				sides[a.owner] = []
			sides[a.owner].append(a)
	b.campOf = {}
	for o in c0:
		b.campOf[str(o)] = 0
	for o in c1:
		b.campOf[str(o)] = 1
	for o in cs[2]:
		b.campOf[str(o)] = 2
	g.place_sides(b, sides)
	b.order = c0 + c1
	if c1.is_empty():
		var foes: Array = b.get("foes", [])
		var peace := false
		for pr in foes:
			if c0.has(int(pr[0])) and c0.has(int(pr[1])):
				peace = true
		if peace:
			b.peace = true
			end(g, b, -1, sides)
		else:
			end(g, b, (g.ME if c0.has(g.ME) else c0[0]) if not c0.is_empty() else -1, sides)
		return
	if not b.has("foes"):
		b.foes = []
	for x in c0:
		for y in c1:
			if g.hostile(x, y) and not (b.foes as Array).has([x, y]):
				b.foes.append([x, y])
	if not b.has("ln"):   # (0.43.2: the lines form at once, so the battle never shows the old melee)
		var cache0 := {}
		for cc in [c0, c1]:
			_form(g, b, _camp(g, b, cc, sides, cache0))
	if now < b.next:
		return
	b.next = now + g.ROUND
	b.rnd = int(b.get("rnd", 0)) + 1
	var R: int = b.rnd
	var cache := {}
	var C := [_camp(g, b, c0, sides, cache), _camp(g, b, c1, sides, cache)]
	for i in 2:
		_form(g, b, C[i])
	for i in 2:
		_ai_switches(g, C[i], C[1 - i], cache)
	var ctx := {"R": R, "now": now, "ter": str(g.world.provinces[b.prov].terrain), "bog": g.variant_of(b.prov) == "bog", "cache": cache, "dmg": [0.0, 0.0], "shamOff": [false, false]}
	for i in 2:
		var arms: Array = C[i].armies
		if g.quests_on and Quests.sham_blocks(g, b, arms):
			ctx.shamOff[i] = true
		for a in arms:   # a round's army-wide effects: Fiery Weapons, Crushing Blows' rhythm
			a._fire = 1.0
			if a.get("fiery", 0.0) and not C[1 - i].inferno and g.battle_rand.call() < a.fiery:
				a._fire = 2.0
				a.fieryHit = g.t
				a.fieryHits = a.get("fieryHits", 0) + 1
			a._two = g.two_mul(a)
	_bleeds(g, b, C, ctx)
	for i in 2:
		_attacks(g, b, C[i], C[1 - i], i, ctx)
	for i in 2:
		if ctx.dmg[1 - i] > 0:
			g.fx.append({"kind": "num", "prov": b.prov, "owner": C[1 - i].owners[0], "n": roundi(ctx.dmg[1 - i]), "t0": now})
	for o in owners:
		b.hits[o] = now
	for i in 2:
		_falls(g, b, C[i], C[1 - i], now)
	for i in 2:
		for s in C[i].all:
			if int(s.s.stun) > 0:
				s.s.stun = int(s.s.stun) - 1
	for i in 2:
		for a in C[i].armies:
			a.erase("_fire")
			a.erase("_two")
	for o in owners:
		for a in sides.get(o, []):
			if g.troop_count(a) <= 0:
				g.war_wipe(b, a)
				b.get("down", {}).erase(str(a.id))
				if a.get("bandit", false):
					g.bandit_slain(a, b)
					if a.get("convict", false) and g.quests_on:
						Dungeons.convict_beaten(g, a, b)
				g.remove_army(a)


## A camp: its armies, its soldiers ({s, a, st, gar}), its lines.
static func _camp(g: Game, b: Dictionary, owners: Array, sides: Dictionary, cache: Dictionary) -> Dictionary:
	var C := {"owners": owners, "armies": [], "all": [], "by": {}, "boss": null, "inferno": false, "riders": 0}
	var gr = b.get("gar")
	if gr is Dictionary and owners.has(int(gr.owner)):   # (the garrison files into the line first)
		for s in gr.sol:
			var e := {"s": s, "a": null, "st": stats(g, "gar", int(gr.owner), cache), "o": int(gr.owner)}
			C.all.append(e)
			C.by[int(s.u)] = e
	for o in owners:
		for a in sides.get(o, []):
			C.armies.append(a)
			for s in sync(g, b, a):
				var e := {"s": s, "a": a, "st": stats(g, str(s.k), int(a.owner), cache), "o": int(a.owner)}
				C.all.append(e)
				C.by[int(s.u)] = e
				if e.st.get("fam") == "boss":
					C.boss = e
					if a.get("boss") == "inferno":
						C.inferno = true
				if e.st.get("cav", false) and not e.st.get("ogre", false) and not e.st.get("champ", false):
					C.riders += 1
	C.key = str(owners[0]) if not owners.is_empty() else "-"
	return C


static func _shooter(st: Dictionary) -> bool:
	return st.get("ranged", false) or st.get("fam") == "magic"


## Fill camp C's lines: the front keeps its soldiers in their places; a gap is filled from the reserves (the
## garrison first, then the armies in order, kinds sent to the front first and to the back last), or the line closes
## up. Shooters stand in the back row; when no melee soldier is left to hold the front, they step forward.
static func _form(g: Game, b: Dictionary, C: Dictionary) -> void:
	if not b.has("ln"):
		b.ln = {}
	var L: Dictionary = b.ln.get(C.key, {"f": [], "b": []})
	var alive := {}
	for e in C.all:
		if float(e.s.hp) > 0 and e.st.get("fam") != "boss":
			alive[int(e.s.u)] = e
	var placed := {}
	var front := []
	for u in L.f:
		front.append(int(u) if alive.has(int(u)) else -1)
	var back := []
	for u in L.b:
		if alive.has(int(u)) and _shooter(alive[int(u)].st):
			back.append(int(u))
	for u in front:
		if u >= 0:
			placed[u] = true
	for u in back:
		placed[u] = true
	var res_m := []
	var res_s := []
	var ords := {}
	for e in C.all:
		var u := int(e.s.u)
		if not alive.has(u) or placed.has(u):
			continue
		var pr := 1
		if e.a != null and e.a.get("rowOrd") is Dictionary and e.a.rowOrd.has(e.s.k):
			pr = 0 if e.a.rowOrd[e.s.k].side == "front" else 2
		if e.a == null:
			pr = -1
		ords[u] = pr
		if _shooter(e.st):
			res_s.append(u)
		else:
			res_m.append(u)
	res_m.sort_custom(func(x, y): return int(ords[x]) < int(ords[y]))
	# gaps in the front, then room at its ends
	for i in front.size():
		if front[i] < 0 and not res_m.is_empty():
			front[i] = res_m.pop_front()
	front = front.filter(func(u): return u >= 0)
	while front.size() < WIDE and not res_m.is_empty():
		if front.size() % 2 == 0:
			front.append(res_m.pop_front())
		else:
			front.push_front(res_m.pop_front())
	while back.size() < WIDE and not res_s.is_empty():
		back.append(res_s.pop_front())
	if front.is_empty():   # no melee left: the shooters step forward
		var pool := back + res_s
		back = []
		for u in pool:
			if front.size() < WIDE:
				front.append(u)
			elif back.size() < WIDE:
				back.append(u)
	L.f = front
	L.b = back
	b.ln[C.key] = L
	C.front = front.map(func(u): return alive[u])
	C.back = back.map(func(u): return alive[u])


## The column of the i-th of n soldiers in a line 12 wide, centred.
static func col(i: int, n: int) -> float:
	return i + (WIDE - n) / 2.0


## The enemy front soldier across from column c (else one on a diagonal), or null.
static func across(g: Game, c: float, F: Dictionary, reach := 1) -> Variant:
	var best := []
	var bd := INF
	var n: int = F.front.size()
	for j in n:
		var e: Dictionary = F.front[j]
		if float(e.s.hp) <= 0:
			continue
		var d := absf(col(j, n) - c)
		if d > reach + 0.5:
			continue
		var dd := maxf(0.0, ceilf(d - 0.5))   # (0 across, 1 a diagonal, 2 and 3 with Flanking)
		if dd < bd:
			bd = dd
			best = [e]
		elif dd == bd:
			best.append(e)
	if best.is_empty():
		if F.boss != null and float(F.boss.s.hp) > 0:
			return F.boss
		return null
	return best[mini(best.size() - 1, int(floor(g.battle_rand.call() * best.size())))]


## 0.43.5: how many columns to either side a nation's melee soldiers reach: 1, Flanking 2, Enhanced Flanking 3.
static func reach_of(g: Game, o: int) -> int:
	if not g.is_nation(o):
		return 1
	return 3 if g.tech_of(o, "flanking2") else 2 if g.tech_of(o, "flanking") else 1


static func _random(g: Game, list: Array) -> Variant:
	var live := list.filter(func(e): return float(e.s.hp) > 0)
	if live.is_empty():
		return null
	return live[mini(live.size() - 1, int(floor(g.battle_rand.call() * live.size())))]


## Every standing enemy in the front line (a boss counts as one of them).
static func front_of(F: Dictionary) -> Array:
	var out: Array = F.front.duplicate()
	if F.boss != null:
		out.append(F.boss)
	return out


static func _ai_switches(g: Game, C: Dictionary, F: Dictionary, _cache: Dictionary) -> void:
	for a in C.armies:
		if not g.nations.has(int(a.owner)):
			continue
		var n := 0
		var og := 0
		for k in a.troops:
			var st: Dictionary = g.stats_of(k, int(a.owner))
			n += int(a.troops[k])
			if st.get("ogre", false):
				og += int(a.troops[k])
		a.charge = g.tech_of(int(a.owner), "charge") and C.riders >= 4
		a.pikes = g.tech_of(int(a.owner), "setpikes") and F.riders > 0
		a.ocrush = g.tech_of(int(a.owner), "ogrecrush") and og > 0 and og * 3 >= n


# --- blows -------------------------------------------------------------------------------------------------------

static func _attacks(g: Game, b: Dictionary, C: Dictionary, F: Dictionary, ci: int, ctx: Dictionary) -> void:
	var R: int = ctx.R
	if C.boss != null and float(C.boss.s.hp) > 0 and int(C.boss.s.stun) <= 0:
		_boss_round(g, b, C.boss, F, ci, ctx)
	var n: int = C.front.size()
	for i in n:
		var e: Dictionary = C.front[i]
		if int(e.s.stun) > 0:
			continue
		var st: Dictionary = e.st
		var c := col(i, n)
		if _shooter(st):
			var t = across(g, c, F)
			if t != null:
				hit(g, b, e, t, RNG_FRONT_X, "ranged" if st.get("ranged", false) else "magic", ci, ctx)
			continue
		var a = e.a
		var charge: bool = a != null and a.get("charge", false) and g.tech_of(int(a.owner), "charge") and st.get("cav", false) \
			and not st.get("ogre", false) and not st.get("champ", false) and (R - 1) % CHARGE_EVERY == 0
		var crush: bool = a != null and a.get("ocrush", false) and st.get("ogre", false) and g.tech_of(int(a.owner), "ogrecrush") and R % OCRUSH_EVERY == 0
		if crush:   # Ogre Crush!: the one across and both diagonals, 75% each
			var hitl := []
			var nf: int = F.front.size()
			for j in nf:
				var t2: Dictionary = F.front[j]
				if float(t2.s.hp) > 0 and absf(col(j, nf) - c) <= 1.5:
					hitl.append(t2)
			if hitl.is_empty() and F.boss != null and float(F.boss.s.hp) > 0:
				hitl.append(F.boss)
			hitl.sort_custom(func(x, y): return absf(_colof(x, F) - c) < absf(_colof(y, F) - c))
			for t3 in hitl.slice(0, 3):
				hit(g, b, e, t3, OCRUSH_X, "melee", ci, ctx)
			continue
		var t = across(g, c, F, reach_of(g, int(e.o)))
		if t == null:
			continue
		if charge:
			if t.a != null and t.st.get("fam") == "pole" and t.a.get("pikes", false) and g.tech_of(int(t.a.owner), "setpikes") and float(t.s.hp) > 0 and int(t.s.stun) <= 0:
				hit(g, b, t, e, PIKE_X, "melee", 1 - ci, ctx, true)   # Set Pikes: the spear meets the charge first
				if float(e.s.hp) <= 0:
					continue
			hit(g, b, e, t, CHARGE_X, "melee", ci, ctx)
		else:
			hit(g, b, e, t, 1.0, "melee", ci, ctx)
	for e in C.back:
		if int(e.s.stun) > 0 or not _shooter(e.st):
			continue
		var t = _random(g, front_of(F))
		if t != null:
			hit(g, b, e, t, 1.0, "ranged" if e.st.get("ranged", false) else "magic", ci, ctx)


static func _colof(e: Dictionary, F: Dictionary) -> float:
	var i: int = F.front.find(e)
	return col(i, F.front.size()) if i >= 0 else 5.5


## One blow from soldier e to soldier t: mult × e's attack; kind melee, ranged, magic, boss (a boss's blow) or pure
## (nothing stops it). Returns the damage done. `counter`: a counter blow (no riposte in reply).
static func hit(g: Game, b: Dictionary, e: Dictionary, t: Dictionary, mult: float, kind: String, ci: int, ctx: Dictionary, counter := false, base := -1.0) -> float:
	if float(t.s.hp) <= 0:
		return 0.0
	if kind != "pure" and not is_same(e, t):
		e.s.at = g.t   # (0.44.0: when he last struck: the view's lunge)
	if kind == "kill":
		t.s.hp = 0.0
		return 0.0
	if ctx.shamOff[1 - ci]:
		return 0.0
	var st: Dictionary = e.st
	var ts: Dictionary = t.st
	var a = e.a
	var dmg: float = base if base >= 0 else float(st.atk) * float(st.get("str", 1.0)) * BLOW_K * mult
	var crit := false
	if base < 0:
		var home: bool = ctx.ter == "swamp" and g.is_sw(int(e.o))
		dmg *= g.terrain_mod(ctx.ter, st.get("cav", false) and not st.get("rough", false) and not home, int(e.o) == int(b.defender))
		if home:
			dmg *= 1.2
		if ctx.bog and int(e.o) == int(b.defender):
			dmg *= g.BOG_DEF
		if st.get("fam") == "pole" and ts.get("cav", false) and not ts.get("champ", false):
			dmg *= 1.5
		if st.get("fam") == "blunt" and ts.get("plate", false):
			dmg *= 1.5
		if a != null:
			dmg *= 1.0 + float(a.get("curse", 0.0))
			if a.get("weakUntil", 0.0) > g.t:
				dmg *= 0.75
			dmg *= float(a.get("_fire", 1.0))
			if g.crushing(a, st):
				dmg *= float(a.get("_two", 1.0))
		if dmg <= 0:
			return 0.0
		if g.battle_rand.call() < crit_of(st):
			dmg *= 2.0
			crit = true
	if kind != "pure":
		var sh := "sham" if ts.get("sham", false) else str(ts.get("shield", ""))
		if BLOCK.has(sh) and kind != "magic":
			var p: float = BLOCK_RNG if kind == "ranged" else BLOCK_BOSS if kind == "boss" else BLOCK[sh][clampi(_tier(st) - 1, 0, 3)]
			if g.battle_rand.call() < p:
				t.s.blk = g.t
				return 0.0
		if (kind == "melee" or kind == "boss") and (ts.get("fam") == "sword" or ts.get("fam") == "thrust") and g.battle_rand.call() < PARRY:
			dmg *= 0.5
			t.s.par = g.t   # (0.47.21: for the map's signs, like blk)
		var red: float = ts.get("red", 0.0)
		if t.a != null and g.is_wd(int(t.o)) and ctx.ter == "forest" and red > 0 and red < 1:   # (Woodlings: +20% armor in a forest)
			var ak: float = GameData.c("ARMOR_K")
			var A0: float = red * ak / (1 - red) * 1.2
			red = A0 / (A0 + ak)
		dmg *= 1.0 - red * ARMOR_X
	if t.a != null:
		dmg /= 1.0 + float(t.a.get("skin", 0.0)) + (0.1 if t.a.get("mendUntil", 0.0) > g.t else 0.0)
		var rk = t.a.get("rock")
		if rk is Dictionary and float(rk.hp) > 0 and dmg > 0:   # Rock Armor soaks the blows first
			var soak := minf(float(rk.hp), dmg)
			rk.hp = float(rk.hp) - soak
			t.a.rockHit = g.t
			dmg -= soak
			if float(rk.hp) < 0.5:
				rk.hp = 0
				t.a.rockBroke = g.t
				if int(t.a.owner) == g.ME:
					g.toast("%s: the Rock Armor shatters." % t.a.name, true)
	if dmg <= 0:
		return 0.0
	t.s.hp = float(t.s.hp) - dmg
	ctx.dmg[1 - ci] += dmg
	if crit:
		t.s.crt = g.t
	# riposte: a thrusting sword with Crushing Blows on, struck by a melee blow that didn't kill
	if kind == "melee" and not counter and float(t.s.hp) > 0 and int(t.s.stun) <= 0 and ts.get("riposte", false) and t.a != null and g.crushing(t.a, ts) \
			and g.battle_rand.call() < RIPOSTE:
		t.s.rip = g.t
		e.s.stun = maxi(int(e.s.stun), 2)   # (skips its next round: the stun counts down at this round's end)
		var rb: float = float(ts.atk) * float(ts.get("str", 1.0)) * BLOW_K * RIPOSTE_X
		hit(g, b, t, e, 1.0, "melee", 1 - ci, ctx, true, rb)
	# Bleeding (Paladomis): a two-handed Protector's blow may bleed for 4 more rounds
	if a != null and kind == "melee" and g.crushing(a, st) and not st.get("cav", false) and g.is_nation(int(e.o)):
		var LD = g.leader_of(int(e.o))
		if LD != null and LD.id == "paladomis" and g.js_rand.call() < BLEED_P:
			t.s.bl = dmg / 4.0
			t.s.blr = 4
	return dmg


static func _tier(st: Dictionary) -> int:
	if st.get("champ", false) and st.get("fam") != "magic":
		return 4
	return int(st.get("tier", 1))


static func _bleeds(g: Game, b: Dictionary, C: Array, ctx: Dictionary) -> void:
	for i in 2:
		for e in C[i].all:
			if int(e.s.get("blr", 0)) > 0 and float(e.s.hp) > 0:
				hit(g, b, e, e, 0, "pure", 1 - i, ctx, true, float(e.s.bl))
				e.s.blr = int(e.s.blr) - 1


# --- bosses (Daniel's design) ------------------------------------------------------------------------------------

static func _boss_round(g: Game, b: Dictionary, B: Dictionary, F: Dictionary, ci: int, ctx: Dictionary) -> void:
	var R: int = ctx.R
	var id := str(B.a.get("boss", "")) if B.a != null else ""
	var fr: Array = F.front
	var hit_n := func(list: Array, dmg: float, kind: String) -> void:
		for t in list:
			hit(g, b, B, t, 0, kind, ci, ctx, true, dmg)
	match id:
		"reddragon", "bluedragon", "golddragon":   # fire breath every other round: 3 side by side in front and the 3 behind
			if R % 2 == 1:
				var grp := _adjacent(g, fr, 3)
				var cols := grp.map(func(t): return _colof(t, F))
				var behind := []
				var nb: int = F.back.size()
				for j in nb:
					var bc := col(j, nb)
					if cols.any(func(c): return absf(float(c) - bc) <= 0.5) and behind.size() < 3:
						behind.append(F.back[j])
				hit_n.call(grp + behind, BREATH[id], "pure")
				b.bossAtk = {"t": g.t, "kind": "breath"}
		"sherman":   # a stomp every 4 rounds stuns 10 (5 for a round, 5 for two); else a slam on one
			if R % 4 == 0:
				var all: Array = (F.front + F.back).filter(func(t): return float(t.s.hp) > 0)
				for i in mini(10, all.size()):
					var j: int = mini(all.size() - 1, int(floor(g.battle_rand.call() * all.size())))
					var t: Dictionary = all[j]
					all.remove_at(j)
					t.s.stun = maxi(int(t.s.stun), 2 if i < 5 else 3)
				b.bossAtk = {"t": g.t, "kind": "stomp"}
			else:
				var t = _random(g, fr)
				if t != null:
					hit_n.call([t], 200.0, "boss")
		"serpent":   # wind on the whole front every 5 rounds; a strike on one every other round
			if R % 5 == 0:
				hit_n.call(fr, 50.0, "boss")
				b.bossAtk = {"t": g.t, "kind": "wind"}
			elif R % 2 == 0:
				var t = _random(g, fr)
				if t != null:
					hit_n.call([t], 300.0, "boss")
		"ursa":   # a swipe on 4 side by side, every other round
			if R % 2 == 1:
				hit_n.call(_adjacent(g, fr, 4), 100.0, "boss")
		"skeletonking":   # every 5 rounds a fallen soldier rises on his side; a fireball at the archers, a staff at the line
			if R % 5 == 0:
				_raise(g, b, B, F)
			var t = _random(g, F.back) if R % 2 == 1 else _random(g, fr)
			if t == null:
				t = _random(g, fr if R % 2 == 1 else F.back)
			if t != null:
				hit_n.call([t], 100.0 if R % 2 == 1 else 90.0, "boss")
		"scarabs":   # swarm (−30% of everyone's health), a round to recoup, three pincers
			var ph := (R - 1) % 5
			if ph == 0:
				for t in (F.front + F.back):
					if float(t.s.hp) > 0:
						hit(g, b, B, t, 0, "pure", ci, ctx, true, float(t.s.hp) * 0.3)
				b.bossAtk = {"t": g.t, "kind": "swarm"}
			elif ph >= 2:
				var t = _random(g, fr)
				if t != null:
					hit_n.call([t], 300.0, "boss")
		"inferno":   # explodes every 10 rounds (500, front and back, through armor, sparing the Shield of Sham); a fire column every 10 from round 5
			if R >= 10 and R % 10 == 0:
				hit_n.call((F.front + F.back).filter(func(t): return not t.st.get("sham", false)), 500.0, "pure")
				b.bossAtk = {"t": g.t, "kind": "explode"}
			elif R >= 5 and R % 10 == 5:
				var t = _random(g, F.front + F.back)
				if t != null:
					hit(g, b, B, t, 0, "kill", ci, ctx, true, 0.0)
		_:
			var t = across(g, 5.5, F)
			if t != null:
				hit(g, b, B, t, 1.0, "boss", ci, ctx, true)


## n soldiers side by side in a front line (a random place along it).
static func _adjacent(g: Game, fr: Array, n: int) -> Array:
	var live := fr.filter(func(t): return float(t.s.hp) > 0)
	if live.size() <= n:
		return live
	var i0: int = mini(live.size() - n, int(floor(g.battle_rand.call() * (live.size() - n + 1))))
	return live.slice(i0, i0 + n)


## The Skeleton King raises one of the foe's downed soldiers to fight on his side (with its own stats).
static func _raise(g: Game, b: Dictionary, B: Dictionary, F: Dictionary) -> void:
	var down: Dictionary = b.get("down", {})
	for a in F.armies:
		var d = down.get(str(a.id))
		if not (d is Dictionary) or d.is_empty():
			continue
		var k: String = d.keys()[0]
		d[k] = int(d[k]) - 1
		if int(d[k]) <= 0:
			d.erase(k)
		B.a.troops[k] = int(B.a.troops.get(k, 0)) + 1
		var mx := float(g.stats_of(k, int(a.owner)).hp)
		B.a.sol.append({"u": _uid(b), "k": k, "hp": mx, "mx": mx, "stun": 0, "of": int(a.owner)})
		b.bossAtk = {"t": g.t, "kind": "raise"}
		return


# --- falls -------------------------------------------------------------------------------------------------------

static func _falls(g: Game, b: Dictionary, C: Dictionary, _F: Dictionary, now: float) -> void:
	for e in C.all:
		if float(e.s.hp) > 0:
			continue
		var k := str(e.s.k)
		var a = e.a
		if a == null:   # a garrison soldier falls
			var gr: Dictionary = b.gar
			gr.sol.erase(e.s)
			if g.buildings.has(int(gr.prov)):
				g.buildings[int(gr.prov)].gar = maxi(0, int(g.buildings[int(gr.prov)].get("gar", 0)) - 1)
			g.fx.append({"kind": "fall", "prov": b.prov, "owner": int(e.o), "unit": g.garrison_art(int(e.o)), "t0": now, "r": g.fx_rand()})
			b.lost[int(e.o)] = b.lost.get(int(e.o), 0) + 1
			continue
		if g.risen_rise(a, k, b, now):   # the fallen rise again
			e.s.hp = float(e.s.mx)
			e.s.risen = true   # (0.44.0: drawn darker, a ghoul)
			continue
		g.ghoul_fall(a, k)
		g.fx.append({"kind": "fall", "prov": b.prov, "owner": a.owner, "unit": k, "t0": now, "r": g.fx_rand(), "looks": int(a.get("looks", 0))})
		if not g.scn_run.is_empty():
			Scenario.soldier_fell(g, a.owner, b)
		if not g.vic.is_empty():
			Victory.soldier_fell(g, a.owner, b)
		a.sol.erase(e.s)
		a.troops[k] = int(a.troops.get(k, 0)) - 1
		if int(a.troops[k]) <= 0:
			a.troops.erase(k)
		if a.get("monster") != null:
			g.monster_loot(a, k, b)
			if a.get("primal", false) and g.quests_on and not a.get("placed", false):   # (0.47.17: a mission's own creatures drop only what the mission gives them)
				Quests.beast_fell(g, a, b)
		if str(a.get("drop", "")) != "" and g.troop_count(a) <= 0:   # (0.45.1: a scenario's gang drops what it carried)
			Quests.gang_dropped(g, a, b)
		if a.has("fallen"):
			a.fallen[k] = a.fallen.get(k, 0) + 1
		if e.s.get("of") == null and a.get("monster") == null and a.get("boss") == null and not a.get("bandit", false) and k != g.MAGE:
			if not b.has("down"):
				b.down = {}
			if not b.down.has(str(a.id)):
				b.down[str(a.id)] = {}
			b.down[str(a.id)][k] = int(b.down[str(a.id)].get(k, 0)) + 1
		b.lost[int(a.owner)] = b.lost.get(int(a.owner), 0) + 1
		g.note_lost(int(a.owner), k)
		if int(a.owner) == g.ME or b.get("start", {}).has(g.ME):
			g.sfx("bat_fall", b.prov)


# --- the end -----------------------------------------------------------------------------------------------------

static func end(g: Game, b: Dictionary, winner: int, sides: Dictionary) -> void:
	recover(g, b)
	for a in g.units:
		if is_same(a.get("battle"), b):
			leave(a)
	var gr = b.get("gar")
	if gr is Dictionary:
		b.erase("gar")
	g.end_battle(b, winner, sides)


## After the battle: the downed soldiers of the armies still standing get up, about half of them (Rock Armor +20%,
## an enemy's Curse −20%, outnumbered 2:1 −25%; never for gangs, monsters or bosses).
static func recover(g: Game, b: Dictionary) -> void:
	var down: Dictionary = b.get("down", {})
	if down.is_empty():
		return
	var start_by := {}
	for o in b.start:
		start_by[int(o)] = int(b.start[o])
	for a in g.units:
		if not is_same(a.get("battle"), b) or a.get("retreating", false) or g.troop_count(a) <= 0:
			continue
		var d = down.get(str(a.id))
		if not (d is Dictionary) or d.is_empty():
			continue
		var mine := 0
		var theirs := 0
		var cursed := false
		for o in start_by:
			if o == int(a.owner) or not g.hostile(o, int(a.owner)):
				mine += start_by[o]
			else:
				theirs += start_by[o]
		for v in g.units:
			if is_same(v.get("battle"), b) and g.hostile(int(v.owner), int(a.owner)) and v.get("curse", 0.0) > 0:
				cursed = true
		var p := RECOVER + (0.2 if a.get("rock") is Dictionary else 0.0) - (0.2 if cursed else 0.0) - (0.25 if theirs >= 2 * mine else 0.0)
		var up := 0
		for k in d:
			for i in int(d[k]):
				if g.battle_rand.call() < p:
					up += 1
					a.troops[k] = int(a.troops.get(k, 0)) + 1
					if a.get("sol") is Array:
						var mx := float(g.stats_of(k, int(a.owner)).hp)
						a.sol.append({"u": _uid(b), "k": k, "hp": mx * 0.5, "mx": mx, "stun": 0})
		var lost := 0
		for k in d:
			lost += int(d[k])
		if int(a.owner) == g.ME and lost > 0:
			g.toast("%s: %d of %d fallen soldier%s got back up." % [a.name, up, lost, "" if lost == 1 else "s"])
	b.down = {}


## Army a pulls out of battle b: its downed soldiers are left behind.
static func abandon(g: Game, b: Dictionary, a: Dictionary) -> void:
	var d = b.get("down", {}).get(str(a.id))
	var n := 0
	if d is Dictionary:
		for k in d:
			n += int(d[k])
		b.down.erase(str(a.id))
	leave(a)
	if n > 0 and int(a.owner) == g.ME:
		g.toast("%s left %d fallen soldier%s behind." % [a.name, n, "" if n == 1 else "s"], true)
