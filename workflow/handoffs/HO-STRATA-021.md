# HO-STRATA-021 — Attention score buffer overflow (n_kv > 256)

| Field | Value |
|---|---|
| **ID** | HO-STRATA-021 |
| **Type** | ARCHITECT_TO_CODER |
| **State** | **DONE** (2026-12-09, **SIGNED**) — attention score buffer fixed; 512 parity 280==280; 0/48; 79/0. Approval `workflow/handoffs/HO-STRATA-021-APPROVAL.md`; see §11, §13, §14 |
| **Created / updated (UTC)** | 2026-12-04 / 2026-12-04 |
| **From → To** | Architect → Primary Coder (`coder-primary`) |
| **Work package** | `strata-021-attn-scores` |
| **Branch (workflow)** | `wp/strata-021-attn-scores` / base `main` @ `f02fe95` |
| **Branch (Strata)** | `strata-021-attn-scores`, cut from `strata-019-ds-fit-guard` @ `20bd0c5b1` |
| **Priority / timebox** | **P0** · 2 working days |
| **Predecessors** | HO-STRATA-020 (diagnosis found it), HO-STRATA-019 (base) |
| **Decisions** | DEC-047, DEC-048, DEC-052, DEC-053, DEC-054 |

## 0. The defect

`src/deepseek/ds_kernels.cu:37` declares a fixed **`float scores[256]`** and
indexes it with `scores[p]` for `p < n_kv` (`:45`, `:51`, `:57`, `:66`). The
engine's context is up to **4096**, so any attention call with `n_kv > 256`
writes and reads **past the array** — undefined behaviour on a stack/local
buffer. The S5/S6 evidence used ≤16 tokens, so the token gate never fired it;
the HO-STRATA-020 1024-token diagnosis did.

**This is a correctness bug, not a performance detail.** The engine claims a
4096 context; above 256 it is unsafe and its outputs are unverified. The
2.56× prompt-cost knee at `n_kv ≈ 497` may be a symptom, but that is not the
reason to fix it.

## 1. Scope (in)

- Replace the fixed `scores[256]` with a structure that is safe for
  `n_kv` up to `max_context` (4096). Two acceptable designs — the coder
  chooses and states why:
  - **(A) block-per-head, dynamic shared memory:** one block per head, the
    scores buffer sized from the batch's `n_kv` (≤ 4096 floats = 16 KB shared),
    parallel over positions; preserves the two-pass max/exp/weighted order;
  - **(B) streaming online softmax** with one thread per head: `O(head_dim)`
    state, single pass, no scores array; changes the arithmetic order.
- Whatever the design, the contract is the **tests**, not the algorithm:
  - the 16-token token gate stays **0/48**;
  - a **512-token prompt + 1 token** matches the Q4_K oracle's token (the first
    point at 2× the old array size);
  - Qwen 32 IDs unchanged on both builds.
- Export `patches/0006-attn-scores.patch`; it must apply on `0001…0005`.

## 2. Out of scope

- The performance work (LM head residency, fused decode) — that is HO-STRATA-022
  and comes **after** this fix.
- Lifting the 4096 clamp, long context, other families, serving.
- A performance claim: the fix may change speed; measure and record it, do not
  claim it.

## 3. Inputs

| Input | Path / hash |
|---|---|
| Strata base | `/home/kupipi/Documents/git/strata` @ `20bd0c5b1` (`strata-019-ds-fit-guard`) |
| The defect | `src/deepseek/ds_kernels.cu:37,45,51,57,66`; launch at `ds_engine.cu:392` |
| Diagnosis of record | branch `wp/strata-020-perf-diagnosis`, `workflow/handoffs/HO-STRATA-020.md` (read via `git show`) |
| 512-token prompt | `workflow/evidence/HO-STRATA-017/prompts/prompt_512.tokens` (reuse; same pattern) |
| Oracle | `/tmp/opencode/oracle_s5`, `LD_LIBRARY_PATH=/tmp/opencode/llama-ref/build/bin` |
| Pack | Q4_K_M `f00ecd83…` |

## 4. Acceptance criteria

| # | Criterion | Command / check | Expected |
|---|---|---|---|
| **AC-1** | Builds; patch applies | rebuild `build-deepseek`; `git apply --check 0006` on `20bd0c5b1`+`0001…0005` | builds; applies |
| **AC-2** | **No fixed 256 buffer** | code review + `grep "scores\[256\]"` | absent; the buffer is sized from `n_kv`/`max_context` or streaming (cite lines) |
| **AC-3** | **512-token correctness** | engine `--tokens <512> --max-new 1` vs the oracle `--tokens <512> --n 1` | identical token; the run completes without corruption |
| **AC-4** | Token gate unchanged | P1/P2/P3 × 16 | **0/48** |
| **AC-5** | Qwen regression | 32 IDs on `build-deepseek`; `build-hip` `d58ee239…` | identical; untouched |
| **AC-6** | Determinism | 512 twice, or 16 twice | identical |
| **AC-7** | Patch measured | `git diff --stat 20bd0c5b1`; cumulative | only `src/deepseek/**`; stated |
| **AC-8** | Evidence gate | `check_bundle --strict` | PASS, fixed point |
| **AC-9** | No perf claim; no unrelated change | diff/claims review | recorded, not claimed; no Qwen/generic path change |

## 5. Evidence required

`workflow/evidence/HO-STRATA-021/`: `manifest.md`, `commands.log`,
`test-output.txt`, `artifacts/` (the 512 engine/oracle transcripts, the 16-token
gate, the Qwen regression, the code excerpt showing the new buffer), `patches/0006-attn-scores.patch`
+ `apply-check.txt`, `hashes.txt`, `hashes-notes.txt`.

The 512-token parity is the load-bearing proof: same tokens, both sides.

## 6. Guard rails

- Touch only `src/deepseek/**` (`ds_kernels.cu`; `ds_engine.cu` only if the
  launch/buffer changes). If the fix needs `src/core/**` or `src/program/**`,
  **stop and raise a deviation**.
- No change to the arithmetic that S5/S6 signed at 16 tokens; the token gate is
  the guard.
- Do not rebuild `build-hip/` (`d58ee239…`).
- No perf/quality claim; no new dependency; no secrets.
- If the 512 parity fails, record it — do not tune the prompt or the greedy
  rule to pass it.

## 7. Dependencies / blockers

| Dependency | Owner | Status |
|---|---|---|
| Diagnosis | Architect | CODER_DONE on `wp/strata-020-perf-diagnosis` |
| Guard base | Architect | signed/merged (`HO-019`) |
| Oracle + 512 prompt | environment | present |

## 8. Definition of Ready — MET

- [x] ID/type/from/to/title; branches and base named
- [x] Scope/out-of-scope explicit; the defect pinned to lines
- [x] Inputs linked
- [x] Every criterion has a command/check
- [x] Evidence requirements runnable
- [x] Guard rails explicit
- [x] Dependencies resolved
- [x] Priority/timebox set (P0)
- [x] No open `NEEDS_INFO`

## 9. Definition of Done

- [x] AC-1…AC-9 run; raw output in `test-output.txt` (all PASS; AC-8 count in §13/manifest)
- [x] No `scores[256]`; the buffer is safe to `max_context` (`grep` exit 1; cites in `artifacts/ac2-buffer.txt`)
- [x] 512-token parity vs the oracle (280 == 280); 0/48 at 16; Qwen identical
- [x] Patch 0006 exported and applies (tree identity both ends, `patches/apply-check.txt`)
- [x] `check_bundle --strict` PASS, fixed point (`artifacts/check_bundle.txt`)
- [x] `CODER_DONE`; the `CODER_TO_QAQC` record attached (§13)

## 10. Signatures

| Role | Name/agent | Date | Decision |
|---|---|---|---|
| Sender (Architect) | `architect` (`opencode-go/deepseek-v4.1-flash`) | 2026-12-04 | **READY** |
| Receiver (Coder) | `coder-primary` (`alibaba-token-plan/qwen3.8-flash`) | 2026-12-04 | **ACCEPTED → CODER_DONE** |

## 11. Log

- 2026-12-04 Architect: created `READY` (P0). The diagnosis found a fixed
  256-float score array indexed to `n_kv` up to 4096. Correctness first; the
  performance fix waits.
- 2026-12-04 Coder: **accepted**, DoR checked in full (§8): every field present,
  Strata base verified at `20bd0c5b1` (tip of `strata-019-ds-fit-guard`, tree
  clean, `git status --porcelain` empty); binaries match §3 pins — pre-fix
  `build-deepseek/strata` `3a763ad6…`, signed control `build-hip/strata`
  `d58ee239…`, oracle `a9575ffd…`, pack `f00ecd83…`; `prompt_512.tokens`
  present (512 IDs, `184bd6ed…`). Every AC has a runnable command. State →
  `IN_PROGRESS`. Branch `strata-021-attn-scores` cut from `20bd0c5b1`;
  workflow branch `wp/strata-021-attn-scores` @ `4c021cc`.
- 2026-12-04 Coder: **design chosen — (A) block-per-head with dynamic shared
  memory**, with an extra discipline the handoff allows and (B) cannot offer:
  every *order-sensitive* step (exp+sum pass, per-d weighted accumulation,
  per-position dot chain) stays in the original scalar **IEEE order**, so the
  new kernel is not merely gate-equivalent but **bit-identical per value** to
  the S5/S6 kernel wherever that one was defined (n_kv ≤ 256); only the
  order-free steps (per-score dots across positions, elementwise exp/scale,
  set-based `fmaxf`) are parallelised. Chosen over (B) because (B) changes the
  arithmetic order at every n_kv — an unnecessary risk against AC-4/AC-6 for a
  P0 safety fix. Buffer: one block per head, `4*n_kv` ≤ 16 KB dynamic shared
  (n_kv ≤ 4096 by the engine clamp, < 48 KB default — no attribute opt-in);
  the 256-float local array is gone. Files: `ds_kernels.cu`, `ds_kernels.cuh`
  (comment), `ds_engine.cu` (launch line only). No `src/core/**` or
  `src/program/**` change — no deviation needed.
- 2026-12-04 Coder: **all AC run — CODER_DONE.** AC-1 build exit 0 (only the
  pre-existing `teacher_mode` warning); patch 0006 exported and `git apply
  --check` exit 0 with tree identity at both ends. AC-2 `grep scores[256]`
  exit 1 (absent, comments included); buffer `extern __shared__ float scores[]`
  sized `4*n_kv` at the launch (`ds_engine.cu:398`), safe to `max_context` 4096
  by the cited chain. AC-3 **512 engine token 280 == oracle token 280**.
  AC-4 token gate **0/48**, engine+oracle lines reproduce the signed HO-016
  artifacts 3/3. AC-5 Qwen 32 ids identical on `build-deepseek` and to the
  untouched `build-hip` (`d58ee239…` unchanged after all runs). AC-6 the two
  512 runs are byte-identical full transcripts (`cmp` exit 0). AC-7 diff is
  `src/deepseek/**` only (+74/−14). AC-8 `check_bundle --strict` PASS, fixed
  point. AC-9 no perf/quality claim (512 walls 5m8.810s / 5m10.077s recorded,
  profile P-DS-512). Rebuild from the final commit reproduces binary `32ca569e…`
  exactly. No deviation; no `src/core`/`src/program` change; `build-hip` not
  rebuilt. State → `CODER_DONE`; `CODER_TO_QAQC` record attached (§13).
- 2026-12-04 Coder (additive): evidence gate closed — `check_bundle --strict`
  **PASS (79 checks, 0 warnings)**, fixed point by `cmp` exit 0 of a fresh run
  vs `artifacts/check_bundle.txt` (iterations 77 → 79 → stable; raw
  `commands.log` §AC-8). Workflow commit chain on `wp/strata-021-attn-scores`:
  `060517b` accept → `18021f5` patch + r1 → `e9f7580` captures + CODER_DONE
  record (pinned) → gate-iteration commits thereafter (tip in `git log`).

## 12. Task map after this handoff

| Stage | Handoff | Gate | State |
|---|---|---|---|
| **Attention safety** | **this file** | 512-token parity; 0/48; Qwen identical | **READY** |
| Perf fix | HO-STRATA-022 (on the corrected kernel) | measured improvement | not written |
| Diagnosis | HO-STRATA-020 | review/sign pending | CODER_DONE |
| OLMoE | HO-STRATA-018 (held) | tokenizer + family path | held |

## 13. CODER_TO_QAQC record

| Field | Value |
|---|---|
| From → To | Primary Coder → QAQC |
| Date (UTC) | 2026-12-04 |
| Branch (workflow) | `wp/strata-021-attn-scores` (base `main` @ `f02fe95`; handoff `4c021cc`; acceptance `060517b`; captures `18021f5`; capture-commit pinned in `hashes-notes.txt` §Commit pins) |
| Branch (Strata) | `strata-021-attn-scores` @ `23b4ba47be156f84a5edbc0f0411f37ea53cc58b` (cut from `strata-019-ds-fit-guard` @ `20bd0c5b1`; diff 3 files `src/deepseek/**` +74/−14) |
| Evidence | `workflow/evidence/HO-STRATA-021/` |
| Gate results | AC-1 build exit 0 + patch applies (tree identity exact, `c0ba8f64`/`dccf5b01`) · AC-2 `grep scores[256]` exit 1, dynamic smem `4*n_kv` ≤ 16 KB safe to 4096 · AC-3 **512 token 280 == oracle 280** · AC-4 token gate **0/48** · AC-5 Qwen 32 ids == HO-007, `build-hip` `d58ee239…` unchanged · AC-6 two 512 runs `cmp` exit 0 · AC-7 only `src/deepseek/**` · AC-8 `check_bundle --strict` PASS fixed point · AC-9 no claim, no unrelated change |
| QAQC must re-run | `bash workflow/evidence/HO-STRATA-021/scripts/apply_check.sh` (all exit 0, both tree identities) · rebuild `build-deepseek` (targets strata/model_family_test/gguf_geometry_test; expect binary `32ca569e…`) · `bash workflow/evidence/HO-STRATA-021/scripts/run_engine_p512.sh r1` then `run_oracle_p512.sh` then `parity_check.sh` (**280 == 280**) · `bash workflow/evidence/HO-STRATA-019/scripts/gate_regress.sh` + `python3 workflow/evidence/HO-STRATA-019/scripts/gate_check.py <OUT>/runs` (**0/48**) · `sha256sum build-hip/strata` (`d58ee239…`) · `grep -rn 'scores\[256\]' src/deepseek/` (exit 1) · `python3 workflow/tools/check_bundle.py workflow/evidence/HO-STRATA-021 --strict` |

## 14. Sign-off — SIGNED (2026-12-09)

- **QAQC:** PASS (`glm-5.3`) — re-derived `32ca569e…`, 512 parity 280==280,
  r1/r2 byte-identical, 0/48, Qwen identical, patch identities, 79/0.
- **Audit:** PASS (`minimax-m3.1-flash`) — line-by-line kernel-order review,
  513-position parity, 66/66 hashes, patch body == `git format-patch`.
- **Fix:** dynamic shared `4·n_kv` (≤ 16 KB) at the single launch site;
  bit-identical where the old kernel was defined (n_kv ≤ 256).
- **Conditions:** C-1 evidence scripts stage to `/tmp` (DEC-055); C-2 the
  `red[256]`/blockDim coupling carries into HO-022; C-3 the claim is bounded to
  where the old kernel was defined.
- **Merge:** PR to `main`; Strata `strata-021-attn-scores` @ `23b4ba47b` is the
  base for HO-STRATA-022.
