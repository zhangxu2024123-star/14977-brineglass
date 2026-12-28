#!/usr/bin/env python3
"""Deterministic packager for order 14977 (BRINEGLASS: The Lanternbreach).

    python3 tools/package.py            # -> ../14977_brineglass_v1.zip + .sha256

- zip root is `14977/...`
- deterministic timestamps and sorted entry order
- excludes caches (.godot, __pycache__, *.pyc, *.tmp, _vm, .git), archives and the
  generated regression copies variants/no_reload, variants/phase_one_only.
- rewrites SHA256SUMS.txt (hash + two spaces + POSIX relative path) before packing
- never bundles the engine binary or touches any directory outside this order.
"""
import hashlib
import os
import sys
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT.parent / "14977_brineglass_v1.zip"
SKIP_DIRS = {".godot", "__pycache__", "_vm", ".git", ".pytest_cache"}
SKIP_VARIANT_DIRS = {ROOT / "variants" / "no_reload", ROOT / "variants" / "phase_one_only"}
SKIP_SUFFIX = {".pyc", ".pyo", ".tmp", ".zip", ".tgz", ".tar", ".part"}
FIXED_TIME = (2026, 12, 28, 21, 55, 0)


def sha256_bytes(b):
    return hashlib.sha256(b).hexdigest()


def sha256_file(p):
    h = hashlib.sha256()
    with open(p, "rb") as f:
        for chunk in iter(lambda: f.read(1 << 20), b""):
            h.update(chunk)
    return h.hexdigest()


def included_files():
    out = []
    for dirpath, dirnames, filenames in os.walk(ROOT):
        d = Path(dirpath)
        dirnames[:] = sorted(n for n in dirnames if n not in SKIP_DIRS and (d / n) not in SKIP_VARIANT_DIRS)
        for n in sorted(filenames):
            p = d / n
            if p.suffix.lower() in SKIP_SUFFIX:
                continue
            if p.name == "SHA256SUMS.txt":
                continue
            out.append(p)
    return sorted(out, key=lambda p: p.relative_to(ROOT).as_posix())


def write_sums(files):
    lines = ["%s  %s" % (sha256_file(p), p.relative_to(ROOT).as_posix()) for p in files]
    (ROOT / "SHA256SUMS.txt").write_bytes(("\n".join(lines) + "\n").encode("utf-8"))
    return len(lines)


def build_zip(all_files):
    if OUT.exists():
        OUT.unlink()
    with zipfile.ZipFile(str(OUT), "w", compression=zipfile.ZIP_DEFLATED, compresslevel=9) as zf:
        for p in all_files:
            rel = "14977/" + p.relative_to(ROOT).as_posix()
            zi = zipfile.ZipInfo(rel, date_time=FIXED_TIME)
            zi.compress_type = zipfile.ZIP_DEFLATED
            zi.external_attr = (0o644 & 0xFFFF) << 16
            zi.create_system = 3
            zf.writestr(zi, p.read_bytes(), compresslevel=9)
    return OUT


def main():
    files = included_files()
    n = write_sums(files)
    files = files + [ROOT / "SHA256SUMS.txt"]
    files = sorted(files, key=lambda p: p.relative_to(ROOT).as_posix())
    z = build_zip(files)
    zsha = sha256_file(z)
    (Path(str(z) + ".sha256")).write_bytes(("%s  %s\n" % (zsha, z.name)).encode("utf-8"))
    with zipfile.ZipFile(str(z)) as zf:
        names = zf.namelist()
        bad = [x for x in names if any(s in x for s in (".godot/", "__pycache__", "_vm/", "variants/no_reload/", "variants/phase_one_only/", ".git/"))]
        top = {x.split("/")[0] for x in names}
        # verify stored bytes for every member
        corrupt = []
        for zi in zf.infolist():
            rel = zi.filename.split("/", 1)[1]
            if sha256_bytes(zf.read(zi)) != sha256_file(ROOT / rel):
                corrupt.append(rel)
        print("SHA256SUMS entries:", n, "(plus SHA256SUMS itself -> packed", len(files), "files)")
        print("ZIP:", z, "bytes:", z.stat().st_size, "entries:", len(names), "top:", sorted(top))
        print("ZIP_SHA256:", zsha)
        print("FORBIDDEN_ENTRIES:", bad[:5], "count", len(bad))
        print("CORRUPT_MEMBERS:", corrupt[:5], "count", len(corrupt))
        assert not bad, "forbidden entries in zip"
        assert not corrupt, "zip member mismatch"
        assert top == {"14977"}
        assert len(names) == len(files)
        assert sha256_file(z) == zsha
        print("PACKAGE_OK")


if __name__ == "__main__":
    main()
