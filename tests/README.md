# BRINEGLASS tests (order 14977)

These are the **author-side contract tests** for the reference build. They are not used by the independent verifier; `verifier/harness_core.gd` carries its own probe logic and its own inline pilot.

## Run on the Linux VM

```bash
cd ~/b2_20261228_pm/14977
GODOT_BIN="$HOME/tools/godot48/Godot_v4.8-stable_linux.x86_64" bash tests/run_all.sh
```

or individually (headless, no display needed):

```bash
G="$HOME/tools/godot48/Godot_v4.8-stable_linux.x86_64"
"$G" --headless --path reference --script "$PWD/tests/test_core.gd"
"$G" --headless --path reference --script "$PWD/tests/test_scene.gd"
```

## Result expected (canonical VM run: see `logs/`)

| Test | Checks | Notes |
|---|---|---|
| `test_core.gd` | **58/58 ok**, exit 0 | deterministic model, reload/dash/shield/pulse/combo, spawn/AI, independent-style full pilot victory and idle defeat |
| `test_scene.gd` | **25/25 ok**, exit 0 | real `main.tscn` headless: title/Enter/click, pause, R/Space/E/Esc, result settlement, record file, retry after victory and defeat |
| `run_all.sh` | exits 0 | also boots the starter headlessly and writes 12 Xvfb/llvmpipe PNGs plus `logs/capture_vm.log` |

`test_core.gd` uses a few deliberately injected bolts for shield/dash fixtures (the public `hostile_shots` array is part of the documented simulation state). Its full-pilot section uses only `start_run`, `step`, `try_reload`, `try_dash`, `try_pulse` and reads public state — it never grants free kills or skips waves. The pilot is mechanical, not a human playtest; see `../PLAYTEST_RUBRIC.md`.

`FULL_RUN PASS`, `SCENE_RUN PASS` and a final `# pass N / # fail 0` line are the success markers.
