extends RefCounted
class_name TestRecord
## Re-recording the trace fixtures (2026-12-06, when the web game was retired as the reference). With RECORD=1 in
## the environment, the trace tests (play, economy, setup, war, ai, siege, dipl) store what this game does in place
## of what the fixture says, and write the fixture back; the tests then guard against accidental changes. Re-record
## after an intended rule change, and look over the fixtures' diff before committing:
##   RECORD=1 godot --headless --path . --script res://tests/run_tests.gd

static var on := OS.get_environment("RECORD") == "1"


## Overwrite want's fields (but its time) with copies of got's (a snapshot may hold the game's own arrays, which the
## game goes on changing).
static func take(want: Dictionary, got: Dictionary) -> void:
	for k in got:
		if k != "t":
			want[k] = copy(got[k])


static func copy(v):
	return v.duplicate(true) if v is Array or v is Dictionary else v


## Write fixture fx back to path (keys in their order; tools/reformat keeps one value a line, like the originals).
static func write(path: String, fx: Dictionary) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(JSON.stringify(fx, "", false))
	f.close()
