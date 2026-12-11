#!/usr/bin/env python3
"""HO-STRATA-020 — per-position cost curve and k_mha_decode scaling from a
rocprofv3 kernel_trace CSV.

The engine runs one position at a time (ds_engine.cu:948) and calls
k_mha_decode exactly once per layer per position (ds_engine.cu:392) with
n_kv = pos + 1.  So 28 consecutive k_mha_decode dispatches delimit one
position, and their durations give the attention cost as a function of n_kv
with no modelling at all — just the measured dispatch duration.

Because the cost is NOT one straight line across the full range, this script
LOCATES the knee instead of assuming a slope: it takes the mean cost per KV
element over the first quarter of the range, finds the first n_kv where the cost
stays above 1.5x that mean, and reports both regime means plus the K/V footprint
at the knee (derived from the source's cache layout: n_kv x n_embd x 4 B per
tensor, K and V — ds_engine.cu:319-320, 364-365).

Usage: per_position.py KERNEL_TRACE.CSV [N_LAYERS] [N_EMBD]
"""
import csv
import sys

kt = sys.argv[1]
NL = int(sys.argv[2]) if len(sys.argv) > 2 else 28
NED = int(sys.argv[3]) if len(sys.argv) > 3 else 2048

recs = []
alld = []
with open(kt, newline="") as fh:
    for r in csv.DictReader(fh):
        a, b = int(r["Start_Timestamp"]), int(r["End_Timestamp"])
        alld.append((a, b))
        if "k_mha_decode" in r["Kernel_Name"]:
            recs.append((a, b))
recs.sort()
pos = len(recs) // NL
alld.sort()
span = (max(e for _, e in alld) - alld[0][0]) / 1e9
print(f"k_mha_decode dispatches: {len(recs)}   layers: {NL}   positions: {pos}")
print(f"(trace span {span:.3f} s / {pos} positions = {span/pos:.3f} s per position average)")
print()
print(f"{'n_kv':>5} {'mean_us':>9} {'sum_ms':>9} {'us_per_kv':>10}")

rows = []
for p in range(pos):
    chunk = recs[p * NL:(p + 1) * NL]
    if len(chunk) < NL:
        break
    tot = sum(e - s for s, e in chunk)
    nkv = p + 1
    rows.append((nkv, tot / NL / 1e3, tot / 1e6, tot / NL / nkv / 1000.0))
for i, r in enumerate(rows):
    if i < 6 or i % max(1, pos // 26) == 0 or i == len(rows) - 1:
        print(f"{r[0]:>5} {r[1]:>9.1f} {r[2]:>9.3f} {r[3]:>10.3f}")

low = [r for r in rows if r[0] <= max(8, len(rows) // 4)]
lmean = sum(r[3] for r in low) / len(low)
knee = None
for idx, r in enumerate(rows):
    if r[3] > 1.5 * lmean:
        ahead = rows[idx + 1:idx + 6]
        if ahead and all(x[3] > 1.25 * lmean for x in ahead):
            knee = r[0]
            break
lo = [r for r in rows if (knee is None or r[0] < knee)]
hi = [r for r in rows if knee is not None and r[0] >= knee + 40]

print()
print("=" * 78)
print("TWO-REGIME FIT of attention cost per KV element (measured, no extrapolation)")
print("=" * 78)
print(f"  low  regime n_kv 1..{lo[-1][0]:>5}: mean {sum(r[3] for r in lo)/len(lo):6.2f} us/element "
      f"(min {min(r[3] for r in lo):.2f}, max {max(r[3] for r in lo):.2f}, n={len(lo)})")
if hi:
    hmean = sum(r[3] for r in hi) / len(hi)
    lmean_lo = sum(r[3] for r in lo) / len(lo)
    print(f"  high regime n_kv {hi[0][0]}..{hi[-1][0]:>4}: mean {hmean:6.2f} us/element "
          f"(min {min(r[3] for r in hi):.2f}, max {max(r[3] for r in hi):.2f}, n={len(hi)})")
    print(f"  knee (first sustained >1.5x the low-regime mean): n_kv ~ {knee}")
    print(f"  cost step at the knee: {hmean/lmean_lo:.2f}x more per KV element above it")
    kb = knee * NED * 4
    print(f"  footprint at the knee: K = {knee} x {NED} x 4 B = {kb/1e6:.2f} MB per layer per tensor;"
          f" K+V = {2*kb/1e6:.2f} MB")
    # what the two regimes predict for the S6 prompt sizes, using the measured
    # context-independent floor from this same trace (span/positions minus the
    # attention term), so the number below is not an assumption.
    attn_mean = lambda N: (sum(min(nkv, N) for nkv in range(1, N + 1)))
    for N in (512, 1024, 2048):
        tot_attn = 0.0
        for nkv in range(1, N + 1):
            c = lmean_lo if nkv < knee else hmean
            tot_attn += NL * c * nkv / 1e6          # seconds for this position
        fixed = (span - sum(r[2] for r in rows) / 1e3) / pos
        mean_pos = (tot_attn / N) + fixed
        print(f"  -> model: floor {fixed:.3f} s/pos + attention; mean over {N} positions = "
              f"{mean_pos:.3f} s/position")
print("""
  NOTE ON CACHE SIZE: the device's L2 capacity is not exposed by rocprofv3
  agent_info.csv, by `rocminfo` on this build, or under
  /sys/class/drm/card1/device/.  This bundle therefore reports the measured knee
  and the K/V footprint at it, and does not name a cache size.  Confirming the
  mechanism needs the L2 size, or a same-run A/B of k_mha_decode's access pattern
  (both are out of scope here: src/** is read-only in this handoff).""")
