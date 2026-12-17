class_name Victory
extends RefCounted
## 0.29.0: a Custom or Multiplayer game's victory condition (the Map Settings' Victory choice; g.vic, a SAVE_FIELD).
## Modes: classic (no victory; g.vic stays empty), timed (Timed Game: the clock runs out, every player ranked by
## provinces), crowns (Capture All Crowns), boss (Boss Rush), treasure (Treasure Hunt).
##
## g.vic = {"mode", "limit": seconds (timed), "over": bool, "results": {player: "victory" | "defeat" | "rank"},
##   "ranks": [[player, provinces, place]] (timed), "why": what ended it (the card's line), "winners": [player],
##   "stats": {player: {gathered, spent, kills, deaths, wars}}, "prev": {player: {res: stock}}, and each mode's own:
##   "crowns": {crown's player: holder}, "boss_kills": {boss id: player}, "treasure": {...}}
## Every check is a rule (the same in every copy of the game); the cards are the view's (ScenarioHud reads results).

const MODES := [["classic", "Classic", "No victory: play as long as you like. You lose only if you lose every province."],
	["timed", "Timed Game", "The game ends when the time runs out: every player is ranked by the provinces they hold."],
	["crowns", "Capture All Crowns", "Everyone starts with a Reliquary and their own crown. Anyone may declare war on anyone; win a war at 100 warscore to take the loser's crowns. Wars don't end by themselves after 20 minutes. Hold the crowns of most of your rivals to win."],
	["boss", "Boss Rush", "The game ends when all three bosses are slain. Slay one and you win; slay none and you lose."],
	["treasure", "Treasure Hunt", "17 pieces of a treasure map are buried around the island. Bring 9 to your Reliquary to learn where the treasure lies, then dig it up before anyone else."]]
const TIMES := [60, 90, 120, 150, 180, 210, 240, 270, 300]   # Timed Game: minutes (1 hour, 90 minutes, then every 30 to 5 hours)
const RES := ["gold", "wood", "food"]


static func mode_name(m: String) -> String:
	for x in MODES:
		if x[0] == m:
			return x[1]
	return m


## A new game's victory condition from its map settings (opts.victory, opts.time_limit in minutes).
static func setup(g: Game, opts: Dictionary) -> void:
	var m := str(opts.get("victory", "classic"))
	if m == "classic" or not MODES.any(func(x): return x[0] == m):
		g.vic = {}
		return
	g.vic = {"mode": m, "limit": float(int(opts.get("time_limit", 60)) * 60) if m == "timed" else 0.0, "over": false,
		"results": {}, "ranks": [], "why": "", "winners": [], "stats": {}, "prev": {}}
	for o in players(g):
		g.vic.stats[o] = new_stats()
	if m == "crowns":   # every player holds their own crown
		g.vic["crowns"] = {}
		for o in players(g):
			g.vic["crowns"][o] = o
		g.vic["need"] = crowns_needed(players(g).size())
	if m == "treasure":   # (the pieces are buried by Quests.setup: Treasure Hunt is its only quest)
		g.vic["treasure"] = {"kept": {}, "site": {}}
	if m == "boss":   # (the bosses are out already: Game.spawn_bosses)
		g.vic["boss_kills"] = {}
		g.vic["bosses"] = g.units.filter(func(v): return v.get("boss") != null).map(func(v): return str(v.boss))


## After the quests are set up (Game.new_world): Capture All Crowns and Treasure Hunt give every player a Reliquary
## at their capital (when this game has the Reliquary: Game.QUESTS).
static func after_quests(g: Game) -> void:
	if g.vic.is_empty() or not g.vic.mode in ["crowns", "treasure"] or not g.quests_on:
		return
	for o in g.seat_ids():
		g.in_seat(o, func():
			var cap := g.capital_of(o)
			if cap >= 0 and Quests.reliquaries(g, o).is_empty() and Scenario.place_building(g, o, cap, Quests.RELIQUARY):
				for e in g.extras_in(cap):   # (0.38.3: a Reliquary you start with costs no upkeep)
					if e.type == Quests.RELIQUARY:
						e.freeFor = o
				g.compute_income())


static func new_stats() -> Dictionary:
	return {"gathered": {"gold": 0.0, "wood": 0.0, "food": 0.0}, "spent": {"gold": 0.0, "wood": 0.0, "food": 0.0}, "kills": 0, "deaths": 0, "wars": 0}


## Every player in the game, humans first (seats, smallest first), then the computer nations.
static func players(g: Game) -> Array:
	var out: Array = g.seat_ids()
	var ai: Array = g.ai_ids()
	ai.sort()
	out.append_array(ai)
	return out


## Every unpaused game step (Game.step).
static func step(g: Game) -> void:
	var V: Dictionary = g.vic
	if V.is_empty():
		return
	_stock_stats(g, V)
	if V.over:
		return
	match str(V.mode):
		"timed":
			if g.t >= V.limit:
				_end_timed(g, V)


## Each player's stock went up (gathered) or down (spent) since the last step.
static func _stock_stats(g: Game, V: Dictionary) -> void:
	for o in players(g):
		var S: Dictionary = V.stats.get(o, {})
		if S.is_empty():
			S = new_stats()
			V.stats[o] = S
		var st: Dictionary = g.stock_of(o)
		var pv: Dictionary = V.prev.get(o, {})
		for k in RES:
			var v := float(st.get(k, 0))
			if pv.has(k):
				var d := v - float(pv[k])
				if d > 0:
					S.gathered[k] += d
				elif d < 0:
					S.spent[k] -= d
			pv[k] = v
		V.prev[o] = pv


## A soldier of nation owner fell (battle or spell): a death for owner, a kill for every other owner in that battle.
static func soldier_fell(g: Game, owner: int, b) -> void:
	var V: Dictionary = g.vic
	if V.is_empty():
		return
	if V.stats.has(owner):
		V.stats[owner].deaths += 1
	if b is Dictionary:
		var seen := {}
		for a in g.units:
			if a.kind == "army" and a.owner != owner and is_same(a.get("battle"), b) and not seen.has(a.owner) and V.stats.has(a.owner):
				seen[a.owner] = true
				V.stats[a.owner].kills += 1


## A war began between att and def.
static func war_begun(g: Game, att: int, def: int) -> void:
	var V: Dictionary = g.vic
	if V.is_empty():
		return
	for o in [att, def]:
		if V.stats.has(o):
			V.stats[o].wars += 1


## The game is won: winners get Victory, everyone else Defeat; why: the card's line.
static func finish(g: Game, winners: Array, why: String) -> void:
	var V: Dictionary = g.vic
	if V.is_empty() or V.over:
		return
	V.over = true
	V.winners = winners.duplicate()
	V.why = why
	for o in players(g):
		V.results[o] = "victory" if winners.has(o) else "defeat"


# --- Capture All Crowns ---

## How many rivals' crowns win, with n players: most of them (8: 4, 7 or 6: 3, 5 or 4: 2), all of them with 3 or 2.
static func crowns_needed(n: int) -> int:
	if n <= 2:
		return 1
	if n == 3:
		return 2
	return n / 2


static func crowns_on(g: Game) -> bool:
	return not g.vic.is_empty() and g.vic.mode == "crowns"


## The crowns player o holds (their own among them, while they have it).
static func crowns_held(g: Game, o: int) -> Array:
	if not crowns_on(g):
		return []
	var out := []
	for c in players(g):
		if int(g.vic.crowns.get(c, -1)) == o:
			out.append(c)
	return out


## How many rivals' crowns player o holds.
static func rival_crowns(g: Game, o: int) -> int:
	return crowns_held(g, o).filter(func(c): return c != o).size()


## The crown's name: "PLAYER Crown".
static func crown_name(g: Game, c: int) -> String:
	return "%s Crown" % str(g.player_info(c).name)


## Winner takes every crown loser holds (a peace at 100 warscore); the game is won once winner holds enough.
static func take_crowns(g: Game, winner: int, loser: int) -> Array:
	var got := crowns_held(g, loser)
	for c in got:
		g.vic.crowns[c] = winner
	_check_crowns(g, winner)
	return got


## Nation o is gone (annexed or fallen): the crowns it held go to by, or back to their own players if no one took it.
static func nation_gone(g: Game, o: int, by: int) -> void:
	if not crowns_on(g) or g.vic.over:
		return
	for c in crowns_held(g, o):
		g.vic.crowns[c] = by if by and by != o else (c if g.alive_nation(c) else by)
	if by:
		_check_crowns(g, by)


static func _check_crowns(g: Game, o: int) -> void:
	var V: Dictionary = g.vic
	if V.over or rival_crowns(g, o) < int(V.need):
		return
	var names := crowns_held(g, o).filter(func(c): return c != o).map(func(c): return crown_name(g, c))
	finish(g, [o], "The %s holds %s." % [str(g.player_info(o).name), _list(names)])


static func _list(xs: Array) -> String:
	if xs.size() <= 1:
		return "".join(xs)
	return ", ".join(xs.slice(0, xs.size() - 1)) + " and " + str(xs[-1])


# --- Treasure Hunt (the quest "treasure", data/quests.json; the players' side runs as any quest) ---

const MAP_PIECES := 9


## A computer's scout dug up relic id (Quests.dug_up): a map piece is kept (computers need no Reliquary); with nine,
## the treasure's own dig site appears in its land; the treasure itself wins.
static func ai_found(g: Game, o: int, id: String) -> void:
	var V: Dictionary = g.vic
	if V.is_empty() or V.mode != "treasure" or V.over:
		return
	if id == "treasure":
		treasure_found(g, o)
		return
	if id != "trmap":
		return
	V.treasure.kept[o] = int(V.treasure.kept.get(o, 0)) + 1
	if int(V.treasure.kept[o]) >= MAP_PIECES and not V.treasure.site.has(o):
		V.treasure.site[o] = Quests.place_prize(g, o, "treasure")
		if g.knows(o):
			g.toast("The %s has pieced together the treasure map!" % str(g.player_info(o).name), true)


## Player o dug up the treasure: the game is won.
static func treasure_found(g: Game, o: int) -> void:
	if g.vic.is_empty() or g.vic.mode != "treasure":
		return
	for p in g.digs.keys():   # (no one else's treasure site stays)
		if str(g.digs[p].item) == "treasure":
			g.digs.erase(p)
	finish(g, [o], "The %s dug up the treasure." % str(g.player_info(o).name))


## Player o's map pieces: in its Reliquaries (a player) or kept (a computer).
static func pieces_of(g: Game, o: int) -> int:
	if g.nations.has(o):
		return int(g.vic.treasure.kept.get(o, 0))
	if g.seats.has(o):
		var st = g.in_seat(o, func(): return Quests.log_of(g, o).get("treasure"))
		if st is Dictionary and int(st.get("part", 1)) == 2:
			return MAP_PIECES
		return Quests.count(g, o, "trmap")
	return 0


static func treasure_on(g: Game) -> bool:
	return not g.vic.is_empty() and g.vic.mode == "treasure" and not g.vic.over


## The map pieces player o holds that a raid can take (in its Reliquaries, or a computer's kept ones).
static func raid_pieces_of(g: Game, o: int) -> int:
	if not treasure_on(g):
		return 0
	if g.nations.has(o):
		return int(g.vic.treasure.kept.get(o, 0))
	return Quests.count(g, o, "trmap")


## A raid at 100 warscore (Dungeons' "raid" peace in a Treasure Hunt): winner takes every map piece loser holds.
static func raid_pieces(g: Game, winner: int, loser: int) -> int:
	var n := raid_pieces_of(g, loser)
	if n <= 0:
		return 0
	if g.nations.has(loser):
		g.vic.treasure.kept[loser] = int(g.vic.treasure.kept[loser]) - n
	else:
		Quests.take(g, loser, "trmap", n)
	if g.nations.has(winner):
		for i in n:
			ai_found(g, winner, "trmap")
	else:
		for i in n:
			Quests.give(g, winner, "trmap", null, g.capital_of(winner))
		Quests.check(g, winner)
	return n


# --- Boss Rush ---

## Boss id fell to player o (Game.boss_slain): when the last one falls, everyone who slew one wins.
static func boss_slain(g: Game, id: String, o: int) -> void:
	var V: Dictionary = g.vic
	if V.is_empty() or V.mode != "boss" or V.over:
		return
	V.boss_kills[id] = o
	if V.bosses.all(func(b): return V.boss_kills.has(b)):
		var who := []
		var parts := []
		for b in V.bosses:
			if not who.has(V.boss_kills[b]):
				who.append(V.boss_kills[b])
			parts.append("the %s slew %s" % [str(g.player_info(V.boss_kills[b]).name), str(GameData.c("BOSSES")[b].name)])
		finish(g, who, "All the bosses are slain: " + "; ".join(parts) + ".")


## The bosses still standing (their armies).
static func bosses_left(g: Game) -> Array:
	return g.units.filter(func(v): return v.get("boss") != null and g.troop_count(v) > 0)


# --- Timed Game ---

## Time's up: every player ranked by provinces (equal provinces share a place); everyone's card shows the ranking.
static func _end_timed(g: Game, V: Dictionary) -> void:
	var rows := []
	for o in players(g):
		rows.append([o, g.provs_of(o).size()])
	rows.sort_custom(func(a, b): return a[1] > b[1] if a[1] != b[1] else a[0] < b[0])
	var place := 0
	for i in rows.size():
		if i == 0 or rows[i][1] != rows[i - 1][1]:
			place = i + 1
		rows[i].append(place)
	V.ranks = rows
	V.over = true
	V.why = "Time's up after %s." % _hours(V.limit)
	V.winners = rows.filter(func(r): return r[2] == 1).map(func(r): return r[0])
	for r in rows:
		V.results[r[0]] = "rank"


static func _hours(s: float) -> String:
	var m := int(s / 60.0)
	if m % 60 == 0:
		return "%d hour%s" % [m / 60, "" if m == 60 else "s"]
	return "%d minutes" % m if m < 120 else "%d hours %d minutes" % [m / 60, m % 60]


## The place word: 1st, 2nd, 3rd, 4th...
static func ordinal(n: int) -> String:
	var s := "th"
	if n % 100 < 11 or n % 100 > 13:
		s = {1: "st", 2: "nd", 3: "rd"}.get(n % 10, "th")
	return "%d%s" % [n, s]


## What the mode's box on the game screen says for player o (the view's; "" when there's nothing to show).
static func status_text(g: Game, o: int) -> String:
	var V: Dictionary = g.vic
	if V.is_empty():
		return ""
	match str(V.mode):
		"timed":
			var left := maxf(0.0, V.limit - g.t)
			return "Timed Game · %d:%02d:%02d left" % [int(left) / 3600, (int(left) / 60) % 60, int(left) % 60]
		"crowns":
			return "Capture All Crowns · %d / %d rival crowns%s" % [rival_crowns(g, o), int(V.need), "" if int(V.crowns.get(o, o)) == o else " · your crown is held by the %s" % str(g.player_info(int(V.crowns[o])).name)]
		"treasure":
			var n := pieces_of(g, o)
			if n >= MAP_PIECES:
				return "Treasure Hunt · the map is whole: dig up the treasure!"
			var lead := n   # 0.40.0: the most anyone has, yours when you lead, on a line of its own
			for x in players(g):
				lead = maxi(lead, pieces_of(g, x))
			return "Treasure Hunt · map pieces %d / %d\nLeading Nation: %d" % [n, MAP_PIECES, lead]
		"boss":
			var n: int = V.boss_kills.size()
			var mine: int = V.boss_kills.values().count(o)
			return "Boss Rush · bosses slain %d / %d%s" % [n, V.bosses.size(), " (you: %d)" % mine if mine > 0 else ""]
	return mode_name(V.mode)
