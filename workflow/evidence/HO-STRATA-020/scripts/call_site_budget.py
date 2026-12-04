#!/usr/bin/env python3
"""HO-STRATA-020 — map each dispatch shape to its ds_engine.cu call site and
produce the per-position time budget, with the count arithmetic CHECKED.

Why the check matters: the assignment of a kernel to a call site is a claim.  It
is accepted here only if the observed dispatch count equals the count the source
predicts for this run (n_positions = n_prompt + max_new; 28 layers of which 27
MoE; 6 routed experts; n_embd 2048; n_ff 1408; n_ff_shexp 2816; n_ff_dense
10944; n_vocab 102400).  A shape whose counts disagree is printed UNMATCHED with
both numbers and is never silently assigned.

Grouping: dequantised tensors are grouped by ELEMENT COUNT across kernel
variants, because the same logical matrix reaches different kernels depending on
the quant type the pack chose for that layer (dequant_kernel<12|6|14,float,false>
and dequant_q8_0_kernel<float>, whose grid is (4*rows*cols/32+255)/256 per
src/kernels/cuda/dequant_bf16.cu:363).  Without that grouping the per-type
counts look wrong even though the totals are exact.

Usage: call_site_budget.py KERNEL_TRACE.CSV N_PROMPT MAX_NEW [WALL_S]
"""
import csv
import re
import sys
from collections import defaultdict

KT = sys.argv[1]
N_PROMPT = int(sys.argv[2])
MAX_NEW = int(sys.argv[3])
WALL = float(sys.argv[4]) if len(sys.argv) > 4 else None
NPOS = N_PROMPT + MAX_NEW
NGEN = MAX_NEW
NL, NMOE, NE = 28, 27, 6
NV, NED, FF, FFS, FFD = 102400, 2048, 1408, 2816, 10944


def short_name(n):
    """Function name immediately preceding the parameter list, template args
    stripped (demangled C++ names put '(anonymous namespace)' before the real
    name, so a naive split on '::' or '(' gives the wrong token)."""
    body = re.sub(r"<[^<>]*>", "", n)
    m = re.search(r"([A-Za-z_]\w*)\s*\(", body)
    return m.group(1) if m else body.strip().split(":")[-1].strip()


def elems_of(name, gx):
    """Elements of the matrix a dequant dispatch covers, or None."""
    if "dequant_q8_0_kernel" in name:
        return (gx // 4) * 32
    if "dequant_kernel" in name:
        return gx * 32
    return None


def rows_of(name, gx):
    """n_out of a k_f32_matvec dispatch: grid = ceil(n_out/256)*256."""
    return gx if "k_f32_matvec" in name else None


groups = defaultdict(lambda: [0, 0, 0, set()])   # calls, ns, max_ns, kernel names
with open(KT, newline="") as fh:
    for r in csv.DictReader(fh):
        n = r["Kernel_Name"]
        gx, wg = int(r["Grid_Size_X"]), int(r["Workgroup_Size_X"])
        d = int(r["End_Timestamp"]) - int(r["Start_Timestamp"])
        e = elems_of(n, gx)
        ro = rows_of(n, gx)
        if e is not None:
            key = ("dequant", e)
        elif ro is not None:
            key = ("matvec", ro)
        else:
            key = ("other", short_name(n), gx)
        g = groups[key]
        g[0] += 1
        g[1] += d
        g[2] = max(g[2], d)
        g[3].add(short_name(n) + f" g{gx}")

SITES = {
    ("dequant", NV * NED):  (NGEN, "LM head weights dequantised EVERY generated token "
                                   "(compute_logits ds_engine.cu:545 -> matvec :151)"),
    ("matvec", NV):         (NGEN, "LM head f32 GEMV, one thread per vocab row (:545 -> :148, "
                                   "ds_f32_matvec.cu:40-50,142-144)"),
    ("dequant", NED * FF):  (NE * NMOE * NPOS * 3, "routed expert matrices (gate|up|down = 3 per "
                                             "expert) dequantised per token per expert (:507-511 -> :161)"),
    # k_f32_matvec launches blocks = ceil(n_out/256), so the grid is n_out rounded
    # UP to a multiple of 256: 1408->1536, 10944->11008, 64->256.
    ("matvec", 1536):       (NE * NMOE * NPOS * 2, "routed gate+up GEMV, n_out=n_ff=1408 -> grid 1536 (:507-508)"),
    ("matvec", 11008):      (2 * NPOS, "dense block-0 gate+up GEMV, n_out=n_ff_dense=10944 -> grid 11008 (:419-420)"),
    ("matvec", 256):        (NMOE * NPOS, "router GEMV, n_out=n_expert=64 -> grid 256 (:467)"),
    ("dequant", 8192):      (NPOS, "block-0 input-assertion embedding-row dequant, 1 row x 2048 "
                                   "-> grid 256 (:955)"),
    ("matvec", 2816):       (2 * NMOE * NPOS, "shared gate/up GEMV n_out=2816 (:521-522)"),
    ("matvec", NED):        (4 * NL * NPOS + NE * NMOE * NPOS + NMOE * NPOS + NPOS,
                             "GEMV with n_out=n_embd=2048: attn q/k/v/o (:372-374,:396) + routed "
                             "down (:511) + shared down (:524) + dense down (:422)"),
    ("dequant", NED * NED): (4 * NL * NPOS, "attention projections dequantised per token (:372-374,:396 -> :151)"),
    ("dequant", NED * FFS): (3 * NMOE * NPOS, "shared-expert matrices dequantised per token (:521-524 -> :151)"),
    ("matvec", FFS):        (2 * NMOE * NPOS, "shared gate/up GEMV n_out=2816 (:521-522)"),
    ("matvec", FFD):        (2 * NPOS, "dense block-0 gate/up GEMV n_out=10944 (:419-420)"),
    ("dequant", NED * FFD): (3 * NPOS, "dense block-0 matrices dequantised (:419-422 -> :151)"),
    ("matvec", 64):         (NMOE * NPOS, "router GEMV n_out=64 (:467)"),
    ("other", "k_mha_decode", 16): (NL * NPOS, "attention: <<<1, n_head=16>>> = ONE wavefront "
                                              "on ONE of the 16 CUs this agent exposes (:392, ds_kernels.cu:31-66)"),
    ("other", "k_rope_norm", 16):  (2 * NL * NPOS, "RoPE <<<1,16>>> (:382,:384)"),
    ("other", "rms_norm_weighted_kernel", 128): (2 * NL * NPOS + NGEN, "pre-norm RMSNorm (:369,:417,:464,:543)"),
    ("other", "k_swiglu_mul", None): (None, "SwiGLU (:509,:523,:421)"),
    ("other", "k_axpy", 2048): (NE * NMOE * NPOS, "weighted expert accumulate (:516)"),
    ("other", "k_add", 2048):  (2 * NL * NPOS + NMOE * NPOS + NPOS, "residual adds (:402,:427,:529,:536)"),
    ("other", "k_zero", 2048): (NMOE * NPOS, "ffn_out zeroing (:498)"),
    ("other", "__amd_rocclr_copyBuffer", 512): (None, "cudaMemcpyAsync D2D copies (:368,:388,:389,:416,:463,:542,:950)"),
    ("other", "dequant_flat_kernel", 26214400): (1, "token_embd whole-table dequant, ONCE at load "
                                                    "(:264) — not on the per-token path"),
}

# SwiGLU is split over three grids; fold them into one line.
sw = [k for k in groups if k[0] == "other" and "swiglu" in str(k)]
if sw:
    c = sum(groups[k][0] for k in sw)
    n = sum(groups[k][1] for k in sw)
    for k in sw:
        del groups[k]
    groups[("other", "k_swiglu_mul", None)] = [c, n, 0, {"3 grids"}]
SITES[("other", "k_swiglu_mul", None)] = ((NE + 1) * NMOE * NPOS + NPOS,
                                         "SwiGLU: 6 routed + 1 shared per MoE layer, + dense (:509,:523,:421)")

print("=" * 100)
print(f"CALL-SITE BUDGET — prompt {N_PROMPT} + max-new {MAX_NEW} = {NPOS} positions, "
      f"{NGEN} of them generate logits")
if WALL:
    print(f"wall {WALL:.3f} s -> {WALL/NPOS:.3f} s per position; "
          f"LM-head work applies to the {NGEN} generated tokens only (ds_engine.cu:985)")
print("=" * 100)
print(f"{'obs':>8} {'pred':>8} {'':>5} {'total_s':>9} {'%wall':>6} {'ms/pos':>8}  call site")
ok = bad = 0
rows = []
for key, (calls, ns, mx, names) in sorted(groups.items(), key=lambda kv: -kv[1][1]):
    pred, label = SITES.get(key, (None, f"unmapped {key}"))
    if pred is None and key[0] == "other" and key[2] is None and "swiglu" not in str(key):
        pred, label = None, label
    chk = " n/a"
    if pred:
        tol = max(2, 0.02 * pred)
        good = abs(pred - calls) <= tol
        chk = " OK" if good else "BAD"
        ok, bad = (ok + 1, bad) if good else (ok, bad + 1)
    rows.append((calls, pred, chk, ns, label, sorted(names)))
for calls, pred, chk, ns, label, names in rows:
    pct = f"{100*ns/1e9/WALL:>6.1f}" if WALL else "     -"
    print(f"{calls:>8,} {(f'{pred:,}' if pred else '-'):>8} {chk:>5} {ns/1e9:>9.3f} {pct} "
          f"{ns/1e6/NPOS:>8.1f}  {label}")
    print(f"{'':>38}kernels: {', '.join(names)[:110]}")
print("-" * 100)
tot = sum(v[1] for v in groups.values())
print(f"{'':>8} {'':>8} {f'{ok} OK / {bad} BAD':>5} {tot/1e9:>9.3f} "
      + (f"{100*tot/1e9/WALL:>6.1f}" if WALL else "     -") + f" {tot/1e6/NPOS:>8.1f}  TOTAL GPU kernel time")

dq = sum(v[1] for k, v in groups.items() if k[0] == "dequant")
mv = sum(v[1] for k, v in groups.items() if k[0] == "matvec")
lm = (groups[("dequant", NV * NED)][1] + groups[("matvec", NV)][1]) if ("dequant", NV * NED) in groups else 0
ex = (groups[("dequant", NED * FF)][1] + groups[("matvec", FF)][1]
      + groups[("matvec", NED)][1] * 0) if ("dequant", NED * FF) in groups else 0
print()
print("=" * 100)
print("HEADLINE SPLIT")
print("=" * 100)
if WALL:
    print(f"  k_f32_matvec (all GEMVs)   {mv/1e9:7.3f} s = {100*mv/1e9/WALL:5.1f} % of wall  {mv/1e6/NPOS:7.1f} ms/position")
    print(f"  dequant-to-f32 (all)       {dq/1e9:7.3f} s = {100*dq/1e9/WALL:5.1f} % of wall  {dq/1e6/NPOS:7.1f} ms/position")
    print(f"    of which the LM head     {lm/1e9:7.3f} s = {100*lm/1e9/WALL:5.1f} % of wall  {lm/1e6/NGEN:7.1f} ms per GENERATED token")
    print(f"  attention (k_mha_decode)   {groups[('other','k_mha_decode',16)][1]/1e9:7.3f} s = "
          f"{100*groups[('other','k_mha_decode',16)][1]/1e9/WALL:5.1f} % of wall")
    print(f"  everything else            {(tot-mv-dq)/1e9:7.3f} s = {100*(tot-mv-dq)/1e9/WALL:5.1f} % of wall")
    print(f"  TOTAL kernel time          {tot/1e9:7.3f} s = {100*tot/1e9/WALL:5.1f} % of wall")
