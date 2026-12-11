# Architect approval — HO-STRATA-021

| Field | Value |
|---|---|
| **Handoff** | HO-STRATA-021 — Attention score buffer overflow (n_kv > 256) |
| **Architect** | `architect` (`opencode-go/deepseek-v4.1-flash`) |
| **Date (UTC)** | 2026-12-09 |
| **Decision** | **SIGNED** |
| **Merge commit** | **`0ff7e5a`** (PR #39, merged 2026-12-09) |
| **Pinned refs** | workflow `wp/strata-021-attn-scores` @ `c099690` (base `f02fe95`); Strata `strata-021-attn-scores` @ `23b4ba47b` (base `20bd0c5b1`) |

## 1. Criteria trace

| # | Criterion | Evidence | QAQC | Audit | Architect |
|---|---|---|---|---|---|
| AC-1 | Builds; patch applies | recompile re-derives `32ca569e…`; `0006` applies with both tree identities | PASS | PASS | PASS |
| AC-2 | No fixed 256 buffer | `grep 'scores\[256\]'` exit 1; dynamic shared `4·n_kv` at the single launch site | PASS | PASS | PASS |
| AC-3 | **512-token correctness** | oracle **280** == engine r1 **280**; 513 positions, max abs diff 0; r1 == r2 byte-identical | PASS | PASS | PASS |
| AC-4 | Token gate | **0/48** | PASS | PASS | PASS |
| AC-5 | Qwen regression | 32 IDs identical; `build-hip` `d58ee239…` | PASS | PASS | PASS |
| AC-6 | Determinism | r1/r2 `cmp` 0 | PASS | PASS | PASS |
| AC-7 | Patch measured | 3 files, `src/deepseek/**` only, +74/−14 | PASS | PASS | PASS |
| AC-8 | Evidence gate | `check_bundle --strict` **PASS 79/0**, fixed point; 66/66 hashes | PASS | PASS | PASS |
| AC-9 | No perf claim; no unrelated change | recorded, not claimed; no Qwen/generic change | PASS | PASS | PASS |

## 2. Gate evidence

- [x] QAQC report: `workflow/reports/qaqc/HO-STRATA-021-qaqc.md` — **PASS** (three minor findings, none blocking).
- [x] Audit report: `workflow/reports/audit/HO-STRATA-021-audit.md` — **PASS**.
- [x] Evidence manifest complete: `workflow/evidence/HO-STRATA-021/` — 79 checks, 0 warnings.
- [x] Scope: `src/deepseek/**` only; `build-hip` untouched; no secrets.

## 3. The fix

`k_mha_decode` replaced the fixed `float scores[256]` with dynamic shared memory
sized `4·n_kv` (≤ 16 KB at the 4096 clamp) at the single launch site; the
order-sensitive steps keep the original scalar IEEE order, so the kernel is
**bit-identical to the signed S5/S6 kernel wherever it was defined (n_kv ≤
256)**, and safe above. The `red[256]` ↔ `blockDim.x = 256` coupling remains
(C-2).

## 4. Conditions / follow-ups

- **C-1 (process, DEC-055):** evidence scripts must stage mutable outputs to
  `/tmp`; `apply_check.sh` writing into the committed bundle is forbidden from
  HO-STRATA-022 on.
- **C-2:** the `red[256]` ↔ `blockDim.x = 256` coupling is carried into
  HO-STRATA-022 (it reworks this kernel).
- **C-3:** the claim is "bit-identical **where the old kernel was defined**",
  not unconditional (`fmaxf` ±0.0 edge).
- The 513–4096 arm is inspection-only (the 4096 clamp chain and the shared
  size), not a live 4096-token parity run.

## 5. Decision

**SIGNED** → state `DONE`; merge authorized; the merge commit and evidence
directory are recorded in `STATUS.md`.

| Role | Signature | Date |
|---|---|---|
| Architect | `architect` (`opencode-go/deepseek-v4.1-flash`) | 2026-12-09 |
