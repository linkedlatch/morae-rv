#!/usr/bin/env python3
import argparse
import csv
import hashlib
import json
import subprocess
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

COLUMNS = ["set", "march", "cflags", "core", "params", "bench", "metric", "value",
           "git", "dirty", "bin_sha", "tools"]


def run(*cmd):
    return subprocess.run(cmd, check=True, text=True, capture_output=True).stdout


def make(*args):
    return run("make", "-s", *args)


def var(name, core):
    return make(f"CORE={core}", f"print-{name}").strip()


def tools():
    first = lambda *cmd: run(*cmd).splitlines()[0]
    return "; ".join([
        first("verilator", "--version").split(" rev")[0],
        first(var("CC", "single_cycle"), "--version"),
        first("yosys", "-V").split(" (")[0],
        "OpenSTA " + first(var("STA", "single_cycle"), "-version"),
    ])


def sha(path):
    return hashlib.sha256(Path(path).read_bytes()).hexdigest()[:16]


def bench_stats(core, bench):
    make(f"CORE={core}", "stats", f"TEST=bench/{bench}")
    return json.loads(Path(f"{var('SW_DIR', core)}/bench/{bench}.{core}.json").read_text())


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--cores", nargs="+", default=["single_cycle"])
    ap.add_argument("--set", default="A")
    ap.add_argument("-o", "--out", default=None)
    ap.add_argument("-j", "--jobs", type=int, default=8)
    args = ap.parse_args()

    march = var("BENCH_MARCH", "single_cycle")
    cflags = var("BENCH_CFLAGS", "single_cycle")
    benches = var("BENCHES", "single_cycle").split()
    git_rev = run("git", "rev-parse", "--short", "HEAD").strip()
    dirty = int(bool(run("git", "status", "--porcelain", "--untracked-files=no").strip()))
    common = {"set": args.set, "march": march, "cflags": cflags, "params": var("VARIANT", "single_cycle"),
              "git": git_rev, "dirty": dirty, "tools": tools()}

    rows = []
    for core in args.cores:
        make(f"CORE={core}", "synth")
        syn_dir = Path(var("SYN_DIR", core))
        timing = json.loads((syn_dir / "timing.json").read_text())
        area = next(iter(json.loads((syn_dir / "area.json").read_text())["modules"].values()))
        fmax = timing["fmax_mhz"]
        core_metrics = {
            "area_um2": area["area"],
            "cells": area["num_cells"],
            "fmax_mhz": fmax,
            "crit_delay_ns": timing["delay_ns"],
            "crit_start": timing["startpoint"],
            "crit_end": timing["endpoint"],
        }
        for metric, value in core_metrics.items():
            rows.append({**common, "core": core, "bench": "", "metric": metric, "value": value,
                         "bin_sha": ""})

        make(f"CORE={core}", var("SIM", core), *var("BENCH_HEXES", core).split())
        with ThreadPoolExecutor(args.jobs) as pool:
            results = list(pool.map(lambda b: bench_stats(core, b), benches))

        print(f"core {core}: area {area['area']:.0f} um2, fmax {fmax:.1f} MHz, "
              f"critical path {timing['startpoint']} -> {timing['endpoint']}")
        print()
        print("| bench | ROI instret | ROI cycles | CPI | time (us) |")
        print("|---|---:|---:|---:|---:|")
        for bench, stats in zip(benches, results):
            roi = stats["roi"]
            time_us = roi["cycles"] / fmax
            metrics = {
                "cycles": stats["cycles"],
                "instret": stats["instret"],
                "cpi": stats["cpi"],
                "roi_cycles": roi["cycles"],
                "roi_instret": roi["instret"],
                "roi_cpi": roi["cpi"],
                "roi_time_us": round(time_us, 3),
            }
            bin_sha = sha(f"{var('SW_DIR', core)}/bench/{bench}.elf")
            for metric, value in metrics.items():
                rows.append({**common, "core": core, "bench": bench, "metric": metric,
                             "value": value, "bin_sha": bin_sha})
            print(f"| {bench} | {roi['instret']} | {roi['cycles']} | {roi['cpi']:.3f} | {time_us:.1f} |")
        print()

    out = Path(args.out or f"results/{args.set}.csv")
    out.parent.mkdir(exist_ok=True)
    with out.open("w", newline="") as f:
        writer = csv.DictWriter(f, fieldnames=COLUMNS)
        writer.writeheader()
        writer.writerows(rows)
    print(f"wrote {out} ({len(rows)} rows)")


if __name__ == "__main__":
    main()
