# QAQC report — HO-STRATA-019

| Field | Value |
|---|---|
| **Handoff** | HO-STRATA-019 — DeepSeek context fit guard (the OOB bug S6 found) |
| **Reviewer** | QAQC (`opencode-go/glm-5.3-flash`) |
| **Date (UTC)** | 2026-12-01 (review) · 2026-12-03 (RW-1 re-check — final) |
| **Verdict** | **PASS** (final, after RW-1 re-check; original review FAILED on F-1, see §3/§6) |
| **Scope reviewed** | Strata `strata-019-ds-fit-guard` @ `20bd0c5b1bfeff7dee41c1e7d9a6a8d6dca7d4f3` (base `3c2f89555ad5723e4ecfa8e1995fc8921d93b556`); workflow `wp/strata-019-ds-fit-guard` @ `e1cab109a29563bb0d7b83776f3669129fa2e97b` (base `76e734e`); bundle `workflow/evidence/HO-STRATA-019/` |

## 1. Acceptance criteria re-run

All commands re-run by QAQC on 2026-12-01 from the pinned trees. Engine pins
verified first: Strata HEAD `20bd0c5b1`; `build-hip/strata`
`d58ee2398596d1a100c15d5b9459e24bd86854cb5e5fb7ce88dbc6c7ed9f5858` (untouched);
`build-deepseek/strata`
`3a763ad6bc8bbb7ebfc3eaa4e1968587796e33787eb8575f37058d707a8dbdd7`;
`ds_engine.cu` blob `58a7aab6…` (= `hashes-notes.txt` §Commit pins).

| # | Criterion | Command (QAQC run) | Observed | Pass? |
|---|---|---|---|---|
| **AC-1** | Builds; patch applies | fresh worktree `/tmp/opencode/ho019-qaqc-apply` @ `baf16363`; `git apply` 0001…0004 (from HO-012/014/015/016 bundles); `git apply --check patches/0005-ds-fit-guard.patch`; staged `git write-tree` vs `3c2f89555^{tree}` | applies 0001–0004 exit 0,0,0,0; `--check 0005` exit **0**; tree `515815d5924dc2657c6524ea8ce8d5bf194107c7` == base tree — **TREE IDENTITY EXACT**. Build pins re-hashed (see above) | **PASS** |
| **AC-2** | The guard fires | `bash workflow/evidence/HO-STRATA-019/scripts/test_fit_guard.sh` (exit 0) | **5/5 PASS**. `4096+1` 105 ms, `4095+2` 105 ms, `5000+1` 108 ms, `5+5000` 104 ms (the `max_new > ctx` branch) — each exit **2**, named `context fit guard` message naming prompt length / `--max-new` / the 4096 cap / the remedy, **no `after model load` line**, < 5 000 ms. My transcripts `cmp`-**identical** to `artifacts/guard/refuse_*.txt` | **PASS** |
| **AC-3** | Positive control | same script | `5+64`: exit 0, **64 ids**, first 16 = `8913 13 185 40619 317 254 6077 280 7239 13 185 40619 317 254 6077 280` = signed S5 P1; `after model load` line **present** (load path exercised, 78 868 ms). Transcript `cmp`-identical to the stored artifact | **PASS** |
| **AC-4** | Token gate unchanged | `gate_regress.sh` (absolute path) + `python3 scripts/gate_check.py /tmp/opencode/HO-STRATA-019/runs`; also standalone `gate_check.py` on the relative-invocation captures | **TOKEN GATE: PASS (0/48)** both times; fresh engine lines == signed HO-016 AC-3 refs 3/3; P1 == HO-010 run1.txt; fresh engine **and** oracle lines identical to stored HO-016 artifacts 3/3; my `engine_p{1,2,3}` transcripts `cmp`-**identical** to the stored bundle artifacts | **PASS** (substance) — but see F-1 on the driver |
| **AC-5** | Qwen regression unchanged | same driver | Qwen 32 IDs on `build-deepseek`: `diff` vs HO-007 `generated-token-ids.txt` exit **0**; deepseek-vs-hip `.ids` `cmp` **identical**; `build-hip/strata` re-hashed after ALL runs = `d58ee239…` — **never rebuilt** | **PASS** |
| **AC-6** | Tests | same driver | `model_family_test` ALL PASSED; `gguf_geometry_test` all passed — both exit 0 | **PASS** |
| **AC-7** | Patch measured | `git diff 3c2f89555..20bd0c5b1` (QAQC-run, not trusted from artifacts) | **only `src/deepseek/ds_engine.cu`, +21/−0** (comment block + guard + `return 2`); `artifacts/ac7-stats.txt` cumulative `baf16363..HEAD` 15 files +1,803/−33 confirmed | **PASS** |
| **AC-8** | Evidence gate | `python3 workflow/tools/check_bundle.py workflow/evidence/HO-STRATA-019 --strict` → `cmp` vs `artifacts/check_bundle.txt` | **RESULT: PASS (68 checks, 0 warnings)**, exit 0; `cmp` vs stored artifact **IDENTICAL** — fixed point. All 69 `hashes.txt` entries re-verified against the live files — 0 mismatches | **PASS** |
| **AC-9** | No unrelated change; no claim | diff review + grep for claims | one file, the guard; no arithmetic/prompt/greedy/pack/token change; **no perf/quality claim** — timings are labeled refusal-path wall-clock, only the < 5 000 ms bound is contractual; one profile named (gfx1150 · Q4_K_M `f00ecd83…` · engine `3a763ad6…`) | **PASS** |

## 2. Diff and guard-rail review

- [x] Diff is within scope: Strata delta = `src/deepseek/ds_engine.cu` +21/−0
      only (verified by my own `git diff 3c2f89555..20bd0c5b1`); the workflow
      branch adds only the handoff, the evidence bundle, and one STATUS row.
- [x] The guard is **before allocation**: guard block at `ds_engine.cu:695–714`
      (after the `--tokens is required` check at :691), `load_model()` at :723,
      `alloc_buffers()` at :730, clamp at :728. The absence of `after model
      load` in all four refusal transcripts (vs **present** in the positive
      control's transcript) is the proof the guard fires before any model load
      or buffer allocation.
- [x] The message is actionable: names the prompt length, `--max-new`, the
      4096 cap, and both remedies (shorten `--tokens` / reduce `--max-new`).
- [x] The clamp is unchanged: `min<int64_t>(o.max_context, 4096)` both in the
      guard and at :728 — same arithmetic, no lift.
- [x] The positive control is real: 64 tokens on the true load path, first 16
      equal the signed S5 P1 line (HO-010/HO-016 references), and it is the
      only case with `after model load` in its transcript.
- [x] The "no boundary-accept run at exactly `n_prompt + max_new` = ctx"
      limitation is honestly stated (manifest §4, handoff §11): the guard's
      inequality accepts the boundary, `4095+2` is the smallest refused
      configuration (`4095+1` fits), and the full prefill costs ~79 s+ per
      run — the semantics are pinned by the positive control + the inequality.
      Honest; not a hidden skip.
- [x] No new dependencies; no `src/program/generate.cpp` or shared-file change
      (the generic Qwen check at :4931 is untouched; the Qwen 32-ID diff is 0,
      so Qwen behaviour is provably unchanged).
- [x] No secrets in the diff, logs, or evidence.
- [x] No skips hidden as passes; failures kept verbatim (see §3 F-1 — the
      bundle's own driver failure is recorded here, not paraphrased).
- [x] No performance or quality claim anywhere in the bundle or handoff
      (grep: only negations and the labelled wall-clock figures).

## 3. Findings (severity order)

| # | Severity | Finding | File:line / evidence | Required action |
|---|---|---|---|---|
| F-1 | **Major** | The committed acceptance driver `gate_regress.sh` is **not cwd-independent**, and `commands.log` documents the failing invocation as "exit 0". Line 52 resolves the checker via `$(cd "$(dirname "$0")" && pwd)/gate_check.py` **after** line 29 `cd "$STRATA"`; with the documented relative invocation `bash workflow/evidence/HO-STRATA-019/scripts/gate_regress.sh` (from `gfx1150-inference`, per `commands.log` header), `$0` no longer resolves → `cd: workflow/evidence/HO-STRATA-019/scripts: No such file or directory` → `can't open file '/gate_check.py'` → **script exit 1, "FAIL token gate"**, and `token-gate.txt` overwritten with the error. The stored `regress-summary.txt` ("0 failures", no error) can only come from an absolute-path run, so the recorded command ≠ the run that produced the artifact — a violation of the normative evidence rule "commands MUST be copy-paste reproducible" (HANDOFF_CONTRACT §8) and of manifest §6 ("Commands are reproducible" — false for cmd 4). Re-run with the absolute path: exit 0, 0 failures, gate 0/48 — the *substance* of AC-4/5/6 is proven; the defect is the driver + its documentation. | `scripts/gate_regress.sh:52` (and `:29`); QAQC raw: `/tmp/opencode/qaqc019-regress.txt` (fail) vs `/tmp/opencode/qaqc019-regress-abs.txt` (pass); `commands.log:76`; `manifest.md` §1 cmd 4, §6 | REWORK — `RW-HO-STRATA-019-1`: resolve `SCRIPT_DIR` **before** the `cd "$STRATA"` and use it for `gate_check.py`; re-run the driver from the repo root **and** from another cwd; correct the `commands.log`/manifest invocation record; refresh hashes + `check_bundle` fixed point. No Strata-code change. |
| F-2 | Minor | Latent twin of F-1 in `test_fit_guard.sh`: `GEN` (line 28) happens to be computed **before** the `cd "$STRATA"` (line 33), so the relative invocation works — but only by ordering, not by design. | `scripts/test_fit_guard.sh:28,33` | Fix together with F-1 (same one-line pattern: resolve `SCRIPT_DIR` first). Optional but cheap and prevents recurrence. |

## 4. Verdict and next state

- Original review (2026-12-01): **FAIL** → `REWORK` `RW-HO-STRATA-019-1`
  (F-1 Major — the bundle's acceptance driver for AC-4/5/6 was not
  reproducible as documented; the recorded "exit 0" was not the command that
  was run. F-2 Minor — same latent pattern in `test_fit_guard.sh`).
- **RW-1 re-check (2026-12-03): PASS — see §6.** The next state is
  `AUDIT_REVIEW`; this report and `workflow/evidence/HO-STRATA-019/` are the
  record. QAQC does not approve the release; the auditor and architect do.

## 5. Statement

I did not modify code, tests, docs, or configuration (no Strata file, no
workflow file outside this report; the temporary apply-check worktree
`/tmp/opencode/ho019-qaqc-apply` was created and removed). This report and
`workflow/handoffs/RW-HO-STRATA-019-1.md` are the only artifacts I wrote.
Model: `opencode-go/glm-5.3-flash` (coder model `alibaba-token-plan/qwen3.8-flash` — different base; model separation noted).

## 6. RW-1 re-check (2026-12-03) — PASS

Rework closed at workflow `wp/strata-019-ds-fit-guard` @ `63181a9` (fix
`de80dfa`, records `eef7b89`, gate `e223d86`, finalize `63181a9`); Strata
untouched. QAQC re-ran everything itself; the coder's reported numbers were
not trusted.

| Check | Command (QAQC run) | Observed | Result |
|---|---|---|---|
| R-1 Documented relative invocation | `bash workflow/evidence/HO-STRATA-019/scripts/gate_regress.sh` from `/home/kupipi/Documents/git/gfx1150-inference` (the exact form that failed at F-1) | **exit 0**, `regress summary: 0 failures`, `TOKEN GATE: PASS (0/48)`, `gate_check exit: 0`, Qwen 32 ids ×2, `cmp` identical, `build-hip` re-hashed `d58ee239…` (raw: `/tmp/opencode/qaqc019-rw1-relative.txt`) | **PASS** |
| R-2 cwd-independence | same script via absolute path from `cwd=/tmp` | **exit 0**, identical results incl. 0/48 (raw: `/tmp/opencode/qaqc019-rw1-absolute.txt`) | **PASS** |
| R-3 Fresh == stored | `cmp` of the fresh `/tmp/opencode/HO-STRATA-019/{token-gate.txt,regress-summary.txt,runs/engine_p1_tokens.txt}` vs `artifacts/…` | **exit 0 all three** — the stored 0-failures/0-48 record is now reproducible from the recorded relative command; command ↔ artifact agreement restored | **PASS** |
| R-4 Bundle gate | `python3 workflow/tools/check_bundle.py workflow/evidence/HO-STRATA-019 --strict` → `cmp` vs stored | **RESULT: PASS (71 checks, 0 warnings)**, exit 0; `cmp` **IDENTICAL** — fixed point; `grep -c '^PASS'` = 71 (the +3 B2 lines are the three new raw re-run captures) | **PASS** |
| R-5 F-2 hardening | inspected `test_fit_guard.sh:27,32` (`SCRIPT_DIR` before the `cd`; `GEN="$SCRIPT_DIR/gen_tokens.py"`) + coder's `/tmp` run (`artifacts/rw1-fitguard-summary.txt`, 5/5, refusals 119/99/101/100 ms) | fixed as required | **PASS** |
| R-6 No AC substance changed | `git -C strata rev-parse HEAD` = `20bd0c5b1`; `git diff --stat 3c2f89555 HEAD` = `src/deepseek/ds_engine.cu +21` only; `sha256sum build-hip/strata` = `d58ee239…` | unchanged | **PASS** |
| R-7 Records corrected | `commands.log` §RW-1 (names the F-1 failure verbatim + fix commit + both re-runs + the `cmp` agreements), `commands.log:85` annotated, manifest §1 cmd 4 + §4 note, hashes regenerated (all 57 entries re-verified — 0 mismatches), RW §5 acknowledgment filled | record and run now agree | **PASS** |
| R-8 Rework scope held | `git diff --stat 8b148b7..63181a9` | only bundle scripts/artifacts/records + log-only handoff/RW edits; **no** Strata file, no binary, no AC-1…AC-9 measurement touched | **PASS** |

**RW-1 re-check verdict: PASS.** F-1 and F-2 are closed. The overall HO-STRATA-019
verdict is **PASS** (AC-1…AC-9 all independently reproduced in §1; the sole
blocking finding fixed and re-verified above). Next state: `AUDIT_REVIEW`.

Statement (re-check): again, I modified nothing outside this report and the
RW §5 acknowledgment row; the temporary captures under `/tmp/opencode/` are
scratch, not repo state.
