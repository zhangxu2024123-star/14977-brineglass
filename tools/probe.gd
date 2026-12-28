extends SceneTree
## Author-side balance probe: runs the reference model with the built-in pilot.
## Usage: godot --headless --path reference --script tools/probe.gd [seed]

func _initialize() -> void:
	var core_script = load("res://scripts/brine_core.gd")
	var bot_script = load("res://scripts/autopilot.gd")
	var seed_value: int = 14977
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() > 0:
		seed_value = int(args[0])
	var core = core_script.new(seed_value)
	var bot = bot_script.new()
	core.start_run(seed_value)
	var guard: int = 0
	var last_report: float = -10.0
	while core.status == "playing" and guard < 60 * 300:
		var a: Dictionary = bot.compute(core)
		if bool(a["reload"]):
			core.try_reload()
		if bool(a["dash"]):
			core.try_dash(a["move"])
		if bool(a["pulse"]):
			core.try_pulse()
		core.step(1.0 / 60.0, {"move": a["move"], "aim": a["aim"], "fire": a["fire"], "shield": a["shield"]})
		guard += 1
		var events: Array = core.pop_events()
		for ev in events:
			var typ: String = str(ev["type"])
			if typ == "wave_start" or typ == "wave_clear" or typ == "boss_phase" or typ == "boss_summon":
				print("EVENT t=%.2f %s %s hp=%.1f wave=%d enemies=%d score=%d" % [core.time, typ, str(ev.get("name", ev.get("phase", ""))), core.hp, core.wave_index + 1, core.enemies.size(), core.score])
		if core.time - last_report >= 5.0:
			last_report = core.time
			print("TRACE t=%.1f hp=%.1f wave=%d enemies=%d shots=%d/%d ammo=%d reload=%s dash_cd=%.2f ward=%.1f pulse=%.1f combo=%d score=%d" % [core.time, core.hp, core.wave_index + 1, core.enemies.size(), core.shots_hit, core.shots_fired, core.ammo, str(core.reloading), core.dash_cd, core.ward, core.pulse_charge, core.combo, core.score])
	print("FINAL " + JSON.stringify(core.get_result()))
	quit(0)
