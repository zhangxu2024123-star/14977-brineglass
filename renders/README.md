# Real-rendered evidence — BRINEGLASS / order 14977

All 12 PNGs were written by Godot 4.8 itself from its **real 1280×720 viewport** (`get_viewport().get_texture().get_image().save_png()` after `RenderingServer.frame_post_draw`) during the canonical VM Xvfb run: Xvfb 21.1.4, Mesa 23.2.1 llvmpipe (LLVM 15.0.7), `LIBGL_ALWAYS_SOFTWARE=1`, `--rendering-method gl_compatibility`. They are not mocks, SVG conversions, collages or post-processed screenshots. Output log: [`../logs/capture_vm.log`](../logs/capture_vm.log). Author suite: [`../logs/run_all_console.log`](../logs/run_all_console.log).

| PNG | 1280×720 | bytes | state | what is visible / how captured |
|---|---:|---:|---|---|
| `01_title.png` | yes | 123,192 | title | Original lighthouse/moon/sea vector title, instructions plate; idle 3 frames |
| `02_first_swell.png` | yes | 137,640 | playing | Wave 1, t≈4.52 s, bot already land shots & kills; banner faded, spawn telegraphs read |
| `03_reload.png` | yes | 134,705 | playing | `reloading=true`, 0.72 s remaining: RELOADING HUD, reload bar, empty lamp pips |
| `04_aegis.png` | yes | 144,358 | playing | Scripted shield moment: facing a live Tidecaller bolt, **blocks=1**, ward dropped to 64.1, gold frontal arc |
| `05_tidal_dash.png` | yes | 144,725 | playing | A real forced `try_dash` 3 ticks in: afterimage rings and i-frame ring, HUD dashes=1 |
| `06_sunburst.png` | yes | 158,227 | playing | Wave 2, after banner fully gone: Sunburst ring, `+200` kill text, pulses=1, charge 0% |
| `07_boss_phase_one.png` | yes | 153,522 | playing | Wave 5, Matriarch phase I, 12-shot amber ring, adds, boss bar with 60% mark |
| `08_boss_phase_two.png` | yes | 163,431 | playing | Phase II after banner faded: red coral 16-bolt ring, 2 Drowners + Tidecaller summoned, HUD "PHASE II" |
| `09_victory.png` | yes | 129,809 | victory | Settlement: THE LANTERN HOLDS, 51,540, S, NEW RECORD, 5/5, 75 kills, 78%, combo 60, time 01:52.9 |
| `10_restart_after_victory.png` | yes | 138,886 | playing | Fresh run from victory at t≈2.82 s, HP100, ammo8, score early, HUD resets; `RESTART from=victory` logged |
| `11_failure.png` | yes | 114,498 | defeat | THE TIDE TAKES ALL, red plaque, 0/5 waves, score 200, time 00:11.1, damage 101, rank D |
| `12_restart_after_failure.png` | yes | 138,834 | playing | Fresh run from defeat at t≈2.82 s, HP100; `RESTART from=defeat` logged |

Total PNG bytes: **1,681,827**. Minimum > 60 KB requirement by a wide margin (smallest 114,498). All 12 SHA-256 hashes are unique. Dimensions and hashes are in `../SHA256SUMS.txt`.

## Honest attribution

- The scripted evidence mode is **automated**. Most frames come from the built-in mechanical pilot (`reference/scripts/autopilot.gd`), which uses only public inputs. `04_aegis` and `05_tidal_dash` include explicitly scripted player inputs so shield/dash appear reliably; they are still real engine state, real render and real input calls. 
- **No human** pressed keys for these frames and no human ratings are implied. `PLAYTEST_RUBRIC.md` is the human/Agent playtest protocol.
- The canonical capture victory is 112.92 s, score 51,540, 75 kills, accuracy 78.11%, max combo 60, 45 reloads, 55 dashes, 9 Sunbursts, 1 Aegis block, damage taken 0, rank S. The independent headless oracle is a separate 112.85 s mechanical run. Don't confuse the two numbers.
- `11_failure.png` is the same fresh run after `10_restart_after_victory.png`; the bot was stopped after t≈2.82 s, so the fresh run already had 4 shots/2 kills before standing idle. It is a real idle defeat (damage 101, 0 waves), not a pure zero-input-from-zero run; the pure idle harness run has 0 kills and dies at 9.63 s.
