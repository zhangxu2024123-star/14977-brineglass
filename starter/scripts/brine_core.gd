extends RefCounted
## BRINEGLASS starter -- simulation core deliberately NOT implemented.
##
## This is a scaffold, not a finished game. Read ../PROBLEM.md section 6 for the
## contract your finished brine_core.gd must satisfy. The public API below is
## only a placeholder so that the file loads cleanly.
##
## Replace this stub with the deterministic 60 Hz lantern-court simulation:
##   state, start_run(), reset(), step(dt, inp), try_reload(), try_dash(dir),
##   try_pulse(), combo_tier(), pop_events(), get_result(), get_snapshot()
## and all rules in PROBLEM.md sections 3-7.

var status: String = "not_implemented"
var data_ok: bool = false
var stub: bool = true


func _init(_seed_value: int = 14977) -> void:
	pass


func start_run(_p_seed: int = -1) -> bool:
	push_warning("BRINEGLASS starter: brine_core.start_run() is not implemented")
	return false


func step(_dt: float = 1.0 / 60.0, _inp: Dictionary = {}) -> void:
	pass


func try_reload() -> bool:
	return false


func try_dash(_dir: Vector2 = Vector2.ZERO) -> bool:
	return false


func try_pulse() -> bool:
	return false


func get_result() -> Dictionary:
	return {"outcome": "not_implemented", "passed": false, "stub": true}


func get_snapshot() -> Dictionary:
	return {"status": status, "stub": true}
