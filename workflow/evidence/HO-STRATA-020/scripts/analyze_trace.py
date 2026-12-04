#!/usr/bin/env python3
"""HO-STRATA-020 AC-3 — analyze a rocprofv3 kernel_trace + hip_api_trace pair.

Answers, from raw timestamps only (no invented values):
  1. top GPU kernels by total duration, with launch counts;
  2. the GPU busy fraction = union of kernel intervals / wall, and the
     complement.  The engine uses ONE stream, so sum-of-durations vs union is
     reported separately (sum >> union would indicate overlap);
  3. the host-side HIP API time split (where the single thread's user CPU goes:
     launch vs sync vs memcpy);
  4. OCCUPANCY per kernel shape: grid / workgroup / wavefronts / VGPRs, which is
     what separates "the GPU is slow" from "the kernel does not fill the GPU".
     the agent reports 16 CUs (agent_info.csv, rocminfo agree); a dispatch of 6 wavefronts cannot use the chip.

Usage: analyze_trace.py KERNEL_TRACE.CSV HIP_API_TRACE.CSV [WALL_S] [--cus 40]
"""
import csv
import sys
from collections import defaultdict

CU_DEFAULT = 16          # agent_info.csv: Cu_Count = 16 for the gfx1150 agent (rocminfo agrees)


def load(path):
    with open(path, newline="") as fh:
        return list(csv.DictReader(fh))


def ival(r, k):
    try:
        return int(r[k])
    except (KeyError, TypeError, ValueError):
        return 0


def merge_busy(intervals):
    intervals.sort()
    busy, cs, ce = 0, None, None
    for a, b in intervals:
        if ce is None or a > ce:
            if ce is not None:
                busy += ce - cs
            cs, ce = a, b
        else:
            ce = max(ce, b)
    if ce is not None:
        busy += ce - cs
    return busy


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    cus = CU_DEFAULT
    for a in sys.argv[1:]:
        if a.startswith("--cus"):
            cus = int(a.split("=", 1)[1]) if "=" in a else int(a.split()[1])
    kt, at = load(args[0]), load(args[1])
    wall = float(args[2]) if len(args) > 2 else None

    K_S, K_E, K_N = "Start_Timestamp", "End_Timestamp", "Kernel_Name"
    per_name = defaultdict(lambda: {"n": 0, "ns": 0, "max": 0, "min": None})
    ivals, all_s, all_e = [], None, None
    for r in kt:
        d = ival(r, K_E) - ival(r, K_S)
        p = per_name[r[K_N]]
        p["n"] += 1
        p["ns"] += d
        p["max"] = max(p["max"], d)
        p["min"] = d if p["min"] is None else min(p["min"], d)
        a, b = ival(r, K_S), ival(r, K_E)
        ivals.append((a, b))
        all_s = a if all_s is None else min(all_s, a)
        all_e = b if all_e is None else max(all_e, b)
    busy = merge_busy(ivals)
    total_sum = sum(p["ns"] for p in per_name.values())
    span = all_e - all_s

    print("=" * 96)
    print("A. GPU KERNEL TOTALS   (rocprofv3 --kernel-trace, one run)")
    print("=" * 96)
    n = len(kt)
    print(f"dispatches traced          : {n:,}")
    print(f"distinct kernel names      : {len(per_name)}")
    print(f"sum of kernel durations    : {total_sum/1e9:.3f} s")
    print(f"union of busy intervals    : {busy/1e9:.3f} s  (overlap counted once)")
    print(f"first->last kernel span    : {span/1e9:.3f} s")
    print(f"sum / span                 : {100*total_sum/span:.1f} %   "
          f"('<=100%' = no kernel overlap, i.e. one serial stream)")
    print(f"idle inside span           : {(span-busy)/1e9:.3f} s = {100*(span-busy)/span:.1f} % of span")
    if wall:
        print(f"wall (run meta)            : {wall:.3f} s")
        print(f"GPU BUSY fraction of wall  : {100*busy/1e9/wall:.1f} %")
        print(f"GPU IDLE fraction of wall  : {100*(1 - busy/1e9/wall):.1f} %")
        print(f"non-kernel time of wall    : {(wall - busy/1e9):.3f} s")
    print()
    print(f"{'calls':>9} {'total_s':>9} {'avg_us':>10} {'min_us':>9} {'max_ms':>9} "
          f"{'%ksum':>6} {'%wall':>6}  kernel")
    for kname, p in sorted(per_name.items(), key=lambda kv: -kv[1]["ns"]):
        pct_w = f"{100*p['ns']/1e9/wall:.1f}" if wall else "  -"
        short = kname if len(kname) <= 66 else kname[:63] + "..."
        print(f"{p['n']:>9,} {p['ns']/1e9:>9.3f} {p['ns']/p['n']/1e3:>10,.1f} "
              f"{p['min']/1e3:>9,.1f} {p['max']/1e6:>9.2f} {100*p['ns']/total_sum:>6.2f} "
              f"{pct_w:>6}  {short}")
    print()

    # ---- occupancy by (kernel, workgroup, grid) shape
    shapes = defaultdict(lambda: {"n": 0, "ns": 0, "max": 0, "vgpr": 0, "scr": 0})
    for r in kt:
        wg = ival(r, "Workgroup_Size_X")
        gx = ival(r, "Grid_Size_X")
        key = (r[K_N], wg, gx)
        p = shapes[key]
        d = ival(r, K_E) - ival(r, K_S)
        p["n"] += 1
        p["ns"] += d
        p["max"] = max(p["max"], d)
        p["vgpr"] = max(p["vgpr"], ival(r, "VGPR_Count"))
        p["scr"] = max(p["scr"], ival(r, "Scratch_Size"))
    print("=" * 96)
    print(f"B. OCCUPANCY BY DISPATCH SHAPE (CU count from agent_info.csv: {cus})")
    print("=" * 96)
    print("wavefronts = Grid_Size_X / 32 (RDNA wavefront=32 lanes) averaged per CU;")
    print("CUs usable = min(wavefronts, CU count) at best. 16 threads = 1 wavefront.")
    print(f"{'calls':>9} {'avg_us':>10} {'wfx':>7} {'wfx/CU':>7} {'CUs_hit':>8} {'VGPR':>5} "
          f"{'scr_KB':>7}  shape")
    rows = sorted(shapes.items(), key=lambda kv: -kv[1]["ns"])[:22]
    for (kname, wg, gx), p in rows:
        wfx = max(1, (gx + 31) // 32)
        per_cu = wfx / cus
        hit = min(wfx, cus)
        short = f"{kname[:44]}  wg={wg} grid_x={gx}"
        print(f"{p['n']:>9,} {p['ns']/p['n']/1e3:>10,.1f} {wfx:>7,} {per_cu:>7.2f} "
              f"{hit:>8,} {p['vgpr']:>5} {p['scr']//1024:>7,}  {short}")
    print()

    # ---- HIP API
    A_S, A_E, A_N = "Start_Timestamp", "End_Timestamp", "Function"
    per_api = defaultdict(lambda: {"n": 0, "ns": 0, "max": 0})
    for r in at:
        d = ival(r, A_E) - ival(r, A_S)
        p = per_api[r[A_N]]
        p["n"] += 1
        p["ns"] += d
        p["max"] = max(p["max"], d)
    api_sum = sum(p["ns"] for p in per_api.values())
    print("=" * 96)
    print("C. HOST-SIDE HIP API TIME (rocprofv3 --hip-trace)")
    print("=" * 96)
    print(f"api calls traced : {sum(p['n'] for p in per_api.values()):,}")
    print(f"api time sum     : {api_sum/1e9:.3f} s"
          + (f"   = {100*api_sum/1e9/wall:.1f} % of wall" if wall else ""))
    print("(on a single stream this is mostly enqueue + blocking-wait inside the "
          "runtime; it is user-space CPU time, matching the /proc split.)")
    print(f"{'calls':>10} {'total_s':>10} {'avg_us':>10} {'max_ms':>10} {'%api':>6}  function")
    for kname, p in sorted(per_api.items(), key=lambda kv: -kv[1]["ns"])[:20]:
        print(f"{p['n']:>10,} {p['ns']/1e9:>10.3f} {p['ns']/p['n']/1e3:>10,.1f} "
              f"{p['max']/1e6:>10.2f} {100*p['ns']/api_sum:>6.2f}  {kname}")
    print()

    # ---- per position
    pos = None
    for kname, p in per_name.items():
        if "k_mha_decode" in kname:
            pos = p["n"] / 28.0
    if pos:
        api_n = sum(p["n"] for p in per_api.values())
        print("=" * 96)
        print("D. PER GENERATED POSITION")
        print("=" * 96)
        print(f"positions implied by k_mha_decode/{cus and 28} : {pos:.1f}")
        print(f"kernel dispatches per position  : {n/pos:,.0f}")
        print(f"HIP API calls per position      : {api_n/pos:,.0f}")
        if wall:
            print(f"wall per position               : {wall/pos:.3f} s")
            print(f"GPU kernel time per position    : {total_sum/1e9/pos:.3f} s")
            print(f"HIP API time per position       : {api_sum/1e9/pos:.3f} s")


if __name__ == "__main__":
    main()
