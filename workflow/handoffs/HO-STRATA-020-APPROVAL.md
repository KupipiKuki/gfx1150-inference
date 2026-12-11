# Architect approval — HO-STRATA-020

| Field | Value |
|---|---|
| **Handoff** | HO-STRATA-020 — DeepSeek performance diagnosis (find the 0.88 tok/s hotspot) |
| **Architect** | `architect` (`opencode-go/deepseek-v4.1-flash`) |
| **Date (UTC)** | 2026-12-11 |
| **Decision** | **SIGNED** |
| **Merge commit** | **`e6fb8d7`** (PR #41, merged 2026-12-11) |
| **Pinned refs** | workflow `wp/strata-020-perf-diagnosis` @ `3f52c8c` (base `f02fe95`); Strata **read-only** `20bd0c5b1` |

## 1. Criteria trace

| # | Criterion | Evidence | QAQC | Audit | Architect |
|---|---|---|---|---|---|
| AC-1 | Pins; read-only tree | `20bd0c5b1` clean; `3a763ad6…`; `d58ee239…`; 11 pins | PASS | PASS | PASS |
| AC-2 | CPU profile | `perf` denied verbatim (`paranoid=4`); HIP-API trace + ltrace + `/proc`; no invented IPC | PASS | PASS | PASS |
| AC-3 | GPU profile | `rocprofv3`: 87.0% busy, zero overlap; `k_f32_matvec` 52.6%, dequant 33.1%; `amd-smi` samples | PASS | PASS | PASS |
| AC-4 | Code-path classification | experts one-at-a-time (`:502-518`), dequant scratch (`:151,161`), `<<<1,16>>>` (`:392`), no batching (`:948-983`), `native_mmvq.hpp:11` unused | PASS | PASS | PASS |
| AC-5 | Ranked hypotheses | ≥3 with for/against, projected gains, floors, risks; 6 refuted kept | PASS | PASS | PASS |
| AC-6 | No source change | Strata diff empty; `build-hip` `d58ee239…` | PASS | PASS | PASS |
| AC-7 | Evidence gate | `check_bundle --strict` **PASS 88/0**, fixed point; 68/68 hashes | PASS | PASS | PASS |
| AC-8 | No claim beyond evidence | every number cites a command + file; no "faster" claim | PASS | PASS | PASS |

## 2. The diagnosis (of record)

**GPU-bound, zero overlap (one stream):** kernel time 87.0% of the 23.882 s
traced run; `k_f32_matvec` **52.6%** (14,905 launches); dequant-to-f32 **33.1%**;
host core in `hipStreamSynchronize` 84.9%. **LM head 492.6 ms per generated**
token (146.8 ms Q6_K dequant + 345.8 ms f32 GEMV) = **43.4%**. **Attention is
serial per token** (16 threads = 1 wavefront on 1 of 16 CUs); at 1024 tokens it
is 54.6% of the wall, with a measured **knee at n_kv ≈ 497** (26.17 → 66.87 µs
per KV element). Experts are resident (GTT flat ~15 GB, no swap). No grouped
GEMM, no expert cache, no batching; `native_mmvq.hpp` is included and never
called.

**Recommended fix (for HO-STRATA-022):** keep `output.weight` resident
(bit-exact, ~1.15×) then fuse the block decode into the GEMV (floor 1.49×,
plausible 2–3×), measured against the S6 baseline and the 0/48 gate.

## 3. Gate evidence

- [x] QAQC report: `workflow/reports/qaqc/HO-STRATA-020-qaqc.md` — **PASS**.
- [x] Audit report: `workflow/reports/audit/HO-STRATA-020-audit.md` — **PASS**.
- [x] Evidence manifest complete: 88 checks, 0 warnings, fixed point.
- [x] No source change; no performance claim; `perf` denial verbatim.

## 4. Conditions / follow-ups

- **C-1/C-2/C-4 corrected at sign-off:** `hashes-notes` "exactly" scoped to the
  full pinned trace; the ltrace 42.7% labelled as the launch family
  (`hipLaunchKernel` alone 9.88%; rocprofv3 2.0%); the 40-CU occupancy labels
  fixed to the 16-CU values (3.00/4.00/0.50/0.06 wfx/CU); H5's count
  ~218,000. The corrected values strengthen the conclusion; no AC changes.
- **C-3 resolved:** the S20 branch predated HO-021; `main` was merged in, so the
  workflow repo now carries HO-021's handoff, evidence and DEC-055.
- **DEC-055** applies from HO-022: evidence scripts stage to `/tmp`
  (`assemble-test-output.sh` writing into its own bundle was the S20 instance).
- **`shape-attribution.txt`** came from an ad-hoc grouper that was not committed;
  carry a committed grouper into HO-022 if it is cited again.
- **`scores[256]`** was found here and is **fixed by HO-021** (`23b4ba47b`); the
  diagnosis's mention is historical.

## 5. Decision

**SIGNED** → state `DONE`; merge authorized; the merge commit and evidence
directory are recorded in `STATUS.md`.

| Role | Signature | Date |
|---|---|---|
| Architect | `architect` (`opencode-go/deepseek-v4.1-flash`) | 2026-12-11 |
