class_name WalkArt
extends RefCounted
## 0.34.0: the soldiers' hand-drawn walks (Daniel drew every unit's walk with every armor and weapon in Pixelorama;
## a converter made game-ready sheets: assets/art/walk/<unit>/, with its manifest.json). Each unit draws a stack of
## sheets at the same spot: a body for its armor (and horse, or Ogre skin), then its weapons, shield and hands, in
## the order below. Everything without a sheet keeps the older drawing (Art: one still weapon picture per direction
## in the fist of the unit's sheet, and the vest recolored for the armor).
##
## Sheets: 2 rows (0 walking toward the camera, the game's "dr"; 1 walking away, "ur"), 8 frames (the first is how it
## stands), cells fw × fh with 2 px between, the feet at (ax, ay). Left-facing directions mirror the rows (Art.anim_dir).

const DIR := "res://assets/art/walk/"
## Image pixels per world unit, by unit: Realm, Swamp and Ogre sheets are at the older sheets' scale; Wood and the
## Champion are drawn half the size of their older sheets (k 2), so twice as big here; the Rider was enlarged on
## purpose (Daniel: he looked small beside the others), so he is at the Realm soldiers' scale and comes out bigger.
const SCALE := {"realm_soldier": 4.0292, "rider": 4.0292, "swamp_soldier": 4.3397, "ogre": 3.5619,
	"wood_soldier": 5.7748 / 2.0, "champion": 5.7748 / 2.0}
## Rows drawn the other way round (the Champion walks away to the left, as his older sheet did).
const MIRROR_ROWS := {"champion": [1]}
const ROWS := ["toward", "away"]
## Horses' sheet names (riding is the Rouncey); Ogres' skins by the same horse slot (Swampfeet and Mossback keep
## the plain look, Daniel).
const HORSE := {"riding": "rouncey", "arabian": "arabian", "mongolian": "mongolian", "friesian": "friesian", "percheron": "percheron"}
const SKIN := {"friesian": "bloodknuckle", "percheron": "leviathan"}
const BODY := {"realm_soldier": ["leather", "chain", "plate"], "rider": ["leather", "chain", "plate"],
	"swamp_soldier": ["staghide", "wyvern", "dragonbone"], "ogre": ["staghide", "wyvern", "dragonbone"],
	"wood_soldier": ["spiritweave", "mithril", "mithril"], "champion": ["ornate", "ornate", "ornate"]}
## A weapon drawn with another's sheet on a row its own is missing, by unit: {weapon: {row: stand-in}}. (0.34.1:
## empty again: the Swampling's war axe walking toward was drawn all along, in the file named for the battle axe.)
const STAND_IN := {}

static var _man = null
static var _tex := {}
static var _plans := {}


static func manifest() -> Dictionary:
	if _man == null:
		var txt := FileAccess.get_file_as_string(DIR + "manifest.json")
		_man = JSON.parse_string(txt) if txt != "" else {}
		if not _man is Dictionary:
			_man = {}
	return _man


## Whether unit u has sheet `name` with row r drawn.
static func has_row(u: String, name: String, r: int) -> bool:
	var S: Dictionary = manifest().get(u, {}).get("sheets", {})
	return S.has(name) and (S[name] as Array).has(ROWS[r])


static func tex(u: String, name: String):
	var key := u + "/" + name
	if not _tex.has(key):
		var path := DIR + key + ".png"
		_tex[key] = load(path) if ResourceLoader.exists(path) else null
	return _tex[key]


## Which unit's sheets a soldier uses: by race, and cavalry (Rider, Ogre, Champion) or not. "" for anything else.
static func unit_of(race: String, cav: bool) -> String:
	match race:
		"realm":
			return "rider" if cav else "realm_soldier"
		"swamp":
			return "ogre" if cav else "swamp_soldier"
		"wood":
			return "champion" if cav else "wood_soldier"
	return ""


static func _two_handed(w: String) -> bool:
	var W = GameData.c("WEAPONS").get(w)
	return W is Dictionary and W.get("twoH", false)


## What to draw for a soldier: {u, sc, rows: [toward layers or null, away layers or null]} (a row's layers are
## sheet names, bottom first; null: that row keeps the older drawing). null when the unit has no sheets at all.
## g: {race, cav, main, off, shield, horse, look} (off, shield, horse may be "").
static func plan(g: Dictionary):
	var key := "%s|%s|%s|%s|%s|%s|%s" % [g.race, g.cav, g.main, g.get("off", ""), g.get("shield", ""), g.get("horse", ""), g.get("look", 0)]
	if _plans.has(key):
		return _plans[key]
	var out = _make_plan(g)
	_plans[key] = out
	return out


static func _make_plan(g: Dictionary):
	var u := unit_of(str(g.race), bool(g.cav))
	if u == "" or not manifest().has(u) or str(g.get("main", "")) == "":
		return null
	var main := str(g.main)
	if u == "champion" and not manifest()[u].get("weapons", {}).has(main):   # (Champions carry champion weapons only:
		main = "champsword"                                                   # the game gives them the Champion's Sword)
	var off := str(g.get("off", ""))
	var shield := str(g.get("shield", ""))
	# the game's own rules (game.gd design_stats): no off-hand or shield with a two-handed weapon, no off-hand
	# with the Shield of Sham
	if _two_handed(main):
		off = ""
		shield = ""
	if shield == "sham":
		off = ""
	var horse := str(g.get("horse", ""))
	if horse == "" or not HORSE.has(horse):
		horse = "riding"
	var look := clampi(int(g.get("look", 0)), 0, 2)
	var arm: String = BODY[u][look]
	var body := "body_" + arm
	if u == "rider":
		body = "body_%s_%s" % [HORSE[horse], arm]
	var skin: String = SKIN.get(horse, "ogre")
	if u == "ogre":
		body = "body_%s_%s" % [skin, arm]
	var rows := []
	for r in 2:
		rows.append(_row(u, r, body, main, off, shield, skin, arm))
	if rows[0] == null and rows[1] == null:
		return null
	return {"u": u, "sc": float(SCALE[u]), "rows": rows}


## One row's layers, bottom first, or null when the body or a held thing has no sheet for it.
static func _row(u: String, r: int, body: String, main: String, off: String, shield: String, skin: String, arm: String):
	if not has_row(u, body, r):
		return null
	var mw: String = STAND_IN.get(u, {}).get(main, {}).get(r, main)
	var ow: String = STAND_IN.get(u, {}).get(off, {}).get(r, off) if off != "" else ""
	# every held thing must be drawn on this row (front, or behind the body)
	if not (has_row(u, "w_" + mw, r) or has_row(u, "w_%s_back" % mw, r)):
		return null
	if ow != "" and not (has_row(u, "w_%s_off" % ow, r) or has_row(u, "w_%s_off_back" % ow, r)):
		return null
	if shield != "" and not (has_row(u, "w_" + shield, r) or has_row(u, "w_%s_back" % shield, r)):
		return null
	var L := []
	var add := func(n: String):
		if has_row(u, n, r):
			L.append(n)
	# behind the body: the shield's back, the main weapon's back, the second weapon's back
	if shield != "":
		add.call("w_%s_back" % shield)
	add.call("w_%s_back" % mw)
	if ow != "":
		add.call("w_%s_off_back" % ow)
	L.append(body)
	# in front: the second weapon, the shield, (the Ogre's left hand), the main weapon (always over shields:
	# Daniel, 2026-12-12), (the Ogre's right hand, the Rider's rein hand)
	if ow != "":
		add.call("w_%s_off" % ow)
	if shield != "":
		add.call("w_" + shield)
	var W: Dictionary = manifest().get(u, {}).get("weapons", {}).get(mw, {})
	var ogre_hands: bool = u == "ogre" and r == 0 and W.get("hand_right", true) != false
	if ogre_hands:   # (walking toward: his hands over the hafts; walking away they are already cut away)
		if ow != "":
			var own := "w_%s_hand_left_%s" % [ow, skin]
			add.call(own if has_row(u, own, r) else "hand_%s_left_grip" % skin)
		else:
			add.call("hand_%s_left_open" % skin)
	add.call("w_" + mw)
	if ogre_hands:
		add.call("hand_%s_right" % skin)
	if u == "rider":
		add.call("hand_" + arm)
	return L


## Draw a planned soldier: row r (0 toward, 1 away), frame fi, mirrored when flip, its feet on `at`.
## tint (0.42.3): the owner's colour over the body's painted parts (`nc_<body>` sheets, tools/art/nation_colors.py).
static func draw(ci: CanvasItem, p: Dictionary, at: Vector2, r: int, fi: int, flip: bool, size_mul := 1.0, alpha := 1.0, tint := Color.TRANSPARENT, rot := 0.0, mod := Color.WHITE, risen := false) -> void:
	var d: Dictionary = manifest()[p.u]
	if MIRROR_ROWS.get(p.u, []).has(r):
		flip = not flip
	var sp := {"scale": p.sc, "fw": float(d.fw), "fh": float(d.fh), "pad": float(d.get("pad", 2)), "ax": float(d.ax), "ay": float(d.ay)}
	for n in p.rows[r]:
		var t = tex(p.u, n)
		if t == null:
			continue
		var m := mod if str(n).begins_with("body") else Color.WHITE
		if risen and (str(n).begins_with("body") or str(n).begins_with("hand")):   # 0.44.2: the Risen Dead's own skin
			var rz = tex(p.u, "rz_" + str(n))   # (tools/art/risen_skin.py: Realmlings green, Swamplings blackish brown)
			if rz != null:
				t = rz
				m = Color.WHITE
		sp.tex = t
		Art.draw_frame(ci, sp, at, r, fi % int(d.get("frames", 8)), flip, size_mul, alpha, m, rot)
		if tint.a > 0 and str(n).begins_with("body"):
			var nc = tex(p.u, "nc_" + str(n))
			if nc != null:
				sp.tex = nc
				Art.draw_frame(ci, sp, at, r, fi % int(d.get("frames", 8)), flip, size_mul, alpha, tint, rot)


## 0.36.0: a planned soldier as a picture for buttons (train, queue, Codex): his standing pose walking toward you,
## every layer of it, cut to the figure, square, at most 128 px. Made once for each set of layers.
static var _portraits := {}

static func portrait(p: Dictionary, tint := Color.TRANSPARENT):
	if p.rows[0] == null:
		return null
	var key := str(p.u) + "|" + ",".join(PackedStringArray(p.rows[0])) + "|" + tint.to_html()
	if _portraits.has(key):
		return _portraits[key]
	var d: Dictionary = manifest()[p.u]
	var fw := int(d.fw)
	var fh := int(d.fh)
	var img := Image.create(fw, fh, false, Image.FORMAT_RGBA8)
	for n in p.rows[0]:
		var t = tex(p.u, n)
		if t == null:
			continue
		var src: Image = (t as Texture2D).get_image()
		if src == null:
			continue
		if src.is_compressed():
			src.decompress()
		src.clear_mipmaps()
		if src.get_format() != Image.FORMAT_RGBA8:
			src.convert(Image.FORMAT_RGBA8)
		img.blend_rect(src, Rect2i(0, 0, fw, fh), Vector2i.ZERO)
		if tint.a > 0 and str(n).begins_with("body") and tex(p.u, "nc_" + str(n)) != null:   # (0.42.3: the nation's colour)
			var nc: Image = (tex(p.u, "nc_" + str(n)) as Texture2D).get_image()
			if nc.is_compressed():
				nc.decompress()
			nc.clear_mipmaps()
			nc.convert(Image.FORMAT_RGBA8)
			var cut := nc.get_region(Rect2i(0, 0, fw, fh))
			for y in fh:
				for x in fw:
					var c := cut.get_pixel(x, y)
					if c.a > 0:
						cut.set_pixel(x, y, Color(c.r * tint.r, c.g * tint.g, c.b * tint.b, c.a))
			img.blend_rect(cut, Rect2i(0, 0, fw, fh), Vector2i.ZERO)
	var r := img.get_used_rect()
	if r.size.x <= 0 or r.size.y <= 0:
		_portraits[key] = null
		return null
	var side := maxi(r.size.x, r.size.y) + 4
	var sq := Image.create(side, side, false, Image.FORMAT_RGBA8)
	sq.blend_rect(img, r, Vector2i((side - r.size.x) / 2, side - r.size.y - 2))   # (standing on the bottom)
	if side > 128:
		sq.resize(128, 128, Image.INTERPOLATE_LANCZOS)
	var out := ImageTexture.create_from_image(sq)
	_portraits[key] = out
	return out


## How tall a planned soldier stands above his feet (world units, at size 1).
static func top(p: Dictionary) -> float:
	return float(manifest()[p.u].ay) / float(p.sc)
