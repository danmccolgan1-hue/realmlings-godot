class_name Art
extends RefCounted
## Images exported from the web game (assets/art/<category>/<race>/, see docs/NAMING.md). Each comes with its anchor
## (ax, ay: the pixel the game places on the spot) and scale (image pixels per world unit) from manifest.json, so
## swapping in other art (pixel art later) only means replacing the files and their manifest entries.

static var _manifests := {}
static var _cache := {}


## {tex: Texture2D, ax, ay, scale} or null when there is no such image.
static func get_sprite(category: String, race: String, file: String):
	var key := "%s/%s/%s" % [category, race, file]
	if _cache.has(key):
		return _cache[key]
	var dir := "res://assets/art/%s/%s/" % [category, race]
	if not _manifests.has(dir):
		var txt := FileAccess.get_file_as_string(dir + "manifest.json")
		_manifests[dir] = (JSON.parse_string(txt) if txt != "" else {}).get("images", {})
	var m = _manifests[dir].get(file)
	var out = null
	if m != null and ResourceLoader.exists(dir + file):
		out = {"tex": load(dir + file), "ax": float(m.get("ax", 0)), "ay": float(m.get("ay", 0)), "scale": float(m.get("scale", 1)),
			"cat": category, "race": race, "file": file}
		if m.get("anim", false):   # Units v2: a sprite sheet (rows of frames: walk down-right, walk up-right, ...)
			out.merge({"anim": true, "fw": float(m.fw), "fh": float(m.fh), "pad": float(m.get("pad", 0)), "rows": m.rows,
				"frames": int(m.get("frames", 8)), "glide": m.get("glide", false), "k": float(m.get("k", 1)), "mirror_rows": m.get("mirror_rows", [])})
			if m.has("hold"):   # (2026-12-04: where the fists are in each frame, for the weapons the game draws)
				out.merge({"hold": m.hold, "wscale": float(m.get("wscale", 1)), "weapons": m.get("weapons", []), "dr_angle": m.get("dr_angle")})
	_cache[key] = out
	return out


## Draw a sprite on a CanvasItem with its anchor on `at` (world units).
static func draw(ci: CanvasItem, sp: Dictionary, at: Vector2, size_mul := 1.0, alpha := 1.0) -> void:
	var s: float = size_mul / sp.scale
	var tex: Texture2D = sp.tex
	ci.draw_set_transform(at - Vector2(sp.ax, sp.ay) * s, 0.0, Vector2(s, s))
	ci.draw_texture(tex, Vector2.ZERO, Color(1, 1, 1, alpha))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## draw, stretched (sc: x and y) and turned by rot about the art's anchor (0.19: monsters on the move).
static func draw_xf(ci: CanvasItem, sp: Dictionary, at: Vector2, sc: Vector2, rot := 0.0, alpha := 1.0) -> void:
	var s: Vector2 = sc / float(sp.scale)
	var tex: Texture2D = sp.tex
	ci.draw_set_transform(at, rot, s)
	ci.draw_texture(tex, -Vector2(sp.ax, sp.ay), Color(1, 1, 1, alpha))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


# --- armor on the map (0.19; colors 2026-12-04): the soldiers' art is drawn in leather; chain and plate (and the
# other races' twins) color the vest: Realmlings blue / grey, Swamplings green / white, Woodlings pale green / pink ---


## How heavy a troop kind's armor looks: 0 leather, 1 chain, 2 plate.
static func armor_look(game, kind: String) -> int:
	if game == null or not game.DSTATS.has(kind):
		return 0
	return int(game.DSTATS[kind].get("look", 0))


## sp in the armor of `look` (1 chain / wyvernscale / mithril, 2 plate / dragonbone / ornate; sp itself for leather).
## 2026-12-04: the soldiers' pictures have armor copies made from the art (`<file>_a1.png`, `_a2.png`: the vest in
## the armor's color). A picture without one (Riders, Ogres, Champions) stays as it is.
static func armored(sp, look: int):
	if sp == null or look <= 0 or not sp.has("file"):
		return sp
	var alt = get_sprite(str(sp.cat), str(sp.race), str(sp.file).trim_suffix(".png") + "_a%d.png" % look)
	return alt if alt != null else sp


## The art file name of a unit kind: "pioneer:B" -> "pioneer_b", "d-sword" -> "d_sword".
static func unit_file(kind: String, dir := "d0") -> String:
	return "%s_%s.png" % [kind.replace(":", "_").replace("-", "_").to_lower(), dir]


# --- Units v2 (2026-12-03): each unit kind has one sprite sheet, `<kind>_anim.png`: a row walking down-right and
# a row walking up-right (8 frames each; the first frame is how it stands), and for some a row of their work
# (Masons hammering, Mages casting). The left-facing directions are the same rows mirrored. ---

const WALK_FPS := 10.0

## A unit kind's sprite sheet in its race's folder (else the Realmlings'), or null. Armory designs use the
## figure of their weapon family (design_art); monsters have none.
## 0.42.0: a Bandit Gang of another race is drawn with that race's soldiers and weapons: [race, kind to draw].
## (Swamplings with axes, Woodlings with their swords; Realmlings keep the sword.)
## [race, kind whose figure to draw, kind whose gear to draw]: the gear kinds are pretend designs (BANDIT_GEAR).
const GHOUL := Color(0.52, 0.62, 0.5)   # (the risen dead, darker)

## 0.47.8: whether the soldiers of kind k in army u (or {}: a garrison) of nation o are drawn as Ghouls: a gang of them, or a
## nation a scenario made undead (its Mages are alive: they raise the others).
static func is_ghoul(game, u: Dictionary, o: int, k: String) -> bool:
	return u.get("undead", false) or Game.is_dead(k) or (k != Game.MAGE and game.nations.has(o) and game.nations[o].get("undead", false))


const BANDIT_LOOK := {"swamp": ["d-sw-axe", "d-bandit-swamp"], "wood": ["d-wd-sword", "d-bandit-wood"]}
const BANDIT_GEAR := {"d-bandit-swamp": {"id": "d-bandit-swamp", "race": "swamp", "weapon": "handaxe", "base": "d-sw-axe"},
	"d-bandit-wood": {"id": "d-bandit-wood", "race": "wood", "weapon": "rapier", "base": "d-wd-sword"}}

static func bandit_look(u: Dictionary, race: String, kind: String) -> Array:
	if u.get("bandit", false) and u.get("monster") == null:   # (0.45.2: a gang a scenario made of any race's soldiers)
		if kind.begins_with("dx-"):   # (0.47.10: a scenario's own soldier: its id names its race)
			return [kind.get_slice("-", 1), kind, kind]
		if kind.begins_with("rng-"):   # (ranged soldiers too)
			return [kind.get_slice("-", 1), kind, kind]
		if kind.begins_with("d-sw-"):
			return ["swamp", kind, kind]
		if kind.begins_with("d-wd-"):
			return ["wood", kind, kind]
	if not u.get("bandit", false) or u.get("monster") != null or u.get("race") == null or u.get("placed", false):
		return [race, kind, kind]   # (0.45.3: a gang a scenario placed looks like the soldiers chosen: Footmen are Footmen)
	var r := str(u.race)
	if kind == "d-sword" and BANDIT_LOOK.has(r):
		return [r, BANDIT_LOOK[r][0], BANDIT_LOOK[r][1]]
	return [race, kind, kind]


static func unit_anim(game, race: String, kind: String):
	var sp = race_sprite("units", race, unit_file(kind, "anim"))
	if sp == null and game != null and is_design(game, kind):
		sp = race_sprite("units", race, unit_file(design_art(game, kind), "anim"))
	return sp if sp != null and sp.get("anim", false) else null


## An Armory design (yours "d…", or a computer nation's "ai…"): drawn with its weapon family's figure.
## (2026-12-06: computer designs fell through to black dots.)
static func is_design(game, kind: String) -> bool:
	return kind.begins_with("d") or (game != null and game.DSTATS.has(kind) and not kind.begins_with("m-") and not kind.begins_with("b-"))   # (0.42.1: a boss is no design)


## The sheet row and whether to mirror it for a facing (web th: 0 = toward the camera, clockwise in eighths):
## down-right, toward the camera and right use the down-right row; up-right and away the up-right row; the left
## ones mirror them.
static func anim_dir(th: float) -> Array:
	match MapView._dir(th):
		"d5", "d4":
			return ["ur", false]
		"d3":
			return ["ur", true]
		"d2", "d1":
			return ["dr", true]
	return ["dr", false]


## Draw one frame of a sprite sheet with its anchor (the feet) on `at`; mirrored about the feet when `flip`.
static func draw_frame(ci: CanvasItem, sp: Dictionary, at: Vector2, row: int, frame: int, flip: bool, size_mul := 1.0, alpha := 1.0, mod := Color.WHITE, rot := 0.0) -> void:
	var s: float = size_mul / sp.scale
	var fw: float = sp.fw
	var fh: float = sp.fh
	var src := Rect2(frame * (fw + sp.pad), row * (fh + sp.pad), fw, fh)
	ci.draw_set_transform(at, rot, Vector2(-s if flip else s, s))
	ci.draw_texture_rect_region(sp.tex, Rect2(-sp.ax, -sp.ay, fw, fh), src, Color(mod.r, mod.g, mod.b, alpha))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## 0.42.3: Daniel's nation-colour layers (tools/art/nation_colors.py). A sheet's colour sheet (`<kind>_anim_nc.png`
## beside it, the same layout; grey shading with the painted layer's opacity), drawn over the body modulated by the
## owner's colour; null for sheets nothing was painted on. Armor copies (`_a1`, `_a2`) share their kind's.
static var _nc := {}

static func nc_tex(sp: Dictionary):
	var path := "res://assets/art/%s/%s/%s_anim_nc.png" % [sp.get("cat", ""), sp.get("race", ""), str(sp.get("file", "")).get_slice("_anim", 0)]
	if not _nc.has(path):
		_nc[path] = load(path) if ResourceLoader.exists(path) else null
	return _nc[path]


## `gear` (from unit_gear) wearing owner o's colour, when o is a nation (not bandits or monsters).
## 0.47.18: a gang a mission dressed in a nation's colors ("looks") wears that nation's.
static func worn_by(u: Dictionary, o: int) -> int:
	return int(u.get("looks", 0)) if int(u.get("looks", 0)) != 0 else o


static func in_colors(game, gear: Dictionary, o: int) -> Dictionary:
	if game != null and game.has_method("is_nation") and game.is_nation(o):
		gear.tint = Color(str(game.player_info(o).color))
	return gear


## A unit drawn from its sheet: walking (or gliding) plays the facing's walk row, `work` ("hammer", "cast") plays
## that row when the sheet has it, else it stands on the first frame. `t` is the clock (seconds), `seed` keeps
## neighbours out of step. Returns the sheet's top above the feet (world units), for bars drawn over the head.
## rot (0.42.7): the whole figure tipped about its feet (a soldier falling in battle).
static func draw_unit(ci: CanvasItem, sp: Dictionary, at: Vector2, th: float, moving: bool, work: String, t: float, seed: float, size_mul := 1.0, alpha := 1.0, gear := {}, rot := 0.0) -> float:
	var rf := anim_dir(th)
	var walk = gear.get("walk")
	if walk != null and work == "":   # 0.34.0: Daniel's hand-drawn walk with its armor and weapons (WalkArt)
		var r := 0 if rf[0] == "dr" else 1
		if walk.rows[r] != null:
			var wf := int(t * WALK_FPS + seed) % 8 if moving or sp.get("glide", false) else 0
			WalkArt.draw(ci, walk, at, r, wf, rf[1], size_mul, alpha, gear.get("tint", Color.TRANSPARENT), rot, gear.get("mod", Color.WHITE), gear.get("risen", false))
			return WalkArt.top(walk) * size_mul
	if sp.get("mirror_rows", []).has(rf[0]):   # (2026-12-06: a row drawn facing the other way: the Champion walking
		rf = [rf[0], not rf[1]]                  # away, the Architect walking toward you)
	var rows: Array = sp.rows
	var row: int = rows.find(rf[0])
	var fi := 0
	if work != "" and rows.has(work):
		row = rows.find(work)
		fi = int(t * WALK_FPS + seed) % int(sp.frames)
	elif moving or sp.get("glide", false):
		fi = int(t * WALK_FPS + seed) % int(sp.frames)
	var held: Array = _held(sp, rows[maxi(0, row)], fi, gear) if sp.has("hold") and not gear.is_empty() else []
	for w in held:
		if w.behind:
			_draw_held(ci, sp, at, rf[1], size_mul, alpha, w)
	draw_frame(ci, sp, at, maxi(0, row), fi, rf[1], size_mul, alpha, gear.get("mod", Color.WHITE), rot)   # (mod 0.44.0: the risen dead, darker)
	var tint: Color = gear.get("tint", Color.TRANSPARENT)
	if tint.a > 0:   # (0.42.3: the parts Daniel painted in the nation's colour)
		var nc = nc_tex(sp)
		if nc != null:
			draw_frame(ci, {"tex": nc, "scale": sp.scale, "fw": sp.fw, "fh": sp.fh, "pad": sp.pad, "ax": sp.ax, "ay": sp.ay}, at, maxi(0, row), fi, rf[1], size_mul, alpha, tint, rot)
	var fingers := false
	for w in held:
		if not w.behind:
			_draw_held(ci, sp, at, rf[1], size_mul, alpha, w)
			fingers = fingers or w.slot == "main"
	if fingers:   # (the fingers over the handle)
		var hs = get_sprite(str(sp.cat), str(sp.race), str(sp.file).get_slice("_anim", 0) + "_hands.png")
		if hs != null:
			draw_frame(ci, {"tex": hs.tex, "scale": sp.scale, "fw": sp.fw, "fh": sp.fh, "pad": sp.pad, "ax": sp.ax, "ay": sp.ay}, at, maxi(0, row), fi, rf[1], size_mul, alpha)
	return sp.ay / sp.scale * size_mul


# --- 2026-12-04: weapons in the fists. The pictures and their grips and poses are in assets/art/weapons/
# (weapons.json), for Daniel to edit; the sheets say where each fist is in every frame (tools/art/install_units_v2.py). ---

static var _wdata = null
static var _wtex := {}

static func weapons_data() -> Dictionary:
	if _wdata == null:
		var txt := FileAccess.get_file_as_string("res://assets/art/weapons/weapons.json")
		_wdata = JSON.parse_string(txt) if txt != "" else {}
		if not _wdata is Dictionary:
			_wdata = {}
	return _wdata


static func _wpic(id: String):
	var W: Dictionary = weapons_data().get("weapons", {})
	if not W.has(id):
		return null
	if not _wtex.has(id):
		var path := "res://assets/art/weapons/" + str(W[id].file)
		_wtex[id] = load(path) if ResourceLoader.exists(path) else null
	return _wtex[id]


## What a unit kind holds: {main, off, shield} weapon ids (its Armory design's gear, else the sheet's own), and
## 0.34.0 `walk`: its hand-drawn walk (WalkArt.plan), when there are sheets for it.
static func unit_gear(game, kind: String, sp: Dictionary) -> Dictionary:
	if kind.begins_with("gar:") and game != null:   # 0.44.0: a garrison soldier in his nation's best gear
		var o := int(kind.substr(4))
		var gd: Dictionary = game.garrison_design(o)
		var gst: Dictionary = game.garrison_stats(o)
		var gw = WalkArt.plan({"race": str(gd.race), "cav": false, "main": str(gd.weapon), "off": "", "shield": str(gd.shield) if gd.shield != null else "",
			"horse": "", "look": int(gst.get("look", 0))})
		var go := {"main": str(gd.weapon)}
		if gw != null:
			go.walk = gw
		if gd.shield != null and str(gd.shield) != "sham":
			go.shield = "shield_" + str(gd.shield)
		return go
	var d = _design(game, kind)
	var out := {}
	var walk = walk_plan(game, kind, d, sp)
	if walk != null:
		out.walk = walk
	if d != null and d.get("weapon") != null:
		out.main = str(d.weapon)
		if d.get("off") != null:
			out.off = str(d.off)
		if d.get("shield") != null and str(d.shield) != "sham":
			out.shield = "shield_" + str(d.shield)
	elif sp.has("weapons") and not sp.weapons.is_empty():
		out.main = str(sp.weapons[0])
		if sp.weapons.size() > 1:
			out.off = str(sp.weapons[1])
	return out


## 0.34.0: a soldier's hand-drawn walk (WalkArt): Armory designs (yours "d…", a computer's "ai…") and the
## ranged soldiers ("rng-…"); mages, workers and monsters keep their sheets.
static func walk_plan(game, kind: String, d, sp: Dictionary):
	if game != null and BANDIT_GEAR.has(kind) and not game.DSTATS.has(kind):   # (0.42.0: a gang's gear on its base soldier)
		return walk_plan(game, str(BANDIT_GEAR[kind].base), d, sp)
	if game == null or not (kind.begins_with("d") or kind.begins_with("ai") or kind.begins_with("rng-")) or not game.DSTATS.has(kind):
		return null
	var st: Dictionary = game.DSTATS[kind]
	if st.get("fam") == "magic":
		return null
	var g := {"race": str(st.get("race", "realm")), "cav": bool(st.get("cav", false)), "main": "", "off": "", "shield": "", "horse": "",
		"look": armor_look(game, kind)}
	if d != null:
		g.race = str(d.get("race", g.race)) if d.get("race") != null else g.race
		g.main = str(d.weapon) if d.get("weapon") != null else ""
		g.off = str(d.off) if d.get("off") != null else ""
		g.shield = str(d.shield) if d.get("shield") != null else ""
		g.horse = str(d.horse) if d.get("horse") != null else ""
	if g.main == "" and sp.has("weapons") and not sp.weapons.is_empty():   # (no design: the sheet's own weapons)
		g.main = str(sp.weapons[0])
		if sp.weapons.size() > 1:
			g.off = str(sp.weapons[1])
	return WalkArt.plan(g)


static func _design(game, kind: String):
	if BANDIT_GEAR.has(kind):   # (0.42.0: a gang's gear)
		return BANDIT_GEAR[kind]
	if game == null:
		return null
	var d = game.design_by_id(kind) if game.has_method("design_by_id") else null
	if d == null and game.get("nations") != null:
		for id in game.nations:
			for x in game.nations[id].get("designs", []):
				if x.id == kind:
					return x
	return d


## The weapons to draw on this frame: [{slot, pic, fist, angle, mirror, behind, grip, scale}].
static func _held(sp: Dictionary, rname: String, fi: int, gear: Dictionary) -> Array:
	var H = sp.hold.get(rname)
	if H == null:
		return []
	var D := weapons_data()
	var W: Dictionary = D.get("weapons", {})
	var P: Dictionary = D.get("poses", {}).get(rname, {})
	var out := []
	for slot in ["main", "off", "shield"]:
		if not gear.has(slot) or not W.has(gear[slot]):
			continue
		var w: Dictionary = W[gear[slot]]
		var pose: Dictionary = P.get(str(w.pose), {})
		if pose.get("hide", false):   # (2026-12-04: no shield while walking away)
			continue
		var ang := float(pose.get("angle", 0))
		var mir: bool = pose.get("mirror", false)
		var behind: bool = pose.get("behind", false)
		var fist: Array
		if slot == "main":
			fist = H.m[fi % H.m.size()]
			if rname == "dr" and sp.get("dr_angle") != null and not (str(w.pose) in ["bow", "crossbow", "sling"]):
				ang = float(sp.dr_angle)   # (an Ogre's or Champion's big weapon hangs down-forward)
			if rname == "ur" and str(H.main) == "left":   # (a near-side hand walking away: leaning the other way)
				ang = -ang
				mir = not mir
			ang += float(pose.get("swing", 0)) * float(fist[2])
		else:
			if H.o.is_empty():
				continue
			fist = H.o[fi % H.o.size()]
			if slot == "off":   # (the second weapon: the pose mirrored, behind the body)
				ang = -ang
				mir = not mir
				behind = true
		out.append({"slot": slot, "pic": _wpic(gear[slot]), "fist": Vector2(fist[0], fist[1]), "angle": ang, "mirror": mir,
			"behind": behind, "grip": Vector2(w.grip[0], w.grip[1]), "scale": float(w.get("scale", 1))})
	return out


static func _draw_held(ci: CanvasItem, sp: Dictionary, at: Vector2, flip: bool, size_mul: float, alpha: float, w: Dictionary) -> void:
	var tex = w.pic
	if tex == null:
		return
	var s: float = size_mul / sp.scale
	var body := Transform2D(0.0, Vector2(-s if flip else s, s), 0.0, at)
	var k: float = sp.k * sp.get("wscale", 1.0) * w.scale
	var hand := Transform2D(-deg_to_rad(w.angle), Vector2(-k if w.mirror else k, k), 0.0, w.fist - Vector2(sp.ax, sp.ay))
	ci.draw_set_transform_matrix(body * hand)
	var sz := Vector2(tex.get_width(), tex.get_height())
	ci.draw_texture(tex, -w.grip * sz, Color(1, 1, 1, alpha))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## The art an Armory design is drawn with. The port has art for the starting designs only, so a design made in the
## Armory shows the starting soldier of its weapon family (Rider for cavalry). Monsters ("m-") keep their own kind,
## so they are drawn as themselves (0.19: Zombies in a battle were drawn as club infantry).
static func design_art(game, kind: String) -> String:
	if kind.begins_with("d-") or kind.begins_with("m-") or not game.DSTATS.has(kind) or game.DSTATS[kind].get("fam") == "magic":
		return kind
	var st: Dictionary = game.DSTATS[kind]
	var rc: String = str(st.get("race", "realm"))
	var A: Dictionary = DESIGN_ART.get(rc, DESIGN_ART.realm)
	if st.get("cav", false):
		var d = _design(game, kind)
		if rc == "swamp" and d != null and str(d.get("horse", "")) in ["friesian", "percheron"]:   # (Bloodknuckle red, Leviathan blue)
			return A.cav + "-" + str(d.horse)
		return A.cav
	var base: String = A.get(st.get("fam"), A.other)
	if rc == "swamp" and _has_off(game, kind):   # a Berserker with two weapons (a weapon in each fist)
		return base + "-dw"
	return base


static func _has_off(game, kind: String) -> bool:
	var d = game.design_by_id(kind) if game.has_method("design_by_id") else null
	if d == null and game.get("nations") != null:
		for id in game.nations:
			for x in game.nations[id].get("designs", []):
				if x.id == kind:
					d = x
	return d != null and d.get("off") != null


# the starting design whose figure an Armory design borrows, by race and weapon family
# (Units v2: every weapon family has its figure now, the weapon placed in the soldier's fist: tools/art/install_units_v2.py)
const DESIGN_ART := {"realm": {"cav": "d-rider", "pole": "d-spear", "blunt": "d-club", "axe": "d-axe", "other": "d-sword"},
	"swamp": {"cav": "d-sw-ogre", "pole": "d-sw-spear", "blunt": "d-sw-club", "sword": "d-sw-sword", "thrust": "d-sw-sword", "other": "d-sw-axe"},
	"wood": {"cav": "d-wd-champ", "pole": "d-wd-spear", "blunt": "d-wd-club", "axe": "d-wd-axe", "other": "d-wd-sword"}}
## the player's race: whose icons the interface shows (set when a game starts)
static var player_race := "realm"


## A sprite from a race's folder, else the Realmlings' (the races share what they don't draw differently).
static func race_sprite(category: String, race: String, file: String):
	if race != "realm":
		var sp = get_sprite(category, race, file)
		if sp != null:
			return sp
	return get_sprite(category, "realm", file)


static var _flag_cache := {}

## A nation's flag image: its color with its emblem (web: v78.js ownerFlag / features.js flagURL); null if none.
static func nation_flag(game, o: int):
	var col := str(game.player_info(o).color)
	var em := "swords"
	var sec := "#faf1dc"
	if (game is Game and game.seats.has(o)) or (not game is Game and o == Game.LOCAL):   # a human nation's own flag
		var nat: Dictionary = game.seats[o].my_nation if game is Game else GameData.c("NATION")
		em = str(nat.get("emblem", "crown"))
		sec = str(nat.get("secondary", sec))
	elif game.nations.has(o):
		em = str(game.nations[o].get("emblem", "swords"))
		sec = str(game.nations[o].get("secondary", sec))
	return flag_texture(col, em, sec)


## A flag put together: the cloth in the nation's color, the emblem filled with the emblem color
## (tools/art/make_pixel_flags.py builds each emblem from its pixel art with its color part black and white:
## fill = black + (white - black) * color; the older tools/make_flags.py drew the vector flags the same way).
static func flag_texture(col: String, em: String, sec: String):
	var c := col.trim_prefix("#").to_lower()
	var key := "%s_%s_%s" % [c, em, sec.trim_prefix("#").to_lower()]
	if _flag_cache.has(key):
		return _flag_cache[key]
	var cloth = get_sprite("flags", "nations", "cloth_%s.png" % c)
	var k = get_sprite("flags", "nations", "emblem_%s_k.png" % em)
	var w = get_sprite("flags", "nations", "emblem_%s_w.png" % em)
	if k == null or w == null:   # an emblem no longer drawn (an older save): the crown
		k = get_sprite("flags", "nations", "emblem_crown_k.png")
		w = get_sprite("flags", "nations", "emblem_crown_w.png")
	if cloth == null or k == null or w == null:
		_flag_cache[key] = null
		return null
	var img: Image = cloth.tex.get_image()
	img.convert(Image.FORMAT_RGBA8)
	var ik: Image = k.tex.get_image()
	ik.convert(Image.FORMAT_RGBA8)
	var iw: Image = w.tex.get_image()
	iw.convert(Image.FORMAT_RGBA8)
	var S := Color(sec)
	var em_img := Image.create(ik.get_width(), ik.get_height(), false, Image.FORMAT_RGBA8)
	for y in ik.get_height():
		for x in ik.get_width():
			var a := ik.get_pixel(x, y)
			if a.a <= 0.0:
				continue
			var b := iw.get_pixel(x, y)
			em_img.set_pixel(x, y, Color(a.r + (b.r - a.r) * S.r, a.g + (b.g - a.g) * S.g, a.b + (b.b - a.b) * S.b, a.a))
	img.blend_rect(em_img, Rect2i(Vector2i.ZERO, em_img.get_size()), Vector2i.ZERO)
	var tex := ImageTexture.create_from_image(img)
	_flag_cache[key] = tex
	return tex


static var _crown_cache := {}

## 0.29.0 (Capture All Crowns): a player's crown: the flag's crown emblem filled with the nation's color, trimmed to it.
static func crown_texture(col: String):
	var key := col.trim_prefix("#").to_lower()
	if _crown_cache.has(key):
		return _crown_cache[key]
	var k = get_sprite("flags", "nations", "emblem_crown_k.png")
	var w = get_sprite("flags", "nations", "emblem_crown_w.png")
	if k == null or w == null:
		_crown_cache[key] = null
		return null
	var ik: Image = k.tex.get_image()
	ik.convert(Image.FORMAT_RGBA8)
	var iw: Image = w.tex.get_image()
	iw.convert(Image.FORMAT_RGBA8)
	var S := Color(col)
	var img := Image.create(ik.get_width(), ik.get_height(), false, Image.FORMAT_RGBA8)
	for y in ik.get_height():
		for x in ik.get_width():
			var a := ik.get_pixel(x, y)
			if a.a <= 0.0:
				continue
			var b := iw.get_pixel(x, y)
			img.set_pixel(x, y, Color(a.r + (b.r - a.r) * S.r, a.g + (b.g - a.g) * S.g, a.b + (b.b - a.b) * S.b, a.a))
	var used := img.get_used_rect()
	if used.size.x > 0:
		var side := maxi(used.size.x, used.size.y)
		var sq := Image.create(side, side, false, Image.FORMAT_RGBA8)
		sq.blit_rect(img, used, Vector2i((side - used.size.x) / 2, (side - used.size.y) / 2))
		img = sq
	var tex := ImageTexture.create_from_image(img)
	tex.set_meta("square", true)
	_crown_cache[key] = tex
	return tex


# --- effects (0.19.7): pixel-art strips in assets/art/fx/common/ ----------------------------------------------------

static var _fx_info := {}

## An effect strip with its frames ({tex, frames, fw, fh, scale...}), or null when there is none.
static func fx_info(name: String):
	if not _fx_info.has(name):
		var sp = get_sprite("fx", "common", name + ".png")
		if sp != null:
			var m: Dictionary = (JSON.parse_string(FileAccess.get_file_as_string("res://assets/art/fx/common/manifest.json")) as Dictionary).images[name + ".png"]
			sp = sp.duplicate()
			sp.merge(m)
		_fx_info[name] = sp
	return _fx_info[name]


## Draw frame `frame` (wraps) of effect `name` centred on `at`, `size` world units across its longer side (0: as made),
## tinted `col`, mirrored if `flip`, turned by `rot`. False when the effect has no picture (draw the old shapes).
static func fx(ci: CanvasItem, name: String, at: Vector2, frame: int, size := 0.0, col := Color.WHITE, flip := false, rot := 0.0) -> bool:
	var e = fx_info(name)
	if e == null:
		return false
	var n := int(e.frames)
	var fw: float = e.fw
	var fh: float = e.fh
	var k: float = (size / maxf(fw, fh)) if size > 0.0 else 1.0 / float(e.scale)
	ci.draw_set_transform(at, rot, Vector2(-k if flip else k, k))
	ci.draw_texture_rect_region(e.tex, Rect2(-fw / 2, -fh / 2, fw, fh), Rect2((posmod(frame, n)) * fw, 0, fw, fh), col)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	return true


## The frame of an effect `age` seconds old that plays once over `dur` seconds (the last frame after).
static func fx_frame(name: String, age: float, dur: float) -> int:
	var e = fx_info(name)
	var n := int(e.frames) if e != null else 1
	return clampi(int(age / maxf(dur, 0.001) * n), 0, n - 1)
