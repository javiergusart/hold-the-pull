"""Measure test suites or runtime events in one or two checkouts."""

import argparse
import os
from pathlib import Path
import re
from statistics import median
import subprocess
from time import perf_counter
from typing import NamedTuple


ENGINES = ("lua5.1", "luajit")


class EventSample(NamedTuple):
    events: int
    verified_work: str
    us_per_event: float


def commands(tree, workload):
    if workload == "full":
        return [["scripts/check.sh"]]
    help_text = subprocess.check_output(["scripts/check.sh", "--help"], cwd=tree, text=True)
    if "--lua ENGINE" in help_text:
        return [["scripts/check.sh", "--lua", workload]]
    # Before --lua, each revision listed its suites and proofs in two shell loops.
    script = (tree / "scripts/check.sh").read_text()
    suites = re.search(r"^\s*for suite in ([\w -]+); do$", script, re.MULTILINE)
    proofs = re.search(r"^\s*for proof in ([\w./ -]+); do$", script, re.MULTILINE)
    if not suites or not proofs:
        raise SystemExit(f"Cannot identify the legacy Lua workload in {tree}/scripts/check.sh")
    files = [f"tests/{name}.lua" for name in suites[1].split()] + proofs[1].split()
    return [[workload, path] for path in files]


def run_command(tree, command, *, env=None):
    run = subprocess.run(command, cwd=tree, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, env=env)
    if run.returncode:
        raise SystemExit(run.stdout.decode(errors="replace") or f"{command} failed")
    return run.stdout


def sample_runs(trees, samples, measure):
    runs = [(tree, []) for tree in trees]
    for sample in range(samples):
        for tree, results in (runs if sample % 2 == 0 else reversed(runs)):
            results.append(measure(tree))
    return runs


def format_timings(values, *, include_range=False):
    stats = (median(values), min(values), max(values)) if include_range else (median(values),)
    summary = "\t".join(f"{value:.4f}" for value in stats)
    samples = ",".join(f"{value:.4f}" for value in values)
    return f"{summary}\t{samples}"


def measure_suite(tree, steps):
    start = perf_counter()
    for command in steps:
        run_command(tree, command)
    return perf_counter() - start


def measure_events(tree, command, env):
    output = run_command(tree, command, env=env).decode()
    rows = {}
    for line in output.splitlines():
        if line.startswith(("#", "case\t")):
            continue
        try:
            case, events, timing, _, _, _, work = line.split("\t")
            if case in rows:
                raise ValueError(f"duplicate case {case}")
            rows[case] = EventSample(int(events), work, float(timing))
        except ValueError as error:
            raise SystemExit(f"{command[0]} in {tree}: invalid event benchmark row {line!r}: {error}") from None
    if not rows:
        raise SystemExit(f"{command[0]} in {tree}: no event benchmark rows")
    return rows


def benchmark_events(trees, engines, samples, count, case):
    script = Path(__file__).resolve().with_name("benchmark-events.lua")
    env = {**os.environ, "HTP_BENCH_FIXTURES": str(script.parents[1])}
    arguments = [script, str(count)]
    if case is not None:
        arguments.append(case)

    print("interpreter\tcheckout\tcase\tevents\tmedian_us_per_event\tmin_us_per_event\tmax_us_per_event"
          "\tsamples_us_per_event\tverified_work", flush=True)
    expected = None
    for engine in engines:
        command = [engine, *arguments]
        runs = sample_runs(trees, samples, lambda tree: measure_events(tree, command, env))
        for tree, results in runs:
            first = results[0]
            if expected is None:
                expected = {name: row.events for name, row in first.items()}
            for sample, rows in enumerate(results, start=1):
                actual = {name: row.events for name, row in rows.items()}
                if actual != expected:
                    raise SystemExit(f"{engine} in {tree}, sample {sample}: event workload differs\n"
                                     f"Expected {expected}\nGot {actual}")
                for name, row in rows.items():
                    if row.verified_work != first[name].verified_work:
                        raise SystemExit(f"{engine} in {tree}, sample {sample}: inconsistent work for {name}")
            for name, events in expected.items():
                timings = format_timings([rows[name].us_per_event for rows in results], include_range=True)
                print(f"{engine}\t{tree}\t{name}\t{events}\t{timings}\t{first[name].verified_work}", flush=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("trees", type=Path, nargs="+", metavar="CHECKOUT")
    parser.add_argument("--samples", type=int, default=5, help="fresh samples per checkout (default: 5)")
    parser.add_argument("--workload", choices=(*ENGINES, "full"), action="append",
                        help="select a suite workload or event interpreter (repeatable)")
    parser.add_argument("--events", action="store_true",
                        help="measure runtime events with the benchmark and fixtures from the driver's checkout")
    parser.add_argument("--event-count", type=int, help="even event count with --events (default: 4000)")
    parser.add_argument("--case", help="run one named case with --events")
    args = parser.parse_args()
    if len(args.trees) > 2 or args.samples < 1:
        parser.error("provide one or two checkouts and a positive sample count")
    if args.events:
        engines = args.workload or ENGINES
        if "full" in engines:
            parser.error("--events supports only the lua5.1 and luajit workloads")
        count = 4000 if args.event_count is None else args.event_count
        if count < 2 or count % 2:
            parser.error("--event-count must be a positive even integer")
        benchmark_events(args.trees, engines, args.samples, count, args.case)
        return
    if args.event_count is not None or args.case is not None:
        parser.error("--event-count and --case require --events")

    print("workload\tcheckout\tmedian_seconds\tsamples_seconds", flush=True)
    for workload in args.workload or (*ENGINES, "full"):
        steps = {tree: commands(tree, workload) for tree in args.trees}
        runs = sample_runs(args.trees, args.samples, lambda tree: measure_suite(tree, steps[tree]))
        for tree, results in runs:
            print(f"{workload}\t{tree}\t{format_timings(results)}", flush=True)


if __name__ == "__main__":
    main()
