extends RefCounted
## BRINEGLASS built-in deterministic harness pilot (not a human playtest).
## It reads only the public simulation state and returns the same input bundle a
## keyboard/mouse player produces: move, aim, fire, shield, dash, reload, pulse.

const ARENA_LEFT: float = 64.0
const ARENA_TOP: float = 106.0
const ARENA_RIGHT: float = 1216.0
const ARENA_BOTTOM: float = 668.0
const HOME: Vector2 = Vector2(640.0, 390.0)


func compute(core) -> Dictionary:
	var tdir: Vector2 = core.aim_dir
	var target = _pick_target(core)
	if target != null:
		var td: Vector2 = (target["pos"] as Vector2) - core.player_pos
		if td.length() > 0.001:
			tdir = td.normalized()
	var move: Vector2 = _choose_move(core)
	var fire: bool = target != null and core.player_pos.distance_to(target["pos"]) <= 720.0
	var reload: bool = false
	if not core.reloading:
		if core.ammo <= 0:
			reload = true
		elif core.ammo <= 3 and (target == null or core.player_pos.distance_to(target["pos"]) > 340.0):
			reload = true
	var pulse: bool = core.pulse_charge >= core.pulse_max and _active_count(core) >= 1
	var dash: bool = false
	var shield: bool = false

	# Emergency lane: phase through (never delete) an incoming bolt, else raise Aegis.
	var incoming_t: float = 999.0
	var incoming_dir: Vector2 = Vector2.ZERO
	for s in core.hostile_shots:
		if s["dead"]:
			continue
		var rel: Vector2 = (s["pos"] as Vector2) - core.player_pos
		var rv: Vector2 = s["vel"] as Vector2
		for k in range(1, 15):
			var tt: float = float(k) * 0.02
			var fp: Vector2 = core.player_pos + move * core.move_speed * tt
			var bp: Vector2 = (s["pos"] as Vector2) + rv * tt
			var dd: float = fp.distance_to(bp)
			if dd <= core.player_radius + float(s["radius"]) + 3.0 and tt < incoming_t:
				incoming_t = tt
				incoming_dir = rel.normalized() if rel.length() > 0.001 else -rv.normalized()
	if incoming_t < 0.27:
		if core.dash_cd <= 0.001 and core.dash_left <= 0.0:
			dash = true
		elif core.ward > 20.0 and not core.shield_lock:
			shield = true
			tdir = incoming_dir if incoming_dir.length() > 0.001 else tdir
	elif core.dash_cd > 0.20 and core.dash_left <= 0.0 and core.ward > 32.0 and not core.shield_lock and core.hp < 62.0:
		# Under pressure with dash unavailable: face and catch the nearest bolt.
		var near_d: float = 9999.0
		var near_dir: Vector2 = Vector2.ZERO
		for s in core.hostile_shots:
			if s["dead"]:
				continue
			var rel2: Vector2 = (s["pos"] as Vector2) - core.player_pos
			if rel2.length() < near_d:
				near_d = rel2.length()
				near_dir = rel2.normalized() if rel2.length() > 0.001 else Vector2.ZERO
		if near_d < 135.0:
			shield = true
			tdir = near_dir
	if not dash and not shield and core.dash_cd <= 0.001 and core.dash_left <= 0.0 and core.hp > 30.0 and core.hostile_shots.size() >= 4 and _active_count(core) >= 2:
		# Spend the cooldown to slip out of a forming bullet net; never a free clear.
		dash = true
	return {
		"move": move, "aim": tdir, "fire": fire, "shield": shield,
		"dash": dash, "reload": reload, "pulse": pulse
	}


func _active_count(core) -> int:
	var n: int = 0
	for e in core.enemies:
		if not e["dead"] and float(e["spawn_t"]) <= 0.0:
			n += 1
	return n


func _pick_target(core):
	var best = null
	var best_score: float = 1e18
	for e in core.enemies:
		if e["dead"] or float(e["spawn_t"]) > 0.0:
			continue
		var kind: String = str(e["kind"])
		var bias: float = 0.0
		if kind == "tidecaller":
			bias = 80.0
		elif kind == "bombard":
			bias = 35.0
		elif kind == "undertow":
			bias = -20.0
		var sc: float = core.player_pos.distance_to(e["pos"]) - bias
		if sc < best_score:
			best_score = sc
			best = e
	return best


func _choose_move(core) -> Vector2:
	var best_dir: Vector2 = Vector2.RIGHT
	var best_score: float = -1e18
	for k in range(16):
		var ang: float = TAU * float(k) / 16.0
		var dir := Vector2(cos(ang), sin(ang))
		var sc: float = _score_direction(core, dir)
		if sc > best_score:
			best_score = sc
			best_dir = dir
	return best_dir


func _score_direction(core, dir: Vector2) -> float:
	var pos: Vector2 = core.player_pos
	var spd: float = core.move_speed
	var sc: float = 0.0
	var far: Vector2 = pos + dir * spd * 0.48
	# Hard-ish wall avoidance and gentle home pressure (so the pilot does not corner itself).
	var wall_x: float = minf(far.x - ARENA_LEFT, ARENA_RIGHT - far.x)
	var wall_y: float = minf(far.y - ARENA_TOP, ARENA_BOTTOM - far.y)
	if wall_x < 68.0:
		sc -= (68.0 - wall_x) * 12.0
	if wall_y < 58.0:
		sc -= (58.0 - wall_y) * 12.0
	var home_dist: float = far.distance_to(HOME)
	sc -= maxf(0.0, home_dist - 150.0) * 0.045
	# Mild orbit keeps the pilot moving when the floor is quiet.
	var to_home: Vector2 = HOME - pos
	if to_home.length() > 80.0:
		sc += dir.dot(Vector2(-to_home.y, to_home.x).normalized()) * 1.2

	for hs in core.hostile_shots:
		if hs["dead"]:
			continue
		var base: Vector2 = hs["pos"]
		var vel: Vector2 = hs["vel"]
		for t in [0.06, 0.12, 0.20, 0.30, 0.42, 0.56]:
			var bp: Vector2 = pos + dir * spd * t
			var sp: Vector2 = base + vel * t
			var d: float = bp.distance_to(sp)
			var safe: float = core.player_radius + float(hs["radius"]) + 25.0
			if d < safe:
				sc -= (safe - d + 2.0) * 55.0 * (1.28 - minf(t, 0.56))
			elif d < safe + 18.0:
				sc -= (safe + 18.0 - d) * 1.4

	for e in core.enemies:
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
		var espeed: float = float(e["speed"])
		var to_player: Vector2 = pos - epos
		var edir: Vector2 = to_player.normalized() if to_player.length() > 0.001 else Vector2.ZERO
		for t in [0.10, 0.24, 0.40]:
			var bp2: Vector2 = pos + dir * spd * t
			var forecast: Vector2 = epos + edir * espeed * t * 0.7
			var d2: float = bp2.distance_to(forecast)
			var safe2: float = core.player_radius + float(e["radius"]) + danger * float(t) / 0.28
			if d2 < safe2:
				sc -= (safe2 - d2 + 2.0) * 2.8
		# Do not let dash targets sit in a direct line with the pilot.
		if kind == "drowner" and pos.distance_to(epos) < 90.0:
			sc -= 5.0
	return sc
