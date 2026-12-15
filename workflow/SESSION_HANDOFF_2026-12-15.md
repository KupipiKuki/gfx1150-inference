# Project state handoff — 2026-12-15 (held until January)

**Paste this file into a new session with the `architect` agent selected.**
Reading order: this file → `STATUS.md` → `DECISIONS.md` (DEC-047…059) → the
latest handoffs (HO-020, HO-021, HO-022) → `OT-STRATA-002` (the project audit).

---

## 1. Where the project is

```text
workflow main       55d2b69   (handoff merge; code state 4f5524a — HO-022 PR #46, #47)
Strata              strata-022-perf-fix @ 9e12096de   (Step A d7ab58ab4, Step B 9e12096de)
build-deepseek      de2d7744cc222402e161eba93fb8b3f004685c76a421fcaa8fbf1ae8a7f09c03
build-hip (signed)  d58ee2398596d1a100c15d5b9459e24bd86854cb5e5fb7ce88dbc6c7ed9f5858  (never rebuilt)
families (engine)   qwen4exp  qwen35moe  deepseek
```

Both working trees are **clean**. Branches: workflow `main` + two archived
branches (`archive/handoff-only-2026-12-11`, `archive/session-handoff-2026-11-23`);
Strata `main` + `strata-022-perf-fix`. No worktrees beyond the main one.

## 2. What is proven (signed, owner-accepted)

| Claim | Evidence |
|---|---|
| Qwen3.6-35B-A3B baseline | HO-007 (32 tokens, ~20 tok/s) |
| DeepSeek-MoE-16B **correctness** (owner-accepted 2026-12-12) | HO-016 **0/48** token gate; HO-021 **512-token parity 280==280**; KL inside DEC-047; the flip proven both ways |
| DeepSeek **baseline** | HO-017: 0.88 tok/s decode / 0.30 tok/s prompt (pre-021), GTT order 15 GB, HO-007 bit-identical |
| Fit guard (OOB) | HO-019: `n_prompt + max_new > min(--max-context, 4096)` refused before allocation; 5/5; 0/48 |
| Attention score buffer | HO-021: `scores[256]` → dynamic shared `4·n_kv`; 512 parity; 0/48; bit-identical where the old kernel was defined |
| **Performance** | HO-022: decode **0.915 → 2.172 tok/s (2.37×)**; prompt **1.704 → 13.105 tok/s (7.7×)**; attention now **0.96%** at 1024 (was 54.6% pre-021); 0/48; 512 parity; logits/layers byte-identical; GTT 15,790 MB |
| Project audit | `OT-STRATA-002` (qwen4-max): **PASS WITH CONDITIONS**; F-1 (owner acceptance) closed; the conditions are in §5 |

The DeepSeek support claim is a **correctness** claim. The performance is now
2.17 tok/s decode / 13.1 tok/s prompt on this host — usable for batch work, not
for an interactive coding seat.

## 3. The chain, in order

| HO | What | State |
|---|---|---|
| 012 | S1–S3 recognition, geometry, refusal | DONE |
| 014 / 015 | S4a/S4b layer parity | DONE |
| 016 | S5 token parity, KL, the support flip | DONE |
| 017 | S6/S7 baseline, GTT/`dmesg`, HO-007 regression | DONE |
| 019 | Fit guard (OOB at `n_prompt + max_new > 4096`) | DONE |
| 021 | Attention `scores[256]` overflow | DONE |
| 020 | Performance diagnosis (GPU-bound 87%, LM head 43.4%) | DONE |
| 022 | Performance fix: LM-head residency + fused decode | **DONE, SIGNED, MERGED** |

Open: **HO-018 OLMoE** (held), **`qwen4exp`** (unmeasured), the local-seat pilot.

## 4. Decisions in force (recent)

| DEC | Meaning |
|---|---|
| 047 | KL is an absolute ceiling (mean ≤1e-2, step ≤1e-1 vs exact-f32); tokens are the gate |
| 048 | "The family runs" = dispatch without `--parity-run`; `--families` compile-time scoped |
| 052 | Seats re-seated (2026-11-29); usage checkpoints per iteration |
| 053 | QAQC report transcribed by the architect once (disclosed); audit corrected ruling #3 |
| 055 | Evidence scripts stage to `/tmp`; never write into a committed bundle |
| 056 | Auditor → `qwen4-max` (the project audit) |
| 057 | Owner accepts the DeepSeek correctness claim + the audit decisions; branches archived |
| 058 | Token plan exhausted → free `opencode` seats (tried; the free tier then exhausted) |
| **059** | **Seats return to `opencode-go`:** architect `deepseek-v4.1-flash`, coders `qwen3.8-flash`, QAQC `glm-5.3-flash`, auditor `minimax-m3.1-flash` |

**Token plan returns 2026-12-27.** Restore the token-plan seats then if desired.

## 5. Open items (carry into January)

1. **Token plan / seats (DEC-059):** the current map is `opencode-go` (metered;
   the usage checkpoint applies). The free tier and the token plan are exhausted;
   the token plan resets 2026-12-27. The auditor `minimax-m3.1-flash` is a
   fallback, not the strongest seat (R3) — restore `qwen4-max` when available.
2. **OLMoE (HO-018, held):** needs a **pre-tokenizer and a family path** (DEC-032);
   an owner scope decision is required.
3. **`qwen4exp`:** supported (`--families`), **unmeasured** — a cheap baseline
   (pack + HO-007-style run), no engine work.
4. **Residual 839 MB `weight_scratch`:** the head is resident but the old scratch
   is still allocated (HO-022 condition C-2) — a separate measurable cleanup.
5. **S21 C-2:** `red[256]` ↔ `blockDim.x = 256` coupling — carried, not fixed;
   the fused kernel extends no coupling.
6. **Evidence coverage (C-5):** the HO-022 before-queue raw runs, AC-7 kernel CSV,
   token-gate transcripts and `hashes-notes.txt` are named but not all stored;
   the next bundle stores them. The oracle binary `/tmp/opencode/oracle_s5` was
   cleaned from the host — the reference lines are in HO-016.
7. **Context 4096:** correctness is proven at **512** (HO-021) plus the fit guard;
   1024/2048/4095 have not been live-tested after S21. The attention knee at
   `n_kv ≈ 497` is measured but unexplained; after S21 attention is 0.96% at
   1024 (not a bottleneck).
8. **Larger performance:** the next steps (grouped GEMM, expert cache, batching)
   are a bigger effort than HO-022; 2.17 tok/s decode remains far below Qwen3.6.
9. **Local-seat pilot:** the assessment (`14-local-agent-seats.md`) is on the
   archived branch; the 128 GB/64 GB boxes are unused; `qwen3next` (Qwen3-Coder-Next)
   is not runnable in Strata.
10. **Exact-f32 pack** `/tmp/opencode/deepseek-moe-16b-f32.gguf` (65.5 GB) was
    kept until the HO-022 parity gate was signed — that gate is signed; the
    owner may delete it (regenerable).

## 6. Repository state

- **Clean.** `git status --porcelain` empty in both repos.
- Workflow: `main` @ `4f5524a`; remote `origin/main` + the two `archive/*`
  branches; the merged work-package/merge branches were pruned.
- Strata: `main` (upstream) + `strata-022-perf-fix` @ `9e12096de`; ancestor
  branches pruned; `build-hip` (signed) and `build-deepseek` (current) kept.
- Evidence bundles are in `workflow/evidence/HO-STRATA-016/…022/`; reports in
  `workflow/reports/qaqc/` and `workflow/reports/audit/`.

## 7. First message (copy-paste)

```text
Resume the Strata project. Read workflow/SESSION_HANDOFF_2026-12-15.md, then
STATUS.md and DECISIONS.md (DEC-047…059). Verify the pins: workflow main 55d2b69 (code state 4f5524a),
Strata strata-022-perf-fix @ 9e12096de, build-deepseek de2d7744…,
build-hip d58ee239…, --families qwen4exp qwen35moe deepseek. Both repos clean.
Seats are opencode-go (DEC-059); the token plan returns 2026-12-27 — restore it
if I ask. Do not treat the HO-022 free-seat reviews as stronger than they were;
the architect verified. Next decisions: OLMoE (HO-018, held), qwen4exp baseline,
the residual 839 MB scratch, and the C-5 evidence-coverage fixes.
```
