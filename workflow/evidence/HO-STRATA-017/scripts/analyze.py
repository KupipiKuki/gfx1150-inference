#!/usr/bin/env python3
"""HO-STRATA-017 — analysis of the differential baseline (AC-3, AC-4).

Reads runs.tsv (columns per walltime_run.py) and prints, with every value
citing its run label:

AC-3 decode (prompt P1, max-new 1 vs 64):
    per pair i:  decode_tok/s_i = 63 / (wall(B_i) - wall(A_i))
    reported: the three raw values + median (wall = perf_counter column; the
    GNU time Elapsed column is printed as the independent cross-check).

AC-4 prompt (lengths 512/2048/4095, all max-new 1):
    per repeat i: slope(512->2048)_i  = 1536 / (wall(2048)_i - wall(512)_i)
                  slope(2048->4095)_i = 2047 / (wall(4095)_i - wall(2048)_i)
    reported: the three raw slopes + median per interval, and the median wall
    per length (slope of medians as a consistency row).

Usage: analyze.py RUNS_TSV  (pairs/repeats by label convention A1,B1,...,
p512r1,p2048r1,p4095r1,...)
"""
import statistics
import sys

COL = {"wall": 4, "elapsed": 5}


def rows(path):
    d = {}
    for line in open(path, encoding="utf-8"):
        p = line.rstrip("\n").split("\t")
        d[p[0]] = p
    return d


def w(r, label):
    return float(r[label][COL["wall"]])


def e(r, label):
    return float(r[label][COL["elapsed"]])


def main():
    r = rows(sys.argv[1])
    print("== AC-3 decode differential (P1: 63/(wall(B)-wall(A)), perf_counter s) ==")
    vals, evals = [], []
    for i in (1, 2, 3):
        a, b = f"A{i}", f"B{i}"
        dw, de = w(r, b) - w(r, a), e(r, b) - e(r, a)
        vals.append(63.0 / dw)
        evals.append(63.0 / de)
        print(f"pair{i}: wall(A{i})={r[a][COL['wall']]}s wall(B{i})={r[b][COL['wall']]}s "
              f"delta={dw:.3f}s -> {vals[-1]:.2f} tok/s "
              f"(time-v cross-check: {evals[-1]:.2f})")
    print(f"median decode: {statistics.median(vals):.2f} tok/s "
          f"(time-v cross-check median: {statistics.median(evals):.2f})")
    print()
    print("== AC-4 prompt differential (slope of wall vs length, max-new 1) ==")
    med_wall = {}
    for n in (512, 2048, 4095):
        ws = [w(r, f"p{n}r{i}") for i in (1, 2, 3)]
        med_wall[n] = statistics.median(ws)
        print(f"p{n}: walls {ws} s, median {med_wall[n]:.3f} s")
    for n1, n2 in ((512, 2048), (2048, 4095)):
        dn = n2 - n1
        sl = [dn / (w(r, f"p{n2}r{i}") - w(r, f"p{n1}r{i}")) for i in (1, 2, 3)]
        print(f"slope {n1}->{n2}: per-repeat {[round(x, 2) for x in sl]} "
              f"tok/s, median {statistics.median(sl):.2f} "
              f"(of medians: {dn / (med_wall[n2] - med_wall[n1]):.2f})")


main()
