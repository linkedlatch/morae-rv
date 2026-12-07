#!/usr/bin/env python3
import csv
import sys
from pathlib import Path

import matplotlib

matplotlib.use("Agg")
import matplotlib.pyplot as plt

SERIES = ["#257de0", "#f47230", "#00b894", "#f2a600", "#ee7fac", "#008a17", "#6a4ce2", "#ec4647"]
TEXT = "#1f1f1f"
TEXT_2 = "#6b6b6b"
GRID = "#e6e6e6"

BENCH_METRICS = {"roi_time_us": "ROI time (us)", "roi_cpi": "ROI CPI"}
CORE_METRICS = {"area_um2": "Area (um2)", "fmax_mhz": "fmax (MHz)"}


def style(ax):
    for side in ("top", "right", "left"):
        ax.spines[side].set_visible(False)
    ax.spines["bottom"].set_color(GRID)
    ax.tick_params(colors=TEXT_2, length=0)
    ax.grid(axis="x", color=GRID, linewidth=0.8)
    ax.set_axisbelow(True)


def bars(ax, labels, series, title):
    n = len(series)
    height = 0.8 / n
    for i, (core, values) in enumerate(series.items()):
        y = [k + (i - (n - 1) / 2) * height for k in range(len(labels))]
        ax.barh(y, values, height=height * 0.9, color=SERIES[i], label=core)
    ax.set_yticks(range(len(labels)), labels, color=TEXT)
    ax.invert_yaxis()
    ax.set_title(title, loc="left", color=TEXT, fontsize=11)
    style(ax)
    if n > 1:
        ax.legend(frameon=False, labelcolor=TEXT, loc="lower right")


def main():
    if len(sys.argv) != 3:
        sys.exit("usage: plot.py <results.csv> <out dir>")
    rows = list(csv.DictReader(open(sys.argv[1])))
    out = Path(sys.argv[2])
    out.mkdir(parents=True, exist_ok=True)
    cores = list(dict.fromkeys(r["core"] for r in rows))
    benches = list(dict.fromkeys(r["bench"] for r in rows if r["bench"]))
    value = {(r["core"], r["bench"], r["metric"]): r["value"] for r in rows}
    tag = rows[0]["set"]

    for metric, title in BENCH_METRICS.items():
        series = {c: [float(value[c, b, metric]) for b in benches] for c in cores}
        fig, ax = plt.subplots(figsize=(7, 0.35 * len(benches) * max(1, len(cores) / 2) + 1))
        bars(ax, benches, series, f"{title}, set {tag}")
        fig.tight_layout()
        fig.savefig(out / f"{tag}_{metric}.png", dpi=150)
        plt.close(fig)

    fig, axes = plt.subplots(1, len(CORE_METRICS), figsize=(7, 0.4 * len(cores) + 1.2))
    for ax, (metric, title) in zip(axes, CORE_METRICS.items()):
        ax.barh(range(len(cores)), [float(value[c, "", metric]) for c in cores],
                height=0.6, color=SERIES[: len(cores)])
        ax.set_yticks(range(len(cores)), cores, color=TEXT)
        ax.invert_yaxis()
        ax.set_title(title, loc="left", color=TEXT, fontsize=11)
        style(ax)
    fig.tight_layout()
    fig.savefig(out / f"{tag}_cores.png", dpi=150)
    plt.close(fig)
    print(f"wrote plots to {out}")


if __name__ == "__main__":
    main()
