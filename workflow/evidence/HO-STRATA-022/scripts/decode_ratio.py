#!/usr/bin/env python3
"""HO-STRATA-022 AC-4 — S6-method decode analysis from runs.tsv files.

decode_tok/s(pair) = 63 / (wall(B) - wall(A)) for --max-new 64 vs 1 (decision
1a, HO-017 rev-2 §11).  Prints the three pairs, the median (the value of
record), the GNU-time Elapsed cross-check, and the after/before ratio of
medians.  Pure arithmetic on captured walls; no re-typed numbers.

Usage: decode_ratio.py BEFORE.TSV AFTER.TSV [AFTER2.TSV ...]   (label columns
must contain A1..A3 / B1..B3 rows; rows with other labels are ignored)
"""
import statistics
import sys


def pairs(path):
    out = {}
    for line in open(path):
        f = line.split("\t")
        if len(f) < 6:
            continue
        out[f[0]] = (float(f[4]), float(f[5]))  # label -> (perf_counter wall, GNU Elapsed)
    res = []
    for i in (1, 2, 3):
        a, b = out.get(f"A{i}"), out.get(f"B{i}")
        if a and b:
            res.append((i, a[0], b[0], 63.0 / (b[0] - a[0]), a[1], b[1], 63.0 / (b[1] - a[1])))
    return res


files = sys.argv[1:]
med = None
for idx, path in enumerate(files):
    p = pairs(path)
    print(f"--- {path}")
    for i, aw, bw, rate, ae, be, rate_e in p:
        print(f"  pair{i}: wall(A)={aw:.3f}s wall(B)={bw:.3f}s  Δ={bw-aw:.3f}s  63/Δ={rate:.3f} tok/s"
              f"   [GNU-elapsed {ae:.3f}/{be:.3f} -> {rate_e:.3f}]")
    m = statistics.median(r for *_, r, _, _, _ in p) if p else None
    print(f"  median: {m:.4f} tok/s")
    if idx == 0:
        med = m
    elif med:
        print(f"  ratio vs {files[0]}: {m/med:.3f}x")
