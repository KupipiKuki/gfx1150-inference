#!/usr/bin/env python3
"""HO-STRATA-020 — per-position cost curve and k_mha_decode scaling from a
rocprofv3 kernel_trace CSV.

The engine runs one position at a time (ds_engine.cu:948) and calls
k_mha_decode exactly once per layer per position (ds_engine.cu:392) with
n_kv = pos + 1.  So 28 consecutive k_mha_decode dispatches delimit one
position, and their durations give the attention cost as a function of n_kv
with no modelling at all — just the measured dispatch duration.

Usage: per_position.py KERNEL_TRACE.CSV [N_LAYERS]
"""
import csv
import sys
from collections import defaultdict

kt = sys.argv[1]
NL = int(sys.argv[2]) if len(sys.argv) > 2 else 28

recs = []
with open(kt, newline="") as fh:
    for r in csv.DictReader(fh):
        if "k_mha_decode" in r["Kernel_Name"]:
            recs.append((int(r["Start_Timestamp"]), int(r["End_Timestamp"])))
recs.sort()
pos = len(recs) // NL
print(f"k_mha_decode dispatches: {len(recs)}   layers: {NL}   positions: {pos}")
print()
print("n_kv  attn_us(mean of 28)  attn_ms(sum of 28)   us_per_kv_element   all-kernel ms/pos")

# all-kernel busy time per position, using every dispatch
alld = []
with open(kt, newline="") as fh:
    for r in csv.DictReader(fh):
        alld.append((int(r["Start_Timestamp"]), int(r["End_Timestamp"])))
alld.sort()
first, last = alld[0][0], max(e for _, e in alld)
span = (last - first) / 1e9
print(f"(trace span {span:.3f} s / {pos} positions = {span/pos:.3f} s per position average)")
print()
print(f"{'n_kv':>5} {'mean_us':>9} {'sum_ms':>8} {'ns_per_kv':>10} {'us_per_kv':>10}")
rows = []
for p in range(pos):
    chunk = recs[p * NL:(p + 1) * NL]
    if len(chunk) < NL:
        break
    durs = [e - s for s, e in chunk]
    tot = sum(durs)
    nkv = p + 1
    rows.append((nkv, tot / NL / 1e3, tot / 1e6, tot / NL / nkv))
show = [r for i, r in enumerate(rows) if i < 6 or i % max(1, pos // 22) == 0 or i == len(rows) - 1]
for nkv, mean_us, sum_ms, ns_per_kv in show:
    print(f"{nkv:>5} {mean_us:>9.1f} {sum_ms:>8.3f} {ns_per_kv:>10.1f} {ns_per_kv/1000:>10.3f}")

# linear fit over the second half (skip warm-up), report slope + intercept
if len(rows) > 8:
    tail = rows[len(rows) // 2:]
    n = len(tail)
    sx = sum(r[0] for r in tail); sy = sum(r[1] for r in tail)
    sxx = sum(r[0] * r[0] for r in tail); sxy = sum(r[0] * r[1] for r in tail)
    slope = (n * sxy - sx * sy) / (n * sxx - sx * sx)
    icept = (sy - slope * sx) / n
    print()
    print(f"linear fit over n_kv in [{tail[0][0]}..{tail[-1][0]}]: "
          f"mean per-head duration = {icept:.1f} us + {slope:.3f} us per KV element")
    resid = [abs(r[1] - (icept + slope * r[0])) for r in tail]
    print(f"max abs residual = {max(resid):.1f} us (n={n})")
