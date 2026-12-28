# BRINEGLASS — The Lanternbreach · order 14977

**B2 · Godot 4.8 · 俯视角射击 · 困难 ($110)** — an original five-tide top-down survival shooter, a deliberately incomplete runnable starter, an independent executable verifier, real headless tests, two negative regression variants, and real-rendered evidence.

![BRINEGLASS — Matriarch phase II](renders/08_boss_phase_two.png)

## TL;DR（全部为实际运行结果）

| Item | Result |
|---|---|
| Reference project | `reference/` — Godot **4.8.stable**, 1280×720, GL Compatibility, pure immediate-mode vector art |
| Starter workspace | `starter/` — **boots** (`starter_smoke_exit=0`), renders a field-repair card, but `brine_core.gd` is a stub and autopilot is absent: **deliberately not playable** |
| Identity / genre | **BRINEGLASS: The Lanternbreach** — hold a lantern court against five brine tides; twin-stick-ish keyboard+mouse top-down shooter |
| Playable scope | 5 waves, **60 regular spawns + 1 Matriarch + summons**; 4 enemy kinds; 3 hostile projectile families; manual reload; i-frame dash; directional ward; charge area-burst; combo x1–x5; two-phase boss |
| Assets | 9 original WAVs (32 kHz mono PCM16, additive/subtractive synthesis); all art drawn in GDScript; no imported images, fonts, audio, plugins or network |
| Author headless tests | `tests/test_core.gd` **58/58 ok**, `tests/test_scene.gd` **25/25 ok**, both exit 0 (`logs/test_core.log`, `logs/test_scene.log`) |
| Full VM suite | `bash tests/run_all.sh` → exit 0 `ALL_SUITE_DONE`, 12 real PNGs (`logs/run_all_console.log`) |
| Independent verifier | `verifier/verify.py` → reference **98/98 ACCEPT** (32 STATIC / 53 HARNESS / 13 RENDER); starter **32/37 REJECT**; `no_reload` variant **76/84 REJECT**; `phase_one_only` variant **82/84 REJECT** |
| Real-rendered evidence | **12 PNGs, each 1280×720, 114,498–163,431 bytes**, unique screens: title, first swell, reload, Aegis block, dash, Sunburst, boss phase I & II, victory, both retries, failure |
| Deterministic seed | `14977` for reference, starter diagnostics, evidence capture and tests |
| VM | Ubuntu 22.04.3, kernel 5.15.0-78, 8 vCPU, 16 GB RAM, no GPU; Xvfb 21.1.4 + Mesa llvmpipe LLVM 15.0.7 gives real GL rendering |

## The game in one paragraph

The beacon is dark. You are the last **Lantern Warden** in a brine-stained court. Drowners run at your ribs, Tidecallers strafe and throw violet bolts, and Bombards pace behind three-way amber fans. Your lantern holds **eight** charges and does not reload itself — press `R`, survive 1.15 s, repeat. `SPACE` stores an 0.16 s dash with 0.24 s of i-frames that **phases through bolts without deleting them**. Hold `SHIFT` to project a directional **Aegis** that drains ward and stops bolts in its forward arc. Every kill raises the combo tier and adds charge to your **Sunburst** (`E` / RMB): at 100 it releases a 245 px, 48-damage, projectile-clearing ring. Clear four ordinary tides, then break **The Undertow Matriarch**; at 60% health she enters phase II and escalates her ring from 12 to 16 bolts while summoning faster.

## Controls

| Input | Action |
|---|---|
| `W A S D` / arrow keys | Move (diagonal normalised) |
| Mouse | Aim — walker turns toward the cursor; use **left click** to fire |
| `R` | Start a manual 1.15 s reload (only if magazine not full) |
| `SPACE` | Tidal dash in the current movement direction (else aim); i-frames; 1.15 s cooldown |
| Hold `SHIFT` | Aegis: frontal bolt ward, 26/s ward drain, movement ×0.62, firing suppressed |
| `E` / right click | Sunburst if charge is 100 |
| `ESC` / `P` | Pause / resume ("Hold Breath") |
| `T` while paused | Restart |
| `ENTER` / `SPACE` on title | Start; title plate is also clickable |
| `ENTER` / `SPACE` / `R` or button on result | Retry a fresh run |
| `ESC` on result | Return to title |

The title, HUD, enemy telegraphs, spawn gates, shields, bullet patterns, settlement and all decorative art are drawn by `reference/scripts/main.gd`; none are screenshot mock-ups. The full exact rules are in [`PROBLEM.md`](PROBLEM.md).

## Play it / reproduce it

```bash
# On the verification VM (all evidence below was produced there)
cd ~/b2_20261228_pm/14977
GODOT=/home/ops/tools/godot48/Godot_v4.8-stable_linux.x86_64
"$GODOT" --path reference                 # real playable window
"$GODOT" --headless --path starter --quit-after 5   # starter boots, not a game

# full author suite: 58 core checks + 25 scene checks + starter boot + Xvfb capture
GODOT_BIN="$GODOT" bash tests/run_all.sh

# independent black-box acceptance (re-copies, injects harness, never imports tests/autopilot)
python3 verifier/verify.py --candidate reference --godot "$GODOT" \
  --json verifier/logs/verify_reference.json --log-dir verifier/logs

# logic-only checks (fast; no Xvfb required)
python3 verifier/verify.py --candidate starter --godot "$GODOT" --skip-render
python3 variants/make_variants.py       # optional: regenerate two defective candidates
python3 verifier/verify.py --candidate variants/no_reload --godot "$GODOT" --skip-render
python3 verifier/verify.py --candidate variants/phase_one_only --godot "$GODOT" --skip-render
```

There is **no bundled engine binary and no export preset needed**; engine install/version/provenance is in [`ENVIRONMENT.md`](ENVIRONMENT.md), and the exact commands/logs are recorded. `starter/` is the starting workspace for a solver; never show `reference/` as the starter.

## Evidence snapshot

Canonical logs are in [`logs/`](logs), verifier logs/reports in [`verifier/logs/`](verifier/logs), and all 12 real PNGs in [`renders/`](renders/README.md). Key facts from the raw logs:

- **Core tests**: 58 checks, 0 failures. The built-in mechanical pilot (not a human) wins: **victory, 112.85 s, 75 kills, score 51,540, accuracy 79.04%, max combo 60, reloads 46, dashes 55, Sunbursts 9, Aegis blocks 1, damage taken 0**. Pure idle run: **defeat at 9.63 s, 0 kills, 0 shots, damage taken 108**.
- **Scene tests**: 25 checks, 0 failures. Real `main.tscn` headless: title click/Enter, pause halts simulation, R reload, SPACE dash, E Sunburst, forced clean victory/defeat settlements, record file, click retry, ESC to title, pause-T restart, terminal bridge inert. 
- **Independent verifier**: reference **98/98 ACCEPT**; its own inline oracle pilot wins at 112.85 s / 75 kills / 51,540 / 79.04% accuracy / 55 dashes / 46 reloads / 9 pulses / 1 block / 0 damage. Render group sees 12 PNGs, all capture stages `ok=true`, all 9 audio cues loaded and actually `play()` called, 2 RESULT lines (victory then defeat), 2 restarts.
- **Negative sensitivity**: `no_reload` fails the reload timing and full-pilot checks (76/84); `phase_one_only` fails the phase-II/volley evidence checks (82/84); starter fails missing autopilot/API/stub checks (32/37). Each exit code is 1 for these three; reference is 0.
- **Live capture** (`logs/capture_vm.log`): `CAPTURE_DONE shots=12`; player won the scripted evidence run at **112.92 s, score 51,540, 75 kills, 232/297 = 78.11%, max combo 60, 45 reloads, 55 dashes, 9 pulses, 1 Aegis block, damage taken 0, rank S**; the same fresh run then stood still and was defeated at **11.10 s / damage 101** (it had been driven briefly before standing still, so the capture failure retains 2 kills; the pure idle harness remains 0 kills). 
- **Record file**: `user://brineglass_record.json` is really written by the scene at every settlement and reloaded at boot; capture prints `RECORD best_score=51540 new_record=true victories=9 defeats=8` then a second non-record loss. The victory frame shows **NEW RECORD** because the canonical run predated its own loss/new-record counter.

## Layout

```
14977/
  README.md  PROBLEM.md  ENVIRONMENT.md  RIGHTS.md  CHANGES.md  HANDOFF.md  PLAYTEST_RUBRIC.md
  SHA256SUMS.txt                         # every file except itself (after packaging)
  reference/                             # finished Godot project
    project.godot  main.tscn
    scripts/{main.gd, brine_core.gd, autopilot.gd}
    data/{tuning.json, waves.json}
    audio/*.wav + PROVENANCE.txt
  starter/                               # runnable but deliberately incomplete field-repair workspace
    project.godot main.tscn scripts/{main.gd stub core} data/ audio/ README.md
  tests/                                 # author-side suites + run_all.sh + README
  verifier/                              # verify.py, harness_core.gd, README, logs/*.json + *.log
  variants/make_variants.py              # reproducible two single-defect regressions (copies excluded from zip)
  renders/                               # 12 real 1280x720 PNGs + README
  logs/                                  # canonical author suite/capture logs
  tools/{build_assets.py, probe.gd, package.py}
```

## Honest limitations

- **No human playtest was performed** in this environment. The 12 frames come from the built-in evidence scenario (an inline mechanical pilot, plus a scripted Aegis/dash moment); they are real engine rendering, not manually played screenshots. The human/Agent playtest protocol is [`PLAYTEST_RUBRIC.md`](PLAYTEST_RUBRIC.md); no human score is claimed.
- **Difficulty is balanced by automated pilot, not by real players.** The pilot moves like a superhuman vector-field dodger and wins with 0 damage; that does not mean a first-time human finds it easy. There is one tuned hard difficulty, no accessibility/easy mode and no per-run difficulty selector.
- **No audio device on the VM** (ALSA fails, Godot falls back to dummy). All 9 WAVs are loaded, `play()` is reached and logs show it, but nobody heard them; mix levels were not auditioned by ear.
- **Rendered under Mesa llvmpipe software GL**, not a GPU driver matrix; no Windows-local render run was done (local Windows Python is only used for packaging/docs).
- Scope is deliberately single-player, one arena, keyboard+mouse, English in-game UI / Chinese requirements. No gamepad, touch, rebinding, settings, volume mixer, screen scaling UI, online, leaderboards, achievements, exported binary or music track.
- The fallback Godot font is used (no third-party font file). Everything is simple vector/geometric art; it is intentionally coherent rather than AAA.
- The author-side `tests/test_scene.gd` emits a harmless ObjectDB-leak warning at forced exit (13 instances from test-side nodes/resources); there are no script errors and all checks exit 0. The two `--skip-render` variant runs have 31 STATIC checks instead of 32 (the shipped-renders evidence check is only meaningful for the reference directory).

## Rights / provenance

All code, design, writing, wave/tuning data, vector art, and 9 audio signals were authored for this order; no third-party IP, assets, fonts, samples, real personal data, credentials, or platform data are included. Godot Engine is an external MIT-licensed tool (not bundled). See [`RIGHTS.md`](RIGHTS.md) and [`audio/PROVENANCE.txt`](reference/audio/PROVENANCE.txt).

Order **14977** only. Do not confuse with prior `15002 HELIOFAULT` (solar rhythm game, four lanes) or `14974 VESPER DRIFT` (neon space arena): BRINEGLASS has a different tide/lighthouse world, lighthouse title illustration, manual-reload eight-charge lantern, directional Aegis, charging Sunburst and an Undertow Matriarch with two ring phases. Only packaging/verification structure patterns were learned from 15002; no code, art, names, audio or mechanics text were copied.
