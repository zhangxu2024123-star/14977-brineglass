# BRINEGLASS starter — field repair workspace (order 14977)

This folder is **intentionally incomplete**. It is a runnable Godot 4.8 shell, not a finished game.

## Run

```bash
godot --path starter            # or the bundled VM Godot 4.8 binary
godot --headless --path starter --quit-after 5
```

You should see the repair card (`BRINEGLASS_STARTER_READY scaffold_only=true` in stdout). Enter/click only changes the diagnosis line.

## What is supplied to build on

- `project.godot`, `main.tscn`, `scripts/main.gd` — runnable 1280×720 GL Compatibility shell.
- `data/tuning.json` — the canonical player/enemy/boss/scoring/timing table.
- `data/waves.json` — the canonical 5-wave schedule (60 regular spawns + the Matriarch).
- `audio/*.wav` + `PROVENANCE.txt` — 9 original synthesised sounds authored for this item.
- **This is not enough to pass.** `scripts/brine_core.gd` is a deliberate stub and there is no autopilot or finished renderer.

## Real defects to repair

1. Implement the deterministic 60 Hz simulation core and the full public API in `PROBLEM.md §6`: `start_run`, `reset`, `step`, `try_reload`, `try_dash`, `try_pulse`, `combo_tier`, `pop_events`, `get_result`, `get_snapshot`.
2. Add movement, aimed fire, magazine + 1.15 s manual reload, dash with i-frames and 1.15 s cooldown, directional Aegis with ward/broken-lock/regen, Sunburst charge/area effect, combo tiers/window.
3. Implement Drowner pursuit, Tidecaller aimed bolts, Bombard three-way fans and the two-phase Undertow Matriarch, plus the ordered telegraph → active-spawn wave director and final-victory/defeat transitions.
4. Build the live top-down renderer/HUD and replace this card; play the self-authored WAVs via `AudioStreamWAV.load_from_file`.
5. Implement settlement (score, waves, kills, accuracy, combo, time, damage, telemetry), restart from both outcomes and a persisted best record.
6. Add the optional built-in pilot and capture scenario specified by the contract if you want to reproduce the reference evidence; the independent verifier never imports your tests or pilot logic.

`../PROBLEM.md` is the requirements/acceptance contract, `../tests/` shows the reference contract suite, and `../verifier/verify.py` is the independent black-box checker. The reference build is kept separately in `../reference/` and is **not** part of this starter. No starter code was copied from prior items.
