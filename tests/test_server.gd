extends RefCounted
## The dedicated server (MpServer, docs/SERVER.md) over a real connection on this computer: the first player to join
## hosts the game; an optional password keeps others out; the host starts the game on the server and every copy
## stays in step; the host saves it on the server; a player who drops out is put to the host (wait, or the computer);
## the host removes a player from the lobby; when the host leaves, the next player hosts; an observer watches the
## game in step without holding it up or giving orders; when no player is left the game ends and the server starts a
## new lobby (0.19.3). Then a second server
## finds the interrupted game's autosave, offers it in the lobby, and the players pick their nations from it.
## Also the shared setup (MpSetup) a player hosting from their own copy uses: saving and loading with picks.

const PORT := 24611
const DIR := "user://test_server_saves"

var srv: MpServer
var clients := []          # NetSession
var L := {}                # session -> Lockstep (once the game reached them)
var got := {}              # session -> [message] (what the server told them, beyond the lockstep's own)
var quit_code := -99


func run() -> Array:
	var errs := []
	_wipe()
	errs.append_array(_setup_saves())
	errs.append_array(_debug_rules())
	errs.append_array(_near())
	errs.append_array(_map_ranges())
	errs.append_array(_server_game())
	errs.append_array(_resume())
	_wipe()
	return errs


# --- MpSetup: a host's own saves, picks and loading -----------------------------------------------------------
func _setup_saves() -> Array:
	var errs := []
	var g := Game.new_world("moss", "cormac", ["human", "moderate"], "center", {}, {}, {"name": "Hosts"}, "realm", [], {0: {"nation": {"name": "Ann's Bog"}, "race": "swamp"}})
	var ids := g.seat_ids()
	g.seat_names = {ids[0]: "Host", ids[1]: "Ann"}
	var nm := MpSetup.write_save(DIR, g)
	if nm == "" or MpSetup.read_save(DIR, nm) == "":
		return ["setup: a save was not written"]
	if MpSetup.read_save(DIR, "../" + nm) != "":
		errs.append("setup: a save name could reach outside the folder")
	var list := MpSetup.list_saves(DIR)
	if list.size() != 1 or not str(list[0].desc).contains("Ann's Bog"):
		errs.append("setup: the saves list is wrong: %s" % [list])
	var seats := MpSetup.save_seats(g)
	if seats.size() != 2 or int(seats[0].id) != Game.HOST:
		errs.append("setup: the save's nations are wrong: %s" % [seats])
	var players := {1: {"name": "Ann"}, 5: {"name": "Cy"}}
	var guess := MpSetup.guess_picks(seats, players)
	if guess.get(1) != ids[1] or guess.has(5):
		errs.append("setup: picks weren't guessed by name: %s" % [guess])
	if MpSetup.picks_why(seats, {1: ids[1], 5: ids[1]}, players) == "":
		errs.append("setup: two players could pick the same nation")
	if not MpSetup.picks_why(seats, {1: ids[1], 5: 0}, players).contains("Cy"):
		errs.append("setup: a player without a nation could start")
	if not MpSetup.picks_why(seats, {1: ids[1]}, {1: {"name": "Ann"}}).contains("first nation"):
		errs.append("setup: the first nation could be left without a player")
	var made := MpSetup.load_game(MpSetup.read_save(DIR, nm), {1: ids[1], 5: ids[0]}, players)
	if made.is_empty() or made[1].get(1) != ids[1] or made[1].get(5) != ids[0] or made[0].seat_names.get(ids[0]) != "Cy":
		errs.append("setup: a saved game didn't load with the picks")
	var made2 := MpSetup.load_game(MpSetup.read_save(DIR, nm), {5: ids[0]}, {5: {"name": "Cy"}})
	if made2.is_empty() or made2[0].seats.has(ids[1]) or not made2[0].nations.has(ids[1]):
		errs.append("setup: a nation nobody picked was not handed to the computer")
	MpSetup.delete_save(DIR, nm)
	# a player hosting from their own copy removes someone too
	var h := NetSession.new("Host", {})
	h.host(PORT + 5, false)
	var al := NetSession.new("Al", {})
	al.join("127.0.0.1:%d" % (PORT + 5))
	var gone := []
	al.closed.connect(func(why): gone.append(why))
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 4000 and h.players.size() < 2:
		h.poll(0.01); al.poll(0.01); OS.delay_msec(2)
	h.kick(al.my_id)
	h.kick(1)
	t0 = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 4000 and gone.is_empty():
		h.poll(0.01)
		if al.peer != null:
			al.poll(0.01)
		OS.delay_msec(2)
	if gone.is_empty() or h.players.size() != 1 or not h.players.has(1):
		errs.append("host: removing a player from the lobby didn't work (%s, %d players)" % [gone, h.players.size()])
	h.leave()
	return errs


# --- Starting positions and Spawn near players (0.19.3) ----------------------------------------------------------
func _near() -> Array:
	var errs := []
	var was := Game.SPAWN19
	Game.SPAWN19 = true
	var players := {1: {"name": "Host", "nation": {"race": "realm", "color": 0}}, 5: {"name": "Ann", "nation": {"race": "realm", "color": 1}},
		6: {"name": "Bo", "nation": {"race": "wood", "color": 2}}}
	for sd in ["ember-oak-12", "moss-fern-40", "river-stone-7"]:
		for near in [true, false]:
			var o := {"seed": sd, "slots": ["moderate", "moderate", "moderate", "moderate", "moderate", "closed", "closed"], "races": [], "start": "center", "map": {}, "near": near}
			var g: Game = MpSetup.new_game(o, players, 1)[0]
			var humans: Array = g.seat_ids()
			var ais: Array = g.nations.keys()
			if humans.size() != 3 or ais.size() != 3:
				errs.append("spawn (%s): %d players, %d computer nations" % [sd, humans.size(), ais.size()])
				continue
			var host: int = g.capital_of(Game.HOST)
			if not (g.G.provs[host].coastal or g.all_nbr[host].any(func(q): return g.G.provs[int(q)].coastal)):
				errs.append("spawn (%s): the first capital isn't on or next to the coast" % sd)
			var caps := {}
			for x in humans + ais:
				caps[x] = g.capital_of(x)
			var order: Array = humans + ais   # (the order they were placed in: the first player, the others, the computers)
			for ia in order.size():   # nobody starts among an earlier capital's 24 provinces (itself and its 23 nearest)
				var a: int = order[ia]
				var d: Array = g.hops_list(caps[a], g.all_nbr)
				for b in order.slice(ia + 1):
					var le := range(d.size()).filter(func(i): return d[i] <= d[caps[b]]).size()
					if le <= Game.SPAWN_GAP:
						errs.append("spawn (%s, near %s): nation %d starts among the %d provinces nearest nation %d (%d apart)" % [sd, near, b, Game.SPAWN_GAP, a, d[caps[b]]])
			if near:
				for a in humans:
					var d: Array = g.hops_list(caps[a], g.all_nbr)
					for b in humans:
						if b != a:
							for c in ais:
								if d[caps[c]] + g.hops_list(caps[c], g.all_nbr)[caps[b]] <= d[caps[b]] + 1:
									errs.append("spawn (%s): computer nation %d starts between players %d and %d" % [sd, c, a, b])
			var again: Game = MpSetup.new_game(o, players, 1)[0]
			if (humans + ais).any(func(x): return again.capital_of(x) != caps[x]):
				errs.append("spawn (%s): the same seed placed the nations differently" % sd)
	# fewer than 3 computer nations: no Spawn near players
	var g3: Game = Game.new_world("ember-oak-12", "", ["human", "moderate", "moderate", "closed", "closed", "closed", "closed"], "center", {}, {}, {}, "realm", [], {0: {"race": "realm"}}, true)
	if g3.spawn_near:
		errs.append("spawn: near on with only 2 computer nations")
	Game.SPAWN19 = was
	return errs


# --- Map Settings ranges and lakes (0.19.3) -----------------------------------------------------------------------
func _map_ranges() -> Array:
	var errs := []
	var seen := {}
	for i in 40:
		var o := Game.roll_map("seed-%d" % i, {"shape": "classic", "pens_min": 1, "pens_max": 3, "coves_min": 2, "coves_max": 2, "trees_min": 3, "trees_max": 5, "lakes_min": 0, "lakes_max": 5})
		for k in Game.MAP_KEYS:
			if o.has(k + "_min") or o.has(k + "_max"):
				errs.append("ranges: %s's range left in the options" % k)
		if o.pens < 1 or o.pens > 3 or o.coves != 2 or o.trees != 0 or not [0, 1, 2].has(int(o.get("tl", -1))) or o.lakes < 0 or o.lakes > 5:
			errs.append("ranges: a value outside its range: %s" % [o])
		seen[o.lakes] = true
		if Game.roll_map("seed-%d" % i, {"lakes_min": 0, "lakes_max": 5}).lakes != o.lakes:
			errs.append("ranges: the same seed drew a different number of lakes")
	if seen.size() < 4:
		errs.append("ranges: lakes hardly vary (%s)" % [seen.keys()])
	if Game.map_opts_of(Game.map_mode({"shape": "classic", "pens": 2, "coves": 2, "trees": 0, "lakes": 4})).lakes != 4:
		errs.append("ranges: the number of lakes isn't kept in a save's map")
	# Trees: More and Lots turn a fifth of the ruin (Lots: and of the mountain) borders into tree lines; nothing else
	var styles := func(w: Dictionary) -> Dictionary:
		var c := {}
		for e in w.edges:
			if not e.open:
				c[e.get("style")] = int(c.get(e.get("style"), 0)) + 1
		return c
	var w0 := RealmGen.generate_world("moss-fern-40", {"lakes": 2}, true)
	var c0: Dictionary = styles.call(w0)
	for lv in [1, 2]:
		var o2 := Game.roll_map("x", {"trees_min": 3 + lv, "trees_max": 3 + lv})
		var w2 := RealmGen.generate_world("moss-fern-40", {"lakes": 2, "trees": o2.trees, "tl": o2.tl}, true)
		var c2: Dictionary = styles.call(w2)
		var ru := int(c0.get("ruins", 0)) - int(c2.get("ruins", 0))
		var mo := int(c0.get("mountains", 0)) - int(c2.get("mountains", 0))
		var ru_ok := absi(ru - int(round(int(c0.get("ruins", 0)) * 0.2))) <= 1
		var mo_ok := mo == 0 if lv == 1 else mo > 0 and mo <= int(round(int(c0.get("mountains", 0)) * 0.2))   # (not Death Mountain's)
		if w2.provinces.map(func(p): return p.terrain) != w0.provinces.map(func(p): return p.terrain) or not ru_ok or not mo_ok \
				or int(c2.get("trees", 0)) != int(c0.get("trees", 0)) + ru + mo:
			errs.append("trees: level %d changed %s into %s" % [lv, c0, c2])
		if Game.map_opts_of(Game.map_mode(Game.roll_map("x", {"trees_min": 3 + lv, "trees_max": 3 + lv}))).get("tl", 0) != lv:
			errs.append("trees: level %d isn't kept in a save's map" % lv)
	for n in [0, 5]:
		var w := RealmGen.generate_world("moss-fern-40", {"lakes": n}, true)
		if w.is_empty() or w.lakes.size() != n or w.lakes.any(func(l): return int(l.cells) < 2 or int(l.cells) > 3):
			errs.append("lakes: asked for %d, got %s" % [n, w.get("lakes", []).map(func(l): return l.cells)])
	return errs


# --- Settings → Debug in a multiplayer game ----------------------------------------------------------------------
func _debug_rules() -> Array:
	var errs := []
	var g := Game.new_world("fern", "cormac", ["human", "moderate"], "center", {}, {}, {"name": "Hosts"}, "realm", [], {0: {"nation": {"name": "Bog"}, "race": "swamp", "leader": "glurg"}})
	var ids := g.seat_ids()
	var a: int = ids[0]
	var b: int = ids[1]
	# not allowed: nobody's debug order does anything, the host's neither
	g.debug_ok = false
	var gold: int = g.in_seat(b, func(): return int(g.stock.gold))
	g.apply({"player": a, "type": "debug_resources", "args": []})
	if g.in_seat(b, func(): return int(g.stock.gold)) != gold or g.debug_cap != 0:
		errs.append("debug: it worked in a game whose lobby didn't allow it")
	g.debug_ok = true
	# +2000: every player; reveal: every player's fog
	var ga: int = g.in_seat(a, func(): return int(g.stock.gold))
	g.apply({"player": b, "type": "debug_resources", "args": []})
	if g.in_seat(a, func(): return int(g.stock.gold)) != ga + 2000 or g.in_seat(b, func(): return int(g.stock.gold)) != gold + 2000:
		errs.append("debug: +2000 didn't go to every player")
	g.apply({"player": b, "type": "debug_reveal", "args": [true]})
	for o in ids:
		if g.in_seat(o, func(): return g.visible.size()) < g.G.provs.size():
			errs.append("debug: the map wasn't revealed to nation %d" % o)
	# every technology: only the player who asked, in the school they chose
	var sw_schools: Array = g.in_seat(b, func(): return g.debug_schools())
	if not sw_schools.has("pyro") or sw_schools.has("life"):
		errs.append("debug: the Swampling's schools are wrong: %s" % [sw_schools])
	var a_gov: int = g.in_seat(a, func(): return g.tech.gov.done.size())
	g.apply({"player": b, "type": "debug_all_tech", "args": ["pyro"]})
	if g.in_seat(b, func(): return g.current_school()) != "pyro":
		errs.append("debug: the chosen school wasn't taken (%s)" % g.in_seat(b, func(): return g.current_school()))
	if g.in_seat(a, func(): return g.tech.gov.done.size()) != a_gov or g.in_seat(a, func(): return g.current_school()) != null:
		errs.append("debug: every technology reached a player who didn't ask")
	g.apply({"player": a, "type": "debug_all_tech", "args": ["pyro"]})   # (not a Realmling school: the first open one)
	if not g.in_seat(a, func(): return g.current_school()) in ["life", "death", "arcane"]:
		errs.append("debug: a school the race can't take was given")
	if g.in_seat(a, func(): return g.debug_schools()).size() != 1:
		errs.append("debug: a player with a school could choose another")
	# the lobby's switch: only the host's counts, and it reaches the players
	var h := NetSession.new("Host", {})
	h.host(PORT + 6, false)
	var al := NetSession.new("Al", {})
	al.join("127.0.0.1:%d" % (PORT + 6))
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 4000 and h.players.size() < 2:
		h.poll(0.01); al.poll(0.01); OS.delay_msec(2)
	al.set_debug(true)
	h.set_debug(true)
	t0 = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 2000 and not al.debug_ok:
		h.poll(0.01); al.poll(0.01); OS.delay_msec(2)
	if not al.debug_ok:
		errs.append("debug: the host's Allows Debug didn't reach the players")
	al.leave()
	h.leave()
	return errs


# --- a game on the server ----------------------------------------------------------------------------------------
func _server_game() -> Array:
	var errs := []
	srv = MpServer.new()
	srv.on_quit = func(c): quit_code = c
	if srv.start(["--port=%d" % PORT, "--saves=" + DIR]) != "":
		return ["server: it didn't start"]
	if not srv.net.dedicated or not srv.net.players.is_empty():
		errs.append("server: it has a player of its own")
	var ann := _client("Ann", {"race": "realm", "color": 0, "nation": "Ann's Realm"})
	_run(func(): return ann.joined and srv.net.players.size() == 1 and ann.leader == ann.my_id, 4.0)
	if not ann.is_leader():
		return errs + ["server: the first player to join doesn't host the game"]
	var bo := _client("Bo", {"race": "swamp", "color": 1, "nation": "Bo's Bog"})
	var cy := _client("Cy", {"race": "wood", "color": 2, "nation": "Cy's Wood"})
	_run(func(): return srv.net.players.size() == 3 and bo.joined and cy.joined and bo.players.size() == 3, 4.0)
	if bo.is_leader() or cy.is_leader() or srv.net.leader != ann.my_id:
		errs.append("server: someone else hosts the game")
	# a password: newcomers need it
	ann.set_password("moss")
	_run(func(): return srv.net.password == "moss", 2.0)
	var dee := _client("Dee", {"race": "realm", "color": 3})
	var shut := []
	dee.closed.connect(func(why): shut.append(why))
	_run(func(): return not shut.is_empty(), 4.0)
	if shut.is_empty() or not str(shut[0]).contains("password"):
		errs.append("server: a player without the password got in (%s)" % [shut])
	clients.erase(dee)
	var dee2 := _client("Dee", {"race": "realm", "color": 3}, "moss")
	_run(func(): return dee2.joined and srv.net.players.size() == 4, 4.0)
	if srv.net.players.size() != 4:
		errs.append("server: the password didn't let Dee in")
	# kicking: only the host may; Dee is told, is gone, and can't come back under that name
	bo.send_to(1, {"t": "lkick", "id": cy.my_id})
	_run(func(): return false, 0.3)
	if not srv.net.players.has(cy.my_id):
		errs.append("server: a player who isn't hosting removed someone")
	var kicked := []
	dee2.closed.connect(func(why): kicked.append(why))
	ann.kick(dee2.my_id)
	_run(func(): return not kicked.is_empty() and srv.net.players.size() == 3 and ann.players.size() == 3, 5.0)
	if kicked.is_empty() or not str(kicked[0]).contains("removed"):
		errs.append("server: Dee wasn't told she was removed (%s)" % [kicked])
	if srv.net.players.size() != 3:
		errs.append("server: Dee is still in the lobby after the host removed her")
	clients.erase(dee2)
	var dee3 := _client("Dee", {"race": "realm", "color": 3}, "moss")
	var back := []
	dee3.closed.connect(func(why): back.append(why))
	_run(func(): return not back.is_empty() or srv.net.players.size() == 4, 4.0)
	if srv.net.players.size() != 3 or back.is_empty():
		errs.append("server: Dee came back after being removed")
	clients.erase(dee3)
	ann.kick(ann.my_id)
	_run(func(): return false, 0.3)
	if not srv.net.players.has(ann.my_id):
		errs.append("server: the host removed themself")
	# only the host chooses: Bo's choices are ignored
	bo.send_to(1, {"t": "lset", "text": "Bo's island", "terms": "x"})
	bo.send_to(1, {"t": "ldebug", "on": true})
	ann.set_debug(true)
	ann.lead_info("Island: Classic, seed pine.", "pine")
	_run(func(): return bo.lobby_info == "Island: Classic, seed pine.", 3.0)
	if bo.lobby_info != "Island: Classic, seed pine.":
		errs.append("server: the host's choices didn't reach the players (%s)" % bo.lobby_info)
	# start: not before everyone is ready
	var o := {"seed": "pine", "slots": ["moderate", "moderate", "moderate", "closed", "closed", "closed", "closed"], "races": [], "start": "center", "map": {}}
	ann.send_to(1, {"t": "lstart", "o": o})
	_run(func(): return _heard(ann, "lnote") != {}, 3.0)
	if srv.lock != null or not str(_heard(ann, "lnote").get("text", "")).contains("ready"):
		errs.append("server: the game started before everyone was ready")
	bo.set_ready(true)
	cy.set_ready(true)
	_run(func(): return srv.net.all_ready(), 3.0)
	ann.send_to(1, {"t": "lstart", "o": o})
	_run(func(): return srv.lock != null and srv.lock.started and clients.all(func(c): return L.has(c) and L[c].game != null), 40.0)
	if srv.lock == null or not srv.lock.started:
		return errs + ["server: the game never started for everyone"]
	var hl: Lockstep = srv.lock
	if not hl.game.debug_ok or not L[bo].game.debug_ok:
		errs.append("server: the host's Allows Debug didn't reach the game")
	if L[ann].me != Game.HOST or L[bo].me == Game.HOST or L[bo].me == L[cy].me:
		errs.append("server: the nations went to the wrong players (host %d, Bo %d, Cy %d)" % [L[ann].me, L[bo].me, L[cy].me])
	# 0.19.7: a multiplayer game starts paused, and any player may start it (here Bo, who isn't hosting)
	if not hl.game.paused or not L[bo].game.paused:
		errs.append("server: the game didn't start paused")
	L[bo].game.do("set_paused", [false])
	_run(func(): return not hl.game.paused, 5.0)
	if hl.game.paused:
		errs.append("server: a player couldn't start the paused game")
	# orders from every player, in step
	_run(func(): return hl.step >= 40, 10.0)
	for c in clients:
		var G0: Game = L[c].game
		G0.do("train", ["capital", G0.capital, G0.trainable("capital", G0.capital)[0]])
	_run(func(): return hl.step >= 300, 30.0)
	_settle()
	for c in clients:
		var oo: int = L[c].me
		if hl.game.seats[oo].queues.values().all(func(q): return q.is_empty()) and hl.game.units.filter(func(u): return u.owner == oo).size() < 2:
			errs.append("server: %s's order never arrived" % c.my_name)
	errs.append_array(_same("after the first orders"))
	# 0.19.3: an observer joins the game in progress: the game reaches them, they stay in step, play no nation
	var wes := _client("Wes", {}, "moss", PORT, true)
	_run(func(): return L.has(wes) and L[wes].game != null and L[wes].step >= hl.step - 5, 10.0)
	if not L.has(wes) or L[wes].game == null:
		errs.append("observer: the game never reached the observer")
	else:
		var wl: Lockstep = L[wes]
		if not wl.observer or not wl.game.spectator or wl.me != 0:
			errs.append("observer: the observer's copy isn't an observer's (me %d)" % wl.me)
		if hl.seat_of.has(wes.my_id) or srv.net.playing_count() != 3:
			errs.append("observer: the observer was given a nation, or counted as a player")
		var n_cmds := hl.pending.size()
		wl.game.do("set_paused", [true])
		_run(func(): return false, 0.3)
		if hl.game.paused:
			errs.append("observer: an observer's order paused the game")
		wl.game.spy_view()
		if wl.game.explored.size() != wl.game.G.provs.size():
			errs.append("observer: the observer doesn't see the whole map (%d of %d)" % [wl.game.explored.size(), wl.game.G.provs.size()])
		wl.game.spy_end()
		if wl.game.seats[Game.HOST].explored.size() == wl.game.G.provs.size() and hl.game.seats[Game.HOST].explored.size() != wl.game.G.provs.size():
			errs.append("observer: the observer's view changed the game")
		var rows := ObserverPanel.rows_of(wl.game, wes)
		if rows.size() != 3 or rows.any(func(r): return str(r[3]) == "–"):
			errs.append("observer: the players' window is wrong: %s" % [rows])
		if n_cmds < 0:
			pass
	# the host saves on the server; a player who isn't hosting can't
	var before := MpSetup.list_saves(DIR).size()
	bo.send_to(1, {"t": "save_now"})
	ann.send_to(1, {"t": "save_now"})
	_run(func(): return MpSetup.list_saves(DIR).size() > before, 5.0)
	if MpSetup.list_saves(DIR).size() != before + 1:
		errs.append("server: the host's save wasn't kept (or Bo's was): %d saves, had %d" % [MpSetup.list_saves(DIR).size(), before])
	if MpSetup.read_save(DIR, MpSetup.AUTOSAVE) == "":
		errs.append("server: no autosave of the game in progress")
	# Bo drops out: the host is asked, and hands his nation to the computer
	var bo_nation: int = L[bo].me
	bo.leave()
	L.erase(bo)
	clients.erase(bo)
	_run(func(): return _heard(ann, "ask_drop") != {}, 25.0)
	var ask := _heard(ann, "ask_drop")
	if ask.is_empty() or int(ask.o) != bo_nation or not ask.can_ai:
		errs.append("server: the host wasn't asked about Bo (%s)" % [ask])
	else:
		ann.send_to(1, {"t": "hand_over", "o": bo_nation})
		_run(func(): return hl.game.nations.has(bo_nation) and L[ann].game.nations.has(bo_nation), 5.0)
		if not hl.game.nations.has(bo_nation):
			errs.append("server: Bo's nation wasn't handed to the computer")
	L[ann].game.do("set_paused", [false])
	_run(func(): return not hl.game.paused and hl.step >= 500, 15.0)
	_settle()
	errs.append_array(_same("after the hand-over"))
	# the host leaves: Cy hosts now, and is asked about Ann's nation (it can only wait)
	var keep := MpSetup.read_save(DIR, MpSetup.AUTOSAVE)
	got[cy] = []
	ann.leave()
	L.erase(ann)
	clients.erase(ann)
	_run(func(): return srv.net.leader == cy.my_id and cy.is_leader() and _heard(cy, "ask_drop") != {}, 25.0)
	if srv.net.leader != cy.my_id or not cy.is_leader():
		errs.append("server: nobody took over hosting when Ann left")
	var ask2 := _heard(cy, "ask_drop")
	if ask2.is_empty() or int(ask2.o) != Game.HOST or ask2.can_ai:
		errs.append("server: the new host wasn't asked about Ann's nation, or could hand it to the computer (%s)" % [ask2])
	# 0.19.3: no "End the game" any more: when the last player leaves, the game is over. The observer is told, a
	# last save is kept, the autosave goes, and the server starts a new lobby.
	var ends := []
	if L.has(wes):
		L[wes].ended.connect(func(why): ends.append(why))
	var n_saves := MpSetup.list_saves(DIR).size()
	srv.idle_reset = 1.0
	cy.leave()
	L.erase(cy)
	clients.erase(cy)
	_run(func(): return srv.restarts > 0, 15.0)
	if ends.is_empty() or not str(ends[0]).contains("No player"):
		errs.append("server: the observer wasn't told the game ended (%s)" % [ends])
	if srv.restarts != 1 or srv.net == null or srv.lock != null or not srv.net.players.is_empty() or quit_code != -99:
		errs.append("server: no fresh lobby when no player was left (restarts %d, quit %d)" % [srv.restarts, quit_code])
	if MpSetup.read_save(DIR, MpSetup.AUTOSAVE) != "":
		errs.append("server: the finished game's autosave was kept (a restart would offer it again)")
	if MpSetup.list_saves(DIR).size() != n_saves:   # (the autosave went, a last save came)
		errs.append("server: the finished game wasn't kept")
	srv.stop()
	for c in clients:
		c.leave()
	clients.clear()
	L.clear()
	# (for the next part: as if the server had crashed in the middle of the game)
	var f := FileAccess.open("%s/%s.json" % [DIR, MpSetup.AUTOSAVE], FileAccess.WRITE)
	f.store_string(keep)
	f.close()
	return errs


# --- a restarted server offers the interrupted game; the players pick their nations from it ------------------------
func _resume() -> Array:
	var errs := []
	quit_code = -99
	srv = MpServer.new()
	srv.on_quit = func(c): quit_code = c
	if srv.start(["--port=%d" % (PORT + 1), "--saves=" + DIR, "--password=fern"]) != "":
		return ["resume: the server didn't start"]
	if srv.net.lobby_save.is_empty() or str(srv.net.lobby_save.name) != MpSetup.AUTOSAVE:
		return ["resume: the interrupted game wasn't offered"]
	var seats: Array = srv.net.lobby_save.seats
	# 0.19.3: Host online: an empty lobby is free; a port with no server isn't
	var probe := OnlinePorts.new()
	probe.start("127.0.0.1", [PORT + 1, PORT + 9])
	_run(func():
		probe.poll(0.05)
		return probe.done, 6.0)
	if probe.free != [PORT + 1]:
		errs.append("online: the free lobby wasn't found (%s, answers %s)" % [probe.free, probe.answered])
	var cy := _client("Cy", {"race": "wood"}, "fern", PORT + 1)
	var eve := _client("Eve", {"race": "realm"}, "fern", PORT + 1)
	_run(func(): return srv.net.players.size() == 2 and eve.players.size() == 2 and not eve.lobby_save.is_empty(), 5.0)
	if eve.lobby_save.is_empty():
		return errs + ["resume: the players weren't told about the saved game"]
	var cy_old := int(seats.filter(func(s): return str(s.player) == "Cy")[0].id)
	if int(srv.net.players[cy.my_id].get("pick", 0)) != cy_old:
		errs.append("resume: Cy wasn't given back the nation he played")
	# 0.19.3: the lobby is taken now: a probe doesn't offer it, and Host online's join is turned away
	var probe2 := OnlinePorts.new()
	probe2.start("127.0.0.1", [PORT + 1])
	_run(func():
		probe2.poll(0.05)
		return probe2.done, 6.0)
	if not probe2.free.is_empty() or not probe2.answered.has(PORT + 1):
		errs.append("online: a lobby with players was offered as free (%s)" % [probe2.answered])
	if not probe2.why_none().begins_with("No ports available. Try hosting locally."):
		errs.append("online: the message is '%s'" % probe2.why_none())
	var late := _client("Late", {"race": "realm"}, "fern", PORT + 1, false, true)
	var turned := []
	late.closed.connect(func(why): turned.append(why))
	_run(func(): return not turned.is_empty(), 5.0)
	if turned.is_empty() or turned[0] != NetSession.TAKEN:
		errs.append("online: a second Host online got into the taken lobby (%s)" % [turned])
	clients.erase(late)
	# Cy joined first, so he hosts. Eve tries Cy's nation (taken), then takes the first nation
	eve.pick(cy_old)
	_run(func(): return false, 0.5)
	if int(srv.net.players[eve.my_id].get("pick", 0)) == cy_old:
		errs.append("resume: Eve could take a nation Cy had picked")
	cy.send_to(1, {"t": "lstart", "o": {}})
	_run(func(): return _heard(cy, "lnote") != {}, 3.0)
	if srv.lock != null:
		errs.append("resume: it started with Eve's nation not picked")
	eve.pick(Game.HOST)
	eve.set_ready(true)
	_run(func(): return srv.net.all_ready() and int(srv.net.players[eve.my_id].get("pick", 0)) == Game.HOST, 3.0)
	got[cy] = []
	cy.send_to(1, {"t": "lstart", "o": {}})
	_run(func(): return srv.lock != null and srv.lock.started and clients.all(func(c): return L.has(c) and L[c].game != null), 30.0)
	if srv.lock == null or not srv.lock.started:
		return errs + ["resume: the saved game didn't start (%s)" % [_heard(cy, "lnote")]]
	if L[cy].me != cy_old or L[eve].me != Game.HOST:
		errs.append("resume: the players didn't get the nations they picked")
	var computer := seats.filter(func(s): return int(s.id) != cy_old and int(s.id) != Game.HOST)
	for s in computer:
		if not srv.lock.game.nations.has(int(s.id)):
			errs.append("resume: %s, which nobody picked, isn't played by the computer" % s.nation)
	_run(func(): return srv.lock.step >= 100, 10.0)
	_settle()
	errs.append_array(_same("in the carried-on game"))
	# Cy comes back after a drop: he is told it's a server (so his menu offers to end the game)
	var eve_seat: int = L[eve].me
	cy.leave()
	L.erase(cy)
	clients.erase(cy)
	var cy2 := _client("Cy", {"race": "wood"}, "fern", PORT + 1)
	_run(func(): return cy2.joined and cy2.dedicated, 6.0)
	if not cy2.dedicated:
		errs.append("resume: a player coming back to a game in progress wasn't told it's a server")
	# everyone leaves the game from the menu: it is over at once (0.19.4: no wait), kept as a last save, and a new,
	# empty lobby opens on the same port (Host online finds it free a few seconds later)
	srv.idle_reset = 600.0
	var n_kept := MpSetup.list_saves(DIR).size()
	var t_left := Time.get_ticks_msec()
	var go := [true]   # (the server reads the network while the players leave, as a real one does all the time)
	var th := Thread.new()
	th.start(func():
		while go[0]:
			srv.net.poll(0.01)
			OS.delay_msec(2))
	for c in clients:
		c.leave()
	OS.delay_msec(200)
	go[0] = false
	th.wait_to_finish()
	clients.clear()
	L.clear()
	_run(func(): return srv.restarts > 0, 30.0)
	if srv.restarts != 1 or quit_code != -99:
		errs.append("resume: a game everyone left didn't open a new lobby (restarts %d, exit %d)" % [srv.restarts, quit_code])
	elif Time.get_ticks_msec() - t_left > 12000:
		errs.append("resume: leaving from the menu still waited (%d ms)" % (Time.get_ticks_msec() - t_left))
	var probe3 := OnlinePorts.new()
	probe3.start("127.0.0.1", [PORT + 1])
	_run(func():
		probe3.poll(0.05)
		return probe3.done, 6.0)
	if probe3.free != [PORT + 1]:
		errs.append("resume: the fresh lobby isn't offered as free (%s)" % [probe3.answered])
	if MpSetup.read_save(DIR, MpSetup.AUTOSAVE) != "" or MpSetup.list_saves(DIR).size() != n_kept:
		errs.append("resume: the game everyone left wasn't kept as a finished game (or its autosave stayed)")
	if eve_seat != Game.HOST:
		errs.append("resume: Eve's nation changed")
	for c in clients:
		c.leave()
	clients.clear()
	L.clear()
	srv.stop()
	return errs


# --- helpers -----------------------------------------------------------------------------------------------------
func _client(nm: String, nation: Dictionary, pw := "", port := PORT, watch := false, fresh := false) -> NetSession:
	var s := NetSession.new(nm, nation)
	s.pw = pw
	s.watch = watch
	s.fresh = fresh
	got[s] = []
	s.message.connect(func(from, m): _on_msg(from, m, s))
	s.join("127.0.0.1:%d" % port)
	clients.append(s)
	return s


func _on_msg(_from: int, m: Dictionary, s: NetSession) -> void:
	if m.get("t") == "start" and not (L.has(s) and L[s].game != null):
		var lk := Lockstep.new(s, null, false, int(m.seat))
		L[s] = lk
		lk.loaded(Game.load_text(str(m.save), srv.lock.game.world), int(m.s))
	elif m.get("t") in ["ask_drop", "lnote", "saves", "drop_done"]:
		got[s].append(m)


# the last message of kind t a player heard (and forget the older ones), or {}
func _heard(s: NetSession, t: String) -> Dictionary:
	var hits: Array = got.get(s, []).filter(func(m): return m.get("t") == t)
	return hits[-1] if not hits.is_empty() else {}


func _same(when: String) -> Array:
	var errs := []
	var k: int = srv.lock.game.checksum()
	for s in L:
		if L[s].game != null and L[s].step == srv.lock.step and L[s].game.checksum() != k:
			errs.append("server: %s's copy differs from the server's %s" % [s.my_name, when])
	return errs


func _settle() -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 5000:
		if srv.net != null:
			srv.net.poll(0.01)
		for s in clients:
			if s.peer != null:
				s.poll(0.01)
		for s in L:
			L[s].process(0.0)
		if L.keys().all(func(s): return L[s].game == null or L[s].step == srv.lock.step):
			return
		OS.delay_msec(2)


func _run(done: Callable, secs := 30.0) -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < secs * 1000:
		srv.tick(0.05 if srv.lock != null else 0.01)
		for s in clients:
			if s.peer != null:
				s.poll(0.01)
		for s in L.keys():
			if L.has(s):
				L[s].process(0.05)
		if done.call():
			return
		OS.delay_msec(1)


func _wipe() -> void:
	if DirAccess.dir_exists_absolute(DIR):
		for f in DirAccess.get_files_at(DIR):
			DirAccess.remove_absolute("%s/%s" % [DIR, f])
