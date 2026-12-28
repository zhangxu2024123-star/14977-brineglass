extends Node2D
## BRINEGLASS starter field-repair workspace (order 14977).
## Runnable placeholder: renders a repair card and reacts to Enter/click, but
## deliberately has no finished simulation, combat, waves, HUD, result screens,
## audio playback or capture scenario. The supplied data + WAVs are the real
## authored assets intended for the finished build (see PROBLEM.md).

var FONT: Font = null
var t: float = 0.0
var note: String = "PRESS ENTER OR CLICK TO DIAGNOSE"
var clicked: int = 0

const C_BG: Color = Color(0.022, 0.057, 0.072)
const C_CARD: Color = Color(0.030, 0.082, 0.098)
const C_CREAM: Color = Color(1.0, 0.95, 0.82)
const C_AMBER: Color = Color(1.0, 0.73, 0.34)
const C_CORAL: Color = Color(1.0, 0.40, 0.36)
const C_DIM: Color = Color(0.43, 0.61, 0.63)
const C_SEA: Color = Color(0.33, 0.78, 0.72)


func _ready() -> void:
	FONT = ThemeDB.fallback_font
	print("BRINEGLASS_STARTER_READY scaffold_only=true")
	print("STATE repair_workspace")
	print("STARTER_DEFECT brine_core.gd is a stub; no playable loop is wired")
	set_process(true)


func _process(delta: float) -> void:
	t += delta
	queue_redraw()


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
		_diagnose()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_diagnose()


func _diagnose() -> void:
	clicked += 1
	note = "DIAGNOSIS: core stub only — see PROBLEM.md / starter README"
	print("STARTER_DIAGNOSE clicks=%d start_run=false" % clicked)


func _tx(text: String, x: float, y: float, size: int, color: Color) -> void:
	draw_string(FONT, Vector2(x, y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)


func _draw() -> void:
	for i in range(24):
		var tint: float = float(i) / 23.0
		draw_rect(Rect2(0, float(i) * 30.0, 1280, 30.5), C_BG.lerp(Color(0.042, 0.12, 0.14), tint), true)
	# dim broken lighthouse rays (placeholder only)
	for k in range(5):
		draw_arc(Vector2(1000, 280), 80.0 + float(k) * 30.0, 0.0, TAU, 56, Color(C_AMBER, 0.08 - float(k) * 0.01), 1.5, true)
	draw_rect(Rect2(979, 286, 42, 250), Color(0.05, 0.14, 0.16), true)
	draw_rect(Rect2(973, 536, 54, 8), Color(0.10, 0.19, 0.20), true)
	draw_line(Vector2(1000, 286), Vector2(1000, 150), Color(C_AMBER, 0.40 + 0.1 * sin(t * 1.7)), 2.0)
	draw_circle(Vector2(1000, 280), 8.0 + 1.5 * sin(t * 2.2), Color(C_AMBER, 0.72))

	_tx("BRINEGLASS  //  FIELD REPAIR WORKSPACE", 74, 76, 14, C_AMBER)
	_tx("THE LANTERN IS DARK.", 70, 164, 64, C_CREAM)
	_tx("Starter scaffold. Build the tideborne trial.", 74, 207, 23, C_SEA)
	var card: Rect2 = Rect2(72, 244, 750, 336)
	draw_rect(card, C_CARD, true)
	draw_rect(card, Color(C_AMBER, 0.55), false, 1.8)
	_tx("REPAIR CARD  /  ORDER 14977", 96, 280, 12, C_AMBER)
	_tx("What already works", 96, 318, 18, C_CREAM)
	_tx("+ Godot 4.8 shell boots, 1280x720, title/repair card and click/Enter feedback.", 96, 346, 15, C_DIM)
	_tx("+ The authored tuning/wave JSON and original WAV assets are present in data/ and audio/.", 96, 368, 15, C_DIM)
	_tx("What is deliberately missing (real defects)", 96, 408, 18, C_CREAM)
	_tx("- scripts/brine_core.gd is a stub: no 60 Hz state machine, no public combat API.", 96, 438, 15, C_CORAL)
	_tx("- No firing/reload/dash/Aegis/Sunburst/combo, no enemy AI, no waves, no boss.", 96, 461, 15, C_CORAL)
	_tx("- No live HUD, settlement, restart path, audio playback or capture scenario.", 96, 484, 15, C_CORAL)
	_tx("- No scripts/autopilot.gd; the supplied tests/verifier will reject this starter.", 96, 507, 15, C_CORAL)
	_tx("Read PROBLEM.md, ENVIRONMENT.md and starter/README.md before editing.", 96, 548, 14, C_AMBER)
	draw_rect(Rect2(74, 612, 746, 46), Color(0.07, 0.18, 0.20), true)
	draw_rect(Rect2(74, 612, 746, 46), Color(C_SEA, 0.35), false, 1.2)
	_tx(note, 96, 642, 16, C_AMBER if clicked > 0 else C_DIM)
	_tx("This screen only proves the starter boots. It is not a playable game.", 74, 690, 13, C_DIM)
