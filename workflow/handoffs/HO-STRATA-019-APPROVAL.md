# Architect approval — HO-STRATA-019

| Field | Value |
|---|---|
| **Handoff** | HO-STRATA-019 — DeepSeek context fit guard (the OOB bug S6 found) |
| **Architect** | `architect` (`opencode-go/deepseek-v4.1-flash`) |
| **Date (UTC)** | 2026-12-03 (signed) · 2026-12-04 (merged) |
| **Decision** | **SIGNED** |
| **Merge commit** | **`a8536d5`** (PR #36, merged 2026-12-04) |
| **Pinned refs** | workflow `wp/strata-019-ds-fit-guard` @ `63181a9` (base `76e734e`); Strata `strata-019-ds-fit-guard` @ `20bd0c5b1` (base `3c2f89555`) |

## 1. Criteria trace

| # | Criterion | Evidence | QAQC | Audit | Architect |
|---|---|---|---|---|---|
| AC-1 | Builds; patch applies | `0005` applies on `3c2f89555`+`0001…0004`; tree identity `515815d5…` | PASS | PASS | PASS |
| AC-2 | **The guard fires** | `4096+1`, `4095+2`, `5000+1`, `5+5000` → exit 2, named message, no `after model load`, ~100 ms | PASS | PASS | PASS |
| AC-3 | Positive control | `5+64` → exit 0, 64 ids, first 16 = S5 P1 | PASS | PASS | PASS |
| AC-4 | Token gate unchanged | **0/48** | PASS | PASS | PASS |
| AC-5 | Qwen regression | 32 IDs identical on `build-deepseek`; `build-hip` `d58ee239…` | PASS | PASS | PASS |
| AC-6 | Tests | `model_family_test`, `gguf_geometry_test` exit 0 | PASS | PASS | PASS |
| AC-7 | Patch measured | Strata diff **only** `src/deepseek/ds_engine.cu` +21 | PASS | PASS | PASS |
| AC-8 | Evidence gate | `check_bundle --strict` **PASS 71/0**, fixed point; 57/57 hashes | PASS | PASS | PASS |
| AC-9 | No unrelated change; no claim | single-file diff; no perf/quality claim | PASS | PASS | PASS |

## 2. Gate evidence

- [x] QAQC report: `workflow/reports/qaqc/HO-STRATA-019-qaqc.md` — **PASS** (first FAIL was the F-1 script reproduction defect; RW-1 closed and re-checked).
- [x] Audit report: `workflow/reports/audit/HO-STRATA-019-audit.md` — **PASS**; independent coverage added (`--max-context 2048`/1024 windows; `2000+48 = 2048` accepted — no over-refusal).
- [x] Evidence manifest complete: `workflow/evidence/HO-STRATA-019/` — 71 checks, 0 warnings, fixed point.
- [x] Scope: only `src/deepseek/ds_engine.cu`; no arithmetic/prompt/greedy/pack change; `build-hip` untouched.
- [x] No secrets; no unsupported claims.

## 3. The fix

`ds_engine.cu:695–714`, before `load_model()` (`:723`): `ctx = min(--max-context, 4096)`; refuse `max_new > ctx || n_prompt > ctx − max_new` with a named, actionable message and exit 2. The predicate is logically `n_prompt + max_new > ctx`; no overflow (`||` short-circuits). The clamp is unchanged.

## 4. Conditions / follow-ups

- **C-1 (record):** the "no boundary-accept run at exactly 4096" limitation stays visible — a 4095-token prefill is tens of minutes at the S6 prompt rate; the positive control plus the guard inequality cover it. (A-2 corrected the loose "~79 s" wording.)
- **C-2 (suggestion, non-blocking):** the guard has **no CI coverage** (Strata's `check.yml` never references the deepseek path). Factoring the predicate into a unit-testable function with a no-GPU/no-weights test, and optionally adding the ~100 ms header-only refusals to the gfx1150 lane, is a follow-up.
- **Process:** the QAQC FAIL was an *evidence* defect (the driver was not cwd-independent), not a guard defect. It is closed with both invocations proven and the records corrected.

## 5. Merge note

One GPU check run (01:10) failed **only at the "Upload the GPU lane logs"
step** — the test steps passed; the retry (01:14) passed fully and the merge
used that run. Not a correctness failure.

## 6. Decision

**SIGNED** → state `DONE`; merge authorized; the merge commit and evidence
directory are recorded in `STATUS.md`.

| Role | Signature | Date |
|---|---|---|
| Architect | `architect` (`opencode-go/deepseek-v4.1-flash`) | 2026-12-03 |
