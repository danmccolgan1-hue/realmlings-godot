class_name Updates
extends Node
## 0.48.0 (Daniel): is a newer Realmlings out on itch.io? The main menu asks once when it opens and shows a pop-up whose
## Download button opens the game's page in the browser. data/update.json says where: "page" (https://<name>.itch.io/<game>) and "channel"
## (what tools/itch/upload_itch.ps1 sends the builds to; that script reads the same file). Without a page, offline, or with
## no answer, nothing shows. itch.io answers {"latest": "0.48.1"}, the --userversion of the newest build.
## (Loaded with preload, not by class name: a freshly pulled copy whose editor hasn't rescanned its classes still runs.)

signal found(version: String)

const FILE := "res://data/update.json"
const API := "https://itch.io/api/1/x/wharf/latest?target=%s&channel_name=%s"

var api := API


static func config() -> Dictionary:
	var d = JSON.parse_string(FileAccess.get_file_as_string(FILE)) if FileAccess.file_exists(FILE) else null
	return d if d is Dictionary else {}


## "https://daniel.itch.io/realmlings" -> "daniel/realmlings"; "" when it isn't a game's page on itch.io.
static func target(page: String) -> String:
	var r := RegEx.create_from_string("^https://([A-Za-z0-9_-]+)\\.itch\\.io/([A-Za-z0-9_-]+)/?$")
	var m := r.search(page.strip_edges())
	return "%s/%s" % [m.get_string(1).to_lower(), m.get_string(2).to_lower()] if m else ""


## Is version a newer than b? Number by number: 0.48.10 is newer than 0.48.9.
static func newer(a: String, b: String) -> bool:
	var x := a.strip_edges().trim_prefix("v").split(".")
	var y := b.strip_edges().trim_prefix("v").split(".")
	for i in maxi(x.size(), y.size()):
		var p := x[i] if i < x.size() else "0"
		var q := y[i] if i < y.size() else "0"
		if not p.is_valid_int() or not q.is_valid_int():
			return false
		if int(p) != int(q):
			return int(p) > int(q)
	return false


static func mine() -> String:
	return str(ProjectSettings.get_setting("application/config/version", ""))


## Ask itch.io; `found` comes only when there is a newer version than this one.
func check(C := config()) -> void:
	var t := target(str(C.get("page", "")))
	if t == "":
		return
	var h := HTTPRequest.new()
	h.timeout = 15.0
	h.body_size_limit = 4096
	add_child(h)
	h.request_completed.connect(func(result: int, code: int, _heads: PackedStringArray, body: PackedByteArray):
		h.queue_free()
		if result != HTTPRequest.RESULT_SUCCESS or code != 200:
			return
		var d = JSON.parse_string(body.get_string_from_utf8())
		var v := str(d.get("latest", "")) if d is Dictionary else ""
		if newer(v, mine()):
			found.emit(v))
	if h.request(api % [t.uri_encode().replace("%2F", "/"), str(C.get("channel", "windows")).uri_encode()], ["User-Agent: Realmlings"]) != OK:
		h.queue_free()


## The game's page in the player's browser.
static func open_page() -> void:
	var page := str(config().get("page", ""))
	if target(page) != "":
		OS.shell_open(page)
