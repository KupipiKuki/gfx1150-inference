# Architect approval — HO-STRATA-022

| Field | Value |
|---|---|
| **Handoff** | HO-STRATA-022 — DeepSeek performance fix: LM-head residency + fused decode |
| **Architect** | `architect` (`opencode-go/deepseek-v4.1-flash`) |
| **Date (UTC)** | 2026-12-14 |
| **Decision** | **SIGNED** |
| **Merge commit** | **`0d51bba`** (PR #46, merged 2026-12-14) |
| **Pinned refs** | workflow `wp/strata-022-perf-fix` @ `115f0cc`; Strata `strata-022-perf-fix` @ `9e12096de` (base `23b4ba47b`) |

## 1. Criteria trace

| # | Criterion | Evidence | QAQC | Audit | Architect |
|---|---|---|---|---|---|
| AC-1 | Builds; patch applies | `0007` applies with both tree identities; 3 files `src/deepseek/**` | PASS | PASS | PASS |
| AC-2 | Step A landed | `output.weight` resident f32 (800 MiB); `k_f32_matvec` 14,905→583; dequant 10,354→22 one-off | PASS | PASS | PASS |
| AC-3 | Parity (the gate) | **0/48**; **512 280==280**; logits `a5f06c6a…` / layers `06b96b60…` byte-identical; Qwen 32 identical | PASS | PASS | PASS |
| AC-4 | Measured decode ≥1.10× | **0.915 → 2.172 tok/s = 2.37×** (audit 2.245; QAQC 2.232 — same band) | PASS | PASS | PASS |
| AC-5 | Step B documented + gated | kept; bit-identical; `STRATA_DS_FUSED=0` reverts | PASS | PASS | PASS |
| AC-6 | Envelope | peak GTT 15,790 MB; VmHWM 10.4–10.9 GiB; dmesg clean | PASS | PASS | PASS |
| AC-7 | Attention re-measure (F-6) | `k_mha_decode` 0.96% at 1024 (not 54.6%) | PASS | PASS | PASS |
| AC-8 | Evidence gate | `check_bundle --strict` **97/0**, fixed point; 88/88 hashes | PASS | PASS | PASS |
| AC-9 | Scope; staging | only `src/deepseek/**`; staging in `/tmp` (DEC-055) | PASS | PASS | PASS |

## 2. The result

**Step A:** `output.weight` (Q6_K, 102,400×2048) dequantised once at load into a
resident f32 buffer (800 MiB); the per-token head dequant is gone.
**Step B:** the block decode is fused into the GEMV, order-preserving; full
logits and layers are byte-identical.

| Metric | Before | After (A+B) | Ratio |
|---|---|---|---|
| Decode | 0.915 tok/s | **2.172 tok/s** | **2.37×** |
| Prompt (512→2048) | 1.704 tok/s | **13.105 tok/s** | **7.7×** |
| Peak GTT | — | 15,790 MB | — |
| Attention (1024) | 54.6% (HO-020, pre-021) | **0.96%** (S21) | — |

**No 2–3× promise is made; the 2.37× / 7.7× are the measured numbers on this
profile.** The residual 839 MB `weight_scratch` remains allocated (disclosed).

## 3. Gate evidence

- [x] QAQC report: `workflow/reports/qaqc/HO-STRATA-022-qaqc.md` — **PASS** (`opencode/nemotron-3.5-super-vl-free`).
- [x] Audit report: `workflow/reports/audit/HO-STRATA-022-audit.md` — **PASS** (`opencode-go/minimax-m3.1-flash`).
- [x] Evidence manifest complete: 97 checks, 0 warnings, fixed point.
- [x] No source change outside `src/deepseek/**`; `build-hip` untouched.

## 4. Conditions / follow-ups

- **C-1 (seat caveat):** the token plan was exhausted (DEC-058); QAQC ran on the
  free `nemotron`, the auditor on `opencode-go/minimax` (DEC-059), the coder on
  the remaining token-plan session. The free-seat quality is unproven; the
  architect's own verification plus both independent re-runs are the counterweight.
- **C-2:** the residual 839 MB `weight_scratch` stays; shrinking it is a separate
  measurable follow-up.
- **C-3:** S21 C-2 (`red[256]` ↔ `blockDim.x = 256`) is carried, not fixed here;
  the fused kernel is one-thread-per-row and extends no coupling.
- **C-4:** the architect completed the packaging after the coder's step cap and
  the quota exhaustion; this sign-off is not a second review.
- **C-5 (evidence coverage):** the audit noted the before-queue raw runs, the
  AC-7 kernel CSV, the token-gate transcripts and `hashes-notes.txt` are named in
  the manifest but not all stored as separate files; the results survive as raw
  quoted lines in `commands.log`. Store them in the next bundle. The oracle
  binary (`/tmp/opencode/oracle_s5`) was cleaned from the host; the oracle
  reference lines are in the signed HO-016 bundle, and the 0/48 substance was
  re-confirmed against them.

## 5. Decision

**SIGNED** → state `DONE`; merge authorized; the merge commit and evidence
directory are recorded in `STATUS.md`.

| Role | Signature | Date |
|---|---|---|
| Architect | `architect` (`opencode-go/deepseek-v4.1-flash`) | 2026-12-14 |
