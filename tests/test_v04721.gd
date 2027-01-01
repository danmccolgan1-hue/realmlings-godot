extends RefCounted
## 0.47.21: Daniel's campaign art: every picture the code asks for is there, and the fight signs are stamped.

const PixBars := preload("res://scripts/view/pix_bars.gd")


func run() -> Array:
	var errs := []
	var marks := ["bridge_side", "bridge_diag", "bridge_steep", "bridge_up", "survey_stake", "order_flag", "move_mark", "spotted", "bubble_ask", "bubble_flee",
		"badge_siege", "pop_block", "pop_parry", "pop_riposte", "pop_crit", "stun", "ui_wounded", "ui_healing"] + PixBars.SPEC.keys()
	for k in ["passage", "forest_wood", "forest_swamp", "forest_palms", "forest_mangrove"]:
		for d in ["front", "right", "left", "side"]:
			marks.append("%s_%s" % [k, d])
	for m in marks:
		if Art.get_sprite("marks", "common", m + ".png") == null:
			errs.append("no picture marks/common/%s.png" % m)
	for id in ["king_martin", "ensign_martin", "captain_martin", "captain_anders"]:
		if Hud.leader_icon(id) == null:
			errs.append("%s has no portrait" % id)
	if not Scenario.speakers().any(func(x): return x[0] == "king_martin"):
		errs.append("King Martin isn't a speaker")
	for id in ["bmap", "lmap"]:
		if Quests.icon_of(id) != id or Hud.icon("icons/common/item_%s.png" % id) == null:
			errs.append("%s has no picture of its own" % id)
	var keep := Art.player_race
	var seen := {}
	for r in ["realm", "swamp", "wood"]:
		Art.player_race = r
		for c in ["staple", "cash", "fiber"]:
			seen[Hud.icon("icons/common/ui_crop_%s.png" % c)] = true
	Art.player_race = keep
	if seen.size() != 9:
		errs.append("the three races' crops share pictures (%d of 9)" % seen.size())
	for id in ["Realm_1", "Realm_2", "Realm_3A", "Realm_3B"]:
		var b := Briefing.new({"id": id, "bg": "", "lines": []}, {"id": id})
		if b.bg_rect.texture == null:
			errs.append("%s's briefing has no background" % id)
		b.free()
	# a narrator: no portraits; else both, the speaker lit and the other dimmed
	var b2 := Briefing.new({"id": "x", "lines": [{"speaker": "", "text": "a"}, {"speaker": "captain_martin", "text": "b"}, {"speaker": "captain_anders", "text": "c"}]}, {"id": "x", "player": {"leader": "captain_martin"}})
	var vis := []
	for i in 3:
		b2._next_line()
		vis.append([b2.left_box.visible, b2.right_box.visible, b2.left_pic.get_parent().modulate == Color.WHITE, b2.right_pic.get_parent().modulate == Color.WHITE, b2.right_name.text])
	if vis[0].slice(0, 2) != [false, false] or vis[1] != [true, true, true, false, "Captain Anders"] or vis[2] != [true, true, false, true, "Captain Anders"]:
		errs.append("portraits shown while the narrator, the leader and another speak: %s" % [vis])
	b2.free()
	# a fight leaves its signs on the soldiers
	var q0 := Game.QUESTS
	Game.QUESTS = false
	var g := Game.new_practice("ember", "finn")
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	g.battle_rand = func(): return rng.randf() * 0.999999
	g.started = true
	g.paused = false
	var q: int = g.all_nbr[g.capital].filter(func(n): return not g.buildings.has(n))[0]
	g.units = g.units.filter(func(u): return u.kind != "army")
	g.new_army(q, {"d-sword": 12})
	var B := g.new_army(q, {"d-sword": 12})
	B.owner = Game.RAIDERS
	B.bandit = true
	var got := {}
	for i in 400:
		g.update(1.0 + i * 0.1)
		for u in g.units:
			for s in (u.sol if u.get("sol") is Array else []):
				var p = MapEffects._pop_of(g, s)
				if p != null:
					got[p[0]] = true
	if not got.has("parry") or not got.has("crit"):
		errs.append("a sword fight showed only these signs: %s" % [got.keys()])
	Game.QUESTS = q0
	return errs
