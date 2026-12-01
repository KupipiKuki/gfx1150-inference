# HO-STRATA-019 — DeepSeek context fit guard (the OOB bug S6 found)

| Field | Value |
|---|---|
| **ID** | HO-STRATA-019 |
| **Type** | ARCHITECT_TO_CODER |
| **State** | **IN_PROGRESS** (2026-11-30) — accepted by `coder-primary`; small safety fix; no arithmetic change |
| **Created / updated (UTC)** | 2026-11-30 / 2026-11-30 |
| **From → To** | Architect → Primary Coder (`coder-primary`) |
| **Work package** | `strata-019-ds-fit-guard` |
| **Branch (workflow)** | `wp/strata-019-ds-fit-guard` / base `main` @ `76e734e` |
| **Branch (Strata)** | `strata-019-ds-fit-guard`, cut from `strata-016-deepseek-s5` @ `3c2f89555` |
| **Priority / timebox** | P1 · 1 working day |
| **Predecessors** | HO-STRATA-017 (S6/S7) — found the defect |
| **Decisions** | DEC-047, DEC-048, DEC-052, DEC-053 |

## 0. The defect

S6 found that the DeepSeek path **has no fit guard**. `generate.cpp` dispatches to
`strata::deepseek::run()` (≈:3711) **before** the generic check at ≈:4931, so a
request with `n_prompt + max_new > 4096` reaches `alloc_buffers()` with
`max_context = min(--max-context, 4096)` and the attention reads/writes past the
KV cache. S6 never exercised it; this handoff makes the engine **refuse** such a
request before allocating anything.

**The fix is a guard, not a feature.** It does not lift the 4096 clamp, does not
change performance, and does not touch the arithmetic.

## 1. Scope (in)

- In `src/deepseek/ds_engine.cu`, **in the validation block before
  `load_model()`** (currently ≈:683–691), add:
  - compute `ctx = min<int64_t>(o.max_context, 4096)`;
  - if `o.max_new > ctx` or `(int64_t)o.tokens.size() > ctx - o.max_new`, print a
    **named, actionable** refusal on stderr and `return 2`.
  - The message must name the prompt length, `--max-new`, the 4096-token cap,
    and the remedy (shorten the prompt or reduce `--max-new`). It must appear
    **before** `load_model`, so no model is loaded and no KV/attention buffer is
    touched.
- Optionally a one-line notice when `--max-context` is clamped to 4096 (the
  refusal message already names the cap; do not add noise otherwise).
- Negative tests (committed script): `4096 + 1`, `4095 + 2`, `5000 + 1` each
  exit **2** with the message and **no** `after model load` line, in **< 5 s**
  (the dispatch reads the GGUF header only).
- Positive control: `5 + 64` still runs (exit 0).
- The S5/S6 regressions: token gate **0/48**, Qwen 32 IDs unchanged, tests
  green, `check_bundle --strict`.
- Export `patches/0005-ds-fit-guard.patch`; it must apply on `0001…0004`.

## 2. Out of scope

- Lifting the 4096 clamp, context > 4096, or any performance work.
- The generic (Qwen) fit check at `generate.cpp:4931` — it stays as is.
- Any change to the arithmetic, prompts, greedy rule, pack, token count, or
  `src/core/**`/`src/qwen35/**`.
- Rebuilding `build-hip/`.

## 3. Inputs

| Input | Path / hash |
|---|---|
| Strata base | `/home/kupipi/Documents/git/strata` @ `3c2f89555` (branch `strata-016-deepseek-s5`) |
| Patch series | `workflow/evidence/HO-STRATA-016/patches/0001…0004` (the `0004` is 2 mails) |
| DeepSeek pack | Q4_K_M `f00ecd83…` |
| S6 finding | `workflow/handoffs/HO-STRATA-017.md` §11, `workflow/reports/audit/HO-STRATA-017-audit.md` (condition 2) |
| Engine build | `build-deepseek/strata` `8b84f55a…` (rebuild after the fix; `build-hip` untouched) |

## 4. Acceptance criteria

| # | Criterion | Command / check | Expected |
|---|---|---|---|
| **AC-1** | Builds; patch applies | rebuild `build-deepseek`; `git apply --check 0005` on `3c2f89555`+`0001…0004` | builds; applies |
| **AC-2** | **The guard fires** | `4096 + 1`, `4095 + 2`, `5000 + 1` | exit **2**; the named message; **no** `after model load` line; < 5 s each |
| **AC-3** | Positive control | `P1 + 64` (`--max-new 64`) | exit 0; 64 tokens; first 16 = S5 P1 |
| **AC-4** | Token gate unchanged | S5 P1, `--max-new 16`, engine vs Q4_K oracle | **0/48** |
| **AC-5** | Qwen regression unchanged | 32 IDs on `build-deepseek`; `build-hip` still `d58ee239…` | identical to HO-007 |
| **AC-6** | Tests | `model_family_test`, `gguf_geometry_test` | exit 0 |
| **AC-7** | Patch measured | `git diff --stat 3c2f89555`; cumulative vs `baf16363` | only `src/deepseek/ds_engine.cu` (+ the test script); cumulative stated |
| **AC-8** | Evidence gate | `check_bundle --strict` | PASS, fixed point |
| **AC-9** | No unrelated change; no claim | diff review; one profile | only the guard; no perf/quality claim |

## 5. Evidence required

`workflow/evidence/HO-STRATA-019/`: `manifest.md`, `commands.log`,
`test-output.txt`, `artifacts/` (the three refusals + the positive run + the
regressions), `patches/0005-ds-fit-guard.patch` + `apply-check.txt`,
`scripts/test_fit_guard.sh` (the negative/positive test), `hashes.txt`,
`hashes-notes.txt`.

The **raw refusal text** and the **absence of `after model load`** are the proof
that the guard fires before allocation. Keep them verbatim.

## 6. Guard rails

- Touch **only `src/deepseek/ds_engine.cu`** (and a test script in this bundle).
  If the guard seems to need `src/program/generate.cpp` or a shared file, **stop
  and raise a deviation**.
- No arithmetic, prompt, greedy, pack or token-count change; no dependency.
- Do not rebuild `build-hip/` (`d58ee239…`); rebuild only `build-deepseek`.
- No performance or quality claim; this is a refusal, not a speedup.
- No secrets.

## 7. Dependencies / blockers

| Dependency | Owner | Status |
|---|---|---|
| S6 finding recorded | Architect | done (HO-017 §11) |
| Patch series 0001…0004 | HO-016 bundle | present |
| Pack | environment | present |

## 8. Definition of Ready — MET

- [x] ID/type/from/to/title; branches and base named
- [x] Scope/out-of-scope explicit; the defect and the exact file/block named
- [x] Inputs linked
- [x] Every criterion has a command/check
- [x] Evidence requirements runnable
- [x] Guard rails explicit (only `src/deepseek/ds_engine.cu`)
- [x] Dependencies resolved
- [x] Priority/timebox set
- [x] No open `NEEDS_INFO`

## 9. Definition of Done

- [ ] AC-1…AC-9 run; raw output in `test-output.txt`
- [ ] The three refusals and the positive control captured
- [ ] Token gate 0/48; Qwen 32 IDs; tests green; `build-hip` untouched
- [ ] Patch 0005 exported and applies
- [ ] `check_bundle --strict` PASS, fixed point
- [ ] `CODER_DONE`; the `CODER_TO_QAQC` record attached

## 10. Signatures

| Role | Name/agent | Date | Decision |
|---|---|---|---|
| Sender (Architect) | `architect` (`opencode-go/deepseek-v4.1-flash`) | 2026-11-30 | **READY** |
| Receiver (Coder) | `coder-primary` (`alibaba-token-plan/qwen3.8-flash`) | 2026-11-30 | **Accepted** (DoR validated: all fields present, every AC has a command) |

## 11. Log

- 2026-11-30 Architect: created `READY`. The defect is real and small: the ds
  path allocates a 4096-row cache and has no fit guard; a prompt + generation
  past 4096 writes out of bounds. The fix is a refusal before `load_model`, not
  a clamp change and not performance work.
- 2026-11-30 coder-primary: validated DoR (all §3 fields present; AC-1…AC-9
  each carry a command/check; guard rails explicit; dependencies resolved) →
  **IN_PROGRESS**. Strata branch `strata-019-ds-fit-guard` cut from
  `strata-016-deepseek-s5` @ `3c2f89555` (tree verified clean;
  `src/deepseek/ds_engine.cu` blob digest at base `9f49e0b2…` equals the
  HO-STRATA-017 pin — same reviewed tree). `build-deepseek/strata` pre-change
  digest `8b84f55a…` equals the handoff §3 value.

## 12. Task map after this handoff

| Stage | Handoff | Gate | State |
|---|---|---|---|
| **OOB guard** | **this file** | refusal before allocation; 0/48; Qwen identical | **READY** |
| Performance | HO-STRATA-020 (next) | the 0.88 / 0.30 baseline → a measured improvement | not written |
| OLMoE | HO-STRATA-018 (held) | tokenizer + family path (DEC-032) | held |

## 13. CODER_TO_QAQC record

| Field | Value |
|---|---|
| From → To | Primary Coder → QAQC |
| Date (UTC) | |
| Branch (workflow) | `wp/strata-019-ds-fit-guard` |
| Branch (Strata) | `strata-019-ds-fit-guard` @ |
| Evidence | `workflow/evidence/HO-STRATA-019/` |
| Gate results | |
