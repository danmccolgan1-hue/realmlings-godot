extends RefCounted
## 0.48.0: the main menu's "Update available" pop-up: which versions are newer, and which pages count as the game's on itch.io.

const U := preload("res://scripts/core/updates.gd")


func run() -> Array:
	var errs := []
	for x in [["0.48.1", "0.48.0", true], ["0.48.10", "0.48.9", true], ["0.49.0", "0.48.12", true], ["1.0", "0.99.9", true], ["0.48.0", "0.48.0", false],
			["0.47.22", "0.48.0", false], ["", "0.48.0", false], ["17", "x", false], ["<null>", "0.48.0", false], ["0.48", "0.48.0", false]]:
		if U.newer(x[0], x[1]) != x[2]:
			errs.append("%s newer than %s: %s" % [x[0], x[1], not x[2]])
	for x in [["https://Dan.itch.io/realmlings", "dan/realmlings"], ["https://dan.itch.io/realm-lings/", "dan/realm-lings"], ["", ""], ["http://dan.itch.io/x", ""],
			["https://evil.com/dan.itch.io/x", ""], ["https://dan.itch.io.evil.com/x", ""], ["https://dan.itch.io/", ""]]:
		if U.target(x[0]) != x[1]:
			errs.append("page %s: '%s'" % [x[0], U.target(x[0])])
	var C := U.config()
	if not C.has("page") or str(C.get("channel", "")) == "":
		errs.append("data/update.json: %s" % [C])
	elif str(C.page) != "" and U.target(str(C.page)) == "":
		errs.append("data/update.json's page isn't a game's page on itch.io: %s" % C.page)
	return errs
