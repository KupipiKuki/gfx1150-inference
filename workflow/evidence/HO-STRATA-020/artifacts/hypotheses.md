# HO-STRATA-020 §AC-5 — ranked hypotheses for the DeepSeek 0.88 tok/s decode / 0.30 tok/s prompt

Profile **P-DS-HO20** (the only profile anything here describes):
gfx1150 Radeon 890M iGPU / Ryzen AI 9 HX 370 / 24 CPU / 92 GiB RAM / Linux
7.0.0-42 / ROCm 10.1 `/opt/rocm/core-10.1` / engine
`build-deepseek/strata` **`3a763ad6…`** (the HO-019 fit-guard rebuild) / Strata
**`20bd0c5b1`** read-only / pack `deepseek-moe-16b-base-q4_k_m.gguf`
**`f00ecd83…`** / prompt P1 `549,6077,280,7239,317` / greedy /
`--max-context 4096`.

**This is a diagnosis. Nothing here is a measured improvement.** Every "expected
gain" is a *projection from measured shares* with its assumption named, and is
marked **⟶projected**. No claim transfers to other hardware, other quants, other
context lengths, or the Qwen path.

---

## 0. The hotspot, stated first

**Neither the CPU nor the GPU's arithmetic units nor DRAM is the limit. The
limit is that the DeepSeek path executes ~2,225 tiny, badly-shaped GPU dispatches
per token, serially, on a GPU that is occupied but almost empty.**

| measurement | value | source |
|---|---|---|
| host CPU used by the process | **1.014 cores** (1.000 user + 0.015 system), 98.5 % user | `artifacts/cpu64-summary.txt` |
| main thread on-CPU | **98.8 % of wall**; runnable-but-waiting 0.013 s | same |
| time in **all** syscalls | **0.821 s of a 23.429 s wall = 3.5 %** | `artifacts/strace-16.txt` |
| GPU busy (union of kernel intervals / wall) | **87.0 %**; idle **13.0 %**; sum = union → **no kernel overlaps** | `artifacts/rocprof-summary.txt` §A |
| host time inside `hipStreamSynchronize` | **20.272 s = 84.9 % of wall**, 609 calls | `artifacts/rocprof-summary.txt` §C |
| host time inside `hipLaunchKernel` | 0.472 s = **2.0 %** of wall, 41 927 calls at 11.3 µs | same |
| `k_f32_matvec` (the f32 GEMV) | **12.567 s = 52.6 % of wall** | `artifacts/call-site-budget.txt` |
| dequantise-to-f32 | **7.900 s = 33.1 % of wall** | same |
| attention `k_mha_decode` | 0.141 s = 0.6 % of wall at n_kv ≤ 21 | same |
| expert GEMV occupancy | grid 1536–2048 threads = **48–64 wavefronts over 40 CUs (1.2–1.6/CU)** | `artifacts/shape-attribution.txt` |
| attention occupancy | grid **16 threads = 1 wavefront on 1 of 40 CUs** | same |
| GEMV effective bandwidth | **2.0–2.4 GB/s** useful, vs 53–54 GB/s for dequants and 227 GB/s for Q8_0 **in the same run** | same |
| DRAM (chip-wide, amd-smi) | 21.9 GB/s read + 20.0 GB/s write ≈ 41.9 GB/s combined | `artifacts/cpu64-summary.txt` |
| `USED_GTT` | 14 966 MB mean, **15 174 MB max**, flat through decode; `Swaps: 0` | same |

**Answer to "CPU-bound or GPU-bound":** the single host core is *saturated*, but
it is saturated **spinning inside `hipStreamSynchronize`** (84.9 % of wall;
98.5 % user CPU; 3.5 % syscall time), while the GPU holds the critical path
(87.0 % busy in kernel duration). **It is GPU-bound, on GPU kernels that are slow
because of their shape and their traffic, not because of the host code.**

**Why the profile is trustworthy:** the untraced 64-token run reproduces the S6
baseline (wall 78.331 s vs S6's 77.022–77.986 s → 1.135 s/position) and its
`gen:` line begins with the signed 16-token P1 sequence
(`artifacts/parity-of-profiled-runs.txt`), and every dispatch shape's count
matches the call-site prediction **20 OK / 0 BAD**
(`artifacts/call-site-budget.txt`).

---

## 1. The budget of one generated token

1.135 s per position (`cpu64`, untraced) = 989 ms of GPU kernel time per
position (`call-site-budget`, traced) + the LM-head work that only generated
tokens pay. The shape→site mapping is the machine-checked one above.

| per generated token | ms | % of 1.135 s | what it is |
|---|---|---|---|
| **LM head: GEMV 345.8 + Q6_K dequant 146.8** | **492.6** | **43.4 %** | `ds_engine.cu:545` → `:151,148`; `output.weight` is Q6_K `102400×2048` |
| routed experts: 3 matrices × 6 experts × 27 layers | 102.7 (deq) + 101.3 (gate/up GEMV) + share of the 106.9 ms n_out=2048 GEMVs | ~35 % | `:507-511` |
| attention projections (dequant + GEMV) | 74.2 + part of 106.9 | ~15 % | `:372-374,396` |
| shared experts | 82.4 (deq) + 35.9 (GEMV) | ~10 % | `:521-524` |
| dense block 0 | 87.2 + 5.0 | ~8 % | `:419-422` |
| attention itself | 6.7 | 0.6 % | `:392` |
| norms, rope, swiglu, axpy, adds, zero, copies | ~7 | ~0.7 % | — |

(Groups overlap slightly because the `n_out=2048` GEMV bucket mixes four sites;
the totals are exact, the split of that one bucket is by count proportion.)

**The single largest identified item is the LM head: 492.6 ms of every generated
token — 43 %.** It is invisible in the prompt-rate numbers because
`compute_logits` runs only on generated positions (`ds_engine.cu:985`), which is
why S6's prompt cost (0.84 s/position at 512) looked *cheaper* than its decode
cost (1.134 s/token). Reconciled arithmetically in `artifacts/code-path.md` §6:
0.65 s context-independent + 0.493 s LM head ≈ 1.14 s vs S6's measured 1.134 s.

---

## 2. Ranked hypotheses

Ranked by expected gain per unit risk for **decode**, which is the headline
number. Each has measured evidence for, measured evidence against, a bounded
projection, risk and effort.

### H1 — Weights are re-materialised to f32 on every call, and the LM head is the largest instance. **Confidence: high. Rank 1.**

**Claim.** `matvec()`/`matvec_slice()` dequantise the whole operand into one
shared 781 MiB scratch buffer **per call** (`ds_engine.cu:151,161`;
`ds_f32_matvec.cu:152-155`), and `output.weight` (Q6_K, 209 715 200 elements =
838.9 MB as f32) goes through that path **once per generated token**. That is
33.1 % of all GPU time (dequant) plus a 4.9× byte inflation on every GEMV.

**Evidence for.**
- 16 `dequant_kernel<14>` dispatches of grid 6 553 600 = exactly 102400×2048
  elements, 146.8 ms each; 16 `k_f32_matvec` grid 102 400 dispatches, 345.8 ms
  each (`shape-attribution.txt`). Counts equal `max_new` exactly → the
  generated-token gate at `:985` (`call-site-budget.txt`, 20 OK).
- Q6_K dequantises at **5.4–5.7 GB/s** of f32 output while Q4_K and Q5_0 reach
  **53–54 GB/s** and the dedicated `dequant_q8_0_kernel` reaches **208–227 GB/s**
  — same run, same scratch buffer, same grid shape family. Q6_K alone is
  **4.383 s = 18.4 % of wall**.
- The whole dequant-to-f32 class is 7.900 s = 33.1 % of wall and exists *only*
  to feed a GEMV that could read the quantised blocks itself.
- The engine already contains the alternative and never uses it:
  `ds_engine.cu:11` includes `strata/kernels/native_mmvq.hpp` — a kernel
  documented as reading *"unmodified row-major GGUF blocks"* with *"no allocation
  or wait"* — and **no `src/deepseek/**` file calls it** (grep: the only hit for
  `mmvq` in the family is the `#include`).

**Evidence against / limits.**
- The expert f32 slices are small (11.5–23 MB) and are read back immediately, so
  part of that read is served from L2, not DRAM: fusing the decode may not speed
  up the *small* GEMVs much. The 838.9 MB LM-head buffer certainly cannot be
  cached (L2 is far smaller), so that part of the claim is solid.
- The 781 MiB scratch is already allocated (`:334`); making the LM head resident
  costs another 838.9 MB of GTT, moving peak from 15.17 GB toward ~16.0 GB of the
  45.97 GB the device reports (`print_device_memory`, `:731`, transcript) —
  affordable here, but it must be re-measured against the HO-017 GTT envelope.

**Expected gain.**
- Removing only the *LM-head dequant* (keep the f32 GEMV, but dequantise once at
  load): −146.8 ms of 1.135 s/token = **⟶projected 1.15× decode**, and it is
  **bit-exact** (same `dequant_to_f32` kernel, same f32 values, same GEMV,
  same order).
- Fusing the block decode into `k_f32_matvec` so no f32 copy is ever written:
  removes the full 7.900 s (33.1 %) **and** cuts GEMV operand bytes by 7.1×
  (Q4_K), 4.9× (Q6_K), 3.8× (Q8_0). Floor (GEMV unchanged in the worst case):
  **⟶projected 1.49×**. If GEMV time tracks operand bytes for the DRAM-bound
  cases, **⟶projected 2–3×**.

**Risk.** Low for the load-time residency step. Medium for the fusion: the
dequantiser must run per thread instead of being precomputed, which raises
register pressure (the current `k_f32_matvec` uses **8 VGPRs**, and it already
runs at only 1.2 wavefronts/CU — fewer resident wavefronts would make latency
worse, not better). `VGPR_Count` is in the trace and must be re-checked after.
**Effort.** Step (a) ~20 lines, one file. Step (b) a new kernel in
`ds_f32_matvec.cu` + 2 call sites, plus parity checks — M.

---

### H2 — The GEMV itself has a transposed, non-coalesced access pattern and a grid too small to hide latency. **Confidence: high. Rank 2.**

**Claim.** `k_f32_matvec` (`ds_f32_matvec.cu:40-50`) gives each thread one output
row and walks `n_in` serially, so lanes of a wavefront read addresses `n_in*4 B =
8192 B` apart: 4 useful bytes per line touched, and with `blocks = ceil(n_out/256)`
an expert GEMV is 6 blocks = **48 wavefronts across 40 CUs**. There is nothing to
overlap a dependent load chain with.

**Evidence for.**
- Measured occupancy from `Grid_Size_X`: 1536/2048-thread GEMVs = 1.2–1.6
  wavefronts/CU; router 8 wavefronts; `k_mha_decode` and `k_rope_norm` **1
  wavefront** (`shape-attribution.txt`).
- Measured effective bandwidth of these GEMVs: 2.0–2.4 GB/s of useful bytes,
  against 53–227 GB/s reached by the dequant kernels of the same run on the same
  buffers — the device is demonstrably capable of ~25× more.
- Duration scales with `n_in`-proportional bytes, not with FLOPs: 313 µs
  (n_out 1408), 354 µs (2048), 87 ms÷42 = 43.6 ms (10 944), 345.8 ms (102 400).
- Computed efficiency: 9.2 GFLOP/s for the expert GEMV — three orders below the
  chip.

**Evidence against.**
- This is *not* an independent hotspot from H1: it is the reason the GEMV half of
  H1's traffic is expensive. Fixing coalescing without removing the f32 copy
  still leaves 33 % of the wall in dequant; removing the copy without fixing the
  pattern still leaves the pattern. They must be fixed together (which H1 step
  (b) does).
- A coalesced form (lanes splitting `n_in`) requires a cross-lane reduction,
  which changes the summation order → **breaks bit-exactness**, the engine's
  entire purpose. This is the fundamental tension in this code path.

**Expected gain.** As part of H1(b): the byte-ratio bound above. Standalone
(keep f32, make it coalesced with an order-preserving two-phase reduce):
**⟶projected 2–4× on the GEMV term** = 1.5–2× overall, at high parity risk.
**Risk.** High for exactness. **Effort.** M–L.

---

### H3 — Prefill is a per-position loop: the prompt rate is quadratic, and it re-streams every weight per position. **Confidence: high for the mechanism. Rank 3 (this is the *prompt* number, not decode).**

**Claim.** `ds_engine.cu:948-983` runs one position per iteration for the whole
prompt, so prefill pays the full context-independent weight cost
(~0.65 s/position, measured) `n_prompt` times, *and* attention `O(n²)` overall.

**Evidence for.**
- Source: the loop at `:948`, `run_block(..., pos, pos + 1, ...)` at `:978`
  (batch = 1 row everywhere; no `ncols>1`, no GEMM).
- Measured S6 macro numbers (HO-017 §3, signed): 512 → 428.671 s = 0.837
  s/position; 2048 → 5609.398 s = 2.739 s/position. Rate falls 0.84 → 2.74 s/pos
  as context grows — superlinear, as predicted.
- This profile predicts 0.841 s/position at 512 from measured components; S6
  measured 0.837 — **0.5 % agreement** (`code-path.md` §6).
- The contrast with the Qwen path is explicit in that file's own header
  (`src/qwen35/q36_engine.cu:12`): *"the experts grouped per expert on the device
  (one weight read per expert)"* — the DeepSeek path reads every active expert's
  weights once **per position** instead.

**Evidence against.**
- The linear part of attention (26.4 µs per KV element) accounts for only ~0.76
  s of the 2.74 s/position at 2048; the residual says the per-KV-element cost
  itself grows with `n_kv` (see H4). So batching alone does not fully explain the
  prompt number.
- At `n_kv ≤ 129` the measured attention curve is linear (max residual 60.7 µs
  over 65 points, `per-position-p128.txt`), so the bend happens at larger
  contexts than this bundle could trace in one run; `per-position-p1024.txt`
  extends it to 1024.

**Expected gain.** Prefill is dominated by the fixed term at 512 (0.65 of 0.837
= 78 %) and by attention+fixed at 2048. Turning `n_positions` weight passes into
`n_positions/chunk` passes is the only way to move the 0.30 tok/s slope much:
**⟶projected 3–8× prompt rate at 512–2048 for chunk 8–16** — but the
`native_mmvq` interface supports `ncols` only **1..8** (`native_mmvq.hpp:20-22`),
so a large chunk needs a GEMM path, not mmvq.
**Risk.** High: a batched GEMM/GEMV accumulation order differs row-by-row →
parity breaks unless the per-column result is bitwise equal to the single-column
call (which `native_mmvq_set_multi_exact` is documented to provide — *"every
column bitwise equal to a single-column call"*). **Effort.** L (buffers, KV writes
per row, the router dependency at `:468-478` must move to device).

---

### H4 — `k_mha_decode` is a 16-thread kernel: attention uses 1 of 40 CUs, and its cost per KV element grows with context. **Confidence: medium-high. Rank 4.**

**Claim.** `ds_engine.cu:392` launches `<<<1, n_head>>>` = 16 threads
(`ds_kernels.cu:31-66`); the P·V loop at `:58-65` strides 8192 B between
successive `p`. At small context it is cheap; it is the term that grows with
`n_kv`, so it dominates long prompts.

**Evidence for.**
- Measured `Grid_Size_X = 16` → 1 wavefront, 1 CU (0.03 wavefronts/CU).
- Measured **26.4 µs per KV element per head**, linear over n_kv ∈ [65,129], max
  residual 60.7 µs — i.e. ~10 000× the cost of touching one float.
- The 512→2048 superlinearity (0.837 → 2.739 s/position) is *only* explicable by
  an `n_kv`-dependent term; attention is the only one in the path.

**Evidence against.**
- At decode context it is **0.6 % of wall** (0.141 s / 20.770 s) — fixing it does
  not help the 0.88 tok/s headline at all. It is a prompt-rate fix only.
- The measured `ns_per_kv` is *not* constant across the whole range (21.6 µs at
  n_kv≈11 → 26.4 µs at 129 → the S6 macro implies ~70 µs at 2048), so the cost
  law is not simply linear and this bundle cannot state it beyond 1024.

**Expected gain.** A parallel-KV / flash-style kernel would move attention
toward bandwidth-bound: **⟶projected 5–20× on the attention term**, i.e. prompt
rate ~1.5–2× at 2048 and little at 512. **Risk.** High for parity (online
softmax rescales partial sums). **Effort.** L.

---

### H5 — 27 stream drains per token (the router round-trip) serialise everything. **Confidence: the cost is real but small. Rank 5.**

**Claim.** `ds_engine.cu:468,472` drains the stream and copies 64 floats to the
host *inside every MoE layer* so `top6_host` can pick the experts; `:958` and
`:987` add two more. Nothing can overlap.

**Evidence for.**
- 609 `hipStreamSynchronize` calls per 21 positions = **29 per position**
  (27 routers + assertion + logits) — exactly the source count.
- `hipStreamSynchronize` = 20.272 s = 84.9 % of wall of host time.
- sum-of-kernel-duration equals the union of busy intervals (20.770 s both) →
  **zero overlap anywhere**, one serial stream.
- 41 927 launches and 253 440 API calls per 21 positions (12 069 API calls per
  position), because a drain forces the whole enqueue sequence to be exposed.

**Evidence against — this is why it ranks last.**
- The GPU is busy **87.0 %** of the wall in kernel duration. The *available*
  saving from perfect overlap is only the idle 13.0 % → hard ceiling **≤1.15×**,
  and part of that 13 % is the model-load and assertion phases.
- Launch cost itself is not the problem: `hipLaunchKernel` averages 11.3 µs and
  totals 0.472 s = 2.0 % of wall. (ltrace inflates this to 10.76 s / 42.7 %
  because it intercepts ~193 000 launch-family calls; the low-overhead
  rocprofv3 timestamps are the ones to believe. Both artifacts are kept, and the
  discrepancy is explained in `artifacts/ltrace-16.txt` + this note.)

**Expected gain.** **⟶projected ≤1.15×** standalone. Its real value is as an
*enabler*: graph capture and batching are impossible while the expert set is
chosen on the host mid-layer. **Risk.** Moving softmax/top-6 to device changes
arithmetic (`softmax_host` accumulates the divisor in `double`, `:434-439`) →
parity risk on a path that exists for parity. **Effort.** M.

---

## 3. Hypotheses tested and REFUTED (kept because the handoff asked)

| candidate | verdict | measured reason |
|---|---|---|
| **SSD / page-in of experts** (the "GTT order 15 GB" worry) | **refuted** | `USED_GTT` is flat at 15 062 MB mean / 15 174 MB max across the whole 64-token run (`amd-smi-samples.txt`); `Swaps: 0`; `strace` shows 11 `pread64` and 0.000 s of read time during decode; 14.703 GiB device bytes are reported by the engine itself right after load. The experts are resident. **Not SSD-bound.** |
| **GPU memory-bandwidth saturation** | **refuted as the primary** | chip-wide DRAM is 41.9 GB/s combined, and individual kernels in the same run reach 227 GB/s (Q8_0 dequant). The GEMVs' 2.0–2.4 GB/s is a *self-inflicted* access-pattern limit, not a hardware ceiling. |
| **Kernel launch / driver overhead** | **refuted** | 41 927 launches at 11.3 µs = 0.472 s = 2.0 % of wall (`rocprof-summary.txt` §C). |
| **Host-side math (softmax, top-6, argmax, the block-0 compare)** | **refuted** | all syscalls together 0.821 s = 3.5 % of wall; HIP API calls account for 94.9 % of the remaining host time; the host loops are 64/64/2048/102400 elements per position. |
| **GPU clock / power throttling** | **refuted** | `gfxclk` mean 2853 MHz against a 2900 MHz max, socket 41.1 W, edge temp 32 °C during the run (`cpu64-summary.txt`, `*.smi-*.txt`). |
| **The 4096 clamp / fit guard** | not involved | these runs are 6–21–69 positions; the guard passes them untouched. |

---

## 4. Recommendation

**Recommended fix for HO-STRATA-021: eliminate the per-token re-materialisation of
weights into f32 scratch (H1), in two steps, and re-measure the LM head first.**

1. **Step A (small, bit-exact, do it first).** Dequantise `output.weight` **once
   at load** into a resident f32 buffer so `matvec()` takes the `ggml_type == 0`
   branch (`ds_engine.cu:146`) for the LM head. Removes **146.8 ms of every
   generated token**. Costs ~839 MB more GTT (peak 15.17 → ~16.0 GB of 45.97 GB).
   Expected **⟶projected 1.15× decode**; arithmetic unchanged, so the 0/48 gate
   must pass byte-for-byte.
2. **Step B (the real fix).** Add an order-preserving fused kernel in
   `ds_f32_matvec.cu` that decodes each quantised block inline and accumulates
   `sum += w[i]*x[i]` for ascending `i` **in one thread** — identical summation
   order to today's `k_f32_matvec`, fed by `group32<TYPE>` as
   `dequant_kernel` already is — and route `matvec`/`matvec_slice`
   (`:148,151,159,161-162`) through it. Removes the **7.900 s (33.1 %)** dequant
   class outright and cuts GEMV operand bytes 3.8–7.1×.
   Expected **⟶projected ≥1.49×, plausibly 2–3×**, contingent on register
   pressure not cutting occupancy further (measure `VGPR_Count`, currently 8).

**Why this one and not the others.** It is the only candidate whose *floor* is
derived from a measured share of the wall (33.1 % is simply not spent any more),
it targets the largest single measured item (the 492.6 ms LM head), it is the
only one that can be landed **bit-exactly**, and it needs no architectural change.
H3/H4 (batching, attention rewrite) are where the *prompt* number and the Qwen
gap really live, but they are parity-breaking by construction and depend on H5's
router decision moving to the device first; they are separate, larger handoffs.

**What HO-021 must measure it against (the acceptance frame, all pre-existing):**

| gate | instrument | baseline of record |
|---|---|---|
| **no behaviour change** | `workflow/evidence/HO-STRATA-019/scripts/gate_regress.sh` + `gate_check.py` → **token gate 0/48** (3 S5 prompts × 16 greedy ids, engine vs the Q4_K oracle) | signed in HO-019; P1 line `8913 13 185 40619 317 254 6077 280 7239 13 185 40619 317 254 6077 280` |
| **decode rate** | the same external differential used by S6: `scripts/walltime_run.py`, 3 A/B pairs (`--max-new 1` vs `64`), median of `63/(wall64 − wall1)` | **0.88 tok/s** median (0.882 / 0.893 / 0.884), HO-017 §3 |
| **prompt rate** | same wrapper, 512 and 2048, one run each, `--max-new 1`, slope `(N2−N1)/(wall2−wall1)` | **0.30 tok/s** slope (428.671 s / 5609.398 s), HO-017 §3; 4096+1 must **not** be run |
| **memory envelope** | `scripts/gtt_poll.sh` at 0.2 s + `VmHWM` from `/usr/bin/time -v` | order **15 GB** GTT, `VmHWM` **10.36 GiB**, no OOM, `dmesg` clean (HO-017 AC-5/AC-6) — Step A moves this, so it is a *required* re-measure, not a formality |
| **no collateral damage** | Qwen3.6 32-ID regression on both builds (`build-hip/strata` stays `d58ee239…`) | bit-identical to HO-007 (HO-017 AC-7) |
| **mechanism confirmed, not guessed** | re-run this bundle's `scripts/analyze_trace.py` + `call_site_budget.py` on the fixed build and show the dequant class collapsed and the GEMV share moved | this bundle's `call-site-budget.txt` (87.0 % busy; 52.6 % GEMV; 33.1 % dequant) |

---

## 5. What this bundle does **not** claim

- No speedup is claimed for any change; **no change was made**. The gains in §2
  and §4 are projections from measured shares, each with its assumption named.
- The profile is **one host, one pack (Q4_K_M `f00ecd83…`), one engine build
  (`3a763ad6…`), greedy, `--max-context 4096`, prompts ≤ 1024 positions**. The
  traced runs (16 and 128 tokens) are shorter than S6's prompt sweeps; the
  `n_kv > 1024` behaviour is S6's wall-clock evidence, not mine.
- `perf stat` / `perf record` were **not** obtainable here; the CPU numbers come
  from `/proc` tick accounting and the HIP-API trace. No number in this bundle is
  a `perf` number, and no number was extrapolated from the gdb attempt that
  failed (`artifacts/gdb-attempt.txt`).
- The ~20× DeepSeek-vs-Qwen ratio is **S6's measured number**, not re-derived
  here; this bundle only shows which *code-path* features differ
  (`native_mmvq` unused vs used, one-expert-at-a-time vs grouped, no batching vs
  chunked GEMM).
- The `scores[256]` observation in `ds_kernels.cu:37` (indexed to `n_kv` ≤ 4096;
  private memory measured at 1040 B per thread) is **recorded, not characterised**
  — out of scope here, and it needs its own triage by the architect.
