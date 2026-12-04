# HO-STRATA-019 — DeepSeek context fit guard (the OOB bug S6 found)

| Field | Value |
|---|---|
| **ID** | HO-STRATA-019 |
| **Type** | ARCHITECT_TO_CODER |
| **State** | **DONE** (2026-12-03, **SIGNED**) — OOB fit guard; 5/5 guard cases; 0/48; Qwen identical; gate 71/0. Approval `workflow/handoffs/HO-STRATA-019-APPROVAL.md`; see §11, §13, §14 |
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

- [x] AC-1…AC-9 run; raw output in `test-output.txt`
- [x] The three refusals and the positive control captured (`artifacts/guard/`, exit 2 + named message + no `after model load` + 108/104/105 ms; positive 64 tokens, first 16 = S5 P1)
- [x] Token gate 0/48; Qwen 32 IDs; tests green; `build-hip` untouched (`artifacts/token-gate.txt`, `artifacts/runs/`)
- [x] Patch 0005 exported and applies (`patches/0005-ds-fit-guard.patch`, `patches/apply-check.txt` — tree-identity exact)
- [x] `check_bundle --strict` PASS, fixed point (`artifacts/check_bundle.txt`)
- [x] `CODER_DONE`; the QAQC handoff record attached (§13)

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
- 2026-11-30 coder-primary: **CODER_DONE**. Guard added in `ds_engine.cu`
  validation block (+21/−0, the only file touched) → Strata `20bd0c5b1` on
  `strata-019-ds-fit-guard`. `build-deepseek` rebuilt (engine now
  `3a763ad6…`; `build-hip` re-hashed after all runs = `d58ee239…`, never
  rebuilt). AC-2: `4096+1`/`4095+2`/`5000+1` exit **2** with the named
  refusal, no `after model load`, 108/104/105 ms (plus a 4th beyond-spec
  case `5+5000` covering the `max_new > ctx` branch, 102 ms). AC-3:
  `5+64` exit 0, 64 ids, first 16 = signed S5 P1 — script exit 0, **5/5
  cases**. AC-4: token gate
  **0/48**, fresh lines identical to the stored HO-016 artifacts. AC-5:
  Qwen 32 ids on `build-deepseek` diff-exit-0 vs HO-007 and cmp-identical
  to the `build-hip` run. AC-6: both tests exit 0. AC-7: patch 0005
  exported, `git apply --check` exit 0 on `baf16363`+`0001…0004`;
  **tree identity exact** — the series reconstructs `3c2f89555`
  (`515815d5…`), so the check runs against the byte-for-byte base.
  Cumulative `baf16363..HEAD`: 15 files, +1,803/−33. AC-8:
  `check_bundle --strict` PASS at fixed point (see
  `artifacts/check_bundle.txt`). **Limits:** the optional
  `--max-context` clamp notice was not added (the refusal already names
  the 4096 cap; §1 says "do not add noise otherwise"); no boundary-accept
  run at exactly `n_prompt + max_new = 4096` (would need the full 4095-token
  prefill — tens of minutes at the S6 prompt rate; the 78.5 s figure is the
  5+64 positive control, not a 4095-token prefill; acceptance is proven by the
  positive control and the
  guard's inequality). No arithmetic/prompt/greedy/pack/token change; no
  perf or quality claim — the timing figures are refusal-path wall-clock
  only.
- 2026-12-01 coder-primary: **RW-HO-STRATA-019-1 acknowledged and closed**
  (evidence reproducibility only; the guard and AC-1…AC-9 substance are
  undisputed and QAQC-reproduced). Fixed `scripts/gate_regress.sh` to resolve
  `SCRIPT_DIR` from `BASH_SOURCE` **before** its `cd "$STRATA"` (the recorded
  relative invocation failed for QAQC: raw `/tmp/opencode/qaqc019-regress.txt`,
  driver exit 1, `can't open file '/gate_check.py'`), and the same one-line
  hardening in `scripts/test_fit_guard.sh` (F-2, preventive). Fix commit
  `de80dfa`. Re-ran the driver **twice** — relative from
  `gfx1150-inference` and absolute from `/tmp` — both exit 0,
  `regress summary: 0 failures`, `TOKEN GATE: PASS (0/48)`; fit-guard re-check
  from `/tmp` exit 0, 5/5. The fresh outputs `cmp` **byte-identical** to the
  stored `artifacts/token-gate.txt` / `artifacts/regress-summary.txt` — the
  recorded command and the artifact now agree in the recorded form.
  Re-records: commands.log §RW-1, manifest §1 cmd 4 + §4 note, raw captures
  `artifacts/rw1-*.txt`. No Strata/binary/AC-substance change; state stays
  `CODER_DONE` pending QAQC re-check.

## 12. Task map after this handoff

| Stage | Handoff | Gate | State |
|---|---|---|---|
| **OOB guard** | **this file** | refusal before allocation; 0/48; Qwen identical | **CODER_DONE** |
| Performance | HO-STRATA-020 (next) | the 0.88 / 0.30 baseline → a measured improvement | not written |
| OLMoE | HO-STRATA-018 (held) | tokenizer + family path (DEC-032) | held |

## 13. CODER_TO_QAQC record

| Field | Value |
|---|---|
| From → To | Primary Coder → QAQC |
| Date (UTC) | 2026-12-01 |
| Branch (workflow) | `wp/strata-019-ds-fit-guard` (base `main` @ `76e734e`; acceptance commit `3442133`, capture commit: see `hashes-notes.txt` §Commit pins) |
| Branch (Strata) | `strata-019-ds-fit-guard` @ `20bd0c5b1bfeff7dee41c1e7d9a6a8d6dca7d4f3` (cut from `strata-016-deepseek-s5` @ `3c2f89555`; diff 1 file +21/−0) |
| Evidence | `workflow/evidence/HO-STRATA-019/` |
| Gate results | AC-1 build exit 0, patch applies (`git apply --check` exit 0, tree identity exact) · AC-2 three refusals exit 2, named message, no `after model load`, 108/104/105 ms (+ 4th branch case 102 ms) · AC-3 positive `5+64` exit 0, 64 ids, first 16 = S5 P1 · AC-4 token gate 0/48 · AC-5 Qwen 32 ids == HO-007 (diff exit 0; `build-hip` `d58ee239…` unchanged) · AC-6 `model_family_test`/`gguf_geometry_test` exit 0 · AC-7 only `src/deepseek/ds_engine.cu` · AC-8 `check_bundle --strict` PASS fixed point · AC-9 guard-only, no claim |
| QAQC must re-run | `bash workflow/evidence/HO-STRATA-019/scripts/test_fit_guard.sh` (exit 0; the refusal transcripts must match `artifacts/guard/*.txt` byte-for-byte apart from the positive-run timing) · `bash …/scripts/gate_regress.sh` + `python3 …/scripts/gate_check.py …/runs` (0/48) · `git apply --check patches/0005-ds-fit-guard.patch` on a `baf16363`+`0001…0004` worktree · `sha256sum build-hip/strata` (must be `d58ee239…`) · `python3 workflow/tools/check_bundle.py workflow/evidence/HO-STRATA-019 --strict` |

## 14. Sign-off — SIGNED (2026-12-03)

- **QAQC:** PASS (`glm-5.3-flash`). The first verdict was a **FAIL on evidence
  reproducibility** (F-1: `gate_regress.sh` resolved `gate_check.py` after
  `cd "$STRATA"`, so the documented relative command failed). RW-1 fixed the
  script (`SCRIPT_DIR` before the `cd`) and proved both the relative and the
  `/tmp` absolute invocations: exit 0, `0 failures`, **0/48**. Re-check PASS.
- **Audit:** PASS (`minimax-m3.1-flash`). Guard at `ds_engine.cu:695–714` before
  `load_model()` (`:723`); the refusal transcripts carry no geometry assertions;
  the predicate covers `max_new > ctx` and `n_prompt > ctx − max_new`; the audit
  added `--max-context 2048`/1024 windows and `2000+48 = 2048` **accepted** (no
  over-refusal). Patch applies with exact tree identity; diff is one file, +21.
- **Evidence:** `check_bundle --strict` **PASS 71/0**, fixed point; 57/57 hashes.
- **Conditions:** C-1 the "no boundary-accept at exactly 4096" limitation stays
  on the record (a 4095-token prefill is tens of minutes); C-2 the guard has no
  CI coverage — a unit-testable predicate + optional gfx1150 lane is a follow-up.
- **Merge:** PR to `main`; the Strata branch `strata-019-ds-fit-guard` @
  `20bd0c5b1` is the base for the performance handoff.
