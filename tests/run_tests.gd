extends SceneTree
## Headless test runner: godot --headless --path . --script res://tests/run_tests.gd
## Each test file in TESTS has a run() -> Array[String] returning failure messages (empty = pass).

const TESTS := ["res://tests/test_world_gen.gd", "res://tests/test_briefing.gd", "res://tests/test_economy.gd", "res://tests/test_play.gd", "res://tests/test_save.gd", "res://tests/test_tutorial.gd", "res://tests/test_decor.gd", "res://tests/test_setup.gd", "res://tests/test_war.gd", "res://tests/test_ai.gd", "res://tests/test_siege.gd", "res://tests/test_dipl.gd", "res://tests/test_ui.gd", "res://tests/test_replay.gd", "res://tests/test_build.gd", "res://tests/test_races.gd", "res://tests/test_determinism.gd", "res://tests/test_net.gd", "res://tests/test_seats.gd", "res://tests/test_lockstep.gd", "res://tests/test_mp_dipl.gd", "res://tests/test_playtest17.gd", "res://tests/test_terrain18.gd", "res://tests/test_quests.gd", "res://tests/test_server.gd", "res://tests/test_dmath.gd", "res://tests/test_mp_events.gd", "res://tests/test_v197b.gd", "res://tests/test_near.gd", "res://tests/test_dec06.gd", "res://tests/test_v021.gd", "res://tests/test_scenarios.gd", "res://tests/test_editor.gd", "res://tests/test_triggers.gd", "res://tests/test_map_edit.gd", "res://tests/test_ai_rules.gd", "res://tests/test_campaign.gd", "res://tests/test_victory.gd", "res://tests/test_barter.gd", "res://tests/test_join_war.gd", "res://tests/test_codex.gd", "res://tests/test_menu_backdrop.gd", "res://tests/test_walk_art.gd", "res://tests/test_v037.gd", "res://tests/test_v039.gd", "res://tests/test_v040.gd", "res://tests/test_v041.gd", "res://tests/test_v042.gd", "res://tests/test_v043.gd", "res://tests/test_v044.gd", "res://tests/test_v047.gd", "res://tests/test_v0476.gd", "res://tests/test_v0479.gd", "res://tests/test_v04710.gd", "res://tests/test_v04711.gd", "res://tests/test_v04712.gd", "res://tests/test_v04713.gd", "res://tests/test_v04715.gd", "res://tests/test_v04717.gd", "res://tests/test_v04718.gd", "res://tests/test_v04721.gd", "res://tests/test_v048_walls.gd", "res://tests/test_v048_updates.gd"]

## 0.35.1: counts the script errors while a test runs. A test whose run() is declared `-> Array` and stops on a
## script error hands back an empty Array, which looked like a pass; now any script error fails the test.
class ErrorCount extends Logger:
	var n := 0
	func _log_error(_function: String, _file: String, _line: int, _code: String, _rationale: String, _editor_notify: bool, error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		if error_type == ERROR_TYPE_SCRIPT:
			n += 1


func _initialize() -> void:
	_run.call_deferred()   # (0.23.0: once the tree is up, so a test can add a scene and have its _ready called)


func _run() -> void:
	var failures := 0
	var script_errors := ErrorCount.new()
	OS.add_logger(script_errors)
	Game.QUESTS = false     # (quests are a game option: tests/test_quests.gd turns them on for itself)
	# a script that doesn't compile fails the run (its tests could otherwise pass vacuously)
	for dir in ["res://scripts/core/", "res://scripts/gen/", "res://scripts/sim/", "res://scripts/view/", "res://scripts/ui/", "res://scripts/net/", "res://scripts/editor/"]:
		for f in DirAccess.get_files_at(dir):
			if f.ends_with(".gd"):
				var sc: GDScript = load(dir + f)
				if sc == null or not sc.can_instantiate():
					failures += 1
					print("FAIL does not compile: ", dir + f)
	for path in TESTS:
		var ts: GDScript = load(path)
		if ts == null or not ts.can_instantiate():
			failures += 1
			print("FAIL does not compile: ", path)
			continue
		var t = ts.new()
		script_errors.n = 0
		Duel.use_rules(true)   # (a test may switch to the old battle rules for itself)
		var res = await t.run()   # (0.47.9: a test may wait for frames)
		if not (res is Array) or script_errors.n > 0:   # (a script error stops run() part way: not a pass, whatever it returned)
			failures += 1
			print("FAIL ", path)
			print("    stopped with a script error (see above)")
			if res is Array:
				for e in res.slice(0, 20):
					print("    ", e)
			continue
		var errs: Array = res
		if errs.is_empty():
			print("PASS ", path)
		else:
			failures += errs.size()
			print("FAIL ", path)
			for e in errs.slice(0, 20):
				print("    ", e)
	print("%d test file(s), %d failure(s)" % [TESTS.size(), failures])
	quit(1 if failures > 0 else 0)
