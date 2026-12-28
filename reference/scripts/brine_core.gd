extends RefCounted
## BRINEGLASS: The Lanternbreach -- deterministic gameplay model (order 14977).
##
## This file is the reference implementation of the public contract in PROBLEM.md.
## It deliberately has no Node, rendering or audio dependency: every rule can be
## driven at a fixed 60 Hz step from a headless Godot process.
##
## Public entry points: start_run(), reset(), step(dt, input), try_reload(),
## try_dash(dir), try_pulse(), combo_tier(count), pop_events(), get_result(),
## get_snapshot().  Public state is documented in PROBLEM.md section 6.

const ARENA: Rect2 = Rect2(64.0, 106.0, 1152.0, 562.0)
const TUNING_PATH: String = "res://data/tuning.json"
const WAVES_PATH: String = "res://data/waves.json"
const PLAYER_START: Vector2 = Vector2(640.0, 390.0)

var tuning: Dictionary = {}
var wave_defs: Array = []
var data_ok: bool = false

# --- run state (read-only for consumers except the documented controls) ---
var seed_value: int = 14977
var status: String = "ready"          # ready | playing | victory | defeat
var time: float = 0.0
var wave_index: int = -1
var wave_elapsed: float = 0.0
var intermission: float = 0.0
var spawn_queue: Array = []
var enemies: Array = []
var shots: Array = []
var hostile_shots: Array = []

# --- player state ---
var player_pos: Vector2 = PLAYER_START
var aim_dir: Vector2 = Vector2.RIGHT
var max_hp: float = 100.0
var hp: float = 100.0
var move_speed: float = 235.0
var player_radius: float = 15.0
var ammo: int = 8
var magazine_size: int = 8
var reloading: bool = false
var reload_left: float = 0.0
var reload_time: float = 1.15
var fire_cd: float = 0.0
var shot_damage: float = 18.0
var shot_speed: float = 900.0
var shot_life: float = 1.15
var dash_speed: float = 800.0
var dash_time: float = 0.16
var dash_cd: float = 0.0
var dash_cooldown: float = 1.15
var dash_left: float = 0.0
var dash_invuln: float = 0.0
var dash_dir: Vector2 = Vector2.RIGHT
var hurt_invuln: float = 0.0
var hurt_flash: float = 0.0
var shield_active: bool = false
var shield_lock: bool = false
var ward: float = 100.0
var max_ward: float = 100.0
var ward_delay: float = 0.0
var pulse_charge: float = 0.0
var pulse_max: float = 100.0
var pulse_flash: float = 0.0
var combo: int = 0
var combo_timer: float = 0.0
var max_combo: int = 0

# --- telemetry (settlement + independent verification) ---
var score: int = 0
var kills: int = 0
var waves_cleared: int = 0
var shots_fired: int = 0
var shots_hit: int = 0
var dashes_used: int = 0
var reloads_completed: int = 0
var pulses_used: int = 0
var shield_blocks: int = 0
var damage_taken: float = 0.0
var boss_phase_reached: int = 0
var kills_by_kind: Dictionary = {}
var hostile_shots_fired: Dictionary = {}
var event_queue: Array = []
var rng: RandomNumberGenerator = RandomNumberGenerator.new()
var next_enemy_id: int = 1


func _init(p_seed: int = 14977) -> void:
	seed_value = p_seed
	_load_data()
	reset(p_seed)


func _load_data() -> void:
	data_ok = false
	var tf := FileAccess.open(TUNING_PATH, FileAccess.READ)
	var wf := FileAccess.open(WAVES_PATH, FileAccess.READ)
	if tf == null or wf == null:
		return
	var t = JSON.parse_string(tf.get_as_text())
	var w = JSON.parse_string(wf.get_as_text())
	if typeof(t) != TYPE_DICTIONARY or typeof(w) != TYPE_DICTIONARY:
		return
	if not t.has("player") or not t.has("enemies") or not w.has("waves"):
		return
	tuning = t
	wave_defs = w["waves"]
	data_ok = wave_defs.size() >= 1 and tuning["enemies"].has("undertow")
	var pp: Dictionary = tuning["player"]
	max_hp = float(pp["max_hp"])
	move_speed = float(pp["move_speed"])
	player_radius = float(pp["radius"])
	magazine_size = int(pp["magazine"])
	reload_time = float(pp["reload_time"])
	shot_damage = float(pp["shot_damage"])
	shot_speed = float(pp["shot_speed"])
	shot_life = float(pp["shot_life"])
	dash_speed = float(pp["dash_speed"])
	dash_time = float(pp["dash_time"])
	dash_cooldown = float(pp["dash_cooldown"])
	max_ward = float(pp["ward_max"])
	pulse_max = float(pp["pulse_max"])


func reset(p_seed: int = -1) -> void:
	if p_seed >= 0:
		seed_value = p_seed
	rng.seed = seed_value
	status = "ready"
	time = 0.0
	wave_index = -1
	wave_elapsed = 0.0
	intermission = 0.0
	spawn_queue = []
	enemies = []
	shots = []
	hostile_shots = []
	event_queue = []
	player_pos = PLAYER_START
	aim_dir = Vector2.RIGHT
	hp = max_hp
	ammo = magazine_size
	reloading = false
	reload_left = 0.0
	fire_cd = 0.0
	dash_cd = 0.0
	dash_left = 0.0
	dash_invuln = 0.0
	dash_dir = Vector2.RIGHT
	hurt_invuln = 0.0
	hurt_flash = 0.0
	shield_active = false
	shield_lock = false
	ward = max_ward
	ward_delay = 0.0
	pulse_charge = 0.0
	pulse_flash = 0.0
	combo = 0
	combo_timer = 0.0
	max_combo = 0
	score = 0
	kills = 0
	waves_cleared = 0
	shots_fired = 0
	shots_hit = 0
	dashes_used = 0
	reloads_completed = 0
	pulses_used = 0
	shield_blocks = 0
	damage_taken = 0.0
	boss_phase_reached = 0
	kills_by_kind = {"drowner": 0, "tidecaller": 0, "bombard": 0, "undertow": 0}
	hostile_shots_fired = {"bolt": 0, "mortar": 0, "boss": 0}
	next_enemy_id = 1


func start_run(p_seed: int = -1) -> bool:
	if not data_ok:
		return false
	reset(p_seed)
	status = "playing"
	_begin_wave(0)
	return true


func _emit(kind: String, data: Dictionary = {}) -> void:
	var ev: Dictionary = data.duplicate(true)
	ev["type"] = kind
	event_queue.append(ev)


func pop_events() -> Array:
	var out: Array = event_queue
	event_queue = []
	return out


func combo_tier(combo_count: int) -> int:
	if tuning.is_empty():
		return 1
	var sc: Dictionary = tuning["scoring"]
	var step: int = maxi(1, int(sc["combo_step"]))
	var cap: int = maxi(0, int(sc["combo_max_tier"]))
	return 1 + mini(int(floor(float(maxi(0, combo_count)) / float(step))), cap)


func _pp() -> Dictionary:
	return tuning["player"]


func _enemy_spec(kind: String) -> Dictionary:
	return tuning["enemies"][kind]


# ------------------------------------------------------------------ public controls
func try_reload() -> bool:
	if status != "playing" or reloading or ammo >= magazine_size:
		return false
	reloading = true
	reload_left = reload_time
	_emit("reload_start", {"duration": reload_time})
	return true


func try_dash(dir: Vector2 = Vector2.ZERO) -> bool:
	if status != "playing" or dash_cd > 0.0 or dash_left > 0.0:
		return false
	var chosen: Vector2 = dir
	if chosen.length() < 0.01:
		chosen = aim_dir
	if chosen.length() < 0.01:
		chosen = Vector2.RIGHT
	dash_dir = chosen.normalized()
	dash_left = dash_time
	dash_invuln = float(_pp()["dash_invuln"])
	dash_cd = dash_cooldown
	dashes_used += 1
	shield_active = false
	_emit("dash", {"pos": player_pos, "dir": dash_dir})
	return true


func try_pulse() -> bool:
	if status != "playing" or pulse_charge < pulse_max:
		return false
	var pp: Dictionary = _pp()
	var radius: float = float(pp["pulse_radius"])
	var power: float = float(pp["pulse_damage"])
	pulse_charge = 0.0
	pulse_flash = 0.38
	pulses_used += 1
	_emit("pulse", {"pos": player_pos, "radius": radius})
	for i in range(hostile_shots.size()):
		var hs: Dictionary = hostile_shots[i]
		if not hs["dead"] and (hs["pos"] as Vector2).distance_to(player_pos) <= radius:
			hs["dead"] = true
	for i in range(enemies.size()):
		var e: Dictionary = enemies[i]
		if e["dead"] or float(e["spawn_t"]) > 0.0:
			continue
		if (e["pos"] as Vector2).distance_to(player_pos) <= radius + float(e["radius"]):
			_damage_enemy(e, power, "pulse")
			if status != "playing":
				break
	_compact_all()
	return true


# ------------------------------------------------------------------ simulation
func step(dt: float = 1.0 / 60.0, inp: Dictionary = {}) -> void:
	if status != "playing" or not data_ok:
		return
	if dt <= 0.0:
		return
	dt = minf(dt, 0.05)
	var pp: Dictionary = _pp()
	time += dt
	fire_cd = maxf(0.0, fire_cd - dt)
	dash_cd = maxf(0.0, dash_cd - dt)
	dash_invuln = maxf(0.0, dash_invuln - dt)
	hurt_invuln = maxf(0.0, hurt_invuln - dt)
	hurt_flash = maxf(0.0, hurt_flash - dt)
	pulse_flash = maxf(0.0, pulse_flash - dt)
	if combo_timer > 0.0:
		combo_timer = maxf(0.0, combo_timer - dt)
		if combo_timer <= 0.0 and combo > 0:
			combo = 0
			_emit("combo_drop", {"reason": "timeout"})

	if reloading:
		reload_left = maxf(0.0, reload_left - dt)
		if reload_left <= 0.0:
			reloading = false
			ammo = magazine_size
			reloads_completed += 1
			_emit("reload_done", {"pos": player_pos})

	var aim_in = inp.get("aim", Vector2.ZERO)
	if typeof(aim_in) == TYPE_VECTOR2 and (aim_in as Vector2).length() > 0.001:
		aim_dir = (aim_in as Vector2).normalized()

	# Aegis: hold to project a frontal ward. It suppresses firing and slows movement.
	var want_shield: bool = bool(inp.get("shield", false))
	if not want_shield:
		shield_lock = false
	if want_shield and not shield_lock and dash_left <= 0.0 and ward > 0.0:
		if not shield_active:
			_emit("shield_up", {"pos": player_pos})
		shield_active = true
		ward = maxf(0.0, ward - float(pp["shield_ward_drain"]) * dt)
		ward_delay = float(pp["ward_regen_delay"])
		if ward <= 0.0:
			shield_active = false
			shield_lock = true
			_emit("shield_break", {"pos": player_pos})
	else:
		if shield_active:
			_emit("shield_down", {"pos": player_pos})
		shield_active = false
	if not shield_active:
		if ward_delay > 0.0:
			ward_delay = maxf(0.0, ward_delay - dt)
		elif ward < max_ward:
			ward = minf(max_ward, ward + float(pp["ward_regen"]) * dt)

	var move_in = inp.get("move", Vector2.ZERO)
	var move_vec: Vector2 = Vector2.ZERO
	if typeof(move_in) == TYPE_VECTOR2:
		move_vec = move_in
		if move_vec.length() > 1.0:
			move_vec = move_vec.normalized()
	if dash_left > 0.0:
		# A dash uses its stored direction, not the current stick direction.
		player_pos += dash_dir * dash_speed * dt
		dash_left = maxf(0.0, dash_left - dt)
	else:
		var factor: float = float(pp["shield_move_factor"]) if shield_active else 1.0
		player_pos += move_vec * move_speed * factor * dt
	_clamp_player()

	if bool(inp.get("fire", false)) and fire_cd <= 0.0 and ammo > 0 and not reloading and dash_left <= 0.0 and not shield_active:
		_fire_player_shot()

	# Intermission / ordered spawn queue for the current wave.
	if intermission > 0.0:
		intermission = maxf(0.0, intermission - dt)
		if intermission <= 0.0:
			_emit("wave_start", {"index": wave_index, "name": str(wave_defs[wave_index]["name"])})
	if intermission <= 0.0 and wave_index >= 0:
		wave_elapsed += dt
		while not spawn_queue.is_empty() and float(spawn_queue[0]["at"]) <= wave_elapsed:
			var sp: Dictionary = spawn_queue.pop_front()
			_spawn_enemy(str(sp["kind"]), sp["pos"])
	if status != "playing":
		return

	_update_enemies(dt)
	if status != "playing":
		return
	_update_player_shots(dt)
	if status != "playing":
		return
	_update_hostile_shots(dt)
	if status != "playing":
		return
	_compact_all()
	_check_wave_clear()


func _clamp_player() -> void:
	player_pos.x = clampf(player_pos.x, ARENA.position.x + player_radius, ARENA.end.x - player_radius)
	player_pos.y = clampf(player_pos.y, ARENA.position.y + player_radius, ARENA.end.y - player_radius)


func _clamp_for_radius(pos: Vector2, radius: float) -> Vector2:
	return Vector2(
		clampf(pos.x, ARENA.position.x + radius + 4.0, ARENA.end.x - radius - 4.0),
		clampf(pos.y, ARENA.position.y + radius + 4.0, ARENA.end.y - radius - 4.0)
	)


func _move_enemy(e: Dictionary, direction: Vector2, speed_mult: float, dt: float) -> void:
	if direction.length() < 0.001:
		return
	var pos: Vector2 = e["pos"] + direction.normalized() * float(e["speed"]) * speed_mult * dt
	e["pos"] = _clamp_for_radius(pos, float(e["radius"]))


func _fire_player_shot() -> void:
	var start: Vector2 = player_pos + aim_dir * (player_radius + 7.0)
	shots.append({
		"pos": start, "prev": start, "vel": aim_dir * shot_speed,
		"life": shot_life, "damage": shot_damage, "dead": false
	})
	ammo -= 1
	fire_cd = float(_pp()["fire_interval"])
	shots_fired += 1
	_emit("shot", {"pos": player_pos, "dir": aim_dir})


func _begin_wave(index: int) -> void:
	wave_index = index
	wave_elapsed = 0.0
	spawn_queue = []
	var timing: Dictionary = tuning["timing"]
	intermission = float(timing["first_intermission"]) if index == 0 else float(timing["wave_intermission"])
	var def: Dictionary = wave_defs[index]
	var order: int = 0
	for row in def["spawns"]:
		var pos: Vector2
		if row.has("anchor"):
			var a = row["anchor"]
			pos = Vector2(float(a[0]), float(a[1]))
		else:
			pos = _pick_spawn_pos()
		spawn_queue.append({"at": float(row["at"]), "kind": str(row["kind"]), "pos": pos, "order": order})
		order += 1
	spawn_queue.sort_custom(Callable(self, "_spawn_before"))
	_emit("wave_queued", {"index": index, "name": str(def["name"])})


func _spawn_before(a: Dictionary, b: Dictionary) -> bool:
	var ta: float = float(a["at"])
	var tb: float = float(b["at"])
	if ta == tb:
		return int(a["order"]) < int(b["order"])
	return ta < tb


func _pick_spawn_pos() -> Vector2:
	# Spawn on the rim of the lantern court, never within 240 px of the warden.
	var margin_x: float = 46.0
	var margin_y: float = 40.0
	var lo_x: float = ARENA.position.x + margin_x
	var hi_x: float = ARENA.end.x - margin_x
	var lo_y: float = ARENA.position.y + margin_y
	var hi_y: float = ARENA.end.y - margin_y
	var chosen := Vector2(lo_x, lo_y)
	for attempt in range(18):
		var side: int = rng.randi_range(0, 3)
		var t: float = rng.randf_range(0.07, 0.93)
		if side == 0:
			chosen = Vector2(lerpf(lo_x, hi_x, t), lo_y)
		elif side == 1:
			chosen = Vector2(hi_x, lerpf(lo_y, hi_y, t))
		elif side == 2:
			chosen = Vector2(lerpf(hi_x, lo_x, t), hi_y)
		else:
			chosen = Vector2(lo_x, lerpf(hi_y, lo_y, t))
		if chosen.distance_to(player_pos) >= 240.0:
			return chosen
	# Fallback: the rim corner farthest from the player.
	var corners: Array = [Vector2(lo_x, lo_y), Vector2(hi_x, lo_y), Vector2(hi_x, hi_y), Vector2(lo_x, hi_y)]
	chosen = corners[0]
	for c in corners:
		if (c as Vector2).distance_to(player_pos) > chosen.distance_to(player_pos):
			chosen = c
	return chosen


func _spawn_enemy(kind: String, pos: Vector2) -> Dictionary:
	var sp: Dictionary = _enemy_spec(kind)
	var radius: float = float(sp["radius"])
	var e: Dictionary = {
		"id": next_enemy_id, "kind": kind, "pos": _clamp_for_radius(pos, radius),
		"hp": float(sp["hp"]), "max_hp": float(sp["hp"]), "radius": radius,
		"speed": float(sp["speed"]), "contact": float(sp["contact"]),
		"touch_cd": 0.0, "spawn_t": float(sp["spawn_time"]), "flash": 0.0,
		"dead": false, "phase": 1, "volley": 0,
		"orbit": 1.0 if rng.randf() < 0.5 else -1.0,
		"shoot_cd": 0.0, "summon_cd": 0.0
	}
	if kind == "tidecaller":
		e["shoot_cd"] = float(sp["fire_interval"]) * 0.65 + rng.randf_range(0.0, 0.35)
	elif kind == "bombard":
		e["shoot_cd"] = float(sp["fire_interval"]) * 0.55 + rng.randf_range(0.0, 0.35)
	elif kind == "undertow":
		e["shoot_cd"] = 1.25
		e["summon_cd"] = float(sp["phase1_summon_interval"]) * 0.82
		boss_phase_reached = maxi(boss_phase_reached, 1)
	next_enemy_id += 1
	enemies.append(e)
	_emit("spawn", {"kind": kind, "pos": e["pos"], "radius": radius})
	return e


func _spawn_hostile_shot(pos: Vector2, vel: Vector2, radius: float, dmg: float, family: String, life: float) -> void:
	hostile_shots.append({
		"pos": pos, "prev": pos, "vel": vel, "radius": radius, "damage": dmg,
		"kind": family, "life": life, "dead": false
	})
	hostile_shots_fired[family] = int(hostile_shots_fired.get(family, 0)) + 1


func _update_enemies(dt: float) -> void:
	var n_at_start: int = enemies.size()
	for i in range(n_at_start):
		if status != "playing":
			return
		var e: Dictionary = enemies[i]
		if e["dead"]:
			continue
		e["flash"] = maxf(0.0, float(e["flash"]) - dt)
		e["touch_cd"] = maxf(0.0, float(e["touch_cd"]) - dt)
		if float(e["spawn_t"]) > 0.0:
			e["spawn_t"] = maxf(0.0, float(e["spawn_t"]) - dt)
			if float(e["spawn_t"]) <= 0.0:
				_emit("enemy_ready", {"kind": e["kind"], "pos": e["pos"]})
			continue
		var kind: String = str(e["kind"])
		if kind == "drowner":
			_ai_drowner(e, dt)
		elif kind == "tidecaller":
			_ai_tidecaller(e, dt)
		elif kind == "bombard":
			_ai_bombard(e, dt)
		elif kind == "undertow":
			_ai_undertow(e, dt)
		if status != "playing":
			return
		if e["dead"]:
			continue
		# Contact damage, with one shared cooldown per creature.
		if float(e["touch_cd"]) <= 0.0 and dash_invuln <= 0.0:
			var sep: Vector2 = player_pos - (e["pos"] as Vector2)
			var reach: float = float(e["radius"]) + player_radius + 1.0
			if sep.length() <= reach:
				var away: Vector2 = sep.normalized() if sep.length() > 0.001 else Vector2.RIGHT
				var shielded_front: bool = shield_active and away.dot(aim_dir) >= float(_pp()["shield_arc_dot"])
				if shielded_front:
					var pp: Dictionary = _pp()
					var reduced: float = float(e["contact"]) * float(pp["shield_damage_factor"])
					ward = maxf(0.0, ward - float(pp["shield_contact_cost"]))
					ward_delay = float(pp["ward_regen_delay"])
					if ward <= 0.0:
						shield_active = false
						shield_lock = true
						_emit("shield_break", {"pos": player_pos})
					e["touch_cd"] = 0.8
					e["pos"] = _clamp_for_radius((e["pos"] as Vector2) - away * 22.0, float(e["radius"]))
					_emit("contact", {"kind": kind, "shielded": true, "pos": e["pos"]})
					_damage_player(reduced, e["pos"], "contact_shielded")
				else:
					e["touch_cd"] = 0.85
					e["pos"] = _clamp_for_radius((e["pos"] as Vector2) - away * 14.0, float(e["radius"]))
					_emit("contact", {"kind": kind, "shielded": false, "pos": e["pos"]})
					_damage_player(float(e["contact"]), e["pos"], "contact")
				if status != "playing":
					return


func _ai_drowner(e: Dictionary, dt: float) -> void:
	var sep: Vector2 = player_pos - (e["pos"] as Vector2)
	var dist: float = sep.length()
	var dir: Vector2 = sep / dist if dist > 0.001 else Vector2.RIGHT
	# Slight side-wobble makes the swarm read as living tide, not a straight conveyor.
	var tangent: Vector2 = Vector2(-dir.y, dir.x) * sin(time * 2.2 + float(e["id"]) * 1.7) * 0.22
	var push: Vector2 = Vector2.ZERO
	for other in enemies:
		if other["dead"] or other["id"] == e["id"] or float(other["spawn_t"]) > 0.0:
			continue
		var off: Vector2 = (e["pos"] as Vector2) - (other["pos"] as Vector2)
		var d: float = off.length()
		var want: float = (float(other["radius"]) + float(e["radius"])) * 0.9
		if d > 0.1 and d < want:
			push += off / d * (1.0 - d / want)
	var mv: Vector2 = dir + tangent + push * 0.65
	if mv.length() < 0.001:
		mv = dir
	_move_enemy(e, mv.normalized(), 1.0, dt)


func _ai_tidecaller(e: Dictionary, dt: float) -> void:
	var sp: Dictionary = _enemy_spec("tidecaller")
	var sep: Vector2 = player_pos - (e["pos"] as Vector2)
	var dist: float = sep.length()
	var dir: Vector2 = sep / dist if dist > 0.001 else Vector2.RIGHT
	var mv: Vector2 = Vector2.ZERO
	if dist < float(sp["preferred_min"]):
		mv = -dir
	elif dist > float(sp["preferred_max"]):
		mv = dir
	else:
		mv = Vector2(-dir.y, dir.x) * float(e["orbit"])
	_move_enemy(e, mv, 1.0, dt)
	e["shoot_cd"] = float(e["shoot_cd"]) - dt
	if float(e["shoot_cd"]) <= 0.0 and dist <= float(sp["shoot_range"]):
		e["shoot_cd"] = float(sp["fire_interval"])
		var d2: Vector2 = player_pos - (e["pos"] as Vector2)
		var tdir: Vector2 = d2.normalized() if d2.length() > 0.001 else Vector2.RIGHT
		var start: Vector2 = (e["pos"] as Vector2) + tdir * (float(e["radius"]) + 4.0)
		_spawn_hostile_shot(start, tdir * float(sp["shot_speed"]), float(sp["bolt_radius"]), float(sp["shot_damage"]), "bolt", 4.4)


func _ai_bombard(e: Dictionary, dt: float) -> void:
	var sp: Dictionary = _enemy_spec("bombard")
	var sep: Vector2 = player_pos - (e["pos"] as Vector2)
	var dist: float = sep.length()
	var dir: Vector2 = sep / dist if dist > 0.001 else Vector2.RIGHT
	var mv: Vector2 = Vector2.ZERO
	if dist < float(sp["preferred_min"]):
		mv = -dir
	elif dist > float(sp["preferred_max"]):
		mv = dir
	else:
		mv = Vector2(-dir.y, dir.x) * float(e["orbit"]) * 0.55
	_move_enemy(e, mv, 1.0, dt)
	e["shoot_cd"] = float(e["shoot_cd"]) - dt
	if float(e["shoot_cd"]) <= 0.0 and dist <= float(sp["shoot_range"]):
		e["shoot_cd"] = float(sp["fire_interval"])
		var d2: Vector2 = player_pos - (e["pos"] as Vector2)
		var base_angle: float = d2.angle() if d2.length() > 0.001 else 0.0
		for k in range(-1, 2):
			var ang: float = base_angle + float(k) * float(sp["fan_half_angle"])
			var vdir := Vector2(cos(ang), sin(ang))
			_spawn_hostile_shot((e["pos"] as Vector2) + vdir * (float(e["radius"]) + 4.0), vdir * float(sp["shot_speed"]), float(sp["mortar_radius"]), float(sp["shot_damage"]), "mortar", 5.0)
		_emit("bombard_volley", {"pos": e["pos"]})


func _ai_undertow(e: Dictionary, dt: float) -> void:
	var sp: Dictionary = _enemy_spec("undertow")
	var sep: Vector2 = player_pos - (e["pos"] as Vector2)
	var dist: float = sep.length()
	var dir: Vector2 = sep / dist if dist > 0.001 else Vector2.RIGHT
	if int(e["phase"]) == 1 and float(e["hp"]) <= float(e["max_hp"]) * float(sp["phase2_threshold"]):
		e["phase"] = 2
		boss_phase_reached = 2
		e["shoot_cd"] = minf(float(e["shoot_cd"]), 0.55)
		e["summon_cd"] = minf(float(e["summon_cd"]), 1.45)
		_emit("boss_phase", {"phase": 2, "pos": e["pos"]})
	var phase: int = int(e["phase"])
	var mv: Vector2 = Vector2.ZERO
	if dist < float(sp["preferred_min"]):
		mv = -dir
	elif dist > float(sp["preferred_max"]):
		mv = dir
	else:
		mv = Vector2(-dir.y, dir.x) * float(e["orbit"])
	_move_enemy(e, mv, float(sp["phase2_speed_mult"]) if phase == 2 else 1.0, dt)

	e["shoot_cd"] = float(e["shoot_cd"]) - dt
	if float(e["shoot_cd"]) <= 0.0:
		e["volley"] = int(e["volley"]) + 1
		var ring_count: int = int(sp["phase2_ring"]) if phase == 2 else int(sp["phase1_ring"])
		var ring_speed: float = float(sp["phase2_speed"]) if phase == 2 else float(sp["phase1_speed"])
		var ring_damage: float = float(sp["phase2_damage"]) if phase == 2 else float(sp["phase1_damage"])
		var rot: float = float(e["volley"]) * (0.27 if phase == 2 else 0.19) + float(e["id"]) * 0.31
		for k in range(ring_count):
			var ang: float = rot + TAU * float(k) / float(ring_count)
			var vdir := Vector2(cos(ang), sin(ang))
			_spawn_hostile_shot((e["pos"] as Vector2) + vdir * float(e["radius"]), vdir * ring_speed, float(sp["boss_shot_radius"]), ring_damage, "boss", float(sp["boss_shot_life"]))
		e["shoot_cd"] = float(sp["phase2_interval"]) if phase == 2 else float(sp["phase1_interval"])
		_emit("boss_volley", {"phase": phase, "ring": ring_count, "pos": e["pos"]})

	e["summon_cd"] = float(e["summon_cd"]) - dt
	if float(e["summon_cd"]) <= 0.0:
		var summon_r: float = float(sp["summon_radius"])
		var base_pos: Vector2 = e["pos"]
		var offsets: Array = [Vector2(-summon_r, -summon_r * 0.55), Vector2(summon_r, summon_r * 0.45)]
		for off in offsets:
			_spawn_enemy("drowner", _clamp_for_radius(base_pos + (off as Vector2), 16.0))
		if phase == 2:
			_spawn_enemy("tidecaller", _clamp_for_radius(base_pos + Vector2(0.0, -summon_r * 1.1), 15.0))
			e["summon_cd"] = float(sp["phase2_summon_interval"])
			_emit("boss_summon", {"phase": phase, "count": 3, "pos": e["pos"]})
		else:
			e["summon_cd"] = float(sp["phase1_summon_interval"])
			_emit("boss_summon", {"phase": phase, "count": 2, "pos": e["pos"]})


func _segment_point_dist(a: Vector2, b: Vector2, p: Vector2) -> float:
	var ab: Vector2 = b - a
	var l2: float = ab.length_squared()
	if l2 <= 0.000001:
		return p.distance_to(a)
	var t: float = clampf((p - a).dot(ab) / l2, 0.0, 1.0)
	return p.distance_to(a + ab * t)


func _update_player_shots(dt: float) -> void:
	for i in range(shots.size()):
		var s: Dictionary = shots[i]
		if s["dead"]:
			continue
		s["prev"] = s["pos"]
		s["pos"] = (s["pos"] as Vector2) + (s["vel"] as Vector2) * dt
		s["life"] = float(s["life"]) - dt
		if float(s["life"]) <= 0.0 or not ARENA.grow(18.0).has_point(s["pos"]):
			s["dead"] = true
			continue
		for j in range(enemies.size()):
			var e: Dictionary = enemies[j]
			if e["dead"] or float(e["spawn_t"]) > 0.0:
				continue
			if _segment_point_dist(s["prev"], s["pos"], e["pos"]) <= float(e["radius"]) + 4.0:
				s["dead"] = true
				shots_hit += 1
				_damage_enemy(e, float(s["damage"]), "shot")
				_emit("hit", {"pos": s["pos"], "killed": bool(e["dead"]), "kind": e["kind"]})
				if status != "playing":
					return
				break


func _update_hostile_shots(dt: float) -> void:
	var pp: Dictionary = _pp()
	for i in range(hostile_shots.size()):
		var s: Dictionary = hostile_shots[i]
		if s["dead"]:
			continue
		s["prev"] = s["pos"]
		s["pos"] = (s["pos"] as Vector2) + (s["vel"] as Vector2) * dt
		s["life"] = float(s["life"]) - dt
		if float(s["life"]) <= 0.0 or not ARENA.grow(36.0).has_point(s["pos"]):
			s["dead"] = true
			continue
		var off: Vector2 = (s["pos"] as Vector2) - player_pos
		var dist: float = off.length()
		# Aegis only catches bolts that arrive in the forward arc and within reach.
		if shield_active and dist <= float(pp["shield_reach"]) and dist > 0.001 and off.normalized().dot(aim_dir) >= float(pp["shield_arc_dot"]):
			s["dead"] = true
			shield_blocks += 1
			ward = maxf(0.0, ward - float(pp["shield_block_cost"]))
			ward_delay = float(pp["ward_regen_delay"])
			_emit("block", {"pos": s["pos"], "kind": s["kind"]})
			if ward <= 0.0:
				shield_active = false
				shield_lock = true
				_emit("shield_break", {"pos": player_pos})
			continue
		if dist <= float(s["radius"]) + player_radius:
			if dash_invuln > 0.0:
				# The bolt keeps flying: dashing phases through it, never deletes it.
				continue
			s["dead"] = true
			_damage_player(float(s["damage"]), s["pos"], "shot")
			if status != "playing":
				return


func _damage_player(amount: float, source_pos: Vector2, source_kind: String) -> bool:
	if status != "playing" or hurt_invuln > 0.0 or dash_invuln > 0.0:
		return false
	hp = maxf(0.0, hp - amount)
	damage_taken += amount
	hurt_invuln = float(_pp()["hurt_invuln"])
	hurt_flash = 0.25
	if combo > 0:
		_emit("combo_drop", {"reason": "hurt"})
	combo = 0
	combo_timer = 0.0
	_emit("hurt", {"amount": amount, "hp": hp, "pos": source_pos, "source": source_kind})
	if hp <= 0.0:
		_finish("defeat")
	return true


func _damage_enemy(e: Dictionary, amount: float, source: String) -> void:
	if bool(e["dead"]):
		return
	e["hp"] = float(e["hp"]) - amount
	e["flash"] = 0.12
	if float(e["hp"]) <= 0.0:
		e["hp"] = 0.0
		e["dead"] = true
		_award_kill(e, source)


func _award_kill(e: Dictionary, source: String) -> void:
	var kind: String = str(e["kind"])
	kills += 1
	kills_by_kind[kind] = int(kills_by_kind.get(kind, 0)) + 1
	combo += 1
	if combo > max_combo:
		max_combo = combo
	combo_timer = float(_pp()["combo_window"])
	var tier: int = combo_tier(combo)
	var base: int = int(round(float(_enemy_spec(kind)["score"])))
	var points: int = base * tier
	score += points
	pulse_charge = minf(pulse_max, pulse_charge + float(_pp()["pulse_kill_gain"]))
	_emit("kill", {"pos": e["pos"], "kind": kind, "points": points, "tier": tier, "combo": combo, "source": source})
	if kind == "undertow":
		_finish("victory")


func _compact_all() -> void:
	var keep_e: Array = []
	for e in enemies:
		if not e["dead"]:
			keep_e.append(e)
	enemies = keep_e
	var keep_s: Array = []
	for s in shots:
		if not s["dead"]:
			keep_s.append(s)
	shots = keep_s
	var keep_h: Array = []
	for s in hostile_shots:
		if not s["dead"]:
			keep_h.append(s)
	hostile_shots = keep_h


func _boss_alive() -> bool:
	for e in enemies:
		if not e["dead"] and str(e["kind"]) == "undertow":
			return true
	return false


func _check_wave_clear() -> void:
	if status != "playing" or wave_index < 0 or not spawn_queue.is_empty():
		return
	var def: Dictionary = wave_defs[wave_index]
	if bool(def.get("boss", false)):
		# The Matriarch's death itself ends the run in _award_kill().
		return
	if not enemies.is_empty():
		return
	waves_cleared = maxi(waves_cleared, wave_index + 1)
	score += int(round(float(tuning["scoring"]["wave_clear_base"]))) * (wave_index + 1)
	var before: float = hp
	hp = minf(max_hp, hp + float(_pp()["wave_heal"]))
	_emit("wave_clear", {"index": wave_index, "heal": hp - before, "bonus": int(round(float(tuning["scoring"]["wave_clear_base"]))) * (wave_index + 1)})
	if wave_index + 1 < wave_defs.size():
		_begin_wave(wave_index + 1)


func _finish(outcome: String) -> void:
	if status != "playing":
		return
	status = outcome
	shield_active = false
	if outcome == "victory":
		waves_cleared = wave_defs.size()
		hostile_shots.clear()
		spawn_queue.clear()
		for e in enemies:
			e["dead"] = true
	_emit(outcome, {"result": get_result()})


func get_result() -> Dictionary:
	var accuracy: float = 0.0
	if shots_fired > 0:
		accuracy = float(shots_hit) / float(shots_fired)
	return {
		"outcome": status if status != "ready" else "ready",
		"passed": status == "victory",
		"seed": seed_value,
		"score": score,
		"waves_cleared": waves_cleared,
		"wave_reached": wave_index + 1,
		"kills": kills,
		"accuracy": accuracy,
		"shots_fired": shots_fired,
		"shots_hit": shots_hit,
		"max_combo": max_combo,
		"time": time,
		"damage_taken": damage_taken,
		"dashes_used": dashes_used,
		"pulses_used": pulses_used,
		"reloads_completed": reloads_completed,
		"shield_blocks": shield_blocks,
		"boss_phase_reached": boss_phase_reached,
		"kills_by_kind": kills_by_kind.duplicate(true),
		"hostile_shots_fired": hostile_shots_fired.duplicate(true)
	}


func get_snapshot() -> Dictionary:
	var snap: Dictionary = get_result()
	snap["status"] = status
	snap["wave_index"] = wave_index
	snap["wave_name"] = str(wave_defs[wave_index]["name"]) if wave_index >= 0 and wave_index < wave_defs.size() else ""
	snap["wave_elapsed"] = wave_elapsed
	snap["intermission"] = intermission
	snap["hp"] = hp
	snap["ammo"] = ammo
	snap["reloading"] = reloading
	snap["reload_left"] = reload_left
	snap["shield_active"] = shield_active
	snap["ward"] = ward
	snap["pulse_charge"] = pulse_charge
	snap["combo"] = combo
	snap["enemy_count"] = enemies.size()
	snap["hostile_shot_count"] = hostile_shots.size()
	snap["player_pos"] = [player_pos.x, player_pos.y]
	return snap
