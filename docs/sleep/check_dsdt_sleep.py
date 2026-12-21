#!/usr/bin/env python3
"""Re-check the 2026-12-20 DSDT sleep evidence.

Usage: python docs/sleep/check_dsdt_sleep.py DSDT0000.bin [SSDT_dir]

Exits 0 when all checks pass, 1 otherwise.  No dependencies outside the stdlib.
"""
import hashlib
import pathlib
import sys

EXPECTED_SHA256 = "c9a78a5dc1a521dbc8bf0f636e0b07d785d181b52a37ee8b71a79e008238a931"
EXPECTED_LEN = 64170

CHECKS = [
    ("_PTS definition", b"\x14\x4e\x11_PTS\x01", 0xD6E),
    ("_WAK definition", b"\x14\x48\x66_WAK\x01", 0xFA3),
    ("GPRW definition", b"\x14\x35GPRW\x02", 0x1B4),
]


def main() -> int:
    if len(sys.argv) < 2:
        print(__doc__)
        return 2
    p = pathlib.Path(sys.argv[1])
    data = p.read_bytes()
    ok = True

    sha = hashlib.sha256(data).hexdigest()
    print(f"file: {p}  size={len(data)}  sha256={sha}")
    for label, want in (("size", EXPECTED_LEN), ("sha256", EXPECTED_SHA256)):
        got = len(data) if label == "size" else sha
        hit = got == want
        ok &= hit
        print(f"  {'PASS' if hit else 'FAIL'}: {label} == {want}")

    print(f"  table checksum: sum(bytes) % 256 = {sum(data) % 256}")

    for label, pat, off in CHECKS:
        pos = [i for i in range(len(data)) if data.startswith(pat, i)]
        hit = pos == [off]
        ok &= hit
        print(f"  {'PASS' if hit else 'FAIL'}: {label} at 0x{off:X} count={len(pos)} {pos[:4]}")

    for name, want in ((b"_PTS", 1), (b"_WAK", 1), (b"GPRW", 13), (b"XPRW", 0), (b"ZPTS", 0), (b"ZWAK", 0)):
        got = data.count(name)
        hit = got == want
        ok &= hit
        print(f"  {'PASS' if hit else 'FAIL'}: count({name.decode()}) = {got} (want {want})")

    if len(sys.argv) > 2:
        ssdt_hits = 0
        for f in sorted(pathlib.Path(sys.argv[2]).glob("SSDT*.bin")):
            d = f.read_bytes()
            for name in (b"_PTS", b"_WAK", b"GPRW", b"_S3"):
                ssdt_hits += d.count(name)
        hit = ssdt_hits == 0
        ok &= hit
        print(f"  {'PASS' if hit else 'FAIL'}: sleep symbols in SSDT dumps = {ssdt_hits} (want 0)")

    print("RESULT:", "PASS" if ok else "FAIL")
    return 0 if ok else 1


if __name__ == "__main__":
    raise SystemExit(main())