#!/usr/bin/env python3
"""Compare lumen_perf results with tests/perf/baselines.json (playbook 1.3).

Usage:
  perf_compare.py <results.json> <baselines.json>            check, exit 1 on >10% regression
  perf_compare.py <results.json> <baselines.json> --update   store results as this machine's baseline

<results.json> may be a comma-separated list (e.g. lumen_perf + ingest_bench
output); the files are merged and must name the same machine.

Baselines are kept per machine key (hardware model + architecture), because
timings from different machines are not comparable. A machine with no baseline
passes with a notice. Standard library only.
"""
import json
import sys

THRESHOLD = 0.10  # fail when slower than baseline by more than 10%


def main(argv):
    if len(argv) < 3:
        print(__doc__)
        return 2
    results_path, baselines_path = argv[1], argv[2]
    update = "--update" in argv[3:]
    results = {"machine": None, "results": {}}
    for path in results_path.split(","):
        with open(path) as f:
            part = json.load(f)
        if results["machine"] not in (None, part["machine"]):
            print(f"machine mismatch: {results['machine']} vs {part['machine']} in {path}")
            return 2
        results["machine"] = part["machine"]
        results["results"].update(part["results"])
    try:
        with open(baselines_path) as f:
            baselines = json.load(f)
    except FileNotFoundError:
        baselines = {}
    machine = results["machine"]
    current = results["results"]

    if update:
        baselines[machine] = current
        with open(baselines_path, "w") as f:
            json.dump(baselines, f, indent=2, sort_keys=True)
            f.write("\n")
        print(f"updated baseline for {machine} in {baselines_path}")
        return 0

    base = baselines.get(machine)
    print(f"{'operation':<28} {'baseline ms':>12} {'now ms':>10} {'change':>8}  result")
    if base is None:
        for op, ms in sorted(current.items()):
            print(f"{op:<28} {'-':>12} {ms:>10.3f} {'-':>8}  NO BASELINE")
        print(f"\nno baseline for machine '{machine}'; record one with: make perf-update CONFIRM=1")
        return 0
    failed = 0
    for op, ms in sorted(current.items()):
        if op not in base:
            print(f"{op:<28} {'-':>12} {ms:>10.3f} {'-':>8}  NEW")
            continue
        change = (ms - base[op]) / base[op] if base[op] > 0 else 0.0
        bad = change > THRESHOLD
        failed += bad
        print(f"{op:<28} {base[op]:>12.3f} {ms:>10.3f} {change:>+7.1%}  {'FAIL' if bad else 'ok'}")
    print(f"\n{failed} regression(s) over {THRESHOLD:.0%} on {machine}")
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
