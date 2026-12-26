extends RefCounted
## 0.29.0: victory conditions (Victory; the Map Settings' Victory choice). Classic keeps no record; Timed Game ranks
## everyone by provinces when the clock runs out; Capture All Crowns (who may declare war, the crowns needed for each
## player count, taking crowns at 100 warscore, a fallen nation's crowns, the win); Boss Rush (the killers win when
## the last boss falls); Treasure Hunt (its quest alone, 17 map pieces, a computer's finds, the treasure wins); every
## player's stats; a save keeps it all; the end card's text.


func run() -> Array:
	var errs := []
	var keep := Game.QUESTS
	Game.QUESTS = true
	_classic(errs)
	_timed(errs)
	_crowns(errs)
	_boss(errs)
	_treasure(errs)
	Game.QUESTS = keep
	return errs


func _game(mode: String, slots := ["moderate", "moderate", "moderate"], extra := {}) -> Game:
	var o := {"victory": mode}
	o.merge(extra)
	var g := Game.new_world("vic3", "havva", slots, "coast", {}, o)
	g.paused = false
	return g


func _classic(errs: Array) -> void:
	var g := _game("classic")
	if not g.vic.is_empty():
		errs.append("classic: a record was kept (%s)" % [g.vic])
	for i in 100:
		g.step_fixed()


func _timed(errs: Array) -> void:
	var g := _game("timed", ["moderate", "moderate"], {"time_limit": 90})
	if g.vic.mode != "timed" or g.vic.limit != 5400.0 or g.vic.stats.size() != 3:
		errs.append("timed: %s" % [g.vic])
	g.vic.limit = g.t + 1.0
	var ai: int = g.ai_ids()[0]
	var p: int = g.provs_of(ai)[0]
	for q in g.all_nbr[p]:
		var qq: int = q if q is int else q.q
		if g.nation_of(qq) == 0 and g.buildings.get(qq) == null:
			g.buildings[qq] = {"stage": 0, "born": -10, "owner": ai}
			break
	for i in 40:
		g.step_fixed()
	var V: Dictionary = g.vic
	if not V.over or V.ranks.size() != 3 or V.ranks[0][0] != ai or V.ranks[0][2] != 1 or V.results.values().any(func(r): return r != "rank"):
		errs.append("timed: the end %s / %s" % [V.ranks, V.results])
	if V.ranks[1][2] != 2 or V.ranks[2][2] != 2:
		errs.append("timed: equal provinces don't share a place: %s" % [V.ranks])
	if Victory.ordinal(1) != "1st" or Victory.ordinal(2) != "2nd" or Victory.ordinal(3) != "3rd" or Victory.ordinal(11) != "11th" or Victory.ordinal(22) != "22nd":
		errs.append("timed: place words")
	var h := Game.load_text(g.save_text())
	if h.vic.ranks != V.ranks or h.vic.results != V.results or h.checksum() != g.checksum():
		errs.append("timed: a save doesn't keep the result")


func _crowns(errs: Array) -> void:
	var want := {2: 1, 3: 2, 4: 2, 5: 2, 6: 3, 7: 3, 8: 4}
	for n in want:
		if Victory.crowns_needed(n) != want[n]:
			errs.append("crowns: %d players need %d, not %d" % [n, Victory.crowns_needed(n), want[n]])
	var g := _game("crowns", ["moderate", "moderate", "moderate", "moderate"])
	var P := Victory.players(g)
	if P.size() != 5 or g.vic.need != 2 or P.any(func(o): return Victory.crowns_held(g, o) != [o]):
		errs.append("crowns: the start %s, need %s" % [g.vic.get("crowns"), g.vic.get("need")])
	if Quests.reliquaries(g, Game.HOST).size() != 1:
		errs.append("crowns: Player 1 has no Reliquary at the start")
	var a: int = g.ai_ids()[0]
	var b: int = g.ai_ids()[1]
	var c: int = g.ai_ids()[2]
	if g.nations_border(Game.HOST, a) == false and g.declare_why(Game.HOST, a).contains("border"):
		errs.append("crowns: war only on a neighbour (%s)" % g.declare_why(Game.HOST, a))
	# a war won at 100 warscore: the crowns, not provinces
	g.stock.gold = 5000
	var w = g.declare_war(Game.HOST, a)
	if w == null:
		errs.append("crowns: Player 1 couldn't declare war (%s)" % g.declare_why(Game.HOST, a))
		return
	if g.peace_check(w, "crowns") == "":
		errs.append("crowns: crowns could be taken at 0 warscore")
	var n0 := g.provs_of(a).size()
	g.make_peace(w, Game.HOST, {"kind": "crowns"})
	if Victory.crowns_held(g, Game.HOST) != [Game.HOST, a] or g.provs_of(a).size() != n0 or g.vic.over:
		errs.append("crowns: after the peace %s" % [g.vic.crowns])
	# b takes everything Player 1 holds (two crowns), then c's: b wins (2 rival crowns of 5 players... needs 2)
	Victory.take_crowns(g, b, Game.HOST)
	if Victory.crowns_held(g, b).size() != 3 or not g.vic.over or g.vic.winners != [b]:
		errs.append("crowns: b holds %s, over %s, winners %s" % [Victory.crowns_held(g, b), g.vic.over, g.vic.winners])
	if g.vic.results[Game.HOST] != "defeat" or g.vic.results[b] != "victory":
		errs.append("crowns: results %s" % [g.vic.results])
	# a nation that falls: its crowns go to whoever took it
	var g2 := _game("crowns", ["moderate", "moderate"])
	var x: int = g2.ai_ids()[0]
	var y: int = g2.ai_ids()[1]
	g2.kill_nation(x, y)
	if int(g2.vic.crowns[x]) != y:
		errs.append("crowns: a fallen nation's crown went to %s" % g2.vic.crowns[x])
	if g2.vic.over:
		errs.append("crowns: 3 players, one rival crown won")
	Victory.take_crowns(g2, y, Game.HOST)
	if not g2.vic.over or g2.vic.winners != [y]:
		errs.append("crowns: 3 players, both rival crowns didn't win (%s)" % [g2.vic.get("winners")])
	var h := Game.load_text(g.save_text())
	if h.vic.get("crowns") != g.vic.crowns or h.vic.winners != g.vic.winners:
		errs.append("crowns: a save doesn't keep the crowns")
	var cr = Art.crown_texture(str(g.player_info(a).color))
	if cr == null or cr.get_width() < 8 or cr.get_width() != cr.get_height():
		errs.append("crowns: no crown icon")


func _boss(errs: Array) -> void:
	var g := _game("boss")
	var V: Dictionary = g.vic
	if V.bosses.size() != 3 or Victory.bosses_left(g).size() != 3:
		errs.append("boss: %s bosses" % [V.get("bosses")])
		return
	var ai: int = g.ai_ids()[0]
	Victory.boss_slain(g, V.bosses[0], Game.HOST)
	Victory.boss_slain(g, V.bosses[1], ai)
	if V.over or not Victory.status_text(g, Game.HOST).contains("2 / 3"):
		errs.append("boss: over after two (%s)" % Victory.status_text(g, Game.HOST))
	Victory.boss_slain(g, V.bosses[2], ai)
	if not V.over or V.winners != [Game.HOST, ai] or V.results[Game.HOST] != "victory" or V.results[g.ai_ids()[1]] != "defeat":
		errs.append("boss: %s %s" % [V.winners, V.results])
	# a computer strong enough goes for a boss: it gathers, then goes in
	var g2 := _game("boss", ["difficult"])
	var N: Dictionary = g2.nations[g2.ai_ids()[0]]
	var T := Ai.boss_target(g2, N)
	if T.is_empty() or T.need <= 0:
		errs.append("boss: no target for a computer")
		return
	var P := Ai.plan(g2, N)
	if P.powerGoal < T.need * 10 and P.powerGoal != INF:
		errs.append("boss: the computer doesn't train for it (goal %s, need %s)" % [P.powerGoal, T.need * 10])
	Scenario.place_troops(g2, N.id, T.stage, {N.design.inf: int(T.need / 4.0)})
	var army = g2.units.filter(func(v): return v.kind == "army" and v.owner == N.id and v.prov == T.stage)[0]
	if g2.raw_strength([army]) >= T.need and Ai.victory_goal(g2, N, army) != T.prov:
		errs.append("boss: a strong army at the gathering place doesn't go in")


func _treasure(errs: Array) -> void:
	var g := _game("treasure")
	var pieces := g.digs.values().filter(func(d): return str(d.item) == "trmap").size()
	if g.quest_pick != ["treasure"] or pieces != 17 or g.digs.values().any(func(d): return str(d.item) != "trmap" and not d.get("cache", false)) or g.star_next >= 0:
		errs.append("treasure: quests %s, %d pieces, stars %s" % [g.quest_pick, pieces, g.star_next])
	if Quests.icon_of("trmap") != "jmap" or QuestLogWindow.item_tex("trmap") == null:
		errs.append("treasure: the map piece's icon")
	var ai: int = g.ai_ids()[0]
	for i in 8:
		Victory.ai_found(g, ai, "trmap")
	if g.vic.treasure.site.has(ai) or Victory.pieces_of(g, ai) != 8:
		errs.append("treasure: 8 pieces %s" % [g.vic.treasure])
	Victory.ai_found(g, ai, "trmap")
	var site: int = int(g.vic.treasure.site.get(ai, -1))
	if site < 0 or g.nation_of(site) != ai or str(g.digs.get(site, {}).get("item")) != "treasure" or int(g.digs[site].only) != ai:
		errs.append("treasure: no treasure site after 9 (%s)" % [g.vic.treasure])
	# the computer's scout digs it up: the computer wins
	var N: Dictionary = g.nations[ai]
	var wf = g.units.filter(func(u): return u.owner == ai and u.kind == g.WAYFINDER)[0]
	wf.prov = site
	wf.moving = false
	if not Quests._ai_dig_ok(g, N, site, g.digs[site]):
		errs.append("treasure: the computer may not dig its treasure")
	Quests.dug_up(g, wf, site)
	if not g.vic.over or g.vic.winners != [ai] or g.vic.results[Game.HOST] != "defeat":
		errs.append("treasure: %s" % [g.vic])
	# Player 1 with nine pieces in the Reliquary: the quest's second part, then the treasure wins
	var g2 := _game("treasure")
	for i in 9:
		Quests.deposit(g2, Game.HOST, "trmap")
	Quests.check(g2, Game.HOST)
	var st: Dictionary = Quests.log_of(g2, Game.HOST).get("treasure", {})
	if int(st.get("part", 0)) != 2 or int(st.get("site", -1)) < 0 or Victory.pieces_of(g2, Game.HOST) != 9:
		errs.append("treasure: Player 1's quest %s" % [st])
		return
	Quests.deposit(g2, Game.HOST, "treasure")
	Quests.check(g2, Game.HOST)
	if not g2.vic.over or g2.vic.winners != [Game.HOST]:
		errs.append("treasure: Player 1's treasure didn't win (%s)" % [g2.vic.get("winners")])
	var h := Game.load_text(g2.save_text())
	if h.vic.winners != [Game.HOST] or h.checksum() != g2.checksum():
		errs.append("treasure: a save doesn't keep the result")
	_raid(errs)


## 0.29.1: a Treasure Hunt raid needs 100 warscore and takes every map piece the loser holds.
func _raid(errs: Array) -> void:
	var g := _game("treasure")
	var ai: int = g.ai_ids()[0]
	for i in 5:
		Victory.ai_found(g, ai, "trmap")
	for i in 3:
		Quests.deposit(g, Game.HOST, "trmap")
	var w = g.new_war(Game.HOST, ai, null)   # (a war between neighbours or not: the raid is what's tested)
	if not g.peace_check(w, "raid").contains("100"):
		errs.append("raid: allowed below 100 warscore (%s)" % g.peace_check(w, "raid"))
	g.add_score(w, Game.HOST, 100.0)
	if g.peace_check(w, "raid") != "":
		errs.append("raid: refused at 100 warscore (%s)" % g.peace_check(w, "raid"))
	g.make_peace(w, Game.HOST, {"kind": "raid"})
	if Victory.raid_pieces_of(g, ai) != 0 or Quests.count(g, Game.HOST, "trmap") != 8:
		errs.append("raid: Player 1 has %d pieces, the computer %d" % [Quests.count(g, Game.HOST, "trmap"), Victory.raid_pieces_of(g, ai)])
	# a computer raiding Player 1 gets them all, and nine pieces give it its treasure site
	var b: int = g.ai_ids()[1]
	Victory.ai_found(g, b, "trmap")
	Victory.raid_pieces(g, b, Game.HOST)
	if Victory.raid_pieces_of(g, b) != 9 or not g.vic.treasure.site.has(b) or Quests.count(g, Game.HOST, "trmap") != 0:
		errs.append("raid: the computer has %d pieces, site %s" % [Victory.raid_pieces_of(g, b), g.vic.treasure.site])
