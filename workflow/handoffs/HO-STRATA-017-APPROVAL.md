# Architect approval — HO-STRATA-017

| Field | Value |
|---|---|
| **Handoff** | HO-STRATA-017 — DeepSeek S6/S7: baseline, GTT/`dmesg` envelope, HO-007 regression |
| **Architect** | `architect` (`opencode-go/deepseek-v4.1-flash`) |
| **Date (UTC)** | 2026-11-30 |
| **Decision** | **SIGNED** |
| **Merge commit** | **`640a8c9`** (PR #34, merged 2026-11-30) |
| **Pinned refs** | workflow `wp/strata-017-s6-envelope` @ `2ed2612` (base `fcc1a7e`); Strata **read-only** `3c2f89555` |

## 1. Criteria trace

| # | Criterion | Evidence | QAQC | Audit | Architect |
|---|---|---|---|---|---|
| AC-1 | Engine + binaries pinned | `3c2f89555` clean; `8b84f55a…`, `d58ee239…` | PASS | PASS | PASS |
| AC-2 | 64 greedy tokens, deterministic | 4 sequences `cmp` 0; first 16 = S5 P1 | PASS | PASS | PASS |
| AC-3 | Decode baseline (external differential) | **0.882 / 0.893 / 0.884 → median 0.88 tok/s**; audit live pair 0.8819 | PASS | PASS | PASS |
| AC-4 | Prompt baseline (time-boxed) | wall(512) 428.671 s, wall(2048) 5609.398 s; slope **0.30 tok/s**; **4095 not measured, stated** | PASS | PASS | PASS |
| AC-5 | GTT / RSS envelope | peak GTT **order 15 GB**; `VmHWM` 10.36 GiB; no OOM | PASS | PASS | PASS |
| AC-6 | `dmesg` health | no new lines; `amdgpu` grep none | PASS | PASS | PASS |
| AC-7 | HO-007 regression, bit-identical | 32 IDs `diff` 0 on **both** builds | PASS | PASS | PASS |
| AC-8 | Evidence gate | `check_bundle --strict` **PASS 86/0**, fixed point (`cmp` 0) | PASS | PASS (82 at the time) | PASS (86 at sign-off) |
| AC-9 | No claim without an artifact; one profile | every number cites a command + file; P-DS / P-QW separate | PASS | PASS | PASS |
| AC-10 | No source change | Strata `git diff --stat 3c2f89555` empty; `build-hip` unchanged | PASS | PASS | PASS |

## 2. Gate evidence

- [x] QAQC report: `workflow/reports/qaqc/HO-STRATA-017-qaqc.md` — **PASS**.
- [x] Audit report: `workflow/reports/audit/HO-STRATA-017-audit.md` — **PASS**, 8 minor findings (A-1…A-8), none blocking.
- [x] Evidence manifest complete: `workflow/evidence/HO-STRATA-017/` — **86 checks, 0 warnings**, fixed point.
- [x] Scope matches the handoff; no source change; no new dependency; no secrets.
- [x] Guard rails respected; `build-hip` untouched; 4096+1 never run.
- [x] The numbers are recorded honestly: raw walls, failed launches kept, the 4095 omission stated, the performance gap is the headline.

## 3. The baseline of record (one profile)

**P-DS:** gfx1150 / Radeon 890M / Ryzen AI 9 HX 370 / ROCm 10.1 / DeepSeek-MoE-16B Q4_K_M / greedy / `--max-context 4096`.

| Metric | Value |
|---|---|
| Decode | **0.88 tok/s** median (0.882 / 0.893 / 0.884) |
| Prompt | **0.30 tok/s** slope 512→2048 (superlinear: 0.84 → 2.74 s/position) |
| Peak GTT | **order 15 GB** (sampling-limited) |
| `VmHWM` | 10.36 GiB |
| `dmesg` | clean; no reset |

**P-QW:** Qwen3.6-35B-A3B Q4_K_XL / 32 tokens — bit-identical to HO-007 on both builds.

## 4. Conditions / follow-ups

1. **Performance gap — separate handoff.** 0.88 tok/s decode / 0.30 tok/s prompt is ~20× below Qwen3.6 on the same host. This is the **baseline of record**, not a target; fixing it is a new performance handoff, not S6.
2. **OOB engine bug — separate bugfix handoff.** `src/deepseek` clamps `max_context` to 4096 with **no fit guard**; `n_prompt + max_new > 4096` writes past the KV cache. **Not exercised** by S6; this sign-off does not clear it.
3. **The 4095 omission stays on the record.** AC-4 covers 512→2048 only; no 4096-context prompt rate may be implied.
4. **Minor corrections made at sign-off:** audit A-4's band corrected to 1.119–1.134 s/pos; the QAQC and audit reports committed; the gate re-converged at **86/0** (the coder's stored artifact said 82 — four files were tracked after the last hash regeneration; no claim depends on the count).
5. **Wording:** "order 15 GB" for GTT, "0.30 tok/s" for the prompt slope, "~1.1 s/position" for decode.
6. **Merge:** PR to `main`; the Strata tree stays read-only at `3c2f89555` (no engine change in this handoff).

## 5. Decision

**SIGNED** → state `DONE`; merge authorized; the merge commit and evidence
directory are recorded in `STATUS.md`.

| Role | Signature | Date |
|---|---|---|
| Architect | `architect` (`opencode-go/deepseek-v4.1-flash`) | 2026-11-30 |
