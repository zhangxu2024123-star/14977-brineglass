extends SceneTree
## BRINEGLASS (14977) - deterministic headless contract tests.
## Run: godot --headless --path reference --script "$PWD/tests/test_core.gd"
## Uses the public gameplay model plus targeted synthetic fixtures for the
## incoming-bolt shield / dash probes. The full-bot section uses only the same
## public input API a human uses.

const DT: float = 1.0 / 60.0
var CoreScript
var PilotScript
var passed: int = 0
var failed: int = 0
var total: int = 0


func _initialize() -> void:
	CoreScript = load("res://scripts/brine_core.gd")
	PilotScript = load("res://scripts/autopilot.gd")
	print("# BRINEGLASS 14977 core contract tests")
	_test_data_and_entry()
	_test_movement_and_arena()
	_test_firing_reload()
	_test_dash()
	_test_shield()
	_test_waves_ai()
	_test_combo_and_pulse()
	_test_full_pilot()
	_test_failure_and_retry()
	print("# pass %d / # fail %d / # total %d" % [passed, failed, total])
	print("FULL_RUN %s" % ("PASS" if failed == 0 else "FAIL"))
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


func near(a: float, b: float, eps: float = 0.05) -> bool:
	return absf(a - b) <= eps


func new_core(seed_value: int = 14977):
	return CoreScript.new(seed_value)


func step_many(core, ticks: int, inp: Dictionary = {}) -> void:
	for i in range(ticks):
		core.step(DT, inp)


func _test_data_and_entry() -> void:
	var core = new_core()
	check("data files loaded; 5 waves and 4 enemy types", core.data_ok and core.wave_defs.size() == 5 and core.tuning["enemies"].size() == 4)
	check("fresh model is in ready state with full lantern", core.status == "ready" and near(core.hp, 100.0) and core.ammo == 8 and core.score == 0)
	check("start_run enters wave 1, intermission 1.5 s, 8 queued spawns", core.start_run(14977) and core.status == "playing" and core.wave_index == 0 and near(core.intermission, 1.5) and core.spawn_queue.size() == 8)
	var a = new_core(14977)
	var b = new_core(14977)
	a.start_run(14977)
	b.start_run(14977)
	step_many(a, 100)
	step_many(b, 100)
	var same_pos: bool = a.enemies.size() == b.enemies.size() and a.enemies.size() > 0
	if same_pos:
		for i in range(a.enemies.size()):
			same_pos = same_pos and (a.enemies[i]["pos"] as Vector2).is_equal_approx(b.enemies[i]["pos"])
	check("same seed reproduces spawn positions and state", same_pos and a.get_snapshot()["hp"] == b.get_snapshot()["hp"] and a.time == b.time)
	var c = new_core(14978)
	c.start_run(14978)
	check("different seed changes the authored spawn RNG stream", (core.spawn_queue[0]["pos"] as Vector2).distance_to(c.spawn_queue[0]["pos"]) > 1.0, "both seeds picked the same first rim point")
	check("result contract exposes outcome, score, accuracy and telemetry", core.get_result().has("outcome") and core.get_result().has("accuracy") and core.get_result().has("boss_phase_reached") and core.get_snapshot().has("enemy_count"))


func _test_movement_and_arena() -> void:
	var core = new_core()
	core.start_run(14977)
	step_many(core, 30, {"move": Vector2(1, 0), "aim": Vector2(1, 0)})
	check("cardinal movement travels 235 px/s (30 ticks = 117.5 px)", near(core.player_pos.x - 640.0, 117.5, 0.3) and near(core.player_pos.y, 390.0, 0.2), str(core.player_pos))
	var x0: float = core.player_pos.x
	var y0: float = core.player_pos.y
	step_many(core, 30, {"move": Vector2(1, -1), "aim": Vector2(1, 0)})
	var moved: float = Vector2(core.player_pos.x - x0, core.player_pos.y - y0).length()
	check("diagonal input is normalised to the same move speed", near(moved, 117.5, 0.4) and core.player_pos.x > x0 and core.player_pos.y < y0, "moved=%.3f" % moved)
	core.start_run(14977)
	core.player_pos = Vector2(1210.0, 112.0)
	core.step(DT, {"move": Vector2(1, -1), "aim": Vector2.RIGHT})
	check("player is clamped inside the court by its radius", near(core.player_pos.x, 1216.0 - 15.0, 0.01) and near(core.player_pos.y, 106.0 + 15.0, 0.01), str(core.player_pos))
	core.step(DT, {"aim": Vector2(3, 4)})
	check("aim vector is normalised without moving", near(core.aim_dir.x, 0.6, 0.0001) and near(core.aim_dir.y, 0.8, 0.0001))


func _test_firing_reload() -> void:
	var core = new_core()
	core.start_run(14977)
	core.step(DT, {"aim": Vector2.RIGHT, "fire": true})
	check("first shot spends one lamp charge and creates one tracer", core.shots.size() == 1 and core.ammo == 7 and core.shots_fired == 1 and core.shots_hit == 0)
	var s: Dictionary = core.shots[0]
	check("shot fields match tuning after one tick: 18 dmg, 900 px/s, muzzle 662 -> 677", near(float(s["damage"]), 18.0) and (s["vel"] as Vector2).is_equal_approx(Vector2(900, 0)) and near(float(s["life"]), 1.15 - DT, 0.001) and near((s["prev"] as Vector2).x, 640.0 + 22.0, 0.01) and near((s["pos"] as Vector2).x, 677.0, 0.01))
	check("shot sets the 0.15 s fire interval", near(core.fire_cd, 0.15, 0.01))
	core.start_run(14977)
	step_many(core, 100, {"move": Vector2.ZERO, "aim": Vector2.RIGHT, "fire": true})
	check("held fire empties exactly the 8-round magazine by 1.67 s", core.shots_fired == 8 and core.ammo == 0 and not core.reloading, "fired=%d ammo=%d" % [core.shots_fired, core.ammo])
	step_many(core, 6, {"move": Vector2.ZERO, "aim": Vector2.RIGHT, "fire": true})
	check("an empty lantern cannot fire until reloaded", core.shots_fired == 8 and core.ammo == 0 and core.reloads_completed == 0)
	check("try_reload is accepted only when the magazine is not full", core.try_reload() and core.reloading and near(core.reload_left, 1.15, 0.001) and not core.try_reload())
	step_many(core, 60, {"move": Vector2.ZERO, "aim": Vector2.RIGHT, "fire": true})
	check("reload locks fire for its first second", core.reloading and near(core.reload_left, 0.15, 0.025) and core.shots_fired == 8 and core.ammo == 0, "left=%.3f fired=%d" % [core.reload_left, core.shots_fired])
	step_many(core, 12, {"move": Vector2.ZERO, "aim": Vector2.RIGHT})
	check("reload completes at 1.15 s and refills all 8 charges", not core.reloading and core.ammo == 8 and core.reloads_completed == 1)
	var c2 = new_core()
	c2.start_run(14977)
	step_many(c2, 12, {"aim": Vector2.RIGHT, "fire": true})
	check("two quick shots leave 6 rounds before a tactical reload", c2.shots_fired == 2 and c2.ammo == 6)
	check("mid-magazine reload starts", c2.try_reload())
	step_many(c2, 69, {"move": Vector2.ZERO})
	check("mid-magazine reload takes 1.15 s and tops up to 8", not c2.reloading and c2.ammo == 8 and c2.reloads_completed == 1)
	var full = new_core()
	full.start_run(14977)
	check("reload refused with a full magazine", not full.try_reload() and not full.reloading)


func _test_dash() -> void:
	var core = new_core()
	core.start_run(14977)
	check("try_dash starts a 0.16 s dash with 1.15 s cooldown", core.try_dash(Vector2(0, 1)) and near(core.dash_left, 0.16, 0.001) and near(core.dash_cd, 1.15, 0.001) and core.dashes_used == 1 and core.dash_dir.is_equal_approx(Vector2(0, 1)))
	step_many(core, 9, {"move": Vector2(0, -1), "aim": Vector2.RIGHT, "fire": true})
	check("dash ignores the stick direction and fire, moving 800 px/s", near(core.player_pos.y - 390.0, 120.0, 0.2) and near(core.player_pos.x, 640.0, 0.2) and core.shots_fired == 0, str(core.player_pos))
	check("a second dash is refused during cooldown", not core.try_dash(Vector2(0, 1)))
	var guard: int = 0
	while core.dash_cd > 0.0001 and guard < 90:
		core.step(DT, {"move": Vector2.ZERO})
		guard += 1
	check("dash cooldown recovers in about 69 ticks", guard >= 58 and guard <= 72, "remaining ticks=%d" % guard)
	check("dash is available again after cooldown", core.try_dash(Vector2(0, 1)))

	var d = new_core()
	d.start_run(14977)
	d.try_dash(Vector2(0, 1))
	step_many(d, 10, {"move": Vector2.ZERO})
	var anchor: Vector2 = d.player_pos
	var dash_inv: float = d.dash_invuln
	d.hostile_shots = [{"pos": anchor, "prev": anchor, "vel": Vector2.ZERO, "radius": 20.0, "life": 5.0, "damage": 9.0, "kind": "test", "dead": false}]
	step_many(d, 3, {"move": Vector2.ZERO, "aim": Vector2.RIGHT})
	check("dash i-frames let a bolt pass through rather than deleting it", near(d.hp, 100.0, 0.001) and d.hostile_shots.size() == 1 and not bool(d.hostile_shots[0]["dead"]) and dash_inv > 0.04 and near(d.player_pos.x, anchor.x, 0.01), "hp=%.2f dash_inv=%.3f shots=%d" % [d.hp, dash_inv, d.hostile_shots.size()])
	var guard2: int = 0
	while d.hp >= 100.0 and guard2 < 60:
		d.step(DT, {"move": Vector2.ZERO, "aim": Vector2.RIGHT})
		guard2 += 1
	check("after i-frames end the waiting bolt lands for 9 damage", near(d.hp, 91.0, 0.001) and d.hostile_shots.is_empty() and guard2 >= 1 and guard2 <= 12, "guard=%d hp=%.2f" % [guard2, d.hp])


func _test_shield() -> void:
	var core = new_core()
	core.start_run(14977)
	step_many(core, 10, {"move": Vector2.ZERO, "aim": Vector2.RIGHT, "fire": true, "shield": true})
	check("Aegis raises, drains ward and suppresses fire", core.shield_active and core.ward < 96.5 and core.ward > 95.0 and core.ammo == 8 and core.shots_fired == 0, "ward=%.2f ammo=%d" % [core.ward, core.ammo])
	step_many(core, 1, {"move": Vector2.ZERO, "aim": Vector2.RIGHT, "shield": false})
	check("releasing Aegis clears shield_active", not core.shield_active)

	var sh = new_core()
	sh.start_run(14977)
	var front_pos: Vector2 = sh.player_pos + Vector2(70.0, 0.0)
	sh.hostile_shots = [{"pos": front_pos, "prev": front_pos, "vel": Vector2(-300.0, 0.0), "radius": 5.0, "life": 4.0, "damage": 10.0, "kind": "test_front", "dead": false}]
	step_many(sh, 12, {"move": Vector2.ZERO, "aim": Vector2.RIGHT, "shield": true})
	check("Aegis catches a frontal bolt within reach, costs 6 ward, no hull damage", sh.shield_blocks == 1 and near(sh.hp, 100.0, 0.001) and sh.hostile_shots.is_empty() and near(sh.ward, 100.0 - 26.0 * 12.0 * DT - 6.0, 0.25), "blocks=%d hp=%.1f ward=%.2f" % [sh.shield_blocks, sh.hp, sh.ward])
	var rear = new_core()
	rear.start_run(14977)
	var rear_pos: Vector2 = rear.player_pos + Vector2(-70.0, 0.0)
	rear.hostile_shots = [{"pos": rear_pos, "prev": rear_pos, "vel": Vector2(300.0, 0.0), "radius": 5.0, "life": 4.0, "damage": 10.0, "kind": "test_rear", "dead": false}]
	step_many(rear, 12, {"move": Vector2.ZERO, "aim": Vector2.RIGHT, "shield": true})
	check("Aegis is directional: a rear bolt bypasses the shield", rear.shield_blocks == 0 and near(rear.hp, 90.0, 0.001) and rear.hostile_shots.is_empty(), "blocks=%d hp=%.2f" % [rear.shield_blocks, rear.hp])
	var breakc = new_core()
	breakc.start_run(14977)
	breakc.ward = 2.0
	breakc.ward_delay = 0.0
	step_many(breakc, 10, {"move": Vector2.ZERO, "aim": Vector2.RIGHT, "shield": true})
	check("empty ward breaks and locks Aegis until Shift is released", not breakc.shield_active and breakc.shield_lock and breakc.ward <= 0.001)
	step_many(breakc, 110, {"move": Vector2.ZERO, "aim": Vector2.RIGHT})
	check("Aegis ward regenerates after release and the 0.75 s delay", not breakc.shield_lock and breakc.ward > 5.0, "ward=%.2f" % breakc.ward)
	var regen = new_core()
	regen.start_run(14977)
	regen.ward = 50.0
	regen.ward_delay = 0.0
	step_many(regen, 30, {"move": Vector2.ZERO, "aim": Vector2.RIGHT})
	check("ward regenerates at 18/s outside shield", near(regen.ward, 59.0, 0.08), "ward=%.3f" % regen.ward)


func _test_waves_ai() -> void:
	var core = new_core()
	core.start_run(14977)
	var first_pos: Vector2 = core.spawn_queue[0]["pos"]
	check("first wave telegraph is scheduled after a 1.5 s intermission", near(float(core.spawn_queue[0]["at"]), 0.0) and _arena_has(first_pos), str(first_pos))
	step_many(core, 100, {"move": Vector2.ZERO, "aim": Vector2.RIGHT})
	check("first drowner exists but is still in its 0.70 s spawn guard", core.enemies.size() == 1 and str(core.enemies[0]["kind"]) == "drowner" and float(core.enemies[0]["spawn_t"]) > 0.45 and float(core.enemies[0]["spawn_t"]) < 0.70 and core.wave_elapsed > 0.0)

	var chase = new_core()
	chase.start_run(14977)
	var guard: int = 0
	while guard < 400 and not _has_active_kind(chase, "drowner"):
		chase.step(DT, {"move": Vector2.ZERO, "aim": Vector2.RIGHT})
		guard += 1
	var tracked = _first_active_kind(chase, "drowner")
	var d0: float = chase.player_pos.distance_to(tracked["pos"])
	step_many(chase, 30, {"move": Vector2.ZERO, "aim": Vector2.RIGHT})
	var tracked2 = _enemy_by_id(chase, int(tracked["id"]))
	check("drowner AI chases the warden", tracked2 != null and d0 - chase.player_pos.distance_to(tracked2["pos"]) > 30.0, "d0=%.1f d1=%.1f" % [d0, chase.player_pos.distance_to(tracked2["pos"]) if tracked2 != null else -1.0])

	var tide = new_core()
	tide.start_run(14977)
	guard = 0
	while guard < 60 * 7 and tide.status == "playing":
		var found: bool = false
		for e in tide.enemies:
			if str(e["kind"]) == "tidecaller" and float(e["spawn_t"]) <= 0.0:
				found = true
				break
		if found:
			break
		tide.step(DT, {"move": Vector2.ZERO, "aim": Vector2.RIGHT})
		guard += 1
	check("wave 1 eventually fields a live tidecaller", guard < 60 * 7 and _has_active_kind(tide, "tidecaller"))
	guard = 0
	while guard < 60 * 12 and tide.status == "playing" and tide.hostile_shots.is_empty():
		tide.step(DT, {"move": Vector2.ZERO, "aim": Vector2.RIGHT})
		guard += 1
	var bolt: Dictionary = tide.hostile_shots[0] if not tide.hostile_shots.is_empty() else {}
	check("tidecaller fires an aimed bolt: 300 px/s, 10 dmg, radius 5", not bolt.is_empty() and str(bolt["kind"]) == "bolt" and near((bolt["vel"] as Vector2).length(), 300.0, 0.05) and near(float(bolt["damage"]), 10.0) and near(float(bolt["radius"]), 5.0) and int(tide.hostile_shots_fired.get("bolt", 0)) >= 1, str(bolt))


func _arena_has(p: Vector2) -> bool:
	return p.x > 64.0 and p.x < 1216.0 and p.y > 106.0 and p.y < 668.0


func _has_active_kind(core, kind: String) -> bool:
	return _first_active_kind(core, kind) != null


func _first_active_kind(core, kind: String):
	for e in core.enemies:
		if not e["dead"] and str(e["kind"]) == kind and float(e["spawn_t"]) <= 0.0:
			return e
	return null


func _enemy_by_id(core, ident: int):
	for e in core.enemies:
		if int(e["id"]) == ident and not e["dead"]:
			return e
	return null


func _test_combo_and_pulse() -> void:
	var core = new_core()
	var curve_ok: bool = true
	for pair in [[0, 1], [1, 1], [4, 1], [5, 2], [9, 2], [10, 3], [14, 3], [15, 4], [19, 4], [20, 5], [21, 5], [80, 5]]:
		if core.combo_tier(int(pair[0])) != int(pair[1]):
			curve_ok = false
	check("combo tiers rise every 5 kills, capped at x5", curve_ok)
	core.start_run(14977)
	core.combo = 7
	core.combo_timer = 0.02
	core.max_combo = 7
	step_many(core, 3, {"move": Vector2.ZERO, "aim": Vector2.RIGHT})
	var dropped: bool = false
	for ev in core.pop_events():
		if str(ev["type"]) == "combo_drop" and str(ev.get("reason", "")) == "timeout":
			dropped = true
	check("combo expires after the 4.5 s window with a timeout event", core.combo == 0 and dropped, "combo=%d dropped=%s" % [core.combo, str(dropped)])

	var p = new_core()
	p.start_run(14977)
	p.pulse_charge = 47.0
	check("Sunburst is refused below 100 charge", not p.try_pulse() and p.pulses_used == 0 and p.pulse_charge == 47.0)
	var ep: Vector2 = p.player_pos + Vector2(120.0, 0.0)
	var enemy: Dictionary = {"id": 9001, "kind": "drowner", "pos": ep, "hp": 30.0, "max_hp": 34.0, "radius": 16.0, "speed": 96.0, "contact": 9.0, "touch_cd": 0.0, "spawn_t": 0.0, "flash": 0.0, "dead": false, "phase": 1, "volley": 0, "orbit": 1.0, "shoot_cd": 0.0, "summon_cd": 0.0}
	p.enemies = [enemy]
	var nearpos: Vector2 = p.player_pos + Vector2(0.0, 90.0)
	var farpos: Vector2 = p.player_pos + Vector2(-420.0, 0.0)
	p.hostile_shots = [
		{"pos": nearpos, "prev": nearpos, "vel": Vector2.ZERO, "radius": 5.0, "life": 3.0, "damage": 10.0, "kind": "test_near", "dead": false},
		{"pos": farpos, "prev": farpos, "vel": Vector2.ZERO, "radius": 5.0, "life": 3.0, "damage": 10.0, "kind": "test_far", "dead": false}
	]
	p.pulse_charge = 100.0
	var did: bool = p.try_pulse()
	check("Sunburst at 100 consumes charge, kills in 245 radius and awards 100 x1", did and near(p.pulse_charge, 14.0, 0.001) and p.kills == 1 and p.score == 100 and p.combo == 1 and p.max_combo == 1 and p.kills_by_kind.get("drowner", 0) == 1 and p.enemies.is_empty(), "charge=%.1f kills=%d score=%d combo=%d enemies=%d" % [p.pulse_charge, p.kills, p.score, p.combo, p.enemies.size()])
	check("Sunburst deletes hostile bolts inside radius but keeps those outside", p.hostile_shots.size() == 1 and str(p.hostile_shots[0]["kind"]) == "test_far", "left=%d" % p.hostile_shots.size())
	check("Sunburst cannot be double-cast on the 14 charge gained from a kill", not p.try_pulse() and p.pulses_used == 1)
	var snap: Dictionary = p.get_snapshot()
	check("snapshot reflects live state after the synthetic pulse fixture", snap.get("status") == "playing" and int(snap.get("enemy_count", -1)) == 0 and int(snap.get("pulses_used", 0)) == 1 and near(float(snap.get("hp", 0.0)), 100.0))


func _test_full_pilot() -> void:
	var core = new_core(14977)
	var pilot = PilotScript.new()
	core.start_run(14977)
	var events: Dictionary = {}
	var guard: int = 0
	while core.status == "playing" and guard < 60 * 260:
		var a: Dictionary = pilot.compute(core)
		if bool(a["reload"]):
			core.try_reload()
		if bool(a["dash"]):
			core.try_dash(a["move"])
		if bool(a["pulse"]):
			core.try_pulse()
		core.step(DT, {"move": a["move"], "aim": a["aim"], "fire": a["fire"], "shield": a["shield"]})
		guard += 1
		for ev in core.pop_events():
			var key: String = str(ev["type"])
			if key == "boss_volley":
				key = "boss_volley_p%d" % int(ev.get("phase", 0))
			events[key] = int(events.get(key, 0)) + 1
	var res: Dictionary = core.get_result()
	check("built-in deterministic pilot clears all five tides (automatic, not human)", core.status == "victory" and bool(res["passed"]) and int(res["waves_cleared"]) == 5 and int(res["kills"]) >= 61 and float(res["time"]) > 60.0 and float(res["time"]) < 180.0 and guard < 60 * 260, "status=%s guard=%d time=%.2f kills=%d" % [core.status, guard, float(res["time"]), int(res["kills"])])
	check("victory exercises all three hostile shot families and both boss phases", int(res["boss_phase_reached"]) == 2 and int(res["hostile_shots_fired"]["bolt"]) > 0 and int(res["hostile_shots_fired"]["mortar"]) > 0 and int(res["hostile_shots_fired"]["boss"]) >= 100 and int(events.get("boss_volley_p1", 0)) >= 1 and int(events.get("boss_volley_p2", 0)) >= 1 and int(events.get("boss_phase", 0)) == 1, "%s boss_volleys=%d/%d phase_events=%d" % [str(res["hostile_shots_fired"]), int(events.get("boss_volley_p1", 0)), int(events.get("boss_volley_p2", 0)), int(events.get("boss_phase", 0))])
	check("victory uses reload, Sunburst, attacks and Aegis blocks", int(res["reloads_completed"]) >= 20 and int(res["pulses_used"]) >= 1 and int(res["dashes_used"]) >= 1 and int(res["shield_blocks"]) >= 1 and int(res["shots_fired"]) > int(res["shots_hit"]) and int(events.get("block", 0)) == int(res["shield_blocks"]), "reloads=%d pulses=%d dashes=%d blocks=%d shots=%d/%d" % [int(res["reloads_completed"]), int(res["pulses_used"]), int(res["dashes_used"]), int(res["shield_blocks"]), int(res["shots_hit"]), int(res["shots_fired"])])
	check("victory accuracy is hits/shots and combo remains coherent", near(float(res["accuracy"]), float(res["shots_hit"]) / float(res["shots_fired"]), 0.000001) and float(res["accuracy"]) > 0.45 and float(res["accuracy"]) <= 1.0 and int(res["max_combo"]) >= 20 and int(res["max_combo"]) <= int(res["kills"]), "accuracy=%.3f combo=%d kills=%d" % [float(res["accuracy"]), int(res["max_combo"]), int(res["kills"])])
	check("full victory crossed four ordinary wave clears and one boss phase event", int(events.get("wave_clear", 0)) == 4 and int(events.get("victory", 0)) == 1 and int(events.get("defeat", 0)) == 0 and int(events.get("reload_done", 0)) == int(res["reloads_completed"]), "wave_clear=%d victory=%d reload_done=%d" % [int(events.get("wave_clear", 0)), int(events.get("victory", 0)), int(events.get("reload_done", 0))])
	print("# pilot summary " + JSON.stringify({"time": float(res["time"]), "hp": core.hp, "score": int(res["score"]), "kills": int(res["kills"]), "accuracy": float(res["accuracy"]), "max_combo": int(res["max_combo"]), "dashes": int(res["dashes_used"]), "pulses": int(res["pulses_used"]), "reloads": int(res["reloads_completed"]), "blocks": int(res["shield_blocks"]), "damage_taken": float(res["damage_taken"])}))
	check("start_run retries from victory with every per-run stat reset", core.start_run(14977) and core.status == "playing" and near(core.hp, 100.0) and core.ammo == 8 and core.score == 0 and core.kills == 0 and core.max_combo == 0 and core.wave_index == 0 and core.enemies.is_empty() and core.boss_phase_reached == 0 and core.dashes_used == 0 and core.pulses_used == 0 and core.shots_fired == 0, "status=%s hp=%.1f score=%d" % [core.status, core.hp, core.score])


func _test_failure_and_retry() -> void:
	var core = new_core(14977)
	var pilot = PilotScript.new()
	core.start_run(14977)
	var guard: int = 0
	while core.status == "playing" and guard < 60 * 80:
		core.step(DT, {"move": Vector2.ZERO, "aim": Vector2.RIGHT, "fire": false, "shield": false})
		guard += 1
	var res: Dictionary = core.get_result()
	check("standing still without firing is defeated by the tide", core.status == "defeat" and not bool(res["passed"]) and near(core.hp, 0.0, 0.001) and float(res["time"]) > 5.0 and float(res["time"]) < 40.0, "status=%s hp=%.1f t=%.2f guard=%d" % [core.status, core.hp, float(res["time"]), guard])
	check("idle defeat has zero kills, zero shots, zero accuracy and full damage tally", int(res["kills"]) == 0 and int(res["shots_fired"]) == 0 and near(float(res["accuracy"]), 0.0) and float(res["damage_taken"]) >= 100.0 and int(res["waves_cleared"]) == 0 and int(res["pulses_used"]) == 0, str(res))
	check("start_run retries from defeat with a clean playing state", core.start_run(14977) and core.status == "playing" and near(core.hp, 100.0) and core.ammo == 8 and core.kills == 0 and core.score == 0 and core.damage_taken == 0.0 and core.wave_index == 0 and core.spawn_queue.size() == 8 and core.enemies.is_empty(), "status=%s hp=%.1f score=%d" % [core.status, core.hp, core.score])
	# A human-like idle run must not silently use movement, shots or abilities.
	check("idle run leaves dash / pulse / reload telemetry at zero", core.dash_cd == 0.0 and core.ward == 100.0 and int(core.pulses_used) == 0 and int(core.reloads_completed) == 0 and not core.reloading)
