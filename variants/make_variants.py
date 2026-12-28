#!/usr/bin/env python3
"""Build two single-defect regression candidates from reference/ (order 14977).

    python3 variants/make_variants.py

Creates:
  variants/no_reload/       try_reload() always refuses -> verifier must REJECT
  variants/phase_one_only/  Matriarch never enters phase II -> verifier must REJECT
The generated copies are intentionally excluded from the final zip and may be
removed at any time (this script is the reproducible source).
"""
import shutil
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
REF = ROOT / "reference"
VAR = ROOT / "variants"
IGNORE = shutil.ignore_patterns(".godot", "__pycache__", "*.pyc", ".git")


def make(name, old, new):
    dst = VAR / name
    if dst.exists():
        shutil.rmtree(dst)
    shutil.copytree(REF, dst, ignore=IGNORE)
    p = dst / "scripts" / "brine_core.gd"
    text = p.read_text(encoding="utf-8")
    if text.count(old) != 1:
        raise SystemExit("variant %s: expected exactly one match, got %d" % (name, text.count(old)))
    p.write_bytes(text.replace(old, new).encode("utf-8"))
    print("built", dst.relative_to(ROOT), "replacement_len", len(new))


def main():
    old_reload = ("\treloading = true\n\treload_left = reload_time\n\t_emit(\"reload_start\", {\"duration\": reload_time})\n\treturn true")
    new_reload = ("\t# REGRESSION (verifier sensitivity): manual reload disabled.\n\treturn false")
    make("no_reload", old_reload, new_reload)
    old_phase = "\tif int(e[\"phase\"]) == 1 and float(e[\"hp\"]) <= float(e[\"max_hp\"]) * float(sp[\"phase2_threshold\"]):"
    new_phase = "\tif int(e[\"phase\"]) == 1 and float(e[\"hp\"]) <= float(e[\"max_hp\"]) * -1.0:"
    make("phase_one_only", old_phase, new_phase)
    print("VARIANTS_READY (two single-defect candidates; not for packaging)")


if __name__ == "__main__":
    main()
