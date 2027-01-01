class_name WarRoles
## 0.47.19 (Daniel): the computer's armies play parts in a war, as the ghosts in Pac-Man do, and allies share them out.
## When a war begins, each computer nation in it gets a plan (N.warRole) that lasts until it is at peace again, whatever
## other wars begin meanwhile, and its armies a part each (a.warRole):
##   hunter  goes for the largest enemy army; stays two provinces off until it and those near it can win
##   pincer  comes for the same army from another side than the hunter, and waits for it there
##   shadow  keeps one province behind the largest army on its side and joins its battles
##   raider  takes what is weakly held, outposts first; joins a battle close by, and the hunter when nothing is left to take
##   cutter  keeps away from fights, and closes the ways out round the largest enemy army once it is fought
##   wanderer  walks about without a plan, for the whole war in the enemies' land or in its own side's (by lot)
##   group   (Difficult, when the enemies are stronger in all) all in one province, for smaller armies near their own land
## Difficult: hunter, pincer, the rest by lot. Easy and Moderate: a hunter, if their side has none, and raiders. Beside a
## human player: a shadow and raiders. A side never has two hunters or two pincers.
## A scenario's behavior with a posture or "With its allies" of its own does without this.

const MIN_MEN := 4          # (smaller armies gather with their nation's others first,
const LATE_SHARE := 0.35    # and those raised later until they have this part of its largest's strength)
const SURE := 1.1           # (they attack with this many times what stands there)
const PATIENCE := 240.0     # (after this long round the same prey, a hunter attacks with three quarters of its strength)
const PINCER_WAIT := 60.0   # (how long the hunter waits for the pincer once it could go)


static func applies(N: Dictionary) -> bool:
	return str(Scenario.ai_say(N, "posture", "normal")) == "normal" and str(Scenario.ai_say(N, "together", "")) == "" \
		and not N.get("orders", {}).get("dormant", false)


static func on(N: Dictionary) -> bool:
	return N.get("warRole") != null


## Those who fight foe beside nation o: its allies at war with it, and who came to help or is helped.
static func side_of(g: Game, o: int, foe: int) -> Array:
	var out := [o]
	var all: Array = g.seat_ids() + g.nations.keys()
	var i := 0
	while i < out.size():
		var x: int = out[i]
		for y in all:
			if not out.has(y) and y != foe and g.at_war(y, foe) and not g.at_war(x, y) and (g.allied(x, y) or g.war_lead(x, foe) == y or g.war_lead(y, foe) == x):
				out.append(y)
		i += 1
	out.sort()
	return out


static func men(g: Game, owners: Array) -> Array:
	return g.units.filter(func(u): return u.kind == "army" and owners.has(u.owner) and g.troop_count(u) > 0 and not u.get("exiting", false))


static func _by_strength(g: Game, L: Array) -> Array:
	var keyed := L.map(func(u): return [g.raw_strength([u]), int(u.id), u])
	keyed.sort_custom(func(x, y): return x[0] > y[0] or (x[0] == y[0] and x[1] < y[1]))
	return keyed.map(func(k): return k[2])


static func _has(g: Game, team: Array, role: String) -> bool:
	return men(g, team).any(func(u): return u.get("warRole", "") == role)


static func _small(g: Game, N: Dictionary) -> String:
	return ["shadow", "raider", "cutter", "wanderer"][mini(3, floori(g.js_rand.call() * 4))] if N.diff == "difficult" else "raider"


## Called as nation N gives its armies their orders: shares out the parts, and takes them away at peace.
static func update(g: Game, N: Dictionary, enemies: Array) -> void:
	if enemies.is_empty() or not applies(N):
		N.erase("warRole")
		for u in g.units:
			if u.owner == N.id and u.has("warRole"):
				for k in ["warRole", "roam", "roamTo", "pinT", "preyId", "preyT"]:
					u.erase(k)
		return
	if not on(N):
		# (a second's wait, so that all who are drawn in are there)
		if not g.wars_of(N.id).any(func(w): return g.t - float(w.since) >= 1.0):
			return
		_share_out(g, N, enemies)
	var plan: Dictionary = N.warRole
	if not enemies.has(int(plan.foe)):
		plan.foe = _main_foe(g, enemies)
	var team := side_of(g, N.id, int(plan.foe))
	# two sides have become one: only the strongest stays hunter, or pincer
	for r in ["hunter", "pincer"]:
		for u in _by_strength(g, men(g, team).filter(func(v): return v.get("warRole", "") == r)).slice(1):
			if u.owner == N.id:
				u.warRole = _small(g, N)
	# armies raised since
	var mine := _by_strength(g, men(g, [N.id]))
	for u in mine:
		if u.has("warRole") or not (is_same(u, mine[0]) or (g.troop_count(u) >= MIN_MEN and g.raw_strength([u]) >= g.raw_strength([mine[0]]) * LATE_SHARE)):
			continue
		if plan.kind == "group":
			u.warRole = "group"
		elif plan.kind == "human":
			u.warRole = "raider" if _has(g, team, "shadow") else "shadow"
		elif not _has(g, team, "hunter"):
			u.warRole = "hunter"
		elif N.diff == "difficult" and not _has(g, team, "pincer"):
			u.warRole = "pincer"
		else:
			u.warRole = _small(g, N)


static func _main_foe(g: Game, enemies: Array) -> int:
	var best := -1
	var bs := -1.0
	var es := enemies.duplicate()
	es.sort()
	for f in es:
		var s := g.raw_strength(men(g, [f]))
		if s > bs:
			bs = s
			best = f
	return best


## The war begins: parts for all the computer nations on N's side that have none yet.
static func _share_out(g: Game, N: Dictionary, enemies: Array) -> void:
	var foe := _main_foe(g, enemies)
	var team := side_of(g, N.id, foe)
	var new: Array = team.filter(func(o): return g.nations.has(o) and g.nations[o].alive and applies(g.nations[o]) and not on(g.nations[o]))
	var human := team.any(func(o): return g.is_human(o))
	var foes := {}
	for o in team:
		for f in g.enemies_of(o):
			foes[f] = true
	var weaker := g.raw_strength(men(g, foes.keys())) > g.raw_strength(men(g, team))
	for o in new:
		var X: Dictionary = g.nations[o]
		X.warRole = {"kind": "human" if human else "group" if weaker and X.diff == "difficult" else "roles", "foe": foe}
	var L := _by_strength(g, men(g, new).filter(func(u): return g.troop_count(u) >= MIN_MEN))
	for u in L:
		var X: Dictionary = g.nations[u.owner]
		if human:
			u.warRole = "raider" if _has(g, team, "shadow") else "shadow"
		elif X.warRole.kind == "group":
			u.warRole = "group"
		elif not _has(g, team, "hunter"):
			u.warRole = "hunter"
		elif X.diff == "difficult" and not _has(g, team, "pincer"):
			u.warRole = "pincer"
		else:
			u.warRole = _small(g, X)


# ----------------------------------------------------------------------------------------------------------------
# where each goes

## What the sides have where, for nation N's army a.
static func _look(g: Game, N: Dictionary, a: Dictionary, enemies: Array) -> Dictionary:
	var team := side_of(g, N.id, int(N.warRole.foe))
	var X := {"team": team, "enemies": enemies, "st": g.raw_strength([a]), "stacks": {}, "foes": [], "can": Ai.reach(g, a, 60), "friends": []}
	for v in men(g, team):
		if not is_same(v, a) and not v.get("retreating", false):
			X.friends.append(v)
	for v in men(g, enemies):
		if not v.get("retreating", false):
			X.stacks[v.prov] = X.stacks.get(v.prov, 0.0) + g.raw_strength([v])
			X.foes.append(v)
	return X


## What an army that goes into province p has to beat: who stands there, half of who stands beside it, and the garrison.
static func _need(g: Game, X: Dictionary, p: int) -> float:
	var s: float = X.stacks.get(p, 0.0)
	for n in g.open_nbr[p]:
		s += X.stacks.get(n.q, 0.0) * 0.5
	return s + Ai.gar_strength(g, p, X.enemies)


## Whether an army of strength st is caught out in p by a stronger one in it or beside it.
static func _unsafe(g: Game, X: Dictionary, p: int, st: float) -> bool:
	if X.stacks.get(p, 0.0) >= st * Ai.AI_ENGAGE:
		return true
	return g.open_nbr[p].any(func(n): return X.stacks.get(n.q, 0.0) >= st * Ai.AI_ENGAGE)


## The largest enemy army, for the whole side (it stays with one until another is clearly larger).
static func _target(g: Game, N: Dictionary, a: Dictionary, X: Dictionary):
	var L := _by_strength(g, X.foes.filter(func(v): return X.can.has(v.prov)))
	if L.is_empty():
		return null
	var plan: Dictionary = N.warRole
	var H = _with(X, a, "hunter")
	if H != null and g.nations.has(H.owner) and on(g.nations[H.owner]):
		plan = g.nations[H.owner].warRole
	for v in L:
		if int(v.id) == int(plan.get("tgt", -1)) and g.raw_strength([v]) >= g.raw_strength([L[0]]) * 0.8:
			return v
	plan.tgt = int(L[0].id)
	return L[0]


static func _with(X: Dictionary, a: Dictionary, role: String):
	if a.get("warRole", "") == role:
		return a
	for v in X.friends:
		if v.get("warRole", "") == role:
			return v
	return null


## The best of the provinces `from` (score: lower is better; INF: no). Where it is or already goes has a little the better of it.
static func _pick(a: Dictionary, from: Array, score: Callable) -> int:
	var now: int = int(a.get("final", -1)) if a.moving else int(a.prov)
	var best := -1
	var bs := INF
	for p in from:
		var s: float = score.call(p) - (1.5 if p == now else 0.0)
		if s < bs or (s == bs and p < best):
			bs = s
			best = p
	return best


static func _taken(g: Game, N: Dictionary, p: int) -> bool:
	return g.occ.has(p) and g.takeable(p, N.id)


## An enemy province, or one of its own held by the enemy, that army a can take by itself (INF: none of these).
static func _prize(g: Game, N: Dictionary, a: Dictionary, X: Dictionary, p: int) -> float:
	if not g.buildings.has(p):
		return INF
	var b: Dictionary = g.buildings[p]
	var w := 0.0
	if b.owner == N.id:
		if not g.occ.has(p) and not X.stacks.has(p):
			return INF
		w = -1.0
	elif X.enemies.has(b.owner) and not _taken(g, N, p) and not g.war_shield(b.owner, N.id):
		w = 0.0 if b.stage == 1 else 1.0 if b.stage == 0 else 3.0
	else:
		return INF
	return w if _need(g, X, p) <= X.st * 0.9 else INF


static func _battle_of(g: Game, v):
	return v.battle if v != null and v.get("battle") != null and not v.get("retreating", false) else null


## The strength on both sides of battle b: [theirs beside us, the enemies'].
static func _odds(g: Game, X: Dictionary, b: Dictionary) -> Array:
	var out := [0.0, 0.0]
	for v in g.units:
		if v.kind == "army" and is_same(v.get("battle"), b) and not v.get("retreating", false):
			out[0 if X.team.has(v.owner) else 1] += g.raw_strength([v])
	return out


## Where army a of nation N goes now; -1: its nation's old way of war decides.
static func goal(g: Game, N: Dictionary, a: Dictionary, enemies: Array) -> int:
	var X := _look(g, N, a, enemies)
	if not a.has("warRole"):
		return _join_up(g, N, a, X)
	match str(a.warRole):
		"hunter":
			return _hunter(g, N, a, X)
		"pincer":
			return _pincer(g, N, a, X)
		"shadow":
			return _shadow(g, N, a, X)
		"raider":
			return _raider(g, N, a, X)
		"cutter":
			return _cutter(g, N, a, X)
		"wanderer":
			return _wanderer(g, N, a, X)
		"group":
			return _group(g, N, a, X)
	return -1


## A few new soldiers: to their nation's nearest army with a part, if that is close to home; else they wait there.
static func _join_up(g: Game, N: Dictionary, a: Dictionary, X: Dictionary) -> int:
	var d: Dictionary = X.can
	var to := _pick(a, X.friends.filter(func(v): return v.owner == N.id and v.has("warRole") and v.get("battle") == null).map(func(v): return int(v.prov)),
		func(p): return float(d[p]) if d.get(p, 99) <= 3 and not _unsafe(g, X, p, X.st) else INF)
	return to if to >= 0 else int(Ai.war_plan(g, N, X.enemies).rally)


static func _home(g: Game, N: Dictionary, X: Dictionary) -> int:
	return int(Ai.war_plan(g, N, X.enemies).rally)


static func _hunter(g: Game, N: Dictionary, a: Dictionary, X: Dictionary) -> int:
	var T = _target(g, N, a, X)
	if T == null:
		return -1
	var tp: int = T.prov
	var d := g.hops_list(tp)
	var others: Array = X.friends.filter(func(v): return v.has("warRole"))
	# on its own it also has to win the war: it hunts what is close, and not all the time
	if others.is_empty() and (d[a.prov] > 3 or int(g.t / 60.0) % 3 == 2):
		return -1
	var need := _need(g, X, tp) * SURE
	var help := 0.0
	var P = null
	for v in X.friends:
		if v.get("warRole", "") == "pincer":
			P = v
		if d[v.prov] <= 3 and v.has("warRole") and not v.warRole in ["cutter", "wanderer"] and v.get("battle") == null:
			help += g.raw_strength([v])
	if X.st + help >= need:
		# the pincer gets some time to come round
		if P != null and X.stacks.get(tp, 0.0) > 0.0 and d[P.prov] > 2 and d[a.prov] >= 2 and g.hops_list(int(a.prov))[P.prov] != INF:
			if not a.has("pinT") or g.t - float(a.pinT) > PINCER_WAIT * 3:
				a.pinT = g.t
			if g.t - float(a.pinT) < PINCER_WAIT:
				return _stalk(g, N, a, X, d)
		return tp
	if others.is_empty():
		return -1
	# the longer it waits, the more it dares
	if int(a.get("preyId", -1)) != int(T.id):
		a.preyId = int(T.id)
		a.preyT = g.t
	if X.st + help >= need * (1.0 - 0.3 * minf(1.0, (g.t - float(a.preyT)) / PATIENCE)):
		return tp
	return _stalk(g, N, a, X, d)


## Two or three provinces from the prey, rather where it can take something meanwhile.
static func _stalk(g: Game, N: Dictionary, a: Dictionary, X: Dictionary, d: Array) -> int:
	var to := _pick(a, X.can.keys(), func(p):
		if d[p] < 2 or d[p] > 3 or _unsafe(g, X, p, X.st) or (X.stacks.has(p) and _need(g, X, p) > X.st * 0.9) or Ai.gar_strength(g, p, X.enemies) > X.st * 0.9 or g.bandits_in(p):
			return INF
		return float(X.can[p]) + (d[p] - 2) * 2.0 - (2.0 if _prize(g, N, a, X, p) < INF else 0.0))
	return to if to >= 0 else _home(g, N, X)


## Whether army a, two or three provinces off, goes in with the hunter H now.
static func _strikes(g: Game, X: Dictionary, H: Dictionary, a: Dictionary) -> bool:
	var to := int(H.get("final", -1))
	return H.moving and X.stacks.has(to) and X.can.has(to) and g.hops_list(to)[a.prov] <= 3


static func _pincer(g: Game, N: Dictionary, a: Dictionary, X: Dictionary) -> int:
	var H = _with(X, a, "hunter")
	if H == null:
		return -1
	var hb = _battle_of(g, H)
	if hb != null and X.can.get(hb.prov, 99) <= 4:
		var o := _odds(g, X, hb)
		if o[0] + X.st >= o[1] * 0.7:
			return int(hb.prov)
	var T = _target(g, N, a, X)
	if T == null:
		return -1
	var tp: int = T.prov
	var d := g.hops_list(tp)
	if _strikes(g, X, H, a):
		return tp
	var h := g.hops_list(int(H.prov))
	var hf: int = int(H.final) if H.moving and int(H.get("final", -1)) >= 0 else int(H.prov)
	var to := _pick(a, X.can.keys(), func(p):
		if d[p] < 2 or d[p] > 3 or X.stacks.has(p) or _unsafe(g, X, p, X.st) or Ai.gar_strength(g, p, X.enemies) > X.st * 0.9 or g.bandits_in(p):
			return INF
		return X.can[p] * 0.5 + (d[p] - 2) * 1.0 - 1.5 * minf(h[p], 5.0) + (20.0 if p == H.prov or p == hf else 0.0))
	return to if to >= 0 else _home(g, N, X)


static func _shadow(g: Game, N: Dictionary, a: Dictionary, X: Dictionary) -> int:
	var L := _by_strength(g, X.friends)
	if L.is_empty():
		return -1
	var big: Dictionary = L[0]
	var b = _battle_of(g, big)
	if b != null and X.can.has(b.prov):
		var o := _odds(g, X, b)
		if o[0] + X.st >= o[1] * 0.5:
			return int(b.prov)
	# into the same fight at the same time
	if big.moving and int(big.get("final", -1)) >= 0 and X.stacks.has(int(big.final)) and g.hops_list(int(big.final))[a.prov] <= 2 and g.raw_strength([big]) + X.st >= _need(g, X, int(big.final)) * 0.9:
		return int(big.final)
	var d := g.hops_list(int(big.prov))
	var back: int = int(big.get("lastProv", -1))
	var to := _pick(a, X.can.keys(), func(p):
		if d[p] > 1 or X.stacks.has(p) or _unsafe(g, X, p, X.st + g.raw_strength([big])) or Ai.gar_strength(g, p, X.enemies) > X.st * 0.9 or g.bandits_in(p) or not g.nation_ok(a, p):
			return INF
		return X.can[p] * 0.5 + (1.0 if p == big.prov else 0.0) - (1.0 if p == back else 0.0))
	return to if to >= 0 else _home(g, N, X)


static func _raider(g: Game, N: Dictionary, a: Dictionary, X: Dictionary) -> int:
	var near := g.hops_list(int(a.prov))
	for b in g.battles:
		if near[b.prov] > 2 or not X.can.has(b.prov):
			continue
		var o := _odds(g, X, b)
		if o[0] > 0.0 and o[1] > 0.0 and o[0] + X.st >= o[1] * 0.8:
			return int(b.prov)
	var H = _with(X, a, "hunter")
	if H != null and _strikes(g, X, H, a):
		return int(H.final)
	var others := {}   # (each goes for something of its own)
	for v in X.friends:
		if v.get("warRole", "") in ["raider", "hunter", "pincer"]:
			others[int(v.final) if v.moving and int(v.get("final", -1)) >= 0 else int(v.prov)] = true
	var to := _pick(a, X.can.keys(), func(p):
		var w := _prize(g, N, a, X, p)
		if w == INF or _unsafe(g, X, p, X.st):
			return INF
		return X.can[p] + w * 2.0 + (6.0 if others.has(p) else 0.0))
	if to >= 0:
		return to
	# nothing left that it can take alone: it joins the hunter round the largest enemy army
	var T = _target(g, N, a, X) if H != null else null
	return _stalk(g, N, a, X, g.hops_list(int(T.prov))) if T != null else _home(g, N, X)


static func _cutter(g: Game, N: Dictionary, a: Dictionary, X: Dictionary) -> int:
	var T = _target(g, N, a, X)
	if T == null:
		return -1
	var tp: int = T.prov
	var d := g.hops_list(tp)
	var fight: bool = T.get("battle") != null or X.friends.any(func(v): return v.get("warRole", "") != "cutter" and v.moving and int(v.get("final", -1)) == tp and d[v.prov] <= 1)
	var cap := g.capital_of(T.owner)
	var home: Array = g.hops_list(cap) if cap >= 0 else d
	var held := {}
	for v in X.friends:
		held[int(v.final) if v.moving and int(v.get("final", -1)) >= 0 else int(v.prov)] = true
	var to := -1
	if fight:
		to = _pick(a, g.open_nbr[tp].map(func(n): return int(n.q)), func(p):
			if not X.can.has(p) or X.stacks.has(p) or held.has(p) or Ai.gar_strength(g, p, X.enemies) > X.st * 0.9:
				return INF
			return X.can[p] * 0.5 + minf(home[p], 30.0))
	if to < 0:
		to = _pick(a, X.can.keys(), func(p):
			if d[p] < 2 or d[p] > 3 or X.stacks.has(p) or _unsafe(g, X, p, X.st * 0.8) or Ai.gar_strength(g, p, X.enemies) > X.st * 0.9 or g.bandits_in(p):
				return INF
			return X.can[p] * 0.5 + (d[p] - 2) * 2.0 + minf(home[p], 30.0) * 0.5 + (4.0 if held.has(p) else 0.0))
	return to if to >= 0 else _home(g, N, X)


## Nowhere in particular: one province after another, by lot, of the enemies' (a.roam "out") or of its own side's ("home").
## It fights what it meets if that is weaker, and turns away from what is stronger.
static func _wanderer(g: Game, N: Dictionary, a: Dictionary, X: Dictionary) -> int:
	if not a.has("roam"):
		a.roam = "out" if g.js_rand.call() < 0.5 else "home"
	var side: Array = X.enemies if a.roam == "out" else X.team
	var ok := func(p): return X.can.has(p) and side.has(g.nation_of(p)) and g.nation_ok(a, p) and not _unsafe(g, X, p, X.st) and _need(g, X, p) <= X.st * 0.9 and not g.bandits_in(p)
	var to := int(a.get("roamTo", -1))
	if to >= 0 and int(a.prov) != to and ok.call(to):
		return to
	var L := []
	var near := 99
	for p in g.buildings:
		if p != a.prov and ok.call(p):
			L.append(p)
			near = mini(near, X.can[p])
	L = L.filter(func(p): return X.can[p] <= near + 2)
	L.sort()
	if L.is_empty():
		return _home(g, N, X)
	a.roamTo = L[mini(L.size() - 1, floori(g.js_rand.call() * L.size()))]
	return int(a.roamTo)


## All together behind the strongest: it waits at home for the others, and goes for what they can beat near their own land.
static func _group(g: Game, N: Dictionary, a: Dictionary, X: Dictionary) -> int:
	var G := _by_strength(g, X.friends.filter(func(v): return v.get("warRole", "") == "group") + [a])
	var lead: Dictionary = G[0]
	if not is_same(lead, a):
		var b = _battle_of(g, lead)
		if b != null and X.can.has(b.prov):
			return int(b.prov)
		var far := g.hops_list(int(lead.prov))
		var to: int = int(lead.final) if lead.moving and int(lead.get("final", -1)) >= 0 and far[a.prov] <= 1 else int(lead.prov)
		return to if X.can.has(to) else _home(g, N, X)
	var total := g.raw_strength(G)
	var here := g.raw_strength(G.filter(func(v): return v.prov == a.prov and (not v.moving or is_same(v, a))))
	var ours: Array = []
	for o in X.team:
		ours += g.provs_of(o)
	if ours.is_empty():
		return -1
	if here >= total * 0.7:
		var land := g.hops_list(ours)
		var won: bool = total >= g.raw_strength(X.foes) * SURE   # (they have beaten enough of them: now they go out too)
		var to := _pick(a, X.can.keys(), func(p):
			if _need(g, X, p) * SURE > here:
				return INF
			if X.stacks.has(p) and land[p] <= 1:
				return float(X.can[p])
			if X.team.has(g.nation_of(p)) and g.occ.has(p):
				return X.can[p] + 1.0
			return X.can[p] + 6.0 + _prize(g, N, a, X, p) if won else INF)
		if to >= 0:
			return to
	return _home(g, N, X)


## Sends army a to province p by a way of its part's: a cutter round every enemy, a pincer round the hunter and not through
## its prey.
static func send(g: Game, N: Dictionary, a: Dictionary, p: int) -> bool:
	var role := str(a.get("warRole", ""))
	if role in ["cutter", "pincer"]:
		var avoid := Ai.danger_for(g, N, g.raw_strength([a]))
		if role == "cutter":
			for v in men(g, g.enemies_of(N.id)):
				avoid[v.prov] = true
		else:
			for v in men(g, side_of(g, N.id, int(N.warRole.foe))):
				if v.get("warRole", "") == "hunter":
					avoid[v.prov] = true
					if v.moving and int(v.get("final", -1)) >= 0:
						avoid[int(v.final)] = true
		g.path_avoid = avoid
		var ok := g.order0(a, p, true)
		g.path_avoid = null
		if ok:
			return true
	return g.order(a, p, true)
