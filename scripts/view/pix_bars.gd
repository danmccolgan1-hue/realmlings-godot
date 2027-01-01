extends RefCounted
## 0.47.21: Daniel's bar frames on the map (marks/common/bar_*.png, plate_power.png). A frame keeps its two ends as he
## drew them and only its plain middle is stretched; its empty channel fills with flat color, a light pixel row on top
## and a dark one below. `px` = map units per pixel of the picture. Only draws: reads and changes no game state.

const OL := Color("#3a2a18")
# b: the picture's outline in its file; ch: the empty channel inside it; l / r: where the stretched middle starts and ends
const SPEC := {
	"bar_cast": {"b": Rect2(4, 2, 56, 11), "ch": Rect2(10, 5, 44, 5), "l": 13, "r": 51},
	"bar_small": {"b": Rect2(4, 2, 56, 11), "ch": Rect2(9, 5, 46, 5), "l": 12, "r": 52},
	"bar_large": {"b": Rect2(18, 1, 156, 30), "ch": Rect2(29, 11, 135, 12), "l": 32, "r": 161},
	"bar_battle": {"b": Rect2(6, 2, 227, 36), "ch": Rect2(26, 11, 188, 19), "l": 32, "r": 208},
	"plate_power": {"b": Rect2(0, 0, 58, 22), "ch": Rect2(9, 2, 40, 18), "l": 12, "r": 46},
}


## Frame `name` with its channel w wide, centered on c; parts: [[from, to, color], ...] in parts of the channel (0 to 1).
## Returns the channel's place, or an empty one when the picture is missing (then nothing was drawn).
static func draw(ci: CanvasItem, name: String, c: Vector2, w: float, px: float, parts := [], tint := Color.WHITE) -> Rect2:
	var sp = Art.get_sprite("marks", "common", name + ".png")
	if sp == null:
		return Rect2()
	var S: Dictionary = SPEC[name]
	var b: Rect2 = S.b
	var ch: Rect2 = S.ch
	var out := Rect2(c - Vector2(w, ch.size.y * px) / 2, Vector2(w, ch.size.y * px))
	var x0 := out.position.x - (ch.position.x - b.position.x) * px
	var y0 := out.position.y - (ch.position.y - b.position.y) * px
	var lw: float = (float(S.l) - b.position.x) * px
	var rw: float = (b.end.x - float(S.r)) * px
	var full := w + (b.size.x - ch.size.x) * px
	var h := b.size.y * px
	ci.draw_texture_rect_region(sp.tex, Rect2(x0 + lw, y0, maxf(0.0, full - lw - rw), h), Rect2(S.l, b.position.y, float(S.r) - float(S.l), b.size.y), tint)
	ci.draw_texture_rect_region(sp.tex, Rect2(x0, y0, lw, h), Rect2(b.position.x, b.position.y, float(S.l) - b.position.x, b.size.y), tint)
	ci.draw_texture_rect_region(sp.tex, Rect2(x0 + full - rw, y0, rw, h), Rect2(S.r, b.position.y, b.end.x - float(S.r), b.size.y), tint)
	for p in parts:
		var f0 := clampf(float(p[0]), 0.0, 1.0)
		var f1 := clampf(float(p[1]), 0.0, 1.0)
		if f1 <= f0:
			continue
		var r := Rect2(out.position.x + w * f0, out.position.y, w * (f1 - f0), out.size.y)
		var col: Color = p[2]
		ci.draw_rect(r, col)
		var row := maxf(px, out.size.y * 0.16)
		ci.draw_rect(Rect2(r.position, Vector2(r.size.x, row)), col.lightened(0.35))
		ci.draw_rect(Rect2(r.position + Vector2(0, r.size.y - row), Vector2(r.size.x, row)), col.darkened(0.3))
	return out
