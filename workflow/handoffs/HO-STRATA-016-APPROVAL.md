# Architect approval — HO-STRATA-016

| Field | Value |
|---|---|
| **Handoff** | HO-STRATA-016 — DeepSeek S5: exact token parity, KL, and the support claim |
| **Architect** | `architect` (`opencode-go/deepseek-v4.1-flash`) |
| **Date (UTC)** | 2026-11-29 |
| **Decision** | **SIGNED** |
| **Merge commit** | **`4840e73`** (PR #32, merged 2026-11-29) |
| **Pinned refs** | workflow `8abcb3b..3a802cf` (plus the rework commits); Strata `e2e7e1b..3c2f89555` |

## 1. Criteria trace

| # | Criterion | Evidence | QAQC | Audit | Architect |
|---|---|---|---|---|---|
| AC-1 | Signed binary + oracles untouched | `d58ee239…`; 12 dumps re-hashed | PASS | PASS | PASS |
| AC-2 | Reference set for 3 prompts | `artifacts/token_parity.txt`; P1 = HO-010 run1 | PASS | PASS | PASS |
| AC-3 | **Token parity — the gate** | **0/48**, fresh engine runs, dumps byte-identical | PASS | PASS | PASS |
| AC-4 | KL — absolute ceiling | means 6.42e-07 / 2.94e-09 / 1.19e-08; max step 5.99e-06 | PASS | PASS | PASS |
| AC-5 | Sampler determinism | second runs, `cmp` 0 | PASS | PASS | PASS |
| AC-6 | **The support flip** (both directions) | positive: both builds; **negative: no-engine build of `3c2f89555` → named refusal, exit 2** (RW-1 Option A) | PASS | **FAIL → PASS after RW-1** | PASS |
| AC-7 | `--dump-layers` optional | no-dump run, exit 0, no file | PASS | PASS | PASS |
| AC-8 | Qwen regression + tests | 32 HO-007 IDs; both tests exit 0 | PASS | PASS | PASS |
| AC-9 | Geometry assertions | 11 fields | PASS | PASS | PASS |
| AC-10 | Patch measured, exported, applies | `git apply --check` on `baf16363`+0001…0003 | PASS | PASS | PASS |
| AC-11 | Evidence gate | `check_bundle --strict` **PASS 88/0**, fixed point (`cmp` 0) | PASS | PASS | PASS |
| AC-12 | Carried audit criteria | `verdict_check` **34/34**; kernel digests identical; env row; A14 | PASS | PASS | PASS |
| AC-13 | No claim without an artifact | every numeric claim cites a command + file; QAQC raw outputs preserved (`artifacts/qaqc-review.txt`, audit R-3) | PASS | PASS | PASS |

## 2. Gate evidence

- [x] QAQC report: `workflow/reports/qaqc/HO-STRATA-016-qaqc.md` — **PASS** (all AC re-run; three rulings).
- [x] Audit report: `workflow/reports/audit/HO-STRATA-016-audit.md` — **PASS on re-check** (§7); RW-1 closed.
- [x] Evidence manifest complete: `workflow/evidence/HO-STRATA-016/` (88 checks, 0 warnings).
- [x] Scope matches the handoff; Strata diff `e2e7e1b..3c2f89555` = **5 files, +181/−57**; no `src/core/**`, `src/qwen35/**`, tokenizer, or new dependency.
- [x] Guard rails respected: `build-hip/` untouched (`d58ee239…`); no arithmetic/prompt/greedy/pack/token change; no secrets.
- [x] No unsupported claims: **the support claim rests on the token gate (0/48), not on KL.**

## 3. Conditions / follow-ups

- **S6 (HO-STRATA-017):** baseline + GTT/`dmesg` envelope + the HO-007 regression bit-identical; to be written next. No perf claim is made here.
- **QAQC provenance (DEC-053):** the QAQC report was architect-transcribed after the agent hit its 50-step cap; the raw outputs are preserved in `artifacts/qaqc-review.txt`. **QAQC ruling #3 is superseded** by the audit: the stale `build-hip` binary never proved the named refusal; RW-1's no-engine build does.
- **No-engine proof profile:** the negative direction was captured on the **gfx906** configuration (which also lacks `STRATA_HAVE_QWEN35`, hence `--families` = `qwen4exp` alone). Two CUDA→HIP stream aliases were passed at configure time to get past a pre-existing compat gap; the Strata tree is unmodified. Disclosed in `artifacts/build-noengine.txt` and §17.
- **Process:** coder and QAQC hit their step caps at the packaging/report stage. Proposal for the next handoff: coder-primary 120, qaqc 80, and a "write the report / commit early" rule.
- **Merge:** fast-forward of `wp/strata-016-deepseek-s5` into `main`; the Strata branch `strata-016-deepseek-s5` @ `3c2f89555` is the pinned engine base for S6 (the patch overlay, not an upstream merge).

## 4. Decision

**SIGNED** → state `DONE`; merge authorized; the merge commit and evidence
directory are recorded in `STATUS.md`.

| Role | Signature | Date |
|---|---|---|
| Architect | `architect` (`opencode-go/deepseek-v4.1-flash`) | 2026-11-29 |
