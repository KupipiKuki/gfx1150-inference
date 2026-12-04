# Audit report — HO-STRATA-019

| Field | Value |
|---|---|
| **Handoff** | HO-STRATA-019 — DeepSeek context fit guard (the OOB bug S6 found) |
| **Reviewer** | Auditor (`opencode-go/minimax-m3.1-flash`) |
| **Date (UTC)** | 2026-12-04 |
| **Verdict** | **PASS** — `AUDITOR_TO_ARCHITECT` (2 non-blocking conditions, §4) |
| **Evidence reviewed** | `workflow/evidence/HO-STRATA-019/` |
| **QAQC report** | `workflow/reports/qaqc/HO-STRATA-019-qaqc.md` (PASS, incl. the RW-1 re-check §6) |

## 0. Pins audited (all re-verified by me, not taken on trust)

| Pin | Value | My verification |
|---|---|---|
| Workflow branch | `wp/strata-019-ds-fit-guard` @ `63181a9` (base `main` @ `76e734e`) | `git rev-parse` → `63181a9e823b…`; `git merge-base … main` → `76e734e0ae51…` = `main` |
| Strata branch | `strata-019-ds-fit-guard` @ `20bd0c5b1` (base `3c2f89555`) | `git -C strata rev-parse HEAD` → `20bd0c5b1bfeff7dee41c1e7d9a6a8d6dca7d4f3`; parent = `3c2f89555ad5723e4ecfa8e1995fc8921d93b556` |
| Strata delta | **only** `src/deepseek/ds_engine.cu`, **+21 / −0** | `git diff --numstat 3c2f89555..20bd0c5b1` → `21  0  src/deepseek/ds_engine.cu`; `--name-only` → one path |
| Engine binary | `build-deepseek/strata` = `3a763ad6bc8b…` | `sha256sum` → matches `hashes-notes.txt` |
| Signed control | `build-hip/strata` = `d58ee2398596…` | `sha256sum` → **unchanged** (never rebuilt) |
| `ds_engine.cu` | base `9f49e0b23e9e…` → head `58a7aab61a65…` | `git show <sha>:src/deepseek/ds_engine.cu \| sha256sum` → both match the recorded pins |
| Pack / oracle | `f00ecd83d2fc…` / `a9575ffd3ae6…` | `sha256sum` → both match the recorded pins (pack = the HO-016/HO-007 identity) |

Model separation holds: architect `opencode-go/deepseek-v4.1-flash`, coder
`alibaba-token-plan/qwen3.8-flash`, QAQC `opencode-go/glm-5.3-flash`, auditor
`opencode-go/minimax-m3.1-flash` — four different base models.

## 1. Evidence verification

I re-ran the acceptance myself from the pinned trees. **The coder's numbers were
not trusted; QAQC's were not trusted either.**

- [x] **Manifest complete; commands reproducible.** `workflow/evidence/HO-STRATA-019/manifest.md`
      has the mandated sections (§0 what the fix is, §1 commands with cwd/exit/output-file,
      §2 AC↔evidence, §3 artifacts+hashes, §4 failures/skips/limits, §5 environment,
      §6 statement); `commands.log` (150 lines), `test-output.txt` (274 lines),
      `artifacts/` (13 files + `guard/` + `runs/`), `patches/0005-ds-fit-guard.patch` +
      `apply-check.txt`, `scripts/` (4 files), `hashes.txt` (57 entries),
      `hashes-notes.txt` — every file the handoff §5 names is present.
- [x] **Outputs raw; failures and skips kept verbatim.** `commands.log` §AC-8 records the
      fixed-point iterations *including the two expected `cmp exit 1` lines* (lines 123/126)
      instead of hiding them, and §RW-1 records the F-1 failure verbatim ("driver exit 1,
      `can't open file '/gate_check.py'`"). `test-output.txt` keeps the compiler warning
      (`unused variable 'teacher_mode'`) verbatim. No paraphrase of a failure found.
- [x] **Artifacts/hashes match the manifest.** `sha256sum -c workflow/evidence/HO-STRATA-019/hashes.txt`
      from the repo root → **57 OK, 0 FAILED**. The five commit pins
      (`B6-pins pin ok` ×5) re-verified by the gate itself.
- [x] **Environment recorded.** `artifacts/env.txt` + manifest header: Linux
      7.0.0-42-generic, ROCm 10.1 (`/opt/rocm/core-10.1`, HIP 7.16.26385, clang 24.0.0git),
      cmake 3.28.3, gcc 13.3.0, Python 3.14.10, 24 cores, gfx1150; the `LD_LIBRARY_PATH`
      split (engine vs llama.cpp oracle) is stated. I confirmed the build flags myself:
      `build-deepseek/CMakeFiles/strata_deepseek.dir/flags.make` →
      `HIP_DEFINES = … -DSTRATA_USE_HIP=1 -DSTRATA_VERIFY_MAX_T=16 …` and **no**
      `-DSTRATA_DEEPSEEK_DIAG` — the shipped binary is the non-diag build.
- [x] **No secrets.** My own scan of the bundle, the handoff, the RW file and the QAQC
      report found only the gate's own "B7-secrets no credential-shaped strings" line and
      the boilerplate "no secrets" checklist entries; no PAT/token/key/private data.

### 1.1 AC-1 — patch applies (re-run by me)

| Step | Command | Result |
|---|---|---|
| Series | worktree @ `baf16363` + `git apply` 0001, 0002, 0003, 0004 | exit **0, 0, 0, 0** |
| 0005 check | `git apply --check …/0005-ds-fit-guard.patch` on that worktree | exit **0** |
| Tree identity | `git add -A; git write-tree` vs `git rev-parse 3c2f89555^{tree}` | `515815d5924dc2657c6524ea8ce8d5bf194107c7` **==** the base tree → **EXACT** |
| Extra (mine) | `git apply --check` **and** `git apply` 0005 on a *clean* `3c2f89555` checkout | exit 0 / 0; the resulting file's `sha256` = `58a7aab61a65…` (the recorded head digest) and `git diff --stat` = `+21/−0` |

So 0005 applies on `3c2f89555` **and** on the `0001…0004` series, and the series
reconstructs the base byte-for-byte — the QAQC "tree identity exact" claim holds.

### 1.2 AC-2/AC-3 — the guard (re-run by me, ~80 s)

`bash workflow/evidence/HO-STRATA-019/scripts/test_fit_guard.sh` (committed script,
`OUT=/tmp/opencode/audit019/guard`) → **exit 0, 5/5 cases passed**:

| Case | Result | My timing |
|---|---|---|
| `4096 + 1` | exit 2, named refusal, **no `after model load`** | 136 ms |
| `4095 + 2` | exit 2, named refusal, **no `after model load`** | 100 ms |
| `5000 + 1` (`--max-context 5000`) | exit 2, named refusal, **no `after model load`** | 102 ms |
| `5 + 5000` (`--max-context 5000`, beyond spec) | exit 2, named refusal, **no `after model load`** | 103 ms |
| `5 + 64` (positive control) | **exit 0**, 64 ids, first 16 = `8913 13 185 40619 317 254 6077 280 7239 13 185 40619 317 254 6077 280` = the signed S5 P1 line; `after model load` **present** | 78 512 ms |

**All five of my transcripts are `cmp`-byte-identical to `artifacts/guard/*.txt`.**
The refusal text names the prompt length, `--max-new`, the effective window and the
remedy (`shorten the prompt (--tokens) or reduce --max-new`), and names the 4096 cap.

### 1.3 The guard is *before* `load_model()` — verified in the source, not only in the transcripts

`src/deepseek/ds_engine.cu` (Strata `20bd0c5b1`):

```
:686–693   if (o.tokens.empty() …) { "… --tokens is required"; return 2; }
:695–714   HO-STRATA-019 guard block  ← ctx = min(o.max_context, 4096); refuse → return 2
:723       load_model(o.native, m, err)      ← model load
:728       const int max_context = (int) std::min<int64_t>(o.max_context, 4096);   ← clamp
:730       alloc_buffers(m, b, max_context)
:731       print_device_memory("after model load + buffer alloc")
```

The guard sits **28 lines before `load_model()`**. Independent proof from the raw
transcripts: the geometry assertions are printed *inside* `load_model()` (`ds_engine.cu:230`),
and the four refusal transcripts contain **neither** the geometry block nor the
`device memory after model load + buffer alloc` line, while the positive control
contains both. The refusal therefore happens before the model is opened and before
any KV/attention buffer is touched.

### 1.4 AC-4/AC-5/AC-6 — regressions (re-run by me)

`bash workflow/evidence/HO-STRATA-019/scripts/gate_regress.sh` — **the documented
relative invocation, from the repo root** (the exact form that failed QAQC's F-1),
with `OUT=/tmp/opencode/audit019/gate`:

- driver **exit 0**, `regress summary: 0 failures`, `TOKEN GATE: PASS (0/48)`,
  `gate_check exit: 0`;
- `qwen build-deepseek/strata exit: 0 | ids: 32`, `qwen build-hip/strata exit: 0 | ids: 32`,
  `cmp deepseek-vs-hip: identical`, `diff build-deepseek vs HO-007 exit: 0 (expect 0)`;
- `model_family_test` → `ALL PASSED` (exit 0); `gguf_geometry_test` → `all passed` (exit 0);
- `build-hip/strata` re-hashed after **all** runs → `d58ee2398596d1a100c15d5b9459e24bd86854cb5e5fb7ce88dbc6c7ed9f5858`
  (untouched).

My fresh `token-gate.txt` and the driver summary are `cmp`-identical to the stored
`artifacts/` copies (`token-gate.txt` IDENTICAL; the 5-line driver summary IDENTICAL to
`artifacts/regress-summary.txt`), and `artifacts/runs/engine_p{1,2,3}_tokens.txt` are
`cmp`-IDENTICAL. The three oracle transcripts differ only in the oracle's own
non-deterministic timing line (`wall_s: 0.697` vs `0.700`); their `gen:` lines are
identical, which is what the gate compares ("fresh engine AND oracle lines identical to
the stored HO-016 artifacts: 3/3").
→ **the F-1 reproducibility defect is closed and command ↔ artifact agreement is
restored** (the stored "0 failures / 0/48" record is now reproducible from the recorded
relative command, and the fixed driver is cwd-independent — QAQC's R-2
absolute-from-`/tmp` form and the coder's two re-runs agree with my result).

### 1.5 AC-8 — evidence gate, fixed point (re-run by me)

`python3 workflow/tools/check_bundle.py workflow/evidence/HO-STRATA-019 --strict`
→ **exit 0**, `RESULT: PASS (71 checks, 0 warnings)`, `grep -c '^PASS'` = **71**,
`^FAIL` = 0, `^WARN` = 0; `cmp` against the stored `artifacts/check_bundle.txt`
→ **IDENTICAL** → the fixed point is real and reproducible, not a stale artifact.

### 1.6 Scope / guard rails

- [x] Strata side: exactly one file touched (`src/deepseek/ds_engine.cu`, +21/−0). No
      arithmetic, prompt, greedy, pack or token-count change; `generate.cpp` and
      `src/core/**`, `src/qwen35/**` untouched; the generic Qwen check at `generate.cpp:4931`
      untouched; no dependency added; `build-hip/` not rebuilt (`d58ee239…` before and after).
- [x] Workflow side: `git diff --stat 76e734e..63181a9` = 54 files, all of them the
      handoff, the RW file, the QAQC report, the STATUS row and the evidence bundle.
      No code, test, config or doc outside the bundle.
- [x] One profile per claim: gfx1150 · DeepSeek-MoE-16B Q4_K_M `f00ecd83…` · engine
      `3a763ad6…` · prompts P1/P2/P3 and the `gen_tokens.py` cycle pattern. No
      cross-profile transfer.
- [x] **No performance or quality claim.** Grep of the bundle + handoff for
      `faster|speedup|throughput|improves|quality|accuracy|benchmark|latency|optimi…`
      returns only negations ("No performance or quality claim", "this is a refusal, not a
      speedup", "the timing figures are refusal-path wall-clock only") and the labelled
      single-run wall-clock figures. The only contractual timing bound is AC-2's < 5 000 ms.
- [x] **Rework history closed.** `RW-HO-STRATA-019-1` (QAQC FAIL, evidence
      reproducibility only) — fix `de80dfa`, records `eef7b89`, gate `e223d86`,
      finalize `63181a9`; re-check PASS (QAQC §6, 2026-12-03); the rework touched only
      the bundle's scripts/records — no Strata file, no binary, no AC measurement.

## 2. Judgement — does the guard cover every over-limit combination on this path?

**Yes, on this path.** The reasoning, from the source rather than from the transcripts:

- The allocation is `max_context = min(o.max_context, 4096)` rows
  (`ds_engine.cu:728–730`); the generation loop is
  `n_total = n_prompt + max_new` (`:747`) and `for (pos = 0; pos < n_total; ++pos)`
  (`:948`), writing position `pos` into a `max_context`-row KV cache. So the safe
  condition is exactly **`n_prompt + max_new ≤ ctx`**; one row too many is the OOB.
- The guard's predicate is `max_new > ctx || n_prompt > ctx - max_new`, which is
  logically identical to `n_prompt + max_new > ctx` (int64, no overflow: `ctx - max_new`
  is only evaluated when `max_new ≤ ctx`, thanks to `||` short-circuit). The guard is
  therefore **exactly** the necessary-and-sufficient fit condition — it neither
  over-refuses nor leaves a gap.
- **Both branches are exercised**: `max_new > ctx` by `5 + 5000`; `n_prompt > ctx - max_new`
  by `4096+1`, `4095+2`, `5000+1`.
- The clamp is *not* lifted: `ctx = min(o.max_context, 4096)` is the same expression as
  the allocation's, so the guard and the allocator cannot disagree.

**Extra coverage I added (the bundle's own matrix does not contain it).** The bundle
only ever shows the window at 4096; I checked the two smaller windows as well:

| My case | Command | Result |
|---|---|---|
| `--max-context 2048`, 2000 + 100 | `build-deepseek/strata --native $PACK --tokens <2000> --max-new 100 --max-context 2048` | **exit 2**, refusal names *"effective context window of 2048 tokens"* |
| default `--max-context` (1024), 1000 + 100 | `… --tokens <1000> --max-new 100` | **exit 2**, refusal names *"effective context window of 1024 tokens"* |
| `--max-context 2048`, 2000 + 48 (**= ctx exactly**) | `… --max-new 48 --max-context 2048` | **accepted** — the guard does not over-refuse; the engine loads the model and allocates the 2048-row cache (`used=26.103 GiB`) and enters the generation path |

So the `min(max_context, 4096)` clamp is honoured at windows other than 4096, and the
guard accepts the exact boundary.

**Boundary-accept limitation — honestly stated?** Yes, in all three places that matter:
`manifest.md` §4 ("Boundary accept (n_prompt + max_new exactly = ctx) was not run …"),
handoff §11, and QAQC §2 ("Honest; not a hidden skip"). The acceptance semantics are
pinned by the guard's inequality plus the positive control; the bundle does not claim an
executed boundary case. My `2000 + 48 = 2048` case is a *partial* independent
contribution: it shows the boundary is accepted and the allocation path is entered at
`n_total == ctx` (in-bounds by construction: positions `0 … 2047` into a 2048-row
cache). A completed 4096-boundary run would need a 4095-position prefill and was not
executed by anyone — that is an honest, stated limit, **not** a defect and **not** a
blocker.

## 3. Findings

| # | Severity | Finding | Evidence | Required action | Owner |
|---|---|---|---|---|---|
| A-1 | Minor | The QAQC **RW-1 re-check record is not committed** on the pinned branch: `git status` at `63181a9` shows `workflow/reports/qaqc/HO-STRATA-019-qaqc.md` and `workflow/handoffs/RW-HO-STRATA-019-1.md` modified; the pinned commit carries the *pre*-re-check report (90 lines vs 114 on disk). | `git status --short`; `git show 63181a9:workflow/reports/qaqc/HO-STRATA-019-qaqc.md \| wc -l` → 90 | Commit the QAQC re-check §6 and the RW acknowledgment row so the pinned commit contains the record the verdict rests on. **Non-blocking**: the re-check is independently reproduced by me (and by QAQC), and the evidence bundle itself is byte-identical at `63181a9`. | QAQC / architect (at merge) |
| A-2 | Minor | The handoff's cost estimate for the un-run boundary-accept case (§11: *"the full ~79 s+ prefill path"*) is loose: 78.5 s is the 5-token/64-token positive control, not a 4095-token prefill (which extrapolates to tens of minutes). `manifest.md` §4 states it correctly as *"costs minutes"*. | handoff §11 vs manifest §4; my timing 78 512 ms for the 5+64 control | None for this handoff. The **limitation itself is honestly stated** and no claim depends on the estimate. | Architect (next handoff, wording only) |

**Conditions for the sign-off (both non-blocking, §4):**

- **C-1 (condition carried forward).** The boundary-accept case at exactly
  `n_prompt + max_new = 4096` remains unexecuted. The audit position: acceptable —
  the guard's inequality, the `4095+2` refusal, the `4095+1` fit (by the inequality,
  not by an executed run — `manifest.md` §4 states it the same way) and my
  2048-boundary acceptance bound the semantics; a 4095-position prefill costs tens of
  minutes and exercises the allocation path, not the guard. The architect should keep
  the limitation visible in the final record rather than let it disappear into "done".
- **C-2 (suggestion, not a blocker).** The guard is exercised only by the bundle
  script, which needs the 9.5 GB pack and lives in the **separate** Strata repo, so no
  CI covers it: `grep -rn "deepseek|ds_engine|STRATA_DEEPSEEK" .github/workflows/` in
  the Strata repo → **no hits** — even though Strata's `check.yml` *does* trigger on
  `src/**` changes (the guard's file is `src/deepseek/ds_engine.cu`). A future edit that
  weakens the guard would therefore pass CI silently. Since the predicate is pure
  (`ctx = min(max_context,4096); refuse iff max_new > ctx || n_prompt > ctx - max_new`),
  it should be factored into a unit-testable function and covered by a **no-model**
  unit test in the Strata test suite (no GPU, no weights — it fits the existing
  `check.yml` lane, whose own header says "No GPU, no model and no download of
  weights"). Optionally, the ~100 ms header-only refusal cases could be added to the
  self-hosted gfx1150 lane where the pack already exists. This is a **suggestion for a
  future handoff** — it is not a defect in HO-STRATA-019 and does not gate this
  approval.

**Observations outside this handoff's scope (no action for HO-STRATA-019):**

- The `--parity-inject` diagnostic path (`ds_engine.cu:866–901`) writes KV at an
  injected position that the guard does not bound. It is unreachable in the shipped
  binary: `STRATA_DEEPSEEK_DIAG` is **not** in the `build-deepseek` compile flags and
  the non-diag build explicitly refuses the option (`ds_engine.cu:664–667`, exit 2).
  Worth a note for whoever next builds a diag variant.
- `--max-new` / `--max-context` are parsed with `std::atoll` and are not range-checked
  (a negative `--max-new` is not rejected by the guard, which only bounds the upper
  direction, and would reach `generated.reserve((size_t) o.max_new)` at `:909`).
  Pre-existing, unrelated to the over-limit defect S6 reported, and not exercised here.

## 4. Verdict

**PASS.** HO-STRATA-019 is a correct, minimal, well-evidenced safety fix, and the
evidence supports the claims.

- The guard is in the right place (before `load_model()`, before any allocation),
  has the right predicate (exactly `n_prompt + max_new > ctx`), refuses with a named,
  actionable message and exit 2, and the four refusal transcripts contain no
  `after model load` line while the positive control does.
- AC-1…AC-9 were **independently reproduced by me** from the pinned trees: patch
  applies (tree identity exact), guard 5/5 with `cmp`-identical transcripts, token gate
  **0/48**, Qwen 32 ids identical, `build-hip` `d58ee239…` untouched, both tests exit 0,
  `check_bundle --strict` **PASS (71 checks, 0 warnings)** at a `cmp`-verified fixed
  point, all 57 hashes OK, no secrets, one profile per claim, no performance or quality
  claim.
- The F-1 reproducibility defect from the first QAQC review is **closed**, and the
  recorded command and the stored artifacts now agree in the recorded form.
- Scope and guard rails held: one file, +21/−0, no unrelated change, no silent scope
  drift; the rework stayed inside the evidence bundle.
- The two conditions of §3 (C-1 boundary-accept limitation carried forward; C-2
  CI exercise of the guard — a suggestion) are **not blockers**.

**State transition: `AUDIT_REVIEW` → `ARCHITECT_APPROVAL`.**
This report and `workflow/evidence/HO-STRATA-019/` are the record.
**`AUDITOR_TO_ARCHITECT`** — the architect reviews the criteria, the evidence and this
audit, then signs `templates/ARCHITECT_APPROVAL.md`. The auditor does not final-approve
and does not merge.

## 5. Owner-task oversight

Not applicable — HO-STRATA-019 is an architect-issued work package (HO-017/S6 →
HO-019), not an owner task. No `OT-*` record is affected by this audit.

## 6. Statement

I did not modify code, tests, docs or configuration. This report is the only artifact
I wrote; I created no worktree in either repository beyond two throw-away apply-check
worktrees under `/tmp/opencode/audit019/` (both removed), and I left the repo, the
handoff, `STATUS.md`, `DECISIONS.md`, the evidence bundle and the QAQC report untouched.
My scratch captures are under `/tmp/opencode/audit019/` (fit-guard transcripts, the
regression driver output, the fresh `check_bundle` run and the patch apply-check) and
are scratch, not repo state.

The report is deliberately **left uncommitted in the working tree** on
`wp/strata-019-ds-fit-guard`, so that the branch pin the architect audited (`63181a9`)
stays exact — the architect should commit it together with the QAQC re-check record
(A-1) when merging after sign-off.

Model: `opencode-go/minimax-m3.1-flash` (auditor). Architect
`opencode-go/deepseek-v4.1-flash`, coder `alibaba-token-plan/qwen3.8-flash`,
QAQC `opencode-go/glm-5.3-flash` — different base models, per DEC-006.
