extends RefCounted
## 0.31.0: joining a war in progress. Your ally's war (on its side), or a war your proclaimed enemy is fighting (on
## the side of a nation in it that hasn't proclaimed you its enemy). The join is a war with the foe linked to the
## main war, which ends with it; refused when you're already at war, allied with the foe, in a truce, or it isn't
## your ally's war or your enemy's.


func run() -> Array:
	var errs := []
	var keep := Game.QUESTS
	Game.QUESTS = false
	var g := Game.new_world("joins", "havva", ["moderate", "moderate", "moderate", "moderate"], "coast", {}, {})
	g.paused = false
	var H: int = Game.HOST
	var ids: Array = g.ai_ids()
	var A: int = ids[0]
	var B: int = ids[1]
	var C: int = ids[2]
	var E: int = ids[3]
	if not g.joinable_wars(H).is_empty():
		errs.append("joinable with no wars: %s" % [g.joinable_wars(H)])
	# your ally's war
	g.form_alliance(H, A, 0)
	var main := g.new_war(A, B, null)
	var J := g.joinable_wars(H)
	if J.size() != 1 or J[0].side != A or J[0].foe != B or J[0].why != "ally":
		errs.append("ally: joinable %s" % [J])
	if g.war_join_why(H, C, B) == "":
		errs.append("joining a war that isn't yours to join was allowed")
	if not g.join_war(A, B) or not g.at_war(H, B):
		errs.append("ally: didn't join (%s)" % g.war_join_why(H, A, B))
	var jw = g.war_between(H, B)
	if jw == null or jw.get("parent") != main.id or jw.get("proxy") != H or jw.get("by") != H:
		errs.append("ally: the joined war %s" % [jw])
	if not g.joinable_wars(H).is_empty() or g.join_war(A, B):
		errs.append("ally: could join twice")
	g.end_war(main)
	if g.at_war(H, B):
		errs.append("ally: the joined war outlived the main one")
	# a war against your proclaimed enemy: join the side that hasn't proclaimed you
	var w2 := g.new_war(C, E, null)
	g.proclaim_enemy(H, E)
	J = g.joinable_wars(H)
	if not J.any(func(x): return x.side == C and x.foe == E and x.why == "enemy"):
		errs.append("enemy: joinable %s" % [J])
	g.proclaim_enemy(C, H)   # C proclaims you its enemy: you can't join its side
	if g.joinable_wars(H).any(func(x): return x.side == C and x.foe == E):
		errs.append("enemy: could join a side that proclaimed you its enemy")
	var D: Dictionary = g.dipl_state()
	D.enemy.erase(C)
	g.truces[g.pair_key(H, E)] = g.t + 100.0
	if g.war_join_why(H, C, E) == "" or not g.war_join_why(H, C, E).contains("Truce"):
		errs.append("enemy: joined through a truce (%s)" % g.war_join_why(H, C, E))
	g.truces.erase(g.pair_key(H, E))
	if not g.join_war(C, E) or not g.at_war(H, E) or g.war_between(H, E).parent != w2.id:
		errs.append("enemy: didn't join (%s)" % g.war_join_why(H, C, E))
	var h := Game.load_text(g.save_text())
	if h.checksum() != g.checksum() or not h.at_war(H, E):
		errs.append("a save doesn't keep the joined war")
	for i in 200:
		g.step_fixed()
	Game.QUESTS = keep
	return errs
