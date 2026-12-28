#!/usr/bin/env bash
# BRINEGLASS (order 14977) - full VM suite: headless tests + Xvfb/llvmpipe evidence.
# Requirements: bash, Godot 4.8 Linux binary, xvfb-run (Xvfb + Mesa llvmpipe), writable logs/ and renders/.
set -euo pipefail
cd "$(dirname "$0")/.."
G="${GODOT_BIN:-$HOME/tools/godot48/Godot_v4.8-stable_linux.x86_64}"
mkdir -p logs renders
echo "== Godot =="
"$G" --version
echo "== headless core tests =="
"$G" --headless --path reference --script "$PWD/tests/test_core.gd" 2>&1 | tee logs/test_core.log
echo "core_exit=${PIPESTATUS[0]}"
echo "== headless real-scene input tests =="
"$G" --headless --path reference --script "$PWD/tests/test_scene.gd" 2>&1 | tee logs/test_scene.log
echo "scene_exit=${PIPESTATUS[0]}"
echo "== starter headless smoke (expected: boots, no game) =="
set +e
timeout 30s "$G" --headless --path starter --quit-after 5 > logs/starter_smoke.log 2>&1
STARTER_EC=$?
set -e
echo "starter_smoke_exit=$STARTER_EC"
echo "== real renderer evidence: Xvfb + llvmpipe, real viewport capture =="
rm -f renders/*.png
set +e
timeout 280s xvfb-run -a --server-args="-screen 0 1280x720x24" env LIBGL_ALWAYS_SOFTWARE=1 "$G" --path reference --rendering-method gl_compatibility --resolution 1280x720 -- --capture-dir="$PWD/renders" --scenario=full > logs/capture_vm.log 2>&1
CAP=$?
set -e
echo "capture_exit=$CAP"
grep -E "^(CAPTURE|CAPTURE_STAGE|CAPTURE_DONE|STATE|RUN_START|RESTART|RESULT)|SCRIPT ERROR|Parse Error|Invalid call|Invalid polygon" logs/capture_vm.log || true
echo "png_count=$(ls renders/*.png 2>/dev/null | wc -l)"
echo "ALL_SUITE_DONE"
exit "$CAP"
