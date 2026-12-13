#!/usr/bin/env python3
"""HO-STRATA-022 AC-7 — kernel-share table from a rocprofv3 *_kernel_stats.csv.

Reads the stats CSV (columns Name, Calls, TotalDurationNs, AverageNs, Percentage,
MinNs, MaxNs, StdDev), prints a sorted table with calls, total_s, avg_ms,
%ksum (of summed GPU kernel time) and %wall (of the run's wall clock, given),
plus the k_mha_decode line called out — the number audit F-6 asks to re-measure
on the S21 kernel at 1024.  Pure post-processing of a committed capture; no
engine change.

Usage: kernel_share.py STATS.CSV WALL_S [LABEL]
"""
import csv
import sys

stats, wall = sys.argv[1], float(sys.argv[2])
label = sys.argv[3] if len(sys.argv) > 3 else ""
rows = []
with open(stats, newline="") as fh:
    for r in csv.DictReader(fh):
        rows.append((r["Name"], int(r["Calls"]), int(r["TotalDurationNs"])))
tot = sum(t for _, _, t in rows)
print(f"=== kernel share {label} ===")
print(f"wall {wall:.3f} s; summed GPU kernel time {tot/1e9:.3f} s = {100*tot/(wall*1e9):.1f} % of wall")
print(f"{'calls':>10} {'total_s':>10} {'avg_ms':>10} {'%ksum':>7} {'%wall':>7}  kernel")
for name, calls, t in sorted(rows, key=lambda x: -x[2]):
    short = name.replace("strata::deepseek::", "ds::").replace("(anonymous namespace)::", "")
    print(f"{calls:>10,} {t/1e9:>10.2f} {t/1e6/calls:>10.3f} {100*t/tot:>7.2f} {100*t/(wall*1e9):>7.2f}  {short}")
dec = [r for r in rows if "k_mha_decode" in r[0]]
if dec:
    _, c, t = dec[0]
    print(f"\nk_mha_decode share: {t/1e9:.3f} s = {100*t/tot:.2f} %ksum = {100*t/(wall*1e9):.2f} %wall "
          f"(calls {c:,}, avg {t/1e6/c:.3f} ms)  [HO-020 pre-021 reference: 842.531 s, 54.6 %wall]")
else:
    print("\nk_mha_decode: NOT PRESENT in stats")
