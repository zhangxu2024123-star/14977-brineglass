extends Node2D
## BRINEGLASS - THE LANTERN BREACH (order 14977, Godot 4.8 reference).
## All art is immediate-mode vector drawing in this file. All sound comes from
## res://audio/*.wav synthesised by tools/build_assets.py. No external assets.
##
## CLI (after `--`):
##   --capture-dir=<abs dir>   write 1280x720 real-viewport evidence PNGs
##   --scenario=full           title -> win -> retry -> idle loss -> retry
## See PROBLEM.md and PLAYTEST_RUBRIC.md for the human controls.

const Core = preload("res://scripts/brine_core.gd")
const Pilot = preload("res://scripts/autopilot.gd")

const W: float = 1280.0
const H: float = 720.0
const RUN_SEED: int = 14977
const HOME: Vector2 = Vector2(640.0, 390.0)
const ARENA: Rect2 = Rect2(64.0, 106.0, 1152.0, 562.0)
const AUDIO_NAMES: Array = ["shot", "hit", "hurt", "reload", "dash", "pulse", "boss_phase", "victory", "defeat"]
const AUDIO_VOL: Dictionary = {"shot": -15.0, "hit": -18.0, "hurt": -6.0, "reload": -9.0, "dash": -10.0, "pulse": -4.0, "boss_phase": -2.0, "victory": -3.0, "defeat": -3.0}

const C_TXT: Color = Color(0.90, 0.94, 0.88)
const C_DIM: Color = Color(0.43, 0.61, 0.63)
const C_SEA: Color = Color(0.33, 0.78, 0.72)
const C_CYAN: Color = Color(0.49, 0.91, 0.88)
const C_AMBER: Color = Color(1.0, 0.73, 0.34)
const C_GOLD: Color = Color(1.0, 0.86, 0.56)
const C_CREAM: Color = Color(1.0, 0.95, 0.82)
const C_CORAL: Color = Color(1.0, 0.40, 0.36)
const C_CORAL_D: Color = Color(0.55, 0.18, 0.22)
const C_VIOLET: Color = Color(0.68, 0.57, 1.0)
const C_VIOLET_D: Color = Color(0.22, 0.18, 0.42)
const C_BG: Color = Color(0.020, 0.054, 0.068)
const C_HUD: Color = Color(0.027, 0.080, 0.098, 0.97)
const C_FLOOR: Color = Color(0.043, 0.125, 0.145)
const C_LINE: Color = Color(0.33, 0.57, 0.55, 0.30)
const C_IRON: Color = Color(0.23, 0.33, 0.38)
const C_SHADOW: Color = Color(0.0, 0.0, 0.0, 0.28)

var FONT: Font = null
var core = null
var bot = null

var screen: String = "title"
var paused: bool = false
var anim_clock: float = 0.0
var result_snapshot: Dictionary = {}
var result_at: float = -100.0
var best_score: int = 0
var victories: int = 0
var defeats: int = 0
var best_combo: int = 0
var record_saved: bool = false

# capture / evidence
var capturing: bool = false
var cap_dir: String = ""
var scenario: String = ""
var cap_shots: int = 0

# presentation effects (never read by the gameplay core)
var fx: Array = []
var trail: Array = []
var shake: float = 0.0
var wave_banner_t: float = 0.0
var wave_banner_idx: int = -1
var phase_banner_t: float = 0.0

# audio
var audio_streams: Dictionary = {}
var sfx_players: Array = []
var sfx_next: int = 0
var audio_seen: Dictionary = {}


func _ready() -> void:
	FONT = ThemeDB.fallback_font
	core = Core.new(RUN_SEED)
	bot = Pilot.new()
	_load_record()
	_setup_audio()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):
			cap_dir = arg.substr(14)
		elif arg.begins_with("--scenario="):
			scenario = arg.substr(11)
	if cap_dir != "":
		DirAccess.make_dir_recursive_absolute(cap_dir)
		if scenario == "":
			scenario = "full"
		capturing = true
	print("BRINEGLASS_READY godot=%s data_ok=%s seed=%d" % [str(Engine.get_version_info().get("string", "")), str(core.data_ok), RUN_SEED])
	print("STATE title")
	if capturing:
		_run_capture.call_deferred()
	set_process(true)


func _process(delta: float) -> void:
	anim_clock += delta
	queue_redraw()


func _physics_process(delta: float) -> void:
	if capturing or screen != "playing" or paused:
		return
	var mv: Vector2 = _read_move()
	var aim_vec: Vector2 = get_global_mouse_position() - core.player_pos
	var inp: Dictionary = {
		"move": mv,
		"aim": aim_vec,
		"fire": Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT),
		"shield": Input.is_key_pressed(KEY_SHIFT),
	}
	_advance_core(delta, inp)


func _read_move() -> Vector2:
	var mv: Vector2 = Vector2.ZERO
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		mv.x -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		mv.x += 1.0
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		mv.y -= 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		mv.y += 1.0
	return mv


func _input(event: InputEvent) -> void:
	if capturing:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var key: int = event.keycode
		if screen == "title":
			if key in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
				_start_new_game()
				get_viewport().set_input_as_handled()
		elif screen == "playing":
			if paused:
				if key in [KEY_ESCAPE, KEY_P, KEY_ENTER]:
					paused = false
					get_viewport().set_input_as_handled()
				elif key == KEY_T:
					_start_new_game()
				return
			if key == KEY_R:
				core.try_reload()
				get_viewport().set_input_as_handled()
			elif key == KEY_SPACE:
				core.try_dash(_read_move())
				get_viewport().set_input_as_handled()
			elif key == KEY_E:
				core.try_pulse()
				get_viewport().set_input_as_handled()
			elif key == KEY_ESCAPE or key == KEY_P:
				paused = true
				print("PAUSED at=%.2f" % core.time)
				get_viewport().set_input_as_handled()
		elif screen == "victory" or screen == "defeat":
			if key in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_R]:
				_start_new_game()
				get_viewport().set_input_as_handled()
			elif key == KEY_ESCAPE:
				_go_title()
				get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.pressed:
		var mp: Vector2 = event.position
		if event.button_index == MOUSE_BUTTON_LEFT:
			if screen == "title" and _start_rect().has_point(mp):
				_start_new_game()
			elif (screen == "victory" or screen == "defeat") and _retry_rect().has_point(mp):
				_start_new_game()
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			if screen == "playing" and not paused:
				core.try_pulse()


func _start_rect() -> Rect2:
	return Rect2(92.0, 356.0, 436.0, 56.0)


func _retry_rect() -> Rect2:
	return Rect2(454.0, 570.0, 372.0, 48.0)


func _go_title() -> void:
	core.reset()
	screen = "title"
	paused = false
	fx.clear()
	trail.clear()
	shake = 0.0
	wave_banner_t = 0.0
	phase_banner_t = 0.0
	result_snapshot = {}
	print("STATE title")


func _start_new_game() -> void:
	var prior: String = screen
	if prior == "victory" or prior == "defeat":
		print("RESTART from=%s" % prior)
	core.start_run(RUN_SEED)
	screen = "playing"
	paused = false
	record_saved = false
	result_snapshot = {}
	result_at = -100.0
	fx.clear()
	trail.clear()
	shake = 0.0
	wave_banner_t = 0.0
	wave_banner_idx = -1
	phase_banner_t = 0.0
	print("STATE playing")
	print("RUN_START seed=%d from=%s" % [RUN_SEED, prior])


# ------------------------------------------------------------------ simulation bridge
func _advance_core(dt: float, inp: Dictionary) -> void:
	if screen != "playing":
		return
	core.step(dt, inp)
	_consume_events()
	# particle lifetime
	var k_fx: int = 0
	while k_fx < fx.size():
		fx[k_fx]["ttl"] = float(fx[k_fx]["ttl"]) - dt
		if float(fx[k_fx]["ttl"]) <= 0.0:
			fx.remove_at(k_fx)
		else:
			k_fx += 1
	var k_tr: int = 0
	while k_tr < trail.size():
		trail[k_tr]["ttl"] = float(trail[k_tr]["ttl"]) - dt
		if float(trail[k_tr]["ttl"]) <= 0.0:
			trail.remove_at(k_tr)
		else:
			k_tr += 1
	if core.dash_left > 0.0:
		var p: Vector2 = core.player_pos
		if trail.is_empty() or (trail[trail.size() - 1]["pos"] as Vector2).distance_to(p) > 5.0:
			trail.append({"pos": p, "ttl": 0.26, "max": 0.26})
	shake = maxf(0.0, shake - dt * 38.0)
	wave_banner_t = maxf(0.0, wave_banner_t - dt)
	phase_banner_t = maxf(0.0, phase_banner_t - dt)
	if core.status == "victory" or core.status == "defeat":
		_enter_result()


func _push_fx(type: String, pos: Vector2, ttl: float, extra: Dictionary = {}) -> void:
	if fx.size() > 220:
		return
	var f: Dictionary = {"type": type, "pos": pos, "ttl": ttl, "max": ttl, "seed": fx.size() * 7 + 3}
	for k in extra.keys():
		f[k] = extra[k]
	fx.append(f)


func _consume_events() -> void:
	var events: Array = core.pop_events()
	for ev in events:
		var typ: String = str(ev["type"])
		match typ:
			"shot":
				var dir: Vector2 = ev["dir"]
				_play_sfx("shot")
				_push_fx("muzzle", (ev["pos"] as Vector2) + dir * 28.0, 0.09, {"dir": dir})
			"hit":
				_play_sfx("hit")
				_push_fx("spark", ev["pos"], 0.22, {"color": C_AMBER, "big": bool(ev.get("killed", false))})
			"kill":
				var col: Color = C_GOLD if bool(ev.get("killed", true)) else C_CREAM
				if str(ev.get("kind", "")) == "undertow":
					col = C_CORAL
				_push_fx("text", (ev["pos"] as Vector2) + Vector2(0.0, -20.0), 0.95, {"text": "+%d" % int(ev.get("points", 0)), "color": col})
				if str(ev.get("source", "")) == "pulse":
					_play_sfx("hit")
			"hurt":
				_play_sfx("hurt")
				shake = maxf(shake, 11.0)
				_push_fx("spark", core.player_pos, 0.25, {"color": C_CORAL, "big": true})
			"reload_start":
				_play_sfx("reload")
				_push_fx("ring", core.player_pos, 0.28, {"radius": 26.0, "color": C_AMBER})
			"dash":
				_play_sfx("dash")
				shake = maxf(shake, 2.4)
			"pulse":
				_play_sfx("pulse")
				shake = maxf(shake, 9.0)
				_push_fx("ring", ev["pos"], 0.52, {"radius": float(ev.get("radius", 245.0)), "color": C_AMBER, "loud": true})
			"block":
				_push_fx("spark", ev["pos"], 0.28, {"color": C_CYAN, "big": true})
				_push_fx("ring", core.player_pos, 0.20, {"radius": 34.0, "color": C_CYAN})
			"boss_phase":
				_play_sfx("boss_phase")
				phase_banner_t = 2.6
				shake = maxf(shake, 16.0)
				_push_fx("ring", ev["pos"], 0.7, {"radius": 190.0, "color": C_CORAL, "loud": true})
			"boss_summon":
				_push_fx("ring", ev["pos"], 0.45, {"radius": 96.0, "color": C_CORAL})
			"wave_start":
				wave_banner_t = 2.45
				wave_banner_idx = int(ev.get("index", 0))
			"victory":
				_play_sfx("victory")
			"defeat":
				_play_sfx("defeat")
				shake = maxf(shake, 12.0)
	# make sure terminal audio is requested even if the terminal event appeared early
	if core.status == "victory" and not audio_seen.has("victory"):
		_play_sfx("victory")
	elif core.status == "defeat" and not audio_seen.has("defeat"):
		_play_sfx("defeat")


func _enter_result() -> void:
	if screen != "playing":
		return
	screen = core.status
	paused = false
	result_snapshot = core.get_result()
	result_at = anim_clock
	var saved_record: Dictionary = _update_record(result_snapshot)
	result_snapshot["best_score"] = best_score
	result_snapshot["new_record"] = bool(saved_record.get("new_record", false))
	result_snapshot["rank"] = _rank_for(result_snapshot)
	var out: Dictionary = result_snapshot.duplicate(true)
	print("STATE %s" % screen)
	print("RESULT " + JSON.stringify(out))


func _rank_for(res: Dictionary) -> String:
	var won: bool = bool(res.get("passed", false))
	if not won:
		return "C" if int(res.get("waves_cleared", 0)) >= 2 else "D"
	if int(res.get("score", 0)) >= 45000 and float(res.get("damage_taken", 999.0)) <= 40.0:
		return "S"
	if float(res.get("damage_taken", 999.0)) <= 65.0 or int(res.get("score", 0)) >= 35000:
		return "A"
	return "B"


# ------------------------------------------------------------------ records / audio
func _record_path() -> String:
	return "user://brineglass_record.json"


func _load_record() -> void:
	best_score = 0
	victories = 0
	defeats = 0
	best_combo = 0
	if not FileAccess.file_exists(_record_path()):
		return
	var f: FileAccess = FileAccess.open(_record_path(), FileAccess.READ)
	if f == null:
		return
	var parsed = JSON.parse_string(f.get_as_text())
	if typeof(parsed) == TYPE_DICTIONARY:
		best_score = int(parsed.get("best_score", 0))
		victories = int(parsed.get("victories", 0))
		defeats = int(parsed.get("defeats", 0))
		best_combo = int(parsed.get("best_combo", 0))


func _update_record(res: Dictionary) -> Dictionary:
	var new_record: bool = false
	if bool(res.get("passed", false)):
		victories += 1
		if int(res.get("score", 0)) > best_score:
			best_score = int(res.get("score", 0))
			new_record = true
	else:
		defeats += 1
	best_combo = maxi(best_combo, int(res.get("max_combo", 0)))
	var payload: Dictionary = {
		"best_score": best_score, "victories": victories, "defeats": defeats,
		"best_combo": best_combo, "last_outcome": str(res.get("outcome", "")),
		"last_time": float(res.get("time", 0.0))
	}
	var f: FileAccess = FileAccess.open(_record_path(), FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(payload, "  "))
	print("RECORD best_score=%d new_record=%s victories=%d defeats=%d path=%s" % [best_score, str(new_record), victories, defeats, _record_path()])
	return {"new_record": new_record}


func _setup_audio() -> void:
	for n in AUDIO_NAMES:
		var path: String = ProjectSettings.globalize_path("res://audio/%s.wav" % n)
		var st: AudioStreamWAV = AudioStreamWAV.load_from_file(path)
		if st != null:
			audio_streams[n] = st
			var size: int = 0
			var f: FileAccess = FileAccess.open(path, FileAccess.READ)
			if f != null:
				size = int(f.get_length())
			print("AUDIO_LOAD name=%s bytes=%d" % [n, size])
		else:
			print("AUDIO_MISSING name=%s" % n)
	for i in range(12):
		var p: AudioStreamPlayer = AudioStreamPlayer.new()
		p.name = "Sfx%02d" % i
		add_child(p)
		sfx_players.append(p)


func _play_sfx(name: String) -> void:
	if not audio_streams.has(name) or sfx_players.is_empty():
		return
	var p: AudioStreamPlayer = sfx_players[sfx_next % sfx_players.size()]
	sfx_next += 1
	p.stream = audio_streams[name]
	p.volume_db = float(AUDIO_VOL.get(name, -10.0))
	p.play()
	if not audio_seen.has(name):
		audio_seen[name] = true
		print("AUDIO_PLAY name=%s" % name)


# ------------------------------------------------------------------ automated evidence capture
func _boss_enemy() -> Dictionary:
	for e in core.enemies:
		if not e["dead"] and str(e["kind"]) == "undertow":
			return e
	return {}


func _active_count() -> int:
	var n: int = 0
	for e in core.enemies:
		if not e["dead"] and float(e["spawn_t"]) <= 0.0:
			n += 1
	return n


func _nearest_hostile():
	var best = null
	var best_d: float = 1e18
	for s in core.hostile_shots:
		if s["dead"]:
			continue
		var d: float = core.player_pos.distance_squared_to(s["pos"])
		if d < best_d:
			best_d = d
			best = s
	return best


func _bot_step(suppress_pulse: bool) -> Dictionary:
	var a: Dictionary = bot.compute(core)
	if suppress_pulse:
		a["pulse"] = false
	if bool(a.get("reload", false)):
		core.try_reload()
	if bool(a.get("dash", false)):
		core.try_dash(a["move"])
	if bool(a.get("pulse", false)):
		core.try_pulse()
	var inp: Dictionary = {"move": a["move"], "aim": a["aim"], "fire": a["fire"], "shield": a["shield"]}
	_advance_core(1.0 / 60.0, inp)
	return a


func _bot_until(cond: Callable, max_steps: int, suppress_pulse: bool) -> bool:
	for i in range(max_steps):
		if bool(cond.call()):
			return true
		if core.status != "playing":
			return bool(cond.call())
		_bot_step(suppress_pulse)
	return bool(cond.call())


func _ready_first() -> bool:
	return core.time >= 4.5 and _active_count() >= 2 and core.shots_fired >= 6


func _ready_reload() -> bool:
	return core.reloading and core.reload_left <= 0.72


func _ready_shield() -> bool:
	return core.wave_index == 0 and core.hostile_shots.size() >= 1 and core.ward >= 70.0


func _ready_dash() -> bool:
	return _active_count() >= 1 and core.dash_cd <= 0.0 and core.hp > 25.0


func _ready_pulse() -> bool:
	return core.pulse_charge >= core.pulse_max and _active_count() >= 1


func _ready_pulse_show() -> bool:
	return core.pulse_charge >= core.pulse_max and wave_banner_t <= 0.0001 and _active_count() >= 2


func _ready_boss_one() -> bool:
	var b: Dictionary = _boss_enemy()
	return core.wave_index == 4 and not b.is_empty() and float(b["spawn_t"]) <= 0.0 and int(b["phase"]) == 1 and core.hostile_shots.size() >= 4


func _ready_boss_two() -> bool:
	var b: Dictionary = _boss_enemy()
	return core.wave_index == 4 and not b.is_empty() and int(b["phase"]) >= 2 and phase_banner_t <= 0.0001


func _ready_retry() -> bool:
	return core.time >= 2.8 and _active_count() >= 1


func _is_victory() -> bool:
	return core.status == "victory"


func _wait_frames(n: int) -> void:
	for i in range(n):
		await get_tree().process_frame


func _shoot(fname: String) -> void:
	queue_redraw()
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	if img == null:
		print("CAPTURE_FAIL %s" % fname)
		return
	var err: int = img.save_png(cap_dir.path_join(fname))
	cap_shots += 1
	var bytes: int = 0
	var fcheck: FileAccess = FileAccess.open(cap_dir.path_join(fname), FileAccess.READ)
	if fcheck != null:
		bytes = int(fcheck.get_length())
	print("CAPTURE %s %dx%d err=%d bytes=%d state=%s wave=%d time=%.3f hp=%.1f shots=%d blocks=%d dashes=%d pulses=%d" % [fname, img.get_width(), img.get_height(), err, bytes, screen, core.wave_index + 1, core.time, core.hp, core.shots_fired, core.shield_blocks, core.dashes_used, core.pulses_used])


func _run_capture() -> void:
	capturing = true
	await _wait_frames(3)
	await _shoot("01_title.png")

	_start_new_game()
	var ok: bool = _bot_until(_ready_first, 60 * 20, true)
	print("CAPTURE_STAGE first_swell ok=%s time=%.2f" % [str(ok), core.time])
	await _wait_frames(1)
	await _shoot("02_first_swell.png")

	ok = _bot_until(_ready_reload, 60 * 30, true)
	print("CAPTURE_STAGE reload ok=%s time=%.2f left=%.2f" % [str(ok), core.time, core.reload_left])
	await _wait_frames(1)
	await _shoot("03_reload.png")

	# Hold the frontal Aegis against a real incoming projectile.
	ok = _bot_until(_ready_shield, 60 * 40, true)
	print("CAPTURE_STAGE aegis_approach ok=%s time=%.2f hostile=%d" % [str(ok), core.time, core.hostile_shots.size()])
	var base_blocks: int = core.shield_blocks
	var guard: int = 0
	while core.status == "playing" and guard < 420:
		var hs = _nearest_hostile()
		if hs == null:
			_bot_step(true)
			guard += 1
			continue
		var sdir: Vector2 = ((hs["pos"] as Vector2) - core.player_pos).normalized()
		_advance_core(1.0 / 60.0, {"move": Vector2.ZERO, "aim": sdir, "fire": false, "shield": true})
		guard += 1
		if core.shield_blocks > base_blocks:
			break
	print("CAPTURE_STAGE aegis ok=%s blocks=%d ward=%.1f active=%s" % [str(core.shield_blocks > base_blocks), core.shield_blocks, core.ward, str(core.shield_active)])
	await _wait_frames(1)
	await _shoot("04_aegis.png")

	# Force one real dash so the afterimage / i-frame ring appears.
	ok = _bot_until(_ready_dash, 60 * 80, true)
	if core.status == "playing" and core.dash_cd <= 0.0:
		var to_home: Vector2 = HOME - core.player_pos
		var dd: Vector2 = to_home.normalized() if to_home.length() > 1.0 else Vector2.RIGHT
		core.try_dash(dd)
		for i in range(3):
			var tgt = bot.compute(core)
			_advance_core(1.0 / 60.0, {"move": dd, "aim": tgt["aim"], "fire": false, "shield": false})
	print("CAPTURE_STAGE dash ok=%s dashes=%d dash_left=%.3f time=%.2f" % [str(core.dashes_used > 0), core.dashes_used, core.dash_left, core.time])
	await _wait_frames(1)
	await _shoot("05_tidal_dash.png")

	# Hold the Sunburst until it is full and there is something to hit.
	ok = _bot_until(_ready_pulse, 60 * 140, true)
	ok = _bot_until(_ready_pulse_show, 60 * 25, true) and ok
	if core.status == "playing" and core.pulse_charge >= core.pulse_max:
		core.try_pulse()
		for i in range(4):
			_bot_step(true)
	print("CAPTURE_STAGE pulse ok=%s pulses=%d time=%.2f wave=%d" % [str(ok and core.pulses_used > 0), core.pulses_used, core.time, core.wave_index + 1])
	await _wait_frames(1)
	await _shoot("06_sunburst.png")

	ok = _bot_until(_ready_boss_one, 60 * 200, false)
	print("CAPTURE_STAGE boss_one ok=%s time=%.2f wave=%d" % [str(ok), core.time, core.wave_index + 1])
	await _wait_frames(1)
	await _shoot("07_boss_phase_one.png")

	ok = _bot_until(_ready_boss_two, 60 * 120, false)
	print("CAPTURE_STAGE boss_two ok=%s time=%.2f phase_banner=%.2f" % [str(ok), core.time, phase_banner_t])
	await _wait_frames(1)
	await _shoot("08_boss_phase_two.png")

	ok = _bot_until(_is_victory, 60 * 200, false)
	print("CAPTURE_STAGE victory ok=%s time=%.2f status=%s" % [str(ok), core.time, core.status])
	await _wait_frames(3)
	await _shoot("09_victory.png")

	_start_new_game()
	ok = _bot_until(_ready_retry, 60 * 20, true)
	print("CAPTURE_STAGE retry_after_victory ok=%s time=%.2f" % [str(ok), core.time])
	await _wait_frames(1)
	await _shoot("10_restart_after_victory.png")

	# Let the same fresh run stand still: the tide must be able to kill the warden.
	guard = 0
	while core.status == "playing" and guard < 60 * 110:
		_advance_core(1.0 / 60.0, {"move": Vector2.ZERO, "aim": core.aim_dir, "fire": false, "shield": false})
		guard += 1
	print("CAPTURE_STAGE idle_defeat status=%s time=%.2f hp=%.1f" % [core.status, core.time, core.hp])
	await _wait_frames(3)
	await _shoot("11_failure.png")

	_start_new_game()
	ok = _bot_until(_ready_retry, 60 * 20, true)
	print("CAPTURE_STAGE retry_after_failure ok=%s time=%.2f" % [str(ok), core.time])
	await _wait_frames(1)
	await _shoot("12_restart_after_failure.png")

	print("CAPTURE_DONE shots=%d" % cap_shots)
	await _wait_frames(1)
	get_tree().quit(0)


# ------------------------------------------------------------------ drawing helpers
func _tx(text: String, x: float, y: float, size: int, color: Color) -> void:
	if FONT == null:
		return
	draw_string(FONT, Vector2(roundf(x), roundf(y)), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)


func _tc(text: String, cx: float, y: float, size: int, color: Color) -> void:
	if FONT == null:
		return
	var w: float = FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	draw_string(FONT, Vector2(roundf(cx - w * 0.5), roundf(y)), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)


func _tr(text: String, rx: float, y: float, size: int, color: Color) -> void:
	if FONT == null:
		return
	var w: float = FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	draw_string(FONT, Vector2(roundf(rx - w), roundf(y)), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)


func _line(a: Vector2, b: Vector2, color: Color, width: float = 1.0) -> void:
	draw_line(a, b, color, width, true)


func _ring(pos: Vector2, radius: float, color: Color, width: float = 1.5, a0: float = 0.0, a1: float = TAU, segs: int = 40) -> void:
	draw_arc(pos, maxf(radius, 0.1), a0, a1, segs, color, width, true)


func _fill_poly(points: Array, color: Color) -> void:
	draw_colored_polygon(PackedVector2Array(points), color)


func _stroke_poly(points: Array, color: Color, width: float = 1.5, close: bool = true) -> void:
	var pv: PackedVector2Array = PackedVector2Array(points)
	if close:
		pv.append(points[0])
	draw_polyline(pv, color, width, true)


func _diamond(pos: Vector2, r: float, color: Color) -> void:
	_fill_poly([pos + Vector2(0, -r), pos + Vector2(r, 0), pos + Vector2(0, r), pos + Vector2(-r, 0)], color)


func _ellipse_points(c: Vector2, rx: float, ry: float, a0: float = 0.0, a1: float = TAU, steps: int = 64) -> PackedVector2Array:
	var pts: PackedVector2Array = PackedVector2Array()
	for i in range(steps + 1):
		var a: float = lerpf(a0, a1, float(i) / float(steps))
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	return pts


func _ellipse(c: Vector2, rx: float, ry: float, color: Color, width: float = 1.0, a0: float = 0.0, a1: float = TAU, steps: int = 64) -> void:
	draw_polyline(_ellipse_points(c, rx, ry, a0, a1, steps), color, width, true)


func _bar(rect: Rect2, frac: float, fill: Color, back: Color) -> void:
	draw_rect(rect, back, true)
	var f: float = clampf(frac, 0.0, 1.0)
	if f > 0.0:
		draw_rect(Rect2(rect.position, Vector2(rect.size.x * f, rect.size.y)), fill, true)
	draw_rect(rect, Color(fill.r, fill.g, fill.b, 0.30), false, 1.0)


func _fmt_int(n: int) -> String:
	var s: String = str(abs(n))
	var out: String = ""
	while s.length() > 3:
		out = "," + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	out = s + out
	return ("-" if n < 0 else "") + out


func _fmt_time(sec: float) -> String:
	var total: float = maxf(0.0, sec)
	var m: int = int(total / 60.0)
	var s: float = total - float(m) * 60.0
	return "%02d:%04.1f" % [m, s]


func _with_a(c: Color, a: float) -> Color:
	return Color(c.r, c.g, c.b, c.a * a)


# ------------------------------------------------------------------ top-level draw
func _draw() -> void:
	if screen == "title":
		_draw_title()
		return
	_draw_world()
	if paused:
		_draw_pause()
	elif screen == "victory" or screen == "defeat":
		_draw_result()


func _draw_title() -> void:
	# sky bands
	for i in range(30):
		var t: float = float(i) / 29.0
		var band_top := Color(0.022, 0.052, 0.074).lerp(Color(0.050, 0.140, 0.158), smoothstep(0.0, 1.0, t))
		draw_rect(Rect2(0.0, float(i) * 24.0, W, 24.5), band_top, true)
	# static stars + a few twinkles
	for i in range(46):
		var sx: float = fposmod(float(i) * 197.3 + 31.0, W)
		var sy: float = fposmod(float(i) * 83.7 + 17.0, 500.0)
		if sx > 830.0 and sy > 150.0 and sx < 1180.0 and sy < 380.0:
			continue
		var tw: float = 0.35 + 0.25 * sin(anim_clock * (0.6 + float(i % 5) * 0.17) + float(i))
		draw_circle(Vector2(sx, sy), 1.0 + float(i % 3) * 0.45, Color(0.73, 0.90, 0.86, 0.13 + tw * 0.25))
	# lantern-moon halo
	var glow: Vector2 = Vector2(1012.0, 255.0)
	for rr in [238.0, 184.0, 136.0]:
		draw_circle(glow, rr, Color(C_AMBER, 0.026))
	draw_circle(glow, 104.0, Color(0.95, 0.73, 0.40, 0.95))
	draw_circle(glow + Vector2(-8.0, -6.0), 92.0, Color(1.0, 0.83, 0.52, 0.96))
	_ring(glow, 114.0, Color(C_GOLD, 0.25), 1.4)
	_ellipse(glow, 156.0, 54.0, Color(C_GOLD, 0.10), 1.3, 0.2, 2.7, 48)
	_ellipse(glow, 208.0, 96.0, Color(C_GOLD, 0.06), 1.1, 3.25, 6.0, 48)
	# lighthouse beams (low alpha so the type stays legible)
	var beam_a: float = 0.045 + 0.020 * sin(anim_clock * 0.7)
	_fill_poly([glow + Vector2(-4, -8), Vector2(20.0, -35.0), Vector2(150.0, 88.0)], Color(C_GOLD, beam_a))
	_fill_poly([glow + Vector2(4, -8), Vector2(1310.0, 56.0), Vector2(1310.0, 156.0)], Color(C_GOLD, beam_a * 0.9))
	_fill_poly([glow + Vector2(-4, -8), Vector2(-20.0, 414.0), Vector2(260.0, 470.0)], Color(C_GOLD, beam_a * 0.36))
	# sea
	draw_rect(Rect2(0.0, 534.0, W, H - 534.0), Color(0.023, 0.081, 0.102), true)
	draw_rect(Rect2(0.0, 534.0, W, 3.0), Color(0.38, 0.64, 0.58, 0.22), true)
	for k in range(6):
		var pts: PackedVector2Array = PackedVector2Array()
		for xx in range(0, 1281, 20):
			var yy: float = 548.0 + float(k) * 25.0 + sin(float(xx) * 0.012 + anim_clock * (0.32 + 0.05 * k) + float(k) * 1.7) * (4.8 + float(k) * 1.1) + sin(float(xx) * 0.029 - anim_clock * 0.23 + float(k)) * 1.8
			pts.append(Vector2(float(xx), yy))
		draw_polyline(pts, Color(0.40, 0.76, 0.69, 0.11 + 0.035 * (5 - k)), 1.5 + 0.25 * float(k), true)
	# dark shelf behind the lighthouse base
	_fill_poly([Vector2(862, 585), Vector2(910, 530), Vector2(946, 512), Vector2(978, 501), Vector2(1000, 512), Vector2(1040, 526), Vector2(1065, 560), Vector2(1110, 595), Vector2(1132, 720), Vector2(778, 720), Vector2(806, 625)], Color(0.038, 0.075, 0.086))
	_stroke_poly([Vector2(862, 585), Vector2(910, 530), Vector2(946, 512), Vector2(978, 501), Vector2(1000, 512), Vector2(1040, 526), Vector2(1065, 560), Vector2(1110, 595)], Color(0.30, 0.43, 0.42, 0.5), 1.5, false)
	# tower
	var cx: float = 1010.0
	var ty: float = 292.0
	var by: float = 545.0
	var thw: float = 25.0
	var bhw: float = 49.0
	_fill_poly([Vector2(cx - thw, ty), Vector2(cx + thw, ty), Vector2(cx + bhw, by), Vector2(cx - bhw, by)], Color(0.050, 0.135, 0.158))
	_fill_poly([Vector2(cx + 3.0, ty), Vector2(cx + thw, ty), Vector2(cx + bhw, by), Vector2(cx + 9.0, by)], Color(0.0, 0.0, 0.0, 0.15))
	for band in [[318.0, 334.0], [370.0, 386.0], [422.0, 438.0], [474.0, 490.0]]:
		_tower_band(cx, band[0], band[1], ty, by, thw, bhw, Color(0.80, 0.75, 0.61, 0.80))
	# narrow lit windows
	for wy in [349.0, 401.0, 453.0, 505.0]:
		draw_rect(Rect2(cx - 3.0, wy, 6.0, 11.0), Color(C_AMBER, 0.78), true)
		draw_circle(Vector2(cx, wy + 5.0), 9.0, Color(C_AMBER, 0.07))
	# gallery + lantern room
	draw_rect(Rect2(cx - 42.0, 282.0, 84.0, 10.0), Color(0.12, 0.20, 0.22), true)
	draw_rect(Rect2(cx - 30.0, 246.0, 60.0, 38.0), Color(0.045, 0.110, 0.130), true)
	draw_rect(Rect2(cx - 22.0, 251.0, 44.0, 28.0), Color(C_AMBER, 0.92), true)
	draw_rect(Rect2(cx - 17.0, 254.0, 34.0, 22.0), Color(1.0, 0.92, 0.66, 0.96), true)
	for bx in [-11.0, 0.0, 11.0]:
		_line(Vector2(cx + bx, 250.0), Vector2(cx + bx, 280.0), Color(0.04, 0.10, 0.12), 2.0)
	_fill_poly([Vector2(cx - 37.0, 247.0), Vector2(cx, 208.0), Vector2(cx + 37.0, 247.0)], Color(0.35, 0.15, 0.16))
	_stroke_poly([Vector2(cx - 37.0, 247.0), Vector2(cx, 208.0), Vector2(cx + 37.0, 247.0)], Color(C_CORAL, 0.6), 1.5)
	draw_circle(Vector2(cx, 237.0), 18.0, Color(C_GOLD, 0.16))
	draw_circle(Vector2(cx, 266.0), 7.0, C_CREAM)
	# foam at the rock feet
	for fx_i in range(3):
		var fo: float = 880.0 + float(fx_i) * 92.0
		_line(Vector2(fo, 588.0 + float(fx_i) * 5.0), Vector2(fo + 66.0, 582.0 + float(fx_i) * 3.0), Color(0.60, 0.86, 0.78, 0.22), 2.0)
	# a few gulls
	for gi in range(5):
		var gp: Vector2 = Vector2(1150.0 + float(gi) * 29.0 + sin(anim_clock * 0.32 + float(gi)) * 8.0, 116.0 + float(gi) * 17.0 + (float(gi) * float(gi)) * 1.3)
		_line(gp + Vector2(-8.0, 3.0), gp, Color(0.72, 0.84, 0.78, 0.55), 1.5)
		_line(gp, gp + Vector2(8.0, -1.0), Color(0.72, 0.84, 0.78, 0.55), 1.5)
	# foreground mist over sea under text
	for i in range(8):
		draw_rect(Rect2(0.0, 575.0 + float(i) * 16.0, 840.0, 17.0), Color(0.018, 0.047, 0.060, 0.07 + 0.015 * float(i)), true)

	# type block
	_tx("A  T I D E B O R N E  S U R V I V A L  T R I A L", 96.0, 62.0, 13, C_AMBER)
	_tx("BRINEGLASS", 105.0, 188.0, 103, Color(0.0, 0.0, 0.0, 0.55))
	_tx("BRINEGLASS", 92.0, 180.0, 103, C_CREAM)
	_line(Vector2(94.0, 204.0), Vector2(640.0, 204.0), Color(C_AMBER, 0.58), 1.6)
	_diamond(Vector2(662.0, 204.0), 5.0, C_AMBER)
	_tx("THE LANTERN BREACH", 96.0, 239.0, 23, C_AMBER)
	_tx("The beacon has gone dark. The reef is awake.", 96.0, 279.0, 19, Color(0.83, 0.90, 0.84, 0.96))
	_tx("One warden. Five tides. The dark learns your name.", 96.0, 304.0, 19, Color(0.68, 0.79, 0.77, 0.96))
	_tx("5 TIDES   /   4 HORRORS + A MATRIARCH   /   AEGIS + SUNBURST", 96.0, 334.0, 12, C_DIM)
	var btn: Rect2 = _start_rect()
	var hover: bool = btn.has_point(get_global_mouse_position())
	draw_rect(Rect2(btn.position + Vector2(4.0, 5.0), btn.size), Color(0.0, 0.0, 0.0, 0.45), true)
	draw_rect(btn, C_GOLD if hover else C_AMBER, true)
	_tc("PRESS ENTER TO LIGHT THE BEACON", btn.position.x + btn.size.x * 0.5, btn.position.y + 35.0, 17, Color(0.035, 0.095, 0.105))
	_tx("click the amber plate  /  or press Enter", 96.0, 438.0, 12, Color(0.55, 0.69, 0.67, 0.9))
	# control plate
	var plate := Rect2(92.0, 454.0, 668.0, 158.0)
	draw_rect(plate, Color(0.020, 0.055, 0.069, 0.82), true)
	draw_rect(plate, Color(C_SEA, 0.27), false, 1.2)
	_draw_key_rows()
	_tx("A TIDEBORNE TRIAL  /  FIVE TIDES  /  ONE LANTERN", 96.0, 657.0, 12, C_DIM)
	_tx("Original vector art, code and synthesised sound. Godot 4.8.", 96.0, 698.0, 11, Color(0.37, 0.53, 0.54, 0.8))


func _tower_band(cx: float, y0: float, y1: float, ty: float, by: float, thw: float, bhw: float, color: Color) -> void:
	var hw0: float = lerpf(thw, bhw, clampf((y0 - ty) / (by - ty), 0.0, 1.0))
	var hw1: float = lerpf(thw, bhw, clampf((y1 - ty) / (by - ty), 0.0, 1.0))
	_fill_poly([Vector2(cx - hw0, y0), Vector2(cx + hw0, y0), Vector2(cx + hw1, y1), Vector2(cx - hw1, y1)], color)


func _draw_key_rows() -> void:
	var rows: Array = [
		[112.0, 498.0, "WASD", "Move"], [112.0, 530.0, "MOUSE", "Aim"],
		[112.0, 562.0, "LMB", "Fire"], [112.0, 594.0, "R", "Reload"],
		[398.0, 498.0, "SPACE", "Tidal dash"], [398.0, 530.0, "SHIFT", "Hold Aegis"],
		[398.0, 562.0, "E / RMB", "Sunburst"], [398.0, 594.0, "ESC", "Hold breath"]
	]
	for row in rows:
		var x: float = row[0]
		var y: float = row[1]
		var key: String = row[2]
		var action: String = row[3]
		var kw: float = 92.0 if key == "E / RMB" else 78.0
		var pill := Rect2(x, y - 18.0, kw, 25.0)
		draw_rect(pill, Color(0.10, 0.22, 0.24, 0.85), true)
		draw_rect(pill, Color(C_AMBER, 0.45), false, 1.0)
		_tc(key, x + kw * 0.5, y, 12, C_AMBER)
		_tx(action, x + kw + 12.0, y, 15, Color(0.78, 0.87, 0.82))


# ------------------------------------------------------------------ world drawing
func _draw_world() -> void:
	_draw_world_backdrop()
	_draw_hostile_shots()
	_draw_enemies()
	_draw_trails()
	_draw_player()
	_draw_player_shots()
	_draw_fx()
	_draw_hud()
	_draw_wave_banner()
	_draw_phase_banner()
	if core.hurt_flash > 0.0:
		var a: float = clampf(core.hurt_flash / 0.25, 0.0, 1.0) * 0.20
		draw_rect(Rect2(0.0, 0.0, 18.0, H), Color(C_CORAL, a), true)
		draw_rect(Rect2(W - 18.0, 0.0, 18.0, H), Color(C_CORAL, a), true)
		draw_rect(Rect2(0.0, 0.0, W, 14.0), Color(C_CORAL, a * 0.7), true)
		draw_rect(Rect2(0.0, H - 14.0, W, 14.0), Color(C_CORAL, a * 0.7), true)


func _draw_world_backdrop() -> void:
	# dim outer tide, then the lantern court
	for i in range(36):
		var t: float = float(i) / 35.0
		draw_rect(Rect2(0.0, float(i) * 20.0, W, 20.3), C_BG.lerp(Color(0.034, 0.102, 0.118), t), true)
	draw_rect(ARENA, C_FLOOR, true)
	# checker tint
	for ix in range(16):
		for iy in range(8):
			if (ix + iy) % 2 == 0:
				draw_rect(Rect2(ARENA.position.x + float(ix) * 72.0, ARENA.position.y + float(iy) * 70.25, 72.0, 70.25), Color(0.37, 0.74, 0.68, 0.030), true)
	# flagstones
	for ix in range(17):
		var x: float = ARENA.position.x + float(ix) * 72.0
		if x <= ARENA.end.x:
			_line(Vector2(x, ARENA.position.y), Vector2(x, ARENA.end.y), Color(0.34, 0.57, 0.55, 0.15), 1.0)
	for iy in range(9):
		var y: float = ARENA.position.y + float(iy) * 70.25
		if y <= ARENA.end.y:
			_line(Vector2(ARENA.position.x, y), Vector2(ARENA.end.x, y), Color(0.34, 0.57, 0.55, 0.15), 1.0)
	# tidal compass rings
	for k in range(8):
		var rx: float = 120.0 + float(k) * 59.0
		var ry: float = 55.0 + float(k) * 27.5
		_ellipse(HOME, rx, ry, Color(0.38, 0.78, 0.70, 0.085 - float(k) * 0.006), 1.25, 0.0, TAU, 72)
	for k in range(12):
		var a: float = float(k) * TAU / 12.0 + anim_clock * 0.015
		_line(HOME + Vector2(cos(a) * 72.0, sin(a) * 36.0), HOME + Vector2(cos(a) * 558.0, sin(a) * 263.0), Color(0.38, 0.73, 0.67, 0.065), 1.0)
	# centre seal
	_ellipse(HOME, 106.0, 64.0, Color(C_AMBER, 0.24), 1.8, 0.0, TAU, 64)
	_ellipse(HOME, 84.0, 50.0, Color(C_AMBER, 0.17), 1.2, 0.0, TAU, 56)
	_diamond(HOME, 24.0, Color(C_AMBER, 0.05))
	_stroke_poly([HOME + Vector2(0, -24), HOME + Vector2(24, 0), HOME + Vector2(0, 24), HOME + Vector2(-24, 0)], Color(C_AMBER, 0.24), 1.5)
	_ring(HOME, 5.0, Color(C_AMBER, 0.38), 2.0)
	# caustic arcs, lower corners
	for k in range(4):
		var pts_l: PackedVector2Array = PackedVector2Array()
		for xi in range(0, 24):
			var px: float = 94.0 + float(xi) * 11.0
			pts_l.append(Vector2(px, ARENA.end.y - 22.0 - float(k) * 13.0 + sin(px * 0.032 + anim_clock * 0.8 + float(k) * 1.7) * (4.5 + float(k))))
		draw_polyline(pts_l, Color(0.48, 0.86, 0.78, 0.11 - float(k) * 0.02), 1.3, true)
		var pts_r: PackedVector2Array = PackedVector2Array()
		for xi in range(0, 24):
			var px2: float = 948.0 + float(xi) * 10.0
			pts_r.append(Vector2(px2, ARENA.end.y - 22.0 - float(k) * 13.0 + sin(px2 * 0.030 - anim_clock * 0.7 + float(k) * 1.3) * (4.5 + float(k))))
		draw_polyline(pts_r, Color(0.48, 0.86, 0.78, 0.11 - float(k) * 0.02), 1.3, true)
	# drifting embers
	for i in range(26):
		var ex: float = ARENA.position.x + 26.0 + fposmod(float(i) * 173.0 + anim_clock * float(7 + (i % 4) * 3), ARENA.size.x - 52.0)
		var ey: float = ARENA.position.y + 28.0 + fposmod(float(i) * 251.0 + anim_clock * float(4 + (i % 3) * 2) + sin(anim_clock * 0.7 + float(i)) * 12.0, ARENA.size.y - 56.0)
		draw_circle(Vector2(ex, ey), 1.2 + float(i % 3) * 0.45, Color(C_GOLD, 0.08 + 0.045 * float(i % 4)))
	# frame
	draw_rect(ARENA, Color(0.42, 0.72, 0.65, 0.46), false, 1.8)
	draw_rect(Rect2(ARENA.position + Vector2(9, 9), ARENA.size - Vector2(18, 18)), Color(C_SEA, 0.11), false, 1.0)
	for corner in [[ARENA.position, Vector2(1, 1)], [Vector2(ARENA.end.x, ARENA.position.y), Vector2(-1, 1)], [ARENA.end, Vector2(-1, -1)], [Vector2(ARENA.position.x, ARENA.end.y), Vector2(1, -1)]]:
		var cp: Vector2 = corner[0]
		var cs: Vector2 = corner[1]
		_line(cp + Vector2(8 * cs.x, 23 * cs.y), cp + Vector2(8 * cs.x, 8 * cs.y), Color(C_AMBER, 0.68), 2.2)
		_line(cp + Vector2(8 * cs.x, 8 * cs.y), cp + Vector2(23 * cs.x, 8 * cs.y), Color(C_AMBER, 0.68), 2.2)


func _draw_hostile_shots() -> void:
	for s in core.hostile_shots:
		if s["dead"]:
			continue
		var p: Vector2 = s["pos"]
		var r: float = float(s["radius"])
		var kind: String = str(s["kind"])
		var col: Color = C_CORAL
		if kind == "bolt":
			col = C_VIOLET
			draw_circle(p, r + 5.0, Color(C_VIOLET, 0.13))
			draw_circle(p, r, C_VIOLET_D)
			draw_circle(p, r * 0.55, C_CREAM)
			_line(p - (s["vel"] as Vector2).normalized() * (r + 7.0), p, Color(C_VIOLET, 0.55), 2.0)
		elif kind == "mortar":
			col = C_AMBER
			draw_circle(p, r + 6.0, Color(C_CORAL, 0.11))
			_diamond(p, r + 2.0, C_CORAL_D)
			_diamond(p, r * 0.65, C_GOLD)
			draw_circle(p, r * 0.28, C_CREAM)
		else:
			col = C_CORAL
			draw_circle(p, r + 7.0, Color(C_CORAL, 0.09))
			draw_circle(p, r, C_CORAL_D)
			draw_circle(p, r * 0.68, C_CORAL)
			draw_circle(p, r * 0.30, C_GOLD)
		draw_circle(p, maxf(1.0, r * 0.18), C_CREAM)


func _enemy_hp(pos: Vector2, w: float, ratio: float, col: Color) -> void:
	draw_rect(Rect2(pos.x - w * 0.5, pos.y, w, 3.5), Color(0.0, 0.0, 0.0, 0.55), true)
	var rw: float = w * clampf(ratio, 0.0, 1.0)
	if rw > 0.0:
		draw_rect(Rect2(pos.x - w * 0.5, pos.y, rw, 2.5), col, true)


func _draw_enemies() -> void:
	for e in core.enemies:
		if e["dead"]:
			continue
		var p: Vector2 = e["pos"]
		var r: float = float(e["radius"])
		var kind: String = str(e["kind"])
		var flashing: bool = float(e["flash"]) > 0.0
		if float(e["spawn_t"]) > 0.0:
			var pulse: float = 0.5 + 0.5 * sin(anim_clock * 7.0 + float(e["id"]))
			draw_circle(p, r * 0.95, Color(C_CORAL, 0.055))
			_ring(p, r + 8.0 + pulse * 5.0, Color(C_CORAL, 0.28 + pulse * 0.3), 2.0)
			_ring(p, r + 17.0 + pulse * 5.0, Color(C_AMBER, 0.16), 1.1)
			_diamond(p, r * 0.45, Color(C_CORAL, 0.26))
			_line(p + Vector2(0, -r * 0.25), p + Vector2(0, r * 0.25), Color(C_AMBER, 0.55), 2.0)
			_line(p + Vector2(-r * 0.25, 0), p + Vector2(r * 0.25, 0), Color(C_AMBER, 0.55), 2.0)
			continue
		if kind == "drowner":
			_draw_drowner(e, p, r, flashing)
		elif kind == "tidecaller":
			_draw_tidecaller(e, p, r, flashing)
		elif kind == "bombard":
			_draw_bombard(e, p, r, flashing)
		elif kind == "undertow":
			_draw_undertow(e, p, r, flashing)


func _draw_drowner(e: Dictionary, p: Vector2, r: float, flash: bool) -> void:
	var to: Vector2 = core.player_pos - p
	var dir: Vector2 = to.normalized() if to.length() > 0.001 else Vector2.RIGHT
	var perp: Vector2 = Vector2(-dir.y, dir.x)
	draw_circle(p + Vector2(0, 8), r * 0.96, C_SHADOW)
	_ring(p - dir * 4.0, r + 5.5, Color(C_SEA, 0.26), 2.0, dir.angle() + PI * 0.62, dir.angle() + PI * 1.38, 14)
	var claw: Color = C_CREAM if flash else C_CORAL
	for side in [-1.0, 1.0]:
		var b: Vector2 = p + perp * (side * r * 0.62) + dir * r * 0.24
		var t1: Vector2 = p + perp * (side * r * 0.98) + dir * r * 1.48
		var t2: Vector2 = p + perp * (side * r * 0.23) + dir * r * 1.34
		_fill_poly([b, t1, t2], claw.darkened(0.22 if not flash else 0.0))
		_line(b, t1, Color(C_CREAM, 0.55), 1.3)
	_fill_poly([p + dir * r * 0.92, p + perp * r * 0.80 - dir * r * 0.38, p - dir * r * 0.90, p - perp * r * 0.80 - dir * r * 0.38], C_CREAM if flash else Color(0.07, 0.23, 0.27))
	_stroke_poly([p + dir * r * 0.92, p + perp * r * 0.80 - dir * r * 0.38, p - dir * r * 0.90, p - perp * r * 0.80 - dir * r * 0.38], Color(C_SEA, 0.72), 1.6)
	_ring(p, r * 0.52, Color(C_SEA, 0.35), 1.3, dir.angle() + PI * 0.75, dir.angle() + PI * 1.25, 10)
	draw_circle(p + dir * r * 0.42, r * 0.23, C_AMBER)
	draw_circle(p + dir * r * 0.48, r * 0.10, Color(0.04, 0.09, 0.10))
	if float(e["hp"]) < float(e["max_hp"]):
		_enemy_hp(p + Vector2(0, -r - 13.0), 28.0, float(e["hp"]) / float(e["max_hp"]), C_CORAL)


func _draw_tidecaller(e: Dictionary, p: Vector2, r: float, flash: bool) -> void:
	var to: Vector2 = core.player_pos - p
	var dir: Vector2 = to.normalized() if to.length() > 0.001 else Vector2.RIGHT
	var perp: Vector2 = Vector2(-dir.y, dir.x)
	draw_circle(p + Vector2(0, 8), r * 0.9, C_SHADOW)
	var body: Array = [p + dir * r * 1.38, p + perp * r * 0.86 + dir * r * 0.25, p - dir * r * 1.30, p - perp * r * 0.86 + dir * r * 0.25]
	_fill_poly(body, C_CREAM if flash else C_VIOLET_D)
	_stroke_poly(body, C_VIOLET, 2.0)
	# bell fins
	for side in [-1.0, 1.0]:
		_ring(p, r + 4.0, Color(C_VIOLET, 0.55), 1.8, dir.angle() + side * 0.20 + (0.0 if side > 0.0 else PI * 0.92), dir.angle() + side * 0.20 + (0.80 if side > 0.0 else PI * 0.92 + 0.80), 10)
	draw_circle(p + dir * r * 0.38, r * 0.45, Color(0.08, 0.07, 0.18))
	_ring(p + dir * r * 0.38, r * 0.45, Color(C_VIOLET, 0.85), 1.4)
	draw_circle(p + dir * r * 0.67, r * 0.30, C_CREAM if flash else C_CYAN)
	draw_circle(p + dir * r * 0.74, r * 0.12, Color(0.05, 0.10, 0.16))
	# charge cue
	var interval: float = float(core.tuning["enemies"]["tidecaller"]["fire_interval"])
	var cd: float = float(e["shoot_cd"])
	if cd < 0.55:
		var frac: float = 1.0 - clampf(cd / 0.55, 0.0, 1.0)
		_ring(p, r + 8.0, Color(C_CREAM, 0.65), 1.6, -PI * 0.5, -PI * 0.5 + TAU * frac, 18)
	if float(e["hp"]) < float(e["max_hp"]):
		_enemy_hp(p + Vector2(0, -r - 13.0), 28.0, float(e["hp"]) / float(e["max_hp"]), C_VIOLET)


func _draw_bombard(e: Dictionary, p: Vector2, r: float, flash: bool) -> void:
	var to: Vector2 = core.player_pos - p
	var dir: Vector2 = to.normalized() if to.length() > 0.001 else Vector2.RIGHT
	draw_circle(p + Vector2(0, 10), r * 0.98, C_SHADOW)
	draw_circle(p, r, C_CREAM.darkened(0.16) if flash else Color(0.28, 0.12, 0.16))
	_ring(p, r, Color(C_CORAL_D, 0.95), 3.0)
	for k in range(8):
		var ang: float = float(k) * TAU / 8.0 + anim_clock * 0.16
		var v := Vector2(cos(ang), sin(ang))
		_line(p + v * r * 0.52, p + v * r * 0.92, Color(C_CORAL, 0.30), 1.3)
		draw_circle(p + v * r * 0.91, 2.0, Color(C_GOLD, 0.35))
	for k in [-1, 0, 1]:
		var a: float = dir.angle() + float(k) * 0.46
		var v2 := Vector2(cos(a), sin(a))
		_line(p + v2 * r * 0.40, p + v2 * (r + 9.0), C_IRON, 6.0)
		draw_circle(p + v2 * (r + 9.0), 4.2, C_CORAL_D)
		draw_circle(p + v2 * (r + 10.5), 2.2, C_GOLD)
	draw_circle(p, r * 0.40, Color(0.07, 0.07, 0.11))
	draw_circle(p + dir * r * 0.10, r * 0.23, C_CORAL)
	draw_circle(p + dir * r * 0.15, r * 0.09, Color(0.04, 0.05, 0.08))
	var cd: float = float(e["shoot_cd"])
	if cd < 0.55:
		_ring(p, r + 11.0, Color(C_GOLD, 0.55), 1.8, -PI * 0.5, -PI * 0.5 + TAU * (1.0 - clampf(cd / 0.55, 0.0, 1.0)), 18)
	if float(e["hp"]) < float(e["max_hp"]):
		_enemy_hp(p + Vector2(0, -r - 15.0), 38.0, float(e["hp"]) / float(e["max_hp"]), C_CORAL)


func _draw_undertow(e: Dictionary, p: Vector2, r: float, flash: bool) -> void:
	var phase: int = int(e["phase"])
	var accent: Color = C_CORAL if phase == 2 else C_AMBER
	var to: Vector2 = core.player_pos - p
	var dir: Vector2 = to.normalized() if to.length() > 0.001 else Vector2.RIGHT
	# halo
	draw_circle(p, r + 22.0, Color(accent, 0.045))
	_ring(p, r + 13.0, Color(accent, 0.23), 2.0)
	_ring(p, r + 26.0, Color(accent, 0.10), 1.1)
	# six slow tentacle arcs
	for k in range(6):
		var a0: float = anim_clock * (0.46 if k % 2 == 0 else -0.33) + float(k) * TAU / 6.0
		_ring(p, r + (5.0 if k % 2 == 0 else 15.0), Color(C_VIOLET if phase == 1 else C_CORAL, 0.55), 3.7, a0, a0 + 0.82, 12)
	draw_circle(p, r * 0.88, C_CREAM.darkened(0.25) if flash else (Color(0.10, 0.08, 0.20) if phase == 1 else Color(0.17, 0.065, 0.105)))
	_ring(p, r * 0.88, accent, 3.0)
	draw_circle(p, r * 0.68, Color(0.05, 0.05, 0.12))
	# petal lamps
	for k in range(6):
		var a: float = float(k) * TAU / 6.0 + anim_clock * 0.12
		var v := Vector2(cos(a), sin(a))
		draw_circle(p + v * r * 0.60, 6.4, C_VIOLET_D)
		draw_circle(p + v * r * 0.61, 3.6, Color(accent, 0.84))
	# the eye turns toward the warden
	var eye: Vector2 = p + dir * r * 0.11
	draw_circle(eye, r * 0.42, Color(0.94, 0.89, 0.72))
	draw_circle(eye + dir * r * 0.06, r * 0.27, C_SEA if phase == 1 else C_CORAL)
	draw_circle(eye + dir * r * 0.11, r * 0.15, Color(0.025, 0.035, 0.06))
	draw_circle(eye + dir * r * 0.16 + Vector2(-3.0, -3.0), r * 0.045, C_CREAM)
	# crown arcs / phase marks
	if phase == 2:
		for k in range(3):
			_ring(p, r * 0.50 + float(k) * 6.0, Color(C_CORAL, 0.30 - float(k) * 0.06), 1.6, -PI * 0.5, -PI * 0.5 + TAU * 0.75, 18)
	else:
		for k in range(3):
			_ring(p, r * 0.50 + float(k) * 6.0, Color(C_AMBER, 0.22 - float(k) * 0.05), 1.4, 0.0, PI * 0.72, 14)


func _draw_trails() -> void:
	for tr in trail:
		var a: float = clampf(float(tr["ttl"]) / float(tr["max"]), 0.0, 1.0)
		var p: Vector2 = tr["pos"]
		draw_circle(p, 15.0, Color(C_SEA, 0.12 * a))
		_ring(p, 17.0 + (1.0 - a) * 9.0, Color(C_CYAN, 0.34 * a), 2.0)


func _draw_player() -> void:
	var p: Vector2 = core.player_pos
	var aim: Vector2 = core.aim_dir
	var ang: float = aim.angle()
	var perp: Vector2 = Vector2(-aim.y, aim.x)
	# ground shadow
	draw_circle(p + Vector2(0.0, 6.0), 17.0, C_SHADOW)
	if core.pulse_flash > 0.0:
		_ring(p, 26.0 + (1.0 - core.pulse_flash / 0.38) * 22.0, Color(C_AMBER, core.pulse_flash / 0.38 * 0.7), 2.5)
	if core.hurt_invuln > 0.0:
		_ring(p, 22.0 + 2.0 * sin(anim_clock * 22.0), Color(C_CREAM, 0.65), 1.5)
	# cloak
	_fill_poly([p - aim * 5.0 + perp * 11.0, p - aim * 25.0 - perp * 2.0, p - aim * 5.0 - perp * 11.0, p - aim * 10.0], Color(0.32, 0.16, 0.15, 0.95))
	_stroke_poly([p - aim * 5.0 + perp * 11.0, p - aim * 25.0 - perp * 2.0, p - aim * 5.0 - perp * 11.0], Color(C_AMBER, 0.46), 1.3, false)
	# shoulder lights
	draw_circle(p + perp * 10.0 - aim * 3.0, 3.8, C_SEA)
	draw_circle(p + perp * -10.0 - aim * 3.0, 3.8, C_SEA)
	draw_circle(p, 16.5, Color(0.035, 0.092, 0.11))
	_ring(p, 16.5, C_AMBER, 2.5)
	_ring(p, 12.5, Color(C_SEA, 0.45), 1.2)
	# brass helmet / glass
	draw_circle(p, 10.8, Color(0.13, 0.28, 0.30))
	draw_circle(p + aim * 2.0, 7.2, C_CYAN)
	draw_circle(p + aim * 3.5, 4.0, Color(0.92, 1.0, 0.94, 0.95))
	draw_circle(p + aim * 5.0, 1.6, Color(0.04, 0.09, 0.1))
	# lamp-staff
	_line(p + aim * 9.0, p + aim * 31.0, C_IRON, 6.0)
	_line(p + aim * 15.0 + perp * 4.0, p + aim * 26.0 + perp * 4.0, Color(C_SEA, 0.4), 1.0)
	draw_circle(p + aim * 31.0, 9.0, Color(C_AMBER, 0.16))
	draw_circle(p + aim * 31.0, 5.2, C_AMBER)
	draw_circle(p + aim * 31.5, 2.5, C_CREAM)
	# Aegis frontal ward
	if core.shield_active:
		var half: float = float(core._pp()["shield_half_angle"])
		_ring(p, 33.0, Color(C_GOLD, 0.18), 11.0, ang - half, ang + half, 24)
		_ring(p, 33.0, Color(C_GOLD, 0.92), 4.0, ang - half, ang + half, 24)
		_ring(p, 27.0, Color(C_CYAN, 0.45), 1.4, ang - half * 0.92, ang + half * 0.92, 22)
		_diamond(p + aim * 32.0, 4.5, Color(C_CREAM, 0.88))
	# dash indicator
	if core.dash_left > 0.0:
		_ring(p, 23.0, Color(C_SEA, 0.75), 2.2)


func _draw_player_shots() -> void:
	for s in core.shots:
		if s["dead"]:
			continue
		var p: Vector2 = s["pos"]
		var v: Vector2 = s["vel"]
		var dir: Vector2 = v.normalized() if v.length() > 0.001 else Vector2.RIGHT
		_line(p - dir * 19.0, p, Color(C_AMBER, 0.45), 2.4)
		_line(p - dir * 9.0, p + dir * 2.0, C_CREAM, 3.2)
		draw_circle(p, 7.8, Color(C_GOLD, 0.12))
		draw_circle(p + dir * 2.0, 2.6, C_CREAM)


func _draw_fx() -> void:
	for f in fx:
		var a: float = clampf(float(f["ttl"]) / float(f["max"]), 0.0, 1.0)
		var p: Vector2 = f["pos"]
		var typ: String = str(f["type"])
		if typ == "spark":
			var col: Color = f.get("color", C_AMBER)
			var rad: float = 21.0 if bool(f.get("big", false)) else 12.0
			for k in range(5):
				var ang: float = float(int(f["seed"]) + k * 29) * 1.37
				var r0: float = (1.0 - a) * rad * 0.25
				var r1: float = (1.0 - a) * rad + 4.0
				_line(p + Vector2(cos(ang), sin(ang)) * r0, p + Vector2(cos(ang), sin(ang)) * r1, Color(col, a * 0.86), 2.0)
			draw_circle(p, 3.0 + a * 2.0, Color(C_CREAM, a * 0.8))
		elif typ == "ring":
			var r: float = float(f.get("radius", 40.0))
			var c2: Color = f.get("color", C_AMBER)
			var grow: float = 1.0 - a
			if bool(f.get("loud", false)):
				_ring(p, r * (0.28 + 0.72 * grow), Color(c2, a * 0.77), 2.0 + a * 4.5, 0.0, TAU, 64)
				_ring(p, r * (0.20 + 0.72 * grow), Color(C_CREAM, a * 0.35), 1.2, 0.0, TAU, 56)
			else:
				_ring(p, r + grow * 13.0, Color(c2, a * 0.72), 2.0, 0.0, TAU, 28)
		elif typ == "muzzle":
			var d: Vector2 = f.get("dir", Vector2.RIGHT)
			var b: Vector2 = p + d * (2.0 + (1.0 - a) * 10.0)
			draw_circle(b, 6.0 * a + 1.0, Color(C_CREAM, a * 0.9))
			_line(p, b, Color(C_AMBER, a * 0.7), 2.0)
		elif typ == "text":
			var txt: String = str(f.get("text", ""))
			var tc: Color = f.get("color", C_GOLD)
			_tc(txt, p.x, p.y - (1.0 - a) * 34.0, 17, Color(tc, clampf(a * 1.5, 0.0, 1.0)))


func _draw_hud() -> void:
	var total: int = core.wave_defs.size()
	draw_rect(Rect2(0.0, 0.0, W, 96.0), C_HUD, true)
	_line(Vector2(0.0, 96.5), Vector2(W, 96.5), Color(C_SEA, 0.42), 1.4)
	_line(Vector2(0.0, 99.0), Vector2(W, 99.0), Color(C_SEA, 0.10), 1.0)
	# row one
	_tx("WARDEN'S VITAL", 40.0, 27.0, 11, C_DIM)
	var hp_frac: float = core.hp / core.max_hp
	var hp_col: Color = C_CORAL if hp_frac < 0.30 else C_SEA
	_bar(Rect2(40.0, 36.0, 230.0, 15.0), hp_frac, hp_col, Color(0.075, 0.18, 0.20, 0.9))
	_tx("%d / %d" % [int(ceil(core.hp)), int(core.max_hp)], 282.0, 49.0, 14, C_CREAM)
	_tc("TIDE %02d / %02d" % [mini(core.wave_index + 1, total), total], 640.0, 26.0, 11, C_AMBER)
	var wname: String = str(core.wave_defs[core.wave_index]["name"]) if core.wave_index >= 0 and core.wave_index < total else ""
	_tc(wname, 640.0, 52.0, 21, C_CREAM)
	_tr("SCORE", 1238.0, 26.0, 11, C_DIM)
	_tr("%06d" % core.score, 1240.0, 54.0, 30, C_CREAM)
	# row two: ammo
	var ammo_label: String = "RELOADING  %.1fs" % maxf(core.reload_left, 0.0) if core.reloading else "LAMP CHARGE  %d / %d" % [core.ammo, core.magazine_size]
	var ammo_col: Color = C_AMBER if core.reloading else C_DIM
	_tx(ammo_label, 40.0, 65.0, 11, ammo_col)
	for i in range(core.magazine_size):
		var pip := Rect2(40.0 + float(i) * 17.0, 72.0, 12.0, 9.0)
		if core.reloading:
			var prog: float = 1.0 - clampf(core.reload_left / maxf(core.reload_time, 0.001), 0.0, 1.0)
			var lit: bool = float(i) < float(core.magazine_size) * prog
			draw_rect(pip, Color(C_AMBER, 0.76) if lit else Color(0.09, 0.19, 0.21, 0.9), true)
		else:
			draw_rect(pip, C_AMBER if i < core.ammo else Color(0.09, 0.19, 0.21, 0.9), true)
		draw_rect(pip, Color(C_GOLD, 0.22), false, 1.0)
	# ward
	_tx("AEGIS  %d" % int(round(core.ward)), 270.0, 65.0, 11, C_GOLD if core.shield_active else C_DIM)
	_bar(Rect2(270.0, 72.0, 160.0, 11.0), core.ward / core.max_ward, C_GOLD if core.shield_active else C_SEA, Color(0.075, 0.18, 0.20, 0.9))
	# sunburst
	var pulse_ready: bool = core.pulse_charge >= core.pulse_max
	var pulse_label: String = "SUNBURST  READY [E]" if pulse_ready else "SUNBURST  %d%%" % int(floor(core.pulse_charge))
	_tx(pulse_label, 466.0, 65.0, 11, C_GOLD if pulse_ready else C_DIM)
	_bar(Rect2(466.0, 72.0, 160.0, 11.0), core.pulse_charge / core.pulse_max, C_GOLD if pulse_ready else Color(0.70, 0.56, 0.85), Color(0.075, 0.18, 0.20, 0.9))
	# combo
	var tier: int = core.combo_tier(core.combo)
	var combo_text: String = "COMBO  --" if core.combo <= 0 else "COMBO %02d   x%d" % [core.combo, tier]
	_tr(combo_text, 1238.0, 76.0, 18, C_AMBER if core.combo >= 5 else C_DIM)
	draw_rect(Rect2(1058.0, 84.0, 180.0, 3.0), Color(0.09, 0.19, 0.21, 0.9), true)
	if core.combo > 0:
		var cf: float = clampf(core.combo_timer / float(core._pp()["combo_window"]), 0.0, 1.0)
		draw_rect(Rect2(1058.0, 84.0, 180.0 * cf, 3.0), C_AMBER, true)
	# bottom bar
	draw_rect(Rect2(0.0, 670.0, W, 50.0), C_HUD, true)
	_line(Vector2(0.0, 670.0), Vector2(W, 670.0), Color(C_SEA, 0.30), 1.2)
	_tx("BRINEGLASS  //  TIDEBORNE TRIAL", 32.0, 700.0, 11, Color(0.42, 0.61, 0.61, 0.86))
	_tc("WASD move   |   MOUSE aim   |   LMB fire   |   R reload   |   SPACE dash   |   SHIFT Aegis   |   E Sunburst", 640.0, 700.0, 12, Color(0.70, 0.82, 0.76, 0.95))
	_tr("[ESC] HOLD BREATH", 1248.0, 700.0, 11, C_DIM)
	# boss bar
	var b: Dictionary = _boss_enemy()
	if not b.is_empty():
		var frac: float = clampf(float(b["hp"]) / float(b["max_hp"]), 0.0, 1.0)
		var bcol: Color = C_CORAL if int(b["phase"]) == 2 else C_AMBER
		draw_rect(Rect2(354.0, 114.0, 572.0, 13.0), Color(0.02, 0.04, 0.055, 0.92), true)
		if frac > 0.0:
			draw_rect(Rect2(354.0, 114.0, 572.0 * frac, 13.0), bcol, true)
		draw_rect(Rect2(354.0, 114.0, 572.0, 13.0), Color(bcol.r, bcol.g, bcol.b, 0.58), false, 1.2)
		var tick_x: float = 354.0 + 572.0 * float(core.tuning["enemies"]["undertow"]["phase2_threshold"])
		_line(Vector2(tick_x, 111.0), Vector2(tick_x, 130.0), C_CREAM, 1.4)
		_tc("THE UNDERTOW MATRIARCH  //  PHASE %s" % ("I" if int(b["phase"]) == 1 else "II"), 640.0, 144.0, 11, bcol)


func _draw_wave_banner() -> void:
	if wave_banner_t <= 0.0 or wave_banner_idx < 0 or wave_banner_idx >= core.wave_defs.size():
		return
	var a: float = clampf(wave_banner_t / 0.38, 0.0, 1.0)
	var def: Dictionary = core.wave_defs[wave_banner_idx]
	draw_rect(Rect2(376.0, 160.0, 528.0, 116.0), Color(0.018, 0.052, 0.067, 0.88 * a), true)
	_line(Vector2(376.0, 160.0), Vector2(904.0, 160.0), Color(C_AMBER, 0.55 * a), 1.3)
	_line(Vector2(376.0, 276.0), Vector2(904.0, 276.0), Color(C_AMBER, 0.55 * a), 1.3)
	_tc("WAVE %02d / %02d" % [wave_banner_idx + 1, core.wave_defs.size()], 640.0, 187.0, 12, _with_a(C_AMBER, a))
	_tc(str(def["name"]), 640.0, 227.0, 30, _with_a(C_CREAM, a))
	_tc(str(def["tagline"]), 640.0, 253.0, 15, _with_a(C_DIM, a))


func _draw_phase_banner() -> void:
	if phase_banner_t <= 0.0:
		return
	var a: float = clampf(phase_banner_t / 0.42, 0.0, 1.0)
	draw_rect(Rect2(310.0, 286.0, 660.0, 104.0), Color(0.025, 0.035, 0.06, 0.86 * a), true)
	_line(Vector2(310.0, 286.0), Vector2(970.0, 286.0), Color(C_CORAL, 0.72 * a), 1.5)
	_line(Vector2(310.0, 390.0), Vector2(970.0, 390.0), Color(C_CORAL, 0.72 * a), 1.5)
	_tc("PHASE II", 640.0, 333.0, 42, _with_a(C_CORAL, a))
	_tc("THE ABYSS UNCHAINED", 640.0, 366.0, 15, _with_a(C_CREAM, a))


func _draw_pause() -> void:
	draw_rect(Rect2(0.0, 0.0, W, H), Color(0.01, 0.025, 0.035, 0.74), true)
	var panel := Rect2(392.0, 242.0, 496.0, 236.0)
	draw_rect(panel, Color(0.028, 0.082, 0.10, 0.985), true)
	draw_rect(panel, Color(C_AMBER, 0.54), false, 1.8)
	_tc("HOLD BREATH", 640.0, 310.0, 42, C_CREAM)
	_tc("The tide waits. So do you.", 640.0, 340.0, 15, C_DIM)
	_line(Vector2(450.0, 357.0), Vector2(830.0, 357.0), Color(C_AMBER, 0.28), 1.0)
	_tc("ESC / P  -  RESUME        T  -  RESTART", 640.0, 405.0, 15, C_AMBER)
	_tc("AEGIS  %d      SUNBURST  %d%%      SCORE  %06d" % [int(round(core.ward)), int(core.pulse_charge), core.score], 640.0, 444.0, 12, C_DIM)


func _draw_stat_value(cx: float, label_y: float, label: String, value: String, value_y: float, col: Color) -> void:
	_tc(label, cx, label_y, 11, C_DIM)
	_tc(value, cx, value_y, 27, col)


func _draw_result() -> void:
	var res: Dictionary = result_snapshot
	var won: bool = bool(res.get("passed", false))
	var ink: Color = C_AMBER if won else C_CORAL
	draw_rect(Rect2(0.0, 0.0, W, H), Color(0.008, 0.022, 0.031, 0.82), true)
	# faint final tide lines behind the plaque
	for k in range(5):
		_ellipse(Vector2(640.0, 390.0), 430.0 + float(k) * 60.0, 220.0 + float(k) * 30.0, Color(ink, 0.055), 1.2)
	var panel := Rect2(248.0, 98.0, 784.0, 592.0)
	draw_rect(Rect2(panel.position + Vector2(8.0, 10.0), panel.size), Color(0.0, 0.0, 0.0, 0.42), true)
	draw_rect(panel, Color(0.028, 0.080, 0.096, 0.988), true)
	draw_rect(panel, Color(ink, 0.62), false, 2.0)
	draw_rect(Rect2(panel.position + Vector2(8.0, 8.0), panel.size - Vector2(16.0, 16.0)), Color(ink, 0.14), false, 1.0)
	for corner in [[panel.position + Vector2(8, 8), Vector2(1, 1)], [Vector2(panel.end.x - 8, panel.position.y + 8), Vector2(-1, 1)], [panel.end - Vector2(8, 8), Vector2(-1, -1)], [Vector2(panel.position.x + 8, panel.end.y - 8), Vector2(1, -1)]]:
		var cp: Vector2 = corner[0]
		var cs: Vector2 = corner[1]
		_line(cp + Vector2(0, 14 * cs.y), cp, Color(ink, 0.8), 2.0)
		_line(cp, cp + Vector2(14 * cs.x, 0), Color(ink, 0.8), 2.0)
	_tc("SETTLEMENT  /  TIDEBORNE TRIAL", 640.0, 135.0, 12, C_DIM)
	_tc("THE LANTERN HOLDS" if won else "THE TIDE TAKES ALL", 640.0, 188.0, 43, C_CREAM if won else C_CORAL)
	_line(Vector2(438.0, 208.0), Vector2(618.0, 208.0), Color(ink, 0.48), 1.2)
	_diamond(Vector2(640.0, 208.0), 4.5, ink)
	_line(Vector2(662.0, 208.0), Vector2(842.0, 208.0), Color(ink, 0.48), 1.2)
	_tc("WARDEN'S SCORE", 640.0, 238.0, 11, C_DIM)
	_tc(_fmt_int(int(res.get("score", 0))), 640.0, 300.0, 66, C_GOLD if won else C_CREAM)
	if bool(res.get("new_record", false)):
		_tc("NEW RECORD  /  BEST %s" % _fmt_int(best_score), 640.0, 332.0, 14, C_GOLD)
	else:
		_tc("BEST RECORD  /  %s" % _fmt_int(best_score), 640.0, 332.0, 14, C_DIM)
	# rank seal
	var rk: String = str(res.get("rank", "D"))
	_ring(Vector2(972.0, 157.0), 27.0, Color(ink, 0.78), 1.8)
	_ring(Vector2(972.0, 157.0), 22.0, Color(ink, 0.25), 1.0)
	_tc(rk, 972.0, 168.0, 26, ink)
	_tc("RANK", 972.0, 196.0, 9, C_DIM)
	# stats
	var acc: float = float(res.get("accuracy", 0.0)) * 100.0
	var dmg: int = int(round(float(res.get("damage_taken", 0.0))))
	_draw_stat_value(384.0, 368.0, "WAVES CLEARED", "%d / %d" % [int(res.get("waves_cleared", 0)), core.wave_defs.size()], 402.0, ink)
	_draw_stat_value(640.0, 368.0, "KILLS", str(int(res.get("kills", 0))), 402.0, C_CREAM)
	_draw_stat_value(896.0, 368.0, "ACCURACY", "%d%%" % int(round(acc)), 402.0, C_CREAM)
	_draw_stat_value(384.0, 438.0, "BEST COMBO", str(int(res.get("max_combo", 0))), 472.0, C_CREAM)
	_draw_stat_value(640.0, 438.0, "TIME", _fmt_time(float(res.get("time", 0.0))), 472.0, C_CREAM)
	_draw_stat_value(896.0, 438.0, "DAMAGE TAKEN", str(dmg), 472.0, C_CREAM)
	_line(Vector2(444.0, 492.0), Vector2(836.0, 492.0), Color(ink, 0.20), 1.0)
	_tc("PULSE %d   /   DASH %d   /   RELOAD %d   /   AEGIS BLOCKS %d" % [int(res.get("pulses_used", 0)), int(res.get("dashes_used", 0)), int(res.get("reloads_completed", 0)), int(res.get("shield_blocks", 0))], 640.0, 514.0, 12, C_DIM)
	var br: Rect2 = _retry_rect()
	draw_rect(Rect2(br.position + Vector2(4.0, 4.0), br.size), Color(0.0, 0.0, 0.0, 0.40), true)
	draw_rect(br, C_AMBER if won else C_CORAL, true)
	_tc("ENTER / R  -  RELIGHT THE BEACON", br.position.x + br.size.x * 0.5, br.position.y + 31.0, 16, Color(0.035, 0.085, 0.097))
	_tc("ESC  -  RETURN TO TITLE", 640.0, 654.0, 12, C_DIM)
	_tc("SEED %d  /  %s" % [int(res.get("seed", RUN_SEED)), "VICTORY" if won else "DEFEAT"], 640.0, 679.0, 10, Color(0.35, 0.50, 0.51, 0.85))
