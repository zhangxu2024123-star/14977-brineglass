extends SceneTree
## BRINEGLASS order 14977 -- INDEPENDENT verifier harness (never loads the
## candidate's tests, autopilot or screenshots).  verify.py copies this file into
## a temporary candidate copy and runs it headless.  It drives only the public
## contract in PROBLEM.md, uses its own inline oracle pilot and its own expected
## tuning constants.
##
## Usage: godot --headless --path <candidate copy> --script res://__verify_harness.gd -- --out=/tmp/report.json

const DT: float = 1.0 / 60.0
const ARENA_LEFT: float = 64.0
const ARENA_TOP: float = 106.0
const ARENA_RIGHT: float = 1216.0
const ARENA_BOTTOM: float = 668.0
const HOME: Vector2 = Vector2(640.0, 390.0)
const REQUIRED_METHODS: Array = ["reset", "start_run", "step", "try_reload", "try_dash", "try_pulse", "combo_tier", "pop_events", "get_result", "get_snapshot"]

var CoreScript = null
var checks: Array = []
var core = null
var ok_count: int = 0
var out_path: String = ""


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out_path = arg.substr(6)
	_run_harness()


func _add(ident: String, ok: bool, detail: String = "") -> void:
	checks.append({"id": ident, "ok": ok, "detail": str(detail).left(400)})
	if ok:
		ok_count += 1
	print("%s HARNESS %s%s" % ["PASS" if ok else "FAIL", ident, (" - " + str(detail).left(240)) if detail != "" else ""])


func _near(a: float, b: float, eps: float = 0.05) -> bool:
	return absf(a - b) <= eps


func _pilot_new(seed_value: int):
	return CoreScript.new(seed_value)


func _finish() -> void:
	var payload: Dictionary = {"harness": "brineglass-14977-verifier-harness/1", "ok": ok_count, "total": checks.size(), "checks": checks}
	if out_path != "":
		var f: FileAccess = FileAccess.open(out_path, FileAccess.WRITE)
		if f != null:
			f.store_string(JSON.stringify(payload, "  "))
	print("HARNESS_SUMMARY ok=%d total=%d" % [ok_count, checks.size()])
	quit(0)


func _run_harness() -> void:
	if not ResourceLoader.exists("res://scripts/brine_core.gd"):
		_add("api.core_file_loads", false, "res://scripts/brine_core.gd missing")
		_finish()
		return
	CoreScript = load("res://scripts/brine_core.gd")
	if CoreScript == null:
		_add("api.core_file_loads", false, "script parse/load failed")
		_finish()
		return
	_add("api.core_file_loads", true, "")
	core = CoreScript.new(14977)
	var missing: Array = []
	for m in REQUIRED_METHODS:
		if not core.has_method(m):
			missing.append(m)
	_add("api.public_methods", missing.is_empty(), "missing: " + ", ".join(missing))
	_add("api.data_loaded", bool(core.get("data_ok")), "data_ok=%s" % str(core.get("data_ok")))
	var started: bool = false
	if core.has_method("start_run"):
		started = bool(core.start_run(14977))
	var state_ok: bool = started and str(core.get("status")) == "playing" and _near(float(core.get("hp")), 100.0) and int(core.get("ammo")) == 8 and int(core.get("score")) == 0 and int(core.get("wave_index")) == 0 and _near(float(core.get("intermission")), 1.5) and core.get("spawn_queue").size() == 8
	_add("api.start_run_state", state_ok, "started=%s status=%s" % [str(started), str(core.get("status"))])
	if not started or missing.size() > 0:
		_add("api.reference_contract_probe", false, "candidate is incomplete: start_run unavailable/false or required API missing; gameplay probes intentionally not trusted")
		_finish()
		return

	_probe_api_and_data()
	_probe_movement()
	_probe_firing_reload()
	_probe_dash()
	_probe_shield()
	_probe_waves_ai()
	_probe_combo_pulse()
	_probe_pilot_and_failure()
	_finish()


func _fresh():
	var c = CoreScript.new(14977)
	c.start_run(14977)
	return c


func _step(c, ticks: int, inp: Dictionary = {}) -> void:
	for i in range(ticks):
		c.step(DT, inp)


func _has_active(c, kind: String) -> bool:
	for e in c.enemies:
		if not e["dead"] and str(e["kind"]) == kind and float(e["spawn_t"]) <= 0.0:
			return true
	return false


func _first_active(c, kind: String):
	for e in c.enemies:
		if not e["dead"] and str(e["kind"]) == kind and float(e["spawn_t"]) <= 0.0:
			return e
	return null


func _enemy_by_id(c, ident: int):
	for e in c.enemies:
		if int(e["id"]) == ident and not e["dead"]:
			return e
	return null


func _events_are_in(c, types: Array) -> bool:
	for ev in c.pop_events():
		if str(ev["type"]) in types:
			return true
	return false


func _probe_api_and_data() -> void:
	var c = _fresh()
	var r: Dictionary = c.get_result()
	var keys_ok: bool = true
	for k in ["outcome", "passed", "seed", "score", "waves_cleared", "wave_reached", "kills", "accuracy", "shots_fired", "shots_hit", "max_combo", "time", "damage_taken", "dashes_used", "pulses_used", "reloads_completed", "shield_blocks", "boss_phase_reached", "kills_by_kind", "hostile_shots_fired"]:
		if not r.has(k):
			keys_ok = false
	_add("api.result_contract_fields", keys_ok, "keys=%d" % r.size())
	var t: Dictionary = c.tuning
	var pp: Dictionary = t.get("player", {})
	var p_want: Dictionary = {
		"max_hp": 100.0, "move_speed": 235.0, "radius": 15.0, "fire_interval": 0.15,
		"shot_damage": 18.0, "shot_speed": 900.0, "shot_life": 1.15, "magazine": 8.0,
		"reload_time": 1.15, "dash_speed": 800.0, "dash_time": 0.16, "dash_invuln": 0.24,
		"dash_cooldown": 1.15, "shield_move_factor": 0.62, "shield_damage_factor": 0.25,
		"shield_ward_drain": 26.0, "shield_block_cost": 6.0, "ward_max": 100.0,
		"ward_regen": 18.0, "ward_regen_delay": 0.75, "shield_arc_dot": 0.10,
		"shield_reach": 48.0, "shield_half_angle": 1.12, "pulse_max": 100.0,
		"pulse_kill_gain": 14.0, "pulse_radius": 245.0, "pulse_damage": 48.0,
		"combo_window": 4.5, "hurt_invuln": 0.32, "wave_heal": 12.0
	}
	var probs: Array = []
	for k in p_want.keys():
		if not pp.has(k) or not _near(float(pp[k]), float(p_want[k]), 0.00001):
			probs.append("player." + str(k))
	var en: Dictionary = t.get("enemies", {})
	var e_want: Dictionary = {
		"drowner": {"hp": 34.0, "speed": 96.0, "radius": 16.0, "contact": 9.0, "score": 100.0, "spawn_time": 0.70},
		"tidecaller": {"hp": 30.0, "speed": 72.0, "radius": 15.0, "contact": 7.0, "score": 150.0, "spawn_time": 0.85, "fire_interval": 1.65, "shot_speed": 300.0, "shot_damage": 10.0, "bolt_radius": 5.0, "preferred_min": 210.0, "preferred_max": 345.0, "shoot_range": 560.0},
		"bombard": {"hp": 58.0, "speed": 52.0, "radius": 21.0, "contact": 11.0, "score": 220.0, "spawn_time": 1.0, "fire_interval": 2.35, "shot_speed": 230.0, "shot_damage": 11.0, "mortar_radius": 7.0, "fan_half_angle": 0.25, "shoot_range": 620.0, "preferred_min": 190.0, "preferred_max": 300.0},
		"undertow": {"hp": 1100.0, "speed": 42.0, "radius": 46.0, "contact": 18.0, "score": 2500.0, "spawn_time": 1.4, "phase2_threshold": 0.60, "phase2_speed_mult": 1.22, "phase1_ring": 12.0, "phase1_speed": 205.0, "phase1_interval": 2.25, "phase1_damage": 12.0, "phase2_ring": 16.0, "phase2_speed": 235.0, "phase2_interval": 1.72, "phase2_damage": 12.0, "boss_shot_radius": 7.0, "boss_shot_life": 5.0, "phase1_summon_interval": 8.5, "phase2_summon_interval": 6.0, "summon_radius": 78.0, "preferred_min": 220.0, "preferred_max": 330.0}
	}
	for kind in e_want.keys():
		if not en.has(kind):
			probs.append("enemies." + str(kind))
			continue
		for k in e_want[kind].keys():
			if not en[kind].has(k) or not _near(float(en[kind][k]), float(e_want[kind][k]), 0.00001):
				probs.append("enemies." + str(kind) + "." + str(k))
	var sc: Dictionary = t.get("scoring", {})
	if int(sc.get("combo_step", -1)) != 5 or int(sc.get("combo_max_tier", -1)) != 4 or int(sc.get("wave_clear_base", -1)) != 250:
		probs.append("scoring")
	var tm: Dictionary = t.get("timing", {})
	if not _near(float(tm.get("first_intermission", -1.0)), 1.5, 0.00001) or not _near(float(tm.get("wave_intermission", -1.0)), 2.2, 0.00001):
		probs.append("timing")
	_add("api.oracle_balance_table", probs.is_empty(), "independent tuning mismatches: " + ", ".join(probs.slice(0, 10)))
	var want_counts: Array = [{"drowner": 5, "tidecaller": 3}, {"drowner": 6, "bombard": 3, "tidecaller": 3}, {"drowner": 10, "bombard": 4, "tidecaller": 5}, {"drowner": 11, "bombard": 5, "tidecaller": 5}, {"undertow": 1}]
	var wave_ok: bool = c.wave_defs.size() == 5
	for i in range(mini(5, c.wave_defs.size())):
		var got: Dictionary = {}
		var last_at: float = -1.0
		for sp in c.wave_defs[i]["spawns"]:
			var k: String = str(sp["kind"])
			got[k] = int(got.get(k, 0)) + 1
			if float(sp["at"]) < last_at:
				wave_ok = false
			last_at = float(sp["at"])
		for k in want_counts[i].keys():
			if int(got.get(k, 0)) != int(want_counts[i][k]):
				wave_ok = false
		if got.size() != want_counts[i].size():
			wave_ok = false
		if bool(c.wave_defs[i].get("boss", false)) != (i == 4):
			wave_ok = false
	_add("api.oracle_wave_schedule", wave_ok, "5 waves, 60 regular spawns + 1 Matriarch, chronological")


func _probe_movement() -> void:
	var c = _fresh()
	_step(c, 30, {"move": Vector2(1, 0), "aim": Vector2(1, 0)})
	_add("move.cardinal_speed_235", _near(c.player_pos.x - 640.0, 117.5, 0.35) and _near(c.player_pos.y, 390.0, 0.1), "pos=%s" % str(c.player_pos))
	var x0: float = c.player_pos.x
	var y0: float = c.player_pos.y
	_step(c, 30, {"move": Vector2(1, -1), "aim": Vector2(1, 0)})
	var moved: float = Vector2(c.player_pos.x - x0, c.player_pos.y - y0).length()
	_add("move.diagonal_normalised", _near(moved, 117.5, 0.4) and c.player_pos.x > x0 and c.player_pos.y < y0, "moved=%.3f" % moved)
	c = _fresh()
	c.player_pos = Vector2(1210.0, 112.0)
	c.step(DT, {"move": Vector2(1, -1), "aim": Vector2.RIGHT})
	_add("move.arena_clamp_by_radius", _near(c.player_pos.x, 1201.0, 0.01) and _near(c.player_pos.y, 121.0, 0.01), str(c.player_pos))
	c.step(DT, {"aim": Vector2(3, 4)})
	_add("move.aim_normalised", _near(c.aim_dir.x, 0.6, 0.0001) and _near(c.aim_dir.y, 0.8, 0.0001), str(c.aim_dir))


func _probe_firing_reload() -> void:
	var c = _fresh()
	c.step(DT, {"aim": Vector2.RIGHT, "fire": true})
	_add("fire.first_shot_state", c.shots.size() == 1 and c.ammo == 7 and c.shots_fired == 1 and c.shots_hit == 0, "shots=%d ammo=%d fired=%d" % [c.shots.size(), c.ammo, c.shots_fired])
	var s: Dictionary = c.shots[0] if c.shots.size() > 0 else {}
	_add("fire.first_shot_fields", not s.is_empty() and _near(float(s["damage"]), 18.0) and (s["vel"] as Vector2).is_equal_approx(Vector2(900, 0)) and _near(float(s["life"]), 1.15 - DT, 0.002) and _near((s["prev"] as Vector2).x, 662.0, 0.01) and _near((s["pos"] as Vector2).x, 677.0, 0.01) and _near(c.fire_cd, 0.15, 0.01), str(s))
	c = _fresh()
	_step(c, 120, {"move": Vector2.ZERO, "aim": Vector2.RIGHT, "fire": true})
	_add("fire.magazine_empties_at_8", c.shots_fired == 8 and c.ammo == 0 and not c.reloading, "fired=%d ammo=%d" % [c.shots_fired, c.ammo])
	_step(c, 6, {"move": Vector2.ZERO, "aim": Vector2.RIGHT, "fire": true})
	_add("fire.empty_click_no_shot", c.shots_fired == 8 and c.ammo == 0 and c.reloads_completed == 0)
	_add("reload.gate_and_duration", c.try_reload() and c.reloading and _near(c.reload_left, 1.15, 0.001) and not c.try_reload(), "left=%.3f" % c.reload_left)
	_step(c, 60, {"move": Vector2.ZERO, "aim": Vector2.RIGHT, "fire": true})
	_add("reload.locks_fire_one_second", c.reloading and _near(c.reload_left, 0.15, 0.03) and c.shots_fired == 8 and c.ammo == 0, "left=%.3f fired=%d" % [c.reload_left, c.shots_fired])
	_step(c, 12, {"move": Vector2.ZERO, "aim": Vector2.RIGHT})
	_add("reload.completes_to_eight", not c.reloading and c.ammo == 8 and c.reloads_completed == 1, "ammo=%d done=%d" % [c.ammo, c.reloads_completed])
	var f = _fresh()
	_add("reload.full_magazine_refused", not f.try_reload() and not f.reloading)


func _probe_dash() -> void:
	var c = _fresh()
	_add("dash.start_cooldown_160ms", c.try_dash(Vector2(0, 1)) and _near(c.dash_left, 0.16, 0.001) and _near(c.dash_cd, 1.15, 0.001) and c.dashes_used == 1 and c.dash_dir.is_equal_approx(Vector2(0, 1)), "cd=%.3f left=%.3f" % [c.dash_cd, c.dash_left])
	_step(c, 9, {"move": Vector2(0, -1), "aim": Vector2.RIGHT, "fire": true})
	_add("dash.stored_direction_800_no_fire", _near(c.player_pos.y - 390.0, 120.0, 0.25) and _near(c.player_pos.x, 640.0, 0.1) and c.shots_fired == 0, str(c.player_pos))
	_add("dash.repeat_refused_in_cooldown", not c.try_dash(Vector2(0, 1)))
	var guard: int = 0
	while c.dash_cd > 0.0001 and guard < 90:
		c.step(DT, {"move": Vector2.ZERO})
		guard += 1
	_add("dash.cooldown_ready_again", guard >= 58 and guard <= 72 and c.try_dash(Vector2(0, 1)), "ticks=%d" % guard)

	var d = _fresh()
	d.try_dash(Vector2(0, 1))
	_step(d, 10, {"move": Vector2.ZERO})
	var anchor: Vector2 = d.player_pos
	var dash_inv: float = d.dash_invuln
	d.hostile_shots = [{"pos": anchor, "prev": anchor, "vel": Vector2.ZERO, "radius": 20.0, "life": 5.0, "damage": 9.0, "kind": "oracle_probe", "dead": false}]
	_step(d, 3, {"move": Vector2.ZERO, "aim": Vector2.RIGHT})
	_add("dash.i_frames_pass_without_deleting_bolt", _near(d.hp, 100.0, 0.001) and d.hostile_shots.size() == 1 and not bool(d.hostile_shots[0]["dead"]) and dash_inv > 0.04 and _near(d.player_pos.x, anchor.x, 0.01), "hp=%.2f inv=%.3f n=%d" % [d.hp, dash_inv, d.hostile_shots.size()])
	var guard2: int = 0
	while d.hp >= 100.0 and guard2 < 60:
		d.step(DT, {"move": Vector2.ZERO, "aim": Vector2.RIGHT})
		guard2 += 1
	_add("dash.bolt_hits_after_iframes_9dmg", _near(d.hp, 91.0, 0.001) and d.hostile_shots.is_empty() and guard2 >= 1 and guard2 <= 12, "guard=%d hp=%.2f" % [guard2, d.hp])


func _probe_shield() -> void:
	var c = _fresh()
	_step(c, 10, {"move": Vector2.ZERO, "aim": Vector2.RIGHT, "fire": true, "shield": true})
	_add("shield.raise_drain_suppresses_fire", c.shield_active and c.ward < 96.5 and c.ward > 95.0 and c.ammo == 8 and c.shots_fired == 0, "ward=%.2f ammo=%d" % [c.ward, c.ammo])
	_step(c, 1, {"move": Vector2.ZERO, "aim": Vector2.RIGHT, "shield": false})
	_add("shield.release_clears_flag", not c.shield_active)
	var sh = _fresh()
	var fp: Vector2 = sh.player_pos + Vector2(70.0, 0.0)
	sh.hostile_shots = [{"pos": fp, "prev": fp, "vel": Vector2(-300.0, 0.0), "radius": 5.0, "life": 4.0, "damage": 10.0, "kind": "oracle_front", "dead": false}]
	_step(sh, 12, {"move": Vector2.ZERO, "aim": Vector2.RIGHT, "shield": true})
	_add("shield.blocks_frontal_bolt_costs_6_ward", sh.shield_blocks == 1 and _near(sh.hp, 100.0, 0.001) and sh.hostile_shots.is_empty() and _near(sh.ward, 100.0 - 26.0 * 12.0 * DT - 6.0, 0.35), "blocks=%d hp=%.1f ward=%.2f" % [sh.shield_blocks, sh.hp, sh.ward])
	var rear = _fresh()
	var rp: Vector2 = rear.player_pos + Vector2(-70.0, 0.0)
	rear.hostile_shots = [{"pos": rp, "prev": rp, "vel": Vector2(300.0, 0.0), "radius": 5.0, "life": 4.0, "damage": 10.0, "kind": "oracle_rear", "dead": false}]
	_step(rear, 12, {"move": Vector2.ZERO, "aim": Vector2.RIGHT, "shield": true})
	_add("shield.rear_bolt_bypasses", rear.shield_blocks == 0 and _near(rear.hp, 90.0, 0.001) and rear.hostile_shots.is_empty(), "blocks=%d hp=%.2f" % [rear.shield_blocks, rear.hp])
	var br = _fresh()
	br.ward = 2.0
	br.ward_delay = 0.0
	_step(br, 10, {"move": Vector2.ZERO, "aim": Vector2.RIGHT, "shield": true})
	_add("shield.empty_ward_breaks_and_locks", not br.shield_active and br.shield_lock and br.ward <= 0.001, "active=%s lock=%s ward=%.3f" % [str(br.shield_active), str(br.shield_lock), br.ward])
	_step(br, 110, {"move": Vector2.ZERO, "aim": Vector2.RIGHT})
	_add("shield.regenerates_after_release_delay", not br.shield_lock and br.ward > 5.0, "ward=%.2f" % br.ward)
	var rg = _fresh()
	rg.ward = 50.0
	rg.ward_delay = 0.0
	_step(rg, 30, {"move": Vector2.ZERO, "aim": Vector2.RIGHT})
	_add("shield.ward_regen_rate_18ps", _near(rg.ward, 59.0, 0.08), "ward=%.3f" % rg.ward)


func _probe_waves_ai() -> void:
	var c = _fresh()
	var first_pos: Vector2 = c.spawn_queue[0]["pos"]
	_add("waves.queue_and_telegraph", _near(c.intermission, 1.5, 0.001) and _near(float(c.spawn_queue[0]["at"]), 0.0, 0.001) and c.spawn_queue.size() == 8 and first_pos.x > 64.0 and first_pos.x < 1216.0 and first_pos.y > 106.0 and first_pos.y < 668.0, str(first_pos))
	_step(c, 100, {"move": Vector2.ZERO, "aim": Vector2.RIGHT})
	var st: float = float(c.enemies[0]["spawn_t"]) if c.enemies.size() == 1 else -1.0
	_add("waves.spawn_guard_0_70_active_later", c.enemies.size() == 1 and str(c.enemies[0]["kind"]) == "drowner" and st > 0.45 and st < 0.70 and c.wave_elapsed > 0.0, "n=%d spawn_t=%.3f" % [c.enemies.size(), st])

	var chase = _fresh()
	var guard: int = 0
	while guard < 400 and not _has_active(chase, "drowner"):
		chase.step(DT, {"move": Vector2.ZERO, "aim": Vector2.RIGHT})
		guard += 1
	var tracked: Variant = _first_active(chase, "drowner")
	var d0: float = chase.player_pos.distance_to(tracked["pos"]) if tracked != null else -1.0
	_step(chase, 30, {"move": Vector2.ZERO, "aim": Vector2.RIGHT})
	var tracked2: Variant = _enemy_by_id(chase, int(tracked["id"])) if tracked != null else null
	var d1: float = chase.player_pos.distance_to(tracked2["pos"]) if tracked2 != null else 9999.0
	_add("ai.drowner_chases_warden", tracked != null and tracked2 != null and d0 - d1 > 30.0, "d0=%.1f d1=%.1f" % [d0, d1])

	var tide = _fresh()
	guard = 0
	while guard < 60 * 7 and tide.status == "playing" and not _has_active(tide, "tidecaller"):
		tide.step(DT, {"move": Vector2.ZERO, "aim": Vector2.RIGHT})
		guard += 1
	_add("ai.tidecaller_spawns_in_first_tide", guard < 60 * 7 and _has_active(tide, "tidecaller"), "ticks=%d" % guard)
	guard = 0
	while guard < 60 * 12 and tide.status == "playing" and tide.hostile_shots.is_empty():
		tide.step(DT, {"move": Vector2.ZERO, "aim": Vector2.RIGHT})
		guard += 1
	var bolt: Dictionary = tide.hostile_shots[0] if tide.hostile_shots.size() > 0 else {}
	_add("ai.tidecaller_bolt_300ps_10dmg", not bolt.is_empty() and str(bolt["kind"]) == "bolt" and _near((bolt["vel"] as Vector2).length(), 300.0, 0.05) and _near(float(bolt["damage"]), 10.0) and _near(float(bolt["radius"]), 5.0) and int(tide.hostile_shots_fired.get("bolt", 0)) >= 1, str(bolt))


func _probe_combo_pulse() -> void:
	var c = CoreScript.new(14977)
	var curve_ok: bool = true
	for pair in [[0, 1], [1, 1], [4, 1], [5, 2], [9, 2], [10, 3], [14, 3], [15, 4], [19, 4], [20, 5], [21, 5], [80, 5]]:
		if c.combo_tier(int(pair[0])) != int(pair[1]):
			curve_ok = false
	_add("combo.tiers_5_kills_each_cap_x5", curve_ok)
	c = _fresh()
	c.combo = 7
	c.combo_timer = 0.02
	c.max_combo = 7
	_step(c, 3, {"move": Vector2.ZERO, "aim": Vector2.RIGHT})
	_add("combo.expires_after_window", c.combo == 0 and _events_are_in(c, ["combo_drop"]), "combo=%d" % c.combo)

	var p = _fresh()
	p.pulse_charge = 47.0
	_add("pulse.below_100_refused", not p.try_pulse() and p.pulses_used == 0 and _near(p.pulse_charge, 47.0), "charge=%.1f" % p.pulse_charge)
	var ep: Vector2 = p.player_pos + Vector2(120.0, 0.0)
	p.enemies = [{"id": 7001, "kind": "drowner", "pos": ep, "hp": 30.0, "max_hp": 34.0, "radius": 16.0, "speed": 96.0, "contact": 9.0, "touch_cd": 0.0, "spawn_t": 0.0, "flash": 0.0, "dead": false, "phase": 1, "volley": 0, "orbit": 1.0, "shoot_cd": 0.0, "summon_cd": 0.0}]
	var np: Vector2 = p.player_pos + Vector2(0.0, 90.0)
	var fpos: Vector2 = p.player_pos + Vector2(-420.0, 0.0)
	p.hostile_shots = [
		{"pos": np, "prev": np, "vel": Vector2.ZERO, "radius": 5.0, "life": 3.0, "damage": 10.0, "kind": "oracle_near", "dead": false},
		{"pos": fpos, "prev": fpos, "vel": Vector2.ZERO, "radius": 5.0, "life": 3.0, "damage": 10.0, "kind": "oracle_far", "dead": false}
	]
	p.pulse_charge = 100.0
	var did: bool = p.try_pulse()
	_add("pulse.area_kill_scores_100_charge_gain_14", did and _near(p.pulse_charge, 14.0, 0.001) and p.kills == 1 and p.score == 100 and p.combo == 1 and p.max_combo == 1 and int(p.kills_by_kind.get("drowner", 0)) == 1 and p.enemies.is_empty(), "did=%s charge=%.1f kills=%d score=%d combo=%d enemies=%d" % [str(did), p.pulse_charge, p.kills, p.score, p.combo, p.enemies.size()])
	_add("pulse.clears_near_bullets_not_far", p.hostile_shots.size() == 1 and str(p.hostile_shots[0]["kind"]) == "oracle_far", "left=%d" % p.hostile_shots.size())
	_add("pulse.second_cast_refused_from_14_charge", not p.try_pulse() and p.pulses_used == 1)


# ---------------------------------------------------------------- independent inline pilot
func _pilot_active(c) -> int:
	var n: int = 0
	for e in c.enemies:
		if not e["dead"] and float(e["spawn_t"]) <= 0.0:
			n += 1
	return n


func _pilot_target(c):
	var best = null
	var bs: float = 1e18
	for e in c.enemies:
		if e["dead"] or float(e["spawn_t"]) > 0.0:
			continue
		var bias: float = 0.0
		var kind: String = str(e["kind"])
		if kind == "tidecaller":
			bias = 80.0
		elif kind == "bombard":
			bias = 35.0
		elif kind == "undertow":
			bias = -20.0
		var sc: float = c.player_pos.distance_to(e["pos"]) - bias
		if sc < bs:
			bs = sc
			best = e
	return best


func _pilot_move(c) -> Vector2:
	var bd: Vector2 = Vector2.RIGHT
	var bs: float = -1e18
	for k in range(16):
		var ang: float = TAU * float(k) / 16.0
		var dir: Vector2 = Vector2(cos(ang), sin(ang))
		var sc: float = _pilot_dir(c, dir)
		if sc > bs:
			bs = sc
			bd = dir
	return bd


func _pilot_dir(c, dir: Vector2) -> float:
	var pos: Vector2 = c.player_pos
	var spd: float = c.move_speed
	var sc: float = 0.0
	var far: Vector2 = pos + dir * spd * 0.48
	var wx: float = minf(far.x - ARENA_LEFT, ARENA_RIGHT - far.x)
	var wy: float = minf(far.y - ARENA_TOP, ARENA_BOTTOM - far.y)
	if wx < 68.0:
		sc -= (68.0 - wx) * 12.0
	if wy < 58.0:
		sc -= (58.0 - wy) * 12.0
	var hd: float = far.distance_to(HOME)
	sc -= maxf(0.0, hd - 150.0) * 0.045
	var th: Vector2 = HOME - pos
	if th.length() > 80.0:
		sc += dir.dot(Vector2(-th.y, th.x).normalized()) * 1.2
	for hs in c.hostile_shots:
		if hs["dead"]:
			continue
		for t in [0.06, 0.12, 0.20, 0.30, 0.42, 0.56]:
			var bp: Vector2 = pos + dir * spd * t
			var sp: Vector2 = (hs["pos"] as Vector2) + (hs["vel"] as Vector2) * t
			var d: float = bp.distance_to(sp)
			var safe: float = c.player_radius + float(hs["radius"]) + 25.0
			if d < safe:
				sc -= (safe - d + 2.0) * 55.0 * (1.28 - minf(t, 0.56))
			elif d < safe + 18.0:
				sc -= (safe + 18.0 - d) * 1.4
	for e in c.enemies:
		if e["dead"] or float(e["spawn_t"]) > 0.0:
			continue
		var kind: String = str(e["kind"])
		var danger: float = 122.0
		if kind == "tidecaller":
			danger = 102.0
		elif kind == "bombard":
			danger = 142.0
		elif kind == "undertow":
			danger = 172.0
		var epos: Vector2 = e["pos"]
		var to_player: Vector2 = pos - epos
		var edir: Vector2 = to_player.normalized() if to_player.length() > 0.001 else Vector2.ZERO
		var espeed: float = float(e["speed"])
		for t in [0.10, 0.24, 0.40]:
			var bp2: Vector2 = pos + dir * spd * t
			var forecast: Vector2 = epos + edir * espeed * t * 0.7
			var d2: float = bp2.distance_to(forecast)
			var safe2: float = c.player_radius + float(e["radius"]) + danger * float(t) / 0.28
			if d2 < safe2:
				sc -= (safe2 - d2 + 2.0) * 2.8
		if kind == "drowner" and pos.distance_to(epos) < 90.0:
			sc -= 5.0
	return sc


func _pilot_action(c) -> Dictionary:
	var tdir: Vector2 = c.aim_dir
	var target = _pilot_target(c)
	if target != null:
		var td: Vector2 = (target["pos"] as Vector2) - c.player_pos
		if td.length() > 0.001:
			tdir = td.normalized()
	var move: Vector2 = _pilot_move(c)
	var fire: bool = target != null and c.player_pos.distance_to(target["pos"]) <= 720.0
	var reload: bool = false
	if not c.reloading:
		if c.ammo <= 0:
			reload = true
		elif c.ammo <= 3 and (target == null or c.player_pos.distance_to(target["pos"]) > 340.0):
			reload = true
	var pulse: bool = c.pulse_charge >= c.pulse_max and _pilot_active(c) >= 1
	var dash: bool = false
	var shield: bool = false
	var incoming_t: float = 999.0
	var incoming_dir: Vector2 = Vector2.ZERO
	for s in c.hostile_shots:
		if s["dead"]:
			continue
		var rel: Vector2 = (s["pos"] as Vector2) - c.player_pos
		for kk in range(1, 15):
			var tt: float = float(kk) * 0.02
			var fp: Vector2 = c.player_pos + move * c.move_speed * tt
			var bp: Vector2 = (s["pos"] as Vector2) + (s["vel"] as Vector2) * tt
			if fp.distance_to(bp) <= c.player_radius + float(s["radius"]) + 3.0 and tt < incoming_t:
				incoming_t = tt
				incoming_dir = rel.normalized() if rel.length() > 0.001 else -(s["vel"] as Vector2).normalized()
	if incoming_t < 0.27:
		if c.dash_cd <= 0.001 and c.dash_left <= 0.0:
			dash = true
		elif c.ward > 20.0 and not c.shield_lock:
			shield = true
			tdir = incoming_dir if incoming_dir.length() > 0.001 else tdir
	elif c.dash_cd > 0.20 and c.dash_left <= 0.0 and c.ward > 32.0 and not c.shield_lock and c.hp < 62.0:
		var nd: float = 9999.0
		var ndir: Vector2 = Vector2.ZERO
		for s in c.hostile_shots:
			if s["dead"]:
				continue
			var rel2: Vector2 = (s["pos"] as Vector2) - c.player_pos
			if rel2.length() < nd:
				nd = rel2.length()
				ndir = rel2.normalized() if rel2.length() > 0.001 else Vector2.ZERO
		if nd < 135.0:
			shield = true
			tdir = ndir
	if not dash and not shield and c.dash_cd <= 0.001 and c.dash_left <= 0.0 and c.hp > 30.0 and c.hostile_shots.size() >= 4 and _pilot_active(c) >= 2:
		dash = true
	return {"move": move, "aim": tdir, "fire": fire, "shield": shield, "dash": dash, "reload": reload, "pulse": pulse}


func _pilot_apply(c, a: Dictionary) -> void:
	if bool(a["reload"]):
		c.try_reload()
	if bool(a["dash"]):
		c.try_dash(a["move"])
	if bool(a["pulse"]):
		c.try_pulse()
	c.step(DT, {"move": a["move"], "aim": a["aim"], "fire": a["fire"], "shield": a["shield"]})


func _probe_pilot_and_failure() -> void:
	var c = _fresh()
	var events: Dictionary = {}
	var guard: int = 0
	while c.status == "playing" and guard < 60 * 260:
		_pilot_apply(c, _pilot_action(c))
		guard += 1
		for ev in c.pop_events():
			var key: String = str(ev["type"])
			if key == "boss_volley":
				key = "boss_volley_p%d" % int(ev.get("phase", 0))
			events[key] = int(events.get(key, 0)) + 1
	var r: Dictionary = c.get_result()
	_add("pilot.full_run_victory_five_tides", c.status == "victory" and bool(r.get("passed", false)) and int(r.get("waves_cleared", 0)) == 5 and int(r.get("kills", 0)) >= 61 and float(r.get("time", 0.0)) > 60.0 and float(r.get("time", 0.0)) < 180.0, "status=%s time=%.2f kills=%d guard=%d" % [str(c.status), float(r.get("time", 0.0)), int(r.get("kills", 0)), guard])
	var hsf: Dictionary = r.get("hostile_shots_fired", {})
	_add("pilot.exercises_three_shot_families_both_phases", int(r.get("boss_phase_reached", 0)) == 2 and int(hsf.get("bolt", 0)) > 0 and int(hsf.get("mortar", 0)) > 0 and int(hsf.get("boss", 0)) >= 100 and int(events.get("boss_volley_p1", 0)) >= 1 and int(events.get("boss_volley_p2", 0)) >= 1 and int(events.get("boss_phase", 0)) == 1, "hsf=%s volleys=%d/%d phase_events=%d" % [str(hsf), int(events.get("boss_volley_p1", 0)), int(events.get("boss_volley_p2", 0)), int(events.get("boss_phase", 0))])
	_add("pilot.uses_reload_sunburst_dash_aegis", int(r.get("reloads_completed", 0)) >= 20 and int(r.get("pulses_used", 0)) >= 1 and int(r.get("dashes_used", 0)) >= 1 and int(r.get("shield_blocks", 0)) >= 1 and int(r.get("shots_fired", 0)) > int(r.get("shots_hit", 0)) and int(events.get("block", 0)) == int(r.get("shield_blocks", 0)), "reload=%d pulse=%d dash=%d blocks=%d shots=%d/%d" % [int(r.get("reloads_completed", 0)), int(r.get("pulses_used", 0)), int(r.get("dashes_used", 0)), int(r.get("shield_blocks", 0)), int(r.get("shots_hit", 0)), int(r.get("shots_fired", 0))])
	var shots_fired: int = int(r.get("shots_fired", 0))
	var acc_ok: bool = shots_fired > 0 and _near(float(r.get("accuracy", -1.0)), float(r.get("shots_hit", 0)) / float(shots_fired), 0.000001) and float(r.get("accuracy", 0.0)) > 0.45 and float(r.get("accuracy", 0.0)) <= 1.0
	_add("pilot.accuracy_and_combo_coherent", acc_ok and int(r.get("max_combo", 0)) >= 20 and int(r.get("max_combo", 0)) <= int(r.get("kills", 0)), "accuracy=%.4f combo=%d kills=%d" % [float(r.get("accuracy", 0.0)), int(r.get("max_combo", 0)), int(r.get("kills", 0))])
	_add("pilot.wave_clear_events_reload_done_and_victory", int(events.get("wave_clear", 0)) == 4 and int(events.get("victory", 0)) == 1 and int(events.get("defeat", 0)) == 0 and int(events.get("reload_done", 0)) == int(r.get("reloads_completed", -1)), "wave_clear=%d victory=%d reload_done=%d" % [int(events.get("wave_clear", 0)), int(events.get("victory", 0)), int(events.get("reload_done", 0))])
	print("ORACLE_PILOT_RESULT " + JSON.stringify({"passed": bool(r.get("passed", false)), "time": float(r.get("time", 0.0)), "hp": c.hp, "score": int(r.get("score", 0)), "kills": int(r.get("kills", 0)), "accuracy": float(r.get("accuracy", 0.0)), "max_combo": int(r.get("max_combo", 0)), "reloads": int(r.get("reloads_completed", 0)), "pulses": int(r.get("pulses_used", 0)), "dashes": int(r.get("dashes_used", 0)), "blocks": int(r.get("shield_blocks", 0)), "damage_taken": float(r.get("damage_taken", 0.0))}))
	var retried: bool = c.start_run(14977)
	_add("pilot.retry_after_victory_resets_every_run_stat", retried and c.status == "playing" and _near(c.hp, 100.0) and c.ammo == 8 and c.score == 0 and c.kills == 0 and c.max_combo == 0 and c.wave_index == 0 and c.enemies.is_empty() and c.boss_phase_reached == 0 and c.dashes_used == 0 and c.pulses_used == 0 and c.shots_fired == 0, "status=%s hp=%.1f score=%d" % [str(c.status), c.hp, c.score])

	var idle = _fresh()
	guard = 0
	while idle.status == "playing" and guard < 60 * 80:
		idle.step(DT, {"move": Vector2.ZERO, "aim": Vector2.RIGHT, "fire": false, "shield": false})
		guard += 1
	var ir: Dictionary = idle.get_result()
	_add("idle.no_input_run_is_defeated", idle.status == "defeat" and not bool(ir.get("passed", true)) and _near(idle.hp, 0.0, 0.001) and float(ir.get("time", 0.0)) > 5.0 and float(ir.get("time", 0.0)) < 40.0, "status=%s hp=%.1f t=%.2f" % [str(idle.status), idle.hp, float(ir.get("time", 0.0))])
	_add("idle.defeat_has_zero_kills_shots_and_full_damage", int(ir.get("kills", -1)) == 0 and int(ir.get("shots_fired", -1)) == 0 and _near(float(ir.get("accuracy", -1.0)), 0.0) and float(ir.get("damage_taken", 0.0)) >= 100.0 and int(ir.get("waves_cleared", -1)) == 0 and int(ir.get("pulses_used", -1)) == 0, str(ir))
	var retry2: bool = idle.start_run(14977)
	_add("idle.retry_after_defeat_is_clean_playing", retry2 and idle.status == "playing" and _near(idle.hp, 100.0) and idle.ammo == 8 and idle.kills == 0 and idle.score == 0 and _near(idle.damage_taken, 0.0) and idle.wave_index == 0 and idle.spawn_queue.size() == 8 and idle.enemies.is_empty(), "status=%s hp=%.1f score=%d" % [str(idle.status), idle.hp, idle.score])
