#!/usr/bin/env python3
"""BRINEGLASS (14977) original-asset generator.

No samples, loops, fonts or images are downloaded.  This script authors the
canonical wave/tuning JSON and synthesises every WAV from arithmetic only.
Run from the package root:  python3 tools/build_assets.py
"""
import json
import math
import random
import struct
import wave
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
REF = ROOT / "reference"
SR = 32000

TUNING = {
    "version": 1,
    "player": {
        "max_hp": 100.0, "move_speed": 235.0, "radius": 15.0,
        "fire_interval": 0.15, "shot_damage": 18.0, "shot_speed": 900.0,
        "shot_life": 1.15, "magazine": 8, "reload_time": 1.15,
        "dash_speed": 800.0, "dash_time": 0.16, "dash_invuln": 0.24,
        "dash_cooldown": 1.15, "shield_move_factor": 0.62,
        "shield_damage_factor": 0.25, "shield_ward_drain": 26.0,
        "shield_block_cost": 6.0, "shield_contact_cost": 8.0,
        "ward_max": 100.0, "ward_regen": 18.0, "ward_regen_delay": 0.75,
        "shield_arc_dot": 0.10, "shield_reach": 48.0,
        "shield_half_angle": 1.12,
        "pulse_max": 100.0, "pulse_kill_gain": 14.0,
        "pulse_radius": 245.0, "pulse_damage": 48.0,
        "combo_window": 4.5, "hurt_invuln": 0.32, "wave_heal": 12.0
    },
    "enemies": {
        "drowner": {
            "hp": 34.0, "speed": 96.0, "radius": 16.0, "contact": 9.0,
            "score": 100.0, "spawn_time": 0.7
        },
        "tidecaller": {
            "hp": 30.0, "speed": 72.0, "radius": 15.0, "contact": 7.0,
            "score": 150.0, "spawn_time": 0.85, "fire_interval": 1.65,
            "shot_speed": 300.0, "shot_damage": 10.0, "bolt_radius": 5.0,
            "preferred_min": 210.0, "preferred_max": 345.0, "shoot_range": 560.0
        },
        "bombard": {
            "hp": 58.0, "speed": 52.0, "radius": 21.0, "contact": 11.0,
            "score": 220.0, "spawn_time": 1.0, "fire_interval": 2.35,
            "shot_speed": 230.0, "shot_damage": 11.0, "mortar_radius": 7.0,
            "fan_half_angle": 0.25, "shoot_range": 620.0,
            "preferred_min": 190.0, "preferred_max": 300.0
        },
        "undertow": {
            "hp": 1100.0, "speed": 42.0, "radius": 46.0, "contact": 18.0,
            "score": 2500.0, "spawn_time": 1.4,
            "phase2_threshold": 0.60, "phase2_speed_mult": 1.22,
            "phase1_ring": 12, "phase1_speed": 205.0,
            "phase1_interval": 2.25, "phase1_damage": 12.0,
            "phase2_ring": 16, "phase2_speed": 235.0,
            "phase2_interval": 1.72, "phase2_damage": 12.0,
            "boss_shot_radius": 7.0, "boss_shot_life": 5.0,
            "phase1_summon_interval": 8.5, "phase2_summon_interval": 6.0,
            "summon_radius": 78.0, "preferred_min": 220.0, "preferred_max": 330.0
        }
    },
    "scoring": {"combo_step": 5, "combo_max_tier": 4, "wave_clear_base": 250},
    "timing": {"first_intermission": 1.5, "wave_intermission": 2.2,
               "fixed_dt": 0.0166666666666667}
}


def schedule(rows):
    return [{"at": t, "kind": k} for k, t in rows]


def build_waves():
    waves = []
    waves.append({
        "name": "FIRST SWELL", "tagline": "They remember the light.",
        "boss": False,
        "spawns": schedule([
            ("drowner", 0.0), ("drowner", 0.6), ("drowner", 1.2),
            ("drowner", 1.8), ("drowner", 2.4),
            ("tidecaller", 1.8), ("tidecaller", 5.0), ("tidecaller", 8.2),
        ]),
    })
    waves.append({
        "name": "CROSSWATER", "tagline": "The bells answer from below.",
        "boss": False,
        "spawns": schedule([
            ("drowner", 0.0), ("drowner", 0.7), ("drowner", 1.4),
            ("drowner", 2.1), ("drowner", 2.8), ("drowner", 3.5),
            ("bombard", 1.8), ("bombard", 5.5), ("bombard", 9.0),
            ("tidecaller", 2.8), ("tidecaller", 6.5), ("tidecaller", 10.0),
        ]),
    })
    waves.append({
        "name": "THE BELLSTORM", "tagline": "Do not let the chorus close.",
        "boss": False,
        "spawns": schedule([
            ("drowner", 0.0), ("drowner", 0.5), ("drowner", 1.0),
            ("drowner", 1.5), ("drowner", 2.0), ("drowner", 2.5),
            ("drowner", 3.0), ("drowner", 3.5),
            ("bombard", 1.6), ("bombard", 4.3), ("bombard", 7.0), ("bombard", 9.7),
            ("tidecaller", 2.4), ("tidecaller", 5.1), ("tidecaller", 7.8),
            ("tidecaller", 10.5), ("tidecaller", 13.2),
            ("drowner", 7.8), ("drowner", 8.5),
        ]),
    })
    waves.append({
        "name": "REEFBREAK", "tagline": "The reef opens its thousand eyes.",
        "boss": False,
        "spawns": schedule([
            ("drowner", 0.0), ("drowner", 0.45), ("drowner", 0.9),
            ("drowner", 1.35), ("drowner", 1.8), ("drowner", 2.25),
            ("drowner", 2.7), ("drowner", 3.15),
            ("drowner", 8.0), ("drowner", 9.0), ("drowner", 10.0),
            ("bombard", 1.5), ("bombard", 3.5), ("bombard", 5.5),
            ("bombard", 7.5), ("bombard", 9.5),
            ("tidecaller", 2.0), ("tidecaller", 5.0), ("tidecaller", 8.0),
            ("tidecaller", 11.0), ("tidecaller", 14.0),
        ]),
    })
    waves.append({
        "name": "THE UNDERTOW MATRIARCH", "tagline": "Kill the tide at its root.",
        "boss": True,
        "spawns": [{"at": 0.6, "kind": "undertow", "anchor": [640, 240]}],
    })
    return waves


def write_json(path, obj):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes((json.dumps(obj, ensure_ascii=False, indent=2) + "\n").encode("utf-8"))


def synth(name, dur, fn):
    n = int(SR * dur)
    rnd = random.Random(14977 + sum(ord(c) for c in name))
    data = []
    peak = 0.0
    for i in range(n):
        t = i / SR
        v = fn(t, dur, i, n, rnd)
        # gentle 5 ms fade-in and 18 ms fade-out stops clicks at buffer edges
        env = min(1.0, t / 0.005, (dur - t) / 0.018)
        v *= max(0.0, env)
        data.append(v)
        peak = max(peak, abs(v))
    scale = 0.82 / peak if peak > 0 else 1.0
    pcm = b"".join(struct.pack("<h", max(-32767, min(32767, int(v * scale * 32767)))) for v in data)
    out = REF / "audio" / (name + ".wav")
    out.parent.mkdir(parents=True, exist_ok=True)
    with wave.open(str(out), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(pcm)
    return out


def build_audio():
    tau = math.tau
    def shot(t, d, i, n, rnd):
        phase = tau * (860.0 * t - 1700.0 * t * t)
        return 0.65 * math.sin(phase) * math.exp(-t * 28.0) + 0.18 * (rnd.random() * 2 - 1) * math.exp(-t * 65.0)
    def hit(t, d, i, n, rnd):
        return (0.45 * math.sin(tau * 225.0 * t) + 0.35 * (rnd.random() * 2 - 1)) * math.exp(-t * 48.0)
    def hurt(t, d, i, n, rnd):
        f = 175.0 - 240.0 * t
        return (0.62 * math.sin(tau * f * t) + 0.2 * math.sin(tau * 2.01 * f * t)) * math.exp(-t * 7.0)
    def reload(t, d, i, n, rnd):
        v = 0.0
        for at, freq, amp in ((0.035, 520.0, 0.7), (0.20, 390.0, 0.55), (0.31, 740.0, 0.5)):
            dt = t - at
            if dt >= 0:
                v += amp * math.sin(tau * freq * dt) * math.exp(-dt * 38.0)
        return v
    def dash(t, d, i, n, rnd):
        f = 180.0 + 1900.0 * t
        return 0.42 * (rnd.random() * 2 - 1) * math.exp(-t * 17.0) + 0.22 * math.sin(tau * f * t) * math.sin(math.pi * t / d)
    def pulse(t, d, i, n, rnd):
        v = 0.0
        for ratio, amp, dec in ((1.0, 0.5, 5.5), (1.502, 0.28, 7.0), (2.01, 0.22, 9.5), (2.99, 0.12, 12.0)):
            v += amp * math.sin(tau * 330.0 * ratio * t) * math.exp(-t * dec)
        return v
    def boss_phase(t, d, i, n, rnd):
        gl = 0.78 + 0.12 * math.sin(tau * 3.0 * t)
        return gl * (0.5 * math.sin(tau * 58.0 * t) + 0.28 * math.sin(tau * 87.1 * t) + 0.16 * math.sin(tau * 116.0 * t))
    def victory(t, d, i, n, rnd):
        v = 0.0
        for j, (freq, at) in enumerate(((392.0, 0.0), (523.3, 0.12), (659.3, 0.24), (784.0, 0.36), (1046.5, 0.48))):
            dt = t - at
            if dt >= 0:
                v += 0.28 * (math.sin(tau * freq * dt) + 0.28 * math.sin(tau * freq * 2.0 * dt)) * math.exp(-dt * 3.0)
        return v
    def defeat(t, d, i, n, rnd):
        f = 196.0 * math.exp(-t * 0.55)
        return (0.45 * math.sin(tau * f * t) + 0.25 * math.sin(tau * f * 1.5 * t)) * math.exp(-t * 1.4)
    specs = [("shot", 0.12, shot), ("hit", 0.09, hit), ("hurt", 0.26, hurt),
             ("reload", 0.43, reload), ("dash", 0.20, dash), ("pulse", 0.60, pulse),
             ("boss_phase", 0.95, boss_phase), ("victory", 1.35, victory), ("defeat", 1.30, defeat)]
    lines = ["BRINEGLASS order 14977 - synthetic sound provenance",
             "Generator: tools/build_assets.py (Python stdlib wave/math only)",
             "Format: 32000 Hz, mono, signed PCM16, original additive/subtractive synthesis", ""]
    for name, dur, fn in specs:
        p = synth(name, dur, fn)
        lines.append("%s.wav  %.3fs  %d bytes" % (name, dur, p.stat().st_size))
    (REF / "audio" / "PROVENANCE.txt").write_bytes(("\n".join(lines) + "\n").encode("utf-8"))


def main():
    waves = build_waves()
    # The director drains a chronological queue. Keep the authored file strictly
    # ascending by time (Python's stable sort preserves the authored tie order).
    for w in waves:
        w["spawns"].sort(key=lambda s: s["at"])
    write_json(REF / "data" / "tuning.json", TUNING)
    write_json(REF / "data" / "waves.json", {"version": 1, "waves": waves})
    build_audio()
    # starter keeps the same authored data and audio, but has no finished logic
    for sub in ("data", "audio"):
        (ROOT / "starter" / sub).mkdir(parents=True, exist_ok=True)
    for name in ("tuning.json", "waves.json"):
        (ROOT / "starter" / "data" / name).write_bytes((REF / "data" / name).read_bytes())
    for wav in (REF / "audio").glob("*.wav"):
        (ROOT / "starter" / "audio" / wav.name).write_bytes(wav.read_bytes())
    (ROOT / "starter" / "audio" / "PROVENANCE.txt").write_bytes((REF / "audio" / "PROVENANCE.txt").read_bytes())
    total = sum(len(w["spawns"]) for w in waves[:4])
    print("waves=%d regular_spawns=%d boss_spawns=%d audio=%d" % (
        len(waves), total, len(waves[4]["spawns"]), len(list((REF / "audio").glob("*.wav")))))
    for i, w in enumerate(waves):
        kinds = {}
        for s in w["spawns"]:
            kinds[s["kind"]] = kinds.get(s["kind"], 0) + 1
        print("wave%d %s %s" % (i + 1, w["name"], kinds))


if __name__ == "__main__":
    main()
