extends RefCounted
## 0.34.0: the soldiers' hand-drawn walks (WalkArt). Every sheet in the manifest loads; every weapon a race can choose
## in the Armory, in every armor (and on every horse), has both rows; the layers stack as Daniel's handoff says
## (shields and weapons' backs under the body, the main weapon over the shield, the Rider's rein hand on top, the
## Ogre's hands only walking toward and none with a spear or pike); the game's rules about off-hands and shields
## hold; and the races' starting designs are drawn with the new sheets.


func run() -> Array:
	var errs := []
	var M := WalkArt.manifest()
	for u in ["realm_soldier", "rider", "swamp_soldier", "ogre", "wood_soldier", "champion"]:
		if not M.has(u):
			errs.append("no %s in the manifest" % u)
			continue
		for n in M[u].sheets:
			if WalkArt.tex(u, n) == null:
				errs.append("%s/%s.png does not load" % [u, n])
	# every weapon each race can choose, in every armor, walking both ways
	var W: Dictionary = GameData.c("WEAPONS")
	for rc in ["realm", "swamp", "wood"]:
		for w in W.keys() + ["cutlass", "freakaxe", "greedmaul"]:
			var Wd: Dictionary = W.get(w, {})
			if Wd.get("champ", false) or not (Wd.get("race") == null or Wd.get("race") == rc):
				continue
			for cav in ([false, true] if rc != "wood" else [false]):
				for look in (3 if rc != "wood" else 2):
					for horse in (["riding", "arabian", "mongolian", "friesian", "percheron"] if cav else [""]):
						var p = WalkArt.plan({"race": rc, "cav": cav, "main": w, "horse": horse, "look": look})
						if p == null or p.rows[0] == null or p.rows[1] == null:
							errs.append("%s %s %s look %d %s: not drawn both ways" % [rc, "cav" if cav else "inf", w, look, horse])
	for w in GameData.c("CHAMP_WEAPONS") if GameData.c("CHAMP_WEAPONS") is Array else ["ancienthammer", "champsword", "oblivion", "worldaxe", "wrathspear"]:
		var p = WalkArt.plan({"race": "wood", "cav": true, "main": str(w), "look": 2})
		if p == null or p.rows[0] == null or p.rows[1] == null:
			errs.append("Champion %s: not drawn both ways" % w)
	# 0.42.3: the nation-colour sheets (Daniel's painted layers): one per body of the painted units, the body's size
	for u in ["realm_soldier", "rider", "swamp_soldier", "ogre", "wood_soldier", "champion"]:
		for n in M.get(u, {}).get("sheets", {}):
			if not str(n).begins_with("body"):
				continue
			var nc = WalkArt.tex(u, "nc_" + str(n))
			if nc == null:
				errs.append("%s/nc_%s.png missing" % [u, n])
			elif (nc as Texture2D).get_size() != (WalkArt.tex(u, n) as Texture2D).get_size():
				errs.append("%s/nc_%s.png is not its body's size" % [u, n])
	for rk in [["realm", "mage_a"], ["wood", "mage_a"], ["swamp", "mage_a"], ["swamp", "thug_a"]]:
		var sp = Art.get_sprite("units", rk[0], rk[1] + "_anim.png")
		if sp == null or Art.nc_tex(sp) == null:
			errs.append("units/%s/%s_anim_nc.png missing" % rk)
	var ng := Game.new_world("nc-test", "", ["moderate"])
	if not Art.in_colors(ng, {}, Game.LOCAL).has("tint"):
		errs.append("your soldiers wear no colour")
	if Art.in_colors(ng, {}, 999).has("tint"):
		errs.append("a non-nation (bandits, monsters) wears a colour")
	# the stacking
	var L = _rows({"race": "realm", "cav": false, "main": "shortsword", "shield": "kite", "look": 1})
	_order(errs, "Realmling sword and kite", L[0], ["body_chain", "w_kite", "w_shortsword"])
	L = _rows({"race": "realm", "cav": false, "main": "sword", "shield": "tower", "look": 0})
	_order(errs, "Realmling walking away with a tower shield", L[1], ["w_tower_back", "body_leather", "w_sword"])
	L = _rows({"race": "realm", "cav": true, "main": "mace", "shield": "round", "horse": "percheron", "look": 2})
	_order(errs, "Rider", L[0], ["body_percheron_plate", "w_round", "w_mace", "hand_plate"])
	if L[0].back() != "hand_plate":
		errs.append("the Rider's rein hand is not on top: %s" % [L[0]])
	L = _rows({"race": "swamp", "cav": false, "main": "battleaxe", "off": "mace", "look": 0})
	_order(errs, "Swampling walking away with two weapons", L[1], ["w_battleaxe_back", "w_mace_off_back", "body_staghide", "w_mace_off", "w_battleaxe"])
	L = _rows({"race": "swamp", "cav": false, "main": "waraxe", "look": 2})
	if not L[0].has("w_waraxe") or not L[1].has("w_waraxe"):
		errs.append("the Swampling's war axe should be drawn both ways: %s" % [L])
	# 0.34.1: walking toward, the war axe is the double-headed one and the battle axe the single-bladed one (the
	# converter had taken the war axe's file for the battle axe): the war axe's head is the bigger
	var heads := []
	for w in ["w_battleaxe", "w_waraxe"]:
		var im: Image = WalkArt.tex("swamp_soldier", w).get_image()
		var n := 0
		for y in int(WalkArt.manifest().swamp_soldier.fh):
			for x in int(WalkArt.manifest().swamp_soldier.fw):
				if im.get_pixel(x, y).a > 0.0:
					n += 1
		heads.append(n)
	if heads[1] <= heads[0] * 1.3:
		errs.append("the Swampling's war axe walking toward should be the bigger, double-headed axe: %s px vs %s" % [heads[1], heads[0]])
	L = _rows({"race": "swamp", "cav": true, "main": "club", "off": "club", "horse": "friesian", "look": 1})
	_order(errs, "Bloodknuckle with two clubs", L[0], ["body_bloodknuckle_wyvern", "w_club_off", "w_club_hand_left_bloodknuckle", "w_club", "hand_bloodknuckle_right"])
	if L[1].any(func(n): return str(n).begins_with("hand_") or str(n).contains("_hand_")):
		errs.append("an Ogre walking away has hand sheets: %s" % [L[1]])
	L = _rows({"race": "swamp", "cav": true, "main": "mace", "off": "handaxe", "look": 0})
	_order(errs, "Ogre with a handaxe in the left hand", L[0], ["w_handaxe_off", "hand_ogre_left_grip", "w_mace", "hand_ogre_right"])
	L = _rows({"race": "swamp", "cav": true, "main": "halberd", "horse": "percheron", "look": 0})
	_order(errs, "Leviathan with an empty left hand", L[0], ["body_leviathan_staghide", "hand_leviathan_left_open", "w_halberd", "hand_leviathan_right"])
	L = _rows({"race": "swamp", "cav": true, "main": "spear", "horse": "mongolian", "look": 0})
	if L[0].any(func(n): return str(n).begins_with("hand_")):
		errs.append("an Ogre with a spear has hand sheets: %s" % [L[0]])
	if not L[0].has("body_ogre_staghide"):
		errs.append("Mossback should keep the plain Ogre: %s" % [L[0]])
	# the game's rules
	L = _rows({"race": "realm", "cav": false, "main": "halberd", "shield": "kite", "look": 0})
	if L[0].has("w_kite"):
		errs.append("a shield with a two-handed weapon")
	L = _rows({"race": "swamp", "cav": false, "main": "club", "off": "mace", "shield": "sham", "look": 0})
	if L[0].has("w_mace_off"):
		errs.append("a second weapon with the Shield of Sham")
	var cp = WalkArt.plan({"race": "wood", "cav": true, "main": "dirk", "look": 2})
	if cp == null or cp.rows[0] == null or not cp.rows[0].has("w_champsword"):
		errs.append("a Champion should carry the Champion's Sword when given another weapon")
	if not _rows({"race": "wood", "cav": false, "main": "halberd", "look": 2})[0].has("body_mithril"):
		errs.append("a Woodling in ornate armor should be drawn in mithril")
	# the races' starting designs and ranged soldiers, through the game
	for rc in ["realm", "swamp", "wood"]:
		var g := Game.new()
		Races.apply(g, rc)
		for d in g.designs:
			g.register_design(d)
			if Art.walk_plan(g, str(d.id), d, {}) == null:
				errs.append("%s's starting design %s (%s) is not drawn with the new sheets" % [rc, d.id, d.weapon])
		var rk: String = "rng-" + rc
		var rp = Art.walk_plan(g, rk, null, {"weapons": [{"realm": "crossbow", "swamp": "sling", "wood": "bow"}[rc]]})
		if rp == null:
			errs.append("%s is not drawn with the new sheets" % rk)
		if Art.walk_plan(g, "mage:A", null, {}) != null:
			errs.append("a mage got a soldier's walk")
	return errs


## A plan's rows, a row the plan can't draw as [] (so the checks below report it rather than stop).
static func _rows(g: Dictionary) -> Array:
	var p = WalkArt.plan(g)
	if p == null:
		return [[], []]
	return [p.rows[0] if p.rows[0] != null else [], p.rows[1] if p.rows[1] != null else []]


static func _order(errs: Array, what: String, got, want: Array) -> void:
	if got == null:
		errs.append("%s: not drawn" % what)
		return
	var at := -1
	for n in want:
		var i: int = got.find(n)
		if i <= at:
			errs.append("%s: %s out of order or missing in %s" % [what, n, got])
			return
		at = i
