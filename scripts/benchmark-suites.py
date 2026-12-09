"""Measure complete test runs in one or two revisions, alternating their order."""

import argparse
from pathlib import Path
from statistics import median
import subprocess
from time import perf_counter


# Older snapshots predate check.sh --lua. This is their complete Lua workload.
OLD_SUITES = (
    "run", "drink-alert", "break-finish", "roster-security", "thank-buffers-security",
    "fortitude", "whats-new", "proofs/warning", "proofs/check",
)


def commands(tree, workload):
    if workload == "full":
        return [["scripts/check.sh"]]
    help_text = subprocess.check_output(["scripts/check.sh", "--help"], cwd=tree, text=True)
    if "--lua ENGINE" in help_text:
        return [["scripts/check.sh", "--lua", workload]]
    return [[workload, f"tests/{suite}.lua"] for suite in OLD_SUITES]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("trees", type=Path, nargs="+", metavar="CHECKOUT")
    parser.add_argument("--samples", type=int, default=5)
    parser.add_argument("--workload", choices=("lua5.1", "luajit", "full"), action="append")
    args = parser.parse_args()
    if len(args.trees) > 2 or args.samples < 1:
        parser.error("provide one or two checkouts and a positive sample count")

    print("workload\tcheckout\tmedian_seconds\tsamples_seconds", flush=True)
    for workload in args.workload or ("lua5.1", "luajit", "full"):
        runs = [(tree, commands(tree, workload), []) for tree in args.trees]
        for sample in range(args.samples):
            for tree, steps, results in (runs if sample % 2 == 0 else reversed(runs)):
                start = perf_counter()
                for command in steps:
                    run = subprocess.run(command, cwd=tree, stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
                    if run.returncode:
                        raise SystemExit(run.stdout.decode(errors="replace") or f"{command} failed")
                results.append(perf_counter() - start)
        for tree, _, results in runs:
            values = ",".join(f"{value:.4f}" for value in results)
            print(f"{workload}\t{tree}\t{median(results):.4f}\t{values}", flush=True)


if __name__ == "__main__":
    main()
