#!/usr/bin/env python3
"""Switch CPU-specific OpenCore settings for the Lenovo Legion R7000 2020.

Usage:
    python3 tools/set-model.py <config.plist> --cpu 4600H [--dry-run]
    python3 tools/set-model.py <config.plist> --cpu 4800H [--dry-run]

Only two things in config.plist depend on the CPU:
  * the four Force cpuid_cores_per_package kernel patches (Kernel -> Patch);
    their Replace payload carries the physical core count (08 = 8-core
    4800H, 06 = 6-core 4600H);
  * NVRAM -> 4D1FDA02-38C7-4A6A-9CC6-4BCCA8B30102 -> revcpuname.

The file is edited as text, so formatting, comments and every other byte stay
unchanged. Both values must appear exactly once before they are replaced.
"""
import argparse
import sys

MACHINES = {
    "4800H": {
        "name": "AMD Ryzen 7 4800H",
        "replace": ("uAgAAAAA", "uggAAAAA", "uggAAACQ", "uggAAAA="),
    },
    "4600H": {
        "name": "AMD Ryzen 5 4600H",
        "replace": ("uAYAAAAA", "ugYAAAAA", "ugYAAACQ", "ugYAAAA="),
    },
}
ALL_NAMES = tuple(m["name"] for m in MACHINES.values())


def detect(text):
    hits = [cpu for cpu, m in MACHINES.items()
            if all(text.count(tok) == 1 for tok in m["replace"])]
    if len(hits) == 1:
        return hits[0]
    return None


def main(argv=None):
    ap = argparse.ArgumentParser(description="Switch CPU settings in config.plist")
    ap.add_argument("config", help="path to config.plist")
    ap.add_argument("--cpu", required=True, choices=sorted(MACHINES))
    ap.add_argument("--dry-run", action="store_true", help="report changes without writing")
    args = ap.parse_args(argv)

    with open(args.config, encoding="utf-8", newline="") as fh:
        text = fh.read()

    current = detect(text)
    if current is None:
        print("error: cannot detect the current core-count patches; expected the four "
              "Force cpuid_cores_per_package Replace payloads of 4800H or 4600H",
              file=sys.stderr)
        return 1

    want = MACHINES[args.cpu]
    out = text
    changes = []
    if current != args.cpu:
        for old, new in zip(MACHINES[current]["replace"], want["replace"]):
            out = out.replace(old, new)
            changes.append(f"patch {old} -> {new}")

    present = [n for n in ALL_NAMES if out.count(f"<string>{n}</string>")]
    if len(present) > 1:
        print("error: more than one revcpuname value is present: " + ", ".join(present),
              file=sys.stderr)
        return 1
    if present:
        old_name = present[0]
        if old_name != want["name"]:
            out = out.replace(f"<string>{old_name}</string>",
                              f"<string>{want['name']}</string>")
            changes.append(f"revcpuname {old_name} -> {want['name']}")
    else:
        print("error: no known revcpuname value found (expected " + " or ".join(ALL_NAMES) + ")",
              file=sys.stderr)
        return 1

    if not all(out.count(tok) == 1 for tok in want["replace"]) or \
       out.count(f"<string>{want['name']}</string>") != 1:
        print("error: result check failed; refusing to write", file=sys.stderr)
        return 1

    print(f"{args.config}: {current} -> {args.cpu}")
    if not changes:
        print("  already configured")
        return 0
    for line in changes:
        print("  " + line)
    if args.dry_run:
        print("  dry-run: not written")
        return 0
    with open(args.config, "w", encoding="utf-8", newline="") as fh:
        fh.write(out)
    print("  written")
    return 0


if __name__ == "__main__":
    sys.exit(main())
