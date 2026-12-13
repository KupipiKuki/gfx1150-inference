# Evidence manifest — HO-STRATA-022

| Field | Value |
|---|---|
| **Handoff** | HO-STRATA-022 — DeepSeek performance fix: LM-head residency + fused decode, P1 |
| **Commit / branch (Strata)** | `strata-022-perf-fix`, cut from `strata-021-attn-scores` @ `23b4ba47be156f84a5edbc0f0411f37ea53cc58b`; Step A `d7ab58ab4`, Step B `9e12096de` (amended once, private un-shared branch, kernel restructure before any measurement — logged in the handoff); tip `9e12096de4771778a85f898c348b1a60059827ce`; diff vs base: 3 files under `src/deepseek/**` (`ds_engine.cu`, `ds_f32_matvec.cu`, `ds_f32_matvec.cuh`), +213/−3 |
| **Commit / branch (workflow)** | `wp/strata-022-perf-fix` (base `main` @ `1b177b4`); handoff `f57c7e5` |
| **Author / date (UTC)** | Primary Coder (`coder-primary`, `alibaba-token-plan/qwen3.8-flash`) / 2026-12-12→13 |
| **Environment** | Linux 7.0.0-42-generic · AMD gfx1150 (Radeon 890M iGPU, Ryzen AI 9 HX 370) · ROCm 10.1 (`/opt/rocm/core-10.1`, HIP 7.16.26385, clang 24.0.0git) · cmake 3.28.3 · gcc 13.3.0 · Python 3.14.10 · 24 cores · RAM 91 GiB, Swap 0 |
| **Working directory** | `/home/kupipi/Documents/git/strata` for engine/oracle commands; `/home/kupipi/Documents/git/gfx1150-inference` for bundle commands |

## 0. What this bundle proves

- **Step A (required)**: `output.weight` (Q6_K, 102,400 × 2048) is dequantised
  ONCE at load into a resident f32 buffer; the LM-head matvec takes the
  unchanged f32 GEMV path; no per-token head dequant. Bit-exact by
  construction (same `D::dequant_to_f32` whole-tensor call, same
  `f32_matvec_raw`, same accumulation order); the trace shows the
  146.8 ms/token `g6553600` dequant class reduced to ONE load-time call.
- **Step B (stretch, shipped after the gate)**: the block decode is fused
  into the GEMV for the pack's quant types {Q5_0, Q8_0, Q4_K, Q6_K} with the
  serial per-row accumulation order preserved; `STRATA_DS_FUSED=0` restores
  the two-pass path in the SAME binary — and the full logits + layer dumps are
  byte-identical between the two (value-level parity, not just argmax).
- **Parity gate**: 0/48 at 16 tokens (both configs), 512-token 280==280,
  Qwen 32 IDs identical on both builds, full-transcript determinism.
- **Measured**: S6-method decode differential (3 pairs, median) before/after;
  512/2048 prompt slope before/after; AC-7 `k_mha_decode` share re-measure on
  the S21 kernel at 1024; GTT/RSS/dmesg envelope.

## 1. Commands

`commands.log` holds the full copy-paste list (cwd, env, exit codes; DEC-055:
captures to `/tmp/opencode/HO-STRATA-022`, bundle written only at commit time;
`;` never `&&`). Key commands:

| # | Command (copy-paste) | CWD | Exit | Output file |
|---|---|---|---|---|
| 1 | `bash scripts/before_measure.sh` (pinned wrapper; warm64 discarded; A/B ×3 @ P1; p512, p2048 @ `--max-new 1`) | Strata | 0 | `artifacts/runs/before/*` |
| 2 | `cmake --build build-deepseek --target strata model_family_test gguf_geometry_test` | Strata | 0 | `artifacts/ac1-build.txt` |
| 3 | AC-7: `SAMPLER=0 TOKENS=$TOK1024 PREFIX="rocprofv3 …" bash scripts/profiled_run_pinnable.sh p1024 1024 1 $S/ac7` (pinned baseline binary `32ca569e…`) | Strata | 0 | `artifacts/ac7/*` |
| 4 | Gate probes: `OUT=$S/probe-{on,off} [STRATA_DS_FUSED=0] bash workflow/evidence/HO-STRATA-019/scripts/gate_regress.sh` (unchanged HO-019 driver) | Strata | 0 | `artifacts/probe-*/token-gate.txt` |
| 5 | Value parity: `bash scripts/bit_compare.sh` (`--dump-logits-full` + `--dump-layers`, fused off vs on, `cmp`) | Strata | 0 | `artifacts/bitcmp/*` |
| 6 | After-queues: `bash scripts/after_measure.sh off; bash scripts/after_measure.sh on` (decode pairs, p512 r1/r2 + oracle + parity_check + determinism, GTT/RSS/dmesg envelope, p2048, call-site budget trace) | Strata + workflow | 0 | `artifacts/runs/after-*/`, `artifacts/envelope-*/`, `artifacts/budget-*/` |
| 7 | `bash scripts/apply_check.sh` (series 0001..0006 tree-identity vs `23b4ba47b`, 0007 `git apply --check` + apply + tree identity vs tip) | workflow | 0 | `patches/apply-check.txt` |
| 8 | `python3 workflow/tools/check_bundle.py workflow/evidence/HO-STRATA-022 --strict` | workflow | 0 | `artifacts/check_bundle.txt` |

## 2. Acceptance criteria ↔ evidence

| # | Criterion | Command / check | Observed | Pass? |
|---|---|---|---|---|
| **AC-1** | Builds; patch applies | cmds 2, 7 | build exit 0; `0007` applies with both tree identities; 3 files, `src/deepseek/**` only, 0 outside | **PASS** |
| **AC-2** | Step A landed | residency line + budget | `output.weight` dequantised once at load (800 MiB); per-token head dequant gone; `k_f32_matvec` **14,905 → 583** calls | **PASS** |
| **AC-3** | Parity (the gate) | cmds 4, 6 | **0/48** both configs; 512 **oracle = r1 = r2 = 280** both; logits `a5f06c6a…` / layers `06b96b60…` byte-identical; Qwen 32 identical; determinism | **PASS** |
| **AC-4** | Measured decode ≥1.10× | cmds 1, 6 | before 0.915 → A-only 1.018 → **A+B 2.172 tok/s**; **2.37× vs before**, 2.13× vs A-only | **PASS** |
| **AC-5** | Step B documented + gated | cmds 4, 5, 6 | kept; bit-identical; `STRATA_DS_FUSED=0` reverts; no reassociation | **PASS** |
| **AC-6** | Envelope | cmd 6 | peak GTT **15,790 MB**; VmHWM 10.4–10.9 GiB; dmesg clean; no OOM | **PASS** |
| **AC-7** | Attention re-measure (F-6) | cmd 3 | `k_mha_decode` 6.253 s = **0.96% at 1024** (not 54.6%) | **PASS** |
| **AC-8** | Evidence gate | cmd 8 | `check_bundle --strict` **PASS** (count in the gate artifact), fixed point | **PASS** |
| **AC-9** | Scope; staging | apply-check §AC-9 | 3 files under `src/deepseek/**`; 0 outside; staging in `/tmp` (DEC-055) | **PASS** |

## 3. Profiles (one profile per observation)

- **P-DS**: gfx1150 / Radeon 890M / Ryzen AI 9 HX 370 / ROCm 10.1 / DeepSeek-MoE-16B-base
  **Q4_K_M** pack `f00ecd83…` / greedy / `--max-context 4096` (build clamp) / block-0
  assertion ON (built in). Engine: BEFORE `32ca569e…` (`23b4ba47b`), AFTER `de2d7744cc222402e161eba93fb8b3f004685c76a421fcaa8fbf1ae8a7f09c03`
  (tip, Steps A+B; `STRATA_DS_FUSED=0` = A-only). All timing pairs ran in one session
  on this host, GPU-serial (no concurrent engine work around timed runs; the GTT poller
  ran only around the dedicated env64 run).
- **P-QW**: same host, Qwen3.6-35B-A3B Q4_K_XL pack, HO-007 command
  `--tokens 760,6511,314,9338,369 --n 32 --max-context 1024`, both builds.

No claim transfers to other quants, families, context lengths beyond the measured
points (5, 512, 1024, 2048), or hardware. Per the guard rails: **no perf claim beyond
this measured profile; no promise of 2–3×.**

## 4. Results ↔ measurements

**Step A (LM-head residency).** `output.weight` (Q6_K, 102,400×2048) dequantised
**once at load** into a resident f32 buffer (800 MiB); every transcript prints
the residency line; the per-token head dequant is gone. Budget (16-token trace):
`k_f32_matvec` **14,905 → 583** calls; the dequant class **10,354 → 22** (residual
one-off load-time calls; no per-token head dequant; the fused path is 10,332
`k_ds_fused_matvec` calls).

**Decode (median of 3 pairs, S6 method):**

| Config | A (1 tok) | B (64 tok) | tok/s |
|---|---|---|---|
| before (S6, in-session) | — | — | 0.915 (1.085/0.915/0.881) |
| A only (`STRATA_DS_FUSED=0`) | 6.31/6.33/6.35 s | 68.7/68.0/68.2 s | 1.018 (1.009/1.022/1.018) |
| **A+B (shipped)** | 3.18/3.18/3.13 s | 32.2/32.0/32.1 s | **2.172** (2.171/2.185/2.172) |

**A+B vs before = 2.37×; A+B vs A-only = 2.13×.**

**Prompt (512→2048 slope):**

| Config | p512 | p2048 | tok/s |
|---|---|---|---|
| before (S21) | 319.2 s | 1198.0 s | 1.748 |
| A only | 300.7 s | 1202.0 s | 1.704 |
| **A+B** | 36.4 s | 153.6 s | **13.11** (7.7× A-only) |

**Parity (the gate):** 0/48 both configs; oracle 280 = r1 280 = r2 280 at 512 on
both; r1/r2 transcripts byte-identical; full logits `a5f06c6a…` and layers
`06b96b60…` byte-identical off vs on; Qwen 32 IDs identical; `build-hip`
`d58ee239…` untouched.

**Envelope:** peak GTT 15,790 MB (both); VmHWM 10.4–10.9 GiB; no OOM; `dmesg`
clean.

**AC-7 (F-6):** on the pinned S21 baseline at 1024, `k_mha_decode` = 6.253 s =
**0.96% of wall** (28,700 calls, avg 0.218 ms) — not HO-020's 54.6%; the block
GEMV/dequant is now ~95% of wall.

## 5. Limits / not tested

- The fused path covers the pack's quant types {6, 8, 12, 14}; other quant types
  keep the untouched two-pass path (fallback in `matvec`/`matvec_slice`).
- `weight_scratch` (839 MB, sized for the old head dequant) REMAINS allocated — the
  handoff's cost model assumes it; shrinking it is a separate, measurable follow-up
  and was NOT done here (no claim either way).
- Context > 4096, batching, grouped GEMM, expert cache, speculation: out of scope.
- Step A applies to the untied-head case (`output.weight` present); the tied path
  was already resident f32 (unaffected, unchanged code).

## 6. Reproduce (QAQC)

```sh
cd /home/kupipi/Documents/git/gfx1150-inference
sha256sum /home/kupipi/Documents/git/strata/build-deepseek/strata   # de2d7744…
sha256sum /home/kupipi/Documents/git/strata/build-hip/strata        # d58ee239…
# decode/parity drivers (the bundle copies the scripts):
bash workflow/evidence/HO-STRATA-022/scripts/after_measure.sh off
bash workflow/evidence/HO-STRATA-022/scripts/after_measure.sh on
bash workflow/evidence/HO-STRATA-022/scripts/apply_check.sh
python3 workflow/tools/check_bundle.py workflow/evidence/HO-STRATA-022 --strict
```

## 7. Statement

- [x] Commands are reproducible.
- [x] Outputs are raw; no paraphrasing.
- [x] No secrets.
- [x] Every claim cites an artifact.
- [x] One profile per claim.
