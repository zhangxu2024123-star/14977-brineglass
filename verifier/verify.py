#!/usr/bin/env python3
"""BRINEGLASS (order 14977) - independent executable verifier.

    python3 verifier/verify.py --candidate reference \
        --godot /home/ops/tools/godot48/Godot_v4.8-stable_linux.x86_64 \
        --json verifier/logs/verify_reference.json --log-dir verifier/logs

Groups
  STATIC  pins canonical data/audio hashes, checks the Godot 4.8 shell, and
          re-derives every wave count, audio format and balance value from
          independent expected tables (never from candidate tests).
  HARNESS copies the candidate, injects verifier/harness_core.gd and drives the
          documented public core API headless: synthetic Aegis/dash fixtures,
          reload timing, combo/pulse rules, an inline oracle pilot full victory
          and an idle defeat.  The candidate autopilot/tests are NOT imported.
  RENDER  runs the real game under Xvfb + llvmpipe, asks it to write twelve
          1280x720 frames, then validates the PNGs, live state labels, RESULTs,
          restarts, audio attempts and feature captures from raw output.

Exit codes: 0 ACCEPT (all blocking checks pass), 1 REJECT, 2 verifier/
environment error.  Needs Python 3.8+, Godot 4.8; Xvfb is needed only for the
render group (use --skip-render for logic-only evaluation).
"""
import argparse
import hashlib
import json
import os
import re
import shutil
import struct
import subprocess
import sys
import tempfile
import time
import wave
from array import array
from collections import Counter
from pathlib import Path

HERE = Path(__file__).resolve().parent
HARNESS = HERE / "harness_core.gd"
LOG_LINES = []
CHECKS = []
RENDER_SKIPPED = False

AUDIO_FILES = ["shot", "hit", "hurt", "reload", "dash", "pulse", "boss_phase", "victory", "defeat"]
WAV_DURATION = {"shot": 0.12, "hit": 0.09, "hurt": 0.26, "reload": 0.43, "dash": 0.20,
                "pulse": 0.60, "boss_phase": 0.95, "victory": 1.35, "defeat": 1.30}
EXPECTED_SHA = {
    "data/tuning.json": "d092c83d8bf65f96a7738506786642ed9fa01b504501ba070a17dfdb2c414cd8",
    "data/waves.json": "56474e231e860e86023cf6a288f59cdee8c459911a201269777ab2ad17ebc638",
    "audio/boss_phase.wav": "ce2ed8617fd204729f70c03ab8bd6e1d46026d6c3a6ce5f62d3832d0aa437b02",
    "audio/dash.wav": "bddb1e81a605602c7bb28ab9babc6c4ac76b082b7c7d94b8e189943062ffc366",
    "audio/defeat.wav": "609ed37d495e6c3e016bc8ef283bb48c9c3418fc17ae0bed45b69f3c9d461b37",
    "audio/hit.wav": "71f3450459add9c0ab996568777f0c52ee7f029aaa7a60931fef12b34126c8fb",
    "audio/hurt.wav": "334b7f90b2edc16e2021f148dcbc516b53a5fba68691322370fc87fa48b6140b",
    "audio/pulse.wav": "5a9fdb51c67042c9066dbb23c183a4493d1d2c24a358977f507f2e385e9bd577",
    "audio/reload.wav": "9ceccb49ca663ff5699053e3932e8c52ba9ff8573d3a489447e3f08e55ea701a",
    "audio/shot.wav": "21edcef30622f043950a6b1a92a66fbbe22ea9e54231aaf207b3c7e46b2a62de",
    "audio/victory.wav": "00ae67d28410a2087b7fd99d6c9e9bcd3069af1271a70bcea46a87e50675907e",
}
REQUIRED = [
    "project.godot", "main.tscn", "scripts/main.gd", "scripts/brine_core.gd",
    "scripts/autopilot.gd", "data/tuning.json", "data/waves.json",
] + ["audio/%s.wav" % n for n in AUDIO_FILES]
SHOT_NAMES = [
    "01_title.png", "02_first_swell.png", "03_reload.png", "04_aegis.png",
    "05_tidal_dash.png", "06_sunburst.png", "07_boss_phase_one.png",
    "08_boss_phase_two.png", "09_victory.png", "10_restart_after_victory.png",
    "11_failure.png", "12_restart_after_failure.png",
]
SHOT_STATES = {
    "01_title.png": "title", "02_first_swell.png": "playing", "03_reload.png": "playing",
    "04_aegis.png": "playing", "05_tidal_dash.png": "playing", "06_sunburst.png": "playing",
    "07_boss_phase_one.png": "playing", "08_boss_phase_two.png": "playing",
    "09_victory.png": "victory", "10_restart_after_victory.png": "playing",
    "11_failure.png": "defeat", "12_restart_after_failure.png": "playing",
}
WAVE_NAMES = ["FIRST SWELL", "CROSSWATER", "THE BELLSTORM", "REEFBREAK", "THE UNDERTOW MATRIARCH"]
WAVE_COUNTS = [
    {"drowner": 5, "tidecaller": 3},
    {"drowner": 6, "bombard": 3, "tidecaller": 3},
    {"drowner": 10, "bombard": 4, "tidecaller": 5},
    {"drowner": 11, "bombard": 5, "tidecaller": 5},
    {"undertow": 1},
]

# Independent expected balance table.  Float comparisons below use abs <= 1e-5.
PLAYER = {
    "max_hp": 100.0, "move_speed": 235.0, "radius": 15.0, "fire_interval": 0.15,
    "shot_damage": 18.0, "shot_speed": 900.0, "shot_life": 1.15, "magazine": 8.0,
    "reload_time": 1.15, "dash_speed": 800.0, "dash_time": 0.16, "dash_invuln": 0.24,
    "dash_cooldown": 1.15, "shield_move_factor": 0.62, "shield_damage_factor": 0.25,
    "shield_ward_drain": 26.0, "shield_block_cost": 6.0, "shield_contact_cost": 8.0,
    "ward_max": 100.0, "ward_regen": 18.0, "ward_regen_delay": 0.75,
    "shield_arc_dot": 0.10, "shield_reach": 48.0, "shield_half_angle": 1.12,
    "pulse_max": 100.0, "pulse_kill_gain": 14.0, "pulse_radius": 245.0,
    "pulse_damage": 48.0, "combo_window": 4.5, "hurt_invuln": 0.32, "wave_heal": 12.0,
}
ENEMIES = {
    "drowner": {"hp": 34.0, "speed": 96.0, "radius": 16.0, "contact": 9.0, "score": 100.0, "spawn_time": 0.70},
    "tidecaller": {"hp": 30.0, "speed": 72.0, "radius": 15.0, "contact": 7.0, "score": 150.0,
                   "spawn_time": 0.85, "fire_interval": 1.65, "shot_speed": 300.0, "shot_damage": 10.0,
                   "bolt_radius": 5.0, "preferred_min": 210.0, "preferred_max": 345.0, "shoot_range": 560.0},
    "bombard": {"hp": 58.0, "speed": 52.0, "radius": 21.0, "contact": 11.0, "score": 220.0,
                "spawn_time": 1.0, "fire_interval": 2.35, "shot_speed": 230.0, "shot_damage": 11.0,
                "mortar_radius": 7.0, "fan_half_angle": 0.25, "shoot_range": 620.0,
                "preferred_min": 190.0, "preferred_max": 300.0},
    "undertow": {"hp": 1100.0, "speed": 42.0, "radius": 46.0, "contact": 18.0, "score": 2500.0,
                 "spawn_time": 1.4, "phase2_threshold": 0.60, "phase2_speed_mult": 1.22,
                 "phase1_ring": 12.0, "phase1_speed": 205.0, "phase1_interval": 2.25, "phase1_damage": 12.0,
                 "phase2_ring": 16.0, "phase2_speed": 235.0, "phase2_interval": 1.72, "phase2_damage": 12.0,
                 "boss_shot_radius": 7.0, "boss_shot_life": 5.0, "phase1_summon_interval": 8.5,
                 "phase2_summon_interval": 6.0, "summon_radius": 78.0,
                 "preferred_min": 220.0, "preferred_max": 330.0},
}
SCORING = {"combo_step": 5, "combo_max_tier": 4, "wave_clear_base": 250}
TIMING = {"first_intermission": 1.5, "wave_intermission": 2.2, "fixed_dt": 1.0 / 60.0}


def say(line=""):
    LOG_LINES.append(line)
    print(line, flush=True)


def add(group, ident, ok, detail=""):
    CHECKS.append({"group": group, "id": ident, "ok": bool(ok), "detail": str(detail)[:500]})
    say("%s [%s] %s%s" % ("PASS" if ok else "FAIL", group, ident, (" - " + str(detail)[:320]) if detail != "" else ""))
    return bool(ok)


def guard(group, ident, fn):
    try:
        ok, detail = fn()
    except Exception as exc:  # noqa: BLE001
        ok, detail = False, "EXC %s: %s" % (type(exc).__name__, str(exc)[:260])
    return add(group, ident, ok, detail)


def sha256(path):
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for chunk in iter(lambda: f.read(1 << 20), b""):
            h.update(chunk)
    return h.hexdigest()


def png_size(path):
    with open(path, "rb") as f:
        head = f.read(24)
    if len(head) < 24 or head[:8] != b"\x89PNG\r\n\x1a\n" or head[12:16] != b"IHDR":
        return None
    return struct.unpack(">II", head[16:24])


def find_godot(explicit):
    cands = []
    if explicit:
        cands.append(explicit)
    if os.environ.get("GODOT_BIN"):
        cands.append(os.environ["GODOT_BIN"])
    for name in ("godot4", "godot", "godot4.8"):
        w = shutil.which(name)
        if w:
            cands.append(w)
    cands.append(str(Path.home() / "tools" / "godot48" / "Godot_v4.8-stable_linux.x86_64"))
    for c in cands:
        if c and Path(c).exists():
            return str(c)
    return None


def table_matches(actual, expected, prefix=""):
    problems = []
    if not isinstance(actual, dict):
        return [prefix + "<not a dict>"]
    for k, v in expected.items():
        if k not in actual:
            problems.append(prefix + k + ":missing")
        elif isinstance(v, dict):
            problems.extend(table_matches(actual[k], v, prefix + k + "."))
        elif isinstance(v, (int, float)):
            try:
                if abs(float(actual[k]) - float(v)) > 1e-5:
                    problems.append("%s%s=%r want %r" % (prefix, k, actual[k], v))
            except Exception:  # noqa: BLE001
                problems.append(prefix + k + ":not-numeric")
        elif actual[k] != v:
            problems.append("%s%s=%r want %r" % (prefix, k, actual[k], v))
    return problems


# ---------------------------------------------------------------------------- STATIC
def static_checks(cand):
    for rel in REQUIRED:
        add("STATIC", "file:" + rel, (cand / rel).is_file(), str(cand / rel))

    text = (cand / "project.godot").read_text(encoding="utf-8", errors="replace") if (cand / "project.godot").is_file() else ""
    shell = all([
        re.search(r"config_version\s*=\s*5", text) is not None,
        re.search(r'run/main_scene\s*=\s*"res://main\.tscn"', text) is not None,
        re.search(r"viewport_width\s*=\s*1280", text) is not None,
        re.search(r"viewport_height\s*=\s*720", text) is not None,
        "gl_compatibility" in text,
        "BRINEGLASS" in text,
    ])
    add("STATIC", "project.godot: v5, main scene, 1280x720, GL Compatibility, identity", shell, "")

    for rel, want in EXPECTED_SHA.items():
        p = cand / rel
        guard("STATIC", "sha256:" + rel, lambda p=p, want=want: (p.is_file() and sha256(p) == want, "canonical authored asset" if p.is_file() else "missing"))

    waves = None
    tuning = None
    try:
        waves = json.loads((cand / "data" / "waves.json").read_text(encoding="utf-8"))
        tuning = json.loads((cand / "data" / "tuning.json").read_text(encoding="utf-8"))
    except Exception as exc:  # noqa: BLE001
        add("STATIC", "data JSON parse", False, str(exc))

    if waves is not None:
        def wave_checks():
            problems = []
            ws = waves.get("waves", [])
            if waves.get("version") != 1 or not isinstance(ws, list) or len(ws) != 5:
                problems.append("need 5 waves at version 1")
            for i, w in enumerate(ws[:5]):
                if w.get("name") != WAVE_NAMES[i]:
                    problems.append("name[%d]=%r" % (i, w.get("name")))
                if not w.get("tagline"):
                    problems.append("tagline[%d]" % i)
                if bool(w.get("boss", False)) != (i == 4):
                    problems.append("boss flag[%d]" % i)
                got = Counter(s.get("kind") for s in w.get("spawns", []))
                if dict(got) != WAVE_COUNTS[i]:
                    problems.append("counts[%d]=%s" % (i, dict(got)))
                times = [float(s.get("at", -1)) for s in w.get("spawns", [])]
                if any(t < 0 for t in times) or any(times[j] < times[j - 1] for j in range(1, len(times))):
                    problems.append("non-chronological[%d]" % i)
                for s in w.get("spawns", []):
                    if s.get("kind") not in ENEMIES:
                        problems.append("unknown kind[%d]" % i)
                    if s.get("kind") == "undertow":
                        a = s.get("anchor", [0, 0])
                        if not (64 < a[0] < 1216 and 106 < a[1] < 668):
                            problems.append("boss anchor[%d]" % i)
            total = sum(len(w.get("spawns", [])) for w in ws[:4])
            if total != 60:
                problems.append("regular total=%d (want 60)" % total)
            return (not problems), "; ".join(problems[:6]) or "5 named waves, 60 regular spawns + Matriarch, chronological, exact kinds"
        guard("STATIC", "wave oracle re-derived: names, counts, order, boss anchor", wave_checks)

    if tuning is not None:
        def tuning_checks():
            problems = []
            if tuning.get("version") != 1:
                problems.append("version")
            problems += table_matches(tuning.get("player"), PLAYER, "player.")
            problems += table_matches(tuning.get("enemies"), ENEMIES, "enemies.")
            problems += table_matches(tuning.get("scoring"), SCORING, "scoring.")
            problems += table_matches(tuning.get("timing"), TIMING, "timing.")
            b = tuning.get("enemies", {}).get("undertow", {})
            try:
                if not (float(b["phase2_ring"]) > float(b["phase1_ring"]) and float(b["phase2_speed"]) > float(b["phase1_speed"]) and float(b["phase2_interval"]) < float(b["phase1_interval"]) and 0.40 < float(b["phase2_threshold"]) < 0.80):
                    problems.append("boss phase-2 escalation sanity")
                regular_hp = 5 * 34 + 3 * 30 + 6 * 34 + 3 * 58 + 3 * 30 + 10 * 34 + 4 * 58 + 5 * 30 + 11 * 34 + 5 * 58 + 5 * 30
                if regular_hp != 2264 or float(tuning["player"]["magazine"]) * float(tuning["player"]["shot_damage"]) <= 58.0:
                    problems.append("hp/clip sanity")
                if float(tuning["player"]["dash_invuln"]) <= float(tuning["player"]["dash_time"]) or float(tuning["player"]["pulse_radius"]) <= float(tuning["player"]["shield_reach"]):
                    problems.append("ability relationship sanity")
            except Exception as exc:  # noqa: BLE001
                problems.append("sanity EXC " + str(exc)[:80])
            return (not problems), "; ".join(problems[:8]) or "player x31, four enemy tables, scoring/timing exact; regular HP 2264, clip 144; phase 2 faster/larger ring"
        guard("STATIC", "balance oracle re-derived from independent constants", tuning_checks)

    def audio_checks():
        problems = []
        info = []
        for n in AUDIO_FILES:
            p = cand / "audio" / (n + ".wav")
            if not p.is_file():
                problems.append(n + ":missing")
                continue
            with wave.open(str(p), "rb") as w:
                sr, chn, sw, nframes = w.getframerate(), w.getnchannels(), w.getsampwidth(), w.getnframes()
                raw = w.readframes(nframes)
            dur = nframes / float(sr)
            samples = array("h")
            samples.frombytes(raw)
            if sys.byteorder != "little":
                samples.byteswap()
            peak = max((abs(v) for v in samples), default=0)
            info.append("%s %.2fs/%dpeak" % (n, dur, peak))
            if (sr, chn, sw) != (32000, 1, 2):
                problems.append(n + ":format")
            if abs(dur - WAV_DURATION[n]) > 0.003:
                problems.append("%s:dur %.4f" % (n, dur))
            if peak < 1000:
                problems.append(n + ":silent-ish peak %d" % peak)
        return (not problems), "; ".join(problems[:6]) or "9 original WAVs: 32kHz mono PCM16, exact durations, non-silent (%s ...)" % ", ".join(info[:3])
    guard("STATIC", "original audio headers/durations/non-silence", audio_checks)

    if cand.name == "reference" and (cand.parent / "renders").is_dir():
        def shipped_renders():
            shots = snapshots = sorted((cand.parent / "renders").glob("*.png"))
            names = {s.name for s in shots}
            bad = [s.name for s in shots if png_size(s) != (1280, 720) or s.stat().st_size < 60000]
            return (all(n in names for n in SHOT_NAMES) and len(shots) >= len(SHOT_NAMES) and not bad), "%d PNGs; bad=%s" % (len(shots), bad[:3])
        guard("STATIC", "shipped evidence renders: twelve 1280x720 PNGs", shipped_renders)


# ---------------------------------------------------------------------------- HARNESS
def run_harness(godot, cand, tmp, log_dir):
    ws = tmp / "candidate"
    ignore = shutil.ignore_patterns(".godot", "__pycache__", "*.pyc", "logs", "renders", "_vm", ".git")
    shutil.copytree(cand, ws, ignore=ignore)
    target = ws / "__verify_harness.gd"
    shutil.copyfile(HARNESS, target)
    out_json = tmp / "harness_out.json"
    cmd = [godot, "--headless", "--path", str(ws), "--script", str(target), "--", "--out=" + str(out_json)]
    say("HARNESS CMD: " + " ".join(cmd))
    try:
        proc = subprocess.run(cmd, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=300,
                              encoding="utf-8", errors="replace")
        output, code = proc.stdout or "", proc.returncode
    except subprocess.TimeoutExpired as exc:
        output, code = "HARNESS TIMEOUT after 300 s\n" + str(exc.stdout or ""), -9
    if log_dir:
        (log_dir / "harness.log").write_text(output, encoding="utf-8")
    say(output[-7000:])
    add("HARNESS", "godot headless exits 0 and writes structured report", code == 0 and out_json.is_file(), "exit=%s out_exists=%s" % (code, out_json.is_file()))
    if not out_json.is_file():
        add("HARNESS", "harness.completed", False, "no report (script error/timeout); see harness.log")
        return
    try:
        payload = json.loads(out_json.read_text(encoding="utf-8"))
    except Exception as exc:  # noqa: BLE001
        add("HARNESS", "harness.report_json", False, str(exc))
        return
    for c in payload.get("checks", []):
        add("HARNESS", str(c.get("id", "?")), bool(c.get("ok", False)), str(c.get("detail", "")))
    say("HARNESS SUMMARY: %s/%s checks ok" % (payload.get("ok"), payload.get("total")))


# ---------------------------------------------------------------------------- RENDER
def run_render(godot, cand, tmp, log_dir):
    global RENDER_SKIPPED
    xvfb = shutil.which("xvfb-run")
    if xvfb is None:
        RENDER_SKIPPED = True
        say("RENDER SKIPPED: xvfb-run not found on this host")
        return
    ws = tmp / "render_candidate"
    ignore = shutil.ignore_patterns(".godot", "__pycache__", "*.pyc", "logs", "renders", "_vm", ".git", "__verify_harness.gd")
    shutil.copytree(cand, ws, ignore=ignore)
    shots = tmp / "shots"
    shots.mkdir(exist_ok=True)
    cmd = [xvfb, "-a", "--server-args=-screen 0 1280x720x24", "env", "LIBGL_ALWAYS_SOFTWARE=1", godot,
           "--path", str(ws), "--rendering-method", "gl_compatibility", "--resolution", "1280x720",
           "--", "--capture-dir=" + str(shots), "--scenario=full"]
    say("RENDER CMD: " + " ".join(cmd))
    try:
        proc = subprocess.run(cmd, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=480,
                              encoding="utf-8", errors="replace")
        output, code = proc.stdout or "", proc.returncode
    except subprocess.TimeoutExpired as exc:
        output, code = "RENDER TIMEOUT after 480 s\n" + str(exc.stdout or ""), -9
    if log_dir:
        (log_dir / "render.log").write_text(output, encoding="utf-8")
    say(output[-9000:])
    add("RENDER", "real game exits 0 under Xvfb + llvmpipe", code == 0, "exit=%s" % code)
    bad = [x for x in ("SCRIPT ERROR", "Parse Error", "Failed to load script", "Invalid polygon data", "Invalid call", "Invalid access") if x in output]
    add("RENDER", "no GDScript parse/runtime/polygon errors in real run", not bad, "bad markers: %s" % bad)

    cap = {}
    for m in re.finditer(r"^CAPTURE (\S+) (\d+)x(\d+) err=(-?\d+) bytes=(\d+) state=(\w+) wave=(\d+) time=([0-9.]+) hp=([0-9.]+) shots=(\d+) blocks=(\d+) dashes=(\d+) pulses=(\d+)", output, re.M):
        cap[m.group(1)] = {"w": int(m.group(2)), "h": int(m.group(3)), "err": int(m.group(4)), "bytes": int(m.group(5)),
                           "state": m.group(6), "wave": int(m.group(7)), "time": float(m.group(8)), "hp": float(m.group(9)),
                           "shots": int(m.group(10)), "blocks": int(m.group(11)), "dashes": int(m.group(12)), "pulses": int(m.group(13))}
    add("RENDER", "twelve CAPTURE lines: 1280x720, err=0, expected states",
        all(n in cap and (cap[n]["w"], cap[n]["h"], cap[n]["err"]) == (1280, 720, 0) and cap[n]["state"] == SHOT_STATES[n] for n in SHOT_NAMES),
        "captured=%d names=%s" % (len(cap), sorted(cap)[:3]))

    sizes_ok, hashes, details = True, [], []
    for n in SHOT_NAMES:
        p = shots / n
        if not p.is_file():
            sizes_ok = False
            details.append(n + " missing")
            continue
        sz = p.stat().st_size
        dim = png_size(p)
        if dim != (1280, 720) or sz < 60000:
            sizes_ok = False
            details.append("%s dim=%s bytes=%d" % (n, dim, sz))
        hashes.append(sha256(p))
    add("RENDER", "twelve real PNG files: 1280x720, >60 KB each", sizes_ok, "; ".join(details[:3]) or "all sized")
    add("RENDER", "captured frames are distinct (>=11 unique SHA-256)", len(set(hashes)) >= 11, "distinct=%d of %d" % (len(set(hashes)), len(hashes)))

    stages = {m.group(1): m.group(0) for m in re.finditer(r"^CAPTURE_STAGE (\w+) ok=true.*$", output, re.M)}
    stage_names = ["first_swell", "reload", "aegis", "dash", "pulse", "boss_one", "boss_two", "victory", "retry_after_victory", "retry_after_failure"]
    add("RENDER", "all capture stages reached ok=true (including forced Aegis block and dash)",
        all(s in stages for s in stage_names) and "CAPTURE_STAGE idle_defeat status=defeat" in output,
        "ok_stages=%s" % sorted(stages))
    feature_ok = all([
        "04_aegis.png" in cap and cap["04_aegis.png"]["blocks"] >= 1,
        "05_tidal_dash.png" in cap and cap["05_tidal_dash.png"]["dashes"] >= 1,
        "06_sunburst.png" in cap and cap["06_sunburst.png"]["pulses"] >= 1,
        "06_sunburst.png" in cap and cap["06_sunburst.png"]["wave"] == 2,
        "07_boss_phase_one.png" in cap and cap["07_boss_phase_one.png"]["wave"] == 5,
        "08_boss_phase_two.png" in cap and cap["08_boss_phase_two.png"]["wave"] == 5,
    ])
    add("RENDER", "feature frames carry live evidence: Aegis block, dash, Sunburst, boss wave", feature_ok,
        "aegis=%s dash=%s pulse=%s" % (cap.get("04_aegis.png", {}).get("blocks"), cap.get("05_tidal_dash.png", {}).get("dashes"), cap.get("06_sunburst.png", {}).get("pulses")))

    idx = [output.find(s) for s in ("STATE title", "RUN_START seed=14977 from=title", "STATE victory", "RESTART from=victory", "RUN_START seed=14977 from=victory", "STATE defeat", "RESTART from=defeat", "RUN_START seed=14977 from=defeat")]
    add("RENDER", "state path title -> victory -> restart -> defeat -> restart in raw log", all(x >= 0 for x in idx) and idx == sorted(idx), str(idx))
    add("RENDER", "CAPTURE_DONE shots=12", "CAPTURE_DONE shots=12" in output, "")

    audio_loaded = {m.group(1) for m in re.finditer(r"^AUDIO_LOAD name=(\w+)", output, re.M)}
    audio_played = {m.group(1) for m in re.finditer(r"^AUDIO_PLAY name=(\w+)", output, re.M)}
    add("RENDER", "all 9 original WAVs loaded and actual play() reached for every cue", set(AUDIO_FILES) <= audio_loaded and set(AUDIO_FILES) <= audio_played,
        "loaded=%d played=%d missing_play=%s" % (len(audio_loaded), len(audio_played), sorted(set(AUDIO_FILES) - audio_played)))

    results = []
    for line in output.splitlines():
        if line.startswith("RESULT "):
            try:
                results.append(json.loads(line[len("RESULT "):]))
            except Exception:  # noqa: BLE001
                pass
    add("RENDER", "two structured settlement RESULT lines (victory then defeat)", len(results) >= 2 and results[0].get("outcome") == "victory" and results[-1].get("outcome") == "defeat",
        "found=%d outcomes=%s" % (len(results), [r.get("outcome") for r in results]))
    if len(results) >= 2:
        win, lose = results[0], results[-1]
        win_ok = all([
            bool(win.get("passed")) is True, win.get("outcome") == "victory", int(win.get("waves_cleared", 0)) == 5,
            int(win.get("boss_phase_reached", 0)) == 2, int(win.get("kills", 0)) >= 61,
            60.0 < float(win.get("time", 0.0)) < 180.0, float(win.get("damage_taken", 999.0)) < 100.0,
            int(win.get("reloads_completed", 0)) >= 20, int(win.get("pulses_used", 0)) >= 1,
            int(win.get("dashes_used", 0)) >= 1, int(win.get("shield_blocks", 0)) >= 1,
            int(win.get("shots_fired", 0)) > int(win.get("shots_hit", 0)) > 0,
            abs(float(win.get("accuracy", -1.0)) - float(win.get("shots_hit", 0)) / float(win.get("shots_fired", 1))) < 1e-6,
            0.50 < float(win.get("accuracy", 0.0)) <= 1.0, int(win.get("max_combo", 0)) >= 20,
            int(win.get("best_score", -1)) >= int(win.get("score", 0)), str(win.get("rank", "")) in ("S", "A", "B"),
            all(int(win.get("hostile_shots_fired", {}).get(k, 0)) > 0 for k in ("bolt", "mortar", "boss")),
        ])
        add("RENDER", "victory RESULT: five tides, both boss phases, all systems exercised, coherent settlement", win_ok,
            json.dumps({k: win.get(k) for k in ("passed", "score", "time", "kills", "accuracy", "max_combo", "waves_cleared", "boss_phase_reached", "dashes_used", "reloads_completed", "pulses_used", "shield_blocks", "best_score", "rank")}))
        lose_ok = all([
            lose.get("outcome") == "defeat", bool(lose.get("passed", True)) is False,
            int(lose.get("waves_cleared", -1)) == 0, int(lose.get("boss_phase_reached", -1)) == 0,
            5.0 < float(lose.get("time", 0.0)) < 40.0, float(lose.get("damage_taken", 0.0)) >= 100.0,
            int(lose.get("kills", 99)) <= 5, int(lose.get("pulses_used", 0)) == 0,
            int(lose.get("best_score", -1)) >= int(win.get("score", 0)), str(lose.get("rank", "")) in ("C", "D"),
            str(lose.get("outcome", "")) == "defeat",
        ])
        add("RENDER", "idle defeat RESULT: no waves cleared, full lethal damage, best record unchanged", lose_ok,
            json.dumps({k: lose.get(k) for k in ("passed", "score", "time", "kills", "damage_taken", "waves_cleared", "best_score", "rank", "outcome")}))
    else:
        add("RENDER", "victory RESULT valid", False, "missing results")
        add("RENDER", "idle defeat RESULT valid", False, "missing results")
    say("RENDER SUMMARY: captures=%d pngs=%d audio_loaded=%d audio_played=%d" % (len(cap), len(hashes), len(audio_loaded), len(audio_played)))


# ---------------------------------------------------------------------------- main
def main():
    global RENDER_SKIPPED
    ap = argparse.ArgumentParser(description="BRINEGLASS 14977 independent verifier")
    ap.add_argument("--candidate", required=True, help="candidate project directory (e.g. reference, starter, variants/...)")
    ap.add_argument("--godot", default=None, help="Godot 4.8 executable (or env GODOT_BIN)")
    ap.add_argument("--json", default=None, help="write the JSON report here")
    ap.add_argument("--log-dir", default=None, help="write harness.log / render.log / verify.log here")
    ap.add_argument("--skip-render", action="store_true", help="skip Xvfb render group (logic-only)")
    ap.add_argument("--keep-temp", action="store_true")
    args = ap.parse_args()
    started = time.strftime("%Y-%m-%dT%H:%M:%S")
    cand = Path(args.candidate).resolve()
    if not cand.is_dir():
        print("candidate directory not found: %s" % cand, file=sys.stderr)
        return 2
    log_dir = Path(args.log_dir).resolve() if args.log_dir else None
    if log_dir:
        log_dir.mkdir(parents=True, exist_ok=True)
    godot = find_godot(args.godot)
    say("BRINEGLASS 14977 verifier | candidate=%s | godot=%s" % (cand, godot))
    if godot is None or not HARNESS.is_file():
        print("verifier environment error: Godot binary or harness_core.gd missing", file=sys.stderr)
        return 2
    try:
        ver = subprocess.run([godot, "--version"], stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=30,
                             encoding="utf-8", errors="replace").stdout.strip()
    except Exception:  # noqa: BLE001
        ver = "unknown"
    say("godot version: " + ver)
    if not ver.startswith("4.8"):
        say("WARNING: validated against Godot 4.8; got " + ver)

    tmp = Path(tempfile.mkdtemp(prefix="brine14977_verify_"))
    try:
        static_checks(cand)
        run_harness(godot, cand, tmp, log_dir)
        if not args.skip_render:
            run_render(godot, cand, tmp, log_dir)
        else:
            RENDER_SKIPPED = True
            say("RENDER SKIPPED by --skip-render")
    finally:
        if not args.keep_temp:
            shutil.rmtree(tmp, ignore_errors=True)

    n_ok = sum(1 for c in CHECKS if c["ok"])
    fails = [c for c in CHECKS if not c["ok"]]
    groups = {}
    for c in CHECKS:
        g = groups.setdefault(c["group"], {"ok": 0, "total": 0})
        g["total"] += 1
        g["ok"] += 1 if c["ok"] else 0
    passed = len(fails) == 0 and n_ok > 0
    say("")
    say("VERIFY SUMMARY: %d/%d checks passed | groups=%s | render_skipped=%s | verdict=%s" % (
        n_ok, len(CHECKS), json.dumps(groups), RENDER_SKIPPED, "ACCEPT" if passed else "REJECT"))
    for f in fails[:30]:
        say("  FAILED %s: %s - %s" % (f["group"], f["id"], f["detail"]))
    report = {
        "verifier": "brineglass-14977-verifier/1", "candidate": str(cand), "godot": ver,
        "started": started, "generated_at": time.strftime("%Y-%m-%dT%H:%M:%S"),
        "passed": passed, "ok": n_ok, "total": len(CHECKS), "groups": groups,
        "render_skipped": RENDER_SKIPPED, "failed": [f["id"] for f in fails], "checks": CHECKS,
    }
    if args.json:
        p = Path(args.json)
        p.parent.mkdir(parents=True, exist_ok=True)
        p.write_text(json.dumps(report, ensure_ascii=False, indent=1), encoding="utf-8")
    if log_dir:
        (log_dir / "verify.log").write_text("\n".join(LOG_LINES) + "\n", encoding="utf-8")
    return 0 if passed else 1


if __name__ == "__main__":
    sys.exit(main())
