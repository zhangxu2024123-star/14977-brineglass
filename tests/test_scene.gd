extends SceneTree
## BRINEGLASS (14977) - headless real-scene / input-path checks.
## Run: godot --headless --path reference --script "$PWD/tests/test_scene.gd"
## Instantiates the real main.tscn, then drives its documented _input and
## bridge methods synchronously. No renderer or audio device is required.

const DT: float = 1.0 / 60.0
var main = null
var passed: int = 0
var failed: int = 0
var total: int = 0


func _initialize() -> void:
	print("# BRINEGLASS 14977 real-scene / input-path tests")
	_run.call_deferred()


func _run() -> void:
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	check("scene instantiates with title screen and loaded model", main != null and main.screen == "title" and main.core != null and main.core.status == "ready")
	check("all 9 original WAVs loaded and 12-player SFX pool built", main.audio_streams.size() == 9 and main.sfx_players.size() == 12)
	check("title state starts with an empty input/result layer", main.paused == false and main.fx.is_empty() and main.result_snapshot.is_empty())
	check("record loader returns numeric fields (even on a fresh profile)", main.best_score >= 0 and main.victories >= 0 and main.defeats >= 0)

	# Mouse click on the title plate path.
	_send_click(main._start_rect().get_center())
	check("left click on the amber title plate starts a new run", main.screen == "playing" and main.core.status == "playing" and main.core.time == 0.0 and main.paused == false)

	# Pause with ESC; paused physics must not advance the model.
	main._advance_core(DT, {"move": Vector2.ZERO, "aim": Vector2.RIGHT, "fire": false, "shield": false})
	var t_before: float = main.core.time
	_send_key(KEY_ESCAPE)
	check("ESC while playing opens the hold-breath overlay", main.paused == true and main.screen == "playing")
	main._physics_process(0.25)
	check("paused _physics_process does not advance the simulation", main.core.time == t_before and main.paused == true)
	_send_key(KEY_ESCAPE)
	check("ESC again resumes the same run", main.paused == false and main.core.time == t_before)

	# R -> reload path through _input.
	for i in range(12):
		main._advance_core(DT, {"move": Vector2.ZERO, "aim": Vector2.RIGHT, "fire": true, "shield": false})
	check("scene bridge fires and spends ammo through the public model", main.core.shots_fired == 2 and main.core.ammo == 6)
	_send_key(KEY_R)
	check("R key routes to try_reload and starts the reload", main.core.reloading == true and main.core.ammo == 6)

	# SPACE -> dash path through _input.
	main.core.dash_cd = 0.0
	var dash_before: int = main.core.dashes_used
	_send_key(KEY_SPACE)
	check("SPACE key triggers a real dash without moving the stick", main.core.dashes_used == dash_before + 1 and main.core.dash_cd > 0.9)

	# E -> Sunburst path through _input.
	main.core.pulse_charge = main.core.pulse_max
	_send_key(KEY_E)
	check("E key spends a full Sunburst and resets its charge", main.core.pulses_used == 1 and main.core.pulse_charge < 1.0)

	# Forced clean victory transition exercises the settlement path, audio cue and record.
	main.core.status = "victory"
	main.core.score = 42000
	main._advance_core(DT, {"move": Vector2.ZERO, "aim": Vector2.RIGHT, "fire": false, "shield": false})
	check("model victory switches the scene to settlement and saves rank/new-record fields", main.screen == "victory" and bool(main.result_snapshot.get("passed", false)) and main.result_snapshot.has("rank") and main.result_snapshot.has("new_record") and main.result_snapshot.has("best_score"))
	check("settlement persisted the record file on disk", FileAccess.file_exists(main._record_path()) and main.best_score >= 42000)
	check("victory cue was requested once through the SFX pool", main.audio_seen.has("victory") == true)
	_send_key(KEY_R)
	check("R on the victory screen restarts a fresh, clean run", main.screen == "playing" and main.core.status == "playing" and main.core.score == 0 and main.core.time == 0.0 and main.core.kills == 0 and main.core.hp == 100.0 and not main.paused)
	check("restart cleared particles, trail and decorative shake", main.fx.is_empty() and main.trail.is_empty() and main.shake == 0.0)

	# Force defeat to exercise the second settlement branch and click retry.
	main.core.status = "defeat"
	main.core.hp = 0.0
	main._advance_core(DT, {"move": Vector2.ZERO, "aim": Vector2.RIGHT, "fire": false, "shield": false})
	check("model defeat switches the scene to the tide-takes-all settlement", main.screen == "defeat" and not bool(main.result_snapshot.get("passed", true)) and main.result_snapshot.get("outcome", "") == "defeat" and main.audio_seen.has("defeat") == true)
	var retry: Rect2 = main._retry_rect()
	_send_click(retry.get_center())
	check("clicking the retry plate on defeat starts another clean run", main.screen == "playing" and main.core.status == "playing" and main.core.time == 0.0 and main.core.hp == 100.0)

	# ESC on a result returns to title; ENTER from title starts again.
	main.core.status = "defeat"
	main.core.hp = 0.0
	main._advance_core(DT, {"move": Vector2.ZERO, "aim": Vector2.RIGHT, "fire": false, "shield": false})
	_send_key(KEY_ESCAPE)
	check("ESC from settlement returns to title and resets the model", main.screen == "title" and main.core.status == "ready" and main.paused == false)
	_send_key(KEY_ENTER)
	check("ENTER from title starts a new playing run", main.screen == "playing" and main.core.status == "playing" and main.core.time == 0.0)

	# Pause -> T restarts; also check paused _advance_core is only called by physics loop.
	_send_key(KEY_ESCAPE)
	_send_key(KEY_T)
	check("T while paused restarts and closes the pause overlay", main.screen == "playing" and main.paused == false and main.core.status == "playing" and main.core.time == 0.0)

	# Bridge after results is inert, so a terminal settlement cannot be overwritten by a stray tick.
	main.core.status = "victory"
	main._advance_core(DT, {"move": Vector2.ZERO, "aim": Vector2.RIGHT, "fire": false, "shield": false})
	main._advance_core(DT, {"move": Vector2.RIGHT, "aim": Vector2.RIGHT, "fire": true, "shield": false})
	check("bridge is inert after entering settlement (terminal state stays put)", main.screen == "victory" and main.core.status == "victory" and main.core.score == 0)
	check("_retry_rect lies within the 1280x720 plaque and is click-sized", main._retry_rect().size.x >= 300.0 and main._retry_rect().size.y >= 44.0 and main._retry_rect().position.x > 0.0 and main._retry_rect().end.y < 720.0)
	check("_start_rect lies in the title plate and does not cover the viewport", main._start_rect().size.x >= 400.0 and main._start_rect().position.y > 300.0 and main._start_rect().end.x < 1280.0)

	print("# pass %d / # fail %d / # total %d" % [passed, failed, total])
	print("SCENE_RUN %s" % ("PASS" if failed == 0 else "FAIL"))
	root.remove_child(main)
	main.free()
	quit(0 if failed == 0 else 1)


func check(name: String, cond: bool, detail: String = "") -> void:
	total += 1
	if cond:
		passed += 1
		print("ok %d - %s" % [total, name])
	else:
		failed += 1
		print("not ok %d - %s" % [total, name])
		if detail != "":
			print("  # " + detail)


func _key_event(code: int) -> InputEventKey:
	var ev: InputEventKey = InputEventKey.new()
	ev.keycode = code
	ev.physical_keycode = code
	ev.pressed = true
	ev.echo = false
	return ev


func _send_key(code: int) -> void:
	main._input(_key_event(code))


func _send_click(pos: Vector2) -> void:
	var ev: InputEventMouseButton = InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = true
	ev.position = pos
	main._input(ev)
