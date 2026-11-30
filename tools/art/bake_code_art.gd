extends SceneTree
## Bakes the map pictures that used to be drawn with code every frame into image files, like the rest of the game's
## art: the townsfolk (assets/art/townsfolk/<race>/) and the landmarks (assets/art/landmarks/common/). Each picture is
## drawn by the same code the game used (MapTown.bake_jobs, MapLandmarks.bake_jobs), at its scale in picture pixels
## per world unit, cropped, and written with its manifest.json (anchor and scale), so pixel art can later replace it
## file by file.
##
## Needs a renderer (not --headless):
##   godot --path . --script res://tools/art/bake_code_art.gd
## (on Linux without a screen: xvfb-run -a godot --path . --rendering-driver opengl3 --script ...)
## Then open the project in Godot once (or run godot --headless --path . --import) to import the new pictures.

const PAD := 8

var jobs := []
var views := []
var frames := 0


class Painter extends Node2D:
	var paint: Callable
	func _draw() -> void:
		paint.call(self)


func _initialize() -> void:
	MapTown.bake_jobs(jobs)
	MapLandmarks.bake_jobs(jobs)
	for j in jobs:
		var r: Rect2 = j.rect
		var vp := SubViewport.new()
		vp.transparent_bg = true
		vp.disable_3d = true
		vp.size = Vector2i(ceili(r.size.x * j.scale) + PAD * 2, ceili(r.size.y * j.scale) + PAD * 2)
		vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		var n := Painter.new()
		n.paint = j.paint
		n.scale = Vector2.ONE * j.scale
		n.position = -r.position * j.scale + Vector2(PAD, PAD)
		vp.add_child(n)
		root.add_child(vp)
		views.append([j, vp, n.position])


func _process(_d: float) -> bool:
	frames += 1
	if frames < 4:
		return false
	var manifests := {}
	for e in views:
		var j: Dictionary = e[0]
		var vp: SubViewport = e[1]
		var origin: Vector2 = e[2]
		var img := vp.get_texture().get_image()
		img.convert(Image.FORMAT_RGBA8)
		var used := img.get_used_rect()
		if used.size.x <= 0:
			push_error("bake: %s/%s/%s drew nothing" % [j.cat, j.race, j.file])
			continue
		used = used.grow(1).intersection(Rect2i(Vector2i.ZERO, img.get_size()))
		if used.position.x == 0 or used.position.y == 0 or used.end.x == img.get_width() or used.end.y == img.get_height():
			push_error("bake: %s/%s/%s is cut off at its box; make its rect bigger" % [j.cat, j.race, j.file])
		var out := img.get_region(used)
		var dir := "res://assets/art/%s/%s/" % [j.cat, j.race]
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
		out.save_png(dir + j.file)
		var key := dir
		if not manifests.has(key):
			manifests[key] = {}
		manifests[key][j.file] = {"w": out.get_width(), "h": out.get_height(),
			"ax": snappedf(origin.x - used.position.x, 0.01), "ay": snappedf(origin.y - used.position.y, 0.01), "scale": j.scale}
	for dir in manifests:
		var f := FileAccess.open(dir + "manifest.json", FileAccess.WRITE)
		f.store_string(JSON.stringify({"images": manifests[dir]}, "  ", false) + "\n")
		f.close()
		print("baked %d pictures into %s" % [manifests[dir].size(), dir])
	quit()
	return false
