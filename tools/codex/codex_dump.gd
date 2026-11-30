## Dumps the race-adjusted tables (names, costs, stats, techs per race) for tools/codex/make_codex.py.
## Run: godot --headless --path . --script res://tools/codex/codex_dump.gd -- <out.json>
extends SceneTree
func _initialize() -> void:
	var out := {}
	var leaders := {"realm": "havva", "swamp": "aarg", "wood": "sariel"}   # (leaders whose starts add no Armory designs)
	for race in ["realm", "swamp", "wood"]:
		var g := Game.new_world("codex", leaders[race], ["easy"], "center", {}, {}, {"name": "X"}, race)
		var R := {}
		var ud := {}
		for k in g.unit_defs:
			var d: Dictionary = g.unit_defs[k]
			ud[k] = {"name": d.get("name", k), "blurb": Races.words(str(d.get("blurb", "")), race), "cost": d.get("cost", {}), "upkeep": d.get("upkeep", {}), "time": d.get("time"), "race": d.get("race")}
		R["units"] = ud
		var st := {}
		for k in g.DSTATS:
			var s: Dictionary = g.DSTATS[k]
			var o := {}
			for f in ["name", "atk", "hp", "armor", "speed", "cav", "race", "cost", "upkeep", "time", "range", "ogre", "champ"]:
				if s.has(f): o[f] = s[f]
			st[k] = o
		R["dstats"] = st
		R["designs"] = g.designs.map(func(d): return d.duplicate())
		var bd := {}
		for k in g.BUILD_DEFS:
			var d: Dictionary = g.BUILD_DEFS[k].duplicate(true)
			for f in ["name", "note", "blurb"]:
				if d.get(f) is String: d[f] = Races.words(d[f], race)
			bd[k] = d
		R["builds"] = bd
		R["build_order"] = g.BUILD_ORDER
		var techs := []
		for x in g.TECHS:
			if Races.race_is(x.get("race"), race):
				techs.append({"id": x.id, "tree": x.tree, "tier": x.get("tier"), "cost": x.get("cost"), "name": x.name, "blurb": Races.words(str(x.get("blurb", "")), race), "rep": x.get("rep", false), "school": x.get("school"), "race": x.get("race")})
		R["techs"] = techs
		R["trees"] = g.TECH_TREES
		R["unit_base"] = g.UNIT_BASE
		R["words_test"] = Races.words("Wayfinder Mason Mage Temple Marketplace Stable Bank", race)
		out[race] = R
	FileAccess.open(OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() else "/tmp/codex_dump.json", FileAccess.WRITE).store_string(JSON.stringify(out))
	print("ok")
	quit()
