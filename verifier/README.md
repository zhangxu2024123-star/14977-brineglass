# Independent verifier — BRINEGLASS / order 14977

`verify.py` is a **black-box acceptance harness**. It never imports or trusts the candidate's `tests/`, `scripts/autopilot.gd`, screenshots, or data claims. It copies the candidate to a temp directory, injects its own [`harness_core.gd`](harness_core.gd), runs Godot headless, and then (unless `--skip-render`) launches the real game under Xvfb + llvmpipe to regenerate evidence itself.

## Commands

```bash
G=/home/ops/tools/godot48/Godot_v4.8-stable_linux.x86_64

# Full acceptance: STATIC + HARNESS + RENDER (needs xvfb-run / Mesa)
python3 verifier/verify.py --candidate reference --godot "$G" \
  --json verifier/logs/verify_reference.json --log-dir verifier/logs

# Logic-only (no Xvfb; STATIC + HARNESS only)
python3 verifier/verify.py --candidate starter --godot "$G" --skip-render

# Defect-sensitivity checks (optional; variants are reproducible copies, excluded from zip)
python3 variants/make_variants.py
python3 verifier/verify.py --candidate variants/no_reload --godot "$G" --skip-render
python3 verifier/verify.py --candidate variants/phase_one_only --godot "$G" --skip-render
```

Exit codes: **0** = ACCEPT (every blocking check passes), **1** = REJECT (one or more checks fail), **2** = verifier/environment error (candidate missing, Godot or harness missing). `--json` writes the full machine-readable report; `--log-dir` writes `harness.log`, `render.log`, `verify.log`.

## What the three groups actually do

| Group | Checks (reference) | Content |
|---|---:|---|
| **STATIC** | 32 | 16 required files; Godot v5 project shell/1280×720/GL Compatibility; pinned SHA-256 of `tuning.json`, `waves.json`, 9 WAVs; independent wave oracle (5 names, exact per-kind counts 5+3 / 6+3+3 / 10+4+5 / 11+5+5 / boss, 60 regular, chronological, boss anchor); independent balance table for every player/enemy/scoring/timing value; 9 WAV headers 32 kHz mono PCM16, exact durations and non-silence; shipped-render evidence check only when candidate is directory named `reference` beside `renders/` (12 frames 1280×720 >60 KB) |
| **HARNESS** | 53 (1 runner + 52 report entries) | Injects a fresh copy of `harness_core.gd`; headless drives only the public API defined in PROBLEM.md §6. Public method/data probes, movement, shot fields, 8-round magazine, dry-fire, reload lock/refill, dash stored direction, cooldown, i-frame pass-through **without deleting** a waiting bolt, directional Aegis front block/rear bypass/ward lock/regen, spawn guard, Drowner chase, Tidecaller bolt data, combo tier curve/timeout, Sunburst synthetic fixtures, **inline oracle pilot** full victory with both boss phases, retry reset, idle defeat and clean retry. |
| **RENDER** | 13 | Fresh copy, Xvfb 1280×720×24 + `LIBGL_ALWAYS_SOFTWARE=1` + `--scenario=full`; validates no script/polygon errors, all 12 `CAPTURE` lines/labels, 12 real PNGs >60 KB with 1280×720 dimensions, ≥11 distinct hashes, all 11 `CAPTURE_STAGE ok=true` plus idle defeat, feature frames actually carry live counters, state path title → victory → restart → defeat → restart, audio 9 loaded + 9 play calls, 2 RESULT JSON lines (win requirements + loss), `CAPTURE_DONE shots=12`. |

The inline pilot lives in `harness_core.gd` and is independent of the candidate's `scripts/autopilot.gd`; changing the candidate pilot cannot change the verifier's outcomes. The oracle balance constants are duplicated in the verifier rather than loaded from candidate code. Synthetic shield/dash fixtures directly populate the documented public `hostile_shots` state — this is explicitly part of the contract, not a private backdoor. 

## Canonical outcomes (VM, Godot 4.8.stable.official.6b1d9928d)

| Candidate | Mode | ok/total | Verdict | JSON/log |
|---|---|---:|---|---|
| `reference` | full STATIC+HARNESS+RENDER | **98/98** | **ACCEPT** (exit 0) | `logs/verify_reference.json`, `verify_reference_console.log` |
| `starter` | `--skip-render` | **32/37** | **REJECT** (exit 1) | `logs/verify_starter.json` |
| `variants/no_reload` | `--skip-render` | **76/84** | **REJECT** (exit 1) | `logs/verify_variant_no_reload.json` |
| `variants/phase_one_only` | `--skip-render` | **82/84** | **REJECT** (exit 1) | `logs/verify_variant_phase_one_only.json` |

Reference group split: `STATIC 32/32`, `HARNESS 53/53`, `RENDER 13/13`.

The verifier's oracle pilot (mechanical, not a human) on the reference: **victory, 112.85 s, 75 kills, 51,540 score, 79.04% accuracy, max combo 60, 46 reloads, 55 dashes, 9 Sunbursts, 1 Aegis block, 0 damage**. See `logs/harness.log` full lines and JSON report. The real capture log independently records 112.92 s, 51,540, 75 kills, 78.11% accuracy, 45 reloads, 55 dashes, 9 pulses, 1 block, rank S; small differences are because the capture script holds Aegis/fires for the shield screenshot and runs the real renderer, while harness is headless.

Failures for the starter are intentionally few but blocking: missing `scripts/autopilot.gd`, missing `reset/combo_tier/pop_events`, `data_ok=false`, `start_run=false` and the incomplete-contract probe. The two variants prove rejection sensitivity beyond missing files.

## Logs & honesty

- `verifier/logs/` is the canonical VM output, not hand-written. `verify.log` mirrors the console including PASS/FAIL details; `harness.log` is raw Godot output; `render.log` includes the VM's ALSA/VSync warnings (environment noise, ignored) and capture lines.
- `--skip-render` sets `render_skipped=true` and intentionally omits the RENDER group; a logic-only pass is not evidence that rendering works. Use the full mode for acceptance.
- The harness never runs candidate tests or trusts candidate autopilot. It does read candidate data for some probes after static-pinning hash + independent table, and uses the candidate's real main scene only in the RENDER launch.
- No user/human playtest is performed by this verifier. The 12 PNGs are true engine viewport captures produced by a built-in automated scenario; see `../PLAYTEST_RUBRIC.md` for real play.
