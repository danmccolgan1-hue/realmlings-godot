extends RefCounted
## 0.33.0: the main menu's campfire picture (MenuBackdrop): its art is there, it covers the screen centred, the
## fire frames fit their sheet, each pair of eyes is inside the shut-eyes patch, and a blink runs half, shut,
## shut, half and then the eyes are open again.


func run() -> Array:
	var errs := []
	for f in ["menu_bg.png", "menu_fire.png", "menu_eyes_shut.png"]:
		if not ResourceLoader.exists(MenuBackdrop.DIR + f):
			errs.append("no " + f)
	var fire: Texture2D = load(MenuBackdrop.DIR + "menu_fire.png")
	if fire and fire.get_size() != MenuBackdrop.FIRE_SIZE * Vector2(4, 3):
		errs.append("the fire sheet is %s" % fire.get_size())
	var shut: Texture2D = load(MenuBackdrop.DIR + "menu_eyes_shut.png")
	if shut:
		var area := Rect2(MenuBackdrop.SHUT_AT, shut.get_size())
		for r in MenuBackdrop.EYES:
			if not area.encloses(r):
				errs.append("eyes %s are outside the shut-eyes patch" % r)
	var b := MenuBackdrop.new()
	b.set_anchors_preset(Control.PRESET_TOP_LEFT)   # (not on a screen: a size of its own)
	b.size = Vector2(1920, 1200)   # (taller than 16:9: cut at the sides)
	var f := b.fit()
	if absf(f[0] - 1200.0 / 720.0) > 0.001 or absf(f[1].y) > 0.001 or f[1].x >= 0.0:
		errs.append("fit 1920×1200: %s" % [f])
	b.next_blink = [1.0]
	var seen := []
	for k in 6:
		b.t = 1.0 + (k + 0.5) / MenuBackdrop.FIRE_FPS
		seen.append(b.shut_amount(0))
	if seen != [0.5, 1.0, 1.0, 0.5, 0.0, 0.0]:
		errs.append("a blink: %s" % [seen])
	b.t = 0.5
	if b.shut_amount(0) != 0.0:
		errs.append("shut before the blink")
	b.free()
	return errs
