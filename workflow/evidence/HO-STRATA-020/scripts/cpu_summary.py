#!/usr/bin/env python3
"""HO-STRATA-020 AC-2/AC-3 — turn the samplers' TSVs into the CPU-bound vs
GPU-bound verdict, with the arithmetic shown.

Inputs (produced by scripts/proc_sampler.sh and scripts/cpu_sampler.sh):
  cpu_summary.py PROC.TSV CPU.TSV WALL_S N_POSITIONS

Everything printed here is an aggregate of the raw rows; nothing is invented.
"""
import sys

HZ = 100.0  # getconf CLK_TCK on this host


def cols(path, idx):
    out = []
    with open(path) as fh:
        head = fh.readline().rstrip("\n").split("\t")
        for line in fh:
            if line.startswith("#"):
                continue
            p = line.rstrip("\n").split("\t")
            if len(p) < len(head):
                continue
            out.append({k: p[i] for i, k in enumerate(head)})
    return out


def f(x):
    try:
        return float(x)
    except (TypeError, ValueError):
        return None


def main():
    proc, cpu, wall, npos = sys.argv[1], sys.argv[2], float(sys.argv[3]), float(sys.argv[4])
    P = cols(proc, None)
    C = cols(cpu, None)

    print("=" * 74)
    print(f"HO-STRATA-020 CPU/GPU verdict — {len(P)} amd-smi rows, {len(C)} /proc rows")
    print(f"wall {wall:.3f} s, positions {npos:.0f} -> {wall/npos:.3f} s per position")
    print("=" * 74)

    # ---- CPU side, from /proc ticks
    tu = [f(r["total_u"]) for r in C if f(r["total_u"]) is not None]
    ts = [f(r["total_s"]) for r in C if f(r["total_s"]) is not None]
    if tu:
        du, dsn = (tu[-1] - tu[0]) / HZ, (ts[-1] - ts[0]) / HZ
        span = f(C[-1]["t_unix"]) - f(C[0]["t_unix"])
        print("\n[1] HOST CPU (from /proc/<pid>/task/*/stat, USER_HZ=100)")
        print(f"    first sample  : user {tu[0]/HZ:.2f} s  sys {ts[0]/HZ:.2f} s")
        print(f"    last  sample  : user {tu[-1]/HZ:.2f} s  sys {ts[-1]/HZ:.2f} s")
        print(f"    over the {span:.1f} s sampled window:")
        print(f"      USER CPU    = {du:.2f} s  -> {du/span:.3f} cores")
        print(f"      SYSTEM CPU  = {dsn:.2f} s  -> {dsn/span:.3f} cores")
        print(f"      TOTAL       = {du+dsn:.2f} s  -> {(du+dsn)/span:.3f} cores")
        print(f"      user share  = {100*du/(du+dsn):.1f} %   sys share = {100*dsn/(du+dsn):.1f} %")
        cs = [f(r["cores_all"]) for r in C if f(r["cores_all"]) is not None]
        cu = [f(r["cores_u"]) for r in C if f(r["cores_u"]) is not None]
        csn = [f(r["cores_s"]) for r in C if f(r["cores_s"]) is not None]
        n = len(cs)
        print(f"    per-sample cores_all: mean {sum(cs)/n:.3f}  min {min(cs):.3f}  max {max(cs):.3f}")
        print(f"    per-sample cores_u  : mean {sum(cu)/n:.3f}")
        print(f"    per-sample cores_s  : mean {sum(csn)/n:.3f}")
        thr = sorted({int(float(r["n_threads"])) for r in C if f(r["n_threads"])})
        print(f"    threads observed     : {thr}")

    # ---- amd-smi side
    def series(key):
        return [f(r[key]) for r in P if f(r[key]) is not None]

    print("\n[2] GPU / chip (from `amd-smi metric -g 0`, APU_AVERAGE_* fields)")
    for key, unit in (("gfx_act_pct", "%"), ("dram_r_mbs", "MB/s"), ("dram_w_mbs", "MB/s"),
                      ("uclk_mhz", "MHz"), ("gfxclk_mhz", "MHz"),
                      ("socket_W", "W"), ("apu_W", "W"),
                      ("used_gtt_MB", "MB"), ("used_vram_MB", "MB")):
        v = series(key)
        if v:
            print(f"    {key:14s}: mean {sum(v)/len(v):>10,.1f} {unit:5s} "
                  f"min {min(v):>10,.1f}  max {max(v):>10,.1f}  (n={len(v)})")
    dr = series("dram_r_mbs"); dw = series("dram_w_mbs")
    if dr and dw:
        tot = sum(dr) + sum(dw)
        print(f"    DRAM read+write mean = {tot/len(dr):,.0f} MB/s combined")

    ca = [f(r["cores_used_all"]) for r in P if f(r["cores_used_all"])]
    gf = [f(r["gfx_act_pct"]) for r in P if f(r["gfx_act_pct"]) is not None]
    if ca and gf:
        n = min(len(ca), len(gf))
        print("\n[3] VERDICT inputs (same rows, paired)")
        print(f"    paired samples: {n}")
        print(f"    mean cores_used_all = {sum(ca[:n])/n:.3f}")
        print(f"    mean gfx_activity   = {sum(gf[:n])/n:.1f} %")

    # schedstat
    rt = [f(r["runtime_ns"]) for r in P if f(r["runtime_ns"]) is not None]
    wt = [f(r["waittime_ns"]) for r in P if f(r["waittime_ns"]) is not None]
    if rt:
        print(f"    main-thread schedstat run_time  = {rt[-1]/1e9:.3f} s of the {wall:.1f} s wall "
              f"({100*rt[-1]/1e9/wall:.1f} %)")
        print(f"    main-thread schedstat wait_time = {wt[-1]/1e9:.3f} s "
              f"(time runnable-but-not-running)")


if __name__ == "__main__":
    main()
