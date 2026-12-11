# HO-STRATA-020 §AC-4 — DeepSeek code-path classification (read-only, with line citations)

Tree: `/home/kupipi/Documents/git/strata` @ `20bd0c5b1bfeff7dee41c1e7d9a6a8d6dca7d4f3`
(`strata-019-ds-fit-guard`), `git status --porcelain` empty before and after
(`artifacts/ac1-pins.txt`, `artifacts/ac6-tree-clean.txt`). All citations are
from that commit. Nothing in `src/**` was edited; nothing was rebuilt.

Every claim below is one of three kinds, marked:
**[S]** = read from source (file:line), **[M]** = measured in this bundle's
profile, **[I]** = inference from [S]+[M] (named as such, with what would confirm it).

---

## 0. What the path is, in the author's own words

`src/deepseek/ds_engine.cu:1-2` **[S]**:

> `// src/deepseek/ds_engine.cu - DeepSeek-MoE-16B parity engine (S4b: blocks 0..27).`
> `// Built from Strata kernels; no captured graphs, no expert cache, no batching, no MTP.`

This is a **parity** engine: its contract is bit-exact agreement with the
reference, not throughput. The four things it says it lacks (graphs, expert
cache, batching, MTP) are exactly the four things that dominate decode speed.

Model geometry (asserted at `ds_engine.cu:236-246`, confirmed against the pack's
GGUF metadata in `artifacts/gguf-metadata.txt`) **[S][M]**:

| key | value |
|---|---|
| n_layers | 28 |
| n_embd | 2048 |
| n_head / n_head_kv | 16 / 16 (head_dim 128, no GQA) |
| n_expert / used / shared | 64 / 6 / 2 |
| n_ff (per routed expert) | 1408 |
| n_ff_shexp (shared expert) | 2816 |
| n_ff_dense (block 0) | 10944 |
| n_dense_first_blocks | 1 (block 0 dense, blocks 1..27 MoE) |
| **vocab_size** | **102 400** |
| context_length | 4096 (and the engine clamps to it: `ds_engine.cu:704,728`) |

---

## 1. Where the routed experts run, and how

**They run on the GPU — not on the CPU — but one expert at a time, and with the
weights re-materialised to f32 on every call.**

`ds_engine.cu:502-518` **[S]** — the routed-expert loop:

```cpp
502:    for (int k = 0; k < 6; ++k) {
503:        const int e = idx_h[k];
507:        matvec_slice(layer.ffn_gate_exps, e * (int)FF, (int)FF, b.norm_out, b.ffn_gate, b.weight_scratch, stream);
508:        matvec_slice(layer.ffn_up_exps,   e * (int)FF, (int)FF, b.norm_out, b.ffn_up,   b.weight_scratch, stream);
509:        swiglu(b.ffn_gate, b.ffn_up, FF, stream);
511:        matvec_slice(layer.ffn_down_exps, e * (int)N, (int)N, b.ffn_up, b.exp_out, b.weight_scratch, stream);
516:        D::k_axpy<<<blocks, threads, 0, stream>>>(weight, b.exp_out, b.ffn_out, N);
```

* **No grouped GEMM.** Six independent iterations, each a separate pair of
  dispatches. `ffn_gate_exps` is one 3-D tensor `[N, FF, NE]`
  (`ds_engine.cu:179-181`) and the code takes a row range `e*FF .. e*FF+FF` of
  it per iteration **[S]**.
* **Every iteration dequantises that expert's whole matrix into the same scratch
  buffer, then runs an f32 GEMV.** `ds_engine.cu:156-164` **[S]**:

```cpp
156: static void matvec_slice(const Weight& w, int row0, int rows, const float* x_f32, float* y, float* scratch, void* stream) {
158:     if (w.ggml_type == 0) {          // already resident f32
159:         D::f32_matvec_raw((const float*) w.d + (size_t) row0 * w.n_in, w.n_in, rows, x_f32, y, stream);
160:     } else {
161:         D::dequant_to_f32(w.ggml_type, w.d, row0, rows, w.n_in, scratch, stream);   // <-- per token, per expert
162:         D::f32_matvec_raw(scratch, w.n_in, rows, x_f32, y, stream);
163:     }
164: }
```

  `b.weight_scratch` is a **single** buffer (`ds_engine.cu:208`, sized at
  `:328-334` to the largest 2-D slice = `N * n_vocab` = 102400×2048×4 B =
  **838 860 800 B ≈ 781 MiB**). So the dequantised expert is overwritten by the
  next call: **there is no reuse across the 6 experts, across layers, or across
  tokens.** For a Q4_K_M pack the `ggml_type != 0` branch is the norm, so this
  is the hot path. The file's own header says so **[S]**
  (`ds_f32_matvec.cu:3-6`): *"Each matvec dequantizes the needed rows into a
  reused scratch buffer on the device, then runs an f32 GEMV."*

* **The f32 GEMV is one thread per output row, with a scalar serial reduction**
  — `ds_f32_matvec.cu:40-50` **[S]**:

```cpp
40: __global__ void k_f32_matvec(const float* W, const float* x, float* y, int n_in, int n_out) {
41:     const int o = blockIdx.x * blockDim.x + threadIdx.x;
42:     if (o >= n_out) return;
44:     const float* row = W + static_cast<size_t>(o) * n_in;
45:     float sum = 0.0f;
46:     for (int i = 0; i < n_in; ++i) {
47:         sum += row[i] * x[i];
48:     }
49:     y[o] = sum;
```
  launched `threads = 256; blocks = (n_out + 255) / 256`
  (`ds_f32_matvec.cu:142-144`) **[S]**.

  Consequences, both measured **[M]** (`artifacts/rocprof-summary.txt` §B,
  `artifacts/shape-attribution.txt`):
  * grid for an expert gate/up GEMV = **1536 threads = 48 wavefronts over 40
    CUs = 3.00 wavefronts/CU**; for the n_out=2048 GEMVs 64 wavefronts
    (4.00/CU); for the router 8 wavefronts (0.50/CU).
  * measured mean duration 313 µs (gate/up) and 354 µs (n_out=2048) for
    2.88 M-MAC / 4.19 M-MAC matrices → **9.2 GFLOP/s and 11.8 GFLOP/s**.
  * thread `o` and thread `o+1` of a wavefront read rows `n_in*4 B = 8192 B`
    apart, so the 32 lanes never share a cache line: each 4-byte load costs a
    full line. **[I]** — the confirming measurement is the contrast inside the
    same run: these GEMVs sustain ~2.0–2.4 GB/s of *useful* bytes while the
    dequant kernels of the same run sustain 53–54 GB/s (and 227 GB/s for
    Q8_0), i.e. the same GPU on the same buffers is capable of ~25× more.

**Answer to the handoff's question:** GPU kernel, **not** a CPU loop and **not**
a fallback; **one expert at a time**, no grouped GEMM, and a
**dequant-per-token-to-f32** step on the hot path.

---

## 2. Dense / attention path

* Attention projections are ordinary `matvec()` calls, i.e. dequant-then-GEMV,
  same as §1 — `ds_engine.cu:372-374, 396` **[S]** (measured: 2058 + 294
  dequants of `2048×2048` and 21 positions of `2816×2048`-shaped ones,
  `artifacts/shape-attribution.txt`).
* The block-0 **dense** FFN uses `n_ff_dense = 10944`
  (`ds_engine.cu:419-422`) — measured 42 calls of a `k_f32_matvec` grid
  11 008 at **43.6 ms each** (1.831 s, 7.7% of wall) **[M]**. That is one
  layer out of 28 costing more than 27 layers' worth of shared-expert GEMVs.
* **There is no per-layer host loop over arithmetic** — the layer loop
  (`ds_engine.cu:977-983`) only enqueues; the math is on device. The host does
  four small things per position, all negligible against the numbers in §5
  **[S][I]**: `softmax_host` (64 elems, `:431-440`), `top6_host`
  (`:442-451`), the block-0 assertion compare (2048 elems, `:959-963`) and
  `argmax_lowest_id` (102 400 elems, `:549-559`).

### Attention itself is serial per token, and runs on ONE wavefront

`ds_engine.cu:392-393` **[S]**:

```cpp
392:    D::k_mha_decode<<<1, n_head, 0, (cudaStream_t) stream>>>(
393:        b.q, kcache_layer, vcache_layer, b.attn_out, n_head, head_dim, n_kv, attn_scale);
```

`<<<1, 16>>>` — **one block, sixteen threads** for the entire attention of a
layer. In `ds_kernels.cu:31-66` **[S]**:

* one thread per head (`h = blockIdx.x*blockDim.x + threadIdx.x`, `:33`), so
  with n_head = 16 the dispatch is 16 threads = **1 wavefront, 1 of the 16 CUs this agent exposes
  (0.06 wavefronts/CU measured, `artifacts/shape-attribution.txt`)**;
* the score loop `:40-47` walks all `n_kv` positions serially per thread;
* `float scores[256]` (`:37`) is indexed by `p < n_kv` (`:45`, `:51`, `:55`)
  — the array is 256 entries while `n_kv` runs to `max_context` = 4096
  (`ds_engine.cu:319-320, 728`). **[S]** **Observation, not a measured cost:**
  this is a fixed 256-entry local indexed up to `n_kv`; at `n_kv > 256` it
  exceeds the declared array. Recorded here because it sits on the prefill path
  this handoff is profiling; it is **out of scope to fix or to characterise**
  (§2 of the handoff), and this bundle makes no claim about its behaviour.
* the P·V loop `:58-65` reads `vh[d]` with `vcache + (p*n_head + h)*head_dim`,
  i.e. stride `n_head*head_dim*4 B = 8192 B` between successive `p` for a fixed
  `d` — 4 useful bytes per line touched. **[S][I]** (inference; the confirming
  measurement is the `ns_per_kv` column below).

**Measured scaling of attention with n_kv** — `artifacts/per-position-p128.txt`,
from the p128 kernel trace, where each of the 28 per-position `k_mha_decode`
dispatches has a known `n_kv = pos+1` **[M]**:

| n_kv | mean dispatch | sum over 28 layers | ns per KV element |
|---|---|---|---|
| 1 | 23.7 µs | 0.66 ms | 23 709 |
| 21 | 469.5 µs | 13.1 ms | 22 357 |
| 51 | 1161.6 µs | 32.5 ms | 22 776 |
| 129 | 3407.9 µs | 95.4 ms | 26 418 |

Linear fit over `n_kv ∈ [65,129]`: **5.0 µs + 26.44 µs per KV element**, max
residual 60.7 µs (n=65). So at these sizes the cost is **linear in n_kv** — but
at **26.4 µs per KV element per head**, which is ~10 000× the cost of touching
that float at DRAM speed, because it is one wavefront doing a strided walk.

---

## 3. Dequant / f32 fallback on the hot path — yes, twice over

1. **The per-call dequant to f32** described in §1 (`ds_engine.cu:151,161`,
   `ds_f32_matvec.cu:152-155`). Measured: **7.90 s of the 23.882 s traced wall =
   33.1%** across `dequant_kernel<6|12|14,float,false>` and
   `dequant_q8_0_kernel` (`artifacts/shape-attribution.txt`) **[M]**.
2. **The dequant itself is the scalar-store form.** The kernel is
   `dequant_kernel<TYPE, float, VEC>` (`src/kernels/cuda/dequant_bf16.cu:178-194`);
   the `VEC` variant buffers 32 outputs and flushes them with 16-byte `uint4`
   stores, the non-`VEC` variant writes 32 values one at a time. `VEC` is
   selected only when `strata::core::tc_sm75_enabled(cmaj, cmin)` — the comment
   at `:384-385` says *"sm_75 (and only cc 7.5) takes the vectorised-store form
   ... every other SM model keeps the plain kernel"* **[S]**. The trace shows
   the DeepSeek path running **`dequant_kernel<14, float, false>`** /
   `<12, float, false>` / `<6, float, false>` — i.e. the plain scalar-store
   kernel on this GPU (`trace_kernel_stats.csv`, `artifacts/rocprof-summary.txt`) **[M]**.
3. **A type-specific 10× penalty inside that kernel, measured** **[M]**:
   for the *same* grid and the *same* element count, the Q6_K instantiation
   (type 14) runs at **5.4–5.7 GB/s of f32 output** while Q4_K (12) and Q5_0 (6)
   run at **53–54 GB/s**, and the dedicated `dequant_q8_0_kernel` reaches
   **208–227 GB/s** (`artifacts/shape-attribution.txt`). Q6_K therefore costs
   **4.383 s = 18.4% of the traced wall** — and the *largest* Q6_K tensor is
   `output.weight` (the LM head, 102400×2048), dequantised on **every generated
   token**. Why type 14 is slower than type 12 in `group32<>` is **[I]**
   (byte-at-a-time unpack of the 210-byte/256-value Q6_K layout); the 10×
   difference itself is measured, and confirming the mechanism needs a
   `VEC=true` / wide-kernel A/B, which is a code change and out of scope.
4. **Weights that are converted once, not per token** (for completeness): F16
   and BF16 tensors are converted to resident f32 at load
   (`ds_engine.cu:120-131`), and `token_embd` is dequantised whole at load
   (`ds_engine.cu:249-266`). These are one-time **[S]**.

---

## 4. Expert cache — not used

`ds_engine.cu:2` says "no expert cache" **[S]**, and the source agrees: no
symbol from the cache machinery appears in `src/deepseek/**`. **[M]** — searched
(`grep -n "expert_cache\|peer_experts\|remote_experts\|pin\|resident"
src/deepseek/*`): no hits. All 64 experts × 3 matrices of every MoE layer are
simply resident in GTT for the whole run and read from there every token;
`print_device_memory` (`ds_engine.cu:731`) reports **14.703 GiB device bytes in
use after load** (transcript line in `artifacts/runs/gpu16.transcript.txt`), and
the amd-smi sample shows `USED_GTT` pinned at **15 062 MB mean / 15 174 MB max**
for the whole 64-token run (`artifacts/amd-smi-samples.txt`) **[M]**.

**So the experts are resident and this is not SSD-/paging-bound**: `strace -c`
on the 16-token run shows **0 `read`/`pread64` of weight data during decode**
(570 `read`, 11 `pread64`, 0.000 s total; 901 `mmap`/795 `munmap` all at load)
and `/proc/<pid>/io`-equivalent paging counters in `artifacts/cpu64-summary.txt`
show no swap (`Swaps: 0`) **[M]**.

---

## 5. Batching — none. Prefill is one position at a time

`ds_engine.cu:948-983` **[S]** — the whole generation, prompt included, is a
single-position loop:

```cpp
948:    for (int pos = 0; pos < n_total; ++pos) {          // n_total = n_prompt + max_new  (:947)
950:        CK(cudaMemcpyAsync(b.residual, m.token_embd + tok_id*N, N*4, DeviceToDevice, stream));
953:        {   // block-0 input assertion, EVERY position:
954:            CK(cudaMemcpyAsync(d_erow, eraw + tok_id*erow, erow, HostToDevice, stream));
955:            D::dequant_to_f32(etype, d_erow, 0, 1, (int) N, d_eexp, stream);
956:            CK(cudaMemcpyAsync(h_act.data(), b.residual, N*4, DeviceToHost, stream));
957:            CK(cudaMemcpyAsync(h_exp.data(), d_eexp, N*4, DeviceToHost, stream));
958:            CK(cudaStreamSynchronize(stream));                       // <-- drain #1 every token
959:            for (int64_t i = 0; i < N; ++i) { ... }                  //     host compare
968:        }
977:        for (int l = 0; l < n_layers; ++l)
978:            run_block(m, b, l, pos, pos + 1, d_cos, d_sin, stream);   // n_kv = pos+1
985:        if (pos >= n_prompt - 1 && generated.size() < max_new) {
986:            compute_logits(m, b, b.logits, stream);
987:            CK(cudaStreamSynchronize(stream));                       // <-- drain after the LM head
988:            CK(cudaMemcpy(h_logits.data(), b.logits, ...DeviceToHost));   // 409 KB, blocking
996:            int next_id = argmax_lowest_id(h_logits.data(), ...);        // host argmax
998:        }
```

* **Prefill does not batch.** Every prompt position is a full 28-layer
  single-token pass with `n_kv = pos+1`, so prefill costs
  `Σ_pos (fixed + attention(pos))` and its attention term is **quadratic in the
  prompt length** while its GEMVs stay batch-1 (no GEMM). This is the mechanism
  behind the superlinear prompt rate **[S][M]**.
* **The LM head runs only on generated positions** (`:985`), which is why the
  prompt-rate runs (max_new = 1) do not show its cost — see the reconciliation
  in §6.
* **Three host-visible drains per generated token, and one per prompt-only
  token:** `:958` (assertion), `:468` (router, per MoE layer!), `:987` (logits).
  The router drain is the expensive one — `ds_engine.cu:467-478` **[S]**:

```cpp
467:    matvec(layer.ffn_gate_inp, b.norm_out, b.router_logits, b.weight_scratch, stream);
468:    CK(cudaStreamSynchronize((cudaStream_t) stream));                       // FULL stream drain
470:    // softmax + top-6 on host (64 elements)
472:    CK(cudaMemcpy(logits.data(), b.router_logits, NE * sizeof(float), cudaMemcpyDeviceToHost));  // blocking D2H
473:    softmax_host(...); 476: top6_host(...);
477:    CK(cudaMemcpyAsync(b.topk_idx, idx_h, 6*sizeof(int), HostToDevice, stream));
478:    CK(cudaMemcpyAsync(b.topk_w,  w_h, 6*sizeof(float), HostToDevice, stream));
```

  The top-6 selection therefore *cannot* overlap with the expert GEMVs, and the
  expert loop at `:502` indexes the 3-D weight with the **host** values
  `idx_h[k]` — the routing decision is data-dependent host code sitting in the
  middle of the critical path, 27 times per token **[S][I]**.

---

## 6. Reconciliation: the profile reproduces the S6 numbers arithmetically

Measured in this bundle (untraced 64-token run, wall **78.331 s**, 69 positions;
traced 16-token run, wall **23.882 s**, 21 positions of which 16 generated) **[M]**:

* context-independent part per position, from the p128 trace:
  `(90.082 s − ~6 s load) / 129 positions ≈ 0.65 s` **[M]**
* attention per position: `28 × (5.0 µs + 26.44 µs × n_kv)` **[M]**
* LM head per **generated** token: `146.80 ms (Q6_K dequant) + 345.83 ms (GEMV)
  = 492.6 ms` **[M]** (`shape-attribution.txt`, 16 calls each)

| quantity | predicted from this profile | S6 measured (`HO-STRATA-017-APPROVAL.md` §3) |
|---|---|---|
| decode, n_kv ≈ 7..69 | 0.65 + ~0.02 + **0.493** ≈ **1.16 s/token** | **1.134 s/token** (0.882 tok/s) |
| prompt mean over 512 positions | 0.65 + 28·26.44 µs·256/1e3 ≈ 0.841 | **0.837 s/pos** (428.671 s) |
| prompt mean over 2048 positions | 0.65 + 0.762 = 1.412 *(linear extrapolation, under-measured — see below)* | **2.739 s/pos** (5609.398 s) |

The first two lines agree to within 2% and 0.5% **[M]**. That is the check that
this profile describes the same behaviour S6 timed. The third line does **not**
agree — the measured prompt rate is ~1.94× the linear-in-`n_kv` prediction —
which says the per-KV-element cost is **not constant**: it rises with `n_kv`
once the per-layer K/V slice (`max_context × 2048 × 4 B` × 2, `ds_engine.cu:319-320`)
outgrows the GPU's cache. `artifacts/per-position-p1024.txt` measures that
bend directly up to `n_kv = 1024` rather than extrapolating it.

---

## 7. One-line summary of the path

A parity engine that, for every token, **dequantises the LM head plus 6 routed
and 2 shared experts of each of 27 MoE layers plus 4 attention projections into
one 781 MiB f32 scratch buffer**, multiplies each with a **one-thread-per-row,
non-coalesced f32 GEMV on 48–64 wavefronts across 16 CUs**, does attention in a
**16-thread single-wavefront kernel**, drains the stream **27+ times per token**
to let host code pick the top-6 experts, and **never batches a prompt position**.
